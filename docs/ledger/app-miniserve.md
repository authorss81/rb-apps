# app-miniserve core findings

Findings discovered while implementing `apps/app-miniserve`. These are
limitations of the current Redblue standard library, not defects in the app.
Each item is blocked by core unless noted otherwise.

| ID | Status | Finding |
| --- | --- | --- |
| MINISERVE-TLS-001 | `[BLOCKED_BY_CORE]` | Redblue exposes no TCP listener, bind, or accept API and no TLS serving API. `app-miniserve` can validate PEM certificate/key configuration and report status, but it cannot start a live TLS listener. `--serve --tls` validates the files and then exits with this blocker. |
| MINISERVE-FS-001 | `[BLOCKED_BY_CORE]` | There is no file `stat`/mtime API. Directory listings obtain sizes by reading file content, and conditional requests use SHA-256 content hashes instead of `Last-Modified`/`If-Modified-Since`. |
| MINISERVE-IO-001 | `[BLOCKED_BY_CORE]` | There is no newline-free stdout writer, so `--serve` writes each serialized response with `console.log`. |
| MINISERVE-TIMER-001 | `[BLOCKED_BY_CORE]` | There is no selectable readiness or background timer API. Live connections cannot be reaped by a timer; the connection state machine enforces idle and request timeouts only against an injected clock. |
| MINISERVE-BINARY-001 | `[BLOCKED_BY_CORE]` | The file API is text-only. Arbitrary binary uploads and byte ranges are limited by UTF-8 conversion, and a full-file read of a non-UTF-8 asset returns `500`. A range slice that would split a UTF-8 character is ignored so the full file is served instead of a truncated `206`. |
| MINISERVE-LINK-001 | `[BLOCKED_BY_CORE]` | The files API exposes no `lstat`, `readlink`, or `realpath`, so final-component file symlinks cannot be distinguished from regular files. Directory-component and document-root links are rejected when observable. |
| MINISERVE-CLI-001 | `[BLOCKED_BY_CORE]` | The CLI cannot return a non-zero process status, so command errors are reported in text and through `run_command(...).ok` rather than an exit code. |

## TLS details

`app-miniserve` supports the full configuration surface expected of a TLS
static server:

- `--tls-cert FILE` and `--tls-key FILE` select PEM files.
- `--check-tls` reads both files, confirms certificate and private-key markers,
  and rejects encrypted private keys.
- `--serve --tls` performs the same validation before reporting
  `MINISERVE-TLS-001`.

Only the listener itself is blocked. No plaintext fallback is used when TLS is
requested; the command fails closed with the blocker instead of serving
unencrypted traffic.
