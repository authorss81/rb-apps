# sysmon

A pure-Redblue system monitor TUI for Linux. It samples the `/proc` filesystem
and renders CPU load, memory pressure, and a navigable process table with ANSI
terminal output.

## Features

- Aggregate CPU usage from `/proc/stat`, measured as the busy delta between two
  samples.
- Memory usage from `/proc/meminfo`, using `MemAvailable` when the kernel
  provides it and falling back to `MemFree`.
- Process list from `/proc/<pid>/{stat,status,cmdline}`, including PID, state,
  resident memory, thread count, UID, and the full command line.
- Per-process CPU percentage from `/proc/<pid>/stat` tick deltas, scaled by the
  number of online CPUs.
- Keyboard-driven navigation, paging, sorting, and help inside the terminal.
- One-shot text and JSON output for scripts and health checks.

## Requirements

- Linux with a mounted `/proc`.
- Redblue 0.4.3 (`rb` on `PATH`). The project manifest targets language 0.2.0.

## Run

From `apps/sysmon`:

```sh
rb run src/sysmon.rb
rb run src/sysmon.rb --once
rb run src/sysmon.rb --json
rb run src/sysmon.rb --interval=2
```

`--once` prints one snapshot. `--json` prints the same snapshot as JSON.
`--interval=N` sets the seconds between samples (fractions are allowed).

## Keys

| Key | Action |
|---|---|
| `j` / `down` | select the next process |
| `k` / `up` | select the previous process |
| `next` / `pgdn` | move down one page |
| `prev` / `pgup` | move up one page |
| `g` / `home` | select the first process |
| `end` | select the last process |
| `s` | cycle sorting: CPU, memory, PID, name |
| `h` / `?` | toggle the help panel |
| `c` | clear the status message |
| `r` / `Enter` | take a fresh sample |
| `q` | quit |

The Redblue core exposes line-oriented `input()` rather than raw key events, so
each key command is followed by `Enter`. The limitation is recorded in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

## Layout

- `src/sysmon.rb` — entry point; imports the core and starts the CLI.
- `src/modules/sysmon_core.rb` — `/proc` parsers, collectors, view model,
  navigation state, and renderer.
- `tests/sysmon_test.rb` — fixed-fixture unit tests plus live `/proc`
  integration tests.
- `redblue.manifest` — project name, version, and language range used by `rb`.
- `rb.toml` — package metadata for repository tooling.
- `modules` and `tests/modules` — links to `src/modules` so the source entry and
  the test harness import the same implementation under Redblue's import rules.

## Test

From `apps/sysmon`:

```sh
rb test
```

The suite covers CPU and memory parsing, process `stat`/`status`/`cmdline`
parsing, percentage math, formatting, sorting, navigation bounds, rendering,
argument parsing, and live `/proc` collection. It does not sleep or depend on
specific live process values.

## Notes

The collector intentionally reads `/proc` directly because the Redblue standard
library does not expose a process or terminal-control API. This keeps the app
dependency-free, but makes it Linux-specific. Raw single-key input, terminal
size detection, and a portable process API are logged as upstream core gaps.
