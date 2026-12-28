#!/bin/sh

[ -n "${PERSIST_REVAMPED_RESTORE_LOADED:-}" ] && return 0
PERSIST_REVAMPED_RESTORE_LOADED=1

# shellcheck source=SCRIPTDIR/../lib/persist.sh
. "${REVAMPED_LIB:?}/persist.sh"

persist_lookup() {
  while IFS= read -r persist_lookup_line; do
    [ -n "${persist_lookup_line}" ] && [ "${persist_lookup_line%%"${PERSIST_REVAMPED_TAB}"*}" = "$2" ] || continue
    PERSIST_REVAMPED_OUT="${persist_lookup_line#*"${PERSIST_REVAMPED_TAB}"}"
    return 0
  done <<EOT
$1
EOT
  PERSIST_REVAMPED_OUT=""
  return 1
}

persist_line_in() {
  while IFS= read -r persist_line_in_item; do
    [ "${persist_line_in_item}" = "$2" ] && return 0
  done <<EOT
$1
EOT
  return 1
}

persist_keep() {
  [ -z "${PERSIST_REVAMPED_R_FILTER}" ] || [ "$1" = "${PERSIST_REVAMPED_R_FILTER}" ]
}

persist_boot_placeholders() {
  persist_boot_placeholders_list=$(tmux list-panes -a -F "#{session_windows}${PERSIST_REVAMPED_US}#{window_panes}${PERSIST_REVAMPED_US}#{session_name}:#{window_index}${PERSIST_REVAMPED_US}#{window_id}${PERSIST_REVAMPED_US}#{pane_start_command}${PERSIST_REVAMPED_US}#{pane_current_command}${PERSIST_REVAMPED_US}#{b:default-shell}" 2>/dev/null) || persist_boot_placeholders_list=""
  while IFS="${PERSIST_REVAMPED_US}" read -r persist_boot_placeholders_sw persist_boot_placeholders_wp persist_boot_placeholders_target persist_boot_placeholders_id persist_boot_placeholders_start persist_boot_placeholders_cmd persist_boot_placeholders_shell; do
    [ "${persist_boot_placeholders_sw}" = 1 ] && [ "${persist_boot_placeholders_wp}" = 1 ] && [ -z "${persist_boot_placeholders_start}" ] || continue
    if [ "${persist_boot_placeholders_cmd}" != "${persist_boot_placeholders_shell}" ]; then
      persist_await_shell "${persist_boot_placeholders_id}" || continue
      persist_boot_placeholders_cmd="${persist_await_shell_cmd}"
    fi
    printf '%s\t%s\t%s\n' "${persist_boot_placeholders_target}" "${persist_boot_placeholders_id}" "${persist_boot_placeholders_cmd}"
  done <<EOT
${persist_boot_placeholders_list}
EOT
}

persist_dir_set() {
  PERSIST_REVAMPED_R_DIR=""
  [ -z "$1" ] || persist_double "$1"
  [ -z "$1" ] || PERSIST_REVAMPED_R_DIR="${PERSIST_REVAMPED_OUT}"
}

persist_make() {
  PERSIST_REVAMPED_CREATED=""
  if [ -n "${PERSIST_REVAMPED_R_DIR}" ]; then
    set -- "$@" -c "${PERSIST_REVAMPED_R_DIR}"
  fi
  if [ "${PERSIST_REVAMPED_PRINT}" = 1 ]; then
    PERSIST_REVAMPED_CREATED=$(tmux "$@" -P -F '#{window_index}' 2>/dev/null) || PERSIST_REVAMPED_CREATED=""
    return 0
  fi
  tmux "$@" || :
}

persist_window_taken() {
  persist_window_taken_list=$(tmux list-windows -t "=$1" -F '#{window_index}' 2>/dev/null) || persist_window_taken_list=""
  printf '%s' "${persist_window_taken_list}" | grep -qx -- "$2"
}

