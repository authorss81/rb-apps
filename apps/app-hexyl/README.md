# app-hexyl

A terminal hex viewer for Redblue. It renders a classic offset / hexadecimal /
ASCII layout, colors bytes by class, and supports offset and page navigation.
The renderer, byte classifier, argument parser, and navigation state machine
are pure functions, so the app is deterministic and testable without a terminal.

The design follows established hex viewers such as `hexyl` and `xxd`: every
visible line starts with an absolute offset, shows grouped hex bytes, and ends
with an ASCII panel where non-printable bytes appear as `.`.

## Layout

```
apps/app-hexyl/
  README.md
  rb.toml
  redblue.manifest
  src/app-hexyl.rb                  legacy entry point
  src/app-hexyl.rbl                 canonical entry point
  src/modules/hexyl_core.rb         classifier, renderer, navigation, CLI
  src/modules/hexyl_store.rbl       durable bookmarks and session store
  modules/                          symlink used by imports from the app root
  tests/app-hexyl_test.rb           deterministic unit and integration tests
  tests/app-hexyl_test.rbl          persistence, CLI and edge-case tests
  tests/app-hexyl_edge_test.rbl     parser, store-shape and statistics edge cases
  tests/app-hexyl_hardening_test.rbl defensive numeric, geometry and store inputs
  tests/app-hexyl_resilience_test.rbl xxd offsets, CAS recovery, limits and aliases
  tests/app-hexyl_interop_test.rbl  od-style dumps, plain hex and refresh behavior
  tests/app-hexyl_production_test.rbl reverse-loop safety, repair-on-prune and CLI conflicts
  tests/app-hexyl_streaming_edge_test.rbl chunk-boundary windows, ranges and binary safety
  tests/app-hexyl_pager_stream_test.rbl pager page streams and bounded row streaming
  tests/app-hexyl_slice3_final_edge_test.rbl failure paths, persistence, CAS conflicts and CLI aliases
```

## Usage

From `apps/app-hexyl`:

```sh
# Print the first page and exit
rb run src/app-hexyl.rb FILE

# Force ANSI colors in a pipe
rb run src/app-hexyl.rb --color --width 16 FILE

# Start at hex offset 0x40 and show 128 bytes
rb run src/app-hexyl.rb --offset 0x40 --length 128 FILE

# Start the line-oriented viewer
rb run src/app-hexyl.rb -i FILE

# Jump to the first text or byte-pattern match
rb run src/app-hexyl.rb --search "needle" FILE
rb run src/app-hexyl.rb --search-hex "41 42" FILE

# Change the ASCII-panel border frame
rb run src/app-hexyl.rb --border unicode FILE
rb run src/app-hexyl.rb --border none FILE

# Emit every page as a form-feed stream for an external pager
rb run src/app-hexyl.rb --pager FILE | less -R

# Stream the whole selected window as rows, without page furniture
rb run src/app-hexyl.rb --stream --skip 4096 --length 65536 FILE

# Machine-readable visible page
rb run src/app-hexyl.rb --json FILE

# File and store statistics (plain text or JSON)
rb run src/app-hexyl.rb --stats FILE
rb run src/app-hexyl.rb --stats --json FILE

# View the bytes encoded in a hex dump
rb run src/app-hexyl.rb --from-hex dump.txt

# Validate or repair the bookmark store, and union another writer's store
rb run src/app-hexyl.rb --check-store
rb run src/app-hexyl.rb --repair-store --store state.json
rb run src/app-hexyl.rb --merge-store teammate.json --store state.json FILE
rb run src/app-hexyl.rb --merge-store teammate.json --store state.json

# Drop bookmarks and sessions whose files no longer exist
rb run src/app-hexyl.rb --prune-store --store state.json

# Read valid UTF-8 from standard input
cat FILE | rb run src/app-hexyl.rb -
```

## Options

