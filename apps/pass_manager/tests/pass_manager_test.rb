// Byte helpers: XOR, slicing, and equality.
test "xor byte matches bitwise exclusive or"
    import PassManager
    expect PassManager.xor_byte(0, 0) to be 0
    expect PassManager.xor_byte(0, 255) to be 255
    expect PassManager.xor_byte(255, 255) to be 0
    expect PassManager.xor_byte(170, 85) to be 255
    expect PassManager.xor_byte(240, 15) to be 255
    expect PassManager.xor_byte(1, 3) to be 2
end
test "xor bytes works over a list"
    import PassManager
    expect PassManager.xor_bytes([0, 255, 170], [255, 255, 85]) to be [255, 0, 255]
    expect PassManager.xor_bytes([], []) to be []
end
test "byte slice keeps the requested window"
    import PassManager
    expect PassManager.byte_slice([0, 1, 2, 3, 4], 1, 3) to be [1, 2, 3]
    expect PassManager.byte_slice([0, 1, 2], 3, 0) to be []
end
test "equal bytes compares length and content"
    import PassManager
    expect PassManager.equal_bytes([1, 2, 3], [1, 2, 3]) to be yes
    expect PassManager.equal_bytes([1, 2, 3], [1, 2]) to be no
    expect PassManager.equal_bytes([1, 2, 3], [1, 2, 4]) to be no
end
// HMAC-SHA256 is checked against published RFC 4231 vectors.
test "hmac matches rfc 4231 test case 1"
    import PassManager
    set t_key to []
    set t_i to 0
    while t_i < 20
        append("t_key", 11)
        set t_i to t_i + 1
    end
    expect PassManager.hmac_hex(t_key, bytes.from_text("Hi There")) to be "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"
end
test "hmac matches rfc 4231 test case 2"
    import PassManager
    expect PassManager.hmac_text("Jefe", "what do ya want for nothing?") to be "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
end
test "hmac matches rfc 4231 test case 3"
    import PassManager
    set t_key to []
    set t_data to []
    set t_i to 0
    while t_i < 20
        append("t_key", 170)
        set t_i to t_i + 1
    end
    set t_i to 0
    while t_i < 50
        append("t_data", 221)
        set t_i to t_i + 1
    end
    expect PassManager.hmac_hex(t_key, t_data) to be "773ea91e36800e46854db8ebd09181a72959098b3ef8c122d9635514ced565fe"
end
test "hmac hashes keys longer than its block"
    import PassManager
    set t_key to []
    set t_i to 0
    while t_i < 131
        append("t_key", 170)
        set t_i to t_i + 1
    end
    expect PassManager.hmac_hex(t_key, bytes.from_text("Test Using Larger Than Block-Size Key - Hash Key First")) to be "60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54"
end
// Key derivation is deterministic and sensitive to password, salt, and rounds.
test "derive key is deterministic"
    import PassManager
    set t_salt to "00112233445566778899aabbccddeeff"
    set t_a to PassManager.derive_key("master", t_salt, 1)
    set t_b to PassManager.derive_key("master", t_salt, 1)
    set t_c to PassManager.derive_key("master", t_salt, 2)
    set t_d to PassManager.derive_key("other", t_salt, 1)
    set t_e to PassManager.derive_key("master", "ffeeddccbbaa99887766554433221100", 1)
    expect t_a to be t_b
    expect length(t_a) to be 64
    expect t_a is not t_c to be yes
    expect t_a is not t_d to be yes
    expect t_a is not t_e to be yes
end
// Authenticated cipher round trips and rejects tampering.
test "sealed text opens with the same key"
    import PassManager
    set t_key to PassManager.derive_key("master", "00112233445566778899aabbccddeeff", 2)
    set t_nonce to "00112233445566778899aabbccddeeff"
    set t_token to PassManager.seal_with_nonce(t_key, "hello vault", t_nonce)
    expect t_token is not "hello vault" to be yes
    expect PassManager.verify_token(t_key, t_token) to be yes
    set t_opened to PassManager.open(t_key, t_token)
    expect t_opened.ok to be yes
    expect t_opened.value to be "hello vault"
end
test "sealed text rejects a wrong key and tampering"
    import PassManager
    set t_key to PassManager.derive_key("master", "00112233445566778899aabbccddeeff", 2)
    set t_other to PassManager.derive_key("other", "00112233445566778899aabbccddeeff", 2)
    set t_token to PassManager.seal_with_nonce(t_key, "hello vault", "10112233445566778899aabbccddeeff")
    expect PassManager.open(t_other, t_token).ok to be no
    expect PassManager.open(t_key, t_token + "AAAA").ok to be no
    expect PassManager.open(t_key, "AAAA").ok to be no
    expect PassManager.verify_token(t_key, t_token + "AAAA") to be no
