// rb-auth tests cover BLAKE2b, HMAC-SHA256, Argon2id, PHC verification,
// HMAC key rotation, refresh-token revocation, and an integrated flow.

// ---- BLAKE2b --------------------------------------------------------------

test "blake2b matches RFC 7693 abc vector"
    import RbAuthCrypto
    expect RbAuthCrypto.rc_blake2b_hex(bytes.from_text("abc"), 64) to be "ba80a53f981c4d0d6a2797b69f12f6e94c212f14685ac4b74b12bb6fdbffa2d17d87c5392aab792dc252d5de4533cc9518d38aa8dbf1925ab92386edd4009923"
end
test "blake2b hashes the empty message"
    import RbAuthCrypto
    expect RbAuthCrypto.rc_blake2b_hex(bytes.from_text(""), 64) to be "786a02f742015903c6c6fd852552d272912f4740e15847618a86e217f71f5419d25e1031afee585313896444934eb04b903a685b1448b755d56f701afe9be2ce"
end
test "blake2b supports truncated output"
    import RbAuthCrypto
    expect RbAuthCrypto.rc_blake2b_hex(bytes.from_text("a"), 32) to be "8928aae63c84d87ea098564d1e03ad813f107add474e56aedd286349c0c03ea4"
end
test "blake2b long output uses the RFC 7693 final-block rule"
    import RbAuthCrypto
    set t_input to bytes.from_text("argon2-hprime")
    set t_a to RbAuthCrypto.rc_hash_prime(t_input, 65)
    set t_b to RbAuthCrypto.rc_hash_prime(t_input, 65)
    expect length(t_a) to be 65
    expect t_a to be t_b
    expect t_a is not RbAuthCrypto.rc_hash_prime(t_input, 64) to be yes
end

// ---- HMAC-SHA256 ----------------------------------------------------------

test "hmac-sha256 matches RFC 4231 test case 2"
    import RbAuthCrypto
    expect RbAuthCrypto.rc_hmac_sha256_text("Jefe", "what do ya want for nothing?") to be "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
end
test "hmac-sha256 handles a key longer than its block"
    import RbAuthCrypto
    set t_key to []
    set t_i to 0
    while t_i < 131
        append("t_key", 170)
        set t_i to t_i + 1
    end
    expect RbAuthCrypto.rc_hmac_sha256_hex(t_key, bytes.from_text("Test Using Larger Than Block-Size Key - Hash Key First")) to be "60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54"
end
test "constant time equality accepts equal bytes only"
    import RbAuthCrypto
    expect RbAuthCrypto.rc_constant_time_equal([1, 2, 3], [1, 2, 3]) to be yes
    expect RbAuthCrypto.rc_constant_time_equal([1, 2, 3], [1, 2, 4]) to be no
    expect RbAuthCrypto.rc_constant_time_equal([1, 2], [1, 2, 3]) to be no
end

// ---- Argon2id -------------------------------------------------------------

test "argon2id matches an independent reference vector"
    import RbAuthCrypto
    expect hex.encode(RbAuthCrypto.rc_argon2id("password", "somesalt", 1, 8, 1, 32)) to be "f137f8e186a403a679ccd0606e5ab5dcdafe43c1640855ac8c6e33e9bd63eeb3"
end
test "argon2id phc hashes parse and verify"
    import RbAuthCrypto
    set t_encoded to "$argon2id$v=19$m=8,t=1,p=1$c29tZXNhbHQ$8Tf44YakA6Z5zNBgblq13Nr+Q8FkCFWsjG4z6b1j7rM"
    set t_parsed to RbAuthCrypto.rc_parse_phc(t_encoded)
    expect t_parsed.ok to be yes
    expect t_parsed.algorithm to be "argon2id"
    expect t_parsed.memory to be 8
    expect t_parsed.time to be 1
    expect t_parsed.parallelism to be 1
    expect RbAuthCrypto.rc_argon2id_check("password", t_encoded) to be yes
    expect RbAuthCrypto.rc_argon2id_check("wrong", t_encoded) to be no
end
test "argon2id phc encoder emits a verifiable record"
    import RbAuthCrypto
    set t_encoded to RbAuthCrypto.rc_argon2id_hash("secret", "salty-salt", 1, 8, 1, 16)
    expect starts_with(t_encoded, "$argon2id$v=19$m=8,t=1,p=1$") to be yes
    set t_parsed to RbAuthCrypto.rc_parse_phc(t_encoded)
    expect t_parsed.ok to be yes
    expect length(RbAuthCrypto.rc_base64url_decode(t_parsed.hash)) to be 16
end
test "argon2id rejects malformed phc records"
    import RbAuthCrypto
    expect RbAuthCrypto.rc_argon2id_verify("password", "not-a-phc").ok to be no
    expect RbAuthCrypto.rc_argon2id_verify("password", "$bcrypt$v=19$m=8,t=1,p=1$c29tZXNhbHQ$AAAA").ok to be no
end

// ---- HMAC key rotation ----------------------------------------------------

