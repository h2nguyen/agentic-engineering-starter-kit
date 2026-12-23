# The shape check of the knowledge base reads entries only

## Fixed

- `make kb-shape` no longer takes a `## ` or `**Related:**` line inside a code block for part of an entry, nor a heading of your own above or below the generated region, "How to use this file" for example. A malformed heading among the entries fails as before.
- A sample entry in your own text around the generated region, in a code block or an HTML comment, is no entry to `make kb-shape` either. `adopt` leaves such a sample where it is, and the check then asked for its missing fields.
- On the Bash of macOS (3.2) the check stopped with `toks[@]: unbound variable` at an entry whose `**Related:**` line was still empty.
