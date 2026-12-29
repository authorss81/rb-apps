# pass_manager

`pass_manager` is a pure Redblue encrypted vault manager. It derives a key from
a master password and salt, seals every vault entry with an authenticated
cipher, verifies the vault with HMAC-SHA256, and generates passwords with a
deterministic seeded generator. Slice 2 added atomic persistence, cooperative
locking, backup and corruption recovery, a complete CLI, and hardened
validation for malformed or tampered vault files. Slice 3 adds bounded vault
reads, bulk JSON import, vault inspection, recovery of a deleted vault from its
backup, canonical/symlink path-alias guards, and additional unicode and lock edge-case
coverage. The latest hardening passes add an optional per-entry URL field,
look-alike character exclusion for generated passwords, password/entry-secret
file path and size guards, post-write lock verification,
malformed-key-derivation rejection, entry-order integrity coverage, bounded
audit scoring, stateless kernel-CSPRNG nonces, linear-time repetition scoring,
and authenticated-only filesystem recovery mutations. The app-fix-197 hardening
adds monotonic rollback anchors, authenticated `info` redaction, stricter FD
path/type/size guards, dangling-symlink and process-root allowlist checks, and
far-future lock reclamation.

## Layout

```
apps/pass_manager/
  README.md
  redblue.manifest
  rb.toml
  src/pass_manager.rb                    the PassManager module and CLI
  modules/PassManager.rbl                import surface (symlink to the source file)
  tests/pass_manager_test.rb             unit and integration tests
  tests/pass_manager_hardening_test.rb   persistence, recovery, lock, CLI, and review adversarial regressions
  tests/pass_manager_slice2_test.rb      search, duplicate, audit, and restore tests
  tests/pass_manager_slice3_test.rb      size limits, import/info, alias, and unicode tests
  tests/pass_manager_slice3_extra_test.rb   URL, generator, lock, recovery, and CLI edge cases
```

`import PassManager` resolves the module through `modules/PassManager.rbl`, which
points at `src/pass_manager.rb`.

## Cryptography

Redblue ships SHA-256 but not a block cipher, so the vault uses standard
HMAC-SHA256 as its primitive:

- HMAC-SHA256 follows RFC 2104 and is checked against RFC 4231 test vectors.
- Key derivation is PBKDF2-style: `U1 = HMAC(password, salt || 1)` and
  `F = U1 xor U2 xor ... xor Uc`. New vaults use 10000 rounds by default and
  accept at most 20000 (`DEFAULT_ITERATIONS`/`MAX_ITERATIONS`); a password
  change migrates a weaker vault to at least the default unless an explicit
  `--iterations` value is supplied. The pure-Redblue loop uses a precomputed
  XOR table to stay within the interpreter step budget, but remains below a
  modern offline-cracking work factor; see `docs/ledger/pass_manager.md`
  (PM-007).
- Encryption is HMAC-SHA256 counter-mode keystream XORed with the plaintext.
- Authentication is an HMAC-SHA256 tag over a domain-separated nonce and
  ciphertext. Tokens are `base64(nonce || ciphertext || tag)`. Every seal draws
  a fresh nonce from the kernel CSPRNG (`/proc/sys/kernel/random/uuid`, parsed
  strictly for RFC 4122 v4 format, failing closed if unavailable). `seal` is
  the only sealing API, never accepts a caller-supplied nonce, and keeps no
  process-global nonce registry (no unbounded memory growth and no O(n) scans).
  Password changes generate a fresh salt and fresh nonces.
- Each vault also carries a mandatory password-derived MAC,
  `mac: hmac-sha256:<hex>`, keyed by the derived vault key over the canonical
  vault body (version, salt, iterations, check token, entries, integrity, and
  optional `kdf`/`generation`). `check_vault` verifies both the authenticated
  check token and this MAC, so rewriting the vault without the master password
  is rejected even if structural integrity is recomputed.
