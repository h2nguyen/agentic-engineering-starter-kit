# Adopting a changelog keeps every line

## Fixed

- `registry_tool.py adopt --registry changelog` no longer leaves `CHANGELOG.md` empty when a heading under `[Unreleased]` is not one of the registry's categories (`### Bug Fixes`): it names the line and changes nothing.
- It moves bullets that are indented (` * Add an export endpoint`). They were deleted, and the command reported success.
- It refuses an `[Unreleased]` section that holds text and no bullets, which it used to drop without a word. It keeps an unindented second line and a code block with their bullet, leaves comments, rules and link definitions in the file, and finds `## [Unreleased](link)` and `## [Unreleased] - <date>`.
- What stands in an HTML comment or a code block is no longer taken for a bullet, a heading or a knowledge-base entry. A hidden template under `[Unreleased]` was published with the next release. Where nobody closed the block, so that it goes on to the end of a later one, and the heading of a version or of an entry stands in it, `adopt` names the line and changes nothing. A block with no end in the whole file is read as text. In a knowledge base, a block above the first entry is only reported.
- `adopt`, `generate` and `release` write a file back in the line endings it has. They end a line at a newline only; a released bullet with the invisible character U+2028 in it was cut in two.
