# rb-redis ledger

## [BLOCKED_BY_CORE] REDIS-001 - Real TCP listener unavailable
- Impact: `--listen` / real socket bind-accept loop cannot be implemented as a true TCP server.
- Evidence: Redblue v0.8.0 runtime used by this app exposes no TCP bind/listen/accept API for server sockets.
- Current behavior: `listen()` / CLI `--listen` return a deterministic blocked-by-core error; the app provides a virtual listener table and event-driven service loop for deterministic multi-client simulation.
- Needed from core: TCP server socket API (bind/listen/accept/nonblocking read-write/close) or an equivalent runtime socket module.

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
- Slice 3 final hardening made AOF verification report byte-exact valid
  prefixes for multibyte keys and values, so repair keeps every complete frame
  instead of truncating inside a multibyte payload. Whitespace-only tails are
  now treated as truncated frames. Expiry values that would overflow the int64
  millisecond deadline are rejected before mutating a key, and `COMMAND
  GETKEYS FLUSHALL` now reports a keyless command. Added
  `rb-redis_slice3_final_hardening_test.rbl`. No new core blockers.
