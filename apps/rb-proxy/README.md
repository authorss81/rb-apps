# rb-proxy

`rb-proxy` is a pure-Redblue HTTP reverse proxy with round-robin upstream
selection, round-robin health checks, and a WebSocket upgrade tunnel. Redblue
exposes an HTTP client but no TCP listener, so the proxy is modelled as a
deterministic state machine over text and byte lists: parse a request, select a
healthy upstream, rewrite the forwarded request, and relay WebSocket frames
without a network or a timer.

## Features

- HTTP/1.1 request parser for the request line, headers, query string, and
  body.
- `Content-Length` and `Transfer-Encoding: chunked` bodies.
- Header helpers that are case-insensitive and token-aware.
- URL parsing with scheme, host, port, user info, and base path.
- Round-robin upstream selection that skips inactive and unhealthy upstreams.
- Consecutive `healthy_after` successes and `unhealthy_after` failures flip
  upstream health, with per-upstream and proxy-wide statistics.
- Round-robin health-check planning, custom health paths, and a deterministic
  tick schedule.
- Request forwarding with base-path joining, `Host` rewriting,
  `X-Forwarded-Host`, `X-Forwarded-For`, hop-by-hop header removal, and
  `Connection: close` or `Connection: Upgrade`.
- RFC 6455 WebSocket handshake validation and `Sec-WebSocket-Accept`
  generation.
- Pure-Redblue SHA-1, used for the WebSocket accept key.
- WebSocket frame codec with FIN, opcodes, masking, 7/16/64-bit lengths,
  partial-input buffering, control-frame validation, and payload-size limits.
- Bidirectional tunnel buffers that enforce client-to-server masking and
  server-to-client non-masking.
- JSON/TOML configuration loading and deterministic event replay.
- CLI helpers for routing a target, replaying a raw request, planning a health
  check, computing an accept key, and replaying event files.

## Layout

```
apps/rb-proxy/
  README.md
  rb.toml
  redblue.manifest
  src/rb-proxy.rb            parser, health checks, forwarding, WebSocket tunnel, CLI
  modules/RbProxy.rb         import link for `rb test`
  src/modules/RbProxy.rb     import link for running from `src/`
  tests/rb-proxy_test.rb     deterministic unit and integration tests
```

## Run

From `apps/rb-proxy`:

```sh
rb run src/rb-proxy.rb --help
rb run src/rb-proxy.rb --upstream http://127.0.0.1:8081 --route /hello?name=Ada
rb run src/rb-proxy.rb --upstream http://127.0.0.1:8081 --health
rb run src/rb-proxy.rb --accept dGhlIHNhbXBsZSBub25jZQ==
rb run src/rb-proxy.rb --config config.toml --events events.json
```

Example route output:

```json
{"ok":true,"action":"forward","upstream":1,"target":"/hello?name=Ada","status":0,"message":""}
```

Example `config.toml`:

```toml
health_path = "/health"
healthy_after = 2
unhealthy_after = 3
check_interval = 30
upstreams = ["http://127.0.0.1:8081/api", "http://127.0.0.1:8082"]
```

## Module API

```redblue
import RbProxy

set proxy to RbProxy.new_proxy(0)
set added to RbProxy.add_upstream(proxy, "http://127.0.0.1:8081/api")
set handled to RbProxy.prepare_forward(added.proxy, request)
if handled.action is "forward" then
    say handled.forwarded.target
end
```

Important functions:

| Function | Result |
| --- | --- |
| `parse_http_request(raw)` | `{ok, need_more, consumed, request, message}` |
| `parse_url(url)` | `{ok, scheme, host, port, base_path, url, message}` |
| `make_response(status, headers, body)` | response record |
| `text_response(status, body, type)` | text response record |
| `json_response(status, value)` | JSON response record |
| `serialize_response(response, method)` | HTTP/1.1 wire text |
| `header_get(headers, name)` | value or `nothing`, case-insensitive |
| `header_add(headers, name, value)` | new header list |
| `header_set(headers, name, value)` | header list with one value |
| `header_remove(headers, name)` | header list without the named header |
| `header_has_token(headers, name, token)` | `yes` or `no` |
| `sha1_bytes(bytes)` | SHA-1 digest as a byte list |
| `sha1_hex(text)` | SHA-1 digest as lowercase hex |
| `websocket_accept_key(key)` | RFC 6455 accept value |
| `is_websocket_upgrade(request)` | `yes` or `no` |
| `websocket_handshake(request)` | handshake response or error |
| `parse_frame(bytes, max)` | `{ok, need_more, consumed, frame, message}` |
| `encode_frame(opcode, payload, fin, mask)` | frame byte list |
| `encode_text_frame(text, fin, mask)` | text frame byte list |
| `unmask_payload(payload, mask)` | XORed byte list |
| `frame_payload_text(frame)` | UTF-8 payload text or `""` |
| `new_upstream(url)` | `{ok, upstream, message}` |
| `new_proxy(marker)` | empty proxy state |
| `add_upstream(proxy, url)` | `{ok, proxy, upstream, message}` |
| `remove_upstream(proxy, id)` | `{ok, proxy, upstream, message}` |
| `select_upstream(proxy)` | next healthy upstream |
| `record_health(proxy, id, result)` | updated health state |
| `health_check_target(proxy, upstream)` | `{upstream, url, method, path, target, headers}` |
| `next_health_check(proxy)` | next planned check |
| `health_check_round(proxy)` | every active upstream's next check |
| `tick(proxy, delta)` | advance the clock and collect due checks |
| `prepare_forward(proxy, request)` | route, reject, or WebSocket upgrade |
| `websocket_upgrade(proxy, client, request)` | create a tunnel |
| `tunnel_feed(proxy, id, side, data)` | parse and buffer incoming frame bytes |
| `tunnel_take(proxy, id, side)` | drain buffered bytes for one direction |
| `close_tunnel(proxy, id)` | remove a tunnel |
| `apply_config(proxy, config)` | tune health policy and add upstreams |
| `proxy_from_config(config)` | new configured proxy |
| `dispatch_event(proxy, event)` | apply one deterministic event |
| `run_events(proxy, events)` | replay an event list |
| `run_command(arguments)` | `{ok, output, message}` |
| `main(arguments)` | CLI entry point |

