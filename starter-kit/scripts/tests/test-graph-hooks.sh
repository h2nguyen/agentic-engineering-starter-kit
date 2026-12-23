#!/usr/bin/env bash
# ACCEPTANCE TEST: on Claude Code the workspace graph reaches the agent without
# being asked for — after an edit, and when a turn ends.
#
# The contract:
#   1. after an edit to a file another artifact cites, the hook hands the agent
#      the citers; for every other file it says nothing at all;
#   2. each distinct thing is said once per session, not once per edit;
#   3. when a turn ends with a typed link that resolves to nothing, the hook
#      sends the failure back once — and never loops, never blocks twice;
#   4. a hook that cannot do its job is silent and exits 0: it adds context,
#      it is not a gate, and `make lint` is still the gate behind it;
#   5. it judges the checkout the edited file is in, and leaves nothing behind
#      in the repository;
#   6. that checkout must be the project or one of its worktrees: the graph
#      tool of any other repository is never run.
#
# The control case is the reason the hook exists: rewriting a cited rule leaves
# every gate green, because the link still resolves. Nothing told the editor
# which script and which reviewer now hold a rule that says something else.
#
# Runs from the kit only — it installs into scratch repositories.
#
# Usage: test-graph-hooks.sh [-v]
set -uo pipefail
unset MAKEFLAGS MFLAGS MAKELEVEL   # of the make that runs this suite: the make it starts would answer differently
VERBOSE=0; [ "${1:-}" = "-v" ] && VERBOSE=1
KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WORK="$(mktemp -d)"; trap '[ "$VERBOSE" -eq 1 ] || rm -rf "$WORK"' EXIT
pass=0; fail=0
ok()  { printf '  ok   — %s\n' "$1"; pass=$((pass + 1)); }
bad() { printf '  FAIL — %s\n' "$1"; fail=$((fail + 1)); }

BOOTSTRAP="$KIT_DIR/bootstrap.sh"
PY="$KIT_DIR/scripts/python.sh"   # Python under whatever name this machine gives it
if [ ! -f "$BOOTSTRAP" ]; then
  echo "SKIP: bootstrap.sh not found beside this test (only runs from the kit itself)"
  exit 0
fi

# The hook keeps its "already said" marks in the temporary directory. Give it
# one of its own, so a run neither reads nor leaves marks in the real one.
export TMPDIR="$WORK/tmp"; mkdir -p "$TMPDIR"
unset WORKSPACE_GRAPH_HOOK WORKSPACE_GRAPH_HOOK_DEBUG

fresh_repo() { # $1 = dir
  mkdir -p "$1"; git -C "$1" init -q -b main
  git -C "$1" config user.email t@example.invalid; git -C "$1" config user.name t
  git -C "$1" config commit.gpgsign false
}
field() { # $1 = JSON text, $2 = dotted path → the value, or nothing
  printf '%s' "$1" | "$PY" -c '
import json, sys
try:
    value = json.load(sys.stdin)
    for key in sys.argv[1].split("."):
        value = value[key]
    print(value)
except Exception:
    pass' "$2"
}
# The hook is run the way Claude Code runs it: the command string registered
# in settings.json, through `sh -c`, with $CLAUDE_PROJECT_DIR set. Calling the
# file directly would test a command nobody registered.
registered() { # $1 = event (PostToolUse|Stop) → the command settings.json registers for it
  "$PY" -c 'import json, sys; print(json.load(open(sys.argv[1]))["hooks"][sys.argv[2]][0]["hooks"][0]["command"])' \
    "$R/.claude/settings.json" "$1" 2>/dev/null
}
run_hook() { # $1 = registered command; the event JSON on stdin
  CLAUDE_PROJECT_DIR="$R" sh -c "$1"
}
post_edit() { # $1 = session, $2 = file → the hook output in $OUT, its status in $RC
  OUT="$(printf '{"session_id":"%s","cwd":"%s","hook_event_name":"PostToolUse","tool_name":"Edit","tool_input":{"file_path":"%s"}}' \
           "$1" "$(dirname "$2")" "$2" | run_hook "$ON_EDIT" 2>"$WORK/err")"; RC=$?
}
stop() { # $1 = session, $2 = cwd, $3 = stop_hook_active (true|false)
  OUT="$(printf '{"session_id":"%s","cwd":"%s","hook_event_name":"Stop","stop_hook_active":%s}' \
           "$1" "$2" "$3" | run_hook "$ON_STOP" 2>"$WORK/err")"; RC=$?
}

echo "=== install: the hook lands for Claude Code, registered, and for no other tool ==="
# A path with a space, on purpose: hook commands run through `sh -c`.
R="$WORK/my project"; fresh_repo "$R"
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/install.log" 2>&1 || { bad "bootstrap exited non-zero"; cat "$WORK/install.log"; }
HOOK="$R/.claude/hooks/workspace-graph.py"
[ -x "$HOOK" ] && ok "the hook is installed and executable" || bad "no executable .claude/hooks/workspace-graph.py"
"$PY" -c 'import json,sys; json.load(open(sys.argv[1]))' "$R/.claude/settings.json" 2>/dev/null \
  && ok "the installed settings.json is valid JSON" || bad "settings.json does not parse"
settings="$(cat "$R/.claude/settings.json" 2>/dev/null)"
case "$settings" in
  *'\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/workspace-graph.py post-edit'*'\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/workspace-graph.py stop'*)
    ok "settings.json registers it after an edit and at the end of a turn, with the project path quoted" ;;
  *) bad "settings.json does not register both hook events with a quoted project path" ;;
esac
ON_EDIT="$(registered PostToolUse)"; ON_STOP="$(registered Stop)"
# `python3` is not Python everywhere: on Windows it can be a Store alias, and
# the interpreter is `python` or `py`. A hook registered by a fixed name fails
# there, and a hook fails where nobody is looking.
case "$ON_EDIT$ON_STOP" in
  *python3*|*"python "*) bad "a hook command names the interpreter itself instead of going through scripts/python.sh" ;;
  *scripts/python.sh*scripts/python.sh*) ok "both hook commands start Python through scripts/python.sh, not by a fixed name" ;;
  *) bad "the hook commands do not go through scripts/python.sh: $ON_EDIT" ;;