end
// Vault creation, password checks, and entry lifecycle.
test "new vault accepts only its master password"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    expect t_vault.version to be 1
    expect length(t_vault.salt) to be 32
    expect t_vault.entries to be []
    expect PassManager.check_vault(t_vault, "master").ok to be yes
    expect PassManager.check_vault(t_vault, "wrong").ok to be no
end
test "default vault uses a fresh salt"
    import PassManager
    set t_vault to PassManager.new_vault("master")
    expect length(t_vault.salt) to be 32
    expect PassManager.check_vault(t_vault, "master").ok to be yes
end
test "vault adds and reads an entry"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_added to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: "work"})
    expect t_added.ok to be yes
    expect length(t_added.vault.entries) to be 1
    set t_got to PassManager.vault_get(t_added.vault, "master", "github")
    expect t_got.ok to be yes
    expect t_got.entry.name to be "github"
    expect t_got.entry.username to be "alice"
    expect t_got.entry.password to be "s3cret"
    expect t_got.entry.notes to be "work"
end
test "vault rejects duplicate and missing entries"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: ""}).vault
    set t_duplicate to PassManager.vault_add(t_vault, "master", {name: "github", username: "bob", password: "other", notes: ""})
    expect t_duplicate.ok to be no
    expect t_duplicate.error to be "entry already exists: github"
    set t_missing to PassManager.vault_get(t_vault, "master", "nowhere")
    expect t_missing.ok to be no
    expect t_missing.error to be "entry not found: nowhere"
end
test "vault lists entries in name order"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "zeta", username: "z", password: "z", notes: ""}).vault
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "alpha", username: "a", password: "a", notes: ""}).vault
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "github", username: "g", password: "g", notes: ""}).vault
    set t_list to PassManager.vault_list(t_vault, "master")
    expect t_list.ok to be yes
    expect length(t_list.entries) to be 3
    expect t_list.entries[0].name to be "alpha"
    expect t_list.entries[1].name to be "github"
    expect t_list.entries[2].name to be "zeta"
    expect PassManager.vault_has(t_vault, "alpha") to be yes
    expect PassManager.vault_has(t_vault, "missing") to be no
end
test "vault removes an entry"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: ""}).vault
    set t_removed to PassManager.vault_remove(t_vault, "master", "github")
    expect t_removed.ok to be yes
    expect length(t_removed.vault.entries) to be 0
    expect PassManager.vault_get(t_removed.vault, "master", "github").ok to be no
    expect PassManager.vault_remove(t_removed.vault, "master", "github").ok to be no
end
test "vault changes its master password"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: ""}).vault
    set t_changed to PassManager.vault_change_password(t_vault, "master", "newpass")
    expect t_changed.ok to be yes
    expect PassManager.check_vault(t_changed.vault, "newpass").ok to be yes
    expect PassManager.check_vault(t_changed.vault, "master").ok to be no
    expect PassManager.vault_get(t_changed.vault, "newpass", "github").entry.password to be "s3cret"
    expect PassManager.vault_get(t_changed.vault, "master", "github").ok to be no
    expect PassManager.vault_change_password(t_vault, "wrong", "newpass").ok to be no
end
test "vault detects a corrupted check token"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_bad to {version: t_vault.version, salt: t_vault.salt, iterations: t_vault.iterations, check: "AAAA", entries: t_vault.entries}
    expect PassManager.check_vault(t_bad, "master").ok to be no
end
// File integration: save, load, and missing-file reporting.
test "vault saves and loads through a file"
    import PassManager
    set t_tmp to ".pm_" + text.replace(uuid.generate(), "-", "") + "_"
    set t_path to "/tmp/" + t_tmp + "pass_manager_test_vault.json"
    if files.exists(t_path) is yes then
        files.delete(t_path)
    end
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_vault to PassManager.vault_add(t_vault, "master", {name: "github", username: "alice", password: "s3cret", notes: "work"}).vault
    set t_saved to PassManager.save_vault(t_vault, t_path)
    expect t_saved.ok to be yes
    expect files.exists(t_path) to be yes
    set t_loaded to PassManager.load_vault(t_path)
    expect t_loaded.ok to be yes
    set t_got to PassManager.vault_get(t_loaded.vault, "master", "github")
    expect t_got.ok to be yes
    expect t_got.entry.username to be "alice"
    expect t_got.entry.notes to be "work"
    files.delete(t_path)
    expect PassManager.load_vault(t_path).ok to be no
end
// Password generator: deterministic, bounded, and class-aware.
test "password generation is deterministic for a seed"
    import PassManager
    set t_first to PassManager.generate_password(32, 12345)
    set t_second to PassManager.generate_password(32, 12345)
    set t_other to PassManager.generate_password(32, 999)
    expect t_first.ok to be yes
    expect length(t_first.password) to be 32
    expect t_second.password to be t_first.password
    expect t_second.state to be t_first.state
    expect t_other.password is not t_first.password to be yes
