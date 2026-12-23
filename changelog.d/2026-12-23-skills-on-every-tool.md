# Skills on every tool

## Added

- Installs for Codex and other `AGENTS.md` tools, Cursor and GitHub Copilot get the kit's skills, in `.agents/skills/`, which these tools load themselves: `prompt-enhancer`, `semver`, `registry-entry` and `registry-conflict-triage`, and with `--with-meta` also `ai-engineering-workspace-audit` and `workspace-graph`. Until now only Claude Code got them. On an existing install, upgrade step 1 adds them; list a path in `.starter-kit-declined` to keep one out. ADR-0027 records the decision.
- `registry_tool.py init` declares `.agents/skills/` to the typed-link gate where that directory exists, so a first install checks the links in those skills. An existing `registries.json` is not changed, and upgrade step 4 gives the entry to add.

## Changed

- The first install stops at skills of your own in `.agents/skills/`, as it does for the other places a workspace can be.

## Fixed

- The description of the `workspace-graph` skill fits the 1,024 characters the Agent Skills format allows. GitHub Copilot drops a skill with a longer one without a message.
