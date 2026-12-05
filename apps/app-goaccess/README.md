# app-goaccess

`app-goaccess` is a pure-Redblue real-time web log analyzer with an interactive
terminal dashboard and a self-contained HTML dashboard. It parses Apache/Nginx
combined, common, and virtual-host access logs, aggregates the panels users
expect from GoAccess, and refreshes as the log grows.

The analyzer follows the proven GoAccess (MIT) panel model but is an original
Redblue implementation with no third-party dependencies and no network access.

## Features

- Apache/Nginx log parsing for the combined, common, and vhost combined formats.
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
- A `--serve` line stream that rewrites the HTML dashboard as log lines arrive.
- Deterministic unit and integration tests with an access-log fixture.

## Layout

```
apps/app-goaccess/
  README.md
  rb.toml
  redblue.manifest
  src/app-goaccess.rb                 entry point
  src/modules/goaccess_core.rb        parser, metrics, TUI, HTML and CLI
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
```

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
| `--out FILE` | HTML file refreshed by `--serve`. |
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
adds a virtual-host field before the client host. Lines that do not parse are
counted as invalid and surfaced as HTML/report warnings.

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
| `r` / `Enter` | refresh now |
| `q` | quit |

## Tests

```sh
rb test
```

The suite covers bounds helpers, timestamp and request parsing, quoted-field
tokenization, combined/common/vhost records, classifier output, grouping
helpers, every aggregation panel, panel sorting and paging, TUI state
transitions, text/JSON/HTML rendering, argument parsing, fixture loading, and
HTML file writing.

## Redblue core limitations

The Redblue runtime does not expose a TCP listener, raw single-key input,
terminal-size ioctls, or a file-watch/tail API. As a result:

- The HTML "server" rewrites a dashboard file (or prints one snapshot to stdout)
  for an external static server; it does not bind a port itself.
- The TUI reads a line at a time and waits for Enter instead of reacting to a
  single keypress.
- The TUI uses a fixed page size instead of the current terminal height.
- Real-time refresh re-reads the log file rather than using an OS tail/inotify
  stream.

These limitations are recorded as `[BLOCKED_BY_CORE]` entries in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.
