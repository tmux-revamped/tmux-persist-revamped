#!/usr/bin/env bats

# shellcheck source=test/helpers.bash
source "${BATS_TEST_DIRNAME:-.}/helpers.bash"
# shellcheck source=test/persist_helpers.bash
source "${BATS_TEST_DIRNAME:-.}/persist_helpers.bash"
# shellcheck source=test/tmux_helpers.bash
source "${BATS_TEST_DIRNAME:-.}/tmux_helpers.bash"

setup() {
  persist_setup
}

teardown() {
  persist_teardown
}

macos_agent() {
  printf '%s/Library/LaunchAgents/tmux-persist-revamped.plist' "${HOME}"
}

linux_agent() {
  printf '%s/.config/systemd/user/tmux-persist-revamped.service' "${HOME}"
}

use_path() {
  PATH="$1"
}

holds_path() {
  local entry
  local -a entries
  IFS=: read -r -a entries <<<"$2"
  [[ "${#entries[@]}" -gt 0 ]] || return 1
  for entry in "${entries[@]}"; do
    [[ ":$1:" == *":${entry}:"* ]] || return 1
  done
}

plist_search_path() {
  local file
  file="$(macos_agent)"
  python3 -c 'import plistlib, sys; print(plistlib.load(open(sys.argv[1], "rb")).get("EnvironmentVariables", {}).get("PATH", ""))' "${file}"
}

plist_process_type() {
  local file
  file="$(macos_agent)"
  python3 -c 'import plistlib, sys; print(plistlib.load(open(sys.argv[1], "rb")).get("ProcessType", ""))' "${file}"
}

write_agent_without_process_type() {
  sed -e '/<key>ProcessType<\/key>/{' -e 'N' -e 'd' -e '}' "$1" >"$2"
  cp -f "$2" "$1"
}

unit_search_path() {
  local file
  file="$(linux_agent)"
  sed -n 's/^Environment="PATH=\(.*\)"$/\1/p' "${file}"
}

search_path() {
  if [[ "$1" == Darwin ]]; then
    plist_search_path
    return
  fi
  unit_search_path
}

@test "agent - installing on macOS writes a launch agent that runs tmux at load and loads it" {
  # Arrange
  local persist_test_uname=Darwin

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install

  # Assert
  [[ "${status}" -eq 0 ]]
  local macos_agent_out
  macos_agent_out="$(macos_agent)"
  [[ "${output}" == "Installed. The login agent is at ${macos_agent_out}." ]]
  grep -q '<string>tmux-persist-revamped</string>' "${macos_agent_out}"
  grep -q '<string>new-session</string>' "${macos_agent_out}"
  grep -q '<string>-d</string>' "${macos_agent_out}"
  grep -q '<key>RunAtLoad</key>' "${macos_agent_out}"
  actual="$(cat "${BATS_TEST_TMPDIR}/launchctl.calls")"
  [[ "${actual}" == *"load ${macos_agent_out}"* ]]
}

@test "agent - installing on Linux writes a systemd user unit and enables it" {
  # Arrange
  local persist_test_uname=Linux

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install

  # Assert
  [[ "${status}" -eq 0 ]]
  local linux_agent_out
  linux_agent_out="$(linux_agent)"
  grep -q '^Type=forking$' "${linux_agent_out}"
  grep -q '^ExecStart=.*tmux new-session -d$' "${linux_agent_out}"
  grep -q '^ExecStop=.*tmux kill-server$' "${linux_agent_out}"
  actual="$(cat "${BATS_TEST_TMPDIR}/systemctl.calls")"
  [[ "${actual}" == *"enable tmux-persist-revamped"* ]]
}

@test "agent - a second install of the same agent that is loaded changes nothing" {
  # Arrange
  local persist_test_uname=Darwin
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install
  PERSIST_TEST_UNAME="${persist_test_uname}" : >"${BATS_TEST_TMPDIR}/launchctl.calls"
  local persist_test_loaded=1

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" PERSIST_TEST_LOADED="${persist_test_loaded}" tool boot-install

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(cat "${BATS_TEST_TMPDIR}/launchctl.calls")"
  [[ ! -s "${BATS_TEST_TMPDIR}/launchctl.calls" || "${actual}" == "list tmux-persist-revamped" ]]
  local macos_agent_out
  macos_agent_out="$(macos_agent)"
  [[ ! -e "${macos_agent_out}.bak" ]]
}