end
test "password generation honours length bounds"
    import PassManager
    expect PassManager.generate_password(0, 1).ok to be no
    expect PassManager.generate_password(-1, 1).ok to be no
    set t_lengths to [1, 4, 8, 16, 64]
    for each t_length in t_lengths
        set t_result to PassManager.generate_password(t_length, 7)
        expect t_result.ok to be yes
        expect length(t_result.password) to be t_length
    end
end
test "password generation includes every enabled class"
    import PassManager
    set t_password to PassManager.generate_password(64, 2024).password
    set t_chars to PassManager.text_chars(t_password)
    set t_lower to no
    set t_upper to no
    set t_digit to no
    set t_symbol to no
    set t_i to 0
    while t_i < length(t_chars)
        set t_ch to t_chars[t_i]
        if contains("abcdefghijklmnopqrstuvwxyz", t_ch) then
            set t_lower to yes
        end
        if contains("ABCDEFGHIJKLMNOPQRSTUVWXYZ", t_ch) then
            set t_upper to yes
        end
        if contains("0123456789", t_ch) then
            set t_digit to yes
        end
        if contains("!@#$%^&*()-_=+[]{};:,.<>?", t_ch) then
            set t_symbol to yes
        end
        set t_i to t_i + 1
    end
    expect t_lower to be yes
    expect t_upper to be yes
    expect t_digit to be yes
    expect t_symbol to be yes
    set t_short to PassManager.generate_password(4, 77)
    expect length(t_short.password) to be 4
end
test "password generation respects disabled classes"
    import PassManager
    set t_options to {lowercase: no, uppercase: no, digits: yes, symbols: no}
    set t_result to PassManager.generate_password_with_options(16, t_options, 5)
    expect t_result.ok to be yes
    set t_chars to PassManager.text_chars(t_result.password)
    set t_i to 0
    while t_i < length(t_chars)
        expect contains("0123456789", t_chars[t_i]) to be yes
        set t_i to t_i + 1
    end
    set t_none to {lowercase: no, uppercase: no, digits: no, symbols: no}
    expect PassManager.generate_password_with_options(8, t_none, 1).ok to be no
end

test "password generation separates seeds that used to collide"
    import PassManager
    set t_seeds to [0, 1, 2147483647, 2147483648, 4294967296, 4294967297]
    set t_seen to []
    for each t_seed in t_seeds
        set t_result to PassManager.generate_password(32, t_seed)
        expect t_result.ok to be yes
        expect t_result.password is in t_seen to be no
        set t_seen to push(t_seen, t_result.password)
    end
    set t_text_seed to PassManager.generate_password(32, "123")
    set t_number_seed to PassManager.generate_password(32, 123)
    expect t_text_seed.password is not t_number_seed.password to be yes
end
test "password generation enforces the maximum length"
    import PassManager
    set t_max to PassManager.generate_password(4096, 11)
    expect t_max.ok to be yes
    expect length(t_max.password) to be 4096
    expect PassManager.generate_password(4097, 11).ok to be no
end
test "sealed tokens and nonces are never reused"
    import PassManager
    set t_key to PassManager.derive_key("master", "00112233445566778899aabbccddeeff", 10000)
    set t_first to PassManager.seal(t_key, "same plaintext")
    set t_second to PassManager.seal(t_key, "same plaintext")
    expect t_first is not t_second to be yes
    set t_nonce_first to hex.encode(PassManager.fresh_nonce())
    set t_nonce_second to hex.encode(PassManager.fresh_nonce())
    expect length(t_nonce_first) to be 32
    expect t_nonce_first is not t_nonce_second to be yes
end
test "key derivation stops above the iteration safety bound"
    import PassManager
    expect length(PassManager.derive_key("master", "00112233445566778899aabbccddeeff", 4096)) to be 64
    expect length(PassManager.derive_key("master", "00112233445566778899aabbccddeeff", 20000)) to be 64
    expect PassManager.derive_key("master", "00112233445566778899aabbccddeeff", 20001) to be ""
end
test "password changes use a fresh salt and migrate weak KDF rounds"
    import PassManager
    set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 10000)
    set t_changed to PassManager.vault_change_password(t_vault, "master", "other")
    expect t_changed.ok to be yes
    expect t_changed.vault.salt is not t_vault.salt to be yes
    expect t_changed.vault.iterations to be 10000
    expect t_changed.vault.kdf to be "pbkdf2-hmac-sha256"
    expect PassManager.check_vault(t_changed.vault, "other").ok to be yes
    expect PassManager.check_vault(t_changed.vault, "master").ok to be no
end
