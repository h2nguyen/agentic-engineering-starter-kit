# Changelog fragments

**One file per change, not one per bullet.** A pull request adds a single file
here describing everything it changed, with one `## <category>` section per
Keep a Changelog category it touches. The file waits here until
[a release](#releasing) writes it into `../CHANGELOG.md`. Where `registries.json`
does not say `"assemble": "at-release"` for the changelog, run
`make registry-generate` too: `[Unreleased]` there then holds every entry at once.

```bash
./scripts/python.sh scripts/registry_tool.py new --registry changelog \
  --title "Ledger export"
```

```markdown
# Ledger export

## Added

- `/api/export` endpoint for CSV extraction of the account ledger (#1234).

## Fixed

- Retry loop no longer swallows the timeout error (#1235).
```

The level-1 title names the change and is never rendered — it is there so the
directory is readable at a glance. Write the bullets for the operator reading
them after a deploy, not as pasted commit messages.

Inside a `## <category>` section the generator reads bullets (`- `; `* ` and
`+ ` are rendered as `- `), their **indented** continuation lines, comments and
blank lines — and nothing else. A code block indented under its bullet arrives
as you wrote it. Every other line is an error naming the line,
because it would otherwise vanish from the changelog with every check green:
a `### Fixed` heading (write `## Fixed`), an unindented second line of a bullet,
a paragraph, a comment that is never closed. Notes for the reviewer go between
the title and the first `##` heading; they are allowed and never rendered.

## Why a file per change rather than a section in CHANGELOG.md

A conventional changelog re-emits all six category headings on every release,
so every pull request adding an `### Added` bullet inserts at the same line.
Two such pull requests do not *sometimes* conflict — they always do. Separate
files are separate paths, and git merges those without being asked.

The `CHANGELOG.md` assembled from them is one shared file again. With
`"assemble": "at-release"` no pull request touches it, and until the release what is
new stands here and not there. Without the setting, two open pull requests with an
entry each conflict in it on GitHub. `docs/rule-reference/shared-registries.md`
says what to do then, and what suits a project that never releases.

`merge=union` on `CHANGELOG.md` looks like a cheaper fix and is not: it removes
the conflict and keeps a worse failure. A bullet landing while a release is
being cut merges cleanly **into the released section** — a section that is
supposed to be immutable, now claiming a change it did not ship, with no
conflict and nothing failing.

Fragments fix that because a release consumes the *files*. A branch that added
one in parallel still holds its own file, so its bullet waits for the next
release. Without the setting, the union merge may still leave a copy in the
released section — git aligns the old `[Unreleased]` with the new version — and
that copy, which regenerating cannot touch, fails the drift check with the line
to delete. Quiet corruption becomes a one-line fix.

## Why per change rather than per bullet

An earlier version of this layout used one file per bullet, under a directory
per category. It worked, but a file held one line and no coherent unit of
meaning, and a change touching three categories became three near-empty files.
One file per change keeps every guarantee above — the paths are still
disjoint — while each file is a thing you can read: *what this change did*.

## Releasing

```bash
./scripts/python.sh scripts/registry_tool.py release --registry changelog --version 1.5.0
```

Renders the current fragments as a dated version section, inserts it below
`[Unreleased]`, and deletes the fragments it consumed. Released sections are
immutable afterwards: errata go into a new fragment. Without version numbers, pass
the date as one: `--version 2026-08-29`.
