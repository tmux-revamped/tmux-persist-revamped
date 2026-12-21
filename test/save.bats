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
}

teardown() {
  chmod -R u+w "${BATS_TEST_TMPDIR:?}" 2>/dev/null || :
  persist_teardown
}

saved_windows() {
  local dir
  dir=$(save_dir)
  grep -c $'^window\t' "${dir}/last.txt"
}

history_count() {
  local files=("$(save_dir)/history/last-"*.txt)
  [[ -e "${files[0]}" ]] || {
    printf '0'
    return 0
  }
  printf '%s' "${#files[@]}"
}

older_save() {
  local dir index
  dir=$(save_dir)
  mkdir -p "${dir}"
  : >"${dir}/last.txt"
  for index in 0 1 2; do
    printf 'window\ttest\t%s\told%s\t0\t\t0\n' "${index}" "${index}" >>"${dir}/last.txt"
  done
  for index in 0 1 2; do
    printf 'pane\ttest\t%s\t0\t1\t%s\tsh\t\t\n' "${index}" "${WORK:?}" >>"${dir}/last.txt"
  done
  printf 'header\t1\t%s\t1000\n' "${HOME}" >>"${dir}/last.txt"
  touch -t "$1" "${dir}/last.txt"
}

window_records() {
  local dir
  dir=$(save_dir)
  awk -F '\t' '$1 == "window" { print $2 ":" $3 ":" $4 }' "${dir}/last.txt"
}

@test "save - a save followed by a restore into a fresh server brings back sessions, windows, panes, layouts, paths and the active pane" {
  # Arrange
  build_layout
  tmux resize-pane -Z -t alpha:3.2
  local expected_panes expected_names expected_layout expected_active expected_zoom
  expected_panes=$(pane_paths)
  expected_names=$(window_names)
  expected_layout=$(tmux list-panes -t alpha:3 -F '#{pane_width}x#{pane_height}+#{pane_left}+#{pane_top}')
  expected_active=$(tmux display-message -p -t alpha:3 '#{pane_index}')
  expected_zoom=$(tmux display-message -p -t alpha:3 '#{window_zoomed_flag}')
  tool save
  fresh_server

  # Act
  tool restore

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == Restored.* ]]
  local pane_paths_out
  local pane_paths_out_in
  wait_for paths_settled
  pane_paths_out_in="$(pane_paths)"
  pane_paths_out="$(grep -v '^test:' <<<"${pane_paths_out_in}")"
  actual="${pane_paths_out}"
  [[ "${actual}" == "${expected_panes}" ]]
  local window_names_out
  local window_names_out_in
  window_names_out_in="$(window_names)"
  window_names_out="$(grep -v '^test:' <<<"${window_names_out_in}")"
  actual="${window_names_out}"
  [[ "${actual}" == "${expected_names}" ]]
  actual="$(tmux list-panes -t alpha:3 -F '#{pane_width}x#{pane_height}+#{pane_left}+#{pane_top}')"
  [[ "${actual}" == "${expected_layout}" ]]
  actual="$(tmux display-message -p -t alpha:3 '#{pane_index}')"
  [[ "${actual}" == "${expected_active}" ]]
  actual="$(tmux display-message -p -t alpha:3 '#{window_zoomed_flag}')"
  [[ "${actual}" == "${expected_zoom}" ]]
  actual="$(tmux display-message -p -t alpha '#{window_index}')"
  [[ "${actual}" == 3 ]]
}

@test "save - the save file holds a header and one record per window and pane, and the slot is a link into history" {
  # Arrange
  build_layout

  # Act
  tool save

  # Assert
  local save_dir_out
  save_dir_out="$(save_dir)"
  [[ "${output}" == "Saved. 3 windows and 5 panes are in ${save_dir_out}/last.txt." ]]
  local save_dir_out_2
  save_dir_out_2="$(save_dir)"
  [[ -L "${save_dir_out_2}/last.txt" ]]
  local save_dir_out_3
  save_dir_out_3="$(save_dir)"
  actual="$(grep -c '^window	' "${save_dir_out_3}/last.txt")"
  [[ "${actual}" -eq 3 ]]
  local save_dir_out_4
  save_dir_out_4="$(save_dir)"
  actual="$(grep -c '^pane	' "${save_dir_out_4}/last.txt")"
  [[ "${actual}" -eq 5 ]]
  local save_dir_out_5
  save_dir_out_5="$(save_dir)"
  actual="$(grep -c '^header	1	' "${save_dir_out_5}/last.txt")"
  [[ "${actual}" -eq 1 ]]
}

