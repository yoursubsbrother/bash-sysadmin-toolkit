# sysreport notes

## How CPU usage is measured

- The first line of `/proc/stat` holds counters of CPU time (user, nice, system, idle, iowait, irq, softirq) since boot.
- The script reads that line, waits one second, reads it again, and compares: busy time divided by total time in that second.
- iowait counts as idle, because the CPU is not working while it waits for the disk.
- `top -bn1` shows an average since boot, so on an idle machine its number can differ from this one-second sample.

## Memory and disk

- Memory percent is used divided by total, from `free -m`.
- Disk percent comes from `df -P`, skipping tmpfs and devtmpfs.

## Checks done so far

- Normal report on the VM: memory 22% and disk 18%, matching `free` and `df`.
- Threshold test with `-w 1 -c 2`: memory and disk show CRIT.
- Bad limits (`-w 90 -c 80`): refused with exit code 1.
- A CRIT result still exits 0 at this point. Milestone 4.4 changes that to 2.

## Verdict and exit code

- Every CPU, memory and disk line goes through `show_metric`, which remembers the worst status seen (OK, WARN or CRIT) in `OVERALL`.
- The last report line is `OVERALL: ...`, and the script exits 2 for WARN or CRIT and 0 for OK.
- The report is written to a temp file and then shown with `tee` (when `-o FILE` is used) or `cat`. A direct `report | tee` would run `report` in a subshell and lose the `OVERALL` value.
