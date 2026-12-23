# Adopting a changelog leaves released versions where they are

## Fixed

- `registry_tool.py adopt --registry changelog` moved the whole released history into the new `[Unreleased]` fragment when the version headings were not written as `## [1.2.0]`, and the next release would have published it again under its own number. Every version heading now ends the section: `## 1.2.0`, `# 1.2.0`, and the `### 1.2.1` some release tools write. The drift check reads the same headings. If your changelog went through this, restore `CHANGELOG.md` from the commit before the adoption, delete the `…-migrated-from-changelog.md` fragment and adopt again.
- On a changelog without an `[Unreleased]` section, `adopt` now says what to do: add that heading above the newest version and run it again.
