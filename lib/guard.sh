#!/bin/sh

[ -n "${PERSIST_REVAMPED_GUARD_LOADED:-}" ] && return 0
PERSIST_REVAMPED_GUARD_LOADED=1

persist_live_sessions() {
  persist_live_sessions_list=$(tmux list-sessions -F "#{session_created}${PERSIST_REVAMPED_US}#{session_windows}${PERSIST_REVAMPED_US}#{session_name}" 2>/dev/null) || persist_live_sessions_list=""
  while IFS="${PERSIST_REVAMPED_US}" read -r persist_live_sessions_created persist_live_sessions_windows persist_live_sessions_name; do
    [ -n "${persist_live_sessions_name}" ] || continue
    persist_tracked "${persist_live_sessions_name}" || continue
    persist_field "${persist_live_sessions_name}"
    printf '%s\t%s\t%s\n' "${persist_live_sessions_created}" "${persist_live_sessions_windows}" "${PERSIST_REVAMPED_OUT}"
  done <<EOT
${persist_live_sessions_list}
EOT
}

persist_carry_pick() {
  PERSIST_REVAMPED_V_HELD="$3" awk -F '\t' -v ts="$2" '
    BEGIN { n = split(ENVIRON["PERSIST_REVAMPED_V_HELD"], rows, "\n"); for (i = 1; i <= n; i++) held[rows[i]] = 1 }
    FNR == NR { if ($1 == "window") saved[$2]++; next }
    !($3 in saved) || saved[$3] <= $2 + 0 { next }
    $1 + 0 > ts + 0 || (($1 "\t" $3) in held) { print $1 "\t" $3 }
  ' "$1" -
}

persist_carry_records() {
  PERSIST_REVAMPED_V_CARRY="$1" awk -F '\t' '
    BEGIN { n = split(ENVIRON["PERSIST_REVAMPED_V_CARRY"], rows, "\n"); for (i = 1; i <= n; i++) { sub(/^[^\t]*\t/, "", rows[i]); carry[rows[i]] = 1 } }
    FNR == 1 { file++ }
    file == 1 && ($1 == "window" || $1 == "pane") && ($2 in carry) { print }
    file == 1 { next }
    $1 == "header" { header = $0; next }
    !($2 in carry) { print }
    END { print header }
  ' "$2" "$3"
}

persist_file_time() {
  stat -L -c %Y -- "$1" 2>/dev/null || stat -L -f %m -- "$1" 2>/dev/null
}

persist_name_guard() {
  [ "${PERSIST_REVAMPED_V_GUARD}" = on ] || {
    revamped_tmux_set "${PERSIST_REVAMPED_OPT_CARRY}" ""
    return
  }
  [ -f "$1" ] || return 0
  persist_name_guard_ts=$(persist_file_time "$1") || return 0
  persist_is_number "${persist_name_guard_ts}" || return 0
  persist_name_guard_held=$(revamped_tmux_get "${PERSIST_REVAMPED_OPT_CARRY}") || persist_name_guard_held=""
  revamped_tmux_unword "${persist_name_guard_held}" || return
  persist_name_guard_live=$(persist_live_sessions) || return
  persist_name_guard_carry=$(printf '%s\n' "${persist_name_guard_live}" | persist_carry_pick "$1" "${persist_name_guard_ts}" "${REVAMPED_TMUX_VALUE}") || return
  revamped_tmux_word "${persist_name_guard_carry}"
  revamped_tmux_set "${PERSIST_REVAMPED_OPT_CARRY}" "${REVAMPED_TMUX_VALUE}" || return
  [ -n "${persist_name_guard_carry}" ] || return 0
  persist_name_guard_out=$(persist_carry_records "${persist_name_guard_carry}" "$1" "$2") || return
  printf '%s\n' "${persist_name_guard_out}" >"$2"
}
