# Agent Instructions — Agentic Engineering Starter Kit

This repository is a kit that gets **installed into other repositories**. It
gives a project a constitution, rule files, a debugging knowledge base, a
changelog and decision-record layout, and the lint gates that keep them true,
for Claude Code, `AGENTS.md`-convention tools, Cursor and GitHub Copilot.

You are here for one of three jobs. Work out which before you do anything.

| You were asked to | Go to |
|---|---|
| Set up, install or add this kit in someone's project | [Installing the kit into a project](#installing-the-kit-into-a-project) |
| Move a project to a newer version of the kit | [`starter-kit/README.md` § Upgrading an existing install](starter-kit/README.md#upgrading-an-existing-install) |
| Fix, change or extend the kit itself | [Changing the kit](#changing-the-kit) |

If you were only asked a question about the kit, answer it from
[`README.md`](README.md) and [`AGENTIC-ENGINEERING-GUIDE.md`](AGENTIC-ENGINEERING-GUIDE.md)
and change nothing.

## Installing the kit into a project

The target is the user's project. Name its path explicitly in every command
that writes to it (`--target`, `git -C`, `make -C`). Before writing anything,
follow [the installation instructions](INSTALLING.md).

## Changing the kit

Read [`CONTRIBUTING.md`](CONTRIBUTING.md) first. It has the workflow, the test
suites and the checklist for adding anything the installer ships.

### Commands

```bash
make lint                                   # everything CI runs; must pass before any PR
make kit-smoke                              # install into a throwaway repo and run its lint
make registry-generate                      # rebuild CHANGELOG.md from changelog.d/
make graph-impact NODE=RULE:documentation   # what cites an artifact — before renaming or deleting it
make evidence                               # rewrite docs/EVIDENCE.md from the repository; never edit it by hand
starter-kit/kit-status.sh --target /abs/project   # which kit a project records, what is newer here, which of the kit's files differ
scripts/eval-run.sh --cwd /abs/dir --log /abs/log -- <command>   # run one command of an evaluation, recorded
```

### Non-negotiable rules

| Rule | Detail |
|---|---|
| **Git** | Never commit to `main`. Branch prefixes: `feat/`, `fix/`, `docs/`, `chore/`, and `release/` for a release |
| **Test first** | A failing case in the acceptance suite before the change, with a control case where it closes a defect |
| **The installer** | On a first install, stops before writing at a workspace the target already has, until `--alongside-existing` (ADR-0025); never overwrites a file — `.starter-kit-version` included, which only a first install and `kit-status.sh --record` write (ADR-0024); safe to re-run; leaves out what the target's `.starter-kit-declined` lists; every artifact lands for all four tools, or the installer says why not |
| **Dependencies** | Bash and the Python standard library. No packages, no network. Anything the kit runs, and any command it writes down for someone to type, starts Python through `scripts/python.sh`, never as `python3 …` |
| **What the installer copies stands alone** | An installed file is read in a repository that does not contain this one: no path into the kit, or into the rest of this repository. `starter-kit/README.md` and `bootstrap.sh` stay in the kit and may link to the guide |
| **Templates** | A template embedded in the guide is byte-identical to its kit file; change both together |
| **Links** | `Related:`, `Enforces:` and `Hands off to:` lines name artifacts that exist. Run `make graph-impact` before a rename |
| **Changelog** | A fragment per change via `registry_tool.py new --registry changelog`; never edit `CHANGELOG.md` by hand |
| **Decisions** | A decision record via `registry_tool.py new --registry adr`. An accepted record's decision is not edited; a new record supersedes it |
| **Rule files** | 250 lines at most, and 700 for all of them with the constitution; reasoning at length and worked examples go to `starter-kit/rules/reference/` |
| **Nothing speculative** | An artifact ships on day 1 only when waiting for a signal means waiting for one that never comes, and a decision record says so |

### The kit's rules apply here

This repository runs on its own kit (ADR-0022). On Claude Code the rules, the
skills, the `agent-coach` and the workspace-graph hook load from `.claude/`,
whose entries are links into `starter-kit/`. On any other tool, read the rules
where the kit keeps them:
[working principles](starter-kit/rules/working-principles.md),
[documentation](starter-kit/rules/documentation.md),
[comments and annotations](starter-kit/rules/comments-and-annotations.md) with
this repository's half in
[`project-annotations.md`](.claude/rules/project-annotations.md),
[versioning and changelog](starter-kit/rules/versioning-and-changelog.md) and
[shared registries](starter-kit/rules/shared-registries.md).

A rule names paths as an installed project has them. Here they are:

| A rule or skill says | In this repository |
|---|---|
| `./scripts/python.sh scripts/<tool>.py …` | `starter-kit/scripts/python.sh starter-kit/scripts/<tool>.py …` — the make targets are the same here: `make registry-generate`, `make graph-impact NODE=…`, `make agent-feedback` |
| `docs/agent-templates/<template>` | `starter-kit/rules/_rule-template.md`, `starter-kit/skills/_template/SKILL.md`, `starter-kit/agents/_agent-template.md`, `starter-kit/commands/_command-template.md`, `starter-kit/scripts/check-convention.sh.template` |
| `docs/rule-reference/` | `starter-kit/rules/reference/` |
| `.claude/rules/<rule>.md`, `.claude/skills/<skill>/` | The same path, which is a link: edit the kit's file under `starter-kit/` |
| The debugging knowledge base | None here; a registry is declared when it exists |

### Where things are

| Path | What it is |
|---|---|
| [`starter-kit/`](starter-kit/) | Everything that gets installed, and `bootstrap.sh`, which installs it |
| `.claude/` | The kit applied to this repository: links into `starter-kit/`, the hook's registration, and the two things that are this repository's own — `rules/project-annotations.md` and `workspace-changelog/` |
| [`AGENTIC-ENGINEERING-GUIDE.md`](AGENTIC-ENGINEERING-GUIDE.md) | The reasoning: concepts, blueprint, adoption playbook, maintenance |
| [`docs/adr/`](docs/adr/) | Why the kit is the way it is |
| [`changelog.d/`](changelog.d/), [`CHANGELOG.md`](CHANGELOG.md) | One fragment per change; the generated changelog |
| [`scripts/`](scripts/), [`Makefile`](Makefile), [`registries.json`](registries.json) | This repository's own gates — the kit applied to itself — and `eval-run.sh`, the recorder an evaluation runs its commands through |
