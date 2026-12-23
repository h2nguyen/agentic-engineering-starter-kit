# A reviewer where Cursor or Copilot loads it

## Fixed

- On Codex, Cursor and GitHub Copilot the link gate finds a reviewer agent in `.cursor/agents/` or `.github/agents/`. A skill that hands its work to one failed `make lint` with "resolves to nothing". An existing install gets this with the entry for `registries.json` in upgrade step 4.
- The installer's note on these tools says that it adds the hook for Claude Code only. It used to say that the hook is Claude Code's, and two lines later how to add it to Codex and Copilot CLI.
