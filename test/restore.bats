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
  persist_teardown
}

synth_save() {
  local save_dir_out
  save_dir_out="$(save_dir)"
  mkdir -p "${save_dir_out}"
  : >"$(save_dir)/last.txt"
  local line
  for line in "$@"; do
    printf '%s\n' "${line}" >>"$(save_dir)/last.txt"
  done
}

pane_shows() {
  local screen
  screen=$(tmux capture-pane -p -t "$1")
  [[ "${screen}" == *"$2"* ]]
}

pane_runs() {
  local program
  program=$(tmux display-message -p -t "$1" '#{pane_current_command}')
  [[ "${program}" == "$2" ]]
}

T=$'\t'

slow_shell() {
  cat >"${BATS_TEST_TMPDIR}/slow.rc" <<'SLOW'
persist_slow_end=$(($(date +%s) + 2))
while [ "$(date +%s)" -lt "${persist_slow_end}" ]; do
  persist_slow=0
  while [ "${persist_slow}" -lt 20000 ]; do persist_slow=$((persist_slow + 1)); done
done
SLOW
  tmux set-option -g default-command "env PS1='$ ' ENV='${BATS_TEST_TMPDIR}/slow.rc' dash"
}

@test "restore - a file the bash version wrote restores windows, panes and paths with a space, a quote and a hash" {
  # Arrange
  mkdir -p "${WORK:?}/dir with 'quote' and #hash"
  local save_dir_out
  save_dir_out="$(save_dir)"
  old_save "${save_dir_out}"
  fresh_server

  # Act
  tool restore

  # Assert
  [[ "${status}" -eq 0 ]]
  local tmux_out_in
  tmux_out_in="$(tmux list-windows -t alpha -F '#{window_index}:#{window_name}')"
  local tmux_out
  tmux_out="$(tr '\n' ' ' <<<"${tmux_out_in}")"
  actual="${tmux_out}"
  [[ "${actual}" == "0:main 1:logs " ]]
  wait_for path_is alpha:1 "${WORK}/dir with 'quote' and #hash"
  wait_for path_is alpha:0 "${WORK}"
}

@test "restore - a file with no header from the first versions restores too" {
  # Arrange
  synth_save "window${T}solo${T}2${T}only${T}1${T}${T}0" "pane${T}solo${T}2${T}0${T}1${T}${WORK}${T}sh${T}${T}"
  fresh_server

  # Act
  tool restore

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(tmux list-windows -t solo -F '#{window_index}:#{window_name}')"
  [[ "${actual}" == "2:only" ]]
}

@test "restore - with nothing saved it says so in a tmux message and exits 0" {
  # Arrange
  local slot=none

  # Act
  tool restore "${slot}"

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == "" ]]
  said "persist-revamped: nothing saved to restore"
}

@test "restore - a restore that fails with a save present exits 1" {
  # Arrange
  local save_dir_out
  save_dir_out="$(save_dir)"
  old_save "${save_dir_out}"

  # Act
  TMPDIR="${BATS_TEST_TMPDIR}/missing" tool restore

  # Assert
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *"the restore failed"* ]]
}

@test "restore - a window whose index is taken goes to a free one" {
  # Arrange
  synth_save "window${T}test${T}0${T}saved${T}1${T}${T}0" "pane${T}test${T}0${T}0${T}1${T}${WORK}${T}sh${T}${T}"

  # Act
  tool restore

  # Assert
  [[ "${status}" -eq 0 ]]
  local tmux_out
  local tmux_out_in
  tmux_out_in="$(tmux list-windows -t test -F '#{window_index}')"
  tmux_out="$(tr '\n' ' ' <<<"${tmux_out_in}")"
  actual="${tmux_out}"
  [[ "${actual}" == "0 1 " ]]
  actual="$(tmux display-message -p -t test:1 '#{window_name}')"
  [[ "${actual}" == saved ]]
}

