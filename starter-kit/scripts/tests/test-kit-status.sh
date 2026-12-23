#!/usr/bin/env bash
# ACCEPTANCE TEST: an install records the kit it came from, and kit-status.sh
# checks that record against the files (ADR-0024).
#
# What it holds:
#   1. a first install writes .starter-kit-version — release, commit, tool —
#      on all four tools, and a re-run never changes it;
#   2. `kit-status.sh` shows the recorded kit, the available one, the changelog
#      entries between them with the breaking ones first, and which of the
#      kit's files here are the older kit's, which were changed here;
#   3. the record changes only through an install and `--record`, and a
#      half-done upgrade cannot make it false: `--record` refuses while a file
#      is still the older kit's, and the report calls the state partial;
#   4. an install without a record is told so, with the release its files
#      match and the command that records it;
#   5. none of it uses the network; the opt-in notice workflow reads tag names
#      and nothing else.
#
# The kit it runs against is built here: this checkout's starter-kit/ committed
# as release 9.0.0, then changed and committed as 9.1.0. So the suite needs no
# tag of this repository's and no history.
#
# Usage: test-kit-status.sh [-v]
set -uo pipefail
unset MAKEFLAGS MFLAGS MAKELEVEL   # of the make that runs this suite: the make it starts would answer differently
VERBOSE=0; [ "${1:-}" = "-v" ] && VERBOSE=1
KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
KIT_ROOT="$(cd "$KIT_DIR/.." && pwd)"
WORK="$(mktemp -d)"; trap '[ "$VERBOSE" -eq 1 ] || rm -rf "$WORK"' EXIT
pass=0; fail=0
ok()   { printf '  ok   — %s\n' "$1"; pass=$((pass + 1)); }
bad()  { printf '  FAIL — %s\n' "$1"; fail=$((fail + 1)); }
# grep -q leaves at its first hit, and under pipefail that fails the pipeline
# feeding it. This reads to the end.
q() { grep "$@" >/dev/null; }

if [ ! -f "$KIT_DIR/bootstrap.sh" ] || [ "$(basename "$KIT_DIR")" != starter-kit ]; then
  echo "SKIP: runs only from the kit itself (starter-kit/ beside its README and bootstrap.sh)"
  exit 0
fi

# Git may use no transport but local files: a fetch from anywhere else fails
# the command that tried it.
export GIT_ALLOW_PROTOCOL=file
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null

fresh_repo() { # $1 = dir
  mkdir -p "$1"; git -C "$1" init -q -b main
  git -C "$1" config user.email t@example.invalid; git -C "$1" config user.name t
  git -C "$1" config commit.gpgsign false
}
commit_all() { git -C "$1" add -A >/dev/null 2>&1; git -C "$1" commit -q -m "$2" >/dev/null 2>&1; }

# --- a kit with two releases --------------------------------------------------
K="$WORK/kit"; fresh_repo "$K"
( cd "$KIT_ROOT" && tar -cf - --exclude=__pycache__ starter-kit AGENTIC-ENGINEERING-GUIDE.md ) | tar -xf - -C "$K"
cat > "$K/CHANGELOG.md" <<'MD'
# Changelog

## [Unreleased]

## [9.0.0] — 2026-01-01

### Added

- The first release of the test kit.
MD
mkdir -p "$K/starter-kit/skills/semver/references"
echo "Gone in 9.1.0." > "$K/starter-kit/skills/semver/references/gone.md"
commit_all "$K" "release 9.0.0"; git -C "$K" tag v9.0.0
V900="$(git -C "$K" rev-parse HEAD)"
# 9.1.0 changes a rule, a script and a skill, and says so in its changelog.
printf '\nA sentence release 9.1.0 added.\n' >> "$K/starter-kit/rules/working-principles.md"
printf '\n# release 9.1.0\n' >> "$K/starter-kit/scripts/check-registry-ids.sh"
printf '\n# release 9.1.0\n' >> "$K/starter-kit/scripts/graph_tool.py"
printf '\nA line release 9.1.0 added.\n' >> "$K/starter-kit/skills/semver/SKILL.md"
rm "$K/starter-kit/skills/semver/references/gone.md"
cat > "$K/CHANGELOG.md" <<'MD'
# Changelog

## [Unreleased]

## [9.1.0] — 2026-02-01

### Added

- A sentence in the working principles.

### Changed

- **Breaking:** the identifier gate reads one more line.
- The graph tool carries a comment.

### Fixed

- The semver skill says one more thing.

