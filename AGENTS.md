# tmux-persist-revamped

Guidance for anyone, human or agent, changing tmux-persist-revamped. What it is and how to use it lives in [README.md](README.md).

[FAMILY.md](FAMILY.md) holds everything this plugin shares with the rest of the tmux-revamped family, and it is the same in every member. This file holds only what is exclusive to tmux-persist-revamped, under the same headings as the agent guide of every member. Read both before changing anything; a rule that would serve the other members goes into [`FAMILY.md`](FAMILY.md) instead of here.

## Layout

| Path | Holds |
| :----- | :------ |
| [`persist-revamped.tmux`](persist-revamped.tmux) | The entry point TPM runs: it runs `bin/persist-revamped apply` |
| [`bin/persist-revamped`](bin/persist-revamped) | The command: `apply`, `save`, `restore`, `merge`, `slots`, `pick`, `history`, `rewind`, `import`, `closed`, `reopen`, `preview`, `verify`, `auto`, `event`, `daemon`, `boot`, `boot-install`, `boot-uninstall`, `boot-sync`, `doctor`, `version`, `help` and the menu. `auto`, `event` and `daemon` load no interface module |
| [`lib/persist.sh`](lib/persist.sh) | Reading the settings, the save folder and slot paths, the dump of the server, the save with its lock, history and rotation, the timed and event saves, the daemon's tick, and `slots`, `preview` and `verify` |
| [`lib/guard.sh`](lib/guard.sh) | The name guard: which saved sessions a save carries over, and the records it carries |
| [`lib/restore.sh`](lib/restore.sh) | Restore and merge, the restore on start, and the placeholder windows of a fresh server |
| [`lib/capture.sh`](lib/capture.sh) | The pane capture, and the cache that keeps a pane's last capture while its window prints nothing |
| [`lib/import.sh`](lib/import.sh) | `import`: a tmux-resurrect save turned into the slot `resurrect` |
| [`lib/resume.sh`](lib/resume.sh) | Which session an AI tool's pane holds, and the line that resumes it with the model it was started with |
| [`lib/login.sh`](lib/login.sh) | Whether an `ssh` or `mosh` line only logs in to one host, so a restore may start it again |
| [`lib/history.sh`](lib/history.sh) | `history` and `rewind`: listing the history and restoring one save from it |
| [`lib/reopen.sh`](lib/reopen.sh) | `closed` and `reopen`: the closed windows and panes found in the history, and putting one back |
| [`lib/agent.sh`](lib/agent.sh) | The login agent: the launchd plist, the systemd unit, install, uninstall and sync |
| [`lib/keys.sh`](lib/keys.sh) | `apply`: the key bindings, the event hooks, the carried options and the daemon start |
| [`lib/rules.sh`](lib/rules.sh) | The pure rules: record escaping, glob matching, the viewer table with the options that make a viewer unsafe to start, the redact list, the AI tool table, path rewriting and shell quoting |
| [`lib/state.sh`](lib/state.sh) | Every global, including `PERSIST_REVAMPED_SETTINGS`, the table of setting names and defaults, and `PERSIST_REVAMPED_KINDS` |
| [`lib/core.sh`](lib/core.sh) | The version |
| [`lib/`](lib) | Every other file is the shared library, identical in every member |
| [`test/rules.bats`](test/rules.bats), [`test/save.bats`](test/save.bats), [`test/restore.bats`](test/restore.bats), [`test/agent.bats`](test/agent.bats), [`test/keys.bats`](test/keys.bats), [`test/daemon.bats`](test/daemon.bats), [`test/reopen.bats`](test/reopen.bats), [`test/history.bats`](test/history.bats) | The rules, saves and restores against a real tmux on a private socket, the login agent against stand-ins for `launchctl` and `systemctl`, every key pressed through a second client, the daemon, closing and reopening, and the history; they share [`test/persist_helpers.bash`](test/persist_helpers.bash) |
| [`test/pick.bats`](test/pick.bats) | The slot picker through fzf, gum and neither, and each entry of the menu, against a real tmux on a private socket |
| [`test/cli.bats`](test/cli.bats), [`test/golden.bats`](test/golden.bats), [`test/install.bats`](test/install.bats), [`test/core.bats`](test/core.bats), [`test/alert.bats`](test/alert.bats) | The commands, the failed save notification, the transcripts under [`test/golden/`](test/golden), the install and the completions |
| [`screens/`](screens) | The tapes and the recording's tmux config. `prepare.sh` builds the demo folders and stand-ins for `launchctl` and `systemctl` under `/Users/Shared/demo` |

