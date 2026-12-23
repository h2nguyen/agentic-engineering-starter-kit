# The shape check of the knowledge base reads entries only

## Fixed

- `make kb-shape` no longer takes a `## ` line inside a code block of an entry for a malformed entry heading, nor a heading of your own above or below the generated region, "How to use this file" for example. A malformed heading among the entries fails as before.
- On the Bash of macOS (3.2) the check stopped with `toks[@]: unbound variable` at an entry whose `**Related:**` line was still empty.