test "key ring signs and verifies with the active key"
    import RbAuth
    set t_ring to RbAuth.new_key_ring()
    set t_added to RbAuth.add_key(t_ring, "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100)
    expect t_added.ok to be yes
    set t_ring to t_added.ring
    expect t_ring.active to be "k1"
    set t_signed to RbAuth.sign(t_ring, "hello", 110)
    expect t_signed.ok to be yes
    expect t_signed.kid to be "k1"
    expect RbAuth.signature_valid(t_ring, t_signed.token, "hello", 115, 60) to be yes
    expect RbAuth.signature_valid(t_ring, t_signed.token, "tampered", 115, 60) to be no
end
test "key rotation keeps old signatures valid during overlap"
    import RbAuth
    set t_ring to RbAuth.new_key_ring()
    set t_ring to RbAuth.add_key(t_ring, "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    set t_old to RbAuth.sign(t_ring, "payload", 110)
    set t_rotated to RbAuth.rotate_key(t_ring, "k2", "ffeeddccbbaa99887766554433221100ffeeddccbbaa99887766554433221100", 120, 30)
    expect t_rotated.ok to be yes
    set t_ring to t_rotated.ring
    expect t_ring.active to be "k2"
    expect t_rotated.previous to be "k1"
    expect RbAuth.find_key(t_ring, "k1").key.status to be "retiring"
    expect RbAuth.signature_valid(t_ring, t_old.token, "payload", 130, 60) to be yes
    set t_new to RbAuth.sign(t_ring, "payload", 130)
    expect t_new.kid to be "k2"
    expect RbAuth.signature_valid(t_ring, t_new.token, "payload", 131, 60) to be yes
    expect RbAuth.signature_valid(t_ring, t_old.token, "payload", 151, 60) to be no
end
test "revoking a key invalidates its signatures immediately"
    import RbAuth
    set t_ring to RbAuth.new_key_ring()
    set t_ring to RbAuth.add_key(t_ring, "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    set t_signed to RbAuth.sign(t_ring, "payload", 110)
    set t_revoked to RbAuth.revoke_key(t_ring, "k1", 120)
    expect t_revoked.ok to be yes
    expect t_revoked.ring.active to be ""
    set t_check to RbAuth.verify_signature(t_revoked.ring, t_signed.token, "payload", 121, 60)
    expect t_check.valid to be no
    expect t_check.reason to be "key revoked"
end
test "key ring rejects duplicates and lets retired keys be pruned"
    import RbAuth
    set t_ring to RbAuth.new_key_ring()
    set t_ring to RbAuth.add_key(t_ring, "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    expect RbAuth.add_key(t_ring, "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 101).ok to be no
    set t_ring to RbAuth.rotate_key(t_ring, "k2", "ffeeddccbbaa99887766554433221100ffeeddccbbaa99887766554433221100", 120, 10).ring
    set t_pruned to RbAuth.prune_keys(t_ring, 131)
    expect t_pruned.ok to be yes
    expect t_pruned.removed to be 1
    expect RbAuth.key_ids(t_pruned.ring) to be ["k2"]
end
test "key ring rejects malformed and unknown tokens"
    import RbAuth
    set t_ring to RbAuth.new_key_ring()
    set t_ring to RbAuth.add_key(t_ring, "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    expect RbAuth.verify_signature(t_ring, "bad", "m", 101, 60).valid to be no
    expect RbAuth.verify_signature(t_ring, "rbk1.k1.100.zz", "m", 101, 60).valid to be no
    expect RbAuth.verify_signature(t_ring, "rbk1.k9.100.zz", "m", 101, 60).valid to be no
end

// ---- refresh token revocation store ---------------------------------------

test "refresh tokens are stored hashed and validate until expiry"
    import RbAuth
    set t_store to RbAuth.new_revocation_store()
    set t_issued to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 100, 60, "raw-token-1")
    expect t_issued.ok to be yes
    expect t_issued.family to be "fam1"
    expect t_issued.record.hash is not "raw-token-1" to be yes
    set t_store to t_issued.store
    expect RbAuth.refresh_token_valid(t_store, "raw-token-1", 110) to be yes
    expect RbAuth.refresh_token_valid(t_store, "raw-token-1", 160) to be no
    expect RbAuth.validate_refresh_token(t_store, "missing", 110).reason to be "unknown refresh token"
end
test "refresh rotation marks the old token used and issues a successor"
    import RbAuth
    set t_store to RbAuth.new_revocation_store()
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 100, 60, "raw-1").store
    set t_rotated to RbAuth.rotate_refresh_token_with_value(t_store, "raw-1", 110, 60, "raw-2")
    expect t_rotated.ok to be yes
    expect t_rotated.token to be "raw-2"
    expect t_rotated.record.generation to be 2
    set t_store to t_rotated.store
    expect RbAuth.refresh_token_valid(t_store, "raw-1", 111) to be no
    expect RbAuth.validate_refresh_token(t_store, "raw-1", 111).reason to be "refresh token already used"
    expect RbAuth.refresh_token_valid(t_store, "raw-2", 111) to be yes
end
test "reusing a rotated refresh token revokes the whole family"
    import RbAuth
    set t_store to RbAuth.new_revocation_store()
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 100, 60, "raw-1").store
    set t_reuse to RbAuth.rotate_refresh_token_with_value(t_store, "raw-1", 110, 60, "raw-2")
    set t_store to t_reuse.store
    set t_attack to RbAuth.rotate_refresh_token_with_value(t_store, "raw-1", 120, 60, "raw-3")
    expect t_attack.ok to be no
    expect t_attack.reuse to be yes
    expect t_attack.error to be "refresh token reuse detected"
    set t_store to t_attack.store
    expect RbAuth.refresh_token_valid(t_store, "raw-2", 121) to be no
    expect RbAuth.refresh_token_revoked(t_store, "raw-2") to be yes
    expect RbAuth.refresh_token_stats(t_store, 121).revoked to be 2
end
test "refresh tokens can be revoked individually by family or by user"
    import RbAuth
    set t_store to RbAuth.new_revocation_store()
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 100, 60, "alice-1").store
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 101, 60, "alice-2").store
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam2", "bob", 102, 60, "bob-1").store
    set t_family to RbAuth.revoke_token_family(t_store, "fam1", 110)
    expect t_family.ok to be yes
    expect t_family.revoked to be 2
    set t_store to t_family.store
    expect RbAuth.refresh_token_revoked(t_store, "alice-1") to be yes
    expect RbAuth.refresh_token_revoked(t_store, "bob-1") to be no
    set t_user to RbAuth.revoke_user_tokens(t_store, "bob", 111)
    expect t_user.revoked to be 1
    expect RbAuth.refresh_token_revoked(t_user.store, "bob-1") to be yes
