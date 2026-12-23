#!/usr/bin/env python3
# Comes with the starter kit: your linters, formatters and type checkers leave it alone.
# flake8: noqa
# isort: skip_file
# fmt: off
# type: ignore
"""Shared append-only registry tool — fragments in, generated artifact out.

A *shared append-only registry* is any file that (a) many pull requests append
to, (b) at a fixed anchor. Changelogs, debugging knowledge bases,
decision-record indexes, message-code catalogues and translation bundles are
all instances of the same shape, and they all fail the same way once more than
one branch is open at a time:

  * a **conflict** on every concurrent pair, which is loud and cheap; and
  * where entries are numbered, a **duplicate identifier**, which is silent,
    permanent once the identifier has been cited anywhere, and therefore the
    failure worth designing against.

This tool removes both by making the unit of authorship a *file* instead of a
*line range*: one fragment per entry, named so that two branches can never
claim the same path, assembled into the human-readable artifact by a
deterministic generator. Git merges disjoint file additions without help, so
the conflict cannot occur; the identifier is derived from the path, so the
collision cannot occur either — and where a project opts into hand-allocated
numbers, the `check` gate catches the collision before it is ever cited.

Stdlib only, no build step, no per-clone configuration. Run `--help` on any
subcommand for its options.

  registry_tool.py new       --registry <name> --title "..."  [--category ...]
  registry_tool.py generate  [--registry <name>] [--check]
  registry_tool.py check     [--registry <name>]
  registry_tool.py release   --registry <name> --version X.Y.Z
  registry_tool.py init      [--force]              (write registries.json from what exists)
  registry_tool.py adopt     --registry <name>      (brownfield: existing artifact -> fragments)
  registry_tool.py list
"""

from __future__ import annotations

import argparse
import datetime as _dt
import difflib
import json
import os
import re
import shlex
import sys
import unicodedata

CONFIG_NAME = "registries.json"
ALLOWLIST_NAME = ".registry-id-duplicate-allowlist"

TOOL_COMMAND = "./scripts/python.sh scripts/registry_tool.py"

COMMENT_STYLES = {
    "html": ("<!-- ", " -->"),
    "hash": ("# ", ""),
    "slash": ("// ", ""),
}

DEFAULT_CATEGORIES = ["Added", "Changed", "Deprecated", "Removed", "Fixed", "Security"]

# A version's heading in a changelog: "## [1.2.0]", "## 1.2.0", and the "# 1.2.0"
# and "### 1.2.1" some release tools write.
VERSION_HEADING = re.compile(r"##?\s|###\s+\[?v?\d+\.\d")
# The same with other marks: "**1.2.0**", "#### 1.2.0", "Version 1.2.0" underlined.
VERSION_LINE = re.compile(r"[^\w|>]*(?:(?:version|release)\s+)?v?\d+\.\d", re.I)
# One that a code block does not turn into a comment of the code, as "# 3.11 or newer" is and "# 3.11.0 Phoenix" is not.
VERSION_NUMBER = re.compile(r"##\s+(?:\S+\s+\W*|\S*@)v?\d+[.-]\d|###?\s+\W*v?\d+[.-]\d"
                            r"|#\s+\W*v?\d+[.-](?:\d+[.-]\d|\d\S*(?!\S|\s+[a-z]))", re.I)
RULE_LINE = re.compile(r" {0,3}([-*_])(?:[ \t]*\1){2,}[ \t]*$")
SLUG_RE = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")
DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")


class RegistryError(Exception):
    """A failure the caller should see as a gate failure, not a traceback."""


# --------------------------------------------------------------------------
# configuration
# --------------------------------------------------------------------------

def _read_config(path: str) -> dict:
    with open(path, encoding="utf-8-sig") as fh:
        try:
            return json.load(fh)
        except json.JSONDecodeError as exc:
            raise RegistryError(
                f"{os.path.relpath(path)}:{exc.lineno} — not valid JSON: {exc.msg}. A comma too many, or "
                f"one missing on the line above, is the usual reason."
            ) from None


def find_config(explicit: str | None) -> tuple[dict, str]:
    """Locate registries.json by walking up from the working directory."""
    if explicit:
        path = os.path.abspath(explicit)
        if not os.path.isfile(path):
            raise RegistryError(f"config not found: {path}")
        return _read_config(path), os.path.dirname(path)

    here = os.getcwd()
    while True:
        candidate = os.path.join(here, CONFIG_NAME)
        if os.path.isfile(candidate):
            return _read_config(candidate), here
        parent = os.path.dirname(here)
        if parent == here:
            raise RegistryError(
                f"no {CONFIG_NAME} found in this directory or any parent.\n"
                f"Install one from the starter kit "
                f"(registries.json.template) at the repository root."
            )
        here = parent


class Registry:
    """One declared registry, with its defaults resolved."""

    def __init__(self, raw: dict, cfg: dict, root: str):
        self.root = root
        self.name = raw.get("name")
        if not self.name:
            raise RegistryError("every registry needs a \"name\"")
        self.kind = raw.get("kind", "entries")
        if self.kind not in ("entries", "changelog", "documents"):
            raise RegistryError(
                f"{self.name}: unknown kind {self.kind!r} "
                f"(expected entries, changelog or documents)"
            )
        self.id_prefix = raw.get("id_prefix", "")
        self.id_scheme = raw.get("id_scheme", cfg.get("id_scheme", "slug"))
        if self.id_scheme not in ("slug", "numeric"):
            raise RegistryError(
                f"{self.name}: unknown id_scheme {self.id_scheme!r} "
                f"(expected \"slug\" or \"numeric\")"
            )
        self.id_width = int(raw.get("id_width", cfg.get("id_width", 3)))
        # Literal text every fragment filename starts with, before the number
        # or date — e.g. "adr-" for records named adr-NNNN-short-title.md.
        # It is part of the filename only; it never appears in the identifier,
        # which already carries id_prefix.
        self.filename_prefix = raw.get("filename_prefix", "")
        self.fragments = raw.get("fragments")
        if not self.fragments:
            raise RegistryError(f"{self.name}: \"fragments\" directory is required")
        self.output = raw.get("output")
        self.assemble = raw.get("assemble", "always")
        if self.assemble not in ("always", "at-release"):
            raise RegistryError(
                f"{self.name}: unknown value {self.assemble!r} for \"assemble\" "
                f"(expected \"always\" or \"at-release\")"
            )
        if self.assemble == "at-release" and self.kind != "changelog":
            raise RegistryError(
                f"{self.name}: \"assemble\": \"at-release\" is for a changelog; "
                f"nothing else has a release that would assemble it"
            )
        self.categories = raw.get("categories", DEFAULT_CATEGORIES)
        self.required_fields = raw.get("required_fields", [])
        self.required_headings = raw.get("required_headings", [])
        self.comment = raw.get("comment", cfg.get("comment", "html"))
        if self.comment not in COMMENT_STYLES:
            raise RegistryError(
                f"{self.name}: unknown comment style {self.comment!r} "
                f"(expected one of {', '.join(sorted(COMMENT_STYLES))})"
            )
        self.regen_command = raw.get(
            "regen_command", cfg.get("regen_command", "make registry-generate")
        )
        self.rule_pointer = raw.get(
            "rule_pointer", cfg.get("rule_pointer", "the shared-registries rule file")
        )

    # -- paths ------------------------------------------------------------

    @property
    def fragments_dir(self) -> str:
        return os.path.join(self.root, self.fragments)

    @property
    def output_path(self) -> str | None:
        return os.path.join(self.root, self.output) if self.output else None

    def rel(self, path: str) -> str:
        return os.path.relpath(path, self.root)

    # -- identifiers ------------------------------------------------------

    @property
    def id_pattern(self) -> str:
        """Human-readable description of the identifier this registry expects."""
        if self.id_scheme == "slug":
            return f"{self.id_prefix}-YYYY-MM-DD-<slug>"
        return f"{self.id_prefix}-" + "N" * self.id_width

    def stem_regex(self) -> re.Pattern:
        head = re.escape(self.filename_prefix)
        if self.id_scheme == "slug":
            return re.compile(
                r"^%s(\d{4}-\d{2}-\d{2})-([a-z0-9]+(?:-[a-z0-9]+)*)$" % head
            )
        # The number is the identifier; the rest of the name is the author's.
        return re.compile(r"^%s(\d{%d})[-_](.+)$" % (head, self.id_width))

    def id_for(self, path: str) -> str:
        """Derive the identifier from the fragment filename.

        The filename is the *only* home of the identifier. Keeping it there is
        what makes collisions impossible under the slug scheme: two branches
        cannot add the same path without git raising an add/add conflict, which
        is loud. Storing the identifier a second time inside the fragment would
        reintroduce exactly the drift this design removes.
        """
        stem = os.path.splitext(os.path.basename(path))[0]
        if self.id_scheme == "numeric" and stem.startswith(self.filename_prefix) \
                and starts_with_date(stem[len(self.filename_prefix):]):
            # At width 4 the numeric pattern matches this name — the year as
            # the number, the month and day as the start of the slug — so it
            # has to be refused before the pattern is asked.
            year = stem[len(self.filename_prefix):][:4]
            raise RegistryError(
                f"{self.rel(path)}:1 — {stem!r} is named by date, and this registry "
                f"numbers its records.\n"
                f"  Read as a number it would be {self.id_prefix + '-' if self.id_prefix else ''}{year}"
                f" — the year — and the next `new` would count on from there.\n"
                f"  Rename it to {self._stem_hint()}; `registry_tool.py new "
                f"--registry {self.name} --title \"…\"` allocates the number.\n"
                f"  See {self.rule_pointer}."
            )
        match = self.stem_regex().match(stem)
        if not match:
            raise RegistryError(
                f"{self.rel(path)}:1 — malformed fragment name {stem!r}.\n"
                f"  Expected {self._stem_hint()} so the identifier reads "
                f"{self.id_pattern}.\n"
                f"  See {self.rule_pointer}."
            )
        # Under the slug scheme the identifier is the date AND slug; under the
        # numeric scheme only the number is, and the trailing slug is a
        # human-readable filename affordance that never appears in a citation.
        # Either way it comes from the captured groups, so a filename_prefix
        # stays out of the identifier.
        core = (
            f"{match.group(1)}-{match.group(2)}"
            if self.id_scheme == "slug"
            else match.group(1)
        )
        return f"{self.id_prefix}-{core}" if self.id_prefix else core

    def _stem_hint(self) -> str:
        head = self.filename_prefix
        if self.id_scheme == "slug":
            return f"{head}YYYY-MM-DD-<lowercase-slug>.md"
        return f"{head}<{self.id_width}-digit number>-<slug>.md"


def starts_with_date(text: str) -> bool:
    """True when text opens with `YYYY-MM-DD-`, a day that exists.

    This is what tells a date-named file from a numbered one. `2026-11-14-x`
    is a date; `2026-a-decision` is record 2026, `2026-10-principles` is
    record 2026 with a title that opens with a number, and `2026-13-45-x` is
    no day at all. Years outside 1900–2199 are numbers too: record 12 may be
    titled "10 11 migration".
    """
    match = re.match(r"(\d{4})-(\d{2})-(\d{2})-", text)
    if not match:
        return False
    year, month, day = (int(part) for part in match.groups())
    if not 1900 <= year <= 2199:
        return False
    try:
        _dt.date(year, month, day)
    except ValueError:
        return False
    return True


