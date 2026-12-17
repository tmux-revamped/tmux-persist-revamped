#!/bin/sh

[ -n "${PERSIST_REVAMPED_RESUME_LOADED:-}" ] && return 0
PERSIST_REVAMPED_RESUME_LOADED=1

persist_ai_id() {
  [ -n "${2:-}" ] || return 0
  case "$1" in
  claude) persist_claude_id "$2" ;;
  codex) persist_codex_id "$2" "${4:-}" ;;
  opencode) persist_opencode_title "${3:-}" ;;
  *) ;;
  esac
}

persist_claude_id() {
  persist_claude_id_file="${CLAUDE_CONFIG_DIR:-${HOME}/.claude}/sessions/$1.json"
  [ -f "${persist_claude_id_file}" ] || return 0
  persist_claude_id_rows=$(LC_ALL=C sed -n 's/.*"sessionId"[[:space:]]*:[[:space:]]*"\([0-9A-Za-z-][0-9A-Za-z-]*\)".*/\1/p' "${persist_claude_id_file}") || persist_claude_id_rows=""
  [ -n "${persist_claude_id_rows}" ] || return 0
  printf '%s\n' "${persist_claude_id_rows}" | sed -n '1p'
}

persist_codex_id() {
  persist_codex_id_pids=$(persist_family "$1" "$2")
  persist_codex_id_open=$(persist_open_files "${persist_codex_id_pids}")
  persist_codex_id_hex='[0123456789abcdefABCDEF]'
  persist_codex_id_uuid="${persist_codex_id_hex}\\{8\\}-${persist_codex_id_hex}\\{4\\}-${persist_codex_id_hex}\\{4\\}-${persist_codex_id_hex}\\{4\\}-${persist_codex_id_hex}\\{12\\}"
  persist_codex_id_rows=$(printf '%s\n' "${persist_codex_id_open}" | LC_ALL=C sed -n "s|.*/sessions/.*/rollout-[^/]*-\\(${persist_codex_id_uuid}\\)\\.jsonl'\\{0,1\\}\$|\\1|p") || persist_codex_id_rows=""
  [ -n "${persist_codex_id_rows}" ] || return 0
  printf '%s\n' "${persist_codex_id_rows}" | sed -n '1p'
}

persist_family() {
  printf '%s\n' "$2" | awk -v root="$1" '
    {
      count++
      ids[count] = $1
      parent[$1] = $2
    }
    END {
      printf "%s", root
      for (i = 1; i <= count; i++) {
        p = parent[ids[i]]
        for (depth = 0; depth < 64 && p != "" && p != root; depth++) { p = parent[p] }
        if (p == root && ids[i] != root) { printf " %s", ids[i] }
      }
    }
  '
}

persist_open_files() {
  if [ -d "${PERSIST_REVAMPED_PROC}/self/fd" ]; then
    persist_proc_links "$1"
    return 0
  fi
  persist_open_files_list=$(printf '%s' "$1" | tr ' ' ',')
  lsof -a -p "${persist_open_files_list}" -Fn 2>/dev/null || :
}

