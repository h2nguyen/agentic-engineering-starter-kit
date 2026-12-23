#!/usr/bin/env bash
# ACCEPTANCE TEST for typed-link resolution — the gate under the workspace graph.
#
# The contract this proves:
#
#   A typed link that names an artifact which does not exist fails the lint
#   target, naming the citing file and line. Renaming or deleting a cited
#   artifact fails the same way, and names every file that cites it.
#
# It starts with a CONTROL: the gates that existed before this one — drift,
# identifiers, knowledge-base shape — must all PASS on a link to nothing. That
# is the defect, reproduced. If a later change makes one of them catch it, the
# control stops measuring anything and says so, because a test that cannot fail
# proves nothing.
#
# The scratch repository is synthesized, so the test is the same whether it
# runs from the kit or from a repository the kit was installed into.
#
# Usage: test-graph-links.sh          # all scenarios
#        test-graph-links.sh -v       # keep the scratch repos, show gate output
set -uo pipefail

VERBOSE=0
[ "${1:-}" = "-v" ] && VERBOSE=1

KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PY="$KIT_DIR/scripts/python.sh"   # Python under whatever name this machine gives it
SCRIPTS="$KIT_DIR/scripts"
WORK="$(mktemp -d)"
trap '[ "$VERBOSE" -eq 1 ] || rm -rf "$WORK"' EXIT

pass=0
fail=0
ok()   { printf '  ok   — %s\n' "$1"; pass=$((pass + 1)); }
bad()  { printf '  FAIL — %s\n' "$1"; fail=$((fail + 1)); }
show() { [ "$VERBOSE" -eq 1 ] && printf '%s\n' "$1" | sed 's/^/         /'; return 0; }

# $1 = repo dir, $2 = where this layout keeps its rules
scaffold() {
  local repo="$1" rules="$2" f
  mkdir -p "$repo"
  git -C "$repo" init -q -b main
  git -C "$repo" config user.email "test@example.invalid"
  git -C "$repo" config user.name  "graph-acceptance-test"
  git -C "$repo" config commit.gpgsign false
  git -C "$repo" config core.hooksPath .git/hooks   # not the developer's own hooks
  mkdir -p "$repo/scripts" "$repo/$rules" "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.d" \
           "$repo/docs/adr" "$repo/changelog.d"
  for f in python.sh registry_tool.py graph_tool.py check-kb-shape.sh check-registry-drift.sh \
           check-registry-ids.sh check-graph-links.sh; do
    [ -f "$SCRIPTS/$f" ] && cp "$SCRIPTS/$f" "$repo/scripts/$f" && chmod +x "$repo/scripts/$f"
  done

  cat > "$repo/registries.json" <<'EOF'
{
  "id_scheme": "slug",
  "id_width": 3,
  "rule_pointer": "the shared-registries rule file",
  "registries": [
    {
      "name": "debugging-kb",
      "kind": "entries",
      "id_prefix": "ISSUE",
      "fragments": "docs/DEBUGGING-KNOWLEDGE-BASE.d",
      "output": "docs/DEBUGGING-KNOWLEDGE-BASE.md",
      "required_fields": ["Symptom", "Investigation Trail", "Root Cause", "Fix", "Prevention", "Debug Shortcut"]
    },
    {
      "name": "adr",
      "kind": "documents",
      "id_prefix": "ADR",
      "fragments": "docs/adr",
      "required_headings": ["Status", "Context", "Decision", "Consequences"]
    }
  ]
}
EOF

  cat > "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.md" <<'EOF'
# Debugging Knowledge Base

<!-- BEGIN GENERATED: debugging-kb -->

<!-- END GENERATED: debugging-kb -->
EOF

  printf '# Testing Rules\n\nThe failing test comes first.\n' > "$repo/$rules/testing.md"
  # The copied gates cite the two rules they enforce, as they do once installed.
  printf '# Documentation Rules\n' > "$repo/$rules/documentation.md"
  printf '# Shared Append-Only Registry Rules\n' > "$repo/$rules/shared-registries.md"

  cat > "$repo/scripts/check-tests.sh" <<'EOF'
#!/usr/bin/env bash
# Enforces: RULE:testing § The Rule — every module has a test file.
echo "OK: tests present"
EOF
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
  git -C "$repo" add -A && git -C "$repo" commit -q -m "seed"
}

