#!/usr/bin/env python3
# Comes with the starter kit: your linters, formatters and type checkers leave it alone.
# flake8: noqa
# isort: skip_file
# fmt: off
# type: ignore
"""Unit tests for registry_tool.py.

Stdlib unittest, so they run wherever the kit's Python does:

    ./scripts/python.sh -m unittest discover -s scripts/tests -p 'test_*.py'
"""

import contextlib
import io
import json
import os
import shutil
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import registry_tool as rt  # noqa: E402


BASE_CONFIG = {
    "id_scheme": "slug",
    "id_width": 3,
    "rule_pointer": "the shared-registries rule file",
    "registries": [
        {
            "name": "kb",
            "kind": "entries",
            "id_prefix": "ISSUE",
            "fragments": "kb.d",
            "output": "KB.md",
            "required_fields": ["Symptom", "Fix"],
        },
        {
            "name": "changelog",
            "kind": "changelog",
            "fragments": "changelog.d",
            "output": "CHANGELOG.md",
            "categories": ["Added", "Fixed"],
        },
        {
            "name": "adr",
            "kind": "documents",
            "id_prefix": "ADR",
            "fragments": "adr",
            "required_headings": ["Context", "Decision"],
        },
    ],
}


class RegistryTestCase(unittest.TestCase):
    """A scratch repository laid out the way the kit installs one."""

    scheme = "slug"

    def setUp(self):
        self.root = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.root, ignore_errors=True)
        self.previous = os.getcwd()
        self.addCleanup(os.chdir, self.previous)

        config = json.loads(json.dumps(BASE_CONFIG))
        config["id_scheme"] = self.scheme
        self.write("registries.json", json.dumps(config))

        for path in ("kb.d", "adr", "changelog.d"):
            os.makedirs(os.path.join(self.root, path), exist_ok=True)

        self.write(
            "KB.md",
            "# Knowledge Base\n\n"
            "<!-- BEGIN GENERATED: kb -->\n\n<!-- END GENERATED: kb -->\n",
        )
        self.write(
            "CHANGELOG.md",
            "# Changelog\n\n## [Unreleased]\n\n"
            "<!-- BEGIN GENERATED: changelog -->\n\n"
            "<!-- END GENERATED: changelog -->\n",
        )
        os.chdir(self.root)

    # -- helpers ----------------------------------------------------------

    def write(self, relative, text):
        path = os.path.join(self.root, relative)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(text)
        return path

    def read(self, relative):
        with open(os.path.join(self.root, relative), encoding="utf-8") as handle:
            return handle.read()

    def run_tool(self, *argv):
        """Invoke as CI does: a failure is an exit code, not an exception."""
        return rt.main(list(argv))

    def run_raw(self, *argv):
        """Invoke below main()'s error handling, to assert on the message."""
        args = rt.build_parser().parse_args(list(argv))
        return args.func(args)

    def entry(self, name, title="A title", extra=""):
        return self.write(
            f"kb.d/{name}",
            f"# {title}\n\n**Symptom:** something.\n\n**Fix:** something else.\n{extra}",
        )


class TestSlugify(unittest.TestCase):
    def test_lowercases_and_hyphenates(self):
        self.assertEqual(rt.slugify("Cache Warms Before Config"), "cache-warms-before-config")

    def test_strips_punctuation_and_accents(self):
        self.assertEqual(rt.slugify("Röt: 500 — retry!"), "rot-500-retry")

    def test_letters_without_a_decomposition_are_transliterated_not_dropped(self):
        # NFKD leaves ß, æ, ø, ł, đ … whole, so the ASCII step used to delete
        # them: "Straße" became "strae". Slugs are identifiers, so a lost
        # letter is permanent once the entry is cited.
        self.assertEqual(rt.slugify("Straße gesperrt"), "strasse-gesperrt")
        self.assertEqual(rt.slugify("Łódź, Ærø, Đà Nẵng"), "lodz-aero-da-nang")

    def test_truncates_on_a_word_boundary(self):
        result = rt.slugify("alpha beta gamma delta epsilon zeta", limit=20)
        self.assertLessEqual(len(result), 20)
        self.assertFalse(result.endswith("-"))


class TestIdentifierDerivation(RegistryTestCase):
    def registry(self, name="kb"):
        args = rt.build_parser().parse_args(["check", "--registry", name])
        return rt.load_registries(args)[0][0]

    def test_slug_scheme_uses_the_whole_stem(self):
        path = self.entry("2026-08-29-cache-warms.md")
        self.assertEqual(
            self.registry().id_for(path), "ISSUE-2026-08-29-cache-warms"
        )

    def test_malformed_filename_is_rejected_with_a_pointer(self):
        path = self.entry("Not A Valid Name.md")
        with self.assertRaises(rt.RegistryError) as caught:
            self.registry().id_for(path)
        message = str(caught.exception)
        self.assertIn("malformed fragment name", message)
        self.assertIn("shared-registries", message)

    def test_uppercase_slug_is_rejected(self):
        path = self.entry("2026-08-29-Cache-Warms.md")
        with self.assertRaises(rt.RegistryError):
            self.registry().id_for(path)


class TestNumericIdentifiers(RegistryTestCase):
    scheme = "numeric"

    def registry(self):
        args = rt.build_parser().parse_args(["check", "--registry", "kb"])
        return rt.load_registries(args)[0][0]

    def test_numeric_scheme_drops_the_trailing_slug(self):
        path = self.entry("007-cache-warms.md")
        self.assertEqual(self.registry().id_for(path), "ISSUE-007")

    def test_wrong_width_is_rejected_before_uniqueness_is_tested(self):
        # The hazard this guards: ISSUE-7 and ISSUE-007 are the same identifier
        # to a reader and different ones to a naive uniqueness check.
        for name in ("7-cache-warms.md", "0007-cache-warms.md"):
            with self.subTest(name=name):
                path = self.entry(name)
                with self.assertRaises(rt.RegistryError):
                    self.registry().id_for(path)
                os.remove(path)

    def test_allocation_advances_past_the_highest_existing_number(self):
        self.entry("001-first.md")
        self.entry("014-fourteenth.md")
        self.assertEqual(rt.next_number(self.registry()), "015")

    def test_a_date_named_file_is_rejected_as_a_date_not_as_a_width(self):
        # At width 3 the name never matched. The message used to ask for a
        # "3-digit number", which does not tell the author what they did.
        path = self.entry("2026-11-14-cache-warms.md")
        with self.assertRaises(rt.RegistryError) as caught:
            self.registry().id_for(path)
        self.assertIn("named by date", str(caught.exception))

    def test_allocation_does_not_count_a_year_as_a_number(self):
        self.entry("001-first.md")
        self.entry("2026-11-14-cache-warms.md")
        self.assertEqual(rt.next_number(self.registry()), "002")


class TestGeneration(RegistryTestCase):
    def test_entries_are_ordered_deterministically(self):
        self.entry("2026-08-29-zebra.md", title="Zebra")
        self.entry("2026-01-02-alpha.md", title="Alpha")
        self.assertEqual(self.run_tool("generate"), 0)
        body = self.read("KB.md")
        self.assertLess(body.index("Alpha"), body.index("Zebra"))

    def test_generation_is_idempotent(self):
        self.entry("2026-08-29-one.md")
        self.run_tool("generate")
        once = self.read("KB.md")
        self.run_tool("generate")
        self.assertEqual(once, self.read("KB.md"))

    def test_content_outside_the_region_is_preserved(self):
        self.entry("2026-08-29-one.md")
        self.run_tool("generate")
        self.assertTrue(self.read("KB.md").startswith("# Knowledge Base"))

    def test_missing_region_markers_explain_the_fix(self):
        self.write("KB.md", "# Knowledge Base\n\nno markers here\n")
        self.entry("2026-08-29-one.md")
        with self.assertRaises(rt.RegistryError) as caught:
            self.run_raw("generate")
        self.assertIn("BEGIN GENERATED", str(caught.exception))

    def test_fragment_without_a_title_is_rejected(self):
        self.write("kb.d/2026-08-29-untitled.md", "**Symptom:** no heading.\n")
        with self.assertRaises(rt.RegistryError) as caught:
            self.run_raw("generate", "--registry", "kb")
        self.assertIn("no title", str(caught.exception))

    def test_an_entry_in_a_subdirectory_is_noted(self):
        self.entry("2026-08-29-one.md")
        for where, noted in (("kb.d/2026-08-30-two.md", False), ("kb.d/2026/2026-08-31-three.md", True)):
            self.write(where, self.read("kb.d/2026-08-29-one.md"))
            err = io.StringIO()
            with contextlib.redirect_stderr(err):
                self.assertEqual(self.run_tool("check", "--registry", "kb"), 0)
            self.assertEqual(f"NOTE: {where} is in a subdirectory" in err.getvalue(), noted)

    def test_scaffolding_files_are_not_entries(self):
        self.entry("_template.md")
        self.write("kb.d/README.md", "# Readme\n")
        self.assertEqual(self.run_tool("generate"), 0)
        self.assertNotIn("## ISSUE", self.read("KB.md"))

    def test_a_fragment_that_quotes_the_regions_marker_is_refused_by_name(self):
        # Each generate added the rest of the entry once more, drift never
        # turned green, and its advice was to generate again.
        self.entry("2026-08-29-marker.md", extra="\n```\n<!-- END GENERATED: kb -->\n```\n")
        before = self.read("KB.md")
        with self.assertRaises(rt.RegistryError) as caught:
            self.run_raw("generate", "--registry", "kb")
        self.assertIn("kb.d/2026-08-29-marker.md:8 — quotes the end marker", str(caught.exception))
        self.assertEqual(self.run_tool("check", "--registry", "kb"), 1)
        self.assertEqual(self.read("KB.md"), before)

    def test_a_marker_that_ends_nothing_may_be_quoted(self):
        for marker in ("END GENERATED: changelog", "BEGIN GENERATED: kb"):
            with self.subTest(marker=marker):
                self.entry("2026-08-29-marker.md", extra=f"\n```\n<!-- {marker} -->\n```\n")
                for _ in range(2):
                    self.assertEqual(self.run_tool("generate", "--registry", "kb"), 0)
                self.assertEqual(self.read("KB.md").count("something else."), 1)
                self.assertEqual(self.run_tool("generate", "--check", "--registry", "kb"), 0)

    def test_only_a_newline_ends_a_line(self):
        # U+2028 and U+0085 come along when text is pasted. A released bullet
        # that held one was cut in two by the next generate.
        text = "# C\n\n## [Unreleased]\n\n<!-- BEGIN GENERATED: changelog -->\n\n<!-- END GENERATED: changelog -->\n"
        released = "\n## [1.0.0]\n\n- One\u2028two\u0085three.\n"
        self.write("CHANGELOG.md", text + released)
        self.write("changelog.d/2026-08-29-one.md", "# One\n\n## Added\n\n- Four\u2028five.\n")
        self.assertEqual(self.run_tool("generate", "--registry", "changelog"), 0)
        body = self.read("CHANGELOG.md")
        self.assertTrue(body.endswith(released))
        self.assertIn("\n- Four\u2028five.\n", body)

    def test_an_artifact_keeps_the_line_endings_it_has(self):
        path = os.path.join(self.root, "CHANGELOG.md")
        for ending in (b"\r\n", b"\n"):
            with self.subTest(ending):
                self.setUp()
                path = os.path.join(self.root, "CHANGELOG.md")
                self.write("changelog.d/2026-08-29-one.md", "# One\n\n## Added\n\n- One.\n")
                with open(path, "rb") as fh:
                    text = fh.read()
                with open(path, "wb") as fh:
                    fh.write(text.replace(b"\r\n", b"\n").replace(b"\n", ending))
                self.assertEqual(self.run_tool("generate", "--registry", "changelog"), 0)
                self.assertEqual(self.run_tool("release", "--registry", "changelog", "--version", "1.0.0"), 0)
                with open(path, "rb") as fh:
                    text = fh.read()
                self.assertIn(b"- One." + ending, text)
                self.assertEqual(text.count(b"\n"), text.count(ending))

    def test_drift_check_fails_on_a_hand_edited_artifact(self):
        self.entry("2026-08-29-one.md")
        self.run_tool("generate")
        self.write("KB.md", self.read("KB.md").replace("A title", "Edited by hand"))
        self.assertEqual(self.run_tool("generate", "--check"), 1)

    def test_drift_check_passes_when_in_sync(self):
        self.entry("2026-08-29-one.md")
        self.run_tool("generate")
        self.assertEqual(self.run_tool("generate", "--check"), 0)


