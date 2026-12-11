# app-hyperfine

Statistical command benchmark planner and reporter for Redblue. The app expands
parameter sweeps into concrete benchmark commands, consumes measurements from a
replay file, computes robust timing statistics, and renders text, JSON, CSV, or
Markdown reports with relative timing and rank comparisons.

The design follows the workflow of Hyperfine: warm up the command, collect a
series of timings, report mean, median, min, max, standard deviation, MAD, and
p90/p95/p99 percentiles, then compare every benchmark against the fastest one.

## Live execution is blocked by core

Redblue exposes no programmatic shell, process-execution, stdout/stderr capture,
or monotonic clock API. `app-hyperfine` therefore cannot time a live command
in-process. Live mode returns a `[BLOCKED_BY_CORE]` result and directs users to:

- `--dry-run` to inspect the expanded benchmark plan, or
- `--replay FILE` to analyse measurements collected by another tool.

This limitation is logged as `HF-001` in `docs/ledger/app-hyperfine.md`.

## Layout

```
apps/app-hyperfine/
  README.md
  rb.toml
  redblue.manifest
  src/app-hyperfine.rb                entry point
  src/modules/hyperfine_core.rb       planner, replay reader, statistics, exporters, CLI
  src/modules/hyperfine_store.rbl     durable state, backups, locking, history, baselines
  modules/                            symlink used by imports from the app root
  tests/app-hyperfine_test.rb         deterministic unit and integration tests
  tests/app-hyperfine_hardening_test.rbl  persistence, recovery, locking and regression tests
  tests/app-hyperfine_slice2_hardening_test.rbl  backup-first persistence, lock waiting, and CLI edge cases
  tests/app-hyperfine_slice3_hardening_test.rbl  checksummed state, lock heartbeat, health checks, and retention
  tests/app-hyperfine_slice3_edge_test.rbl  fractional lock waits, envelope rejection, and lock admin edge cases
  tests/app-hyperfine_slice3_recovery_test.rbl  checksummed baselines, stricter state validation,
                                                bounded replay reads, atomic exports, and CLI completeness
```

## Requirements

- Redblue 0.10.x (`rb` on `PATH`). The manifest targets language `0.2.0`.
- A replay file containing timing measurements.

## Run

From `apps/app-hyperfine`:

```sh
# Show the expanded benchmark plan without running anything
rb run src/app-hyperfine.rb --dry-run \
  -L lang rust,go \
  -P size 1 3 \
  'build --lang {lang} --size {size}'

# Analyse measurements collected by another tool
rb run src/app-hyperfine.rb --replay measurements.json \
  --runs 5 --warmup 0 'build --release'

# Write a JSON report and also print the text report
rb run src/app-hyperfine.rb --replay measurements.json \
  --runs 5 --warmup 0 --export-json report.json 'build --release'

# Choose a report format directly
rb run src/app-hyperfine.rb --replay measurements.json --runs 5 --warmup 0 --csv 'build'
rb run src/app-hyperfine.rb --replay measurements.json --runs 5 --warmup 0 --markdown 'build'
```

Quote commands that contain spaces so they arrive as one command argument.

## Options

