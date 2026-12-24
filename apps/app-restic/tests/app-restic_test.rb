// app-restic tests: cryptographic primitives, content-defined chunking,
// repository lifecycle, deduplication, snapshots, restore, integrity checks,
// pruning, diffing, remote mirrors and the CLI.
test "hmac matches published rfc 4231 vectors"
    import AppRestic
    import AppResticTestFixture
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
    import AppResticTestFixture
    expect AppRestic.xor_byte(0, 255) to be 255
    expect AppRestic.xor_byte(170, 85) to be 255
    expect AppRestic.byte_slice([0, 1, 2, 3, 4], 1, 3) to be [1, 2, 3]
    expect AppRestic.byte_slice([0, 1], 5, 2) to be []
    expect AppRestic.equal_bytes([1, 2, 3], [1, 2, 3]) to be yes
    expect AppRestic.equal_bytes([1, 2, 3], [1, 2]) to be no
end

test "key derivation is deterministic and password salt and rounds matter"
    import AppRestic
    import AppResticTestFixture
    set t_salt to "00112233445566778899aabbccddeeff"
    set t_a to AppRestic.derive_key_test("master", t_salt, 2)
    set t_b to AppRestic.derive_key_test("master", t_salt, 2)
    set t_c to AppRestic.derive_key_test("master", t_salt, 3)
    set t_d to AppRestic.derive_key_test("other", t_salt, 2)
    set t_e to AppRestic.derive_key_test("master", "ffeeddccbbaa99887766554433221100", 2)
    expect length(t_a) to be 64
    expect t_a to be t_b
    expect t_a is not t_c to be yes
    expect t_a is not t_d to be yes
    expect t_a is not t_e to be yes
end

test "authenticated encryption round trips and rejects tampering"
    import AppRestic
    import AppResticTestFixture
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
    expect AppRestic.seal(t_key, "same text") is not AppRestic.seal(t_key, "same text") to be yes
end

test "content-defined chunking is deterministic and respects bounds"
    import AppRestic
    import AppResticTestFixture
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
    import AppResticTestFixture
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
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_init").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_init to AppResticTestFixture.init_repo(t_store, "master", t_options)
    expect t_init.ok to be yes
    expect t_init.repo.config.version to be 1
    expect length(t_init.repo.config.repo_id) to be 32
    expect t_init.repo.config.iterations to be 2
    expect t_init.repo.config.chunker.min to be 512
    expect AppRestic.store_has(t_store, "config") to be yes
    expect AppRestic.store_has(t_store, "index") to be yes
    expect AppRestic.store_has(t_store, "snapshots") to be yes
    set t_again to AppResticTestFixture.init_repo(t_store, "master", t_options)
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
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_dedup").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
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
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_encrypted").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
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
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_restore").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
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
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_corrupt").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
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
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_prune").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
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
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_diff").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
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
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_exclude").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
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
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_dry").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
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
    import AppResticTestFixture
    set t_remote to AppRestic.open_remote_store("https://backup.example.test/repo", "tests/restic_unit_remote").store
    AppRestic.remove_repo(t_remote)
    expect t_remote.kind to be "remote"
    expect AppRestic.remote_url("https://example.test/repo", "config") to be "https://example.test/repo/config"
    expect AppRestic.remote_url("https://example.test/repo/", "config") to be "https://example.test/repo/config"
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_init to AppResticTestFixture.init_repo(t_remote, "remote-pass", t_options)
    expect t_init.ok to be no
    expect t_init.partial to be yes
    expect t_init.local_ok to be yes
    expect t_init.remote_ok to be no
    expect t_init.degraded to be yes
    set t_opened to AppRestic.open_repo(t_remote, "remote-pass")
    expect t_opened.ok to be yes
    files.write("tests/restic_unit_remote_src.txt", "remote payload\n")
    set t_backup to AppRestic.backup(t_opened.repo, ["tests/restic_unit_remote_src.txt"], {time: 9100, host: "remote"})
    expect t_backup.ok to be no
    expect t_backup.partial to be yes
    expect t_backup.local_ok to be yes
    expect t_backup.remote_ok to be no
    expect t_backup.degraded to be yes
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
    import AppResticTestFixture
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
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_cli").store
    AppRestic.remove_repo(t_store)
    set t_help to AppRestic.run_command(["help"])
    expect t_help.ok to be yes
    expect contains(t_help.output, "app-restic") to be yes
    expect AppRestic.run_command([]).ok to be no
    expect AppRestic.run_command(["backup", "x"]).ok to be no
    set t_weak to AppRestic.run_command(["--repo", "tests/restic_unit_cli", "--password", "cli-pass", "init", "--iterations", "2"])
    expect t_weak.ok to be no
    set t_init to AppRestic.run_command(["--repo", "tests/restic_unit_cli", "--password", "cli-pass", "init", "--iterations", "10000", "--salt", "00112233445566778899aabbccddeeff", "--master-key", "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", "--created", "1000"])
    expect t_init.ok to be yes
    expect contains(t_init.output, "Created restic repository") to be yes
    // Recreate the same credentials at low test iterations so the remaining
    // CLI commands stay fast while still exercising every command path.
    AppRestic.remove_repo(t_store)
    set t_fast_repo to AppResticTestFixture.init_repo(t_store, "cli-pass", {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000})
    expect t_fast_repo.ok to be yes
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

