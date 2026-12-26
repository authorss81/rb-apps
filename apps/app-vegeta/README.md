# app-vegeta

Constant-rate HTTP load-testing CLI with latency histograms and text, JSON,
CSV and binary result persistence/replay.

## Usage

```sh
rb test
rb run src/app-vegeta.rbl --url http://127.0.0.1:8080/echo --rate 50 --duration 1
rb run src/app-vegeta.rbl --replay results.bin --report json
```

Exit codes: `0` success, `1` live attack blocked/failed, `2` usage error,
`130` attack stopped early by `--stop-after` (Ctrl-C equivalent) with partial
results flushed.

Live arbitrary HTTP is `[BLOCKED_BY_CORE]` in Redblue; see
`docs/ledger/app-vegeta.md`. The deterministic local echo driver and injected
scripted drivers exercise the full attack/report pipeline.

## Hardening

- Replay payloads are strict format v1: exact required fields (extra fields are
  rejected), bounded result/plan/report schemas, validated headers/URLs, and an
  aggregate serialized-byte budget checked before serialization. Results may
  carry fractional latencies and full non-negative byte counters; missing or
  unsupported versions and missing integrity are rejected.
- Replay carries an explicit public UNKEYED SHA-256 corruption checksum
  (`sha256:<64 hex>`) over a canonicalized version/plan/results/report payload.
  It is NOT a MAC, NOT authentication, and NOT tamper-proof sealing; anyone can
  recompute the tag after editing a file (tests demonstrate re-signing). The
  comparison helper scans the bounded full length without branching on character
  equality, but makes no cryptographic constant-time claim. Schema validation
  runs before checksum verification, extra fields are rejected, and JSON key
  order does not change the canonical input. JSON decoding runs a structural
  pre-scan enforcing byte, nesting-depth, node and token caps (and rejecting
  unbalanced delimiters, unterminated strings and trailing commas) before
  handing input to the core parser.
- Reads validate path policy first (rejecting `..` traversal and special-tree
  aliases), reject non-regular/non-symlink targets, open a descriptor handle,
  pin its `/proc/self/fd/N` identity, verify resolved identity and byte size
  before and after reading from the descriptor path, and fail closed on growth
  or replacement. `files.read` itself still has no byte-limited chunked-read
  API, so a concurrent growth after the last size check can allocate before the
  post-read rejection; that residual is documented as `[BLOCKED_BY_CORE]`.
- URL parsing strictly validates authority, optional userinfo, bracketed IPv6
  literals, hostname labels (no leading/trailing dot or hyphen, 63-char labels,
  no ambiguous numeric/hex IPv4 hosts), percent-escape syntax across the URL,
  and non-empty 1..65535 ports, and rejects disallowed URL
  punctuation/backslashes consistently across authority/path/query/fragment.
  Result paths reject `..` segments and are lexically normalized for special
  tree checks (`/dev`, `/proc`, `/sys`) without dereferencing symlinks.
  URL/header/method inputs reject all C0/C1/DEL/ESC/control/Unicode-format
  code points and enforce byte-length caps (not just character counts). Text,
  report, CSV, status-key, and error output sanitizes controls before printing.
  CSV fields strip NUL/controls first, then neutralize spreadsheet formula
  prefixes on the final cleaned value (including leading-space/control forms).
- Result files use unpredictable UUID/time-seeded sibling names with exclusive
  creation (`files.create_exclusive`), reject symlink components/targets and
  non-regular destinations, verify staged bytes before and after atomic rename,
  retain an exclusive backup if restore fails and report its `backup_path`, and
  only unlink temporary or backup files that this write exclusively created.
  Empty/whitespace `--results`/`--replay` paths are rejected up front. Write
  failures and runner failures propagate as exit code `1`.
- Injected driver results are normalized through `make_result` before storage,
  bounding latencies/codes/counters, restricting methods to valid values, and
  sanitizing error text so hostile driver records cannot poison reports or
  persisted replay files. Malformed driver `error`/`code` fields (including
  `nil` or non-text values) fail closed: the sample gets an explicit non-empty
  error and `ok: no`, so a 2xx/3xx status with bad driver data can never be
  reported as a success. Replay schema validation requires `ok` to agree with
  the derived success classification. `plan_attack()` preserves raw
  method/URL/body/header inputs instead of silently coercing, truncating or
  filtering them; validation and execution reject malformed plans.
- Runner results omit per-sample URL/body duplication (the result schema is
  exactly `seq,timestamp_ms,latency_ms,code,error,bytes_out,bytes_in,method,ok`)
  and the runner enforces the same aggregate result-memory budget as replay
  validation. Schedule slots are streamed, status keys are restricted to
  validated numeric codes, status counting is linear, histogram buckets are
  capped at 256 with linear map-based counting, latency sorting is `O(n log n)`,
  and helper loops, integer parsers, totals, and byte counters are
  bounded/saturating.
- The scheduler paces slots against a never-decreasing elapsed clock in bounded
  sleep chunks (so intervals above one second are honored and high-rate
  low-interval runs stay close to target RPS), detects non-advancing clocks
  after a bounded stall count, clamps backwards wall-clock jumps so pacing never
  moves backwards, and fails closed on `time.sleep` errors instead of swallowing
  them. It precomputes request body byte accounting once per plan instead of
  per sample and reports measured elapsed duration and actual rate while keeping
  planned timestamps independent of driver latency. Timing tests use the
  deterministic `options.virtual_clock` seam (zero real sleeps) and assert exact
  slot timestamps/durations. Runner inputs (URL, body byte cap, header
  list/safety, method) are validated directly, not only in `main`. Worker
  counts are validated and bounded; true parallel in-process workers require a
  core concurrency API and are `[BLOCKED_BY_CORE]`.