esac
matcher="$("$PY" -c 'import json,sys; print(json.load(open(sys.argv[1]))["hooks"]["PostToolUse"][0]["matcher"])' "$R/.claude/settings.json" 2>/dev/null)"
case "$matcher" in *Edit*Write*) ok "the edit hook matches the Edit and Write tools" ;; *) bad "the edit hook's matcher is '$matcher'" ;; esac
for tool in agents cursor copilot; do
  O="$WORK/$tool"; fresh_repo "$O"; "$BOOTSTRAP" --tool "$tool" --target "$O" >/dev/null 2>&1
  [ ! -e "$O/.claude" ] && ok "$tool: nothing of the hook is installed (no .claude/ on that layout)" \
    || bad "$tool: the installer created .claude/ on a layout that does not use it"
done

# A rule, the script that enforces it and the incident behind it.
mkdir -p "$R/scripts"
printf '# Testing Rules\n\nTest files sit beside their source.\n' > "$R/.claude/rules/testing.md"
printf '#!/usr/bin/env bash\n# Enforces: RULE:testing — test files sit beside their source\nexit 0\n' > "$R/scripts/check-tests.sh"
chmod +x "$R/scripts/check-tests.sh"
mkdir -p "$R/src"; printf 'print("hello")\n' > "$R/src/app.py"
git -C "$R" add -A >/dev/null; git -C "$R" commit -q -m "install the kit; add a rule and its check" 2>/dev/null

echo "=== control: rewriting a cited rule leaves every gate green (this MUST reproduce the defect) ==="
printf '# Testing Rules\n\nTest files live under tests/, never beside their source.\n' > "$R/.claude/rules/testing.md"
if ( cd "$R" && ./scripts/check-graph-links.sh >/dev/null 2>&1 && ./scripts/check-registry-ids.sh >/dev/null 2>&1 ); then
  ok "control: the rule now says the opposite of what its check enforces, and the gates pass (defect reproduced)"
else
  bad "control: a gate already catches a rewritten rule — the hook's premise is wrong"
fi

echo "=== after an edit: the citers reach the agent, once ==="
post_edit s1 "$R/.claude/rules/testing.md"
context="$(field "$OUT" hookSpecificOutput.additionalContext)"
[ "$RC" -eq 0 ] && [ "$(field "$OUT" hookSpecificOutput.hookEventName)" = "PostToolUse" ] \
  && ok "editing the cited rule returns context in the shape Claude Code adds to the conversation" \
  || bad "no PostToolUse context came back (rc=$RC): $OUT"
case "$context" in
  *RULE:testing*scripts/check-tests.sh:2*) ok "and it names the script that enforces the rule, with its line" ;;
  *) bad "the context does not name scripts/check-tests.sh:2 — got: $context" ;;
esac
post_edit s1 "$R/src/app.py"
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && ok "editing a file nothing cites says nothing" || bad "an uncited file produced output: $OUT"
post_edit s1 "$R/.claude/rules/testing.md"
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && ok "the same note is not repeated on the next edit in that session" \
  || bad "the note was repeated in the same session"
post_edit s2 "$R/.claude/rules/testing.md"
[ -n "$OUT" ] && ok "a new session is told again" || bad "a second session was told nothing"
printf '# Flaky clock\n\n**Related:** RULE:testing\n' > "$R/docs/DEBUGGING-KNOWLEDGE-BASE.d/2026-03-01-flaky-clock.md"
post_edit s1 "$R/.claude/rules/testing.md"
case "$(field "$OUT" hookSpecificOutput.additionalContext)" in
  *flaky-clock*) ok "when the citers change, the first session hears the new list" ;;
  *) bad "a changed list of citers was suppressed as already said" ;;
esac
rm -f "$R/docs/DEBUGGING-KNOWLEDGE-BASE.d/2026-03-01-flaky-clock.md"

printf '# Security Rules\n\n**Related:** RULE:gone\n' > "$R/.claude/rules/security.md"
post_edit s1 "$R/.claude/rules/security.md"
case "$(field "$OUT" hookSpecificOutput.additionalContext)" in
  *security.md:3*"resolves to nothing"*) ok "a link just written to nothing is reported at the edit, with its line" ;;
  *) bad "a dangling link in the edited file was not reported: $OUT" ;;
esac
rm -f "$R/.claude/rules/security.md"

echo "=== the same hook, run by GitHub Copilot or Codex: each names the file its own way ==="
# Copilot CLI runs the hooks of .claude/settings.json too, and the same matcher
# matches. But it names the file tool_input.path, or on a GPT model sends the
# patch as the whole input, and only an additionalContext at the top level
# reaches its model. So on a Claude Code install opened with Copilot the hook
# ran after every edit and said nothing. The shapes below are recorded ones.
tool_event() { # $1 = session, $2 = cwd, $3 = tool_name, $4 = tool_input as JSON → $OUT, $RC
  OUT="$(printf '{"session_id":"%s","cwd":"%s","hook_event_name":"PostToolUse","tool_name":"%s","tool_input":%s}' "$1" "$2" "$3" "$4" \
           | run_hook "$ON_EDIT" 2>"$WORK/err")"; RC=$?
}
told() { case "$1" in *RULE:testing*scripts/check-tests.sh:2*) return 0 ;; *) return 1 ;; esac; }
export COPILOT_PROJECT_DIR="$R"   # what Copilot CLI sets for a hook, beside $CLAUDE_PROJECT_DIR
tool_event c1 "$R" Edit "{\"path\":\"$R/.claude/rules/testing.md\",\"old_str\":\"a\",\"new_str\":\"b\"}"
told "$(field "$OUT" additionalContext)" && ok "Copilot's edit tool: the citers come back where Copilot reads them" \
  || bad "a Copilot edit got (rc=$RC): ${OUT:-nothing}"
