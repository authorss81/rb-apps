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
- Report per-request and per-assertion pass/fail results as text or JSON.
- Deterministic test suite with an injected fake transport; no live network is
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
  modules/                       import surface for tests and the entry point
  tests/api_tester_test.rb       unit and integration tests
  tests/api_tester_fixtures.rb   deterministic fake transports
```

`import ApiRequests`, `import ApiAssertions`, `import ApiFormat`, and
`import ApiTester` resolve through the `modules/` directory. The `src/modules/`
directory also exposes CamelCase names so `rb run src/api_tester.rb` can resolve
the same modules.

## Run

From `apps/api_tester`:

```sh
rb run src/api_tester.rb suite.json
rb run src/api_tester.rb suite.json --json
rb run src/api_tester.rb --url https://example.com/health
rb run src/api_tester.rb --url https://example.com/items --method POST --data '{"name":"x"}'
rb run src/api_tester.rb --url https://example.com/items --assert body contains example
```

## Suite format

A suite is a JSON object with an optional `name` and a `requests` list. A single
request object with a `url` field is also accepted. Each request may contain:

| Field | Description |
| --- | --- |
| `name` | Display name; defaults to `METHOD URL`. |
| `method` | `GET` or `POST`; defaults to `GET`. |
| `url` | Required request URL. |
| `body` | POST body. Records and lists are serialized as JSON. |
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

The suite covers request and suite parsing, file loading, transport wrapping and
error handling, path resolution, every assertion family, JSON formatting, report
rendering, CLI argument parsing, and end-to-end suite execution with a fake
transport.

## HTTP metadata limitation

The Redblue standard library exposes only `network.get(url)` and
`network.post(url, data)`, both of which return the response body as text. There
is no API for status codes, response headers, content type, redirects, request
headers, timeouts, or methods other than GET and POST. `api_tester` therefore
formats and asserts on response bodies only. These gaps are recorded as
`API-001` and `API-002` in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.
