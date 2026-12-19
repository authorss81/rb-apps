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
- Impact: no `fsync`/directory-sync API; `path.lstat` exposes only `kind`/`size`/`is_symlink` (no owner/mode/inode identity or open-by-descriptor flag); there is no `O_NOFOLLOW`/open-at-fd read or chunked/bounded-read API; and `files.rename` has no rename-no-replace variant. `path.lstat` + `files.create_exclusive` let us reject FIFOs/devices/directories/symlinks and pre-check size before reading, and prevent temp-name symlink clobbering, but a hostile writer can still swap a path between `lstat` and `files.read` or replace a renamed target. Atomic rename+checksum verifies staged content and reduces process-crash windows but cannot guarantee power-loss writeback, close the lstat/read TOCTOU window, or bound a file that grows after the pre-check.
- Workaround: `path.lstat` regular-file/symlink/size pre-check before every state/proc read, post-read byte/size caps, NUL/binary and empty-file rejection, `files.create_exclusive` exclusive temp siblings + staged read validation + rename, strict valid-payload managed-file checks, checksum validation, rolling `.bak`, quarantine/prune of corrupt files, bounded JSON depth/node pre-scan, full U+E0000..U+E007F tag stripping, bounded combining/zero-width truncation, shared path validation, and fullwidth CSV formula guards. No secret/environment API exists for keyed checkpoint integrity either, so checkpoints are documented as trusted local state.

## [BLOCKED_BY_CORE] Advisory file locking / process-exit status API
- Impact: no process-exit status API and no append-only atomic multi-writer primitive or rename-no-replace for lock compaction. Lock acquisition uses an append-ordered claim log (`files.append` complete JSON lines with first-live-record-wins) and exclusive-create staging before compaction, which prevents two cooperating instances from both winning a missing or stale lock; the remaining gap is a hostile non-cooperating writer racing the compaction rename or appending garbage. Crash-torn final unterminated JSON claims are ignored and cleared before the next append, but a complete-line writer can still corrupt a lock.
- Workaround: append-ordered strict-schema (`app`, `version`, `heartbeat`, `beats`, PID/session) claim log with heartbeat aging, stale/dead-owner detection, host-`/proc` start-time/boot-id identity checks, untrusted custom `--proc-root` identity separation, root-aware session-checked release, and explicit age-based takeover.