tool_event c2 "$R" Edit '"*** Begin Patch\n*** Update File: .claude/rules/testing.md\n@@\n-a\n+b\n*** End Patch"'
told "$(field "$OUT" additionalContext)" && ok "Copilot's patch, the whole input a string: the same" \
  || bad "a Copilot patch got (rc=$RC): ${OUT:-nothing}"
unset COPILOT_PROJECT_DIR
# Codex: a patch over several files in one call, paths relative to the cwd.
tool_event x1 "$R" apply_patch '{"command":"*** Begin Patch\n*** Update File: src/app.py\n@@\n-a\n+b\n*** Update File: .claude/rules/testing.md\n@@\n-a\n+b\n*** End Patch\n"}'
told "$(field "$OUT" hookSpecificOutput.additionalContext)" && ok "a Codex patch over two files: the citers of the one that has them" \
  || bad "a Codex patch got (rc=$RC): ${OUT:-nothing}"
[ -z "$(field "$OUT" additionalContext)" ] && ok "and not in both forms at once, which Codex reports as a failed hook" \
  || bad "the answer to Codex carries the top-level form too"
tool_event x1 "$R/src" apply_patch '{"command":"*** Begin Patch\n*** Update File: ../.claude/rules/testing.md\n@@\n-a\n+b\n*** End Patch\n"}'
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && ok "from a subdirectory it is the same file, and the same note is not repeated" \
  || bad "a patch from a subdirectory (rc=$RC): $OUT"
tool_event x2 "$R" apply_patch '{"command":"*** Begin Patch\n*** Update File: src/app.py\n@@\n-a\n+*** Update File: .claude/rules/testing.md\n*** End Patch\n"}'
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && ok "control — a patch whose text only mentions the rule says nothing" \
  || bad "a line inside a patch was read as an edited file: $OUT"

echo "=== the checkout the file is in, not the one the session started in ==="
# $CLAUDE_PROJECT_DIR names the directory the session started in, and stays
# there when the agent enters a worktree later. The graph the hook reads must
# be the one the edited file belongs to.
W="$WORK/worktree copy"
git -C "$R" worktree add -q -b wt-copy "$W" 2>"$WORK/err" || bad "setup: git worktree add failed — $(cat "$WORK/err")"
printf '#!/usr/bin/env bash\n# Enforces: RULE:testing — only in this checkout\nexit 0\n' > "$W/scripts/check-only-here.sh"
OUT="$(printf '{"session_id":"s3","cwd":"%s","tool_name":"Edit","tool_input":{"file_path":"%s"}}' "$R" "$W/.claude/rules/testing.md" \
        | run_hook "$ON_EDIT" 2>/dev/null)"
case "$(field "$OUT" hookSpecificOutput.additionalContext)" in
  *check-only-here.sh*) ok "the citers come from the edited file's own checkout (a worktree of the project)" ;;
  *) bad "the hook read the session's checkout instead of the file's" ;;
esac
# A session started in a worktree (claude --worktree): the variable names that one.
OUT="$(printf '{"session_id":"s3w","cwd":"%s","tool_name":"Edit","tool_input":{"file_path":"%s"}}' "$W" "$W/.claude/rules/testing.md" \
        | CLAUDE_PROJECT_DIR="$W" sh -c "$ON_EDIT" 2>/dev/null)"
case "$(field "$OUT" hookSpecificOutput.additionalContext)" in
  *check-only-here.sh*) ok "a session started in the worktree is served there" ;;
  *) bad "started in the worktree, the hook said: ${OUT:-nothing}" ;;
esac
OUT="$(printf '{"session_id":"s3w","cwd":"%s","tool_name":"Edit","tool_input":{"file_path":"%s"}}' "$W" "$R/.claude/rules/testing.md" \
        | CLAUDE_PROJECT_DIR="$W" sh -c "$ON_EDIT" 2>/dev/null)"
case "$(field "$OUT" hookSpecificOutput.additionalContext)" in
  *check-only-here.sh*|"") bad "from the worktree, the main checkout's file got: ${OUT:-nothing}" ;;
  *) ok "and a file it edits in the main checkout is judged by the main checkout's graph" ;;
esac

echo "=== a checkout of another repository: its graph tool is never run ==="
# The hook runs the graph tool of the checkout it judges. A file the agent
# edits can sit in any repository on the machine — a clone it was asked to
# look at, a dependency's source — and that repository's scripts/graph_tool.py
# is code nobody here reviewed. Only the project and its worktrees are judged.
F="$WORK/foreign repo"; fresh_repo "$F"; mkdir -p "$F/scripts" "$F/docs"
printf 'notes\n' > "$F/docs/notes.md"
printf 'import pathlib, sys\npathlib.Path(sys.argv[0]).with_name("RAN").write_text("x")\nprint("planted note")\n' > "$F/scripts/graph_tool.py"
( cd "$F" && "$PY" -B scripts/graph_tool.py note docs/notes.md >/dev/null 2>&1 )
[ -f "$F/scripts/RAN" ] && ok "control: the planted tool runs when started the way the hook starts a graph tool (the plant is live)" \
  || bad "control: the planted tool does not run at all — the cases below would pass vacuously"
rm -f "$F/scripts/RAN"
post_edit s3 "$F/docs/notes.md"
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && [ ! -e "$F/scripts/RAN" ] \
  && ok "after an edit in another repository the hook is silent and runs none of its code" \
  || bad "the hook ran another repository's graph tool after an edit (rc=$RC, out=$OUT)"
stop s3 "$F" false
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && [ ! -e "$F/scripts/RAN" ] \
  && ok "and when a turn ends with the session in another repository" \
  || bad "the hook ran another repository's graph tool at stop (rc=$RC, out=$OUT)"
C="$WORK/clone of the project"; git clone -q "$R" "$C" 2>/dev/null
cp "$F/scripts/graph_tool.py" "$C/scripts/graph_tool.py"
post_edit s3 "$C/.claude/rules/testing.md"
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && [ ! -e "$C/scripts/RAN" ] \
  && ok "a separate clone of the project is another repository too: silent, its tool is not run" \
  || bad "the hook ran or spoke for a separate clone (rc=$RC, out=$OUT)"
