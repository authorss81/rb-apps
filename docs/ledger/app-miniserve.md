# app-miniserve findings ledger

This file records app-miniserve-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index; its
app-miniserve rows (MS-011 through MS-014) are kept in sync with this ledger.

| ID | Status | Target | Summary |
|---|---|---|---|
| MS-001 | [BLOCKED_BY_CORE] | app-miniserve / core networking | Redblue exposes no TCP listener, socket accept loop, or network server API. The binary implements HTTP parsing and serialization over stdin/stdout and is intended to run behind a front proxy or supervisor that owns the socket. |
| MS-002 | [BLOCKED_BY_CORE] | app-miniserve / core TLS | No TLS server/termination API exists. app-miniserve validates PEM framing and base64, certificate DER structure, RSA certificate signatures (PKCS#1 v1.5 with SHA-256/384/512), private-key parsing, certificate/key public-key matching, certificate validity dates, and min/max TLS version policy; it also parses ClientHello records for SNI/supported versions and emits HTTPS redirects. EC certificate signature verification and full issuer-chain/hostname validation still require a real crypto/TLS backend, and the app cannot complete a TLS handshake itself. |
| MS-003 | [BLOCKED_BY_CORE] | app-miniserve / stdlib files | No recursive directory creation API exists. Uploads require an existing destination directory, and the test fixtures create directories ahead of time. |
| MS-004 | [BLOCKED_BY_CORE] | app-miniserve / stdlib files | Core exposes `path.lstat` (kind/size/is_symlink) and `path.realpath`, but no fd-relative `openat`/`O_NOFOLLOW`, `readlink`, or inode-identity API. Static resolution, listings, uploads, deletes, journal/lock paths, and temp recovery now walk components with fail-closed `path.lstat` checks and reject symlinks (including final-component file symlinks), special files, and missing intermediates instead of trusting listing heuristics. Residual: a component can still be swapped after lstat validation and before `files.read`/`files.rename`/`files.delete` (TOCTOU), because path operations cannot be pinned to an open directory descriptor. |
| MS-005 | [BLOCKED_BY_CORE] | app-miniserve / stdlib files | Core exposes metadata through `path.lstat` (`kind`/`size`/`is_symlink`) but no `files.stat`/`files.size` or streaming/chunked `files.read_chunk` API. `file_size`, listings, and bounded state/log readers use `path.lstat` metadata and re-check decoded byte length after reading; `file_size` reports `-1` when metadata is unavailable, and directory listings skip size work above `listing_size_limit` (default 128). Residual: `files.read` still allocates the whole file, so a file that grows or is swapped after the lstat precheck can exceed the intended cap before post-read rejection; bounded streaming reads require new core chunked-read APIs. |
| MS-006 | [BLOCKED_BY_CORE] | app-miniserve / CLI exit status | No process-exit/status API exists. The CLI prints descriptive `Error: ...` messages on stderr, so automation must inspect stderr to detect failure. |
| MS-007 | [BLOCKED_BY_CORE] | app-miniserve / core concurrency | Core provides atomic exclusive file creation (`files.create_exclusive`/`files.try_lock`), but no threads, async tasks, timers, select, poll, or cancellation API exists. Stdin request serving is synchronous and pipelined work is bounded by `max_requests` and `MS_MAX_PIPELINE_OUTPUT_BYTES`, but wall-clock idle and per-request timeouts cannot be enforced while blocked reading stdin. Concurrent uploads to the same path use exclusive sibling staging and atomic rename with last-writer-wins semantics; advisory cross-process locking remains unavailable. |
| MS-009 | [BLOCKED_BY_CORE] | app-miniserve / stdlib files | No `fsync`/`fdatasync` or explicit flush API exists. An upload stages bytes in a unique sibling temp via `files.create_exclusive` and commits with `files.rename` before reporting `201` or `204`, but that file write/rename cannot be forced to stable storage before the response is sent, so power-loss durability depends on the operating system's writeback policy. |
| MS-010 | [BLOCKED_BY_CORE] | app-miniserve / core bytes | Redblue text and the files API are UTF-8-only and expose no binary-safe byte-string type; `bytes_write` can emit raw bytes, but there is no raw-byte read/stdin/request-body API (`files.read` rejects invalid UTF-8 and `bytes_text` refuses invalid sequences). Static/range/multipart paths compute offsets over UTF-8 bytes; invalid UTF-8 bodies/files fail closed and ranges that would split a multibyte code point are rejected rather than silently corrupted. Serving arbitrary binary assets or round-tripping PNG/ZIP bytes through PUT/multipart still requires core raw-byte file/input APIs. |
| MS-011 | [BLOCKED_BY_CORE] | app-miniserve / stdlib files | No `fsync`/`fdatasync` or explicit flush API exists. Atomic uploads, config writes, journal repairs, and lock replacements stage through a unique sibling `.ms-tmp-*` file created with `files.create_exclusive` and then commit with `files.rename`; process crashes leave the old or new complete file and stray temps are removed by `--recover`. Residual: no write, rename, or directory update can be forced to stable storage before success, so power-loss durability depends on the operating system writeback policy, and an interrupted rename can still leave a `.ms-tmp-*` file for later recovery. |
| MS-012 | [BLOCKED_BY_CORE] | app-miniserve / core concurrency | Core provides atomic exclusive create (`files.create_exclusive`/`files.try_lock`), but no kernel advisory lock (`flock`), atomic owner-checked unlock, descriptor-relative `openat`/no-follow, thread, async, select, or poll API. Lock sidecars are checksummed PID/token records created atomically with `files.create_exclusive`, re-read to verify token ownership, replaced through exclusive temp+rename, and validated with `path.lstat`; journal appends use the shared sidecar lock, bounded tail inspection, direct `files.append`, and atomic rollback/restore on failure. Residual: stale-lock reclamation still has a check-delete-recreate window because owner-checked unlink/CAS and `flock` are unavailable. |
| MS-013 | [BLOCKED_BY_CORE] | app-miniserve / stdlib crypto | No keyed MAC or HMAC API is exposed. Config files and journals carry an unkeyed SHA-256 checksum, so accidental corruption, truncation, and version mismatches are rejected; `--journal-verify`, `--journal-repair`, and `--journal-compact` re-check every record, and `msl_bytes_equal` validates byte elements and caps comparisons at 1 MiB with constant-time accumulation, but an attacker who can rewrite a state file can recompute the digest and forge a record that passes verification. |
| MS-014 | [BLOCKED_BY_CORE] | app-miniserve / stdlib crypto | No elliptic-curve scalar-multiplication API exists, so the relationship between an EC private scalar and its embedded public point cannot be recomputed and ECDSA certificate signatures can only be checked structurally (DER sequence, integer tags, curve/OID match). Private-key parsing enforces scalar width, non-zero, scalar < curve order, public point on the named curve, and certificate/key point equality; a valid but mismatching EC scalar, or a forged ECDSA signature with well-formed r/s, cannot be detected offline without EC point multiplication. RSA certificate signatures are verified with the app's own modular exponentiation. |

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
because MS-012 records the missing thread, async, select, and advisory-lock
APIs.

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
  sidecar-lock tests; atomic exclusive creation is now available through
  `files.create_exclusive`, while advisory `flock` and race-free stale-lock
  reclamation remain MS-012.
- Response serialization ignores caller `Transfer-Encoding` and
  `Content-Length` values and recomputes a single framing length from the
  emitted body bytes (or validated internal HEAD length metadata).
- Multipart parsing requires line-anchored delimiters, validates boundary
  tokens, rejects invalid/folded part headers, missing closing boundaries, and
  trailing data, and keeps binary/embedded boundary-like text inside bodies.
- Strict ClientHello parsing rejects duplicate extensions, malformed/odd
  extension lengths, misaligned extension frames, and trailing record data
  while the lenient parser preserves best-effort compatibility and reports its
  bounds. Symlink escapes (including final-component file symlinks) are
  rejected with `path.lstat`, and residual validation-to-use TOCTOU limits are
  documented and tested without mutating fixture links.
- Journal failures still surface HTTP 500 without committing a journal record
  or upload mutation. The journal-first staging flow can still leave a journal
  record if the final rename fails and cannot fsync either file; full
  cross-file transactionality and durability remain best-effort because the
  stdlib exposes no fd-relative transaction or fsync API.

Final-component file symlinks are now rejected with fail-closed `path.lstat`
component checks; the validation-to-use swap TOCTOU (MS-004), authenticated
MAC/keying (MS-013), and stable-storage durability (MS-009/MS-011) remain
`[BLOCKED_BY_CORE]`: they require descriptor-relative no-follow opens, a keyed
MAC primitive, and `fsync`, respectively. No existing functionality was
removed.

## Final review slice

- Multipart delimiter scanning uses a single-pass KMP scan over bytes, so
  near-miss delimiter bodies remain linear, and multipart framing/headers
  require strict CRLF line endings (LF-only or mixed line endings reject the
  request). HTTP request lines, headers, chunk framing, trailers, and multipart
  framing all enforce CRLF consistently; line-oriented `serve_lines` and
  `serve_stdio` feed CRLF framing.
- Static/upload confinement checks now walk components with fail-closed
  `path.lstat` and reject symlinks (including final-component file symlinks),
  special files, and missing intermediates; ambiguous metadata or filesystem
  errors deny access. Descriptor-relative no-follow opens remain unavailable
  (MS-004), so validation-to-use swap races remain possible.
- `recover_temps` resolves and probes every component under the recovery root,
  refuses a symlinked root, records symlink/escape components as failures, and
  never descends through or deletes files outside the root. Corrupt and
  oversized lock files are bounded to 64 KiB before decoding and recover by
  atomic replacement rather than unbounded reads.
- Journal append bounds the existing-journal read and total journal size to
  `MSS_MAX_JOURNAL_BYTES`; lock/journal sidecar writes use unique sibling temp
  files and rename. Atomic exclusive temp/lock creation is provided by
  `files.create_exclusive`; metadata prechecks use `path.lstat`, while kernel
  `flock`, chunked pre-read streaming, and `fsync` remain `[BLOCKED_BY_CORE]`
  under MS-011/MS-012/MS-005.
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
  roots, uses `path.lstat` component checks to reject symlinks and non-regular
  files, and re-checks confinement immediately before reading. Descriptor-based
  bounded no-follow reads still require core `openat`/chunked-read APIs
  (MS-004/MS-005).
- Raw binary payload handling remains constrained by the UTF-8-only text/files
  core (MS-010); `decode_chunked_bytes_limited` now exposes byte-preserving
  chunk decoding and includes `body_bytes` on chunk results so binary bytes are
  not lost during framing.
- Adversarial regressions cover strict TE list syntax, whitespace-only
  obs-fold, upload Location escaping, CSPRNG lock/temp uniqueness, journal
  rollback safety, special-file rejection, and byte-preserving chunk decoding.

## Third review hardening (app-fix-127)

- Common/combined access logs sanitize the unquoted remote field by replacing
  spaces and `[`/`]` with `_`, preventing attacker-controlled remote strings
  from forging extra fields or breaking log verification.
- `is_temp_name` now recognizes both legacy numeric suffixes and the CSPRNG
  UUID hex names produced by `unique_temp_path`, so real staged temp files
  round-trip through `recover_temps`.
- `mss_read_bounded` and `mops_read`/`mops_read_bounded` check `path.lstat`
  metadata before reading and re-check decoded byte length, and journal
  load/verify/repair/compact plus access-log load/verify/repair share capped
  scan budgets so blank-line floods report `truncated` instead of scanning
  unbounded lines.
- Upload multipart and direct target validation reject Windows/macOS reserved
  device names and trailing dots/spaces.
- DER parsing rejects non-minimal long-form lengths and non-minimal integer
  encodings, validates nested canonical TLVs, and RSA/EC parsing rejects
  negative or non-minimal positive integers.
- Deterministic regressions cover remote-field injection, actual temp-name
  recovery, live-lock contention, huge-file rejection, blank-line journal
  floods, reserved upload names, symlink-directory static confinement, and
  negative/non-minimal DER.
- Atomic exclusive creation is available via `files.create_exclusive`; kernel
  `flock`, descriptor-relative symlink-swap prevention, and pre-read streaming
  remain `[BLOCKED_BY_CORE]` under MS-004/MS-012/MS-005.

## Final review hardening (app-fix-127)

- Journal appends use atomic exclusive lock creation and direct `files.append`
  with bounded tail inspection, avoiding whole-file rewrites and token-check
  races; repair and compact fail closed without rewriting when a scan cap is
  reached.
- Access-log rotation derives current size from `path.lstat` instead of reading
  the whole log, and common/combined/JSON log fields sanitize C0/C1 controls,
  Unicode line separators, and bidi controls before emission.
- HTTP request and chunked decoder limits reject non-finite or unsafe numeric
  values across bounded, limited, and public entry points.
- Strict TLS ClientHello parsing tracks duplicate extensions in constant time
  per extension and rejects invalid UTF-8, NUL, and empty SNI values.
- `serve_stdio` reads raw stdin bytes via `files.read("/dev/stdin")` and writes
  exact serialized response bytes with `print` (no trailing newline), preserving
  CRLF framing and failing closed on invalid UTF-8; pipelined text and line
  response output is capped at `MS_MAX_PIPELINE_OUTPUT_BYTES`.
- Exported directory listing enforces hidden-path policy, root confinement, and
  omits symlink entries; PUT/POST upload targets validate every decoded segment
  against strict filename rules and hidden policy.
- Bounded state/log reads check `path.lstat` metadata before reading, and the
  shared out-of-scope ledger preserves both existing entries and MS-013/MS-014
  without merge markers.
- Deterministic regressions cover all ten review findings in
  `tests/app-miniserve_third_review_test.rbl`.

`MS-008` is resolved: Redblue exposes `print(text)`, which writes exact text
bytes without appending a newline. `serve_stdio` uses `print` so raw HTTP
responses preserve their exact framing; no newline-normalizing proxy is
required.

## Final hardening completion (app-fix-127)

- Static, listing, upload, delete, access-log, journal, lock, and temp-recovery
  paths now use per-component fail-closed `path.lstat` checks; final-component
  file symlinks, directory symlinks, special files, and missing intermediates
  are rejected, and multi-byte UTF-8 or binary bodies are rejected fail-closed.
- The response serializer ignores caller `Content-Length` and
  `Transfer-Encoding`, recomputes framing from the emitted body for GET, range,
  and error responses, measures non-empty HEAD bodies, and accepts only
  validated internal integer `head_length` metadata for bodyless HEAD/304
  responses.
- Single and multipart ranges reject slices that split UTF-8 code points;
  multipart parsing uses byte-exact slicing and a linear-time KMP scan over raw
  bytes, rejecting invalid UTF-8/control-token smuggling while preserving valid
  UTF-8 bodies.
- Upload staging and atomic writes use `files.create_exclusive` and lstat
  commit checks; journal batch append supports a deterministic fault-injection
  hook, restores pre-append contents or removes a torn new file after partial
  or post-write failures, and releases its sidecar lock on every path.
- `msl_bytes_equal` validates finite integer 0..255 elements, rejects malformed
  or oversized inputs, and caps constant-time comparison at 1 MiB. Pipeline
  draining offsets buffered requests without rescanning copies, and raw
  `serve_stdio` output is byte-exact.
- Adversarial regressions live in
  `tests/app-miniserve_fix127_final_adversarial_test.rbl` and the earlier
  `app-fix-127` review suites. Residual limitations are tracked above:
  descriptor-relative no-follow opens (MS-004), chunked streaming reads
  (MS-005), advisory locks/race-free stale-lock reclamation (MS-012), binary
  byte-string assets (MS-010), and `fsync` durability (MS-009/MS-011).

## Adversarial review round 2 (app-fix-127)

- Request-line parsing now enforces RFC 9112 single-SP framing strictly:
  tabs, leading whitespace, repeated spaces, trailing whitespace, and
  non-origin/absolute targets are rejected, methods are not case-normalized,
  and `#fragment` is rejected in origin-form targets (legacy absolute-form
  fragment stripping retained for compatibility).
- HTTP/1.1 `Host` (and any supplied HTTP/1.0 `Host`) is validated with a
  strict authority grammar: exactly one header, no commas, whitespace,
  userinfo, slashes, or control characters, bracketed IPv6 support, and
  numeric ports in 0..65535 with no empty port. `tls.host_is_safe` reuses the
  same validator.
- TLS configuration verifies RSA certificate signatures against the embedded
  public key (EMSA-PKCS1-v1_5 SHA-256/SHA-384/SHA-512) using modular
  exponentiation and the certificate's actual public exponent; tampered
  signatures and the `invalid-signature-cert.pem` fixture are rejected.
  EC certificate signatures remain structurally checked only because EC
  scalar multiplication is unavailable in core (MS-014); chain, issuer, SAN,
  and hostname validation remain unavailable without a TLS backend (MS-002).
- HTTPS redirects keep requiring a non-blank canonical `public_host`; unset or
  blank `public_host` fails closed with `400` and no `Location` header rather
  than reflecting an attacker-controlled `Host`.
- New binary fixtures (`tests/fixtures/binary/sample.png`,
  `tests/fixtures/binary/sample.zip`) and the multibyte range fixture
  (`tests/fixtures/multibyte/cafe.txt`) lock in the core limitation: binary
  static serves return a clean 500, invalid-UTF-8 PUT/multipart bodies fail
  closed, and split-code-point ranges fall back to the full 200 body rather
  than emitting a corrupt 206 (MS-010).
- Regression coverage lives in
  `tests/app-miniserve_review_round2_test.rbl`.
