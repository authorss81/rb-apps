# rb-redis ledger

## [BLOCKED_BY_CORE] REDIS-001 - Real TCP listener unavailable
- Impact: `--listen` / real socket bind-accept loop cannot be implemented as a true TCP server.
- Evidence: Redblue v0.8.0 runtime used by this app exposes no TCP bind/listen/accept API for server sockets.
- Current behavior: `listen()` / CLI `--listen` return a deterministic blocked-by-core error; the app provides a virtual listener table and event-driven service loop for deterministic multi-client simulation.
- Needed from core: TCP server socket API (bind/listen/accept/nonblocking read-write/close) or an equivalent runtime socket module.

## [BLOCKED_BY_CORE] REDIS-006 - Native keyed MAC / HMAC unavailable
- Impact: Snapshots cannot use a core-provided standard HMAC for keyed integrity.
- Evidence: `crypto.hmac_sha256` fails with `Unknown function 'bytes_hex'` in Redblue v0.8.0, and no other keyed MAC primitive is exposed.
- Current behavior: Unkeyed snapshots use SHA-256 as a corruption-only checksum with constant-time comparison. Setting `snapshot_key` / `--snapshot-key` writes `integrity: "hmac-sha256-v1"` with an `integrity_profile: "keyed-sha256-v1"` marker and verifies a pure-Redblue HMAC-SHA256 over the `rb-redis-snapshot-v1:` domain prefix plus the encoded body, rejecting missing, oversized, or mismatched keys.
- Needed from core: a working native HMAC-SHA256 or other keyed MAC API.

## Notes
- Slice 2 CLI durability hardening made `--aof` share the automatic AOF write
  filter: command, command-file, and event runs now log only successful
  keyspace mutations, normalize relative expiry to absolute deadlines, and
  honor `--appendonly no` as replay-only. Event replay continues after failing
  steps and reports each one. Added `rb-redis_slice2_cli_durability_test.rbl`.
- No other core blockers found during Slice 2 hardening pass.
- Multibyte RESP bulk cursor advancement was hardened in app code (byte-size vs char-index handling) with regression tests.
- Slice 3 edge hardening added `SETEX`/`PSETEX`, absolute-deadline AOF rewriting for relative expiry writes, delayed-restart expiry tests, and mixed durable `COPY`/`RENAME`/`DEL` replay coverage. No new core blockers.
- Slice 2 recovery edge coverage adds int64 boundary counters, conditional `EXPIRE` GT/LT/NX/XX deadline checks, malformed RESP and inline quoting, multibyte snapshot round trips, AOF repair prefix preservation, TTL-preserving string mutations, `COPY`/`RENAME`/glob edges, and CLI option validation. No new core blockers.
- Review hardening added AUTH/admin gating, safe relative persistence paths,
  configurable max value size, RESP error sanitization, bounded command and
  inline token budgets, byte-exact multibyte framing/ranges, exact int64
  arithmetic helpers, snapshot bounds/keyed integrity/deadline validation, and
  AOF failure rollback. Added `rb-redis_hardening_adversarial_test.rbl` and
  logged the missing native HMAC API as `REDIS-006`.
- Slice 3 final hardening made AOF verification report byte-exact valid
  prefixes for multibyte keys and values, so repair keeps every complete frame
  instead of truncating inside a multibyte payload. Whitespace-only tails are
  now treated as truncated frames. Expiry values that would overflow the int64
  millisecond deadline are rejected before mutating a key, and `COMMAND
  GETKEYS FLUSHALL` now reports a keyless command. Added
  `rb-redis_slice3_final_hardening_test.rbl`. No new core blockers.

## [BLOCKED_BY_CORE] REDIS-007 - Native symlink canonicalization unavailable
- Impact: Persistence paths cannot be canonicalized through `realpath`/`lstat`/`readlink`/`is_symlink`; a pre-existing symlink inside the base directory can still redirect I/O outside it between validation and the file operation.
- Evidence: Redblue v0.8.0 exposes no `files.realpath`, `files.lstat`, `files.readlink`, or `files.is_symlink` API.
- Current behavior: `path_is_safe` and `path_target_ok` enforce lexical safety plus `path.resolve` containment under `persistence_base`, reject components detected as symlinks with opportunistic `files.lstat`/`files.realpath`/`path.realpath` probes and parent-listing comparisons, and use temp-file rename writes. Rejections cover absolute paths, traversal, backslashes, control characters, empty segments, and detected symlink components before any read or write; a validation-to-write race remains.
- Needed from core: a canonical path/symlink inspection API with `O_NOFOLLOW`-style atomic open.

## [BLOCKED_BY_CORE] REDIS-008 - Pre-read stat and durable fsync unavailable
- Impact: Oversized persistence files can be fully read before `MAX_SNAPSHOT_BYTES`/`aof_byte_limit` can be enforced, and AOF appends cannot be flushed or locked before replying.
- Evidence: Redblue exposes no `files.stat`/`files.size`, `files.read_chunk`, `fsync`, or advisory file-lock API; `files.lstat` is opportunistically probed in try/catch when available.
- Current behavior: `read_file_capped` checks any numeric size returned by `files.lstat` before reading when available and always checks `byte_length` after reading; AOF writes use append/temp-rename and cap byte counts before writing or logging.
- Needed from core: pre-read file metadata/streaming reads and an fsync/lock primitive.