test "packs are encrypted content addressed and verified"
    import AppRestic
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_pack").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
    set t_text to ""
    set t_i to 0
    while t_i < 90
        set t_text to t_text + "packed row " + to_text(t_i) + " abcdefghijklmnopqrstuvwxyz\n"
        set t_i to t_i + 1
    end
    files.write("tests/restic_unit_pack.txt", t_text)
    set t_backup to AppRestic.backup(t_repo, ["tests/restic_unit_pack.txt"], {time: 11000, host: "test", min: 64, max: 256, divisor: 64, pack_size: 1024, part_size: 512})
    expect t_backup.ok to be yes
    expect t_backup.summary.new_chunks > 0 to be yes
    expect t_backup.summary.packs > 0 to be yes
    expect length(t_backup.repo.index.packs) to be t_backup.summary.packs
    set t_pack to t_backup.repo.index.packs[0]
    expect length(t_pack.id) to be 64
    expect t_pack.key to be "pack-" + t_pack.id
    expect t_pack.size > 0 to be yes
    set t_pack_read to AppRestic.store_get(t_store, t_pack.key)
    expect t_pack_read.found to be yes
    expect contains(t_pack_read.text, "packed row") to be no
    set t_checked to AppRestic.check_repo(t_backup.repo)
    expect t_checked.ok to be yes
    expect t_checked.packs to be t_backup.summary.packs
    expect t_checked.pack_chunks > 0 to be yes
    set t_restored to AppRestic.restore_snapshot(t_backup.repo, t_backup.snapshot.id, "tests/fixtures/restore", {flat: yes})
    expect t_restored.ok to be yes
    expect files.read("tests/fixtures/restore/restic_unit_pack.txt") to be t_text
    files.delete("tests/fixtures/restore/restic_unit_pack.txt")
    files.delete("tests/restic_unit_pack.txt")
    AppRestic.remove_repo(t_store)
end

test "check and prune detect a tampered pack"
    import AppRestic
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_tamper_pack").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_tamper_pack.txt", "tamper proof pack payload aaaaaaaaaaaaaaaaaaaa\n")
    set t_backup to AppRestic.backup(t_repo, ["tests/restic_unit_tamper_pack.txt"], {time: 11100, host: "test", pack_size: 256, part_size: 64})
    expect t_backup.ok to be yes
    expect length(t_backup.repo.index.packs) > 0 to be yes
    set t_pack to t_backup.repo.index.packs[0]
    set t_read to AppRestic.store_get(t_store, t_pack.key)
    set t_parsed to json.parse(t_read.text)
    set t_parsed.id to "0000000000000000000000000000000000000000000000000000000000000000"
    set t_rewritten to AppRestic.store_put(t_store, t_pack.key, json.stringify(t_parsed))
    expect t_rewritten.ok to be yes
    set t_checked to AppRestic.check_repo(t_backup.repo)
    expect t_checked.ok to be no
    expect contains(join(t_checked.errors, " "), "checksum") to be yes
    set t_pruned to AppRestic.prune_repo(t_backup.repo)
    expect t_pruned.ok to be no
    expect t_pruned.code to be "tampered_pack"
    files.delete("tests/restic_unit_tamper_pack.txt")
    AppRestic.remove_repo(t_store)
end

test "tampered index checksum is detected without trusting cached metadata"
    import AppRestic
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_tamper_index").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_tamper_index.txt", "index integrity payload\n")
    set t_backup to AppRestic.backup(t_repo, ["tests/restic_unit_tamper_index.txt"], {time: 11200, host: "test"})
    expect t_backup.ok to be yes
    set t_index_read to AppRestic.store_get(t_store, "index")
    set t_index to json.parse(t_index_read.text)
    set t_index.checksum to "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff"
    set t_written to AppRestic.store_put(t_store, "index", json.stringify(t_index))
    expect t_written.ok to be yes
    set t_checked to AppRestic.check_repo(t_backup.repo)
    expect t_checked.ok to be no
    expect contains(join(t_checked.errors, " "), "checksum") to be yes
    set t_reopened to AppRestic.open_repo(t_store, "master")
    expect t_reopened.ok to be no
    expect t_reopened.code to be "index_tampered"
    files.delete("tests/restic_unit_tamper_index.txt")
    AppRestic.remove_repo(t_store)