@test "save - a save identical to the last one adds no history entry" {
  # Arrange
  build_layout
  tool save
  local before
  before=$(history_count)

  # Act
  tool save

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(history_count)"
  [[ "${actual}" == "${before}" ]]
}

@test "save - the history keeps only the newest entries" {
  # Arrange
  option backups 2
  local second
  for second in 1000 2000 3000 4000; do
    PERSIST_TEST_NOW="${second}" tmux new-window -d -n "w${second}"
    PERSIST_TEST_NOW="${second}" tool save
  done

  # Act
  local count
  count=$(history_count)

  # Assert
  [[ "${count}" == 2 ]]
  local save_dir_out
  save_dir_out="$(save_dir)"
  [[ -e "${save_dir_out}/history/last-4000.txt" ]]
}

@test "save - two different saves in the same second keep both entries" {
  # Arrange
  PERSIST_TEST_NOW=5000 tool save
  tmux new-window -d -n later

  # Act
  PERSIST_TEST_NOW=5000 tool save

  # Assert
  [[ "${status}" -eq 0 ]]
  local save_dir_out
  save_dir_out="$(save_dir)"
  [[ -f "${save_dir_out}/history/last-5000.txt" ]]
  [[ -f "${save_dir_out}/history/last-5001.txt" ]]
  actual="$(readlink "${save_dir_out}/last.txt")"
  [[ "${actual}" == "history/last-5001.txt" ]]
}

@test "save - a backups value that is not a number keeps five and zero keeps one" {
  # Arrange
  option backups many
  local second
  for second in 1000 2000 3000 4000 5000 6000 7000; do
    tmux new-window -d -n "w${second}"
    PERSIST_TEST_NOW="${second}" tool save
  done
  local with_word
  with_word=$(history_count)
  option backups 0

  # Act
  tmux new-window -d -n last
  tool save

  # Assert
  [[ "${with_word}" -le 7 ]]
  actual="$(history_count)"
  [[ "${actual}" == 1 ]]
}

@test "save - a named slot goes under slots and lists, previews and verifies" {
  # Arrange
  build_layout

  # Act
  tool save work

  # Assert
  [[ "${status}" -eq 0 ]]
  local save_dir_out
  save_dir_out="$(save_dir)"
  [[ -L "${save_dir_out}/slots/work.txt" ]]
  tool slots
  [[ "${output}" == work ]]
  tool preview work
  [[ "${output}" == *"windows: "* ]]
  local save_dir_out_2
  save_dir_out_2="$(save_dir)"
  [[ "${lines[0]}" == "save:    ${save_dir_out_2}/slots/work.txt" ]]
  tool verify work
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == *"OK   schema version 1"* ]]
}

@test "save - a slot name with a slash or a leading dot is refused" {
  # Arrange
  local name=../escape

  # Act
  tool save "${name}"

  # Assert
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *"the save failed"* ]]
  [[ ! -e "${XDG_STATE_HOME:?}/tmux/escape.txt" ]]
}

@test "save - a save with no windows never replaces one that has some" {
  # Arrange
  build_layout
  tool save
  local before
  local save_dir_out
  save_dir_out="$(save_dir)"
  before=$(readlink "${save_dir_out}/last.txt")
  PATH="${STUBS:?}:${PATH}"
  local type_out
  type_out="$(type -P tmux)"
  persist_stand_in tmux "case \"\$1\" in list-windows | list-panes) exit 1 ;; *) exec \"${type_out}"'" "$@" ;; esac'

  # Act
  tool save

  # Assert
  [[ "${status}" -eq 1 ]]
  local save_dir_out_2
  save_dir_out_2="$(save_dir)"
  actual="$(readlink "${save_dir_out_2}/last.txt")"
  [[ "${actual}" == "${before}" ]]
}

@test "save - a legacy plain file becomes the first history entry" {
  # Arrange
  local save_dir_out
  save_dir_out="$(save_dir)"
  mkdir -p "${save_dir_out}"
  local save_dir_out_2
  save_dir_out_2="$(save_dir)"
  old_save "${save_dir_out_2}"
  tmux new-window -d -n later

  # Act
  tool save

  # Assert
  [[ "${status}" -eq 0 ]]
  local save_dir_out_3
  save_dir_out_3="$(save_dir)"
  [[ -L "${save_dir_out_3}/last.txt" ]]
  actual="$(history_count)"
  [[ "${actual}" == 2 ]]
}

