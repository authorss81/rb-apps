# app-httpd

`app-httpd` is a pure-Redblue HTTP/1.1 micro web router, static asset server,
and JSON request handler. It implements the HTTP wire format as ordinary text
in and text out: parse a request, match a route, serve a file from a document
root, and serialize a response without needing a live network listener.

## Features

- HTTP/1.1 request parser for the request line, headers, query string, and
  body.
- `Content-Length` and `Transfer-Encoding: chunked` request bodies, including
  chunk extensions and trailers.
- Percent-decoding for paths and query strings, plus absolute-form request
  targets such as `http://host/path`.
- Router with static segments, `:name` parameters, `*name` wildcards,
  `ANY`/`*` method routes, and automatic `HEAD` to `GET` fallback.
- `405 Method Not Allowed` responses with an `Allow` header when a path exists
  for another method.
- Static asset server with index-file resolution, extension fallback, MIME
  types, `ETag`/`If-None-Match` conditional requests, and directory-traversal
  rejection.
- JSON helpers that parse request bodies and build JSON responses with the
  correct content type.
- A demo router with `/`, `/health`, `/hello/:name`, and `POST /echo`.
- `serve_text` for pipelined request streams and a stdin/stdout adapter for
  replaying raw requests.

## Layout

```
apps/app-httpd/
  README.md
  rb.toml
  redblue.manifest
  src/app-httpd.rb              parser, router, static server, JSON helpers, CLI
  modules/AppHttpd.rb           import link for `rb test`
  src/modules/AppHttpd.rb       import link for running from `src/`
  tests/app-httpd_test.rb       deterministic unit and integration tests
  tests/fixtures/public/        static assets used by the tests
```

## Run

From `apps/app-httpd`:

```sh
rb run src/app-httpd.rb --help
rb run src/app-httpd.rb --request tests/fixtures/request.txt
rb run src/app-httpd.rb --request tests/fixtures/request.txt --root tests/fixtures/public
rb run src/app-httpd.rb --serve --root tests/fixtures/public
```

`--request FILE` parses one raw HTTP request and prints the serialized response.
`--serve` reads a stream of HTTP requests from standard input and writes the
responses. The demo router is used by both commands.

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
| `parse_request(raw)` | `{ok, need_more, consumed, request, message}` |
| `parse_requests(raw)` | list of parse results for concatenated requests |
| `serialize_response(response, method)` | HTTP/1.1 wire text |
| `make_response(status, headers, body)` | response record |
| `text_response(status, body, type)` | text response record |
| `html_response(status, body)` | HTML response record |
| `json_response(status, value, headers)` | JSON response record |
| `empty_response(status)` | empty response record |
| `redirect_response(status, location)` | redirect response record |
| `header_get(headers, name)` | value or `nothing`, case-insensitive |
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
| `serve_static(request, root)` | static response record |
| `json_body(request)` | `{ok, value, message}` |
| `process_request(raw, router, root)` | `{ok, need_more, consumed, request, response, output, message}` |
| `serve_text(raw, router, root)` | `{output, count, errors}` |
| `serve_stdio(router, root)` | reads requests from standard input |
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

`serialize_response` always adds `Content-Length` and a `Server` header. It
omits the body for `HEAD`, `204`, `304`, and `1xx` responses while keeping the
declared content length.

## Router example

```redblue
import AppHttpd

set greet to to(greet_request, greet_params)
    set greet_name to AppHttpd.query_value(greet_params, "name")
    give back AppHttpd.json_response(200, {message: "Hello, " + greet_name + "!"}, [])
end

set router to AppHttpd.new_router(0)
set router to AppHttpd.add_route(router, "GET", "/hello/:name", greet)

set parsed to AppHttpd.parse_request("GET /hello/Ada HTTP/1.1\r\n\r\n")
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
and rejects any path containing a `..` segment with `403 Forbidden`. Responses
carry a SHA-256 `ETag`; a matching `If-None-Match` request receives `304 Not
Modified`.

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
extension, MIME, traversal, and `ETag` behavior; JSON request handling;
pipelined streams; the demo router end to end; and the CLI request replay.

## Core limitations

The Redblue standard library exposes an HTTP client (`network.get` and
`network.post`) but no TCP listener, bind, or accept API. `app-httpd` therefore
implements the HTTP protocol and a stdin/stdout adapter rather than binding a
port. Redblue also has no newline-free stdout writer, so `--serve` writes each
response with `console.log`. There is no file `stat`/mtime API, so the static
server uses content hashes for conditional requests instead of
`Last-Modified`/`If-Modified-Since`. These gaps are recorded as `HTTPD-001`,
`HTTPD-002`, and `HTTPD-003` in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.
