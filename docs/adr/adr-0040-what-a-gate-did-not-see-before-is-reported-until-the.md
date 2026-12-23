# What a gate did not see before is reported until the next MAJOR

## Status

Accepted. It applies ADR-0008 to the gates that are there already.

## Context

The review after 5.0.0 found cases that a gate of the default lint target overlooks: a target on a second `lint:` line, an entry that no fragment holds, a makefile with another name. A gate that sees them from now on can fail a project that was green, and ADR-0008 calls that a MAJOR release.

- **Fail at once.** The release is MAJOR for cases that few projects have, and every adopter reads an upgrade that does not concern them.
- **Leave the gap.** The gate stays quiet about something it could see. That is what this kit warns about.
- **Report it and exit as before.** The project keeps its green lint, and whoever reads the output knows what to mend. In a CI log few people do.

## Decision

We will let a gate that learns to see something it overlooked print it as a `NOTE` and keep its exit status, in every release that is not MAJOR. At the next MAJOR release each row of this table becomes a failure, or its record says why the note stays.

| Where | What is only reported |
|---|---|
| `check-ci-lint-coverage.sh` | What it finds in a makefile that is not called `Makefile` |
| | A target that no workflow runs, on a further `lint:` line or behind an exempted variable |
| | An allowlist it cannot compare, because the checkout has no `origin/HEAD` and no `origin/main` |
| | A gate that `lint` never runs, where the project has no workflow: it says `SKIP` |
| `registry_tool.py generate --check` | A line in the generated region that no fragment holds |
| `registry_tool.py check` | A fragment in a subdirectory, which the generator never reads |
| `check-kb-shape.sh` | An entry outside the generated region |
| `graph_tool.py check` | A dangling token on a further line of a `Related:` list |
| `bootstrap.sh` | A target that is not the top of its git repository: a warning, and no stop |

One thing outside the gates waits with them. `pytest`, started at the root of a project, runs the kit's own tests in `scripts/tests/`. Hiding them ends a project's run that has no test of its own with "no tests ran" and exit status 5, so until then the kit's README says how to leave them out.

Two records have a step of their own for that release: ADR-0009 chains `make constitution`, and ADR-0027 adds `.agents/skills/` to what the link gate reads.

## Consequences

**Easier.** An upgrade within a major version keeps a green lint green, and whoever cuts the next MAJOR has the list.

**Harder.** Until then these findings gate nothing. A note that a later change adds is not in this table; `grep -rn "NOTE:" starter-kit/scripts` finds it.

**Trigger to revisit.** The next MAJOR release.

**Related:** ADR-0008, ADR-0009, ADR-0027
