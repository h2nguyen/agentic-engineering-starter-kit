# Agentic Engineering Starter Kit

Ready-to-copy templates for bootstrapping the agentic engineering setup described in
[`../AGENTIC-ENGINEERING-GUIDE.md`](../AGENTIC-ENGINEERING-GUIDE.md). The guide explains
*why* each artifact exists and how to grow the setup; this kit is the *what to copy*.

The kit is **tool-agnostic**: the templates' content works with any agentic coding
tool, and `bootstrap.sh` installs them to the file locations your tool expects
(Claude Code, OpenAI Codex and other tools that read `AGENTS.md`, Cursor, GitHub
Copilot — guide § 3.10).

> Nothing in this directory is auto-loaded by any agentic tool — it only
> becomes active once installed to the canonical paths in a target repo
> (via `bootstrap.sh` or manual copy).

## Requirements

`git`, `make`, `bash` 3.2 or newer, Python 3.9 or newer (standard library
only). No packages, no per-clone `git config`, and no network access outside
the two weekly workflows you can opt in to.

Python may be called `python3`, `python` or `py` on your machine. Everything
the kit runs itself — the make targets, the gates, the tests, the Claude Code
hook — starts it through `scripts/python.sh`, which tries those names in that
order and uses the first that really is Python 3.9 or newer. The commands this
page and the installed rules, skills and READMEs give you to type are written
the same way, as `./scripts/python.sh scripts/…`. `make lint PYTHON=/path/to/python`
names the interpreter yourself. On Windows, run the kit from Git Bash (with
`make` installed) or WSL.

## Quick start (recommended)

```bash
# from a checkout of this kit — nothing but the installed files lands in your repo
./starter-kit/bootstrap.sh --target /path/to/your-repo                 # detects your tool; asks if it finds none, or several
./starter-kit/bootstrap.sh --target /path/to/your-repo --tool claude   # or name it explicitly
./starter-kit/bootstrap.sh --target /path/to/your-repo --with-meta     # later, at Level 4: + self-improvement loop
```

The kit is an installer, not a dependency: nothing it installs refers back to
it, and the templates a workspace grows from are installed too
(`docs/agent-templates/`). If you copied `starter-kit/` into the repository to
run it from there, delete the copy afterwards instead of committing it. You
need a checkout of the kit again for `--with-meta` and for an upgrade.

**Zero-copy alternative:** paste [`SETUP-PROMPT.md`](SETUP-PROMPT.md) into a
fresh session of your AI coding agent at the target repo's root — the prompt
drives the whole setup (detect tool → mine the repo → install → verify), uses
this kit when present, clones it outside the repo when it can, and carries
fallback specs when neither works. A one-line request with the kit's URL
works too: the note at the top of the repository's README sends the agent to
a clone outside your project and to its `INSTALLING.md`. Repos that
**already have** an agentic workspace are routed to a harmonize track:
preserve-by-default, evidence-based keep/enhance/fix/relocate classification,
lossless-first remediation, approval-gated changes — existing working
conventions beat the blueprint's defaults (guide § 4.4).

**A repository with an agent workspace of its own** stops a first install
before anything is written. That is `CLAUDE.md` or `AGENTS.md` (at the root or
in `.claude/`), `AGENTS.override.md`, `GEMINI.md`, `.cursorrules` or
`.github/copilot-instructions.md`; or a file under `rules`, `skills`, `agents`
or `commands` in `.claude/` or `.cursor/`, under `instructions`, `skills`,
`agents` or `prompts` in `.github/`, under `skills` or `agents` in `.codex/`,
under `rules`, `skills` or `agents` in `.grok/`, or under `.agents/skills` or
`docs/agent-rules`. Settings, hooks and a personal `CLAUDE.local.md` do not
count. Linked rules and skill directories count even when their contents live
elsewhere. The message names what it found and
points at the Harmonize track. Once the user has approved installing beside
those files, re-run with `--alongside-existing`; they are still never
overwritten. Claude Code reads `AGENTS.md` by itself only while there is no
`CLAUDE.md`, so a new `CLAUDE.md` beside your `AGENTS.md` ends with the line
`@AGENTS.md`, which brings it in. A personal `CLAUDE.local.md` switches
`AGENTS.md` off in the same way: whoever keeps one in a project without a
`CLAUDE.md` puts that line into it. On every other tool nothing loads the kit's
rules: the agent opens one because the constitution links it. So beside a
constitution of your own the installer lists the rules it does not link, and
`make constitution` fails until it does. A re-run on an install of the kit is
never stopped. The installer also
refuses to run from a clone of the kit inside the project it installs into:
committed with the project, it becomes an embedded repository. Clone the kit
somewhere else (`KIT="$(mktemp -d)/kit"`); a copy of `starter-kit/` alone at
the project's root still works.