persist_window_alive() {
  persist_window_alive_list=$(tmux list-windows -a -F '#{window_id}' 2>/dev/null) || persist_window_alive_list=""
  printf '%s' "${persist_window_alive_list}" | grep -qxF -- "$1"
}

persist_restore_session() {
  PERSIST_REVAMPED_PRINT=1
  persist_make new-session -d -s "$1" -n "$3"
  [ -n "${PERSIST_REVAMPED_CREATED}" ] && [ "${PERSIST_REVAMPED_CREATED}" != "$2" ] || return 0
  tmux move-window -s "$1:${PERSIST_REVAMPED_CREATED}" -t "$1:$2" || PERSIST_REVAMPED_LANDED="$1:${PERSIST_REVAMPED_CREATED}"
}

persist_restore_window() {
  PERSIST_REVAMPED_LANDED="$1:$2"
  PERSIST_REVAMPED_PRINT=0
  if ! tmux has-session -t "=$1" 2>/dev/null; then
    persist_restore_session "$1" "$2" "$3"
  elif persist_lookup "${PERSIST_REVAMPED_R_HOLD}" "$1:$2"; then
    persist_make new-window -k -t "$1:$2" -n "$3"
  elif ! persist_window_taken "$1" "$2"; then
    persist_make new-window -t "$1:$2" -n "$3"
  else
    PERSIST_REVAMPED_PRINT=1
    persist_make new-window -t "$1:" -n "$3"
    [ -z "${PERSIST_REVAMPED_CREATED}" ] || PERSIST_REVAMPED_LANDED="$1:${PERSIST_REVAMPED_CREATED}"
  fi
}

persist_restore_dirs() {
  while IFS="${PERSIST_REVAMPED_US}" read -r persist_restore_dirs_kind persist_restore_dirs_s persist_restore_dirs_wi _ _ persist_restore_dirs_pp _; do
    [ "${persist_restore_dirs_kind}" = pane ] || continue
    persist_text "${persist_restore_dirs_s}"
    persist_restore_dirs_name="${PERSIST_REVAMPED_OUT}"
    persist_text "${persist_restore_dirs_pp}"
    persist_restore_dirs_path=$(persist_rewrite_path "${PERSIST_REVAMPED_OUT}" "${PERSIST_REVAMPED_R_HOME}" "${HOME}")
    printf '%s:%s\t%s\n' "${persist_restore_dirs_name}" "${persist_restore_dirs_wi}" "${persist_restore_dirs_path}"
  done <"${PERSIST_REVAMPED_TMP_WORK}"
}

persist_restore_windows() {
  PERSIST_REVAMPED_MAP=""
  persist_restore_windows_done=""
  while IFS="${PERSIST_REVAMPED_US}" read -r persist_restore_windows_kind persist_restore_windows_s persist_restore_windows_wi persist_restore_windows_wn _; do
    [ "${persist_restore_windows_kind}" = window ] || continue
    persist_text "${persist_restore_windows_s}"
    persist_restore_windows_s="${PERSIST_REVAMPED_OUT}"
    persist_keep "${persist_restore_windows_s}" || continue
    persist_text "${persist_restore_windows_wn}"
    persist_restore_windows_wn="${PERSIST_REVAMPED_OUT}"
    persist_lookup "${PERSIST_REVAMPED_R_DIRS}" "${persist_restore_windows_s}:${persist_restore_windows_wi}" || :
    persist_dir_set "${PERSIST_REVAMPED_OUT}"
    persist_restore_window "${persist_restore_windows_s}" "${persist_restore_windows_wi}" "${persist_restore_windows_wn}"
    PERSIST_REVAMPED_MAP="${PERSIST_REVAMPED_MAP}${persist_restore_windows_s}:${persist_restore_windows_wi}${PERSIST_REVAMPED_TAB}${PERSIST_REVAMPED_LANDED}${PERSIST_REVAMPED_NL}"
    persist_restore_windows_done="${persist_restore_windows_done}${persist_restore_windows_s}${PERSIST_REVAMPED_NL}"
  done <"${PERSIST_REVAMPED_TMP_WORK}"
  persist_drop_placeholders "${persist_restore_windows_done}"
}

