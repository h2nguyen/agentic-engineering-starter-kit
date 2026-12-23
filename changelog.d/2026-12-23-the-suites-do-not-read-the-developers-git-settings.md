# The suites do not read the developer's git settings

## Fixed

- The suites the kit installs, which `make lint` runs in a fresh install, pass whatever the developer's own git configuration says. `merge.conflictStyle = zdiff3` or `diff3` made the merge suite report a "SILENT corruption" that was none, `core.autocrlf = true` failed one of its controls, and a global `core.hooksPath` could refuse the commits the suites make.
