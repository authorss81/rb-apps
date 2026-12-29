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
- The frequency command validates a complete sidecar against the parsed source
  and consumes its entries when every frequency count matches; stale hashes,
  schema-valid mismatched counts and truncated columns outside their bounded
  descending query range fall back to a direct scan. Results expose the number
  of columns served from the sidecar as `index_hits` for deterministic tests.
  Truncated high-cardinality columns retain a bounded top-frequency table for
  descending `--limit` queries, while unlimited or ascending queries fall back
  to a direct scan.
- Output writes reject aliases against every input (including both join inputs
  and frequency's input plus index path); excluding all columns, join key
  ranges/multiple keys, extra join positionals, malformed quotes inside
  unquoted fields, non-regular/symlink inputs and deeply nested index JSON fail
  closed with typed errors. Column expansion, select/search/frequency output
  and regex work are bounded, and quantified search patterns must be anchored
  and free of nested/alternating quantifiers.

## [BLOCKED_BY_CORE]
- No memory-mapped file, seek or offset-read API exists. The sidecar index is a
  JSON document read fully into memory, depth-prechecked before parsing and
  validated with a SHA-256 source fingerprint instead of an OS mmap.
- No streaming/chunked file-read API exists. Commands validate regular-file
  metadata and size before reading; large-result loops are chunked internally,
  but the initial read itself is not streamed and a same-path swap between
  preflight and read is only caught by post-read revalidation (XSV-002).
- No `fsync`/directory-flush API exists, so atomic temp+rename writes protect
  against process crashes but not power loss durability (XSV-001).
- No regex compile handle or execution timeout exists; search uses pattern
  preflight, length/work budgets and rejects unsafe quantified constructs
  (XSV-003).
- No `stat`/mtime API is needed for freshness because content hashing is used,
  and input metadata revalidation covers kind/size/realpath.
- No process-exit/status API exists. The canonical entry uses a failing
  assertion to turn a failed command result into a non-zero process exit while
  the error text itself is printed to stderr.

## Verification
- `rb test` (in `apps/app-xsv`): 36 tests pass across the base, edge,
  hardening and adversarial suites.
- `ops-core/verify.sh app-xsv target-repo`: pass.