@test "agent - the launch agent carries the PATH of the install, escaped, and never a fixed one" {
  # Arrange
  local persist_test_uname=Darwin
  local folder="${BATS_TEST_TMPDIR}/tools & <more>"
  mkdir -p "${folder}"
  use_path "${PATH}:${folder}"

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(plist_search_path)"
  holds_path "${actual}" "${PATH}"
}

@test "agent - the systemd unit carries the PATH of the install, escaped" {
  # Arrange
  local persist_test_uname=Linux
  local folder="${BATS_TEST_TMPDIR}/50% \"off\" \\ more"
  local escaped="${BATS_TEST_TMPDIR}/50%% \\\"off\\\" \\\\ more"
  local before="${PATH}"
  mkdir -p "${folder}"
  use_path "${PATH}:${folder}"

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(unit_search_path)"
  holds_path "${actual}" "${before}:${escaped}"
}

@test "agent - a server started with the recorded PATH alone finds tmux" {
  # Arrange
  local persist_test_uname=Darwin
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install
  local recorded
  recorded="$(plist_search_path)"

  # Act
  run env -i PATH="${recorded}" /bin/sh -c 'command -v tmux'

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == */tmux ]]
}

@test "agent - sync keeps the recorded PATH while it still finds tmux, and install records the new one" {
  # Arrange
  local uname recorded synced installed
  local before="${PATH}"
  local after="${PATH}:${BATS_TEST_TMPDIR}/session"
  local -a first=() second=() third=()
  option boot on

  # Act
  for uname in Darwin Linux; do
    use_path "${before}"
    PERSIST_TEST_UNAME="${uname}" tool boot-sync
    recorded="$(search_path "${uname}")"
    use_path "${after}"
    PERSIST_TEST_UNAME="${uname}" PERSIST_TEST_LOADED=1 tool boot-sync
    synced="$(search_path "${uname}")"
    PERSIST_TEST_UNAME="${uname}" PERSIST_TEST_LOADED=1 tool boot-install
    installed="$(search_path "${uname}")"
    first+=("${recorded}")
    second+=("${synced}")
    third+=("${installed}")
  done

  # Assert
  holds_path "${first[0]}" "${before}"
  holds_path "${first[1]}" "${before}"
  [[ "${second[0]}" == "${first[0]}" && "${second[1]}" == "${first[1]}" ]]
  [[ "${second[0]}${second[1]}" != *"${BATS_TEST_TMPDIR}/session"* ]]
  holds_path "${third[0]}" "${after}"
  holds_path "${third[1]}" "${after}"
}

@test "agent - sync adds the PATH to an agent an older version wrote without one" {
  # Arrange
  local persist_test_uname=Darwin
  local macos_agent_out
  macos_agent_out="$(macos_agent)"
  option boot on
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-sync
  sed '/<key>EnvironmentVariables<\/key>/,/<\/dict>/d' "${macos_agent_out}" >"${WORK}/old.plist"
  cp -f "${WORK}/old.plist" "${macos_agent_out}"

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" PERSIST_TEST_LOADED=1 tool boot-sync

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(plist_search_path)"
  holds_path "${actual}" "${PATH}"
  cmp "${WORK}/old.plist" "${macos_agent_out}.bak"
}

@test "agent - the macOS launch agent runs tmux as an interactive process" {
  # Arrange
  local persist_test_uname=Darwin

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(plist_process_type)"
  [[ "${actual}" == Interactive ]]
}

@test "agent - sync makes an agent an older version wrote without a process type interactive" {
  # Arrange
  local persist_test_uname=Darwin
  local macos_agent_out
  macos_agent_out="$(macos_agent)"
  option boot on
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-sync
  write_agent_without_process_type "${macos_agent_out}" "${WORK}/old.plist"

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" PERSIST_TEST_LOADED=1 tool boot-sync

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(plist_process_type)"
  [[ "${actual}" == Interactive ]]
  cmp "${WORK}/old.plist" "${macos_agent_out}.bak"
  actual="$(cat "${BATS_TEST_TMPDIR}/launchctl.calls")"
  [[ "${actual}" == *"load ${macos_agent_out}"* ]]
}

