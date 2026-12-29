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
  Recovered reports are written back to the primary path, corrupt history lines
  are repaired automatically on append (or explicitly with `--repair-history`),
  CRLF history lines are accepted, and the history retention limit is
  configurable with `--history-limit`.
  History writes are bounded by a per-entry byte cap, a line-count cap, and a
  projected file-size cap that drops the oldest entries before rewriting.
  A missing or fully corrupt history is restored from its `.bak` copy before an
  append, and a partially corrupt `.bak` is salvaged by keeping its valid
  entries and dropping damaged lines. `--repair-history` can run on its own to
  compact history without executing a suite.
  Requested output, history, or `--update-baseline` write failures fail the run.
  `--history-clear` resets the active history and removes its `.bak` copy so a
  cleared file cannot be silently restored, and the list, history-summary,
  standalone repair, and clear actions all honor `--output`.
  `--history-export` windows the newest entries with `--history-limit` and
  writes canonical checksummed JSONL (or a JSON array with `--format json`)
  that round-trips through the loader, while `--history-verify` checks
  checksums, line sizes, and line counts without modifying the file. Both
  actions honor `--redact-urls` and `--output`. `--history-import` merges a
  previously exported JSONL file or JSON array into the active history under
  the same PID lock, re-checksums entries, skips corrupt or oversized
  candidates, restores a missing primary from `.bak`, and applies
  `--history-limit` to the combined result.
- Detect flaky requests and regressions against a saved baseline using stable
  request keys, so reordering or inserting requests does not hide regressions.
  `--fail-on-regression` and `--fail-on-baseline-change` turn comparison results
  into process policy for CI gating.
- Validate URLs as text with an `http`/`https` scheme and reject embedded
  whitespace, backslashes, C0/C1 control characters, bidi controls, U+2028/U+2029,
  and BOM characters before any network call. URL authorities must contain a
  host, bracketed IPv6 hosts must be closed, and explicit ports must be numeric
  and between 1 and 65535.
- Hide URL credentials, query values, and fragments in reports, list output,
  tags, and history with `--redact-urls`.
- Sanitize control characters in text, JSON, TAP, and JUnit output, bound
  pretty-printing to keep hostile response bodies from expanding work, and
  tolerate a UTF-8 BOM on JSON response bodies.
- Plan request batches with `--concurrency`, and retry transient failures with
  `--retries` and `--retry-delay`. Suite-level `defaults` can supply shared
  retry policy, tags, and assertions that individual requests override or
  extend.
- Filter by name/URL or tag, cap work with `--max-requests`, stop early with
  `--fail-fast` or after `N` failures with `--max-failures`, fail an empty
  selection with `--fail-empty`, and plan without network calls with
  `--dry-run`. Reports expose the selected count and the deterministic batch
  plan.
- `--list` can emit the selected suite as JSON for tooling, and
  `--history-summary --history-limit N` summarizes only the newest `N` runs
  while reporting attempt, retry, dry-run, and regression totals.
- Deterministic test suite with injected fake transports; no live network is
  required for `rb test`.

## Security and production-readiness limits

This app is **not production-ready for untrusted or adversarial network
targets**. Several protections are explicitly blocked by missing Redblue core
APIs and are recorded as `[BLOCKED_BY_CORE]` in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` (API-011 through API-014):

- API-012: URLs are validated lexically (including private/local IPv4, IPv6,
  hostname, and percent-encoded host forms), but core has no DNS-resolution or
  redirect hook, so DNS rebinding, IDN mapping, and redirects to private IPs
  cannot be checked or pinned.
- API-013: `network.get`/`network.post` buffer the entire response and expose
  no timeout, cancellation, or streaming byte limit, so a slow or unbounded
  remote response can hang or allocate before api_tester's response bound runs.
- API-014: regular-file reads reject symlinks, non-regular files, size changes,
  and invalid content and verify `/proc/self/fd` identity before and after
  reading, but core has no `openat`/`O_NOFOLLOW`/descriptor-`fstat` API to close
  the pre-open path-swap window completely.
- API-011: `API_TESTER_HISTORY_KEY` is read from Linux
  `/proc/self/environ`; missing or blank key configuration fails closed with an
  explicit diagnostic, but the environment source remains Linux-specific.

Assertions and parsing are additionally hardened with strict typed `equals`,
explicit `coerced equals`/`coerced not equals` operators, fail-closed assertion
aggregation, bounded clone budgets for suite defaults, bounded/capped regular
expressions that reject backtracking-prone constructs, fail-closed history
checksum key resolution, and malformed credential URL redaction.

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
  modules -> src/modules         import surface for tests and the entry point
  tests/api_tester_test.rb       unit and integration tests
  tests/api_tester_hardening_test.rb  persistence, retry, CLI, and format tests
  tests/api_tester_review_regression_test.rb  bounds, redaction, and sanitization tests
  tests/api_tester_hardening_edge_test.rbl  canonical-Redblue Slice 3 edge tests
  tests/api_tester_slice3_edge_coverage_test.rbl  canonical-Redblue public-function edge and failure tests
  tests/api_tester_slice3_persistence_test.rbl  canonical-Redblue persistence, recovery, and CLI policy tests
  tests/api_tester_slice3_cli_completion_test.rbl  canonical-Redblue clear, output, schema, and redaction tests
  tests/api_tester_slice3_history_export_verify_test.rbl  canonical-Redblue history export and read-only verification tests
  tests/api_tester_slice3_history_import_test.rbl  canonical-Redblue history import, merge, and recovery tests
  tests/api_tester_slice3_recovery_hardening_test.rbl  canonical-Redblue corrupt-primary backup recovery tests
  tests/api_tester_slice3_backup_salvage_test.rbl  canonical-Redblue partial-backup salvage, redaction, summary, and BOM tests
  tests/api_tester_slice3_defaults_failures_test.rbl  canonical-Redblue suite-defaults and max-failures tests
  tests/api_tester_slice3_hardening_helpers_test.rbl  canonical-Redblue helper, persistence, runner, and CLI edge tests
  tests/api_tester_fixtures.rb   deterministic fake transports
  src/modules/ApiTesterFixtures.rb  symlink to the test fixtures for imports
```

