# app-tokei

Fast code statistics CLI for Redblue. It walks one or more paths, detects the
language of each source file, and reports total lines, code lines, comment
lines, and blank lines by language.

The design follows the counting model used by established code statistics
tools such as Tokei: every physical line is counted exactly once. A line that
contains both code and a comment counts as code, a line that contains only a
comment counts as a comment, and a line with no code or comment text counts as
blank. Block comments and nested block comments are tracked across lines, and
comment markers inside string literals are ignored. String delimiters are
language-aware: apostrophes are only string openers in languages that use them,
Rust/C-family and OCaml single quotes are treated as validated character
literals (so lifetimes, type variables, and identifier primes are not strings),
and prose or markup formats never treat an apostrophe as a string. Multi-line
state persists across lines for triple-quoted Python strings, JavaScript
template literals, and Rust/C++ raw strings; ordinary single-line string state
is reset at end of line unless the line ends with a continuation backslash.

## Usage

```sh
rb run src/app-tokei.rb
rb run src/app-tokei.rb src tests
rb run src/app-tokei.rb --files
rb run src/app-tokei.rb --json
rb run src/app-tokei.rb --output=json --files
rb run src/app-tokei.rb --languages=rust,python --sort=lines
rb run src/app-tokei.rb --sort name --type rs,py
```

Run from the application directory, or use the full path to the entry file.

## Options

| Option | Description |
| --- | --- |
| `--files` | Show a per-file table before the language summary. |
| `-j`, `--json` | Print the report as JSON instead of a text table. |
| `-o`, `--output FORMAT` | Select `text` or `json` output. Both `--output json` and `--output=json` work. |
| `-l`, `--languages LIST` | Only count comma-separated languages. Names, extensions, and common aliases all work, such as `rust,python`, `rs,py`, or `csharp`. |
| `-t`, `--type LIST` | Alias for `--languages`, for compatibility with established statistics tools. |
| `-e`, `--exclude LIST` | Skip comma-separated file or directory names or path fragments. |
| `--hidden` | Include hidden files and directories. |
| `--no-ignore` | Include default ignored directories such as `node_modules`, `target`, and `vendor`. |
| `--sort FIELD` | Sort by `files`, `lines`, `code`, `comments`, `blanks`, or `name`. Both `--sort FIELD` and `--sort=FIELD` work. |
| `--sort-by FIELD` | Alias for `--sort`. |
| `--asc`, `--desc` | Choose ascending or descending order. |
| `-h`, `--help` | Show help text. |
| `-V`, `-v`, `--version` | Show the version. |

Unknown options, unknown sort fields, unknown output formats, and options that
are missing their value are reported as option errors instead of silently
producing a different report.

Paths default to the current directory. Directories are scanned recursively.
Explicitly named files are always counted, even when they are hidden or match
an ignore rule.

## Supported languages

The built-in language table covers the common source, markup, configuration,
shell, and data formats, including Redblue, Rust, Python, JavaScript,
TypeScript, Go, C, C++, Java, C#, Swift, Kotlin, Scala, Shell, HTML, XML, CSS,
SCSS, JSON, YAML, TOML, Markdown, SQL, PHP, Ruby, Lua, Perl, Haskell, Elixir,
Erlang, Dart, R, Dockerfile, Makefile, Nix, Zig, Nim, Protocol Buffers,
GraphQL, Vue, Svelte, Objective-C, Assembly, PowerShell, F#, OCaml, Clojure,
Lisp, CoffeeScript, Groovy, Julia, Crystal, Vim Script, HCL, CMake, INI, CSV,
Solidity, Fortran, Ada, VHDL, Verilog, TeX, Elm, PureScript, D, WebAssembly,
Racket, GDScript, CUDA, GLSL, HLSL, Vala, Pascal, Prolog, Tcl, Awk, Batch,
Cython, and plain text.

Extensionless project files are recognised by name, including `Makefile`,
`Dockerfile`, `Containerfile`, `CMakeLists.txt`, `Gemfile`, and `Rakefile`.
Filename matching is case-insensitive, so `makefile` and `DOCKERFILE` resolve
to the same definitions. Redblue `.rb` files are reported as Redblue and
accept both `//` and `/* ... */` comments.

## Robustness

The walker keeps a resolved-ancestor guard, ancestor directory-listing
signatures confirmed by a bounded content comparison, a maximum depth, and a
hard total-directory budget, so a directory cycle cannot cause unbounded
recursion or traversal. A listing signature is only treated as a cycle when the
corresponding ancestor and descendant also compare equal by content, so two
different directories that happen to contain the same names are still walked.
Files reached through more than one lexical path are deduplicated by resolved
path before counting, and unreadable paths are reported as errors without
aborting the run. Shadow-module comparisons enforce the same read limit and use
a shared total-frame budget, so a crafted tree cannot make alias detection read
or recurse without bound. Sorted path lists and text-buffered accumulation keep
large trees and result sets from degenerating into cubic or quadratic scans.
Both LF, CRLF, and legacy CR-only line endings are normalised before counting,
and a UTF-8 byte order mark is ignored. Binary files containing NUL bytes are
skipped, and a post-read byte cap rejects files larger than 8 MiB before they
are split into lines. Text output and JSON replace Unicode `Cc`/`Cf` controls,
bidi overrides and isolates, and line/paragraph separators in file paths and
error messages so filenames cannot spoof, reflow, or inject terminal rows.
Numeric columns widen to fit their values instead of truncating counts. Output
and JSON remain deterministic across runs.

Redblue does not expose `stat`, `lstat`, `readlink`, `realpath`, streaming, or
size-inspection calls, so cycle detection relies on the lexically resolved path
plus ancestor listing signatures and bounded content comparison. **A symlink
inside a target directory can point outside the requested root, causing the
walker to read and count arbitrary files outside that tree.** The tool cannot
resolve, reject, or confine such links; run it only on trees whose symlinks you
trust. Two distinct paths to the same directory through hardlinks or unresolved
filesystem links can still be counted separately, and special files such as
FIFOs cannot be distinguished from regular files; see
`docs/ledger/app-tokei.md`. Because the whole file is read before the size cap
is applied, a very large regular file or a link to an endless device can still
consume memory or block before the guard runs.

## Development

```sh
rb test
rb lint src/modules/tokei_core.rb
rb format --check src/modules/tokei_core.rb
```

Tests use the deterministic fixture tree under `tests/fixtures/` and also
exercise pure counting helpers directly.