- Decryption verifies the tag before releasing plaintext. A wrong key, a
  tampered token, or a corrupted vault is rejected. Byte comparison examines
  every byte instead of returning at the first difference.

This is a self-contained teaching implementation of authenticated encryption.
It is not a substitute for a reviewed AES-GCM or ChaCha20-Poly1305 library.

## Persistence, concurrency, and recovery

`save_vault` validates the vault schema and writes through an exclusive unique
temporary sibling followed by an atomic rename. `save_vault_exclusive` (used by
`init` and first save) instead creates the vault path with
`files.create_exclusive`, closing the check-then-rename overwrite race;
existing content is never clobbered. `save_vault_with_backup` first keeps the
previous vault at `<vault>.bak`, so a failed write leaves the original vault
intact and a good backup available. Temp/lock/vault creation attempts to pass a
`0600` mode hint, but the current Redblue runtime ignores it and exposes no
chmod/fsync API, so permissions still follow the process umask and durability
still depends on OS writeback (PM-001/PM-005/PM-010).

Versioned vaults carry a monotonic `generation` and a sibling
`<vault>.anchor` rollback anchor. Saves reject a lower generation or a corrupt
anchor with `kind: "rollback"`, and loads check the anchor so replaying an older
MAC-valid vault file is rejected. Explicit authenticated recovery/`restore_vault_file`
save path may reset the anchor to the authenticated backup's generation when
recovering over a newer corrupt destination. The anchor is a local sidecar
(see `docs/ledger/pass_manager.md` for external-anchor limits).

`load_vault` validates the JSON shape, version, salt, iteration count, check
token, entry labels, and blobs, including canonical base64 (no surrounding
whitespace or non-canonical forms) and minimum sealed-token sizes. Saved vaults
also carry an `integrity` field computed as
`hmac-sha256` keyed by the vault check token over the canonical vault fields; a changed check token, label, or blob
is rejected as `kind: "integrity"`. The integrity field and password-derived
`mac` field are mandatory; vaults without either are rejected as
`kind: "integrity"` rather than loaded unsigned. `integrity` remains a
structural check that an offline attacker can recompute, but the password-
derived `mac` binds the entire canonical vault body and cannot be forged
without the master password; `check_vault` verifies it after the authenticated
check token.
A UTF-8
byte-order mark is accepted, and empty, malformed, unsupported, and directory
paths return a structured `{ok, kind, vault, error}` result.

`load_vault_with_recovery` is read-only without authentication: it attempts
`load_vault` and never quarantines or restores on disk. The authenticated
`load_vault_with_recovery_auth(path, password)` validates the password-keyed
MAC before any mutation, quarantines a corrupt vault as
`<vault>.corrupt.<epoch>-<nanoseconds>`, restores `<vault>.bak` only when the
backup authenticates with that password, and reports whether recovery
happened. A vault with an unsupported future version is left untouched instead
of being quarantined. `recover` uses the authenticated path, also restores a
missing vault from `<vault>.bak`, and `recover --dry-run` reports the pending
restore without writing anything.

Backup, copy, and restore reject a source and destination that resolve to the
same canonical path or file identity (`path.same_file`/`path.realpath`), so
lexical aliases (for example `vault.json` and `./sub/../vault.json`), symlink
aliases, and existing hardlink aliases cannot silently overwrite the vault they
are reading. Destination symlinks and symlinked parent directories are refused
for vault, backup, temp, lock, and quarantine operations. Every parent component
and leaf is inspected with unconditional `path.lstat` (including dangling
symlinks); `files.exists()` is not used to skip a symlink check.

`load_vault_with_recovery_auth` validates the primary check token and every
entry with the supplied master password before accepting it, and only restores
the backup when the backup authenticates with that password. `recover
--password-file FILE` uses this path, so a vault whose JSON and base64 are still
well formed but whose token or blobs were altered can be repaired from a
backup. Normal commands do not roll back to a backup merely because the wrong
password was supplied, and a stale backup left behind by a password rotation is
refused by authenticated recovery with the new password. `restore` rejects a
provided blank or non-text master password instead of silently skipping
authentication.

