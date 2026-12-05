// app-restic: an encrypted, deduplicated backup CLI with local and remote
// repositories.
//
// The design follows the proven restic model: content-defined chunking,
// content-addressed chunk ids, per-repository master keys protected by a
// password-derived key, authenticated encryption for every stored object, and
// append-only snapshots that reference deduplicated chunks.
//
// Redblue has no mkdir API, so a local repository can be opened either as an
// existing directory (keys are written inside it) or as a flat file prefix
// (keys are written as PREFIX-KEY).  The prefix form lets tests and callers
// create a repository without creating a directory first.
module AppRestic

    constant FORMAT_VERSION to 1
    constant CONFIG_KEY to "config"
    constant INDEX_KEY to "index"
    constant SNAPSHOTS_KEY to "snapshots"
    constant CHECK_PLAINTEXT to "app-restic:check:v1"
    constant CHECK_NONCE to "00112233445566778899aabbccddeeff"
    constant STREAM_LABEL to "app-restic:stream:"
    constant TAG_LABEL to "app-restic:tag:"
    constant DEFAULT_ITERATIONS to 2048
    constant DEFAULT_HOST to "localhost"
    constant HASH_MODULUS to 4294967296
    constant HASH_WINDOW to 48
    constant HASH_MULTIPLIER to 2654435761

    // ---- Byte and cryptographic helpers -----------------------------------

    to xor_byte(xb_a, xb_b)
        set xb_result to 0
        set xb_bit to 1
        set xb_i to 0
        while xb_i < 8
            set xb_abit to xb_a % 2
            set xb_bbit to xb_b % 2
            if xb_abit is not xb_bbit then
                set xb_result to xb_result + xb_bit
            end
            set xb_a to floor(xb_a / 2)
            set xb_b to floor(xb_b / 2)
            set xb_bit to xb_bit * 2
            set xb_i to xb_i + 1
        end
        give back xb_result
    end

    to equal_bytes(eb_left, eb_right)
        if length(eb_left) is not length(eb_right) then
            give back no
        end
        set eb_i to 0
        while eb_i < length(eb_left)
            if eb_left[eb_i] is not eb_right[eb_i] then
                give back no
            end
            set eb_i to eb_i + 1
        end
        give back yes
    end

    to byte_slice(bs_items, bs_start, bs_count)
        set bs_out to []
        set bs_i to bs_start
        set bs_stop to bs_start + bs_count
        while bs_i < bs_stop and bs_i < length(bs_items)
            append("bs_out", bs_items[bs_i])
            set bs_i to bs_i + 1
        end
        give back bs_out
    end

    to hmac_bytes(hm_key, hm_message)
        set hm_k to hm_key
        if length(hm_k) > 64 then
            set hm_k to hex.decode(hash.sha256(hm_k))
        end
        while length(hm_k) < 64
            append("hm_k", 0)
        end
        set hm_ipad to []
        set hm_opad to []
        set hm_i to 0
        while hm_i < 64
            append("hm_ipad", xor_byte(hm_k[hm_i], 54))
            append("hm_opad", xor_byte(hm_k[hm_i], 92))
            set hm_i to hm_i + 1
        end
        set hm_inner to hex.decode(hash.sha256(chain(hm_ipad, hm_message)))
        give back hex.decode(hash.sha256(chain(hm_opad, hm_inner)))
    end

    to hmac_hex(hh_key, hh_message)
        give back hex.encode(hmac_bytes(hh_key, hh_message))
    end

    to counter_bytes(cb_counter)
        give back [floor(cb_counter / 16777216) % 256, floor(cb_counter / 65536) % 256, floor(cb_counter / 256) % 256, cb_counter % 256]
    end

    to xor_keystream(xk_key, xk_nonce, xk_data)
        set xk_out to []
        set xk_label to bytes.from_text(STREAM_LABEL)
        set xk_counter to 0
        set xk_offset to 0
        while xk_offset < length(xk_data)
            set xk_block to hmac_bytes(xk_key, chain(xk_label, xk_nonce, counter_bytes(xk_counter)))
            set xk_i to 0
            while xk_i < length(xk_block) and xk_offset < length(xk_data)
                append("xk_out", xor_byte(xk_data[xk_offset], xk_block[xk_i]))
                set xk_offset to xk_offset + 1
                set xk_i to xk_i + 1
            end
            set xk_counter to xk_counter + 1
        end
        give back xk_out
    end

    to xor_bytes_result(xbr_left, xbr_right)
        set xbr_out to []
        set xbr_i to 0
        while xbr_i < length(xbr_left)
            append("xbr_out", xor_byte(xbr_left[xbr_i], xbr_right[xbr_i]))
            set xbr_i to xbr_i + 1
        end
        give back xbr_out
    end

    to derive_key(dk_password, dk_salt_hex, dk_iterations)
        set dk_password_bytes to bytes.from_text(dk_password)
        set dk_block to chain(hex.decode(dk_salt_hex), [0, 0, 0, 1])
        set dk_u to hmac_bytes(dk_password_bytes, dk_block)
        set dk_result to dk_u
        set dk_rounds to floor(dk_iterations)
        if dk_rounds < 1 then
            set dk_rounds to 1
        end
        set dk_i to 1
        while dk_i < dk_rounds
            set dk_u to hmac_bytes(dk_password_bytes, dk_u)
            set dk_result to xor_bytes_result(dk_result, dk_u)
            set dk_i to dk_i + 1
        end
        give back hex.encode(dk_result)
    end

    to subkey_text(skt_master_hex, skt_label)
        give back hash.sha256(bytes.from_text(skt_master_hex + ":" + skt_label))
    end

    to auth_tag(at_key, at_nonce, at_ciphertext)
        set at_label to bytes.from_text(TAG_LABEL)
        give back hmac_bytes(at_key, chain(at_label, at_nonce, at_ciphertext))
    end

    to seal_bytes_with_nonce(sbw_master_hex, sbw_data, sbw_nonce_hex)
        set sbw_enc_key to hex.decode(subkey_text(sbw_master_hex, "enc"))
        set sbw_mac_key to hex.decode(subkey_text(sbw_master_hex, "mac"))
        set sbw_nonce to hex.decode(sbw_nonce_hex)
        set sbw_ciphertext to xor_keystream(sbw_enc_key, sbw_nonce, sbw_data)
        set sbw_tag to auth_tag(sbw_mac_key, sbw_nonce, sbw_ciphertext)
        give back base64.encode(chain(chain(sbw_nonce, sbw_ciphertext), sbw_tag))
    end

    to open_bytes(ob_master_hex, ob_token)
        set ob_raw to []
        try
            set ob_raw to base64.decode(ob_token)
        catch ob_decode_error
            give back {ok: no, value: [], error: "token is not valid base64"}
        end
        if length(ob_raw) < 48 then
            give back {ok: no, value: [], error: "token is too short"}
        end
        set ob_nonce to byte_slice(ob_raw, 0, 16)
        set ob_ciphertext to byte_slice(ob_raw, 16, length(ob_raw) - 48)
        set ob_tag to byte_slice(ob_raw, length(ob_raw) - 32, 32)
        set ob_mac_key to hex.decode(subkey_text(ob_master_hex, "mac"))
        set ob_expected to auth_tag(ob_mac_key, ob_nonce, ob_ciphertext)
        if equal_bytes(ob_tag, ob_expected) is no then
            give back {ok: no, value: [], error: "authentication failed"}
        end
        set ob_enc_key to hex.decode(subkey_text(ob_master_hex, "enc"))
        give back {ok: yes, value: xor_keystream(ob_enc_key, ob_nonce, ob_ciphertext), error: nothing}
    end

    to slice_hex(sh_value, sh_start, sh_count)
        set sh_stop to sh_start + sh_count
        if sh_stop > length(sh_value) then
            set sh_stop to length(sh_value)
        end
        if sh_start >= length(sh_value) then
            give back ""
        end
        give back text.slice(sh_value, sh_start, sh_stop - sh_start)
    end

    to seal_with_nonce(swm_master_hex, swm_text, swm_nonce_hex)
        give back seal_bytes_with_nonce(swm_master_hex, bytes.from_text(swm_text), swm_nonce_hex)
    end

    to seal(se_master_hex, se_text)
        give back seal_with_nonce(se_master_hex, se_text, slice_hex(hash.sha256(se_text), 0, 32))
    end

    to open(op_master_hex, op_token)
        set op_opened to open_bytes(op_master_hex, op_token)
        if op_opened.ok is no then
            give back {ok: no, value: nothing, error: op_opened.error}
        end
        set op_text to ""
        try
            set op_text to bytes.text(op_opened.value)
        catch op_text_error
            give back {ok: no, value: nothing, error: "plaintext is not valid text"}
        end
        give back {ok: yes, value: op_text, error: nothing}
    end

    to random_hex(rh_count)
        set rh_out to ""
        while length(rh_out) < rh_count
            set rh_out to rh_out + hash.sha256(uuid.generate())
        end
        give back text.slice(rh_out, 0, rh_count)
    end

    to fresh_nonce()
        give back random_hex(32)
    end

    // ---- Content-defined chunking ----------------------------------------

    to positive_mod(pm_value, pm_modulus)
        set pm_result to pm_value % pm_modulus
        if pm_result < 0 then
            set pm_result to pm_result + pm_modulus
        end
        give back pm_result
    end

    to chunk_table_value(ctv_index)
        give back positive_mod(ctv_index * HASH_MULTIPLIER + 40503, HASH_MODULUS)
    end

    to chunk_bytes(cbk_data, cbk_min, cbk_max, cbk_divisor)
        if cbk_min < 1 then
            set cbk_min to 1
        end
        if cbk_max < cbk_min then
            set cbk_max to cbk_min
        end
        if cbk_divisor < 1 then
            set cbk_divisor to 1
        end
        set cbk_chunks to []
        set cbk_total to length(cbk_data)
        set cbk_start to 0
        while cbk_start < cbk_total
            set cbk_pos to cbk_start
            set cbk_hash to 0
            while cbk_pos < cbk_total
                if cbk_pos - cbk_start >= HASH_WINDOW then
                    set cbk_out_index to cbk_pos - HASH_WINDOW
                    set cbk_hash to positive_mod(cbk_hash - chunk_table_value(cbk_data[cbk_out_index]) + HASH_MODULUS, HASH_MODULUS)
                end
                set cbk_hash to positive_mod(cbk_hash + chunk_table_value(cbk_data[cbk_pos]), HASH_MODULUS)
                set cbk_pos to cbk_pos + 1
                set cbk_len to cbk_pos - cbk_start
                if cbk_len >= cbk_min then
                    if positive_mod(cbk_hash, cbk_divisor) is 0 then
                        break
                    end
                    if cbk_len >= cbk_max then
                        break
                    end
                end
            end
            set cbk_slice to byte_slice(cbk_data, cbk_start, cbk_pos - cbk_start)
            append("cbk_chunks", {offset: cbk_start, size: cbk_pos - cbk_start, id: hash.sha256(cbk_slice), data: cbk_slice})
            set cbk_start to cbk_pos
        end
        give back cbk_chunks
    end

    to chunk_text(ctk_text, ctk_min, ctk_max, ctk_divisor)
        give back chunk_bytes(bytes.from_text(ctk_text), ctk_min, ctk_max, ctk_divisor)
    end

    to chunk_nonce(cn_id)
        give back slice_hex(hash.sha256("app-restic:chunk:" + cn_id), 0, 32)
    end

    to snapshot_nonce(sn_id)
        give back slice_hex(hash.sha256("app-restic:snapshot:" + sn_id), 0, 32)
    end

    to default_chunker()
        give back {min: 512, max: 4096, divisor: 1024, window: HASH_WINDOW}
    end

    // ---- Store backends ---------------------------------------------------

    to is_directory(isd_path)
        if not is_text(isd_path) then
            give back no
        end
        if not files.exists(isd_path) then
            give back no
        end
        try
            path.list(isd_path)
            give back yes
        catch isd_error
            give back no
        end
    end

    to store_open(so_uri)
        if not is_text(so_uri) then
            give back {ok: no, store: nothing, message: "Repository URI must be text."}
        end
        set so_clean to trim(so_uri)
        if so_clean is "" then
            give back {ok: no, store: nothing, message: "Repository URI must not be empty."}
        end
        set so_lower to lowercase(so_clean)
        if starts_with(so_lower, "remote:") then
            give back {ok: yes, store: {kind: "remote", base: text.slice(so_clean, 7, length(so_clean) - 7), mirror: nothing, root: "", list_dir: "", list_prefix: ""}, message: ""}
        end
        if starts_with(so_lower, "http://") or starts_with(so_lower, "https://") then
            give back {ok: yes, store: {kind: "remote", base: so_clean, mirror: nothing, root: "", list_dir: "", list_prefix: ""}, message: ""}
        end
        if starts_with(so_lower, "local:") then
            set so_clean to text.slice(so_clean, 6, length(so_clean) - 6)
        end
        if is_directory(so_clean) then
            give back {ok: yes, store: {kind: "local", base: so_clean, mirror: nothing, root: so_clean, list_dir: so_clean, list_prefix: ""}, message: ""}
        end
        set so_parent to path.parent(so_clean)
        if so_parent is nothing then
            set so_parent to "."
        end
        give back {ok: yes, store: {kind: "local", base: so_clean, mirror: nothing, root: so_clean, list_dir: so_parent, list_prefix: to_text(path.filename(so_clean)) + "-"}, message: ""}
    end

    to open_remote_store(ors_base, ors_mirror_uri)
        set ors_store to {kind: "remote", base: ors_base, mirror: nothing, root: "", list_dir: "", list_prefix: ""}
        if ors_mirror_uri is not nothing and ors_mirror_uri is not "" then
            set ors_mirror to store_open(ors_mirror_uri)
            if ors_mirror.ok is yes then
                set ors_store.mirror to ors_mirror.store
            end
        end
        give back {ok: yes, store: ors_store, message: ""}
    end

    to store_key_path(skp_store, skp_key)
        if skp_store.root is "" then
            give back skp_key
        end
        if skp_store.list_prefix is "" then
            give back path.join(skp_store.root, skp_key)
        end
        give back skp_store.root + "-" + skp_key
    end

    to remote_url(ru_base, ru_key)
        if ends_with(ru_base, "/") then
            give back ru_base + ru_key
        end
        give back ru_base + "/" + ru_key
    end

    to store_get(sg_store, sg_key)
        if sg_store.kind is "remote" then
            if sg_store.mirror is not nothing then
                give back store_get(sg_store.mirror, sg_key)
            end
            try
                set sg_body to network.get(remote_url(sg_store.base, sg_key))
                if sg_body is "" then
                    give back {ok: yes, found: no, text: "", message: ""}
                end
                give back {ok: yes, found: yes, text: sg_body, message: ""}
            catch sg_error
                give back {ok: no, found: no, text: "", message: "Remote read failed for " + sg_key + "."}
            end
        end
        set sg_path to store_key_path(sg_store, sg_key)
        if files.exists(sg_path) is no then
            give back {ok: yes, found: no, text: "", message: ""}
        end
        try
            give back {ok: yes, found: yes, text: files.read(sg_path), message: ""}
        catch sg_read_error
            give back {ok: no, found: no, text: "", message: "Cannot read " + sg_path + "."}
        end
    end

    to store_put(sp_store, sp_key, sp_text)
        if sp_store.kind is "remote" then
            if sp_store.mirror is not nothing then
                give back store_put(sp_store.mirror, sp_key, sp_text)
            end
            try
                network.post(remote_url(sp_store.base, sp_key), sp_text)
                give back {ok: yes, message: ""}
            catch sp_remote_error
                give back {ok: no, message: "Remote write failed for " + sp_key + "."}
            end
        end
        set sp_path to store_key_path(sp_store, sp_key)
        try
            files.write(sp_path, sp_text)
            give back {ok: yes, message: ""}
        catch sp_write_error
            give back {ok: no, message: "Cannot write " + sp_path + "."}
        end
    end

    to store_delete(sd_store, sd_key)
        if sd_store.kind is "remote" then
            if sd_store.mirror is not nothing then
                give back store_delete(sd_store.mirror, sd_key)
            end
            try
                network.post(remote_url(sd_store.base, "delete/" + sd_key), "")
                give back {ok: yes, removed: yes, message: ""}
            catch sd_remote_error
                give back {ok: no, removed: no, message: "Remote delete failed for " + sd_key + "."}
            end
        end
        set sd_path to store_key_path(sd_store, sd_key)
        if files.exists(sd_path) is no then
            give back {ok: yes, removed: no, message: ""}
        end
        try
            files.delete(sd_path)
            give back {ok: yes, removed: yes, message: ""}
        catch sd_delete_error
            give back {ok: no, removed: no, message: "Cannot delete " + sd_path + "."}
        end
    end

    to store_has(sh_store, sh_key)
        set sh_result to store_get(sh_store, sh_key)
        give back sh_result.ok is yes and sh_result.found is yes
    end

    to store_list(sl_store, sl_prefix)
        if sl_store.kind is "remote" then
            if sl_store.mirror is not nothing then
                return store_list(sl_store.mirror, sl_prefix)
            end
            give back {ok: no, keys: [], message: "Remote stores cannot be listed without a manifest."}
        end
        set sl_names to []
        try
            set sl_names to path.list(sl_store.list_dir)
        catch sl_list_error
            give back {ok: no, keys: [], message: "Cannot list " + sl_store.list_dir + "."}
        end
        set sl_keys to []
        for each sl_name in sort(sl_names)
            set sl_keep to no
            set sl_key to sl_name
            if sl_store.list_prefix is "" then
                set sl_keep to yes
            else if starts_with(sl_name, sl_store.list_prefix) then
                set sl_keep to yes
                set sl_key to text.slice(sl_name, length(sl_store.list_prefix), length(sl_name) - length(sl_store.list_prefix))
            end
            if sl_keep is yes and starts_with(sl_key, sl_prefix) then
                append("sl_keys", sl_key)
            end
        end
        give back {ok: yes, keys: sl_keys, message: ""}
    end

    to store_clear(sc_store)
        set sc_listed to store_list(sc_store, "")
        if sc_listed.ok is no then
            give back {ok: no, removed: 0, message: sc_listed.message}
        end
        set sc_removed to 0
        for each sc_key in sc_listed.keys
            set sc_deleted to store_delete(sc_store, sc_key)
            if sc_deleted.ok is yes and sc_deleted.removed is yes then
                set sc_removed to sc_removed + 1
            end
        end
        give back {ok: yes, removed: sc_removed, message: ""}
    end

    // ---- Repository metadata and lifecycle --------------------------------

    to empty_index()
        give back {version: FORMAT_VERSION, chunks: []}
    end

    to empty_snapshots()
        give back {version: FORMAT_VERSION, ids: []}
    end

    to option_get(og_options, og_name, og_default)
        if og_options is nothing then
            give back og_default
        end
        if not is_record(og_options) then
            give back og_default
        end
        set og_value to nothing
        if og_name is "salt" then
            set og_value to og_options.salt
        else if og_name is "iterations" then
            set og_value to og_options.iterations
        else if og_name is "master_key" then
            set og_value to og_options.master_key
        else if og_name is "chunker" then
            set og_value to og_options.chunker
        else if og_name is "created" then
            set og_value to og_options.created
        else if og_name is "excludes" then
            set og_value to og_options.excludes
        else if og_name is "min" then
            set og_value to og_options.min
        else if og_name is "max" then
            set og_value to og_options.max
        else if og_name is "divisor" then
            set og_value to og_options.divisor
        else if og_name is "dry_run" then
            set og_value to og_options.dry_run
        else if og_name is "time" then
            set og_value to og_options.time
        else if og_name is "parent" then
            set og_value to og_options.parent
        else if og_name is "host" then
            set og_value to og_options.host
        else if og_name is "tags" then
            set og_value to og_options.tags
        else if og_name is "flat" then
            set og_value to og_options.flat
        else if og_name is "keep_file" then
            set og_value to og_options.keep_file
        end
        if og_value is nothing then
            give back og_default
        end
        give back og_value
    end

    to init_repo(ir_store, ir_password, ir_options)
        if not is_text(ir_password) then
            give back {ok: no, repo: nothing, message: "Password must be text."}
        end
        if store_has(ir_store, CONFIG_KEY) then
            give back {ok: no, repo: nothing, message: "Repository already exists."}
        end
        set ir_salt to option_get(ir_options, "salt", random_hex(32))
        set ir_iterations to floor(option_get(ir_options, "iterations", DEFAULT_ITERATIONS))
        if ir_iterations < 1 then
            set ir_iterations to 1
        end
        set ir_master to option_get(ir_options, "master_key", random_hex(64))
        set ir_chunker to option_get(ir_options, "chunker", default_chunker())
        set ir_created to option_get(ir_options, "created", time.now().seconds)
        set ir_kek to derive_key(ir_password, ir_salt, ir_iterations)
        set ir_key_nonce to slice_hex(hash.sha256("app-restic:config:" + ir_salt), 0, 32)
        set ir_config to {version: FORMAT_VERSION, repo_id: slice_hex(hash.sha256("app-restic:repo:" + ir_salt + ":" + ir_master), 0, 32), salt: ir_salt, iterations: ir_iterations, key: seal_with_nonce(ir_kek, ir_master, ir_key_nonce), check: seal_with_nonce(ir_kek, CHECK_PLAINTEXT, CHECK_NONCE), chunker: ir_chunker, created: ir_created}
        set ir_index to empty_index()
        set ir_snapshots to empty_snapshots()
        set ir_index_written to store_put(ir_store, INDEX_KEY, json.stringify(ir_index))
        if ir_index_written.ok is no then
            give back {ok: no, repo: nothing, message: ir_index_written.message}
        end
        set ir_snapshots_written to store_put(ir_store, SNAPSHOTS_KEY, json.stringify(ir_snapshots))
        if ir_snapshots_written.ok is no then
            give back {ok: no, repo: nothing, message: ir_snapshots_written.message}
        end
        set ir_config_written to store_put(ir_store, CONFIG_KEY, json.stringify(ir_config))
        if ir_config_written.ok is no then
            give back {ok: no, repo: nothing, message: ir_config_written.message}
        end
        give back {ok: yes, repo: {store: ir_store, config: ir_config, master_key: ir_master, index: ir_index, snapshots: ir_snapshots}, message: ""}
    end

    to load_index(li_repo)
        set li_read to store_get(li_repo.store, INDEX_KEY)
        if li_read.ok is no or li_read.found is no then
            give back {ok: no, index: empty_index(), message: "Repository index is missing."}
        end
        set li_parsed to nothing
        try
            set li_parsed to json.parse(li_read.text)
        catch li_parse_error
            give back {ok: no, index: empty_index(), message: "Repository index is not valid JSON."}
        end
        if not is_record(li_parsed) then
            give back {ok: no, index: empty_index(), message: "Repository index is malformed."}
        end
        if li_parsed.version is not FORMAT_VERSION then
            give back {ok: no, index: empty_index(), message: "Unsupported index version."}
        end
        if not is_list(li_parsed.chunks) then
            give back {ok: no, index: empty_index(), message: "Repository index has no chunk list."}
        end
        give back {ok: yes, index: {version: FORMAT_VERSION, chunks: li_parsed.chunks}, message: ""}
    end

    to load_snapshots(ls_repo)
        set ls_read to store_get(ls_repo.store, SNAPSHOTS_KEY)
        if ls_read.ok is no or ls_read.found is no then
            give back {ok: no, snapshots: empty_snapshots(), message: "Snapshot list is missing."}
        end
        set ls_parsed to nothing
        try
            set ls_parsed to json.parse(ls_read.text)
        catch ls_parse_error
            give back {ok: no, snapshots: empty_snapshots(), message: "Snapshot list is not valid JSON."}
        end
        if not is_record(ls_parsed) or not is_list(ls_parsed.ids) then
            give back {ok: no, snapshots: empty_snapshots(), message: "Snapshot list is malformed."}
        end
        give back {ok: yes, snapshots: {version: FORMAT_VERSION, ids: ls_parsed.ids}, message: ""}
    end

    to save_index(si_repo)
        give back store_put(si_repo.store, INDEX_KEY, json.stringify(si_repo.index))
    end

    to save_snapshots(ss_repo)
        give back store_put(ss_repo.store, SNAPSHOTS_KEY, json.stringify(ss_repo.snapshots))
    end

    to open_repo(opr_store, opr_password)
        set opr_read to store_get(opr_store, CONFIG_KEY)
        if opr_read.ok is no then
            give back {ok: no, repo: nothing, message: opr_read.message}
        end
        if opr_read.found is no then
            give back {ok: no, repo: nothing, message: "Repository not found. Run init first."}
        end
        set opr_config to nothing
        try
            set opr_config to json.parse(opr_read.text)
        catch opr_parse_error
            give back {ok: no, repo: nothing, message: "Repository config is not valid JSON."}
        end
        if not is_record(opr_config) then
            give back {ok: no, repo: nothing, message: "Repository config is malformed."}
        end
        if opr_config.version is not FORMAT_VERSION then
            give back {ok: no, repo: nothing, message: "Unsupported repository version."}
        end
        set opr_kek to derive_key(opr_password, opr_config.salt, opr_config.iterations)
        set opr_opened to open(opr_kek, opr_config.key)
        if opr_opened.ok is no then
            give back {ok: no, repo: nothing, message: "Wrong password or corrupted repository."}
        end
        set opr_check to open(opr_kek, opr_config.check)
        if opr_check.ok is no or opr_check.value is not CHECK_PLAINTEXT then
            give back {ok: no, repo: nothing, message: "Repository check failed."}
        end
        set opr_loaded_index to load_index({store: opr_store, config: opr_config, master_key: opr_opened.value, index: empty_index(), snapshots: empty_snapshots()})
        if opr_loaded_index.ok is no then
            give back {ok: no, repo: nothing, message: opr_loaded_index.message}
        end
        set opr_loaded_snapshots to load_snapshots({store: opr_store, config: opr_config, master_key: opr_opened.value, index: opr_loaded_index.index, snapshots: empty_snapshots()})
        if opr_loaded_snapshots.ok is no then
            give back {ok: no, repo: nothing, message: opr_loaded_snapshots.message}
        end
        give back {ok: yes, repo: {store: opr_store, config: opr_config, master_key: opr_opened.value, index: opr_loaded_index.index, snapshots: opr_loaded_snapshots.snapshots}, message: ""}
    end

    to remove_repo(rr_store)
        give back store_clear(rr_store)
    end

    // ---- Chunk index helpers ----------------------------------------------

    to index_find(ixf_index, ixf_id)
        for each ixf_chunk in ixf_index.chunks
            if ixf_chunk.id is ixf_id then
                give back {found: yes, chunk: ixf_chunk}
            end
        end
        give back {found: no, chunk: nothing}
    end

    to index_add(ixa_index, ixa_id, ixa_size)
        if index_find(ixa_index, ixa_id).found is yes then
            give back ixa_index
        end
        give back {version: FORMAT_VERSION, chunks: push(ixa_index.chunks, {id: ixa_id, size: ixa_size})}
    end

    to index_remove(ixr_index, ixr_id)
        set ixr_chunks to []
        for each ixr_chunk in ixr_index.chunks
            if ixr_chunk.id is not ixr_id then
                append("ixr_chunks", ixr_chunk)
            end
        end
        give back {version: FORMAT_VERSION, chunks: ixr_chunks}
    end

    to list_add_unique(lau_list, lau_value)
        for each lau_item in lau_list
            if lau_item is lau_value then
                give back lau_list
            end
        end
        give back push(lau_list, lau_value)
    end

    to list_contains(lc_list, lc_value)
        for each lc_item in lc_list
            if lc_item is lc_value then
                give back yes
            end
        end
        give back no
    end

    to chunk_key(ck_id)
        give back "chunk-" + ck_id
    end

    to snapshot_key(sk_id)
        give back "snapshot-" + sk_id
    end

    // ---- Source collection ------------------------------------------------

    to path_excluded(pe_path, pe_full, pe_patterns)
        for each pe_pattern in pe_patterns
            if contains(pe_path, pe_pattern) or contains(pe_full, pe_pattern) then
                give back yes
            end
        end
        give back no
    end

    to collect_source_files(csf_sources, csf_excludes)
        set csf_entries to []
        for each csf_source in csf_sources
            if files.exists(csf_source) is no then
                give back {ok: no, entries: [], message: "Backup source not found: " + csf_source}
            end
            if is_directory(csf_source) then
                set csf_stack to [{dir: csf_source, rel: ""}]
                while length(csf_stack) > 0
                    set csf_frame to csf_stack[length(csf_stack) - 1]
                    set csf_stack to skip(csf_stack, length(csf_stack) - 1)
                    set csf_names to []
                    try
                        set csf_names to sort(path.list(csf_frame.dir))
                    catch csf_list_error
                        set csf_names to []
                    end
                    for each csf_name in csf_names
                        set csf_full to to_text(path.join(csf_frame.dir, csf_name))
                        set csf_rel to csf_name
                        if csf_frame.rel is not "" then
                            set csf_rel to csf_frame.rel + "/" + csf_name
                        end
                        if is_directory(csf_full) then
                            append("csf_stack", {dir: csf_full, rel: csf_rel})
                        else if path_excluded(csf_rel, csf_full, csf_excludes) is no then
                            append("csf_entries", {path: csf_rel, source: csf_full})
                        end
                    end
                end
            else
                set csf_name to path.filename(csf_source)
                if csf_name is nothing then
                    set csf_name to csf_source
                end
                if path_excluded(to_text(csf_name), csf_source, csf_excludes) is no then
                    append("csf_entries", {path: to_text(csf_name), source: csf_source})
                end
            end
        end
        set csf_sorted to sort(csf_entries, "path")
        set csf_seen to []
        for each csf_entry in csf_sorted
            if list_contains(csf_seen, csf_entry.path) then
                give back {ok: no, entries: [], message: "Duplicate backup path: " + csf_entry.path}
            end
            set csf_seen to push(csf_seen, csf_entry.path)
        end
        give back {ok: yes, entries: csf_sorted, message: ""}
    end

    // ---- Snapshots --------------------------------------------------------

    to snapshot_unsigned(su_snapshot)
        give back {version: su_snapshot.version, parent: su_snapshot.parent, time: su_snapshot.time, host: su_snapshot.host, tags: su_snapshot.tags, paths: su_snapshot.paths, summary: su_snapshot.summary, files: su_snapshot.files}
    end

    to snapshot_digest(sd_snapshot)
        give back hash.sha256(json.stringify(snapshot_unsigned(sd_snapshot)))
    end

    to load_snapshot(lsr_repo, lsr_id)
        set lsr_read to store_get(lsr_repo.store, snapshot_key(lsr_id))
        if lsr_read.ok is no or lsr_read.found is no then
            give back {ok: no, snapshot: nothing, message: "Snapshot not found: " + lsr_id}
        end
        set lsr_opened to open(lsr_repo.master_key, lsr_read.text)
        if lsr_opened.ok is no then
            give back {ok: no, snapshot: nothing, message: "Cannot decrypt snapshot " + lsr_id + "."}
        end
        set lsr_snapshot to nothing
        try
            set lsr_snapshot to json.parse(lsr_opened.value)
        catch lsr_parse_error
            give back {ok: no, snapshot: nothing, message: "Snapshot is not valid JSON: " + lsr_id}
        end
        if not is_record(lsr_snapshot) then
            give back {ok: no, snapshot: nothing, message: "Snapshot is malformed: " + lsr_id}
        end
        if snapshot_digest(lsr_snapshot) is not lsr_snapshot.id then
            give back {ok: no, snapshot: nothing, message: "Snapshot id does not match its content: " + lsr_id}
        end
        give back {ok: yes, snapshot: lsr_snapshot, message: ""}
    end

    to backup(bk_repo, bk_sources, bk_options)
        set bk_collected to collect_source_files(bk_sources, option_get(bk_options, "excludes", []))
        if bk_collected.ok is no then
            give back {ok: no, repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_collected.message], message: bk_collected.message}
        end
        set bk_chunker to bk_repo.config.chunker
        set bk_min to option_get(bk_options, "min", bk_chunker.min)
        set bk_max to option_get(bk_options, "max", bk_chunker.max)
        set bk_divisor to option_get(bk_options, "divisor", bk_chunker.divisor)
        set bk_index to bk_repo.index
        set bk_files to []
        set bk_errors to []
        set bk_total_bytes to 0
        set bk_total_chunks to 0
        set bk_new_chunks to []
        set bk_dry to option_get(bk_options, "dry_run", no)
        for each bk_entry in bk_collected.entries
            set bk_text to ""
            set bk_read_ok to yes
            try
                set bk_text to files.read(bk_entry.source)
            catch bk_read_error
                set bk_read_ok to no
                append("bk_errors", "Cannot read " + bk_entry.source + " (binary or unreadable files are not supported).")
            end
            if bk_read_ok is yes then
                set bk_data to bytes.from_text(bk_text)
                set bk_chunks to chunk_bytes(bk_data, bk_min, bk_max, bk_divisor)
                set bk_file_chunks to []
                for each bk_chunk in bk_chunks
                    set bk_found to index_find(bk_index, bk_chunk.id)
                    if bk_found.found is no then
                        if store_has(bk_repo.store, chunk_key(bk_chunk.id)) is no then
                            if bk_dry is no then
                                set bk_written to store_put(bk_repo.store, chunk_key(bk_chunk.id), seal_bytes_with_nonce(bk_repo.master_key, bk_chunk.data, chunk_nonce(bk_chunk.id)))
                                if bk_written.ok is no then
                                    append("bk_errors", bk_written.message)
                                end
                            end
                            set bk_new_chunks to push(bk_new_chunks, bk_chunk.id)
                        end
                        set bk_index to index_add(bk_index, bk_chunk.id, bk_chunk.size)
                    end
                    append("bk_file_chunks", {id: bk_chunk.id, size: bk_chunk.size})
                    set bk_total_chunks to bk_total_chunks + 1
                end
                append("bk_files", {path: bk_entry.path, size: length(bk_data), chunks: bk_file_chunks})
                set bk_total_bytes to bk_total_bytes + length(bk_data)
            end
        end
        if length(bk_errors) > 0 then
            give back {ok: no, repo: bk_repo, snapshot: nothing, summary: nothing, errors: bk_errors, message: join(bk_errors, " ")}
        end
        set bk_time to option_get(bk_options, "time", time.now().seconds)
        set bk_snapshot to {version: FORMAT_VERSION, id: "", parent: option_get(bk_options, "parent", nothing), time: bk_time, host: option_get(bk_options, "host", DEFAULT_HOST), tags: option_get(bk_options, "tags", []), paths: bk_sources, summary: {files: length(bk_files), bytes: bk_total_bytes, chunks: bk_total_chunks, new_chunks: length(bk_new_chunks)}, files: bk_files}
        set bk_id to snapshot_digest(bk_snapshot)
        set bk_snapshot.id to bk_id
        if bk_dry is no then
            set bk_repo.index to bk_index
            set bk_index_written to save_index(bk_repo)
            if bk_index_written.ok is no then
                give back {ok: no, repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_index_written.message], message: bk_index_written.message}
            end
            set bk_snapshot_written to store_put(bk_repo.store, snapshot_key(bk_id), seal_with_nonce(bk_repo.master_key, json.stringify(bk_snapshot), snapshot_nonce(bk_id)))
            if bk_snapshot_written.ok is no then
                give back {ok: no, repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_snapshot_written.message], message: bk_snapshot_written.message}
            end
            set bk_repo.snapshots to {version: FORMAT_VERSION, ids: list_add_unique(bk_repo.snapshots.ids, bk_id)}
            set bk_snapshots_written to save_snapshots(bk_repo)
            if bk_snapshots_written.ok is no then
                give back {ok: no, repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_snapshots_written.message], message: bk_snapshots_written.message}
            end
        end
        give back {ok: yes, repo: bk_repo, snapshot: bk_snapshot, summary: bk_snapshot.summary, errors: [], message: ""}
    end

    to list_snapshots(lsn_repo)
        set lsn_snapshots to []
        for each lsn_id in lsn_repo.snapshots.ids
            set lsn_loaded to load_snapshot(lsn_repo, lsn_id)
            if lsn_loaded.ok is no then
                give back {ok: no, snapshots: [], message: lsn_loaded.message}
            end
            append("lsn_snapshots", lsn_loaded.snapshot)
        end
        set lsn_sorted to sort(lsn_snapshots, "time")
        give back {ok: yes, snapshots: lsn_sorted, message: ""}
    end

    to find_file(ff_files, ff_path)
        for each ff_file in ff_files
            if ff_file.path is ff_path then
                give back {found: yes, file: ff_file}
            end
        end
        give back {found: no, file: nothing}
    end

    to file_digest(fd_file)
        give back hash.sha256(json.stringify(fd_file.chunks)) + ":" + to_text(fd_file.size)
    end

    to restore_snapshot(rs_repo, rs_id, rs_target, rs_options)
        if is_directory(rs_target) is no then
            give back {ok: no, restored: [], errors: ["Restore target is not an existing directory: " + rs_target], message: "Restore target is not an existing directory."}
        end
        set rs_loaded to load_snapshot(rs_repo, rs_id)
        if rs_loaded.ok is no then
            give back {ok: no, restored: [], errors: [rs_loaded.message], message: rs_loaded.message}
        end
        set rs_flat to option_get(rs_options, "flat", no)
        set rs_restored to []
        set rs_errors to []
        for each rs_file in rs_loaded.snapshot.files
            set rs_name to rs_file.path
            if rs_flat is yes then
                set rs_name to to_text(path.filename(rs_file.path))
            end
            set rs_out to to_text(path.join(rs_target, rs_name))
            set rs_parent to path.parent(rs_out)
            set rs_ready to yes
            if rs_parent is not nothing and files.exists(rs_parent) is no then
                append("rs_errors", "Missing directory for " + rs_name + ". Redblue has no mkdir API.")
                set rs_ready to no
            end
            if rs_ready is yes then
                set rs_data to []
                set rs_chunk_ok to yes
                for each rs_chunk in rs_file.chunks
                    set rs_read to store_get(rs_repo.store, chunk_key(rs_chunk.id))
                    if rs_read.ok is no or rs_read.found is no then
                        append("rs_errors", "Missing chunk " + rs_chunk.id + " for " + rs_name + ".")
                        set rs_chunk_ok to no
                    else
                        set rs_opened to open_bytes(rs_repo.master_key, rs_read.text)
                        if rs_opened.ok is no then
                            append("rs_errors", "Cannot decrypt chunk " + rs_chunk.id + " for " + rs_name + ".")
                            set rs_chunk_ok to no
                        else
                            set rs_data to chain(rs_data, rs_opened.value)
                        end
                    end
                end
                if rs_chunk_ok is yes then
                    try
                        files.write(rs_out, bytes.text(rs_data))
                        append("rs_restored", rs_out)
                    catch rs_write_error
                        append("rs_errors", "Cannot write " + rs_out + ".")
                    end
                end
            end
        end
        if length(rs_errors) > 0 then
            give back {ok: no, restored: rs_restored, errors: rs_errors, message: join(rs_errors, " ")}
        end
        give back {ok: yes, restored: rs_restored, errors: [], message: ""}
    end

    to check_repo(ck_repo)
        set ck_errors to []
        set ck_chunks to 0
        set ck_snapshots to 0
        for each ck_chunk in ck_repo.index.chunks
            set ck_read to store_get(ck_repo.store, chunk_key(ck_chunk.id))
            if ck_read.ok is no or ck_read.found is no then
                append("ck_errors", "Missing chunk " + ck_chunk.id + ".")
            else
                set ck_opened to open_bytes(ck_repo.master_key, ck_read.text)
                if ck_opened.ok is no then
                    append("ck_errors", "Cannot decrypt chunk " + ck_chunk.id + ".")
                else if hash.sha256(ck_opened.value) is not ck_chunk.id then
                    append("ck_errors", "Chunk content does not match id " + ck_chunk.id + ".")
                else if length(ck_opened.value) is not ck_chunk.size then
                    append("ck_errors", "Chunk size does not match index for " + ck_chunk.id + ".")
                else
                    set ck_chunks to ck_chunks + 1
                end
            end
        end
        for each ck_id in ck_repo.snapshots.ids
            set ck_loaded to load_snapshot(ck_repo, ck_id)
            if ck_loaded.ok is no then
                append("ck_errors", ck_loaded.message)
            else
                set ck_snapshots to ck_snapshots + 1
                for each ck_file in ck_loaded.snapshot.files
                    for each ck_ref in ck_file.chunks
                        if index_find(ck_repo.index, ck_ref.id).found is no then
                            append("ck_errors", "Snapshot " + ck_id + " references missing index entry " + ck_ref.id + ".")
                        end
                    end
                end
            end
        end
        give back {ok: length(ck_errors) is 0, chunks: ck_chunks, snapshots: ck_snapshots, errors: ck_errors, message: ""}
    end

    to referenced_chunks(rc_repo)
        set rc_refs to []
        set rc_error to ""
        for each rc_id in rc_repo.snapshots.ids
            set rc_loaded to load_snapshot(rc_repo, rc_id)
            if rc_loaded.ok is no then
                set rc_error to rc_loaded.message
            else
                for each rc_file in rc_loaded.snapshot.files
                    for each rc_chunk in rc_file.chunks
                        set rc_refs to list_add_unique(rc_refs, rc_chunk.id)
                    end
                end
            end
        end
        give back {ok: rc_error is "", refs: rc_refs, message: rc_error}
    end

    to prune_repo(pr_repo)
        set pr_refs to referenced_chunks(pr_repo)
        if pr_refs.ok is no then
            give back {ok: no, repo: pr_repo, removed: 0, kept: 0, message: pr_refs.message}
        end
        set pr_kept to []
        set pr_removed to 0
        set pr_errors to []
        for each pr_chunk in pr_repo.index.chunks
            if list_contains(pr_refs.refs, pr_chunk.id) then
                append("pr_kept", pr_chunk)
            else
                set pr_deleted to store_delete(pr_repo.store, chunk_key(pr_chunk.id))
                if pr_deleted.ok is no then
                    append("pr_errors", pr_deleted.message)
                else
                    set pr_removed to pr_removed + 1
                end
            end
        end
        if length(pr_errors) > 0 then
            give back {ok: no, repo: pr_repo, removed: pr_removed, kept: length(pr_kept), message: join(pr_errors, " ")}
        end
        set pr_repo.index to {version: FORMAT_VERSION, chunks: pr_kept}
        set pr_saved to save_index(pr_repo)
        if pr_saved.ok is no then
            give back {ok: no, repo: pr_repo, removed: pr_removed, kept: length(pr_kept), message: pr_saved.message}
        end
        give back {ok: yes, repo: pr_repo, removed: pr_removed, kept: length(pr_kept), message: ""}
    end

    to forget_snapshot(fs_repo, fs_id, fs_options)
        if list_contains(fs_repo.snapshots.ids, fs_id) is no then
            give back {ok: no, repo: fs_repo, message: "Snapshot not found: " + fs_id}
        end
        set fs_ids to []
        for each fs_existing in fs_repo.snapshots.ids
            if fs_existing is not fs_id then
                append("fs_ids", fs_existing)
            end
        end
        if option_get(fs_options, "keep_file", no) is no then
            set fs_deleted to store_delete(fs_repo.store, snapshot_key(fs_id))
            if fs_deleted.ok is no then
                give back {ok: no, repo: fs_repo, message: fs_deleted.message}
            end
        end
        set fs_repo.snapshots to {version: FORMAT_VERSION, ids: fs_ids}
        set fs_saved to save_snapshots(fs_repo)
        if fs_saved.ok is no then
            give back {ok: no, repo: fs_repo, message: fs_saved.message}
        end
        give back {ok: yes, repo: fs_repo, message: ""}
    end

    to stats_repo(st_repo)
        set st_snapshots to 0
        set st_files to 0
        set st_bytes to 0
        set st_errors to []
        for each st_id in st_repo.snapshots.ids
            set st_loaded to load_snapshot(st_repo, st_id)
            if st_loaded.ok is no then
                append("st_errors", st_loaded.message)
            else
                set st_snapshots to st_snapshots + 1
                set st_files to st_files + st_loaded.snapshot.summary.files
                set st_bytes to st_bytes + st_loaded.snapshot.summary.bytes
            end
        end
        set st_chunk_bytes to 0
        for each st_chunk in st_repo.index.chunks
            set st_chunk_bytes to st_chunk_bytes + st_chunk.size
        end
        give back {ok: length(st_errors) is 0, snapshots: st_snapshots, files: st_files, bytes: st_bytes, chunks: length(st_repo.index.chunks), chunk_bytes: st_chunk_bytes, errors: st_errors, repo_id: st_repo.config.repo_id, message: ""}
    end

    to diff_snapshots(df_repo, df_first_id, df_second_id)
        set df_first to load_snapshot(df_repo, df_first_id)
        if df_first.ok is no then
            give back {ok: no, added: [], removed: [], changed: [], message: df_first.message}
        end
        set df_second to load_snapshot(df_repo, df_second_id)
        if df_second.ok is no then
            give back {ok: no, added: [], removed: [], changed: [], message: df_second.message}
        end
        set df_added to []
        set df_removed to []
        set df_changed to []
        for each df_file in df_second.snapshot.files
            set df_old to find_file(df_first.snapshot.files, df_file.path)
            if df_old.found is no then
                append("df_added", df_file.path)
            else if file_digest(df_old.file) is not file_digest(df_file) then
                append("df_changed", df_file.path)
            end
        end
        for each df_file in df_first.snapshot.files
            if find_file(df_second.snapshot.files, df_file.path).found is no then
                append("df_removed", df_file.path)
            end
        end
        give back {ok: yes, added: sort(df_added), removed: sort(df_removed), changed: sort(df_changed), message: ""}
    end

    to find_files(ff_repo, ff_pattern)
        set ffr_results to []
        set ffr_lower to lowercase(ff_pattern)
        set ffr_errors to []
        for each ffr_id in ff_repo.snapshots.ids
            set ffr_loaded to load_snapshot(ff_repo, ffr_id)
            if ffr_loaded.ok is no then
                append("ffr_errors", ffr_loaded.message)
            else
                for each ffr_file in ffr_loaded.snapshot.files
                    if contains(lowercase(ffr_file.path), ffr_lower) then
                        append("ffr_results", {snapshot: ffr_id, path: ffr_file.path, size: ffr_file.size})
                    end
                end
            end
        end
        set ffr_sorted to sort(ffr_results, "path")
        give back {ok: length(ffr_errors) is 0, files: ffr_sorted, errors: ffr_errors, message: ""}
    end

    to cat_chunk(cc_repo, cc_id)
        set cc_read to store_get(cc_repo.store, chunk_key(cc_id))
        if cc_read.ok is no or cc_read.found is no then
            give back {ok: no, value: nothing, message: "Chunk not found: " + cc_id}
        end
        set cc_opened to open_bytes(cc_repo.master_key, cc_read.text)
        if cc_opened.ok is no then
            give back {ok: no, value: nothing, message: cc_opened.error}
        end
        give back {ok: yes, value: bytes.text(cc_opened.value), message: ""}
    end

    to cat_snapshot(cs_repo, cs_id)
        set cs_loaded to load_snapshot(cs_repo, cs_id)
        if cs_loaded.ok is no then
            give back {ok: no, value: nothing, message: cs_loaded.message}
        end
        give back {ok: yes, value: json.stringify(cs_loaded.snapshot), message: ""}
    end

    // ---- CLI --------------------------------------------------------------

    to usage()
        set us_lines to ["app-restic - encrypted, deduplicated backups with local and remote repositories", "", "Usage:", "  rb run src/app-restic.rb --repo URI --password PW <command> [options]", "  rb run src/app-restic.rb --help", "", "Global options:", "  --repo URI, -r URI       local:DIR or remote:http://host/repo", "  --password PW, -p PW     repository password", "  --password-file FILE     read the password from FILE", "", "Commands:", "  init                     create a repository", "  backup PATH...           snapshot files and directories", "  snapshots                list snapshots", "  ls SNAPSHOT              list files in a snapshot", "  restore SNAPSHOT --target DIR [--flat]", "  check                    verify chunk and snapshot integrity", "  forget SNAPSHOT [--prune] [--keep-file]", "  prune                    delete unreferenced chunks", "  stats                    show repository statistics", "  find PATTERN             find files across snapshots", "  diff SNAP1 SNAP2         compare two snapshots", "  cat chunk ID | cat snapshot ID", "  help                     show this help", "", "Backup options:", "  --tag TAG                attach a tag (repeatable)", "  --host NAME              host label (default: localhost)", "  --time SECONDS           snapshot time", "  --parent ID              parent snapshot id", "  --exclude TEXT           skip paths containing TEXT (repeatable)", "  --dry-run                compute without writing", "", "Local repositories may be an existing directory or a file prefix.", "Redblue has no mkdir or binary file reader, so nested restore targets and", "files that are not valid UTF-8 must already exist or are refused."]
        give back join(us_lines, "\n")
    end

    to command_error(ce_message)
        give back {ok: no, output: "", message: ce_message}
    end

    to command_success(cs_output)
        give back {ok: yes, output: cs_output, message: ""}
    end

    to parse_init_options(pi_arguments)
        set pi_options to {}
        set pi_i to 0
        while pi_i < length(pi_arguments)
            set pi_token to pi_arguments[pi_i]
            if pi_token is "--iterations" and pi_i + 1 < length(pi_arguments) then
                set pi_options.iterations to to_number(pi_arguments[pi_i + 1])
                set pi_i to pi_i + 2
            else if pi_token is "--salt" and pi_i + 1 < length(pi_arguments) then
                set pi_options.salt to pi_arguments[pi_i + 1]
                set pi_i to pi_i + 2
            else if pi_token is "--master-key" and pi_i + 1 < length(pi_arguments) then
                set pi_options.master_key to pi_arguments[pi_i + 1]
                set pi_i to pi_i + 2
            else if pi_token is "--created" and pi_i + 1 < length(pi_arguments) then
                set pi_options.created to to_number(pi_arguments[pi_i + 1])
                set pi_i to pi_i + 2
            else
                give back {ok: no, options: {}, message: "Unknown init option: " + pi_token}
            end
        end
        give back {ok: yes, options: pi_options, message: ""}
    end

    to parse_backup_options(pb_arguments)
        set pb_options to {tags: [], excludes: [], host: DEFAULT_HOST, time: nothing, parent: nothing, dry_run: no}
        set pb_sources to []
        set pb_i to 0
        while pb_i < length(pb_arguments)
            set pb_token to pb_arguments[pb_i]
            if pb_token is "--tag" or pb_token is "-t" then
                if pb_i + 1 >= length(pb_arguments) then
                    give back {ok: no, sources: [], options: pb_options, message: pb_token + " needs a tag."}
                end
                set pb_options.tags to push(pb_options.tags, pb_arguments[pb_i + 1])
                set pb_i to pb_i + 2
            else if pb_token is "--host" then
                if pb_i + 1 >= length(pb_arguments) then
                    give back {ok: no, sources: [], options: pb_options, message: "--host needs a value."}
                end
                set pb_options.host to pb_arguments[pb_i + 1]
                set pb_i to pb_i + 2
            else if pb_token is "--time" then
                if pb_i + 1 >= length(pb_arguments) then
                    give back {ok: no, sources: [], options: pb_options, message: "--time needs a number."}
                end
                set pb_options.time to to_number(pb_arguments[pb_i + 1])
                set pb_i to pb_i + 2
            else if pb_token is "--parent" then
                if pb_i + 1 >= length(pb_arguments) then
                    give back {ok: no, sources: [], options: pb_options, message: "--parent needs an id."}
                end
                set pb_options.parent to pb_arguments[pb_i + 1]
                set pb_i to pb_i + 2
            else if pb_token is "--exclude" then
                if pb_i + 1 >= length(pb_arguments) then
                    give back {ok: no, sources: [], options: pb_options, message: "--exclude needs a value."}
                end
                set pb_options.excludes to push(pb_options.excludes, pb_arguments[pb_i + 1])
                set pb_i to pb_i + 2
            else if pb_token is "--dry-run" then
                set pb_options.dry_run to yes
                set pb_i to pb_i + 1
            else if pb_token is "--" then
                set pb_sources to chain(pb_sources, skip(pb_arguments, pb_i + 1))
                set pb_i to length(pb_arguments)
            else if starts_with(pb_token, "-") then
                give back {ok: no, sources: [], options: pb_options, message: "Unknown backup option: " + pb_token}
            else
                append("pb_sources", pb_token)
                set pb_i to pb_i + 1
            end
        end
        if length(pb_sources) is 0 then
            give back {ok: no, sources: [], options: pb_options, message: "backup needs at least one path."}
        end
        give back {ok: yes, sources: pb_sources, options: pb_options, message: ""}
    end

    to parse_restore_options(pr_arguments)
        if length(pr_arguments) < 1 then
            give back {ok: no, id: "", target: "", options: {}, message: "restore needs a snapshot id."}
        end
        set pr_options to {flat: no}
        set pr_target to ""
        set pr_i to 1
        while pr_i < length(pr_arguments)
            set pr_token to pr_arguments[pr_i]
            if pr_token is "--target" or pr_token is "-d" then
                if pr_i + 1 >= length(pr_arguments) then
                    give back {ok: no, id: pr_arguments[0], target: "", options: pr_options, message: "--target needs a directory."}
                end
                set pr_target to pr_arguments[pr_i + 1]
                set pr_i to pr_i + 2
            else if pr_token is "--flat" then
                set pr_options.flat to yes
                set pr_i to pr_i + 1
            else
                give back {ok: no, id: pr_arguments[0], target: pr_target, options: pr_options, message: "Unknown restore option: " + pr_token}
            end
        end
        if pr_target is "" then
            give back {ok: no, id: pr_arguments[0], target: "", options: pr_options, message: "restore needs --target DIR."}
        end
        give back {ok: yes, id: pr_arguments[0], target: pr_target, options: pr_options, message: ""}
    end

    to format_snapshot_line(fs_line)
        set fsl_tags to ""
        if length(fs_line.tags) > 0 then
            set fsl_tags to " [" + join(fs_line.tags, ",") + "]"
        end
        give back slice_hex(fs_line.id, 0, 12) + "  " + to_text(fs_line.time) + "  " + fs_line.host + fsl_tags + "  files: " + to_text(fs_line.summary.files) + " bytes: " + to_text(fs_line.summary.bytes)
    end

    to run_command(rc_arguments)
        set rc_repo_uri to ""
        set rc_password to ""
        set rc_password_file to ""
        set rc_rest to []
        set rc_i to 0
        while rc_i < length(rc_arguments)
            set rc_token to rc_arguments[rc_i]
            if rc_token is "--repo" or rc_token is "-r" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back command_error(rc_token + " needs a repository URI.")
                end
                set rc_repo_uri to rc_arguments[rc_i + 1]
                set rc_i to rc_i + 2
            else if rc_token is "--password" or rc_token is "-p" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back command_error(rc_token + " needs a password.")
                end
                set rc_password to rc_arguments[rc_i + 1]
                set rc_i to rc_i + 2
            else if rc_token is "--password-file" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back command_error("--password-file needs a path.")
                end
                set rc_password_file to rc_arguments[rc_i + 1]
                set rc_i to rc_i + 2
            else
                append("rc_rest", rc_token)
                set rc_i to rc_i + 1
            end
        end
        if rc_password_file is not "" then
            if files.exists(rc_password_file) is no then
                give back command_error("Password file not found: " + rc_password_file)
            end
            try
                set rc_password to trim(files.read(rc_password_file))
            catch rc_password_error
                give back command_error("Cannot read password file: " + rc_password_file)
            end
        end
        if length(rc_rest) is 0 then
            give back command_error("No command. Try 'help'.")
        end
        set rc_command to lowercase(rc_rest[0])
        set rc_args to skip(rc_rest, 1)
        if rc_command is "help" or rc_command is "--help" or rc_command is "-h" then
            give back command_success(usage())
        end
        if rc_repo_uri is "" then
            give back command_error("Missing --repo URI.")
        end
        set rc_opened_store to store_open(rc_repo_uri)
        if rc_opened_store.ok is no then
            give back command_error(rc_opened_store.message)
        end
        set rc_store to rc_opened_store.store
        if rc_command is "init" then
            set rc_init_parsed to parse_init_options(rc_args)
            if rc_init_parsed.ok is no then
                give back command_error(rc_init_parsed.message)
            end
            set rc_initialized to init_repo(rc_store, rc_password, rc_init_parsed.options)
            if rc_initialized.ok is no then
                give back command_error(rc_initialized.message)
            end
            give back command_success("Created restic repository " + rc_initialized.repo.config.repo_id + " at " + rc_repo_uri + ".")
        end
        if rc_password is "" then
            give back command_error("Missing --password or --password-file.")
        end
        set rc_opened_repo to open_repo(rc_store, rc_password)
        if rc_opened_repo.ok is no then
            give back command_error(rc_opened_repo.message)
        end
        set rc_repo to rc_opened_repo.repo
        if rc_command is "backup" then
            set rc_parsed to parse_backup_options(rc_args)
            if rc_parsed.ok is no then
                give back command_error(rc_parsed.message)
            end
            set rc_result to backup(rc_repo, rc_parsed.sources, rc_parsed.options)
            if rc_result.ok is no then
                give back command_error(rc_result.message)
            end
            set rc_summary to rc_result.summary
            give back command_success("snapshot " + rc_result.snapshot.id + " saved: " + to_text(rc_summary.files) + " files, " + to_text(rc_summary.bytes) + " bytes, " + to_text(rc_summary.new_chunks) + " new chunks.")
        end
        if rc_command is "snapshots" or rc_command is "snapshot" then
            set rc_listed to list_snapshots(rc_repo)
            if rc_listed.ok is no then
                give back command_error(rc_listed.message)
            end
            if length(rc_listed.snapshots) is 0 then
                give back command_success("No snapshots.")
            end
            set rc_lines to []
            for each rc_snapshot in rc_listed.snapshots
                append("rc_lines", format_snapshot_line(rc_snapshot))
            end
            give back command_success(join(rc_lines, "\n"))
        end
        if rc_command is "ls" then
            if length(rc_args) < 1 then
                give back command_error("ls needs a snapshot id.")
            end
            set rc_loaded to load_snapshot(rc_repo, rc_args[0])
            if rc_loaded.ok is no then
                give back command_error(rc_loaded.message)
            end
            set rc_lines to []
            for each rc_file in rc_loaded.snapshot.files
                append("rc_lines", to_text(rc_file.size) + "\t" + rc_file.path)
            end
            if length(rc_lines) is 0 then
                give back command_success("No files.")
            end
            give back command_success(join(rc_lines, "\n"))
        end
        if rc_command is "restore" then
            set rc_parsed to parse_restore_options(rc_args)
            if rc_parsed.ok is no then
                give back command_error(rc_parsed.message)
            end
            set rc_restored to restore_snapshot(rc_repo, rc_parsed.id, rc_parsed.target, rc_parsed.options)
            if rc_restored.ok is no then
                give back command_error(rc_restored.message)
            end
            give back command_success("Restored " + to_text(length(rc_restored.restored)) + " file(s) into " + rc_parsed.target + ".")
        end
        if rc_command is "check" then
            set rc_checked to check_repo(rc_repo)
            if rc_checked.ok is no then
                give back command_error("Check found " + to_text(length(rc_checked.errors)) + " error(s): " + join(rc_checked.errors, " "))
            end
            give back command_success("No errors: " + to_text(rc_checked.chunks) + " chunk(s), " + to_text(rc_checked.snapshots) + " snapshot(s) verified.")
        end
        if rc_command is "forget" then
            if length(rc_args) < 1 then
                give back command_error("forget needs a snapshot id.")
            end
            set rc_forget_options to {keep_file: no}
            set rc_prune to no
            set rc_i to 1
            while rc_i < length(rc_args)
                if rc_args[rc_i] is "--prune" then
                    set rc_prune to yes
                    set rc_i to rc_i + 1
                else if rc_args[rc_i] is "--keep-file" then
                    set rc_forget_options.keep_file to yes
                    set rc_i to rc_i + 1
                else
                    give back command_error("Unknown forget option: " + rc_args[rc_i])
                end
            end
            set rc_forgotten to forget_snapshot(rc_repo, rc_args[0], rc_forget_options)
            if rc_forgotten.ok is no then
                give back command_error(rc_forgotten.message)
            end
            if rc_prune is yes then
                set rc_pruned to prune_repo(rc_forgotten.repo)
                if rc_pruned.ok is no then
                    give back command_error(rc_pruned.message)
                end
                give back command_success("Forgot " + rc_args[0] + " and removed " + to_text(rc_pruned.removed) + " chunk(s).")
            end
            give back command_success("Forgot " + rc_args[0] + ".")
        end
        if rc_command is "prune" then
            set rc_pruned to prune_repo(rc_repo)
            if rc_pruned.ok is no then
                give back command_error(rc_pruned.message)
            end
            give back command_success("Removed " + to_text(rc_pruned.removed) + " unreferenced chunk(s), kept " + to_text(rc_pruned.kept) + ".")
        end
        if rc_command is "stats" then
            set rc_stats to stats_repo(rc_repo)
            if rc_stats.ok is no then
                give back command_error(join(rc_stats.errors, " "))
            end
            set rc_lines to ["repository: " + rc_stats.repo_id, "snapshots: " + to_text(rc_stats.snapshots), "files: " + to_text(rc_stats.files), "bytes: " + to_text(rc_stats.bytes), "chunks: " + to_text(rc_stats.chunks), "chunk bytes: " + to_text(rc_stats.chunk_bytes)]
            give back command_success(join(rc_lines, "\n"))
        end
        if rc_command is "find" then
            if length(rc_args) < 1 then
                give back command_error("find needs a pattern.")
            end
            set rc_found to find_files(rc_repo, rc_args[0])
            if rc_found.ok is no then
                give back command_error(join(rc_found.errors, " "))
            end
            if length(rc_found.files) is 0 then
                give back command_success("No matching files.")
            end
            set rc_lines to []
            for each rc_file in rc_found.files
                append("rc_lines", slice_hex(rc_file.snapshot, 0, 12) + "  " + rc_file.path)
            end
            give back command_success(join(rc_lines, "\n"))
        end
        if rc_command is "diff" then
            if length(rc_args) < 2 then
                give back command_error("diff needs two snapshot ids.")
            end
            set rc_diff to diff_snapshots(rc_repo, rc_args[0], rc_args[1])
            if rc_diff.ok is no then
                give back command_error(rc_diff.message)
            end
            set rc_lines to []
            for each rc_path in rc_diff.added
                append("rc_lines", "+ " + rc_path)
            end
            for each rc_path in rc_diff.removed
                append("rc_lines", "- " + rc_path)
            end
            for each rc_path in rc_diff.changed
                append("rc_lines", "M " + rc_path)
            end
            if length(rc_lines) is 0 then
                give back command_success("No changes.")
            end
            give back command_success(join(rc_lines, "\n"))
        end
        if rc_command is "cat" then
            if length(rc_args) < 2 then
                give back command_error("cat needs 'chunk ID' or 'snapshot ID'.")
            end
            if rc_args[0] is "chunk" then
                set rc_cat to cat_chunk(rc_repo, rc_args[1])
            else if rc_args[0] is "snapshot" then
                set rc_cat to cat_snapshot(rc_repo, rc_args[1])
            else
                give back command_error("cat needs 'chunk' or 'snapshot'.")
            end
            if rc_cat.ok is no then
                give back command_error(rc_cat.message)
            end
            give back command_success(rc_cat.value)
        end
        give back command_error("Unknown command '" + rc_command + "'. Try 'help'.")
    end

    to main(mn_arguments)
        set mn_result to run_command(mn_arguments)
        if mn_result.ok is yes then
            if mn_result.output is not "" then
                say mn_result.output
            end
        else
            console.error("Error: " + mn_result.message)
        end
    end

    export all
end

AppRestic.main(sys.argv())
