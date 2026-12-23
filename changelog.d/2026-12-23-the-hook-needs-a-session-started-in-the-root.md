# The hook needs a session started in the root

## Fixed

- The kit's README says where Claude Code has to be started for the workspace-graph hook to run: in the repository's root. A session started in a subfolder does not read the root's `.claude/settings.json`.
