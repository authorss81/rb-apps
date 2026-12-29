# pass_manager findings ledger

This file records pass_manager-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` cross-app index mirrors the pass_manager
blockers as PM-001 through PM-013.

| ID | Status | Target | Summary |
| --- | --- | --- | --- |
| PM-001 | [BLOCKED_BY_CORE] | pass_manager / stdlib files | No `fsync`, `fdatasync`, or directory-flush API exists. Vault writes stage a unique sibling created with `files.create_exclusive` and commit by atomic rename; `init`/first save creates the final path exclusively to prevent clobbering. An interrupted process leaves the previous vault intact, but neither the temp/final file nor the parent directory can be forced to stable storage before success, so power-loss durability depends on the OS writeback policy. |
| PM-002 | [BLOCKED_BY_CORE] | pass_manager / core concurrency | Core exposes `files.create_exclusive` (used for atomic owner-token lock acquisition, the `.reclaim` guard, and vault init) and `files.rename`, but no flock/fcntl-style advisory limits bound to an owner payload, atomic compare-and-delete, inode-checked unlink, threads, async tasks, timers, select, or poll APIs exist. `acquire_lock` serializes stale-lock reclamation with an exclusive `.reclaim` guard, detaches stale locks by atomic rename under the guard, blocks live owners including same-PID sessions, and releases the guard only when its owner matches; `files.try_lock` exists but returns only a boolean on a path and cannot bind an owner token or reclaim stale locks. A hostile same-directory writer can still race the recheck-to-delete/guard path because core cannot unlink by inode or perform atomic CAS. |
| PM-003 | [RESOLVED] | pass_manager / CLI exit status | The current runtime exposes `sys.exit(code)`. `main` returns `{ok, exit_code, status, message, output, result}` with status 0/1/2, and the CLI entry point calls `sys.exit(exit_code)` when `main` reports failure; `rb run src/pass_manager.rb ...` exits non-zero for failed commands and 0 on success. |
| PM-004 | [BLOCKED_BY_CORE] | pass_manager / core memory | No memory-locking, guarded allocation, or explicit secure-zeroization API exists. Derived keys, decrypted entries, and CLI password arguments live in ordinary Redblue values and can be copied or written to swap by the runtime; pass_manager avoids logging secrets but cannot guarantee they are erased from memory after use. |
| PM-005 | [BLOCKED_BY_CORE] | pass_manager / stdlib files | `path.lstat` supplies kind/size/is-symlink, `path.realpath` resolves existing paths, and `path.same_file` detects existing-file identity (symlink/hardlink aliases), so pass_manager rejects symlinks, directories, devices/FIFOs by kind, oversized files before bounded reads, and live path aliases for copy/backup/restore, then revalidates kind/size/realpath after reading. Parent and leaf components are inspected with unconditional `path.lstat` so dangling symlink parents are no longer skipped by `files.exists()`; destination symlink/temp/rename checks are repeated around writes. Core still exposes no numeric mode/permission field, inode/nlink metadata, hardlink-creation API, `chmod`, `umask`, no-follow open handle, or descriptor-relative open/rename/unlink, so a same-user attacker can still swap a path between precheck and `files.read`/`rename`, tests cannot create dynamic hardlink fixtures, and files inherit the process umask and cannot be verified as owner-only (see PM-010). |
| PM-006 | [BLOCKED_BY_CORE] | pass_manager / stdin | Redblue exposes line-oriented `input()` but no hidden or raw terminal input API and no password-file mode metadata. The CLI refuses plaintext argv `--password`/`-p`, `--new-password`/`--new`, `--secret`/`--entry-password`, and positional entry secrets (argv leaks via `ps`/`/proc`), and reads master/new/entry secrets only from `-file` (regular non-symlink bounded files), `-fd` descriptors in `3..64`, or `-stdin` streams. Descriptor paths are restricted to canonical `/dev/fd/<digits>` or `/proc/self/fd/<digits>` and must resolve via readlink/lstat to an existing regular file with a known size within the limit; pipes/FIFOs, sockets, directories, deleted descriptors, symlinked targets, and oversized streams are refused before reading. It rejects duplicate/mixed sources, dual stdin secrets, reused descriptors, and strips trailing line endings. Core still lacks fcntl/nonblocking-IO flags, a no-follow stream handle, and file-mode metadata, so a same-user fd-path race, blocking swap, world-readable file, or echoed terminal prompt remains on the host/core boundary. |
| PM-007 | [BLOCKED_BY_CORE] | pass_manager / KDF work factor | The HMAC-SHA256 key-derivation loop remains pure Redblue and far below modern offline-cracking work factors. A precomputed 65536-entry XOR table keeps derivation fast enough for the interpreter step budget: default and maximum are now 10000 and 20000 rounds (up from 4096), and password changes migrate vaults below the default to 10000 unless an explicit `--iterations` value is given. Reaching roughly 600000 rounds or using an audited Argon2/PBKDF2 primitive still requires core or stdlib support. |
| PM-008 | [BLOCKED_BY_CORE] | pass_manager / stdlib files | `path.lstat` provides kind/size/is-symlink metadata so the 8 MiB vault/import ceilings (plus a 4 MiB aggregate token budget and 512 KiB per-token cap enforced before decoding), the 4098-character password-file ceiling, and lock-size ceiling are rejected before `files.read`; symlinks, directories, and non-regular kinds such as FIFOs/devices are rejected pre-read and revalidated post-read. Core still exposes no streaming/partial-read API or no-follow open handle and `files.read(path)` re-resolves the path, so a path swapped between precheck and read can still block or allocate before the post-read failure and size cap; full closure requires chunked reads or handle-bound `fstat`. |
| PM-009 | [BLOCKED_BY_CORE] | pass_manager / cooperative lock | `.lock` and `.reclaim` payloads use the lstat-bounded regular-file read path (`MAX_LOCK_CHARS`) and JSON depth/node budgets before parsing; symlink, directory, special-device, and oversized paths are refused before reading. `process_identity` reads `/proc/<pid>/stat` (state plus field-22 start time) through `default_process_root()` probing `/proc`, `/system/proc`, and `/compat/linux/proc`; injected roots are canonicalized against that allowlist and traversal is rejected. Small future epoch skew is clamped as held, while far-future/corrupt timestamps are reclaimed under the exclusive `.reclaim` guard so a crafted lock cannot permanently block the vault; start-time mismatch rejects PID reuse and unavailable procfs fails closed as unknown. Core still lacks portable process-id/liveness/start-time and monotonic-clock APIs, a no-follow descriptor read, nonblocking/fcntl descriptor access, and an atomic unlink-if-owned primitive. |
| PM-010 | [BLOCKED_BY_CORE] | pass_manager / stdlib files | `path.lstat` exposes only kind/size/is-symlink, and current `files.create_exclusive`/`files.write`/`files.rename` expose no enforced mode or `chmod` option. pass_manager passes a `0600` mode hint (`384`) to `files.create_exclusive`, but this runtime ignores the third argument and creates files with process-umask permissions (observed `0644`), so it cannot set or verify owner-only permissions. Core also has no `fsync`/directory-flush API (PM-001), so atomic rename provides crash consistency but not guaranteed stable-storage durability. |
| PM-011 | [BLOCKED_BY_CORE] | pass_manager / stdlib crypto | Core exposes only SHA-256, with no standard AEAD (AES-GCM/ChaCha20-Poly1305), native HMAC, or calibrated modern KDF primitive. pass_manager keeps its self-contained HMAC-SHA256 counter-mode construction, per-entry authentication, and password-derived HMAC-SHA256 vault MAC; `integrity` remains structural corruption detection while `mac` binds the canonical vault body to the derived key. The deterministic caller-nonce sealing helper has been removed: `seal` is the only sealing API and always draws a fresh kernel CSPRNG nonce. Replacing this teaching construction with audited AEAD and a native keyed KDF/MAC still requires core crypto primitives. |
| PM-012 | [BLOCKED_BY_CORE] | pass_manager / stdlib randomness | No native `crypto.random_bytes`/`getrandom` API is exposed. pass_manager obtains random bytes from the kernel CSPRNG via Linux `/proc/sys/kernel/random/uuid`, strictly validating RFC 4122 v4 format and failing closed when unavailable, and accumulates 122 random bits per UUID. `seal` is the only sealing API, validates key/plaintext shape, and always derives a fresh 128-bit kernel CSPRNG nonce with no caller-supplied nonce parameter and no process-global replay cache; there is no deterministic sealing helper. On hosts without that procfs node, random salt/nonce generation fails rather than falling back to `uuid.generate()`. |
| PM-013 | [BLOCKED_BY_CORE] | pass_manager / test harness processes | Pure Redblue exposes no process spawn/fork/exec/shell API, no child wait/exit-status API, and no hardlink-creation API, so in-app tests cannot launch a second `rb` process for genuine concurrent-process lock/init/reclaim coverage, subprocess CLI exit-code assertions, or dynamic hardlink fixtures. Coverage is approximated with runner-visible `PassManager.main` status metadata tests (`exit_code`/`status` 0/1/2), same-process owner-token/guard contention/reclaim tests, and symlink/canonical alias tests; true cross-process and hardlink integration tests require a host shell/CI runner. |

Slice 2 hardening did not require new core features: schema validation,
constant-work byte comparison, UTF-8 BOM tolerance, atomic temporary-file
writes, previous-vault backups, corrupt-vault quarantine and restore,
unsupported-version refusal, cooperative PID-aware locks, stale-lock reclaim,
structured load errors, entry rename/update/stats/export helpers, complete CLI
dispatch, dry-run validation, strict integer parsing, end-of-options handling,
JSON output, cross-process persistence tests, HMAC-SHA256 DRBG password
generation, rejection sampling, control-character rejection and output
sanitisation, random nonces and salts, HMAC-SHA256 vault integrity checks keyed by the check token,
authenticated backup recovery, and bounded iteration/password lengths all use
existing Redblue text, record, JSON, time, math, and file APIs.

Additional hardening in this slice adds case-insensitive search over names, usernames, and
notes; entry duplication; password-strength scoring; weak/reused-password
audits that never return secret values; `--password-file` and
`--new-password-file` input; explicit `restore [FILE] [--force]` with dry-run
and optional authentication; malformed or mismatched decrypted-entry rejection;
and directory/device-path guards for save, backup, copy, and restore. These use
only existing text, list, record, JSON, and file APIs, so no new
`[BLOCKED_BY_CORE]` items were added. `--password-file` reduces shell-history
and process-argument exposure but cannot stop another process with read access
from reading the password file itself; hidden terminal prompting remains
unavailable under PM-006.

Slice 3 hardening adds a bounded `load_vault_limited` read ceiling, per-field entry
limits, a search-query cap, bulk JSON `import` with `--force` and `--dry-run`,
an `info` command (later hardened to require master-password authentication
before showing metadata, backup presence, and lock ownership), recovery of a
missing vault from its backup, lexical
source/destination alias guards for backup, copy, and restore, and `lock_status`
inspection for free, held, stale, and malformed locks. These use only existing
text, list, record, JSON, file, time, and math APIs; the only new limitation is
PM-008, because the file-size and streaming-read APIs needed to reject an
oversized file before reading it are still unavailable.

The extra Slice 3 hardening pass adds an optional per-entry `url` field that is
validated, searched, and preserved across add, update, rename, duplicate,
import, export, save, backup, and recovery; `--no-ambiguous` password
generation that removes `0Oo1lI`; password-file directory, device, missing-path,
and size guards; malformed key-derivation input rejection; a post-write lock
session verification to narrow the reclaim race; and entry-order binding in the
integrity check. All of these use existing text, list, record, JSON, file, time,
and math APIs, so no new `[BLOCKED_BY_CORE]` items were added. Password files
inherit PM-008 because their size is checked after the read.

The security review slice closes the plaintext-secret leak in `--json list`,
`--json search`, and `--json update` by emitting only name/username/url
summaries (the password is never serialized, and list/search also omit notes);
rejects control and bidi format characters in labels and all non-name entry
fields (username, password, notes, url), sanitizes summary/export helpers, and
validates new vault inputs. It makes the `integrity` field mandatory on load
while documenting it as structural corruption detection backed by keyed HMAC
authentication; canonicalizes base64 so whitespace, malformed, and
non-canonical padding are rejected by schema validation and `open`; requires a
strict boolean `overwrite` for import; copies HMAC padding keys instead of
mutating caller-owned lists; and scores password strength with exact class
pools (26/26/10/25/distinct-other) and `floor(length * log2(pool))`.

The hardening also rejects zero/negative/fractional KDF rounds, uses atomic
`files.create_exclusive` locks that block a second same-PID session and reclaim
stale locks with a recheck, checks lstat metadata for symlinks/non-regular/oversized
files before bounded reads and post-read, reserves quarantine names exclusively,
uses exclusive-created temp files and rejects symlink destinations, and refuses
blank or non-text restore/recover passwords. Authenticated recovery no longer
falls back to a backup when the primary vault authenticates with a wrong
password, so a stale backup cannot roll back a rotated master password unless
the supplied password matches the backup. Regression coverage lives in
`tests/pass_manager_hardening_test.rb` plus updated existing suites.
Remaining core limits are tracked as PM-005/PM-008/PM-010 (filesystem TOCTOU,
modes, durability) and PM-002/PM-009 (lock and process identity).

The review fixes add atomic owner-token lock creation with `files.create_exclusive`, a `.reclaim` guard and atomic stale-lock rename reclaim, bounded future clock-skew clamping with far-future/corrupt locks reclaimable under the guard, KDF minimum enforcement at 10000 rounds, password-change backup invalidation/rotation, refusal of plaintext argv password flags, secure file/fd/stdin password sources with symlink/size/duplicate refusal, destination symlink and canonical alias hardening (`path.realpath`/`path.same_file`), and adversarial tests for these behaviors. The round-2 review adds a mandatory password-derived vault MAC
(`hmac-sha256:<hex>` over the canonical vault body, verified by `check_vault`
after the authenticated check token), raises KDF default/max to 10000/20000
with password-change migration to at least the default, bounds JSON depth/nodes
before every `json.parse`, draws nonces from the kernel CSPRNG with strict v4
validation (stateless, 128-bit nonces), adds an exclusive
`.lock.reclaim` guard with owner-checked release, parses `/proc/<pid>/stat`
start time to reject PID reuse with an injectable process root, raises CLI
failures through `sys.exit(exit_code)`, and caps password-strength bits by
distinct characters, repetition period, character sequences, and a small
dictionary. Adversarial regressions live in the tracked
`tests/pass_manager_hardening_test.rb` suite (so both `rb test` and the delta
gate discover them without adding `.rb` files). Residual core limits remain PM-001/PM-002/
PM-005/PM-006/PM-007/PM-008/PM-009/PM-010/PM-011/PM-012/PM-013; in particular
true subprocess/concurrent-process integration tests and dynamic hardlink
fixtures are blocked by the missing process-spawn and hardlink-creation APIs
(PM-013).

The final review hardening makes password rotation report the committed primary
with a warning when backup refresh fails after the new master password is
written (instead of returning failure/`changed: no` and risking lockout),
extends control filtering to variation selectors, Unicode tag characters,
noncharacters, Mongolian free variation selectors, and shorthand/music format
controls, canonicalizes labels with Latin diacritic folding before duplicate
checks so NFC/NFD confusables collide, and rejects NaN, negative, or non-numeric
size limits before any bounded read in `load_vault_limited`, `file_precheck`,
and `read_text_bounded`. Regression coverage is in
`tests/pass_manager_hardening_test.rb`.

The app-fix-197 review hardening removes plaintext entry-secret argv paths
(`--secret`, `--entry-password`, positional `SECRET`, and trailing update
arguments) and adds `--secret-file`/`--secret-fd`/`--secret-stdin` sources with
regular-file/symlink/size guards, descriptor range `3..64`, dual-stdin refusal,
and duplicate-fd refusal across password/new-password/entry-secret sources.
Password audit scoring uses linear-time KMP smallest-period detection, caps
individual scored passwords at 256 characters (overlong passwords are reported
weak as `too long`), tracks total scored characters at 65536, and reports
nonempty entries past the budget in `unscored` as
`not scored (audit budget exhausted)` instead of mislabelling them weak or
hashing secrets beyond the shared reuse-group budget. The deterministic
caller-nonce helper is removed: `seal` is the only sealing API and always draws
a fresh 128-bit kernel CSPRNG nonce with no process-global replay registry.
Vault mutations advance a monotonic `generation`; a sibling `<vault>.anchor`
records the highest saved generation, loads reject rolled-back vaults and
corrupt anchors, normal saves reject lower generations, and an explicit
authenticated recovery/`restore_vault_file` save path may reset the anchor to
the authenticated backup generation. FD secret inputs are restricted to
canonical `/dev/fd/<digits>` or `/proc/self/fd/<digits>` paths resolving to
bounded regular non-symlink files, rejecting pipes/FIFOs, sockets, directories,
deleted descriptors, symlinked targets, and oversized streams before reading;
this remains a path check rather than a no-follow descriptor-bound open.
Unauthenticated `info` redacts version, iterations, entry count, backup state,
and lock PID until a supplied password verifies the vault MAC. Parent and leaf
symlink checks use unconditional `lstat` for dangling components, process roots
are canonicalized to `/proc`, `/system/proc`, or `/compat/linux/proc`, and
far-future lock timestamps are reclaimed under the guard while small future
skew is clamped. Unauthenticated `load_vault_with_recovery` is read-only, while
`load_vault_with_recovery_auth` verifies the password-keyed MAC before any
quarantine/restore mutation and every mutation path verifies the MAC before
changing state. All review adversarial regressions are merged into the tracked
`tests/pass_manager_hardening_test.rb` suite, which now covers argv-secret
rejection, forged valid-integrity vault MAC rejection, missing/wrong MAC
rejection, read-only versus authenticated recovery, secret source conflicts and
FD path/type/size guards, rollback anchors, audit budget behavior, fresh
CSPRNG-only nonces, Unicode control/confusable labels, NaN/invalid limits,
dangling-symlink/process-root guards, unauthenticated `info` redaction, and
lock/recovery race boundaries. These fixes use only existing Redblue APIs, so
no new core blockers were added; missing descriptor-relative no-follow
open/rename/unlink, fcntl/nonblocking FD flags, atomic compare-and-delete/inode
unlink, enforced mode/chmod/umask, fsync, process spawn, and hardlink creation
remain logged as `[BLOCKED_BY_CORE]` in PM-001, PM-002, PM-005, PM-006,
PM-007, PM-008, PM-009, PM-010, PM-011, PM-012, and PM-013.