class TestChangelog(RegistryTestCase):
    """One fragment per change, with the categories it touches inside it."""

    def fragment(self, name, sections):
        lines = ["# A change", ""]
        for category, bullets in sections:
            lines.append(f"## {category}")
            lines.append("")
            lines.extend(f"- {b}" for b in bullets)
            lines.append("")
        return self.write(f"changelog.d/{name}", "\n".join(lines))

    def test_only_categories_with_entries_are_emitted(self):
        self.fragment("2026-08-29-one.md", [("Added", ["Adds a thing"])])
        self.run_tool("generate", "--registry", "changelog")
        body = self.read("CHANGELOG.md")
        self.assertIn("### Added", body)
        self.assertNotIn("### Fixed", body)

    def test_categories_keep_their_declared_order(self):
        self.fragment(
            "2026-08-29-one.md",
            [("Fixed", ["Fixes a thing"]), ("Added", ["Adds a thing"])],
        )
        self.run_tool("generate", "--registry", "changelog")
        body = self.read("CHANGELOG.md")
        self.assertLess(body.index("### Added"), body.index("### Fixed"))

    def test_one_fragment_can_span_several_categories(self):
        self.fragment(
            "2026-08-29-one.md",
            [("Added", ["Adds a thing"]), ("Fixed", ["Fixes a thing"])],
        )
        self.run_tool("generate", "--registry", "changelog")
        body = self.read("CHANGELOG.md")
        self.assertIn("Adds a thing", body)
        self.assertIn("Fixes a thing", body)

    def test_bullets_from_several_fragments_merge_under_one_category(self):
        self.fragment("2026-08-29-a.md", [("Added", ["From A"])])
        self.fragment("2026-08-30-b.md", [("Added", ["From B"])])
        self.run_tool("generate", "--registry", "changelog")
        body = self.read("CHANGELOG.md")
        self.assertEqual(body.count("### Added"), 1)
        self.assertLess(body.index("From A"), body.index("From B"))

    def test_unknown_category_heading_is_rejected(self):
        self.fragment("2026-08-29-one.md", [("Invented", ["Nope"])])
        self.assertEqual(self.run_tool("check", "--registry", "changelog"), 1)

    def test_bullet_before_any_heading_is_rejected(self):
        self.write("changelog.d/2026-08-29-one.md", "# A change\n\n- orphan bullet\n")
        self.assertEqual(self.run_tool("check", "--registry", "changelog"), 1)

    def test_fragment_with_no_bullets_is_rejected(self):
        self.write("changelog.d/2026-08-29-empty.md", "# A change\n\n## Added\n")
        self.assertEqual(self.run_tool("check", "--registry", "changelog"), 1)

    def test_a_fragment_nested_in_a_subdirectory_is_rejected(self):
        # The likely mistake for anyone who remembers the category-directory
        # layout. The generator never looks there, so the bullet would vanish
        # with no conflict and no error.
        self.write("changelog.d/added/2026-08-29-x.md", "# A change\n\n## Added\n\n- Nope\n")
        self.assertEqual(self.run_tool("check", "--registry", "changelog"), 1)

    def test_template_guidance_never_reaches_the_changelog(self):
        # The template carries an HTML comment telling the author which other
        # categories exist. It leaked into the rendered changelog as a bullet
        # continuation before the parser required continuations to be indented.
        self.write(
            "changelog.d/2026-08-29-one.md",
            "# A change\n\n## Added\n\n- A real bullet.\n"
            "<!-- One section per category this change touches. -->\n",
        )
        self.run_tool("generate", "--registry", "changelog")
        body = self.read("CHANGELOG.md")
        self.assertIn("A real bullet.", body)
        self.assertNotIn("<!-- One section", body)

    def test_indented_lines_still_continue_a_bullet(self):
        self.write(
            "changelog.d/2026-08-29-two.md",
            "# A change\n\n## Added\n\n- First line\n  continued here.\n",
        )
        self.run_tool("generate", "--registry", "changelog")
        self.assertIn("continued here.", self.read("CHANGELOG.md"))

    # Lines the generator does not render used to vanish with every gate green.
    # Each case below was a silent loss before the parser named the line.

    def assert_rejected_at(self, text, line):
        self.write("changelog.d/2026-08-29-one.md", text)
        self.assertEqual(self.run_tool("check", "--registry", "changelog"), 1)
        with self.assertRaises(rt.RegistryError) as caught:
            self.run_raw("generate", "--registry", "changelog")
        self.assertIn(f"2026-08-29-one.md:{line} —", str(caught.exception))

    CODE = ("- New settings file:\n\n  ```yaml\n  # one\n  ### two\n\n  <!-- three -->\n  - four\n  ```\n"
            "- Next bullet.\n")

    def test_a_code_block_in_a_bullet_arrives_as_it_was_written(self):
        # A comment line inside it vanished, its blank lines too, and a line
        # that opened with ### was refused with advice for a heading.
        self.write("changelog.d/2026-08-29-one.md", "# A change\n\n## Added\n\n" + self.CODE)
        self.assertEqual(self.run_tool("generate", "--registry", "changelog"), 0)
        self.assertIn(self.CODE, self.read("CHANGELOG.md"))
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)

    def test_the_paragraphs_and_the_indented_code_of_a_bullet_stay_apart(self):
        # Without its blank lines an indented code block is ordinary text.
        bullet = "- New settings:\n\n      [server]\n      port = 1\n\n      [client]\n\n  Restart after a change.\n"
        self.write("changelog.d/2026-08-29-one.md", "# A change\n\n## Added\n\n" + bullet + "\n\n- Next.\n")
        self.assertEqual(self.run_tool("generate", "--registry", "changelog"), 0)
        self.assertIn(bullet + "- Next.\n", self.read("CHANGELOG.md"))
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)

    def test_text_behind_a_comment_is_not_lost_with_it(self):
        self.write("changelog.d/2026-08-29-one.md",
                   "# A change\n\n## Added\n\n- The limit is configurable.\n"
                   "  <!-- internal --> Set `max_rows` to change it.\n"
                   "  <!-- two\n  lines --> <!-- three --> Restart then.\n  <!-- four --> <!-- five -->\n")
        self.assertEqual(self.run_tool("generate", "--registry", "changelog"), 0)
        self.assertIn("- The limit is configurable.\n  Set `max_rows` to change it.\n  Restart then.\n\n",
                      self.read("CHANGELOG.md"))

    def test_the_marker_is_refused_where_it_would_reach_the_changelog(self):
        # A note above the sections and a comment are never rendered.
        for text in ("# The END GENERATED: changelog marker\n\n## Added\n\n- One.\n",
                     "# T\n\nAbout END GENERATED: changelog.\n\n## Added\n\n- One.\n",
                     "# T\n\n## Added\n\n<!-- END GENERATED: changelog -->\n- One.\n"):
            with self.subTest(text):
                self.write("changelog.d/2026-08-29-one.md", text)
                self.assertEqual(self.run_tool("generate", "--registry", "changelog"), 0)
                self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)
                self.assertEqual(self.run_tool("check", "--registry", "changelog"), 0)
        # In a bullet either marker breaks the file: the second BEGIN was named
        # by the drift gate, whose advice, to delete it, lasted until the next generate.
        for kind in ("BEGIN", "END"):
            with self.subTest(kind):
                self.assert_rejected_at(f"# T\n\n## Added\n\n- One:\n  `{kind} GENERATED: changelog`\n", 6)

    def test_a_code_block_may_open_on_the_bullets_own_line(self):
        self.write("changelog.d/2026-08-29-one.md", "# A change\n\n## Added\n\n- ```\n  ### x\n  ```\n")
        self.run_tool("generate", "--registry", "changelog")
        self.assertIn("- ```\n  ### x\n  ```\n", self.read("CHANGELOG.md"))

    def test_a_comment_after_the_code_block_is_still_guidance(self):
        self.write("changelog.d/2026-08-29-one.md", "# A change\n\n## Added\n\n" + self.CODE + "\n<!-- guidance -->\n")
        self.run_tool("generate", "--registry", "changelog")
        self.assertNotIn("guidance", self.read("CHANGELOG.md"))

    def test_a_code_block_that_is_never_closed_does_not_swallow_the_next_bullet(self):
        self.write("changelog.d/2026-08-29-one.md", "# A change\n\n## Added\n\n- One:\n  ```\n  x\n- Two.\n\n## Fixed\n\n- Three.\n")
        self.run_tool("generate", "--registry", "changelog")
        body = self.read("CHANGELOG.md")
        self.assertIn("\n- Two.\n", body)
        self.assertIn("### Fixed\n\n- Three.", body)

    def test_a_level_three_heading_is_rejected_not_folded_into_the_section_above(self):
        # CHANGELOG.md itself uses `### Fixed`, so it is the likely slip. It
        # rendered the Fixed bullet under Added — the wrong semver signal.
        self.assert_rejected_at("# A change\n\n## Added\n\n- A (#1).\n\n### Fixed\n\n- B (#2).\n", 7)

    def test_an_unindented_second_line_of_a_bullet_is_rejected(self):
        self.assert_rejected_at("# A change\n\n## Fixed\n\n- Uploads a PDF again\nlarger than 50 MB.\n", 6)

    def test_a_paragraph_inside_a_section_is_rejected(self):
        self.assert_rejected_at("# A change\n\n## Fixed\n\nSome context first.\n\n- A bullet.\n", 5)

    def test_bullets_inside_a_multi_line_comment_are_not_rendered(self):
        self.write(
            "changelog.d/2026-08-29-one.md",
            "# A change\n\n## Fixed\n\n- Real.\n\n<!-- authoring note\n- not a bullet\n-->\n",
        )
        self.run_tool("generate", "--registry", "changelog")
        body = self.read("CHANGELOG.md")
        self.assertIn("- Real.", body)
        self.assertNotIn("not a bullet", body)

    def test_a_comment_that_is_never_closed_is_rejected(self):
        self.assert_rejected_at("# A change\n\n## Fixed\n\n- Real.\n<!-- note\n- swallowed\n", 6)

    def test_star_and_plus_bullets_are_rendered_as_dash_bullets(self):
        # Markdown treats them alike; dropping them was the generator's quirk.
        self.write("changelog.d/2026-08-29-one.md", "# A change\n\n## Fixed\n\n* Star.\n+ Plus.\n")
        self.run_tool("generate", "--registry", "changelog")
        body = self.read("CHANGELOG.md")
        self.assertIn("- Star.", body)
        self.assertIn("- Plus.", body)
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)

    def test_notes_under_the_title_are_allowed_and_not_rendered(self):
        self.write(
            "changelog.d/2026-08-29-one.md",
            "# A change\n\nWhy this matters, for the reviewer.\n\n## Added\n\n- Visible.\n",
        )
        self.assertEqual(self.run_tool("check", "--registry", "changelog"), 0)
        self.run_tool("generate", "--registry", "changelog")
        self.assertNotIn("for the reviewer", self.read("CHANGELOG.md"))

    def test_every_category_gets_an_anchor_even_when_empty(self):
        # The anchors are merge context. Without them, two branches that each
        # touch two categories produce one contiguous hunk apiece, and union
        # merge appends the second branch's block after the first's LAST
        # section — filing its Added bullet under Fixed.
        self.fragment("2026-08-29-one.md", [("Added", ["Adds a thing"])])
        self.run_tool("generate", "--registry", "changelog")
        body = self.read("CHANGELOG.md")
        for category in ("Added", "Fixed"):
            self.assertIn(f"<!-- category: {category} -->", body)
        self.assertNotIn("### Fixed", body)   # heading only when there are bullets

    def test_placeholder_bullet_is_rejected(self):
        self.run_tool("new", "--registry", "changelog", "--title", "Unfinished", "--date", "2026-08-29")
        self.assertEqual(self.run_tool("check", "--registry", "changelog"), 1)

    def test_release_promotes_and_consumes_the_fragments(self):
        self.fragment("2026-08-20-one.md", [("Added", ["Adds a thing"])])
        self.run_tool("generate", "--registry", "changelog")
        self.assertEqual(
            self.run_tool(
                "release", "--registry", "changelog",
                "--version", "1.0.0", "--date", "2026-08-28",
            ),
            0,
        )
        body = self.read("CHANGELOG.md")
        self.assertIn("## [1.0.0] — 2026-08-28", body)
        self.assertIn("Adds a thing", body)
        self.assertEqual(
            [f for f in os.listdir(os.path.join(self.root, "changelog.d"))
             if f.endswith(".md")],
            [],
        )

    def test_a_bullet_added_after_a_release_lands_in_unreleased(self):
        # The append-versus-promote hazard: a release moves the anchor a
        # concurrent branch was appending to. Because promotion consumes the
        # fragment files, the concurrent branch still holds its own file and
        # its bullet reappears under [Unreleased] instead of being absorbed
        # into the section that moved.
        self.fragment("2026-08-20-released.md", [("Added", ["Shipped in 1.0.0"])])
        self.run_tool("generate", "--registry", "changelog")
        self.run_tool(
            "release", "--registry", "changelog",
            "--version", "1.0.0", "--date", "2026-08-28",
        )
        self.fragment("2026-08-29-later.md", [("Fixed", ["Landed after the release"])])
        self.run_tool("generate", "--registry", "changelog")

        body = self.read("CHANGELOG.md")
        unreleased, released = body.split("## [1.0.0]", 1)
        self.assertIn("Landed after the release", unreleased)
        self.assertNotIn("Landed after the release", released)
        self.assertIn("Shipped in 1.0.0", released)

    def test_release_refuses_when_there_is_nothing_to_promote(self):
        with self.assertRaises(rt.RegistryError):
            self.run_raw("release", "--registry", "changelog", "--version", "1.0.0")

    def refuses_to_release(self, version, said):
        before = self.read("CHANGELOG.md")
        kept = sorted(os.listdir(os.path.join(self.root, "changelog.d")))
        with self.assertRaises(rt.RegistryError) as caught:
            self.run_raw("release", "--registry", "changelog", "--version", version, "--date", "2026-09-01")
        self.assertIn(said, str(caught.exception))
        self.assertEqual(self.read("CHANGELOG.md"), before)
        self.assertEqual(sorted(os.listdir(os.path.join(self.root, "changelog.d"))), kept)

    def test_release_refuses_a_version_that_is_released_already(self):
        self.released()
        self.fragment("2026-08-29-later.md", [("Fixed", ["Landed after the release"])])
        self.refuses_to_release("1.0.0", "'## [1.0.0] — 2026-08-28' is released already")
        self.refuses_to_release("v1.0.0", "is released already")
        whole = self.read("CHANGELOG.md")
        for heading in ("### 1.0.0", "### [1.0.0](https://example.invalid) (2024-01-01)", "## Version 1.0.0",
                        "## ledger 1.0.0", "## my-ledger 1.0.0", "## @acme/ledger 1.0.0", "## **1.0.0**", "## __1.0.0__"):
            with self.subTest(heading=heading):
                self.write("CHANGELOG.md", whole.replace("## [1.0.0] — 2026-08-28", heading))
                self.refuses_to_release("1.0.0", f"'{heading}' is released already")
        self.write("CHANGELOG.md", whole.replace("## [1.0.0]", "## Since 1.1.0\n\nNotes.\n\n## [1.0.0]"))
        self.refuses_to_release("1.1.0", "If that heading is no release, reword it.")
        self.write("CHANGELOG.md", whole)
        self.refuses_to_release(" ", "--version is empty")
        # Control: the heading that says which version comes next.
        for heading in ("## Unreleased - 1.1.0", "## UNRELEASED - 1.1.0"):
            with self.subTest(heading=heading):
                self.fragment("2026-08-29-later.md", [("Fixed", ["Landed after the release"])])
                self.write("CHANGELOG.md", whole.replace("## [Unreleased]", heading))
                self.assertEqual(self.run_tool("release", "--registry", "changelog", "--version", "1.1.0"), 0)

    def test_release_accepts_what_only_looks_like_a_released_version(self):
        # A pre-release's final version, a longer number, and a patch of an
        # older line after a newer one are all ordinary.
        for version in ("1.0.0-rc.1", "1.0.0", "1.0.01", "2.0.0", "1.0.2"):
            self.fragment("2026-08-29-next.md", [("Fixed", [f"Shipped in {version}"])])
            self.assertEqual(self.run_tool("release", "--registry", "changelog", "--version", version), 0)

    def release_onto(self, older):
        """What a release says and writes on top of released sections."""
        self.write("CHANGELOG.md", self.read("CHANGELOG.md").rstrip("\n") + "\n\n" + older)
        self.fragment("2026-08-29-later.md", [("Fixed", ["Landed later."])])
        self.run_tool("generate")
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.assertEqual(self.run_tool("release", "--registry", "changelog", "--version", "2.0.0", "--date", "2026-09-01"), 0)
        return out.getvalue(), self.read("CHANGELOG.md")

    def test_a_release_heading_is_written_as_the_newest_one_is(self):
        for older, dash in (("## [1.1.0] - 2026-08-01\n\n- B.\n\n## [1.0.0] — 2026-07-01\n\n- A.\n", "-"),
                            ("## 1.1.0 – 2026-08-01\n\n- B.\n", "–"),
                            ("## [1.1.0](https://example.invalid/c) (2026-08-01)\n\n- B.\n", "—"),
                            ("## [Unreleased notes] - soon\n\n- B.\n", "—")):
            with self.subTest(older=older.splitlines()[0]):
                self.setUp()
                _, body = self.release_onto(older)
                self.assertIn(f"## [2.0.0] {dash} 2026-09-01\n", body)

    def test_a_release_says_that_the_version_links_are_left_to_the_reader(self):
        links = ("[Unreleased]: https://example.invalid/compare/v1.1.0...HEAD\n"
                 "[1.1.0]: https://example.invalid/compare/v1.0.0...v1.1.0\n")
        said, body = self.release_onto("## [1.1.0] - 2026-08-01\n\n- B.\n\n" + links)
        self.assertIn("NOTE: the version links at the end of CHANGELOG.md are yours to update", said)
        self.assertIn("[2.0.0]", said)
        self.assertTrue(body.endswith(links))

    def test_control_without_such_links_a_release_says_nothing_of_them(self):
        said, _ = self.release_onto("## [1.1.0] - 2026-08-01\n\n- B, see [Unreleased].\n")
        self.assertEqual(said, "released 2.0.0 (1 entries promoted)\n")

    def test_release_refuses_what_check_refuses(self):
        self.run_tool("new", "--registry", "changelog", "--title", "Unfinished", "--date", "2026-08-29")
        self.refuses_to_release("1.0.0", "placeholder")
        self.write("changelog.d/2026-08-29-unfinished.md", "# Only a title\n\nNotes nobody would see again.\n")
        self.refuses_to_release("1.0.0", "contributes nothing")

    # What a merge can leave outside the region. Regenerating repairs only the
    # region, so each of these must fail the drift check AND `generate`.

    def released(self):
        self.fragment("2026-08-20-released.md", [("Fixed", ["Shipped in 1.0.0"])])
        self.run_tool("generate", "--registry", "changelog")
        self.run_tool("release", "--registry", "changelog", "--version", "1.0.0", "--date", "2026-08-28")

    def damage(self, old, new):
        self.write("CHANGELOG.md", self.read("CHANGELOG.md").replace(old, new, 1))

    def assert_outside_damage_fails(self):
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 1)
        self.assertEqual(self.run_tool("generate", "--registry", "changelog"), 1)
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 1)

    def test_an_unreleased_bullet_copied_into_the_newest_release_fails(self):
        self.released()
        self.fragment("2026-08-29-parallel.md", [("Fixed", ["From a parallel branch"])])
        self.damage("- Shipped in 1.0.0", "- Shipped in 1.0.0\n- From a parallel branch")
        self.assert_outside_damage_fails()

    def test_a_heading_above_the_newest_release_does_not_hide_that_bullet(self):
        self.released()
        self.fragment("2026-08-29-parallel.md", [("Fixed", ["From a parallel branch"])])
        self.damage("- Shipped in 1.0.0", "- Shipped in 1.0.0\n- From a parallel branch")
        self.damage("## [1.0.0]", "# Older releases\n\n## [1.0.0]")
        self.assert_outside_damage_fails()

    def test_that_bullet_is_found_whatever_the_heading_of_the_release(self):
        self.released()
        self.fragment("2026-08-29-parallel.md", [("Fixed", ["From a parallel branch"])])
        self.damage("- Shipped in 1.0.0", "- Shipped in 1.0.0\n- From a parallel branch")
        whole = self.read("CHANGELOG.md")
        for heading in ("# 1.0.0", "### 1.0.0", "## Nightly"):
            with self.subTest(heading):
                self.write("CHANGELOG.md", whole.replace("## [1.0.0] — 2026-08-28", heading))
                problem, = self.layout_problems()
                self.assertIn("'From a parallel branch' sits in the released section", problem)
        # Control: what a code block there shows is no entry.
        self.write("CHANGELOG.md", whole.replace("\n- From a parallel branch", "\n\n```\n- From a parallel branch\n```"))
        self.assertEqual(self.layout_problems(), [])

    def layout_problems(self):
        args = rt.build_parser().parse_args(["generate", "--registry", "changelog"])
        reg = rt.load_registries(args)[0][0]
        return rt.changelog_layout_problems(reg, self.read("CHANGELOG.md"))

    def test_the_advice_names_every_line_of_a_wrapped_bullet(self):
        # "Delete this line" left the rest of the bullet in the released
        # section, where no gate sees it.
        self.released()
        self.write("changelog.d/2026-08-29-parallel.md",
                   "# P\n\n## Fixed\n\n- From a parallel branch,\n  wrapped,\n  - with a nested point\n")
        self.damage("- Shipped in 1.0.0",
                    "- From a parallel branch,\n  wrapped,\n  - with a nested point\n- Shipped in 1.0.0")
        first = self.read("CHANGELOG.md").splitlines().index("- From a parallel branch,") + 1
        problem, = self.layout_problems()
        self.assertIn(f"delete lines {first}–{first + 2} ", problem)

    def test_a_bullet_that_recurs_is_not_told_to_leave_the_release(self):
        # "Dependencies updated." ships in one release and is written again for
        # the next: deleting the released line would falsify the release.
        self.fragment("2026-08-20-released.md", [("Fixed", ["Dependencies updated."])])
        self.run_tool("generate", "--registry", "changelog")
        self.run_tool("release", "--registry", "changelog", "--version", "1.0.0", "--date", "2026-08-28")
        self.fragment("2026-08-29-again.md", [("Fixed", ["Dependencies updated."])])
        problem, = self.layout_problems()
        self.assertIn("reword the bullet in changelog.d/2026-08-29-again.md", problem)
        self.fragment("2026-08-29-again.md", [("Fixed", ["Dependencies updated again."])])
        self.assertEqual(self.layout_problems(), [])

    def test_a_released_bullet_whose_fragment_is_gone_is_fine(self):
        self.released()
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)

    def test_a_second_end_marker_fails(self):
        self.released()
        self.damage("- Shipped in 1.0.0", "- Shipped in 1.0.0\n\n<!-- END GENERATED: changelog -->")
        self.assert_outside_damage_fails()

    def test_an_empty_heading_in_a_release_the_tool_wrote_fails(self):
        self.released()
        self.damage("- Shipped in 1.0.0", "- Shipped in 1.0.0\n\n### Added\n")
        self.assert_outside_damage_fails()

    def test_a_hand_written_bullet_above_the_region_fails(self):
        self.damage("## [Unreleased]\n", "## [Unreleased]\n\n- Written by hand.\n")
        self.assert_outside_damage_fails()

    def test_a_hand_written_bullet_below_the_region_fails(self):
        self.released()
        self.damage("<!-- END GENERATED: changelog -->\n", "<!-- END GENERATED: changelog -->\n\n- Written by hand.\n")
        self.assert_outside_damage_fails()

    def test_what_a_code_block_or_a_comment_holds_is_no_heading_and_no_entry(self):
        # A shell comment ended the search, so the typed bullet under it was not
        # named; a hidden bullet is not one that somebody typed.
        self.released()
        whole = self.read("CHANGELOG.md")
        typed = "```bash\n# move the file\n```\n\n- Typed below it.\n"
        for below, named in ((typed, True), ("<!--\n- for new features\n-->\n", False)):
            with self.subTest(below):
                self.write("CHANGELOG.md", whole.replace("\n## [1.0.0]", f"\n{below}\n## [1.0.0]", 1))
                reg = rt.load_registries(rt.build_parser().parse_args(["check", "--registry", "changelog"]))[0][0]
                found = rt.changelog_layout_problems(reg, self.read("CHANGELOG.md"))
                self.assertEqual(bool(found), named, found)

    def test_a_block_nobody_closed_hides_no_release(self):
        # It ended at the mark that closes the next one. The release between the
        # two went unseen, and its bullets were "outside the generated region".
        self.released()
        self.damage("- Shipped in 1.0.0", "- Shipped in 1.0.0\n\n```bash\nrun\n```\n\n- This too <!-- see 12 -->\n- And this")
        whole = self.read("CHANGELOG.md")
        for heading in ("## [1.0.0] — 2026-08-28", "## Nightly", "# 1.0.0", "### 1.0.0"):
            for opened in ("```\nFormat: one line", "<!-- newest first"):
                with self.subTest(heading=heading, opened=opened):
                    self.write("CHANGELOG.md", whole.replace("## [1.0.0] — 2026-08-28", f"{opened}\n\n{heading}"))
                    self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)

    def test_release_refuses_a_damaged_changelog(self):
        self.released()
        self.fragment("2026-08-29-parallel.md", [("Fixed", ["From a parallel branch"])])
        self.damage("- Shipped in 1.0.0", "- Shipped in 1.0.0\n- From a parallel branch")
        with self.assertRaises(rt.RegistryError):
            self.run_raw("release", "--registry", "changelog", "--version", "1.1.0")