def load_registries(args) -> tuple[list[Registry], str, dict]:
    cfg, root = find_config(getattr(args, "config", None))
    declared = cfg.get("registries", [])
    if not declared:
        raise RegistryError(f"{CONFIG_NAME} declares no registries")
    registries = [Registry(raw, cfg, root) for raw in declared]
    wanted = getattr(args, "registry", None)
    if wanted:
        registries = [r for r in registries if r.name == wanted]
        if not registries:
            names = ", ".join(r.get("name", "?") for r in declared)
            # Not "unknown": a rule or a skill names this registry, and this
            # repository does not keep those records in the fragment layout.
            raise RegistryError(
                f"{CONFIG_NAME} declares no registry named {wanted!r} (declared: {names}). "
                f"If this repository keeps those records somewhere else, its constitution "
                f"says where; to keep them here, declare the registry in {CONFIG_NAME}."
            )
    return registries, root, cfg


# --------------------------------------------------------------------------
# fragment discovery and parsing
# --------------------------------------------------------------------------

def read_text(path: str, encoding: str = "utf-8") -> str:
    """The file's text. A file that is not UTF-8 is named, not a traceback."""
    with open(path, encoding=encoding) as fh:
        try:
            return fh.read()
        except UnicodeDecodeError as exc:
            shown = os.path.relpath(path)
            line = exc.object[:exc.start].count(b"\n") + 1
            source, copy = shlex.quote(shown), shlex.quote(shown + ".utf8")
            wide = exc.object[:2] in (b"\xff\xfe", b"\xfe\xff")  # what PowerShell 5 redirects into
            guess = "UTF-16" if wide else "WINDOWS-1252"  # ISO-8859-1 and the typographic signs it lacks
            raise RegistryError(
                f"{shown}:{line} — not UTF-8, the one encoding this tool reads.\n"
                f"  Convert the file and run this again. From {guess}, for instance:\n"
                f"      iconv -f {guess} -t UTF-8 {source} > {copy} && mv {copy} {source}"
            ) from None


def write_text(path: str, text: str) -> None:
    """Write an artifact in the line endings that it has."""
    with open(path, "rb") as fh:
        before = fh.read()
    crlf = before.count(b"\r\n") * 2 > before.count(b"\n")
    with open(path, "w", encoding="utf-8", newline="\r\n" if crlf else "\n") as fh:
        fh.write(text)


def split_lines(text: str) -> list[str]:
    """Only a newline ends a line. str.splitlines cuts at U+2028 and U+0085 too,
    which pasted text brings along."""
    lines = text.split("\n")
    return lines if lines[-1] else lines[:-1]


def hidden_blocks(lines: list[str]) -> list[tuple[int, int, str]]:
    """(first index, last index, "code" or "comment") of every closed code block
    and HTML comment. Nothing in one is a heading or an entry."""
    blocks: list[tuple[int, int, str]] = []
    at = 0
    while at < len(lines):
        last, kind = None, "code"
        fence = re.match(r"(\s*)(`{3,}|~{3,})[^`]*$", lines[at])
        if fence:
            for i in range(at + 1, len(lines)):
                text = lines[i].strip()
                if fence.group(1) and text and not lines[i][0].isspace():
                    break  # the bullet it stands in ends here, and the block with it
                if text.startswith(fence.group(2)) and not text.strip(fence.group(2)[0]):
                    last = i
                    break
        elif lines[at].lstrip().startswith("<!--"):
            kind = "comment"
            if "-->" in lines[at].lstrip()[4:]:
                last = at
            else:
                last = next((i for i in range(at + 1, len(lines)) if "-->" in lines[i]), None)
        if last is None:
            at += 1
        else:
            blocks.append((at, last, kind))
            at = last + 1
    return blocks


def hidden_lines(lines: list[str]) -> set[int]:
    return {i for first, last, _ in hidden_blocks(lines) for i in range(first, last + 1)}


def refuse_hidden(rel: str, lines: list[str], heading: re.Pattern, start: int = 0) -> None:
    """A block that nobody closed ends where the next one does. Name one that hides such a heading."""
    for first, last, kind in hidden_blocks(lines):
        at = next((i for i in range(first, last) if heading.match(lines[i])), None)
        inside = "\n".join(lines[first:last + 1]).lstrip()[4:].split("-->")[0]
        if first >= start and at is not None and (kind == "code" or "<!--" in inside):
            bare = kind == "code" and not lines[first].strip().strip("`~")
            raise RegistryError(
                f"{rel}:{first + 1} — the {'code block' if kind == 'code' else kind} that begins here goes on past "
                f"'{lines[at].strip()}' in line {at + 1}, so that heading is not read.\n"
                f"  Where line {at + 1} is a sample, or a comment in the code, indent it by two spaces. Otherwise close "
                f"the block above it"
                + (f"; if line {first + 1} was to end a block, indent it like the line that opened that one" if bare else "")
                + ". Then run adopt again. Nothing was changed."
            )


def _look_at(path: str) -> str:
    """Text to look for headings in, whatever its encoding. Never written back."""
    with open(path, encoding="utf-8", errors="replace") as fh:
        return fh.read()


# What a folder of decision records holds beside them: MADR's templates, under
# the names it gives them, and the index a documentation site asks for.
_BESIDE_RECORDS = re.compile(
    r"index\.md|(?:[a-z]+[-_])?template(?:-bare)?(?:-minimal)?\.md", re.IGNORECASE
)


def _is_fragment(name: str, kind: str = "entries") -> bool:
    """Underscore-prefixed and README files are scaffolding, not entries."""
    if not name.endswith(".md"):
        return False
    if kind == "documents" and _BESIDE_RECORDS.fullmatch(name):
        return False
    return not name.startswith("_") and not name.upper().startswith("README")


def fragment_paths(reg: Registry) -> list[str]:
    base = reg.fragments_dir
    if not os.path.isdir(base):
        return []
    found = []
    for name in os.listdir(base):
        if _is_fragment(name, reg.kind):
            found.append(os.path.join(base, name))
    return sorted(found)


def stray_fragment_paths(reg: Registry) -> list[str]:
    """Fragments nested in a subdirectory, where the generator will not see them.

    `fragment_paths` reads the top level only. A file one directory deeper is
    never assembled and never reported — the bullet simply never appears, with
    no conflict and no error. That silent loss is worth a gate, and it is the
    likely shape of a mistake for anyone who remembers the old category-per-
    directory layout.
    """
    base = reg.fragments_dir
    if not os.path.isdir(base):
        return []
    stray = []
    for current, _directories, files in os.walk(base):
        if os.path.abspath(current) == os.path.abspath(base):
            continue
        for name in files:
            if _is_fragment(name):
                stray.append(os.path.join(current, name))
    return sorted(stray)


def fragment_lines(path: str) -> list[str]:
    """The lines of a fragment, without a byte-order mark."""
    return split_lines(read_text(path, "utf-8-sig"))


def refuse_marker(reg: Registry, path: str, number: int, line: str, kinds: str = "BEGIN|END") -> None:
    """The region would end at its own end marker, and each generate would add
    what follows once more. In a changelog a second begin marker is damage."""
    quoted = re.search(rf"({kinds}) GENERATED: {re.escape(reg.name)}", line)
    if reg.output and quoted:
        raise RegistryError(
            f"{reg.rel(path)}:{number} — quotes the {quoted.group(1).lower()} marker of the generated region this "
            f"text goes into. Leave out the registry's name: 'the {quoted.group(1)} GENERATED marker'.\n"
            f"  See {reg.rule_pointer}."
        )


def parse_changelog_fragment(reg: Registry, path: str) -> dict[str, list[str]]:
    """Read one per-change fragment into {category: [bullet, ...]}.

    The file is a small readable document rather than a single line: a title
    naming the change, then one section per Keep a Changelog category it
    touches. That granularity is the point — a fragment is a unit of meaning
    ("what this change did"), not a line that happens to own an inode.

    Inside a section every line must be one of: a bullet (`- `, or `* ` / `+ `,
    rendered as `- `), an indented continuation of the bullet above, an HTML
    comment (one line or several), a blank line, or the next `## ` heading.
    Anything else would not reach the changelog, and used to vanish with every
    gate green — a `### Fixed` heading, an unindented second line of a bullet,
    a stray paragraph — so it is an error naming the line. A bullet keeps its
    blank lines, and a fenced code block in it its comments too.
    Before the first section, the title and notes for reviewers are allowed and
    never rendered.
    """
    known = {c.lower(): c for c in reg.categories}
    lines = fragment_lines(path)

    sections: dict[str, list[str]] = {}
    current: str | None = None
    bullets: list[str] = []
    comment_from: int | None = None
    fence = ""
    blank = ""

    def flush():
        if current and bullets:
            sections.setdefault(current, []).extend(bullets)

    def opened(text: str) -> str:
        match = re.match(r"(`{3,}|~{3,})[^`]*$", text)
        return match.group(1) if match else ""

    def rendered(index: int, text: str) -> str:
        refuse_marker(reg, path, index, text)
        return text.rstrip()

    def dropped(index: int, why: str) -> RegistryError:
        return RegistryError(
            f"{reg.rel(path)}:{index} — {why}; as written it would never reach "
            f"the changelog.\n  See {reg.rule_pointer}."
        )

    for index, raw in enumerate(lines, start=1):
        if fence and (raw[:1].isspace() or not raw):
            bullets[-1] += "\n" + rendered(index, raw)
            if raw.strip().startswith(fence) and not raw.strip().strip(fence[0]):
                fence = ""
            continue
        fence = ""  # as in Markdown, a line that is not indented ends the block
        stripped = raw.strip()
        if comment_from is not None or stripped.startswith("<!--"):
            # Authoring guidance, never rendered. What a bullet says behind it is.
            if comment_from is None:
                comment_from, stripped = index, stripped[4:]
            while comment_from is not None and "-->" in stripped:
                comment_from, stripped = None, stripped.split("-->", 1)[1].strip()
                if stripped.startswith("<!--"):
                    comment_from, stripped = index, stripped[4:]
            if comment_from is not None or not (stripped and bullets and raw[:1].isspace()):
                continue
            raw = raw[:len(raw) - len(raw.lstrip())] + stripped
        if not stripped:
            blank = "\n"
            continue
        if re.match(r"#{3,6}\s", stripped):
            raise dropped(
                index,
                f"'{stripped}' — only '## <category>' headings are read, so this "
                f"heading and the bullets under it would be filed under the "
                f"section above (or nowhere). Write '## {stripped.lstrip('#').strip()}'",
            )
        if raw.startswith("# ") and current is None:
            continue  # the title; readability only, never rendered
        if raw.startswith("## "):
            flush()
            bullets = []
            heading = raw[3:].strip()
            if heading.lower() not in known:
                raise RegistryError(
                    f"{reg.rel(path)}:{index} — unknown category "
                    f"'{heading}'.\n"
                    f"  Expected one of: {', '.join(reg.categories)}.\n"
                    f"  See {reg.rule_pointer}."
                )
            current = known[heading.lower()]
            continue
        if raw[:2] in ("- ", "* ", "+ "):
            if current is None:
                raise RegistryError(
                    f"{reg.rel(path)}:{index} — bullet before any category "
                    f"heading; it would never reach the changelog.\n"
                    f"  Add a '## <category>' heading above it "
                    f"({', '.join(reg.categories)}).\n"
                    f"  See {reg.rule_pointer}."
                )
            bullets.append(rendered(index, raw[2:]))
            fence, blank = opened(raw[2:].strip()), ""
        elif bullets and raw[:1].isspace():
            # Only an INDENTED line continues the bullet above it. Anything
            # else — prose, a stray comment — is not swept into the changelog,
            # which is how the template's own guidance used to leak into it.
            bullets[-1] += blank + "\n" + rendered(index, raw)
            fence, blank = opened(stripped), ""
        elif current is None:
            continue  # notes under the title, before the first section
        elif bullets:
            raise dropped(
                index,
                "this line follows a bullet but is not indented, so it does not "
                "continue it. Indent it by two spaces, or make it a '- ' bullet",
            )
        else:
            raise dropped(
                index,
                f"this line sits in the '{current}' section but is not a '- ' "
                f"bullet. Make it one, or move it above the first '## ' heading "
                f"as a note",
            )
    if comment_from is not None:
        raise dropped(comment_from, "this comment is never closed with '-->', so everything after it is swallowed")
    flush()
    return sections


