# The installer says which tool name is Codex

## Changed

- Asked for a tool, or given a name it does not know, the installer lists the four names with what each stands for: `agents` is OpenAI Codex and every other tool that reads `AGENTS.md`. The README and `INSTALLING.md` say so too.

## Fixed

- No refusal prints a command with `claude|agents|cursor|copilot` in it any more. Pasted into a shell, that is a pipe, and it installed for the first name into the directory the shell was in.
- The installer refuses to install into `starter-kit/` itself. Run from inside it, `./bootstrap.sh --tool claude` put a constitution and the gates among the templates.
