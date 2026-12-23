# Versioning & Changelog Rules

Semantic Versioning 2.0.0 + Keep a Changelog. Project-agnostic defaults; adapt
component names and file locations to the project. A sample fragment, how to cut
a release and the release checklist are in
`docs/rule-reference/versioning-and-changelog.md`, read on demand.

**Related:** RULE:shared-registries

## Versioning (SemVer 2.0.0)

| Level | Triggered by | Reset |
|---|---|---|
| **MAJOR** (`X.y.z`) | backward-**incompatible** API change | `X+=1, Y:=0, Z:=0` |
| **MINOR** (`x.Y.z`) | backward-compatible **new functionality** | `Y+=1, Z:=0` |
| **PATCH** (`x.y.Z`) | backward-compatible **bug fixes only** | `Z+=1` |

- **New functionality is MINOR, never PATCH.** A new endpoint, setting, page,
  command, or optional parameter is MINOR — this is the single most common
  misclassification.
- **0.y.z carve-out:** while the major version is 0, breaking changes are
  permitted in MINOR; PATCH must still stay bug-fix-only. From 1.0.0 on,
  breaking changes require MAJOR.
- **Releases are immutable.** Never re-tag or edit a released version, its section
  in the changelog included: a correction is a new entry, under `Fixed`. One
  exception: a copy that a merge left there; the drift check says when to delete
  it. A misversioned release is recovered by shipping the *next* version at the
  correct level and noting the misclassification there.
- **Declare intent, don't infer it.** Use Conventional Commits in commit
  subjects / PR titles (`fix:` → PATCH, `feat:` → MINOR, `feat!:` or a
  `BREAKING CHANGE:` footer → MAJOR) so tooling can verify the announced bump
  against the diff instead of guessing.

```text
// WRONG — new endpoint shipped as a patch
feat: add /api/export endpoint        → v1.4.1

// CORRECT — new functionality bumps MINOR
feat: add /api/export endpoint        → v1.5.0
```

## Changelog (Keep a Changelog)

- One `CHANGELOG.md` per released component: an `[Unreleased]` section on top,
  then one section per released version.
- **Every PR with a user-observable change adds its changelog entry in the same
  PR.** The author of the change is the only one who knows what to write.
- **One fragment file per change, in `changelog.d/`.** A PR adds a single file
  describing everything it changed and leaves `CHANGELOG.md` alone: the release
  writes the entries into it. Where `registries.json` has no
  `"assemble": "at-release"`, the PR also runs `make registry-generate`, which
  keeps them under `[Unreleased]`. Nobody edits that section by hand.

  ```bash
  ./scripts/python.sh scripts/registry_tool.py new --registry changelog \
    --title "Ledger export"
  ```
- Each bullet sits under exactly one of the six categories: **Added / Changed /
  Deprecated / Removed / Fixed / Security** — a `## ` heading inside the
  fragment. One change may touch several; that is one file, not several.
- A bullet that breaks something for its reader opens with `**Breaking:**`, under
  the category it belongs to. Whoever cuts the release picks its level from these.
- One bullet per logical change (not per commit), ticket linked, written for
  the operator who reads it after a deploy — never pasted commit messages.
- Internal refactors, test-only changes, and formatting sweeps need no bullet —
  when in doubt, add one anyway; an extra `Changed` line is cheaper than an
  unrecorded behaviour shift.

## Litmus tests

- *"Does this PR change what a user or operator observes?"* → it needs a
  changelog bullet.
- *"Is anything in this diff new functionality?"* → the next release is at
  least MINOR.
- *"Would `git diff` on a released changelog section ever be non-empty?"* → only
  where it deletes a copy that a merge left there; released sections are immutable.
