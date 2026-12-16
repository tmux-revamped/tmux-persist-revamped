#!/bin/sh

[ -n "${PERSIST_REVAMPED_IMPORT_LOADED:-}" ] && return 0
PERSIST_REVAMPED_IMPORT_LOADED=1

# shellcheck source=SCRIPTDIR/../lib/persist.sh
. "${REVAMPED_LIB:?}/persist.sh"

persist_resurrect_default() {
  if [ -d "${HOME}/.tmux/resurrect" ]; then
    printf '%s/.tmux/resurrect/last' "${HOME}"
    return 0
  fi
  printf '%s/tmux/resurrect/last' "${XDG_DATA_HOME:-${HOME}/.local/share}"
}

persist_resurrect_convert() {
  LC_ALL=C awk -F '\t' -v home="$2" -v now="$3" '
    function esc(v,    out, i, c) { out = ""; for (i = 1; i <= length(v); i++) { c = substr(v, i, 1); out = out (c == "\\" ? "\\\\" : c) } return out }
    function bare(v) { sub(/^:/, "", v); return v }
    $1 == "window" && NF >= 7 { zoom = index($6, "Z") > 0 ? 1 : 0; print "window\t" esc($2) "\t" $3 "\t" esc(bare($4)) "\t" $5 "\t" $7 "\t" zoom; windows++; next }
    $1 == "pane" && NF >= 11 { dir = bare($8); gsub(/\\ /, " ", dir); print "pane\t" esc($2) "\t" $3 "\t" $6 "\t" $9 "\t" esc(dir) "\t" esc($10) "\t\t" esc(bare($11)) }
    END { if (windows == 0) { exit 1 } print "header\t1\t" esc(home) "\t" now }
  ' "$1"
}

persist_import_count() {
  awk -F '\t' '$1 == "window" { seen[$2] = 1 } END { n = 0; for (name in seen) { n++ } print n }' "$1"
}

persist_import_place() {
  persist_save_dir || return
  persist_slot_file "${PERSIST_REVAMPED_OUT}" resurrect
  PERSIST_REVAMPED_FILE="${PERSIST_REVAMPED_OUT}"
  mkdir -p "${PERSIST_REVAMPED_FILE%/*}/history" || return
  persist_now
  persist_history_name "${PERSIST_REVAMPED_FILE}" "${PERSIST_REVAMPED_FILE%/*}/history" "${PERSIST_REVAMPED_OUT}"
}

persist_import() {
  persist_import_file="${1:-}"
  [ -n "${persist_import_file}" ] || persist_import_file=$(persist_resurrect_default)
  [ -f "${persist_import_file}" ] || revamped_cli_usage_error "no tmux-resurrect save at ${persist_import_file}" || return
  persist_import_place || return
  persist_import_name="${PERSIST_REVAMPED_OUT}"
  PERSIST_REVAMPED_TMP_ITEM=$(mktemp "${PERSIST_REVAMPED_FILE%/*}/.import.XXXXXX") || return 1
  persist_now
  if ! persist_resurrect_convert "${persist_import_file}" "${HOME}" "${PERSIST_REVAMPED_OUT}" >"${PERSIST_REVAMPED_TMP_ITEM}"; then
    persist_cleanup || return
    revamped_cli_usage_error "${persist_import_file} holds no window, so it is not a tmux-resurrect save" || return
  fi
  persist_adopt "${PERSIST_REVAMPED_FILE}"
  mv -f "${PERSIST_REVAMPED_TMP_ITEM}" "${PERSIST_REVAMPED_FILE%/*}/history/${persist_import_name}" || return
  PERSIST_REVAMPED_TMP_ITEM=""
  ln -sfn "history/${persist_import_name}" "${PERSIST_REVAMPED_FILE}" || return
  persist_import_sessions=$(persist_import_count "${PERSIST_REVAMPED_FILE}") || return
  persist_import_noun='sessions are'
  [ "${persist_import_sessions}" != 1 ] || persist_import_noun='session is'
  printf 'Imported. %s %s in the slot resurrect. Restore with: persist-revamped restore resurrect\n' "${persist_import_sessions}" "${persist_import_noun}"
}
