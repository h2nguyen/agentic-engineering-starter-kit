# Files git ignores are named

## Fixed

- The installer names installed files that the project's `.gitignore` hides, with the line that hides them. `*.d`, a usual line in C and C++ projects, hid `changelog.d/` and the knowledge base's fragments: entries stayed on one machine, and a fresh clone failed the drift gate.
