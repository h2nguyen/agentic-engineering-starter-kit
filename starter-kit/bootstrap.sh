#!/usr/bin/env bash
# Agentic Engineering Starter Kit — initializer.
#
# Detects (or is told) which agentic coding tool the target repo uses and
# installs the kit's ready-to-use files to that tool's expected locations.
# Never overwrites an existing file; safe to re-run.
#
# Which tool: --tool if given; else the one an earlier install recorded in
# .starter-kit-version; else the one tool whose files the target has; else it
# asks. A target with the files of several tools is asked about too — and with
# no terminal to ask at, the run fails before it writes anything.
#
# Usage:
#   ./bootstrap.sh [--tool claude|agents|cursor|copilot] [--target <repo-root>] [--with-meta]
#                  [--source-paths <glob>[,<glob>...]]
#                  [--with-coach-schedule] [--with-upgrade-notice] [--alongside-existing]
#
# A first install into a repository that already has agent instructions,
# rules or skills of its own stops before it writes anything and points at
# the Harmonize track in SETUP-PROMPT.md. --alongside-existing says that track
# was followed and the user approved installing beside what is there; the
# existing files are still never overwritten.
#
# Run it from a checkout of the kit outside the project. A clone of the kit's
# repository inside the project is refused: committed with the project, it
# becomes an embedded repository nobody else can check out.
#
# Tool mapping (guide § 3.10 — conventions move fast; your tool's docs win):
#   claude  → CLAUDE.md, .claude/rules/ (DEFAULT_RULES + shared-registries), .claude/skills/,
#             .claude/settings.json, .claude/.gitignore, .claude/hooks/ (workspace-graph)
#   agents  → AGENTS.md, docs/agent-rules/, .agents/skills/   (Codex and other AGENTS.md-convention tools)
#   cursor  → AGENTS.md, docs/agent-rules/, .agents/skills/   (note printed re .cursor/rules/*.mdc)
#   copilot → .github/copilot-instructions.md, docs/agent-rules/, .agents/skills/
#   skills  → prompt-enhancer, semver, registry-entry, registry-conflict-triage;
#             on claude also rule-load-check, which is about Claude Code's own loading
#   all     → docs/DEBUGGING-KNOWLEDGE-BASE.md + its fragment directory,
#             changelog.d/, CHANGELOG.md, registries.json (INFERRED from what the
#             repo already has), .gitattributes (appended to if present),
#             registry.mk + Makefile (kept if present), .github/workflows/lint.yml,
#             scripts/ (python.sh, registry_tool.py, graph_tool.py, check-kb-shape.sh,
#             check-registry-*.sh, check-graph-links.sh, check-ci-lint-coverage.sh,
#             check-constitution.sh, feedback_tool.py), .agent-feedback-authors,
#             .starter-kit-version (first install only: the kit's release, its
#             commit and the tool — kit-status.sh reads it and checks it)
#   --with-meta (Level-4 opt-in, NOT part of a day-1 install): workspace-audit
#             skill + workspace-graph skill + workspace-changelog directory;
#             on claude also the agent-coach subagent
#   --with-coach-schedule (opt-in, any tool): .github/workflows/agent-feedback.yml,
#             a weekly digest of the Agent-Feedback lines on an issue. On claude
#             also the agent-coach subagent, whose proposals follow there when an
#             ANTHROPIC_API_KEY secret, or else a CLAUDE_CODE_OAUTH_TOKEN one (a
#             Claude subscription), is set.
#             Asked at a terminal on a first install; never installed unasked.
#   --with-upgrade-notice (opt-in, any tool): .github/workflows/kit-upgrade-notice.yml,
#             which once a week lists the kit's release tags over the network and
#             opens an issue when one is newer than .starter-kit-version records.
#             Asked at a terminal on a first install; never installed unasked.
#
# Placeholder templates (rule, check script, skill, reviewer agent,
# SessionStart hook) install to docs/agent-templates/ — unloaded, and where a
# later session finds them.
#
# Load classes (Claude Code): a rule with a `paths:` header is loaded when a
# matching file is read or edited, any other rule into every session. The
# installer binds shared-registries to the registry files registries.json
# declares. --source-paths 'src/**,scripts/**' also binds
# comments-and-annotations and versioning-and-changelog, to those globs and to
# the kit files each is about; without it both load into every session — where
# a project's source is, is not something to guess. One glob per comma; write
# brace alternatives out. Only rules this run installs get a header.
#
# Declining something: list its path in <repo-root>/.starter-kit-declined, one
# per line, relative to the repository root, `# reason` after it. A listed file
# is not installed, and a listed directory covers everything beneath it — on
# the first run and on every later one. Without the list a re-run puts back
# whatever is missing, because it cannot tell "deleted on purpose" from "new".
set -euo pipefail

KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET="$(pwd)"
TOOL=""
WITH_META=0
WITH_SCHEDULE=0
WITH_NOTICE=0
TARGET_GIVEN=0
SOURCE_PATHS=""
ALONGSIDE=0

while [ $# -gt 0 ]; do
  case "$1" in
    --tool)   TOOL="${2:?--tool needs a value}"; shift 2 ;;
    --target) TARGET="$(cd "${2:?--target needs a value}" && pwd)"; TARGET_GIVEN=1; shift 2 ;;
    --with-meta) WITH_META=1; shift ;;
    --with-coach-schedule) WITH_SCHEDULE=1; shift ;;
    --with-upgrade-notice) WITH_NOTICE=1; shift ;;
    --alongside-existing) ALONGSIDE=1; shift ;;
    --source-paths) SOURCE_PATHS="${2:?--source-paths needs a value, e.g. 'src/**,scripts/**'}"; shift 2 ;;
    -h|--help) sed -n '2,/^set -euo pipefail/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1 (try --help)" >&2; exit 1 ;;
  esac
done

# A path as it can be pasted into a shell.
q() {
  case "$1" in
    *[!A-Za-z0-9_./:~+-]*) printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")" ;;
    *) printf '%s' "$1" ;;
  esac
}

# What this run was given besides --target, for a command that repeats it.
given_options() {
  printf '%s' "--tool ${TOOL:-<tool>}"
  if [ "$WITH_META" -eq 1 ]; then printf ' --with-meta'; fi
  if [ "$WITH_SCHEDULE" -eq 1 ]; then printf ' --with-coach-schedule'; fi
  if [ "$WITH_NOTICE" -eq 1 ]; then printf ' --with-upgrade-notice'; fi
  if [ "$ALONGSIDE" -eq 1 ]; then printf ' --alongside-existing'; fi
  if [ -n "$SOURCE_PATHS" ]; then printf ' --source-paths %s' "$(q "$SOURCE_PATHS")"; fi
}

# With no --target the installer installs into the current directory, which
# is right when a project holds a copy of starter-kit/. It is wrong in the
# kit's own repository: that one carries the guide beside starter-kit/, and
# agent instructions of its own, so detection would succeed and the kit would
# be installed into itself. starter-kit/ is never a project, named or not.
_target_real="$(cd "$TARGET" && pwd -P)"
if [ "$_target_real" = "$(cd "$KIT_DIR" && pwd -P)" ] \
   || { [ "$TARGET_GIVEN" -eq 0 ] && [ -f "$TARGET/AGENTIC-ENGINEERING-GUIDE.md" ] \
        && [ "$_target_real" = "$(cd "$KIT_DIR/.." && pwd -P)" ]; }; then
  echo "ERROR: $TARGET is the starter kit itself, not a project to install into." >&2
  echo "Name the repository the kit should be installed into:" >&2
  echo "    $(q "$0") --target /path/to/your-repo" >&2
  exit 1
fi

# An agent handed only the kit's URL clones it where it stands, which is the
# project. Installed from there, everything lints green and `git add -A` then
# commits the clone as an embedded repository. A copy of starter-kit/ alone at
# the project's root stays allowed: that is the documented copy-and-delete path.
_kit_repo="$(cd "$KIT_DIR/.." && pwd -P)"
if [ -f "$_kit_repo/AGENTIC-ENGINEERING-GUIDE.md" ] && [ "$_kit_repo" != "$_target_real" ]; then
  case "$_kit_repo/" in
    "$_target_real"/*)
      {
        echo "ERROR: this kit is inside the project it would install into:"
        echo "    ${_kit_repo#"$_target_real"/}/"
        echo "Committed with the project, it becomes an embedded repository nobody else can check"
        echo "out. Nothing was written. Clone the kit outside the project and run it from there:"
        echo "    KIT=\"\$(mktemp -d)/kit\" && git clone --depth 1 <kit url> \"\$KIT\""
        echo "    \"\$KIT/starter-kit/bootstrap.sh\" --target $(q "$TARGET") $(given_options)"
        echo "Then remove the copy inside the project; it is not part of it."
      } >&2
      exit 1
      ;;
  esac
fi

# Every tool whose files the target already has: one line each, the tool's
# name and then what gave it away. Not the first match — a repository can
# carry the files of several tools, and which one the kit installs for is the
# adopter's decision, not the order of these lines.
detect_tools() {
  local found
  found=""
  [ -d "$TARGET/.claude" ] && found="$found .claude/"
  [ -f "$TARGET/CLAUDE.md" ] && found="$found CLAUDE.md"
  [ -n "$found" ] && echo "claude $found"
  found=""
  [ -d "$TARGET/.cursor" ] && found="$found .cursor/"
  [ -f "$TARGET/.cursorrules" ] && found="$found .cursorrules"
  [ -n "$found" ] && echo "cursor $found"
  # Cursor's layout keeps its constitution in AGENTS.md, so beside Cursor's
  # own files that file is Cursor's, not a second tool.
  if [ -z "$found" ] && [ -f "$TARGET/AGENTS.md" ]; then echo "agents  AGENTS.md"; fi
  [ -f "$TARGET/.github/copilot-instructions.md" ] && echo "copilot  .github/copilot-instructions.md"
  return 0
}

# A first install records its tool (ADR-0024). The files alone do not say it:
# an install for Cursor has no .cursor/ and looks like one for AGENTS.md, and a
# second tool's file may have come since. kit-status.sh reads the same line.
if [ -z "$TOOL" ] && [ -f "$TARGET/.starter-kit-version" ]; then
  _recorded="$(sed -n 's/^tool:[[:space:]]*\([a-z]*\)[[:space:]]*$/\1/p' "$TARGET/.starter-kit-version" | sed -n '1p')"
  case "$_recorded" in
    claude|agents|cursor|copilot) TOOL="$_recorded"; echo "Tool recorded in .starter-kit-version: $TOOL" ;;
  esac
fi

# The values of --tool. One line each, not "claude|agents|…": typed at a
# prompt that is a pipe, and the installer runs for the first name alone.
tool_names() {
  echo "    claude   Claude Code"
  echo "    agents   OpenAI Codex, and other tools that read AGENTS.md"
  echo "    cursor   Cursor, called Grok Build since November 2026"
  echo "    copilot  GitHub Copilot"
}

# Decided before anything is written: --tool, else the recorded tool, else the
# one tool detected, else a question. Several detected tools are a question
# too, and with nobody at a terminal to answer it the run ends here, with the
# repository as it was.
if [ -z "$TOOL" ]; then
  DETECTED="$(detect_tools)"
  CANDIDATES="$(printf '%s\n' "$DETECTED" | sed '/^$/d' | sed 's/ .*//' | tr '\n' '|' | sed 's/|$//')"
  case "$CANDIDATES" in
    "")
      if [ -t 0 ]; then
        printf "No agentic tool detected in %s.\n" "$TARGET"
        tool_names
        printf "Which tool will this repo use? [claude/agents/cursor/copilot]: "
        read -r TOOL
      else
        {
          echo "ERROR: no agentic tool detected in $TARGET, and no --tool was given."
          echo "Nothing was written. Run the same command again with --tool <tool> added; <tool> is one of:"
          tool_names
        } >&2
        exit 1
      fi
      ;;
    *"|"*)
      if [ -t 0 ]; then
        printf "More than one agentic tool is set up in %s:\n" "$TARGET"
        printf '%s\n' "$DETECTED" | sed 's/^\([a-z]*\) *\(.*\)$/  \1 (\2)/'
        printf "Which one is primary — the one to install for? [%s]: " "$(printf '%s' "$CANDIDATES" | tr '|' '/')"
        read -r TOOL
      else
        {
          echo "ERROR: more than one agentic tool is set up in $TARGET, and no --tool was given:"
          printf '%s\n' "$DETECTED" | sed 's/^\([a-z]*\) *\(.*\)$/  \1 (\2)/'
          echo "The installer does not pick one for you, and nothing was written. Run the same command"
          echo "again with --tool <tool> added, naming the primary one."
        } >&2
        exit 1
      fi
      ;;
    *)
      TOOL="$CANDIDATES"
      echo "Detected agentic tool: $TOOL"
      ;;
  esac
