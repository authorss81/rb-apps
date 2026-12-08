# app-stern core boundaries

This ledger records features that cannot be implemented with the current
Redblue core/stdlib without inventing unsafe workarounds. Only `[BLOCKED_BY_CORE]`
items belong here.

- [BLOCKED_BY_CORE] OS signal handling: Redblue exposes no SIGINT handler or
  cancellable blocking I/O. `Ctrl-C` cannot be intercepted to close live
  transports and force exit status 0 from an external signal. The app models
  the same state transition with `stern_cancel`, `stern_apply_key("ctrl-c")`
  and `--cancel-after`, all of which close every stream and set exit code 0.
- [BLOCKED_BY_CORE] Concurrent streams/threads: Redblue exposes no thread,
  spawn, async, task or channel API. Watch polls and container log fetches are a
  deterministic round-robin multiplexer over injectable transports rather than
  truly concurrent sockets.
- [BLOCKED_BY_CORE] Kubernetes watch/log streaming transport: Redblue exposes
  only `network.get`/`network.post` returning a complete body. It has no
  chunked-response, WebSocket, SPDY, custom-header or TLS-client API, so live
  authenticated clusters and long-lived streaming bodies cannot be consumed.
  The app builds the standard Kubernetes request paths and accepts an injected
  transport (including the memory transport used by the tests). Live use is
  limited to unauthenticated endpoints such as `kubectl proxy`.
- [BLOCKED_BY_CORE] Raw terminal key events and terminal sizing: Redblue has
  line-oriented `input()`/queued `tui.poll_key` rather than raw keypress
  delivery with terminal resize events. Interactive cancellation therefore uses
  modelled keys rather than a native raw-mode event loop.
