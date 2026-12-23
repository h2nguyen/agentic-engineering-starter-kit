#!/usr/bin/env bash
# ACCEPTANCE TEST for the shared append-only registry pattern.
#
# The contract this proves:
#
#   Two branches each add a registry entry, and BOTH merge with
#   zero conflicts and zero duplicate identifiers.
#
# It runs each scenario twice — once against the CONTROL shape (one shared
# file, fixed anchors, allocated numbers) and once against the FRAGMENT shape.
# The control case must fail, because a test that cannot fail proves nothing:
# if a future refactor makes the control merge cleanly, the test itself has
# stopped measuring anything and says so.
#
# Usage: test-parallel-merge.sh          # all scenarios
#        test-parallel-merge.sh -v       # keep the scratch repos and show diffs
set -uo pipefail
unset MAKEFLAGS MFLAGS MAKELEVEL   # of the make that runs this suite: the make it starts would answer differently

VERBOSE=0
[ "${1:-}" = "-v" ] && VERBOSE=1

KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PY="$KIT_DIR/scripts/python.sh"   # Python under whatever name this machine gives it
TOOL="$KIT_DIR/scripts/registry_tool.py"
WORK="$(mktemp -d)"
trap '[ "$VERBOSE" -eq 1 ] || rm -rf "$WORK"' EXIT

pass=0
fail=0

# `sed -i` is not portable, and the failure is silent. GNU sed takes no argument
# after -i; BSD/macOS sed REQUIRES one, so `sed -i 's/x/y/' file` there reads the
# script as the backup suffix and the file path as the script:
#     sed: 1: "/var/folders/…": invalid command code f
# Writing through a temp file avoids -i altogether, behaves identically on both,
# and — unlike `-i.bak` — leaves no backup file that a fragment directory would
# then pick up as an entry.
sed_i() { # $1 = sed script, $2… = files
  local script="$1"; shift
  local f
  for f in "$@"; do
    if sed "$script" "$f" > "$f.sedtmp"; then
      mv "$f.sedtmp" "$f"
    else
      rm -f "$f.sedtmp"
      return 1
    fi
  done
}

ok()   { printf '  ok   — %s\n' "$1"; pass=$((pass + 1)); }
bad()  { printf '  FAIL — %s\n' "$1"; fail=$((fail + 1)); }

git_init() { # $1 = repo dir
  mkdir -p "$1"
  git -C "$1" init -q -b main
  git -C "$1" config user.email "test@example.invalid"
  git -C "$1" config user.name  "registry-acceptance-test"
  git -C "$1" config commit.gpgsign false
  # Not the developer's own settings: diff3 and zdiff3 merge the entries whole,
  # CRLF hides the anchors from the edits below, and a hook can refuse a commit.
  git -C "$1" config merge.conflictStyle merge
  git -C "$1" config core.autocrlf false
  git -C "$1" config core.hooksPath .git/hooks
}

commit_all() { # $1 = repo, $2 = message
  git -C "$1" add -A
  git -C "$1" commit -q -m "$2"
}

# Merges branch-b into branch-a's repo and reports "clean" or "conflict".
merge_result() { # $1 = repo, $2 = branch
  if git -C "$1" merge --no-edit -q "$2" >/dev/null 2>&1; then
    echo clean
  else
    echo conflict
    git -C "$1" merge --abort >/dev/null 2>&1 || true
  fi
}

# ---------------------------------------------------------------------------
# CONTROL — the shape this pattern replaces: one shared file, fixed anchors,
# numbers allocated by hand. Both hazards are reproduced here on purpose.
# ---------------------------------------------------------------------------
control_kb() {
  local repo="$WORK/control-kb"
  git_init "$repo"
  mkdir -p "$repo/docs"
  cat > "$repo/docs/KB.md" <<'EOF'
# Debugging Knowledge Base

## ISSUE-001: First recorded entry

**Symptom:** Something observable.
EOF
  commit_all "$repo" "seed"

  git -C "$repo" checkout -q -b branch-a
  cat >> "$repo/docs/KB.md" <<'EOF'

## ISSUE-002: Entry written by the first branch

**Symptom:** Something observable.
EOF
  commit_all "$repo" "kb: entry from branch-a"

  git -C "$repo" checkout -q main
  git -C "$repo" checkout -q -b branch-b
  cat >> "$repo/docs/KB.md" <<'EOF'

## ISSUE-002: Entry written by the second branch

**Symptom:** Something observable.
EOF
  commit_all "$repo" "kb: entry from branch-b"

  git -C "$repo" checkout -q branch-a
  local result; result="$(merge_result "$repo" branch-b)"
  if [ "$result" = "conflict" ]; then
    ok "control: shared-file KB conflicts on concurrent entries (defect reproduced)"
  else
    bad "control: shared-file KB merged cleanly — the test no longer measures anything"
  fi
}

