# Troubleshooting log

Each entry has the problem, the cause and the fix.

## The clone kept the template's machine ID

- Problem: after `systemd-machine-id-setup`, `cat /etc/machine-id` still showed the old ID.
- Cause: the command copied the ID back from the separate D-Bus copy of the file (`/var/lib/dbus/machine-id`).
- Fix: remove both files, run `systemd-machine-id-setup` again, then link the D-Bus file to `/etc/machine-id`. The new ID was different from the template's.

## SSH said "No route to host"

- Problem: `ssh toolkit-lab` failed with "No route to host" and ping got no answer.
- Cause: the VM was shut off because the host had been shut down or rebooted (`last -x` showed it), and VMs do not start by themselves. The `default` network itself was up.
- Fix: `virsh start toolkit-lab`, wait about 40 seconds, then connect.

## A heredoc ended too early

- Problem: a script that contains its own `EOF` line cannot be written with `cat > file << 'EOF'`, because the first inner `EOF` ends the outer heredoc.
- Fix: use a different outer delimiter, such as `TEMPLATE_END`.

## An unused color variable in the library

- Problem: `GREEN` in `lib/common.sh` would be defined but never used, which ShellCheck reports as SC2034. This was avoided before it showed up, not seen.
- Fix: added an `OK` log level that prints in green, instead of silencing the warning.

## Pipes into head can stop a strict-mode script

- Avoided before it happened, not seen: `ps ... | head -6` can be killed by SIGPIPE when `head` exits early, and with `set -o pipefail` plus `set -e` the whole script would stop (exit code 141).
- Fix: use `awk 'NR<=6'` for the first lines, because awk reads all the input.
