# app-delta findings ledger

This file records app-delta-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index.

| ID | Status | Target | Summary | Workaround |
| --- | --- | --- | --- | --- |
| DELTA-001 | [BLOCKED_BY_CORE] | app-delta / core stdin | Redblue exposes line-oriented `input()` but no raw or single-key terminal event API, and EOF is only observable as an empty line. The interactive viewer must read a command line and wait for Enter instead of reacting to `j`, `k`, `q`, and space immediately; an empty line is treated as quit so Ctrl-D and `</dev/null` exit cleanly. | `set key to input()` then compare the whole trimmed line; no `console.read_key` or explicit EOF API exists. |
| DELTA-002 | [BLOCKED_BY_CORE] | app-delta / stdlib terminal | No terminal-size, ioctl, or resize-signal API is available. `--mode auto` uses a fixed default width and cannot reflow side-by-side columns when the window is resized during the viewer. | Terminal width comes from `--width`, the `COLUMNS` environment variable, or the default `100`; allow `--width` and `--side-by-side`/`--unified` to override layout explicitly. |
| DELTA-003 | [BLOCKED_BY_CORE] | app-delta / stdlib terminal | Redblue exposes no `isatty` API, so the app cannot ask the runtime whether stdout is a terminal. | Inspect `/proc/self/fdinfo/1`, parse the octal `flags:` field, and treat `flags % 4 == 2` (`O_RDWR`) as a tty; allow `--tty`/`--no-tty` to override. |
| DELTA-004 | [BLOCKED_BY_CORE] | app-delta / CLI exit status | Redblue exposes no process-exit or status-code API. `dc_main` returns `{ok: no, status: N, message: ...}` and prints descriptive `Error: ...` diagnostics, but the runtime still exits 0 unless the entry point deliberately fails. | The entry point uses a deliberate `assert` whose message includes the recorded status, so failures exit non-zero (the exact `N` is not preserved by the runtime); library callers inspect `ok`/`status` instead. |

The diff parser, renderers, theme engine, highlighter, pager, navigation, and
option parser use existing Redblue text, list, record, math, path, and file
APIs. No additional core features were required for the deterministic tests.