def _after_front_matter(lines: list[str]) -> int:
    """The index of the first line under a closed `---` block, else 0."""
    if lines and lines[0].rstrip() == "---":
        for index, line in enumerate(lines[1:], 1):
            if line.rstrip() == "---":
                return index + 1
    return 0


def _has_section(body: str, heading: str) -> bool:
    return bool(re.search(rf"^##\s+{re.escape(heading)}", body, re.M))


def read_fragment(reg: Registry, path: str) -> tuple[str, str]:
    """Return (title, body). The first level-1 heading is the title."""
    lines = fragment_lines(path)
    if reg.kind != "changelog":  # of a changelog's file only the bullets are rendered
        for number, line in enumerate(lines, 1):
            refuse_marker(reg, path, number, line, "END")
    title = None
    body_start = 0
    start = _after_front_matter(lines) if reg.kind == "documents" else 0
    for index, line in enumerate(lines[start:], start):
        if line.startswith("# "):
            title = line[2:].strip()
            body_start = index + 1
            break
        if line.strip():
            break
    if not title:
        raise RegistryError(
            f"{reg.rel(path)}:1 — fragment has no title.\n"
            f"  The first line must be a level-1 heading: '# <title>'.\n"
            f"  See {reg.rule_pointer}."
        )
    return title, "\n".join(lines[body_start:]).strip("\n")


def sort_key(reg: Registry, path: str):
    stem = os.path.splitext(os.path.basename(path))[0]
    if reg.id_scheme == "numeric":
        match = reg.stem_regex().match(stem)
        return (int(match.group(1)), stem) if match else (10**9, stem)
    return (stem,)


# --------------------------------------------------------------------------
# rendering
# --------------------------------------------------------------------------

def markers(reg: Registry) -> tuple[str, str]:
    open_tag, close_tag = COMMENT_STYLES[reg.comment]
    begin = (
        f"{open_tag}BEGIN GENERATED: {reg.name} — do not edit inside this region. "
        f"Add a file under {reg.fragments}/ and run `{reg.regen_command}`.{close_tag}"
    )
    end = f"{open_tag}END GENERATED: {reg.name}{close_tag}"
    return begin, end


def region_to_add(reg: Registry) -> str:
    begin, end = markers(reg)
    return f"  If it has none, add these two lines, with nothing between them:\n    {begin}\n    {end}\n"


def render(reg: Registry) -> str:
    """Assemble the fragments into the body of the managed region."""
    paths = sorted(fragment_paths(reg), key=lambda p: sort_key(reg, p))
    if reg.kind == "changelog":
        entries = _render_changelog(reg, paths)  # also where they wait: it names what it cannot read
        return waiting_line(reg) if reg.assemble == "at-release" else entries
    blocks = []
    for path in paths:
        title, body = read_fragment(reg, path)
        entry_id = reg.id_for(path)
        block = f"## {entry_id}: {title}"
        if body:
            block += f"\n\n{body}"
        # A closing line unique to this entry. When two branches each add an
        # entry, git's union merge trims lines that are identical at the edges
        # of the conflict region — and template-driven entries routinely end
        # with the same line (a default **Related:** link, say). Without a
        # unique last line the two entries collapse into each other and one
        # loses its tail, silently. The heading already makes the first line
        # unique; this makes the last one unique too.
        block += f"\n\n<!-- end: {entry_id} -->"
        blocks.append(block)
    return "\n\n".join(blocks)


def waiting_line(reg: Registry) -> str:
    """What stands under [Unreleased] while the entries wait for the release.

    The same words in every branch, so no two pull requests change this file.
    """
    return f"Changes since the last release are in `{reg.fragments}/`, one file each."


def own_line(reg: Registry, line: str) -> bool:
    """One that the tool writes around the entries, so nobody's text."""
    begin, end = markers(reg)
    anchors = [f"<!-- category: {category} -->" for category in reg.categories]
    return (line.startswith((begin.split("—")[0], end)) or line.rstrip() in anchors + [waiting_line(reg)]
            or bool(re.match(r"<!-- end: \S+ -->\s*$", line)))


def _render_changelog(reg: Registry, paths: list[str]) -> str:
    by_category: dict[str, list[str]] = {}
    for path in paths:
        for category, bullets in parse_changelog_fragment(reg, path).items():
            by_category.setdefault(category, []).extend(bullets)
    sections = []
    for category in reg.categories:
        # Every category gets an anchor line, ALWAYS, even when empty — an
        # HTML comment, so nothing shows when rendered. It is merge context:
        # when two branches each add bullets to two categories, git sees one
        # contiguous change per branch and union merge appends the second
        # branch's whole block after the first branch's LAST section, filing
        # its earlier bullets under the wrong heading. With a stable anchor
        # between categories, each category is its own hunk and bullets can
        # only ever land under their own heading.
        block = f"<!-- category: {category} -->"
        bullets = by_category.get(category)
        if bullets:
            body = "\n".join(f"- {b}" for b in bullets)
            block += f"\n### {category}\n\n{body}"
        sections.append(block)
    return "\n\n".join(sections)


def extract_region(reg: Registry, text: str) -> str | None:
    """The lines between the BEGIN and END markers, or None if absent."""
    lines = split_lines(text)
    begin = end = None
    for index, line in enumerate(lines):
        if begin is None and f"BEGIN GENERATED: {reg.name}" in line:
            begin = index
        elif begin is not None and f"END GENERATED: {reg.name}" in line:
            end = index
            break
    if begin is None or end is None:
        return None
    return "\n".join(lines[begin + 1:end])


def _normalise(lines: list[str]) -> str:
    """Trailing whitespace and runs of blank lines carry no meaning."""
    out: list[str] = []
    for line in lines:
        line = line.rstrip()
        if not line and out and not out[-1]:
            continue
        out.append(line)
    while out and not out[0]:
        out.pop(0)
    while out and not out[-1]:
        out.pop()
    return "\n".join(out)


def canonical(reg: Registry, region: str) -> list[tuple[str, str]]:
    """What a generated region SAYS, independent of order and spacing.

    A union merge keeps both branches' generated blocks but not in canonical
    order, and it drops the blank line between them. Byte-equality would fail
    on every concurrent merge and demand a regenerate commit each time — a
    round-trip on every pair, which is most of the friction this whole layout
    exists to remove. So the drift check compares meaning: the same entries
    with the same content, in any order. Returned as a SORTED LIST rather than
    a dict so that a duplicated heading with two different bodies — the
    edit-versus-edit case union merge hides — shows up as two items and fails.
    """
    items: list[tuple[str, str]] = []
    if reg.kind == "changelog":
        category = None
        bullets: list[str] = []

        def flush():
            for bullet in bullets:
                items.append((category or "", _normalise(split_lines(bullet))))

        for line in split_lines(region):
            if line.startswith("<!-- category: "):
                continue
            if line.startswith("### "):
                flush()
                category, bullets = line[4:].strip(), []
            elif line.startswith("- "):
                bullets.append(line[2:])
            elif bullets and line[:1].isspace() and line.strip():
                bullets[-1] += "\n" + line
        flush()
    else:
        heading = None
        body: list[str] = []
        for line in split_lines(region):
            if line.startswith("<!-- end: "):
                continue
            if line.startswith("## "):
                if heading is not None:
                    items.append((heading, _normalise(body)))
                heading, body = line[3:].strip(), []
            elif heading is not None:
                body.append(line)
        if heading is not None:
            items.append((heading, _normalise(body)))
    return sorted(items)


def held_bullets(reg: Registry) -> dict[str, str]:
    """Each unreleased bullet, and the fragment that holds it."""
    return {
        bullet: reg.rel(path)
        for path in fragment_paths(reg)
        for bullets in parse_changelog_fragment(reg, path).values()
        for bullet in bullets
    }


def changelog_layout_problems(reg: Registry, text: str) -> list[str]:
    """What a merge (or a hand edit) left OUTSIDE a changelog's generated region.

    The drift check compares the region with the fragments, and that is the
    whole of what it used to see. Union merge can damage the file around it:

      * a release and a parallel fragment merge cleanly, and git — aligning the
        old region with the new release section — files the parallel bullet
        under the RELEASED version as well. After the next generate the region
        is right again and the gate green, while an immutable section claims a
        change it did not ship;
      * the same merge can copy an END marker into the released section;
      * a bullet written by hand under [Unreleased], above or below the region.

    Each is reported with its line and what to delete.
    """
    lines = split_lines(text)
    hidden = hidden_lines(lines)
    # A block that nobody closed must not hide a release, so only "# text" is left out in one.
    versions = [i for i, l in enumerate(lines) if VERSION_HEADING.match(l)
                and (i not in hidden or l.startswith("## ") or VERSION_NUMBER.match(l))]
    rel = reg.rel(reg.output_path)
    problems: list[str] = []

    begins = [i for i, l in enumerate(lines) if f"BEGIN GENERATED: {reg.name}" in l]
    ends = [i for i, l in enumerate(lines) if f"END GENERATED: {reg.name}" in l]
    for kind, found in (("BEGIN", begins), ("END", ends)):
        for extra in found[1:]:
            problems.append(
                f"{rel}:{extra + 1} — a second {kind} GENERATED marker; a merge "
                f"copied it out of the generated region. Delete this line."
            )
    if not begins or not ends or ends[0] < begins[0]:
        return problems
    begin, end = begins[0], ends[0]

    # [Unreleased] holds the generated region and nothing else.
    heading = next((i for i in range(begin - 1, -1, -1) if lines[i].startswith("## ")), None)
    after = [i for i in versions if i > end]
    outside = list(range(heading + 1, begin)) if heading is not None else []
    outside += range(end + 1, after[0] if after else len(lines))
    for i in outside:
        if i not in hidden and lines[i][:2] in ("- ", "* ", "+ ") and not RULE_LINE.match(lines[i]):
            problems.append(
                f"{rel}:{i + 1} — a bullet outside the generated region, where no "
                f"fragment produces it: written by hand or left by a merge. Put it "
                f"in a fragment under {reg.fragments}/ and delete this line."
            )

    # The newest release must not hold a bullet whose fragment is unreleased. A
    # heading such as "# Older releases" ends [Unreleased] and is no release.
    release = next((i for i in after if lines[i].startswith("##") or VERSION_LINE.match(lines[i])), None)
    if release is not None:
        live = {bullet.split("\n")[0].strip(): path for bullet, path in held_bullets(reg).items()}
        stop = next((i for i in versions if i > release), len(lines))
        heading_at, heading_bullets = None, 0
        # Only a section `release` wrote (it carries the category anchors) is
        # known never to hold an empty heading; a hand-written one may.
        written_by_release = any(lines[i].startswith("<!-- category: ") for i in range(release + 1, stop))

        def empty_heading():
            if written_by_release and heading_at is not None and heading_bullets == 0:
                problems.append(
                    f"{rel}:{heading_at + 1} — '{lines[heading_at].strip()}' in the released "
                    f"section has no bullet under it; release never writes one, a merge "
                    f"did. Delete this line."
                )

        for i in range(release + 1, stop):
            if lines[i].startswith("### ") and i not in hidden:
                empty_heading()
                heading_at, heading_bullets = i, 0
            elif lines[i].startswith("- "):
                heading_bullets += 1
                fragment = live.get(lines[i][2:].strip()) if i not in hidden else None
                if fragment:
                    last = i
                    for j in range(i + 1, stop):
                        if lines[j][:1].isspace() and lines[j].strip():
                            last = j
                        elif lines[j].strip():
                            break
                    which = f"lines {i + 1}–{last + 1}" if last > i else "this line"
                    problems.append(
                        f"{rel}:{i + 1} — '{lines[i][2:].strip()[:60]}' sits in the "
                        f"released section '{lines[release].strip()}', and {fragment} "
                        f"holds it as unreleased. If a merge with a parallel release put it "
                        f"there, delete {which} (and the '### ' heading if nothing else "
                        f"is left under it) — the bullet stays under [Unreleased]. If that "
                        f"release did ship a change in the same words, leave the section as "
                        f"it is and reword the bullet in {fragment}."
                    )
        empty_heading()
    return problems