# $1 = repo, $2 = slug, $3 = the value of the entry's Related line
write_entry() {
  cat > "$1/docs/DEBUGGING-KNOWLEDGE-BASE.d/2026-11-14-$2.md" <<EOF
# Entry $2

**Symptom:** The suite passes locally and fails in CI.

**Investigation Trail:** Compared the two environments.

**Root Cause:** A fixture depended on wall-clock time.

**Fix:** Froze the clock in the fixture.

**Prevention:** The testing rule now forbids wall-clock time in fixtures.

**Debug Shortcut:** grep the fixtures for "now(".

**Related:** $3
EOF
  ( cd "$1" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
}

older_gates() { # the three gates that predate this one
  ( cd "$1" && ./scripts/check-registry-drift.sh >/dev/null 2>&1 \
            && ./scripts/check-registry-ids.sh   >/dev/null 2>&1 \
            && ./scripts/check-kb-shape.sh       >/dev/null 2>&1 )
}

graph_gate() { ( cd "$1" && ./scripts/check-graph-links.sh 2>&1 ); }

# ---------------------------------------------------------------------------
# CONTROL — a link to nothing passes everything that existed before.
# ---------------------------------------------------------------------------
control_dangling_link_is_silent() {
  local repo="$WORK/control"
  scaffold "$repo" .claude/rules
  rm -f "$repo/scripts/check-graph-links.sh" "$repo/scripts/graph_tool.py"
  write_entry "$repo" flaky-fixture "RULE:does-not-exist, SCRIPT:check-nothing.sh"
  if older_gates "$repo"; then
    ok "control: a link to a rule and a script that do not exist passes drift, identifiers and KB shape (defect reproduced)"
  else
    bad "control: an older gate now rejects the dangling link — this test no longer measures anything"
  fi
}

# ---------------------------------------------------------------------------
# THE CONTRACT
# ---------------------------------------------------------------------------
contract_dangling_link_is_loud() {
  local repo="$WORK/dangling" out
  scaffold "$repo" .claude/rules
  write_entry "$repo" flaky-fixture "RULE:does-not-exist"
  out="$(graph_gate "$repo")" && { bad "a link to a rule that does not exist passed the gate"; show "$out"; return; }
  ok "a link to a rule that does not exist fails the gate"
  case "$out" in
    *"docs/DEBUGGING-KNOWLEDGE-BASE.d/2026-11-14-flaky-fixture.md:15"*"RULE:does-not-exist"*)
      ok "the failure names the citing file, the line and the token" ;;
    *) bad "the failure does not name file:line and token"; show "$out" ;;
  esac

  write_entry "$repo" flaky-fixture "RULE:testing"
  out="$(graph_gate "$repo")" && ok "pointing the link at a rule that exists turns the gate green" \
    || { bad "a resolvable link was rejected"; show "$out"; }
}

