#!/bin/sh

[ -n "${PERSIST_REVAMPED_PERSIST_LOADED:-}" ] && return 0
PERSIST_REVAMPED_PERSIST_LOADED=1

# shellcheck source=SCRIPTDIR/../lib/state.sh
. "${REVAMPED_LIB:?}/state.sh"
# shellcheck source=SCRIPTDIR/../lib/rules.sh
. "${REVAMPED_LIB}/rules.sh"
# shellcheck source=SCRIPTDIR/../lib/command.sh
. "${REVAMPED_LIB}/command.sh"
# shellcheck source=SCRIPTDIR/../lib/platform.sh
. "${REVAMPED_LIB}/platform.sh"
# shellcheck source=SCRIPTDIR/../lib/tmux.sh
. "${REVAMPED_LIB}/tmux.sh"
# shellcheck source=SCRIPTDIR/../lib/log.sh
. "${REVAMPED_LIB}/log.sh"
# shellcheck source=SCRIPTDIR/../lib/notify.sh
. "${REVAMPED_LIB}/notify.sh"
# shellcheck source=SCRIPTDIR/../lib/ticker.sh
. "${REVAMPED_LIB}/ticker.sh"
# shellcheck source=SCRIPTDIR/../lib/guard.sh
. "${REVAMPED_LIB}/guard.sh"
# shellcheck source=SCRIPTDIR/../lib/capture.sh
. "${REVAMPED_LIB}/capture.sh"

persist_default() {
  PERSIST_REVAMPED_OUT=$(printf '%s\n' "${PERSIST_REVAMPED_SETTINGS}" | awk -F '\t' -v name="$1" '$1 == name { print $2; exit }')
}

persist_opt() {
  persist_opt_set="" persist_opt_env=""
  persist_opt_upper=$(printf '%s' "$1" | tr '[:lower:]' '[:upper:]') || return
  eval "persist_opt_set=\${PERSIST_REVAMPED_${persist_opt_upper}+set} persist_opt_env=\${PERSIST_REVAMPED_${persist_opt_upper}-}" || return
  if [ -n "${persist_opt_set}" ]; then
    PERSIST_REVAMPED_OUT="${persist_opt_env}"
    return 0
  fi
  persist_opt_value=$(revamped_tmux_get "@persist_revamped_$1") || return
  if [ -n "${persist_opt_value}" ]; then
    PERSIST_REVAMPED_OUT="${persist_opt_value}"
    return 0
  fi
  persist_default "$1"
}

persist_state() {
  persist_state_value=$(revamped_tmux_get "$1") || return
  persist_is_number "${persist_state_value}" || persist_state_value="$2"
  PERSIST_REVAMPED_OUT="${persist_state_value}"
}

persist_now() {
  PERSIST_REVAMPED_OUT=$(date +%s 2>/dev/null) || PERSIST_REVAMPED_OUT=0
}

persist_positive() {
  persist_is_number "$1" && [ "$1" -gt 0 ]
}

persist_socket_label() {
  persist_socket_label_path=$(tmux display-message -p '#{socket_path}' 2>/dev/null) || persist_socket_label_path=""
  persist_socket_label_tmp="${TMUX_TMPDIR:-/tmp}/tmux-$(id -u 2>/dev/null)" || return
  if [ -d "${persist_socket_label_tmp}" ]; then
    persist_socket_label_tmp=$(cd "${persist_socket_label_tmp}" && pwd -P) || return
  fi
  persist_socket_label_default="${persist_socket_label_tmp}/default"
  case "${persist_socket_label_path}" in
  '' | "${persist_socket_label_default}")
    PERSIST_REVAMPED_OUT=default
    return 0
    ;;
  *) ;;
  esac
  persist_socket_label_name="${persist_socket_label_path}"
  if [ "${persist_socket_label_path%/*}" = "${persist_socket_label_tmp}" ]; then
    persist_socket_label_name="${persist_socket_label_path##*/}"
  fi
  PERSIST_REVAMPED_OUT=$(printf '%s' "${persist_socket_label_name}" | LC_ALL=C tr -c 'A-Za-z0-9._-' '_')
}

persist_expand() {
  persist_expand_host=$(hostname 2>/dev/null) || persist_expand_host=""
  PERSIST_REVAMPED_OUT=$(persist_expand_path "$1" "${HOME}" "${persist_expand_host}")
}

