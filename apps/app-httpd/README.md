# app-httpd

`app-httpd` is a pure-Redblue HTTP/1.1 micro web router, static asset server,
and JSON request handler. It implements the HTTP wire format as ordinary text
in and text out: parse a request, match a route, serve a file from a document
root, and serialize a response without needing a live network listener.

Slice 3 adds production hardening around that protocol core: a durable
access journal with rotation and repair, checksummed connection-state
snapshots, a bounded cooperative request scheduler, idempotent-only recovery
retries, a circuit breaker, and CLI introspection for defaults and journals.

## Features

- HTTP/1.1 request parser for the request line, headers, query string, and
  body. Only `HTTP/1.0` and `HTTP/1.1` are accepted, and URL fragments are
  stripped before routing.
- `Content-Length` and `Transfer-Encoding: chunked` request bodies, including
  chunk extensions and trailers.
- Percent-decoding for paths and query strings, plus absolute-form request
  targets such as `http://host/path`.
- Router with static segments, `:name` parameters, `*name` wildcards,
  `ANY`/`*` method routes, and automatic `HEAD` to `GET` fallback.
- `405 Method Not Allowed` responses with an `Allow` header when a path exists
  for another method, including the implicit `HEAD` that accompanies a `GET`
  route and `POST`/`PUT` against an existing static file. `405` and `416`
  responses always carry a text `Content-Type`.
- Static asset server with index-file resolution (including directory paths
  without a trailing slash), extension fallback, MIME types, `ETag`
  conditional requests, byte-range responses,
  directory-traversal rejection, and lexical containment of resolved paths.
  Symlinked document roots and directory components are rejected when the core
  path APIs make the link observable; see the core limitations below for the
  final-file case.
- Conditional requests using `If-Match`, `If-None-Match` lists, the `*` wildcard,
  weak validators, and `If-Range`. Repeated list-valued conditional header
  lines are combined before evaluation.
- Byte ranges for `start-end`, `start-`, and suffix forms, including multipart
  `206 Partial Content` responses and `416 Range Not Satisfiable` responses.
  Repeated `Range` lines are combined, ambiguous multi-value `If-Range`
  validators fall back to the full response, and oversized range sets are
  ignored to prevent range-amplification abuse.
- Keep-alive connections and ordered HTTP pipelining with a deterministic
  connection state machine, per-connection request limits, and clock-driven idle
  and partial-request timeouts. The `--serve` CLI rejects `--idle-timeout`
  because its blocking stdin loop cannot advance an injected clock.
- Request-smuggling defenses: conflicting `Content-Length` values, simultaneous
  `Content-Length` and `Transfer-Encoding`, unsupported or repeated chunked
  codings, obsolete line folding, whitespace before a header colon, invalid
  header names, and control characters in header values are rejected.
  Chunked trailers are parsed and validated, and framing, routing, and
  connection headers such as `Content-Length`, `Transfer-Encoding`, `Host`, and
  `Connection` are forbidden in trailers. Chunk-size lines and decoded trailers
  obey `max_header_bytes`. Mixed CRLF/LF framing is rejected, while consistently
  LF-only input remains supported for the stdin adapter. A declared body length
  or chunk size that splits a multibyte UTF-8 character is reported as a fatal
  `invalid body encoding` parse error instead of raising from the byte decoder.
- JSON helpers that parse request bodies and build JSON responses with the
  correct content type.
- A demo router with `/`, `/health`, `/hello/:name`, and `POST /echo`.
- `serve_text` for pipelined request streams, `serve_connection` for persistent
  sessions, and a stdin/stdout adapter for replaying raw requests.
- A durable access journal in `json`, `common`, or `combined` format with
  byte-based rotation, line-length limits, load/verify/repair helpers, backup
  preservation, and recovery from a missing primary via the newest rotated copy.
- Checksummed connection-state snapshots that round-trip buffers, request
  counts, clocks, timeout fields, and errors; writes keep a `.bak` rollback
  copy, loads recover a valid backup, and corrupt or version-incompatible state
  is rejected instead of partially applied.