| Option | Description |
| --- | --- |
| `-r, --runs N` | Measured runs per benchmark (default 10). |
| `-w, --warmup N` | Discarded warmup runs (default 3). |
| `--min-runs N` | Enable adaptive runs with this minimum. |
| `--max-runs N` | Upper bound for adaptive runs. |
| `--ignore-failure` | Keep going when a replayed measurement fails. |
| `--retries N` | Retry a failed measurement up to `N` additional times. |
| `-L, --parameter-list NAME VALUES` | Comma-separated values, such as `-L lang rust,go`. |
| `--parameter-list NAME=V1,V2` | Inline parameter list form. |
| `-P, --parameter-scan NAME MIN MAX` | Inclusive numeric scan. |
| `--parameter-scan NAME=MIN:MAX:STEP` | Inline scan with an optional step. |
| `-D, --parameter-step-size STEP` | Default numeric scan step (default 1). |
| `--parameter-step STEP` | Alias for `--parameter-step-size`. |
| `--replay FILE` | Read durations from a JSON or line-oriented replay file. |
| `--input FILE` | Alias for `--replay`. |
| `--measurements FILE` | Alias for `--replay`. |
| `--dry-run`, `--plan` | Print the expanded commands without running. |
| `--output FORMAT` | `text`, `json`, `csv`, or `markdown`. |
| `--export FILE` | Write the selected output format to a file. |
| `--export-json FILE` | Write a JSON report. |
| `--export-csv FILE` | Write a CSV report. |
| `--export-markdown FILE` | Write a Markdown report. |
| `--json`, `--csv`, `--markdown` | Shortcuts for `--output`. |
| `--state FILE` | Persist history to `FILE` with atomic writes and a `.bak` backup. |
| `--state-max-runs N` | Keep only the newest `N` runs in the state file (1-200). |
| `--history` | Show saved run history; no command is required. |
| `--history-limit N` | Number of history entries to show (default 10). |
| `--check-state` | Validate the state file, checksum, format, and backup health. |
| `--lock-status` | Show the advisory lock owner, age, and heartbeat; no command is required. |
| `--unlock` | Remove a stale advisory lock; a live owner is never removed. |
| `--baseline FILE` | Compare the current run against a saved state or JSON report. |
| `--fail-on-regression` | Mark the result as failed when it is slower than the baseline. |
| `--max-regression PCT` | Allowed slowdown before a regression (default 0) and implies gating. |
| `--no-lock` | Skip the advisory state lock. |
| `--lock-timeout N` | Seconds to wait for a busy state lock (default 0); fractional values are accepted. |
| `-q, --quiet` | Suppress report output; state is still saved. |
| `-n, --name NAME` | Name for the corresponding command. |
| `--command-name NAME` | Alias for `--name`. |
| `--setup CMD`, `--prepare CMD`, `--cleanup CMD` | Recorded lifecycle commands. |
| `--shell CMD` | Requested shell (recorded, but live execution is blocked). |
| `-h, --help` | Show help text. |
| `-V, --version` | Show the version. |

Parameter placeholders use the form `{NAME}`. Use `{{` and `}}` for literal
braces in a command.

## Replay file formats

### JSON array or object

A JSON replay can be a flat list of durations:

```json
[0.184, 0.179, 0.181]
```

A list of records with `duration`, `time`, `seconds`, or `mean` fields:

```json
[
  {"name": "build", "times": [0.184, 0.179, 0.181]},
  {"name": "test", "duration": 0.052}
]
```

Or an object mapping benchmark names to a duration, a list of durations, or a
record containing a duration:

```json
{"build": [0.184, 0.179], "test": 0.052}
```

Records can include `ok`, `exit_code`, `stdout`, and `stderr`. A record with
`ok: false` or a non-zero `exit_code` counts as a failed measurement unless
`--ignore-failure` is set.

### Line-oriented text

Each non-empty line is `DURATION` or `NAME,DURATION`:

```text
0.184
build,0.179
build,0.181
test,0.052
```

Tabs and spaces also work as separators. Lines starting with `#` are comments.

## Persistent history, baselines, and recovery

`--state FILE` appends each completed run to a small JSON history document. The
write is atomic: content goes to a unique temporary file and is renamed into
place, while the previous version is rotated to `FILE.bak`. New writes use a
SHA-256 checksummed envelope, so a payload that is still valid JSON but has been
truncated, altered, or partially rewritten is detected before it is trusted.
Older plain-JSON state files are still accepted. The store keeps the most recent
200 runs by default, and `--state-max-runs N` can lower that retention window.

`--check-state` reports the state status, format (`checksummed`, `plain`,
`backup`, `missing`, or `unreadable`), run count, byte size, and checksum without
running a benchmark, which makes it suitable for scripts and CI health checks.
Loaded history is validated run by run: non-object runs, non-list `results`,
and non-numeric or negative durations reset the cache instead of trusting it.
Replay input is capped at 16 MiB, and exports are written through a unique
temporary file plus an atomic rename so a partial report never replaces the
previous one.