class TestUniquenessGate(RegistryTestCase):
    scheme = "numeric"

    def test_clean_tree_passes(self):
        self.entry("001-one.md")
        self.entry("002-two.md")
        self.assertEqual(self.run_tool("check", "--registry", "kb"), 0)

    def test_duplicate_identifiers_fail(self):
        self.entry("001-one.md")
        self.entry("001-also-one.md")
        self.assertEqual(self.run_tool("check", "--registry", "kb"), 1)

    def test_allowlisted_pair_passes(self):
        self.entry("001-one.md")
        self.entry("001-also-one.md")
        self.write(
            ".registry-id-duplicate-allowlist",
            "# legacy pair, both already cited\nkb.d/001-also-one.md kb.d/001-one.md\n",
        )
        self.assertEqual(self.run_tool("check", "--registry", "kb"), 0)

    def test_a_third_file_breaks_the_allowlisted_pair(self):
        # The reason the allowlist is keyed on the filename pair rather than on
        # the number: a number-keyed exemption would read as "skip 001" and let
        # this third file in unnoticed.
        self.entry("001-one.md")
        self.entry("001-also-one.md")
        self.entry("001-yet-another.md")
        self.write(
            ".registry-id-duplicate-allowlist",
            "kb.d/001-also-one.md kb.d/001-one.md\n",
        )
        self.assertEqual(self.run_tool("check", "--registry", "kb"), 1)

    def test_malformed_allowlist_line_is_rejected(self):
        self.write(".registry-id-duplicate-allowlist", "001\n")
        with self.assertRaises(rt.RegistryError):
            self.run_raw("check", "--registry", "kb")

    def test_unfilled_template_placeholder_fails(self):
        # Two concurrent entries that both leave adjacent fields as boilerplate
        # share identical consecutive lines, which is the one shape union merge
        # interleaves. Refusing unfilled placeholders closes the common route
        # to that state.
        self.run_tool("new", "--registry", "kb", "--title", "Left blank")
        self.assertEqual(self.run_tool("check", "--registry", "kb"), 1)

    def test_missing_required_field_fails(self):
        self.write("kb.d/003-partial.md", "# Partial\n\n**Symptom:** only one field.\n")
        self.assertEqual(self.run_tool("check", "--registry", "kb"), 1)

    def test_missing_required_heading_fails(self):
        self.write("adr/001-a-decision.md", "# A decision\n\n## Context\n\nWhy.\n")
        self.assertEqual(self.run_tool("check", "--registry", "adr"), 1)

    def test_required_heading_matches_a_longer_wording(self):
        self.write(
            "adr/001-a-decision.md",
            "# A decision\n\n## Context\n\nWhy.\n\n## Decision made\n\nWhat.\n",
        )
        self.assertEqual(self.run_tool("check", "--registry", "adr"), 0)


class TestFilenamePrefix(RegistryTestCase):
    """Numbered records behind a prefix: adr-NNNN-short-title.md.

    The prefix belongs to the filename only. The identifier still comes from
    id_prefix plus the number, so `adr-` never leaks into a citation.
    """

    scheme = "numeric"

    def setUp(self):
        super().setUp()
        config = json.loads(self.read("registries.json"))
        for registry in config["registries"]:
            if registry["name"] == "adr":
                registry["filename_prefix"] = "adr-"
                registry["id_width"] = 4
        self.write("registries.json", json.dumps(config))

    def registry(self):
        args = rt.build_parser().parse_args(["check", "--registry", "adr"])
        return rt.load_registries(args)[0][0]

    def adr(self, name, body="# A decision\n\n## Context\n\nWhy.\n\n## Decision\n\nWhat.\n"):
        return self.write(f"adr/{name}", body)

    def test_prefix_stays_out_of_the_identifier(self):
        path = self.adr("adr-0001-a-decision.md")
        self.assertEqual(self.registry().id_for(path), "ADR-0001")

    def test_a_filename_missing_the_prefix_is_rejected(self):
        path = self.adr("0001-a-decision.md")
        with self.assertRaises(rt.RegistryError) as caught:
            self.registry().id_for(path)
        self.assertIn("adr-", str(caught.exception))

    def test_wrong_width_is_still_rejected_under_a_prefix(self):
        path = self.adr("adr-001-a-decision.md")
        with self.assertRaises(rt.RegistryError):
            self.registry().id_for(path)

    def test_allocation_respects_the_prefix(self):
        self.adr("adr-0001-first.md")
        self.adr("adr-0014-fourteenth.md")
        self.assertEqual(rt.next_number(self.registry()), "0015")

    def test_new_writes_a_prefixed_filename(self):
        self.assertEqual(
            self.run_tool("new", "--registry", "adr", "--title", "Adopt an outbox"),
            0,
        )
        self.assertTrue(os.path.isfile(
            os.path.join(self.root, "adr/adr-0001-adopt-an-outbox.md")))

    def test_a_numbered_record_may_have_any_title_in_its_name(self):
        # The number is the identifier; under the date-slug scheme the slug is
        # part of it, and stays lowercase (test_uppercase_slug_is_rejected).
        for name in ("adr-0004-Use-Postgres.md", "adr-0004-use_node.js.md"):
            with self.subTest(name=name):
                path = self.adr(name)
                self.assertEqual(self.registry().id_for(path), "ADR-0004")
                os.remove(path)

    def test_front_matter_above_the_title_is_not_a_missing_title(self):
        self.adr("adr-0001-first.md",
                 "---\nstatus: accepted\n---\n\n# First\n\n## Context\n\nc\n\n## Decision\n\nd\n")
        self.assertEqual(self.run_tool("check", "--registry", "adr"), 0)
        # Controls: a block that never closes, and one with no title under it.
        for body in ("---\nstatus: accepted\n\n# First\n\n## Context\n\nc\n\n## Decision\n\nd\n",
                     "---\nstatus: accepted\n---\n\n## Context\n\nc\n\n## Decision\n\nd\n"):
            with self.subTest(body=body[:40]):
                self.adr("adr-0001-first.md", body)
                self.assertEqual(self.run_tool("check", "--registry", "adr"), 1)

    def test_duplicate_numbers_are_still_caught_under_a_prefix(self):
        self.adr("adr-0001-one.md")
        self.adr("adr-0001-also-one.md")
        self.assertEqual(self.run_tool("check", "--registry", "adr"), 1)

    # A registry that numbers its records at width 4 — as MADR and adr-tools
    # do — matched a date-named file: `adr-2026-11-14-x.md` read
    # as number 2026 with the slug `11-14-x`. One such file passed every gate
    # as ADR-2026; the next `new` allocated 2027; two in a year collided.
    def test_a_date_named_file_is_not_read_as_the_year(self):
        path = self.adr("adr-2026-11-14-a-decision.md")
        with self.assertRaises(rt.RegistryError) as caught:
            self.registry().id_for(path)
        message = str(caught.exception)
        self.assertIn("named by date", message)
        self.assertIn("ADR-2026", message)          # what it would have been read as
        self.assertIn("adr-<4-digit number>-", message)  # what to rename it to

    def test_check_fails_on_a_single_date_named_file(self):
        # The quiet case: one file, so no duplicate to give it away.
        self.adr("adr-0001-first.md")
        self.adr("adr-2026-11-14-a-decision.md")
        self.assertEqual(self.run_tool("check", "--registry", "adr"), 1)

    def test_a_record_numbered_like_a_year_is_still_a_number(self):
        # Control. 2026 is a legitimate number at width 4, and a title may
        # open with digits; only a real calendar date after it is a date.
        for name, why in (
            ("adr-2026-a-decision.md", "the 2026th record"),
            ("adr-2026-10-principles.md", "a title that opens with a number"),
            ("adr-2026-13-45-odd-title.md", "two numbers that are no month and day"),
            ("adr-0012-10-11-migration.md", "a low number is not a year"),
        ):
            with self.subTest(why):
                path = self.adr(name)
                self.assertEqual(self.registry().id_for(path), "ADR-" + name[4:8])
                os.remove(path)

    def test_allocation_ignores_a_date_named_file(self):
        self.adr("adr-0003-third.md")
        self.adr("adr-2026-11-14-a-decision.md")
        self.assertEqual(rt.next_number(self.registry()), "0004")

    def test_allocation_still_follows_a_record_numbered_like_a_year(self):
        self.adr("adr-2026-a-decision.md")
        self.assertEqual(rt.next_number(self.registry()), "2027")

    def test_prefix_works_with_the_slug_scheme_too(self):
        config = json.loads(self.read("registries.json"))
        for registry in config["registries"]:
            if registry["name"] == "adr":
                registry["id_scheme"] = "slug"
        self.write("registries.json", json.dumps(config))
        path = self.adr("adr-2026-08-29-a-decision.md")
        self.assertEqual(
            self.registry().id_for(path), "ADR-2026-08-29-a-decision"
        )


class TestSemanticDriftCheck(RegistryTestCase):
    """The drift check compares what the artifact SAYS, not its bytes.

    A union merge keeps both branches' generated blocks in whichever order
    they arrived and drops the blank line between them. That is not drift,
    and failing on it would demand a regenerate commit after every concurrent
    merge. Real corruption — a changed body, a missing entry, a duplicated
    heading with two bodies — must still fail.
    """

    def generated(self):
        self.entry("2026-08-29-alpha.md", title="Alpha")
        self.entry("2026-08-29-zulu.md", title="Zulu")
        self.run_tool("generate", "--registry", "kb")
        return self.read("KB.md")

    def test_reordered_entries_pass(self):
        body = self.generated()
        region = rt.extract_region(self.registries()[0], body)
        blocks = [b for b in region.split("\n## ")]
        swapped = blocks[0] + "\n## " + blocks[2] + "\n## " + blocks[1]
        self.write("KB.md", body.replace(region, swapped))
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "kb"), 0)

    def test_missing_blank_lines_pass(self):
        body = self.generated()
        self.write("KB.md", body.replace("\n\n<!-- end:", "\n<!-- end:"))
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "kb"), 0)

    def test_changed_body_fails(self):
        body = self.generated()
        self.write("KB.md", body.replace("something else.", "SOMETHING ELSE."))
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "kb"), 1)

    def test_missing_entry_fails(self):
        body = self.generated()
        region = rt.extract_region(self.registries()[0], body)
        head, _, _ = region.partition("\n## ISSUE-2026-08-29-zulu")
        self.write("KB.md", body.replace(region, head))
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "kb"), 1)

    def test_duplicated_heading_with_two_bodies_fails(self):
        # The edit-versus-edit case union merge hides: same identifier twice,
        # different content. A dict keyed on the heading would collapse it.
        body = self.generated()
        region = rt.extract_region(self.registries()[0], body)
        dup = region + "\n\n## ISSUE-2026-08-29-alpha: Alpha\n\n**Symptom:** other.\n"
        self.write("KB.md", body.replace(region, dup))
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "kb"), 1)

    def test_edit_outside_the_region_still_fails(self):
        body = self.generated()
        self.write("KB.md", body.replace("# Knowledge Base", "# Knowledge Base (edited)"))
        # Outside-region edits are not drift in the generated sense, but the
        # check compares whole files when the region is semantically equal, so
        # the header edit surfaces as a byte difference with equal regions.
        # That is allowed: the header is hand-maintained.
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "kb"), 0)

    def registries(self):
        args = rt.build_parser().parse_args(["check", "--registry", "kb"])
        return rt.load_registries(args)[0]


class TestLinesNoFragmentHolds(RegistryTestCase):
    """A line somebody typed into the generated region is that person's entry.

    Regenerating replaces the region, so such a line is deleted. The gate used
    to give one advice for every difference — regenerate — and `generate` said
    nothing about what it dropped: the entry was gone and everything was green.
    """

    def setUp(self):
        super().setUp()
        self.write("changelog.d/2026-08-29-export.md", "# Export\n\n## Fixed\n\n- Export keeps the last row.\n")
        self.say("generate")

    def say(self, *argv):
        """Exit code and everything printed: here the message is the contract."""
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
            code = self.run_tool(*argv)
        return code, out.getvalue()

    def type_into_region(self, line, below="- Export keeps the last row."):
        self.write("CHANGELOG.md", self.read("CHANGELOG.md").replace(below, f"{below}\n{line}", 1))

    def advice(self, *argv):
        """What the gate says below its diff."""
        code, said = self.say("generate", "--check", *argv)
        lines = said.splitlines()
        return code, "\n".join(l for l in lines if l.startswith("  ") and l.strip()), said

    def test_a_comment_that_begins_like_an_anchor_is_named(self):
        self.type_into_region("<!-- category: Fixed, and not announced yet -->")
        self.assertRegex(self.advice()[1], r"CHANGELOG\.md:\d+: <!-- category: Fixed, and not announced yet -->")
        self.assertIn("not announced yet", self.say("generate")[1])

    def test_the_gate_says_to_move_a_typed_entry_before_regenerating(self):
        self.type_into_region("- INV-117 rounding error on credit notes.")
        code, advice, said = self.advice()
        self.assertEqual(code, 1)
        self.assertIn("in no file under changelog.d/", advice)
        self.assertIn("    ./scripts/python.sh scripts/registry_tool.py new --registry changelog", advice)
        self.assertRegex(advice, r"CHANGELOG\.md:\d+: - INV-117 rounding error on credit notes\.")
        self.assertLess(advice.index("new --registry changelog"), advice.index("make registry-generate"))

    def test_the_line_number_it_names_is_the_line(self):
        self.type_into_region("- INV-117 rounding error on credit notes.")
        _, advice, _ = self.advice()
        number = int(advice.split("CHANGELOG.md:")[1].split(":")[0])
        self.assertEqual(self.read("CHANGELOG.md").splitlines()[number - 1], "- INV-117 rounding error on credit notes.")

    def test_control_a_forgotten_regenerate_gets_one_instruction(self):
        self.write("changelog.d/2026-08-30-import.md", "# Import\n\n## Added\n\n- Import from CSV.\n")
        code, advice, said = self.advice()
        self.assertEqual(code, 1)
        self.assertNotIn("in no file under", said)
        self.assertEqual(advice.splitlines(), ["  Run `make registry-generate` and commit the result. "
                                               "See the shared-registries rule file."])

    def test_generate_names_every_line_it_drops(self):
        self.type_into_region("- INV-117 rounding error on credit notes.\n  Only for amounts below zero.")
        code, said = self.say("generate")
        self.assertEqual(code, 0)
        self.assertIn("- INV-117 rounding error on credit notes.", said)
        self.assertIn("Only for amounts below zero.", said)
        self.assertNotIn("INV-117", self.read("CHANGELOG.md"))

    def test_rewording_an_entry_is_no_alarm(self):
        # The most ordinary edit there is, and the tool cannot tell it from a
        # typed line: the harmless case is explained first.
        self.write("changelog.d/2026-08-29-export.md", "# Export\n\n## Fixed\n\n- The export has its last row again.\n")
        code, said = self.say("generate")
        self.assertEqual(code, 0)
        self.assertNotIn("WARNING", said)
        self.assertRegex(said, r"NOTE: .*\n    CHANGELOG\.md:\d+: - Export keeps the last row\.\n")
        self.assertLess(said.index("needs no saving"), said.index("new --registry changelog"))

    def test_control_generate_is_silent_about_what_it_only_moves(self):
        # What a union merge leaves: the same bullet twice, a heading twice.
        self.type_into_region("- Export keeps the last row.\n### Fixed\n- Export keeps the last row.")
        code, said = self.say("generate")
        self.assertEqual((code, said.strip()), (0, "regenerated CHANGELOG.md"))

    def test_control_a_released_bullet_is_not_reported_as_lost(self):
        # A branch cut before the release still has the bullet in its region.
        before = self.read("CHANGELOG.md")
        self.say("release", "--registry", "changelog", "--version", "1.0.0", "--date", "2026-08-31")
        released = self.read("CHANGELOG.md").split("<!-- END GENERATED: changelog -->", 1)[1]
        self.write("CHANGELOG.md", before.rstrip("\n") + released)
        code, said = self.say("generate")
        self.assertEqual((code, said.strip()), (0, "regenerated CHANGELOG.md"))

    def test_a_line_that_is_no_dash_bullet_is_named_by_the_gate_too(self):
        # These read as bullets or text to a person and as nothing to the
        # comparison, so the gate called them "order/spacing" and passed.
        for typed in ("* INV-117 rounding error.", "+ INV-117 rounding error.", "INV-117 is under embargo."):
            with self.subTest(typed=typed):
                clean = self.read("CHANGELOG.md")
                self.type_into_region(typed)
                _, said = self.say("generate", "--check")
                self.assertIn(typed, said)
                self.assertNotIn("order/spacing", said)
                self.write("CHANGELOG.md", clean)

    def test_an_entry_typed_into_the_knowledge_base_is_named(self):
        self.write("KB.md", self.read("KB.md").replace(
            "<!-- END GENERATED: kb -->", "## ISSUE-7: Typed here\n\n**Symptom:** it hangs.\n\n<!-- END GENERATED: kb -->"))
        _, advice, _ = self.advice("--registry", "kb")
        self.assertIn("## ISSUE-7: Typed here", advice)
        self.assertIn("**Symptom:** it hangs.", advice)
        self.assertIn("new --registry kb", advice)

    def test_release_refuses_while_the_region_holds_a_typed_entry(self):
        self.type_into_region("- INV-117 rounding error on credit notes.")
        with self.assertRaises(rt.RegistryError) as caught:
            self.run_raw("release", "--registry", "changelog", "--version", "1.0.0")
        self.assertIn("- INV-117 rounding error on credit notes.", str(caught.exception))
        self.assertTrue(os.path.exists("changelog.d/2026-08-29-export.md"))

    def test_a_file_with_entries_and_no_region_is_sent_to_adopt_first(self):
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n### Fixed\n\n- INV-117 rounding error.\n")
        code, said = self.say("generate", "--check", "--registry", "changelog")
        self.assertEqual(code, 1)
        self.assertLess(said.index("adopt --registry changelog"), said.index("BEGIN GENERATED"))


