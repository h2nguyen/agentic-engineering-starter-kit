# A changelog can be assembled at the release

## Status

Accepted

**Related:** ADR-0002, ADR-0008, RULE:shared-registries, SCRIPT:registry_tool.py

## Context

ADR-0002 expects that two branches with an entry each merge with zero conflicts. That holds where git merges on a machine: the entries are files of their own, and `merge=union` keeps both sides of the file assembled from them.

A hosting platform decides by itself whether a pull request can be merged. GitHub does so without `merge=union`: GitHub Support has said so, an open request asks for it, and reports from 2026 say it still holds. Two open pull requests with an entry under the same heading therefore conflict in `CHANGELOG.md` as soon as the first one is merged. With five open at once, four need the default branch merged into them, one after the other. Several agents at work in parallel is the case the layer was built for.

We reproduced the conflict with git and the attribute switched off, not on GitHub.

Options:

- **Document the merge that resolves it, and nothing else.** True for everybody, but the work comes back with every pull request.
- **Let the drift gate accept a file that lags behind.** The gate then also passes what a merge has lost, and nobody can tell the two apart.
- **Hidden lines between the entries, so that two rarely meet.** They only make the conflict rarer, and they fill the file.
- **Never assemble on a branch.** That is how other changelog tools with one file per change work. In a project that never cuts a release, nothing would then ever assemble the entries.

## Decision

A changelog in `registries.json` can say `"assemble": "at-release"`. Its generated region then holds one line that says where the entries wait, the same in every branch, and `registry_tool.py release` writes them into the new version's section. A pull request carries its fragment and leaves the changelog alone.

The default stays as it was. The reference of the shared-registries rule and the `registry-conflict-triage` skill name the merge first, then the setting. Whoever installs the kit is asked where the project is on GitHub and cuts releases.

## Consequences

**Easier.** With the setting, no two pull requests change the changelog, on any platform.

**Harder.** Between two releases a reader has to open `changelog.d/` to see what is new.

**Not covered.** The knowledge base has no release that would assemble it. Two open pull requests with an entry there still need the merge.

**Open.** Whether new installs should start with the setting. That changes what ADR-0002 decided for everybody, so it is a decision of its own.
