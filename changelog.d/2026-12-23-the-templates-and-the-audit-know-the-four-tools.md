# The templates and the audit know the four tools

## Fixed

- The skill template and the agent template say where Claude Code, Codex, Cursor and GitHub Copilot load the finished file from. Saved anywhere else it is loaded by nothing, and no message says so. To refresh the templates see upgrade step 2.
- The workspace audit looks for the instruction files, rules, skills, subagents and hooks of all four tools; it knew Claude Code's places only. It takes its mode from what you asked for. On the other tools the placeholder it read it from was never filled in, and it always ran the short mode.