`import ApiRequests`, `import ApiAssertions`, `import ApiFormat`, `import
ApiRunner`, `import ApiState`, `import ApiTester`, and `import
ApiTesterFixtures` resolve through the `modules/` symlink. The same files are
available under `src/modules/`; lowercase implementation files and CamelCase
symlink aliases keep both import spellings working for `rb run src/api_tester.rb`
and `rb test`.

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
rb run src/api_tester.rb suite.json --history history.jsonl --history-limit 100 --repair-history
rb run src/api_tester.rb --history history.jsonl --repair-history
rb run src/api_tester.rb --history history.jsonl --history-clear
rb run src/api_tester.rb --history history.jsonl --history-summary
rb run src/api_tester.rb --history history.jsonl --history-summary --history-limit 20 --format json --output summary.json
rb run src/api_tester.rb --history history.jsonl --history-export --history-limit 20 --output recent.jsonl
rb run src/api_tester.rb --history history.jsonl --history-export --format json --redact-urls
rb run src/api_tester.rb --history history.jsonl --history-verify
rb run src/api_tester.rb --history history.jsonl --history-import recent.jsonl --history-limit 100
rb run src/api_tester.rb suite.json --filter smoke --fail-empty
rb run src/api_tester.rb suite.json --baseline baseline.json --update-baseline
rb run src/api_tester.rb suite.json --baseline baseline.json
rb run src/api_tester.rb suite.json --baseline baseline.json --fail-on-regression
rb run src/api_tester.rb suite.json --baseline baseline.json --fail-on-baseline-change
rb run src/api_tester.rb suite.json --history history.jsonl --redact-urls
rb run src/api_tester.rb suite.json --list
rb run src/api_tester.rb suite.json --list --format json --redact-urls --output plan.json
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
| `--output PATH`, `-o` | Atomically write the report or action output (list, history summary, export, verify, import, repair, clear), keeping `PATH.bak`. |
| `--history PATH` | Append a checksummed history entry and prune old entries. |
| `--history-limit N` | Keep the newest `N` history entries (default 200, max 5000). |
| `--repair-history` | Rewrite the history with only its valid checksummed lines; runs on its own when no suite or `--url` is supplied. |
| `--history-clear` | Remove all history entries and the `.bak` copy; runs on its own and requires `--history`. |
| `--history-summary` | Print run/flaky statistics from `--history` without running requests. |
| `--history-export` | Export the newest history entries as checksummed JSONL, or a JSON array with `--format json`; honors `--history-limit` and `--redact-urls`. |
| `--history-verify` | Report valid, invalid, oversized, and total history lines plus byte size without rewriting the file. |
| `--history-import PATH` | Merge exported JSONL or JSON-array entries into `--history`, skipping corrupt or oversized entries and applying `--history-limit`. |
| `--baseline PATH` | Compare against a saved report; recovers a corrupt primary from `.bak`. |
| `--update-baseline` | Save the current report as the baseline; requires `--baseline`. |
| `--fail-on-regression` | Return `ok: no` when the baseline comparison reports a regression; requires `--baseline`. |
| `--fail-on-baseline-change` | Return `ok: no` when the baseline gains, loses, or fixes requests (alias `--strict-baseline`); requires `--baseline`. |
| `--redact-urls`, `--redact` | Remove URL userinfo, replace all query values with `REDACTED`, and drop fragments in report/list/history output. |
| `--retries N`, `--retry N` | Retry transient transport failures. |
| `--retry-delay SECONDS` | Linear backoff delay per attempt. |
| `--concurrency N`, `--workers N` | Plan batches of up to `N` requests; execution stays serial. |
| `--filter TEXT` | Match request name or URL. |
| `--tag TAG` | Match a request tag. |
| `--max-requests N` | Cap selected requests. |
| `--fail-fast` | Stop after the first failed request. |
| `--max-failures N` | Stop after `N` failed requests (default unlimited). |
| `--fail-empty` | Fail the run when no requests are selected. |
| `--dry-run` | Build the plan and skip transport calls/assertions. |
| `--list` | List selected requests without running them; use `--format json` for machine-readable output. |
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
| `retries` | Per-request retry override; clamped to 0-10. |
| `retry_delay` | Per-request linear backoff override in seconds; clamped to 0-60. |
| `id` | Optional stable identity used for baseline comparison. |
| `assertions` | List of assertion objects. |

