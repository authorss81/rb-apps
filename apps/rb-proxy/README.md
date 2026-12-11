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
- Strict request framing: decimal-only `Content-Length`, at most one
  `Transfer-Encoding: chunked` coding, token-valid method and header names, no
  obsolete line folding, and a required CRLF/LF terminator after every chunk.
- Header helpers that are case-insensitive and token-aware.
- URL parsing with scheme, host, port, user info, and base path; only
  `http`, `https`, `ws`, and `wss` are accepted and query/fragment URLs are
  rejected.
- Round-robin upstream selection that skips inactive and unhealthy upstreams.
- Consecutive `healthy_after` successes and `unhealthy_after` failures flip
  upstream health, with per-upstream and proxy-wide statistics.
- Round-robin health-check planning, custom health paths, configurable health
  methods, and a deterministic tick schedule.
- Health thresholds are clamped to valid positive counts, intervals are clamped
  to non-negative values, and upstreams can be activated, drained, and reset.
- Request forwarding with base-path joining, `Host` rewriting,
  `X-Forwarded-Host`, appended `X-Forwarded-For`, RFC 7230 hop-by-hop header
  removal (including headers named by `Connection`), and `Connection: close` or
  `Connection: Upgrade`.
- RFC 6455 WebSocket handshake validation that requires `GET`, HTTP/1.1, and
  the exact `13` version token, plus `Sec-WebSocket-Accept` generation.
- Pure-Redblue SHA-1, used for the WebSocket accept key.
- WebSocket frame codec with FIN, opcodes, masking, 7/16/64-bit lengths,
  partial-input buffering, control-frame validation, reserved-opcode rejection,
  and payload-size limits. Helpers build ping, pong, and close control frames.
- Bidirectional tunnel buffers that enforce client-to-server masking and
  server-to-client non-masking, with input-buffer limits and byte accounting.
- Bounded failover forwarding that retries alternate healthy upstreams with a
  configurable retry limit and backoff, recording every failed attempt.
- Checksummed JSON snapshots with atomic `.tmp` writes, `.bak` rotation,
  recovery from a corrupt primary, and deterministic restore.
- Append-only journals with checksummed records, replay of upstream/health/
  request/activation events, and recovery from an incomplete final record.
- Deterministic admission control with `max_inflight`, a FIFO `queue_limit`,
  ticket tracking, promotion on completion, explicit cancellation, priority
  ordering, deadline expiry, and client-wide cancellation.
- JSON/TOML configuration loading and deterministic event replay.
- CLI helpers for routing a target, replaying a raw request, planning health
  checks and rounds, printing statistics, computing an accept key, replaying
  event files, persisting state, inspecting journals, and validating configs.

Slice 3 adds production hardening:

- `snapshot_verify` checks a snapshot's checksum, payload version, byte size,
  upstream count, duplicates, and clock without mutating the proxy.
- `snapshot_repair` promotes a valid `.bak` over a corrupt primary, preserves
  the corrupt bytes in a `.corrupt` file, and reports whether a repair ran.
- `journal_verify` counts valid records and byte offsets, distinguishes a
  truncated torn tail from a complete corrupt record, and reports mid-file
  corruption without discarding later valid records.
- `journal_repair` keeps the valid prefix, moves the original journal to
  `.bak`, and drops corrupt or incomplete records atomically.
- `journal_append` normalizes a valid final record that lacks a trailing newline
  and drops a torn, non-decoding tail before appending, so a crashed write can
  never merge into or invalidate the next record.
- `journal_compact` replaces a journal with one replayable checksummed
  checkpoint event, rotating the previous journal to `.bak`.
- `journal_replay_resilient` skips corrupt middle records and continues, while
  strict `journal_replay` still stops at the first bad record.
- `recover_proxy_resilient` degrades from a missing snapshot to a journal and
  reports warnings instead of failing when one source remains usable.
- `begin_request_with` accepts priority and deadline options; priority waiters
  are ordered stably and `expire_requests` frees capacity when deadlines pass.
- `cancel_client` cancels every inflight and waiting ticket for one client.
- The CLI adds `--verify-snapshot`, `--snapshot-info`, `--repair-snapshot`,
  `--verify-journal`, `--repair-journal`, `--compact-journal`, `--scheduler`,
  `--print-config`, `--check-request`, `--tick`, and `--expire`.
- Upstream lifecycle CLI commands `--remove-upstream ID`, `--activate ID`,
  `--deactivate ID`, and `--reset-health ID` accept a numeric id, numeric
  string, or canonical URL and compose with `--load`, `--save`, and the
  reporting flags. A mutation is persisted whenever `--save` is present, even
  when the final flag is a report such as `--list-upstreams`.