def splice(reg: Registry, existing: str, body: str) -> str:
    """Replace the managed region of `existing` with `body`."""
    begin, end = markers(reg)
    lines = split_lines(existing)
    begin_index = end_index = None
    for index, line in enumerate(lines):
        if begin_index is None and f"BEGIN GENERATED: {reg.name}" in line:
            begin_index = index
        elif f"END GENERATED: {reg.name}" in line:
            end_index = index
            break
    if begin_index is None or end_index is None:
        raise RegistryError(
            f"{reg.rel(reg.output_path)}:1 — the generated region is missing.\n"
            f"  If the file has entries already, this moves them into {reg.fragments}/ and adds the region:\n"
            f"    {TOOL_COMMAND} adopt --registry {reg.name}\n"
            f"{region_to_add(reg)}  See {reg.rule_pointer}."
        )
    inner = [begin] + ([""] + split_lines(body) + [""] if body else [""]) + [end]
    return "\n".join(lines[:begin_index] + inner + lines[end_index + 1:]) + "\n"


def lines_no_fragment_holds(reg: Registry, current: str, updated: str) -> list[str]:
    """`<file>:<line>: <text>` of each line that regenerating deletes for good.

    Somebody typed the line into the region, or it is the old text of a fragment
    that has changed or is gone. The file does not say which, so the messages
    name the line and leave the answer to the reader. A bullet that stands in
    the newest release is not lost: a branch cut before that release still has
    it in its region.
    """
    def bare(line: str) -> str:
        return re.sub(r"^[-*+] ", "", line.strip())

    after = split_lines(updated)
    end = next(i for i, line in enumerate(after) if f"END GENERATED: {reg.name}" in line)
    sections = [i for i in range(end, len(after)) if after[i].startswith("## ")]
    kept = {bare(line) for line in after[:sections[1] if len(sections) > 1 else len(after)]}
    kept |= {f"### {category}" for category in reg.categories}
    kept.add(waiting_line(reg))  # the tool's own, also after the setting is gone
    if reg.assemble == "at-release":  # the files hold the entries
        kept |= {bare(line) for line in split_lines(_render_changelog(reg, fragment_paths(reg)))}

    held_by_none, inside = [], False
    for number, line in enumerate(split_lines(current), start=1):
        if f"END GENERATED: {reg.name}" in line and inside:
            break
        if f"BEGIN GENERATED: {reg.name}" in line:
            inside = True
        elif inside and bare(line) and bare(line) not in kept and not own_line(reg, line):
            held_by_none.append(f"{reg.rel(reg.output_path)}:{number}: {line.rstrip()}")
    return held_by_none


def unheld_message(reg: Registry, unheld: list[str], what_happens: str) -> str:
    return (
        f"these lines are in no file under {reg.fragments}/, {what_happens}:\n"
        + "".join(f"    {line}\n" for line in unheld)
        + f"  To keep a line that somebody typed here, put it into a file under {reg.fragments}/:\n"
        f"    {TOOL_COMMAND} new --registry {reg.name} --title \"…\"\n"
        f"  The old text of a fragment that has changed or is gone needs no saving."
    )


# --------------------------------------------------------------------------
# subcommands
# --------------------------------------------------------------------------

# Latin letters that NFKD does not decompose, so the ASCII step below would drop
# them outright: "Straße" became "strae", "Łódź" "odz". Accented letters need no
# entry — NFKD splits them into base letter + mark ("Röt" -> "rot").
_TRANSLITERATE = str.maketrans({
    "ß": "ss", "ẞ": "SS", "æ": "ae", "Æ": "AE", "œ": "oe", "Œ": "OE",
    "ø": "o", "Ø": "O", "ł": "l", "Ł": "L", "đ": "d", "Đ": "D",
    "ð": "d", "Ð": "D", "þ": "th", "Þ": "TH", "ı": "i",
})


def slugify(text: str, limit: int = 56) -> str:
    normalized = unicodedata.normalize("NFKD", text.translate(_TRANSLITERATE))
    ascii_only = normalized.encode("ascii", "ignore").decode("ascii").lower()
    slug = re.sub(r"[^a-z0-9]+", "-", ascii_only).strip("-")
    if len(slug) > limit:
        slug = slug[:limit].rsplit("-", 1)[0] or slug[:limit]
    return slug.strip("-")


def next_number(reg: Registry) -> str:
    """Allocate the next free number by scanning the working tree.

    This sees only the local checkout: two branches open at the same time will
    both be handed the same number. That race is intentional to leave visible —
    it is why the `check` gate exists, and why the slug scheme is the default.
    """
    highest = 0
    head = re.escape(reg.filename_prefix)
    for path in fragment_paths(reg):
        stem = os.path.splitext(os.path.basename(path))[0]
        # A date-named file is not record number <year>. `check` reports it;
        # the allocator must not count on from it in the meantime.
        if stem.startswith(reg.filename_prefix) and starts_with_date(stem[len(reg.filename_prefix):]):
            continue
        match = re.match(head + r"(\d+)[-_]", stem)
        if match:
            highest = max(highest, int(match.group(1)))
    return str(highest + 1).zfill(reg.id_width)


def fragment_template(reg: Registry, title: str, category: str | None = None) -> str:
    if reg.kind == "changelog":
        first = category or reg.categories[0]
        others = ", ".join(c for c in reg.categories if c != first)
        return (
            f"# {title}\n\n"
            f"## {first}\n\n"
            f"- <what an operator will observe after the deploy>\n\n"
            f"<!-- One section per category this change touches. Others "
            f"available: {others}. Delete this comment. -->\n"
        )
    lines = [f"# {title}", ""]
    for field in reg.required_fields:
        lines.append(f"**{field}:** <fill in>")
        lines.append("")
    for heading in reg.required_headings:
        lines.append(f"## {heading}")
        lines.append("")
        lines.append("<fill in>")
        lines.append("")
    return "\n".join(lines).rstrip("\n") + "\n"


def cmd_new(args) -> int:
    registries, _, _ = load_registries(args)
    reg = registries[0]
    if len(registries) > 1:
        raise RegistryError("--registry is required for `new`")

    slug = args.slug or slugify(args.title)
    if not slug or not SLUG_RE.match(slug):
        raise RegistryError(
            f"cannot derive a usable slug from {args.title!r}; pass --slug explicitly"
        )

    if reg.id_scheme == "slug":
        date = args.date or _dt.date.today().isoformat()
        if not DATE_RE.match(date):
            raise RegistryError(f"--date must be YYYY-MM-DD, got {date!r}")
        stem = f"{reg.filename_prefix}{date}-{slug}"
    else:
        stem = f"{reg.filename_prefix}{next_number(reg)}-{slug}"

    directory = reg.fragments_dir
    category = None
    if reg.kind == "changelog":
        # One fragment per change, holding every category that change touches.
        # --category only seeds the first section; the rest are added by hand,
        # because a change that spans categories is one unit of work and reads
        # better as one file than as three.
        if args.category:
            match = [c for c in reg.categories if c.lower() == args.category.lower()]
            if not match:
                raise RegistryError(
                    f"unknown category {args.category!r} "
                    f"(expected one of: {', '.join(reg.categories)})"
                )
            category = match[0]
        # Changelog entries are never cited by identifier, so they always use a
        # date-slug name regardless of the project's identifier scheme.
        date = args.date or _dt.date.today().isoformat()
        stem = f"{date}-{slug}"

    os.makedirs(directory, exist_ok=True)
    path = os.path.join(directory, f"{stem}.md")
    if os.path.exists(path):
        raise RegistryError(f"{reg.rel(path)} already exists — pick a different --slug")
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(fragment_template(reg, args.title, category))

    print(reg.rel(path))
    if reg.kind != "changelog" and reg.id_prefix:
        print(f"identifier: {reg.id_for(path)}", file=sys.stderr)
    if reg.id_scheme == "numeric" and reg.kind != "changelog":
        print(
            "note: the number was allocated from this checkout only; a branch "
            "opened in parallel may claim the same one. `check` is the backstop.",
            file=sys.stderr,
        )
    return 0


