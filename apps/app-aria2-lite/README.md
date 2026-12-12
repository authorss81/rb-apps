# app-aria2-lite

Multi-connection segmented downloader with resumable sidecar state, bounded
retry/backoff and a single-connection fallback.

## Architecture

- **Range planner** (`plan_ranges`) splits the total size into gap-free
  `{index, start, stop, length, offset}` segments using the requested worker
  count and a minimum segment size.
- **Transport contract** (`transport_local`, `transport_scripted`,
  `transport_function`) turns a request record into a response record. This
  keeps the scheduler pure and makes tests deterministic.
- **Worker pool** (`run_worker_pool`) assigns segments to `N` cooperative
  workers. Redblue has no threads, so workers are scheduled deterministically;
  the request/segment boundary is the same one a future threaded transport can
  use.
- **Retry policy** (`backoff_delay`, `perform_request`) retries transport
  errors and `408/425/429/500/502/503/504` with bounded exponential backoff.
  `Retry-After` is honored up to the configured maximum. Other HTTP errors fail
  immediately.
- **Resume journal** (`load_state`, `save_state`) is a versioned JSON sidecar
  updated atomically after every segment write. Each part file is rewritten
  atomically from its recorded offset, so a crash that leaves extra bytes is
  trimmed back to the last committed offset instead of corrupting the final
  file. Loaded state is structurally validated (contiguous indexes and byte
  ranges, integer offsets, no overlap/gap, no path-like indexes) before it is
  trusted. Completed segments also carry a SHA-256 digest; a resumed part whose
  bytes no longer match is discarded and refetched.
- **Assembler** (`assemble_output`) only creates the destination after every
  segment is complete. It verifies total length and an optional SHA-256 before
  renaming a temporary file into place. A failed run never truncates an
  existing output file.
- **Fallback** (`download_single`) is used when the probe returns `200` instead
  of `206`, when the server reports no range support, or when a later request
  returns the full representation. Redirects (`301/302/303/307/308`) and
  relative `Location` values—including root-relative, scheme-relative,
  query-only and fragment-only forms—are resolved before probing and fetching.
  Weak `ETag` values are not sent in `If-Range`; `Last-Modified` is used instead.
- **Request validation** rejects malformed URLs, empty output paths, a state
  path that aliases the output, and malformed expected digests before any
  transport request is made. Response `Content-Length` values that are absent
  or unusable fall back to the measured body size.
- **Failure reporting** includes the failed segment count, last failing segment
  index and last error message so callers can surface a precise final status.
  Corrupt state and stale plan changes also sweep old part files, preventing
  orphaned fragments from leaking into later runs.

## CLI

```sh
rb run src/app-aria2-lite.rbl URL -o FILE --source ORIGIN [options]
```

The deterministic `--source` transport serves ranges from a local origin file,
which exercises the complete planner/pool/resume/assembly path without a live
network. `--ignore-range` simulates a server that ignores `Range`.

Options:

```text
-o, --output FILE          output path (defaults to the URL basename)
-x, --connections N        range workers (default 4)
    --min-segment-size N   minimum bytes per segment (default 1)
    --state FILE           sidecar state path (default OUTPUT.aria2)
    --max-retries N        transient retry budget (default 5)
    --base-delay MS        initial backoff delay (default 100)
    --max-delay MS         maximum backoff delay (default 8000)
    --max-redirects N      redirect hop limit (default 8)
    --source FILE          local origin for the deterministic transport
    --expected-sha256 HEX  verify the assembled output digest
    --ignore-range         simulate no Range support
    --version              print version
    --help                 print help
```

## Library

`import AppAria2Lite` exposes `download(url, output, options)` where `options`
contains `transport`, `connections`, `min_segment_size`, `state_path`,
`max_retries`, `base_delay_ms`, `max_delay_ms`, `max_redirects`, `sleep`,
`clock`, and `expected_sha256`.

The result reports `ok`, `status`, `code`, `message`, `mode`
(`range`/`single`), `total`, `downloaded`, `percent`, segment counts, `attempts`,
`retries`, `delays`, `workers`, `state_path`, `resumed`, `failed_segments`,
`last_error`, and `last_failed_index`. A failed ranged run keeps its sidecar and
part files so a later call with the same URL and output resumes from the
persisted per-segment offsets.

## Tests

```sh
rb test tests/app-aria2-lite_test.rbl
```

The suite covers URL/redirect parsing, HTTP response and `Content-Range`
parsing, planner boundaries, ordered reassembly with four workers, no-range
fallback, transient retry/backoff, permanent failure reporting, non-retryable
errors, interrupted-download resume, partial-write trimming, checksum
protection, corrupt-state recovery, redirects, empty files, structural sidecar
validation, per-segment digest recovery, inconsistent `Content-Range` rejection,
missing-range-header rejection, `Retry-After` clamping, strong/weak `If-Range`
selection, URL/port/fragment hardening, request-validation guards, orphan part
cleanup, later-request fallback, failure-detail reporting, stale-`ETag` resume
discarding, and CLI option parsing.

## Core limitation

Redblue v0.16.1 has no live TCP/HTTP client, thread pool, or process-spawn API.
The downloader therefore ships a complete transport-agnostic engine plus a
deterministic local/scripted transport. See
`docs/ledger/app-aria2-lite.md` for the tracked `[BLOCKED_BY_CORE]` gaps.