| Option | Description |
| --- | --- |
| `-o`, `--offset N` | Start at byte offset `N` (decimal, `0x` hex, `0b` binary, or `0o` octal; `_` digit separators and a leading `+` are accepted). `--skip` and `--seek` are aliases. |
| `-l`, `--length N` | Show at most `N` bytes from the offset. |
| `-w`, `--width N` | Bytes per line, 1-64 (default 16). `--columns` and `--cols` are aliases. |
| `-r`, `--rows N` | Rows per page, 1-200 (default 16). `--lines` and `--height` are aliases. |
| `-s`, `--search TEXT` | Jump to the first occurrence of UTF-8 text. `--find` is an alias. |
| `-x`, `--search-hex HEX` | Jump to a byte pattern such as `41 42`, `0x4142`, or `41:42`. `--find-hex` is an alias. |
| `--color[=MODE]` | Color mode: `auto`, `always`, or `never`. `--color` alone means `always`. |
| `--no-color`, `--plain` | Disable ANSI coloring. |
| `-i`, `--interactive`, `--tui` | Start the line-oriented viewer. |
| `--json` | Print the visible page as JSON. |
| `-u`, `--uppercase` | Render hex digits in uppercase; `--lowercase` restores lowercase. |
| `--group-size N` | Group bytes in the hex panel, 0-64; `0` disables grouping. `--group` is an alias. |
| `--ascii`, `--no-ascii` | Show or hide the ASCII panel (`--hex-only` is an alias). |
| `--squeeze`, `--no-squeeze` | Collapse repeated rows into `*`, or show every row. |
| `--pager`, `--no-pager` | Emit every page as a form-feed (`\f`) stream for an external pager, or print only the selected page. Redblue has no process-spawn API, so app-hexyl writes the page stream and leaves display to the caller. |
| `--stream`, `--no-stream` | Stream the whole `--skip`/`--length` window as rows without repeating the header and footer. |
| `--border STYLE` | ASCII-panel frame: `ascii` (default), `unicode`, or `none`. `--border=STYLE` works too; `--no-border` means `none`. |
| `--chunk-size N` | Byte-window chunk size, 1-1048576 (default 4096). `--buffer-size` is an alias. Streaming and pager rows copy at most one chunk at a time; the CLI still reads the whole UTF-8 file first because core exposes no seek or binary reader. |
| `--store PATH` | Bookmark and session store file (default `.hexyl-bookmarks.json`). `--bookmark-file` is an alias. |
| `--bookmark NAME` | Save the current offset as `NAME`. |
| `--goto-bookmark NAME` | Jump to a saved bookmark. |
| `--list-bookmarks` | List saved bookmarks (FILE is optional). `--bookmarks` is an alias. |
| `--save-session`, `--restore-session` | Save or restore the current view for FILE. |
| `--merge-store PATH` | Union bookmarks and sessions from another store into `--store`; FILE is optional for a store-only merge. |
| `--check-store`, `--verify-store` | Validate the store and report recovery, skipped counts, and backup use (FILE optional). |
| `--repair-store` | Validate and rewrite a compacted store, recovering from corrupt entries or backups (FILE optional). |
| `--prune-store` | Drop bookmarks and sessions whose source files no longer exist (FILE optional). `--gc-store` is an alias. |
| `--from-hex PATH` | Decode a hex dump from PATH instead of reading raw bytes. `--hex-input` is an alias. |
| `--stats` | Print file, byte-class, digest, bookmark, and session statistics; combine with `--json` for JSON. |
| `--reverse` | Dump every byte as hex instead of one page. |
| `-O`, `--output PATH` | Write `--reverse` output to PATH instead of stdout. |
| `-h`, `--help` | Show help. |
| `-V`, `--version` | Show the version. |

`--from-hex` accepts `xxd` and `hexdump -C` offsets with or without a colon
(and with or without a space after the colon, including compact forms such as
`00000000:41424344`), traditional space-padded offsets, and GNU `od -A x`
six-digit offsets. ASCII panels delimited by `|`, `>`, or `<` are ignored, and
a dump that is a single continuous hex string is decoded as data rather than
an offset.

## Interactive keys

Every command is followed by Enter because Redblue exposes line-oriented input
only. A blank line, `q`, `quit`, or EOF exits.

| Command | Action |
| --- | --- |
| `n`, `next`, `pgdn` | Next page. |
| `p`, `prev`, `pgup` | Previous page. |
| `j`, `down`, `k`, `up` | Scroll one line. |
| `g`, `home`, `first` | First page. |
| `G`, `end`, `last` | Last page. |
| `g OFFSET`, `:OFFSET`, `OFFSET` | Jump to a decimal or hex offset. |
| `g +N`, `g -N`, `:+N`, `:-N` | Jump forward or backward `N` bytes from the current offset. |
| `s`, `find`, `search` | Repeat the previous search, or search text with `find TEXT`. |
| `find-next`, `find-hex` | Find the next text or hex-pattern match; searches wrap. |
| `S`, `find-prev`, `find-hex-prev` | Find the previous text or byte-pattern match. |
| `x HEX`, `find-hex HEX` | Search for a byte pattern. |
| `width N`, `rows N` | Change the layout. |
| `color on\|off\|auto` | Toggle ANSI coloring. |
| `uppercase`, `lowercase` | Toggle uppercase hex digits. |
| `group N` | Group the hex panel; `0` disables grouping. |
| `ascii`, `no-ascii` | Toggle the ASCII panel. |
| `squeeze`, `no-squeeze` | Toggle collapsing repeated rows. |
| `border STYLE`, `no-border` | Set the ASCII-panel frame to `ascii`, `unicode`, or `none`. |
| `bookmark NAME` | Save the current offset as `NAME`. |
| `bookmarks` | List saved bookmarks for the file. |
| `delete-bookmark NAME` | Forget a saved bookmark. |
| `goto-bookmark NAME` | Jump to a saved bookmark. |
| `save-session`, `restore-session` | Save or restore the current view. |
| `merge-store PATH` | Union bookmarks and sessions from another store. |
| `reload`, `refresh` | Re-read the file and re-run an active search. |
| `h`, `help`, `?` | Toggle help. |
| `q`, `quit`, blank line | Quit. |

