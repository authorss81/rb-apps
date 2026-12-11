# app-gron ledger

## Status
- JSON flattening and assignment-stream unflattening are implemented in pure
  Redblue under `apps/app-gron/src/`.
- Canonical entry: `src/app-gron.rbl`; implementation and helpers live in
  `src/modules/app_gron.rbl` with the app-root `modules/` symlink used by
  imports and tests.
- The parser keeps number tokens as source text, reports line/column positions,
  and produces no partial assignment stream on malformed JSON.
- Duplicate object keys warn and use the documented last-value-wins policy;
  `--strict-duplicates` makes them fatal.
- Unflatten rejects duplicate assignments, scalar/container conflicts, sparse or
  negative array indices (including sparse intermediate paths), malformed path
  syntax and trailing tokens. String values may contain semicolons and the final
  statement terminator is optional.
- CLI output is only written after a successful conversion, so malformed input
  never truncates or partially replaces an existing `--output` file.

## [BLOCKED_BY_CORE]
- No streaming file or standard-input API exists. The converter reads the input
  text with `files.read` / `/dev/stdin` and then streams its internal parse
  events and assignment emission; it cannot consume a producer incrementally.
- No process-exit/status API exists. `main` returns an `exit_code` record field,
  and the canonical entry turns a failed result into a failing assertion so the
  `rb run` wrapper exits nonzero. The error text is printed to stderr.
- No raw-byte file read exists. Input is decoded text before the scanner sees it,
  so byte-level malformed UTF-8 cannot be diagnosed separately from text errors.
- No memory-mapped or seekable file API exists. The whole input document is read
  into memory before parsing, even though the flatten walk itself is iterative.

## Verification
- `rb test` (in `apps/app-gron`): 21 tests pass.
- `ops-core/verify.sh app-gron target-repo`: pass.
