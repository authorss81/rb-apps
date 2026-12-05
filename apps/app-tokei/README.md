# app-tokei

Fast code statistics CLI for Redblue. It walks one or more paths, detects the
language of each source file, and reports total lines, code lines, comment
lines, and blank lines by language.

The design follows the counting model used by established code statistics
tools such as Tokei: every physical line is counted exactly once. A line that
contains both code and a comment counts as code, a line that contains only a
comment counts as a comment, and a line with no code or comment text counts as
blank. Block comments and nested block comments are tracked across lines, and
comment markers inside string literals are ignored.

## Usage

```sh
rb run src/app-tokei.rb
rb run src/app-tokei.rb src tests
rb run src/app-tokei.rb --files
rb run src/app-tokei.rb --json
rb run src/app-tokei.rb --languages=rust,python --sort=lines
```

Run from the application directory, or use the full path to the entry file.

## Options

| Option | Description |
| --- | --- |
| `--files` | Show a per-file table before the language summary. |
| `--json` | Print the report as JSON instead of a text table. |
| `--languages LIST` | Only count comma-separated languages, such as `rust,python`. |
| `--exclude LIST` | Skip comma-separated file or directory names or path fragments. |
| `--hidden` | Include hidden files and directories. |
| `--no-ignore` | Include default ignored directories such as `node_modules`, `target`, and `vendor`. |
| `--sort FIELD` | Sort by `files`, `lines`, `code`, `comments`, `blanks`, or `name`. |
| `--asc`, `--desc` | Choose ascending or descending order. |
| `-h`, `--help` | Show help text. |
| `-V`, `--version` | Show the version. |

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
and plain text.

Extensionless project files are recognised by name, including `Makefile`,
`Dockerfile`, `CMakeLists.txt`, `Gemfile`, and `Rakefile`. Redblue `.rb` files
are reported as Redblue and accept both `//` and `/* ... */` comments.

## Development

```sh
rb test
rb lint src/modules/tokei_core.rb
rb format --check src/modules/tokei_core.rb
```

Tests use the deterministic fixture tree under `tests/fixtures/` and also
exercise pure counting helpers directly.
