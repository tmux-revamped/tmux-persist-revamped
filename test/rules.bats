#!/usr/bin/env bats

# shellcheck source=test/helpers.bash
source "${BATS_TEST_DIRNAME:-.}/helpers.bash"
# shellcheck source=test/persist_helpers.bash
source "${BATS_TEST_DIRNAME:-.}/persist_helpers.bash"

setup() {
  harness_setup
  persist_rm_stand_in
}

@test "rules - escape doubles a backslash and writes a tab and a newline as letters" {
  # Arrange
  local script="persist_escape \"\$(printf \"a\\\\\\\\b\\tc\\nd\")\""

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == 'a\\b\tc\nd' ]]
}

@test "rules - unescape reverses escape and keeps an unknown escape and a trailing backslash" {
  # Arrange
  local script='persist_unescape "a\\\\b\\tc\\nd\\x\\"'

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${lines[0]}" == 'a\b'$'\t''c' ]]
  [[ "${lines[1]}" == $'d\\x\\' ]]
}

@test "rules - a field with nothing to escape comes back as it is without a process" {
  # Arrange
  local script="persist_field \"plain text\"; printf \"%s\" \"\${PERSIST_REVAMPED_OUT}\"; persist_text \"plain\"; printf \"|%s\" \"\${PERSIST_REVAMPED_OUT}\""

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == "plain text|plain" ]]
}

@test "rules - join writes escaped fields separated by tabs and an empty list writes an empty line" {
  # Arrange
  local script='persist_join pane "a b" "" "x\y"; persist_join'

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${lines[0]}" == 'pane'$'\t''a b'$'\t'$'\t''x\\y' ]]
  [[ "${lines[1]}" == "" ]]
}

@test "rules - strip blanks removes the trailing blank lines of a capture" {
  # Arrange
  local script="persist_strip_blanks \"\$(printf \"one\\n\\ntwo\\n  \\n\\n\")\""

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == $'one\n\ntwo' ]]
}

@test "rules - match takes globs from a list and refuses an empty command" {
  # Arrange
  local script='persist_match vim "vi vim"; printf "%s" "$?"; persist_match nvim-qt "nv*"; printf "%s" "$?"; persist_match less "vi vim"; printf "%s" "$?"; persist_match "" "vi"; printf "%s" "$?"'

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == "0011" ]]
}

@test "rules - glob takes stars, single characters, classes, ranges, negation and escapes" {
  # Arrange
  local -a pairs=('nvim-qt|nv*' 'vim|v?m' 'vm|v?m' 'vim|v[aeiou]m' 'vxm|v[aeiou]m' 'vxm|v[!aeiou]m' 'vim|v[!aeiou]m' 'v5m|v[0-9]m' 'vam|v[0-9]m' 'axxbyyc|a*b*c' 'axxbyy|a*b*c' 'a*b|a\*b' 'axb|a\*b' '[x|[x' 'v]m|v[]a]m' 'abc|*' 'ab|a**b')
  local script="" pair
  for pair in "${pairs[@]}"; do
    script+="persist_glob '${pair%%|*}' '${pair#*|}' && printf y || printf n; "
  done

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == "yynynynynynynyyyy" ]]
}

@test "rules - replay safe refuses metacharacters, quotes and a newline" {
  # Arrange
  local script="for text in \"vim a.txt\" \"vim a;b\" \"vim \\\$HOME\" \"vim '"'x'"'\" \"vim a|b\"; do persist_replay_safe \"\${text}\" && printf y || printf n; done"

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == ynnnn ]]
}

@test "rules - replay prints the full line when it is safe and the bare program otherwise" {
  # Arrange
  local script='persist_replay vim "vim a.txt"; printf "|"; persist_replay vim "vim a;b"; printf "|"; persist_replay vim ""'

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == "vim a.txt|vim|vim" ]]
}

@test "rules - shells, editors, runtimes, names, labels, ids and numbers are told apart" {
  # Arrange
  local script='persist_is_shell -zsh && printf a; persist_is_shell vim || printf b; persist_is_editor nvim && printf c; persist_is_editor emacs || printf d; persist_is_runtime python3.12 && printf e; persist_is_runtime ruby || printf f; persist_is_name work-1.x && printf g; persist_is_name ../x || printf h; persist_is_name .x || printf i; persist_is_label tmux-persist && printf j; persist_is_label 1x || printf k; persist_is_id abc-12 && printf l; persist_is_id "a b" || printf m; persist_is_number 12 && printf n; persist_is_number "" || printf o'

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == abcdefghijklmno ]]
}