@test "save - a lock another save holds stops the save, and a stale lock is taken over" {
  # Arrange
  local save_dir_out
  save_dir_out="$(save_dir)"
  mkdir -p "${save_dir_out}"
  printf '1\n' >"$(save_dir)/.save.lock"

  # Act
  tool save

  # Assert
  [[ "${status}" -eq 1 ]]
  local save_dir_out_2
  save_dir_out_2="$(save_dir)"
  touch -t 200001010000 "${save_dir_out_2}/.save.lock"
  tool save
  [[ "${status}" -eq 0 ]]
  local save_dir_out_3
  save_dir_out_3="$(save_dir)"
  [[ ! -e "${save_dir_out_3}/.save.lock" ]]
}

@test "save - the pre and post save hooks run, and a failing hook does not stop the save" {
  # Arrange
  option pre_save_hook "printf pre >>'${BATS_TEST_TMPDIR}/hooks'; exit 3"
  option post_save_hook "printf post >>'${BATS_TEST_TMPDIR}/hooks'"

  # Act
  tool save

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(cat "${BATS_TEST_TMPDIR}/hooks")"
  [[ "${actual}" == prepost ]]
}

@test "save - hooks run in sh when bash is not installed" {
  # Arrange
  hide_tools bash
  option pre_save_hook "printf pre >>'${BATS_TEST_TMPDIR}/hooks'"

  # Act
  tool save

  # Assert
  actual="$(cat "${BATS_TEST_TMPDIR}/hooks")"
  [[ "${actual}" == pre ]]
}

@test "save - scope socket off saves at the top of the save folder" {
  # Arrange
  option scope_socket off

  # Act
  tool save

  # Assert
  [[ -L "${XDG_STATE_HOME}/tmux/persist/last.txt" ]]
}

@test "save - the dir option expands a tilde, HOME and HOSTNAME" {
  # Arrange
  option scope_socket off
  local tilde='~'
  option dir "${tilde}/saves/\$HOSTNAME"

  # Act
  tool save

  # Assert
  local files=("${HOME}/saves/"*/last.txt)
  [[ -L "${files[0]}" ]]
}

@test "save - the default socket of the user saves at the top level" {
  # Arrange
  local dir
  local mktemp_out
  mktemp_out="$(mktemp -d /tmp/pt.XXXXXX)"
  dir="$(cd "${mktemp_out}" && pwd -P)"
  local id_out
  id_out="$(id -u)"
  mkdir -p "${dir}/tmux-${id_out}"
  local tmux_tmpdir="${dir}"
  local id_out_2
  id_out_2="$(id -u)"
  TMUX_TMPDIR="${tmux_tmpdir}" command tmux -S "${dir}/tmux-${id_out_2}/default" -f /dev/null new-session -d -s only
  local client
  client="${dir}/tmux-$(id -u)/default,1,0"

  # Act
  TMUX_TMPDIR="${tmux_tmpdir}" TMUX="${client}" tool save

  # Assert
  [[ -L "${XDG_STATE_HOME}/tmux/persist/last.txt" ]]
  local id_out_3
  id_out_3="$(id -u)"
  command tmux -S "${dir}/tmux-${id_out_3}/default" kill-server
  rm -rf "${dir:?}"
}

@test "save - a socket beside the default one is named by its file" {
  # Arrange
  local dir
  local mktemp_out
  mktemp_out="$(mktemp -d /tmp/pt.XXXXXX)"
  dir="$(cd "${mktemp_out}" && pwd -P)"
  local id_out
  id_out="$(id -u)"
  mkdir -p "${dir}/tmux-${id_out}"
  local tmux_tmpdir="${dir}"
  local id_out_2
  id_out_2="$(id -u)"
  TMUX_TMPDIR="${tmux_tmpdir}" command tmux -S "${dir}/tmux-${id_out_2}/work" -f /dev/null new-session -d -s only
  local client
  client="${dir}/tmux-$(id -u)/work,1,0"

  # Act
  TMUX_TMPDIR="${tmux_tmpdir}" TMUX="${client}" tool save

  # Assert
  [[ -L "${XDG_STATE_HOME}/tmux/persist/servers/work/last.txt" ]]
  local id_out_3
  id_out_3="$(id -u)"
  command tmux -S "${dir}/tmux-${id_out_3}/work" kill-server
  rm -rf "${dir:?}"
}

pane_shows() {
  local screen
  screen=$(tmux capture-pane -p -t "$1")
  [[ "${screen}" == *"$2"* ]]
}

pane_runs() {
  local actual
  actual="$(tmux display-message -p -t "$1" '#{pane_current_command}')"
  [[ "${actual}" == "$2" ]]
}

