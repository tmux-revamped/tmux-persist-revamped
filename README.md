<h1 align="center">tmux-persist-revamped</h1>

<div align="center">

<strong>Save every tmux session, window and pane, auto-save on a timer, and restore it all after a reboot.</strong>

English &nbsp;|&nbsp; [日本語](README.ja.md) &nbsp;|&nbsp; [简体中文](README.zh-Hans.md) &nbsp;|&nbsp; [繁體中文（香港）](README.zh-HK.md)

[![ci](https://img.shields.io/github/actions/workflow/status/tmux-revamped/tmux-persist-revamped/ci.yml?branch=main&style=flat-square&label=ci)](https://github.com/tmux-revamped/tmux-persist-revamped/actions/workflows/ci.yml)
[![release](https://img.shields.io/github/v/release/tmux-revamped/tmux-persist-revamped?style=flat-square&label=release)](https://github.com/tmux-revamped/tmux-persist-revamped/releases/latest)
[![openssf scorecard](https://img.shields.io/ossf-scorecard/github.com/tmux-revamped/tmux-persist-revamped?style=flat-square&label=openssf%20scorecard)](https://scorecard.dev/viewer/?uri=github.com/tmux-revamped/tmux-persist-revamped)
[![license](https://img.shields.io/github/license/tmux-revamped/tmux-persist-revamped?style=flat-square&label=license)](LICENSE)

<p align="center">
  <a href="#quick-start"><strong>Quick start</strong></a> &nbsp;|&nbsp;
  <a href="#usage">Usage</a> &nbsp;|&nbsp;
  <a href="#how-it-works">How it works</a> &nbsp;|&nbsp;
  <a href="#screens">Screens</a>
</p>

</div>

<p align="center">
  <img src="screens/hero.gif" alt="persist-revamped restoring the sessions of a saved server, saving with prefix C-s, picking a slot and opening the menu" width="800">
</p>

```console
$ persist-revamped save work
Saved. 3 windows and 3 panes are in /Users/Shared/demo/home/.local/state/tmux/persist/slots/work.txt.
$ persist-revamped slots
work
$ persist-revamped verify work
OK   schema version 1
OK   3 window record(s)
OK   3 pane record(s)
```

**19** commands, **29** settings, **1** timed daemon, macOS and Linux, tmux **3.2** or later.

---

## Quick start

### Prerequisites

| Tool | Version | Used for |
| :--- | :--- | :--- |
| tmux | 3.2 or later | the family floor |
| gum | optional | the menu, tables and colours of `persist-revamped`; without it every command prints plain text |
| fzf | optional | the slot picker when gum is missing |
| launchctl or systemctl | optional | the login agent on macOS or Linux |
| bash | optional | hooks run in bash when it is installed, else in sh |

It runs on Linux and macOS with BSD, GNU, uutils or BusyBox tools. `persist-revamped doctor` names every tool and says which one is missing.

### Install

With [TPM](https://github.com/tmux-plugins/tpm), add the plugin to `~/.tmux.conf` and press `prefix + I`:

```tmux
set -g @plugin 'tmux-revamped/tmux-persist-revamped'
```

To install by hand, clone the repository and run the entrypoint from `~/.tmux.conf`:

```bash
git clone https://github.com/tmux-revamped/tmux-persist-revamped ~/.tmux/plugins/tmux-persist-revamped
```

```tmux
run-shell ~/.tmux/plugins/tmux-persist-revamped/persist-revamped.tmux
```

`make install` in the clone also puts `persist-revamped` in `~/.local/bin`, with its man page and completions under `~/.local/share`.

### Verify

```bash
~/.tmux/plugins/tmux-persist-revamped/bin/persist-revamped doctor
```

## Usage

Press `prefix + C-s` to save and `prefix + C-r` to restore the last save. When the plugin loads, a daemon starts that saves within 10 seconds of a change to any session, window, pane, folder or program, and also every 15 minutes. A save records every session, window and pane: names, indexes, layouts, zoom, the active window and pane, each pane's folder and the program it runs. A restore rebuilds that tree, opens every pane in its saved folder and starts the program again when it is a viewer or on your list; any other program is typed at the prompt for you to run.

To restore when the server starts and save more often:

```tmux
set -g @persist_revamped_restore_on_start 'on'
set -g @persist_revamped_interval '5'
set -g @persist_revamped_processes 'lazygit k9s'
```

Every action is also a command, so a key, a popup and a script reach the same code.

| Command | Action |
| :--- | :--- |
| `apply` | Bind the keys, set the event hooks and start the timed save. The entry point runs it |
| `save [slot]` | Save now, into a named slot when one is given |
| `restore [slot]` | Restore the last save or a named slot. With nothing saved it says so in a tmux message |
| `merge session [slot]` | Restore one session, only when no session of that name exists |
| `slots` | List the named slots |
| `pick` | Choose a slot with gum or fzf and restore it |
| `history [slot]` | List the saves in the history of the last save or of a slot, newest first, with their id, age and counts |
| `rewind ID [SESSION [NAME]]` | Restore the history save `ID`; with `SESSION`, only that session, under `NAME` when given |
| `import [FILE]` | Turn a tmux-resurrect save into the slot `resurrect`, which `restore resurrect` brings back. `FILE` defaults to tmux-resurrect's `last` |
| `closed` | List the windows and panes closed in this server, newest first, with how long ago and their folder |
| `reopen [N]` | Put closed item `N` back: a window at its index, a pane beside its neighbour, each in its folder. Without `N`, pick one |
| `preview [slot]` | Print the file, schema, origin home and the window and pane counts |
| `verify [slot]` | Check the header, the record counts and the age of a save |
| `auto` | Save when the interval has passed since the last timed save |
| `event` | Save once per debounce period, for the close hooks |
| `daemon` | Run the timed save in the foreground |
| `boot` | Restore once after the server starts |
| `boot-install` | Write and load the login agent |
| `boot-uninstall` | Unload and remove the login agent |
| `boot-sync` | Install or remove the login agent to match `@persist_revamped_boot` |
| `doctor` | Check this machine |
| `version` | Print the version |
| `help` | Print the help page |

## Configuration

Set any option in `~/.tmux.conf` before the plugin loads. The tool takes each one as a long option with dashes, such as `--scope-socket`, and from the environment as `PERSIST_REVAMPED_SCOPE_SOCKET`. The command line wins over the environment, the environment over the tmux option, and the tmux option over the default. An option set to nothing in tmux means its default.

| Option | Default | Meaning |
| :--- | :--- | :--- |
| `@persist_revamped_interval` | `15` | Minutes between timed saves. `0` turns the timed save off |
| `@persist_revamped_watch` | `10` | Seconds between two checks for a new, closed, moved or renamed session, window or pane, a new folder or a new program. A check that finds one saves at once. `0` turns the check off |
| `@persist_revamped_dir` | none | Save folder, `$XDG_STATE_HOME/tmux/persist` by default. A leading `~` is expanded, and so are `$HOME` and `$HOSTNAME` |
| `@persist_revamped_scope_socket` | `on` | Give every server other than the default socket its own folder |
| `@persist_revamped_processes` | none | Programs to start again with their saved line, beside the built-in viewers. Each entry is a shell glob |
| `@persist_revamped_capture_panes` | `off` | `on` saves each pane's visible text and repaints it on restore |
| `@persist_revamped_capture_args` | `off` | `on` saves each program's full command line and replays it. A line with a shell metacharacter or a quote replays as the bare program |
| `@persist_revamped_scrollback` | `0` | Lines of history above the screen that a pane capture keeps |
| `@persist_revamped_track` | all | Shell globs, separated by spaces. Only the sessions one of them matches are saved |
| `@persist_revamped_ignore` | none | Shell globs, separated by spaces. The sessions one of them matches are never saved |
| `@persist_revamped_ai_resume` | `on` | `on` resumes the AI coding session a pane ran: Claude Code by its session id, Codex by the session file it holds open, OpenCode by the session whose title its pane shows, and Copilot, Crush, Gemini, Qwen, Amp and Aider by their latest session. A Codex pane with no match opens the Codex session picker, and an OpenCode pane with no match, or whose lookup takes over five seconds, opens its latest session. With `capture_args` on, the model chosen with `--model` or `-m` and a Codex profile chosen with `-p` ride along |
| `@persist_revamped_redact` | none | Extra programs whose pane text is never captured, added to `ssh sudo su vault gpg pass op ssh-add openssl` |
| `@persist_revamped_restore_on_start` | `off` | `on` restores the last save when the server starts |
| `@persist_revamped_halt_file` | `<save folder>/no-restore` | While this file exists, restore on start is skipped |
| `@persist_revamped_boot` | `off` | `on` installs a login agent that starts a tmux server at login |
| `@persist_revamped_boot_command` | `new-session -d` | Arguments the login agent passes to tmux |
| `@persist_revamped_boot_label` | `tmux-persist-revamped` | The launchd label or systemd unit name |
| `@persist_revamped_boot_grace` | `60` | Seconds after a restore on start with no timed or event save |
| `@persist_revamped_backups` | `5` | Newest saves kept in each slot's history, the current one included, beside the last save of each hour for a day and of each day for a week. The floor is `1` |
| `@persist_revamped_event_debounce` | `0` | Seconds. Above `0`, closing a session or window saves at most once per period |
| `@persist_revamped_loss_grace` | `15` | Seconds. A timed or event save that only removes windows or panes waits until the loss has lasted this long, so a shutdown never replaces a full save. `0` saves it at once |
| `@persist_revamped_stale_secs` | `0` | `verify` warns about a save older than this many seconds. `0` turns the check off |
| `@persist_revamped_notify` | `0` | `1` sends a desktop notification titled "Save failed", with the reason, when a save fails; a later save that succeeds sends none. It needs `notify-send` on Linux or `osascript` on macOS |
| `@persist_revamped_vim_sessions` | `off` | `on` reopens vim, nvim, vi, gvim or mvim with `-S` when `Session.vim` is in the pane's folder |
| `@persist_revamped_rewrite_home` | `off` | `on` rewrites the saved home folder to the current one, for a save moved between machines |
| `@persist_revamped_save_key` | `C-s` | Prefix key that saves. `off` binds none |
| `@persist_revamped_restore_key` | `C-r` | Prefix key that restores. `off` binds none |
| `@persist_revamped_pick_key` | none | Prefix key that opens the slot picker in a popup |
| `@persist_revamped_pre_save_hook` | none | Shell command run before each save |
| `@persist_revamped_post_save_hook` | none | Shell command run after each successful save |
| `@persist_revamped_pre_restore_hook` | none | Shell command run before each restore |
| `@persist_revamped_post_restore_hook` | none | Shell command run after each restore |

The built-in viewers are `vi vim nvim view gvim mvim emacs nano hx less more man tail top htop btop tig lazygit irssi weechat mutt claude codex`. A viewer starts again unless its saved line holds an option that runs a command or writes a file, such as `vim -c`, `less -o` or `man -P`; then its line is typed at the prompt and not run. A pane running any other program, `ssh`, `mosh` and `watch` among them, comes back as a shell in the right folder with the program's line typed at the prompt, so Enter runs it again. Add a program to `@persist_revamped_processes` to have it started without asking. `@persist_revamped_enable_logging` set to `1` writes errors to `~/.tmux/persist-revamped-logs`. `@revamped_theme` sets the look of every family tool.

## Key bindings

| Key | Action | Option |
| :--- | :--- | :--- |
| `prefix + C-s` | Save | `@persist_revamped_save_key` |
| `prefix + C-r` | Restore the last save | `@persist_revamped_restore_key` |
| unbound | Pick a slot in a popup | `@persist_revamped_pick_key` |

`C-s` and `C-r` are the keys the tmux-revamped family allocates to this plugin. They use `C-` so that save and restore work without releasing the modifier. A default key that another binding already holds is left alone, and `persist-revamped doctor` says so. A key set to `off` binds nothing.

<a id="how-it-works"></a>

## How it works

**Saving.** A save reads the server with `list-windows -a` and `list-panes -a`, writes one escaped record per window and pane to a temporary file, and moves it into `history/` under a timestamped name. The slot, `last.txt` or `slots/NAME.txt`, is a link to the newest file. An interrupted save never leaves a partial file. With `capture_panes` on, each pane's last capture is kept in `panes/` beside the slots, and a pane whose window printed nothing since the last save reuses it instead of capturing again.

**History.** A save identical to the previous one is dropped. The history keeps the newest `@persist_revamped_backups` saves, the last save of each hour for a day and the last of each day for a week, and deletes the rest. `history` lists them, and `rewind ID` restores one, or only one of its sessions, under its own name or another. A save with no windows never replaces one that has some, because a server holds no session while it starts and while it closes its last one. A timed or event save that only removes windows or panes waits until the loss has lasted `@persist_revamped_loss_grace` seconds, because a shutdown closes them one by one and never lasts that long; a save that adds anything is written at once, and `save` always writes. One save runs at a time, behind a lock file that a killed save cannot hold for more than two minutes. A session opened after the last save under the name of a saved session, with fewer windows than its saved records, never replaces them on a timed or event save: each one keeps the saved records until the session holds as many windows, as it does after a `restore`. `save` writes the session as it is.

**Restoring.** A restore recreates each session and puts every window back at its saved index, or at a free one when that index is taken. Every window and pane is created in its saved folder. A viewer, a program on your list, or `ssh` or `mosh` whose line only logs in to one host, starts again once the pane's shell is up; any other program's line is typed without Enter. Layouts, the active window, the active pane and zoom are applied last. A file the bash version wrote restores, and the file format and its schema version are unchanged. A restore on start closes the session tmux opened at start when its name is a number, it is not in the save and it still holds one untouched pane, and moves its clients to the first restored session.

**Timed save.** `apply` starts one daemon per server. It claims the ticker, skips its first tick, then every `@persist_revamped_watch` seconds compares the sessions, windows, panes, folders and programs with the last check and saves when they differ, and runs `auto` once a minute. It ends when another process claims the ticker or the server is gone. With the interval and the watch both `0` it does not start. One check costs about 34 ms of processor time on a Mac with 10 windows and 19 panes, so the default of 10 seconds uses about 0.3 percent of one core.

**Several servers.** Only the default socket saves at the top of the save folder. A server started with `-L name` saves under `servers/name/`, and one started with `-S path` under a folder named from that path.

**Login agent.** With `@persist_revamped_boot` on, the plugin writes a launchd agent to `~/Library/LaunchAgents/` on macOS or a systemd user unit to `~/.config/systemd/user/` on Linux. It starts a tmux server at login, so restore on start runs before any terminal opens. On macOS the agent sets `ProcessType` to `Interactive`: launchd throttles the CPU and disk use of an agent without one, and every program started in tmux inherits that limit. A running server keeps the limits it started with, so the change applies once tmux restarts. The agent carries the `PATH` it was installed with, because launchd and systemd start programs with a short one that can miss tmux and the tools your plugins call. The sync at each start keeps that `PATH` while it still finds tmux; run `boot-install` from a shell to record a new one. A file it replaces is kept as `NAME.bak`.

**Halt file.** When a restore brings back something broken, create the halt file and start a clean server. Restore on start stays off until the file is deleted. Session groups are not recreated: a grouped session comes back as a separate session.

<a id="screens"></a>

## Screens

<details>
<summary>Every screen, recorded inside a real tmux with <code>make screens</code>, with each key on the status line</summary>
<br>

<table>
<tr>
<td width="50%" valign="top"><img src="screens/before.png" alt="persist-revamped: The sessions before the restore"><br><sub>The sessions before the restore, from <code>hero.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/restored.png" alt="persist-revamped: prefix C-r restores the saved sessions"><br><sub>prefix C-r restores the saved sessions, from <code>hero.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/saved.png" alt="persist-revamped: prefix C-s saves, and preview reads the save"><br><sub>prefix C-s saves, and preview reads the save, from <code>hero.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/picker.png" alt="persist-revamped: prefix P opens the slot picker"><br><sub>prefix P opens the slot picker, from <code>hero.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/menu.png" alt="persist-revamped: The menu"><br><sub>The menu, from <code>hero.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/doctor.png" alt="persist-revamped: doctor checks every tool and setting"><br><sub>doctor checks every tool and setting, from <code>hero.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/save.png" alt="persist-revamped: save writes a named slot"><br><sub>save writes a named slot, from <code>features.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/slots.png" alt="persist-revamped: slots lists the named slots"><br><sub>slots lists the named slots, from <code>features.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/preview.png" alt="persist-revamped: preview reads a slot"><br><sub>preview reads a slot, from <code>features.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/verify.png" alt="persist-revamped: verify checks a slot"><br><sub>verify checks a slot, from <code>features.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/capture.png" alt="persist-revamped: --capture-panes on saves what each pane shows"><br><sub>--capture-panes on saves what each pane shows, from <code>features.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/agent.png" alt="persist-revamped: boot-install writes the login agent"><br><sub>boot-install writes the login agent, from <code>features.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/agent-removed.png" alt="persist-revamped: boot-uninstall removes it"><br><sub>boot-uninstall removes it, from <code>features.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/apply.png" alt="persist-revamped: apply binds the keys"><br><sub>apply binds the keys, from <code>features.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/plain-menu.png" alt="persist-revamped: The menu without gum"><br><sub>The menu without gum, from <code>stills.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/plain-doctor.png" alt="persist-revamped: doctor without gum, on the tools macOS ships"><br><sub>doctor without gum, on the tools macOS ships, from <code>stills.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/version.png" alt="persist-revamped: The version"><br><sub>The version, from <code>stills.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/error.png" alt="persist-revamped: An unknown command"><br><sub>An unknown command, from <code>stills.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/accent.png" alt="persist-revamped: An accent from PERSIST_REVAMPED_ACCENT"><br><sub>An accent from <code>PERSIST_REVAMPED_ACCENT</code>, from <code>stills.tape</code></sub></td>
<td width="50%" valign="top"><img src="screens/themes.png" alt="persist-revamped: The header in six themes"><br><sub>The header in six themes, from <code>themes.tape</code></sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="screens/help.png" alt="persist-revamped: The help page"><br><sub>The help page, from <code>help.tape</code></sub></td>
<td width="50%" valign="top"></td>
</tr>
</table>

</details>

## Portability

The plugin is POSIX `sh`. CI runs every suite on each row below.

| Shell | Status |
| :--- | :--- |
| `dash`, `/bin/sh` on macOS | Supported |
| `bash` 3.2 and 5.x, the system's `zsh` and Homebrew's | Supported |

| System | Status |
| :--- | :--- |
| macOS | Tahoe on Apple Silicon, with the tools it ships, Homebrew's GNU tools and Homebrew's uutils |
| Linux | Ubuntu 26.04 on x86_64 and arm64, with GNU coreutils, uutils and BusyBox |

## Development

| Command | What it runs |
| :--- | :--- |
| `make fmt` | shfmt `-i 2` on every script |
| `make lint` | shfmt, ShellCheck, mandoc, yamllint, actionlint, ruff, ruby, jq, gawk and vhs, at zero findings |
| `make test` | The bats suites under the system `sh` |
| `make test-all` | The suites under every installed shell, both builds of bash and zsh on macOS |
| `make test-linux` | The suites in an Ubuntu container |
| `make coverage` | bashcov on this Mac and in the Ubuntu container, merged and gated at 100 percent |
| `make screens` | The screens above, recorded from the real plugin inside tmux with VHS, on macOS |
| `make install` | The command, its man page and completions under `PREFIX` |

On macOS, `brew bundle` installs every tool these targets call, from the [`Brewfile`](Brewfile).

Commits follow the conventional commit format and go straight to `main`. After a green `ci` run on `main`, `release.yml` runs semantic-release: every `feat` or `fix` since the last tag publishes a release, stamps the version constant and adds the notes to [`CHANGELOG.md`](CHANGELOG.md).

## License

[MIT](LICENSE), copyright Gustavo Franco.

<!-- family:begin -->

## The tmux-revamped family

This plugin is one member of the tmux-revamped family. Every member carries the same contract in [`FAMILY.md`](FAMILY.md) and the same shared library, and they are built to be installed together: no member claims a key or a tmux option that another member claims.

A defect found in one member is hunted across all of them before the fix is called done.

| Member | What it does |
| --- | --- |
| [`tmux-autoreload-revamped`](https://github.com/tmux-revamped/tmux-autoreload-revamped) | Edit your tmux config, save, and watch it reload itself, no key, no command |
| [`tmux-battery-revamped`](https://github.com/tmux-revamped/tmux-battery-revamped) | Battery status for your tmux status bar, without ever blocking the status render |
| [`tmux-bluetooth-revamped`](https://github.com/tmux-revamped/tmux-bluetooth-revamped) | Every connected Bluetooth device and its battery in your tmux status bar, without blocking the render |
| [`tmux-cpu-revamped`](https://github.com/tmux-revamped/tmux-cpu-revamped) | CPU load, temperature, and frequency in your tmux status bar, without ever blocking the render |
| [`tmux-disk-revamped`](https://github.com/tmux-revamped/tmux-disk-revamped) | Disk usage for your tmux status bar, without ever blocking the status render |
| [`tmux-extract-revamped`](https://github.com/tmux-revamped/tmux-extract-revamped) | Pick a URL, path, hash or any other token off the screen with fzf and type it at the cursor, in pure shell |
| [`tmux-fzf-revamped`](https://github.com/tmux-revamped/tmux-fzf-revamped) | Switch to, kill, rename or create tmux sessions, windows and panes from fzf pickers in a popup |
| [`tmux-git-revamped`](https://github.com/tmux-revamped/tmux-git-revamped) | Show the active pane's git branch, changes and provider counts in the tmux status bar without blocking it |
| [`tmux-gpu-revamped`](https://github.com/tmux-revamped/tmux-gpu-revamped) | GPU load, temperature, clock, power and memory in the tmux status bar, from NVIDIA, AMD, Intel and Apple GPUs |
| [`tmux-kube-revamped`](https://github.com/tmux-revamped/tmux-kube-revamped) | Current Kubernetes context and namespace in the tmux status bar, parsed from kubeconfig without kubectl |
| [`tmux-launcher-revamped`](https://github.com/tmux-revamped/tmux-launcher-revamped) | Open any terminal app in a tmux popup, window or split from one menu, starting at the project root |
| [`tmux-logging-revamped`](https://github.com/tmux-revamped/tmux-logging-revamped) | Capture any pane to a file: live logging, full scrollback, or a one-shot screenshot |
| [`tmux-music-revamped`](https://github.com/tmux-revamped/tmux-music-revamped) | Now playing in your tmux status bar, without ever blocking the status render |
| [`tmux-network-revamped`](https://github.com/tmux-revamped/tmux-network-revamped) | Network throughput in your tmux status bar, without ever blocking the render |
| [`tmux-pain-control-revamped`](https://github.com/tmux-revamped/tmux-pain-control-revamped) | Pane and window management bindings for tmux, version aware, vim friendly, every prefix key can be disabled |
| [`tmux-persist-revamped`](https://github.com/tmux-revamped/tmux-persist-revamped) | **this plugin**, Save every tmux session, window and pane, auto-save on a timer, and restore it all after a reboot |
| [`tmux-plugin-template`](https://github.com/tmux-revamped/tmux-plugin-template) | The starting point for a tmux-revamped plugin: shared library, bats harness and CI |
| [`tmux-pomodoro-revamped`](https://github.com/tmux-revamped/tmux-pomodoro-revamped) | A Pomodoro timer in the tmux status bar that keeps all of its state in tmux options, with no temp files |
| [`tmux-ram-revamped`](https://github.com/tmux-revamped/tmux-ram-revamped) | RAM, swap and memory pressure in the tmux status bar, sampled in the background so the render never waits |
| [`tmux-reorder-revamped`](https://github.com/tmux-revamped/tmux-reorder-revamped) | Drag a window tab along the tmux status bar with the mouse to move that window |
| [`tmux-scroll-revamped`](https://github.com/tmux-revamped/tmux-scroll-revamped) | Send the mouse wheel to apps that scroll themselves and into tmux copy-mode everywhere else |
| [`tmux-sensible-revamped`](https://github.com/tmux-revamped/tmux-sensible-revamped) | Sensible tmux defaults, gated by tmux version and terminal, that leave the options you set alone |
| [`tmux-tiling-revamped`](https://github.com/tmux-revamped/tmux-tiling-revamped) | Tiling window management for tmux: eight layouts including BSP dwindle and spiral, with layout undo |
| [`tmux-time-revamped`](https://github.com/tmux-revamped/tmux-time-revamped) | Local and world clocks for the tmux status bar, colored by time of day, with countdowns and a DST warning |
| [`tmux-weather-revamped`](https://github.com/tmux-revamped/tmux-weather-revamped) | Weather for the tmux status bar from wttr.in, fetched in the background so the status line never waits |

<!-- family:end -->