end

test "check and prune report a repository key mismatch"
    import AppRestic
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_key_mismatch").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_key_mismatch.txt", "key mismatch payload\n")
    set t_backup to AppRestic.backup(t_repo, ["tests/restic_unit_key_mismatch.txt"], {time: 11300, host: "test"})
    expect t_backup.ok to be yes
    set t_key_repo to t_backup.repo
    set t_key_repo.master_key to "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff"
    set t_checked to AppRestic.check_repo(t_key_repo)
    expect t_checked.ok to be no
    expect t_checked.code to be "key_mismatch"
    expect t_checked.key_ok to be no
    expect contains(join(t_checked.errors, " "), "key mismatch") to be yes
    set t_pruned to AppRestic.prune_repo(t_key_repo)
    expect t_pruned.ok to be no
    expect t_pruned.code to be "key_mismatch"
    files.delete("tests/restic_unit_key_mismatch.txt")
    AppRestic.remove_repo(t_store)
end

test "lock contention blocks writers and stale locks are reclaimed"
    import AppRestic
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_lock").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_lock.txt", "locked payload\n")
    set t_first to AppRestic.backup(t_repo, ["tests/restic_unit_lock.txt"], {time: 11400, host: "test"})
    expect t_first.ok to be yes
    set t_lock_a to AppRestic.lock_acquire(t_store, {owner: "worker-a"})
    expect t_lock_a.ok to be yes
    expect length(t_lock_a.token) to be 32
    set t_inspected to AppRestic.lock_inspect(t_store, {})
    expect t_inspected.locked to be yes
    expect t_inspected.stale to be no
    set t_blocked to AppRestic.backup(t_first.repo, ["tests/restic_unit_lock.txt"], {time: 11401, host: "test", owner: "worker-b"})
    expect t_blocked.ok to be no
    expect t_blocked.code to be "lock_contention"
    expect AppRestic.prune_repo(t_first.repo).code to be "lock_contention"
    set t_checked to AppRestic.check_repo(t_first.repo)
    expect t_checked.ok to be no
    expect contains(join(t_checked.errors, " "), "locked by worker-a") to be yes
    set t_wrong_release to AppRestic.lock_release(t_store, "not-the-token")
    expect t_wrong_release.ok to be no
    expect t_wrong_release.code to be "lock_contention"
    set t_release to AppRestic.lock_release(t_store, t_lock_a.token)
    expect t_release.ok to be yes
    expect AppRestic.lock_inspect(t_store, {}).locked to be no
    set t_lock_b to AppRestic.lock_acquire(t_store, {owner: "worker-b"})
    expect t_lock_b.ok to be yes
    expect AppRestic.lock_release(t_store, t_lock_b.token).ok to be yes
    set t_stale_record to {version: 1, owner: "dead-worker", pid: 2147483647, host: "old", time: 1, token: "dead-token"}
    set t_stale_written to AppRestic.store_put(t_store, "lock", json.stringify(t_stale_record))
    expect t_stale_written.ok to be yes
    expect AppRestic.lock_inspect(t_store, {}).stale to be yes
    set t_reclaimed to AppRestic.lock_acquire(t_store, {owner: "worker-c"})
    expect t_reclaimed.ok to be yes
    expect t_reclaimed.stolen to be yes
    expect AppRestic.lock_release(t_store, t_reclaimed.token).ok to be yes
    files.delete("tests/restic_unit_lock.txt")
    AppRestic.remove_repo(t_store)
end

test "interrupted uploads resume from verified parts"
    import AppRestic
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_resume").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
    set t_text to ""
    set t_i to 0
    while t_i < 80
        set t_text to t_text + "resumable upload row " + to_text(t_i) + "\n"
        set t_i to t_i + 1
    end
    set t_pack_data to bytes.from_text(t_text)
    set t_pack_chunk to {id: hash.sha256(t_pack_data), size: length(t_pack_data), data: t_pack_data}
    set t_pack_built to AppRestic.build_pack("00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", [t_pack_chunk])
    set t_pack_text to t_pack_built.text
    set t_pack_key to t_pack_built.key
    set t_begin to AppRestic.upload_begin(t_store, "resume-one", t_pack_key, t_pack_text, 128)
    expect t_begin.ok to be yes
    expect t_begin.upload.total_parts > 1 to be yes
    set t_part_zero to AppRestic.upload_write_part(t_store, "resume-one", 0, t_pack_text)
    expect t_part_zero.ok to be yes
    set t_status to AppRestic.upload_status(t_store, "resume-one")
    expect t_status.ok to be yes
    expect t_status.present to be 1
    expect length(t_status.missing) > 0 to be yes
    set t_unfinished to AppRestic.upload_finish(t_store, "resume-one")
    expect t_unfinished.ok to be no
    expect t_unfinished.code to be "partial_upload"
    expect AppRestic.store_has(t_store, t_pack_key) to be no
    set t_partial_check to AppRestic.check_repo(t_repo)
    expect t_partial_check.ok to be no
    expect contains(join(t_partial_check.errors, " "), "Incomplete upload resume-one") to be yes
    expect t_partial_check.partial_uploads[0] to be "resume-one"
    set t_resumed to AppRestic.upload_pack_resumable(t_store, t_pack_key, t_pack_text, 128, "resume-one")
    expect t_resumed.ok to be yes
    expect t_resumed.resumed >= 1 to be yes
    expect AppRestic.store_has(t_store, t_pack_key) to be yes
    expect AppRestic.store_has(t_store, "upload-meta-resume-one") to be no
    expect AppRestic.upload_status(t_store, "resume-one").ok to be no
    expect AppRestic.check_repo(t_repo).ok to be yes
    AppRestic.remove_repo(t_store)
