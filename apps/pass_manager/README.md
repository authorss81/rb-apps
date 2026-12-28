# pass_manager

`pass_manager` is a pure Redblue encrypted vault manager. It derives a key from
a master password and salt, seals every vault entry with an authenticated
cipher, verifies the vault with HMAC-SHA256, and generates passwords with a
deterministic seeded generator. Slice 2 added atomic persistence, cooperative
locking, backup and corruption recovery, a complete CLI, and hardened
validation for malformed or tampered vault files. Slice 3 adds bounded vault
reads, bulk JSON import, vault inspection, recovery of a deleted vault from its
backup, lexical path-alias guards, and additional unicode and lock edge-case
coverage. The latest hardening pass adds an optional per-entry URL field,
look-alike character exclusion for generated passwords, password-file path and
size guards, post-write lock verification, malformed-key-derivation rejection,
and entry-order integrity coverage.

## Layout

```
apps/pass_manager/
  README.md
  redblue.manifest
  rb.toml
  src/pass_manager.rb                    the PassManager module and CLI
  modules/PassManager.rbl                import surface (symlink to the source file)
  tests/pass_manager_test.rb             unit and integration tests
  tests/pass_manager_hardening_test.rb   persistence, recovery, lock, and CLI tests
  tests/pass_manager_slice2_test.rb      search, duplicate, audit, and restore tests
  tests/pass_manager_slice3_test.rb      size limits, import/info, alias, and unicode tests
  tests/pass_manager_slice3_extra_test.rb   URL, generator, lock, recovery, and CLI edge cases
  tests/pass_manager_hardening_test.rb also contains the review edge cases and adversarial regressions
```

`import PassManager` resolves the module through `modules/PassManager.rbl`, which
points at `src/pass_manager.rb`.

## Cryptography

Redblue ships SHA-256 but not a block cipher, so the vault uses standard
HMAC-SHA256 as its primitive:

- HMAC-SHA256 follows RFC 2104 and is checked against RFC 4231 test vectors.
- Key derivation is PBKDF2-style: `U1 = HMAC(password, salt || 1)` and
  `F = U1 xor U2 xor ... xor Uc`. The default and maximum work factor are
  capped at 4096 rounds so a vault cannot lock a user out by exceeding the
  interpreter step budget; see `docs/ledger/pass_manager.md` for the deeper
  work-factor limitation.
- Encryption is HMAC-SHA256 counter-mode keystream XORed with the plaintext.
- Authentication is an HMAC-SHA256 tag over a domain-separated nonce and
  ciphertext. Tokens are `base64(nonce || ciphertext || tag)`. Every seal uses
  a fresh random nonce, and password changes generate a fresh salt.
- Decryption verifies the tag before releasing plaintext. A wrong key, a
  tampered token, or a corrupted vault is rejected. Byte comparison examines
  every byte instead of returning at the first difference.

This is a self-contained teaching implementation of authenticated encryption.
It is not a substitute for a reviewed AES-GCM or ChaCha20-Poly1305 library.

## Persistence, concurrency, and recovery

`save_vault` validates the vault schema and writes through a unique temporary
sibling followed by an atomic rename. `save_vault_with_backup` first keeps the
previous vault at `<vault>.bak`, so a failed write leaves the original vault
intact and a good backup available.

`load_vault` validates the JSON shape, version, salt, iteration count, check
token, entry labels, and blobs, including canonical base64 (no surrounding
whitespace or non-canonical forms) and minimum sealed-token sizes. Saved vaults
also carry an `integrity` field computed as
`hmac-sha256` keyed by the vault check token over the canonical vault fields; a changed check token, label, or blob
is rejected as `kind: "integrity"`. The integrity field is mandatory; vaults
without it are rejected as `kind: "integrity"` rather than loaded unsigned. It
is an unkeyed structural check: actual tamper protection comes from the keyed
HMAC-SHA256 check token and per-entry sealed tokens, while a party who can
rewrite the vault could recompute `integrity` only to have authentication fail.
A UTF-8
byte-order mark is accepted, and empty, malformed, unsupported, and directory
paths return a structured `{ok, kind, vault, error}` result.

`load_vault_with_recovery` quarantines a corrupt vault as
`<vault>.corrupt.<epoch>-<nanoseconds>`, restores `<vault>.bak` when it is valid,
and reports whether recovery happened. A vault with an unsupported future
version is left untouched instead of being quarantined. `recover` also restores
a missing vault from `<vault>.bak`, and `recover --dry-run` reports the pending
restore without writing anything.

Backup, copy, and restore reject a source and destination that resolve to the
same lexical path (for example `vault.json` and `./sub/../vault.json`), so an
alias cannot silently overwrite the vault it is reading.

`load_vault_with_recovery_auth` validates the primary check token and every
entry with the supplied master password before accepting it, and only restores
the backup when the backup authenticates with that password. `recover
--password MASTER` uses this path, so a vault whose JSON and base64 are still
well formed but whose token or blobs were altered can be repaired from a
backup. Normal commands do not roll back to a backup merely because the wrong
password was supplied, and a stale backup left behind by a password rotation is
refused by authenticated recovery with the new password. `restore` rejects a
provided blank or non-text master password instead of silently skipping
authentication.

