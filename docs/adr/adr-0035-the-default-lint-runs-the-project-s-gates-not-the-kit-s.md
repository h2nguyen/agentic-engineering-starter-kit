# The default lint runs the project's gates, not the kit's own suites

## Status

Accepted

**Related:** ADR-0002, ADR-0008, ADR-0010

## Context

The Makefile the kit installs chained `registry-test` into `make lint`: the unit tests and the five acceptance suites of the kit's own tools. No decision record says why. They came with the registry layer, as part of the lint that shows the gates work.

Measured on a fresh install on Claude Code, on one machine:

| `make lint` | Time | Output |
|---|---|---|
| With the suites | 18.8 s | 262 lines, 18,490 characters |
| Without them | 0.3 s | 12 lines, 742 characters |

An agent runs this command before every pull request, and reads what it prints. The five gates look at the project: its changelog, its identifiers, its links. The suites look at the kit's scripts, which change only when someone upgrades the kit or edits one of them.

Options:

- **Leave them in.** Every run proves again that the gates work, also after the Python of the CI machine changed. The price is the table above, at every run.
- **Leave them in, and print less.** It saves the reading and not the time.
- **Run them as a second step of the CI workflow.** The workflow calls one aggregate target on purpose, so that a new check needs one edit and not two.
- **Take them out, and name the moments when they are due.** A script that somebody edited and did not test is then found later.

## Decision

The installed `lint` target will run the five gates and the project's own tests. `registry-test` stays a target. The installer, `INSTALLING.md` and the upgrade steps say to run it once after the install and after an upgrade, and its comment in `registry.mk` adds: after a change to one of the kit's scripts.

## Consequences

**Easier.** The check an agent is told to run before every pull request answers at once, and what it prints is about the project.

**Harder.** The proof that the gates work on a machine is now a command somebody has to run. A project that edits the kit's scripts, or wants the proof in CI, puts `registry-test` on its own `lint:` line.

**Not breaking (ADR-0008).** No repository that passed can fail through this, and an existing Makefile is not changed. Upgrade step 4 shows the difference.
