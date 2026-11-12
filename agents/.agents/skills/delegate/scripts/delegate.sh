#!/bin/bash
# delegate.sh — run one self-contained task on an external agent CLI.
# Supported agents: pi, codex, copilot. See ../SKILL.md for the workflow.
#
# Usage:
#   delegate.sh run --agent AGENT [--model M] [--thinking LEVEL] [--mode read|write]
#                   [--dir DIR] --brief FILE --out FILE [--timeout SECS]
#                   [--allow-protected] [--dry-run] [-- EXTRA_AGENT_ARGS...]
#   delegate.sh models [SEARCH]
#   delegate.sh check              (is this machine set up for delegation?)
#
# The brief is sent to the agent as its prompt. The agent's final message is
# written to --out; everything else it printed goes to <out>.log.
#
# Exit codes: 0 ok, 2 usage, 3 refused by the protected-path guard,
#             4 agent exited 0 but produced no result, 142 timed out,
#             anything else is the agent's own exit code.
#
# Kept compatible with macOS /bin/bash 3.2.

set -u

SKILL_DIR="$(cd "$(dirname "$0")/.." && pwd -P)"
# Shared files are meant to be synced between machines; the *.local files hold
# what differs per machine, are loaded second, and win.
CONFIG_FILE="${DELEGATE_CONFIG:-$SKILL_DIR/config.sh}"
LOCAL_CONFIG_FILE="${DELEGATE_LOCAL_CONFIG:-$SKILL_DIR/config.local.sh}"
MODELS_FILE="${DELEGATE_MODELS:-$SKILL_DIR/models.conf}"
LOCAL_MODELS_FILE="${DELEGATE_LOCAL_MODELS:-$SKILL_DIR/models.local.conf}"

# Defaults; config.sh and then config.local.sh override them.
TRUSTED_PROVIDERS=""
PROTECTED_PATHS=()
DEFAULT_TIMEOUT=1800
PI_DEFAULT_MODE="read"
CODEX_DEFAULT_MODE="read"
COPILOT_DEFAULT_MODE="read"
PI_EXTRA_ARGS=()
CODEX_EXTRA_ARGS=()
COPILOT_EXTRA_ARGS=()
# shellcheck disable=SC1090
[ -f "$CONFIG_FILE" ] && . "$CONFIG_FILE"
# shellcheck disable=SC1090
[ -f "$LOCAL_CONFIG_FILE" ] && . "$LOCAL_CONFIG_FILE"

fail() { local code="$1"; shift; echo "delegate: $*" >&2; exit "$code"; }

abs_dir() { (cd "$1" 2>/dev/null && pwd -P); }

conf_entries() { # prints "key<TAB>value<TAB>source"; a local entry replaces the shared one
  local f src
  for f in "$LOCAL_MODELS_FILE" "$MODELS_FILE"; do
    [ -f "$f" ] || continue
    src="shared"; [ "$f" = "$LOCAL_MODELS_FILE" ] && src="local"
    awk -v src="$src" '
      /^[[:space:]]*#/ || !/=/ { next }
      { i = index($0, "="); k = substr($0, 1, i - 1); v = substr($0, i + 1)
        gsub(/^[ \t]+|[ \t]+$/, "", k); gsub(/^[ \t]+|[ \t]+$/, "", v)
        if (k != "") print k "\t" v "\t" src }' "$f"
  done | awk -F'\t' '!seen[$1]++'
}

alias_lookup() { # $1 = key; prints its value or nothing
  conf_entries | awk -F'\t' -v want="$1" '$1 == want { print $2; exit }'
}

conf_list() { # $1 = "aliases" or "defaults"; prints the matching entries
  conf_entries | awk -F'\t' -v want="$1" '
    { isdef = ($1 ~ /^default\./) }
    (want == "defaults") == isdef {
      printf "  %-10s = %s%s\n", $1, $2, ($3 == "local" ? "   (this machine)" : "") }'
}

alias_list() { conf_list aliases; }

default_model() { alias_lookup "default.$1"; } # $1 = agent; prints its default or nothing

default_mode() { # $1 = agent; prints the mode config.sh sets for it
  case "$1" in
    pi) echo "$PI_DEFAULT_MODE" ;;
    codex) echo "$CODEX_DEFAULT_MODE" ;;
    copilot) echo "$COPILOT_DEFAULT_MODE" ;;
  esac
}