control_kb_union() {
  # The union-merge stopgap, without a uniqueness gate: the conflict is gone
  # and BOTH branches' ISSUE-002 survive, silently. This is the downgrade the
  # pattern's documentation warns about.
  local repo="$WORK/control-union"
  git_init "$repo"
  mkdir -p "$repo/docs"
  printf 'docs/KB.md merge=union\n' > "$repo/.gitattributes"
  cat > "$repo/docs/KB.md" <<'EOF'
# Debugging Knowledge Base

## ISSUE-001: First recorded entry
EOF
  commit_all "$repo" "seed"

  git -C "$repo" checkout -q -b branch-a
  printf '\n## ISSUE-002: Entry written by the first branch\n' >> "$repo/docs/KB.md"
  commit_all "$repo" "kb: entry from branch-a"

  git -C "$repo" checkout -q main
  git -C "$repo" checkout -q -b branch-b
  printf '\n## ISSUE-002: Entry written by the second branch\n' >> "$repo/docs/KB.md"
  commit_all "$repo" "kb: entry from branch-b"

  git -C "$repo" checkout -q branch-a
  local result; result="$(merge_result "$repo" branch-b)"
  local dups; dups="$(grep -c '^## ISSUE-002:' "$repo/docs/KB.md" 2>/dev/null || echo 0)"
  if [ "$result" = "clean" ] && [ "$dups" -gt 1 ]; then
    ok "control: union merge hides a duplicate ID (silent collision reproduced)"
  else
    bad "control: union merge did not produce the documented silent collision (merge=$result dups=$dups)"
  fi
}

control_changelog() {
  local repo="$WORK/control-changelog"
  git_init "$repo"
  cat > "$repo/CHANGELOG.md" <<'EOF'
# Changelog

## [Unreleased]

### Added

### Changed

### Fixed
EOF
  commit_all "$repo" "seed"

  git -C "$repo" checkout -q -b branch-a
  perl -0pi -e 's/### Added\n/### Added\n\n- First branch adds an endpoint.\n/' "$repo/CHANGELOG.md"
  commit_all "$repo" "changelog: bullet from branch-a"

  git -C "$repo" checkout -q main
  git -C "$repo" checkout -q -b branch-b
  perl -0pi -e 's/### Added\n/### Added\n\n- Second branch adds a setting.\n/' "$repo/CHANGELOG.md"
  commit_all "$repo" "changelog: bullet from branch-b"

  git -C "$repo" checkout -q branch-a
  local result; result="$(merge_result "$repo" branch-b)"
  if [ "$result" = "conflict" ]; then
    ok "control: fixed-anchor CHANGELOG conflicts on concurrent bullets (defect reproduced)"
  else
    bad "control: fixed-anchor CHANGELOG merged cleanly — the test no longer measures anything"
  fi
}

# ---------------------------------------------------------------------------
# THE CONTRACT — the same scenarios against the fragment shape.
# ---------------------------------------------------------------------------
# The scratch repository is SYNTHESIZED rather than copied from whatever
# repository this test happens to live in. That keeps it identical whether it
# runs from the kit or from a repo the kit was installed into — and it keeps the
# assertions meaningful, since counting bullets only works against a changelog
# whose starting contents the test controls.
scaffold_fragment_repo() { # $1 = repo dir, $2 = id_scheme
  local repo="$1" scheme="$2"
  git_init "$repo"
  mkdir -p "$repo/scripts" "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.d" "$repo/docs/adr"
  mkdir -p "$repo/changelog.d"
  cp "$TOOL" "$repo/scripts/registry_tool.py"

  cat > "$repo/registries.json" <<EOF
{
  "id_scheme": "$scheme",
  "id_width": 3,
  "regen_command": "make registry-generate",
  "rule_pointer": "the shared-registries rule file",
  "registries": [
    {
      "name": "debugging-kb",
      "kind": "entries",
      "id_prefix": "ISSUE",
      "fragments": "docs/DEBUGGING-KNOWLEDGE-BASE.d",
      "output": "docs/DEBUGGING-KNOWLEDGE-BASE.md",
      "required_fields": ["Symptom", "Root Cause", "Fix"]
    },
    {
      "name": "changelog",
      "kind": "changelog",
      "fragments": "changelog.d",
      "output": "CHANGELOG.md",
      "categories": ["Added", "Changed", "Deprecated", "Removed", "Fixed", "Security"]
    },
    {
      "name": "adr",
      "kind": "documents",
      "id_prefix": "ADR",
      "fragments": "docs/adr"
    }
  ]
}
EOF

  # Union merge on the generated artifacts is load-bearing here: without it the
  # two branches' regenerated files conflict, which is noise rather than signal.
  # The drift check at the end of each scenario is what keeps union honest.
  cat > "$repo/.gitattributes" <<'EOF'
CHANGELOG.md                        merge=union
docs/DEBUGGING-KNOWLEDGE-BASE.md    merge=union
changelog.d/**                      -merge
docs/DEBUGGING-KNOWLEDGE-BASE.d/**  -merge
EOF

  cat > "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.md" <<'EOF'
# Debugging Knowledge Base

<!-- BEGIN GENERATED: debugging-kb -->

<!-- END GENERATED: debugging-kb -->
EOF

  cat > "$repo/CHANGELOG.md" <<'EOF'
# Changelog

## [Unreleased]

<!-- BEGIN GENERATED: changelog -->

<!-- END GENERATED: changelog -->
EOF

  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
  commit_all "$repo" "seed: registry scaffolding"
}

# Adds an entry on its own branch, in a way that mimics two people working in
# parallel: each branches from the same commit and never sees the other's work.
add_on_branch() { # $1 = repo, $2 = branch, $3... = registry_tool args
  local repo="$1" branch="$2"; shift 2
  git -C "$repo" checkout -q main
  git -C "$repo" checkout -q -b "$branch"
  ( cd "$repo" && "$PY" scripts/registry_tool.py "$@" >/dev/null 2>&1 )
  # Fill the template placeholders so the shape gate sees real content. This
  # must NOT swallow its own errors: when the substitution silently no-ops the
  # placeholders survive, the identifier gate rejects them exactly as designed,
  # and the resulting FAILs read as defects in the mechanism under test.
  local frag
  while IFS= read -r frag; do
    sed_i 's/<fill in>/Recorded by the acceptance test./g' "$frag"
  done < <(find "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.d" -name '*.md' ! -name '_*' 2>/dev/null)
  while IFS= read -r frag; do
    sed_i 's/^- <what an operator.*/- Recorded by the acceptance test./' "$frag"
  done < <(find "$repo/changelog.d" -maxdepth 1 -name '*.md' ! -name 'README*')
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
  commit_all "$repo" "registry: entry from $branch"
}

