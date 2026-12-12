# app-rsync-lite

Incremental file synchronizer for Redblue with planning, dry-run, excludes, checksum mode, and resumable state.

## Features
- Walks source/destination, builds a deterministic operation plan, then applies it.
- Copies only changed files by size/mtime; `-c/--checksum` forces SHA-256 comparison.
- Supports trailing-slash source semantics (`src/` copies contents, `src` copies directory).
- Supports `--exclude`, `--exclude-from`, anchored/dir-only/negated glob rules (`*`, `**`, `?`, `[]`, `{}`).
- `--dry-run` lists planned copies/deletions without modifying destination.
- `--delete` removes destination entries absent from source (respects excludes unless `--delete-excluded`).
- Preserves/plans file modes and reports per-run summary (bytes transferred, copied/deleted counts).
- Resumable apply state (`--state`, default `DEST/.rsync-lite-state.json`) for interrupted transfers.

## Usage
```sh
rb run src/app-rsync-lite.rbl [options] SOURCE DESTINATION
```

Options:
- `-n, --dry-run` show plan only
- `-c, --checksum` compare by checksum
- `--delete` delete absent destination files
- `--exclude PATTERN` / `--exclude-from FILE`
- `--state FILE` resumable state path
- `-a, --archive` perms+links+delete
- `--max-ops N` stop after N ops (resume testing)
- `-h, --help`, `-V, --version`

## Tests
```sh
rb test tests/app-rsync-lite_test.rbl
```
