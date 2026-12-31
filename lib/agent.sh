#!/bin/sh

[ -n "${PERSIST_REVAMPED_AGENT_LOADED:-}" ] && return 0
PERSIST_REVAMPED_AGENT_LOADED=1

# shellcheck source=SCRIPTDIR/../lib/persist.sh
. "${REVAMPED_LIB:?}/persist.sh"

persist_agent_label() {
  persist_opt boot_label || return
  persist_is_label "${PERSIST_REVAMPED_OUT}" || PERSIST_REVAMPED_OUT="${PERSIST_REVAMPED_DEFAULT_LABEL}"
}

persist_agent_path() {
  if revamped_is_macos; then
    PERSIST_REVAMPED_AGENT="${HOME}/Library/LaunchAgents/$1.plist"
    return 0
  fi
  PERSIST_REVAMPED_AGENT="${HOME}/.config/systemd/user/$1.service"
}

persist_agent_escape() {
  if revamped_is_macos; then
    printf '%s\n' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'
    return 0
  fi
  printf '%s\n' "$1" | sed -e 's/[\\"]/\\&/g' -e 's/%/%%/g'
}

persist_agent_recorded() {
  [ -f "$1" ] || return 0
  if revamped_is_macos; then
    sed -n '/<key>PATH<\/key>/{n;s/^ *<string>\(.*\)<\/string>$/\1/p;}' "$1"
    return 0
  fi
  sed -n 's/^Environment="PATH=\(.*\)"$/\1/p' "$1"
}

persist_agent_search_path() {
  if [ "$3" = keep ]; then
    persist_agent_search_path_kept=$(persist_agent_recorded "$1")
    persist_agent_search_path_folder=$(persist_agent_escape "${2%/*}")
    case ":${persist_agent_search_path_kept}:" in
    *":${persist_agent_search_path_folder}:"*)
      printf '%s\n' "${persist_agent_search_path_kept}"
      return 0
      ;;
    *) ;;
    esac
  fi
  persist_agent_escape "${PATH}"
}

persist_agent_plist() {
  printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>'
  printf '%s\n' '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">'
  printf '%s\n' '<plist version="1.0">'
  printf '%s\n' '<dict>'
  printf '  <key>Label</key>\n  <string>%s</string>\n' "$1"
  printf '%s\n' '  <key>ProgramArguments</key>'
  printf '%s\n' '  <array>'
  printf '    <string>%s</string>\n' "$2"
  persist_agent_plist_rest="$3"
  while [ -n "${persist_agent_plist_rest}" ]; do
    persist_agent_plist_word="${persist_agent_plist_rest%% *}"
    persist_agent_plist_rest="${persist_agent_plist_rest#"${persist_agent_plist_word}"}"
    persist_agent_plist_rest="${persist_agent_plist_rest# }"
    [ -z "${persist_agent_plist_word}" ] || printf '    <string>%s</string>\n' "${persist_agent_plist_word}"
  done
  printf '%s\n' '  </array>'
  printf '%s\n' '  <key>EnvironmentVariables</key>'
  printf '%s\n' '  <dict>'
  printf '    <key>PATH</key>\n    <string>%s</string>\n' "$4"
  printf '%s\n' '  </dict>'
  printf '%s\n' '  <key>RunAtLoad</key>'
  printf '%s\n' '  <true/>'
  printf '%s\n' '  <key>ProcessType</key>'
  printf '%s\n' '  <string>Interactive</string>'
  printf '%s\n' '</dict>'
  printf '%s\n' '</plist>'
}

persist_agent_unit() {
  printf '%s\n' '[Unit]'
  printf '%s\n' 'Description=tmux server'
  printf '%s\n' ''
  printf '%s\n' '[Service]'
  printf '%s\n' 'Type=forking'
  printf 'Environment="PATH=%s"\n' "$3"
  printf 'ExecStart=%s %s\n' "$1" "$2"
  printf 'ExecStop=%s kill-server\n' "$1"
  printf '%s\n' 'KillMode=none'
  printf '%s\n' 'RemainAfterExit=yes'
  printf '%s\n' ''
  printf '%s\n' '[Install]'
  printf '%s\n' 'WantedBy=default.target'
}

persist_agent_loaded() {
  if revamped_is_macos; then
    launchctl list "$1" >/dev/null 2>&1
    return $?
  fi
  systemctl --user is-enabled --quiet "$1" >/dev/null 2>&1
}

