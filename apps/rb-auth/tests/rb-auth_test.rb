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

// ---- hardened crypto validation -------------------------------------------

test "hex validation rejects malformed key material"
    import RbAuthCrypto
    expect RbAuthCrypto.rc_is_hex("001122aabb") to be yes
    expect RbAuthCrypto.rc_is_hex("001122AABB") to be yes
    expect RbAuthCrypto.rc_is_hex("001122aab") to be no
    expect RbAuthCrypto.rc_is_hex("001122aazz") to be no
    expect RbAuthCrypto.rc_is_hex(1234) to be no
end
test "argon2 parameter bounds reject unsafe or malformed costs"
    import RbAuthCrypto
    expect RbAuthCrypto.rc_validate_argon2_params(1, 8, 1, 32).ok to be yes
    expect RbAuthCrypto.rc_validate_argon2_params(0, 8, 1, 32).ok to be no
    expect RbAuthCrypto.rc_validate_argon2_params(1, 7, 1, 32).ok to be no
    expect RbAuthCrypto.rc_validate_argon2_params(1, 8, 2, 32).ok to be no
    expect RbAuthCrypto.rc_validate_argon2_params(1.5, 8, 1, 32).ok to be no
    expect RbAuthCrypto.rc_validate_argon2_params(1, 8, 1, 3).ok to be no
    expect RbAuthCrypto.rc_validate_argon2_params(1, 300000, 1, 32).ok to be no
end
test "phc parsing rejects unsupported versions and duplicate parameters"
    import RbAuthCrypto
    expect RbAuthCrypto.rc_parse_phc("$argon2id$v=16$m=8,t=1,p=1$c29tZXNhbHQ$AAAA").ok to be no
    expect RbAuthCrypto.rc_parse_phc("$argon2id$v=19$m=8,t=1,p=1,m=9$c29tZXNhbHQ$AAAA").ok to be no
    expect RbAuthCrypto.rc_parse_phc("$argon2id$v=19$m=8,t=1$c29tZXNhbHQ$AAAA").ok to be no
    expect RbAuthCrypto.rc_parse_phc("$argon2id$v=19$m=8,t=1,p=1,x=1$c29tZXNhbHQ$AAAA").ok to be no
    expect RbAuthCrypto.rc_parse_phc("$argon2id$v=19$m=99999999,t=1,p=1$c29tZXNhbHQ$AAAA").ok to be no
    expect RbAuthCrypto.rc_parse_phc("$argon2id$v=19$m=8,t=1,p=1$c29tZXNhbHQ$AAAA").ok to be yes
end
test "argon2 verification rejects hostile phc parameters without hashing"
    import RbAuthCrypto
    expect RbAuthCrypto.rc_argon2id_verify("password", "$argon2id$v=19$m=99999999,t=1,p=1$c29tZXNhbHQ$AAAA").ok to be no
    expect RbAuthCrypto.rc_argon2id_verify("password", "$argon2id$v=19$m=8,t=1,p=1$c2FsdA$AAAA").ok to be no
    expect RbAuthCrypto.rc_argon2id_verify("password", "$argon2id$v=19$m=8,t=1,p=1$c29tZXNhbHQ$AAAA").ok to be no
    expect RbAuthCrypto.rc_argon2id_verify(12, "$argon2id$v=19$m=8,t=1,p=1$c29tZXNhbHQ$AAAA").ok to be no
end
test "checked password hashing validates salt and cost inputs"
    import RbAuthCrypto
    set t_ok to RbAuthCrypto.rc_argon2id_hash_checked("secret", bytes.from_text("12345678"), 1, 8, 1, 16)
    expect t_ok.ok to be yes
    expect starts_with(t_ok.encoded, "$argon2id$v=19$m=8,t=1,p=1$") to be yes
    expect RbAuthCrypto.rc_argon2id_hash_checked("secret", bytes.from_text("short"), 1, 8, 1, 16).ok to be no
    expect RbAuthCrypto.rc_argon2id_hash_checked("secret", bytes.from_text("12345678"), 0, 8, 1, 16).ok to be no
    expect RbAuthCrypto.rc_argon2id_hash_checked(12, bytes.from_text("12345678"), 1, 8, 1, 16).ok to be no
end
test "rehash detection tracks cost and output length changes"
    import RbAuth
    set t_encoded to "$argon2id$v=19$m=8,t=1,p=1$c2FsdHktc2FsdA$NI0BYl6ZWKJQqptaql32QCiAJKuVVrB5gwUYYKxI73g"
    expect RbAuth.password_needs_rehash(t_encoded, 1, 8, 1, 32).needs_rehash to be no
    expect RbAuth.password_needs_rehash(t_encoded, 2, 8, 1, 32).needs_rehash to be yes
    expect RbAuth.password_needs_rehash(t_encoded, 1, 8, 1, 16).needs_rehash to be yes
    expect RbAuth.password_needs_rehash("bad", 1, 8, 1, 16).ok to be no
end
test "hmac verification compares expected hex safely"
    import RbAuth
    set t_mac to RbAuth.hmac_sha256_text("Jefe", "what do ya want for nothing?")
    expect RbAuth.hmac_sha256_verify(bytes.from_text("Jefe"), bytes.from_text("what do ya want for nothing?"), t_mac) to be yes
    expect RbAuth.hmac_sha256_verify(bytes.from_text("Jefe"), bytes.from_text("what do ya want for nothing?"), uppercase(t_mac)) to be yes
    expect RbAuth.hmac_sha256_verify(bytes.from_text("Jefe"), bytes.from_text("different"), t_mac) to be no
    expect RbAuth.hmac_sha256_verify(bytes.from_text("Jefe"), bytes.from_text("what do ya want for nothing?"), "abcd") to be no
