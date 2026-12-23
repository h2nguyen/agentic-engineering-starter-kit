# Installing the kit into a project

The target is the user's project, never this repository. Every command below
that changes a file is run against the target — with the target's path in the
command (`--target`, `git -C`, `make -C`), never by relying on the directory
you happen to be in. This repository is where a session installing the kit
usually starts, so a command that leaves the path out writes here.

**Started in the project, with only this kit's URL?** That is the usual
request: "apply this kit to my project" and a link. Get the kit first, into a
directory outside the project, and run everything below from that clone:

```bash
KIT="$(mktemp -d)/kit" && git clone --depth 1 https://github.com/h2nguyen/agentic-engineering-starter-kit "$KIT"
```

The project is then the directory you were started in: it is the target. Do
not work from the rendered README or a summary of it: read this file in the
clone. Never clone into the project; the installer refuses a kit inside its
target, because committed with the project it becomes an embedded repository.
Where `git clone` is refused, fetch
`starter-kit/SETUP-PROMPT.md` from `raw.githubusercontent.com` and follow it
instead: it works without the kit.

1. **Know the target.** You need the path of the project's git repository. If
   the user did not give one, ask.
2. **Know the tool.** One of `claude`, `agents`, `cursor`, `copilot`; `agents`
   is OpenAI Codex and every other tool that reads `AGENTS.md`, and `cursor` is
   Cursor, called Grok Build since November 2026. The
   installer detects it from what the target already has (`.claude/` or
   `CLAUDE.md`, `.cursor/` or `.cursorrules`, `.github/copilot-instructions.md`,
   `AGENTS.md`).
   If the target has none of these, or the files of more than one, and the
   user did not say, ask. Do not guess: run from an agent, the installer has
   nobody to ask either, and it stops before writing until `--tool` names one.
   The tool you are running in is not the answer: a team may use another.
   If the team uses two, still install for one:
   [Using two tools](starter-kit/README.md#using-two-tools) says which, and
   what to add.
3. **Look before you install.** If the target already has agent instructions,
   rules or skills of its own, do not run the installer on your own judgement:
   follow the Harmonize track in
   [`starter-kit/SETUP-PROMPT.md`](starter-kit/SETUP-PROMPT.md), which
   preserves what works and needs the user's approval for every change to an
   existing file. The installer stops there too, before it writes anything,
   and names what it found. Add `--alongside-existing` only once the user has
   approved the plan that installs the kit beside those files.
4. **Branch in the target, with nothing unfinished in it.** The first command
   must print nothing. If it prints something, the user has work there that is
   not committed, and the commit of the install would take it in: ask them to
   commit or stash it, and do not do that for them. A `.env` file with real
   values belongs in `.gitignore`, never in a commit: say so. Never work on the
   default branch.
   ```bash
   git -C /path/to/project status --short
   git -C /path/to/project checkout -b chore/agentic-workspace
   ```
   A new project without any commit has no default branch yet. Make it before
   the second command: otherwise the work branch takes its place, and a pull
   request has nothing to go into.
   ```bash
   git -C /path/to/project commit --allow-empty -m "chore: start the project"
   ```
5. **Run the installer from this repository.** It never overwrites a file.
   ```bash
   ./starter-kit/bootstrap.sh --target /path/to/project --tool <tool>
   ```
   On Claude Code, add `--source-paths '<glob>,<glob>'` naming where the
   project's source is (`'src/**,scripts/**'`); ask the user if the
   repository does not make it evident. Without it two rules that are about
   source load into every session
   ([Load classes](starter-kit/README.md#load-classes-of-the-rules-claude-code)).
   Two weekly workflows are left out unless a flag names them. Step 10 offers
   them to the user.
   Read what it prints: which kit it is (the `Kit:` line), what it installed,
   what it skipped because it already existed, and the next steps for this
   particular project.
6. **Fill in what only the project can supply**, in the target:
   - the constitution's `<placeholders>` — the project in one paragraph, its
     commands (the one that runs a single test included) and its traps: ask the
     user what misled people before. Leave out what does not exist, and what
     the files show anyway, such as a list of frameworks. Run a command before
     you write it down. Do not run one that deploys, publishes, deletes data or
     changes a database: read what it does, and write `not run, ask first`
     beside it. A constitution that was already there was left as it was,
     because it is the user's: propose what it lacks, which the installer
     names, and add it when they agree;
   - the project's own checks, in the `Makefile` the installer added. Replace
     the two lines under `test:` with the command that runs all its tests: until
     then `make test` fails, and CI runs none of them. With pytest, add
     `--ignore=scripts/tests`, or the kit's own tests count as the project's.
     Give its linter, its format check and its type check a target each, and
     name them on the `lint:` line: the constitution calls `make lint` every
     check. Leave out one that fails today, and tell the user. A CI run starts
     from a clean clone: add the step that installs what the project needs
     (`npm ci`, for instance) to
     `.github/workflows/lint.yml`, above `make lint`. Where another platform
     runs the CI, the installer left that file out: add a job that runs
     `make lint` to the project's own
     ([example](starter-kit/README.md#ci-on-another-platform));
   - whose feedback counts, in `.agent-feedback-authors` — ask the user for
     the commit emails and logins; never infer them from the history;
   - `project-annotations.md` beside the rules, the project's half of the
     comments-and-annotations rule: the two `<fill in: …>` in it, and whether
     its four other answers are true in this project —
     [how](starter-kit/README.md#adopting-the-comments-and-annotations-rule).
     The rule itself is used as shipped; edit nothing in it.
7. **Do what the installer said it left to you**, as far as it applies:
   - The project had a Makefile: add the lines it printed. If `make lint` does
     not run the project's tests, linter and type check yet, put their targets
     on the new `lint:` line too.
   - It named a workflow that has a job called `lint` too: ask the user which
     of the two gets another name, or whether the steps of the kit's `lint.yml`
     move into theirs. In that case delete the kit's file and list
     `.github/workflows/lint.yml` in the target's `.starter-kit-declined`.
     GitHub tells required checks apart by the job's name alone.
   - The project had a changelog or a knowledge base: run the `adopt` command
     it printed. From then on nobody types into that file: run the search it
     printed as well, and correct, with the user's approval, every line that
     still tells people to.
   - The project records its decisions somewhere the installer could not see:
     delete the `adr` registry it declared from the target's `registries.json`,
     and say in the constitution where decisions live. The documentation rule
     defers to that.
   - The project had a `.claude/settings.json`: show the user what it printed
     for that file (the two hook entries, the rules for `.env` files), and add
     it only with their approval. That file is theirs.
   - It named `.env` files that git does not ignore: show them to the user
     before the commit in step 9.
   - It added a `CLAUDE.md` beside an `AGENTS.md` of the project's own: keep the
     last line of the new file, `@AGENTS.md`. Claude Code reads `AGENTS.md` by
     itself only while there is no `CLAUDE.md`. Leave out of `CLAUDE.md` what
     `AGENTS.md` already says.
   - A skill it installed is one the user already has from elsewhere, such as
     an organisation plugin or a user-level skill: say so, and with their
     approval delete the kit's copy and list its path in the target's
     `.starter-kit-declined`. A later run of the installer puts back what is
     missing and not listed there. (One file it holds back beside a comments
     rule that was already there: `project-annotations.md`.)
8. **Verify.** In the target, `make constitution` and then `make lint` must
   each exit 0. `make constitution` is the check on step 6: it names every
   template placeholder still in the constitution or in
   `project-annotations.md`, and every link to a file that does not exist.
   `make lint` does not check either, so it is not enough alone. It must show
   an `OK:` line for each gate and no `FAIL`. (Where another platform than GitHub
   runs the CI, `ci-lint-coverage` prints `SKIP:`, and that is right.) Run
   `make registry-test` once too: the kit's own suites show that its tools work
   on this machine. If the project has tests, `make lint` must run them: break
   one assertion, see it fail, and undo it. A failure names the file, the line
   and the fix;
   [Troubleshooting](starter-kit/README.md#troubleshooting) lists the common ones.
   Then run the project's own format, lint and test commands. If one of them
   rejects a file of the kit, exclude that file, do not reformat it:
   [how](starter-kit/README.md#your-own-formatter-rejects-the-kits-files).
9. **Commit on the branch.** Do not push or open a pull request unless asked.
   If you are asked to push and open the pull request, look at the run that
   follows — the installed workflow starts on a pull request, not on the push
   of a branch. Ask for the target's runs, not this repository's, which has a
   workflow of the same name:
   ```bash
   gh run list --repo <owner>/<repo> --workflow lint.yml --limit 5
   ```
   It must show a completed run that succeeded. A workflow file is not a
   run, and no gate in `make lint` can tell the difference. On another
   platform, look at the run of the job you added.
   Do not copy `starter-kit/` or clone the kit into the project; if a copy is
   there, leave it out of the commit. The install itself needs no changelog fragment: the
   project's changelog describes the project, not its agent workspace.
10. **Report** which kit was installed (the installer's `Kit:` line; the
    install records the same in `.starter-kit-version`, which is committed
    with it and never edited by hand), what was installed, what you filled in and
    what each fact came from, and what you guessed and want confirmed. Then:
    - what the kit deliberately defers until the project shows a need for it,
      each with a signal that someone or something will notice while the
      deferred artifact does not exist;
    - whether a CI run was seen to succeed, or that CI is not confirmed and
      why (nothing was pushed), and that the default branch needs `lint` as a
      required status check;
    - that changelog entries wait in `changelog.d/` until a release writes them
      into `CHANGELOG.md`, so that no two pull requests change that file. Where
      the project cuts no releases, as a question: a section by date now and
      then (`registry_tool.py release --registry changelog --version <date>`),
      or every entry in the file at once? The second makes two open pull requests
      with an entry each conflict on GitHub, which decides without `merge=union`.
      If that is what they want, delete the `"assemble": "at-release"` line from
      the target's `registries.json`, run `make registry-generate` and commit;
    - the two weekly workflows, as a question. They are the only parts of the
      kit that use the network, both run on GitHub, and both write to issues
      only. The feedback digest (`--with-coach-schedule`) posts the week's
      `Agent-Feedback:` lines to an issue. On an install for Claude Code, once
      the repository has an API key or a Claude subscription token as a secret, a
      Claude model also reads the repository's files there and comments the
      coach's proposals. The check for a newer kit (`--with-upgrade-notice`)
      lists the kit's release tags and opens an issue when one is newer than the
      install records. Only on a yes, run the installer again with that flag and
      commit what it adds;
    - on Claude Code, which rules are bound to which paths, and that what
      really loads has to be checked in a new session with the
      `rule-load-check` skill: this session cannot see the rules it installed;
    - how to go on: the request for a first task, from step 6 of
      [After installing](README.md#after-installing). Give its text, because the
      user may have no copy of the kit, and the web address of
      [the steps that follow it](https://github.com/h2nguyen/agentic-engineering-starter-kit/blob/main/AGENTIC-ENGINEERING-GUIDE.md#46-one-task-from-request-to-merge).

Stop and ask the user, instead of deciding yourself, when: the tool is
unknown, or the target has more than one; the target already has an agent workspace; a command you were going
to document does not run; or a step would overwrite or delete a file that was
there before you.

For a setup that also mines the project's history for its conventions, use
[`starter-kit/SETUP-PROMPT.md`](starter-kit/SETUP-PROMPT.md) as the
instructions of a session started at the project's root.
