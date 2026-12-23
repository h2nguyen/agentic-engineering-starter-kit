#!/usr/bin/env bash
# ACCEPTANCE TEST: bootstrap.sh is safe to re-run on a repository it created
# from scratch, and every tool layout receives the same rules.
#
# The contract:
#   1. a second run on a freshly bootstrapped repository changes nothing — no
#      file modified, no file added, and the .gitattributes registry block
#      present exactly once (test-brownfield-adoption.sh covers the case where
#      the block was appended to a file that already existed);
#   2. every tool layout gets the constitution, every shipped rule and the day-1
#      skills, each where that tool has them, with the constitution's rule links
#      retargeted — and the typed links the installed files carry resolve there;
#   3. no hook is registered that does nothing: the SessionStart skeleton is a
#      template, and a registered hook command runs from a path with a space;
#   4. what the adopter declined in .starter-kit-declined stays out, on a first
#      install and on every re-run;
#   5. the installer says which kit it is, so the install can be recorded;
#   6. a checkout of the kit's repository inside the target is refused before
#      anything is written — committed, it becomes an embedded repository;
#   7. a first install into a target with an agent workspace of its own stops
#      before anything is written and names the Harmonize track, until
#      --alongside-existing says the user approved installing beside it;
#   8. a file that cannot be written ends the run with an error; it is never
#      listed as installed;
#   9. what the run prints fits the project it ran in: what was kept, what git
#      ignores, whose CI it is, and commands that work when they are pasted.
#
# Usage: test-bootstrap-rerun.sh [-v]
set -uo pipefail
unset MAKEFLAGS MFLAGS MAKELEVEL   # of the make that runs this suite: the make it starts would answer differently
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
VERBOSE=0; [ "${1:-}" = "-v" ] && VERBOSE=1
KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PY="$KIT_DIR/scripts/python.sh"   # Python under whatever name this machine gives it
WORK="$(mktemp -d)"; trap '[ "$VERBOSE" -eq 1 ] || rm -rf "$WORK"' EXIT
pass=0; fail=0
ok()  { printf '  ok   — %s\n' "$1"; pass=$((pass + 1)); }
bad() { printf '  FAIL — %s\n' "$1"; fail=$((fail + 1)); }

# Runs from the kit itself; a repo it was installed into has no bootstrap.sh.
BOOTSTRAP="$KIT_DIR/bootstrap.sh"
if [ ! -f "$BOOTSTRAP" ]; then
  echo "SKIP: bootstrap.sh not found beside this test (only runs from the kit itself)"
  exit 0
fi

fresh_repo() { # $1 = dir
  mkdir -p "$1"; git -C "$1" init -q -b main
  git -C "$1" config user.email t@example.invalid; git -C "$1" config user.name t
  git -C "$1" config commit.gpgsign false
}
flat() { tr '\n' ' ' < "$1" | tr -s ' '; }   # a text without its line breaks: they move with every edit

echo "=== greenfield: a second bootstrap run is a no-op ==="
R="$WORK/greenfield"; fresh_repo "$R"
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/run1.log" 2>&1 || { bad "first run exited non-zero"; cat "$WORK/run1.log"; }
git -C "$R" add -A >/dev/null; git -C "$R" commit -q -m "bootstrap" 2>/dev/null
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/run2.log" 2>&1 || { bad "second run exited non-zero"; cat "$WORK/run2.log"; }
changed="$(git -C "$R" status --short)"
[ -z "$changed" ] && ok "second run modified or added nothing" || bad "second run changed the tree: $(echo "$changed" | tr '\n' ' ')"
markers="$(grep -c '>>> starter-kit registries >>>' "$R/.gitattributes")"
[ "$markers" -eq 1 ] && ok ".gitattributes carries the registry block marker exactly once" || bad "marker present $markers times"
attrs="$(grep -c '^/CHANGELOG.md .*merge=union' "$R/.gitattributes")"
[ "$attrs" -eq 1 ] && ok "and the CHANGELOG.md merge attribute exactly once" || bad "CHANGELOG.md attribute present $attrs times"
# The changelog of a package, which no registry declares, was merged like that too: a
# conflict between two releases became one section that mixes them, and no gate reads it.
[ "$(git -C "$R" check-attr merge -- CHANGELOG.md web/CHANGELOG.md | sed 's/.* //' | tr '\n' ' ')" = "union unspecified " ] \
  && ok "and it is for that file only, not for a CHANGELOG.md in another folder" \
  || bad "the merge setting is wrong: $(git -C "$R" check-attr merge -- CHANGELOG.md web/CHANGELOG.md | tr '\n' ' ')"
[ "$( cd "$R" && make -n 2>/dev/null )" = "$( cd "$R" && make -n lint 2>/dev/null )" ] \
  && ok "a bare 'make' runs lint, the first target of the installed Makefile" \
  || bad "a bare 'make' does not run lint but: $( cd "$R" && make -n 2>&1 | sed -n '1p' )"
grep -q 'registry block already present' "$WORK/run2.log" \
  && ok "second run reports the block as already present" || bad "second run did not recognise its own block"
# A re-run is how the Level-4 layer and newer kit files arrive, so its output
# is read by someone whose repository is ALREADY in the fragment layout. The
# kept-file hint used to fire for any changelog or knowledge base it skipped,
# and told that reader to adopt files the kit itself had generated.
! grep -q 'adopt --registry' "$WORK/run2.log" \
  && ok "second run does not tell a repository already in the fragment layout to adopt" \
  || bad "second run tells an already-migrated repository to run adopt"

# A fresh install has to read as canonical. The changelog template used to ship
# an empty generated region, which is not what the generator writes for an
# empty registry, so the first `make lint` of a brand-new repository said its
# changelog was "non-canonical after a merge" — in a repository with no merge.
( cd "$R" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
changed="$(git -C "$R" status --short)"
[ -z "$changed" ] && ok "regenerating a fresh install changes nothing" \
  || bad "the installed templates are not what the generator writes: $(echo "$changed" | tr '\n' ' ')"
git -C "$R" checkout -q -- . 2>/dev/null
drift="$( cd "$R" && ./scripts/check-registry-drift.sh 2>&1 )"
case "$drift" in
  *non-canonical*) bad "a fresh install's drift gate reports a merge that never happened" ;;
  *) ok "a fresh install's drift gate reports nothing to normalise" ;;
esac
# Regenerating deletes what somebody typed into the generated part. The gate
# used to answer every difference with "regenerate": the entry was gone, and
# everything was green.
awk '{ print } /^<!-- BEGIN GENERATED: changelog/ { print "### Fixed"; print ""; print "- INV-117 typed by hand." }' \
  "$R/CHANGELOG.md" > "$WORK/typed.md" && cp "$WORK/typed.md" "$R/CHANGELOG.md"
drift="$( cd "$R" && ./scripts/check-registry-drift.sh 2>&1 )" && bad "the drift gate passed an entry typed into the generated part"
case "$drift" in
  *"BEFORE YOU REGENERATE"*"INV-117 typed by hand."*"new --registry changelog"*"make registry-generate"*)
    ok "the drift gate says to move a typed entry into a fragment before regenerating" ;;
  *) bad "the drift gate sends a typed entry straight to the command that deletes it" ;;
esac
git -C "$R" checkout -q -- CHANGELOG.md
printf '# A thing fails\n\n**Symptom:** a\n\n**Investigation Trail:** b\n\n**Root Cause:** c\n\n**Fix:** d\n\n**Prevention:** e\n\n**Debug Shortcut:** f\n' > "$R/docs/DEBUGGING-KNOWLEDGE-BASE.d/2026-08-29-a-thing-fails.md"
drift="$( cd "$R" && ./scripts/check-registry-drift.sh 2>&1 )"
[ "$(printf '%s\n' "$drift" | grep -v 'BEGIN GENERATED' | grep -c 'registry-generate')" -eq 1 ] && case "$drift" in *"BEFORE YOU"*) false ;; esac \
  && ok "control: a fragment nobody regenerated for gets one instruction, and no warning" \
  || bad "an ordinary forgotten regenerate gets more than one instruction"
rm -f "$R/docs/DEBUGGING-KNOWLEDGE-BASE.d/2026-08-29-a-thing-fails.md"
# The catalog is in the kit, not in the repository installed into. With
# --target the two are different directories, and a relative path names a
# file the reader's repository does not have.
grep -q "$KIT_DIR/skills/common-catalog.md" "$WORK/run1.log" \
  && ok "the next steps name the skills catalog by a path that exists" \
  || bad "the next steps name the skills catalog by a path relative to nothing"
# init runs after the installer has put the changelog and the knowledge base
# in place, and used to describe them as things the repository "already" had.
! grep -qE 'already carries|knowledge base: present' "$WORK/run1.log" \
  && ok "a first install is not told its repository already had a changelog and a knowledge base" \
  || bad "init describes the files the installer just created as already present"
# What the first run says to do is done by the second. A re-run is read by
# someone upgrading, and it never updates a file — so it has to say that, and
# where the upgrade steps are, instead of repeating the first-install list.
grep -q 'Upgrading an existing install' "$WORK/run2.log" \
  && ok "a re-run says it updated nothing and points at the upgrade steps" \
  || bad "a re-run reads like a first install and never mentions upgrading"
! grep -q 'Upgrading an existing install' "$WORK/run1.log" \
  && ok "and a first install does not" || bad "a first install talks about upgrading"
grep -q "replace every <placeholder>" "$WORK/run1.log" && ! grep -q "replace every <placeholder>" "$WORK/run2.log" \
  && ok "and a re-run does not repeat the first-install steps" \
  || bad "a re-run tells a repository that has the kit to fill in the constitution again"
# An agent is sent to the file that has the rest of the procedure, and to the
# step it is at: not to a page that sends it on.
guide="$(sed -n '/Installed by an agent/{n;s/^ *\(.*\):$/\1/p;}' "$WORK/run1.log")"
[ -f "$guide" ] && grep -q '^5\. \*\*Run the installer' "$guide" && grep -q "after step 5, 'Run the installer'" "$WORK/run1.log" \
  && ok "an agent is sent to the step after 'Run the installer', in the file that has it" \
  || bad "the file an agent is sent to does not have the step the installer names: '$guide'"
# A workflow file is not a run. An install was "finished" with lint green and
# every CI run aborted before its first step, on an unprotected default
# branch. The installer cannot see a run; it can say that one has to be seen.
flat "$WORK/run1.log" | grep 'pull request is open.* gh run list --workflow lint.yml .*required status check' >/dev/null \
  && ok "the next steps say to see a completed run of the lint workflow once the pull request is open, and to make lint a required status check" \
  || bad "a first install does not name the workflow's run on the pull request, or the required status check"
! grep -q 'gh run list' "$WORK/run2.log" \
  && ok "and a re-run does not repeat it" || bad "a re-run repeats the first-install CI step"
grep -q "under 'test:'" "$WORK/run1.log" \
  && ok "the next steps say where the command that runs the project's tests goes" \
  || bad "the next steps never say that the installed Makefile runs none of the project's tests"
# Green on the machine that installed it, red on the pull request: a CI run has
# the repository and not what the project's tests need to start.
flat "$WORK/run1.log" | grep 'installs what your project needs for its tests' >/dev/null \
  && grep -B 6 'run: make lint' "$R/.github/workflows/lint.yml" | grep '#   - run: npm ci' >/dev/null \
  && ok "the next steps and the workflow say where the project's dependencies are installed in CI" \
  || bad "neither the next steps nor the workflow say that CI starts without the project's dependencies"
mkdir -p "$WORK/own-ci/.github/workflows"; fresh_repo "$WORK/own-ci"; printf 'name: lint\non: [pull_request]\njobs:\n  lint:\n    runs-on: ubuntu-latest\n    steps:\n      - run: make lint\n' > "$WORK/own-ci/.github/workflows/lint.yml"
"$BOOTSTRAP" --tool claude --target "$WORK/own-ci" > "$WORK/own-ci.log" 2>&1
! grep -q 'installs what your project needs' "$WORK/own-ci.log" \
  && ok "control: a repository that keeps its own lint.yml is not told so" \
  || bad "a repository that keeps its own lint.yml is told to change the kit's"
! grep -q "under 'test:'" "$WORK/run2.log" \
  && ok "and a re-run does not repeat it" || bad "a re-run repeats the first-install step about the tests"
# The job runs the code of the pull request. Without a permissions block its
# token has the rights the repository or the organization sets as the default,
# and that can be write access.
reads_only() { # $1 = workflow file → 0 when reading the contents is its token's only right
  awk '/^permissions:/ { blocks++; inside = 1; next }
       inside && /^  [a-z-]+:/ { rights = rights $0; next }
       { inside = 0 }
       END { exit !(blocks == 1 && rights == "  contents: read") }' "$1"
}
W="$WORK/greenfield/.github/workflows/lint.yml"
reads_only "$W" && ok "the lint workflow's token may read the contents and nothing else" \
  || bad "the lint workflow does not limit its token: $(grep -A2 '^permissions:' "$W" || echo 'no permissions block')"
sed 's/^  contents: read$/  contents: write/' "$W" > "$WORK/lint-writes.yml"
! reads_only "$WORK/lint-writes.yml" \
  && ok "control — write access is noticed" || bad "control: the check accepts a token that may write"
# An agent filling in the constitution keeps whatever the template shows. The
# next steps have to say that an example with no counterpart is deleted.
grep -qi 'delete' "$WORK/run1.log" \
  && ok "the next steps say to delete template examples the project has no counterpart for" \
  || bad "the next steps never say what to do with an example the project lacks"

# An install that predates project-annotations.md has its rows and pointers
# inside the comments rule. A re-run that added the unfilled template would
# load placeholders into every session and fail a `constitution` check the
# adopter chained into lint — so the upgrade steps create the file, and a
# re-run does not.
rm -f "$R/.claude/rules/project-annotations.md"
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/run3.log" 2>&1
[ ! -e "$R/.claude/rules/project-annotations.md" ] \
  && grep -q 'project-annotations.md (not added beside a comments rule that was already here' "$WORK/run3.log" \
  && ok "a re-run does not add an unfilled project-annotations.md to an existing install, and says where the upgrade steps create it" \
  || bad "a re-run installed the project-annotations.md template into an existing install, or skipped it without saying why"
git -C "$R" checkout -q -- . 2>/dev/null
# The reason to hold the file back is the comments rule that was already
# there, with the adopter's rows in it — not the kit having been installed.
# Where the rule itself is new to the repository (an install from before the
# rule existed, a second tool layout, a repository that had the registry tool
# for another reason), it names project-annotations.md "beside this file",
# and a run that installed the rule without the file left a pointer to nothing.
rm -f "$R/.claude/rules/project-annotations.md" "$R/.claude/rules/comments-and-annotations.md"
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/run4.log" 2>&1
[ -f "$R/.claude/rules/comments-and-annotations.md" ] && [ -f "$R/.claude/rules/project-annotations.md" ] \
  && ok "where the comments rule is new to the repository too, a re-run installs its project half with it" \
  || bad "a re-run installed comments-and-annotations.md and held back the project-annotations.md it names"
git -C "$R" checkout -q -- . 2>/dev/null
T="$WORK/second-layout"; fresh_repo "$T"
"$BOOTSTRAP" --tool copilot --target "$T" >/dev/null 2>&1
"$BOOTSTRAP" --tool claude --target "$T" > "$WORK/second-layout.log" 2>&1
[ -f "$T/.claude/rules/comments-and-annotations.md" ] && [ -f "$T/.claude/rules/project-annotations.md" ] \
  && ( cd "$T" && ./scripts/check-constitution.sh CLAUDE.md 2>&1 | grep "project-annotations.md' names a file that does not exist" >/dev/null ); rc=$?
[ -f "$T/.claude/rules/project-annotations.md" ] && [ "$rc" -ne 0 ] \
  && ok "a second tool layout added to a repository that has the kit gets the rule and its project half, and its constitution links nothing that is missing" \
  || bad "adding --tool claude to a copilot install left .claude/rules/ without project-annotations.md"
# Declined is declined, and says so — not "an existing install".
rm -f "$R/.claude/rules/project-annotations.md"
printf '.claude/rules/project-annotations.md   # our markers are in the constitution\n' > "$R/.starter-kit-declined"
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/run5.log" 2>&1
grep -q 'project-annotations.md (declined in .starter-kit-declined)' "$WORK/run5.log" \
  && ok "a declined project-annotations.md is reported as declined" \
  || bad "a declined project-annotations.md is reported as: $(grep 'project-annotations.md (' "$WORK/run5.log" | head -1 | cut -c1-120)"
rm -f "$R/.starter-kit-declined"; git -C "$R" checkout -q -- . 2>/dev/null

echo "=== run without --target: a project is installed into, the kit's own repository is not ==="
# The kit's repository carries agent instructions of its own now, so tool
# detection succeeds there. Run from its root with no --target, the installer
# would install the kit into the kit. A project that merely holds a copy of
# starter-kit/ is the legitimate no-argument case and must keep working.
K="$WORK/kit-root"; mkdir -p "$K"; cp -R "$KIT_DIR" "$K/starter-kit"; : > "$K/AGENTIC-ENGINEERING-GUIDE.md"
( cd "$K" && ./starter-kit/bootstrap.sh --tool claude > "$WORK/self.log" 2>&1 ); rc=$?
[ "$rc" -ne 0 ] && [ ! -e "$K/CLAUDE.md" ] && [ ! -e "$K/registries.json" ] \
  && ok "run from the kit's own repository with no --target, the installer refuses and writes nothing" \
  || bad "the installer installed the kit into its own repository (exit $rc)"
grep -q -- '--target' "$WORK/self.log" && ok "and it says to name the repository to install into" \
  || bad "the refusal does not mention --target"
# starter-kit/ itself is no project either. Standing in it, "./bootstrap.sh
# --tool claude" put the constitution and the gates among the templates.
for how in "" "--target ."; do
  ( cd "$K/starter-kit" && ./bootstrap.sh --tool claude $how > "$WORK/inside.log" 2>&1 ); rc=$?
  [ "$rc" -ne 0 ] && [ ! -e "$K/starter-kit/CLAUDE.md" ] && [ ! -e "$K/starter-kit/registries.json" ] \
    && ok "run inside starter-kit/ with ${how:-no --target}, it refuses and writes nothing" \
    || bad "run inside starter-kit/ with ${how:-no --target}, it installed the kit into its own templates (exit $rc)"
done
P="$WORK/copied-in"; fresh_repo "$P"; cp -R "$KIT_DIR" "$P/starter-kit"
( cd "$P" && ./starter-kit/bootstrap.sh --tool agents > "$WORK/copied-in.log" 2>&1 ); rc=$?
[ "$rc" -eq 0 ] && [ -f "$P/AGENTS.md" ] \
  && ok "a project holding a copy of starter-kit/ still installs with no --target" \
  || bad "the no-argument install into a project stopped working (exit $rc)"

echo "=== the user's unfinished work is not the install's ==="
# An install in the middle of someone's work: `git add -A` took the unfinished
# line into the commit of the install, and nothing had mentioned it.
U="$WORK/unfinished"; fresh_repo "$U"; mkdir -p "$U/src"; echo 'ready' > "$U/src/app.py"
git -C "$U" add -A; git -C "$U" commit -q -m one
"$BOOTSTRAP" --tool claude --target "$U" > "$WORK/unfinished-clean.log" 2>&1 < /dev/null
! grep -q 'not committed' "$WORK/unfinished-clean.log" \
  && ok "control — with everything committed the run says nothing about it" || bad "control: a clean repository is told it has uncommitted changes"
U="$WORK/unfinished-2"; fresh_repo "$U"; mkdir -p "$U/src"; echo 'ready' > "$U/src/app.py"
git -C "$U" add -A; git -C "$U" commit -q -m one; echo 'unfinished' >> "$U/src/app.py"; echo 'a note' > "$U/notes.txt"
"$BOOTSTRAP" --tool claude --target "$U" > "$WORK/unfinished.log" 2>&1 < /dev/null; rc=$?
[ "$rc" -eq 0 ] && grep -q 'not committed' "$WORK/unfinished.log" \
  && grep -q '^ *M src/app.py$' "$WORK/unfinished.log" && grep -q '^ *?? notes.txt$' "$WORK/unfinished.log" \
  && ! grep -q '^ *?? \(CLAUDE.md\|scripts/\)$' "$WORK/unfinished.log" \
  && ok "with a changed and a new file of the user's, it installs and names those two, not its own" \
  || bad "the run does not name the user's uncommitted files (exit $rc)"
grep -q 'branches: \[main, master\]' "$U/.github/workflows/lint.yml" && ! grep -q 'commit to main' "$U/CLAUDE.md" \
  && ok "the installed workflow and constitution hold on a default branch called master too" \
  || bad "the installed workflow or constitution knows only a branch called main"

echo "=== the SessionStart skeleton is a template, not a registered hook that does nothing ==="
# It used to be installed, registered and run in every session, where it
# checked nothing and printed "toolchain ready" — and what a SessionStart hook
# prints is added to the session's context. A project that needs environment
# setup copies the template; every other project has no such hook.
R="$WORK/with space"; fresh_repo "$R"
"$BOOTSTRAP" --tool claude --target "$R" >/dev/null 2>&1 || bad "bootstrap into a path with a space exited non-zero"
[ ! -e "$R/.claude/hooks/session-start.sh" ] && ! grep -q 'SessionStart' "$R/.claude/settings.json" \
  && ok "a fresh install has no session-start hook and registers none" \
  || bad "a fresh install still installs or registers the session-start skeleton"
T="$R/docs/agent-templates/session-start.sh.template"
[ -f "$T" ] && ok "the skeleton is in docs/agent-templates/, where a later session finds it" \
  || bad "no session-start template in docs/agent-templates/"
grep -q '"SessionStart"' "$T" 2>/dev/null \
  && ok "and it carries the settings.json entry that registers it" \
  || bad "the template does not say how to register the hook"
env_file="$WORK/claude-env"; : > "$env_file"
out="$(CLAUDE_ENV_FILE="$env_file" bash "$T" 2>/dev/null)"; rc=$?
[ "$rc" -eq 0 ] && [ -z "$out" ] \
  && ok "copied as it is, it runs and prints nothing: it reports no state it did not check" \
  || bad "the unfilled skeleton exits $rc and prints: $out"
CLAUDE_ENV_FILE="$env_file" bash "$T" >/dev/null 2>&1
lines="$(wc -l < "$env_file" | tr -d ' ')"
[ "$lines" -eq 1 ] && ok "a second SessionStart (resume, compaction) appends nothing new" || bad "the env file has $lines lines after two starts"
# Hook commands run through `sh -c`. Unquoted, $CLAUDE_PROJECT_DIR splits at a
# space and the hook exits 127 — a non-blocking error, so it is silently gone.
cmd="$("$PY" -c 'import json,sys; print(json.load(open(sys.argv[1]))["hooks"]["PostToolUse"][0]["hooks"][0]["command"])' "$R/.claude/settings.json")"
CLAUDE_PROJECT_DIR="$R" sh -c "$cmd" </dev/null >/dev/null 2>&1; rc=$?
[ "$rc" -eq 0 ] && ok "a registered hook command runs from a project path with a space" || bad "the hook command exited $rc from a path with a space"

echo "=== what the adopter declined stays out ==="
# The installer adds whatever is missing, so it could not tell a file the
# adopter deleted on purpose from one that is new in this kit: a skill removed
# because the organisation ships the same one came back with every upgrade.
R="$WORK/declined"; fresh_repo "$R"
"$BOOTSTRAP" --tool claude --target "$R" >/dev/null 2>&1
git -C "$R" add -A >/dev/null; git -C "$R" commit -q -m "bootstrap" 2>/dev/null
rm -rf "$R/.claude/skills/semver"
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/declined-control.log" 2>&1
[ -d "$R/.claude/skills/semver" ] && ok "control — with no decline list, a re-run puts a deleted skill back" \
  || bad "control: a re-run did not restore a deleted skill, so the cases below prove nothing"
grep -q '\.starter-kit-declined' "$WORK/declined-control.log" \
  && ok "and a re-run that installed something says how to keep it out" \
  || bad "a re-run that restored a deleted file never mentions .starter-kit-declined"
rm -rf "$R/.claude/skills/semver" "$R/.claude/skills/prompt-enhancer" "$R/scripts/tests/test-parallel-merge.sh"
printf '%s\n' '# the organisation plugin ships both skills' '.claude/skills/semver/' \
  '.claude/skills/prompt-enhancer/SKILL.md   # same' '' 'scripts/tests/test-parallel-merge.sh' > "$R/.starter-kit-declined"
