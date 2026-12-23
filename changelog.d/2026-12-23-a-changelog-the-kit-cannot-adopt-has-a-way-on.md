# A changelog the kit cannot adopt has a way on

## Fixed

- `adopt --registry changelog` on a changelog without an `[Unreleased]` section, which is what release tools write, says both ways on: add the heading, or delete the registry and leave the file to the tool. A re-run of the installer no longer asks to adopt a changelog whose registry was deleted.
- The installer names a changelog the project keeps under another name (`HISTORY.md`, `CHANGES.rst`, `CHANGELOG.adoc`), beside which it installs `CHANGELOG.md`.