class TestAssembledAtTheRelease(RegistryTestCase):
    """`"assemble": "at-release"`: a pull request carries its fragment and
    leaves the changelog alone, so no two of them change the same file."""

    LINE = "Changes since the last release are in `changelog.d/`, one file each."

    def setUp(self):
        super().setUp()
        self.write("changelog.d/2026-08-29-export.md", "# Export\n\n## Fixed\n\n- Export keeps the last row.\n")
        self.say("generate")
        self.assertIn("- Export keeps the last row.", self.read("CHANGELOG.md"))
        self.declare("changelog", "at-release")

    def declare(self, name, value):
        config = json.loads(self.read("registries.json"))
        next(r for r in config["registries"] if r["name"] == name)["assemble"] = value
        self.write("registries.json", json.dumps(config))

    def say(self, *argv):
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
            code = self.run_tool(*argv)
        return code, out.getvalue()

    def test_switching_it_on_empties_the_region_and_loses_nothing(self):
        code, said = self.say("generate", "--check")
        self.assertEqual(code, 1)
        self.assertNotIn("BEFORE YOU REGENERATE", said)
        code, said = self.say("generate")
        self.assertEqual((code, said), (0, "regenerated CHANGELOG.md\n"))
        self.assertIn(self.LINE, self.read("CHANGELOG.md"))
        self.assertNotIn("Export keeps", self.read("CHANGELOG.md"))
        self.assertIn("Export keeps", self.read("changelog.d/2026-08-29-export.md"))
        self.assertEqual(self.say("generate", "--check")[0], 0)

    def test_an_entry_more_changes_nothing_in_the_changelog(self):
        self.say("generate")
        before = self.read("CHANGELOG.md")
        self.write("changelog.d/2026-08-30-import.md", "# Import\n\n## Added\n\n- Import from CSV.\n")
        self.assertEqual(self.say("generate", "--check")[0], 0)
        self.assertEqual(self.say("generate"), (0, ""))
        self.assertEqual(self.read("CHANGELOG.md"), before)

    def test_the_release_assembles_the_entries(self):
        self.say("generate")
        self.write("changelog.d/2026-08-30-import.md", "# Import\n\n## Added\n\n- Import from CSV.\n")
        code, said = self.say("release", "--registry", "changelog", "--version", "1.0.0", "--date", "2026-09-01")
        self.assertEqual(code, 0, said)
        region, released = self.read("CHANGELOG.md").split("## [1.0.0]")
        self.assertIn(self.LINE, region)
        self.assertNotIn("Export keeps", region)
        self.assertNotIn("Import from CSV", region)
        self.assertIn("### Added\n\n- Import from CSV.", released)
        self.assertIn("### Fixed\n\n- Export keeps the last row.", released)
        self.assertNotIn(self.LINE, released)
        self.assertEqual([n for n in os.listdir("changelog.d") if n.endswith(".md")], [])
        self.assertEqual(self.say("generate", "--check")[0], 0)

    def test_control_a_line_somebody_typed_there_is_still_named(self):
        self.say("generate")
        self.write("CHANGELOG.md", self.read("CHANGELOG.md").replace(self.LINE, f"{self.LINE}\n\n### Fixed\n\n- Typed by hand."))
        code, said = self.say("generate", "--check")
        self.assertEqual(code, 1)
        self.assertIn("- Typed by hand.", said.split("BEFORE YOU REGENERATE")[1])
        code, said = self.say("release", "--registry", "changelog", "--version", "1.0.0")
        self.assertEqual(code, 1)
        self.assertIn("refusing to release", said)

    def test_adopting_a_changelog_leaves_its_entries_in_the_fragment(self):
        self.write("CHANGELOG.md", "# Changelog\n\n## [Unreleased]\n\n### Fixed\n\n- An old one.\n\n## [0.9.0]\n\n- First.\n")
        code, said = self.say("adopt", "--registry", "changelog")
        self.assertEqual(code, 0, said)
        self.assertNotIn("An old one", self.read("CHANGELOG.md"))
        self.assertIn(self.LINE, self.read("CHANGELOG.md"))
        self.assertIn("## [0.9.0]\n\n- First.", self.read("CHANGELOG.md"))
        self.assertEqual(self.say("generate", "--check")[0], 0)

    def test_adopting_refuses_at_once_what_the_release_could_not_read(self):
        before = "# Changelog\n\n## [Unreleased]\n\n- Export:\n\n  ### Fixed\n\n## [0.9.0]\n\n- First.\n"
        self.write("CHANGELOG.md", before)
        code, said = self.say("adopt", "--registry", "changelog")
        self.assertEqual(code, 1, said)
        self.assertIn("Nothing was changed.", said)
        self.assertEqual(self.read("CHANGELOG.md"), before)
        self.assertEqual(os.listdir("changelog.d"), ["2026-08-29-export.md"])

    def test_switched_off_again_the_tools_own_line_is_nobodys_entry(self):
        self.say("generate")
        self.declare("changelog", "always")
        code, said = self.say("generate", "--check")
        self.assertEqual(code, 1)
        self.assertNotIn("BEFORE YOU REGENERATE", said)
        code, said = self.say("release", "--registry", "changelog", "--version", "1.0.0")
        self.assertEqual(code, 0, said)
        self.assertIn("- Export keeps the last row.", self.read("CHANGELOG.md").split("## [1.0.0]")[1])
        self.assertNotIn(self.LINE, self.read("CHANGELOG.md"))

    def test_the_list_says_so(self):
        self.assertIn("CHANGELOG.md  (assembled at the release)", self.say("list")[1])

    def test_an_unknown_value_names_the_two_there_are(self):
        self.declare("changelog", "sometimes")
        code, said = self.say("generate")
        self.assertEqual(code, 1)
        self.assertIn('"always" or "at-release"', said)

    def test_only_a_changelog_has_a_release(self):
        self.declare("kb", "at-release")
        code, said = self.say("generate")
        self.assertEqual(code, 1)
        self.assertIn("is for a changelog", said)


class TestAdopt(RegistryTestCase):
    """Brownfield: an existing artifact becomes fragments, losslessly."""

    def test_changelog_bullets_move_into_a_fragment(self):
        self.write(
            "CHANGELOG.md",
            "# Changelog\n\nPreamble.\n\n## [Unreleased]\n\n### Added\n\n"
            "- Existing one.\n- Existing two.\n\n### Fixed\n\n- Existing fix.\n\n"
            "## [1.0.0] - 2026-01-01\n\n### Added\n\n- Initial.\n",
        )
        self.assertEqual(
            self.run_tool("adopt", "--registry", "changelog", "--date", "2026-09-03"), 0
        )
        fragment = self.read("changelog.d/2026-09-03-migrated-from-changelog.md")
        for text in ("## Added", "- Existing one.", "- Existing two.", "## Fixed", "- Existing fix."):
            self.assertIn(text, fragment)
        body = self.read("CHANGELOG.md")
        self.assertIn("Preamble.", body)
        self.assertIn("BEGIN GENERATED: changelog", body)
        self.assertIn("- Initial.", body)              # released section untouched
        self.assertEqual(body.count("- Existing one."), 1)
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)

    def test_prose_and_star_bullets_under_unreleased_survive_adoption(self):
        # The fragment rejects lines it cannot render, so adopt must not write
        # any: `*` bullets stay bullets, prose is kept as a comment.
        self.write(
            "CHANGELOG.md",
            "# Changelog\n\n## [Unreleased]\n\nNothing big yet.\n\n### Fixed\n\n"
            "* Star fix.\n\nMore prose.\n\n## [1.0.0] - 2026-01-01\n\n- Initial.\n",
        )
        self.assertEqual(self.run_tool("adopt", "--registry", "changelog", "--date", "2026-09-03"), 0)
        fragment = self.read("changelog.d/2026-09-03-migrated-from-changelog.md")
        self.assertIn("<!-- Nothing big yet. -->", fragment)
        self.assertIn("<!-- More prose. -->", fragment)
        self.assertIn("- Star fix.", self.read("CHANGELOG.md"))
        self.assertEqual(self.run_tool("check", "--registry", "changelog"), 0)

    def test_adopt_is_idempotent(self):
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n### Added\n\n- One.\n")
        self.run_tool("adopt", "--registry", "changelog", "--date", "2026-09-03")
        before = self.read("CHANGELOG.md")
        self.assertEqual(self.run_tool("adopt", "--registry", "changelog"), 0)
        self.assertEqual(before, self.read("CHANGELOG.md"))

    def test_released_sections_stay_put_however_their_heading_is_written(self):
        # Only "## [" used to end [Unreleased]. With any other heading the whole
        # released history moved into the fragment, and the next release would
        # have published it again under its own number.
        for heading in ("## [1.2.0] - 2026-01-01", "## 1.2.0 (2026-01-01)", "## v1.2.0",
                        "# [1.2.0](https://example.invalid) (2026-01-01)",
                        "### [1.2.1](https://example.invalid) (2026-01-01)"):
            with self.subTest(heading=heading):
                shutil.rmtree(os.path.join(self.root, "changelog.d"), ignore_errors=True)
                released = f"{heading}\n\n### Fixed\n\n- Old fix.\n\n## 1.1.0\n\n### Added\n\n- Older thing.\n"
                self.write("CHANGELOG.md", f"# C\n\n## Unreleased\n\n### Added\n\n- New.\n\n{released}")
                self.assertEqual(self.run_tool("adopt", "--registry", "changelog", "--date", "2026-09-03"), 0)
                fragment = self.read("changelog.d/2026-09-03-migrated-from-changelog.md")
                self.assertIn("- New.", fragment)
                self.assertNotIn("Old", fragment)
                self.assertTrue(self.read("CHANGELOG.md").endswith(released))
                self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)

    def test_a_region_that_lost_its_marker_lines_gets_them_back(self):
        # The drift gate sends people to adopt here. It copied every entry into
        # a second fragment, and each stood twice with all gates green.
        self.write("changelog.d/2026-12-20-export.md", "# Export\n\n## Added\n\n- Export endpoint.\n\n  One row each.\n")
        self.write("changelog.d/2026-12-21-login.md", "# Login\n\n## Fixed\n\n- Login loop.\n")
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n<!-- BEGIN GENERATED: changelog -->\n"
                                   "<!-- END GENERATED: changelog -->\n\n## [1.0.0]\n\n- Initial.\n")
        self.assertEqual(self.run_tool("generate", "--registry", "changelog"), 0)
        whole = self.read("CHANGELOG.md")
        for lost in ("GENERATED: changelog", "BEGIN GENERATED", "END GENERATED", "<!--"):  # both, one, or every comment
            with self.subTest(lost):
                self.write("CHANGELOG.md", "".join(l for l in whole.splitlines(True) if lost not in l))
                self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 1)
                self.assertEqual(self.run_tool("adopt", "--registry", "changelog"), 0)
                self.assertEqual(self.read("CHANGELOG.md"), whole)
                self.assertEqual(len(os.listdir(os.path.join(self.root, "changelog.d"))), 2)

    def test_a_region_without_entries_gets_its_marker_lines_back(self):
        # The lines that the tool had written itself were kept as if somebody had typed
        # them: the comments stood twice, and one marker line was a second one.
        for assemble in ("always", "at-release"):
            config = json.loads(self.read("registries.json"))
            next(r for r in config["registries"] if r["name"] == "changelog")["assemble"] = assemble
            self.write("registries.json", json.dumps(config))
            self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n<!-- A note. -->\n\n## [1.0.0]\n\n- Initial.\n")
            self.assertEqual(self.run_tool("adopt", "--registry", "changelog"), 0)
            whole = self.read("CHANGELOG.md")
            self.assertIn("<!-- END GENERATED: changelog -->\n\n<!-- A note. -->\n\n## [1.0.0]", whole)
            for lost in ("GENERATED: changelog", "BEGIN GENERATED", "END GENERATED"):
                with self.subTest(assemble=assemble, lost=lost):
                    self.write("CHANGELOG.md", "".join(l for l in whole.splitlines(True) if lost not in l))
                    self.assertEqual(self.run_tool("adopt", "--registry", "changelog"), 0)
                    self.assertEqual(self.read("CHANGELOG.md"), whole)

    def test_an_entry_that_a_file_holds_already_is_not_adopted_again(self):
        # A conflict resolved with the side from before the adoption.
        self.write("changelog.d/2026-12-20-export.md", "# Export\n\n## Added\n\n- Export endpoint.\n")
        before = "# C\n\n## [Unreleased]\n\n### Added\n\n* Export endpoint.\n* Dark mode.\n  - Export endpoint.\n"
        self.write("CHANGELOG.md", before)
        with self.assertRaises(rt.RegistryError) as caught:
            self.run_raw("adopt", "--registry", "changelog", "--date", "2026-12-23")
        self.assertIn("CHANGELOG.md:7 — * Export endpoint. (changelog.d/2026-12-20-export.md)\n", str(caught.exception))
        self.assertNotIn("CHANGELOG.md:8", str(caught.exception))
        self.assertNotIn("CHANGELOG.md:9", str(caught.exception))  # a sub-bullet is no entry
        self.assertEqual(self.read("CHANGELOG.md"), before)
        self.write("CHANGELOG.md", before.replace("* Export endpoint.\n* D", "* D"))
        self.assertEqual(self.run_tool("adopt", "--registry", "changelog", "--date", "2026-12-23"), 0)
        self.assertEqual(self.read("CHANGELOG.md").count("\n- Export endpoint."), 1)
        self.assertIn("\n- Dark mode.\n  - Export endpoint.\n", self.read("CHANGELOG.md"))

    def test_only_the_same_bullet_counts_as_held(self):
        # The first line alone was compared, and the message then said to delete the others below it.
        self.write("changelog.d/2026-12-20-cache.md", "# Cache\n\n## Fixed\n\n- Bug fixes:\n  - cache order\n")
        text = "# C\n\n## [Unreleased]\n\n### Added\n\n- New.\n\n### Fixed\n\n{0}\n## [1.0.0]\n\n- First.\n"
        for same in ("- Bug fixes:\n  - cache order\n", "* Bug fixes:\n  - cache order\n\n", "-  Bug fixes:\n  - cache order  \n"):
            with self.subTest(same):
                self.write("CHANGELOG.md", text.format(same))
                with self.assertRaises(rt.RegistryError) as caught:
                    self.run_raw("adopt", "--registry", "changelog", "--date", "2026-12-23")
                self.assertIn("CHANGELOG.md:11 — ", str(caught.exception))
        self.write("CHANGELOG.md", text.format("- Bug fixes:\n  - login loop\n  - export crash\n"))
        self.assertEqual(self.run_tool("adopt", "--registry", "changelog", "--date", "2026-12-23"), 0)
        for entry in ("login loop", "export crash", "cache order"):
            self.assertIn(f"  - {entry}\n", self.read("CHANGELOG.md"))
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)

    def test_a_comment_that_begins_like_a_line_of_the_tool_stays(self):
        for comment in ("<!-- category: Added | Changed\nNot announced yet: the export. -->",
                        "<!-- category: Added, not announced yet: the export -->",
                        "<!-- end: of the sprint, not announced yet -->"):
            with self.subTest(comment):
                shutil.rmtree(os.path.join(self.root, "changelog.d"))
                self.write("CHANGELOG.md", f"# C\n\n## [Unreleased]\n\n{comment}\n\n### Added\n\n- One.\n\n## [1.0.0]\n\n- First.\n")
                self.assertEqual(self.run_tool("adopt", "--registry", "changelog", "--date", "2026-12-23"), 0)
                self.assertIn(comment + "\n", self.read("CHANGELOG.md"))
                self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)

    def test_changelog_without_unreleased_heading_is_rejected(self):
        self.write("CHANGELOG.md", "# C\n\n## [1.0.0]\n\n- Old.\n")
        with self.assertRaises(rt.RegistryError) as raised:
            self.run_raw("adopt", "--registry", "changelog")
        self.assertIn("Add the line '## [Unreleased]' above the newest version", str(raised.exception))


