# app-watch findings ledger

This file records app-watch-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index.

| ID | Status | Target | Summary |
| --- | --- | --- | --- |
| WATCH-001 | [BLOCKED_BY_CORE] | app-watch / process execution | Redblue v0.16 exposes no process spawn/exec, shell invocation, stdin/stdout/stderr pipe, child pid, wait, or child exit-status API. The option parser, scheduler, diff engine, renderer, and teardown state machine are complete, but the CLI cannot launch a real command. `wc_engine_tick` accepts an injected runner or a record of scripted outcomes, and `wc_main_with_runner` runs the deterministic session loop. The built-in CLI runner returns a descriptive blocked result instead of pretending to execute. | No `process.spawn`, `process.exec`, `process.pipe`, `process.wait` or equivalent exists; `wc_invoke_runner` accepts a function or scripted outcomes. |
| WATCH-002 | [BLOCKED_BY_CORE] | app-watch / signals and terminal | No signal-handler installation API is exposed, so the CLI cannot catch SIGINT/SIGTERM itself. `wc_engine_handle_signal` and `wc_engine_shutdown` model idempotent alternate-screen teardown, cursor restoration, and scheduler cancellation for a host signal handler. There is also no tty-detection, terminal-size, ioctl, resize-event, or raw key API, so dimensions come from `--width`/`--height` and the renderer cannot react to a live resize. | `signal.on("SIGTERM", handler)` / `terminal.size()` / `terminal.columns()` / `console.read_key` are unavailable. |
| WATCH-003 | [BLOCKED_BY_CORE] | app-watch / CLI exit status | Redblue exposes no process-exit or status-code API. `wc_main` returns `{ok: no, status: 2}` for usage errors and reports blocked execution, but the process still exits 0. Callers must inspect the returned result or stderr. | `exit(code)` / `process.exit(code)` are unavailable; `wc_main` returns a status field yet cannot change the process status. |
| WATCH-004 | [BLOCKED_BY_CORE] | app-watch / core modules | A module imported by another module is not consistently visible transitively: `import watch_core` alone can load a dependency module without exposing all of its exported functions. The entry point imports `watch_diff`, `watch_terminal`, and `watch_scheduler` before `watch_core`, and tests do the same. Until module resolution is fixed, direct library users must load leaf modules first. | A wrapper module that does `import watch_scheduler` and calls `watch_scheduler.ws_validate_interval` fails with `Module 'watch_scheduler' has no function 'ws_validate_interval'` unless the caller imports `watch_scheduler` first. |

No additional core features were needed for interval validation, non-overlap
scheduling, precise cadence and skip counting, bounded LCS and prefix/suffix
diffs, permanent line highlighting, output sanitization, tab expansion, screen
fitting, alternate-screen rendering, idempotent teardown, resize handling, or
deterministic engine tests.
