// app-zoxide core: a frecency-ranked directory jumper. It stores directory
// visits in a checksummed database, ranks matches by frequency and recency,
// resolves partial queries, provides a line-oriented interactive picker, and
// generates bash/zsh/fish hooks. Legacy zoxide "path|rank|timestamp" files are
// migrated automatically; corrupt files are quarantined and rebuilt.
module AppZoxide
    constant APP_NAME to "app-zoxide"
    constant APP_VERSION to "0.1.0"
    constant DB_FORMAT to "app-zoxide-db"
    constant DB_VERSION to 1
    constant DEFAULT_DB to ".zoxide.db"
    constant BACKUP_SUFFIX to ".bak"
    constant CORRUPT_SUFFIX to ".corrupt."
    constant MAX_DB_BYTES to 16777216
    constant MAX_ENTRIES to 100000
    constant MAX_RANK to 1000000000000
    constant MAX_SEARCH_RESULTS to 100000
    constant HOUR_SECONDS to 3600
    constant DEFAULT_SCORE_INCREMENT to 1
    constant DEFAULT_HOOK_COMMAND to "zoxide"
    constant LEGACY_SEPARATOR to "|"
    constant DOLLAR_MARKER to "@@ZXDOLLAR@@"
    constant SHELL_BASH to "bash"
    constant SHELL_ZSH to "zsh"
    constant SHELL_FISH to "fish"

    // ---- Small record and text helpers -----------------------------------
    to zx_record_or(zx_ro_value)
        if is_record(zx_ro_value) then
            give back zx_ro_value
        end
        give back {}
    end
    to zx_get(zx_g_value, zx_g_name, zx_g_fallback)
        if not is_record(zx_g_value) then
            give back zx_g_fallback
        end
        for each zx_g_key in keys(zx_g_value)
            if zx_g_key is zx_g_name then
                set zx_g_found to collections.field(zx_g_value, zx_g_key)
                if zx_g_found is not nothing then
                    give back zx_g_found
                end
                give back zx_g_fallback
            end
        end
        give back zx_g_fallback
    end
    to zx_list_or(zx_lo_value)
        if is_list(zx_lo_value) then
            give back zx_lo_value
        end
        give back []
    end
    to zx_text_or(zx_to_value, zx_to_fallback)
        if is_text(zx_to_value) then
            give back zx_to_value
        end
        if is_number(zx_to_value) then
            give back to_text(zx_to_value)
        end
        give back zx_to_fallback
    end
    to zx_number_or(zx_no_value, zx_no_fallback)
        if is_number(zx_no_value) then
            give back zx_no_value
        end
        if is_text(zx_no_value) then
            set zx_no_clean to text.trim(zx_no_value)
            if zx_no_clean is not "" then
                set zx_no_parsed to nothing
                try
                    set zx_no_parsed to to_number(zx_no_clean)
                catch error
                    give back zx_no_fallback
                end
                if is_number(zx_no_parsed) then
                    give back zx_no_parsed
                end
            end
        end
        give back zx_no_fallback
    end
    to zx_int_or(zx_io_value, zx_io_fallback)
        set zx_io_parsed to zx_number_or(zx_io_value, zx_io_fallback)
        give back floor(zx_io_parsed)
    end
    to zx_non_negative(zx_nn_value)
        set zx_nn_parsed to zx_int_or(zx_nn_value, 0)
        if zx_nn_parsed < 0 then
            give back 0
        end
        give back zx_nn_parsed
    end
    to zx_max_num(zx_mx_left, zx_mx_right)
        if zx_mx_left > zx_mx_right then
            give back zx_mx_left
        end
        give back zx_mx_right
    end
    to zx_byte_length(zx_bl_value)
        if not is_text(zx_bl_value) then
            set zx_bl_value to to_text(zx_bl_value)
        end
        give back length(bytes.from_text(zx_bl_value))
    end
    to zx_split_lines(zx_sl_value)
        if not is_text(zx_sl_value) then
            give back []
        end
        if zx_sl_value is "" then
            give back []
        end
        give back text.split(zx_sl_value, "\n")
    end
    to zx_char_at(zx_ca_value, zx_ca_index)
        if zx_ca_index < 0 or zx_ca_index >= length(zx_ca_value) then
            give back ""
        end
        give back text.slice(zx_ca_value, zx_ca_index, 1)
    end
    to zx_unique_token()
        give back to_text(floor(time.now().seconds)) + "-" + uuid.generate()
    end
    to zx_sensitive_path(zx_sp_value)
        if not is_text(zx_sp_value) then
            give back yes
        end
        set zx_sp_clean to text.trim(zx_sp_value)
        if zx_sp_clean is "" then
            give back yes
        end
        for each zx_sp_prefix in ["/dev/", "/proc/", "/sys/"]
            if text.starts_with(zx_sp_clean, zx_sp_prefix) then
                give back yes
            end
        end
        give back no
    end

    // ---- Paths, exclusions and shell quoting -----------------------------
    to zx_normalize_path(zx_np_value, zx_np_options)
        set zx_np_opts to zx_record_or(zx_np_options)
        set zx_np_clean to text.trim(zx_text_or(zx_np_value, ""))
        if zx_np_clean is "" then
            give back ""
        end
        set zx_np_clean to text.replace(zx_np_clean, "\\", "/")
        set zx_np_clean to to_text(path.normalize(zx_np_clean))
        if zx_np_clean is "" then
            give back ""
        end
        if zx_get(zx_np_opts, "resolve", no) is yes then
            set zx_np_clean to to_text(path.resolve(zx_np_clean))
        end
        give back zx_np_clean
    end
    to zx_option_db_path(zx_od_options)
        set zx_od_opts to zx_record_or(zx_od_options)
        for each zx_od_name in ["db_path", "database", "db", "path"]
            set zx_od_value to zx_get(zx_od_opts, zx_od_name, nothing)
            if zx_od_value is not nothing and is_text(zx_od_value) then
                if text.trim(zx_od_value) is not "" then
                    give back text.trim(zx_od_value)
                end
            end
        end
        give back DEFAULT_DB
    end
    to zx_glob_match(zx_gm_value, zx_gm_pattern)
        set zx_gm_v to to_text(zx_gm_value)
        set zx_gm_p to to_text(zx_gm_pattern)
        set zx_gm_vi to 0
        set zx_gm_pi to 0
        set zx_gm_star to -1
        set zx_gm_match to 0
        while zx_gm_vi < length(zx_gm_v)
            set zx_gm_hit to no
            if zx_gm_pi < length(zx_gm_p) then
                set zx_gm_pc to zx_char_at(zx_gm_p, zx_gm_pi)
                if zx_gm_pc is "*" then
                    set zx_gm_star to zx_gm_pi
                    set zx_gm_match to zx_gm_vi
                    set zx_gm_pi to zx_gm_pi + 1
                    set zx_gm_hit to yes
                else if zx_gm_pc is "?" or zx_gm_pc is zx_char_at(zx_gm_v, zx_gm_vi) then
                    set zx_gm_vi to zx_gm_vi + 1
                    set zx_gm_pi to zx_gm_pi + 1
                    set zx_gm_hit to yes
                end
            end
            if zx_gm_hit is no then
                if zx_gm_star >= 0 then
                    set zx_gm_match to zx_gm_match + 1
                    set zx_gm_vi to zx_gm_match
                    set zx_gm_pi to zx_gm_star + 1
                else
                    give back no
                end
            end
        end
        while zx_gm_pi < length(zx_gm_p) and zx_char_at(zx_gm_p, zx_gm_pi) is "*"
            set zx_gm_pi to zx_gm_pi + 1
        end
        give back zx_gm_pi is length(zx_gm_p)
    end
    to zx_excluded(zx_ex_path, zx_ex_patterns)
        set zx_ex_clean to zx_text_or(zx_ex_path, "")
        if zx_ex_clean is "" then
            give back no
        end
        if not is_list(zx_ex_patterns) then
            give back no
        end
        for each zx_ex_raw in zx_ex_patterns
            set zx_ex_pat to text.trim(zx_text_or(zx_ex_raw, ""))
            if zx_ex_pat is not "" then
                if text.contains(zx_ex_clean, zx_ex_pat) then
                    give back yes
                end
                if zx_glob_match(zx_ex_clean, zx_ex_pat) then
                    give back yes
                end
                set zx_ex_regex to no
                try
                    if regex.is_match(zx_ex_clean, zx_ex_pat) then
                        set zx_ex_regex to yes
                    end
                catch error
                    set zx_ex_regex to no
                end
                if zx_ex_regex is yes then
                    give back yes
                end
            end
        end
        give back no
    end
    to zx_shell_quote(zx_sq_value, zx_sq_shell)
        set zx_sq_v to zx_text_or(zx_sq_value, "")
        if zx_sq_shell is SHELL_FISH then
            set zx_sq_v to text.replace(zx_sq_v, "\\", "\\\\")
            set zx_sq_v to text.replace(zx_sq_v, "'", "\\'")
        else
            set zx_sq_v to text.replace(zx_sq_v, "'", "'\\''")
        end
        give back "'" + zx_sq_v + "'"
    end

    // ---- Frecency entries and database normalization ---------------------
    to zx_normalize_entry(zx_ne_value)
        if not is_record(zx_ne_value) then
            give back nothing
        end
        set zx_ne_path to zx_get(zx_ne_value, "path", nothing)
        if zx_ne_path is nothing then
            give back nothing
        end
        set zx_ne_p to text.trim(zx_text_or(zx_ne_path, ""))
        if zx_ne_p is "" then
            give back nothing
        end
        set zx_ne_rank to zx_non_negative(zx_get(zx_ne_value, "rank", 0))
        if zx_ne_rank > MAX_RANK then
            set zx_ne_rank to MAX_RANK
        end
        set zx_ne_last to zx_get(zx_ne_value, "last_accessed", nothing)
        if zx_ne_last is nothing then
            set zx_ne_last to zx_get(zx_ne_value, "timestamp", 0)
        end
        set zx_ne_last to zx_non_negative(zx_ne_last)
        give back {path: zx_ne_p, rank: zx_ne_rank, last_accessed: zx_ne_last}
    end
    to zx_find_entry(zx_fe_entries, zx_fe_path)
        if not is_list(zx_fe_entries) then
            give back nothing
        end
        for each zx_fe_entry in zx_fe_entries
            if is_record(zx_fe_entry) then
                if zx_get(zx_fe_entry, "path", "") is zx_fe_path then
                    give back zx_fe_entry
                end
            end
        end
        give back nothing
    end
    to zx_replace_entry(zx_re_entries, zx_re_entry)
        set zx_re_out to []
        set zx_re_path to zx_get(zx_re_entry, "path", "")
        for each zx_re_current in zx_re_entries
            if zx_get(zx_re_current, "path", "") is zx_re_path then
                set zx_re_out to push(zx_re_out, zx_re_entry)
            else
                set zx_re_out to push(zx_re_out, zx_re_current)
            end
        end
        give back zx_re_out
    end
    to zx_remove_entry(zx_rm_entries, zx_rm_path)
        set zx_rm_out to []
        for each zx_rm_current in zx_rm_entries
            if zx_get(zx_rm_current, "path", "") is not zx_rm_path then
                set zx_rm_out to push(zx_rm_out, zx_rm_current)
            end
        end
        give back zx_rm_out
    end
    to zx_merge_entry(zx_me_left, zx_me_right, zx_me_mode)
        set zx_me_rank to zx_me_left.rank
        if zx_me_mode is "sum" then
            set zx_me_rank to zx_me_left.rank + zx_me_right.rank
        else
            set zx_me_rank to zx_max_num(zx_me_left.rank, zx_me_right.rank)
        end
        if zx_me_rank > MAX_RANK then
            set zx_me_rank to MAX_RANK
        end
        give back {path: zx_me_left.path, rank: zx_me_rank, last_accessed: zx_max_num(zx_me_left.last_accessed, zx_me_right.last_accessed)}
    end
    to zx_upsert_entry(zx_ue_entries, zx_ue_entry, zx_ue_mode)
        set zx_ue_out to []
        set zx_ue_found to no
        for each zx_ue_current in zx_ue_entries
            if zx_get(zx_ue_current, "path", "") is zx_ue_entry.path then
                set zx_ue_out to push(zx_ue_out, zx_merge_entry(zx_ue_current, zx_ue_entry, zx_ue_mode))
                set zx_ue_found to yes
            else
                set zx_ue_out to push(zx_ue_out, zx_ue_current)
            end
        end
        if zx_ue_found is no then
            set zx_ue_out to push(zx_ue_out, zx_ue_entry)
        end
        give back zx_ue_out
    end
    to zx_normalize_db(zx_nd_value, zx_nd_fallback_now)
        set zx_nd_raw to []
        if is_record(zx_nd_value) then
            set zx_nd_raw to zx_list_or(zx_get(zx_nd_value, "entries", []))
        else if is_list(zx_nd_value) then
            set zx_nd_raw to zx_nd_value
        end
        set zx_nd_entries to []
        for each zx_nd_item in zx_nd_raw
            set zx_nd_entry to zx_normalize_entry(zx_nd_item)
            if zx_nd_entry is not nothing then
                set zx_nd_entries to zx_upsert_entry(zx_nd_entries, zx_nd_entry, "sum")
            end
        end
        if length(zx_nd_entries) > MAX_ENTRIES then
            set zx_nd_trimmed to []
            set zx_nd_i to 0
            while zx_nd_i < MAX_ENTRIES
                set zx_nd_trimmed to push(zx_nd_trimmed, zx_nd_entries[zx_nd_i])
                set zx_nd_i to zx_nd_i + 1
            end
            set zx_nd_entries to zx_nd_trimmed
        end
        set zx_nd_entries to sort(zx_nd_entries, "path")
        set zx_nd_updated to zx_int_or(zx_nd_fallback_now, 0)
        for each zx_nd_entry in zx_nd_entries
            if zx_nd_entry.last_accessed > zx_nd_updated then
                set zx_nd_updated to zx_nd_entry.last_accessed
            end
        end
        give back {format: DB_FORMAT, version: DB_VERSION, updated: zx_nd_updated, entries: zx_nd_entries}
    end
    to zx_empty_db(zx_ed_now)
        give back {format: DB_FORMAT, version: DB_VERSION, updated: zx_int_or(zx_ed_now, 0), entries: []}
    end

    // ---- Frecency scoring, matching and ranking --------------------------
    to zx_frecency(zx_fr_entry, zx_fr_now)
        if not is_record(zx_fr_entry) then
            give back 0
        end
        set zx_fr_rank to zx_non_negative(zx_get(zx_fr_entry, "rank", 0))
        if zx_fr_rank is 0 then
            give back 0
        end
        set zx_fr_last to zx_non_negative(zx_get(zx_fr_entry, "last_accessed", 0))
        set zx_fr_age to zx_int_or(zx_fr_now, 0) - zx_fr_last
        if zx_fr_age < 0 then
            set zx_fr_age to 0
        end
        if zx_fr_age < HOUR_SECONDS then
            give back zx_fr_rank
        end
        give back zx_fr_rank / (zx_fr_age / HOUR_SECONDS)
    end
    to zx_before_entry(zx_be_left, zx_be_right, zx_be_now)
        set zx_be_lscore to zx_frecency(zx_be_left, zx_be_now)
        set zx_be_rscore to zx_frecency(zx_be_right, zx_be_now)
        if zx_be_lscore > zx_be_rscore then
            give back yes
        end
        if zx_be_lscore < zx_be_rscore then
            give back no
        end
        if zx_be_left.last_accessed > zx_be_right.last_accessed then
            give back yes
        end
        if zx_be_left.last_accessed < zx_be_right.last_accessed then
            give back no
        end
        if zx_be_left.rank > zx_be_right.rank then
            give back yes
        end
        give back no
    end
    to zx_sort_entries(zx_se_entries, zx_se_now)
        set zx_se_base to sort(zx_se_entries, "path")
        set zx_se_out to []
        for each zx_se_entry in zx_se_base
            set zx_se_next to []
            set zx_se_placed to no
            for each zx_se_current in zx_se_out
                if zx_se_placed is no and zx_before_entry(zx_se_entry, zx_se_current, zx_se_now) is yes then
                    set zx_se_next to push(zx_se_next, zx_se_entry)
                    set zx_se_placed to yes
                end
                set zx_se_next to push(zx_se_next, zx_se_current)
            end
            if zx_se_placed is no then
                set zx_se_next to push(zx_se_next, zx_se_entry)
            end
            set zx_se_out to zx_se_next
        end
        give back zx_se_out
    end
    to zx_query_words(zx_qw_query)
        set zx_qw_text to ""
        if is_list(zx_qw_query) then
            set zx_qw_text to text.join(zx_qw_query, " ")
        else
            set zx_qw_text to zx_text_or(zx_qw_query, "")
        end
        set zx_qw_text to text.trim(zx_qw_text)
        if zx_qw_text is "" then
            give back []
        end
        set zx_qw_out to []
        for each zx_qw_part in text.split(zx_qw_text, " ")
            set zx_qw_word to text.trim(zx_qw_part)
            if zx_qw_word is not "" then
                set zx_qw_out to push(zx_qw_out, text.lowercase(zx_qw_word))
            end
        end
        give back zx_qw_out
    end
    to zx_matches_path(zx_mp_path, zx_mp_words)
        set zx_mp_hay to text.lowercase(zx_mp_path)
        for each zx_mp_word in zx_mp_words
            if text.contains(zx_mp_hay, zx_mp_word) is no then
                give back no
            end
        end
        give back yes
    end
    to zx_query_entries(zx_qe_db, zx_qe_query, zx_qe_now, zx_qe_options)
        set zx_qe_opts to zx_record_or(zx_qe_options)
        set zx_qe_patterns to zx_list_or(zx_get(zx_qe_opts, "exclusions", []))
        set zx_qe_include to zx_get(zx_qe_opts, "include_excluded", no)
        set zx_qe_words to zx_query_words(zx_qe_query)
        set zx_qe_entries to []
        for each zx_qe_entry in zx_qe_db.entries
            set zx_qe_ok to yes
            if zx_qe_include is no and zx_excluded(zx_qe_entry.path, zx_qe_patterns) is yes then
                set zx_qe_ok to no
            end
            if zx_qe_ok is yes and zx_matches_path(zx_qe_entry.path, zx_qe_words) is yes then
                set zx_qe_entries to push(zx_qe_entries, zx_qe_entry)
            end
        end
        set zx_qe_sorted to zx_sort_entries(zx_qe_entries, zx_qe_now)
        set zx_qe_out to []
        for each zx_qe_ranked in zx_qe_sorted
            set zx_qe_out to push(zx_qe_out, {path: zx_qe_ranked.path, rank: zx_qe_ranked.rank, last_accessed: zx_qe_ranked.last_accessed, score: zx_frecency(zx_qe_ranked, zx_qe_now)})
        end
        set zx_qe_limit to zx_int_or(zx_get(zx_qe_opts, "limit", 0), 0)
        if zx_qe_limit > 0 and length(zx_qe_out) > zx_qe_limit then
            set zx_qe_limited to []
            set zx_qe_i to 0
            while zx_qe_i < zx_qe_limit
                set zx_qe_limited to push(zx_qe_limited, zx_qe_out[zx_qe_i])
                set zx_qe_i to zx_qe_i + 1
            end
            set zx_qe_out to zx_qe_limited
        end
        give back zx_qe_out
    end
    to zx_resolve_query(zx_rq_db, zx_rq_query, zx_rq_now, zx_rq_options)
        set zx_rq_matches to zx_query_entries(zx_rq_db, zx_rq_query, zx_rq_now, zx_rq_options)
        if length(zx_rq_matches) is 0 then
            give back nothing
        end
        give back zx_rq_matches[0].path
    end

    // ---- Database parsing, formatting, loading, saving -------------------
    to zx_payload_to_db(zx_pd_payload, zx_pd_now)
        if is_record(zx_pd_payload) then
            if zx_get(zx_pd_payload, "format", "") is not "" then
                if zx_get(zx_pd_payload, "format", "") is not DB_FORMAT then
                    give back nothing
                end
            end
            give back zx_normalize_db(zx_pd_payload, zx_pd_now)
        end
        if is_list(zx_pd_payload) then
            give back zx_normalize_db(zx_pd_payload, zx_pd_now)
        end
        give back nothing
    end
    to zx_parse_legacy_db(zx_pl_text, zx_pl_now)
        set zx_pl_entries to []
        set zx_pl_invalid to 0
        set zx_pl_total to 0
        for each zx_pl_raw in zx_split_lines(zx_pl_text)
            set zx_pl_line to text.trim(zx_pl_raw)
            if zx_pl_line is not "" then
                if text.starts_with(zx_pl_line, "#") is no then
                    set zx_pl_total to zx_pl_total + 1
                    set zx_pl_parts to text.split(zx_pl_line, LEGACY_SEPARATOR)
                    if length(zx_pl_parts) < 3 then
                        set zx_pl_invalid to zx_pl_invalid + 1
                    else
                        set zx_pl_rank_text to zx_pl_parts[length(zx_pl_parts) - 2]
                        set zx_pl_last_text to zx_pl_parts[length(zx_pl_parts) - 1]
                        set zx_pl_path_parts to []
                        set zx_pl_i to 0
                        while zx_pl_i < length(zx_pl_parts) - 2
                            set zx_pl_path_parts to push(zx_pl_path_parts, zx_pl_parts[zx_pl_i])
                            set zx_pl_i to zx_pl_i + 1
                        end
                        set zx_pl_path to text.join(zx_pl_path_parts, LEGACY_SEPARATOR)
                        set zx_pl_rank_n to zx_number_or(zx_pl_rank_text, nothing)
                        set zx_pl_last_n to zx_number_or(zx_pl_last_text, nothing)
                        if zx_pl_path is "" or zx_pl_rank_n is nothing or zx_pl_last_n is nothing then
                            set zx_pl_invalid to zx_pl_invalid + 1
                        else
                            set zx_pl_entry to zx_normalize_entry({path: zx_pl_path, rank: zx_pl_rank_n, last_accessed: zx_pl_last_n})
                            if zx_pl_entry is nothing then
                                set zx_pl_invalid to zx_pl_invalid + 1
                            else
                                set zx_pl_entries to zx_upsert_entry(zx_pl_entries, zx_pl_entry, "sum")
                            end
                        end
                    end
                end
            end
        end
        if zx_pl_total > 0 and length(zx_pl_entries) is 0 and zx_pl_invalid > 0 then
            give back {ok: no, corrupt: yes, legacy: yes, db: nothing, invalid_lines: zx_pl_invalid, message: "legacy database has no valid entries"}
        end
        give back {ok: yes, corrupt: no, legacy: yes, db: zx_normalize_db(zx_pl_entries, zx_pl_now), invalid_lines: zx_pl_invalid, message: ""}
    end
    to zx_parse_database(zx_pdb_text, zx_pdb_now)
        if not is_text(zx_pdb_text) then
            give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database is not text"}
        end
        set zx_pdb_clean to text.trim(zx_pdb_text)
        if zx_pdb_clean is "" then
            give back {ok: yes, corrupt: no, legacy: no, db: zx_empty_db(zx_pdb_now), invalid_lines: 0, message: ""}
        end
        set zx_pdb_lines to zx_split_lines(zx_pdb_text)
        set zx_pdb_header to text.trim(zx_pdb_lines[0])
        if text.starts_with(zx_pdb_header, DB_FORMAT) then
            if regex.is_match(zx_pdb_header, "^app-zoxide-db [0-9]+ [0-9a-f]+$") is no then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database header is malformed"}
            end
            set zx_pdb_nl to text.index_of(zx_pdb_text, "\n")
            if zx_pdb_nl is nothing then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database body is missing"}
            end
            set zx_pdb_body to text.trim(text.slice(zx_pdb_text, zx_pdb_nl + 1, length(zx_pdb_text) - zx_pdb_nl - 1))
            set zx_pdb_rest to text.slice(zx_pdb_header, length(DB_FORMAT) + 1, length(zx_pdb_header) - length(DB_FORMAT) - 1)
            set zx_pdb_gap to text.index_of(zx_pdb_rest, " ")
            set zx_pdb_version to text.slice(zx_pdb_rest, 0, zx_pdb_gap)
            set zx_pdb_checksum to text.slice(zx_pdb_rest, zx_pdb_gap + 1, length(zx_pdb_rest) - zx_pdb_gap - 1)
            set zx_pdb_payload to nothing
            try
                set zx_pdb_payload to json.parse(zx_pdb_body)
            catch error
                set zx_pdb_payload to nothing
            end
            set zx_pdb_db to nothing
            if zx_pdb_payload is not nothing then
                set zx_pdb_db to zx_payload_to_db(zx_pdb_payload, zx_pdb_now)
            end
            if hash.sha256(zx_pdb_body) is not zx_pdb_checksum then
                give back {ok: no, corrupt: yes, legacy: no, db: zx_pdb_db, invalid_lines: 0, message: "database checksum does not match"}
            end
            if zx_pdb_db is nothing then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database payload is invalid"}
            end
            if zx_pdb_version is not to_text(DB_VERSION) then
                set zx_pdb_db to zx_normalize_db(zx_pdb_db, zx_pdb_now)
            end
            give back {ok: yes, corrupt: no, legacy: no, db: zx_pdb_db, invalid_lines: 0, message: ""}
        end
        if text.starts_with(zx_pdb_clean, "{") or text.starts_with(zx_pdb_clean, "[") then
            set zx_pdb_payload to nothing
            try
                set zx_pdb_payload to json.parse(zx_pdb_clean)
            catch error
                set zx_pdb_payload to nothing
            end
            if zx_pdb_payload is not nothing then
                set zx_pdb_db to zx_payload_to_db(zx_pdb_payload, zx_pdb_now)
                if zx_pdb_db is not nothing then
                    give back {ok: yes, corrupt: no, legacy: yes, db: zx_pdb_db, invalid_lines: 0, message: ""}
                end
            end
            give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database JSON is invalid"}
        end
        give back zx_parse_legacy_db(zx_pdb_text, zx_pdb_now)
    end
    to zx_format_database(zx_fd_db)
        set zx_fd_norm to zx_normalize_db(zx_fd_db, 0)
        set zx_fd_body to json.stringify({format: DB_FORMAT, version: DB_VERSION, updated: zx_fd_norm.updated, entries: zx_fd_norm.entries})
        set zx_fd_checksum to hash.sha256(zx_fd_body)
        give back DB_FORMAT + " " + to_text(DB_VERSION) + " " + zx_fd_checksum + "\n" + zx_fd_body + "\n"
    end
    to zx_format_legacy_database(zx_fl_db)
        set zx_fl_norm to zx_normalize_db(zx_fl_db, 0)
        set zx_fl_lines to []
        for each zx_fl_entry in zx_fl_norm.entries
            set zx_fl_lines to push(zx_fl_lines, zx_fl_entry.path + LEGACY_SEPARATOR + to_text(zx_fl_entry.rank) + LEGACY_SEPARATOR + to_text(zx_fl_entry.last_accessed))
        end
        give back text.join(zx_fl_lines, "\n")
    end
    to zx_load_database(zx_ld_path)
        if not is_text(zx_ld_path) or text.trim(zx_ld_path) is "" then
            give back {ok: no, missing: no, corrupt: no, legacy: no, db: nothing, path: "", raw: "", message: "database path must be text"}
        end
        set zx_ld_path to text.trim(zx_ld_path)
        if zx_sensitive_path(zx_ld_path) then
            give back {ok: no, missing: no, corrupt: no, legacy: no, db: nothing, path: zx_ld_path, raw: "", message: "database path cannot be a device or virtual file"}
        end
        if files.exists(zx_ld_path) is no then
            give back {ok: no, missing: yes, corrupt: no, legacy: no, db: nothing, path: zx_ld_path, raw: "", message: "database not found"}
        end
        set zx_ld_text to ""
        try
            set zx_ld_text to files.read(zx_ld_path)
        catch error of Error zx_ld_problem
            give back {ok: no, missing: no, corrupt: yes, legacy: no, db: nothing, path: zx_ld_path, raw: "", message: "cannot read database: " + zx_ld_problem.message}
        end
        if zx_byte_length(zx_ld_text) > MAX_DB_BYTES then
            give back {ok: no, missing: no, corrupt: yes, legacy: no, db: nothing, path: zx_ld_path, raw: "", message: "database is too large"}
        end
        set zx_ld_parsed to zx_parse_database(zx_ld_text, 0)
        set zx_ld_parsed.path to zx_ld_path
        set zx_ld_parsed.raw to zx_ld_text
        set zx_ld_parsed.missing to no
        give back zx_ld_parsed
    end
    to zx_write_text_atomic(zx_wa_path, zx_wa_text, zx_wa_token)
        set zx_wa_temp to zx_wa_path + ".tmp." + zx_wa_token
        try
            files.write(zx_wa_temp, zx_wa_text)
        catch error of Error zx_wa_write_problem
            return {ok: no, message: "cannot write " + zx_wa_path + ": " + zx_wa_write_problem.message}
        end
        try
            files.rename(zx_wa_temp, zx_wa_path)
        catch error of Error zx_wa_rename_problem
            if files.exists(zx_wa_temp) then
                files.delete(zx_wa_temp)
            end
            return {ok: no, message: "cannot replace " + zx_wa_path + ": " + zx_wa_rename_problem.message}
        end
        give back {ok: yes, message: ""}
    end
    to zx_merge_databases(zx_md_disk, zx_md_incoming, zx_md_base, zx_md_deletions)
        set zx_md_out to []
        for each zx_md_disk_entry in zx_md_disk.entries
            set zx_md_out to push(zx_md_out, zx_normalize_entry(zx_md_disk_entry))
        end
        set zx_md_has_base to is_record(zx_md_base)
        for each zx_md_incoming_entry in zx_md_incoming.entries
            set zx_md_inc to zx_normalize_entry(zx_md_incoming_entry)
            if zx_md_inc is not nothing then
                set zx_md_disk_entry to zx_find_entry(zx_md_out, zx_md_inc.path)
                if zx_md_disk_entry is nothing then
                    set zx_md_out to push(zx_md_out, zx_md_inc)
                else
                    set zx_md_new_rank to zx_md_disk_entry.rank
                    if zx_md_has_base is yes then
                        set zx_md_base_entry to zx_find_entry(zx_md_base.entries, zx_md_inc.path)
                        if zx_md_base_entry is nothing then
                            set zx_md_new_rank to zx_md_disk_entry.rank + zx_md_inc.rank
                        else
                            set zx_md_new_rank to zx_md_disk_entry.rank + (zx_md_inc.rank - zx_md_base_entry.rank)
                        end
                    else
                        set zx_md_new_rank to zx_max_num(zx_md_disk_entry.rank, zx_md_inc.rank)
                    end
                    if zx_md_new_rank < 0 then
                        set zx_md_new_rank to 0
                    end
                    if zx_md_new_rank > MAX_RANK then
                        set zx_md_new_rank to MAX_RANK
                    end
                    set zx_md_new_last to zx_max_num(zx_md_disk_entry.last_accessed, zx_md_inc.last_accessed)
                    set zx_md_out to zx_replace_entry(zx_md_out, {path: zx_md_inc.path, rank: zx_md_new_rank, last_accessed: zx_md_new_last})
                end
            end
        end
        for each zx_md_deleted in zx_md_deletions
            set zx_md_out to zx_remove_entry(zx_md_out, zx_md_deleted)
        end
        give back zx_normalize_db(zx_md_out, 0)
    end
    to zx_save_database(zx_sd_db, zx_sd_path, zx_sd_options)
        set zx_sd_opts to zx_record_or(zx_sd_options)
        set zx_sd_path to text.trim(zx_text_or(zx_sd_path, ""))
        if zx_sd_path is "" then
            give back {ok: no, path: "", bytes: 0, checksum: "", backup: "", merged: no, message: "database path must be text"}
        end
        if zx_sensitive_path(zx_sd_path) then
            give back {ok: no, path: zx_sd_path, bytes: 0, checksum: "", backup: "", merged: no, message: "database path cannot be a device or virtual file"}
        end
        set zx_sd_token to text.trim(zx_text_or(zx_get(zx_sd_opts, "token", ""), ""))
        if zx_sd_token is "" then
            set zx_sd_token to zx_unique_token()
        end
        set zx_sd_now to zx_int_or(zx_get(zx_sd_opts, "now", 0), 0)
        set zx_sd_incoming to zx_normalize_db(zx_sd_db, zx_sd_now)
        set zx_sd_current to nothing
        set zx_sd_current_text to ""
        if files.exists(zx_sd_path) then
            set zx_sd_loaded to zx_load_database(zx_sd_path)
            if zx_sd_loaded.db is not nothing then
                set zx_sd_current to zx_sd_loaded.db
            end
            if is_text(zx_get(zx_sd_loaded, "raw", "")) then
                set zx_sd_current_text to zx_get(zx_sd_loaded, "raw", "")
            end
        end
        set zx_sd_result to zx_sd_incoming
        set zx_sd_merged to no
        if zx_get(zx_sd_opts, "merge", yes) is not no and zx_sd_current is not nothing then
            set zx_sd_result to zx_merge_databases(zx_sd_current, zx_sd_incoming, zx_get(zx_sd_opts, "base", nothing), zx_list_or(zx_get(zx_sd_opts, "deletions", [])))
            set zx_sd_merged to yes
        end
        set zx_sd_backup to zx_sd_path + BACKUP_SUFFIX
        set zx_sd_wrote_backup to no
        if zx_get(zx_sd_opts, "backup", yes) is not no and files.exists(zx_sd_path) and zx_sd_current_text is not "" then
            set zx_sd_backup_temp to zx_sd_backup + ".tmp." + zx_sd_token
            try
                files.write(zx_sd_backup_temp, zx_sd_current_text)
                files.rename(zx_sd_backup_temp, zx_sd_backup)
                set zx_sd_wrote_backup to yes
            catch error
                if files.exists(zx_sd_backup_temp) then
                    files.delete(zx_sd_backup_temp)
                end
            end
        end
        set zx_sd_text to zx_format_database(zx_sd_result)
        if zx_byte_length(zx_sd_text) > MAX_DB_BYTES then
            give back {ok: no, path: zx_sd_path, bytes: 0, checksum: "", backup: "", merged: zx_sd_merged, message: "database is too large to write"}
        end
        set zx_sd_write to zx_write_text_atomic(zx_sd_path, zx_sd_text, zx_sd_token)
        if zx_sd_write.ok is no then
            give back {ok: no, path: zx_sd_path, bytes: 0, checksum: "", backup: "", merged: zx_sd_merged, message: zx_sd_write.message}
        end
        set zx_sd_body to json.stringify({format: DB_FORMAT, version: DB_VERSION, updated: zx_sd_result.updated, entries: zx_sd_result.entries})
        give back {ok: yes, path: zx_sd_path, bytes: zx_byte_length(zx_sd_text), checksum: hash.sha256(zx_sd_body), backup: zx_sd_backup, wrote_backup: zx_sd_wrote_backup, merged: zx_sd_merged, message: ""}
    end
    to zx_quarantine(zx_qu_path, zx_qu_raw, zx_qu_token)
        if files.exists(zx_qu_path) is no then
            give back ""
        end
        set zx_qu_target to zx_qu_path + CORRUPT_SUFFIX + zx_qu_token
        try
            files.rename(zx_qu_path, zx_qu_target)
            give back zx_qu_target
        catch zx_qu_rename_problem
            try
                if is_text(zx_qu_raw) then
                    files.write(zx_qu_target, zx_qu_raw)
                else
                    set zx_qu_copy to files.read(zx_qu_path)
                    files.write(zx_qu_target, zx_qu_copy)
                end
                if files.exists(zx_qu_path) then
                    files.delete(zx_qu_path)
                end
                give back zx_qu_target
            catch zx_qu_copy_problem
                give back ""
            end
        end
    end
    to zx_open_database(zx_op_path, zx_op_options)
        set zx_op_opts to zx_record_or(zx_op_options)
        set zx_op_path to text.trim(zx_text_or(zx_op_path, ""))
        if zx_op_path is "" then
            set zx_op_path to zx_option_db_path(zx_op_opts)
        end
        set zx_op_token to text.trim(zx_text_or(zx_get(zx_op_opts, "token", ""), ""))
        if zx_op_token is "" then
            set zx_op_token to zx_unique_token()
        end
        set zx_op_now to zx_int_or(zx_get(zx_op_opts, "now", 0), 0)
        set zx_op_loaded to zx_load_database(zx_op_path)
        if zx_op_loaded.ok is yes then
            if zx_op_loaded.legacy is yes and zx_get(zx_op_opts, "migrate", yes) is not no then
                set zx_op_saved to zx_save_database(zx_op_loaded.db, zx_op_path, {merge: no, backup: yes, token: zx_op_token, now: zx_op_now})
                give back {ok: yes, missing: no, corrupt: no, recovered: no, legacy: yes, migrated: zx_op_saved.ok, db: zx_op_loaded.db, path: zx_op_path, quarantine: "", backup: zx_op_saved.backup, source: "legacy", message: zx_op_loaded.message, saved: zx_op_saved}
            end
            give back {ok: yes, missing: no, corrupt: no, recovered: no, legacy: zx_op_loaded.legacy, migrated: no, db: zx_op_loaded.db, path: zx_op_path, quarantine: "", backup: "", source: "database", message: zx_op_loaded.message, saved: nothing}
        end
        if zx_op_loaded.missing is yes then
            give back {ok: yes, missing: yes, corrupt: no, recovered: no, legacy: no, migrated: no, db: zx_empty_db(zx_op_now), path: zx_op_path, quarantine: "", backup: "", source: "empty", message: "", saved: nothing}
        end
        set zx_op_quarantine to zx_quarantine(zx_op_path, zx_get(zx_op_loaded, "raw", ""), zx_op_token)
        set zx_op_backup_path to zx_op_path + BACKUP_SUFFIX
        if files.exists(zx_op_backup_path) then
            set zx_op_backup to zx_load_database(zx_op_backup_path)
            if zx_op_backup.ok is yes then
                set zx_op_saved to zx_save_database(zx_op_backup.db, zx_op_path, {merge: no, backup: no, token: zx_op_token, now: zx_op_now})
                give back {ok: yes, missing: no, corrupt: yes, recovered: yes, legacy: zx_op_backup.legacy, migrated: zx_op_saved.ok, db: zx_op_backup.db, path: zx_op_path, quarantine: zx_op_quarantine, backup: zx_op_backup_path, source: "backup", message: "restored database backup after: " + zx_op_loaded.message, saved: zx_op_saved}
            end
        end
        if zx_op_loaded.db is not nothing then
            set zx_op_salvage to zx_normalize_db(zx_op_loaded.db, zx_op_now)
            set zx_op_saved to zx_save_database(zx_op_salvage, zx_op_path, {merge: no, backup: no, token: zx_op_token, now: zx_op_now})
            give back {ok: yes, missing: no, corrupt: yes, recovered: yes, legacy: zx_op_loaded.legacy, migrated: zx_op_saved.ok, db: zx_op_salvage, path: zx_op_path, quarantine: zx_op_quarantine, backup: "", source: "salvage", message: "rebuilt database from recoverable entries after: " + zx_op_loaded.message, saved: zx_op_saved}
        end
        set zx_op_empty to zx_empty_db(zx_op_now)
        set zx_op_saved to zx_save_database(zx_op_empty, zx_op_path, {merge: no, backup: no, token: zx_op_token, now: zx_op_now})
        give back {ok: yes, missing: no, corrupt: yes, recovered: no, legacy: no, migrated: zx_op_saved.ok, db: zx_op_empty, path: zx_op_path, quarantine: zx_op_quarantine, backup: "", source: "empty", message: "quarantined corrupt database after: " + zx_op_loaded.message, saved: zx_op_saved}
    end

    // ---- Visits and persistent updates -----------------------------------
    to zx_add_visit(zx_av_db, zx_av_path, zx_av_now, zx_av_options)
        set zx_av_opts to zx_record_or(zx_av_options)
        set zx_av_norm to zx_normalize_db(zx_av_db, zx_av_now)
        set zx_av_clean to zx_normalize_path(zx_av_path, zx_av_opts)
        if zx_av_clean is "" then
            give back {ok: no, excluded: no, db: zx_av_norm, entry: nothing, score: 0, message: "directory path is required"}
        end
        set zx_av_patterns to zx_list_or(zx_get(zx_av_opts, "exclusions", []))
        if zx_excluded(zx_av_clean, zx_av_patterns) then
            give back {ok: yes, excluded: yes, db: zx_av_norm, entry: nothing, score: 0, message: "directory is excluded"}
        end
        set zx_av_now to zx_int_or(zx_av_now, 0)
        set zx_av_increment to zx_int_or(zx_get(zx_av_opts, "increment", DEFAULT_SCORE_INCREMENT), DEFAULT_SCORE_INCREMENT)
        if zx_av_increment < 1 then
            set zx_av_increment to 1
        end
        set zx_av_existing to zx_find_entry(zx_av_norm.entries, zx_av_clean)
        set zx_av_entries to zx_av_norm.entries
        if zx_av_existing is nothing then
            set zx_av_entries to zx_upsert_entry(zx_av_entries, {path: zx_av_clean, rank: zx_av_increment, last_accessed: zx_av_now}, "max")
        else
            set zx_av_entries to zx_upsert_entry(zx_av_entries, {path: zx_av_clean, rank: zx_av_existing.rank + zx_av_increment, last_accessed: zx_av_now}, "max")
        end
        set zx_av_newdb to zx_normalize_db({format: DB_FORMAT, version: DB_VERSION, updated: zx_av_now, entries: zx_av_entries}, zx_av_now)
        set zx_av_entry to zx_find_entry(zx_av_newdb.entries, zx_av_clean)
        give back {ok: yes, excluded: no, db: zx_av_newdb, entry: zx_av_entry, score: zx_frecency(zx_av_entry, zx_av_now), message: ""}
    end
    to zx_add_persistent(zx_ap_path, zx_ap_options)
        set zx_ap_opts to zx_record_or(zx_ap_options)
        set zx_ap_db_path to zx_option_db_path(zx_ap_opts)
        set zx_ap_now to zx_int_or(zx_get(zx_ap_opts, "now", 0), 0)
        set zx_ap_token to text.trim(zx_text_or(zx_get(zx_ap_opts, "token", ""), ""))
        if zx_ap_token is "" then
            set zx_ap_token to zx_unique_token()
        end
        set zx_ap_opened to zx_open_database(zx_ap_db_path, {now: zx_ap_now, token: zx_ap_token, migrate: yes})
        if zx_ap_opened.ok is no then
            give back {ok: no, excluded: no, db: nothing, entry: nothing, score: 0, saved: nothing, message: zx_ap_opened.message}
        end
        set zx_ap_base to zx_ap_opened.db
        set zx_ap_added to zx_add_visit(zx_ap_base, zx_ap_path, zx_ap_now, zx_ap_opts)
        if zx_ap_added.ok is no then
            give back {ok: no, excluded: no, db: zx_ap_base, entry: nothing, score: 0, saved: nothing, message: zx_ap_added.message}
        end
        if zx_ap_added.excluded is yes then
            give back {ok: yes, excluded: yes, db: zx_ap_base, entry: nothing, score: 0, saved: nothing, message: zx_ap_added.message}
        end
        set zx_ap_saved to zx_save_database(zx_ap_added.db, zx_ap_db_path, {merge: yes, base: zx_ap_base, token: zx_ap_token, now: zx_ap_now, backup: yes})
        if zx_ap_saved.ok is no then
            give back {ok: no, excluded: no, db: zx_ap_added.db, entry: zx_ap_added.entry, score: zx_ap_added.score, saved: zx_ap_saved, message: zx_ap_saved.message}
        end
        give back {ok: yes, excluded: no, db: zx_ap_added.db, entry: zx_ap_added.entry, score: zx_ap_added.score, saved: zx_ap_saved, message: zx_ap_opened.message}
    end
    to zx_remove_persistent(zx_rp_path, zx_rp_options)
        set zx_rp_opts to zx_record_or(zx_rp_options)
        set zx_rp_db_path to zx_option_db_path(zx_rp_opts)
        set zx_rp_now to zx_int_or(zx_get(zx_rp_opts, "now", 0), 0)
        set zx_rp_token to text.trim(zx_text_or(zx_get(zx_rp_opts, "token", ""), ""))
        if zx_rp_token is "" then
            set zx_rp_token to zx_unique_token()
        end
        set zx_rp_clean to zx_normalize_path(zx_rp_path, zx_rp_opts)
        if zx_rp_clean is "" then
            give back {ok: no, removed: no, db: nothing, saved: nothing, message: "directory path is required"}
        end
        set zx_rp_opened to zx_open_database(zx_rp_db_path, {now: zx_rp_now, token: zx_rp_token, migrate: yes})
        if zx_rp_opened.ok is no then
            give back {ok: no, removed: no, db: nothing, saved: nothing, message: zx_rp_opened.message}
        end
        set zx_rp_base to zx_rp_opened.db
        set zx_rp_existing to zx_find_entry(zx_rp_base.entries, zx_rp_clean)
        if zx_rp_existing is nothing then
            give back {ok: yes, removed: no, db: zx_rp_base, saved: nothing, message: "directory is not in the database"}
        end
        set zx_rp_entries to zx_remove_entry(zx_rp_base.entries, zx_rp_clean)
        set zx_rp_newdb to zx_normalize_db({format: DB_FORMAT, version: DB_VERSION, updated: zx_rp_now, entries: zx_rp_entries}, zx_rp_now)
        set zx_rp_saved to zx_save_database(zx_rp_newdb, zx_rp_db_path, {merge: yes, base: zx_rp_base, deletions: [zx_rp_clean], token: zx_rp_token, now: zx_rp_now, backup: yes})
        if zx_rp_saved.ok is no then
            give back {ok: no, removed: no, db: zx_rp_newdb, saved: zx_rp_saved, message: zx_rp_saved.message}
        end
        give back {ok: yes, removed: yes, db: zx_rp_newdb, saved: zx_rp_saved, message: ""}
    end
    to zx_import_database(zx_id_file, zx_id_options)
        set zx_id_opts to zx_record_or(zx_id_options)
        set zx_id_db_path to zx_option_db_path(zx_id_opts)
        set zx_id_now to zx_int_or(zx_get(zx_id_opts, "now", 0), 0)
        set zx_id_token to text.trim(zx_text_or(zx_get(zx_id_opts, "token", ""), ""))
        if zx_id_token is "" then
            set zx_id_token to zx_unique_token()
        end
        set zx_id_loaded to zx_load_database(zx_id_file)
        if zx_id_loaded.db is nothing then
            give back {ok: no, imported: 0, db: nothing, saved: nothing, message: zx_id_loaded.message}
        end
        set zx_id_opened to zx_open_database(zx_id_db_path, {now: zx_id_now, token: zx_id_token, migrate: yes})
        if zx_id_opened.ok is no then
            give back {ok: no, imported: 0, db: nothing, saved: nothing, message: zx_id_opened.message}
        end
        set zx_id_current to zx_id_opened.db
        set zx_id_entries to zx_id_current.entries
        set zx_id_imported to 0
        for each zx_id_entry in zx_id_loaded.db.entries
            set zx_id_entries to zx_upsert_entry(zx_id_entries, zx_id_entry, "sum")
            set zx_id_imported to zx_id_imported + 1
        end
        set zx_id_newdb to zx_normalize_db({format: DB_FORMAT, version: DB_VERSION, updated: zx_id_now, entries: zx_id_entries}, zx_id_now)
        set zx_id_saved to zx_save_database(zx_id_newdb, zx_id_db_path, {merge: yes, base: zx_id_current, token: zx_id_token, now: zx_id_now, backup: yes})
        if zx_id_saved.ok is no then
            give back {ok: no, imported: zx_id_imported, db: zx_id_newdb, saved: zx_id_saved, message: zx_id_saved.message}
        end
        give back {ok: yes, imported: zx_id_imported, db: zx_id_newdb, saved: zx_id_saved, message: zx_id_loaded.message}
    end
    to zx_export_database(zx_xd_db, zx_xd_file, zx_xd_options)
        set zx_xd_opts to zx_record_or(zx_xd_options)
        set zx_xd_file to text.trim(zx_text_or(zx_xd_file, ""))
        if zx_xd_file is "" then
            give back {ok: no, path: "", bytes: 0, message: "export path must be text"}
        end
        if zx_sensitive_path(zx_xd_file) then
            give back {ok: no, path: zx_xd_file, bytes: 0, message: "export path cannot be a device or virtual file"}
        end
        set zx_xd_token to text.trim(zx_text_or(zx_get(zx_xd_opts, "token", ""), ""))
        if zx_xd_token is "" then
            set zx_xd_token to zx_unique_token()
        end
        set zx_xd_text to zx_format_legacy_database(zx_xd_db)
        set zx_xd_write to zx_write_text_atomic(zx_xd_file, zx_xd_text, zx_xd_token)
        if zx_xd_write.ok is no then
            give back {ok: no, path: zx_xd_file, bytes: 0, message: zx_xd_write.message}
        end
        give back {ok: yes, path: zx_xd_file, bytes: zx_byte_length(zx_xd_text), message: ""}
    end

    // ---- Interactive picker ----------------------------------------------
    to zx_picker_refilter(zx_pr_state)
        set zx_pr_words to zx_query_words(zx_pr_state.query)
        set zx_pr_filtered to []
        for each zx_pr_entry in zx_pr_state.entries
            if zx_matches_path(zx_pr_entry.path, zx_pr_words) then
                set zx_pr_filtered to push(zx_pr_filtered, zx_pr_entry)
            end
        end
        set zx_pr_state.filtered to zx_sort_entries(zx_pr_filtered, zx_pr_state.now)
        set zx_pr_state.cursor to 0
        if length(zx_pr_state.filtered) is 0 then
            set zx_pr_state.selected to nothing
        end
        give back zx_pr_state
    end
    to zx_picker_new(zx_pn_entries, zx_pn_query, zx_pn_now)
        set zx_pn_state to {entries: zx_sort_entries(zx_pn_entries, zx_pn_now), filtered: [], query: zx_text_or(zx_pn_query, ""), cursor: 0, now: zx_pn_now, selected: nothing, done: no, cancelled: no, message: ""}
        give back zx_picker_refilter(zx_pn_state)
    end
    to zx_picker_current(zx_pc_state)
        if length(zx_pc_state.filtered) is 0 then
            give back nothing
        end
        if zx_pc_state.cursor < 0 or zx_pc_state.cursor >= length(zx_pc_state.filtered) then
            give back nothing
        end
        give back zx_pc_state.filtered[zx_pc_state.cursor]
    end
    to zx_picker_apply(zx_pa_state, zx_pa_key)
        set zx_pa_state to zx_pa_state
        if zx_pa_state.done is yes or zx_pa_state.cancelled is yes then
            give back zx_pa_state
        end
        set zx_pa_name to text.trim(zx_text_or(zx_pa_key, ""))
        if zx_pa_name is "" then
            set zx_pa_state.cancelled to yes
            set zx_pa_state.message to "selection cancelled"
            give back zx_pa_state
        end
        if zx_pa_name is "enter" or zx_pa_name is "return" or zx_pa_name is "accept" or zx_pa_name is "tab" then
            set zx_pa_current to zx_picker_current(zx_pa_state)
            if zx_pa_current is nothing then
                set zx_pa_state.message to "no matching directory"
            else
                set zx_pa_state.selected to zx_pa_current.path
                set zx_pa_state.done to yes
                set zx_pa_state.message to ""
            end
            give back zx_pa_state
        end
        if zx_pa_name is "esc" or zx_pa_name is "escape" or zx_pa_name is "ctrl-c" or zx_pa_name is "q" or zx_pa_name is "abort" then
            set zx_pa_state.cancelled to yes
            set zx_pa_state.message to "selection cancelled"
            give back zx_pa_state
        end
        if zx_pa_name is "down" or zx_pa_name is "j" or zx_pa_name is "ctrl-n" then
            if zx_pa_state.cursor + 1 < length(zx_pa_state.filtered) then
                set zx_pa_state.cursor to zx_pa_state.cursor + 1
            end
            give back zx_pa_state
        end
        if zx_pa_name is "up" or zx_pa_name is "k" or zx_pa_name is "ctrl-p" then
            if zx_pa_state.cursor > 0 then
                set zx_pa_state.cursor to zx_pa_state.cursor - 1
            end
            give back zx_pa_state
        end
        if zx_pa_name is "home" or zx_pa_name is "g" then
            set zx_pa_state.cursor to 0
            give back zx_pa_state
        end
        if zx_pa_name is "end" then
            if length(zx_pa_state.filtered) > 0 then
                set zx_pa_state.cursor to length(zx_pa_state.filtered) - 1
            end
            give back zx_pa_state
        end
        if zx_pa_name is "backspace" or zx_pa_name is "ctrl-h" then
            if length(zx_pa_state.query) > 0 then
                set zx_pa_state.query to text.slice(zx_pa_state.query, 0, length(zx_pa_state.query) - 1)
            end
            give back zx_picker_refilter(zx_pa_state)
        end
        if zx_pa_name is "ctrl-u" or zx_pa_name is "clear" then
            set zx_pa_state.query to ""
            give back zx_picker_refilter(zx_pa_state)
        end
        set zx_pa_state.query to zx_pa_state.query + zx_pa_name
        give back zx_picker_refilter(zx_pa_state)
    end
    to zx_picker_apply_keys(zx_pk_state, zx_pk_keys)
        if not is_list(zx_pk_keys) then
            give back zx_pk_state
        end
        set zx_pk_out to zx_pk_state
        for each zx_pk_key in zx_pk_keys
            if zx_pk_out.done is no and zx_pk_out.cancelled is no then
                set zx_pk_out to zx_picker_apply(zx_pk_out, zx_pk_key)
            end
        end
        give back zx_pk_out
    end
    to zx_interactive_select(zx_is_db, zx_is_query, zx_is_keys, zx_is_now, zx_is_options)
        set zx_is_opts to zx_record_or(zx_is_options)
        set zx_is_patterns to zx_list_or(zx_get(zx_is_opts, "exclusions", []))
        set zx_is_entries to []
        for each zx_is_entry in zx_is_db.entries
            if zx_excluded(zx_is_entry.path, zx_is_patterns) is no then
                set zx_is_entries to push(zx_is_entries, zx_is_entry)
            end
        end
        set zx_is_state to zx_picker_new(zx_is_entries, zx_is_query, zx_is_now)
        if is_list(zx_is_keys) then
            set zx_is_state to zx_picker_apply_keys(zx_is_state, zx_is_keys)
        end
        set zx_is_pick to zx_int_or(zx_get(zx_is_opts, "pick_index", nothing), -1)
        if zx_is_pick >= 0 and zx_is_state.done is no and zx_is_state.cancelled is no then
            if zx_is_pick < length(zx_is_state.filtered) then
                set zx_is_state.selected to zx_is_state.filtered[zx_is_pick].path
                set zx_is_state.done to yes
            else
                set zx_is_state.message to "selection index is out of range"
            end
        end
        set zx_is_ok to zx_is_state.selected is not nothing
        if zx_is_state.cancelled is yes then
            set zx_is_ok to no
        end
        give back {ok: zx_is_ok, selected: zx_is_state.selected, cancelled: zx_is_state.cancelled, query: zx_is_state.query, matches: zx_is_state.filtered, state: zx_is_state, message: zx_is_state.message}
    end
    to zx_picker_line_mode(zx_lm_state)
        console.error("Select a directory (type to filter, enter to accept, blank to cancel):")
        set zx_lm_i to 0
        while zx_lm_i < length(zx_lm_state.filtered) and zx_lm_i < 30
            set zx_lm_entry to zx_lm_state.filtered[zx_lm_i]
            set zx_lm_marker to "  "
            if zx_lm_i is zx_lm_state.cursor then
                set zx_lm_marker to "> "
            end
            console.error(zx_lm_marker + to_text(zx_lm_i + 1) + " " + zx_lm_entry.path)
            set zx_lm_i to zx_lm_i + 1
        end
        while zx_lm_state.done is no and zx_lm_state.cancelled is no
            set zx_lm_line to input()
            set zx_lm_state to zx_picker_apply(zx_lm_state, zx_lm_line)
            if zx_lm_state.done is no and zx_lm_state.cancelled is no then
                console.error("query: " + zx_lm_state.query + " (" + to_text(length(zx_lm_state.filtered)) + " matches)")
            end
        end
        give back zx_lm_state
    end

    // ---- Shell integration ------------------------------------------------
    to zx_normalize_shell(zx_ns_value)
        set zx_ns_clean to text.lowercase(text.trim(zx_text_or(zx_ns_value, "")))
        if zx_ns_clean is "sh" then
            set zx_ns_clean to SHELL_BASH
        end
        if zx_ns_clean is "auto" or zx_ns_clean is "" then
            set zx_ns_clean to SHELL_BASH
        end
        if zx_ns_clean is SHELL_BASH or zx_ns_clean is SHELL_ZSH or zx_ns_clean is SHELL_FISH then
            give back zx_ns_clean
        end
        give back ""
    end
    to zx_hook_exclude_args(zx_he_patterns, zx_he_shell)
        set zx_he_args to ""
        if is_list(zx_he_patterns) then
            for each zx_he_pattern in zx_he_patterns
                set zx_he_clean to text.trim(zx_text_or(zx_he_pattern, ""))
                if zx_he_clean is not "" then
                    set zx_he_args to zx_he_args + " --exclude " + zx_shell_quote(zx_he_clean, zx_he_shell)
                end
            end
        end
        give back zx_he_args
    end
    to zx_build_shell_hook(zx_bh_shell, zx_bh_options)
        set zx_bh_opts to zx_record_or(zx_bh_options)
        set zx_bh_shell to zx_normalize_shell(zx_bh_shell)
        if zx_bh_shell is "" then
            give back {ok: no, shell: zx_text_or(zx_bh_shell, ""), script: "", message: "unsupported shell; choose bash, zsh or fish"}
        end
        set zx_bh_command to text.trim(zx_text_or(zx_get(zx_bh_opts, "command", DEFAULT_HOOK_COMMAND), DEFAULT_HOOK_COMMAND))
        if zx_bh_command is "" then
            set zx_bh_command to DEFAULT_HOOK_COMMAND
        end
        set zx_bh_patterns to zx_list_or(zx_get(zx_bh_opts, "exclusions", zx_get(zx_bh_opts, "exclude", [])))
        set zx_bh_args to zx_hook_exclude_args(zx_bh_patterns, zx_bh_shell)
        set zx_bh_lines to []
        if zx_bh_shell is SHELL_BASH then
            set zx_bh_lines to push(zx_bh_lines, "# app-zoxide shell integration for bash")
            set zx_bh_lines to push(zx_bh_lines, "# Add this to ~/.bashrc and restart the shell.")
            set zx_bh_lines to push(zx_bh_lines, "__zoxide_hook() @@ZXLBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "    local ret=@@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "    command " + zx_bh_command + " add" + zx_bh_args + " -- \"@@ZXDOLLAR@@@@ZXLBRACE@@PWD@@ZXRBRACE@@\" >/dev/null 2>&1")
            set zx_bh_lines to push(zx_bh_lines, "    return @@ZXDOLLAR@@ret")
            set zx_bh_lines to push(zx_bh_lines, "@@ZXRBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "case \":@@ZXDOLLAR@@@@ZXLBRACE@@PROMPT_COMMAND:-@@ZXRBRACE@@:\" in")
            set zx_bh_lines to push(zx_bh_lines, "    *\":__zoxide_hook:\"*) ;;")
            set zx_bh_lines to push(zx_bh_lines, "    *) PROMPT_COMMAND=\"__zoxide_hook@@ZXDOLLAR@@@@ZXLBRACE@@PROMPT_COMMAND:+;@@ZXDOLLAR@@PROMPT_COMMAND@@ZXRBRACE@@\" ;;")
            set zx_bh_lines to push(zx_bh_lines, "esac")
            set zx_bh_lines to push(zx_bh_lines, "z() @@ZXLBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "    local result")
            set zx_bh_lines to push(zx_bh_lines, "    result=\"@@ZXDOLLAR@@(command " + zx_bh_command + " query -- \"@@ZXDOLLAR@@@\")\" || return @@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "    cd -- \"@@ZXDOLLAR@@result\" || return @@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "@@ZXRBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "zi() @@ZXLBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "    local result")
            set zx_bh_lines to push(zx_bh_lines, "    result=\"@@ZXDOLLAR@@(command " + zx_bh_command + " zi -- \"@@ZXDOLLAR@@@\")\" || return @@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "    [ -n \"@@ZXDOLLAR@@result\" ] && cd -- \"@@ZXDOLLAR@@result\"")
            set zx_bh_lines to push(zx_bh_lines, "@@ZXRBRACE@@")
        else if zx_bh_shell is SHELL_ZSH then
            set zx_bh_lines to push(zx_bh_lines, "# app-zoxide shell integration for zsh")
            set zx_bh_lines to push(zx_bh_lines, "# Add this to ~/.zshrc and restart the shell.")
            set zx_bh_lines to push(zx_bh_lines, "__zoxide_hook() @@ZXLBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "    local ret=@@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "    command " + zx_bh_command + " add" + zx_bh_args + " -- \"@@ZXDOLLAR@@@@ZXLBRACE@@PWD@@ZXRBRACE@@\" >/dev/null 2>&1")
            set zx_bh_lines to push(zx_bh_lines, "    return @@ZXDOLLAR@@ret")
            set zx_bh_lines to push(zx_bh_lines, "@@ZXRBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "autoload -Uz add-zsh-hook")
            set zx_bh_lines to push(zx_bh_lines, "add-zsh-hook precmd __zoxide_hook")
            set zx_bh_lines to push(zx_bh_lines, "z() @@ZXLBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "    local result")
            set zx_bh_lines to push(zx_bh_lines, "    result=\"@@ZXDOLLAR@@(command " + zx_bh_command + " query -- \"@@ZXDOLLAR@@@\")\" || return @@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "    cd -- \"@@ZXDOLLAR@@result\" || return @@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "@@ZXRBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "zi() @@ZXLBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "    local result")
            set zx_bh_lines to push(zx_bh_lines, "    result=\"@@ZXDOLLAR@@(command " + zx_bh_command + " zi -- \"@@ZXDOLLAR@@@\")\" || return @@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "    [[ -n \"@@ZXDOLLAR@@result\" ]] && cd -- \"@@ZXDOLLAR@@result\"")
            set zx_bh_lines to push(zx_bh_lines, "@@ZXRBRACE@@")
        else
            set zx_bh_lines to push(zx_bh_lines, "# app-zoxide shell integration for fish")
            set zx_bh_lines to push(zx_bh_lines, "# Add this to ~/.config/fish/config.fish and restart the shell.")
            set zx_bh_lines to push(zx_bh_lines, "function __zoxide_hook --on-event fish_prompt")
            set zx_bh_lines to push(zx_bh_lines, "    command " + zx_bh_command + " add" + zx_bh_args + " -- @@ZXDOLLAR@@PWD >/dev/null 2>&1")
            set zx_bh_lines to push(zx_bh_lines, "end")
            set zx_bh_lines to push(zx_bh_lines, "function z")
            set zx_bh_lines to push(zx_bh_lines, "    set -l result (command " + zx_bh_command + " query -- @@ZXDOLLAR@@argv)")
            set zx_bh_lines to push(zx_bh_lines, "    or return @@ZXDOLLAR@@status")
            set zx_bh_lines to push(zx_bh_lines, "    cd -- @@ZXDOLLAR@@result")
            set zx_bh_lines to push(zx_bh_lines, "end")
            set zx_bh_lines to push(zx_bh_lines, "function zi")
            set zx_bh_lines to push(zx_bh_lines, "    set -l result (command " + zx_bh_command + " zi -- @@ZXDOLLAR@@argv)")
            set zx_bh_lines to push(zx_bh_lines, "    or return @@ZXDOLLAR@@status")
            set zx_bh_lines to push(zx_bh_lines, "    if test -n \"@@ZXDOLLAR@@result\"")
            set zx_bh_lines to push(zx_bh_lines, "        cd -- @@ZXDOLLAR@@result")
            set zx_bh_lines to push(zx_bh_lines, "    end")
            set zx_bh_lines to push(zx_bh_lines, "end")
        end
        set zx_bh_script to text.replace(text.join(zx_bh_lines, "\n"), DOLLAR_MARKER, bytes.text([36]))
        set zx_bh_script to text.replace(zx_bh_script, "@@ZXLBRACE@@", bytes.text([123]))
        set zx_bh_script to text.replace(zx_bh_script, "@@ZXRBRACE@@", bytes.text([125]))
        give back {ok: yes, shell: zx_bh_shell, script: zx_bh_script, message: ""}
    end
    to zx_shell_hook(zx_sh_shell, zx_sh_options)
        set zx_sh_built to zx_build_shell_hook(zx_sh_shell, zx_sh_options)
        give back zx_sh_built.script
    end

    // ---- CLI parsing and commands ----------------------------------------
    to zx_help_text()
        set zx_ht_lines to [APP_NAME + " " + APP_VERSION + " - frecency-ranked directory jumper", "", "Usage:", "  rb run src/app-zoxide.rb [options] add [DIRECTORY]", "  rb run src/app-zoxide.rb [options] query [KEYWORDS...]", "  rb run src/app-zoxide.rb [options] zi [KEYWORDS...]", "  rb run src/app-zoxide.rb [options] remove [DIRECTORY]", "  rb run src/app-zoxide.rb [options] init [bash|zsh|fish]", "  rb run src/app-zoxide.rb [options] import FILE", "  rb run src/app-zoxide.rb [options] export FILE", "  rb run src/app-zoxide.rb [options] list [KEYWORDS...]", "  rb run src/app-zoxide.rb [options] doctor", "", "Options:", "  --db FILE            database path (default " + DEFAULT_DB + ")", "  --now SECONDS        injected clock for deterministic runs", "  --exclude PATTERN    exclude a path glob or regular expression (repeatable)", "  --exclude-file FILE  read exclusion patterns from FILE", "  --score N            rank increment for add (default 1)", "  --keys LIST          comma or space separated picker keys for zi", "  --pick N             select the Nth filtered match non-interactively", "  --list, -l           list every matching path instead of only the best", "  --json               print machine-readable JSON", "  --no-merge           replace the database instead of merging on save", "  --rebuild            rewrite a normalized database during doctor", "  --shell NAME         shell for init/hook (bash, zsh, fish)", "  --help, -h           show this help", "  --version, -V        show the version", "", "Commands default to query when omitted. z and zi are accepted aliases.", "The database is checksummed and written through a unique temporary file plus", "atomic rename. Legacy path|rank|timestamp databases are backed up and migrated;", "corrupt databases are quarantined and rebuilt from recoverable entries."]
        give back text.join(zx_ht_lines, "\n")
    end
    to zx_is_command(zx_ic_value)
        for each zx_ic_name in ["add", "query", "z", "zi", "interactive", "remove", "rm", "init", "hook", "import", "export", "list", "ls", "doctor", "help", "version"]
            if zx_ic_value is zx_ic_name then
                give back yes
            end
        end
        give back no
    end
    to zx_split_keys(zx_sk_value)
        set zx_sk_clean to text.replace(zx_text_or(zx_sk_value, ""), ",", " ")
        set zx_sk_out to []
        for each zx_sk_part in text.split(zx_sk_clean, " ")
            set zx_sk_key to text.trim(zx_sk_part)
            if zx_sk_key is not "" then
                set zx_sk_out to push(zx_sk_out, zx_sk_key)
            end
        end
        give back zx_sk_out
    end
    to zx_parse_args(zx_par_argv)
        set zx_par_o to {command: "", args: [], db: DEFAULT_DB, now: nothing, exclusions: [], exclude_files: [], keys: nothing, pick_index: nothing, list: no, json: no, help: no, version: no, shell: nothing, merge: yes, score: DEFAULT_SCORE_INCREMENT, rebuild: no, errors: []}
        set zx_par_i to 0
        set zx_par_stop to no
        set zx_par_size to length(zx_par_argv)
        while zx_par_i < zx_par_size
            set zx_par_arg to to_text(zx_par_argv[zx_par_i])
            if zx_par_stop is yes then
                set zx_par_o.args to push(zx_par_o.args, zx_par_arg)
            else if zx_par_arg is "--" then
                set zx_par_stop to yes
            else if zx_par_arg is "--help" or zx_par_arg is "-h" then
                set zx_par_o.help to yes
            else if zx_par_arg is "--version" or zx_par_arg is "-V" then
                set zx_par_o.version to yes
            else if zx_par_arg is "--json" then
                set zx_par_o.json to yes
            else if zx_par_arg is "--list" or zx_par_arg is "-l" then
                set zx_par_o.list to yes
            else if zx_par_arg is "--rebuild" then
                set zx_par_o.rebuild to yes
            else if zx_par_arg is "--no-merge" then
                set zx_par_o.merge to no
            else if zx_par_arg is "--exclude" or zx_par_arg is "-x" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_o.exclusions to push(zx_par_o.exclusions, to_text(zx_par_argv[zx_par_i]))
                end
            else if text.starts_with(zx_par_arg, "--exclude=") then
                set zx_par_o.exclusions to push(zx_par_o.exclusions, text.slice(zx_par_arg, 10, length(zx_par_arg) - 10))
            else if zx_par_arg is "--exclude-file" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_o.exclude_files to push(zx_par_o.exclude_files, to_text(zx_par_argv[zx_par_i]))
                end
            else if text.starts_with(zx_par_arg, "--exclude-file=") then
                set zx_par_o.exclude_files to push(zx_par_o.exclude_files, text.slice(zx_par_arg, 15, length(zx_par_arg) - 15))
            else if zx_par_arg is "--db" or zx_par_arg is "--database" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_o.db to to_text(zx_par_argv[zx_par_i])
                end
            else if text.starts_with(zx_par_arg, "--db=") then
                set zx_par_o.db to text.slice(zx_par_arg, 5, length(zx_par_arg) - 5)
            else if text.starts_with(zx_par_arg, "--database=") then
                set zx_par_o.db to text.slice(zx_par_arg, 11, length(zx_par_arg) - 11)
            else if zx_par_arg is "--now" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_o.now to zx_number_or(to_text(zx_par_argv[zx_par_i]), nothing)
                end
            else if text.starts_with(zx_par_arg, "--now=") then
                set zx_par_o.now to zx_number_or(text.slice(zx_par_arg, 6, length(zx_par_arg) - 6), nothing)
            else if zx_par_arg is "--keys" or zx_par_arg is "--key" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_o.keys to zx_split_keys(to_text(zx_par_argv[zx_par_i]))
                end
            else if text.starts_with(zx_par_arg, "--keys=") then
                set zx_par_o.keys to zx_split_keys(text.slice(zx_par_arg, 7, length(zx_par_arg) - 7))
            else if zx_par_arg is "--pick" or zx_par_arg is "--index" or zx_par_arg is "--select" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_o.pick_index to zx_int_or(to_text(zx_par_argv[zx_par_i]), -1)
                end
            else if text.starts_with(zx_par_arg, "--pick=") then
                set zx_par_o.pick_index to zx_int_or(text.slice(zx_par_arg, 7, length(zx_par_arg) - 7), -1)
            else if zx_par_arg is "--score" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_o.score to zx_int_or(to_text(zx_par_argv[zx_par_i]), DEFAULT_SCORE_INCREMENT)
                end
            else if text.starts_with(zx_par_arg, "--score=") then
                set zx_par_o.score to zx_int_or(text.slice(zx_par_arg, 8, length(zx_par_arg) - 8), DEFAULT_SCORE_INCREMENT)
            else if zx_par_arg is "--shell" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_o.shell to to_text(zx_par_argv[zx_par_i])
                end
            else if text.starts_with(zx_par_arg, "--shell=") then
                set zx_par_o.shell to text.slice(zx_par_arg, 8, length(zx_par_arg) - 8)
            else if zx_par_o.command is "" and zx_is_command(zx_par_arg) then
                set zx_par_o.command to zx_par_arg
            else if zx_par_o.command is "" and text.starts_with(zx_par_arg, "-") then
                set zx_par_o.errors to push(zx_par_o.errors, "Unknown option: " + zx_par_arg)
            else
                set zx_par_o.args to push(zx_par_o.args, zx_par_arg)
            end
            set zx_par_i to zx_par_i + 1
        end
        give back zx_par_o
    end
    to zx_load_exclusions(zx_le_options)
        set zx_le_opts to zx_record_or(zx_le_options)
        set zx_le_out to zx_list_or(zx_get(zx_le_opts, "exclusions", []))
        set zx_le_errors to []
        for each zx_le_file in zx_list_or(zx_get(zx_le_opts, "exclude_files", []))
            if files.exists(zx_le_file) is no then
                set zx_le_errors to push(zx_le_errors, "exclude file not found: " + to_text(zx_le_file))
            else
                set zx_le_text to ""
                try
                    set zx_le_text to files.read(zx_le_file)
                catch error
                    set zx_le_errors to push(zx_le_errors, "cannot read exclude file: " + to_text(zx_le_file))
                end
                for each zx_le_raw in zx_split_lines(zx_le_text)
                    set zx_le_line to text.trim(zx_le_raw)
                    if zx_le_line is not "" and text.starts_with(zx_le_line, "#") is no then
                        set zx_le_out to push(zx_le_out, zx_le_line)
                    end
                end
            end
        end
        give back {exclusions: zx_le_out, errors: zx_le_errors}
    end
    to zx_json_entries(zx_je_entries)
        set zx_je_out to []
        for each zx_je_entry in zx_je_entries
            set zx_je_out to push(zx_je_out, {path: zx_je_entry.path, rank: zx_je_entry.rank, last_accessed: zx_je_entry.last_accessed, score: zx_je_entry.score})
        end
        give back zx_je_out
    end
    to zx_run_cli(zx_rc_options)
        set zx_rc_o to zx_record_or(zx_rc_options)
        if zx_get(zx_rc_o, "help", no) is yes then
            give back {ok: yes, output: zx_help_text(), exit_code: 0, message: ""}
        end
        if zx_get(zx_rc_o, "version", no) is yes then
            give back {ok: yes, output: APP_NAME + " " + APP_VERSION, exit_code: 0, message: ""}
        end
        if length(zx_get(zx_rc_o, "errors", [])) > 0 then
            give back {ok: no, output: "", exit_code: 2, message: text.join(zx_get(zx_rc_o, "errors", []), "; ")}
        end
        set zx_rc_now to zx_get(zx_rc_o, "now", nothing)
        if zx_rc_now is nothing then
            set zx_rc_now to floor(time.now().seconds)
        end
        set zx_rc_now to zx_int_or(zx_rc_now, floor(time.now().seconds))
        set zx_rc_ex to zx_load_exclusions(zx_rc_o)
        if length(zx_rc_ex.errors) > 0 then
            give back {ok: no, output: "", exit_code: 2, message: text.join(zx_rc_ex.errors, "; ")}
        end
        set zx_rc_exclusions to zx_rc_ex.exclusions
        set zx_rc_db_path to zx_text_or(zx_get(zx_rc_o, "db", DEFAULT_DB), DEFAULT_DB)
        set zx_rc_token to zx_unique_token()
        set zx_rc_command to zx_get(zx_rc_o, "command", "")
        set zx_rc_args to zx_list_or(zx_get(zx_rc_o, "args", []))
        if zx_rc_command is "" and zx_get(zx_rc_o, "shell", nothing) is not nothing then
            set zx_rc_command to "init"
        end
        if zx_rc_command is "" then
            set zx_rc_command to "query"
        end
        if zx_rc_command is "z" then
            set zx_rc_command to "query"
        end
        if zx_rc_command is "rm" then
            set zx_rc_command to "remove"
        end
        if zx_rc_command is "ls" then
            set zx_rc_command to "list"
        end
        if zx_rc_command is "interactive" then
            set zx_rc_command to "zi"
        end
        if zx_rc_command is "hook" then
            set zx_rc_command to "init"
        end
        if zx_rc_command is "help" then
            give back {ok: yes, output: zx_help_text(), exit_code: 0, message: ""}
        end
        if zx_rc_command is "version" then
            give back {ok: yes, output: APP_NAME + " " + APP_VERSION, exit_code: 0, message: ""}
        end
        if zx_rc_command is "init" then
            set zx_rc_shell to zx_get(zx_rc_o, "shell", nothing)
            if zx_rc_shell is nothing and length(zx_rc_args) > 0 then
                set zx_rc_shell to zx_rc_args[0]
            end
            if zx_rc_shell is nothing then
                set zx_rc_shell to SHELL_BASH
            end
            set zx_rc_built to zx_build_shell_hook(zx_rc_shell, {exclusions: zx_rc_exclusions, command: DEFAULT_HOOK_COMMAND})
            if zx_rc_built.ok is no then
                give back {ok: no, output: "", exit_code: 2, message: zx_rc_built.message}
            end
            give back {ok: yes, output: zx_rc_built.script, exit_code: 0, message: ""}
        end
        if zx_rc_command is "add" then
            set zx_rc_target to to_text(path.resolve("."))
            if length(zx_rc_args) > 0 then
                set zx_rc_target to zx_text_or(zx_rc_args[0], zx_rc_target)
            end
            set zx_rc_added to zx_add_persistent(zx_rc_target, {db: zx_rc_db_path, now: zx_rc_now, token: zx_rc_token, exclusions: zx_rc_exclusions, increment: zx_get(zx_rc_o, "score", DEFAULT_SCORE_INCREMENT), resolve: yes})
            if zx_rc_added.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_added.message}
            end
            if zx_rc_added.excluded is yes then
                give back {ok: yes, output: "", exit_code: 0, message: zx_rc_added.message}
            end
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify({path: zx_rc_added.entry.path, rank: zx_rc_added.entry.rank, last_accessed: zx_rc_added.entry.last_accessed, score: zx_rc_added.score}), exit_code: 0, message: zx_rc_added.message}
            end
            give back {ok: yes, output: "", exit_code: 0, message: zx_rc_added.message}
        end
        if zx_rc_command is "remove" then
            set zx_rc_target to to_text(path.resolve("."))
            if length(zx_rc_args) > 0 then
                set zx_rc_target to zx_text_or(zx_rc_args[0], zx_rc_target)
            end
            set zx_rc_removed to zx_remove_persistent(zx_rc_target, {db: zx_rc_db_path, now: zx_rc_now, token: zx_rc_token, resolve: yes})
            if zx_rc_removed.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_removed.message}
            end
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify({path: zx_rc_target, removed: zx_rc_removed.removed, count: length(zx_rc_removed.db.entries)}), exit_code: 0, message: zx_rc_removed.message}
            end
            give back {ok: yes, output: "", exit_code: 0, message: zx_rc_removed.message}
        end
        if zx_rc_command is "import" then
            if length(zx_rc_args) < 1 then
                give back {ok: no, output: "", exit_code: 2, message: "import needs a file"}
            end
            set zx_rc_imported to zx_import_database(zx_rc_args[0], {db: zx_rc_db_path, now: zx_rc_now, token: zx_rc_token})
            if zx_rc_imported.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_imported.message}
            end
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify({imported: zx_rc_imported.imported, path: zx_rc_db_path, message: zx_rc_imported.message}), exit_code: 0, message: zx_rc_imported.message}
            end
            give back {ok: yes, output: "Imported " + to_text(zx_rc_imported.imported) + " entries.", exit_code: 0, message: zx_rc_imported.message}
        end
        if zx_rc_command is "export" then
            if length(zx_rc_args) < 1 then
                give back {ok: no, output: "", exit_code: 2, message: "export needs a file"}
            end
            set zx_rc_opened to zx_open_database(zx_rc_db_path, {now: zx_rc_now, token: zx_rc_token, migrate: yes})
            if zx_rc_opened.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_opened.message}
            end
            set zx_rc_exported to zx_export_database(zx_rc_opened.db, zx_rc_args[0], {token: zx_rc_token})
            if zx_rc_exported.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_exported.message}
            end
            give back {ok: yes, output: "Exported " + to_text(length(zx_rc_opened.db.entries)) + " entries.", exit_code: 0, message: ""}
        end
        if zx_rc_command is "doctor" then
            set zx_rc_opened to zx_open_database(zx_rc_db_path, {now: zx_rc_now, token: zx_rc_token, migrate: yes})
            if zx_rc_opened.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_opened.message}
            end
            set zx_rc_saved to nothing
            if zx_get(zx_rc_o, "rebuild", no) is yes then
                set zx_rc_saved to zx_save_database(zx_rc_opened.db, zx_rc_db_path, {merge: no, backup: yes, token: zx_rc_token, now: zx_rc_now})
            end
            set zx_rc_report to {path: zx_rc_opened.path, entries: length(zx_rc_opened.db.entries), missing: zx_rc_opened.missing, corrupt: zx_rc_opened.corrupt, recovered: zx_rc_opened.recovered, legacy: zx_rc_opened.legacy, migrated: zx_rc_opened.migrated, rebuilt: zx_rc_saved is not nothing, source: zx_rc_opened.source, quarantine: zx_rc_opened.quarantine, message: zx_rc_opened.message}
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify(zx_rc_report), exit_code: 0, message: zx_rc_opened.message}
            end
            give back {ok: yes, output: "Database: " + zx_rc_opened.path + "\nEntries: " + to_text(length(zx_rc_opened.db.entries)) + "\nSource: " + zx_rc_opened.source + "\nCorrupt: " + to_text(zx_rc_opened.corrupt) + "\nRecovered: " + to_text(zx_rc_opened.recovered) + "\nLegacy migrated: " + to_text(zx_rc_opened.migrated), exit_code: 0, message: zx_rc_opened.message}
        end
        if zx_rc_command is "list" then
            set zx_rc_opened to zx_open_database(zx_rc_db_path, {now: zx_rc_now, token: zx_rc_token, migrate: yes})
            if zx_rc_opened.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_opened.message}
            end
            set zx_rc_query to text.join(zx_rc_args, " ")
            set zx_rc_matches to zx_query_entries(zx_rc_opened.db, zx_rc_query, zx_rc_now, {exclusions: zx_rc_exclusions, limit: MAX_SEARCH_RESULTS})
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify(zx_json_entries(zx_rc_matches)), exit_code: 0, message: zx_rc_opened.message}
            end
            set zx_rc_paths to []
            for each zx_rc_match in zx_rc_matches
                set zx_rc_paths to push(zx_rc_paths, zx_rc_match.path)
            end
            give back {ok: yes, output: text.join(zx_rc_paths, "\n"), exit_code: 0, message: zx_rc_opened.message}
        end
        if zx_rc_command is "query" then
            set zx_rc_opened to zx_open_database(zx_rc_db_path, {now: zx_rc_now, token: zx_rc_token, migrate: yes})
            if zx_rc_opened.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_opened.message}
            end
            set zx_rc_query to text.join(zx_rc_args, " ")
            set zx_rc_matches to zx_query_entries(zx_rc_opened.db, zx_rc_query, zx_rc_now, {exclusions: zx_rc_exclusions, limit: MAX_SEARCH_RESULTS})
            if zx_get(zx_rc_o, "list", no) is yes then
                if zx_get(zx_rc_o, "json", no) is yes then
                    give back {ok: yes, output: json.stringify(zx_json_entries(zx_rc_matches)), exit_code: 0, message: zx_rc_opened.message}
                end
                set zx_rc_paths to []
                for each zx_rc_match in zx_rc_matches
                    set zx_rc_paths to push(zx_rc_paths, zx_rc_match.path)
                end
                give back {ok: yes, output: text.join(zx_rc_paths, "\n"), exit_code: 0, message: zx_rc_opened.message}
            end
            if length(zx_rc_matches) is 0 then
                give back {ok: no, output: "", exit_code: 1, message: "no directory matches '" + text.trim(zx_rc_query) + "'"}
            end
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify(zx_json_entries([zx_rc_matches[0]])), exit_code: 0, message: zx_rc_opened.message}
            end
            give back {ok: yes, output: zx_rc_matches[0].path, exit_code: 0, message: zx_rc_opened.message}
        end
        if zx_rc_command is "zi" then
            set zx_rc_opened to zx_open_database(zx_rc_db_path, {now: zx_rc_now, token: zx_rc_token, migrate: yes})
            if zx_rc_opened.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_opened.message}
            end
            set zx_rc_query to text.join(zx_rc_args, " ")
            set zx_rc_keys to zx_get(zx_rc_o, "keys", nothing)
            set zx_rc_pick to zx_get(zx_rc_o, "pick_index", nothing)
            set zx_rc_selected to zx_interactive_select(zx_rc_opened.db, zx_rc_query, zx_rc_keys, zx_rc_now, {exclusions: zx_rc_exclusions, pick_index: zx_rc_pick})
            if zx_rc_keys is nothing and zx_rc_pick is nothing then
                if length(zx_rc_selected.matches) is 0 then
                    give back {ok: no, output: "", exit_code: 1, message: "no directory matches '" + text.trim(zx_rc_query) + "'"}
                end
                set zx_rc_state to zx_picker_line_mode(zx_rc_selected.state)
                set zx_rc_selected to {ok: zx_rc_state.selected is not nothing, selected: zx_rc_state.selected, cancelled: zx_rc_state.cancelled, query: zx_rc_state.query, matches: zx_rc_state.filtered, state: zx_rc_state, message: zx_rc_state.message}
            end
            if zx_rc_selected.ok is no then
                give back {ok: no, output: "", exit_code: 1, message: zx_rc_selected.message}
            end
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify({path: zx_rc_selected.selected, query: zx_rc_selected.query}), exit_code: 0, message: zx_rc_opened.message}
            end
            give back {ok: yes, output: zx_rc_selected.selected, exit_code: 0, message: zx_rc_opened.message}
        end
        give back {ok: no, output: "", exit_code: 2, message: "unknown command: " + zx_rc_command}
    end
    to zx_main(zx_mn_argv)
        set zx_mn_options to zx_parse_args(zx_mn_argv)
        set zx_mn_result to zx_run_cli(zx_mn_options)
        if zx_mn_result.output is not "" then
            say zx_mn_result.output
        end
        if zx_mn_result.ok is no and zx_mn_result.message is not "" then
            console.error("Error: " + zx_mn_result.message)
        else if zx_mn_result.ok is yes and zx_mn_result.message is not "" then
            console.error("Warning: " + zx_mn_result.message)
        end
        give back zx_mn_result
    end

    // ---- Friendly public wrappers ----------------------------------------
    to add_visit(zx_p1, zx_p2, zx_p3, zx_p4)
        give back zx_add_visit(zx_p1, zx_p2, zx_p3, zx_p4)
    end
    to add_persistent(zx_p1, zx_p2)
        give back zx_add_persistent(zx_p1, zx_p2)
    end
    to remove_persistent(zx_p1, zx_p2)
        give back zx_remove_persistent(zx_p1, zx_p2)
    end
    to frecency(zx_p1, zx_p2)
        give back zx_frecency(zx_p1, zx_p2)
    end
    to query_entries(zx_p1, zx_p2, zx_p3, zx_p4)
        give back zx_query_entries(zx_p1, zx_p2, zx_p3, zx_p4)
    end
    to resolve_query(zx_p1, zx_p2, zx_p3, zx_p4)
        give back zx_resolve_query(zx_p1, zx_p2, zx_p3, zx_p4)
    end
    to interactive_select(zx_p1, zx_p2, zx_p3, zx_p4, zx_p5)
        give back zx_interactive_select(zx_p1, zx_p2, zx_p3, zx_p4, zx_p5)
    end
    to shell_hook(zx_p1, zx_p2)
        give back zx_shell_hook(zx_p1, zx_p2)
    end
    to build_shell_hook(zx_p1, zx_p2)
        give back zx_build_shell_hook(zx_p1, zx_p2)
    end
    to is_excluded(zx_p1, zx_p2)
        give back zx_excluded(zx_p1, zx_p2)
    end
    to glob_match(zx_p1, zx_p2)
        give back zx_glob_match(zx_p1, zx_p2)
    end
    to format_database(zx_p1)
        give back zx_format_database(zx_p1)
    end
    to parse_database(zx_p1, zx_p2)
        give back zx_parse_database(zx_p1, zx_p2)
    end
    to load_database(zx_p1)
        give back zx_load_database(zx_p1)
    end
    to save_database(zx_p1, zx_p2, zx_p3)
        give back zx_save_database(zx_p1, zx_p2, zx_p3)
    end
    to open_database(zx_p1, zx_p2)
        give back zx_open_database(zx_p1, zx_p2)
    end
    to import_database(zx_p1, zx_p2)
        give back zx_import_database(zx_p1, zx_p2)
    end
    to export_database(zx_p1, zx_p2, zx_p3)
        give back zx_export_database(zx_p1, zx_p2, zx_p3)
    end
    to main(zx_p1)
        give back zx_main(zx_p1)
    end
    export all
end