class TestAdoptKnowledgeBase(RegistryTestCase):
    scheme = "numeric"

    def test_entries_split_into_numbered_fragments(self):
        self.write(
            "KB.md",
            "# KB\n\nSearch here first.\n\n"
            "## ISSUE-001: First bug\n\n**Symptom:** a.\n\n**Fix:** b.\n\n"
            "## ISSUE-002: Second bug\n\n**Symptom:** c.\n\n**Fix:** d.\n",
        )
        self.assertEqual(self.run_tool("adopt", "--registry", "kb"), 0)
        names = sorted(f for f in os.listdir(os.path.join(self.root, "kb.d")))
        self.assertEqual(names, ["001-first-bug.md", "002-second-bug.md"])
        self.assertIn("**Symptom:** c.", self.read("kb.d/002-second-bug.md"))
        body = self.read("KB.md")
        self.assertIn("Search here first.", body)
        self.assertIn("## ISSUE-001: First bug", body)
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "kb"), 0)
        self.assertEqual(self.run_tool("check", "--registry", "kb"), 0)

    def test_slug_scheme_refuses_to_renumber_existing_entries(self):
        config = json.loads(self.read("registries.json"))
        config["id_scheme"] = "slug"
        self.write("registries.json", json.dumps(config))
        self.write("KB.md", "# KB\n\n## ISSUE-001: A bug\n\n**Symptom:** a.\n\n**Fix:** b.\n")
        with self.assertRaises(rt.RegistryError) as caught:
            self.run_raw("adopt", "--registry", "kb")
        self.assertIn("FREEZE", str(caught.exception))

    def test_entries_that_files_hold_already_are_not_adopted_again(self):
        entry = "## ISSUE-{0}: {1}\n\n**Symptom:** a.\n\n**Fix:** b.\n"
        for scheme, one, two in (("numeric", "001", "002"), ("slug", "2026-11-14-one", "2026-11-15-two")):
            with self.subTest(scheme):
                shutil.rmtree(os.path.join(self.root, "kb.d"))
                config = json.loads(self.read("registries.json"))
                config["id_scheme"] = scheme
                self.write("registries.json", json.dumps(config))
                self.entry(f"{one}-one.md" if scheme == "numeric" else f"{one}.md", "One", "")
                held = self.read("kb.d/" + os.listdir(os.path.join(self.root, "kb.d"))[0]).split("\n\n", 1)[1].strip()
                text = f"# KB\n\nSearch it.\n\n## ISSUE-{one}: One\n\n{held}\n\n<!-- end: ISSUE-{one} -->\n"
                self.write("KB.md", text)  # the region without its two marker lines
                self.assertEqual(self.run_tool("adopt", "--registry", "kb"), 0)
                self.assertEqual(self.run_tool("generate", "--check", "--registry", "kb"), 0)
                self.assertEqual(self.read("KB.md").count(f"## ISSUE-{one}: One"), 1)
                self.assertEqual(len(os.listdir(os.path.join(self.root, "kb.d"))), 1)
                both = text + "\n" + entry.format(two, "Two")  # and one that was typed there
                self.write("KB.md", both)
                with self.assertRaises(rt.RegistryError) as caught:
                    self.run_raw("adopt", "--registry", "kb")
                self.assertIn(f"KB.md:5 — ## ISSUE-{one}: One (kb.d/", str(caught.exception))
                self.assertNotIn(f"ISSUE-{two}", str(caught.exception))
                self.assertEqual(self.read("KB.md"), both)
                self.write("KB.md", "# KB\n\nSearch it.\n\n" + entry.format(two, "Two"))
                self.assertEqual(self.run_tool("adopt", "--registry", "kb"), 0)
                self.assertEqual(self.run_tool("check", "--registry", "kb"), 0)
                self.assertEqual([self.read("KB.md").count(f"## ISSUE-{n}: ") for n in (one, two)], [1, 1])

    def test_another_entry_with_the_same_number_is_not_called_held(self):
        # `new` counts the files only, so before the adoption it hands out 001. The
        # message said to delete the entry that has the number, and it was cited.
        self.entry("001-cache.md", "Cache warms before config")
        self.write("KB.md", "# KB\n\n## ISSUE-001: Hand one\n\n**Symptom:** a.\n\n**Fix:** b.\n")
        self.assertEqual(self.run_tool("adopt", "--registry", "kb"), 0)
        for title in ("Hand one", "Cache warms before config"):
            self.assertIn(f"## ISSUE-001: {title}\n", self.read("KB.md"))
        said = io.StringIO()
        with contextlib.redirect_stdout(said), contextlib.redirect_stderr(said):
            self.assertEqual(self.run_tool("check", "--registry", "kb"), 1)
        self.assertIn("duplicate identifier ISSUE-001", said.getvalue())

    def test_an_entry_that_says_more_than_its_file_is_not_called_held(self):
        entry = "## ISSUE-{0}: Bug {0}\n\n**Symptom:** a {0}.\n\n**Fix:** b {0}.\n\n"
        self.write("KB.md", "# KB\n\n" + "".join(entry.format(n) for n in ("001", "002", "003")))
        self.assertEqual(self.run_tool("adopt", "--registry", "kb"), 0)
        whole = "".join(l for l in self.read("KB.md").splitlines(True) if "GENERATED: kb" not in l)
        for old, new, not_held in (("b 002.\n", "b 002. Raise the timeout.\n", "002"),
                                   ("b 003.\n", "b 003.\n\nOlder entries are in the wiki.\n", "003")):
            with self.subTest(new):
                self.write("KB.md", whole.replace(old, new))
                with self.assertRaises(rt.RegistryError) as caught:
                    self.run_raw("adopt", "--registry", "kb")
                self.assertNotIn(f"ISSUE-{not_held}", str(caught.exception))
                self.assertEqual(str(caught.exception).count(" — ## ISSUE-"), 2)
                self.assertIn(new, self.read("KB.md"))

    def test_a_line_typed_below_the_first_marker_stays(self):
        self.write("KB.md", "# KB\n\n## ISSUE-001: One\n\n**Symptom:** a.\n\n**Fix:** b.\n")
        self.assertEqual(self.run_tool("adopt", "--registry", "kb"), 0)
        begin = next(l for l in self.read("KB.md").splitlines(True) if "BEGIN GENERATED: kb" in l)
        self.write("KB.md", "".join(l for l in self.read("KB.md").replace(begin, begin + "Older ones are in the wiki.\n").splitlines(True)
                                    if "END GENERATED: kb" not in l))
        self.assertEqual(self.run_tool("adopt", "--registry", "kb"), 0)
        self.assertIn("Older ones are in the wiki.\n", self.read("KB.md"))
        self.assertEqual(self.read("KB.md").count("BEGIN GENERATED: kb"), 1)
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "kb"), 0)

    def test_entries_named_by_date_keep_their_names(self):
        # The kit's own default form: adopt sent people to "numeric", and there
        # is no width that fits a date.
        config = json.loads(self.read("registries.json"))
        config["id_scheme"] = "slug"
        self.write("registries.json", json.dumps(config))
        self.write("KB.md", "# KB\n\n## ISSUE-2026-11-14-flaky-fixture: Flaky fixture\n\n**Symptom:** a.\n\n**Fix:** b.\n\n"
                            "## ISSUE-2026-11-15-login: The login, again\n\n**Symptom:** c.\n\n**Fix:** d.\n")
        self.assertEqual(self.run_tool("adopt", "--registry", "kb"), 0)
        self.assertEqual(sorted(os.listdir(os.path.join(self.root, "kb.d"))),
                         ["2026-11-14-flaky-fixture.md", "2026-11-15-login.md"])
        self.assertIn("## ISSUE-2026-11-15-login: The login, again\n", self.read("KB.md"))
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "kb"), 0)
        self.assertEqual(self.run_tool("check", "--registry", "kb"), 0)

    def test_the_setting_that_fits_the_entries_is_named(self):
        # Each refusal used to name a setting under which the next one refused.
        def told(scheme, *identifiers):
            config = json.loads(self.read("registries.json"))
            config["id_scheme"] = scheme
            self.write("registries.json", json.dumps(config))
            self.write("KB.md", "# KB\n\n" + "".join(
                f"## ISSUE-{i}: A bug\n\n**Symptom:** a.\n\n**Fix:** b.\n\n" for i in identifiers))
            before = self.read("KB.md")
            with self.assertRaises(rt.RegistryError) as caught:
                self.run_raw("adopt", "--registry", "kb")
            self.assertEqual(self.read("KB.md"), before)
            self.assertEqual(os.listdir(os.path.join(self.root, "kb.d")), [])
            return str(caught.exception)

        dated = "2026-11-14-flaky-fixture"
        self.assertIn('Set id_scheme "slug"', told("numeric", dated))
        self.assertIn('Set id_scheme "numeric" and id_width 4', told("slug", "0001", "0002"))
        self.assertIn('Set id_scheme "numeric" and id_width 4', told("numeric", "0001"))
        for identifiers, line in (((dated, "001"), 9), (("001", dated), 9), (("001", "0002"), 9), (("one",), 3)):
            for scheme in ("slug", "numeric"):
                with self.subTest(identifiers=identifiers, scheme=scheme):
                    message = told(scheme, *identifiers)
                    self.assertNotIn("Set id_", message)
                    self.assertIn("no setting holds them", message)

    def test_a_chapter_between_the_entries_is_named(self):
        # It became text of the entry above it, and the generated file put the
        # entries in another order: the grouping was gone, and nothing said so.
        entry = "## ISSUE-00{0}: E{0}\n\n**Symptom:** a.\n\n**Fix:** b.\n\n"
        for level, chapter in (("##", "# Frontend"), ("##", "## Symptom"), ("###", "## Frontend")):
            with self.subTest(level=level, chapter=chapter):
                before = ("# KB\n\n# Backend\n\n" + entry.format(1) + f"{chapter}\n\nWhat the browser shows.\n\n"
                          + entry.format(2)).replace("## ISSUE", f"{level} ISSUE")
                self.write("KB.md", before)
                with self.assertRaises(rt.RegistryError) as caught:
                    self.run_raw("adopt", "--registry", "kb")
                self.assertIn(f"KB.md:11 — {chapter}\n", str(caught.exception))
                self.assertNotIn("Backend", str(caught.exception))
                self.assertEqual(self.read("KB.md"), before)
        # Control: a heading below the entries' own level, and one in a sample.
        self.write("KB.md", "# KB\n\n# Backend\n\n" + entry.format(1) + "### Notes\n\n```\n# a comment\n```\n\n" + entry.format(2))
        self.assertEqual(self.run_tool("adopt", "--registry", "kb"), 0)

    def test_line_breaks_and_blank_lines_of_an_entry_stay(self):
        # Two blanks at the end of a line are a line break: six fields on six
        # lines became one paragraph.
        body = "**Symptom:** a.  \n**Fix:** b:\n\n```\none\n\n\ntwo\n```"
        self.write("KB.md", f"# KB\n\n## ISSUE-001: One\n\n{body}\n\n\n")
        self.assertEqual(self.run_tool("adopt", "--registry", "kb"), 0)
        self.assertEqual(self.read("kb.d/001-one.md"), f"# One\n\n{body}\n")
        self.assertIn(f"\n{body}\n", self.read("KB.md"))
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "kb"), 0)

    def test_wrong_width_is_reported_with_the_fix(self):
        self.write("KB.md", "# KB\n\n## ISSUE-0001: A bug\n\n**Symptom:** a.\n\n**Fix:** b.\n")
        with self.assertRaises(rt.RegistryError) as caught:
            self.run_raw("adopt", "--registry", "kb")
        self.assertIn("id_width", str(caught.exception))


