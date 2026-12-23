# The constitution template asks for what the files do not show

## Status

Accepted

**Related:** ADR-0005, ADR-0008, ADR-0009, ADR-0018, SCRIPT:check-constitution.sh

## Context

The constitution is read in every session, on every tool. The template opened with a table of the stack, had `make dev` and `make test` as ready commands, and linked two rule files, `testing.md` and `security.md`, that no install has.

In a fresh install of 5.0.0 this had four effects:

- The first work of an adopter was a table that an agent can read from the build files. It goes stale, and it costs context in every session.
- `make dev` was wrong everywhere, because no install has that target. `make constitution` could not see it, because the commands stood in a code block.
- Nothing asked how to run one test, or where the code misleads. These are what Claude Code's documentation wants in such a file; what the code shows it wants left out.
- The instructions told people to delete the two links. After that no line about secrets was left.

Rejected:

- **Keep the stack table as an option.** A table that is there gets filled in.
- **Ship outlines for `testing.md` and `security.md`.** Two more files with questions that may stay open. The template for a rule file is installed already, for the day a rule is needed (ADR-0005).
- **A section that lists the skills.** The row of a rule says when it applies, so the skill belongs in that row. A second list would say it twice.
- **Let the installer fill in the commands.** It would have to guess them, and a wrong command that looks like a fact is worse than an open cell.

## Decision

We will ask in the template only for what an agent cannot read from the repository, and ship the rest finished:

- The commands are a table outside a code block, so `make constitution` names every cell nobody filled in. One row is the command that runs one test.
- `Traps` holds what the code does not show.
- Every rule is complete in its row, because off Claude Code no tool loads the rule files. The row names the skill that does the work.
- The row on secrets has no open part, so it stays when the open rows are deleted.
- The template links no file that the installer does not bring.

This is a MINOR change: an existing constitution belongs to the project and is not touched.

## Consequences

**Easier.** The first hour goes into what only the project knows. On Codex, which shows its model only the names of skills, a session learns when to use one.

**Harder.** A stack fact that matters and is not in the files, such as the version in production, has to be written into the first paragraph; no row asks for it.

**Trigger to revisit.** Adopters keep adding the same row by hand.
