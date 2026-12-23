# The suites do not read the developer's git settings

## Fixed

- The suites the kit installs (`make registry-test`; up to 5.0.0 `make lint` ran them too) pass whatever the developer's own git configuration says. `merge.conflictStyle = zdiff3` or `diff3` made the merge suite report a "SILENT corruption" that was none, `core.autocrlf = true` failed one of its controls, and a global `core.hooksPath` could refuse the commits the suites make.