@test "restore - a session that exists gets a missing window at its saved index" {
  # Arrange
  synth_save "window${T}test${T}5${T}five${T}1${T}${T}0" "pane${T}test${T}5${T}0${T}1${T}${WORK}${T}sh${T}${T}"

  # Act
  tool restore

  # Assert
  local tmux_out
  local tmux_out_in
  tmux_out_in="$(tmux list-windows -t test -F '#{window_index}')"
  tmux_out="$(tr '\n' ' ' <<<"${tmux_out_in}")"
  actual="${tmux_out}"
  [[ "${actual}" == "0 5 " ]]
}

@test "restore - a new session whose first window has another index is moved to it" {
  # Arrange
  synth_save "window${T}fresh${T}4${T}four${T}1${T}${T}0" "pane${T}fresh${T}4${T}0${T}1${T}${WORK}${T}sh${T}${T}"

  # Act
  tool restore

  # Assert
  actual="$(tmux list-windows -t fresh -F '#{window_index}:#{window_name}')"
  [[ "${actual}" == "4:four" ]]
}

@test "restore - a second pane splits the window in its own directory" {
  # Arrange
  mkdir -p "${WORK}/second"
  synth_save "window${T}duo${T}0${T}two${T}1${T}${T}0" "pane${T}duo${T}0${T}0${T}0${T}${WORK}${T}sh${T}${T}" "pane${T}duo${T}0${T}1${T}1${T}${WORK}/second${T}sh${T}${T}"

  # Act
  tool restore

  # Assert
  wait_for path_is duo:0.0 "${WORK}"
  wait_for path_is duo:0.1 "${WORK}/second"
  actual="$(tmux display-message -p -t duo:0 '#{window_panes}')"
  [[ "${actual}" == 2 ]]
  actual="$(tmux display-message -p -t duo:0 '#{pane_index}')"
  [[ "${actual}" == 1 ]]
}

@test "restore - boot restores once, drops the placeholder window, and records the time" {
  # Arrange
  plain_server
  synth_save "window${T}test${T}0${T}saved${T}1${T}${T}0" "pane${T}test${T}0${T}0${T}1${T}${WORK}${T}sh${T}${T}"
  option restore_on_start on

  # Act
  tool boot

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(tmux list-windows -t test -F '#{window_name}')"
  [[ "${actual}" == "saved" ]]
  actual="$(held booted)"
  [[ "${actual}" == 1 ]]
  actual="$(held boot_ts)"
  [[ "${actual}" =~ ^[0-9]+$ ]]
}

@test "restore - boot does nothing a second time, when off, or while the halt file exists" {
  # Arrange
  plain_server
  local initial
  initial=$(tmux list-windows -t test -F '#{window_name}')
  synth_save "window${T}test${T}0${T}saved${T}1${T}${T}0" "pane${T}test${T}0${T}0${T}1${T}${WORK}${T}sh${T}${T}"
  tool boot
  local when_off
  when_off=$(tmux list-windows -t test -F '#{window_name}')
  option restore_on_start on
  tmux set-option -g @persist_revamped_booted 1
  tool boot
  local when_done
  when_done=$(tmux list-windows -t test -F '#{window_name}')
  tmux set-option -gu @persist_revamped_booted
  local save_dir_out
  save_dir_out="$(save_dir)"
  mkdir -p "${save_dir_out}"
  : >"$(save_dir)/no-restore"

  # Act
  tool boot

  # Assert
  [[ "${when_off}" == "${initial}" ]]
  [[ "${when_done}" == "${initial}" ]]
  actual="$(tmux list-windows -t test -F '#{window_name}')"
  [[ "${actual}" == "${initial}" ]]
  actual="$(held booted)"
  [[ "${actual}" == 1 ]]
}

@test "restore - the halt file option points at another file" {
  # Arrange
  plain_server
  synth_save "window${T}test${T}0${T}saved${T}1${T}${T}0" "pane${T}test${T}0${T}0${T}1${T}${WORK}${T}sh${T}${T}"
  option restore_on_start on
  option halt_file "${WORK}/halt"
  : >"${WORK}/halt"
  local initial
  initial=$(tmux list-windows -t test -F '#{window_name}')

  # Act
  tool boot

  # Assert
  actual="$(tmux list-windows -t test -F '#{window_name}')"
  [[ "${actual}" == "${initial}" ]]
}

