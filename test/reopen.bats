#!/usr/bin/env bats

# shellcheck source=test/helpers.bash
source "${BATS_TEST_DIRNAME:-.}/helpers.bash"
# shellcheck source=test/tmux_helpers.bash
source "${BATS_TEST_DIRNAME:-.}/tmux_helpers.bash"

bats_require_minimum_version 1.5.0

setup() {
  persist_setup
  tmux rename-window -t test:0 main
  export PERSIST_TEST_NOW=500000
  mkdir -p "${WORK:?}/logs" "${WORK}/notes"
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

saved() {
  tool save
  [[ "${status}" -eq 0 ]]
}

closed_window() {
  tmux new-window -d -t test:2 -n logs -c "${WORK}/logs"
  saved
  tmux kill-window -t test:2
  saved
}

closed_pane() {
  tmux split-window -d -t test:0 -c "${WORK}/notes"
  saved
  tmux kill-pane -t test:0.1
  saved
}

pane_runs() {
  local actual
  actual="$(tmux display-message -p -t "$1" '#{pane_current_command}')"
  [[ "${actual}" == "$2" ]]
}

reopen_on_tty() {
  local -a shell
  read -r -a shell <<<"${REVAMPED_TEST_SHELL:-sh}"
  run python3 "${REVAMPED_TESTS_DIR}/on_tty.py" env -u 'BASH_FUNC_tmux%%' "${shell[@]}" "${ROOT:?}/bin/persist-revamped" reopen
}

@test "reopen - closed lists a closed window and a closed pane, the newest first" {
  # Arrange
  closed_window
  closed_pane

  # Act
  tool closed

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == "1   pane     0s ago  test:main  ${WORK}/notes"$'\n'"2   window   0s ago  test:logs  ${WORK}/logs" ]]
}

@test "reopen - a closed window comes back at its index in its folder" {
  # Arrange
  closed_window

  # Act
  tool reopen 1

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == "Reopened. The window test:logs is back." ]]
  actual="$(window_names)"
  [[ "${actual}" == $'test:0:main\ntest:2:logs' ]]
  actual="$(tmux display-message -p -t test:2 '#{pane_current_path}')"
  [[ "${actual}" == "${WORK}/logs" ]]
}

@test "reopen - a closed pane comes back beside its neighbour in its folder" {
  # Arrange
  closed_pane

  # Act
  tool reopen 1

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == "Reopened. A pane of test:main is back." ]]
  actual="$(pane_paths)"
  [[ "${actual}" == "test:0.0 ${WORK}"$'\n'"test:0.1 ${WORK}/notes" ]]
}

@test "reopen - a closed pane starts its program again when the program is on the replay list" {
  # Arrange
  option capture_args on
  option processes napper
  copy_binary napper
  tmux split-window -d -t test:0 -c "${WORK}/notes"
  tmux send-keys -t test:0.1 "napper 300" Enter
  wait_for pane_runs test:0.1 napper
  saved
  tmux kill-pane -t test:0.1
  saved

  # Act
  tool reopen 1

  # Assert
  [[ "${status}" -eq 0 ]]
  wait_for pane_runs test:0.1 napper
}

@test "reopen - the first pane of a window comes back before the one that is left" {
  # Arrange
  tmux split-window -d -t test:0 -c "${WORK}/notes"
  saved
  tmux kill-pane -t test:0.0
  saved

  # Act
  tool reopen 1

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(pane_paths)"
  [[ "${actual}" == "test:0.0 ${WORK}"$'\n'"test:0.1 ${WORK}/notes" ]]
}

@test "reopen - an item that is back leaves the list, and the next reopen finds the older one" {
  # Arrange
  closed_window
  closed_pane
  tool reopen 1

  # Act
  tool closed

  # Assert
  [[ "${output}" == "1   window   0s ago  test:logs  ${WORK}/logs" ]]
}

@test "reopen - a renamed window is not taken for a closed one" {
  # Arrange
  tmux new-window -d -t test:2 -n logs -c "${WORK}/logs"
  saved
  tmux rename-window -t test:2 journal
  saved

  # Act
  tool closed

  # Assert
  [[ "${output}" == "Nothing to reopen. No closed window or pane is in the history." ]]
}

