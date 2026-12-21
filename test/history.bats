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
  tmux rename-window -t test:0 main
  mkdir -p "${WORK:?}/logs"
}

teardown() {
  persist_teardown
}

saved_at() {
  PERSIST_TEST_NOW="$1" tool save "${2:-}"
  [[ "${status}" -eq 0 ]]
}

history_names() {
  local dir file
  dir="$(save_dir)/history"
  for file in "${dir}"/*.txt; do
    [[ -e "${file}" ]] || continue
    printf '%s ' "${file##*/}"
  done
}

@test "history - the newest saves stay, with the last of each hour for a day and of each day for a week" {
  # Arrange
  option backups 2
  local stamp
  for stamp in 100000 103500 103700 190000 191000 290000 900000 990000 991000; do
    tmux rename-window -t test:0 "w${stamp}"
    saved_at "${stamp}"
  done

  # Act
  local names
  names="$(history_names)"

  # Assert
  [[ "${names}" == "last-900000.txt last-990000.txt last-991000.txt " ]]
}

@test "history - lists the saves of the last slot newest first with their age and counts" {
  # Arrange
  saved_at 100000
  tmux new-window -d -t test:2 -n logs -c "${WORK}/logs"
  saved_at 103600

  # Act
  PERSIST_TEST_NOW=189000 tool history

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == $'103600   23h ago  2 windows  2 panes\n100000    1d ago  1 windows  1 panes' ]]
}

@test "history - orders saves by their time, not by the text of the name" {
  # Arrange
  saved_at 90000
  tmux new-window -d -t test:2 -n logs -c "${WORK}/logs"
  saved_at 100000

  # Act
  PERSIST_TEST_NOW=100060 tool history

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == $'100000    1m ago  2 windows  2 panes\n90000    2h ago  1 windows  1 panes' ]]
}

@test "history - lists a named slot, and minutes for a young save" {
  # Arrange
  saved_at 100000 work

  # Act
  PERSIST_TEST_NOW=100120 tool history work

  # Assert
  [[ "${output}" == "100000    2m ago  1 windows  1 panes" ]]
}

@test "history - with nothing saved it says the history is empty" {
  # Arrange
  local slot=work

  # Act
  tool history "${slot}"

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == "Nothing saved yet. The history of work is empty." ]]
}

@test "history - a bad slot name is a usage error" {
  # Arrange
  local slot=../x

  # Act
  tool history "${slot}"

  # Assert
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == "persist-revamped: '../x' is not a slot name. run 'persist-revamped help' for usage." ]]
}

@test "history - rewind brings back a saved session under another name" {
  # Arrange
  tmux new-session -d -s alpha -n first -c "${WORK}/logs"
  saved_at 100000
  tmux kill-session -t alpha
  saved_at 100100

  # Act
  tool rewind 100000 alpha beta

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == "Restored. Save 100000 is back as beta." ]]
  actual="$(window_names)"
  [[ "${actual}" == $'beta:0:first\ntest:0:main' ]]
}

@test "history - rewind of a whole save restores it, moving a window whose index is taken" {
  # Arrange
  tmux new-window -d -t test:2 -n logs -c "${WORK}/logs"
  saved_at 100000
  tmux kill-window -t test:2
  saved_at 100100

  # Act
  tool rewind 100000

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == "Restored. Save 100000 is back." ]]
  actual="$(window_names)"
  [[ "${actual}" == $'test:0:main\ntest:1:main\ntest:2:logs' ]]
}

@test "history - rewind refuses a name that is already open" {
  # Arrange
  saved_at 100000

  # Act
  tool rewind 100000 test

  # Assert
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == "persist-revamped: stopped: a session named test is open." ]]
}

@test "history - rewind of a session the save lacks is a usage error" {
  # Arrange
  saved_at 100000

  # Act
  tool rewind 100000 nobody

  # Assert
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == "persist-revamped: no session 'nobody' in save 100000. run 'persist-revamped help' for usage." ]]
}

@test "history - rewind of an id the history lacks or of no id is a usage error" {
  # Arrange
  saved_at 100000
  local -a said=()

  # Act
  tool rewind 42
  said+=("${output}")
  tool rewind
  said+=("${output}")

  # Assert
  [[ "${said[0]}" == "persist-revamped: no save '42' in the history. run 'persist-revamped help' for usage." ]]
  [[ "${said[1]}" == "persist-revamped: no save id given. run 'persist-revamped help' for usage." ]]
}

@test "history - hooks run around a rewind" {
  # Arrange
  saved_at 100000
  option pre_restore_hook "printf pre >>'${BATS_TEST_TMPDIR}/hooks'"
  option post_restore_hook "printf post >>'${BATS_TEST_TMPDIR}/hooks'"

  # Act
  tool rewind 100000

  # Assert
  actual="$(cat "${BATS_TEST_TMPDIR}/hooks")"
  [[ "${actual}" == prepost ]]
}