end

// ---- hardened key-ring validation -----------------------------------------

test "key ring rejects unsafe ids and malformed secrets"
    import RbAuth
    set t_ring to RbAuth.new_key_ring()
    set t_secret to "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff"
    expect RbAuth.add_key(t_ring, "k.1", t_secret, 100).ok to be no
    expect RbAuth.add_key(t_ring, "k|1", t_secret, 100).ok to be no
    expect RbAuth.add_key(t_ring, " k1", t_secret, 100).ok to be no
    expect RbAuth.add_key(t_ring, "k1", "zz2233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ok to be no
    expect RbAuth.add_key(t_ring, "k1", "0011223344556677", 100).ok to be no
    expect RbAuth.add_key(t_ring, "k1", t_secret, 100).ok to be yes
end
test "overlap-aware key addition expires the previous active key"
    import RbAuth
    set t_ring to RbAuth.new_key_ring()
    set t_ring to RbAuth.add_key(t_ring, "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    set t_old to RbAuth.sign(t_ring, "payload", 110)
    set t_added to RbAuth.add_key_with_overlap(t_ring, "k2", "ffeeddccbbaa99887766554433221100ffeeddccbbaa99887766554433221100", 120, 20)
    expect t_added.ok to be yes
    set t_ring to t_added.ring
    expect t_ring.active to be "k2"
    expect RbAuth.find_key(t_ring, "k1").key.status to be "retiring"
    expect RbAuth.find_key(t_ring, "k1").key.expires_at to be 140
    expect RbAuth.signature_valid(t_ring, t_old.token, "payload", 139, 0) to be yes
    expect RbAuth.signature_valid(t_ring, t_old.token, "payload", 140, 0) to be no
end
test "key verification rejects future and negative timestamps"
    import RbAuth
    set t_ring to RbAuth.new_key_ring()
    set t_ring to RbAuth.add_key(t_ring, "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    set t_future to RbAuth.sign(t_ring, "payload", 200)
    expect RbAuth.verify_signature(t_ring, t_future.token, "payload", 100, 0).reason to be "token issued in the future"
    set t_negative to RbAuth.sign(t_ring, "payload", -1)
    expect RbAuth.verify_signature(t_ring, t_negative.token, "payload", 0, 0).reason to be "malformed timestamp"
end
test "key ring json validation rejects corrupted state"
    import RbAuth
    import RbAuthKeys
    set t_ring to RbAuth.new_key_ring()
    set t_ring to RbAuth.add_key(t_ring, "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    expect RbAuth.validate_key_ring(t_ring).ok to be yes
    expect RbAuthKeys.rk_from_json(RbAuthKeys.rk_to_json(t_ring)).ok to be yes
    expect RbAuthKeys.rk_from_json("not json").ok to be no
    expect RbAuthKeys.rk_from_json(json.stringify({version: 99, active: "k1", keys: t_ring.keys})).ok to be no
    expect RbAuthKeys.rk_from_json(json.stringify({version: 1, active: "k9", keys: t_ring.keys})).ok to be no
    set t_bad_secret to {version: 1, active: "k1", keys: [{id: "k1", secret: "zz", status: "active", created_at: 100, activated_at: 100, expires_at: 0, rotated_from: ""}]}
    expect RbAuthKeys.rk_from_json(json.stringify(t_bad_secret)).ok to be no
    set t_bad_status to {version: 1, active: "k1", keys: [{id: "k1", secret: t_ring.keys[0].secret, status: "frozen", created_at: 100, activated_at: 100, expires_at: 0, rotated_from: ""}]}
    expect RbAuthKeys.rk_from_json(json.stringify(t_bad_status)).ok to be no
end

// ---- hardened refresh-store validation ------------------------------------

test "refresh issuance rejects empty users and non-numeric times"
    import RbAuth
    set t_store to RbAuth.new_revocation_store()
    expect RbAuth.issue_refresh_token_with_value(t_store, "fam1", "", 100, 60, "raw-a").ok to be no
    expect RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", "100", 60, "raw-a").ok to be no
    expect RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 100, "60", "raw-a").ok to be no
end
test "refresh issuance refuses to resurrect a revoked family"
    import RbAuth
    set t_store to RbAuth.new_revocation_store()
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 100, 60, "raw-1").store
    set t_store to RbAuth.revoke_token_family(t_store, "fam1", 110).store
    set t_issue to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 120, 60, "raw-2")
    expect t_issue.ok to be no
    expect t_issue.error to be "refresh token family revoked"
    expect RbAuth.refresh_family_revoked(t_store, "fam1") to be yes
end
test "refresh validation and rotation reject future-issued tokens"
    import RbAuth
    set t_store to RbAuth.new_revocation_store()
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 200, 60, "future").store
    expect RbAuth.validate_refresh_token(t_store, "future", 100).reason to be "refresh token issued in the future"
    set t_rotated to RbAuth.rotate_refresh_token_with_value(t_store, "future", 100, 60, "next")
    expect t_rotated.ok to be no
    expect t_rotated.error to be "refresh token issued in the future"
end
test "refresh tokens can be revoked by stored hash and in bulk"
    import RbAuth
    import RbAuthTokens
    set t_store to RbAuth.new_revocation_store()
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 100, 60, "hash-me").store
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam2", "bob", 100, 60, "keep-me").store
    set t_hash to RbAuthTokens.rt_hash("hash-me")
    set t_revoked to RbAuth.revoke_refresh_token_hash(t_store, t_hash, 110)
    expect t_revoked.ok to be yes
    expect t_revoked.revoked to be yes
    set t_store to t_revoked.store
    expect RbAuth.refresh_token_revoked(t_store, "hash-me") to be yes
    expect RbAuth.revoke_refresh_token_hash(t_store, "nothex", 111).ok to be no
    set t_all to RbAuth.revoke_all_refresh_tokens(t_store, 120)
    expect t_all.ok to be yes
    expect t_all.revoked to be 1
    expect RbAuth.refresh_token_stats(t_all.store, 121).revoked to be 2
