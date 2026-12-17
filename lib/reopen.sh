#!/bin/sh

[ -n "${PERSIST_REVAMPED_REOPEN_LOADED:-}" ] && return 0
PERSIST_REVAMPED_REOPEN_LOADED=1

# shellcheck source=SCRIPTDIR/../lib/restore.sh
. "${REVAMPED_LIB:?}/restore.sh"

persist_live_dump() {
  persist_dump_windows
  persist_live_dump_list=$(tmux list-panes -a -F "#{session_name}${PERSIST_REVAMPED_US}#{window_index}${PERSIST_REVAMPED_US}#{pane_index}${PERSIST_REVAMPED_US}#{pane_current_path}" 2>/dev/null) || persist_live_dump_list=""
  while IFS="${PERSIST_REVAMPED_US}" read -r persist_live_dump_s persist_live_dump_wi persist_live_dump_pi persist_live_dump_pp; do
    [ -n "${persist_live_dump_s}" ] || continue
    persist_join pane "${persist_live_dump_s}" "${persist_live_dump_wi}" "${persist_live_dump_pi}" 0 "${persist_live_dump_pp}"
  done <<EOF
${persist_live_dump_list}
EOF
  persist_now
  persist_join header "${PERSIST_REVAMPED_SCHEMA_VERSION}" "${HOME}" "${PERSIST_REVAMPED_OUT}"
}

persist_history_files() {
  persist_history_files_sorted=$(persist_rotate_names "$1" last -n) || return
  while IFS= read -r persist_history_files_name; do
    [ -z "${persist_history_files_name}" ] || printf '%s/%s\n' "$1" "${persist_history_files_name}"
  done <<EOT
${persist_history_files_sorted}
EOT
}

persist_closed_scan() {
  persist_closed_scan_pick="$1"
  shift
  persist_now
  awk -F '\t' -v now="${PERSIST_REVAMPED_OUT}" -v pick="${persist_closed_scan_pick}" '
    FNR == 1 { f++ }
    $1 == "header" { stamp[f] = $4; head[f] = $0; next }
    $1 == "window" {
      k = f SUBSEP $2 SUBSEP $3
      wname[k] = $4
      wrec[k] = $0
      wn[f]++
      ws[f, wn[f]] = $2
      wi[f, wn[f]] = $3
      named[f, $2, $4] = $3
      wc[f, $2]++
      next
    }
    $1 == "pane" {
      k = f SUBSEP $2 SUBSEP $3
      pn[k]++
      prec[k, pn[k]] = $0
      ppath[k, pn[k]] = $6
      count[k, $6]++
    }
    function age(seconds) {
      if (seconds < 60) { return seconds "s" }
      if (seconds < 3600) { return int(seconds / 60) "m" }
      if (seconds < 86400) { return int(seconds / 3600) "h" }
      return int(seconds / 86400) "d"
    }
    function report(kind, s, name, path, i, k, j, live) {
      ids++
      if (pick == "") { print ids "\t" kind "\t" age(now - stamp[i + 1]) "\t" s "\t" name "\t" path; return }
      if (pick != ids) { return }
      print head[i]
      if (kind == "window") {
        print wrec[k]
        for (j = 1; j <= pn[k]; j++) { print prec[k, j] }
        exit
      }
      fields = split(prec[k, j], field, "\t")
      line = "split"
      for (n = 2; n <= fields; n++) { line = line "\t" ((n == 3) ? live : field[n]) }
      print line
      exit
    }
    function panes(i, s, name, k, live, next_k, live_k, j, path) {
      next_k = (i + 1) SUBSEP s SUBSEP named[i + 1, s, name]
      live_k = f SUBSEP s SUBSEP live
      if (pn[next_k] >= pn[k]) { return }
      for (j = 1; j <= pn[k]; j++) {
        path = ppath[k, j]
        if (count[k, path] <= count[next_k, path] || count[k, path] <= count[live_k, path] || seen[s, name, path]) { continue }
        seen[s, name, path] = 1
        report("pane", s, name, path, i, k, j, live)
      }
    }
    END {
      for (i = f - 1; i >= 1; i--) {
        for (w = 1; w <= wn[i]; w++) {
          s = ws[i, w]
          k = i SUBSEP s SUBSEP wi[i, w]
          name = wname[k]
          if ((f, s, name) in named) {
            if ((i + 1, s, name) in named) { panes(i, s, name, k, named[f, s, name]) }
            continue
          }
          if ((i + 1, s, name) in named || wc[i + 1, s] >= wc[i, s] || seen[s, name]) { continue }
          seen[s, name] = 1
          report("window", s, name, ppath[k, 1], i, k)
        }
      }
    }
  ' "$@"
}

