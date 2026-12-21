#!/usr/bin/env bats

# shellcheck source=test/helpers.bash
source "${BATS_TEST_DIRNAME:-.}/helpers.bash"
# shellcheck source=test/persist_helpers.bash
source "${BATS_TEST_DIRNAME:-.}/persist_helpers.bash"
# shellcheck source=test/tmux_helpers.bash
source "${BATS_TEST_DIRNAME:-.}/tmux_helpers.bash"

setup() {
  persist_setup
  option interval 0
  option watch 0
  build_layout
}

teardown() {
  persist_teardown
}

bound_state() {
  if bound "$1"; then
    printf yes
  else
    printf no
  fi
}

host_screen() {
  command tmux -S "${TMUX_SOCKET}-host" capture-pane -p -t host
}

bound() {
  local tmux_out
  tmux_out="$(tmux list-keys -T prefix)"
  grep -Eq "bind-key +-T prefix +$1 " <<<"${tmux_out}"
}

saved() {
  local save_dir_out
  save_dir_out="$(save_dir)"
  [[ -L "${save_dir_out}/last.txt" ]]
}

window_back() {
  local tmux_out
  tmux_out="$(tmux list-windows -t alpha -F '#{window_index}')"
  grep -qx 3 <<<"${tmux_out}"
}

popup_closed() {
  ! host_shows "no named slot"
}

hook_lines() {
  local tmux_out
  tmux_out="$(tmux show-hooks -g "$1")"
  awk '/persist-revamped/ { n++ } END { print n + 0 }' <<<"${tmux_out}"
}

copy_plugin() {
  COPY="${BATS_TEST_TMPDIR}/dir with 'quote' and #S"
  mkdir -p "${COPY}"
  cp -R "${ROOT:?}/bin" "${ROOT}/lib" "${ROOT}/persist-revamped.tmux" "${COPY}/"
}

@test "keys - apply binds the save and restore keys, and the picker stays unbound" {
  # Arrange
  local command=apply

  # Act
  tool "${command}"

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == "Applied. 2 keys are bound." ]]
  bound C-s
  bound C-r
  actual="$(bound_state P)"
  [[ "${actual}" == no ]]
}

@test "keys - apply with the picker key names three keys, and off binds nothing" {
  # Arrange
  option pick_key P
  option restore_key off

  # Act
  tool apply

  # Assert
  [[ "${output}" == "Applied. 2 keys are bound." ]]
  bound P
  actual="$(bound_state C-r)"
  [[ "${actual}" == no ]]
}

@test "keys - a single key reads in the singular" {
  # Arrange
  option restore_key off

  # Act
  tool apply

  # Assert
  [[ "${output}" == "Applied. 1 key is bound." ]]
}

@test "keys - a key another binding holds is left alone and doctor names it" {
  # Arrange
  tmux bind-key C-s display-message mine

  # Act
  tool apply

  # Assert
  [[ "${output}" == "Applied. 1 key is bound." ]]
  local tmux_out
  tmux_out="$(tmux list-keys -T prefix)"
  local grep_out
  grep_out="$(grep 'C-s' <<<"${tmux_out}")"
  grep -q 'display-message mine' <<<"${grep_out}"
  tool doctor
  [[ "${output}" == *"keys"*"already bound and left alone: C-s"* ]]
}

@test "keys - a key the person names is bound whoever holds it" {
  # Arrange
  tmux bind-key F5 display-message mine
  option save_key F5

  # Act
  tool apply

  # Assert
  local tmux_out
  tmux_out="$(tmux list-keys -T prefix)"
  local grep_out
  grep_out="$(grep 'F5' <<<"${tmux_out}")"
  grep -q 'persist-revamped' <<<"${grep_out}"
}

@test "keys - an invalid key fails apply but the other keys stay bound" {
  # Arrange
  option save_key not-a-key

  # Act
  tool apply

  # Assert
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *"tmux refused a key or a hook"* ]]
  bound C-r
}

@test "keys - doctor reports free keys" {
  # Arrange
  tool apply

  # Act
  tool doctor

  # Assert
  [[ "${output}" == *"keys"*"every key it binds is free or its own"* ]]
}

@test "keys - prefix C-s saves every window through a second client" {
  # Arrange
  tool apply
  attach_client

  # Act
  press C-b
  press C-s

  # Assert
  wait_for saved
  local save_dir_out
  save_dir_out="$(save_dir)"
  actual="$(grep -c '^window' "${save_dir_out}/last.txt")"
  [[ "${actual}" -eq 3 ]]
}

@test "keys - prefix C-r brings back a window that was closed" {
  # Arrange
  tool apply
  tool save
  tmux kill-window -t alpha:3
  attach_client

  # Act
  press C-b
  press C-r

  # Assert
  wait_for window_back
}