end
test "refresh store json validation rejects corrupted state"
    import RbAuth
    import RbAuthTokens
    set t_store to RbAuth.new_revocation_store()
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 100, 60, "raw-json-2").store
    expect RbAuth.validate_refresh_store(t_store).ok to be yes
    expect RbAuthTokens.rt_from_json(json.stringify(t_store)).ok to be yes
    expect RbAuthTokens.rt_from_json("nope").ok to be no
    expect RbAuthTokens.rt_from_json(json.stringify({version: 9, tokens: t_store.tokens})).ok to be no
    set t_bad_hash to {version: 1, tokens: [{hash: "xyz", family: "fam1", user: "alice", issued_at: 100, expires_at: 160, used_at: 0, revoked_at: 0, replaced_by: "", generation: 1, status: "active"}]}
    expect RbAuthTokens.rt_from_json(json.stringify(t_bad_hash)).ok to be no
    set t_bad_status to {version: 1, tokens: [{hash: t_store.tokens[0].hash, family: "fam1", user: "alice", issued_at: 100, expires_at: 160, used_at: 0, revoked_at: 0, replaced_by: "", generation: 1, status: "unknown"}]}
    expect RbAuthTokens.rt_from_json(json.stringify(t_bad_status)).ok to be no
end

// ---- hardened integrated service ------------------------------------------

test "registration rejects empty credentials and unsafe costs"
    import RbAuth
    set t_service to RbAuth.new_service()
    expect RbAuth.register_user(t_service, "", "pw", 100, 1, 8, 1, 32).ok to be no
    expect RbAuth.register_user(t_service, "alice", "", 100, 1, 8, 1, 32).ok to be no
    expect RbAuth.register_user(t_service, " alice", "pw", 100, 1, 8, 1, 32).ok to be no
    expect RbAuth.register_user(t_service, "alice", "pw", 100, 0, 8, 1, 32).ok to be no
    expect RbAuth.register_user(t_service, "alice", "pw", "100", 1, 8, 1, 32).ok to be no