`bootstrap.sh` detects which agentic tool the repo uses (`.claude`/`CLAUDE.md`,
`.cursor`/`.cursorrules`, `.github/copilot-instructions.md`, `AGENTS.md`). When it finds none,
or the files of more than one, it asks which — and where there is no terminal
to ask at (an agent, CI) it stops before writing anything and says to pass
`--tool`. It never picks one of several for you; for a team that works with two,
see [Using two tools](#using-two-tools). A re-run uses the tool that the first install recorded in
`.starter-kit-version`. It then installs the constitution + the universal rule files (working
principles, documentation, comments & annotations, versioning & changelog,
shared registries) + the
knowledge-base and changelog skeletons in their fragment layout + the
`.gitattributes`, `Makefile` and CI workflow that make the registry gates and
the typed-link gate run + the prompt-enhancer, semver, registry-entry and
registry-conflict-triage skills
(+ on Claude Code the rule-load-check skill and the hook that hands the typed links to the agent —
[below](#the-workspace-graph-hook-claude-code)) to that tool's locations, and
never overwrites existing files. Skills go to `.claude/skills/` on Claude Code
and to `.agents/skills/` on the other three, which Codex, Cursor and GitHub
Copilot load themselves. Then: fill in the constitution's `<placeholders>` and
`project-annotations.md`, the project's half of the comments-and-annotations rule
([how](#adopting-the-comments-and-annotations-rule)), run `make constitution`
until it stops naming placeholders and links to files that do not exist, run
`make lint` to confirm the gates pass, and commit.

## Using two tools

Install the kit once, for one tool, also when your team works with two. A
second install for another `--tool` adds a second constitution and, between
Claude Code and the others, a second copy of every rule and skill. Nothing
keeps the two sets the same.

| Your team uses | Install for | Then |
|---|---|---|
| Claude Code and Copilot CLI | `claude` | Nothing to do. Copilot CLI also reads `CLAUDE.md`, `.claude/rules/` and `.claude/skills/` |
| Two or more of Codex, Cursor and GitHub Copilot, without Claude Code | `agents` | Nothing to do. All three read `AGENTS.md` and `.agents/skills/` |
| Claude Code and a tool that reads `AGENTS.md`, such as Codex or Cursor | `claude` | Run the commands below |

GitHub documents `AGENTS.md` for Copilot CLI, for Copilot on GitHub and for
Copilot Chat in VS Code. For another editor, look it up first.

Run these at the root of your repository, after the install:

```bash
[ ! -e AGENTS.md ] && mv CLAUDE.md AGENTS.md && echo '@AGENTS.md' > CLAUDE.md
mkdir -p .agents
[ -e .agents/skills ] || ln -s ../.claude/skills .agents/skills
```

The constitution is now in `AGENTS.md`, where the other tool looks for it. The
one line in `CLAUDE.md` makes Claude Code load the same file. (If you had an
`AGENTS.md` before, the first command does nothing. Merge `CLAUDE.md` into it by
hand, then make `@AGENTS.md` the only line of `CLAUDE.md`.) The skills stay
in `.claude/skills/`, and the other tool finds them through the link. The
rules stay in `.claude/rules/`: Claude Code loads them itself, the other tool
opens the ones `AGENTS.md` links to.

- **The kit stays installed for Claude Code.** `.starter-kit-version` names the
  tool, and the installer takes it from there on every later run. Do not pass
  another `--tool`.
- **On Windows** git may check the link out as a small text file. Delete that
  file and copy the directory instead: `cp -R .claude/skills .agents/`. Copy it
  again whenever a skill changes.
- **Cursor has been called Grok Build since 30 November 2026.** Its desktop app
  reads the same places as before. Its Terminal UI, by its documentation, reads
  `AGENTS.md` too, but looks for a project's skills in `.grok/skills/`. Link them
  there, also when your team uses no other tool (not tried in the product):
  ```bash
  mkdir -p .grok
  [ -e .grok/skills ] || ln -s ../.agents/skills .grok/skills
  ```

## CI on another platform

The gates are shell and Python scripts behind `make lint`, and run anywhere.
The three workflow files in `ci/` are GitHub's. Beside a `.gitlab-ci.yml`, a
`bitbucket-pipelines.yml`, an `azure-pipelines.yml`, a `Jenkinsfile` or a
`.circleci/config.yml`, and with no other GitHub workflow in the project than
the kit's two weekly ones, the installer leaves `lint.yml` out and tells you to
add a job of your own.

That job checks out the repository and runs `make lint` for every pull or
merge request. It needs git, make and Python 3, and what your project's own
tests need. For GitLab:

```yaml
lint:
  image: python:3   # has git and make
  script:
    - make lint
  rules:
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"
    - if: $CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH
```

This is written from GitLab's documentation; the kit's own suites run on GitHub
only. Look at one run of the job, then make a successful pipeline a condition
for merging. No gate does that for you: `check-ci-lint-coverage.sh` reads
GitHub's workflows and says so.

## Contents → target locations (manual path)

| Kit file | Copy to (Claude Code shown; bootstrap maps other tools) | Then |
|---|---|---|
| `SETUP-PROMPT.md` | — (paste into an agent session at the target repo) | The agent drives the whole setup |
| `bootstrap.sh` | — (run it, don't copy it into the repo) | `--help` for options |
| `upgrade-rules.sh` | — (run it from the kit, in upgrade step 3) | Lists the rules whose text differs from the kit's, and takes the kit's text for the ones you name, keeping a `paths:` header |
| `kit-status.sh` | — (run it from the kit, or through `make kit-status KIT=<checkout>`) | Which kit your repository records, what is newer, the changelog entries in between, which of the kit's files differ; `--record` is the last upgrade step — [Which kit is installed](#which-kit-is-installed) |
| — (written by the installer) | `.starter-kit-version` | The kit's release, its commit and the tool. First install only; you never edit it |
| `constitution.md.template` | `CLAUDE.md` / `AGENTS.md` / tool equivalent | Fill in every `<placeholder>` |
| `rules/working-principles.md` | `.claude/rules/working-principles.md` | Use as-is (project-agnostic, incl. plan-first/QRSPI) |
| `rules/documentation.md` | `.claude/rules/documentation.md` | Use as-is (docs-with-the-change, ADR format (Michael Nygard), where rationale lives) |
| `rules/comments-and-annotations.md` | `.claude/rules/comments-and-annotations.md` | Use as-is. Its pointers and your project's own marker shapes are resolved in the next file |
| `rules/project-annotations.md.template` | `.claude/rules/project-annotations.md` | Yours: fill in every `<fill in: …>` — see [Adopting the comments-and-annotations rule](#adopting-the-comments-and-annotations-rule). First installs only; an upgrade creates it in step 3 |
| `rules/reference/` | `docs/rule-reference/` | The long form of four rules: the reasoning, the worked examples, the tables, the gotchas in full — read on demand, never loaded. Same location for every tool |
| `rules/versioning-and-changelog.md` | `.claude/rules/versioning-and-changelog.md` | Use as-is (SemVer + Keep-a-Changelog discipline) |
| `rules/shared-registries.md` | `.claude/rules/shared-registries.md` | Use as-is (fragment layout, identifier schemes, merge behaviour). On Claude Code the installer binds it to the registry paths — [Load classes](#load-classes-of-the-rules-claude-code) |
| `registries.json.template` | — (reference only) | The installer runs `registry_tool.py init`, which writes `registries.json` from the conventions your repo already has. By hand: copy the scripts, then run `./scripts/python.sh scripts/registry_tool.py init`. Without that file three of the five gates print `SKIP`, check nothing and pass |
| `registry.mk` | `registry.mk` | The registry and graph targets; `include registry.mk` from an existing Makefile and add the gates to your `lint` prerequisites |
| `gitattributes.template` | `.gitattributes` | Use as-is — built-in `merge=union` only, so nothing needs `git config`. An existing file gets the block appended under a marker, idempotently |
| `CHANGELOG.md.template` | `CHANGELOG.md` | Skip if you already have one — run `registry_tool.py adopt --registry changelog` on it instead |
| `changelog.d/` | `changelog.d/` | One fragment per change; categories are `## ` headings inside it |
| `docs/DEBUGGING-KNOWLEDGE-BASE.d/` | `docs/DEBUGGING-KNOWLEDGE-BASE.d/` | One file per entry — the authored source of the KB |
| `Makefile.template` | `Makefile` | Greenfield only — includes `registry.mk`. An existing Makefile is never touched; bootstrap prints what to add to it, and says whether `make lint` reaches the gates yet (run it again after the edit to confirm) |
| `ci/lint.yml.template` | `.github/workflows/lint.yml` | On GitHub ([elsewhere](#ci-on-another-platform)). Adapt the runner; add the step that installs your project's dependencies; keep the step that invokes the aggregate target |
| `ci/agent-feedback.yml.template` | `.github/workflows/agent-feedback.yml` | **Opt-in** — only with `bootstrap.sh --with-coach-schedule`, or a yes to the installer's question. Every Monday it posts the week's `Agent-Feedback:` lines as a digest on an issue labelled `agent-feedback`. On Claude Code the flag brings the coach's file too, and with an `ANTHROPIC_API_KEY` secret, or else a `CLAUDE_CODE_OAUTH_TOKEN` one from `claude setup-token` (a Claude subscription), its proposals follow on the same issue; on the other tools it is the digest alone. The key wins where both are set; the token is its maker's, with their usage limit. For the proposals a Claude model reads the repository's files; without a secret nothing leaves GitHub. It reads code and writes to issues only: no push, no branch, no pull request |
| `ci/kit-upgrade-notice.yml.template` | `.github/workflows/kit-upgrade-notice.yml` | **Opt-in** — only with `bootstrap.sh --with-upgrade-notice`, or a yes to the installer's question. Every Monday it lists the kit's release tags and opens an issue labelled `kit-upgrade` when one is newer than `.starter-kit-version` records. It downloads no code and writes to issues only |
| `registry-id-duplicate-allowlist.template` | `.registry-id-duplicate-allowlist` | Starts empty; entries name a filename **pair** |
| `ci-lint-coverage-allowlist.template` | `.ci-lint-coverage-allowlist` | Starts empty; shrink-only |
| `scripts/python.sh` | `scripts/python.sh` | Starts Python under whatever name the machine gives it (`python3`, `python`, `py -3`); every make target, gate, test and hook of the kit goes through it |
| `scripts/registry_tool.py` | `scripts/registry_tool.py` | Ready to run — `new` / `generate` / `check` / `release` / `adopt` (brownfield: moves an existing artifact into fragments) |
| `scripts/check-registry-drift.sh` | `scripts/check-registry-drift.sh` | Chained into `make lint`; the gate that makes `merge=union` safe |
| `scripts/check-registry-ids.sh` | `scripts/check-registry-ids.sh` | Chained into `make lint` |
| `scripts/check-ci-lint-coverage.sh` | `scripts/check-ci-lint-coverage.sh` | Chained into `make lint`; proves the other gates reach CI |
| `scripts/graph_tool.py` | `scripts/graph_tool.py` | Ready to run — `check` (the gate), `impact <KIND:name>` (what cites an artifact, and what it cites), `coverage` (which rules a script enforces and an agent reviews). Rebuilt from the files on every run, so there is nothing to regenerate |
| `scripts/feedback_tool.py` | `scripts/feedback_tool.py` | `make agent-feedback` — every `Agent-Feedback: <token> — <what and why>` line in the commit history (and, with `FROM=<file>`, in a JSON export of comments), grouped by the artifact it names, as JSON. A report for the next change to that artifact, never a gate. The convention is in the documentation rule § Feedback to an agent |
| `agent-feedback-authors.template` | `.agent-feedback-authors` | Whose feedback counts: one commit email or comment login per line. **Ships naming nobody**, and the installer says so until you fill it in — until then every line is counted, but no one's text reaches the report |
| `scripts/check-graph-links.sh` | `scripts/check-graph-links.sh` | Chained into `make lint`; fails when a typed link names an artifact that does not exist (guide § 3.12) |
| `scripts/check-constitution.sh` | `scripts/check-constitution.sh` | `make constitution` — fails while the constitution links to a file that does not exist, or it or `project-annotations.md` still has a template `<placeholder>` in it. **Not** chained into `make lint`: run it after filling the constitution in and after editing it, or add `constitution` to your `lint:` line to hold it on every pull request ([below](#the-constitution-check)) |
| `scripts/tests/` | `scripts/tests/` | Unit tests, the coverage-gate and constitution-check tests, and the parallel-merge and typed-link acceptance tests — the target `registry-test`. Run it once after the install and after an upgrade; `make lint` does not run it. Five suites test the installer, the upgrade and the Claude Code hook, so they stay in the kit; by hand, leave them out: `test-bootstrap-rerun.sh`, `test-brownfield-adoption.sh`, `test-upgrade.sh`, `test-kit-status.sh`, `test-graph-hooks.sh` |
| `skills/registry-entry/SKILL.md` | `.claude/skills/registry-entry/SKILL.md` (every skill: `.agents/skills/<name>/` on the other tools) | Authoring a registry entry (installed by bootstrap) |
| `skills/registry-conflict-triage/SKILL.md` | `.claude/skills/registry-conflict-triage/SKILL.md` | Escalation only — resolving a registry conflict (installed by bootstrap) |
| `skills/rule-load-check/SKILL.md` | `.claude/skills/rule-load-check/SKILL.md` | Claude Code only: which rules it really loaded, and when each arrives. Run it in a new session after installing, upgrading or editing a rule or its header |
| `rules/_rule-template.md` | `docs/agent-templates/_rule-template.md` | Template — copy per new domain rule file (installed by bootstrap; never loaded) |
| `skills/common-catalog.md` | — (reference doc) | Which generic skills the kit installs, and which to write or port later |
| `skills/prompt-enhancer/SKILL.md` | `.claude/skills/prompt-enhancer/SKILL.md` | Ready-to-use helper skill (installed by bootstrap) |
| `skills/semver/` | `.claude/skills/semver/` | Ready-to-use SemVer decision skill incl. validator + tests (installed by bootstrap; upstream: h2nguyen/semver-skill) |
| `skills/_template/SKILL.md` | `docs/agent-templates/_skill-template.md` | Template — copy to `.claude/skills/<name>/SKILL.md` per new skill, or to `.agents/skills/<name>/SKILL.md` on the other tools |
| `agents/_agent-template.md` | `docs/agent-templates/_agent-template.md` | Template — copy to `.claude/agents/<name>.md` per new reviewer; it carries the cross-cutting checks every reviewer runs |
| `agents/agent-coach.md` | `.claude/agents/agent-coach.md` | Level-4 meta-agent — installed via `bootstrap.sh --with-meta`, and with the weekly digest, whose coach step reads it |
| `skills/ai-engineering-workspace-audit/` | `.claude/skills/ai-engineering-workspace-audit/` | Level-4 audit skill — installed via `--with-meta` |
| `skills/workspace-graph/SKILL.md` | `.claude/skills/workspace-graph/SKILL.md` | Level-4 skill — impact-before-edit and coverage over the typed links, for the audit and the coach — via `--with-meta` |
| `workspace-changelog/README.md` | `.claude/workspace-changelog/README.md` | The workspace's own history, one file per setup pass, audit or coach cycle; the README has the entry format — via `--with-meta`. An install with a single `WORKSPACE_CHANGELOG.md` keeps it as the archive |
| `settings.json.template` | `.claude/settings.json` | Registers the workspace-graph hook for its two events ([below](#the-workspace-graph-hook-claude-code)), and keeps Claude Code from reading `.env` files; `.env.example` stays readable. Guide § 3.7 says what still gets past that, and how to add an exception |
| `claude-gitignore.template` | `.claude/.gitignore` | Yours. Keeps the git worktrees Claude Code makes under `.claude/worktrees/`, and one person's `settings.local.json`, out of a `git add -A`. Your own `.gitignore` is not touched; where a `.claude/.gitignore` exists, bootstrap prints the line to add |
| `hooks/workspace-graph.py` | `.claude/hooks/workspace-graph.py` | Ready to use — after an edit it tells the agent who cites the file; at the end of a turn it holds the turn once if a typed link broke. See [The workspace-graph hook](#the-workspace-graph-hook-claude-code) |
| `hooks/session-start.sh.template` | `docs/agent-templates/session-start.sh.template` | Template (Claude Code) — nothing runs it. Copy it to `.claude/hooks/session-start.sh` when sessions need environment setup; its header has the steps and the `settings.json` entry |
| `scripts/check-kb-shape.sh` | `scripts/check-kb-shape.sh` | Ready to run; already chained into the installed `make lint` (guards the KB's graph-ready shape) |
| `scripts/check-convention.sh.template` | `docs/agent-templates/check-convention.sh.template` | Template — copy to `scripts/check-<convention>.sh`, `chmod +x`, wire into your lint target |
| `docs/DEBUGGING-KNOWLEDGE-BASE.md` | `docs/DEBUGGING-KNOWLEDGE-BASE.md` | Generated — start empty; add the first entry at the first bug that misled its first diagnosis |

## Bootstrap order (Level 1 — guide § 4.2)

1. Run `bootstrap.sh` (or copy manually per the table above).
2. Fill in the constitution: what the system is, its commands (the one that
   runs a single test included), its traps, and the 3–5 rules you already
   know are non-negotiable. Then `project-annotations.md`, the project's half
   of the comments-and-annotations rule —
   [how](#adopting-the-comments-and-annotations-rule). Then the command that
   runs your project's tests, in the installed `Makefile` under `test:` — until
   it is there, `make test` fails and `make lint` runs none of them.
3. Run `make constitution`. It lists, by line, every template placeholder
   still in the constitution or in `project-annotations.md`, and every link
   in the constitution to a file that does not exist. It passes when step 2
   is really done; `make lint` does not look at either.
4. Run `make lint`. All five gates should pass on a fresh install with no
   `git config` and no other setup — that is the check that the registry layer
   actually landed rather than merely being present.
5. Commit. When the branch is pushed and its pull request is open, look at
   the run (`gh run list --workflow lint.yml --limit 5`): it has to complete
   with success. A workflow file is not a run — none at all, or one that ends
   within seconds before any step, checked nothing, and every local gate
   stays green meanwhile. Then make `lint` a required status check on the
   default branch. With both done, the setup is live. Not on GitHub:
   [CI on another platform](#ci-on-another-platform).
6. Grow by signal, not speculation: rules when you repeat an instruction, skills
   when you repeat a workflow, agents when you repeat a review comment,
   enforcement scripts when a documented rule gets violated anyway. See the
   guide § 4–§ 5.

## Upgrading an existing install

`bootstrap.sh` never overwrites a file. Re-running it from a newer kit
therefore **adds** what is new and leaves every file you already have exactly
as it is — including the kit's own scripts. Moving to a newer kit is these
steps, in order, on a branch (`chore/upgrade-agentic-kit`, say), from the root
of your repository. `KIT` is a checkout of the newer kit.

Before you start, ask the newer kit what the upgrade is — which kit your
repository records, the changelog entries between that one and this one with
the breaking ones first, and which of the kit's files in your repository are
the older kit's and which you changed
([Which kit is installed](#which-kit-is-installed)). From the root of your
repository: `"$KIT"/starter-kit/kit-status.sh`.

The steps themselves do not depend on that answer: each compares your files
with the kit's, whichever version you started from.

1. **Add what is new.** Pass `--with-meta` if your repository has the Level-4
   layer (`agent-coach`, the workspace-audit skill) or keeps a workspace
   changelog, `--with-coach-schedule` to add the weekly feedback digest, and
   `--with-upgrade-notice` to add the weekly check for a newer kit.
   ```bash
   "$KIT"/starter-kit/bootstrap.sh --target .
   ```
   Its "Installed" list is what the newer kit added — and anything of the
   kit's you had deleted, which the installer cannot tell from new. Delete
   such a file again and list it in `.starter-kit-declined`
   ([Declining what the kit installs](#declining-what-the-kit-installs)), and
   it stays out from then on. Everything under "Skipped" was left as it was. If you keep your own Makefile, it also names
   any gate your `lint` target does not reach yet (step 5).

   The installer takes your agent tool from `.starter-kit-version`. If you
   installed the kit for a second tool as well, run this step once more with
   `--tool <the other tool>`: the record names one. [Using two tools](#using-two-tools)
   needs one install only. An install from before
   3.1.0 has no record. If such a repository carries the files of more than
   one tool — a `CLAUDE.md` beside an `AGENTS.md`, `.claude/` beside
   `.cursor/` — the installer stops before writing and lists them: add
   `--tool <the one this kit was installed for>`.
2. **Replace the files the kit owns.** They hold nothing of your project, so
   copying is safe — unless you changed one yourself. The first command lists
   the commits that touched them; a file one of your own commits changed is
   merged by hand instead of copied.
   ```bash
   git log --oneline -- scripts registry.mk
   cp "$KIT"/starter-kit/scripts/*.py "$KIT"/starter-kit/scripts/check-*.sh "$KIT"/starter-kit/scripts/python.sh scripts/
   cp "$KIT"/starter-kit/scripts/tests/* scripts/tests/
   cp "$KIT"/starter-kit/registry.mk registry.mk
   cp "$KIT"/starter-kit/docs/DEBUGGING-KNOWLEDGE-BASE.d/_template.md docs/DEBUGGING-KNOWLEDGE-BASE.d/
   rm -f scripts/tests/test-bootstrap-rerun.sh scripts/tests/test-brownfield-adoption.sh scripts/tests/test-upgrade.sh scripts/tests/test-graph-hooks.sh scripts/tests/test-kit-status.sh
   ```
   The last line removes the five suites that test the installer, the upgrade
   and the Claude Code hook; they stay in the kit and are not run from your
   repository. Your own `check-*.sh` scripts and tests are not touched: only
   files the kit has are copied.

   The templates in `docs/agent-templates/` are the kit's too. To refresh
   them, delete the directory and run step 1 again — the installer puts them
   back, pointing at the rule location of your tool.

   The kit's skills are also its own, and on Claude Code so are its
   `agent-coach` and the workspace-graph hook. List the ones that differ, then
   copy each one that no commit of yours has changed (`git log --oneline --
   <file>` again). On the other tools it is one line, with `.agents/skills` in
   place of `.claude/skills`:
   ```bash
   diff -q "$KIT"/starter-kit/hooks/workspace-graph.py .claude/hooks/workspace-graph.py
   diff -rq "$KIT"/starter-kit/skills .claude/skills | grep '^Files'
   diff -q "$KIT"/starter-kit/agents/agent-coach.md .claude/agents/agent-coach.md
   ```
   Kits up to 5.0.0 also installed `.claude/commands/ai-engineering-workspace-audit.md`
   with `--with-meta`. You can delete it. Claude Code runs the skill of the same
   name instead, and never reads this file.
3. **Update the rule files.** List the rules whose text differs from the
   kit's:
   ```bash
   "$KIT"/starter-kit/upgrade-rules.sh
   diff -rq "$KIT"/starter-kit/rules/reference docs/rule-reference | grep '^Files'
   ```
   `upgrade-rules.sh` finds your rules directory (`.claude/rules/`, or
   `docs/agent-rules/` on the other tools) and prints `same`, `differs` or
   `missing` for each rule the kit ships. On Claude Code a rule may carry a
   `paths:` header ([Load classes](#load-classes-of-the-rules-claude-code));
   the comparison is of the text under it, so a rule is not reported for a
   header you or the installer gave it, and taking the kit's text keeps it.
   (In the commands below, `docs/agent-rules/` takes the place of
   `.claude/rules/` on the other tools. Where both hold kit rules, the script
   stops and asks for one: do this step once with `--rules-dir .claude/rules`
   and once with `--rules-dir docs/agent-rules`.)
   - **`comments-and-annotations.md`: move your rows out, once — or keep
     merging it by hand.** Kits up to 3.0.1 had you fill a table and four
     pointers inside this rule, so it could never be copied. Your half now
     has a file of its own, `project-annotations.md`, and the rule is used as
     shipped. The installer does not put that file beside a comments rule
     that was already there — unfilled, it would be loaded into every
     session.

     *The move.* If you already have a `project-annotations.md`, there is
     nothing to move: the file is yours and no step replaces it. Otherwise
     create it — the command does nothing where the file exists:
     ```bash
     [ -e .claude/rules/project-annotations.md ] || cp "$KIT"/starter-kit/rules/project-annotations.md.template .claude/rules/project-annotations.md
     ```
     Then look at what you had filled in:
     ```bash
     diff -u "$KIT"/starter-kit/rules/comments-and-annotations.md .claude/rules/comments-and-annotations.md
     ```
     Among the lines the kit itself changed, the diff shows your rows and
     pointer values: put each into `project-annotations.md`
     ([how](#adopting-the-comments-and-annotations-rule)), re-reading them as
     you go — they describe the project as it was on the day of the install.
     Then take the kit's rule
     (`"$KIT"/starter-kit/upgrade-rules.sh --apply comments-and-annotations`)
     and copy its reference file over
     `docs/rule-reference/comments-and-annotations.md`; if you had filled
     pointers into the reference, they are in your file now. Run
     `make constitution`: it names every `<fill in: …>` still open. From the
     next upgrade on, this rule is taken like the others. A line for
     `project-annotations.md` in your constitution's rule index helps a
     reader find it and is yours to add or leave: the rule names the file
     either way.

     *Not moving.* Your filled-in rule keeps working. Merge the kit's changes
     into it by hand, as before, at this upgrade and the next; `--apply`
     would reset your rows, which is why it replaces only rules you name.
   - **The other rules are used as shipped.** For each one that differs and
     that no commit of yours has changed (`git log --oneline -- <file>`),
     take the kit's text — naming them, because nothing is replaced that you
     did not name:
     ```bash
     "$KIT"/starter-kit/upgrade-rules.sh --apply <rule> [<rule>…]
     ```
     `<rule>` is a rule's name without `.md`, as the listing printed it. Leave
     out every rule you edited — `documentation` and
     `versioning-and-changelog` invite you to add your own locations — and
     merge those by hand: `--apply` replaces the whole text of a rule you
     name, and only git brings the old one back.
   - **The reference files are the kit's.** Of the ones that the second command
     listed, copy each that no commit of yours has changed; step 7 refuses while
     one is still the older kit's:
     ```bash
     cp "$KIT"/starter-kit/rules/reference/<file>.md docs/rule-reference/
     ```
     Merge one that you changed by hand: the comments reference, if you had
     filled pointers into it and are not moving them.
4. **Leave what is yours.** The constitution (`CLAUDE.md`, `AGENTS.md` or
   `.github/copilot-instructions.md`), `Makefile`, `registries.json`, the CI
   workflow, the workspace changelog, and every changelog fragment,
   knowledge-base entry and decision record are never replaced. Some of yours
   started as kit skeletons, and a fix to a skeleton reaches you only by
   hand. For Copilot, update older rule links in `.github/copilot-instructions.md`
   from `docs/agent-rules/…` to `../docs/agent-rules/…`. Run `make constitution`
   to check the links from the recorded tool's entry point. For the other skeletons,
   compare them and take what applies:
   ```bash
   diff -u changelog.d/README.md "$KIT"/starter-kit/changelog.d/README.md
   diff -u docs/DEBUGGING-KNOWLEDGE-BASE.d/README.md "$KIT"/starter-kit/docs/DEBUGGING-KNOWLEDGE-BASE.d/README.md
   diff -u Makefile "$KIT"/starter-kit/Makefile.template
   diff -u .gitattributes "$KIT"/starter-kit/gitattributes.template
   diff -u .claude/hooks/session-start.sh "$KIT"/starter-kit/hooks/session-start.sh.template
   diff -u .claude/settings.json "$KIT"/starter-kit/settings.json.template
   diff -u .claude/workspace-changelog/README.md "$KIT"/starter-kit/workspace-changelog/README.md
   diff -u .github/workflows/lint.yml "$KIT"/starter-kit/ci/lint.yml.template
   diff -u .github/workflows/agent-feedback.yml "$KIT"/starter-kit/ci/agent-feedback.yml.template
   ```
   (In `.gitattributes`, take the five lines that end in `eol=lf`: without them
   no gate starts in a checkout made with `core.autocrlf=true`. Take the slash in
   front of `/CHANGELOG.md` too, if other folders have a `CHANGELOG.md`: without it
   `merge=union` holds for those as well, and no gate reads them.
   The Makefile only if the kit installed it: up to 5.0.0 its `make test` ran
   the kit's own suites and passed, whatever your project's tests said.
   `agent-feedback.yml` only if you chose the weekly digest.
   The workspace-changelog README only with the Level-4 layer, and under
   `docs/` on the other tools. The two before it on Claude Code only, and the
   hook only if your install has one: kits up to 3.0.1 installed and registered that skeleton, and it is
   yours to keep, fill in or remove together with its `SessionStart` entry.
   Newer kits ship it as a template in `docs/agent-templates/` and register
   nothing.
   `registries.json` is not in this list, because the installer writes it from what
   it finds. A new install now declares its changelog with
   `"assemble": "at-release"`: the entries wait in `changelog.d/` until a release
   writes them into `CHANGELOG.md`, and two open pull requests no longer conflict in
   it on GitHub. Yours goes on as before. To have the same, add that line to the
   changelog's entry in `registries.json` and take the newer
   `changelog.d/README.md`, which describes it; step 6 does the rest. The pull
   requests open at that time conflict there one last time.) Three more came from a kit template:
   the constitution, and the hand-written preamble above the generated region
   of `CHANGELOG.md` and of the knowledge base. A change to one of those is
   named in the kit's changelog.

   On Codex, Cursor and GitHub Copilot an install made by kit 5.0.0 or earlier
   had no skills; step 1 added them to `.agents/skills/`. To have the typed-link
   gate and `make graph-impact` read that directory, your own skills there
   included, add this as the first entry of `registries.json`, or put its
   patterns into the `graph` entry you have:
   ```json
   "graph": {"nodes": {"SKILL": [".claude/skills/*/SKILL.md", ".agents/skills/*/SKILL.md"], "AGENT": [".claude/agents/*.md", ".cursor/agents/*.md", ".github/agents/*.agent.md"]}},
   ```
5. **Chain any new gate into your lint target.** If you keep your own
   Makefile, its `lint:` line must name every gate the kit installed —
   `registry-drift registry-ids kb-shape graph-links ci-lint-coverage`. The
   coverage gate holds you to all five now; it used to check three, so a
   `lint:` line without `kb-shape` or `ci-lint-coverage` passed and no longer
   does. `constitution` is the one target `registry.mk` defines that is yours
   to add or leave ([The constitution check](#the-constitution-check)).
6. **Run `make registry-generate`, then `make lint` and `make registry-test`,
   and fix what they report.** The first writes the generated files as this
   kit's tools do. Each failure of `make lint` names the file, the line and the
   fix; `make registry-test` runs the kit's own tests. If your repository had no `scripts/graph_tool.py`
   before step 1, expect one kind: a check script whose header still reads
   `# Enforces: <rule> — see <file>` must name its rule as a token,
   `# Enforces: RULE:<name> — <what it checks>`.
7. **Record the kit you are now on.** The installer wrote
   `.starter-kit-version` on your first install and has not touched it since:
   step 1 adds files and upgrades none. This command does, once the files
   bear it out:
   ```bash
   "$KIT"/starter-kit/kit-status.sh --record
   ```
   It refuses, and names the files, while one of the kit's files is still the
   older kit's or is missing without being listed in `.starter-kit-declined`.
   The templates in `docs/agent-templates/` count too; step 2 says how to
   refresh them. A file you changed yourself is accepted and named, and stays listed as
   "changed here" in every later report. An install from before kit 3.1.0 has
   no record; this step gives it one.

`scripts/tests/test-upgrade.sh` in the kit runs these steps as written
here — against an install shaped like 1.x and, where the kit's history has the
tag, against a real 1.1.0 install — and checks that what is yours comes out
byte for byte as it went in.

Commit the upgrade on its branch, like any other change. It needs no
changelog fragment — your changelog describes your project, not its agent
workspace — and, where you keep one, a file in the workspace changelog.

## Which kit is installed

A first install writes `.starter-kit-version` at the root of your repository:

```text
version: 3.1.0
commit: 4f0c…        the kit commit the files came from
tool: claude
```

Two things write it: the installer, on a first install, and
`kit-status.sh --record`, as the last step of an upgrade. A re-run of the
installer never changes it, and you do not edit it. It is a claim, and the
report checks it against the files every time:

```bash
make kit-status                                   # what the record says
make kit-status KIT=../agentic-engineering-starter-kit   # the report, against that checkout
```

The second form runs the kit's `starter-kit/kit-status.sh`, which stays in the
kit like the installer. It rebuilds what the recorded kit and the kit in
`KIT` would each install, with each kit's own installer, and compares your
copies of the kit's files with both. It prints:

| Part | What it says |
|---|---|
| `Recorded` / `Available` | The release and commit your repository records, and the ones of the checkout in `KIT` |
| `Verdict` | Up to date; a newer kit is available; a **partial** upgrade — some files already the newer kit's, the record rightly still the older one; or the checkout is older than the record |
| What changed in between | The kit's changelog entries after the recorded release, per release: **BREAKING** entries first, then Added, Changed, Fixed |
| The kit's files | `older kit's` — untouched since the record, replaced by upgrade steps 2 and 3; `changed here` — neither kit's text, yours to merge or keep; `missing`, `declined`, `retired` |

It uses no network: "available" is whatever the checkout in `KIT` has, so
`git -C "$KIT" pull` is how it learns of a newer release.

**No record.** An install from before kit 3.1.0 has none. The report says so,
names the release whose files yours match best, and prints the command that
records it (`kit-status.sh --record --as v3.0.1`). Or finish an upgrade first:
step 7 records the kit you end up on.

**A record the files contradict** — edited by hand, or the files reverted —
is reported as one that does not hold, with the release the files match.

**Being told about a newer release.** `bootstrap.sh --with-upgrade-notice`
(or yes to the installer's question at a terminal) installs
`.github/workflows/kit-upgrade-notice.yml`. Once a week it lists the kit's
release tags over the network and, when one is newer than the record, opens an
issue labelled `kit-upgrade`. It downloads no code of the kit's and can write
to issues only. Like the weekly digest it uses the network, so it is never
installed unasked; list its path in `.starter-kit-declined` and the installer
stops asking. If you install from a fork, set `KIT_REPOSITORY` in
the workflow.

## Load classes of the rules (Claude Code)

Claude Code loads a rule file with no header into every session. A rule whose
file opens with a `paths:` header is loaded when a file matching one of its
patterns is read or edited. Three of the kit's rules are about particular
files, so the installer writes that header — on Claude Code, and onto rules
it installs in that run, never onto a file that was already there:

| Rule | Loads | Bound to |
|---|---|---|
| `working-principles`, `documentation`, `project-annotations` | every session | — |
| `shared-registries` | on a registry file | every fragment directory and artifact `registries.json` declared when the rule was installed, and `registries.json`, `registry.mk`, `.gitattributes`, `.registry-id-duplicate-allowlist`. Add a line when you declare a new registry |
| `versioning-and-changelog` | with `--source-paths`: on source and changelog files. Without: every session | your source globs, and the changelog's fragment directory and artifact |
| `comments-and-annotations` | with `--source-paths`: on source and build files. Without: every session | your source globs, and `.github/**`, `.claude/hooks/**`, `Makefile`, `registry.mk` |

```bash
./starter-kit/bootstrap.sh --target /path/to/your-repo --tool claude --source-paths 'src/**,scripts/**'
```

Where a project's source is, the installer does not guess: without
`--source-paths` the last two load into every session. One glob per comma,
relative to the repository root; write a brace alternative out as two globs
and a directory as `src/**`. The flag binds rules the run installs: on a
re-run the rules are already yours, and the installer says which it left
unbound.

The header is yours once written. This is what one looks like — add it by
hand to bind a rule later, or to bring an existing install to these classes:

```markdown
---
paths:
  - "src/**"
  - "changelog.d/**"
  - "CHANGELOG.md"
---

# Versioning & Changelog Rules
```

Four things to know before relying on it:

- **A bound rule arrives after the first matching access**, not before it.
  What holds until then is the rule's one line in the constitution's
  Non-Negotiable Rules table, so keep that line for every rule you bind.
- **A change through the shell brings no bound rule.** Claude Code loads one
  when the agent uses its Read, Edit or Write tool on a matching file, or
  shows one file with `cat` or `head`. After `sed -i` or a heredoc it does
  not, and small changes are often made that way. The rule's line in the
  constitution is what holds then.
- **Binding the comments rule narrows when its full text is in context, not
  where it applies.** The rule covers documents and prompts as well as
  source. In a session that touches only documents the constitution's line is
  what the agent has; if your project's main work product is prose, bind the
  rule to those paths too, or leave it unbound.
- **A header Claude Code cannot parse is ignored without a message**, and the
  rule then loads into every session. A session that is already running has
  been seen to keep the rules it started with — observed, not documented by
  the tool. So check in a **new** session, with the
  `rule-load-check` skill: it lists what is in context before anything is
  read, reads one file per load class, and backs each claim with a quoted
  last line that is then compared with the file.

On the other tools the agent opens a rule of the kit because the constitution
links to it, and `--source-paths` does nothing. Leave the kit's rules in
`docs/agent-rules/` there: the installer, `upgrade-rules.sh` and
`kit-status.sh` look for them only in that place. A rule of your own can load
by path. Cursor reads it from `.cursor/rules/<name>.mdc` (`globs`), GitHub
Copilot from `.github/instructions/<name>.instructions.md` (`applyTo`).

## Declining what the kit installs

The installer adds whatever is missing. That is what makes a re-run an
upgrade step, and it is also why deleting a file of the kit's is not enough:
the next run cannot tell "deleted on purpose" from "new in this kit", and
puts it back. To keep something out, list its path in `.starter-kit-declined`
at the root of your repository — before the first install, or after deleting
the file:

```text
# one path per line, relative to the repository root; a reason after '#'
.claude/skills/semver/           # the organisation plugin ships it
.claude/skills/prompt-enhancer/  # same
```

A listed file is not installed; a listed directory covers everything beneath
it. To leave a skill out, list its directory. The installer reports each as
"declined" under "Skipped", and never writes to the list. The list is yours and
states an intent — it is not a record of what is installed:
`.starter-kit-version` names the kit, not the files (ADR-0024 in the kit's
repository).

One file is held back without being listed: `project-annotations.md`, where
the comments rule it belongs to was already in the repository. That rule may
carry your rows, and upgrade step 3 creates the file as part of moving them.

Declining a file that other installed files depend on is yours to reconcile:
a rule that a `Related:` line names makes `make graph-links` fail on that
line, and a gate script that `registry.mk` runs makes its target fail. Both
say which file is missing.

## Troubleshooting

| `make lint` says | What it means | Do this |
|---|---|---|
| `<file>:<line> — … link 'RULE:x' resolves to nothing` | A typed link names an artifact that was renamed, deleted or never written | Fix the citing line; the message lists the names that exist. `make graph-impact NODE=RULE:x` shows what cites an artifact *before* you rename it |
| `./scripts/check-….sh: Permission denied` | The scripts were committed without the executable bit, from a checkout where `core.fileMode` is false, as on Windows | `git add --chmod=+x` for the kit's files under `scripts/` and `.claude/hooks/`, and commit. A first install prints the command |
| `check-<gate>.sh is installed but 'lint' never runs it` | Your own Makefile does not chain a gate the kit installed. All five are held: `registry-drift`, `registry-ids`, `kb-shape`, `graph-links`, `ci-lint-coverage` | Add the target the message names to the `lint:` prerequisites |
| `STOP: … already has an agent workspace of its own` (installer) | A first install found agent instructions, rules or skills the kit did not write | Follow the Harmonize track in `SETUP-PROMPT.md`; once the user approves installing beside them, re-run with `--alongside-existing`. Nothing was written |
| `this kit is inside the project it would install into` (installer) | The kit was cloned or copied, as a whole repository, into the target | Clone it outside the project and run it from there; remove the copy inside. Nothing was written |
| `does not link this rule` (`make constitution`) | The recorded tool's entry point has no link to this rule | Add the link to the named file. Use `docs/agent-rules/…` in `AGENTS.md` and `../docs/agent-rules/…` in `.github/copilot-instructions.md` |
| `more than one agentic tool is set up … no --tool was given` | The installer found the files of several agent tools and nobody to ask | Re-run with `--tool` naming the one to install for. Nothing was written |
| `link '…' names a file that does not exist` or `unfilled placeholder '<…>'` (`make constitution`) | The constitution points at a file that does not exist, or it or `project-annotations.md` still has template text in it | Write the file, fix the link or delete the line; replace the placeholder or delete the row. Angle brackets that are meant to stay go in backticks |
| `CHANGELOG.md is out of date with changelog.d/` | A fragment was added or changed and the file was not regenerated, or somebody typed into the generated part | `make registry-generate`, and commit the result with the fragment. If the message says `BEFORE YOU REGENERATE`, first move the lines it names into a fragment: regenerating deletes them |
| `This branch has conflicts that must be resolved`, for `CHANGELOG.md` (GitHub), and git here reports none | GitHub decides without `merge=union`: of two pull requests that each add an entry, the second one conflicts there | On the branch: `git fetch origin && git merge origin/main`, `make registry-generate`, commit, push. `"assemble": "at-release"` for the changelog in `registries.json` ends it, and a new install has that: see "The hosting platform decides without `merge=union`" in `docs/rule-reference/shared-registries.md` |
| `still contains the template placeholder` | A fragment created by `registry_tool.py new` was not filled in | Fill in the fields, or delete the fragment |
| `no '## [Unreleased]' … heading to adopt under` | The changelog has no section for what is not released yet, often because a release tool writes the file | Add the line `## [Unreleased]` above the newest version and run `adopt` again. Or leave the file to the tool: delete the `changelog` registry from `registries.json`, the line for `CHANGELOG.md` from `.gitattributes` and the directory `changelog.d/`, list `changelog.d` in `.starter-kit-declined`, and say in the constitution where changelog entries come from |
| `… is named by date, and this registry numbers its records` | A fragment was named `YYYY-MM-DD-<slug>.md` where `registries.json` declares `"id_scheme": "numeric"`. At width 4 it would be read as record number `<year>` | Rename it to the numbered form the message shows; `registry_tool.py new --registry <name> --title "…"` allocates the number. If the records really are date-named and the declaration is wrong — an install made before this was fixed — set `"id_scheme": "slug"` for that registry |
| `duplicate identifier … claimed by 2 fragments` | Two branches took the same number | Rename the fragment that has not been merged yet. Never renumber one that has |
| `python3: command not found`, `Python was not found`, or `no Python 3.9 or newer found` | Python has another name on this machine, or is older than 3.9. From the installer: nothing was written | Nothing the kit runs or tells you to type names `python3`. A rule, skill or README installed from an older kit still may: run that command as `./scripts/python.sh scripts/…`, and take the newer file (upgrade steps 2 and 3). `./scripts/python.sh --which` prints the interpreter it found; `PYTHON=/path/to/python` names one |
| `these 'lint' sub-targets run in no workflow` | A check is in the Makefile and in no CI step the gate can read: only a `run:` step of a workflow that a push, pull request or merge queue triggers — or of a reusable workflow one of those calls by a local path — counts, in the repository root, with `make` as the command or behind `xvfb-run`. A `make` behind `sh -c`, a script, or an `xvfb-run` option the gate does not list is not read | Have that workflow run `make lint`, the aggregate target. Behind `xvfb-run`, the gate reads `-a` and `-l`, `-e`, `-f`, `-n`, `-p`, `-s` and `-w` with their value as the next word, and the long forms, a value joined with `=` (`--server-args=ARGS`). The lines under "Read and not counted" say what was seen and why it did not count |

### Your own formatter rejects the kit's files

Prettier, Biome and markdownlint check a whole repository by default, so they
reject Markdown and JSON files that the kit installed. Exclude those files. Do
not reformat them: a reformatted file counts as changed by you, and the next
upgrade asks you to merge it by hand. The rules also get longer, because
Prettier pads their tables, and an agent reads them in every session.

For Prettier, add these lines to `.prettierignore` (tested with 3.10):

```text
.claude
.agents
docs/agent-rules
docs/agent-templates
docs/rule-reference
docs/DEBUGGING-KNOWLEDGE-BASE*
changelog.d
CHANGELOG.md
registries.json
```

Biome 2 takes the same paths in `biome.json`, under `files.includes`, each
with `!` in front and after a first entry `"**"`. markdownlint-cli reads them from
`.markdownlintignore`. markdownlint-cli2 does not read that file: it takes them
from the list `ignores` in `.markdownlint-cli2.jsonc`, a directory as
`changelog.d/**`. The constitution and `.github/workflows/lint.yml` are your own
files: format them like the rest of your project.

The kit's Python files need nothing: they carry the lines that make Ruff,
Black, isort, Flake8, mypy and pyright leave them out. pytest is the exception:
started at the root, it runs the kit's own tests too, and a project without a
test of its own passes. `pytest --ignore=scripts/tests` leaves them out, and a
coverage figure then counts your code alone.

## The constitution check

`make constitution` reads the constitution — `CLAUDE.md`, `AGENTS.md` or
`.github/copilot-instructions.md`, whichever the repository has — and
`project-annotations.md` beside the rules, and fails, with the file and line,
on these things:

| It reports | For instance |
|---|---|
| A relative Markdown link to a file or directory that does not exist | A rule that was renamed without its index line; the example lines for `testing.md` and `security.md` that the template of kit 5.0.0 and older had |
| A template placeholder nobody filled in: `<…>` that opens with a letter and contains a space, outside code | `<Project Name>`, `<test command>`, `<one line for each rule file you add …>`, and every `<fill in: …>` of `project-annotations.md` |
| A missing entry point for the recorded tool, or a rule under `docs/agent-rules/` missing from the active rule index on `agents`, `cursor` or `copilot` | On an `agents` install, a rule linked only from `CLAUDE.md` is missing from `AGENTS.md` |

It also prints a `NOTE`, and passes, where `CLAUDE.md` stands beside an
`AGENTS.md` it does not import: Claude Code then reads only the first.

`make lint` checks neither. The typed-link gate resolves `Related:`,
`Enforces:` and `Hands off to:` lines, not ordinary links, so a constitution
can be committed half filled in with every gate green — which is what this
check was written after.

What it leaves alone, on purpose: anything inside a fenced block or
`backticks` (`--title "<symptom>"`, `RULE:<name>`), HTML tags and comments,
autolinks, a single word in angle brackets (`Option<T>`), web links — and
every other file. The rules the kit ships and `docs/rule-reference/` are full
of `<IDENTIFIER>` shapes that are the point of those documents. The one file
read beside the constitution is `project-annotations.md`, because it starts as
a template the project fills in, like the constitution itself.

It ships **unchained**: `lint` does not run it. A check that is on by default
and can fail a constitution that passed yesterday is a breaking change for
every repository that upgrades, and whether to hold your constitution on
every pull request is your decision. To do so, add the target to your own
line — nothing else is needed:

```make
lint: registry-drift registry-ids kb-shape graph-links ci-lint-coverage constitution <your existing prerequisites>
```

Other files can be checked the same way by naming them:
`./scripts/check-constitution.sh docs/PLAYBOOK.md`.

## The workspace-graph hook (Claude Code)

The typed links are only useful to an agent that looks them up. On Claude Code
the kit does the looking, with one hook registered for two events in
`.claude/settings.json`:

| When | What the agent gets |
|---|---|
| After it edits a file (`Edit`, `Write`) | If another artifact cites the file, or the file now carries a link that resolves to nothing: the citing files and lines. For any other file: nothing |
| When it ends its turn | If a typed link no longer resolves — a rename done through the shell, say — the turn is held once and the failure is handed back, so the break is repaired or reported before "done" |

You do nothing, and mostly see nothing: the hook is silent unless it has
something to say, and it says each distinct thing once per session. It is
context, not a gate — `make lint` stays the gate, it never changes a file, and
when it cannot do its job it ends silent. It runs only the graph tool of your
own repository — the one `$CLAUDE_PROJECT_DIR` names: an edited file in a
worktree of it is judged by that worktree's graph, a file in any other
repository — a clone the agent was asked to look at, or a submodule — by
nothing. A submodule that carries the kit keeps its own `make lint` as the gate.

| To | Do this |
|---|---|
| Switch it off for one run | `WORKSPACE_GRAPH_HOOK=off` in the environment |
| Let Claude Code review pull requests in CI | Add `--settings '{"disableAllHooks": true}'` to its arguments. Hooks are code from the checkout. Where that is a pull request, its author decides what they run, with the job's secrets and without a question. `WORKSPACE_GRAPH_HOOK=off` is not enough: the scripts start before it is read, and a pull request can add a hook of its own to `.claude/settings.json` |
| Remove it | Delete the `PostToolUse` and `Stop` entries that name `workspace-graph.py` from `.claude/settings.json` |
| Have it in every session | Start Claude Code in the repository's root. A session started in a subfolder does not read the root's `.claude/settings.json`, so the hook does not run there |
| See why it said nothing | `WORKSPACE_GRAPH_HOOK_DEBUG=1`; the reason goes to the hook's stderr |
| Run it on a machine where Python is not `python3` | Nothing: both entries start it through `scripts/python.sh` |
| Use it where the kit's scripts are not in `scripts/` | Add `--tool <path to graph_tool.py>` after the event in both entries: `… workspace-graph.py post-edit --tool tools/kit/graph_tool.py`. The path is relative to the repository and must stay inside it |
| Add it to a repository installed before it existed | Re-run `bootstrap.sh`: it adds the hook file and prints the two entries to put in your `settings.json`, which it never edits |

In its manual mode Claude Code asks you before it edits a file under
`.claude/`, a rule for instance. In auto mode a second model decides instead
of you. The hook runs after the edit, so after that decision. The other three
tools get the same answer on demand, from
`./scripts/python.sh scripts/graph_tool.py note <file>`.

### The same hook in Codex and in Copilot CLI

The installer does not add the hook there (ADR-0034 in the kit's repository
says why). By hand it is two files. In your project, with `KIT` set to your
checkout of the kit:

```bash
cp "$KIT"/starter-kit/hooks/workspace-graph.py scripts/workspace-graph.py
```

Then save this as `.codex/hooks.json` for Codex. For Copilot CLI save it as
`.github/hooks/workspace-graph.json`, with the line `"version": 1,` below the
first brace. Codex refuses a file that has that line.

```json
{
  "hooks": {
    "PostToolUse": [
      {
        "matcher": "apply_patch|Edit|Write",
        "hooks": [
          {
            "type": "command",
            "command": "cd \"$(git rev-parse --show-toplevel)\" && ./scripts/python.sh scripts/workspace-graph.py post-edit || true",
            "timeout": 20
          }
        ]
      }
    ],
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "cd \"$(git rev-parse --show-toplevel)\" && ./scripts/python.sh scripts/workspace-graph.py stop || true",
            "timeout": 30
          }
        ]
      }
    ]
  }
}
```

Keep the `|| true`. Without it, a missing script would make Codex continue the
turn again and again.

| Tool | When the hook runs |
|---|---|
| Codex | In a project you trust, once you have reviewed the hook with `/hooks`. Each person does this, and again when the entry changes. Until then Codex skips the hook, and `codex exec` does not say so |
| Copilot CLI | In a folder you trust. On a Claude Code install you need none of this: Copilot CLI runs the hook in `.claude/settings.json` too |

This was run with Codex 0.180.0 and Copilot CLI 1.0.129. It was not tried with
Copilot outside its CLI, or with Cursor, whose hooks have a format of their
own. Copy the script again when you upgrade the kit, because `kit-status.sh`
does not list it.

## Adopting the comments-and-annotations rule

The rule is used as shipped: edit nothing in it. What only your project can
say about it goes into a file of your own beside it, `project-annotations.md`
(`.claude/rules/` on Claude Code, `docs/agent-rules/` on the other tools),
which the installer leaves as a template. Four of its answers are written for
a project that uses the kit's registries and gates: check that they are true in
yours. The other two are a `<fill in: …>`, because only your project has the
answer: a ticket's shape and your own markers. Fill them in once, right after
bootstrap; `make constitution` names the ones still open.

1. **The pointers.** The rule and its on-demand examples
   (`docs/rule-reference/comments-and-annotations.md`) name a decision record,
   a knowledge-base entry, a ticket and a gate by a pointer in angle brackets.
   The first table of `project-annotations.md` says what each one is here:

   | Pointer | What belongs there |
   |---|---|
   | `<DECISION-RECORD-ID>` | the identifier shape `registries.json` declares for decision records — `make registry-list` prints it (the date-slug form on a fresh install, their own numbers where existing records are numbered). No `adr` registry, because decisions are recorded elsewhere: say where, and how one is cited |
   | `<KB-ENTRY-ID>` | the identifier shape it declares for the debugging knowledge base |
   | `<TICKET-ID>` | your tracker's reference shape (an issue number, a ticket key). No tracker yet: use your hosting platform's issue-number shape (`#123`), so a TODO still names something that can exist |
   | `<tool-or-gate>` | the lint gate that parses your markers, and any gate that checks front-matter presence. None of your own yet: `make lint`, which runs the kit's gates |
   | `<EVAL-RECORD-ID>` | wherever your project records evaluation evidence for prompts, or "none" |

   If you write a shape down, copy it exactly as `make registry-list` prints
   it, in backticks. The date-slug form ends in `<slug>`, and that
   angle-bracket token is part of the shape, not something left to fill.
2. **The protected shapes of your project.** The rule names the markers the
   kit's own tooling parses and the kinds a project adds; its reference has
   both as tables. Which of those your project has goes into the second table of
   `project-annotations.md`. Grep your own tooling once for the tokens it
   reads out of comments and list each one — a marker is anything a linter, a
   build step, a test runner, a template engine or a CI script matches on:

   ```bash
   # once, from the repo root: which comment tokens does my tooling read, and how often?
   git grep -hoE 'noqa|type: *ignore|pragma:? +[a-z]+|nolint|eslint-disable[a-z-]*|prettier-ignore|@ts-[a-z-]+|<!-- *[a-zA-Z-]+ *-->' \
     -- . ':!.claude' ':!.agents' ':!docs/agent-rules' ':!docs/rule-reference' ':!scripts/tests' | sort | uniq -c
   ```

   Adapt the pattern to the tools you actually run; the point is the list, not
   the command. Every shape that turns up is configuration, not commentary, and
   gets a row with the gate that reads it in the last column. Once the install
   is committed, the kit's scripts add a few `noqa`, `pragma: no` and
   `type: ignore` of their own. **Nothing of your own turns up:** that is a valid
   answer for a project with no linter directives yet. Write the sentence the
   template offers — none yet, a row is added when a tool starts reading a
   comment — instead of inventing a marker.

The rule and its reference keep their angle-bracket tokens: the pointers are
notation that `project-annotations.md` resolves, and `<product>`, `<vendor>`,
`<regulation>` and `<TIER>` inside the examples are illustrative. A
leftover-placeholder grep for `<` therefore still hits both files; neither is
yours to clean. The rule is deliberately ungated — its enforcement section
says why — so there is no script to wire into `make lint`.

## Conventions the templates assume

- **Self-containment (load-bearing).** Every portable artifact — a skill
  directory with its own `references/`, `scripts/`, `tests/`; an agent or
  command as a single file — must be copyable on its own, with no path
  dependency on the rest of this kit. Inside a portable artifact, name a
  companion artifact rather than hard-coding its repository path.
  Target-*project* paths (where an artifact reads or writes in the adopting
  repo) stay explicit. This is what keeps a future plugin conversion
  mechanical — see `docs/adr/adr-0001-repo-canonical-plugin-as-future-channel.md`.
- An umbrella lint target (`make lint` or equivalent) that CI runs on every PR —
  every `check-*` script gets chained into it, **and CI invokes that aggregate
  target rather than re-listing its parts**. A workflow that enumerates
  sub-targets drifts away from the Makefile one PR at a time, silently, until
  checks the rule files call enforced have not run in months.
- **Files that many PRs append to are authored one entry per file.** Changelogs,
  knowledge bases, decision records and their kin conflict on every concurrent
  pair and hand two branches the same identifier without either noticing. The
  kit ships the fragment layout, its generator and its gates as day-1 defaults
  because retrofitting is cheap while the registries are empty and expensive
  once their identifiers are cited.
- **Artifacts cite each other with typed links, and the links are resolved.**
  A check script names the rule it enforces (`# Enforces: RULE:<name>`), a
  knowledge-base entry the rule that now prevents its bug (a `Related:` line),
  a skill what it hands work to (a `Hands off to:` line). A token names a
  file, not a path, so it holds in every tool layout. `make lint` fails on a
  link that names nothing, and `make graph-impact NODE=<KIND:name>` lists what
  cites an artifact before you rename, delete or rewrite it (guide § 3.12).
  On Claude Code a hook hands the agent that list, unasked, after a change
  with the Edit or Write tool.
- PR-only trunk: agents never commit to the default branch.
- Placeholders are written `<like-this>`; grep for `<` after filling in a template
  to catch leftovers.