list_before="$(cat "$R/.starter-kit-declined")"
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/declined.log" 2>&1 || bad "a re-run with a decline list exited non-zero"
[ ! -e "$R/.claude/skills/semver" ] && [ ! -e "$R/.claude/skills/prompt-enhancer/SKILL.md" ] \
  && [ ! -e "$R/scripts/tests/test-parallel-merge.sh" ] \
  && ok "listed, all three stay out: a directory, a file, and a file inside a directory the installer merges into" \
  || bad "a declined path was installed anyway: $(cd "$R" && ls -d .claude/skills/semver .claude/skills/prompt-enhancer/SKILL.md scripts/tests/test-parallel-merge.sh 2>/dev/null | tr '\n' ' ')"
[ "$(grep -c 'declined in \.starter-kit-declined' "$WORK/declined.log")" -eq 3 ] \
  && ok "and each is reported as declined" \
  || bad "the run does not report three declined paths: $(grep -c 'declined in' "$WORK/declined.log")"
[ "$(cat "$R/.starter-kit-declined")" = "$list_before" ] && ok "the installer does not edit the list" \
  || bad "the installer changed .starter-kit-declined"
# The step that connects the gates named one that is not there. Done as printed, it broke `make lint`.
rm "$R/scripts/check-graph-links.sh"; echo scripts/check-graph-links.sh >> "$R/.starter-kit-declined"
sed -i.bak -E '/^lint:/s/ graph-links//' "$R/Makefile" && rm "$R/Makefile.bak"
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/declined-gate.log" 2>&1
sed -i.bak -E '/^lint:/s/ kb-shape//' "$R/Makefile" && rm "$R/Makefile.bak"
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/declined-gate2.log" 2>&1
grep -q "already reaches every gate" "$WORK/declined-gate.log" && grep -q "does not reach: kb-shape$" "$WORK/declined-gate2.log" \
  && ok "a declined gate is not to be connected to the Makefile; one that is there and not connected is" \
  || bad "the run asks to connect: $(grep -h "does not reach" "$WORK/declined-gate.log" "$WORK/declined-gate2.log" | tr '\n' ' ')"
R="$WORK/declined-first"; fresh_repo "$R"
printf '.claude/skills\n' > "$R/.starter-kit-declined"
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/declined-first.log" 2>&1
[ ! -e "$R/.claude/skills" ] && [ -f "$R/.claude/rules/documentation.md" ] \
  && ok "a list written before the first install is honoured, and a directory line covers everything beneath it" \
  || bad "a first install ignored the decline list: $(ls "$R/.claude/skills" 2>/dev/null | tr '\n' ' ')"
( cd "$R" && make lint > "$WORK/declined-first-lint.log" 2>&1 ) \
  && ok "and the install without the kit's skills lints green" \
  || { bad "an install with the skills declined fails its lint:"; grep -E '^FAIL|Error' "$WORK/declined-first-lint.log" | head -3 | sed 's/^/         /'; }

# A skill of several files was copied as a folder, and the list asked about the
# folder only: the lines below did nothing, and nothing said so.
R="$WORK/declined-inside"; fresh_repo "$R"
printf '%s\n' '.claude/skills/semver/tests/' '.claude/skills/ai-engineering-workspace-audit/SKILL.md' > "$R/.starter-kit-declined"
"$BOOTSTRAP" --tool claude --with-meta --target "$R" > "$WORK/declined-inside.log" 2>&1
[ ! -e "$R/.claude/skills/semver/tests" ] && [ ! -e "$R/.claude/skills/ai-engineering-workspace-audit" ] \
  && [ -x "$R/.claude/skills/semver/scripts/semver_tool.py" ] \
  && [ "$(grep -c 'declined in \.starter-kit-declined' "$WORK/declined-inside.log")" -eq 2 ] \
  && ok "a folder or a file inside a skill stays out too, and the rest of the skill goes in" \
  || bad "a declined part of a skill was installed: $(cd "$R" && find .claude/skills -path '*semver/tests*' -o -path '*workspace-audit*' | tr '\n' ' ')"

# The two files the installer writes without copying one: it extends the first
# and infers the second, and asked the list about neither.
R="$WORK/declined-written"; fresh_repo "$R"; echo '* text=auto' > "$R/.gitattributes"
printf '.gitattributes\nregistries.json\n' > "$R/.starter-kit-declined"
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/declined-written.log" 2>&1
[ "$(cat "$R/.gitattributes")" = '* text=auto' ] && [ ! -e "$R/registries.json" ] \
  && [ "$(grep -c 'declined in \.starter-kit-declined' "$WORK/declined-written.log")" -eq 2 ] \
  && ok "a declined .gitattributes gets no block, and a declined registries.json is not written" \
  || bad "the installer wrote a declined file: $(wc -l < "$R/.gitattributes" | tr -d ' ') lines in .gitattributes, registries.json is $([ -e "$R/registries.json" ] && echo there || echo absent)"

echo "=== a check made from the template honours its exception marker ==="
# `grep -q` stops reading at the marker. git, still writing, then ends with an
# error, and under pipefail the check said "no marker" about one time in five.
# The git below pauses after the marker, so the case does not depend on luck.
T="$WORK/from-template"; mkdir -p "$T/src" "$T/bin"; printf 'forbidden\n' > "$T/src/a.txt"
sed -e 's/<forbidden-pattern>/forbidden/' -e 's/<path-scope>/src/' -e 's/<marker>/allowed/g' \
  "$WORK/greenfield/docs/agent-templates/check-convention.sh.template" > "$T/check.sh"
printf '#!/bin/sh\necho "[allowed] for a reason"; sleep 1; echo "an older commit"\n' > "$T/bin/git"; chmod +x "$T/bin/git"
( cd "$T" && PATH="$T/bin:$PATH" bash check.sh > "$WORK/marker.log" 2>&1 ) \
  && ok "with the marker in a commit message the check passes" \
  || bad "the marker is in a commit message, and the check says: $(head -1 "$WORK/marker.log")"
printf '#!/bin/sh\necho "a commit without it"\n' > "$T/bin/git"
! ( cd "$T" && PATH="$T/bin:$PATH" bash check.sh > "$WORK/marker.log" 2>&1 ) && grep -q '^FAIL' "$WORK/marker.log" \
  && ok "control — without the marker it fails" || bad "control: the check passes a violation nobody sanctioned"

echo "=== the weekly feedback digest is installed only when asked for ==="
# A scheduled workflow runs with nobody watching and posts to the issue
# tracker, so it is the adopter's choice, made at install: --with-coach-schedule,
# or yes to the installer's question at a terminal. Run from an agent there is
# no terminal, and it is not installed unless the flag says so.
grep -q 'with-coach-schedule' "$WORK/run1.log" \
  && [ ! -e "$WORK/greenfield/.github/workflows/agent-feedback.yml" ] \
  && ok "without the flag, no digest workflow is installed, and the next steps say how to add one" \
  || bad "the digest workflow was installed unasked, or the next steps never mention --with-coach-schedule"
# It proposes; it never changes the repository. The job's rights say so, and the
# coach's step must not get round them: without `github_token` its action signs
# in as the Claude GitHub App, which can push, and a tool that --allowedTools
# names without a path may be used on every file of the machine.
beyond_issues() { # $1 = a workflow → what in it could do more than read this checkout and write to issues
  grep -oE '(contents|pull-requests|actions|id-token): write' "$1"
  grep -q '^ *github_token: \${{ github\.token }}$' "$1" || echo "no github_token"
  grep -q '^ *--permission-mode dontAsk$' "$1" || echo "no --permission-mode dontAsk"
  grep -- '--allowedTools' "$1" | grep -v '^ *--allowedTools "Edit(/coach-proposals\.md)"$'
}
for tool in claude copilot; do
  R="$WORK/schedule-$tool"; fresh_repo "$R"
  "$BOOTSTRAP" --tool "$tool" --target "$R" --with-coach-schedule > "$WORK/schedule-$tool.log" 2>&1 \
    || bad "$tool: bootstrap --with-coach-schedule exited non-zero"
  W="$R/.github/workflows/agent-feedback.yml"
  if [ -f "$W" ]; then
    ok "$tool: --with-coach-schedule installs .github/workflows/agent-feedback.yml"
    grep -q 'schedule:' "$W" && grep -q 'workflow_dispatch:' "$W" && grep -q 'make -s agent-feedback' "$W" \
      && ok "$tool: it runs on a schedule and by hand, through make agent-feedback" \
      || bad "$tool: the workflow lacks its schedule, its manual trigger or the make target"
    [ -z "$(beyond_issues "$W")" ] \
      && ok "$tool: neither the job nor the coach in it can push or open a pull request — they only comment on an issue" \
      || bad "$tool: the workflow can do more than comment on an issue: $(beyond_issues "$W" | tr '\n' ';')"
    # The workflow skips the coach where its file is not in the repository. Installed
    # alone, the flag promised proposals that no secret could bring.
    if [ "$tool" = claude ]; then
      [ -f "$R/.claude/agents/agent-coach.md" ] && ( cd "$R" && ./scripts/check-graph-links.sh ) >/dev/null 2>&1 \
        && grep -q 'ANTHROPIC_API_KEY repository secret' "$WORK/schedule-$tool.log" \
        && ok "$tool: the coach's file comes with it, and the run names the secret it needs" \
        || bad "$tool: the coach's file is missing or its links do not resolve, or no secret is named"
    else
      [ ! -e "$R/.claude/agents" ] && grep -q 'It posts the digest and nothing else' "$WORK/schedule-$tool.log" \
        && ! grep -q 'repository secret' "$WORK/schedule-$tool.log" \
        && ok "$tool: the run says that this is the digest alone, and asks for no secret" \
        || bad "$tool: the run promises the coach's proposals where there is no coach"
    fi
    ( cd "$R" && ./scripts/check-ci-lint-coverage.sh > "$WORK/schedule-$tool-cov.log" 2>&1 ) \
      && ok "$tool: the CI-coverage gate still passes beside the scheduled workflow" \
      || { bad "$tool: the CI-coverage gate fails with the digest workflow installed:"; tail -3 "$WORK/schedule-$tool-cov.log" | sed 's/^/         /'; }
  else
    bad "$tool: --with-coach-schedule did not install the digest workflow"
  fi
done

W="$WORK/schedule-claude/.github/workflows/agent-feedback.yml"; missed=""
for change in '/github_token:/d' 's/issues: write/contents: write/' 's/--permission-mode dontAsk//' 's/"Edit(.*)"/"Read,Glob,Grep,Write"/'; do
  sed "$change" "$W" > "$WORK/changed.yml"
  { ! cmp -s "$W" "$WORK/changed.yml" && [ -n "$(beyond_issues "$WORK/changed.yml")" ]; } || missed="$missed [$change]"
done
[ -z "$missed" ] && ok "control — the App's token, a right to push, no mode or a tool without a path: each one is noticed" \
  || bad "control: a workflow that can do more passes: $missed"

echo "=== the coach runs on an API key, or else on a Claude subscription (ADR-0026) ==="
# The decision step of the installed workflow, run as the runner would run it
# with each combination of the two secrets. API key first; the subscription
# token only where there is no key; and neither without the coach's file.
W="$WORK/schedule-claude/.github/workflows/agent-feedback.yml"
"$PY" -B - "$W" > "$WORK/coach-step.sh" <<'PY2'
import re, sys
text = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r"- name: Is the coach configured\?\n(?:.*\n)*?\s+run: \|\n((?:(?: {10}.*)?\n)+)", text)
sys.stdout.write("".join(l[10:] if l.strip() else "\n" for l in m.group(1).splitlines(True)) if m else "exit 99\n")
PY2
mkdir -p "$WORK/coach-here/.claude/agents" "$WORK/coach-empty"; : > "$WORK/coach-here/.claude/agents/agent-coach.md"
coach_decision() { # $1 = has api key, $2 = has oauth token, $3 = directory: prints "run=… auth=…"
  : > "$WORK/coach-out"
  ( cd "$3" && HAS_API_KEY="$1" HAS_OAUTH_TOKEN="$2" COACH_AGENT=.claude/agents/agent-coach.md \
      GITHUB_OUTPUT="$WORK/coach-out" bash -e "$WORK/coach-step.sh" > "$WORK/coach-log" 2>&1 )
  printf 'run=%s auth=%s' "$(sed -n 's/^run=//p' "$WORK/coach-out")" "$(sed -n 's/^auth=//p' "$WORK/coach-out")"
}
[ "$(coach_decision true false "$WORK/coach-here")" = "run=true auth=api-key" ] \
  && ok "with an API key the coach runs on it" || bad "API key only: $(coach_decision true false "$WORK/coach-here")"
[ "$(coach_decision false true "$WORK/coach-here")" = "run=true auth=subscription" ] \
  && grep -q 'subscription' "$WORK/coach-log" \
  && ok "with no API key and a subscription token, the coach runs on the subscription, and the log says so" \
  || bad "subscription token only: $(coach_decision false true "$WORK/coach-here") / $(head -1 "$WORK/coach-log")"
[ "$(coach_decision true true "$WORK/coach-here")" = "run=true auth=api-key" ] \
  && ok "control — with both, the API key wins" || bad "both secrets: $(coach_decision true true "$WORK/coach-here")"
[ "$(coach_decision false false "$WORK/coach-here")" = "run=false auth=" ] \
  && grep -q 'CLAUDE_CODE_OAUTH_TOKEN' "$WORK/coach-log" && grep -q 'ANTHROPIC_API_KEY' "$WORK/coach-log" \
  && ok "with neither, the coach is skipped and the log names both secrets" \
  || bad "no secret: $(coach_decision false false "$WORK/coach-here") / $(head -1 "$WORK/coach-log")"
[ "$(coach_decision true true "$WORK/coach-empty")" = "run=false auth=" ] \
  && ok "control — without the coach's file nothing runs, whatever the secrets" \
  || bad "no coach file: $(coach_decision true true "$WORK/coach-empty")"
# The action gets exactly the credential the step chose, and never the other.
grep -q "anthropic_api_key: \${{ steps.coach.outputs.auth == 'api-key' && secrets.ANTHROPIC_API_KEY || '' }}" "$W" \
  && grep -q "claude_code_oauth_token: \${{ steps.coach.outputs.auth == 'subscription' && secrets.CLAUDE_CODE_OAUTH_TOKEN || '' }}" "$W" \
  && ok "the action step passes only the credential the decision chose" \
  || bad "the action step passes a credential the decision did not choose, or none"

echo "=== no skill of the kit pre-approves a whole tool ==="
# On Claude Code `allowed-tools: Bash` is a grant, not a limit: every shell
# command runs without a question for the rest of the turn. The read-only
# audit had it.
whole_tool_grants() { # $@ = files or directories — prints each allowed-tools line that grants Bash, Edit or Write whole
  grep -rnE '^allowed-tools:.*[ ,](Bash|Edit|Write|NotebookEdit)([ ,]|$)' "$@"
}
grants="$(whole_tool_grants "$KIT_DIR/skills" "$KIT_DIR/agents")"
[ -z "$grants" ] && ok "no shipped skill or template lets Bash, Edit or Write run without asking" \
  || { bad "these lines let a whole tool run without asking:"; printf '%s\n' "$grants" | sed "s#$KIT_DIR/#         #"; }
printf -- '---\nallowed-tools: Read, Grep, Bash\n---\n' > "$WORK/grant-whole.md"
printf -- '---\nallowed-tools: Read, Bash(make test)\n---\n' > "$WORK/grant-one.md"
[ -n "$(whole_tool_grants "$WORK/grant-whole.md")" ] && [ -z "$(whole_tool_grants "$WORK/grant-one.md")" ] \
  && ok "control — the check finds a whole Bash and accepts one named command" \
  || bad "control: the check for whole-tool grants does not tell Bash from Bash(make test)"

echo "=== the installer says which kit it is ==="
# The run says which kit it is, and a first install records the same in
# .starter-kit-version (ADR-0024; test-kit-status.sh holds the record).
released="$(sed -n 's/^## \[\([0-9][^]]*\)\].*/\1/p' "$KIT_DIR/../CHANGELOG.md" 2>/dev/null | head -1)"
if [ -n "$released" ]; then
  grep -q "^Kit: last release $released" "$WORK/run1.log" \
    && ok "run from a checkout of the kit, it names the last release ($released)" \
    || bad "the run does not say 'Kit: last release $released'"
else
  echo "  skip — no CHANGELOG.md beside starter-kit/ in this checkout"
fi
grep -q '^Kit: version not recorded' "$WORK/copied-in.log" \
  && ok "run from a bare copy of starter-kit/ inside a project, it says the version is not recorded — and does not report the project's commit as the kit's" \
  || bad "a copied-in starter-kit/ reports: $(grep '^Kit:' "$WORK/copied-in.log")"

echo "=== the setup texts say which commands not to run ==="
# Each of them asks for a command to be run before it is written down. Without
# the exception that asks an agent to try the project's deploy or reset as well.
names_exception() { # $1 = file — it names the kinds not to run, and how to write such a command down
  flat "$1" | grep 'deploys, publishes, deletes data or changes a database.*not run, ask first' >/dev/null
}
for text in "$WORK/run1.log" "$KIT_DIR/SETUP-PROMPT.md" "$KIT_DIR/../INSTALLING.md"; do
  name="$(basename "$text")"; [ "$name" = run1.log ] && name="the installer's next steps"
  [ -f "$text" ] || { echo "  skip — no $name beside starter-kit/ in this checkout"; continue; }
  names_exception "$text" && ok "$name: a deploy, a release or a reset is read and written down, not run" \
    || bad "$name: asks for a command to be run first and names no exception"
done
printf 'Run a command before you write it down. Leave out what does not exist.\n' > "$WORK/no-exception.md"
! names_exception "$WORK/no-exception.md" && ok "control — a text without the exception is found" \
  || bad "control: a text without the exception passes"