## [9.0.0] — 2026-01-01

### Added

- The first release of the test kit.
MD
commit_all "$K" "release 9.1.0"; git -C "$K" tag v9.1.0
V910="$(git -C "$K" rev-parse HEAD)"
# The same kit, checked out at the older release: what an adopter installed from.
K0="$WORK/kit-9.0.0"; git clone -q "$K" "$K0" 2>/dev/null; git -C "$K0" checkout -q v9.0.0 2>/dev/null
STATUS="$K/starter-kit/kit-status.sh"
RECORD=.starter-kit-version
field() { sed -n "s/^$2:[[:space:]]*//p" "$1/$RECORD" 2>/dev/null | head -1; }
# The lines of one class in the report: from its heading to the next one.
class() { printf '%s\n' "$1" | awk -v want="$2" '/^  [a-z]/ { on = (index($0, "  " want) == 1) } on && /^    /'; }

echo "=== a first install records the kit it came from, on every tool ==="
for tool in claude agents cursor copilot; do
  R="$WORK/first-$tool"; fresh_repo "$R"
  "$K0/starter-kit/bootstrap.sh" --tool "$tool" --target "$R" > "$WORK/first-$tool.log" 2>&1 < /dev/null
  [ "$(field "$R" version)" = 9.0.0 ] && [ "$(field "$R" commit)" = "$V900" ] && [ "$(field "$R" tool)" = "$tool" ] \
    && ok "$tool: $RECORD names release 9.0.0, the kit's commit and the tool" \
    || bad "$tool: $RECORD is missing or wrong: $(grep -v '^#' "$R/$RECORD" 2>/dev/null | tr '\n' ' ')"
done
R="$WORK/first-claude"; commit_all "$R" "install the kit"
q "$RECORD" "$WORK/first-claude.log" \
  && ok "the installer lists the record among what it installed" || bad "the installer's output never names $RECORD"
( cd "$R" && make lint > "$WORK/first-lint.log" 2>&1 ) \
  && ok "and the install lints green with the record in it" \
  || { bad "an install with a record fails its lint:"; grep -E '^FAIL|Error' "$WORK/first-lint.log" | head -3 | sed 's/^/         /'; }

echo "=== the report: recorded, available, what changed, which files differ ==="
out="$("$STATUS" --target "$R" 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && printf '%s\n' "$out" | q '^Recorded: *9\.0\.0' && printf '%s\n' "$out" | q '^Available: *9\.1\.0' \
  && ok "it names the recorded release and the available one" \
  || bad "the report (exit $rc) lacks the two versions: $(printf '%s' "$out" | head -4 | tr '\n' '|' | cut -c1-200)"
printf '%s\n' "$out" | q 'A sentence in the working principles' && printf '%s\n' "$out" | q 'The semver skill says one more thing' \
  && ! printf '%s\n' "$out" | q 'The first release of the test kit' \
  && ok "it prints the changelog entries after the recorded release, and none from it or before" \
  || bad "the changelog between the two releases is not what the report prints"
first_entry="$(printf '%s\n' "$out" | grep -n 'the identifier gate reads one more line' | head -1 | cut -d: -f1)"
added_entry="$(printf '%s\n' "$out" | grep -n 'A sentence in the working principles' | head -1 | cut -d: -f1)"
printf '%s\n' "$out" | grep 'the identifier gate reads one more line' | q 'BREAKING' \
  && [ -n "$first_entry" ] && [ -n "$added_entry" ] && [ "$first_entry" -lt "$added_entry" ] \
  && ok "a breaking entry is marked BREAKING and printed before the others" \
  || bad "the breaking entry is not marked, or not first"
older="$(class "$out" "older kit")"
for f in .claude/rules/working-principles.md scripts/check-registry-ids.sh scripts/graph_tool.py .claude/skills/semver/SKILL.md; do
  printf '%s\n' "$older" | q "    $f\$" || bad "the report does not list $f as the older kit's"
done
[ "$(printf '%s\n' "$older" | grep -c '^    ')" -eq 4 ] \
  && ok "it lists the four files release 9.1.0 changed as the older kit's, and no other" \
  || bad "the older-kit list has $(printf '%s\n' "$older" | grep -c '^    ') entries, not 4"
[ "$(class "$out" "retired" | tr -d ' ')" = .claude/skills/semver/references/gone.md ] \
  && ok "a file the newer kit no longer ships is listed as retired, and is no older kit's file to replace" \
  || bad "the file release 9.1.0 dropped is not the one 'retired' lists: $(class "$out" "retired" | tr '\n' ' ')"