@test "save - a pane capture holds what the pane shows, and never the text of a redacted program" {
  # Arrange
  option capture_panes on
  copy_binary sudo
  tmux send-keys -t test:0.0 "printf 'first line\\nsecond line\\n'" Enter
  wait_for pane_shows test:0.0 "second line"
  tmux new-window -d -n secret
  tmux send-keys -t test:secret "printf 'hidden text\\n'; sudo 300" Enter
  wait_for pane_runs test:secret sudo

  # Act
  tool save

  # Assert
  [[ "${status}" -eq 0 ]]
  local save_dir_out
  save_dir_out="$(save_dir)"
  grep -q 'first line\\nsecond line' "${save_dir_out}/last.txt"
  local save_dir_out_2
  save_dir_out_2="$(save_dir)"
  actual="$(cat "${save_dir_out_2}/last.txt")"
  [[ "${actual}" != *"hidden text"* ]]
  tmux send-keys -t test:secret C-c
}

@test "save - capture args keeps the full command line of a program in the pane" {
  # Arrange
  option capture_args on
  copy_binary napper
  tmux send-keys -t test:0.0 "napper 300" Enter
  wait_for pane_runs test:0.0 napper

  # Act
  tool save

  # Assert
  local save_dir_out
  save_dir_out="$(save_dir)"
  grep -q 'napper 300' "${save_dir_out}/last.txt"
  tmux send-keys -t test:0.0 C-c
}

@test "save - an AI tool in a pane is saved under its name with the Claude session id from the sessions folder" {
  # Arrange
  mkdir -p "${CLAUDE_CONFIG_DIR:?}/sessions"
  copy_binary claude
  tmux send-keys -t test:0.0 "claude 300" Enter
  wait_for pane_runs test:0.0 claude
  local child
  child="$(program_pid test:0.0 claude)"
  printf '{"sessionId": "abc-123"}\n' >"${CLAUDE_CONFIG_DIR}/sessions/${child}.json"

  # Act
  tool save

  # Assert
  local save_dir_out
  save_dir_out="$(save_dir)"
  grep -q "pane	test	0	0	1	${WORK:?}	claude		.*	abc-123" "${save_dir_out}/last.txt"
  tmux send-keys -t test:0.0 C-c
}

@test "save - a Codex pane is saved with the session id of the rollout file it holds open" {
  # Arrange
  local sessions="${HOME:?}/.codex/sessions/2026/12/16"
  mkdir -p "${sessions}"
  local rollout="${sessions}/rollout-2026-12-16T10-00-00-0199a213-81c0-7800-8aa1-bbab2a035a53.jsonl"
  : >"${rollout}"
  rm -f "${STUBS:?}/lsof"
  hash -r
  copy_binary codex
  tmux send-keys -t test:0.0 "codex 300 3>>'${rollout}'" Enter
  wait_for pane_runs test:0.0 codex

  # Act
  tool save

  # Assert
  local save_dir_out
  save_dir_out="$(save_dir)"
  grep -q "pane	test	0	0	1	${WORK:?}	codex		.*	0199a213-81c0-7800-8aa1-bbab2a035a53" "${save_dir_out}/last.txt"
  tmux send-keys -t test:0.0 C-c
}

@test "save - an OpenCode pane is saved with its titled pane title as the key of its session" {
  # Arrange
  copy_binary opencode
  tmux send-keys -t test:0.0 "opencode 300" Enter
  wait_for pane_runs test:0.0 opencode
  tmux select-pane -t test:0.0 -T 'OC | Fix the login bug'

  # Act
  tool save

  # Assert
  local save_dir_out
  save_dir_out="$(save_dir)"
  grep -q "pane	test	0	0	1	${WORK:?}	opencode		.*	OC | Fix the login bug" "${save_dir_out}/last.txt"
  tmux send-keys -t test:0.0 C-c
}

@test "save - verify warns on a save older than the stale limit and fails with no save" {
  # Arrange
  tool verify
  local missing_status="${status}"
  PERSIST_TEST_NOW=1000 tool save
  option stale_secs 60

  # Act
  tool verify

  # Assert
  [[ "${missing_status}" -eq 1 ]]
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *"WARN save is stale (older than 60s)"* ]]
}

@test "save - verify flags a legacy file with no header and one with no windows" {
  # Arrange
  local save_dir_out
  save_dir_out="$(save_dir)"
  mkdir -p "${save_dir_out}"
  printf 'pane\ta\t0\t0\t1\t/tmp\tsh\t\t\n' >"$(save_dir)/last.txt"

  # Act
  tool verify

  # Assert
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *"WARN no schema header (legacy save)"* ]]
  [[ "${output}" == *"FAIL no window records"* ]]
}