`acquire_lock`, `release_lock`, and `run_command` use a cooperative
`<vault>.lock` file created with atomic exclusive-create. A lock owned by a live
process, including another session in the same PID, blocks a second command;
lock payloads record PID, session, epoch, and process start time, and rechecked
start-time identity rejects PID reuse. Process liveness goes through
`default_process_root()` (probing `/proc`, `/system/proc`, and
`/compat/linux/proc`); injected process roots are canonicalized against that
allowlist and reject traversal, and lock payloads are JSON-budgeted before
parsing. Lock epochs within a small future clock skew (up to 60 seconds) are
clamped as held, while far-future, corrupt, or stale locks are reclaimable
under the exclusive reclaim guard so a crafted timestamp cannot permanently
block the vault. Stale-lock
reclamation is serialized by an exclusive `<vault>.lock.reclaim` guard whose
owner is checked before release; an active guard blocks contenders, while dead,
malformed, or old guards are recovered. Malformed locks and locks owned by dead
or unknown processes are reclaimed, and symlink or non-regular lock paths are
refused. After writing a lock, the acquirer reads it back and confirms its own
session before proceeding, so a racing writer cannot silently steal the lock.
See `docs/ledger/pass_manager.md` for the remaining core-level limits.

## CLI

```sh
printf '%s\n' "$MASTER_PASSWORD" > /run/user/$(id -u)/pm.pw
printf '%s\n' "$ENTRY_SECRET" > /run/user/$(id -u)/pm.entry.pw
rb run src/pass_manager.rb --file vault.json --password-file /run/user/$(id -u)/pm.pw init
rb run src/pass_manager.rb --file vault.json --password-file /run/user/$(id -u)/pm.pw --secret-file /run/user/$(id -u)/pm.entry.pw add github alice --notes work
rb run src/pass_manager.rb --file vault.json --password-file /run/user/$(id -u)/pm.pw list
rb run src/pass_manager.rb --file vault.json --password-file /run/user/$(id -u)/pm.pw get github
printf '%s\n' "$NEW_MASTER_PASSWORD" > /run/user/$(id -u)/pm.new.pw
rb run src/pass_manager.rb --file vault.json --password-file /run/user/$(id -u)/pm.pw --new-password-file /run/user/$(id -u)/pm.new.pw passwd
rb run src/pass_manager.rb --file vault.json --password-file /run/user/$(id -u)/pm.new.pw search github
rb run src/pass_manager.rb --file vault.json --password-file /run/user/$(id -u)/pm.new.pw duplicate github github-backup
rb run src/pass_manager.rb --file vault.json --password-file /run/user/$(id -u)/pm.new.pw audit
rb run src/pass_manager.rb generate 20 --seed 42
```