- A bounded cooperative scheduler with FIFO job ids, `max_concurrency`,
  `max_queue`, and `max_attempts`, plus retry handling restricted to
  idempotent methods and transient `500`/`502`/`503`/`504` responses.
- A deterministic circuit breaker with closed/open/half-open states and an
  injected clock, and `process_request_recovering`/`serve_text_*` helpers that
  expose `X-Recovery-Attempts` when a retry occurred.
- CLI completeness for hardening: `--version`, `--print-config`,
  `--log-verify`, `--log-repair`, `--log-max-line`, durable `--access-log`
  support for `--request` and `--serve`, `--state` persistence, `--recovery`,
  and `--max-connections`.

## Layout

```
apps/app-httpd/
  README.md
  rb.toml
  redblue.manifest
  src/app-httpd.rb              parser, router, static server, JSON helpers, CLI
  src/app-httpd.rbl             canonical Redblue entry point
  modules/AppHttpd.rb           import link for `rb test`
  src/modules/AppHttpd.rb       import link for running from `src/`
  tests/app-httpd_test.rb       deterministic unit and integration tests
  tests/app-httpd_slice3_test.rbl  Slice 3 hardening tests (canonical)
  tests/app-httpd_slice3_test.rb   `.rb` mirror for `rb test` discovery
  tests/app-httpd_slice3_edge_test.rbl  Slice 3 edge-case tests (canonical)
  tests/app-httpd_slice3_edge_test.rb   `.rb` mirror for `rb test` discovery
  tests/app-httpd_slice3_hardening_test.rbl  extra hardening tests (canonical)
  tests/app-httpd_slice3_hardening_test.rb   `.rb` mirror for `rb test` discovery
  tests/app-httpd_slice3_persistence_edge_test.rbl  persistence/recovery edge tests
  tests/app-httpd_slice3_persistence_edge_test.rb   `.rb` mirror for `rb test` discovery
  tests/app-httpd_slice3_recovery_edge_test.rbl  state recovery edge tests (canonical)
  tests/app-httpd_slice3_recovery_edge_test.rb   `.rb` mirror for `rb test` discovery
  tests/app-httpd_slice3_completeness_test.rbl   unmatched-helper and non-text guard tests
  tests/app-httpd_slice3_completeness_test.rb    `.rb` mirror for `rb test` discovery
  tests/fixtures/public/        static assets used by the tests
```

`src/app-httpd.rbl` is the canonical entry for new runs.  It imports the
implementation in `src/app-httpd.rb`, so existing `rb run src/app-httpd.rb`
commands and both module import links continue to work.

## Run

From `apps/app-httpd`:

```sh
rb run src/app-httpd.rbl --help
rb run src/app-httpd.rbl --request tests/fixtures/request.txt
rb run src/app-httpd.rbl --request tests/fixtures/request.txt --root tests/fixtures/public
rb run src/app-httpd.rbl --serve --root tests/fixtures/public
rb run src/app-httpd.rbl --serve --keep-alive --max-requests 100
rb run src/app-httpd.rbl --version
rb run src/app-httpd.rbl --print-config
rb run src/app-httpd.rbl --request tests/fixtures/request.txt --pipeline --access-log access.log
rb run src/app-httpd.rbl --request tests/fixtures/request.txt --access-log access.log --log-format combined
rb run src/app-httpd.rbl --serve --access-log access.log --log-limit 1048576 --log-backups 2 --state state.json --recovery 2 --max-connections 4
rb run src/app-httpd.rbl --log-verify access.log
rb run src/app-httpd.rbl --log-repair access.log --log-format json
```

`--request FILE` parses one raw HTTP request and prints the serialized response.
With `--pipeline` it processes every complete request in the file and appends
one access-journal record per response when `--access-log FILE` is present.
`--serve` reads a stream of HTTP requests from standard input and writes the
responses. With `--keep-alive` it uses the persistent-connection pipeline and
accepts `--max-requests N`; without that flag it keeps the original
line-oriented replay behaviour. Supplying `--access-log`, `--state`,
`--recovery N`, or `--max-connections N` selects the hardened adapter, which
journals each response, persists connection progress, retries idempotent
transient responses, and bounds cooperative work. The demo router is used by
both commands. The CLI rejects `--idle-timeout` in either mode because the
blocking stdin adapter has no nonblocking read or background timer; library
callers advance time deterministically with `connection_advance`.