## Persistence

Bookmarks and per-file session views live in a small JSON document whose path
is chosen with `--store` (default `.hexyl-bookmarks.json`). Writes are atomic:
the store is compacted, serialized to a content-addressed temporary file, and
renamed into place, so readers never see a half-written document. The previous
valid document is mirrored to `PATH.bak`; if the primary file becomes corrupt,
the reader recovers the last good backup automatically. Invalid JSON,
unsupported versions, and malformed entries are recovered safely; valid
entries are kept and the skipped count is reported internally. Duplicate
bookmark and view keys are collapsed using their `updated` stamp, so repeated
imports and merges stay compact.

Interactive persistence is optimistic: the state carries the digest of the
store it last read and a write is rejected with `bookmark store changed on
disk; reload and retry` when another process changed the file first. This
prevents an unrelated writer from being silently overwritten but is not a true
lock; Redblue exposes no file-locking or atomic compare-and-swap primitive, so
two processes can still race between the digest check and the rename. Before a
compare-and-swap write, the reader also consults `PATH.bak`, so a writer holding
the digest of the recovered backup can repair a corrupt primary instead of being
rejected.
`hs_store_merge` is available for callers that want to union two stores, and
`--merge-store PATH` applies it to the active store before the view is drawn.
When FILE is omitted it performs a store-only merge, so it can be scripted
without opening a data file.
`--check-store` reports whether a store was read cleanly, whether it came from
`PATH.bak`, and how many malformed entries were skipped; `--repair-store`
rewrites the recovered, compacted document so later reads are clean.
`--prune-store` (alias `--gc-store`) inspects every source path in the store,
keeps entries whose files still exist, and rewrites the compacted store without
the rest; it never creates a store that did not already exist.

## Byte classes

| Class | Bytes | ANSI color |
| --- | --- | --- |
| `nul` | `0x00` | bright red |
| `control` | `0x01`-`0x08`, `0x0b`, `0x0c`, `0x0e`-`0x1f`, `0x7f` | bright yellow |
| `whitespace` | tab, line feed, carriage return, space | bright blue |
| `printable` | `0x21`-`0x7e` | bright green |
| `high` | `0x80`-`0xff` | bright magenta |

The ASCII panel shows printable bytes literally and every other byte as `.`.

## Searching

Text searches operate on the exact UTF-8 bytes of the pattern. Hex patterns
accept continuous digits, byte groups separated by spaces, colons, dashes, or
underscores, and optional `0x` prefixes: `4142`, `41 42`, `0x41 0x42`, and
`41:42` all select the bytes `41 42`. A single hex digit is treated as a
whole byte, so `4` selects `0x04`. Continuous searches wrap around the file,
and JSON output reports `search_kind`, `search`, `search_hex`, `search_match`,
and `search_length` so automation can inspect the current match.

Interactive searches accept shell-style quoting so a pattern can contain
spaces: `find "hello world"`, `find 'hello world'`, and `find hello\ world`
all search for the same text. A backslash escapes the next character, and
`\n`, `\t`, and `\r` insert a newline, tab, or carriage return. When color is
enabled, the active match is drawn in reverse video in both the hex and ASCII
panels.

Human-readable headers, footers, and diagnostics replace control characters,
C1 controls, bidi overrides, and other invisible format characters with `?`.
`--json` escapes those characters as `\uXXXX`, so the serialized output stays
valid JSON, preserves the original path for consumers, and is safe to render
in a terminal.

## Development

```sh
rb test
rb lint src/modules/hexyl_core.rb
rb format --check src/modules/hexyl_core.rb
rb format --check src/modules/hexyl_store.rbl
```

## Core limitations

Redblue reads files as UTF-8 text and exposes no binary-safe reader, seek, or
process-spawn API, and no raw
single-key input, terminal-size detection, process exit status, or file-locking
API. The app therefore rejects non-UTF-8 files, waits for Enter after each TUI
command, uses fixed width and row counts, cannot return a non-zero process
status, and can only detect concurrent store changes with a best-effort digest
check before the atomic rename. `--pager` therefore writes a form-feed page
stream for an external pager instead of launching one. These items are
recorded in `docs/ledger/app-hexyl.md`.
