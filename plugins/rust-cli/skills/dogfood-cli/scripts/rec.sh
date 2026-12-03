# shellcheck shell=bash
# Record a CLI session as a trycmd-style markdown transcript, in a scratch home.
#
#   REC_BIN=notes REC_HOME_VAR=NOTES_HOME REC_UNSET=NOTES_NOTEBOOK \
#     source rec.sh /path/to/session.md "Persona: new user"   # start a session
#   rec notes add --title x              # run one command and record it (trycmd-runnable)
#   rec_sh 'notes export | notes import' # run a pipeline via bash; recorded as ```sh (trycmd skips it)
#   note "friction: list printed nothing and exited 0; no hint why"
#
# Project knobs (the project's CLAUDE.md or a project skill says what to set):
#   REC_BIN       the binary; its --version heads the transcript
#   REC_HOME_VAR  env var naming the tool's data dir; set to $HOME/app if given
#   REC_UNSET     space-separated env vars to clear, so the developer's setup
#                 (profiles, tokens) can't leak into the session
#
# Isolation: HOME and XDG dirs (and REC_HOME_VAR) point into a fresh temp dir,
# REC_UNSET vars are unset, NO_COLOR=1. Absolute scratch paths are written as
# [ROOT], which is what trycmd prints for its sandbox, so a promoted transcript
# matches.

REC_FILE=${1:?usage: source rec.sh SESSION.md [TITLE]}
REC_ROOT=$(mktemp -d "${TMPDIR:-/tmp}/dogfood.XXXXXX")
export HOME="$REC_ROOT/home" NO_COLOR=1
export XDG_DATA_HOME="$HOME/.local/share" XDG_CONFIG_HOME="$HOME/.config" XDG_CACHE_HOME="$HOME/.cache"
[ -n "${REC_HOME_VAR:-}" ] && export "$REC_HOME_VAR=$HOME/app"
read -r -a _rec_unset <<<"${REC_UNSET:-}"
[ "${#_rec_unset[@]}" -gt 0 ] && unset "${_rec_unset[@]}"
mkdir -p "$HOME" "$REC_ROOT/work"
cd "$REC_ROOT/work" || return 1
if [ -z "${REC_BIN:-}" ]; then _rec_version="an unnamed binary (REC_BIN not set)"
else _rec_version=$("$REC_BIN" --version 2>/dev/null) || _rec_version="no $REC_BIN on PATH"; fi
printf '# %s\n\nRecorded %s with %s. Scratch root: [ROOT].\n\n' \
  "${2:-Dogfood session}" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$_rec_version" >"$REC_FILE"

_rec_scrub() { local s=$1; printf '%s' "${s//"$REC_ROOT"/[ROOT]}"; }

# _rec_block LANG DISPLAYED-COMMAND STATUS OUTPUT
_rec_block() {
  {
    printf '```%s\n$ %s\n' "$1" "$(_rec_scrub "$2")"
    [ "$3" -ne 0 ] && printf '? %s\n' "$3"
    # trycmd drops the newline before the fence, so output ending in a
    # newline needs one more (a blank line) to match exactly.
    [ -n "$4" ] && printf '%s\n' "$(_rec_scrub "$4"; printf x)" | sed '$ s/x$//'
    printf '```\n\n'
  } >>"$REC_FILE"
}

# _rec_run CMD...: runs CMD, sets REC_OUT (stdout then stderr), REC_STATUS, REC_ERR_BYTES.
_rec_run() {
  local out err
  out=$(mktemp) err=$(mktemp)
  "$@" >"$out" 2>"$err" </dev/null
  REC_STATUS=$?
  REC_OUT="$(cat "$out" "$err"; printf x)" # the x keeps trailing newlines
  REC_OUT=${REC_OUT%x}
  REC_ERR_BYTES=$(wc -c <"$err" | tr -d ' ')
  REC_OUT_BYTES=$(wc -c <"$out" | tr -d ' ')
  rm -f "$out" "$err"
}

_rec_streams() {
  # Stream facts for the judge (outside the fence, so trycmd ignores them).
  printf '<!-- exit=%s stdout=%sB stderr=%sB -->\n\n' "$REC_STATUS" "$REC_OUT_BYTES" "$REC_ERR_BYTES" >>"$REC_FILE"
}

rec() {
  local shown
  shown=$(printf '%q ' "$@")
  _rec_run "$@"
  _rec_block console "${shown% }" "$REC_STATUS" "$REC_OUT"
  _rec_streams
  printf '%s' "$REC_OUT"
  return "$REC_STATUS"
}

rec_sh() {
  _rec_run bash -o pipefail -c "$1"
  _rec_block sh "$1" "$REC_STATUS" "$REC_OUT"
  _rec_streams
  printf '%s' "$REC_OUT"
  return "$REC_STATUS"
}

note() { printf '> **Note:** %s\n\n' "$*" >>"$REC_FILE"; }
