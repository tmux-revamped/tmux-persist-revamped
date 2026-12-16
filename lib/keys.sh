#!/bin/sh

[ -n "${PERSIST_REVAMPED_KEYS_LOADED:-}" ] && return 0
PERSIST_REVAMPED_KEYS_LOADED=1

# shellcheck source=SCRIPTDIR/../lib/agent.sh
. "${REVAMPED_LIB:?}/agent.sh"

persist_carried() {
  persist_carried_env=$(env) || persist_carried_env=""
  printf '%s\n' "${persist_carried_env}" | PERSIST_REVAMPED_WANTED="${PERSIST_REVAMPED_CARRIED}" awk '
    BEGIN {
      count = split(ENVIRON["PERSIST_REVAMPED_WANTED"], name, " ")
      for (i = 1; i <= count; i++) { wanted["PERSIST_REVAMPED_" toupper(name[i])] = i }
    }
    {
      at = index($0, "=")
      key = substr($0, 1, at - 1)
      if (key in wanted) { given[wanted[key]] = 1; value[wanted[key]] = substr($0, at + 1) }
    }
    END {
      for (i = 1; i <= count; i++) {
        if (!given[i]) { continue }
        flag = name[i]
        gsub(/_/, "-", flag)
        print flag "\t" value[i]
      }
    }
  '
}

persist_tools() {
  persist_tools_path="${REVAMPED_LIB%/lib}/bin/persist-revamped"
  persist_quote "${persist_tools_path}"
  persist_double "${PERSIST_REVAMPED_OUT}"
  PERSIST_REVAMPED_RUN="${PERSIST_REVAMPED_OUT}"
  persist_hash_free "${persist_tools_path}"
  PERSIST_REVAMPED_POP="${PERSIST_REVAMPED_OUT}"
  persist_tools_rows=$(persist_carried)
  while IFS="${PERSIST_REVAMPED_TAB}" read -r persist_tools_flag persist_tools_value; do
    [ -n "${persist_tools_flag}" ] || continue
    persist_quote "${persist_tools_value}"
    persist_double "${PERSIST_REVAMPED_OUT}"
    PERSIST_REVAMPED_RUN="${PERSIST_REVAMPED_RUN} --${persist_tools_flag} ${PERSIST_REVAMPED_OUT}"
    persist_hash_free "${persist_tools_value}"
    PERSIST_REVAMPED_POP="${PERSIST_REVAMPED_POP} --${persist_tools_flag} ${PERSIST_REVAMPED_OUT}"
  done <<EOT
${persist_tools_rows}
EOT
}

persist_held() {
  persist_held_keys=$(tmux list-keys -T prefix 2>/dev/null) || persist_held_keys=""
  printf '%s' "${persist_held_keys}" | awk '
    {
      at = 2
      if ($at == "-r") { at++ }
      if ($at == "-T") { at += 2 }
      key = $at
      if (key ~ /^\\./) { key = substr(key, 2) }
      rest = ""
      for (i = at + 1; i <= NF; i++) { rest = rest " " $i }
      if (index(rest, "persist-revamped") == 0) { printf "%s ", key }
    }
  '
}

persist_bind() {
  case "$1" in
  '' | off) return 0 ;;
  *) ;;
  esac
  persist_bind_key="$1"
  persist_bind_default="$2"
  shift 2
  if [ "${persist_bind_key}" = "${persist_bind_default}" ]; then
    case " ${PERSIST_REVAMPED_KEYS}" in
    *" ${persist_bind_key} "*)
      PERSIST_REVAMPED_SKIPPED="${PERSIST_REVAMPED_SKIPPED}${PERSIST_REVAMPED_SKIPPED:+ }${persist_bind_key}"
      return 0
      ;;
    *) ;;
    esac
  fi
  if tmux bind-key "${persist_bind_key}" "$@"; then
    PERSIST_REVAMPED_BOUND=$((PERSIST_REVAMPED_BOUND + 1))
    return 0
  fi
  persist_apply_status=1
}

persist_bind_keys() {
  persist_opt save_key
  persist_bind "${PERSIST_REVAMPED_OUT}" "${PERSIST_REVAMPED_DEFAULT_SAVE_KEY}" run-shell "${PERSIST_REVAMPED_RUN} save >/dev/null"
  persist_opt restore_key
  persist_bind "${PERSIST_REVAMPED_OUT}" "${PERSIST_REVAMPED_DEFAULT_RESTORE_KEY}" run-shell "${PERSIST_REVAMPED_RUN} restore >/dev/null"
  persist_opt pick_key
  persist_bind "${PERSIST_REVAMPED_OUT}" "" display-popup -E "${PERSIST_REVAMPED_POP} pick"
}

persist_hook_indices() {
  persist_hook_indices_hooks=$(tmux show-hooks -g "$1" 2>/dev/null) || persist_hook_indices_hooks=""
  while IFS= read -r persist_hook_indices_line; do
    case "${persist_hook_indices_line}" in
    *"/bin/persist-revamped"*" event"*)
      persist_hook_indices_index="${persist_hook_indices_line%%]*}"
      printf '%s\n' "${persist_hook_indices_index#*\[}"
      ;;
    *) ;;
    esac
  done <<EOT
${persist_hook_indices_hooks}
EOT
}

persist_hook_set() {
  persist_hook_set_found=$(persist_hook_indices "$1")
  if [ "$2" = on ]; then
    [ -n "${persist_hook_set_found}" ] && return 0
    persist_quote "${PERSIST_REVAMPED_POP} event"
    tmux set-hook -ga "$1" "run-shell -b ${PERSIST_REVAMPED_OUT}" || persist_apply_status=1
    return 0
  fi
  while IFS= read -r persist_hook_set_index; do
    [ -z "${persist_hook_set_index}" ] || tmux set-hook -gu "$1[${persist_hook_set_index}]" || persist_apply_status=1
  done <<EOT
${persist_hook_set_found}
EOT
}

persist_hooks() {
  persist_opt event_debounce
  persist_hooks_state=off
  if persist_positive "${PERSIST_REVAMPED_OUT}"; then
    persist_hooks_state=on
  fi
  persist_hook_set session-closed "${persist_hooks_state}"
  persist_hook_set window-unlinked "${persist_hooks_state}"
}

persist_daemon_sync() {
  persist_opt interval
  persist_daemon_sync_interval="${PERSIST_REVAMPED_OUT}"
  persist_opt watch
  if persist_positive "${persist_daemon_sync_interval}" || persist_positive "${PERSIST_REVAMPED_OUT}"; then
    revamped_ticker_start "${REVAMPED_LIB%/lib}/bin/persist-revamped"
    return 0
  fi
  revamped_tmux_unset "@${PERSIST_REVAMPED_TICKER}_ticker_pid"
}

persist_apply() {
  persist_apply_status=0
  persist_tools
  PERSIST_REVAMPED_KEYS=$(persist_held)
  PERSIST_REVAMPED_SKIPPED=""
  PERSIST_REVAMPED_BOUND=0
  persist_bind_keys
  persist_hooks
  tmux run-shell -b "${PERSIST_REVAMPED_RUN} boot-sync" || persist_apply_status=1
  tmux run-shell -b "${PERSIST_REVAMPED_RUN} boot" || persist_apply_status=1
  persist_daemon_sync
  return "${persist_apply_status}"
}