persist_proc_links() {
  persist_proc_links_pids="$1"
  shift
  for persist_proc_links_pid in ${persist_proc_links_pids}; do
    set -- "$@" "${PERSIST_REVAMPED_PROC}/${persist_proc_links_pid}"/fd/*
  done
  stat -c %N "$@" 2>/dev/null || :
}

persist_opencode_title() {
  case "$1" in
  'OC | '?*) printf '%s' "$1" ;;
  *) ;;
  esac
}

persist_ai_resume() {
  persist_ai_resume_id=$(persist_ai_session "$1" "${2:-}" "${3:-}")
  persist_ai_flags "$1" "${4:-}"
  if [ -n "${persist_ai_resume_id}" ]; then
    case "$1" in
    claude) printf 'claude --resume %s' "${persist_ai_resume_id}" ;;
    codex) printf 'codex resume %s' "${persist_ai_resume_id}" ;;
    opencode) printf 'opencode --session %s' "${persist_ai_resume_id}" ;;
    copilot) printf 'copilot --resume=%s' "${persist_ai_resume_id}" ;;
    crush) printf 'crush --session %s' "${persist_ai_resume_id}" ;;
    *) persist_ai_latest "$1" ;;
    esac
  else
    persist_ai_latest "$1"
  fi
  printf '%s' "${PERSIST_REVAMPED_V_FLAGS}"
}

persist_ai_session() {
  ! persist_is_id "$2" || printf '%s' "$2"
}

persist_ai_latest() {
  case "$1" in
  claude | opencode | copilot | crush | qwen) printf '%s --continue' "$1" ;;
  codex) printf 'codex resume' ;;
  gemini) printf 'gemini --resume latest' ;;
  amp) printf 'amp last' ;;
  aider) printf 'aider --restore-chat-history' ;;
  *) printf '%s' "$1" ;;
  esac
}

persist_ai_key() {
  PERSIST_REVAMPED_V_KEY="$2"
  [ "${PERSIST_REVAMPED_R_AI}" = on ] && [ "$1" = opencode ] || return 0
  case "$2" in
  'OC | '?*) persist_opencode_key "$2" "$3" ;;
  *) ;;
  esac
}

persist_opencode_key() {
  PERSIST_REVAMPED_V_KEY=""
  persist_opencode_load "$2"
  persist_text "${1#"OC | "}"
  PERSIST_REVAMPED_V_KEY=$(printf '%s\n' "${PERSIST_REVAMPED_V_OC_ROWS}" | persist_opencode_find "$2" "${PERSIST_REVAMPED_OUT}")
}

persist_opencode_load() {
  [ "${PERSIST_REVAMPED_V_OC_STALLED}" = 0 ] || return 0
  case "${PERSIST_REVAMPED_US}${PERSIST_REVAMPED_V_OC_DIRS}" in
  *"${PERSIST_REVAMPED_US}$1${PERSIST_REVAMPED_US}"*) return 0 ;;
  *) ;;
  esac
  PERSIST_REVAMPED_V_OC_DIRS="${PERSIST_REVAMPED_V_OC_DIRS}$1${PERSIST_REVAMPED_US}"
  PERSIST_REVAMPED_TMP_LIST=$(mktemp -d "${TMPDIR:-/tmp}/persist-revamped.XXXXXX" 2>/dev/null) || return 0
  if persist_opencode_list "$1" "${PERSIST_REVAMPED_TMP_LIST}"; then
    persist_opencode_load_rows=$(persist_opencode_rows "$1" <"${PERSIST_REVAMPED_TMP_LIST}/out")
    PERSIST_REVAMPED_V_OC_ROWS="${PERSIST_REVAMPED_V_OC_ROWS}${persist_opencode_load_rows}
"
  else
    PERSIST_REVAMPED_V_OC_STALLED=1
  fi
  rm -rf "${PERSIST_REVAMPED_TMP_LIST:?}"
  PERSIST_REVAMPED_TMP_LIST=""
}

persist_opencode_list() {
  persist_opencode_runner "$1" "$2" >/dev/null 2>&1 &
  persist_opencode_list_runner=$!
  persist_opencode_list_tries=0
  while [ "${persist_opencode_list_tries}" -lt "${PERSIST_REVAMPED_LIST_TRIES}" ]; do
    persist_opencode_list_tries=$((persist_opencode_list_tries + 1))
    if [ -f "$2/done" ]; then
      wait "${persist_opencode_list_runner}" || :
      return 0
    fi
    sleep 0.1
  done
  persist_opencode_list_pid=$(cat "$2/pid" 2>/dev/null) || persist_opencode_list_pid="${persist_opencode_list_runner}"
  kill "${persist_opencode_list_pid}" 2>/dev/null || :
  wait "${persist_opencode_list_runner}" || :
  return 1
}

persist_opencode_runner() {
  : >"$2/out"
  if cd "$1" 2>/dev/null; then
    opencode session list --format json </dev/null >"$2/out" 2>/dev/null &
    printf '%s' "$!" >"$2/pid"
    wait "$!" || :
  fi
  : >"$2/done"
}

persist_opencode_rows() {
  persist_opencode_rows_dir="$1" LC_ALL=C awk -v us="${PERSIST_REVAMPED_US}" '
    function unescape(s,    out, c, i) {
      out = ""
      for (i = 1; i <= length(s); i++) {
        c = substr(s, i, 1)
        if (c == "\\" && i < length(s)) { i++; c = substr(s, i, 1) }
        out = out c
      }
      return out
    }
    function value(line) {
      sub(/^[^:]*:[ \t]*"/, "", line)
      sub(/"[ \t]*,?[ \t]*$/, "", line)
      return unescape(line)
    }
    /^[ \t]*"id"[ \t]*:/ { id = value($0) }
    /^[ \t]*"title"[ \t]*:/ { printf "%s%s%s%s%s\n", ENVIRON["persist_opencode_rows_dir"], us, value($0), us, id }
  '
}

persist_opencode_find() {
  persist_opencode_find_ellipsis=$(printf '%b' '\0342\0200\0246')
  persist_opencode_find_dir="$1" persist_opencode_find_want="$2" LC_ALL=C awk -F "${PERSIST_REVAMPED_US}" -v ell="${persist_opencode_find_ellipsis}" '
    BEGIN {
      dir = ENVIRON["persist_opencode_find_dir"]
      want = ENVIRON["persist_opencode_find_want"]
      cut = length(want) > length(ell) && substr(want, length(want) - length(ell) + 1) == ell
      if (cut) { want = substr(want, 1, length(want) - length(ell)) }
    }
    $1 == dir && ($2 == want || (cut && index($2, want) == 1)) { print $3; exit }
  '
}

persist_ai_flags() {
  PERSIST_REVAMPED_V_FLAGS=""
  case "$1" in
  claude) persist_ai_flags_names=" --model " ;;
  codex) persist_ai_flags_names=" -m --model -p --profile " ;;
  *) return 0 ;;
  esac
  persist_ai_flags_rest="$2"
  persist_ai_flags_take=""
  while [ -n "${persist_ai_flags_rest}" ]; do
    persist_ai_flags_word="${persist_ai_flags_rest%% *}"
    persist_ai_flags_rest="${persist_ai_flags_rest#"${persist_ai_flags_word}"}"
    persist_ai_flags_rest="${persist_ai_flags_rest# }"
    if [ -n "${persist_ai_flags_take}" ]; then
      persist_ai_flag "${persist_ai_flags_take}" "${persist_ai_flags_word}"
      persist_ai_flags_take=""
      continue
    fi
    case "${persist_ai_flags_names}" in
    *" ${persist_ai_flags_word} "*) persist_ai_flags_take="${persist_ai_flags_word}" ;;
    *" ${persist_ai_flags_word%%=*} "*) persist_ai_flag "${persist_ai_flags_word%%=*}" "${persist_ai_flags_word#*=}" ;;
    *) ;;
    esac
  done
}

persist_ai_flag() {
  persist_is_model "$2" || return 0
  persist_quote "$2"
  PERSIST_REVAMPED_V_FLAGS="${PERSIST_REVAMPED_V_FLAGS} $1 ${PERSIST_REVAMPED_OUT}"
}

persist_is_model() {
  case "$1" in
  '' | *[!0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ._:/@-]*) return 1 ;;
  [0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ]*) return 0 ;;
  *) return 1 ;;
  esac
}