# A rule the installer gave a paths: header is the kit's text all the same.
head -1 "$R/.claude/rules/shared-registries.md" | q '^---$' && ! printf '%s\n' "$out" | q 'shared-registries' \
  && ok "a rule with a paths: header is compared by the text under it, and is not reported" \
  || bad "the rule with a header is reported as differing, or has no header to begin with"
out0="$("$K0/starter-kit/kit-status.sh" --target "$R" 2>&1)"
printf '%s\n' "$out0" | q -i 'up to date' && [ -z "$(class "$out0" "older kit")" ] \
  && ok "control — against the kit it was installed from, the same repository is up to date" \
  || bad "against its own kit the install is not reported up to date"

echo "=== a file the adopter changed is theirs, and said to be ==="
printf '\n# ours\n' >> "$R/scripts/check-kb-shape.sh"; commit_all "$R" "our change to a kit script"
out="$("$STATUS" --target "$R" 2>&1)"
class "$out" "changed here" | q '    scripts/check-kb-shape.sh$' \
  && ok "a kit file that matches neither kit is listed as changed here" \
  || bad "the adopter's change to a kit script is not listed as changed here"

echo "=== a half-done upgrade cannot make the record false ==="
"$K/starter-kit/bootstrap.sh" --target "$R" > "$WORK/rerun.log" 2>&1 < /dev/null
[ "$(field "$R" version)" = 9.0.0 ] && [ "$(field "$R" commit)" = "$V900" ] \
  && ok "a re-run of the newer installer leaves the record as it was" \
  || bad "a re-run changed the record to $(field "$R" version)"
cp "$K/starter-kit/scripts/graph_tool.py" "$R/scripts/graph_tool.py"
out="$("$STATUS" --target "$R" 2>&1)"
printf '%s\n' "$out" | q -i 'partial' \
  && ok "with one file copied, the report calls the upgrade partial" || bad "a partial upgrade is not named as one"
before="$(cat "$R/$RECORD")"
"$STATUS" --target "$R" --record > "$WORK/record-partial.log" 2>&1; rc=$?
[ "$rc" -ne 0 ] && [ "$(cat "$R/$RECORD")" = "$before" ] && q 'scripts/check-registry-ids.sh' "$WORK/record-partial.log" \
  && ok "--record refuses while files are still the older kit's, names them, and writes nothing" \
  || bad "--record on a partial upgrade exited $rc, or changed the record"
# Finish it: the remaining kit files, and the rule through upgrade-rules.sh.
cp "$K/starter-kit/scripts/check-registry-ids.sh" "$R/scripts/"
cp "$K/starter-kit/skills/semver/SKILL.md" "$R/.claude/skills/semver/SKILL.md"
"$K/starter-kit/upgrade-rules.sh" --target "$R" --apply working-principles >/dev/null 2>&1
"$STATUS" --target "$R" --record > "$WORK/record-done.log" 2>&1; rc=$?
[ "$rc" -eq 0 ] && [ "$(field "$R" version)" = 9.1.0 ] && [ "$(field "$R" commit)" = "$V910" ] && [ "$(field "$R" tool)" = claude ] \
  && ok "with every kit file brought over, --record writes release 9.1.0 and its commit" \
  || { bad "--record after a finished upgrade exited $rc:"; tail -4 "$WORK/record-done.log" | sed 's/^/         /'; }
q 'scripts/check-kb-shape.sh' "$WORK/record-done.log" \
  && ok "and says which file it accepted as changed here" || bad "--record does not name the file it accepted as the adopter's"
out="$("$STATUS" --target "$R" 2>&1)"
printf '%s\n' "$out" | q -i 'up to date' && ! printf '%s\n' "$out" | q 'A sentence in the working principles' \
  && ok "the report is then up to date, with no changelog left to read" || bad "after --record the report is not up to date"

echo "=== a record that the files contradict is reported ==="
R2="$WORK/claimed"; fresh_repo "$R2"
"$K0/starter-kit/bootstrap.sh" --tool agents --target "$R2" >/dev/null 2>&1 < /dev/null
printf 'version: 9.1.0\ncommit: %s\ntool: agents\n' "$V910" > "$R2/$RECORD"
out="$("$STATUS" --target "$R2" 2>&1)"
printf '%s\n' "$out" | q -i 'does not hold' && printf '%s\n' "$out" | q '9\.0\.0' \
  && ok "a record edited to name 9.1.0 over 9.0.0's files does not hold, and the report names the release they match" \
  || bad "a false record is not reported: $(printf '%s\n' "$out" | grep -i 'record' | head -3 | tr '\n' '|' | cut -c1-200)"
