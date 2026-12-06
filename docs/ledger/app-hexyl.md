# app-hexyl findings ledger

This file records app-hexyl-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by this slice.

| ID | Status | Target | Summary |
| --- | --- | --- | --- |
| HEXYL-001 | [BLOCKED_BY_CORE] | app-hexyl / stdlib files | Redblue `files.read` returns UTF-8 text and there is no binary-safe byte reader. app-hexyl can dump any valid UTF-8 byte sequence (including NUL), but rejects files with invalid UTF-8 instead of rendering arbitrary binary data. | `bytes.read(path)` / `files.read_bytes(path)` are unavailable; app-hexyl calls `files.read(path)` and catches invalid-UTF-8 failures. |
| HEXYL-002 | [BLOCKED_BY_CORE] | app-hexyl / core stdin | Redblue exposes line-oriented `input()` but no raw or single-key terminal event API, and EOF is only observable as an empty line. Interactive navigation reads one command per line and waits for Enter, and a blank line (therefore EOF) quits. | `set key to input()` then compare the whole line; no `console.read_key` or explicit EOF API exists. |
| HEXYL-003 | [BLOCKED_BY_CORE] | app-hexyl / stdlib terminal | No terminal-size, ioctl, resize-signal, or stdout-is-a-tty API is exposed. The layout uses fixed `--width` and `--rows` values, and `--color=auto` falls back to plain output because tty detection is impossible; callers must pass `--color` to force ANSI colors. | `terminal.size()` / `console.is_tty()` are unavailable; app-hexyl hard-codes defaults and treats `auto` as plain. |
| HEXYL-004 | [BLOCKED_BY_CORE] | app-hexyl / stdlib files | No byte-seek or offset-read API is exposed. app-hexyl loads the whole file into memory and slices the requested window, so very large files are read and held in full even when only one page is displayed. | `files.read_from(path, offset, length)` / `files.seek(path, offset)` are unavailable; app-hexyl calls `files.read(path)` and applies `hx_clamp_offset` and `hx_visible_finish` in memory. |
| HEXYL-005 | [BLOCKED_BY_CORE] | app-hexyl / CLI exit status | Redblue exposes no process-exit or status-code API. The CLI validates options and prints descriptive `Error: ...` diagnostics, but a failed run still exits 0, so scripts must inspect stderr. | `exit(code)` / `process.exit(code)` are unavailable; `main` prints errors and returns normally. |

Slice hardening did not require additional core features: the hex formatter,
byte classifier, ANSI styling, ASCII panel, offset/page navigation, text and
hex-pattern search with forward/backward wrapping, active-match highlighting,
quoted command parsing with escapes, C1/bidi-safe diagnostic sanitization,
terminal-safe JSON escaping, non-mutating command state, line-oriented command
state machine, JSON renderer, and deterministic tests all use existing Redblue
text, list, record, JSON, math, and file APIs.