persist_save_dir() {
  persist_opt dir || return
  if [ -n "${PERSIST_REVAMPED_OUT}" ]; then
    persist_expand "${PERSIST_REVAMPED_OUT}" || return
    persist_save_dir_base="${PERSIST_REVAMPED_OUT}"
  else
    persist_save_dir_base="${XDG_STATE_HOME:-${HOME}/.local/state}/tmux/persist"
  fi
  persist_opt scope_socket || return
  if [ "${PERSIST_REVAMPED_OUT}" != on ]; then
    PERSIST_REVAMPED_OUT="${persist_save_dir_base}"
    return 0
  fi
  persist_socket_label || return
  if [ "${PERSIST_REVAMPED_OUT}" = default ]; then
    PERSIST_REVAMPED_OUT="${persist_save_dir_base}"
    return 0
  fi
  PERSIST_REVAMPED_OUT="${persist_save_dir_base}/servers/${PERSIST_REVAMPED_OUT}"
}

persist_halt_file() {
  persist_opt halt_file || return
  if [ -n "${PERSIST_REVAMPED_OUT}" ]; then
    persist_expand "${PERSIST_REVAMPED_OUT}" || return
    return 0
  fi
  persist_save_dir || return
  PERSIST_REVAMPED_OUT="${PERSIST_REVAMPED_OUT}/no-restore"
}

persist_slot_file() {
  if [ -z "${2:-}" ]; then
    PERSIST_REVAMPED_OUT="$1/last.txt"
    return 0
  fi
  PERSIST_REVAMPED_OUT="$1/slots/$2.txt"
}

persist_hook() {
  persist_opt "$1" || return
  [ -n "${PERSIST_REVAMPED_OUT}" ] || return 0
  if revamped_has_command bash; then
    bash -c "${PERSIST_REVAMPED_OUT}" >/dev/null 2>&1 || :
    return 0
  fi
  sh -c "${PERSIST_REVAMPED_OUT}" >/dev/null 2>&1 || :
}