end

test "metadata round trips and prune removes orphan packs"
    import AppRestic
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_meta").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_meta_a.txt", "metadata alpha\n")
    set t_one to AppRestic.backup(t_repo, ["tests/restic_unit_meta_a.txt"], {time: 11500, host: "test", pack_size: 256, metadata: {mode: "0644", owner: "unit", mtime: 1234}})
    expect t_one.ok to be yes
    expect t_one.snapshot.files[0].metadata.mode to be "0644"
    expect t_one.snapshot.files[0].metadata.mtime to be 1234
    set t_reloaded to AppRestic.load_snapshot(t_one.repo, t_one.snapshot.id)
    expect t_reloaded.snapshot.files[0].metadata.owner to be "unit"
    set t_packs_one to length(t_one.repo.index.packs)
    files.write("tests/restic_unit_meta_b.txt", "metadata beta different content\n")
    set t_two to AppRestic.backup(t_one.repo, ["tests/restic_unit_meta_b.txt"], {time: 11501, host: "test", pack_size: 256})
    expect t_two.ok to be yes
    expect length(t_two.repo.index.packs) > t_packs_one to be yes
    set t_forgotten to AppRestic.forget_snapshot(t_two.repo, t_one.snapshot.id, {keep_file: no})
    expect t_forgotten.ok to be yes
    set t_pruned to AppRestic.prune_repo(t_forgotten.repo)
    expect t_pruned.ok to be yes
    expect t_pruned.removed_packs > 0 to be yes
    expect AppRestic.check_repo(t_pruned.repo).ok to be yes
    set t_restored to AppRestic.restore_snapshot(t_pruned.repo, t_two.snapshot.id, "tests/fixtures/restore", {flat: yes})
    expect t_restored.ok to be yes
    expect files.read("tests/fixtures/restore/restic_unit_meta_b.txt") to be "metadata beta different content\n"
    files.delete("tests/fixtures/restore/restic_unit_meta_b.txt")
    files.delete("tests/restic_unit_meta_a.txt")
    files.delete("tests/restic_unit_meta_b.txt")
    AppRestic.remove_repo(t_store)
end

test "restore reports tampered chunks and preserves snapshot history metadata"
    import AppRestic
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_restore_tamper").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_rt_a.txt", "history alpha\n")
    set t_one to AppRestic.backup(t_repo, ["tests/restic_unit_rt_a.txt"], {time: 12000, host: "h1", tags: ["alpha"], metadata: {mode: "0644", mtime: 10}})
    expect t_one.ok to be yes
    files.write("tests/restic_unit_rt_b.txt", "history beta\n")
    set t_two to AppRestic.backup(t_one.repo, ["tests/restic_unit_rt_b.txt"], {time: 12001, host: "h1", parent: t_one.snapshot.id, tags: ["beta"], metadata: {mode: "0600", mtime: 20}})
    expect t_two.ok to be yes
    set t_listed to AppRestic.list_snapshots(t_two.repo)
    expect t_listed.ok to be yes
    expect length(t_listed.snapshots) to be 2
    expect t_listed.snapshots[0].id to be t_one.snapshot.id
    expect t_listed.snapshots[1].id to be t_two.snapshot.id
    expect t_listed.snapshots[1].parent to be t_one.snapshot.id
    expect t_listed.snapshots[0].files[0].metadata.mode to be "0644"
    set t_restored to AppRestic.restore_snapshot(t_two.repo, t_one.snapshot.id, "tests/fixtures/restore", {flat: yes})
    expect t_restored.ok to be yes
    expect files.read("tests/fixtures/restore/restic_unit_rt_a.txt") to be "history alpha\n"
    set t_chunk to t_one.snapshot.files[0].chunks[0]
    set t_read to AppRestic.store_get(t_store, AppRestic.chunk_key(t_chunk.id))
    set t_tampered to AppRestic.store_put(t_store, AppRestic.chunk_key(t_chunk.id), t_read.text + "A")
    expect t_tampered.ok to be yes
    set t_bad_restore to AppRestic.restore_snapshot(t_two.repo, t_one.snapshot.id, "tests/fixtures/restore", {flat: yes})
    expect t_bad_restore.ok to be no
    expect contains(t_bad_restore.message, "Cannot decrypt chunk") to be yes
    set t_checked to AppRestic.check_repo(t_two.repo)
    expect t_checked.ok to be no
    expect t_checked.code to be "integrity_error"
    files.delete("tests/fixtures/restore/restic_unit_rt_a.txt")
    files.delete("tests/restic_unit_rt_a.txt")
    files.delete("tests/restic_unit_rt_b.txt")
    AppRestic.remove_repo(t_store)
