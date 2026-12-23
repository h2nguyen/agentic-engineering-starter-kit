# A shallow clone says so

## Fixed

- `make agent-feedback` in a shallow clone says that older commits were not read, and how to fetch them. It used to report fewer points and nothing else. You get this by upgrade step 2.
- Where a kit cloned with `--depth 1` does not have the commit that an install records, `kit-status.sh` names the command that brings it. `git fetch --tags`, which it named, brings a released commit only.