echo "=== every tool layout receives the constitution and every shipped rule ==="
# Templates (leading underscore) are not rules; everything else under rules/
# is a shipped rule and must land, whichever tool the repository uses.
expected_rules="$(cd "$KIT_DIR/rules" && ls *.md | grep -v '^_' | sort)"
for tool in claude agents cursor copilot; do
  R="$WORK/$tool"; fresh_repo "$R"
  "$BOOTSTRAP" --tool "$tool" --target "$R" > "$WORK/boot-$tool.out" 2> "$WORK/boot-$tool.err" || bad "$tool: bootstrap exited non-zero"
  # A fresh install skips nothing, and under `set -u` bash 3.2 (macOS) treats
  # the expansion of an EMPTY array as an unbound variable: the installer
  # printed that error twice and still exited 0.
  [ ! -s "$WORK/boot-$tool.err" ] && ok "$tool: a fresh install writes nothing to stderr" \
    || { bad "$tool: a fresh install wrote to stderr:"; head -3 "$WORK/boot-$tool.err" | cut -c1-160 | sed 's/^/         /'; }
  # The README tells a newcomer how much lands in the project.
  said="$(sed -nE 's/^That is about ([0-9]+) files .*/\1/p' "$KIT_DIR/../README.md")"
  n="$(git -C "$R" ls-files --others --exclude-standard | wc -l | tr -d ' ')"
  [ -n "$said" ] && [ "$n" -ge "$((said - 10))" ] && [ "$n" -le "$((said + 10))" ] \
    && ok "$tool: $n files land, and the README says about $said" || bad "$tool: $n files land, and the README says '${said:-no number}'"
  ! grep -q 'adopt --registry' "$WORK/boot-$tool.out" \
    && ok "$tool: a repository that had nothing is not told to adopt what it was just given" \
    || bad "$tool: a fresh install is told to run adopt on the template it just received"
  pointer="$("$PY" -c 'import json,sys; print(json.load(open(sys.argv[1]))["rule_pointer"])' "$R/registries.json")"
  [ -f "$R/$pointer" ] && ok "$tool: gate failures point at a rule file that exists ($pointer)" \
    || bad "$tool: registries.json points gate failures at $pointer, which is not there"
  case "$tool" in
    claude)  c="$R/CLAUDE.md";                        rules_dir="$R/.claude/rules" ;;
    copilot) c="$R/.github/copilot-instructions.md";  rules_dir="$R/docs/agent-rules" ;;
    *)       c="$R/AGENTS.md";                        rules_dir="$R/docs/agent-rules" ;;
  esac
  [ -f "$c" ] && ok "$tool: constitution at ${c#"$R"/}" || bad "$tool: no constitution at ${c#"$R"/}"
  installed="$(cd "$rules_dir" 2>/dev/null && ls *.md | grep -v '^project-annotations\.md$' | sort)"
  [ "$installed" = "$expected_rules" ] \
    && ok "$tool: every shipped rule landed in ${rules_dir#"$R"/}" \
    || bad "$tool: ${rules_dir#"$R"/} holds: $(echo $installed)"
  # The comments rule used to be the one kit file a project had to edit: a
  # table to complete and four pointers to resolve, inside a rule that an
  # upgrade then could not copy and no check read. The project's half is a
  # file of its own now; the rule is the kit's, word for word.
  pa="$rules_dir/project-annotations.md"
  [ -f "$pa" ] && grep -q '^\*\*Related:\*\* RULE:comments-and-annotations' "$pa" \
    && ok "$tool: the project's half of the comments rule is its own file, ${pa#"$R"/}" \
    || bad "$tool: no project-annotations.md beside the rules, or it does not name the rule it completes"
  ! grep -qiE 'fill-in|complete the second table|testing\.md' "$rules_dir/comments-and-annotations.md" \
    && grep -q 'project-annotations\.md' "$rules_dir/comments-and-annotations.md" \
    && ok "$tool: the comments rule asks the project to edit nothing in it, and names the file that holds the project's half" \
    || bad "$tool: the comments rule still has a part to fill in, or names testing.md: $(grep -ciE 'fill-in|complete the second table|testing\.md' "$rules_dir/comments-and-annotations.md") line(s)"
  rule_href="${rules_dir#"$R"/}"
  if [ "$tool" = copilot ]; then rule_href="../$rule_href"; fi
  grep -qF "($rule_href/project-annotations.md)" "$c" && [ -f "$(dirname "$c")/$rule_href/project-annotations.md" ] \
    && ok "$tool: the constitution's rule index links it, at this layout's path" || bad "$tool: the constitution does not link ${rules_dir#"$R"/}/project-annotations.md"
  # Off Claude Code nothing loads a rule file: the agent has to open it.
  sed -n '/^## Detailed Rules/,/^## /p' "$c" | grep 'Open a file before you do the work named beside it' >/dev/null \
    && ok "$tool: the constitution says when to open a rule file" || bad "$tool: nothing in the constitution tells an agent to open a rule file"
  # The documentation rule prescribed docs/adr/ and `--registry adr` whether
  # or not the repository keeps decision records there. A project that
  # records decisions elsewhere had to overrule it in its constitution.
  grep -q 'No `adr` registry' "$rules_dir/documentation.md" \
    && ok "$tool: the documentation rule says when its decision-record format applies, and what holds when it does not" \
    || bad "$tool: the documentation rule prescribes the adr registry unconditionally"
  if [ "$tool" = claude ]; then
    ! grep -q 'docs/agent-rules/' "$c" && ok "$tool: constitution links point at .claude/rules/" || bad "$tool: links retargeted by mistake"
  else
    ! grep -q '\.claude/rules/' "$c" && ok "$tool: constitution links retargeted to docs/agent-rules/" || bad "$tool: constitution still links .claude/rules/"
  fi
  # Four shipped rules keep only their short form always-loaded and point at an
  # on-demand reference for the reasoning, the worked examples and the gotcha
  # write-ups. A pointer to a file that was not installed would send every
  # reader nowhere.
  missing=""
  for ref in $(grep -rhoE 'docs/rule-reference/[a-z-]+\.md' "$rules_dir" | sort -u); do
    [ -f "$R/$ref" ] || missing="$missing $ref"
  done
  [ -n "$(ls "$R/docs/rule-reference" 2>/dev/null)" ] && [ -z "$missing" ] \
    && ok "$tool: every on-demand reference a rule points at is installed" \
    || bad "$tool: a rule points at a reference that is not installed:$missing"
  # Two of the kit's suites test the INSTALLER — this one and the brownfield
  # one. A repository the kit was installed into has no installer, so there
  # they could only print SKIP into every lint run, and four adopting agents
  # stopped to work out what that meant.
  [ ! -e "$R/scripts/tests/test-bootstrap-rerun.sh" ] && [ ! -e "$R/scripts/tests/test-brownfield-adoption.sh" ] \
    && ! grep -q 'test-bootstrap-rerun\|test-brownfield-adoption' "$R/registry.mk" \
    && ok "$tool: the installer's own suites stay in the kit, and lint does not try to run them" \
    || bad "$tool: a suite that can only SKIP outside the kit was installed"
  # A later session never sees the kit. If the templates stay behind in it,
  # the first rule, check script, skill or reviewer that session writes is
  # rebuilt from memory — and each adopting agent dropped a different required
  # part (the litmus test, the incident link, the reviewer's cross-cutting
  # checks). They land where every tool layout can find them, out of the
  # always-loaded rules directory and out of the link gate's way.
  tdir="$R/docs/agent-templates"
  [ -f "$tdir/_rule-template.md" ] && [ -f "$tdir/check-convention.sh.template" ] \
    && [ -f "$tdir/_skill-template.md" ] && [ -f "$tdir/_agent-template.md" ] \
    && ok "$tool: the rule, check-script, skill and reviewer templates are in docs/agent-templates/" \
    || bad "$tool: templates missing from docs/agent-templates/: $(ls "$tdir" 2>/dev/null | tr '\n' ' ')"
  # A rule, skill or reviewer that states only what to do is followed to the
  # letter and misapplied at the first case its examples do not show. Each
  # template asks for the reason, so the artifact copied from it carries one.
  nowhy=""
  for t in _rule-template.md _skill-template.md _agent-template.md; do
    grep -q '^\*\*Why:\*\*' "$tdir/$t" 2>/dev/null || nowhy="$nowhy $t"
  done
  [ -z "$nowhy" ] && ok "$tool: the rule, skill and reviewer templates each ask for the why" \
    || bad "$tool: templates with no **Why:** line:$nowhy"
  if [ "$tool" != claude ]; then
    ! grep -rq '\.claude/rules/' "$tdir" && ok "$tool: the templates point at docs/agent-rules/, where this layout keeps rules" \
      || bad "$tool: a template still points at .claude/rules/"
    # Retargeting belongs to the install. On a re-run the template is the
    # adopter's file, and the installer does not modify a file it skipped.
    printf '\nOurs: see .claude/rules/legacy.md\n' >> "$tdir/_rule-template.md"
    "$BOOTSTRAP" --tool "$tool" --target "$R" >/dev/null 2>&1
    grep -q '\.claude/rules/legacy\.md' "$tdir/_rule-template.md" \
      && ok "$tool: a re-run leaves a template the adopter edited exactly as it is" \
      || bad "$tool: a re-run rewrote a template that already existed"
    grep -v 'legacy\.md' "$tdir/_rule-template.md" > "$WORK/tpl" && cp "$WORK/tpl" "$tdir/_rule-template.md"
  fi
  # Feedback to an agent is written down from the first commit, whatever tool
  # the project uses, so the collector and the list of whose feedback counts
  # land in every layout — and a fresh install's list names nobody, so no
  # one's text is read until the adopter says whose is.
  [ -x "$R/scripts/feedback_tool.py" ] && [ -f "$R/.agent-feedback-authors" ] \
    && ok "$tool: the feedback collector and its authors list are installed" \
    || bad "$tool: scripts/feedback_tool.py or .agent-feedback-authors is missing"
  ( cd "$R" && make -s agent-feedback > "$WORK/feedback-$tool.json" 2> "$WORK/feedback-$tool.err" ) \
    && "$PY" -c 'import json,sys; r=json.load(open(sys.argv[1])); sys.exit(0 if r["authors_listed"] == 0 and r["counts"]["accepted"] == 0 else 1)' "$WORK/feedback-$tool.json" \
    && ok "$tool: 'make agent-feedback' runs on a fresh install and reads nobody's feedback" \
    || { bad "$tool: 'make agent-feedback' failed on a fresh install:"; head -3 "$WORK/feedback-$tool.err" | sed 's/^/         /'; }
  # The list ships naming nobody, so until it is filled in the channel is
  # inert — and nothing used to say so: the next steps have to.
  grep -q '\.agent-feedback-authors names nobody' "$WORK/boot-$tool.out" \
    && ok "$tool: the next steps say the authors list names nobody yet" \
    || bad "$tool: the next steps never mention filling in .agent-feedback-authors"
  # The gates cite the rules they enforce by token, not by path, so the same
  # header has to resolve whether the rules landed in .claude/rules/ or in
  # docs/agent-rules/. A link that only works for one tool is not tool-agnostic.
  if ( cd "$R" && ./scripts/check-graph-links.sh > "$WORK/links-$tool.log" 2>&1 ); then
    ok "$tool: every typed link the kit installs resolves in this layout"
  else
    bad "$tool: an installed typed link does not resolve:"; grep -E '^FAIL' "$WORK/links-$tool.log" | head -5 | sed 's/^/         /'
  fi
  # Resolving is half of it. A rule that no typed link names can be renamed or
  # deleted with the gate green and the hook silent, and three of the five
  # shipped rules were cited only in prose. Asked of each layout, because a
  # citer that is a Claude Code skill is not installed on the other three.
  uncited=""
  for rule in $expected_rules; do
    ( cd "$R" && "$PY" -B scripts/graph_tool.py impact "RULE:${rule%.md}" 2>&1 ) | grep '^Cited by (0)' >/dev/null \
      && uncited="$uncited ${rule%.md}"
  done
  [ -z "$uncited" ] && ok "$tool: every shipped rule is named by a typed link of another installed artifact" \
    || bad "$tool: no typed link names:$uncited"
  # Codex, Cursor and GitHub Copilot read .agents/skills/ themselves, as Claude
  # Code reads .claude/skills/. Only Claude Code got the kit's skills, and the
  # installer told the others that nothing there loads a skill.
  case "$tool" in
    claude) skills_dir=.claude/skills; want_skills="prompt-enhancer registry-conflict-triage registry-entry rule-load-check semver " ;;
    *)      skills_dir=.agents/skills; want_skills="prompt-enhancer registry-conflict-triage registry-entry semver " ;;
  esac
  got_skills="$(for d in "$R/$skills_dir"/*/SKILL.md; do [ -f "$d" ] && basename "$(dirname "$d")"; done | sort | tr '\n' ' ')"
  [ "$got_skills" = "$want_skills" ] \
    && ok "$tool: the day-1 skills are in $skills_dir/, where this tool loads them from" \
    || bad "$tool: $skills_dir/ holds: ${got_skills:-nothing}"
  found="$( cd "$R" && "$PY" -B scripts/graph_tool.py impact SKILL:registry-entry 2>&1 )"
  [[ "$found" == *"$skills_dir/registry-entry/SKILL.md"* ]] \
    && ok "$tool: and the graph tool finds them there" \
    || bad "$tool: 'graph_tool.py impact SKILL:registry-entry' does not find the installed skill"
  # A skill or an agent in the wrong directory loads nowhere, without a message.
  # The rule sends its reader to the templates, so the templates name the place.
  case "$tool" in
    claude)  agent_home='.claude/agents/<agent-name>.md' ;;
    cursor)  agent_home='.cursor/agents/<agent-name>.md' ;;
    copilot) agent_home='.github/agents/<agent-name>.agent.md' ;;
    *)       agent_home='.codex/agents/' ;;
  esac
  grep -qF "$skills_dir/<skill-name>/SKILL.md" "$R/docs/agent-templates/_skill-template.md" \
    && grep -qF "$agent_home" "$R/docs/agent-templates/_agent-template.md" \
    && ok "$tool: the skill template and the agent template name the place this tool loads the result from" \
    || bad "$tool: a template does not name $skills_dir/ or $agent_home"
  if [ "$tool" != claude ]; then
    [ ! -e "$R/.claude" ] && grep -q 'rule-load-check' "$WORK/boot-$tool.out" \
      && ok "$tool: rule-load-check stays out — it is about Claude Code's loading — and the run says so" \
      || bad "$tool: a .claude/ directory was written, or the run does not say why rule-load-check is left out"
    ! grep -q 'nothing loads a skill by itself' "$WORK/boot-$tool.out" \
      && ok "$tool: the run no longer says that nothing on this tool loads a skill" \
      || bad "$tool: the closing message still denies that $tool loads skills"
  fi
  # The constitution template documents 'make test', and an installer run is
  # followed by "run a command before you keep it". The target used to run the
  # kit's own suites and pass, in a project whose own tests failed.
  out="$( cd "$R" && make test 2>&1 )"; rc=$?
  [ "$rc" -ne 0 ] && case "$out" in *"none of this project's own tests ran"*"under 'test:'"*) true ;; *) false ;; esac \
    && ok "$tool: 'make test' fails until it has the project's tests to run, and says where they go" \
    || bad "$tool: 'make test' on a fresh install: exit $rc, and it ran none of the project's tests"
  # The run told Cursor users to move the kit's rules to .cursor/rules/*.mdc.
  # Nothing of the kit looks for its rules there: the next upgrade found none,
  # and a re-run of the installer put a second copy of each beside the moved ones.
  if [ "$tool" = cursor ]; then
    flat "$WORK/boot-$tool.out" | grep 'Leave them there:.*\.cursor/rules/<name>\.mdc' >/dev/null \
      && ok "$tool: the run says to leave the kit's rules in place, and where a rule of your own goes" \
      || bad "$tool: the run does not say to leave the kit's rules where its own tools look for them"
    M="$WORK/moved-rules"; cp -R "$R" "$M"; mkdir -p "$M/.cursor/rules"
    for f in "$M"/docs/agent-rules/*.md; do mv "$f" "$M/.cursor/rules/$(basename "$f" .md).mdc"; done
    if "$KIT_DIR/upgrade-rules.sh" --target "$M" > "$WORK/moved-rules.log" 2>&1; then
      bad "control: upgrade-rules.sh finds the rules in .cursor/rules/, so the note is out of date"
    else
      grep -q 'no rule the kit ships' "$WORK/moved-rules.log" \
        && ok "control — with the kit's rules moved there, upgrade-rules.sh finds none of them" \
        || bad "control: upgrade-rules.sh failed for another reason: $(head -1 "$WORK/moved-rules.log")"
    fi
  fi
  # A file the installer has put in place is at its destination. A header that
  # still says to copy it there is an instruction with nothing left to do —
  # read, in the installed Makefile and workflow, by every later session. The
  # templates in docs/agent-templates/ are the exception: they are for copying.
  stale="$(grep -rl 'Copy to' "$R" --exclude-dir=.git --exclude-dir=agent-templates 2>/dev/null | sed "s|^$R/||" | tr '\n' ' ')"
  [ -z "$stale" ] && ok "$tool: no installed file tells its reader to copy it to where it already is" \
    || bad "$tool: installed and still saying 'Copy to': $stale"
  # An agent runs the commands its constitution names. The template once named a
  # target that no install had.
  targets="$(grep -oE '(^|`)make [a-z][a-z-]*' "$c" | sed 's/.*make //' | sort -u)"; absent=""
  for t in $targets; do ( cd "$R" && make -n "$t" ) >/dev/null 2>&1 || absent="$absent $t"; done
  [ -n "$targets" ] && [ -z "$absent" ] \
    && ok "$tool: every make target the constitution names is there" || bad "$tool: the constitution names make targets an install does not have:$absent"
  # Installed is not onboarded. The link gate above is green on a constitution
  # that still has every template placeholder — which is how one was committed
  # that way. The constitution check is what reads it: every such line, in
  # this layout's paths.
  ( cd "$R" && make constitution > "$WORK/constitution-$tool.log" 2>&1 ); rc=$?
  [ "$rc" -ne 0 ] && ok "$tool: 'make constitution' fails on a constitution nobody has filled in" \
    || bad "$tool: 'make constitution' passed on the untouched template"
  want="$(grep -c '<fill in:' "$KIT_DIR/rules/project-annotations.md.template")"
  got="$(grep -c "^FAIL: ${pa#"$R"/}:[0-9]* — unfilled placeholder '<fill in:" "$WORK/constitution-$tool.log")"
  [ "$want" -gt 0 ] && [ "$got" -eq "$want" ] \
    && ok "$tool: and reports every one of the $want placeholders of the project-annotations.md nobody has filled in" \
    || bad "$tool: 'make constitution' reports $got of the $want placeholders in project-annotations.md"
  unreported=""
  for n in $(awk '/^## Debugging/ {exit} /</ {print NR}' "$c"); do
    grep -q "^FAIL: ${c#"$R"/}:$n — " "$WORK/constitution-$tool.log" || unreported="$unreported $n"
  done
  [ -z "$unreported" ] && ok "$tool: every template line that opens a placeholder is reported by number" \
    || bad "$tool: template placeholder lines the check did not report:$unreported"
  # Six answers were asked for, and four of them the kit already had: the
  # shapes it had just declared, its own gate, and "none".
  asked="$(grep 'project-annotations.md:[0-9]* — unfilled placeholder' "$WORK/constitution-$tool.log" || true)"
  [ "$(printf '%s\n' "$asked" | grep -c .)" -eq 2 ] && [[ "$asked" == *"tracker reference"* ]] \
    && ok "$tool: project-annotations.md asks for two answers, the ones only the project has" \
    || bad "$tool: project-annotations.md asks for $(printf '%s\n' "$asked" | grep -c .) answers"
  shapes="$( cd "$R" && make -s registry-list 2>/dev/null )"
  for reg in $(sed -n 's/.*`make registry-list` prints under `\([a-z-]*\)`.*/\1/p' "$pa"); do
    grep -q "^  $reg\$" <<< "$shapes" && ok "$tool: and 'make registry-list' prints '$reg', where it sends the reader" \
      || bad "$tool: project-annotations.md sends the reader to '$reg', which 'make registry-list' does not print"
  done
  # A link to a file no install has was in every new constitution, twice, and
  # every adopter had to find out that the file was an example and not lost.
  dead="$(grep 'names a file that does not exist' "$WORK/constitution-$tool.log" || true)"
  [ -z "$dead" ] && ok "$tool: every link in the template names a file this install has" \
    || bad "$tool: the template links to files no install has: $(printf '%s' "$dead" | cut -c1-120 | tr '\n' ' ')"
  cp "$c" "$WORK/constitution-$tool.orig"; cp "$pa" "$WORK/annotations-$tool.orig"
  printf '\n[a rule nobody wrote](%s/security.md)\n' "$rule_href" >> "$c"
  ( cd "$R" && make constitution > "$WORK/constitution-$tool-dead.log" 2>&1 )
  grep -qF "link '$rule_href/security.md' names a file that does not exist" "$WORK/constitution-$tool-dead.log" \
    && ok "$tool: control — a link to a rule nobody wrote is reported" \
    || bad "$tool: control: a dead link added to the constitution was not reported"
  # Off Claude Code the constitution is all that is certain to be read, and
  # Codex shows its model a skill's name and path, not its description. So the
  # constitution names the skill, and may only name one the install has.
  case "$tool" in claude) skills=.claude/skills ;; *) skills=.agents/skills ;; esac
  named=""; absent=""
  for s in "$KIT_DIR"/skills/*/; do
    s="$(basename "$s")"
    grep -qF "\`$s\`" "$WORK/constitution-$tool.orig" || continue
    named="$named $s"; [ -f "$R/$skills/$s/SKILL.md" ] || absent="$absent $s"
  done
  case "$named" in *registry-entry*) ok "$tool: the constitution names the skills of its rules:$named" ;;
    *) bad "$tool: the constitution does not name the registry-entry skill (named:$named)" ;; esac
  [ -z "$absent" ] && ok "$tool: and each skill it names is installed in $skills/" \
    || bad "$tool: the constitution names skills this install does not have:$absent"
  slots="$(sed -n 's/^FAIL: .* — unfilled placeholder .<\(.*\)>.$/\1/p' "$WORK/constitution-$tool.log")"
  [[ "$slots" == *"one test"* ]] && grep -q '^## Traps' "$WORK/constitution-$tool.orig" \
    && ok "$tool: it asks for the command that runs one test, and has a place for the project's traps" \
    || bad "$tool: nothing asks for the command that runs one test, or for the project's traps"
  # What filling it in comes to, mechanically: every placeholder line gone.
  # The Debugging section keeps its angle brackets — a command argument in a
  # fence — and must pass.
  awk '/^## Debugging/ {keep=1} keep || !/</' "$WORK/constitution-$tool.orig" > "$c"
  grep -qi '^|.*\(password\|secret\|token\)' "$c" \
    && ok "$tool: with every open line deleted, the row on secrets is still there" \
    || bad "$tool: with every open line deleted, nothing about secrets is left"
  ( cd "$R" && make constitution > "$WORK/constitution-$tool.log" 2>&1 ); rc=$?
  [ "$rc" -ne 0 ] && ! grep -q "^FAIL: ${c#"$R"/}:" "$WORK/constitution-$tool.log" \
    && ok "$tool: with the constitution filled in, what is left to report is project-annotations.md alone" \
    || bad "$tool: a filled-in constitution beside an unfilled project-annotations.md: exit $rc"
  sed -E 's/<fill in: [^>]*>/`#123`/g' "$WORK/annotations-$tool.orig" > "$pa"
  ( cd "$R" && make constitution > "$WORK/constitution-$tool.log" 2>&1 ) \
    && grep -q '<symptom>' "$c" && grep -q '<DECISION-RECORD-ID>' "$pa" \
    && ok "$tool: with both filled in it passes, and the angle brackets that belong there stayed" \
    || { bad "$tool: a filled-in constitution and project-annotations.md still fail:"; grep -E '^FAIL' "$WORK/constitution-$tool.log" | head -3 | sed 's/^/         /'; }
  cp "$WORK/constitution-$tool.orig" "$c"; cp "$WORK/annotations-$tool.orig" "$pa"
done

echo "=== secrets, steps that cannot be undone, text from outside (ADR-0031) ==="
# On Codex, Cursor and Copilot the constitution is all of the kit that is in
# every session, so each row has to be finished and say everything by itself.
whole_row() { # $1 = constitution, $2 = row — it is there, with no placeholder and no pointer to another file
  local row; row="$(grep -F "| **$2** |" "$1")"
  [ -n "$row" ] && ! printf '%s\n' "$row" | grep -qE '<[^>]* [^>]*>|\]\(|see rule file'
}
for tool in claude agents cursor copilot; do
  case "$tool" in
    claude)  c="$WORK/claude/CLAUDE.md" ;;
    copilot) c="$WORK/copilot/.github/copilot-instructions.md" ;;
    *)       c="$WORK/$tool/AGENTS.md" ;;
  esac
  unsaid=""
  for row in "Secrets" "Ask first" "Text from outside"; do whole_row "$c" "$row" || unsaid="$unsaid '$row'"; done
  [ -z "$unsaid" ] && ok "$tool: the constitution has the three safety rows, each complete by itself" \
    || bad "$tool: missing or unfinished in the constitution:$unsaid"
done
printf '| **Secrets** | <what counts as a secret here> — see rule file |\n' > "$WORK/unfinished-row.md"
! whole_row "$WORK/unfinished-row.md" "Secrets" && ok "control — a row that is still a placeholder does not count" \
  || bad "control: an unfinished row passes"

# For a pattern that is a bare file name, Claude Code and .gitignore agree, so
# git can say which paths the list covers. A pattern with a folder in it is read
# differently: try that one with Claude Code itself.
git init -q "$WORK/deny"
denied() { # $1 = settings.json, $2 = path — do its deny rules cover the path?
  "$PY" -c '
import json, sys
for rule in json.load(open(sys.argv[1])).get("permissions", {}).get("deny", []):
    if rule.startswith("Read(") and rule.endswith(")"): print(rule[5:-1])' "$1" > "$WORK/deny/.git/info/exclude"
  git -C "$WORK/deny" check-ignore -q --no-index "$2"
}
S="$WORK/claude/.claude/settings.json"
readable=""; for f in .env .env.local .env.production services/api/.env services/api/.env.staging; do denied "$S" "$f" || readable="$readable $f"; done
[ -z "$readable" ] && ok "claude: settings.json keeps Claude Code from reading .env files, in every folder" \
  || bad "claude: settings.json does not deny reading:$readable"
blocked=""; for f in .env.example .env.sample services/api/.env.template src/env.py; do ! denied "$S" "$f" || blocked="$blocked $f"; done
[ -z "$blocked" ] && ok "control — example files and source files stay readable" || bad "claude: settings.json also denies reading:$blocked"
for tool in agents cursor copilot; do
  flat "$WORK/boot-$tool.out" | grep 'deny rules for .env files in settings.json' >/dev/null \
    && ok "$tool: the run says that the .env rules are Claude Code's" || bad "$tool: the run does not say that the .env rules were left out"
done

# A settings.json that was there is not edited; the run prints what to add.
want="$("$PY" -c 'import json,sys; print(", ".join(json.dumps(r) for r in json.load(open(sys.argv[1])).get("permissions", {}).get("deny", ["none"])))' "$KIT_DIR/settings.json.template")"
X="$WORK/own-settings"; fresh_repo "$X"; mkdir -p "$X/.claude"
printf '{"permissions": {"allow": ["Bash(make test)"]}}\n' > "$X/.claude/settings.json"; before="$(cat "$X/.claude/settings.json")"
"$BOOTSTRAP" --tool claude --target "$X" > "$WORK/own-settings.out" 2>&1
[ "$before" = "$(cat "$X/.claude/settings.json")" ] && grep -qF "$want" "$WORK/own-settings.out" \
  && ok "an existing settings.json is left as it is, and the run prints the template's deny rules to add" \
  || bad "an existing settings.json was edited, or the run does not print the deny rules"
# Two "permissions" keys in one file: the last one counts, and nothing says so.
flat "$WORK/own-settings.out" | grep 'has a "permissions" object already, put the "deny" list into that one' >/dev/null \
  && ok "and says to put them into the permissions object that is there" \
  || bad "pasted as told, the entry becomes a second permissions key, and the allow list or the deny list is lost"
printf '{"permissions": {"deny": ["Read(./.env)"]}}\n' > "$X/.claude/settings.json"
"$BOOTSTRAP" --tool claude --target "$X" > "$WORK/own-deny.out" 2>&1
! grep -q 'Read(!.env' "$WORK/own-deny.out" && ! grep -q 'Read(!.env' "$WORK/boot-claude.out" \
  && ok "control — it says nothing where the project has a rule of its own for .env, nor on a fresh install" \
  || bad "the run prints deny rules that the settings.json already has"

# One 'git add -A' puts such a file into the history, and no gate would say so.
X="$WORK/open-env"; fresh_repo "$X"; mkdir -p "$X/services/api"
echo K=1 > "$X/.env"; echo K=1 > "$X/services/api/.env.local"; echo K= > "$X/.env.example"
"$BOOTSTRAP" --tool agents --target "$X" > "$WORK/open-env.out" 2>&1
grep -qE '^ +\.env$' "$WORK/open-env.out" && grep -qE '^ +services/api/\.env\.local$' "$WORK/open-env.out" \
  && ! grep -qE '^ +\.env\.example$' "$WORK/open-env.out" \
  && ok "a .env that git does not ignore is named, in a subfolder too, and .env.example is not" \
  || bad "the run does not name the .env files that git does not ignore"
# The list of uncommitted files says "commit them first", and stands above that step.
listed="$(sed -n '/not committed/,/^Next steps/p' "$WORK/open-env.out")"
! printf '%s\n' "$listed" | grep -E '\?\? .*\.env$' >/dev/null && [[ "$listed" == *"?? services/"* ]] \
  && [[ "$(printf '%s' "$listed" | tr -s ' \n' '  ')" == *"Leave every .env file out of that commit"*"?? services/"* ]] \
  && ok "and the warning about uncommitted files does not send it into a commit" \
  || bad "the warning about uncommitted files asks for a commit with .env in it: $(printf '%s' "$listed" | tr -s ' \n' '  ' | cut -c1-300)"
# `git add -A` ran before the installer: the file is no longer untracked.
X="$WORK/staged-env"; fresh_repo "$X"; mkdir "$X/cfg"; echo a > "$X/a.txt"; echo K= > "$X/.env.example"
mkdir "$X/café"; echo K= > "$X/café/.env.example"; git -C "$X" add -A  # git puts this name into quotation marks
"$BOOTSTRAP" --tool agents --target "$X" > "$WORK/staged-control.out" 2>&1
X="$WORK/staged-env2"; fresh_repo "$X"; mkdir "$X/cfg"; echo K=1 > "$X/cfg/.env"; git -C "$X" add -A
"$BOOTSTRAP" --tool agents --target "$X" > "$WORK/staged-env.out" 2>&1
flat "$WORK/staged-env.out" | grep 'Leave every \.env file out of that commit.*A cfg/\.env' >/dev/null \
  && ! grep -q 'Leave every' "$WORK/staged-control.out" \
  && ok "also where it is staged already; a staged .env.example is no reason for that sentence" \
  || bad "the warning asks for a commit of a .env that is staged, or warns of a .env.example"
X="$WORK/staged-env3"; fresh_repo "$X"; mkdir "$X/café"; echo K=1 > "$X/café/.env"; git -C "$X" add -A
"$BOOTSTRAP" --tool agents --target "$X" 2>&1 | sed -n 's|^ *\(caf.*/\.env\)$|\1|p' > "$X/.gitignore"; git -C "$X" rm -rq --cached .; git -C "$X" add -A
[ -s "$X/.gitignore" ] && [ -z "$(git -C "$X" ls-files -- '*.env')" ] \
  && ok "and the line for a folder named café, put into .gitignore, keeps the file out" || bad "the line for café/.env ignores nothing: $(cat "$X/.gitignore")"