persist_drop_placeholders() {
  while IFS="${PERSIST_REVAMPED_TAB}" read -r persist_drop_placeholders_target persist_drop_placeholders_id _; do
    [ -n "${persist_drop_placeholders_id}" ] || continue
    persist_line_in "$1" "${persist_drop_placeholders_target%:*}" || continue
    persist_window_alive "${persist_drop_placeholders_id}" || continue
    tmux kill-window -t "${persist_drop_placeholders_id}" || :
  done <<EOT
${PERSIST_REVAMPED_R_HOLD}
EOT
  persist_drop_boot_sessions "$1"
}

persist_drop_boot_sessions() {
  [ -n "$1" ] || return 0
  persist_drop_boot_sessions_to="${1%%"${PERSIST_REVAMPED_NL}"*}"
  while IFS="${PERSIST_REVAMPED_TAB}" read -r persist_drop_boot_sessions_target persist_drop_boot_sessions_id persist_drop_boot_sessions_cmd; do
    persist_drop_boot_sessions_name="${persist_drop_boot_sessions_target%:*}"
    persist_is_number "${persist_drop_boot_sessions_name}" || continue
    ! persist_line_in "$1" "${persist_drop_boot_sessions_name}" || continue
    persist_boot_pristine "${persist_drop_boot_sessions_name}" "${persist_drop_boot_sessions_id}" "${persist_drop_boot_sessions_cmd}" || continue
    persist_boot_switch "${persist_drop_boot_sessions_name}" "${persist_drop_boot_sessions_to}"
    tmux kill-session -t "=${persist_drop_boot_sessions_name}" || :
  done <<EOT
${PERSIST_REVAMPED_R_HOLD}
EOT
}

persist_boot_pristine() {
  persist_boot_pristine_list=$(tmux list-panes -s -t "=$1" -F "#{session_windows}${PERSIST_REVAMPED_US}#{window_panes}${PERSIST_REVAMPED_US}#{window_id}${PERSIST_REVAMPED_US}#{pane_current_command}" 2>/dev/null) || return 1
  [ "${persist_boot_pristine_list}" = "1${PERSIST_REVAMPED_US}1${PERSIST_REVAMPED_US}$2${PERSIST_REVAMPED_US}$3" ]
}

persist_boot_switch() {
  persist_boot_switch_clients=$(tmux list-clients -t "=$1" -F '#{client_name}' 2>/dev/null) || persist_boot_switch_clients=""
  while IFS= read -r persist_boot_switch_client; do
    [ -z "${persist_boot_switch_client}" ] || tmux switch-client -c "${persist_boot_switch_client}" -t "=$2" || :
  done <<EOT
${persist_boot_switch_clients}
EOT
}

persist_restored_target() {
  persist_lookup "${PERSIST_REVAMPED_MAP}" "$1" || PERSIST_REVAMPED_OUT="$1"
}

persist_await_shell() {
  persist_await_shell_tries=0
  while [ "${persist_await_shell_tries}" -lt "${PERSIST_REVAMPED_SHELL_TRIES}" ]; do
    persist_await_shell_cmd=$(tmux display-message -p -t "$1" '#{pane_current_command}' 2>/dev/null) || persist_await_shell_cmd=""
    persist_is_shell "${persist_await_shell_cmd}" && return 0
    persist_await_shell_tries=$((persist_await_shell_tries + 1))
    sleep 0.1
  done
  return 1
}

