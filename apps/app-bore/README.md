# app-bore

`app-bore` is a pure-Redblue TCP tunnel relay in the style of
[`ekzhang/bore`](https://github.com/ekzhang/bore). A public relay accepts tunnel
registrations, tells the client when a public connection arrives, and forwards
raw bytes between the public connection and the tunnel's accept stream.

The wire protocol, optional HMAC-SHA256 challenge authentication, relay state
machines, port allocation, pending-connection expiry, heartbeats, and an
in-memory integration harness are implemented without a live network listener.

## Why there is no socket

Redblue v0.12 exposes no TCP listener, bind, accept, connect, or socket API.
This app therefore models the control stream, accept streams, public port, and
raw relay bytes as plain text values:

- callers feed received bytes into the server or client model;
- models return the exact bytes that would be written to a socket;
- relay bytes are kept separate from NUL-delimited protocol frames;
- `BoreSim` proves the public -> relay -> local and local -> relay -> public
  path with deterministic in-memory endpoints.

A future socket adapter only needs to feed received bytes and write returned
bytes. The transport-free core does not change.

## Layout

```
apps/app-bore/
  README.md
  rb.toml
  redblue.manifest
  src/app-bore.rb                   facade, CLI, scenario and capture runners
  src/modules/bore_text.rb          text, byte, list, UUID, and number helpers
  src/modules/bore_protocol.rb      NUL-delimited tagged-JSON wire protocol
  src/modules/bore_auth.rb          HMAC-SHA256 challenge authentication
  src/modules/bore_server.rb        relay server state machine
  src/modules/bore_client.rb        tunnel client state machine
  src/modules/bore_sim.rb           public/local integration harness
  modules/                          import links used by `rb test`
  tests/app-bore_test.rb            deterministic unit and integration tests
  tests/fixtures/                   scratch fixture directory for CLI tests
```

## Usage

From `apps/app-bore`:

```sh
# Show help or version
rb run src/app-bore.rb --help
rb run src/app-bore.rb --version

# Answer a bore authentication challenge
rb run src/app-bore.rb --auth secret \
  --challenge 123e4567-e89b-12d3-a456-426614174000

# Run a deterministic tunnel scenario from a JSON file
rb run src/app-bore.rb --scenario scenario.json

# Replay NUL-delimited protocol frames from a capture
rb run src/app-bore.rb --protocol capture.bin
```

Example scenario:

```json
{
  "server": {"min_port": 20000, "max_port": 20010},
  "client": {"local_port": 8080, "remote_port": 20000},
  "local": {"kind": "echo", "prefix": "echo:", "suffix": "!"},
  "messages": ["hello", "world"]
}
```

The scenario prints one JSON object containing `ok`, `public_port`,
`responses`, transcript entries, server/client statistics, and errors.

## Protocol

Control messages are externally tagged JSON values followed by a NUL byte and
capped at 256 bytes, matching bore:

```
{"Authenticate":"<64 hex chars>"}   {"Hello":8000}
{"Accept":"<uuid>"}                 {"Challenge":"<uuid>"}
{"Connection":"<uuid>"}             {"Error":"message"}
"Heartbeat"
```

The default control port is `7835`. Client and server models share the same
decoded representation, so the same protocol module drives both sides.

## Authentication

Without a secret the relay is open. With `secret` configured, the server sends
a fresh UUID challenge. The client answers with the lowercase hex encoding of
`HMAC-SHA256(key, canonical_lowercase_uuid)`, where the key is the SHA-256 digest
of the secret. The server compares tags in constant time. Accept streams repeat
the challenge so a leaked control stream does not authorize data streams.

## Models

### `BoreServer`

- `open_control(options, remote)` starts a control session, emitting a
  challenge when authentication is enabled.
- `open_accept(options, remote)` starts an accept stream and applies the same
  authentication policy.
- `feed_session(server, session_id, bytes)` parses complete frames, processes
  messages, and returns protocol output plus leftovers for relay streams.
- `public_connect(server, port, remote)` creates a pending connection and
  emits `Connection` to the tunnel client.
- `connection_feed` / `connection_take` move raw public and client bytes.
- `tick(server, seconds)` expires pending connections and handshakes, emits
  heartbeats, closes stale sessions, and reaps idle or overlong relay
  connections (`connection_idle_timeout`, `max_connection_lifetime`).
- Port requests are checked against `min_port`/`max_port`; `0` allocates a
  free port deterministically and falls back to a full scan when necessary.
- `buffered_bytes` and `server_status` expose aggregate relay memory, live
  sessions, pending/open connections, counters, and auth state. Total queued
  bytes are capped by `max_buffer_total` in addition to the per-connection
  `max_buffer` limit.
- `shutdown(server, reason)` drains control/accept sessions and relay
  connections so ports can be reused by a fresh relay instance.

### `BoreClient`

- `start(client, addr)` emits `Hello`, or waits for a `Challenge` when a secret
  is configured.
- `feed_control` handles authentication, assigned ports, connection notices,
  errors, and heartbeats.
- `open_accept(client, connection_id)` binds a new accept stream and sends
  `Accept` after any required authentication.
- `feed_accept` moves raw local-service bytes into the public relay buffer.
- `accept_reply` queues local-service replies with per-session and aggregate
  buffer limits; `buffered_bytes` and `client_status` report that accounting.
- `tick` expires unanswered connection notices, stale control sessions, and
  idle accept streams (`accept_idle_timeout`).
- `max_buffer_total` bounds total queued local/server bytes across all accept
  sessions; overflows are counted in `stats.buffer_overflows`.

### `BoreSim`

`run_scenario` wires a server, a client, and an optional deterministic local
service together. Local behaviors include `echo` with prefix/suffix, `upper`,
and `silent`. It is the end-to-end proof that bytes reach the local service and
the response returns through the accepted tunnel.

## Development

```sh
rb test
rb lint src/app-bore.rb
rb format --check src/app-bore.rb
```

All tests are deterministic: they use injected clocks, deterministic UUIDs, a
seeded port allocator, and no real sockets or background threads.

## Core limitations

Redblue has no TCP listener/connect API and no TLS terminator, so the binary
cannot open a real public port or perform bore's optional TLS encryption.
These gaps are recorded in `docs/ledger/app-bore.md` as `[BLOCKED_BY_CORE]`.