end

test "check reports pending writes and malformed snapshot versions"
    import AppRestic
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_pending").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_pending.txt", "pending payload\n")
    set t_backup to AppRestic.backup(t_repo, ["tests/restic_unit_pending.txt"], {time: 12100, host: "test"})
    expect t_backup.ok to be yes
    set t_pending to AppRestic.store_put(t_store, "index.pending-stale", "left behind")
    expect t_pending.ok to be yes
    set t_checked to AppRestic.check_repo(t_backup.repo)
    expect t_checked.ok to be no
    expect t_checked.code to be "partial_write"
    expect contains(join(t_checked.errors, " "), "Uncommitted write") to be yes
    AppRestic.store_delete(t_store, "index.pending-stale")
    set t_snap_read to AppRestic.store_get(t_store, AppRestic.snapshot_key(t_backup.snapshot.id))
    set t_opened to AppRestic.open(t_backup.repo.master_key, t_snap_read.text)
    expect t_opened.ok to be yes
    set t_snap_text to t_opened.value
    set t_snap_text to replace(t_snap_text, "\"version\": 1", "\"version\": 999")
    set t_resealed to AppRestic.seal_with_nonce(t_backup.repo.master_key, t_snap_text, AppRestic.snapshot_nonce(t_backup.snapshot.id))
    set t_written to AppRestic.store_put(t_store, AppRestic.snapshot_key(t_backup.snapshot.id), t_resealed)
    expect t_written.ok to be yes
    set t_bad to AppRestic.load_snapshot(t_backup.repo, t_backup.snapshot.id)
    expect t_bad.ok to be no
    expect contains(t_bad.message, "Unsupported snapshot version") to be yes
    files.delete("tests/restic_unit_pending.txt")
    AppRestic.remove_repo(t_store)
end

test "pack parse detects partial and tampered packs"
    import AppRestic
    import AppResticTestFixture
    set t_partial to AppRestic.parse_pack("{\"version\":1,\"id\":\"partial\"}", "")
    expect t_partial.ok to be no
    expect t_partial.code to be "partial_pack"
    set t_bad to AppRestic.parse_pack("{\"version\":1,\"id\":\"bad\",\"chunks\":[]}", "")
    expect t_bad.ok to be no
    expect t_bad.code to be "tampered_pack"
    set t_store to AppRestic.store_open("tests/restic_unit_pack_partial").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_pack_partial.txt", "pack partial payload\n")
    set t_backup to AppRestic.backup(t_repo, ["tests/restic_unit_pack_partial.txt"], {time: 12200, host: "test", pack_size: 128})
    expect t_backup.ok to be yes
    set t_pack to t_backup.repo.index.packs[0]
    set t_broken to AppRestic.store_put(t_store, t_pack.key, "{\"version\":1}")
    expect t_broken.ok to be yes
    set t_checked to AppRestic.check_repo(t_backup.repo)
    expect t_checked.ok to be no
    expect t_checked.code to be "partial_pack"
    expect contains(join(t_checked.errors, " "), "incomplete or malformed") to be yes
    set t_pruned to AppRestic.prune_repo(t_backup.repo)
    expect t_pruned.ok to be no
    expect t_pruned.code to be "partial_pack"
    files.delete("tests/restic_unit_pack_partial.txt")
    AppRestic.remove_repo(t_store)
end