Example request file:

```http
GET /hello/Ada HTTP/1.1
Host: example.test

```

Example response:

```http
HTTP/1.1 200 OK
Content-Type: application/json; charset=utf-8
Content-Length: 25
Server: app-httpd/0.1.0
Date: Sun, 06 Dec 2026 00:00:00 GMT

{"message":"Hello, Ada!"}
```

## Module API

```redblue
import AppHttpd

set parsed to AppHttpd.parse_request(raw_text)
if parsed.ok is yes then
    set response to AppHttpd.handle_request(router, parsed.request, "public")
    set wire to AppHttpd.serialize_response(response, parsed.request.method)
    say wire
end
```

Important functions:

| Function | Result |
| --- | --- |
| `parse_request(raw)` | `{ok, need_more, oversized, header_oversized, consumed, request, message}` |
| `parse_request_bounded(raw, max_body, max_header)` | parser with explicit `Content-Length`/chunked body and header limits |
| `parse_request_limited(raw, max_body)` | bounded parser using the default header limit |
| `parse_requests(raw)` | list of parse results for concatenated requests |
| `serialize_response(response, method)` | HTTP/1.1 wire text |
| `make_response(status, headers, body)` | response record |
| `text_response(status, body, type)` | text response record |
| `html_response(status, body)` | HTML response record |
| `json_response(status, value, headers)` | JSON response record |
| `empty_response(status)` | empty response record |
| `redirect_response(status, location)` | redirect response record |
| `header_get(headers, name)` | value or `nothing`, case-insensitive |
| `header_values(headers, name)` | all values for a header name |
| `header_join_values(headers, name)` | comma-joined values for a list-valued header |
| `header_tokens(headers, name)` | unique lowercase comma-separated tokens |
| `header_has_token(headers, name, token)` | `yes` or `no` |
| `header_add(headers, name, value)` | new header list |
| `header_set(headers, name, value)` | header list with one value |
| `header_remove(headers, name)` | header list without the named header |
| `normalize_path(path)` | collapsed absolute path |
| `percent_decode(text, plus)` | decoded text |
| `parse_query(query)` | list of `{name, value}` records |
| `query_value(pairs, name)` | value or `nothing` |
| `new_router(marker)` | empty router |
| `add_route(router, method, pattern, handler)` | router with one more route |
| `route_match(router, method, path)` | `{ok, route, params, allowed}` |
| `dispatch(router, request)` | response record |
| `handle_request(router, request, root)` | routed, static, or error response |
| `mime_type(path)` | content type |
| `resolve_static(root, path)` | `{ok, status, path, content_type}` |
| `serve_static(request, root)` | static response record, including conditionals and ranges |
| `combined_range_header(headers)` | combined `Range` value across repeated lines |
| `parse_ranges(value, total)` | `{ok, ranges, unsatisfiable}` |
| `range_response(request, body, type, etag)` | range response record or `nothing` |
| `content_range_header(start, finish, total)` | `Content-Range` value |
| `byte_slice_text(text, start, finish)` | inclusive byte slice |
| `etag_matches(header_value, etag)` | `yes` or `no` |
| `evaluate_conditionals(request, etag, method)` | `{handled, response}` |
| `new_connection(options)` | fresh connection state |
| `connection_feed(connection, text, router, root)` | updated connection and output |
| `connection_advance(connection, seconds)` | advance the injected clock and enforce timeouts |
| `serve_connection(raw, router, root, options)` | pipeline session summary |
| `serve_stdio_connection(router, root, options)` | persistent stdin adapter |
| `json_body(request)` | `{ok, value, message}` |
| `process_request(raw, router, root)` | `{ok, need_more, consumed, request, response, output, message}` |
| `serve_text(raw, router, root)` | `{output, count, errors}` |
| `line_stream_feed(buffer, line, router, root)` | `{buffer, output, count}` for one LF-delimited line |
| `serve_line_stream(lines, router, root)` | `{output, count}` over a list of LF-delimited lines |
| `serve_stdio(router, root)` | reads requests from standard input |
| `new_access_log(options)` | access-journal state with path/format/limits |
| `access_log_record(request, response, options)` | journal entry record |
| `access_log_line(entry, format)` | `json`, `common`, or `combined` line |
| `access_log_append(log, entry)` | `{ok, log, message}` append/rotate result |
| `access_log_load(path, options)` | `{ok, log, recovered, message}` |
| `access_log_verify(path, options)` | `{ok, valid, invalid, total, bytes, message}` |
| `access_log_repair(path, options)` | `{ok, valid, dropped, message}` |
| `access_log_stats(log)` | journal counters |
| `connection_snapshot(connection)` | serializable connection record |
| `connection_restore(snapshot, options)` | `{ok, connection, message}` |
| `save_connection_state(path, connection)` | `{ok, message}` |
| `load_connection_state(path)` | `{ok, connection, recovered, message}` |
| `verify_connection_state(path)` | `{ok, valid, message}` |
| `new_scheduler(options)` | bounded scheduler state |
| `scheduler_submit(scheduler, raw, options)` | queues complete requests |
| `scheduler_tick(scheduler, router, root)` | processes one bounded batch |
| `scheduler_drain(scheduler, router, root)` | drains queued/retried jobs |
| `scheduler_stats(scheduler)` | queue/completion/concurrency counters |
| `serve_scheduler(raw, router, root, options)` | submit/drain summary |
| `new_breaker(options)` | circuit-breaker state |
| `breaker_allow(breaker, clock)` | `{breaker, allowed}` |
| `breaker_record(breaker, success, clock)` | updated breaker |
| `breaker_snapshot(breaker)` | breaker counters |
| `process_request_recovering(raw, router, root, options)` | parse/route/retry result |
| `serve_text_recovering(raw, router, root, options)` | pipeline with recovery |
| `serve_text_collect(raw, router, root, options)` | pipeline plus per-request results |
| `serve_stdio_hardened(router, root, options)` | durable stdin adapter |
| `config_snapshot(marker)` | effective defaults as a record |
| `demo_router(marker)` | router for the built-in demo endpoints |
| `run_command(arguments)` | `{ok, output, message}` |
| `main(arguments)` | CLI entry point |

