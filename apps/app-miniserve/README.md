# app-miniserve

`app-miniserve` is a pure-Redblue, single-binary static file server. It speaks
HTTP/1.1 as ordinary text in and text out: parse a request, resolve a file or
directory under a document root, serve index files, generate a safe directory
listing, accept uploads, answer conditional and byte-range requests, and
serialize the response.

The same library powers a deterministic stdin/stdout adapter, so request
replay, pipelining, tests, and demos work without a live network listener.

## Features

- Static files with MIME types, `ETag` validators, `Accept-Ranges: bytes`, and
  `Cache-Control: no-cache`.
- Directory URLs without a trailing slash redirect with `301`. Directories with
  an index file serve it; other directories render a listing or return `403`
  when listings are disabled.
- Directory listings are sorted with directories first, hide dotfiles unless
  enabled, percent-encode links, escape HTML and attributes, show file sizes,
  and include a parent link plus an upload form when uploads are enabled.
- Security headers on every response: `X-Content-Type-Options: nosniff`,
  `X-Frame-Options: DENY`, and `Referrer-Policy: no-referrer`. Listings also
  send a restrictive `Content-Security-Policy`.
- Conditional requests with `If-Match`, `If-None-Match`, weak tags, the `*`
  wildcard, and `If-Range`.
- Single, open-ended, suffix, and multipart byte ranges, including `206` and
  `416` responses. Oversized range sets are ignored to prevent range
  amplification, and a range that would split a UTF-8 character falls back to a
  full `200` response rather than emitting a truncated `206`.
- Multipart and raw uploads through `POST`/`PUT`, with configurable size limits,
  overwrite protection, duplicate-name rejection, and path-traversal checks.
  Multipart batches are preflighted and staged before commit, so conflicts or
  write errors leave existing files untouched.
- TLS configuration validation for PEM certificate and key files, with an
  explicit `[BLOCKED_BY_CORE]` result for starting a live TLS listener.
- Keep-alive connections, ordered pipelining, request limits, header/body
  limits, and clock-driven idle/request timeouts.

## Layout

```
apps/app-miniserve/
  README.md
  rb.toml
  redblue.manifest
  src/app-miniserve.rb              parser, static server, uploads, TLS, CLI
  modules/AppMiniserve.rb           import link for `rb test`
  src/modules/AppMiniserve.rb       import link for running from `src/`
  tests/app-miniserve_test.rb       deterministic unit and integration tests
  tests/fixtures/                   static, listing, upload, TLS and request data
```

## Run

From `apps/app-miniserve`:

```sh
rb run src/app-miniserve.rb --help
rb run src/app-miniserve.rb --request tests/fixtures/request.txt --root tests/fixtures/public
rb run src/app-miniserve.rb --serve --root tests/fixtures/public
rb run src/app-miniserve.rb --serve --root tests/fixtures/public --keep-alive --max-requests 100
rb run src/app-miniserve.rb --serve --root tests/fixtures/public --upload --overwrite
rb run src/app-miniserve.rb --check-tls --tls-cert tests/fixtures/tls/cert.pem --tls-key tests/fixtures/tls/key.pem
```

`--request FILE` replays one raw HTTP request and prints the serialized
response. `--serve` reads requests from standard input and writes responses.
`--keep-alive` selects the persistent-connection pipeline and accepts
`--max-requests N`; without it, `--serve` uses the line-oriented replay loop.

Example raw request:

```http
GET /about.txt HTTP/1.1
Host: example.test

```

Example response:

```http
HTTP/1.1 200 OK
Content-Type: text/plain; charset=utf-8
ETag: "d96dd82b5cd861b1263fafa76d2f28c8b958a25665c4bc635dc1ea3d29558cc8"
Accept-Ranges: bytes
Cache-Control: no-cache
X-Content-Type-Options: nosniff
X-Frame-Options: DENY
Referrer-Policy: no-referrer
Content-Length: 16
Server: app-miniserve/0.2.0
Date: Sun, 06 Dec 2026 00:00:00 GMT

about miniserve
```

## Server options

| Option | Default | Meaning |
| --- | --- | --- |
| `listing` | `yes` | Render directory listings when no index file exists. |
| `uploads` | `no` | Accept multipart and raw uploads. |
| `hidden` | `no` | Include dotfiles in directory listings. |
| `overwrite` | `no` | Allow uploads to replace existing files. |
| `max_upload_bytes` | `16777216` | Maximum decoded upload size per request. |
| `index` | `index.html` | Index filename used for directory URLs. |
| `tls` | `no` | Request TLS; live serving is blocked by core. |
| `tls_cert` | `nothing` | PEM certificate chain path. |
| `tls_key` | `nothing` | PEM private key path. |

CLI flags map directly to these options: `--listing`/`--no-listing`,
`--upload`/`--no-upload`, `--hidden`, `--overwrite`, `--max-upload-bytes N`,
`--index NAME`, `--tls`, `--tls-cert FILE`, and `--tls-key FILE`.

## Static files

