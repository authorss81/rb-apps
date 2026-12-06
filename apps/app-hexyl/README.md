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
  src/app-hexyl.rb                  entry point
  src/modules/hexyl_core.rb         classifier, renderer, navigation, CLI
  modules/                          symlink used by imports from the app root
  tests/app-hexyl_test.rb           deterministic unit and integration tests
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

# Machine-readable visible page
rb run src/app-hexyl.rb --json FILE

# Read valid UTF-8 from standard input
cat FILE | rb run src/app-hexyl.rb -
```

## Options

| Option | Description |
| --- | --- |
| `-o`, `--offset N` | Start at byte offset `N` (decimal, `0x` hex, `0b` binary, or `0o` octal). |
| `-l`, `--length N` | Show at most `N` bytes from the offset. |
| `-w`, `--width N` | Bytes per line, 1-64 (default 16). |
| `-r`, `--rows N` | Rows per page, 1-200 (default 16). |
| `--color[=MODE]` | Color mode: `auto`, `always`, or `never`. `--color` alone means `always`. |
| `--no-color`, `--plain` | Disable ANSI coloring. |
| `-i`, `--interactive`, `--tui` | Start the line-oriented viewer. |
| `--json` | Print the visible page as JSON. |
| `-h`, `--help` | Show help. |
| `-V`, `--version` | Show the version. |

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
| `width N`, `rows N` | Change the layout. |
| `color on\|off\|auto` | Toggle ANSI coloring. |
| `reload`, `refresh` | Re-read the file or refresh the status. |
| `h`, `help`, `?` | Toggle help. |
| `q`, `quit`, blank line | Quit. |

## Byte classes

| Class | Bytes | ANSI color |
| --- | --- | --- |
| `nul` | `0x00` | bright red |
| `control` | `0x01`-`0x08`, `0x0b`, `0x0c`, `0x0e`-`0x1f`, `0x7f` | bright yellow |
| `whitespace` | tab, line feed, carriage return, space | bright blue |
| `printable` | `0x21`-`0x7e` | bright green |
| `high` | `0x80`-`0xff` | bright magenta |

The ASCII panel shows printable bytes literally and every other byte as `.`.

## Development

```sh
rb test
rb lint src/modules/hexyl_core.rb
rb format --check src/modules/hexyl_core.rb
```

## Core limitations

Redblue reads files as UTF-8 text and exposes no binary-safe reader, raw
single-key input, terminal-size detection, or process exit status. The app
therefore rejects non-UTF-8 files, waits for Enter after each TUI command,
uses fixed width and row counts, and cannot return a non-zero process status.
These items are recorded in `docs/ledger/app-hexyl.md`.
