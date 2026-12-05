// app-restic tests: cryptographic primitives, content-defined chunking,
// repository lifecycle, deduplication, snapshots, restore, integrity checks,
// pruning, diffing, remote mirrors and the CLI.
test "hmac matches published rfc 4231 vectors"
    import AppRestic
    set t_key to []
    set t_i to 0
    while t_i < 20
        append("t_key", 11)
        set t_i to t_i + 1
    end
    expect AppRestic.hmac_hex(t_key, bytes.from_text("Hi There")) to be "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"
    expect AppRestic.hmac_hex(bytes.from_text("Jefe"), bytes.from_text("what do ya want for nothing?")) to be "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
end

test "byte helpers xor slice and compare"
    import AppRestic
    expect AppRestic.xor_byte(0, 255) to be 255
    expect AppRestic.xor_byte(170, 85) to be 255
    expect AppRestic.byte_slice([0, 1, 2, 3, 4], 1, 3) to be [1, 2, 3]
    expect AppRestic.byte_slice([0, 1], 5, 2) to be []
    expect AppRestic.equal_bytes([1, 2, 3], [1, 2, 3]) to be yes
    expect AppRestic.equal_bytes([1, 2, 3], [1, 2]) to be no
end

test "key derivation is deterministic and password salt and rounds matter"
    import AppRestic
    set t_salt to "00112233445566778899aabbccddeeff"
    set t_a to AppRestic.derive_key("master", t_salt, 1)
    set t_b to AppRestic.derive_key("master", t_salt, 1)
    set t_c to AppRestic.derive_key("master", t_salt, 2)
    set t_d to AppRestic.derive_key("other", t_salt, 1)
    set t_e to AppRestic.derive_key("master", "ffeeddccbbaa99887766554433221100", 1)
    expect length(t_a) to be 64
    expect t_a to be t_b
    expect t_a is not t_c to be yes
    expect t_a is not t_d to be yes
    expect t_a is not t_e to be yes
end

test "authenticated encryption round trips and rejects tampering"
    import AppRestic
    set t_key to "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff"
    set t_nonce to "00112233445566778899aabbccddeeff"
    set t_token to AppRestic.seal_with_nonce(t_key, "secret payload", t_nonce)
    expect t_token is not "secret payload" to be yes
    set t_opened to AppRestic.open(t_key, t_token)
    expect t_opened.ok to be yes
    expect t_opened.value to be "secret payload"
    set t_other to "ffeeddccbbaa99887766554433221100ffeeddccbbaa99887766554433221100"
    expect AppRestic.open(t_other, t_token).ok to be no
    expect AppRestic.open(t_key, t_token + "AAAA").ok to be no
    expect AppRestic.open(t_key, "AAAA").ok to be no
    expect AppRestic.open(t_key, "not base64!!").ok to be no
    expect AppRestic.seal(t_key, "same text") to be AppRestic.seal(t_key, "same text")
end

test "content-defined chunking is deterministic and respects bounds"
    import AppRestic
    expect AppRestic.chunk_bytes([], 16, 64, 16) to be []
    set t_text to ""
    set t_i to 0
    while t_i < 120
        set t_text to t_text + "row " + to_text(t_i) + " abcdefghijklmnop\n"
        set t_i to t_i + 1
    end
    set t_bytes to bytes.from_text(t_text)
    set t_chunks to AppRestic.chunk_bytes(t_bytes, 64, 256, 64)
    expect length(t_chunks) > 1 to be yes
    set t_joined to []
    set t_total to 0
    for each t_chunk in t_chunks
        expect t_chunk.size <= 256 to be yes
        expect t_chunk.size > 0 to be yes
        expect t_chunk.id to be hash_sha256(t_chunk.data)
        expect length(t_chunk.data) to be t_chunk.size
        set t_joined to chain(t_joined, t_chunk.data)
        set t_total to t_total + t_chunk.size
    end
    expect t_total to be length(t_bytes)
    expect t_joined to be t_bytes
    set t_again to AppRestic.chunk_bytes(t_bytes, 64, 256, 64)
    expect length(t_again) to be length(t_chunks)
    expect t_again[0].id to be t_chunks[0].id
    expect t_again[length(t_again) - 1].id to be t_chunks[length(t_chunks) - 1].id
end

