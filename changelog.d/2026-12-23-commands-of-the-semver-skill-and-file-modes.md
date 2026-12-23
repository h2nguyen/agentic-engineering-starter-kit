# Commands of the semver skill, and file modes

## Fixed

- The `semver` skill says where its commands run: its script's path is relative to the skill's directory, and from the project's root the commands failed. You get this by upgrade step 2.
- Every installed file that starts with `#!` is executable, and none has a blank at the end of a line. Two of the usual pre-commit hooks stopped the commit of a fresh install.