persist_child() {
  printf '%s\n' "$1" | awk -v pid="$2" -v expect="$3" '
    function below(p,    depth) {
      for (depth = 0; depth < 64 && p != ""; depth++) {
        p = parent[p]
        if (p == pid) { return 1 }
      }
      return 0
    }
    {
      count++
      ids[count] = $1
      parent[$1] = $2
      rest = $0
      sub(/^[ \t]*[0-9]+[ \t]+[0-9]+[ \t]+/, "", rest)
      text[$1] = rest
    }
    END {
      for (i = 1; i <= count; i++) {
        p = ids[i]
        if (!below(p)) { continue }
        if (fbpid == "" || p + 0 > fbpid + 0) { fbpid = p }
        if (expect == "" || found != "") { continue }
        base = text[p]
        sub(/ .*/, "", base)
        sub(/.*\//, "", base)
        if (index(base, expect) == 1) { found = text[p]; mpid = p }
      }
      if (found != "") { printf "%s\t%s", mpid, found } else if (expect == "" && fbpid != "") { printf "%s\t%s", fbpid, text[fbpid] }
    }
  '
}

persist_forest() {
  if revamped_is_macos; then
    ps -axo pid=,ppid=,command= 2>/dev/null || :
    return 0
  fi
  ps -eo pid=,ppid=,args= 2>/dev/null || ps -o pid=,ppid=,args= 2>/dev/null || :
}

persist_pane_program() {
  PERSIST_REVAMPED_PANE_CMD="$3"
  PERSIST_REVAMPED_PANE_FULL=""
  PERSIST_REVAMPED_PANE_AI=""
  persist_pane_program_child=""
  if [ -n "$1" ] && [ -n "$2" ]; then
    persist_pane_program_child=$(persist_child "$1" "$2" "$3")
  fi
  persist_pane_program_cmd="${persist_pane_program_child#*"${PERSIST_REVAMPED_TAB}"}"
  if [ "$4" = on ]; then
    PERSIST_REVAMPED_PANE_FULL="${persist_pane_program_cmd}"
  fi
  persist_pane_program_named=$(persist_runtime_tool "$3" "${persist_pane_program_cmd}") && PERSIST_REVAMPED_PANE_CMD="${persist_pane_program_named}"
  [ "$5" = on ] || return 0
  persist_pane_program_tool=$(persist_ai_tool "$3" "${persist_pane_program_cmd}") || return 0
  persist_pane_program_pid="${persist_pane_program_child%%"${PERSIST_REVAMPED_TAB}"*}"
  [ -n "${persist_pane_program_pid}" ] || persist_pane_program_pid="$2"
  PERSIST_REVAMPED_PANE_CMD="${persist_pane_program_tool}"
  PERSIST_REVAMPED_PANE_AI=$(persist_ai_id "${persist_pane_program_tool}" "${persist_pane_program_pid}" "$6" "$1")
}

persist_tracked() {
  [ -z "${PERSIST_REVAMPED_V_TRACK}" ] || persist_match "$1" "${PERSIST_REVAMPED_V_TRACK}" || return 1
  ! persist_match "$1" "${PERSIST_REVAMPED_V_IGNORE}"
}

persist_dump_windows() {
  persist_dump_windows_list=$(tmux list-windows -a -F "#{session_name}${PERSIST_REVAMPED_US}#{window_index}${PERSIST_REVAMPED_US}#{window_name}${PERSIST_REVAMPED_US}#{window_active}${PERSIST_REVAMPED_US}#{window_layout}${PERSIST_REVAMPED_US}#{window_zoomed_flag}" 2>/dev/null) || persist_dump_windows_list=""
  while IFS="${PERSIST_REVAMPED_US}" read -r persist_dump_windows_s persist_dump_windows_wi persist_dump_windows_wn persist_dump_windows_wa persist_dump_windows_wl persist_dump_windows_wz; do
    [ -n "${persist_dump_windows_s}" ] || continue
    persist_tracked "${persist_dump_windows_s}" || continue
    persist_join window "${persist_dump_windows_s}" "${persist_dump_windows_wi}" "${persist_dump_windows_wn}" "${persist_dump_windows_wa}" "${persist_dump_windows_wl}" "${persist_dump_windows_wz}"
  done <<EOF
${persist_dump_windows_list}
EOF
}

persist_dump_pane() {
  persist_dump_pane_content=""
  if [ "${PERSIST_REVAMPED_V_CAPTURE}" = on ] && ! persist_match "$6" "${PERSIST_REVAMPED_V_REDACT}"; then
    persist_pane_content "$1:$2.$3" "$9" "${10}" "${11}"
    persist_dump_pane_content="${PERSIST_REVAMPED_OUT}"
  fi
  persist_pane_program "${PERSIST_REVAMPED_V_FOREST}" "$7" "$6" "${PERSIST_REVAMPED_V_CAPTURE_ARGS}" "${PERSIST_REVAMPED_V_AI}" "$8"
  persist_fields pane "$1" "$2" "$3" "$4" "$5" "${PERSIST_REVAMPED_PANE_CMD}"
  persist_dump_pane_head="${PERSIST_REVAMPED_OUT}"
  if [ -n "${PERSIST_REVAMPED_PANE_AI}" ]; then
    persist_fields "${PERSIST_REVAMPED_PANE_FULL}" "${PERSIST_REVAMPED_PANE_AI}"
  else
    persist_fields "${PERSIST_REVAMPED_PANE_FULL}"
  fi
  printf '%s\t%s\t%s\n' "${persist_dump_pane_head}" "${persist_dump_pane_content}" "${PERSIST_REVAMPED_OUT}"
}

persist_dump_panes() {
  persist_opt capture_panes
  PERSIST_REVAMPED_V_CAPTURE="${PERSIST_REVAMPED_OUT}"
  persist_opt capture_args
  PERSIST_REVAMPED_V_CAPTURE_ARGS="${PERSIST_REVAMPED_OUT}"
  persist_opt scrollback
  PERSIST_REVAMPED_V_SCROLLBACK="${PERSIST_REVAMPED_OUT}"
  persist_is_number "${PERSIST_REVAMPED_V_SCROLLBACK}" || PERSIST_REVAMPED_V_SCROLLBACK=0
  persist_opt ai_resume
  PERSIST_REVAMPED_V_AI="${PERSIST_REVAMPED_OUT}"
  persist_sensitive
  PERSIST_REVAMPED_V_REDACT="${PERSIST_REVAMPED_OUT}"
  persist_capture_begin
  PERSIST_REVAMPED_V_FOREST=""
  if [ "${PERSIST_REVAMPED_V_CAPTURE_ARGS}" = on ] || [ "${PERSIST_REVAMPED_V_AI}" = on ]; then
    PERSIST_REVAMPED_V_FOREST=$(persist_forest)
  fi
  persist_dump_panes_list=$(tmux list-panes -a -F "#{session_name}${PERSIST_REVAMPED_US}#{window_index}${PERSIST_REVAMPED_US}#{pane_index}${PERSIST_REVAMPED_US}#{pane_active}${PERSIST_REVAMPED_US}#{pane_current_path}${PERSIST_REVAMPED_US}#{pane_current_command}${PERSIST_REVAMPED_US}#{pane_pid}${PERSIST_REVAMPED_US}#{pane_id}${PERSIST_REVAMPED_US}#{window_activity}${PERSIST_REVAMPED_US}#{pid} #{window_activity} #{history_size} #{history_bytes} #{pane_width}x#{pane_height}${PERSIST_REVAMPED_US}#{pane_title}" 2>/dev/null) || persist_dump_panes_list=""
  while IFS="${PERSIST_REVAMPED_US}" read -r persist_dump_panes_s persist_dump_panes_wi persist_dump_panes_pi persist_dump_panes_pa persist_dump_panes_pp persist_dump_panes_pc persist_dump_panes_pid persist_dump_panes_id persist_dump_panes_act persist_dump_panes_mark persist_dump_panes_title; do
    [ -n "${persist_dump_panes_s}" ] || continue
    persist_tracked "${persist_dump_panes_s}" || continue
    persist_dump_pane "${persist_dump_panes_s}" "${persist_dump_panes_wi}" "${persist_dump_panes_pi}" "${persist_dump_panes_pa}" "${persist_dump_panes_pp}" "${persist_dump_panes_pc}" "${persist_dump_panes_pid}" "${persist_dump_panes_title}" "${persist_dump_panes_id}" "${persist_dump_panes_act}" "${persist_dump_panes_mark}"
  done <<EOF
${persist_dump_panes_list}
EOF
  persist_capture_end
}

persist_dump() {
  persist_opt track
  PERSIST_REVAMPED_V_TRACK="${PERSIST_REVAMPED_OUT}"
  persist_opt ignore
  PERSIST_REVAMPED_V_IGNORE="${PERSIST_REVAMPED_OUT}"
  persist_dump_windows
  persist_dump_panes
  persist_now
  persist_join header "${PERSIST_REVAMPED_SCHEMA_VERSION}" "${HOME}" "${PERSIST_REVAMPED_OUT}"
}

persist_count() {
  [ -f "$1" ] || {
    printf '0'
    return 0
  }
  grep -c "^$2${PERSIST_REVAMPED_TAB}" "$1" || :
}

persist_header_field() {
  [ -f "$1" ] || return 0
  persist_header_field_rows=$(grep "^header${PERSIST_REVAMPED_TAB}" "$1") || persist_header_field_rows=""
  persist_header_field_line=$(printf '%s\n' "${persist_header_field_rows}" | sed -n '1p') || persist_header_field_line=""
  [ -n "${persist_header_field_line}" ] || return 0
  printf '%s\n' "${persist_header_field_line}" | cut -d "${PERSIST_REVAMPED_TAB}" -f "$2"
}

persist_body() {
  grep -v "^header${PERSIST_REVAMPED_TAB}" "$1" 2>/dev/null || :
}

persist_identical() {
  [ -e "$1" ] && [ -e "$2" ] || return 1
  persist_identical_one=$(persist_body "$1")
  persist_identical_two=$(persist_body "$2")
  [ "${persist_identical_one}" = "${persist_identical_two}" ]
}

persist_replacement_allowed() {
  persist_replacement_allowed_new=$(persist_count "$1" window)
  persist_replacement_allowed_old=$(persist_count "$2" window)
  [ "${persist_replacement_allowed_new}" -gt 0 ] && return 0
  [ "${persist_replacement_allowed_old}" -gt 0 ] && return 1
  return 0
}

persist_record_keys() {
  awk -F '\t' '
    $1 == "window" { print "w\t" $2 "\t" $3 }
    $1 == "pane" { print "p\t" $2 "\t" $3 "\t" $4 }
  ' "$1"
}

persist_missing() {
  awk '
    $0 == "--" { old = 1; next }
    !old { have[$0] = 1; next }
    $0 != "" && !($0 in have) { found = 1 }
    END { print found + 0 }
  '
}

persist_loses() {
  [ -f "$1" ] || return 1
  persist_loses_old=$(persist_record_keys "$1") || return 1
  persist_loses_new=$(persist_record_keys "$2") || return 1
  persist_loses_gone=$(printf '%s\n--\n%s\n' "${persist_loses_new}" "${persist_loses_old}" | persist_missing) || return 1
  [ "${persist_loses_gone}" = 1 ]
}

persist_hold_loss() {
  [ "${PERSIST_REVAMPED_V_GUARD}" = on ] || return 1
  if ! persist_loses "$1" "$2"; then
    revamped_tmux_set "${PERSIST_REVAMPED_OPT_LOSS_SUM}" "" || :
    return 1
  fi
  persist_opt loss_grace
  persist_hold_loss_grace="${PERSIST_REVAMPED_OUT}"
  persist_positive "${persist_hold_loss_grace}" || return 1
  persist_hold_loss_keys=$(persist_record_keys "$2") || return 1
  persist_hold_loss_sum=$(printf '%s\n' "${persist_hold_loss_keys}" | cksum) || return 1
  persist_now
  persist_hold_loss_now="${PERSIST_REVAMPED_OUT}"
  persist_hold_loss_pending=$(revamped_tmux_get "${PERSIST_REVAMPED_OPT_LOSS_SUM}") || persist_hold_loss_pending=""
  if [ "${persist_hold_loss_sum}" != "${persist_hold_loss_pending}" ]; then
    revamped_tmux_set "${PERSIST_REVAMPED_OPT_LOSS_SUM}" "${persist_hold_loss_sum}" || :
    revamped_tmux_set "${PERSIST_REVAMPED_OPT_LOSS_TS}" "${persist_hold_loss_now}" || :
    return 0
  fi
  persist_state "${PERSIST_REVAMPED_OPT_LOSS_TS}" 0
  [ $((persist_hold_loss_now - PERSIST_REVAMPED_OUT)) -lt "${persist_hold_loss_grace}" ]
}

persist_lock_acquire() {
  (
    set -C
    printf '%s\n' "$$" >"$1"
  ) 2>/dev/null && return 0
  persist_lock_acquire_old=$(find "$1" -maxdepth 0 -mmin "+${PERSIST_REVAMPED_LOCK_MINUTES}" 2>/dev/null) || persist_lock_acquire_old=""
  [ -n "${persist_lock_acquire_old}" ] || return 1
  rm -f "$1"
  (
    set -C
    printf '%s\n' "$$" >"$1"
  ) 2>/dev/null
}

persist_lock_release() {
  [ -z "${PERSIST_REVAMPED_LOCK_HELD}" ] || rm -f "${PERSIST_REVAMPED_LOCK_HELD}" || return
  PERSIST_REVAMPED_LOCK_HELD=""
}

persist_cleanup() {
  [ -z "${PERSIST_REVAMPED_TMP_SAVE}" ] || rm -f "${PERSIST_REVAMPED_TMP_SAVE}" || return
  [ -z "${PERSIST_REVAMPED_TMP_WORK}" ] || rm -f "${PERSIST_REVAMPED_TMP_WORK}" || return
  [ -z "${PERSIST_REVAMPED_TMP_LIVE}" ] || rm -f "${PERSIST_REVAMPED_TMP_LIVE}" || return
  [ -z "${PERSIST_REVAMPED_TMP_ITEM}" ] || rm -f "${PERSIST_REVAMPED_TMP_ITEM}" || return
  [ -z "${PERSIST_REVAMPED_TMP_LIST}" ] || rm -rf "${PERSIST_REVAMPED_TMP_LIST:?}" || return
  PERSIST_REVAMPED_TMP_SAVE=""
  PERSIST_REVAMPED_TMP_WORK=""
  PERSIST_REVAMPED_TMP_LIVE=""
  PERSIST_REVAMPED_TMP_ITEM=""
  PERSIST_REVAMPED_TMP_LIST=""
  persist_drop_paint || return
  persist_lock_release
}

persist_history_name() {
  persist_history_name_base="${1##*/}"
  persist_history_name_base="${persist_history_name_base%.txt}"
  persist_history_name_stamp="$3"
  persist_history_name_out="${persist_history_name_base}-${persist_history_name_stamp}.txt"
  while [ -e "$2/${persist_history_name_out}" ]; do
    persist_history_name_stamp=$((persist_history_name_stamp + 1))
    persist_history_name_out="${persist_history_name_base}-${persist_history_name_stamp}.txt"
  done
  PERSIST_REVAMPED_OUT="${persist_history_name_out}"
}

persist_adopt() {
  [ -f "$1" ] && [ ! -L "$1" ] || return 0
  mkdir -p "${1%/*}/history" 2>/dev/null || return 0
  persist_now
  persist_history_name "$1" "${1%/*}/history" "${PERSIST_REVAMPED_OUT}"
  mv -f "$1" "${1%/*}/history/${PERSIST_REVAMPED_OUT}" 2>/dev/null || return 0
  ln -sfn "history/${PERSIST_REVAMPED_OUT}" "$1" 2>/dev/null || :
}

persist_rotate_stamps() {
  for persist_rotate_stamps_file in "$1/$2-"*.txt; do
    [ -e "${persist_rotate_stamps_file}" ] || continue
    persist_rotate_stamps_stamp="${persist_rotate_stamps_file##*/}"
    persist_rotate_stamps_stamp="${persist_rotate_stamps_stamp#"$2-"}"
    persist_rotate_stamps_stamp="${persist_rotate_stamps_stamp%.txt}"
    persist_is_number "${persist_rotate_stamps_stamp}" || continue
    printf '%s %s\n' "${persist_rotate_stamps_stamp}" "${persist_rotate_stamps_file##*/}"
  done
}

persist_rotate_names() {
  persist_rotate_names_list=$(persist_rotate_stamps "$1" "$2") || return
  [ -n "${persist_rotate_names_list}" ] || return 0
  persist_rotate_names_list=$(printf '%s\n' "${persist_rotate_names_list}" | sort "$3") || return
  printf '%s\n' "${persist_rotate_names_list}" | cut -d ' ' -f 2
}

persist_rotate_trim() {
  awk -v keep="$1" -v now="$2" -v prefix="$3-" '
    { stamp = substr($0, length(prefix) + 1); sub(/[.]txt$/, "", stamp); age = now - stamp; tier = "" }
    age < 86400 { tier = "h" int(stamp / 3600) }
    age >= 86400 && age < 604800 { tier = "d" int(stamp / 86400) }
    NR <= keep { held[tier] = 1; next }
    tier != "" && !(tier in held) { held[tier] = 1; next }
    { print }
  '
}

persist_rotate() {
  persist_opt backups
  persist_rotate_keep="${PERSIST_REVAMPED_OUT}"
  persist_is_number "${persist_rotate_keep}" || persist_rotate_keep=5
  [ "${persist_rotate_keep}" -ge 1 ] || persist_rotate_keep=1
  persist_rotate_base="${1##*/}"
  persist_rotate_base="${persist_rotate_base%.txt}"
  persist_rotate_sorted=$(persist_rotate_names "${1%/*}/history" "${persist_rotate_base}" -rn) || persist_rotate_sorted=""
  persist_now
  persist_rotate_victims=$(printf '%s' "${persist_rotate_sorted}" | persist_rotate_trim "${persist_rotate_keep}" "${PERSIST_REVAMPED_OUT}" "${persist_rotate_base}") || persist_rotate_victims=""
  while IFS= read -r persist_rotate_victim; do
    [ -z "${persist_rotate_victim}" ] || rm -f "${1%/*}/history/${persist_rotate_victim}"
  done <<EOT
${persist_rotate_victims}
EOT
}

persist_alert() {
  persist_opt notify || return
  [ "${PERSIST_REVAMPED_OUT}" = 1 ] || return 0
  revamped_notify_send "Save failed" "$1"
}

persist_save_failed() {
  revamped_log_error persist_save "$1" || return
  persist_alert "$1" || return
  return 1
}

persist_drop_paint() {
  [ -z "${PERSIST_REVAMPED_TMP_PAINT}" ] || rm -f "${PERSIST_REVAMPED_TMP_PAINT}" || return
  PERSIST_REVAMPED_TMP_PAINT=""
}

persist_write() {
  PERSIST_REVAMPED_TMP_SAVE=$(mktemp "${1%/*}/.save.XXXXXX" 2>/dev/null) || persist_save_failed "mktemp in ${1%/*} failed" || return
  persist_dump >"${PERSIST_REVAMPED_TMP_SAVE}" 2>/dev/null || persist_save_failed "dump failed" || return
  persist_name_guard "$1" "${PERSIST_REVAMPED_TMP_SAVE}" || persist_save_failed "name guard failed" || return
  persist_replacement_allowed "${PERSIST_REVAMPED_TMP_SAVE}" "$1" || persist_save_failed "refused an empty dump over $1" || return
  if persist_hold_loss "$1" "${PERSIST_REVAMPED_TMP_SAVE}"; then
    PERSIST_REVAMPED_HELD=1
    return 0
  fi
  persist_adopt "$1"
  mkdir -p "${1%/*}/history" 2>/dev/null
  persist_now
  persist_history_name "$1" "${1%/*}/history" "${PERSIST_REVAMPED_OUT}"
  persist_write_name="${PERSIST_REVAMPED_OUT}"
  mv -f "${PERSIST_REVAMPED_TMP_SAVE}" "${1%/*}/history/${persist_write_name}" || persist_save_failed "could not write ${1%/*}/history/${persist_write_name}" || return
  PERSIST_REVAMPED_TMP_SAVE=""
  if persist_identical "${1%/*}/history/${persist_write_name}" "$1"; then
    rm -f "${1%/*}/history/${persist_write_name}"
  else
    ln -sfn "history/${persist_write_name}" "$1" 2>/dev/null || :
  fi
  persist_rotate "$1"
}

persist_save() {
  if [ -n "${1:-}" ] && ! persist_is_name "$1"; then
    revamped_log_error persist_save "bad slot name $1" || return
    return 1
  fi
  persist_save_dir || return
  persist_save_root="${PERSIST_REVAMPED_OUT}"
  persist_slot_file "${persist_save_root}" "${1:-}"
  PERSIST_REVAMPED_FILE="${PERSIST_REVAMPED_OUT}"
  mkdir -p "${PERSIST_REVAMPED_FILE%/*}" 2>/dev/null || persist_save_failed "mkdir ${PERSIST_REVAMPED_FILE%/*} failed" || return
  chmod 0700 "${persist_save_dir_base}" "${persist_save_root}" 2>/dev/null || :
  persist_lock_acquire "${persist_save_root}/.save.lock" || {
    revamped_log_error persist_save "another save holds ${persist_save_root}/.save.lock" || return
    return 1
  }
  PERSIST_REVAMPED_LOCK_HELD="${persist_save_root}/.save.lock"
  persist_hook pre_save_hook || return
  persist_save_status=0
  persist_write "${PERSIST_REVAMPED_FILE}" || persist_save_status=1
  persist_cleanup || return
  [ "${persist_save_status}" -eq 0 ] || return 1
  persist_hook post_save_hook
}

persist_in_grace() {
  persist_state "${PERSIST_REVAMPED_OPT_BOOT_TS}" 0
  persist_in_grace_boot="${PERSIST_REVAMPED_OUT}"
  persist_opt boot_grace
  persist_is_number "${PERSIST_REVAMPED_OUT}" || PERSIST_REVAMPED_OUT=0
  [ "${persist_in_grace_boot}" -gt 0 ] && [ $(($1 - persist_in_grace_boot)) -lt "${PERSIST_REVAMPED_OUT}" ]
}

persist_auto() {
  persist_opt interval || return
  persist_auto_interval="${PERSIST_REVAMPED_OUT}"
  persist_positive "${persist_auto_interval}" || return 0
  persist_now
  persist_auto_now="${PERSIST_REVAMPED_OUT}"
  persist_in_grace "${persist_auto_now}" && return 0
  persist_state "${PERSIST_REVAMPED_OPT_LAST_TS}" 0 || return
  [ $((persist_auto_now - PERSIST_REVAMPED_OUT)) -ge $((persist_auto_interval * 60)) ] || return 0
  persist_auto_status=0
  persist_guarded_save || persist_auto_status=$?
  [ "${persist_auto_status}" -eq 0 ] || return 0
  [ -z "${PERSIST_REVAMPED_HELD}" ] || return 0
  revamped_tmux_set "${PERSIST_REVAMPED_OPT_LAST_TS}" "${persist_auto_now}"
}

persist_event() {
  persist_opt event_debounce || return
  persist_event_debounce="${PERSIST_REVAMPED_OUT}"
  persist_positive "${persist_event_debounce}" || return 0
  persist_now
  persist_event_now="${PERSIST_REVAMPED_OUT}"
  persist_in_grace "${persist_event_now}" && return 0
  persist_state "${PERSIST_REVAMPED_OPT_EVENT_TS}" 0 || return
  [ $((persist_event_now - PERSIST_REVAMPED_OUT)) -ge "${persist_event_debounce}" ] || return 0
  revamped_tmux_set "${PERSIST_REVAMPED_OPT_EVENT_TS}" "${persist_event_now}" || return
  persist_guarded_save
}

persist_guarded_save() {
  PERSIST_REVAMPED_V_GUARD=on
  PERSIST_REVAMPED_HELD=""
  persist_guarded_save_status=0
  persist_save "" || persist_guarded_save_status=$?
  PERSIST_REVAMPED_V_GUARD=""
  return "${persist_guarded_save_status}"
}

persist_fingerprint() {
  PERSIST_REVAMPED_OUT=$(tmux list-panes -a -F "#{session_name}${PERSIST_REVAMPED_US}#{window_index}${PERSIST_REVAMPED_US}#{window_name}${PERSIST_REVAMPED_US}#{window_layout}${PERSIST_REVAMPED_US}#{pane_index}${PERSIST_REVAMPED_US}#{pane_current_path}${PERSIST_REVAMPED_US}#{pane_current_command}" 2>/dev/null) || PERSIST_REVAMPED_OUT=""
}

persist_watch_tick() {
  persist_fingerprint
  [ -n "${PERSIST_REVAMPED_OUT}" ] || return 0
  [ "${PERSIST_REVAMPED_OUT}" != "${PERSIST_REVAMPED_V_SEEN}" ] || return 0
  persist_watch_tick_print="${PERSIST_REVAMPED_OUT}"
  persist_now
  persist_in_grace "${PERSIST_REVAMPED_OUT}" && return 0
  persist_guarded_save || return 0
  [ -z "${PERSIST_REVAMPED_HELD}" ] || return 0
  PERSIST_REVAMPED_V_SEEN="${persist_watch_tick_print}"
}

persist_tick() {
  if [ -z "${PERSIST_REVAMPED_TICKED}" ]; then
    PERSIST_REVAMPED_TICKED=1
    persist_fingerprint
    PERSIST_REVAMPED_V_SEEN="${PERSIST_REVAMPED_OUT}"
    return 0
  fi
  [ "${PERSIST_REVAMPED_V_WATCH}" != on ] || persist_watch_tick
  if [ $((PERSIST_REVAMPED_V_TICKS % PERSIST_REVAMPED_V_EVERY)) -eq 0 ]; then
    persist_auto || :
  fi
  PERSIST_REVAMPED_V_TICKS=$((PERSIST_REVAMPED_V_TICKS + 1))
}

persist_daemon() {
  persist_daemon_tick="${PERSIST_REVAMPED_TICK_SECONDS}"
  persist_opt watch
  if persist_positive "${PERSIST_REVAMPED_OUT}"; then
    persist_daemon_tick="${PERSIST_REVAMPED_OUT}"
    PERSIST_REVAMPED_V_WATCH=on
  fi
  PERSIST_REVAMPED_V_EVERY=$((PERSIST_REVAMPED_TICK_SECONDS / persist_daemon_tick))
  [ "${PERSIST_REVAMPED_V_EVERY}" -ge 1 ] || PERSIST_REVAMPED_V_EVERY=1
  revamped_ticker_run "${PERSIST_REVAMPED_TICKER}" persist_tick "$$" "${persist_daemon_tick}"
}

persist_slots() {
  persist_save_dir || return
  for persist_slots_file in "${PERSIST_REVAMPED_OUT}/slots/"*.txt; do
    [ -e "${persist_slots_file}" ] || continue
    persist_slots_name="${persist_slots_file##*/}"
    printf '%s\n' "${persist_slots_name%.txt}"
  done
}

persist_preview() {
  persist_save_dir || return
  persist_slot_file "${PERSIST_REVAMPED_OUT}" "${1:-}"
  persist_preview_file="${PERSIST_REVAMPED_OUT}"
  if [ ! -f "${persist_preview_file}" ]; then
    printf 'no save at %s\n' "${persist_preview_file}"
    return 1
  fi
  persist_preview_schema=$(persist_header_field "${persist_preview_file}" 2) || return
  persist_preview_origin=$(persist_header_field "${persist_preview_file}" 3) || return
  persist_preview_windows=$(persist_count "${persist_preview_file}" window)
  persist_preview_panes=$(persist_count "${persist_preview_file}" pane)
  printf 'save:    %s\n' "${persist_preview_file}"
  printf 'schema:  %s\n' "${persist_preview_schema}"
  printf 'origin:  %s\n' "${persist_preview_origin}"
  printf 'windows: %s\n' "${persist_preview_windows}"
  printf 'panes:   %s\n' "${persist_preview_panes}"
}

persist_verify_report() {
  persist_verify_version=$(persist_header_field "$1" 2) || return
  persist_verify_stamp=$(persist_header_field "$1" 4) || return
  persist_verify_windows=$(persist_count "$1" window)
  persist_verify_status=0
  if [ -n "${persist_verify_version}" ]; then
    printf 'OK   schema version %s\n' "${persist_verify_version}"
  else
    printf 'WARN no schema header (legacy save)\n'
    persist_verify_status=1
  fi
  if [ "${persist_verify_windows}" -gt 0 ]; then
    printf 'OK   %s window record(s)\n' "${persist_verify_windows}"
  else
    printf 'FAIL no window records\n'
    persist_verify_status=1
  fi
  persist_verify_panes=$(persist_count "$1" pane)
  printf 'OK   %s pane record(s)\n' "${persist_verify_panes}"
  persist_now
  persist_verify_now="${PERSIST_REVAMPED_OUT}"
  persist_opt stale_secs || return
  persist_is_number "${PERSIST_REVAMPED_OUT}" || PERSIST_REVAMPED_OUT=0
  if persist_is_number "${persist_verify_stamp}" && [ "${PERSIST_REVAMPED_OUT}" -gt 0 ] && [ $((persist_verify_now - persist_verify_stamp)) -gt "${PERSIST_REVAMPED_OUT}" ]; then
    printf 'WARN save is stale (older than %ss)\n' "${PERSIST_REVAMPED_OUT}"
    persist_verify_status=1
  fi
  return "${persist_verify_status}"
}

persist_verify() {
  persist_save_dir || return
  persist_slot_file "${PERSIST_REVAMPED_OUT}" "${1:-}"
  persist_verify_file="${PERSIST_REVAMPED_OUT}"
  if [ ! -f "${persist_verify_file}" ]; then
    printf 'FAIL no save file at %s\n' "${persist_verify_file}"
    return 1
  fi
  persist_verify_report "${persist_verify_file}"
}

persist_setting_name() {
  persist_setting_name_raw=$(printf '%s\n' "${1#--}" | tr '-' '_') || return
  case " ${PERSIST_REVAMPED_NAMES} " in
  *" ${persist_setting_name_raw} "*) printf '%s\n' "${persist_setting_name_raw}" ;;
  *) printf '\n' ;;
  esac
}

persist_setting_rows() {
  persist_setting_rows_names=$(printf '%s\n' "${PERSIST_REVAMPED_KINDS}" | awk -F '\t' '{ print $1 }') || return
  while IFS= read -r persist_setting_rows_name; do
    persist_opt "${persist_setting_rows_name}" || return
    printf '%s\t%s\n' "${persist_setting_rows_name}" "${PERSIST_REVAMPED_OUT}"
  done <<EOT
${persist_setting_rows_names}
EOT
}