@test "reopen - with renumbered windows only the closed one is listed" {
  # Arrange
  tmux set-option -g renumber-windows on
  tmux new-window -d -t test:1 -n middle -c "${WORK}/logs"
  tmux new-window -d -t test:2 -n last -c "${WORK}/notes"
  saved
  tmux kill-window -t test:1
  saved

  # Act
  tool closed

  # Assert
  [[ "${output}" == "1   window   0s ago  test:middle  ${WORK}/logs" ]]
}

@test "reopen - a closed session comes back whole" {
  # Arrange
  tmux new-session -d -s gone -n first -c "${WORK}/logs"
  saved
  tmux kill-session -t gone
  saved

  # Act
  tool reopen 1

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(window_names)"
  [[ "${actual}" == $'gone:0:first\ntest:0:main' ]]
}

@test "reopen - the age counts from the save that noticed the loss" {
  # Arrange
  tmux new-window -d -t test:2 -n logs -c "${WORK}/logs"
  saved
  tmux kill-window -t test:2
  saved
  local -a ages=()
  local now

  # Act
  for now in 500059 503600 586400; do
    PERSIST_TEST_NOW="${now}" tool closed
    ages+=("${output%% ago*}")
  done

  # Assert
  [[ "${ages[*]}" == "1   window  59s 1   window   1h 1   window   1d" ]]
}

@test "reopen - with nothing closed both commands say so" {
  # Arrange
  saved

  # Act
  tool reopen 1

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == "Nothing to reopen. No closed window or pane is in the history." ]]
}

@test "reopen - with no history closed says nothing is there" {
  # Arrange
  local command=closed

  # Act
  tool "${command}"

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == "Nothing to reopen. No closed window or pane is in the history." ]]
}

@test "reopen - a number that is not on the list is a usage error" {
  # Arrange
  closed_window

  # Act
  tool reopen 9

  # Assert
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == "persist-revamped: no closed item '9'. run 'persist-revamped help' for usage." ]]
}

@test "reopen - without a number and without a terminal it is a usage error" {
  # Arrange
  closed_window

  # Act
  tool reopen </dev/null

  # Assert
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == "persist-revamped: no item given. run 'persist-revamped help' for usage." ]]
}

@test "reopen - without a number gum picks the item" {
  # Arrange
  closed_window
  closed_pane
  answers "2   window   0s ago  test:logs  ${WORK}/logs"

  # Act
  REVAMPED_TEST_GUM=1 tool reopen

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == *"Reopened. The window test:logs is back." ]]
  grep -q '^choose --header Pick what to reopen ' "${REVAMPED_TEST_GUM_LOG}"
}

@test "reopen - a picker closed with Escape reopens nothing" {
  # Arrange
  closed_window
  answers "<cancel>"

  # Act
  REVAMPED_TEST_GUM=1 tool reopen

  # Assert
  [[ "${status}" -eq 1 ]]
  actual="$(window_names)"
  [[ "${actual}" == "test:0:main" ]]
}

@test "reopen - on a terminal without gum the item is picked by its number" {
  # Arrange
  closed_window
  closed_pane
  rm -f "${STUBS}/gum"
  hide_tools gum
  local typed=$'2\n'

  # Act
  reopen_on_tty <<<"${typed}"

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == *"Pick what to reopen"*"Item [1]: "*"Reopened. The window test:logs is back."* ]]
}

@test "reopen - on a terminal Enter takes the newest item" {
  # Arrange
  closed_window
  rm -f "${STUBS}/gum"
  hide_tools gum
  local typed=$'\n'

  # Act
  reopen_on_tty <<<"${typed}"

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == *"Reopened. The window test:logs is back."* ]]
}

@test "reopen - a picker whose input ends reopens nothing" {
  # Arrange
  closed_window
  rm -f "${STUBS}/gum"
  hide_tools gum
  local typed=$'\004'

  # Act
  reopen_on_tty <<<"${typed}"

  # Assert
  [[ "${status}" -eq 1 ]]
  actual="$(window_names)"
  [[ "${actual}" == "test:0:main" ]]
}