@test "rules - an AI tool is known by its name or by the script a runtime runs" {
  # Arrange
  local script='persist_ai_tool claude; printf "|"; persist_ai_tool node "node /usr/lib/codex/bin/codex.js --x"; printf "|"; persist_ai_tool node "node --inspect /opt/bin/aider"; printf "|"; persist_ai_tool node "node"; printf "%s" "$?"; persist_ai_tool vim; printf "%s" "$?"'

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == "claude||aider|11" ]]
}

@test "rules - the Claude session id is read from the sessions folder and an unknown tool has none" {
  # Arrange
  mkdir -p "${BATS_TEST_TMPDIR}/claude/sessions"
  printf '{"pid": 7, "sessionId": "1a2b-3c4d"}\n' >"${BATS_TEST_TMPDIR}/claude/sessions/7.json"
  local script='export CLAUDE_CONFIG_DIR="'"${BATS_TEST_TMPDIR}"'/claude"; persist_ai_id claude 7; printf "|"; persist_ai_id claude 8; printf "|"; persist_ai_id claude ""; printf "|"; persist_ai_id codex 7'

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == $'1a2b-3c4d\n|||' ]]
}

@test "rules - resume commands use the id when the tool accepts one, and the latest session or the Codex picker otherwise" {
  # Arrange
  local script="for tool in claude codex opencode copilot crush gemini qwen amp aider other; do persist_ai_resume \"\${tool}\" abc-1; printf \"|\"; done; persist_ai_resume claude \"\"; printf \"|\"; persist_ai_resume claude \"bad id\"; printf \"|\"; persist_ai_resume codex \"\""

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == 'claude --resume abc-1|codex resume abc-1|opencode --session abc-1|copilot --resume=abc-1|crush --session abc-1|gemini --resume latest|qwen --continue|amp last|aider --restore-chat-history|other|claude --continue|claude --continue|codex resume' ]]
}

@test "rules - an OpenCode id with an underscore resumes by id" {
  # Arrange
  local script='persist_ai_resume opencode ses_0a1B2c; printf "|"; persist_ai_resume opencode "ses 0a"'

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == 'opencode --session ses_0a1B2c|opencode --continue' ]]
}

@test "rules - a model chosen on the saved line rides on the resume line and an unsafe value is dropped" {
  # Arrange
  local script='persist_ai_resume claude abc-1 "" "claude --model opus --verbose"; printf "|"; persist_ai_resume codex "" "" "codex -m gpt-5.1-codex --profile=work -p"; printf "|"; persist_ai_resume codex abc-2 "" "codex --model=gpt;reboot resume"; printf "|"; persist_ai_resume opencode "" "" "opencode --model big"; printf "|"; persist_ai_resume claude abc-3 "" "claude --model .hidden"'

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == "claude --resume abc-1 --model 'opus'|codex resume -m 'gpt-5.1-codex' --profile 'work'|codex resume abc-2|opencode --continue|claude --resume abc-3" ]]
}

@test "rules - an OpenCode pane title is kept as the key of its session and any other title is not" {
  # Arrange
  local script='persist_ai_id opencode 7 "OC | Fix the login bug"; printf "|"; persist_ai_id opencode 7 "OpenCode"; printf "|"; persist_ai_id opencode 7 "OC | "'

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == 'OC | Fix the login bug||' ]]
}

@test "rules - an OpenCode title finds the newest session with that title, asking OpenCode once per folder" {
  # Arrange
  local folder="${BATS_TEST_TMPDIR}/project one"
  mkdir -p "${folder}"
  cat >"${BATS_TEST_TMPDIR}/sessions.json" <<'JSON'
[
  {
    "id": "ses_new",
    "title": "Fix the \"login\" bug",
    "updated": 2
  },
  {
    "id": "ses_old",
    "title": "Fix the \"login\" bug"
  },
  {
    "id": "ses_long",
    "title": "Rewrite the parser so nested quotes survive a round trip"
  }
]
JSON
  persist_stand_in opencode "printf 'call\n' >>'${BATS_TEST_TMPDIR}/calls'; [ \"\$*\" = 'session list --format json' ] || exit 1; [ \"\${PWD##*/}\" = 'project one' ] || exit 1; cat '${BATS_TEST_TMPDIR}/sessions.json'"
  local cut
  cut="OC | Rewrite the parser so nested quot$(printf '%b' '\0342\0200\0246')"
  local script="PERSIST_REVAMPED_R_AI=on
for key in 'OC | Fix the \"login\" bug' '${cut}' 'OC | Something else' 'ses_kept'; do
  persist_ai_key opencode \"\${key}\" '${folder}'
  printf '%s|' \"\${PERSIST_REVAMPED_V_KEY}\"
done
persist_ai_key opencode 'OC | Fix the \"login\" bug' '${BATS_TEST_TMPDIR}/gone'
printf '%s|' \"\${PERSIST_REVAMPED_V_KEY}\"
PERSIST_REVAMPED_R_AI=off
persist_ai_key opencode 'OC | Fix the \"login\" bug' '${folder}'
printf '%s' \"\${PERSIST_REVAMPED_V_KEY}\""

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == 'ses_new|ses_long||ses_kept||OC | Fix the "login" bug' ]]
  local calls
  calls="$(cat "${BATS_TEST_TMPDIR}/calls")"
  [[ "${calls}" == "call" ]]
}

