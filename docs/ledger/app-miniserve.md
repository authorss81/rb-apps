# app-miniserve findings ledger

This file records app-miniserve-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by this slice.

| ID | Status | Target | Summary |
|---|---|---|---|
| MS-001 | [BLOCKED_BY_CORE] | app-miniserve / core networking | Redblue exposes no TCP listener, socket accept loop, or network server API. The binary implements HTTP parsing and serialization over stdin/stdout and is intended to run behind a front proxy or supervisor that owns the socket. |
| MS-002 | [BLOCKED_BY_CORE] | app-miniserve / core TLS | No TLS server/termination API exists. app-miniserve validates PEM framing and base64, certificate DER structure, private-key parsing, certificate/key public-key matching, certificate validity dates, and min/max TLS version policy; it also parses ClientHello records for SNI/supported versions and emits HTTPS redirects. It cannot verify a certificate chain or complete a TLS handshake itself. |
| MS-003 | [BLOCKED_BY_CORE] | app-miniserve / stdlib files | No recursive directory creation API exists. Uploads require an existing destination directory, and the test fixtures create directories ahead of time. |
| MS-004 | [BLOCKED_BY_CORE] | app-miniserve / stdlib files | No fd-relative open, `lstat`, `readlink`, inode, `realpath`, or symlink-target API exists. Directory-listing and static resolution reject directory symlinks when the link is observable through path listings, but a final-component file symlink is indistinguishable from a regular file. `files.read` and static serving still follow such a link, `files.delete` removes the symlink itself while leaving its target intact, and staged upload rename replaces the link path rather than writing through it. A symlink swap between validation and use (TOCTOU) cannot be observed without descriptor-relative APIs. Tests document read-through and final-component target validation for file symlinks while directory-symlink static/upload/delete escapes are rejected; true descriptor-relative confinement requires new core filesystem APIs. |
| MS-005 | [BLOCKED_BY_CORE] | app-miniserve / stdlib files | No filesystem stat or file-size API exists. `file_size` therefore never falls back to an unbounded `files.read`; directory entries report size `-1`, and static responses enforce the 16 MiB cap after read. Listings still sort in one pass and skip size work above `listing_size_limit` (default 128), but exact pre-read sizes are unavailable without `files.size`/`files.stat`. |
| MS-006 | [BLOCKED_BY_CORE] | app-miniserve / CLI exit status | No process-exit/status API exists. The CLI prints descriptive `Error: ...` messages on stderr, so automation must inspect stderr to detect failure. |
| MS-007 | [BLOCKED_BY_CORE] | app-miniserve / core concurrency | No file locking, exclusive create, threads, async tasks, timers, select, or poll API exists. Concurrent uploads to the same path are last-writer-wins and stdin serving is synchronous. Pipelined stdin requests are capped by `max_requests` to bound work per drain, but wall-clock idle and per-request timeouts cannot be enforced between blocking `input()` calls. |
| MS-008 | [BLOCKED_BY_CORE] | app-miniserve / stdlib output | No newline-free stdout writer exists. The `--serve` adapter writes serialized responses with `console.log`, which appends one extra newline after each response body, so exact HTTP byte streams require a front proxy or supervisor to normalize the output. |
| MS-009 | [BLOCKED_BY_CORE] | app-miniserve / stdlib files | No `fsync`/`fdatasync` or explicit flush API exists. An upload reports `201` or `204` after `files.write`, but the write cannot be forced to stable storage before the response is sent, so power-loss durability depends on the operating system's writeback policy. |
| MS-010 | [BLOCKED_BY_CORE] | app-miniserve / core bytes | Redblue text and the files API are UTF-8-only and expose no binary-safe byte-string type. Byte ranges over non-UTF-8 assets, or ranges that split a multibyte character, are computed over decoded text and cannot be served byte-for-byte. |
| MS-011 | [BLOCKED_BY_CORE] | app-miniserve / stdlib files | No `fsync`/`fdatasync` or explicit flush API exists. Atomic uploads, config writes, journal repairs, and lock replacements use a unique sibling `.ms-tmp-*` file followed by `files.rename`, which recovers from process crashes, but no write can be forced to stable storage before success. Power-loss durability depends on the operating system writeback policy, and an interrupted rename can leave a `.ms-tmp-*` file that `--recover` removes later. |
| MS-012 | [BLOCKED_BY_CORE] | app-miniserve / core concurrency | No exclusive-create (`O_EXCL`), kernel file-locking, thread, async, select, or poll API exists. `--lock FILE` writes a checksummed PID/token record, probes `/proc/<pid>` for liveness, reclaims stale owners, and re-reads its token after the rename to detect the common race. Journal appends use a checksummed sidecar lock with stale recovery and reject held locks, but two processes can still pass the stale check and rename concurrently; a true atomic lock requires core `O_EXCL` or `flock`. |
| MS-013 | [BLOCKED_BY_CORE] | app-miniserve / stdlib crypto | No keyed MAC or HMAC API is exposed. Config files and journals carry an unkeyed SHA-256 checksum, so accidental corruption, truncation, and version mismatches are rejected; `--journal-verify`, `--journal-repair`, and `--journal-compact` re-check every record, but an attacker who can rewrite a state file can recompute the digest and forge a record that passes verification. |