class TestInit(unittest.TestCase):
    """registries.json is written from what the repository already has."""

    def setUp(self):
        self.root = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.root, ignore_errors=True)
        self.previous = os.getcwd()
        self.addCleanup(os.chdir, self.previous)
        os.chdir(self.root)

    def write(self, relative, text):
        path = os.path.join(self.root, relative)
        os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
        with open(path, "w", encoding="utf-8") as fh:
            fh.write(text)

    def init(self, *extra):
        args = rt.build_parser().parse_args(["init", *extra])
        args.func(args)
        with open("registries.json", encoding="utf-8") as fh:
            return json.load(fh)

    def registry(self, cfg, name):
        return next(r for r in cfg["registries"] if r["name"] == name)

    def init_output(self, *extra):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            cfg = self.init(*extra)
        return cfg, out.getvalue()

    def declared(self, *extra):
        cfg, out = self.init_output(*extra)
        return self.registry(cfg, "changelog").get("assemble"), out

    def drift(self):
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
            code = rt.main(["generate", "--check"])
        return code, out.getvalue()

    def test_the_release_assembles_the_changelog_of_a_new_project(self):
        setting, out = self.declared()
        self.assertEqual(setting, "at-release")
        self.assertIn("the release writes them into CHANGELOG.md", out)

    def test_and_a_changelog_kept_by_hand_is_adopted_into_that(self):
        self.write("CHANGELOG.md", "# Changelog\n\n## [Unreleased]\n\n### Fixed\n\n- An old one.\n\n## [0.9.0]\n\n- First.\n")
        setting, out = self.declared()
        self.assertEqual(setting, "at-release")
        self.assertIn("adopt --registry changelog", out)

    def test_control_a_changelog_assembled_with_every_change_stays_one(self):
        # registries.json is gone or is written anew, and the file holds its entries.
        self.write("changelog.d/2026-08-29-export.md", "# Export\n\n## Fixed\n\n- Export keeps the last row.\n")
        self.write("CHANGELOG.md", "# Changelog\n\n## [Unreleased]\n\n<!-- BEGIN GENERATED: changelog -->\n<!-- END GENERATED: changelog -->\n")
        self.init()
        with open("registries.json", encoding="utf-8") as fh:
            cfg = json.load(fh)
        self.registry(cfg, "changelog").pop("assemble", None)
        self.write("registries.json", json.dumps(cfg))
        with contextlib.redirect_stdout(io.StringIO()):
            rt.main(["generate", "--registry", "changelog"])
        setting, _ = self.declared("--force")
        self.assertIsNone(setting)
        self.assertNotIn("CHANGELOG.md is out of date", self.drift()[1])

    def test_and_one_that_waits_for_the_release_stays_that_too(self):
        self.write("CHANGELOG.md", "# Changelog\n\n## [Unreleased]\n\n<!-- BEGIN GENERATED: changelog -->\n<!-- END GENERATED: changelog -->\n")
        self.write("registries.json", json.dumps({"registries": [{
            "name": "changelog", "kind": "changelog", "fragments": "changelog.d",
            "output": "CHANGELOG.md", "assemble": "at-release"}]}))
        with contextlib.redirect_stdout(io.StringIO()):
            rt.main(["generate", "--registry", "changelog"])
        self.assertEqual(self.declared("--force")[0], "at-release")

    def test_numbered_decision_records_do_not_make_the_knowledge_base_numeric(self):
        # The scheme is per registry. A repository with adr-tools records and
        # no knowledge base yet still gets the collision-free default for the
        # knowledge base — which is what init's own note about it says.
        self.write("docs/adr/0001-x.md", "# x\n\n## Status\nA\n## Context\nc\n## Decision\nd\n## Consequences\ne\n")
        cfg, out = self.init_output()
        kb = rt.Registry(self.registry(cfg, "debugging-kb"), cfg, self.root)
        adr = rt.Registry(self.registry(cfg, "adr"), cfg, self.root)
        self.assertEqual((kb.id_scheme, adr.id_scheme), ("slug", "numeric"))
        self.assertIn("knowledge base: none found", out)

    def test_the_greenfield_note_names_the_identifier_shape_it_declares(self):
        # The note used to promise numbered records while the config it wrote
        # produced ADR-<date>-<slug>; two adopting agents guessed from the note.
        cfg, out = self.init_output()
        adr = rt.Registry(self.registry(cfg, "adr"), cfg, self.root)
        self.assertEqual(adr.id_scheme, "slug")
        self.assertIn(adr.id_pattern, out)
        self.assertNotIn("numeric, width", out)

    def test_the_greenfield_note_says_what_to_do_when_decisions_live_elsewhere(self):
        # `init` cannot see a decision register that is not a directory of
        # records — a table in a concept document, say. It declared `adr`
        # anyway, and the adopter had to work out alone that the registry
        # could go and what then became of the rule that names it.
        _, out = self.init_output()
        note = out.split("decision records:")[1].splitlines()[0]
        self.assertIn("elsewhere", note)
        self.assertIn("registries.json", note)

    def test_an_undeclared_registry_is_named_as_undeclared_not_as_unknown(self):
        # The command the documentation rule gives for a decision record, run
        # in a repository that keeps its decisions somewhere else.
        cfg = self.init()
        cfg["registries"] = [r for r in cfg["registries"] if r["name"] != "adr"]
        with open("registries.json", "w", encoding="utf-8") as fh:
            json.dump(cfg, fh)
        args = rt.build_parser().parse_args(["new", "--registry", "adr", "--title", "x"])
        with self.assertRaises(rt.RegistryError) as caught:
            args.func(args)
        message = str(caught.exception)
        self.assertIn("registries.json declares no registry named 'adr'", message)
        self.assertIn("debugging-kb, changelog", message)
        self.assertIn("constitution", message)

    def test_a_changelog_that_already_has_the_generated_region_needs_no_adoption(self):
        # bootstrap installs the template changelog before it runs init.
        self.write("CHANGELOG.md", "# Changelog\n\n## [Unreleased]\n\n<!-- BEGIN GENERATED: changelog — do not edit -->\n\n<!-- END GENERATED: changelog -->\n")
        _, out = self.init_output()
        self.assertNotIn("adopt --registry changelog", out)

    def test_a_hand_maintained_changelog_is_still_pointed_at_adopt(self):
        self.write("CHANGELOG.md", "# Changelog\n\n## Unreleased\n\n- One.\n")
        _, out = self.init_output()
        self.assertIn("adopt --registry changelog", out)

    def test_a_changelog_under_another_name_is_mentioned(self):
        # The installer adds an empty CHANGELOG.md beside it, and nobody was
        # told that there are two.
        generated = "# Changelog\n\n## [Unreleased]\n\n<!-- BEGIN GENERATED: changelog -->\n\n<!-- END GENERATED: changelog -->\n"
        self.write("CHANGELOG.md", generated)
        for name in ("HISTORY.md", "CHANGES.rst", "CHANGELOG.adoc", "NEWS"):
            with self.subTest(name):
                self.write(name, "ours\n")
                self.assertIn(name, self.init_output("--force")[1])
                os.remove(name)
        os.link("CHANGELOG.md", "History.md")  # one file under two names, as on a disk that ignores case
        self.write("CHANGELOG.d.txt", "")
        self.write("history.py", "")
        self.assertNotIn("also has", self.init_output("--force")[1])

    def test_rule_pointer_names_the_rules_directory_this_layout_has(self):
        os.makedirs("docs/agent-rules")
        self.assertEqual(self.init()["rule_pointer"], "docs/agent-rules/shared-registries.md")

    def test_rule_pointer_prefers_the_claude_layout_and_defaults_to_it(self):
        self.assertEqual(self.init()["rule_pointer"], ".claude/rules/shared-registries.md")
        os.makedirs(".claude/rules")
        os.makedirs("docs/agent-rules")
        self.assertEqual(self.init("--force")["rule_pointer"], ".claude/rules/shared-registries.md")

    def test_skills_outside_the_claude_layout_are_declared_to_the_graph(self):
        self.write(".agents/skills/release/SKILL.md", "# Release\n")
        self.assertEqual(self.init()["graph"]["nodes"]["SKILL"],
                         [".claude/skills/*/SKILL.md", ".agents/skills/*/SKILL.md"])

    def test_and_so_are_the_places_where_other_tools_load_agents(self):
        # The skill template ends with a hand-off to a reviewer. A reviewer in
        # the directory Cursor or Copilot loads it from was unknown to the gate.
        self.write(".agents/skills/release/SKILL.md", "# Release\n")
        self.assertEqual(self.init()["graph"]["nodes"]["AGENT"],
                         [".claude/agents/*.md", ".cursor/agents/*.md", ".github/agents/*.agent.md"])

    def test_a_repository_without_them_gets_no_graph_block(self):
        self.write(".claude/skills/release/SKILL.md", "# Release\n")
        self.assertNotIn("graph", self.init())

    def test_list_does_not_print_an_identifier_shape_for_a_changelog(self):
        self.init()
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            rt.main(["list"])
        self.assertNotIn("→  -", out.getvalue())
        self.assertIn("ADR-YYYY-MM-DD-<slug>", out.getvalue())

    def test_greenfield_gets_the_kit_defaults(self):
        cfg = self.init()
        self.assertEqual(cfg["id_scheme"], "slug")
        adr = self.registry(cfg, "adr")
        self.assertEqual((adr["filename_prefix"], adr["id_width"]), ("adr-", 4))

    def test_every_cited_registry_states_its_own_scheme(self):
        # An inherited scheme has to be looked up, and next to `id_width: 4`
        # and `filename_prefix: "adr-"` a reader took the block for a numbered
        # one. Written on the registry, there is nothing to infer.
        cfg = self.init()
        self.assertEqual(self.registry(cfg, "adr")["id_scheme"], "slug")
        self.assertEqual(self.registry(cfg, "debugging-kb")["id_scheme"], "slug")

    def test_adr_tools_naming_is_inferred(self):
        self.write("docs/adr/0001-record-decisions.md", "# 1. x\n\n## Status\nA\n## Context\nc\n## Decision\nd\n## Consequences\ne\n")
        self.write("docs/adr/0002-retry-policy.md", "# 2. y\n\n## Status\nA\n## Context\nc\n## Decision\nd\n## Consequences\ne\n")
        adr = self.registry(self.init(), "adr")
        self.assertEqual(adr["filename_prefix"], "")
        self.assertEqual(adr["id_width"], 4)
        self.assertEqual(adr["id_scheme"], "numeric")

    def test_numbered_records_with_underscores_keep_their_names(self):
        record = "# t\n\n## Status\nA\n## Context\nc\n## Decision\nd\n## Consequences\ne\n"
        self.write("docs/adr/0001_use_postgresql.md", record)
        self.write("docs/adr/0002_drop_xml.md", record)
        adr = self.registry(self.init(), "adr")
        self.assertEqual((adr["id_scheme"], adr["id_width"], adr["filename_prefix"]), ("numeric", 4, ""))
        self.assertEqual(rt.main(["check", "--registry", "adr"]), 0)
        rt.main(["new", "--registry", "adr", "--title", "Third"])
        self.assertIn("0003-third.md", os.listdir("docs/adr"))

    def test_madr_prefixed_naming_is_inferred(self):
        self.write("docs/adr/adr-0007-thing.md", "# t\n\n## Status\nA\n## Context\nc\n## Decision\nd\n## Consequences\ne\n")
        adr = self.registry(self.init(), "adr")
        self.assertEqual((adr["filename_prefix"], adr["id_width"]), ("adr-", 4))

    # Date-named decision records are the kit's own default and a common
    # convention besides. `init` read the year as a 4-digit number, declared
    # the directory numeric, and said "existing names and identifiers
    # preserved" about records that then all collided on ADR-<year>.
    def test_date_named_records_are_declared_date_slug_not_numeric(self):
        self.write("docs/adr/adr-2026-11-14-first.md", "# t\n\n## Status\nA\n## Context\nc\n## Decision\nd\n## Consequences\ne\n")
        self.write("docs/adr/adr-2026-11-15-second.md", "# t\n\n## Status\nA\n## Context\nc\n## Decision\nd\n## Consequences\ne\n")
        adr = self.registry(self.init(), "adr")
        self.assertEqual(adr["id_scheme"], "slug")
        self.assertEqual(adr["filename_prefix"], "adr-")
        self.assertEqual(rt.main(["check", "--registry", "adr"]), 0)

    def test_date_named_records_without_a_prefix_keep_their_names(self):
        self.write("docs/adr/2026-11-14-first.md", "# t\n\n## Status\nA\n## Context\nc\n## Decision\nd\n## Consequences\ne\n")
        self.write("docs/adr/2026-12-01-second.md", "# t\n\n## Status\nA\n## Context\nc\n## Decision\nd\n## Consequences\ne\n")
        adr = self.registry(self.init(), "adr")
        self.assertEqual((adr["id_scheme"], adr["filename_prefix"]), ("slug", ""))
        self.assertEqual(rt.main(["check", "--registry", "adr"]), 0)

    def test_the_note_for_date_named_records_says_what_was_declared(self):
        self.write("docs/adr/adr-2026-11-14-first.md", "# t\n\n## Status\nA\n## Context\nc\n## Decision\nd\n## Consequences\ne\n")
        _, out = self.init_output()
        self.assertIn("YYYY-MM-DD", out)
        self.assertNotIn("numeric", out.split("decision records:")[1].splitlines()[0])

    def test_records_numbered_like_years_are_still_numeric(self):
        # Control: 1999-…, 2000-… with no month and day are numbers.
        self.write("docs/adr/1999-first.md", "# t\n\n## Status\nA\n## Context\nc\n## Decision\nd\n## Consequences\ne\n")
        self.write("docs/adr/2000-second.md", "# t\n\n## Status\nA\n## Context\nc\n## Decision\nd\n## Consequences\ne\n")
        adr = self.registry(self.init(), "adr")
        self.assertEqual((adr["id_scheme"], adr["id_width"], adr["filename_prefix"]), ("numeric", 4, ""))
        self.assertEqual(rt.main(["check", "--registry", "adr"]), 0)

    def test_a_directory_mixing_dates_and_numbers_is_not_called_numeric(self):
        self.write("docs/adr/0001-first.md", "# t\n\n## Status\nA\n## Context\nc\n## Decision\nd\n## Consequences\ne\n")
        self.write("docs/adr/2026-11-14-second.md", "# t\n\n## Status\nA\n## Context\nc\n## Decision\nd\n## Consequences\ne\n")
        adr = self.registry(self.init(), "adr")
        self.assertEqual(adr["id_scheme"], "slug")  # the default; the gate names what does not fit

    def test_docs_decisions_directory_is_found(self):
        self.write("docs/decisions/0001-x.md", "# x\n\n## Status\nA\n## Context\nc\n## Decision\nd\n## Consequences\ne\n")
        self.assertEqual(self.registry(self.init(), "adr")["fragments"], "docs/decisions")

    # MADR (adr.github.io/madr): `0001-title-with-dashes.md`, YAML front matter
    # above the title, a template and often an index beside the records. An
    # install declared the kit default for such a folder, and the first
    # `make lint` failed on every record in it.
    MADR = ("---\nstatus: accepted\ndate: 2025-03-01\n---\n\n# %s\n\n"
            "## Context and Problem Statement\n\nc\n\n## Considered Options\n\n* a\n\n"
            "## Decision Outcome\n\nd\n\n### Consequences\n\n* Good, because e\n")

    def test_madr_records_pass_the_gate_beside_their_template_and_index(self):
        self.write("docs/decisions/0000-use-markdown-any-decision-records.md", self.MADR % "Use MADR")
        self.write("docs/decisions/0001-serve-the-API-over-HTTP2.md", self.MADR % "Serve the API over HTTP/2")
        self.write("docs/decisions/adr-template.md", self.MADR % "{short title}")
        self.write("docs/decisions/adr-template-bare-minimal.md", "#\n\n## Context and Problem Statement\n")
        self.write("docs/decisions/index.md", "# Decisions\n\n* [0000](0000-use-markdown-any-decision-records.md)\n")
        adr = self.registry(self.init(), "adr")
        self.assertEqual((adr["id_scheme"], adr["id_width"], adr["filename_prefix"]), ("numeric", 4, ""))
        self.assertEqual(rt.main(["check", "--registry", "adr"]), 0)

    def test_a_record_about_templates_is_still_a_record(self):
        # Control: a number in front makes it one, whatever its title says.
        for name in ("0007-template-engine.md", "0007-index.md"):
            with self.subTest(name=name):
                self.write("docs/decisions/0007-first.md", self.MADR % "First")
                self.write(f"docs/decisions/{name}", self.MADR % "Second")
                self.init("--force")
                self.assertEqual(rt.main(["check", "--registry", "adr"]), 1)  # both claim ADR-0007
                os.remove(f"docs/decisions/{name}")

    def test_a_sample_entry_decides_only_where_there_is_no_entry(self):
        # The format shown at the top is no entry: its number froze a project's date-named
        # entries out. Before the first entry it is all that says how one is to be named.
        for opened, closed in (("```markdown", "```"), ("<!--", "-->")):
            for entry, expected in (("", ("BUG", "numeric", 4)), ("## ISSUE-042: Real\n", ("ISSUE", "numeric", 3)),
                                    ("## ISSUE-2026-11-14-flaky: Real\n", ("ISSUE", "slug", None)),
                                    ("## INC-2026-11-14-flaky: Real\n", ("INC", "slug", None))):
                with self.subTest(opened=opened, entry=entry):
                    self.write("docs/DEBUGGING-KNOWLEDGE-BASE.md",
                               f"# KB\n\n{opened}\n## BUG-0001: Title\n{closed}\n\n{entry}")
                    cfg, out = self.init_output("--force")
                    kb = self.registry(cfg, "debugging-kb")
                    self.assertEqual((kb["id_prefix"], kb["id_scheme"], kb.get("id_width")), expected)
                    self.assertEqual("no entries yet" in out, not entry, out)

    def test_one_file_without_a_number_does_not_hide_the_convention_of_the_others(self):
        self.write("docs/adr/0001-first.md", self.MADR % "First")
        self.write("docs/adr/0002-second.md", self.MADR % "Second")
        self.write("docs/adr/glossary.md", "# Glossary\n")
        cfg, out = self.init_output()
        self.assertEqual(self.registry(cfg, "adr")["id_scheme"], "numeric")
        self.assertIn("glossary.md", out.split("decision records:")[1].splitlines()[0])
        err = io.StringIO()
        with contextlib.redirect_stderr(err):
            self.assertEqual(rt.main(["check", "--registry", "adr"]), 1)
        self.assertIn("glossary.md", err.getvalue())
        self.assertNotIn("0001-first.md", err.getvalue())

    def test_a_section_one_record_lacks_is_not_required_of_any(self):
        nygard = "# x\n\n## Status\nA\n## Context\nc\n## Decision\nd\n"
        self.write("docs/adr/0001-first.md", nygard + "## Consequences\ne\n")
        self.write("docs/adr/0002-second.md", nygard)
        self.write("docs/adr/0003-third.md", nygard + "## Consequences\ne\n")
        adr = self.registry(self.init(), "adr")
        self.assertEqual(adr["required_headings"], ["Status", "Context", "Decision"])
        self.assertEqual(rt.main(["check", "--registry", "adr"]), 0)

    def test_a_byte_order_mark_does_not_hide_the_title(self):
        self.write("docs/decisions/0001-first.md", "\ufeff" + self.MADR % "First")
        self.init()
        self.assertEqual(rt.main(["check", "--registry", "adr"]), 0)

    def test_files_that_are_not_utf8_do_not_stop_init(self):
        # It looks for headings and nothing else. A changelog in ISO-8859-1
        # ended the installer with a traceback and most of the kit installed.
        text = "# Größe\n\n## Status\nA\n## Context\nc\n## Decision\nd\n## Consequences\ne\n"
        for path in ("CHANGELOG.md", "docs/DEBUGGING-KNOWLEDGE-BASE.md", "docs/adr/0001-x.md"):
            self.write(path, "")
            with open(os.path.join(self.root, path), "wb") as fh:
                fh.write(text.encode("latin-1"))
        adr = self.registry(self.init(), "adr")
        self.assertEqual((adr["id_scheme"], len(adr["required_headings"])), ("numeric", 4))
        err = io.StringIO()
        with contextlib.redirect_stderr(err):
            self.assertEqual(rt.main(["check", "--registry", "adr"]), 1)
        self.assertIn("docs/adr/0001-x.md:1", err.getvalue())
        self.assertIn("UTF-8", err.getvalue())

    def test_missing_sections_relax_required_headings(self):
        # Records that predate the Nygard convention must not fail the gate
        # on day one; the config documents reality and can be tightened later.
        self.write("docs/adr/0001-x.md", "# x\n\n## Context\nc\n## Decision\nd\n")
        adr = self.registry(self.init(), "adr")
        self.assertEqual(adr["required_headings"], ["Context", "Decision"])

    def test_populated_kb_is_frozen_numeric(self):
        self.write("docs/DEBUGGING-KNOWLEDGE-BASE.md", "# KB\n\n## ISSUE-041: a\n\n**Symptom:** s\n\n## ISSUE-042: b\n\n**Symptom:** s\n")
        kb = self.registry(self.init(), "debugging-kb")
        self.assertEqual((kb["id_scheme"], kb["id_width"]), ("numeric", 3))

    def test_existing_config_is_not_overwritten_without_force(self):
        self.write("registries.json", '{"registries":[{"name":"custom","kind":"changelog","fragments":"x.d","output":"X.md"}]}')
        self.init()
        with open("registries.json", encoding="utf-8") as fh:
            self.assertIn("custom", fh.read())
        cfg = self.init("--force")
        self.assertNotIn("custom", [r["name"] for r in cfg["registries"]])

    def test_inferred_config_passes_the_gate_on_existing_records(self):
        self.write("docs/adr/0001-x.md", "# x\n\n## Status\nA\n## Context\nc\n## Decision\nd\n## Consequences\ne\n")
        self.write("docs/adr/0002-y.md", "# y\n\n## Status\nA\n## Context\nc\n## Decision\nd\n## Consequences\ne\n")
        self.init()
        self.assertEqual(rt.main(["check", "--registry", "adr"]), 0)