## Request and response records

A request is:

```redblue
{
    method: "GET",
    target: "/hello/Ada?name=Grace",
    path: "/hello/Ada",
    query: "name=Grace",
    query_params: [{name: "name", value: "Grace"}],
    version: "HTTP/1.1",
    headers: [{name: "Host", value: "example.test"}],
    body: "",
    params: [{name: "name", value: "Ada"}]
}
```

A response is:

```redblue
{
    status: 200,
    reason: "OK",
    headers: [{name: "Content-Type", value: "application/json; charset=utf-8"}],
    body: "{\"ok\":true}"
}
```

`serialize_response` drops headers with invalid names or control characters in
their values, and it strips framing headers that are illegal on bodyless
responses (`Content-Length` and `Transfer-Encoding` for `1xx`/`204`, and
`Transfer-Encoding` for `304`/`205`). It adds `Content-Length`, `Server`, and
`Date` headers where they apply. It omits the body for `HEAD`, `204`, `205`,
`304`, and `1xx` responses. `205 Reset Content` declares `Content-Length: 0`.

## Router example

```redblue
import AppHttpd

set greet to to(greet_request, greet_params)
    set greet_name to AppHttpd.query_value(greet_params, "name")
    give back AppHttpd.json_response(200, {message: "Hello, " + greet_name + "!"}, [])
end

set router to AppHttpd.new_router(0)
set router to AppHttpd.add_route(router, "GET", "/hello/:name", greet)

set parsed to AppHttpd.parse_request("GET /hello/Ada HTTP/1.1\r\nHost: example.test\r\n\r\n")
set response to AppHttpd.handle_request(router, parsed.request, nothing)
say AppHttpd.serialize_response(response, parsed.request.method)
```