contract_rename_names_every_citer() {
  local repo="$WORK/rename" out
  scaffold "$repo" .claude/rules
  mkdir -p "$repo/.claude/agents"
  cat > "$repo/.claude/agents/test-engineer.md" <<'EOF'
---
name: test-engineer
description: Reviews test changes.
tools: Read, Grep, Glob, Bash
model: sonnet
---

You review tests.

**Enforces:** RULE:testing

**Hands off to:** HUMAN — any finding marked BLOCKER
EOF
  write_entry "$repo" flaky-fixture "RULE:testing"
  out="$(graph_gate "$repo")" || { bad "the starting state should be green"; show "$out"; return; }

  # What an agent reads BEFORE the rename: the same reverse index the gate uses.
  out="$( cd "$repo" && "$PY" scripts/graph_tool.py impact RULE:testing 2>&1 )"
  case "$out" in
    *"scripts/check-tests.sh:2"*) ;; *) bad "impact does not list the enforcing script"; show "$out" ;;
  esac
  case "$out" in
    *".claude/agents/test-engineer.md:10"*"2026-11-14-flaky-fixture.md:15"*|*"2026-11-14-flaky-fixture.md:15"*".claude/agents/test-engineer.md:10"*)
      ok "impact lists the script, the agent and the entry that cite the rule, each with file:line" ;;
    *) bad "impact does not list every citer"; show "$out" ;;
  esac

  git -C "$repo" mv .claude/rules/testing.md .claude/rules/test-conventions.md
  out="$(graph_gate "$repo")" && { bad "renaming a cited rule passed the gate"; show "$out"; return; }
  local named=0
  for citer in "scripts/check-tests.sh:2" ".claude/agents/test-engineer.md:10" "2026-11-14-flaky-fixture.md:15"; do
    case "$out" in *"$citer"*) named=$((named + 1)) ;; esac
  done
  [ "$named" -eq 3 ] && ok "renaming a cited rule fails the gate and names all three citers" \
    || { bad "the rename named $named of 3 citers"; show "$out"; }
  case "$out" in
    *"test-conventions"*) ok "and it suggests the name the rule now has" ;;
    *) bad "no suggestion for the renamed rule"; show "$out" ;;
  esac
}

contract_handoff_is_typed() {
  local repo="$WORK/handoff" out
  scaffold "$repo" .claude/rules
  mkdir -p "$repo/.claude/skills/release" "$repo/.claude/agents"
  printf -- '---\nname: reviewer\ndescription: Reviews.\n---\n\nYou review.\n' > "$repo/.claude/agents/reviewer.md"
  cat > "$repo/.claude/skills/release/SKILL.md" <<'EOF'
---
name: release
description: Cuts a release.
---

# Release

**Hands off to:** AGENT:reviewer, SCRIPT:check-tests.sh, HUMAN — before the tag is pushed
EOF
  out="$(graph_gate "$repo")" && ok "a skill hands off to an agent, a script and a human gate" \
    || { bad "a well-formed hand-off was rejected"; show "$out"; }

  printf '\n**Hands off to:** RULE:testing\n' >> "$repo/.claude/skills/release/SKILL.md"
  out="$(graph_gate "$repo")" && { bad "a hand-off to a document passed the gate"; show "$out"; return; }
  ok "a hand-off to a rule is rejected — a document does not run next"
}

contract_examples_are_not_edges() {
  local repo="$WORK/examples" out
  scaffold "$repo" .claude/rules
  cat >> "$repo/.claude/rules/testing.md" <<'EOF'

An entry cites this rule on its Related line, for example:

```markdown
**Related:** RULE:<slug>, ISSUE-042
```

Inline, the same thing looks like `**Related:** RULE:not-a-link`.
EOF
  mkdir -p "$repo/.claude/skills/_template"
  printf '# <Skill>\n\n**Related:** RULE:<rule this implements>\n' > "$repo/.claude/skills/_template/SKILL.md"
  printf '#!/bin/bash\n# Enforces: RULE:<domain> — <rule name>\n' > "$repo/scripts/check-convention.sh.template"
  out="$(graph_gate "$repo")" && ok "fenced examples, inline mentions and underscore/.template scaffolding are not edges" \
    || { bad "an example or a template was read as a link"; show "$out"; }
}

contract_layout_without_claude() {
  local repo="$WORK/agents-layout" out
  scaffold "$repo" docs/agent-rules
  write_entry "$repo" flaky-fixture "RULE:testing"
  out="$(graph_gate "$repo")" && ok "the same links resolve where rules live in docs/agent-rules/" \
    || { bad "links did not resolve in the AGENTS.md layout"; show "$out"; }
}

