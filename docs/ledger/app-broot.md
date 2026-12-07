# app-broot findings ledger

This file records app-broot-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by this slice.

| ID | Status | Target | Summary | Workaround |
| --- | --- | --- | --- | --- |
| BROOT-001 | [BLOCKED_BY_CORE] | app-broot / stdlib process execution | Redblue exposes no subprocess, shell, thread, or asynchronous execution API, so a preview hook cannot launch `cat`, `chafa`, or a user-configured command and enforce a wall-clock timeout around it. | Preview hooks accept an injected outcome record from tests or a `--preview-capture` JSON file. The core validates `elapsed`, marks over-budget outcomes as `timeout`, caps output lines/width/bytes, and sanitizes control bytes. Live hooks report `unavailable` instead of pretending a process ran. |
| BROOT-002 | [BLOCKED_BY_CORE] | app-broot / stdlib files | The files API has no directory-creation or recursive-directory API. app-broot cannot create a missing root, trash directory, journal directory, or nested fixture tree at runtime. | Require `--root`, `--trash-dir`, and journal parent directories to exist; tests use checked-in fixture directories and create only files inside them. |
| BROOT-003 | [BLOCKED_BY_CORE] | app-broot / stdlib terminal | Redblue exposes no raw key events, terminal-size query, `isatty`, or ioctl API. app-broot cannot react to single keypresses or discover the real terminal size. | Read one command per line, use `--width`/`--height` defaults, and provide a `resize W H` command plus `--once`/`--json` deterministic modes. |
| BROOT-004 | [BLOCKED_BY_CORE] | app-broot / stdlib files | The files API cannot remove directories. Permanent delete therefore only applies to files; directory removal is rejected by the underlying API and rolled back where possible. | Delete plans target files, use trash moves for recoverable deletion, and report an error if a directory cannot be deleted. |
| BROOT-005 | [BLOCKED_BY_CORE] | app-broot / stdlib files | No `lstat`, `readlink`, `realpath`, file-size, or streaming/partial-read API is exposed. A final-component symlink inside the browsed root is indistinguishable from a regular file, so a link to an outside file or `/dev/zero` can still be followed by `files.read`. The byte/line preview cap and journal-entry cap are therefore applied after reading, not before. | Preview reads reject known special paths (`/dev`, `/proc`, `/sys`) and lexically outside-root paths before calling `files.read`; a later core API that exposes `lstat`/`realpath`/size or a bounded stream reader should replace these guards. The test suite covers special files, outside-root paths, control/NUL bytes, long lines, and journal caps. |

Slice hardening uses the existing Redblue text, list, record, JSON, regex, path,
file, time, and math APIs. The only additional core features required for full
preview isolation are recorded above as BROOT-005.