A handler receives `(request, params)` and returns a response record. Route
parameters are also copied to `request.params`.

## Static assets

```redblue
set response to AppHttpd.serve_static(
    {method: "GET", path: "/assets/app.css", headers: [], body: "", params: []},
    "public"
)
```

The resolver serves `index.html` for directory URLs, tries `path/index.html`
and `path.html` when a file is missing, chooses a MIME type from the extension,
and rejects any path containing a `..` segment with `403 Forbidden`. Resolved
paths must remain lexically inside the configured root, and symlinked roots or
directory components are rejected instead of being followed. Responses carry a
SHA-256 `ETag` and `Accept-Ranges: bytes`.

Conditional requests support `If-Match` (412 when it fails) and `If-None-Match`
with comma-separated tags, weak `W/` tags, and `*` (304 for `GET`/`HEAD`, 412
for other methods). Range requests support single, open-ended, suffix, and
multiple ranges; they return `206` with `Content-Range` (single or multipart),
`416` when no range is satisfiable, and `If-Range` falls back to a full `200`
when the validator is stale.

## Persistent connections

```redblue
set session to AppHttpd.new_connection({
    max_requests: 100,
    idle_timeout: 75,
    request_timeout: 30,
    max_header_bytes: 65536,
    max_body_bytes: 1048576,
    clock: 0
})
set first to AppHttpd.connection_feed(session, raw_request_text, router, "public")
set later to AppHttpd.connection_advance(first.connection, 30)
if later.timed_out is yes then
    say later.reason
end
```

`connection_feed` consumes every complete request already buffered, emits
responses in request order, and leaves any incomplete tail in
`connection.buffer`. HTTP/1.1 connections stay alive unless the request sends
`Connection: close`; HTTP/1.0 requires `Connection: keep-alive`. The handler
adds the matching `Connection` response header and closes after
`max_requests`. Timeouts are driven by the explicit `clock` rather than wall
time so pipelines are deterministic and testable:

- `idle_timeout` closes a connection with no buffered bytes.
- `request_timeout` returns `408 Request Timeout` for an incomplete request.
- `max_header_bytes` bounds request headers plus chunk-size lines and trailers
  and produces `431`; `max_body_bytes` produces `413`; both close.
- Any request-smuggling parse failure produces `400`, closes the connection,
  and does not process the remaining ambiguous bytes.

`serve_connection(raw, router, root, options)` runs a whole pipeline and returns
`{output, count, errors, closed, keep_alive, buffered, requests, connection}`.

## Smuggling defenses

The request parser treats framing ambiguities as fatal. It rejects:

- both `Content-Length` and `Transfer-Encoding`;
- conflicting or non-integer `Content-Length` values (identical duplicates are
  accepted);
- `Transfer-Encoding` values other than exactly one `chunked` coding;
- obsolete line folding, whitespace before a header colon, invalid header-name
  tokens, and control characters in header values;
- malformed, folded, or framing/routing/connection trailers in chunked bodies;
- mixed CRLF and bare-LF line endings inside one request;
- missing, empty, or duplicate `Host` headers on HTTP/1.1 requests;
- control characters in the request target, and non-token request methods.

The parser preserves asterisk-form targets (`OPTIONS *`) and keeps the query
portion of absolute-form targets such as `GET http://example.test?x=1`.
Traversal is checked against the decoded, unnormalized path so encoded `..`
segments and backslash variants receive `403 Forbidden` before normalization.

This matches the defensive behaviour of the HTTP/1.1 parser used by `rb-proxy`.

## JSON requests

```redblue
set parsed to AppHttpd.json_body(request)
if parsed.ok is yes then
    say json.stringify({received: parsed.value})
else
    say parsed.message
end
```

`POST /echo` in the demo router parses the JSON body and returns it as
`{"ok": true, "received": ...}`. Invalid or empty JSON produces a `400`
response.

