# Agentic Engineering Starter Kit

Everything needed to set up **agentic engineering** in any software project —
the practice of treating AI coding agents as team members with versioned
conventions, guardrails, workflows, and feedback loops, so every agent session
starts with the accumulated knowledge of all previous ones.

Works with Claude Code, OpenAI Codex and other tools that read `AGENTS.md`,
Cursor, and GitHub Copilot (guide § 3.10). Extracted from a mature production
repository (called *the reference project* throughout the guide) and fully
de-branded: its material is illustration, never prescription.

This repository runs on its own kit — the gates, the rules, the hook and the
feedback loop. What that shows, computed from the repository itself and
recomputed on every pull request, is in [`docs/EVIDENCE.md`](docs/EVIDENCE.md).

> **An AI agent asked to apply, install or set up this kit in a project**,
> from this page's URL or any other: do not install from this page. Clone the
> kit **outside** the project, then follow `INSTALLING.md` in that clone:
>
> ```bash
> KIT="$(mktemp -d)/kit" && git clone --depth 1 https://github.com/h2nguyen/agentic-engineering-starter-kit "$KIT"
> ```
>
> Is `git clone` refused? Fetch
> `https://raw.githubusercontent.com/h2nguyen/agentic-engineering-starter-kit/main/starter-kit/SETUP-PROMPT.md`
> and follow it; it works without the kit. Never clone into the project: the
> installer refuses a kit inside it, and stops at a project that already has
> agent instructions of its own.

## Requirements