## Slice 3 additions

Slice 3 adds production-hardening operations without new core blockers:

- A durable access journal with `json`, `common`, and `combined` formats,
  size-based rotation with numeric backups, bounded memory retention,
  missing-primary recovery from `FILE.1`, corrupt-line repair with a `.bak`,
  and access-log check/summary/rotate/repair CLI modes.
- Checksummed server-state snapshots with atomic writes, bounded counters,
  `.bak` rollback recovery, and check/repair CLI modes.
- A bounded cooperative scheduler that queues complete requests in FIFO order,
  enforces concurrency and queue limits, and retries only idempotent jobs with
  transient `500`/`502`/`503`/`504` responses.
- A deterministic circuit breaker with closed/open/half-open states and an
  injected clock, plus `process_request_recovering`, `serve_text_recovering`,
  and `serve_text_collect` recovery helpers.
- CLI introspection for effective defaults and breaker state.
- Deterministic resilience controls: a fractional-refill token-bucket limiter,
  a TTL/entry-capped idempotency replay cache, and a graceful-shutdown guard
  that bounds active work and reports drain completion. These use injected
  clocks and existing hashing/text/record/list APIs.

These features use existing text, record, list, JSON, hashing, time, random,
and file APIs. They do not remove any earlier feature or change the
`[BLOCKED_BY_CORE]` findings above; cooperative scheduling remains in-process
because MS-012 records the missing thread, async, select, and file-lock APIs.

The HTTP, upload, listing, range, conditional-request, response,
decoded-path safety, `OPTIONS`, `Expect`, connection-policy, and TLS
redirect-validation features are implemented with existing Redblue text,
record, list, JSON, hashing, and file APIs and do not require new core
features. Persistence, atomic rename, checksummed journals, config envelopes,
best-effort single-instance locks, and stale temporary-file recovery are also
implemented within the existing file, hashing, time, and random APIs; their
remaining durability and exclusivity limits are recorded above.

## Review hardening (app-fix-127)

The `app-fix-127` review findings are addressed as follows:

- `dedupe_fingerprint` now length-frames the method, target, and body before
  hashing, so exported callers cannot produce a collision with separator or
  control-bearing text. `app-miniserve_fix127_audit_test.rbl` locks in the
  framing with adversarial component pairs.
- The live-lock test in `app-miniserve_hardening_test.rbl` no longer contains a
  conditional assertion that could skip silently. It discovers a live PID from
  `/proc` and asserts the live-owner path unconditionally.
- Numeric module APIs (`MiniServeResilience`, `MiniServeState`, `MiniServeOps`,
  and `MiniServe.new_options`) reject non-finite and unsafe-magnitude values
  through `mres_finite`/`mres_number` and equivalent guards; adversarial tests
  cover `NaN`/`Infinity` strings and 2^53 overflow.
- `journal_load` caps the scan at `MSS_MAX_JOURNAL_SCAN_LINES` and reports
  truncation, and `journal_verify` now fails closed on a truncated tail or
  oversized scan. Forged (recomputed-but-untampered) checksums are rejected by
  the existing unkeyed checksum path; true tamper authentication remains
  `[BLOCKED_BY_CORE]` under MS-013.
- `parse_client_hello` rejects odd cipher-suite lengths and records a
  `strict_bounds` flag; the new `parse_client_hello_strict` fails closed on
  truncated extension data while preserving the lenient parser for existing
  callers. EC public keys shorter than P-256 are rejected by
  `msl_ec_point_strong`.
- Malformed percent escapes (`%`, `%2`, `%ZZ`) fail closed as invalid
  percent-encoding in both paths and queries, while the legacy `percent_decode`
  helper keeps its documented literal fallback for non-request callers.
- Internet-facing connection request limits are tracked across the whole
  `serve_lines`/`serve_stdio` lifecycle, independent of per-drain buffer state,
  so complete buffered requests cannot exceed `max_requests`.
- Uploads always stage into a unique sibling temp file and commit by rename;
  when a journal is configured the journal append runs before the staged file
  is renamed into place, and a journal failure discards the staged file and
  returns HTTP 500 without mutating existing content. DELETE journals before
  unlinking. Direct upload writes are therefore atomic even without
  `--atomic-uploads`.
