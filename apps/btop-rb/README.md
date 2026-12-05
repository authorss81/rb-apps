# btop-rb

A pure-Redblue, multi-panel CPU and memory resource monitor for Linux. It
samples the `/proc` filesystem, keeps a rolling history, and renders CPU,
memory, swap, load, and uptime panels with Unicode block sparklines.

## Features

- Rolling sparkline history for aggregate CPU, memory, and swap usage.
- Per-core CPU rows with their own sparklines and paged scrolling.
- Multi-panel layout for CPU, MEM, and SYS (load, tasks, uptime, CPU count).
- Focus cycling, pause/resume, ASCII/block sparkline toggle, and help panel.
- One-shot text and JSON output for scripts, tests, and health checks.
- Configurable `--proc-root` so the monitor can read a mounted or fixture proc
  tree instead of hard-coding `/proc`.
- Defensive `/proc` parsing: corrupt counters, malformed memory fields, missing
  files, and partial mounts degrade to zeroes and a visible `DEGRADED` header
  instead of crashing.
- Bounded CLI validation for interval, width, page size, and history capacity,
  with descriptive errors for invalid or unknown options.
- No third-party dependencies and no network access.
- Sparkline levels and panel layout follow the familiar btop conventions, but
  the implementation is original Redblue code.

## Requirements

- Linux with a mounted `/proc`.
- Redblue 0.8.x (`rb` on `PATH`). The manifest targets language `0.2.0`.

## Run

From `apps/btop-rb`:

```sh
rb run src/btop-rb.rb
rb run src/btop-rb.rb --once
rb run src/btop-rb.rb --json
rb run src/btop-rb.rb --ascii
rb run src/btop-rb.rb --interval=2
rb run src/btop-rb.rb --width=72 --page-size=8
rb run src/btop-rb.rb --proc-root=/host/proc
rb run src/btop-rb.rb --version
```

`--once` prints one snapshot. `--json` prints one snapshot as JSON.
`--interval=N` sets the seconds between samples (fractions are allowed).
`--width=N` sets the panel width, `--page-size=N` sets the visible per-core
rows, `--capacity=N` sets the sparkline history length, and `--proc-root=PATH`
selects the proc filesystem mount. Every value option accepts both
`--flag=value` and `--flag value` forms. Invalid values are reported before the
TUI starts, and sizes are clamped to safe bounds.

## Keys

| Key | Action |
|---|---|
| `tab` | cycle the focused CPU, MEM, and SYS panels |
| `j` / `down` | scroll the per-core rows down |
| `k` / `up` | scroll the per-core rows up |
| `g` / `home` | jump to the first core row |
| `end` | jump to the last core page |
| `p` | pause or resume sampling |
| `a` | toggle ASCII and block sparklines |
| `h` / `?` | toggle the help panel |
| `c` | clear the status message |
| `r` | take a fresh sample |
| `q` / blank line | quit |

The Redblue core exposes line-oriented `input()` rather than raw key events, so
each key command is followed by `Enter`. An empty line is treated as end of
input and quits, which prevents the TUI from spinning forever when stdin closes.
The limitation is recorded in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

## Layout

- `src/btop-rb.rb` — entry point; imports the core and starts the CLI.
- `src/modules/btop_core.rb` — `/proc` parsers, rolling history, sparkline
  scaling, navigation state, panel renderer, and CLI.
- `tests/btop-rb_test.rb` — fixed-fixture parser, history, sparkline, state,
  render, CLI-validation, degraded-mode, and fixture-proc tests plus live
  `/proc` integration tests.
- `tests/fixtures/proc` — deterministic `/proc/stat`, `/proc/meminfo`,
  `/proc/loadavg`, and `/proc/uptime` snapshots used by the collector tests.
- `tests/fixtures/proc-partial`, `proc-corrupt`, `proc-memtotal-only`,
  `proc-malformed-samples`, `proc-empty-load`, `proc-empty-uptime`,
  `proc-short-uptime`, `proc-truncated-loadavg`, `proc-nonnumeric-loadavg`,
  `proc-aggregate-only`, `proc-negative-meminfo`, and `proc-negative-cpu` —
  partial, empty, truncated, aggregate-only, and negative-value proc trees used
  to assert `DEGRADED` handling.
- `redblue.manifest` — project name, version, and language range used by `rb`.
- `rb.toml` — package metadata for repository tooling.
- `modules` and `tests/modules` — links to `src/modules` so the entry point and
  the test harness import the same implementation.

## Test

From `apps/btop-rb`:

```sh
rb test
```

The suite covers CPU, memory, load, and uptime parsing, malformed-input
hardening, CPU-delta math, per-core history retention, sparkline level mapping
and windowing, formatting, navigation bounds, scaling, argument validation,
fixture-root collection, degraded-mode rendering, and live `/proc` collection.
It does not sleep on live data or assert machine-specific values.

## Notes

The collector reads `/proc` directly because Redblue has no portable process or
resource API. Raw single-key input, terminal-size detection, a portable metrics
API, and a process-exit status API remain upstream core gaps and are logged in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.