Commands: `init`, `check`, `add`, `import`, `get`, `list`, `search`,
`duplicate`, `remove`, `rename`, `update`, `passwd`, `stats`, `audit`,
`export`, `generate`, `info`, `backup`, `recover`, `restore`, `version`, and
`help`. Global flags include
`--file`, `--password-file`, `--password-fd`, `--password-stdin`,
`--new-password-file`, `--new-password-fd`, `--new-password-stdin`,
`--secret-file`, `--secret-fd`, `--secret-stdin`, `--json`, `--quiet`,
`--no-lock`, `--dry-run`, `--force`, `--iterations`, `--seed`, `--length`,
`--notes`, `--username`, `--url`, `--no-lowercase`, `--no-uppercase`,
`--no-digits`, `--no-symbols`, `--no-ambiguous`, and `--` for literal
dash-prefixed arguments. Plaintext argv secrets are refused because they leak
via `ps` and `/proc/<pid>/cmdline`: `--password`/`-p`,
`--new-password`/`--new`, `--secret`/`--entry-password`, and positional entry
secrets are rejected; use the corresponding file, descriptor, or stdin source.
The default vault is `.pass_manager.vault.json`. Passwords are limited to 4096
characters, `--iterations` accepts 10000 through 20000 (default 10000), and
password/entry-secret files must be regular non-symlink files whose raw text is
at most 4098 characters before trailing line endings are stripped. Secret file
descriptors must be whole numbers in `3..64`; only one stdin secret source is
allowed, and the same descriptor cannot be reused across password/new-password/
entry-secret inputs. The CLI returns status metadata from `main` and calls
`sys.exit(exit_code)` on failure, so `rb run src/pass_manager.rb` exits non-zero
for failed commands (0 on success). Password strength uses linear-time KMP
smallest-period detection and caps effective bits by distinct-character count
and repetition period, penalizing character sequences and common dictionary
words. `audit` independently caps scored passwords at 256 characters (marking
overlong entries weak as `too long`), tracks total scored characters at 65536,
and reports entries past the budget as `not scored (audit budget exhausted)` in
`unscored` instead of mislabelling them `too long`; secret hashing for reuse
groups shares the same budget so a single huge or many long entry passwords
cannot force unbounded work.

Entries may include an optional `url` alongside the name, username, password,
and notes. The URL participates in case-insensitive search, survives rename,
duplicate, import, export, save, and recovery, and is shown by `get` only when
present, so existing entries keep their previous output.

`search TEXT` matches case-insensitively against entry names, usernames, and
notes without returning secrets. `duplicate OLD NEW` copies an entry under a new
label. `audit` reports weak passwords and reused groups by name only, never by
value. `info` requires the master password (verified against the vault MAC) to
show version, iterations, entry count, backup presence, and lock PID; without
a valid password it returns `Authenticated: no`, `Metadata: redacted`, and
never leaks those fields. `import FILE` merges a
JSON list of entries produced by `export`; duplicate labels are rejected unless
`--force` is supplied, in which case they are overwritten. Imports validate
every entry before writing, so a conflict never leaves a partial update, and
`--dry-run` reports the planned new/updated counts. `restore [FILE]` replaces the vault from `FILE` (default `VAULT.bak`) and
requires `--force` when the current vault is still valid; it validates the
source and, when a password source is supplied, authenticates every entry first.

Recovery can be authenticated explicitly:

```sh
rb run src/pass_manager.rb --file vault.json --password-file /run/user/$(id -u)/pm.pw recover
```

`--password-file`/`--new-password-file`/`--secret-file` read a secret from a
regular, non-symlink file; their `-fd` counterparts read an inherited
descriptor in `3..64`; and their `-stdin` counterparts read standard input.
Descriptor paths are accepted only as canonical `/dev/fd/<digits>` or
`/proc/self/fd/<digits>` and must resolve to an existing regular file whose
size is known and within the secret limit; FIFOs, sockets, directories,
pipes, deleted descriptors, symlinked targets, and oversized inputs are
refused before reading. Trailing line endings are stripped, keeping secrets
out of process arguments.
Supplying more than one source for the same secret, repeating a source flag,
combining more than one stdin source, or reusing a file descriptor across
secrets is rejected, as is any plaintext argv password or entry-secret flag.

## API

Create and open a vault:

```redblue
import PassManager

set vault to PassManager.new_vault("correct horse battery staple")
set checked to PassManager.check_vault(vault, "correct horse battery staple")
say checked.ok
```

Add, read, list, update, rename, and remove entries:

