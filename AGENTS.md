# tmux-persist-revamped

Guidance for anyone, human or agent, changing tmux-persist-revamped. What it is and how to use it lives in [README.md](README.md).

[FAMILY.md](FAMILY.md) holds everything this plugin shares with the rest of the tmux-revamped family, and it is the same in every member. This file holds only what is exclusive to tmux-persist-revamped, under the same headings as the agent guide of every member. Read both before changing anything; a rule that would serve the other members goes into [`FAMILY.md`](FAMILY.md) instead of here.

## Layout

| Path | Holds |
|:-----|:------|
| [`persist-revamped.tmux`](persist-revamped.tmux) | The entry point TPM runs: it runs `bin/persist-revamped apply` |
| [`bin/persist-revamped`](bin/persist-revamped) | The command: `apply`, `save`, `restore`, `merge`, `slots`, `pick`, `preview`, `verify`, `auto`, `event`, `daemon`, `boot`, `boot-install`, `boot-uninstall`, `boot-sync`, `doctor`, `version`, `help` and the menu. `auto`, `event` and `daemon` load no interface module |
| [`lib/persist.sh`](lib/persist.sh) | Reading the settings, the save folder and slot paths, the dump of the server, the save with its lock, history and rotation, the timed and event saves, the daemon's tick, and `slots`, `preview` and `verify` |
| [`lib/restore.sh`](lib/restore.sh) | Restore and merge, the restore on start, and the placeholder windows of a fresh server |
| [`lib/agent.sh`](lib/agent.sh) | The login agent: the launchd plist, the systemd unit, install, uninstall and sync |
| [`lib/keys.sh`](lib/keys.sh) | `apply`: the key bindings, the event hooks, the carried options and the daemon start |
| [`lib/rules.sh`](lib/rules.sh) | The pure rules: record escaping, glob matching, the replay list, the redact list, the AI tool table, path rewriting and shell quoting |
| [`lib/state.sh`](lib/state.sh) | Every global, including `PERSIST_REVAMPED_SETTINGS`, the table of setting names and defaults, and `PERSIST_REVAMPED_KINDS` |
| [`lib/core.sh`](lib/core.sh) | The version |
| [`lib/`](lib) | Every other file is the shared library, identical in every member |
| [`test/rules.bats`](test/rules.bats), [`test/save.bats`](test/save.bats), [`test/restore.bats`](test/restore.bats), [`test/agent.bats`](test/agent.bats), [`test/keys.bats`](test/keys.bats), [`test/daemon.bats`](test/daemon.bats) | The rules, saves and restores against a real tmux on a private socket, the login agent against stand-ins for `launchctl` and `systemctl`, every key pressed through a second client, and the daemon; they share [`test/helpers_local.bash`](test/helpers_local.bash) |
| [`test/pick.bats`](test/pick.bats) | The slot picker through fzf, gum and neither, and each entry of the menu, against a real tmux on a private socket |
| [`test/cli.bats`](test/cli.bats), [`test/golden.bats`](test/golden.bats), [`test/install.bats`](test/install.bats), [`test/core.bats`](test/core.bats) | The commands, the transcripts under [`test/golden/`](test/golden), the install and the completions |
| [`screens/`](screens) | The tapes and the recording's tmux config. `prepare.sh` builds the demo folders and stand-ins for `launchctl` and `systemctl` under `/Users/Shared/demo` |

## Names

- Settings are the tmux options `@persist_revamped_<setting>` listed in `PERSIST_REVAMPED_SETTINGS`, the long options with dashes, such as `--scope-socket`, and the environment variables `PERSIST_REVAMPED_<SETTING>`.
- The state options the plugin writes are `@persist_revamped_last_ts`, `@persist_revamped_boot_ts`, `@persist_revamped_booted`, `@persist_revamped_event_ts` and `@persist_revamped_save_ticker_pid`. None of them is a setting.
- It has no status placeholders.
- Public functions carry `persist_`, and the command's own start with `persist_revamped_`, because the command is sourced after the library.
- Per-run values are `PERSIST_REVAMPED_V_<name>` and `PERSIST_REVAMPED_R_<name>`, so no internal variable shares the name of a setting's environment variable.
- The version constant is `PERSIST_REVAMPED_VERSION`.
- Its command-line tool is `persist-revamped`.

