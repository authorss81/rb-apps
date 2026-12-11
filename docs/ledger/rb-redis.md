# rb-redis ledger

## [BLOCKED_BY_CORE] REDIS-001 - Real TCP listener unavailable
- Impact: `--listen` / real socket bind-accept loop cannot be implemented as a true TCP server.
- Evidence: Redblue v0.8.0 runtime used by this app exposes no TCP bind/listen/accept API for server sockets.
- Current behavior: `listen()` / CLI `--listen` return a deterministic blocked-by-core error; the app provides a virtual listener table and event-driven service loop for deterministic multi-client simulation.
- Needed from core: TCP server socket API (bind/listen/accept/nonblocking read-write/close) or an equivalent runtime socket module.

## Notes
- No other core blockers found during Slice 2 hardening pass.
- Multibyte RESP bulk cursor advancement was hardened in app code (byte-size vs char-index handling) with regression tests.
- Slice 3 edge hardening added `SETEX`/`PSETEX`, absolute-deadline AOF rewriting for relative expiry writes, delayed-restart expiry tests, and mixed durable `COPY`/`RENAME`/`DEL` replay coverage. No new core blockers.
