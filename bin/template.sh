#!/usr/bin/env bash
# bin/template.sh - starting point for every tool (copy it, then edit)
set -euo pipefail

LIB="${LABTOOL_LIB:-/usr/local/lib/labtool/common.sh}"
[ -r "$LIB" ] || LIB="$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
# shellcheck source=/dev/null
source "$LIB"

usage() {
  cat <<EOF
Usage: $(basename "$0") [-w PERCENT] [-c PERCENT] [-h]
  -w  warning threshold (default 80)
  -c  critical threshold (default 90)
  -h  show this help
EOF
}

# getopts only knows short options, so long flags are converted first
args=()
for a in "$@"; do
  case "$a" in
    --help) args+=("-h") ;;
    *) args+=("$a") ;;
  esac
done
set -- "${args[@]}"

WARN=80
CRIT=90
while getopts ":w:c:h" opt; do
  case "$opt" in
    w) WARN="$OPTARG" ;;
    c) CRIT="$OPTARG" ;;
    h)
      usage
      exit 0
      ;;
    :)
      usage
      die "option -$OPTARG needs a value"
      ;;
    \?)
      usage
      die "unknown option -$OPTARG"
      ;;
  esac
done
is_integer "$WARN" || die "-w must be a number"
is_integer "$CRIT" || die "-c must be a number"

log INFO "template ran with warn=$WARN crit=$CRIT"