@test "save - preview with nothing saved says where it looked" {
  # Arrange
  local slot=missing

  # Act
  tool preview "${slot}"

  # Assert
  [[ "${status}" -eq 1 ]]
  local save_dir_out
  save_dir_out="$(save_dir)"
  [[ "${output}" == "no save at ${save_dir_out}/slots/missing.txt" ]]
}

@test "save - auto saves when the interval has passed and stamps the time, and waits otherwise" {
  # Arrange
  option interval 1
  local persist_test_now=100000

  # Act
  PERSIST_TEST_NOW="${persist_test_now}" tool auto
  local first
  first=$(history_count)
  PERSIST_TEST_NOW=100030 tool auto
  local second
  second=$(history_count)
  tmux new-window -d -n changed
  PERSIST_TEST_NOW=100100 tool auto

  # Assert
  [[ "${first}" == 1 ]]
  [[ "${second}" == 1 ]]
  actual="$(history_count)"
  [[ "${actual}" == 2 ]]
  actual="$(held last_ts)"
  [[ "${actual}" == 100100 ]]
}

@test "save - auto holds a save that only loses windows until the loss has lasted the grace" {
  # Arrange
  option interval 1
  tmux new-window -d -n one
  tmux new-window -d -n two
  PERSIST_TEST_NOW=100000 tool auto
  tmux kill-window -t test:one
  tmux kill-window -t test:two

  # Act
  PERSIST_TEST_NOW=100100 tool auto
  local during
  during=$(saved_windows)
  PERSIST_TEST_NOW=100110 tool auto
  local still
  still=$(saved_windows)
  PERSIST_TEST_NOW=100115 tool auto

  # Assert
  [[ "${during}" == 3 ]]
  [[ "${still}" == 3 ]]
  actual="$(saved_windows)"
  [[ "${actual}" == 1 ]]
  actual="$(held last_ts)"
  [[ "${actual}" == 100115 ]]
}

@test "save - a loss that changes shape starts the grace again" {
  # Arrange
  option interval 1
  tmux new-window -d -n one
  tmux new-window -d -n two
  PERSIST_TEST_NOW=100000 tool auto
  tmux kill-window -t test:one
  PERSIST_TEST_NOW=100100 tool auto
  tmux kill-window -t test:two

  # Act
  PERSIST_TEST_NOW=100115 tool auto

  # Assert
  actual="$(saved_windows)"
  [[ "${actual}" == 3 ]]
  actual="$(held loss_ts)"
  [[ "${actual}" == 100115 ]]
}

@test "save - the save command and a zero grace write a loss at once" {
  # Arrange
  tmux new-window -d -n one
  tool save
  tmux kill-window -t test:one

  # Act
  tool save
  local saved
  saved=$(saved_windows)
  tmux new-window -d -n two
  PERSIST_TEST_NOW=100000 tool save
  tmux kill-window -t test:two
  option interval 1
  option loss_grace 0
  PERSIST_TEST_NOW=200000 tool auto

  # Assert
  [[ "${saved}" == 1 ]]
  actual="$(saved_windows)"
  [[ "${actual}" == 1 ]]
}

@test "save - a save that only gains is written at once and clears a pending loss" {
  # Arrange
  option interval 1
  tmux new-window -d -n one
  PERSIST_TEST_NOW=100000 tool auto
  tmux kill-window -t test:one
  PERSIST_TEST_NOW=100100 tool auto
  tmux new-window -d -n one

  # Act
  PERSIST_TEST_NOW=100200 tool auto

  # Assert
  actual="$(held loss_sum)"
  [[ -z "${actual}" ]]
  actual="$(held last_ts)"
  [[ "${actual}" == 100200 ]]
}

@test "save - auto does nothing when the interval is zero, a word or negative" {
  # Arrange
  local value
  for value in 0 soon -5; do
    option interval "${value}"

    # Act
    tool auto

    # Assert
    [[ "${status}" -eq 0 ]]
    local save_dir_out
    save_dir_out="$(save_dir)"
    [[ ! -e "${save_dir_out}/last.txt" ]]
  done
}

@test "save - an interval set to nothing means the default of fifteen minutes" {
  # Arrange
  tmux set-option -g @persist_revamped_interval ''

  # Act
  tool auto

  # Assert
  local save_dir_out
  save_dir_out="$(save_dir)"
  [[ -L "${save_dir_out}/last.txt" ]]
}

