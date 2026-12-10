# app-lsp

A stdio JSON-RPC language server prototype for Redblue, written in pure
Redblue. It keeps an in-memory copy of each open document, publishes syntax
diagnostics after open/change/save, and returns a document outline for modules,
objects, functions, constants, and tests.

Slice 2 adds production hardening around the protocol core: checksummed state
snapshots with atomic writes and backup recovery, a lossless frame decoder that
classifies framing faults and resynchronizes, a cooperative cancellation-aware
request queue, definition/completion navigation, and a complete CLI.

## Features

- LSP `Content-Length` framing over stdin/stdout.
- `initialize`, `initialized`, `shutdown`, and `exit` lifecycle handling.
- `textDocument/didOpen`, `didChange`, `didSave`, and `didClose` notifications.
- `textDocument/publishDiagnostics` after every open, change, and save.
- `textDocument/documentSymbol` and `workspace/symbol` outline queries.
- `textDocument/definition`, `textDocument/references`, and
  `textDocument/completion` navigation from open document symbols.
- `textDocument/hover` symbol lookup (returns symbol detail/name, or `null`).
- `textDocument/documentHighlight` highlights every whole-word occurrence of the
  identifier under the cursor in the active document.
- `workspace/symbol` results include a standard `location` (`uri` plus range)
  while retaining the document-symbol fields for backward compatibility.
- Stale out-of-order `textDocument/didChange` notifications are ignored so a
  newer document version is never regressed by an older edit; equal versions
  still apply.
- Diagnostics for unterminated strings, balanced delimiters, stray `end`
  keywords, and unclosed blocks.
- CLI modes for checking diagnostics and outlines without starting a daemon.
- Checksummed JSON state snapshots with atomic temporary-file renames, a
  `.bak` copy of the previous valid snapshot, and automatic recovery when the
  primary snapshot is missing or corrupt. Malformed persisted documents,
  duplicate URIs, and non-numeric, negative, or fractional counters are
  sanitized on load.
- Optimistic-concurrency snapshot saves: read the current checksum, then write
  only when the file still matches, so two processes cannot silently overwrite
  each other's state.
- A lossless frame report that distinguishes incomplete headers, missing or
  invalid `Content-Length`, oversized frames, and truncated bodies, and that
  resynchronizes to the next frame when a header is malformed. Resynchronization
  accepts case-insensitive header names and optional whitespace before the
  colon, matching the main header parser.
- A bounded, duplicate-rejecting request queue, `$/cancelRequest` tracking, and
  deterministic cancellation-aware scheduled streaming. Pending queue entries
  and cancellation keys are persisted in state snapshots and sanitized on
  load, so a restarted server can resume or cancel queued requests. Malformed
  pending records are dropped and counted as rejected during a drain instead of
  crashing the scheduler, and a trailing notification-form cancellation is
  flushed to the snapshot so it survives a restart.
- Incremental counters for requests, notifications, errors, cancellations,
  persisted snapshots, recovered snapshots, rejected queue entries, and
  restarts. Every dispatched message increments `received` exactly once, and
  adopting a persisted snapshot on `--restore` bumps the `restarted` counter.
  A successful snapshot already contains its own `persisted` increment, while a
  failed write rolls the counter back so live and reloaded states agree.
- A `--frame-report FILE` diagnostic command and inline `--option=value` forms
  (`--check=`, `--outline=`, `--serve=`, `--frame-report=`, `--state=`,
  `--max-frame-bytes=`) for scripting.
- `--verbose` emits a deterministic run summary to stderr (command, file,
  state, frame byte limit, document/message/error/processed/persisted counts),
  for successful and failed commands alike.
- Strict JSON-RPC envelope checks: non-`2.0` versions, invalid ids, and
  non-object/non-array params are rejected with standard error codes before
  they reach a handler.
- Defensive public APIs: malformed records, missing paths, non-list arguments,
  wrong-typed positions, and fractional list/byte indices return descriptive
  results instead of raising, so a bad client frame or CLI value cannot crash
  the process.

## Layout

- `src/app-lsp.rbl` - canonical entry point for new runs; delegates to the
  production module.
- `src/app-lsp.rb` - framing, diagnostics, outline, persistence, scheduling,
  JSON-RPC dispatch, stdio daemon, and CLI.
- `modules/AppLsp.rb` and `src/modules/AppLsp.rb` - import links so
  `import AppLsp` resolves from the project root and from `src/`.
- `tests/app-lsp_test.rb` - original deterministic unit and integration tests.
- `tests/app-lsp_test.rbl` - Slice 2 hardening and edge-case tests.
- `tests/app-lsp_edge_test.rbl` - UTF-8, lifecycle, highlight, concurrency, and
  CLI regression tests.
- `tests/app-lsp_hardening_test.rbl` - receipt/restart accounting, inline CLI
  forms, frame-report faults, processed counts, and recovery counter tests.
- `tests/app-lsp_production_test.rbl` - persisted queue/cancellation state,
  request-form cancel acknowledgements, snapshot sanitisation, framing header
  edge cases, reference word boundaries, and CRLF-safe edits.
- `tests/app-lsp_reliability_test.rbl` - persisted-counter agreement across
  reloads and failed writes, whitespace-tolerant resynchronization, empty search
  needles, and `--verbose` CLI summaries.
