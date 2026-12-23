# Adopting a changelog keeps every line

## Fixed

- `registry_tool.py adopt --registry changelog` no longer leaves `CHANGELOG.md` empty when a heading under `[Unreleased]` is not one of the registry's categories (`### Bug Fixes`): it names the line and changes nothing.
- It refuses an `[Unreleased]` section that holds text and no bullets, which it used to drop without a word. It keeps an unindented second line with its bullet, leaves link definitions in the file, and finds `## [Unreleased](link)` and `## [Unreleased] - <date>`.
