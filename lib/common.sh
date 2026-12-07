#!/usr/bin/env bash
# lib/common.sh - shared helpers (source this file, do not run it)

TOOLKIT_LOG="${TOOLKIT_LOG:-/var/log/labtool.log}"

if [ -t 1 ]; then
  RED=$'\e[31m'
  GREEN=$'\e[32m'
  YELLOW=$'\e[33m'
  RESET=$'\e[0m'
else
  RED=""
  GREEN=""
  YELLOW=""
  RESET=""
fi

log() { # usage: log LEVEL message...   (LEVEL: INFO, OK, WARN, ERROR)
  local level="$1"
  shift
  local line
  line="$(date '+%F %T') [$level] $*"
  { echo "$line" >>"$TOOLKIT_LOG"; } 2>/dev/null || true
  case "$level" in
    ERROR) echo "${RED}${line}${RESET}" >&2 ;;
    WARN) echo "${YELLOW}${line}${RESET}" >&2 ;;
    OK) echo "${GREEN}${line}${RESET}" ;;
    *) echo "$line" ;;
  esac
}

die() {
  log ERROR "$*"
  exit 1
}

require_root() { [ "$(id -u)" -eq 0 ] || die "run this with sudo"; }
require_cmd() { command -v "$1" >/dev/null 2>&1 || die "missing command: $1"; }
is_integer() { [[ "$1" =~ ^[0-9]+$ ]]; }