## Names

- Settings are the tmux options `@persist_revamped_<setting>` listed in `PERSIST_REVAMPED_SETTINGS`, the long options with dashes, such as `--scope-socket`, and the environment variables `PERSIST_REVAMPED_<SETTING>`.
- The state options the plugin writes are `@persist_revamped_last_ts`, `@persist_revamped_boot_ts`, `@persist_revamped_booted`, `@persist_revamped_event_ts`, `@persist_revamped_loss_ts`, `@persist_revamped_loss_sum`, `@persist_revamped_carry` and `@persist_revamped_save_ticker_pid`. None of them is a setting.
- It has no status placeholders.
- Public functions carry `persist_`, and the command's own start with `persist_revamped_`, because the command is sourced after the library.
- Per-run values are `PERSIST_REVAMPED_V_<name>` and `PERSIST_REVAMPED_R_<name>`, so no internal variable shares the name of a setting's environment variable.
- The version constant is `PERSIST_REVAMPED_VERSION`.
- Its command-line tool is `persist-revamped`.

## Behaviour

- `C-s` saves and `C-r` restores. Their commands print one sentence, so the keys discard stdout. A restore with nothing saved says so in a tmux message and exits 0, so the key never ends in tmux's `returned 1` screen; a restore that fails with a save present still exits 1. The picker says why it cannot pick, with no slot saved or with neither gum nor fzf, and in its popup waits for Enter. [`test/keys.bats`](test/keys.bats) presses the three keys against the real plugin through a second tmux attached to a private server.
- A save reads the server with `list-windows -a` and `list-panes -a`, writes one escaped record per window and pane to a temporary file, and moves it into `history/` under a timestamped name; the slot is a symlink to the newest file.
- `apply` binds the keys one by one, sets or removes the event hooks, runs `boot-sync` and `boot` in the background through `run-shell -b`, and starts the daemon. When a binding fails it still tries the rest and exits 1. A key set to `off` binds nothing. A default key that another binding already holds is skipped and `doctor` names it.
- The daemon is the shared ticker under the prefix `persist_revamped_save`: it claims `@persist_revamped_save_ticker_pid`, takes its first tick to record the server's fingerprint, then ticks every `@persist_revamped_watch` seconds, or 60 when the watch is `0`. Each tick lists every pane with its session, window index and name, layout, pane index, folder and program in one `list-panes -a` call, and saves through the loss guard when that list differs from the last one it saved; a held save leaves the old fingerprint, so the next tick tries again. `auto` runs once per 60 seconds of ticks and saves when the interval has passed. With the interval and the watch both `0` or not numbers, `apply` starts no daemon and clears the claim, so a running one ends.
- A setting `apply` got from the command line or the environment rides, as an option, on every key, popup and hook command; `PERSIST_REVAMPED_CARRIED` lists the ones that ride.
- An option set to nothing means its default. The bash version kept it as empty, so an empty `interval` turned the timed save off and an empty `ai_resume` turned the resume off; they now mean `15` and `on`.
- The login agent is written next to a `.bak` copy of the file it replaces.
- The macOS login agent sets `ProcessType` to `Interactive`. launchd gives an agent without one light resource limits that throttle its CPU and disk use, and every program under the tmux server it starts inherits that: under load, spinners under such a server ran 12 percent of their time on fast cores against 98 percent under an `Interactive` one. `boot-sync` rewrites an agent an older version wrote without the key, because its content differs.
- The login agent carries the installer's `PATH`, escaped for the file that holds it, and no path is written into the code. `boot-sync` keeps the recorded `PATH` while the folder tmux was found in is on it, so a server started from a virtual environment never rewrites the agent; `boot-install` always records the current one.