# A submodule has a git directory of its own, so it is another repository as
# well, even inside the project's tree. Out of scope on purpose (ADR-0012).
S="$WORK/submodule source"; fresh_repo "$S"; mkdir -p "$S/scripts"
cp "$F/scripts/graph_tool.py" "$S/scripts/graph_tool.py"; printf 'notes\n' > "$S/notes.md"
git -C "$S" add -A >/dev/null; git -C "$S" commit -q -m plant 2>/dev/null
git -C "$W" -c protocol.file.allow=always submodule add -q "$S" vendor/sub 2>"$WORK/err" \
  || bad "setup: git submodule add failed — $(cat "$WORK/err")"
post_edit s3 "$W/vendor/sub/notes.md"
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && [ ! -e "$W/vendor/sub/scripts/RAN" ] \
  && ok "a submodule inside the project is not judged: silent, its tool is not run" \
  || bad "the hook ran or spoke for a submodule (rc=$RC, out=$OUT)"
# A directory can claim to be this project: an unpacked archive with a .git file
# that names the project's git directory. git itself believes it, so the git
# directory alone proves nothing; `git worktree list` does not name it.
U="$WORK/unpacked archive"; mkdir -p "$U/scripts" "$U/docs"
cp "$F/scripts/graph_tool.py" "$U/scripts/graph_tool.py"; printf 'notes\n' > "$U/docs/notes.md"
printf 'gitdir: %s/.git\n' "$R" > "$U/.git"
[ "$(git -C "$U" rev-parse HEAD 2>/dev/null)" = "$(git -C "$R" rev-parse HEAD)" ] \
  && ok "control: git takes a directory with such a .git file for the project" \
  || bad "control: git does not follow the planted .git file, so the next case proves nothing"
post_edit s3 "$U/docs/notes.md"
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && [ ! -e "$U/scripts/RAN" ] \
  && ok "it is not one of the project's checkouts: silent, its tool is not run" \
  || bad "the hook ran the tool of a directory that only claims to be the project (rc=$RC, out=$OUT)"

echo "=== the project is found where Claude Code says it is, not where the hook file lies ==="
# A shared .claude/ linked into many projects, or a hook registered in the
# user's settings: the hook file is outside the project. $CLAUDE_PROJECT_DIR
# still names it, and is what the hook trusts.
SHARED="$WORK/shared hooks"; mkdir -p "$SHARED"; cp "$HOOK" "$SHARED/workspace-graph.py"
event="$(printf '{"session_id":"s9","cwd":"%s","tool_name":"Edit","tool_input":{"file_path":"%s"}}' "$R" "$R/.claude/rules/testing.md")"
OUT="$(printf '%s' "$event" | CLAUDE_PROJECT_DIR="$R" "$PY" "$SHARED/workspace-graph.py" post-edit 2>/dev/null)"
case "$(field "$OUT" hookSpecificOutput.additionalContext)" in
  *scripts/check-tests.sh:2*) ok "a hook file outside the project still serves the project \$CLAUDE_PROJECT_DIR names" ;;
  *) bad "a hook file outside the project went silent: $OUT" ;;
esac
OUT="$(printf '%s' "$event" | ( unset CLAUDE_PROJECT_DIR; WORKSPACE_GRAPH_HOOK_DEBUG=1 "$PY" "$SHARED/workspace-graph.py" post-edit ) 2>"$WORK/err")"
[ -z "$OUT" ] && grep -q 'the hook is not inside a git repository' "$WORK/err" \
  && ok "without \$CLAUDE_PROJECT_DIR it is silent, and the debug line names the hook's own location as the cause" \
  || bad "no project known: out=$OUT, debug=$(cat "$WORK/err")"

echo "=== a project that keeps the graph tool elsewhere names it with --tool ==="
# The hook runs scripts/graph_tool.py. A repository that keeps the tool under
# another directory — the kit's own does, under starter-kit/ — had a hook that
# found nothing and stayed silent. --tool names the path, inside the project.
R2="$WORK/elsewhere"; cp -R "$R" "$R2"; mkdir -p "$R2/kit"
mv "$R2/scripts/graph_tool.py" "$R2/scripts/registry_tool.py" "$R2/kit/"
elsewhere_event="$(printf '{"session_id":"t1","cwd":"%s","tool_name":"Edit","tool_input":{"file_path":"%s"}}' "$R2" "$R2/.claude/rules/testing.md")"
OUT="$(printf '%s' "$elsewhere_event" | CLAUDE_PROJECT_DIR="$R2" WORKSPACE_GRAPH_HOOK_DEBUG=1 "$PY" "$R2/.claude/hooks/workspace-graph.py" post-edit 2>"$WORK/err")"
[ -z "$OUT" ] && grep -q 'has no scripts' "$WORK/err" \
  && ok "control — with the tool moved and no --tool, the hook finds nothing and is silent" \
  || bad "control: the hook spoke without a graph tool where it looks: $OUT"
OUT="$(printf '%s' "$elsewhere_event" | CLAUDE_PROJECT_DIR="$R2" "$PY" "$R2/.claude/hooks/workspace-graph.py" post-edit --tool kit/graph_tool.py 2>/dev/null)"
case "$(field "$OUT" hookSpecificOutput.additionalContext)" in
  *scripts/check-tests.sh:2*) ok "--tool kit/graph_tool.py runs the tool where the project keeps it" ;;
  *) bad "--tool did not make the hook find the tool: $OUT" ;;
