# app-watch

`app-watch` is a pure-Redblue periodic command runner in the spirit of
[`watch(1)`](https://gitlab.com/procps-ng/procps) (GPL-2.0-or-later) and
[`reflex`](https://github.com/cespare/reflex) (MIT). It runs a command on an
interval, paints the output in the terminal's alternate screen buffer, and can
highlight lines that changed since the previous run.

## Layout

```
apps/app-watch/
  README.md
  rb.toml
  redblue.manifest
  src/app-watch.rbl                 entry point
  src/modules/watch_diff.rbl        bounded line diff and permanent highlighting
  src/modules/watch_terminal.rbl    escapes, sanitization, frame rendering, teardown
  src/modules/watch_scheduler.rbl   interval validation and precise cadence
  src/modules/watch_core.rbl        option parsing, runner boundary, engine and CLI
  tests/app-watch_test.rbl          deterministic unit and integration tests
```

## Usage

```sh
rb run src/app-watch.rbl -n 2 -d -- make test
rb run src/app-watch.rbl --once -- date
rb run src/app-watch.rbl -n 0.5 --differences=permanent -- ./check.sh
```

`--` is safest when the command has its own flags. If omitted, the first
non-option argument starts the command. Supported options:

| Option | Behavior |
| --- | --- |
| `-n`, `--interval SECONDS` | Seconds between runs, default `2`, minimum `0.000001`, maximum `86400`. |
| `-d`, `--differences` | Reverse-video lines added or changed since the previous run. |
| `--differences=permanent` | Keep changed lines highlighted for the rest of the session. |
| `-t`, `--no-title` | Hide the command/status header. |
| `--precise` | Anchor the cadence to the start time and skip missed slots instead of bursting. |
| `--max-runs N` | Stop after `N` completed runs; `0` means unlimited. |
| `--once` | Stop after the first completed run. |
| `--width N`, `--height N` | Fixed render size used by the frame renderer. |
| `-h`, `--help` | Print usage. |
| `-V`, `--version` | Print the version. |

## Behavior

- Every run repaints the alternate screen and restores the cursor and normal
  screen on normal exit, `--once`, `--max-runs`, or when a host calls the
  shutdown path for SIGINT/SIGTERM.
- `-d` compares line-oriented output. Ordinary outputs use a longest-common-
  subsequence diff capped at 900 lines; larger outputs use a bounded
  prefix/suffix comparison so a pathological command cannot allocate an
  unbounded matrix.
- Trailing blank lines are ignored, CRLF and CR are normalized, and command
  output is sanitized before rendering. Terminal escape sequences and C0
  controls cannot move the cursor, clear the screen, or inject colors.
- Every repaint erases each row's tail before moving on, so a shorter new line
  leaves no stale characters from the previous frame. Retained output and
  permanent highlight memory are both bounded for long-running sessions.
- The scheduler never overlaps runs. Without `--precise`, the next run starts
  after the command finishes. With `--precise`, the original cadence is kept and
  skipped slots are counted.
- A non-zero exit or signal is recorded and reported in the header; it does not
  stop the loop unless `--max-runs` or `--once` ends the session.

## Library API

The diff, terminal and scheduler modules are deterministic and take explicit
values. The engine accepts either a runner function or a record of scripted
outcomes, plus an injected clock and sleeper:

```redblue
import watch_diff
import watch_terminal
import watch_scheduler
import watch_core

set options to watch_core.wc_parse_args(["-n", "0.5", "-d", "--", "make"])
set engine to watch_core.wc_engine_new(options, 0)
set engine to watch_core.wc_engine_start(engine).engine
set tick to watch_core.wc_engine_tick(engine, 0, {outcomes: [{exit_code: 0, stdout: "ok\n"}]})
set stopped to watch_core.wc_engine_shutdown(tick.engine, "SIGTERM", 1)
```

The entry point imports `watch_diff`, `watch_terminal` and `watch_scheduler`
before `watch_core`; direct library callers must do the same in Redblue v0.16
because a module-imported dependency is not consistently visible transitively.
`watch_main_with_runner` runs the deterministic loop with injected clock and
sleeper functions for embedding or tests.

## Core limitation

Redblue v0.16 exposes no process-spawn, shell-exec, pipe, wait, signal-handler,
tty-detection, terminal-size, or process-exit API. The CLI therefore cannot
launch a real child. It validates options, enters the alternate screen, reports
a descriptive blocked result, and tears the screen down cleanly. Embedders
inject a runner for real command execution. The missing core features are
recorded as `[BLOCKED_BY_CORE]` in
[`docs/ledger/app-watch.md`](../../docs/ledger/app-watch.md).

## Verification

```sh
cd apps/app-watch && rb test
(cd .. && ops-core/verify.sh app-watch target-repo)
```
