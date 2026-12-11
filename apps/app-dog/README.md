# app-dog

`app-dog` is a pure-Redblue DNS lookup CLI with a dig-style record table,
machine-readable JSON, retry/backoff, truncation fallback, protocol selection,
and deterministic offline fixtures.

```text
$ rb run src/app-dog.rbl net.example.test A AAAA --json
$ rb run src/app-dog.rbl net.example.test MX --protocol https
$ rb run src/app-dog.rbl net.example.test TXT --no-color
```

## Features

- A, AAAA, MX, TXT, NS, SOA, CNAME (and numeric/other types as `\# len HEX`)
- DNS wire query and response codec with compression-pointer decoding
- Aligned `NAME TYPE CLASS TTL DATA` tables with optional ANSI type colors
- `app-dog/v1` JSON output for one or many types
- Configurable resolver, protocol, timeout hint, retries, and exponential
  backoff with a cap
- UDP truncation detection with a TCP retry fallback
- Distinct usage, SERVFAIL, NXDOMAIN, timeout, decode, truncation, and
  transport-blocked statuses
- Deterministic in-process fixture resolver for every supported record type

## Protocols and transport

Redblue v0.16 exposes no UDP, TCP, or TLS socket API. `app-dog` therefore keeps
transport behind an injectable function `transport(request)` that returns either
`{ok: yes, wire: [bytes]}` or `{ok: yes, json: record}`. The built-in transport
supports DNS-over-HTTPS JSON through `network.get` (default
`https://dns.google/resolve`). Raw `udp`, `tcp`, and `tls` requests report
`[BLOCKED_BY_CORE]` unless a transport is injected; the test suite injects the
local fixture resolver in `src/modules/app_dog_fixtures.rbl`.

## Usage

```text
rb run src/app-dog.rbl NAME [TYPE ...] [options]
```

| Option | Description |
| --- | --- |
| `-t, --type TYPE` | Record type; repeatable (`A`, `AAAA`, `MX`, `TXT`, `NS`, `SOA`, `CNAME`) |
| `-p, --protocol NAME` | `udp` (default), `tcp`, `tls`/`dot`, or `https`/`doh` |
| `-r, --resolver VALUE` | Resolver `host:port`, `@host:port`, bracketed IPv6, or DoH URL |
| `--timeout SECONDS` | Per-attempt timeout hint (default 5) |
| `--retries N` | Additional attempts after the first (default 1) |
| `--retry-delay MS` | First retry delay in milliseconds (default 200) |
| `--max-backoff MS` | Maximum retry delay in milliseconds (default 2000) |
| `--tcp-fallback` / `--no-tcp-fallback` | Retry truncated UDP answers over TCP (default on) |
| `--id N` | Fixed 16-bit query id (default derived from the clock) |
| `-j, --json` | Print JSON instead of the table |
| `--color[=MODE]` | `auto` (default), `always`, or `never` |
| `--no-color`, `--plain` | Disable ANSI color |
| `--quiet` | Suppress stderr diagnostics |
| `-h, --help`, `-V, --version` | Help and version |

## Text output

```text
;; app-dog 0.1.0
;; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 62089
;; flags: qr rd ra; QUERY: 1, ANSWER: 2, AUTHORITY: 0, ADDITIONAL: 0
;; protocol: udp, resolver: 1.1.1.1:53, attempts: 1
;; QUESTION SECTION:
;net.example.test.  IN  A
NAME               TYPE  CLASS  TTL  DATA
;; ANSWER SECTION:
net.example.test.  A     IN     300  192.0.2.10
net.example.test.  A     IN     300  192.0.2.11
```

Color is enabled only when stdout is a terminal (detected through
`/proc/self/fdinfo/1`) unless `--color=always` or `--color=never` is given.

## JSON schema (`app-dog/v1`)

A single type prints one object. Multiple types print
`{"schema": "app-dog/v1", "results": [ ... ]}`.

```json
{
  "schema": "app-dog/v1",
  "query": {
    "name": "net.example.test",
    "type": "A",
    "class": "IN",
    "protocol": "udp",
    "resolver": "1.1.1.1:53",
    "id": 62089
  },
  "status": "ok",
  "exit_code": 0,
  "rcode": 0,
  "rcode_text": "NOERROR",
  "flags": {
    "authoritative": true,
    "truncated": false,
    "recursion_desired": true,
    "recursion_available": true
  },
  "counts": {"question": 1, "answer": 2, "authority": 0, "additional": 0},
  "sections": {
    "question": [{"name": "net.example.test.", "type_num": 1, "type": "A", "class_num": 1, "class": "IN"}],
    "answer": [
      {"name": "net.example.test.", "type_num": 1, "type": "A", "class_num": 1, "class": "IN", "ttl": 300, "data": "192.0.2.10", "section": "answer", "preference": null, "target": "", "txt": [], "soa": null}
    ],
    "authority": [],
    "additional": []
  },
  "records": [],
  "attempts": 1,
  "fallback": null,
  "retry_delays": [],
  "message": "",
  "warnings": []
}
```

`records` is the concatenation of the answer, authority, and additional
sections in that order. TTLs are always integers. MX records also expose
`preference` and `target`; TXT records expose `txt`; SOA records expose a `soa`
object.

## Exit statuses

Redblue has no process-exit API, so `cli_run` returns the intended status in
`exit_code`; `main` prints the matching diagnostic and the entry point raises an
assertion message for a non-zero status when the runtime reports it. The
statuses are:

| Code | Meaning |
| --- | --- |
| 0 | Success (`NOERROR`) |
| 1 | Usage error (name, type, option, resolver, protocol) |
| 2 | `SERVFAIL` |
| 3 | `NXDOMAIN` |
| 4 | Timeout |
| 6 | DNS/protocol decode error or other rcode |
| 7 | Truncated answer without a usable TCP fallback |
| 8 | Transport blocked or unavailable (`[BLOCKED_BY_CORE]`) |

## Fixtures and tests

`src/modules/app_dog_fixtures.rbl` is a deterministic in-process resolver for
`net.example.test` (all record types), `missing.example.test` (NXDOMAIN with an
authority SOA), `fail.example.test` (SERVFAIL then success), `slow.example.test`
(timeout then success), `trunc.example.test` (UDP TC=1 then full TCP answer),
`http.example.test` (DoH JSON), and `bad.example.test` (malformed wire). It
threads runtime state through transport responses so retries, counts, and
fallback behavior are observable.

Run the suite from this directory:

```text
rb test tests/app-dog_test.rbl
```

See `docs/ledger/app-dog.md` for app-specific core gaps.