persist_pane_command() {
  if [ "${PERSIST_REVAMPED_R_VIM}" = on ] && persist_is_editor "$1" && [ -f "$4/Session.vim" ]; then
    printf 'R%s -S' "$1"
  elif [ "${PERSIST_REVAMPED_R_AI}" = on ] && persist_ai_tool "$1" >/dev/null; then
    printf 'R'
    persist_ai_resume "$1" "$3" "$4" "$2"
  elif persist_match "$1" "${PERSIST_REVAMPED_R_PROCS}"; then
    printf 'R'
    persist_replay "$1" "$2"
  elif persist_args_safe "$1" "$2"; then
    printf 'R'
    persist_replay "$1" "$2"
  elif [ -n "$1" ] && ! persist_is_shell "$1"; then
    printf 'T'
    persist_replay "$1" "$2"
  fi
}

persist_repaint() {
  persist_save_dir
  persist_drop_paint || return 0
  persist_repaint_file=$(mktemp "${PERSIST_REVAMPED_OUT}/.save.XXXXXX" 2>/dev/null) || return 0
  PERSIST_REVAMPED_TMP_PAINT="${persist_repaint_file}"
  printf '%s\n' "$2" >"${persist_repaint_file}" 2>/dev/null || return 0
  PERSIST_REVAMPED_TMP_PAINT=""
  persist_quote "${persist_repaint_file}"
  tmux send-keys -t "$1" "clear; cat -- ${PERSIST_REVAMPED_OUT}; command rm -f -- ${PERSIST_REVAMPED_OUT}" Enter || return 0
  PERSIST_REVAMPED_V_PAINT="${persist_repaint_file}"
}

persist_restore_pane() {
  persist_restored_target "$1:$2"
  persist_restore_pane_key="${PERSIST_REVAMPED_OUT}"
  persist_dir_set "$5"
  case " ${PERSIST_REVAMPED_R_SEEN} " in
  *" ${persist_restore_pane_key} "*)
    PERSIST_REVAMPED_PRINT=0
    persist_make split-window -t "${persist_restore_pane_key}"
    ;;
  *) PERSIST_REVAMPED_R_SEEN="${PERSIST_REVAMPED_R_SEEN} ${persist_restore_pane_key}" ;;
  esac
  persist_ai_key "$6" "$9" "$5"
  persist_restore_pane_cmd=$(persist_pane_command "$6" "$8" "${PERSIST_REVAMPED_V_KEY}" "$5")
  [ -n "$7" ] || [ -n "${persist_restore_pane_cmd}" ] || return 0
  persist_await_shell "${persist_restore_pane_key}" || return 0
  PERSIST_REVAMPED_V_PAINT=""
  [ -z "$7" ] || persist_repaint "${persist_restore_pane_key}" "$7"
  persist_launch "${persist_restore_pane_key}" "${persist_restore_pane_cmd}"
}

persist_launch() {
  persist_launch_line="${2#?}"
  case "$2" in
  R?*) tmux send-keys -t "$1" "${persist_launch_line}" Enter || : ;;
  T?*)
    persist_await_paint
    persist_await_prompt "$1"
    tmux send-keys -t "$1" -l -- "${persist_launch_line}" || :
    ;;
  *) ;;
  esac
}

persist_await_paint() {
  persist_await_paint_tries=0
  while [ -n "${PERSIST_REVAMPED_V_PAINT}" ] && [ -e "${PERSIST_REVAMPED_V_PAINT}" ] && [ "${persist_await_paint_tries}" -lt "${PERSIST_REVAMPED_SHELL_TRIES}" ]; do
    persist_await_paint_tries=$((persist_await_paint_tries + 1))
    sleep 0.1
  done
  PERSIST_REVAMPED_V_PAINT=""
}

persist_await_prompt() {
  persist_await_prompt_tries=0
  while [ "${persist_await_prompt_tries}" -lt "${PERSIST_REVAMPED_SHELL_TRIES}" ]; do
    persist_await_prompt_x=$(tmux display-message -p -t "$1" '#{cursor_x}' 2>/dev/null) || persist_await_prompt_x=0
    [ "${persist_await_prompt_x}" = 0 ] || return 0
    persist_await_prompt_tries=$((persist_await_prompt_tries + 1))
    sleep 0.1
  done
}