contract_kb() { # $1 = id_scheme
  local scheme="$1" repo="$WORK/fragment-kb-$1"
  scaffold_fragment_repo "$repo" "$scheme"

  add_on_branch "$repo" branch-a new --registry debugging-kb \
      --title "Cache warms before the config is loaded" --date 2026-08-29
  add_on_branch "$repo" branch-b new --registry debugging-kb \
      --title "Retry loop swallows the timeout error" --date 2026-08-29

  git -C "$repo" checkout -q branch-a
  local result; result="$(merge_result "$repo" branch-b)"
  if [ "$result" = "clean" ]; then
    ok "[$scheme] two branches add KB entries and merge with zero conflicts"
  else
    bad "[$scheme] KB entries conflicted on merge"
    [ "$VERBOSE" -eq 1 ] && git -C "$repo" diff
    return
  fi

  # Regenerating after the merge must pick up both entries and stay clean.
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
  local entries; entries="$(grep -c '^## ISSUE-' "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.md" || echo 0)"
  if [ "$entries" -eq 2 ]; then
    ok "[$scheme] both entries survive the merge (no silent loss)"
  else
    bad "[$scheme] expected 2 entries after merge, found $entries"
  fi

  # The two schemes make different promises here, and the difference IS the
  # argument for the default. Slug identifiers come from the author, so the
  # merged tree is clean and the gate has nothing to say. Numeric identifiers
  # come from an allocator that saw only its own branch, so both branches were
  # handed the same number and merged cleanly with it — the conflict is gone
  # but the collision is not, and the gate is the only thing standing between
  # that duplicate and the first rule or decision record that cites it.
  local gate="pass"
  ( cd "$repo" && "$PY" scripts/registry_tool.py check >/dev/null 2>&1 ) || gate="fail"
  if [ "$scheme" = "slug" ]; then
    if [ "$gate" = "pass" ]; then
      ok "[slug] identifiers are unique by construction — nothing for the gate to catch"
    else
      bad "[slug] the gate rejected a merge that should have been collision-free"
      [ "$VERBOSE" -eq 1 ] && ( cd "$repo" && "$PY" scripts/registry_tool.py check )
    fi
  else
    if [ "$gate" = "fail" ]; then
      ok "[numeric] the collision the allocator caused is caught by the gate"
    else
      bad "[numeric] duplicate identifier reached the merged tree undetected"
    fi
  fi

  # The generated artifact must match its fragments exactly — a merge that
  # silently corrupted the generated region has to be loud, not tolerated.
  if ( cd "$repo" && "$PY" scripts/registry_tool.py generate --check >/dev/null 2>&1 ); then
    ok "[$scheme] generated knowledge base is drift-free after the merge"
  else
    bad "[$scheme] drift check failed after the merge"
  fi
}

