# api_tester

`api_tester` is a pure-Redblue HTTP request runner, response formatter, and
assertion suite. It reads a JSON suite (or a single `--url` request), executes
each request through the Redblue `network` module, pretty-prints JSON response
bodies, and checks declarative assertions.

## Features

- Run a suite of GET and POST requests from a JSON file.
- Run a one-off request with `--url`, `--method`, `--data`, and repeatable
  `--assert` flags.
- Pretty-print JSON response bodies with stable two-space indentation.
- Assert against the whole body, raw body length, or a JSON path such as
  `json.items[0].name`.
- Report per-request and per-assertion pass/fail results as text, JSON, TAP, or
  JUnit XML. Baseline comparison markers are included in every format and in
  the written output file.
- Persist reports, rolling history, and baselines with checksummed JSON-lines
  history, atomic backups, corrupt-file quarantine, and recovery from `.bak`.
  Requested output, history, or `--update-baseline` write failures fail the run.
- Detect flaky requests and regressions against a saved baseline using stable
  request keys, so reordering or inserting requests does not hide regressions.
- Validate URLs as text with an `http`/`https` scheme and reject embedded
  whitespace or control characters before any network call.
- Plan request batches with `--concurrency`, and retry transient failures with
  `--retries` and `--retry-delay`.
- Filter by name/URL or tag, cap work with `--max-requests`, stop early with
  `--fail-fast`, and plan without network calls with `--dry-run`.
- Deterministic test suite with injected fake transports; no live network is
  required for `rb test`.

## Layout

```
apps/api_tester/
  README.md
  redblue.manifest
  rb.toml
  src/api_tester.rb              ApiTester orchestration, CLI, and entry point
  src/main.rb                    small alternate entry point
  src/modules/api_requests.rb    request parsing, suite loading, transport
  src/modules/api_assertions.rb  path resolution and assertion operators
  src/modules/api_format.rb      JSON pretty printing and report rendering
  src/modules/api_runner.rb      filtering, batching, retries, suite execution
  src/modules/api_state.rb       persistence, history, baselines, locks, recovery
  modules/                       import surface for tests and the entry point
  tests/api_tester_test.rb       unit and integration tests
  tests/api_tester_hardening_test.rb  persistence, retry, CLI, and format tests
  tests/api_tester_fixtures.rb   deterministic fake transports
```

`import ApiRequests`, `import ApiAssertions`, `import ApiFormat`, `import
ApiRunner`, `import ApiState`, and `import ApiTester` resolve through the
`modules/` directory. The `src/modules/` directory also exposes CamelCase names
so `rb run src/api_tester.rb` can resolve the same modules.

## Run

From `apps/api_tester`:

```sh
rb run src/api_tester.rb suite.json
rb run src/api_tester.rb suite.json --json
rb run src/api_tester.rb --url https://example.com/health
rb run src/api_tester.rb --url https://example.com/items --method POST --data '{"name":"x"}'
rb run src/api_tester.rb --url https://example.com/items --assert body contains example
rb run src/api_tester.rb suite.json --format junit
rb run src/api_tester.rb suite.json --tag smoke --fail-fast --max-requests 20
rb run src/api_tester.rb suite.json --retries 2 --retry-delay 0.5 --concurrency 4
rb run src/api_tester.rb suite.json --output report.json --history history.jsonl
rb run src/api_tester.rb suite.json --baseline baseline.json --update-baseline
rb run src/api_tester.rb suite.json --baseline baseline.json
rb run src/api_tester.rb suite.json --list
rb run src/api_tester.rb suite.json --dry-run
```

## CLI options

| Option | Description |
| --- | --- |
| `suite.json` | JSON suite file; omit when using `--url`. |
| `--url URL` | Run a single request. |
| `--method METHOD` | Request method; defaults to `GET`. Only with `--url`. |
| `--data DATA`, `-d` | Request body. Only with `--url`. |
| `--assert PATH OP VALUE` | Repeatable inline assertion. Only with `--url`. |
| `--json` | Shorthand for `--format json`. |
| `--format text\|json\|tap\|junit` | Output format. |
| `--output PATH`, `-o` | Atomically write the report, keeping `PATH.bak`. |
| `--history PATH` | Append a checksummed history entry and prune old entries. |
| `--baseline PATH` | Compare against a saved report; recovers a corrupt primary from `.bak`. |
| `--update-baseline` | Save the current report as the baseline; requires `--baseline`. |
| `--retries N`, `--retry N` | Retry transient transport failures. |
| `--retry-delay SECONDS` | Linear backoff delay per attempt. |
| `--concurrency N`, `--workers N` | Plan batches of up to `N` requests; execution stays serial. |
| `--filter TEXT` | Match request name or URL. |
| `--tag TAG` | Match a request tag. |
| `--max-requests N` | Cap selected requests. |
| `--fail-fast` | Stop after the first failed request. |
| `--dry-run` | Build the plan and skip transport calls/assertions. |
| `--list` | List selected requests without running them. |
| `--quiet` | Print only `Result: PASS` or `Result: FAIL`. |
| `--help`, `-h` | Show usage. |
| `--version`, `-V` | Show the version. |
| `--` | Treat the next argument as the suite path. |

## Suite format

A suite is a JSON object with an optional `name` and a `requests` list. A single
request object with a `url` field is also accepted. Each request may contain:

| Field | Description |
| --- | --- |
| `name` | Display name; defaults to `METHOD URL`. |
| `method` | `GET` or `POST`; defaults to `GET`. |
| `url` | Required request URL. |
| `body` | POST body. Records and lists are serialized as JSON. |
| `tags` | List of text tags used by `--tag`. |
| `retries` | Per-request retry override; non-negative integer. |
| `retry_delay` | Per-request linear backoff override in seconds. |
| `id` | Optional stable identity used for baseline comparison. |
| `assertions` | List of assertion objects. |