`acquire_lock`, `release_lock`, and `run_command` use a cooperative
`<vault>.lock` file created with atomic exclusive-create. A lock owned by a live
process, including another session in the same PID, blocks a second command;
malformed locks and locks owned by dead or unknown processes are reclaimed, and
symlink or non-regular lock paths are refused. After writing a lock, the
acquirer reads it back and confirms its own session before proceeding, so a
racing writer cannot silently steal the lock. See
`docs/ledger/pass_manager.md` for the remaining core-level limits.

## CLI

```sh
rb run src/pass_manager.rb --file vault.json --password master init
rb run src/pass_manager.rb --file vault.json --password master add github alice s3cret --notes work
rb run src/pass_manager.rb --file vault.json --password master list
rb run src/pass_manager.rb --file vault.json --password master get github
rb run src/pass_manager.rb --file vault.json --password master passwd --new-password better
rb run src/pass_manager.rb --file vault.json --password master search github
rb run src/pass_manager.rb --file vault.json --password master duplicate github github-backup
rb run src/pass_manager.rb --file vault.json --password master audit
rb run src/pass_manager.rb generate 20 --seed 42
```

Commands: `init`, `check`, `add`, `import`, `get`, `list`, `search`,
`duplicate`, `remove`, `rename`, `update`, `passwd`, `stats`, `audit`,
`export`, `generate`, `info`, `backup`, `recover`, `restore`, `version`, and
`help`. Global flags include
`--file`, `--password`, `--password-file`, `--new-password`,
`--new-password-file`, `--json`, `--quiet`, `--no-lock`, `--dry-run`, `--force`,
`--iterations`, `--seed`, `--length`, `--notes`, `--username`, `--secret`,
`--url`, `--no-lowercase`, `--no-uppercase`, `--no-digits`, `--no-symbols`,
`--no-ambiguous`, and `--` for literal dash-prefixed arguments. The default
vault is `.pass_manager.vault.json`. Passwords are limited to 4096 characters,
`--iterations` accepts 1 through 4096, and password files must be regular files
whose raw text is at most 4098 characters before trailing line endings are
stripped.

Entries may include an optional `url` alongside the name, username, password,
and notes. The URL participates in case-insensitive search, survives rename,
duplicate, import, export, save, and recovery, and is shown by `get` only when
present, so existing entries keep their previous output.

`search TEXT` matches case-insensitively against entry names, usernames, and
notes without returning secrets. `duplicate OLD NEW` copies an entry under a new
label. `audit` reports weak passwords and reused groups by name only, never by
value. `info` reports vault metadata, backup presence, and lock state without
requiring the master password or returning secret values. `import FILE` merges a
JSON list of entries produced by `export`; duplicate labels are rejected unless
`--force` is supplied, in which case they are overwritten. Imports validate
every entry before writing, so a conflict never leaves a partial update, and
`--dry-run` reports the planned new/updated counts. `restore [FILE]` replaces the vault from `FILE` (default `VAULT.bak`) and
requires `--force` when the current vault is still valid; it validates the
source and, when `--password` is supplied, authenticates every entry first.

Recovery can be authenticated explicitly:

```sh
rb run src/pass_manager.rb --file vault.json --password master recover
```

`--password-file` and `--new-password-file` read a password from a file after
stripping trailing line endings, which keeps the secret out of process
arguments. Supplying both a literal password flag and its file form is rejected.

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

Recover a damaged vault from its backup:

```redblue
set recovered to PassManager.load_vault_with_recovery("vault.json")
if recovered.ok is yes then
    say recovered.recovered
end

set checked_recovery to PassManager.load_vault_with_recovery_auth("vault.json", "master")
if checked_recovery.ok is yes then
    say checked_recovery.source
end

set restored to PassManager.restore_vault_file("vault.json.bak", "vault.json", "master")
say restored.ok
```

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
`--dry-run`, recovery of a missing vault from its backup, lexical path-alias
rejection, lock status for free/held/stale/malformed locks, and unicode entry
round trips. The extra Slice 3 suite covers URL metadata through every entry
lifecycle and CLI path, ambiguous-character exclusion, password-file directory,
device, size, and missing-path guards, malformed key-derivation inputs, blank,
future, stale, and directory lock cases, failed recovery when both the primary
and backup are corrupt, CLI aliases and JSON output for every command, argument
overflow rejection, entry-order integrity binding, and URL persistence through
atomic save, backup, BOM handling, and recovery.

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
per-test UUID names under `tests/`/`/tmp` to avoid cross-run clobbering; the
review regression suite is merged into the discovered
`tests/pass_manager_hardening_test.rb` suite because the delta gate rejects
newly created `.rb` files. Replacing the self-contained HMAC construction with
native AEAD/keyed-MAC primitives still requires core stdlib support (PM-011).