## Behaviour

- `C-s` saves and `C-r` restores. Their commands print one sentence, so the keys discard stdout. A restore with nothing saved says so in a tmux message and exits 0, so the key never ends in tmux's `returned 1` screen; a restore that fails with a save present still exits 1. The picker says why it cannot pick, with no slot saved or with neither gum nor fzf, and in its popup waits for Enter. [`test/keys.bats`](test/keys.bats) presses the three keys against the real plugin through a second tmux attached to a private server.
- A save reads the server with `list-windows -a` and `list-panes -a`, writes one escaped record per window and pane to a temporary file, and moves it into `history/` under a timestamped name; the slot is a symlink to the newest file.
- `apply` binds the keys one by one, sets or removes the event hooks, runs `boot-sync` and `boot` in the background through `run-shell -b`, and starts the daemon. When a binding fails it still tries the rest and exits 1. A key set to `off` binds nothing. A default key that another binding already holds is skipped and `doctor` names it.
- The daemon is the shared ticker under the prefix `persist_revamped_save`: it claims `@persist_revamped_save_ticker_pid`, skips its first tick, then runs `auto` every 60 seconds. `auto` saves when the interval has passed. With the interval at `0` or not a number, `apply` starts no daemon and clears the claim, so a running one ends.
- A setting `apply` got from the command line or the environment rides, as an option, on every key, popup and hook command; `PERSIST_REVAMPED_CARRIED` lists the ones that ride.
- An option set to nothing means its default. The bash version kept it as empty, so an empty `interval` turned the timed save off and an empty `ai_resume` turned the resume off; they now mean `15` and `on`.
- The login agent is written next to a `.bak` copy of the file it replaces.

## Domain rules

- A save never replaces a save that holds windows with one that holds none, because a server holds no session while it starts and while it closes its last one.
- A save identical to the previous one is dropped, and files beyond `@persist_revamped_backups` are deleted.
- Saves are serialized by a lock file created under `set -C`, holding the process ID. A lock older than two minutes is taken over.
- The save file is one tab-separated record per line, with `\\`, `\t` and `\n` escapes: `window`, `pane` and a final `header` with the schema version, the home folder and the time. The schema version is `1`. A file the bash version wrote restores, and a file this version writes restores in the bash version.
- A restore puts every window back at its saved index, or a free one when it is taken, and creates every pane in its saved directory, so no `cd` is typed into a pane.
- Only the default socket saves at the top of the save directory; a server started with `-L name` saves under `servers/name/`.
- The halt file stops restore on start until it is deleted.
- A slot name is letters, digits, dots, dashes and underscores, and starts with a letter or a digit.
- Hooks run in bash when it is installed, else in sh.

## Release

- `PERSIST_REVAMPED_VERSION` in [`lib/core.sh`](lib/core.sh) holds the version. Nobody edits it by hand.
- After a green `ci` run on `main`, [`release.yml`](.github/workflows/release.yml) runs semantic-release from [`.releaserc.json`](.releaserc.json): a `feat` or `fix` since the last tag publishes a release, [`set-version.sh`](.github/scripts/set-version.sh) stamps the constant, and the notes go into [`CHANGELOG.md`](CHANGELOG.md).

## Gaps against FAMILY.md

As of 2026-11-29:

- The screens are written and not recorded: `screens/*.png` and `screens/hero.gif` do not exist until `make screens` runs, so the README gallery shows nothing yet.
- The daemon's restart at the ticker's tick cap has no test, because the entry point clears `REVAMPED_TICKER_MAX_TICKS`.
- `slots`, `preview` and `verify` print the text of the bash version and have no `--json` form.
- With a `default-command` that replaces the shell with another program, a pane reads as a shell for the instant before that happens, and a restore that looks then types the saved program into it.
- A failed save does not notify; there is no `@persist_revamped_notify` yet.
- A person who gives the save key and the restore key the same key gets the restore action; only a clash with a default key is detected and named.
