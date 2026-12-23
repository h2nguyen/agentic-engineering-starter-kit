#!/usr/bin/env bash
# ACCEPTANCE TEST for check-rule-budget.sh: what a session always loads has a
# ceiling per file and one for the sum.
#
# Repository-only, like the gate. Each case runs it in a throwaway repository
# that has nothing but files of a chosen length.
set -uo pipefail

GATE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/check-rule-budget.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
pass=0
fail=0
ok()  { printf '  ok   — %s\n' "$1"; pass=$((pass + 1)); }
bad() { printf '  FAIL — %s\n' "$1"; fail=$((fail + 1)); }

git init -q -b main "$WORK/r"
mkdir -p "$WORK/r/starter-kit/rules/reference"
file() { awk -v n="$2" 'BEGIN { for (i = 1; i <= n; i++) print "line " i }' > "$WORK/r/starter-kit/$1"; }
gate() { ( cd "$WORK/r" && "$GATE" "$@" ) 2>&1; }

file constitution.md.template 80
file rules/one.md 200
file rules/two.md 200
file rules/ours.md.template 20
file rules/_rule-template.md 900
file rules/reference/one.md 900

out="$(gate)"; rc=$?
if [ "$rc" -eq 0 ] && printf '%s\n' "$out" | grep -qF '4 always-loaded file(s)' && printf '%s\n' "$out" | grep -qF '500 of 700 together'; then
  ok "control: files within both ceilings pass; scaffolding and on-demand references are not counted"
else
  bad "control: rc=$rc — $out"
fi

file rules/two.md 251
out="$(gate)"; rc=$?
if [ "$rc" -ne 0 ] && printf '%s\n' "$out" | grep -qF 'starter-kit/rules/two.md:1 — 251 lines' && ! printf '%s\n' "$out" | grep -q 'together; they ship'; then
  ok "one file over its ceiling fails and is named"
else
  bad "one file over its ceiling: rc=$rc — $out"
fi

file rules/two.md 249
file rules/three.md 249
out="$(gate)"; rc=$?
if [ "$rc" -ne 0 ] && printf '%s\n' "$out" | grep -qF 'come to 798 lines together' && printf '%s\n' "$out" | grep -qF '249  starter-kit/rules/three.md'; then
  ok "files that each pass and are too long together fail, with the size of each"
else
  bad "too long together: rc=$rc — $out"
fi

echo ""
echo "=== $pass passed, $fail failed ==="
[ "$fail" -eq 0 ] || exit 1
