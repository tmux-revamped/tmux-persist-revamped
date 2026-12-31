#!/usr/bin/env bats

load "${BATS_TEST_DIRNAME:-.}/tmux_helpers.bash"

@test "tmux_helpers - the test server starts without the user's tmux.conf" {
  # Arrange
  local log="${BATS_TEST_TMPDIR:?}/tmux-args"
  command() { printf '%s\n' "$*" >>"${log}"; }

  # Act
  setup_tmux_server

  # Assert
  actual="$(cat "${log}")"
  [[ "${actual}" == *"-f /dev/null new-session"* ]]
}

@test "tmux_helpers - the test server never takes fast keys for pasted text" {
  # Arrange
  setup_tmux_server

  # Act
  run tmux show-option -gv assume-paste-time

  # Assert
  teardown_tmux_server
  [[ "${output}" == "0" ]]
}

@test "tmux_helpers - a test never sees the tmux it was started from" {
  # Arrange
  local name=TMUX

  # Act
  run printenv "${name}"

  # Assert
  [[ "${status}" -eq 1 ]]
  [[ -z "${output}" ]]
}

@test "tmux_helpers - teardown stops the test server when tmux is off the PATH" {
  # Arrange
  setup_tmux_server
  local server_pid
  server_pid="$(tmux display-message -p '#{pid}')"
  local bare="${BATS_TEST_TMPDIR}/bare"
  mkdir -p "${bare}"

  # Act
  PATH="${bare}" teardown_tmux_server

  # Assert
  run ps -p "${server_pid}"
  [[ "${status}" -eq 1 ]]
}

ended_pid() {
  local pid
  sh -c 'exit 0' &
  pid=$!
  wait "${pid}"
  printf '%s' "${pid}"
}

server_gone() {
  local tries=0
  while kill -0 "$1" 2>/dev/null && ((tries < 200)); do
    sleep 0.01
    tries=$((tries + 1))
  done
  ! kill -0 "$1" 2>/dev/null
}

@test "tmux_helpers - setup stops a test server whose run ended without its teardown" {
  # Arrange
  local orphan server_pid gone
  orphan="/tmp/tmux-plugin-test-$(ended_pid)-${RANDOM}"
  command tmux -S "${orphan}" -f /dev/null new-session -d -s orphan 3>&-
  server_pid="$(command tmux -S "${orphan}" display-message -p '#{pid}')"

  # Act
  setup_tmux_server

  # Assert
  if server_gone "${server_pid}"; then
    gone=yes
  fi
  command tmux -S "${orphan}" kill-server 2>/dev/null || true
  teardown_tmux_server
  [[ "${gone}" == yes ]]
  [[ ! -e "${orphan}" ]]
}

@test "tmux_helpers - setup leaves the server of a test that is still running" {
  # Arrange
  local running server_pid alive
  running="/tmp/tmux-plugin-test-${BASHPID:-$$}-running${RANDOM}"
  command tmux -S "${running}" -f /dev/null new-session -d -s running 3>&-
  server_pid="$(command tmux -S "${running}" display-message -p '#{pid}')"

  # Act
  setup_tmux_server

  # Assert
  if kill -0 "${server_pid}" 2>/dev/null; then
    alive=yes
  fi
  command tmux -S "${running}" kill-server
  rm -f "${running}"
  teardown_tmux_server
  [[ "${alive}" == yes ]]
}
