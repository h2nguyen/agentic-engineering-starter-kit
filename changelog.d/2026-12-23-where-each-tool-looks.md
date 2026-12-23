# Where each tool looks

## Fixed

- The installer no longer advises Cursor users to move the kit's rules to `.cursor/rules/*.mdc`. The installer, `upgrade-rules.sh` and `kit-status.sh` look for them only in `docs/agent-rules/`: after a move the next upgrade found none of them, and a re-run wrote a second copy of each.
- The guide's tool table says where the installer puts the kit's rules, where a rule of your own is loaded by path, and where Codex, Cursor and GitHub Copilot keep subagents and hooks. It named directories the installer never writes to, and called subagents and hooks things only Claude Code has.
