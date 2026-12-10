# logclean notes

## How the lists are chosen

- Compress list: `*.log` files older than the compress age and not older than the keep age. A file that is about to be deleted is not compressed first.
- Delete list: `*.log` and `*.gz` files older than the keep age.
- `find -mtime +N` counts whole 24-hour periods, so `+7` means older than 8 days.
- `gzip` keeps the original modification time, so a compressed file keeps its age and will be deleted when it reaches the keep age.

## Safe handling of file names

- `find -print0` with `read -r -d ''` keeps names with spaces, such as `old app.log`, in one piece.
- Files are passed to `gzip` and `rm` after `--`, and `find` gives full paths, so a name starting with `-` cannot be read as an option.

## Safety

- Dry run is the default; `--apply` is needed to change anything, and it needs sudo.
- The folder is resolved with `realpath` before it is checked, so `..` and symlinks cannot lead outside `/var/log`, `/srv` or `/tmp`.