## Durable access journal

```redblue
set log to AppHttpd.new_access_log({
    path: "access.log",
    format: "json",
    limit_bytes: 1048576,
    backups: 2,
    max_line: 8192
})
set appended to AppHttpd.access_log_append(log, AppHttpd.access_log_record(request, response, {clock: 1}))
set verified to AppHttpd.access_log_verify("access.log", {format: "json"})
```

Each line is one JSON object, a common-log line, or a combined-log line.
`limit_bytes: 0` disables rotation, `backups: 0` deletes the current journal on
rotation, and `max_line` rejects an oversized line before it is written.
`access_log_load` recovers a missing primary from `FILE.1`; `access_log_verify`
reports `valid`/`invalid`/`total` counts; `access_log_repair` atomically
rewrites only valid lines and leaves `FILE.bak` when a primary existed. Records
strip CR/LF and replace double quotes so a hostile request target cannot forge
a new journal line.

## Persistent connection state

```redblue
set save to AppHttpd.save_connection_state("state.json", connection)
set loaded to AppHttpd.load_connection_state("state.json")
if loaded.ok is yes then
    set connection to loaded.connection
end
```

State is a versioned JSON envelope with a SHA-256 checksum. Writes keep a
`FILE.bak` copy of the previous valid primary, and a corrupt or missing primary
is restored from that backup. `load_connection_state` never applies an
unsupported version or a checksum mismatch; callers can use
`verify_connection_state` to check a file without changing it.

## Cooperative scheduling and recovery

```redblue
set scheduler to AppHttpd.new_scheduler({max_concurrency: 4, max_queue: 1024, max_attempts: 2})
set submitted to AppHttpd.scheduler_submit(scheduler, raw_request_stream, {})
set tick to AppHttpd.scheduler_tick(submitted.scheduler, router, nothing)
set drained to AppHttpd.scheduler_drain(tick.scheduler, router, nothing)
```

A tick processes at most `max_concurrency` FIFO jobs. A retryable transient
response is re-queued only for `GET`, `HEAD`, `PUT`, `DELETE`, `OPTIONS`, or
`TRACE`, and only until `max_attempts`. `process_request_recovering` provides
the same policy for one request and adds `X-Recovery-Attempts` when a retry
occurred. `serve_text_recovering` and `serve_text_collect` apply it to a
pipeline; `serve_scheduler` submits and drains a complete stream. The scheduler
is cooperative and deterministic, not a thread pool; see HTTPD-010.

The circuit breaker starts closed, opens after `threshold` failures, blocks
until `reset_seconds` elapse, then allows a half-open probe; a success closes it
and a failure reopens it. All transitions use an injected clock.

## Tests

From `apps/app-httpd`:

```sh
rb test
```

The suite covers request-line, header, body, chunked, and content-length
parsing; incomplete and malformed requests; path normalization and traversal
detection; query and percent decoding; header helpers; response serialization;
`HEAD`/`204`/`304` body suppression; router matching, parameters, wildcards,
`HEAD` fallback, `405` and `404` handling; handler errors; static index,
extension, MIME, traversal, `ETag`, conditional, single-range, multipart-range,
`416`, and `If-Range` behavior; repeated conditional and range header lines;
range-amplification limits; HTTP-version and fragment handling;
non-terminal wildcard matching; static `405` responses; JSON request handling;
pipelined streams; smuggling rejection; chunk size-line and trailer limits;
symlinked-directory rejection; `205` and `Date` serialization; connection
keep-alive, `Connection` tokens, request limits, header/body limits, and
injected-clock timeouts; the demo router end to end; CLI request replay; and
the rejected `--idle-timeout` CLI option.

Slice 3 adds `tests/app-httpd_slice3_test.rbl` and its byte-identical `.rb`
mirror. They cover journal formats, append/load/rotation, missing-primary
recovery, corrupt-line repair, overlong-line rejection, checksummed state
round-trips, backup recovery without clobbering a good backup, FIFO scheduler
batching and queue bounds, idempotent-only retries, recovery headers, breaker
states, CLI version/config/verify/repair/pipeline behavior, log-max-line
validation, and option rejection.