```redblue
set added to PassManager.vault_add(vault, "correct horse battery staple", {
    name: "github",
    username: "alice",
    password: "s3cret",
    notes: "work account"
})
set vault to added.vault

set found to PassManager.vault_get(vault, "correct horse battery staple", "github")
say found.entry.username

set changed to PassManager.vault_update(vault, "correct horse battery staple", "github", {notes: "updated"})
set vault to changed.vault

set renamed to PassManager.vault_rename(vault, "correct horse battery staple", "github", "gitlab")
set vault to renamed.vault

set listed to PassManager.vault_list(vault, "correct horse battery staple")
say listed.entries

set found to PassManager.vault_search(vault, "correct horse battery staple", "gitlab")
say found.count

set copied to PassManager.vault_duplicate(vault, "correct horse battery staple", "gitlab", "gitlab-backup")
set vault to copied.vault

set audit to PassManager.vault_audit(vault, "correct horse battery staple")
say audit.weak_count
say audit.reused_count

set removed to PassManager.vault_remove(vault, "correct horse battery staple", "gitlab")
set vault to removed.vault
```

Change the master password, then persist and reload the vault:

```redblue
set changed to PassManager.vault_change_password(vault, "old password", "new password")
set vault to changed.vault

set saved to PassManager.save_vault_with_backup(vault, "vault.json")
set loaded to PassManager.load_vault("vault.json")
```

Inspect or recover a damaged vault from its backup:

```redblue
set inspected to PassManager.load_vault_with_recovery("vault.json")
if inspected.ok is yes then
    say inspected.source
end

set checked_recovery to PassManager.load_vault_with_recovery_auth("vault.json", "master")
if checked_recovery.ok is yes then
    say checked_recovery.source
    say checked_recovery.quarantine
end

set restored to PassManager.restore_vault_file("vault.json.bak", "vault.json", "master")
say restored.ok
```

`load_vault_with_recovery` is intentionally read-only; only
`load_vault_with_recovery_auth` quarantines a corrupt primary and restores an
authenticated backup.

`password_strength` derives its pool from the exact class sizes actually used
by the password (26 lowercase, 26 uppercase, 10 digits, the 25-character symbol
set, and distinct other characters), computes `floor(length * log2(pool))`, and
reports the resulting label and weak flag. Password files are checked and read
through the same bounded regular-file path as vaults.

Generate passwords and inspect their strength:

```redblue
set generated to PassManager.generate_password(20, 42)
say generated.password

set strength to PassManager.password_strength(generated.password)
say strength.bits
say strength.label

set options to {lowercase: yes, uppercase: yes, digits: yes, symbols: no}
set readable to PassManager.generate_password_with_options(16, options, 42)
```

The generator expands the seed with an HMAC-SHA256 DRBG, uses rejection
sampling for unbiased indices, and shuffles with a random-key sort so long
passwords stay near `O(n log n)`. The same seed and options produce the same
password; different seeds, including seeds that previously collided in a
31-bit Lehmer PRNG, produce different streams. When the requested length allows
it, at least one character from every enabled class is included. `--no-ambiguous`
removes `0`, `O`, `o`, `1`, `l`, and `I` from every enabled set for passwords
that must be transcribed by hand. The maximum length is 4096 characters.

## Testing

Run the deterministic suite from this directory:

```sh
rb test
```

