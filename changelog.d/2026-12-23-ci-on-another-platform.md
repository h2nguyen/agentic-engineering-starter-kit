# CI on another platform

## Added

- The kit's README has a section "CI on another platform": what a job on GitLab, Bitbucket, Azure, Jenkins or CircleCI has to do, with an example for GitLab.

## Fixed

- The installer leaves `.github/workflows/lint.yml` out where another platform runs the project's CI, and names the file that gets a job for `make lint`. It used to install the workflow there, where nothing reads it, and the coverage gate called that coverage.
- `check-ci-lint-coverage.sh` says that it reads GitHub's workflows only, and names a `.gitlab-ci.yml` or another platform's file it did not read. Beside such a file it skips where no push, pull request or merge queue starts a GitHub workflow: the kit's weekly workflows are no CI. You get this by upgrade step 2. If your CI is not GitHub's and `.github/workflows/lint.yml` is there, delete it, list it in `.starter-kit-declined`, and add the job.