end
test "password change rotates the hash and revokes existing sessions"
    import RbAuth
    set t_service to RbAuth.new_service()
    set t_service.keys to RbAuth.add_key(RbAuth.new_key_ring(), "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    set t_service.users to [{username: "alice", salt: "73616c74792d73616c74", password_hash: "$argon2id$v=19$m=8,t=1,p=1$c2FsdHktc2FsdA$NI0BYl6ZWKJQqptaql32QCiAJKuVVrB5gwUYYKxI73g", created_at: 100, updated_at: 100, disabled: no}]
    set t_old_hash to t_service.users[0].password_hash
    set t_issued to RbAuth.issue_refresh_token_with_value(t_service.refresh, "fam1", "alice", 110, 600, "old-session")
    set t_service.refresh to t_issued.store
    set t_changed to RbAuth.change_password(t_service, "alice", "correct horse", "new-password", 120, 1, 8, 1, 4)
    expect t_changed.ok to be yes
    expect t_changed.revoked to be 1
    expect t_changed.user.password_hash is not t_old_hash to be yes
    expect starts_with(t_changed.user.password_hash, "$argon2id$v=19$m=8,t=1,p=1$") to be yes
    expect RbAuth.refresh_token_valid(t_changed.service.refresh, "old-session", 130) to be no
end
test "disabling a user revokes sessions and blocks login"
    import RbAuth
    set t_service to RbAuth.new_service()
    set t_service.keys to RbAuth.add_key(RbAuth.new_key_ring(), "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    set t_service.users to [{username: "alice", salt: "73616c74792d73616c74", password_hash: "$argon2id$v=19$m=8,t=1,p=1$c2FsdHktc2FsdA$NI0BYl6ZWKJQqptaql32QCiAJKuVVrB5gwUYYKxI73g", created_at: 100, updated_at: 100, disabled: no}]
    set t_issued to RbAuth.issue_refresh_token_with_value(t_service.refresh, "fam1", "alice", 110, 600, "session-1")
    set t_service.refresh to t_issued.store
    set t_disabled to RbAuth.disable_user(t_service, "alice", 120)
    expect t_disabled.ok to be yes
    expect t_disabled.revoked to be 1
    set t_service to t_disabled.service
    expect RbAuth.authenticate(t_service, "alice", "correct horse").ok to be no
    expect RbAuth.refresh_token_valid(t_service.refresh, "session-1", 130) to be no
end
test "refresh session rejects tokens for missing or disabled users"
    import RbAuth
    set t_service to RbAuth.new_service()
    set t_service.keys to RbAuth.add_key(RbAuth.new_key_ring(), "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    set t_store to RbAuth.new_revocation_store()
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "ghost", 100, 600, "ghost-token").store
    set t_service.refresh to t_store
    set t_missing to RbAuth.refresh_session(t_service, "ghost-token", 110, 300, 600)
    expect t_missing.ok to be no
    expect t_missing.error to be "unknown user: ghost"
    expect RbAuth.refresh_family_revoked(t_missing.service.refresh, "fam1") to be yes
    set t_service.users to [{username: "alice", salt: "73616c74792d73616c74", password_hash: "$argon2id$v=19$m=8,t=1,p=1$c2FsdHktc2FsdA$NI0BYl6ZWKJQqptaql32QCiAJKuVVrB5gwUYYKxI73g", created_at: 100, updated_at: 120, disabled: yes}]
    set t_disabled_store to RbAuth.new_revocation_store()
    set t_disabled_store to RbAuth.issue_refresh_token_with_value(t_disabled_store, "fam2", "alice", 100, 600, "disabled-token").store
    set t_service.refresh to t_disabled_store
    set t_blocked to RbAuth.refresh_session(t_service, "disabled-token", 130, 300, 600)
    expect t_blocked.ok to be no
    expect t_blocked.error to be "user is disabled"
    expect RbAuth.refresh_family_revoked(t_blocked.service.refresh, "fam2") to be yes
end

// ---- additional key-ring lifecycle coverage -------------------------------

test "keys support explicit activate retire prune and remove"
    import RbAuth
    set t_ring to RbAuth.new_key_ring()
    set t_ring to RbAuth.add_key(t_ring, "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    set t_ring to RbAuth.rotate_key(t_ring, "k2", "ffeeddccbbaa99887766554433221100ffeeddccbbaa99887766554433221100", 120, 30).ring
    set t_activated to RbAuth.activate_key(t_ring, "k1")
    expect t_activated.ok to be yes
    expect t_activated.ring.active to be "k1"
    expect RbAuth.find_key(t_activated.ring, "k1").key.status to be "active"
    expect RbAuth.find_key(t_activated.ring, "k1").key.expires_at to be 0
    expect RbAuth.find_key(t_activated.ring, "k2").key.status to be "retiring"
    expect RbAuth.retire_key(t_activated.ring, "k1", 130, 10).ok to be no
    set t_retired to RbAuth.retire_key(t_activated.ring, "k2", 130, 10)
    expect t_retired.ok to be yes
    expect RbAuth.find_key(t_retired.ring, "k2").key.expires_at to be 140
    set t_pruned to RbAuth.prune_keys(t_retired.ring, 141)
    expect t_pruned.removed to be 1
    expect RbAuth.key_ids(t_pruned.ring) to be ["k1"]
    set t_removed to RbAuth.remove_key(t_pruned.ring, "k1")
    expect t_removed.ok to be yes
    expect t_removed.ring.active to be ""
    expect RbAuth.key_ids(t_removed.ring) to be []
end
test "signing rejects non-text messages and inactive keys"
    import RbAuth
    set t_ring to RbAuth.new_key_ring()
    set t_ring to RbAuth.add_key(t_ring, "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    expect RbAuth.sign(t_ring, 123, 110).ok to be no
    set t_signed to RbAuth.sign(t_ring, "payload", 110)
    expect RbAuth.verify_signature(t_ring, t_signed.token, 123, 111, 60).reason to be "message must be text"
    set t_ring to RbAuth.rotate_key(t_ring, "k2", "ffeeddccbbaa99887766554433221100ffeeddccbbaa99887766554433221100", 120, 30).ring
    expect RbAuth.sign_with_key(t_ring, "k1", "payload", 125).ok to be no
end

// ---- additional refresh-store hardening coverage --------------------------

test "refresh store rejects malformed token and timestamp inputs"
    import RbAuth
    set t_store to RbAuth.new_revocation_store()
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 100, 60, "raw-hard").store
    expect RbAuth.validate_refresh_token(t_store, 123, 110).valid to be no
    expect RbAuth.validate_refresh_token(t_store, 123, 110).reason to be "refresh token must be text"
    expect RbAuth.validate_refresh_token(t_store, "raw-hard", "110").ok to be no
    expect RbAuth.rotate_refresh_token(t_store, "raw-hard", "110", 60).ok to be no
    expect RbAuth.rotate_refresh_token(t_store, "raw-hard", 110, "60").ok to be no
    expect RbAuth.revoke_refresh_token(t_store, "raw-hard", "110").ok to be no
    expect RbAuth.revoke_all_refresh_tokens(t_store, "110").ok to be no
    expect RbAuth.revoke_token_family(t_store, "fam1", "110").ok to be no
    expect RbAuth.revoke_user_tokens(t_store, "alice", "110").ok to be no
    expect RbAuth.prune_refresh_tokens(t_store, "200", 0).ok to be no
    expect RbAuth.prune_refresh_tokens(t_store, 200, "0").ok to be no
    expect RbAuth.refresh_token_stats(t_store, "110").ok to be no
end
test "refresh rotation rejects expired tokens and duplicate replacements"
    import RbAuth
    set t_store to RbAuth.new_revocation_store()
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 100, 10, "short").store
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam2", "bob", 100, 100, "other").store
    expect RbAuth.rotate_refresh_token_with_value(t_store, "short", 111, 60, "next").ok to be no
    expect RbAuth.rotate_refresh_token_with_value(t_store, "short", 111, 60, "next").error to be "refresh token expired"
    expect RbAuth.rotate_refresh_token_with_value(t_store, "other", 111, 60, "other").ok to be no
    expect RbAuth.issue_refresh_token_with_value(t_store, "fam3", "carol", 100, 60, "other").ok to be no
end

test "key ring json validation requires a consistent active key id"
    import RbAuth
    import RbAuthKeys
    set t_ring to RbAuth.new_key_ring()
    set t_ring to RbAuth.add_key(t_ring, "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    expect RbAuthKeys.rk_from_json(json.stringify({version: 1, active: "", keys: t_ring.keys})).ok to be no
    set t_empty to RbAuthKeys.rk_from_json(json.stringify({version: 1, active: "", keys: []}))
    expect t_empty.ok to be yes
end

// ---- production hardening: random keys and lifecycle integrity ------------

test "random key helpers generate usable active keys"
    import RbAuth
    set t_ring to RbAuth.new_key_ring()
    set t_added to RbAuth.add_random_key(t_ring, "r1", 100)
    expect t_added.ok to be yes
    expect length(t_added.key.secret) to be 64
    expect RbAuth.has_key(t_added.ring, "r1") to be yes
    expect RbAuth.key_count(t_added.ring) to be 1
    expect RbAuth.active_key_id(t_added.ring) to be "r1"
    set t_signed to RbAuth.sign(t_added.ring, "payload", 110)
    expect t_signed.ok to be yes
    set t_rotated to RbAuth.rotate_random_key(t_added.ring, "r2", 120, 30)
    expect t_rotated.ok to be yes
    expect t_rotated.key.secret is not t_added.key.secret to be yes
    expect RbAuth.key_count(t_rotated.ring) to be 2
    expect RbAuth.signature_valid(t_rotated.ring, t_signed.token, "payload", 125, 60) to be yes
end
test "key ring validation rejects negative and inconsistent timestamps"
    import RbAuth
    import RbAuthKeys
    set t_secret to "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff"
    set t_negative to {version: 1, active: "k1", keys: [{id: "k1", secret: t_secret, status: "active", created_at: -1, activated_at: -1, expires_at: 0, rotated_from: ""}]}
    expect RbAuthKeys.rk_from_json(json.stringify(t_negative)).ok to be no
    set t_before to {version: 1, active: "k1", keys: [{id: "k1", secret: t_secret, status: "active", created_at: 100, activated_at: 50, expires_at: 0, rotated_from: ""}]}
    expect RbAuthKeys.rk_from_json(json.stringify(t_before)).ok to be no
    set t_fractional to {version: 1, active: "k1", keys: [{id: "k1", secret: t_secret, status: "active", created_at: 100.5, activated_at: 100.5, expires_at: 0, rotated_from: ""}]}
    expect RbAuthKeys.rk_from_json(json.stringify(t_fractional)).ok to be no
    set t_bad_source to {version: 1, active: "k1", keys: [{id: "k1", secret: t_secret, status: "active", created_at: 100, activated_at: 100, expires_at: 0, rotated_from: "bad|id"}]}
    expect RbAuthKeys.rk_from_json(json.stringify(t_bad_source)).ok to be no
    set t_self_source to {version: 1, active: "k1", keys: [{id: "k1", secret: t_secret, status: "active", created_at: 100, activated_at: 100, expires_at: 0, rotated_from: "k1"}]}
    expect RbAuthKeys.rk_from_json(json.stringify(t_self_source)).ok to be no
end
test "pruned key rings with an absent rotated_from key remain valid"
    import RbAuth
    import RbAuthKeys
    set t_ring to RbAuth.new_key_ring()
    set t_ring to RbAuth.add_key(t_ring, "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    set t_ring to RbAuth.rotate_key(t_ring, "k2", "ffeeddccbbaa99887766554433221100ffeeddccbbaa99887766554433221100", 120, 10).ring
    set t_pruned to RbAuth.prune_keys(t_ring, 131)
    expect t_pruned.removed to be 1
    expect RbAuth.find_key(t_pruned.ring, "k2").key.rotated_from to be "k1"
    expect RbAuth.validate_key_ring(t_pruned.ring).ok to be yes
    expect RbAuthKeys.rk_from_json(RbAuthKeys.rk_to_json(t_pruned.ring)).ok to be yes
end

// ---- production hardening: refresh-store integrity ------------------------

test "refresh store validation enforces lifecycle consistency"
    import RbAuth
    import RbAuthTokens
    set t_store to RbAuth.new_revocation_store()
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 100, 60, "life").store
    set t_hash to t_store.tokens[0].hash
    set t_active_used to {version: 1, tokens: [{hash: t_hash, family: "fam1", user: "alice", issued_at: 100, expires_at: 160, used_at: 110, revoked_at: 0, replaced_by: "", generation: 1, status: "active"}]}
    expect RbAuthTokens.rt_validate_store(t_active_used).ok to be no
    set t_used_revoked to {version: 1, tokens: [{hash: t_hash, family: "fam1", user: "alice", issued_at: 100, expires_at: 160, used_at: 110, revoked_at: 120, replaced_by: t_hash, generation: 1, status: "used"}]}
    expect RbAuthTokens.rt_validate_store(t_used_revoked).ok to be no
    set t_bad_replacement to {version: 1, tokens: [{hash: t_hash, family: "fam1", user: "alice", issued_at: 100, expires_at: 160, used_at: 110, revoked_at: 0, replaced_by: "nothex", generation: 1, status: "used"}]}
    expect RbAuthTokens.rt_validate_store(t_bad_replacement).ok to be no
    set t_bad_lifetime to {version: 1, tokens: [{hash: t_hash, family: "fam1", user: "alice", issued_at: 100, expires_at: 90, used_at: 0, revoked_at: 0, replaced_by: "", generation: 1, status: "active"}]}
    expect RbAuthTokens.rt_validate_store(t_bad_lifetime).ok to be no
    set t_bad_time to {version: 1, tokens: [{hash: t_hash, family: "fam1", user: "alice", issued_at: -1, expires_at: 60, used_at: 0, revoked_at: 0, replaced_by: "", generation: 1, status: "active"}]}
    expect RbAuthTokens.rt_validate_store(t_bad_time).ok to be no
    set t_used_ok to {version: 1, tokens: [{hash: t_hash, family: "fam1", user: "alice", issued_at: 100, expires_at: 160, used_at: 110, revoked_at: 0, replaced_by: t_hash, generation: 1, status: "used"}]}
    expect RbAuthTokens.rt_validate_store(t_used_ok).ok to be yes
end
test "refresh token hash lookup and revocation are case-insensitive"
    import RbAuth
    import RbAuthTokens
    set t_store to RbAuth.new_revocation_store()
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 100, 60, "case-token").store
    set t_hash to RbAuthTokens.rt_hash("case-token")
    expect RbAuth.find_refresh_token_hash(t_store, uppercase(t_hash)).ok to be yes
    expect RbAuth.find_refresh_token_hash(t_store, "zz").ok to be no
    set t_revoked to RbAuth.revoke_refresh_token_hash(t_store, uppercase(t_hash), 110)
    expect t_revoked.ok to be yes
    expect t_revoked.revoked to be yes
    expect RbAuth.refresh_token_revoked(t_revoked.store, "case-token") to be yes
end
test "refresh store rejects negative clock values"
    import RbAuth
    import RbAuthTokens
    set t_store to RbAuth.new_revocation_store()
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 100, 60, "neg").store
    set t_hash to RbAuthTokens.rt_hash("neg")
    expect RbAuth.issue_refresh_token_with_value(t_store, "fam2", "bob", -1, 60, "neg-2").ok to be no
    expect RbAuth.validate_refresh_token(t_store, "neg", -1).ok to be no
    expect RbAuth.rotate_refresh_token(t_store, "neg", -1, 60).ok to be no
    expect RbAuth.revoke_refresh_token(t_store, "neg", -1).ok to be no
    expect RbAuth.revoke_refresh_token_hash(t_store, t_hash, -1).ok to be no
    expect RbAuth.revoke_all_refresh_tokens(t_store, -1).ok to be no
    expect RbAuth.revoke_token_family(t_store, "fam1", -1).ok to be no
    expect RbAuth.revoke_user_tokens(t_store, "alice", -1).ok to be no
    expect RbAuth.prune_refresh_tokens(t_store, -1, 0).ok to be no
    expect RbAuth.refresh_token_stats(t_store, -1).ok to be no
end
test "pruning an old used token leaves a valid active successor"
    import RbAuth
    import RbAuthTokens
    set t_store to RbAuth.new_revocation_store()
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 100, 10, "old").store
    set t_rotated to RbAuth.rotate_refresh_token_with_value(t_store, "old", 105, 100, "new")
    set t_store to t_rotated.store
    set t_pruned to RbAuth.prune_refresh_tokens(t_store, 120, 0)
    expect t_pruned.removed to be 1
    expect t_pruned.ok to be yes
    expect RbAuthTokens.rt_validate_store(t_pruned.store).ok to be yes
    expect RbAuth.refresh_token_valid(t_pruned.store, "new", 120) to be yes
    expect RbAuth.refresh_token_valid(t_pruned.store, "old", 120) to be no
