# The installer's last steps work from top to bottom

## Changed

- The steps the installer prints at the end are numbered as they apply to this project, and each works when you reach it. In a project with a Makefile, `make constitution` stood above the lines that define it, and `make lint` above the `adopt` command it needs. What can wait stands apart, under "When you need it".
- A project that keeps its own `CLAUDE.md` or `AGENTS.md` is no longer told to fill in the placeholders of a template it did not get. It is told to compare the two, and to change its own file only if the user agrees.
- The lines to add to an existing Makefile are only the ones it lacks. Your own `lint:` line stays as it is, because make runs what both lines name.
