#!/usr/bin/env bash
# Enforces: RULE:documentation § Typed links — debugging-knowledge-base entry
# shape and typed-link syntax (the conventions in the KB file's header).
# Ready to run as shipped; wire into the umbrella lint target.
#
# This validates the ASSEMBLED file, which is what other tools and humans read.
# `registry_tool.py check` validates the fragments it is assembled from. Both
# are worth running: a repository that has not adopted the fragment layout yet
# still gets this one, and it is the check that notices when a merge has
# mangled the generated artifact into something unparseable.
#
# Usage: check-kb-shape.sh [kb-file]     default: docs/DEBUGGING-KNOWLEDGE-BASE.md
# Env:   KB_ID_PREFIX (default ISSUE)    KB_ID_WIDTH (default 3, numeric scheme)
#
# Checks:
#   1. Every '## ' heading is a well-formed entry heading
#   2. Identifiers use ONE scheme consistently across the file
#   3. Identifiers are unique (stable, never reused)
#   4. Every entry carries the six required fields
#   5. Every '**Related:**' line uses valid typed-link tokens
#
# Syntax only. Whether a token names something that EXISTS is the link gate's
# job (check-graph-links.sh), which reads the fragments rather than this file.
set -euo pipefail

# One source of truth. When registries.json declares the knowledge base, its
# output path, identifier prefix and digit width come from there — otherwise
# this gate and registry_tool.py disagree the moment a project changes the
# width, and one of them is wrong about the same file. Env vars and the
# defaults below apply only where no registry is declared.
_cfg=""
# Python under whatever name this machine gives it; the fallback is for a
# repository that copied this gate from a newer kit without the launcher.
_py="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/python.sh"; [ -x "$_py" ] || _py=python3
if [ -f registries.json ] && "$_py" -c 'pass' >/dev/null 2>&1; then
  _cfg="$("$_py" - <<'PY'
import json, sys
try:
    cfg = json.load(open("registries.json", encoding="utf-8-sig"))
except ValueError as exc:
    sys.exit(f"FAIL: registries.json — not valid JSON: {exc}")
kb = next((r for r in cfg.get("registries", []) if r.get("kind", "entries") == "entries" and r.get("output")), None)
adr = next((r for r in cfg.get("registries", []) if r.get("kind") == "documents"), None)
if kb:
    print(kb["output"], kb.get("id_prefix", "ISSUE"), kb.get("id_width", cfg.get("id_width", 3)),
          adr.get("id_prefix", "ADR") if adr else "ADR",
          adr.get("id_width", cfg.get("id_width", 3)) if adr else "3,4")
else:
    print("none")
