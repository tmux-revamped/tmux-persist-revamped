#!/bin/sh

[ -n "${PERSIST_REVAMPED_RULES_LOADED:-}" ] && return 0
PERSIST_REVAMPED_RULES_LOADED=1

# shellcheck source=SCRIPTDIR/../lib/state.sh
. "${REVAMPED_LIB:?}/state.sh"
# shellcheck source=SCRIPTDIR/../lib/login.sh
. "${REVAMPED_LIB}/login.sh"

persist_escape() {
  printf '%s' "$1" | LC_ALL=C awk '
    {
      out = ""
      for (i = 1; i <= length($0); i++) {
        c = substr($0, i, 1)
        if (c == "\\") { out = out "\\\\" } else if (c == "\t") { out = out "\\t" } else { out = out c }
      }
      if (NR > 1) { printf "%s", "\\n" }
      printf "%s", out
    }
  '
}

persist_unescape() {
  printf '%s' "$1" | LC_ALL=C awk '
    {
      out = ""
      n = length($0)
      for (i = 1; i <= n; i++) {
        c = substr($0, i, 1)
        d = substr($0, i + 1, 1)
        if (c != "\\" || i == n) { out = out c } else if (d == "\\") { out = out "\\"; i++ } else if (d == "t") { out = out "\t"; i++ } else if (d == "n") { out = out "\n"; i++ } else { out = out c }
      }
      if (NR > 1) { printf "%s", "\n" }
      printf "%s", out
    }
  '
}

persist_field() {
  case "$1" in
  *\\* | *"${PERSIST_REVAMPED_TAB}"* | *"${PERSIST_REVAMPED_NL}"*) PERSIST_REVAMPED_OUT=$(persist_escape "$1") ;;
  *) PERSIST_REVAMPED_OUT="$1" ;;
  esac
}

persist_text() {
  case "$1" in
  *\\*) PERSIST_REVAMPED_OUT=$(persist_unescape "$1") ;;
  *) PERSIST_REVAMPED_OUT="$1" ;;
  esac
}

persist_join() {
  persist_join_line=""
  persist_join_first=1
  for persist_join_value in "$@"; do
    persist_field "${persist_join_value}"
    if [ "${persist_join_first}" = 1 ]; then
      persist_join_line="${PERSIST_REVAMPED_OUT}"
      persist_join_first=0
    else
      persist_join_line="${persist_join_line}${PERSIST_REVAMPED_TAB}${PERSIST_REVAMPED_OUT}"
    fi
  done
  printf '%s\n' "${persist_join_line}"
}

persist_strip_blanks() {
  printf '%s' "$1" | awk '
    { lines[NR] = $0 }
    END {
      last = NR
      while (last > 0 && lines[last] ~ /^[[:space:]]*$/) { last-- }
      for (i = 1; i <= last; i++) { print lines[i] }
    }
  '
}

persist_match() {
  [ -n "$1" ] || return 1
  persist_match_rest="$2"
  while [ -n "${persist_match_rest}" ]; do
    persist_match_entry="${persist_match_rest%% *}"
    persist_match_rest="${persist_match_rest#"${persist_match_entry}"}"
    persist_match_rest="${persist_match_rest# }"
    if persist_glob "$1" "${persist_match_entry}"; then
      return 0
    fi
  done
  return 1
}

