# rb-auth

`rb-auth` is a pure-Redblue authentication core providing Argon2id password
hashing, HS256-signed access tokens with rotating keys, and a hashed
refresh-token revocation store with reuse detection.

## Features

- Argon2id (RFC 9106) password hashing with PHC string encoding/parsing.
- BLAKE2b (RFC 7693) and HMAC-SHA256 (RFC 2104) primitives, implemented in pure
  Redblue (no native crypto bindings).
- Rotating HS256 key ring: add/rotate/activate/retire/revoke/prune keys with
  bounded overlap windows for safe rotation, plus random-secret helpers and
  serialisation validation that rejects inconsistent timestamps and key ids.
  Audit helpers expose stable SHA-256 key fingerprints and a redacted ring view
  that is safe to log without leaking secret material.
- Refresh-token store that persists only SHA-256 hashes of tokens, supports
  rotation, revocation (single/family/user), expiry, pruning, and reuse
  detection (reusing a rotated token revokes the whole family). Lookups compare
  hashes in constant time and accept hex digests in either case. Per-family
  summaries report lifecycle counts and the latest generation without exposing
  token digests.
- Integrated service API: register, authenticate, login, refresh_session,
  revoke_session, verify_access, change_password, disable_user, enable_user,
  and find_user. Access tokens carry the login/refresh access TTL, and
  `verify_access` enforces it even when the caller supplies no separate TTL.

## Layout

```text
apps/rb-auth/
  README.md
  rb.toml
  redblue.manifest
  src/rb-auth.rb              facade / integrated auth service
  src/rb_auth_crypto.rb       BLAKE2b, Argon2id, HMAC-SHA256, PHC helpers
  src/rb_auth_keys.rb         rotating HS256 key ring
  src/rb_auth_tokens.rb       hashed refresh-token revocation store
  modules/*.rb                import links for `rb test` / module resolution
  src/modules/*.rb            import links for running from `src/`
  tests/rb-auth_test.rb       deterministic unit and integration tests
```

## Run tests

From `apps/rb-auth`:

```sh
rb test
```

## Module API

```redblue
import RbAuth

// Passwords
set encoded to RbAuth.hash_password_default("correct horse")
expect RbAuth.check_password("correct horse", encoded) to be yes

// Key rotation
set ring to RbAuth.new_key_ring()
set ring to RbAuth.add_key(ring, "k1", "001122...eeff", 100).ring
set signed to RbAuth.sign(ring, "user:alice", 110)
set ring to RbAuth.rotate_key(ring, "k2", "ffee...1100", 120, 30).ring
// old signature still valid during overlap, new signatures use k2
expect RbAuth.signature_valid(ring, signed.token, "user:alice", 130, 60) to be yes

// Random key material (hex encoded)
set added to RbAuth.add_random_key(RbAuth.new_key_ring(), "k1", 100)
set rotated to RbAuth.rotate_random_key(added.ring, "k2", 120, 30)

// Auditing without exposing secrets
set fingerprint to RbAuth.key_fingerprint(added.key.secret)
set safe_ring to RbAuth.redacted_key_ring(rotated.ring)

// Refresh tokens
set store to RbAuth.new_revocation_store()
set issued to RbAuth.issue_refresh_token(store, "fam1", "alice", 100, 3600)
set rotated to RbAuth.rotate_refresh_token(issued.store, issued.token, 200, 3600)
// reuse of the old token revokes the whole family
set reuse to RbAuth.rotate_refresh_token(rotated.store, issued.token, 210, 3600)
// reuse.ok is no, reuse.reuse is yes
set summary to RbAuth.refresh_family_summary(reuse.store, issued.family)
// summary.active / summary.used / summary.revoked / summary.latest_generation
```

## Notes

- Secrets/keys are hex-encoded; refresh tokens are stored as SHA-256 hashes only.
- Random helpers decode UUID hex into raw 0-255 bytes before hex-encoding, so key
  and family material is not printable ASCII text.
- Refresh-token TTLs and key-rotation overlaps must be positive; zero is not a
  no-expiry sentinel. Active keys use a zero `expires_at` only to mean "no
  scheduled expiry".
- All state values are immutable; mutation APIs return new ring/store/service records.
- Argon2id is implemented in pure Redblue for portability; use conservative cost
  parameters (e.g. `t=1,m=16,p=1` for tests, higher for production).
