# Agentic Engineering Starter Kit

Text files and small checks that make a software project ready for work with AI
coding agents. They tell the agent how your project works, they keep the
project's records in order, and they carry what one session learned over to the
next. For a new or an existing project, with Claude Code, OpenAI Codex and other
tools that read `AGENTS.md`, Cursor (called Grok Build since November 2026), or
GitHub Copilot.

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

## Start

Open your coding agent in your project and write:

```text
Apply https://github.com/h2nguyen/agentic-engineering-starter-kit to this project.
```

The agent fetches the kit into a directory outside your project, asks you for
what only you know, installs on a branch, runs the checks and reports. Plan one
to two hours for that. [Other ways to start](#other-ways-to-start) are below.

## What you get

| In your project | What it is for |
|---|---|
| `CLAUDE.md`, `AGENTS.md` or `.github/copilot-instructions.md`, depending on your tool. The kit calls this page the *constitution* | Your agent reads it at the start of every session: your commands, the traps, the rules without exceptions |
| Six rule files | How to plan work and prove it, keep documents current, write comments, choose a version number and add to the records |
| Four skills, five on Claude Code | Steps your agent follows when the task comes up: a changelog or decision entry, a merge conflict in one, a version number, a better prompt |
| A changelog, decision records and a collection of solved bugs | One file per entry: two branches never edit the same one, and none is lost in a merge. A release writes the waiting changelog entries into `CHANGELOG.md`. The solved bugs are also assembled into one page, and there [two open pull requests still conflict on GitHub](starter-kit/rules/reference/shared-registries.md#the-hosting-platform-decides-without-mergeunion) |
| `make lint`, and a CI workflow that runs it | Five checks that keep these records, and the links between these files, correct. Your own checks go in there too |

That is about 60 files of text, Bash and Python; more than half of the lines are
the checks and their tests. Nothing of it runs in your product, and it adds no
package. Do you publish an npm package yourself? Without a `files` list in its
`package.json`, npm packs these files too: list there what you publish.

**Going back.** The installer never overwrites a file. The only file of yours it
changes is an existing `.gitattributes`, to which it adds a few lines. All of it
is one commit on a branch: do not merge the branch, or revert the commit later.
The revert stops at each file that has changed since, `CHANGELOG.md` after the
first release: delete it or keep it. A changelog you had before the kit is merged
without a stop: keep it, and look through it. After a release the kit's
`<!-- … -->` lines are still in it, and an entry can stand twice. What no release
has written there yet is still in `changelog.d/`.

**Leaving a part out.** To go without a single file, delete it and list its path
in `.starter-kit-declined`; a later run of the installer then leaves it out.
Other files name a rule or a check: `make lint` and `make constitution` then
show the [lines to change](starter-kit/README.md#declining-what-the-kit-installs).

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

## Other ways to start

- **Paste a prompt.** Give a new session of your agent, in your project, the
  text of [`starter-kit/SETUP-PROMPT.md`](starter-kit/SETUP-PROMPT.md). It works
  for an agent that cannot fetch the kit, too.
- **Run the script**, from a clone of this repository outside your project:
  ```bash
  ./starter-kit/bootstrap.sh --target /path/to/your-repo --tool claude --source-paths 'src/**,tests/**'
  ./starter-kit/bootstrap.sh --target /path/to/your-repo --tool agents   # Codex and others; or cursor, copilot
  ```
  `--source-paths` is for Claude Code and names the directories of your code: two
  rules then load when such a file is read, and not into every session. Name
  them on the first run; the option changes no rule that is already there.
  Without `--tool` the script looks which tool the project uses, and asks if it
  finds none, or several. You can run it again at any time. Its last lines say
  what is left to do, step by step.
- **Copy by hand.** The table in [`starter-kit/README.md`](starter-kit/README.md)
  says which file goes where. You are done when `make lint` prints an `OK:` line
  for each of its five gates; a `SKIP:` means that a file is still missing, or
  that another platform than GitHub runs your CI.

**Your project has agent instructions, rules or skills of its own?** Then the
installer stops before it writes anything. The harmonize track of
`SETUP-PROMPT.md` says how to bring both together: what works stays, and you
approve every change to your files. After that, run the same command again with
`--alongside-existing`.

## After installing

An agent that installed the kit has done steps 1 to 4 and reports what it
guessed. Read the constitution it filled in: every later session follows it.

1. Fill in the constitution's `<placeholders>` and `project-annotations.md`,
   the project's half of the comments-and-annotations rule —
   [how](starter-kit/README.md#adopting-the-comments-and-annotations-rule).
2. Run `make constitution`. It names every template placeholder that step 1
   left in either file and every link in the constitution to a file that does
   not exist, and passes when there is none.
3. Run `make lint`. A working install prints an `OK:` line for each of its five
   gates and no `FAIL`; where another platform than GitHub runs your CI, the
   last one says `SKIP:`. If your repository already had a Makefile, the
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
| Installing the kit into a project | This page, then [`INSTALLING.md`](INSTALLING.md), step by step. [`starter-kit/README.md`](starter-kit/README.md) explains each file, the upgrade and the error messages |
| An AI agent asked to install the kit | [`INSTALLING.md`](INSTALLING.md) |
| An AI agent asked to change the kit | [`AGENTS.md`](AGENTS.md) |
| Changing the kit itself | [`CONTRIBUTING.md`](CONTRIBUTING.md) |
| After the reasoning | [`AGENTIC-ENGINEERING-GUIDE.md`](AGENTIC-ENGINEERING-GUIDE.md) — concepts, a measured reference anatomy, the blueprint with design rules for every artifact type, the adoption playbook and the maintenance flywheel — and the decision records in [`docs/adr/`](docs/adr/) |

## What's inside

| Path | What it is |
|---|---|
| [`AGENTIC-ENGINEERING-GUIDE.md`](AGENTIC-ENGINEERING-GUIDE.md) | The full guide: § 1 concepts → § 2 reference anatomy → § 3 blueprint → § 4 adoption → § 5 maintenance (+ § 3.12 the workspace graph, and § 5.6 for what graph engineering still defers) |
| [`starter-kit/SETUP-PROMPT.md`](starter-kit/SETUP-PROMPT.md) | Self-contained prompt that makes an agent drive the whole setup — with fallback specs, so it works even without the rest of this kit |
| [`starter-kit/bootstrap.sh`](starter-kit/bootstrap.sh) | Tool-detecting installer; `--with-meta` adds the Level-4 loop, `--with-coach-schedule` the weekly feedback digest (opt-in) |
| [`starter-kit/rules/`](starter-kit/rules/) | Ready-to-use rule defaults: working principles (incl. plan-first/QRSPI), documentation, comments & annotations, versioning & changelog, shared registries — plus a rule-file template, and `reference/` with the long form of four of them: the reasoning, worked examples and gotchas (read on demand, never loaded) |
| [`starter-kit/skills/`](starter-kit/skills/) | Shipped skills (prompt-enhancer, semver incl. validator + tests, registry-entry, registry-conflict-triage, rule-load-check), the common-skills catalog, the workspace-audit and workspace-graph skills (Level 4), and a skill template |
| [`starter-kit/agents/`](starter-kit/agents/) | Agent template + the agent-coach meta-agent (Level 4, propose-never-silently-change) |
| [`starter-kit/scripts/`](starter-kit/scripts/) | `registry_tool.py` (fragment generator + identifier gate), `graph_tool.py` (typed-link gate + impact and coverage queries) behind `check-graph-links.sh`, `feedback_tool.py` (`Agent-Feedback:` lines grouped by artifact, from listed authors only), `check-kb-shape.sh`, the registry drift/identifier gates, the CI-coverage gate, tests + the parallel-merge and typed-link acceptance tests, and an enforcement-script template |
| [`starter-kit/docs/`](starter-kit/docs/), `changelog.d/`, `registries.json.template`, `gitattributes.template`, `Makefile.template`, `ci/` | The shared-append-only-registry layer: fragment directories, declaration, merge behaviour, lint target and CI workflow (guide § 3.11) |
| [`starter-kit/hooks/`](starter-kit/hooks/), `settings.json.template`, [`starter-kit/workspace-changelog/`](starter-kit/workspace-changelog/) | The workspace-graph hook, which on Claude Code tells the agent what cites a file it has just edited; tool settings; a SessionStart hook template for the day sessions need environment setup; the workspace-changelog directory, one file per run |
| [`docs/explainers/self-improving-agents.html`](docs/explainers/self-improving-agents.html) | Interactive explainer (English and German, no build; GitHub shows its source, so clone or download it and open it in a browser): how a correction becomes a reviewed change to an agent's instructions, what the kit already had, and how far the loop is automated |
| [`docs/EVIDENCE.md`](docs/EVIDENCE.md) | What this repository can show about running on its own kit: gates, the record of change, the feedback loop — every number computed from the repository and recomputed by `make lint` |
| [`docs/adr/`](docs/adr/) | Decision records for this project — starting with why the repo is canonical and a plugin is a future distribution channel |
| [`INSTALLING.md`](INSTALLING.md) | The steps of an installation, for an agent and for a person |
| [`AGENTS.md`](AGENTS.md), [`CONTRIBUTING.md`](CONTRIBUTING.md) | What an agent reads that works on this repository; how a person changes the kit — tests, gates, changelog, release |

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

## Where it comes from

The kit was extracted from a mature production repository, which the guide calls
*the reference project*, and de-branded: its material is illustration, never
prescription. **Agentic engineering** means here that AI coding agents are
treated as members of the team, with conventions, guardrails, workflows and
feedback loops that are versioned like code.

This repository runs on its own kit — the gates, the rules, the hook and the
feedback loop. What that shows, computed from the repository itself and
recomputed on every pull request, is in [`docs/EVIDENCE.md`](docs/EVIDENCE.md).

## Related

- [`h2nguyen/semver-skill`](https://github.com/h2nguyen/semver-skill) —
  canonical upstream of the vendored semver skill; check there for updates.