claimed="$out"

echo "=== an install without a record ==="
R3="$WORK/unrecorded"; fresh_repo "$R3"
"$K0/starter-kit/bootstrap.sh" --tool copilot --target "$R3" >/dev/null 2>&1 < /dev/null
git -C "$R3" rm -q --cached "$RECORD" >/dev/null 2>&1; mv "$R3/$RECORD" "$WORK/set-aside"
commit_all "$R3" "an install from before the record"
"$K/starter-kit/bootstrap.sh" --target "$R3" > "$WORK/unrecorded-rerun.log" 2>&1 < /dev/null
[ ! -e "$R3/$RECORD" ] && q 'kit-status.sh' "$WORK/unrecorded-rerun.log" \
  && ok "a re-run does not invent a record for an existing install, and names the command that writes one" \
  || bad "a re-run wrote a record into an existing install, or does not say how to get one"
out="$("$STATUS" --target "$R3" 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && printf '%s\n' "$out" | q -i 'no record' && printf '%s\n' "$out" | q 'v9\.0\.0' \
  && printf '%s\n' "$out" | q -- '--record --as v9.0.0' \
  && ok "the report says there is no record, names the release the files match, and the command that records it" \
  || bad "the report on an unrecorded install (exit $rc): $(printf '%s' "$out" | head -5 | tr '\n' '|' | cut -c1-220)"
printf '%s\n' "$out" | q 'A sentence in the working principles' \
  && ok "and still shows what changed since that release" || bad "an unrecorded install gets no changelog"
"$STATUS" --target "$R3" --record > "$WORK/unrecorded-record.log" 2>&1; rc=$?
[ "$rc" -ne 0 ] && [ ! -e "$R3/$RECORD" ] && q 'v9\.0\.0' "$WORK/unrecorded-record.log" \
  && ok "--record refuses to call it the available kit while its files match an older release" \
  || bad "--record on an unrecorded older install exited $rc, or wrote a record"
"$STATUS" --target "$R3" --record --as v9.0.0 > "$WORK/unrecorded-as.log" 2>&1; rc=$?
# Whoever pastes a printed command stands somewhere else, often in the kit: without the
# project's folder in it, it reports on that place, or records there.
pasted="$(printf '%s\n' "$claimed" "$out" "$(cat "$WORK/unrecorded-record.log")" | grep 'kit-status\.sh .*--record')"
[ "$(printf '%s\n' "$pasted" | grep -c .)" -eq 4 ] && ! printf '%s\n' "$pasted" | q -v -- '--target [^ ]*/\(claimed\|unrecorded\) --record' \
  && ok "every --record command it prints names the project it was asked about" \
  || bad "a printed command names no project: $(printf '%s\n' "$pasted" | grep -v -- '--target' | head -1)"
[ "$rc" -eq 0 ] && [ "$(field "$R3" version)" = 9.0.0 ] && [ "$(field "$R3" commit)" = "$V900" ] && [ "$(field "$R3" tool)" = copilot ] \
  && ok "--record --as v9.0.0 writes the record of the release it has, with the tool it found" \
  || { bad "--record --as v9.0.0 exited $rc:"; tail -3 "$WORK/unrecorded-as.log" | sed 's/^/         /'; }
out="$( cd "$R3" && make -s kit-status 2>&1 )"
printf '%s\n' "$out" | grep '^version: 9\.0\.0' >/dev/null \
  && ok "'make kit-status' without a kit prints the record" || bad "'make kit-status' does not print the record"
out="$( cd "$R3" && make -s kit-status KIT="$K" 2>&1 )"
printf '%s\n' "$out" | grep '^Available: *9\.1\.0' >/dev/null \
  && ok "'make kit-status KIT=<checkout>' runs the kit's report" || bad "'make kit-status KIT=…' does not run the report"