If the primary state file cannot be parsed, `load_state` falls back to
`FILE.bak`; if the primary is missing entirely but a backup exists, the backup
is still used. When neither copy is usable, the run starts from an empty state
and the unreadable primary is renamed to `FILE.corrupt` so it is preserved for
inspection. Before a save rotates the old primary into the backup slot, that
primary is validated, so a corrupt cache can never overwrite the last good
backup. Recovered and reset runs quarantine the bad primary. A state load never
blocks a benchmark, and a failed state or export write leaves the completed
report intact in its result.

Unless `--no-lock` is given, writes are guarded by `FILE.lock`, which records the
pid, session, epoch, process start token, heartbeat, and beat count. A lock owned
by a live process is refused (optionally waiting with `--lock-timeout`), while
stale locks are replaced. The start token protects against pid reuse, and a long
live run keeps its lock even if the original timestamp is old. `--lock-status`
shows the owner, age, and heartbeat, while `--unlock` removes only a stale lock.
Locks are released on both success and error paths, including baseline and
replay failures. `--dry-run` plans also display recorded `--shell`, `--setup`,
`--prepare`, and `--cleanup` lifecycle entries.


With `--baseline FILE` the current run is compared against a saved state file or
a JSON report. A checksummed state envelope is verified and decoded before its
latest run is used, so a tampered baseline is rejected instead of producing a
misleading comparison. Without an explicit file, `--fail-on-regression` and
`--max-regression` compare against the most recent run in `--state`. Baseline
entries are matched by benchmark name and then by command. Regressions are
reported in text and JSON output, and `--fail-on-regression` sets the result's
`ok` flag to `no`.

```sh
# Save history and show it later
rb run src/app-hyperfine.rb --replay measurements.json --runs 5 --warmup 0 \
  --state my-bench.json 'build --release'
rb run src/app-hyperfine.rb --state my-bench.json --history
rb run src/app-hyperfine.rb --state my-bench.json --check-state
rb run src/app-hyperfine.rb --state my-bench.json --lock-status

# Compare against the previous run and fail on any slowdown
rb run src/app-hyperfine.rb --replay measurements.json --runs 5 --warmup 0 \
  --state my-bench.json --fail-on-regression 'build --release'
```

## Statistics and reports

The report includes:

- run and warmup counts, failures, and success status;
- sum, minimum, maximum, mean, median, variance, sample variance, and standard
  deviation;
- median absolute deviation (MAD) and p50/p90/p95/p99 percentiles;
- relative standard deviation, relative time against the fastest benchmark, and
  rank.

JSON reports include both `durations` and `times` arrays for compatibility with
Hyperfine-style consumers, plus per-parameter values and the full statistics
record. CSV reports use one row per benchmark and one column per parameter.
Markdown reports are suitable for pasting into a pull request or README.

## Development

```sh
rb test
rb lint src/modules/hyperfine_core.rb
rb lint src/modules/hyperfine_store.rbl
rb format --check src/modules/hyperfine_core.rb
```

Tests are deterministic and use temporary replay, state, and export files inside
the tests directory. They cover argument parsing, parameter expansion, scans,
statistics, replay parsing, adaptive runs, failure handling, all exporters, the
CLI entry points, state round-trips, backup-first persistence, missing-primary
recovery, corrupt-state quarantine, checksummed-state tamper detection,
legacy-state migration, configurable retention, state health checks, bounded
history retention, lock conflicts, lock heartbeat and pid-reuse protection,
lock waiting and stale takeover, history rendering, baseline comparison from
plain and checksummed state, regression gating, retries, bounded replay reads,
atomic export replacement, stricter state validation, non-fatal persistence and
export failures, reset-history rendering, and negative-duration rejection.

## Out-of-scope core findings

- `HF-001`: no process-execution, shell, stdout/stderr-capture, or monotonic
  clock API, so live benchmarks are blocked and replay mode is provided.
- `HF-002`: no process-exit or status-code API, so `main` reports failures in
  its result and on stderr but cannot return a non-zero process status.
