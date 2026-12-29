# app-zoxide findings ledger

This file records app-zoxide-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` indexes these blockers alongside
other apps.

| ID | Status | Target | Summary |
|---|---|---|---|
| ZOX-001 | [BLOCKED_BY_CORE] | app-zoxide / stdlib terminal | No raw-terminal, single-key, cursor-control, or terminal-size API exists. `zi` cannot run a full-screen fuzzy picker; it uses a deterministic line-oriented loop where callers send navigation keys or query text one line at a time. `--keys` and `--pick` provide non-interactive operation. |
| ZOX-002 | [RESOLVED] | app-zoxide / CLI exit status | The runtime exposes `sys.exit(code)`. `main` returns `{ok, exit_code, stdout, output, message}` with statuses `0` (success), `2` (option/usage errors), and `1` (runtime errors), and `src/app-zoxide.rb` validates the code and calls `sys.exit` on nonzero failures so failed runs exit nonzero and successful runs exit `0`. |
| ZOX-003 | [BLOCKED_BY_CORE] | app-zoxide / stdlib process | No shell or process-execution API exists. Shell hooks are generated and printed for the user to source or install; the app cannot install them into startup files or execute `bash -n`/`zsh -n`/`fish -n` validation or run side-effect checks on generated hooks. |
| ZOX-004 | [BLOCKED_BY_CORE] | app-zoxide / core concurrency and files | No kernel advisory lock, atomic compare-and-delete, or descriptor-relative rename/unlink API exists. Saves use an exclusive-create `.lock` owner marker, stale-lock claim plus rename tombstone/recheck/restore protocol, release via owner-token rename tombstone, and locked read-merge-write; a hostile same-directory writer can still race a path-based check between validation and syscall. |
| ZOX-005 | [BLOCKED_BY_CORE] | app-zoxide / stdlib files | No `fsync`, directory-sync, or durable-rename API is exposed. A completed rename orders visibility but cannot force the file or directory entry to stable storage. |
| ZOX-006 | [BLOCKED_BY_CORE] | app-zoxide / stdlib files | `path.lstat` exposes only kind/size/is-symlink and `files.create_exclusive` ignores the mode argument (created files follow umask, observed `0644` with umask `022`). The app rejects symlinks, directories, special devices, sensitive paths, and shared temp roots; checks group/other-write `Umask` for key/lock creation; and conditionally validates `mode`/`uid` if a runtime exposes them, but cannot enforce or verify owner-only mode/ownership of existing keys, locks, temp, backup, quarantine, or database files. |
| ZOX-007 | [BLOCKED_BY_CORE] | app-zoxide / stdlib environment | No environment-variable or home-directory API exists. The app reads `/proc/self/environ` for `HOME` and `/proc/self/status` for the real UID; when `HOME` is unavailable it uses `/run/user/<uid>`, fails closed to an empty path when the UID cannot be parsed, and only accepts state paths inside those verified per-user roots. Callers should pass `--db` under that root for a stable location. |
| ZOX-008 | [BLOCKED_BY_CORE] | app-zoxide / stdlib crypto | No native HMAC, AEAD, or constant-time compare API is exposed. Database integrity uses a self-contained pure-Redblue HMAC-SHA-256 over a domain-separated canonical JSON body with a regular-file per-user key and a full-length arithmetic constant-time compare; interpreter timing remains a residual side channel. |
| ZOX-009 | [BLOCKED_BY_CORE] | app-zoxide / stdlib files | No `openat`/`O_NOFOLLOW`, handle-bound `fstat`, or bounded chunked raw-read API exists. Reads use `path.lstat` plus lexical/symlink checks, descriptor pinning through `/proc/self/fd` with `path.same_file`/size rechecks, and `files.open_lines`/`files.next_line` with line and aggregate byte caps; `files.next_line` allocates a complete line before the post-line cap can reject it, and a path-swap race remains between path-based checks and calls. |
| ZOX-010 | [BLOCKED_BY_CORE] | app-zoxide / test harness files | No symlink-creation or hardlink-creation API exists in Redblue. Tests use the committed `tests/modules` symlink fixture for symlink rejection checks; arbitrary transient symlink fixtures require a host harness. |
| ZOX-011 | [BLOCKED_BY_CORE] | app-zoxide / test harness processes | No process spawn/exec/wait API exists. True cross-process lock/quarantine races and direct execution of generated shell hooks cannot be launched from in-app tests; tests use injected lock payloads, owner-token contention/release checks, CLI `main` metadata, and exact hook script content checks. |

Keyed database authentication, strict version/header checks, control-character
rejection and output sanitization, bounded reads/exports/queries/regex/glob and
picker input, malformed-input normalization, symlink/directory/special-path
rejection, legacy migration, backup/quarantine recovery, locked merge-on-save,
persistent CLI commands, and shell hook generation are implemented with existing
Redblue text, path, file, record, list, JSON, time, hash, and UUID APIs.