end

// ---- production hardening: user lifecycle ---------------------------------

test "users can be found and re-enabled without losing credentials"
    import RbAuth
    set t_service to RbAuth.new_service()
    set t_password_hash to "$argon2id$v=19$m=8,t=1,p=1$c2FsdHktc2FsdA$NI0BYl6ZWKJQqptaql32QCiAJKuVVrB5gwUYYKxI73g"
    set t_service.users to [{
        username: "alice",
        salt: "73616c74792d73616c74",
        password_hash: t_password_hash,
        created_at: 100,
        updated_at: 100,
        disabled: yes
    }]
    expect RbAuth.find_user(t_service, "alice").user.disabled to be yes
    set t_enabled to RbAuth.enable_user(t_service, "alice", 150)
    expect t_enabled.ok to be yes
    expect t_enabled.user.disabled to be no
    expect t_enabled.user.updated_at to be 150
    expect t_enabled.user.password_hash to be t_password_hash
    expect t_enabled.user.salt to be "73616c74792d73616c74"
    expect RbAuth.find_user(t_enabled.service, "alice").user.disabled to be no
    expect RbAuth.enable_user(t_service, "ghost", 150).ok to be no
    expect RbAuth.enable_user(t_service, "alice", "150").ok to be no
end

// ---- review hardening: malformed inputs and intrinsic access expiry --------

