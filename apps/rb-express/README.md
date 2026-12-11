# rb-express

`rb-express` is a pure-Redblue, Express-style HTTP application toolkit. It
provides a router, middleware chains, a streaming request-body parser, CORS
handling, structured JSON errors, HTTP response helpers, and a raw
request/response adapter. Everything is ordinary text and Redblue values in and
out, so the framework can be tested and driven without a live network socket.

## Features

- Router with static segments, `:name` parameters, `*name` wildcards,
  `ANY`/`*` method routes, and automatic `HEAD` to `GET` fallback.
- Middleware chains with short-circuiting responses, error middleware, path
  prefixes, and request enrichment through `next({request: ...})`.
- Streaming body parser for `Content-Length`, `Transfer-Encoding: chunked`,
  chunk extensions, trailers, and leftover pipelined bytes.
- Body modes for JSON, URL-encoded forms, text, raw bytes, and automatic
  content-type detection.
- Strict JSON validation, a configurable payload limit, charset checks,
  malformed framing errors, and URL-encoded nested bracket paths, duplicate
  keys, and empty-bracket arrays.
- Request-smuggling defenses that reject conflicting `Content-Length` /
  `Transfer-Encoding` headers, duplicate or comma-joined disagreeing lengths,
  unsupported transfer codings, and repeatedly stacked chunked codings.
- URL-encoded parameter-count, nesting-depth, and array-index limits so hostile
  forms cannot exhaust the parser.
- CORS middleware with origin allow-lists, credentials, exposed headers,
  method/header validation, preflight responses, `Vary` handling,
  `Access-Control-Max-Age`, and `preflight_continue`.
- Structured HTTP errors with stable status codes, machine-readable codes,
  request ids, details, `Allow` headers, and JSON error bodies. Responses hide
  messages and details for unexposed `5xx` errors and echo `X-Request-Id`.
- HTTP/1.1 parsing and response serialization, including exact request-line
  version grammar, mandatory single `Host` validation for HTTP/1.1, `HEAD`,
  `204`, `205`, `304`, and `1xx` no-body handling, outgoing header-name token
  validation, framing-header normalization, and CRLF sanitization to prevent
  response splitting.
- Checksummed application snapshots with atomic temporary-file writes, rotated
  backups, verification, corrupt-primary repair, and tolerant loading.
- Checksummed append-only journals with verification, torn/invalid-tail repair,
  checkpoint compaction, resilient replay, batch appends, and
  snapshot-plus-journal recovery.
- A deterministic admission scheduler with bounded inflight work, a priority
  waiting queue, deadlines against an injected clock, client-wide cancellation,
  ticket resumption, graceful queue draining, and scoped statistics.
- A demo app and CLI for replaying one raw request or reading pipelined
  requests from standard input, plus commands for configuration validation,
  journal append/replay, state and journal maintenance, recovery, and
  durable serve journalling plus load/save state.

## Layout

```
apps/rb-express/
  README.md
  rb.toml
  redblue.manifest
  src/rb-express.rbl           canonical entry point for new runs
  src/rb-express.rb            application, router, middleware chains, CLI
  src/modules/express_body.rb  streaming body parser
  src/modules/express_cors.rb  CORS middleware
  src/modules/express_errors.rb structured HTTP errors
  src/modules/express_http.rb  HTTP helpers, parsing, serialization
  src/modules/express_scheduler.rbl deterministic concurrency scheduler
  src/modules/express_store.rbl     snapshots, journals, recovery
  src/modules/Express*.rbl     canonical import aliases for `.rbl` modules
  modules/*                    import links used by `rb test`
  tests/rb-express_test.rb     deterministic unit and integration tests
  tests/rb-express_slice2_*    persistence, concurrency, and CLI suites
  tests/rb-express_slice3_*    batch, recovery, draining, and serve suites
```

## Run

From `apps/rb-express`:

```sh
rb run src/rb-express.rbl --help
rb run src/rb-express.rbl --request request.txt
rb run src/rb-express.rbl --serve --journal events.log --save-state app.state
rb run src/rb-express.rbl --request request.txt --journal events.log --save-state app.state
rb run src/rb-express.rbl --append-journal events.log --event '{"kind":"stat","name":"requests","amount":1}'
rb run src/rb-express.rbl --replay-journal events.log
rb run src/rb-express.rbl --verify-state app.state
rb run src/rb-express.rbl --repair-journal events.log
rb run src/rb-express.rbl --recover --state app.state --journal events.log
rb run src/rb-express.rbl --scheduler --max-inflight 8 --queue-limit 64
```

