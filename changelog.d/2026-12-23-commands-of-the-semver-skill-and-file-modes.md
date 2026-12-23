# Commands of the semver skill, and file modes

## Fixed

- The `semver` skill says where its commands run: its script's path is relative to the skill's directory, and from the project's root the commands failed. You get this by upgrade step 2.
- In a fresh install every file that starts with `#!` is executable, and none has a blank at the end of a line. Two of the usual pre-commit hooks stopped the commit of one. In an existing install a file you copy over keeps its mode: where such a hook stops you, `chmod +x` each file it names (`scripts/tests/test_*.py` and, on Claude Code, `.claude/skills/semver/scripts/semver_tool.py`).