persist_agent_load() {
  if revamped_is_macos; then
    launchctl unload "$1" >/dev/null 2>&1 || :
    launchctl load "$1" >/dev/null 2>&1 || :
    return 0
  fi
  systemctl --user daemon-reload >/dev/null 2>&1 || :
  systemctl --user enable "$2" >/dev/null 2>&1 || :
}

persist_agent_unload() {
  if revamped_is_macos; then
    launchctl unload "$1" >/dev/null 2>&1 || :
    return 0
  fi
  systemctl --user disable "$2" >/dev/null 2>&1 || :
  systemctl --user daemon-reload >/dev/null 2>&1 || :
}

persist_agent_backup() {
  [ -e "$1" ] || return 0
  persist_agent_backup_name="$1.bak"
  persist_agent_backup_count=0
  while [ -e "${persist_agent_backup_name}" ] && [ "${persist_agent_backup_count}" -lt 99 ]; do
    persist_agent_backup_count=$((persist_agent_backup_count + 1))
    persist_agent_backup_name="$1.bak.${persist_agent_backup_count}"
  done
  cp -f "$1" "${persist_agent_backup_name}"
}

persist_agent_write() {
  mkdir -p "${1%/*}" 2>/dev/null || return 1
  persist_agent_write_tmp="$1.tmp.$$"
  printf '%s\n' "$2" >"${persist_agent_write_tmp}" 2>/dev/null || return 1
  persist_agent_backup "$1"
  mv -f "${persist_agent_write_tmp}" "$1"
}

persist_agent_content() {
  if revamped_is_macos; then
    persist_agent_plist "$1" "$2" "$3" "$4"
    return 0
  fi
  persist_agent_unit "$2" "$3" "$4"
}

persist_boot_install() {
  persist_agent_label
  persist_boot_install_label="${PERSIST_REVAMPED_OUT}"
  persist_agent_path "${persist_boot_install_label}"
  persist_boot_install_path="${PERSIST_REVAMPED_AGENT}"
  persist_boot_install_bin=$(command -v tmux 2>/dev/null) || persist_boot_install_bin=""
  if [ -z "${persist_boot_install_bin}" ]; then
    revamped_log_error persist_boot_install "no tmux on PATH"
    return 1
  fi
  persist_boot_install_search=$(persist_agent_search_path "${persist_boot_install_path}" "${persist_boot_install_bin}" "${1:-}")
  persist_opt boot_command
  persist_boot_install_content=$(persist_agent_content "${persist_boot_install_label}" "${persist_boot_install_bin}" "${PERSIST_REVAMPED_OUT}" "${persist_boot_install_search}")
  persist_boot_install_current=$(cat "${persist_boot_install_path}" 2>/dev/null) || persist_boot_install_current=""
  if [ "${persist_boot_install_current}" != "${persist_boot_install_content}" ] || ! persist_agent_loaded "${persist_boot_install_label}"; then
    persist_agent_write "${persist_boot_install_path}" "${persist_boot_install_content}" || {
      revamped_log_error persist_boot_install "could not write ${persist_boot_install_path}"
      return 1
    }
    persist_agent_load "${persist_boot_install_path}" "${persist_boot_install_label}"
  fi
  printf '%s\n' "${persist_boot_install_path}"
}

persist_boot_uninstall() {
  persist_agent_label || return
  persist_boot_uninstall_label="${PERSIST_REVAMPED_OUT}"
  persist_agent_path "${persist_boot_uninstall_label}"
  [ -e "${PERSIST_REVAMPED_AGENT}" ] || return 0
  persist_agent_unload "${PERSIST_REVAMPED_AGENT}" "${persist_boot_uninstall_label}"
  rm -f "${PERSIST_REVAMPED_AGENT}" || return
  printf '%s\n' "${PERSIST_REVAMPED_AGENT}"
}

persist_boot_sync() {
  persist_opt boot || return
  if [ "${PERSIST_REVAMPED_OUT}" = on ]; then
    persist_boot_install keep >/dev/null || return 1
    return 0
  fi
  persist_boot_uninstall >/dev/null
}

persist_agent_exists() {
  persist_agent_label
  persist_agent_path "${PERSIST_REVAMPED_OUT}"
  [ -f "${PERSIST_REVAMPED_AGENT}" ]
}