fi
case "$TOOL" in
  claude|agents|cursor|copilot) ;;
  *) { echo "ERROR: unknown tool '$TOOL'. Nothing was written. The tool is one of:"; tool_names; } >&2; exit 1 ;;
esac

# The globs go into a YAML header between double quotes. One that cannot be
# written there is refused here, before anything is installed: a header Claude
# Code cannot parse is ignored without a word, and the rule then loads into
# every session as if it had none. Only where the flag means something: on the
# other tools it is reported as ignored, and must not stop the install.
SOURCE_GLOBS=()
if [ -n "$SOURCE_PATHS" ] && [ "$TOOL" = claude ]; then
  refuse_glob() { # $1 = the glob, $2 = what is wrong with it
    echo "ERROR: --source-paths: '$1' $2" >&2
    echo "Give globs relative to the repository root, without quotes, backslashes or line" >&2
    echo "breaks, one per comma — a brace alternative such as src/**/*.{ts,tsx} written out as" >&2
    echo "two globs, a directory as src/**. Nothing was written." >&2
    exit 1
  }
  _rest="$SOURCE_PATHS,"
  while [ -n "$_rest" ]; do
    _glob="${_rest%%,*}"; _rest="${_rest#*,}"
    case "$_glob" in *$'\n'*|*$'\r'*) refuse_glob "$(printf '%s' "$_glob" | tr '\n\r' '  ')" "has a line break in it." ;; esac
    _glob="$(printf '%s' "$_glob" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//; s|^\./||')"
    [ -n "$_glob" ] || continue
    case "$_glob" in
      *'"'*|*'\'*|*'{'*|*'}'*|/*) refuse_glob "$_glob" "cannot go into a paths: header as it is." ;;
    esac
    # A bare directory name matches no file: the header would be valid and the
    # rule would never arrive, which nothing reports.
    if [ -d "$TARGET/$_glob" ]; then
      refuse_glob "$_glob" "names a directory, which matches no file. Write '${_glob%/}/**'."
    fi
    SOURCE_GLOBS+=("$_glob")
  done
fi

# What the project already has in the way of agent instructions, rules, skills,
# reviewers and commands: one target-relative path per line. Every place one of
# the four tools reads them from, whichever tool this run is for: a workspace
# for one tool is still a workspace the kit's files would sit beside. Settings,
# hooks and MCP servers are not instructions, and CLAUDE.local.md is one
# person's file, not the project's.
existing_workspace() {
  local f d
  for f in CLAUDE.md .claude/CLAUDE.md AGENTS.md .claude/AGENTS.md AGENTS.override.md GEMINI.md \
           .cursorrules .github/copilot-instructions.md; do
    if [ -f "$TARGET/$f" ] || [ -L "$TARGET/$f" ]; then echo "$f"; fi
  done
  for d in .claude/rules .claude/skills .claude/agents .claude/commands \
           .cursor/rules .cursor/skills .cursor/agents .cursor/commands \
           .github/instructions .github/skills .github/agents .github/prompts \
           .codex/skills .codex/agents .grok/rules .grok/skills .grok/agents \
           .agents/skills docs/agent-rules; do
    if [ -d "$TARGET/$d" ] || [ -L "$TARGET/$d" ]; then
      ( cd "$TARGET" && find "$d" \( -type f -o -type l \) | sort | sed -n '1,5p' )
    fi
  done
  return 0
}

# A first install beside a workspace nobody has reviewed keeps every file and
# reconciles nothing: the kit's constitution is not installed, and on every
# tool but Claude Code its rules are reached only through constitution links
# that the existing constitution does not have. So the run stops here, before
# anything is written, until --alongside-existing says the user approved it.
if [ ! -e "$TARGET/scripts/registry_tool.py" ] && [ "$ALONGSIDE" -eq 0 ]; then
  EXISTING="$(existing_workspace)"
  if [ -n "$EXISTING" ]; then
    {
      echo "STOP: $TARGET already has an agent workspace of its own:"
      printf '%s\n' "$EXISTING" | sed 's/^/    /'
      echo "Nothing was written. The installer never changes these files, so nothing would"
      echo "reconcile them with the kit's: its constitution stays out where you have one, and its"
      echo "rules stand next to instructions that may contradict them."
      if [ "$TOOL" = claude ] && [ -f "$TARGET/AGENTS.md" ] \
         && [ ! -e "$TARGET/CLAUDE.md" ] && [ ! -e "$TARGET/.claude/CLAUDE.md" ]; then
        echo "There is no CLAUDE.md here yet, so a new one would be installed. Claude Code reads"
        echo "AGENTS.md by itself only while there is none, so the new file would bring AGENTS.md in"
        echo "with the line '@AGENTS.md'."
      fi
      echo "Follow the Harmonize track first — $KIT_DIR/SETUP-PROMPT.md, section"
      echo "\"Harmonize track\": it inventories what is there, keeps what works, and needs the"
      echo "user's approval for every change to these files. Once the user has approved"
      echo "installing beside them, run the same command with --alongside-existing added."
    } >&2
    exit 1
  fi
fi

INSTALLED=()
SKIPPED=()
MAKEFILE_KEPT=0

