// Test-only deterministic repository fixture factory.
//
// Production init_repo always enforces MIN_PRODUCTION_ITERATIONS and has no
// weak-KDF escape. Tests that exercise functional behavior with fast,
// low-iteration repositories use this isolated fixture builder instead, which
// calls AppRestic.derive_key_test directly and is not part of src/.
module AppResticTestFixture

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
        if ir_iterations < 2 or ir_iterations > 100000 then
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
        set ir_kek to AppRestic.derive_key_test(ir_password, ir_salt, ir_iterations)
        if ir_kek is "" then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Fixture key derivation failed."}
        end
        set ir_key_sealed to AppRestic.seal(ir_kek, ir_master)
        set ir_check_sealed to AppRestic.seal(ir_kek, "app-restic:check:v1")
        if AppRestic.valid_sealed_token(ir_key_sealed) is no or AppRestic.valid_sealed_token(ir_check_sealed) is no then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Fixture sealed token generation failed."}
        end
        set ir_config to {version: 1, repo_id: AppRestic.slice_hex(hash.sha256("app-restic:repo:" + ir_salt + ":" + ir_master), 0, 32), key_id: AppRestic.slice_hex(hash.sha256("app-restic:key:" + ir_master), 0, 32), salt: ir_salt, iterations: ir_iterations, key: ir_key_sealed, check: ir_check_sealed, chunker: ir_chunker, created: ir_created}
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

    export all
end
