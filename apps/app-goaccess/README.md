# app-goaccess

`app-goaccess` is a pure-Redblue real-time web log analyzer with an interactive
terminal dashboard and a self-contained HTML dashboard. It parses Apache/Nginx
combined, common, and virtual-host access logs, aggregates the panels users
expect from GoAccess, and refreshes as the log grows.

The analyzer follows the proven GoAccess (MIT) panel model but is an original
Redblue implementation with no third-party dependencies and no network access.

## Features

- Apache/Nginx log parsing for the combined, common, vhost common, and vhost combined formats.
- Quoted-field tokenizer that understands escaped quotes, spaces inside fields,
  and bracketed timestamps.
- Request parsing into method, target, path, query, and protocol, including
  percent-decoding, dot-segment normalization, and absolute-form URLs.
- General statistics: total, valid, and invalid requests, bandwidth, unique
  visitors, unique files, static files, 404 URLs, referrers, user agents, and
  hosts.
- Panels for visitors by date, requests by date, hosts, requested files, static
  files, 404 URLs, referrers, referring sites, user agents, browsers, operating
  systems, status codes, methods, MIME types, and the hourly distribution.
- Browser, operating system, crawler/bot, MIME, and static-asset classifiers.
- Unique-visitor counting per group using the client host.
- Interactive TUI with panel navigation, paging, sorting, pause, help, and
  live refresh of an appended log file.
- Plain-text reports, JSON output, and a responsive dark HTML dashboard with
  per-panel share bars and optional auto-refresh.
- A `--serve` line stream that rewrites the HTML dashboard as log lines arrive,
  feeding only new lines into the running accumulator.
- A `--follow` tailer that consumes only new complete log lines, rebuilds after
  rotation or truncation, and persists an atomic checksummed checkpoint so a
  restart resumes exactly where it stopped.
- Prometheus metrics in the text exposition format for counters, panel rows, and
  tailer/checkpoint health, ready for a node_exporter textfile collector.
- Deterministic unit and integration tests with an access-log fixture.

## Layout

```
apps/app-goaccess/
  README.md
  rb.toml
  redblue.manifest
  src/app-goaccess.rb                 entry point
  src/modules/goaccess_core.rb        parser, accumulator, tailer, metrics, TUI, HTML and CLI
  modules/                            symlink used by imports from the app root
  tests/app-goaccess_test.rb          unit and integration tests
  tests/fixtures/access.log           sample combined access log
```

## Requirements

- Redblue 0.8.x (`rb` on `PATH`). The manifest targets language `0.2.0`.
- A plain-text Apache/Nginx access log.

## Run

From `apps/app-goaccess`:

```sh
# Interactive terminal dashboard (re-reads the log each refresh)
rb run src/app-goaccess.rb --log tests/fixtures/access.log
rb run src/app-goaccess.rb --log tests/fixtures/access.log --interval=2

# One-shot plain-text and JSON reports
rb run src/app-goaccess.rb --log tests/fixtures/access.log --report
rb run src/app-goaccess.rb --log tests/fixtures/access.log --json

# Write a standalone HTML dashboard
rb run src/app-goaccess.rb --log tests/fixtures/access.log --html dashboard.html

# Stream log lines from stdin and refresh the HTML dashboard file
tail -F /var/log/nginx/access.log | rb run src/app-goaccess.rb --serve --out dashboard.html

# Tail a log file with incremental aggregation, checkpointing and metrics
rb run src/app-goaccess.rb --log /var/log/nginx/access.log --follow \
  --html dashboard.html --checkpoint access.ckpt --metrics access.prom --interval 2

# Write Prometheus metrics for a one-shot analysis
rb run src/app-goaccess.rb --log tests/fixtures/access.log --metrics access.prom
```

### Streaming tailer and crash-safe checkpoints

`--follow` re-reads the log each `--interval` seconds, but it only feeds **new
complete lines** into the running accumulator; already-consumed lines are never
re-parsed. A trailing partial line is held back until its newline arrives. A
one-shot `--report`/`--json`/`--html` analysis of a static log still reads a
final line that lacks a trailing newline; only the incremental tailer holds it
back.

