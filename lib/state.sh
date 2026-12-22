#!/bin/sh

[ -n "${PERSIST_REVAMPED_STATE_LOADED:-}" ] && return 0
PERSIST_REVAMPED_STATE_LOADED=1

PERSIST_REVAMPED_SETTINGS='interval	15
watch	10
dir
scope_socket	on
halt_file
processes
restore_on_start	off
boot_grace	60
capture_panes	off
capture_args	off
scrollback	0
track
ignore
ai_resume	on
redact
backups	5
event_debounce	0
loss_grace	15
pre_save_hook
post_save_hook
pre_restore_hook
post_restore_hook
rewrite_home	off
vim_sessions	off
stale_secs	0
boot	off
boot_command	new-session -d
boot_label	tmux-persist-revamped
save_key	C-s
restore_key	C-r
pick_key
notify	0'
PERSIST_REVAMPED_NAMES='interval watch dir scope_socket halt_file processes restore_on_start boot_grace capture_panes capture_args scrollback track ignore ai_resume redact backups event_debounce loss_grace pre_save_hook post_save_hook pre_restore_hook post_restore_hook rewrite_home vim_sessions stale_secs boot boot_command boot_label save_key restore_key pick_key notify'
PERSIST_REVAMPED_CARRIED='interval watch dir scope_socket halt_file processes restore_on_start boot_grace capture_panes capture_args scrollback track ignore ai_resume redact backups event_debounce loss_grace pre_save_hook post_save_hook pre_restore_hook post_restore_hook rewrite_home vim_sessions stale_secs boot boot_command boot_label notify'
PERSIST_REVAMPED_KINDS='interval	number
watch	number
scope_socket	on off
restore_on_start	on off
boot_grace	number
capture_panes	on off
capture_args	on off
scrollback	number
ai_resume	on off
backups	number
event_debounce	number
loss_grace	number
rewrite_home	on off
vim_sessions	on off
stale_secs	number
boot	on off
notify	0 1'
PERSIST_REVAMPED_DEFAULT_SAVE_KEY='C-s'
PERSIST_REVAMPED_DEFAULT_RESTORE_KEY='C-r'
PERSIST_REVAMPED_DEFAULT_LABEL='tmux-persist-revamped'
PERSIST_REVAMPED_SCHEMA_VERSION=1
PERSIST_REVAMPED_TICK_SECONDS=60
PERSIST_REVAMPED_SHELL_TRIES=50
PERSIST_REVAMPED_LIST_TRIES=50
PERSIST_REVAMPED_PROC=/proc
PERSIST_REVAMPED_LOCK_MINUTES=2
PERSIST_REVAMPED_OPT_LAST_TS='@persist_revamped_last_ts'
PERSIST_REVAMPED_OPT_BOOT_TS='@persist_revamped_boot_ts'
PERSIST_REVAMPED_OPT_BOOTED='@persist_revamped_booted'
PERSIST_REVAMPED_OPT_EVENT_TS='@persist_revamped_event_ts'
PERSIST_REVAMPED_OPT_LOSS_TS='@persist_revamped_loss_ts'
PERSIST_REVAMPED_OPT_LOSS_SUM='@persist_revamped_loss_sum'
PERSIST_REVAMPED_OPT_CARRY='@persist_revamped_carry'
PERSIST_REVAMPED_TICKER='persist_revamped_save'
PERSIST_REVAMPED_OUT=''
PERSIST_REVAMPED_SKIPPED=''
PERSIST_REVAMPED_KEYS=''
PERSIST_REVAMPED_TMP_SAVE=''
PERSIST_REVAMPED_TMP_WORK=''
PERSIST_REVAMPED_TMP_LIVE=''
PERSIST_REVAMPED_TMP_ITEM=''
PERSIST_REVAMPED_TMP_PAINT=''
PERSIST_REVAMPED_TMP_LIST=''
PERSIST_REVAMPED_LOCK_HELD=''
PERSIST_REVAMPED_TICKED=''
PERSIST_REVAMPED_MAP=''
PERSIST_REVAMPED_LANDED=''
PERSIST_REVAMPED_CREATED=''
PERSIST_REVAMPED_PANE_CMD=''
PERSIST_REVAMPED_PANE_FULL=''
PERSIST_REVAMPED_PANE_AI=''
PERSIST_REVAMPED_PRINT=0
PERSIST_REVAMPED_BOUND=0
PERSIST_REVAMPED_RUN=''
PERSIST_REVAMPED_POP=''
PERSIST_REVAMPED_AGENT=''
PERSIST_REVAMPED_V_CAPTURE=''
PERSIST_REVAMPED_V_CAPTURE_ARGS=''
PERSIST_REVAMPED_V_SCROLLBACK=0
PERSIST_REVAMPED_V_FLAGS=""
PERSIST_REVAMPED_V_KEY=""
PERSIST_REVAMPED_V_OC_DIRS=""
PERSIST_REVAMPED_V_OC_ROWS=""
PERSIST_REVAMPED_V_OC_STALLED=0
PERSIST_REVAMPED_V_PAINT=''
PERSIST_REVAMPED_V_PANES=''
PERSIST_REVAMPED_V_SEEN=''
PERSIST_REVAMPED_V_WALL=0
PERSIST_REVAMPED_V_TRACK=''
PERSIST_REVAMPED_V_IGNORE=''
PERSIST_REVAMPED_V_AI=''
PERSIST_REVAMPED_V_REDACT=''
PERSIST_REVAMPED_V_FOREST=''
PERSIST_REVAMPED_V_GUARD=''
PERSIST_REVAMPED_HELD=''
PERSIST_REVAMPED_V_WATCH=''
PERSIST_REVAMPED_V_EVERY=1
PERSIST_REVAMPED_V_TICKS=0
PERSIST_REVAMPED_V_SEEN=''
PERSIST_REVAMPED_V_HISTORY=''
PERSIST_REVAMPED_V_BASE=''
PERSIST_REVAMPED_V_VALUES=''
PERSIST_REVAMPED_V_UNSAFE=''
PERSIST_REVAMPED_V_HOSTS=0
PERSIST_REVAMPED_V_SKIP=0
PERSIST_REVAMPED_R_PROCS=''
PERSIST_REVAMPED_R_VIM=''
PERSIST_REVAMPED_R_AI=''
PERSIST_REVAMPED_R_HOME=''
PERSIST_REVAMPED_R_FILTER=''
PERSIST_REVAMPED_R_HOLD=''
PERSIST_REVAMPED_R_DIRS=''
PERSIST_REVAMPED_R_DIR=''
PERSIST_REVAMPED_R_SEEN=''
PERSIST_REVAMPED_FILE=''
PERSIST_REVAMPED_NL='
'
PERSIST_REVAMPED_TAB="$(printf '\t')"
PERSIST_REVAMPED_US="$(printf '\037')"
REVAMPED_LOG_NS=persist-revamped
