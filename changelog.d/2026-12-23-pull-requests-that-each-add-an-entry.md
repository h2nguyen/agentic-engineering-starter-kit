# Pull requests that each add an entry

## Added

- `"assemble": "at-release"` for a changelog in `registries.json`: `CHANGELOG.md`
  says where the entries wait, and `registry_tool.py release` writes them into the
  new version. A pull request then carries its entry file and leaves
  `CHANGELOG.md` alone, so two of them cannot conflict in it. It suits a project
  on GitHub that cuts releases (ADR-0039). Without the setting nothing changes. You
  get it by upgrade step 2.

## Fixed

- The kit promised that two branches with an entry each merge without a conflict.
  That holds where git merges on a machine. GitHub decides without `merge=union`
  whether a pull request can be merged, so there the second of two open pull
  requests conflicts in `CHANGELOG.md` once the first is merged. No entry is lost.
  The documents now say so, and the `registry-conflict-triage` skill has the way
  out: merge the default branch into yours, run `make registry-generate`, push.
