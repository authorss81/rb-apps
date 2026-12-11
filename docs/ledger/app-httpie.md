# app-httpie findings ledger

This file records app-httpie-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by this slice.

| ID | Status | Target | Summary | Missing API |
| --- | --- | --- | --- | --- |
| HTTPIE-001 | [BLOCKED_BY_CORE] | app-httpie / stdlib network | `network.get` and `network.post` return only a response body. They expose no status code, reason phrase, response headers, final URL, redirect metadata, TLS options, cancellation, or real timeout control. The live default transport therefore supports simple unauthenticated GET/POST bodies only, synthesizes `200 OK`, and cannot report real HTTP metadata; request framing, redirects, auth, multipart, and response parsing are exercised through injected transports. | `network.request({method, headers, body, timeout})` / `network.client` with response status, headers, and final URL are unavailable; only `network.get(url)` and `network.post(url, body)` exist. |
| HTTPIE-002 | [BLOCKED_BY_CORE] | app-httpie / CLI exit status | Redblue has no process-exit API. `run_with_transport` models HTTPie-style internal exit codes (`0` success, `1` transport/status failure, `2` usage error), but the `rb run` process wrapper cannot return them and always exits `0`; automation must inspect the returned result or the printed `Error:` line. | `exit(code)` / `process.exit(code)` are unavailable, and `main` cannot propagate a non-zero process status. |
| HTTPIE-003 | [BLOCKED_BY_CORE] | app-httpie / raw TCP and streaming sockets | No raw TCP connect/read/write or streaming HTTP socket API is exposed. The transport can build complete request wire bytes and parse complete response bytes, including chunked bodies, and exposes a `stream_transport(sender)` adapter, but it cannot open a live socket, send a request incrementally, or consume a response as it arrives. | `socket.connect(host, port)` / `socket.write` / `socket.read_chunk` / `network.open_stream` are unavailable. |
| HTTPIE-004 | [BLOCKED_BY_CORE] | app-httpie / timers and redirect metadata | No timer, cancellation, or deadline API exists, so `--timeout` is parsed, validated, and passed to injected transports as `timeout_ms`, but it cannot interrupt a live or scripted call. `network.get`/`network.post` also expose no redirect status or `Location` header, so live redirect following cannot be enforced; redirect behavior is deterministic only through injected responses. | `timer.after(ms)` / cancellable request deadlines and `network.response` metadata are unavailable. |
| HTTPIE-005 | [BLOCKED_BY_CORE] | app-httpie / stdlib network request options | The network API accepts no request headers, authentication, content type, or HTTP method beyond GET/POST. Basic and bearer auth, custom headers, PUT/DELETE/PATCH, and multipart uploads can be prepared and serialized, but live execution with those options is blocked; injected transports cover the complete behavior deterministically. | `network.request({method, headers, auth, body})` is unavailable; `network.get` and `network.post` take no option map. |

No additional core features were needed for the CLI parser, URL handling,
query/header/field DSL, JSON/form/multipart body construction, HTTP/1.1 request
serialization, response parsing, chunked decoding, redirect transformation, JSON
pretty-printing, color formatting, scripted transports, or the deterministic
tests.