is_trusted() {
  local p
  for p in $TRUSTED_PROVIDERS; do [ "$p" = "$1" ] && return 0; done
  return 1
}

protected_hit() { # prints the protected path that $DIR overlaps, if any
  local p pp
  for p in ${PROTECTED_PATHS[@]+"${PROTECTED_PATHS[@]}"}; do
    pp="$(abs_dir "$p")"
    [ -n "$pp" ] || continue
    if [ "$DIR" = "/" ]; then echo "$pp"; return 0; fi
    case "$DIR/" in "$pp"/*) echo "$pp"; return 0 ;; esac   # DIR is inside it
    case "$pp/" in "$DIR"/*) echo "$pp"; return 0 ;; esac   # DIR contains it
  done
  return 1
}

PI_MODEL_LIST="" # filled once by callers that check several models

pi_model_known() { # $1 = provider, $2 = id; 0 known, 1 unknown, 2 could not list
  local list="$PI_MODEL_LIST"
  [ -n "$list" ] || list="$(pi --list-models 2>/dev/null)"
  [ -n "$list" ] || return 2
  printf '%s\n' "$list" | awk -v p="$1" -v m="$2" '$1 == p && $2 == m { f = 1 } END { exit !f }'
}

pi_spec_status() { # $1 = alias or provider/id; prints "ok" or what is wrong with it
  local spec="$1" id
  case "$spec" in
    */*) ;;
    *) spec="$(alias_lookup "$1")"; [ -n "$spec" ] || { echo "no such alias"; return 1; } ;;
  esac
  id="${spec#*/}"
  pi_model_known "${spec%%/*}" "$id" && { echo "ok"; return 0; }
  case "${id##*:}" in
    off|minimal|low|medium|high|xhigh|max)
      pi_model_known "${spec%%/*}" "${id%:*}" && { echo "ok"; return 0; } ;;
  esac
  echo "pi on this machine has no model '$spec'"
  return 1
}

cmd_check() { # is this machine set up? Exit 1 if something needs attention.
  local problems=0 a p d st have_pi=0
  note() { echo "  ! $*"; problems=$((problems + 1)); }

  echo "Config files:"
  for p in "$CONFIG_FILE" "$MODELS_FILE"; do
    if [ -f "$p" ]; then echo "  shared: $p"; else note "missing shared file: $p"; fi
  done
  for p in "$LOCAL_CONFIG_FILE" "$LOCAL_MODELS_FILE"; do
    if [ -f "$p" ]; then echo "  this machine: $p"; else echo "  this machine: $p (not present)"; fi
  done

  echo "Agents:"
  for a in pi codex copilot; do
    if p="$(command -v "$a" 2>/dev/null)"; then
      echo "  $a: $p"
      [ "$a" = pi ] && have_pi=1
    else
      note "$a is not installed or not on PATH"
    fi
  done
  echo "  (sign-in is not checked; a first run will show it)"

  echo "Protected paths:"
  if [ ${#PROTECTED_PATHS[@]} -eq 0 ]; then
    note "none set: untrusted providers may work in any folder on this machine. Set PROTECTED_PATHS in config.local.sh"
  else
    for p in "${PROTECTED_PATHS[@]}"; do
      if [ -d "$p" ]; then echo "  $p"; else note "not found on this machine: $p"; fi
    done
  fi

  if [ "$have_pi" -eq 1 ]; then
    PI_MODEL_LIST="$(pi --list-models 2>/dev/null)"
    [ -n "$PI_MODEL_LIST" ] || note "could not list pi's models"
  fi

  echo "Trusted providers:"
  for p in $TRUSTED_PROVIDERS; do
    case "$p" in
      codex|copilot) echo "  $p (CLI)" ;;
      *)
        if [ "$have_pi" -eq 1 ] && [ -n "$PI_MODEL_LIST" ] &&
           ! printf '%s\n' "$PI_MODEL_LIST" | awk -v p="$p" '$1 == p { f = 1 } END { exit !f }'; then
          echo "  $p (not configured in pi on this machine)"
        else
          echo "  $p"
        fi ;;
    esac
  done

  echo "Defaults:"
  for a in pi codex copilot; do
    d="$(default_model "$a")"
    st="$(default_mode "$a")"
    case "$st" in read|write) ;; *) note "default mode for $a must be read or write, not '$st'" ;; esac
    if [ "$a" = pi ]; then
      if [ -z "$d" ]; then
        echo "  pi: mode=$st, no default model (a model must be given each time)"
      elif [ "$have_pi" -eq 1 ] && [ -n "$PI_MODEL_LIST" ] && ! p="$(pi_spec_status "$d")"; then
        note "pi default model '$d': $p"
      else
        echo "  pi: mode=$st, model=$d"
      fi
    else
      [ -n "$d" ] || d="<the CLI's own default>"
      echo "  $a: mode=$st, model=$d"
    fi
  done

  if [ "$have_pi" -eq 1 ] && [ -n "$PI_MODEL_LIST" ]; then
    echo "pi aliases:"
    conf_entries | awk -F'\t' '$1 !~ /^default\./ { print $1 }' | while IFS= read -r a; do
      if p="$(pi_spec_status "$a")"; then echo "  $a: ok"; else echo "  $a: $p"; fi
    done
    local help flag
    help="$(pi --help 2>/dev/null)"
    for flag in ${PI_EXTRA_ARGS[@]+"${PI_EXTRA_ARGS[@]}"}; do
      case "$flag" in
        --*) printf '%s\n' "$help" | grep -q -- "$flag" ||
               note "PI_EXTRA_ARGS has $flag, which pi does not know here. Override PI_EXTRA_ARGS in config.local.sh" ;;
      esac
    done
  fi

  echo
  if [ "$problems" -eq 0 ]; then echo "check: ready"; return 0; fi
  echo "check: $problems item(s) need attention (marked !)"
  return 1
}

