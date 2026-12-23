# Typed entries are named before they go

## Fixed

- An entry typed by hand into the generated part of `CHANGELOG.md` or of the knowledge base is no longer lost without a word. `make registry-drift` gave one advice for every difference, "regenerate", and regenerating deletes such an entry. It now names each line that is in no fragment, with its line number, and says how to keep it. `make registry-generate` prints the lines it deletes, and `registry_tool.py release` stops before it drops one.
- `make registry-drift` names lines it could not see before: a bullet that starts with `*` or `+`, and plain text in the generated part. They are a `NOTE`, and the gate still passes.
- For a file without the generated region the gate names `registry_tool.py adopt` first. Its old advice, to put the two marker lines "where the entries belong", deleted the entries when they were put around them.
