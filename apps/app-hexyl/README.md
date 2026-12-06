# app-hexyl

A hex viewer for Redblue with colored byte classes, a fixed-width ASCII panel,
and byte-offset/page navigation. The layout follows established hex tools such
as `hexyl`: a zero-padded offset, grouped hexadecimal bytes, and a printable
ASCII column.

## Usage

```sh
rb run src/app-hexyl.rb FILE
rb run src/app-hexyl.rb --color --bytes 8 FILE
rb run src/app-hexyl.rb --offset 0x40 --length 128 FILE
rb run src/app-hexyl.rb --base dec --group 4 FILE
rb run src/app-hexyl.rb --interactive FILE
```

Use `-` as the file name to read UTF-8 text from standard input. This cannot be
combined with `--interactive`, because both commands and file data would need
the same stream.

## Options

| Option | Description |
| --- | --- |
| `-o, --offset N` | Start at byte offset `N`. Accepts `0x`, `0o`, `0b`, trailing `h`, underscores, and `k`/`M`/`G` suffixes. |
| `-l, --length N` | Show at most `N` bytes. `all` or `rest` shows the remainder. |
| `-b, --bytes N` | Bytes per line, from 1 to 64. The default is 16. |
| `-g, --group N` | Group bytes inside a line. The default is 1. |
| `-p, --page N` | Start at zero-based page `N`. |
| `--lines N` | Lines per page for interactive navigation. The default is 16. |
| `--base hex\|dec` | Offset base. The default is hexadecimal. |
| `--offset-width N` | Zero padding for offsets. The default is 8 for hex and 10 for decimal. |
| `--ascii`, `--no-ascii` | Show or hide the ASCII panel. It is shown by default. |
| `--color`, `--no-color` | Enable or disable ANSI byte-class colors. Colors are off by default for stable redirected output. |
| `--uppercase`, `--lowercase` | Choose uppercase or lowercase hexadecimal digits. |
| `--interactive` | Read navigation commands from standard input. |
| `--legend` | Print the byte-class legend before the dump. |
| `-h, --help` | Show help text. |
| `-V, --version` | Show the version. |

## Byte classes

Each byte is assigned one class and one ANSI color:

| Class | Bytes | Color |
| --- | --- | --- |
| `null` | `0x00` | dim gray |
| `whitespace` | tab, LF, VT, FF, CR, space | blue |
| `control` | other C0 controls and DEL | magenta |
| `ascii` | printable ASCII | green |
| `non_ascii` | `0x80` through `0xff` | yellow |
| `invalid` | helper input outside 0-255 | red |

The ASCII panel prints printable ASCII bytes and a dot for every other byte.

## Offset navigation

Interactive mode is line-oriented because Redblue does not yet expose raw key
events. Enter a command and press Enter:

```
n, next, down        next page
p, prev, up          previous page
g, top, home         first page
G, end, bottom       last page
goto OFFSET          jump to a byte offset
line N               jump to line N (zero based)
page N               jump to page N (zero based)
bytes N              set bytes per line
group N              set the byte group size
length N|all         limit the visible bytes
ascii [on|off]       toggle the ASCII panel
color [on|off]       toggle ANSI colors
base hex|dec         choose the offset base
help, ?              show command help
q, quit, exit        leave the viewer
```

A blank line or end-of-input exits interactive mode.

## Development

```sh
rb test
rb lint src/modules/hexyl_core.rb
```

The tests cover byte classification, ANSI mapping, offset parsing, hexadecimal
formatting, grouped rendering, the ASCII panel, page navigation, command
parsing, file loading, and CLI integration.

## Limitations

The core `files.read` API returns UTF-8 text only, so arbitrary binary files
cannot currently be loaded directly; a hex-encoded or text input works. Raw
single-key input, terminal-size detection, and non-zero process exit codes are
also unavailable in the core. These blockers are recorded in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` (and summarized in
`docs/ledger/app-hexyl.md`).