test "chunking finds identical chunks in different files"
    import AppRestic
    set t_block to ""
    set t_i to 0
    while t_i < 40
        set t_block to t_block + "the quick brown fox " + to_text(t_i) + "\n"
        set t_i to t_i + 1
    end
    set t_one to AppRestic.chunk_text("header one\n" + t_block + "tail one\n", 32, 128, 32)
    set t_two to AppRestic.chunk_text("header two\n" + t_block + "tail two\n", 32, 128, 32)
    set t_shared to 0
    for each t_chunk in t_one
        for each t_other in t_two
            if t_chunk.id is t_other.id then
                set t_shared to t_shared + 1
            end
        end
    end
    expect t_shared > 0 to be yes
end

test "init writes config index and snapshot list and rejects a second init"
    import AppRestic
    set t_store to AppRestic.store_open("tests/restic_unit_init").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_init to AppRestic.init_repo(t_store, "master", t_options)
    expect t_init.ok to be yes
    expect t_init.repo.config.version to be 1
    expect length(t_init.repo.config.repo_id) to be 32
    expect t_init.repo.config.iterations to be 2
    expect t_init.repo.config.chunker.min to be 512
    expect AppRestic.store_has(t_store, "config") to be yes
    expect AppRestic.store_has(t_store, "index") to be yes
    expect AppRestic.store_has(t_store, "snapshots") to be yes
    set t_again to AppRestic.init_repo(t_store, "master", t_options)
    expect t_again.ok to be no
    expect contains(t_again.message, "already exists") to be yes
    expect AppRestic.open_repo(t_store, "master").ok to be yes
    expect AppRestic.open_repo(t_store, "wrong").ok to be no
    set t_removed to AppRestic.remove_repo(t_store)
    expect t_removed.ok to be yes
    expect AppRestic.store_has(t_store, "config") to be no
end

test "backup is deduplicated across repeated and shifted content"
    import AppRestic
    set t_store to AppRestic.store_open("tests/restic_unit_dedup").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppRestic.init_repo(t_store, "master", t_options).repo
    set t_text to ""
    set t_i to 0
    while t_i < 160
        set t_text to t_text + "line " + to_text(t_i) + " abcdefghijklmnopqrstuvwxyz\n"
        set t_i to t_i + 1
    end
    files.write("tests/restic_unit_dedup_a.txt", t_text)
    set t_first to AppRestic.backup(t_repo, ["tests/restic_unit_dedup_a.txt"], {time: 2000, host: "test", min: 64, max: 256, divisor: 64})
    expect t_first.ok to be yes
    expect t_first.summary.files to be 1
    expect t_first.summary.new_chunks > 0 to be yes
    set t_first_chunks to length(t_first.repo.index.chunks)
    set t_second to AppRestic.backup(t_first.repo, ["tests/restic_unit_dedup_a.txt"], {time: 2001, host: "test", min: 64, max: 256, divisor: 64})
    expect t_second.ok to be yes
    expect t_second.summary.new_chunks to be 0
    expect length(t_second.repo.index.chunks) to be t_first_chunks
    expect t_second.snapshot.id is not t_first.snapshot.id to be yes
    files.write("tests/restic_unit_dedup_b.txt", "new prefix\n" + t_text)
    set t_third to AppRestic.backup(t_second.repo, ["tests/restic_unit_dedup_b.txt"], {time: 2002, host: "test", min: 64, max: 256, divisor: 64})
    expect t_third.ok to be yes
    expect t_third.summary.new_chunks > 0 to be yes
    expect t_third.summary.new_chunks < length(t_third.repo.index.chunks) to be yes
    set t_listed to AppRestic.list_snapshots(t_third.repo)
    expect t_listed.ok to be yes
    expect length(t_listed.snapshots) to be 3
    expect t_listed.snapshots[0].time to be 2000
    expect t_listed.snapshots[2].time to be 2002
    AppRestic.remove_repo(t_store)
    files.delete("tests/restic_unit_dedup_a.txt")
    files.delete("tests/restic_unit_dedup_b.txt")
end

