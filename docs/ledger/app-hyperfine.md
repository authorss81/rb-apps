# app-hyperfine ledger

## [BLOCKED_BY_CORE] HF-001: No process execution / clock API for live benchmarks
- **Impact:** `app-hyperfine` cannot spawn commands, capture stdout/stderr/exit codes, or take monotonic timings in-process.
- **Workaround:** Live mode returns a clear `[BLOCKED_BY_CORE]` error; the app supports `--dry-run` planning and `--replay FILE` analysis of externally collected measurements (JSON or line-oriented). All stats/export/compare logic runs deterministically on replayed data.
- **Needed from core:** Process spawn/exec API, stdout/stderr capture, exit status, and a monotonic clock/timer primitive.

## [BLOCKED_BY_CORE] HF-002: No process exit/status API
- **Impact:** `main` cannot return a non-zero process exit code on failure.
- **Workaround:** Failures are reported in the structured result and via `console.error`; callers/tests inspect the returned result.
- **Needed from core:** `sys.exit(code)` / process status propagation.