persist_restore_panes() {
  PERSIST_REVAMPED_R_SEEN=""
  while IFS="${PERSIST_REVAMPED_US}" read -r persist_restore_panes_kind persist_restore_panes_s persist_restore_panes_wi persist_restore_panes_pi persist_restore_panes_pa persist_restore_panes_pp persist_restore_panes_pc persist_restore_panes_content persist_restore_panes_full persist_restore_panes_ai; do
    [ "${persist_restore_panes_kind}" = pane ] || continue
    persist_text "${persist_restore_panes_s}"
    persist_restore_panes_s="${PERSIST_REVAMPED_OUT}"
    persist_keep "${persist_restore_panes_s}" || continue
    persist_text "${persist_restore_panes_pp}"
    persist_restore_panes_path=$(persist_rewrite_path "${PERSIST_REVAMPED_OUT}" "${PERSIST_REVAMPED_R_HOME}" "${HOME}")
    persist_text "${persist_restore_panes_pc}"
    persist_restore_panes_pc="${PERSIST_REVAMPED_OUT}"
    persist_text "${persist_restore_panes_content}"
    persist_restore_panes_content="${PERSIST_REVAMPED_OUT}"
    persist_text "${persist_restore_panes_full}"
    persist_restore_panes_full="${PERSIST_REVAMPED_OUT}"
    persist_restore_pane "${persist_restore_panes_s}" "${persist_restore_panes_wi}" "${persist_restore_panes_pi}" "${persist_restore_panes_pa}" "${persist_restore_panes_path}" "${persist_restore_panes_pc}" "${persist_restore_panes_content}" "${persist_restore_panes_full}" "${persist_restore_panes_ai}"
  done <"${PERSIST_REVAMPED_TMP_WORK}"
}

persist_restore_window_state() {
  persist_restored_target "$1:$2"
  persist_restore_window_state_target="${PERSIST_REVAMPED_OUT}"
  persist_text "$5"
  if [ -n "${PERSIST_REVAMPED_OUT}" ]; then
    tmux select-layout -t "${persist_restore_window_state_target}" "${PERSIST_REVAMPED_OUT}" || :
  fi
  if [ "$4" = 1 ]; then
    tmux select-window -t "${persist_restore_window_state_target}" || :
  fi
}

persist_restore_state() {
  while IFS="${PERSIST_REVAMPED_US}" read -r persist_restore_state_kind persist_restore_state_s persist_restore_state_wi persist_restore_state_a persist_restore_state_b persist_restore_state_c _; do
    persist_text "${persist_restore_state_s}"
    persist_restore_state_s="${PERSIST_REVAMPED_OUT}"
    persist_keep "${persist_restore_state_s}" || continue
    case "${persist_restore_state_kind}" in
    window) persist_restore_window_state "${persist_restore_state_s}" "${persist_restore_state_wi}" "${persist_restore_state_a}" "${persist_restore_state_b}" "${persist_restore_state_c}" ;;
    pane) persist_restore_pane_active "${persist_restore_state_s}" "${persist_restore_state_wi}" "${persist_restore_state_a}" "${persist_restore_state_b}" ;;
    *) ;;
    esac
  done <"${PERSIST_REVAMPED_TMP_WORK}"
}

persist_restore_pane_active() {
  [ "$4" = 1 ] || return 0
  persist_restored_target "$1:$2"
  tmux select-pane -t "${PERSIST_REVAMPED_OUT}.$3" || :
}