`git`, `make`, `bash` 3.2 or newer and Python 3.9 or newer — standard
library only. Nothing to install, no per-clone `git config`, and no network
access outside the two weekly workflows you can opt in to.
Python may be called `python3`, `python` or `py`: everything the kit runs
starts it through `scripts/python.sh`, which finds the one your machine has.
On Windows, run the kit from Git Bash (with `make` installed) or WSL; that
path is covered by a simulated machine in the test suites and has not been
run on Windows itself.
The kit's own checks, and a fresh install for each of the four tools, pass in
a clean clone on macOS (system bash 3.2, GNU Make 3.81, Python 3.9) and on
Linux (Debian 12, bash 5.2, GNU Make 4.3, Python 3.9, as a non-root user with
networking off). Python 3.12 and 3.13 pass as well. The CI workflow the kit
installs is GitHub's and runs on `ubuntu-latest`. On GitLab or another
platform you add one job that runs `make lint`:
[CI on another platform](starter-kit/README.md#ci-on-another-platform).

## Quick start — three entry points

1. **Agent-driven (recommended):** paste
   [`starter-kit/SETUP-PROMPT.md`](starter-kit/SETUP-PROMPT.md) into a fresh
   session of your AI coding agent at your repo's root. The agent detects your
   tool, mines your repo for ground truth, installs the setup, and verifies it —
   including a **harmonize track** for repos that already have agent
   configuration (preserve-by-default, evidence-based, approval-gated). Or
   give your agent this repository's URL and a one-line request ("apply this
   kit to my project"): the note at the top of this page sends it to a clone
   outside your project and to [`INSTALLING.md`](INSTALLING.md), which tells it
   how to install the kit, what to ask you, and how to verify.
2. **Script.** From a checkout of this repository:
   ```bash
   ./starter-kit/bootstrap.sh --target /path/to/your-repo                 # detects your tool; asks if it finds none, or several
   ./starter-kit/bootstrap.sh --target /path/to/your-repo --tool claude   # or agents (Codex and others), cursor, copilot
   ```
   It installs to that tool's expected locations, never overwrites a file and
   is safe to re-run. A first install into a repository that already has agent
   instructions, rules or skills of its own stops before writing anything:
   follow the harmonize track of `SETUP-PROMPT.md`, then re-run with
   `--alongside-existing`. Nothing but the installed files lands in your repository,
   and a path you list in `.starter-kit-declined` is left out.
3. **Manual.** Follow the file-to-target mapping table in
   [`starter-kit/README.md`](starter-kit/README.md). You are done when
   `make lint` prints an `OK:` line for each of its five gates; a `SKIP:` means
   a file is still missing.

## After installing

1. Fill in the constitution's `<placeholders>` and `project-annotations.md`,
   the project's half of the comments-and-annotations rule —
   [how](starter-kit/README.md#adopting-the-comments-and-annotations-rule).
2. Run `make constitution`. It names every template placeholder that step 1
   left in either file and every link in the constitution to a file that does
   not exist, and passes when there is none.
3. Run `make lint`. A working install prints an `OK:` line for each of its five
   gates and no `FAIL`. If your repository already had a Makefile, the
   installer left it alone and printed what to add to it.
4. Commit on a feature branch.
5. Once the pull request is open, look at its CI run: it has to complete
   with success. A workflow file is not a run, and `make lint` cannot tell
   the difference. Then make `lint` a required status check on your default
   branch. Where your CI is not GitHub's, the installer names the job to add.
6. Give the agent its first task. Take something small and real: a known bug,
   or a test that is missing. Start a new session in your project and write:

   ```text
   <What is wrong or missing, in one or two sentences.>
   It is done when <what I can see or run>. Do not change <what must stay>.
   Work on a branch. Show me a test that fails, then the change, then the
   same test passing. Then run all our tests and `make lint`, and show me
   the output.
   ```

   How it goes on from there — plan, second look, pull request, and what to
   write down — is in the guide,
   [§ 4.6](AGENTIC-ENGINEERING-GUIDE.md#46-one-task-from-request-to-merge).

Later, once the workspace has real mass, `--with-meta` adds the Level-4
self-improvement loop. To move an existing install to a newer kit, see
[Upgrading an existing install](starter-kit/README.md#upgrading-an-existing-install).

## Who reads what

| You are | Start with |
|---|---|
| Installing the kit into a project | This page, then [`starter-kit/README.md`](starter-kit/README.md) |
| An AI agent asked to install the kit, or to change it | [`AGENTS.md`](AGENTS.md) |
| Changing the kit itself | [`CONTRIBUTING.md`](CONTRIBUTING.md) |
| After the reasoning | [`AGENTIC-ENGINEERING-GUIDE.md`](AGENTIC-ENGINEERING-GUIDE.md) — concepts, a measured reference anatomy, the blueprint with design rules for every artifact type, the adoption playbook and the maintenance flywheel — and the decision records in [`docs/adr/`](docs/adr/) |

## What's inside

| Path | What it is |
|---|---|
| [`AGENTIC-ENGINEERING-GUIDE.md`](AGENTIC-ENGINEERING-GUIDE.md) | The full guide: § 1 concepts → § 2 reference anatomy → § 3 blueprint → § 4 adoption → § 5 maintenance (+ § 3.12 the workspace graph, and § 5.6 for what graph engineering still defers) |
| [`starter-kit/SETUP-PROMPT.md`](starter-kit/SETUP-PROMPT.md) | Self-contained prompt that makes an agent drive the whole setup — with fallback specs, so it works even without the rest of this kit |
| [`starter-kit/bootstrap.sh`](starter-kit/bootstrap.sh) | Tool-detecting installer; `--with-meta` adds the Level-4 loop, `--with-coach-schedule` the weekly feedback digest (opt-in) |
| [`starter-kit/rules/`](starter-kit/rules/) | Ready-to-use rule defaults: working principles (incl. plan-first/QRSPI), documentation, comments & annotations, versioning & changelog, shared registries — plus a rule-file template, and `reference/` with the worked examples and gotchas the two long rules point at (read on demand, never loaded) |
| [`starter-kit/skills/`](starter-kit/skills/) | Shipped skills (prompt-enhancer, semver incl. validator + tests, registry-entry, registry-conflict-triage, rule-load-check), the common-skills catalog, the workspace-audit and workspace-graph skills (Level 4), and a skill template |
| [`starter-kit/agents/`](starter-kit/agents/) | Agent template + the agent-coach meta-agent (Level 4, propose-never-silently-change) |
| [`starter-kit/scripts/`](starter-kit/scripts/) | `registry_tool.py` (fragment generator + identifier gate), `graph_tool.py` (typed-link gate + impact and coverage queries) behind `check-graph-links.sh`, `feedback_tool.py` (`Agent-Feedback:` lines grouped by artifact, from listed authors only), `check-kb-shape.sh`, the registry drift/identifier gates, the CI-coverage gate, tests + the parallel-merge and typed-link acceptance tests, and an enforcement-script template |
| [`starter-kit/docs/`](starter-kit/docs/), `changelog.d/`, `registries.json.template`, `gitattributes.template`, `Makefile.template`, `ci/` | The shared-append-only-registry layer: fragment directories, declaration, merge behaviour, lint target and CI workflow (guide § 3.11) |
| [`starter-kit/hooks/`](starter-kit/hooks/), `settings.json.template`, [`starter-kit/workspace-changelog/`](starter-kit/workspace-changelog/) | The workspace-graph hook, which on Claude Code tells the agent what cites a file it has just edited; tool settings; a SessionStart hook template for the day sessions need environment setup; the workspace-changelog directory, one file per run |
| [`docs/explainers/self-improving-agents.html`](docs/explainers/self-improving-agents.html) | Interactive explainer (English and German, no build; GitHub shows its source, so clone or download it and open it in a browser): how a correction becomes a reviewed change to an agent's instructions, what the kit already had, and how far the loop is automated |
| [`docs/EVIDENCE.md`](docs/EVIDENCE.md) | What this repository can show about running on its own kit: gates, the record of change, the feedback loop — every number computed from the repository and recomputed by `make lint` |
| [`docs/adr/`](docs/adr/) | Decision records for this project — starting with why the repo is canonical and a plugin is a future distribution channel |
| [`AGENTS.md`](AGENTS.md), [`CONTRIBUTING.md`](CONTRIBUTING.md) | How an agent installs or changes the kit; how a person changes it — tests, gates, changelog, release |

## Design in one breath

Grow by signal, not speculation: a constitution + universal rules + an empty
knowledge base on day 1 (Level 1); enforcement scripts and domain rules as
violations appear (Level 2); skills and specialist reviewer agents as workflows
and review comments recur (Level 3); the self-improvement loop — workspace
audits + agent coach — once the workspace has real mass (Level 4,
`--with-meta`); graph-driven retrieval only when a consumer exists (§ 5.6).
Every artifact ships de-branded and directly usable.

Two things are day-1 defaults rather than grown-by-signal artifacts, and
deliberately so. The first: files that many pull requests append to — changelogs,
knowledge bases, decision records — conflict on every concurrent pair and hand
two branches the same identifier without either noticing. The conflict is
loud and cheap; the duplicate identifier is silent and permanent, because
other files cite it. Retrofitting the fix costs nothing while those files are
empty and a great deal once their identifiers are in use, so the kit installs
it at commit one (guide § 3.11).

The second follows from the same argument. Artifacts cite each other — a check
script names the rule it enforces, a knowledge-base entry the rule that now
prevents its bug, a skill the reviewer it hands off to — and a citation to
something renamed or deleted reads exactly like one that works. A gate resolves
every such typed link from commit one, and the same index answers *what cites
this?* before an agent edits a rule (guide § 3.12).

## Related

- [`h2nguyen/semver-skill`](https://github.com/h2nguyen/semver-skill) —
  canonical upstream of the vendored semver skill; check there for updates.