contract_immutable_citer_is_allowlisted() {
  # An accepted decision record is immutable, so when the rule it cites is
  # retired the link cannot be repaired by editing the record. The escape is a
  # written pair with a reason — and it is never silent.
  local repo="$WORK/allowlist" out
  scaffold "$repo" .claude/rules
  cat > "$repo/docs/adr/2026-11-14-test-policy.md" <<'EOF'
# Test policy

## Status

Accepted

## Context

Fixtures were flaky.

## Decision

We will freeze the clock.

## Consequences

Fewer flakes.

**Related:** RULE:testing
EOF
  git -C "$repo" rm -q .claude/rules/testing.md
  rm -f "$repo/scripts/check-tests.sh"
  out="$(graph_gate "$repo")" && { bad "a record citing a retired rule passed the gate"; show "$out"; return; }

  printf 'docs/adr/2026-11-14-test-policy.md RULE:testing\n' > "$repo/.graph-link-allowlist"
  out="$(graph_gate "$repo")" && { bad "an allowlist entry without a reason was accepted"; show "$out"; }
  printf 'docs/adr/2026-11-14-test-policy.md RULE:testing  # accepted record; the rule was retired in 2026-11\n' > "$repo/.graph-link-allowlist"
  out="$(graph_gate "$repo")"
  if [ $? -eq 0 ]; then
    case "$out" in
      *note:*"RULE:testing"*) ok "an immutable record's link to a retired rule passes once allowlisted with a reason, and says so" ;;
      *) bad "the sanctioned exception was silent"; show "$out" ;;
    esac
  else
    bad "an allowlisted pair with a reason was rejected"; show "$out"
  fi

  printf '# Testing Rules\n' > "$repo/.claude/rules/testing.md"
  out="$(graph_gate "$repo")" && { bad "a stale allowlist entry was tolerated"; show "$out"; return; }
  ok "an allowlist entry for a link that resolves again is reported as stale"
}

# ---------------------------------------------------------------------------
# The shape gate reads the assembled knowledge base: entries, and not what only
# looks like one.
# ---------------------------------------------------------------------------
shape_gate() { ( cd "$1" && ./scripts/check-kb-shape.sh 2>&1 ); }