grep -qE '^ +cfg/\.env$' "$WORK/staged-env.out" && grep -q 'git rm --cached' "$WORK/staged-env.out" \
  && ! grep -q 'git rm --cached' "$WORK/staged-control.out" \
  && ok "and the step for .gitignore names it, with the command that takes it out again" \
  || bad "the step for .gitignore leaves out a .env that is staged"
X="$WORK/unstaged-env"; fresh_repo "$X"; mkdir "$X/cfg"; echo K=1 > "$X/cfg/.env"; git -C "$X" add -A; git -C "$X" commit -qm env
git -C "$X" rm -q --cached cfg/.env; echo .env > "$X/.gitignore"
"$BOOTSTRAP" --tool agents --target "$X" > "$WORK/unstaged-env.out" 2>&1
grep -qE '^ +D  cfg/\.env$' "$WORK/unstaged-env.out" && ! grep -q 'Leave every' "$WORK/unstaged-env.out" \
  && ok "control — a commit that takes a .env out of git is not told to leave it out" \
  || bad "the run speaks against the commit that takes a .env out of git"
X="$WORK/open-env"
printf '.env\n.env.local\n' > "$X/.gitignore"
"$BOOTSTRAP" --tool agents --target "$X" > "$WORK/open-env2.out" 2>&1
! grep -q 'git does not ignore' "$WORK/open-env2.out" && ok "control — once git ignores them, the run says nothing" \
  || bad "the run names .env files that git ignores"

echo "=== every skill the kit ships is one all four tools accept ==="
# The Agent Skills format allows a name 64 characters and a description 1024.
# GitHub Copilot refuses a longer description and loads nothing of the skill:
# workspace-graph's had 1054, so it was missing there with every gate green.
skill_problems() { # $1 = a skill directory: what the format would reject, one per line
  "$PY" -B - "$1" <<'PYEOF'
import os, re, sys
name_wanted = os.path.basename(os.path.normpath(sys.argv[1]))
text = open(os.path.join(sys.argv[1], "SKILL.md"), encoding="utf-8").read()
head = re.match(r"---\n(.*?)\n---\n", text, re.S)
fields, key = {}, None
for line in head.group(1).split("\n") if head else []:
    top = re.match(r"([A-Za-z-]+):\s*(.*)$", line)
    if top:
        key = top.group(1)
        # A folded or literal block keeps one line break at its end.
        fields[key] = ["", "\n"] if top.group(2) in (">", "|") else [top.group(2), ""]
    elif key:
        fields[key][0] = (fields[key][0] + " " + line.strip()).strip()
name, description = ("".join(fields.get(k, [""])) for k in ("name", "description"))
if name != name_wanted:
    print("name is %r, the directory %r" % (name, name_wanted))
if not re.fullmatch(r"[a-z0-9]+(-[a-z0-9]+)*", name) or len(name) > 64:
    print("name %r is not 1-64 lowercase letters, digits and single hyphens" % name)
if not 1 <= len(description) <= 1024:
    print("description has %d characters, not 1-1024" % len(description))
PYEOF
}
for d in "$KIT_DIR"/skills/*/; do
  skill="$(basename "$d")"
  case "$skill" in _*) continue ;; esac
  problems="$(skill_problems "$d")"
  [ -z "$problems" ] && ok "$skill: name and description are within the format's limits" \
    || bad "$skill: $(printf '%s' "$problems" | tr '\n' ';')"
done
mkdir -p "$WORK/long-skill"
printf -- '---\nname: long-skill\ndescription: >\n  %s\n---\n\n# Long\n' "$(printf 'word %.0s' $(seq 1 205))" > "$WORK/long-skill/SKILL.md"
[ -n "$(skill_problems "$WORK/long-skill")" ] \
  && ok "control — a description of 1025 characters is reported" || bad "control: a description over the limit was not reported"

echo "=== load classes: which rules Claude Code loads into every session ==="
# All five rules loaded at every session start — 788 lines, most of them
# about registries, versioning and annotations, in sessions that touched none
# of those. Claude Code loads a rule with a `paths:` header only when a
# matching file is read or edited. The kit's rule files carry no header (they
# are the same text for all four tools); the installer writes it.
frontmatter() { awk 'NR==1 && $0!="---" {exit} NR>1 && $0=="---" {exit} NR>1' "$1"; }
rule_text() { # the file without a leading frontmatter block and the blank line after it
  awk 'NR==1 && $0=="---" {fm=1; next} fm && $0=="---" {fm=0; gap=1; next} fm {next} gap {gap=0; if ($0=="") next} {print}' "$1"
}
scoped() { [ "$(sed -n 1p "$1")" = "---" ] && frontmatter "$1" | grep '^paths:' >/dev/null; }
R="$WORK/claude"; rd="$R/.claude/rules"
scoped "$rd/shared-registries.md" \
  && ok "a fresh install binds the registries rule to paths" || bad "shared-registries.md has no paths: header"
missing=""
for want in 'changelog.d/**' 'CHANGELOG.md' 'docs/DEBUGGING-KNOWLEDGE-BASE.d/**' 'docs/DEBUGGING-KNOWLEDGE-BASE.md' 'docs/adr/**' \
            'registries.json' 'registry.mk' '.gitattributes' '.registry-id-duplicate-allowlist'; do
  frontmatter "$rd/shared-registries.md" | grep -xF "  - \"$want\"" >/dev/null || missing="$missing $want"
done
[ -z "$missing" ] && ok "to every registry registries.json declares, and to the registry layer's own files" \
  || bad "the registries rule's header lacks:$missing"
rule_text "$rd/shared-registries.md" | cmp -s - "$KIT_DIR/rules/shared-registries.md" \
  && ok "under the header the rule is the kit's text, byte for byte" \
  || bad "the text of shared-registries.md differs from the kit's"
unscoped=""
for rule in working-principles documentation comments-and-annotations versioning-and-changelog; do
  scoped "$rd/$rule.md" && unscoped="$unscoped $rule"
done
[ -z "$unscoped" ] \
  && ok "with no --source-paths the other four load into every session: the installer does not guess where the source is" \
  || bad "bound to paths nobody named:$unscoped"
grep -q -- '--source-paths' "$WORK/boot-claude.out" \
  && ok "and the next steps say how to bind the two rules that are about source" \
  || bad "the installer never mentions --source-paths"
( cd "$R" && ./scripts/check-graph-links.sh >/dev/null 2>&1 ) \
  && ok "the link gate reads a rule with a header as it did without" || bad "a paths: header breaks the link gate"
[ -f "$R/.claude/skills/rule-load-check/SKILL.md" ] && grep -qi 'new session' "$R/.claude/skills/rule-load-check/SKILL.md" \
  && ok "the load-class check is installed as a skill, and says it runs in a new session" \
  || bad "no rule-load-check skill, or it does not say that a running session keeps the rules it started with"

R="$WORK/sourced"; fresh_repo "$R"; rd="$R/.claude/rules"
"$BOOTSTRAP" --tool claude --target "$R" --source-paths 'src/**,tools/**' > "$WORK/sourced.log" 2>&1 || bad "bootstrap with --source-paths exited non-zero"
missing=""
for want in 'src/**' 'tools/**' '.github/**' '.claude/hooks/**' 'Makefile' 'registry.mk'; do
  frontmatter "$rd/comments-and-annotations.md" | grep -xF "  - \"$want\"" >/dev/null || missing="$missing comments:$want"
done
for want in 'src/**' 'tools/**' 'changelog.d/**' 'CHANGELOG.md'; do
  frontmatter "$rd/versioning-and-changelog.md" | grep -xF "  - \"$want\"" >/dev/null || missing="$missing versioning:$want"
done
[ -z "$missing" ] && ok "--source-paths binds the comments rule and the versioning rule to those paths and to the kit files each is about" \
  || bad "headers lack:$missing"
out=""
for rule in comments-and-annotations versioning-and-changelog shared-registries; do
  rule_text "$rd/$rule.md" | cmp -s - "$KIT_DIR/rules/$rule.md" || out="$out $rule"
done
[ -z "$out" ] && ok "each is still the kit's text under its header" || bad "text differs from the kit's:$out"
grep -q 'Bound by this run: shared-registries comments-and-annotations versioning-and-changelog\.' "$WORK/sourced.log" \
  && ok "and the run names the rules it bound" \
  || bad "the closing message names as bound: $(grep -o 'Bound by this run:.*' "$WORK/sourced.log" | cut -c1-120)"
always="$(for f in "$rd"/*.md; do scoped "$f" || basename "$f" .md; done | sort | tr '\n' ' ')"
[ "$always" = "documentation project-annotations working-principles " ] \
  && ok "what then loads into every session is the constitution and three files: $always" \
  || bad "always loaded with --source-paths: $always"
# A rule bound to paths arrives after the first matching access. What must
# hold before that is the one line the constitution keeps for it.
norow=""
for f in "$rd"/*.md; do
  scoped "$f" || continue
  awk '/^## Non-Negotiable Rules/ {on=1; next} on && /^## / {exit} on' "$R/CLAUDE.md" | grep "(.claude/rules/$(basename "$f"))" >/dev/null \
    || norow="$norow $(basename "$f" .md)"
done
[ -z "$norow" ] && ok "every rule bound to paths has its one-line form in the constitution's always-loaded table" \
  || bad "bound to paths, and absent from the Non-Negotiable Rules table:$norow"
( cd "$R" && make lint > "$WORK/sourced-lint.log" 2>&1 ) \
  && ok "an install with three rules bound to paths lints green" \
  || { bad "lint fails with path headers:"; grep -E '^FAIL|Error' "$WORK/sourced-lint.log" | head -3 | sed 's/^/         /'; }

R="$WORK/sourced-agents"; fresh_repo "$R"
"$BOOTSTRAP" --tool agents --target "$R" --source-paths 'src/**' > "$WORK/sourced-agents.log" 2>&1; rc=$?
out=""
for f in "$R"/docs/agent-rules/*.md; do [ "$(sed -n 1p "$f")" = "---" ] && out="$out $(basename "$f")"; done
[ "$rc" -eq 0 ] && [ -f "$R/docs/agent-rules/documentation.md" ] && [ -z "$out" ] && grep -q 'source-paths was ignored' "$WORK/sourced-agents.log" \
  && ok "on a tool that reads a rule when the constitution links to it, no header is written, and the installer says the flag does nothing there" \
  || bad "agents: headers written ($out) or the ignored flag not mentioned"
R="$WORK/sourced-bad"; fresh_repo "$R"
"$BOOTSTRAP" --tool claude --target "$R" --source-paths 'src/**,lib/"x"' > "$WORK/sourced-bad.log" 2>&1; rc=$?
[ "$rc" -ne 0 ] && [ -z "$(git -C "$R" status --porcelain)" ] && grep -q 'cannot go into a paths: header' "$WORK/sourced-bad.log" \
  && ok "a pattern that would break the header is refused before anything is written" \
  || bad "a pattern with a quote in it was accepted (exit $rc), or files were written"
R="$WORK/sourced-brownfield"; fresh_repo "$R"; mkdir -p "$R/docs/decisions"
printf '# Use Postgres\n\n## Status\n\nAccepted\n\n## Context\n\nc\n\n## Decision\n\nd\n\n## Consequences\n\ne\n' > "$R/docs/decisions/0001-use-postgres.md"
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/sourced-brownfield.log" 2>&1
frontmatter "$R/.claude/rules/shared-registries.md" | grep -xF '  - "docs/decisions/**"' >/dev/null \
  && ! frontmatter "$R/.claude/rules/shared-registries.md" | grep 'docs/adr' >/dev/null \
  && ok "the header names the registries where this repository keeps them (docs/decisions/), not where a fresh install would" \
  || bad "the registries rule is not bound to docs/decisions/**: $(frontmatter "$R/.claude/rules/shared-registries.md" | grep -c . ) header lines"
# What else must not reach the header, or must not stop a run it has no part in.
for bad_glob in 'src\x/**' $'src/**\nlib/**'; do
  R="$WORK/sourced-bad2"; rm -rf "$R"; fresh_repo "$R"
  "$BOOTSTRAP" --tool claude --target "$R" --source-paths "$bad_glob" > "$WORK/sourced-bad2.log" 2>&1; rc=$?
  [ "$rc" -ne 0 ] && [ -z "$(git -C "$R" status --porcelain)" ] \
    && ok "a glob with a $(printf '%s' "$bad_glob" | tr -d 'a-z/*' | od -c | sed -n '1s/^[0-9]* *//p' | tr -s ' ') in it is refused, with nothing written" \
    || bad "a glob that breaks the header was accepted (exit $rc): $(printf '%q' "$bad_glob")"
done
R="$WORK/sourced-dir"; fresh_repo "$R"; mkdir -p "$R/src"; : > "$R/src/keep"
"$BOOTSTRAP" --tool claude --target "$R" --source-paths 'src' > "$WORK/sourced-dir.log" 2>&1; rc=$?
[ "$rc" -ne 0 ] && grep -q "src/\*\*" "$WORK/sourced-dir.log" \
  && ok "a bare directory name, which matches no file, is refused and the glob that was meant is shown" \
  || bad "--source-paths 'src' was accepted for a directory (exit $rc)"
R="$WORK/sourced-space"; fresh_repo "$R"
"$BOOTSTRAP" --tool claude --target "$R" --source-paths 'src/my dir/**,dir/**' > "$WORK/sourced-space.log" 2>&1
frontmatter "$R/.claude/rules/versioning-and-changelog.md" | grep -xF '  - "src/my dir/**"' >/dev/null \
  && frontmatter "$R/.claude/rules/versioning-and-changelog.md" | grep -xF '  - "dir/**"' >/dev/null \
  && ok "a glob with a space is written whole, and a later glob that is its tail is not taken for a duplicate" \
  || bad "globs with a space: $(frontmatter "$R/.claude/rules/versioning-and-changelog.md" | tr '\n' ' ')"
R="$WORK/sourced-copilot"; fresh_repo "$R"
"$BOOTSTRAP" --tool copilot --target "$R" --source-paths 'src/**/*.{ts,tsx}' > "$WORK/sourced-copilot.log" 2>&1; rc=$?
[ "$rc" -eq 0 ] && grep -q 'source-paths was ignored' "$WORK/sourced-copilot.log" \
  && ok "where the flag does nothing, a glob it would refuse does not stop the install" \
  || bad "copilot with a brace glob in --source-paths: exit $rc"
R="$WORK/sourced-oddjson"; fresh_repo "$R"; printf '[]\n' > "$R/registries.json"
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/sourced-oddjson.log" 2>&1
! grep -q 'Traceback' "$WORK/sourced-oddjson.log" \
  && ok "a registries.json that is not an object does not make the installer print a traceback" \
  || bad "the installer prints a Python traceback for an odd registries.json"
R="$WORK/sourced-bom"; fresh_repo "$R"
printf '\357\273\277{"registries": [{"name": "changelog", "kind": "changelog", "fragments": "news.d", "output": "NEWS.md"}]}\n' > "$R/registries.json"
"$BOOTSTRAP" --tool claude --target "$R" --source-paths 'src/**' > "$WORK/sourced-bom.log" 2>&1
frontmatter "$R/.claude/rules/versioning-and-changelog.md" | grep -xF '  - "news.d/**"' >/dev/null \
  && ok "a registries.json that a Windows editor saved is read: the rule is bound to the changelog it declares" \
  || bad "registries.json with a byte-order mark: $(frontmatter "$R/.claude/rules/versioning-and-changelog.md" | tr '\n' ' ')"
# A re-run cannot bind a rule that is already there — and used to take the
# flag without a word, on the one tool where it means something.
R="$WORK/sourced"
"$BOOTSTRAP" --tool claude --target "$R" --source-paths 'app/**' > "$WORK/sourced-rerun.log" 2>&1
! frontmatter "$R/.claude/rules/versioning-and-changelog.md" | grep 'app/' >/dev/null \
  && grep -q 'source-paths.*comments-and-annotations.*versioning-and-changelog\|not bound.*comments-and-annotations' "$WORK/sourced-rerun.log" \
  && ok "on a re-run --source-paths changes no existing rule, and the installer names the rules it did not bind and why" \
  || bad "a re-run with --source-paths says nothing about the rules it left unbound"
grep -q ':(glob)' "$WORK/claude/.claude/skills/rule-load-check/SKILL.md" \
  && grep -q 'exclude-standard' "$WORK/claude/.claude/skills/rule-load-check/SKILL.md" \
  && ok "the load check finds its test file with the tool's glob meaning, among untracked files too" \
  || bad "the skill lists candidate files with git's default pathspec, or only tracked ones"
# The lookup, run as the skill prints it, on the forms Claude Code documents: a
# name without a slash matches at any depth, a leading slash only at the top.
L="$WORK/lookup"; fresh_repo "$L"; mkdir -p "$L/docs" "$L/packages/a"
touch "$L/docs/x.md" "$L/packages/a/CHANGELOG.md" "$L/top.txt"
lookup="$(awk '/^ *```bash/ {code = 1; text = ""; next} /^ *```/ {if (code && text ~ /:\(glob\)/) {printf "%s", text; exit} code = 0} code {text = text $0 "\n"}' \
  "$WORK/claude/.claude/skills/rule-load-check/SKILL.md")"
found() { ( cd "$L" && bash -c "${lookup//<pattern>/$1}" 2>/dev/null ); }
[ "$(found '*.md')" = docs/x.md ] && [ "$(found 'CHANGELOG.md')" = packages/a/CHANGELOG.md ] && [ "$(found '/*.txt')" = top.txt ] \
  && ok "its lookup finds a file for a name without a slash in a subdirectory, and for a pattern with a leading slash" \
  || bad "the skill's lookup: '*.md' -> '$(found '*.md')', 'CHANGELOG.md' -> '$(found 'CHANGELOG.md')', '/*.txt' -> '$(found '/*.txt')'"
[ "$(found 'docs/*.md')" = docs/x.md ] && [ -z "$(found '/*.md')" ] && [ -z "$(found 'docs/*.txt')" ] \
  && ok "control — it finds a file for docs/*.md, and none where the pattern matches none" \
  || bad "control: 'docs/*.md' -> '$(found 'docs/*.md')', '/*.md' -> '$(found '/*.md')', 'docs/*.txt' -> '$(found 'docs/*.txt')'"

echo "=== the project's linters leave the kit's Python alone ==="
# A project that runs its tools over the whole repository had red CI on the day
# of the install. The tools are not installed here, so this holds the lines they
# read: Ruff and Flake8 the first, isort the second, Black and Ruff's formatter
# the third, mypy and pyright the fourth.
opted_out() { # $1 = a Python file of the kit
  for marker in '# flake8: noqa' '# isort: skip_file' '# fmt: off' '# type: ignore'; do
    head -n 6 "$1" | grep -qxF "$marker" || return 1
  done
}
for tool in claude agents; do
  R="$WORK/python-$tool"; fresh_repo "$R"
  "$BOOTSTRAP" --tool "$tool" --with-meta --target "$R" > "$WORK/python-$tool.log" 2>&1
  seen=0; checked=""
  while IFS= read -r f; do
    seen=$((seen + 1)); opted_out "$f" || checked="$checked ${f#"$R"/}"
  done < <(find "$R" -name '*.py' -not -path '*/.git/*')
  [ "$seen" -ge 7 ] && [ -z "$checked" ] \
    && ok "$tool: all $seen Python files of the kit opt out of the project's tools" \
    || bad "$tool: of $seen Python files, the project's tools read these:$checked"
done
# Two of the hooks most projects take from the pre-commit collection.
R="$WORK/python-claude"; unmarked=""; blanks=""
while IFS= read -r f; do
  [ "$(head -c 2 "$f")" = '#!' ] && [ ! -x "$f" ] && unmarked="$unmarked ${f#"$R"/}"
  grep -qE '[[:blank:]]$' "$f" && blanks="$blanks ${f#"$R"/}"
done < <(find "$R" -type f -not -path '*/.git/*')
[ -z "$unmarked" ] && ok "every installed file with a shebang is executable" || bad "a shebang and no executable bit:$unmarked"
[ -z "$blanks" ] && ok "no installed file has a blank at the end of a line" || bad "blanks at the end of a line:$blanks"
grep -v '^# fmt: off$' "$R/scripts/tests/test_graph_tool.py" > "$WORK/test_formatted.py"
! opted_out "$WORK/test_formatted.py" \
  && ok "control: a file without one of the lines is reported" || bad "the check passes a file that lacks one of the lines"
# pytest has such a line too, and it fails projects that passed: one without a test of its
# own ("no tests ran"), and one that runs pytest --doctest-modules. See ADR-0040.
hidden="$(grep -rl '^__test__' "$R" --include='*.py' | sed "s|^$R/||")"
[ -z "$hidden" ] && ok "and the kit's own tests are not hidden from pytest" || bad "hidden from pytest: $(echo $hidden)"

echo "=== the kit's own tools leave no bytecode behind in the repository ==="
# The installer does not edit the project's .gitignore, so a __pycache__ the tools create shows
# up as untracked files and rides into the next `git add -A`. A machine with
# PYTHONDONTWRITEBYTECODE set hides this, so it is unset here on purpose.
R="$WORK/claude"
unit="$(grep -m1 'unittest discover' "$R/registry.mk" | sed 's/^[[:space:]]*//')"
( cd "$R" && env -u PYTHONDONTWRITEBYTECODE make graph-links registry-ids >/dev/null 2>&1
  env -u PYTHONDONTWRITEBYTECODE sh -c "$unit" > "$WORK/unit.log" 2>&1
  env -u PYTHONDONTWRITEBYTECODE "$PY" scripts/graph_tool.py impact RULE:documentation >/dev/null 2>&1 )
left="$(find "$R" -name '__pycache__' -o -name '*.pyc' | grep -v '/.git/' | wc -l | tr -d ' ')"
[ "$left" -eq 0 ] && ok "the gates, the unit tests and a direct query leave no __pycache__ in the repository" \
  || bad "the kit's tools left $left bytecode path(s) in the repository"

# A green run must read as green. The unit tests exercise the gates' failure
# paths, and those used to print their FAIL lines straight into `make lint` —
# dozens of them on a passing run, which an agent scanning the output for
# "FAIL" reads as a broken build.
grep -q '^Ran [0-9]* tests' "$WORK/unit.log" && ! grep -q '^FAIL' "$WORK/unit.log" \
  && ok "a passing unit-test run prints no FAIL line" \
  || bad "a passing unit-test run prints $(grep -c '^FAIL' "$WORK/unit.log") FAIL line(s)"

# `make graph-impact` with the variable forgotten used to hand the tool no
# argument, and the reader an argparse usage line that never mentions NODE.
out="$( cd "$R" && make graph-impact 2>&1 )"; rc=$?
case "$out" in
  *"NODE=RULE:"*) [ "$rc" -ne 0 ] && ok "'make graph-impact' without NODE says how to name one, and fails" \
                    || bad "'make graph-impact' without NODE exits 0" ;;
  *) bad "'make graph-impact' without NODE does not say to pass NODE=<KIND:name>" ;;
esac
# Capture before matching: under `pipefail`, `grep -q` leaving at its first
# hit kills `make` with SIGPIPE while it is still writing, and the pipeline
# then reports a command that answered correctly as one that failed. GNU Make
# 4 on Linux writes enough after the first line for that to happen every time.
out="$( cd "$R" && make graph-impact NODE=RULE:documentation 2>&1 )"
case "$out" in
  *"RULE:documentation — "*) ok "and with NODE it answers" ;;
  *) bad "'make graph-impact NODE=RULE:documentation' does not answer" ;;
