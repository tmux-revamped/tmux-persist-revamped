#!/bin/sh

[ -n "${PERSIST_REVAMPED_HISTORY_LOADED:-}" ] && return 0
PERSIST_REVAMPED_HISTORY_LOADED=1

# shellcheck source=SCRIPTDIR/../lib/restore.sh
. "${REVAMPED_LIB:?}/restore.sh"

persist_history_place() {
  if [ -n "${1:-}" ] && ! persist_is_name "$1"; then
    revamped_cli_usage_error "'$1' is not a slot name" || return
  fi
  persist_save_dir || return
  persist_slot_file "${PERSIST_REVAMPED_OUT}" "${1:-}"
  PERSIST_REVAMPED_V_HISTORY="${PERSIST_REVAMPED_OUT%/*}/history"
  PERSIST_REVAMPED_V_BASE="${PERSIST_REVAMPED_OUT##*/}"
  PERSIST_REVAMPED_V_BASE="${PERSIST_REVAMPED_V_BASE%.txt}"
}

persist_history_row() {
  persist_history_row_windows=$(persist_count "$2" window)
  persist_history_row_panes=$(persist_count "$2" pane)
  persist_history_row_age=$(($3 - $1))
  if [ "${persist_history_row_age}" -lt 3600 ]; then
    persist_history_row_age="$((persist_history_row_age / 60))m"
  elif [ "${persist_history_row_age}" -lt 86400 ]; then
    persist_history_row_age="$((persist_history_row_age / 3600))h"
  else
    persist_history_row_age="$((persist_history_row_age / 86400))d"
  fi
  printf '%s  %4s ago  %s windows  %s panes\n' "$1" "${persist_history_row_age}" "${persist_history_row_windows}" "${persist_history_row_panes}"
}

persist_history() {
  persist_history_place "${1:-}" || return
  persist_history_sorted=$(persist_rotate_names "${PERSIST_REVAMPED_V_HISTORY}" "${PERSIST_REVAMPED_V_BASE}" -rn) || return
  if [ -z "${persist_history_sorted}" ]; then
    printf 'Nothing saved yet. The history of %s is empty.\n' "${1:-the last save}"
    return 0
  fi
  persist_now
  persist_history_now="${PERSIST_REVAMPED_OUT}"
  while IFS= read -r persist_history_name; do
    persist_history_stamp="${persist_history_name#"${PERSIST_REVAMPED_V_BASE}-"}"
    persist_history_row "${persist_history_stamp%.txt}" "${PERSIST_REVAMPED_V_HISTORY}/${persist_history_name}" "${persist_history_now}"
  done <<EOT
${persist_history_sorted}
EOT
}

persist_rename_session() {
  persist_field "$2"
  persist_rename_session_from="${PERSIST_REVAMPED_OUT}"
  persist_field "$3"
  awk -F '\t' -v OFS='\t' -v from="${persist_rename_session_from}" -v to="${PERSIST_REVAMPED_OUT}" '
    $1 == "header" { print; next }
    $2 != from { next }
    { $2 = to; print }
  ' "$1"
}

persist_rewind() {
  persist_is_number "${1:-}" || revamped_cli_usage_error "no save id given" || return
  persist_history_place "" || return
  persist_rewind_file="${PERSIST_REVAMPED_V_HISTORY}/${PERSIST_REVAMPED_V_BASE}-$1.txt"
  [ -f "${persist_rewind_file}" ] || revamped_cli_usage_error "no save '$1' in the history" || return
  persist_rewind_session="${2:-}"
  persist_rewind_name="${3:-${persist_rewind_session}}"
  if [ -n "${persist_rewind_session}" ] && tmux has-session -t "=${persist_rewind_name}" 2>/dev/null; then
    revamped_cli_die "stopped: a session named ${persist_rewind_name} is open." || return
  fi
  PERSIST_REVAMPED_TMP_ITEM=$(mktemp "${TMPDIR:-/tmp}/persist-item.XXXXXX") || return 1
  if [ -n "${persist_rewind_session}" ]; then
    persist_rename_session "${persist_rewind_file}" "${persist_rewind_session}" "${persist_rewind_name}" >"${PERSIST_REVAMPED_TMP_ITEM}" || return 1
    grep -q "^window${PERSIST_REVAMPED_TAB}" "${PERSIST_REVAMPED_TMP_ITEM}" || revamped_cli_usage_error "no session '${persist_rewind_session}' in save $1" || return
  else
    cp -f "${persist_rewind_file}" "${PERSIST_REVAMPED_TMP_ITEM}" || return 1
  fi
  persist_hook pre_restore_hook || return
  persist_restore_prepare "${PERSIST_REVAMPED_TMP_ITEM}" "" "" || return 1
  persist_rewind_status=0
  persist_restore_windows || persist_rewind_status=1
  persist_restore_panes || persist_rewind_status=1
  persist_restore_state || persist_rewind_status=1
  persist_restore_zoom || persist_rewind_status=1
  [ "${persist_rewind_status}" -eq 0 ] || revamped_cli_die "the restore of save $1 failed" || return
  persist_hook post_restore_hook || return
  printf 'Restored. Save %s is back%s.\n' "$1" "${persist_rewind_session:+ as ${persist_rewind_name}}"
}