# What the adopter declined. The installer adds whatever is missing, so a file
# deleted on purpose — a skill the organisation already ships, a suite the
# project does not run — would come back with every upgrade: nothing in the
# files says "deleted" apart from "not there yet". The list is the adopter's,
# states an intent and not a state, and is never written by the installer.
DECLINE_LIST=.starter-kit-declined
DECLINED=()
if [ -f "$TARGET/$DECLINE_LIST" ]; then
  while IFS= read -r _line || [ -n "$_line" ]; do
    _line="$(printf '%s' "${_line%%#*}" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//; s|^\./||; s|/*$||')"
    if [ -n "$_line" ]; then DECLINED+=("$_line"); fi
  done < "$TARGET/$DECLINE_LIST"
fi
declined() { # $1 = target-relative path: is it listed, or inside a listed directory?
  local d
  # Guard on the count: bash 3.2 under `set -u` rejects an empty array.
  [ ${#DECLINED[@]} -gt 0 ] || return 1
  for d in "${DECLINED[@]}"; do
    case "$1" in "$d"|"$d"/*) return 0 ;; esac
  done
  return 1
}

# -L as well as -e: a link whose target is missing is there, and not the kit's.
there() { [ -e "$1" ] || [ -L "$1" ]; }

# registries.json is written by a Python tool, in the middle of the run. Without
# Python the run ended there: most of the kit installed, no record of it, and
# the next run taking the repository for one that already had the kit.
if ! there "$TARGET/registries.json" && ! declined registries.json \
   && { [ -f "$TARGET/scripts/registry_tool.py" ] || ! declined scripts/registry_tool.py; } \
   && ! _python="$("$KIT_DIR/scripts/python.sh" --which 2>&1)"; then
  {
    printf '%s\n' "${_python%%$'\n'*}"
    echo "The installer needs Python, and so does every gate it installs. Nothing was written."
    echo "Install it, or name the interpreter, and run the same command again:"
    echo "    PYTHON=/path/to/python $(q "$0") --target $(q "$TARGET") $(given_options)"
  } >&2
  exit 1
fi

# The one file of the project's own that the installer writes into. Read-only, it
# ended the run in the middle, with the same consequence.
ATTRIBUTES_MARK='>>> starter-kit registries >>>'
if [ -f "$TARGET/.gitattributes" ] && [ ! -w "$TARGET/.gitattributes" ] && ! declined .gitattributes \
   && ! grep -qF "$ATTRIBUTES_MARK" "$TARGET/.gitattributes" 2>/dev/null; then
  {
    echo "ERROR: $TARGET/.gitattributes cannot be written, and the installer"
    echo "adds its registry block to it. Nothing was written. Make the file writable, or list it in"
    echo "$DECLINE_LIST, and run the same command again."
  } >&2
  exit 1
fi

# Where another platform runs the project's CI, GitHub's workflow would lie
# there unread, and the coverage gate would take it for the CI. The kit's own
# weekly workflows say nothing about who runs it.
SCHEDULE_WORKFLOW=.github/workflows/agent-feedback.yml
NOTICE_WORKFLOW=.github/workflows/kit-upgrade-notice.yml
OTHER_CI=""; _github_ci=0
for _p in "$TARGET"/.github/workflows/*.yml "$TARGET"/.github/workflows/*.yaml; do
  case "${_p#"$TARGET"/}" in "$SCHEDULE_WORKFLOW"|"$NOTICE_WORKFLOW") ;; *) if [ -e "$_p" ]; then _github_ci=1; fi ;; esac
done
if [ "$_github_ci" -eq 0 ]; then
  for _p in .gitlab-ci.yml bitbucket-pipelines.yml azure-pipelines.yml Jenkinsfile .circleci/config.yml; do
    if [ -e "$TARGET/$_p" ]; then OTHER_CI="$_p"; break; fi
  done
fi

# The weekly digest runs with nobody watching and posts to the issue tracker,
# so it is installed only when the adopter chooses it: the flag, or yes to this
# question. Asked at a terminal, on a first install, when the workflow is not
# already there and not declined; run from an agent there is nobody to ask, and
# it stays out unless the flag says otherwise.
if [ "$WITH_SCHEDULE" -eq 0 ] && [ -t 0 ] && [ -z "$OTHER_CI" ] && [ ! -e "$TARGET/$SCHEDULE_WORKFLOW" ] \
   && [ ! -f "$TARGET/scripts/registry_tool.py" ] && ! declined "$SCHEDULE_WORKFLOW"; then
  _proposals=""
  if [ "$TOOL" = claude ]; then
    _proposals=$'; with an ANTHROPIC_API_KEY or CLAUDE_CODE_OAUTH_TOKEN\nsecret a Claude model reads the repository there and adds the coach\'s proposals'
  fi
  printf "Install a weekly agent-feedback digest (%s)? It posts the week's\nAgent-Feedback lines to an issue%s.\nIt never changes the repository. [y/N]: " "$SCHEDULE_WORKFLOW" "$_proposals"
  read -r _answer || _answer=""
  case "$_answer" in y|Y|yes|YES|Yes|j|J|ja|Ja) WITH_SCHEDULE=1 ;; esac
fi

# The upgrade notice is the other scheduled workflow: it lists the kit's release
# tags over the network and opens an issue when one is newer than the record. The
# kit itself stays offline, so this is installed on the same terms as the
# digest: the flag, or yes to a question at a terminal.
if [ "$WITH_NOTICE" -eq 0 ] && [ -t 0 ] && [ -z "$OTHER_CI" ] && [ ! -e "$TARGET/$NOTICE_WORKFLOW" ] \
   && [ ! -f "$TARGET/scripts/registry_tool.py" ] && ! declined "$NOTICE_WORKFLOW"; then
  printf "Install a weekly check for a newer kit (%s)? It lists the kit's release\ntags over the network and opens an issue when one is newer than this install records.\nIt never changes the repository. [y/N]: " "$NOTICE_WORKFLOW"
  read -r _answer || _answer=""
  case "$_answer" in y|Y|yes|YES|Yes|j|J|ja|Ja) WITH_NOTICE=1 ;; esac
fi

# A copy that failed ends the run. The callers below write `install_file … || true`,
# and that switches `set -e` off inside the function: the run used to go on, list
# the file under "Installed" and end with exit status 0.
not_written() { # $1 = target-relative path; $2 = "mine" where the file was here before this run
  local _entry _new=""
  # Half a file would be kept as the project's own by the next run.
  [ "${2:-}" = mine ] || rm -rf "${TARGET:?}/$1" 2>/dev/null || true
  for _entry in ${INSTALLED[@]+"${INSTALLED[@]}"}; do
    case "$_entry" in ".gitattributes (registry block"*) ;; *) _new="$_new    $_entry"$'\n' ;; esac
  done
  {
    echo "ERROR: could not write $1 in $TARGET. The line above says why."
    echo "The install stopped there and is not complete."
    [ "${2:-}" != mine ] || echo "Half of the kit's block may stand at the end of $1: take it out again first."
    if [ -n "$_new" ]; then
      echo "This run had created:"; printf '%s' "$_new"
      echo "Remove the cause and these files, then run the same command again."
    else
      echo "No other file was created. Remove the cause, then run the same command again."
    fi
  } >&2
  exit 1
}

install_file() { # $1 = kit-relative src, $2 = target-relative dst, $3 = "x" for executable
  local src="$KIT_DIR/$1" dst="$TARGET/$2"
  if there "$dst"; then
    SKIPPED+=("$2 (already exists — left untouched)")
    return 1
  fi
  if declined "$2"; then
    SKIPPED+=("$2 (declined in $DECLINE_LIST)")
    return 1
  fi
  { mkdir -p "$(dirname "$dst")" && cp "$src" "$dst"; } || not_written "$2"
  if [ "${3:-}" = "x" ]; then chmod +x "$dst" || not_written "$2"; fi
  INSTALLED+=("$2")
  return 0
}

retarget_rule_links() { # $1 = target-relative file: rewrite .claude/rules/ links for non-claude layouts
  local f="$TARGET/$1" rules=docs/agent-rules
  if [ "$1" = .github/copilot-instructions.md ]; then rules="../$rules"; fi
  [ -f "$f" ] || return 0
  sed -i.bak "s|\\.claude/rules/|$rules/|g" "$f" && rm -f "$f.bak"
}

install_dir() { # $1 = kit-relative src dir, $2 = target-relative dst dir
  # Not a folder without a file in it: a run that could not write one leaves that.
  if [ -L "$TARGET/$2" ] || [ -n "$(find "$TARGET/$2" ! -type d 2>/dev/null | sed -n 1p)" ]; then
    SKIPPED+=("$2 (already exists — left untouched)")
    return 1
  fi
  if declined "$2"; then
    SKIPPED+=("$2/ (declined in $DECLINE_LIST)")
    return 1
  fi
  install_tree "$1" "$2"  # file by file: the decline list may name one of them
}

install_tree() { # $1 = kit-relative src dir, $2 = target-relative dst dir
  # Unlike install_dir, this merges into an existing directory instead of
  # skipping it: a repo may already have docs/ or scripts/, and the fragment
  # skeleton still needs to land inside. Individual files are never overwritten.
  local src="$KIT_DIR/$1" dst="$TARGET/$2" rel
  [ -d "$src" ] || return 0
  local any=1
  while IFS= read -r file; do
    rel="${file#"$src"/}"
    if there "$dst/$rel"; then
      SKIPPED+=("$2/$rel (already exists — left untouched)")
    elif declined "$2/$rel"; then
      SKIPPED+=("$2/$rel (declined in $DECLINE_LIST)")
    else
      { mkdir -p "$(dirname "$dst/$rel")" && cp "$file" "$dst/$rel"; } || not_written "$2/$rel"
      INSTALLED+=("$2/$rel")
      any=0
    fi
  # The suites that test this installer stay in the kit: a repository it
  # installs into has no bootstrap.sh for them to run.
  done < <(find "$src" -type f ! -name '*.pyc' ! -path '*/__pycache__/*' \
             ! -name 'test-bootstrap-rerun.sh' ! -name 'test-brownfield-adoption.sh' \
             ! -name 'test-upgrade.sh' ! -name 'test-graph-hooks.sh' \
             ! -name 'test-kit-status.sh')
  return $any
}

# One decision per tool — where the constitution goes, where rule files go and
# where skills go — then one install line per rule and skill. A new default
# rule is one entry in DEFAULT_RULES rather than one edit per tool arm;
# test-bootstrap-rerun.sh checks that every shipped rule lands for every tool.
# Codex, Cursor and GitHub Copilot all load .agents/skills/<name>/SKILL.md
# themselves (ADR-0027); Claude Code reads .claude/skills/ and not that one.
case "$TOOL" in
  claude)        CONSTITUTION=CLAUDE.md;                       RULES_DIR=.claude/rules;    SKILLS_DIR=.claude/skills ;;
  agents|cursor) CONSTITUTION=AGENTS.md;                       RULES_DIR=docs/agent-rules; SKILLS_DIR=.agents/skills ;;
  copilot)       CONSTITUTION=.github/copilot-instructions.md; RULES_DIR=docs/agent-rules; SKILLS_DIR=.agents/skills ;;
esac
# Claude Code reads a constitution at the root and one in .claude/, and both
# where both are there. A project that keeps its own in .claude/ has one: the
# template at the root would be a second, loaded beside it in every session.
if [ "$TOOL" = claude ] && [ ! -e "$TARGET/CLAUDE.md" ] && [ -f "$TARGET/.claude/CLAUDE.md" ]; then
  CONSTITUTION=.claude/CLAUDE.md
fi
DEFAULT_RULES=(working-principles documentation comments-and-annotations versioning-and-changelog)
# The registry tool is the kit's own file and nothing else's, so finding it
# already here is what tells a re-run from a first install. An existing
# constitution does not: a repository can have one and never have seen the kit.
HAD_KIT=0
if [ -e "$TARGET/scripts/registry_tool.py" ]; then HAD_KIT=1; fi
# Read before the first write: afterwards the user's unfinished work stands
# among the installed files, and `git add -A` commits both.
UNFINISHED="$(git -C "$TARGET" -c core.quotePath=false status --porcelain 2>/dev/null || true)"

# The constitution links its rules as .claude/rules/…; every other layout keeps
# them under docs/agent-rules/, so the links are rewritten on those tools.
NEW_CLAUDE_MD=0
IMPORTED_AGENTS=0
if install_file constitution.md.template "$CONSTITUTION"; then
  if [ "$TOOL" != claude ]; then
    retarget_rule_links "$CONSTITUTION"
  else
    NEW_CLAUDE_MD=1
    # Claude Code reads AGENTS.md by itself only while there is no CLAUDE.md:
    # without this line, adding one switches the project's own file off.
    if [ -f "$TARGET/AGENTS.md" ]; then
      printf '\n%s\n\n%s\n\n%s\n' '## AGENTS.md' \
        'What AGENTS.md says holds here too. Claude Code reads that file only through the next line:' \
        '@AGENTS.md' >> "$TARGET/$CONSTITUTION"
      IMPORTED_AGENTS=1
    fi
  fi
fi
# Was the comments rule here before this run? That, not the kit having been
# installed, is what decides about its project half below: the rule can be
# new to a repository that has had the kit for years, or has it in another
# tool's layout.
HAD_COMMENTS_RULE=0
if [ -e "$TARGET/$RULES_DIR/comments-and-annotations.md" ]; then HAD_COMMENTS_RULE=1; fi
# Which rules this run put in place. Only those may get a `paths:` header
# further down: a rule that was already here is the adopter's file.
RULES_NOW=" "
for rule in "${DEFAULT_RULES[@]}"; do
  if install_file "rules/$rule.md" "$RULES_DIR/$rule.md"; then RULES_NOW="$RULES_NOW$rule "; fi
done
installed_now() { case "$RULES_NOW" in *" $1 "*) return 0 ;; esac; return 1; }
# The project's half of the comments rule: what its pointers stand for here,
# and the markers this project's own tooling reads. A file of the project's,
# so that the rule itself stays the kit's and an upgrade can copy it. It is
# installed together with the rule that names it. Where the rule was already
# here, it is held back: that rule may have the adopter's rows inside it, and
# an unfilled template beside them would be loaded into every session and
# fail a `constitution` check the adopter chained into lint. The upgrade
# steps create the file there, as part of moving the rows.
if [ "$HAD_COMMENTS_RULE" -eq 1 ] && [ ! -e "$TARGET/$RULES_DIR/project-annotations.md" ] \
   && ! declined "$RULES_DIR/project-annotations.md"; then
  SKIPPED+=("$RULES_DIR/project-annotations.md (not added beside a comments rule that was already here — 'Upgrading an existing install', step 3, creates it)")
else
  install_file rules/project-annotations.md.template "$RULES_DIR/project-annotations.md" || true
fi
# A rule file is loaded into every session, so four of them keep only their
# imperative there and point at these for the worked examples and the gotcha
# write-ups. One location for every tool, outside the rules directory:
# read when the pointer is followed, never loaded by default.
install_tree rules/reference docs/rule-reference || true
# Before registries.json is written: where .agents/skills/ exists, init declares
# it to the graph tool.
install_file skills/prompt-enhancer/SKILL.md "$SKILLS_DIR/prompt-enhancer/SKILL.md" || true
install_dir skills/semver "$SKILLS_DIR/semver" || true
install_file skills/registry-entry/SKILL.md "$SKILLS_DIR/registry-entry/SKILL.md" || true
install_file skills/registry-conflict-triage/SKILL.md "$SKILLS_DIR/registry-conflict-triage/SKILL.md" || true
if [ "$TOOL" = claude ]; then
  install_file settings.json.template .claude/settings.json || true
  # `git add -A` in the main checkout would commit a worktree of a second
  # session as a repository inside this one. The project's own .gitignore is
  # never edited, so the line is in a file of its own.
  install_file claude-gitignore.template .claude/.gitignore || true
  # What actually loads is decided by Claude Code, not by this script: a header
  # it cannot parse is ignored in silence, and a session already running keeps
  # the rules it started with. The check is a skill because it has to run
  # inside a new session, and it ships on day 1 because nothing else would
  # ever report either of those.
  install_file skills/rule-load-check/SKILL.md .claude/skills/rule-load-check/SKILL.md || true
  # The typed links, handed to the agent instead of looked up by it: who cites
  # the file it just edited, and — once — a link that broke before the turn
  # ends. Claude Code only; it is that tool's hook protocol. settings.json
  # registers it, and a settings.json that was already here is never edited,
  # so the closing message says which entries to add.
  install_file hooks/workspace-graph.py .claude/hooks/workspace-graph.py x || true
fi
# --- shared append-only registries -----------------------------------------
# Tool-independent: this layer is git configuration, a generator and CI checks.
# It installs for every tool, and it is the reason a repo scaffolded from this
# kit can have two branches add registry entries and merge both cleanly from
# commit one, rather than discovering the problem once the registries are large
# and already cited.
install_file docs/DEBUGGING-KNOWLEDGE-BASE.md docs/DEBUGGING-KNOWLEDGE-BASE.md || true
install_tree docs/DEBUGGING-KNOWLEDGE-BASE.d docs/DEBUGGING-KNOWLEDGE-BASE.d || true
install_tree changelog.d changelog.d || true
install_file CHANGELOG.md.template CHANGELOG.md || true
install_file registry-id-duplicate-allowlist.template .registry-id-duplicate-allowlist || true
install_file ci-lint-coverage-allowlist.template .ci-lint-coverage-allowlist || true
install_file registry.mk registry.mk || true
if [ -n "$OTHER_CI" ]; then
  SKIPPED+=(".github/workflows/lint.yml (GitHub's, and this project's CI is $OTHER_CI)")
else
  install_file ci/lint.yml.template .github/workflows/lint.yml || true
fi
if [ "$WITH_SCHEDULE" -eq 1 ]; then
  install_file ci/agent-feedback.yml.template "$SCHEDULE_WORKFLOW" || true
  # The workflow skips the coach where the coach's file is not in the repository.
  if [ "$TOOL" = claude ] && [ "$WITH_META" -eq 0 ]; then
    install_file agents/agent-coach.md .claude/agents/agent-coach.md || true
  fi
fi
if [ "$WITH_NOTICE" -eq 1 ]; then
  install_file ci/kit-upgrade-notice.yml.template "$NOTICE_WORKFLOW" || true
fi
RERUN="$HAD_KIT"
install_file scripts/registry_tool.py scripts/registry_tool.py x || true
# Everything the kit runs starts Python through this launcher, never by a
# fixed name: `python3` is not Python on every machine (Windows has `python`
# and `py`, and a Store alias called python3 that is neither).
install_file scripts/python.sh scripts/python.sh x || true

# Makefile: only install the template where none exists. An existing Makefile
# is never edited — but the registry targets ship in registry.mk precisely so
# that adopting them is one `include` line, and the coverage gate fails loudly
# until the umbrella target actually reaches them.
# make reads the first of GNUmakefile, makefile and Makefile, and no other: beside
# one of the first two, the kit's file would lie there unread.
_own_makefile=""
for _mk in makefile GNUmakefile; do  # -ef: on a disk that ignores case, `makefile` is the Makefile
  if [ -e "$TARGET/$_mk" ] && ! [ "$TARGET/$_mk" -ef "$TARGET/Makefile" ]; then _own_makefile="$_mk"; fi
done
if [ -n "$_own_makefile" ]; then
  if there "$TARGET/Makefile"; then
    SKIPPED+=("Makefile (already exists — left untouched; make reads your $_own_makefile first)")
  else
    SKIPPED+=("Makefile (make reads your $_own_makefile, and would never read this one)")
  fi
  MAKEFILE_KEPT=1
elif ! install_file Makefile.template Makefile; then
  MAKEFILE_KEPT=1
fi

# .gitattributes is additive: later lines win for the same path, so appending
# the kit's block to an existing file is safe, and a marker keeps it idempotent.
# The template carries the same marker, so a fresh install is recognised on a
# re-run too.
if [ -f "$TARGET/.gitattributes" ]; then
  if grep -qF "$ATTRIBUTES_MARK" "$TARGET/.gitattributes"; then
    SKIPPED+=(".gitattributes (registry block already present)")
  elif declined .gitattributes; then
    SKIPPED+=(".gitattributes (declined in $DECLINE_LIST)")
  else
    {
      printf '\n# %s\n' "$ATTRIBUTES_MARK" \
        && grep -vE '^#|^$' "$KIT_DIR/gitattributes.template" \
        && printf '# <<< starter-kit registries <<<\n'
    } >> "$TARGET/.gitattributes" || not_written .gitattributes mine
    INSTALLED+=(".gitattributes (registry block appended to your existing file)")
  fi
else
  install_file gitattributes.template .gitattributes || true
fi

# registries.json is WRITTEN FROM WHAT EXISTS, not copied from a template. On a
# brownfield repository that means an adr-tools directory of 0001-title.md
# files is declared as numeric/width 4/no prefix, and a knowledge base full of
# ISSUE-042 entries keeps its identifiers frozen — instead of the identifier
# gate rejecting every existing record on day one.
if there "$TARGET/registries.json"; then
  SKIPPED+=("registries.json (already exists — left untouched)")
elif declined registries.json; then
  SKIPPED+=("registries.json (declined in $DECLINE_LIST)")
elif [ ! -f "$TARGET/scripts/registry_tool.py" ]; then
  SKIPPED+=("registries.json (scripts/registry_tool.py, which writes it, is not installed)")
else
  ( cd "$TARGET" && "$KIT_DIR/scripts/python.sh" scripts/registry_tool.py init ) | sed 's/^/  init: /' \
    || not_written registries.json
  INSTALLED+=("registries.json (inferred from the repository's existing conventions)")
fi
install_file scripts/check-kb-shape.sh scripts/check-kb-shape.sh x || true
install_file scripts/check-registry-drift.sh scripts/check-registry-drift.sh x || true
install_file scripts/check-registry-ids.sh scripts/check-registry-ids.sh x || true
install_file scripts/check-ci-lint-coverage.sh scripts/check-ci-lint-coverage.sh x || true
# The link gate and its tool. Tool-independent like the registry gates: a typed
# link is a line of text, and resolving it needs only the files on disk. It
# ships on day one for the reason the registries do — every link written while
# nothing resolves it is a citation nobody will know has gone stale.
install_file scripts/graph_tool.py scripts/graph_tool.py x || true
install_file scripts/check-graph-links.sh scripts/check-graph-links.sh x || true
# The constitution's own check: its links name files that exist, and no
# template placeholder is left in it. A command the next steps name
# (`make constitution`), not a prerequisite of `lint`: it would fail a
# constitution that passed before, and that is the adopter's call to make.
install_file scripts/check-constitution.sh scripts/check-constitution.sh x || true
# Feedback to an agent, written where the work is reviewed and naming the
# artifact by its token, and the collector that groups it for the next change
# to that artifact. Day 1, every tool: a correction nobody wrote down cannot
# be recovered later, so waiting for the signal means never seeing it. The
# authors list ships naming nobody — the adopter says whose feedback counts.
install_file scripts/feedback_tool.py scripts/feedback_tool.py x || true
install_file agent-feedback-authors.template .agent-feedback-authors || true
install_tree scripts/tests scripts/tests || true

# The templates a workspace grows from. They used to stay in the kit, and a
# later session never sees the kit: its first rule, check script, skill or
# reviewer was rebuilt from memory, each time without some required part — the
# litmus test, the incident link, the reviewer's cross-cutting checks. They go
# to one directory every tool layout has in common. Not the rules directory:
# on Claude Code everything in it is loaded into every session. And every name
# begins with an underscore or ends in .template, which is what tells the link
# gate these are scaffolding and their <placeholders> are not citations.
#
# The templates name rule files as .claude/rules/…, so on the other layouts
# the path is rewritten — in the run that installs the file and in no other.
# On a re-run the template is the adopter's, and a file the installer skipped
# is a file it does not modify.
install_template() { # $1 = kit-relative src, $2 = name under docs/agent-templates/
  if install_file "$1" "docs/agent-templates/$2" && [ "$TOOL" != claude ]; then
    retarget_rule_links "docs/agent-templates/$2"
  fi
  return 0
}
install_template rules/_rule-template.md _rule-template.md
install_template scripts/check-convention.sh.template check-convention.sh.template
install_template skills/_template/SKILL.md _skill-template.md
install_template agents/_agent-template.md _agent-template.md
if [ "$TOOL" = claude ]; then
  # The SessionStart skeleton is a template too. Installed and registered, it
  # ran in every session, checked nothing and printed "toolchain ready" into
  # the session's context. A project copies it when sessions need environment
  # setup (guide § 3.7); its header carries the settings.json entry to add.
  install_template hooks/session-start.sh.template session-start.sh.template
fi

# The changelog rule is only correct once the registry layer is present, so it
# ships alongside it rather than with the default rules above.
if install_file rules/shared-registries.md "$RULES_DIR/shared-registries.md"; then RULES_NOW="${RULES_NOW}shared-registries "; fi

# --- load classes (Claude Code) --------------------------------------------
# Claude Code loads a rule with a `paths:` header when a matching file is read
# or edited, and a rule without one into every session. Three of the five
# rules are about particular files, and loading them everywhere cost every
# session several hundred lines it had no use for. The header is written here
# and not into the kit's rule files: those are one text for four tools, the
# registry paths differ per repository, and the source paths are the adopter's
# to name. The constitution keeps a one-line form of every rule, which is what
# holds before a bound rule has arrived.
registry_paths() { # $1 = all | changelog: the fragment directories and artifacts registries.json declares
  [ -f "$TARGET/registries.json" ] || return 0
  "$KIT_DIR/scripts/python.sh" -B - "$TARGET/registries.json" "$1" <<'PY' || true
import json, sys
try:
    with open(sys.argv[1], encoding="utf-8-sig") as fh:
        cfg = json.load(fh)
except (OSError, ValueError):
    sys.exit(0)
registries = cfg.get("registries") if isinstance(cfg, dict) else None
for registry in registries if isinstance(registries, list) else []:
    if not isinstance(registry, dict):
        continue
    if sys.argv[2] == "changelog" and registry.get("kind") != "changelog":
        continue
    for key, suffix in (("fragments", "/**"), ("output", "")):
        value = str(registry.get(key) or "").strip("/")
        # The same refusals as for --source-paths, silently: a path that
        # cannot be written into the header is left out of it.
        if value and not any(c in value for c in '"\\{}\n\r'):
            print(value + suffix)
PY
}
bind_rule() { # $1 = rule name, then its globs: write the header onto a rule this run installed
  # Seen globs are kept one per line: a glob may contain a space, and joined
  # by spaces "dir/**" would be found inside "src/my dir/**".
  local rule="$1" f="$TARGET/$RULES_DIR/$1.md" seen=$'\n' glob; shift
  {
    echo "---"; echo "paths:"
    for glob in "$@"; do
      case "$seen" in *$'\n'"$glob"$'\n'*) continue ;; esac
      seen="$seen$glob"$'\n'
      printf '  - "%s"\n' "$glob"
    done
    echo "---"; echo ""; cat "$f"
  } > "$f.tmp" && mv "$f.tmp" "$f"
  BOUND="$BOUND $rule"
}
BOUND=""
UNBOUND=""
if [ "$TOOL" = claude ]; then
  ALL_REGISTRY=(); CHANGELOG_REGISTRY=()
  while IFS= read -r _p; do [ -n "$_p" ] && ALL_REGISTRY+=("$_p"); done < <(registry_paths all)
  while IFS= read -r _p; do [ -n "$_p" ] && CHANGELOG_REGISTRY+=("$_p"); done < <(registry_paths changelog)
  # ${arr[@]+"${arr[@]}"}: bash 3.2 under `set -u` rejects an empty array.
  if installed_now shared-registries; then
    bind_rule shared-registries ${ALL_REGISTRY[@]+"${ALL_REGISTRY[@]}"} \
      registries.json registry.mk .gitattributes .registry-id-duplicate-allowlist
  fi
  if [ ${#SOURCE_GLOBS[@]} -gt 0 ]; then
    if installed_now comments-and-annotations; then
      bind_rule comments-and-annotations "${SOURCE_GLOBS[@]}" '.github/**' '.claude/hooks/**' Makefile registry.mk
    else
      UNBOUND="$UNBOUND comments-and-annotations"
    fi
    if installed_now versioning-and-changelog; then
      bind_rule versioning-and-changelog "${SOURCE_GLOBS[@]}" ${CHANGELOG_REGISTRY[@]+"${CHANGELOG_REGISTRY[@]}"}
    else
      UNBOUND="$UNBOUND versioning-and-changelog"
    fi
  fi
fi

# One fragment per change lives directly in changelog.d/, so there are no
# category directories to pre-create — the categories are headings inside each
# file, and the tool creates the directory itself on first use.
[ -d "$TARGET/changelog.d" ] || mkdir -p "$TARGET/changelog.d"

if [ "$WITH_META" -eq 1 ]; then
  install_dir skills/ai-engineering-workspace-audit "$SKILLS_DIR/ai-engineering-workspace-audit" || true
  install_file skills/workspace-graph/SKILL.md "$SKILLS_DIR/workspace-graph/SKILL.md" || true
  case "$TOOL" in
    claude)
      install_file agents/agent-coach.md .claude/agents/agent-coach.md || true
      # One file per run, not one file every run inserts into at the same line.
      # An install that has the single file from an earlier kit keeps it as its archive.
      install_file workspace-changelog/README.md .claude/workspace-changelog/README.md || true
      ;;
    *)
      install_file workspace-changelog/README.md docs/workspace-changelog/README.md || true
      ;;
  esac
fi

# Which kit this is: the last release in the kit's changelog and, from a
# checkout, the commit. Read only from the kit's own checkout: a bare copy of
# starter-kit/ inside a project sits in that project's repository, and its
# HEAD is not the kit's.
KIT_RELEASE=""; KIT_COMMIT=""; KIT_DIRTY=0
_kit_root="$(cd "$KIT_DIR/.." && pwd -P)"
if [ -f "$_kit_root/AGENTIC-ENGINEERING-GUIDE.md" ]; then
  KIT_RELEASE="$(sed -n '/^## \[[0-9]/{s/^## \[\([^]]*\)\].*/\1/p;q;}' "$_kit_root/CHANGELOG.md" 2>/dev/null || true)"
fi
if [ -n "$KIT_RELEASE" ] && [ "$(git -C "$_kit_root" rev-parse --show-toplevel 2>/dev/null || true)" = "$_kit_root" ]; then
  KIT_COMMIT="$(git -C "$_kit_root" rev-parse HEAD 2>/dev/null || true)"
  if [ -n "$KIT_COMMIT" ] && [ -n "$(git -C "$_kit_root" status --porcelain -- starter-kit 2>/dev/null || true)" ]; then
    KIT_DIRTY=1
  fi
fi
kit_version() {
  local commit
  if [ -z "$KIT_RELEASE" ]; then
    echo "Kit: version not recorded — this starter-kit/ is a copy without the kit's CHANGELOG.md beside it."
    return 0
  fi
  commit="$(printf '%s' "$KIT_COMMIT" | cut -c1-7)"
  if [ "$KIT_DIRTY" -eq 1 ]; then commit="$commit, with uncommitted changes"; fi
  echo "Kit: last release $KIT_RELEASE${commit:+, at commit $commit}"
}

# The record of that, in the target (ADR-0024). Written here on a first
# install and by `kit-status.sh --record` when an upgrade is finished, and by
# nothing else: a re-run adds files and upgrades none, so it must not move the
# record, and an install that has no record is not given one that guesses. It
# is a claim; kit-status.sh checks it against the files every time it reads it.
VERSION_RECORD=.starter-kit-version
RECORD_NOTE=""
if there "$TARGET/$VERSION_RECORD"; then
  SKIPPED+=("$VERSION_RECORD (already exists — left untouched)")
elif declined "$VERSION_RECORD"; then
  SKIPPED+=("$VERSION_RECORD (declined in $DECLINE_LIST)")
elif [ -z "$KIT_RELEASE" ]; then
  RECORD_NOTE=unknown-kit
elif [ "$HAD_KIT" -eq 1 ]; then
  RECORD_NOTE=existing-install
else
  {
    echo "# The starter kit this repository's agent workspace was last brought in line with."
    echo "# Written by the kit, not by hand: by bootstrap.sh on a first install, and by"
    echo "# \`kit-status.sh --record\` when an upgrade is finished. It is a claim, checked"
    echo "# against the files by:  make kit-status KIT=<path to a checkout of the kit>"
    echo "version: $KIT_RELEASE"
    echo "commit: ${KIT_COMMIT:-unknown}"
    echo "tool: $TOOL"
  } > "$TARGET/$VERSION_RECORD" || not_written "$VERSION_RECORD"
  INSTALLED+=("$VERSION_RECORD (kit $KIT_RELEASE${KIT_COMMIT:+, commit $(printf '%s' "$KIT_COMMIT" | cut -c1-7)}, tool $TOOL)")
fi

echo ""
echo "=== bootstrap: $TOOL → $TARGET ==="
kit_version
if [ ${#INSTALLED[@]} -gt 0 ]; then
  echo "Installed:"; printf '  + %s\n' "${INSTALLED[@]}"
fi
if [ ${#SKIPPED[@]} -gt 0 ]; then
  echo "Skipped:"; printf '  = %s\n' "${SKIPPED[@]}"
fi
# The gates change to the top of the repository and skip where it has no
# registries.json: in a package of a monorepo, a green lint and not one check.
_prefix="$(git -C "$TARGET" rev-parse --show-prefix 2>/dev/null || true)"
if [ -n "$_prefix" ]; then
  _top="$(git -C "$TARGET" rev-parse --show-toplevel)"
  _paths=""  # given for this folder: from the top, each begins with its name
  for _glob in ${SOURCE_GLOBS[@]+"${SOURCE_GLOBS[@]}"}; do _paths="${_paths:+$_paths,}$_prefix$_glob"; done
  echo ""
  echo "WARNING: ${_prefix%/} is not the top of its git repository. The gates look for"
  echo "  registries.json at the top and skip where there is none, so 'make lint' checks nothing"
  echo "  here, and GitHub reads .github/workflows/ only there. Remove what was installed here and"
  echo "  install at the top:"
  # Not --alongside-existing: that was agreed to for this folder, not for the top.
  echo "      $(q "$0") --target $(q "$_top") $(ALONGSIDE=0; SOURCE_PATHS="$_paths"; given_options)"
  echo "  or, where this folder is a project of its own, run 'git init' in it first."
fi
# What git ignores stays on this machine: the gates pass here and fail in the
# next clone. `*.d`, usual in C projects, hides both fragment directories.
# A match on a `!` pattern is an exception: that file is not ignored.
# One path behind a link, or in a submodule, ends git's reading of the whole list.
elsewhere() { # $1 = target-relative path: is it reached through one of the two?
  local d="${1%/}"
  while [ "${d%/*}" != "$d" ]; do
    d="${d%/*}"
    if [ -L "$TARGET/$d" ] || [ -e "$TARGET/$d/.git" ]; then return 0; fi
  done
  return 1
}
_ignored="$(printf '%s\n' ${INSTALLED[@]+"${INSTALLED[@]}"} ${SKIPPED[@]+"${SKIPPED[@]}"} | sed 's/ (.*//' \
  | while IFS= read -r _p; do if [ -e "$TARGET/$_p" ] && ! elsewhere "$_p"; then printf '%s\n' "$_p"; fi; done \
  | git -C "$TARGET" check-ignore -v --stdin 2>/dev/null \
  | awk -F '\t' '{ match($1, /:[0-9]+:/); at = substr($1, 1, RSTART + RLENGTH - 1); what = substr($1, RSTART + RLENGTH)
      if (what ~ /^!/) next
      if (!($1 in n)) { order[++rules] = $1; head[$1] = at " \047" what "\047 hides" }
      if (++n[$1] <= 3) head[$1] = head[$1] " " $2 }
      END { for (i = 1; i <= rules; i++) { r = order[i]; print head[r] (n[r] > 3 ? " and " (n[r] - 3) " more" : "") } }' || true)"
if [ -n "$_ignored" ]; then
  echo ""
  echo "WARNING: git ignores files of this install. They reach no commit, so 'make lint' passes"
  echo "  here and fails in the next clone:"
  printf '%s\n' "$_ignored" | sed 's/^/      /'
  echo "  Take the line out, or add an exception below it for each directory it hides, such as"
  echo "  '!changelog.d/'."
fi
# Without core.fileMode, usual on Windows, `git add` records a script as
# not executable, and 'make lint' in CI ends with "Permission denied".
if [ "$(git -C "$TARGET" config --bool core.fileMode 2>/dev/null || true)" = false ] && [ ${#INSTALLED[@]} -gt 0 ]; then
  _scripts=""
  for _p in "${INSTALLED[@]}"; do
    case "$_p" in *.sh|*.py) if [ -x "$TARGET/$_p" ]; then _scripts="$_scripts $_p"; fi ;; esac
  done
  if [ -n "$_scripts" ]; then
    echo ""
    echo "Before you commit: git does not record the executable bit in this checkout (core.fileMode"
    echo "  is false), and CI cannot run the scripts without it. This records it:"
    echo "      git -C $(q "$TARGET") add --chmod=+x$_scripts"
  fi
fi
open_env() { # the .env files that no commit holds and git does not ignore, staged ones too, one per line
  { git -C "$TARGET" -c core.quotePath=false ls-files --others --exclude-standard -- '.env' '.env.*' '*/.env' '*/.env.*'
    git -C "$TARGET" -c core.quotePath=false diff --cached --relative --name-only --diff-filter=A -- '.env' '.env.*' '*/.env' '*/.env.*'
  } 2>/dev/null | grep -vE '\.env\.(example|sample|template)"?$' || true  # git still quotes a name with a " or a tab in it
}
_env="$(open_env | sed 's/^/?? /')"
if [ -n "$_env" ]; then UNFINISHED="$(printf '%s\n' "$UNFINISHED" | grep -vxF "$_env" || true)"; fi
if [ "$RERUN" -eq 0 ] && [ -n "$UNFINISHED" ]; then
  echo ""
  echo "WARNING: these files had changes before this run that are not committed. Commit or stash them"
  if [ -n "$_env" ]; then
    echo "  first, and only them, or the commit of this install takes them in. Leave every .env file out"
    echo "  of that commit, also one inside a folder named here:"
  else
    echo "  first, and only them, or the commit of this install takes them in:"
  fi
  printf '%s\n' "$UNFINISHED" | sed -n '1,10s/^/      /p'
  _more=$(( $(printf '%s\n' "$UNFINISHED" | wc -l) - 10 ))
  if [ "$_more" -gt 0 ]; then echo "      and $_more more"; fi
fi
if ! command -v make >/dev/null 2>&1; then
  echo ""
  echo "WARNING: there is no 'make' on this machine, and the steps below run through it. Install"
  echo "  it first. Git Bash on Windows comes without it."
fi
echo ""
echo "Next steps:"
# Numbered as they apply here, in an order that works from top to bottom: a
# target a step runs exists before that step.
_step=0
step() { _step=$((_step + 1)); echo "  $_step. $1"; }
kept() { # $1 = target-relative path: was this file here before this run?
  local _entry
  for _entry in ${SKIPPED[@]+"${SKIPPED[@]}"}; do
    case "$_entry" in "$1 (already exists"*) return 0 ;; esac
  done
  return 1
}
say_makefile() {
  local _dry_lint _unchained _gate
  [ "$MAKEFILE_KEPT" -eq 1 ] || return 0
  # Capture before matching: `grep -q` exits at its first hit, and under
  # `pipefail` the SIGPIPE that kills `make` becomes the pipeline's status, so
  # a correctly chained lint target would be reported to the user as unchained.
  _dry_lint="$(make -n -C "$TARGET" lint 2>/dev/null || true)"
  # Every gate, not the first one: a Makefile that chained the gates of an
  # older kit reaches some of them, and the one it misses is the news.
  _unchained=""
  for _gate in registry-drift registry-ids kb-shape graph-links ci-lint-coverage; do
    [ -f "$TARGET/scripts/check-$_gate.sh" ] || continue  # declined
    if [ "${_dry_lint#*check-$_gate.sh}" = "$_dry_lint" ]; then _unchained="$_unchained $_gate"; fi
  done
  if [ -z "$_unchained" ]; then
    echo "  Your ${_own_makefile:-Makefile} was left untouched, and 'make lint' already reaches every gate."
    return 0
  fi
  step "Connect the kit's gates to your ${_own_makefile:-Makefile}. Its 'make lint' does not reach:$_unchained"
  # By what it prints: a rule for every name, '%:', answers for a target that is not there.
  case "$(make -n -C "$TARGET" registry-drift 2>/dev/null || true)" in
    *check-registry-drift.sh*) echo "     Add this line at the end of it:" ;;
    *) echo "     Add these two lines at the end of it (registry.mk was installed beside it):"
       echo "         include registry.mk" ;;
  esac
  echo "         lint:$_unchained"
  echo "     The 'lint' line you have stays as it is: make runs what both lines name. If it does not"
  echo "     run your tests, your linter and your type check, put their targets on the new line too:"
  echo "     a CI job that runs 'make lint' runs nothing else."
}
# With options and beside other targets too; `make -C web lint` is another folder's.
a_workflow_runs_lint() {
  cat "$TARGET"/.github/workflows/*.y*ml 2>/dev/null \
    | grep -E '(^|[^[:alnum:]_.-])g?make([[:space:]]+[^[:space:];&|]+)*[[:space:]]+lint([^[:alnum:]_.-]|$)' \
    | grep -vE '(^|[^[:alnum:]_.-])g?make([[:space:]]+[^[:space:];&|]+)*[[:space:]]+(-[[:alnum:]]*[Cfn]|--(directory|file|makefile))' >/dev/null
}
# GitHub names a check after the job's `name:`, or else its key; a matrix and a
# called workflow add to that name. Prints each other workflow with a check `lint`.
other_lint_jobs() {
  local _w
  for _w in "$TARGET"/.github/workflows/*.yml "$TARGET"/.github/workflows/*.yaml; do
    [ -f "$_w" ] && [ "${_w##*/}" != lint.yml ] || continue
    awk '
      function job_ends() { if (name == "lint" && !longer) hit = 1; name = "" }
      /^[ \t\r]*(#|$)/ { next }
      /^[^ ]/ { job_ends(); in_jobs = ($1 ~ /^jobs:/); key = 0; next }
      !in_jobs { next }
      { match($0, /^ +/); word = $1; gsub(/[\042\047:\r]/, "", word) }
      !key { key = RLENGTH }
      RLENGTH == key { job_ends(); name = word; longer = 0; field = 0; next }
      !field { field = RLENGTH }
      RLENGTH == field && word == "name" { name = $0; sub(/^ *name:/, "", name); sub(/ #.*$/, "", name); gsub(/[\042\047 \r]/, "", name) }
      RLENGTH == field && (word == "strategy" || word == "uses") { longer = 1 }
      END { job_ends(); exit !hit }' "$_w" && printf '%s\n' "${_w#"$TARGET"/}"
  done
  return 0
}
say_adopt() {
  local _file _reg
  for _file in CHANGELOG.md docs/DEBUGGING-KNOWLEDGE-BASE.md; do
    # Only a file that was kept AND is still hand-maintained needs adopting. A
    # re-run keeps the files an earlier run generated, and those already carry
    # the generated region.
    kept "$_file" && ! grep -q 'BEGIN GENERATED:' "$TARGET/$_file" 2>/dev/null || continue
    _reg=changelog; [ "$_file" = CHANGELOG.md ] || _reg=debugging-kb
    # A registry the project took out of registries.json has nothing to adopt.
    grep -q "\"name\"[[:space:]]*:[[:space:]]*\"$_reg\"" "$TARGET/registries.json" 2>/dev/null || continue
    step "Move the entries of your $_file into files of their own, one per entry:"
    echo "         ./scripts/python.sh scripts/registry_tool.py adopt --registry $_reg"
    echo "     No entry is lost and every identifier stays. The drift gate fails until this is done."
    echo "     From then on nobody types into $_file. Find what still tells people to, and"
    echo "     correct it if the user agrees:"
    echo "         git grep -n '${_file##*/}' -- '*.md'"
  done
}
say_settings() {
  local _own="$TARGET/.claude/settings.json"
  [ "$TOOL" = claude ] && [ -f "$_own" ] || return 0
  if ! grep -q 'Read(.*\.env' "$_own"; then
    step "Keep Claude Code from reading .env files, if the user agrees: .claude/settings.json is theirs"
    echo "     and was left untouched. Add this entry to it. Where the file has a \"permissions\" object"
    echo "     already, put the \"deny\" list into that one: of two, only the last counts. Where it has a"
    echo "     \"deny\" list, add only the rules, in this order (guide § 3.7 says what gets past them):"
    echo '         "permissions": {"deny": ["Read(.env)", "Read(.env.*)", "Read(!.env.example)", "Read(!.env.sample)", "Read(!.env.template)"]}'
  fi
  grep -q 'workspace-graph.py' "$_own" && return 0
  step "Register the workspace-graph hook in .claude/settings.json, if the user agrees: the file is"
  echo "     theirs and was left untouched. The hook tells the agent what cites a file it edits, and"
  echo "     holds a turn once when a typed link broke. Add these two entries inside \"hooks\""
  echo "     (the whole file to compare with: $KIT_DIR/settings.json.template):"
  echo '         "PostToolUse": [{"matcher": "Edit|Write|MultiEdit", "hooks": [{"type": "command", "command": "\"$CLAUDE_PROJECT_DIR\"/scripts/python.sh \"$CLAUDE_PROJECT_DIR\"/.claude/hooks/workspace-graph.py post-edit || true", "timeout": 20}]}],'
  echo '         "Stop": [{"hooks": [{"type": "command", "command": "\"$CLAUDE_PROJECT_DIR\"/scripts/python.sh \"$CLAUDE_PROJECT_DIR\"/.claude/hooks/workspace-graph.py stop || true", "timeout": 30}]}]'
}
say_worktrees() {
  # Asked of git, not of the file: a line in the project's own .gitignore does as well.
  [ "$TOOL" = claude ] && [ -f "$TARGET/.claude/.gitignore" ] \
    && git -C "$TARGET" rev-parse --git-dir >/dev/null 2>&1 \
    && ! git -C "$TARGET" check-ignore -q .claude/worktrees/x 2>/dev/null || return 0
  step "Keep the checkout of a second session out of your commits. Claude Code puts it in"
  echo "     .claude/worktrees/, which git does not ignore here: 'git add -A' would commit it as a"
  echo "     repository inside yours. Your .claude/.gitignore was left untouched. Add this line to it:"
  echo "         /worktrees/"
}
say_open_env() {
  # One 'git add -A' puts such a file into the history, and no gate would say so.
  local _env
  _env="$(open_env)"
  [ -n "$_env" ] || return 0
  step "Before you commit, add these files to .gitignore if they hold real values. git does not"
  echo "     ignore them, so 'git add -A' would commit them. A staged one needs 'git rm --cached' too:"
  printf '%s\n' "$_env" | sed 's/^/         /'
}
say_agents_md() {
  local _nested
  [ "$NEW_CLAUDE_MD" -eq 1 ] || return 0
  if [ "$IMPORTED_AGENTS" -eq 1 ]; then
    echo "     - AGENTS.md: Claude Code reads it by itself only while there is no CLAUDE.md, so the new"
    echo "       CLAUDE.md brings it in: its last line is '@AGENTS.md'. Keep that line, and leave out of"
    echo "       CLAUDE.md what AGENTS.md already says."
  fi
  _nested="$(git -C "$TARGET" ls-files '*/AGENTS.md' 2>/dev/null | sed -n '1,5p' || true)"
  if [ -n "$_nested" ]; then
    echo "     - The AGENTS.md of a subdirectory: with a CLAUDE.md above it, Claude Code does not read it"
    echo "       by itself either. If the user agrees, put a CLAUDE.md with the one line '@AGENTS.md'"
    echo "       beside each of these (at most five are listed):"
    printf '%s\n' "$_nested" | sed 's/^/           /'
  fi
}
say_authors() {
  # An authors list with no entry makes the feedback channel inert, on a first
  # install and on the re-run that brought the list in. Said while it is empty.
  [ -f "$TARGET/.agent-feedback-authors" ] \
    && ! grep -qv '^[[:space:]]*\(#.*\)\{0,1\}$' "$TARGET/.agent-feedback-authors" || return 0
  echo "     - .agent-feedback-authors names nobody yet, so 'make agent-feedback' reads no one's"
  echo "       Agent-Feedback lines. List the people whose review you would accept for a rule"
  echo "       change: a commit email or a comment login per line. Ask for them; never take them"
  echo "       from the history."
}

if [ "$RERUN" -eq 1 ]; then
  # A re-run is read by someone adding the Level-4 layer or moving to a newer
  # kit. The first-install steps are done, and repeating them hides the one
  # thing this reader needs to know.
  echo "  This repository already had the kit, so this run only ADDED what was missing"
  echo "  (the 'Installed' list above, if any). No file that was already here was changed —"
  echo "  not your rules, and not the kit's own scripts."
  step "To move those to this version of the kit, follow 'Upgrading an existing install'"
  echo "     in $KIT_DIR/README.md. Which kit this repository records, what this one"
  echo "     has that it lacks, and the changelog entries in between:"
  echo "         $(q "$KIT_DIR/kit-status.sh") --target $(q "$TARGET")"
  if [ "$RECORD_NOTE" = existing-install ]; then
    echo "     $VERSION_RECORD was NOT written. This repository had the kit before this run, and"
    echo "     the run replaced none of its files, so a record naming this kit would be false. The"
    echo "     report above names the release the files match; the last upgrade step,"
    echo "     'kit-status.sh --record', writes the record once the files bear it out."
  fi
  if [ ${#INSTALLED[@]} -gt 0 ]; then
    step "Is a path under 'Installed' one you had deleted on purpose? This run could not know."
    echo "     Delete it again and add the path to $DECLINE_LIST at the repository root —"
    echo "     one per line, '# reason' after it; a directory covers everything beneath it. The"
    echo "     installer then leaves it out, on every later run."
  fi
  say_makefile; say_adopt; say_settings; say_worktrees
  _open="$(say_agents_md; say_authors)"
  if [ -n "$_open" ]; then step "Fill in what only this project can supply:"; echo "$_open"; fi
  step "Run 'make lint'."
  say_open_env
else
  if [ -f "$_kit_repo/INSTALLING.md" ]; then
    echo "  Installed by an agent? Go on after step 5, 'Run the installer', of"
    echo "  $_kit_repo/INSTALLING.md:"
    echo "  what to ask the user, what to fill in, the checks and the report."
  fi
  say_makefile; say_adopt
  step "Fill in what only this project can supply:"
  if kept "$CONSTITUTION"; then
    # Off Claude Code an agent opens a rule because the constitution links it. One
    # the project already had does not link the kit's, so nobody would open them.
    _unlinked=""
    if [ "$TOOL" != claude ]; then
      for _r in "$TARGET/$RULES_DIR"/*.md; do
        [ -f "$_r" ] || continue
        grep -qF "agent-rules/$(basename "$_r")" "$TARGET/$CONSTITUTION" || _unlinked="$_unlinked $(basename "$_r")"
      done
    fi
    echo "     - $CONSTITUTION was already here and was left untouched. Compare it with the kit's"
    echo "       $KIT_DIR/constitution.md.template"
    echo "       and propose to the user what it lacks for an agent. Change it only if they agree."
    echo "       It may lack the section 'Debugging', which says to search the knowledge base first."
    if [ "$TOOL" != claude ]; then
      echo "       It may lack the rows under 'Non-Negotiable Rules'. This tool loads no rule file by itself,"
      echo "       so a rule's row is all a session has until it opens the file."
    elif [ -n "$BOUND" ]; then
      echo "       It may lack the rows, under 'Non-Negotiable Rules', of the rules that load only when a"
      echo "       matching file is read. Until then the row is all a session has:$BOUND."
    fi
    if [ -n "$_unlinked" ]; then
      echo "       It links none of these rules, so no session reads them. Link each from it:"
      for _n in $_unlinked; do echo "           $RULES_DIR/$_n"; done
    fi
  elif [ -f "$TARGET/$CONSTITUTION" ]; then
    echo "     - $CONSTITUTION: replace every <placeholder> with what this project has, and delete each"
    echo "       row it has nothing for. Run a command before you write it down. Do not run one that"
    echo "       deploys, publishes, deletes data or changes a database: read what it does, and write"
    echo "       'not run, ask first' beside it."
  fi
  say_agents_md
  if [ "$MAKEFILE_KEPT" -eq 0 ]; then
    echo "     - Makefile, under 'test:': the command that runs this project's own tests. Until it is"
    echo "       there, 'make test' fails and CI runs none of them. Its linter and its type check get"
    echo "       a target each, named on the 'lint:' line: a CI job that runs 'make lint' runs nothing"
    echo "       else."
  fi
  if kept .github/workflows/lint.yml && ! a_workflow_runs_lint; then
    echo "     - .github/workflows/lint.yml was already here, and no workflow runs 'make lint', so no"
    echo "       CI runs the kit's gates. Have one that starts on a pull request run 'make lint', after"
    echo "       the steps that set up Python 3 and what your project's tests need."
  fi
  case " ${INSTALLED[*]:-} " in
    *" .github/workflows/lint.yml "*)
      echo "     - .github/workflows/lint.yml, above 'make lint': the step that installs what your project"
      echo "       needs for its tests ('npm ci', for instance). A CI run starts from a clean clone."
      other_lint_jobs | while IFS= read -r _w; do
        echo "     - $_w has a job named 'lint' too. GitHub tells required checks"
        echo "       apart by the job's name alone, so the two can block a merge. Rename one of them. Or"
        echo "       take the steps of the kit's lint.yml over into yours, delete that file and list"
        echo "       .github/workflows/lint.yml in $DECLINE_LIST."
      done ;;
  esac
  if [ -n "$OTHER_CI" ]; then
    echo "     - $OTHER_CI: add a job that runs 'make lint' for every pull or merge request. It needs"
    echo "       git, make and Python 3, and what your project's tests need. The kit's own workflow is"
    echo "       for GitHub and was left out. The job for GitLab: 'CI on another platform' in"
    echo "       $KIT_DIR/README.md."
  fi
  if [ -f "$TARGET/$RULES_DIR/project-annotations.md" ]; then
    echo "     - $RULES_DIR/project-annotations.md: the two '<fill in: …>' in it (what a ticket"
    echo "       reference looks like here, and which markers your own tooling reads out of comments),"
    echo "       and whether its four other answers are true here. The comments rule it belongs to is"
    echo "       used as shipped. How: 'Adopting the comments-and-annotations rule' in"
    echo "       $KIT_DIR/README.md."
  fi
  say_authors
  say_settings; say_worktrees
  step "Check it. Both commands must end without an error:"
  echo "         make constitution"
  echo "         make lint"
  echo "     The first names every template <placeholder> that is still open, and every link to a file"
  echo "     that does not exist. The second runs the kit's gates and looks at neither."
  echo "     Once now, and after an upgrade: 'make registry-test', the kit's own tests."
  say_open_env
  if [ -n "$OTHER_CI" ]; then
    step "Commit on a branch. Once its pull or merge request is open, look at the run of that job."
    echo "     It must have completed and succeeded: a job in a file is not a run. Then make it required"
    echo "     for a merge: only that keeps out a change CI did not check."
  else
    step "Commit on a branch. Once its pull request is open, look at the CI run:"
    echo "         gh run list --workflow lint.yml --limit 5"
    echo "     It must show a completed run that succeeded. No run, or one that ends within seconds,"
    echo "     checked nothing: a workflow file is not a run. The workflow starts on a pull request and"
    echo "     on a push to main or master, not on a push of another branch. Then make 'lint' a required"
    echo "     status check on the default branch: only that keeps out a pull request CI did not check."
  fi
fi
say_later() {
  local _kept_kit _s _p
  if [ "$RERUN" -eq 0 ]; then
    echo "  - More skills: $KIT_DIR/skills/common-catalog.md"
    echo "    names ones worth writing or porting, each with its time. It is in the kit, not in this repository."
    echo "  - A skill in $SKILLS_DIR/ that your team also has from elsewhere, for example from a plugin:"
    echo "    delete the kit's copy and list its path in $DECLINE_LIST, with '# reason' after it."
    echo "    Otherwise a later run of this installer puts it back."
    echo "  - A rule, check script, skill or reviewer of your own: the templates are in"
    echo "    docs/agent-templates/. The table in the documentation rule says when each is due and what"
    echo "    it must carry."
  fi
  if [ -f "$TARGET/$SCHEDULE_WORKFLOW" ]; then
    echo "  - $SCHEDULE_WORKFLOW posts a weekly digest of the Agent-Feedback lines to an issue."
    echo "    GitHub runs it from the default branch only."
    if [ -f "$TARGET/.claude/agents/agent-coach.md" ]; then
      echo "    For the coach's proposals on that issue, add an ANTHROPIC_API_KEY repository secret — or, to"
      echo "    use a Claude subscription instead, a CLAUDE_CODE_OAUTH_TOKEN secret from 'claude setup-token'."
      echo "    The key wins where both are set. That token is the person's who made it: its usage limit is"
      echo "    theirs."
    else
      echo "    It posts the digest and nothing else: the coach is a Claude Code subagent, and its file is"
      echo "    not in this repository."
    fi
  elif [ -z "$OTHER_CI" ] && ! declined "$SCHEDULE_WORKFLOW"; then
    echo "  - A weekly digest of the Agent-Feedback lines on an issue: run this again with"
    echo "    --with-coach-schedule."
  fi
  if [ -f "$TARGET/$NOTICE_WORKFLOW" ]; then
    echo "  - $NOTICE_WORKFLOW checks once a week whether the kit has a release newer than"
    echo "    $VERSION_RECORD records, and opens an issue when it does. It lists tag names over"
    echo "    the network and runs none of the kit's code. GitHub runs it from the default branch only."
  elif [ -n "$OTHER_CI" ]; then
    echo "  - Whether there is a newer kit: make kit-status KIT=<kit checkout>."
  elif ! declined "$NOTICE_WORKFLOW"; then
    echo "  - A weekly check for a newer kit, as an issue when there is one: run this again with"
    echo "    --with-upgrade-notice. Offline, at any time: make kit-status KIT=<kit checkout>."
  fi
  if [ "$WITH_META" -eq 0 ]; then
    echo "  - The Level-4 layer (agent-coach, workspace-audit, workspace-graph, workspace changelog): run"
    echo "    this again with --with-meta, once the workspace has grown (guide § 4.1 / § 5.2 / § 5.3)."
  fi
  if [ "$RERUN" -eq 0 ] && [ -f "$TARGET/$VERSION_RECORD" ]; then
    # Kit files that were here before the install stay the project's, and the
    # record does not make them the kit's: kit-status lists them as changed here.
    _kept_kit=""
    for _s in ${SKIPPED[@]+"${SKIPPED[@]}"}; do
      case "$_s" in
        *"already exists"*)
          _p="${_s%% (*}"
          case "$_p" in
            scripts/*.py|scripts/check-*.sh|scripts/python.sh|scripts/tests/*|registry.mk|docs/agent-templates/*|docs/rule-reference/*|.claude/hooks/workspace-graph.py|"$SKILLS_DIR"/*|.claude/agents/agent-coach.md|"$RULES_DIR"/*.md)
              [ "$_p" = "$RULES_DIR/project-annotations.md" ] || _kept_kit="$_kept_kit $_p" ;;
          esac ;;
      esac
    done
    if [ -n "$_kept_kit" ]; then
      echo "  - These kit files that were already here are yours and were left untouched. $VERSION_RECORD"
      echo "    names kit $KIT_RELEASE, and 'kit-status.sh' lists them as changed here:"
      for _p in $_kept_kit; do echo "        $_p"; done
      echo "    Merge the kit's version into each by hand if you want it."
    fi
  fi
}

_later="$(say_later)"
if [ -n "$_later" ]; then echo "  When you need it:"; echo "$_later"; fi
if [ "$RECORD_NOTE" = unknown-kit ]; then
  echo "  Note: $VERSION_RECORD was not written: this starter-kit/ is a copy without the kit's"
  echo "  CHANGELOG.md, so it cannot say which release it is. Install from a checkout of the kit"
  echo "  to get a record, or write one later with the kit's kit-status.sh --record."
fi
if [ "$KIT_DIRTY" -eq 1 ] && [ -z "$RECORD_NOTE" ] && [ "$RERUN" -eq 0 ]; then
  echo "  Note: the kit checkout has uncommitted changes under starter-kit/. $VERSION_RECORD names"
  echo "  its commit; 'make kit-status' will list the files that differ from that commit."
fi
# Two layouts in one project are two sets of the same instructions. Said, not
# stopped: the run may be meant. agents and cursor write the same files.
RECORDED_TOOL="$(sed -n 's/^tool:[[:space:]]*\([a-z]*\)[[:space:]]*$/\1/p' "$TARGET/$VERSION_RECORD" 2>/dev/null || true)"
case "$RECORDED_TOOL:$TOOL" in
  :*|"$TOOL:$TOOL"|agents:cursor|cursor:agents) ;;
  *)
    if [ ${#INSTALLED[@]} -gt 0 ]; then
      echo "  Note: this kit was installed for $RECORDED_TOOL ($VERSION_RECORD), and this run added the files"
      echo "  for $TOOL beside them. Nothing keeps the two sets the same. One set can serve both tools:"
      echo "  'Using two tools' in $KIT_DIR/README.md. To undo this run, delete what 'Installed' lists."
    fi ;;
esac
if [ "$TOOL" = claude ] && [ -n "$BOUND" ]; then
  echo "  Load classes: a rule with a 'paths:' header loads when Claude Code reads a matching file"
  echo "  or changes it with its Edit or Write tool, not when the shell changes it; every other"
  echo "  rule loads into every session. Bound by this run:$BOUND."
  if [ ${#SOURCE_GLOBS[@]} -eq 0 ]; then
    echo "  comments-and-annotations and versioning-and-changelog load into every session, because"
    echo "  where this project's source is was not given. To bind them, add a 'paths:' header to"
    echo "  each ('Load classes' in $KIT_DIR/README.md shows it), or"
    echo "  on a first install pass --source-paths 'src/**,scripts/**'."
  fi
  echo "  To see what really loads, start a NEW session and run the rule-load-check skill: a"
  echo "  header Claude Code cannot parse is ignored in silence, and a session that is already"
  echo "  running has been seen to keep the rules it started with."
fi
if [ "$TOOL" = claude ] && [ -n "$UNBOUND" ]; then
  echo "  --source-paths bound nothing for:$UNBOUND. A rule that was not installed by this"
  echo "  run — it was already here, or it is declined — is yours, and the installer does not"
  echo "  write into it. To bind one, add the 'paths:' header by hand ('Load classes' in"
  echo "  $KIT_DIR/README.md shows it)."
fi
if [ "$TOOL" != claude ] && [ -n "$SOURCE_PATHS" ]; then
  echo "  Note ($TOOL): --source-paths was ignored. The installer binds a rule to paths on Claude"
  echo "  Code only. Here the agent opens a rule because the constitution links to it."
fi
case "$TOOL" in
  cursor)
    echo "  Note (cursor): the kit's rules are in docs/agent-rules/, linked from AGENTS.md. Leave them"
    echo "  there: the installer and the upgrade tools look for them only there. For a rule of your"
    echo "  own that Cursor loads by path, use .cursor/rules/<name>.mdc (see Cursor's docs)."
    echo "  Grok Build's Terminal UI looks for a project's skills in .grok/skills/. To link them"
    echo "  there: mkdir -p .grok; [ -e .grok/skills ] || ln -s ../.agents/skills .grok/skills"
    ;;
esac
if [ "$TOOL" != claude ]; then
  echo "  Note ($TOOL): the skills are in $SKILLS_DIR/, which Codex, Cursor and GitHub Copilot load"
  echo "  themselves. Left out here, because the installer adds them for Claude Code only: the"
  echo "  rule-load-check skill, the workspace-graph hook ('make graph-impact NODE=…' answers what it"
  echo "  would have said), the deny rules for .env files in settings.json (here the constitution's"
  echo "  Secrets row is all there is) and .claude/.gitignore."
  [ "$TOOL" = cursor ] || echo "  To add the hook by hand: 'The same hook in Codex and in Copilot CLI' in $KIT_DIR/README.md"
  if [ "$WITH_META" -eq 1 ]; then
    echo "  Of the Level-4 layer the agent-coach subagent is left out for the same reason."
  fi
fi
