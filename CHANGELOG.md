# Changelog

## [3.1.1](https://github.com/tmux-revamped/tmux-persist-revamped/compare/v3.1.0...v3.1.1) (2027-01-01)

### Bug Fixes

* **agent:** run the macOS login agent interactive ([6665e23](https://github.com/tmux-revamped/tmux-persist-revamped/commit/6665e23e3728fa2470634686bab90ebbb45feaf8))
* **cache:** claim the refresh lock atomically ([545b5a6](https://github.com/tmux-revamped/tmux-persist-revamped/commit/545b5a65b04f8166f2fd8879297f101236594ad2))

## [3.1.0](https://github.com/tmux-revamped/tmux-persist-revamped/compare/v3.0.0...v3.1.0) (2026-12-28)

### Bug Fixes

* **agent:** record PATH in the login agent ([ec09b9a](https://github.com/tmux-revamped/tmux-persist-revamped/commit/ec09b9ab8370d2e326f805dbf13eba1d0ab0b967))
* **ci:** keep node_modules out of coverage gate ([0672add](https://github.com/tmux-revamped/tmux-persist-revamped/commit/0672addf97937308d5e20ca104457c9cd9cac4e7))
* **restore:** keep a window running a program ([36ed669](https://github.com/tmux-revamped/tmux-persist-revamped/commit/36ed669f85fb7c8735e507240d32c82d344fd921))

### Features

* notify when a save fails ([b9c498c](https://github.com/tmux-revamped/tmux-persist-revamped/commit/b9c498c355048c56c27e6a3a72d8d834f052c9a1))

## [3.0.0](https://github.com/tmux-revamped/tmux-persist-revamped/compare/v2.0.0...v3.0.0) (2026-12-18)

* feat!: add loss guard, watch, reopen and history ([b5b9822](https://github.com/tmux-revamped/tmux-persist-revamped/commit/b5b9822df631bcd23055643a95c27757fc1e7464))

### Bug Fixes

* offer no file after a fish option's value ([7a06c8c](https://github.com/tmux-revamped/tmux-persist-revamped/commit/7a06c8ca6a2e28260544776bede0312814c5b23d))
* type a restored line after the shell prompt ([8c5006e](https://github.com/tmux-revamped/tmux-persist-revamped/commit/8c5006eb64295c5cb4f7da59c295515d1b5c47b5))

### Features

* add import, session globs and scrollback ([abc1a3b](https://github.com/tmux-revamped/tmux-persist-revamped/commit/abc1a3b78923ca78b38f5b635cb3184b693f4c11))
* guard session names and restart ssh logins ([8347998](https://github.com/tmux-revamped/tmux-persist-revamped/commit/83479986ee6c8ea387e120122ebc171b6c9676c7))
* match codex and opencode sessions by pane ([303bfda](https://github.com/tmux-revamped/tmux-persist-revamped/commit/303bfda9a8cd1437a7cc748bd3fc8e9ca0052b47))
* reuse the capture of a pane with no output ([aaf4498](https://github.com/tmux-revamped/tmux-persist-revamped/commit/aaf44987b30d44f58330190c68a7206c0823c7d5))

### BREAKING CHANGES

* ssh, mosh and watch left the default processes
list, so a restore types their saved line at the prompt instead of
running it. Add them to @persist_revamped_processes to run them again.

## [2.0.0](https://github.com/tmux-revamped/tmux-persist-revamped/compare/v1.5.3...v2.0.0) (2026-12-03)

* feat!: rewrite the plugin in POSIX sh ([38ece2f](https://github.com/tmux-revamped/tmux-persist-revamped/commit/38ece2fad572443d823ffde26f48f36f8c784cc7))

### BREAKING CHANGES

* the scripts moved from src/ to bin/persist-revamped.
An option set to nothing now means its default, where an empty
interval turned the timed save off and an empty ai_resume turned
resume off: set them to 0 for that. A default key, C-s or C-r, that
another binding already holds is skipped and doctor names it. A slot
name with a slash or a leading dot is refused. merge without a session
exits 1, where it exited 2. @persist_revamped_worker_pid is now
@persist_revamped_save_ticker_pid, @tmux_plugin_enable_logging is now
@persist_revamped_enable_logging, the log folder is
~/.tmux/persist-revamped-logs, and PERSIST_DRY_RUN,
PERSIST_FAKE_PANE_CMD and PERSIST_WORKER_SLEEP are gone.

## [1.5.3](https://github.com/tmux-revamped/tmux-persist-revamped/compare/v1.5.2...v1.5.3) (2026-11-19)

### Bug Fixes

* say why restore and the picker do nothing ([d4e9e89](https://github.com/tmux-revamped/tmux-persist-revamped/commit/d4e9e89b9c89d3b1c2f301bd5f1c7f9b34ff1a8e))

## [1.5.2] - 2026-11-17

### Fixed

* A restore opened a window or a pane in the wrong folder when the saved
  folder's path held a `#` that tmux reads as a format, such as `#S`. The
  folder is now handed to tmux with each `#` doubled.

## [1.5.1] - 2026-11-17

### Fixed

* A checkout path holding a quote or a `#` broke the keys, the boot calls and
  the event hook, because the entry point wrote the path into each tmux
  command in plain single quotes. It now escapes a quote and writes each `#`
  through `printf '%b'`, so the path reads the same in `run-shell`, a hook
  and the picker popup on every tmux version.

## [1.5.0] - 2026-11-15

### Added

* `@persist_revamped_ai_resume`, on by default, resumes the AI coding session a
  pane was running. Claude Code comes back in its exact session, read from the
  record it keeps for each running process. Codex, OpenCode, Copilot, Crush,
  Gemini, Qwen, Amp and Aider resume their most recent session. A tool running
  under node, bun, deno or Python is recognized by its script.

### Fixed

* A restore opened panes in the server's starting directory and then typed a
  `cd` into each one, but only into panes whose shell had already started, so
  some panes came back in the wrong directory at random. Every window and pane
  is now created in its saved directory, and nothing is typed to get there.
* A program on the replay list was skipped when the new pane's shell had not
  started yet. A restore now waits up to five seconds for the shell before
  typing into the pane.

## [1.4.0] - 2026-10-27

### Fixed

* On bash 5.2 and later, a home directory or host name holding `&` or a
  backslash came out altered when `$HOME` and `$HOSTNAME` were expanded in
  `@persist_revamped_dir`. Both are now inserted verbatim.
* Two config reloads that overlapped could each start an auto-save worker, and
  only one pid was recorded, so the other worker ran for the life of the
  server. A worker now exits once the recorded worker pid no longer names it.
* Turning on event saves replaced any `session-closed` or `window-unlinked`
  hook the user had set, because the plugin set the whole hook array. It now
  appends its hook once, leaves other hooks alone, and removes only its own
  hook when event saves are off.
* Any server whose socket file was named `default`, such as one started with
  `-S /some/dir/default`, saved over the default server's file. Only the real
  default socket under `${TMUX_TMPDIR:-/tmp}/tmux-<uid>/` saves at the top
  level now. A server started with `-S` elsewhere saves under a directory
  named from its full socket path, so its existing saves stay in the old
  `servers/<name>/` directory until moved.
* A restore or merge of session `work` treated an existing `work2` as that
  session, because tmux matches a session target by prefix when no exact name
  exists, so the saved windows landed in the wrong session or the merge was
  skipped. Session checks now match the name exactly.
* With `@persist_revamped_boot` on, every config reload unloaded and reloaded
  the login agent, and because the agent runs at load that ran the boot
  command again each time. The agent is now written and reloaded only when its
  content changed or it is not loaded.
* A restore replayed a pane's saved full command line by typing it into the
  shell, so a line holding `;`, `|`, `&`, `$(`, backticks, quotes or
  redirections ran differently from the original program. Such a line now
  restores only the bare program name.
* Reading the window and pane listings split fields on tabs, and tab is
  whitespace to `read`, so an empty window name or pane path shifted every
  later field. An empty path moved the pane's command out of its slot, which
  let a sensitive pane such as `ssh` be captured despite redaction. The
  listings now use an ASCII unit separator.
* Pruning a named slot's history also deleted the history of any slot whose
  name extends it, so trimming `work` removed saves of `work-2`. Pruning now
  considers only files named exactly after the slot followed by a timestamp.
* The auto-save worker ran until its socket file disappeared, and a server
  killed without cleanup leaves that file behind, so one worker per such server
  ran forever; seven had piled up on one machine. The worker now exits once the
  server stops answering.
* A restore rebuilds every window at its saved index. It used to append each
  window after the ones a session already held while still sending panes,
  layouts, and selection to the saved index, so a restore on start after the boot
  command had created its session shifted every window's contents one place and
  kept the boot command's empty window, which the next save then persisted. On
  server start the boot command's lone default-shell window is now replaced or
  dropped, and a saved index that a live window already holds is remapped to the
  index the window was given.
* A save no longer replaces a populated save file with an empty one. A dump is
  empty whenever the server holds no session, which happens while a server starts
  and while it closes its last session, so a close-event save could wipe the
  environment it was meant to protect.
* Saves are scoped to the server that wrote them. Only the default socket writes
  to the top of the save directory; any other server writes under
  `servers/<socket>/`. Every tmux server on a machine reads the same config, so
  without this one server's state overwrites another's.
* One save at a time. A lock around the write stops two saves from interleaving,
  and a lock left by a killed save is taken over after two minutes.
* No auto-save worker is started when `@persist_revamped_interval` is `0`, which
  is documented as auto-save off. The worker used to spawn anyway and wake every
  minute to decide it had nothing to do.

### Added

* A save history. Every save is written as its own timestamped file under
  `history/` and the slot path becomes a symlink to the newest one, so a bad save
  can never destroy an earlier one and rolling back is repointing the link. A save
  identical to the previous one is dropped. `@persist_revamped_backups` now means
  how many saves the history keeps, default 5, and the old `backups/` directory is
  no longer written; an existing one can be deleted.
* `@persist_revamped_boot`, off by default, installs a launchd agent on macOS or a
  systemd user unit on Linux that starts a tmux server at login, with
  `@persist_revamped_boot_command` and `@persist_revamped_boot_label` to shape it.
  Restore-on-start needs a server to exist, and a freshly booted machine has none
  until a terminal is opened. Commands: `boot-install`, `boot-uninstall`,
  `boot-sync`.
* `@persist_revamped_halt_file`, defaulting to `no-restore` in the save directory,
  skips restore-on-start while it exists. It is the escape hatch for a restore that
  brings back something broken.
* `@persist_revamped_scope_socket`, on by default, to turn per-server scoping off
  for someone who deliberately shares one save across sockets.
* `@persist_revamped_dir` now expands a leading `~`, `$HOME` and `$HOSTNAME`, so
  the option can be written the way a path is normally written and one config can
  give each host its own directory.

## [1.3.0] - 2026-06-30

### Added

* Named save slots. `save <slot>` and `restore <slot>` park and swap whole
  environments under their own files; the unnamed slot stays the legacy
  `last.txt`. `slots` lists them and `pick` restores one through an fzf popup,
  bound only when `@persist_revamped_pick_key` is set.
* Full layout fidelity. The window zoom state is now saved and reapplied on
  restore alongside the exact layout, active window, and active pane.
* Vim and Neovim session restore. With `@persist_revamped_vim_sessions` on, a
  pane whose editor left a `Session.vim` reopens with `nvim -S` into a fresh
  shell pane instead of a bare editor.
* Selective merge restore. `merge <session>` restores a single session and never
  when it already exists, so a running environment is never clobbered.
* Sensitive-pane redaction. Capture skips the scrollback of panes running `ssh`,
  `sudo`, and similar; extend the list with `@persist_revamped_redact`.
* Event-based saves. With `@persist_revamped_event_debounce` set, genuine close
  events trigger a debounced save; the boot grace window still suppresses it.
* Host-portable saves. With `@persist_revamped_rewrite_home` on, a directory
  saved under one home is replayed under the current home.
* Save and restore hooks: `@persist_revamped_pre_save_hook`,
  `_post_save_hook`, `_pre_restore_hook`, and `_post_restore_hook`.
* Rolling backups. `@persist_revamped_backups` keeps that many timestamped
  copies of a save, pruning the oldest.
* Inspection commands: `preview` summarizes a save, `verify` checks its
  integrity and staleness, and `doctor` reports what was found on the host. Save
  files now carry a schema-version header.

## [1.2.1] - 2026-06-24

### Fixed

* Restore now runs only once per server lifetime instead of on every config
  reload. The entry point calls `boot` on each plugin load, so a `source-file`
  used to re-run a full restore against the live session. A server-scoped marker
  now tells a genuine server start apart from a reload.
* Restore never sends keystrokes to a pane that is not a shell. A restore against
  a live server could resolve to a window already running a program and inject a
  `cd`, a repaint, or a replayed command into it. Each pane's current command is
  checked, and the directory, repaint, and program replay are skipped for any
  pane that is not an interactive shell.

## [1.2.0] - 2026-06-24

### Added

* Optional full command-line restore. With `@persist_revamped_capture_args` set
  to `on`, a restorable program is replayed with its arguments (`vim src/app.ts`
  rather than bare `vim`). The argument capture reads the pane shell's foreground
  child from `ps`, picking the correct flags per userland, and falls back to the
  bare command whenever the arguments cannot be resolved, so a restore never
  replays a wrong command.

## [1.1.0] - 2026-06-24

### Added

* Optional pane-content repaint. With `@persist_revamped_capture_panes` set to
  `on`, each pane's visible text is saved and redrawn on restore. The content is
  catted from a temporary file rather than typed, so it can never run as
  commands, and trailing blank lines are trimmed so the restored screen is not
  scrolled away (upstream resurrect #549, #503).

## [1.0.0] - 2026-06-23

### Added

* Save the full tmux environment: sessions, windows, panes, layouts, and working
  directories, with `prefix + C-s`.
* Restore it with `prefix + C-r`, replaying an allow-listed foreground program in
  each pane, reapplying each window's saved layout, and returning focus to the
  window and pane that were active.
* Auto-save on a configurable interval from a detached worker that never writes
  into `status-right`.
* Restore on server start, guarded by a boot grace window so the first auto-save
  cannot overwrite what was just restored.
* An escaped, fixed-locale save format that round-trips empty fields, embedded
  tabs, backslashes, and spaces without corruption.
* Atomic, exit-gated saves: a temp file renamed into place, and the auto-save
  timestamp advanced only when the save succeeds.
* Server counting from the socket directory instead of scanning process
  arguments, which stays quiet on macOS after sleep.
* Configurable keys, interval, save directory, replay list, restore-on-start, and
  boot grace.
