# A new CLAUDE.md imports the AGENTS.md that is there

## Added

- `make constitution` prints a note where a `CLAUDE.md`, at the root or in `.claude/`, does not import the `AGENTS.md` at the root, because Claude Code then reads only `CLAUDE.md`. The exit status does not change. The remedy is the line `@AGENTS.md` in `CLAUDE.md`, or `@../AGENTS.md` in `.claude/CLAUDE.md`.

## Fixed

- Installed for Claude Code in a project with an `AGENTS.md` of its own, the kit switched that file off: Claude Code reads `AGENTS.md` by itself only while there is no `CLAUDE.md`. The new `CLAUDE.md` now ends with the line `@AGENTS.md`. The installer says so before and after, and names `AGENTS.md` files in subdirectories, which need the same. An install made before this release gets the note from `make constitution`.