echo "=== what the report and --record say at the edges ==="
R6="$WORK/edges"; fresh_repo "$R6"
"$K/starter-kit/bootstrap.sh" --tool claude --target "$R6" >/dev/null 2>&1 < /dev/null; commit_all "$R6" "install 9.1.0"
out="$("$STATUS" --target "$R6" 2>&1)"
q -i 'up to date' <<< "$out" && ok "control — a fresh install of the checkout's own commit is up to date" || bad "a fresh install is not up to date"
# A kit file checked out with CRLF line endings is the same text.
f="$R6/scripts/check-registry-ids.sh"; sed $'s/$/\r/' "$f" > "$f.crlf" && mv "$f.crlf" "$f"
out="$("$STATUS" --target "$R6" 2>&1)"
[ -z "$(class "$out" "changed here")" ] \
  && ok "a kit script checked out with CRLF line endings is the kit's text, not changed here" \
  || bad "a CRLF checkout of a kit script is reported as: $(class "$out" "changed here" | tr '\n' ' ')"
git -C "$R6" checkout -q -- .
# A kit file deleted without declining it: not up to date.
mv "$R6/.claude/skills/semver" "$WORK/semver-aside"
out="$("$STATUS" --target "$R6" 2>&1)"
! q -i 'up to date' <<< "$out" && class "$out" "missing" | q 'semver/SKILL.md' \
  && ok "with a kit skill deleted and not declined, the verdict is not 'up to date', and the skill is missing" \
  || bad "a missing kit file still reads as up to date: $(printf '%s\n' "$out" | grep '^Verdict')"
mv "$WORK/semver-aside" "$R6/.claude/skills/semver"
# A record whose commit this checkout does not have: differences are not the adopter's.
printf 'version: 9.0.0\ncommit: %s\ntool: claude\n' 0123456789abcdef0123456789abcdef01234567 > "$R6/$RECORD"
cp "$K0/starter-kit/scripts/graph_tool.py" "$R6/scripts/graph_tool.py"
out="$("$STATUS" --target "$R6" 2>&1)"
q 'cannot be checked' <<< "$out" && [ -z "$(class "$out" "changed here")" ] && class "$out" "differs" | q 'scripts/graph_tool.py' \
  && ok "with a record this checkout cannot verify, a differing file is 'differs from this kit', not 'changed here'" \
  || bad "an unverifiable record attributes differences to the adopter: $(printf '%s\n' "$out" | grep '^  [a-z]' | tr '\n' '|')"
git -C "$R6" checkout -q -- .
# --record --as an older release, over files some of which are a newer one's.
cp "$K0/starter-kit/scripts/check-registry-ids.sh" "$R6/scripts/"
"$STATUS" --target "$R6" --record --as v9.0.0 > "$WORK/edges-as.log" 2>&1; rc=$?
[ "$rc" -ne 0 ] && ! q 'older release' "$WORK/edges-as.log" && q 'v9.1.0' "$WORK/edges-as.log" \
  && ok "--record --as an older release refuses over a newer release's files, and names that release without calling it older" \
  || bad "--record --as v9.0.0 over 9.1.0 files (exit $rc): $(head -2 "$WORK/edges-as.log" | tr '\n' ' ' | cut -c1-200)"
git -C "$R6" checkout -q -- .

echo "=== a first install beside files of the project's own ==="
R7="$WORK/brownfield"; fresh_repo "$R7"
mkdir -p "$R7/.claude/rules"; printf '# Documentation, our way\n' > "$R7/.claude/rules/documentation.md"
"$K/starter-kit/bootstrap.sh" --tool claude --alongside-existing --target "$R7" > "$WORK/brownfield.log" 2>&1 < /dev/null
[ "$(field "$R7" version)" = 9.1.0 ] \
  && sed -n '/kit files that were already here/,/^  [0-9]/p' "$WORK/brownfield.log" | q '^ *\.claude/rules/documentation\.md$' \
  && ok "the record is written, and the run names the kit file it kept as yours and that kit-status lists it" \
  || bad "a first install beside the project's own rule does not say what the record covers"

echo "=== the kit installed for two tools ==="
# The record names one tool, and the report compares that tool's files. The
# second copy of the rules stayed at the old release, and the verdict beside
# it was "up to date".
R8="$WORK/two-layouts"; fresh_repo "$R8"
"$K/starter-kit/bootstrap.sh" --tool claude --target "$R8" >/dev/null 2>&1 < /dev/null
out="$("$STATUS" --target "$R8" 2>&1)"
! printf '%s\n' "$out" | q 'Not compared' \
  && ok "control — installed for one tool, the report names nothing it did not compare" \
  || bad "control: a single install is told about a second copy of the rules"
