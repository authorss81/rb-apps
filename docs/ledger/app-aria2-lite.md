# app-aria2-lite core findings

- `[BLOCKED_BY_CORE]` No live TCP/HTTP client, socket connect, TLS, or DNS API is
  available. The downloader exposes a transport contract and ships deterministic
  local-file and scripted transports; a future socket adapter can supply the
  same request/response records without changing the planner, worker pool,
  retry logic, state journal, or assembler.
- `[BLOCKED_BY_CORE]` No thread, async I/O, or process-spawn API is available.
  The `N`-worker pool is cooperative and deterministic; it assigns segments to
  worker ids and performs the same per-segment request/offset bookkeeping that
  real concurrent workers would use.
- `[BLOCKED_BY_CORE]` No file truncate or random-access file API is available.
  Resume writes each part by atomically replacing it with the committed prefix
  plus new bytes, and reconciliation trims part files whose physical size is
  larger than the persisted segment offset. This avoids output corruption but
  rewrites part files instead of performing an in-place append.