@test "agent - a second sync after the process type upgrade changes nothing" {
  # Arrange
  local persist_test_uname=Darwin
  local macos_agent_out
  macos_agent_out="$(macos_agent)"
  option boot on
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-sync
  write_agent_without_process_type "${macos_agent_out}" "${WORK}/old.plist"
  PERSIST_TEST_UNAME="${persist_test_uname}" PERSIST_TEST_LOADED=1 tool boot-sync
  cp -f "${macos_agent_out}" "${WORK}/upgraded.plist"
  : >"${BATS_TEST_TMPDIR}/launchctl.calls"

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" PERSIST_TEST_LOADED=1 tool boot-sync

  # Assert
  [[ "${status}" -eq 0 ]]
  cmp "${WORK}/upgraded.plist" "${macos_agent_out}"
  [[ ! -e "${macos_agent_out}.bak.1" ]]
  actual="$(cat "${BATS_TEST_TMPDIR}/launchctl.calls")"
  [[ ! -s "${BATS_TEST_TMPDIR}/launchctl.calls" || "${actual}" == "list tmux-persist-revamped" ]]
}

@test "agent - sync records the PATH again when the recorded one no longer finds tmux" {
  # Arrange
  local persist_test_uname=Linux
  local linux_agent_out
  linux_agent_out="$(linux_agent)"
  option boot on
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-sync
  sed 's|^Environment=.*|Environment="PATH=/gone/bin"|' "${linux_agent_out}" >"${WORK}/moved.service"
  cp -f "${WORK}/moved.service" "${linux_agent_out}"

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" PERSIST_TEST_LOADED=1 tool boot-sync

  # Assert
  actual="$(unit_search_path)"
  holds_path "${actual}" "${PATH}"
}

@test "agent - a changed command rewrites the agent and keeps the old file as a backup" {
  # Arrange
  local persist_test_uname=Darwin
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install
  PERSIST_TEST_UNAME="${persist_test_uname}" option boot_command "new-session -d -s main"

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install

  # Assert
  local macos_agent_out
  macos_agent_out="$(macos_agent)"
  grep -q '<string>main</string>' "${macos_agent_out}"
  grep -q '<string>new-session</string>' "${macos_agent_out}.bak"
  actual="$(count_matching '<string>main</string>' "${macos_agent_out}.bak")"
  [[ "${actual}" == 0 ]]
}

@test "agent - a second change keeps the first backup and writes the next free name" {
  # Arrange
  local persist_test_uname=Linux
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install
  PERSIST_TEST_UNAME="${persist_test_uname}" option boot_command "new-session -d -s one"
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install
  PERSIST_TEST_UNAME="${persist_test_uname}" option boot_command "new-session -d -s two"

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install

  # Assert
  local linux_agent_out
  linux_agent_out="$(linux_agent)"
  grep -q 'new-session -d$' "${linux_agent_out}.bak"
  grep -q 'new-session -d -s one$' "${linux_agent_out}.bak.1"
  grep -q 'new-session -d -s two$' "${linux_agent_out}"
}

@test "agent - a label that is not valid falls back to the default" {
  # Arrange
  local persist_test_uname=Linux
  PERSIST_TEST_UNAME="${persist_test_uname}" option boot_label "1 bad/label"

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install

  # Assert
  actual="$(linux_agent)"
  [[ -f "${actual}" ]]
}

@test "agent - a valid label names the agent file" {
  # Arrange
  local persist_test_uname=Linux
  PERSIST_TEST_UNAME="${persist_test_uname}" option boot_label "my.tmux"

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install

  # Assert
  [[ -f "${HOME}/.config/systemd/user/my.tmux.service" ]]
}

@test "agent - install fails when tmux is not on the PATH" {
  # Arrange
  local persist_test_uname=Linux
  PERSIST_TEST_UNAME="${persist_test_uname}" hide_tools tmux

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install

  # Assert
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *"the login agent could not be installed"* ]]
}

@test "agent - teardown stops the test server after tmux is hidden from the PATH" {
  # Arrange
  local server_pid
  server_pid="$(tmux display-message -p '#{pid}')"
  hide_tools tmux

  # Act
  persist_teardown

  # Assert
  run ps -p "${server_pid}"
  [[ "${status}" -eq 1 ]]
}

@test "agent - install fails when the agent folder cannot be made" {
  # Arrange
  local persist_test_uname=Darwin
  PERSIST_TEST_UNAME="${persist_test_uname}" printf 'in the way\n' >"${HOME}/Library"

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install

  # Assert
  [[ "${status}" -eq 1 ]]
}