persist_glob() {
  persist_glob_text="$1"
  persist_glob_pattern="$2"
  persist_glob_starred=0
  while :; do
    case "${persist_glob_pattern}" in
    '*'*)
      persist_glob_pattern="${persist_glob_pattern#?}"
      persist_glob_starred=1
      persist_glob_star="${persist_glob_pattern}"
      persist_glob_star_text="${persist_glob_text}"
      continue
      ;;
    *) ;;
    esac
    if [ -z "${persist_glob_text}" ]; then
      [ -z "${persist_glob_pattern}" ]
      return
    fi
    persist_glob_char="${persist_glob_text%"${persist_glob_text#?}"}"
    if [ -n "${persist_glob_pattern}" ] && persist_glob_head "${persist_glob_pattern}" "${persist_glob_char}"; then
      persist_glob_drop
      persist_glob_text="${persist_glob_text#?}"
      continue
    fi
    [ "${persist_glob_starred}" = 1 ] && [ -n "${persist_glob_star_text}" ] || return 1
    persist_glob_star_text="${persist_glob_star_text#?}"
    persist_glob_text="${persist_glob_star_text}"
    persist_glob_pattern="${persist_glob_star}"
  done
}

persist_glob_drop() {
  while [ "${persist_glob_width}" -gt 0 ]; do
    persist_glob_pattern="${persist_glob_pattern#?}"
    persist_glob_width=$((persist_glob_width - 1))
  done
}

persist_glob_head() {
  persist_glob_head_first="${1%"${1#?}"}"
  persist_glob_width=1
  case "${persist_glob_head_first}" in
  '?') return 0 ;;
  \\)
    persist_glob_width=2
    persist_glob_head_rest="${1#?}"
    [ "${persist_glob_head_rest%"${persist_glob_head_rest#?}"}" = "$2" ]
    return
    ;;
  '[')
    if persist_glob_class "${1#?}" "$2"; then
      return 0
    fi
    [ "${persist_glob_width}" = 0 ] || return 1
    persist_glob_width=1
    ;;
  *) ;;
  esac
  [ "${persist_glob_head_first}" = "$2" ]
}

persist_glob_class() {
  persist_glob_class_rest="$1"
  persist_glob_class_negate=0
  case "${persist_glob_class_rest}" in
  '!'* | '^'*)
    persist_glob_class_negate=1
    persist_glob_class_rest="${persist_glob_class_rest#?}"
    ;;
  *) ;;
  esac
  persist_glob_class_hit=0
  persist_glob_class_used="${persist_glob_class_negate}"
  persist_glob_class_first=1
  while [ -n "${persist_glob_class_rest}" ]; do
    persist_glob_class_char="${persist_glob_class_rest%"${persist_glob_class_rest#?}"}"
    if [ "${persist_glob_class_char}" = ']' ] && [ "${persist_glob_class_first}" = 0 ]; then
      persist_glob_width=$((persist_glob_class_used + 2))
      [ "${persist_glob_class_hit}" != "${persist_glob_class_negate}" ]
      return
    fi
    persist_glob_class_first=0
    persist_glob_class_rest="${persist_glob_class_rest#?}"
    persist_glob_class_used=$((persist_glob_class_used + 1))
    persist_glob_member "$2"
  done
  persist_glob_width=0
  return 1
}

persist_glob_member() {
  case "${persist_glob_class_rest}" in
  -[!]]*)
    persist_glob_member_high="${persist_glob_class_rest#-}"
    persist_glob_member_high="${persist_glob_member_high%"${persist_glob_member_high#?}"}"
    persist_glob_class_rest="${persist_glob_class_rest#-?}"
    persist_glob_class_used=$((persist_glob_class_used + 2))
    if persist_glob_range "${persist_glob_class_char}" "${persist_glob_member_high}" "$1"; then
      persist_glob_class_hit=1
    fi
    ;;
  *)
    if [ "${persist_glob_class_char}" = "$1" ]; then
      persist_glob_class_hit=1
    fi
    ;;
  esac
}

persist_glob_range() {
  persist_glob_ord "$1"
  persist_glob_range_low="${persist_glob_ord}"
  persist_glob_ord "$2"
  persist_glob_range_high="${persist_glob_ord}"
  persist_glob_ord "$3"
  [ "${persist_glob_ord}" -lt 95 ] && [ "${persist_glob_ord}" -ge "${persist_glob_range_low}" ] && [ "${persist_glob_ord}" -le "${persist_glob_range_high}" ]
}

