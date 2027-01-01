#!/usr/bin/env bash

persist_setup() {
  local name
  for name in $(compgen -v PERSIST_REVAMPED_); do
    unset "${name}"
  done
  unset KODOUGU_THEME KODOUGU_ACCENT NO_COLOR BASH_ENV TMUX_TMPDIR REVAMPED_TEST_UNAME_S REVAMPED_TEST_NOW
  ROOT="$(cd "${REVAMPED_TESTS_DIR:?}/.." && pwd)"
  STUBS="${BATS_TEST_TMPDIR:?}/stubs"
  WORK="${BATS_TEST_TMPDIR}/work"
  export HOME="${BATS_TEST_TMPDIR}/home"
  export XDG_STATE_HOME="${BATS_TEST_TMPDIR}/state"
  export XDG_CONFIG_HOME="${BATS_TEST_TMPDIR}/config"
  export CLAUDE_CONFIG_DIR="${BATS_TEST_TMPDIR}/claude"
  mkdir -p "${STUBS}" "${WORK}" "${HOME}" "${XDG_STATE_HOME}" "${XDG_CONFIG_HOME}" "${CLAUDE_CONFIG_DIR}"
  persist_stand_in launchctl 'printf "%s\n" "$*" >>"'"${BATS_TEST_TMPDIR}/launchctl.calls\"
[ \"\$1\" = list ] && [ -z \"\${PERSIST_TEST_LOADED:-}\" ] && exit 1
exit 0"
  persist_stand_in systemctl 'printf "%s\n" "$*" >>"'"${BATS_TEST_TMPDIR}/systemctl.calls\"
case \"\$*\" in *is-enabled*) [ -n \"\${PERSIST_TEST_LOADED:-}\" ] || exit 1 ;; *) ;; esac
exit 0"
  persist_stand_in uname "if [ \"\$1\" = -s ] && [ -n \"\${PERSIST_TEST_UNAME:-}\" ]; then printf \"%s\\n\" \"\${PERSIST_TEST_UNAME}\"; exit 0; fi
exec /usr/bin/uname \"\$@\""
  persist_stand_in lsof 'exit 0'
  persist_rm_stand_in
  PATH="${STUBS}:${PATH}"
  export PATH
  WORK="$(cd "${WORK}" && pwd -P)"
  cd "${WORK}" || return 1
  persist_stand_in date "if [ \"\$1\" = +%s ] && [ -n \"\${PERSIST_TEST_NOW:-}\" ]; then printf \"%s\\n\" \"\${PERSIST_TEST_NOW}\"; exit 0; fi
exec /bin/date \"\$@\""
  setup_tmux_server
  export TMUX="${TMUX_SOCKET:?},1,0"
  tmux set-option -g default-command "env PS1='$ ' sh"
  tmux set-option -g automatic-rename off
  tmux set-option -g allow-rename off
  tmux respawn-pane -k -t test:0.0 "env PS1='$ ' sh"
  tmux set-environment -g PATH "${PATH}"
  tmux set-environment -g HOME "${HOME}"
}

persist_teardown() {
  local daemon
  daemon=$("${TMUX_TEST_BIN:?}" -S "${TMUX_SOCKET}" show-option -gqv @persist_revamped_save_ticker_pid 2>/dev/null) || daemon=""
  if [[ "${daemon}" =~ ^[0-9]+$ ]]; then
    kill "${daemon}" 2>/dev/null || :
  fi
  "${TMUX_TEST_BIN:?}" -S "${TMUX_SOCKET}-host" kill-server 2>/dev/null || :
  rm -f "${TMUX_SOCKET}-host"
  teardown_tmux_server
}

pin_test_shell() {
  local words="${REVAMPED_TEST_SHELL:-sh}" found
  found="$(type -P "${words%% *}")"
  REVAMPED_TEST_SHELL="${found}${words#"${words%% *}"}"
}

hide_tools() {
  local farm="${BATS_TEST_TMPDIR}/farm" folder name
  pin_test_shell
  mkdir -p "${farm}"
  local IFS=:
  for folder in ${PATH}; do
    [[ -d "${folder}" ]] || continue
    [[ "${folder}" == "${STUBS}" ]] && continue
    ln -s "${folder}"/* "${farm}/" 2>/dev/null || :
  done
  unset IFS
  for name in "$@"; do
    rm -f "${farm:?}/${name}"
  done
  PATH="${STUBS}:${farm}"
  export PATH
}

persist_rm_stand_in() {
  local stubs="${BATS_TEST_TMPDIR:?}/stubs" clean="" folder
  local IFS=:
  for folder in ${PATH}; do
    [[ "${folder}" == "${stubs}" ]] || clean="${clean:+${clean}:}${folder}"
  done
  unset IFS
  persist_stand_in rm "PATH='${clean}' exec rm \"\$@\""
}

persist_stand_in() {
  mkdir -p "${BATS_TEST_TMPDIR}/stubs"
  printf '#!/bin/sh\n{ set +x; } 2>/dev/null\n%s\n' "$2" >"${BATS_TEST_TMPDIR}/stubs/$1"
  chmod +x "${BATS_TEST_TMPDIR}/stubs/$1"
}

tool() {
  local -a shell
  read -r -a shell <<<"${REVAMPED_TEST_SHELL:-sh}"
  run env -u 'BASH_FUNC_tmux%%' "${shell[@]}" "${ROOT}/bin/persist-revamped" "$@"
}

option() {
  tmux set-option -g "@persist_revamped_$1" "$2"
}

held() {
  tmux show-option -gqv "@persist_revamped_$1"
}

wait_for() {
  local delay
  for delay in 0.01 0.02 0.05 0.1 0.1 0.2 0.2 0.5 0.5 1 1 1 2 2; do
    "$@" && return 0
    sleep "${delay}"
  done
  "$@"
}

process_rows() {
  ps -eo pid=,args= 2>/dev/null || ps -o pid=,args=
}

runs_as() {
  local pid rows
  [[ -s "$1" ]] || return 1
  pid="$(cat "$1")"
  rows="$(process_rows)" || return 1
  printf '%s\n' "${rows}" | awk -v pid="${pid}" -v name="$2" '$1 == pid { count = split($2, part, "/"); if (part[count] == name) { found = 1 } } END { exit !found }'
}

napping() {
  local rows
  rows="$(process_rows)" || {
    printf 'ps failed\n'
    return 1
  }
  printf '%s\n' "${rows}" | grep -F "napper 31" || :
}

save_dir() {
  local label
  label=$(printf '%s' "${TMUX_SOCKET}" | LC_ALL=C tr -c 'A-Za-z0-9._-' '_')
  printf '%s/tmux/persist/servers/%s' "${XDG_STATE_HOME}" "${label}"
}

fresh_server() {
  command tmux -S "${TMUX_SOCKET}" kill-server 2>/dev/null || :
  sleep 0.1
  setup_tmux_server
  tmux set-option -g default-command "env PS1='$ ' sh"
  tmux set-option -g automatic-rename off
  tmux set-option -g allow-rename off
  tmux respawn-pane -k -t test:0.0 "env PS1='$ ' sh"
}

copy_binary() {
  local source target="${STUBS}/$1"
  for source in "$(type -P gnusleep)" "$(type -P sleep)" /bin/sleep; do
    [[ -n "${source}" ]] || continue
    cp -f "${source}" "${target}"
    resign_copy "${target}"
    "${target}" 0 2>/dev/null && return 0
  done
  return 1
}

program_pid() {
  local pane forest
  pane="$(tmux display-message -p -t "$1" '#{pane_pid}')"
  forest="$(ps -eo pid=,ppid=,args=)"
  awk -v pane="${pane}" -v want="$2" '
    { parent[$1] = $2; name = $3; sub(/.*\//, "", name); if (name == want) { hits[++count] = $1 } }
    END {
      for (i = 1; i <= count; i++) {
        p = hits[i]
        for (depth = 0; depth < 64 && p != ""; depth++) {
          p = parent[p]
          if (p == pane) { print hits[i]; exit }
        }
      }
    }
  ' <<<"${forest}"
}

resign_copy() {
  command -v codesign >/dev/null || return 0
  codesign -f -s - "$1" 2>/dev/null
}

plain_server() {
  command tmux -S "${TMUX_SOCKET}" kill-server 2>/dev/null || :
  sleep 0.1
  SHELL=/bin/sh setup_tmux_server
  tmux set-option -g automatic-rename off
  tmux set-option -g allow-rename off
}

build_layout() {
  mkdir -p "${WORK}/dir with 'quote' and #hash"
  tmux rename-session -t test alpha
  tmux new-session -d -s beta -c "${WORK}/dir with 'quote' and #hash"
  tmux new-window -d -t alpha:3 -n third -c "${WORK}"
  tmux split-window -d -t alpha:3 -c "${WORK}/dir with 'quote' and #hash"
  tmux split-window -d -h -t alpha:3
  tmux select-pane -t alpha:3.1
  tmux select-window -t alpha:3
  wait_for paths_settled
}

paths_settled() {
  local paths
  paths="$(tmux list-panes -a -F 'x#{pane_current_path}')"
  [[ $'\n'"${paths}"$'\n' != *$'\nx\n'* ]]
}

path_is() {
  local actual
  actual="$(tmux display-message -p -t "$1" '#{pane_current_path}')"
  [[ "${actual}" == "$2" ]]
}

paths_are() {
  local actual
  actual="$(pane_paths)"
  [[ "${actual}" == "$1" ]]
}

pane_paths() {
  local tmux_out
  tmux_out="$(tmux list-panes -a -F '#{session_name}:#{window_index}.#{pane_index} #{pane_current_path}')"
  sort <<<"${tmux_out}"
}

window_names() {
  local tmux_out
  tmux_out="$(tmux list-windows -a -F '#{session_name}:#{window_index}:#{window_name}')"
  sort <<<"${tmux_out}"
}

attached() {
  local clients
  clients=$(tmux list-clients -F x 2>/dev/null)
  [[ -n "${clients}" ]]
}

attach_client() {
  tmux set-environment -g PATH "${PATH}"
  command tmux -S "${TMUX_SOCKET}-host" -f /dev/null new-session -d -s host -x 120 -y 40 \
    "env -u TMUX TERM=xterm-256color tmux -u -S '${TMUX_SOCKET}' attach-session -t ${1:-alpha}"
  wait_for attached
}

press() {
  local key
  for key in "$@"; do
    command tmux -S "${TMUX_SOCKET}-host" send-keys -t host "${key}"
  done
}

host_shows() {
  local screen
  screen=$(command tmux -S "${TMUX_SOCKET}-host" capture-pane -p -t host)
  [[ "${screen}" == *"$1"* ]]
}

said() {
  local messages
  messages=$(tmux show-messages)
  [[ "${messages}" == *"$1"* ]]
}

load_plugin() {
  local quoted
  quoted=$(printf '%s' "${1:-${ROOT}}" | sed -e "s/'/'\\\\''/g" -e 's/#/##/g')
  tmux run-shell "'${quoted}/persist-revamped.tmux'"
}

old_save() {
  local dir="$1"
  mkdir -p "${dir}"
  printf '%s\n' \
    "window	alpha	0	main	1	${2:-}	0" \
    "window	alpha	1	logs	0		0" \
    "pane	alpha	0	0	1	${WORK}	sh		" \
    "pane	alpha	1	0	1	${WORK}/dir with 'quote' and #hash	sh		" \
    "header	1	/home/old	1700000000" >"${dir}/last.txt"
}