## Domain rules

- A save never replaces a save that holds windows with one that holds none, because a server holds no session while it starts and while it closes its last one.
- A save identical to the previous one is dropped. Rotation walks the history newest first and keeps the newest `@persist_revamped_backups` files, then the newest file of each clock hour younger than a day and of each day younger than a week, by the time in the file name, and deletes the rest. `rewind ID SESSION NAME` rewrites the session field of a copy before the restore, and refuses a name that is open.
- A timed or event save that only removes window or pane records, keyed by session, window index and pane index, is held until the same loss has lasted `@persist_revamped_loss_grace` seconds; a loss of another shape starts the wait again. A save that adds anything is written at once, and the `save` command always writes. The pending loss is a checksum of its keys in `@persist_revamped_loss_sum`, first seen at `@persist_revamped_loss_ts`.
- A timed or event save carries a saved session's window and pane records over in place of a live session of the same name that holds fewer windows, when that session was created after the previous save or is already listed in `@persist_revamped_carry` with the same creation time. The carry ends once the live session holds as many windows as the carried records, and the `save` command writes the live session and empties `@persist_revamped_carry`.
- Restore on start replaces the lone window of a session only when its pane runs the default shell or a known shell. It waits up to five seconds for a shell that is still starting; a pane that runs another program is kept, and the saved windows go beside it.
- Restore on start kills a session it found as a placeholder when its name is all digits, no saved window belongs to it, and it still holds the same single window and pane running the same command; it switches every client of that session to the first restored session first.
- `@persist_revamped_notify` at `1` sends one notification per failed save, titled `Save failed`, with the reason `persist_save_failed` logs, after the reason is logged. A save that succeeds sends nothing, a save that is held or dropped as identical is not a failure, and a failure that bypasses `persist_save_failed`, a bad slot name or a held lock, sends nothing. At `0`, the default, nothing is sent.
- A save keeps only the sessions `@persist_revamped_track` matches, all when it is empty, less those `@persist_revamped_ignore` matches; both are space-separated shell globs read once per dump.
- A pane capture reads `capture-pane -S -N` with `@persist_revamped_scrollback` as N, so `0` is the visible screen.
- A pane's last capture is kept in `panes/ID` in the save folder, mode 0700, as its escaped text and a last line holding the server PID, the window's activity stamp, the history size and bytes, the pane size and N. A save reuses it while that line is unchanged, so a pane whose window printed nothing costs no `capture-pane`, and writes it only when the activity stamp is older than the save's second, so output later in that same second is never missed. The file of a closed or redacted pane, and every file once capture is off, is deleted at the end of the save.
- A pane whose program is a runtime, such as `node` or `python3`, is saved under the name of the script it runs when that name is a command on `PATH`.
- `import` converts tmux-resurrect's `pane` and `window` records into this format, unescapes the space its folders carry as a backslash and a space, and writes the slot `resurrect`, never the last save.
- The save folder and the folder above it are mode 0700, and every save file is 0600 from `mktemp`.
- Saves are serialized by a lock file created under `set -C`, holding the process ID. A lock older than two minutes is taken over.
- The save file is one tab-separated record per line, with `\\`, `\t` and `\n` escapes: `window`, `pane` and a final `header` with the schema version, the home folder and the time. The schema version is `1`. A file the bash version wrote restores, and a file this version writes restores in the bash version.
- A restore puts every window back at its saved index, or a free one when it is taken, and creates every pane in its saved directory, so no `cd` is typed into a pane.
- Only the default socket saves at the top of the save directory; a server started with `-L name` saves under `servers/name/`.
- A restore starts a program only when it is on `@persist_revamped_processes`, an AI tool with resume on, vim with a session file, a built-in viewer whose saved line holds no option that runs a command or writes a file, or `ssh` or `mosh` whose line names one host with no remote command and no option that runs a command or writes a file; any other program's line is typed at the prompt with `send-keys -l` and no Enter, so nothing the person did not choose runs. The line is typed once the cursor has left the first column, up to five seconds, because a shell that is still starting shows typed text in front of its prompt. After a repaint the line first waits, up to five more seconds, until the repaint has deleted its file, because the cursor reaches the prompt before the repaint's `clear` runs and would wipe the line.
- A save keeps the AI session a pane holds in the pane record's last field: Claude Code's id from `sessions/PID.json` in its config folder; Codex's id from the `sessions/.../rollout-*-UUID.jsonl` file its program or a child holds open, read from `/proc/PID/fd` with one `stat -c %N` on Linux and one `lsof -Fn` on macOS; OpenCode's pane title when it reads `OC | title`. A restore turns that title into an id with `opencode session list --format json` in the pane's folder, newest first, and a title cut to 37 characters and an ellipsis matches as a prefix. The restore's own shell runs that lookup once per folder and keeps the rows for the rest of the run; the lookup runs in the background, and when it has not finished after five seconds the restore kills it, opens the latest session in that pane, and skips the lookup for every later OpenCode pane, so a stuck OpenCode server delays a restore by five seconds at most. A title is never passed as an id, because `opencode --session` creates a missing session.
- A resume line carries only a model or Codex profile choice from the saved line: `--model` for Claude Code, `-m`, `--model`, `-p` and `--profile` for Codex, each with a value of letters, digits, `.`, `_`, `:`, `/`, `@` and `-`. A Codex pane with no session opens `codex resume`, the picker, never `--last`, which could open another pane's session.
- `closed` compares each pair of consecutive history files, and the newest file with the live server. A window is closed when its name leaves its session while the session's window count drops, so a rename or a renumbering is not a close; a pane is closed when its window has fewer panes and fewer panes in that folder. An item already back in the live server is left off, and the list runs newest first, so a second `reopen 1` finds the item closed before.
- The halt file stops restore on start until it is deleted.
- A slot name is letters, digits, dots, dashes and underscores, and starts with a letter or a digit.
- Hooks run in bash when it is installed, else in sh.