persist_glob_ord() {
  persist_glob_ord_table=" !\"#\$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_\`abcdefghijklmnopqrstuvwxyz{|}~"
  persist_glob_ord_head="${persist_glob_ord_table%%"$1"*}"
  persist_glob_ord="${#persist_glob_ord_head}"
}

persist_viewer_flags() {
  case "$1" in
  vi | vim | nvim | view | gvim | mvim) PERSIST_REVAMPED_OUT='cSswWleEuU --cmd --remote --headless --embed --listen' ;;
  emacs) PERSIST_REVAMPED_OUT='lfLxb --load --eval --funcall --script --batch' ;;
  less) PERSIST_REVAMPED_OUT='oO --log-file --LOG-FILE' ;;
  man) PERSIST_REVAMPED_OUT='PH --pager --html' ;;
  weechat) PERSIST_REVAMPED_OUT='r --run-command' ;;
  mutt) PERSIST_REVAMPED_OUT='eF' ;;
  nano | hx | more | tail | top | htop | btop | tig | lazygit | irssi | claude | codex) PERSIST_REVAMPED_OUT='' ;;
  *) return 1 ;;
  esac
}

persist_plus_safe() {
  persist_plus_safe_rest="${1#+}"
  case "${persist_plus_safe_rest}" in
  F | G) return 0 ;;
  /*[/\|]*) return 1 ;;
  /*) return 0 ;;
  *[!0123456789,]*) return 1 ;;
  *) return 0 ;;
  esac
}

persist_option_safe() {
  case "$2" in
  +*) persist_plus_safe "$2" ;;
  --*) persist_long_safe "$1" "$2" ;;
  -*) persist_short_safe "${1%% *}" "${2#-}" ;;
  *) return 0 ;;
  esac
}

persist_long_safe() {
  persist_long_safe_rest="${1#* }"
  [ "${persist_long_safe_rest}" != "$1" ] || return 0
  while [ -n "${persist_long_safe_rest}" ]; do
    persist_long_safe_flag="${persist_long_safe_rest%% *}"
    persist_long_safe_rest="${persist_long_safe_rest#"${persist_long_safe_flag}"}"
    persist_long_safe_rest="${persist_long_safe_rest# }"
    case "$2" in
    "${persist_long_safe_flag}"*) return 1 ;;
    *) ;;
    esac
  done
  return 0
}

persist_short_safe() {
  [ -n "$1" ] || return 0
  case "$2" in
  *["$1"]*) return 1 ;;
  *) return 0 ;;
  esac
}

persist_args_safe() {
  if ! persist_viewer_flags "$1"; then
    persist_login_safe "$1" "$2"
    return
  fi
  persist_args_safe_flags="${PERSIST_REVAMPED_OUT}"
  persist_replay_safe "$2" || return 0
  persist_args_safe_rest="${2#* }"
  [ "${persist_args_safe_rest}" != "$2" ] || return 0
  while [ -n "${persist_args_safe_rest}" ]; do
    persist_args_safe_word="${persist_args_safe_rest%% *}"
    persist_args_safe_rest="${persist_args_safe_rest#"${persist_args_safe_word}"}"
    persist_args_safe_rest="${persist_args_safe_rest# }"
    [ "${persist_args_safe_word}" != -- ] || return 0
    persist_option_safe "${persist_args_safe_flags}" "${persist_args_safe_word}" || return 1
  done
  return 0
}

persist_sensitive() {
  persist_opt redact
  PERSIST_REVAMPED_OUT="ssh sudo su vault gpg pass op ssh-add openssl${PERSIST_REVAMPED_OUT:+ ${PERSIST_REVAMPED_OUT}}"
}

persist_replay_safe() {
  case "$1" in
  *"${PERSIST_REVAMPED_NL}"*) return 1 ;;
  *[\;\|\&\$\`\<\>\(\)\\\'\"\!]*) return 1 ;;
  *) return 0 ;;
  esac
}

persist_replay() {
  if [ -n "$2" ] && persist_replay_safe "$2"; then
    printf '%s' "$2"
    return 0
  fi
  printf '%s' "$1"
}

persist_is_shell() {
  case "$1" in
  bash | -bash | zsh | -zsh | fish | -fish | sh | -sh | dash | -dash | ksh | -ksh | tcsh | -tcsh | csh | -csh | ash | -ash) return 0 ;;
  *) return 1 ;;
  esac
}

persist_is_editor() {
  case "$1" in
  vim | nvim | vi | gvim | mvim) return 0 ;;
  *) return 1 ;;
  esac
}

persist_is_runtime() {
  case "$1" in
  node | bun | deno | python | python3 | python3.* | Python) return 0 ;;
  *) return 1 ;;
  esac
}

persist_is_name() {
  case "$1" in
  '' | *[!0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ._-]*) return 1 ;;
  [0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ]*) return 0 ;;
  *) return 1 ;;
  esac
}

persist_is_label() {
  case "$1" in
  '' | *[!0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ._-]*) return 1 ;;
  [abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ]*) return 0 ;;
  *) return 1 ;;
  esac
}

persist_is_id() {
  case "$1" in
  '' | *[!0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ-]*) return 1 ;;
  *) return 0 ;;
  esac
}

persist_is_number() {
  case "$1" in
  '' | *[!0123456789]*) return 1 ;;
  *) return 0 ;;
  esac
}

persist_ai_script() {
  persist_ai_script_rest="${1#* }"
  [ "${persist_ai_script_rest}" != "$1" ] || return 0
  while [ -n "${persist_ai_script_rest}" ]; do
    persist_ai_script_word="${persist_ai_script_rest%% *}"
    persist_ai_script_rest="${persist_ai_script_rest#"${persist_ai_script_word}"}"
    persist_ai_script_rest="${persist_ai_script_rest# }"
    case "${persist_ai_script_word}" in
    -* | '') continue ;;
    *) printf '%s' "${persist_ai_script_word##*/}" ;;
    esac
    return 0
  done
}

