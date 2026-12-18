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
- Impact: no `fsync`/directory-sync API, no `stat`/`lstat`/`readlink`/`realpath` owner-mode-regular-file inode identity API, no atomic exclusive-create (`O_EXCL`) or rename-no-replace API, and no pre-read size/chunked-read API. Atomic rename+checksum verifies staged content and reduces process-crash windows but cannot guarantee power-loss writeback, cannot inspect owner/mode/symlink metadata, cannot close the temp-name race, and must read oversized/special files before rejecting their size.
- Workaround: unique nonexisting temp sibling + staged read validation + rename, strict valid-payload managed-file checks, checksum validation, rolling `.bak`, quarantine/prune of corrupt files, post-read byte/size caps, NUL/binary and directory read rejection, bounded JSON depth/node pre-scan, full U+E0000..U+E007F tag stripping, bounded combining/zero-width truncation, shared path validation, and fullwidth CSV formula guards. No secret/environment API exists for keyed checkpoint integrity either, so checkpoints are documented as trusted local state.

## [BLOCKED_BY_CORE] Advisory file locking / process-exit status API
- Impact: no kernel advisory lock/`O_EXCL` and no process-exit status API for robust daemon coordination. Lock acquisition uses an append-ordered claim log (`files.append` lines with first-live-record-wins, then compaction to one canonical record), which prevents two cooperating instances from both winning a missing or stale lock; the remaining gap is a hostile non-cooperating writer racing the compaction rename themselves.
- Workaround: append-ordered PID+session claim log with heartbeat, stale/dead-owner detection, session-checked release, and explicit age-based takeover.
