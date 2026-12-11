# app-caddy-lite

`app-caddy-lite` is a pure-Redblue, single-process HTTP server core with a
small Caddyfile-like declarative configuration. It parses requests, matches
host/path routes, serves static files from configured roots, and builds
reverse-proxy upstream requests. It is deliberately deterministic: the caller
feeds request text and receives response text, and graceful shutdown is driven
by an explicit clock instead of wall time.

## Features

- Declarative config parser for host blocks, `root`, `file_server`,
  `reverse_proxy`, `route`/`handle` blocks, `static`, `respond`, `redirect`,
  `access_log`, `index`, and `graceful_timeout`.
- Deterministic route precedence:
  1. exact host, then wildcard host (`*.example.test`), then `*`;
  2. exact path, then longest prefix (`/assets/*`), then `:param`, then `*`;
  3. exact method (with `GET` covering `HEAD`) before `*`;
  4. earlier declaration wins when specificity is equal.
- Static serving with index fallback, extension fallback, MIME detection,
  `ETag`, `Last-Modified`, `If-Match`, `If-None-Match`,
  `If-Modified-Since`, and `If-Range`.
- Single, open-ended, suffix, and multipart byte ranges with `206` and `416`
  responses.
- Safe path normalization that rejects decoded `..` segments such as
  `..%2f`, backslash traversal, absolute lexical paths outside the root, and
  symlinked directory components or roots.
- Reverse-proxy request construction (`Host`, `X-Forwarded-For`,
  `X-Forwarded-Proto`) plus deterministic replay/transport injection for
  tests and offline operation.
- Access logging in `json`, `common`, or `combined` format with line
  sanitization.
- Graceful shutdown state machine: `SIGTERM`, `SIGINT`, and `SIGQUIT` stop
  accepting, existing in-flight requests are drained, and a configurable
  `graceful_timeout` forces exit when the deadline passes.

## Layout

```
apps/app-caddy-lite/
  README.md
  rb.toml
  redblue.manifest
  src/app-caddy-lite.rbl          canonical CLI entry point
  src/modules/caddy_lite.rbl      implementation module
  modules/CaddyLite.rbl           import link for `rb test`
  modules/caddy_lite.rbl          import link used by the CLI entry
  tests/app-caddy-lite_test.rbl   deterministic unit and integration tests
  tests/fixtures/                 static roots, symlink escapes, config, request
```

## Run

From `apps/app-caddy-lite`:

```sh
rb run src/app-caddy-lite.rbl --help
rb run src/app-caddy-lite.rbl --version
rb run src/app-caddy-lite.rbl --print-config
rb run src/app-caddy-lite.rbl --check --config tests/fixtures/Caddyfile
rb run src/app-caddy-lite.rbl --config tests/fixtures/Caddyfile --request tests/fixtures/request.txt
rb run src/app-caddy-lite.rbl --root tests/fixtures/root --request tests/fixtures/request.txt
rb run src/app-caddy-lite.rbl --config tests/fixtures/Caddyfile --serve
```

`--serve` reads a request stream from standard input (via `/dev/stdin` when
available, otherwise line-oriented `input()`). `--request FILE` answers every
complete request in the file. `--access-log FILE` and `--log-format` enable
durable access entries during replay or serving.

## Configuration

```caddyfile
example.test {
    root ./public
    index index.html
    graceful_timeout 20
    file_server
    reverse_proxy /api/* http://127.0.0.1:9000
    reverse_proxy /api/special http://127.0.0.1:9001
    route /assets/* {
        static ./public/assets
    }
    route /health {
        respond 200 healthy
    }
}

*.example.test {
    respond 200 wildcard-host
}

* {
    respond 404 not-found
}
```

Addresses may be `host`, `host:port`, `:port`, `*`, or absolute URLs. A site
with `root` and no explicit catch-all static route gets an implicit
`file_server` fallback. `reverse_proxy` accepts one or more upstreams; the
first is used unless `upstream_index` is supplied to the request handler.

## Module API

```redblue
import CaddyLite

set config to CaddyLite.config_from_file("Caddyfile")
set parsed to CaddyLite.parse_request("GET /assets/app.css HTTP/1.1\r\nHost: example.test\r\n\r\n")
set response to CaddyLite.handle_request(config, parsed.request, {})
say CaddyLite.serialize_response(response, parsed.request.method)
```

Useful functions:

| Function | Result |
| --- | --- |
| `parse_config(text)` | `{ok, sites, routes, options, errors, message}` |
| `config_from_file(path)` | parsed config or a descriptive error |
| `default_config(root)` | one catch-all static route |
| `select_route(routes, method, host, path)` | winning route, params, score rules |
| `parse_request(raw)` | parsed request, completeness, and parser errors |
| `handle_request(config, request, options)` | routed/static/proxy response |
| `serve_static(request, root, options)` | static response with conditionals and ranges |
| `resolve_static(root, path, options)` | containment and file resolution |
| `mime_type(path)` | content type |
| `parse_ranges(value, total)` / `range_response(...)` | byte-range handling |
| `evaluate_conditionals(...)` | conditional request response |
| `build_proxy_request(request, route, options)` | upstream request record |
| `proxy_response(route, request, options)` | proxied response via transport/replay |
| `new_server(config, options)` | graceful server state |
| `server_accept` / `server_complete` / `server_signal` | in-flight tracking |
| `server_drain` / `server_tick` | deadline-driven drain result |
| `new_access_log` / `access_log_record` / `access_log_append` | access journal |
| `serve_text(server, raw, options)` | pipeline processing |
| `run_command(arguments)` / `main(arguments)` | CLI entry |

### Reverse-proxy injection

```redblue
set config to CaddyLite.parse_config("example.test {\n  reverse_proxy /api/* http://api\n}\n")
set request to CaddyLite.parse_request("GET /api/x HTTP/1.1\r\nHost: example.test\r\n\r\n").request
set replay to [{path: "/api/x", upstream: "http://api", method: "GET", response: CaddyLite.text_response(200, "ok", "text/plain")}]
set response to CaddyLite.handle_request(config, request, {replay: replay})
```

`options.transport` may be a function `(upstream_request, route)` returning a
response record. `options.replay` / `options.proxy_responses` provide a
deterministic list keyed by `path`, `upstream`, and `method`. Without either,
an unrouted proxy request returns `502 Bad Gateway`.

### Conditional metadata

Redblue has no `stat`/mtime API. `Last-Modified` is taken from, in order:

1. `options.last_modified` (a number of Unix seconds);
2. `options.metadata`, a list of `{path, mtime}` records;
3. a `<file>.meta` sidecar such as `{"mtime": 1704067200}`.

When none is available, the response still carries an `ETag` and supports
`If-None-Match`, but it has no `Last-Modified` and therefore cannot evaluate
`If-Modified-Since` for that file.

### Graceful shutdown

```redblue
set server to CaddyLite.new_server(config, {graceful_timeout: 10})
set first to CaddyLite.server_accept(server, request)
set server to first.server
set stopped to CaddyLite.server_signal(server, "SIGTERM")
set server to stopped.server
set state to CaddyLite.server_drain(server)       // waiting
set server to CaddyLite.server_complete(server, first.id, response).server
set done to CaddyLite.server_drain(server)        // stopped, exit_code 0
```

If requests are still in flight when `clock - shutdown_started >=
graceful_timeout`, `server_drain` reports `forced: yes`, `timed_out: yes`, and
`exit_code: 1`.

## Tests

From `apps/app-caddy-lite`:

```sh
rb test
```

The suite covers path decoding and encoded traversal, MIME types, request
parsing, config parsing, host/wildcard/path/param precedence, declaration-order
tie breaks, index and extension fallback, `HEAD`, single/suffix/open/multipart
ranges, `416`, `If-None-Match`, `If-Match`, `If-Modified-Since`, `If-Range`,
relative and absolute directory-symlink escapes, reverse-proxy request building
and replay, access-log formats and sanitization, SIGTERM draining, forced
timeout, pipeline serving, and CLI version/config/check/replay behavior.

## Core limitations

Redblue exposes no TCP listener, bind/accept, signal delivery, `stat`/mtime,
`lstat`, `readlink`, `realpath`, or streaming file API. The implementation
therefore models the listener and signals deterministically, uses content
`ETag`s plus optional mtime metadata, and rejects directory symlinks when the
path APIs make the link observable. A final-component file symlink such as
`public/leak.txt -> /etc/passwd` is indistinguishable from a regular file with
the available APIs; this and the other gaps are recorded as
`[BLOCKED_BY_CORE]` in `docs/ledger/app-caddy-lite.md`.