@test "rules - an OpenCode lookup that outlasts its limit is stopped and later OpenCode panes skip the lookup" {
  # Arrange
  mkdir -p "${BATS_TEST_TMPDIR}/one" "${BATS_TEST_TMPDIR}/two"
  STUBS="${BATS_TEST_TMPDIR}/stubs"
  mkdir -p "${STUBS}"
  copy_binary napper
  persist_stand_in opencode "printf 'call\n' >>'${BATS_TEST_TMPDIR}/calls'; exec napper 31"
  local script="PERSIST_REVAMPED_R_AI=on
persist_ai_key opencode 'OC | First' '${BATS_TEST_TMPDIR}/one'
printf '%s|' \"\${PERSIST_REVAMPED_V_KEY}\"
persist_ai_key opencode 'OC | Second' '${BATS_TEST_TMPDIR}/two'
printf '%s' \"\${PERSIST_REVAMPED_V_KEY}\""

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == '|' ]]
  local calls
  calls="$(cat "${BATS_TEST_TMPDIR}/calls")"
  [[ "${calls}" == "call" ]]
  run napping
  [[ "${output}" == "" ]]
}

@test "rules - the family of a process is the process and every descendant" {
  # Arrange
  local script="persist_family 10 \"\$(printf '%s\n' '1 0 init' '10 1 node' '11 10 codex' '12 11 helper' '13 1 other' '14 13 deeper')\""

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == '10 11 12' ]]
}

@test "rules - the Codex session id is the rollout file a child of the program holds open" {
  # Arrange
  local sessions="${BATS_TEST_TMPDIR}/codex home/sessions/2026/12/16"
  mkdir -p "${sessions}"
  local rollout="${sessions}/rollout-2026-12-16T10-00-00-0199a213-81c0-7800-8aa1-bbab2a035a53.jsonl"
  : >"${rollout}"
  STUBS="${BATS_TEST_TMPDIR}/stubs"
  mkdir -p "${STUBS}"
  copy_binary napper
  sh -c 'napper 300 3>>"$1" & printf "%s" "$!" >"$2"; wait' sh "${rollout}" "${BATS_TEST_TMPDIR}/child" &
  local parent=$!
  wait_for runs_as "${BATS_TEST_TMPDIR}/child" napper
  local script="persist_codex_id ${parent} \"\$(persist_forest)\"; printf '|'; persist_codex_id 1 '1 0 init'"

  # Act
  lib_run persist "${script}"

  # Assert
  local child
  child="$(cat "${BATS_TEST_TMPDIR}/child")"
  kill "${child}"
  wait "${parent}" || :
  [[ "${output}" == $'0199a213-81c0-7800-8aa1-bbab2a035a53\n|' ]]
}

@test "rules - the Codex session id comes from the fd links of a proc folder, read in one stat call" {
  # Arrange
  local rollout="${BATS_TEST_TMPDIR}/home/.codex/sessions/2026/12/16/rollout-2026-12-16T10-00-00-0199a213-81c0-7800-8aa1-bbab2a035a53.jsonl"
  local proc="${BATS_TEST_TMPDIR}/proc"
  mkdir -p "${rollout%/*}" "${proc}/self/fd" "${proc}/111/fd" "${proc}/112/fd"
  : >"${rollout}"
  ln -s "${rollout}" "${proc}/112/fd/3"
  ln -s /dev/null "${proc}/111/fd/0"
  local body
  body="$(
    cat <<'STAT'
[ "$1 $2" = "-c %N" ] || exit 2
shift 2
printf '%s\n' "$*" >>"${0%/*}/stat.calls"
for link in "$@"; do printf "'%s' -> '%s'\n" "${link}" "$(readlink "${link}")"; done
STAT
  )"
  persist_stand_in stat "${body}"
  local script="PERSIST_REVAMPED_PROC='${proc}'; persist_codex_id 111 \"\$(printf '%s\n' '111 1 codex' '112 111 helper')\""

  # Act
  lib_run persist "${script}"

  # Assert
  [[ "${output}" == '0199a213-81c0-7800-8aa1-bbab2a035a53' ]]
  local calls
  calls="$(cat "${BATS_TEST_TMPDIR}/stubs/stat.calls")"
  [[ "${calls}" == "${proc}/111/fd/0 ${proc}/112/fd/3" ]]
}

