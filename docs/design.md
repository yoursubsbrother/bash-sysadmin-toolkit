# Bash Sysadmin Toolkit: design

## Layout

```text
bash-sysadmin-toolkit/
  bin/      sysreport.sh  logclean.sh  userctl.sh  svccheck.sh  labtool.sh
  lib/      common.sh   (shared helpers)
  config/   services.conf
  tests/    run-tests.sh
  docs/     design notes
  deploy.sh   copy code from the host to the test VM
  install.sh  put the tools in /usr/local on the VM
```

Code is written and checked on the host. Scripts that delete logs or create and remove users only run on the `toolkit-lab` VM, never on the host.

## The tools

### sysreport.sh

- What it does: prints a system health report with CPU, memory, disk, top processes and failed services, and compares the numbers with warning and critical thresholds.
- Inputs: `-w` warning percent (default 80), `-c` critical percent (default 90), `-o FILE` to also save the report, `-h` for help.
- Output: a text report ending in `OVERALL: OK`, `WARN` or `CRIT`; exit code 0 for OK and 2 for WARN or CRIT.

### logclean.sh

- What it does: compresses old logs and deletes very old logs in one chosen folder, as a dry run unless told otherwise.
- Inputs: a folder, `-d` days before compressing (default 7), `-k` days to keep (default 30), `--apply` to really change files, `--journal` to also trim the systemd journal.
- Output: the list of files it would change (or did change) and a `freed: N KB` line; paths outside `/var/log`, `/srv` and `/tmp` are refused with exit code 1.

### userctl.sh

- What it does: creates users (onboard), locks and archives users (offboard), and creates many users from a CSV file (bulk).
- Inputs: a subcommand (`onboard`, `offboard`, `bulk`, `list`), a username and full name, optional `-g` groups and `-k` public key file, and `--delete` to remove an offboarded account.
- Output: a one-time password shown once on screen for new users, a summary of created, skipped and failed users for bulk, and log lines that never contain passwords.

### svccheck.sh

- What it does: checks that the services in a config file are running and that their ports answer, and can restart a failed service once.
- Inputs: `-f CONFIG` (default `/etc/labtool/services.conf`), `-r` to restart failed services, `-q` to print only problems.
- Output: a table with service, state and port; exit code 0 if everything passes and 2 if any check fails.

### labtool.sh

- What it does: one entry point that calls the other tools.
- Inputs: `labtool report`, `labtool clean`, `labtool user`, `labtool check` or `labtool help`, followed by that tool's own options.
- Output: whatever the chosen tool prints; an unknown subcommand prints the usage and exits with code 1.

## Exit codes

| Code | Meaning |
|---|---|
| 0 | OK |
| 1 | usage or runtime error |
| 2 | a check found a problem |

## Coding standard

1. Strict mode: every script starts with `set -euo pipefail`.
2. Quoting: every variable is quoted (`"$var"`), and ShellCheck runs before every commit.
3. Functions: logic lives in small functions with a one-line usage comment, not in one long block.
4. Options: short options are read with `getopts`; long flags such as `--apply` are converted to short ones before `getopts` runs.
5. Help: every tool has a `-h` option that prints usage and exits 0.
6. Logging: all messages go through one shared `log` function in `lib/common.sh`, and passwords are never logged.

## Why a shared library

- All tools source `lib/common.sh` for logging, colors and safety checks, so each of those pieces exists in one place only.
- A fix or improvement made there, such as a better log format, reaches every tool at once instead of being copied five times.
- Copy-pasted code drifts apart: one script gets the fix, another keeps the bug, and nobody notices until it breaks.