test "restore rejects path traversal snapshots"
    import AppRestic
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_escape").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_escape_src.txt", "escape payload\n")
    set t_backup to AppRestic.backup(t_repo, ["tests/restic_unit_escape_src.txt"], {time: 12300, host: "test"})
    expect t_backup.ok to be yes
    set t_snapshot to t_backup.snapshot
    set t_file to t_snapshot.files[0]
    set t_snapshot.files to [{path: "../restic_unit_escape_out.txt", size: t_file.size, metadata: t_file.metadata, chunks: t_file.chunks}]
    set t_snapshot.id to ""
    set t_new_id to AppRestic.snapshot_digest(t_snapshot)
    set t_snapshot.id to t_new_id
    set t_sealed to AppRestic.seal_with_nonce(t_backup.repo.master_key, json.stringify(t_snapshot), AppRestic.snapshot_nonce(t_new_id))
    set t_written to AppRestic.store_put(t_store, AppRestic.snapshot_key(t_new_id), t_sealed)
    expect t_written.ok to be yes
    set t_restored to AppRestic.restore_snapshot(t_backup.repo, t_new_id, "tests/fixtures/restore", {})
    expect t_restored.ok to be no
    expect contains(t_restored.message, "unsafe restore path") to be yes
    expect files.exists("tests/fixtures/restic_unit_escape_out.txt") to be no
    files.delete("tests/restic_unit_escape_src.txt")
    AppRestic.remove_repo(t_store)
end

test "backup walks directory trees and restores relative paths"
    import AppRestic
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_dir").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
    set t_backup to AppRestic.backup(t_repo, ["tests/fixtures/backup_tree"], {time: 13000, host: "dir"})
    expect t_backup.ok to be yes
    expect length(t_backup.snapshot.files) to be 2
    expect t_backup.snapshot.files[0].path to be "a.txt"
    expect t_backup.snapshot.files[1].path to be "sub/b.txt"
    set t_restored to AppRestic.restore_snapshot(t_backup.repo, t_backup.snapshot.id, "tests/fixtures/restore", {flat: yes})
    expect t_restored.ok to be yes
    expect files.read("tests/fixtures/restore/a.txt") to be "tree alpha\n"
    expect files.read("tests/fixtures/restore/b.txt") to be "tree beta\n"
    files.delete("tests/fixtures/restore/a.txt")
    files.delete("tests/fixtures/restore/b.txt")
    AppRestic.remove_repo(t_store)
end

test "backup refuses symlink cycles instead of hanging"
    import AppRestic
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_cycle").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
    set t_backup to AppRestic.backup(t_repo, ["tests/fixtures/backup_cycle"], {time: 13001, host: "dir"})
    expect t_backup.ok to be no
    expect t_backup.code to be "source_error"
    expect contains(t_backup.message, "maximum depth") to be yes
    AppRestic.remove_repo(t_store)
end

test "malformed config is rejected and untrusted chunkers are clamped"
    import AppRestic
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_config").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
    set t_master to t_repo.master_key
    set t_good to json.parse(AppRestic.store_get(t_store, "config").text)
    set t_config to json.parse(AppRestic.store_get(t_store, "config").text)
    set t_config.salt to "zzzz"
    AppRestic.store_put(t_store, "config", json.stringify(t_config))
    set t_bad to AppRestic.open_repo(t_store, "master")
    expect t_bad.ok to be no
    expect t_bad.code to be "config_corrupt"
    set t_config to json.parse(AppRestic.store_get(t_store, "config").text)
    set t_config.salt to t_good.salt
    set t_config.iterations to 50000000
    AppRestic.store_put(t_store, "config", json.stringify(t_config))
    set t_bad to AppRestic.open_repo(t_store, "master")
    expect t_bad.ok to be no
    expect t_bad.code to be "config_corrupt"
    set t_config to json.parse(AppRestic.store_get(t_store, "config").text)
    set t_config.iterations to 2
    set t_config.chunker to {min: 1, max: 1, divisor: 1, window: 48}
    set t_config.mac to AppRestic.config_mac(t_config, t_master)
    AppRestic.store_put(t_store, "config", json.stringify(t_config))
    set t_opened to AppRestic.open_repo(t_store, "master")
    expect t_opened.ok to be yes
    expect t_opened.repo.config.chunker.min to be 64
    set t_config to json.parse(AppRestic.store_get(t_store, "config").text)
    set t_config.mac to ""
    AppRestic.store_put(t_store, "config", json.stringify(t_config))
    set t_bad to AppRestic.open_repo(t_store, "master")
    expect t_bad.ok to be no
    expect t_bad.code to be "config_tampered"
    AppRestic.remove_repo(t_store)
end