## Layout

```
apps/rb-proxy/
  README.md
  rb.toml
  redblue.manifest
  src/rb-proxy.rb            parser, health, forwarding, persistence, scheduler, CLI
  src/rb-proxy.rbl           canonical new entry point
  modules/RbProxy.rb         import link for `rb test`
  src/modules/RbProxy.rb     import link for running from `src/`
  tests/rb-proxy_test.rb     deterministic unit and integration tests
  tests/rb-proxy_slice2_hardening_test.rbl
                             persistence, scheduler, failover, CLI edge cases
  tests/rb-proxy_slice2_edge_test.rbl
                             torn journal tails, corrupt-primary saves,
                             config normalization, scheduler and CLI edges
  tests/rb-proxy_slice2_http_framing_test.rbl
                             method/header token, content-length, transfer-
                             encoding, chunk terminator, and upstream CLI edges
  tests/rb-proxy_slice2_completeness_test.rbl
                             lifecycle save composition, canonical URL lookup,
                             scheduler promotion on capacity growth, method tokens
  tests/rb-proxy_slice3_hardening_test.rbl
                             snapshot/journal verification, repair, compaction
  tests/rb-proxy_slice3_hardening_test.rb
                             `.rb` mirror for `rb test` discovery
  tests/rb-proxy_slice3_edge_test.rbl
                             scheduler priorities, deadlines, CLI introspection
  tests/rb-proxy_slice3_edge_test.rb
                             `.rb` mirror for `rb test` discovery
  tests/rb-proxy_slice3_recovery_edge_test.rbl
                             corrupt-record classification, missing-primary
                             repair, hostile snapshot metadata, multibyte torn
                             tails, waiting expiry, cancel ordering, CLI recovery
```

## Run

From `apps/rb-proxy`:

```sh
rb run src/rb-proxy.rb --help
rb run src/rb-proxy.rb --upstream http://127.0.0.1:8081 --route /hello?name=Ada
rb run src/rb-proxy.rb --upstream http://127.0.0.1:8081 --health
rb run src/rb-proxy.rb --upstream http://127.0.0.1:8081 --health-round
rb run src/rb-proxy.rb --upstream http://127.0.0.1:8081 --stats
rb run src/rb-proxy.rb --accept dGhlIHNhbXBsZSBub25jZQ==
rb run src/rb-proxy.rb --config config.toml --events events.json
rb run src/rb-proxy.rbl --version
rb run src/rb-proxy.rbl --upstream http://127.0.0.1:8081 --save state.json
rb run src/rb-proxy.rbl --load state.json --list-upstreams
rb run src/rb-proxy.rbl --load state.json --journal state.journal
rb run src/rb-proxy.rbl --config config.json --check-config
rb run src/rb-proxy.rbl --verify-snapshot state.json
rb run src/rb-proxy.rbl --repair-snapshot state.json
rb run src/rb-proxy.rbl --verify-journal state.journal
rb run src/rb-proxy.rbl --repair-journal state.journal
rb run src/rb-proxy.rbl --load state.json --compact-journal state.journal
rb run src/rb-proxy.rbl --check-request request.http
rb run src/rb-proxy.rbl --scheduler
rb run src/rb-proxy.rbl --print-config
rb run src/rb-proxy.rbl --upstream http://127.0.0.1:8081 --tick 30
rb run src/rb-proxy.rbl --upstream http://127.0.0.1:8081 --deactivate 1 --list-upstreams
```

Example route output:

```json
{"ok":true,"action":"forward","upstream":1,"target":"/hello?name=Ada","status":0,"message":""}
```

Example `config.toml`:

```toml
health_path = "/health"
health_method = "GET"
healthy_after = 2
unhealthy_after = 3
check_interval = 30
max_frame = 16777216
max_input = 16777216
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
| `header_values(headers, name)` | every matching value |
| `header_tokens(headers, name)` | lowercased comma tokens |
| `sha1_bytes(bytes)` | SHA-1 digest as a byte list |
| `sha1_hex(text)` | SHA-1 digest as lowercase hex |
| `websocket_accept_key(key)` | RFC 6455 accept value |
| `is_websocket_upgrade(request)` | `yes` or `no` |
| `websocket_handshake(request)` | handshake response or error |
| `parse_frame(bytes, max)` | `{ok, need_more, consumed, frame, message}` |
| `encode_frame(opcode, payload, fin, mask)` | frame byte list |
| `encode_text_frame(text, fin, mask)` | text frame byte list |
| `encode_ping_frame(text, mask)` | ping frame byte list |
| `encode_pong_frame(text, mask)` | pong frame byte list |
| `encode_close_frame(code, reason, mask)` | close frame byte list |
| `unmask_payload(payload, mask)` | XORed byte list |
| `frame_payload_text(frame)` | UTF-8 payload text or `""` |
| `new_upstream(url)` | `{ok, upstream, message}` |
| `new_proxy(marker)` | empty proxy state |
| `add_upstream(proxy, url)` | `{ok, proxy, upstream, message}` |
| `remove_upstream(proxy, id)` | `{ok, proxy, upstream, message}` |
| `activate_upstream(proxy, id)` | mark an upstream active and due |
| `deactivate_upstream(proxy, id)` | drain an upstream from rotation |
| `set_upstream_active(proxy, id, active)` | set the active flag explicitly |
| `reset_upstream_health(proxy, id)` | clear failure state and mark healthy |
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
| `prepare_forward_avoiding(proxy, request, failures)` | route while skipping failed upstreams |
| `forward_with_failover(proxy, request, retry_limit)` | route with bounded retries |
| `snapshot_encode(proxy)` | checksummed snapshot text |
| `snapshot_decode(text)` | validated proxy state |
| `save_snapshot(proxy, path)` | atomic save with `.bak` rotation |
| `load_snapshot(proxy, path)` | load primary or backup snapshot |
| `persist_state(proxy, path)` | save a snapshot and remember the path |
| `restore_state(proxy, path)` | restore a snapshot and remember the path |
| `journal_encode(event)` | checksummed journal line |
| `journal_decode(line)` | validated journal event |
| `journal_append(path, event)` | append one checksummed event |
| `journal_replay(proxy, path)` | replay a journal, recovering a bad tail |
| `recover_proxy(proxy, snapshot, journal)` | restore snapshot then journal |
| `set_concurrency(proxy, max_inflight, queue_limit)` | tune admission limits |
| `begin_request(proxy, client)` | admit or queue a request ticket |
| `finish_request(proxy, id)` | complete a ticket and promote the queue |
| `cancel_request(proxy, id)` | cancel an inflight or queued ticket |
| `scheduler_status(proxy)` | inflight and waiting ticket snapshot |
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
    max_input: 16777216,
    max_inflight: 8,
    queue_limit: 64,
    next_ticket: 1,
    inflight: [],
    waiting: [],
    retry_limit: 0,
    retry_backoff: 0,
    state_path: "",
    journal_path: "",
    stats: {requests: 0, proxied: 0, rejected: 0, health_checks: 0,
            health_failures: 0, ws_upgrades: 0, ws_frames: 0,
            bytes_relayed: 0, tunnels_closed: 0, saves: 0, loads: 0,
            save_failures: 0, load_failures: 0, load_recoveries: 0,
            journal_appends: 0, journal_replayed: 0, journal_recovered: 0,
            admitted: 0, queued: 0, queue_rejected: 0, completed: 0,
            retries: 0, failovers: 0}
}
```

An upstream record contains `id`, `url`, `scheme`, `host`, `port`,
`base_path`, `active`, `healthy`, success/failure counters, check and request
counters, last status and latency, and the next scheduled check time.

A forwarded request contains the method, target, path, query, version, rewritten
headers, body, and client address. `action` is `forward`, `websocket`, or
`reject`.

## WebSocket tunnel

`websocket_upgrade` requires `GET`, HTTP/1.1, `Connection: Upgrade`,
`Upgrade: websocket`, an exact `Sec-WebSocket-Version: 13` token, and
`Sec-WebSocket-Key`, then returns a `101` response and a tunnel record. The
tunnel keeps separate client and upstream buffers and outbound queues.
`tunnel_feed` accepts text or byte lists; clients must send masked frames and
the upstream must send unmasked frames. Partial frames stay buffered until
complete, and an over-limit input buffer closes the tunnel. Reserved opcodes,
invalid lengths, masking violations, and one-byte close payloads are rejected.
Protocol violations and close frames move the tunnel to `closing`, persist the
terminal reason, and cause later feeds to be rejected. `encode_close_frame`
truncates reasons on whole UTF-8 character boundaries, and `close_tunnel`
removes the tunnel. Use `encode_ping_frame`, `encode_pong_frame`, and
`encode_close_frame` to build control frames for either side.

## Persistence and recovery