- `journal_append` inserts a separator newline only when the existing journal
  lacks a trailing newline, `journal_repair` and `journal_compact` acquire the
  sidecar lock and recover stale locks, and both release on every return path.
- Stale-lock recovery and lock contention are covered by deterministic
  sidecar-lock tests; true O_EXCL/flock exclusivity remains MS-012.
- Response serialization strips `Transfer-Encoding` and collapses duplicate or
  invalid `Content-Length` headers so responses cannot emit duplicate framing.
- Multipart parsing requires line-anchored delimiters, validates boundary
  tokens, rejects invalid/folded part headers, missing closing boundaries, and
  trailing data, and keeps binary/embedded boundary-like text inside bodies.
- Strict ClientHello parsing rejects duplicate extensions, malformed/odd
  extension lengths, misaligned extension frames, and trailing record data
  while the lenient parser preserves best-effort compatibility and reports its
  bounds. Symlink read-through and TOCTOU limits are documented and tested
  without mutating fixture links.
- Journal failures still surface HTTP 500 without committing a journal record
  or upload mutation. The journal-first staging flow can still leave a journal
  record if the final rename fails and cannot fsync either file; full
  cross-file transactionality and durability remain best-effort because the
  stdlib exposes no fd-relative transaction or fsync API.

Final-component file symlink confinement and swap TOCTOU (MS-004), authenticated
MAC/keying (MS-013), and stable-storage durability (MS-009/MS-011) remain
`[BLOCKED_BY_CORE]`: they require `lstat`/`openat` or `realpath`, a keyed MAC
primitive, and `fsync`, respectively. No existing functionality was removed.

## Final review slice

- Multipart delimiter scanning uses a single-pass KMP scan over bytes, so
  near-miss delimiter bodies remain linear, and multipart framing/headers
  require strict CRLF line endings (LF-only or mixed line endings reject the
  request). HTTP request lines, headers, chunk framing, trailers, and multipart
  framing all enforce CRLF consistently; line-oriented `serve_lines` and
  `serve_stdio` feed CRLF framing.
- Static/upload confinement probes now fail closed: any ambiguous listing
  result, missing path metadata, or filesystem error treats the path as a
  directory link and denies traversal. Directory-link detection remains a
  heuristic because MS-004/MS-011 lack `lstat`/`readlink`/`openat`.
- `recover_temps` resolves and probes every component under the recovery root,
  refuses a symlinked root, records symlink/escape components as failures, and
  never descends through or deletes files outside the root. Corrupt and
  oversized lock files are bounded to 64 KiB before decoding and recover by
  atomic replacement rather than unbounded reads.
- Journal append bounds the existing-journal read and total journal size to
  `MSS_MAX_JOURNAL_BYTES`; lock/journal sidecar writes keep using unique sibling
  temp files and rename. True exclusive temp/lock creation (`O_EXCL`/`flock`),
  pre-read `stat`, and `fsync` remain `[BLOCKED_BY_CORE]` under MS-011/MS-012.
- Adversarial tests cover LF-only/mixed line endings end to end, multibyte
  body pipelining offsets, multipart near-miss scanning, corrupt/oversized lock
  recovery, and root-confined temp recovery rejecting symlink escapes.

## Second review hardening (app-fix-127)

- Transfer-Encoding parsing now rejects empty/whitespace-only comma list
  elements (`chunked,`, `,chunked`, `chunked, , chunked`), multiple
  Transfer-Encoding headers/tokens, and whitespace-only obs-fold lines in both
  the header block and chunk trailers.
- Upload `Location` headers are percent-escaped for PUT, POST, and multipart
  responses.
- Lock tokens are derived from two independent CSPRNG UUIDs, and temporary
  sibling filenames use CSPRNG UUID material instead of PID/time/`random()`.
- Uploads and deletes commit mutations and journal records transactionally with
  text snapshots restored if journaling fails; journal appends replace the file
  via a sibling temp + rename so a failed append cannot leave a partial record.
- Static serving rejects `/dev`, `/proc`, `/sys`, and `/run` special filesystem
  roots and re-checks confinement immediately before reading. Descriptor-based
  bounded reads and regular-file checks still require core `openat`/`stat`
  APIs (MS-004/MS-005).
- Raw binary payload handling remains constrained by the UTF-8-only text/files
  core (MS-010); `decode_chunked_bytes_limited` now exposes byte-preserving
  chunk decoding and includes `body_bytes` on chunk results so binary bytes are
  not lost during framing.
- Adversarial regressions cover strict TE list syntax, whitespace-only
  obs-fold, upload Location escaping, CSPRNG lock/temp uniqueness, journal
  rollback safety, special-file rejection, and byte-preserving chunk decoding.