test "tampered index and snapshot ids cannot escape the repository"
    import AppRestic
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/fixtures/traversal_repo").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_traversal_src.txt", "traversal payload\n")
    files.write("tests/restic_unit_victim.txt", "unrelated victim data\n")
    set t_backup to AppRestic.backup(t_repo, ["tests/restic_unit_traversal_src.txt"], {time: 13002, host: "test"})
    expect t_backup.ok to be yes
    set t_original_index to AppRestic.store_get(t_store, "index").text
    set t_original_snapshots to AppRestic.store_get(t_store, "snapshots").text
    set t_index to json.parse(t_original_index)
    set t_index.chunks to push(t_index.chunks, {id: "../../../restic_unit_victim.txt", size: 10})
    set t_index.checksum to AppRestic.index_digest(t_index)
    set t_index.mac to AppRestic.index_mac(t_index, t_repo.master_key)
    AppRestic.store_put(t_store, "index", json.stringify(t_index))
    set t_pruned to AppRestic.prune_repo(t_backup.repo)
    expect t_pruned.ok to be no
    expect t_pruned.code to be "index_corrupt"
    expect files.exists("tests/restic_unit_victim.txt") to be yes
    expect files.read("tests/restic_unit_victim.txt") to be "unrelated victim data\n"
    AppRestic.store_put(t_store, "index", t_original_index)
    set t_snapshots to {version: 1, ids: ["../../../restic_unit_victim.txt"], checksum: "", mac: ""}
    set t_snapshots.checksum to AppRestic.snapshots_digest(t_snapshots.ids)
    set t_snapshots.mac to AppRestic.snapshots_mac(t_snapshots.ids, t_repo.master_key)
    AppRestic.store_put(t_store, "snapshots", json.stringify(t_snapshots))
    set t_opened to AppRestic.open_repo(t_store, "master")
    expect t_opened.ok to be no
    expect t_opened.code to be "snapshots_corrupt"
    expect files.exists("tests/restic_unit_victim.txt") to be yes
    AppRestic.store_put(t_store, "snapshots", t_original_snapshots)
    expect AppRestic.open_repo(t_store, "master").ok to be yes
    files.delete("tests/restic_unit_traversal_src.txt")
    files.delete("tests/restic_unit_victim.txt")
    AppRestic.remove_repo(t_store)
end

test "lock release requires the token and foreign hosts do not own the lock"
    import AppRestic
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_lock_token").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    AppResticTestFixture.init_repo(t_store, "master", t_options)
    set t_lock to AppRestic.lock_acquire(t_store, {owner: "owner-a"})
    expect t_lock.ok to be yes
    set t_empty to AppRestic.lock_release(t_store, "")
    expect t_empty.ok to be no
    expect t_empty.code to be "lock_contention"
    expect AppRestic.lock_inspect(t_store, {}).locked to be yes
    expect AppRestic.lock_release(t_store, "wrong-token").ok to be no
    expect AppRestic.lock_release(t_store, t_lock.token).ok to be yes
    set t_me to AppRestic.current_pid()
    set t_host to AppRestic.current_host()
    set t_foreign to {version: 1, owner: "pid:" + to_text(t_me), pid: t_me, host: t_host + "-other", time: time.now().seconds, token: "foreign"}
    AppRestic.store_put(t_store, "lock", json.stringify(t_foreign))
    set t_contended to AppRestic.lock_acquire(t_store, {owner: "pid:" + to_text(t_me)})
    expect t_contended.ok to be no
    expect t_contended.code to be "lock_contention"
    set t_live to {version: 1, owner: "pid:" + to_text(t_me), pid: t_me, host: t_host, time: 1, token: "live"}
    AppRestic.store_put(t_store, "lock", json.stringify(t_live))
    expect AppRestic.lock_inspect(t_store, {stale_seconds: 1}).stale to be no
    set t_reentrant to AppRestic.lock_acquire(t_store, {owner: "pid:" + to_text(t_me)})
    expect t_reentrant.ok to be yes
    expect t_reentrant.token to be "live"
    expect t_reentrant.stolen to be no
    expect AppRestic.lock_release(t_store, "live").ok to be yes
    AppRestic.remove_repo(t_store)
end

test "invalid CLI numeric options fail cleanly"
    import AppRestic
    import AppResticTestFixture
    set t_bad_iter to AppRestic.run_command(["--repo", "tests/restic_unit_cli_numbers", "--password", "p", "init", "--iterations", "abc"])
    expect t_bad_iter.ok to be no
    expect contains(t_bad_iter.message, "iterations") to be yes
    set t_bad_range to AppRestic.run_command(["--repo", "tests/restic_unit_cli_numbers", "--password", "p", "init", "--iterations", "10000001"])
    expect t_bad_range.ok to be no
    expect contains(t_bad_range.message, "range") to be yes
    set t_bad_salt to AppRestic.run_command(["--repo", "tests/restic_unit_cli_numbers", "--password", "p", "init", "--salt", "zzzz"])
    expect t_bad_salt.ok to be no
    expect contains(t_bad_salt.message, "salt") to be yes
    set t_store to AppRestic.store_open("tests/restic_unit_cli_numbers").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    AppResticTestFixture.init_repo(t_store, "master", t_options)
    files.write("tests/restic_unit_cli_numbers_src.txt", "cli number payload\n")
    set t_bad_time to AppRestic.run_command(["--repo", "tests/restic_unit_cli_numbers", "--password", "master", "backup", "--time", "nope", "tests/restic_unit_cli_numbers_src.txt"])
    expect t_bad_time.ok to be no
    expect contains(t_bad_time.message, "--time") to be yes
    set t_bad_pack to AppRestic.run_command(["--repo", "tests/restic_unit_cli_numbers", "--password", "master", "backup", "--pack-size", "nope", "tests/restic_unit_cli_numbers_src.txt"])
    expect t_bad_pack.ok to be no
    expect contains(t_bad_pack.message, "--pack-size") to be yes
    set t_bad_part to AppRestic.run_command(["--repo", "tests/restic_unit_cli_numbers", "--password", "master", "backup", "--part-size", "nope", "tests/restic_unit_cli_numbers_src.txt"])
    expect t_bad_part.ok to be no
    expect contains(t_bad_part.message, "--part-size") to be yes
    files.delete("tests/restic_unit_cli_numbers_src.txt")
    AppRestic.remove_repo(t_store)