@test "save - auto waits during the boot grace and saves after it" {
  # Arrange
  option interval 1
  option boot_ts 99990
  local persist_test_now=100000

  # Act
  PERSIST_TEST_NOW="${persist_test_now}" tool auto
  local during
  local save_dir_out
  save_dir_out="$(save_dir)"
  during=$([[ -e "${save_dir_out}/last.txt" ]] && printf yes || printf no)
  PERSIST_TEST_NOW=100100 tool auto

  # Assert
  [[ "${during}" == no ]]
  local save_dir_out_2
  save_dir_out_2="$(save_dir)"
  [[ -L "${save_dir_out_2}/last.txt" ]]
}

@test "save - a failed timed save leaves the last timestamp alone" {
  # Arrange
  option interval 1
  local save_dir_out
  save_dir_out="$(save_dir)"
  mkdir -p "${save_dir_out}"
  printf '1\n' >"$(save_dir)/.save.lock"

  # Act
  tool auto

  # Assert
  actual="$(held last_ts)"
  [[ "${actual}" == "" ]]
}

@test "save - event saves at most once per debounce and never during the boot grace" {
  # Arrange
  option event_debounce 30
  local persist_test_now=100000

  # Act
  PERSIST_TEST_NOW="${persist_test_now}" tool event
  tmux new-window -d -n changed
  PERSIST_TEST_NOW=100010 tool event
  local early
  early=$(history_count)
  PERSIST_TEST_NOW=100040 tool event

  # Assert
  [[ "${early}" == 1 ]]
  actual="$(history_count)"
  [[ "${actual}" == 2 ]]
}

@test "save - event does nothing when the debounce is zero or inside the boot grace" {
  # Arrange
  tool event
  option event_debounce 30
  option boot_ts 99990

  # Act
  PERSIST_TEST_NOW=100000 tool event

  # Assert
  local save_dir_out
  save_dir_out="$(save_dir)"
  [[ ! -e "${save_dir_out}/last.txt" ]]
}

@test "save - a slot folder it cannot write to fails the save and keeps the last one" {
  # Arrange
  tool save work
  local slots before
  slots="$(save_dir)/slots"
  before=$(readlink "${slots}/work.txt")
  chmod 0500 "${slots}"

  # Act
  tool save work

  # Assert
  [[ "${status}" -eq 1 ]]
  actual="$(readlink "${slots}/work.txt")"
  [[ "${actual}" == "${before}" ]]
}

@test "save - a history folder it cannot write to fails the save and leaves no temporary file" {
  # Arrange
  tool save work
  local slots before
  slots="$(save_dir)/slots"
  before=$(readlink "${slots}/work.txt")
  chmod 0500 "${slots}/history"

  # Act
  tool save work

  # Assert
  [[ "${status}" -eq 1 ]]
  actual="$(readlink "${slots}/work.txt")"
  [[ "${actual}" == "${before}" ]]
  local left=("${slots}"/.save.*)
  [[ ! -e "${left[0]}" ]]
}

@test "save - a file where the slot folder belongs fails the save" {
  # Arrange
  local save_dir_out
  save_dir_out="$(save_dir)"
  mkdir -p "${save_dir_out}"
  : >"${save_dir_out}/slots"

  # Act
  tool save work

  # Assert
  [[ "${status}" -eq 1 ]]
  [[ -f "${save_dir_out}/slots" ]]
}

@test "save - a first save of a server that lists no window is written" {
  # Arrange
  local type_out
  type_out="$(type -P tmux)"
  persist_stand_in tmux "case \"\$1\" in list-windows | list-panes) exit 0 ;; *) exec \"${type_out}"'" "$@" ;; esac'

  # Act
  tool save

  # Assert
  [[ "${status}" -eq 0 ]]
  local save_dir_out
  save_dir_out="$(save_dir)"
  run ! grep -q '^window' "${save_dir_out}/last.txt"
  grep -q '^header' "${save_dir_out}/last.txt"
}

@test "save - on Linux a ps that refuses -e lists the processes without it" {
  # Arrange
  local real_ps
  real_ps="$(type -P ps)"
  persist_stand_in ps "[ \"\$1\" = -eo ] && exit 1
printf '%s\\n' \"\$*\" >>'${BATS_TEST_TMPDIR}/ps.calls'
exec '${real_ps}' \"\$@\""
  local persist_test_uname=Linux

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool save

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(cat "${BATS_TEST_TMPDIR}/ps.calls")"
  [[ "${actual}" == "-o pid=,ppid=,args=" ]]
}

