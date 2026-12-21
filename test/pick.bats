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
  cp -f "${REVAMPED_TESTS_DIR}/bin/gum" "${STUBS:?}/gum"
  export REVAMPED_TEST_GUM_LOG="${BATS_TEST_TMPDIR}/gum.log"
  : >"${REVAMPED_TEST_GUM_LOG}"
}

teardown() {
  persist_teardown
}

answers() {
  export REVAMPED_TEST_GUM_ANSWERS="${BATS_TEST_TMPDIR}/answers"
  printf '%s\n' "$@" >"${REVAMPED_TEST_GUM_ANSWERS}"
}

saved_session() {
  tmux new-session -d -s "$1" -c "${WORK:?}"
  tool save "${2:-}"
  fresh_server
}

pick_on_tty() {
  local -a shell
  read -r -a shell <<<"${REVAMPED_TEST_SHELL:-sh}"
  run python3 "${REVAMPED_TESTS_DIR}/on_tty.py" env -u 'BASH_FUNC_tmux%%' "${shell[@]}" "${ROOT:?}/bin/persist-revamped" pick
}

has_session() {
  tmux has-session -t "$1" 2>/dev/null
}

@test "pick - with no named slot it says how to save one and exits 1" {
  # Arrange
  saved_session kept

  # Act
  tool pick

  # Assert
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == "persist-revamped: no named slot is saved yet. save one with: save NAME" ]]
}

@test "pick - in its popup the picker waits for Enter before it closes" {
  # Arrange
  local enter=$'\n'

  # Act
  pick_on_tty <<<"${enter}"

  # Assert
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *"no named slot is saved yet"* ]]
}

@test "pick - with neither fzf nor gum it says the picker needs fzf" {
  # Arrange
  saved_session kept work
  hide_tools fzf gum

  # Act
  tool pick

  # Assert
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == "persist-revamped: fzf is not installed, and the picker needs it" ]]
}

@test "pick - the slot fzf returns is restored" {
  # Arrange
  saved_session kept work
  persist_stand_in fzf 'head -n 1'

  # Act
  tool pick

  # Assert
  [[ "${status}" -eq 0 ]]
  has_session kept
}

@test "pick - an empty answer from fzf restores nothing and exits 1" {
  # Arrange
  saved_session kept work
  persist_stand_in fzf 'cat >/dev/null'

  # Act
  tool pick

  # Assert
  [[ "${status}" -eq 1 ]]
  run ! has_session kept
}

@test "pick - gum lists every slot and the one chosen is restored" {
  # Arrange
  tmux new-session -d -s first -c "${WORK:?}"
  tool save one
  tmux kill-session -t first
  saved_session second two
  local gum=1
  REVAMPED_TEST_GUM="${gum}" answers one

  # Act
  REVAMPED_TEST_GUM="${gum}" tool pick

  # Assert
  [[ "${status}" -eq 0 ]]
  has_session first
  run ! has_session second
  grep -q '^choose --header Pick a slot .* one two$' "${REVAMPED_TEST_GUM_LOG}"
}

@test "menu - Save now saves the server" {
  # Arrange
  local gum=1
  REVAMPED_TEST_GUM="${gum}" answers "Save now"

  # Act
  REVAMPED_TEST_GUM="${gum}" tool

  # Assert
  [[ "${status}" -eq 0 ]]
  local save_dir_out
  save_dir_out="$(save_dir)"
  [[ -L "${save_dir_out}/last.txt" ]]
}

@test "menu - Restore the last save brings it back" {
  # Arrange
  saved_session kept
  local gum=1
  REVAMPED_TEST_GUM="${gum}" answers "Restore the last save"

  # Act
  REVAMPED_TEST_GUM="${gum}" tool

  # Assert
  [[ "${status}" -eq 0 ]]
  has_session kept
}

@test "menu - List the slots prints every named slot" {
  # Arrange
  saved_session kept work
  local gum=1
  REVAMPED_TEST_GUM="${gum}" answers "List the slots"

  # Act
  REVAMPED_TEST_GUM="${gum}" tool

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == *work* ]]
}