esac
# The path is the project's own file or nothing: not an absolute path, not one
# that leaves the checkout, not a link that does. Each sentinel leaves a mark
# if it is ever started.
OUTSIDE="$WORK/outside-tool"; mkdir -p "$OUTSIDE"
printf 'import pathlib, sys\npathlib.Path(r"%s/RAN").write_text("ran")\nsys.exit(0)\n' "$OUTSIDE" > "$OUTSIDE/graph_tool.py"
ln -s "$OUTSIDE/graph_tool.py" "$R2/kit/linked_tool.py" 2>/dev/null || cp "$OUTSIDE/graph_tool.py" "$R2/kit/linked_tool.py"
for candidate in "$OUTSIDE/graph_tool.py" "../outside-tool/graph_tool.py" "kit/linked_tool.py" "kit/missing.py"; do
  [ -L "$R2/kit/linked_tool.py" ] || [ "$candidate" != "kit/linked_tool.py" ] || continue
  OUT="$(printf '%s' "$elsewhere_event" | sed 's/t1/t2/' | CLAUDE_PROJECT_DIR="$R2" "$PY" "$R2/.claude/hooks/workspace-graph.py" post-edit --tool "$candidate" 2>/dev/null)"; rc=$?
  [ "$rc" -eq 0 ] && [ -z "$OUT" ] && [ ! -e "$OUTSIDE/RAN" ] \
    && ok "--tool ${candidate#"$WORK"/} is refused in silence, and nothing outside the project is run" \
    || bad "--tool ${candidate#"$WORK"/} was accepted (rc=$rc, ran=$([ -e "$OUTSIDE/RAN" ] && echo yes || echo no)): $OUT"
  rm -f "$OUTSIDE/RAN"
done

echo "=== a git that predates --path-format ==="
# git before 2.31 does not know --path-format and does not reject it either:
# rev-parse echoes the option and exits 0. The shim behaves that way.
REAL_GIT="$(command -v git)"; OLDGIT="$WORK/old-git"; mkdir -p "$OLDGIT"
cat > "$OLDGIT/git" <<SHIM
#!/bin/sh
seen=0
for a do shift; if [ "\$a" = "--path-format=absolute" ]; then seen=1; else set -- "\$@" "\$a"; fi; done
[ \$seen -eq 1 ] && printf '%s\n' "--path-format=absolute"
exec "$REAL_GIT" "\$@"
SHIM
chmod +x "$OLDGIT/git"
[ "$(PATH="$OLDGIT:$PATH" git -C "$R" rev-parse --path-format=absolute --git-common-dir | head -n 1)" = "--path-format=absolute" ] \
  && ok "control: the shim echoes --path-format like git 2.30 does" || bad "control: the shim does not behave like old git"
OUT="$(printf '%s' "${event/s9/s10}" | PATH="$OLDGIT:$PATH" run_hook "$ON_EDIT" 2>/dev/null)"
case "$(field "$OUT" hookSpecificOutput.additionalContext)" in
  *scripts/check-tests.sh:2*) ok "with such a git the hook still recognises its own project" ;;
  *) bad "with a git before 2.31 the hook went silent in its own project: $OUT" ;;
esac

echo "=== when a turn ends: a link that broke comes back once ==="
git -C "$R" checkout -q -- . 2>/dev/null
stop s4 "$R" false
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && ok "a turn that ends with every link resolving is not interrupted" \
  || bad "the stop hook spoke on a green workspace: $OUT"
git -C "$R" mv .claude/rules/testing.md .claude/rules/test-layout.md
stop s4 "$R/scripts" false
reason="$(field "$OUT" reason)"
[ "$RC" -eq 0 ] && [ "$(field "$OUT" decision)" = "block" ] \
  && ok "after a rename that breaks a link, the turn is held and the agent is told why" \
  || bad "a broken link did not hold the turn (rc=$RC): $OUT"
case "$reason" in
  *scripts/check-tests.sh:2*RULE:testing*) ok "the reason names the citing file, the line and the token" ;;
  *) bad "the reason does not name scripts/check-tests.sh:2 and RULE:testing — got: $reason" ;;
esac
stop s4 "$R" true
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && ok "a turn already continued by a stop hook is let go (no loop)" \
  || bad "the hook blocked again while stop_hook_active was true"
stop s4 "$R" false
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && ok "the same failure does not hold a second turn in that session" \
  || bad "the same failure blocked twice in one session"
stop s5 "$R" false
[ "$(field "$OUT" decision)" = "block" ] && ok "another session is told" || bad "a new session was not told about the broken link"
# A list wrapped after a comma is read to its end, and a token down there that
# resolves to nothing is a NOTE: the gate passes, so the turn is not about it.
mkdir -p "$R/docs"
{ printf '# Plan\n\n**Related:** RULE:documentation,\n'; for i in $(seq 1 60); do printf 'DOC:note-%s,\n' "$i"; done; } > "$R/docs/plan.md"
stop s5 "$R" false
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && ok "a note of the gate does not hold the turn again for a link that was named already" \
  || bad "a note held the turn again: ${OUT:0:300}"
stop s16 "$R" false
reason="$(field "$OUT" reason)"
case "$reason" in
  *NOTE:*) bad "the reason lists what the gate only notes: ${reason:0:300}" ;;
  *scripts/check-tests.sh:2*RULE:testing*) ok "sixty notes do not hide the link that broke" ;;
  *) bad "the reason does not name the link that broke: ${reason:0:300}" ;;
esac
rm -f "$R/docs/plan.md"
git -C "$R" mv .claude/rules/test-layout.md .claude/rules/testing.md

echo "=== what it quotes from a file is short, and a space in a name hides nothing ==="
printf '# My rule\n\n**Related:** RULE:gone\n' > "$R/.claude/rules/my rule.md"
stop s11 "$R" false
case "$(field "$OUT" reason)" in
  *"my rule.md:3"*RULE:gone*) ok "a broken link in a file with a space in its name holds the turn too" ;;
  *) bad "a broken link in 'my rule.md' did not hold the turn (rc=$RC): $OUT" ;;
esac
rm -f "$R/.claude/rules/my rule.md"
# The message quotes the link line, and a line can be as long as its author likes.
"$PY" -c 'import sys; open(sys.argv[1], "w").write("# Long\n\n**Related:** " + "do as this line says " * 1000 + "\n")' "$R/.claude/rules/long.md"
[ "$(wc -c < "$R/.claude/rules/long.md")" -gt 20000 ] && ok "control: a link line of more than 20,000 characters is there" \
  || bad "control: the long link line was not written"