```redblue
set response to AppMiniserve.serve_static(
    {method: "GET", path: "/assets/app.css", headers: [], body: "", params: []},
    "public"
)
```

Use `serve_static_options(request, root, options)` when listings, uploads, or
custom index names are needed. The resolver rejects any path containing a `..`
segment with `403`, keeps resolved paths lexically inside the document root,
and rejects symlinked roots or directory components when the core path APIs
make the link observable.

## Directory listings

A directory without an index file becomes an HTML listing. Entries are sorted
with directories first, links are percent-encoded, names and attributes are
HTML-escaped, and dotfiles are hidden unless `hidden: yes`. Listings are capped
at `MAX_LISTING_ENTRIES` (10000) entries.

## Uploads

Multipart uploads post to a directory URL; raw uploads use `PUT /dir/name` or
`POST /dir/name`. The server returns `201` with a JSON body on success, `409`
when a file exists and overwrite is disabled, `413` when the upload limit is
exceeded, `404` for a missing target directory, and `400` for malformed
multipart bodies or unsafe names. Duplicate filenames in one multipart request
are rejected.

## TLS

TLS configuration validation reads both PEM files, checks for certificate and
private-key markers, and rejects encrypted private keys. Live TLS serving is
not possible with the current Redblue standard library:

```
[BLOCKED_BY_CORE] MINISERVE-TLS-001
```

`--check-tls` validates the configuration and prints its status. `--serve
--tls` validates the files and then exits with the blocker instead of
pretending to serve TLS. See `docs/ledger/app-miniserve.md`.

## Module API

```redblue
import AppMiniserve

set parsed to AppMiniserve.parse_request(raw_text)
if parsed.ok is yes then
    set router to AppMiniserve.server_router({listing: yes, uploads: yes})
    set response to AppMiniserve.handle_request(router, parsed.request, "public")
    say AppMiniserve.serialize_response(response, parsed.request.method)
end
```

Important app-specific functions:

| Function | Result |
| --- | --- |
| `default_server_options(marker)` | default listing/upload/index options |
| `normalize_server_options(source)` | normalized options record |
| `server_router(options)` | router carrying server options |
| `security_headers(headers)` | headers with the three security defaults |
| `resolve_static(root, path)` | `{ok, status, path, content_type, is_dir}` |
| `serve_static(request, root)` | static response with conditionals and ranges |
| `serve_static_options(request, root, options)` | static response using server options |
| `directory_listing(request, dir, url, options)` | HTML listing response |
| `percent_encode(text)` | percent-encoded link text |
| `safe_upload_name(name)` | `{ok, name, message}` after validation |
| `multipart_boundary(content_type)` | boundary or `nothing` |
| `parse_multipart_limited(body, boundary, max)` | `{ok, parts, oversized, message}` |
| `upload_directory_for(path, root)` | `{ok, dir, message}` |
| `upload_write_part(dir, name, content, root, options)` | `{ok, status, name, message}` |
| `handle_upload(request, root, options)` | upload response |
| `load_tls_config(cert, key)` | `{ok, enabled, message, cert_path, key_path}` |
| `tls_capability(marker)` | `{available, code, message}` |
| `tls_status_text(cert, key)` | validation status text |
| `parse_server_options(arguments, start)` | `{ok, root, keep, tls_requested, options, max_requests}` |
| `run_command(arguments)` | `{ok, output, message}` |

The HTTP parser, serializer, header helpers, conditional/range helpers,
connection state machine, and stream adapters are shared with `app-httpd`; see
that app's README for the full protocol API.

## Tests

From `apps/app-miniserve`:

```sh
rb test
```

The suite covers percent encoding, HTML escaping, traversal rejection, headers,
serialization, MIME types, index resolution and redirects, listings, XSS
escaping and hidden files, empty directories, disabled listings, security
headers, `HEAD`, ETags and conditionals, ranges and `416`, range amplification,
multipart and raw uploads, overwrite and validation errors, TLS configuration,
CLI behavior, pipelining, line-stream helpers, and method handling.

## Core limitations

- `[BLOCKED_BY_CORE] MINISERVE-TLS-001`: Redblue has no TCP listener, bind, or
  accept API and no TLS serving API. TLS files can be validated but a live TLS
  listener cannot be started.
- There is no newline-free stdout writer, so `--serve` writes each response
  with `console.log`.
- There is no file `stat`/mtime API; file sizes are obtained by reading content
  and conditional requests use SHA-256 content hashes rather than
  `Last-Modified`/`If-Modified-Since`.
- There is no selectable readiness or timer API, so live connections cannot be
  reaped by a background timer; the connection state machine enforces idle and
  request timeouts against an injected clock.
- Arbitrary binary uploads and byte ranges are limited by the text-only file
  API. A full-file read of a non-UTF-8 asset returns `500`, and a range slice
  that would split a UTF-8 character is ignored so the full file is served.
- The files API exposes no `lstat`, `readlink`, or `realpath`, so final-file
  symlinks cannot be distinguished from regular files; directory-component and
  root links are rejected when observable.
- The CLI cannot return a non-zero process status.