"$K/starter-kit/bootstrap.sh" --tool agents --target "$R8" >/dev/null 2>&1 < /dev/null
cp "$K0/starter-kit/rules/working-principles.md" "$R8/docs/agent-rules/working-principles.md"
out="$("$STATUS" --target "$R8" 2>&1)"
printf '%s\n' "$out" | q '^Not compared: docs/agent-rules/' && printf '%s\n' "$out" | q -- '--tool agents' \
  && ok "with a second copy of the rules for another tool, the report names it and the command that compares it" \
  || bad "a second, older copy of the rules goes unsaid: $(printf '%s\n' "$out" | grep '^Verdict')"
hint="$("$STATUS" --target "$R8" --record 2>&1)"
printf '%s\n' "$hint" | q '^Not compared: docs/agent-rules/' \
  && ok "and so does --record" || bad "--record says nothing of the second copy"
cmd="$(printf '%s\n' "$hint" | sed -n 's/^ *\([^ ]*kit-status\.sh .*--tool agents.*\)$/\1/p')"
( cd "$R8" && eval "$cmd" ) >/dev/null 2>&1
[ -n "$cmd" ] && q '^tool: claude$' "$R8/.starter-kit-version" \
  && ok "whose command leaves the recorded tool as it is" \
  || bad "after the command --record prints ('$cmd') the record says: $(grep '^tool:' "$R8/.starter-kit-version")"
git clone -q "$K" "$WORK/Mein Kit" 2>/dev/null
cmd="$("$WORK/Mein Kit/starter-kit/kit-status.sh" --target "$R8" 2>&1 | sed -n 's/^ *\(.*kit-status\.sh.*--tool agents\)$/\1/p')"
( cd "$WORK" && eval "$cmd" 2>&1 ) | q '^=== kit status: .*/two-layouts (agents)' \
  && ok "and runs from a kit whose path has a space in it, pasted in another folder" || bad "the printed command does not run: $cmd"
git -C "$WORK/Mein Kit" reset -q --hard v9.0.0
cmd="$("$WORK/Mein Kit/starter-kit/kit-status.sh" --target "$R8" 2>&1 | sed -n 's/^(\(git -C .*\) pull), then run this again\.$/\1/p')"
[ "$( ( cd "$WORK" && eval "$cmd rev-parse HEAD" ) 2>&1 )" = "$V900" ] \
  && ok "so does the one that updates such a kit, when it is older than the record" || bad "the printed command does not run: $cmd pull"
out="$("$STATUS" --target "$R8" --tool agents 2>&1)"
[ "$(class "$out" "changed here")" = "    docs/agent-rules/working-principles.md" ] && printf '%s\n' "$out" | q '^Not compared: .claude/rules/' \
  && ok "that command lists the older rule and nothing else, and names the first copy" \
  || bad "--tool agents lists: $(class "$out" "changed here" | tr '\n' ' ')"
rm -rf "$R8/docs/agent-rules"; ln -s ../.claude/rules "$R8/docs/agent-rules"
out="$("$STATUS" --target "$R8" 2>&1)"
! printf '%s\n' "$out" | q 'Not compared' \
  && ok "control — a docs/agent-rules/ that is a link to the same files is not a second copy" \
  || bad "control: a linked rules directory is called a second copy"

echo "=== a kit cloned with --depth 1, as INSTALLING.md says ==="
# Most installs are made between two releases. A shallow clone does not have that commit
# later on, and `fetch --tags` brings only what the tags reach.
L="$WORK/later"; git clone -q "$K" "$L" 2>/dev/null; git -C "$L" config user.email t@example.invalid; git -C "$L" config user.name t
printf '\nAfter 9.1.0.\n' >> "$L/starter-kit/skills/semver/SKILL.md"; commit_all "$L" "between two releases"
R10="$WORK/from-shallow"; fresh_repo "$R10"; "$L/starter-kit/bootstrap.sh" --tool claude --target "$R10" >/dev/null 2>&1 < /dev/null
printf '\nLater still.\n' >> "$L/starter-kit/skills/semver/SKILL.md"; commit_all "$L" "and one more"
git clone -q --depth 1 "file://$L" "$WORK/shallow" 2>/dev/null
advised() { "$1/starter-kit/kit-status.sh" --target "$R10" 2>&1 | sed -n "s/^Fetch the kit's history (\(git -C .*\)), or compare.*/\1/p"; }
cmd="$(advised "$WORK/shallow")"; eval "${cmd:-false}" >/dev/null 2>&1
[ -n "$cmd" ] && ! "$WORK/shallow/starter-kit/kit-status.sh" --target "$R10" 2>&1 | q 'cannot be checked here' \
  && ok "the command the report names brings the recorded commit" \
  || bad "after the command the report names ('$cmd') the record still cannot be checked"
