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

saved() {
  local save_dir_out
  save_dir_out="$(save_dir)"
  [[ -L "${save_dir_out}/last.txt" ]]
}

claim_moved() {
  local actual
  actual="$(held save_ticker_pid)"
  [[ "${actual}" == someone-else ]]
}

claim_cleared() {
  local actual
  actual="$(held save_ticker_pid)"
  [[ "${actual}" == "" ]]
}

@test "daemon - the first tick saves nothing, and the daemon ends when another process owns the claim" {
  # Arrange
  option interval 1
  persist_stand_in sleep 'tmux set-option -gq @persist_revamped_save_ticker_pid someone-else'

  # Act
  tool daemon

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(held save_ticker_pid)"
  [[ "${actual}" == someone-else ]]
  local save_dir_out
  save_dir_out="$(save_dir)"
  [[ ! -e "${save_dir_out}/last.txt" ]]
}

@test "daemon - a daemon that stays through two ticks saves on the second" {
  # Arrange
  option interval 1
  persist_stand_in sleep "count=\$(cat \"${BATS_TEST_TMPDIR}/count\" 2>/dev/null || printf 0)
count=\$((count + 1))
printf \"%s\" \"\${count}\" >\"${BATS_TEST_TMPDIR}/count\"
if [ \"\${count}\" -ge 2 ]; then tmux set-option -gq @persist_revamped_save_ticker_pid someone-else; fi
exit 0"

  # Act
  tool daemon

  # Assert
  [[ "${status}" -eq 0 ]]
  saved
}

@test "daemon - apply with the interval on starts a daemon that saves and ends when the claim moves" {
  # Arrange
  option interval 1
  persist_stand_in sleep "count=\$(cat \"${BATS_TEST_TMPDIR}/count\" 2>/dev/null || printf 0)
count=\$((count + 1))
printf \"%s\" \"\${count}\" >\"${BATS_TEST_TMPDIR}/count\"
if [ \"\${count}\" -ge 2 ]; then tmux set-option -gq @persist_revamped_save_ticker_pid someone-else; fi
exit 0"

  # Act
  tool apply

  # Assert
  [[ "${status}" -eq 0 ]]
  wait_for saved
  wait_for claim_moved
}

@test "daemon - apply with the interval and the watch off starts no daemon and clears the claim" {
  # Arrange
  option interval 0
  option watch 0
  tmux set-option -g @persist_revamped_save_ticker_pid 12345

  # Act
  tool apply

  # Assert
  [[ "${status}" -eq 0 ]]
  claim_cleared
}

@test "daemon - the ticker sleeps a minute between ticks unless the option names another" {
  # Arrange
  local script='revamped_ticker_interval persist_revamped_save 60'

  # Act
  lib_run ticker "${script}"

  # Assert
  [[ "${output}" == 60 ]]
}

@test "daemon - apply with only the watch on starts a daemon" {
  # Arrange
  option interval 0
  option watch 3
  persist_stand_in sleep "printf '%s\\n' \"\$1\" >>\"${BATS_TEST_TMPDIR}/sleeps\"
tmux set-option -gq @persist_revamped_save_ticker_pid someone-else"

  # Act
  tool apply

  # Assert
  [[ "${status}" -eq 0 ]]
  wait_for claim_moved
  actual="$(cat "${BATS_TEST_TMPDIR}/sleeps")"
  [[ "${actual}" == 3 ]]
}

@test "daemon - the watch saves a change on the next tick and nothing while the server stays the same" {
  # Arrange
  option interval 0
  option watch 2
  persist_stand_in sleep "count=\$(cat \"${BATS_TEST_TMPDIR}/count\" 2>/dev/null || printf 0)
count=\$((count + 1))
printf \"%s\" \"\${count}\" >\"${BATS_TEST_TMPDIR}/count\"
if [ \"\${count}\" -eq 2 ]; then tmux new-window -d -n later; fi
if [ \"\${count}\" -ge 4 ]; then tmux set-option -gq @persist_revamped_save_ticker_pid someone-else; fi
exit 0"

  # Act
  tool daemon

  # Assert
  [[ "${status}" -eq 0 ]]
  local save_dir_out
  save_dir_out="$(save_dir)"
  run grep -c $'^window\t' "${save_dir_out}/last.txt"
  [[ "${output}" == 2 ]]
  local files=("${save_dir_out}/history/last-"*.txt)
  [[ "${#files[@]}" -eq 1 ]]
}

@test "daemon - the watch holds a loss on a tick and keeps it once the grace allows" {
  # Arrange
  option interval 0
  option watch 2
  tmux new-window -d -n doomed
  local last
  last="$(save_dir)/last.txt"
  persist_stand_in sleep "count=\$(cat \"${BATS_TEST_TMPDIR}/count\" 2>/dev/null || printf 0)
count=\$((count + 1))
printf \"%s\" \"\${count}\" >\"${BATS_TEST_TMPDIR}/count\"
if [ \"\${count}\" -eq 1 ]; then tmux new-window -d -n extra; fi
if [ \"\${count}\" -eq 2 ]; then tmux kill-window -t test:doomed; fi
if [ \"\${count}\" -eq 3 ]; then grep -c '^window' \"${last}\" >\"${BATS_TEST_TMPDIR}/held\"; tmux set-option -gq @persist_revamped_loss_grace 0; fi
if [ \"\${count}\" -ge 4 ]; then tmux set-option -gq @persist_revamped_save_ticker_pid someone-else; fi
exit 0"

  # Act
  PERSIST_TEST_NOW=500000 tool daemon

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(cat "${BATS_TEST_TMPDIR}/held")"
  [[ "${actual}" == 3 ]]
  actual="$(grep -c $'^window\t' "${last}")"
  [[ "${actual}" == 2 ]]
}