esac

echo "=== the checkout of a second Claude Code session stays out of a commit ==="
# `claude --worktree <name>` makes a git worktree under .claude/worktrees/ of
# the project. Not ignored there, `git add -A` in the main checkout commits it
# as a repository inside the project, which nobody else can check out.
staged_beside_a_worktree() { # $1 = repository → what `git add -A` stages there
  git -C "$1" add -A >/dev/null 2>&1; git -C "$1" commit -q -m "install the kit" >/dev/null 2>&1
  git -C "$1" worktree add -q -b second "$1/.claude/worktrees/second" >/dev/null 2>&1 || echo "no worktree was made"
  git -C "$1" add -A >/dev/null 2>&1; git -C "$1" diff --cached --raw
}
R="$WORK/second-session"; fresh_repo "$R"
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/second.log" 2>&1 < /dev/null
echo '{}' > "$R/.claude/settings.local.json"; staged="$(staged_beside_a_worktree "$R")"
[ -z "$staged" ] && [ -z "$(git -C "$R" status --porcelain)" ] && ! git -C "$R" ls-files | grep -q 'settings.local.json' \
  && ok "after an install, 'git add -A' takes neither the worktree nor one person's settings, and the status is clean" \
  || bad "'git add -A' beside a second session's worktree staged: ${staged:-$(git -C "$R" status --porcelain | tr '\n' ' ')}"
R="$WORK/second-session-open"; fresh_repo "$R"
"$BOOTSTRAP" --tool claude --target "$R" >/dev/null 2>&1 < /dev/null; rm -f "$R/.claude/.gitignore"
staged="$(staged_beside_a_worktree "$R")"
[[ "$staged" == *" 160000 "*".claude/worktrees/second"* ]] \
  && ok "control — without .claude/.gitignore it is staged as an embedded repository" \
  || bad "control: the worktree was not staged, so this section cannot fail: '$staged'"
# One of the project's own is kept, and the line it lacks is said until it is there.
R="$WORK/second-session-own"; fresh_repo "$R"; mkdir -p "$R/.claude"; echo '/cache/' > "$R/.claude/.gitignore"
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/second-own.log" 2>&1 < /dev/null
[ "$(cat "$R/.claude/.gitignore")" = /cache/ ] && grep -q '^ *\/worktrees\/$' "$WORK/second-own.log" \
  && ok "a .claude/.gitignore of the project's own is left as it was, and the run prints the line it lacks" \
  || bad "a .claude/.gitignore of the project's own was changed, or the run does not print the line"
echo '.claude/worktrees/' > "$R/.gitignore"
"$BOOTSTRAP" --target "$R" > "$WORK/second-own.log" 2>&1 < /dev/null
! grep -q '^ *\/worktrees\/$' "$WORK/second-own.log" && ! grep -q '^ *\/worktrees\/$' "$WORK/second.log" \
  && ok "control — it says nothing once git ignores the place, by whichever file" \
  || bad "the run asks for a line that is not needed"

echo "=== a machine where Python is not called python3 ==="
# What Windows looks like from Git Bash: python3 is on PATH and is not Python
# (a Store alias), and the interpreter answers to `python`. Nothing the kit
# runs may reach for python3 by name: not the installer, not a make target,
# not a gate, not a test. One that does fails here.
REAL_PY="$("$KIT_DIR/scripts/python.sh" -c 'import sys; print(sys.executable)' 2>/dev/null)"
SHADOW="$WORK/not-python3"; mkdir -p "$SHADOW"
printf '#!/bin/sh\necho "python3-is-not-python: $*" >> "%s/reached.log"\nexit 49\n' "$WORK" > "$SHADOW/python3"
printf '#!/bin/sh\nexec "%s" "$@"\n' "$REAL_PY" > "$SHADOW/python"; chmod +x "$SHADOW/python3" "$SHADOW/python"
R="$WORK/other name"; fresh_repo "$R"
if ( unset PYTHON; PATH="$SHADOW:$PATH" "$BOOTSTRAP" --tool claude --target "$R" > "$WORK/other-install.log" 2>&1 ) && [ -f "$R/registries.json" ]; then
  ok "the installer runs, and writes registries.json, where Python is called python"
else
  bad "the installer failed where python3 is not Python:"; tail -4 "$WORK/other-install.log" | sed 's/^/         /'
fi
[ -x "$R/scripts/python.sh" ] && ok "scripts/python.sh is installed, executable" || bad "scripts/python.sh was not installed"
if ( cd "$R" && unset PYTHON && PATH="$SHADOW:$PATH" make lint > "$WORK/other-lint.log" 2>&1 ); then
  ok "'make lint' passes there — every gate of a fresh install"
else
  bad "'make lint' fails where python3 is not Python:"; grep -E "FAIL|Error|not found" "$WORK/other-lint.log" | head -6 | sed 's/^/         /'
fi
# The kit's own suites test tools that change only with an upgrade. In every
# lint they took 18 of 19 seconds, and most of what an agent reads each time.
! grep -q ' passed, 0 failed ===' "$WORK/other-lint.log" && [ "$(wc -l < "$WORK/other-lint.log")" -lt 40 ] \
  && ok "and what it prints is the project's own gates, not the kit's test suites" \
  || bad "a fresh 'make lint' prints $(wc -l < "$WORK/other-lint.log" | tr -d ' ') lines, the kit's own test suites among them"
( cd "$R" && unset PYTHON && PATH="$SHADOW:$PATH" make registry-test > "$WORK/other-suites.log" 2>&1 ) && grep -q ' passed, 0 failed ===' "$WORK/other-suites.log" \
  && ok "'make registry-test' runs those suites, and they pass there" \
  || { bad "'make registry-test' fails where python3 is not Python:"; grep -E "FAIL|Error|not found" "$WORK/other-suites.log" | head -4 | sed 's/^/         /'; }
# Green, and not silent: this lint is what CI runs, and it ran none of the
# project's own tests. The last line is the one a reader sees.
case "$(tail -n 1 "$WORK/other-lint.log")" in
  "NOTE: none of this project's own tests ran."*) ok "and its last line says that none of the project's own tests ran" ;;
  *) bad "a fresh 'make lint' ends without saying that none of the project's own tests ran: $(tail -n 1 "$WORK/other-lint.log")" ;;
esac
# Filled in, both targets are the project's tests: green with them, red with
# them. -o leaves out the kit's own suites, which the run above has covered.
"$PY" - "$R/Makefile" <<'EOF'
import re, sys
path = sys.argv[1]
text = open(path, encoding="utf-8").read()
filled = re.sub(r"(?m)^test:.*\n(\t.*\n)*", "test:\n\tsh ./own-tests.sh\n", text)
open(path, "w", encoding="utf-8").write(filled)
EOF
cp "$R/Makefile" "$WORK/filled.mk"
printf 'exit 0\n' > "$R/own-tests.sh"
( cd "$R" && make test && make lint ) > "$WORK/own.log" 2>&1 && ! grep -q "none of this project" "$WORK/own.log" \
  && ok "with the project's command under 'test:', 'make test' and 'make lint' pass and the note is gone" \
  || { bad "a filled-in 'test:' does not pass:"; tail -n 3 "$WORK/own.log" | sed 's/^/         /'; }
printf 'exit 1\n' > "$R/own-tests.sh"
( cd "$R" && make test ) >/dev/null 2>&1; rc_test=$?; ( cd "$R" && make lint ) >/dev/null 2>&1; rc_lint=$?
[ "$rc_test" -ne 0 ] && [ "$rc_lint" -ne 0 ] \
  && ok "control: a failing test of the project fails both" \
  || bad "a failing test of the project passed 'make test' ($rc_test) or 'make lint' ($rc_lint)"
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/filled-rerun.log" 2>&1
cmp -s "$R/Makefile" "$WORK/filled.mk" && ok "and a second run of the installer leaves that Makefile as it is" \
  || bad "a second run of the installer changed the filled-in Makefile"
# The probe asks python3 one question (-c, a version check) and moves on. Any
# other call is something that named the interpreter itself.
named="$(grep -v 'sys.version_info' "$WORK/reached.log" 2>/dev/null | wc -l | tr -d ' ')"
[ "$named" -eq 0 ] && ok "and nothing in the kit called python3 by name" \
  || { bad "$named call(s) named python3 directly:"; grep -v 'sys.version_info' "$WORK/reached.log" | cut -c1-150 | sort | uniq -c | head -6 | sed 's/^/         /'; }

echo "=== which tool: named, detected, or asked for — never picked ==="
# A repository can carry the files of more than one agent tool. The installer
# used to take the first it looked for — Claude Code ahead of Cursor ahead of
# AGENTS.md — and install that layout without a word, where the guide says it
# asks. Now: --tool wins; one detected tool is used; more than one is a
# question, and where nobody can answer it the run ends before it writes.
tree() { ( cd "$1" && find . -path ./.git -prune -o -print | sort ); }
R="$WORK/several"; fresh_repo "$R"; mkdir -p "$R/.claude" "$R/.cursor"; echo "# ours" > "$R/AGENTS.md"
before="$(tree "$R")"
"$BOOTSTRAP" --target "$R" > "$WORK/several.log" 2>&1 < /dev/null; rc=$?
[ "$rc" -ne 0 ] && ok "several tools detected, no --tool, nobody to ask: the installer fails" \
  || bad "several tools detected and the installer picked one (exit 0): $(head -1 "$WORK/several.log")"
[ "$(tree "$R")" = "$before" ] && ok "and it has written nothing" \
  || bad "an ambiguous run changed the repository: $(tree "$R" | wc -l | tr -d ' ') paths, was $(echo "$before" | wc -l | tr -d ' ')"
grep -q -- '--tool' "$WORK/several.log" && grep -q 'claude' "$WORK/several.log" && grep -q 'cursor' "$WORK/several.log" \
  && ok "and it names the tools it found and the option that settles it" \
  || bad "the refusal does not name the detected tools and --tool"
! grep -q 'agents' "$WORK/several.log" \
  && ok "AGENTS.md beside .cursor/ is Cursor's own constitution, not a third tool" \
  || bad "AGENTS.md was counted as a separate tool beside Cursor"
# The AGENTS.md here is a workspace of the adopter's, so a first install needs
# --alongside-existing too (the stop has its own cases further down).
"$BOOTSTRAP" --tool cursor --alongside-existing --target "$R" > "$WORK/several-told.log" 2>&1 < /dev/null; rc=$?
[ "$rc" -eq 0 ] && [ -f "$R/docs/agent-rules/documentation.md" ] && [ ! -e "$R/CLAUDE.md" ] && [ ! -e "$R/.claude/rules" ] \
  && ok "control: the same repository with --tool cursor installs that layout and no other" \
  || bad "--tool did not settle an ambiguous repository (exit $rc)"
[ "$(cat "$R/AGENTS.md")" = "# ours" ] && ok "and the constitution that was there is still the adopter's" \
  || bad "the installer changed an AGENTS.md that already existed"

for case in "claude:CLAUDE.md:CLAUDE.md" "claude:.claude/:CLAUDE.md" "cursor:.cursor/:AGENTS.md" "cursor:.cursorrules:AGENTS.md" \
            "copilot:.github/copilot-instructions.md:.github/copilot-instructions.md" "agents:AGENTS.md:AGENTS.md"; do
  tool="${case%%:*}"; marker="${case#*:}"; marker="${marker%%:*}"; constitution="${case##*:}"
  R="$WORK/one-$tool-$(echo "$marker" | tr -c 'A-Za-z0-9\n' '_')"; fresh_repo "$R"
  case "$marker" in */) mkdir -p "$R/$marker" ;; *) mkdir -p "$(dirname "$R/$marker")"; echo "# ours" > "$R/$marker" ;; esac
  # Detection is under test; a marker file is also a workspace, approved here.
  "$BOOTSTRAP" --alongside-existing --target "$R" > "$WORK/one.log" 2>&1 < /dev/null; rc=$?
  [ "$rc" -eq 0 ] && grep -q "^Detected agentic tool: $tool\$" "$WORK/one.log" && [ -f "$R/$constitution" ] \
    && ok "one tool detected ($marker): $tool is used without asking" \
    || bad "a single $marker did not install for $tool (exit $rc): $(head -1 "$WORK/one.log")"
done
# A re-run with no --tool is the first step of an upgrade. An install for
# Cursor has no .cursor/ of its own, so its files say "agents": the re-run
# takes the tool from the record the first install wrote. Without the record
# there is nothing but the files.
R="$WORK/recorded-cursor"; fresh_repo "$R"
"$BOOTSTRAP" --tool cursor --target "$R" >/dev/null 2>&1 < /dev/null
"$BOOTSTRAP" --target "$R" > "$WORK/recorded.log" 2>&1 < /dev/null; rc=$?
[ "$rc" -eq 0 ] && grep -q '=== bootstrap: cursor ' "$WORK/recorded.log" && grep -q '.starter-kit-version: cursor$' "$WORK/recorded.log" \
  && ok "a re-run on a Cursor install is one for Cursor, and says where it read that" \
  || bad "a re-run on a Cursor install ran for: $(sed -n 's/^=== bootstrap: \([a-z]*\).*/\1/p' "$WORK/recorded.log") (exit $rc)"
printf 'version: 5.0.0\ntool: windsurf\n' > "$R/.starter-kit-version"
"$BOOTSTRAP" --target "$R" > "$WORK/recorded.log" 2>&1 < /dev/null; rc=$?
[ "$rc" -eq 0 ] && grep -q '^Detected agentic tool: agents$' "$WORK/recorded.log" \
  && ok "control — a record that names no tool of the kit is passed over, and the files decide" \
  || bad "control: a record with an unknown tool was not passed over (exit $rc): $(sed -n '1p' "$WORK/recorded.log")"
# .cursor/ beside an AGENTS.md is one tool, not two, in a repository with no record.
R="$WORK/one-cursor-_cursor_"; rm -f "$R/.starter-kit-version"
"$BOOTSTRAP" --target "$R" > "$WORK/one.log" 2>&1 < /dev/null; rc=$?
[ "$rc" -eq 0 ] && grep -q '^Detected agentic tool: cursor$' "$WORK/one.log" \
  && ok "with no record, .cursor/ beside AGENTS.md is detected as Cursor alone" || bad "a re-run on an unrecorded Cursor install was ambiguous (exit $rc)"

R="$WORK/claude-and-agents"; fresh_repo "$R"; echo "@AGENTS.md" > "$R/CLAUDE.md"; echo "# ours" > "$R/AGENTS.md"
before="$(tree "$R")"
"$BOOTSTRAP" --target "$R" > "$WORK/two.log" 2>&1 < /dev/null; rc=$?
[ "$rc" -ne 0 ] && [ "$(tree "$R")" = "$before" ] \
  && ok "CLAUDE.md beside AGENTS.md is two tools: the installer fails and writes nothing" \
  || bad "CLAUDE.md beside AGENTS.md was settled silently (exit $rc)"

R="$WORK/no-tool"; fresh_repo "$R"; before="$(tree "$R")"
"$BOOTSTRAP" --target "$R" > "$WORK/no-tool.log" 2>&1 < /dev/null; rc=$?
[ "$rc" -ne 0 ] && [ "$(tree "$R")" = "$before" ] \
  && ok "no tool detected, no --tool, nobody to ask: the installer fails and writes nothing" \
  || bad "a repository with no agent tool was installed into without a tool being named (exit $rc)"
# Someone who uses Codex does not know the kit calls it "agents". The refusals
# say what each name stands for, and none joins the names with "|": pasted,
# that installed for the first one into whatever directory the shell stood in.
"$BOOTSTRAP" --target "$R" --tool codex > "$WORK/unknown-tool.log" 2>&1 < /dev/null; rc=$?
[ "$rc" -ne 0 ] && [ "$(tree "$R")" = "$before" ] \
  && grep -q '^ *agents .*Codex' "$WORK/unknown-tool.log" && grep -q '^ *agents .*Codex' "$WORK/no-tool.log" \
  && ok "with no tool, or one it does not know, the refusal says which name is Codex's" \
  || bad "the refusals do not say that agents is the name for Codex (exit $rc)"
! grep -hE -- '--tool [a-z]+\|' "$WORK/no-tool.log" "$WORK/several.log" "$WORK/two.log" \
  && ok "and no refusal prints a command that a shell reads as a pipe" \
  || bad "a refusal prints a command with | between the tool names"

# With a terminal there is someone to ask. A pseudo-terminal stands in for
# one; where the platform has none (Windows) the case is skipped, and says so.
R="$WORK/asked"; fresh_repo "$R"; mkdir -p "$R/.claude" "$R/.cursor"
"$PY" -B - "$BOOTSTRAP" "$R" cursor,y,n > "$WORK/asked.log" 2>&1 <<'PTY'
import os, sys
try:
    import pty
except ImportError:
    print("NO-PTY"); sys.exit(0)
# One answer per question, in the order asked. A question with no answer left
# gets an empty line — the default — so a new question can never hang the run.
bootstrap, target, answers = sys.argv[1], sys.argv[2], sys.argv[3].split(",")
pid, fd = pty.fork()
if pid == 0:
    os.execv(bootstrap, [bootstrap, "--target", target])
seen, asked = b"", 0
while True:
    try:
        chunk = os.read(fd, 4096)
    except OSError:
        break
    if not chunk:
        break
    seen += chunk
    while seen.count(b"]: ") > asked:
        os.write(fd, (answers[asked] if asked < len(answers) else "").encode() + b"\n")
        asked += 1
status = os.waitpid(pid, 0)[1]
sys.stdout.write(seen.decode("utf-8", "replace"))
print("\nASKED=%s EXIT=%s" % (asked, os.WEXITSTATUS(status) if os.WIFEXITED(status) else "signal"))
PTY
if grep -q 'NO-PTY' "$WORK/asked.log"; then
  echo "  skip — no pseudo-terminal on this platform: the interactive question is not exercised here"
else
  grep -q 'ASKED=3 EXIT=0' "$WORK/asked.log" && [ -f "$R/AGENTS.md" ] && [ ! -e "$R/CLAUDE.md" ] \
    && ok "at a terminal, several detected tools are a question, and the answer is the layout installed" \
    || { bad "at a terminal the installer did not ask, or did not install what was answered:"; tail -3 "$WORK/asked.log" | cut -c1-160 | sed 's/^/         /'; }
  # The weekly digest is the second question on a first install at a terminal.
  grep -q 'weekly agent-feedback digest' "$WORK/asked.log" && [ -f "$R/.github/workflows/agent-feedback.yml" ] \
    && ok "at a terminal, the weekly digest is asked about, and a yes installs it" \
    || bad "at a terminal the digest question was not asked, or a yes did not install the workflow"
  # The check for a newer kit is the third, and a no leaves it out.
  grep -q 'weekly check for a newer kit' "$WORK/asked.log" && [ ! -e "$R/.github/workflows/kit-upgrade-notice.yml" ] \
    && ok "at a terminal, the upgrade notice is asked about, and a no leaves it out" \
    || bad "at a terminal the upgrade-notice question was not asked, or a no installed the workflow"
fi

echo "=== the Level-4 artifacts' links resolve once installed ==="
R="$WORK/meta"; fresh_repo "$R"
"$BOOTSTRAP" --tool claude --with-meta --target "$R" >/dev/null 2>&1 || bad "bootstrap --with-meta exited non-zero"
if ( cd "$R" && ./scripts/check-graph-links.sh > "$WORK/links-meta.log" 2>&1 ); then
  ok "agent-coach, the audit skill and command, and the workspace-graph skill cite only what was installed"
else
  bad "a Level-4 artifact cites something that was not installed:"; grep -E '^FAIL' "$WORK/links-meta.log" | head -5 | sed 's/^/         /'
fi
handoffs="$( cd "$R" && "$PY" scripts/graph_tool.py impact HUMAN 2>/dev/null | head -1 )"
case "$handoffs" in
  *"(0)"*|"") bad "the installed meta loop declares no human approval gate" ;;
  *) ok "the installed meta loop declares its human approval gates as hand-offs" ;;
esac

echo "=== what is installed cites nothing that stays in the kit ==="
# The guide and the kit's decision records are not installed: "(guide § 3.8)" or
# "(ADR-0012)" sends the reader to a file their repository does not have.
cites_kit() { grep -rnE --exclude-dir=.git --exclude-dir=tests 'guide §|AGENTIC-ENGINEERING-GUIDE|ADR-00(0[3-9]|[1-9][0-9])' "$@"; }
out="$(cites_kit "$R" | sed "s|^$R/||" | cut -c1-140 | head -5)"
[ -z "$out" ] && ok "no installed file names the guide or one of the kit's decision records" \
  || bad "installed files name what is not installed:"$'\n'"$out"
printf '# nobody here reviewed it (ADR-0012).\n' > "$WORK/cites.txt"
cites_kit "$WORK/cites.txt" >/dev/null && ok "control — such a line is found" || bad "control: the search finds nothing at all"

echo "=== the workspace changelog is one file per run ==="
# It was one file, "newest first": every setup pass, audit and coach cycle
# inserted at the same line, which is the shape the shared-registries rule
# exists to remove. Three pull requests of one setup day had to go into it.
wc="$R/.claude/workspace-changelog"
[ -f "$wc/README.md" ] && [ ! -e "$R/.claude/WORKSPACE_CHANGELOG.md" ] \
  && ok "--with-meta installs the workspace changelog as a directory with its format, not as a single file" \
  || bad "--with-meta still installs .claude/WORKSPACE_CHANGELOG.md, or no .claude/workspace-changelog/README.md"
out=""
for f in .claude/skills/ai-engineering-workspace-audit/SKILL.md .claude/agents/agent-coach.md; do
  grep -q 'workspace-changelog/' "$R/$f" || out="$out $f"
done
[ -z "$out" ] && ! grep -q 'Append to' "$R/.claude/skills/ai-engineering-workspace-audit/SKILL.md" \
  && ! grep -rq 'WORKSPACE_CHANGELOG.md. (create it if missing)' "$R/.claude" \
  && ok "the audit skill and the agent-coach write their record into that directory, and neither still says to append to the single file" \
  || bad "still pointing at the single file, or still saying 'Append to':$out"
# On Claude Code a skill is called as /<name> itself. Where a command file has
# the same name the skill runs, so the file is one nobody reads.
[ -z "$(find "$R/.claude/commands" -type f 2>/dev/null)" ] && [ ! -e "$R/docs/agent-templates/_command-template.md" ] \
  && [ -f "$R/.claude/skills/ai-engineering-workspace-audit/SKILL.md" ] \
  && ok "no command file is installed beside the skill that answers to its name, and no template for one" \
  || bad "the installer still writes a command file or its template: $(cd "$R" && ls .claude/commands docs/agent-templates 2>/dev/null | tr '\n' ' ')"
# Claude Code gives no subagent AskUserQuestion, whatever its tools line says.
# A coach told to use it has no way to ask, and still holds Edit.
coach="$R/.claude/agents/agent-coach.md"
! grep -q 'AskUserQuestion' "$coach" && flat "$coach" | grep 'end your run with the proposals' >/dev/null \
  && ok "the agent-coach does not count on a question tool a subagent cannot have; it ends its run with the proposals" \
  || bad "the agent-coach relies on AskUserQuestion, or does not say what it does instead"
grep -q 'you do not change files' "$R/docs/agent-templates/_agent-template.md" \
  && ok "the reviewer template tells the reviewer not to change files, which its Bash could" \
  || bad "the reviewer template lists Bash and does not say that a reviewer changes no files"
git -C "$R" add -A >/dev/null; git -C "$R" commit -q -m "bootstrap with meta" 2>/dev/null
entry() { printf '# 2026-11-21 — %s\n\n## Headline result\n\n%s\n\n## Changes applied\n\n## Deliberately NOT changed (with reasons)\n\n## Follow-ups\n' "$1" "$2"; }
for b in audit coach; do
  git -C "$R" checkout -q -b "wc-$b" main
  entry "$b" "what the $b run did" > "$wc/2026-11-21-$b.md"
  git -C "$R" add -A >/dev/null; git -C "$R" commit -q -m "record the $b run"
done
git -C "$R" checkout -q main
git -C "$R" merge -q --no-edit wc-audit >/dev/null 2>&1 && git -C "$R" merge -q --no-edit wc-coach >/dev/null 2>&1 \
  && [ -f "$wc/2026-11-21-audit.md" ] && [ -f "$wc/2026-11-21-coach.md" ] \
  && ok "two branches that each record a run merge with no conflict, and both entries are there" \
  || { bad "two branches that each added a file to the directory did not merge, or the directory is not there"; git -C "$R" merge --abort 2>/dev/null; }
