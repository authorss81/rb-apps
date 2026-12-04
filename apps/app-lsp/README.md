# app-lsp

A stdio JSON-RPC language server prototype for Redblue, written in pure
Redblue. It keeps an in-memory copy of each open document, publishes syntax
diagnostics after open/change/save, and returns a document outline for modules,
objects, functions, constants, and tests.

## Features

- LSP `Content-Length` framing over stdin/stdout.
- `initialize`, `initialized`, `shutdown`, and `exit` lifecycle handling.
- `textDocument/didOpen`, `didChange`, `didSave`, and `didClose` notifications.
- `textDocument/publishDiagnostics` after every open, change, and save.
- `textDocument/documentSymbol` and `workspace/symbol` outline queries.
- A `textDocument/hover` placeholder that returns `null`.
- Diagnostics for unterminated strings, balanced delimiters, stray `end`
  keywords, and unclosed blocks.
- CLI modes for checking diagnostics and outlines without starting a daemon.

## Layout

- `src/app-lsp.rb` - framing, diagnostics, outline, JSON-RPC dispatch, stdio
  daemon, and CLI.
- `modules/AppLsp.rb` and `src/modules/AppLsp.rb` - import links so
  `import AppLsp` resolves from the project root and from `src/`.
- `tests/app-lsp_test.rb` - deterministic unit and integration tests.
- `redblue.manifest` / `rb.toml` - project metadata.

## Run

From `apps/app-lsp`:

```sh
rb run src/app-lsp.rb --stdio
rb run src/app-lsp.rb --check path/to/file.rb
rb run src/app-lsp.rb --outline path/to/file.rb
rb run src/app-lsp.rb --help
rb run src/app-lsp.rb --version
```

`--stdio` starts the language server. With no arguments the program also starts
the stdio daemon. `--check` prints a JSON array of diagnostics. `--outline`
prints a JSON array of document symbols.

## Protocol

Every message is framed as:

```text
Content-Length: <byte-count>\r\n
\r\n
<json-body>
```

The server accepts both `\r\n\r\n` and `\n\n` header terminators and ignores
blank lines between frames. `Content-Length` counts the UTF-8 bytes of the JSON
body, not the number of Redblue characters.

Example initialize request:

```json
{"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"capabilities": {}}}
```

Example diagnostics notification emitted after `didOpen`:

```json
{"jsonrpc": "2.0", "method": "textDocument/publishDiagnostics", "params": {"uri": "file:///demo.rb", "diagnostics": [], "version": 1}}
```

Document symbols use the standard LSP `DocumentSymbol` shape:

```json
{"name": "Demo", "detail": "module", "kind": 2, "range": {"start": {"line": 0, "character": 0}, "end": {"line": 0, "character": 10}}, "selectionRange": {"start": {"line": 0, "character": 7}, "end": {"line": 0, "character": 11}}}
```

Kinds map to LSP values: module `2`, object `5`, method `6`, function `12`,
constant `14`.

## Diagnostics

Diagnostics use severity `1` and source `app-lsp`. The scanner ignores text
inside strings and line comments before balancing delimiters and blocks.

- An unterminated string reports the opening quote position.
- A closing delimiter without an opener is an unmatched-delimiter error.
- A closing delimiter that does not match the most recent opener is a
  mismatched-delimiter error.
- An opener left at end of file is an unclosed-delimiter error.
- An `end` without an open block is an unexpected-`end` error.
- A block still open at end of file is an unclosed-block error.

Block starters are `module`, `object`, `to`, `if`, `unless`, `while`, `until`,
`for`, `repeat`, `try`, and `test`. Constants declared with
`constant NAME to ...` are outline symbols but not block starters.

## Module API

```redblue
import AppLsp

set diagnostics to AppLsp.diagnostics_for("module Demo\nend\n")
set symbols to AppLsp.outline_for("module Demo\n    to greet()\n    end\nend\n")

set state to AppLsp.new_state(0)
set request to {jsonrpc: "2.0", id: 1, method: "initialize", params: {}}
set result to AppLsp.serve_stream(state, AppLsp.frame_message(request))
say json.stringify(result.messages)
```

Important functions:

| Function | Result |
| --- | --- |
| `analyze_source(text)` | `{diagnostics, symbols}` |
| `diagnostics_for(text)` | diagnostics list |
| `outline_for(text)` | document symbols list |
| `frame_message(record)` | framed JSON text |
| `parse_frames(text)` | list of JSON body strings |
| `handle_body(state, body)` | `{state, messages, exit}` |
| `serve_stream(state, text)` | `{state, messages, exit, output}` |
| `new_state(received)` | initial server state |
| `apply_edit(text, range, replacement)` | edited text |

`state` values are immutable records. Pass the returned state to the next call
when processing a stream.

## Core limitations

The Redblue standard library exposes line-oriented `input()` but no raw byte or
single-byte stdin reader. The live daemon therefore requires a newline after
each frame body before `input()` returns; a standard LSP client that writes a
frame without a trailing newline will leave the daemon waiting. This is logged
as `LSP-001` in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

The standard library has no stdout flush call that omits a newline.
`console.log` flushes but appends a newline, so every emitted frame is followed
by one extra blank line. Extra whitespace between frames is tolerated by LSP
peers, but the server cannot write an exact byte stream. This is logged as
`LSP-002`.

LSP positions are UTF-16 code-unit offsets. Redblue string indexing counts code
points, so documents containing characters outside the Basic Multilingual Plane
(for example, emoji) need client-side position mapping for exact range edits.
Diagnostics and outlines for ASCII source are unaffected.

## Test

From `apps/app-lsp`:

```sh
rb test
```

The suite covers framing, byte-accurate content lengths, diagnostics,
outlines, document lifecycle, ranged edits, workspace symbols, JSON-RPC
errors, shutdown/exit, and CLI help text.