test "signature verification returns errors for malformed clocks and ages"
    import RbAuth
    set t_secret to "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff"
    set t_ring to RbAuth.add_key(RbAuth.new_key_ring(), "k1", t_secret, 100).ring
    set t_signed to RbAuth.sign(t_ring, "payload", 100)
    set t_bad_now to RbAuth.verify_signature(t_ring, t_signed.token, "payload", "999", 1)
    expect t_bad_now.ok to be no
    expect t_bad_now.valid to be no
    set t_bad_age to RbAuth.verify_signature(t_ring, t_signed.token, "payload", 999, "1")
    expect t_bad_age.ok to be no
    expect t_bad_age.valid to be no
    expect RbAuth.verify_signature(t_ring, t_signed.token, "payload", 999, 0).valid to be yes
    expect RbAuth.hmac_sha256_verify(bytes.from_text("key"), bytes.from_text("msg"), 123) to be no
    expect RbAuth.hmac_sha256_verify(bytes.from_text("key"), bytes.from_text("msg"), "abcd") to be no
end
test "access tokens expire from the ttl embedded by login"
    import RbAuth
    set t_service to RbAuth.new_service()
    set t_service.keys to RbAuth.add_key(RbAuth.new_key_ring(), "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    set t_service.users to [{username: "alice", salt: "73616c74792d73616c74", password_hash: "$argon2id$v=19$m=8,t=1,p=1$c2FsdHktc2FsdA$NI0BYl6ZWKJQqptaql32QCiAJKuVVrB5gwUYYKxI73g", created_at: 100, updated_at: 100, disabled: no}]
    expect RbAuth.login(t_service, "alice", "correct horse", 100, 0, 600).ok to be no
    set t_login to RbAuth.login(t_service, "alice", "correct horse", 100, 1, 600)
    expect t_login.ok to be yes
    expect t_login.access_ttl to be 1
    expect t_login.access_expires_at to be 101
    expect RbAuth.verify_access(t_login.service, t_login.access_token, "alice", 100, 0).valid to be yes
    expect RbAuth.verify_access(t_login.service, t_login.access_token, "alice", 102, 0).valid to be no
end
test "disabled accounts reveal status only after a correct password"
    import RbAuth
    set t_service to RbAuth.new_service()
    set t_service.users to [{username: "alice", salt: "73616c74792d73616c74", password_hash: "$argon2id$v=19$m=8,t=1,p=1$c2FsdHktc2FsdA$NI0BYl6ZWKJQqptaql32QCiAJKuVVrB5gwUYYKxI73g", created_at: 100, updated_at: 100, disabled: yes}]
    set t_wrong to RbAuth.authenticate(t_service, "alice", "wrong password")
    expect t_wrong.ok to be no
    expect t_wrong.error to be "invalid username or password"
    set t_right to RbAuth.authenticate(t_service, "alice", "correct horse")
    expect t_right.ok to be no
    expect t_right.error to be "user is disabled"
    expect RbAuth.find_user(t_service, 123).ok to be no
end

// ---- review hardening: key demotion and revocation -----------------------

test "add_key gives the demoted active key a bounded lifetime"
    import RbAuth
    set t_ring to RbAuth.add_key(RbAuth.new_key_ring(), "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    set t_old to RbAuth.sign(t_ring, "payload", 110)
    set t_added to RbAuth.add_key(t_ring, "k2", "ffeeddccbbaa99887766554433221100ffeeddccbbaa99887766554433221100", 120)
    expect t_added.ok to be yes
    expect RbAuth.find_key(t_added.ring, "k1").key.status to be "retiring"
    expect RbAuth.find_key(t_added.ring, "k1").key.expires_at to be 420
    expect RbAuth.signature_valid(t_added.ring, t_old.token, "payload", 419, 0) to be yes
    expect RbAuth.signature_valid(t_added.ring, t_old.token, "payload", 420, 0) to be no
    expect RbAuth.signature_valid(t_added.ring, t_old.token, "payload", 999999, 0) to be no
end
test "activate_key gives the demoted active key a bounded lifetime"
    import RbAuth
    set t_ring to RbAuth.add_key(RbAuth.new_key_ring(), "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    set t_ring to RbAuth.rotate_key(t_ring, "k2", "ffeeddccbbaa99887766554433221100ffeeddccbbaa99887766554433221100", 120, 30).ring
    set t_old to RbAuth.sign(t_ring, "payload", 130)
    set t_activated to RbAuth.activate_key(t_ring, "k1")
    expect t_activated.ok to be yes
    expect RbAuth.find_key(t_activated.ring, "k2").key.status to be "retiring"
    expect RbAuth.find_key(t_activated.ring, "k2").key.expires_at to be 150
    expect RbAuth.signature_valid(t_activated.ring, t_old.token, "payload", 149, 0) to be yes
    expect RbAuth.signature_valid(t_activated.ring, t_old.token, "payload", 150, 0) to be no
end
test "retire_key refuses to resurrect a revoked key"
    import RbAuth
    set t_ring to RbAuth.add_key(RbAuth.new_key_ring(), "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 100).ring
    set t_signed to RbAuth.sign(t_ring, "payload", 110)
    set t_revoked to RbAuth.revoke_key(t_ring, "k1", 120)
    set t_retired to RbAuth.retire_key(t_revoked.ring, "k1", 130, 100)
    expect t_retired.ok to be no
    expect t_retired.error to be "cannot retire a revoked key"
    expect RbAuth.signature_valid(t_revoked.ring, t_signed.token, "payload", 999999, 0) to be no
end
test "zero-valued key overlap is rejected and now zero still expires"
    import RbAuth
    set t_ring to RbAuth.add_key(RbAuth.new_key_ring(), "k1", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", 0).ring
    set t_signed to RbAuth.sign(t_ring, "payload", 0)
    expect RbAuth.rotate_key(t_ring, "k2", "ffeeddccbbaa99887766554433221100ffeeddccbbaa99887766554433221100", 0, 0).ok to be no
    set t_rotated to RbAuth.rotate_key(t_ring, "k2", "ffeeddccbbaa99887766554433221100ffeeddccbbaa99887766554433221100", 0, 1)
    expect t_rotated.ok to be yes
    expect RbAuth.find_key(t_rotated.ring, "k1").key.expires_at to be 1
    expect RbAuth.signature_valid(t_rotated.ring, t_signed.token, "payload", 1, 0) to be no
end

// ---- review hardening: random bytes and refresh-store uniqueness ----------

test "random helpers produce raw bytes and honor requested lengths"
    import RbAuth
    import RbAuthCrypto
    expect length(RbAuthCrypto.rc_random_bytes(0)) to be 0
    expect length(RbAuthCrypto.rc_random_bytes(1)) to be 1
    expect length(RbAuthCrypto.rc_random_bytes(16)) to be 16
    expect length(RbAuthCrypto.rc_random_bytes(32)) to be 32
    set t_bytes to RbAuthCrypto.rc_random_bytes(64)
    expect length(t_bytes) to be 64
    set t_printable to 0
    for each t_byte in t_bytes
        if t_byte >= 32 then
            if t_byte <= 126 then
                set t_printable to t_printable + 1
            end
        end
    end
    expect t_printable < 64 to be yes
    set t_secret to RbAuth.random_key_secret()
    expect length(hex.decode(t_secret)) to be 32
    set t_secret_printable to 0
    for each t_byte in hex.decode(t_secret)
        if t_byte >= 32 then
            if t_byte <= 126 then
                set t_secret_printable to t_secret_printable + 1
            end
        end
    end
    expect t_secret_printable < 32 to be yes
end
test "refresh store rejects duplicate hashes that differ only by case"
    import RbAuth
    import RbAuthTokens
    set t_store to RbAuth.new_revocation_store()
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 100, 60, "case-dup").store
    set t_hash to RbAuthTokens.rt_hash("case-dup")
    set t_record to t_store.tokens[0]
    set t_duplicate to {
        hash: uppercase(t_hash),
        family: t_record.family,
        user: t_record.user,
        issued_at: t_record.issued_at,
        expires_at: t_record.expires_at,
        used_at: 0,
        revoked_at: 0,
        replaced_by: "",
        generation: t_record.generation,
        status: "active"
    }
    set t_dup_store to {version: 1, tokens: [t_record, t_duplicate]}
    expect RbAuth.validate_refresh_store(t_dup_store).ok to be no
    expect RbAuthTokens.rt_from_json(json.stringify(t_dup_store)).ok to be no
end
test "zero-valued refresh ttl is rejected and now zero still expires"
    import RbAuth
    set t_store to RbAuth.new_revocation_store()
    expect RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 0, 0, "zero-ttl").ok to be no
    set t_issued to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 0, 1, "one-ttl")
    expect t_issued.ok to be yes
    expect t_issued.record.expires_at to be 1
    expect RbAuth.refresh_token_valid(t_issued.store, "one-ttl", 0) to be yes
    expect RbAuth.refresh_token_valid(t_issued.store, "one-ttl", 1) to be no
    expect RbAuth.rotate_refresh_token_with_value(t_issued.store, "one-ttl", 0, 0, "next").ok to be no
end
test "retiring keys without a bounded expiry are rejected"
    import RbAuth
    import RbAuthKeys
    set t_secret to "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff"
    set t_retiring to {version: 1, active: "", keys: [{id: "k1", secret: t_secret, status: "retiring", created_at: 100, activated_at: 100, expires_at: 0, rotated_from: ""}]}
    expect RbAuthKeys.rk_from_json(json.stringify(t_retiring)).ok to be no
end

// ---- production hardening: key audit and family summaries -----------------

test "key fingerprints are stable non-reversible audit identifiers"
    import RbAuth
    import RbAuthKeys
    set t_secret to "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff"
    set t_other to "ffeeddccbbaa99887766554433221100ffeeddccbbaa99887766554433221100"
    expect RbAuth.key_fingerprint(t_secret) to be "4773d12e2371bb93"
    expect RbAuth.key_fingerprint(uppercase(t_secret)) to be "4773d12e2371bb93"
    expect RbAuth.key_fingerprint(t_secret) is not RbAuth.key_fingerprint(t_other) to be yes
    expect length(RbAuth.key_fingerprint(t_secret)) to be 16
    expect RbAuth.key_fingerprint("zz") to be ""
    expect RbAuth.key_fingerprint("00112233") to be ""
    expect RbAuthKeys.rk_fingerprint(t_secret) to be "4773d12e2371bb93"
end
test "redacted key rings expose fingerprints but never raw secrets"
    import RbAuth
    import RbAuthKeys
    set t_secret to "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff"
    set t_ring to RbAuth.add_key(RbAuth.new_key_ring(), "k1", t_secret, 100).ring
    set t_ring to RbAuth.rotate_random_key(t_ring, "k2", 120, 30).ring
    set t_view to RbAuth.redacted_key_ring(t_ring)
    expect t_view.version to be 1
    expect t_view.active to be "k2"
    expect length(t_view.keys) to be 2
    expect t_view.keys[0].fingerprint to be RbAuth.key_fingerprint(t_secret)
    expect length(t_view.keys[0].fingerprint) to be 16
    expect length(t_view.keys[1].fingerprint) to be 16
    set t_text to json.stringify(t_view)
    expect contains(t_text, t_secret) to be no
    expect contains(t_text, t_ring.keys[1].secret) to be no
    expect RbAuth.key_ring_has_fingerprint(t_ring, t_view.keys[0].fingerprint) to be yes
    expect RbAuth.key_ring_has_fingerprint(t_ring, "0000000000000000") to be no
    expect RbAuth.key_ring_has_fingerprint(t_ring, "") to be no
    expect RbAuth.validate_key_ring(t_ring).ok to be yes
end
test "refresh family summaries count lifecycle states without token material"
    import RbAuth
    import RbAuthTokens
    set t_store to RbAuth.new_revocation_store()
    expect RbAuth.refresh_token_count(t_store) to be 0
    set t_store to RbAuth.issue_refresh_token_with_value(t_store, "fam1", "alice", 100, 60, "sum-1").store
    set t_rotated to RbAuth.rotate_refresh_token_with_value(t_store, "sum-1", 110, 60, "sum-2")
    set t_store to t_rotated.store
    expect RbAuth.refresh_token_count(t_store) to be 2
    set t_summary to RbAuth.refresh_family_summary(t_store, "fam1")
    expect t_summary.ok to be yes
    expect t_summary.family to be "fam1"
    expect t_summary.total to be 2
    expect t_summary.active to be 1
    expect t_summary.used to be 1
    expect t_summary.revoked to be 0
    expect t_summary.latest_generation to be 2
    expect contains(json.stringify(t_summary), RbAuthTokens.rt_hash("sum-1")) to be no
    set t_revoked to RbAuth.revoke_token_family(t_store, "fam1", 120)
    set t_after to RbAuth.refresh_family_summary(t_revoked.store, "fam1")
    expect t_after.revoked to be 2
    expect t_after.active to be 0
    expect t_after.used to be 0
    expect RbAuth.refresh_family_summary(t_store, "missing").ok to be no
    expect RbAuth.refresh_family_summary(t_store, "").ok to be no
    expect RbAuthTokens.rt_family_summary(t_store, 123).ok to be no
end
