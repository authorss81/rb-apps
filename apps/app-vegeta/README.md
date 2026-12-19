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

- Replay payloads are schema/type validated, size limited, and carry a SHA-256
  integrity digest (tamper-evident, not authenticated).
- URL/header/method inputs reject control characters and formula injection;
  CSV fields neutralize spreadsheet formula prefixes and strip NUL.
- Result files are written through a unique sibling temporary path and atomic
  rename; write failures propagate as exit code `1`.
- Scheduler slots are streamed rather than materialized, status counting is
  linear, latency sorting is `O(n log n)`, and helper loops/indices are bounded.