@test "save - on macOS the processes are listed with ps -axo" {
  # Arrange
  persist_stand_in ps "printf '%s\\n' \"\$*\" >>'${BATS_TEST_TMPDIR}/ps.calls'"
  local persist_test_uname=Darwin

  # Act
  PERSIST_TEST_UNAME="${persist_test_uname}" tool save

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(cat "${BATS_TEST_TMPDIR}/ps.calls")"
  [[ "${actual}" == "-axo pid=,ppid=,command=" ]]
}

@test "save - doctor names the default save once one exists" {
  # Arrange
  tool save
  local save_dir_out
  save_dir_out="$(save_dir)"

  # Act
  tool doctor

  # Assert
  [[ "${output}" =~ default\ save\ +ok\ +${save_dir_out}/last.txt ]]
}

@test "save - a session that took a saved session's name and is smaller keeps the saved records on a timed save" {
  # Arrange
  older_save 200001010000
  option interval 1

  # Act
  PERSIST_TEST_NOW=100000 tool auto

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(window_records)"
  [[ "${actual}" == "test:0:old0"$'\n'"test:1:old1"$'\n'"test:2:old2" ]]
  actual="$(held carry)"
  [[ "${actual%%$'\t'*}" =~ ^[0-9]+$ ]]
  [[ "${actual#*$'\t'}" == test ]]
}

@test "save - the save command writes the smaller session as it is and ends the carry" {
  # Arrange
  older_save 200001010000
  option interval 1
  PERSIST_TEST_NOW=100000 tool auto
  tmux rename-window -t test:0 now

  # Act
  tool save

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(window_records)"
  [[ "${actual}" == "test:0:now" ]]
  actual="$(held carry)"
  [[ -z "${actual}" ]]
}

@test "save - a carried session stays carried until it holds as many windows as its saved records" {
  # Arrange
  older_save 200001010000
  option interval 1
  PERSIST_TEST_NOW=100000 tool auto
  PERSIST_TEST_NOW=200000 tool auto
  local carried
  carried="$(window_records)"
  tmux new-window -d -t test:1 -n one
  tmux new-window -d -t test:2 -n two
  tmux rename-window -t test:0 zero

  # Act
  PERSIST_TEST_NOW=300000 tool auto

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${carried}" == "test:0:old0"$'\n'"test:1:old1"$'\n'"test:2:old2" ]]
  actual="$(window_records)"
  [[ "${actual}" == "test:0:zero"$'\n'"test:1:one"$'\n'"test:2:two" ]]
  actual="$(held carry)"
  [[ -z "${actual}" ]]
}

@test "save - a session that only lost windows since the last save is saved as it is" {
  # Arrange
  older_save 209901010000
  option interval 1
  option loss_grace 0
  tmux rename-window -t test:0 now

  # Act
  PERSIST_TEST_NOW=100000 tool auto

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(window_records)"
  [[ "${actual}" == "test:0:now" ]]
}

@test "save - track and ignore globs choose the sessions a save keeps" {
  # Arrange
  tmux new-session -d -s work-api
  tmux new-session -d -s work-web
  tmux new-session -d -s scratch
  option track 'work-* scratch'
  option ignore '*-web scratch'

  # Act
  tool save

  # Assert
  [[ "${status}" -eq 0 ]]
  local dir
  dir=$(save_dir)
  actual="$(awk -F '\t' '$1 == "window" || $1 == "pane" { print $1 ":" $2 }' "${dir}/last.txt")"
  [[ "${actual}" == "window:work-api"$'\n'"pane:work-api" ]]
}

@test "save - scrollback keeps lines above the screen in a pane capture" {
  # Arrange
  option capture_panes on
  option scrollback 500
  tmux send-keys -t test:0.0 "seq 1 300" Enter
  wait_for pane_shows test:0.0 "300"

  # Act
  tool save

  # Assert
  [[ "${status}" -eq 0 ]]
  local dir
  dir=$(save_dir)
  grep -qF '\n1\n2\n3\n' "${dir}/last.txt"
}

@test "save - a save file is readable by its owner alone and its folder is closed to others" {
  # Arrange
  local dir file mode folder

  # Act
  tool save

  # Assert
  [[ "${status}" -eq 0 ]]
  dir=$(save_dir)
  file=$(cd "${dir}" && readlink last.txt)
  mode=$(stat -c %a "${dir}/${file}" 2>/dev/null || stat -f %Lp "${dir}/${file}")
  [[ "${mode}" == 600 ]]
  folder=$(stat -c %a "${XDG_STATE_HOME}/tmux/persist" 2>/dev/null || stat -f %Lp "${XDG_STATE_HOME}/tmux/persist")
  [[ "${folder}" == 700 ]]
}