cmd_models() {
  echo "Defaults when no model is given:"
  local a d
  for a in pi codex copilot; do
    d="$(default_model "$a")"
    echo "  $a: ${d:-<none; $([ "$a" = pi ] && echo "a model must be given" || echo "the CLI's own default")>}"
  done
  echo
  echo "Default mode when neither read nor write is given:"
  for a in pi codex copilot; do echo "  $a: $(default_mode "$a")"; done
  echo
  echo "pi aliases:"
  alias_list
  if [ $# -gt 0 ]; then
    echo
    echo "pi models matching '$1':"
    pi --list-models "$1" 2>&1
  else
    echo
    echo "Run 'delegate.sh models <search>' to search every model pi has configured."
  fi
}

cmd_run() {
  local AGENT="" MODEL="" THINKING="" MODE="" MODE_NOTE="" DIR="$PWD" BRIEF="" OUT=""
  local TIMEOUT="$DEFAULT_TIMEOUT" ALLOW_PROTECTED=0 DRY_RUN=0
  local EXTRA=()

  while [ $# -gt 0 ]; do
    case "$1" in
      --agent) AGENT="${2:-}"; shift 2 ;;
      --model) MODEL="${2:-}"; shift 2 ;;
      --thinking) THINKING="${2:-}"; shift 2 ;;
      --mode) MODE="${2:-}"; shift 2 ;;
      --dir) DIR="${2:-}"; shift 2 ;;
      --brief) BRIEF="${2:-}"; shift 2 ;;
      --out) OUT="${2:-}"; shift 2 ;;
      --timeout) TIMEOUT="${2:-}"; shift 2 ;;
      --allow-protected) ALLOW_PROTECTED=1; shift ;;
      --dry-run) DRY_RUN=1; shift ;;
      --) shift; EXTRA=("$@"); break ;;
      *) fail 2 "unknown option: $1" ;;
    esac
  done

  case "$AGENT" in pi|codex|copilot) ;; *) fail 2 "--agent must be pi, codex or copilot" ;; esac
  if [ -z "$MODE" ]; then
    MODE="$(default_mode "$AGENT")"
    MODE_NOTE=" (default)"
    case "$MODE" in read|write) ;; *) fail 2 "config.sh: the default mode for $AGENT must be read or write, not '$MODE'" ;; esac
  fi
  case "$MODE" in read|write) ;; *) fail 2 "--mode must be read or write" ;; esac
  case "$TIMEOUT" in ''|*[!0-9]*) fail 2 "--timeout must be a number of seconds" ;; esac
  [ -n "$BRIEF" ] && [ -s "$BRIEF" ] || fail 2 "--brief must name a non-empty file"
  [ -n "$OUT" ] || fail 2 "--out is required"
  command -v "$AGENT" >/dev/null 2>&1 || fail 2 "'$AGENT' is not installed or not on PATH"

  local d
  d="$(abs_dir "$DIR")"
  [ -n "$d" ] || fail 2 "--dir does not exist: $DIR"
  DIR="$d"
  BRIEF="$(abs_dir "$(dirname "$BRIEF")")/$(basename "$BRIEF")"
  mkdir -p "$(dirname "$OUT")" || fail 2 "cannot create the directory for --out"
  OUT="$(abs_dir "$(dirname "$OUT")")/$(basename "$OUT")"
  local LOG="$OUT.log"

  # --- model and provider -------------------------------------------------
  local PROVIDER="$AGENT" MODEL_NOTE=""
  if [ -z "$MODEL" ]; then
    MODEL="$(default_model "$AGENT")"
    [ -n "$MODEL" ] && MODEL_NOTE=" (default)"
  fi
  if [ "$AGENT" = "pi" ]; then
    [ -n "$MODEL" ] || fail 2 "pi needs a model: pass --model (an alias or provider/id) or set 'default.pi = ...' in models.conf"
    case "$MODEL" in
      */*) ;;
      *)
        local resolved
        resolved="$(alias_lookup "$MODEL")"
        if [ -z "$resolved" ]; then
          echo "delegate: '$MODEL' is neither an alias nor provider/id. Known aliases:" >&2
          alias_list >&2
          exit 2
        fi
        MODEL="$resolved"
        ;;
    esac
    PROVIDER="${MODEL%%/*}"
    local id="${MODEL#*/}" known
    pi_model_known "$PROVIDER" "$id"; known=$?
    if [ "$known" -eq 1 ]; then
      # Allow pi's own "id:thinking" suffix on an explicit model.
      case "${id##*:}" in
        off|minimal|low|medium|high|xhigh|max) pi_model_known "$PROVIDER" "${id%:*}"; known=$? ;;
      esac
    fi
    [ "$known" -eq 1 ] && fail 2 "pi has no model '$MODEL' (try: delegate.sh models <search>)"
    [ "$known" -eq 2 ] && echo "delegate: warning: could not list pi models; not validating '$MODEL'" >&2
  fi

  # --- protected-path guard -----------------------------------------------
  if ! is_trusted "$PROVIDER"; then
    local hit pp
    for pp in ${PROTECTED_PATHS[@]+"${PROTECTED_PATHS[@]}"}; do
      [ -d "$pp" ] || echo "delegate: warning: protected path not found on this machine, so it is not guarded: $pp" >&2
    done
    if hit="$(protected_hit)"; then
      if [ "$ALLOW_PROTECTED" -eq 1 ]; then
        echo "delegate: warning: provider '$PROVIDER' is not trusted for $hit; continuing because --allow-protected was given" >&2
      else
        fail 3 "refused: provider '$PROVIDER' is not in TRUSTED_PROVIDERS and --dir overlaps protected path '$hit'. Use a staging directory outside it, a trusted provider, or --allow-protected if the user explicitly approved this run."
      fi
    fi
  fi

  # --- command ------------------------------------------------------------
  local cmd=()
  case "$AGENT" in
    pi)
      # --no-approve: ignore project-local .pi config so the run is the same everywhere.
      # AGENTS.md / CLAUDE.md context files in --dir still load.
      cmd=(pi -p --no-session --no-approve --model "$MODEL")
      [ -n "$THINKING" ] && cmd+=(--thinking "$THINKING")
      # pi has no sandbox: read mode is a tool allowlist, nothing more.
      [ "$MODE" = "read" ] && cmd+=(--tools read,grep,find,ls)
      cmd+=(${PI_EXTRA_ARGS[@]+"${PI_EXTRA_ARGS[@]}"})
      ;;
    codex)
      cmd=(codex exec --skip-git-repo-check --color never -C "$DIR" -o "$OUT")
      if [ "$MODE" = "read" ]; then cmd+=(-s read-only); else cmd+=(-s workspace-write); fi
      [ -n "$MODEL" ] && cmd+=(-m "$MODEL")
      [ -n "$THINKING" ] && cmd+=(-c "model_reasoning_effort=\"$THINKING\"")
      cmd+=(${CODEX_EXTRA_ARGS[@]+"${CODEX_EXTRA_ARGS[@]}"})
      ;;
    copilot)
      # --allow-all-tools is required for non-interactive runs; deny rules win over it.
      cmd=(copilot -s --stream off --allow-all-tools)
      [ "$MODE" = "read" ] && cmd+=(--deny-tool=write --deny-tool=shell)
      [ -n "$MODEL" ] && cmd+=(--model "$MODEL")
      [ -n "$THINKING" ] && cmd+=(--reasoning-effort "$THINKING")
      cmd+=(${COPILOT_EXTRA_ARGS[@]+"${COPILOT_EXTRA_ARGS[@]}"})
      ;;
  esac
  cmd+=(${EXTRA[@]+"${EXTRA[@]}"})

  if [ "$DRY_RUN" -eq 1 ]; then
    printf 'delegate: dry run (cwd=%s, timeout=%ss, model=%s%s, mode=%s%s)\n ' "$DIR" "$TIMEOUT" "${MODEL:-<cli default>}" "$MODEL_NOTE" "$MODE" "$MODE_NOTE"
    printf ' %q' "${cmd[@]}"
    case "$AGENT" in
      pi) printf ' < %q > %q 2> %q\n' "$BRIEF" "$OUT" "$LOG" ;;
      codex) printf ' - < %q > %q 2>&1\n' "$BRIEF" "$LOG" ;;
      copilot) printf ' -p <contents of %q> > %q 2> %q\n' "$BRIEF" "$OUT" "$LOG" ;;
    esac
    exit 0
  fi

  # --- run ----------------------------------------------------------------
  cd "$DIR" || fail 2 "cannot enter $DIR"
  : > "$OUT"; : > "$LOG"
  local marker start rc
  marker="$(mktemp "${TMPDIR:-/tmp}/delegate-marker.XXXXXX")"
  start="$(date +%s)"

  # perl's alarm survives exec, so the agent gets SIGALRM (exit 142) at the deadline.
  with_timeout() { perl -e 'alarm shift; exec @ARGV or die "exec failed: $!\n"' "$TIMEOUT" "$@"; }

  case "$AGENT" in
    pi) with_timeout "${cmd[@]}" < "$BRIEF" > "$OUT" 2> "$LOG" ;;
    codex) with_timeout "${cmd[@]}" - < "$BRIEF" > "$LOG" 2>&1 ;;
    copilot) with_timeout "${cmd[@]}" -p "$(cat "$BRIEF")" < /dev/null > "$OUT" 2> "$LOG" ;;
  esac
  rc=$?

  local secs=$(( $(date +%s) - start ))
  local bytes
  bytes="$(wc -c < "$OUT" 2>/dev/null | tr -d ' ')"
  [ "$rc" -eq 0 ] && [ "${bytes:-0}" -eq 0 ] && rc=4

  echo "delegate: agent=$AGENT model=${MODEL:-<cli default>}$MODEL_NOTE provider=$PROVIDER mode=$MODE$MODE_NOTE exit=$rc duration=${secs}s"
  echo "delegate: dir=$DIR"
  echo "delegate: result=$OUT (${bytes:-0} bytes)"
  echo "delegate: log=$LOG"
  case "$rc" in
    0) ;;
    4) echo "delegate: the agent exited cleanly but wrote no final message; read the log" ;;
    142) echo "delegate: timed out after ${TIMEOUT}s" ;;
    *) echo "delegate: agent failed; last log lines:"; tail -n 15 "$LOG" | sed 's/^/  | /' ;;
  esac

  # Files touched while the agent ran. In a live folder this can include edits
  # made by the user or a sync client, so treat it as a lead, not proof.
  local changed
  changed="$(find . -type f -newer "$marker" \
    -not -path './.git/*' -not -path '*/node_modules/*' \
    -not -path "./${OUT#"$DIR"/}" -not -path "./${LOG#"$DIR"/}" 2>/dev/null | sort)"
  rm -f "$marker"
  if [ -n "$changed" ]; then
    local n
    n="$(printf '%s\n' "$changed" | wc -l | tr -d ' ')"
    echo "delegate: $n file(s) modified in dir during the run:"
    printf '%s\n' "$changed" | head -n 40 | sed 's/^/  /'
    [ "$n" -gt 40 ] && echo "  ... and $((n - 40)) more"
    [ "$MODE" = "read" ] && echo "delegate: note: this was a read-mode run, so the agent should not have written these"
  else
    echo "delegate: no files modified in dir during the run"
  fi

  exit "$rc"
}

sub="${1:-}"
case "$sub" in
  run) shift; cmd_run "$@" ;;
  models) shift; cmd_models "$@" ;;
  check) cmd_check ;;
  -h|--help|help|"") sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//' ;;
  *) fail 2 "unknown command: $sub (use run, models, check or help)" ;;
esac
