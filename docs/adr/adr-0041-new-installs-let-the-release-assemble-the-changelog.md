# New installs let the release assemble the changelog

## Status

Accepted. Supersedes two sentences of ADR-0039: "The default stays as it was", and the one that asks whoever installs the kit. For the changelog it also supersedes what ADR-0002 made the default for everybody, a file assembled with every change.

**Related:** ADR-0002, ADR-0008, ADR-0039, RULE:shared-registries, RULE:versioning-and-changelog, SCRIPT:registry_tool.py

## Context

ADR-0039 added `"assemble": "at-release"` and left open whether new installs should start with it.

GitHub decides without `merge=union` whether a pull request can be merged. With a changelog assembled on every branch, of two open pull requests with an entry the second one conflicts there. Several agents at work in parallel is the case this layer was built for. The remedy, merging the default branch and generating again, comes back with every pull request.

Options:

- **Leave it, and ask at the install.** The question comes before anybody has seen the conflict, and an install that nobody attends does not ask it.
- **Assemble at the release for everybody, also where the kit is installed already.** Then an upgrade changes a file of the project's own and what its readers find in `CHANGELOG.md`.
- **Assemble at the release for new installs.** A project that never releases gets nothing into `CHANGELOG.md` until it does something for it.

## Decision

We will let `registry_tool.py init` declare the changelog with `"assemble": "at-release"`, and the installer's `CHANGELOG.md` starts in that form, on every platform and for all four tools. A changelog that was kept by hand is adopted into it.

`init` reads what is there first: a `CHANGELOG.md` that holds its assembled entries already is declared without the setting. An existing `registries.json` stays untouched, and a registry without the field means what it meant.

A project without releases has two ways, and the install names both: a release named by date, or the line taken out.

## Consequences

**Easier.** No two pull requests change the changelog of a new project, on any platform. A pull request shows its entry once, not twice.

**Harder.** Between two releases a reader has to open `changelog.d/` to see what is new. A project that neither releases nor takes the line out has a `CHANGELOG.md` that never says anything.

**Two kinds of install.** The rules, skills, references and the two files in the project that explain the changelog hold for both, and name the setting where it makes a difference. Existing installs, this repository's own changelog among them, keep what their `registries.json` says.

**Not covered.** The knowledge base is still assembled with every change, because it has no release. Two open pull requests with an entry there still conflict on GitHub.
