# app-tokei findings ledger

This file records app-tokei-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by this slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| TOKEI-001 | [BLOCKED_BY_CORE] | app-tokei / stdlib files | No `stat`, `lstat`, `readlink`, inode, `realpath`, or hardlink-identity API exists. The walker detects cycles with a lexically resolved ancestor set, ancestor listing signatures confirmed by a bounded content comparison, and a maximum depth, but two distinct paths to the same directory through hardlinks or unresolved filesystem links can still be traversed separately. A symlink inside a target can also point outside the requested root, so the walker may read and count files outside that tree; the tool cannot resolve or confine links without a realpath/lstat API. |
| TOKEI-002 | [BLOCKED_BY_CORE] | app-tokei / core bytes | `files.read` returns decoded UTF-8 text rather than bytes. Binary detection therefore checks for NUL characters and invalid UTF-8 surfaces as a read error, so a non-UTF-8 text format cannot be counted byte-for-byte. |
| TOKEI-003 | [BLOCKED_BY_CORE] | app-tokei / CLI exit status | Redblue exposes no process-exit or status-code API. Missing paths, unreadable files, and walk guard failures are printed to stderr, but the process still exits 0, so scripts must inspect stderr to detect problems. |
| TOKEI-004 | [BLOCKED_BY_CORE] | app-tokei / stdlib files | No `stat`, `lstat`, or file-type API exists, so a FIFO, socket, or device cannot be distinguished from a regular file. A special file with a source extension can therefore be followed and may block `files.read`; ordinary files and NUL-containing binaries are handled, but special-file safety requires a type/stat call. |
| TOKEI-005 | [BLOCKED_BY_CORE] | app-tokei / stdlib files | No streaming, chunked-read, offset-read, or file-size API exists. `count_file` reads the whole file and only then applies an 8 MiB byte cap, so the cap prevents oversized text from being split and counted but cannot prevent the allocation or the blocking read itself; a very large regular file or a symlink to an endless device can still exhaust memory or hang before the guard runs. |

The case-insensitive filename table, extension and alias language filters,
LF/CRLF/CR normalization, BOM handling, cycle/depth guards, deterministic
sorting, per-language totals, file tables, and JSON output are implemented with
existing Redblue text, path, file, record, list, and JSON APIs and do not
require new core features. Multi-line and raw/triple-quoted string state is
tracked across physical lines, Unicode whitespace is recognised through
`text.trim`, module aliases are only deduplicated after their contents match,
large path sets are deduplicated through sorted lists and binary-searched
resolved-path sets instead of quadratic scans, numeric table columns widen
rather than truncating counts, and terminal control characters in text output
are replaced with `?`.
