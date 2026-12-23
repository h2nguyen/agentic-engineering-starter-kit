# The coverage gate reads the lint line as make does

## Fixed

- `check-ci-lint-coverage.sh` no longer takes help text for sub-targets (`lint: fmt vet ## Run all linters`), and reads prerequisites that go on after a backslash. It asked for CI steps named `##` and `\`, and did not see a sub-target on the second line.
