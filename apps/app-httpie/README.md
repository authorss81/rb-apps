# app-httpie

An HTTPie-style command-line HTTP client written in pure Redblue. It parses the
HTTPie request DSL, prepares HTTP/1.1 request bytes, executes through an
injectable transport, follows redirects, and formats JSON, HTML, or raw
responses.

The implementation is split into four modules:

- `src/modules/httpie_parser.rbl` parses methods, URLs, headers, query strings,
  JSON/form fields, raw JSON values, file uploads, authentication, and flags.
- `src/modules/httpie_transport.rbl` prepares bodies and headers, builds
  request wire bytes, parses response wire bytes (including chunked bodies),
  follows redirects, and provides scripted, streaming, and live transports.
- `src/modules/httpie_format.rbl` pretty-prints JSON and renders responses and
  prepared requests, with optional ANSI color.
- `src/modules/httpie_core.rbl` implements the CLI flow, usage/version output,
  dry runs, and the internal exit-code model.

## Usage

Run from `apps/app-httpie`:

```sh
rb run src/app-httpie.rbl GET http://example.test/users
rb run src/app-httpie.rbl POST http://example.test/items name=Ada age:=42
rb run src/app-httpie.rbl GET http://example.test/search q==redblue page==2
rb run src/app-httpie.rbl POST http://example.test/upload title=demo file@README.md
rb run src/app-httpie.rbl GET http://example.test/secure --auth alice:secret
rb run src/app-httpie.rbl POST http://example.test/items name=Ada --dry-run
```

The method may be omitted, in which case `GET` is used. Method names are
case-insensitive and may be `GET`, `POST`, `PUT`, `DELETE`, `PATCH`, `HEAD`, or
`OPTIONS`.

## Request DSL

| Item | Meaning |
| --- | --- |
| `Header:value` | Add a request header. `Header:` removes an earlier header. |
| `key==value` | Add a URL query parameter. |
| `key=value` | Add a JSON field, or a form field when `-f` is used. |
| `key:=json` | Add a raw JSON value such as `age:=42` or `enabled:=true`. |
| `upload@file` | Add a multipart file upload. |

For example:

```sh
rb run src/app-httpie.rbl POST http://api.test/items \
  Content-Type:application/json \
  q==active \
  name=Ada \
  age:=42
```

This sends `POST /items?q=active` with a JSON body containing `name` and `age`.

## Options

| Option | Description |
| --- | --- |
| `--timeout SECONDS` | Set the timeout hint. A `ms` suffix is accepted. |
| `--auth USER:PASS` | Use basic authentication. |
| `--auth TOKEN` | Use bearer authentication when there is no colon. |
| `--auth-type basic\|bearer` | Force an authentication scheme. |
| `-f`, `--form` | Send fields as `application/x-www-form-urlencoded`. |
| `--max-redirects N` | Set the redirect limit (default `10`). |
| `--follow`, `--no-follow` | Enable or disable redirect following. |
| `--format MODE` | Select `auto`, `json`, `html`, `raw`, or `text` output. |
| `--color[=MODE]`, `--no-color` | Select `auto`, `always`, or `never` color. |
| `--pretty`, `--raw`, `--json`, `--html` | Output-format shortcuts. |
| `--body TEXT`, `--data TEXT` | Add a raw request body. |
| `--method METHOD` | Set or override the method. |
| `--dry-run` | Print the prepared request without sending it. |
| `-v`, `--verbose` | Include prepared headers in dry runs. |
| `--check-status` | Return internal exit code `1` for HTTP status `>= 400`. |
| `-h`, `--help` | Show usage. |
| `-V`, `--version` | Show the version. |

## Transports

`httpie_core.run_with_transport(args, transport)` accepts:

- A scripted transport from `httpie_transport.scripted_transport(responses)`.
  Each response is selected by the request's redirect count, so redirect
  chains are deterministic.
- A raw stream transport from
  `httpie_transport.stream_transport(sender)`. The sender receives complete
  prepared request bytes and returns complete response bytes.
- A function that accepts a request record and returns either a response record
  or a response body string.
- `nothing` for the live default transport.

The live default uses `network.get`/`network.post` for simple unauthenticated
GET and POST calls. Because that API returns only a response body, the client
synthesizes a `200 OK` response for live calls. Status codes, response headers,
redirects, custom headers, auth, streaming, and real timeout enforcement require
an injected transport or the missing core APIs listed in
`docs/ledger/app-httpie.md`.

## Formatting

JSON responses are pretty-printed when the content type or body shape indicates
JSON. HTML and plain text are rendered as raw text. ANSI color is opt-in through
`--color` or `--color=always`; `--no-color` disables it.

## Exit status

The library returns an internal `exit_code`:

- `0` for success, help, and version.
- `1` for transport failures and `--check-status` failures.
- `2` for invalid request syntax.

Redblue exposes no process-exit API, so the `rb run` wrapper itself always exits
`0`; inspect the returned record or the printed `Error:` line. See
`docs/ledger/app-httpie.md`.

## Development

Run from `apps/app-httpie`:

```sh
rb test tests/app-httpie_test.rbl
rb run src/app-httpie.rbl --help
```

Run the acceptance gate from the ops checkout:

```sh
ops-core/verify.sh app-httpie target-repo
```

The deterministic tests cover parsing, malformed input, flag normalization,
auth, JSON/form/multipart request bodies, response parsing, chunked responses,
GET/POST/PUT/DELETE execution, redirects and limits, output formatting, exit
codes, and transport failures.
