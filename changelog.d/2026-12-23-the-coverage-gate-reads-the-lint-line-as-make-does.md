# The coverage gate reads the lint line as make does

## Fixed

- `check-ci-lint-coverage.sh` no longer takes help text for sub-targets (`lint: fmt vet ## Run all linters`), and reads prerequisites that go on after a backslash. It asked for CI steps named `##` and `\`, and did not see a sub-target on the second line. A variable on the line, `lint: $(CHECKS)`, is read as the targets it stands for. An allowlist entry that named the variable or the `\` still exempts what stood behind it.
- The gate says what it does not judge, as a `NOTE` that fails nothing: a target on a further `lint:` line that no workflow runs, also where the first line names none, and a `.ci-lint-coverage-allowlist` it cannot compare because the checkout has no `origin/HEAD` and no `origin/main`.
