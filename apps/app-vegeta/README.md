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

- Replay payloads are strict format v1: exact required fields, bounded integer
  result fields, positive bounded plan fields, validated headers/URLs, and an
  aggregate serialized-byte budget checked before serialization. Missing or
  unsupported versions and missing integrity are rejected.
- Replay integrity uses a keyed HMAC-SHA256 tag with constant-time comparison.
  The key is compile-time application material: this detects blind tampering
  and legacy unkeyed-checksum rewrites, but it is not a substitute for host
  secret storage or filesystem trust. Reads pre-stat and reject oversized or
  symlinked files and re-verify metadata after reading.
- URL/header/method inputs reject all C0/C1/DEL/ESC/control/Unicode-format
  code points and enforce byte-length caps (not just character counts). Text,
  report, CSV, status-key, and error output sanitizes controls before printing.
  CSV fields also neutralize spreadsheet formula prefixes and strip NUL.
- Result files use unpredictable UUID/time-seeded sibling names with exclusive
  creation (`files.create_exclusive`), reject symlink components/targets and
  non-regular destinations, verify staged bytes before and after atomic rename,
  and clean up on failure. Write failures propagate as exit code `1`.
- Runner results omit per-sample URL/body duplication, schedule slots are
  streamed, status keys are restricted to validated numeric codes, status
  counting is linear, latency sorting is `O(n log n)`, and helper loops,
  integer parsers, totals, and byte counters are bounded/saturating.
- The scheduler paces slots against the wall clock (bounded per-slot wait) and
  keeps planned timestamps independent of driver latency. Worker counts are
  validated and bounded; true parallel in-process workers require a core
  concurrency API and are `[BLOCKED_BY_CORE]`.
