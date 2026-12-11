# app-bat findings ledger

This file records app-bat-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by this slice.

| ID | Status | Target | Summary | Workaround |
| --- | --- | --- | --- | --- |
| BAT-001 | [BLOCKED_BY_CORE] | app-bat / stdlib terminal | Redblue exposes no `isatty`, terminal-size, or ioctl API, so the app cannot ask the runtime whether stdout is a terminal. | Inspect `/proc/self/fdinfo/1`, parse the octal `flags:` field, and treat `flags % 4 == 2` (`O_RDWR`) as a tty; allow `--tty`/`--no-tty` to override. |
| BAT-002 | [BLOCKED_BY_CORE] | app-bat / stdlib files | `files.read` returns UTF-8 text and there is no binary-safe reader, so files with invalid UTF-8 cannot be shown. | Catch the invalid-UTF-8 error and report it; NUL and control-character heuristics plus magic headers still classify binary files. |
| BAT-003 | [BLOCKED_BY_CORE] | app-bat / stdlib git | Standard Git stores objects zlib-compressed under `.git/objects`; Redblue has no zlib/inflate or binary reader. | Read the `.app-git-*` text object store used by `app-git`, and support an explicit `--diff-base` text baseline. |
| BAT-004 | [BLOCKED_BY_CORE] | app-bat / stdlib files | No streaming, seek, stat, or partial-read API is exposed, so a file is loaded in full before its size can be checked. | Read then refuse files above `--max-bytes` (default 64 MiB); apply the same byte cap to `.app-git-*` and `--diff-base` baselines; cap exact diffs by line and cell counts with a safe fallback gutter. |
| BAT-005 | [BLOCKED_BY_CORE] | app-bat / CLI exit status | Redblue exposes no process-exit or status-code API. | `bat_main` prints diagnostics and returns a result; the entry point raises a runtime error when the result is a failure so the process exits non-zero. |
| BAT-006 | [BLOCKED_BY_CORE] | app-bat / stdlib files and text | Binary signatures containing non-ASCII bytes (PNG, gzip, JPEG, xz, 7z, Mach-O, Java class, OLE) cannot be represented as Redblue text or tested with raw byte fixtures, because `files.read` rejects invalid UTF-8 and text literals encode high bytes as UTF-8. | Match only ASCII-safe signatures and hardened ASCII prefixes (`BMP` with validated reserved/DIB fields, `BZh` with a 1-9 block-size digit, `Rar!` with its control-byte marker); treat the remaining formats as unsupported rather than accepting false positives from UTF-8 lookalikes. |

| BAT-007 | [BLOCKED_BY_CORE] | app-bat / runtime limits | The default Redblue step budget (32,000,000 instructions) is reached before a 200 MiB stdin stream finishes, because every input line costs interpreter steps even on the plain fast path. There is no in-language API to raise the budget. | Render stdin line by line with a plain fast path that avoids sanitising, highlighting, binary rescanning, and per-line token records when the line is safe; operators running multi-hundred-megabyte streams set `REDBLUE_MAX_STEPS` (for example `REDBLUE_MAX_STEPS=300000000`). Measured peak RSS for a 200 MiB pipe is about 20 MiB. |
| BAT-008 | [BLOCKED_BY_CORE] | app-bat / stdlib stdin | `input()` returns an empty string both for a blank line and for end-of-file, and never raises or exposes an EOF flag. The streaming reader therefore cannot preserve trailing blank lines or distinguish them from EOF. | Buffer blank runs so interior blank lines are replayed when content follows, and treat 4096 consecutive empty reads as EOF. Trailing blanks (and a genuine run of 4096+ blanks) are dropped rather than emitting an unbounded number of phantom blanks. |
| BAT-009 | [BLOCKED_BY_CORE] | app-bat / stdlib stdin | `input()` raises "stream did not contain valid UTF-8" before returning invalid bytes, and there is no byte-oriented stdin reader. Consequently `--force` cannot display invalid UTF-8 stdin raw. | Detect the UTF-8 read error and emit a binary summary by default. With `--force` or `--binary refuse`, report the same diagnostic and exit non-zero because the bytes are unavailable to the language runtime. |

Slice hardening did not require additional core features. The tokenizers, LCS
diff, app-git JSONL reader, colour profiles, ANSI fallbacks, line-range parser,
binary classifier, sanitizer, renderer, pager, and CLI parser all use existing
Redblue text, list, record, JSON, math, path, and file APIs.