persist_closed_run() {
  persist_save_dir || return
  persist_closed_run_files=$(persist_history_files "${PERSIST_REVAMPED_OUT}/history") || return
  [ -n "${persist_closed_run_files}" ] || return 0
  PERSIST_REVAMPED_TMP_LIVE=$(mktemp "${TMPDIR:-/tmp}/persist-live.XXXXXX") || return 1
  persist_live_dump >"${PERSIST_REVAMPED_TMP_LIVE}" || return 1
  persist_closed_run_pick="$1"
  set --
  while IFS= read -r persist_closed_run_file; do
    set -- "$@" "${persist_closed_run_file}"
  done <<EOT
${persist_closed_run_files}
EOT
  persist_closed_scan "${persist_closed_run_pick}" "$@" "${PERSIST_REVAMPED_TMP_LIVE}"
}

persist_closed_line() {
  IFS="${PERSIST_REVAMPED_TAB}" read -r persist_closed_line_id persist_closed_line_kind persist_closed_line_age persist_closed_line_s persist_closed_line_name persist_closed_line_path <<EOT
$1
EOT
  persist_text "${persist_closed_line_s}"
  persist_closed_line_s="${PERSIST_REVAMPED_OUT}"
  persist_text "${persist_closed_line_name}"
  persist_closed_line_name="${PERSIST_REVAMPED_OUT}"
  persist_text "${persist_closed_line_path}"
  persist_closed_line_path="${PERSIST_REVAMPED_OUT}"
  printf '%-3s %-6s %4s ago  %s:%s  %s\n' "${persist_closed_line_id}" "${persist_closed_line_kind}" "${persist_closed_line_age}" "${persist_closed_line_s}" "${persist_closed_line_name}" "${persist_closed_line_path}"
}

persist_closed_lines() {
  while IFS= read -r persist_closed_lines_row; do
    [ -z "${persist_closed_lines_row}" ] || persist_closed_line "${persist_closed_lines_row}"
  done <<EOT
$1
EOT
}

persist_closed() {
  persist_closed_rows=$(persist_closed_run "") || return
  if [ -z "${persist_closed_rows}" ]; then
    printf 'Nothing to reopen. No closed window or pane is in the history.\n'
    return 0
  fi
  persist_closed_lines "${persist_closed_rows}"
}

persist_reopen_split() {
  persist_dir_set "$5"
  persist_reopen_split_target="$1:$2"
  persist_reopen_split_side=""
  if [ "$3" -gt 0 ]; then
    persist_reopen_split_target="$1:$2.$(($3 - 1))"
  else
    persist_reopen_split_side=-b
  fi
  persist_reopen_split_pane=$(tmux split-window ${persist_reopen_split_side:+"${persist_reopen_split_side}"} -t "${persist_reopen_split_target}" -c "${PERSIST_REVAMPED_R_DIR:-${HOME}}" -P -F '#{pane_id}' 2>/dev/null) || persist_reopen_split_pane=$(tmux split-window -t "$1:$2" -c "${PERSIST_REVAMPED_R_DIR:-${HOME}}" -P -F '#{pane_id}') || return 1
  persist_ai_key "$6" "$8" "$5"
  persist_reopen_split_cmd=$(persist_pane_command "$6" "$7" "${PERSIST_REVAMPED_V_KEY}" "$5")
  [ -n "${persist_reopen_split_cmd}" ] || return 0
  persist_await_shell "${persist_reopen_split_pane}" || return 0
  persist_launch "${persist_reopen_split_pane}" "${persist_reopen_split_cmd}"
}

persist_reopen_splits() {
  while IFS="${PERSIST_REVAMPED_US}" read -r persist_reopen_splits_kind persist_reopen_splits_s persist_reopen_splits_wi persist_reopen_splits_pi _ persist_reopen_splits_pp persist_reopen_splits_pc _ persist_reopen_splits_full persist_reopen_splits_ai; do
    [ "${persist_reopen_splits_kind}" = split ] || continue
    persist_text "${persist_reopen_splits_s}"
    persist_reopen_splits_s="${PERSIST_REVAMPED_OUT}"
    persist_text "${persist_reopen_splits_pp}"
    persist_reopen_splits_path=$(persist_rewrite_path "${PERSIST_REVAMPED_OUT}" "${PERSIST_REVAMPED_R_HOME}" "${HOME}")
    persist_text "${persist_reopen_splits_pc}"
    persist_reopen_splits_pc="${PERSIST_REVAMPED_OUT}"
    persist_text "${persist_reopen_splits_full}"
    persist_reopen_split "${persist_reopen_splits_s}" "${persist_reopen_splits_wi}" "${persist_reopen_splits_pi}" "" "${persist_reopen_splits_path}" "${persist_reopen_splits_pc}" "${PERSIST_REVAMPED_OUT}" "${persist_reopen_splits_ai}" || return 1
  done <"${PERSIST_REVAMPED_TMP_WORK}"
}