contract_shape_gate_reads_entries() {
  local repo="$WORK/shape" out entry
  scaffold "$repo" .claude/rules
  entry="$repo/docs/DEBUGGING-KNOWLEDGE-BASE.d/2026-11-14-flaky-fixture.md"

  write_entry "$repo" flaky-fixture ""
  out="$(shape_gate "$repo")" && ok "a Related line with nothing on it is nothing, in any bash" \
    || { bad "an empty Related line failed the shape gate"; show "$out"; }

  write_entry "$repo" flaky-fixture "RULE:testing"
  # Two shapes that open no block, or close one, in another way: three backticks
  # around words in one line, and a block that opens on a list item's own line.
  # shellcheck disable=SC2016
  sed 's/^\*\*Symptom:\*\*.*/**Symptom:** the log says\
```npm ERR! code ELIFECYCLE```\
\
1. ```bash\
   npm test\
   ```\
/' "$entry" > "$repo/entry.new" && mv "$repo/entry.new" "$entry"
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
  grep -q 'ELIFECYCLE' "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.md" || bad "control: the sample did not reach the knowledge base"
  out="$(shape_gate "$repo")" && ok "backticks around words in one line, and a block that opens in a list, hide no field" \
    || { bad "a code sample in the Symptom hides the fields below it"; show "$out"; }

  write_entry "$repo" flaky-fixture "RULE:testing"
  # A '## ' line in a sample, a longer fence around a shorter one, tildes.
  # shellcheck disable=SC2016
  printf '\n```markdown\n## Heading in the sample\n\n**Related:** the token goes here\n```\n\n````text\n```\n## Another\n````\n\n~~~\n## Third\n~~~\n' >> "$entry"
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
  out="$(shape_gate "$repo")" && ok "in an entry's code block a '## ' line is no entry heading, and a Related line no list of tokens" \
    || { bad "a '## ' or a Related line in an entry's code block failed the shape gate"; show "$out"; }

  { printf '# Debugging Knowledge Base\n\n## How to use this file\n\nSearch it first.\n'
    sed 1d "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.md"; } > "$repo/kb.new"
  mv "$repo/kb.new" "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.md"
  out="$(shape_gate "$repo")" && ok "the project's own section above the entries is left alone" \
    || { bad "the project's own section above the entries failed the shape gate"; show "$out"; }

  write_entry "$repo" flaky-fixture "RULE:testing"
  out="$(shape_gate "$repo")"
  case "$out" in *NOTE:*) bad "an entry inside the region was called outside"; show "$out" ;; *) ok "control: an entry inside the region raises no note" ;; esac
  { cat "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.md"
    printf '\n'; sed 's/^# .*/## ISSUE-2026-11-20-by-hand: Added at the end of the file/' "$entry"; } > "$repo/kb.new"
  mv "$repo/kb.new" "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.md"
  out="$(shape_gate "$repo")"
  case "$out" in
    *"NOTE: docs/DEBUGGING-KNOWLEDGE-BASE.md:"*"outside the generated region"*) ok "an entry written by hand at the end of the file is noted, with its line" ;;
    *) bad "an entry written by hand at the end of the file goes unnoticed"; show "$out" ;;
  esac

  # shellcheck disable=SC2016
  { printf '# Debugging Knowledge Base\n\nSearch it with ```grep -rn```, like this:\n\n```grep -rn ELIFECYCLE docs/```\n'
    sed 1d "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.md"; } > "$repo/kb.new"
  mv "$repo/kb.new" "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.md"
  printf '\n## Not an entry\n' >> "$entry"
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
  out="$(shape_gate "$repo")" && { bad "a malformed heading among the entries passed"; show "$out"; } \
    || ok "control: a malformed heading among the entries still fails"

  write_entry "$repo" flaky-fixture "RULE:testing"
  # shellcheck disable=SC2016
  printf '\n```\nnever closed\n' >> "$entry"
  printf '# Later one\n\n**Symptom:** only this field.\n' > "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.d/2026-11-15-later.md"
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
  out="$(shape_gate "$repo")" && { bad "an entry below an unclosed code block was not checked"; show "$out"; } \
    || ok "control: an entry below a code block that is never closed is still checked"
}

# A block read too long hides what stands below it: here a broken Related line and
# a heading that is no entry, each in plain sight.
contract_shape_gate_ends_a_block_where_it_ends() {
  local repo="$WORK/blocks" kb entry out
  scaffold "$repo" .claude/rules
  kb="$repo/docs/DEBUGGING-KNOWLEDGE-BASE.md"; entry="$repo/docs/DEBUGGING-KNOWLEDGE-BASE.d/2026-11-14-flaky-fixture.md"
  hides() { # $1 = what the case is; $2 = the Symptom's lines
    write_entry "$repo" flaky-fixture "not a token"
    awk -v s="$2" '/^\*\*Symptom:/ { print "**Symptom:** the log says\n" s "\n"; next } { print }' "$entry" > "$repo/entry.new"
    mv "$repo/entry.new" "$entry"
    ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
    out="$(shape_gate "$repo")" && { bad "$1 hides the broken Related line below it"; show "$out"; } || ok "$1 hides nothing below it"
  }
  # shellcheck disable=SC2016
  hides "a line that begins and ends with backticks" '```npm ERR! code ELIFECYCLE```'
  # shellcheck disable=SC2016
  hides "a block with a line such as \`\`\`bash in it" '```text\none\n```bash\ntwo\n```'
  write_entry "$repo" flaky-fixture "RULE:testing"
  # shellcheck disable=SC2016
  { printf '# Debugging Knowledge Base\n\n```\nnever closed\n\n'; sed 1d "$kb" | awk '{ print } /BEGIN GENERATED: / { print "\n## Not an entry" }'; } > "$repo/kb.new"
  mv "$repo/kb.new" "$kb"
  out="$(shape_gate "$repo")" && { bad "a block never closed in the introduction hides a heading in the region"; show "$out"; } \
    || ok "a block never closed in the introduction hides nothing in the region"
}