Suite files are capped at 8 MiB and 100,000 requests. Strings that parse as
numbers but overflow core numeric limits are rejected with an `is too large`
diagnostic instead of silently wrapping.

### Suite defaults

A suite may include a `defaults` object with `retries`, `retry_delay`, `tags`,
and `assertions`. Defaults apply to every request object that omits those
fields; request-level `retries` and `retry_delay` override the default, while
request-level `tags` and `assertions` are appended after the defaults. URL
shorthand strings do not inherit defaults. Invalid default types are reported
before any request is scheduled.

```json
{
  "name": "moderated smoke",
  "defaults": {
    "retries": 1,
    "retry_delay": 0.25,
    "tags": ["smoke"],
    "assertions": [
      {"path": "json.ok", "operator": "equals", "value": true}
    ]
  },
  "requests": [
    {"name": "health", "url": "https://example.com/health"},
    {"name": "create", "method": "POST", "url": "https://example.com/items", "assertions": [
      {"path": "json.name", "operator": "equals", "value": "widget"}
    ]}
  ]
}
```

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
- `json["a.b"]`, `json['a.b']`, and `json.'a.b'` quote keys that contain dots.
  Bracketed quoted keys such as `json["items"][0]["x.y"]` and escaped quotes
  inside keys are preserved instead of being split.
- `body.length`, `json.items.length`, and `json.foo.size` return lengths.

Record paths match keys exactly and are case-sensitive. The synthetic
`length`/`size` aliases are used only when no field with that name exists, so a
field literally named `length` or `size` is no longer shadowed.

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
| `not matches` | `not match`, `does not match` | Negated regular-expression match. |
| `in` | `in list`, `one of` | Value is in the expected list, or text contains the value. |
| `not in` | `not in list` | Value is not in the expected list. |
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
| `type is` | `type` | Type such as `text`, `number`, `integer` (`int`, `whole`), `float` (`decimal`, `double`), `list`, `record`, `boolean`, `nothing`. |
| `json equals` | `json is` | Parse the expected value as JSON, then compare. |

`--assert` values on the command line are text. Use a suite file when an
assertion needs a typed value such as a boolean, number, list, or record.

## Test

From `apps/api_tester`:

```sh
rb test
rb test tests/api_tester_hardening_edge_test.rbl
rb test tests/api_tester_slice3_edge_coverage_test.rbl
rb test tests/api_tester_slice3_persistence_test.rbl
rb test tests/api_tester_slice3_cli_completion_test.rbl
rb test tests/api_tester_slice3_history_export_verify_test.rbl
rb test tests/api_tester_slice3_history_import_test.rbl
rb test tests/api_tester_slice3_recovery_hardening_test.rbl
rb test tests/api_tester_slice3_backup_salvage_test.rbl
rb test tests/api_tester_slice3_defaults_failures_test.rbl
rb test tests/api_tester_slice3_hardening_helpers_test.rbl
```

`rb test` discovers the existing `.rb` suites; the canonical-Redblue edge,
Slice 3 persistence, and CLI-completion suites are run explicitly here and by
`ops-core/verify.sh`.