persist_ai_tool() {
  persist_ai_tool_name="$1"
  if persist_is_runtime "$1"; then
    persist_ai_tool_name=$(persist_ai_script "${2:-}")
  fi
  persist_ai_tool_list=" claude codex opencode copilot crush gemini qwen amp aider "
  case "${persist_ai_tool_list}" in
  *" ${persist_ai_tool_name} "*) printf '%s' "${persist_ai_tool_name}" ;;
  *) return 1 ;;
  esac
}

persist_runtime_tool() {
  persist_is_runtime "$1" || return 1
  persist_runtime_tool_name=$(persist_ai_script "$2")
  persist_is_name "${persist_runtime_tool_name}" || return 1
  command -v "${persist_runtime_tool_name}" >/dev/null 2>&1 || return 1
  printf '%s' "${persist_runtime_tool_name}"
}

persist_ai_id() {
  [ "$1" = claude ] && [ -n "${2:-}" ] || return 0
  persist_ai_id_file="${CLAUDE_CONFIG_DIR:-${HOME}/.claude}/sessions/$2.json"
  [ -f "${persist_ai_id_file}" ] || return 0
  persist_ai_id_rows=$(LC_ALL=C sed -n 's/.*"sessionId"[[:space:]]*:[[:space:]]*"\([0-9A-Za-z-][0-9A-Za-z-]*\)".*/\1/p' "${persist_ai_id_file}") || persist_ai_id_rows=""
  [ -n "${persist_ai_id_rows}" ] || return 0
  printf '%s\n' "${persist_ai_id_rows}" | sed -n '1p'
}