def cmd_generate(args) -> int:
    registries, _, _ = load_registries(args)
    failures = noted = 0
    for reg in registries:
        if not reg.output_path:
            continue  # one file per entry — nothing to assemble
        if not os.path.isfile(reg.output_path):
            raise RegistryError(
                f"{reg.rel(reg.output_path)} does not exist.\n"
                f"  Install it from the starter kit, or create it with the "
                f"generated-region markers in place.\n"
                f"  If this project goes without it, delete the \"{reg.name}\" registry from {CONFIG_NAME}, and "
                f"correct what the constitution says about it."
            )
        current = read_text(reg.output_path)
        updated = splice(reg, current, render(reg))
        unheld = lines_no_fragment_holds(reg, current, updated)
        # Outside the region regenerating repairs nothing, so these fail in
        # both modes: `make registry-generate` must not turn the gate green.
        layout = changelog_layout_problems(reg, updated) if reg.kind == "changelog" else []
        for problem in layout:
            failures += 1
            print(f"FAIL: {problem}", file=sys.stderr)
        if args.check:
            if current != updated:
                before = extract_region(reg, current)
                after = extract_region(reg, updated)
                if (
                    before is not None
                    and after is not None
                    and canonical(reg, before) == canonical(reg, after)
                    and current.replace(before, "", 1) == updated.replace(after, "", 1)
                    and not layout
                ):
                    # Same entries, same content, same surroundings — only the
                    # order or spacing inside the region differs. That is what
                    # a union merge leaves behind, and it is not drift.
                    if unheld:
                        noted += 1
                        print("NOTE: " + unheld_message(
                            reg, unheld, f"and the next `{reg.regen_command}` deletes them"))
                        continue
                    print(
                        f"OK: {reg.rel(reg.output_path)} matches its fragments "
                        f"(order/spacing is non-canonical after a merge; the "
                        f"next `{reg.regen_command}` will normalise it)"
                    )
                    continue
                failures += 1
                print(
                    f"FAIL: {reg.rel(reg.output_path)} is out of date with "
                    f"{reg.fragments}/",
                    file=sys.stderr,
                )
                diff = difflib.unified_diff(
                    current.splitlines(True),
                    updated.splitlines(True),
                    fromfile=f"{reg.rel(reg.output_path)} (committed)",
                    tofile=f"{reg.rel(reg.output_path)} (regenerated)",
                    n=2,
                )
                sys.stderr.writelines(diff)
                if unheld:
                    print("  BEFORE YOU REGENERATE: " + unheld_message(
                        reg, unheld, "and regenerating deletes them"), file=sys.stderr)
                print(
                    f"  {'Then run' if unheld else 'Run'} `{reg.regen_command}` and commit the "
                    f"result. See {reg.rule_pointer}.",
                    file=sys.stderr,
                )
        elif current != updated:
            write_text(reg.output_path, updated)
            print(f"regenerated {reg.rel(reg.output_path)}")
            if unheld:
                print(f"NOTE: these lines were in no file under {reg.fragments}/, and are gone now:\n"
                      + "".join(f"    {line}\n" for line in unheld)
                      + "  The old text of an entry you changed or removed needs no saving. A line that\n"
                      f"  somebody typed there does. Put it into a file under {reg.fragments}/:\n"
                      f"    {TOOL_COMMAND} new --registry {reg.name} --title \"…\"", file=sys.stderr)
    if args.check and failures == 0 and noted == 0:
        print("OK: every generated registry artifact matches its fragments")
    return 1 if failures else 0


def load_allowlist(root: str) -> set[frozenset]:
    """Sanctioned duplicate pairs, keyed on the FILENAME PAIR — never on the
    identifier. A number-keyed entry would read as "this number is exempt" and
    would silently tolerate a *third* file joining a legacy pair, which is the
    exact drift the gate exists to catch."""
    path = os.path.join(root, ALLOWLIST_NAME)
    pairs: set[frozenset] = set()
    if not os.path.isfile(path):
        return pairs
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            line = line.split("#", 1)[0].strip()
            if not line:
                continue
            parts = line.split()
            if len(parts) != 2:
                raise RegistryError(
                    f"{ALLOWLIST_NAME}: each line must name exactly two "
                    f"fragment paths, got: {line}"
                )
            pairs.add(frozenset(parts))
    return pairs


def changelog_fragment_problems(reg: Registry) -> list[str]:
    """What is wrong with the fragments of a changelog.

    Bullets carry no identifier; the path is the only key, and git already
    guarantees paths are unique. What can go wrong instead is placement: a
    fragment under a mistyped category directory is never scanned by the
    generator, so the bullet simply never appears — no conflict, no error, no
    missing-line symptom. That is the silent loss this whole design exists to
    remove, so every file under the tree is looked at, not only the ones the
    generator would find. `release` asks too: it makes what it reads permanent.
    """
    problems = []
    for path in fragment_paths(reg):
        try:
            read_fragment(reg, path)
            sections = parse_changelog_fragment(reg, path)
        except RegistryError as exc:
            problems.append(str(exc))
            continue
        if any("<what an operator" in b for bs in sections.values() for b in bs):
            problems.append(
                f"{reg.rel(path)}:1 — still contains the template "
                f"placeholder bullet. Replace it with what changed. "
                f"See {reg.rule_pointer}."
            )
        if not sections:
            problems.append(
                f"{reg.rel(path)}:1 — no bullets under any "
                f"category, so this fragment contributes nothing.\n"
                f"  Add '## <category>' with at least one '- ' bullet, "
                f"or delete the file. See {reg.rule_pointer}."
            )
    for path in stray_fragment_paths(reg):
        problems.append(
            f"{reg.rel(path)}:1 — this fragment is nested in a "
            f"subdirectory, where the generator never looks, so its "
            f"bullets would silently never reach the changelog.\n"
            f"  Move it directly into {reg.fragments}/ and put the "
            f"category as a '## ' heading inside the file.\n"
            f"  See {reg.rule_pointer}."
        )
    return problems


def cmd_check(args) -> int:
    registries, root, _ = load_registries(args)
    allowlist = load_allowlist(root)
    failures = 0

    for reg in registries:
        paths = fragment_paths(reg)
        if reg.kind == "changelog":
            for problem in changelog_fragment_problems(reg):
                failures += 1
                print(f"FAIL: {problem}", file=sys.stderr)
            continue

        if reg.kind == "entries":
            for path in stray_fragment_paths(reg):
                print(
                    f"NOTE: {reg.rel(path)} is in a subdirectory, where the generator never looks, so "
                    f"{reg.output} does not have it. Move it directly into {reg.fragments}/.",
                    file=sys.stderr,
                )

        # 1. SHAPE first. A digit-count variant (ISSUE-7 next to ISSUE-007)
        #    walks straight past a uniqueness test that only compares numbers,
        #    so the shape assertion has to come first or it buys nothing.
        seen: dict[str, list[str]] = {}
        for path in paths:
            try:
                entry_id = reg.id_for(path)
            except RegistryError as exc:
                failures += 1
                print(f"FAIL: {exc}", file=sys.stderr)
                continue
            seen.setdefault(entry_id, []).append(path)
            try:
                _, body = read_fragment(reg, path)
            except RegistryError as exc:
                failures += 1
                print(f"FAIL: {exc}", file=sys.stderr)
                continue
            if "<fill in>" in body:
                failures += 1
                print(
                    f"FAIL: {reg.rel(path)}:1 — still contains the template "
                    f"placeholder '<fill in>'. Complete or delete the field. "
                    f"See {reg.rule_pointer}.",
                    file=sys.stderr,
                )
            for field in reg.required_fields:
                if f"**{field}:**" not in body:
                    failures += 1
                    print(
                        f"FAIL: {reg.rel(path)}:1 — missing required field "
                        f"**{field}:**. See {reg.rule_pointer}.",
                        file=sys.stderr,
                    )
            for heading in reg.required_headings:
                if not _has_section(body, heading):
                    failures += 1
                    print(
                        f"FAIL: {reg.rel(path)}:1 — missing required section "
                        f"'## {heading}'. See {reg.rule_pointer}.",
                        file=sys.stderr,
                    )

        # 2. Then uniqueness.
        for entry_id, owners in sorted(seen.items()):
            if len(owners) < 2:
                continue
            rels = sorted(reg.rel(p) for p in owners)
            if len(rels) == 2 and frozenset(rels) in allowlist:
                print(
                    f"note: {entry_id} is a sanctioned duplicate pair "
                    f"({', '.join(rels)})",
                    file=sys.stderr,
                )
                continue
            failures += 1
            print(
                f"FAIL: duplicate identifier {entry_id} claimed by "
                f"{len(rels)} fragments:",
                file=sys.stderr,
            )
            for rel in rels:
                print(f"  {rel}:1", file=sys.stderr)
            print(
                "  Identifiers are citation targets: renaming one after it has "
                "been cited breaks the citation.\n"
                "  Rename the fragment that has NOT been merged yet, then "
                f"regenerate. See {reg.rule_pointer}.",
                file=sys.stderr,
            )

    if failures == 0:
        print("OK: registry identifiers are well-shaped and unique")
    return 1 if failures else 0


def cmd_release(args) -> int:
    registries, _, _ = load_registries(args)
    if len(registries) != 1:
        raise RegistryError("--registry is required for `release`")
    reg = registries[0]
    if reg.kind != "changelog":
        raise RegistryError(f"`release` applies to changelog registries, not {reg.kind}")

    date = args.date or _dt.date.today().isoformat()
    if not DATE_RE.match(date):
        raise RegistryError(f"--date must be YYYY-MM-DD, got {date!r}")

    paths = sorted(fragment_paths(reg), key=lambda p: sort_key(reg, p))
    if not paths:
        raise RegistryError(
            f"{reg.fragments}/ holds no entries — there is nothing to release."
        )
    problems = changelog_fragment_problems(reg)
    if problems:
        raise RegistryError(
            "refusing to release these fragments — a release would make them "
            "permanent:\n  " + "\n  ".join(problems)
        )
    body = _render_changelog(reg, paths)

    current = read_text(reg.output_path)
    version = args.version.strip()
    if not version:
        raise RegistryError("--version is empty")
    released = re.compile(rf"(?!\S+\s+(?i:unreleased))(?:##?\s+(?:[\w@/.-]+\s+)?|###\s+)[\W_]*[vV]?"
                          rf"{re.escape(version.lstrip('vV'))}(?!_*[^\W_]|[.+-])")
    hidden = hidden_lines(split_lines(current))
    for number, line in enumerate(split_lines(current), 1):
        if number - 1 not in hidden and released.match(line):
            raise RegistryError(
                f"{reg.rel(reg.output_path)}:{number} — '{line.strip()}' is released already. "
                f"A release is not edited: pass the next version. If that heading is no release, reword it."
            )
    damage = changelog_layout_problems(reg, current)
    if damage:
        raise RegistryError(
            "refusing to release on top of a damaged changelog — a release would "
            "make it permanent:\n  " + "\n  ".join(damage)
        )
    lines = split_lines(current)
    end_index = next(
        (i for i, line in enumerate(lines) if f"END GENERATED: {reg.name}" in line),
        None,
    )
    if end_index is None:
        raise RegistryError(
            f"{reg.rel(reg.output_path)}:1 — generated region not found; "
            f"run `{reg.regen_command}` first."
        )

    unheld = lines_no_fragment_holds(reg, current, splice(reg, current, body))
    if unheld:
        raise RegistryError(
            "refusing to release: " + unheld_message(reg, unheld, "and a release would drop them")
            + f"\n  Then run `{reg.regen_command}`, and release again."
        )

    dash = re.search(r"(?m)^##\s+\[?[vV]?\d[^\s\]]*\]?\s+([-–—])\s+\d{4}-\d\d-\d\d", current)
    heading = f"## [{version}] {dash.group(1) if dash else '—'} {date}"
    section = ["", heading, ""] + split_lines(body)
    write_text(reg.output_path, "\n".join(lines[: end_index + 1] + section + lines[end_index + 1:]) + "\n")

    # Promotion consumes the fragments. A branch that appended one in parallel
    # still holds its own file, so its bullet reappears under [Unreleased] on
    # the next generate instead of being merged into a section that moved.
    for path in paths:
        os.remove(path)

    current = read_text(reg.output_path)
    write_text(reg.output_path, splice(reg, current, render(reg)))

    print(f"released {version} ({len(paths)} entries promoted)")
    if re.search(r"(?mi)^\[unreleased\]:\s", current) and f"\n[{version}]:" not in current:
        print(f"NOTE: the version links at the end of {reg.rel(reg.output_path)} are yours to update: "
              f"[Unreleased] starts at the version before, and [{version}] has none.")
    return 0


