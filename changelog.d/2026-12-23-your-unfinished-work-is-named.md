# Your unfinished work is named

## Added

- A first install names the files that had changes nobody committed before it ran. `git add -A` afterwards took them into the commit of the install. `INSTALLING.md` now looks for such work before it makes the branch.

## Changed

- The lint workflow also runs on a push to a default branch called `master`. An install you already have keeps its workflow; to change it, add `master` to `branches:` in `.github/workflows/lint.yml`.