@test "restore - merge restores one session only when no session of that name exists" {
  # Arrange
  synth_save "window${T}one${T}0${T}a${T}1${T}${T}0" "window${T}two${T}0${T}b${T}1${T}${T}0" "pane${T}one${T}0${T}0${T}1${T}${WORK}${T}sh${T}${T}" "pane${T}two${T}0${T}0${T}1${T}${WORK}${T}sh${T}${T}"

  # Act
  tool merge two

  # Assert
  [[ "${status}" -eq 0 ]]
  tmux has-session -t '=two'
  local sessions
  sessions="$(tmux list-sessions -F '#S')"
  actual="$(awk '/^one$/ { n++ } END { print n + 0 }' <<<"${sessions}")"
  [[ "${actual}" == 0 ]]
  tool merge two
  [[ "${status}" -eq 0 ]]
  local tmux_out
  local tmux_out_in
  tmux_out_in="$(tmux list-windows -t two)"
  local tmux_out_in_2
  tmux_out_in_2="$(wc -l <<<"${tmux_out_in}")"
  tmux_out="$(tr -d ' ' <<<"${tmux_out_in_2}")"
  actual="${tmux_out}"
  [[ "${actual}" == 1 ]]
}

@test "restore - merge without a session is a usage error" {
  # Arrange
  local command=merge

  # Act
  tool "${command}"

  # Assert
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == "persist-revamped: no session given. run 'persist-revamped help' for usage." ]]
}

@test "restore - a program on the replay list starts again with its full line when it is safe" {
  # Arrange
  persist_stand_in lazygit 'echo "lazygit stand-in: $*"'
  option processes lazygit
  synth_save "window${T}test${T}7${T}w${T}1${T}${T}0" "pane${T}test${T}7${T}0${T}1${T}${WORK}${T}lazygit${T}${T}lazygit -p ${WORK}"

  # Act
  tool restore

  # Assert
  wait_for pane_shows test:7 "lazygit stand-in: -p ${WORK}"
}

@test "restore - a line with a metacharacter replays as the bare program" {
  # Arrange
  persist_stand_in man 'echo "man stand-in: [$*]"'
  synth_save "window${T}test${T}7${T}w${T}1${T}${T}0" "pane${T}test${T}7${T}0${T}1${T}${WORK}${T}man${T}${T}man ls; echo bad"

  # Act
  tool restore

  # Assert
  wait_for pane_shows test:7 "man stand-in: []"
}

@test "restore - a viewer with an option that runs commands is typed at the prompt and not run" {
  # Arrange
  persist_stand_in vim 'echo "vim stand-in: $*"'
  synth_save "window${T}test${T}7${T}w${T}1${T}${T}0" "pane${T}test${T}7${T}0${T}1${T}${WORK}${T}vim${T}${T}vim -c x notes.txt"

  # Act
  tool restore

  # Assert
  wait_for pane_shows test:7 '$ vim -c x notes.txt'
  run tmux capture-pane -p -t test:7
  [[ "${output}" != *"vim stand-in"* ]]
}

@test "restore - a typed line waits for the prompt of a shell that is slow to start" {
  # Arrange
  persist_stand_in vim 'echo "vim stand-in: $*"'
  slow_shell
  synth_save "window${T}test${T}7${T}w${T}1${T}${T}0" "pane${T}test${T}7${T}0${T}1${T}${WORK}${T}vim${T}${T}vim -c x notes.txt"

  # Act
  tool restore

  # Assert
  wait_for pane_shows test:7 '$ vim -c x notes.txt'
}

@test "restore - a typed line after a repaint shows at the prompt under the saved screen" {
  # Arrange
  persist_stand_in vim 'echo "vim stand-in: $*"'
  persist_stand_in clear 'sleep 0.5; printf "\033[H\033[2J"'
  slow_shell
  synth_save "window${T}test${T}7${T}w${T}1${T}${T}0" "pane${T}test${T}7${T}0${T}1${T}${WORK}${T}vim${T}saved screen line${T}vim -c x notes.txt"

  # Act
  tool restore

  # Assert
  wait_for pane_shows test:7 '$ vim -c x notes.txt'
  pane_shows test:7 'saved screen line'
}