persist_ai_resume() {
  if [ -n "${2:-}" ] && persist_is_id "$2"; then
    case "$1" in
    claude) printf 'claude --resume %s' "$2" ;;
    codex) printf 'codex resume %s' "$2" ;;
    opencode) printf 'opencode --session %s' "$2" ;;
    copilot) printf 'copilot --resume=%s' "$2" ;;
    crush) printf 'crush --session %s' "$2" ;;
    *) persist_ai_latest "$1" ;;
    esac
    return 0
  fi
  persist_ai_latest "$1"
}

persist_ai_latest() {
  case "$1" in
  claude | opencode | copilot | crush | qwen) printf '%s --continue' "$1" ;;
  codex) printf 'codex resume --last' ;;
  gemini) printf 'gemini --resume latest' ;;
  amp) printf 'amp last' ;;
  aider) printf 'aider --restore-chat-history' ;;
  *) printf '%s' "$1" ;;
  esac
}

persist_rewrite_path() {
  if [ -z "$2" ] || [ "$2" = "$3" ]; then
    printf '%s' "$1"
    return 0
  fi
  case "$1" in
  "$2") printf '%s' "$3" ;;
  "$2"/*) printf '%s%s' "$3" "${1#"$2"}" ;;
  *) printf '%s' "$1" ;;
  esac
}

persist_expand_path() {
  persist_expand_path_value="$1"
  persist_expand_path_tilde='~'
  case "$1" in
  "${persist_expand_path_tilde}") persist_expand_path_value="$2" ;;
  "${persist_expand_path_tilde}/"*) persist_expand_path_value="$2/${1#"${persist_expand_path_tilde}/"}" ;;
  *) ;;
  esac
  persist_expand_path_value=$(printf '%s' "${persist_expand_path_value}" | HOME_VALUE="$2" HOST_VALUE="${3:-}" awk '
    {
      line = $0
      out = ""
      while ((at = index(line, "$HOME")) > 0) { out = out substr(line, 1, at - 1) ENVIRON["HOME_VALUE"]; line = substr(line, at + 5) }
      line = out line
      out = ""
      while ((at = index(line, "$HOSTNAME")) > 0) { out = out substr(line, 1, at - 1) ENVIRON["HOST_VALUE"]; line = substr(line, at + 9) }
      printf "%s", out line
    }
  ') || return
  printf '%s' "${persist_expand_path_value}"
}

persist_double() {
  persist_double_rest="$1"
  persist_double_out=""
  while :; do
    case "${persist_double_rest}" in
    *'#'*)
      persist_double_out="${persist_double_out}${persist_double_rest%%'#'*}##"
      persist_double_rest="${persist_double_rest#*'#'}"
      ;;
    *) break ;;
    esac
  done
  PERSIST_REVAMPED_OUT="${persist_double_out}${persist_double_rest}"
}

persist_quote() {
  persist_quote_rest="$1"
  persist_quote_out=""
  while :; do
    case "${persist_quote_rest}" in
    *"'"*)
      persist_quote_out="${persist_quote_out}${persist_quote_rest%%"'"*}'\\''"
      persist_quote_rest="${persist_quote_rest#*"'"}"
      ;;
    *) break ;;
    esac
  done
  PERSIST_REVAMPED_OUT="'${persist_quote_out}${persist_quote_rest}'"
}

persist_hash_free() {
  persist_quote "$1"
  persist_hash_free_rest="${PERSIST_REVAMPED_OUT}"
  persist_hash_free_out=""
  while :; do
    case "${persist_hash_free_rest}" in
    *'#'*)
      persist_hash_free_out="${persist_hash_free_out}${persist_hash_free_rest%%'#'*}'\"\$(printf '%b' '\\0043')\"'"
      persist_hash_free_rest="${persist_hash_free_rest#*'#'}"
      ;;
    *) break ;;
    esac
  done
  PERSIST_REVAMPED_OUT="${persist_hash_free_out}${persist_hash_free_rest}"
}
