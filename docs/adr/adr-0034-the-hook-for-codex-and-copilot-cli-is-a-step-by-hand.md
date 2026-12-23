# The hook for Codex and Copilot CLI is a step by hand

## Status

Accepted

**Related:** ADR-0006, ADR-0027, SCRIPT:graph_tool.py

## Context

ADR-0006 gave the workspace-graph hook to Claude Code, and said that another tool gets one when its hook format is verified. For two tools this is now the case. The kit's hook file, unchanged, was run in both, against a stand-in for the model that logs every request:

| Tool | Registered in | Seen |
|---|---|---|
| Codex 0.180.0 | `.codex/hooks.json` | The note reaches the model after a patch, also from a subdirectory and in a linked worktree. A deleted rule holds the turn once. In a trusted project whose hook nobody had reviewed, `codex exec` skipped the hook, and its output did not say so. With the hook registered and the script missing, the turn never ended: 915 requests to the model in 90 seconds |
| GitHub Copilot CLI 1.0.129 | `.github/hooks/*.json` | The note reaches the model after an edit and after a patch. A rename through the shell holds the turn once. In a folder that is not trusted the hook does not run |
| Cursor | `.cursor/hooks.json` | Not run: there is no Cursor here |

Options:

- **Install it for both.** A second place for the script and two more registration files to install, compare and upgrade. `--tool agents` stands for every tool that reads `AGENTS.md`, so a project that never runs Codex would get a `.codex/` directory. In Codex the hook would be off for everybody who has not reviewed it, without a word.
- **Install it for Copilot only.** Smaller, but then two tools with a verified format are treated differently.
- **Say how to add it by hand.** Nothing new in an install. Whoever wants the hook copies one file and writes one.

ADR-0006 put the hook into the first install because the installer never changes a `settings.json` that exists: a later hook means manual work in every repository. That reason does not hold here. Both registration files are new files, and a re-run of the installer can add them later wherever they are missing. ADR-0006 also measured no difference between agents that worked with the hook and without it.

## Decision

We will not install the hook for Codex and Copilot CLI. `starter-kit/README.md` shows the command and the file, the installer's closing note points there, and the acceptance suite uses both as they stand in the README. Both registered commands end with `|| true`, so that a hook that cannot start holds no turn.

## Consequences

**Easier.** A team on Codex or Copilot CLI can have the hook. An install stays as small as it was.

**Harder.** Most people will not add it, and for them `make lint` is the first to say that a link broke. `kit-status.sh` does not list the copied script, so the README says to copy it again with an upgrade.

**Trigger to revisit.** A project reports that the note changed what an agent did, on any tool, or Codex runs a project's hook without a review by each person. Then the installer writes both files where none exist, and puts the script where the README puts it.