contract_no_round_trip_after_merge() {
  # "Stable for parallel developers" is only true if a clean merge is also a
  # GREEN merge. Union merge keeps both branches' generated blocks but not in
  # canonical order or spacing, so a byte-equality drift check would fail on
  # every concurrent pair and demand a regenerate commit each time. The check
  # therefore compares what the artifact SAYS. Entries here have distinct
  # bodies, as real ones do; the boundary where union merge stops being safe
  # is pinned separately below.
  local repo="$WORK/no-round-trip"
  scaffold_fragment_repo "$repo" slug
  add_on_branch "$repo" branch-a new --registry debugging-kb \
      --title "Zulu entry sorts last" --date 2026-08-29
  sed_i 's/^\*\*Symptom:\*\* .*/**Symptom:** Stale config is served for thirty seconds after a deploy./; s/^\*\*Fix:\*\* .*/**Fix:** Warm the cache after the config has loaded, not before./' \
      "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.d/2026-08-29-zulu-entry-sorts-last.md"
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 ); commit_all "$repo" "a: real body"
  add_on_branch "$repo" branch-b new --registry debugging-kb \
      --title "Alpha entry sorts first" --date 2026-08-29
  sed_i 's/^\*\*Symptom:\*\* .*/**Symptom:** A request hangs instead of failing fast on timeout./; s/^\*\*Fix:\*\* .*/**Fix:** Propagate the timeout error out of the retry loop./' \
      "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.d/2026-08-29-alpha-entry-sorts-first.md"
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 ); commit_all "$repo" "b: real body"
  add_on_branch "$repo" branch-c new --registry changelog --category added \
      --title "Zulu change" --date 2026-08-29
  cat > "$repo/changelog.d/2026-08-29-zulu-change.md" <<'EOF'
# Zulu change

## Added

- The zulu endpoint.

## Fixed

- The zulu leak.
EOF
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 ); commit_all "$repo" "c: two categories"
  add_on_branch "$repo" branch-d new --registry changelog --category added \
      --title "Alpha change" --date 2026-08-29
  cat > "$repo/changelog.d/2026-08-29-alpha-change.md" <<'EOF'
# Alpha change

## Added

- The alpha endpoint.

## Fixed

- The alpha leak.
EOF
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 ); commit_all "$repo" "d: two categories"

  git -C "$repo" checkout -q branch-a
  for b in branch-b branch-c branch-d; do
    [ "$(merge_result "$repo" $b)" = "clean" ] || { bad "[no-round-trip] merging $b conflicted"; return; }
  done

  # Deliberately NO regenerate. This is what CI sees on the merge commit.
  if ( cd "$repo" && "$PY" scripts/registry_tool.py generate --check >/dev/null 2>&1 ); then
    ok "[no-round-trip] four concurrent branches (KB + two-category changelog) merge GREEN with no regenerate commit"
  else
    bad "[no-round-trip] a clean merge still needs a follow-up regenerate commit before CI passes"
    [ "$VERBOSE" -eq 1 ] && ( cd "$repo" && "$PY" scripts/registry_tool.py generate --check )
  fi
  local misfiled; misfiled="$(awk '/### Fixed/{f=1} f && /endpoint\./' "$repo/CHANGELOG.md" | wc -l)"
  if [ "$misfiled" -eq 0 ]; then
    ok "[no-round-trip] no changelog bullet was filed under the wrong category by the merge"
  else
    bad "[no-round-trip] $misfiled bullet(s) misfiled under ### Fixed by the union merge"
  fi

  # A real corruption must still be caught: hand-edit an entry body.
  sed_i 's/thirty seconds/thirty minutes/' "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.md"
  if ( cd "$repo" && "$PY" scripts/registry_tool.py generate --check >/dev/null 2>&1 ); then
    bad "[no-round-trip] a hand-edited entry body passed the drift check"
  else
    ok "[no-round-trip] a hand-edited entry body is still rejected"
  fi
}

contract_union_boundary_is_loud() {
  # Where union merge stops being safe: two concurrent entries that share two
  # or more CONSECUTIVE identical lines get interleaved by git's conflict
  # refinement. That cannot be prevented by a merge attribute. What the
  # design guarantees instead is that it is never SILENT: the semantic drift
  # check rejects the interleaved artifact, and a regenerate restores it.
  # (The `check` gate also refuses unfilled template placeholders, which is
  # the common way two entries end up with identical adjacent lines.)
  local repo="$WORK/union-boundary"
  scaffold_fragment_repo "$repo" slug
  for b in a b; do
    git -C "$repo" checkout -q main; git -C "$repo" checkout -q -b "branch-$b"
    mkdir -p "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.d"   # git drops the dir once it is empty on main
    cat > "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.d/2026-08-29-entry-$b.md" <<EOF
# Entry $b

**Symptom:** Unique to $b.

**Root Cause:** Identical boilerplate line one.

**Fix:** Identical boilerplate line two.
EOF
    ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 ); commit_all "$repo" "$b"
  done
  git -C "$repo" checkout -q branch-a
  [ "$(merge_result "$repo" branch-b)" = "clean" ] || { bad "[union-boundary] unexpected conflict"; return; }
  if ( cd "$repo" && "$PY" scripts/registry_tool.py generate --check >/dev/null 2>&1 ); then
    bad "[union-boundary] an interleaved artifact passed the drift check (SILENT corruption)"
  else
    ok "[union-boundary] entries sharing 2+ identical consecutive lines: merge clean, drift check LOUD"
  fi
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 \
      && "$PY" scripts/registry_tool.py generate --check >/dev/null 2>&1 ) \
    && ok "[union-boundary] one regenerate restores a drift-free artifact with both entries" \
    || bad "[union-boundary] regenerate did not recover"
}