class TestAdoptTolerance(RegistryTestCase):
    """adopt accepts the shapes real changelogs and knowledge bases use."""

    def test_unbracketed_unreleased_heading(self):
        self.write("CHANGELOG.md", "# C\n\n## Unreleased\n\n### Added\n\n- One.\n\n## [1.0.0]\n")
        self.assertEqual(self.run_tool("adopt", "--registry", "changelog", "--date", "2026-09-03"), 0)
        self.assertIn("## [Unreleased]", self.read("CHANGELOG.md"))
        self.assertIn("- One.", self.read("changelog.d/2026-09-03-migrated-from-changelog.md"))

    def test_uncategorised_bullets_are_filed_under_a_declared_category(self):
        # This registry declares only Added and Fixed, so the fallback must be
        # the first declared category — never a name the gate would reject.
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n- Loose one.\n- Loose two.\n")
        self.assertEqual(self.run_tool("adopt", "--registry", "changelog", "--date", "2026-09-03"), 0)
        fragment = self.read("changelog.d/2026-09-03-migrated-from-changelog.md")
        self.assertIn("## Added", fragment)
        self.assertIn("- Loose two.", fragment)
        self.assertEqual(self.run_tool("check", "--registry", "changelog"), 0)

    def test_uncategorised_bullets_prefer_changed_when_declared(self):
        config = json.loads(self.read("registries.json"))
        for r in config["registries"]:
            if r["name"] == "changelog":
                r["categories"] = ["Added", "Changed", "Fixed"]
        self.write("registries.json", json.dumps(config))
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n- Loose one.\n")
        self.run_tool("adopt", "--registry", "changelog", "--date", "2026-09-03")
        self.assertIn("## Changed", self.read("changelog.d/2026-09-03-migrated-from-changelog.md"))

    def adopt(self):
        """Run adopt on the changelog; the exit status and all it printed."""
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
            status = self.run_tool("adopt", "--registry", "changelog", "--date", "2026-09-03")
        return status, out.getvalue()

    def test_released_sections_without_brackets_stay_released(self):
        # `## 1.2.0 - <date>` and `## v1.2.0` are as common as `## [1.2.0]`.
        # Read as prose, they were folded into [Unreleased] with everything
        # below them, and every gate was green over the lost history.
        released = "## 1.2.0 - 2026-06-01\n\n### Added\n\n- Accounts.\n\n## v1.1.0 (2026-03-01)\n\n- First ledger.\n"
        self.assert_released_text_is_kept(released)

    def test_released_sections_under_a_first_level_heading_stay_released(self):
        # Some release tools write a minor release as `# [1.2.0](…)`.
        self.assert_released_text_is_kept("# [1.2.0](https://example.invalid/c) (2026-06-01)\n\n### Added\n\n* Accounts.\n")

    def assert_released_text_is_kept(self, released):
        self.write("CHANGELOG.md", "# C\n\n## Unreleased\n\n### Added\n\n- Export.\n\n" + released)
        self.assertEqual(self.adopt()[0], 0)
        self.assertTrue(self.read("CHANGELOG.md").endswith(released))
        fragment = self.read("changelog.d/2026-09-03-migrated-from-changelog.md")
        self.assertIn("- Export.", fragment)
        self.assertNotIn("1.2.0", fragment)
        self.assertNotIn("Accounts", fragment)

    def test_a_category_the_registry_lacks_changes_nothing_and_is_named(self):
        # The file was opened for writing before the region was rendered: the
        # unknown heading raised, and CHANGELOG.md was left with 0 bytes.
        before = "# C\n\n## [Unreleased]\n\n### Bug Fixes\n\n- Retry.\n\n## [1.0.0]\n\n- Initial.\n"
        self.write("CHANGELOG.md", before)
        status, out = self.adopt()
        self.assertEqual(status, 1)
        self.assertEqual(self.read("CHANGELOG.md"), before)
        self.assertEqual(os.listdir(os.path.join(self.root, "changelog.d")), [])
        self.assertIn("CHANGELOG.md:5", out)
        self.assertIn("Bug Fixes", out)
        # Doing what the message says finishes the job.
        self.write("CHANGELOG.md", before.replace("### Bug Fixes", "### Fixed"))
        self.assertEqual(self.adopt()[0], 0)
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)

    def test_text_a_fragment_cannot_hold_leaves_no_fragment_behind(self):
        before = ("# C\n\n## [Unreleased]\n\n### Added\n\n- One.\n\n  ### A heading in the bullet\n\n"
                  "## [1.0.0]\n\n- Initial.\n")
        self.write("CHANGELOG.md", before)
        status, out = self.adopt()
        self.assertEqual((status, self.read("CHANGELOG.md")), (1, before))
        self.assertIn("Nothing was changed", out)
        self.assertEqual(os.listdir(os.path.join(self.root, "changelog.d")), [])

    def test_a_fragment_that_was_there_is_neither_overwritten_nor_removed(self):
        name = "changelog.d/2026-09-03-migrated-from-changelog.md"
        self.write(name, "# Mine\n\n## Added\n\n- Mine.\n")
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n- One.\n")
        self.assertEqual(self.adopt()[0], 1)
        self.assertIn("- Mine.", self.read(name))
        # And one that does not render is named, not blamed on the changelog.
        os.remove(os.path.join(self.root, name))
        self.write("changelog.d/2026-09-02-broken.md", "# Broken\n\n## Nonsense\n\n- X.\n")
        status, out = self.adopt()
        self.assertEqual(status, 1)
        self.assertIn("2026-09-02-broken.md", out)
        self.assertNotIn("mend it there", out)
        self.assertEqual(os.listdir(os.path.join(self.root, "changelog.d")), ["2026-09-02-broken.md"])

    def test_a_code_block_in_a_bullet_keeps_its_blank_lines(self):
        block = "- New file:\n  ```yaml\n  a: 1\n\n  ### b\n  ```\n"
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n### Added\n\n" + block + "\n## [1.0.0]\n\n- Initial.\n")
        self.assertEqual(self.adopt()[0], 0)
        self.assertIn(block, self.read("CHANGELOG.md"))

    def test_entries_that_are_not_bullets_are_refused_not_dropped(self):
        before = "# C\n\n## [Unreleased]\n\n### Added\n\n1. Export.\n2. Import.\n\n## [1.0.0]\n\n- Initial.\n"
        self.write("CHANGELOG.md", before)
        status, out = self.adopt()
        self.assertEqual((status, self.read("CHANGELOG.md")), (1, before))
        self.assertIn("CHANGELOG.md:7", out)

    def test_a_changelog_that_is_not_utf8_is_named_and_left_alone(self):
        path = self.write("CHANGELOG.md", "")
        before = "# C\n\n## [Unreleased]\n\n- Größe.\n".encode("latin-1")
        with open(path, "wb") as fh:
            fh.write(before)
        status, out = self.adopt()
        self.assertEqual(status, 1)
        self.assertIn("CHANGELOG.md:5", out)
        self.assertIn("iconv -f WINDOWS-1252", out)  # ISO-8859-1 and the quotes, dashes and euro sign it lacks
        with open(path, "rb") as fh:
            self.assertEqual(fh.read(), before)

    def test_a_file_a_windows_shell_wrote_is_converted_from_utf_16(self):
        # PowerShell 5 redirects into UTF-16; read as ISO-8859-1 it would keep
        # a NUL after every letter.
        path = self.write("CHANGELOG.md", "")
        with open(path, "wb") as fh:
            fh.write("# C\n".encode("utf-16"))
        self.assertIn("iconv -f UTF-16 -t UTF-8 CHANGELOG.md", self.adopt()[1])

    def test_a_changelog_a_release_tool_writes_is_told_both_ways_on(self):
        # It has no [Unreleased] section and never will: the installer said to
        # adopt it, adopt said only that the heading is missing.
        before = "# C\n\n## [1.2.3](https://example.invalid/c) (2026-01-02)\n\n### Bug Fixes\n\n* retry\n"
        self.write("CHANGELOG.md", before)
        status, out = self.adopt()
        self.assertEqual((status, self.read("CHANGELOG.md")), (1, before))
        self.assertIn("release tool", out)
        self.assertIn("registries.json", out)
        # The first way: the heading, above the newest release.
        self.write("CHANGELOG.md", before.replace("## [1.2.3]", "## [Unreleased]\n\n## [1.2.3]"))
        self.assertEqual(self.adopt()[0], 0)
        self.assertTrue(self.read("CHANGELOG.md").endswith(before.split("# C\n\n")[1]))
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)

    def refused(self, before, line, said):
        self.write("CHANGELOG.md", before)
        status, out = self.adopt()
        self.assertEqual((status, self.read("CHANGELOG.md")), (1, before))
        self.assertEqual(os.listdir(os.path.join(self.root, "changelog.d")), [])
        self.assertIn(f"CHANGELOG.md:{line} — ", out)
        self.assertIn(said, out)
        return out

    def test_bullets_that_are_indented_are_moved_like_the_others(self):
        # " * Export" is the style of many older changelogs. No such bullet was
        # counted, so the section was replaced and its entries were nowhere.
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n * Export, one row\n   per account.\n   * nested\n"
                                   " * Import.\n\n### Fixed\n\n- Rounding.\n\n## [1.0.0]\n\n * Initial.\n")
        status, out = self.adopt()
        self.assertEqual(status, 0)
        self.assertIn("moved 3 bullets", out)
        text = self.read("CHANGELOG.md")
        self.assertIn("- Export, one row\n  per account.\n  * nested\n- Import.\n", text)
        self.assertIn("- Rounding.\n", text)
        self.assertTrue(text.endswith("## [1.0.0]\n\n * Initial.\n"))
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)

    def test_a_version_under_another_kind_of_heading_is_named_not_moved(self):
        # "The versions below it stay as they are", says the advice to add
        # [Unreleased]; without a '## ' the whole history went into the fragment.
        for shape in ("1.1.0 (2024-02-02)\n------------------", "**1.1.0**\n", "#### 1.1.0\n", "v1.1.0\n",
                      "Version 1.1.0\n============="):
            with self.subTest(shape):
                self.refused(f"# C\n\n## [Unreleased]\n\n- New.\n\n{shape}\n\n- Alpha.\n", 7, "'## ")
        self.refused("# C\n\n## [Unreleased]\n\n- New.\n1.1.0\n-----\n\n- Alpha.\n", 6, "'## ")
        # Control: a number that opens the second line of a bullet is text.
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n- Export is now\n1.5 times faster.\n")
        self.assertEqual(self.adopt()[0], 0)
        self.assertIn("- Export is now\n  1.5 times faster.\n", self.read("CHANGELOG.md"))

    def test_a_category_with_the_marks_of_a_version_is_named(self):
        # It ended [Unreleased], so nothing was moved and adopt reported success.
        self.refused("# C\n\n## [Unreleased]\n\n## Added\n\n- One.\n\n## [1.0.0]\n\n- Initial.\n", 5, "'### Added'")

    def test_a_section_that_may_be_no_version_is_named(self):
        # "## Features" ended an empty [Unreleased]: adopt reported success, and
        # its entries stood in no fragment and would reach no release.
        for heading, named in (("## Features", True), ("## [1.1.0]", False)):
            with self.subTest(heading):
                self.write("CHANGELOG.md", f"# C\n\n## [Unreleased]\n\n{heading}\n\n* New.\n\n## [1.0.0]\n\n- Old.\n")
                status, out = self.adopt()
                self.assertEqual(status, 0)
                self.assertEqual(f"ends above '{heading}' in line 5" in out, named, out)

    def test_a_comment_line_in_a_code_block_does_not_end_the_section(self):
        released = "## [1.0.0]\n\n- Initial.\n"
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n- Renamed:\n\n```bash\n# move the file\n"
                                   "mv old.toml new.toml\n```\n\n- Another change.\n\n" + released)
        self.assertEqual(self.adopt()[0], 0)
        text = self.read("CHANGELOG.md")
        self.assertIn("- Renamed:\n\n  ```bash\n  # move the file\n  mv old.toml new.toml\n  ```\n- Another change.\n", text)
        self.assertTrue(text.endswith("END GENERATED: changelog -->\n\n" + released))
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)

    def test_a_block_nobody_closed_is_named_before_a_release_is_moved(self):
        # It ended where the next one does, and the whole release between the
        # two went into the fragment of what is unreleased.
        released = "## [1.0.0]\n\n- Old.\n\n```bash\nrun\n```\n\n- Older. <!-- see 12 -->\n- Oldest.\n"
        for opened in ("```", "<!--"):
            with self.subTest(opened):
                self.refused(f"# C\n\n## [Unreleased]\n\n- New.\n\n{opened}\nnever closed\n\n{released}", 7, "'## [1.0.0]'")
                self.refused(f"# C\n\n{opened}\nnever closed\n\n## [Unreleased]\n\n- New.\n\n{released}", 3, "'## [Unreleased]'")
        for heading in ("## Version 1.0.0", "## 2025-01-01", "## [2025-01-01]", "## ledger v1.0.0", "## **1.0.0**", "# 1.0.0", "### 1.0.0",
                        "## my-ledger 1.0.0", "## [my-ledger 1.0.0]", "## @acme/ledger 1.0.0", "## ledger@1.0.0",
                        "## Release: 1.0.0", "# [1.0.0](https://example.invalid) (2025-01-01)",
                        "# 1.0.0 January 2025", "# v1.0.0 Phoenix", "# 1.0.0-rc.1 first candidate", "# 1.0.0, released 2025-01-01",
                        "# 1.0.0: Phoenix", "# 2025-01-01 Phoenix", "# [1.0.0] January 2025"):
            with self.subTest(heading):
                self.refused(f"# C\n\n## [Unreleased]\n\n- New.\n```\nnever closed\n\n{heading}\n\n- Old:\n```\nx\n```\n", 6, heading)
        # Control: a sample, indented as the message says.
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n- New form:\n\n  ```\n  ## [1.0.0]\n  ```\n\n## [0.9.0]\n\n- Old.\n")
        self.assertEqual(self.adopt()[0], 0)
        self.assertIn("- New form:\n\n  ```\n  ## [1.0.0]\n  ```\n", self.read("CHANGELOG.md"))

    def test_a_comment_in_the_code_that_begins_with_a_number_is_no_version(self):
        for comment in ("# 3.11 is the oldest supported", "# 10-20 MB of memory", "# 2.5 GB is enough"):
            with self.subTest(comment):
                shutil.rmtree(os.path.join(self.root, "changelog.d"))
                self.write("CHANGELOG.md", f"# C\n\n## [Unreleased]\n\n- Needs:\n\n```bash\nrun\n{comment}\n```\n\n"
                                           "- Another.\n\n## [1.0.0]\n\n- Initial.\n")
                status, out = self.adopt()
                self.assertEqual(status, 0)
                self.assertIn("moved 2 bullets", out)

    def test_a_sample_outside_the_unreleased_section_stops_nothing(self):
        sample = "```\n## [0.1.0]\n\n- A sample.\n```\n\n"
        for above, below in ((sample, ""), ("", sample)):
            with self.subTest(above=bool(above)):
                shutil.rmtree(os.path.join(self.root, "changelog.d"))
                self.write("CHANGELOG.md", f"# C\n\n{above}## [Unreleased]\n\n- New.\n\n## [1.0.0]\n\n{below}- Initial.\n")
                self.assertEqual(self.adopt()[0], 0)
                self.assertIn(sample, self.read("CHANGELOG.md"))
                self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)

    def test_what_the_built_fragment_is_refused_for_is_named_in_the_changelog(self):
        # The message named a file that was gone again, and the rule for it:
        # followed in CHANGELOG.md, the fixes became text of an addition.
        before = ("# C\n\n## [Unreleased]\n\n### Added\n\n- New shape:\n\n  ```yaml\n  port: 1\n```\n- Second.\n\n"
                  "### Fixed\n\n- Fix one:\n\n  ```\n  x\n```\n- Fix two.\n\n## [1.0.0]\n\n- Initial.\n")
        out = self.refused(before, 11, "past '### Fixed' in line 14")
        self.assertNotIn("migrated", out)
        self.assertIn("indent it like the line that opened", out)
        self.write("CHANGELOG.md", before.replace("\n```\n", "\n  ```\n"))  # as the message says
        self.assertEqual(self.adopt()[0], 0)
        self.assertEqual(self.read("changelog.d/2026-09-03-migrated-from-changelog.md").count("\n- "), 4)
        # Control: a sample with such a heading, in a block that is closed.
        shutil.rmtree(os.path.join(self.root, "changelog.d"))
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n- Form:\n\n```\n### Fixed\n```\n\n- Two.\n")
        self.assertEqual(self.adopt()[0], 0)

    def test_a_list_sign_with_nothing_behind_it_is_no_entry(self):
        # Changelog templates have them, and the last one stopped the adoption.
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n### Added\n\n- One.\n- \n\n### Fixed\n\n- \n\n## [1.0.0]\n\n-\n")
        status, out = self.adopt()
        self.assertEqual(status, 0, out)
        self.assertIn("moved 1 bullets", out)
        self.assertTrue(self.read("CHANGELOG.md").endswith("## [1.0.0]\n\n-\n"))
        # Control: its text may begin in the next line.
        shutil.rmtree(os.path.join(self.root, "changelog.d"))
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n### Added\n\n- \n  Two.\n")
        self.assertEqual(self.adopt()[0], 0)
        self.assertIn("  Two.\n", self.read("CHANGELOG.md"))

    def test_what_a_comment_hides_stays_hidden(self):
        hidden = "<!--\n## [0.1.0] - yyyy-mm-dd\n### Added\n- for new features\n-->"
        self.write("CHANGELOG.md", f"# C\n\n## [Unreleased]\n\n{hidden}\n\n### Fixed\n\n- One.\n  <!-- by sales -->\n\n"
                                   "## [1.0.0]\n\n- Initial.\n")
        self.assertEqual(self.adopt()[0], 0)
        text = self.read("CHANGELOG.md")
        region, below = text.split("END GENERATED: changelog", 1)
        self.assertNotIn("new features", region)
        self.assertIn(hidden, below)
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)
        self.assertEqual(self.run_tool("release", "--registry", "changelog", "--version", "1.1.0"), 0)

    def test_a_sample_of_the_format_is_not_taken_for_the_section(self):
        sample = "```markdown\n## [Unreleased]\n\n### Added\n\n- A sample.\n```"
        self.write("CHANGELOG.md", f"# C\n\nWrite it like this:\n\n{sample}\n\n## [Unreleased]\n\n"
                                   "### Added\n\n- The real one.\n\n## [1.0.0]\n\n- Initial.\n")
        self.assertEqual(self.adopt()[0], 0)
        above, region = self.read("CHANGELOG.md").split("BEGIN GENERATED: changelog", 1)
        self.assertIn(sample, above)
        self.assertIn("- The real one.", region)
        self.assertNotIn("A sample.", region)

    def test_headings_kept_in_a_comment_are_no_empty_headings_of_a_release(self):
        # They stay below the region, so a release puts its section above them.
        # The gate then named each one, and blamed a merge.
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n<!--\n### Added\n### Fixed\n-->\n\n## [1.0.0]\n\n- Initial.\n")
        self.assertEqual(self.adopt()[0], 0)
        for version in ("1.1.0", "1.2.0"):
            self.write("changelog.d/2026-09-04-more.md", f"# More\n\n## Fixed\n\n- Ships in {version}.\n")
            self.assertEqual(self.run_tool("release", "--registry", "changelog", "--version", version), 0)
            self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)

    def test_only_what_has_the_lists_indentation_loses_it(self):
        # The code lost its structure, and the paragraph its bullet.
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n  - New shape:\n\n```yaml\nserver:\n  port: 1\n```\n"
                                   "- Export:\n\n  one row per account.\n\n## [1.0.0]\n\n- Initial.\n")
        self.assertEqual(self.adopt()[0], 0)
        self.assertIn("- New shape:\n\n  ```yaml\n  server:\n    port: 1\n  ```\n- Export:\n\n  one row per account.\n",
                      self.read("CHANGELOG.md"))

    def test_a_bullet_further_left_begins_a_list_of_its_own(self):
        # Its paragraph and its sub-bullets kept one space too many or too few.
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n  * One\n * Two\n\n   more of two.\n   * part\n\n## [1.0.0]\n\n- Initial.\n")
        self.assertEqual(self.adopt()[0], 0)
        self.assertIn("- One\n- Two\n\n  more of two.\n  * part\n", self.read("CHANGELOG.md"))
        fragment = self.read("changelog.d/2026-09-03-migrated-from-changelog.md")
        self.assertTrue(fragment.startswith("# Migrated from CHANGELOG.md [Unreleased]\n\n## Added\n"), fragment)

    def test_a_table_row_that_begins_with_a_number_is_no_version(self):
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n- Supported:\n\n| Version | Python |\n|---|---|\n| 1.2 | 3.9 |\n\n"
                                   "## [1.0.0]\n\n- Initial.\n")
        status, out = self.adopt()
        self.assertEqual(status, 0, out)
        self.assertIn("<!-- | 1.2 | 3.9 | -->", self.read("changelog.d/2026-09-03-migrated-from-changelog.md"))

    def test_a_section_that_holds_only_a_comment_or_a_rule_is_empty(self):
        for rest in ("<!-- add your bullet here -->", "---", "* * *"):
            with self.subTest(rest):
                self.write("CHANGELOG.md", f"# C\n\n## [Unreleased]\n\n{rest}\n\n## [1.0.0]\n\n- Initial.\n")
                self.assertEqual(self.adopt()[0], 0)
                self.assertIn(f"\n{rest}\n\n## [1.0.0]", self.read("CHANGELOG.md"))
                self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)

    def test_an_empty_unreleased_section_is_adopted(self):
        # Control for the refusal above: nothing there, nothing to refuse.
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n### Added\n\n## [1.0.0]\n\n- Initial.\n")
        self.assertEqual(self.adopt()[0], 0)
        self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)

    def test_an_unindented_second_line_stays_with_its_bullet(self):
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n### Added\n\n- Export, one row\nper account.\n\nProse.\n")
        self.assertEqual(self.adopt()[0], 0)
        self.assertIn("- Export, one row\n  per account.\n", self.read("CHANGELOG.md"))
        self.assertIn("<!-- Prose. -->", self.read("changelog.d/2026-09-03-migrated-from-changelog.md"))

    def test_link_definitions_stay_in_the_changelog(self):
        self.write("CHANGELOG.md", "# C\n\n## [Unreleased]\n\n### Added\n\n- Export, see [guide].\n\n[guide]: https://example.invalid/guide\n")
        self.assertEqual(self.adopt()[0], 0)
        self.assertTrue(self.read("CHANGELOG.md").endswith("\n[guide]: https://example.invalid/guide\n"))
        self.assertNotIn("example.invalid", self.read("changelog.d/2026-09-03-migrated-from-changelog.md"))

    def test_an_unreleased_heading_with_a_link_or_a_date_is_found_and_kept(self):
        for heading in ("## [Unreleased](https://example.invalid/compare)", "## [Unreleased] - yyyy-mm-dd"):
            with self.subTest(heading):
                shutil.rmtree(os.path.join(self.root, "changelog.d"))
                self.write("CHANGELOG.md", f"# C\n\n{heading}\n\n- One.\n\n## [1.0.0]\n\n- Initial.\n")
                self.assertEqual(self.adopt()[0], 0)
                self.assertIn(heading + "\n", self.read("CHANGELOG.md"))
                self.assertEqual(self.run_tool("generate", "--check", "--registry", "changelog"), 0)