The suite covers request and suite parsing, file loading, URL type/scheme,
authority host/port, backslash, and control-character validation, transport
wrapping and error handling, quoted and escaped path resolution, every
assertion family (including `not matches`, `in`, and `not in`), integer and
float type aliases, JSON/TAP/JUnit formatting including baseline markers, report
rendering, CLI argument parsing, retries, batching and batch-size reporting,
filtering, empty-selection policy, dry-run planning with persistence, atomic
report/baseline writes, checksummed history with CRLF tolerance, configurable
history limits, automatic, explicit, and summary-time history repair,
run-scoped deterministic flaky detection, state-file caps, corrupt report
quarantine plus primary restoration, path-alias rejection, stale lock takeover
with environment-independent PID discovery, reordered baseline comparison,
suite byte/request caps, history projected-size pruning, overlong-line repair,
control-character sanitization in every output format, URL, request-id, and tag
redaction in reports, lists, history, and history summaries, exact-key path
lookup, standalone history repair, history window statistics, history `.bak`
recovery for missing and corrupt primaries, salvage of valid entries from
partially corrupt backups during load, append, import, and repair, history
clearing and backup removal, history export/verify/import round-trips with
checksum tamper, oversized-line, JSON-array, alias, and backup-recovery cases,
output persistence for list/summary/export/verify/import/repair/clear actions,
complete malformed-suite report schemas, bracketed-IPv6 URL redaction, BOM
tolerant JSON response assertions and pretty-printing, bounded
response/report sizes, JSON list output, strict baseline policies, and
end-to-end suite execution through the production runner with fake transports.

## Persistence and recovery

Reports and baselines are written through a temporary sibling followed by a
rename. When the destination already exists, the previous content is copied to
`PATH.bak` before replacement. Report loading accepts a stripped UTF-8 BOM and
validates the top-level structure; corrupt JSON is quarantined as
`PATH.corrupt.<token>`, recovered from `PATH.bak` when available, and written
back to the primary path so later runs do not depend on the backup.

History is checksummed JSON-lines. Each line is `sha256(payload) + " " + payload`;
if `API_TESTER_HISTORY_KEY` is set, the checksum is keyed with that value.
Loading skips lines with invalid JSON, oversized lines, or checksum mismatches.
Appends use a best-effort PID lock, re-read the history under the lock, skip
invalid lines, and atomically rewrite the file. The rewrite keeps the newest
`--history-limit` entries (default 200, max 5000) and drops the oldest entries
until the projected bytes fit the 8 MiB state cap. `--repair-history` explicitly
compacts a history, including files that exceed the line or byte cap, before the
new entry is appended. Recovered `.bak` contents are bounded to the 10,000-line
and 8 MiB caps before they are written back, so a repaired primary remains
loadable. When the primary history is missing or completely unreadable, a valid
`.bak` copy is restored before appending; if the backup itself is partially
corrupt, its valid entries are salvaged and the damaged lines are dropped. A
corrupt primary is quarantined and replaced from `.bak`. `--history-clear`
atomically empties the primary even when it is corrupt and then removes the
`.bak` copy so old entries cannot come back.
History lines are capped at 64 KiB, history files at 10,000 lines, and history
reads at 8.25 MiB. `--history-import` accepts both checksummed JSONL produced
by `--history-export` and a plain JSON array, validates each candidate against
the current history key, drops oversized entries, merges under the history
lock, and rewrites the combined file through the same atomic path. Response bodies above 1 MiB are
truncated with an explicit marker before they enter a report. Reports and
baselines larger than the 8 MiB state cap are rejected instead of being written
in a form the tool cannot load back. Pretty-printing falls back to the bounded
compact body when indentation would exceed the pretty-output cap. A requested
output, history, repair, or baseline write that fails makes the run return
`ok: no` and write a deterministic `Error:` diagnostic.

All persistence paths are normalized and compared before any write. The CLI
rejects identical or lexically aliased suite input, output, history, baseline,
lock, backup, and temporary paths (for example `x` and `./x`, or `a/../x`).
Temporary and quarantine siblings use a content/path/time/PID digest suffix and
are checked to avoid existing names instead of a predictable `.tmp` path. The
check-then-write race and symlink/hardlink identity remain unavailable in core;
see API-003 and API-006 in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

## URL policy

A request URL must be text and must use an explicit `http://` or `https://`
scheme. Embedded spaces, tabs, CR/LF, C0/C1 controls, bidi controls,
U+2028/U+2029, BOM characters, and other unsafe code points are rejected before
the network layer is called, including when they appear only at the edges of the
string. Other schemes such as `file:` and `ftp:` are rejected. `--redact-urls`
removes userinfo, replaces every query value with `REDACTED`, and drops
fragments in report, list, and history output. `api_tester` intentionally still
permits `localhost`, private addresses, and cloud metadata endpoints so
operators can test local and internal services; do not run untrusted suite
files, because this is an SSRF surface by design.

## Concurrency limitation

Redblue exposes no thread, async, timer, select, or poll API. `--concurrency`
therefore plans deterministic batches, reports the requested width and batch
sizes, but requests still execute serially. Retry sleeps use the injected
sleeper (real `time.sleep` in the CLI) and remain deterministic in tests.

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
