#!/usr/bin/env bats

# shellcheck source=test/helpers.bash
source "${BATS_TEST_DIRNAME:-.}/helpers.bash"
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

@test "daemon - apply with the interval off starts no daemon and clears the claim" {
  # Arrange
  option interval 0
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