contract_changelog() {
  local repo="$WORK/fragment-changelog"
  scaffold_fragment_repo "$repo" slug

  # Each branch writes ONE fragment covering its whole change, and both put a
  # bullet under the same category. The paths are still disjoint, so the same
  # category is no longer a shared anchor the way a heading in one file was.
  add_on_branch "$repo" branch-a new --registry changelog --category added \
      --title "Export endpoint for the account ledger" --date 2026-08-29
  add_on_branch "$repo" branch-b new --registry changelog --category added \
      --title "Configurable retry budget per integration" --date 2026-08-29

  git -C "$repo" checkout -q branch-a
  local result; result="$(merge_result "$repo" branch-b)"
  if [ "$result" = "clean" ]; then
    ok "[changelog] two branches add bullets to the SAME category with zero conflicts"
  else
    bad "[changelog] same-category bullets conflicted on merge"
    return
  fi

  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
  local bullets; bullets="$(grep -c '^- ' "$repo/CHANGELOG.md" || echo 0)"
  if [ "$bullets" -eq 2 ]; then
    ok "[changelog] both bullets survive the merge (no silent loss)"
  else
    bad "[changelog] expected 2 bullets after merge, found $bullets"
  fi
}

contract_one_fragment_many_categories() {
  # The reason this layout replaced one-file-per-bullet: a change that touches
  # several categories is ONE unit of work, and reads as one file rather than
  # three near-empty ones.
  local repo="$WORK/fragment-multi"
  scaffold_fragment_repo "$repo" slug

  git -C "$repo" checkout -q -b branch-multi
  ( cd "$repo" && "$PY" scripts/registry_tool.py new --registry changelog \
      --category added --title "Ledger export" --date 2026-08-29 >/dev/null 2>&1 )
  cat > "$repo/changelog.d/2026-08-29-ledger-export.md" <<'EOF'
# Ledger export

## Added

- Export endpoint for the account ledger.

## Fixed

- Retry loop no longer swallows the timeout error.
EOF
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
  commit_all "$repo" "changelog: one fragment, two categories"

  local added fixed files
  added="$(grep -c 'Export endpoint' "$repo/CHANGELOG.md" || true)"
  fixed="$(grep -c 'swallows the timeout' "$repo/CHANGELOG.md" || true)"
  files="$(find "$repo/changelog.d" -maxdepth 1 -name '*.md' ! -name 'README*' | wc -l)"
  if [ "$added" -eq 1 ] && [ "$fixed" -eq 1 ] && [ "$files" -eq 1 ]; then
    ok "[changelog] one fragment feeds two categories (1 file, not 2)"
  else
    bad "[changelog] multi-category fragment wrong (added=$added fixed=$fixed files=$files)"
  fi
}

contract_append_vs_release() {
  # The hazard union merge cannot handle: one branch releases (promoting the
  # whole Unreleased block into a version section) while another appends to it.
  local repo="$WORK/fragment-release"
  scaffold_fragment_repo "$repo" slug

  add_on_branch "$repo" branch-append new --registry changelog --category fixed \
      --title "Timeout is no longer swallowed by the retry loop" --date 2026-08-29

  git -C "$repo" checkout -q main
  git -C "$repo" checkout -q -b branch-release
  ( cd "$repo" && "$PY" scripts/registry_tool.py new --registry changelog \
      --category added --title "Initial public interface" --date 2026-08-20 >/dev/null 2>&1
    sed_i 's/^- <what an operator.*/- Initial public interface./' \
      changelog.d/2026-08-20-initial-public-interface.md
    "$PY" scripts/registry_tool.py release --registry changelog \
      --version 1.0.0 --date 2026-08-28 >/dev/null )
  commit_all "$repo" "release: 1.0.0"

  local result; result="$(merge_result "$repo" branch-append)"
  if [ "$result" = "clean" ]; then
    ok "[release] a release promotion and a concurrent bullet merge with zero conflicts"
  else
    bad "[release] release promotion conflicted with a concurrent bullet"
    return
  fi

  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
  # The appended bullet must land in Unreleased, and the released section must
  # keep its own bullet. Losing either is the silent-loss failure mode.
  local unreleased released
  unreleased="$(awk '/^## \[Unreleased\]/{f=1;next} /^## \[/{f=0} f' "$repo/CHANGELOG.md" | grep -c '^- ' || true)"
  released="$(awk '/^## \[1\.0\.0\]/{f=1;next} /^## \[/{f=0} f' "$repo/CHANGELOG.md" | grep -c '^- ' || true)"
  if [ "$unreleased" -eq 1 ] && [ "$released" -eq 1 ]; then
    ok "[release] the concurrent bullet lands in Unreleased; the released section is intact"
  else
    bad "[release] bullet placement wrong after merge (unreleased=$unreleased released=$released)"
    [ "$VERBOSE" -eq 1 ] && cat "$repo/CHANGELOG.md"
  fi
}