def _infer_numbered_convention(paths: list[str]) -> tuple[str, int] | None:
    """From existing filenames, the (filename_prefix, id_width) they all share.

    Recognises the shapes real repositories use: 0001-title.md (adr-tools and
    MADR), adr-0001-title.md, ADR-001-title.md, and 001-title.md. Returns None
    when the files disagree with each other or none are numbered — the caller
    then keeps the default rather than guessing.
    """
    seen: set[tuple[str, int]] = set()
    for path in paths:
        stem = os.path.splitext(os.path.basename(path))[0]
        match = re.match(r"^([A-Za-z]+[-_])?(\d+)[-_]", stem)
        if not match:
            return None
        # A date is not a 4-digit number. Read as one, every record of a year
        # is the same identifier.
        if starts_with_date(stem[len(match.group(1) or ""):]):
            return None
        seen.add((match.group(1) or "", len(match.group(2))))
    return next(iter(seen)) if len(seen) == 1 else None


def _infer_dated_convention(paths: list[str]) -> str | None:
    """The filename_prefix shared by files that are ALL named by date.

    `adr-2026-11-14-title.md` gives "adr-", `2026-11-14-title.md` gives "".
    None when a file is not date-named or the prefixes differ.
    """
    seen: set[str] = set()
    for path in paths:
        stem = os.path.splitext(os.path.basename(path))[0]
        match = re.match(r"^([A-Za-z]+[-_])?", stem)
        prefix = match.group(1) or ""
        if not starts_with_date(stem[len(prefix):]):
            return None
        seen.add(prefix)
    return next(iter(seen)) if len(seen) == 1 else None


def cmd_init(args) -> int:
    """Write registries.json to match what the repository ALREADY has.

    Greenfield gets the kit's defaults. Brownfield gets its own conventions
    back: an adr-tools directory of 0001-title.md files is declared as
    numeric, width 4, no prefix, so the identifier gate passes on day one
    instead of rejecting every existing record; a knowledge base full of
    ISSUE-042 entries is declared numeric at width 3, freezing the
    identifiers that are already cited. Document reality, not aspiration.
    """
    root = os.getcwd()
    target = os.path.join(root, CONFIG_NAME)
    if os.path.exists(target) and not args.force:
        print(f"{CONFIG_NAME} already exists — leaving it alone (use --force to rewrite)")
        return 0

    notes: list[str] = []
    registries: list[dict] = []

    # --- knowledge base ----------------------------------------------------
    kb_out = "docs/DEBUGGING-KNOWLEDGE-BASE.md"
    kb: dict = {
        "name": "debugging-kb", "kind": "entries", "id_prefix": "ISSUE",
        # Stated here rather than inherited: next to a width and a filename
        # prefix, an unstated scheme reads as numbering.
        "id_scheme": "slug",
        "fragments": "docs/DEBUGGING-KNOWLEDGE-BASE.d", "output": kb_out,
        "required_fields": ["Symptom", "Investigation Trail", "Root Cause",
                            "Fix", "Prevention", "Debug Shortcut"],
    }
    adoc = os.path.join(root, "docs/DEBUGGING-KNOWLEDGE-BASE.adoc")
    if os.path.isfile(os.path.join(root, kb_out)):
        kb_lines = split_lines(_look_at(os.path.join(root, kb_out)))
        hidden = hidden_lines(kb_lines)
        shown = [i for i, line in enumerate(kb_lines) if re.match(r"#{2,3} [A-Z]+-\d", line)]
        real = [i for i in shown if i not in hidden]
        # A sample in a code block or comment says how an entry is named only while there is none.
        heads = [found for i in real or shown
                 for found in re.findall(r"^#{2,3} ([A-Z]+)-(\d+)[:\s]", f"{kb_lines[i]} ")]
        if heads:
            prefix = heads[0][0]
            widths = {len(n) for _, n in heads}
            if len(widths) == 1:
                kb["id_prefix"] = prefix
                kb["id_scheme"] = "numeric"
                kb["id_width"] = widths.pop()
                notes.append(
                    f"knowledge base: {len(heads)} existing {prefix}-NNN entries -> "
                    f"numeric scheme, width {kb['id_width']} (identifiers frozen; "
                    f"run `adopt --registry debugging-kb` to move them into fragments)"
                    if real else
                    f"knowledge base: no entries yet, and the sample in it shows {heads[0][0]}-{heads[0][1]} -> "
                    f"numeric scheme, width {kb['id_width']}"
                )
            else:
                notes.append(
                    f"knowledge base: existing entries use MIXED identifier widths "
                    f"{sorted(widths)} — left at the default; fix the headings, then re-run init --force"
                )
        else:
            dated = re.match(r"#{2,3} ([A-Z]+)-\d{4}-\d{2}-\d{2}-", kb_lines[real[0]]) if real else None
            if dated:
                kb["id_prefix"] = dated[1]
            notes.append(f"knowledge base: {'entries named by date' if real else 'no entries yet'} -> slug scheme (default)")
    elif os.path.isfile(adoc):
        notes.append(
            "knowledge base: found docs/DEBUGGING-KNOWLEDGE-BASE.adoc — AsciiDoc is not "
            "supported by the generator; the registry is declared against the .md path "
            "and the .adoc file is left untouched. Convert, or leave it out of the layout."
        )
    else:
        notes.append("knowledge base: none found -> declared at the default path, slug scheme")
    registries.append(kb)

    # --- changelog ---------------------------------------------------------
    changelog: dict = {
        "name": "changelog", "kind": "changelog", "fragments": "changelog.d",
        "output": "CHANGELOG.md",
        # A pull request then leaves the file alone, and no two of them conflict in it.
        "assemble": "at-release",
        "categories": ["Added", "Changed", "Deprecated", "Removed", "Fixed", "Security"],
    }
    registries.append(changelog)
    changelog_path = os.path.join(root, "CHANGELOG.md")
    if os.path.isfile(changelog_path):
        text = _look_at(changelog_path)
        if "BEGIN GENERATED: changelog" in text:
            # bootstrap installs the template changelog before it runs init,
            # so "exists" alone used to tell a brand-new repository to adopt
            # the empty file it had just been given.
            notes.append("changelog: CHANGELOG.md is in the fragment layout -> nothing to adopt")
            if waiting_line(Registry(changelog, {}, root)) not in text:
                del changelog["assemble"]
        else:
            notes.append("changelog: CHANGELOG.md exists -> run `adopt --registry changelog` to move its [Unreleased] bullets into a fragment")
    else:
        notes.append("changelog: none found -> install CHANGELOG.md.template, or let bootstrap do it")
    if "assemble" in changelog:
        notes.append(
            "changelog: entries wait in changelog.d/ until the release writes them into CHANGELOG.md, so no two "
            "pull requests change that file. No releases here? Name them by date, or delete \"assemble\" from "
            "the registry and run `make registry-generate`: the file then holds the entries at any time"
        )

    # A disk that ignores case has Changelog.md and CHANGELOG.md in one file.
    others = sorted(n for n in os.listdir(root) if os.path.isfile(os.path.join(root, n))
                    and re.fullmatch(r"(?:changelog|history|changes|news)(?:\.(?:md|markdown|rst|adoc|txt))?", n, re.I)
                    and not (os.path.isfile(changelog_path) and os.path.samefile(os.path.join(root, n), changelog_path)))
    if others:
        notes.append(
            f"changelog: this repository also has {', '.join(others)}, which nothing here reads -> put it in the "
            f"place of CHANGELOG.md, as Markdown, and run `adopt --registry changelog`, or keep yours: delete the "
            f"changelog registry from {CONFIG_NAME}, CHANGELOG.md and changelog.d/"
        )

    # --- decision records --------------------------------------------------
    adr_dir = next(
        (d for d in ("docs/adr", "docs/decisions", "doc/adr", "adr", "docs/architecture/decisions")
         if os.path.isdir(os.path.join(root, d))),
        "docs/adr",
    )
    adr: dict = {
        "name": "adr", "kind": "documents", "id_prefix": "ADR", "id_scheme": "slug",
        "id_width": 4, "filename_prefix": "adr-", "fragments": adr_dir,
        "required_headings": ["Status", "Context", "Decision", "Consequences"],
    }
    existing = [
        os.path.join(root, adr_dir, n) for n in
        (os.listdir(os.path.join(root, adr_dir)) if os.path.isdir(os.path.join(root, adr_dir)) else [])
        if _is_fragment(n, "documents")
    ]
    if existing:
        # A record's name opens with its number or date. One glossary beside
        # them must not cost the others their convention.
        records = sorted(
            p for p in existing if re.match(r"([A-Za-z]+[-_])?\d", os.path.basename(p))
        ) or sorted(existing)
        others = sorted(os.path.basename(p) for p in set(existing) - set(records))
        beside = (
            f". No number or date in the name of {', '.join(others)}: the identifier "
            f"gate reports a file like that until it is moved, or opens with an underscore"
            if others else ""
        )
        inferred = _infer_numbered_convention(records)
        dated = _infer_dated_convention(records)
        if dated is not None:
            adr["filename_prefix"] = dated
            notes.append(
                f"decision records: {len(records)} existing files in {adr_dir}/ named "
                f"{dated}YYYY-MM-DD-<slug>.md -> date-slug scheme, filename_prefix "
                f"{dated!r}, cited as ADR-YYYY-MM-DD-<slug> (existing names preserved){beside}"
            )
        elif inferred:
            adr["filename_prefix"], adr["id_width"] = inferred
            adr["id_scheme"] = "numeric"
            shown = f"{inferred[0]}{'N' * inferred[1]}-<slug>.md"
            notes.append(
                f"decision records: {len(records)} existing files in {adr_dir}/ named "
                f"{shown} -> numeric, width {inferred[1]}, filename_prefix "
                f"{inferred[0]!r} (existing names and identifiers preserved){beside}"
            )
        else:
            notes.append(
                f"decision records: {len(existing)} files in {adr_dir}/ with no single "
                f"numbering convention — declared with the kit default; the identifier "
                f"gate will name each file that does not match"
            )
        # Which sections do they all have? The gate asks every record for them.
        bodies = [_look_at(path) for path in records]
        present = [h for h in adr["required_headings"] if all(_has_section(b, h) for b in bodies)]
        if len(present) < len(adr["required_headings"]):
            missing = [h for h in adr["required_headings"] if h not in present]
            adr["required_headings"] = present
            notes.append(
                f"decision records: existing records lack {missing} sections — "
                f"required_headings relaxed to {present} so the gate matches reality; "
                f"tighten it once the records carry them"
            )
    else:
        # Say what the config below actually produces. Nothing here sets a
        # scheme, so the registry takes the slug default — a note promising
        # numbers sent adopters looking for ADR-0001 in a repository whose
        # first record would be ADR-<date>-<slug>.
        notes.append(
            f"decision records: none found -> {adr_dir}/, files named "
            f"adr-YYYY-MM-DD-<slug>.md and cited as ADR-YYYY-MM-DD-<slug> "
            f"(for numbered records, adr-NNNN-<slug>.md, add \"id_scheme\": "
            f"\"numeric\" to this registry before the first record; decisions "
            f"recorded elsewhere, in a form this tool cannot see? delete the "
            f"\"adr\" registry from {CONFIG_NAME} and say in the constitution "
            f"where they live)"
        )
    registries.append(adr)

    # The top-level scheme is the default for registries that set none, so it
    # stays the collision-free one. A registry whose existing records are
    # numbered carries "numeric" itself, above. Deriving the default from
    # those used to hand a repository with adr-tools records and no knowledge
    # base yet a numeric knowledge base — the allocator this layout exists to
    # avoid, and not what the note printed about it said.
    rules_dir = next(
        (d for d in (".claude/rules", "docs/agent-rules") if os.path.isdir(os.path.join(root, d))),
        ".claude/rules",
    )
    config = {
        "_readme": [
            "Written by `registry_tool.py init` from what this repository already had.",
            "Edit freely; re-run `init --force` to regenerate from the files on disk.",
            "What each field means: docs/rule-reference/shared-registries.md.",
        ],
        "id_scheme": "slug",
        "id_width": 3,
        "regen_command": "make registry-generate",
        "rule_pointer": f"{rules_dir}/shared-registries.md",
        "registries": registries,
    }
    if os.path.isdir(os.path.join(root, ".agents/skills")):
        config["graph"] = {"nodes": {
            "SKILL": [".claude/skills/*/SKILL.md", ".agents/skills/*/SKILL.md"],
            "AGENT": [".claude/agents/*.md", ".cursor/agents/*.md", ".github/agents/*.agent.md"],
        }}
    with open(target, "w", encoding="utf-8") as fh:
        json.dump(config, fh, indent=2)
        fh.write("\n")
    print(f"wrote {CONFIG_NAME}")
    for note in notes:
        print(f"  - {note}")
    return 0


