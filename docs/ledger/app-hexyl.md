# app-hexyl ledger

## [BLOCKED_BY_CORE] True binary/large-file constant-memory streaming

- `files.read`/`files.read` via `/dev/stdin` loads the full input as UTF-8 text; there is no byte-stream/chunked file-read API exposed to Redblue apps.
- `bytes.from_text` + in-memory list state means the full file is materialized in memory (`state.data`), so constant-memory streaming for files larger than RAM is not achievable in pure Redblue with current stdlib.
- Binary (non-UTF-8) files cannot be read as raw bytes through `files.read`; `--from-hex` can represent arbitrary bytes, but raw binary path/stdin input is rejected by core UTF-8 decoding.
- Implemented mitigations: row-by-row rendering uses bounded chunk windows (`hx_collect_window`/`hx_read_chunk`), and `--stream`/`--pager` emit incrementally without building one joined whole-document output string.