@test "restore - a program that is neither a viewer nor listed is typed at the prompt and not run" {
  # Arrange
  persist_stand_in rsync 'echo "rsync stand-in: $*"'
  synth_save "window${T}test${T}7${T}w${T}1${T}${T}0" "window${T}test${T}8${T}x${T}1${T}${T}0" "pane${T}test${T}7${T}0${T}1${T}${WORK}${T}rsync${T}${T}rsync -a src dst" "pane${T}test${T}8${T}0${T}1${T}${WORK}${T}rsync${T}${T}"

  # Act
  tool restore

  # Assert
  wait_for pane_shows test:7 '$ rsync -a src dst'
  wait_for pane_shows test:8 '$ rsync'
  run tmux capture-pane -p -t test:7
  [[ "${output}" != *"rsync stand-in"* ]]
}

@test "restore - ssh that only logs in starts again, and ssh with a remote command or no host is typed" {
  # Arrange
  persist_stand_in ssh 'echo "ssh stand-in: $*"'
  synth_save "window${T}test${T}7${T}w${T}1${T}${T}0" "window${T}test${T}8${T}x${T}1${T}${T}0" "window${T}test${T}9${T}y${T}1${T}${T}0" "pane${T}test${T}7${T}0${T}1${T}${WORK}${T}ssh${T}${T}ssh -p 2222 build-host" "pane${T}test${T}8${T}0${T}1${T}${WORK}${T}ssh${T}${T}ssh build-host uptime" "pane${T}test${T}9${T}0${T}1${T}${WORK}${T}ssh${T}${T}"

  # Act
  tool restore

  # Assert
  wait_for pane_shows test:7 "ssh stand-in: -p 2222 build-host"
  wait_for pane_shows test:8 '$ ssh build-host uptime'
  wait_for pane_shows test:9 '$ ssh'
  run tmux capture-pane -p -t test:8
  [[ "${output}" != *"ssh stand-in"* ]]
}

@test "restore - a viewer with a safe line starts again" {
  # Arrange
  persist_stand_in less 'echo "less stand-in: $*"'
  synth_save "window${T}test${T}7${T}w${T}1${T}${T}0" "pane${T}test${T}7${T}0${T}1${T}${WORK}${T}less${T}${T}less +F app.log"

  # Act
  tool restore

  # Assert
  wait_for pane_shows test:7 "less stand-in: +F app.log"
}

@test "restore - a pane capture is repainted before the program starts" {
  # Arrange
  synth_save "window${T}test${T}7${T}w${T}1${T}${T}0" "pane${T}test${T}7${T}0${T}1${T}${WORK}${T}sh${T}first line\\nsecond line${T}"

  # Act
  tool restore

  # Assert
  wait_for pane_shows test:7 "second line"
}

@test "restore - an AI tool resumes its session by id, and as a plain program when resume is off" {
  # Arrange
  persist_stand_in claude 'echo "claude stand-in: $*"'
  synth_save "window${T}test${T}7${T}w${T}1${T}${T}0" "window${T}test${T}8${T}x${T}1${T}${T}0" "pane${T}test${T}7${T}0${T}1${T}${WORK}${T}claude${T}${T}${T}abc-123" "pane${T}test${T}8${T}0${T}1${T}${WORK}${T}claude${T}${T}${T}"
  option ai_resume on

  # Act
  tool restore

  # Assert
  wait_for pane_shows test:7 "claude stand-in: --resume abc-123"
  wait_for pane_shows test:8 "claude stand-in: --continue"
}

@test "restore - an OpenCode title resumes the session the folder's list names, and a saved model rides on the Claude line" {
  # Arrange
  persist_stand_in opencode 'if [ "$*" = "session list --format json" ]; then printf "%s\n" "[" "  {" "    \"id\": \"ses_0a1b\"," "    \"title\": \"Fix the login bug\"" "  }" "]"; else echo "opencode stand-in: $*"; fi'
  persist_stand_in claude 'echo "claude stand-in: $*"'
  synth_save "window${T}test${T}7${T}w${T}1${T}${T}0" "window${T}test${T}8${T}x${T}1${T}${T}0" "pane${T}test${T}7${T}0${T}1${T}${WORK}${T}opencode${T}${T}${T}OC | Fix the login bug" "pane${T}test${T}8${T}0${T}1${T}${WORK}${T}claude${T}${T}claude --model opus${T}abc-123"
  option ai_resume on

  # Act
  tool restore

  # Assert
  wait_for pane_shows test:7 "opencode stand-in: --session ses_0a1b"
  wait_for pane_shows test:8 "claude stand-in: --resume abc-123 --model opus"
}