def text_of(reg: Registry, lines: list[str]) -> str:
    """What these lines say, without the lines that the tool writes around the entries."""
    return _normalise([l for l in lines if not own_line(reg, l)])


def markers_put_back(reg: Registry, lines: list[str], first: int, stop: int) -> bool:
    """Where these lines say what the files say, only the two marker lines are gone."""
    body = render(reg)
    if not fragment_paths(reg) or text_of(reg, lines[first:stop]) != text_of(reg, split_lines(body)):
        return False
    # A marker line that is still there goes, and what was typed below it stays.
    above = "\n".join(l for l in lines[:first] if not own_line(reg, l)).rstrip("\n")
    below = "\n".join(lines[stop:]).strip("\n")
    marked = "\n".join([above, "", *markers(reg), "", below]).rstrip("\n") + "\n"
    write_text(reg.output_path, splice(reg, marked, body))
    print(f"put the marker lines back around the entries in {reg.rel(reg.output_path)}; "
          f"{reg.fragments}/ holds them already, so nothing was moved")
    return True


def refuse_twice(reg: Registry, lines: list[str], twice: dict[int, str]) -> None:
    """Entries that a fragment holds in the same words, by the index of their line."""
    if twice:
        rel = reg.rel(reg.output_path)
        raise RegistryError(
            f"{rel} — files under {reg.fragments}/ hold these already, and adopting them would write each one twice:\n"
            + "".join(f"  {rel}:{i + 1} — {lines[i].strip()} ({path})\n" for i, path in twice.items())
            + "  Delete them from this file, with the text below each, and run adopt again. Nothing was changed."
        )


def refuse_misfit(reg: Registry, lines: list[str], numbers: dict[int, str]) -> None:
    """Identifiers that are cited keep their form, so the setting has to fit them."""
    def dated(number: str) -> bool:
        return starts_with_date(number) and bool(SLUG_RE.match(number))

    def fits(number: str) -> bool:
        return dated(number) if reg.id_scheme == "slug" else number.isdigit() and len(number) == reg.id_width

    odd = next((i for i, number in numbers.items() if not fits(number)), None)
    if odd is None:
        return
    widths = {len(number) if number.isdigit() else 0 for number in numbers.values()}
    if all(map(dated, numbers.values())):
        way = f'Set id_scheme "slug" for {reg.name} in {CONFIG_NAME}'
    elif len(widths) == 1 and 0 not in widths:
        way = (f'Set id_scheme "numeric" and id_width {widths.pop()} for {reg.name} in {CONFIG_NAME}, to FREEZE them '
               f"(never renumber what is cited)")
    else:
        way = (f"All entries need one form, a date or a number of one width, and no setting holds them as they are. Give "
               f"them one here and wherever they are cited, with the id_scheme and id_width for it in {CONFIG_NAME}")
    raise RegistryError(
        f"{reg.rel(reg.output_path)}:{odd + 1} — identifier {reg.id_prefix}-{numbers[odd]} is not {reg.id_pattern}, "
        f"which {CONFIG_NAME} declares for this file.\n"
        f"  {way}. Then run adopt again. Nothing was changed."
    )


