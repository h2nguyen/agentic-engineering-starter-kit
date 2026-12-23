# The installer brings its skills to every tool

## Status

Accepted

**Related:** ADR-0001, ADR-0002, ADR-0008, ADR-0018, SCRIPT:graph_tool.py, SCRIPT:registry_tool.py

## Context

The installer gave its skills to Claude Code only. On the other three tools it said that nothing there loads a skill by itself, and the guide said the same. That was true when it was written. Since then the skill directory with a `SKILL.md` has become an open format, Agent Skills, and the other tools load it themselves.

What was run for this record, against a local stand-in for the model that logs every request, in a project installed by this kit:

| Tool | Loads skills from | Seen |
|---|---|---|
| Codex 0.180.0 | `.agents/skills/` | Lists all six skills of the kit. It shows its model the names and the paths, not the descriptions |
| GitHub Copilot CLI 1.0.129 | `.agents/skills/`, `.github/skills/`, `.claude/skills/` | Lists all six with their descriptions. A skill whose description has 1,025 characters is dropped without a word; one with 1,024 is listed |
| Cursor | `.agents/skills/`, `.cursor/skills/` | From its documentation. Not run: there is no Cursor here |
| Claude Code | `.claude/skills/` | Its documentation names no other project directory, and says that nothing under `.agents/` is read |

One of the kit's own skills, `workspace-graph`, had a description of 1,054 characters, over the format's limit of 1,024. Claude Code cuts longer ones and never complained.

Options for where they go:

- **Leave it.** Three of four tools go without the registry skills, which exist because the registry layer is installed on all four.
- **Each tool's own directory** (`.github/skills/`, `.cursor/skills/`). Three copies of one file in a repository that serves two tools.
- **`.agents/skills/` for everything but Claude Code.** One directory all three load.
- **`.agents/skills/` for all, with links from `.claude/skills/`.** One copy, but a link in a Windows checkout is a text file unless git was set up for it, and a skill that is a text file loads nowhere.

A second question is the typed-link gate. It reads skills in `.claude/skills/`. Were `.agents/skills/` added to its defaults, it would start to judge skills a team already has there, and a line that only looks like a typed link would turn a green lint red. By ADR-0008 that is a MAJOR change.

## Decision

We will install the skills for every tool: in `.claude/skills/` on Claude Code, in `.agents/skills/` on the other three.

- On day 1 these are `prompt-enhancer`, `semver`, `registry-entry` and `registry-conflict-triage`; with `--with-meta` also `ai-engineering-workspace-audit` and `workspace-graph`.
- What is about Claude Code alone stays there, and the installer says so: the `rule-load-check` skill, the workspace-graph hook, the `agent-coach` subagent and the audit command.
- A first install that finds a skill of the project's own in `.agents/skills/` stops, as it does for the other places (ADR-0025).
- `registry_tool.py init` declares `.agents/skills/` to the typed-link gate, in the `registries.json` it writes, where that directory exists. The gate's defaults do not change. An existing install adds the entry by hand if it wants it.
- A shipped skill's description stays within 1,024 characters, and the installer suite checks it.

This is a MINOR change.

## Consequences

**Easier.** The same day-1 skills on every tool. A project that serves several of the three needs one copy.

**Harder.** Claude Code and another tool in one project still means two directories, because no directory is read by all four. Codex decides by a skill's name alone, so the constitution names the skill where the rule it serves stands.

**Existing installs.** A re-run of the installer adds the skills on the three tools. Whoever does not want one lists it in `.starter-kit-declined` (ADR-0014).

**At the next MAJOR** the gate's defaults take `.agents/skills/*/SKILL.md`, and `init` stops writing the entry.

**Trigger to revisit.** Claude Code reads `.agents/skills/`: then one directory serves all four, and the case for two is gone.