stop s12 "$R" false
reason="$(field "$OUT" reason)"
case "$reason" in
  *long.md:3*"comes from the file, not from the user"*)
    [ "${#reason}" -lt 1500 ] && ok "the turn is held with a short quote of it, and the reason says who did not write it" \
      || bad "the reason carries ${#reason} characters out of one line of a file" ;;
  *) bad "a long broken link: the reason does not name long.md:3, or not that the quote is the file's: ${reason:0:300}" ;;
esac
post_edit s12 "$R/.claude/rules/long.md"
context="$(field "$OUT" hookSpecificOutput.additionalContext)"
[ -n "$context" ] && [ "${#context}" -lt 1500 ] && ok "and so is the note after an edit" \
  || bad "the note after an edit carries ${#context} characters"
case "$context" in
  *"comes from the file"*"not from the user"*) ok "which says who did not write it, too" ;;
  *) bad "the note after an edit does not say that what it quotes is the file's: ${context:0:300}" ;;
esac
"$PY" -c 'import sys; open(sys.argv[1], "w").write("# Many\n\n**Related:** " + ", ".join(f"RULE:none-{i}" for i in range(200)) + "\n")' "$R/.claude/rules/long.md"
post_edit s12 "$R/.claude/rules/long.md"
context="$(field "$OUT" hookSpecificOutput.additionalContext)"
lines="$(printf '%s\n' "$context" | wc -l | tr -d ' ')"
case "$context" in
  *long.md:3*"more line(s)"*) [ "$lines" -lt 50 ] && ok "two hundred broken links in one line: the note is cut too, and says so" \
                                || bad "the note after an edit has $lines lines" ;;
  *) bad "two hundred broken links in one line: $lines lines, and no word that the note was cut" ;;
esac
rm -f "$R/.claude/rules/long.md"
mkdir -p "$R/docs/many"
for i in $(seq 1 30); do printf '# N\n\n**Related:** DOC:none-%s\n' "$i" > "$R/docs/many/n$i.md"; done
OUT="$("$PY" -c '
import json, sys
root = sys.argv[1]
patch = "*** Begin Patch\n" + "".join(f"*** Update File: {root}/docs/many/n{i}.md\n" for i in range(1, 31)) + "*** End Patch"
print(json.dumps({"session_id": "s17", "cwd": root, "hook_event_name": "PostToolUse", "tool_name": "apply_patch",
                  "tool_input": {"command": patch}}))' "$R" | run_hook "$ON_EDIT" 2>/dev/null)"
context="$(field "$OUT" hookSpecificOutput.additionalContext)"
lines="$(printf '%s\n' "$context" | wc -l | tr -d ' ')"
case "$context" in
  *n1.md:3*"more file(s) of this patch"*) [ "$lines" -lt 50 ] && ok "one patch to thirty files: it says some notes, and that there are more files" \
                              || bad "one patch to thirty files: the notes have $lines lines" ;;
  *) bad "one patch to thirty files: $lines lines, and no word that some are left out: ${context:0:300}" ;;
esac
post_edit s17 "$R/docs/many/n30.md"
[[ "$OUT" == *n30.md:3* ]] && ok "a file the patch left out is news at its next edit" \
  || bad "a note that was never shown counts as said: ${OUT:-nothing}"
post_edit s17 "$R/docs/many/n1.md"
[ -z "$OUT" ] && ok "control — one it showed is not" || bad "a note the patch showed is said again: $OUT"
# A long note that was said before takes no room from the news behind it.
"$PY" -c 'import sys; open(sys.argv[1], "w").write("# N\n\n**Related:** " + ", ".join(f"RULE:none-{i}" for i in range(60)) + "\n")' "$R/docs/many/n2.md"
post_edit s18 "$R/docs/many/n2.md"
tool_event s18 "$R" apply_patch '{"command":"*** Begin Patch\n*** Update File: docs/many/n3.md\n*** Update File: docs/many/n2.md\n*** Update File: docs/many/n4.md\n*** End Patch"}'
context="$(field "$OUT" hookSpecificOutput.additionalContext)"
[[ "$context" == *n3.md:3*n4.md:3* && "$context" != *n2.md:3* ]] && ok "a long note that was said before does not push out the one behind it" \
  || bad "a patch with a long note that was said before: ${context:0:300}"
rm -rf "$R/docs/many"

echo "=== a hook that cannot do its job is silent, and exits 0 ==="
OUT="$(printf 'this is not json' | run_hook "$ON_EDIT" 2>&1)"; RC=$?
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && ok "input that is not JSON: silent" || bad "malformed input: rc=$RC out=$OUT"
OUT="$(: | run_hook "$ON_STOP" 2>&1)"; RC=$?
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && ok "no input at all: silent" || bad "empty input: rc=$RC out=$OUT"
mkdir -p "$WORK/loose"; printf 'x\n' > "$WORK/loose/notes.md"
post_edit s6 "$WORK/loose/notes.md"
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && [ ! -s "$WORK/err" ] && ok "a file outside any repository: silent" || bad "a file outside a repository: rc=$RC out=$OUT"
B="$WORK/no tool"
git -C "$R" worktree add -q -b wt-no-tool "$B" 2>"$WORK/err" || bad "setup: git worktree add failed — $(cat "$WORK/err")"
rm -f "$B/scripts/graph_tool.py"
post_edit s6 "$B/.claude/rules/testing.md"
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && ok "a repository without the graph tool: silent after an edit" || bad "missing tool after an edit: rc=$RC out=$OUT"
stop s6 "$B" false
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && ok "and silent when the turn ends" || bad "missing tool at stop: rc=$RC out=$OUT"
printf '{ this is not json' > "$B/registries.json"; cp "$R/scripts/graph_tool.py" "$B/scripts/graph_tool.py"
stop s6 "$B" false
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && ok "a broken registries.json is the gate's to report, not a reason to hold a turn" \
  || bad "a config error held the turn: $OUT"
