# app-hyperfine ledger

## [BLOCKED_BY_CORE] HF-001: No process execution / clock API for live benchmarks
- **Impact:** `app-hyperfine` cannot spawn commands, capture stdout/stderr/exit codes, or take monotonic timings in-process.
- **Workaround:** Live mode returns a clear `[BLOCKED_BY_CORE]` error; the app supports `--dry-run` planning and `--replay FILE` analysis of externally collected measurements (JSON or line-oriented). All stats/export/compare logic runs deterministically on replayed data.
- **Needed from core:** Process spawn/exec API, stdout/stderr capture, exit status, and a monotonic clock/timer primitive.

## [BLOCKED_BY_CORE] HF-002: No process exit/status API
- **Impact:** `main` cannot return a non-zero process exit code on failure.
- **Workaround:** Failures are reported in the structured result and via `console.error`; callers/tests inspect the returned result.
- **Needed from core:** `sys.exit(code)` / process status propagation.

## [BLOCKED_BY_CORE] HF-003: No exclusive create or fsync primitive
- **Impact:** Advisory lock acquisition cannot use an atomic `O_EXCL` create, and persisted state/lock writes cannot fsync the file or parent directory. A crash could still lose a rename, and two processes that both observe a missing lock at the same instant could both believe they acquired it.
- **Workaround:** Locks are written to a unique temporary file and renamed, then verified against the owner session. State writes are checksummed and backed up before use, live owners are never reclaimed by age, and pid reuse is detected with `/proc/<pid>/stat` start tokens plus heartbeats.
- **Needed from core:** Atomic exclusive file creation, file/parent-directory fsync, and a simple atomic compare-and-swap or advisory-lock API.

## Slice 2 hardening notes (no new core blockers)

- Persistence now validates the existing primary before rotating it into the
  `.bak` slot, so a corrupt cache cannot destroy the last good backup.
- `load_state` recovers a missing primary from `FILE.bak`, and recovered/reset
  runs quarantine the unusable primary before writing fresh history.
- History remains capped at 200 runs with newest-first retention semantics.
- Advisory locks expose status/reclaim helpers, honour `--lock-timeout`, can be
  bypassed with `--no-lock`, and are released on baseline/replay error paths.
- State and export write failures are reported without discarding the completed
  report; dry-run plans include recorded lifecycle commands.
- Added `tests/app-hyperfine_slice2_hardening_test.rbl` covering the above.

## Slice 3 hardening notes (new blocker HF-003)

- New state writes use a SHA-256 checksummed envelope while legacy plain state
  files remain readable; a valid-JSON but altered payload is rejected and the
  backup is used instead.
- `--check-state` reports status, format, run count, bytes, and checksum;
  `--state-max-runs`/`--retain` controls history retention between 1 and 200.
- Advisory locks now record a `/proc` start token and heartbeat. A live process
  is never considered stale because its original epoch is old, and pid reuse is
  detected instead of blocking a new owner forever.
- `--lock-status` and `--unlock` expose lock inspection and safe stale-lock
  cleanup; a live owner is always protected.
- Added `tests/app-hyperfine_slice3_hardening_test.rbl` covering checksums,
  legacy migration, tamper recovery, lock heartbeat/age, retention, health
  checks, and lock administration.

## Slice 3 recovery and CLI-completeness notes (no new core blockers)

- `--baseline` now accepts a checksummed state envelope: the checksum is
  verified, the payload decoded, and the latest run extracted. A tampered or
  truncated baseline state is rejected with a descriptive error instead of
  silently producing an empty or misleading comparison.
- State loading validates each run and result record, rejecting non-object
  runs, non-list `results`, and non-numeric or negative durations so a damaged
  cache resets safely instead of being normalized into empty history.
- Replay input is bounded to 16 MiB before JSON or line parsing, and export
  reports are written through `write_atomic_fresh` (unique temporary sibling
  plus atomic rename) so partial writes cannot replace a prior report.
- Added `tests/app-hyperfine_slice3_recovery_test.rbl` covering checksummed
  baselines, tampered baseline rejection, malformed run records, replay byte
  budgets, atomic exports, lock waiting/reclaim, corrupt-primary health, reset
  history rendering, and help/version/terminator/alias CLI completeness.