# One run is often several pull requests — the day that prompted this had
# three. If each edits the run's file they meet on the same lines again, so
# each adds a file of its own, and the installed README has to say that.
readme_text="$(tr '\n' ' ' < "$wc/README.md" 2>/dev/null | tr -s ' ')"
case "$readme_text" in
  *"adds a file of its own"*) ok "the directory's README tells a later pull request of the same run to add a file of its own" ;;
  *) bad "the README lets a second pull request of one run edit the first one's file" ;;
esac
case "$readme_text" in
  *"edits that run's file"*) bad "the README still says a later pull request edits the run's file" ;;
  *) ok "and nowhere to edit a file another open pull request may be editing" ;;
esac
for b in pr2 pr3; do
  git -C "$R" checkout -q -b "wc-same-$b" main
  printf '\n- a follow-up from %s\n' "$b" >> "$wc/2026-11-21-audit.md"
  git -C "$R" add -A >/dev/null; git -C "$R" commit -q -m "amend the audit entry from $b"
done
git -C "$R" checkout -q main; git -C "$R" merge -q --no-edit wc-same-pr2 >/dev/null 2>&1
git -C "$R" merge -q --no-edit wc-same-pr3 >/dev/null 2>&1; rc=$?
[ "$rc" -ne 0 ] && ok "control — two pull requests of one run that edit the same entry do conflict, which is why they do not" \
  || bad "control: two edits of one entry merged cleanly"
git -C "$R" merge --abort 2>/dev/null
# Control: the shape it replaces, on the same two branches.
C="$WORK/meta-control"; fresh_repo "$C"
printf '# AI Workspace Changelog\n\nOne entry per run, newest first.\n\n## 2026-11-01 — setup\n\nThe first entry.\n' > "$C/WORKSPACE_CHANGELOG.md"
git -C "$C" add -A >/dev/null; git -C "$C" commit -q -m "one file"
for b in audit coach; do
  git -C "$C" checkout -q -b "wc-$b" main
  awk -v b="$b" '/^## / && !done {print "## 2026-11-21 — " b "\n\nwhat the " b " run did\n"; done=1} {print}' "$C/WORKSPACE_CHANGELOG.md" > "$C/x" && mv "$C/x" "$C/WORKSPACE_CHANGELOG.md"
  git -C "$C" add -A >/dev/null; git -C "$C" commit -q -m "record the $b run"
done
git -C "$C" checkout -q main; git -C "$C" merge -q --no-edit wc-audit >/dev/null 2>&1
git -C "$C" merge -q --no-edit wc-coach >/dev/null 2>&1; rc=$?
[ "$rc" -ne 0 ] && ok "control — the single newest-first file conflicts on the same two branches" \
  || bad "control: two entries prepended to one file merged cleanly, so the case above proves nothing"
git -C "$C" merge --abort 2>/dev/null
# An install that has the single file keeps it: the installer never overwrites,
# and the history in it is the adopter's.
E="$WORK/meta-existing"; fresh_repo "$E"
"$BOOTSTRAP" --tool claude --target "$E" >/dev/null 2>&1
printf '# AI Workspace Changelog\n\n## 2026-10-01 — full audit\n\nKept.\n' > "$E/.claude/WORKSPACE_CHANGELOG.md"
git -C "$E" add -A >/dev/null; git -C "$E" commit -q -m "an older install with the single file" 2>/dev/null
"$BOOTSTRAP" --tool claude --with-meta --target "$E" >/dev/null 2>&1
git -C "$E" diff --quiet -- .claude/WORKSPACE_CHANGELOG.md && [ -f "$E/.claude/workspace-changelog/README.md" ] \
  && grep -q 'WORKSPACE_CHANGELOG.md' "$E/.claude/workspace-changelog/README.md" \
  && ok "an install with the single file keeps it untouched, gets the directory, and the directory's README says what the old file is now" \
  || bad "adding the meta layer to an install with WORKSPACE_CHANGELOG.md changed it, or left no directory"
A="$WORK/meta-agents"; fresh_repo "$A"
"$BOOTSTRAP" --tool agents --with-meta --target "$A" > "$WORK/meta-agents.log" 2>&1
[ -f "$A/docs/workspace-changelog/README.md" ] && [ ! -e "$A/docs/WORKSPACE_CHANGELOG.md" ] \
  && ok "on a tool without .claude/ the directory is docs/workspace-changelog/" \
  || bad "agents --with-meta: no docs/workspace-changelog/README.md, or the single file was installed"
[ -f "$A/.agents/skills/ai-engineering-workspace-audit/SKILL.md" ] && [ -f "$A/.agents/skills/workspace-graph/SKILL.md" ] \
  && ( cd "$A" && ./scripts/check-graph-links.sh >/dev/null 2>&1 ) \
  && ok "the audit skill and the workspace-graph skill are in .agents/skills/ there, and their links resolve" \
  || bad "agents --with-meta: a Level-4 skill is missing from .agents/skills/, or cites something not installed"
# The audit starts from an inventory. It listed Claude Code's directories only,
# and took its mode from a placeholder that no other tool fills in: there the
# text said "unrecognized, run quick" to someone who had asked for the full one.
audit="$A/.agents/skills/ai-engineering-workspace-audit/SKILL.md"; unnamed=""
for place in AGENTS.md .github/copilot-instructions.md docs/agent-rules/ .cursor/rules/ .github/instructions/ \
             .codex/agents/ .cursor/agents/ .github/agents/ .codex/hooks.json .cursor/hooks.json .github/hooks/ \
             .grok/rules/ .grok/skills/ .grok/agents/ .grok/hooks/; do
  grep -qF "\`$place\`" "$audit" || unnamed="$unnamed $place"
done
[ -z "$unnamed" ] && ok "the audit's inventory names the places of all four tools" \
  || bad "the audit's inventory does not name:$unnamed"
! grep -qF '$ARGUMENTS' "$audit" \
  && ok "and its mode is what the user named, not a placeholder that only one tool fills in" \
  || bad "the audit skill takes its mode from \$ARGUMENTS, which stays as it is on this tool"
[ ! -e "$A/.claude" ] && grep -q 'agent-coach' "$WORK/meta-agents.log" \
  && ok "the agent-coach stays out, and the run says so" \
  || bad "agents --with-meta wrote .claude/, or does not say that the agent-coach was left out"

echo "=== where an agent puts the kit: never inside the target ==="
# An agent handed only the kit's URL clones it where it stands — in the
# project. Everything then installs and lints green, and `git add -A` commits
# the clone as an embedded repository that no other clone can check out.
nested_kit() { # $1 = dir to make into a copy of the kit's repository
  mkdir -p "$1"; cp -R "$KIT_DIR" "$1/starter-kit"
  echo "# guide" > "$1/AGENTIC-ENGINEERING-GUIDE.md"
}
N="$WORK/nested-clone"; fresh_repo "$N"; nested_kit "$N/agentic-engineering-starter-kit"
git -C "$N/agentic-engineering-starter-kit" init -q -b main
out="$("$N/agentic-engineering-starter-kit/starter-kit/bootstrap.sh" --tool claude --with-meta --target "$N" </dev/null 2>&1)"; rc=$?
left="$(git -C "$N" status --short | grep -v '^?? agentic-engineering-starter-kit/$')"
[ "$rc" -ne 0 ] && [ -z "$left" ] \
  && ok "a clone of the kit inside the target is refused, and nothing is written" \
  || bad "nested clone: exit $rc, wrote: $(echo "$left" | tr '\n' ' ')"
[[ "$out" == *"outside"* ]] && [[ "$out" == *"mktemp -d"* ]] && [[ "$out" == *"--target $N --tool claude --with-meta"* ]] \
  && ok "and the refusal says how to clone it outside the project, with every option of this run" \
  || bad "the nested-clone refusal does not say where to clone instead: $(printf '%s' "$out" | head -3 | tr '\n' ' ')"
N="$WORK/nested-copy"; fresh_repo "$N"; nested_kit "$N/vendor/kit"
"$N/vendor/kit/starter-kit/bootstrap.sh" --tool claude --target "$N" </dev/null >/dev/null 2>&1; rc=$?
[ "$rc" -ne 0 ] && [ ! -e "$N/CLAUDE.md" ] \
  && ok "so is a copy of the kit's repository without .git" \
  || bad "a copy of the kit's repository inside the target was installed from (exit $rc)"
N="$WORK/starter-kit-copy"; fresh_repo "$N"; cp -R "$KIT_DIR" "$N/starter-kit"
( cd "$N" && ./starter-kit/bootstrap.sh --tool claude </dev/null >/dev/null 2>&1 ); rc=$?
[ "$rc" -eq 0 ] && [ -f "$N/CLAUDE.md" ] \
  && ok "control — a copy of starter-kit/ at the target's root still installs, as the README documents" \
  || bad "control: the documented starter-kit/ copy no longer installs (exit $rc)"

echo "=== a file that cannot be written ends the run ==="
# The installer went on after a failed copy, listed the file as installed and
# ended with exit status 0. An agent reads that as a complete install.
X="$WORK/clash"; fresh_repo "$X"; echo "not a directory" > "$X/scripts"; echo "* text=auto" > "$X/.gitattributes"
out="$("$BOOTSTRAP" --tool claude --target "$X" </dev/null 2>&1)"; rc=$?
[ "$rc" -ne 0 ] && [[ "$out" == *"could not write scripts/registry_tool.py"* ]] && [[ "$out" != *"+ scripts/"* ]] \
  && ok "where scripts is a file, the run fails, names what it could not write and lists nothing of scripts/ as installed" \
  || bad "a failed copy ended with exit $rc and $(printf '%s\n' "$out" | grep -c '^  + scripts/') files of scripts/ listed as installed"
# What the message says to do has to work. A second run beside the files of
# the first would be stopped by them: it takes them for the project's own.
created() { printf '%s\n' "$1" | sed -n '/^This run had created:/,/^Remove the cause/s/^    \([^ ]*\).*/\1/p'; }
( cd "$X" && rm -f scripts && created "$out" | while IFS= read -r f; do rm -rf "./$f"; done )
"$BOOTSTRAP" --tool claude --target "$X" > "$WORK/clash-again.log" 2>&1 </dev/null; rc=$?
[ "$rc" -eq 0 ] && [ -f "$X/scripts/registry_tool.py" ] && [ -f "$X/.starter-kit-version" ] && grep -q '^\* text=auto' "$X/.gitattributes" \
  && ok "and once the cause and the files it lists are gone, the same command installs everything" \
  || bad "after following the message the install still fails (exit $rc): $(sed -n '1,2p' "$WORK/clash-again.log" | tr '\n' ' ')"
# A disk that fills up in the middle of a file. Kept, the half would be "yours"
# to the next run and stay half. This cp writes ten bytes of it, then fails.
X="$WORK/half"; fresh_repo "$X"; echo "* text=auto" > "$X/.gitattributes"; mkdir -p "$WORK/half-bin"
{ echo '#!/bin/sh'
  echo 'case "$2" in */check-kb-shape.sh) head -c 10 "$1" > "$2"; echo "cp: no space left on device" >&2; exit 1 ;; esac'
  echo "exec '$(command -v cp)' \"\$@\""; } > "$WORK/half-bin/cp"; chmod +x "$WORK/half-bin/cp"
out="$(PATH="$WORK/half-bin:$PATH" "$BOOTSTRAP" --tool claude --target "$X" </dev/null 2>&1)"; rc=$?
[ "$rc" -ne 0 ] && [[ "$out" == *"could not write scripts/check-kb-shape.sh"* ]] && [ ! -e "$X/scripts/check-kb-shape.sh" ] \
  && ok "a file that was written halfway does not stay" || bad "half a file was left behind, or the run did not fail (exit $rc)"
grep -q '^# >>> starter-kit registries' "$X/.gitattributes" && [ -n "$(created "$out")" ] && [[ "$(created "$out")" != *gitattributes* ]] \
  && ok "and the files it says to remove leave out the project's own .gitattributes, to which a block was added" \
  || bad "the message asks to remove a file of the project's own"
# The skills are copied as folders. The files that the message names go, the folders stay,
# and a second run took such a folder for a skill of the project's own.
X="$WORK/half-skill"; fresh_repo "$X"; mkdir -p "$WORK/skill-bin"
sed 's#\*/check-kb-shape\.sh#*/semver/references/spec.md#' "$WORK/half-bin/cp" > "$WORK/skill-bin/cp"; chmod +x "$WORK/skill-bin/cp"
out="$(PATH="$WORK/skill-bin:$PATH" "$BOOTSTRAP" --tool claude --target "$X" </dev/null 2>&1)"; rc=$?
( cd "$X" && created "$out" | while IFS= read -r f; do rm -f "./$f"; done )
[ "$rc" -ne 0 ] && [[ "$out" == *"could not write .claude/skills/semver/references/spec.md"* ]] && [ -d "$X/.claude/skills/semver" ] \
  || bad "the case below proves nothing: the copy of the skill did not break off (exit $rc)"
"$BOOTSTRAP" --tool claude --target "$X" > "$WORK/half-skill.log" 2>&1 </dev/null; rc=$?
[ "$rc" -eq 0 ] && [ -z "$(diff -r "$KIT_DIR/skills/semver" "$X/.claude/skills/semver" 2>&1 | grep -v __pycache__)" ] \
  && ok "a skill whose copy broke off is installed whole by the next run" \
  || bad "after a copy that broke off the skill stays as it is (exit $rc): $(find "$X/.claude/skills/semver" -type f | wc -l | tr -d ' ') files"
X="$WORK/own-semver"; fresh_repo "$X"; mkdir -p "$X/.claude/skills/semver"; echo ours > "$X/.claude/skills/semver/notes.md"
"$BOOTSTRAP" --tool claude --alongside-existing --target "$X" > "$WORK/own-semver.log" 2>&1 </dev/null; rc=$?
[ "$rc" -eq 0 ] && [ "$(ls "$X/.claude/skills/semver")" = notes.md ] \
  && ok "control: a skill folder with a file of the project's own in it is left alone" || bad "the kit wrote into a skill folder of the project's own"
# The same for that block. The file is the project's own, so it stays; a second run
# took the half for the whole and said nothing.
X="$WORK/half-block"; fresh_repo "$X"; echo "* text=auto" > "$X/.gitattributes"; mkdir -p "$WORK/half-grep"
{ echo '#!/bin/sh'
  echo 'case "$*" in *gitattributes.template*) echo "grep: write error: No space left on device" >&2; exit 2 ;; esac'
  echo "exec '$(command -v grep)' \"\$@\""; } > "$WORK/half-grep/grep"; chmod +x "$WORK/half-grep/grep"
out="$(PATH="$WORK/half-grep:$PATH" "$BOOTSTRAP" --tool claude --target "$X" </dev/null 2>&1)"; rc=$?
[ "$rc" -ne 0 ] && [[ "$out" == *"could not write .gitattributes"*"may stand at the end of .gitattributes"* ]] \
  && grep -q '^\* text=auto' "$X/.gitattributes" \
  && ok "a block that could not be added whole ends the run, which says to take the half out again" \
  || bad "a block added halfway: exit $rc, .gitattributes has $(wc -l < "$X/.gitattributes" 2>/dev/null | tr -d ' ') lines: $(printf '%s\n' "$out" | grep -m1 gitattributes)"
X="$WORK/no-init"; fresh_repo "$X"; mkdir "$X/scripts"; echo 'raise SystemExit("no such command")' > "$X/scripts/registry_tool.py"
out="$("$BOOTSTRAP" --tool claude --alongside-existing --target "$X" </dev/null 2>&1)"; rc=$?
[ "$rc" -ne 0 ] && [[ "$out" == *"could not write registries.json"* ]] \
  && ok "and so does a registries.json that the tool did not write" \
  || bad "registries.json was not written, and the run ended with exit $rc"
X="$WORK/dangling-link"; fresh_repo "$X"
if ln -s nowhere.mk "$X/Makefile" 2>/dev/null && [ -L "$X/Makefile" ]; then
  out="$("$BOOTSTRAP" --tool claude --target "$X" </dev/null 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && [[ "$out" == *"= Makefile (already exists"* ]] && [ ! -e "$X/nowhere.mk" ] \
    && ok "a link whose target is missing is kept and reported as already there, and nothing is written through it" \
    || bad "a Makefile that links to a missing file: exit $rc, $(printf '%s\n' "$out" | grep -m1 ' Makefile')"
else
  echo "  skip — symbolic links unavailable"
fi

# Three files are written and not copied. Through such a link they landed outside
# the project, and a read-only .gitattributes ended the run halfway.
X="$WORK/dangling-written"; fresh_repo "$X"
if ln -s ../outside-registries.json "$X/registries.json" 2>/dev/null && [ -L "$X/registries.json" ]; then
  ln -s ../outside-version "$X/.starter-kit-version"
  out="$("$BOOTSTRAP" --tool claude --target "$X" </dev/null 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && [ ! -e "$WORK/outside-registries.json" ] && [ ! -e "$WORK/outside-version" ] \
    && [[ "$out" == *"= registries.json (already exists"* ]] && [[ "$out" == *"= .starter-kit-version (already exists"* ]] \
    && ok "the same for registries.json and .starter-kit-version, which are written and not copied" \
    || bad "registries.json or .starter-kit-version was written through a link, out of the project (exit $rc)"
  rm -f "$WORK/outside-registries.json" "$WORK/outside-version"
fi
X="$WORK/read-only-attributes"; fresh_repo "$X"; echo '* text=auto' > "$X/.gitattributes"; chmod 444 "$X/.gitattributes"
if [ -w "$X/.gitattributes" ]; then
  echo "  skip — this user may write to a read-only file"
else
  out="$("$BOOTSTRAP" --tool claude --target "$X" </dev/null 2>&1)"; rc=$?
  [ "$rc" -ne 0 ] && [[ "$out" == *".gitattributes"*"Nothing was written"* ]] && [ "$(git -C "$X" ls-files -o | wc -l | tr -d ' ')" -eq 1 ] \
    && ok "a .gitattributes that cannot be written stops the run before the first file" \
    || bad "a read-only .gitattributes: exit $rc, and $(git -C "$X" ls-files -o | wc -l | tr -d ' ') files are there"
fi

echo "=== a target with an agent workspace of its own: stop, then harmonize ==="
# Run by an agent from a one-line prompt, the installer was the first thing to
# touch such a repository: it kept the files and went on, the constitution was
# not installed, and on the tools whose rules are reached through the
# constitution's links nothing linked them.
for case in "claude CLAUDE.md" "agents AGENTS.md" "copilot .github/copilot-instructions.md" \
            "claude .claude/skills/deploy/SKILL.md" "agents .cursor/rules/style.mdc" \
            "agents .agents/skills/deploy/SKILL.md" \
            "claude .claude/CLAUDE.md" "claude .claude/AGENTS.md" "agents AGENTS.override.md" "copilot GEMINI.md" \
            "cursor .cursor/skills/deploy/SKILL.md" "cursor .cursor/agents/reviewer.md" "cursor .cursor/commands/deploy.md" \
            "copilot .github/skills/deploy/SKILL.md" "copilot .github/agents/reviewer.agent.md" "copilot .github/prompts/deploy.prompt.md" \
            "agents .codex/skills/deploy/SKILL.md" "agents .codex/agents/reviewer.toml" \
            "cursor .grok/rules/style.md" "cursor .grok/skills/deploy/SKILL.md" "cursor .grok/agents/reviewer.md" \
            "claude .claude/rules/team.md" "claude .claude/skills/linked-skill"; do
  tool="${case%% *}"; file="${case#* }"
  X="$WORK/existing-$(echo "$file" | tr '/.' '__')"; fresh_repo "$X"
  mkdir -p "$X/$(dirname "$file")"
  case "$file" in
    .claude/rules/team.md)
      echo "# Team rule" > "$X/team-rule.md"
      ln -s ../../team-rule.md "$X/$file" || { echo "  skip — symbolic links unavailable"; continue; } ;;
    .claude/skills/linked-skill)
      mkdir "$X/team-skill"; echo "# Skill" > "$X/team-skill/SKILL.md"
      ln -s ../../team-skill "$X/$file" || { echo "  skip — symbolic links unavailable"; continue; } ;;
    *) echo "# ours" > "$X/$file" ;;
  esac
  git -C "$X" add -A >/dev/null; git -C "$X" commit -q -m ours
  out="$("$BOOTSTRAP" --tool "$tool" --target "$X" </dev/null 2>&1)"; rc=$?
  [ "$rc" -ne 0 ] && [ -z "$(git -C "$X" status --short)" ] \
    && ok "$file already there ($tool): the first install stops and writes nothing" \
    || bad "$file already there ($tool): exit $rc, tree: $(git -C "$X" status --short | head -3 | tr '\n' ' ')"
  [[ "$out" == *"$file"* ]] && [[ "$out" == *"Harmonize track"* ]] && [[ "$out" == *"--alongside-existing"* ]] \
    || bad "the stop for $file does not name the file, the Harmonize track and --alongside-existing"
done
X="$WORK/existing-settings-only"; fresh_repo "$X"; mkdir -p "$X/.claude"; echo '{}' > "$X/.claude/settings.json"
"$BOOTSTRAP" --target "$X" </dev/null >/dev/null 2>&1; rc=$?
[ "$rc" -eq 0 ] && [ -f "$X/CLAUDE.md" ] \
  && ok "control — .claude/settings.json alone is not a workspace: it installs" \
  || bad "control: a target with only .claude/settings.json was stopped (exit $rc)"
# Settings, hooks and one person's own file are no workspace of the project's.
X="$WORK/existing-no-instructions"; fresh_repo "$X"; mkdir -p "$X/.codex" "$X/.cursor" "$X/.github/hooks"
echo '[features]' > "$X/.codex/config.toml"; echo '{}' > "$X/.codex/hooks.json"; echo '{}' > "$X/.cursor/mcp.json"
echo '{}' > "$X/.cursor/hooks.json"; echo '{}' > "$X/.github/hooks/lint.json"; echo '{}' > "$X/.mcp.json"
mkdir -p "$X/.grok/hooks"; echo '[ui]' > "$X/.grok/config.toml"; echo '{}' > "$X/.grok/hooks/lint.json"
echo '# only me' > "$X/CLAUDE.local.md"
"$BOOTSTRAP" --tool agents --target "$X" </dev/null >/dev/null 2>&1; rc=$?
[ "$rc" -eq 0 ] && [ -f "$X/AGENTS.md" ] \
  && ok "control — the other tools' settings and hooks, and a CLAUDE.local.md, do not stop it either" \
  || bad "control: a target with settings and hooks but no instructions was stopped (exit $rc)"