end

test "backup repairs a missing chunk object referenced by the index"
    import AppRestic
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_repair").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_repair.txt", "repair payload aaaaaaaaaaaaaaaaaaaa\n")
    set t_one to AppRestic.backup(t_repo, ["tests/restic_unit_repair.txt"], {time: 13003, host: "test"})
    expect t_one.ok to be yes
    set t_chunk_id to t_one.snapshot.files[0].chunks[0].id
    AppRestic.store_delete(t_store, AppRestic.chunk_key(t_chunk_id))
    expect AppRestic.store_has(t_store, AppRestic.chunk_key(t_chunk_id)) to be no
    set t_two to AppRestic.backup(t_one.repo, ["tests/restic_unit_repair.txt"], {time: 13004, host: "test"})
    expect t_two.ok to be yes
    expect t_two.summary.new_chunks to be 1
    expect AppRestic.store_has(t_store, AppRestic.chunk_key(t_chunk_id)) to be yes
    expect AppRestic.check_repo(t_two.repo).ok to be yes
    set t_restored to AppRestic.restore_snapshot(t_two.repo, t_two.snapshot.id, "tests/fixtures/restore", {flat: yes})
    expect t_restored.ok to be yes
    expect files.read("tests/fixtures/restore/restic_unit_repair.txt") to be "repair payload aaaaaaaaaaaaaaaaaaaa\n"
    files.delete("tests/fixtures/restore/restic_unit_repair.txt")
    files.delete("tests/restic_unit_repair.txt")
    AppRestic.remove_repo(t_store)
end

test "malformed index and snapshot metadata return errors instead of crashing"
    import AppRestic
    import AppResticTestFixture
    set t_store to AppRestic.store_open("tests/restic_unit_malformed").store
    AppRestic.remove_repo(t_store)
    set t_options to {salt: "00112233445566778899aabbccddeeff", iterations: 2, allow_weak_kdf: yes, master_key: "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff", created: 1000}
    set t_repo to AppResticTestFixture.init_repo(t_store, "master", t_options).repo
    files.write("tests/restic_unit_malformed.txt", "malformed payload\n")
    set t_backup to AppRestic.backup(t_repo, ["tests/restic_unit_malformed.txt"], {time: 13005, host: "test"})
    expect t_backup.ok to be yes
    set t_original_index to AppRestic.store_get(t_store, "index").text
    set t_original_snapshots to AppRestic.store_get(t_store, "snapshots").text
    set t_bad_index to {version: 1, generation: 0, chunks: ["not-a-record"], packs: [], checksum: "", mac: ""}
    set t_bad_index.mac to AppRestic.index_mac(t_bad_index, t_backup.repo.master_key)
    AppRestic.store_put(t_store, "index", json.stringify(t_bad_index))
    set t_checked to AppRestic.check_repo(t_backup.repo)
    expect t_checked.ok to be no
    expect contains(join(t_checked.errors, " "), "invalid chunk or pack entry") to be yes
    AppRestic.store_put(t_store, "index", t_original_index)
    set t_bad_snapshots to {version: 1, ids: [123], checksum: "", mac: ""}
    set t_bad_snapshots.mac to AppRestic.snapshots_mac(t_bad_snapshots.ids, t_backup.repo.master_key)
    AppRestic.store_put(t_store, "snapshots", json.stringify(t_bad_snapshots))
    set t_opened to AppRestic.open_repo(t_store, "master")
    expect t_opened.ok to be no
    expect t_opened.code to be "snapshots_corrupt"
    AppRestic.store_put(t_store, "snapshots", t_original_snapshots)
    expect AppRestic.open_repo(t_store, "master").ok to be yes
    files.delete("tests/restic_unit_malformed.txt")
    AppRestic.remove_repo(t_store)
end
