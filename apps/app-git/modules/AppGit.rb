// app-git: a content-addressable object store with blob, tree and commit
// objects, refs, history and checkout.
//
// The store keeps one immutable object per SHA-256 content id in a single
// append-only object database.  A repository root may be an existing directory
// (metadata files are written inside it as .app-git-*) or a path prefix when
// the directory does not exist yet.  Redblue does not expose a directory
// creation call, so init and checkout require their target directories to
// already exist.
module AppGit

    constant DEFAULT_HEAD to "refs/heads/main"
    constant DEFAULT_AUTHOR to "Redblue <redblue@example.invalid>"

    constant OBJECT_BLOB to "blob"
    constant OBJECT_TREE to "tree"
    constant OBJECT_COMMIT to "commit"

    constant MODE_FILE to "100644"
    constant MODE_EXEC to "100755"
    constant MODE_LINK to "120000"
    constant MODE_TREE to "40000"
    constant MODE_TREE_ALT to "040000"
    constant MODE_SUBMODULE to "160000"

    constant APP_VERSION to "0.3.0"
    constant MAX_TREE_DEPTH to 256
    constant MAX_TREE_ENTRIES to 100000
    constant MAX_TREE_NAME_BYTES to 4096
    constant MAX_OBJECT_ID_BYTES to 4096
    constant MAX_SCAN_DEPTH to 128
    constant MAX_SCAN_FILES to 100000
    constant LOCK_STALE_AGE to 300
    constant MAX_OBJECT_DB_BYTES to 67108864
    constant MAX_OBJECT_RECORD_BYTES to 16777216
    constant MAX_OBJECT_RECORDS to 100000
    constant MAX_HISTORY_COMMITS to 10000
    constant MAX_REV_LIST_COMMITS to 10000
    constant MAX_REF_RECORDS to 10000
    constant MAX_INDEX_BYTES to 67108864
    constant MAX_REF_BYTES to 16777216
    constant MAX_LOCK_BYTES to 65536
    constant MAX_BUNDLE_BYTES to 67108864
    constant BUNDLE_FORMAT to "app-git-bundle"
    constant BUNDLE_VERSION to 1

    // ---- path helpers -------------------------------------------------------

    to is_blank_text(ibt_value)
        if not is_text(ibt_value) then
            give back yes
        end
        if trim(ibt_value) is "" then
            give back yes
        end
        give back no
    end

    to text_byte_length(tbl_value)
        if not is_text(tbl_value) then
            give back 0
        end
        give back length(bytes_from_text(tbl_value))
    end

    to text_exceeds_bytes(teb_value, teb_limit)
        if not is_number(teb_limit) or teb_limit < 0 then
            give back yes
        end
        if text_byte_length(teb_value) > teb_limit then
            give back yes
        end
        give back no
    end

    // Windows and macOS reserve device names and reject trailing dots or
    // spaces. Rejecting them at tree/index write time keeps a repository
    // portable instead of failing later on a case-insensitive or Windows host.
    to has_reserved_platform_name(hrn_name)
        if not is_text(hrn_name) then
            give back no
        end
        if ends_with(hrn_name, ".") or ends_with(hrn_name, " ") then
            give back yes
        end
        set hrn_base to hrn_name
        set hrn_dot to text.index_of(hrn_base, ".")
        if hrn_dot is not nothing then
            set hrn_base to text.slice(hrn_base, 0, hrn_dot)
        end
        while length(hrn_base) > 0 and (ends_with(hrn_base, " ") or ends_with(hrn_base, ".")) do
            set hrn_base to text.slice(hrn_base, 0, length(hrn_base) - 1)
        end
        set hrn_upper to text.uppercase(hrn_base)
        if hrn_upper is "CON" or hrn_upper is "PRN" or hrn_upper is "AUX" or hrn_upper is "NUL" then
            give back yes
        end
        if hrn_upper is "CLOCK$" or hrn_upper is "CONIN$" or hrn_upper is "CONOUT$" then
            give back yes
        end
        if length(hrn_upper) is 4 then
            if starts_with(hrn_upper, "COM") or starts_with(hrn_upper, "LPT") then
                set hrn_digit to text.slice(hrn_upper, 3, 1)
                if text.index_of("123456789", hrn_digit) is not nothing then
                    give back yes
                end
            end
        end
        give back no
    end

    // Git's own repository metadata and this implementation's persisted
    // .app-git-* files must never be representable as tree/index paths or a
    // checkout could overwrite the repository database or another tool's
    // configuration through a crafted tree.
    to has_internal_path_name(hip_name)
        if not is_text(hip_name) then
            give back no
        end
        set hip_lower to lowercase(hip_name)
        if hip_lower is ".git" then
            give back yes
        end
        if hip_lower is ".app-git" then
            give back yes
        end
        if starts_with(hip_lower, ".app-git-") then
            give back yes
        end
        if starts_with(hip_lower, ".app-git.") then
            give back yes
        end
        give back no
    end

    to join_path(jp_left, jp_right)
        if jp_left is "" then
            give back jp_right
        end
        if ends_with(jp_left, "/") then
            give back jp_left + jp_right
        end
        give back jp_left + "/" + jp_right
    end

    to current_pid(cp_root)
        set cp_text to ""
        try
            set cp_text to files.read(cp_root + "/self/stat")
        catch error of Error cp_problem
            give back 0
        end
        set cp_space to text.index_of(cp_text, " ")
        if cp_space is nothing then
            give back 0
        end
        set cp_value to 0
        try
            set cp_value to to_number(text.slice(cp_text, 0, cp_space))
        catch error of Error cp_error
            give back 0
        end
        if floor(cp_value) is not cp_value then
            give back 0
        end
        if cp_value <= 0 then
            give back 0
        end
        give back cp_value
    end

    // Linux /proc/<pid>/stat starttime (field 22) distinguishes a reused pid
    // from the process that actually wrote a lock record.
    to proc_stat_start_time(pss_stat)
        if not is_text(pss_stat) then
            give back ""
        end
        // `comm` (field 2) is parenthesized but may itself contain ')' and
        // spaces, so the reliable delimiter is the last ')' in the record.
        set pss_close to text.last_index_of(pss_stat, ")")
        if pss_close is nothing then
            give back ""
        end
        set pss_rest to trim(text.slice(pss_stat, pss_close + 1, length(pss_stat) - pss_close - 1))
        set pss_fields to []
        for each pss_token in text.split(pss_rest, " ")
            if pss_token is not "" then
                set pss_fields to push(pss_fields, pss_token)
            end
        end
        // Fields 3..52 follow the comm; starttime is field 22, i.e. index 19.
        // Require the full field set so a truncated or shifted record is never
        // mistaken for a live owner.
        if length(pss_fields) < 20 then
            give back ""
        end
        set pss_raw to trim(pss_fields[19])
        if pss_raw is "" then
            give back ""
        end
        set pss_value to nothing
        try
            set pss_value to to_number(pss_raw)
        catch error
            give back ""
        end
        if not is_number(pss_value) or floor(pss_value) is not pss_value then
            give back ""
        end
        if pss_value < 0 or pss_value > 9007199254740991 then
            give back ""
        end
        give back to_text(pss_value)
    end

    to process_start_time(pst_pid)
        if not is_number(pst_pid) or pst_pid <= 0 then
            give back ""
        end
        set pst_stat to ""
        try
            set pst_stat to files.read("/proc/" + to_text(floor(pst_pid)) + "/stat")
        catch error
            give back ""
        end
        give back proc_stat_start_time(pst_stat)
    end

    // Detect whether a directory entry exists (including a dangling symlink)
    // without following it. Reading the parent listing distinguishes a broken
    // link from a genuinely absent path when no lstat API is available.
    to path_entry_exists(pee_path)
        if not is_text(pee_path) or pee_path is "" then
            give back no
        end
        set pee_name_result to path.filename(pee_path)
        if pee_name_result is nothing then
            give back files.exists(pee_path)
        end
        set pee_name to to_text(pee_name_result)
        if pee_name is "" or pee_name is "." or pee_name is ".." then
            give back files.exists(pee_path)
        end
        set pee_parent_result to path.parent(pee_path)
        if pee_parent_result is nothing then
            give back files.exists(pee_path)
        end
        set pee_parent to to_text(pee_parent_result)
        if pee_parent is "" then
            set pee_parent to "."
        end
        set pee_names to []
        try
            set pee_names to path.list(pee_parent)
        catch error
            give back files.exists(pee_path)
        end
        for each pee_item in pee_names
            if pee_item is pee_name then
                give back yes
            end
        end
        give back no
    end

    to path_appears_symlink(pal_path, pal_parent_listing)
        if not is_text(pal_path) then
            give back no
        end
        if not path_entry_exists(pal_path) then
            give back no
        end
        set pal_base_result to path.filename(pal_path)
        if pal_base_result is nothing then
            give back no
        end
        set pal_base to to_text(pal_base_result)
        if pal_base is "" or pal_base is "." or pal_base is ".." then
            give back no
        end
        // Move the entry itself aside to a different directory and check
        // whether it still resolves. This detects relative file links,
        // relative directory links (including links to a sibling directory),
        // and dangling links without reading or modifying the link target.
        // Absolute links remain a documented [BLOCKED_BY_CORE] gap because
        // the target stays resolvable after the move (GIT-007).
        if starts_with(pal_path, "/tmp/") or pal_path is "/tmp" then
            give back no
        end
        set pal_now to time_now()
        set pal_seed to to_text(current_pid("/proc")) + "." + to_text(pal_now.seconds) + "." + to_text(pal_now.nanoseconds)
        set pal_probe_path to "/tmp/.app-git-symlink-probe." + pal_seed
        set pal_tries to 0
        while path_entry_exists(pal_probe_path) and pal_tries < 20
            set pal_tries to pal_tries + 1
            set pal_probe_path to "/tmp/.app-git-symlink-probe." + pal_seed + "." + to_text(pal_tries)
        end
        if path_entry_exists(pal_probe_path) then
            give back no
        end
        set pal_moved to no
        try
            files.rename(pal_path, pal_probe_path)
            set pal_moved to yes
        catch error
            give back no
        end
        set pal_link_missing to no
        try
            if not files.exists(pal_probe_path) then
                set pal_link_missing to yes
            end
        catch error
            set pal_link_missing to no
        end
        try
            files.rename(pal_probe_path, pal_path)
        catch error
            // Never lose the entry if a restore failed unexpectedly; copy the
            // target content back when the original path disappeared.
            if files.exists(pal_probe_path) then
                try
                    files.copy(pal_probe_path, pal_path)
                    files.delete(pal_probe_path)
                catch restore_error
                    give back yes
                end
            end
        end
        give back pal_link_missing
    end

    to unique_temp_path(utp_base, utp_tag)
        if is_blank_text(utp_base) then
            give back ""
        end
        set utp_now to time_now()
        set utp_seed to to_text(current_pid("/proc")) + "." + to_text(utp_now.seconds) + "." + to_text(utp_now.nanoseconds)
        set utp_counter to 0
        set utp_candidate to utp_base + "." + to_text(utp_tag) + "." + utp_seed
        while (files.exists(utp_candidate) or path_appears_symlink(utp_candidate, nothing)) and utp_counter < 100
            set utp_counter to utp_counter + 1
            set utp_candidate to utp_base + "." + to_text(utp_tag) + "." + utp_seed + "." + to_text(utp_counter)
        end
        if files.exists(utp_candidate) or path_appears_symlink(utp_candidate, nothing) then
            give back ""
        end
        give back utp_candidate
    end

    to value_or(vo_value, vo_fallback)
        if vo_value is nothing then
            give back vo_fallback
        end
        give back vo_value
    end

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
        catch error
            give back no
        end
    end

    to has_symlink_component(hsc_root, hsc_rel_path)
        set hsc_parts to text.split(hsc_rel_path, "/")
        set hsc_current to hsc_root
        set hsc_index to 0
        while hsc_index < length(hsc_parts)
            set hsc_part to hsc_parts[hsc_index]
            if hsc_part is not "" then
                set hsc_current to join_path(hsc_current, hsc_part)
                if path_appears_symlink(hsc_current, nothing) then
                    give back {ok: yes, path: hsc_current}
                end
            end
            set hsc_index to hsc_index + 1
        end
        give back {ok: no, path: ""}
    end

    to store_paths(sps_root)
        set sps_base to ""
        if is_text(sps_root) and is_directory(sps_root) then
            set sps_base to join_path(sps_root, ".app-git")
        else if is_text(sps_root) then
            set sps_base to sps_root + ".app-git"
        end
        give back {root: sps_root, work_tree: sps_root, base: sps_base, objects_path: sps_base + "-objects", refs_path: sps_base + "-refs", head_path: sps_base + "-head", index_path: sps_base + "-index", lock_path: sps_base + "-lock", object_index_path: sps_base + "-objects.idx"}
    end

    to metadata_path_safe(mps_repo)
        set mps_paths to [mps_repo.objects_path, mps_repo.object_index_path, mps_repo.refs_path, mps_repo.head_path, mps_repo.index_path, mps_repo.lock_path]
        for each mps_path in mps_paths
            if path_appears_symlink(mps_path, nothing) then
                give back {ok: no, message: "Refusing to use symlinked repository metadata path: " + mps_path}
            end
            set mps_parent to to_text(path.parent(mps_path))
            if path_appears_symlink(mps_parent, nothing) then
                give back {ok: no, message: "Refusing to use repository metadata through a symlinked parent: " + mps_parent}
            end
        end
        give back {ok: yes, message: ""}
    end

    to remove_if_exists(rie_path)
        if path_entry_exists(rie_path) then
            if path_appears_symlink(rie_path, nothing) then
                // Never unlink through a symlinked lock/object metadata path.
                give back no
            end
            try
                files.delete(rie_path)
            catch error
                give back no
            end
            if path_entry_exists(rie_path) then
                give back no
            end
        end
        give back yes
    end


    to atomic_write_text(awt_path, awt_text)
        if path_appears_symlink(awt_path, nothing) then
            give back {ok: no, message: "Refusing to write through symlink: " + awt_path}
        end
        set awt_parent to to_text(path.parent(awt_path))
        if path_appears_symlink(awt_parent, nothing) then
            give back {ok: no, message: "Refusing to write through symlinked parent: " + awt_parent}
        end
        set awt_tmp to unique_temp_path(awt_path, "tmp")
        if awt_tmp is "" then
            give back {ok: no, message: "Cannot choose a temporary path for " + awt_path}
        end
        try
            files.write(awt_tmp, awt_text)
            // Re-check destination at rename time to narrow race window.
            if path_appears_symlink(awt_path, nothing) then
                if files.exists(awt_tmp) then
                    try
                        files.delete(awt_tmp)
                    catch error
                        set awt_tmp to awt_tmp
                    end
                end
                give back {ok: no, message: "Refusing to write through symlink: " + awt_path}
            end
            files.rename(awt_tmp, awt_path)
            give back {ok: yes, message: ""}
        catch error of Error awt_problem
            if files.exists(awt_tmp) then
                try
                    files.delete(awt_tmp)
                catch error
                    set awt_tmp to awt_tmp
                end
            end
            give back {ok: no, message: "Cannot write " + awt_path + ": " + awt_problem.message}
        end
    end



    to write_object_index_state(wois_repo, wois_ids, wois_length, wois_offsets)
        // Append-only text index: "<id> <offset> <length>" per object.
        // Kept in sync with the object database; old JSON indexes are still
        // readable by read_object_index for backward compatibility. Per-record
        // lengths are derived from consecutive offsets so the reader can
        // validate the index against the database length instead of silently
        // falling back to a full scan on every lookup.
        set wois_lines to []
        set wois_has_offsets to no
        if length(wois_offsets) is length(wois_ids) and length(wois_ids) > 0 then
            set wois_has_offsets to yes
            set wois_check to 0
            while wois_check < length(wois_ids)
                if not is_number(wois_offsets[wois_check]) or wois_offsets[wois_check] < 0 then
                    set wois_has_offsets to no
                end
                set wois_check to wois_check + 1
            end
        end
        set wois_pos to 0
        while wois_pos < length(wois_ids)
            if wois_has_offsets is yes then
                set wois_record_len to 0
                if wois_pos + 1 < length(wois_ids) then
                    set wois_record_len to wois_offsets[wois_pos + 1] - wois_offsets[wois_pos]
                else if is_number(wois_length) and wois_length >= wois_offsets[wois_pos] then
                    set wois_record_len to wois_length - wois_offsets[wois_pos]
                end
                if wois_record_len < 0 then
                    set wois_record_len to 0
                end
                if wois_record_len > 0 then
                    set wois_lines to push(wois_lines, wois_ids[wois_pos] + " " + to_text(wois_offsets[wois_pos]) + " " + to_text(wois_record_len))
                else
                    set wois_lines to push(wois_lines, wois_ids[wois_pos] + " " + to_text(wois_offsets[wois_pos]))
                end
            else
                set wois_lines to push(wois_lines, wois_ids[wois_pos])
            end
            set wois_pos to wois_pos + 1
        end
        set wois_text to ""
        if length(wois_lines) > 0 then
            set wois_text to join(wois_lines, "\n") + "\n"
        end
        set wois_written to atomic_write_text(wois_repo.object_index_path, wois_text)
        if wois_written.ok is no then
            give back {ok: no, ids: wois_ids, message: wois_written.message}
        end
        give back {ok: yes, ids: wois_ids, message: ""}
    end

    to object_db_layout(odl_raw)
        // Walk the raw database once and return absolute offsets/lengths for
        // every parseable record, in file order. Used to rebuild a complete
        // index (ids, offsets and lengths) without guessing.
        set odl_ids to []
        set odl_offsets to []
        set odl_lengths to []
        if not is_text(odl_raw) or odl_raw is "" then
            give back {ids: odl_ids, offsets: odl_offsets, lengths: odl_lengths}
        end
        set odl_parts to text.split(odl_raw, "\n")
        set odl_cursor to 0
        set odl_index to 0
        while odl_index < length(odl_parts)
            set odl_line to odl_parts[odl_index]
            if trim(odl_line) is not "" then
                set odl_parsed to parse_object_line(odl_line)
                if odl_parsed.ok is yes then
                    set odl_ids to push(odl_ids, odl_parsed.id)
                    set odl_offsets to push(odl_offsets, odl_cursor)
                    if odl_index + 1 < length(odl_parts) then
                        set odl_lengths to push(odl_lengths, length(odl_line) + 1)
                    else
                        set odl_lengths to push(odl_lengths, length(odl_line))
                    end
                end
            end
            if odl_index + 1 < length(odl_parts) then
                set odl_cursor to odl_cursor + length(odl_line) + 1
            end
            set odl_index to odl_index + 1
        end
        give back {ids: odl_ids, offsets: odl_offsets, lengths: odl_lengths}
    end

    to write_object_index(woi_repo, woi_ids)
        // Rebuild a complete index when the object database is available so
        // readers keep using offset lookups; otherwise fall back to a plain id
        // list that still lets the reader validate and scan.
        set woi_raw to ""
        if files.exists(woi_repo.objects_path) and not path_appears_symlink(woi_repo.objects_path, nothing) then
            try
                set woi_raw to files.read(woi_repo.objects_path)
            catch error
                set woi_raw to ""
            end
        end
        if text_byte_length(woi_raw) > MAX_OBJECT_DB_BYTES then
            give back {ok: no, ids: woi_ids, message: "Object database exceeds the maximum size."}
        end
        set woi_layout to object_db_layout(woi_raw)
        set woi_matches to no
        if length(woi_layout.ids) is length(woi_ids) and length(woi_ids) > 0 then
            set woi_matches to yes
            set woi_index to 0
            while woi_index < length(woi_ids)
                if woi_layout.ids[woi_index] is not woi_ids[woi_index] then
                    set woi_matches to no
                end
                set woi_index to woi_index + 1
            end
        end
        if woi_matches is yes then
            give back write_object_index_state(woi_repo, woi_ids, length(woi_raw), woi_layout.offsets)
        end
        give back write_object_index_state(woi_repo, woi_ids, 0, [])
    end

    to remove_repo(rrp_root)
        set rrp_paths to store_paths(rrp_root)
        set rrp_failures to []
        if remove_if_exists(rrp_paths.objects_path) is no then
            set rrp_failures to push(rrp_failures, rrp_paths.objects_path)
        end
        if remove_if_exists(rrp_paths.object_index_path) is no then
            set rrp_failures to push(rrp_failures, rrp_paths.object_index_path)
        end
        if remove_if_exists(rrp_paths.refs_path) is no then
            set rrp_failures to push(rrp_failures, rrp_paths.refs_path)
        end
        if remove_if_exists(rrp_paths.head_path) is no then
            set rrp_failures to push(rrp_failures, rrp_paths.head_path)
        end
        if remove_if_exists(rrp_paths.index_path) is no then
            set rrp_failures to push(rrp_failures, rrp_paths.index_path)
        end
        if remove_if_exists(rrp_paths.lock_path) is no then
            set rrp_failures to push(rrp_failures, rrp_paths.lock_path)
        end
        if length(rrp_failures) > 0 then
            give back {ok: no, root: rrp_root, message: "Cannot remove repository metadata: " + join(rrp_failures, ", ")}
        end
        give back {ok: yes, root: rrp_root, message: ""}
    end

    to new_lock_token(nlt_seed)
        set nlt_now to time_now()
        set nlt_text to to_text(current_pid("/proc")) + "." + to_text(nlt_now.seconds) + "." + to_text(nlt_now.nanoseconds) + "." + to_text(nlt_seed)
        give back hash_sha256(nlt_text)
    end

    to lock_payload(lp_pid, lp_token)
        set lp_now to floor(time_now().seconds)
        set lp_start to process_start_time(lp_pid)
        give back {pid: lp_pid, time: lp_now, app: "app-git", version: APP_VERSION, token: lp_token, start: lp_start}
    end

    to is_valid_lock_number(ivn_value)
        if not is_number(ivn_value) then
            give back no
        end
        if (ivn_value - ivn_value) is not 0 then
            give back no
        end
        if ivn_value < -9007199254740991 or ivn_value > 9007199254740991 then
            give back no
        end
        give back yes
    end

    to lock_status(ls_repo, ls_stale_age)
        set ls_base to {ok: yes, path: ls_repo.lock_path, exists: no, valid: no, stale: no, pid: 0, time: 0, age: 0, alive: no, token: "", owner: nothing, message: ""}
        if not files.exists(ls_repo.lock_path) then
            give back ls_base
        end
        if path_appears_symlink(ls_repo.lock_path, nothing) then
            set ls_base.exists to yes
            set ls_base.message to "Lock path is a symlink."
            give back ls_base
        end
        set ls_text to ""
        try
            set ls_text to files.read(ls_repo.lock_path)
        catch error of Error ls_problem
            set ls_base.exists to yes
            set ls_base.message to "Cannot read lock: " + ls_problem.message
            give back ls_base
        end
        if text_byte_length(ls_text) > MAX_LOCK_BYTES then
            set ls_base.exists to yes
            set ls_base.message to "Lock payload exceeds the maximum size."
            give back ls_base
        end
        set ls_text to trim(ls_text)
        set ls_owner to nothing
        try
            set ls_owner to json.parse(ls_text)
        catch error
            set ls_owner to nothing
        end
        if not is_record(ls_owner) then
            set ls_base.exists to yes
            set ls_base.message to "Lock payload is not valid JSON."
            give back ls_base
        end
        if not is_valid_lock_number(ls_owner.pid) or not is_valid_lock_number(ls_owner.time) then
            set ls_base.exists to yes
            set ls_base.message to "Lock payload has a non-finite or out-of-range pid or time."
            give back ls_base
        end
        if floor(ls_owner.pid) is not ls_owner.pid or floor(ls_owner.time) is not ls_owner.time then
            set ls_base.exists to yes
            set ls_base.message to "Lock payload pid and time must be whole numbers."
            give back ls_base
        end
        set ls_pid to floor(ls_owner.pid)
        if ls_pid <= 0 or ls_pid > 9007199254740991 then
            set ls_base.exists to yes
            set ls_base.message to "Lock payload has an invalid pid."
            give back ls_base
        end
        set ls_time to floor(ls_owner.time)
        if ls_time < 0 or ls_time > 9007199254740991 then
            set ls_base.exists to yes
            set ls_base.message to "Lock payload has an invalid time."
            give back ls_base
        end
        set ls_token to ""
        if is_text(ls_owner.token) then
            if trim(ls_owner.token) is not ls_owner.token or contains(ls_owner.token, "\n") then
                set ls_base.exists to yes
                set ls_base.message to "Lock payload has an invalid token."
                give back ls_base
            end
            set ls_token to ls_owner.token
        end
        set ls_start to ""
        if ls_owner.start is not nothing then
            if not is_text(ls_owner.start) or text_byte_length(ls_owner.start) > 64 or contains(ls_owner.start, "\n") or contains(ls_owner.start, "\r") then
                set ls_base.exists to yes
                set ls_base.message to "Lock payload has an invalid process start marker."
                give back ls_base
            end
            set ls_start to trim(ls_owner.start)
        end
        set ls_now to floor(time_now().seconds)
        set ls_age to ls_now - ls_time
        if ls_age < 0 then
            set ls_age to 0
        end
        set ls_alive to no
        set ls_proc_path to "/proc/" + to_text(ls_pid)
        if files.exists(ls_proc_path) then
            // Verify the recorded pid owns the process entry instead of trusting
            // the directory name alone; a reused or forged pid is not an owner.
            set ls_stat to ""
            try
                set ls_stat to files.read(ls_proc_path + "/stat")
            catch error
                set ls_stat to ""
            end
            set ls_stat_space to text.index_of(ls_stat, " ")
            if ls_stat_space is not nothing then
                set ls_stat_pid to nothing
                try
                    set ls_stat_pid to to_number(text.slice(ls_stat, 0, ls_stat_space))
                catch error
                    set ls_stat_pid to nothing
                end
                if is_number(ls_stat_pid) then
                    if floor(ls_stat_pid) is ls_stat_pid and ls_stat_pid is ls_pid then
                        set ls_alive to yes
                    end
                end
            end
            if ls_alive is yes and ls_start is not "" then
                set ls_actual_start to process_start_time(ls_pid)
                if ls_actual_start is not "" and ls_actual_start is not ls_start then
                    // The pid now belongs to a different process (pid reuse).
                    set ls_alive to no
                end
            end
        end
        set ls_stale to no
        if is_valid_lock_number(ls_stale_age) then
            if floor(ls_stale_age) is ls_stale_age and ls_stale_age >= 0 and ls_stale_age <= 31536000 then
                if ls_stale_age > 0 and ls_age > ls_stale_age then
                    set ls_stale to yes
                end
            end
        end
        // A lock whose owner process is gone can never be released by that
        // owner, so treat it as stale regardless of the age threshold. This is
        // what lets a crashed writer recover without manual intervention.
        if ls_alive is no then
            set ls_stale to yes
        end
        give back {ok: yes, path: ls_repo.lock_path, exists: yes, valid: yes, stale: ls_stale, pid: ls_pid, time: ls_time, age: ls_age, alive: ls_alive, token: ls_token, start: ls_start, owner: ls_owner, message: ""}
    end

    to lock_info(ls_repo)
        give back lock_status(ls_repo, LOCK_STALE_AGE)
    end

    to acquire_lock_aged(acl_repo, acl_stale_age)
        set acl_status to lock_status(acl_repo, acl_stale_age)
        if acl_status.exists is yes then
            if acl_status.valid is yes and acl_status.stale is yes then
                // Re-read to narrow TOCTOU: only take over if the same stale lock is still present.
                set acl_recheck to lock_status(acl_repo, acl_stale_age)
                if acl_recheck.exists is yes and acl_recheck.valid is yes and acl_recheck.stale is yes and acl_recheck.token is acl_status.token and acl_recheck.pid is acl_status.pid then
                    set acl_removed to remove_if_exists(acl_repo.lock_path)
                    if acl_removed is no then
                        give back {ok: no, stale: no, token: "", message: "Cannot remove stale lock: " + acl_repo.lock_path}
                    end
                else
                    give back {ok: no, stale: no, token: "", message: "Repository lock changed during stale takeover; retry."}
                end
            else
                set acl_attempts to 0
                while acl_attempts < 200
                    if not files.exists(acl_repo.lock_path) then
                        set acl_attempts to 200
                    else
                        set acl_attempts to acl_attempts + 1
                    end
                end
                if files.exists(acl_repo.lock_path) then
                    set acl_reason to "Repository is locked: " + acl_repo.lock_path
                    if acl_status.valid is no then
                        set acl_reason to acl_reason + " (unreadable lock; use 'unlock' to remove it)"
                    end
                    give back {ok: no, stale: no, token: "", message: acl_reason}
                end
            end
        end
        set acl_token to new_lock_token(acl_repo.lock_path)
        set acl_payload to lock_payload(current_pid("/proc"), acl_token)
        set acl_temporary to unique_temp_path(acl_repo.lock_path, "lock")
        if acl_temporary is "" then
            give back {ok: no, stale: no, token: "", message: "Cannot choose a lock temporary path: " + acl_repo.lock_path}
        end
        try
            files.write(acl_temporary, json.stringify(acl_payload) + "\n")
            files.rename(acl_temporary, acl_repo.lock_path)
        catch error of Error acl_problem
            remove_if_exists(acl_temporary)
            give back {ok: no, stale: no, token: "", message: "Cannot write lock: " + acl_problem.message}
        end
        // The existence check plus rename above still leaves a narrow window
        // where two writers can both install a lock. Read the winner back and
        // only report success when the record on disk carries our token, so a
        // loser fails cleanly instead of running a mutating command unlocked.
        set acl_verified to lock_status(acl_repo, 0)
        if acl_verified.exists is yes and acl_verified.valid is yes and acl_verified.token is not acl_token then
            give back {ok: no, stale: no, token: "", message: "Lost the repository lock race to another writer; retry the command."}
        end
        if acl_verified.exists is no then
            give back {ok: no, stale: no, token: "", message: "Repository lock disappeared during acquisition; retry the command."}
        end
        if acl_verified.valid is no then
            give back {ok: no, stale: no, token: "", message: "Installed repository lock is unreadable: " + acl_verified.message}
        end
        if acl_verified.token is not acl_token then
            give back {ok: no, stale: no, token: "", message: "Lost the repository lock race to another writer; retry the command."}
        end
        give back {ok: yes, stale: (acl_status.valid is yes and acl_status.stale is yes), token: acl_token, message: ""}
    end

    to acquire_lock(acl_repo)
        give back acquire_lock_aged(acl_repo, 0)
    end

    to release_lock(rll_repo)
        if not files.exists(rll_repo.lock_path) then
            give back {ok: yes, removed: no, message: ""}
        end
        set rll_removed to remove_if_exists(rll_repo.lock_path)
        if rll_removed is no then
            give back {ok: no, removed: no, message: "Cannot remove lock: " + rll_repo.lock_path}
        end
        give back {ok: yes, removed: yes, message: ""}
    end

    to release_lock_owned(rlo_repo, rlo_token)
        if not files.exists(rlo_repo.lock_path) then
            give back {ok: yes, removed: no, message: ""}
        end
        set rlo_status to lock_status(rlo_repo, 0)
        if rlo_status.exists is no then
            give back {ok: yes, removed: no, message: ""}
        end
        if rlo_status.valid is no then
            give back {ok: no, removed: no, message: "Lock is unreadable; not releasing it automatically."}
        end
        if is_blank_text(rlo_token) then
            give back {ok: no, removed: no, message: "A lock token is required to release a lock safely."}
        end
        if rlo_status.token is not rlo_token then
            give back {ok: no, removed: no, message: "Lock is owned by another process; refusing to release it."}
        end
        // Move the lock aside before deleting so a concurrent re-acquisition
        // that replaces it between the token check and the unlink is restored
        // instead of being silently destroyed.
        set rlo_hold to unique_temp_path(rlo_repo.lock_path, "unlock")
        if rlo_hold is "" then
            give back {ok: no, removed: no, message: "Cannot choose a temporary path to release lock: " + rlo_repo.lock_path}
        end
        try
            files.rename(rlo_repo.lock_path, rlo_hold)
        catch error of Error rlo_hold_problem
            if not files.exists(rlo_repo.lock_path) then
                give back {ok: yes, removed: no, message: ""}
            end
            give back {ok: no, removed: no, message: "Cannot isolate lock before release: " + rlo_hold_problem.message}
        end
        set rlo_held_text to ""
        try
            set rlo_held_text to files.read(rlo_hold)
        catch error
            set rlo_held_text to ""
        end
        set rlo_held_owner to nothing
        try
            set rlo_held_owner to json.parse(rlo_held_text)
        catch error
            set rlo_held_owner to nothing
        end
        set rlo_owned to no
        if is_record(rlo_held_owner) and is_text(rlo_held_owner.token) then
            if rlo_held_owner.token is rlo_token then
                set rlo_owned to yes
            end
        end
        if rlo_owned is no then
            if not files.exists(rlo_repo.lock_path) then
                try
                    files.rename(rlo_hold, rlo_repo.lock_path)
                catch error
                    give back {ok: no, removed: no, message: "Lock changed during release and could not be restored from " + rlo_hold}
                end
            else
                try
                    files.delete(rlo_hold)
                catch error
                    set rlo_hold to rlo_hold
                end
                give back {ok: no, removed: no, message: "Lock changed during release; refusing to remove another owner's lock."}
            end
            give back {ok: no, removed: no, message: "Lock changed during release; refusing to remove another owner's lock."}
        end
        try
            files.delete(rlo_hold)
        catch error
            give back {ok: no, removed: no, message: "Cannot remove isolated lock: " + rlo_hold}
        end
        give back {ok: yes, removed: yes, message: ""}
    end

    // ---- repository lifecycle ----------------------------------------------

    to init(in_root)
        if not is_text(in_root) then
            give back {ok: no, repo: nothing, created: no, message: "Repository root must be text."}
        end
        if trim(in_root) is "" then
            give back {ok: no, repo: nothing, created: no, message: "Repository root must not be empty."}
        end
        set in_paths to store_paths(in_root)
        set in_safe to metadata_path_safe(in_paths)
        if in_safe.ok is no then
            give back {ok: no, repo: nothing, created: no, message: in_safe.message}
        end
        set in_created to no
        if not files.exists(in_paths.objects_path) then
            try
                files.write(in_paths.objects_path, "")
                set in_created to yes
            catch error of Error in_problem
                give back {ok: no, repo: nothing, created: no, message: "Cannot create object database: " + in_problem.message}
            end
        end
        if not files.exists(in_paths.refs_path) then
            try
                files.write(in_paths.refs_path, "[]")
                set in_created to yes
            catch error of Error in_refs_problem
                give back {ok: no, repo: nothing, created: no, message: "Cannot create refs file: " + in_refs_problem.message}
            end
        end
        if not files.exists(in_paths.head_path) then
            try
                files.write(in_paths.head_path, DEFAULT_HEAD)
                set in_created to yes
            catch error of Error in_head_problem
                give back {ok: no, repo: nothing, created: no, message: "Cannot create HEAD: " + in_head_problem.message}
            end
        end
        if not files.exists(in_paths.index_path) then
            try
                files.write(in_paths.index_path, "[]")
                set in_created to yes
            catch error of Error in_index_problem
                give back {ok: no, repo: nothing, created: no, message: "Cannot create index: " + in_index_problem.message}
            end
        end
        give back {ok: yes, repo: in_paths, created: in_created, message: ""}
    end

    to open_repo(opr_root)
        if not is_text(opr_root) then
            give back {ok: no, repo: nothing, message: "Repository root must be text."}
        end
        set opr_paths to store_paths(opr_root)
        if not files.exists(opr_paths.objects_path) then
            give back {ok: no, repo: nothing, message: "Not an app-git repository: " + opr_root}
        end
        set opr_safe to metadata_path_safe(opr_paths)
        if opr_safe.ok is no then
            give back {ok: no, repo: nothing, message: opr_safe.message}
        end
        give back {ok: yes, repo: opr_paths, message: ""}
    end

    to repo_exists(rpe_root)
        if not is_text(rpe_root) then
            give back no
        end
        give back files.exists(store_paths(rpe_root).objects_path)
    end

    // ---- object serialization ----------------------------------------------

    to tree_kind(tkd_mode)
        if tkd_mode is MODE_TREE or tkd_mode is MODE_TREE_ALT then
            give back OBJECT_TREE
        end
        if tkd_mode is MODE_SUBMODULE then
            give back OBJECT_COMMIT
        end
        give back OBJECT_BLOB
    end

    to valid_mode(vmd_mode)
        if not is_text(vmd_mode) then
            give back no
        end
        if vmd_mode is MODE_FILE then
            give back yes
        end
        if vmd_mode is MODE_EXEC then
            give back yes
        end
        if vmd_mode is MODE_LINK then
            give back yes
        end
        if vmd_mode is MODE_TREE or vmd_mode is MODE_TREE_ALT then
            give back yes
        end
        if vmd_mode is MODE_SUBMODULE then
            give back yes
        end
        give back no
    end

    // Decode UTF-8 text into a list of code points. Invalid bytes decode to
    // their own byte value so callers still see something deterministic; all
    // name validation below works on code points rather than raw bytes, which
    // removes the lead/continuation-byte blind spots of the old byte matcher.
    to utf8_code_points(ucp_value)
        set ucp_points to []
        if not is_text(ucp_value) then
            give back ucp_points
        end
        set ucp_bytes to bytes_from_text(ucp_value)
        set ucp_index to 0
        while ucp_index < length(ucp_bytes)
            set ucp_b0 to ucp_bytes[ucp_index]
            set ucp_cp to ucp_b0
            set ucp_need to 0
            if ucp_b0 >= 240 and ucp_b0 <= 244 then
                set ucp_cp to ucp_b0 - 240
                set ucp_need to 3
            else if ucp_b0 >= 224 and ucp_b0 <= 239 then
                set ucp_cp to ucp_b0 - 224
                set ucp_need to 2
            else if ucp_b0 >= 194 and ucp_b0 <= 223 then
                set ucp_cp to ucp_b0 - 192
                set ucp_need to 1
            end
            set ucp_k to 0
            while ucp_k < ucp_need and ucp_index + 1 + ucp_k < length(ucp_bytes)
                set ucp_cont to ucp_bytes[ucp_index + 1 + ucp_k]
                if ucp_cont >= 128 and ucp_cont <= 191 then
                    set ucp_cp to ucp_cp * 64 + (ucp_cont - 128)
                end
                set ucp_k to ucp_k + 1
            end
            set ucp_points to push(ucp_points, ucp_cp)
            set ucp_index to ucp_index + 1 + ucp_need
        end
        give back ucp_points
    end

    to codepoint_in_ranges(cir_cp, cir_ranges)
        for each cir_pair in cir_ranges
            if cir_cp >= cir_pair[0] and cir_cp <= cir_pair[1] then
                give back yes
            end
        end
        give back no
    end

    // Invisible / format characters that have no place in a file name, ref
    // name or HEAD target: C0/C1 controls, soft hyphen, grapheme joiner,
    // bidi marks and isolates, word joiner and the invisible operators,
    // Mongolian/Tag format characters and Unicode fillers.
    to invisible_control_ranges()
        give back [
            [127, 159],
            [173, 173],
            [847, 847],
            [1564, 1564],
            [4447, 4448],
            [6068, 6069],
            [6155, 6159],
            [8203, 8207],
            [8232, 8238],
            [8288, 8303],
            [12644, 12644],
            [65279, 65279],
            [65440, 65440],
            [65529, 65531],
            [917505, 917505],
            [917536, 917631]
        ]
    end

    to has_control_char(hcc_value)
        if not is_text(hcc_value) then
            give back no
        end
        for each hcc_cp in utf8_code_points(hcc_value)
            if hcc_cp < 32 then
                give back yes
            end
            if codepoint_in_ranges(hcc_cp, invisible_control_ranges()) then
                give back yes
            end
        end
        give back no
    end

    // Full Unicode Mark (M*) coverage for the scripts a repository is likely
    // to contain. Decomposed (non-NFC) text always contains a mark, so this
    // is the load-bearing check behind the NFC boundary enforcement.
    to combining_mark_ranges()
        give back [
            [768, 879],
            [1155, 1161],
            [1425, 1469],
            [1471, 1471],
            [1473, 1474],
            [1476, 1477],
            [1479, 1479],
            [1552, 1562],
            [1611, 1631],
            [1648, 1648],
            [1750, 1773],
            [1809, 1809],
            [1840, 1866],
            [1958, 1968],
            [2027, 2037],
            [2070, 2093],
            [2137, 2139],
            [2200, 2220],
            [2250, 2307],
            [2364, 2381],
            [2385, 2391],
            [2402, 2403],
            [2433, 2435],
            [2492, 2500],
            [2503, 2504],
            [2507, 2509],
            [2519, 2519],
            [2530, 2531],
            [2558, 2558],
            [2561, 2563],
            [2620, 2620],
            [2622, 2626],
            [2631, 2632],
            [2635, 2637],
            [2641, 2641],
            [2672, 2673],
            [2677, 2677],
            [2689, 2691],
            [2748, 2757],
            [2759, 2761],
            [2763, 2765],
            [2786, 2787],
            [2810, 2815],
            [2817, 2819],
            [2876, 2884],
            [2887, 2888],
            [2891, 2893],
            [2902, 2903],
            [2914, 2915],
            [2946, 2946],
            [3006, 3010],
            [3014, 3016],
            [3018, 3021],
            [3031, 3031],
            [3072, 3076],
            [3134, 3140],
            [3142, 3144],
            [3146, 3149],
            [3157, 3158],
            [3170, 3171],
            [3201, 3203],
            [3260, 3268],
            [3270, 3272],
            [3274, 3277],
            [3285, 3286],
            [3298, 3299],
            [3328, 3331],
            [3387, 3388],
            [3390, 3396],
            [3398, 3400],
            [3402, 3405],
            [3415, 3415],
            [3457, 3459],
            [3530, 3530],
            [3535, 3540],
            [3542, 3542],
            [3544, 3551],
            [3570, 3571],
            [3633, 3633],
            [3636, 3642],
            [3655, 3662],
            [3761, 3761],
            [3764, 3772],
            [3784, 3790],
            [3864, 3865],
            [3893, 3893],
            [3895, 3895],
            [3897, 3897],
            [3902, 3903],
            [3953, 3972],
            [3974, 3975],
            [3981, 3991],
            [3993, 4028],
            [4038, 4038],
            [4139, 4158],
            [4182, 4185],
            [4190, 4192],
            [4194, 4196],
            [4199, 4205],
            [4209, 4212],
            [4226, 4237],
            [4239, 4239],
            [4250, 4253],
            [4352, 4607],
            [4957, 4959],
            [5906, 5909],
            [5938, 5940],
            [5970, 5971],
            [6002, 6003],
            [6068, 6069],
            [6070, 6099],
            [6103, 6103],
            [6108, 6109],
            [6155, 6159],
            [6176, 6264],
            [6277, 6278],
            [6313, 6313],
            [6432, 6443],
            [6448, 6459],
            [6679, 6683],
            [6741, 6750],
            [6752, 6780],
            [6783, 6793],
            [6800, 6809],
            [6832, 6845],
            [6912, 6916],
            [6964, 6980],
            [7019, 7027],
            [7040, 7042],
            [7073, 7085],
            [7204, 7223],
            [7376, 7378],
            [7380, 7418],
            [7616, 7679],
            [8203, 8203],
            [8204, 8205],
            [8239, 8239],
            [8288, 8288],
            [8400, 8432],
            [11503, 11505],
            [11647, 11647],
            [11744, 11775],
            [12330, 12335],
            [12441, 12442],
            [42607, 42610],
            [42612, 42621],
            [42654, 42655],
            [42736, 42737],
            [43010, 43010],
            [43014, 43014],
            [43019, 43019],
            [43045, 43046],
            [43052, 43052],
            [43204, 43205],
            [43232, 43249],
            [43263, 43263],
            [43302, 43309],
            [43335, 43345],
            [43392, 43394],
            [43443, 43449],
            [43493, 43493],
            [43561, 43574],
            [43587, 43587],
            [43596, 43596],
            [43644, 43644],
            [43696, 43696],
            [43698, 43700],
            [43703, 43704],
            [43710, 43711],
            [43713, 43713],
            [43756, 43757],
            [43766, 43766],
            [44005, 44005],
            [44008, 44008],
            [44013, 44013],
            [64286, 64286],
            [65024, 65039],
            [65056, 65071],
            [65438, 65439],
            [66045, 66045],
            [66272, 66272],
            [66422, 66426],
            [68097, 68099],
            [68101, 68102],
            [68108, 68111],
            [68152, 68154],
            [68159, 68159],
            [68325, 68326],
            [68900, 68903],
            [69291, 69292],
            [69373, 69375],
            [69446, 69456],
            [69506, 69509],
            [69633, 69633],
            [69688, 69702],
            [69744, 69744],
            [69747, 69748],
            [69759, 69761],
            [69811, 69814],
            [69817, 69818],
            [69826, 69826],
            [69888, 69890],
            [69927, 69931],
            [69933, 69940],
            [70003, 70003],
            [70016, 70017],
            [70070, 70078],
            [70089, 70092],
            [70095, 70095],
            [70191, 70193],
            [70196, 70196],
            [70198, 70199],
            [70206, 70206],
            [70367, 70367],
            [70371, 70378],
            [70400, 70401],
            [70459, 70460],
            [70464, 70464],
            [70502, 70508],
            [70512, 70516],
            [70712, 70719],
            [70722, 70724],
            [70726, 70726],
            [70750, 70750],
            [70835, 70840],
            [70842, 70842],
            [70847, 70848],
            [70850, 70851],
            [71090, 71093],
            [71100, 71101],
            [71103, 71104],
            [71132, 71133],
            [71219, 71226],
            [71229, 71229],
            [71231, 71232],
            [71339, 71339],
            [71341, 71341],
            [71344, 71349],
            [71351, 71351],
            [71453, 71455],
            [71458, 71461],
            [71463, 71467],
            [71727, 71735],
            [71737, 71738],
            [71995, 71996],
            [71998, 71998],
            [72003, 72003],
            [72148, 72151],
            [72154, 72155],
            [72160, 72160],
            [72193, 72202],
            [72243, 72248],
            [72251, 72254],
            [72263, 72263],
            [72273, 72278],
            [72281, 72283],
            [72330, 72342],
            [72344, 72345],
            [72752, 72758],
            [72760, 72765],
            [72767, 72767],
            [72850, 72871],
            [72874, 72880],
            [72882, 72883],
            [72885, 72886],
            [73009, 73014],
            [73018, 73018],
            [73020, 73021],
            [73023, 73029],
            [73031, 73031],
            [73104, 73105],
            [73109, 73109],
            [73111, 73111],
            [73459, 73460],
            [73472, 73473],
            [73526, 73530],
            [73536, 73536],
            [73538, 73538],
            [73562, 73562],
            [78912, 78912],
            [78919, 78933],
            [90398, 90409],
            [90413, 90415],
            [92912, 92916],
            [92976, 92982],
            [94031, 94031],
            [94033, 94087],
            [94095, 94098],
            [94180, 94180],
            [94192, 94193],
            [94208, 94208],
            [113821, 113822],
            [113824, 113827],
            [119141, 119145],
            [119149, 119154],
            [119163, 119170],
            [119173, 119179],
            [119210, 119213],
            [119362, 119364],
            [121344, 121398],
            [121403, 121452],
            [121461, 121461],
            [121476, 121476],
            [121499, 121503],
            [121505, 121519],
            [122880, 122886],
            [122888, 122904],
            [122907, 122913],
            [122915, 122916],
            [122918, 122922],
            [123184, 123190],
            [123566, 123566],
            [123628, 123631],
            [125136, 125142],
            [125252, 125258],
            [917760, 917999]
        ]
    end

    to has_combining_mark(hcm_value)
        if not is_text(hcm_value) then
            give back no
        end
        for each hcm_cp in utf8_code_points(hcm_value)
            if codepoint_in_ranges(hcm_cp, combining_mark_ranges()) then
                give back yes
            end
        end
        give back no
    end

    // Reject text that is not in NFC. Composed text never contains a combining
    // mark, and decomposed Hangul uses conjoining jamo, so those two families
    // (plus the canonical-equivalence singletons) cover the normalization
    // collisions that alias paths on macOS and Windows.
    to has_non_nfc_char(hnc_value)
        if not is_text(hnc_value) then
            give back no
        end
        if has_combining_mark(hnc_value) then
            give back yes
        end
        for each hnc_cp in utf8_code_points(hnc_value)
            if hnc_cp >= 4352 and hnc_cp <= 4607 then
                give back yes
            end
            if hnc_cp >= 43360 and hnc_cp <= 43391 then
                give back yes
            end
            if hnc_cp >= 55216 and hnc_cp <= 55243 then
                give back yes
            end
            if hnc_cp is 8486 or hnc_cp is 8490 or hnc_cp is 8491 then
                give back yes
            end
        end
        give back no
    end

    to has_platform_separator(hps_value)
        if not is_text(hps_value) then
            give back no
        end
        if contains(hps_value, "\\") then
            give back yes
        end
        if length(hps_value) >= 2 then
            if text.index_of("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz", text.slice(hps_value, 0, 1)) is not nothing then
                if text.slice(hps_value, 1, 1) is ":" then
                    give back yes
                end
            end
        end
        give back no
    end

    // Defined after the Unicode helpers so that the control/combining checks
    // are resolvable at call time (Redblue resolves module functions in
    // declaration order).
    to safe_target_path(stp_repo, stp_target)
        set stp_destination to stp_repo.work_tree
        if is_text(stp_target) then
            set stp_trimmed to trim(stp_target)
            if stp_trimmed is not "" then
                set stp_destination to stp_trimmed
            end
        end
        if not is_text(stp_destination) then
            give back {ok: no, path: "", message: "Checkout target must be non-empty text."}
        end
        if trim(stp_destination) is "" then
            give back {ok: no, path: "", message: "Checkout target must be non-empty text."}
        end
        if has_control_char(stp_destination) then
            give back {ok: no, path: "", message: "Checkout target must not contain control characters."}
        end
        if has_non_nfc_char(stp_destination) or has_platform_separator(stp_destination) then
            give back {ok: no, path: "", message: "Checkout target must not contain combining marks, backslashes or drive prefixes."}
        end
        if starts_with(stp_destination, "/") then
            give back {ok: no, path: "", message: "Checkout target must be a relative path inside the work tree: " + stp_destination}
        end
        // Reject traversal segments. Allow relative paths (existing CLI behavior)
        // but never allow .. to escape.
        set stp_segments to text.split(stp_destination, "/")
        for each stp_seg in stp_segments
            if stp_seg is ".." then
                give back {ok: no, path: "", message: "Checkout target must not contain '..' segments: " + stp_destination}
            end
        end
        give back {ok: yes, path: stp_destination, message: ""}
    end

    to identity_field_valid(ifv_value)
        if not is_text(ifv_value) then
            give back no
        end
        if trim(ifv_value) is "" then
            give back no
        end
        if has_control_char(ifv_value) then
            give back no
        end
        give back yes
    end

    to identity_email_valid(iev_value)
        if not identity_field_valid(iev_value) then
            give back no
        end
        if contains(iev_value, "<") or contains(iev_value, ">") then
            give back no
        end
        give back yes
    end

    to identity_name_valid(inv_value)
        if not identity_field_valid(inv_value) then
            give back no
        end
        if contains(inv_value, "<") or contains(inv_value, ">") then
            give back no
        end
        give back yes
    end

    to format_identity(fid_identity)
        if not is_record(fid_identity) then
            give back "Redblue <redblue@example.invalid> 0 +0000"
        end
        set fid_name to "Redblue"
        set fid_email to "redblue@example.invalid"
        set fid_time to 0
        // Missing fields fall back to the default identity so display helpers
        // can format partial records; present but invalid values are reported
        // instead of being silently replaced with a different identity.
        if fid_identity.name is not nothing then
            if not is_text(fid_identity.name) or not identity_name_valid(fid_identity.name) then
                give back "invalid identity"
            end
            set fid_name to fid_identity.name
        end
        if fid_identity.email is not nothing then
            if not is_text(fid_identity.email) or not identity_email_valid(fid_identity.email) then
                give back "invalid identity"
            end
            set fid_email to fid_identity.email
        end
        if fid_identity.time is not nothing then
            if not is_number(fid_identity.time) then
                give back "invalid identity"
            end
            if (fid_identity.time - fid_identity.time) is not 0 then
                give back "invalid identity"
            end
            if fid_identity.time < 0 or fid_identity.time > 9007199254740991 then
                give back "invalid identity"
            end
            set fid_time to floor(fid_identity.time)
        end
        give back fid_name + " <" + fid_email + "> " + to_text(fid_time) + " +0000"
    end

    to tree_body(tbd_entries)
        set tbd_text to ""
        if not is_list(tbd_entries) or length(tbd_entries) > MAX_TREE_ENTRIES then
            give back ""
        end
        for each tbd_entry in tbd_entries
            set tbd_text to tbd_text + tbd_entry.mode + " " + tree_kind(tbd_entry.mode) + " " + tbd_entry.id + "\t" + tbd_entry.name + "\n"
        end
        give back tbd_text
    end

    to commit_body(cbd_commit)
        set cbd_text to "tree " + cbd_commit.tree + "\n"
        for each cbd_parent in cbd_commit.parents
            set cbd_text to cbd_text + "parent " + cbd_parent + "\n"
        end
        set cbd_text to cbd_text + "author " + format_identity(cbd_commit.author) + "\n"
        set cbd_text to cbd_text + "committer " + format_identity(cbd_commit.committer) + "\n\n"
        set cbd_text to cbd_text + cbd_commit.message
        give back cbd_text
    end

    to object_body(obd_object)
        if not is_record(obd_object) then
            give back ""
        end
        if obd_object.type is OBJECT_BLOB then
            give back obd_object.content
        end
        if obd_object.type is OBJECT_TREE then
            give back tree_body(obd_object.entries)
        end
        if obd_object.type is OBJECT_COMMIT then
            give back commit_body(obd_object)
        end
        give back ""
    end

    to object_payload(opd_object)
        set opd_body to object_body(opd_object)
        give back opd_object.type + " " + to_text(length(bytes_from_text(opd_body))) + "\n" + opd_body
    end

    to object_id(oid_object)
        give back hash_sha256(object_payload(oid_object))
    end

    to object_size(osz_object)
        give back length(bytes_from_text(object_body(osz_object)))
    end

    to object_type(otp_object)
        if not is_record(otp_object) then
            give back ""
        end
        if not is_text(otp_object.type) then
            give back ""
        end
        give back otp_object.type
    end

    to content_hash(chs_text)
        if not is_text(chs_text) then
            give back ""
        end
        give back hash_sha256(chs_text)
    end

    to tree_entry_valid(tev_entry)
        if not is_record(tev_entry) then
            give back {ok: no, message: "Tree entry must be an object."}
        end
        if not is_text(tev_entry.name) then
            give back {ok: no, message: "Tree entry has no name."}
        end
        if length(bytes_from_text(tev_entry.name)) > MAX_TREE_NAME_BYTES then
            give back {ok: no, message: "Tree entry name is too long."}
        end
        if trim(tev_entry.name) is "" then
            give back {ok: no, message: "Tree entry name must not be empty."}
        end
        if tev_entry.name is "." or tev_entry.name is ".." then
            give back {ok: no, message: "Tree entry name must not be a dot segment."}
        end
        if contains(tev_entry.name, "/") then
            give back {ok: no, message: "Tree entry name must not contain a slash."}
        end
        if has_platform_separator(tev_entry.name) or contains(tev_entry.name, ":") then
            give back {ok: no, message: "Tree entry name must not contain a platform separator or drive prefix."}
        end
        if has_control_char(tev_entry.name) then
            give back {ok: no, message: "Tree entry name must not contain control characters."}
        end
        if has_non_nfc_char(tev_entry.name) then
            give back {ok: no, message: "Tree entry name must not contain combining marks or non-NFC text."}
        end
        if has_reserved_platform_name(tev_entry.name) then
            give back {ok: no, message: "Tree entry name is reserved or ends with a dot or space on a supported platform."}
        end
        if has_internal_path_name(tev_entry.name) then
            give back {ok: no, message: "Tree entry name is reserved for repository metadata: " + tev_entry.name}
        end
        if is_blank_text(tev_entry.id) then
            give back {ok: no, message: "Tree entry has no object id."}
        end
        if not is_text(tev_entry.id) or length(bytes_from_text(tev_entry.id)) > MAX_OBJECT_ID_BYTES then
            give back {ok: no, message: "Tree entry id is invalid."}
        end
        if not valid_mode(tev_entry.mode) then
            give back {ok: no, message: "Tree entry has an invalid mode: " + to_text(tev_entry.mode)}
        end
        give back {ok: yes, message: ""}
    end

    to identity_record_valid(irv_identity, irv_label)
        if not is_record(irv_identity) then
            give back {ok: no, message: irv_label + " must be an object."}
        end
        if not identity_name_valid(irv_identity.name) then
            give back {ok: no, message: irv_label + " name is invalid."}
        end
        if not identity_email_valid(irv_identity.email) then
            give back {ok: no, message: irv_label + " email is invalid."}
        end
        if not is_number(irv_identity.time) then
            give back {ok: no, message: irv_label + " time must be a number."}
        end
        if (irv_identity.time - irv_identity.time) is not 0 then
            give back {ok: no, message: irv_label + " time must be finite."}
        end
        if irv_identity.time < 0 or irv_identity.time > 9007199254740991 then
            give back {ok: no, message: irv_label + " time is out of range."}
        end
        if floor(irv_identity.time) is not irv_identity.time then
            give back {ok: no, message: irv_label + " time must be a whole number."}
        end
        give back {ok: yes, message: ""}
    end

    to object_valid(ovd_object)
        if not is_record(ovd_object) then
            give back {ok: no, message: "Object must be an object."}
        end
        if not is_text(ovd_object.type) then
            give back {ok: no, message: "Object has no type."}
        end
        if ovd_object.type is OBJECT_BLOB then
            if not is_text(ovd_object.content) then
                give back {ok: no, message: "Blob content must be text."}
            end
            give back {ok: yes, message: ""}
        end
        if ovd_object.type is OBJECT_TREE then
            if not is_list(ovd_object.entries) then
                give back {ok: no, message: "Tree entries must be a list."}
            end
            if length(ovd_object.entries) > MAX_TREE_ENTRIES then
                give back {ok: no, message: "Tree has too many entries."}
            end
            set ovd_names to []
            for each ovd_entry in ovd_object.entries
                set ovd_checked to tree_entry_valid(ovd_entry)
                if ovd_checked.ok is no then
                    give back ovd_checked
                end
                if ovd_entry.name is in ovd_names then
                    give back {ok: no, message: "Tree has a duplicate name: " + ovd_entry.name}
                end
                set ovd_names to push(ovd_names, ovd_entry.name)
            end
            give back {ok: yes, message: ""}
        end
        if ovd_object.type is OBJECT_COMMIT then
            if is_blank_text(ovd_object.tree) then
                give back {ok: no, message: "Commit has no tree."}
            end
            if has_control_char(ovd_object.tree) then
                give back {ok: no, message: "Commit tree id is invalid."}
            end
            if not is_list(ovd_object.parents) then
                give back {ok: no, message: "Commit parents must be a list."}
            end
            for each ovd_parent in ovd_object.parents
                if is_blank_text(ovd_parent) then
                    give back {ok: no, message: "Commit parent must be a non-empty id."}
                end
                if not is_text(ovd_parent) or has_control_char(ovd_parent) then
                    give back {ok: no, message: "Commit parent id is invalid."}
                end
            end
            set ovd_author_valid to identity_record_valid(ovd_object.author, "Commit author")
            if ovd_author_valid.ok is no then
                give back ovd_author_valid
            end
            set ovd_committer_valid to identity_record_valid(ovd_object.committer, "Commit committer")
            if ovd_committer_valid.ok is no then
                give back ovd_committer_valid
            end
            if not is_text(ovd_object.message) then
                give back {ok: no, message: "Commit message must be text."}
            end
            give back {ok: yes, message: ""}
        end
        give back {ok: no, message: "Unknown object type: " + to_text(ovd_object.type)}
    end

    to ref_name_safe(rns_name)
        if is_blank_text(rns_name) then
            give back no
        end
        if trim(rns_name) is not rns_name then
            give back no
        end
        if has_control_char(rns_name) then
            give back no
        end
        if has_non_nfc_char(rns_name) then
            give back no
        end
        if contains(rns_name, " ") or contains(rns_name, "~") or contains(rns_name, "^") then
            give back no
        end
        if contains(rns_name, ":") or contains(rns_name, "?") or contains(rns_name, "*") then
            give back no
        end
        if contains(rns_name, "\\") or contains(rns_name, "[") or contains(rns_name, "@{") then
            give back no
        end
        if contains(rns_name, "..") then
            give back no
        end
        if ends_with(rns_name, ".") then
            give back no
        end
        if ends_with(rns_name, "/") or contains(rns_name, "//") then
            give back no
        end
        for each rns_part in text.split(rns_name, "/")
            if rns_part is "" or rns_part is "." or rns_part is ".." then
                give back no
            end
        end
        give back yes
    end

    to valid_ref_name(vrn_name)
        if not ref_name_safe(vrn_name) then
            give back no
        end
        if not starts_with(vrn_name, "refs/") then
            give back no
        end
        give back yes
    end

    to valid_relative_path(vrp_path)
        if is_blank_text(vrp_path) then
            give back {ok: no, parts: [], message: "path must be non-empty text."}
        end
        if has_control_char(vrp_path) then
            give back {ok: no, parts: [], message: "path must not contain control characters."}
        end
        if has_non_nfc_char(vrp_path) then
            give back {ok: no, parts: [], message: "path must not contain combining marks."}
        end
        if has_platform_separator(vrp_path) then
            give back {ok: no, parts: [], message: "path must not contain a platform separator or drive prefix: " + vrp_path}
        end
        if starts_with(vrp_path, "/") or ends_with(vrp_path, "/") then
            give back {ok: no, parts: [], message: "path must not start or end with a slash: " + vrp_path}
        end
        set vrp_parts to text.split(vrp_path, "/")
        if length(vrp_parts) > MAX_TREE_DEPTH then
            give back {ok: no, parts: [], message: "path exceeds the maximum depth of " + to_text(MAX_TREE_DEPTH) + "."}
        end
        for each vrp_part in vrp_parts
            if vrp_part is "" then
                give back {ok: no, parts: [], message: "path has an empty segment: " + vrp_path}
            end
            if vrp_part is "." or vrp_part is ".." then
                give back {ok: no, parts: [], message: "path has a dot segment: " + vrp_path}
            end
            if has_reserved_platform_name(vrp_part) then
                give back {ok: no, parts: [], message: "path has a platform-reserved segment or a trailing dot/space: " + vrp_path}
            end
            if has_internal_path_name(vrp_part) then
                give back {ok: no, parts: [], message: "path has a segment reserved for repository metadata: " + vrp_path}
            end
        end
        give back {ok: yes, parts: vrp_parts, message: ""}
    end

    to normalize_tree_entry(nte_entry)
        if not is_record(nte_entry) then
            give back {ok: no, entry: nothing, message: "Tree entry must be an object."}
        end
        set nte_mode to MODE_FILE
        if is_text(nte_entry.mode) then
            set nte_mode to nte_entry.mode
        end
        set nte_normalized to {mode: nte_mode, name: nte_entry.name, id: nte_entry.id}
        set nte_checked to tree_entry_valid(nte_normalized)
        if nte_checked.ok is no then
            give back {ok: no, entry: nothing, message: nte_checked.message}
        end
        give back {ok: yes, entry: nte_normalized, message: ""}
    end

    to parse_object_line(pol_line)
        if trim(pol_line) is "" then
            give back {ok: no, id: "", obj: nothing, message: "blank object line"}
        end
        set pol_separator to text.index_of(pol_line, " ")
        if pol_separator is nothing then
            give back {ok: no, id: "", obj: nothing, message: "object line has no separator"}
        end
        if pol_separator is 0 then
            give back {ok: no, id: "", obj: nothing, message: "object line has an empty id"}
        end
        set pol_id to text.slice(pol_line, 0, pol_separator)
        set pol_json to text.slice(pol_line, pol_separator + 1, length(pol_line) - pol_separator - 1)
        set pol_object to nothing
        try
            set pol_object to json.parse(pol_json)
        catch error
            give back {ok: no, id: "", obj: nothing, message: "object line is not valid JSON"}
        end
        set pol_checked to object_valid(pol_object)
        if pol_checked.ok is no then
            give back {ok: no, id: "", obj: nothing, message: pol_checked.message}
        end
        if object_id(pol_object) is not pol_id then
            give back {ok: no, id: "", obj: nothing, message: "object id does not match its content"}
        end
        give back {ok: yes, id: pol_id, obj: pol_object, message: ""}
    end

    to parse_uint_text(put_text)
        if not is_text(put_text) then
            give back nothing
        end
        if put_text is "" then
            give back nothing
        end
        // Canonical non-negative decimal integer only. Using builtins plus a
        // round-trip check avoids a per-character interpreter loop while still
        // rejecting signs, whitespace, exponents, leading zeros and junk.
        set put_value to nothing
        try
            set put_value to to_number(put_text)
        catch error
            give back nothing
        end
        if not is_number(put_value) or put_value < 0 or put_value > 9007199254740991 then
            give back nothing
        end
        if (put_value - put_value) is not 0 then
            give back nothing
        end
        if floor(put_value) is not put_value then
            give back nothing
        end
        if to_text(put_value) is not put_text then
            give back nothing
        end
        give back put_value
    end

    to read_object_index(roi_repo)
        if not files.exists(roi_repo.object_index_path) then
            give back {ok: yes, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: no, message: ""}
        end
        if path_appears_symlink(roi_repo.object_index_path, nothing) then
            give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: no, message: "Object index is a symlink."}
        end
        set roi_raw to ""
        try
            set roi_raw to files.read(roi_repo.object_index_path)
        catch error of Error roi_problem
            give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: no, message: "Cannot read object index: " + roi_problem.message}
        end
        if text_byte_length(roi_raw) > MAX_OBJECT_DB_BYTES then
            give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: no, message: "Object index is too large."}
        end
        set roi_ends_newline to no
        if ends_with(roi_raw, "\n") then
            set roi_ends_newline to yes
        end
        set roi_text to trim(roi_raw)
        if roi_text is "" then
            give back {ok: yes, ids: [], present: yes, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: ""}
        end
        set roi_ids to []
        set roi_offsets to []
        set roi_lengths to []
        set roi_length to 0
        set roi_has_length to no
        set roi_has_offsets to no
        if starts_with(roi_text, "[") or starts_with(roi_text, "{") then
            set roi_parsed to nothing
            try
                set roi_parsed to json.parse(roi_text)
            catch error
                give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: "Object index is not valid JSON."}
            end
            set roi_ids_value to roi_parsed
            set roi_json_offsets to []
            if is_record(roi_parsed) then
                if is_number(roi_parsed.length) and roi_parsed.length >= 0 and floor(roi_parsed.length) is roi_parsed.length then
                    set roi_length to roi_parsed.length
                    set roi_has_length to yes
                end
                if is_list(roi_parsed.offsets) then
                    set roi_json_offsets to roi_parsed.offsets
                end
                set roi_ids_value to roi_parsed.ids
            end
            if not is_list(roi_ids_value) then
                give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: "Object index must hold a list."}
            end
            if length(roi_ids_value) > MAX_OBJECT_RECORDS then
                give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: "Object index has too many entries."}
            end
            for each roi_id in roi_ids_value
                if not is_text(roi_id) or is_blank_text(roi_id) or has_control_char(roi_id) then
                    give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: "Object index has an invalid id."}
                end
            end
            if length(roi_json_offsets) is length(roi_ids_value) and length(roi_json_offsets) > 0 then
                set roi_offsets_ok to yes
                for each roi_offset in roi_json_offsets
                    if not is_number(roi_offset) or roi_offset < 0 or floor(roi_offset) is not roi_offset then
                        set roi_offsets_ok to no
                    end
                end
                if roi_offsets_ok is yes then
                    set roi_offsets to roi_json_offsets
                    set roi_has_offsets to yes
                end
            end
            set roi_ids to roi_ids_value
        else
            set roi_line_count to 0
            for each roi_line_raw in text.split(roi_text, "\n")
                set roi_line to trim(roi_line_raw)
                if roi_line is not "" then
                    set roi_line_count to roi_line_count + 1
                    if roi_line_count > MAX_OBJECT_RECORDS then
                        give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: "Object index has too many entries."}
                    end
                    set roi_space1 to text.index_of(roi_line, " ")
                    if roi_space1 is nothing then
                        give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: "Object index has an invalid entry."}
                    end
                    set roi_id to text.slice(roi_line, 0, roi_space1)
                    if is_blank_text(roi_id) or has_control_char(roi_id) then
                        give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: "Object index has an invalid id."}
                    end
                    set roi_rest to text.slice(roi_line, roi_space1 + 1, length(roi_line) - roi_space1 - 1)
                    set roi_space2 to text.index_of(roi_rest, " ")
                    set roi_offset_text to roi_rest
                    set roi_len_text to ""
                    if roi_space2 is not nothing then
                        set roi_offset_text to text.slice(roi_rest, 0, roi_space2)
                        set roi_len_text to text.slice(roi_rest, roi_space2 + 1, length(roi_rest) - roi_space2 - 1)
                    end
                    set roi_offset to parse_uint_text(roi_offset_text)
                    if roi_offset is nothing then
                        give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: "Object index has an invalid offset."}
                    end
                    set roi_record_len to 0
                    if roi_len_text is not "" then
                        set roi_len_val to parse_uint_text(roi_len_text)
                        if roi_len_val is nothing then
                            give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: "Object index has an invalid length."}
                        end
                        set roi_record_len to roi_len_val
                    end
                    set roi_ids to push(roi_ids, roi_id)
                    set roi_offsets to push(roi_offsets, roi_offset)
                    set roi_lengths to push(roi_lengths, roi_record_len)
                end
            end
            set roi_has_offsets to yes
            if length(roi_ids) > 0 then
                set roi_last_pos to length(roi_ids) - 1
                if roi_lengths[roi_last_pos] > 0 then
                    set roi_length to roi_offsets[roi_last_pos] + roi_lengths[roi_last_pos]
                    set roi_has_length to yes
                end
            else
                set roi_has_offsets to no
            end
        end
        give back {ok: yes, ids: roi_ids, present: yes, length: roi_length, has_length: roi_has_length, offsets: roi_offsets, lengths: roi_lengths, has_offsets: roi_has_offsets, ends_newline: roi_ends_newline, message: ""}
    end

    to read_object_db_lenient(rdb_repo)
        if not files.exists(rdb_repo.objects_path) then
            give back {ok: yes, records: [], ids: [], text: "", errors: [], message: ""}
        end
        set rdb_raw to ""
        try
            set rdb_raw to files.read(rdb_repo.objects_path)
        catch error of Error rdb_problem
            give back {ok: no, records: [], ids: [], text: "", errors: [], message: "Cannot read object database: " + rdb_problem.message}
        end
        if text_byte_length(rdb_raw) > MAX_OBJECT_DB_BYTES then
            give back {ok: no, records: [], ids: [], text: "", errors: [], message: "Object database exceeds the maximum size."}
        end
        set rdb_records to []
        set rdb_ids to []
        set rdb_errors to []
        set rdb_count to 0
        for each rdb_line in text.split(rdb_raw, "\n")
            if trim(rdb_line) is not "" then
                set rdb_count to rdb_count + 1
                if rdb_count > MAX_OBJECT_RECORDS then
                    give back {ok: no, records: [], ids: [], text: rdb_raw, errors: rdb_errors, message: "Object database has too many records."}
                end
                if text_byte_length(rdb_line) > MAX_OBJECT_RECORD_BYTES then
                    set rdb_errors to push(rdb_errors, "Corrupt object database: object record is too large.")
                else
                    set rdb_parsed to parse_object_line(rdb_line)
                    if rdb_parsed.ok is no then
                        set rdb_errors to push(rdb_errors, "Corrupt object database: " + rdb_parsed.message)
                    else if rdb_parsed.id is in rdb_ids then
                        set rdb_errors to push(rdb_errors, "Duplicate object record: " + rdb_parsed.id)
                    else
                        set rdb_ids to push(rdb_ids, rdb_parsed.id)
                        set rdb_records to push(rdb_records, {id: rdb_parsed.id, obj: rdb_parsed.obj, ok: rdb_parsed.ok})
                    end
                end
            end
        end
        give back {ok: yes, records: rdb_records, ids: rdb_ids, text: rdb_raw, errors: rdb_errors, message: ""}
    end

    to read_object_db(rdb_repo)
        set rdb_lenient to read_object_db_lenient(rdb_repo)
        if rdb_lenient.ok is no then
            give back {ok: no, records: [], ids: [], text: "", message: rdb_lenient.message}
        end
        if length(rdb_lenient.errors) > 0 then
            give back {ok: no, records: [], ids: [], text: rdb_lenient.text, message: rdb_lenient.errors[0]}
        end
        give back {ok: yes, records: rdb_lenient.records, ids: rdb_lenient.ids, text: rdb_lenient.text, message: ""}
    end

    to find_object_record(for_repo, for_id, for_strict)
        if not files.exists(for_repo.objects_path) then
            give back {ok: no, id: for_id, obj: nothing, message: "Object not found: " + for_id}
        end
        set for_raw to ""
        try
            set for_raw to files.read(for_repo.objects_path)
        catch error of Error for_problem
            give back {ok: no, id: for_id, obj: nothing, message: "Cannot read object database: " + for_problem.message}
        end
        if text_byte_length(for_raw) > MAX_OBJECT_DB_BYTES then
            give back {ok: no, id: for_id, obj: nothing, message: "Object database exceeds the maximum size."}
        end
        set for_seen to []
        set for_count to 0
        for each for_line in text.split(for_raw, "\n")
            if trim(for_line) is not "" then
                set for_count to for_count + 1
                if for_count > MAX_OBJECT_RECORDS then
                    give back {ok: no, id: for_id, obj: nothing, message: "Object database has too many records."}
                end
                if text_byte_length(for_line) > MAX_OBJECT_RECORD_BYTES then
                    if for_strict is yes then
                        give back {ok: no, id: for_id, obj: nothing, message: "Corrupt object database: object record is too large."}
                    end
                else
                    set for_parsed to parse_object_line(for_line)
                    if for_parsed.ok is no then
                        set for_line_sep to text.index_of(for_line, " ")
                        set for_line_id to ""
                        if for_line_sep is not nothing and for_line_sep > 0 then
                            set for_line_id to text.slice(for_line, 0, for_line_sep)
                        end
                        if for_strict is yes or for_line_id is for_id then
                            give back {ok: no, id: for_id, obj: nothing, message: "Corrupt object database: " + for_parsed.message}
                        end
                    else if for_parsed.id is in for_seen then
                        if for_strict is yes or for_parsed.id is for_id then
                            give back {ok: no, id: for_id, obj: nothing, message: "Duplicate object record: " + for_parsed.id}
                        end
                    else
                        set for_seen to push(for_seen, for_parsed.id)
                        if for_parsed.id is for_id then
                            give back {ok: yes, id: for_id, obj: for_parsed.obj, message: ""}
                        end
                    end
                end
            end
        end
        give back {ok: no, id: for_id, obj: nothing, message: "Object not found: " + for_id}
    end

    to lookup_object_indexed(lui_repo, lui_id, lui_strict)
        set lui_index to read_object_index(lui_repo)
        if lui_index.ok is yes and lui_index.present is yes then
            set lui_raw to ""
            set lui_usable to yes
            if files.exists(lui_repo.objects_path) then
                try
                    set lui_raw to files.read(lui_repo.objects_path)
                catch error of Error lui_problem
                    give back {ok: no, id: lui_id, obj: nothing, message: "Cannot read object database: " + lui_problem.message}
                end
            end
            if text_byte_length(lui_raw) > MAX_OBJECT_DB_BYTES then
                give back {ok: no, id: lui_id, obj: nothing, message: "Object database exceeds the maximum size."}
            end
            if lui_index.has_length is yes then
                if lui_index.length is not length(lui_raw) then
                    set lui_usable to no
                end
            else
                set lui_usable to no
            end
            if lui_usable is yes then
                if not (lui_id is in lui_index.ids) then
                    // A stale index that still matches in byte length must not
                    // hide real records; fall back to a full scan.
                    give back find_object_record(lui_repo, lui_id, lui_strict)
                end
                if lui_index.has_offsets is yes then
                    set lui_pos to 0
                    while lui_pos < length(lui_index.ids)
                        if lui_index.ids[lui_pos] is lui_id then
                            set lui_offset to lui_index.offsets[lui_pos]
                            if lui_offset < length(lui_raw) then
                                set lui_rest to text.slice(lui_raw, lui_offset, length(lui_raw) - lui_offset)
                                set lui_nl to text.index_of(lui_rest, "\n")
                                set lui_line to lui_rest
                                if lui_nl is not nothing then
                                    set lui_line to text.slice(lui_rest, 0, lui_nl)
                                end
                                if trim(lui_line) is not "" and text_byte_length(lui_line) <= MAX_OBJECT_RECORD_BYTES then
                                    set lui_parsed to parse_object_line(lui_line)
                                    if lui_parsed.ok is yes and lui_parsed.id is lui_id then
                                        give back {ok: yes, id: lui_id, obj: lui_parsed.obj, message: ""}
                                    end
                                end
                            end
                            // Stale or corrupt index entry: fall back to a full scan.
                            give back find_object_record(lui_repo, lui_id, lui_strict)
                        end
                        set lui_pos to lui_pos + 1
                    end
                    give back find_object_record(lui_repo, lui_id, lui_strict)
                end
                // No offsets recorded: use only the validated negative cache.
                give back find_object_record(lui_repo, lui_id, lui_strict)
            end
        end
        give back find_object_record(lui_repo, lui_id, lui_strict)
    end

    to read_object_lenient(rol_repo, rol_id)
        if not is_text(rol_id) then
            give back {ok: no, id: "", obj: nothing, message: "Object id must be text."}
        end
        if is_blank_text(rol_id) or has_control_char(rol_id) then
            give back {ok: no, id: "", obj: nothing, message: "Object id must be non-empty text without control characters."}
        end
        set rol_found to lookup_object_indexed(rol_repo, rol_id, no)
        if rol_found.ok is no then
            give back {ok: no, id: rol_id, obj: nothing, message: rol_found.message}
        end
        give back {ok: yes, id: rol_id, obj: rol_found.obj, message: ""}
    end

    to object_exists(oex_repo, oex_id)
        if not is_text(oex_id) or is_blank_text(oex_id) or has_control_char(oex_id) then
            give back no
        end
        // Existence checks tolerate torn records so callers can still see and
        // repair valid objects; mutation uses read_object_db, which is strict.
        set oex_found to lookup_object_indexed(oex_repo, oex_id, no)
        give back oex_found.ok
    end

    to write_object(wob_repo, wob_object)
        set wob_checked to object_valid(wob_object)
        if wob_checked.ok is no then
            give back {ok: no, id: "", obj: wob_object, created: no, message: wob_checked.message}
        end
        set wob_id to object_id(wob_object)
        // acquire_lock_aged(0) refuses a lock whose owning PID is alive, so if
        // the command dispatcher already holds the repo lock this API does not
        // deadlock; it reuses the existing lock and only releases a lock it
        // acquired itself.
        set wob_status to lock_status(wob_repo, 0)
        set wob_own_lock to no
        set wob_lock_token to ""
        if wob_status.exists is no then
            set wob_acquired to acquire_lock(wob_repo)
            if wob_acquired.ok is no then
                give back {ok: no, id: wob_id, obj: wob_object, created: no, message: wob_acquired.message}
            end
            set wob_own_lock to yes
            set wob_lock_token to wob_acquired.token
        else if wob_status.valid is no then
            give back {ok: no, id: wob_id, obj: wob_object, created: no, message: "Repository is locked: " + wob_repo.lock_path + " (unreadable lock; use 'unlock' to remove it)"}
        else
            set wob_caller_token to ""
            if is_text(wob_repo.write_token) then
                set wob_caller_token to wob_repo.write_token
            end
            if wob_caller_token is not wob_status.token then
                give back {ok: no, id: wob_id, obj: wob_object, created: no, message: "Repository is locked: " + wob_repo.lock_path}
            end
        end
        // Fast path: trust the persisted index only when its digest still
        // matches the raw database. Any mismatch falls back to strict parsing
        // so corrupt records are never silently appended over.
        set wob_raw to ""
        if files.exists(wob_repo.objects_path) then
            try
                set wob_raw to files.read(wob_repo.objects_path)
            catch error of Error wob_read_problem
                if wob_own_lock is yes then
                    release_lock_owned(wob_repo, wob_lock_token)
                end
                give back {ok: no, id: wob_id, obj: wob_object, created: no, message: "Cannot read object database: " + wob_read_problem.message}
            end
        end
        if text_byte_length(wob_raw) > MAX_OBJECT_DB_BYTES then
            if wob_own_lock is yes then
                release_lock_owned(wob_repo, wob_lock_token)
            end
            give back {ok: no, id: wob_id, obj: wob_object, created: no, message: "Object database exceeds the maximum size."}
        end
        set wob_index to read_object_index(wob_repo)
        set wob_trusted to no
        set wob_ids to []
        set wob_offsets to []
        if wob_index.ok is yes and wob_index.present is yes and wob_index.has_length is yes then
            if wob_index.length is length(wob_raw) then
                set wob_trusted to yes
                set wob_ids to wob_index.ids
                if wob_index.has_offsets is yes then
                    set wob_offsets to wob_index.offsets
                else
                    set wob_trusted to no
                end
            end
        end
        if wob_trusted is no then
            set wob_db to read_object_db(wob_repo)
            if wob_db.ok is no then
                if wob_own_lock is yes then
                    release_lock_owned(wob_repo, wob_lock_token)
                end
                give back {ok: no, id: wob_id, obj: wob_object, created: no, message: wob_db.message}
            end
            set wob_ids to wob_db.ids
            set wob_raw to wob_db.text
            set wob_offsets to []
            set wob_layout to object_db_layout(wob_raw)
            if length(wob_layout.ids) is length(wob_ids) then
                set wob_offsets to wob_layout.offsets
            end
        end
        if wob_id is in wob_ids then
            // Heal missing/stale index and report a failed rewrite honestly.
            set wob_healed to write_object_index(wob_repo, wob_ids)
            if wob_own_lock is yes then
                release_lock_owned(wob_repo, wob_lock_token)
            end
            if wob_healed.ok is no then
                give back {ok: no, id: wob_id, obj: wob_object, created: no, message: "Cannot write object index: " + wob_healed.message}
            end
            give back {ok: yes, id: wob_id, obj: wob_object, created: no, message: ""}
        end
        set wob_prefix to ""
        if wob_raw is not "" and not ends_with(wob_raw, "\n") then
            set wob_prefix to "\n"
        end
        set wob_line to wob_prefix + wob_id + " " + json.stringify(wob_object) + "\n"
        try
            files.append(wob_repo.objects_path, wob_line)
        catch error of Error wob_problem
            if wob_own_lock is yes then
                release_lock_owned(wob_repo, wob_lock_token)
            end
            give back {ok: no, id: wob_id, obj: wob_object, created: no, message: "Cannot write obj: " + wob_problem.message}
        end
        set wob_new_ids to push(wob_ids, wob_id)
        set wob_new_length to length(wob_raw) + length(wob_line)
        set wob_new_offsets to []
        set wob_new_record_len to 0
        if length(wob_offsets) is length(wob_ids) then
            set wob_new_offset to length(wob_raw) + length(wob_prefix)
            set wob_new_offsets to push(wob_offsets, wob_new_offset)
            set wob_new_record_len to length(wob_line) - length(wob_prefix)
        end
        set wob_index_appended to no
        if wob_new_record_len > 0 and wob_trusted is yes and wob_index.ends_newline is yes and files.exists(wob_repo.object_index_path) then
            if not path_appears_symlink(wob_repo.object_index_path, nothing) then
                try
                    files.append(wob_repo.object_index_path, wob_id + " " + to_text(wob_new_offset) + " " + to_text(wob_new_record_len) + "\n")
                    set wob_index_appended to yes
                catch error
                    set wob_index_appended to no
                end
            end
        end
        if wob_index_appended is no then
            set wob_rewritten to write_object_index_state(wob_repo, wob_new_ids, wob_new_length, wob_new_offsets)
            if wob_rewritten.ok is no then
                if wob_own_lock is yes then
                    release_lock_owned(wob_repo, wob_lock_token)
                end
                give back {ok: no, id: wob_id, obj: wob_object, created: yes, message: "Cannot write object index: " + wob_rewritten.message}
            end
        end
        if wob_own_lock is yes then
            release_lock_owned(wob_repo, wob_lock_token)
        end
        give back {ok: yes, id: wob_id, obj: wob_object, created: yes, message: ""}
    end

    to read_object(rob_repo, rob_id)
        if not is_text(rob_id) then
            give back {ok: no, id: "", obj: nothing, message: "Object id must be text."}
        end
        if is_blank_text(rob_id) or has_control_char(rob_id) then
            give back {ok: no, id: "", obj: nothing, message: "Object id must be non-empty text without control characters."}
        end
        set rob_found to lookup_object_indexed(rob_repo, rob_id, no)
        if rob_found.ok is no then
            give back {ok: no, id: rob_id, obj: nothing, message: rob_found.message}
        end
        give back {ok: yes, id: rob_id, obj: rob_found.obj, message: ""}
    end

    to list_objects(lob_repo)
        set lob_db to read_object_db(lob_repo)
        if lob_db.ok is no then
            give back {ok: no, ids: [], message: lob_db.message}
        end
        give back {ok: yes, ids: sort(lob_db.ids), message: ""}
    end

    to object_stats(ost_repo)
        set ost_db to read_object_db(ost_repo)
        if ost_db.ok is no then
            give back {ok: no, total: 0, blobs: 0, trees: 0, commits: 0, path: ost_repo.objects_path, message: ost_db.message}
        end
        set ost_blobs to 0
        set ost_trees to 0
        set ost_commits to 0
        for each ost_record in ost_db.records
            if ost_record.ok is yes and is_record(ost_record.obj) then
                if ost_record.obj.type is OBJECT_BLOB then
                    set ost_blobs to ost_blobs + 1
                else if ost_record.obj.type is OBJECT_TREE then
                    set ost_trees to ost_trees + 1
                else if ost_record.obj.type is OBJECT_COMMIT then
                    set ost_commits to ost_commits + 1
                end
            end
        end
        give back {ok: yes, total: length(ost_db.ids), blobs: ost_blobs, trees: ost_trees, commits: ost_commits, path: ost_repo.objects_path, message: ""}
    end

    // ---- blobs, trees and commits ------------------------------------------

    to write_blob(wbl_repo, wbl_content)
        if not is_text(wbl_content) then
            give back {ok: no, id: "", size: 0, message: "Blob content must be text."}
        end
        set wbl_result to write_object(wbl_repo, {type: OBJECT_BLOB, content: wbl_content})
        give back {ok: wbl_result.ok, id: wbl_result.id, size: length(bytes_from_text(wbl_content)), created: wbl_result.created, message: wbl_result.message}
    end

    to read_blob(rbl_repo, rbl_id)
        set rbl_read to read_object_lenient(rbl_repo, rbl_id)
        if rbl_read.ok is no then
            give back {ok: no, id: rbl_id, content: "", message: rbl_read.message}
        end
        if rbl_read.obj.type is not OBJECT_BLOB then
            give back {ok: no, id: rbl_id, content: "", message: "Object is not a blob: " + rbl_id}
        end
        give back {ok: yes, id: rbl_id, content: rbl_read.obj.content, message: ""}
    end

    to write_tree(wtr_repo, wtr_entries)
        if not is_list(wtr_entries) then
            give back {ok: no, id: "", entries: [], message: "Tree entries must be a list."}
        end
        if length(wtr_entries) > MAX_TREE_ENTRIES then
            give back {ok: no, id: "", entries: [], message: "Tree has too many entries."}
        end
        set wtr_normalized to []
        set wtr_names to []
        for each wtr_entry in wtr_entries
            set wtr_result to normalize_tree_entry(wtr_entry)
            if wtr_result.ok is no then
                give back {ok: no, id: "", entries: [], message: wtr_result.message}
            end
            if wtr_result.entry.name is in wtr_names then
                give back {ok: no, id: "", entries: [], message: "Tree has a duplicate name: " + wtr_result.entry.name}
            end
            set wtr_names to push(wtr_names, wtr_result.entry.name)
            set wtr_normalized to push(wtr_normalized, wtr_result.entry)
        end
        set wtr_sorted to sort(wtr_normalized, "name")
        set wtr_written to write_object(wtr_repo, {type: OBJECT_TREE, entries: wtr_sorted})
        give back {ok: wtr_written.ok, id: wtr_written.id, entries: wtr_sorted, created: wtr_written.created, message: wtr_written.message}
    end

    to read_tree(rtd_repo, rtd_id)
        set rtd_read to read_object(rtd_repo, rtd_id)
        if rtd_read.ok is no then
            give back {ok: no, id: rtd_id, entries: [], message: rtd_read.message}
        end
        if rtd_read.obj.type is not OBJECT_TREE then
            give back {ok: no, id: rtd_id, entries: [], message: "Object is not a tree: " + rtd_id}
        end
        give back {ok: yes, id: rtd_id, entries: rtd_read.obj.entries, message: ""}
    end

    to path_parts(pps_path)
        give back valid_relative_path(pps_path)
    end

    to lookup_built(lkb_built, lkb_prefix)
        for each lkb_item in lkb_built
            if lkb_item.prefix is lkb_prefix then
                give back lkb_item.id
            end
        end
        give back nothing
    end

    to build_tree(btr_repo, btr_entries)
        set btr_stack to [{prefix: "", entries: btr_entries, state: "enter"}]
        set btr_built to []
        set btr_final to ""
        set btr_final_entries to []
        while length(btr_stack) > 0
            set btr_task to btr_stack[length(btr_stack) - 1]
            set btr_stack to take(btr_stack, length(btr_stack) - 1)
            set btr_names to []
            for each btr_entry in btr_task.entries
                set btr_parts to text.split(btr_entry.path, "/")
                set btr_first to btr_parts[0]
                if not (btr_first is in btr_names) then
                    set btr_names to push(btr_names, btr_first)
                end
            end
            set btr_names to sort(btr_names)
            if btr_task.state is "enter" then
                set btr_stack to push(btr_stack, {prefix: btr_task.prefix, entries: btr_task.entries, state: "exit"})
                for each btr_name in btr_names
                    set btr_file_entry to nothing
                    set btr_child_entries to []
                    for each btr_entry in btr_task.entries
                        set btr_parts to text.split(btr_entry.path, "/")
                        if btr_parts[0] is btr_name then
                            if length(btr_parts) is 1 then
                                if btr_file_entry is not nothing then
                                    give back {ok: no, id: "", entries: [], message: "Duplicate path: " + btr_entry.path}
                                end
                                set btr_file_entry to btr_entry
                            else
                                set btr_child_path to join(skip(btr_parts, 1), "/")
                                set btr_child_entries to push(btr_child_entries, {path: btr_child_path, id: btr_entry.id, mode: btr_entry.mode})
                            end
                        end
                    end
                    if btr_file_entry is not nothing and length(btr_child_entries) > 0 then
                        give back {ok: no, id: "", entries: [], message: "Path is both a file and a directory: " + btr_name}
                    end
                    if length(btr_child_entries) > 0 then
                        set btr_stack to push(btr_stack, {prefix: btr_task.prefix + btr_name + "/", entries: btr_child_entries, state: "enter"})
                    end
                end
            else
                set btr_tree_entries to []
                for each btr_name in btr_names
                    set btr_file_entry to nothing
                    set btr_child_entries to []
                    for each btr_entry in btr_task.entries
                        set btr_parts to text.split(btr_entry.path, "/")
                        if btr_parts[0] is btr_name then
                            if length(btr_parts) is 1 then
                                set btr_file_entry to btr_entry
                            else
                                set btr_child_path to join(skip(btr_parts, 1), "/")
                                set btr_child_entries to push(btr_child_entries, {path: btr_child_path, id: btr_entry.id, mode: btr_entry.mode})
                            end
                        end
                    end
                    if btr_file_entry is not nothing then
                        set btr_tree_entries to push(btr_tree_entries, {mode: btr_file_entry.mode, name: btr_name, id: btr_file_entry.id})
                    else
                        set btr_child_prefix to btr_task.prefix + btr_name + "/"
                        set btr_child_id to lookup_built(btr_built, btr_child_prefix)
                        if btr_child_id is nothing then
                            give back {ok: no, id: "", entries: [], message: "Missing built subtree: " + btr_child_prefix}
                        end
                        set btr_tree_entries to push(btr_tree_entries, {mode: MODE_TREE, name: btr_name, id: btr_child_id})
                    end
                end
                set btr_written to write_tree(btr_repo, btr_tree_entries)
                if btr_written.ok is no then
                    give back btr_written
                end
                set btr_built to push(btr_built, {prefix: btr_task.prefix, id: btr_written.id})
                if btr_task.prefix is "" then
                    set btr_final to btr_written.id
                    set btr_final_entries to btr_tree_entries
                end
            end
        end
        give back {ok: yes, id: btr_final, entries: btr_final_entries, message: ""}
    end

    to write_tree_from_paths(wtp_repo, wtp_entries)
        if not is_list(wtp_entries) then
            give back {ok: no, id: "", entries: [], message: "Path entries must be a list."}
        end
        for each wtp_entry in wtp_entries
            if not is_record(wtp_entry) then
                give back {ok: no, id: "", entries: [], message: "Path entry must be an object."}
            end
            set wtp_parts to path_parts(wtp_entry.path)
            if wtp_parts.ok is no then
                give back {ok: no, id: "", entries: [], message: wtp_parts.message}
            end
            if tree_kind(wtp_entry.mode) is OBJECT_TREE then
                give back {ok: no, id: "", entries: [], message: "File path cannot use a tree mode: " + wtp_entry.path}
            end
        end
        give back build_tree(wtp_repo, wtp_entries)
    end

    to write_tree_from_files(wtf_repo, wtf_files)
        if not is_list(wtf_files) then
            give back {ok: no, id: "", entries: [], blobs: [], message: "Files must be a list."}
        end
        set wtf_entries to []
        set wtf_blobs to []
        for each wtf_file in wtf_files
            if not is_record(wtf_file) then
                give back {ok: no, id: "", entries: [], blobs: [], message: "File entry must be an object."}
            end
            if not is_text(wtf_file.path) or not is_text(wtf_file.content) then
                give back {ok: no, id: "", entries: [], blobs: [], message: "File entry needs a text path and text content."}
            end
            set wtf_mode to MODE_FILE
            if is_text(wtf_file.mode) then
                set wtf_mode to wtf_file.mode
            end
            set wtf_written to write_blob(wtf_repo, wtf_file.content)
            if wtf_written.ok is no then
                give back {ok: no, id: "", entries: [], blobs: [], message: wtf_written.message}
            end
            set wtf_entries to push(wtf_entries, {path: wtf_file.path, id: wtf_written.id, mode: wtf_mode})
            set wtf_blobs to push(wtf_blobs, {path: wtf_file.path, id: wtf_written.id})
        end
        set wtf_tree to write_tree_from_paths(wtf_repo, wtf_entries)
        give back {ok: wtf_tree.ok, id: wtf_tree.id, entries: wtf_tree.entries, blobs: wtf_blobs, message: wtf_tree.message}
    end

    to flatten_tree(flt_repo, flt_id)
        if not is_text(flt_id) or is_blank_text(flt_id) or has_control_char(flt_id) then
            give back {ok: no, id: flt_id, entries: [], message: "Tree id must be non-empty text (maximum depth " + to_text(MAX_TREE_DEPTH) + ")."}
        end
        set flt_stack to [{id: flt_id, prefix: "", depth: 0, ancestors: []}]
        set flt_result to []
        set flt_visited to 0
        while length(flt_stack) > 0
            set flt_item to flt_stack[length(flt_stack) - 1]
            set flt_stack to take(flt_stack, length(flt_stack) - 1)
            if flt_item.depth > MAX_TREE_DEPTH then
                give back {ok: no, id: flt_id, entries: [], message: "Tree nesting exceeds the maximum depth of " + to_text(MAX_TREE_DEPTH) + "."}
            end
            set flt_visited to flt_visited + 1
            if flt_visited > MAX_TREE_ENTRIES then
                give back {ok: no, id: flt_id, entries: [], message: "Tree has too many nodes."}
            end
            set flt_read to read_tree(flt_repo, flt_item.id)
            if flt_read.ok is no then
                give back {ok: no, id: flt_id, entries: [], message: flt_read.message}
            end
            for each flt_entry in flt_read.entries
                set flt_kind to tree_kind(flt_entry.mode)
                if flt_kind is OBJECT_TREE then
                    if flt_entry.id is in flt_item.ancestors then
                        give back {ok: no, id: flt_id, entries: [], message: "Tree contains a cycle: " + flt_entry.id}
                    end
                    set flt_ancestors to push(flt_item.ancestors, flt_item.id)
                    set flt_stack to push(flt_stack, {id: flt_entry.id, prefix: flt_item.prefix + flt_entry.name + "/", depth: flt_item.depth + 1, ancestors: flt_ancestors})
                else
                    set flt_result to push(flt_result, {path: flt_item.prefix + flt_entry.name, id: flt_entry.id, mode: flt_entry.mode, type: flt_kind})
                    if length(flt_result) > MAX_TREE_ENTRIES then
                        give back {ok: no, id: flt_id, entries: [], message: "Tree has too many entries."}
                    end
                end
            end
        end
        give back {ok: yes, id: flt_id, entries: sort(flt_result, "path"), message: ""}
    end

    to number_or_nothing(non_text)
        if not is_text(non_text) then
            give back nothing
        end
        set non_trimmed to trim(non_text)
        if non_trimmed is "" then
            give back nothing
        end
        // Reject leading/trailing whitespace and non-canonical numeric forms so
        // CLI/API callers cannot smuggle NaN/Infinity/1e309-style values.
        if non_trimmed is not non_text then
            give back nothing
        end
        set non_index to 0
        set non_seen_digit to no
        set non_seen_dot to no
        while non_index < length(non_trimmed)
            set non_ch to text.slice(non_trimmed, non_index, 1)
            if non_ch is "-" then
                if non_index is not 0 then
                    give back nothing
                end
            else if non_ch is "." then
                if non_seen_dot is yes then
                    give back nothing
                end
                set non_seen_dot to yes
            else if text.index_of("0123456789", non_ch) is not nothing then
                set non_seen_digit to yes
            else
                give back nothing
            end
            set non_index to non_index + 1
        end
        if non_seen_digit is no then
            give back nothing
        end
        set non_value to nothing
        try
            set non_value to to_number(non_trimmed)
        catch error
            give back nothing
        end
        if not is_number(non_value) then
            give back nothing
        end
        // Reject non-finite values (Infinity/-Infinity/NaN) and absurd magnitudes.
        if non_value > 9007199254740991 then
            give back nothing
        end
        if non_value < -9007199254740991 then
            give back nothing
        end
        if (non_value - non_value) is not 0 then
            give back nothing
        end
        give back non_value
    end

    to normalize_author(naa_author, naa_timestamp)
        set naa_name to "Redblue"
        set naa_email to "redblue@example.invalid"
        set naa_time to 0
        if is_number(naa_timestamp) then
            if (naa_timestamp - naa_timestamp) is not 0 then
                give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author timestamp must be a finite number."}
            end
            if naa_timestamp < 0 or naa_timestamp > 9007199254740991 then
                give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author timestamp is out of range."}
            end
            if floor(naa_timestamp) is not naa_timestamp then
                give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author timestamp must be a whole number."}
            end
            set naa_time to floor(naa_timestamp)
        else if naa_timestamp is nothing then
            // Omitted timestamp from the CLI means "now"; any other non-number
            // is a validation error instead of a silent time substitution.
            set naa_time to floor(time_now().seconds)
        else
            give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author timestamp must be a number."}
        end
        if is_text(naa_author) then
            set naa_clean to trim(naa_author)
            if naa_clean is "" then
                give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author must not be empty."}
            end
            if has_control_char(naa_clean) then
                give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author must not contain control characters."}
            end
            set naa_open to text.index_of(naa_clean, "<")
            set naa_close to text.index_of(naa_clean, ">")
            if naa_open is nothing then
                if contains(naa_clean, ">") then
                    give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author is malformed."}
                end
                set naa_name to naa_clean
            else
                if naa_close is nothing or naa_close <= naa_open then
                    give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author is malformed."}
                end
                if text.index_of(text.slice(naa_clean, naa_open + 1, length(naa_clean) - naa_open - 1), "<") is not nothing then
                    give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author is malformed."}
                end
                if text.index_of(text.slice(naa_clean, naa_close + 1, length(naa_clean) - naa_close - 1), ">") is not nothing then
                    give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author is malformed."}
                end
                set naa_name to trim(text.slice(naa_clean, 0, naa_open))
                set naa_email to trim(text.slice(naa_clean, naa_open + 1, naa_close - naa_open - 1))
                set naa_tail to trim(text.slice(naa_clean, naa_close + 1, length(naa_clean) - naa_close - 1))
                if naa_tail is not "" then
                    give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author is malformed."}
                end
            end
        else if is_record(naa_author) then
            if is_text(naa_author.name) then
                set naa_name to naa_author.name
            else
                give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author name must be text."}
            end
            if is_text(naa_author.email) then
                set naa_email to naa_author.email
            else
                give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author email must be text."}
            end
            if is_number(naa_author.time) then
                if (naa_author.time - naa_author.time) is not 0 then
                    give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author timestamp must be a finite number."}
                end
                if naa_author.time < 0 or naa_author.time > 9007199254740991 then
                    give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author timestamp is out of range."}
                end
                if floor(naa_author.time) is not naa_author.time then
                    give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author timestamp must be a whole number."}
                end
                set naa_time to floor(naa_author.time)
            else if naa_author.time is not nothing then
                give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author timestamp must be a number."}
            end
        else
            give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author must be text or an identity object."}
        end
        if not identity_name_valid(naa_name) then
            give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author name is invalid."}
        end
        if not identity_email_valid(naa_email) then
            give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author email is invalid."}
        end
        give back {ok: yes, identity: {name: naa_name, email: naa_email, time: naa_time}, name: naa_name, email: naa_email, time: naa_time, message: ""}
    end

    to write_commit(wcm_repo, wcm_tree, wcm_parents, wcm_author, wcm_message, wcm_timestamp)
        if is_blank_text(wcm_tree) then
            give back {ok: no, id: "", commit: nothing, message: "Commit tree id must be non-empty text."}
        end
        set wcm_tree_read to read_tree(wcm_repo, wcm_tree)
        if wcm_tree_read.ok is no then
            give back {ok: no, id: "", commit: nothing, message: "Cannot read commit tree: " + wcm_tree_read.message}
        end
        if not is_list(wcm_parents) then
            give back {ok: no, id: "", commit: nothing, message: "Commit parents must be a list."}
        end
        for each wcm_parent in wcm_parents
            set wcm_parent_read to read_object(wcm_repo, wcm_parent)
            if wcm_parent_read.ok is no then
                give back {ok: no, id: "", commit: nothing, message: "Cannot read commit parent: " + wcm_parent_read.message}
            end
            if wcm_parent_read.obj.type is not OBJECT_COMMIT then
                give back {ok: no, id: "", commit: nothing, message: "Parent is not a commit: " + wcm_parent}
            end
        end
        if not is_text(wcm_message) then
            give back {ok: no, id: "", commit: nothing, message: "Commit message must be text."}
        end
        set wcm_identity_result to normalize_author(wcm_author, wcm_timestamp)
        if wcm_identity_result.ok is no then
            give back {ok: no, id: "", commit: nothing, message: wcm_identity_result.message}
        end
        set wcm_identity to wcm_identity_result.identity
        set wcm_object to {type: OBJECT_COMMIT, tree: wcm_tree, parents: wcm_parents, author: wcm_identity, committer: wcm_identity, message: wcm_message}
        set wcm_written to write_object(wcm_repo, wcm_object)
        give back {ok: wcm_written.ok, id: wcm_written.id, commit: wcm_object, created: wcm_written.created, message: wcm_written.message}
    end

    to commit_tree(ctr_repo, ctr_tree, ctr_parents, ctr_author, ctr_message, ctr_timestamp)
        give back write_commit(ctr_repo, ctr_tree, ctr_parents, ctr_author, ctr_message, ctr_timestamp)
    end

    to read_commit(rcm_repo, rcm_id)
        set rcm_read to read_object(rcm_repo, rcm_id)
        if rcm_read.ok is no then
            give back {ok: no, id: rcm_id, commit: nothing, message: rcm_read.message}
        end
        if rcm_read.obj.type is not OBJECT_COMMIT then
            give back {ok: no, id: rcm_id, commit: nothing, message: "Object is not a commit: " + rcm_id}
        end
        give back {ok: yes, id: rcm_id, commit: rcm_read.obj, message: ""}
    end

    // ---- refs and HEAD ------------------------------------------------------

    to load_refs(lrf_repo)
        if not files.exists(lrf_repo.refs_path) then
            give back {ok: yes, refs: [], message: ""}
        end
        set lrf_text to ""
        try
            set lrf_text to files.read(lrf_repo.refs_path)
        catch error of Error lrf_problem
            give back {ok: no, refs: [], message: "Cannot read refs: " + lrf_problem.message}
        end
        if text_byte_length(lrf_text) > MAX_REF_BYTES then
            give back {ok: no, refs: [], message: "Refs file exceeds the maximum size."}
        end
        if trim(lrf_text) is "" then
            give back {ok: yes, refs: [], message: ""}
        end
        set lrf_parsed to nothing
        try
            set lrf_parsed to json.parse(lrf_text)
        catch error
            give back {ok: no, refs: [], message: "Refs file is not valid JSON."}
        end
        if not is_list(lrf_parsed) then
            give back {ok: no, refs: [], message: "Refs file must hold a list."}
        end
        if length(lrf_parsed) > MAX_REF_RECORDS then
            give back {ok: no, refs: [], message: "Refs file has too many entries."}
        end
        for each lrf_ref in lrf_parsed
            if not is_record(lrf_ref) then
                give back {ok: no, refs: [], message: "Refs file has an invalid entry."}
            end
            if not is_text(lrf_ref.name) then
                give back {ok: no, refs: [], message: "Refs file has an invalid entry."}
            end
            if not is_text(lrf_ref.id) then
                give back {ok: no, refs: [], message: "Refs file has an invalid entry."}
            end
            // Keep syntactically safe names outside refs/ loadable so fsck can
            // report them explicitly instead of hiding them behind a parse error.
            if not ref_name_safe(lrf_ref.name) then
                give back {ok: no, refs: [], message: "Refs file has an invalid ref name."}
            end
            if is_blank_text(lrf_ref.id) or has_control_char(lrf_ref.id) or has_combining_mark(lrf_ref.id) then
                give back {ok: no, refs: [], message: "Refs file has an invalid ref id."}
            end
        end
        give back {ok: yes, refs: lrf_parsed, message: ""}
    end

    to refresh_lock(rfl_repo, rfl_token)
        set rfl_status to lock_status(rfl_repo, 0)
        if rfl_status.exists is no then
            give back {ok: no, token: "", time: 0, message: "No lock present."}
        end
        if rfl_status.valid is no then
            give back {ok: no, token: "", time: 0, message: "Lock is unreadable."}
        end
        if is_blank_text(rfl_token) then
            give back {ok: no, token: "", time: 0, message: "A lock token is required to refresh a lock."}
        end
        if rfl_status.token is not rfl_token then
            give back {ok: no, token: "", time: 0, message: "Lock is owned by another process; refusing to refresh it."}
        end
        set rfl_payload to lock_payload(rfl_status.pid, rfl_token)
        set rfl_written to atomic_write_text(rfl_repo.lock_path, json.stringify(rfl_payload) + "\n")
        if rfl_written.ok is no then
            give back {ok: no, token: "", time: 0, message: rfl_written.message}
        end
        set rfl_after to lock_status(rfl_repo, 0)
        if rfl_after.exists is no or rfl_after.valid is no or rfl_after.token is not rfl_token then
            give back {ok: no, token: "", time: 0, message: "Lost the repository lock while refreshing it."}
        end
        give back {ok: yes, token: rfl_token, time: rfl_payload.time, message: ""}
    end

    to repair_repo(rep_repo)
        if not files.exists(rep_repo.objects_path) then
            give back {ok: yes, before: 0, after: 0, dropped: 0, duplicates: 0, repaired: no, message: ""}
        end
        set rep_raw to ""
        try
            set rep_raw to files.read(rep_repo.objects_path)
        catch error of Error rep_problem
            give back {ok: no, before: 0, after: 0, dropped: 0, duplicates: 0, repaired: no, message: "Cannot read object database: " + rep_problem.message}
        end
        if text_byte_length(rep_raw) > MAX_OBJECT_DB_BYTES then
            give back {ok: no, before: 0, after: 0, dropped: 0, duplicates: 0, repaired: no, message: "Object database exceeds the maximum size."}
        end
        set rep_before to 0
        set rep_dropped to 0
        set rep_duplicates to 0
        set rep_ids to []
        set rep_lines to []
        for each rep_line in text.split(rep_raw, "\n")
            if trim(rep_line) is not "" then
                set rep_before to rep_before + 1
                if rep_before > MAX_OBJECT_RECORDS then
                    give back {ok: no, before: rep_before, after: length(rep_ids), dropped: rep_dropped, duplicates: rep_duplicates, repaired: no, message: "Object database has too many records."}
                end
                if text_byte_length(rep_line) > MAX_OBJECT_RECORD_BYTES then
                    set rep_dropped to rep_dropped + 1
                else
                    set rep_parsed to parse_object_line(rep_line)
                    if rep_parsed.ok is no then
                        set rep_dropped to rep_dropped + 1
                    else if rep_parsed.id is in rep_ids then
                        set rep_duplicates to rep_duplicates + 1
                    else
                        set rep_ids to push(rep_ids, rep_parsed.id)
                        set rep_lines to push(rep_lines, rep_parsed.id + " " + json.stringify(rep_parsed.obj))
                    end
                end
            end
        end
        set rep_text to ""
        if length(rep_lines) > 0 then
            set rep_text to join(rep_lines, "\n") + "\n"
        end
        set rep_written to atomic_write_text(rep_repo.objects_path, rep_text)
        if rep_written.ok is no then
            give back {ok: no, before: rep_before, after: length(rep_ids), dropped: rep_dropped, duplicates: rep_duplicates, repaired: no, message: rep_written.message}
        end
        set rep_index to write_object_index(rep_repo, rep_ids)
        if rep_index.ok is no then
            give back {ok: no, before: rep_before, after: length(rep_ids), dropped: rep_dropped, duplicates: rep_duplicates, repaired: no, message: "Cannot write object index: " + rep_index.message}
        end
        set rep_repaired to no
        if rep_dropped > 0 or rep_duplicates > 0 then
            set rep_repaired to yes
        end
        give back {ok: yes, before: rep_before, after: length(rep_ids), dropped: rep_dropped, duplicates: rep_duplicates, repaired: rep_repaired, message: ""}
    end

    to recover_repo(rcv_repo)
        give back repair_repo(rcv_repo)
    end

    to save_refs(srf_repo, srf_refs)
        set srf_written to atomic_write_text(srf_repo.refs_path, json.stringify(srf_refs))
        if srf_written.ok is no then
            give back {ok: no, refs: srf_refs, message: "Cannot write refs: " + srf_written.message}
        end
        give back {ok: yes, refs: srf_refs, message: ""}
    end

    to ref_get(rfg_repo, rfg_name)
        set rfg_loaded to load_refs(rfg_repo)
        if rfg_loaded.ok is no then
            give back {ok: no, name: rfg_name, id: nothing, message: rfg_loaded.message}
        end
        for each rfg_ref in rfg_loaded.refs
            if rfg_ref.name is rfg_name then
                give back {ok: yes, name: rfg_name, id: rfg_ref.id, message: ""}
            end
        end
        give back {ok: yes, name: rfg_name, id: nothing, message: ""}
    end

    to ref_set(rst_repo, rst_name, rst_id)
        if is_blank_text(rst_name) then
            give back {ok: no, refs: [], message: "Ref name must be non-empty text."}
        end
        if not valid_ref_name(rst_name) then
            give back {ok: no, refs: [], message: "Invalid ref name: " + rst_name}
        end
        if not is_text(rst_id) then
            give back {ok: no, refs: [], message: "Ref id must be text."}
        end
        if is_blank_text(rst_id) or has_control_char(rst_id) or has_combining_mark(rst_id) then
            give back {ok: no, refs: [], message: "Ref id must be non-empty text without control characters."}
        end
        if not object_exists(rst_repo, rst_id) then
            give back {ok: no, refs: [], message: "Ref id does not reference an existing object: " + rst_id}
        end
        if starts_with(rst_name, "refs/heads/") then
            set rst_target to read_object_lenient(rst_repo, rst_id)
            if rst_target.ok is no then
                give back {ok: no, refs: [], message: "Ref id does not reference an existing object: " + rst_id}
            end
            if rst_target.obj.type is not OBJECT_COMMIT then
                give back {ok: no, refs: [], message: "Branch ref must point to a commit: " + rst_name}
            end
        end
        set rst_loaded to load_refs(rst_repo)
        if rst_loaded.ok is no then
            give back {ok: no, refs: [], message: rst_loaded.message}
        end
        set rst_refs to []
        set rst_found to no
        for each rst_ref in rst_loaded.refs
            if rst_ref.name is rst_name then
                set rst_refs to push(rst_refs, {name: rst_name, id: rst_id})
                set rst_found to yes
            else
                set rst_refs to push(rst_refs, rst_ref)
            end
        end
        if rst_found is no then
            set rst_refs to push(rst_refs, {name: rst_name, id: rst_id})
        end
        give back save_refs(rst_repo, sort(rst_refs, "name"))
    end

    to ref_delete(rdl_repo, rdl_name)
        set rdl_loaded to load_refs(rdl_repo)
        if rdl_loaded.ok is no then
            give back {ok: no, refs: [], message: rdl_loaded.message}
        end
        set rdl_refs to []
        set rdl_found to no
        for each rdl_ref in rdl_loaded.refs
            if rdl_ref.name is rdl_name then
                set rdl_found to yes
            else
                set rdl_refs to push(rdl_refs, rdl_ref)
            end
        end
        set rdl_saved to save_refs(rdl_repo, rdl_refs)
        give back {ok: rdl_saved.ok, refs: rdl_refs, found: rdl_found, message: rdl_saved.message}
    end

    to head_ref(hrf_repo)
        if not files.exists(hrf_repo.head_path) then
            give back DEFAULT_HEAD
        end
        set hrf_text to ""
        try
            set hrf_text to trim(files.read(hrf_repo.head_path))
        catch error
            set hrf_text to DEFAULT_HEAD
        end
        if hrf_text is "" then
            give back DEFAULT_HEAD
        end
        if starts_with(hrf_text, "refs/") then
            if not valid_ref_name(hrf_text) then
                give back DEFAULT_HEAD
            end
        else
            if has_control_char(hrf_text) or has_non_nfc_char(hrf_text) then
                give back DEFAULT_HEAD
            end
            if contains(hrf_text, " ") or contains(hrf_text, "\t") or contains(hrf_text, "\\") then
                give back DEFAULT_HEAD
            end
            if trim(hrf_text) is not hrf_text then
                give back DEFAULT_HEAD
            end
        end
        give back hrf_text
    end

    to set_head(sth_repo, sth_target)
        if not is_text(sth_target) then
            give back {ok: no, head: "", message: "HEAD target must be text."}
        end
        if is_blank_text(sth_target) then
            give back {ok: no, head: "", message: "HEAD target must be non-empty text."}
        end
        if trim(sth_target) is not sth_target then
            give back {ok: no, head: "", message: "HEAD target must not have surrounding whitespace."}
        end
        if has_control_char(sth_target) or has_non_nfc_char(sth_target) then
            give back {ok: no, head: "", message: "HEAD target must not contain control characters."}
        end
        set sth_clean to sth_target
        if starts_with(sth_clean, "refs/") then
            if not valid_ref_name(sth_clean) then
                give back {ok: no, head: "", message: "Invalid HEAD ref name: " + sth_clean}
            end
        else if contains(sth_clean, " ") or contains(sth_clean, "	") then
            give back {ok: no, head: "", message: "Detached HEAD target must not contain whitespace."}
        end
        set sth_written to atomic_write_text(sth_repo.head_path, sth_clean)
        if sth_written.ok is no then
            give back {ok: no, head: "", message: "Cannot write HEAD: " + sth_written.message}
        end
        give back {ok: yes, head: sth_clean, message: ""}
    end

    to head_commit(hcm_repo)
        set hcm_target to head_ref(hcm_repo)
        if starts_with(hcm_target, "refs/") then
            set hcm_found to ref_get(hcm_repo, hcm_target)
            if hcm_found.ok is no then
                give back {ok: no, name: hcm_target, id: nothing, message: hcm_found.message}
            end
            give back {ok: yes, name: hcm_target, id: hcm_found.id, message: ""}
        end
        if object_exists(hcm_repo, hcm_target) then
            give back {ok: yes, name: "HEAD", id: hcm_target, message: ""}
        end
        give back {ok: yes, name: "HEAD", id: nothing, message: ""}
    end

    to is_object_id_text(iot_value)
        if not is_text(iot_value) then
            give back no
        end
        if length(iot_value) is not 64 then
            give back no
        end
        set iot_index to 0
        while iot_index < 64
            if text.index_of("0123456789abcdef", text.slice(iot_value, iot_index, 1)) is nothing then
                give back no
            end
            set iot_index to iot_index + 1
        end
        give back yes
    end

    to resolve_ref(rrf_repo, rrf_name)
        if not is_text(rrf_name) or rrf_name is "" then
            give back {ok: no, name: rrf_name, id: nothing, message: "Ref name must be non-empty text."}
        end
        if rrf_name is "HEAD" then
            give back head_commit(rrf_repo)
        end
        // Ref names are exact: no trimming or implicit aliases. A full object
        // id wins over any branch or tag that happens to use the same text.
        if not starts_with(rrf_name, "refs/") and is_object_id_text(rrf_name) then
            if object_exists(rrf_repo, rrf_name) then
                give back {ok: yes, name: rrf_name, id: rrf_name, message: ""}
            end
        end
        set rrf_found to ref_get(rrf_repo, rrf_name)
        if rrf_found.ok is yes and rrf_found.id is not nothing then
            give back {ok: yes, name: rrf_name, id: rrf_found.id, message: ""}
        end
        if not starts_with(rrf_name, "refs/") then
            set rrf_branch to ref_get(rrf_repo, "refs/heads/" + rrf_name)
            if rrf_branch.ok is yes and rrf_branch.id is not nothing then
                give back {ok: yes, name: "refs/heads/" + rrf_name, id: rrf_branch.id, message: ""}
            end
            set rrf_tag to ref_get(rrf_repo, "refs/tags/" + rrf_name)
            if rrf_tag.ok is yes and rrf_tag.id is not nothing then
                give back {ok: yes, name: "refs/tags/" + rrf_name, id: rrf_tag.id, message: ""}
            end
        end
        give back {ok: no, name: rrf_name, id: nothing, message: "Ref not found: " + rrf_name}
    end

    to update_head(uph_repo, uph_id)
        if is_blank_text(uph_id) then
            give back {ok: no, id: uph_id, message: "Commit id must be non-empty text."}
        end
        set uph_target to head_ref(uph_repo)
        if starts_with(uph_target, "refs/") then
            set uph_saved to ref_set(uph_repo, uph_target, uph_id)
            give back {ok: uph_saved.ok, id: uph_id, ref: uph_target, message: uph_saved.message}
        end
        set uph_head to set_head(uph_repo, uph_id)
        give back {ok: uph_head.ok, id: uph_id, ref: "HEAD", message: uph_head.message}
    end

    to list_refs(lrs_repo)
        set lrs_loaded to load_refs(lrs_repo)
        if lrs_loaded.ok is no then
            give back lrs_loaded
        end
        give back {ok: yes, refs: sort(lrs_loaded.refs, "name"), head: head_ref(lrs_repo), message: ""}
    end

    // ---- index --------------------------------------------------------------

    to index_entry_valid(iev_entry)
        if not is_record(iev_entry) then
            give back {ok: no, message: "entry must be an object."}
        end
        if is_blank_text(iev_entry.path) then
            give back {ok: no, message: "entry has no path."}
        end
        set iev_path to valid_relative_path(iev_entry.path)
        if iev_path.ok is no then
            give back {ok: no, message: "entry path must be relative and must not contain '..' or dot segments: " + iev_path.message}
        end
        if is_blank_text(iev_entry.id) then
            give back {ok: no, message: "entry has no object id."}
        end
        if not valid_mode(iev_entry.mode) then
            give back {ok: no, message: "entry has an invalid mode: " + to_text(iev_entry.mode)}
        end
        give back {ok: yes, message: ""}
    end

    to read_index(rid_repo)
        if not files.exists(rid_repo.index_path) then
            give back {ok: yes, entries: [], message: ""}
        end
        set rid_text to ""
        try
            set rid_text to files.read(rid_repo.index_path)
        catch error of Error rid_problem
            give back {ok: no, entries: [], message: "Cannot read index: " + rid_problem.message}
        end
        if text_byte_length(rid_text) > MAX_INDEX_BYTES then
            give back {ok: no, entries: [], message: "Index exceeds the maximum size."}
        end
        if trim(rid_text) is "" then
            give back {ok: yes, entries: [], message: ""}
        end
        set rid_parsed to nothing
        try
            set rid_parsed to json.parse(rid_text)
        catch error
            give back {ok: no, entries: [], message: "Index is not valid JSON."}
        end
        if not is_list(rid_parsed) then
            give back {ok: no, entries: [], message: "Index must hold a list."}
        end
        set rid_paths to []
        for each rid_entry in rid_parsed
            set rid_checked to index_entry_valid(rid_entry)
            if rid_checked.ok is no then
                give back {ok: no, entries: [], message: "Index has an invalid entry: " + rid_checked.message}
            end
            if rid_entry.path is in rid_paths then
                give back {ok: no, entries: [], message: "Index has a duplicate path: " + rid_entry.path}
            end
            set rid_paths to push(rid_paths, rid_entry.path)
        end
        give back {ok: yes, entries: rid_parsed, message: ""}
    end

    to write_index(wid_repo, wid_entries)
        if not is_list(wid_entries) then
            give back {ok: no, entries: [], message: "Index entries must be a list."}
        end
        set wid_paths to []
        for each wid_entry in wid_entries
            set wid_checked to index_entry_valid(wid_entry)
            if wid_checked.ok is no then
                give back {ok: no, entries: wid_entries, message: "Cannot write index: " + wid_checked.message}
            end
            if wid_entry.path is in wid_paths then
                give back {ok: no, entries: wid_entries, message: "Cannot write index: duplicate path: " + wid_entry.path}
            end
            set wid_paths to push(wid_paths, wid_entry.path)
        end
        set wid_written to atomic_write_text(wid_repo.index_path, json.stringify(wid_entries))
        if wid_written.ok is no then
            give back {ok: no, entries: wid_entries, message: "Cannot write index: " + wid_written.message}
        end
        give back {ok: yes, entries: wid_entries, message: ""}
    end

    // ---- work tree scanning and checkout ------------------------------------

    to should_ignore(sig_name)
        if not is_text(sig_name) then
            give back yes
        end
        if starts_with(sig_name, ".") then
            give back yes
        end
        give back no
    end

    to scan_directory(scd_directory, scd_prefix, scd_files)
        set scd_stack to [{dir: scd_directory, prefix: scd_prefix, depth: 0, listing: nothing}]
        set scd_result to scd_files
        while length(scd_stack) > 0
            set scd_item to scd_stack[length(scd_stack) - 1]
            set scd_stack to take(scd_stack, length(scd_stack) - 1)
            if scd_item.depth > MAX_SCAN_DEPTH then
                give back {ok: no, files: scd_result, message: "Directory nesting exceeds the maximum depth of " + to_text(MAX_SCAN_DEPTH) + "."}
            end
            set scd_names to []
            try
                set scd_names to path.list(scd_item.dir)
            catch error of Error scd_problem
                give back {ok: no, files: scd_result, message: "Cannot list directory " + scd_item.dir + ": " + scd_problem.message}
            end
            for each scd_name in scd_names
                if should_ignore(scd_name) is no then
                    set scd_full to join_path(scd_item.dir, scd_name)
                    if path_appears_symlink(scd_full, scd_names) then
                        give back {ok: no, files: scd_result, message: "Refusing to follow symlink in work tree: " + scd_item.prefix + scd_name}
                    end
                    if is_directory(scd_full) then
                        set scd_stack to push(scd_stack, {dir: scd_full, prefix: scd_item.prefix + scd_name + "/", depth: scd_item.depth + 1, listing: nothing})
                    else
                        set scd_content to ""
                        try
                            set scd_content to files.read(scd_full)
                        catch error of Error scd_read_problem
                            give back {ok: no, files: scd_result, message: "Cannot read file " + scd_full + ": " + scd_read_problem.message}
                        end
                        set scd_result to push(scd_result, {path: scd_item.prefix + scd_name, content: scd_content, mode: MODE_FILE})
                        if length(scd_result) > MAX_SCAN_FILES then
                            give back {ok: no, files: scd_result, message: "Work tree has too many files."}
                        end
                    end
                end
            end
        end
        give back {ok: yes, files: scd_result, message: ""}
    end

    to scan_work_tree(scw_directory)
        if not is_directory(scw_directory) then
            give back {ok: no, files: [], message: "Work tree directory does not exist: " + scw_directory}
        end
        if path_appears_symlink(scw_directory, nothing) then
            give back {ok: no, files: [], message: "Refusing to scan symlinked work tree: " + scw_directory}
        end
        give back scan_directory(scw_directory, "", [])
    end

    to commit_work_tree(cwt_repo, cwt_message, cwt_author, cwt_timestamp)
        set cwt_scan to scan_work_tree(cwt_repo.work_tree)
        if cwt_scan.ok is no then
            give back {ok: no, id: "", tree: "", commit: nothing, files: [], message: cwt_scan.message}
        end
        set cwt_tree to write_tree_from_files(cwt_repo, cwt_scan.files)
        if cwt_tree.ok is no then
            give back {ok: no, id: "", tree: "", commit: nothing, files: cwt_scan.files, message: cwt_tree.message}
        end
        set cwt_parents to []
        set cwt_head to head_commit(cwt_repo)
        if cwt_head.ok is yes and cwt_head.id is not nothing then
            set cwt_parents to [cwt_head.id]
        end
        set cwt_commit to write_commit(cwt_repo, cwt_tree.id, cwt_parents, cwt_author, cwt_message, cwt_timestamp)
        if cwt_commit.ok is no then
            give back {ok: no, id: "", tree: cwt_tree.id, commit: nothing, files: cwt_scan.files, message: cwt_commit.message}
        end
        set cwt_updated to update_head(cwt_repo, cwt_commit.id)
        if cwt_updated.ok is no then
            give back {ok: no, id: cwt_commit.id, tree: cwt_tree.id, commit: cwt_commit.commit, files: cwt_scan.files, message: cwt_updated.message}
        end
        set cwt_flat to flatten_tree(cwt_repo, cwt_tree.id)
        if cwt_flat.ok is no then
            give back {ok: no, id: cwt_commit.id, tree: cwt_tree.id, commit: cwt_commit.commit, files: cwt_scan.files, message: cwt_flat.message}
        end
        set cwt_indexed to write_index(cwt_repo, cwt_flat.entries)
        if cwt_indexed.ok is no then
            give back {ok: no, id: cwt_commit.id, tree: cwt_tree.id, commit: cwt_commit.commit, files: cwt_scan.files, message: cwt_indexed.message}
        end
        give back {ok: yes, id: cwt_commit.id, tree: cwt_tree.id, commit: cwt_commit.commit, files: cwt_scan.files, message: ""}
    end

    to commit(cmt_repo, cmt_message, cmt_author, cmt_timestamp)
        give back commit_work_tree(cmt_repo, cmt_message, cmt_author, cmt_timestamp)
    end

    to checkout(cko_repo, cko_id, cko_target)
        set cko_read to read_object(cko_repo, cko_id)
        if cko_read.ok is no then
            give back {ok: no, id: cko_id, target: "", files: 0, paths: [], entries: [], message: cko_read.message}
        end
        set cko_tree_id to cko_id
        set cko_is_commit to no
        if cko_read.obj.type is OBJECT_COMMIT then
            set cko_tree_id to cko_read.obj.tree
            set cko_is_commit to yes
        else if cko_read.obj.type is not OBJECT_TREE then
            give back {ok: no, id: cko_id, target: "", files: 0, paths: [], entries: [], message: "Checkout needs a commit or tree obj: " + cko_id}
        end
        set cko_flat to flatten_tree(cko_repo, cko_tree_id)
        if cko_flat.ok is no then
            give back {ok: no, id: cko_id, target: "", files: 0, paths: [], entries: [], message: cko_flat.message}
        end
        set cko_safe_target to safe_target_path(cko_repo, cko_target)
        if cko_safe_target.ok is no then
            give back {ok: no, id: cko_id, target: "", files: 0, paths: [], entries: cko_flat.entries, message: cko_safe_target.message}
        end
        set cko_destination to cko_safe_target.path
        if not is_directory(cko_destination) then
            give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Checkout target directory does not exist: " + cko_destination}
        end
        if path_appears_symlink(cko_destination, nothing) then
            give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Refusing to check out into symlinked target: " + cko_destination}
        end
        // Validate every file and parent directory before touching the
        // work tree so a bad tree cannot leave a half-written checkout.
        set cko_plan to []
        set cko_planned_paths to []
        for each cko_entry in cko_flat.entries
            if cko_entry.type is not OBJECT_TREE and cko_entry.type is not OBJECT_COMMIT then
                // Redblue exposes no symlink-creation API. Writing a MODE_LINK
                // blob as a regular file would silently change its meaning, so
                // fail the whole checkout during preflight instead.
                if cko_entry.mode is MODE_LINK then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot check out symlink entry " + cko_entry.path + ": core symlink creation is unavailable."}
                end
                set cko_full to join_path(cko_destination, cko_entry.path)
                set cko_parent to to_text(path.parent(cko_full))
                if not is_directory(cko_parent) then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot check out " + cko_entry.path + ": directory does not exist: " + cko_parent}
                end
                if path_appears_symlink(cko_parent, nothing) then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot check out " + cko_entry.path + ": parent directory is a symlink: " + cko_parent}
                end
                set cko_comp to has_symlink_component(cko_destination, cko_entry.path)
                if cko_comp.ok is yes then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot check out " + cko_entry.path + ": symlink in path: " + cko_comp.path}
                end
                if files.exists(cko_full) and is_directory(cko_full) then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot check out " + cko_entry.path + ": a directory already exists at " + cko_full}
                end
                if files.exists(cko_full) and path_appears_symlink(cko_full, nothing) then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot check out " + cko_entry.path + ": refusing to overwrite symlink: " + cko_full}
                end
                set cko_blob to read_blob(cko_repo, cko_entry.id)
                if cko_blob.ok is no then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: cko_blob.message}
                end
                set cko_existed to no
                set cko_previous to ""
                if files.exists(cko_full) then
                    set cko_existed to yes
                    try
                        set cko_previous to files.read(cko_full)
                    catch error of Error cko_previous_problem
                        give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot read existing file " + cko_full + ": " + cko_previous_problem.message}
                    end
                end
                set cko_plan to push(cko_plan, {path: cko_entry.path, full: cko_full, content: cko_blob.content, mode: cko_entry.mode, existed: cko_existed, previous: cko_previous})
                set cko_planned_paths to push(cko_planned_paths, cko_entry.path)
            end
        end
        // Plan stale-file removal only inside the repository work tree and
        // only for paths that were tracked in the previous index. Untracked
        // files keep their contents, and external checkout targets are never
        // pruned.
        set cko_stale to []
        set cko_target_clean to trim(cko_destination)
        set cko_work_clean to trim(cko_repo.work_tree)
        while length(cko_target_clean) > 1 and ends_with(cko_target_clean, "/")
            set cko_target_clean to text.slice(cko_target_clean, 0, length(cko_target_clean) - 1)
        end
        while length(cko_work_clean) > 1 and ends_with(cko_work_clean, "/")
            set cko_work_clean to text.slice(cko_work_clean, 0, length(cko_work_clean) - 1)
        end
        set cko_in_work_tree to no
        if cko_target_clean is cko_work_clean or starts_with(cko_target_clean, cko_work_clean + "/") then
            set cko_in_work_tree to yes
        end
        set cko_old_paths to []
        if cko_in_work_tree is yes then
            set cko_old_index to read_index(cko_repo)
            if cko_old_index.ok is yes then
                for each cko_old_entry in cko_old_index.entries
                    set cko_old_paths to push(cko_old_paths, cko_old_entry.path)
                end
            end
        end
        set cko_scan to scan_directory(cko_destination, "", [])
        if cko_scan.ok is no then
            give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot scan checkout target: " + cko_scan.message}
        end
        for each cko_existing in cko_scan.files
            if cko_in_work_tree is yes and cko_existing.path is in cko_old_paths and not (cko_existing.path is in cko_planned_paths) then
                set cko_stale_full to join_path(cko_destination, cko_existing.path)
                if files.exists(cko_stale_full) and path_appears_symlink(cko_stale_full, nothing) then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Refusing to remove symlink during checkout: " + cko_stale_full}
                end
                set cko_stale_parent to to_text(path.parent(cko_stale_full))
                if path_appears_symlink(cko_stale_parent, nothing) then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Refusing to remove file through symlinked parent during checkout: " + cko_stale_parent}
                end
                set cko_stale to push(cko_stale, {path: cko_existing.path, full: cko_stale_full, content: cko_existing.content})
            end
        end
        set cko_paths to []
        set cko_done to []
        set cko_removed to []
        // Remove stale files first, but record content for rollback.
        for each cko_stale_item in cko_stale
            try
                files.delete(cko_stale_item.full)
                set cko_removed to push(cko_removed, cko_stale_item)
            catch error of Error cko_stale_problem
                for each cko_restore in cko_removed
                    try
                        files.write(cko_restore.full, cko_restore.content)
                    catch error
                        set cko_restore to cko_restore
                    end
                end
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot remove stale file " + cko_stale_item.full + ": " + cko_stale_problem.message + " (checkout rolled back)"}
            end
        end
        for each cko_item in cko_plan
            // Re-check symlink at write time to narrow TOCTOU window.
            if files.exists(cko_item.full) and path_appears_symlink(cko_item.full, nothing) then
                for each cko_undo in cko_done
                    if cko_undo.existed is yes then
                        try
                            files.write(cko_undo.full, cko_undo.previous)
                        catch error
                            set cko_undo to cko_undo
                        end
                    else if files.exists(cko_undo.full) then
                        remove_if_exists(cko_undo.full)
                    end
                end
                for each cko_restore in cko_removed
                    try
                        files.write(cko_restore.full, cko_restore.content)
                    catch error
                        set cko_restore to cko_restore
                    end
                end
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Refusing to overwrite symlink: " + cko_item.full + " (checkout rolled back)"}
            end
            set cko_tmp to unique_temp_path(cko_item.full, "checkout")
            if cko_tmp is "" then
                for each cko_undo in cko_done
                    if cko_undo.existed is yes then
                        try
                            files.write(cko_undo.full, cko_undo.previous)
                        catch error
                            set cko_undo to cko_undo
                        end
                    else if files.exists(cko_undo.full) then
                        remove_if_exists(cko_undo.full)
                    end
                end
                for each cko_restore in cko_removed
                    try
                        files.write(cko_restore.full, cko_restore.content)
                    catch error
                        set cko_restore to cko_restore
                    end
                end
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot choose temporary path for " + cko_item.full + " (checkout rolled back)"}
            end
            try
                files.write(cko_tmp, cko_item.content)
                // rename replaces the destination name atomically; it does not follow
                // a symlink target, which prevents write-through-symlink escapes.
                files.rename(cko_tmp, cko_item.full)
            catch error of Error cko_problem
                if files.exists(cko_tmp) then
                    remove_if_exists(cko_tmp)
                end
                for each cko_undo in cko_done
                    if cko_undo.existed is yes then
                        try
                            files.write(cko_undo.full, cko_undo.previous)
                        catch error
                            set cko_undo to cko_undo
                        end
                    else if files.exists(cko_undo.full) then
                        remove_if_exists(cko_undo.full)
                    end
                end
                for each cko_restore in cko_removed
                    try
                        files.write(cko_restore.full, cko_restore.content)
                    catch error
                        set cko_restore to cko_restore
                    end
                end
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot write " + cko_item.full + ": " + cko_problem.message + " (checkout rolled back)"}
            end
            set cko_paths to push(cko_paths, cko_item.path)
            set cko_done to push(cko_done, cko_item)
        end
        set cko_indexed to write_index(cko_repo, cko_flat.entries)
        if cko_indexed.ok is no then
            // rollback file changes on index failure to keep checkout transactional
            for each cko_undo in cko_done
                if cko_undo.existed is yes then
                    try
                        files.write(cko_undo.full, cko_undo.previous)
                    catch error
                        set cko_undo to cko_undo
                    end
                else if files.exists(cko_undo.full) then
                    remove_if_exists(cko_undo.full)
                end
            end
            for each cko_restore in cko_removed
                try
                    files.write(cko_restore.full, cko_restore.content)
                catch error
                    set cko_restore to cko_restore
                end
            end
            give back {ok: no, id: cko_id, target: cko_destination, files: length(cko_paths), paths: cko_paths, entries: cko_flat.entries, message: cko_indexed.message + " (checkout rolled back)"}
        end
        if cko_is_commit is yes then
            set cko_updated to update_head(cko_repo, cko_id)
            if cko_updated.ok is no then
                give back {ok: no, id: cko_id, target: cko_destination, files: length(cko_paths), paths: cko_paths, entries: cko_flat.entries, message: cko_updated.message}
            end
        end
        give back {ok: yes, id: cko_id, target: cko_destination, files: length(cko_paths), paths: cko_paths, entries: cko_flat.entries, message: ""}
    end

    to restore_tree(rst_repo, rst_tree_id, rst_target)
        give back checkout(rst_repo, rst_tree_id, rst_target)
    end

    // ---- history and status ------------------------------------------------

    to history_limited(lgh_repo, lgh_start, lgh_limit)
        set lgh_effective to MAX_HISTORY_COMMITS
        set lgh_explicit to no
        if lgh_limit is not nothing then
            if not is_number(lgh_limit) or (lgh_limit - lgh_limit) is not 0 then
                give back {ok: no, commits: [], message: "History limit must be a finite whole number."}
            end
            if floor(lgh_limit) is not lgh_limit then
                give back {ok: no, commits: [], message: "History limit must be a whole number."}
            end
            if lgh_limit < 0 then
                give back {ok: no, commits: [], message: "History limit must be non-negative."}
            end
            if lgh_limit > MAX_HISTORY_COMMITS then
                give back {ok: no, commits: [], message: "History limit exceeds maximum of " + to_text(MAX_HISTORY_COMMITS) + " commits."}
            end
            set lgh_effective to floor(lgh_limit)
            set lgh_explicit to yes
        end
        if lgh_explicit is yes and lgh_effective is 0 then
            give back {ok: yes, commits: [], message: ""}
        end
        set lg_current to lgh_start
        if lg_current is nothing then
            set lg_head to head_commit(lgh_repo)
            if lg_head.ok is no then
                give back {ok: no, commits: [], message: lg_head.message}
            end
            set lg_current to lg_head.id
        else if is_text(lg_current) and not object_exists(lgh_repo, lg_current) then
            // History callers may name a branch, tag, HEAD or abbreviated ref
            // instead of an exact commit id, so resolve those names first.
            set lg_resolved to resolve_ref(lgh_repo, lg_current)
            if lg_resolved.ok is yes and lg_resolved.id is not nothing then
                set lg_current to lg_resolved.id
            end
        end
        set lg_commits to []
        set lg_seen to []
        while lg_current is not nothing
            if lg_current is in lg_seen then
                set lg_current to nothing
            else
                set lg_seen to push(lg_seen, lg_current)
                set lg_read to read_commit(lgh_repo, lg_current)
                if lg_read.ok is no then
                    give back {ok: no, commits: lg_commits, message: lg_read.message}
                end
                set lg_commits to push(lg_commits, {id: lg_current, tree: lg_read.commit.tree, parents: lg_read.commit.parents, author: lg_read.commit.author, committer: lg_read.commit.committer, message: lg_read.commit.message})
                set lg_parents to lg_read.commit.parents
                if length(lg_commits) >= lgh_effective then
                    if lgh_explicit is yes then
                        give back {ok: yes, commits: lg_commits, message: ""}
                    end
                    if length(lg_parents) > 0 and not (lg_parents[0] is in lg_seen) then
                        give back {ok: no, commits: lg_commits, message: "History exceeds maximum of " + to_text(MAX_HISTORY_COMMITS) + " commits."}
                    end
                    set lg_current to nothing
                else if length(lg_parents) > 0 then
                    set lg_current to lg_parents[0]
                else
                    set lg_current to nothing
                end
            end
        end
        give back {ok: yes, commits: lg_commits, message: ""}
    end

    to history(lg_repo, lg_start)
        give back history_limited(lg_repo, lg_start, nothing)
    end

    to rev_list(rvl_repo, rvl_start, rvl_limit)
        set rvl_effective to MAX_REV_LIST_COMMITS
        set rvl_explicit to no
        if rvl_limit is not nothing then
            if not is_number(rvl_limit) or (rvl_limit - rvl_limit) is not 0 then
                give back {ok: no, ids: [], message: "rev-list limit must be a finite whole number."}
            end
            if floor(rvl_limit) is not rvl_limit then
                give back {ok: no, ids: [], message: "rev-list limit must be a whole number."}
            end
            if rvl_limit < 0 then
                give back {ok: no, ids: [], message: "rev-list limit must be non-negative."}
            end
            if rvl_limit > MAX_REV_LIST_COMMITS then
                give back {ok: no, ids: [], message: "rev-list limit exceeds maximum of " + to_text(MAX_REV_LIST_COMMITS) + " commits."}
            end
            set rvl_effective to floor(rvl_limit)
            set rvl_explicit to yes
        end
        if rvl_explicit is yes and rvl_effective is 0 then
            give back {ok: yes, ids: [], message: ""}
        end
        set rvl_start_id to nothing
        if rvl_start is nothing then
            set rvl_head to head_commit(rvl_repo)
            if rvl_head.ok is no then
                give back {ok: no, ids: [], message: rvl_head.message}
            end
            if rvl_head.id is not nothing then
                set rvl_start_id to rvl_head.id
            end
        else
            set rvl_resolved to resolve_ref(rvl_repo, rvl_start)
            if rvl_resolved.ok is no then
                give back {ok: no, ids: [], message: rvl_resolved.message}
            end
            set rvl_start_id to rvl_resolved.id
        end
        set rvl_ids to []
        if rvl_start_id is nothing then
            give back {ok: yes, ids: [], message: ""}
        end
        set rvl_stack to [rvl_start_id]
        set rvl_seen to []
        while length(rvl_stack) > 0
            set rvl_id to rvl_stack[length(rvl_stack) - 1]
            set rvl_stack to take(rvl_stack, length(rvl_stack) - 1)
            if not (rvl_id is in rvl_seen) then
                set rvl_seen to push(rvl_seen, rvl_id)
                set rvl_read to read_commit(rvl_repo, rvl_id)
                if rvl_read.ok is no then
                    give back {ok: no, ids: rvl_ids, message: rvl_read.message}
                end
                set rvl_ids to push(rvl_ids, rvl_id)
                if length(rvl_ids) >= rvl_effective then
                    if rvl_explicit is yes then
                        give back {ok: yes, ids: rvl_ids, message: ""}
                    end
                    set rvl_more to no
                    for each rvl_pending in rvl_stack
                        if not (rvl_pending is in rvl_seen) then
                            set rvl_more to yes
                        end
                    end
                    for each rvl_parent in rvl_read.commit.parents
                        if not (rvl_parent is in rvl_seen) then
                            set rvl_more to yes
                        end
                    end
                    if rvl_more is yes then
                        give back {ok: no, ids: rvl_ids, message: "rev-list exceeds maximum of " + to_text(MAX_REV_LIST_COMMITS) + " commits."}
                    end
                    give back {ok: yes, ids: rvl_ids, message: ""}
                end
                set rvl_parents to rvl_read.commit.parents
                set rvl_parent_index to length(rvl_parents) - 1
                while rvl_parent_index >= 0
                    set rvl_stack to push(rvl_stack, rvl_parents[rvl_parent_index])
                    set rvl_parent_index to rvl_parent_index - 1
                end
            end
        end
        give back {ok: yes, ids: rvl_ids, message: ""}
    end

    to find_entry_by_path(feb_entries, feb_path)
        for each feb_entry in feb_entries
            if feb_entry.path is feb_path then
                give back feb_entry
            end
        end
        give back nothing
    end

    to find_file_by_path(ffb_files, ffb_path)
        for each ffb_file in ffb_files
            if ffb_file.path is ffb_path then
                give back ffb_file
            end
        end
        give back nothing
    end

    to status(sts_repo)
        set sts_head to head_commit(sts_repo)
        if sts_head.ok is no then
            give back {ok: no, head: nothing, changed: [], missing: [], untracked: [], clean: no, message: sts_head.message}
        end
        set sts_committed to []
        if sts_head.id is not nothing then
            set sts_read to read_commit(sts_repo, sts_head.id)
            if sts_read.ok is no then
                give back {ok: no, head: sts_head.id, changed: [], missing: [], untracked: [], clean: no, message: sts_read.message}
            end
            set sts_flat to flatten_tree(sts_repo, sts_read.commit.tree)
            if sts_flat.ok is no then
                give back {ok: no, head: sts_head.id, changed: [], missing: [], untracked: [], clean: no, message: sts_flat.message}
            end
            set sts_committed to sts_flat.entries
        end
        set sts_index to read_index(sts_repo)
        if sts_index.ok is no then
            give back {ok: no, head: sts_head.id, changed: [], missing: [], untracked: [], clean: no, message: sts_index.message}
        end
        set sts_scan to scan_work_tree(sts_repo.work_tree)
        if sts_scan.ok is no then
            give back {ok: no, head: sts_head.id, changed: [], missing: [], untracked: [], clean: no, message: sts_scan.message}
        end
        set sts_changed to []
        set sts_untracked to []
        for each sts_file in sts_scan.files
            set sts_blob_id to object_id({type: OBJECT_BLOB, content: sts_file.content})
            set sts_existing to find_entry_by_path(sts_committed, sts_file.path)
            if sts_existing is nothing then
                set sts_untracked to push(sts_untracked, sts_file.path)
            else if find_entry_by_path(sts_index.entries, sts_file.path) is not nothing then
                if sts_existing.id is not sts_blob_id then
                    set sts_changed to push(sts_changed, sts_file.path)
                end
            end
        end
        set sts_missing to []
        for each sts_entry in sts_committed
            if sts_entry.type is not OBJECT_TREE then
                if find_file_by_path(sts_scan.files, sts_entry.path) is nothing or find_entry_by_path(sts_index.entries, sts_entry.path) is nothing then
                    set sts_missing to push(sts_missing, sts_entry.path)
                end
            end
        end
        set sts_clean to no
        if length(sts_changed) is 0 and length(sts_missing) is 0 and length(sts_untracked) is 0 then
            set sts_clean to yes
        end
        give back {ok: yes, head: sts_head.id, changed: sort(sts_changed), missing: sort(sts_missing), untracked: sort(sts_untracked), clean: sts_clean, message: ""}
    end

    // ---- diffs --------------------------------------------------------------

    to diff_tree_id(dti_repo, dti_id)
        if is_blank_text(dti_id) then
            give back {ok: no, id: "", message: "Tree or commit id must be non-empty text."}
        end
        set dti_read to read_object(dti_repo, dti_id)
        if dti_read.ok is no then
            // Accept branch, tag and HEAD names in addition to raw object
            // ids so diff works with the same specifiers as log and rev-list.
            set dti_resolved to resolve_ref(dti_repo, dti_id)
            if dti_resolved.ok is yes and dti_resolved.id is not nothing then
                set dti_read to read_object(dti_repo, dti_resolved.id)
            end
        end
        if dti_read.ok is no then
            give back {ok: no, id: "", message: dti_read.message}
        end
        if dti_read.obj.type is OBJECT_TREE then
            give back {ok: yes, id: dti_id, message: ""}
        end
        if dti_read.obj.type is OBJECT_COMMIT then
            give back {ok: yes, id: dti_read.obj.tree, message: ""}
        end
        give back {ok: no, id: "", message: "Diff needs a commit or tree: " + dti_id}
    end

    to diff_flat_entries(dfe_from, dfe_to)
        set dfe_result to []
        set dfe_added to 0
        set dfe_deleted to 0
        set dfe_modified to 0
        for each dfe_entry in dfe_to
            set dfe_old to find_entry_by_path(dfe_from, dfe_entry.path)
            if dfe_old is nothing then
                set dfe_result to push(dfe_result, {status: "A", path: dfe_entry.path, old_id: "", new_id: dfe_entry.id, old_mode: "", mode: dfe_entry.mode})
                set dfe_added to dfe_added + 1
            else if dfe_old.id is not dfe_entry.id or dfe_old.mode is not dfe_entry.mode then
                set dfe_result to push(dfe_result, {status: "M", path: dfe_entry.path, old_id: dfe_old.id, new_id: dfe_entry.id, old_mode: dfe_old.mode, mode: dfe_entry.mode})
                set dfe_modified to dfe_modified + 1
            end
        end
        for each dfe_entry in dfe_from
            if find_file_by_path(dfe_to, dfe_entry.path) is nothing then
                set dfe_result to push(dfe_result, {status: "D", path: dfe_entry.path, old_id: dfe_entry.id, new_id: "", old_mode: dfe_entry.mode, mode: ""})
                set dfe_deleted to dfe_deleted + 1
            end
        end
        give back {ok: yes, entries: sort(dfe_result, "path"), added: dfe_added, deleted: dfe_deleted, modified: dfe_modified, message: ""}
    end

    to diff_tree_ids(dtt_repo, dtt_from, dtt_to)
        set dtt_from_entries to []
        set dtt_from_label to ""
        if dtt_from is not nothing then
            set dtt_from_tree to diff_tree_id(dtt_repo, dtt_from)
            if dtt_from_tree.ok is no then
                give back {ok: no, entries: [], added: 0, deleted: 0, modified: 0, base: "", tip: dtt_to, message: dtt_from_tree.message}
            end
            set dtt_from_flat to flatten_tree(dtt_repo, dtt_from_tree.id)
            if dtt_from_flat.ok is no then
                give back {ok: no, entries: [], added: 0, deleted: 0, modified: 0, base: "", tip: dtt_to, message: dtt_from_flat.message}
            end
            set dtt_from_entries to dtt_from_flat.entries
            set dtt_from_label to dtt_from
        end
        set dtt_to_tree to diff_tree_id(dtt_repo, dtt_to)
        if dtt_to_tree.ok is no then
            give back {ok: no, entries: [], added: 0, deleted: 0, modified: 0, base: dtt_from_label, tip: dtt_to, message: dtt_to_tree.message}
        end
        set dtt_to_flat to flatten_tree(dtt_repo, dtt_to_tree.id)
        if dtt_to_flat.ok is no then
            give back {ok: no, entries: [], added: 0, deleted: 0, modified: 0, base: dtt_from_label, tip: dtt_to, message: dtt_to_flat.message}
        end
        set dtt_diff to diff_flat_entries(dtt_from_entries, dtt_to_flat.entries)
        give back {ok: yes, entries: dtt_diff.entries, added: dtt_diff.added, deleted: dtt_diff.deleted, modified: dtt_diff.modified, base: dtt_from_label, tip: dtt_to, message: ""}
    end

    to diff_work_tree(dwt_repo, dwt_base)
        set dwt_from_entries to []
        set dwt_from_label to ""
        set dwt_base_id to dwt_base
        if dwt_base_id is nothing then
            set dwt_head to head_commit(dwt_repo)
            if dwt_head.ok is no then
                give back {ok: no, entries: [], added: 0, deleted: 0, modified: 0, base: "", tip: "worktree", message: dwt_head.message}
            end
            set dwt_base_id to dwt_head.id
        end
        if dwt_base_id is not nothing then
            set dwt_tree to diff_tree_id(dwt_repo, dwt_base_id)
            if dwt_tree.ok is no then
                give back {ok: no, entries: [], added: 0, deleted: 0, modified: 0, base: "", tip: "worktree", message: dwt_tree.message}
            end
            set dwt_flat to flatten_tree(dwt_repo, dwt_tree.id)
            if dwt_flat.ok is no then
                give back {ok: no, entries: [], added: 0, deleted: 0, modified: 0, base: "", tip: "worktree", message: dwt_flat.message}
            end
            set dwt_from_entries to dwt_flat.entries
            set dwt_from_label to dwt_base_id
        end
        set dwt_scan to scan_work_tree(dwt_repo.work_tree)
        if dwt_scan.ok is no then
            give back {ok: no, entries: [], added: 0, deleted: 0, modified: 0, base: dwt_from_label, tip: "worktree", message: dwt_scan.message}
        end
        set dwt_to_entries to []
        for each dwt_file in dwt_scan.files
            set dwt_blob_id to object_id({type: OBJECT_BLOB, content: dwt_file.content})
            set dwt_to_entries to push(dwt_to_entries, {path: dwt_file.path, id: dwt_blob_id, mode: dwt_file.mode, type: OBJECT_BLOB})
        end
        set dwt_diff to diff_flat_entries(dwt_from_entries, dwt_to_entries)
        give back {ok: yes, entries: dwt_diff.entries, added: dwt_diff.added, deleted: dwt_diff.deleted, modified: dwt_diff.modified, base: dwt_from_label, tip: "worktree", message: ""}
    end

    // ---- formatting ---------------------------------------------------------

    to short_id(shd_id)
        if not is_text(shd_id) then
            give back ""
        end
        if length(shd_id) <= 7 then
            give back shd_id
        end
        give back text.slice(shd_id, 0, 7)
    end

    to first_line(fln_text)
        if not is_text(fln_text) then
            give back ""
        end
        set fln_index to text.index_of(fln_text, "\n")
        if fln_index is nothing then
            give back fln_text
        end
        give back text.slice(fln_text, 0, fln_index)
    end

    to format_object(fob_object)
        if fob_object.type is OBJECT_BLOB then
            give back fob_object.content
        end
        if fob_object.type is OBJECT_TREE then
            set fob_lines to []
            for each fob_entry in fob_object.entries
                set fob_lines to push(fob_lines, fob_entry.mode + " " + tree_kind(fob_entry.mode) + " " + fob_entry.id + "\t" + fob_entry.name)
            end
            give back join(fob_lines, "\n")
        end
        if fob_object.type is OBJECT_COMMIT then
            give back commit_body(fob_object)
        end
        give back json.stringify(fob_object)
    end

    to format_commit(fcm_id, fcm_commit)
        set fcm_name to "Redblue"
        set fcm_email to "redblue@example.invalid"
        set fcm_time to 0
        if is_record(fcm_commit.author) then
            if is_text(fcm_commit.author.name) then
                set fcm_name to fcm_commit.author.name
            end
            if is_text(fcm_commit.author.email) then
                set fcm_email to fcm_commit.author.email
            end
            if is_number(fcm_commit.author.time) then
                set fcm_time to floor(fcm_commit.author.time)
            end
        end
        set fcm_text to "commit " + fcm_id + "\n"
        if length(fcm_commit.parents) > 0 then
            set fcm_text to fcm_text + "Parents:"
            for each fcm_parent in fcm_commit.parents
                set fcm_text to fcm_text + " " + short_id(fcm_parent)
            end
            set fcm_text to fcm_text + "\n"
        end
        set fcm_text to fcm_text + "Author: " + fcm_name + " <" + fcm_email + ">\n"
        set fcm_text to fcm_text + "Date:   " + time_format(fcm_time, "%Y-%m-%d %H:%M:%S") + "\n\n"
        set fcm_text to fcm_text + fcm_commit.message
        give back fcm_text
    end

    to format_status(fst_status)
        set fst_lines to []
        for each fst_path in fst_status.changed
            set fst_lines to push(fst_lines, "modified:   " + fst_path)
        end
        for each fst_path in fst_status.missing
            set fst_lines to push(fst_lines, "deleted:    " + fst_path)
        end
        for each fst_path in fst_status.untracked
            set fst_lines to push(fst_lines, "untracked:  " + fst_path)
        end
        if length(fst_lines) is 0 then
            give back "nothing to commit, working tree clean"
        end
        give back join(fst_lines, "\n")
    end

    to format_diff(fdf_result, fdf_mode)
        set fdf_lines to []
        for each fdf_entry in fdf_result.entries
            if fdf_mode is "name-only" then
                set fdf_lines to push(fdf_lines, fdf_entry.path)
            else if fdf_mode is "name-status" then
                set fdf_lines to push(fdf_lines, fdf_entry.status + "\t" + fdf_entry.path)
            else if fdf_entry.status is "A" then
                set fdf_lines to push(fdf_lines, "added:    " + fdf_entry.path)
            else if fdf_entry.status is "D" then
                set fdf_lines to push(fdf_lines, "deleted:  " + fdf_entry.path)
            else
                set fdf_lines to push(fdf_lines, "modified: " + fdf_entry.path)
            end
        end
        if length(fdf_lines) is 0 then
            give back "no differences"
        end
        give back join(fdf_lines, "\n")
    end

    // ---- portable repository bundles ---------------------------------------

    to read_text_or(rto_path, rto_fallback)
        if not files.exists(rto_path) then
            give back rto_fallback
        end
        try
            give back files.read(rto_path)
        catch error
            give back rto_fallback
        end
    end

    // Fail-closed metadata read used by bundle export/restore. A missing file
    // is an empty repository and yields the fallback, but an unreadable,
    // oversized or symlinked file is an error the caller must not paper over.
    to read_metadata_strict(rms_path, rms_fallback, rms_max_bytes)
        if not is_text(rms_path) then
            give back {ok: no, text: "", message: "Repository metadata path is invalid."}
        end
        if path_appears_symlink(rms_path, nothing) then
            give back {ok: no, text: "", message: "Refusing to read symlinked repository metadata: " + rms_path}
        end
        set rms_parent to to_text(path.parent(rms_path))
        if path_appears_symlink(rms_parent, nothing) then
            give back {ok: no, text: "", message: "Refusing to read repository metadata through a symlinked parent: " + rms_parent}
        end
        if not files.exists(rms_path) then
            give back {ok: yes, text: rms_fallback, message: ""}
        end
        set rms_text to ""
        try
            set rms_text to files.read(rms_path)
        catch error of Error rms_problem
            give back {ok: no, text: "", message: "Cannot read repository metadata " + rms_path + ": " + rms_problem.message}
        end
        if not is_text(rms_text) then
            give back {ok: no, text: "", message: "Repository metadata is not text: " + rms_path}
        end
        if text_byte_length(rms_text) > rms_max_bytes then
            give back {ok: no, text: "", message: "Repository metadata exceeds the maximum size: " + rms_path}
        end
        give back {ok: yes, text: rms_text, message: ""}
    end

    to bundle_count_objects(bco_text)
        set bco_count to 0
        for each bco_line in text.split(bco_text, "\n")
            if trim(bco_line) is not "" then
                set bco_count to bco_count + 1
            end
        end
        give back bco_count
    end

    to export_bundle(exb_repo)
        set exb_safe to metadata_path_safe(exb_repo)
        if exb_safe.ok is no then
            give back {ok: no, text: "", objects: 0, message: exb_safe.message}
        end
        if not files.exists(exb_repo.objects_path) then
            give back {ok: no, text: "", objects: 0, message: "Object database does not exist."}
        end
        set exb_objects to read_metadata_strict(exb_repo.objects_path, "", MAX_OBJECT_DB_BYTES)
        if exb_objects.ok is no then
            give back {ok: no, text: "", objects: 0, message: "Cannot read object database: " + exb_objects.message}
        end
        set exb_refs to read_metadata_strict(exb_repo.refs_path, "[]", MAX_REF_BYTES)
        if exb_refs.ok is no then
            give back {ok: no, text: "", objects: 0, message: "Cannot read refs: " + exb_refs.message}
        end
        set exb_head to read_metadata_strict(exb_repo.head_path, DEFAULT_HEAD, MAX_REF_BYTES)
        if exb_head.ok is no then
            give back {ok: no, text: "", objects: 0, message: "Cannot read HEAD: " + exb_head.message}
        end
        set exb_index to read_metadata_strict(exb_repo.index_path, "[]", MAX_INDEX_BYTES)
        if exb_index.ok is no then
            give back {ok: no, text: "", objects: 0, message: "Cannot read index: " + exb_index.message}
        end
        set exb_bundle to {format: BUNDLE_FORMAT, version: BUNDLE_VERSION, objects: exb_objects.text, refs: exb_refs.text, head: exb_head.text, index: exb_index.text}
        give back {ok: yes, text: json.stringify(exb_bundle), objects: bundle_count_objects(exb_objects.text), message: ""}
    end

    to bundle_object_type(bot_types, bot_id)
        for each bot_item in bot_types
            if bot_item.id is bot_id then
                give back bot_item.type
            end
        end
        give back ""
    end

    to bundle_reference_errors(bre_objects, bre_types)
        set bre_errors to []
        for each bre_item in bre_objects
            set bre_id to bre_item.id
            set bre_obj to bre_item.obj
            if bre_obj.type is OBJECT_TREE then
                for each bre_entry in bre_obj.entries
                    set bre_kind to tree_kind(bre_entry.mode)
                    set bre_ref_type to bundle_object_type(bre_types, bre_entry.id)
                    if bre_ref_type is "" then
                        set bre_errors to push(bre_errors, "Bundle tree " + short_id(bre_id) + " entry '" + bre_entry.name + "' references missing object: " + bre_entry.id)
                    else if bre_ref_type is not bre_kind then
                        set bre_errors to push(bre_errors, "Bundle tree " + short_id(bre_id) + " entry '" + bre_entry.name + "' expects " + bre_kind + " but points to " + bre_ref_type + ": " + bre_entry.id)
                    end
                end
            else if bre_obj.type is OBJECT_COMMIT then
                set bre_tree_type to bundle_object_type(bre_types, bre_obj.tree)
                if bre_tree_type is "" then
                    set bre_errors to push(bre_errors, "Bundle commit " + short_id(bre_id) + " references missing tree: " + bre_obj.tree)
                else if bre_tree_type is not OBJECT_TREE then
                    set bre_errors to push(bre_errors, "Bundle commit " + short_id(bre_id) + " tree is not a tree: " + bre_obj.tree)
                end
                for each bre_parent in bre_obj.parents
                    set bre_parent_type to bundle_object_type(bre_types, bre_parent)
                    if bre_parent_type is "" then
                        set bre_errors to push(bre_errors, "Bundle commit " + short_id(bre_id) + " references missing parent: " + bre_parent)
                    else if bre_parent_type is not OBJECT_COMMIT then
                        set bre_errors to push(bre_errors, "Bundle commit " + short_id(bre_id) + " parent is not a commit: " + bre_parent)
                    end
                end
            end
        end
        give back bre_errors
    end

    to validate_bundle_text(vbt_text)
        set vbt_empty to {ok: no, bundle: nothing, ids: [], refs: [], index: [], head: "", count: 0, message: ""}
        if is_blank_text(vbt_text) then
            set vbt_empty.message to "Bundle is empty."
            give back vbt_empty
        end
        if text_byte_length(vbt_text) > MAX_BUNDLE_BYTES then
            set vbt_empty.message to "Bundle exceeds the maximum size."
            give back vbt_empty
        end
        set vbt_parsed to nothing
        try
            set vbt_parsed to json.parse(vbt_text)
        catch error
            set vbt_empty.message to "Bundle is not valid JSON."
            give back vbt_empty
        end
        if not is_record(vbt_parsed) then
            set vbt_empty.message to "Bundle must be an object."
            give back vbt_empty
        end
        if vbt_parsed.format is not BUNDLE_FORMAT then
            set vbt_empty.message to "Bundle format is not " + BUNDLE_FORMAT + "."
            give back vbt_empty
        end
        if not is_number(vbt_parsed.version) or vbt_parsed.version is not BUNDLE_VERSION then
            set vbt_empty.message to "Unsupported bundle version."
            give back vbt_empty
        end
        if not is_text(vbt_parsed.objects) or not is_text(vbt_parsed.refs) or not is_text(vbt_parsed.head) or not is_text(vbt_parsed.index) then
            set vbt_empty.message to "Bundle is missing metadata text."
            give back vbt_empty
        end
        if text_byte_length(vbt_parsed.objects) > MAX_OBJECT_DB_BYTES then
            set vbt_empty.message to "Bundle object database exceeds the maximum size."
            give back vbt_empty
        end
        if text_byte_length(vbt_parsed.refs) > MAX_REF_BYTES then
            set vbt_empty.message to "Bundle refs exceed the maximum size."
            give back vbt_empty
        end
        if text_byte_length(vbt_parsed.index) > MAX_INDEX_BYTES then
            set vbt_empty.message to "Bundle index exceeds the maximum size."
            give back vbt_empty
        end
        if text_byte_length(vbt_parsed.head) > 4096 then
            set vbt_empty.message to "Bundle HEAD is too long."
            give back vbt_empty
        end
        set vbt_ids to []
        set vbt_types to []
        set vbt_objects to []
        for each vbt_line in text.split(vbt_parsed.objects, "\n")
            if trim(vbt_line) is not "" then
                if length(vbt_ids) >= MAX_OBJECT_RECORDS then
                    set vbt_empty.message to "Bundle has too many object records."
                    give back vbt_empty
                end
                set vbt_obj to parse_object_line(vbt_line)
                if vbt_obj.ok is no then
                    set vbt_empty.message to "Bundle has an invalid object record: " + vbt_obj.message
                    give back vbt_empty
                end
                if vbt_obj.id is in vbt_ids then
                    set vbt_empty.message to "Bundle has a duplicate object record: " + vbt_obj.id
                    give back vbt_empty
                end
                set vbt_ids to push(vbt_ids, vbt_obj.id)
                set vbt_types to push(vbt_types, {id: vbt_obj.id, type: vbt_obj.obj.type})
                set vbt_objects to push(vbt_objects, {id: vbt_obj.id, obj: vbt_obj.obj})
            end
        end
        set vbt_reference_errors to bundle_reference_errors(vbt_objects, vbt_types)
        if length(vbt_reference_errors) > 0 then
            set vbt_empty.message to join(vbt_reference_errors, "; ")
            give back vbt_empty
        end
        set vbt_refs to nothing
        try
            set vbt_refs to json.parse(vbt_parsed.refs)
        catch error
            set vbt_empty.message to "Bundle refs are not valid JSON."
            give back vbt_empty
        end
        if not is_list(vbt_refs) then
            set vbt_empty.message to "Bundle refs must be a list."
            give back vbt_empty
        end
        set vbt_ref_names to []
        for each vbt_ref in vbt_refs
            if not is_record(vbt_ref) then
                set vbt_empty.message to "Bundle has an invalid ref."
                give back vbt_empty
            end
            if is_blank_text(vbt_ref.name) or is_blank_text(vbt_ref.id) then
                set vbt_empty.message to "Bundle has an invalid ref."
                give back vbt_empty
            end
            if not starts_with(vbt_ref.name, "refs/") then
                set vbt_empty.message to "Bundle ref is not under refs/: " + vbt_ref.name
                give back vbt_empty
            end
            if not valid_ref_name(vbt_ref.name) then
                set vbt_empty.message to "Bundle has an invalid ref name: " + vbt_ref.name
                give back vbt_empty
            end
            if vbt_ref.name is in vbt_ref_names then
                set vbt_empty.message to "Bundle has a duplicate ref: " + vbt_ref.name
                give back vbt_empty
            end
            set vbt_ref_names to push(vbt_ref_names, vbt_ref.name)
            if not (vbt_ref.id is in vbt_ids) then
                set vbt_empty.message to "Bundle ref points to a missing object: " + vbt_ref.name
                give back vbt_empty
            end
            if starts_with(vbt_ref.name, "refs/heads/") then
                if bundle_object_type(vbt_types, vbt_ref.id) is not OBJECT_COMMIT then
                    set vbt_empty.message to "Bundle branch ref does not point to a commit: " + vbt_ref.name
                    give back vbt_empty
                end
            end
        end
        set vbt_head_raw to vbt_parsed.head
        if trim(vbt_head_raw) is not vbt_head_raw then
            set vbt_empty.message to "Bundle HEAD must not have surrounding whitespace."
            give back vbt_empty
        end
        set vbt_head to vbt_head_raw
        if vbt_head is "" then
            set vbt_empty.message to "Bundle HEAD is empty."
            give back vbt_empty
        end
        if has_control_char(vbt_head) or has_non_nfc_char(vbt_head) then
            set vbt_empty.message to "Bundle HEAD is not valid text."
            give back vbt_empty
        end
        if starts_with(vbt_head, "refs/") then
            if not valid_ref_name(vbt_head) then
                set vbt_empty.message to "Bundle HEAD is not a valid ref name: " + vbt_head
                give back vbt_empty
            end
            if not (vbt_head is in vbt_ref_names) then
                // An empty repository has an unborn HEAD that names a branch
                // with no object yet. Allow that only when the bundle carries
                // no objects and no refs, so a non-empty bundle still cannot
                // silently lose its HEAD target.
                if length(vbt_ids) is not 0 or length(vbt_ref_names) is not 0 then
                    set vbt_empty.message to "Bundle HEAD names a missing ref: " + vbt_head
                    give back vbt_empty
                end
            else
                set vbt_head_target to nothing
                for each vbt_ref in vbt_refs
                    if vbt_ref.name is vbt_head then
                        set vbt_head_target to vbt_ref.id
                    end
                end
                if vbt_head_target is nothing then
                    set vbt_empty.message to "Bundle HEAD names a ref with no object: " + vbt_head
                    give back vbt_empty
                end
                if bundle_object_type(vbt_types, vbt_head_target) is not OBJECT_COMMIT then
                    set vbt_empty.message to "Bundle HEAD ref does not point to a commit: " + vbt_head
                    give back vbt_empty
                end
            end
        else if not (vbt_head is in vbt_ids) then
            set vbt_empty.message to "Bundle detached HEAD points to a missing object: " + vbt_head
            give back vbt_empty
        else if bundle_object_type(vbt_types, vbt_head) is not OBJECT_COMMIT then
            set vbt_empty.message to "Bundle detached HEAD does not point to a commit: " + vbt_head
            give back vbt_empty
        end
        set vbt_index to nothing
        try
            set vbt_index to json.parse(vbt_parsed.index)
        catch error
            set vbt_empty.message to "Bundle index is not valid JSON."
            give back vbt_empty
        end
        if not is_list(vbt_index) then
            set vbt_empty.message to "Bundle index must be a list."
            give back vbt_empty
        end
        set vbt_paths to []
        for each vbt_entry in vbt_index
            set vbt_checked to index_entry_valid(vbt_entry)
            if vbt_checked.ok is no then
                set vbt_empty.message to "Bundle index has an invalid entry: " + vbt_checked.message
                give back vbt_empty
            end
            if vbt_entry.path is in vbt_paths then
                set vbt_empty.message to "Bundle index has a duplicate path: " + vbt_entry.path
                give back vbt_empty
            end
            set vbt_paths to push(vbt_paths, vbt_entry.path)
            if not (vbt_entry.id is in vbt_ids) then
                set vbt_empty.message to "Bundle index points to a missing object: " + vbt_entry.path
                give back vbt_empty
            end
            if bundle_object_type(vbt_types, vbt_entry.id) is not tree_kind(vbt_entry.mode) then
                set vbt_empty.message to "Bundle index entry '" + vbt_entry.path + "' expects " + tree_kind(vbt_entry.mode) + " but points to " + bundle_object_type(vbt_types, vbt_entry.id) + ": " + vbt_entry.id
                give back vbt_empty
            end
        end
        give back {ok: yes, bundle: vbt_parsed, ids: vbt_ids, refs: vbt_refs, index: vbt_index, head: vbt_head, count: length(vbt_ids), message: ""}
    end

    to restore_bundle_text(rbt_repo, rbt_text, rbt_force)
        set rbt_checked to validate_bundle_text(rbt_text)
        if rbt_checked.ok is no then
            give back {ok: no, objects: 0, refs: 0, index: 0, forced: no, message: rbt_checked.message}
        end
        set rbt_old_objects to read_metadata_strict(rbt_repo.objects_path, "", MAX_OBJECT_DB_BYTES)
        if rbt_old_objects.ok is no then
            give back {ok: no, objects: 0, refs: 0, index: 0, forced: no, message: "Cannot read existing object database: " + rbt_old_objects.message}
        end
        set rbt_old_refs to read_metadata_strict(rbt_repo.refs_path, "[]", MAX_REF_BYTES)
        if rbt_old_refs.ok is no then
            give back {ok: no, objects: 0, refs: 0, index: 0, forced: no, message: "Cannot read existing refs: " + rbt_old_refs.message}
        end
        set rbt_old_head to read_metadata_strict(rbt_repo.head_path, DEFAULT_HEAD, MAX_REF_BYTES)
        if rbt_old_head.ok is no then
            give back {ok: no, objects: 0, refs: 0, index: 0, forced: no, message: "Cannot read existing HEAD: " + rbt_old_head.message}
        end
        set rbt_old_index to read_metadata_strict(rbt_repo.index_path, "[]", MAX_INDEX_BYTES)
        if rbt_old_index.ok is no then
            give back {ok: no, objects: 0, refs: 0, index: 0, forced: no, message: "Cannot read existing index: " + rbt_old_index.message}
        end
        set rbt_empty to yes
        if trim(rbt_old_objects.text) is not "" then
            set rbt_empty to no
        end
        set rbt_current_refs to nothing
        try
            set rbt_current_refs to json.parse(rbt_old_refs.text)
        catch error
            set rbt_current_refs to nothing
        end
        if not is_list(rbt_current_refs) then
            set rbt_empty to no
        else if length(rbt_current_refs) > 0 then
            set rbt_empty to no
        end
        if trim(rbt_old_head.text) is not "" and trim(rbt_old_head.text) is not DEFAULT_HEAD then
            set rbt_empty to no
        end
        set rbt_current_index to nothing
        try
            set rbt_current_index to json.parse(rbt_old_index.text)
        catch error
            set rbt_current_index to nothing
        end
        if not is_list(rbt_current_index) then
            set rbt_empty to no
        else if length(rbt_current_index) > 0 then
            set rbt_empty to no
        end
        if rbt_empty is no and rbt_force is no then
            give back {ok: no, objects: 0, refs: 0, index: 0, forced: no, message: "Repository is not empty; use --force to restore over it."}
        end
        set rbt_writes to [
            {path: rbt_repo.objects_path, text: rbt_checked.bundle.objects, old: rbt_old_objects.text},
            {path: rbt_repo.refs_path, text: rbt_checked.bundle.refs, old: rbt_old_refs.text},
            {path: rbt_repo.head_path, text: rbt_checked.bundle.head, old: rbt_old_head.text},
            {path: rbt_repo.index_path, text: rbt_checked.bundle.index, old: rbt_old_index.text}
        ]
        set rbt_done to []
        for each rbt_write in rbt_writes
            set rbt_written to atomic_write_text(rbt_write.path, rbt_write.text)
            if rbt_written.ok is no then
                set rbt_rollback_errors to []
                for each rbt_rollback in rbt_done
                    set rbt_restored to atomic_write_text(rbt_rollback.path, rbt_rollback.old)
                    if rbt_restored.ok is no then
                        set rbt_rollback_errors to push(rbt_rollback_errors, rbt_rollback.path)
                    end
                end
                if length(rbt_rollback_errors) > 0 then
                    give back {ok: no, objects: 0, refs: 0, index: 0, forced: no, message: "Cannot restore bundle: " + rbt_written.message + "; rollback failed for " + join(rbt_rollback_errors, ", ")}
                end
                give back {ok: no, objects: 0, refs: 0, index: 0, forced: no, message: "Cannot restore bundle: " + rbt_written.message}
            end
            set rbt_done to push(rbt_done, rbt_write)
        end
        set rbt_forced to no
        if rbt_empty is no then
            set rbt_forced to yes
        end
        give back {ok: yes, objects: length(rbt_checked.ids), refs: length(rbt_checked.refs), index: length(rbt_checked.index), forced: rbt_forced, message: ""}
    end

    // ---- command line helpers ----------------------------------------------

    to command_error(cer_message)
        give back {ok: no, output: "", message: cer_message, changed: no}
    end

    to command_success(csu_output, csu_changed)
        give back {ok: yes, output: csu_output, message: "", changed: csu_changed}
    end

    to version()
        give back "app-git " + APP_VERSION
    end

    to usage(usg_placeholder)
        give back "app-git - content-addressable blob/tree/commit store\n\nUsage:\n  rb run src/app-git.rbl [--repo DIR] [--stale-lock-age SECONDS] <command> [options]\n\nCommands:\n  init [DIR]                       Create a repository\n  hash-object [-w] [--text TEXT] FILE\n                                   Hash a blob, optionally store it\n  cat-file [-t|-s|-p|-e] ID        Show type, size, content, or check existence\n  write-tree [--entry MODE NAME ID]...\n                                   Build a tree from entries\n  ls-tree [-r] [--name-only] ID    List a tree, recursively with -r\n  ls-files                         List the saved index\n  add [-A|--all] [PATH...]         Stage work-tree files in the index\n  rm [-c|--cached] PATH...         Remove paths from the index and work tree\n  reset [PATH...]                  Reset the index from HEAD\n  commit-tree TREE [-p PARENT]... -m MESSAGE [--author WHO] [--time SECONDS]\n                                   Create a commit without moving HEAD\n  commit -m MESSAGE [--author WHO] [--time SECONDS] [--tree ID|--staged]\n                                   Commit the work tree, a tree, or the index\n  log [ID] [-n COUNT] [--oneline]  Show first-parent history\n  rev-list [ID] [-n COUNT] [--count]\n                                   List commits reachable from HEAD or an id\n  checkout [ID] [-b BRANCH] [--target DIR]\n                                   Write a commit or tree, optionally switching\n  status [--porcelain]             Compare HEAD with the work tree\n  diff [FROM [TO]] [--name-only|--name-status]\n                                   Compare commits, trees or the work tree\n  stats | count-objects            Show object database counts\n  fsck [--repair]                  Verify or repair object database integrity\n  repair                           Drop corrupt or duplicate object records\n  gc [--dry-run]                   Remove objects unreachable from refs, HEAD or index\n  bundle PATH                      Write all metadata to a portable JSON bundle\n  restore PATH [--force]           Restore metadata from a portable bundle\n  lock                             Show the repository lock state\n  unlock                           Remove a stale repository lock\n  refs                             List refs and HEAD\n  branch [NAME]                    List branches or create one at HEAD\n  branch -d NAME                   Delete a branch\n  branch -m OLD NEW                Rename a branch\n  branch --show-current            Print the current branch name\n  tag [NAME [ID]]                  List tags or create a lightweight tag\n  tag -d NAME                      Delete a tag\n  rev-parse [--short] [--verify] [--abbrev-ref] NAME\n                                   Resolve a ref, HEAD or object id\n  version                          Print the app-git version\n  help                             Show this help\n\nObjects are addressed by the SHA-256 of their canonical payload.  The store\nkeeps them in one append-only database file.  Because Redblue has no directory\ncreation call, init and checkout need their target directories to exist."
    end

    to cli_hash_object(cho_repo, cho_args)
        set cho_write to no
        set cho_text_set to no
        set cho_text to ""
        set cho_file to ""
        set cho_index to 0
        while cho_index < length(cho_args)
            set cho_token to cho_args[cho_index]
            if cho_token is "-w" then
                set cho_write to yes
                set cho_index to cho_index + 1
            else if cho_token is "--text" then
                if cho_index + 1 >= length(cho_args) then
                    give back command_error("--text needs a value.")
                end
                set cho_text to cho_args[cho_index + 1]
                set cho_text_set to yes
                set cho_index to cho_index + 2
            else if starts_with(cho_token, "-") then
                give back command_error("Unknown hash-object option: " + cho_token)
            else
                if cho_file is not "" then
                    give back command_error("hash-object accepts one file.")
                end
                set cho_file to cho_token
                set cho_index to cho_index + 1
            end
        end
        if cho_text_set is yes and cho_file is not "" then
            give back command_error("Use either --text or a file, not both.")
        end
        if cho_text_set is no and cho_file is "" then
            give back command_error("hash-object needs a file or --text.")
        end
        if cho_text_set is no then
            try
                set cho_text to files.read(cho_file)
            catch error of Error cho_problem
                give back command_error("Cannot read " + cho_file + ": " + cho_problem.message)
            end
        end
        if cho_write is yes then
            set cho_written to write_blob(cho_repo, cho_text)
            if cho_written.ok is no then
                give back command_error(cho_written.message)
            end
            give back command_success(cho_written.id, yes)
        end
        give back command_success(object_id({type: OBJECT_BLOB, content: cho_text}), no)
    end

    to cli_cat_file(ccf_repo, ccf_args)
        if length(ccf_args) is 0 then
            give back command_error("cat-file needs an object id.")
        end
        set ccf_mode to "pretty"
        set ccf_id to ""
        if ccf_args[0] is "-t" or ccf_args[0] is "-s" or ccf_args[0] is "-p" or ccf_args[0] is "-e" then
            if length(ccf_args) is not 2 then
                give back command_error("cat-file " + ccf_args[0] + " needs exactly one object id.")
            end
            set ccf_mode to ccf_args[0]
            set ccf_id to ccf_args[1]
        else
            if starts_with(ccf_args[0], "-") then
                give back command_error("Unknown cat-file option: " + ccf_args[0])
            end
            if length(ccf_args) is not 1 then
                give back command_error("cat-file accepts one object id.")
            end
            set ccf_id to ccf_args[0]
        end
        set ccf_read to read_object(ccf_repo, ccf_id)
        if ccf_read.ok is no then
            // Object viewers also accept branch, tag and HEAD names so a ref
            // can be inspected directly instead of first running rev-parse.
            set ccf_resolved to resolve_ref(ccf_repo, ccf_id)
            if ccf_resolved.ok is yes and ccf_resolved.id is not nothing then
                set ccf_read to read_object(ccf_repo, ccf_resolved.id)
            end
        end
        if ccf_read.ok is no then
            give back command_error(ccf_read.message)
        end
        if ccf_mode is "-e" then
            give back command_success("", no)
        end
        if ccf_mode is "-t" then
            give back command_success(ccf_read.obj.type, no)
        end
        if ccf_mode is "-s" then
            give back command_success(to_text(object_size(ccf_read.obj)), no)
        end
        give back command_success(format_object(ccf_read.obj), no)
    end

    to cli_write_tree(cwt_repo, cwt_args)
        set cwt_entries to []
        set cwt_index to 0
        while cwt_index < length(cwt_args)
            set cwt_token to cwt_args[cwt_index]
            if cwt_token is "--entry" then
                set cwt_index to cwt_index + 1
            end
            if cwt_index + 2 >= length(cwt_args) then
                give back command_error("write-tree entries need MODE NAME ID.")
            end
            set cwt_entries to push(cwt_entries, {mode: cwt_args[cwt_index], name: cwt_args[cwt_index + 1], id: cwt_args[cwt_index + 2]})
            set cwt_index to cwt_index + 3
        end
        set cwt_written to write_tree(cwt_repo, cwt_entries)
        if cwt_written.ok is no then
            give back command_error(cwt_written.message)
        end
        give back command_success(cwt_written.id, yes)
    end

    to resolve_treeish_id(tri_repo, tri_id)
        set tri_read to read_object(tri_repo, tri_id)
        if tri_read.ok is no then
            if is_text(tri_id) then
                set tri_resolved to resolve_ref(tri_repo, tri_id)
                if tri_resolved.ok is yes and tri_resolved.id is not nothing then
                    set tri_read to read_object(tri_repo, tri_resolved.id)
                end
            end
        end
        if tri_read.ok is no then
            give back {ok: no, id: "", message: tri_read.message}
        end
        if tri_read.obj.type is OBJECT_TREE then
            give back {ok: yes, id: tri_id, message: ""}
        end
        if tri_read.obj.type is OBJECT_COMMIT then
            give back {ok: yes, id: tri_read.obj.tree, message: ""}
        end
        give back {ok: no, id: "", message: "ls-tree needs a tree or commit: " + to_text(tri_id)}
    end

    to cli_ls_tree(clt_repo, clt_args)
        set clt_recursive to no
        set clt_names to no
        set clt_id to ""
        set clt_index to 0
        while clt_index < length(clt_args)
            set clt_token to clt_args[clt_index]
            if clt_token is "-r" then
                set clt_recursive to yes
            else if clt_token is "--name-only" or clt_token is "--name-status" then
                set clt_names to yes
            else if starts_with(clt_token, "-") then
                give back command_error("Unknown ls-tree option: " + clt_token)
            else if clt_id is "" then
                set clt_id to clt_token
            else
                give back command_error("ls-tree accepts one tree id.")
            end
            set clt_index to clt_index + 1
        end
        if clt_id is "" then
            give back command_error("ls-tree needs a tree id.")
        end
        set clt_resolved to resolve_treeish_id(clt_repo, clt_id)
        if clt_resolved.ok is no then
            give back command_error(clt_resolved.message)
        end
        set clt_id to clt_resolved.id
        if clt_recursive is yes then
            set clt_flat to flatten_tree(clt_repo, clt_id)
            if clt_flat.ok is no then
                give back command_error(clt_flat.message)
            end
            set clt_lines to []
            for each clt_entry in clt_flat.entries
                if clt_names is yes then
                    set clt_lines to push(clt_lines, clt_entry.path)
                else
                    set clt_lines to push(clt_lines, clt_entry.mode + " " + clt_entry.type + " " + clt_entry.id + "\t" + clt_entry.path)
                end
            end
            give back command_success(join(clt_lines, "\n"), no)
        end
        set clt_read to read_tree(clt_repo, clt_id)
        if clt_read.ok is no then
            give back command_error(clt_read.message)
        end
        set clt_lines to []
        for each clt_entry in clt_read.entries
            if clt_names is yes then
                set clt_lines to push(clt_lines, clt_entry.name)
            else
                set clt_lines to push(clt_lines, clt_entry.mode + " " + tree_kind(clt_entry.mode) + " " + clt_entry.id + "\t" + clt_entry.name)
            end
        end
        give back command_success(join(clt_lines, "\n"), no)
    end

    to cli_commit_tree(cct_repo, cct_args)
        set cct_tree to ""
        set cct_parents to []
        set cct_message to ""
        set cct_message_set to no
        set cct_author to DEFAULT_AUTHOR
        set cct_timestamp to nothing
        set cct_index to 0
        while cct_index < length(cct_args)
            set cct_token to cct_args[cct_index]
            if cct_token is "-p" then
                if cct_index + 1 >= length(cct_args) then
                    give back command_error("-p needs a parent id.")
                end
                set cct_parents to push(cct_parents, cct_args[cct_index + 1])
                set cct_index to cct_index + 2
            else if cct_token is "-m" then
                if cct_index + 1 >= length(cct_args) then
                    give back command_error("-m needs a message.")
                end
                set cct_message to cct_args[cct_index + 1]
                set cct_message_set to yes
                set cct_index to cct_index + 2
            else if cct_token is "--author" then
                if cct_index + 1 >= length(cct_args) then
                    give back command_error("--author needs a value.")
                end
                set cct_author to cct_args[cct_index + 1]
                set cct_index to cct_index + 2
            else if cct_token is "--time" then
                if cct_index + 1 >= length(cct_args) then
                    give back command_error("--time needs a number.")
                end
                set cct_timestamp to number_or_nothing(cct_args[cct_index + 1])
                if cct_timestamp is nothing then
                    give back command_error("--time must be a non-negative whole number.")
                end
                if floor(cct_timestamp) is not cct_timestamp or cct_timestamp < 0 then
                    give back command_error("--time must be a non-negative whole number.")
                end
                set cct_timestamp to floor(cct_timestamp)
                set cct_index to cct_index + 2
            else if starts_with(cct_token, "-") then
                give back command_error("Unknown commit-tree option: " + cct_token)
            else if cct_tree is "" then
                set cct_tree to cct_token
                set cct_index to cct_index + 1
            else
                give back command_error("commit-tree accepts one tree id.")
            end
        end
        if cct_tree is "" then
            give back command_error("commit-tree needs a tree id.")
        end
        if cct_message_set is no then
            give back command_error("commit-tree needs -m MESSAGE.")
        end
        set cct_written to write_commit(cct_repo, cct_tree, cct_parents, cct_author, cct_message, cct_timestamp)
        if cct_written.ok is no then
            give back command_error(cct_written.message)
        end
        give back command_success(cct_written.id, yes)
    end

    to cli_commit(ccm_repo, ccm_args)
        set ccm_message to ""
        set ccm_message_set to no
        set ccm_author to DEFAULT_AUTHOR
        set ccm_timestamp to nothing
        set ccm_tree to ""
        set ccm_staged to no
        set ccm_index to 0
        while ccm_index < length(ccm_args)
            set ccm_token to ccm_args[ccm_index]
            if ccm_token is "-m" then
                if ccm_index + 1 >= length(ccm_args) then
                    give back command_error("-m needs a message.")
                end
                set ccm_message to ccm_args[ccm_index + 1]
                set ccm_message_set to yes
                set ccm_index to ccm_index + 2
            else if ccm_token is "--author" then
                if ccm_index + 1 >= length(ccm_args) then
                    give back command_error("--author needs a value.")
                end
                set ccm_author to ccm_args[ccm_index + 1]
                set ccm_index to ccm_index + 2
            else if ccm_token is "--time" then
                if ccm_index + 1 >= length(ccm_args) then
                    give back command_error("--time needs a number.")
                end
                set ccm_timestamp to number_or_nothing(ccm_args[ccm_index + 1])
                if ccm_timestamp is nothing then
                    give back command_error("--time must be a non-negative whole number.")
                end
                if floor(ccm_timestamp) is not ccm_timestamp or ccm_timestamp < 0 then
                    give back command_error("--time must be a non-negative whole number.")
                end
                set ccm_timestamp to floor(ccm_timestamp)
                set ccm_index to ccm_index + 2
            else if ccm_token is "--tree" then
                if ccm_index + 1 >= length(ccm_args) then
                    give back command_error("--tree needs a tree id.")
                end
                set ccm_tree to ccm_args[ccm_index + 1]
                set ccm_index to ccm_index + 2
            else if ccm_token is "--staged" or ccm_token is "--index" then
                set ccm_staged to yes
                set ccm_index to ccm_index + 1
            else
                give back command_error("Unknown commit option: " + ccm_token)
            end
        end
        if ccm_message_set is no then
            give back command_error("commit needs -m MESSAGE.")
        end
        if ccm_staged is yes and ccm_tree is not "" then
            give back command_error("commit --staged cannot be combined with --tree.")
        end
        if ccm_staged is yes then
            set ccm_saved_index to read_index(ccm_repo)
            if ccm_saved_index.ok is no then
                give back command_error(ccm_saved_index.message)
            end
            set ccm_path_entries to []
            for each ccm_entry in ccm_saved_index.entries
                // A staged commit must not bake a dangling or wrongly typed
                // index object into history; validate before building a tree.
                set ccm_entry_read to read_object(ccm_repo, ccm_entry.id)
                if ccm_entry_read.ok is no then
                    give back command_error("Staged index entry '" + ccm_entry.path + "' references a missing object: " + ccm_entry.id)
                end
                if ccm_entry_read.obj.type is not tree_kind(ccm_entry.mode) then
                    give back command_error("Staged index entry '" + ccm_entry.path + "' expects " + tree_kind(ccm_entry.mode) + " but points to " + ccm_entry_read.obj.type + ": " + ccm_entry.id)
                end
                set ccm_path_entries to push(ccm_path_entries, {path: ccm_entry.path, id: ccm_entry.id, mode: ccm_entry.mode})
            end
            set ccm_staged_tree to write_tree_from_paths(ccm_repo, ccm_path_entries)
            if ccm_staged_tree.ok is no then
                give back command_error(ccm_staged_tree.message)
            end
            set ccm_tree to ccm_staged_tree.id
        end
        if ccm_tree is "" then
            set ccm_result to commit(ccm_repo, ccm_message, ccm_author, ccm_timestamp)
            if ccm_result.ok is no then
                give back command_error(ccm_result.message)
            end
            give back command_success("[" + head_ref(ccm_repo) + " " + short_id(ccm_result.id) + "] " + ccm_message, yes)
        end
        set ccm_parents to []
        set ccm_head to head_commit(ccm_repo)
        if ccm_head.ok is yes and ccm_head.id is not nothing then
            set ccm_parents to [ccm_head.id]
        end
        set ccm_written to write_commit(ccm_repo, ccm_tree, ccm_parents, ccm_author, ccm_message, ccm_timestamp)
        if ccm_written.ok is no then
            give back command_error(ccm_written.message)
        end
        set ccm_updated to update_head(ccm_repo, ccm_written.id)
        if ccm_updated.ok is no then
            give back command_error(ccm_updated.message)
        end
        set ccm_flat to flatten_tree(ccm_repo, ccm_tree)
        if ccm_flat.ok is no then
            give back command_error("Cannot update index after commit: " + ccm_flat.message)
        end
        set ccm_indexed to write_index(ccm_repo, ccm_flat.entries)
        if ccm_indexed.ok is no then
            give back command_error("Cannot write index after commit: " + ccm_indexed.message)
        end
        give back command_success("[" + head_ref(ccm_repo) + " " + short_id(ccm_written.id) + "] " + ccm_message, yes)
    end

    to cli_log(clg_repo, clg_args)
        set clg_start to nothing
        set clg_limit to nothing
        set clg_oneline to no
        set clg_index to 0
        while clg_index < length(clg_args)
            set clg_token to clg_args[clg_index]
            if clg_token is "--oneline" then
                set clg_oneline to yes
                set clg_index to clg_index + 1
            else if clg_token is "-n" or clg_token is "--max-count" then
                if clg_index + 1 >= length(clg_args) then
                    give back command_error(clg_token + " needs a count.")
                end
                set clg_parsed to number_or_nothing(clg_args[clg_index + 1])
                if clg_parsed is nothing then
                    give back command_error("log count must be a non-negative whole number.")
                end
                if clg_parsed < 0 then
                    give back command_error("log count must be a non-negative whole number.")
                end
                if floor(clg_parsed) is not clg_parsed then
                    give back command_error("log count must be a non-negative whole number.")
                end
                if clg_parsed > MAX_HISTORY_COMMITS then
                    give back command_error("log count is too large.")
                end
                set clg_limit to floor(clg_parsed)
                set clg_index to clg_index + 2
            else if starts_with(clg_token, "--max-count=") or starts_with(clg_token, "-n=") then
                set clg_prefix to "--max-count="
                if starts_with(clg_token, "-n=") then
                    set clg_prefix to "-n="
                end
                set clg_parsed to number_or_nothing(text.slice(clg_token, length(clg_prefix), length(clg_token) - length(clg_prefix)))
                if clg_parsed is nothing then
                    give back command_error("log count must be a non-negative whole number.")
                end
                if clg_parsed < 0 then
                    give back command_error("log count must be a non-negative whole number.")
                end
                if floor(clg_parsed) is not clg_parsed then
                    give back command_error("log count must be a non-negative whole number.")
                end
                if clg_parsed > MAX_HISTORY_COMMITS then
                    give back command_error("log count is too large.")
                end
                set clg_limit to floor(clg_parsed)
                set clg_index to clg_index + 1
            else if starts_with(clg_token, "-") then
                give back command_error("Unknown log option: " + clg_token)
            else if clg_start is nothing then
                set clg_start to clg_token
                set clg_index to clg_index + 1
            else
                give back command_error("log accepts one starting id.")
            end
        end
        set clg_history to history_limited(clg_repo, clg_start, clg_limit)
        if clg_history.ok is no then
            give back command_error(clg_history.message)
        end
        set clg_commits to clg_history.commits
        if length(clg_commits) is 0 then
            give back command_success("No commits.", no)
        end
        if clg_oneline is yes then
            set clg_lines to []
            for each clg_commit in clg_commits
                set clg_lines to push(clg_lines, short_id(clg_commit.id) + " " + first_line(clg_commit.message))
            end
            give back command_success(join(clg_lines, "\n"), no)
        end
        set clg_texts to []
        for each clg_commit in clg_commits
            set clg_texts to push(clg_texts, format_commit(clg_commit.id, clg_commit))
        end
        give back command_success(join(clg_texts, "\n\n"), no)
    end

    to valid_branch_name(vbn_name)
        if is_blank_text(vbn_name) then
            give back no
        end
        if starts_with(vbn_name, "-") or starts_with(vbn_name, ".") or starts_with(vbn_name, "/") then
            give back no
        end
        if has_control_char(vbn_name) then
            give back no
        end
        if has_non_nfc_char(vbn_name) then
            give back no
        end
        if has_platform_separator(vbn_name) then
            give back no
        end
        if contains(vbn_name, " ") or contains(vbn_name, "..") then
            give back no
        end
        if contains(vbn_name, "~") or contains(vbn_name, "^") or contains(vbn_name, ":") then
            give back no
        end
        if contains(vbn_name, "?") or contains(vbn_name, "*") or contains(vbn_name, "\\") then
            give back no
        end
        if contains(vbn_name, "[") or contains(vbn_name, "@{") then
            give back no
        end
        if ends_with(vbn_name, "/") or contains(vbn_name, "//") or ends_with(vbn_name, ".") then
            give back no
        end
        give back yes
    end

    to cli_diff(cdf_repo, cdf_args)
        set cdf_mode to "summary"
        set cdf_ids to []
        for each cdf_token in cdf_args
            if cdf_token is "--name-only" then
                set cdf_mode to "name-only"
            else if cdf_token is "--name-status" then
                set cdf_mode to "name-status"
            else if starts_with(cdf_token, "-") then
                give back command_error("Unknown diff option: " + cdf_token)
            else
                set cdf_ids to push(cdf_ids, cdf_token)
            end
        end
        if length(cdf_ids) > 2 then
            give back command_error("diff accepts at most two ids.")
        end
        set cdf_result to nothing
        if length(cdf_ids) is 0 then
            set cdf_result to diff_work_tree(cdf_repo, nothing)
        else if length(cdf_ids) is 1 then
            set cdf_result to diff_work_tree(cdf_repo, cdf_ids[0])
        else
            set cdf_result to diff_tree_ids(cdf_repo, cdf_ids[0], cdf_ids[1])
        end
        if cdf_result.ok is no then
            give back command_error(cdf_result.message)
        end
        give back command_success(format_diff(cdf_result, cdf_mode), no)
    end

    to cli_rev_list(crl_repo, crl_args)
        set crl_count to no
        set crl_limit to nothing
        set crl_start to nothing
        set crl_index to 0
        while crl_index < length(crl_args)
            set crl_token to crl_args[crl_index]
            if crl_token is "--count" then
                set crl_count to yes
                set crl_index to crl_index + 1
            else if crl_token is "-n" or crl_token is "--max-count" then
                if crl_index + 1 >= length(crl_args) then
                    give back command_error(crl_token + " needs a count.")
                end
                set crl_parsed to number_or_nothing(crl_args[crl_index + 1])
                if crl_parsed is nothing then
                    give back command_error("rev-list count must be a non-negative whole number.")
                end
                if crl_parsed < 0 then
                    give back command_error("rev-list count must be a non-negative whole number.")
                end
                if floor(crl_parsed) is not crl_parsed then
                    give back command_error("rev-list count must be a non-negative whole number.")
                end
                if crl_parsed > MAX_REV_LIST_COMMITS then
                    give back command_error("rev-list count is too large.")
                end
                set crl_limit to floor(crl_parsed)
                set crl_index to crl_index + 2
            else if starts_with(crl_token, "--max-count=") or starts_with(crl_token, "-n=") then
                set crl_prefix to "--max-count="
                if starts_with(crl_token, "-n=") then
                    set crl_prefix to "-n="
                end
                set crl_parsed to number_or_nothing(text.slice(crl_token, length(crl_prefix), length(crl_token) - length(crl_prefix)))
                if crl_parsed is nothing then
                    give back command_error("rev-list count must be a non-negative whole number.")
                end
                if crl_parsed < 0 then
                    give back command_error("rev-list count must be a non-negative whole number.")
                end
                if floor(crl_parsed) is not crl_parsed then
                    give back command_error("rev-list count must be a non-negative whole number.")
                end
                if crl_parsed > MAX_REV_LIST_COMMITS then
                    give back command_error("rev-list count is too large.")
                end
                set crl_limit to floor(crl_parsed)
                set crl_index to crl_index + 1
            else if starts_with(crl_token, "-") then
                give back command_error("Unknown rev-list option: " + crl_token)
            else if crl_start is nothing then
                set crl_start to crl_token
                set crl_index to crl_index + 1
            else
                give back command_error("rev-list accepts one starting id.")
            end
        end
        set crl_result to rev_list(crl_repo, crl_start, crl_limit)
        if crl_result.ok is no then
            give back command_error(crl_result.message)
        end
        if crl_count is yes then
            give back command_success(to_text(length(crl_result.ids)), no)
        end
        if length(crl_result.ids) is 0 then
            give back command_success("", no)
        end
        give back command_success(join(crl_result.ids, "\n"), no)
    end

    to cli_checkout(cck_repo, cck_args)
        set cck_id to ""
        set cck_target to ""
        set cck_new_branch to ""
        set cck_index to 0
        while cck_index < length(cck_args)
            set cck_token to cck_args[cck_index]
            if cck_token is "--target" or cck_token is "-C" then
                if cck_index + 1 >= length(cck_args) then
                    give back command_error(cck_token + " needs a directory.")
                end
                set cck_target to cck_args[cck_index + 1]
                set cck_index to cck_index + 2
            else if cck_token is "-b" or cck_token is "--branch" then
                if cck_index + 1 >= length(cck_args) then
                    give back command_error(cck_token + " needs a branch name.")
                end
                set cck_new_branch to cck_args[cck_index + 1]
                set cck_index to cck_index + 2
            else if starts_with(cck_token, "-") then
                give back command_error("Unknown checkout option: " + cck_token)
            else if cck_id is "" then
                set cck_id to cck_token
                set cck_index to cck_index + 1
            else
                give back command_error("checkout accepts one commit or tree id.")
            end
        end
        if cck_target is not "" then
            set cck_safe to safe_target_path(cck_repo, cck_target)
            if cck_safe.ok is no then
                give back command_error(cck_safe.message)
            end
        end
        if cck_new_branch is "" and cck_id is "" then
            give back command_error("checkout needs a commit, tree or branch.")
        end
        set cck_attach to ""
        set cck_resolved_id to cck_id
        if cck_new_branch is not "" then
            if valid_branch_name(cck_new_branch) is no then
                give back command_error("Invalid branch name: " + cck_new_branch)
            end
            set cck_existing to ref_get(cck_repo, "refs/heads/" + cck_new_branch)
            if cck_existing.ok is no then
                give back command_error(cck_existing.message)
            end
            if cck_existing.id is not nothing then
                give back command_error("Branch already exists: " + cck_new_branch)
            end
            set cck_start_id to nothing
            if cck_id is "" then
                set cck_head to head_commit(cck_repo)
                if cck_head.ok is no then
                    give back command_error(cck_head.message)
                end
                set cck_start_id to cck_head.id
            else
                set cck_start to resolve_ref(cck_repo, cck_id)
                if cck_start.ok is no then
                    give back command_error(cck_start.message)
                end
                set cck_start_id to cck_start.id
            end
            if cck_start_id is nothing then
                give back command_error("Cannot create a branch before the first commit.")
            end
            set cck_start_obj to read_object(cck_repo, cck_start_id)
            if cck_start_obj.ok is no then
                give back command_error(cck_start_obj.message)
            end
            if cck_start_obj.obj.type is not OBJECT_COMMIT then
                give back command_error("Cannot create a branch at a " + cck_start_obj.obj.type + ": " + cck_start_id)
            end
            set cck_created to ref_set(cck_repo, "refs/heads/" + cck_new_branch, cck_start_id)
            if cck_created.ok is no then
                give back command_error(cck_created.message)
            end
            set cck_attach to "refs/heads/" + cck_new_branch
            set cck_resolved_id to cck_start_id
        else
            if not object_exists(cck_repo, cck_id) then
                set cck_resolved to resolve_ref(cck_repo, cck_id)
                if cck_resolved.ok is no then
                    give back command_error(cck_resolved.message)
                end
                if cck_resolved.id is nothing then
                    give back command_error("Ref has no commit: " + cck_id)
                end
                set cck_resolved_id to cck_resolved.id
                if starts_with(cck_resolved.name, "refs/heads/") then
                    set cck_attach to cck_resolved.name
                end
            end
        end
        set cck_previous_head to head_ref(cck_repo)
        if cck_attach is not "" then
            set cck_switched to set_head(cck_repo, cck_attach)
            if cck_switched.ok is no then
                give back command_error(cck_switched.message)
            end
        end
        set cck_result to checkout(cck_repo, cck_resolved_id, cck_target)
        if cck_result.ok is no then
            if cck_attach is not "" then
                set_head(cck_repo, cck_previous_head)
                if cck_new_branch is not "" then
                    ref_delete(cck_repo, cck_attach)
                end
            end
            give back command_error(cck_result.message)
        end
        give back command_success("Checked out " + short_id(cck_resolved_id) + " (" + to_text(cck_result.files) + " files) into " + cck_result.target + ".", yes)
    end

    to cli_status(cst_repo, cst_args)
        set cst_porcelain to no
        for each cst_token in cst_args
            if cst_token is "--porcelain" or cst_token is "-s" or cst_token is "--short" then
                set cst_porcelain to yes
            else
                give back command_error("Unknown status option: " + cst_token)
            end
        end
        set cst_result to status(cst_repo)
        if cst_result.ok is no then
            give back command_error(cst_result.message)
        end
        if cst_porcelain is no then
            give back command_success(format_status(cst_result), no)
        end
        set cst_lines to []
        for each cst_path in cst_result.changed
            set cst_lines to push(cst_lines, " M " + cst_path)
        end
        for each cst_path in cst_result.missing
            set cst_lines to push(cst_lines, " D " + cst_path)
        end
        for each cst_path in cst_result.untracked
            set cst_lines to push(cst_lines, "?? " + cst_path)
        end
        give back command_success(join(cst_lines, "\n"), no)
    end

    to cli_ls_files(lsf_repo, lsf_args)
        for each lsf_token in lsf_args
            if starts_with(lsf_token, "-") then
                give back command_error("Unknown ls-files option: " + lsf_token)
            else
                give back command_error("ls-files accepts no arguments.")
            end
        end
        set lsf_index to read_index(lsf_repo)
        if lsf_index.ok is no then
            give back command_error(lsf_index.message)
        end
        if length(lsf_index.entries) is 0 then
            give back command_success("", no)
        end
        set lsf_lines to []
        for each lsf_entry in sort(lsf_index.entries, "path")
            set lsf_lines to push(lsf_lines, lsf_entry.mode + " " + lsf_entry.id + "\t" + lsf_entry.path)
        end
        give back command_success(join(lsf_lines, "\n"), no)
    end

    to index_find(ixf_entries, ixf_path)
        for each ixf_entry in ixf_entries
            if ixf_entry.path is ixf_path then
                give back ixf_entry
            end
        end
        give back nothing
    end

    to index_upsert(iup_entries, iup_entry)
        set iup_result to []
        set iup_found to no
        for each iup_item in iup_entries
            if iup_item.path is iup_entry.path then
                set iup_result to push(iup_result, iup_entry)
                set iup_found to yes
            else
                set iup_result to push(iup_result, iup_item)
            end
        end
        if iup_found is no then
            set iup_result to push(iup_result, iup_entry)
        end
        give back sort(iup_result, "path")
    end

    to index_drop(ixd_entries, ixd_path)
        set ixd_result to []
        for each ixd_entry in ixd_entries
            if ixd_entry.path is not ixd_path then
                set ixd_result to push(ixd_result, ixd_entry)
            end
        end
        give back ixd_result
    end

    to cli_add(cad_repo, cad_args)
        set cad_all to no
        set cad_paths to []
        set cad_end to no
        for each cad_token in cad_args
            if cad_end is yes then
                set cad_paths to push(cad_paths, cad_token)
            else if cad_token is "--" then
                set cad_end to yes
            else if cad_token is "-A" or cad_token is "--all" then
                set cad_all to yes
            else if starts_with(cad_token, "-") then
                give back command_error("Unknown add option: " + cad_token)
            else
                set cad_paths to push(cad_paths, cad_token)
            end
        end
        // Normalize command-line paths the way a real staging command does:
        // accept "./name", a trailing slash on directories, and "." / "./"
        // as a request to reconcile the whole work tree.
        set cad_normalized to []
        for each cad_path in cad_paths
            set cad_clean to cad_path
            while starts_with(cad_clean, "./")
                set cad_clean to text.slice(cad_clean, 2, length(cad_clean) - 2)
            end
            while ends_with(cad_clean, "/") and length(cad_clean) > 1
                set cad_clean to text.slice(cad_clean, 0, length(cad_clean) - 1)
            end
            if cad_clean is "" or cad_clean is "." then
                set cad_all to yes
            else
                set cad_normalized to push(cad_normalized, cad_clean)
            end
        end
        set cad_paths to cad_normalized
        if cad_all is no and length(cad_paths) is 0 then
            give back command_error("add needs a path or --all.")
        end
        set cad_existing to read_index(cad_repo)
        if cad_existing.ok is no then
            give back command_error(cad_existing.message)
        end
        set cad_entries to cad_existing.entries
        set cad_added to 0
        if cad_all is yes then
            set cad_scan to scan_work_tree(cad_repo.work_tree)
            if cad_scan.ok is no then
                give back command_error(cad_scan.message)
            end
            set cad_entries to []
            for each cad_file in cad_scan.files
                set cad_blob to write_blob(cad_repo, cad_file.content)
                if cad_blob.ok is no then
                    give back command_error(cad_blob.message)
                end
                set cad_entries to push(cad_entries, {path: cad_file.path, id: cad_blob.id, mode: cad_file.mode})
                set cad_added to cad_added + 1
            end
        else
            for each cad_path in cad_paths
                set cad_parts to path_parts(cad_path)
                if cad_parts.ok is no then
                    give back command_error(cad_parts.message)
                end
                set cad_full to join_path(cad_repo.work_tree, cad_path)
                if not files.exists(cad_full) then
                    give back command_error("Path does not exist: " + cad_path)
                end
                if path_appears_symlink(cad_full, nothing) then
                    give back command_error("Refusing to add symlink: " + cad_path)
                end
                set cad_comp to has_symlink_component(cad_repo.work_tree, cad_path)
                if cad_comp.ok is yes then
                    give back command_error("Refusing to add path through symlink: " + cad_comp.path)
                end
                if is_directory(cad_full) then
                    set cad_scan to scan_directory(cad_full, cad_path + "/", [])
                    if cad_scan.ok is no then
                        give back command_error(cad_scan.message)
                    end
                    for each cad_file in cad_scan.files
                        set cad_blob to write_blob(cad_repo, cad_file.content)
                        if cad_blob.ok is no then
                            give back command_error(cad_blob.message)
                        end
                        set cad_entries to index_upsert(cad_entries, {path: cad_file.path, id: cad_blob.id, mode: cad_file.mode})
                        set cad_added to cad_added + 1
                    end
                else
                    set cad_content to ""
                    try
                        set cad_content to files.read(cad_full)
                    catch error of Error cad_problem
                        give back command_error("Cannot read " + cad_path + ": " + cad_problem.message)
                    end
                    set cad_blob to write_blob(cad_repo, cad_content)
                    if cad_blob.ok is no then
                        give back command_error(cad_blob.message)
                    end
                    set cad_entries to index_upsert(cad_entries, {path: cad_path, id: cad_blob.id, mode: MODE_FILE})
                    set cad_added to cad_added + 1
                end
            end
        end
        set cad_saved to write_index(cad_repo, sort(cad_entries, "path"))
        if cad_saved.ok is no then
            give back command_error(cad_saved.message)
        end
        give back command_success("Added " + to_text(cad_added) + " file(s).", yes)
    end

    to cli_rm(crm_repo, crm_args)
        set crm_cached to no
        set crm_paths to []
        set crm_end to no
        for each crm_token in crm_args
            if crm_end is yes then
                set crm_paths to push(crm_paths, crm_token)
            else if crm_token is "--" then
                set crm_end to yes
            else if crm_token is "-c" or crm_token is "--cached" then
                set crm_cached to yes
            else if starts_with(crm_token, "-") then
                give back command_error("Unknown rm option: " + crm_token)
            else
                set crm_paths to push(crm_paths, crm_token)
            end
        end
        if length(crm_paths) is 0 then
            give back command_error("rm needs at least one path.")
        end
        set crm_unique to []
        for each crm_path in crm_paths
            if crm_path is in crm_unique then
                give back command_error("Duplicate path: " + crm_path)
            end
            set crm_unique to push(crm_unique, crm_path)
        end
        set crm_existing to read_index(crm_repo)
        if crm_existing.ok is no then
            give back command_error(crm_existing.message)
        end
        set crm_entries to crm_existing.entries
        for each crm_path in crm_paths
            set crm_parts to path_parts(crm_path)
            if crm_parts.ok is no then
                give back command_error(crm_parts.message)
            end
            if index_find(crm_entries, crm_path) is nothing then
                give back command_error("Path is not in the index: " + crm_path)
            end
        end
        // Reject every directory collision before deleting anything so a bad
        // path cannot leave the work tree half-removed while the index stays
        // unchanged.
        if crm_cached is no then
            for each crm_path in crm_paths
                set crm_full to join_path(crm_repo.work_tree, crm_path)
                set crm_comp to has_symlink_component(crm_repo.work_tree, crm_path)
                if crm_comp.ok is yes then
                    give back command_error("Refusing to remove path through symlink: " + crm_comp.path)
                end
                if path_appears_symlink(crm_full, nothing) then
                    give back command_error("Refusing to remove symlink: " + crm_path)
                end
                if files.exists(crm_full) and is_directory(crm_full) then
                    give back command_error("Path is a directory: " + crm_path)
                end
            end
        end
        for each crm_path in crm_paths
            if crm_cached is no then
                set crm_full to join_path(crm_repo.work_tree, crm_path)
                if path_appears_symlink(crm_full, nothing) then
                    give back command_error("Refusing to remove symlink: " + crm_path)
                end
                if files.exists(crm_full) then
                    if is_directory(crm_full) then
                        give back command_error("Path is a directory: " + crm_path)
                    end
                    try
                        files.delete(crm_full)
                    catch error of Error crm_problem
                        give back command_error("Cannot remove " + crm_path + ": " + crm_problem.message)
                    end
                end
            end
            set crm_entries to index_drop(crm_entries, crm_path)
        end
        set crm_saved to write_index(crm_repo, sort(crm_entries, "path"))
        if crm_saved.ok is no then
            give back command_error(crm_saved.message)
        end
        if crm_cached is yes then
            give back command_success("Removed " + to_text(length(crm_paths)) + " path(s) from the index.", yes)
        end
        give back command_success("Removed " + to_text(length(crm_paths)) + " path(s).", yes)
    end

    to cli_reset(csr_repo, csr_args)
        set csr_paths to []
        set csr_end to no
        for each csr_token in csr_args
            if csr_end is yes then
                set csr_paths to push(csr_paths, csr_token)
            else if csr_token is "--" then
                set csr_end to yes
            else if starts_with(csr_token, "-") then
                give back command_error("Unknown reset option: " + csr_token)
            else
                set csr_paths to push(csr_paths, csr_token)
            end
        end
        set csr_existing to read_index(csr_repo)
        if csr_existing.ok is no then
            give back command_error(csr_existing.message)
        end
        set csr_entries to csr_existing.entries
        set csr_head to head_commit(csr_repo)
        if csr_head.ok is no then
            give back command_error(csr_head.message)
        end
        set csr_base to []
        if csr_head.id is not nothing then
            set csr_commit to read_commit(csr_repo, csr_head.id)
            if csr_commit.ok is no then
                give back command_error(csr_commit.message)
            end
            set csr_flat to flatten_tree(csr_repo, csr_commit.commit.tree)
            if csr_flat.ok is no then
                give back command_error(csr_flat.message)
            end
            set csr_base to csr_flat.entries
        end
        if length(csr_paths) is 0 then
            set csr_entries to csr_base
        else
            for each csr_path in csr_paths
                set csr_parts to path_parts(csr_path)
                if csr_parts.ok is no then
                    give back command_error(csr_parts.message)
                end
                set csr_base_entry to find_entry_by_path(csr_base, csr_path)
                if csr_base_entry is nothing then
                    set csr_entries to index_drop(csr_entries, csr_path)
                else
                    set csr_entries to index_upsert(csr_entries, {path: csr_path, id: csr_base_entry.id, mode: csr_base_entry.mode})
                end
            end
        end
        set csr_saved to write_index(csr_repo, sort(csr_entries, "path"))
        if csr_saved.ok is no then
            give back command_error(csr_saved.message)
        end
        give back command_success("Reset index to " + to_text(length(csr_entries)) + " entry(ies).", yes)
    end

    to cli_bundle(cbu_repo, cbu_args)
        if length(cbu_args) is not 1 then
            give back command_error("bundle needs one output path.")
        end
        if starts_with(cbu_args[0], "-") then
            give back command_error("Unknown bundle option: " + cbu_args[0])
        end
        set cbu_export to export_bundle(cbu_repo)
        if cbu_export.ok is no then
            give back command_error(cbu_export.message)
        end
        set cbu_written to atomic_write_text(cbu_args[0], cbu_export.text)
        if cbu_written.ok is no then
            give back command_error(cbu_written.message)
        end
        give back command_success("Wrote bundle with " + to_text(cbu_export.objects) + " object(s) to " + cbu_args[0] + ".", no)
    end

    to cli_restore(crr_repo, crr_args)
        set crr_force to no
        set crr_path to ""
        for each crr_token in crr_args
            if crr_token is "--force" or crr_token is "-f" then
                set crr_force to yes
            else if starts_with(crr_token, "-") then
                give back command_error("Unknown restore option: " + crr_token)
            else if crr_path is "" then
                set crr_path to crr_token
            else
                give back command_error("restore accepts one bundle path.")
            end
        end
        if crr_path is "" then
            give back command_error("restore needs a bundle path.")
        end
        set crr_text to ""
        try
            set crr_text to files.read(crr_path)
        catch error of Error crr_problem
            give back command_error("Cannot read " + crr_path + ": " + crr_problem.message)
        end
        set crr_result to restore_bundle_text(crr_repo, crr_text, crr_force)
        if crr_result.ok is no then
            give back command_error(crr_result.message)
        end
        set crr_suffix to ""
        if crr_result.forced is yes then
            set crr_suffix to " (forced)"
        end
        give back command_success("Restored " + to_text(crr_result.objects) + " object(s), " + to_text(crr_result.refs) + " ref(s) and " + to_text(crr_result.index) + " index entry(ies) from " + crr_path + crr_suffix + ".", yes)
    end

    to cli_stats(css_repo, css_args)
        for each css_token in css_args
            if starts_with(css_token, "-") then
                give back command_error("Unknown stats option: " + css_token)
            else
                give back command_error("stats accepts no arguments.")
            end
        end
        set css_stats to object_stats(css_repo)
        if css_stats.ok is no then
            give back command_error(css_stats.message)
        end
        set css_lines to []
        set css_lines to push(css_lines, "objects: " + to_text(css_stats.total))
        set css_lines to push(css_lines, "blobs: " + to_text(css_stats.blobs))
        set css_lines to push(css_lines, "trees: " + to_text(css_stats.trees))
        set css_lines to push(css_lines, "commits: " + to_text(css_stats.commits))
        set css_lines to push(css_lines, "db: " + css_stats.path)
        give back command_success(join(css_lines, "\n"), no)
    end

    // ---- deep integrity helpers --------------------------------------------

    to object_reference_errors(ore_repo, ore_id, ore_obj)
        set ore_errors to []
        if not is_record(ore_obj) then
            set ore_errors to push(ore_errors, "Object " + short_id(ore_id) + " is not a valid object record.")
            give back ore_errors
        end
        if ore_obj.type is OBJECT_TREE then
            if not is_list(ore_obj.entries) then
                set ore_errors to push(ore_errors, "Tree " + short_id(ore_id) + " has no readable entries.")
                give back ore_errors
            end
            if length(ore_obj.entries) > MAX_TREE_ENTRIES then
                set ore_errors to push(ore_errors, "Tree " + short_id(ore_id) + " has too many entries.")
                give back ore_errors
            end
            for each ore_entry in ore_obj.entries
                set ore_kind to tree_kind(ore_entry.mode)
                set ore_read to read_object_lenient(ore_repo, ore_entry.id)
                if ore_read.ok is no then
                    set ore_errors to push(ore_errors, "Tree " + short_id(ore_id) + " entry '" + ore_entry.name + "' references missing object: " + ore_entry.id)
                else if ore_read.obj.type is not ore_kind then
                    set ore_errors to push(ore_errors, "Tree " + short_id(ore_id) + " entry '" + ore_entry.name + "' expects " + ore_kind + " but points to " + ore_read.obj.type + ": " + ore_entry.id)
                end
            end
        else if ore_obj.type is OBJECT_COMMIT then
            if not is_list(ore_obj.parents) or length(ore_obj.parents) > MAX_OBJECT_RECORDS then
                set ore_errors to push(ore_errors, "Commit " + short_id(ore_id) + " has too many parents.")
                give back ore_errors
            end
            set ore_tree to read_object_lenient(ore_repo, ore_obj.tree)
            if ore_tree.ok is no then
                set ore_errors to push(ore_errors, "Commit " + short_id(ore_id) + " references missing tree: " + ore_obj.tree)
            else if ore_tree.obj.type is not OBJECT_TREE then
                set ore_errors to push(ore_errors, "Commit " + short_id(ore_id) + " tree is not a tree: " + ore_obj.tree)
            end
            for each ore_parent in ore_obj.parents
                set ore_parent_read to read_object_lenient(ore_repo, ore_parent)
                if ore_parent_read.ok is no then
                    set ore_errors to push(ore_errors, "Commit " + short_id(ore_id) + " references missing parent: " + ore_parent)
                else if ore_parent_read.obj.type is not OBJECT_COMMIT then
                    set ore_errors to push(ore_errors, "Commit " + short_id(ore_id) + " parent is not a commit: " + ore_parent)
                end
            end
        end
        give back ore_errors
    end

    to collect_reachable(cre_repo)
        set cre_pending to []
        set cre_seen to []
        set cre_refs to list_refs(cre_repo)
        if cre_refs.ok is no then
            give back {ok: no, ids: [], message: cre_refs.message}
        end
        for each cre_ref in cre_refs.refs
            set cre_pending to push(cre_pending, cre_ref.id)
        end
        set cre_head to head_ref(cre_repo)
        if starts_with(cre_head, "refs/") then
            set cre_head_ref to ref_get(cre_repo, cre_head)
            if cre_head_ref.ok is no then
                give back {ok: no, ids: [], message: cre_head_ref.message}
            end
            if cre_head_ref.id is not nothing then
                set cre_pending to push(cre_pending, cre_head_ref.id)
            end
        else if trim(cre_head) is not "" then
            set cre_pending to push(cre_pending, trim(cre_head))
        end
        set cre_index to read_index(cre_repo)
        if cre_index.ok is no then
            give back {ok: no, ids: [], message: cre_index.message}
        end
        for each cre_entry in cre_index.entries
            set cre_pending to push(cre_pending, cre_entry.id)
        end
        if length(cre_pending) > MAX_OBJECT_RECORDS then
            give back {ok: no, ids: [], message: "Reachability roots exceed the maximum of " + to_text(MAX_OBJECT_RECORDS) + " objects."}
        end
        while length(cre_pending) > 0
            set cre_id to cre_pending[length(cre_pending) - 1]
            set cre_pending to take(cre_pending, length(cre_pending) - 1)
            if not (cre_id is in cre_seen) then
                if length(cre_seen) >= MAX_OBJECT_RECORDS then
                    give back {ok: no, ids: [], message: "Reachability exceeds the maximum of " + to_text(MAX_OBJECT_RECORDS) + " objects."}
                end
                if length(cre_pending) > MAX_OBJECT_RECORDS then
                    give back {ok: no, ids: [], message: "Reachability worklist exceeds the maximum."}
                end
                set cre_seen to push(cre_seen, cre_id)
                set cre_read to read_object_lenient(cre_repo, cre_id)
                if cre_read.ok is no then
                    give back {ok: no, ids: [], message: "Cannot reach object while collecting: " + cre_read.message}
                end
                if cre_read.obj.type is OBJECT_COMMIT then
                    if not is_list(cre_read.obj.parents) or length(cre_read.obj.parents) > MAX_OBJECT_RECORDS then
                        give back {ok: no, ids: [], message: "Commit has too many parents while collecting reachability."}
                    end
                    set cre_pending to push(cre_pending, cre_read.obj.tree)
                    for each cre_parent in cre_read.obj.parents
                        set cre_pending to push(cre_pending, cre_parent)
                    end
                else if cre_read.obj.type is OBJECT_TREE then
                    if not is_list(cre_read.obj.entries) or length(cre_read.obj.entries) > MAX_TREE_ENTRIES then
                        give back {ok: no, ids: [], message: "Tree has too many entries while collecting reachability."}
                    end
                    for each cre_child in cre_read.obj.entries
                        set cre_pending to push(cre_pending, cre_child.id)
                    end
                end
            end
        end
        give back {ok: yes, ids: sort(cre_seen), message: ""}
    end

    to gc_repo(gcr_repo, gcr_dry_run)
        set gcr_reach to collect_reachable(gcr_repo)
        if gcr_reach.ok is no then
            give back {ok: no, before: 0, after: 0, removed: 0, dry_run: gcr_dry_run, message: gcr_reach.message}
        end
        if not files.exists(gcr_repo.objects_path) then
            give back {ok: yes, before: 0, after: 0, removed: 0, dry_run: gcr_dry_run, message: ""}
        end
        set gcr_raw to ""
        try
            set gcr_raw to files.read(gcr_repo.objects_path)
        catch error of Error gcr_problem
            give back {ok: no, before: 0, after: 0, removed: 0, dry_run: gcr_dry_run, message: "Cannot read object database: " + gcr_problem.message}
        end
        if text_byte_length(gcr_raw) > MAX_OBJECT_DB_BYTES then
            give back {ok: no, before: 0, after: 0, removed: 0, dry_run: gcr_dry_run, message: "Object database exceeds the maximum size."}
        end
        set gcr_keep to []
        set gcr_before to 0
        set gcr_removed to 0
        for each gcr_line in text.split(gcr_raw, "\n")
            if trim(gcr_line) is not "" then
                set gcr_before to gcr_before + 1
                if gcr_before > MAX_OBJECT_RECORDS then
                    give back {ok: no, before: gcr_before, after: length(gcr_keep), removed: gcr_removed, dry_run: gcr_dry_run, message: "Object database has too many records."}
                end
                if text_byte_length(gcr_line) > MAX_OBJECT_RECORD_BYTES then
                    give back {ok: no, before: gcr_before, after: length(gcr_keep), removed: gcr_removed, dry_run: gcr_dry_run, message: "Object database has a corrupt record; run repair first: object record is too large."}
                end
                set gcr_parsed to parse_object_line(gcr_line)
                if gcr_parsed.ok is no then
                    give back {ok: no, before: gcr_before, after: length(gcr_keep), removed: gcr_removed, dry_run: gcr_dry_run, message: "Object database has a corrupt record; run repair first: " + gcr_parsed.message}
                end
                if gcr_parsed.id is in gcr_reach.ids then
                    set gcr_keep to push(gcr_keep, gcr_parsed.id + " " + json.stringify(gcr_parsed.obj))
                else
                    set gcr_removed to gcr_removed + 1
                end
            end
        end
        if gcr_dry_run is yes then
            give back {ok: yes, before: gcr_before, after: length(gcr_keep), removed: gcr_removed, dry_run: yes, message: ""}
        end
        set gcr_text to ""
        if length(gcr_keep) > 0 then
            set gcr_text to join(gcr_keep, "\n") + "\n"
        end
        set gcr_written to atomic_write_text(gcr_repo.objects_path, gcr_text)
        if gcr_written.ok is no then
            give back {ok: no, before: gcr_before, after: length(gcr_keep), removed: gcr_removed, dry_run: no, message: gcr_written.message}
        end
        give back {ok: yes, before: gcr_before, after: length(gcr_keep), removed: gcr_removed, dry_run: no, message: ""}
    end

    to duplicate_object_errors(dob_repo)
        set dob_errors to []
        if not files.exists(dob_repo.objects_path) then
            give back dob_errors
        end
        set dob_raw to ""
        try
            set dob_raw to files.read(dob_repo.objects_path)
        catch error
            give back dob_errors
        end
        if text_byte_length(dob_raw) > MAX_OBJECT_DB_BYTES then
            give back ["Object database exceeds the maximum size."]
        end
        set dob_seen to []
        set dob_count to 0
        for each dob_line in text.split(dob_raw, "\n")
            if trim(dob_line) is not "" then
                set dob_count to dob_count + 1
                if dob_count > MAX_OBJECT_RECORDS then
                    give back ["Object database has too many records."]
                end
                if text_byte_length(dob_line) <= MAX_OBJECT_RECORD_BYTES then
                    set dob_parsed to parse_object_line(dob_line)
                    if dob_parsed.ok is yes then
                    if dob_parsed.id is in dob_seen then
                        set dob_errors to push(dob_errors, "Duplicate object record: " + dob_parsed.id)
                    else
                        set dob_seen to push(dob_seen, dob_parsed.id)
                    end
                    end
                end
            end
        end
        give back dob_errors
    end

    to verify_repo(vfr_repo)
        set vfr_db to read_object_db_lenient(vfr_repo)
        if vfr_db.ok is no then
            give back {ok: no, errors: [vfr_db.message], checked: 0, message: vfr_db.message}
        end
        set vfr_errors to []
        for each vfr_db_error in vfr_db.errors
            set vfr_errors to push(vfr_errors, vfr_db_error)
        end
        set vfr_checked to 0
        for each vfr_record in vfr_db.records
            if vfr_record.ok is yes then
                set vfr_checked to vfr_checked + 1
                set vfr_reference_errors to object_reference_errors(vfr_repo, vfr_record.id, vfr_record.obj)
                for each vfr_reference_error in vfr_reference_errors
                    set vfr_errors to push(vfr_errors, vfr_reference_error)
                end
            end
        end
        set vfr_refs to list_refs(vfr_repo)
        if vfr_refs.ok is no then
            set vfr_errors to push(vfr_errors, vfr_refs.message)
        else
            set vfr_ref_names to []
            for each vfr_ref in vfr_refs.refs
                if not starts_with(vfr_ref.name, "refs/") then
                    set vfr_errors to push(vfr_errors, "Ref name is not under refs/: " + vfr_ref.name)
                else if not valid_ref_name(vfr_ref.name) then
                    set vfr_errors to push(vfr_errors, "Ref name is invalid: " + vfr_ref.name)
                end
                if vfr_ref.name is in vfr_ref_names then
                    set vfr_errors to push(vfr_errors, "Duplicate ref: " + vfr_ref.name)
                else
                    set vfr_ref_names to push(vfr_ref_names, vfr_ref.name)
                end
                if not object_exists(vfr_repo, vfr_ref.id) then
                    set vfr_errors to push(vfr_errors, "Ref points to missing object: " + vfr_ref.name + " -> " + vfr_ref.id)
                else if starts_with(vfr_ref.name, "refs/heads/") then
                    set vfr_ref_read to read_object_lenient(vfr_repo, vfr_ref.id)
                    if vfr_ref_read.ok is yes and vfr_ref_read.obj.type is not OBJECT_COMMIT then
                        set vfr_errors to push(vfr_errors, "Branch ref " + vfr_ref.name + " points to a " + vfr_ref_read.obj.type + " instead of a commit: " + vfr_ref.id)
                    end
                end
            end
        end
        // Validate the raw HEAD metadata file directly so a malformed or
        // dangling HEAD cannot be hidden by head_ref's safe default.
        set vfr_head_present to files.exists(vfr_repo.head_path)
        set vfr_head_raw to DEFAULT_HEAD
        if vfr_head_present then
            if path_appears_symlink(vfr_repo.head_path, nothing) then
                set vfr_errors to push(vfr_errors, "HEAD file is a symlink.")
                set vfr_head_raw to ""
            else
                try
                    set vfr_head_raw to trim(files.read(vfr_repo.head_path))
                catch error
                    set vfr_errors to push(vfr_errors, "Cannot read HEAD file.")
                    set vfr_head_raw to ""
                end
            end
        end
        if vfr_head_raw is "" then
            set vfr_head_raw to DEFAULT_HEAD
        end
        if starts_with(vfr_head_raw, "refs/") then
            if not valid_ref_name(vfr_head_raw) then
                set vfr_errors to push(vfr_errors, "HEAD ref name is invalid: " + vfr_head_raw)
            else
                set vfr_head_ref to ref_get(vfr_repo, vfr_head_raw)
                if vfr_head_ref.ok is no then
                    set vfr_errors to push(vfr_errors, "HEAD ref does not exist: " + vfr_head_raw)
                else if vfr_head_ref.id is nothing then
                    // Unborn branch HEAD is valid: a repository with no commit
                    // yet still names its future branch, as in fresh init.
                    if not starts_with(vfr_head_raw, "refs/heads/") then
                        set vfr_errors to push(vfr_errors, "HEAD ref does not exist: " + vfr_head_raw)
                    end
                else if not object_exists(vfr_repo, vfr_head_ref.id) then
                    set vfr_errors to push(vfr_errors, "HEAD ref points to missing object: " + vfr_head_raw + " -> " + vfr_head_ref.id)
                else
                    set vfr_head_read to read_object_lenient(vfr_repo, vfr_head_ref.id)
                    if vfr_head_read.ok is yes and vfr_head_read.obj.type is not OBJECT_COMMIT then
                        set vfr_errors to push(vfr_errors, "HEAD ref " + vfr_head_raw + " points to a " + vfr_head_read.obj.type + " instead of a commit: " + vfr_head_ref.id)
                    end
                end
            end
        else
            if has_control_char(vfr_head_raw) or has_non_nfc_char(vfr_head_raw) or contains(vfr_head_raw, " ") or contains(vfr_head_raw, "\t") then
                set vfr_errors to push(vfr_errors, "Detached HEAD target is invalid: " + vfr_head_raw)
            else if not object_exists(vfr_repo, vfr_head_raw) then
                set vfr_errors to push(vfr_errors, "Detached HEAD points to missing object: " + vfr_head_raw)
            else
                set vfr_head_read to read_object_lenient(vfr_repo, vfr_head_raw)
                if vfr_head_read.ok is yes and vfr_head_read.obj.type is not OBJECT_COMMIT then
                    set vfr_errors to push(vfr_errors, "Detached HEAD points to a " + vfr_head_read.obj.type + " instead of a commit: " + vfr_head_raw)
                end
            end
        end
        set vfr_index to read_index(vfr_repo)
        if vfr_index.ok is no then
            set vfr_errors to push(vfr_errors, vfr_index.message)
        else
            for each vfr_index_entry in vfr_index.entries
                set vfr_index_kind to tree_kind(vfr_index_entry.mode)
                set vfr_index_read to read_object_lenient(vfr_repo, vfr_index_entry.id)
                if vfr_index_read.ok is no then
                    set vfr_errors to push(vfr_errors, "Index entry '" + vfr_index_entry.path + "' references missing object: " + vfr_index_entry.id)
                else if vfr_index_read.obj.type is not vfr_index_kind then
                    set vfr_errors to push(vfr_errors, "Index entry '" + vfr_index_entry.path + "' expects " + vfr_index_kind + " but points to " + vfr_index_read.obj.type + ": " + vfr_index_entry.id)
                end
            end
        end
        if length(vfr_errors) is 0 then
            give back {ok: yes, errors: [], checked: vfr_checked, message: ""}
        end
        give back {ok: no, errors: vfr_errors, checked: vfr_checked, message: join(vfr_errors, "; ")}
    end

    to cli_verify(cvf_repo, cvf_args)
        set cvf_repair to no
        for each cvf_token in cvf_args
            if cvf_token is "--repair" then
                set cvf_repair to yes
            else
                give back command_error("Unknown fsck option: " + cvf_token)
            end
        end
        set cvf_repaired to nothing
        if cvf_repair is yes then
            set cvf_repaired to repair_repo(cvf_repo)
            if cvf_repaired.ok is no then
                give back command_error("Cannot repair object database: " + cvf_repaired.message)
            end
        end
        set cvf_result to verify_repo(cvf_repo)
        if cvf_result.ok is no then
            set cvf_lines to ["Repository has integrity errors:"]
            for each cvf_error in cvf_result.errors
                set cvf_lines to push(cvf_lines, "- " + cvf_error)
            end
            give back command_error(join(cvf_lines, "\n"))
        end
        if cvf_repaired is not nothing then
            set cvf_summary to "repaired " + to_text(cvf_repaired.before) + " record(s): dropped " + to_text(cvf_repaired.dropped) + ", duplicates " + to_text(cvf_repaired.duplicates) + "; ok " + to_text(cvf_result.checked) + " objects verified"
            give back command_success(cvf_summary, cvf_repaired.repaired)
        end
        give back command_success("ok " + to_text(cvf_result.checked) + " objects verified", no)
    end

    to cli_repair(cre_repo, cre_args)
        for each cre_token in cre_args
            if starts_with(cre_token, "-") then
                give back command_error("Unknown repair option: " + cre_token)
            else
                give back command_error("repair accepts no arguments.")
            end
        end
        set cre_result to repair_repo(cre_repo)
        if cre_result.ok is no then
            give back command_error(cre_result.message)
        end
        set cre_message to "Scanned " + to_text(cre_result.before) + " record(s); dropped " + to_text(cre_result.dropped) + ", duplicates " + to_text(cre_result.duplicates) + ", kept " + to_text(cre_result.after) + "."
        give back command_success(cre_message, cre_result.repaired)
    end

    to cli_lock(clk_repo, clk_args)
        for each clk_token in clk_args
            if starts_with(clk_token, "-") then
                give back command_error("Unknown lock option: " + clk_token)
            else
                give back command_error("lock accepts no arguments.")
            end
        end
        set clk_status to lock_info(clk_repo)
        set clk_lines to []
        set clk_lines to push(clk_lines, "path: " + clk_status.path)
        set clk_lines to push(clk_lines, "locked: " + to_text(clk_status.exists))
        if clk_status.exists is yes then
            set clk_lines to push(clk_lines, "valid: " + to_text(clk_status.valid))
            set clk_lines to push(clk_lines, "stale: " + to_text(clk_status.stale))
            set clk_lines to push(clk_lines, "pid: " + to_text(clk_status.pid))
            set clk_lines to push(clk_lines, "age: " + to_text(clk_status.age))
            set clk_lines to push(clk_lines, "alive: " + to_text(clk_status.alive))
            set clk_lines to push(clk_lines, "token: " + clk_status.token)
        end
        give back command_success(join(clk_lines, "\n"), no)
    end

    to cli_refs(crf_repo, crf_args)
        for each crf_token in crf_args
            if starts_with(crf_token, "-") then
                give back command_error("Unknown refs option: " + crf_token)
            else
                give back command_error("refs accepts no arguments.")
            end
        end
        set crf_list to list_refs(crf_repo)
        if crf_list.ok is no then
            give back command_error(crf_list.message)
        end
        set crf_lines to []
        set crf_head to head_commit(crf_repo)
        if crf_head.ok is yes and crf_head.id is not nothing then
            set crf_lines to push(crf_lines, crf_head.id + " HEAD (" + head_ref(crf_repo) + ")")
        end
        for each crf_ref in crf_list.refs
            set crf_lines to push(crf_lines, crf_ref.id + " " + crf_ref.name)
        end
        give back command_success(join(crf_lines, "\n"), no)
    end

    to cli_branch(cbr_repo, cbr_args)
        if length(cbr_args) is 0 then
            set cbr_list to list_refs(cbr_repo)
            if cbr_list.ok is no then
                give back command_error(cbr_list.message)
            end
            set cbr_lines to []
            set cbr_current to head_ref(cbr_repo)
            for each cbr_ref in cbr_list.refs
                if starts_with(cbr_ref.name, "refs/heads/") then
                    set cbr_name to text.slice(cbr_ref.name, length("refs/heads/"), length(cbr_ref.name) - length("refs/heads/"))
                    set cbr_prefix to "  "
                    if cbr_ref.name is cbr_current then
                        set cbr_prefix to "* "
                    end
                    set cbr_lines to push(cbr_lines, cbr_prefix + cbr_name)
                end
            end
            give back command_success(join(cbr_lines, "\n"), no)
        end
        set cbr_mode to "create"
        set cbr_offset to 0
        if cbr_args[0] is "-d" or cbr_args[0] is "--delete" or cbr_args[0] is "-D" then
            set cbr_mode to "delete"
            set cbr_offset to 1
        else if cbr_args[0] is "-m" or cbr_args[0] is "--move" then
            set cbr_mode to "move"
            set cbr_offset to 1
        else if cbr_args[0] is "--list" or cbr_args[0] is "-l" then
            set cbr_mode to "list"
            set cbr_offset to 1
        else if cbr_args[0] is "--show-current" or cbr_args[0] is "--current" then
            set cbr_mode to "current"
            set cbr_offset to 1
        end
        if cbr_mode is "current" then
            if length(cbr_args) is not 1 then
                give back command_error("branch --show-current accepts no names.")
            end
            set cbr_target to head_ref(cbr_repo)
            set cbr_branch_prefix to "refs/heads/"
            if starts_with(cbr_target, cbr_branch_prefix) then
                give back command_success(text.slice(cbr_target, length(cbr_branch_prefix), length(cbr_target) - length(cbr_branch_prefix)), no)
            end
            give back command_success("", no)
        end
        if cbr_mode is "list" then
            if length(cbr_args) is not 1 then
                give back command_error("branch --list accepts no names.")
            end
            set cbr_list to list_refs(cbr_repo)
            if cbr_list.ok is no then
                give back command_error(cbr_list.message)
            end
            set cbr_lines to []
            set cbr_current to head_ref(cbr_repo)
            for each cbr_ref in cbr_list.refs
                if starts_with(cbr_ref.name, "refs/heads/") then
                    set cbr_name to text.slice(cbr_ref.name, length("refs/heads/"), length(cbr_ref.name) - length("refs/heads/"))
                    set cbr_prefix to "  "
                    if cbr_ref.name is cbr_current then
                        set cbr_prefix to "* "
                    end
                    set cbr_lines to push(cbr_lines, cbr_prefix + cbr_name)
                end
            end
            give back command_success(join(cbr_lines, "\n"), no)
        end
        if cbr_mode is "delete" then
            if length(cbr_args) - cbr_offset < 1 then
                give back command_error("branch -d needs a branch name.")
            end
            if length(cbr_args) - cbr_offset > 1 then
                give back command_error("branch -d accepts one branch name.")
            end
            set cbr_name to cbr_args[cbr_offset]
            set cbr_current to head_ref(cbr_repo)
            if cbr_current is "refs/heads/" + cbr_name then
                give back command_error("Cannot delete the current branch: " + cbr_name)
            end
            set cbr_removed to ref_delete(cbr_repo, "refs/heads/" + cbr_name)
            if cbr_removed.ok is no then
                give back command_error(cbr_removed.message)
            end
            if cbr_removed.found is no then
                give back command_error("Branch not found: " + cbr_name)
            end
            give back command_success("Deleted branch " + cbr_name + ".", yes)
        end
        if cbr_mode is "move" then
            if length(cbr_args) - cbr_offset is not 2 then
                give back command_error("branch -m needs an old and a new name.")
            end
            set cbr_old to cbr_args[cbr_offset]
            set cbr_new to cbr_args[cbr_offset + 1]
            if valid_branch_name(cbr_new) is no then
                give back command_error("Invalid branch name: " + cbr_new)
            end
            set cbr_found to ref_get(cbr_repo, "refs/heads/" + cbr_old)
            if cbr_found.ok is no then
                give back command_error(cbr_found.message)
            end
            if cbr_found.id is nothing then
                give back command_error("Branch not found: " + cbr_old)
            end
            if cbr_old is cbr_new then
                give back command_success("Branch " + cbr_old + " is already named " + cbr_new + ".", no)
            end
            set cbr_existing to ref_get(cbr_repo, "refs/heads/" + cbr_new)
            if cbr_existing.ok is no then
                give back command_error(cbr_existing.message)
            end
            if cbr_existing.id is not nothing then
                give back command_error("Branch already exists: " + cbr_new)
            end
            set cbr_saved to ref_set(cbr_repo, "refs/heads/" + cbr_new, cbr_found.id)
            if cbr_saved.ok is no then
                give back command_error(cbr_saved.message)
            end
            set cbr_old_head to head_ref(cbr_repo)
            set cbr_was_current to no
            if cbr_old_head is "refs/heads/" + cbr_old then
                set cbr_was_current to yes
            end
            set cbr_removed to ref_delete(cbr_repo, "refs/heads/" + cbr_old)
            if cbr_removed.ok is no then
                set cbr_undo to ref_delete(cbr_repo, "refs/heads/" + cbr_new)
                if cbr_undo.ok is no then
                    give back command_error("Cannot remove old branch: " + cbr_removed.message + "; rollback failed: " + cbr_undo.message)
                end
                give back command_error("Cannot remove old branch: " + cbr_removed.message)
            end
            if cbr_was_current is yes then
                set cbr_head_set to set_head(cbr_repo, "refs/heads/" + cbr_new)
                if cbr_head_set.ok is no then
                    set cbr_restore_ref to ref_set(cbr_repo, "refs/heads/" + cbr_old, cbr_found.id)
                    set cbr_undo to ref_delete(cbr_repo, "refs/heads/" + cbr_new)
                    if cbr_restore_ref.ok is no then
                        give back command_error("Cannot update HEAD for renamed branch: " + cbr_head_set.message + "; rollback failed: " + cbr_restore_ref.message)
                    end
                    if cbr_undo.ok is no then
                        give back command_error("Cannot update HEAD for renamed branch: " + cbr_head_set.message + "; rollback failed: " + cbr_undo.message)
                    end
                    give back command_error("Cannot update HEAD for renamed branch: " + cbr_head_set.message)
                end
            end
            give back command_success("Renamed branch " + cbr_old + " to " + cbr_new + ".", yes)
        end
        if length(cbr_args) - cbr_offset > 1 then
            give back command_error("branch accepts one name.")
        end
        set cbr_name to cbr_args[cbr_offset]
        if valid_branch_name(cbr_name) is no then
            give back command_error("Invalid branch name: " + cbr_name)
        end
        set cbr_existing to ref_get(cbr_repo, "refs/heads/" + cbr_name)
        if cbr_existing.ok is no then
            give back command_error(cbr_existing.message)
        end
        if cbr_existing.id is not nothing then
            give back command_error("Branch already exists: " + cbr_name)
        end
        set cbr_head to head_commit(cbr_repo)
        if cbr_head.ok is no then
            give back command_error(cbr_head.message)
        end
        if cbr_head.id is nothing then
            give back command_error("Cannot create a branch before the first commit.")
        end
        set cbr_head_obj to read_object(cbr_repo, cbr_head.id)
        if cbr_head_obj.ok is no then
            give back command_error(cbr_head_obj.message)
        end
        if cbr_head_obj.obj.type is not OBJECT_COMMIT then
            give back command_error("Cannot create a branch at a " + cbr_head_obj.obj.type + ": " + cbr_head.id)
        end
        set cbr_saved to ref_set(cbr_repo, "refs/heads/" + cbr_name, cbr_head.id)
        if cbr_saved.ok is no then
            give back command_error(cbr_saved.message)
        end
        give back command_success("Created branch " + cbr_name + " at " + short_id(cbr_head.id) + ".", yes)
    end

    to cli_rev_parse(crp_repo, crp_args)
        set crp_name to ""
        set crp_short to no
        set crp_verify to no
        set crp_abbrev to no
        for each crp_token in crp_args
            if crp_token is "--short" then
                set crp_short to yes
            else if crp_token is "--verify" then
                set crp_verify to yes
            else if crp_token is "--abbrev-ref" then
                set crp_abbrev to yes
            else if starts_with(crp_token, "-") then
                give back command_error("Unknown rev-parse option: " + crp_token)
            else if crp_name is "" then
                set crp_name to crp_token
            else
                give back command_error("rev-parse accepts one name.")
            end
        end
        if crp_name is "" then
            give back command_error("rev-parse needs a ref, HEAD or object id.")
        end
        set crp_resolved to resolve_ref(crp_repo, crp_name)
        if crp_resolved.ok is no then
            give back command_error(crp_resolved.message)
        end
        if crp_resolved.id is nothing then
            give back command_error("Ref has no commit: " + crp_name)
        end
        if crp_verify is yes then
            if not object_exists(crp_repo, crp_resolved.id) then
                give back command_error("Object not found: " + crp_resolved.id)
            end
        end
        if crp_abbrev is yes then
            set crp_branch_prefix to "refs/heads/"
            if starts_with(crp_resolved.name, crp_branch_prefix) then
                give back command_success(text.slice(crp_resolved.name, length(crp_branch_prefix), length(crp_resolved.name) - length(crp_branch_prefix)), no)
            end
            if crp_name is "HEAD" then
                set crp_head_target to head_ref(crp_repo)
                if starts_with(crp_head_target, crp_branch_prefix) then
                    give back command_success(text.slice(crp_head_target, length(crp_branch_prefix), length(crp_head_target) - length(crp_branch_prefix)), no)
                end
                give back command_success("HEAD", no)
            end
            give back command_success(crp_resolved.name, no)
        end
        if crp_short is yes then
            give back command_success(short_id(crp_resolved.id), no)
        end
        give back command_success(crp_resolved.id, no)
    end

    to cli_gc(cgc_repo, cgc_args)
        set cgc_dry_run to no
        for each cgc_token in cgc_args
            if cgc_token is "--dry-run" or cgc_token is "-n" then
                set cgc_dry_run to yes
            else
                give back command_error("Unknown gc option: " + cgc_token)
            end
        end
        set cgc_result to gc_repo(cgc_repo, cgc_dry_run)
        if cgc_result.ok is no then
            give back command_error(cgc_result.message)
        end
        if cgc_dry_run is yes then
            give back command_success("Would remove " + to_text(cgc_result.removed) + " object(s); kept " + to_text(cgc_result.after) + ".", no)
        end
        set cgc_changed to no
        if cgc_result.removed > 0 then
            set cgc_changed to yes
        end
        give back command_success("Removed " + to_text(cgc_result.removed) + " object(s); kept " + to_text(cgc_result.after) + ".", cgc_changed)
    end

    to cli_tag(ctg_repo, ctg_args)
        set ctg_list to no
        set ctg_delete to no
        set ctg_offset to 0
        if length(ctg_args) > 0 then
            if ctg_args[0] is "-l" or ctg_args[0] is "--list" then
                set ctg_list to yes
                set ctg_offset to 1
            else if ctg_args[0] is "-d" or ctg_args[0] is "--delete" then
                set ctg_delete to yes
                set ctg_offset to 1
            end
        end
        if ctg_list is yes or length(ctg_args) is 0 then
            if length(ctg_args) - ctg_offset > 0 then
                give back command_error("tag --list accepts no names.")
            end
            set ctg_refs to list_refs(ctg_repo)
            if ctg_refs.ok is no then
                give back command_error(ctg_refs.message)
            end
            set ctg_lines to []
            for each ctg_ref in ctg_refs.refs
                if starts_with(ctg_ref.name, "refs/tags/") then
                    set ctg_lines to push(ctg_lines, text.slice(ctg_ref.name, length("refs/tags/"), length(ctg_ref.name) - length("refs/tags/")))
                end
            end
            give back command_success(join(ctg_lines, "\n"), no)
        end
        if ctg_delete is yes then
            if length(ctg_args) - ctg_offset is not 1 then
                give back command_error("tag -d needs one tag name.")
            end
            set ctg_name to ctg_args[ctg_offset]
            if valid_branch_name(ctg_name) is no then
                give back command_error("Invalid tag name: " + ctg_name)
            end
            set ctg_removed to ref_delete(ctg_repo, "refs/tags/" + ctg_name)
            if ctg_removed.ok is no then
                give back command_error(ctg_removed.message)
            end
            if ctg_removed.found is no then
                give back command_error("Tag not found: " + ctg_name)
            end
            give back command_success("Deleted tag " + ctg_name + ".", yes)
        end
        if length(ctg_args) - ctg_offset < 1 or length(ctg_args) - ctg_offset > 2 then
            give back command_error("tag needs a name and an optional object id.")
        end
        set ctg_name to ctg_args[ctg_offset]
        if valid_branch_name(ctg_name) is no then
            give back command_error("Invalid tag name: " + ctg_name)
        end
        set ctg_existing to ref_get(ctg_repo, "refs/tags/" + ctg_name)
        if ctg_existing.ok is no then
            give back command_error(ctg_existing.message)
        end
        if ctg_existing.id is not nothing then
            give back command_error("Tag already exists: " + ctg_name)
        end
        set ctg_target to nothing
        if length(ctg_args) - ctg_offset is 2 then
            set ctg_resolved to resolve_ref(ctg_repo, ctg_args[ctg_offset + 1])
            if ctg_resolved.ok is no then
                give back command_error(ctg_resolved.message)
            end
            set ctg_target to ctg_resolved.id
        else
            set ctg_head to head_commit(ctg_repo)
            if ctg_head.ok is no then
                give back command_error(ctg_head.message)
            end
            set ctg_target to ctg_head.id
        end
        if ctg_target is nothing then
            give back command_error("Cannot tag before the first commit.")
        end
        set ctg_saved to ref_set(ctg_repo, "refs/tags/" + ctg_name, ctg_target)
        if ctg_saved.ok is no then
            give back command_error(ctg_saved.message)
        end
        give back command_success("Tagged " + ctg_name + " at " + short_id(ctg_target) + ".", yes)
    end

    // ---- command dispatch ---------------------------------------------------

    to run_command_ex(rcm_root, rcm_arguments, rcm_stale_age)
        if length(rcm_arguments) is 0 then
            give back command_error("No command. Try 'help'.")
        end
        set rcm_command to lowercase(rcm_arguments[0])
        set rcm_rest to skip(rcm_arguments, 1)
        if rcm_command is "help" or rcm_command is "--help" or rcm_command is "-h" then
            give back command_success(usage(0), no)
        end
        if rcm_command is "version" or rcm_command is "--version" or rcm_command is "-v" then
            give back command_success(version(), no)
        end
        if rcm_command is "init" then
            if length(rcm_rest) > 1 then
                give back command_error("init accepts at most one directory.")
            end
            set rcm_target to rcm_root
            if length(rcm_rest) > 0 then
                set rcm_target to rcm_rest[0]
            end
            set rcm_initialized to init(rcm_target)
            if rcm_initialized.ok is no then
                give back command_error(rcm_initialized.message)
            end
            if rcm_initialized.created is yes then
                give back command_success("Initialized app-git repository at " + rcm_target + ".", yes)
            end
            give back command_success("Repository already exists at " + rcm_target + ".", no)
        end
        set rcm_opened to open_repo(rcm_root)
        if rcm_opened.ok is no then
            give back command_error(rcm_opened.message)
        end
        set rcm_repo to rcm_opened.repo
        set rcm_mutating to no
        if rcm_command is "hash-object" then
            if contains(rcm_rest, "-w") then
                set rcm_mutating to yes
            end
        end
        if rcm_command is "write-tree" or rcm_command is "commit-tree" or rcm_command is "commit" or rcm_command is "checkout" or rcm_command is "branch" then
            if rcm_command is "branch" then
                if length(rcm_rest) > 0 then
                    if rcm_rest[0] is not "-l" and rcm_rest[0] is not "--list" and rcm_rest[0] is not "--show-current" and rcm_rest[0] is not "--current" then
                        set rcm_mutating to yes
                    end
                end
            else
                set rcm_mutating to yes
            end
        end
        if rcm_command is "add" or rcm_command is "rm" or rcm_command is "reset" or rcm_command is "restore" then
            set rcm_mutating to yes
        end
        if rcm_command is "repair" or rcm_command is "recover" then
            set rcm_mutating to yes
        end
        if (rcm_command is "fsck" or rcm_command is "verify") and contains(rcm_rest, "--repair") then
            set rcm_mutating to yes
        end
        if rcm_command is "gc" then
            if contains(rcm_rest, "--dry-run") is no and contains(rcm_rest, "-n") is no then
                set rcm_mutating to yes
            end
        end
        if rcm_command is "tag" then
            if length(rcm_rest) > 0 then
                if rcm_rest[0] is not "-l" and rcm_rest[0] is not "--list" then
                    set rcm_mutating to yes
                end
            end
        end
        if rcm_command is "unlock" then
            set rcm_mutating to no
        end
        set rcm_lock_token to ""
        if rcm_mutating is yes then
            set rcm_lock to acquire_lock_aged(rcm_repo, rcm_stale_age)
            if rcm_lock.ok is no then
                give back command_error(rcm_lock.message)
            end
            set rcm_lock_token to rcm_lock.token
            set rcm_repo.write_token to rcm_lock.token
        end
        set rcm_result to nothing
        if rcm_command is "hash-object" then
            set rcm_result to cli_hash_object(rcm_repo, rcm_rest)
        else if rcm_command is "cat-file" or rcm_command is "show" then
            set rcm_result to cli_cat_file(rcm_repo, rcm_rest)
        else if rcm_command is "write-tree" then
            set rcm_result to cli_write_tree(rcm_repo, rcm_rest)
        else if rcm_command is "ls-tree" then
            set rcm_result to cli_ls_tree(rcm_repo, rcm_rest)
        else if rcm_command is "ls-files" or rcm_command is "index" then
            set rcm_result to cli_ls_files(rcm_repo, rcm_rest)
        else if rcm_command is "add" then
            set rcm_result to cli_add(rcm_repo, rcm_rest)
        else if rcm_command is "rm" then
            set rcm_result to cli_rm(rcm_repo, rcm_rest)
        else if rcm_command is "reset" then
            set rcm_result to cli_reset(rcm_repo, rcm_rest)
        else if rcm_command is "commit-tree" then
            set rcm_result to cli_commit_tree(rcm_repo, rcm_rest)
        else if rcm_command is "commit" then
            set rcm_result to cli_commit(rcm_repo, rcm_rest)
        else if rcm_command is "log" then
            set rcm_result to cli_log(rcm_repo, rcm_rest)
        else if rcm_command is "rev-list" or rcm_command is "revlist" then
            set rcm_result to cli_rev_list(rcm_repo, rcm_rest)
        else if rcm_command is "diff" then
            set rcm_result to cli_diff(rcm_repo, rcm_rest)
        else if rcm_command is "checkout" then
            set rcm_result to cli_checkout(rcm_repo, rcm_rest)
        else if rcm_command is "status" then
            set rcm_result to cli_status(rcm_repo, rcm_rest)
        else if rcm_command is "stats" or rcm_command is "count-objects" then
            set rcm_result to cli_stats(rcm_repo, rcm_rest)
        else if rcm_command is "bundle" or rcm_command is "export" then
            set rcm_result to cli_bundle(rcm_repo, rcm_rest)
        else if rcm_command is "restore" then
            set rcm_result to cli_restore(rcm_repo, rcm_rest)
        else if rcm_command is "fsck" or rcm_command is "verify" then
            set rcm_result to cli_verify(rcm_repo, rcm_rest)
        else if rcm_command is "repair" or rcm_command is "recover" then
            set rcm_result to cli_repair(rcm_repo, rcm_rest)
        else if rcm_command is "gc" or rcm_command is "prune" then
            set rcm_result to cli_gc(rcm_repo, rcm_rest)
        else if rcm_command is "lock" or rcm_command is "lock-info" or rcm_command is "lock_info" then
            set rcm_result to cli_lock(rcm_repo, rcm_rest)
        else if rcm_command is "unlock" then
            if length(rcm_rest) > 0 then
                set rcm_result to command_error("unlock accepts no arguments.")
            else if files.exists(rcm_repo.lock_path) then
                set rcm_lock_status to lock_status(rcm_repo, LOCK_STALE_AGE)
                set rcm_owned_lock to no
                if rcm_lock_status.valid is yes and not is_blank_text(rcm_lock_status.token) then
                    set rcm_owned_lock to yes
                end
                if rcm_owned_lock is yes and rcm_lock_status.alive is yes and rcm_lock_status.stale is no then
                    set rcm_result to command_error("Refusing to remove an active lock owned by pid " + to_text(rcm_lock_status.pid) + ".")
                else
                    set rcm_unlocked to remove_if_exists(rcm_repo.lock_path)
                    if rcm_unlocked is yes then
                        set rcm_result to command_success("Removed lock.", yes)
                    else
                        set rcm_result to command_error("Cannot remove lock: " + rcm_repo.lock_path)
                    end
                end
            else
                set rcm_result to command_success("No lock present.", no)
            end
        else if rcm_command is "refs" or rcm_command is "show-ref" then
            set rcm_result to cli_refs(rcm_repo, rcm_rest)
        else if rcm_command is "branch" then
            set rcm_result to cli_branch(rcm_repo, rcm_rest)
        else if rcm_command is "tag" then
            set rcm_result to cli_tag(rcm_repo, rcm_rest)
        else if rcm_command is "rev-parse" then
            set rcm_result to cli_rev_parse(rcm_repo, rcm_rest)
        else
            set rcm_result to command_error("Unknown command '" + rcm_command + "'. Try 'help'.")
        end
        if rcm_mutating is yes then
            set rcm_released to release_lock_owned(rcm_repo, rcm_lock_token)
            if rcm_released.ok is no then
                if rcm_result is nothing then
                    set rcm_result to command_error("Cannot release repository lock: " + rcm_released.message)
                else if rcm_result.ok is yes then
                    set rcm_result to command_error("Command completed but the repository lock could not be released: " + rcm_released.message)
                else
                    set rcm_result.message to rcm_result.message + " (also: lock release failed: " + rcm_released.message + ")"
                end
            end
        end
        give back rcm_result
    end

    to run_command(rcm_root, rcm_arguments)
        give back run_command_ex(rcm_root, rcm_arguments, 0)
    end

    to main(mna_arguments)
        set mna_root to "."
        set mna_stale_age to 0
        set mna_index to 0
        set mna_more to yes
        while mna_index < length(mna_arguments) and mna_more is yes
            set mna_token to mna_arguments[mna_index]
            if mna_token is "--repo" or mna_token is "-C" then
                if mna_index + 1 >= length(mna_arguments) then
                    console.error("Error: " + mna_token + " needs a directory.")
                    give back nothing
                end
                set mna_root to mna_arguments[mna_index + 1]
                set mna_index to mna_index + 2
            else if starts_with(mna_token, "--repo=") then
                set mna_root to text.slice(mna_token, length("--repo="), length(mna_token) - length("--repo="))
                set mna_index to mna_index + 1
            else if mna_token is "--stale-lock-age" then
                if mna_index + 1 >= length(mna_arguments) then
                    console.error("Error: --stale-lock-age needs a number.")
                    give back nothing
                end
                set mna_parsed to number_or_nothing(mna_arguments[mna_index + 1])
                if mna_parsed is nothing then
                    console.error("Error: --stale-lock-age must be a non-negative whole number.")
                    give back nothing
                end
                if mna_parsed < 0 then
                    console.error("Error: --stale-lock-age must be a non-negative whole number.")
                    give back nothing
                end
                if floor(mna_parsed) is not mna_parsed then
                    console.error("Error: --stale-lock-age must be a non-negative whole number.")
                    give back nothing
                end
                set mna_stale_age to floor(mna_parsed)
                set mna_index to mna_index + 2
            else if starts_with(mna_token, "--stale-lock-age=") then
                set mna_parsed to number_or_nothing(text.slice(mna_token, length("--stale-lock-age="), length(mna_token) - length("--stale-lock-age=")))
                if mna_parsed is nothing then
                    console.error("Error: --stale-lock-age must be a non-negative whole number.")
                    give back nothing
                end
                if mna_parsed < 0 then
                    console.error("Error: --stale-lock-age must be a non-negative whole number.")
                    give back nothing
                end
                if floor(mna_parsed) is not mna_parsed then
                    console.error("Error: --stale-lock-age must be a non-negative whole number.")
                    give back nothing
                end
                set mna_stale_age to floor(mna_parsed)
                set mna_index to mna_index + 1
            else
                set mna_more to no
            end
        end
        set mna_args to skip(mna_arguments, mna_index)
        set mna_result to run_command_ex(mna_root, mna_args, mna_stale_age)
        if mna_result.ok is yes then
            if mna_result.output is not "" then
                say mna_result.output
            end
        else
            console.error("Error: " + mna_result.message)
        end
    end

    export all
end