Snapshots are JSON payloads prefixed with `rb-proxy-snapshot` and a SHA-256
checksum line. `save_snapshot` writes a sibling `.tmp` file, rotates an existing
file to `.bak`, and renames the temp file into place. `load_snapshot` validates
the checksum and falls back to `.bak` when the primary is corrupt, incrementing
`load_recoveries`. Journals use `rb-proxy-journal` records with one checksummed
event per line; `journal_replay` applies upstream, health, request, activate,
deactivate, and reset events and reports an incomplete final record through
`recovery_errors` instead of failing the whole replay. `recover_proxy` combines
a snapshot with a journal.

Tunnel buffers are deliberately ephemeral: snapshots preserve tunnel counters
and the next tunnel id but never serialise live frame buffers or queues.

## Concurrency model

Redblue has no threads, so `rb-proxy` implements a deterministic scheduler.
`begin_request` admits a ticket while `length(inflight) < max_inflight`,
otherwise it queues it until `queue_limit` is exhausted. `finish_request`
removes an inflight ticket and promotes queued tickets in FIFO order.
`--max-inflight`, `--queue-limit`, `--retry-limit`, and `--retry-backoff`
configure the policy. This models admission control without real parallel
execution.

## Failover

`forward_with_failover` retries a forward through healthy upstreams while
avoiding attempt ids that already failed, up to `retry_limit` retries. Each
failed attempt is recorded on its upstream and in the returned `failures` list;
`stats.failovers` and `stats.retries` track the work. CLI routing uses the same
path through `--retry-limit`.

## Events

`run_events` replays a JSON list so the proxy can be exercised without a
network. Supported kinds:

```json
[
  {"kind": "upstream", "url": "http://127.0.0.1:8081/api"},
  {"kind": "health", "id": 1, "ok": false, "status": 500},
  {"kind": "health_check"},
  {"kind": "health_check_round"},
  {"kind": "activate", "id": 1},
  {"kind": "deactivate", "id": 2},
  {"kind": "reset_health", "id": 1},
  {"kind": "tick", "seconds": 30},
  {"kind": "request", "target": "/hello"},
  {"kind": "stats"},
  {"kind": "ws_upgrade", "client": 7, "target": "/chat", "headers": [
    {"name": "Connection", "value": "Upgrade"},
    {"name": "Upgrade", "value": "websocket"},
    {"name": "Sec-WebSocket-Key", "value": "dGhlIHNhbXBsZSBub25jZQ=="},
    {"name": "Sec-WebSocket-Version", "value": "13"}
  ]},
  {"kind": "ws_data", "tunnel": 1, "side": "client", "data": [129, 133, 1, 2, 3, 4, 104, 104, 108, 109, 108]},
  {"kind": "ws_frame", "tunnel": 1, "side": "client", "opcode": 9, "payload": "hi"},
  {"kind": "ws_take", "tunnel": 1, "side": "upstream"},
  {"kind": "ws_close", "tunnel": 1}
]
```

`ws_data` carries raw frame bytes; use `encode_text_frame` to build them.
`ws_frame` builds a frame from an opcode and payload, masking automatically for
the client side. `ws_take` drains a tunnel direction, and `stats` returns the
proxy counters. Unknown kinds and invalid operations are collected in the
result's `errors` list.

## Tests

From `apps/rb-proxy`:

```sh
rb test
```

The suite covers text and URL helpers, header token matching, HTTP request
parsing including chunked and incomplete bodies, response serialization,
published SHA-1 vectors, RFC 6455 accept keys and handshake errors, frame
encoding and masking, partial frames at every boundary, extended lengths,
control-frame validation and helpers, reserved opcodes, invalid 64-bit lengths,
round-robin selection and unhealthy skipping, activation and health reset,
health thresholds, scheduling and configuration clamping, forwarded request
rewriting with Connection-named header removal and appended forwarding, stats,
WebSocket tunnel relay, masking enforcement and input limits, event replay, and
the CLI, plus snapshot/journal round trips, corruption and hostile-field
clamping, backup recovery, scheduler admission and promotion, failover retries,
and CLI persistence, method override, and usage edge cases.

## Core limitations

Redblue exposes no TCP listener, bind, accept, or raw socket API, so `rb-proxy`
cannot bind a port and proxy live connections; it is driven by parsed requests
and deterministic events. Redblue also has no bitwise operators and no native
SHA-1, so the accept key is computed with a pure-Redblue SHA-1 implementation
built from 4-bit lookup tables. There are no threads, async tasks, blocking
queues, or `fsync`/`fdatasync` APIs, so concurrency is a deterministic ticket
scheduler and snapshot durability depends on OS writeback. These gaps are
recorded as `PROXY-001` through `PROXY-004` in `docs/ledger/rb-proxy.md`.
