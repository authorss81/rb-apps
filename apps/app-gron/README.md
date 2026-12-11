# app-gron

`app-gron` converts arbitrary JSON into deterministic, greppable assignment
statements and can rebuild equivalent JSON from that stream. It is a pure
Redblue implementation with an explicit JSON scanner, so number tokens keep
their original text and malformed input is rejected before any output is
produced.

## Usage

Run from `apps/app-gron`:

```sh
rb run src/app-gron.rbl data.json
rb run src/app-gron.rbl --unflatten data.gron
cat data.json | rb run src/app-gron.rbl
```

A file argument of `-` (or no file argument) reads standard input.

```text
$ printf '{"user":{"name":"Ada"},"tags":["x"]}' | rb run src/app-gron.rbl
json = {};
json.user = {};
json.user.name = "Ada";
json.tags = [];
json.tags[0] = "x";
```

## Options

| Option | Description |
| --- | --- |
| `-f`, `--flatten` | Flatten JSON into assignments (the default). |
| `-u`, `--unflatten` | Rebuild JSON from an assignment stream. |
| `--strict-duplicates` | Treat duplicate object keys as a fatal input error. |
| `-o`, `--output PATH` | Write the result to `PATH` instead of standard output. |
| `-h`, `--help` | Show usage. |
| `-V`, `--version` | Show the version. |

## Stream format

Every document starts with a root assignment. Containers are emitted before
their children, depth-first, so the stream is stable and diff-friendly.

```text
json = {};
json.a.b = 1;
json.list = [];
json.list[0] = true;
json.list[1] = null;
json["key with spaces"] = "value";
```

Dotted paths are used for identifier-like keys (`A-Z`, `a-z`, `_`, digits after
the first character). Every other key is quoted in brackets with a JSON string,
including keys containing dots, spaces, quotes, newlines or an empty key.
Array indices are zero-based and reversible.

Numbers are copied from the source token instead of being parsed through a
floating-point number. Very large integers, long decimals and exponents keep
their exact spelling through flatten and unflatten.

Duplicate object keys are diagnosed with a warning and resolve deterministically
with the last value winning. `--strict-duplicates` turns that warning into a
nonzero exit. Because object key order is preserved from the source, a
flatten/unflatten round trip is semantically equivalent and deterministic.

Malformed JSON reports the line and column, writes no standard output, and exits
nonzero. Unflattening also rejects ambiguous streams: duplicate assignments,
paths that traverse a scalar, sparse array indices, negative indices, missing
`=`, invalid assignment roots and trailing tokens.

## Library API

```redblue
import app_gron

set flat to app_gron.flatten("{\"a\":[1,2]}")
// flat.ok == yes
// flat.output == "json = {};\njson.a = [];\njson.a[0] = 1;\njson.a[1] = 2;\n"

set round to app_gron.unflatten(flat.output)
// round.output == "{\"a\":[1,2]}"

set cli to app_gron.run_command(["--unflatten", "data.gron"])
// cli.ok, cli.output, cli.warnings, cli.exit_code
```

Both `flatten` and `unflatten` return records rather than printing. Results carry
`ok`, `output`, `lines`, `warnings`, `message`, `line`, `column` and `exit_code`.

## Development

```sh
rb test
ops-core/verify.sh app-gron target-repo
```

The deterministic suite covers nesting, path quoting, duplicate keys, exact
number text preservation, large documents, malformed JSON positions, empty
containers, root scalars, string escapes, unicode, ambiguous assignment paths
and the CLI modes.

See `docs/ledger/app-gron.md` for core limitations.
