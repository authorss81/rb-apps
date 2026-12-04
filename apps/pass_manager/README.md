# pass_manager

`pass_manager` is a pure Redblue encrypted vault manager. It derives a key from
a master password and salt, seals every vault entry with an authenticated
cipher, verifies the vault with HMAC-SHA256, and generates passwords with a
deterministic seeded generator.

## Layout

```
apps/pass_manager/
  README.md
  redblue.manifest
  rb.toml
  src/pass_manager.rb          the PassManager module
  modules/PassManager.rb       import surface (symlink to the source file)
  tests/pass_manager_test.rb   unit and integration tests
```

`import PassManager` resolves the module through `modules/PassManager.rb`, which
points at `src/pass_manager.rb`.

## Cryptography

Redblue ships SHA-256 but not a block cipher, so the vault uses standard
HMAC-SHA256 as its primitive:

- HMAC-SHA256 follows RFC 2104 and is checked against RFC 4231 test vectors.
- Key derivation is PBKDF2-style: `U1 = HMAC(password, salt || 1)` and
  `F = U1 xor U2 xor ... xor Uc`.
- Encryption is HMAC-SHA256 counter-mode keystream XORed with the plaintext.
- Authentication is an HMAC-SHA256 tag over a domain-separated nonce and
  ciphertext. Tokens are `base64(nonce || ciphertext || tag)`.
- Decryption verifies the tag before releasing plaintext. A wrong key, a
  tampered token, or a corrupted vault is rejected.

This is a self-contained teaching implementation of authenticated encryption.
It is not a substitute for a reviewed AES-GCM or ChaCha20-Poly1305 library.

## API

Create and open a vault:

```redblue
import PassManager

set vault to PassManager.new_vault("correct horse battery staple")
set checked to PassManager.check_vault(vault, "correct horse battery staple")
say checked.ok
```

Add, read, list, and remove entries:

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

set listed to PassManager.vault_list(vault, "correct horse battery staple")
say listed.entries

set removed to PassManager.vault_remove(vault, "correct horse battery staple", "github")
set vault to removed.vault
```

Change the master password, then persist and reload the vault:

```redblue
set changed to PassManager.vault_change_password(vault, "old password", "new password")
set vault to changed.vault

PassManager.save_vault(vault, "vault.json")
set loaded to PassManager.load_vault("vault.json")
```

Generate passwords:

```redblue
set generated to PassManager.generate_password(20, 42)
say generated.password

set options to {lowercase: yes, uppercase: yes, digits: yes, symbols: no}
set readable to PassManager.generate_password_with_options(16, options, 42)
```

The generator uses a small deterministic Lehmer PRNG. The same seed and options
produce the same password, which is what the tests rely on. When the requested
length allows it, at least one character from every enabled class is included.

## Testing

Run the deterministic suite from this directory:

```sh
rb test
```

The tests cover XOR and byte helpers, RFC 4231 HMAC vectors, key derivation,
sealing and tamper rejection, the full vault entry lifecycle, master-password
rotation, file save/load integration, and password-generator bounds and classes.
