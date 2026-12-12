# app-jq-lite

`app-jq-lite` is a streaming JSON query processor written in pure Redblue. It
tokenizes a jq-style filter into an AST, evaluates the AST over each input
document, and emits compact or pretty JSON. The filter subset covers field
access, array indexing, `.[]` iteration, `select`, `map`, array construction and
pipe chaining, with comparisons, arithmetic and optional access as practical
extensions.

The engine is split into reusable modules:

- `src/modules/jq_core.rbl` scans JSON with byte/line/column positions, rejects
  malformed UTF-8 and excessive nesting, and isolates records in concatenated or
  newline-delimited streams.
- `src/modules/jq_filter.rbl` lexes and parses filters into an AST.
- `src/modules/jq_eval.rbl` evaluates filters with explicit depth and step
  budgets.
- `src/modules/jq_cli.rbl` reads files or standard input and runs the filter
  pipeline.
- `src/modules/app_jq_lite.rbl` is the application API. It adds compact/pretty/
  raw rendering and annotates parse and evaluation errors with the offending
  input document.

## Usage

Run from `apps/app-jq-lite`:

```sh
rb run src/app-jq-lite.rbl '.items[] | select(.active) | .name' data.json
rb run src/app-jq-lite.rbl -c '.' data.json
rb run src/app-jq-lite.rbl -r '.name' data.json
cat events.ndjson | rb run src/app-jq-lite.rbl '.level'
```

A file argument of `-` reads standard input. With no file argument the filter
reads standard input. Input may be newline-delimited JSON, concatenated JSON
values, or a single pretty-printed document. Each document is parsed and
evaluated independently, so one malformed record does not discard the valid
records around it.

## Options

| Option | Description |
| --- | --- |
| `-c`, `--compact-output` | Emit compact JSON. |
| `-r`, `--raw-output` | Write string results without JSON quotes; other values stay JSON. |
| `-s`, `--slurp` | Collect all input values into one array before filtering. |
| `-h`, `--help` | Show usage. |
| `-V`, `--version` | Show the version. |

Short flags may be combined, for example `-cr`. Filters are the first
positional argument followed by zero or more files. Unknown options and missing
filters exit with status `2`; filter parse failures are nonzero; malformed JSON
and evaluation failures are reported on standard error with the offending input
and also exit nonzero.

## Filter support

```jq
.name
.address.city
.items[0]
.[-1]
.["key"]
.[]
.items[] | select(.active) | .name
map(.name)
map(select(.active))
[.[] | select(.age >= 40) | .name]
.a?
first(.[])
last(.[])
nth(1; .[])
any(.[]; .active)
all(.[]; .age >= 18)
```

Missing fields and out-of-range indexes evaluate to `null`; iterating `null`
produces no values; indexing `null` stays `null`. `map` accepts arrays and
objects, and `first`, `last`, `nth`, `any` and `all` accept filter arguments.
Type errors such as indexing an array with a string are reported as evaluation
errors. Filter parse errors include a line and column, and JSON/evaluation
errors include the offending input document.

When a malformed record is found in a stream, the scanner reports it and resumes
at the next line boundary so valid records after a truncated string, array or
object are still evaluated.

## Library API

```redblue
import app_jq_lite

set r to app_jq_lite.run_filter(".items[] | select(.active) | .name", {
    items: [{name: "Ada", active: yes}, {name: "Bob", active: no}]
})
// r.ok == yes, r.values == ["Ada"], r.output == "\"Ada\""

set pretty to app_jq_lite.run_filter_pretty(".", {a: [1, 2]})
set stream to app_jq_lite.run_stream(".x", "{\"x\":1}\n{\"x\":2}\n")
// stream.values == [1, 2], stream.documents == 2

set cli to app_jq_lite.run_command(["-r", ".name", "data.json"])
// cli.ok, cli.output, cli.values, cli.errors, cli.exit_code
```

`run_filter`, `run_filter_pretty`, `run_stream`, `run_stream_pretty`,
`run_json`, `run_command`, `tokenize`, `parse_filter`, `evaluate`,
`render_value` and `render_values` are exported. Results are records with `ok`,
`output`, `values`, `errors`, `message`, `exit_code`, `documents` and `filter`
fields where applicable.

## Development

```sh
rb test
ops-core/verify.sh app-jq-lite target-repo
```

The deterministic suite covers filter parsing, field and index navigation,
iteration, `select`, `map`, pipes, array construction, compact/pretty/raw
rendering, NDJSON and concatenated streams, pretty multi-document input,
malformed JSON with offending input, evaluation errors, slurp and CLI usage.

See `docs/ledger/app-jq-lite.md` for core limitations.