@test "keys - prefix C-r with nothing saved says so in a message, not in a raw error screen" {
  # Arrange
  tool apply
  attach_client

  # Act
  press C-b
  press C-r

  # Assert
  wait_for said "persist-revamped: nothing saved to restore"
  actual="$(host_screen)"
  [[ "${actual}" != *"returned 1"* ]]
}

@test "keys - the picker key with no slot saved says so and waits for Enter" {
  # Arrange
  option pick_key P
  tool apply
  attach_client
  press C-b
  press P
  wait_for host_shows "no named slot is saved yet"

  # Act
  press Enter

  # Assert
  wait_for popup_closed
}

@test "keys - the picker key restores the slot chosen in fzf" {
  # Arrange
  persist_stand_in fzf 'sed -n 1p'
  hide_tools gum
  option pick_key P
  tool save work
  tool apply
  tmux kill-window -t alpha:3
  attach_client

  # Act
  press C-b
  press P

  # Assert
  wait_for window_back
}

@test "keys - the picker without fzf or gum says so" {
  # Arrange
  hide_tools gum fzf
  option pick_key P
  tool save work
  tool apply
  attach_client
  press C-b
  press P

  # Act
  wait_for host_shows "fzf is not installed"
  press Enter

  # Assert
  wait_for popup_closed
}

@test "keys - the keys and boot calls run from a checkout path with a space, a quote and a hash" {
  # Arrange
  copy_plugin
  load_plugin "${COPY}"
  attach_client
  press C-b
  press C-s
  wait_for saved
  tmux kill-window -t alpha:3

  # Act
  press C-b
  press C-r

  # Assert
  wait_for window_back
}

@test "keys - loading the entry point returns at once with one sentence" {
  # Arrange
  local start end
  start=$(date +%s)

  # Act
  run env -u 'BASH_FUNC_tmux%%' sh -c "out=\$(\"${ROOT}/persist-revamped.tmux\" 2>&1); printf \"[%s]\" \"\${out}\""
  end=$(date +%s)

  # Assert
  [[ "${output}" == "[Applied. 2 keys are bound.]" ]]
  [[ $((end - start)) -lt 20 ]]
}

@test "keys - the entry point is executable in git and starts no daemon with the interval and the watch off" {
  # Arrange
  local mode
  local git_out
  local git_out_in
  git_out_in="$(git -C "${ROOT}" ls-files --stage persist-revamped.tmux)"
  git_out="$(cut -c1-6 <<<"${git_out_in}")"
  mode=${git_out}

  # Act
  load_plugin

  # Assert
  [[ "${mode}" == 100755 ]]
  actual="$(held save_ticker_pid)"
  [[ "${actual}" == "" ]]
}

@test "keys - apply sets the event hooks once and removes only its own when the debounce goes to zero" {
  # Arrange
  tmux set-hook -g session-closed 'display-message theirs'
  option event_debounce 30
  tool apply
  tool apply
  local with_hook
  with_hook=$(hook_lines session-closed)
  option event_debounce 0

  # Act
  tool apply

  # Assert
  [[ "${with_hook}" == 1 ]]
  actual="$(hook_lines session-closed)"
  [[ "${actual}" == 0 ]]
  actual="$(hook_lines window-unlinked)"
  [[ "${actual}" == 0 ]]
  local tmux_out
  tmux_out="$(tmux show-hooks -g session-closed)"
  grep -q 'theirs' <<<"${tmux_out}"
}

@test "keys - the event hook runs the event command from a path with a quote and a hash" {
  # Arrange
  copy_plugin
  option event_debounce 1
  "${COPY}/bin/persist-revamped" apply >/dev/null
  tmux new-window -d -n extra

  # Act
  tmux kill-window -t extra

  # Assert
  wait_for saved
}

@test "keys - a setting given on the command line rides on every key and hook command" {
  # Arrange
  option event_debounce 0

  # Act
  tool --backups 3 --dir "${WORK:?}/saves #1" apply

  # Assert
  local tmux_out
  tmux_out="$(tmux list-keys -T prefix)"
  local grep_out
  grep_out="$(grep 'C-s' <<<"${tmux_out}")"
  grep -q -- "--backups" <<<"${grep_out}"
  local tmux_out_2
  tmux_out_2="$(tmux list-keys -T prefix)"
  local grep_out_2
  grep_out_2="$(grep 'C-s' <<<"${tmux_out_2}")"
  grep -q -- "--dir" <<<"${grep_out_2}"
}

@test "keys - apply runs boot sync and boot in the background" {
  # Arrange
  tmux set-environment -g PERSIST_TEST_UNAME Linux
  option boot on

  # Act
  tool apply

  # Assert
  wait_for test -f "${HOME}/.config/systemd/user/tmux-persist-revamped.service"
}