@test "restore - with resume off an AI tool on the replay list starts with no arguments" {
  # Arrange
  persist_stand_in claude 'echo "claude stand-in: [$*]"'
  synth_save "window${T}test${T}7${T}w${T}1${T}${T}0" "pane${T}test${T}7${T}0${T}1${T}${WORK}${T}claude${T}${T}${T}abc-123"
  option ai_resume off

  # Act
  tool restore

  # Assert
  wait_for pane_shows test:7 "claude stand-in: []"
}

@test "restore - vim sessions reopen with a session file in the pane directory" {
  # Arrange
  persist_stand_in vim 'echo "vim stand-in: $*"'
  mkdir -p "${WORK}/proj"
  : >"${WORK}/proj/Session.vim"
  option vim_sessions on
  synth_save "window${T}test${T}7${T}w${T}1${T}${T}0" "pane${T}test${T}7${T}0${T}1${T}${WORK}/proj${T}vim${T}${T}vim a.txt"

  # Act
  tool restore

  # Assert
  wait_for pane_shows test:7 "vim stand-in: -S"
}

@test "restore - the saved home is rewritten to this one when asked" {
  # Arrange
  mkdir -p "${HOME}/proj"
  synth_save "window${T}test${T}7${T}w${T}1${T}${T}0" "pane${T}test${T}7${T}0${T}1${T}/home/old/proj${T}sh${T}${T}" "header${T}1${T}/home/old${T}1700000000"
  option rewrite_home on

  # Act
  tool restore

  # Assert
  actual_2="$(cd "${HOME}/proj" && pwd -P)"
  wait_for path_is test:7 "${actual_2}"
}

@test "restore - hooks run around a restore" {
  # Arrange
  synth_save "window${T}test${T}7${T}w${T}1${T}${T}0" "pane${T}test${T}7${T}0${T}1${T}${WORK}${T}sh${T}${T}"
  option pre_restore_hook "printf pre >>'${BATS_TEST_TMPDIR}/hooks'"
  option post_restore_hook "printf post >>'${BATS_TEST_TMPDIR}/hooks'"

  # Act
  tool restore

  # Assert
  actual="$(cat "${BATS_TEST_TMPDIR}/hooks")"
  [[ "${actual}" == prepost ]]
}

@test "restore - a zoomed window comes back zoomed" {
  # Arrange
  synth_save "window${T}zoomy${T}0${T}z${T}1${T}${T}1" "pane${T}zoomy${T}0${T}0${T}0${T}${WORK}${T}sh${T}${T}" "pane${T}zoomy${T}0${T}1${T}1${T}${WORK}${T}sh${T}${T}"

  # Act
  tool restore

  # Assert
  actual="$(tmux display-message -p -t zoomy:0 '#{window_zoomed_flag}')"
  [[ "${actual}" == 1 ]]
}

@test "restore - doctor says the halt file stops the restore on start" {
  # Arrange
  option halt_file "${WORK}/halt"
  : >"${WORK}/halt"

  # Act
  tool doctor

  # Assert
  [[ "${output}" =~ restore\ +warn\ +halted\ by\ ${WORK}/halt ]]
}

@test "restore - boot drops a placeholder no saved window replaced and leaves a session it did not restore" {
  # Arrange
  plain_server
  tmux new-session -d -s spare
  synth_save "window${T}test${T}3${T}saved${T}1${T}${T}0" "pane${T}test${T}3${T}0${T}1${T}${WORK}${T}sh${T}${T}"
  option restore_on_start on

  # Act
  tool boot

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(tmux list-windows -t test -F '#{window_index}:#{window_name}')"
  [[ "${actual}" == "3:saved" ]]
  tmux has-session -t spare
}