`tests/app-httpd_slice3_edge_test.rbl` and its byte-identical `.rb` mirror add
edge-case coverage for configuration introspection, the demo handlers,
malformed header/query records, encoded and backslash traversal spellings,
response status normalization and header filtering, disabled and empty
journals, scheduler queue bounds, connection-state tampering and backup
recovery, CLI missing/bad/conflicting option values, range parsing boundaries,
and recovery of malformed or partial requests. Because Redblue evaluates both
operands of `and`/`or`, option and path guards use nested checks so a value of
the wrong type (for example `limit_bytes: "x"`, `clock: nothing`, or a
non-record header entry) is ignored or reported instead of raising.

`tests/app-httpd_slice3_hardening_test.rbl` and its `.rb` mirror add nested
guard coverage for non-text request streams and scheduler submissions,
all-invalid journal repair, and missing or tampered connection-state files.
`tests/app-httpd_slice3_persistence_edge_test.rbl` and its `.rb` mirror validate
`common`/`combined` journal syntax during verify/repair, exact `max_line`
boundaries, append/rotation backup contents, and defensive restoration of
malformed persisted connection fields. `access_log_verify` and
`access_log_repair` now parse plain-text journal shapes instead of accepting any
non-blank line, while JSON journals still require an object per line.

`tests/app-httpd_slice3_recovery_edge_test.rbl` and its `.rb` mirror add
recovery-state coverage. Breaker, scheduler, access-journal, and connection
records are normalized from missing or malformed fields instead of raising, a
failed half-open breaker probe reopens until the reset window elapses, oversized
connection snapshots and non-record saves are refused, overlong journal records
are reported as invalid while valid entries still load, disabled journals stay
in memory, rotated journals repair idempotently, pipelines stop cleanly at a
malformed request, and the CLI verifies and repairs both empty and rotated
journals.

`tests/app-httpd_slice3_completeness_test.rbl` and its `.rb` mirror close the
remaining helper gaps. They cover greedy wildcard backtracking and empty
parameter captures through route matching, and assert that byte, text, header,
target, MIME, chunk-decoding, method-token, and reason-phrase helpers reject or
neutralize non-text arguments rather than raising. The same tests pinned the
defensive guards now present in `take_bytes`, `take_bytes_checked`,
`hex_value`, `split_whitespace`, `split_header_lines`, `find_header_end`,
`absolute_target_tail`, `parse_header_line`, `header_declared_length`,
`decode_chunked_limited`, and `mime_type`.

## Core limitations

The Redblue standard library exposes an HTTP client (`network.get` and
`network.post`) but no TCP listener, bind, or accept API. `app-httpd` therefore
implements the HTTP protocol and a stdin/stdout adapter rather than binding a
port. Redblue also has no newline-free stdout writer, so `--serve` writes each
response with `console.log`. There is no file `stat`/mtime API, so the static
server uses content hashes for conditional requests instead of
`Last-Modified`/`If-Modified-Since`. There is also no selectable readiness or
timer API, so live connections cannot be reaped by a background timer; the
connection state machine enforces idle and request timeouts against an injected
clock. Arbitrary binary byte ranges are limited by the text-only file API, and
a full-file read of a non-UTF-8 asset returns `500` because `files.read` is
UTF-8-only. The files API exposes no `lstat`, `readlink`, or `realpath`, so
final-component file symlinks cannot be distinguished from regular files;
directory-component and root links are rejected when observable. There is no
`fsync` for durable journal or state writes, no file locking or exclusive
create for multi-process writers, no pre-read size or streaming read for
journals and state, no directory-creation API, and no keyed MAC to authenticate
state. The hardened stdin adapter also has no explicit EOF signal, so it treats
blank reads as end-of-stream. The CLI cannot return a non-zero process status.
These gaps are recorded as `HTTPD-001` through `HTTPD-014` in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` and `docs/ledger/app-httpd.md`.
