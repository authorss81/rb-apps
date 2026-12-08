# app-jq findings ledger

This file records app-jq-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by this slice.

| ID | Status | Target | Summary | Missing API |
| --- | --- | --- | --- | --- |
| JQ-001 | [BLOCKED_BY_CORE] | app-jq / CLI exit status | Redblue exposes no process-exit or status-code API. The library still models jq's documented `--exit-status` values (`0`, `1`, `4`, `5`) and the CLI returns them in the result record, but the `rb run` wrapper always exits `0`, so shell automation must inspect the returned record or stderr. | `exit(code)` / `process.exit(code)` are unavailable; `main` cannot propagate a non-zero process status. |
| JQ-002 | [BLOCKED_BY_CORE] | app-jq / stdlib streaming input | Redblue exposes no streaming file or stdin reader. The JSON scanner consumes concatenated JSON and NDJSON one record at a time and isolates per-record failures, but the CLI must read the whole stdin/file text before that incremental scan starts. A producer that never closes its stream therefore cannot be consumed incrementally. | `files.stream(path)` / `stdin.read_chunk()` are unavailable; only `files.read(path)` and line-oriented `input()` exist. |
| JQ-003 | [BLOCKED_BY_CORE] | app-jq / stdlib raw bytes | The files/stdin APIs return decoded text, with no raw-byte read call. `jq_parse_bytes` and `cli_run_bytes` validate UTF-8 byte lists and return controlled errors, but the CLI cannot validate raw bytes arriving on stdin before Redblue decodes them. | `bytes.read(path)` / `stdin.read_bytes()` are unavailable; `files.read(path)` returns text. |
| JQ-004 | [BLOCKED_BY_CORE] | app-jq / stdlib file size | No file-size or `stat` API exists, so a named file or `/dev/stdin` cannot be checked before `files.read` allocates its full contents. The CLI applies the configurable `max_input_chars`/`max_input_bytes` caps immediately after the read and before parsing or ingesting, so oversized input is rejected without further processing, but the initial read remains unbounded by core. | `files.size(path)` / `files.stat(path)` / `files.read_chunk(path, n)` are unavailable; the CLI calls `files.read(path)` and then checks the returned text against the configured limits. |

No additional core features were needed for JSON scanning, byte/line/column
offsets, filter lexing and parsing, path navigation, constructors, variables,
`map`/`select`/`reduce`, builtins, stream isolation, UTF-8 validation of byte
lists, depth/step budgets, or the deterministic tests.