contract_append_vs_release_populated() { # $1 = category the parallel branch adds to
  # The same race with a NON-EMPTY [Unreleased] at the fork point — the usual
  # case. Git aligns the old region's lines with the new release section, so
  # the parallel bullet merges cleanly INTO the released version (and, for a
  # category below the base's, an END marker with it). The next generate puts
  # the bullet under [Unreleased] too and the region is right again; the copy
  # in the immutable section is what nothing used to see. It must be loud.
  local category="$1" repo="$WORK/fragment-release-populated-$1"
  scaffold_fragment_repo "$repo" slug
  printf '# Base\n\n## Fixed\n\n- Base fix, already on main.\n' > "$repo/changelog.d/2026-08-20-base.md"
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
  commit_all "$repo" "changelog: a pending bullet on main"

  add_on_branch "$repo" branch-append new --registry changelog --category "$category" \
      --title "Parallel change" --date 2026-08-29

  git -C "$repo" checkout -q main
  git -C "$repo" checkout -q -b branch-release
  ( cd "$repo" && "$PY" scripts/registry_tool.py release --registry changelog \
      --version 1.0.0 --date 2026-08-28 >/dev/null )
  commit_all "$repo" "release: 1.0.0"

  local result; result="$(merge_result "$repo" branch-append)"
  if [ "$result" != "clean" ]; then
    ok "[release/$category] a populated [Unreleased] and a release conflicted — loud, nothing hidden"
    return
  fi
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
  local copies
  copies="$(awk '/^## \[1\.0\.0\]/{f=1;next} /^## \[/{f=0} f' "$repo/CHANGELOG.md" | grep -c 'Recorded by the acceptance test' || true)"
  if ( cd "$repo" && "$PY" scripts/registry_tool.py generate --check >/dev/null 2>&1 ); then
    if [ "$copies" -eq 0 ]; then
      ok "[release/$category] the parallel bullet stayed out of the released section"
    else
      bad "[release/$category] the parallel bullet sits in [1.0.0] and the drift check is green"
      [ "$VERBOSE" -eq 1 ] && cat "$repo/CHANGELOG.md"
    fi
  else
    ok "[release/$category] a bullet merged into the released section fails the drift check"
  fi
}

contract_triage_keeps_released_sections() { # $1 = merge | rebase | into-main | release-branch
  # Without union merge — another file name, a .gitattributes that lacks the
  # line — a changelog conflicts, and the conflict-triage skill says what to
  # type. The generator rebuilds its own region only: started from the side
  # that predates a release, the release is gone and every gate is green.
  local how="$1" repo="$WORK/triage-$1" skill="$KIT_DIR/skills/registry-conflict-triage/SKILL.md"
  [ -f "$skill" ] || return 0   # an installed project keeps its skills elsewhere, and may edit them
  scaffold_fragment_repo "$repo" slug
  grep -v '^CHANGELOG.md' "$repo/.gitattributes" > "$repo/.gitattributes.new"; mv "$repo/.gitattributes.new" "$repo/.gitattributes"
  printf 'registry-generate:\n\t@"%s" scripts/registry_tool.py generate\n' "$PY" > "$repo/Makefile"
  commit_all "$repo" "no union merge for the changelog"
  bullet() { mkdir -p "$repo/changelog.d"; printf '# %s\n\n## Added\n\n- %s\n' "$1" "$1" > "$repo/changelog.d/2026-08-2$2.md"
             ( cd "$repo" && make -s registry-generate >/dev/null 2>&1 ); commit_all "$repo" "$1"; }
  release() { ( cd "$repo" && "$PY" scripts/registry_tool.py release --registry changelog --version 1.0.0 --date 2026-08-28 >/dev/null )
              commit_all "$repo" "release 1.0.0"; }
  if [ "$how" = release-branch ]; then
    bullet "First" 1-first; git -C "$repo" branch other
  else
    git -C "$repo" branch other; bullet "First" 1-first; release
  fi
  bullet "On the default branch" 2-main
  git -C "$repo" checkout -q other
  bullet "On the branch" 3-branch
  [ "$how" != release-branch ] || release
  case "$how" in
    merge)  git -C "$repo" merge -q --no-edit main ;;
    rebase) git -C "$repo" rebase -q main ;;
    *)      git -C "$repo" checkout -q main; git -C "$repo" merge -q --no-edit other ;;
  esac >/dev/null 2>&1
  git -C "$repo" diff --name-only --diff-filter=U | grep -x CHANGELOG.md >/dev/null \
    || { bad "[triage/$how] the changelog did not conflict — the test no longer measures anything"; return; }

  # The commands as the skill prints them, with the side its comments choose.
  local block side=--ours
  block="$(awk '/^## Phase 2/{p=1} p && /^```$/{exit} f{print} p && /^```bash$/{f=1}' "$skill")"
  [ "$( cd "$repo" && git show :3:CHANGELOG.md | grep -c '^## \[' )" -gt "$( cd "$repo" && git show :2:CHANGELOG.md | grep -c '^## \[' )" ] && side=--theirs
  ( cd "$repo" && printf '%s\n' "$block" | sed "s/^git checkout --ours CHANGELOG.md  *#.*/git checkout $side CHANGELOG.md/" | bash ) >/dev/null 2>&1

  if grep -q '^## \[1\.0\.0\]' "$repo/CHANGELOG.md" && ! grep -q '^<<<<<<<' "$repo/CHANGELOG.md" \
     && ( cd "$repo" && "$PY" scripts/registry_tool.py generate --check >/dev/null 2>&1 ); then
    ok "[triage/$how] the skill's commands leave the released section and a drift-free region"
  else
    bad "[triage/$how] following the conflict-triage skill lost the [1.0.0] section"
    [ "$VERBOSE" -eq 1 ] && cat "$repo/CHANGELOG.md"
  fi
}

