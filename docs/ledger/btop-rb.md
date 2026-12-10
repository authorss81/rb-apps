# btop-rb findings ledger

This file records btop-rb-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by the btop-rb slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| BTOP-001 | [BLOCKED_BY_CORE] | btop-rb / core stdin | Redblue exposes line-oriented `input()` but no raw single-key reader or explicit EOF signal, so the TUI waits for Enter and treats a blank line as quit. |
| BTOP-002 | [BLOCKED_BY_CORE] | btop-rb / stdlib terminal | No terminal-size, ioctl, or resize API exists, so btop-rb uses a fixed panel width and page size. |
| BTOP-003 | [BLOCKED_BY_CORE] | btop-rb / stdlib metrics | No portable CPU, memory, load, or uptime metrics API exists, so btop-rb reads Linux `/proc` files directly. |
| BTOP-004 | [BLOCKED_BY_CORE] | btop-rb / CLI exit status | No process-exit or status-code API exists. The CLI prints descriptive `Error: ...` diagnostics, but the process still exits 0 and automation must inspect stderr. |
| BTOP-005 | [BLOCKED_BY_CORE] | btop-rb / stdlib files | No `fsync`/`fdatasync` API exists. Checkpoints use a temp-file rename and `FILE.bak` rotation, so process crashes are handled but power-loss durability depends on OS writeback. |
| BTOP-006 | [BLOCKED_BY_CORE] | btop-rb / core concurrency | No advisory file locking, atomic exclusive-create, threads, async tasks, timers, select, or poll API exists. btop-rb uses a cooperative PID lock with heartbeat, session-checked release, stale detection, and optional age-based takeover; the check/rename race remains. |

Slice 2 hardening did not add other core blockers. Checkpoint SHA-256 envelopes,
trailing-data rejection, BOM/CRLF normalization, backup restore and quarantine,
baseline resume, CSV/JSON/summary output, reset/repair commands, and lock
collision checks all use existing Redblue text, record, JSON, hashing, time, and
file APIs.

Slice 3 hardening also added no new core blockers. It makes the `--repair` and
`--reset-history` CLI paths operate on real files before the monitor starts,
restores a corrupt primary from a valid backup during normal recovery, updates
the instance-lock heartbeat on every interactive sample, makes
`--max-refreshes` count sample refreshes, rejects duplicate core names and
fractional statistics in checkpoints, tolerates non-text parser input, handles
`--` in argument parsing, and keeps quarantine pruning and backup rotation
deterministic. These changes use only existing Redblue text, record, JSON,
hashing, time, path, and file APIs.

Three core language semantics shaped the implementation and are recorded here
for future slices:

1. Imported module functions may not see module functions unless the caller
   imports the module itself, so `btop_core` imports `BtopState` inside the
   functions that call it. `src/modules/BtopState.rb` links `btop_state.rbl` so
   the import name resolves.
2. Variables are dynamically scoped across calls, so every function in
   `btop_state.rbl` uses a function-specific local-name prefix. Without that,
   a nested helper such as `load_payload` could overwrite a caller's
   `write_checkpoint` text or payload mid-operation.
3. Boolean `or`/`and` expressions may evaluate both operands before combining
   them, so a guard such as `is_text(path) is no or text.trim(path) is ""`
   still calls `text.trim` on a non-text value. Path and text guards in
   `btop_state.rbl` now use separate `if` blocks; future code must not rely on
   short-circuit evaluation to keep argument types safe.

Duplicate checkpoints and lock/checkpoint path collisions are detected with
normalized lexical paths. Canonical file identity (`lstat`, `readlink`,
`realpath`, inodes, hardlinks) is unavailable, so symlink or hardlink aliases
can still reach the same file through different lexical paths.
