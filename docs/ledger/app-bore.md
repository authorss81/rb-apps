# app-bore findings ledger

This file records app-bore-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by this slice.

| ID | Status | Target | Summary |
| --- | --- | --- | --- |
| BORE-001 | [BLOCKED_BY_CORE] | app-bore / stdlib network | Redblue v0.12 exposes no TCP listener, bind, accept, connect, read, or write API. app-bore cannot bind the public/control/accept ports or relay a real socket. Instead it implements the full bore wire protocol and relay state machines as text-in/text-out values, plus `BoreSim` for deterministic public -> relay -> local integration tests. | `tcp.listen`, `tcp.connect`, `socket.accept`, and socket read/write APIs are unavailable; callers feed received bytes to `BoreServer.feed_session`, `BoreServer.connection_feed`, `BoreClient.feed_control`, and `BoreClient.feed_accept`, then write the returned output bytes. |
| BORE-002 | [BLOCKED_BY_CORE] | app-bore / stdlib crypto and TLS | Redblue has SHA-256 and HMAC-SHA256 but no TLS handshake, certificate, or encrypted transport API. app-bore implements bore's optional HMAC-SHA256 challenge secret over plaintext streams and cannot provide bore's optional TLS-protected tunnel mode or transport encryption. | TLS `ClientHello`/`ServerHello`, certificate validation, and record encryption APIs are unavailable; app-bore authenticates secrets but sends protocol and relay bytes in plaintext. |
| BORE-003 | [BLOCKED_BY_CORE] | app-bore / runtime concurrency | Redblue has no socket event loop, async I/O, select/poll, or background worker API. app-bore cannot concurrently serve control streams, accept streams, and public connections; all progress is driven synchronously by caller-supplied bytes and explicit `tick(seconds)` calls. | Event-loop and timer APIs are unavailable; callers must invoke `feed_*`, `connection_*`, and `tick` in their own loop, and heartbeat/pending/handshake deadlines advance only through the injected clock. |

No additional core features were needed for the protocol parser, frame
limiter, HMAC challenge validation, deterministic UUID/port allocation, relay
buffers, pending/accepted connection state machines, scenario runner, or test
suite. They use existing Redblue text, list, record, JSON, math, and file APIs.
