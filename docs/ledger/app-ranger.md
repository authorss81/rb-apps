# app-ranger findings ledger

This file records app-ranger-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` is not edited by this app.

| ID | Status | Target | Summary | Workaround |
| --- | --- | --- | --- | --- |
| RANGER-001 | [BLOCKED_BY_CORE] | app-ranger / terminal | Redblue exposes no raw key events, terminal-size query, `isatty`, or ioctl API. | Read one command per line, use `--width`/`--height`, and expose a deterministic `resize W H` command plus `--once`/`--json` modes. |
| RANGER-002 | [BLOCKED_BY_CORE] | app-ranger / concurrency | Redblue exposes no threads or asynchronous filesystem API, so the preview worker cannot run independently of input. | The preview worker is a pure function invoked on every selection change and resize; tests call it directly. |
| RANGER-003 | [BLOCKED_BY_CORE] | app-ranger / files | The files API has no directory-creation or recursive-copy API. | Copy plans accept regular files only. Directory copy is rejected with an explicit `[BLOCKED_BY_CORE]` error instead of performing a partial or unsafe copy. |
| RANGER-004 | [BLOCKED_BY_CORE] | app-ranger / files | The files API has no streaming read, size query, `lstat`, or `realpath` support. | Preview caps lines and columns after reading, rejects known special paths (`/dev`, `/proc`, `/sys`), and reports unreadable files instead of crashing. |