persist_reopen() {
  persist_reopen_item=$(persist_closed_run "$1") || return
  [ -n "${persist_reopen_item}" ] || return 2
  PERSIST_REVAMPED_TMP_ITEM=$(mktemp "${TMPDIR:-/tmp}/persist-item.XXXXXX") || return 1
  printf '%s\n' "${persist_reopen_item}" >"${PERSIST_REVAMPED_TMP_ITEM}" || return 1
  persist_restore_prepare "${PERSIST_REVAMPED_TMP_ITEM}" "" "" || return 1
  persist_reopen_status=0
  persist_restore_windows || persist_reopen_status=1
  persist_restore_panes || persist_reopen_status=1
  persist_reopen_splits || persist_reopen_status=1
  persist_restore_state || persist_reopen_status=1
  persist_restore_zoom || persist_reopen_status=1
  return "${persist_reopen_status}"
}

persist_reopen_choose() {
  persist_reopen_choose_lines="$1"
  set --
  while IFS= read -r persist_reopen_choose_line; do
    set -- "$@" "${persist_reopen_choose_line}"
  done <<EOT
${persist_reopen_choose_lines}
EOT
  if revamped_ui_prompts; then
    revamped_ui_choose "Pick what to reopen" "$@" || return 1
    return 0
  fi
  printf '%s\n' "Pick what to reopen" >&2
  for persist_reopen_choose_line in "$@"; do
    printf '  %s\n' "${persist_reopen_choose_line}" >&2
  done
  printf 'Item [1]: ' >&2
  IFS= read -r persist_reopen_choose_answer || return 1
  printf '%s\n' "${persist_reopen_choose_answer:-1}"
}

persist_reopen_named() {
  while IFS= read -r persist_reopen_named_row; do
    [ "${persist_reopen_named_row%%"${PERSIST_REVAMPED_TAB}"*}" = "$2" ] || continue
    IFS="${PERSIST_REVAMPED_TAB}" read -r _ persist_reopen_named_kind _ persist_reopen_named_s persist_reopen_named_name _ <<EOR
${persist_reopen_named_row}
EOR
    persist_text "${persist_reopen_named_s}"
    persist_reopen_named_s="${PERSIST_REVAMPED_OUT}"
    persist_text "${persist_reopen_named_name}"
    case "${persist_reopen_named_kind}" in
    window) printf 'The window %s:%s' "${persist_reopen_named_s}" "${PERSIST_REVAMPED_OUT}" ;;
    *) printf 'A pane of %s:%s' "${persist_reopen_named_s}" "${PERSIST_REVAMPED_OUT}" ;;
    esac
    return 0
  done <<EOT
$1
EOT
  return 1
}

persist_reopen_command() {
  persist_reopen_command_rows=$(persist_closed_run "") || revamped_cli_die "the history could not be read" || return
  if [ -z "${persist_reopen_command_rows}" ]; then
    printf 'Nothing to reopen. No closed window or pane is in the history.\n'
    return 0
  fi
  persist_reopen_command_id="${1:-}"
  if [ -z "${persist_reopen_command_id}" ]; then
    revamped_cli_interactive || revamped_cli_usage_error "no item given" || return
    persist_reopen_command_lines=$(persist_closed_lines "${persist_reopen_command_rows}") || return
    persist_reopen_command_id=$(persist_reopen_choose "${persist_reopen_command_lines}") || return 1
    persist_reopen_command_id="${persist_reopen_command_id%% *}"
  fi
  persist_reopen_command_line=$(persist_reopen_named "${persist_reopen_command_rows}" "${persist_reopen_command_id}") || revamped_cli_usage_error "no closed item '${persist_reopen_command_id}'" || return
  persist_reopen "${persist_reopen_command_id}" || revamped_cli_die "the reopen failed" || return
  printf 'Reopened. %s is back.\n' "${persist_reopen_command_line}"
}