# A knowledge base often shows its own format above the entries. `adopt` leaves
# such a sample where it is, and this gate then asked for the sample's fields.
contract_shape_gate_leaves_samples_alone() {
  local repo="$WORK/sample" kb out
  scaffold "$repo" .claude/rules
  write_entry "$repo" flaky-fixture "RULE:testing"
  kb="$repo/docs/DEBUGGING-KNOWLEDGE-BASE.md"
  # shellcheck disable=SC2016
  { printf '# Debugging Knowledge Base\n\nWrite an entry like this:\n\n```markdown\n## ISSUE-000: Title\n\n**Symptom:** What you saw.\n```\n\n'
    printf '<!--\n## ISSUE-001: Another\n\n**Related:** the rule it led to\n-->\n'
    printf '1. Or this:\n\t<!--\n## ISSUE-002: A third\n-->\n'
    sed 1d "$kb"; } > "$repo/kb.new"; mv "$repo/kb.new" "$kb"
  out="$(shape_gate "$repo")" && [[ "$out" != *NOTE:* ]] \
    && ok "a sample entry above the region, in a code block or a comment, is no entry" \
    || { bad "a sample entry above the region is checked like an entry"; show "$out"; }
  printf '\n## ISSUE-2026-11-20-by-hand: Typed below the region\n\n**Symptom:** only this field.\n' >> "$kb"
  out="$(shape_gate "$repo")" && { bad "an entry typed outside the region passed without its fields"; show "$out"; } \
    || ok "control: an entry typed outside the region still needs its fields"
}

# The other gates read a file with a byte-order mark, and name a slip in it.
# This one ended with a bare "Error 1" in both cases.
contract_shape_gate_reads_registries_json() {
  local repo="$WORK/config" out
  scaffold "$repo" .claude/rules
  write_entry "$repo" flaky-fixture "RULE:testing"
  { printf '\357\273\277'; cat "$repo/registries.json"; } > "$repo/r.new"; mv "$repo/r.new" "$repo/registries.json"
  out="$(shape_gate "$repo")" && ok "a registries.json with a byte-order mark is read" \
    || { bad "a byte-order mark in registries.json stopped the shape gate"; show "$out"; }
  echo ',' >> "$repo/registries.json"
  out="$(shape_gate "$repo")" && { bad "a registries.json that is not JSON passed"; show "$out"; } \
    || { case "$out" in *"FAIL: registries.json"*) ok "one that is not JSON fails, and is named" ;; *) bad "the shape gate fails and does not say why: '$out'" ;; esac; }
}

# The README says: to go without a file, delete it. Lint asked for this one again at each step.
contract_shape_gate_without_a_knowledge_base() {
  local repo="$WORK/no-kb" out
  scaffold "$repo" .claude/rules
  rm "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.md"
  out="$(shape_gate "$repo")" && { bad "a declared knowledge base is not there, and the gate passed"; show "$out"; } \
    || ok "control: a declared knowledge base that is not there fails"
  printf '{"registries": []}\n' > "$repo/registries.json"
  out="$(shape_gate "$repo")" && [[ "$out" == "SKIP: registries.json declares no knowledge base"* ]] \
    && ok "with none declared and none there, the gate says that it has nothing to check" \
    || { bad "a project without a knowledge base fails the gate"; show "$out"; }
  ( cd "$repo" && ./scripts/check-kb-shape.sh docs/other.md >/dev/null 2>&1 ) && bad "a file named on the command line is not there, and the gate passed" \
    || ok "control: a file named on the command line has to be there"
  printf '# KB\n\n## ISSUE-1: Too short\n' > "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.md"
  shape_gate "$repo" >/dev/null && bad "a knowledge base that nobody declared is no longer checked" \
    || ok "control: a knowledge base that is there is checked, declared or not"
  rm "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.md" "$repo/registries.json"
  shape_gate "$repo" >/dev/null && bad "without a registries.json, a missing knowledge base passed" \
    || ok "control: without a registries.json the file at the default path has to be there"
}

