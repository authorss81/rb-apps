# app-zoxide findings ledger

This file records app-zoxide-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` indexes these blockers alongside
other apps.

| ID | Status | Target | Summary |
|---|---|---|---|
| ZOX-001 | [BLOCKED_BY_CORE] | app-zoxide / stdlib terminal | No raw-terminal, single-key, cursor-control, or terminal-size API exists. `zi` cannot run a full-screen fuzzy picker; it uses a deterministic line-oriented loop where callers send navigation keys or query text one line at a time. `--keys` and `--pick` provide non-interactive operation. |
| ZOX-002 | [BLOCKED_BY_CORE] | app-zoxide / CLI exit status | No process-exit or arbitrary status-code API is exposed. `main` returns `{ok, exit_code, stdout, output, message}`, and `src/app-zoxide.rb` deliberately triggers an assertion on failure so the process exits nonzero (status 1). The detailed `exit_code` remains available only in the result record. |
| ZOX-003 | [BLOCKED_BY_CORE] | app-zoxide / stdlib process | No shell or process-execution API exists. Shell hooks are generated and printed for the user to source or install; the app cannot install them into startup files or execute `zsh -n`/`fish -n` validation. |
| ZOX-004 | [BLOCKED_BY_CORE] | app-zoxide / core concurrency and files | No file-locking, exclusive-create, or compare-and-swap API exists. Saves use unique temporary files, atomic rename, a `.bak` copy, and a read-merge-write cycle with optional base-snapshot deltas, but two concurrent saves can still interleave between the read and the rename. |
| ZOX-005 | [BLOCKED_BY_CORE] | app-zoxide / stdlib files | No `fsync`, directory-sync, or durable-rename API is exposed. A completed rename orders visibility but cannot force the file or directory entry to stable storage. |
| ZOX-006 | [BLOCKED_BY_CORE] | app-zoxide / stdlib files | No `lstat`, `readlink`, `realpath`, `is_symlink`, or file-identity API exists. Paths are normalized lexically, so symlinked aliases, case-insensitive filesystems, bind mounts, and hard-linked directories can appear as distinct entries. |
| ZOX-007 | [BLOCKED_BY_CORE] | app-zoxide / stdlib environment | No environment-variable or home-directory API exists. The default database is `.zoxide.db` in the current directory rather than an XDG data-directory path; callers should pass `--db` for a stable location. |
| ZOX-008 | [BLOCKED_BY_CORE] | app-zoxide / stdlib crypto | No keyed MAC or HMAC API is exposed. The native database checksum is an unkeyed SHA-256, so it detects accidental corruption but not deliberate forgery. Database fields are treated as untrusted and sanitized, and the README documents the limitation. |

Frecency scoring, partial matching, glob/regex exclusions, legacy migration,
checksummed storage, backup/quarantine recovery, atomic rename, merge-on-save,
the line-oriented picker, generated shell hooks, JSON output, and CLI validation
are implemented with existing Redblue text, path, file, record, list, JSON,
time, hash, and UUID APIs and do not require new core features beyond the gaps
above.