- `tests/app-lsp_slice3_test.rbl` - fractional-position and malformed-queue
  guards, counter/duplicate-document sanitisation, trailing scheduled-cancel
  persistence, and inline `--state=` restore coverage.
- `redblue.manifest` / `rb.toml` - project metadata.

## Run

From `apps/app-lsp`:

```sh
rb run src/app-lsp.rbl --stdio
rb run src/app-lsp.rbl --check path/to/file.rb
rb run src/app-lsp.rbl --outline path/to/file.rb
rb run src/app-lsp.rbl --serve path/to/frames.txt --state .app-lsp.state
rb run src/app-lsp.rbl --frame-report path/to/frames.txt
rb run src/app-lsp.rbl --state .app-lsp.state --restore
rb run src/app-lsp.rbl --state-info --state .app-lsp.state
rb run src/app-lsp.rbl --recover --state .app-lsp.state
rb run src/app-lsp.rbl --check path/to/file.rb --verbose
rb run src/app-lsp.rbl --help
rb run src/app-lsp.rbl --version
```

`--stdio` starts the language server. With no arguments the program also starts
the stdio daemon. `--check` prints a JSON array of diagnostics. `--outline`
prints a JSON array of document symbols. `--serve FILE` replays a file of
framed messages without reading stdin. `--frame-report FILE` prints a JSON
summary of the decoded frame count and any framing faults without executing any
message, and
the `--check=FILE`, `--outline=FILE`, `--serve=FILE`, `--frame-report=FILE`
inline forms accept a literal path after `=`. `--state FILE` persists an atomic,
checksummed snapshot after each processed message, and `--restore` loads it
before serving. `--state-info` prints snapshot metadata and `--recover`
restores a corrupt primary from its `.bak` copy. `--schedule` enables the
cancellation-aware request scheduler, `--max-frame-bytes N` bounds frame size,
and `--no-persist` disables writes for one run. Use `--` to stop option
parsing when a file name begins with a dash, for example
`--check -- -generated.rbl`.

Snapshots larger than the 8 MiB state cap are rejected before any file is
replaced, so an oversized state never destroys the previous snapshot or its
backup.

## Protocol

Every message is framed as:

```text
Content-Length: <byte-count>\r\n
\r\n
<json-body>
```

The server accepts both `\r\n\r\n` and `\n\n` header terminators and ignores
blank lines between frames. Header names are matched case-insensitively and
may have whitespace before the colon. `Content-Length` must be a non-negative
decimal integer; conflicting duplicate lengths, signs, fractions, and missing
values are reported as framing faults. `Content-Length` counts the UTF-8 bytes
of the JSON body, not the number of Redblue characters.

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

Requests must carry `"jsonrpc": "2.0"`, and ids must be strings or numbers.
A missing or wrong version returns `-32600` (invalid request), an invalid id
returns `-32600`, and params that are neither an object nor an array return
`-32602` (invalid params). Unknown methods return `-32601` and malformed JSON
returns `-32700`; the server remains usable after every error.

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
| `serve_stream_hardened(state, text, options)` | fault-tolerant framed stream |
| `serve_stream_scheduled(state, text, options)` | cancellation-aware stream |
| `parse_frames_report(text, max_bytes)` | `{bodies, errors}` frame report |
| `queue_request(state, message)` | queue a pending JSON-RPC request |
| `cancel_request(state, id)` | mark a request id as cancelled |
| `drain_queue(state, limit)` | process pending requests |
| `save_state(path, state)` | atomic checksummed snapshot |
| `load_state(path)` | load a snapshot, recovering from `.bak` |
| `state_info(path)` | compact snapshot metadata |
| `mark_restarted(state)` | increment the `restarted` counter for a fresh process |
| `definition_result(state, params)` | LSP definition locations |
| `references_result(state, params)` | LSP reference locations across open documents |
| `document_highlight_result(state, params)` | whole-word highlights in one document |
| `completion_result(state, params)` | symbol completion items |
| `word_at_position(text, line, character)` | identifier under a position |
| `state_disk_checksum(path)` | current validated snapshot checksum |
| `save_state_checked(path, state, expected)` | compare-and-swap snapshot save |
| `parse_args(arguments)` | parsed CLI options |
| `run_command(arguments)` | testable CLI result |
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
errors, shutdown/exit, CLI help text, state round-trips, backup recovery,
checksum rejection, frame fault classification, cancellation scheduling,
request queueing, definition/references/completion, document highlights,
workspace symbol locations, stale-version edit protection,
optimistic-concurrency saves, CLI replay, exactly-once receipt accounting,
persisted restart counters, persisted queue/cancellation state, inline
`--option=value` parsing, `--frame-report` fault summaries,
hardened-stream processed counts, persisted-counter agreement across reloads
and failed writes, whitespace-tolerant frame resynchronization, empty search
needles, `--verbose` CLI summaries, fractional-position and malformed-queue
guards, counter and duplicate-document sanitisation, trailing scheduled-cancel
persistence, and inline `--state=` restore. It
also checks missing primary recovery, malformed persisted documents and counter
types, malformed-value guards across every public helper, strict JSON-RPC
version/id/params validation, and CLI option containers with wrong types.
