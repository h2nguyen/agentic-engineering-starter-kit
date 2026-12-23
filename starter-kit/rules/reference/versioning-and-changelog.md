# Versioning and changelog — releasing

The on-demand companion to the versioning-and-changelog rule: a sample fragment,
why the changelog is written as fragments, and everything about cutting a
release. It is **not** loaded into every session. Nothing here adds to the rule
or relaxes it.

## A fragment that touches two categories

```markdown
# Ledger export

## Added

- `/api/export` endpoint for CSV extraction of the account ledger (#1234).

## Fixed

- Retry loop no longer swallows the timeout error (#1235).
```

## Why fragments

A conventional changelog re-emits all six category headings on every release,
so two PRs adding an `### Added` bullet insert at the same line and always
conflict — see the shared-registries rule for why this is a file-shape problem
rather than a git-skill problem.

## Releasing

```bash
./scripts/python.sh scripts/registry_tool.py release --registry changelog --version X.Y.Z
```

It renders the current fragments as a dated section and deletes the ones it
consumed. Released sections are immutable; errata go into a new fragment, under
`Fixed`. Consuming the *files* is what makes a release safe to run while other
branches are open: a branch that added a bullet in parallel still holds its own
file, so its bullet is in the next release; a copy a union merge leaves in the
released section fails the drift check, which names the line to delete.
`release` refuses to run on a changelog with such damage.

A project without version numbers passes the date as one, `--version 2026-08-29`,
whenever the readers of `CHANGELOG.md` should see what is new. A second one on
the same day is `2026-08-29.2`.

## Release checklist (generic shape — adapt to your pipeline)

1. Decide the bump level from the fragments in `changelog.d/` + declared commit intents.
2. Promote the fragments with the command above. Where the changelog ends with a
   link for each version, add the new one and let `[Unreleased]` start at it: the
   command leaves those lines to you and says so.
3. Bump the version literal(s) in one commit; tag on merge.
4. Build/publish from the tag.
5. Verify the deployed version reports the new number.