After each refresh the full accumulator (counters, unique-visitor sets, and
every panel group) is written to the checkpoint atomically:

1. the payload is serialised to JSON and prefixed with an HMAC-SHA-256 tag when
   `GOACCESS_CHECKPOINT_KEY` is present; if the process environment cannot be
   read or the variable is present but empty, checkpoint authentication and
   writes fail closed, while an explicitly absent key retains the legacy
   unkeyed SHA-256 format (the explicit `*_keyed` module helpers always require
   a non-empty key and there is no silent keyed-to-unkeyed fallback);
2. an exclusive sidecar lock (`FILE.lock` via `files.try_lock`) serialises
   writers; while holding it, a save whose offset trails a valid existing
   checkpoint is rejected as stale instead of rolling state backward;
3. a private random sibling temporary is created directly with the complete
   payload through `files.create_exclusive`, verified as a regular file with
   exact size and matching readback, and renamed over `FILE` through a pinned
   parent descriptor; symlink, non-regular and read-only targets are rejected,
   the committed path/identity/size is checked again, and temporary/lock files
   are cleaned up. No `files.copy` is used, so executable/setuid permission bits
   from an existing target are never copied onto a temporary or checkpoint.

The checkpoint payload omits in-memory dedupe maps; loading reconstructs both
list and group membership indexes from the validated lists/groups so resumed
tailers handle repeated hosts, paths and visitors without duplication. Log and
checkpoint reads stream lines with a line-count ceiling and count newline
separators toward the byte budget, bounding empty-line amplification. They also
pin parent directories and open descriptors through `/proc/self/fd`, verify
descriptor/file identity and size before and during reads, and fail closed if
that procfs identity information is unavailable.

When the file disappears during rotation, a tailer that already consumed lines
keeps its state, emits `goaccess_tailer_up 0`, warns once, and retries instead of
exiting; only an initial load with no data is fatal. `--follow` intervals below
one second are raised to one second unless `--max-refreshes` bounds the loop, so
`--interval 0` cannot busy-spin forever.

On startup the checkpoint is loaded, the tag, version, format, and record shape
are validated, and the first `offset` lines are re-hashed. An authentication
failure, a different log format, or a re-hashed prefix that no longer matches
(a rotated or rewritten log) triggers a clean rebuild instead of corrupt data.
The re-hash also detects truncation when the file now has fewer lines than the
checkpoint offset. Because Redblue exposes no `fsync`, `chmod`/mode metadata,
native no-follow open, or `renameat`, power-loss durability of the final rename
depends on the operating system writeback policy, new files inherit the process
umask, and a narrow path-based leaf-swap/rename race remains around the pinned
descriptor checks.

### Prometheus metrics

`--metrics FILE` writes the text exposition format. It includes:

- `goaccess_requests_total{result="valid|invalid"}` and
  `goaccess_bandwidth_bytes_total`, held as monotonic lifetime counters on the
  tailer so rotations, truncation, and rebuilds never make them decrease;
- unique visitor/file/static/404/referrer/agent/host gauges;
- `goaccess_panel_{hits,visitors,bandwidth_bytes}` for every panel row, labelled
  by `panel` and `label`, with Prometheus-escaped label values;
- `goaccess_tail_offset_lines`, `goaccess_tail_lines_appended_total`,
  `goaccess_tail_rebuilds_total`, `goaccess_checkpoint_{saves,errors}_total`,
  and `goaccess_tailer_up` for tailer and checkpoint health.

The file can be scraped by a node_exporter textfile collector or served by any
static metrics bridge; app-goaccess itself never opens a network socket.

### Options

