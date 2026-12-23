# The workspace-graph hook: six repairs

## Fixed

- GitHub Copilot CLI runs the hooks in `.claude/settings.json` too, and there the hook never said anything: Copilot names the edited file in another field and reads the answer from another one. It now reads the edits of Copilot and of OpenAI Codex, a patch that touches several files included, and answers in the form each of them passes on to the model.
- The hook no longer takes a directory for the project because a `.git` file in it says so. An unpacked archive could carry such a file, and the archive's own `scripts/graph_tool.py` then ran after an edit in it. The hook now also asks `git worktree list`.
- A broken typed link in a file with a space in its name holds the turn like any other. Until now the turn ended without a word, and only `make lint` reported it.
- What the hook quotes from a file is short: at most 120 characters of a token and 40 lines. A single line of a Markdown file could put 20,000 characters into the agent's context. The message also says that the quoted text comes from the file and not from the user.
- The hook does not follow a symbolic link in the place of its directory in the temporary directory. On a machine where that directory is shared, such a link made it delete files older than two days somewhere else.
- A hook that is registered while its file is missing — declined in `.starter-kit-declined`, or deleted — no longer hands an error to the model after every edit. New installs register the two commands with `|| true` at the end. The installer does not change your `.claude/settings.json`: add it there yourself if you want it. You get the other repairs by copying the hook and the scripts, upgrade step 2.

## Changed

- The kit's README says how to keep hooks out of a CI job in which Claude Code reviews pull requests: `--settings '{"disableAllHooks": true}'`. `WORKSPACE_GRAPH_HOOK=off` is not enough there.
