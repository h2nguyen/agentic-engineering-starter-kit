# Feedback wrapped over several lines keeps its reason

## Fixed

- `make agent-feedback` reads an `Agent-Feedback:` point to the end of its paragraph. Commit messages are wrapped at about 72 columns, and the report kept the first line only: what went wrong, without the why. A list item, a quote, a heading, a table, a code block, a trailer such as `Co-authored-by:` or `BREAKING CHANGE:`, a line like `Fixes #12` and the one that `git cherry-pick -x` adds are not taken into the point.