def cmd_adopt(args) -> int:
    """Bring an existing hand-maintained artifact under the fragment layout.

    The brownfield case: a repository already has a CHANGELOG.md with bullets
    under [Unreleased], or a knowledge base full of entries, and no generated
    region. This moves the existing content into fragments, installs the
    markers, and regenerates — losslessly, and only once: if the markers are
    already present there is nothing to do, and where only they are missing it
    puts them back.
    """
    registries, _, _ = load_registries(args)
    if len(registries) != 1:
        raise RegistryError("--registry is required for `adopt`")
    reg = registries[0]
    if not reg.output_path:
        raise RegistryError(f"{reg.name} has no output artifact to adopt")
    if not os.path.isfile(reg.output_path):
        raise RegistryError(f"{reg.rel(reg.output_path)} does not exist")

    text = read_text(reg.output_path)
    if extract_region(reg, text) is not None:
        print(f"{reg.rel(reg.output_path)} already has a generated region — nothing to adopt")
        return 0

    begin, end = markers(reg)
    rel = reg.rel(reg.output_path)
    lines = split_lines(text)
    hidden = hidden_lines(lines)
    date = args.date or _dt.date.today().isoformat()
    # Written and said at the end: a refusal half-way must leave nothing behind.
    planned: list[tuple[str, str]] = []
    said: list[str] = []

    if reg.kind == "changelog":
        # Everything between "## [Unreleased]" and the next version's heading
        # becomes one migration fragment, category by category.
        unreleased = re.compile(r"##\s+\[?unreleased\b", re.I)
        start = next((i for i, l in enumerate(lines) if i not in hidden and unreleased.match(l)), None)
        if start is None:
            refuse_hidden(rel, lines, unreleased)
            raise RegistryError(
                f"{rel}:1 — no '## [Unreleased]' (or '## Unreleased') heading to adopt under.\n"
                f"  Add the line '## [Unreleased]' above the newest version and run this again. The\n"
                f"  versions below it stay as they are. Or, where a release tool writes this file, leave\n"
                f"  it to the tool: delete the \"{reg.name}\" registry from {CONFIG_NAME}, the line for\n"
                f"  {rel} from .gitattributes and the directory {reg.fragments}/, and list {reg.fragments}\n"
                f"  in .starter-kit-declined."
            )
        if re.fullmatch(r"##\s+\[?unreleased\]?\s*", lines[start], re.I) and lines[start].strip() != "## [Unreleased]":
            lines[start] = "## [Unreleased]"
            said.append("normalised the heading to '## [Unreleased]' (Keep a Changelog form)")
        stop = next((i for i in range(start + 1, len(lines))
                     if i not in hidden and VERSION_HEADING.match(lines[i])), len(lines))
        refuse_hidden(rel, lines[:stop], VERSION_NUMBER, start)
        if markers_put_back(reg, lines, start + 1, stop):
            return 0
        known = {c.lower() for c in reg.categories}
        if stop < len(lines) and lines[stop].strip("# ").lower() in known:
            raise RegistryError(
                f"{rel}:{stop + 1} — '{lines[stop].strip()}' has the marks of a version, so [Unreleased] "
                f"would end there.\n"
                f"  Write '### {lines[stop].strip('# ')}', and the other categories like it, then run adopt "
                f"again. Nothing was changed."
            )
        if stop < len(lines) and not re.search(r"\d", lines[stop]):
            said.append(
                f"note: [Unreleased] ends above '{lines[stop].strip()}' in line {stop + 1}, and what is below "
                f"that line was left as it is; move entries that are not released yet into a file under {reg.fragments}/"
            )
        moved: list[str] = []
        kept: list[str] = []   # stays in the changelog, below the region
        prose: list[int] = []
        category = None
        in_bullet = False      # an indented line belongs to the bullet above
        margin = ""            # what the bullets of this list are indented by
        after_bullet = False
        blocks = {first: (last, kind) for first, last, kind in hidden_blocks(lines)}
        starts: list[tuple[int, int]] = []  # of each bullet: its index in lines, and in moved

        def as_comment(line: str) -> str:
            return f"<!-- {line.strip().replace('-->', '-- >')} -->"

        at = start + 1
        while at < stop:
            line, (last, kind) = lines[at], blocks.get(at, (at, ""))
            block, number, at = lines[at:last + 1], at + 1, last + 1
            if own_line(reg, line):
                continue
            own = re.match(r"(\s*)[-*+] ", line)
            if own and (not in_bullet or own[1] != margin and margin.startswith(own[1])):
                margin, line = own[1], line[len(own[1]):]  # a list that begins, or one further left
            elif in_bullet and margin and line.startswith(margin):
                block = [l[len(margin):] if l.startswith(margin) else l for l in block]
                line = block[0]
            in_it = in_bullet and line[:1].isspace()
            if kind and in_it:
                moved.extend(block)
            elif kind == "code" and in_bullet:
                moved.extend(f"  {l}".rstrip() for l in block)  # it shows what the bullet above says
            elif kind == "code":
                moved.extend(as_comment(l) for l in block if l.strip())
                prose.append(number)
            elif not in_it and (kind == "comment" or RULE_LINE.match(line) or re.match(r"\[[^\]]+\]:\s", line)):
                # Not shown, a line between two sections, or a link definition
                # that serves the whole file: not for one entry.
                if kept and not lines[number - 2].strip():
                    kept.append("")
                kept.extend(block)
                in_bullet = False
            elif line.startswith("### "):
                category = line[4:].strip()
                if category.lower() not in known:
                    # Before anything is written: the generator refuses the
                    # heading, and it must not find the changelog half moved.
                    raise RegistryError(
                        f"{rel}:{number} — '{line.strip()}' is not a category this registry "
                        f"declares ({', '.join(reg.categories)}).\n"
                        f"  Rename the heading to the one that fits, or add it to \"categories\" "
                        f"in {CONFIG_NAME}, and run adopt again. Nothing was changed."
                    )
                moved.append(f"## {category}")
                in_bullet, margin = False, ""
            elif re.fullmatch(r"[-*+]\s*", line) and not "".join(lines[at:at + 1])[:1].isspace():
                in_bullet = False  # a list sign with nothing behind it, as templates have
            elif line[:2] in ("- ", "* ", "+ "):
                if category is None:
                    # Bullets with no category heading are common in changelogs
                    # that never used Keep a Changelog subsections. File them
                    # under a category THIS registry declares — Changed where it
                    # exists, else the first one — rather than failing, which
                    # would lose the adoption, or naming one the gate rejects.
                    category = "Changed" if "Changed" in reg.categories else reg.categories[0]
                    moved.append(f"## {category}")
                    said.append(
                        f"note: bullets under [Unreleased] had no '### Category' "
                        f"heading — filed under {category}; move them in the "
                        f"fragment if another category fits"
                    )
                starts.append((number - 1, len(moved)))
                moved.append(line)
                in_bullet = after_bullet = True
                continue
            elif in_it and line.strip():
                moved.append(line)
                after_bullet = True
                continue
            elif VERSION_LINE.match(line) and (
                    not after_bullet or re.match(r"(?:=+|-{2,})\s*$", "".join(lines[at:at + 1]))):
                raise RegistryError(
                    f"{rel}:{number} — '{line.strip()}' reads as the heading of a version, and what is "
                    f"below it would be filed under [Unreleased].\n"
                    f"  If it is one, write '## {line.strip('#*_ ')}'; the versions below it can stay as they "
                    f"are. If it is an entry, start it with '- '; if it belongs to the bullet above, indent it by "
                    f"two spaces. Then run adopt again. Nothing was changed."
                )
            elif after_bullet and re.match(r"[^\s#>|`~]", line):
                moved.append(f"  {line}")  # Markdown reads this as the bullet's next line
                continue
            elif line.strip():
                # Prose is not a bullet, so the generator would not render it —
                # and a fragment rejects what it cannot render. Kept verbatim as
                # a comment: nothing is lost, and nothing is silently dropped.
                moved.append(as_comment(line))
                prose.append(number)
                in_bullet = False
            else:
                moved.append("")
            after_bullet = False
        held = {_normalise(split_lines(bullet)).strip(): holder for bullet, holder in held_bullets(reg).items()}
        twice: dict[int, str] = {}
        for (heading, first), (_, last) in zip(starts, starts[1:] + [(0, len(moved))]):
            whole = re.split(r"\n(?=\S)", "\n".join(moved[first:last]), maxsplit=1)[0][2:]
            holder = held.get(_normalise(split_lines(whole)).strip())
            if holder:
                twice[heading] = holder
        refuse_twice(reg, lines, twice)
        if kept and stop < len(lines):
            kept.append("")
        fragment = os.path.join(reg.fragments_dir, f"{date}-migrated-from-changelog.md")
        count = sum(1 for l in moved if l[:2] in ("- ", "* ", "+ "))
        if prose and not count:
            raise RegistryError(
                f"{rel}:{prose[0]} — [Unreleased] holds text and no '- ' bullet, and only "
                f"bullets reach the generated changelog.\n"
                f"  Write it as bullets, or delete it, and run adopt again. Nothing was changed."
            )
        if count:
            if os.path.exists(fragment):
                raise RegistryError(f"{reg.rel(fragment)} already exists — adopt would overwrite it")
            planned.append((fragment, "# Migrated from CHANGELOG.md [Unreleased]\n\n" + "\n".join(moved).strip() + "\n"))
            said.append(f"moved {count} bullets into {reg.rel(fragment)}")
            if prose:
                said.append(f"note: {len(prose)} line(s) of prose under [Unreleased] kept as comments in "
                            f"{reg.rel(fragment)} — they are not bullets, so they are not rendered")
        lines[start + 1:stop] = ["", begin, "", end, ""] + kept
    else:
        # Every "## <ID>: <title>" block becomes its own fragment; the prose
        # above the first entry stays in the artifact as its header.
        pattern = re.compile(
            rf"^#{{2,3}} {re.escape(reg.id_prefix)}-(\S+?)\s*(?::|—|–|-)\s+(.+)$"
        )
        heads = [i for i, l in enumerate(lines) if i not in hidden and pattern.match(l)]
        above = lines[:heads[0]] if heads else lines
        samples = ", ".join(f"'{l}' in line {i + 1}" for i, l in enumerate(above) if pattern.match(l))
        if heads:
            refuse_hidden(rel, lines, pattern, heads[0])
            if markers_put_back(reg, lines, heads[0], len(lines)):
                return 0
            numbers = {i: pattern.match(lines[i]).group(1) for i in heads}
            held = {}
            for holder in fragment_paths(reg):
                title, body = read_fragment(reg, holder)
                held[reg.id_for(holder), title, text_of(reg, split_lines(body))] = reg.rel(holder)
            twice = {}
            for first, last in zip(heads, heads[1:] + [len(lines)]):
                title = pattern.match(lines[first]).group(2).strip()
                whole = (f"{reg.id_prefix}-{numbers[first]}", title, text_of(reg, lines[first + 1:last]))
                if whole in held:
                    twice[first] = held[whole]
            refuse_twice(reg, lines, twice)
            refuse_misfit(reg, lines, numbers)
        level = lines[heads[0]].split(" ", 1)[0] if heads else "##"
        names_one = re.compile(rf"#{{1,6}}\s+[\W_]*{re.escape(reg.id_prefix)}-\d", re.I)
        unread = [f"  {rel}:{i + 1} — {l}" for i, l in enumerate(lines)
                  if names_one.match(l) and i not in heads and i not in hidden]
        if unread:
            raise RegistryError(
                f"{rel} — these headings name an entry and are not written "
                f"'{level} {reg.id_prefix}-<id>: <title>', so each would be filed inside the entry above it:\n"
                + "\n".join(unread) + "\n"
                f"  Write them that way. Where one is no entry, begin it with another word. Then run adopt "
                f"again. Nothing was changed."
            )
        chapters = [f"  {rel}:{i + 1} — {l}" for i, l in enumerate(lines) if heads and i > heads[0]
                    and i not in heads and i not in hidden and re.match(rf"#{{1,{len(level)}}}\s", l)]
        if chapters:
            raise RegistryError(
                f"{rel} — these headings stand between the entries. The entries are written in the order of their "
                f"identifiers, so each heading would become text of the entry above it:\n"
                + "\n".join(chapters) + "\n"
                f"  Move a chapter with its text above the first entry. Where the heading belongs to an entry, write it "
                f"'{level}# …'. Then run adopt again. Nothing was changed."
            )
        if not heads:
            raise RegistryError(
                f"{rel} — no '## {reg.id_prefix}-<id>: <title>' entries to adopt\n"
                + (f"  In a code block or comment, so taken for a sample: {samples}. If one is an entry, close the "
                   f"block above it and run adopt again.\n" if samples else "")
                + f"{region_to_add(reg)}  Then run `{reg.regen_command}`."
            )
        if samples:
            said.append(
                f"note: in a code block or comment above the first entry, so taken for a sample and left there: "
                f"{samples}. If one is an entry, nobody closed the block above it: take this adoption back with "
                f"git, close the block, and run adopt again"
            )
        for n, head in enumerate(heads):
            stop = heads[n + 1] if n + 1 < len(heads) else len(lines)
            title = pattern.match(lines[head]).group(2).strip()
            body = "\n".join(lines[head + 1:stop]).lstrip("\n").rstrip()
            stem = numbers[head] if reg.id_scheme == "slug" else f"{numbers[head]}-{slugify(title) or 'entry'}"
            fragment = os.path.join(reg.fragments_dir, f"{reg.filename_prefix}{stem}.md")
            if os.path.exists(fragment) or fragment in (path for path, _ in planned):
                raise RegistryError(f"{reg.rel(fragment)} already exists — adopt would overwrite it")
            planned.append((fragment, f"# {title}\n\n{body}\n" if body else f"# {title}\n"))
        lines[heads[0]:] = [begin, "", end]
        said.append(f"moved {len(planned)} entries into {reg.fragments}/")

    os.makedirs(reg.fragments_dir, exist_ok=True)
    for path, content in planned:
        with open(path, "w", encoding="utf-8") as fh:
            fh.write(content)
    # Rendered before the file is opened: a fragment that does not render must
    # leave the artifact as it was, not empty.
    try:
        adopted = splice(reg, "\n".join(lines).rstrip("\n") + "\n", render(reg))
    except RegistryError as exc:
        for path, _ in planned:
            os.remove(path)
        ours = any(reg.rel(path) in str(exc) for path, _ in planned)
        if ours and reg.kind == "changelog":  # a category that a block hides, named in the file the person has
            named = "|".join(map(re.escape, reg.categories))
            refuse_hidden(rel, split_lines(text), re.compile(rf"###\s+(?:{named})\s*$", re.I), start)
        raise RegistryError(f"{exc}\n  Nothing was changed." + (
            f" The text is from {reg.rel(reg.output_path)}: mend it there, then run adopt again." if ours else ""))
    write_text(reg.output_path, adopted)
    for line in said:
        print(line)
    print(f"installed the generated region in {reg.rel(reg.output_path)} and regenerated")
    return 0


def cmd_list(args) -> int:
    registries, root, _ = load_registries(args)
    print(f"registries declared in {os.path.join(root, CONFIG_NAME)}:")
    for reg in registries:
        count = len(fragment_paths(reg))
        target = reg.output or "(one file per entry — not assembled)"
        if reg.assemble == "at-release":
            target += "  (assembled at the release)"
        print(f"  {reg.name}")
        print(f"    kind       {reg.kind}")
        if reg.kind == "changelog":
            # Bullets are never cited, so there is no identifier to describe.
            print("    scheme     —  (bullets carry no identifier; fragments are named <date>-<slug>.md)")
        else:
            print(f"    scheme     {reg.id_scheme}  →  {reg.id_pattern}")
        print(f"    fragments  {reg.fragments}/  ({count} entries)")
        print(f"    output     {target}")
    return 0


# --------------------------------------------------------------------------

def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="registry_tool.py",
        description=__doc__.split("\n\n")[0],
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    parser.add_argument("--config", help=f"path to {CONFIG_NAME} (default: search upwards)")
    sub = parser.add_subparsers(dest="command", required=True)

    p_new = sub.add_parser("new", help="create a fragment for a new entry")
    p_new.add_argument("--registry", required=True)
    p_new.add_argument("--title", required=True)
    p_new.add_argument("--slug", help="override the slug derived from --title")
    p_new.add_argument("--category", help="changelog registries only")
    p_new.add_argument("--date", help="YYYY-MM-DD (default: today)")
    p_new.set_defaults(func=cmd_new)

    p_gen = sub.add_parser("generate", help="assemble fragments into the artifact")
    p_gen.add_argument("--registry")
    p_gen.add_argument(
        "--check",
        action="store_true",
        help="do not write; fail if the committed artifact differs (drift check)",
    )
    p_gen.set_defaults(func=cmd_generate)

    p_check = sub.add_parser("check", help="validate identifier shape and uniqueness")
    p_check.add_argument("--registry")
    p_check.set_defaults(func=cmd_check)

    p_rel = sub.add_parser("release", help="promote changelog entries into a version")
    p_rel.add_argument("--registry", required=True)
    p_rel.add_argument("--version", required=True)
    p_rel.add_argument("--date", help="YYYY-MM-DD (default: today)")
    p_rel.set_defaults(func=cmd_release)

    p_init = sub.add_parser(
        "init", help="write registries.json to match what the repository already has"
    )
    p_init.add_argument("--force", action="store_true", help="rewrite an existing config")
    p_init.set_defaults(func=cmd_init)

    p_adopt = sub.add_parser(
        "adopt", help="move an existing hand-maintained artifact into fragments"
    )
    p_adopt.add_argument("--registry", required=True)
    p_adopt.add_argument("--date", help="YYYY-MM-DD for the migration fragment (default: today)")
    p_adopt.set_defaults(func=cmd_adopt)

    p_list = sub.add_parser("list", help="show the declared registries")
    p_list.add_argument("--registry")
    p_list.set_defaults(func=cmd_list)
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    try:
        return args.func(args)
    except RegistryError as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
