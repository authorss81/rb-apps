# app-wrk

`app-wrk` is a duration-bounded HTTP load generator for Redblue. It drives a
configurable number of worker threads and keep-alive connections against a
target URL, then reports throughput, transfer rate, error counts, and p50/p90/p99
latency percentiles.

## Usage

```sh
rb run src/app-wrk.rbl -t 4 -c 40 -d 30s https://example.com/
rb run src/app-wrk.rbl -t 2 -c 10 -d 500ms --latency http://127.0.0.1:8080/
rb run src/app-wrk.rbl -t 1 -c 1 -d 1s --json --dry-run https://example.com/
```

Options:

- `-t, --threads N` worker thread count (default 2).
- `-c, --connections N` keep-alive connection count (default 10).
- `-d, --duration TIME` run time in seconds, or with `ms`, `s`, `m`, or `h`
  suffixes (default 10s).
- `-H, --header "Name: value"` scripted request header, repeatable.
- `--timeout TIME` per-request timeout hint.
- `--method GET|POST`, `--body TEXT` request controls.
- `--latency` include histogram details, `--json` machine-readable output.
- `--dry-run` print the benchmark plan without sending requests.
- `-h, --help`, `-V, --version`.

Invalid `-t`, `-c`, `-d`, header, method, or URL values are rejected and the
CLI exits with a nonzero status.

## Architecture

- A duration-bounded scheduler advances each connection independently. Requests
  are only started inside the configured duration; the final latency sample is
  still recorded.
- Connection pools stay open across requests. Server-requested closes and
  transport failures trigger reconnects, and only reuse counts are attributed to
  keep-alive.
- Setup/connect failures are counted separately and excluded from latency
  samples. Non-2xx responses are valid HTTP responses, so they remain in the
  latency distribution and are also counted as errors.
- The latency histogram is an immutable append/merge structure, so disjoint
  histograms can be combined without locks. Exact p50/p90/p99 values come from
  the sorted sample set.
- Transports are injected. Deterministic scripted transports model setup
  failures, closes, non-2xx responses, byte counts, and request headers without
  touching the network.

## Redblue core limits

Redblue 0.16 exposes only `network.get`/`network.post`, which return the body and
hide status lines, response headers, raw sockets, and connection reuse. Live
mode therefore benchmarks with the available API and treats a returned body as a
200 response. Deterministic transports provide complete HTTP semantics for tests
and library callers. See `docs/ledger/app-wrk.md` for the recorded core blockers.