# Claude Code reads .claude/CLAUDE.md as well as CLAUDE.md, and both where both
# exist. Installed beside the first, the kit's template was a second constitution.
X="$WORK/existing-dot-claude"; fresh_repo "$X"; mkdir -p "$X/.claude"
printf '# Ours\n\n[rules](rules/documentation.md)\n' > "$X/.claude/CLAUDE.md"
out="$("$BOOTSTRAP" --tool claude --alongside-existing --target "$X" </dev/null 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && [ ! -e "$X/CLAUDE.md" ] && [[ "$out" == *"= .claude/CLAUDE.md (already exists"* ]] \
  && ok "with --alongside-existing, a constitution in .claude/ stays the only one" \
  || bad "a project with .claude/CLAUDE.md was given a second constitution (exit $rc)"
sed 's/<fill in[^>]*>/none/g' "$X/.claude/rules/project-annotations.md" > "$X/filled" && mv "$X/filled" "$X/.claude/rules/project-annotations.md"
out="$( cd "$X" && ./scripts/check-constitution.sh 2>&1 )"; rc=$?
[ "$rc" -eq 0 ] && [[ "$out" == *".claude/CLAUDE.md"* ]] \
  && ok "and 'make constitution' reads it there" || bad "check-constitution does not read .claude/CLAUDE.md (exit $rc): $(printf '%s' "$out" | sed -n '1p')"
X="$WORK/existing-alongside"; fresh_repo "$X"; echo "# ours" > "$X/AGENTS.md"
out="$("$BOOTSTRAP" --tool agents --alongside-existing --target "$X" </dev/null 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && [ "$(cat "$X/AGENTS.md")" = "# ours" ] && [ -f "$X/docs/agent-rules/working-principles.md" ] \
  && ok "with --alongside-existing it installs beside the workspace and leaves AGENTS.md as it was" \
  || bad "--alongside-existing: exit $rc, or AGENTS.md changed, or no rules installed"
[[ "$out" == *"links none of"* ]] \
  && ok "and says that AGENTS.md links none of the rules it installed" \
  || bad "--alongside-existing on agents does not say the rules are unlinked"
( cd "$X" && ./scripts/check-constitution.sh >/dev/null 2>&1 ); rc=$?
[ "$rc" -ne 0 ] && ok "and 'make constitution' fails until AGENTS.md links them" \
  || bad "check-constitution passes on an AGENTS.md that links none of the installed rules"
X="$WORK/existing-rerun"; fresh_repo "$X"
"$BOOTSTRAP" --tool agents --target "$X" </dev/null >/dev/null 2>&1
"$BOOTSTRAP" --tool agents --target "$X" </dev/null >/dev/null 2>&1; rc=$?
[ "$rc" -eq 0 ] && ok "control — a re-run on the kit's own install is not stopped by the constitution it wrote" \
  || bad "control: a re-run on a kit install was stopped (exit $rc)"

echo "=== an AGENTS.md of the project's own, installed beside for Claude Code ==="
# Claude Code reads AGENTS.md by itself only while there is no CLAUDE.md. The
# install added a CLAUDE.md, so the project's own instructions stopped
# reaching the tool they were installed for, and every check stayed green.
X="$WORK/existing-agents-md"; fresh_repo "$X"; mkdir -p "$X/web"
printf '# ours\n' > "$X/AGENTS.md"; printf '# web\n' > "$X/web/AGENTS.md"
git -C "$X" add -A >/dev/null; git -C "$X" commit -q -m ours
out="$("$BOOTSTRAP" --tool claude --target "$X" </dev/null 2>&1)"; rc=$?
[ "$rc" -ne 0 ] && [[ "$out" == *"a new one would be installed"* ]] && [[ "$out" == *"'@AGENTS.md'"* ]] \
  && ok "the stop says that a new CLAUDE.md would come, and that it would bring AGENTS.md in" \
  || bad "the stop beside an AGENTS.md (claude, exit $rc) says: $(printf '%s\n' "$out" | sed -n '3,8p' | tr '\n' ' ')"
out="$("$BOOTSTRAP" --tool agents --target "$X" </dev/null 2>&1)"; rc=$?
[ "$rc" -ne 0 ] && [[ "$out" == *"stays out where you have one"* ]] && [[ "$out" != *"@AGENTS.md"* ]] \
  && ok "control — for a tool that reads AGENTS.md itself, the stop speaks of no import" \
  || bad "control: the stop for agents (exit $rc) says: $(printf '%s\n' "$out" | sed -n '3,8p' | tr '\n' ' ')"
out="$("$BOOTSTRAP" --tool claude --alongside-existing --target "$X" </dev/null 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && [ "$(grep -cx '@AGENTS.md' "$X/CLAUDE.md")" -eq 1 ] && [ "$(cat "$X/AGENTS.md")" = "# ours" ] \
  && ok "installed beside it, the new CLAUDE.md imports AGENTS.md, and AGENTS.md is as it was" \
  || bad "claude beside AGENTS.md: exit $rc, $(grep -cx '@AGENTS.md' "$X/CLAUDE.md") import line(s) in CLAUDE.md"
[[ "$out" == *"last line is '@AGENTS.md'"* ]] && [[ "$out" == *"web/AGENTS.md"* ]] \
  && ok "and the run says so, and names the AGENTS.md of a subdirectory that needs the same" \
  || bad "the run does not mention the import, or web/AGENTS.md"
git -C "$X" add -A >/dev/null; git -C "$X" commit -q -m kit
out="$("$BOOTSTRAP" --tool claude --target "$X" </dev/null 2>&1)"
[ -z "$(git -C "$X" status --short)" ] && [[ "$out" != *"web/AGENTS.md"* ]] \
  && ok "a second run changes nothing and repeats none of it: one import line, not two" \
  || bad "a second run changed: $(git -C "$X" status --short | tr '\n' ' '), or named web/AGENTS.md again"
X="$WORK/nested-agents-md-only"; fresh_repo "$X"; mkdir -p "$X/api"; printf '# api\n' > "$X/api/AGENTS.md"
git -C "$X" add -A >/dev/null; git -C "$X" commit -q -m ours
out="$("$BOOTSTRAP" --tool claude --target "$X" </dev/null 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && [[ "$out" == *"      api/AGENTS.md"* ]] && ! grep -q '^@AGENTS' "$X/CLAUDE.md" \
  && ok "with AGENTS.md files in subdirectories only, the run names them and imports nothing at the root" \
  || bad "nested AGENTS.md only: exit $rc, or api/AGENTS.md is not named, or CLAUDE.md imports a file that is not there"
! grep -q '^@AGENTS' "$WORK/claude/CLAUDE.md" && ! grep -q '@AGENTS.md' "$WORK/boot-claude.out" \
  && ok "control — with no AGENTS.md anywhere, nothing is imported and nothing is said" \
  || bad "control: a fresh claude install imports or mentions an AGENTS.md it does not have"

echo "=== a constitution and a changelog of the project's own: what they still say ==="
# Kept as they are, they can say the opposite of what was installed: 'add a
# line to CHANGELOG.md' sends a session into a file that is generated now.
X="$WORK/existing-contradiction"; fresh_repo "$X"; mkdir -p "$X/src"
printf '# Ours\n\n- Update CHANGELOG.md under Unreleased.\n' > "$X/CLAUDE.md"
printf '# Changelog\n\n## [Unreleased]\n\n### Added\n\n- One.\n' > "$X/CHANGELOG.md"
git -C "$X" add -A >/dev/null; git -C "$X" commit -q -m ours
"$BOOTSTRAP" --tool claude --alongside-existing --source-paths 'src/**' --target "$X" </dev/null > "$WORK/kept.log" 2>&1
said="$(awk '/^     - CLAUDE\.md was already here/ {on=1; print; next} on && /^     - |^  [0-9]/ {exit} on' "$WORK/kept.log")"
[[ "$said" == *"left untouched"* ]] && [[ "$said" == *"'Debugging'"* ]] \
  && [[ "$said" == *"shared-registries"* ]] && [[ "$said" == *"versioning-and-changelog"* ]] && [[ "$said" != *"<placeholder>"* ]] \
  && ok "beside a kept CLAUDE.md, the run says what it may lack: the Debugging section and the row of each rule that loads late" \
  || bad "beside a kept CLAUDE.md the run says: ${said:-nothing}"
search="$(grep -o "git grep -n .*'\*\.md'" "$WORK/kept.log" | head -1)"
found="$( cd "$X" && eval "${search:-false}" 2>/dev/null )"
[ "$found" = "CLAUDE.md:3:- Update CHANGELOG.md under Unreleased." ] \
  && ok "and the adopt step gives a search that finds the line telling people to edit the generated file" \
  || bad "the adopt step gives no search, or it finds: ${found:-nothing} (search: ${search:-none})"
grep -q '^     - CLAUDE\.md: replace every <placeholder>' "$WORK/boot-claude.out" && ! grep -q 'git grep' "$WORK/boot-claude.out" \
  && ok "control — a fresh install is told to fill in its constitution, and is given no such search" \
  || bad "control: a fresh install is not told to fill in its constitution, or it is given the search"

echo "=== no Python on the machine: nothing is written ==="
# The run used to end where registries.json is written, with most of the kit
# installed and no record. The next run, with Python, then took the repository
# for one that already had the kit and left out every first-install step.
X="$WORK/no-python"; fresh_repo "$X"
out="$(PYTHON=/nonexistent/python "$BOOTSTRAP" --tool claude --with-meta --source-paths 'my src/**' --target "$X" </dev/null 2>&1)"; rc=$?
[[ "$out" == *"--tool claude --with-meta --source-paths 'my src/**'"* ]] \
  && ok "the command to run again has every option of this one" \
  || bad "the command to run again drops options: $(printf '%s\n' "$out" | grep -- '--target' | sed 's/^ *//')"
[ "$rc" -ne 0 ] && [ -z "$(git -C "$X" status --short)" ] \
  && ok "without a working Python the installer stops before it writes anything" \
  || bad "without Python: exit $rc, and $(git -C "$X" ls-files -o | wc -l | tr -d ' ') files written"
[[ "$out" == *"/nonexistent/python"* ]] && [[ "$out" == *"Nothing was written"* ]] \
  && ok "and says what it looked for and that nothing was written" \
  || bad "without Python the message does not say that nothing was written"
"$BOOTSTRAP" --tool claude --target "$X" </dev/null > "$WORK/no-python.log" 2>&1
[ -f "$X/.starter-kit-version" ] && grep -q "Fill in what only this project can supply" "$WORK/no-python.log" \
  && ok "and the next run, with Python, is a first install" \
  || bad "the run after a failed one is taken for a re-run"
PYTHON=/nonexistent/python "$BOOTSTRAP" --tool claude --target "$X" </dev/null >/dev/null 2>&1; rc=$?
X="$WORK/no-python-declined"; fresh_repo "$X"; echo registries.json > "$X/.starter-kit-declined"
PYTHON=/nonexistent/python "$BOOTSTRAP" --tool claude --target "$X" </dev/null >/dev/null 2>&1; rc2=$?
[ "$rc" -eq 0 ] && [ "$rc2" -eq 0 ] && ok "control — a run that has no registries.json to write is not stopped" \
  || bad "control: a run was stopped that writes no registries.json (exit $rc on a re-run, $rc2 where it is declined)"

echo "=== no make on the machine ==="
# Every step the installer prints runs through make, and Git Bash on Windows
# comes without it. The first of them ended in "command not found".
X="$WORK/no-make"; fresh_repo "$X"; mkdir "$WORK/path-without-make"
( IFS=:; for d in $PATH; do ln -s "$d"/* "$WORK/path-without-make/" 2>/dev/null; done ); rm -f "$WORK"/path-without-make/{make,gmake}
PATH="$WORK/path-without-make" "$BOOTSTRAP" --tool claude --target "$X" </dev/null > "$WORK/no-make.log" 2>&1; rc=$?
[ "$rc" -eq 0 ] && grep -q "^WARNING: there is no 'make'" "$WORK/no-make.log" \
  && ok "without make the installer finishes and says that the steps need it" \
  || bad "without make: exit $rc, and the installer does not say that every step it prints needs it"
! grep -q "there is no 'make'" "$WORK/run1.log" \
  && ok "control — a machine that has make is told nothing" || bad "control: a machine that has make is told it has none"

echo "=== a target that is not the top of its git repository ==="
# The gates look for registries.json at the top of the repository and skip
# where there is none, and GitHub reads workflows only there: a package of a
# monorepo got the whole kit, a green lint and not one check.
X="$WORK/mono"; fresh_repo "$X"; mkdir -p "$X/packages/api"; echo '{}' > "$X/packages/api/package.json"
out="$("$BOOTSTRAP" --tool claude --with-meta --target "$X/packages/api" </dev/null 2>&1)"
[[ "$out" == *"packages/api is not the top of its git repository"* ]] && [[ "$out" == *"--target $X --tool claude --with-meta"* ]] \
  && ok "an install into a package says that nothing is checked there, and names the top" \
  || bad "an install into a package of a monorepo does not say that its gates and its workflow never run"
# At the top the same patterns name other folders: the rules were bound to none.
X="$WORK/mono-paths"; fresh_repo "$X"; mkdir -p "$X/packages/my api"
out="$("$BOOTSTRAP" --tool claude --source-paths './src/**, lib/**' --target "$X/packages/my api" </dev/null 2>&1)"
[[ "$out" == *"--source-paths 'packages/my api/src/**,packages/my api/lib/**'"* ]] \
  && ok "and the command for the top names the source paths from there" \
  || bad "the command for the top has source paths that lead nowhere: $(printf '%s\n' "$out" | grep -- '--target' | sed 's/^ *//')"
# Nobody was asked about the workspace at the top.
X="$WORK/mono-own"; fresh_repo "$X"; mkdir -p "$X/packages/api/.claude/rules"
echo "# ours" > "$X/CLAUDE.md"; echo "# ours" > "$X/packages/api/.claude/rules/house.md"
out="$("$BOOTSTRAP" --tool claude --alongside-existing --target "$X/packages/api" </dev/null 2>&1)"
cmd="$(printf '%s\n' "$out" | grep -F -- "--target $X --tool" | head -1)"
out="$(eval "$cmd" </dev/null 2>&1)"; rc=$?
[ -n "$cmd" ] && [ "$rc" -ne 0 ] && [[ "$out" == *"STOP: "*"CLAUDE.md"* ]] \
  && ok "and leaves out --alongside-existing, which was said about the package" \
  || bad "pasted, the command for the top does not stop at the workspace there (exit $rc): ${cmd:-no command}"
X="$WORK/no-git"; mkdir -p "$X"
out="$("$BOOTSTRAP" --tool claude --target "$X" </dev/null 2>&1)"
[[ "$out" != *"not the top of"* ]] && ! grep -q 'not the top of' "$WORK/run1.log" \
  && ok "control — neither the top of a repository nor a folder without git is told so" \
  || bad "control: a target that is no subfolder is told it is one"

echo "=== files git ignores are named ==="
# `*.d` is a common line in C and C++ projects, and both fragment directories
# end in .d: entries stayed on one machine, and a fresh clone failed the drift
# gate with the advice to regenerate, which would have deleted them.
X="$WORK/ignored"; fresh_repo "$X"; printf '*.o\n*.d\n.claude/\n' > "$X/.gitignore"
"$BOOTSTRAP" --tool claude --target "$X" </dev/null > "$WORK/ignored.log" 2>&1
grep -q "\.gitignore:2: '\*\.d' .*changelog\.d/" "$WORK/ignored.log" \
  && grep -q "\.gitignore:3: '\.claude/' .*\.claude/rules/" "$WORK/ignored.log" \
  && ok "installed files that git ignores are named, with the line that hides them" \
  || bad "the installer does not say that git ignores files it installed"
printf '!changelog.d/\n!docs/DEBUGGING-KNOWLEDGE-BASE.d/\n!.claude/\n' >> "$X/.gitignore"
"$BOOTSTRAP" --tool claude --target "$X" </dev/null > "$WORK/ignored2.log" 2>&1
! grep -q "gitignore:" "$WORK/ignored2.log" && [ -z "$(git -C "$X" status --short --ignored | grep '^!!')" ] \
  && ok "and the exceptions the message asks for end it" \
  || bad "the exceptions the message asks for do not end it"
# The layout of a team with two tools. git refuses to look behind the link, and
# one refused path silenced the warning for all of them.
X="$WORK/ignored-link"; fresh_repo "$X"; printf '*.d\n' > "$X/.gitignore"; mkdir -p "$X/.agents/skills" "$X/.claude"
if ln -s ../.agents/skills "$X/.claude/skills" 2>/dev/null && [ -L "$X/.claude/skills" ]; then
  "$BOOTSTRAP" --tool claude --alongside-existing --target "$X" </dev/null > "$WORK/ignored-link.log" 2>&1
  grep -q "\.gitignore:1: '\*\.d' .*changelog\.d/" "$WORK/ignored-link.log" \
    && ok "also where the skills lie behind a symbolic link" \
    || bad "with .claude/skills a link, the files git ignores are not named"
fi
X="$WORK/docs-repo"; fresh_repo "$X"; echo d > "$X/d.md"; git -C "$X" add -A; git -C "$X" commit -q -m d
X="$WORK/ignored-submodule"; fresh_repo "$X"; printf '*.d\n' > "$X/.gitignore"
if git -C "$X" -c protocol.file.allow=always submodule --quiet add "$WORK/docs-repo" docs >/dev/null 2>&1; then
  "$BOOTSTRAP" --tool claude --target "$X" </dev/null > "$WORK/ignored-submodule.log" 2>&1
  grep -q "\.gitignore:1: '\*\.d' .*changelog\.d/" "$WORK/ignored-submodule.log" \
    && ok "and where docs/ is a submodule" || bad "with docs/ a submodule, the files git ignores are not named"
else
  echo "  skip — git adds no submodule here"
fi
X="$WORK/ignored-control"; fresh_repo "$X"; printf 'node_modules/\ndist/\n*.log\n' > "$X/.gitignore"
"$BOOTSTRAP" --tool claude --target "$X" </dev/null > "$WORK/ignored3.log" 2>&1
! grep -q "gitignore:" "$WORK/ignored3.log" && ok "control — a .gitignore that hides none of them is not mentioned" \
  || bad "control: a .gitignore that hides no installed file is reported"

echo "=== the executable bit where git does not record it ==="
# core.fileMode=false: `git add` then records every script as 100644, and
# `make lint` in CI ends with "Permission denied".
X="$WORK/no-mode"; fresh_repo "$X"; git -C "$X" config core.fileMode false
"$BOOTSTRAP" --tool claude --target "$X" </dev/null > "$WORK/no-mode.log" 2>&1
cmd="$(sed -n 's/^ *\(git -C .* add --chmod=+x .*\)$/\1/p' "$WORK/no-mode.log")"
if [ -n "$cmd" ]; then eval "$cmd"; fi
git -C "$X" add -A; git -C "$X" commit -q -m kit; rm -rf "$X-clone"; git clone -q "$X" "$X-clone" 2>/dev/null
( cd "$X-clone" && make registry-drift registry-ids kb-shape graph-links ci-lint-coverage ) >/dev/null 2>&1; rc=$?
[ -n "$cmd" ] && [ "$rc" -eq 0 ] && [ -x "$X-clone/.claude/hooks/workspace-graph.py" ] \
  && ok "the installer gives the command that records it, and the gates run in a fresh clone" \
  || bad "core.fileMode=false: the gates exit $rc in a fresh clone, and the installer gave ${cmd:+a command}${cmd:-no command}"
! grep -q 'chmod=+x' "$WORK/run1.log" && ok "control — nothing is said where git records it" \
  || bad "control: the chmod step is printed where git records the bit"

echo "=== a checkout with CRLF line endings ==="
R2="$WORK/crlf"; fresh_repo "$R2"; printf 'one\ntwo\n' > "$R2/notes.txt"
"$BOOTSTRAP" --tool claude --target "$R2" </dev/null >/dev/null 2>&1
{ printf '# Retry storm\n\n'  # the last word of its Related line is the one with a carriage return behind it
  for f in Symptom "Investigation Trail" "Root Cause" Fix Prevention "Debug Shortcut"; do printf '**%s:** text\n\n' "$f"; done
  echo '**Related:** RULE:working-principles'; } > "$R2/docs/DEBUGGING-KNOWLEDGE-BASE.d/2026-11-14-retry-storm.md"
( cd "$R2" && make registry-generate ) >/dev/null 2>&1
git -C "$R2" add -A; git -C "$R2" commit -q -m kit; git clone -q -c core.autocrlf=true "$R2" "$R2-clone" 2>/dev/null
out="$( cd "$R2-clone" && make registry-drift registry-ids kb-shape graph-links ci-lint-coverage 2>&1 )"; rc=$?
[ "$rc" -eq 0 ] && ok "the gates run in a clone made with core.autocrlf=true" \
  || bad "a clone made with core.autocrlf=true: $(printf '%s\n' "$out" | grep -m1 'FAIL\|rror')"
grep -q $'\r' "$R2-clone/notes.txt" && grep -q $'principles\r' "$R2-clone/docs/DEBUGGING-KNOWLEDGE-BASE.md" \
  && ok "control — it is a CRLF checkout, and the project's own files are left to git's setting" \
  || bad "control: the clone has no CRLF file, so this measures nothing"
cp "$R2-clone/docs/agent-templates/check-convention.sh.template" "$R2-clone/scripts/check-ours.sh"; chmod +x "$R2-clone/scripts/check-ours.sh"
"$R2-clone/scripts/check-ours.sh" >/dev/null 2>&1; rc=$?
[ "$rc" -ne 126 ] && [ "$rc" -ne 127 ] && [ "$(git -C "$R2-clone" check-attr eol -- .claude/hooks/session-start.sh | sed 's/.*: //')" = lf ] \
  && ok "a check and a SessionStart hook made from the templates start there too" \
  || bad "a check copied from its template in a CRLF checkout ends with exit status $rc"
rm -rf "$R2-clone/scripts/check-ours.sh" "$R2-clone/.claude/skills/semver"
"$BOOTSTRAP" --tool claude --target "$R2-clone" </dev/null > "$WORK/crlf-again.log" 2>&1
grep -q $'\r' "$R2-clone/.starter-kit-version" && ! grep -q 'was installed for' "$WORK/crlf-again.log" \
  && ok "and a second run there does not take the recorded tool for another one" \
  || bad "a second run in a CRLF checkout: $(grep -m1 'was installed for' "$WORK/crlf-again.log" | tr -d '\r')"

echo "=== a project with a lint job of its own ==="
# GitHub knows a required check by its job's name alone. Two jobs of one name are
# one check, and its result can hold up every merge.
own_job() { # $1 = what stands under `jobs:` → what the run says about a job of that name
  X="$WORK/own-job"; rm -rf "$X"; fresh_repo "$X"; mkdir -p "$X/.github/workflows"
  printf 'name: ci\non:\n  workflow_call:\n    outputs:\n      lint:\n        value: x\njobs:\n%b' "$1" > "$X/.github/workflows/ci.yml"
  "$BOOTSTRAP" --tool agents --target "$X" </dev/null 2>&1 | tr -s ' \n' '  ' | grep -oE "\.github/workflows/[a-z.]+ has a job named 'lint' too\."
}
body='    runs-on: ubuntu-latest\n    steps:\n      - name: lint\n        run: npm run lint\n'
left=""
for jobs in "  lint:\n$body" "  test:\n$body\n  lint: # ours\n$body" "  style:\n    name: \"lint\"\n$body"; do
  [ "$(own_job "$jobs")" = ".github/workflows/ci.yml has a job named 'lint' too." ] || left="$left [${jobs%%:*}]"
done
[ -z "$left" ] && ok "a job of the project that is also called lint is named, with what to do about it" \
  || bad "a second job called lint is not named:$left"
# A lint.yml of the project's own stays. Then nothing runs the kit's gates in CI
# until somebody has it do so, and the run said that the installed workflow does.
X="$WORK/own-lint-yml"; fresh_repo "$X"; mkdir -p "$X/.github/workflows"
printf 'name: lint\non: [pull_request]\njobs:\n  lint:\n    runs-on: ubuntu-latest\n    steps:\n      - run: npm run lint\n' > "$X/.github/workflows/lint.yml"
printf 'lint:\n\t@echo own linter\n' > "$X/Makefile"
"$BOOTSTRAP" --tool agents --target "$X" </dev/null > "$WORK/own-lint-yml.log" 2>&1
out="$(flat "$WORK/own-lint-yml.log")"
[[ "$out" == *".github/workflows/lint.yml was already here"*"run 'make lint'"* ]] && [[ "$out" != *"the installed workflow runs"* ]] \
  && ok "a lint.yml of the project's own: the run says that it has to run 'make lint'" \
  || bad "a lint.yml of the project's own: nothing says that no CI runs the kit's gates"
left=""
for run in "make -s lint" "make -j4 lint" "make eslint lint" "make --no-print-directory CI=1 lint" \
           "rm -rf build && make lint" "tar -xzf tools.tgz && make lint" "[ -f Makefile ] && make lint" "make lint && echo -n done" \
           "make lint-js" "make -C web lint" "make -kC web lint" "make --directory=web lint" "make lint -C web" "make -n lint" "npm run make-lint"; do
  X="$WORK/runs-lint"; rm -rf "$X"; fresh_repo "$X"; mkdir -p "$X/.github/workflows"
  printf 'name: lint\non: [pull_request]\njobs:\n  lint:\n    runs-on: ubuntu-latest\n    steps:\n      - run: %s\n' "$run" > "$X/.github/workflows/lint.yml"
  "$BOOTSTRAP" --tool agents --target "$X" </dev/null > "$WORK/runs-lint.log" 2>&1
  said=no; grep -q 'lint.yml was already here' "$WORK/runs-lint.log" && said=yes
  case "$run" in *-js|*web*|"make -n "*|npm*) want=yes ;; *) want=no ;; esac
  [ "$said" = "$want" ] || left="$left [$run: $said]"
done
[ -z "$left" ] && ok "one that runs lint with options or beside another target is not told so, one that runs another lint is" \
  || bad "what the run says about a lint.yml that was already here is wrong for:$left"
