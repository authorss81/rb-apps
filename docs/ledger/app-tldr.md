# app-tldr findings ledger

This file records app-tldr-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` indexes these blockers alongside
other apps.

| ID | Status | Target | Summary |
|---|---|---|---|
| TLDR-001 | [BLOCKED_BY_CORE] | app-tldr / CLI exit status | Redblue exposes no process-exit or arbitrary status-code API. `run_cli` returns `{ok: no, exit_code: 1 or 2 or 3, message: ...}` and `main` prints a descriptive error. The `src/app-tldr.rb` entry point then deliberately triggers an assertion so the process exits nonzero (status 1); the specific `exit_code` remains available only in the result record. |
| TLDR-002 | [BLOCKED_BY_CORE] | app-tldr / stdlib terminal | No `isatty`, environment-access, terminal-size, or terminal-capability API exists. `--color=auto` therefore falls back to plain text unless `--tty` is supplied, `NO_COLOR`/`TERM` cannot be inspected, and the app cannot adapt output to terminal width. |
| TLDR-003 | [BLOCKED_BY_CORE] | app-tldr / core concurrency and files | No file-locking, atomic exclusive-create, or `fsync` API is exposed. Cache writes use a unique `FILE.tmp.<token>` path, an atomic rename, and a `.bak` copy, but two processes can still race between backup and replacement, and a completed rename cannot be forced to stable storage. |
| TLDR-004 | [BLOCKED_BY_CORE] | app-tldr / stdlib process | No programmatic shell, pager, or process-execution API is exposed. The CLI prints rendered pages directly and cannot launch `less`, `more`, or another pager. |
| TLDR-005 | [BLOCKED_BY_CORE] | app-tldr / stdlib files | No `stat`, modification-time, file-watch, or directory-change API exists. A cached index is reused until `--rebuild`, `--no-cache`, a cache corruption, or a `--pages` root change; edits to individual Markdown pages are not detected automatically. |
| TLDR-006 | [BLOCKED_BY_CORE] | app-tldr / stdlib files | No `lstat`, `readlink`, `realpath`, `is_symlink`, or file-identity API is exposed. The walk rejects symlinked directories with listing probes, detects repeated directory signatures, and enforces directory/file/depth budgets, but a final-component file symlink such as `pages/common/leak.md -> /etc/hostname` cannot be distinguished from a regular file and would be read. |
| TLDR-007 | [BLOCKED_BY_CORE] | app-tldr / stdlib files | No pre-read size, `stat`, or streaming-read API exists. `files.read` consumes the whole path before `MAX_PAGE_BYTES`/`MAX_INDEX_BYTES` can be checked, so a multi-GB page, cache, or `/dev/zero` symlink can still allocate memory before being rejected. Walk budgets and post-read byte checks bound the resulting index but cannot bound the initial read. |
| TLDR-008 | [BLOCKED_BY_CORE] | app-tldr / stdlib crypto | No keyed MAC or HMAC API is exposed. The cache checksum is an unkeyed SHA-256, so it detects accidental corruption but not deliberate forgery. Cache fields are treated as untrusted and sanitized, caches are ignored when the pages root is missing, and the README documents the limitation; tamper authentication would require a keyed MAC or a core-level trusted cache store. |

The page walk, variant resolution, fuzzy ranking, Markdown parsing, checksummed
cache, backup/quarantine recovery, atomic rename, ANSI rendering, JSON output,
and CLI validation are implemented with existing Redblue text, path, file,
record, list, JSON, time, hash, and UUID APIs and do not require new core
features beyond the gaps above.