test "backup stores encrypted chunks and hides names in snapshot files"
    import AppRestic
    set t_store to AppRestic.store_open("tests/restic_unit_encrypted").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppRestic.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_secret.txt", "TOP SECRET payload marker\n")
    set t_backup to AppRestic.backup(t_repo, ["tests/restic_unit_secret.txt"], {time: 3000, host: "test"})
    expect t_backup.ok to be yes
    set t_chunk to t_backup.snapshot.files[0].chunks[0]
    set t_chunk_read to AppRestic.store_get(t_store, AppRestic.chunk_key(t_chunk.id))
    expect t_chunk_read.found to be yes
    expect contains(t_chunk_read.text, "TOP SECRET") to be no
    set t_snapshot_read to AppRestic.store_get(t_store, AppRestic.snapshot_key(t_backup.snapshot.id))
    expect t_snapshot_read.found to be yes
    expect contains(t_snapshot_read.text, "restic_unit_secret") to be no
    expect contains(t_snapshot_read.text, "TOP SECRET") to be no
    set t_cat to AppRestic.cat_chunk(t_repo, t_chunk.id)
    expect t_cat.ok to be yes
    expect contains(t_cat.value, "TOP SECRET") to be yes
    AppRestic.remove_repo(t_store)
    files.delete("tests/restic_unit_secret.txt")
end

test "snapshot listing restore stats check and ls work together"
    import AppRestic
    set t_store to AppRestic.store_open("tests/restic_unit_restore").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppRestic.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_restore_a.txt", "alpha\n")
    files.write("tests/restic_unit_restore_b.txt", "beta beta\n")
    set t_backup to AppRestic.backup(t_repo, ["tests/restic_unit_restore_a.txt", "tests/restic_unit_restore_b.txt"], {time: 4000, host: "unit", tags: ["daily"]})
    expect t_backup.ok to be yes
    expect t_backup.summary.files to be 2
    expect length(t_backup.snapshot.files) to be 2
    expect t_backup.snapshot.files[0].path to be "restic_unit_restore_a.txt"
    expect t_backup.snapshot.files[1].path to be "restic_unit_restore_b.txt"
    set t_loaded to AppRestic.load_snapshot(t_backup.repo, t_backup.snapshot.id)
    expect t_loaded.ok to be yes
    expect t_loaded.snapshot.tags[0] to be "daily"
    set t_restored to AppRestic.restore_snapshot(t_backup.repo, t_backup.snapshot.id, "tests/fixtures/restore", {flat: yes})
    expect t_restored.ok to be yes
    expect length(t_restored.restored) to be 2
    expect files.read("tests/fixtures/restore/restic_unit_restore_a.txt") to be "alpha\n"
    expect files.read("tests/fixtures/restore/restic_unit_restore_b.txt") to be "beta beta\n"
    set t_stats to AppRestic.stats_repo(t_backup.repo)
    expect t_stats.ok to be yes
    expect t_stats.snapshots to be 1
    expect t_stats.files to be 2
    expect t_stats.bytes to be 16
    expect t_stats.chunks > 0 to be yes
    expect t_stats.chunk_bytes >= t_stats.bytes to be yes
    set t_checked to AppRestic.check_repo(t_backup.repo)
    expect t_checked.ok to be yes
    expect t_checked.errors to be []
    expect t_checked.chunks to be length(t_backup.repo.index.chunks)
    set t_missing_target to AppRestic.restore_snapshot(t_backup.repo, t_backup.snapshot.id, "tests/fixtures/does_not_exist", {flat: yes})
    expect t_missing_target.ok to be no
    files.delete("tests/fixtures/restore/restic_unit_restore_a.txt")
    files.delete("tests/fixtures/restore/restic_unit_restore_b.txt")
    files.delete("tests/restic_unit_restore_a.txt")
    files.delete("tests/restic_unit_restore_b.txt")
    AppRestic.remove_repo(t_store)
end

test "check detects a corrupted or missing chunk and restore reports it"
    import AppRestic
    set t_store to AppRestic.store_open("tests/restic_unit_corrupt").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppRestic.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_corrupt.txt", "integrity matters\n")
    set t_backup to AppRestic.backup(t_repo, ["tests/restic_unit_corrupt.txt"], {time: 5000, host: "test"})
    set t_chunk to t_backup.snapshot.files[0].chunks[0]
    set t_written to AppRestic.store_put(t_store, AppRestic.chunk_key(t_chunk.id), "AAAA")
    expect t_written.ok to be yes
    set t_checked to AppRestic.check_repo(t_backup.repo)
    expect t_checked.ok to be no
    expect length(t_checked.errors) > 0 to be yes
    set t_restored to AppRestic.restore_snapshot(t_backup.repo, t_backup.snapshot.id, "tests/fixtures/restore", {flat: yes})
    expect t_restored.ok to be no
    AppRestic.store_delete(t_store, AppRestic.chunk_key(t_chunk.id))
    expect AppRestic.check_repo(t_backup.repo).ok to be no
    AppRestic.remove_repo(t_store)
    files.delete("tests/restic_unit_corrupt.txt")
