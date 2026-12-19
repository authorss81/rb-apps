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
- Configurable header, body, target, and request limits. Oversized headers
  produce `431`, oversized bodies produce `413`, oversized request targets
  produce `414`, and incomplete requests are reported without consuming
  partial input.
- `Expect: 100-continue` is accepted; unsupported or duplicate expectations
  produce `417` and close the connection. Successful responses set
  `Connection: close` or `Connection: keep-alive` from the request policy.
- Baseline security headers (`X-Content-Type-Options`, `X-Frame-Options`,
  `Referrer-Policy`) are added to every serialized response unless explicitly
  overridden. The serializer ignores caller `Content-Length` and
  `Transfer-Encoding`, recomputes framing from the emitted body bytes, and uses
  only validated internal integer metadata for bodyless `HEAD`/`304` responses.
- `OPTIONS` reports the allowed methods whether or not uploads are enabled.
- Static file serving with index-file resolution, extension fallback
  (`/about` -> `about.html`), MIME types, `ETag` conditional requests,
  `Cache-Control: no-cache`, and `Accept-Ranges`.
- Directory listings with escaped names, one-pass directories-first sorting,
  human sizes, parent links, hidden-file filtering, content `ETag` conditional
  requests, capped size lookups on large directories, and an upload form only
  when uploads are enabled.
- Directory redirects preserve the query string and URL-escape the path.
- Decoded request paths reject control bytes, and encoded traversal segments
  are treated as `403`.
- Traversal, symlink, and special-file rejection using lexical normalization
  plus per-component `path.lstat` checks. Directory symlinks, final-component
  file symlinks, special files, and missing intermediates fail closed with
  `403`; a validation-to-use swap race remains until core exposes
  descriptor-relative no-follow opens (see MS-004).
- Uploads are disabled by default; enable `PUT`, `POST`, and `DELETE` with
  `--uploads` or `{uploads: yes}`.
- Pipelined stdin work stops after `max_requests` complete requests (default
  `100`) and reports `request limit reached` instead of draining without
  bound.
- Byte ranges for `start-end`, `start-`, and suffix forms, including
  multipart `206 Partial Content` responses and `416 Range Not Satisfiable`
  responses. Overlapping ranges are coalesced, total range bytes are capped,
  `HEAD` computes range metadata without building a body, multipart boundaries
  use a bounded uniqueness probe, and ranges that would split a UTF-8 code
  point or cover invalid UTF-8 bytes fail closed.
- Uploads through `PUT`, raw `POST`, `multipart/form-data` `POST`, and
  `DELETE`, with size limits, filename sanitization, byte-exact linear-time
  multipart parsing with a part cap and invalid-UTF-8 rejection, and
  fail-closed `path.lstat` document-root containment checks.
- Crash-safe upload writes that stage bytes in a unique sibling `.ms-tmp-*`
  file with `files.create_exclusive`, check the commit target with `path.lstat`,
  journal the intent when configured, and rename into place so readers never
  observe a half-written upload (`--atomic-uploads` remains accepted as a
  compatibility flag). Journal failures surface `500` without committing the
  staged file, restore prior contents/remove torn new journal files after
  partial-write failures, and journal append/repair/compact share the sidecar
  lock and stale-lock recovery.
- Optional checksummed upload journal (`--journal FILE` / `--state FILE`) that
  appends one SHA-256 record for every `PUT`, raw `POST`, multipart part, and
  `DELETE` without inserting blank lines. Journals are verified with
  `--journal-check`, repaired with `--journal-repair`, summarized with
  `--journal-summary`, and compacted with `--journal-compact` (optionally
  retaining only the newest N valid records with `--journal-keep N`). Repair
  and compaction are sidecar-locked and preserve a `.bak` copy.
- Durable access journal with `json`, `common`, and `combined` formats,
  size-based rotation with numeric backups, memory caps, missing-primary
  recovery from `FILE.1`, corrupt-line repair with a `.bak` copy, and
  `--access-log-check`, `--access-log-repair`, `--access-log-summary`, and
  `--access-log-rotate` CLI modes. `--access-log FILE` records one entry per
  served response.
- Checksummed server-state snapshots with bounded counters, atomic writes,
  `.bak` rollback recovery, and `--state-check`/`--state-repair` validation.
- A bounded cooperative request scheduler with FIFO job ids, configurable
  concurrency and queue limits, idempotent-only retries for `500`/`502`/`503`/
  `504`, and drain/stat helpers.
- A deterministic circuit breaker with closed/open/half-open states driven by
  an injected clock, plus `--breaker-status` introspection.