```json
{
  "name": "smoke",
  "requests": [
    {
      "name": "health",
      "url": "https://example.com/health",
      "assertions": [
        {"path": "json.ok", "operator": "equals", "value": true},
        {"path": "body", "operator": "contains", "value": "healthy"}
      ]
    },
    {
      "name": "create",
      "method": "POST",
      "url": "https://example.com/items",
      "body": {"name": "widget"},
      "assertions": [
        {"path": "json.name", "operator": "equals", "value": "widget"}
      ]
    }
  ]
}
```

## Assertions

An assertion has a `path`, an `operator`, and a `value` (or `expected`).
The default path is `body` and the default operator is `equals`.

Paths:

- `body` or an empty path selects the raw response body text.
- `json` selects the parsed JSON body.
- `json.foo.bar` walks object fields.
- `json.items[0].name`, `json.items.0.name`, and `json.items[-1]` walk lists.
- `body.length`, `json.items.length`, and `json.foo.size` return lengths.

Operators:

| Operator | Aliases | Meaning |
| --- | --- | --- |
| `equals` | `=`, `==`, `is` | Equal value; numbers and boolean text are compared naturally. |
| `not equals` | `!=`, `is not` | Not equal. |
| `contains` | `has`, `includes` | Text substring, list item, or record key. |
| `not contains` | `does not contain`, `lacks` | Negated containment. |
| `starts with` | `prefix` | Text prefix. |
| `ends with` | `suffix` | Text suffix. |
| `matches` | `regex`, `match` | Regular-expression match. |
| `greater than` | `>`, `gt` | Numeric or text ordering. |
| `less than` | `<`, `lt` | Numeric or text ordering. |
| `greater or equal` | `>=`, `gte` | Numeric or text ordering. |
| `less or equal` | `<=`, `lte` | Numeric or text ordering. |
| `length equals` | `length`, `has length` | Length of text, list, or record. |
| `length greater than` | `length gt` | Length comparison. |
| `length less than` | `length lt` | Length comparison. |
| `length greater or equal` | `length gte` | Length comparison. |
| `length less or equal` | `length lte` | Length comparison. |
| `empty` | `is empty`, `blank` | Empty text, list, or record. |
| `not empty` | `is not empty`, `present` | Non-empty value. |
| `exists` | `exist` | Path resolves. |
| `missing` | `absent` | Path does not resolve. |
| `type is` | `type` | Type such as `text`, `number`, `list`, `record`, `boolean`, `nothing`. |
| `json equals` | `json is` | Parse the expected value as JSON, then compare. |

`--assert` values on the command line are text. Use a suite file when an
assertion needs a typed value such as a boolean, number, list, or record.

## Test

From `apps/api_tester`:

```sh
rb test
```

The suite covers request and suite parsing, file loading, URL type/scheme and
control-character validation, transport wrapping and error handling, path
resolution, every assertion family, JSON/TAP/JUnit formatting including baseline
markers, report rendering, CLI argument parsing, retries, batching, filtering,
dry-run planning with persistence, atomic report/baseline writes, checksummed
history, state-file caps, corrupt report recovery, path-alias rejection, stale
lock takeover with environment-independent PID discovery, reordered baseline
comparison, and end-to-end suite execution through the production runner with
fake transports.

## Persistence and recovery

Reports and baselines are written through a temporary sibling followed by a
rename. When the destination already exists, the previous content is copied to
`PATH.bak` before replacement. Report loading accepts a stripped UTF-8 BOM;
corrupt JSON is quarantined as `PATH.corrupt.<epoch>` and recovered from
`PATH.bak` when available.

History is append-only JSON-lines. Each line is `sha256(payload) + " " + payload`;
loading skips lines with invalid JSON or checksum mismatches. Appends use a
best-effort PID lock and prune to the requested limit. The CLI defaults to the
last 200 entries and caps at 5000. To bound work, state files are capped at
8 MiB, history lines at 64 KiB, and history files at 10,000 lines before
parsing. A requested output, history, or baseline write that fails makes the
run return `ok: no` and write a deterministic `Error:` diagnostic.

All persistence paths are normalized and compared before any write. The CLI
rejects identical or lexically aliased suite input, output, history, baseline,
lock, backup, and temporary paths (for example `x` and `./x`, or `a/../x`).
Symlink and hardlink identity remain unavailable in core; see API-006 in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

## URL policy

A request URL must be text and must use an explicit `http://` or `https://`
scheme. Embedded spaces, tabs, CR/LF, and other control characters are rejected
before the network layer is called. Other schemes such as `file:` and `ftp:`
are rejected. `api_tester` intentionally still permits `localhost`, private
addresses, and cloud metadata endpoints so operators can test local and
internal services; do not run untrusted suite files, because this is an SSRF
surface by design.

## Concurrency limitation

Redblue exposes no thread, async, timer, select, or poll API. `--concurrency`
therefore plans deterministic batches and reports the requested width, but
requests still execute serially. Retry sleeps use the injected sleeper (real
`time.sleep` in the CLI) and remain deterministic in tests.

## HTTP metadata limitation

The Redblue standard library exposes only `network.get(url)` and
`network.post(url, data)`, both of which return the response body as text. There
is no API for status codes, response headers, content type, redirects, request
headers, timeouts, or methods other than GET and POST. `api_tester` therefore
formats and asserts on response bodies only. These gaps, numeric precision
above 2^53, pre-read file-size limits, canonical file identity, portable PID
liveness, and the persistence, locking, concurrency, and exit-status limits are
recorded as `[BLOCKED_BY_CORE]` entries in `docs/ledger/api_tester.md` and the
shared `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.
