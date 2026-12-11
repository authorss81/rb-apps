# app-ncdu findings ledger

This file records app-ncdu-specific `[BLOCKED_BY_CORE]` items and supplements
the shared index in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` as required by
`AGENTS.md`.

| ID | Status | Target | Summary | Workaround |
| --- | --- | --- | --- | --- |
| NCDU-001 | [BLOCKED_BY_CORE] | app-ncdu / stdlib concurrency | Redblue exposes no threads, workers, channels, or asynchronous filesystem primitives, so a real background scanner thread cannot be started. | The scanner is an incremental state machine (`scanner_new`, `scanner_pump`, `scanner_drain`) that emits completed nodes through a bounded queue. The TUI consumes it cooperatively and the queue applies backpressure at `--queue-limit`. |
| NCDU-002 | [BLOCKED_BY_CORE] | app-ncdu / stdlib terminal | Redblue exposes line-oriented `input()` and plain text output but no raw-terminal key events, cursor movement, alternate screen, or resize signal. | Keys are read one line at a time, with `up`/`down`/`left`/`right` aliases plus j/k/h/l. Resize is an explicit `resize WIDTH HEIGHT` command that preserves the selected path and clips rendered lines. |
| NCDU-003 | [BLOCKED_BY_CORE] | app-ncdu / stdlib files | No `stat`, `lstat`, `readlink`, inode, device, or symlink-target API exists. Symlinks cannot be identified before listing, and file sizes are UTF-8 byte counts of readable text. | Repeated listings and ancestor paths stop symlink-style loops. Deletion first tries a safe unlink; if that succeeds the link is removed without walking its target, and only a real directory is recursed into. Metadata and directory-listing hooks let tests inject `is_dir`, `is_file`, `size`, `device`, and permission failures. |
| NCDU-004 | [BLOCKED_BY_CORE] | app-ncdu / stdlib files | There is no mount-table or device lookup API. | `--one-file-system` accepts `--mount-table` text or a path and falls back to `/proc/self/mounts`; injected metadata `device` values are also compared with the scan root. |
