#!/usr/bin/env bash
# bin/logclean.sh - compress and delete old logs in one folder (dry run by default)
set -euo pipefail

LIB="${LABTOOL_LIB:-/usr/local/lib/labtool/common.sh}"
[ -r "$LIB" ] || LIB="$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
# shellcheck source=/dev/null
source "$LIB"

usage() {
  cat <<EOF
Usage: $(basename "$0") [-d DAYS] [-k DAYS] [--apply] [--journal] [-h] FOLDER
  -d         compress *.log files older than DAYS days (default 7)
  -k         delete logs older than DAYS days (default 30)
  --apply    really change files (default is a dry run, needs sudo)
  --journal  also trim the systemd journal (only changes anything with --apply)
  -h         show this help
FOLDER must be below /var/log, /srv or /tmp.
Exit codes: 0 = OK, 1 = usage or runtime error
EOF
}

# getopts only knows short options, so long flags are converted first
args=()
for a in "$@"; do
  case "$a" in
    --help) args+=("-h") ;;
    --apply) args+=("-a") ;;
    --journal) args+=("-j") ;;
    *) args+=("$a") ;;
  esac
done
set -- "${args[@]}"

COMPRESS_DAYS=7
KEEP_DAYS=30
APPLY=0
JOURNAL=0
while getopts ":d:k:ajh" opt; do
  case "$opt" in
    d) COMPRESS_DAYS="$OPTARG" ;;
    k) KEEP_DAYS="$OPTARG" ;;
    a) APPLY=1 ;;
    j) JOURNAL=1 ;;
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
shift $((OPTIND - 1))

[ "$#" -eq 1 ] || {
  usage
  die "give exactly one folder"
}
is_integer "$COMPRESS_DAYS" || die "-d must be a number"
is_integer "$KEEP_DAYS" || die "-k must be a number"
[ "$COMPRESS_DAYS" -le "$KEEP_DAYS" ] || die "-d must not be larger than -k"

check_target() { # usage: check_target PATH -> prints the real path, or exits 1
  local t
  t="$(realpath -e -- "$1" 2>/dev/null)" || die "path not found: $1"
  case "$t" in
    /var/log/* | /srv/* | /tmp/*) : ;;
    *) die "refusing to clean $t (allowed: below /var/log, /srv, /tmp)" ;;
  esac
  echo "$t"
}

TARGET="$(check_target "$1")" || exit 1
[ "$APPLY" -eq 0 ] || require_root

if [ "$APPLY" -eq 1 ]; then
  MODE="APPLY"
else
  MODE="DRY RUN"
fi
JOURNAL_NOTE="no"
[ "$JOURNAL" -eq 0 ] || JOURNAL_NOTE="yes"
log INFO "target: $TARGET (compress after $COMPRESS_DAYS days, delete after $KEEP_DAYS days)"
echo "Mode: $MODE, journal trim: $JOURNAL_NOTE"
echo

before_kb="$(du -sk -- "$TARGET" | cut -f1)"
n_compress=0
n_delete=0
n_failed=0
est_kb=0

# Files older than the compress age, but not old enough to be deleted anyway
while IFS= read -r -d '' f; do
  n_compress=$((n_compress + 1))
  if [ "$APPLY" -eq 1 ]; then
    if gzip -9 -- "$f"; then
      log INFO "compressed: $f"
    else
      n_failed=$((n_failed + 1))
      log WARN "could not compress: $f"
    fi
  else
    echo "would compress: $f"
  fi
done < <(find "$TARGET" -type f -name '*.log' -mtime +"$COMPRESS_DAYS" ! -mtime +"$KEEP_DAYS" -print0)

# Logs and compressed logs older than the keep age
while IFS= read -r -d '' f; do
  n_delete=$((n_delete + 1))
  if [ "$APPLY" -eq 1 ]; then
    if rm -- "$f"; then
      log INFO "deleted: $f"
    else
      n_failed=$((n_failed + 1))
      log WARN "could not delete: $f"
    fi
  else
    est_kb=$((est_kb + $(du -k -- "$f" | cut -f1)))
    echo "would delete: $f"
  fi
done < <(find "$TARGET" -type f \( -name '*.log' -o -name '*.gz' \) -mtime +"$KEEP_DAYS" -print0)

if [ "$JOURNAL" -eq 1 ]; then
  if [ "$APPLY" -eq 1 ]; then
    journalctl --vacuum-time="${KEEP_DAYS}d"
  else
    echo "would run: journalctl --vacuum-time=${KEEP_DAYS}d"
  fi
fi

echo
if [ "$APPLY" -eq 1 ]; then
  after_kb="$(du -sk -- "$TARGET" | cut -f1)"
  echo "Summary: compressed or tried $n_compress, deleted or tried $n_delete, failed $n_failed"
  echo "freed: $((before_kb - after_kb)) KB"
  [ "$n_failed" -eq 0 ] || exit 1
else
  echo "Summary (dry run): would compress $n_compress, would delete $n_delete"
  echo "would free: about $est_kb KB from deletions (compressing frees more)"
  echo "Nothing was changed. Add --apply (with sudo) to do it."
fi
