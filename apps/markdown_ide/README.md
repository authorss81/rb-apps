# markdown_ide

Live terminal markdown editor for Redblue with an AST outline and HTML preview.

## Features

- Parse markdown into block AST (headings, paragraphs, lists, blockquotes, fenced code, GFM tables, horizontal rules)
- Variable-length backtick and tilde fences with language info and unclosed-fence tracking
- Inline emphasis, strong, strikethrough, code spans, links, images, autolinks and escaping
- Generate heading outline with stable slugs
- Render HTML fragment/document and terminal preview, including aligned tables
- Line-oriented live editor commands (`:goto`, `:set`, `:open`, `:append`, `:delete`, `:w`, `:o`, `:q`, etc.)
- Editing helpers for duplicate/move/indent/dedent/trim/search/replace-all
- Non-interactive CLI commands for outline/html/preview/check/init/edit/stats/search/replace operations
- Atomic saves, SHA-256 content hashes, `.bak` backups, and recovery or quarantine of unreadable files; existing regular files and backups keep their permission bits by copying from the verified source template into an empty reserved temp before content is written (fails closed if preservation fails), while ownership/ACLs and new-file modes cannot be controlled because the runtime exposes no chmod/stat-mode API (see `docs/ledger/markdown_ide.md` MDI-012)
- Advisory lock files with stale-owner detection, lock acquire/refresh/release/status CLI commands, and locked saves that reject stale expected hashes
- Session save/load/clear/restore with fail-closed authenticated HMAC-SHA256 integrity tags keyed by `MARKDOWN_IDE_SESSION_KEY` in the process environment (or an explicit runtime-configured key); unkeyed SHA-256 is retained only as a non-authenticating corruption checksum helper and unkeyed session files are rejected for save, shape validation, restore and recovery. Document paths are canonicalized/normalized consistently on save and load, including absolute paths inside the working directory, and URLs reject protocol-relative and backslash-confusable forms. Backup recovery and `:session`/`:restore` live commands are preserved.
- Temporary-file and stale-lock cleanup through `--clean` and `:clean`
- Terminal rendering strips C0 control/escape characters from document lines, headings, previews, status messages, and CLI output; corrupt UTF-8/NUL documents are quarantined and recovered from backup while oversized or transiently unreadable files are left untouched

## Run

```sh
rb run src/main.rb [FILE]
rb run src/main.rb --outline FILE
rb run src/main.rb --html FILE
rb run src/main.rb --preview FILE
rb run src/main.rb --check FILE
rb run src/main.rb --init FILE [TITLE]
rb run src/main.rb --set-line FILE N TEXT
rb run src/main.rb --delete-line FILE N
rb run src/main.rb --append FILE TEXT
rb run src/main.rb --insert FILE N COL TEXT
rb run src/main.rb --get-line FILE N
rb run src/main.rb --verify FILE
rb run src/main.rb --hash FILE
rb run src/main.rb --backup FILE
rb run src/main.rb --recover FILE
rb run src/main.rb --restore FILE
rb run src/main.rb --stats FILE
rb run src/main.rb --search FILE TEXT
rb run src/main.rb --replace FILE FROM TO
rb run src/main.rb --lock-status FILE
rb run src/main.rb --lock-acquire FILE [SESSION]
rb run src/main.rb --lock-refresh FILE [SESSION]
rb run src/main.rb --lock-release FILE [SESSION]
rb run src/main.rb --lock-remove-stale FILE
rb run src/main.rb --clean FILE
rb run src/main.rb --session-save FILE [SESSION]
rb run src/main.rb --session-load SESSION
rb run src/main.rb --session-clear SESSION
rb run src/main.rb --session-restore SESSION
rb run src/main.rb -- FILE
```

## Tests

```sh
rb test
```

## Notes

The Redblue runtime exposes line-oriented input only, so live editing uses command lines followed by Enter (not raw keypress handling).
