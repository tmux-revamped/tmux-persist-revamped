#!/bin/sh

[ -n "${PERSIST_REVAMPED_CAPTURE_LOADED:-}" ] && return 0
PERSIST_REVAMPED_CAPTURE_LOADED=1

persist_capture_begin() {
  PERSIST_REVAMPED_V_PANES=""
  PERSIST_REVAMPED_V_SEEN=" "
  persist_save_dir || return 0
  persist_capture_begin_dir="${PERSIST_REVAMPED_OUT}/panes"
  if [ "${PERSIST_REVAMPED_V_CAPTURE}" = on ] && [ ! -d "${persist_capture_begin_dir}" ]; then
    mkdir -m 0700 "${persist_capture_begin_dir}" 2>/dev/null || return 0
  fi
  PERSIST_REVAMPED_V_PANES="${persist_capture_begin_dir}"
  persist_now
  PERSIST_REVAMPED_V_WALL="${PERSIST_REVAMPED_OUT}"
}

persist_capture_end() {
  [ -n "${PERSIST_REVAMPED_V_PANES}" ] || return 0
  set --
  for persist_capture_end_file in "${PERSIST_REVAMPED_V_PANES}"/*; do
    [ -f "${persist_capture_end_file}" ] || continue
    case "${PERSIST_REVAMPED_V_SEEN}" in
    *" ${persist_capture_end_file##*/} "*) continue ;;
    *) set -- "$@" "${persist_capture_end_file}" ;;
    esac
  done
  [ "$#" = 0 ] || rm -f -- "$@"
}

persist_dump_content() {
  persist_dump_content_raw=$(tmux capture-pane -p -S "-${PERSIST_REVAMPED_V_SCROLLBACK}" -t "$1" 2>/dev/null) || persist_dump_content_raw=""
  persist_strip_blanks "${persist_dump_content_raw}"
}

persist_pane_content() {
  persist_pane_content_mark="$4 ${PERSIST_REVAMPED_V_SCROLLBACK}"
  persist_cache_file "$2"
  persist_pane_content_file="${PERSIST_REVAMPED_OUT}"
  [ -z "${persist_pane_content_file}" ] || ! persist_cache_read "${persist_pane_content_file}" "${persist_pane_content_mark}" || return 0
  persist_pane_content_raw=$(persist_dump_content "$1")
  persist_field "${persist_pane_content_raw}"
  [ -z "${persist_pane_content_file}" ] || persist_cache_write "${persist_pane_content_file}" "${persist_pane_content_mark}" "${PERSIST_REVAMPED_OUT}" "$3"
}

persist_cache_file() {
  PERSIST_REVAMPED_OUT=""
  [ -n "${PERSIST_REVAMPED_V_PANES}" ] && persist_is_number "${1#%}" || return 0
  PERSIST_REVAMPED_V_SEEN="${PERSIST_REVAMPED_V_SEEN}${1#%} "
  PERSIST_REVAMPED_OUT="${PERSIST_REVAMPED_V_PANES}/${1#%}"
}

persist_cache_read() {
  [ -f "$1" ] || return 1
  persist_cache_read_all=$(cat -- "$1" 2>/dev/null) || return 1
  case "${persist_cache_read_all}" in
  *"${PERSIST_REVAMPED_NL}"*) persist_cache_read_mark="${persist_cache_read_all##*"${PERSIST_REVAMPED_NL}"}" ;;
  *) return 1 ;;
  esac
  [ "${persist_cache_read_mark}" = "$2" ] || return 1
  PERSIST_REVAMPED_OUT="${persist_cache_read_all%"${PERSIST_REVAMPED_NL}"*}"
}

persist_cache_write() {
  persist_is_number "$4" && [ "$4" -lt "${PERSIST_REVAMPED_V_WALL}" ] || return 0
  printf '%s\n%s\n' "$3" "$2" 2>/dev/null >"$1" || :
}
