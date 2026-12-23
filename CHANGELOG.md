# Changelog

All notable changes to this project are documented here, following
[Keep a Changelog](https://keepachangelog.com/en/2.0.0/) and
[Semantic Versioning](https://semver.org/spec/v2.0.0.html) — the same
conventions this kit ships as a default rule.

The `[Unreleased]` section is generated from `changelog.d/`. Add a bullet by
creating a file there rather than editing this file:

```bash
starter-kit/scripts/python.sh starter-kit/scripts/registry_tool.py new --registry changelog \
  --category added --title "What an operator will observe"
make registry-generate
```

Released sections are immutable — errata go under a new `[Unreleased]` bullet.

## [Unreleased]

<!-- BEGIN GENERATED: changelog — do not edit inside this region. Add a file under changelog.d/ and run `make registry-generate`. -->

<!-- category: Added -->

<!-- category: Changed -->

<!-- category: Deprecated -->

<!-- category: Removed -->

<!-- category: Fixed -->

<!-- category: Security -->

<!-- END GENERATED: changelog -->

## [5.1.0] — 2026-12-23

<!-- category: Added -->
### Added

- `make constitution` prints a note where a `CLAUDE.md`, at the root or in `.claude/`, does not import the `AGENTS.md` at the root, because Claude Code then reads only `CLAUDE.md`. The exit status does not change. The remedy is the line `@AGENTS.md` in `CLAUDE.md`, or `@../AGENTS.md` in `.claude/CLAUDE.md`.
- Where a workflow of the project already has a job called `lint`, the installer
  names that file. The kit's workflow has a job of the same name, GitHub tells
  required checks apart by the job's name alone, and two of one name can block a
  merge. Rename one of the two, or move the steps of the kit's `lint.yml` into yours.
- Where the project has a `.github/workflows/lint.yml` of its own and no workflow
  runs `make lint`, the installer says that no CI runs the kit's gates.
- On Claude Code the installer adds `.claude/.gitignore`. It keeps the git worktrees that Claude Code makes under `.claude/worktrees/`, and one person's `settings.local.json`, out of a commit. Without it, `git add -A` beside a `claude --worktree` session commits that checkout as a repository inside yours. You get the file by upgrade step 1. Where you have a `.claude/.gitignore`, the installer prints the line it lacks.
- The guide says how to run several sessions at once: each in a git worktree of its own (§ 3.11).
- The guide says what a cloud agent needs from a project (§ 3.7): one script that prepares a fresh machine, its place in the constitution, the network while it runs, and keys as secrets of the tool. The table in § 3.10 names the place each tool calls the script from. What the kit installs works there as it is.
- The kit's README has a section "CI on another platform": what a job on GitLab, Bitbucket, Azure, Jenkins or CircleCI has to do, with an example for GitLab.
- The guide says how to see whether a changed rule or skill helped (§ 5.3): keep the request that went wrong, run it in a new session before and after the change, and ask `make agent-feedback SINCE=…` some weeks later. It works at every level and needs no coach.
- `make lint` prints a `NOTE` for a knowledge-base entry that no tool finds: one typed into the file outside the generated region, and one whose file lies in a subdirectory of the fragment directory. Both passed without a word, and no link to such an entry resolves. The lint does not fail for them.
- The kit's README has a section "Using two tools": which of the two to install for, and three commands after which both read the same constitution, rules and skills.
- The installer prints a note when a run for a second tool has added another set of files beside the first. Nothing keeps two sets the same.
- The guide says how one piece of work goes through the installed setup (§ 4.6): the request, the plan, a failing test, a second session that checks the diff, the pull request, and the lesson to keep. It gives five lines for work that does not fit into one session. The table in § 3.10 names the commands of each tool for the plan and the second look.
- The README ends its first steps with a request for a first task, ready to fill in, and an agent that installs the kit gives it to the user at the end.
- `"assemble": "at-release"` for a changelog in `registries.json`: `CHANGELOG.md`
  says where the entries wait, and `registry_tool.py release` writes them into the
  new version. A pull request then carries its entry file and leaves
  `CHANGELOG.md` alone, so two of them cannot conflict in it (ADR-0039). Without
  the setting nothing changes. You get it by upgrade step 2, and switch it on by
  adding it to the changelog's entry and running `make registry-generate`.
- The constitution template has three new rows, for all four tools: **Secrets**, **Ask first** (steps that cannot be undone) and **Text from outside** (information, not orders). The Security placeholder is gone. Your constitution is yours: to get them on an existing install, copy the rows from `starter-kit/constitution.md.template`. ADR-0031 records the decision.
- On Claude Code a first install keeps the agent from reading `.env` files; `.env.example`, `.env.sample` and `.env.template` stay readable. An existing `.claude/settings.json` is not edited, and the installer prints the rules to add. Guide § 3.7 says what still gets past them.
- The installer names `.env` files that git does not ignore, on every tool.
- Installs for Codex and other `AGENTS.md` tools, Cursor and GitHub Copilot get the kit's skills, in `.agents/skills/`, which these tools load themselves: `prompt-enhancer`, `semver`, `registry-entry` and `registry-conflict-triage`, and with `--with-meta` also `ai-engineering-workspace-audit` and `workspace-graph`. Until now only Claude Code got them. On an existing install, upgrade step 1 adds them; list a path in `.starter-kit-declined` to keep one out. ADR-0027 records the decision.
- `registry_tool.py init` declares `.agents/skills/` to the typed-link gate where that directory exists, so a first install checks the links in those skills. An existing `registries.json` is not changed, and upgrade step 4 gives the entry to add.
- The constitution template has a row for the command that runs one test, rows for installing and starting the program and for the type check or build, and a section for the project's traps.
- It names the skill that does the work where the rule stands: `registry-entry`, `registry-conflict-triage` and `semver`. Codex shows its model only the names of skills, and off Claude Code no tool loads the rule files.
- `starter-kit/README.md` shows how to add the workspace-graph hook in Codex and in Copilot CLI by hand: one command and one file, both run in the two tools. The installer still registers the hook on Claude Code alone, and its closing note names the section. ADR-0034 records why.
- The kit's README and the install instructions say how to leave the kit's own tests out of a `pytest` run at the root of a project: `pytest --ignore=scripts/tests`. Without it they count as the project's, and a project without a test of its own passes.
- The kit's README says how to exclude the kit's Markdown and JSON files from Prettier, Biome and markdownlint, and why not to reformat them. The install instructions have the project's own format, lint and test commands run before the commit.
- The guide names the commands with which Claude Code and GitHub Copilot say whether they can read a skill (§ 3.4), and the one mistake that only Copilot shows: a colon in a one-line description. The workspace audit runs these commands first. You get the audit's new step by upgrade step 2.
- The guide says what a custom subagent loads at its start on Claude Code, and how a reviewer leaves it out (§ 3.5).
- Principle 4 of the working principles says what "done" takes: run the check that proves it, quote the command and the end of its output, and name what was not run. It also says never to weaken a test, a lint rule or a type check to make it pass. Two questions at the end of the rule ask for both, and the constitution template has them in one line.
- The same principle asks for a second look at a change that is not small, by a session or subagent that has seen only the request and the diff. The guide says so from the first pull request on, and an installed project has no guide.
- A first install names the files that had changes nobody committed before it ran. `git add -A` afterwards took them into the commit of the install. `INSTALLING.md` now looks for such work before it makes the branch.

<!-- category: Changed -->
### Changed

- The working principles say what the plan on a ticket or pull request has to hold while the work goes on: what is done and the command that shows it, what was decided and why, and what comes next. You get this by upgrade step 3.
- `--with-meta` no longer installs `.claude/commands/ai-engineering-workspace-audit.md`, and the template `docs/agent-templates/_command-template.md` is gone. On Claude Code a skill is called as `/<name>` itself, and where a command file has the same name nobody reads the file: `/ai-engineering-workspace-audit` works as before. The guide (§ 3.6) says how to write a skill that only a person can start. In an existing install `kit-status.sh` lists the file as retired, and you can delete it (upgrade step 2). Command files of your own keep working (ADR-0032).
- `make graph-impact` and the workspace-graph hook count the tokens on every line of a `Related:`, `Enforces:` or `Hands off to:` list that is wrapped after a comma. Only the first line was read, so a file that cited an artifact further down was missing from its impact.
- `make graph-links` prints a `NOTE` for a token on such a further line that names nothing. The gate does not fail for it, because it passed until now.
- The `registry-entry` skill says to name the rule or check that a
  knowledge-base entry led to once more on a last line, `**Related:** RULE:<name>`.
  Without that line `make graph-impact` does not find the entry when somebody wants
  to delete the rule. You get this by upgrade step 2.
- The installer, its instructions and the guide say that Cursor has been called Grok Build since 30 November 2026. The name for `--tool` stays `cursor`, and the desktop app reads the same places as before. Its Terminal UI looks for a project's skills in `.grok/skills/`: the installer's closing text and the README have the command that links them there.
- A first install also stops where a project has rules, skills or subagents of its own in `.grok/`, and the workspace audit looks there too. A repository that has the kit is never stopped, so no upgrade is affected.
- The documentation rule asks to check a new or changed rule with the request that went wrong, in a fresh session. You get this by upgrade step 3.
- `make lint` in a fresh install runs the five gates and your project's tests, and no longer the suites that test the kit's own tools. Those tools change only with an upgrade. The suites took most of the time (19 seconds with them, 0.3 without, on one machine) and most of the output, which an agent reads after every run. `make registry-test` runs them: once after the install, after an upgrade, and after a change to one of the kit's scripts. An existing Makefile is not changed; upgrade step 4 shows the difference. ADR-0035 records the decision.
- `make test` in a fresh install is the project's own tests. It used to run the suites of the kit's own tools and pass, also in a project whose tests failed. You put the command under `test:` in the Makefile. Until then `make test` fails and says so, and `make lint`, which CI runs, stays green and ends with a note that none of the project's tests ran. The kit's suites are the target `registry-test`.
- For a repository with a Makefile of its own, the installer says that the project's targets for tests, linter and type check belong on the `lint:` line, because the installed workflow runs `make lint` and nothing else. `INSTALLING.md`, the setup prompt and the `Makefile` of a new install say the same: the constitution calls `make lint` every check, and it was green in a project whose linter failed.
- The constitution template has a line for the command that checks style and format.
- An existing Makefile is not changed. If the kit installed yours, upgrade step 4 shows the difference.
- A new `project-annotations.md` asks for two answers instead of six: what a ticket reference looks like, and which markers your own tooling reads out of comments. The other four are written down for a project that uses the kit's registries and gates; check that they are true in yours. An existing file is yours and stays as it is.
- In a new install the release assembles the changelog: `registries.json` says
  `"assemble": "at-release"` for it, and two open pull requests no longer conflict
  in `CHANGELOG.md` on GitHub (ADR-0041). Between two releases, what is new is then
  only in `changelog.d/`. A project without releases names them by date, or takes
  the setting out. A new `CHANGELOG.md` and `changelog.d/README.md` describe both
  ways. Your project keeps assembling with every change: no upgrade step adds the
  setting.
- The first install stops at skills of your own in `.agents/skills/`, as it does for the other places a workspace can be.
- An agent that is asked to apply the kit is sent straight to `INSTALLING.md`. Before, it went through `AGENTS.md`, whose section only pointed on.
- `INSTALLING.md` asks about the two weekly workflows in the report at the end, not before the first run. By then the user has seen what was installed, and a yes is one more run of the installer.
- The constitution template asks for no stack table: an agent reads the stack from the build files. The commands are a table of placeholders, so `make constitution` names the ones nobody filled in; `make dev`, which no install has, is gone. Every rule is complete in its row, and the list of rule files says for which work to open each. An existing constitution is yours and is not changed: compare it with `starter-kit/constitution.md.template` and take over what helps.
- The guide says what to do on the day a project needs an external tool (§ 4.5): ask first for a command-line tool, declare a server in the repository, write its key as a variable, and review the entry like a new dependency. The table in § 3.10 names the file for each tool.
- The guide opens with a reading path for newcomers, less than a quarter of its
  text, and links its sections. Its steps for a new and an existing project
  start with the installer, are numbered through, and name the command for a
  knowledge-base entry instead of a number to type.
- The changelog template links Keep a Changelog 2.0.0. The six categories and the
  file format are the same as in 1.1.0. Your own `CHANGELOG.md` stays as it is.
- The guide's directory tree (§ 3.1) names everything an install brings, and
  marks what comes later.
- The guide no longer calls a general reviewer shallow. It recommends one general review of every change, from the first pull request on, by a session or subagent that did not write it, and a specialist once the same kind of comment comes back.
- The steps the installer prints at the end are numbered as they apply to this project, and each works when you reach it. In a project with a Makefile, `make constitution` stood above the lines that define it, and `make lint` above the `adopt` command it needs. What can wait stands apart, under "When you need it".
- A project that keeps its own `CLAUDE.md` or `AGENTS.md` is no longer told to fill in the placeholders of a template it did not get. It is told to compare the two, and to change its own file only if the user agrees.
- The lines to add to an existing Makefile are only the ones it lacks. Your own `lint:` line stays as it is, because make runs what both lines name.
- Where the project already had a constitution, the installer says which parts of the kit's template your file may lack: the section `Debugging`, and the row of each rule that no session has loaded when it starts.
- Where the project already had a changelog or a knowledge base, the installer also prints a search for the lines that tell people to write into that file. After `adopt` each entry is a new file, and an instruction such as "update CHANGELOG.md" sends the next session the wrong way.
- Asked for a tool, or given a name it does not know, the installer lists the four names with what each stands for: `agents` is OpenAI Codex and every other tool that reads `AGENTS.md`. The README and `INSTALLING.md` say so too.
- The README begins with what the kit is and for whom, the one request that starts it, what lands in the project, how long it takes and how to go back. The commands for the script now name `--source-paths`: without it, Claude Code loads two more rules into every session.
- The README says that npm packs the kit's files with yours where `package.json` has no `files` list.
- The rules that a session always loads are a third shorter. A default install
  on Claude Code loads 547 lines before the first question where it loaded 770
  (with `--source-paths`: 360 where it was 421). `comments-and-annotations`,
  `documentation`, `shared-registries` and `versioning-and-changelog` are now
  the short form: every directive, the tables you act on, the checklist. The
  reasoning at length stands word for word in
  `docs/rule-reference/<rule>.md`, which no tool loads by itself (ADR-0028).
  You get this with upgrade step 3; copy the reference files too, two of them
  are new. If you edited one of these rules, merge it by hand.
- A bug earns a knowledge-base entry when its first explanation was wrong, when
  its cause was not where the symptom was, or when the first fix did not hold.
  The rules used to say "over 30 minutes to diagnose", which an agent cannot
  observe.
- A changelog bullet that breaks something for its reader opens with
  `**Breaking:**`, so whoever cuts the release sees it.
- The template for a new rule says when to open it with a `paths:` header.
- `working-principles`: a ticket comment that asks for more than you did is a
  question to you, not an order.
- The reference of `shared-registries` says what each field of `registries.json`
  means, and what happens without it: entries of a registry without `id_prefix`
  cannot be cited by a typed link.
- The kit's README says how to keep hooks out of a CI job in which Claude Code reviews pull requests: `--settings '{"disableAllHooks": true}'`. `WORKSPACE_GRAPH_HOOK=off` is not enough there.
- The lint workflow also runs on a push to a default branch called `master`. An install you already have keeps its workflow; to change it, add `master` to `branches:` in `.github/workflows/lint.yml`.

<!-- category: Deprecated -->

<!-- category: Removed -->
### Removed

- The line `"enabledMcpjsonServers": []` in the `settings.json` a fresh install gets. It had no effect. Your own file is not changed.

<!-- category: Fixed -->
### Fixed

- `make` without a target runs the first target it reads. With `include registry.mk` above your own targets, that was `registry-generate`, which rewrites the changelog. It is now your own first target again, or the `.DEFAULT_GOAL` you set, wherever in your Makefile the include line stands. In an installed Makefile a bare `make` runs `lint`. You get this with the newer `registry.mk` (upgrade step 2).
- `adopt --registry changelog` on a changelog without an `[Unreleased]` section, which is what release tools write, says both ways on: add the heading, or delete the registry and leave the file to the tool. A re-run of the installer no longer asks to adopt a changelog whose registry was deleted.
- The installer names a changelog the project keeps under another name (`HISTORY.md`, `CHANGES.rst`, `CHANGELOG.adoc`), beside which it installs `CHANGELOG.md`.
- A check script made from `check-convention.sh.template` finds its exception marker every time. It stopped reading `git log` at the marker, and in about one run in five the shell counted that as "no marker" and failed the lint. Existing scripts are yours: where one has `git log … | grep -q "\[<marker>\]"`, write `| grep "\[<marker>\]" >/dev/null`. The guide shows the same template.
- The typed-link gate no longer fails a document or a decision record whose `**Related:**` line holds only ordinary links, issue numbers or addresses, and no longer reads documents under `node_modules/`. A token on such a line is checked as before, and so is every line in a rule, skill, agent, command or script. For a line that is not the kit's, the message says how to name the files the gate reads.
- Where the project's file is `makefile` or `GNUmakefile`, which make reads before `Makefile`, the installer no longer adds a `Makefile` that is never read, and gives the two lines that chain the gates into yours. Where both files are there, it names the one that make reads. The coverage gate reads the file make reads. What it finds in one that is not called `Makefile` is reported and fails nothing before the next major version.
- Installed for Claude Code in a project with an `AGENTS.md` of its own, the kit switched that file off: Claude Code reads `AGENTS.md` by itself only while there is no `CLAUDE.md`. The new `CLAUDE.md` now ends with the line `@AGENTS.md`. The installer says so before and after, and names `AGENTS.md` files in subdirectories, which need the same. An install made before this release gets the note from `make constitution`.
- `bootstrap.sh` without `--tool` uses the tool that `.starter-kit-version` names. Before, a re-run on an install for Cursor took it for one for `AGENTS.md` readers, and one in a repository with the files of two tools stopped and asked, so the first upgrade step did not run as written.
- Two numbered knowledge-base entries that both landed under one number can be
  recorded as a pair in `.registry-id-duplicate-allowlist`, as the
  `shared-registries` rule says. `check-kb-shape.sh` did not read that file, so
  `make lint` stayed red, and its message forbade the only change left. It now
  accepts the recorded pair, still fails on a third entry with that number, and
  names the file where the pair belongs. You get this by upgrade step 2.
- The `registry-conflict-triage` skill renames an entry that has not landed yet.
  It used to search the whole repository for the identifier first, found it in
  the generated knowledge base every time, and so recorded a pair where one
  rename was enough. It now looks at what the branch itself adds. You get this by
  upgrade step 2.
- `registry_tool.py release` writes the new heading with the dash that the newest
  released one has: `## [1.2.0] - 2026-12-23` in a file that follows Keep a
  Changelog. It always wrote a long dash, and a script that looks for the older
  form did not find the section. Without a released heading it stays as it was.
- After a release the tool says when the version links at the end of the changelog
  need your hand: it leaves them alone, and no check noticed that the new version
  had none. The release checklist has the step too. You get this by upgrade steps 2
  and 3.
- On Codex, Cursor and GitHub Copilot the link gate finds a reviewer agent in `.cursor/agents/` or `.github/agents/`. A skill that hands its work to one failed `make lint` with "resolves to nothing". An existing install gets this with the entry for `registries.json` in upgrade step 4.
- `make agent-feedback` in a shallow clone says that older commits were not read, and how to fetch them. It used to report fewer points and nothing else. You get this by upgrade step 2.
- Where a kit cloned with `--depth 1` does not have the commit that an install records, `kit-status.sh` names the command that brings it. `git fetch --tags`, which it named, brings a released commit only.
- A comma too many or too few in `registries.json` ended every gate, and the workspace-graph tool, with a Python traceback that did not name the file. The message now says `registries.json:<line>` and what is wrong. A file that a Windows editor saved with a byte-order mark is read. You get this by upgrade step 2.
- `registry_tool.py adopt --registry changelog` moved the whole released history into the new `[Unreleased]` fragment when the version headings were not written as `## [1.2.0]`, and the next release would have published it again under its own number. Every version heading now ends the section: `## 1.2.0`, `# 1.2.0`, and the `### 1.2.1` some release tools write. A version that is underlined, bold or a `####` heading is named with the line to write in its place, and nothing is changed. The drift check reads the same headings. If your changelog went through this, restore `CHANGELOG.md` from the commit before the adoption, delete the `…-migrated-from-changelog.md` fragment and adopt again.
- `registry_tool.py adopt --registry changelog` no longer leaves `CHANGELOG.md` empty when a heading under `[Unreleased]` is not one of the registry's categories (`### Bug Fixes`): it names the line and changes nothing.
- It moves bullets that are indented (` * Add an export endpoint`). They were deleted, and the command reported success.
- It refuses an `[Unreleased]` section that holds text and no bullets, which it used to drop without a word. It keeps an unindented second line and a code block with their bullet, leaves comments, rules and link definitions in the file, and finds `## [Unreleased](link)` and `## [Unreleased] - <date>`.
- What stands in an HTML comment or a code block is no longer taken for a bullet, a heading or a knowledge-base entry. A hidden template under `[Unreleased]` was published with the next release. Where nobody closed the block, so that it goes on to the end of a later one, and the heading of a version or of an entry stands in it, `adopt` names the line and changes nothing. A block with no end in the whole file is read as text. In a knowledge base, a block above the first entry is only reported.
- `adopt`, `generate` and `release` write a file back in the line endings it has. They end a line at a newline only; a released bullet with the invisible character U+2028 in it was cut in two.
- `registry_tool.py adopt --registry debugging-kb` takes entries that are named by date (`## ISSUE-2026-11-14-flaky-login: …`) and keeps their names. It refused them and asked for a setting that did not fit. Where the entries and `registries.json` do not agree, it now names the setting that fits; where the entries have several forms, it says that they need one.
- It names a chapter heading between the entries (`# Frontend`) and changes nothing. The heading had become text of the entry above it, and the chapter's entries were sorted away from it.
- It keeps the line breaks and the blank lines of an entry as they were written.
- Where a changelog or a knowledge base has lost the two marker lines around its generated part, `adopt` puts them back, unless other text stands right next to the entries. In a changelog it had written every entry into a second file, so that each one stood there twice, with every check green. An entry that a file under the fragment directory holds already, word for word, is named, with that file, and nothing is changed.
- `registry_tool.py adopt` writes only after it has read everything. A refusal half-way left the fragments written so far, and the next try stopped at them with "already exists".
- `adopt --registry debugging-kb` names an entry with no colon or dash between identifier and title (`## ISSUE-002 Queue stalls`), and one that is linked, bold or on another level (`## [ISSUE-002]: Queue stalls`). It was filed inside the entry above it, and its identifier was gone from the knowledge base. An en dash is read like the other dashes.
- `adopt --registry debugging-kb` in a knowledge base that holds no entry yet names the two lines to add. It only said that there was nothing to adopt, and the drift gate went on failing.
- A knowledge-base entry or changelog bullet that quoted `END GENERATED: <registry>`, in a write-up about the kit itself for example, made `make registry-drift` fail for good: the region ended at the quotation, and each `make registry-generate` added the rest of the entry once more. The tool now names the line and says how to write it. A changelog bullet that quotes the `BEGIN GENERATED` marker had the same effect and is named as well.
- The installer warns when the target is a folder inside a larger git repository, such as a package of a monorepo. The gates look for `registries.json` at the top of the repository and GitHub reads workflows only there, so such an install had a green `make lint` that checked nothing.
- The installer ends with an error at the first file it cannot write, and names the files it had created up to then. It used to go on, list the failed file as installed and end with exit status 0, which an agent reads as a complete install. A file it wrote only halfway is taken away again: a second run would have kept the half as yours. Where that happened to the block in your own `.gitattributes`, it says to take the block out. A `.gitattributes` of yours that is read-only stops the run before the first file.
- A symbolic link whose target is missing counts as a file that is there. It is kept and reported, and nothing is written through it.
- `make registry-ids` ended every failure with the advice to rename the fragment, also for one that nobody has filled in yet. It is the remedy for two entries with one identifier, and stands there only. You get this by upgrade step 2.
- The installed `lint.yml`, the installer and the install instructions say that a CI run starts without your project's dependencies, and where to add the step that installs them. Without it `make lint` passed on your machine and failed on the first pull request, because it runs your tests.
- The installer leaves `.github/workflows/lint.yml` out where another platform runs the project's CI, and names the file that gets a job for `make lint`. It used to install the workflow there, where nothing reads it, and the coverage gate called that coverage.
- `check-ci-lint-coverage.sh` says that it reads GitHub's workflows only, and names a `.gitlab-ci.yml` or another platform's file it did not read. Beside such a file it skips where no push, pull request or merge queue starts a GitHub workflow: the kit's weekly workflows are no CI. You get this by upgrade step 2. If your CI is not GitHub's and `.github/workflows/lint.yml` is there, delete it, list it in `.starter-kit-declined`, and add the job.
- On Claude Code a project can leave `CLAUDE.md` out, by listing it in `.starter-kit-declined`, and keep `AGENTS.md` as its one constitution: Claude Code reads that file where there is no `CLAUDE.md`. `make constitution` failed there with "CLAUDE.md cannot be read". You get this by upgrade step 2.
- `.starter-kit-declined` holds for a file or a folder inside the `semver` and the `ai-engineering-workspace-audit` skill. The installer asked the list about the skill's folder only, and copied what was listed in it without a word.
- `.starter-kit-declined` holds for `.gitattributes` and `registries.json` as well. The installer appended its block to the one, and wrote the other, although they were listed.
- The installer no longer asks you to connect a gate that `.starter-kit-declined` keeps out. The line it gave ran a script that is not there, and `make lint` failed.
- A project can go without a knowledge base: list its two paths in `.starter-kit-declined` and delete its registry from `registries.json`, as `make lint` now tells you. Up to 5.0.0 the shape gate failed there, and with the gate taken off the lint line the coverage gate did. You get this by upgrade step 2.
- A code block under a bullet in a changelog fragment reaches `CHANGELOG.md` as it was written. Its blank lines and every line that opened with `<!--` were left out, and a line that opened with `###` was refused with advice about headings. The blank line between two paragraphs of a bullet, and what a bullet says behind a comment on the same line, arrive too. `registry_tool.py adopt` keeps the blank lines as well. After upgrade step 2, run `make registry-generate` once before `make lint`; step 6 now says so.
- The `semver` skill says where its commands run: its script's path is relative to the skill's directory, and from the project's root the commands failed. You get this by upgrade step 2.
- In a fresh install every file that starts with `#!` is executable, and none has a blank at the end of a line. Two of the usual pre-commit hooks stopped the commit of one. In an existing install a file you copy over keeps its mode: where such a hook stops you, `chmod +x` each file it names (`scripts/tests/test_*.py` and, on Claude Code, `.claude/skills/semver/scripts/semver_tool.py`).
- The `registry-conflict-triage` skill no longer drops a released section of the
  changelog. For a conflict in `CHANGELOG.md` it said that either side is a fine
  starting point. The generator rebuilds its own region only, so a rebase over a
  release, or a merge into the default branch, could lose the whole section with
  every gate green. The skill now starts from the side that has every release,
  shows how to tell, and compares the headings afterwards. It also says what to
  do when the drift check names a line in a released section after a clean
  merge. Only a changelog that `merge=union` does not cover can conflict like
  this. You get this by copying the skill, upgrade step 2.
- The header of `.registry-id-duplicate-allowlist` asks for a reason after each
  pair, as the comments rule has said all along. An existing file is yours and
  stays as it is.
- The installer names installed files that the project's `.gitignore` hides, with the line that hides them. `*.d`, a usual line in C and C++ projects, hid `changelog.d/` and the knowledge base's fragments: entries stayed on one machine, and a fresh clone failed the drift gate.
- A changelog, knowledge base or decision record that is not UTF-8 no longer ends the installer with a traceback and most of the kit installed. The gates and `adopt` name the file and the line, and how to convert it, also from the UTF-16 that Windows PowerShell 5 redirects into.
- A decision record that opens with a byte-order mark is read. It failed with "fragment has no title".
- Where the kit is installed for two tools, `kit-status.sh` says which copy of the rules it did not compare, and with which `--tool` you compare it. Before, the second copy could stay at an older release under the verdict "up to date".
- A project that keeps its decisions the MADR way passes the kit's gates as it
  is. Its records open with YAML front matter, and its template and an index
  lie beside them; the installer declared the kit's default name for the whole
  folder, and the first `make lint` failed on every file in it. Now the front
  matter is skipped, `index.md` and MADR's template files are not read as
  records, and a numbered record may carry any title in its name, capitals
  included, and an underscore after the number (`0001_use_postgresql.md`). You
  get this by copying the scripts, upgrade step 2. A folder that
  an earlier version declared with the wrong names needs its entry in
  `registries.json` corrected. `registry_tool.py init --force` does that too, but
  it writes the whole file anew, without what you added to it.
- One file without a number among numbered decision records no longer makes the
  installer give up on the numbering of all the others. It names that file, and
  the identifier gate reports it alone.
- The installer asks of existing decision records only the sections that every
  one of them has. It used to read a single record, and the gate then failed on
  any other that lacked a section.
- The documentation rule, the setup prompt and the README no longer call
  `adr-NNNN-short-title.md` the MADR convention. MADR's own names are
  `NNNN-title-with-dashes.md`; the kit supports both.
- The search in `starter-kit/README.md` for the markers that your tooling reads out of comments covers the project's source files. It read configuration files only, found nothing in a project full of `eslint-disable` comments, and the text called that a valid answer.
- The kit promised that two branches with an entry each merge without a conflict.
  That holds where git merges on a machine. GitHub decides without `merge=union`
  whether a pull request can be merged, so there the second of two open pull
  requests conflicts in `CHANGELOG.md` once the first is merged. No entry is lost.
  The documents now say so, and the `registry-conflict-triage` skill has the way
  out: merge the default branch into yours, run `make registry-generate`, push.
- `registry_tool.py release` stops before it writes when the version has a section already (`## 1.2.1`, `### 1.2.1` or `## Version 1.2.1`), when `--version` is empty (a CI variable that was not set), or when `make registry-ids` rejects a fragment, one that still holds the template's placeholder for example. Each of these became a released section, and the fragments were deleted.
- The kit's README said that Claude Code asks you before it edits a file under `.claude/`. That holds in its manual mode. In auto mode a second model decides.
- The installation instructions, the setup prompt and the installer's next steps ask an agent to run each command before it writes it down. They now name the exception: a command that deploys, publishes, deletes data or changes a database is read, not run, and written down with `not run, ask first` beside it.
- The description of the `workspace-graph` skill fits the 1,024 characters the Agent Skills format allows. GitHub Copilot drops a skill with a longer one without a message.
- In a project without any commit, `INSTALLING.md` has the agent make the default branch first. The work branch took its place, and the pull request had nothing to go into.
- The setup prompt's Harmonize track no longer runs the registry tool before the step in which the installer brings it. What changes files that exist now stands after the approval.
- The skill catalog, the guide, the setup prompt and the README no longer tell you to enable or copy skills for architecture review, architecture documentation, ticket execution and releases. The kit never had them. They are now listed as candidates to write or port, each with the time when it is due.
- The `agent-coach` ends its run with its proposals, and the main conversation asks for the approval. Its instructions told it to ask you with `AskUserQuestion`, a tool Claude Code gives to no subagent. You get this by upgrade step 2.
- The guide no longer calls `Read, Grep, Glob, Bash` read-only tools: `Bash` can change files. The reviewer template tells a reviewer not to, and says what to do where it must be impossible.
- The constitution template no longer links `testing.md` and `security.md`, two files that no install has.
- `check-ci-lint-coverage.sh` no longer takes help text for sub-targets (`lint: fmt vet ## Run all linters`), and reads prerequisites that go on after a backslash. It asked for CI steps named `##` and `\`, and did not see a sub-target on the second line. A variable on the line, `lint: $(CHECKS)`, is read as the targets it stands for. An allowlist entry that named the variable or the `\` still exempts what stood behind it.
- The gate says what it does not judge, as a `NOTE` that fails nothing: a target on a further `lint:` line that no workflow runs, also where the first line names none, and a `.ci-lint-coverage-allowlist` it cannot compare because the checkout has no `origin/HEAD` and no `origin/main`.
- Both opt-in weekly workflows use the network, not only the check for a newer
  kit. The installer's question, `INSTALLING.md`, the setup prompt and the README
  now say so, and that with a secret set the feedback digest lets a Claude model
  read the repository's files.
- Installing by hand from the README's table left out `registries.json`. `make
  lint` was green and three of its five gates had checked nothing. The table now
  names the command that writes the file, and the five test suites to leave out.
- The guide told you three times to copy the kit into your repository. Such an
  install records no version, so no upgrade check can read it. It now says to
  clone the kit outside the project, like every other document.
- The guide's path for an existing project began with a `CLAUDE.md` at which the
  installer then stopped.
- Where `core.fileMode` is false, usual on Windows, the installer gives the `git add --chmod=+x` command for the scripts it installed. Committed without it, `make lint` failed in CI with "Permission denied".
- `docs/explainers/self-improving-agents.html` starts in German or English, by
  the browser's language, and no longer in German for everyone. Its labels say
  what is in the kit, what is opt-in and what is deferred, instead of what was
  new when the page was written.
- The kit's README says where Claude Code has to be started for the workspace-graph hook to run: in the repository's root. A session started in a subfolder does not read the root's `.claude/settings.json`.
- A first install now also stops where the project's own instructions, skills or reviewers are in `.claude/CLAUDE.md`, `.claude/AGENTS.md`, `AGENTS.override.md`, `GEMINI.md`, `.cursor/skills`, `.cursor/agents`, `.cursor/commands`, `.github/skills`, `.github/agents`, `.github/prompts`, `.codex/skills` or `.codex/agents`. Before, it installed beside them without a word. A repository that has the kit is never stopped, so no upgrade is affected.
- With `--tool claude --alongside-existing`, a project that keeps its constitution in `.claude/CLAUDE.md` no longer gets a second one at the root, which Claude Code would load beside it. `make constitution` reads the file where it is. You get the check by upgrade step 2.
- On a machine without Python 3.9 the installer stops before it writes anything. It used to stop in the middle, with most of the kit installed, and the next run then left out every first-install step and the version record.
- On a machine without `make`, Git Bash on Windows for one, the installer says that its steps need it. The first of them ended in "command not found".
- No refusal prints a command with `claude|agents|cursor|copilot` in it any more. Pasted into a shell, that is a pipe, and it installed for the first name into the directory the shell was in.
- The installer refuses to install into `starter-kit/` itself. Run from inside it, `./bootstrap.sh --tool claude` put a constitution and the gates among the templates.
- The commands that the installer and `kit-status.sh` print quote a path with a space or an umlaut in it. `kit-status.sh --target …` ended with "No such file or directory" there.
- The commands that `kit-status.sh` prints name the project they are about. Pasted in another folder, they stopped or spoke of that folder.
- A command that repeats the run has every option of it, `--with-meta` and `--source-paths` included. It named the tool and the target only.
- Ruff, Black, isort, Flake8, mypy and pyright leave the kit's Python files alone. With their default settings they used to fail in a project that had passed before the install.
- The `rule-load-check` skill finds a test file for a pattern without a slash, such as `*.md`, for one with a leading slash, and for one with braces. It used to find none and reported the rule as impossible to test. You get this by upgrade step 2.
- The skill no longer says that nothing else reports which rules are loaded. Claude Code does, through the hook event `InstructionsLoaded` and in `/context all`.
- Where a bullet stands in the newest release and in a fragment as well, `make registry-drift` names the fragment and every line to delete. "Delete this line" left the rest of a wrapped bullet in the released section.
- The same message now says what to do when the release did ship a change in the same words, "Dependencies updated." for example: leave the section and reword the new bullet. The old advice removed a true line from the release.
- The rules no longer contradict themselves. A TODO needs a tracking id, and the
  audience check no longer sends that id away. A changelog counts as a shared
  registry although its entries carry no number, and the guide, the setup prompt
  and the tool say so too. The checklist in
  `working-principles` has no question left where "no" is the good answer, and
  says where a plan goes when there is no tracker. Of a ticket's comments, the
  newest by its reporter or a maintainer counts, not any comment that sounds
  authoritative.
- The `shared-registries` rule promised two things that were not there:
  a display number in the generated index, and `merge=union` for AsciiDoc files.
- Commands in the rules and in the `registry-entry` skill that could not be typed
  as written now start through `scripts/python.sh` or a make target.
- The kit's scripts keep LF line endings in a checkout made with `core.autocrlf=true`, where bash started none of them (`env: 'bash\r': No such file or directory`). So does a check or a SessionStart hook made from the kit's templates. An existing install adds the five lines of the kit's `gitattributes.template` that end in `eol=lf` to its `.gitattributes` (upgrade step 4).
- `upgrade-rules.sh` started from such a checkout of the kit no longer lists every rule as different, also right after it replaced them.
- `check-kb-shape.sh` reads a knowledge base that the checkout gave CRLF line endings. It refused an entry with a `Related:` line there (`invalid Related token`), and told the reader to mend an entry that was right. You get this by upgrade step 2.
- `make kb-shape` no longer takes a `## ` or `**Related:**` line inside a code block for part of an entry, nor a heading of your own above or below the generated region, "How to use this file" for example. A malformed heading among the entries fails as before.
- A sample entry in your own text around the generated region, in a code block or an HTML comment, is no entry to `make kb-shape` either. `adopt` leaves such a sample where it is. Up to 5.0.0 it moved the sample, with the line that closes the block, into a file of its own, and the check asked for its missing fields. If yours was moved, put the text of that file back where it stood and delete the file.
- On the Bash of macOS (3.2) the check stopped with `toks[@]: unbound variable` at an entry whose `**Related:**` line was still empty.
- The suites the kit installs (`make registry-test`; up to 5.0.0 `make lint` ran them too) pass whatever the developer's own git configuration says. `merge.conflictStyle = zdiff3` or `diff3` made the merge suite report a "SILENT corruption" that was none, `core.autocrlf = true` failed one of its controls, and a global `core.hooksPath` could refuse the commits the suites make.
- The skill template and the agent template say where Claude Code, Codex, Cursor and GitHub Copilot load the finished file from. Saved anywhere else it is loaded by nothing, and no message says so. To refresh the templates see upgrade step 2.
- The workspace audit looks for the instruction files, rules, skills, subagents and hooks of all four tools; it knew Claude Code's places only. It takes its mode from what you asked for. On the other tools the placeholder it read it from was never filled in, and it always ran the short mode.
- The upgrade steps give the command that copies the reference files in `docs/rule-reference/`. Step 3 only listed the ones that differ, and the last step then refused to record the new kit, because these files were still the older kit's.
- `--with-coach-schedule` brings the coach's file, `.claude/agents/agent-coach.md`, on Claude Code. Without `--with-meta` it was missing, and the job skipped the coach's proposals whatever secret you had set. On the other tools the job posts the digest alone, and the installer and the documents now say so. The workflow's header says when the coach's action refuses a scheduled run: after a bot committed the file.
- GitHub Copilot CLI runs the hooks in `.claude/settings.json` too, and there the hook never said anything: Copilot names the edited file in another field and reads the answer from another one. It now reads the edits of Copilot and of OpenAI Codex, a patch that touches several files included, and answers in the form each of them passes on to the model.
- The hook no longer takes a directory for the project because a `.git` file in it says so. An unpacked archive could carry such a file, and the archive's own `scripts/graph_tool.py` then ran after an edit in it. The hook now also asks `git worktree list`.
- A broken typed link in a file with a space in its name holds the turn like any other. Until now the turn ended without a word, and only `make lint` reported it.
- What the hook quotes from a file is short: at most 120 characters of a token and 40 lines. A single line of a Markdown file could put 20,000 characters into the agent's context. The message also says that the quoted text comes from the file and not from the user.
- The hook does not follow a symbolic link in the place of its directory in the temporary directory. On a machine where that directory is shared, such a link made it delete files older than two days somewhere else.
- A hook that is registered while its file is missing — declined in `.starter-kit-declined`, or deleted — no longer hands an error to the model after every edit. New installs register the two commands with `|| true` at the end. The installer does not change your `.claude/settings.json`: add it there yourself if you want it. You get the other repairs by copying the hook and the scripts, upgrade step 2.
- An entry typed by hand into the generated part of `CHANGELOG.md` or of the knowledge base is no longer lost without a word. `make registry-drift` gave one advice for every difference, "regenerate", and regenerating deletes such an entry. It now names each line that is in no fragment, with its line number, and says how to keep it. `make registry-generate` prints the lines it deletes, and `registry_tool.py release` stops before it drops one.
- `make registry-drift` names lines it could not see before: a bullet that starts with `*` or `+`, and plain text in the generated part. They are a `NOTE`, and the gate still passes.
- For a file without the generated region the gate names `registry_tool.py adopt` first. Its old advice, to put the two marker lines "where the entries belong", deleted the entries when they were put around them.
- The kit's `.gitattributes` gives `merge=union` to the `CHANGELOG.md` at the root and to no other. Git also merged the changelog of a package that way: where two releases had conflicted, it now wrote the entries of one under the heading of the other, and no gate reads that file. An existing install puts a slash in front of `CHANGELOG.md` in its `.gitattributes` (upgrade step 4). A changelog in another folder that `registries.json` declares gets a line of its own.
- The documentation rule's reference, `starter-kit/README.md`, the `rule-load-check` skill and the installer's closing text now say when a rule with a `paths:` header loads on Claude Code, and when the workspace-graph hook speaks: when the agent uses the tool's own Read, Edit or Write, or `cat` or `head` on a single file (for the hook: Edit or Write only). A file changed through the shell, with `sed -i` for instance, brings neither. The rule's line in the constitution is what the agent has then. Nothing in how the rules load has changed.
- The installer no longer advises Cursor users to move the kit's rules to `.cursor/rules/*.mdc`. The installer, `upgrade-rules.sh` and `kit-status.sh` look for them only in `docs/agent-rules/`: after a move the next upgrade found none of them, and a re-run wrote a second copy of each.
- The guide's tool table says where the installer puts the kit's rules, where a rule of your own is loaded by path, and where Codex, Cursor and GitHub Copilot keep subagents and hooks. It named directories the installer never writes to, and called subagents and hooks things only Claude Code has.
- The guide says which places the typed-link tool knows by itself and which ones the installer writes into `registries.json`. Its example for a place of your own left out `.claude/skills/`, and whoever copied it lost the kit's skills from the graph.
- The README, the guide, the audit skill and two comments no longer say that Codex, Cursor or GitHub Copilot reads a rule because the constitution links to it. Claude Code is the only one that loads the kit's rules. On the others the agent has a rule after it opened the file, and the constitution says before which work to do that.
- `make agent-feedback` reads an `Agent-Feedback:` point to the end of its paragraph. Commit messages are wrapped at about 72 columns, and the report kept the first line only: what went wrong, without the why. A list item, a quote, a heading, a table, a code block, a trailer such as `Co-authored-by:` or `BREAKING CHANGE:`, a line like `Fixes #12` and the one that `git cherry-pick -x` adds are not taken into the point.

<!-- category: Security -->
### Security

- The `ai-engineering-workspace-audit` skill no longer has the line `allowed-tools: … Bash, Edit, Write`. On Claude Code that line lets every shell command run without a question until the turn ends, `rm -rf` and `git push --force` included, and the audit had it in its read-only `quick` mode too. Without the line your own permission settings decide. You get this with upgrade step 2. If you made commands from the kit's old command template, delete the line there as well.
- The lint workflow limits its token to reading the repository. The job runs the code of the pull request, and without that limit its token has the rights your repository or organization sets as the default, which can include write access. The installer does not change a `.github/workflows/lint.yml` you already have: add `permissions:` with `contents: read` below its `on:` block, as in `starter-kit/ci/lint.yml.template`. If you added steps that write, a comment on the pull request for instance, give them the one right they need.
- The weekly workflow that `--with-coach-schedule` installs promises that it can read code and write to issues, and nothing else. Its coach step could do more: it signed in as the Claude GitHub App, which can push, and the coach could write any file and read files outside the checkout. The step now uses the job's own token, and the coach may write one file, `coach-proposals.md`. The workflow no longer needs the Claude GitHub App. **If you have this workflow, your copy stays as it is until you change it.** Three edits in `.github/workflows/agent-feedback.yml`: delete the line `id-token: write`; add `github_token: ${{ github.token }}` under `with:` in the step "Coach proposals"; under `claude_args: |` put the two lines `--permission-mode dontAsk` and `--allowedTools "Edit(/coach-proposals.md)"` in place of the old one. ADR-0033 has the reasons.
- The setup prompt, the guide (§ 4.3) and the `agent-coach` now say whose review comments may become a rule: only those of the project's own people. Anyone can comment on a public repository, and a rule instructs every later session. The feedback lines already had this limit.
- The guide (§ 3.2) says how to keep a change to the agent's instructions from being merged unread where several people can merge: a `CODEOWNERS` file, and branch protection that requires a review from code owners.

## [5.0.0] — 2026-12-11

<!-- category: Added -->

<!-- category: Changed -->

<!-- category: Deprecated -->

<!-- category: Removed -->

<!-- category: Fixed -->
### Fixed

- The first install stops for existing symlinked rules and skill directories and names them for review.
- **Breaking:** `make constitution` requires the recorded tool's entry point. On Agents, Cursor and Copilot it checks that file's rule index. Move any rule links previously supplied only by another file into the active entry point. Copilot installs now generate links relative to `.github/`. In existing Copilot instructions, change rule link destinations from `docs/agent-rules/…` to `../docs/agent-rules/…`.

<!-- category: Security -->

## [4.1.1] — 2026-11-29

<!-- category: Added -->

<!-- category: Changed -->

<!-- category: Deprecated -->

<!-- category: Removed -->

<!-- category: Fixed -->
### Fixed

- `check-ci-lint-coverage.sh` counts a `make` that a workflow step runs behind `xvfb-run`, as a Linux CI that needs a display runs its suite: `run: xvfb-run -a make lint` covers `lint`. It used to count a `make` only where it was the command itself, so such a workflow failed with "these 'lint' sub-targets run in no workflow" although it ran them. The gate reads only the options every `xvfb-run` documents, in the form its usage text shows: `-a` and `-l`; `-e`, `-f`, `-n`, `-p`, `-s` and `-w` with the value as the next word; and their long forms, a value joined with `=` (`--server-args=ARGS`). Anything else leaves the step unread, as before: `-h`, which prints the usage and runs nothing; `-d`, which Fedora's `xvfb-run` accepts and Debian's and Ubuntu's reject; an attached or separated form (`-n99`, `--server-args ARGS`); an option it does not know; and a command behind `xvfb-run` other than `make`, such as `sh -c '…'`. A repository that passed before still passes. You get this by copying the kit's scripts in upgrade step 2.

<!-- category: Security -->

## [4.1.0] — 2026-11-23

<!-- category: Added -->
### Added

- The coach step of the weekly digest (`--with-coach-schedule`) runs on a `CLAUDE_CODE_OAUTH_TOKEN` repository secret when there is no `ANTHROPIC_API_KEY`. Make the token with `claude setup-token` on a Claude Pro, Max, Team or Enterprise plan and add it as a secret. The API key wins where both are set, and the log of the run says which credential the coach used. With neither secret, the coach is skipped and the log names both. Until now only an API key worked, so on a subscription the digest posted and the coach never ran. ADR-0026 records the decision.
- The token belongs to the person who made it: the coach's runs count against their usage, and it stops when their access does. For a team, prefer a key. This covers a Claude subscription only; a subscription of another tool does not run this coach.

<!-- category: Changed -->
### Changed

- The installer's question, its closing message and the kit README name both secrets. The comment in the workflow that said to swap the credential by hand is gone.
- **Your existing install is not changed**: the installer never replaces a workflow. To take it, copy the "Is the coach configured?" and "Coach proposals" steps from the kit's `ci/agent-feedback.yml.template`, or change the two inputs of the action by hand.

<!-- category: Deprecated -->

<!-- category: Removed -->

<!-- category: Fixed -->

<!-- category: Security -->

## [4.0.0] — 2026-11-23

<!-- category: Added -->
### Added

- The repository's README opens with a note for an AI agent given only the kit's URL ("apply this kit to my project"). It says to clone the kit outside the project, follow `AGENTS.md` in that clone, and fetch `SETUP-PROMPT.md` raw where `git clone` is blocked. `AGENTS.md` says how to get the kit before its first step. ADR-0025.
- `bootstrap.sh --alongside-existing`: installs beside a workspace the project already has, once the user has approved that through the Harmonize track. Existing files are still never overwritten.
- Off Claude Code, with `--alongside-existing`, the installer lists the rules the existing constitution does not link, so no session would read them.
- After a first install, the installer's next steps point an agent at `AGENTS.md`, section "Installing the kit into a project", for the steps the install still owes.

<!-- category: Changed -->
### Changed

- **Breaking — why this release is 4.0.0.** A first install into a repository with agent instructions, rules or skills of its own now stops before writing anything. These count: `CLAUDE.md`, `AGENTS.md`, `.cursorrules`, `.github/copilot-instructions.md`, or files under `.claude/rules`, `.claude/skills`, `.claude/agents`, `.claude/commands`, `.cursor/rules`, `.github/instructions` or `docs/agent-rules`. The message names what it found and points at the Harmonize track. Add `--alongside-existing` to a command that installed into such a repository on 3.1.0. A fresh repository, one with only `.claude/settings.json`, and a re-run on an install of the kit are not affected.
- **Breaking:** `make constitution` fails on a rule under `docs/agent-rules/` that no constitution links, where `.starter-kit-version` records `agents`, `cursor` or `copilot`. On those tools a rule is read only through that link. A fresh install links every rule it installs; one made beside an `AGENTS.md` or `.github/copilot-instructions.md` of your own may not. Link each rule as the template indexes them, or delete the rule.
- `SETUP-PROMPT.md`, pasted into a project without the kit, now clones the kit outside the project and runs its installer. Only where the clone is not possible does it build from its appendix.

<!-- category: Deprecated -->

<!-- category: Removed -->

<!-- category: Fixed -->
### Fixed

- The installer refuses to run from a copy of the kit's repository inside the project it installs into. Run from there, everything installed and linted green, and `git add -A` then committed the copy as an embedded repository. A copy of `starter-kit/` alone at the project's root still works.

<!-- category: Security -->

## [3.1.0] — 2026-11-23

<!-- category: Added -->
### Added

- `.starter-kit-declined`: a list you write at the root of your repository, one path per line with an optional `# reason`. The installer leaves a listed file out, and a listed directory with everything beneath it — on a first install and on every re-run — and reports each under "Skipped" as declined. Until now a file of the kit's that you had deleted came back with the next run, because the installer adds whatever is missing and cannot tell "deleted on purpose" from "new in this kit". Use it for a skill your organisation already ships as a plugin, a suite you do not run, a template you do not want. The installer never creates or edits the list. See "Declining what the kit installs" in the kit README, and ADR-0014.
- The installer prints which kit it is, as a `Kit:` line: the last release in the kit's changelog and, from a checkout, the commit. Nothing in your repository records the kit an install came from (ADR-0011), so the handoff copies that line. A bare copy of `starter-kit/` inside a project says the version is not recorded.
- On Claude Code, `docs/agent-templates/session-start.sh.template`: the SessionStart hook skeleton, with the steps to put it in place and the `settings.json` entry in its header.
- An `Agent-Feedback: <token> — <what went wrong and why>` line, written in a commit message or a pull-request or issue comment, records a correction to the rule, skill, agent or command that caused it. The documentation rule describes it, and tells the agent to offer the line when you correct it. Corrections no longer end with the chat session they were made in.
- `make agent-feedback` (`scripts/feedback_tool.py collect`) reads those lines from the commit history, and from a JSON comment export with `FROM=<file>`, and prints one JSON report grouped by artifact. Tokens that name nothing are listed as unresolved. It is a report, not a gate, and runs offline on every tool. A fresh install gets it; an existing one gets it from upgrade steps 1 and 2.
- `.agent-feedback-authors`, at the repository root, lists whose feedback counts: one commit email or comment login per line. It is installed naming nobody, and the installer says so until you fill it in. Lines from anyone not listed are counted, with their author only if it is shaped like an email or a login and their target only if it resolves, but their text never reaches the report, because what reaches it can become an instruction every later session follows. Merge commits are skipped: their body is the pull request's text under the merger's identity.
- The `agent-coach` (`--with-meta`, Claude Code) reads the report when it observes, cites the feedback behind each proposal, and lists feedback on skills, rules and commands for you to act on.
- On Claude Code a first install binds the `shared-registries` rule to paths: it gets a `paths:` header naming every fragment directory and artifact `registries.json` declares, plus `registries.json`, `registry.mk`, `.gitattributes` and `.registry-id-duplicate-allowlist`, and is loaded when one of those files is read or edited instead of into every session. All five rules used to load at every session start — 788 lines on a fresh install of kit 3.0.1. The header lists what `registries.json` declared at install time: add a line when you declare a new registry.
- `bootstrap.sh --source-paths 'src/**,scripts/**'` also binds `versioning-and-changelog` and `comments-and-annotations`, to those globs and to the kit files each is about. With it, a fresh install loads the constitution, `working-principles`, `documentation` and `project-annotations` into every session. Without it those two rules load everywhere, and the installer says so: where your source is, it does not guess. A glob with a quote, a backslash, a brace or a line break, or one that names a directory, is refused before anything is written. On a re-run the flag binds nothing — the rules are yours by then — and the installer names the ones it left unbound. On the other three tools the flag does nothing and the installer says that too.
- The `rule-load-check` skill (Claude Code): which rules really loaded, and when each arrives. It runs in a **new** session, lists what is in context before anything is read, reads one file per load class, and backs every claim with a quoted last line that is then compared with the file. Use it after installing, upgrading, or editing a rule or its header — a header Claude Code cannot parse is ignored without a message, and a session that is already running has been seen to keep the rules it started with.
- `starter-kit/upgrade-rules.sh` in the kit, for upgrade step 3: it lists each rule as `same`, `differs` or `missing` by the text under its `paths:` header, and with `--apply <rule>…` takes the kit's text for the rules you name and keeps your header. It accepts only the names of rules the kit ships, reads a CRLF checkout as the same text, and takes `--rules-dir` where a repository has two rules directories. `diff -rq` reported every rule with a header on every upgrade, and `cp` would have removed the header.
- "Load classes of the rules (Claude Code)" in the kit README, with the header to add by hand. ADR-0018 records the decision.
- `project-annotations.md`, installed beside the rules together with the comments rule (`.claude/rules/` on Claude Code, `docs/agent-rules/` elsewhere): the project's half of the comments-and-annotations rule. It says what the rule's pointers — `<DECISION-RECORD-ID>`, `<KB-ENTRY-ID>`, `<TICKET-ID>`, `<tool-or-gate>`, `<EVAL-RECORD-ID>` — stand for in your project, and lists the marker shapes your own tooling reads. It is yours; no upgrade replaces it. The constitution template's rule index lists it. ADR-0017 records the change.
- `make constitution` reads `project-annotations.md` together with the constitution and names every `<fill in: …>` still open in it. A pointer left unresolved used to sit in a rule that no check read.
- `bootstrap.sh --with-coach-schedule` installs `.github/workflows/agent-feedback.yml`. The installer also asks at a terminal on a first install; run without a terminal it adds the workflow only with the flag. Every Monday, and by hand from the Actions tab, the workflow collects the last week's `Agent-Feedback:` lines and posts a digest on one open issue labelled `agent-feedback`. An empty week posts nothing.
- With an `ANTHROPIC_API_KEY` repository secret and the Claude GitHub App installed, the same run has the agent coach read that feedback and post its proposals as a comment on the issue. The job can read code and write to issues only: it never pushes, branches or opens a pull request. A person decides.
- To add it to an existing install, re-run the installer with `--with-coach-schedule` (upgrade step 1). To keep it out, list `.github/workflows/agent-feedback.yml` in `.starter-kit-declined`; the installer then stops asking.
- `make agent-feedback FORMAT=markdown` (`feedback_tool.py collect --format markdown`) prints the report as a digest a person reads. Like the JSON, it never contains an unlisted author's text. You get the target with `registry.mk` in upgrade step 2.
- A first install writes `.starter-kit-version` at the root of your repository: the kit's release, its commit and the agent tool, on all four tools. Nothing else used to record which kit an install came from. Only two things write the file: the installer on a first install, and `kit-status.sh --record` at the end of an upgrade. A re-run of the installer never changes it. ADR-0024 records the decision; it supersedes ADR-0011.
- `starter-kit/kit-status.sh`, in the kit: run from your repository it prints the kit your repository records, the kit in the checkout you run it from, the changelog entries between the two with the **Breaking** ones first, and each of the kit's files in your repository as current, the older kit's, changed here, missing, declined or retired. It checks the record against the files on every run: an upgrade left half done is reported as partial, and a record the files contradict as one that does not hold. It uses no network — update the checkout to learn of a newer release.
- `make kit-status` prints the record; `make kit-status KIT=<checkout of the kit>` runs that report. You get the target with `registry.mk` in upgrade step 2.
- Upgrade step 7, `kit-status.sh --record`, writes the record once the files bear it out. It refuses, naming the files, while one of the kit's files is still an older release's text or is missing without being listed in `.starter-kit-declined`. A file you changed yourself is accepted and named.
- A first install into a repository that already had some of the kit's files records the kit all the same, names those files as yours, and the report lists them as changed here. A checkout with CRLF line endings is compared by its text.
- An install from before this release has no record. The report says so, names the release its files match, and prints the command that records it: `kit-status.sh --record --as v3.0.1`. Nothing fails without a record.
- `bootstrap.sh --with-upgrade-notice` installs `.github/workflows/kit-upgrade-notice.yml`; the installer also asks at a terminal on a first install, and never installs it unasked. Once a week the workflow lists the kit's release tags and opens an issue labelled `kit-upgrade` when one is newer than your record. It is the only part of the kit that uses the network: it downloads no code and can write to issues only. To keep it out for good, list its path in `.starter-kit-declined`.
- The Claude Code hook `workspace-graph.py` takes `--tool <path>` after its event: `… workspace-graph.py post-edit --tool tools/kit/graph_tool.py`. It runs `scripts/graph_tool.py` as before when the option is absent. Use it in a repository that keeps the kit's scripts somewhere other than `scripts/`, where the hook found no tool and stayed silent. The path is relative to the checkout and must stay inside it: an absolute path, one that leaves the checkout, or a symbolic link that does, is refused in silence, so the hook still runs only the project's own file. You get the hook by copying it in upgrade step 2; an install that keeps the tool in `scripts/` needs no change.

<!-- category: Changed -->
### Changed

- Every rule the kit ships is now named by a typed link of another installed artifact, on all four tools. `working-principles`, `comments-and-annotations` and `versioning-and-changelog` were cited only in prose, so `make graph-impact NODE=RULE:<name>` answered "nothing", a rename passed `make lint`, and the Claude Code hook stayed silent after an edit. The rules carry `**Related:**` lines for the dependencies they already described in sentences, and the `registry-entry` and `registry-conflict-triage` skills name the versioning rule. You get them by copying the rules and skills in upgrade steps 2 and 3.
- If you deleted one of the kit's rules and copy a newer rule that names it, `make graph-links` fails on that `Related:` line and says which token resolves to nothing: remove the token from the line.
- On Claude Code a fresh install no longer installs `.claude/hooks/session-start.sh` and no longer registers a `SessionStart` hook. The skeleton did nothing but append `PATH` to the session's environment file and print "session-start: toolchain ready" — into the session's context, about a toolchain it had not checked. It is a template now, for the day sessions need environment setup (ADR-0015).
- **Your existing install is not changed.** If you have the hook and its entry in `.claude/settings.json`, they stay: fill the hook in, keep it, or delete the file and the entry together. If you delete it, nothing puts it back — newer kits do not install it. Upgrade step 1 adds the template.
- A re-run of the installer that installed something says how to decline it, and the first-install steps on Claude Code say what to do about a skill you already have from elsewhere.
- Every command the installed rules, skills and READMEs give you to type now starts Python the way the kit's own make targets do, as `./scripts/python.sh scripts/<tool> …`, or names the make target (`make registry-list`). Fourteen places said `python3 …` while the Makefile, the gates and the hook went through the launcher, and the one sentence that reconciled the two sat in the constitution template — which a repository that already had a constitution never received. ADR-0013 records the change; it supersedes one paragraph of ADR-0007.
- You get the rules and skills by copying them in upgrade steps 2 and 3. Four texts are yours after the install and are not replaced: `changelog.d/README.md`, `docs/DEBUGGING-KNOWLEDGE-BASE.d/README.md`, and the preamble above the generated region of `CHANGELOG.md` and of `docs/DEBUGGING-KNOWLEDGE-BASE.md`. Upgrade step 4 now lists them for comparing by hand. Nothing fails if you leave them: the old form still runs wherever it ran before.
- The constitution template no longer tells the reader to substitute the launcher for `python3` "here and in every rule"; it says that commands are written through the launcher. If your constitution carries the old sentence, it can go once the rules are updated.
- In the kit's repository: `make documented-commands` (`scripts/check-documented-commands.sh`), part of `make lint`, fails with file and line when a tracked file writes a command that starts Python by a fixed name.
- `rules/documentation.md` has a new section, "Feedback to an agent", and a row in its "What to update when" table. You get it by copying the rule in upgrade step 3.
- **Your existing install is not changed**: the installer writes a header only onto a rule it installs in that run. To bring an install to these load classes, add the header shown in the README to the three rules, keep each rule's line in your constitution's Non-Negotiable Rules table — it is what holds before a bound rule arrives — and run `rule-load-check` in a new session.
- Upgrade step 3 uses `upgrade-rules.sh` instead of `diff -rq` and `cp`.
- The documentation rule's row for a new convention says to check a new or changed rule from a fresh session.
- The guide's load-class table counts a rule file as always loaded only when it has no path scope.
- The comments-and-annotations rule and its reference are used as shipped: nothing in them is filled in. The heading "Protected shapes (project fill-in)" is "Protected shapes", the instruction to complete the second table is gone, and the pointers are notation that `project-annotations.md` resolves. The two mentions of `testing.md`, a file no install has, now read "the project's testing rule, where it has one".
- **If you filled in the rule on an older kit, you can move your rows once** — upgrade step 3 says how: create `project-annotations.md` from the kit's template (the command does nothing where the file exists), move your second table and your pointer values into it, then copy the kit's rule over yours. From then on the rule is copied like the other four. The move is your choice: until you make it, your filled-in rule keeps working and is merged by hand at each upgrade, as before, and a line for the new file in your constitution's index is yours to add or leave. The installer does not put the template beside a comments rule that was already there: unfilled, it would be loaded into every session and would fail a `constitution` check you chained into your lint.
- The documentation rule's "ADR format" section applies where `registries.json` declares an `adr` registry, and says so. With none declared — because your project records its decisions somewhere else — the constitution says where, and the rest of the section does not apply. The rule used to prescribe `docs/adr/` and `--registry adr` unconditionally, and a project with its own decision register had to overrule an installed rule in its constitution.
- `registry_tool.py init` still declares an `adr` registry when it finds no decision records; its note now says what to do when decisions live elsewhere in a form it cannot see. The setup prompt's Harmonize track and the kit's `AGENTS.md` name that case.
- `check-ci-lint-coverage.sh` says what it read. Its `OK:` line is followed by "(Read from the workflow files — not that a run completed. In this repository, 'gh run list --limit 5' shows whether one did.)". The gate reads the workflow files in your checkout and cannot see the hosting platform: it reported `OK` in every lint of a repository whose CI runs all ended within seconds, before their first step, while pull requests were merged unchecked. Its second success message now reads "every 'lint' sub-target is invoked by a CI workflow step" instead of "runs in CI". Exit codes are unchanged. You get this by copying the kit's scripts and `registry.mk` in upgrade step 2.
- The installer's first-install steps end with a step 5: once the pull request is open — the installed workflow starts on a pull request and on a push to `main`, not on the push of a feature branch — `gh run list --workflow lint.yml --limit 5` must show a completed run that succeeded; until one was seen, the handoff says that CI is not confirmed, and why. Then make `lint` a required status check on the default branch.
- The setup prompt, the kit's `AGENTS.md` and both READMEs name the confirmed run as the end of a setup, and the required check as a separate step. Where the installing agent was not asked to push, the handoff says "CI not confirmed", never "CI green" from a workflow file. The kit's `AGENTS.md` asks for the target's runs by repository, because the kit's own workflow has the same name.
- The shared-registries rule gains "A CI step is not a CI run" beside "A Makefile target is not a CI step", with its write-up in the rule reference; both arrive through upgrade step 3. ADR-0019 records why this is a named step and not a gate: the kit has no network.
- The installed workflow's header carries the same note, and says to add `merge_group:` before making the check required with a merge queue. That file is yours after the install and no upgrade step replaces it: copy the note if you want it.
- The setup prompt and the guide give a test for anything deferred "until a signal": would the signal be noticed while the deferred artifact does not exist? "Add the check when the rule is violated" fails it when the check is the only thing that would notice. The handoff names the observer — a reviewer's checklist line, the recurring audit, a command that fails — or the artifact is not deferred.
- The upgrade steps start by asking `kit-status.sh` what the upgrade is, and end with step 7. The line of step 2 that removes the kit-only suites names one more, `test-kit-status.sh`.
- On a re-run, the installer says that it wrote no version record, and why: it replaced none of your files, so a record naming the newer kit would be false.
- The rule, skill and reviewer-agent templates in `docs/agent-templates/` each carry a `**Why:**` line. A rule, workflow or review mandate stated without its reason is followed to the letter and misapplied at the first case its examples do not show. With the reason, the next correction can sharpen a principle instead of adding one more special case. The templates are yours after the install: to take the new line, delete `docs/agent-templates/` and re-run the installer (upgrade step 2), or add the line by hand.
- `rules/documentation.md` lists "its why" among the parts a new rule file carries. You get it by copying the rule in upgrade step 3.
- The guide's P6 and its flywheel table (§ 5.1) now say what to do with memory an agent tool writes on its own. Treat it as an inbox. A note that holds a second time is promoted into a rule, skill or knowledge-base entry by pull request, and the note is deleted.
- The workflows the installer puts in place — `.github/workflows/lint.yml`, and `agent-feedback.yml` with `--with-coach-schedule` — use `actions/checkout@v7` and `actions/setup-python@v7`. The versions they named before, `checkout@v4` and `setup-python@v5`, run on Node 20, which GitHub's runners have deprecated; both `v7` actions run on Node 24. Nothing else in the workflows changed.
- **Your existing install is not changed**: the installer never replaces a workflow, and the file is yours. To follow, change the two `uses:` lines in each workflow by hand. `checkout@v7` needs a runner of version 2.327.1 or newer, which GitHub-hosted runners have; check a self-hosted one first.
- The record of what changed in your agent workspace — a setup or harmonize pass, a workspace audit, an agent-coach cycle — is now a directory with one file per run: `.claude/workspace-changelog/<date>-<what>.md` on Claude Code, `docs/workspace-changelog/` on the other tools. It was a single `WORKSPACE_CHANGELOG.md` with the newest entry on top, which every run inserted into at the same line; two pull requests open at once conflicted on it, and a day of setup work is easily three. That is the shape the shared-registries rule tells you to remove from your changelog. ADR-0020 records the change.
- `bootstrap.sh --with-meta` installs the directory's `README.md` — naming, reason and entry format — and no longer the single-file skeleton. The entry format gains a `Kit:` field for the installer's version line.
- The workspace-audit skill, its command and the agent-coach read the directory and write each run as a new file in it. The setup prompt's Harmonize track records its run the same way, whether or not the meta layer is installed.
- A file is written once: a later pull request of the same run adds a file of its own, under a name no other branch would choose. Two edits of one entry conflict like two entries in one file.
- **If you have a `WORKSPACE_CHANGELOG.md`, keep it.** Nothing migrates it and nothing fails: it is the archive, read for history and not written to. You get the directory at your next installer run with `--with-meta`, and the new wording when you copy the kit's skill, command and coach in upgrade step 2; until then they keep writing to the single file.
- The kit's own repository now runs on its kit: its rules, skills, `agent-coach` and hook are applied there by links into `starter-kit/`, held by a gate (ADR-0022). What that shows is in `docs/EVIDENCE.md`: numbers computed from the repository at a stamped commit and recomputed by its `make lint` (ADR-0023). Nothing changes in an installed project.

<!-- category: Deprecated -->

<!-- category: Removed -->
### Removed

- `starter-kit/WORKSPACE_CHANGELOG.md.template` from the kit. An installed `WORKSPACE_CHANGELOG.md` is yours and stays.

<!-- category: Fixed -->
### Fixed

- The installed `Makefile`, `.gitattributes`, `.github/workflows/lint.yml` and `.registry-id-duplicate-allowlist` no longer open with "Copy to …", an instruction to put the file where it already is. The header now says where the file is installed, which is true in the kit and in your repository alike. These four files are yours after the install and are not replaced by an upgrade; to take the fix, edit the one line in each.
- The skeleton prints nothing as shipped. Its header gains a third design rule: what a SessionStart hook prints is read by the agent as fact, so print a state only after the step that checked it.
- Asking `registry_tool.py` for a registry that is not declared says that `registries.json` declares no registry of that name, lists the ones it does, and points at the constitution. It used to say "unknown registry".

<!-- category: Security -->

## [3.0.1] — 2026-11-20

<!-- category: Added -->

<!-- category: Changed -->

<!-- category: Deprecated -->

<!-- category: Removed -->

<!-- category: Fixed -->

<!-- category: Security -->
### Security

- The workspace-graph hook (`.claude/hooks/workspace-graph.py`) no longer runs the
  `scripts/graph_tool.py` of whatever repository an edited file sits in. It judges only the
  project's repository — the one `$CLAUDE_PROJECT_DIR` names — and its worktrees; after an
  edit in any other checkout (a clone the agent was asked to read, a dependency's source, a
  submodule) it stays silent and runs none of its code. Before, such an edit started that
  checkout's tool as a Python script. A submodule that carries the kit keeps its own
  `make lint` as the gate (ADR-0012). To pick up the fix, copy the hook from the kit (README,
  "Upgrading an existing install", step 2).

## [3.0.0] — 2026-11-14

<!-- category: Added -->
### Added

- `make constitution` (`scripts/check-constitution.sh`), installed for every tool. It fails, with file and line, while the constitution links to a file that does not exist or still carries a template placeholder — the template's `testing.md` and `security.md` example lines, `<Project Name>`, an unfilled stack row. `make lint` checks neither, so a constitution could be committed half filled in with every gate green. Angle brackets that belong in a constitution are left alone: anything in a fenced block or backticks, HTML tags and comments, a single word such as `Option<T>`. Rule files and `docs/rule-reference/` are never read.
- The check is **not** part of `make lint`: add `constitution` to your own `lint:` line to hold it on every pull request. The installer's next steps, the kit's `AGENTS.md`, the README and the setup prompt now name it as the check that onboarding is finished. ADR-0009 records why it ships unchained.
- `scripts/tests/test-constitution.sh`, run by `registry-test`.
- "The constitution check" in the kit README, and Troubleshooting rows for its two messages, for the installer's several-tools message and for any installed gate that lint does not reach.
- In the kit's repository: `starter-kit/scripts/tests/test-upgrade.sh` runs the README's upgrade steps as written — the commands of steps 1 and 2 are read out of the README — on an install shaped like 1.x and, where the tag is present, on a real 1.1.0 install, each customized as an adopter would. It checks that the constitution, `settings.json`, your rules, `registries.json`, registry entries, workflow and tests come out byte for byte as they went in, that the kit's files become the newer kit's, and that lint ends green. ADR-0011 records this, and why the kit still writes no version manifest into your repository.
- In the kit's repository: `scripts/eval-run.sh`, for evaluating a change by applying the kit. It refuses a command with no explicit working directory, records command, directory, start, end, exit status and output, labels a test that is meant to fail, and reports — after the fact — a command that changed a directory it was told to guard. `CONTRIBUTING.md` says what it does and does not isolate.

<!-- category: Changed -->
### Changed

- **Breaking — why this release is 3.0.0.** The coverage gate passed in three cases where CI did not run `make lint`, or `make lint` did not run a gate. Closing them can fail a repository that passed on 2.0.0, and each is repaired in a file of your own — a workflow, or your `lint:` line — which ADR-0008 makes a major release. A fresh install is not affected, and neither is a repository whose `make lint` runs from a push or pull-request workflow in the repository root with all five gates chained. A repository that stays on 2.0.0 is not touched: the installer never overwrites a file. The three changes are marked Breaking below, and each fails `make lint` with the fix.
- **Breaking:** `check-ci-lint-coverage.sh` no longer counts a reusable workflow (`on: workflow_call`) that nothing calls. It counts one only when a workflow that a push, pull request or merge queue triggers reaches it through `uses: ./.github/workflows/<file>`, directly or through other reusable workflows. If your `make lint` runs only in a reusable workflow, call it from a workflow with one of those triggers.
- **Breaking:** the coverage gate now reads a workflow-level `defaults.run.working-directory`. A workflow that runs its steps in another directory no longer covers the root Makefile; a job default or a step's own `working-directory` of `.` still does. The nearest setting wins: step, job, workflow, root.
- **Breaking:** the coverage gate requires `lint` to reach every gate the kit installed — `registry-drift`, `registry-ids`, `kb-shape`, `graph-links`, `ci-lint-coverage` — where it checked three. If you keep your own Makefile and its `lint:` line leaves out `kb-shape` or `ci-lint-coverage`, add it; the failure names the target. A repository installed before a gate existed, with no such script, is not held to it.
- A workflow in another repository (`owner/repo/…@ref`) and a `uses:` that is not a literal local path are never counted as coverage: the gate cannot read them. If your lint runs there, list the targets in `.ci-lint-coverage-allowlist` with the reason.
- When the coverage gate fails, it lists what it read and did not count — an uncalled reusable workflow, a call it could not follow — under "Read and not counted". Its header now states what "covered" means: a step that is not visibly switched off names the target. That is evidence CI runs it, not proof.
- `bootstrap.sh` no longer chooses between tools. When the target has the files of more than one — `CLAUDE.md` beside `AGENTS.md`, `.claude/` beside `.cursor/` — it asks which is primary, and with no terminal to ask at it stops before writing anything and lists them. Pass `--tool`. Earlier versions installed for the first it looked for (Claude Code, then Cursor, then Copilot, then `AGENTS.md`) without saying so. `AGENTS.md` beside `.cursor/` is still Cursor alone: that is where the Cursor layout keeps its constitution.
- Upgrade step 1 in the kit README says to add `--tool` in a repository with two tools' files, and step 5 names the five gates the coverage gate now holds.

<!-- category: Deprecated -->

<!-- category: Removed -->

<!-- category: Fixed -->
### Fixed

- `registry_tool.py init` — and so `bootstrap.sh`, which runs it — declared a directory of date-named decision records (`2026-03-02-use-postgres.md`, `adr-2026-03-02-…`) as numbered at width 4, reading the year as the number. Every record of one year was then the same identifier, `ADR-2026`, and the identifier gate failed on a repository the installer had just said it preserved. Such records are now declared date-slug with the filename prefix they have. If an earlier install left you with `"id_scheme": "numeric"` on date-named records, set it to `"slug"`.
- In a registry that numbers its records at width 4, a file named by date passed every gate as record `<year>` — `adr-2026-11-14-x.md` was `ADR-2026` — and the next `registry_tool.py new` allocated `2027`. The identifier gate now refuses a date-named file in a numbered registry and says what to rename it to, and the allocator no longer counts a year as a number. A record that really is number 2026 (`adr-2026-a-decision.md`) is unaffected.
- Upgrade step 2 in the kit README left `scripts/tests/test-graph-hooks.sh` in your repository: its `cp` copied every suite and its `rm` removed only two of the ones that stay in the kit. The line now removes all four. If you upgraded to 2.0.0 by those steps, delete the file; nothing runs it.
- The kit's own `AGENTS.md` linked to `changelog.d/`, a directory that does not exist in a checkout once a release has consumed its fragments. The directory now keeps a README.

<!-- category: Security -->

## [2.0.0] — 2026-11-14

<!-- category: Added -->
### Added

- ADR-0003 records why the comments-and-annotations rule is enforced by review rather than by a check in the lint target, and what was weighed first: an annotation-density check, a marker-aware check, and deferring until the first violation. The rule already stated the conclusion inline; the record carries the rejected options and scopes the exception to judgement about annotation content, leaving marker *shape* gateable as `check-kb-shape.sh` and `check-registry-drift.sh` already gate it.
- ADR-0008 says what makes a release of the kit MAJOR: a repository that passed `make lint` on the previous version and follows the upgrade steps fails it, or has to edit a file of its own. It also names what the kit treats as its public contract.
- `scripts/python.sh`, installed for every tool: it starts Python under whatever name the machine gives it. It tries `python3`, `python` and `py -3`, and uses the first that really runs Python 3.9 or newer — on Windows `python3` can be a Store alias that is on PATH and is not Python. `./scripts/python.sh --which` prints the interpreter it found.
- `make lint PYTHON=/path/to/python`, or `PYTHON=…` in the environment, names the interpreter yourself. A `PYTHON` that does not run is an error, not a fallback to another interpreter.
- ADR-0007 records why the interpreter is found each time it is started rather than named or detected once at install time, and that the Windows path was tested against a simulated machine and not on Windows itself.
- On Claude Code, the agent is told what cites a file right after it edits it. A new hook, `.claude/hooks/workspace-graph.py`, runs after every `Edit` and `Write`: when the file is cited by another artifact, or now carries a typed link that resolves to nothing, the citing files and lines are added to the agent's context. For any other file it says nothing, and it says each distinct thing once per session.
- When the agent ends its turn with a typed link that no longer resolves — after a rename done through the shell, for instance — the same hook holds the turn once and hands the failure back, so the break is repaired or reported before "done" instead of found in CI. A turn is never held twice for the same failure.
- The hook is context, not a gate: `make lint` is unchanged and still the gate. It never changes a file, leaves nothing in the repository, and ends silent whenever it cannot do its job. Set `WORKSPACE_GRAPH_HOOK=off` to switch it off for a run, or delete its two entries from `.claude/settings.json` to remove it; `WORKSPACE_GRAPH_HOOK_DEBUG=1` makes it say why it stayed silent.
- A fresh Claude Code install registers the hook in `.claude/settings.json`. In a repository that already has a `settings.json`, re-running `bootstrap.sh` adds the hook file and prints the two entries to add; the installer does not edit the file.
- `scripts/graph_tool.py note <path>…`, for every tool: what the editor of a file should be told — who cites it, and any link in it that resolves to nothing — and nothing at all otherwise. It is what the hook calls, and what a hook for another agent tool would call.
- ADR-0006 records why the graph is handed to the agent by a hook, why that hook is on by default for Claude Code only, and what was and was not observed in real sessions.
- `make lint` fails when a typed link names an artifact that does not exist. The new `scripts/check-graph-links.sh`, installed for every tool, resolves each `Related:`, `Enforces:` and `Hands off to:` line against the files on disk and reports the citing `file:line`, the names that do exist, and the fix. A code fence that is never closed is reported too, when link lines below it would otherwise be skipped as code. Until now a link to a renamed rule, a deleted script or an entry that was never written passed the drift gate, the identifier gate and the knowledge-base shape check alike.
- `scripts/graph_tool.py impact <KIND:name>` (also `make graph-impact NODE=…`) lists what cites an artifact and what it cites, each with `file:line`. Run it before renaming, deleting or rewriting a rule, skill, agent, command or script: its "Cited by" list is the change set. `impact HUMAN` lists every approval gate the workspace declares. `make graph-impact` with no `NODE` prints how to name one.
- `scripts/graph_tool.py coverage` (also `make graph-coverage`) reports which rules a script enforces and an agent reviews, and which gates no agent cites. It is a report for audits and the health checklist, never a gate.
- Two link lines and two artifact kinds join the existing `Related:` line. `Enforces:` says a script or a reviewer holds a rule; `Hands off to:` says who or what runs next, including `HUMAN` for an approval gate; `AGENT:<name>` and `COMMAND:<name>` are valid tokens. Together they describe both the knowledge graph over the workspace and its orchestration topology — guide § 3.12, and the new "Typed links" section of the documentation rule.
- The kit's own artifacts carry the links: the four shipped gates name the rule they enforce, the registry skills the rule and tool they use, the agent-coach, the audit skill and the conflict-triage skill the human gate they stop at, and the audit command the skill it delegates to. A fresh install therefore has a graph to resolve on day one.
- `workspace-graph` skill, installed by `bootstrap.sh --with-meta`: impact-before-edit and coverage as a procedure. The agent-coach and the workspace-audit skill now read coverage holes and citers from the graph where the repository ships the tool.
- `.graph-link-allowlist`, created on first need: the one sanctioned dangling link — an immutable decision record citing a rule that was later retired — as `<citing file> <token>  # reason`. The reason is mandatory, the exemption is reported on every run, and a stale entry fails the gate.
- An optional `graph.nodes` block in `registries.json` declares where a repository keeps a kind of artifact when that is not where the installer puts it — playbook docs standing in for skills on a tool without native ones, for instance.
- `scripts/tests/test-graph-links.sh`, the acceptance test, with a control case that requires the three older gates to pass on a dangling link; `scripts/tests/test_graph_tool.py`, the unit tests. Both run in `make lint`.
- ADR-0004 records why link resolution is a day-1 default while graph-driven retrieval, topology checks and a stored index stay deferred, and what was weighed first.
- `bootstrap.sh` installs the templates a workspace grows from — a new rule, check script, skill, reviewer agent and (on Claude Code) command — to `docs/agent-templates/`, for every tool. They are never loaded into a session and the link gate reads them as scaffolding. Until now they stayed in the kit, where a later session could not find them.
- The documentation rule's "what to update when" table says which template to start from and what each artifact must carry, including two links that are easy to leave out: a new rule cites the incident behind it, and the incident's entry names the rule or check that now prevents it.
- `docs/rule-reference/`, installed for every tool: the worked examples of the comments-and-annotations rule and the gotcha write-ups of the shared-registries rule. They are read when a rule points at them and are never loaded by default.
- `AGENTS.md` at the root of the kit's repository, and a `CLAUDE.md` that imports it. An agent pointed at a checkout of the kit learns from it how to install the kit into a project step by step, when to stop and ask, and what the rules are for changing the kit itself.
- `CONTRIBUTING.md` for people changing the kit: the workflow, the test suites, what each gate holds together, the checklist for adding anything the installer ships, and the release procedure.
- `starter-kit/README.md` gains Requirements, **Upgrading an existing install** and a Troubleshooting table that maps each `make lint` failure to its fix. The upgrade steps say which files the kit owns and are copied, which one rule is merged because it carries your fill-ins, and which files are yours and never replaced, with a command for each that lists what differs — so they work from whichever version a repository was installed from.
- ADR-0005 records why the templates and the rule references install on day 1 although nothing reads them that day.

<!-- category: Changed -->
### Changed

- A changelog fragment line the generator cannot render is now an error naming `file:line`: a `### Fixed` heading, an unindented second line of a bullet, a paragraph inside a section, an unclosed comment. All of these used to vanish from the changelog with every gate green. `* ` and `+ ` bullets are rendered as `- `; notes between the title and the first section stay allowed. Fragments that relied on the old silence fail `make lint` until fixed.
- `check-ci-lint-coverage.sh` counts a target only when a workflow really runs it: the `run:` of a step, read as shell, in a workflow a push, pull request, merge queue or `workflow_call` triggers, not switched off with `if: false`, in the repository root and not as `make -n`. A target named in a comment, an `echo`, a step name, `make -C other`, `cd other && make` or a `working-directory` no longer counts. Workflows without an `on:` trigger cover nothing.
- **Breaking — why this release is 2.0.0.** Moving an existing install to it needs changes to files of your own. A repository that stays on 1.x is not touched: the installer never overwrites a file. The changes marked Breaking below apply once you follow "Upgrading an existing install" in the kit README, and each one fails `make lint` with the file, the line and the fix.
- **Breaking:** a check script of yours whose header reads `# Enforces: <rule> — see <rule file>`, the form the 1.x template shipped, fails the new link gate. Name the rule as a token: `# Enforces: RULE:<name> — <what it checks>`.
- **Breaking:** a `Related:` line that names an artifact which does not exist passed every 1.x gate and now fails. Point it at the artifact's current name, or delete it.
- **Breaking:** if you keep your own Makefile, its `lint:` line must name `graph-links`. Until it does, `check-ci-lint-coverage.sh` fails and says so.
- Python 3.9 or newer is now a stated requirement, and `scripts/python.sh` checks it. Earlier versions named no minimum.
- Everything the kit runs itself starts Python through the launcher: the make targets in `registry.mk`, the five gates, the installer, the test suites, and the two Claude Code hook entries in `.claude/settings.json`. On macOS and Linux nothing changes in what you see. On an upgrade, re-running `bootstrap.sh` adds `scripts/python.sh`; a gate copied without it falls back to `python3`, as before.
- The tools' output is UTF-8 on every platform, so an arrow or a dash in a message cannot fail on a Windows code page.
- Commands the kit prints for you to copy no longer name `python3`: the link gate and the edit note point at `make graph-impact NODE=…`, and the installer at `make registry-list` and `./scripts/python.sh scripts/registry_tool.py adopt …`. The commands in the rules and READMEs still read `python3 scripts/…`; the constitution and the README say that `./scripts/python.sh` stands in for it where Python has another name.
- The umbrella lint target has a new prerequisite, `graph-links` (`Makefile.template`, `registry.mk`). A repository that keeps its own Makefile adds it to its `lint:` line; `check-ci-lint-coverage.sh` fails while `scripts/check-graph-links.sh` is installed and lint does not reach it.
- Upgrading a repository bootstrapped from an earlier version is manual, because `bootstrap.sh` never overwrites a file: re-running it adds `graph_tool.py`, `check-graph-links.sh` and the new tests, and leaves the existing `registry.mk` and `check-ci-lint-coverage.sh` as they were — so the gate is installed and nothing runs it. Copy those two files from the kit as well and add `graph-links` to the `lint:` line.
- A check script names its rule as a typed link: `# Enforces: RULE:<name> § <section> — <what it checks>` replaces `# Enforces: <rule> — see <rule file> § <section>` in the four shipped gates and in `check-convention.sh.template`. A script still carrying the old header fails the link gate, and the failure names the token to write.
- The knowledge-base shape check accepts `AGENT:` and `COMMAND:` tokens on a `Related:` line.
- The rule, skill, agent and command templates carry link lines to fill in; a placeholder left unfilled fails the link gate once the template is copied.
- Guide § 5.6 now lists only what graph engineering still defers, each with its signal, and says the term covers both orchestration topology and the knowledge graph; the mechanism moved to the new § 3.12. The statements in the documentation rule, the conflict-triage skill and guide § 3.11 that nothing checks whether a citation resolves now say what is checked — typed links — and what still is not: a citation inside a sentence, a source comment or a test name.
- The quick start runs the installer from a checkout of the kit with `--target`, so nothing but the installed files lands in your repository. The kit is an installer, not a dependency: a copy made inside the repository is deleted after the install, not committed.
- `init` writes `"id_scheme"` on the knowledge base and the decision records instead of leaving it inherited, and the top-level default stays `slug`.
- The knowledge-base template's `Related:` line is a placeholder to fill in or delete; an entry that copies it unfilled fails the link gate. It used to ship `RULE:working-principles`, which adopters kept as it was.
- A link line follows a rename even inside an accepted decision record — it is a pointer, not part of the decision. `.graph-link-allowlist` is for a record citing something that was retired. The documentation rule, the gate's failure message and the workspace-graph skill all say so.
- The setup prompt says who edits an existing Makefile (the adopter, not the installer), what to do with the SessionStart hook skeleton on Claude Code, and to leave the kit directory out of the commit; the README says what `<TICKET-ID>` is where there is no tracker.
- The comments-and-annotations rule is 242 lines instead of 408, and the shared-registries rule 189 instead of 260. Nothing was deleted: the illustrations moved, verbatim, to `docs/rule-reference/`, and each rule names its reference. On an upgrade, merge these two rules rather than copying them — yours carries your project's fill-ins — and resolve the same pointers in the reference file.
- The agent-coach says where its proposal log is (the workspace changelog), and defines its "Gap" verdict and what counts as a rule change worth a cycle. The workspace-audit skill says which tool loads rule files always, where a relocated reference goes, that a coherent rule stays whole above its line target, how to prove a relocation lossless, and what the verification dry run is.
- Re-running `bootstrap.sh` in a repository that already has the kit says that it only added what was missing and changed no existing file, names the upgrade steps, and no longer repeats the first-install steps. Where the repository keeps its own Makefile, it names each gate the `lint` target does not reach — after an upgrade, the gate the newer kit added — instead of checking for the first gate alone. Its next steps tell a first install to delete the constitution template's example rows, commands and links that the project has no counterpart for, name the common-skills catalog by its full path in the kit, and say that `registry-test` is the target to add when a repository with its own Makefile wants the kit's suites in its lint.
- The typed-link table in the documentation rule says what the gate checks — a hand-off to a rule, a document or a registry entry is rejected — and that what an `Enforces` line names is a convention.
- The constitution template's `make graph-impact` example names `RULE:documentation`, which every install has, instead of a testing rule that is not installed.
- The command for finding your project's comment markers runs unchanged in zsh, and the adoption notes say what to write when it finds none. The README no longer asks for a `chmod +x` the installer has already done, and says when to keep the SessionStart hook entry.
- The kit's unit tests run with `python3 -B` and unittest's `-b`.
- The two suites that test the installer itself (`test-bootstrap-rerun.sh`, `test-brownfield-adoption.sh`) are no longer installed into your repository, where they could only print `SKIP` on every lint run. A repository that already has them can delete both and drop their two lines from `registry.mk`.

<!-- category: Deprecated -->

<!-- category: Removed -->

<!-- category: Fixed -->
### Fixed

- A release merged together with a branch that added a fragment in parallel could leave a copy of that bullet, or an `END GENERATED` marker, inside the released section while the drift check stayed green. The drift check and `generate` now fail on it, naming the line to delete, and on bullets written by hand under `[Unreleased]` outside the generated region; `release` refuses to run on such a changelog.
- `check-ci-lint-coverage.sh` no longer reports a covered target, or a reached registry gate, as missing when the workflow or the `make -n` output is large (SIGPIPE under `pipefail`).
- Slugs keep letters that have no Unicode decomposition: `Straße` → `strasse`, `Łódź` → `lodz` (they were dropped: `strae`).
- The `SessionStart` hook from `settings.json.template` runs from a project path with a space (it exited 127, silently), and `session-start.sh.template` appends its environment once instead of on every start.
- `bootstrap.sh` printed `SKIPPED[@]: unbound variable` twice on every fresh install under bash 3.2 (macOS), and still exited 0.
- `registry_tool.py init` told a brand-new repository to run `adopt` on the changelog template it had just been given.
- `init` announced "MADR naming adr-NNNN" for decision records while the config it wrote produces `ADR-<date>-<slug>`.
- `init` gave a repository with numbered decision records and no knowledge base yet a numeric knowledge base, by deriving the top-level scheme from the registries.
- `init` wrote `rule_pointer` as `.claude/rules/shared-registries.md` for every tool, so on the layouts that keep rules in `docs/agent-rules/` every gate failure pointed at a file that was not there.
- The kit's tools left `scripts/__pycache__/` and `scripts/tests/__pycache__/` in the adopting repository, which gets no `.gitignore` from the kit.
- A passing `make lint` printed the unit tests' expected `FAIL` lines, and a stray `find` error from the parallel-merge test.
- Re-running `bootstrap.sh` — as `--with-meta` does — told a repository already in the fragment layout to run `adopt`.
- `registry_tool.py list` printed an identifier shape for the changelog, which has none.
- On a fresh install, `init` described the changelog and the knowledge base the installer had just created as files the repository "already" had.
- The first `make lint` of a brand-new repository reported its changelog as "non-canonical after a merge". The installed `CHANGELOG.md` now carries the region the generator writes for an empty changelog. A repository installed earlier can run `make registry-generate` once.
- Run from the root of the kit's own repository with no `--target`, `bootstrap.sh` would install the kit into itself. It now refuses and says to name the repository to install into. A project that holds a copy of `starter-kit/` still installs with no argument.

<!-- category: Security -->

## [1.1.0] — 2026-09-07

<!-- category: Added -->
### Added

- `rules/comments-and-annotations.md`: a domain-agnostic rule for self-explaining work products — structure before annotation (rename, extract, restructure), a one-line brevity standard for what survives, protected marker shapes that are never stripped, an audience litmus for where rationale lives, and an explicit no-sweeps scope. `bootstrap.sh` installs it for every tool, the constitution template indexes it, and the setup prompt's fallback specs carry it for kit-less installs. Its protected-shapes table arrives pre-filled with the markers the kit's own tooling parses (generated-region and category anchors, knowledge-base field labels, the `.gitattributes` block markers, enforcement-script headers and escape markers, decision-record headings) and leaves four `<placeholders>` for the adopting project; `starter-kit/README.md` documents how to fill them.
- The rule's reviewer bullets as cross-cutting checks in the agent template, and one pointer in the working-principles pre-PR litmus, so specialist reviewers and the pre-PR self-check inherit them.
- `test-bootstrap-rerun.sh`: a second bootstrap run on a fresh repository changes nothing, and every tool layout receives the constitution and every shipped rule at its own rule location. Chained into the kit's `registry-test` target beside the brownfield-adoption test.
- `check-guide-templates.sh` (this repository only, not part of the kit): `make lint` now fails when a template the guide embeds drifts from the kit file it names; a block whose lead-in does not say "template" is listed as an illustration and never compared.

<!-- category: Changed -->
### Changed

- The documentation rule's "decision rationale lives in ADRs, not in code comments" section now routes to the comments-and-annotations rule instead of carrying its own copy of the comment doctrine, so the doctrine has one home; its WRONG/CORRECT pair and audience litmus moved there.
- `bootstrap.sh` decides the constitution path and the rules directory once per tool and installs the default rules from one list, so a new default rule is one edit rather than one per tool layout. Installed files, locations and order are unchanged.
- The constitution template's index line for the documentation rule says "ADR format (Michael Nygard)" instead of the retired "ADR-lite"; the kit README's row for that rule follows.

<!-- category: Deprecated -->

<!-- category: Removed -->

<!-- category: Fixed -->
### Fixed

- The two acceptance tests now pass on BSD/macOS sed. They used GNU's
  `sed -i 's/…/'`, which BSD sed reads as "backup suffix = the script", and both
  call sites in `test-parallel-merge.sh` sent stderr to `/dev/null` with
  `|| true`. The template placeholders were therefore never filled, the
  identifier gate rejected them exactly as designed, and the resulting failures
  read as defects in the mechanism under test rather than in the test's own
  setup: `test-parallel-merge.sh` reported 25 passed / 2 failed and
  `test-brownfield-adoption.sh` 15 passed / 2 failed. Both are now 27/0 and
  17/0. The replacement writes through a temp file rather than using `-i.bak`,
  so no backup file is left inside a fragment directory to be picked up as an
  entry.
- `bootstrap.sh` no longer tells a user with a correctly chained `lint` target
  that it "checks nothing of the registry layer". `make -n … | grep -q` exits at
  its first match, and under `set -o pipefail` the SIGPIPE that then kills `make`
  becomes the pipeline's status (141), so the check reported the opposite of
  what it had found. The same shape produced `test-brownfield-adoption.sh`'s
  "lint still does not run the gates" failure. Both now capture the output
  before matching it.
- `bootstrap.sh` no longer appends a second registry block to `.gitattributes` when re-run on a repository it bootstrapped from scratch: the template now carries the same marker lines the installer writes when it appends to an existing file, so both paths leave a file a re-run recognises. The fix travels with the template, so it covers installs made from this release onwards; a repository bootstrapped earlier has an unmarked `.gitattributes` and still gains a duplicate block on each re-run — delete the older copy by hand once, or add the two marker lines around it.
- The guide's embedded copies of the constitution, rule, agent, command, check-script and knowledge-base templates match the kit files again; the constitution copy had been missing the registry layer (the `make registry-generate` command, the Registries row and the shared-registries index line).

<!-- category: Security -->

## [1.0.0] — 2026-09-06

<!-- category: Added -->
### Added

- ADR-0002 recording why the registry layer is a day-1 default rather than a grown-by-signal artifact
- `.gitattributes` template with `merge=union` on generated artifacts, both of its silent hazards documented inline, and a warning that custom merge drivers need per-clone configuration and fail silently without it
- Enforcement gates chained into a shipped `make lint` target and a CI workflow that invokes it: registry drift, identifier shape and uniqueness, and a coverage check proving every gate in the lint target actually runs in CI
- Two skills: `registry-entry` for authoring an entry, and `registry-conflict-triage` for the residue — the second prohibits renaming any identifier already on the default branch
- Test suites for the registry layer: unit tests for the generator and gates, plus a parallel-merge acceptance test that keeps control cases reproducing the defect on the shape being replaced
- `starter-kit/scripts/registry_tool.py`: creates fragments, assembles them into a marked region of the readable artifact, promotes a release, and gates identifier shape and uniqueness. Identifier schemes are configurable — `slug` (collision-free by construction) is the default, `numeric` is supported with the gate as its backstop
- Shared append-only registry pattern: fragment directories, a deterministic generator, and gates for changelogs, knowledge bases and decision records — so files many pull requests append to no longer conflict on every concurrent pair (guide § 3.11)

<!-- category: Changed -->
### Changed

- The debugging knowledge base and the changelog now ship in the fragment layout: entries and bullets are authored as files, and the readable artifact is generated. The rule files, constitution template, setup prompt and bootstrap installer were updated to match
- Decision records now use [Michael Nygard's format](https://github.com/architecture-decision-record/architecture-decision-record) — Status, Context, Decision, Consequences — replacing the previous four-section ADR-lite. Rejected options move into Context as part of the forces, where Nygard puts them. The identifier gate's `required_headings`, the documentation rule, the setup prompt and the authoring skill all follow, so the repository and the kit it ships prescribe the same format
- Changelog fragments are now **one file per change** rather than one per bullet, with the Keep a Changelog categories as `## ` headings inside the file. The six category directories are gone. The earlier granularity satisfied every merge guarantee but was still the wrong shape: a file held one line and no unit of meaning, a change spanning three categories became three near-empty files, and 2.5 KB of content occupied 56 KB once filesystem blocks were counted. Disjoint paths — the property that makes concurrent authorship safe — are unaffected. Knowledge-base entries stay one file per entry, since each is already a document whose identifier is cited elsewhere.
- **First stable release.** The surface this kit ships — the fragment layouts, the `registries.json` schema, the `registry_tool.py` subcommands, and the generated-region markers — is now covered by Semantic Versioning: breaking changes to it require a major version, not a minor one. Repositories bootstrapped from 0.1.0 migrate with `registry_tool.py init` followed by `adopt` per registry, which infers the conventions already on disk rather than renaming anything already cited.

<!-- category: Deprecated -->

<!-- category: Removed -->

<!-- category: Fixed -->
### Fixed

- `check-kb-shape.sh` asserted identifier uniqueness against the pattern `ISSUE-[0-9]+`, which treats `ISSUE-7` and `ISSUE-007` as distinct — so a digit-width variant passed the uniqueness check. Shape is now asserted first, at an exact width, and mixing identifier schemes in one file is rejected
- Decision-record filenames now follow the MADR convention `adr-NNNN-short-title.md`, so `docs/adr/001-…` became `docs/adr/adr-0001-…`. Widening the number to four digits renumbered `ADR-001` to `ADR-0001` and `ADR-002` to `ADR-0002`; every live citation was updated in the same change. **Erratum:** the `[0.1.0]` section below refers to "ADR-001" and is immutable, so it is corrected here rather than edited — that record is now `ADR-0001`, at `docs/adr/adr-0001-repo-canonical-plugin-as-future-channel.md`.
- The drift check compares what a generated artifact *says* to its fragments — same entries, same content, any order — instead of comparing bytes. A union merge keeps both branches' blocks in arrival order and drops the blank line between them; byte-equality failed on every concurrent merge and demanded a regenerate commit each time, which was most of the friction the layout exists to remove. Real corruption still fails: a changed body, a missing entry, one identifier with two bodies.
- Union merge misfiled bullets when two branches each touched two changelog categories: git saw one contiguous change per branch and appended the second branch's whole block after the first's last section. Every category now carries a stable anchor line (an HTML comment, invisible when rendered), so each category is its own merge hunk and a bullet can only land under its own heading.
- Two concurrently added knowledge-base entries sharing two or more consecutive identical lines were interleaved by git's conflict refinement. Every rendered entry now ends with a line unique to it, and `check` refuses unfilled template placeholders — the usual way two entries acquire identical adjacent lines. The residual case is caught loudly by the drift check and documented as the boundary of what union merge can do.
- `.gitattributes` marked fragment directories `-merge`, which disables the text driver and forced a conflict whenever two branches edited *different* lines of the same entry. Now `merge=text`, the default, stated explicitly.
- `check-kb-shape.sh` hardcoded the identifier width while `registries.json` declared it, so a project on four-digit identifiers passed one gate and failed the other on the same file. The shell gate now reads `registries.json` when present.
- `registry_tool.py adopt --registry <name>` brings an existing hand-maintained `CHANGELOG.md` or knowledge base under the fragment layout losslessly; `bootstrap.sh` names that step instead of promising green gates on a brownfield install.
- Bootstrapping into a repository that already has an agentic workspace and populated registries now adopts rather than imposes. `registry_tool.py init` writes `registries.json` from the conventions on disk — an `adr-tools` directory of `0001-title.md` files, a knowledge base of `ISSUE-042` entries — so the identifier gate passes on existing records without renaming any. `adopt` accepts `## Unreleased` without brackets, files uncategorised bullets under Changed, and reads `###` entry headings with `-`/`—` separators. An existing `.gitattributes` gets the registry block appended under an idempotent marker; an existing `Makefile` is never edited, but the registry targets ship in `registry.mk` for a one-line include and bootstrap verifies the gates are reached. `check-ci-lint-coverage.sh` now fails when the registry gates are installed but the lint target never runs them — the previous behaviour was a green lint that checked nothing — and no longer rejects the commit that introduces the allowlist file. A brownfield acceptance test covers the whole sequence.

<!-- category: Security -->

## [0.1.0] — 2026-08-02

### Added

- Initial import: the agentic engineering guide (concepts, reference anatomy,
  generic blueprint, adoption playbook, maintenance flywheel, graph-engineering
  outlook).
- Starter kit with three entry points: `SETUP-PROMPT.md` (agent-driven, incl.
  the harmonize track for repos that already have agent configuration),
  `bootstrap.sh` (tool-detecting installer, `--with-meta` for the Level-4
  loop), and manual copy.
- Day-1 rule defaults: working principles (incl. plan-first/QRSPI),
  documentation, versioning & changelog.
- Shipped skills: prompt-enhancer, semver (vendored from
  https://github.com/h2nguyen/semver-skill, with validator and test suite).
- Level-4 meta layer behind `--with-meta`: workspace-audit skill + command,
  agent-coach meta-agent, workspace-changelog skeleton.
- Graph-ready debugging knowledge base plus `check-kb-shape.sh`, a runnable
  lint check for entry shape and typed cross-links.
- Templates for constitution, rules, skills, agents, commands, enforcement
  scripts, session hook, and tool settings.
- ADR-001 recording why this repository is canonical and an agent plugin is a
  future distribution channel.