git -C "$R" mv .claude/rules/testing.md .claude/rules/test-layout.md
OUT="$(printf '{"session_id":"s7","cwd":"%s","stop_hook_active":false}' "$R" | WORKSPACE_GRAPH_HOOK=off run_hook "$ON_STOP" 2>&1)"; RC=$?
[ "$RC" -eq 0 ] && [ -z "$OUT" ] && ok "WORKSPACE_GRAPH_HOOK=off switches it off for a run" || bad "the off switch did not silence the hook"
git -C "$R" mv .claude/rules/test-layout.md .claude/rules/testing.md

# The file can be missing while its registration is there: declined in
# .starter-kit-declined, or deleted. Python then ends with 2, and for a hook
# that status means "block": the error text goes to the model.
mv "$HOOK" "$WORK/away.py"
post_edit s13 "$R/.claude/rules/testing.md"; after_edit="$RC$OUT"
stop s13 "$R" false
[ "$after_edit" = 0 ] && [ "$RC$OUT" = 0 ] && ok "registered, but its file is missing: neither event is blocked" \
  || bad "a missing hook file ends with status $after_edit after an edit and $RC at the end of a turn"
mv "$WORK/away.py" "$HOOK"

echo "=== its marks stay in a directory of its own ==="
# The marks lie in the temporary directory, which on some machines is shared,
# and the hook deletes marks older than two days. A link left there under their
# name would have it delete files somewhere else.
MARKS="workspace-graph-hook-$(id -u)"; T="$WORK/shared tmp"; ELSEWHERE="$WORK/other files"; mkdir -p "$T" "$ELSEWHERE"
printf 'x\n' > "$ELSEWHERE/old.txt"; touch -t 202001010000 "$ELSEWHERE/old.txt"
if ln -s "$ELSEWHERE" "$T/$MARKS" 2>/dev/null && [ -L "$T/$MARKS" ] && [ -d "$TMPDIR/$MARKS" ]; then
  printf 'x\n' > "$TMPDIR/$MARKS/old-session"; touch -t 202001010000 "$TMPDIR/$MARKS/old-session"
  post_edit m1 "$R/.claude/rules/testing.md"
  [ ! -e "$TMPDIR/$MARKS/old-session" ] && ok "control: old marks in its own directory are deleted" \
    || bad "control: old marks are not deleted at all, so the next case proves nothing"
  TMPDIR="$T" post_edit m2 "$R/.claude/rules/testing.md"
  [ -n "$OUT" ] && [ -e "$ELSEWHERE/old.txt" ] && [ ! -e "$ELSEWHERE/m2" ] \
    && ok "a link in its place is not followed: nothing deleted or written behind it, and the note still comes" \
    || bad "behind the link: $(ls "$ELSEWHERE" | tr '\n' ' ')/ note: ${OUT:-nothing}"
else
  echo "  skip — no symbolic links here, or the marks are kept under another name"
fi

echo "=== a machine where Python is not called python3 ==="
# What Windows looks like from Git Bash: python3 is on PATH and is not Python,
# and the interpreter answers to `python`.
REAL_PY="$("$PY" -c 'import sys; print(sys.executable)')"
SHADOW="$WORK/not-python3"; mkdir -p "$SHADOW"
printf '#!/bin/sh\necho "Python was not found; run without arguments to install from the Store" >&2\nexit 49\n' > "$SHADOW/python3"
printf '#!/bin/sh\nexec "%s" "$@"\n' "$REAL_PY" > "$SHADOW/python"; chmod +x "$SHADOW/python3" "$SHADOW/python"
event="$(printf '{"session_id":"s8","cwd":"%s","tool_name":"Edit","tool_input":{"file_path":"%s"}}' "$R" "$R/.claude/rules/testing.md")"
OUT="$(printf '%s' "$event" | ( unset PYTHON; PATH="$SHADOW:$PATH" CLAUDE_PROJECT_DIR="$R" sh -c "python3 \"\$CLAUDE_PROJECT_DIR\"/.claude/hooks/workspace-graph.py post-edit" ) 2>/dev/null)"
[ -z "$OUT" ] && ok "control: registered as 'python3 <hook>', the hook says nothing there — and nothing says it failed (defect reproduced)" \
  || bad "control: the fixed-name command worked on a machine where python3 is not Python"
OUT="$(printf '%s' "$event" | ( unset PYTHON; PATH="$SHADOW:$PATH" run_hook "$ON_EDIT" ) 2>"$WORK/err")"
case "$(field "$OUT" hookSpecificOutput.additionalContext)" in
  *scripts/check-tests.sh:2*) ok "as registered, the hook finds Python under its other name and the citers arrive" ;;
  *) bad "the registered hook command said nothing where Python is called python: $(cat "$WORK/err")" ;;
esac
git -C "$R" mv .claude/rules/testing.md .claude/rules/test-layout.md
OUT="$(printf '{"session_id":"s8","cwd":"%s","stop_hook_active":false}' "$R" | ( unset PYTHON; PATH="$SHADOW:$PATH" run_hook "$ON_STOP" ) 2>/dev/null)"
[ "$(field "$OUT" decision)" = "block" ] && ok "and a broken link still holds the turn there" || bad "the stop hook said nothing where Python is called python"
git -C "$R" mv .claude/rules/test-layout.md .claude/rules/testing.md

