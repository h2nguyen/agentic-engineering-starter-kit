# The executable bit is recorded

## Fixed

- Where `core.fileMode` is false, usual on Windows, the installer gives the `git add --chmod=+x` command for the scripts it installed. Committed without it, `make lint` failed in CI with "Permission denied".
