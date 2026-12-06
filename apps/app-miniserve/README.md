# app-miniserve

`app-miniserve` is a pure-Redblue single-binary static file server. It speaks
HTTP/1.1 as ordinary text in and text out: parse requests, serve files and
directories, accept uploads, answer byte ranges, and validate TLS policy/PEM
material without needing a live network listener.

Redblue v0.12 has no TCP listener or TLS terminator, so the CLI reads requests
from standard input and writes responses to standard output. TLS policy,
certificate/key validation, ClientHello/SNI inspection, and HTTP-to-HTTPS
redirects are implemented so the same binary can run behind a front proxy that
performs TLS termination.

## Features

- HTTP/1.1 parser for request lines, headers, query strings, and bodies.
  `Content-Length` and chunked bodies are supported, including chunk
  extensions and trailers.
- Request-smuggling defenses against conflicting `Content-Length` /
  `Transfer-Encoding`, duplicate lengths, folded headers, invalid names, and
  control characters.
- Configurable header and body limits. Oversized headers produce `431`,
  oversized bodies produce `413`, and incomplete requests are reported
  without consuming partial input.
- Static file serving with index-file resolution, extension fallback
  (`/about` -> `about.html`), MIME types, `ETag` conditional requests,
  `Cache-Control: no-cache`, and `Accept-Ranges`.
- Directory listings with escaped names, directories-first sorting, human
  sizes, parent links, hidden-file filtering, and an upload form only when
  uploads are enabled.
- Traversal and symlinked-directory rejection using lexical normalization and
  the core path APIs. Final-component file symlinks cannot be detected; reads
  follow them and writes go through them (see MS-004).
- Uploads are disabled by default; enable `PUT`, `POST`, and `DELETE` with
  `--uploads` or `{uploads: yes}`.
- Pipelined stdin work stops after `max_requests` complete requests (default
  `100`) and reports `request limit reached` instead of draining without
  bound.
- Byte ranges for `start-end`, `start-`, and suffix forms, including
  multipart `206 Partial Content` responses and `416 Range Not Satisfiable`
  responses.
- Uploads through `PUT`, raw `POST`, `multipart/form-data` `POST`, and
  `DELETE`, with size limits, filename sanitization, incremental multipart
  parsing with a part cap, and lexical document-root containment checks.
- TLS configuration validation for PEM framing/base64, certificate DER
  structure, private-key parsing, certificate/key public-key matching, and
  certificate validity dates, plus minimum/maximum version policy,
  ClientHello parsing with SNI and supported-version extraction, and `308`
  redirects to HTTPS. Certificate-chain trust is not evaluated and no TLS
  handshake is performed.
- CLI modes for replaying one request, serving stdin, listing a directory,
  validating TLS material, and parsing a captured ClientHello.

## Layout

```
apps/app-miniserve/
  README.md
  rb.toml
  redblue.manifest
  src/app-miniserve.rb              CLI, options, request pipeline
  src/modules/miniserve_text.rb     text, byte, path, and URL helpers
  src/modules/miniserve_http.rb     HTTP parsing, response, ranges, conditionals
  src/modules/miniserve_files.rb    static files, listings, uploads, MIME types
  src/modules/miniserve_tls.rb      TLS policy, ClientHello, redirects
  modules/*.rb                      import links used by `rb test`
  tests/app-miniserve_test.rb       deterministic unit and integration tests
  tests/fixtures/                   static, listing, upload, and TLS fixtures
```

## Run

From `apps/app-miniserve`:

```sh
rb run src/app-miniserve.rb --help
rb run src/app-miniserve.rb --request request.txt --root tests/fixtures/public
rb run src/app-miniserve.rb --serve --root public --uploads
rb run src/app-miniserve.rb --list public
rb run src/app-miniserve.rb --tls-check --tls-cert cert.pem --tls-key key.pem
rb run src/app-miniserve.rb --client-hello hello.bin
```

`--request FILE` replays one raw HTTP request. `--serve` reads HTTP from
standard input and writes responses to standard output. `--uploads` enables
uploads (they are disabled by default) and `--no-uploads` disables them
explicitly. `--redirect-tls` turns plain HTTP replay or stdin requests into
`308` redirects. `--list DIR` prints the generated listing HTML. `--tls-check`
validates certificate/key structure, matching keys, validity dates, and the
version window. `--client-hello FILE` prints parsed SNI metadata from a
captured TLS record.

Example request file:

```http
GET /index.html HTTP/1.1
Host: example.test

```

## Tests

```sh
rb test
```

The suite covers text/header helpers, parsing, chunked bodies, smuggling
defenses, limits, response serialization, conditionals, ranges, static
resolution, directory listings, traversal and symlink rejection, uploads,
multipart forms, TLS configuration, ClientHello parsing, redirects, options,
and every CLI mode, including strict unsigned `Content-Length`, request caps,
multipart part caps, TLS negative cases, upload opt-in, HTTPS redirects, and
documented final-component symlink read/write behavior.

## Module API

```redblue
import MiniServe

set result to MiniServe.serve_text(raw_http_text, {root: "public"})
say result.output
```

| Function | Result |
| --- | --- |
| `default_options(marker)` | default option record |
| `new_options(options)` | merged option record |
| `serve_request(request, options)` | response record |
| `serve_static(request, root)` | static response record |
| `serve_static_with(request, root, options)` | static response with options |
| `directory_listing(request, root)` | listing response record |
| `upload(request, root)` | upload response record |
| `tls_config(options)` | validated TLS configuration |
| `tls_redirect_response(host, path)` | `308` redirect response |
| `parse_client_hello(data)` | parsed ClientHello metadata |
| `looks_like_tls(data)` | `yes` or `no` |
| `error_response(status, message)` | text error response |
| `process_request(raw, options)` | one parsed and served request |
| `drain_buffer(raw, options)` | batch of complete requests plus leftover bytes |
| `serve_text(raw, options)` | pipelined request summary; stops at `max_requests` |
| `serve_connection(raw, options)` | connection alias for `serve_text` |
| `serve_lines(lines, options)` | line-oriented request summary |
| `serve_stdio(options)` | stdin/stdout adapter |
| `run_command(arguments)` | `{ok, output, message}` |
| `main(arguments)` | CLI entry point |

Helper modules (`MiniServeText`, `MiniServeHttp`, `MiniServeFiles`,
`MiniServeTls`) export the lower-level parsers, header helpers, range helpers,
MIME map, listing builder, upload handlers, and TLS validation routines. The
`MiniServe` module re-exports those helpers, so callers can use
`MiniServe.parse_request`, `MiniServe.header_get`, `MiniServe.mime_type`, and
similar functions directly.

## Core limitations

See `docs/ledger/app-miniserve.md` for the per-app `[BLOCKED_BY_CORE]` ledger.
