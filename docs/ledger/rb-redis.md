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
