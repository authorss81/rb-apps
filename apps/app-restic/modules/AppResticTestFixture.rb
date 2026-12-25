// Test-only deterministic repository fixture factory.
//
// Production repository APIs (init_repo, open_repo, derive_key) enforce the
// production iteration floor and have no weak-KDF escape. Only the explicit
// AppRestic.derive_key_test helper is test-facing and never accepted by
// production config creation or opening. Tests that exercise functional
// behavior with fast, low-iteration repositories use this isolated fixture
// builder instead.
module AppResticTestFixture

    // Deterministic low-iteration PBKDF2-HMAC-SHA256 fixture-only KDF.
    // Production repository APIs expose no weak-KDF path; the explicit
    // test helper accepts only test-floor rounds and is never used by init/open.
    to derive_key_test(dk_password, dk_salt_hex, dk_iterations)
        if not is_text(dk_password) then
            give back ""
        end
        if trim(dk_password) is "" then
            give back ""
        end
        if AppRestic.valid_salt_hex(dk_salt_hex) is no then
            give back ""
        end
        set dk_password_bytes to []
        try
            set dk_password_bytes to bytes.from_text(dk_password)
        catch dk_password_error
            give back ""
        end
        if AppRestic.valid_byte_list(dk_password_bytes) is no or length(dk_password_bytes) is 0 then
            give back ""
        end
        if AppRestic.finite_integer(dk_iterations) is no then
            give back ""
        end
        set dk_rounds to dk_iterations
        if dk_rounds < 2 or dk_rounds > AppRestic.max_iterations() then
            give back ""
        end
        set dk_pads to AppRestic.hmac_pads(dk_password_bytes)
        if is_record(dk_pads) is no or dk_pads.ok is not yes then
            give back ""
        end
        set dk_block to chain(hex.decode(dk_salt_hex), [0, 0, 0, 1])
        set dk_u to AppRestic.hmac_bytes_with_pads_unchecked(dk_pads, dk_block)
        if length(dk_u) is not 32 then
            give back ""
        end
        set dk_result to dk_u
        set dk_i to 1
        while dk_i < dk_rounds
            set dk_u to AppRestic.hmac_bytes_with_pads_unchecked(dk_pads, dk_u)
            if length(dk_u) is not 32 then
                give back ""
            end
            set dk_result to AppRestic.xor_bytes_result(dk_result, dk_u)
            set dk_i to dk_i + 1
        end
        give back hex.encode(dk_result)
    end

    // Test-only wrapper around the legacy unbound byte-token decoder so tests
    // can inspect malformed/tampered tokens without exporting production
    // low-level crypto primitives from AppRestic.
    to open_bytes(ob_master_hex, ob_token)
        set ob_raw to []
        if AppRestic.valid_master_hex(ob_master_hex) is no then
            give back {ok: no, value: [], error: "master key is malformed"}
        end
        if not is_text(ob_token) then
            give back {ok: no, value: [], error: "token is not valid base64"}
        end
        if length(ob_token) > 5592472 then
            give back {ok: no, value: [], error: "token exceeds the maximum supported size"}
        end
        try
            set ob_raw to base64.decode(ob_token)
        catch ob_decode_error
            give back {ok: no, value: [], error: "token is not valid base64"}
        end
        if AppRestic.valid_byte_list(ob_raw) is no or base64.encode(ob_raw) is not ob_token then
            give back {ok: no, value: [], error: "token is not valid base64"}
        end
        if length(ob_raw) > 4194352 then
            give back {ok: no, value: [], error: "token exceeds the maximum supported size"}
        end
        if length(ob_raw) < 48 then
            give back {ok: no, value: [], error: "token is too short"}
        end
        set ob_nonce to AppRestic.byte_slice(ob_raw, 0, 16)
        if AppRestic.temp_zero_nonce_check(ob_nonce) is yes then
            give back {ok: no, value: [], error: "nonce is malformed"}
        end
        set ob_ciphertext to AppRestic.byte_slice(ob_raw, 16, length(ob_raw) - 48)
        set ob_tag to AppRestic.byte_slice(ob_raw, length(ob_raw) - 32, 32)
        set ob_mac_key to hex.decode(AppRestic.subkey_text(ob_master_hex, "mac"))
        set ob_expected to AppRestic.auth_tag(ob_mac_key, ob_nonce, ob_ciphertext)
        if AppRestic.equal_bytes_fixed(ob_tag, ob_expected, 32) is no then
            give back {ok: no, value: [], error: "authentication failed"}
        end
        set ob_enc_key to hex.decode(AppRestic.subkey_text(ob_master_hex, "enc"))
        give back {ok: yes, value: AppRestic.xor_keystream(ob_enc_key, ob_nonce, ob_ciphertext), error: nothing}
    end

    // Test-only wrapper around the identity-bound text sealing primitive.
    to seal_object_with_nonce(sow_master_hex, sow_text, sow_nonce_hex, sow_identity)
        if AppRestic.valid_master_hex(sow_master_hex) is no or AppRestic.valid_nonce_hex(sow_nonce_hex) is no or not is_text(sow_text) then
            give back ""
        end
        set sow_bytes to []
        try
            set sow_bytes to bytes.from_text(sow_text)
        catch sow_bytes_error
            give back ""
        end
        give back AppRestic.seal_object_bytes_with_nonce(sow_master_hex, sow_bytes, sow_nonce_hex, sow_identity)
    end

    to init_repo(ir_store, ir_password, ir_options)
        if not is_text(ir_password) then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Password must be text."}
        end
        if trim(ir_password) is "" then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Password must not be empty or blank."}
        end
        if AppRestic.store_has(ir_store, "config") then
            give back {ok: no, repo: nothing, code: "already_exists", message: "Repository already exists."}
        end
        set ir_salt to AppRestic.option_get(ir_options, "salt", AppRestic.random_hex(32))
        if not is_text(ir_salt) or ir_salt is "" then
            give back {ok: no, repo: nothing, code: "csprng_unavailable", message: "Cannot generate repository salt from the OS CSPRNG."}
        end
        if AppRestic.valid_salt_hex(ir_salt) is no then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Salt is malformed."}
        end
        set ir_iterations_raw to AppRestic.option_get(ir_options, "iterations", 2)
        if AppRestic.finite_integer(ir_iterations_raw) is no then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Iterations must be a finite whole number."}
        end
        set ir_iterations to ir_iterations_raw
        if ir_iterations < 2 or ir_iterations > AppRestic.max_iterations() then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Fixture iterations are outside the test range."}
        end
        set ir_master to AppRestic.option_get(ir_options, "master_key", AppRestic.random_hex(64))
        if not is_text(ir_master) or ir_master is "" then
            give back {ok: no, repo: nothing, code: "csprng_unavailable", message: "Cannot generate repository master key from the OS CSPRNG."}
        end
        if AppRestic.valid_master_hex(ir_master) is no then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Master key must be a 64-character hexadecimal string."}
        end
        set ir_chunker_checked to AppRestic.normalize_chunker(AppRestic.option_get(ir_options, "chunker", AppRestic.default_chunker()))
        if ir_chunker_checked.ok is no then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: ir_chunker_checked.message}
        end
        set ir_chunker to ir_chunker_checked.chunker
        set ir_created to AppRestic.option_get(ir_options, "created", time.now().seconds)
        if AppRestic.valid_nonnegative_integer(ir_created, nothing) is no then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Created time is malformed."}
        end
        set ir_kek to AppResticTestFixture.derive_key_test(ir_password, ir_salt, ir_iterations)
        if ir_kek is "" then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Fixture key derivation failed."}
        end
        set ir_key_sealed to AppResticTestFixture.seal_object_with_nonce(ir_kek, ir_master, AppRestic.fresh_nonce(), "config:key")
        set ir_check_sealed to AppResticTestFixture.seal_object_with_nonce(ir_kek, "app-restic:check:v1", AppRestic.fresh_nonce(), "config:check")
        if AppRestic.valid_sealed_token(ir_key_sealed) is no or AppRestic.valid_sealed_token(ir_check_sealed) is no then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Fixture sealed token generation failed."}
        end
        set ir_config to {version: 1, crypto_format: AppRestic.crypto_format_version(), repo_id: AppRestic.slice_hex(hash.sha256("app-restic:repo:" + ir_salt + ":" + ir_master), 0, 32), key_id: AppRestic.slice_hex(hash.sha256("app-restic:key:" + ir_master), 0, 32), salt: ir_salt, iterations: ir_iterations, key: ir_key_sealed, check: ir_check_sealed, chunker: ir_chunker, created: ir_created}
        set ir_config.mac to AppRestic.config_mac(ir_config, ir_master)
        set ir_index to AppRestic.index_with_mac(AppRestic.empty_index(), ir_master)
        set ir_snapshots to AppRestic.snapshots_with_mac([], ir_master)
        set ir_base_id to AppRestic.new_repo_base_token()
        if not is_text(ir_base_id) or ir_base_id is "" then
            give back {ok: no, repo: nothing, code: "csprng_unavailable", message: "Fixture repository base token unavailable."}
        end
        set ir_remote_ok to yes
        set ir_remote_msg to ""
        set ir_config_written to AppRestic.store_put_exclusive(ir_store, "config", json.stringify(ir_config))
        if AppRestic.result_locally_failed(ir_config_written) then
            if contains(ir_config_written.message, "already exists") then
                give back {ok: no, repo: nothing, code: "already_exists", message: "Repository already exists."}
            end
            give back {ok: no, repo: nothing, code: "write_failed", message: ir_config_written.message}
        end
        if ir_config_written.remote_ok is no then
            set ir_remote_ok to no
            set ir_remote_msg to ir_config_written.message
        end
        set ir_index_written to AppRestic.store_put_atomic(ir_store, "index", json.stringify(ir_index))
        if AppRestic.result_locally_failed(ir_index_written) then
            AppRestic.store_delete(ir_store, "config")
            give back {ok: no, repo: nothing, code: "write_failed", message: ir_index_written.message}
        end
        if ir_index_written.remote_ok is no then
            set ir_remote_ok to no
            set ir_remote_msg to ir_index_written.message
        end
        set ir_snapshots_written to AppRestic.store_put_atomic(ir_store, "snapshots", json.stringify(ir_snapshots))
        if AppRestic.result_locally_failed(ir_snapshots_written) then
            AppRestic.store_delete(ir_store, "index")
            AppRestic.store_delete(ir_store, "config")
            give back {ok: no, repo: nothing, code: "write_failed", message: ir_snapshots_written.message}
        end
        if ir_snapshots_written.remote_ok is no then
            set ir_remote_ok to no
            set ir_remote_msg to ir_snapshots_written.message
        end
        set ir_repo to {store: ir_store, config: ir_config, master_key: ir_master, index: ir_index, snapshots: ir_snapshots, index_base_generation: ir_index.generation, index_base_checksum: AppRestic.index_digest(ir_index), snapshots_base_checksum: AppRestic.snapshots_digest(ir_snapshots.ids), _base_id: ir_base_id}
        set ir_repo to AppRestic.register_repo_base(ir_repo, AppRestic.index_digest(ir_index), AppRestic.snapshots_digest(ir_snapshots.ids))
        if ir_remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, repo: ir_repo, remote_ok: no, degraded: yes, code: "", message: "Remote write failed; local mirror updated. " + ir_remote_msg}
        end
        give back {ok: yes, repo: ir_repo, remote_ok: yes, code: "", message: ""}
    end


    // Test-only counterpart to production AppRestic.open_repo. Only this
    // fixture namespace may derive config keys below MIN_PRODUCTION_ITERATIONS;
    // production open_repo rejects any weak-iteration repository config.
    to open_repo_test(ort_store, ort_password)
        set ort_read to AppRestic.store_get_capped(ort_store, "config", 16384)
        if ort_read.ok is no then
            give back {ok: no, repo: nothing, code: "config_unreadable", message: ort_read.message}
        end
        if ort_read.found is no then
            give back {ok: no, repo: nothing, code: "repo_missing", message: "Repository not found. Run init first."}
        end
        if ort_read.oversized is yes or length(bytes.from_text(ort_read.text)) > 16384 then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository config exceeds the maximum supported size."}
        end
        set ort_config to nothing
        try
            set ort_config to json.parse(ort_read.text)
        catch ort_parse_error
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository config is not valid JSON."}
        end
        if not is_record(ort_config) then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository config is malformed."}
        end
        if ort_config.version is not 1 then
            give back {ok: no, repo: nothing, code: "repo_version", message: "Unsupported repository version."}
        end
        if ort_config.crypto_format is not AppRestic.crypto_format_version() then
            give back {ok: no, repo: nothing, code: "repo_version", message: "Unsupported repository crypto format or mismatched (version, crypto_format) pair."}
        end
        if AppRestic.valid_salt_hex(ort_config.salt) is no then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository salt is malformed."}
        end
        if AppRestic.finite_integer(ort_config.iterations) is no or ort_config.iterations < 2 or ort_config.iterations > AppRestic.max_iterations() then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository iterations are outside the fixture-supported range."}
        end
        if AppRestic.valid_sealed_token(ort_config.key) is no or AppRestic.valid_sealed_token(ort_config.check) is no then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository key material is malformed."}
        end
        if AppRestic.is_hex_text(ort_config.key_id, 32) is no then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository key id is missing or malformed."}
        end
        if AppRestic.is_hex_text(ort_config.mac, 64) is no then
            give back {ok: no, repo: nothing, code: "config_tampered", message: "Repository config authentication code is malformed."}
        end
        if ort_config.repo_id is not nothing and ort_config.repo_id is not "" and AppRestic.is_hex_text(ort_config.repo_id, 32) is no then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository id is malformed."}
        end
        set ort_kek to AppResticTestFixture.derive_key_test(ort_password, ort_config.salt, ort_config.iterations)
        if ort_kek is "" then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository key derivation parameters are invalid."}
        end
        set ort_opened to AppRestic.open_object(ort_kek, ort_config.key, "config:key")
        if ort_opened.ok is no then
            give back {ok: no, repo: nothing, code: "password_mismatch", message: "Wrong password or corrupted repository."}
        end
        set ort_check to AppRestic.open_object(ort_kek, ort_config.check, "config:check")
        if ort_check.ok is no or ort_check.value is not "app-restic:check:v1" then
            give back {ok: no, repo: nothing, code: "key_mismatch", message: "Repository key check failed (key mismatch or tampering)."}
        end
        if AppRestic.valid_master_hex(ort_opened.value) is no then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository master key is malformed."}
        end
        set ort_actual_key_id to AppRestic.slice_hex(hash.sha256("app-restic:key:" + ort_opened.value), 0, 32)
        if AppRestic.secure_text_equal_fixed(ort_actual_key_id, ort_config.key_id, 32) is no then
            give back {ok: no, repo: nothing, code: "key_mismatch", message: "Repository master key does not match config key id (key mismatch)."}
        end
        if AppRestic.secure_text_equal_fixed(ort_config.mac, AppRestic.config_mac(ort_config, ort_opened.value), 64) is no then
            give back {ok: no, repo: nothing, code: "config_tampered", message: "Repository config authentication code does not match its contents."}
        end
        set ort_chunker_checked to AppRestic.normalize_chunker(ort_config.chunker)
        if ort_chunker_checked.ok is no then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: ort_chunker_checked.message}
        end
        if AppRestic.chunker_pack_invariant_ok(ort_chunker_checked.chunker) is no then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository chunker maximum cannot fit in a pack."}
        end
        set ort_config.chunker to ort_chunker_checked.chunker
        set ort_loaded_index to AppRestic.load_index({store: ort_store, config: ort_config, master_key: ort_opened.value, index: AppRestic.empty_index(), snapshots: AppRestic.empty_snapshots()})
        if ort_loaded_index.ok is no then
            give back {ok: no, repo: nothing, code: ort_loaded_index.code, message: ort_loaded_index.message}
        end
        set ort_loaded_snapshots to AppRestic.load_snapshots({store: ort_store, config: ort_config, master_key: ort_opened.value, index: ort_loaded_index.index, snapshots: AppRestic.empty_snapshots()})
        if ort_loaded_snapshots.ok is no then
            give back {ok: no, repo: nothing, code: ort_loaded_snapshots.code, message: ort_loaded_snapshots.message}
        end
        set ort_base_id to AppRestic.new_repo_base_token()
        if not is_text(ort_base_id) or ort_base_id is "" then
            give back {ok: no, repo: nothing, code: "csprng_unavailable", message: "Cannot generate repository handle token from the OS CSPRNG."}
        end
        set ort_repo to {store: ort_store, config: ort_config, master_key: ort_opened.value, index: ort_loaded_index.index, snapshots: ort_loaded_snapshots.snapshots, index_base_generation: AppRestic.index_generation(ort_loaded_index.index), index_base_checksum: AppRestic.index_digest(ort_loaded_index.index), snapshots_base_checksum: AppRestic.snapshots_digest(ort_loaded_snapshots.snapshots.ids), _base_id: ort_base_id}
        set ort_repo to AppRestic.register_repo_base(ort_repo, AppRestic.index_digest(ort_loaded_index.index), AppRestic.snapshots_digest(ort_loaded_snapshots.snapshots.ids))
        give back {ok: yes, repo: ort_repo, code: "", message: ""}
    end




    export all
end