contract_adr_numbers() { # $1 = id_scheme
  # Decision records are already one file per decision, so the FILE never
  # conflicts under either scheme. What differs is the identifier: the numeric
  # scheme allocates by scanning the local checkout, so two branches open at
  # once are handed the same number and merge cleanly with it. That is the
  # silent collision, and catching it is the gate's entire job. The slug scheme
  # has nothing to catch, which is why it is the default.
  local scheme="$1" repo="$WORK/fragment-adr-$1"
  scaffold_fragment_repo "$repo" "$scheme"

  add_on_branch "$repo" branch-a new --registry adr \
      --title "Adopt an outbox for integration events" --date 2026-08-29
  add_on_branch "$repo" branch-b new --registry adr \
      --title "Pin the runtime image by digest" --date 2026-08-29

  git -C "$repo" checkout -q branch-a
  local result; result="$(merge_result "$repo" branch-b)"
  if [ "$result" = "clean" ]; then
    ok "[adr/$scheme] two concurrent decision records merge with zero conflicts"
  else
    bad "[adr/$scheme] concurrent decision records conflicted on merge"
    return
  fi

  local gate="pass"
  ( cd "$repo" && "$PY" scripts/registry_tool.py check --registry adr >/dev/null 2>&1 ) || gate="fail"

  if [ "$scheme" = "numeric" ]; then
    if [ "$gate" = "fail" ]; then
      ok "[adr/numeric] the collision the allocator caused is caught by the gate"
    else
      bad "[adr/numeric] duplicate number reached the merged tree undetected"
    fi
  else
    if [ "$gate" = "pass" ]; then
      ok "[adr/slug] no collision to catch — identifiers are unique by construction"
    else
      bad "[adr/slug] the gate rejected a merge that should have been collision-free"
      [ "$VERBOSE" -eq 1 ] && ( cd "$repo" && "$PY" scripts/registry_tool.py check --registry adr )
    fi
  fi
}

contract_gate_catches_duplicates() {
  # Prove the gate is not vacuous: hand-plant a duplicate ID and require a
  # non-zero exit. A gate that never fires is worse than no gate.
  local repo="$WORK/fragment-gate"
  scaffold_fragment_repo "$repo" numeric
  local d="$repo/docs/DEBUGGING-KNOWLEDGE-BASE.d"
  printf '# One title\n\n**Symptom:** a\n' > "$d/007-one-title.md"
  printf '# Another title\n\n**Symptom:** b\n' > "$d/007-another-title.md"
  if ( cd "$repo" && "$PY" scripts/registry_tool.py check >/dev/null 2>&1 ); then
    bad "[gate] duplicate numeric IDs passed the uniqueness check"
  else
    ok "[gate] duplicate numeric IDs are rejected"
  fi

  # A digit-count variant must not walk past the shape assertion.
  rm -f "$d/007-another-title.md"
  printf '# Padded variant\n\n**Symptom:** c\n' > "$d/0007-padded-variant.md"
  if ( cd "$repo" && "$PY" scripts/registry_tool.py check >/dev/null 2>&1 ); then
    bad "[gate] a wrong-width identifier passed the shape assertion"
  else
    ok "[gate] wrong-width identifiers are rejected before uniqueness is tested"
  fi
}

# A hosting platform decides by itself whether a pull request can be merged, and
# GitHub does so without merge=union. info/attributes outranks .gitattributes, in
# every git there is, so this is what such a platform sees.
platform_result() { # $1 = repo, $2 = branch to merge into the one checked out
  local result
  echo '* merge=text' > "$1/.git/info/attributes"
  result="$(merge_result "$1" "$2")"
  rm -f "$1/.git/info/attributes"
  echo "$result"
}

