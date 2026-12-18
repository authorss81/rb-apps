# btop-rb findings ledger

This file records btop-rb-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by the btop-rb slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| BTOP-001 | [BLOCKED_BY_CORE] | btop-rb / core stdin | Redblue exposes line-oriented `input()` but no raw single-key reader or explicit EOF signal, so the TUI waits for Enter and treats a blank line as quit. |
| BTOP-002 | [BLOCKED_BY_CORE] | btop-rb / stdlib terminal | No terminal-size, ioctl, or resize API exists, so btop-rb uses a fixed panel width and page size. |
| BTOP-003 | [BLOCKED_BY_CORE] | btop-rb / stdlib metrics | No portable CPU, memory, load, or uptime metrics API exists, so btop-rb reads Linux `/proc` files directly. |
| BTOP-004 | [BLOCKED_BY_CORE] | btop-rb / CLI exit status | No process-exit or status-code API exists. The CLI returns `{ok: no, status: ...}` for bad flags, failed repair/reset/lock paths, and failed persistence, and the entry point triggers a runtime `to_number` failure on failed results so the process exits non-zero. Library callers should still inspect `ok`/`status`; the runtime diagnostic is a workaround, not an exit API (`exit_code` calls `to_number("btop-rb: " + message)`). |
| BTOP-005 | [BLOCKED_BY_CORE] | btop-rb / stdlib files | No `fsync`/`fdatasync` API exists. Checkpoints use a temp-file rename and `FILE.bak` rotation, so process crashes are handled but power-loss durability depends on OS writeback. |
| BTOP-006 | [BLOCKED_BY_CORE] | btop-rb / core concurrency | No advisory file locking, atomic exclusive-create, threads, async tasks, timers, select, or poll API exists. btop-rb uses a cooperative PID lock with heartbeat, session-checked release, stale detection, and optional age-based takeover; the check/rename race remains. |
| BTOP-007 | [BLOCKED_BY_CORE] | btop-rb / stdlib files | No `lstat`, `readlink`, `realpath`, inode, or hardlink-identity API exists. `path.resolve` is lexical only, so symlink and hardlink aliases of checkpoints, backups, or locks cannot be detected. Mitigations: checkpoint writes refuse to replace any existing non-checkpoint path (including a symlink whose target is not a checkpoint) unless `--force` is given, and lock acquisition refuses to overwrite a path holding a valid btop-rb checkpoint. | `files.exists` and `files.read` follow links, `path.realpath(path)` / `path.same_file(a, b)` are unavailable; `path.resolve` only normalizes `.`/`..`. |
| BTOP-008 | [BLOCKED_BY_CORE] | btop-rb / stdlib files | No `stat`, file-size, pre-read limit, or streaming-read API exists, so `files.read` allocates the whole file before caps can run. btop-rb now applies post-read byte caps of 5 MB to checkpoint/lock content and 1 MB to each proc file, rejecting oversize input before parsing or ingesting it, but a multi-GB file still allocates during the initial read. | `files.size(path)` / `files.stat(path)` / `files.read_chunk(path, n)` are unavailable; `read_text_status` checks `length(bytes.from_text(text))` after `files.read(path)`. |
| BTOP-009 | [BLOCKED_BY_CORE] | btop-rb / stdlib files | No atomic exclusive-create (`O_EXCL`) or `files.mkdir` API exists, so temp files and lock takeover remain check-then-write. Temp names include PID, nanosecond timestamps, and a short SHA-256 entropy suffix and skip existing candidates; lock acquisition re-checks for a live owner immediately before rename and verifies ownership after rename, narrowing but not closing the race. | `files.try_create_exclusive(path)` / `files.mkdir(path)` are unavailable; `unique_temp_path` uses `files.exists` and `files.write` follows any pre-existing link at the chosen path. |
| BTOP-010 | [BLOCKED_BY_CORE] | btop-rb / stdlib files | No file-type (`stat`/`lstat`) or open-by-fd API exists, so checkpoint/lock reads cannot prove a path is a regular file before reading or prevent FIFO/device/symlink targets from being followed. btop-rb rejects empty/unreadable reads and enforces post-read size/shape validation, but cannot safely preflight special files. | `files.stat(path)` / `files.is_file(path)` / `files.open(path, "r")` with fd reads are unavailable. |
| BTOP-011 | [BLOCKED_BY_CORE] | btop-rb / stdlib terminal | No Unicode display-width/wcwidth or grapheme-width API exists, so `fit`/`fit_right` use character counts. Wide, combining, or ambiguous-width names can still overflow terminal columns even after control/C1/bidi sanitization. | `text.display_width` / `unicode.width` unavailable; renderer pads by `length(text)`. |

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
can still reach the same file through different lexical paths. Slice 5 adds
conservative overwrite guards (`--force` for non-checkpoint files and reset),
post-read byte caps, bounded core counts and quarantine suffixes, non-finite
number guards, control-character sanitization, read-error-versus-corruption
recovery ordering, and symlink-aware non-checkpoint refusal, recorded in
BTOP-007 through BTOP-009.
