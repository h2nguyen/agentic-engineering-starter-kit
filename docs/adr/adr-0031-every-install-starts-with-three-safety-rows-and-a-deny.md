# Every install starts with three safety rows and a deny list

## Status

Accepted

**Related:** ADR-0002, ADR-0006, ADR-0008, ADR-0015, ADR-0029

## Context

A project installed by the kit told its agent nothing about secrets, about steps that cannot be undone, or about text written by strangers. The constitution template of 5.0.0 had one row for security, a placeholder that setup fills in or deletes. The new template (ADR-0029) has one line on secrets instead, and nothing on the other two. The installed `.claude/settings.json` registered a hook and set no permissions.

What was run for this record, in a fresh install with made-up values, against a local stand-in for the model:

| Tool | `.env` and `.env.production` |
|---|---|
| Claude Code 2.1.357 | The Read tool and `cat` return the values, without a question, in manual and in auto mode |
| Codex 0.180.0 | `cat` prints them in its default sandbox |
| GitHub Copilot CLI 1.0.129 | Its file viewer and `cat` print them. It does not read the deny list in `.claude/settings.json` |
| Cursor | Not run: there is no Cursor here |

The kit adds a default on day 1 only when waiting for a signal means waiting for one that never comes. That is so here. A secret that went into a session leaves no trace in the repository, and no gate turns red. After a `git clean` or a forced push there is a signal, but the work is gone.

Lists that were weighed for Claude Code, each tried with its Read tool:

| Deny list | Still readable | Blocked by mistake |
|---|---|---|
| `./.env`, `./.env.*`, `./secrets/**` (the vendor's example) | – | `.env.example`, and source folders such as `src/secrets/` |
| `.env`, `.env.local`, `.env.*.local`, `secrets/**` | `.env.production`, `.env.development` | source folders such as `src/secrets/` |
| `.env`, `.env.*`, with exceptions for `.env.example`, `.env.sample`, `.env.template` | `secrets/` | a committed `.env.development` with public values |

Other options:

- **`ask` rules for `CLAUDE.md` and `.claude/`.** In a run without a person every edit there is refused, and setup, upgrade and the audit edit exactly those files. The rule stops the edit tool, which shows a diff, while `sed -i` on `CLAUDE.md` still runs. And a changed constitution does give a signal: it is in the diff and in the pull request.
- **An `allow` list for the kit's own commands.** Claude Code ignores it until a person has trusted the folder, and warns about it in every run until then. A missing permission reports itself, and one answer stores it. `Bash(make graph-impact *)` also let `make graph-impact NODE=… deploy` run without a question.
- **Deny rules for destructive commands.** Manual mode asked before `git push --force`, `git reset --hard` and `git clean -fd`. Auto mode blocks them by default, its documentation says. A deny rule would also refuse the one time the user asks for it.
- **A file for each of the other tools.** A `.codex/config.toml` in the repository replaced the read-only sandbox that the user had chosen with a writable one. For Cursor and Copilot no such file could be tried.
- **A line in the working principles.** On three of four tools a rule file is read only when the agent opens it.

## Decision

We will ship three rows in the constitution template, for all four tools, and one deny list in `settings.json.template`, for Claude Code.

- The rows are **Secrets**, **Ask first** and **Text from outside**. Each is complete by itself and has no placeholder. The first takes the place of the line that ADR-0029 brought. A security rule of the project's own is a row of its own.
- The deny list covers `.env` and `.env.*` in every folder, except `.env.example`, `.env.sample` and `.env.template`. A production file that can be read by mistake costs more than a refusal, which says why and is lifted by one line.
- Where `.claude/settings.json` exists, the installer does not edit it. It prints the rules to add. On the other tools it says that the list was left out.
- For every tool, the installer names `.env` files that git does not ignore.
- No text of the kit calls the list a boundary. The guide says what gets past it (§ 3.7).

This is a MINOR change.

## Consequences

**Easier.** The usual mistake, opening `.env` to see what is in it, is stopped on Claude Code, and on every tool the agent has been told. In auto mode, Claude Code's documentation says, the check that decides about risky steps reads the constitution too.

**Harder.** The constitution is about 110 words longer in every session. A project that commits `.env.development` with public values has to add an exception.

**Existing installs** keep their files. A re-run of the installer prints the deny rules, and the rows can be copied from the template.

**Trigger to revisit.** Another tool reads a deny list from the repository that does not replace the user's own settings: then it gets one too.
