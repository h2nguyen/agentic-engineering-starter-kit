# A reviewer where Cursor or Copilot loads it

## Fixed

- On Codex, Cursor and GitHub Copilot the link gate finds a reviewer agent in `.cursor/agents/` or `.github/agents/`. A skill that hands its work to one failed `make lint` with "resolves to nothing". An existing install gets this with the entry for `registries.json` in upgrade step 4.
