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

This limitation is logged as `HF-001` in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

## Layout

```
apps/app-hyperfine/
  README.md
  rb.toml
  redblue.manifest
  src/app-hyperfine.rb                entry point
  src/modules/hyperfine_core.rb       planner, replay reader, statistics, exporters, CLI
  modules/                            symlink used by imports from the app root
  tests/app-hyperfine_test.rb         deterministic unit and integration tests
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
rb format --check src/modules/hyperfine_core.rb
```

Tests are deterministic and use temporary replay and export files inside the
tests directory. They cover argument parsing, parameter expansion, scans,
statistics, replay parsing, adaptive runs, failure handling, all exporters, and
the CLI entry points.

## Out-of-scope core findings

- `HF-001`: no process-execution, shell, stdout/stderr-capture, or monotonic
  clock API, so live benchmarks are blocked and replay mode is provided.
- `HF-002`: no process-exit or status-code API, so `main` reports failures in
  its result and on stderr but cannot return a non-zero process status.