PY
)"
fi
if [ "$_cfg" = none ]; then
  if [ $# -eq 0 ] && [ ! -e docs/DEBUGGING-KNOWLEDGE-BASE.md ]; then
    echo "SKIP: registries.json declares no knowledge base — nothing to check."
    exit 0
  fi
  _cfg=""
fi
if [ -n "$_cfg" ]; then
  set -- ${1:+"$1"}
  read -r _out _prefix _width _adr_prefix _adr_width <<< "$_cfg"
  KB="${1:-$_out}"; PREFIX="${KB_ID_PREFIX:-$_prefix}"; WIDTH="${KB_ID_WIDTH:-$_width}"
  ADR_PREFIX="$_adr_prefix"; ADR_WIDTH="$_adr_width"
else
  KB="${1:-docs/DEBUGGING-KNOWLEDGE-BASE.md}"
  PREFIX="${KB_ID_PREFIX:-ISSUE}"
  WIDTH="${KB_ID_WIDTH:-3}"
  # Without a declared decision-record registry the width of a cited ADR is
  # unknowable here; accept the two common widths and leave exactness to the
  # ADR registry's own gate.
  ADR_PREFIX="ADR"; ADR_WIDTH="3,4"
fi

if [ ! -f "$KB" ]; then
  echo "FAIL: knowledge base not found at $KB"
  exit 1
fi
fail=0

# Identifier grammars. The digit count is EXACT on purpose: a pattern of
# '[0-9]+' treats ISSUE-7, ISSUE-07 and ISSUE-007 as three different
# identifiers, so a width variant walks straight past the uniqueness test
# below and lands a duplicate that reads as unique. Shape is asserted first
# for the same reason — uniqueness over an unvalidated shape buys nothing.
SLUG_ID="${PREFIX}-[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9]+(-[a-z0-9]+)*"
NUM_ID="${PREFIX}-[0-9]{${WIDTH}}"
ANY_ID="(${SLUG_ID}|${NUM_ID})"

# What the checks read: the file, with a blank line in place of what only looks
# like the shape of an entry — a heading or a Related line in a code block; around
# the generated region, in the project's own text, also a heading, a comment, and an
# entry that stands there as a sample. Blanked, so line numbers stay true.
READ="$(mktemp)"; trap 'rm -f "$READ"' EXIT
awk -v entry="## ${PREFIX}-" -v kb="$KB" '
  NR == FNR { if (/BEGIN GENERATED: /) region = 1; next }
  { sub(/\r$/, "") }
  /BEGIN GENERATED: / { inside = 1; fence = ""; comment = 0 }
  /END GENERATED: / { inside = 0; fence = "" }
  { own = region && !inside }
  own && fence == "" && /^[ \t]*<!--/ && !/-->/ { comment = 1 }
  comment {
    if (/-->/) comment = 0
    if (/^(## |[*][*]Related:)/) print ""; else print
    next
  }
  index($0, entry) == 1 && !(own && fence != "") {
    if (own)
      printf "NOTE: %s:%d — this entry stands outside the generated region: no fragment holds it, and no link finds it. Move it to a file of its own.\n", kb, FNR > "/dev/stderr"
    fence = ""; print; next
  }
  { bare = $0; sub(/^(   |  | )/, "", bare) }
  fence != "" {
    if (index(bare, fence) == 1 && bare ~ /^(`+|~+)[ \t\r]*$/) fence = ""
    if (/^(## |[*][*]Related:)/) print ""; else print
    next
  }
  match(bare, /^(```+|~~~+)/) && substr(bare, RLENGTH + 1) !~ /`/ { fence = substr(bare, 1, RLENGTH); print; next }
  own && /^## / { print ""; next }
  { print }
' "$KB" "$KB" > "$READ"

# 1. Heading shape
while IFS=: read -r lineno rest; do
  if ! printf '%s' "$rest" | grep -qE "^## ${ANY_ID}: .+"; then
    echo "FAIL: $KB:$lineno — malformed entry heading: $rest"
    echo "      Expected '## ${PREFIX}-YYYY-MM-DD-<slug>: <title>'"
    echo "            or '## ${PREFIX}-$(printf '%0*d' "$WIDTH" 0 | tr '0' 'N'): <title>'"
    fail=1
  fi
done < <(grep -n '^## ' "$READ" || true)

# 2. One scheme per file. A file that mixes them has drifted: the two grammars
#    sort differently and cite differently, and readers stop being able to tell
#    at a glance whether an identifier is complete.
slug_count="$(grep -cE "^## ${SLUG_ID}: " "$READ" || true)"
num_count="$(grep -cE "^## ${NUM_ID}: " "$READ" || true)"
if [ "$slug_count" -gt 0 ] && [ "$num_count" -gt 0 ]; then
  echo "FAIL: $KB — mixes both identifier schemes ($slug_count slug, $num_count numeric)."
  echo "      Pick the one declared in registries.json; migrating existing"
  echo "      entries means leaving already-cited identifiers alone and"
  echo "      applying the new scheme only to new entries."
  fail=1
fi

# 3. Unique identifiers. Those of a pair on record may stand twice, and no more
#    often; which identifier two recorded files carry, the registry tool says.
pairs=""
if grep -q '^[^#[:space:]]' .registry-id-duplicate-allowlist 2>/dev/null; then
  pairs="$("$_py" "$(dirname "${BASH_SOURCE[0]}")/registry_tool.py" check 2>&1 \
    | sed -n 's/^note: \(.*\) is a sanctioned duplicate pair .*/\1/p' | tr '\n' ' ' || true)"
fi
dups="$(grep -oE "^## ${ANY_ID}" "$READ" | awk -v pairs="$pairs" '
  BEGIN { n = split(pairs, p, " "); for (i = 1; i <= n; i++) twice[p[i]] = 1 }
  { count[$2]++ }
  END { for (id in count) if (count[id] > ((id in twice) ? 2 : 1)) print "## " id }' | sort || true)"
if [ -n "$dups" ]; then
  echo "FAIL: $KB — duplicate entry identifiers (identifiers are stable and never reused):"
  printf '%s\n' "$dups"
  echo "      Rename the entry that is not yet on the default branch. Never"
  echo "      renumber one that is: it is a citation target. Where both are there"
  echo "      already, record their two files in .registry-id-duplicate-allowlist."
  fail=1
fi

# 4. Required fields per entry
awk -v kb="$KB" '
  function flush(   n, f, i) {
    if (id == "") return
    n = split("Symptom|Investigation Trail|Root Cause|Fix|Prevention|Debug Shortcut", f, "|")
    for (i = 1; i <= n; i++) {
      if (index(body, "**" f[i] ":**") == 0) {
        printf "FAIL: %s:%d — %s is missing required field **%s:**\n", kb, startline, id, f[i]
        bad = 1
      }
    }
  }
  /^## / { flush(); id = $2; sub(/:$/, "", id); startline = NR; body = ""; next }
  { body = body "\n" $0 }
  END { flush(); exit bad }
' "$READ" || fail=1

# 5. Related-line token syntax
TOKEN="(${SLUG_ID}|${NUM_ID}|${ADR_PREFIX}-[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9]+(-[a-z0-9]+)*|${ADR_PREFIX}-[0-9]{${ADR_WIDTH}}|(RULE|SKILL|AGENT|COMMAND|SCRIPT|DOC):[A-Za-z0-9._/-]+)"
while IFS=: read -r lineno rest; do
  tokens="$(printf '%s' "$rest" | sed -E 's/^\*\*Related:\*\* *//')"
  IFS=',' read -ra toks <<< "$tokens"
  for t in ${toks[@]+"${toks[@]}"}; do   # an empty line: no element, an error in bash 3.2 under set -u
    t="$(printf '%s' "$t" | sed -E 's/^ +| +$//g')"
    [ -z "$t" ] && continue
    if ! printf '%s' "$t" | grep -qE "^${TOKEN}$"; then
      echo "FAIL: $KB:$lineno — invalid Related token '$t'"
      echo "      Expected an entry or decision-record identifier, or RULE|SKILL|AGENT|COMMAND|SCRIPT|DOC:<slug>"
      fail=1
    fi
  done
done < <(grep -n '^\*\*Related:\*\*' "$READ" || true)

if [ "$fail" -ne 0 ]; then
  echo ""
  echo "Entries are authored as fragments; fix the fragment and regenerate:"
  echo "    make registry-generate"
  exit 1
fi
echo "OK: knowledge-base shape valid ($KB)"
