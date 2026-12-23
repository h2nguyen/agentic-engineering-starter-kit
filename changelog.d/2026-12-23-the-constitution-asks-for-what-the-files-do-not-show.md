# The constitution asks for what the files do not show

## Added

- The constitution template has a row for the command that runs one test, rows for installing and starting the program and for the type check or build, and a section for the project's traps.
- It names the skill that does the work where the rule stands: `registry-entry`, `registry-conflict-triage` and `semver`. Codex shows its model only the names of skills, and off Claude Code no tool loads the rule files.

## Changed

- The constitution template asks for no stack table: an agent reads the stack from the build files. The commands are a table of placeholders, so `make constitution` names the ones nobody filled in; `make dev`, which no install has, is gone. Every rule is complete in its row, and the list of rule files says for which work to open each. An existing constitution is yours and is not changed: compare it with `starter-kit/constitution.md.template` and take over what helps.

## Fixed

- The constitution template no longer links `testing.md` and `security.md`, two files that no install has.