| Option | Meaning |
|---|---|
| `--log FILE` | Access log to analyze. |
| `--format FORMAT` | `combined` (default), `common`, or `vhost`. |
| `--html FILE` | Write the HTML dashboard and exit. |
| `--report` | Print a plain-text report and exit. |
| `--json` | Print the aggregate statistics as JSON and exit. |
| `--tui` | Run the interactive terminal dashboard. |
| `--serve` | Read log lines from stdin and rewrite `--out`. |
| `--follow` | Tail `--log` with incremental aggregation and checkpoints. |
| `--out FILE` | HTML file refreshed by `--follow` or `--serve`. |
| `--checkpoint FILE` | Checkpoint path for `--follow` (default `FILE.goaccess.ckpt`). |
| `--metrics FILE` | Write Prometheus metrics to `FILE`. |
| `--max-refreshes N` | Stop `--follow` after `N` rounds (`0` means forever). |
| `--interval N` | Seconds between refreshes (default `1`). |
| `--page-size N` | TUI rows per page (default `15`). |
| `--limit N` | Rows per panel in reports and HTML (default `20`). |
| `--help` | Show usage. |

### Supported log formats

Combined log format:

```text
127.0.0.1 - frank [10/Oct/2000:13:55:36 -0700] "GET /index.html HTTP/1.0" 200 2326 "http://www.example.com/start.html" "Mozilla/4.08 [en] (Win98; I ;Nav)"
```

Common log format drops the referrer and user-agent fields. The vhost format
adds a virtual-host field before the client host and accepts both common records
(8 fields) and combined records (9 fields); a vhost combined record that omits
the user-agent is treated as `-`. Lines that do not parse are counted as invalid
and surfaced as HTML/report warnings.

## Keys

| Key | Action |
|---|---|
| `tab` / `t` / `]` / `right` | next panel |
| `[` / `left` | previous panel |
| `j` / `down` | next row |
| `k` / `up` | previous row |
| `next` / `pgdn` | page down |
| `prev` / `pgup` | page up |
| `g` / `home` | first row |
| `end` | last row |
| `s` | cycle sort: hits, visitors, bandwidth, label |
| `p` | pause or resume refresh |
| `h` / `?` | toggle help |
| `c` | clear the status message |
| `r` / `refresh` | refresh now |
| `q` / blank line | quit (a blank line is also end-of-input, so Ctrl-D exits) |

## Tests

```sh
rb test
```

The suite covers bounds helpers, timestamp and request parsing, quoted-field
tokenization, combined/common/vhost records, classifier output, grouping
helpers, every aggregation panel, panel sorting and paging, TUI state
transitions, text/JSON/HTML rendering, argument parsing, fixture loading, and
HTML file writing. Slice 2 adds incremental-vs-batch accumulator equivalence,
partial-line holdback, append-only tailing, truncation and rewrite rebuilds,
checkpoint round trips and resume, corruption/version/format rejection,
checkpoint error counters, keyed HMAC acceptance/rejection, stale-writer and
lock rejection, monotonic lifetime counters across rebuilds, transient log
disappearance/reappearance, Prometheus rendering and label escaping, CLI
option/format validation, metrics file writing, raw-backslash parser parity,
empty-line amplification bounds, timestamp/sanitizer hardening, and
symlink/regular-file identity checks.

## Redblue core limitations

The Redblue runtime does not expose a TCP listener, raw single-key input,
terminal-size ioctls, or a file-watch/tail API. As a result:

- The HTML "server" rewrites a dashboard file (or prints one snapshot to stdout)
  for an external static server; it does not bind a port itself.
- The TUI reads a line at a time and waits for Enter instead of reacting to a
  single keypress.
- The TUI uses a fixed page size instead of the current terminal height.
- The tailer re-reads the whole log file each refresh to discover new lines
  (no OS tail/inotify/offset-read API), but it only parses and aggregates the
  new complete lines, so repeated work is bounded by the file I/O.
- Checkpoint writes use an exclusive temp file plus atomic rename under a
  sidecar lock, but cannot call `fsync`/`chmod`, inspect mode bits, use
  no-follow opens or `renameat`; power-loss durability depends on the OS
  writeback policy, new files inherit the process umask without copying target
  permission bits, `/proc/self/fd` is required for descriptor identity checks,
  and a narrow path-based leaf-swap race remains around those checks.
- The CLI cannot return a non-zero process exit status, so failed runs print
  `Error: ...` and return an `{ok: no, message: ...}` result but still exit 0.

These limitations are recorded as `[BLOCKED_BY_CORE]` entries in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.