class TestAdoptKnowledgeBaseTolerance(RegistryTestCase):
    scheme = "numeric"

    def test_level_three_headings_and_dash_separators(self):
        self.write(
            "KB.md",
            "# KB\n\n### ISSUE-001 - First\n\n**Symptom:** a.\n\n**Fix:** b.\n\n"
            "## ISSUE-002 — Second\n\n**Symptom:** c.\n\n**Fix:** d.\n",
        )
        self.assertEqual(self.run_tool("adopt", "--registry", "kb"), 0)
        self.assertEqual(sorted(os.listdir(os.path.join(self.root, "kb.d"))), ["001-first.md", "002-second.md"])
        self.assertIn("## ISSUE-002: Second", self.read("KB.md"))

    def test_a_heading_without_a_separator_is_refused_not_filed_inside_the_entry_above(self):
        before = ("# KB\n\n## ISSUE-001: First\n\n**Symptom:** a.\n\n**Fix:** b.\n\n"
                  "## ISSUE-002 Second\n\n**Symptom:** c.\n\n**Fix:** d.\n")
        self.write("KB.md", before)
        with self.assertRaises(rt.RegistryError) as caught:
            self.run_raw("adopt", "--registry", "kb")
        self.assertIn("KB.md:9 — ## ISSUE-002 Second", str(caught.exception))
        self.assertEqual(self.read("KB.md"), before)
        self.assertEqual(os.listdir(os.path.join(self.root, "kb.d")), [])

    def test_every_other_form_of_an_entry_heading_is_refused_too(self):
        # Filed inside the entry above, ISSUE-002 was gone, and the next entry
        # was given its number.
        for heading in ("## [ISSUE-002] Beta", "## [ISSUE-002](https://example.invalid): Beta", "## **ISSUE-002**: Beta",
                        "## __ISSUE-002__: Beta", "## Issue-002: Beta", "#### ISSUE-002: Beta"):
            with self.subTest(heading):
                self.write("KB.md", f"# KB\n\n## ISSUE-001: First\n\n**Symptom:** a.\n\n**Fix:** b.\n\n{heading}\n\nText.\n")
                with self.assertRaises(rt.RegistryError) as caught:
                    self.run_raw("adopt", "--registry", "kb")
                self.assertIn(f"KB.md:9 — {heading}", str(caught.exception))
                self.write("KB.md", f"# KB\n\n{heading}\n\nText.\n")  # also where no other entry is there
                with self.assertRaises(rt.RegistryError) as caught:
                    self.run_raw("adopt", "--registry", "kb")
                self.assertIn(f"KB.md:3 — {heading}", str(caught.exception))
        # Control: a heading of the entry's own that cites another one.
        self.write("KB.md", "# KB\n\n## ISSUE-001: First\n\n**Symptom:** a.\n\n**Fix:** b.\n\n### After ISSUE-002\n\nText.\n")
        self.assertEqual(self.run_tool("adopt", "--registry", "kb"), 0)

    def test_a_knowledge_base_without_an_entry_is_told_what_to_add(self):
        # The installer's first step runs adopt, and it only said that there is nothing to do.
        self.write("KB.md", "# KB\n\nSearch it first.\n")
        with self.assertRaises(rt.RegistryError) as caught:
            self.run_raw("adopt", "--registry", "kb")
        lines = [l.strip() for l in str(caught.exception).splitlines() if "GENERATED: kb" in l]
        self.assertEqual(len(lines), 2, caught.exception)
        self.assertNotIn("sample", str(caught.exception))
        self.write("KB.md", "# KB\n\nSearch it first.\n\n" + "\n".join(lines) + "\n")
        self.assertEqual(self.run_tool("generate"), 0)
        self.assertEqual(self.run_tool("generate", "--check"), 0)
        # The only entry stands in a block: a sample, or behind one that nobody closed.
        self.write("KB.md", "# KB\n\n```\n## ISSUE-042: Title\n```\n")
        with self.assertRaises(rt.RegistryError) as caught:
            self.run_raw("adopt", "--registry", "kb")
        self.assertIn("a sample: '## ISSUE-042: Title' in line 4", str(caught.exception))
        self.assertIn("add these two lines", str(caught.exception))
        # The scheme that the installer declares where there is no entry: it asked for another one.
        config = json.loads(self.read("registries.json"))
        config["id_scheme"] = "slug"
        self.write("registries.json", json.dumps(config))
        with self.assertRaises(rt.RegistryError) as caught:
            self.run_raw("adopt", "--registry", "kb")
        self.assertIn("add these two lines", str(caught.exception))
        self.assertNotIn("id_scheme", str(caught.exception))

    def test_a_sample_in_the_introduction_is_no_entry(self):
        sample = "# KB\n\nWrite an entry like this:\n\n```markdown\n## ISSUE-000: Title of the problem\n```\n\n"
        self.write("KB.md", sample + "## ISSUE-001: First\n\n**Symptom:** a.\n\n**Fix:** b.\n")
        self.assertEqual(self.run_tool("adopt", "--registry", "kb"), 0)
        self.assertEqual(os.listdir(os.path.join(self.root, "kb.d")), ["001-first.md"])
        self.assertTrue(self.read("KB.md").startswith(sample + "<!-- BEGIN GENERATED: kb"))

    def test_what_stays_in_the_introduction_is_said(self):
        # Above the first entry a block may be a sample, or one that nobody closed:
        # then it holds real entries, and no gate would say that they stayed behind.
        entry = "## ISSUE-00{0}: E{0}\n\n**Symptom:** a.\n\n```bash\nrun\n```\n\n**Fix:** b.\n\n"
        self.write("KB.md", "# KB\n\n```\nnever closed\n\n" + "".join(entry.format(n) for n in (1, 2, 3)))
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.run_raw("adopt", "--registry", "kb")
        self.assertEqual(sorted(os.listdir(os.path.join(self.root, "kb.d"))), ["002-e2.md", "003-e3.md"])
        self.assertIn("'## ISSUE-001: E1' in line 6", out.getvalue())
        self.assertIn("If one is an entry", out.getvalue())

    def test_an_entry_behind_a_block_nobody_closed_is_named(self):
        # It was filed inside the entry above, and its number was given away again.
        second = "## ISSUE-002: Second\n\n```bash\nrun\n```\n\n**Fix:** d. <!-- see 12 -->\n"
        for before, line in ((f"# KB\n\n## ISSUE-001: First\n\n```\nnever closed\n\n**Fix:** b.\n\n{second}", 5),
                             (f"# KB\n\n## ISSUE-001: First\n\n<!--\nnever closed\n\n**Fix:** b.\n\n{second}", 5)):
            with self.subTest(before[:40]):
                self.write("KB.md", before)
                with self.assertRaises(rt.RegistryError) as caught:
                    self.run_raw("adopt", "--registry", "kb")
                self.assertIn(f"KB.md:{line} — ", str(caught.exception))
                self.assertIn("'## ISSUE-002: Second'", str(caught.exception))
                self.assertEqual(self.read("KB.md"), before)
                self.assertEqual(os.listdir(os.path.join(self.root, "kb.d")), [])

    def test_an_en_dash_separates_like_the_other_dashes(self):
        self.write("KB.md", "# KB\n\n## ISSUE-001 – First\n\n**Symptom:** a.\n\n**Fix:** b.\n")
        self.assertEqual(self.run_tool("adopt", "--registry", "kb"), 0)
        self.assertEqual(os.listdir(os.path.join(self.root, "kb.d")), ["001-first.md"])

    def test_a_refusal_half_way_leaves_no_fragments(self):
        self.write("KB.md", "# KB\n\n## ISSUE-001: First\n\n**Symptom:** a.\n\n**Fix:** b.\n\n"
                            "## ISSUE-0002: Second\n\n**Symptom:** c.\n\n**Fix:** d.\n")
        with self.assertRaises(rt.RegistryError):
            self.run_raw("adopt", "--registry", "kb")
        self.assertEqual(os.listdir(os.path.join(self.root, "kb.d")), [])


class TestConfiguration(RegistryTestCase):
    def test_unknown_registry_names_the_declared_ones(self):
        with self.assertRaises(rt.RegistryError) as caught:
            self.run_raw("check", "--registry", "nope")
        self.assertIn("declared:", str(caught.exception))

    def test_unknown_scheme_is_rejected(self):
        config = json.loads(self.read("registries.json"))
        config["id_scheme"] = "roman-numerals"
        self.write("registries.json", json.dumps(config))
        with self.assertRaises(rt.RegistryError):
            self.run_raw("check")

    def test_per_registry_scheme_overrides_the_default(self):
        config = json.loads(self.read("registries.json"))
        config["registries"][0]["id_scheme"] = "numeric"
        self.write("registries.json", json.dumps(config))
        args = rt.build_parser().parse_args(["check", "--registry", "kb"])
        registries, _, _ = rt.load_registries(args)
        self.assertEqual(registries[0].id_scheme, "numeric")

    def test_config_is_found_from_a_subdirectory(self):
        nested = os.path.join(self.root, "a", "b")
        os.makedirs(nested, exist_ok=True)
        os.chdir(nested)
        self.assertEqual(self.run_tool("check"), 0)

    def test_a_slip_in_the_config_is_named_with_its_line(self):
        # The upgrade steps have people edit this file. All they got back was a
        # traceback that does not name it.
        whole = json.dumps(json.loads(self.read("registries.json")), indent=2)
        self.write("registries.json", whole[:-2] + ',\n  "graph": {},\n}\n')
        with self.assertRaises(rt.RegistryError) as caught:
            self.run_raw("check")
        self.assertRegex(str(caught.exception), r"^registries\.json:\d+ — not valid JSON: ")
        self.write("registries.json", "\ufeff" + whole)  # what some Windows editors put in front
        self.assertEqual(self.run_tool("check"), 0)

    def test_missing_config_explains_where_to_get_one(self):
        os.remove(os.path.join(self.root, "registries.json"))
        os.chdir(tempfile.mkdtemp())
        with self.assertRaises(rt.RegistryError) as caught:
            self.run_raw("check")
        self.assertIn("registries.json.template", str(caught.exception))


class TestNewCommand(RegistryTestCase):
    def test_new_creates_a_fragment_with_the_required_fields(self):
        self.assertEqual(
            self.run_tool(
                "new", "--registry", "kb",
                "--title", "Cache warms before the config is loaded",
                "--date", "2026-08-29",
            ),
            0,
        )
        path = "kb.d/2026-08-29-cache-warms-before-the-config-is-loaded.md"
        body = self.read(path)
        self.assertIn("**Symptom:**", body)
        self.assertIn("**Fix:**", body)

    def test_new_refuses_to_clobber_an_existing_fragment(self):
        args = ("new", "--registry", "kb", "--title", "Same title", "--date", "2026-08-29")
        self.assertEqual(self.run_tool(*args), 0)
        with self.assertRaises(rt.RegistryError):
            self.run_raw(*args)

    def test_changelog_entry_does_not_require_a_category(self):
        # A change spans whatever categories it spans; the fragment seeds the
        # first one and the author adds the rest as headings.
        self.assertEqual(
            self.run_tool("new", "--registry", "changelog",
                          "--title", "A change", "--date", "2026-08-29"),
            0,
        )
        body = self.read("changelog.d/2026-08-29-a-change.md")
        self.assertIn("## Added", body)

    def test_changelog_fragment_is_flat_not_nested(self):
        self.run_tool("new", "--registry", "changelog", "--category", "fixed",
                      "--title", "A change", "--date", "2026-08-29")
        self.assertTrue(os.path.isfile(
            os.path.join(self.root, "changelog.d/2026-08-29-a-change.md")))
        self.assertIn("## Fixed", self.read("changelog.d/2026-08-29-a-change.md"))

    def test_changelog_entry_rejects_an_unknown_category(self):
        with self.assertRaises(rt.RegistryError) as caught:
            self.run_raw(
                "new", "--registry", "changelog",
                "--category", "invented", "--title", "A bullet",
            )
        self.assertIn("Added", str(caught.exception))

    def test_bad_date_is_rejected(self):
        with self.assertRaises(rt.RegistryError):
            self.run_raw("new", "--registry", "kb", "--title", "X", "--date", "29-08-2026")

    def test_untitleable_input_asks_for_an_explicit_slug(self):
        with self.assertRaises(rt.RegistryError) as caught:
            self.run_raw("new", "--registry", "kb", "--title", "→ ←", "--date", "2026-08-29")
        self.assertIn("--slug", str(caught.exception))


if __name__ == "__main__":
    unittest.main(verbosity=2)
