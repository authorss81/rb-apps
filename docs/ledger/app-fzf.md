# app-fzf findings ledger

This file records app-fzf-specific `[BLOCKED_BY_CORE]` items. `FZF-001` through
`FZF-006` are also indexed in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`. The
hardening-specific items below document the deterministic workarounds used in
place of missing core features.

| ID | Status | Target | Summary | Workaround |
| --- | --- | --- | --- | --- |
| FZF-001 | [BLOCKED_BY_CORE] | app-fzf / stdlib process | Redblue exposes no programmatic shell or process-execution API, so `execute`, `execute-silent`, and `reload` bindings cannot run commands. | Expand every placeholder and return the command string for a shell wrapper. |
| FZF-002 | [BLOCKED_BY_CORE] | app-fzf / core stdin | No raw or single-key terminal event API exists, and EOF is observable only as an empty line. | Read one key name or command per line; abort on a blank line or EOF. |
| FZF-003 | [BLOCKED_BY_CORE] | app-fzf / stdlib terminal | No terminal-size, ioctl, or resize-signal API is available. | Use configurable fixed `--width` and `--height` values. |
| FZF-004 | [BLOCKED_BY_CORE] | app-fzf / stdlib files | No binary-safe reader exists; `files.read` returns UTF-8 text. | Preview reports `(cannot read file)` for binary or invalid-UTF-8 content. |
| FZF-005 | [BLOCKED_BY_CORE] | app-fzf / CLI exit status | No process-exit or status-code API exists. | Return `{ok: no, message: ...}` and print diagnostics; the process still exits 0. |
| FZF-006 | [BLOCKED_BY_CORE] | app-fzf / core stdin | Interactive `--input -` cannot share stdin for keys and candidates without a raw TTY. | Support stdin candidates only in `--filter` mode and reject interactive stdin. |
| FZF-007 | [BLOCKED_BY_CORE] | app-fzf / stdlib concurrency | Redblue has no threads, workers, or parallel map primitives, so true parallel filtering is unavailable. | Accept and validate `--workers` (1..64) as a compatibility hint; filter serially in deterministic `--chunk-size` batches and apply the same ranking as a whole-input filter. |
| FZF-008 | [BLOCKED_BY_CORE] | app-fzf / stdlib files | No `fsync`/`fdatasync` or advisory file-lock API exists, so atomic replacement cannot be forced to stable storage and concurrent writers can still race. | `fz_write_file_safe` writes a temporary sibling and uses `files.rename` for atomic replacement, reads the result back, restores the previous content on verification failure, and supports `.bak` snapshots; concurrent writers remain last-writer-wins. |
| FZF-009 | [BLOCKED_BY_CORE] | app-fzf / stdlib files | No `files.copy`, `stat`, `realpath`, inode, or other canonical file-identity API exists, so history snapshots and alias detection are best-effort. | Backups are created by reading the previous content and writing it through a temporary sibling plus `files.rename`; import source/target aliases are rejected with `path.normalize`, but symlink or hardlink aliases remain undetectable. |
| FZF-010 | [BLOCKED_BY_CORE] | app-fzf / stdlib files | No `stat`, file-size, streaming-read, or memory-mapping API exists, so a size guard cannot avoid the initial read allocation. | `--max-input-bytes` reads each source once, measures its UTF-8 byte length, and then fails in strict mode or records a warning and skipped source with `--ignore-missing`; it bounds later parsing/filtering but not the initial `files.read`. |