@test "restore - boot keeps a lone window that runs a program and restores the saved windows beside it" {
  # Arrange
  plain_server
  copy_binary napper
  tmux send-keys -t test:0 "'${STUBS}/napper' 60" Enter
  wait_for pane_runs test:0 napper
  local window
  window="$(tmux display-message -p -t test:0 '#{window_id}')"
  synth_save "window${T}test${T}0${T}saved${T}1${T}${T}0" "pane${T}test${T}0${T}0${T}1${T}${WORK}${T}sh${T}${T}"
  option restore_on_start on

  # Act
  tool boot

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(tmux display-message -p -t "${window}" '#{pane_current_command}')"
  [[ "${actual}" == napper ]]
  actual="$(tmux list-windows -t test -F '#{window_name}')"
  [[ $'\n'"${actual}"$'\n' == *$'\nsaved\n'* ]]
}

@test "restore - boot drops a placeholder running a known shell that is not the default one" {
  # Arrange
  plain_server
  local dash_path
  dash_path="$(type -P dash)"
  tmux set-option -g default-shell "${dash_path}"
  synth_save "window${T}test${T}3${T}saved${T}1${T}${T}0"
  option restore_on_start on

  # Act
  tool boot

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(tmux list-windows -t test -F '#{window_index}:#{window_name}')"
  [[ "${actual}" == "3:saved" ]]
}

@test "restore - boot drops a placeholder running a default shell the plugin does not know" {
  # Arrange
  plain_server
  local dash_path
  dash_path="$(type -P dash)"
  cp -f "${dash_path}" "${STUBS}/oddshell"
  resign_copy "${STUBS}/oddshell"
  tmux set-option -g default-shell "${STUBS}/oddshell"
  tmux new-window -d -t test:1
  tmux kill-window -t test:0
  wait_for pane_runs test:1 oddshell
  synth_save "window${T}test${T}3${T}saved${T}1${T}${T}0"
  option restore_on_start on

  # Act
  tool boot

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(tmux list-windows -t test -F '#{window_index}:#{window_name}')"
  [[ "${actual}" == "3:saved" ]]
}

@test "restore - boot drops the numbered session tmux opened and moves its client to the restored session" {
  # Arrange
  plain_server
  tmux new-session -d -s 0
  attach_client 0
  synth_save "window${T}work${T}1${T}saved${T}1${T}${T}0" "pane${T}work${T}1${T}0${T}1${T}${WORK}${T}sh${T}${T}"
  option restore_on_start on

  # Act
  tool boot

  # Assert
  [[ "${status}" -eq 0 ]]
  run ! tmux has-session -t =0
  actual="$(tmux list-clients -F '#{client_session}')"
  [[ "${actual}" == work ]]
  tmux has-session -t =test
}

@test "restore - boot keeps a numbered session that gained a window before the restore ended" {
  # Arrange
  plain_server
  tmux new-session -d -s 0
  option pre_restore_hook "'${TMUX_TEST_BIN}' -S '${TMUX_SOCKET}' new-window -d -t =0:"
  synth_save "window${T}work${T}1${T}saved${T}1${T}${T}0" "pane${T}work${T}1${T}0${T}1${T}${WORK}${T}sh${T}${T}"
  option restore_on_start on

  # Act
  tool boot

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(tmux display-message -p -t =0: '#{session_windows}')"
  [[ "${actual}" == 2 ]]
}

@test "restore - a line that holds a newline replays as the bare program" {
  # Arrange
  persist_stand_in lazygit 'echo "lazygit stand-in: [$*]"'
  option processes lazygit
  synth_save "window${T}test${T}7${T}w${T}1${T}${T}0" "pane${T}test${T}7${T}0${T}1${T}${WORK}${T}lazygit${T}${T}lazygit -p one\\ntwo"

  # Act
  tool restore

  # Assert
  wait_for pane_shows test:7 "lazygit stand-in: []"
}

