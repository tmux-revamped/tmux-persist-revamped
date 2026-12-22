# shellcheck shell=bash

_persist_revamped_reply() {
  local words
  words=$(compgen "$@") || :
  IFS=$'\n' read -r -d '' -a COMPREPLY <<<"${words}" || :
}

_persist_revamped() {
  local cur prev first names
  cur="${COMP_WORDS[COMP_CWORD]}"
  prev="${COMP_WORDS[COMP_CWORD - 1]}"
  first="${COMP_WORDS[1]:-}"

  case "${prev}" in
  --theme)
    _persist_revamped_reply -W "kodougu catppuccin-mocha catppuccin-latte dracula nord gruvbox tokyo-night mono" -- "${cur}" || :
    return
    ;;
  --scope-socket | --restore-on-start | --capture-panes | --capture-args | --ai-resume | --rewrite-home | --vim-sessions | --boot)
    _persist_revamped_reply -W "on off" -- "${cur}" || :
    return
    ;;
  --notify)
    _persist_revamped_reply -W "0 1" -- "${cur}" || :
    return
    ;;
  --interval | --watch | --dir | --halt-file | --processes | --boot-grace | --redact | --scrollback | --track | --ignore | --backups | --event-debounce | --loss-grace | --pre-save-hook | --post-save-hook | --pre-restore-hook | --post-restore-hook | --stale-secs | --boot-command | --boot-label)
    return
    ;;
  *) ;;
  esac

  case "${first}:${COMP_CWORD}" in
  save:2 | restore:2 | preview:2 | verify:2 | merge:3)
    names=$(persist-revamped slots 2>/dev/null) || names=""
    _persist_revamped_reply -W "${names}" -- "${cur}" || :
    return
    ;;
  merge:2)
    names=$(tmux list-sessions -F '#S' 2>/dev/null) || names=""
    _persist_revamped_reply -W "${names}" -- "${cur}" || :
    return
    ;;
  *) ;;
  esac

  _persist_revamped_reply -W "apply save restore merge slots pick history rewind import closed reopen preview verify auto event daemon boot boot-install boot-uninstall boot-sync doctor version help --interval --watch --dir --halt-file --processes --boot-grace --redact --backups --event-debounce --loss-grace --pre-save-hook --post-save-hook --pre-restore-hook --post-restore-hook --stale-secs --boot-command --boot-label --scope-socket --restore-on-start --capture-panes --capture-args --ai-resume --rewrite-home --vim-sessions --boot --notify --theme" -- "${cur}" || :
}

complete -F _persist_revamped persist-revamped