@test "agent - install fails when the agent file cannot be written" {
  # Arrange
  local persist_test_uname=Darwin
  local macos_agent_out
  macos_agent_out="$(macos_agent)"
  PERSIST_TEST_UNAME="${persist_test_uname}" mkdir -p "${macos_agent_out}.tmp.0"
  local macos_agent_out_2
  local macos_agent_out_in
  macos_agent_out_in="$(macos_agent)"
  macos_agent_out_2="${macos_agent_out_in%/*}"
  PERSIST_TEST_UNAME="${persist_test_uname}" mkdir -p "${macos_agent_out_2}"
  PERSIST_TEST_UNAME="${persist_test_uname}" chmod 500 "${macos_agent_out_2}"

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install

  # Assert
  local macos_agent_out_3
  local macos_agent_out_in_2
  macos_agent_out_in_2="$(macos_agent)"
  macos_agent_out_3="${macos_agent_out_in_2%/*}"
  chmod 700 "${macos_agent_out_3}"
  [[ "${status}" -eq 1 ]]
}

@test "agent - uninstalling unloads the agent and removes the file" {
  # Arrange
  local persist_test_uname=Darwin
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-uninstall

  # Assert
  [[ "${status}" -eq 0 ]]
  local macos_agent_out
  macos_agent_out="$(macos_agent)"
  [[ "${output}" == "Removed. The login agent at ${macos_agent_out} is gone." ]]
  [[ ! -e "${macos_agent_out}" ]]
  actual="$(cat "${BATS_TEST_TMPDIR}/launchctl.calls")"
  [[ "${actual}" == *"unload ${macos_agent_out}"* ]]
}

@test "agent - uninstalling on Linux disables the unit" {
  # Arrange
  local persist_test_uname=Linux
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-uninstall

  # Assert
  actual="$(linux_agent)"
  [[ ! -e "${actual}" ]]
  actual="$(cat "${BATS_TEST_TMPDIR}/systemctl.calls")"
  [[ "${actual}" == *"disable tmux-persist-revamped"* ]]
}

@test "agent - uninstalling with no agent says so" {
  # Arrange
  local persist_test_uname=Linux

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-uninstall

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == "Nothing to remove. No login agent is installed." ]]
}

@test "agent - sync installs the agent when boot is on and removes it when off" {
  # Arrange
  local persist_test_uname=Linux
  PERSIST_TEST_UNAME="${persist_test_uname}" option boot on
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-sync
  local installed
  local linux_agent_out
  linux_agent_out="$(linux_agent)"
  installed=$([[ -f "${linux_agent_out}" ]] && printf yes || printf no)
  PERSIST_TEST_UNAME="${persist_test_uname}" option boot off

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-sync

  # Assert
  [[ "${installed}" == yes ]]
  actual="$(linux_agent)"
  [[ ! -e "${actual}" ]]
}

@test "agent - doctor reports the agent and the tool that loads it for each system" {
  # Arrange
  local persist_test_uname=Linux
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install
  local linux_rows
  PERSIST_TEST_UNAME="${persist_test_uname}" tool doctor
  linux_rows="${output}"
  local persist_test_uname=Darwin

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" PERSIST_TEST_UNAME="${persist_test_uname}" tool doctor

  # Assert
  [[ "${linux_rows}" == *"systemctl "* ]]
  [[ "${linux_rows}" == *"login agent"*"installed"* ]]
  [[ "${output}" == *"launchctl "* ]]
  [[ "${output}" == *"login agent"*"not installed"* ]]
}

@test "agent - a second install on Linux of the same unit that is enabled changes nothing" {
  # Arrange
  local persist_test_uname=Linux
  PERSIST_TEST_UNAME="${persist_test_uname}" tool boot-install
  : >"${BATS_TEST_TMPDIR}/systemctl.calls"
  local persist_test_loaded=1

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" PERSIST_TEST_LOADED="${persist_test_loaded}" tool boot-install

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(cat "${BATS_TEST_TMPDIR}/systemctl.calls")"
  [[ "${actual}" == "--user is-enabled --quiet tmux-persist-revamped" ]]
  local linux_agent_out
  linux_agent_out="$(linux_agent)"
  [[ ! -e "${linux_agent_out}.bak" ]]
}

@test "agent - doctor warns that the agent cannot be enabled when systemd is missing" {
  # Arrange
  rm -f "${STUBS:?}/systemctl"
  hide_tools systemctl
  local persist_test_uname=Linux

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool doctor

  # Assert
  [[ "${output}" =~ systemctl\ +warn\ +systemd\ is\ missing,\ so\ the\ login\ agent\ cannot\ be\ enabled ]]
}