persist_restore_zoom() {
  while IFS="${PERSIST_REVAMPED_US}" read -r persist_restore_zoom_kind persist_restore_zoom_s persist_restore_zoom_wi _ _ _ persist_restore_zoom_wz; do
    [ "${persist_restore_zoom_kind}" = window ] && [ "${persist_restore_zoom_wz}" = 1 ] || continue
    persist_text "${persist_restore_zoom_s}"
    persist_keep "${PERSIST_REVAMPED_OUT}" || continue
    persist_restored_target "${PERSIST_REVAMPED_OUT}:${persist_restore_zoom_wi}"
    tmux resize-pane -Z -t "${PERSIST_REVAMPED_OUT}" || :
  done <"${PERSIST_REVAMPED_TMP_WORK}"
}

persist_restore_prepare() {
  persist_opt processes
  PERSIST_REVAMPED_R_PROCS="${PERSIST_REVAMPED_OUT}"
  persist_opt vim_sessions
  PERSIST_REVAMPED_R_VIM="${PERSIST_REVAMPED_OUT}"
  persist_opt ai_resume
  PERSIST_REVAMPED_R_AI="${PERSIST_REVAMPED_OUT}"
  PERSIST_REVAMPED_R_HOME=""
  persist_opt rewrite_home
  if [ "${PERSIST_REVAMPED_OUT}" = on ]; then
    PERSIST_REVAMPED_R_HOME=$(persist_header_field "$1" 3)
  fi
  PERSIST_REVAMPED_R_FILTER="$2"
  PERSIST_REVAMPED_R_HOLD="$3"
  PERSIST_REVAMPED_TMP_WORK=$(mktemp "${TMPDIR:-/tmp}/persist-work.XXXXXX") || return 1
  tr '\t' '\037' <"$1" >"${PERSIST_REVAMPED_TMP_WORK}"
  PERSIST_REVAMPED_R_DIRS=$(persist_restore_dirs)
}

persist_restore() {
  persist_save_dir || return
  persist_slot_file "${PERSIST_REVAMPED_OUT}" "${1:-}"
  PERSIST_REVAMPED_FILE="${PERSIST_REVAMPED_OUT}"
  [ -f "${PERSIST_REVAMPED_FILE}" ] || return 1
  persist_hook pre_restore_hook || return
  persist_restore_prepare "${PERSIST_REVAMPED_FILE}" "${2:-}" "${3:-}" || return 1
  persist_restore_status=0
  persist_restore_windows || persist_restore_status=1
  persist_restore_panes || persist_restore_status=1
  persist_restore_state || persist_restore_status=1
  persist_restore_zoom || persist_restore_status=1
  persist_cleanup || return
  [ "${persist_restore_status}" -eq 0 ] || return 1
  persist_hook post_restore_hook
}

persist_restore_command() {
  persist_restore "$@" && return 0
  [ ! -f "${PERSIST_REVAMPED_FILE}" ] || return 1
  tmux display-message "persist-revamped: nothing saved to restore" || :
}

persist_merge() {
  if tmux has-session -t "=$1" 2>/dev/null; then
    return 0
  fi
  persist_restore "${2:-}" "$1"
}

persist_boot() {
  persist_opt restore_on_start || return
  [ "${PERSIST_REVAMPED_OUT}" = on ] || return 0
  persist_halt_file || return
  if [ -f "${PERSIST_REVAMPED_OUT}" ]; then
    revamped_tmux_set "${PERSIST_REVAMPED_OPT_BOOTED}" 1 || return
    return 0
  fi
  persist_boot_booted=$(revamped_tmux_get "${PERSIST_REVAMPED_OPT_BOOTED}") || return
  [ "${persist_boot_booted}" != 1 ] || return 0
  revamped_tmux_set "${PERSIST_REVAMPED_OPT_BOOTED}" 1 || return
  persist_boot_holders=$(persist_boot_placeholders)
  persist_restore "" "" "${persist_boot_holders}" || :
  persist_now
  revamped_tmux_set "${PERSIST_REVAMPED_OPT_BOOT_TS}" "${PERSIST_REVAMPED_OUT}"
}