end

test "forget and prune remove only unreferenced chunks"
    import AppRestic
    set t_store to AppRestic.store_open("tests/restic_unit_prune").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppRestic.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_prune_a.txt", "first snapshot only aaaaaaaaaaaaaaaaaaaa\n")
    set t_one to AppRestic.backup(t_repo, ["tests/restic_unit_prune_a.txt"], {time: 6000, host: "test", min: 128, max: 512, divisor: 128})
    expect t_one.ok to be yes
    files.write("tests/restic_unit_prune_b.txt", "second snapshot only bbbbbbbbbbbbbbbbbbbbbb\n")
    set t_two to AppRestic.backup(t_one.repo, ["tests/restic_unit_prune_b.txt"], {time: 6001, host: "test", min: 128, max: 512, divisor: 128})
    expect t_two.ok to be yes
    set t_before to length(t_two.repo.index.chunks)
    expect t_before >= 2 to be yes
    set t_forgotten to AppRestic.forget_snapshot(t_two.repo, t_one.snapshot.id, {keep_file: no})
    expect t_forgotten.ok to be yes
    expect length(t_forgotten.repo.snapshots.ids) to be 1
    expect AppRestic.load_snapshot(t_forgotten.repo, t_one.snapshot.id).ok to be no
    expect AppRestic.load_snapshot(t_forgotten.repo, t_two.snapshot.id).ok to be yes
    set t_pruned to AppRestic.prune_repo(t_forgotten.repo)
    expect t_pruned.ok to be yes
    expect t_pruned.removed > 0 to be yes
    expect t_pruned.kept >= 1 to be yes
    expect length(t_pruned.repo.index.chunks) to be t_pruned.kept
    expect AppRestic.check_repo(t_pruned.repo).ok to be yes
    set t_restored to AppRestic.restore_snapshot(t_pruned.repo, t_two.snapshot.id, "tests/fixtures/restore", {flat: yes})
    expect t_restored.ok to be yes
    expect files.read("tests/fixtures/restore/restic_unit_prune_b.txt") to be "second snapshot only bbbbbbbbbbbbbbbbbbbbbb\n"
    expect AppRestic.forget_snapshot(t_pruned.repo, "missing", {keep_file: no}).ok to be no
    files.delete("tests/fixtures/restore/restic_unit_prune_b.txt")
    files.delete("tests/restic_unit_prune_a.txt")
    files.delete("tests/restic_unit_prune_b.txt")
    AppRestic.remove_repo(t_store)
end

test "diff and find compare snapshots by path and content"
    import AppRestic
    set t_store to AppRestic.store_open("tests/restic_unit_diff").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppRestic.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_diff_a.txt", "one\n")
    set t_one to AppRestic.backup(t_repo, ["tests/restic_unit_diff_a.txt"], {time: 7000, host: "test"})
    files.write("tests/restic_unit_diff_a.txt", "two\n")
    files.write("tests/restic_unit_diff_b.txt", "new\n")
    set t_two to AppRestic.backup(t_one.repo, ["tests/restic_unit_diff_a.txt", "tests/restic_unit_diff_b.txt"], {time: 7001, host: "test"})
    set t_diff to AppRestic.diff_snapshots(t_two.repo, t_one.snapshot.id, t_two.snapshot.id)
    expect t_diff.ok to be yes
    expect t_diff.added to be ["restic_unit_diff_b.txt"]
    expect t_diff.changed to be ["restic_unit_diff_a.txt"]
    expect t_diff.removed to be []
    files.delete("tests/restic_unit_diff_a.txt")
    set t_three to AppRestic.backup(t_two.repo, ["tests/restic_unit_diff_b.txt"], {time: 7002, host: "test"})
    set t_diff_two to AppRestic.diff_snapshots(t_three.repo, t_two.snapshot.id, t_three.snapshot.id)
    expect t_diff_two.removed to be ["restic_unit_diff_a.txt"]
    set t_found to AppRestic.find_files(t_three.repo, "restic_unit_diff_b")
    expect t_found.ok to be yes
    expect length(t_found.files) to be 2
    expect t_found.files[0].path to be "restic_unit_diff_b.txt"
    set t_none to AppRestic.find_files(t_three.repo, "no-such-name")
    expect t_none.files to be []
    files.delete("tests/restic_unit_diff_b.txt")
    AppRestic.remove_repo(t_store)
