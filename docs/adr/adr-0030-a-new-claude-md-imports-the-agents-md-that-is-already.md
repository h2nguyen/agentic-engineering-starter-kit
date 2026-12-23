# A new CLAUDE.md imports the AGENTS.md that is already there

## Status

Accepted

**Related:** ADR-0008, ADR-0009, ADR-0025, SCRIPT:check-constitution.sh

## Context

Claude Code reads `AGENTS.md` by itself only while there is no `CLAUDE.md`, in that directory or above it. Its documentation says so, for version 2.1.277 and later. On Claude Code the installer adds a `CLAUDE.md`. In a project with an `AGENTS.md` of its own that switched the project's instructions off, and nothing said so. The stop text spoke of a constitution that would not be installed. The closing text did not name the file. `make constitution` reported both files as OK.

Options:

- **Say it, and leave the line to the user.** Until somebody adds the line, the project is without its own instructions, and whoever skips the step never finds out.
- **Add no `CLAUDE.md` where there is an `AGENTS.md`.** Then the kit's commands, traps and rule rows are missing on the one tool the kit was installed for.
- **Make `CLAUDE.md` a link to `AGENTS.md`.** One file for all tools, but a link needs special rights on Windows, and Claude Code's edit tools do not write through it.
- **Import it.** `@AGENTS.md` on a line of its own is the documented way. The installer writes it only into the file it is creating, so no file of the project is touched.

A project that already has both files, without the line, may mean it that way. A failing check there would turn red what was green.

## Decision

We will end a new `CLAUDE.md` with the line `@AGENTS.md` when the project has an `AGENTS.md` at its root. The installer says so when it stops before the install and when it is done. It also names up to five `AGENTS.md` files in subdirectories, which the new `CLAUDE.md` switches off as well, and leaves those to the user.

`make constitution` prints a note where `CLAUDE.md` stands beside an `AGENTS.md` that it does not import. The exit status does not change (ADR-0008, ADR-0009).

This is a MINOR change.

## Consequences

**Easier.** Installing for Claude Code no longer takes a project's instructions away. A team with several tools keeps one constitution in `AGENTS.md`.

**Harder.** What stands in both files is read twice until somebody deletes it in one of them. The installer says so and does not do it. GitHub Copilot's CLI (1.0.129, seen against a local stand-in for the model) reads both files by itself and follows the line too, so it gets the text of `AGENTS.md` twice. Codex (0.180.0) reads only `AGENTS.md`, as before.

**Trigger to revisit.** Claude Code reads both files by itself.
