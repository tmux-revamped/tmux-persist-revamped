#!/bin/sh

[ -n "${PERSIST_REVAMPED_LOGIN_LOADED:-}" ] && return 0
PERSIST_REVAMPED_LOGIN_LOADED=1

persist_login_flags() {
  case "$1" in
  ssh)
    PERSIST_REVAMPED_V_VALUES='BbcDEeFIiJLlmOopQRSWw'
    PERSIST_REVAMPED_V_UNSAFE='EFOoSW'
    ;;
  mosh)
    PERSIST_REVAMPED_V_VALUES='p'
    PERSIST_REVAMPED_V_UNSAFE=''
    ;;
  *) return 1 ;;
  esac
}

persist_login_has() {
  case "$1" in
  *"$2"*) return 0 ;;
  *) return 1 ;;
  esac
}

persist_login_short() {
  persist_login_short_rest="$1"
  while [ -n "${persist_login_short_rest}" ]; do
    persist_login_short_char="${persist_login_short_rest%"${persist_login_short_rest#?}"}"
    persist_login_short_rest="${persist_login_short_rest#?}"
    ! persist_login_has "${PERSIST_REVAMPED_V_UNSAFE}" "${persist_login_short_char}" || return 1
    persist_login_has "${PERSIST_REVAMPED_V_VALUES}" "${persist_login_short_char}" || continue
    [ -n "${persist_login_short_rest}" ] || PERSIST_REVAMPED_V_SKIP=1
    return 0
  done
  return 0
}

persist_login_word() {
  case "$1" in
  -- | --ssh* | --server* | --client*) return 1 ;;
  --*) return 0 ;;
  -?*) persist_login_short "${1#-}" ;;
  *) PERSIST_REVAMPED_V_HOSTS=$((PERSIST_REVAMPED_V_HOSTS + 1)) ;;
  esac
}

persist_login_safe() {
  persist_login_flags "$1" || return 1
  persist_replay_safe "$2" || return 1
  persist_login_safe_rest="${2#* }"
  [ "${persist_login_safe_rest}" != "$2" ] || return 1
  PERSIST_REVAMPED_V_HOSTS=0
  PERSIST_REVAMPED_V_SKIP=0
  while [ -n "${persist_login_safe_rest}" ]; do
    persist_login_safe_word="${persist_login_safe_rest%% *}"
    persist_login_safe_rest="${persist_login_safe_rest#"${persist_login_safe_word}"}"
    persist_login_safe_rest="${persist_login_safe_rest# }"
    [ "${PERSIST_REVAMPED_V_SKIP}" = 0 ] || {
      PERSIST_REVAMPED_V_SKIP=0
      continue
    }
    persist_login_word "${persist_login_safe_word}" || return 1
  done
  [ "${PERSIST_REVAMPED_V_HOSTS}" = 1 ] && [ "${PERSIST_REVAMPED_V_SKIP}" = 0 ]
}
