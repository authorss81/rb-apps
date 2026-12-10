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

## [BLOCKED_BY_CORE] Filesystem durability primitives
- Impact: no `fsync`/directory-sync API; atomic rename+checksum reduces crash windows but cannot guarantee OS writeback.
- Workaround: temp-file write + rename, checksum validation, rolling `.bak`, quarantine/prune of corrupt files.

## [BLOCKED_BY_CORE] Advisory file locking / process-exit status API
- Impact: no kernel advisory lock and no process-exit status API for robust daemon coordination.
- Workaround: cooperative PID+session lock file with heartbeat, stale-owner detection, and explicit age-based takeover.