## Release

- `PERSIST_REVAMPED_VERSION` in [`lib/core.sh`](lib/core.sh) holds the version. Nobody edits it by hand.
- After a green `ci` run on `main`, [`release.yml`](.github/workflows/release.yml) runs semantic-release from [`.releaserc.json`](.releaserc.json): a `feat` or `fix` since the last tag publishes a release, [`set-version.sh`](.github/scripts/set-version.sh) stamps the constant, and the notes go into [`CHANGELOG.md`](CHANGELOG.md).

## Gaps against FAMILY.md

As of 2026-11-29:

- The screens are written and not recorded: `screens/*.png` and `screens/hero.gif` do not exist until `make screens` runs, so the README gallery shows nothing yet.
- No tape shows `closed`, `reopen`, the watch, the loss grace, the name guard, the boot drop or a typed replay yet.
- The daemon's restart at the ticker's tick cap has no test, because the entry point clears `REVAMPED_TICKER_MAX_TICKS`.
- `slots`, `preview` and `verify` print the text of the bash version and have no `--json` form.
- With a `default-command` that replaces the shell with another program, a pane reads as a shell for the instant before that happens, and a restore that looks then types the saved program into it.
- A person who gives the save key and the restore key the same key gets the restore action; only a clash with a default key is detected and named.