- Idempotent request recovery helpers (`process_request_recovering`,
  `serve_text_recovering`, and `serve_text_collect`) that retry transient
  failures without repeating `POST` uploads.
- Production resilience primitives: a fractional-refill token-bucket limiter
  with bounded retry hints, a TTL/entry-capped idempotency replay cache keyed
  by method/target/body SHA-256, and a graceful-shutdown guard that bounds
  active work, stops admitting new requests, and reports drain completion.
  All use injected clocks so concurrency and recovery behavior stays
  deterministic in tests.
- Durable option files with a SHA-256 envelope. `--write-config FILE` writes
  the fully merged options atomically, `--check-config FILE` validates a file,
  and `--config FILE` loads it before later command-line flags override it.
- Single-instance lock support (`--lock FILE` while serving, plus
  `--lock-status FILE`). Locks are checksummed JSON records with PID, token,
  and creation time; stale owners are reclaimed when `/proc/<pid>` is gone.
- Stale temporary-file recovery with `--recover DIR`, which walks a bounded
  directory tree and removes `.ms-tmp-*` files left by interrupted atomic
  writes without touching live uploads.
- TLS configuration validation for PEM framing/base64, certificate DER
  structure, private-key parsing, certificate/key public-key matching, and
  certificate validity dates (including ASN.1 UTC offsets), plus a
  minimum/maximum version policy limited to TLS 1.2/1.3, ClientHello parsing
  with SNI and supported-version extraction, and `308` redirects to HTTPS.
  Redirects require a configured canonical `--public-host`, reject unknown or
  unsafe host values, and URL-escape the redirect path. Certificate-chain trust
  is not evaluated and no TLS handshake is performed.
- CLI modes for replaying one request, serving stdin, listing a directory,
  validating TLS material, and parsing a captured ClientHello, with flags for
  body/header/request limits, canonical public host, and HTTPS redirect
  control.

## Layout

```
apps/app-miniserve/
  README.md
  rb.toml
  redblue.manifest
  src/app-miniserve.rbl             canonical entry wrapper (delegates to .rb)
  src/app-miniserve.rb              CLI, options, request pipeline
  src/modules/miniserve_text.rb     text, byte, path, and URL helpers
  src/modules/miniserve_http.rb     HTTP parsing, response, ranges, conditionals
  src/modules/miniserve_files.rb    static files, listings, uploads, MIME types
  src/modules/miniserve_tls.rb      TLS policy, ClientHello, redirects
  src/modules/miniserve_state.rbl   atomic writes, journals, config, locks
  src/modules/miniserve_ops.rbl     access logs, snapshots, scheduler, breaker
  src/modules/miniserve_resilience.rbl
                                    rate limiting, replay dedupe, graceful drain
  modules/*.rbl, modules/*.rb       import links used by `rb test`
  tests/app-miniserve_test.rb       deterministic unit and integration tests
  tests/app-miniserve_hardening_test.rbl
                                    persistence, lock, recovery, CLI edge cases
  tests/app-miniserve_slice3_ops_test.rbl
                                    access logs, snapshots, scheduling, breaker
  tests/app-miniserve_resilience_test.rbl
                                    rate limiting, replay dedupe, graceful drain
  tests/fixtures/                   static, listing, upload, recovery, and TLS
                                    fixtures
```

## Run

From `apps/app-miniserve`:

```sh
rb run src/app-miniserve.rb --help
rb run src/app-miniserve.rb --request request.txt --root tests/fixtures/public
rb run src/app-miniserve.rb --serve --root public --uploads
rb run src/app-miniserve.rb --request request.txt --redirect-tls --public-host example.test
rb run src/app-miniserve.rb --list public
rb run src/app-miniserve.rb --tls-check --tls-cert cert.pem --tls-key key.pem
rb run src/app-miniserve.rb --client-hello hello.bin
rb run src/app-miniserve.rb --write-config server.conf --root public --uploads --journal uploads.journal
rb run src/app-miniserve.rb --check-config server.conf
rb run src/app-miniserve.rb --config server.conf --serve
rb run src/app-miniserve.rb --journal-check uploads.journal
rb run src/app-miniserve.rb --journal-repair uploads.journal
rb run src/app-miniserve.rb --journal-summary uploads.journal
rb run src/app-miniserve.rb --journal-compact uploads.journal --journal-keep 1000
rb run src/app-miniserve.rb --request request.txt --access-log access.log --log-format combined
rb run src/app-miniserve.rb --access-log-check access.log
rb run src/app-miniserve.rb --access-log-summary access.log
rb run src/app-miniserve.rb --access-log-repair access.log
rb run src/app-miniserve.rb --access-log-rotate access.log --log-backups 2
rb run src/app-miniserve.rb --state-check state.json
rb run src/app-miniserve.rb --state-repair state.json
rb run src/app-miniserve.rb --defaults
rb run src/app-miniserve.rb --breaker-status
rb run src/app-miniserve.rb --recover public
rb run src/app-miniserve.rb --lock-status /tmp/app-miniserve.lock
```

