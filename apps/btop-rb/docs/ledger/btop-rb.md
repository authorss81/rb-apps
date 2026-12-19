# btop-rb ledger

## [BLOCKED_BY_CORE] Raw terminal input / key events
- Impact: interactive controls are line-oriented (`input()` + Enter); no raw single-keypress mode, key-up events, or non-blocking poll.
- Workaround: command-per-line navigation; blank line/EOF quits.

## [BLOCKED_BY_CORE] Terminal size detection
- Impact: cannot auto-fit panels to the current terminal.
- Workaround: `--width`/`--page-size` CLI options with safe clamping.

## [BLOCKED_BY_CORE] Portable process/resource metrics API
- Impact: metrics are collected by parsing Linux `/proc` directly.
- Workaround: `/proc` parsers with defensive degraded-mode handling and `--proc-root` for fixtures/mounted proc trees.

## [BLOCKED_BY_CORE] Filesystem durability, metadata, and bounded-read primitives
- Impact: no `fsync`/directory-sync API; `path.lstat` exposes only `kind`/`size`/`is_symlink` (no owner/mode/inode identity or open-by-descriptor flag); there is no `O_NOFOLLOW`/open-at-fd read or append, no chunked/bounded-read API, and `files.rename` has no rename-no-replace variant. `path.lstat` + `files.create_exclusive` let btop-rb reject symlinked/non-directory parent components, final symlinks and dangling symlinks, FIFOs/devices/directories, pre-check size before reading, post-read re-check kind/symlink/size, and prevent temp-name/lock symlink clobbering, but a hostile writer can still swap a path between `lstat` and `files.read`/`files.append` or replace a renamed target, including a same-size content swap (pre/post `lstat` compare only kind/symlink/size because metadata exposes no inode/mtime/content identity). `files.read` still buffers the whole file, so a file that grows after the pre-check can allocate before the post-read cap rejects it, and a special file swapped into the path after preflight can still block without a non-blocking no-follow fd read. Atomic rename+checksum verifies staged content and reduces process-crash windows but cannot guarantee power-loss writeback, close the lstat/read TOCTOU window, or replace `files.rename` with a no-replace primitive.
- Workaround: shared `read_text_status_limited` reader with symlinked/non-directory parent-component `path.lstat` walk, final-component symlink/non-regular rejection, `path.lstat` regular-file/size pre-check and post-read kind/symlink/size plus optional inode/dev/uid/gid/mode/mtime identity comparison before every state/proc read, post-read byte/size caps, NUL/binary and empty-file rejection, exact 11-field `/proc/stat` row validation, saturated near-`MAX_FINITE` `cpu_usage` idle sums, pre-`files.exists` path validation in repair, `files.create_exclusive` exclusive temp siblings + staged read validation + rename, strict valid-payload managed-file checks, checksum validation, rolling `.bak`, quarantine/prune of corrupt files, bounded JSON depth/node pre-scan, full U+E0000..U+E007F tag stripping, bounded combining/zero-width truncation, shared path validation, and fullwidth CSV formula guards. No secret/environment API exists for keyed checkpoint integrity either, so checkpoints are explicitly documented and reported as untrusted input whose unkeyed checksums detect corruption only. Residual gaps are tracked as BTOP-006/BTOP-007 in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

## [BLOCKED_BY_CORE] Advisory file locking / process-exit status API
- Impact: no process-exit status API, advisory `flock`, owner-checked atomic unlock, no-follow append, or rename-no-replace for lock compaction. Lock acquisition rejects symlink/dangling-symlink/non-regular lock paths via `path.lstat`, creates a missing lock with `files.create_exclusive`, and uses an append-ordered claim log (`files.append` complete JSON lines with first-live-record-wins) plus exclusive-create staging before compaction for existing locks; this prevents two cooperating instances from both winning a missing or stale lock. The remaining gap is a hostile non-cooperating writer racing the lstat-to-append/compaction path, swapping the lock path after preflight, or appending corrupt complete lines; release stays read-check-delete. Crash-torn final unterminated JSON claims are ignored and cleared before the next append, but a complete-line writer can still corrupt a lock. Residual gaps are tracked as BTOP-009 in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.
- Workaround: `path.lstat` symlink/non-regular lock-path rejection, `files.create_exclusive` atomic initial lock creation, append-ordered strict-schema (`app`, `version`, `heartbeat`, `beats`, PID/session) claim log with heartbeat aging, stale/dead-owner detection, host-`/proc` start-time/boot-id identity checks, untrusted custom `--proc-root` identity separation, root-aware session-checked release, and explicit age-based takeover.


Slice 24 review hardening: bounded SafeRender history-core scanning with
`CORE_MAX_LIST_SCAN`/`CORE_MAX_CORES`, enforced a positive sampling interval
floor (`CORE_MIN_INTERVAL`) in option sanitization and `collect_view_from`,
added type and negative-index guards to `is_task_counts`/`number_at`/`text_at`,
routed recovery/persistence errors and warnings through bounded error helpers,
and formally downgraded checkpoint trust (`checkpoint_trust_status`,
`io_hardening_status.checkpoint_trusted/authenticated: no`, read results
marked `trusted: no`) with adversarial tests for recomputed-digest malicious
checkpoints and lstat/read/lstat identity-swap conditions. Descriptor-based
no-follow I/O remains the unresolved core gap in BTOP-006/007/010.