@test "rules - without a proc folder the Codex session id comes from one lsof call over the whole family" {
  # Arrange
  local body
  body="$(
    cat <<'LSOF'
[ "$*" = "-a -p 111,112 -Fn" ] || exit 1
printf '%s\n' p112 f3 n/home/user/.codex/sessions/2026/12/16/rollout-2026-12-16T10-00-00-0199a213-81c0-7800-8aa1-bbab2a035a53.jsonl
LSOF
  )"
  persist_stand_in lsof "${body}"
  local script="PERSIST_REVAMPED_PROC='${BATS_TEST_TMPDIR}/none'; persist_codex_id 111 \"\$(printf '%s\n' '111 1 codex' '112 111 helper')\""

  # Act
  lib_run persist "${script}"

  # Assert
  [[ "${output}" == '0199a213-81c0-7800-8aa1-bbab2a035a53' ]]
}

@test "rules - rewrite path moves the old home to the new one and leaves other paths alone" {
  # Arrange
  local script='persist_rewrite_path /home/old/src /home/old /Users/new; printf "|"; persist_rewrite_path /home/old /home/old /Users/new; printf "|"; persist_rewrite_path /opt/x /home/old /Users/new; printf "|"; persist_rewrite_path /home/old/a "" /Users/new; printf "|"; persist_rewrite_path /home/old/a /home/old /home/old'

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == "/Users/new/src|/Users/new|/opt/x|/home/old/a|/home/old/a" ]]
}

@test "rules - expand path takes a tilde, HOME and HOSTNAME" {
  # Arrange
  local script="persist_expand_path \"~\" /h box; printf \"|\"; persist_expand_path \"~/a/\\\$HOSTNAME\" /h box; printf \"|\"; persist_expand_path \"\\\$HOME/b\" /h box; printf \"|\"; persist_expand_path /plain /h box"

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == "/h|/h/a/box|/h/b|/plain" ]]
}

@test "rules - double, quote and hash free write each form tmux and sh need" {
  # Arrange
  local script="persist_double \"a#b##c\"; printf \"%s|\" \"\${PERSIST_REVAMPED_OUT}\"; persist_quote \"it's\"; printf \"%s|\" \"\${PERSIST_REVAMPED_OUT}\"; persist_hash_free \"a#b\"; printf \"%s\" \"\${PERSIST_REVAMPED_OUT}\""

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == "a##b####c|'it'\\''s'|'a'\"\$(printf '%b' '\\0043')\"'b'" ]]
}

@test "rules - the child of a pane is the one that matches the program or else the newest" {
  # Arrange
  local forest=$'  10     1 /bin/zsh\n  20    10 /usr/bin/sleep 5\n  30    10 /usr/local/bin/vim a.txt\n  25    11 other'
  local script='forest="'"${forest}\"; persist_child \"\${forest}\" 10 vim; printf \"|\"; persist_child \"\${forest}\" 10 \"\"; printf \"|\"; persist_child \"\${forest}\" 10 emacs; printf \"|\"; persist_child \"\${forest}\" 99 \"\""

  # Act
  lib_run persist "${script}"

  # Assert
  [[ "${output}" == $'30\t/usr/local/bin/vim a.txt|30\t/usr/local/bin/vim a.txt||' ]]
}

@test "rules - a program under a wrapper shell of the pane is still its child" {
  # Arrange
  local forest=$'  10     1 sh -c env PS1=x sh\n  11    10 sh\n  12    11 /usr/local/bin/vim a.txt\n  40    39 vim other.txt'
  local script='forest="'"${forest}\"; persist_child \"\${forest}\" 10 vim; printf \"|\"; persist_child \"\${forest}\" 10 \"\""

  # Act
  lib_run persist "${script}"

  # Assert
  [[ "${output}" == $'12\t/usr/local/bin/vim a.txt|12\t/usr/local/bin/vim a.txt' ]]
}

