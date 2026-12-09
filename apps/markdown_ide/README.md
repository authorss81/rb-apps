# markdown_ide

Live terminal markdown editor for Redblue with an AST outline and HTML preview.

## Features

- Parse markdown into block AST (headings, paragraphs, lists, blockquotes, fenced code, horizontal rules)
- Generate heading outline with stable slugs
- Render HTML fragment/document and terminal preview
- Line-oriented live editor commands (`:goto`, `:set`, `:open`, `:append`, `:delete`, `:w`, `:o`, `:q`, etc.)
- Non-interactive CLI commands for outline/html/preview/check/init/edit operations
- Atomic saves, SHA-256 content hashes, `.bak` backups, and recovery or quarantine of unreadable files
- Advisory lock files with stale-owner detection plus locked saves that reject stale expected hashes
- Session save/load with integrity validation, backup recovery, and `:session`/`:restore` live commands

## Run

```sh
rb run src/main.rb [FILE]
rb run src/main.rb --outline FILE
rb run src/main.rb --html FILE
rb run src/main.rb --preview FILE
rb run src/main.rb --check FILE
rb run src/main.rb --init FILE [TITLE]
rb run src/main.rb --verify FILE
rb run src/main.rb --hash FILE
rb run src/main.rb --backup FILE
rb run src/main.rb --recover FILE
rb run src/main.rb --session-save FILE [SESSION]
rb run src/main.rb --session-load SESSION
rb run src/main.rb -- FILE
```

## Tests

```sh
rb test
```

## Notes

The Redblue runtime exposes line-oriented input only, so live editing uses command lines followed by Enter (not raw keypress handling).
