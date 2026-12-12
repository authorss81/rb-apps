# app-jq-lite ledger

## Status

- JSON scanning, filter lexing/parsing, evaluation and rendering are implemented
  in pure Redblue under `apps/app-jq-lite/src/`.
- Canonical entry: `src/app-jq-lite.rbl`. Implementation modules live in
  `src/modules/` with the app-root `modules/` symlink used by imports and tests.
- Supported filters include field access, array indexing, `.[]`, `select`,
  `map`, array construction and pipe chaining, plus comparisons, arithmetic,
  optional access, `first`/`last`/`nth`/`any`/`all` filter arguments and
  `map` over objects.
- Missing fields propagate `null`, out-of-range indexes return `null`, and
  iterating `null` yields no values instead of an error.
- Input may be NDJSON, concatenated JSON values or one pretty document. Each
  record is parsed and evaluated independently; malformed records are reported
  with their offending input while valid records around them still produce
  output. Failed scans resume at the next line boundary so a truncated string,
  array or object does not swallow later valid records.
- Output supports compact JSON, pretty JSON and raw strings (`-r`).
- Parse and evaluation failures return a nonzero `exit_code` and messages that
  include the offending input document and filter position.

## [BLOCKED_BY_CORE]

- No streaming file or standard-input API exists. The CLI reads the complete
  text with `files.read` / `/dev/stdin`, then scans and evaluates one document at
  a time. It does not retain all parsed documents in memory, but a producer that
  never closes its stream cannot be consumed incrementally.
- No process-exit/status API exists. `main` returns an `exit_code` field and the
  canonical entry turns a failed result into a failing assertion so `rb run`
  exits nonzero. Error text is written to stderr.
- No raw-byte file read exists. Input is decoded text before the scanner sees it,
  so malformed UTF-8 cannot be diagnosed separately from text errors through the
  CLI, although the copied core scanner can validate byte lists directly.
- No file-size or `stat` API exists, so the initial read is not bounded by core
  before allocation.

## Verification

- `rb test` (in `apps/app-jq-lite`): all tests pass.
- `ops-core/verify.sh app-jq-lite target-repo`: pass.
