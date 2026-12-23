# The installer knows every place of a workspace

## Fixed

- A first install now also stops where the project's own instructions, skills or reviewers are in `.claude/CLAUDE.md`, `.claude/AGENTS.md`, `AGENTS.override.md`, `GEMINI.md`, `.cursor/skills`, `.cursor/agents`, `.cursor/commands`, `.github/skills`, `.github/agents`, `.github/prompts`, `.codex/skills` or `.codex/agents`. Before, it installed beside them without a word. A repository that has the kit is never stopped, so no upgrade is affected.
- With `--tool claude --alongside-existing`, a project that keeps its constitution in `.claude/CLAUDE.md` no longer gets a second one at the root, which Claude Code would load beside it. `make constitution` reads the file where it is. You get the check by upgrade step 2.
