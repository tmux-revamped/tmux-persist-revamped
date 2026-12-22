#!/usr/bin/env bats

# shellcheck source=test/helpers.bash
source "${BATS_TEST_DIRNAME:-.}/helpers.bash"
# shellcheck source=test/persist_helpers.bash
source "${BATS_TEST_DIRNAME:-.}/persist_helpers.bash"
# shellcheck source=test/tmux_helpers.bash
source "${BATS_TEST_DIRNAME:-.}/tmux_helpers.bash"

bats_require_minimum_version 1.5.0

setup() {
  persist_setup
  export PERSIST_TEST_UNAME=Linux
}

teardown() {
  chmod -R u+w "${BATS_TEST_TMPDIR:?}" 2>/dev/null || :
  persist_teardown
}

notifier_says() {
  persist_stand_in notify-send 'printf "%s\n" "$*" >>"'"${BATS_TEST_TMPDIR}"'/notices"'
}

notices() {
  cat "${BATS_TEST_TMPDIR}/notices" 2>/dev/null || :
}

prior_save() {
  tool save
  [[ "${status}" -eq 0 ]]
}

fail_listing() {
  local real
  real="$(type -P tmux)"
  persist_stand_in tmux "case \"\$1\" in list-windows | list-panes) exit 1 ;; *) exec \"${real}\" \"\$@\" ;; esac"
}

heal_listing() {
  rm -f "${STUBS:?}/tmux"
}

@test "alert - at 0, the default, a failed save sends nothing" {
  # Arrange
  notifier_says
  prior_save
  fail_listing

  # Act
  tool save

  # Assert
  [[ "${status}" -eq 1 ]]
  run notices
  [[ -z "${output}" ]]
}

@test "alert - a failed save sends one notification with its reason" {
  # Arrange
  notifier_says
  tmux set-option -g @persist_revamped_notify 1
  prior_save
  fail_listing
  local expected
  expected="-- Save failed refused an empty dump over $(save_dir)/last.txt"

  # Act
  tool save

  # Assert
  [[ "${status}" -eq 1 ]]
  run notices
  [[ "${output}" == "${expected}" ]]
}

@test "alert - a save that succeeds sends nothing" {
  # Arrange
  notifier_says
  tmux set-option -g @persist_revamped_notify 1

  # Act
  tool save

  # Assert
  [[ "${status}" -eq 0 ]]
  run notices
  [[ -z "${output}" ]]
}

@test "alert - a good save after a failed one adds no notification" {
  # Arrange
  notifier_says
  tmux set-option -g @persist_revamped_notify 1
  prior_save
  fail_listing
  tool save
  heal_listing

  # Act
  tool save

  # Assert
  [[ "${status}" -eq 0 ]]
  run notices
  [[ "${#lines[@]}" -eq 1 ]]
}

@test "alert - a failed save without a notifier still fails the same way and sends nothing" {
  # Arrange
  tmux set-option -g @persist_revamped_notify 1
  prior_save
  fail_listing
  hide_tools notify-send osascript

  # Act
  tool save

  # Assert
  [[ "${status}" -eq 1 ]]
  run notices
  [[ -z "${output}" ]]
}

@test "alert - a value other than 0 or 1 is refused" {
  # Arrange
  notifier_says

  # Act
  tool --notify yes save

  # Assert
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == "persist-revamped: --notify must be 0 or 1, got: yes" ]]
}