## [BLOCKED_BY_CORE] REDIS-009 - Arbitrary binary strings unavailable
- Impact: RESP2 bulk strings are byte-counted on the wire, but Redblue text values can only hold valid UTF-8. Keys and values containing arbitrary non-UTF-8 bytes cannot be stored losslessly.
- Evidence: Redblue v0.8.0 text literals and `bytes_text`/`bytes_from_text` require valid UTF-8; no first-class byte-string value type or binary-safe string primitive is exposed.
- Current behavior: `feed_client` validates the UTF-8 round trip and rejects non-UTF-8 input with an explicit error instead of throwing. Wire framing, `strlen`, ranges, and snapshot/AOF byte counts remain byte-exact for valid UTF-8 payloads. Full binary-safe key/value storage requires core support.
- Needed from core: a first-class byte-string value type (or opaque byte buffer) that can be stored, compared, returned, and serialized without UTF-8 decoding.

## Notes
- Review app-fix-126 hardening: snapshot decoding now branches strictly on the configured key before any MAC, validates the declared integrity mode before accepting a digest, and never accepts an unkeyed SHA-256 snapshot when a key is configured. Constant-time comparison rejects differing byte lengths (including NUL-padding aliases) and handles invalid or empty input types. Snapshot JSON passes a bounded structural guard (32-level depth limit, key-count cap, 64-byte key-name cap, `__proto__`/`constructor`/`prototype` denylist) before `json.parse`. `purge_expired` uses an `expires_min` minimum-deadline fast path with incremental lower-bound maintenance. `write_file_atomic` re-checks the target and temp path for symlinks before and after writing, and `feed_client` rejects invalid UTF-8 explicitly. README now labels `rb-redis` as an embeddable deterministic engine rather than a live TCP server. Added `rb-redis_app_fix_126_final_edge_cases_test.rbl`.

## Notes - review app-fix-126 minor hardening
- Whitespace-only `requirepass`/`auth_password`/`snapshot_key` values are now
  rejected by `configure_server`, `CONFIG SET`, and CLI option parsing instead
  of silently downgrading auth or snapshot integrity. `auth_configured` fails
  closed for any text password, and snapshot encode/decode reject whitespace
  keys explicitly.
- `constant_time_equal` hashes both inputs to fixed-size SHA-256 digests and
  compares exactly 32 digest bytes, so comparison loop timing is independent of
  input length while still rejecting empty, non-text, and NUL-padding inputs.
- Live command execution rejects null bulk arguments at dispatch (matching
  AOF/replay frame validation), `sanitize_error_text` caps output at
  `MAX_INLINE_LENGTH` including the truncation marker, `now_millis` clamps
  unsafe/fractional clocks to safe-integer bounds, `random_choice_with_nonce`
  is documented as deterministic non-cryptographic selection for RANDOMKEY and
  returns nothing instead of an unconditional first-entry fallback, and store
  byte caches are recomputed on delete / negative drift so capacity checks
  cannot be undercounted.
- `remove_quiet` now calls `files.delete` directly (the prior symlink branch was
  identical dead code). Post-write temporary-path symlink checks were added to
  atomic write/snapshot paths. Descriptor-relative `O_NOFOLLOW` persistence
  writes and elimination of the remaining validation-to-write race are still
  [BLOCKED_BY_CORE] under REDIS-007/REDIS-008; symlink-rejection tests covering
  write, snapshot save/load, AOF append/rewrite/verify/repair, and reads are in
  `rb-redis_app_fix_126_minor_hardening_test.rbl`.

## Notes - app-fix-126 review hardening
- Restored/untrusted server limits now require whole numbers within configured
  upper bounds (fractional and unsafe values fall back to defaults), and
  `service_once` validates injected clock values with the same whole-number
  bounds as `dispatch_event`.
- `CONFIG GET` now lists every supported parameter (`max-keys`,
  `max-store-bytes`, `max-queued`, `max-watched`, `max-aof-bytes`,
  `max-value-size`, `persistence-base`) without duplicate special cases, and
  `SET`/`GETEX`/`SETEX`/`PSETEX` accept full positive int64 expiry values using
  exact decimal deadline math.
- `snapshot_mac` now uses the canonical domain-separated HMAC prefix shared
  with `snapshot_mac_mode`. Atomic snapshot/AOF writes verify staged and renamed
  content by read-back; AOF appends capture the prior content and restore or
  remove it when append verification fails. True `fsync`/directory sync remains
  [BLOCKED_BY_CORE] under REDIS-008.
- `EXEC` snapshots and restores config, client/listener state, stats, clocks,
  counters, and AOF metadata on persistence failure, rejects filesystem
  side-effecting `SAVE`/`BGSAVE`/`BGREWRITEAOF` inside `MULTI`, and `aof_replay`
  rolls back zero-applied hard errors or shuts down a partially parsed state.
  Added `rb-redis_app_fix_126_review2_edge_test.rbl`.