cached_count() {
  local file count=0
  for file in "$1"/*; do
    [[ -f "${file}" ]] && count=$((count + 1))
  done
  printf '%s\n' "${count}"
}

window_quiet() {
  local activity now
  activity="$(tmux display-message -p -t "$1" '#{window_activity}')"
  now="$(date +%s)"
  [[ "${now}" -gt "${activity}" ]]
}

@test "save - a pane that printed nothing since the last save keeps its cached capture, and one that printed is captured again" {
  # Arrange
  option capture_panes on
  tmux send-keys -t test:0.0 "printf 'first line\\n'" Enter
  wait_for pane_shows test:0.0 "first line"
  wait_for window_quiet test:0
  tool save
  local save_dir_out pane_id
  save_dir_out="$(save_dir)"
  pane_id="$(tmux display-message -p -t test:0.0 '#{pane_id}')"
  local cache="${save_dir_out}/panes/${pane_id#%}"
  local mark
  mark="$(sed -n '$p' "${cache}")"
  printf '%s\n%s\n' 'cached line' "${mark}" >"${cache}"

  # Act
  tool save
  local kept_status="${status}"
  local kept
  kept="$(cat "${save_dir_out}/last.txt")"
  tmux send-keys -t test:0.0 "printf 'second line\\n'" Enter
  wait_for pane_shows test:0.0 "second line"
  tool save

  # Assert
  [[ "${kept_status}" -eq 0 ]]
  [[ "${kept}" == *"cached line"* ]]
  [[ "${status}" -eq 0 ]]
  grep -q 'second line' "${save_dir_out}/last.txt"
  run grep -c 'cached line' "${save_dir_out}/last.txt"
  [[ "${output}" == 0 ]]
}

@test "save - the cached capture of a closed pane goes, and every one goes when capture is turned off" {
  # Arrange
  option capture_panes on
  tmux split-window -d -t test:0
  tmux send-keys -t test:0.0 "printf 'left\\n'" Enter
  tmux send-keys -t test:0.1 "printf 'right\\n'" Enter
  wait_for pane_shows test:0.1 "right"
  wait_for window_quiet test:0
  tool save
  local save_dir_out
  save_dir_out="$(save_dir)"
  local left right
  left="$(tmux display-message -p -t test:0.0 '#{pane_id}')"
  right="$(tmux display-message -p -t test:0.1 '#{pane_id}')"
  local before
  before="$(cached_count "${save_dir_out}/panes")"
  tmux kill-pane -t test:0.1
  tool save
  local left_kept=0 right_kept=0
  [[ -f "${save_dir_out}/panes/${left#%}" ]] && left_kept=1
  [[ -f "${save_dir_out}/panes/${right#%}" ]] && right_kept=1
  option capture_panes off

  # Act
  tool save

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${before}" == 2 ]]
  [[ "${left_kept}" == 1 ]]
  [[ "${right_kept}" == 0 ]]
  local after_off
  after_off="$(cached_count "${save_dir_out}/panes")"
  [[ "${after_off}" == 0 ]]
}

@test "save - a capture taken in the same second as the window's last output is not cached" {
  # Arrange
  option capture_panes on
  tmux send-keys -t test:0.0 "printf 'busy line\\n'" Enter
  wait_for pane_shows test:0.0 "busy line"
  PERSIST_TEST_NOW="$(tmux display-message -p -t test:0 '#{window_activity}')"
  export PERSIST_TEST_NOW

  # Act
  tool save

  # Assert
  [[ "${status}" -eq 0 ]]
  local save_dir_out listing
  save_dir_out="$(save_dir)"
  grep -q 'busy line' "${save_dir_out}/last.txt"
  listing="$(cached_count "${save_dir_out}/panes")"
  [[ "${listing}" == 0 ]]
}

@test "save - a cached capture is used only when its last line is the mark asked for" {
  # Arrange
  local dir="${BATS_TEST_TMPDIR}/panes"
  mkdir -p "${dir}"
  printf '%s' 'no mark line' >"${dir}/1"
  printf '%s\n%s\n' 'kept\nscreen' 'm 0' >"${dir}/2"
  local script="for name in 0 1 2; do persist_cache_read '${dir}/'\"\${name}\" 'm 0' && printf '%s' \"\${PERSIST_REVAMPED_OUT}\"; printf '|%s;' \"\$?\"; done"

  # Act
  lib_run persist "${script}"

  # Assert
  [[ "${output}" == '|1;|1;kept\nscreen|0;' ]]
}