end

test "excluded paths are left out of snapshots"
    import AppRestic
    set t_store to AppRestic.store_open("tests/restic_unit_exclude").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppRestic.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_keep.txt", "keep\n")
    files.write("tests/restic_unit_skip.log", "skip\n")
    set t_backup to AppRestic.backup(t_repo, ["tests/restic_unit_keep.txt", "tests/restic_unit_skip.log"], {time: 8000, host: "test", excludes: ["skip"]})
    expect t_backup.ok to be yes
    expect length(t_backup.snapshot.files) to be 1
    expect t_backup.snapshot.files[0].path to be "restic_unit_keep.txt"
    files.delete("tests/restic_unit_keep.txt")
    files.delete("tests/restic_unit_skip.log")
    AppRestic.remove_repo(t_store)
end

test "dry run computes a snapshot without writing chunks"
    import AppRestic
    set t_store to AppRestic.store_open("tests/restic_unit_dry").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppRestic.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_dry.txt", "dry run content\n")
    set t_backup to AppRestic.backup(t_repo, ["tests/restic_unit_dry.txt"], {time: 9000, host: "test", dry_run: yes})
    expect t_backup.ok to be yes
    expect length(t_backup.snapshot.files) to be 1
    expect length(t_backup.repo.index.chunks) to be 0
    expect length(t_backup.repo.snapshots.ids) to be 0
    expect AppRestic.store_has(t_store, AppRestic.snapshot_key(t_backup.snapshot.id)) to be no
    files.delete("tests/restic_unit_dry.txt")
    AppRestic.remove_repo(t_store)
end

test "remote repositories work through a deterministic mirror transport"
    import AppRestic
    set t_remote to AppRestic.open_remote_store("https://backup.example.test/repo", "tests/restic_unit_remote").store
    AppRestic.remove_repo(t_remote)
    expect t_remote.kind to be "remote"
    expect AppRestic.remote_url("https://example.test/repo", "config") to be "https://example.test/repo/config"
    expect AppRestic.remote_url("https://example.test/repo/", "config") to be "https://example.test/repo/config"
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_init to AppRestic.init_repo(t_remote, "remote-pass", t_options)
    expect t_init.ok to be yes
    set t_opened to AppRestic.open_repo(t_remote, "remote-pass")
    expect t_opened.ok to be yes
    files.write("tests/restic_unit_remote_src.txt", "remote payload\n")
    set t_backup to AppRestic.backup(t_opened.repo, ["tests/restic_unit_remote_src.txt"], {time: 9100, host: "remote"})
    expect t_backup.ok to be yes
    expect AppRestic.check_repo(t_backup.repo).ok to be yes
    set t_restored to AppRestic.restore_snapshot(t_backup.repo, t_backup.snapshot.id, "tests/fixtures/restore", {flat: yes})
    expect t_restored.ok to be yes
    expect files.read("tests/fixtures/restore/restic_unit_remote_src.txt") to be "remote payload\n"
    files.delete("tests/fixtures/restore/restic_unit_remote_src.txt")
    files.delete("tests/restic_unit_remote_src.txt")
    AppRestic.remove_repo(t_remote)
end

test "store_open understands local directory prefix and remote uris"
    import AppRestic
    set t_dir to AppRestic.store_open("tests").store
    expect t_dir.kind to be "local"
    expect t_dir.list_prefix to be ""
    set t_prefix to AppRestic.store_open("tests/restic_unit_uri").store
    expect t_prefix.kind to be "local"
    expect t_prefix.list_prefix to be "restic_unit_uri-"
    expect AppRestic.store_key_path(t_prefix, "config") to be "tests/restic_unit_uri-config"
    set t_remote to AppRestic.store_open("remote:https://example.test/r").store
    expect t_remote.kind to be "remote"
    expect t_remote.base to be "https://example.test/r"
    expect AppRestic.store_open("https://example.test/r").store.kind to be "remote"
    expect AppRestic.store_open("").ok to be no
end