`--request FILE` replays one raw HTTP/1.1 request through the demo app and
prints the serialized response. `--serve` reads pipelined requests from
standard input and writes responses to standard output; adding `--journal` or
`--save-state` persists each served request and the accumulated statistics.

`--journal FILE` records a checksummed request event, `--save-state FILE`
persists checksummed application statistics and scheduler state, and
`--verify-state`, `--repair-state`, `--verify-journal`, `--repair-journal`, and
`--compact-journal` maintain those files. `--append-journal FILE` accepts one or
more `--event JSON` values or `--event-file FILE` documents and appends them as
one atomic batch, while `--replay-journal FILE` reports applied and skipped
records. `--load-state` restores a snapshot, `--recover` combines a snapshot
with a replayed journal, and `--check-config` validates a JSON or TOML
application configuration.

Example request:

```http
POST /echo HTTP/1.1
Host: example.test
Content-Type: application/json
Content-Length: 15

{"hello":"you"}
```

The demo app exposes `GET /`, `GET /health`, `GET /hello/:name`,
`POST /echo`, and `GET /boom`. `POST /echo` reports the parsed body, the raw
body, and the selected body mode. The demo app enables CORS and streaming body
parsing with a 64 KiB limit.

## Tests

```sh
rb test
```

The suite covers incremental bodies, chunked decoding, malformed framing,
JSON and URL-encoded parsing, body middleware, CORS preflight and enforcement,
structured errors, routing, middleware ordering, raw HTTP replay, response
serialization, the CLI, and the demo app. The Slice 2 suites add snapshot and
journal persistence, corruption repair, checkpoint compaction, resilient
recovery, scheduler admission/priority/deadline/cancellation behavior, and CLI
configuration, recovery, and persistence commands. The Slice 3 suite adds batch
journal appends, complete-record versus torn-tail classification, graceful
scheduler draining, durable pipelined `--serve` journalling with saved state,
CLI append/replay validation, and backup-plus-journal recovery under a damaged
final record.

## Module API

### `RbExpress`

```redblue
import RbExpress

set app to RbExpress.new_app({})
set app to RbExpress.enable_body_parser(app, "auto", {limit: 1048576})
set app to RbExpress.enable_cors(app, {origin: "*"})
set app to RbExpress.use(app, middleware_function)
set app to RbExpress.use_error(app, error_middleware_function)
set app to RbExpress.get(app, "/users/:id", handler)
set app to RbExpress.post(app, "/users", handler)

set response to RbExpress.run_app(app, request)
set result to RbExpress.handle_raw(app, raw_http_text)
```

A normal middleware is called as `handler(request, response, next)` and an
error middleware as `handler(error, request, response, next)`. Calling
`next(nothing)` continues the chain; calling `next({request: new_request})`
continues with an enriched request; returning a response with a numeric
`status` short-circuits the chain. A route handler is called as
`handler(request, params)`.

### `ExpressBody`

```redblue
import ExpressBody

set parser to ExpressBody.new_body_parser("auto", {limit: 65536, strict: yes})
set parser to ExpressBody.new_body_parser("auto", {verify: verify_function})
set state to ExpressBody.begin_body(parser, request)
set fed to ExpressBody.feed_body(state, chunk)
set final to ExpressBody.finish_body(fed.state)
set result to ExpressBody.parse_body(request, chunks, parser)
set middleware to ExpressBody.middleware("json", {})
```

Parsers support the kinds `auto`, `json`, `urlencoded`, `text`, and `raw`.
Errors are structured HTTP errors and include codes such as
`invalid_content_length`, `unsupported_transfer_encoding`,
`invalid_chunk_size`, `invalid_chunk_terminator`, `payload_too_large`,
`unsupported_charset`, and `invalid_json`. Newer hardening codes include
`conflicting_framing`, `invalid_transfer_encoding`, `invalid_urlencoded`,
`invalid_body_encoding`, and `verify_failed`. The `parameter_limit` option caps
URL-encoded parameter counts, `array_limit` caps sparse array indexes, and
bracket paths deeper than 32 segments are rejected. The `verify` option is
called as `verify(request, raw_body)` before parsing and can veto a body by
returning `no`, returning `{ok: no, message: ...}`, or raising an error.

### `ExpressCors`

```redblue
import ExpressCors

set options to ExpressCors.normalize({
    origin: ["https://app.example"],
    methods: "GET,POST",
    allowed_headers: "content-type,x-token",
    exposed_headers: "X-Total",
    credentials: yes,
    max_age: 600,
    enforce: yes,
    preflight_continue: no
})
set result to ExpressCors.handle(options, request)
set response to ExpressCors.apply(options, request, response)
set middleware to ExpressCors.middleware(options)
```