git clone -q "file://$K" "$WORK/whole" 2>/dev/null; cmd="$(advised "$WORK/whole")"
[ -n "$cmd" ] && [[ "$cmd" != *--unshallow* ]] && eval "$cmd" >/dev/null 2>&1 \
  && ok "control — in a full clone it is a plain fetch, where git calls --unshallow an error" \
  || bad "control: in a full clone the report names '$cmd'"

echo "=== the coach's file without the Level-4 layer ==="
# --with-coach-schedule brings it on Claude Code, and nothing else of that
# layer. Read as a sign of the layer, it made the report call two skills missing.
R9="$WORK/coach-only"; fresh_repo "$R9"
"$K/starter-kit/bootstrap.sh" --tool claude --with-coach-schedule --target "$R9" >/dev/null 2>&1 < /dev/null
out="$("$STATUS" --target "$R9" 2>&1)"
[ -f "$R9/.claude/agents/agent-coach.md" ] && [ -z "$(class "$out" missing)" ] && printf '%s\n' "$out" | q '^Verdict: up to date' \
  && ok "an install with the weekly digest is complete without the Level-4 skills" \
  || bad "with the weekly digest alone, the report calls missing: $(class "$out" missing | tr '\n' ' ')"
printf 'changed\n' >> "$R9/.claude/agents/agent-coach.md"
out="$("$STATUS" --target "$R9" 2>&1)"
[ "$(class "$out" "changed here")" = "    .claude/agents/agent-coach.md" ] \
  && ok "and the coach's file is compared like every file of the kit" \
  || bad "a changed coach file is reported as: $(class "$out" "changed here" | tr '\n' ' ')"

echo "=== every file the installer ships is classified ==="
for tool in claude agents; do
  R4="$WORK/all-$tool"; fresh_repo "$R4"
  "$K/starter-kit/bootstrap.sh" --tool "$tool" --with-meta --with-coach-schedule --with-upgrade-notice --target "$R4" >/dev/null 2>&1 < /dev/null
  out="$("$STATUS" --target "$R4" 2>&1)"
  ! printf '%s\n' "$out" | q -i 'unclassified' && printf '%s\n' "$out" | q -i 'up to date' \
    && ok "$tool: a full install has no file the report cannot place as the kit's or the project's" \
    || bad "$tool: unclassified files: $(printf '%s\n' "$out" | grep -i -A5 'unclassified' | tr '\n' ' ' | cut -c1-200)"
done

echo "=== no network ==="
[ -f "$KIT_DIR/kit_status.py" ] && ! grep -nE '^\s*(import|from)\s+(urllib|http|socket|ssl|ftplib|smtplib|requests)' "$KIT_DIR/kit_status.py" \
  && ok "the report's code imports nothing that opens a connection (and ran above with git confined to local files)" \
  || bad "kit_status.py is missing, or imports a network module"

echo "=== the upgrade notice is a workflow only an adopter who asked for it gets ==="
W=.github/workflows/kit-upgrade-notice.yml
[ ! -e "$WORK/first-claude/$W" ] && q 'with-upgrade-notice' "$WORK/first-claude.log" \
  && ok "without the flag no notice workflow is installed, and the next steps say how to add it" \
  || bad "the notice workflow was installed unasked, or the next steps never mention --with-upgrade-notice"
R5="$WORK/all-agents"
if [ -f "$R5/$W" ]; then
  ok "--with-upgrade-notice installs $W"
  ! q -E 'contents: write|pull-requests: write' "$R5/$W" && ! q -E 'git clone|curl |wget ' "$R5/$W" \
    && ok "it cannot push or open a pull request, and fetches no code: it lists tag names" \
    || bad "the notice workflow asks for write access to code, or downloads something"
  ( cd "$R5" && ./scripts/check-ci-lint-coverage.sh > "$WORK/notice-cov.log" 2>&1 ) \
    && ok "the CI-coverage gate passes beside it" || bad "the CI-coverage gate fails with the notice workflow installed"
  # The step that decides, run as the workflow would run it, against the test kit.
  "$KIT_DIR/scripts/python.sh" -B - "$R5/$W" > "$WORK/compare.sh" <<'PY'
