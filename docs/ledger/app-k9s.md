# app-k9s findings ledger

This file records app-k9s-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by this slice.

| ID | Status | Target | Summary |
| --- | --- | --- | --- |
| K9S-001 | [BLOCKED_BY_CORE] | app-k9s / stdlib network | The network API exposes no request headers, bearer-token, basic-auth, client-certificate, certificate-authority, or TLS-skip options. app-k9s parses and preserves authenticated kubeconfigs (including multi-file merge, token files, and certificate data), but live cluster requests still ignore those credentials. Authenticated live mode is limited to unauthenticated proxies or endpoints. | `network.get(url)` accepts no header or TLS argument; `network.request({headers: ..., insecure: ...})` is unavailable. |
| K9S-002 | [BLOCKED_BY_CORE] | app-k9s / stdlib network | No WebSocket or SPDY client API is exposed. app-k9s builds a valid Kubernetes exec request (quoted command arguments, URL query parameters, and `Sec-WebSocket-Protocol` header), replays recorded exec transcripts, and models input/output/exit state, but it cannot open the upgrade connection or attach a live interactive shell. | `network.get` and `network.post` are request/response only; `network.websocket(url, headers)` / `socket.upgrade(request)` are unavailable, so `--exec` prints the request and only `--replay FILE` advances a session. |
| K9S-003 | [BLOCKED_BY_CORE] | app-k9s / core stdin | Redblue exposes line-oriented `input()` but no raw or single-key terminal event API. The Kubernetes TUI must read a command line and wait for Enter instead of reacting to individual keypresses, so navigation, filtering, level presets, and follow-mode toggles require a newline after each command. | `set key to input()` then compare the whole line; no `console.read_key` equivalent exists. |
| K9S-004 | [BLOCKED_BY_CORE] | app-k9s / stdlib terminal | No terminal-size, ioctl, or resize-signal API is available, so app-k9s uses a fixed page size and cannot reflow the pod, metrics, logs, and exec views to the current window height or width. | `terminal.size()` / `terminal.columns()` are unavailable; the TUI hard-codes `DEFAULT_PAGE_SIZE`. |
| K9S-005 | [BLOCKED_BY_CORE] | app-k9s / CLI exit status | Redblue exposes no process-exit or status-code API. app-k9s validates flags, clamps numeric limits, and prints descriptive `Error: ...` diagnostics for missing kubeconfigs, bad contexts, unreadable snapshots, and invalid exec requests, but it cannot return a non-zero process exit code. | `exit(code)` / `process.exit(code)` are unavailable; `main` prints an error yet the process still exits 0. |
| K9S-006 | [BLOCKED_BY_CORE] | app-k9s / stdlib network | `network.get` returns only the response body, with no status code, status text, response headers, or final URL. app-k9s follows Kubernetes pod-list `continue` tokens through query parameters and bounds pagination, but it cannot inspect `Retry-After`, distinguish 401/403/404 failures by status, or report rate-limit metadata. | `network.get(url)` returns text only; response status, headers, and `network.request` metadata are unavailable. |
| K9S-007 | [BLOCKED_BY_CORE] | app-k9s / stdlib files | The files API reads UTF-8 text only. Snapshot pod, metrics, and log files must be valid UTF-8 JSON/text; binary container logs or non-UTF-8 log bytes cannot be parsed or displayed exactly. | `files.read(path)` returns text and `bytes.from_text` / `bytes.text` round-trip through UTF-8; `bytes.read(path)` is unavailable. |

No additional core features were needed for kubeconfig merging, flow-map
parsing, token-file loading, pod/init-container parsing, quantity math, CRLF log
normalization, level presets, quoted command tokenization, container selection,
view state, rendering, pagination planning, or the deterministic tests. They use
existing Redblue record, list, text, JSON, regex, math, time, and file APIs.