test "CLI initializes backs up lists restores and prunes"
    import AppRestic
    set t_store to AppRestic.store_open("tests/restic_unit_cli").store
    AppRestic.remove_repo(t_store)
    set t_help to AppRestic.run_command(["help"])
    expect t_help.ok to be yes
    expect contains(t_help.output, "app-restic") to be yes
    expect AppRestic.run_command([]).ok to be no
    expect AppRestic.run_command(["backup", "x"]).ok to be no
    set t_init to AppRestic.run_command(["--repo", "tests/restic_unit_cli", "--password", "cli-pass", "init", "--iterations", "2", "--salt", "00112233445566778899aabbccddeeff", "--master-key", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", "--created", "1000"])
    expect t_init.ok to be yes
    expect contains(t_init.output, "Created restic repository") to be yes
    expect AppRestic.run_command(["--repo", "tests/restic_unit_cli", "--password", "wrong", "stats"]).ok to be no
    files.write("tests/restic_unit_cli_a.txt", "cli alpha\n")
    files.write("tests/restic_unit_cli_b.txt", "cli beta\n")
    set t_backup to AppRestic.run_command(["--repo", "tests/restic_unit_cli", "--password", "cli-pass", "backup", "--tag", "daily", "--host", "cli", "--time", "10000", "tests/restic_unit_cli_a.txt", "tests/restic_unit_cli_b.txt"])
    expect t_backup.ok to be yes
    expect contains(t_backup.output, "snapshot") to be yes
    expect contains(t_backup.output, "2 files") to be yes
    set t_id to ""
    set t_snapshots to AppRestic.run_command(["--repo", "tests/restic_unit_cli", "--password", "cli-pass", "snapshots"])
    expect t_snapshots.ok to be yes
    expect contains(t_snapshots.output, "files: 2") to be yes
    set t_opened to AppRestic.open_repo(t_store, "cli-pass")
    set t_id to t_opened.repo.snapshots.ids[0]
    set t_ls to AppRestic.run_command(["--repo", "tests/restic_unit_cli", "--password", "cli-pass", "ls", t_id])
    expect t_ls.ok to be yes
    expect contains(t_ls.output, "restic_unit_cli_a.txt") to be yes
    set t_check to AppRestic.run_command(["--repo", "tests/restic_unit_cli", "--password", "cli-pass", "check"])
    expect t_check.ok to be yes
    expect contains(t_check.output, "No errors") to be yes
    set t_stats to AppRestic.run_command(["--repo", "tests/restic_unit_cli", "--password", "cli-pass", "stats"])
    expect t_stats.ok to be yes
    expect contains(t_stats.output, "snapshots: 1") to be yes
    set t_find to AppRestic.run_command(["--repo", "tests/restic_unit_cli", "--password", "cli-pass", "find", "cli_a"])
    expect t_find.ok to be yes
    expect contains(t_find.output, "restic_unit_cli_a.txt") to be yes
    set t_restore to AppRestic.run_command(["--repo", "tests/restic_unit_cli", "--password", "cli-pass", "restore", t_id, "--target", "tests/fixtures/restore", "--flat"])
    expect t_restore.ok to be yes
    expect files.read("tests/fixtures/restore/restic_unit_cli_a.txt") to be "cli alpha\n"
    set t_cat to AppRestic.run_command(["--repo", "tests/restic_unit_cli", "--password", "cli-pass", "cat", "snapshot", t_id])
    expect t_cat.ok to be yes
    expect contains(t_cat.output, "restic_unit_cli_a.txt") to be yes
    set t_diff to AppRestic.run_command(["--repo", "tests/restic_unit_cli", "--password", "cli-pass", "diff", t_id, t_id])
    expect t_diff.ok to be yes
    expect t_diff.output to be "No changes."
    set t_forget to AppRestic.run_command(["--repo", "tests/restic_unit_cli", "--password", "cli-pass", "forget", t_id, "--prune"])
    expect t_forget.ok to be yes
    expect contains(t_forget.output, "Forgot") to be yes
    set t_stats_two to AppRestic.run_command(["--repo", "tests/restic_unit_cli", "--password", "cli-pass", "stats"])
    expect contains(t_stats_two.output, "snapshots: 0") to be yes
    expect AppRestic.run_command(["--repo", "tests/restic_unit_cli", "--password", "cli-pass", "wat"]).ok to be no
    files.delete("tests/fixtures/restore/restic_unit_cli_a.txt")
    files.delete("tests/fixtures/restore/restic_unit_cli_b.txt")
    files.delete("tests/restic_unit_cli_a.txt")
    files.delete("tests/restic_unit_cli_b.txt")
    AppRestic.remove_repo(t_store)
end