import re, sys
text = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r"- name: Compare the record with the kit's releases\n(?:.*\n)*?\s+run: \|\n((?:(?: {10}.*)?\n)+)", text)
sys.stdout.write("".join(l[10:] if l.strip() else "\n" for l in m.group(1).splitlines(True)) if m else "exit 99\n")
PY
  notice() { ( cd "$1" && KIT_REPOSITORY="$K" GITHUB_OUTPUT="$WORK/gh-out" bash -e "$WORK/compare.sh" >/dev/null 2>&1 ); echo "$?:$(tr '\n' ' ' < "$WORK/gh-out")"; }
  : > "$WORK/gh-out"; r="$(notice "$WORK/unrecorded")"
  case "$r" in 0:*"newer=9.1.0"*) ok "its compare step finds release 9.1.0 for a repository that records 9.0.0" ;;
    *) bad "the compare step on a 9.0.0 record gave: $r" ;; esac
  : > "$WORK/gh-out"; r="$(notice "$WORK/first-claude")"
  case "$r" in 0:*"newer=9."*) bad "the compare step reports a newer release for a repository that records the newest: $r" ;;
    0:*) ok "control — and nothing for one that records 9.1.0" ;; *) bad "the compare step failed on an up-to-date record: $r" ;; esac
  mv "$R5/$RECORD" "$WORK/set-aside-2"; : > "$WORK/gh-out"; r="$(notice "$R5")"
  case "$r" in 0:*"newer="*) bad "the compare step reports a release for a repository with no record: $r" ;;
    0:*) ok "and nothing where there is no record to compare" ;; *) bad "the compare step failed without a record: $r" ;; esac
  # The step that writes the issue, with a stand-in for gh that answers
  # `issue list --jq` as GitHub would on the given list, and logs the rest.
  "$KIT_DIR/scripts/python.sh" -B - "$R5/$W" > "$WORK/issue.sh" <<'PY2'
import re, sys
text = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r"- name: Open or update the issue\n(?:.*\n)*?\s+run: \|\n((?:(?: {10}.*)?\n)+)", text)
sys.stdout.write("".join(l[10:] if l.strip() else "\n" for l in m.group(1).splitlines(True)) if m else "exit 99\n")
PY2
  mkdir -p "$WORK/fakebin"
  cat > "$WORK/fakebin/gh" <<'GH'
#!/usr/bin/env bash
echo "gh $*" >> "$GH_LOG"
if [ "$1 $2" = "issue list" ]; then
  while [ $# -gt 0 ]; do [ "$1" = --jq ] && { printf '%s' "$GH_ISSUES" | jq -r "$2"; exit; }; shift; done
fi
exit 0
GH
  chmod +x "$WORK/fakebin/gh"
  issue_step() { # $1 = the open issues, as GitHub's JSON list
    : > "$WORK/gh.log"
    ( cd "$R5" && PATH="$WORK/fakebin:$PATH" GH_LOG="$WORK/gh.log" GH_ISSUES="$1" NOTICE_LABEL=kit-upgrade \
        RECORDED=9.0.0 NEWER=9.1.0 KIT_REPOSITORY="$K" bash -e "$WORK/issue.sh" >/dev/null 2>&1 ); echo "$?"
  }
  if command -v jq >/dev/null 2>&1; then
    rc="$(issue_step '[]')"
    [ "$rc" -eq 0 ] && q '^gh issue create ' "$WORK/gh.log" && ! q '^gh issue comment' "$WORK/gh.log" \
      && ok "with no open notice issue, the step opens one" \
      || bad "with no open notice issue the step exited $rc and ran: $(grep '^gh issue \(create\|comment\)' "$WORK/gh.log" | tr '\n' ' ')"
    rc="$(issue_step '[{"number":7,"title":"Starter kit 9.0.5 is available (this repository records 9.0.0)"}]')"
    [ "$rc" -eq 0 ] && q '^gh issue comment 7 ' "$WORK/gh.log" && ! q '^gh issue create' "$WORK/gh.log" \
      && ok "control — with one open for an older release, it comments there and opens no second" \
      || bad "with an open notice issue the step exited $rc and ran: $(grep '^gh issue \(create\|comment\)' "$WORK/gh.log" | tr '\n' ' ')"
  else
    echo "  skip — no jq on this machine: the issue step is not exercised here"
  fi
else
  bad "--with-upgrade-notice did not install $W"
fi

echo ""; echo "=== $pass passed, $fail failed ==="
[ "$VERBOSE" -eq 1 ] && echo "scratch repos kept in $WORK"
[ "$fail" -eq 0 ] || exit 1