@test "restore - a pane whose shell never starts gets no program typed into it" {
  # Arrange
  persist_stand_in lazygit 'echo "lazygit stand-in"'
  option processes lazygit
  printf '#!/usr/bin/awk -f\nBEGIN { while ((getline line) > 0) seen++ }\n' >"${WORK}/no-shell"
  chmod +x "${WORK}/no-shell"
  tmux set-option -g default-shell "${WORK}/no-shell"
  tmux set-option -g default-command ""
  synth_save "window${T}test${T}7${T}w${T}1${T}${T}0" "pane${T}test${T}7${T}0${T}1${T}${WORK}${T}lazygit${T}${T}lazygit"

  # Act
  tool restore

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(tmux display-message -p -t test:7 '#{pane_current_command}')"
  [[ "${actual}" == *awk* ]]
  run ! pane_shows test:7 lazygit
}

resurrect_save() {
  local layout
  layout=$(tmux display-message -p -t test:0 '#{window_layout}')
  mkdir -p "$(dirname "$1")" "${WORK}/my dir"
  {
    printf 'pane\twork\t1\t1\t:*\t0\tlogs\t:%s/my\\ dir\t1\tbash\t:\n' "${WORK}"
    printf 'pane\tdocs\t2\t1\t:*\t0\tdocs\t:%s\t1\tbash\t:\n' "${WORK}"
    printf 'window\twork\t1\t:logs\t1\t:*Z\t%s\t:\n' "${layout}"
    printf 'window\tdocs\t2\t:read\\me\t1\t:*\t%s\t:\n' "${layout}"
    printf 'state\twork\tdocs\n'
  } >"$1"
}

@test "restore - import turns a tmux-resurrect save into the slot resurrect" {
  # Arrange
  resurrect_save "${WORK}/resurrect.txt"

  # Act
  tool import "${WORK}/resurrect.txt"

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == "Imported. 2 sessions are in the slot resurrect. Restore with: persist-revamped restore resurrect" ]]
  local slot
  slot="$(save_dir)/slots/resurrect.txt"
  actual="$(awk -F '\t' '$1 != "header" { print $1 ":" $2 ":" $3 ":" $4 ":" $5 ":" $6 }' "${slot}")"
  [[ "${actual}" == "pane:work:1:0:1:${WORK}/my dir"$'\n'"pane:docs:2:0:1:${WORK}"$'\n'"window:work:1:logs:1:"*$'\n'"window:docs:2:read\\\\me:1:"* ]]
  run awk -F '\t' '$1 == "window" { print $7 }' "${slot}"
  [[ "${output}" == "1"$'\n'"0" ]]
}

@test "restore - an imported slot restores the windows in their folders" {
  # Arrange
  resurrect_save "${WORK}/resurrect.txt"
  tool import "${WORK}/resurrect.txt"

  # Act
  tool restore resurrect

  # Assert
  [[ "${status}" -eq 0 ]]
  actual="$(tmux display-message -p -t work:1 '#{window_name}')"
  [[ "${actual}" == logs ]]
  wait_for path_is work:1 "${WORK}/my dir"
}

@test "restore - import reads tmux-resurrect's last file from its own folder by default" {
  # Arrange
  resurrect_save "${HOME}/.tmux/resurrect/last"
  grep -v docs "${HOME}/.tmux/resurrect/last" >"${WORK}/one" && mv "${WORK}/one" "${HOME}/.tmux/resurrect/last"

  # Act
  tool import

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${output}" == "Imported. 1 session is in the slot resurrect. Restore with: persist-revamped restore resurrect" ]]
}

@test "restore - import names a missing file and refuses one with no window" {
  # Arrange
  export XDG_DATA_HOME="${WORK}/data"
  tool import
  local missing="${output}"
  printf 'state\twork\tdocs\n' >"${WORK}/empty.txt"

  # Act
  tool import "${WORK}/empty.txt"

  # Assert
  [[ "${missing}" == "persist-revamped: no tmux-resurrect save at ${WORK}/data/tmux/resurrect/last. run 'persist-revamped help' for usage." ]]
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == "persist-revamped: ${WORK}/empty.txt holds no window, so it is not a tmux-resurrect save. run 'persist-revamped help' for usage." ]]
  local slots
  slots="$(save_dir)/slots"
  run find "${slots}" -name '.import.*'
  [[ -z "${output}" ]]
}
