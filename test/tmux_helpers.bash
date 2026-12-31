#!/usr/bin/env bash

PLUGIN_DIR="${BATS_TEST_DIRNAME:-.}"
while [[ "${PLUGIN_DIR}" != "/" ]] && [[ ! -d "${PLUGIN_DIR}/lib" ]]; do
  PLUGIN_DIR="$(dirname "${PLUGIN_DIR}")"
done

unset TMUX TMUX_PANE
export REVAMPED_TEST_COLS=0
TMUX_SOCKET="/tmp/tmux-plugin-test-${BASHPID:-$$}-${RANDOM}"
TMUX_TEST_BIN="$(type -P tmux)" || TMUX_TEST_BIN=tmux

stop_orphan_servers() {
  local socket owner
  for socket in /tmp/tmux-plugin-test-*; do
    [[ -S "${socket}" && -O "${socket}" ]] || continue
    owner="${socket#/tmp/tmux-plugin-test-}"
    owner="${owner%%-*}"
    [[ "${owner}" =~ ^[0-9]+$ ]] || continue
    ! kill -0 "${owner}" 2>/dev/null || continue
    "${TMUX_TEST_BIN}" -S "${socket}" kill-server 2>/dev/null || true
    rm -f "${socket}"
  done
}

setup_tmux_server() {
  stop_orphan_servers
  command tmux -S "${TMUX_SOCKET}" -f /dev/null new-session -d -s test -x 200 -y 50 2>/dev/null 3>&-
  command tmux -S "${TMUX_SOCKET}" set-option -g assume-paste-time 0
  sleep 0.1
}

teardown_tmux_server() {
  "${TMUX_TEST_BIN}" -S "${TMUX_SOCKET}" kill-server 2>/dev/null || true
  rm -f "${TMUX_SOCKET}" 2>/dev/null || true
}

tmux() {
  command tmux -S "${TMUX_SOCKET}" "$@"
}

get_option() {
  command tmux -S "${TMUX_SOCKET}" show-option -gqv "${1}" 2>/dev/null
}

set_option() {
  command tmux -S "${TMUX_SOCKET}" set-option -gq "${1}" "${2}" 2>/dev/null
}

export -f tmux
export TMUX_SOCKET
export TMUX_TEST_BIN
export PLUGIN_DIR