## Proxy state

A proxy record tracks:

```redblue
{
    upstreams: [],
    next_upstream: 1,
    next_index: 0,
    health_index: 0,
    health_path: "/health",
    healthy_after: 2,
    unhealthy_after: 3,
    check_interval: 30,
    clock: 0,
    tunnels: [],
    next_tunnel: 1,
    max_frame: 16777216,
    max_input: 2097152,
    stats: {requests: 0, proxied: 0, rejected: 0, health_checks: 0,
            health_failures: 0, ws_upgrades: 0, ws_frames: 0,
            bytes_relayed: 0, tunnels_closed: 0}
}
```

An upstream record contains `id`, `url`, `scheme`, `host`, `port`,
`base_path`, `active`, `healthy`, success/failure counters, check and request
counters, last status and latency, and the next scheduled check time.

A forwarded request contains the method, target, path, query, version, rewritten
headers, body, and client address. `action` is `forward`, `websocket`, or
`reject`.

## WebSocket tunnel

`websocket_upgrade` validates `Connection: Upgrade`, `Upgrade: websocket`,
`Sec-WebSocket-Version: 13`, and `Sec-WebSocket-Key`, then returns a `101`
response and a tunnel record. The tunnel keeps separate client and upstream
buffers and outbound queues. `tunnel_feed` accepts text or byte lists; clients
must send masked frames and the upstream must send unmasked frames. Partial
frames stay buffered until complete. A close frame moves the tunnel to
`closing`, and `close_tunnel` removes it.

## Events

`run_events` replays a JSON list so the proxy can be exercised without a
network. Supported kinds:

```json
[
  {"kind": "upstream", "url": "http://127.0.0.1:8081/api"},
  {"kind": "health", "id": 1, "ok": false, "status": 500},
  {"kind": "health_check"},
  {"kind": "tick", "seconds": 30},
  {"kind": "request", "target": "/hello"},
  {"kind": "ws_upgrade", "client": 7, "target": "/chat", "headers": [
    {"name": "Connection", "value": "Upgrade"},
    {"name": "Upgrade", "value": "websocket"},
    {"name": "Sec-WebSocket-Key", "value": "dGhlIHNhbXBsZSBub25jZQ=="},
    {"name": "Sec-WebSocket-Version", "value": "13"}
  ]},
  {"kind": "ws_data", "tunnel": 1, "side": "client", "data": [129, 133, 1, 2, 3, 4, 104, 104, 108, 109, 108]},
  {"kind": "ws_take", "tunnel": 1, "side": "upstream"},
  {"kind": "ws_close", "tunnel": 1}
]
```

`ws_data` carries raw frame bytes; use `encode_text_frame` to build them.
`ws_take` drains a tunnel direction. Unknown kinds and invalid operations are
collected in the result's `errors` list.

## Tests

From `apps/rb-proxy`:

```sh
rb test
```

The suite covers text and URL helpers, header token matching, HTTP request
parsing including chunked and incomplete bodies, response serialization,
published SHA-1 vectors, RFC 6455 accept keys and handshake errors, frame
encoding and masking, partial frames at every boundary, extended lengths,
control-frame validation, round-robin selection and unhealthy skipping,
health thresholds and scheduling, forwarded request rewriting, WebSocket
tunnel relay and masking enforcement, event replay, configuration, and the CLI.

## Core limitations

Redblue exposes no TCP listener, bind, accept, or raw socket API, so `rb-proxy`
cannot bind a port and proxy live connections; it is driven by parsed requests
and deterministic events. Redblue also has no bitwise operators and no native
SHA-1, so the accept key is computed with a pure-Redblue SHA-1 implementation
built from 4-bit lookup tables. These gaps are recorded as `PROXY-001` and
`PROXY-002` in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.