@test "rules - the redact list adds the extra entries to the defaults" {
  # Arrange
  local persist_revamped_redact="mysql"
  local script="persist_sensitive; printf \"%s\" \"\${PERSIST_REVAMPED_OUT}\""

  # Act
  PERSIST_REVAMPED_REDACT="${persist_revamped_redact}" lib_run persist "${script}"

  # Assert
  [[ "${output}" == "ssh sudo su vault gpg pass op ssh-add openssl mysql" ]]
}

@test "rules - a viewer starts again only without an option that runs commands or writes files" {
  # Arrange
  local line
  local -a lines=(
    "vim" "vim -R notes.txt" "vim +10 notes.txt" "vim +/needle notes.txt" "vim +" "vim -- -c"
    "vim -c x notes.txt" "vim -S s.vim" "vim --cmd x" "vim +x notes.txt" "vim +/a/b notes.txt"
    "less +F app.log" "less +G app.log" "less -o out app.log" "less --log-file=x app.log"
    "man -P cat ls" "man ls" "emacs -nw notes.txt" "emacs --eval x" "emacs -batch"
    "weechat -r x" "mutt -e x" "tail -f app.log" "vim +/a|b notes.txt" "ssh host" "make test"
    "vim --noplugin notes.txt"
  )

  local script="while IFS= read -r line; do if persist_args_safe \"\${line%% *}\" \"\${line}\"; then printf 'run '; else printf 'type '; fi; done <<EOF"
  for line in "${lines[@]}"; do
    script+=$'\n'"${line}"
  done
  script+=$'\nEOF'

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == "run run run run run run type type type type type run run type type type run run type type type type run run run type run " ]]
}

@test "rules - ssh and mosh start again only when the line logs in to one host" {
  # Arrange
  local line
  local -a lines=(
    "ssh build-host" "ssh -p 2222 deploy@build-host" "ssh -p2222 build-host" "ssh -tA build-host" "ssh -L 8080:localhost:80 build-host"
    "ssh build-host uptime" "ssh -o ProxyCommand=x build-host" "ssh -F cfg build-host" "ssh -p" "ssh" "ssh -- build-host"
    "mosh build-host" "mosh --predict=always build-host" "mosh -p 60001 build-host" "mosh build-host -- htop" "mosh --ssh=x build-host" "watch date"
  )

  local script="while IFS= read -r line; do if persist_args_safe \"\${line%% *}\" \"\${line}\"; then printf 'run '; else printf 'type '; fi; done <<EOF"
  for line in "${lines[@]}"; do
    script+=$'\n'"${line}"
  done
  script+=$'\nEOF'

  # Act
  lib_run rules "${script}"

  # Assert
  [[ "${output}" == "run run run run run type type type type type type run run run type type type " ]]
}

@test "rules - an option reads the environment first, then tmux, then the default, and nothing means the default" {
  # Arrange
  local persist_revamped_backups=9
  local script="persist_opt backups; printf \"%s|\" \"\${PERSIST_REVAMPED_OUT}\"; unset PERSIST_REVAMPED_BACKUPS; persist_opt backups; printf \"%s|\" \"\${PERSIST_REVAMPED_OUT}\"; PERSIST_REVAMPED_BACKUPS=\"\"; persist_opt backups; printf \"%s\" \"[\${PERSIST_REVAMPED_OUT}]\""

  # Act
  PERSIST_REVAMPED_BACKUPS="${persist_revamped_backups}" lib_run persist "${script}"

  # Assert
  [[ "${output}" == "9|5|[]" ]]
}

@test "rules - the state readers fall back to their number when tmux holds a word" {
  # Arrange
  local script="persist_state @persist_revamped_last_ts 0; printf \"%s|\" \"\${PERSIST_REVAMPED_OUT}\"; persist_positive 3 && printf y; persist_positive 0 || printf n; persist_positive x || printf n"

  # Act
  lib_run persist "${script}"

  # Assert
  [[ "${output}" == "0|ynn" ]]
}

@test "rules - a tool a runtime runs is saved under its own name when that name is a command" {
  # Arrange
  persist_stand_in tldr 'exit 0'
  local script="persist_runtime_tool node 'node /opt/lib/tldr/bin/tldr tar'; printf '|'; persist_runtime_tool node 'node /srv/app/server.js'; printf '%s|' \"\$?\"; persist_runtime_tool vim 'vim tldr'; printf '%s|' \"\$?\"; persist_pane_program '100 1 node /opt/lib/tldr/bin/tldr tar' 1 node off off; printf '%s' \"\${PERSIST_REVAMPED_PANE_CMD}\""

  # Act
  PATH="${BATS_TEST_TMPDIR}/stubs:${PATH}" lib_run persist "${script}"

  # Assert
  [[ "${output}" == "tldr|1|1|tldr" ]]
}