# Two numbered entries that both landed are cited by one number. Rule, skill and
# registry gate say: record the pair. The shape gate has to know it as well.
contract_shape_gate_knows_recorded_pairs() {
  local repo="$WORK/pair" kb out
  scaffold "$repo" .claude/rules
  kb="$repo/docs/DEBUGGING-KNOWLEDGE-BASE.d"
  sed 's/"name": "debugging-kb",/"name": "debugging-kb", "id_scheme": "numeric",/' "$repo/registries.json" > "$repo/r.new"
  mv "$repo/r.new" "$repo/registries.json"
  write_entry "$repo" one "RULE:testing"
  mv "$kb/2026-11-14-one.md" "$kb/001-one.md"
  sed 's/^# .*/# Entry two/' "$kb/001-one.md" > "$kb/001-two.md"
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )

  out="$(shape_gate "$repo")" && { bad "two entries with one number passed, and nobody recorded them"; show "$out"; } \
    || ok "control: two entries with one number fail while nobody has recorded them"
  case "$out" in
    *".registry-id-duplicate-allowlist"*) ok "the message says what to do where both have landed" ;;
    *) bad "the message forbids the only change left, where both have landed"; show "$out" ;;
  esac

  printf '# Sanctioned pairs\n\n%s %s  # both cited in released code\n' \
    docs/DEBUGGING-KNOWLEDGE-BASE.d/001-one.md docs/DEBUGGING-KNOWLEDGE-BASE.d/001-two.md \
    > "$repo/.registry-id-duplicate-allowlist"
  out="$( cd "$repo" && ./scripts/check-registry-ids.sh 2>&1 )" && ok "control: the registry gate accepts the recorded pair" \
    || { bad "the registry gate rejected a recorded pair"; show "$out"; }
  out="$(shape_gate "$repo")" && ok "a recorded pair passes the shape gate too" \
    || { bad "the shape gate rejects a pair the registry gate accepts"; show "$out"; }

  { cat "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.md"
    printf '\n'; sed 's/^# .*/## ISSUE-001: A third one, typed by hand/' "$kb/001-one.md"; } > "$repo/kb.new"
  mv "$repo/kb.new" "$repo/docs/DEBUGGING-KNOWLEDGE-BASE.md"
  out="$(shape_gate "$repo")" && { bad "a third entry joined a recorded pair, and the shape gate passed it"; show "$out"; } \
    || ok "control: a third entry with the number of a recorded pair fails"

  sed 's/^# .*/# Entry three/' "$kb/001-one.md" > "$kb/001-three.md"
  ( cd "$repo" && "$PY" scripts/registry_tool.py generate >/dev/null 2>&1 )
  out="$(shape_gate "$repo")" && { bad "a third fragment joined a recorded pair, and the shape gate passed it"; show "$out"; } \
    || ok "control: a third fragment with that number fails too"
}

echo "=== control: what the older gates let through (this MUST reproduce the defect) ==="
control_dangling_link_is_silent

echo ""
echo "=== contract: typed links resolve, or the gate says where they do not ==="
if [ ! -f "$SCRIPTS/graph_tool.py" ] || [ ! -f "$SCRIPTS/check-graph-links.sh" ]; then
  bad "graph_tool.py / check-graph-links.sh not found in $SCRIPTS — the mechanism does not exist yet"
else
  contract_dangling_link_is_loud
  contract_rename_names_every_citer
  contract_handoff_is_typed
  contract_examples_are_not_edges
  contract_layout_without_claude
  contract_immutable_citer_is_allowlisted
fi

echo ""
echo "=== contract: the shape gate reads entries ==="
contract_shape_gate_reads_entries
contract_shape_gate_ends_a_block_where_it_ends
contract_shape_gate_leaves_samples_alone
contract_shape_gate_reads_registries_json
contract_shape_gate_without_a_knowledge_base
contract_shape_gate_knows_recorded_pairs

echo ""
echo "=== $pass passed, $fail failed ==="
[ "$VERBOSE" -eq 1 ] && echo "scratch repos kept in $WORK"
[ "$fail" -eq 0 ] || exit 1
