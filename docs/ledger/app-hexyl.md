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
| HEXYL-006 | [BLOCKED_BY_CORE] | app-hexyl / stdlib files | No file-locking or advisory-lock API is exposed. Bookmark and session writes use a content-addressed temporary file plus `files.rename`, which prevents partial reads, and interactive writes pass the digest they last read so a stale writer is rejected. The check and the rename are still separate calls, so two processes can race between them and the loser is reported rather than serialized through a lock. | `files.lock(path)` / `flock` / `files.try_lock(path)` are unavailable; `hs_store_write_cas` reads the store through the backup-aware reader, compares its digest, then calls `hs_store_write`, which writes `path + ".tmp." + digest` and renames it over the target. |
| HEXYL-007 | [BLOCKED_BY_CORE] | app-hexyl / stdlib files | The files API has no `fsync`/`fdatasync` or explicit flush call. The primary store and its `PATH.bak` recovery copy are written through a temporary sibling followed by `files.rename`, which recovers from process crashes, but neither rename can be forced to stable storage before success, so power-loss durability depends on the operating system writeback policy. | `files.rename(tmp, path)` is atomic but has no durability argument; `files.fsync(path)` is unavailable, so `hs_store_write` reports success after both renames return. |
| HEXYL-008 | [BLOCKED_BY_CORE] | app-hexyl / stdlib files | No directory-creation API is exposed. A `--store` or `--output` path must have an existing parent directory; `files.write` reports a descriptive failure instead of creating nested folders. | `files.mkdir(path)` / `files.mkdir_all(path)` are unavailable; `hs_store_write` and `hx_write_bytes` call `files.write` and surface the parent-directory error. |
| HEXYL-009 | [BLOCKED_BY_CORE] | app-hexyl / pager | Redblue exposes no process-spawn or shell API to application code. `--pager` therefore renders every page and writes a form-feed-separated stream to stdout so an external pager such as `less -R` can consume it; app-hexyl cannot launch or wait for a pager process itself. | `process.spawn(cmd)` / `exec(cmd)` are unavailable; `hx_render_pager` joins `hx_pager_pages` with a form feed and the caller pipes it. |

Slice 3 hardening added byte-class statistics (`--stats`, JSON when combined
with `--json`), hex-dump input (`--from-hex`/`--hex-input`), store inspection
and compaction (`--check-store`/`--verify-store`, `--repair-store`), and
explicit store unioning for concurrent writers (`--merge-store` and the
interactive `merge-store PATH` command). It also added source-path listing,
path-removal and empty/count helpers to the store module, tightened CLI
conflict validation, and added deterministic tests for
missing/oversized/invalid inputs, malformed store recovery, merge persistence,
and statistics edge cases. A follow-up hardening pass added `--prune-store`
(alias `--gc-store`), which drops bookmarks and sessions whose source files no
longer exist while keeping live entries, plus tests for idempotent merges,
double-corrupt backups, search wrapping, wide offsets, JSON escaping of unsafe
paths, and quoted interactive searches. A second hardening pass made the offset
clamping, page geometry, hex digit counting/formatting and store tail helpers
defensive against non-numeric or wrong-shaped inputs (returning safe defaults
instead of raising), and added dedicated tests for those guards, fractional
search starts, grouping boundaries, zero-length limits and non-numeric store
versions. A resilience pass added `xxd`/traditional hex-dump offset parsing
(including colon offsets and ASCII-panel trimming), made compare-and-swap writes
repair a corrupt primary from the last good backup when the caller holds the
recovered digest, guarded `hx_visible_finish` against non-numeric limits, and
added tests for backup-assisted recovery, backup cleanup on delete, view-limit
guards and complete CLI alias coverage. An interoperability pass extended
hex-dump input to GNU `od -A x` six-digit offsets, `>`/`<` ASCII panels, and
single-token continuous plain hex, made the interactive `refresh` command
re-read the file through the same helper as `reload`, and added tests for
od-style dumps, plain hex decoding, refresh re-search and vanished-file
recovery. A production-hardening pass made `hx_render_reverse` use the actual
data length and fall back to the default width when a width is missing,
non-numeric or non-positive (preventing a zero-width loop), floored fractional
hex-offset widths, made `--prune-store` repair a store recovered from its
backup even when no paths are missing and persist through compare-and-swap so a
concurrent writer is reported instead of clobbered, sanitized reverse-write
diagnostics against control characters, rejected maintenance modes combined
with bookmark/session/hex-input flags, and added tests for CRLF/star/uppercase
hex dumps and JSON row caps.

A final slice-3 completion pass decoded compact `OFFSET:BYTES` hex dumps (with
or without a space after the colon, including four-digit offsets) without
mistaking the offset for data, rejected every `--list-bookmarks` combination
with maintenance, view, bookmark, session and hex-input modes, allowed
`--merge-store` to run without FILE as a store-only merge, and confirmed that
compare-and-swap writes accept the digest of an equivalent non-compacted store
before rewriting it compactly. Tests cover corrupt merge sources leaving the
destination untouched, duplicate bookmark/view compaction keeping the newest
entry, directory-shaped store paths failing cleanly, and compact dumps feeding
search and statistics.

A border-and-window pass added selectable ASCII-panel borders
(`--border ascii|unicode|none`, `--no-border`, and the interactive `border` /
`no-border` commands) while keeping `ascii` as the byte-for-byte default, plus
bounded chunk/window helpers (`--chunk-size`/`--buffer-size`,
`hx_chunk_data`, `hx_read_chunk`, `hx_collect_window`, `hx_load_window`) that
handle short final chunks and windows that cross chunk boundaries. These
helpers operate on data already loaded in memory; they do not provide disk
streaming, which remains covered by HEXYL-004. Tests cover border rendering and
parsing, interactive border changes, chunk sizing and short reads, windows at
boundaries and past EOF, bounded file windows, and deterministic rendering of
high/control/NUL bytes through the hex-dump path without raw escapes.

A streaming-edge pass added exhaustive tests for every chunk/window boundary
combination (unaligned starts, short tails, zero and past-EOF windows, and
windows without an explicit length), exact `--skip`/`--length`/`--width` row
output, all 256 byte values rendered without escapes, clean bounded errors for
invalid-UTF-8 files, binary hex-dump input, and deterministic color-disabled
output. Raw invalid-UTF-8 files remain rejected by `files.read` under HEXYL-001;
`--from-hex` and direct byte lists render arbitrary binary data safely.

These additions did not require new core features beyond HEXYL-006 to HEXYL-008:
the hex formatter, byte classifier, ANSI styling, ASCII panel, offset/page
navigation, text and hex-pattern search with forward/backward wrapping, relative
goto offsets, active-match highlighting, quoted command parsing with escapes,
C1/bidi-safe diagnostic sanitization, terminal-safe JSON escaping, non-mutating
command state, line-oriented command state machine, JSON renderer, durable
bookmark and session store with compaction, merge, backup recovery and
optimistic concurrency detection, hex-dump parsing, reverse output, CLI aliases,
and deterministic tests all use existing Redblue text, list, record, JSON,
math, hash, and file APIs.