`origin` accepts `"*"`, an exact origin, a list of allowed origins, `yes`, `no`,
or a function predicate. When `enforce` is `yes`, disallowed origins, methods,
and request headers produce structured `403` errors instead of silently
omitting CORS headers.

### `ExpressErrors`

```redblue
import ExpressErrors

set error to ExpressErrors.http_error(422, "Bad record", "invalid_record", {field: "name"})
set response to ExpressErrors.error_response(error, request)
set body to ExpressErrors.error_body(error, request)
```

Every error has `status`, `status_text`, `code`, `message`, `details`,
`headers`, `expose`, `type`, and `cause`. Response bodies use the shape
`{"error": {"code": ..., "message": ..., "status": ...}}` and include
`details` and `request_id` when available. When `expose` is `no` (the default
for `5xx`), response bodies use the status text and omit details. A request id
is echoed in both the body and the `X-Request-Id` response header.

### `ExpressHttp`

`ExpressHttp` exposes case-insensitive header helpers, query parsing,
percent-decoding, path normalization, reason phrases, response builders,
HTTP/1.1 request parsing, chunked decoding, and response serialization.

### `ExpressScheduler`

```redblue
import ExpressScheduler

set scheduler to ExpressScheduler.new_scheduler({max_inflight: 8, queue_limit: 64})
set started to ExpressScheduler.begin(scheduler, "client", {priority: 5, deadline: 600})
set scheduler to started.scheduler
set finished to ExpressScheduler.finish(scheduler, started.ticket.id)
set cancelled to ExpressScheduler.cancel(scheduler, 2)
set drained to ExpressScheduler.drain(scheduler)
set expired to ExpressScheduler.tick(scheduler, 30)
set status to ExpressScheduler.status(scheduler)
set snapshot to ExpressScheduler.snapshot(scheduler)
set restored to ExpressScheduler.restore(snapshot.value)
```

Admission assigns monotonically increasing ticket ids and either admits work,
queues it by priority, or rejects it when the waiting queue is full. Deadlines
expire against the injected clock, `finish` and `cancel` promote waiting work,
and `cancel_client` removes every ticket belonging to one client. `drain`
cancels every waiting ticket while leaving inflight work to finish, which gives
callers a graceful shutdown point. `restore` is a pure deserializer that
sanitizes hostile fields and preserves the persisted inflight/waiting split.
The scheduler is cooperative and deterministic because Redblue exposes no
threads or timers.

### `ExpressStore`

```redblue
import ExpressStore

set saved to ExpressStore.save_snapshot("app.state", state)
set loaded to ExpressStore.load_snapshot("app.state")
set checked to ExpressStore.snapshot_verify("app.state")
set repaired to ExpressStore.repair_snapshot("app.state")
set appended to ExpressStore.journal_append("events.log", {kind: "request", status: 200})
set batch to ExpressStore.journal_append_batch("events.log", [event_a, event_b])
set verified to ExpressStore.journal_verify("events.log")
set replayed to ExpressStore.journal_replay_resilient("events.log")
set compacted to ExpressStore.journal_compact("events.log", state)
set recovered to ExpressStore.recover_state("app.state", "events.log", initial, reducer)
```

Snapshots and journal records carry a SHA-256 checksum. Saves write a temporary
sibling and rename it into place after rotating the previous snapshot to
`.bak`. Journal appends preserve append-only writes when possible and rewrite a
clean prefix after a torn final record; a newline-terminated corrupt final
record is classified as invalid rather than truncated. `journal_append_batch`
validates every event and writes one atomic replacement, normalizing a torn
tail first. Recovery loads the newest valid snapshot, re-applies checksummed
journal events through a reducer, and reports whether it had to fall back to a
backup or skip damaged records.

## Core limitations

Redblue currently exposes an HTTP client but no TCP listener or bind/accept
API. `--serve` therefore reads requests from standard input instead of binding
a port, and it cannot emit a response without the trailing newline that
`console.log` adds. Redblue also exposes no raw stdin reader, so `--serve` reads
`/dev/stdin` directly where available to preserve CRLF bodies and falls back to
line-oriented `input()`, which normalizes CRLF to LF. These limitations, plus
the missing `fsync` and thread/timer primitives, are recorded in
`docs/ledger/rb-express.md` under `RBX-001` through `RBX-006` and indexed in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

`ExpressHttp.parse_request` is a stateless, untrusted-input-unaware frame parser and
does not accept a body-size limit; callers parsing untrusted payloads should use
`ExpressBody.parse_request` with `new_body_parser(..., {limit: ...})` instead.