pull_request() { # $1 = repo, $2 = branch, $3 = what its changelog entry says
  git -C "$1" checkout -q main
  git -C "$1" checkout -q -b "$2"
  mkdir -p "$1/changelog.d"   # git keeps no empty directory
  printf '# %s\n\n## Added\n\n- %s.\n' "$3" "$3" > "$1/changelog.d/2026-08-29-$2.md"
  ( cd "$1" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
  commit_all "$1" "changelog: $3"
}

contract_platform_without_union() {
  local repo="$WORK/platform" result
  scaffold_fragment_repo "$repo" slug
  pull_request "$repo" branch-a "First branch adds an endpoint"
  pull_request "$repo" branch-b "Second branch adds a setting"
  git -C "$repo" checkout -q main
  [ "$(platform_result "$repo" branch-a)" = clean ] || bad "[platform] the first pull request does not merge"
  if [ "$(platform_result "$repo" branch-b)" = conflict ]; then
    ok "control: without merge=union the second pull request conflicts in the assembled file"
  else
    bad "control: the second pull request merges without merge=union — the test no longer measures anything"
  fi

  # What the triage skill tells the branch to do.
  git -C "$repo" checkout -q branch-b
  result="$(merge_result "$repo" main)"
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
  git -C "$repo" add -A; git -C "$repo" commit -q --allow-empty -m "merge main"
  git -C "$repo" checkout -q main
  if [ "$result" = clean ] && [ "$(platform_result "$repo" branch-b)" = clean ]; then
    ok "[platform] merging the default branch into the branch first resolves it"
  else
    bad "[platform] the documented remedy does not resolve the conflict"
  fi
  [ "$(grep -c '^- .* branch adds' "$repo/CHANGELOG.md")" = 2 ] \
    && ( cd "$repo" && "$PY" scripts/registry_tool.py generate --check >/dev/null 2>&1 ) \
    && ok "[platform] both entries arrive, and nothing has drifted" \
    || bad "[platform] an entry is missing after the remedy, or the file has drifted"
}

contract_changelog_assembled_at_release() {
  local repo="$WORK/at-release" out
  scaffold_fragment_repo "$repo" slug
  git -C "$repo" checkout -q main
  sed_i 's/"output": "CHANGELOG.md",/"output": "CHANGELOG.md", "assemble": "at-release",/' "$repo/registries.json"
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
  commit_all "$repo" "the changelog is assembled at the release"

  pull_request "$repo" branch-a "First branch adds an endpoint"
  pull_request "$repo" branch-b "Second branch adds a setting"
  if [ -z "$(git -C "$repo" diff --name-only main branch-b -- CHANGELOG.md)" ]; then
    ok "[at release] a pull request carries its fragment and leaves CHANGELOG.md alone"
  else
    bad "[at release] a pull request still changes CHANGELOG.md"
  fi
  git -C "$repo" checkout -q main
  if [ "$(platform_result "$repo" branch-a)" = clean ] && [ "$(platform_result "$repo" branch-b)" = clean ]; then
    ok "[at release] two pull requests merge without merge=union"
  else
    bad "[at release] two pull requests conflict without merge=union"
  fi
  if out="$( cd "$repo" && "$PY" scripts/registry_tool.py generate --check 2>&1 )"; then
    ok "[at release] entries that wait for the release are not drift"
  else
    bad "[at release] entries that wait for the release fail the drift check"; printf '%s\n' "$out" | head -20
  fi

  ( cd "$repo" && "$PY" scripts/registry_tool.py release --registry changelog --version 1.0.0 >/dev/null 2>&1 )
  if [ "$(sed -n '/^## \[1.0.0\]/,$p' "$repo/CHANGELOG.md" | grep -c '^- .* branch adds')" = 2 ] \
     && [ -z "$(find "$repo/changelog.d" -name '*.md' ! -name 'README*')" ] \
     && ( cd "$repo" && "$PY" scripts/registry_tool.py generate --check >/dev/null 2>&1 ); then
    ok "[at release] the release assembles both entries and consumes the fragments"
  else
    bad "[at release] the release did not assemble both entries"; sed -n 1,40p "$repo/CHANGELOG.md"
  fi
}

echo "=== control: the shape this pattern replaces (these MUST reproduce the defect) ==="
control_kb
control_kb_union
control_changelog

echo ""
echo "=== contract: fragments + generator ==="
if [ ! -f "$TOOL" ]; then
  bad "registry_tool.py not found at $TOOL — the mechanism does not exist yet"
else
  contract_kb slug
  contract_kb numeric
  contract_no_round_trip_after_merge
  contract_union_boundary_is_loud
  contract_changelog
  contract_one_fragment_many_categories
  contract_append_vs_release
  contract_append_vs_release_populated fixed
  contract_append_vs_release_populated security
  for how in merge rebase into-main release-branch; do contract_triage_keeps_released_sections "$how"; done
  contract_adr_numbers slug
  contract_adr_numbers numeric
  contract_gate_catches_duplicates
  contract_platform_without_union
  contract_changelog_assembled_at_release
fi

echo ""
echo "=== $pass passed, $fail failed ==="
[ "$VERBOSE" -eq 1 ] && echo "scratch repos kept in $WORK"
[ "$fail" -eq 0 ] || exit 1