The tests cover XOR and byte helpers, RFC 4231 HMAC vectors, key derivation,
sealing and tamper rejection, the full vault entry lifecycle, master-password
rotation, atomic file save/load integration, schema validation, backup and
corruption recovery, cooperative locks, CLI workflows, dry runs, malformed
inputs, integrity and authenticated recovery, output sanitisation, seed
separation, nonce and salt freshness, and password-generator bounds and
classes. Slice 2 tests also cover case-insensitive search, entry duplication,
password strength scoring, weak/reused-password audits, password files,
explicit restore with `--force` and dry-run, malformed decrypted entries,
directory and device-path rejection, and the new CLI commands. Slice 3 tests
cover the vault read-size ceiling, oversized entry fields and search queries,
`info` output including lock owners, atomic `import` merges with `--force` and
`--dry-run`, recovery of a missing vault from its backup, canonical path-alias
rejection, lock status for free/held/stale/malformed locks, and unicode entry
round trips. The extra Slice 3 suite covers URL metadata through every entry
lifecycle and CLI path, ambiguous-character exclusion, password-file directory,
device, size, and missing-path guards, malformed key-derivation inputs, blank,
future/far-future, stale, and directory lock cases, failed recovery when both
the primary and backup are corrupt, CLI aliases and JSON output for every
command, argument overflow rejection, entry-order integrity binding, and URL
persistence through atomic save, backup, BOM handling, and recovery. The
hardening suite contains the merged review adversarial regressions covering
plaintext argv entry secret rejection, secret-file/fd/stdin source validation
including dual stdin/duplicate-fd refusal and descriptor path/size/type guards,
forged valid-integrity vault rejection through the password-keyed MAC
(missing/wrong MAC and attacker-key MAC), read-only unauthenticated recovery
versus authenticated recovery mutation, monotonic rollback anchors, bounded
audit budget honesty and linear repetition scoring, fresh CSPRNG-only nonces,
Unicode control/confusable label rejection, NaN/negative/non-numeric size
limits, active reclaim-guard and lock-ownership boundaries, dangling-symlink
parent and process-root allowlist guards, unauthenticated `info` redaction, and
restore/missing-auth failure. It also covers deep/nested JSON budgets on
vault/lock/import/entry parses, CLI status propagation,
repeated/sequence/dictionary strength caps, exclusive no-clobber init/first
save, and PID reuse/start-time plus injectable process-root liveness checks.

## Review hardening (app-fix-197)

`vault_import` authenticates the vault first, caps the import list at
`MAX_IMPORT_ENTRIES`, and uses hash-based seen/label maps instead of linear
scans. `vault_duplicate` enforces `MAX_ENTRIES` before allocating or sealing a
new entry. Vault shape validation enforces per-token and aggregate token
budgets before base64 decoding or integrity hashing, and loads reject inputs
above `MAX_VAULT_CHARS` before JSON parsing. Entry parsing whitelists known
fields. Control filtering covers additional Unicode format characters including
U+180E, and `sanitize_display_text` now neutralises CR/LF while a multiline
helper preserves real line separators for CLI output. Temporary test files use
per-test UUID names under `tests/`/`/tmp` to avoid cross-run clobbering; all
review adversarial regressions live in the existing tracked
`tests/pass_manager_hardening_test.rb` suite so both `rb test` and the delta
gate discover them without creating new `.rb` files. Vault
integrity is backed by the mandatory password-derived vault MAC; `integrity`
remains unkeyed structural corruption detection and every authenticated load or
mutation path verifies `mac` first. PBKDF2 defaults and caps are 10000/20000
with migration on password change; password audit scoring is linear-time KMP
with per-password/total bounds and honest `unscored` reporting; `seal` is the
only sealing API and draws fresh kernel CSPRNG nonces with zero process-global
nonce state; vault generation is monotonic with a rollback anchor and explicit
authenticated restore reset; FD sources require canonical descriptor paths and
regular bounded files; unauthenticated `info` redacts metadata; far-future lock
timestamps are reclaimable and process roots are allowlisted; all
`json.parse` sites are preceded by depth/node budgets; entry secrets reject
argv input and use file/fd/stdin sources with descriptor/stdin conflict
checks. Unauthenticated `load_vault_with_recovery` no longer mutates disk.
Durability, permission, descriptor-relative TOCTOU, lock-CAS, subprocess, and
hardlink test limits remain documented `[BLOCKED_BY_CORE]` items
(PM-001/PM-002/PM-005/PM-008/PM-009/PM-010/PM-013). Replacing the
self-contained HMAC construction with native AEAD/keyed-MAC primitives still
requires core stdlib support (PM-011).
