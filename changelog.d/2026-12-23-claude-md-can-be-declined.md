# CLAUDE.md can be declined

## Fixed

- On Claude Code a project can leave `CLAUDE.md` out, by listing it in `.starter-kit-declined`, and keep `AGENTS.md` as its one constitution: Claude Code reads that file where there is no `CLAUDE.md`. `make constitution` failed there with "CLAUDE.md cannot be read". You get this by upgrade step 2.