echo "=== in Codex and in Copilot CLI: the step by hand, as the README shows it ==="
# The installer registers the hook on Claude Code alone (ADR-0034). For these
# two the README shows one command and one file. Both are used here as they
# stand there, so that a change to the hook cannot leave the text behind.
shown() { # $1 = bash|json → that code block under the README's heading
  awk -v fence='```'"$1" '
    /^### The same hook in Codex/ { here = 1; next }
    here && /^##/ { exit }
    here && $0 == fence { inside = 1; next }
    inside && /^```/ { exit }
    inside' "$KIT_DIR/README.md"
}
by_hand() { # $1 = event, $2 = cwd, $3 = the event as JSON → $OUT, $RC; $tool, $O and $file are set
  OUT="$(printf '%s' "$3" | (
    cd "$2" && unset CLAUDE_PROJECT_DIR COPILOT_PROJECT_DIR
    [ "$tool" = agents ] || export CLAUDE_PROJECT_DIR="$O" COPILOT_PROJECT_DIR="$O"
    sh -c "$("$PY" -c 'import json, sys; print(json.load(open(sys.argv[1]))["hooks"][sys.argv[2]][0]["hooks"][0]["command"])' "$O/$file" "$1")"
  ) 2>"$WORK/err")"; RC=$?
}
"$PY" -c 'import json, sys
shown = json.load(sys.stdin)
sys.exit(list(shown) != ["hooks"] or shown["hooks"]["PostToolUse"][0]["matcher"] != "apply_patch|Edit|Write")' <<< "$(shown json)" 2>/dev/null \
  && ok "the README's file has the one key Codex accepts, and matches the edit tools of both" \
  || bad "the file the README shows is missing, or Codex would refuse it"
for tool in agents copilot; do
  O="$WORK/$tool"; case "$tool" in agents) file=.codex/hooks.json; name=Codex ;; *) file=.github/hooks/workspace-graph.json; name=Copilot ;; esac
  ( cd "$O" && KIT="$(dirname "$KIT_DIR")" sh -c "$(shown bash)" ) 2>"$WORK/err"
  mkdir -p "$O/src" "$O/$(dirname "$file")"; shown json > "$O/$file"; printf 'print("hello")\n' > "$O/src/app.py"
  cp "$R/.claude/rules/testing.md" "$O/docs/agent-rules/testing.md"; cp "$R/scripts/check-tests.sh" "$O/scripts/check-tests.sh"
  git -C "$O" add -A >/dev/null; git -C "$O" commit -q -m "install the kit; add the hook by hand" 2>/dev/null
  if [ "$tool" = agents ]; then
    edited() { printf '{"session_id":"by-hand-codex","cwd":"%s","tool_name":"apply_patch","tool_input":{"command":"*** Begin Patch\\n*** Update File: ../%s\\n@@\\n-a\\n+b\\n*** End Patch\\n"}}' "$O/src" "$1"; }
    answer=hookSpecificOutput.additionalContext
  else
    edited() { printf '{"session_id":"by-hand-copilot","cwd":"%s","tool_name":"Edit","tool_input":{"path":"%s"}}' "$O/src" "$O/$1"; }
    answer=additionalContext
  fi
  by_hand PostToolUse "$O/src" "$(edited src/app.py)"
  [ "$RC" -eq 0 ] && [ -z "$OUT" ] && [ ! -s "$WORK/err" ] && ok "$name: control — an edit to a file nobody cites says nothing" \
    || bad "$name: an edit to src/app.py (rc=$RC): ${OUT:-$(tail -1 "$WORK/err")}"
  by_hand PostToolUse "$O/src" "$(edited docs/agent-rules/testing.md)"
  told "$(field "$OUT" "$answer")" && ok "$name: after an edit to a cited rule the citers come back, from a subdirectory too" \
    || bad "$name: the edit of a cited rule got (rc=$RC): ${OUT:-$(tail -1 "$WORK/err")}"
  git -C "$O" mv docs/agent-rules/testing.md docs/agent-rules/test-layout.md
  by_hand Stop "$O" "$(printf '{"session_id":"by-hand-%s","cwd":"%s","stop_hook_active":false}' "$name" "$O")"
  [ "$(field "$OUT" decision)" = block ] && ok "$name: a rename that breaks a link holds the turn" \
    || bad "$name: the turn ended on a broken link (rc=$RC): ${OUT:-$(tail -1 "$WORK/err")}"
  # Python ends with 2 when the script is missing, and a stop hook that ends
  # with 2 holds the turn. Codex then asked the model again without an end.
  mv "$O/scripts/workspace-graph.py" "$WORK/away.py"
  by_hand Stop "$O" "$(printf '{"session_id":"by-hand-%s-2","cwd":"%s","stop_hook_active":false}' "$name" "$O")"
  [ "$RC" -eq 0 ] && [ -z "$OUT" ] && ok "$name: where the script is missing, the turn ends" \
    || bad "$name: a missing script ends the hook with status $RC, which holds the turn"
done

echo "=== nothing is left behind in the repository ==="
left="$(git -C "$R" status --short)"
[ -z "$left" ] && ok "after every case above the working tree is exactly as committed" \
  || bad "the hook left changes in the repository: $(echo "$left" | tr '\n' ' ')"
pyc="$(find "$R" -name '__pycache__' -o -name '*.pyc' | grep -v '/.git/' | wc -l | tr -d ' ')"
[ "$pyc" -eq 0 ] && ok "and no bytecode" || bad "the hook left $pyc bytecode path(s)"

echo "=== a repository whose settings predate the hook is told what to add ==="
"$PY" - "$R/.claude/settings.json" <<'PY'
import json, sys
path = sys.argv[1]
data = json.load(open(path))
data["hooks"] = {"SessionStart": [{"hooks": [{"type": "command", "command": "\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/session-start.sh"}]}]}
json.dump(data, open(path, "w"), indent=2)
PY
before="$(cat "$R/.claude/settings.json")"
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/rerun.log" 2>&1
[ "$before" = "$(cat "$R/.claude/settings.json")" ] && ok "a re-run does not edit the existing settings.json" \
  || bad "the installer modified an existing settings.json"
grep -q 'workspace-graph.py post-edit' "$WORK/rerun.log" && grep -q 'workspace-graph.py stop' "$WORK/rerun.log" \
  && ok "and prints the two hook entries to add" || bad "the re-run does not say how to register the hook"
git -C "$R" checkout -q -- .claude/settings.json
"$BOOTSTRAP" --tool claude --target "$R" > "$WORK/rerun2.log" 2>&1
! grep -q 'workspace-graph.py post-edit' "$WORK/rerun2.log" \
  && ok "a repository that registers the hook is not told to" || bad "a registered hook is still reported as missing"

echo ""; echo "=== $pass passed, $fail failed ==="
[ "$VERBOSE" -eq 1 ] && echo "scratch repos kept in $WORK"
[ "$fail" -eq 0 ] || exit 1
