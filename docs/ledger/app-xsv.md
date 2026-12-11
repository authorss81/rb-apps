# app-xsv ledger

## Status
- Columnar CSV parsing, selection, slicing, search, inner/left/right joins,
  frequency tables and durable sidecar indexing are implemented in pure
  Redblue under `apps/app-xsv/src/`.
- Canonical entry: `src/app-xsv.rbl`; compatibility module copies remain for
  existing callers.
- Quoting is strict: quoted fields may contain delimiters, doubled quotes and
  newlines, while malformed quoting or column counts produce line-numbered
  diagnostics and a non-zero CLI exit.
- The frequency command consumes a complete index without re-parsing the CSV;
  stale hashes are ignored. Truncated high-cardinality columns retain a bounded
  top-frequency table for descending `--limit` queries, while unlimited or
  ascending queries fall back to a direct scan.

## [BLOCKED_BY_CORE]
- No memory-mapped file, seek or offset-read API exists. The sidecar index is a
  JSON document read fully into memory and validated with a SHA-256 source
  fingerprint instead of an OS mmap.
- No streaming/chunked file-read API exists. Unindexed commands read the input
  text into memory before scanning; large-result loops are chunked internally,
  but the initial read itself is not streamed.
- No `stat`/mtime or file-size API exists. Index freshness therefore compares a
  content hash of the source rather than metadata.
- No process-exit/status API exists. The canonical entry uses a failing
  assertion to turn a failed command result into a non-zero process exit while
  the error text itself is printed to stderr.

## Verification
- `rb test` (in `apps/app-xsv`): 17 tests pass.
- `ops-core/verify.sh app-xsv target-repo`: pass.