`--request FILE` replays one raw HTTP request. `--serve` reads HTTP from
standard input and writes responses to standard output. `--uploads` enables
uploads (they are disabled by default) and `--no-uploads` disables them
explicitly. `--atomic-uploads` chooses staged write-and-rename uploads and
`--journal FILE` records every mutation in a checksummed append-only journal.
`--redirect-tls` turns plain HTTP replay or stdin requests into `308`
redirects when `--public-host HOST` names the canonical HTTPS host; an unset
or mismatched host is rejected. `--list DIR` prints the generated listing
HTML. `--tls-check` validates certificate/key structure, matching keys,
validity dates, and the version window. `--client-hello FILE` prints parsed
SNI metadata from a captured TLS record. `--write-config`, `--check-config`,
`--journal-check`, `--journal-repair`, `--journal-summary`,
`--journal-compact`, `--access-log-check`, `--access-log-repair`,
`--access-log-summary`, `--access-log-rotate`, `--state-check`,
`--state-repair`, `--defaults`, `--breaker-status`, `--recover`,
`--lock-status`, and `--config` cover persistence and recovery operations
without a live socket. Compaction rewrites only valid records and can cap a
journal to the newest N entries. Access log rotation keeps numbered backups
and repairs recover a missing primary from `FILE.1`. The scheduler and circuit
breaker expose cooperative concurrency and failure isolation without OS
threads.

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
multipart part caps, TLS negative cases, upload opt-in, HTTPS redirects, baseline security headers, `OPTIONS`,
`Expect` handling, connection policy, decoded-path control/traversal
rejection, query-preserving directory redirects, listing conditionals,
request-target limits, CLI limit flags, unsafe TLS redirect hosts, and
final-component symlink read/write/delete rejection. The hardening suite
adds atomic-write and recovery coverage, journal round-trip/tamper/repair,
compaction and retention-window cases, record-cap and oversized-line edges,
append recovery after a truncated tail, oversized-record rejection,
config checksum/format/version validation, live/stale/malformed/future-version
lock handling, journaled upload/delete integration, journal-failure responses,
and CLI config/journal/summary/compact/recovery/lock workflows. The Slice 3
operations suite adds access-log formats, append/load/verify/rotate/repair and
missing-primary recovery, checksummed state snapshots with backup recovery,
breaker transitions, bounded scheduler queues and drains, idempotent recovery
pipelines, and CLI defaults/access-log/state/breaker modes with malformed-input
guards. The resilience suite covers fractional token-bucket refill, rejection
and refund edges, deterministic replay fingerprints, TTL expiry and entry
eviction, graceful drain state transitions, active-work limits, and a composed
rate-limit/dedupe/shutdown pipeline.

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
| `tls_redirect_response(host, path)` | `308` redirect response without canonical-host enforcement |
| `tls_redirect_response_allowed(host, path, allowed_host)` | `308` only when `host` matches the canonical host |
| `parse_client_hello(data)` | parsed ClientHello metadata |
| `looks_like_tls(data)` | `yes` or `no` |
| `error_response(status, message)` | text error response |
| `options_response(options)` | `204` OPTIONS response with `Allow` |
| `path_has_control(text)` | `yes` when a decoded path has control bytes |
| `expect_is_acceptable(headers)` | `yes` for absent or single `100-continue` |
| `host_is_safe(host)` | `yes` for redirect-safe host values |
| `atomic_write(path, text)` | stage text in a sibling file and rename it |
| `journal_record(op, path, body)` | checksummed upload/delete journal record |
| `journal_append(path, record)` | append one journal record |
| `journal_load(path, options)` | load valid records with corruption counts |
| `journal_verify(path, options)` | verify journal checksums |
| `journal_repair(path, options)` | drop corrupt records and keep a `.bak` |
| `journal_compact(path, options)` | rewrite valid records with an optional newest-N window |
| `journal_summary(entries)` | count journal operations and bytes |
| `config_write(path, data)` | write a checksummed atomic config file |
| `config_read(path)` | validate and load a config file |
| `acquire_lock(path)` | best-effort single-instance lock acquisition |
| `release_lock(path, token)` | release a lock owned by this process |
| `lock_status(path)` | report lock existence, liveness, and staleness |
| `recover_temps(root, options)` | remove bounded stale `.ms-tmp-*` files |
| `new_access_log(options)` | access journal state with path/format/limits |
| `access_log_record(request, response, options)` | access journal entry record |
| `access_log_append(log, entry)` | append one access journal line with rotation |
| `access_log_load(path, options)` | load entries and recover a missing primary |
| `access_log_verify(path, options)` | verify access journal records |
| `access_log_repair(path, options)` | drop corrupt lines and keep a `.bak` |
| `access_log_rotate(log)` | rotate an access journal with numeric backups |
| `access_log_stats(log)` | access journal counters |
| `new_server_state(marker)` | default checksummed server-state record |
| `server_state_save(path, state)` | atomically save a state snapshot |
| `server_state_load(path)` | load a snapshot and recover a `.bak` |
| `server_state_verify(path)` | verify a state snapshot envelope |
| `server_state_repair(path)` | rewrite a valid snapshot and keep a `.bak` |
| `new_scheduler(options)` | bounded cooperative scheduler state |
| `scheduler_submit(scheduler, raw, options)` | queue complete requests in FIFO order |
| `scheduler_tick(scheduler, options)` | process one bounded scheduler batch |
| `scheduler_drain(scheduler, options)` | drain queued and retried jobs |
| `scheduler_stats(scheduler)` | queue/completion/retry counters |
| `serve_scheduler(raw, options)` | submit and drain a complete request stream |
| `new_breaker(options)` | circuit-breaker state with an injected clock |
| `breaker_allow(breaker, clock)` | ask whether a request may proceed |
| `breaker_record(breaker, success, clock)` | record success or failure |
| `breaker_snapshot(breaker)` | circuit-breaker introspection record |
| `process_request_recovering(raw, options)` | parse/serve with idempotent retries |
| `serve_text_recovering(raw, options)` | pipeline with recovery attempts |
| `new_limiter(options)` | token-bucket rate limiter state |
| `limiter_allow(limiter, cost, clock)` | consume tokens or return a retry hint |
| `limiter_refund(limiter, cost)` | return tokens after a failed operation |
| `new_dedupe(options)` | TTL/entry-capped replay cache |
| `dedupe_fingerprint(method, target, body)` | SHA-256 idempotency key |
| `dedupe_lookup(cache, key, clock)` | find a cached response or count a miss |
| `dedupe_store(cache, key, response, clock)` | store a replayable response |
| `new_shutdown(options)` | graceful-shutdown guard state |
| `shutdown_begin(guard, clock)` | stop admitting requests and start draining |
| `shutdown_acquire(guard)` / `shutdown_release(guard, clock)` | bounded active-work accounting |
| `shutdown_status(guard)` | accepting/active/completed/drain introspection |
| `config_snapshot(marker)` | effective defaults for CLI introspection |
| `process_request(raw, options)` | one parsed and served request |
| `drain_buffer(raw, options)` | batch of complete requests plus leftover bytes |
| `serve_text(raw, options)` | pipelined request summary; stops at `max_requests` |
| `serve_connection(raw, options)` | connection alias for `serve_text` |
| `serve_lines(lines, options)` | line-oriented request summary |
| `serve_stdio(options)` | stdin/stdout adapter |
| `run_command(arguments)` | `{ok, output, message}` |
| `main(arguments)` | CLI entry point |

Helper modules (`MiniServeText`, `MiniServeHttp`, `MiniServeFiles`,
`MiniServeTls`, `MiniServeState`, `MiniServeOps`, `MiniServeResilience`) export
the lower-level parsers, header helpers, range helpers, MIME map, listing
builder, upload handlers, TLS validation routines, persistence/lock
primitives, and rate-limit/replay/drain controls. The `MiniServe` module
re-exports those helpers, so callers can use `MiniServe.parse_request`,
`MiniServe.header_get`, `MiniServe.mime_type`, `MiniServe.config_read`, and
similar functions directly.

## Core limitations

See `docs/ledger/app-miniserve.md` for the per-app `[BLOCKED_BY_CORE]` ledger.

HTTP request/header parsing, chunk framing/trailers, and multipart framing
enforce strict CRLF line endings; LF-only or mixed line endings are rejected.
`serve_stdio` reads raw stdin bytes via `files.read("/dev/stdin")` and writes
exact serialized bytes with `print`, so CRLF framing is preserved byte-for-byte
and invalid UTF-8 fails closed. Multipart delimiter scanning is linear-time
over bytes, static/upload path confinement walks components with fail-closed
`path.lstat` checks, and temporary-file recovery is root-confined.
