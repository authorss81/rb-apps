# app-dust findings ledger

This file records app-dust-specific `[BLOCKED_BY_CORE]` items and supplements
the shared index in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` as required by
`AGENTS.md`.

| ID | Status | Target | Summary | Workaround |
| --- | --- | --- | --- | --- |
| DUST-001 | [BLOCKED_BY_CORE] | app-dust / stdlib files | Redblue exposes no `stat`, `lstat`, or equivalent file-metadata API. Allocated block counts, sparse status, inode/device hard-link identity, file modes, ownership, and permission bits cannot be read from the filesystem. | Accept an injectable `metadata` callback that returns `size`, `allocated` or `blocks`/`block_size`, `sparse`, `inode`, `device`, `is_dir`, `is_file`, `readable`, and `error`. Without it, the CLI reports apparent sizes and treats each path as a separate file. |
| DUST-002 | [BLOCKED_BY_CORE] | app-dust / stdlib files | `files.read` returns decoded UTF-8 text and has no binary-safe or streaming reader. Apparent size is therefore the UTF-8 byte count of readable text; binary and invalid-UTF-8 files cannot be sized exactly. | Catch read failures, report them as zero-byte error nodes with `read_error`, and accept an injected `read_file` callback for byte-exact sizes. |
| DUST-003 | [BLOCKED_BY_CORE] | app-dust / stdlib files | No mount-table, device, or canonical-path API exists, so app-dust cannot discover real mount boundaries by itself. | Accept `--mount-table` text or a file path and an injected `metadata` device value; compare resolved paths and devices, and mark unvisited mount points as explicit boundary nodes. |
| DUST-004 | [BLOCKED_BY_CORE] | app-dust / stdlib concurrency | Redblue has no threads, workers, or parallel traversal primitives. `--concurrency` is a validated policy value rather than a true parallel executor. | Clamp the requested count to 1-32, traverse cooperatively, and keep output deterministic across worker counts. |
| DUST-005 | [BLOCKED_BY_CORE] | app-dust / stdlib terminal | Redblue exposes line-oriented input but no raw-terminal, key-event, cursor, or alternate-screen API. | Render the TUI as deterministic text frames, read one command per line, and keep navigation, expand/collapse, sort, and rendering as pure state transitions that tests can drive directly. |
