#!/usr/bin/env bash
# deploy.sh - copy the toolkit code from the host to the test VM
# usage: ./deploy.sh VM [-n]     (VM = ssh name such as toolkit-lab; -n = dry run)
set -euo pipefail

VM="${1:?usage: ./deploy.sh VM [-n]}"
OPTS=(-av --delete)
if [ "${2:-}" = "-n" ]; then
  OPTS+=(--dry-run)
fi

cd "$(dirname "${BASH_SOURCE[0]}")"
rsync "${OPTS[@]}" bin lib config tests "$VM:toolkit/"
