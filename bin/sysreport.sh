#!/usr/bin/env bash
# bin/sysreport.sh - system health report with warning and critical thresholds
set -euo pipefail

LIB="${LABTOOL_LIB:-/usr/local/lib/labtool/common.sh}"
[ -r "$LIB" ] || LIB="$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
# shellcheck source=/dev/null
source "$LIB"

usage() {
  cat <<EOF
Usage: $(basename "$0") [-w PERCENT] [-c PERCENT] [-o FILE] [-h]
  -w  warning threshold in percent (default 80)
  -c  critical threshold in percent (default 90)
  -o  also save the report to FILE
  -h  show this help
Exit codes: 0 = OK, 1 = usage or runtime error, 2 = WARN or CRIT found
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
OUTFILE=""
while getopts ":w:c:o:h" opt; do
  case "$opt" in
    w) WARN="$OPTARG" ;;
    c) CRIT="$OPTARG" ;;
    o) OUTFILE="$OPTARG" ;;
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
[ "$WARN" -le "$CRIT" ] || die "-w must not be larger than -c"

OVERALL="OK"

section() { # usage: section TITLE
  echo
  echo "== $1 =="
}

os_name() {
  # shellcheck source=/dev/null
  . /etc/os-release
  echo "$PRETTY_NAME"
}

status_for() { # usage: status_for VALUE WARN CRIT -> prints OK, WARN or CRIT
  if [ "$1" -ge "$3" ]; then
    echo "CRIT"
  elif [ "$1" -ge "$2" ]; then
    echo "WARN"
  else
    echo "OK"
  fi
}

note_status() { # usage: note_status STATUS - remember the worst status seen
  case "$1" in
    CRIT) OVERALL="CRIT" ;;
    WARN) [ "$OVERALL" = "CRIT" ] || OVERALL="WARN" ;;
  esac
}

show_metric() { # usage: show_metric LABEL PERCENT
  local st
  st="$(status_for "$2" "$WARN" "$CRIT")"
  note_status "$st"
  printf '%-14s %3s%%  [%s]\n' "$1" "$2" "$st"
}

cpu_usage() { # percent of CPU time that was busy during one second
  local u1 n1 s1 i1 w1 q1 z1 u2 n2 s2 i2 w2 q2 z2 t1 t2 idle1 idle2
  read -r _ u1 n1 s1 i1 w1 q1 z1 _ </proc/stat
  sleep 1
  read -r _ u2 n2 s2 i2 w2 q2 z2 _ </proc/stat
  t1=$((u1 + n1 + s1 + i1 + w1 + q1 + z1))
  t2=$((u2 + n2 + s2 + i2 + w2 + q2 + z2))
  idle1=$((i1 + w1))
  idle2=$((i2 + w2))
  [ "$t2" -gt "$t1" ] || {
    echo 0
    return
  }
  echo $((100 * ((t2 - t1) - (idle2 - idle1)) / (t2 - t1)))
}

mem_usage() { # percent of memory in use
  free -m | awk '/^Mem:/ {printf "%d", $3*100/$2}'
}

report() { # prints the whole report and sets OVERALL
  section "SYSTEM"
  echo "Hostname:  $(hostname)"
  echo "OS:        $(os_name)"
  echo "Kernel:    $(uname -r)"
  echo "Uptime:    $(uptime -p)"
  echo "Load avg:  $(cut -d' ' -f1-3 /proc/loadavg)"
  echo "Date:      $(date '+%F %T')"
  echo "Limits:    warn=${WARN}% crit=${CRIT}%"

  section "CPU"
  show_metric "Usage" "$(cpu_usage)"

  section "MEMORY"
  show_metric "Used" "$(mem_usage)"

  section "DISK"
  while read -r pct mount; do
    show_metric "$mount" "$pct"
  done < <(df -P -x tmpfs -x devtmpfs | awk 'NR>1 {gsub("%","",$5); print $5, $6}')

  # awk 'NR<=N' instead of head -N: head can close the pipe early and,
  # with pipefail, that would stop the whole script
  section "TOP 5 PROCESSES BY CPU"
  ps -eo pid,user,%cpu,%mem,comm --sort=-%cpu | awk 'NR<=6'

  section "TOP 5 PROCESSES BY MEMORY"
  ps -eo pid,user,%cpu,%mem,comm --sort=-%mem | awk 'NR<=6'

  section "FAILED SERVICES"
  local failed
  failed="$(systemctl --failed --no-legend --plain || true)"
  if [ -n "$failed" ]; then
    echo "$failed"
  else
    echo "none"
  fi

  section "LOGGED-IN USERS"
  local who_out
  who_out="$(who || true)"
  if [ -n "$who_out" ]; then
    echo "$who_out"
  else
    echo "none"
  fi

  section "LAST 3 LOGINS"
  last -n 3 2>/dev/null || echo "no login history available"

  section "LISTENING PORTS"
  ss -tulpn | awk 'NR<=15'

  echo
  echo "OVERALL: $OVERALL"
}

# The report goes to a temp file first, so OVERALL stays in this shell
# (a pipe into tee would run report in a subshell and lose the verdict)
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
report >"$tmp"
if [ -n "$OUTFILE" ]; then
  tee -- "$OUTFILE" <"$tmp"
else
  cat "$tmp"
fi
[ "$OVERALL" = "OK" ] || exit 2
