# app-jq

A streaming, jq-compatible JSON query engine written in pure Redblue. It
provides both a command-line filter runner and a reusable library API over the
same parser and evaluator.

The engine is split into three helpers:

- `src/modules/jq_core.rb` validates UTF-8 bytes, scans JSON with deterministic
  byte/line/column positions, enforces nesting and size limits, and splits
  concatenated JSON or NDJSON into independent records.
- `src/modules/jq_filter.rb` lexes and parses jq filters, including path
  navigation, pipes, commas, constructors, `map`, `select`, `reduce`, `as`,
  `if`, `try`, arithmetic, comparisons, and optional expressions.
- `src/modules/jq_eval.rb` evaluates parsed filters and returns a stream of
  values. Evaluation has explicit depth and step budgets.
- `src/modules/jq_cli.rb` exposes the reusable API and the `--slurp`,
  `--raw-output`, `--raw-input`, `--null-input`, and `--exit-status` CLI modes.

## Usage

Run from `apps/app-jq`:

```sh
rb run src/app-jq.rb '.' data.json
rb run src/app-jq.rb '.items[] | select(.active) | .name' data.json
rb run src/app-jq.rb -r '.name' data.json
rb run src/app-jq.rb -s 'add' numbers.ndjson
cat events.ndjson | rb run src/app-jq.rb '.level'
printf '1\n2\n3\n' | rb run src/app-jq.rb -s 'map(. * 2) | add'
rb run src/app-jq.rb -n 'range(1; 5)'
```

A file argument of `-` reads standard input. With no file arguments, the tool
reads standard input. Every JSON value in the stream is evaluated separately,
so a malformed NDJSON record is reported without discarding the records before
or after it.

## Options

| Option | Description |
| --- | --- |
| `-s`, `--slurp` | Collect every parsed input value into one array, then run the filter once. |
| `-r`, `--raw-output` | Write string results without JSON quotes; non-string results remain JSON. |
| `-c`, `--compact-output` | Accepted for compatibility. Output is compact JSON by default. |
| `-e`, `--exit-status` | Report jq-style status: `0` for a truthy last result, `1` for `false`/`null`, `4` for no result, `5` for a runtime/input error. |
| `-R`, `--raw-input` | Treat each input line as a JSON string instead of parsing JSON. |
| `-n`, `--null-input` | Run the filter once with `null` input without reading files or stdin. |
| `-h`, `--help` | Show help. |
| `-V`, `--version` | Show the version. |

Short flags can be combined, for example `-rs`. Unknown options are reported as
usage errors with status `2`.

## Filter support

Path navigation:

```jq
.a.b
.["key"]
.[0]
.[-1]
.[1:3]
.[]
.a?
```

Construction and control flow:

```jq
{name: .name, n: (.tags | length)}
[.[] | select(.active) | .name]
.[] as $item | {value: $item}
if .age >= 40 then "senior" else "junior" end
try .missing.deep catch .
```

`map`, `map_values`, `select`, `reduce`, `sort_by`, `unique_by`, `group_by`,
`with_entries`, `any`, `all`, `range`, `limit`, and `skip` are supported.

Builtins include `length`, `keys`, `values`, `add`, `sort`, `unique`, `min`,
`max`, `reverse`, `flatten`, `has`, `contains`, `split`, `join`, `startswith`,
`endswith`, `ltrimstr`, `rtrimstr`, `nth`, `to_entries`, `from_entries`,
`type`, `tostring`, `tonumber`, `tojson`, `fromjson`, `floor`, `ceil`, `round`,
`sqrt`, `abs`, `ascii_downcase`, `ascii_upcase`, `first`, `last`, `empty`, and
`error`.

## Library API

```redblue
import jq_cli

set result to jq_cli.run_filter(".items[] | .name", {items: [{name: "a"}, {name: "b"}]})
// result.values == ["a", "b"]

set parsed to jq_cli.run_json(".a", "{\"a\": 1}")
set streamed to jq_cli.run_stream(".x", "{\"x\": 1}\nbad\n{\"x\": 3}\n")
// streamed.values == [1, 3], streamed.errors has one record

set cli to jq_cli.cli_run_command(["-s", "add"], "1\n2\n3\n")
// cli.values == [6], cli.output == "6", cli.status == 0
```

`cli_run_bytes` accepts a list of byte values, validates UTF-8 first, and
returns a controlled error instead of crashing on malformed input.

## Error handling

JSON and filter errors include byte offsets and line/column positions. For
example:

```text
app-jq: trailing comma in array at byte 6 (line 1, column 7)
```

Evaluation is bounded by explicit depth and step budgets, the filter parser
rejects pathological nesting before recursion can exhaust the stack, and the
JSON scanner rejects nesting deeper than 128 levels. A bad record or a failing
per-record filter does not abort unrelated records in a stream.

Input and collection sizes are bounded as well. A single JSON or raw text input
is capped at 16 MiB, raw mode is capped at 1,000,000 records, byte buffers are
capped at 16 MiB before UTF-8 decoding, and `sort`/`unique` reject arrays above
200,000 items instead of returning unsorted results. Embedders can lower these
limits through the `max_input_chars`, `max_input_bytes` and `max_raw_records`
fields returned by `cli_default_options`.

## Exit status

`cli_run_command` and `cli_run_bytes` return `status`/`exit_status` fields using
jq's documented `--exit-status` values. Redblue does not expose a process-exit
API, so the `rb run` wrapper always exits `0`; see
`docs/ledger/app-jq.md`. Automation should inspect the returned record or the
stderr diagnostics.

## Development

```sh
rb test
ops-core/verify.sh app-jq target-repo
```

The deterministic tests under `tests/` cover the JSON scanner, UTF-8 validation,
filter parsing, path navigation, fixture-suite filters, map/select/reduce,
builtins, CLI flags, stream isolation, depth limits, and controlled errors.