end
test "refresh store pruning drops expired and old revoked records"
    import RbAuth
    set t_store to RbAuth.new_revocation_store()
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 100, 10, "short-lived").store
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam2", "bob", 100, 100, "long-lived").store
    set t_revoked to RbAuth.revoke_refresh_token(t_store, "long-lived", 110)
    set t_store to t_revoked.store
    set t_pruned to RbAuth.prune_refresh_tokens(t_store, 200, 0)
    expect t_pruned.ok to be yes
    expect t_pruned.removed to be 2
    expect length(t_pruned.store.tokens) to be 0
end
test "refresh store survives a JSON round trip"
    import RbAuth
    import RbAuthTokens
    set t_store to RbAuth.new_revocation_store()
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 100, 60, "raw-json").store
    set t_text to json.stringify(t_store)
    set t_loaded to RbAuthTokens.rt_from_json(t_text)
    expect t_loaded.ok to be yes
    expect RbAuth.refresh_token_valid(t_loaded.store, "raw-json", 110) to be yes
end

// ---- integrated authentication flow --------------------------------------

test "service registers a user with a phc password record"
    import RbAuth
    set t_service to RbAuth.new_service()
    set t_register to RbAuth.register_user(t_service, "alice", "correct horse", 100, 1, 8, 1, 32)
    expect t_register.ok to be yes
    expect t_register.user.username to be "alice"
    expect t_register.user.disabled to be no
    expect starts_with(t_register.user.password_hash, "$argon2id$v=19$m=8,t=1,p=1$") to be yes
    expect RbAuth.register_user(t_register.service, "alice", "other", 101, 1, 8, 1, 32).ok to be no
end
test "service logs in, rotates, and detects refresh reuse"
    import RbAuth
    set t_service to RbAuth.new_service()
    set t_ring to RbAuth.add_key(RbAuth.new_key_ring(), "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    set t_service.keys to t_ring
    set t_service.users to [{
        username: "alice",
        salt: "73616c74792d73616c74",
        password_hash: "$argon2id$v=19$m=8,t=1,p=1$c2FsdHktc2FsdA$NI0BYl6ZWKJQqptaql32QCiAJKuVVrB5gwUYYKxI73g",
        created_at: 100,
        updated_at: 100,
        disabled: no
    }]
    set t_login to RbAuth.login(t_service, "alice", "correct horse", 110, 300, 600)
    expect t_login.ok to be yes
    set t_service to t_login.service
    expect RbAuth.verify_access(t_service, t_login.access_token, "alice", 120, 300).valid to be yes
    expect RbAuth.verify_access(t_service, t_login.access_token, "bob", 120, 300).valid to be no
    set t_refreshed to RbAuth.refresh_session(t_service, t_login.refresh_token, 130, 300, 600)
    expect t_refreshed.ok to be yes
    set t_service to t_refreshed.service
    expect RbAuth.refresh_token_valid(t_service.refresh, t_login.refresh_token, 140) to be no
    expect RbAuth.refresh_token_valid(t_service.refresh, t_refreshed.refresh_token, 140) to be yes
    set t_reuse to RbAuth.refresh_session(t_service, t_login.refresh_token, 150, 300, 600)
    expect t_reuse.ok to be no
    expect t_reuse.reuse to be yes
end