X="$WORK/own-lint-yml"
printf 'include registry.mk\nlint: registry-drift registry-ids kb-shape graph-links ci-lint-coverage\n' >> "$X/Makefile"
out="$( cd "$X" && make ci-lint-coverage 2>&1 )"; rc=$?
[ "$rc" -eq 0 ] && [[ "$out" == *"NOTE: "*"registry-drift"*"Have CI run 'make lint'"* ]] \
  && ok "and after the printed lines the coverage gate says so as well" \
  || bad "the coverage gate (exit $rc) says only: $(printf '%s\n' "$out" | grep -v '^make\|^\./' | head -2 | tr '\n' ' ')"
left=""
for jobs in "  style:\n$body" "  lint:\n    name: ESLint\n$body" "  lint:\n    strategy:\n      matrix:\n        node: [22, 24]\n$body" "  lint:\n    uses: ./.github/workflows/style.yml\n"; do
  [ -z "$(own_job "$jobs")" ] || left="$left [$jobs]"
done
[ -z "$left" ] && ok "control: a job GitHub shows under another name is not" \
  || bad "control: a job that GitHub shows under another name is called a second lint:$left"

echo "=== a project whose CI is not GitHub's ==="
# GitLab never reads .github/workflows/. The install wrote the workflow there
# all the same, and the coverage gate then said that CI invokes 'make lint'.
X="$WORK/other-ci"; fresh_repo "$X"; printf 'unit:\n  script:\n    - ./run-tests.sh\n' > "$X/.gitlab-ci.yml"
"$BOOTSTRAP" --tool claude --target "$X" </dev/null > "$WORK/other-ci.log" 2>&1; rc=$?
[ "$rc" -eq 0 ] && [ ! -e "$X/.github" ] && flat "$WORK/other-ci.log" | grep "\.gitlab-ci\.yml: add a job that runs 'make lint'" >/dev/null \
  && ok "beside a .gitlab-ci.yml no GitHub workflow is installed, and the run says which job to add" \
  || bad "beside a .gitlab-ci.yml: exit $rc, .github is $([ -e "$X/.github" ] && echo there || echo absent), or the job is not named"
! grep -qE 'gh run list|with-coach-schedule|with-upgrade-notice' "$WORK/other-ci.log" \
  && ok "and it offers no command and no workflow that only GitHub has" \
  || bad "the run beside a .gitlab-ci.yml names $(grep -oE 'gh run list|with-coach-schedule|with-upgrade-notice' "$WORK/other-ci.log" | sort -u | tr '\n' ' ')"
out="$( cd "$X" && make registry-drift registry-ids kb-shape graph-links ci-lint-coverage 2>&1 )"; rc=$?
[ "$rc" -eq 0 ] && [[ "$out" == *"SKIP: no .github/workflows"*"another platform"* ]] \
  && ok "the gates pass there, and the coverage gate says that it reads GitHub's workflows only" \
  || bad "beside a .gitlab-ci.yml: gates exit $rc, or the coverage gate does not say what it left out"
git -C "$X" add -A; git -C "$X" commit -q -m kit
"$BOOTSTRAP" --tool claude --target "$X" </dev/null >/dev/null 2>&1
[ -z "$(git -C "$X" status --short)" ] && ok "a second run does not bring the workflow back" \
  || bad "a second run beside a .gitlab-ci.yml adds: $(git -C "$X" status --short | tr '\n' ' ')"
mkdir -p "$X/.github/workflows"; cp "$KIT_DIR/ci/lint.yml.template" "$X/.github/workflows/lint.yml"
out="$( cd "$X" && make ci-lint-coverage 2>&1 )"
[[ "$out" == *"NOTE: .gitlab-ci.yml"* ]] && ok "with both files there, the gate's OK is followed by a note on the one it does not read" \
  || bad "with a workflow GitLab never runs the gate says only: $(printf '%s' "$out" | tail -1)"
# GitHub may hold the code and another platform run the CI. The weekly workflows
# are then the only ones: no CI to judge, and no reason to add lint.yml.
X="$WORK/other-ci-weekly"; fresh_repo "$X"; mkdir -p "$X/.circleci"; : > "$X/.circleci/config.yml"
"$BOOTSTRAP" --tool claude --with-coach-schedule --with-upgrade-notice --target "$X" </dev/null >/dev/null 2>&1
out="$( cd "$X" && make registry-drift registry-ids kb-shape graph-links ci-lint-coverage 2>&1 )"; rc=$?
[ "$rc" -eq 0 ] && [[ "$out" == *"NOTE: .circleci/config.yml"* ]] && [ -f "$X/.github/workflows/agent-feedback.yml" ] \
  && ok "with the weekly workflows beside CircleCI the gates pass, and the coverage gate names the file it did not read" \
  || bad "with the weekly workflows beside CircleCI the gates exit $rc: $(printf '%s\n' "$out" | grep -m1 -E '^(FAIL|OK: CI)')"
"$BOOTSTRAP" --tool claude --target "$X" </dev/null >/dev/null 2>&1
[ ! -e "$X/.github/workflows/lint.yml" ] && ok "and a later run does not take them for GitHub running the CI" \
  || bad "a later run installs lint.yml, because the kit's own weekly workflows are there"
left=""
for ci in bitbucket-pipelines.yml azure-pipelines.yml Jenkinsfile .circleci/config.yml; do
  X="$WORK/ci-$(basename "$ci")"; fresh_repo "$X"; mkdir -p "$(dirname "$X/$ci")"; : > "$X/$ci"
  "$BOOTSTRAP" --tool agents --target "$X" </dev/null > "$WORK/ci.log" 2>&1
  [ ! -e "$X/.github" ] && grep -qF -- "- $ci: add a job" "$WORK/ci.log" || left="$left $ci"
done
[ -z "$left" ] && ok "the same beside the files of Bitbucket, Azure, Jenkins and CircleCI" || bad "treated as if GitHub ran the CI, beside:$left"
X="$WORK/both-ci"; fresh_repo "$X"; mkdir -p "$X/.github/workflows"
printf 'build:\n  script: [make]\n' > "$X/.gitlab-ci.yml"; printf 'name: ours\non: push\n' > "$X/.github/workflows/ours.yml"
"$BOOTSTRAP" --tool claude --target "$X" </dev/null > "$WORK/both-ci.log" 2>&1
[ -f "$X/.github/workflows/lint.yml" ] && grep -q 'gh run list' "$WORK/both-ci.log" \
  && ok "control — a project that has GitHub workflows gets the kit's, whatever else is there" \
  || bad "control: beside a GitHub workflow of the project's own lint.yml was left out"

echo "=== a new install lets the release assemble the changelog ==="
assembled() { # $1 = repo: what registries.json says about the changelog
  "$PY" -c 'import json, sys
print(next(r.get("assemble", "always") for r in json.load(open(sys.argv[1], encoding="utf-8"))["registries"] if r["name"] == "changelog"))' "$1/registries.json"
}
# A hosting platform decides without merge=union whether a pull request can be merged.
three_pull_requests() { # $1 = repo; prints how many of three open pull requests such a platform merges
  local n merged=0
  git -C "$1" config merge.conflictStyle merge
  for n in 1 2 3; do
    git -C "$1" checkout -q -b "pr-$n" main; mkdir -p "$1/changelog.d"
    printf '# Change %s\n\n## Added\n\n- What pull request %s adds.\n' "$n" "$n" > "$1/changelog.d/2026-08-29-change-$n.md"
    ( cd "$1" && make registry-generate ) >/dev/null 2>&1; git -C "$1" add -A; git -C "$1" commit -q -m "change $n"
  done
  git -C "$1" checkout -q main; echo '* merge=text' > "$1/.git/info/attributes"
  for n in 1 2 3; do
    if git -C "$1" merge -q --no-edit "pr-$n" >/dev/null 2>&1; then merged=$((merged + 1)); else git -C "$1" merge --abort; fi
  done
  rm -f "$1/.git/info/attributes"; echo "$merged"
}
for tool in claude agents cursor copilot; do
  X="$WORK/assembled-$tool"; fresh_repo "$X"; "$BOOTSTRAP" --tool "$tool" --target "$X" </dev/null > "$X.log" 2>&1
  git -C "$X" add -A; git -C "$X" commit -q -m install
  told="$( cd "$X" && make lint 2>&1 )"; rc=$?
  [ "$(assembled "$X")" = at-release ] && [ "$rc" -eq 0 ] \
    && ok "$tool: the entries wait for the release, and the first 'make lint' passes" \
    || bad "$tool: assembled $(assembled "$X"), 'make lint' exits $rc: $(printf '%s\n' "$told" | grep '^FAIL' | head -2)"
done
X="$WORK/assembled-claude"; cp -R "$X" "$X-always"
n="$(three_pull_requests "$X")"
[ "$n" -eq 3 ] && ( cd "$X" && make lint ) >/dev/null 2>&1 \
  && ok "three open pull requests with an entry each merge on a platform that decides without merge=union" \
  || bad "$n of three pull requests merge, or 'make lint' fails after them"
( cd "$X" && ./scripts/python.sh scripts/registry_tool.py release --registry changelog --version 1.0.0 ) >/dev/null 2>&1
[ "$(sed -n '/^## \[1\.0\.0\]/,$p' "$X/CHANGELOG.md" | grep -c '^- What pull request . adds\.$')" -eq 3 ] \
  && ok "and the release writes all three into the version's section" \
  || bad "the release did not write the three entries"
# Control: an install from before this default, or a project that took it out.
X="$X-always"
"$PY" - "$X/registries.json" <<'PYT'
import json, sys
cfg = json.load(open(sys.argv[1], encoding="utf-8"))
for registry in cfg["registries"]:
    registry.pop("assemble", None)
json.dump(cfg, open(sys.argv[1], "w", encoding="utf-8"), indent=2)
PYT
( cd "$X" && make registry-generate ) >/dev/null 2>&1; git -C "$X" add -A; git -C "$X" commit -q -m "assemble with every change"
"$BOOTSTRAP" --tool claude --target "$X" </dev/null > "$X.log" 2>&1
[ -z "$(git -C "$X" status --porcelain)" ] && [ "$(assembled "$X")" = always ] && ( cd "$X" && make lint ) >/dev/null 2>&1 \
  && ok "control: a project without the setting keeps assembling with every change when the installer runs again" \
  || bad "a re-run changed how a project assembles its changelog, or its lint: $(git -C "$X" status --porcelain | tr '\n' ' ')"
n="$(three_pull_requests "$X")"
[ "$n" -eq 1 ] && ok "control: there the second and the third pull request conflict" \
  || bad "control: $n of three pull requests merge without the setting — the test no longer measures anything"

echo "=== a changelog the project keeps out of the layout ==="
X="$WORK/own-changelog"; fresh_repo "$X"; printf '# Changelog\n\n## [1.2.3](https://example.invalid/c) (2026-01-02)\n\n### Bug Fixes\n\n* retry\n' > "$X/CHANGELOG.md"
"$BOOTSTRAP" --tool claude --target "$X" </dev/null > "$WORK/own1.log" 2>&1
told="$( cd "$X" && ./scripts/python.sh scripts/registry_tool.py adopt --registry changelog 2>&1 )"
"$PY" - "$X/registries.json" <<'PYT'
import json, sys
cfg = json.load(open(sys.argv[1], encoding="utf-8"))
cfg["registries"] = [r for r in cfg["registries"] if r["name"] != "changelog"]
json.dump(cfg, open(sys.argv[1], "w", encoding="utf-8"), indent=2)
PYT
rm -rf "$X/changelog.d"; echo "changelog.d  # the release tool writes CHANGELOG.md" > "$X/.starter-kit-declined"
# Without the drift gate behind it, the union merge mixes two releases without a word.
sed -i.bak '/^\/CHANGELOG\.md /d' "$X/.gitattributes" && rm "$X/.gitattributes.bak"
( cd "$X" && make registry-drift registry-ids kb-shape graph-links ci-lint-coverage ) >/dev/null 2>&1; rc=$?
"$BOOTSTRAP" --tool claude --target "$X" </dev/null > "$WORK/own2.log" 2>&1
grep -q 'adopt --registry changelog' "$WORK/own1.log" && ! grep -q 'adopt --registry changelog' "$WORK/own2.log" \
  && [ "$rc" -eq 0 ] && [ -z "$(ls -A "$X/changelog.d" 2>/dev/null)" ] \
  && [ "$(git -C "$X" check-attr merge -- CHANGELOG.md | sed 's/.* //')" = unspecified ] \
  && ok "with the changelog registry deleted the gates pass, and a re-run does not ask to adopt the file" \
  || bad "a project without the changelog registry: gates exit $rc, and a re-run brings it back or asks to adopt the file"
[[ "$(printf '%s' "$told" | tr -s ' \n' '  ')" == *"the line for CHANGELOG.md from .gitattributes"*"list changelog.d in .starter-kit-declined"* ]] \
  && ok "and adopt names all that has to go: the registry, the merge setting and the folder" \
  || bad "adopt leaves out a part of what has to go: $told"

echo "=== a project without a knowledge base ==="
X="$WORK/no-kb"; fresh_repo "$X"; printf 'docs/DEBUGGING-KNOWLEDGE-BASE.md\ndocs/DEBUGGING-KNOWLEDGE-BASE.d/\n' > "$X/.starter-kit-declined"
"$BOOTSTRAP" --tool claude --target "$X" </dev/null > "$WORK/no-kb.log" 2>&1
said="$( cd "$X" && make lint 2>&1 )"
"$PY" - "$X/registries.json" <<'PYT'
import json, sys
cfg = json.load(open(sys.argv[1], encoding="utf-8"))
cfg["registries"] = [r for r in cfg["registries"] if r["name"] != "debugging-kb"]
json.dump(cfg, open(sys.argv[1], "w", encoding="utf-8"), indent=2)
PYT
( cd "$X" && make lint ) > "$WORK/no-kb-lint.log" 2>&1; rc=$?
"$BOOTSTRAP" --tool claude --target "$X" </dev/null > "$WORK/no-kb2.log" 2>&1
[[ "$said" == *'delete the "debugging-kb" registry from registries.json'* ]] && [ "$rc" -eq 0 ] \
  && grep -q "already reaches every gate" "$WORK/no-kb2.log" && [ ! -e "$X/docs/DEBUGGING-KNOWLEDGE-BASE.md" ] \
  && ok "one that declined it is told by lint what to delete; then lint is green and a re-run is content" \
  || bad "a project without a knowledge base: lint exits $rc: $(grep -m1 FAIL "$WORK/no-kb-lint.log")"

echo "=== a project whose make reads another file ==="
# make takes GNUmakefile, then makefile, then Makefile. The kit's Makefile was
# installed beside a `makefile`, never read, and called chained into lint.
for mf in makefile GNUmakefile; do
  X="$WORK/mk-$mf"; fresh_repo "$X"; printf 'lint:\n\t@echo ours\n' > "$X/$mf"
  "$BOOTSTRAP" --tool claude --target "$X" </dev/null > "$WORK/mk-$mf.log" 2>&1
  [ "$(ls "$X" | grep -i -c '^g*n*u*makefile$')" -eq 1 ] && grep -q "your $mf\. Its 'make lint' does not reach" "$WORK/mk-$mf.log" \
    && ok "$mf: no second Makefile is installed, and the two lines that chain the gates are given" \
    || bad "$mf: a Makefile that make never reads was installed, or the gates are called chained"
  { printf 'include registry.mk\n'; sed 's/^lint:/lint: registry-drift registry-ids kb-shape graph-links ci-lint-coverage/' "$X/$mf"; } > "$X/new" && mv "$X/new" "$X/$mf"
  out="$(make -C "$X" lint 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && [[ "$out" == *check-registry-drift.sh* ]] && [[ "$out" != *"SKIP: no Makefile"* ]] \
    && ok "$mf: and with those two lines 'make lint' runs them" || bad "$mf: the two lines do not chain the gates (exit $rc)"
done

# Rules for GNU make in one file, and a small Makefile for another make.
X="$WORK/mk-both"; fresh_repo "$X"; printf 'lint:\n\t@echo ours\n' > "$X/GNUmakefile"; printf 'lint:\n\tgmake lint\n' > "$X/Makefile"
"$BOOTSTRAP" --tool claude --target "$X" </dev/null > "$WORK/mk-both.log" 2>&1
grep -q "your GNUmakefile\. Its 'make lint' does not reach" "$WORK/mk-both.log" \
  && grep -q "= Makefile (already exists — left untouched; make reads your GNUmakefile first)" "$WORK/mk-both.log" \
  && ok "with a GNUmakefile and a Makefile there, the lines are for the one that make reads, and the other is not called unread" \
  || bad "with both files there the run says: $(grep "Its 'make lint'\|= Makefile" "$WORK/mk-both.log" | tr '\n' ' ')"

# '%: ; @:' passes words on to a target. It answers for a target that is not
# there, so the run left 'include registry.mk' out, and every gate did nothing.
X="$WORK/mk-catch-all"; fresh_repo "$X"; printf 'lint:\n\t@echo ours\n%%:\n\t@:\n' > "$X/Makefile"
"$BOOTSTRAP" --tool claude --target "$X" </dev/null > "$WORK/mk-catch-all.log" 2>&1
sed -n 's/^         \(include registry\.mk\|lint: .*\)$/\1/p' "$WORK/mk-catch-all.log" >> "$X/Makefile"
[[ "$(make -C "$X" lint 2>&1)" == *check-registry-drift.sh* ]] \
  && ok "a Makefile with a rule for every name: with the lines it prints 'make lint' runs the gates" \
  || bad "a Makefile with a rule for every name: 'make lint' with the printed lines runs no gate"

echo "=== the commands it prints can be pasted ==="
SP="$WORK/Mein Kit"; mkdir -p "$SP"; cp -R "$KIT_DIR" "$SP/starter-kit"; X="$WORK/Mein Projekt"; fresh_repo "$X"
"$SP/starter-kit/bootstrap.sh" --tool claude --target "$X" </dev/null > /dev/null 2>&1
"$SP/starter-kit/bootstrap.sh" --tool claude --target "$X" </dev/null > "$WORK/space.log" 2>&1
cmd="$(sed -n 's/^ *\(.*kit-status\.sh.* --target .*\)$/\1/p' "$WORK/space.log" | head -1)"
out="$(eval "$cmd" 2>&1)"
[ -n "$cmd" ] && [[ "$out" != *"No such file"* ]] && [[ "$out" == *"/Mein Kit/starter-kit is a copy"* ]] \
  && ok "the kit-status command runs from paths with a space in them" \
  || bad "the printed command does not run from a path with a space: $(printf '%s' "$out" | head -1)"
# The note is printed on every run, so its command is pasted on every run.
X="$WORK/grok-link"; fresh_repo "$X"
"$BOOTSTRAP" --tool cursor --target "$X" </dev/null > "$WORK/grok-link.log" 2>&1
cmd="$(sed -n 's/^ *there: \(mkdir -p \.grok.*\)$/\1/p' "$WORK/grok-link.log")"
( cd "$X" && eval "$cmd" ) >/dev/null 2>&1
git -C "$X" add -A >/dev/null; git -C "$X" commit -q -m install
[ -n "$cmd" ] && [ -f "$X/.grok/skills/semver/SKILL.md" ] \
  && ok "the command for Grok Build's Terminal UI puts the skills where it looks" \
  || bad "the printed command leaves no skill under .grok/skills/: '$cmd'"
( cd "$X" && eval "$cmd" ) >/dev/null 2>&1
[ -z "$(git -C "$X" status --short)" ] \
  && ok "and changes nothing when it is pasted again" \
  || bad "pasted a second time it left: $(git -C "$X" status --short | tr '\n' ' ')"
echo "=== one project, two tools: one install, used by both ==="
# The README's own commands, run as written. The control is the route they
# replace: a second install, for the other tool.
S="$WORK/two-tools"; fresh_repo "$S"
"$BOOTSTRAP" --tool claude --target "$S" </dev/null >/dev/null 2>&1
constitution="$(cat "$S/CLAUDE.md")"
dead_links() { ( cd "$1" && ./scripts/check-constitution.sh 2>&1 | grep -c 'names a file that does not exist' ); }
links_before="$(dead_links "$S")"
recipe="$(awk '/^## / {on = ($0 == "## Using two tools")} on && /^```bash/ {code = 1; next} /^```/ {code = 0} on && code' "$KIT_DIR/README.md")"
if [ -z "$recipe" ]; then
  bad "the README has no commands under 'Using two tools'"
else
  ( cd "$S" && bash -e -c "$recipe" ) > "$WORK/two-tools.log" 2>&1 || bad "the README's commands failed: $(tail -1 "$WORK/two-tools.log")"
  [ "$(cat "$S/AGENTS.md" 2>/dev/null)" = "$constitution" ] && [ "$(cat "$S/CLAUDE.md")" = "@AGENTS.md" ] \
    && ok "the constitution is AGENTS.md, and CLAUDE.md is the one line that imports it" \
    || bad "after the README's commands AGENTS.md is not the constitution, or CLAUDE.md is not '@AGENTS.md'"
  missing=""
  for d in "$S"/.claude/skills/*/; do
    n="$(basename "$d")"; cmp -s "$d/SKILL.md" "$S/.agents/skills/$n/SKILL.md" || missing="$missing $n"
  done
  [ -z "$missing" ] && ok "every skill is found under .agents/skills/ too" || bad "not under .agents/skills/:$missing"
  [ "$(find "$S" -path '*rules/documentation.md' | wc -l | tr -d ' ')" = 1 ] \
    && ok "there is one copy of a rule" || bad "a rule is there more than once: $(find "$S" -path '*rules/documentation.md' | tr '\n' ' ')"
  [ "$(dead_links "$S")" = "$links_before" ] \
    && ok "and the constitution's links resolve as they did before the move" || bad "moving the constitution broke a link in it"
  git -C "$S" add -A >/dev/null; git -C "$S" commit -q -m shared
  ( cd "$S" && bash -e -c "$recipe" ) >/dev/null 2>&1
  [ -z "$(git -C "$S" status --short)" ] \
    && ok "running the commands a second time changes nothing" \
    || bad "running the commands a second time changed: $(git -C "$S" status --short | tr '\n' ' ')"
  git -C "$S" reset -q --hard; git -C "$S" clean -qfd
  "$BOOTSTRAP" --tool claude --target "$S" </dev/null > "$WORK/two-tools-rerun.log" 2>&1; rc=$?
  [ "$rc" -eq 0 ] && [ -z "$(git -C "$S" status --short)" ] \
    && ok "a later run for the recorded tool adds nothing" \
    || bad "a later run for the recorded tool: exit $rc, $(git -C "$S" status --short | head -3 | tr '\n' ' ')"
  "$KIT_DIR/upgrade-rules.sh" --target "$S" > "$WORK/two-tools-rules.log" 2>&1 \
    && ok "and upgrade-rules.sh finds the one rules directory" || bad "upgrade-rules.sh: $(head -1 "$WORK/two-tools-rules.log")"
fi
S="$WORK/two-installs"; fresh_repo "$S"
"$BOOTSTRAP" --tool claude --target "$S" </dev/null > "$WORK/two-installs-1.log" 2>&1
"$BOOTSTRAP" --tool agents --target "$S" </dev/null > "$WORK/two-installs-2.log" 2>&1; rc=$?
[ "$rc" -eq 0 ] && [ "$(find "$S" -path '*rules/documentation.md' | wc -l | tr -d ' ')" = 2 ] \
  && ok "control — a second install for another tool still runs, and leaves two copies of a rule" \
  || bad "control: a second install for another tool exited $rc, or left no second copy"
grep -q "installed for claude" "$WORK/two-installs-2.log" && grep -q "Using two tools" "$WORK/two-installs-2.log" \
  && ok "and says that the kit was installed for claude, and where the README has the other way" \
  || bad "a second install for another tool does not say that it adds a second set of files"
! grep -q "Using two tools" "$WORK/two-installs-1.log" \
  && ok "control — a first install does not say so" || bad "a first install speaks of a second tool"
S="$WORK/same-layout"; fresh_repo "$S"
"$BOOTSTRAP" --tool agents --target "$S" </dev/null >/dev/null 2>&1
"$BOOTSTRAP" --tool cursor --target "$S" </dev/null > "$WORK/same-layout.log" 2>&1
! grep -q "Using two tools" "$WORK/same-layout.log" \
  && ok "control — nor does cursor after agents, which use the same files" || bad "cursor after agents is told of a second set of files"

echo ""; echo "=== $pass passed, $fail failed ==="
[ "$VERBOSE" -eq 1 ] && echo "scratch repos kept in $WORK"
[ "$fail" -eq 0 ] || exit 1
