// Offline tldr cheatsheet browser core.
//
// The index is built from bundled Markdown pages, cached as checksummed JSON,
// and swapped into place with a temporary-file rename. Page variants are keyed
// by command, platform and language so lookup is deterministic. Rendering is
// plain text unless the caller explicitly enables ANSI color.
module Tldr
    constant APP_NAME to "app-tldr"
    constant APP_VERSION to "0.1.0"
    constant INDEX_VERSION to 2
    constant DEFAULT_PAGES to "pages"
    constant DEFAULT_CACHE to ".tldr.index"
    constant BACKUP_SUFFIX to ".bak"
    constant MAX_INDEX_BYTES to 8000000
    constant MAX_PAGE_BYTES to 1048576
    constant MAX_WALK_DEPTH to 16
    constant MAX_WALK_DIRECTORIES to 4096
    constant MAX_WALK_FILES to 50000
    constant MAX_LIMIT_DIGITS to 12
    constant MAX_DIRECTORY_ENTRIES to 4096
    constant MAX_QUERY_CHARS to 4096
    constant MAX_TOKEN_CHARS to 128
    constant BYTE_COUNT_CHUNK to 65536
    constant UNSAFE_CONTROL_PATTERN to "[\u0000-\u0008\u000b-\u001f\u007f\u0080-\u009f]"
    constant NUL_BYTE to bytes.text([0])
    constant ESC to bytes.text([27])
    to is_not_empty(ine_value)
        give back ine_value is not ""
    end
    to is_digits(idg_value)
        give back regex.is_match(idg_value, "^[0-9]+$")
    end
    to text_or(tor_value, tor_fallback)
        if is_text(tor_value) then
            give back tor_value
        end
        give back tor_fallback
    end
    to number_or(nor_value, nor_fallback)
        if is_number(nor_value) then
            give back nor_value
        end
        give back nor_fallback
    end
    to record_get(record, name, fallback)
        if not is_record(record) then
            give back fallback
        end
        for each key in keys(record)
            if key is name then
                set found to collections.field(record, key)
                if found is not nothing then
                    give back found
                end
                give back fallback
            end
        end
        give back fallback
    end
    to clamp(clp_value, clp_low, clp_high)
        if clp_value < clp_low then
            give back clp_low
        end
        if clp_value > clp_high then
            give back clp_high
        end
        give back clp_value
    end
    to char_at(cha_value, cha_index)
        if cha_index < 0 or cha_index >= length(cha_value) then
            give back ""
        end
        give back text.slice(cha_value, cha_index, 1)
    end
    to starts_at(sta_value, sta_index, sta_prefix)
        if sta_index < 0 or sta_index >= length(sta_value) then
            give back no
        end
        if length(sta_prefix) is 0 then
            give back no
        end
        if length(sta_value) - sta_index < length(sta_prefix) then
            give back no
        end
        give back text.starts_with(text.slice(sta_value, sta_index, length(sta_prefix)), sta_prefix)
    end
    to split_lines(spl_value)
        if spl_value is "" then
            give back []
        end
        give back text.split(spl_value, "\n")
    end
    to split_path_segments(seg_value)
        set seg_clean to text.replace(seg_value, "\\", "/")
        set seg_raw to text.split(seg_clean, "/")
        set seg_out to []
        for each seg_part in seg_raw
            if seg_part is not "" and seg_part is not "." and seg_part is not ".." then
                set seg_out to push(seg_out, seg_part)
            end
        end
        give back seg_out
    end
    to utf8_byte_length(ubl_value)
        if not is_text(ubl_value) then
            set ubl_value to to_text(ubl_value)
        end
        set ubl_total to 0
        set ubl_index to 0
        set ubl_size to length(ubl_value)
        while ubl_index < ubl_size
            set ubl_take to ubl_size - ubl_index
            if ubl_take > BYTE_COUNT_CHUNK then
                set ubl_take to BYTE_COUNT_CHUNK
            end
            set ubl_chunk to text.slice(ubl_value, ubl_index, ubl_take)
            set ubl_total to ubl_total + length(bytes.from_text(ubl_chunk))
            set ubl_index to ubl_index + ubl_take
        end
        give back ubl_total
    end
    to sanitize_token(stk_value)
        if not is_text(stk_value) then
            set stk_value to to_text(stk_value)
        end
        set stk_clean to regex.replace(stk_value, "[^A-Za-z0-9-]", "")
        if length(stk_clean) > MAX_TOKEN_CHARS then
            set stk_clean to text.slice(stk_clean, 0, MAX_TOKEN_CHARS)
        end
        if stk_clean is "" then
            give back "token"
        end
        give back stk_clean
    end
    to sanitize_text(snt_value)
        if not is_text(snt_value) then
            set snt_value to to_text(snt_value)
        end
        give back regex.replace(snt_value, UNSAFE_CONTROL_PATTERN, "?")
    end
    to canonical_root(cnr_value)
        if not is_text(cnr_value) then
            give back to_text(cnr_value)
        end
        try
            give back to_text(path.resolve(cnr_value))
        catch error
            give back cnr_value
        end
    end
    to is_directory(isd_path)
        if not is_text(isd_path) then
            give back no
        end
        if files.exists(isd_path) is no then
            give back no
        end
        try
            if is_list(path.list(isd_path)) then
                give back yes
            end
        catch error
            give back no
        end
        give back no
    end
    to is_directory_symlink(dsl_path)
        set dsl_text to to_text(dsl_path)
        set dsl_name to path.filename(dsl_text)
        if dsl_name is nothing then
            give back no
        end
        set dsl_parent to path.parent(dsl_text)
        if dsl_parent is nothing then
            give back no
        end
        if files.exists(dsl_text) is no then
            give back no
        end
        set dsl_link_list to ""
        set dsl_real_list to ""
        try
            set dsl_link_list to text.join(path.list(dsl_text + "/.."), "\n")
            set dsl_real_list to text.join(path.list(to_text(dsl_parent)), "\n")
        catch error
            give back no
        end
        if dsl_link_list is dsl_real_list then
            give back no
        end
        give back yes
    end
    to list_concat(lct_left, lct_right)
        set lct_out to []
        if is_list(lct_left) then
            for each lct_item in lct_left
                set lct_out to push(lct_out, lct_item)
            end
        end
        if is_list(lct_right) then
            for each lct_item in lct_right
                set lct_out to push(lct_out, lct_item)
            end
        end
        give back lct_out
    end
    to remove_file_quiet(rmf_path)
        if not is_text(rmf_path) then
            give back nothing
        end
        if text.trim(rmf_path) is "" then
            give back nothing
        end
        if files.exists(rmf_path) is no then
            give back nothing
        end
        try
            files.delete(rmf_path)
        catch error
            give back nothing
        end
        give back nothing
    end
    // ---- Variant names ---------------------------------------------------
    to known_languages()
        give back ["en", "fr", "es", "de", "pt", "it", "ja", "ko", "zh", "ru", "pl", "nl", "tr", "hi", "id", "sv", "cs", "uk", "vi", "fa", "ar", "th", "el", "he", "ro", "hu", "fi", "da", "no", "sk", "bg", "hr", "sr", "ca", "et", "lt", "lv", "sl", "ms", "tl", "bn", "ta", "te", "ur", "sw", "af", "sq", "mk", "be", "kk", "az", "hy", "ka"]
    end
    to is_known_language(ikl_value)
        set ikl_clean to text.lowercase(text.trim(ikl_value))
        for each ikl_language in known_languages()
            if ikl_language is ikl_clean then
                give back yes
            end
        end
        give back no
    end
    to is_language_suffix(ils_value)
        set ils_clean to text.lowercase(text.trim(ils_value))
        if is_known_language(ils_clean) then
            give back yes
        end
        if regex.is_match(ils_clean, "^[a-z]{2}[-_][a-z]{2}$") then
            give back yes
        end
        give back no
    end
    to normalize_language(nlg_value)
        set nlg_clean to text.lowercase(text.trim(text_or(nlg_value, "en")))
        if nlg_clean is "" then
            give back "en"
        end
        if nlg_clean is "english" then
            give back "en"
        end
        if nlg_clean is "french" then
            give back "fr"
        end
        if nlg_clean is "german" then
            give back "de"
        end
        if nlg_clean is "spanish" then
            give back "es"
        end
        if nlg_clean is "portuguese" then
            give back "pt"
        end
        if nlg_clean is "italian" then
            give back "it"
        end
        set nlg_clean to text.replace(nlg_clean, "-", "_")
        give back nlg_clean
    end
    to base_language(bsl_value)
        set bsl_clean to normalize_language(bsl_value)
        set bsl_cut to text.index_of(bsl_clean, "_")
        if bsl_cut is nothing then
            give back bsl_clean
        end
        if bsl_cut <= 0 then
            give back bsl_clean
        end
        give back text.slice(bsl_clean, 0, bsl_cut)
    end
    to language_candidates(lgc_value)
        set lgc_primary to normalize_language(lgc_value)
        set lgc_out to [lgc_primary]
        set lgc_base to base_language(lgc_primary)
        if lgc_base is not lgc_primary then
            set lgc_out to push(lgc_out, lgc_base)
        end
        if contains(lgc_out, "en") is no then
            set lgc_out to push(lgc_out, "en")
        end
        give back lgc_out
    end
    to normalize_platform(npl_value)
        set npl_clean to text.lowercase(text.trim(text_or(npl_value, "common")))
        if npl_clean is "" then
            give back "common"
        end
        if npl_clean is "macos" or npl_clean is "mac" or npl_clean is "darwin" or npl_clean is "os x" then
            give back "osx"
        end
        if npl_clean is "win" or npl_clean is "win32" or npl_clean is "win64" then
            give back "windows"
        end
        if npl_clean is "solaris" then
            give back "sunos"
        end
        if npl_clean is "gnu/linux" or npl_clean is "linux-gnu" then
            give back "linux"
        end
        give back npl_clean
    end
    to platform_rank(prk_value)
        set prk_clean to normalize_platform(prk_value)
        set prk_order to ["common", "linux", "osx", "windows", "android", "freebsd", "openbsd", "netbsd", "sunos", "aix"]
        set prk_index to 0
        while prk_index < length(prk_order)
            if prk_order[prk_index] is prk_clean then
                give back prk_index
            end
            set prk_index to prk_index + 1
        end
        give back length(prk_order)
    end
    to parse_identity(pid_relative)
        set pid_segments to split_path_segments(pid_relative)
        if length(pid_segments) is 0 then
            give back {command: "", platform: "common", language: "en", source: pid_relative}
        end
        set pid_file to pid_segments[length(pid_segments) - 1]
        set pid_platform to "common"
        set pid_language to "en"
        set pid_index to 0
        while pid_index < length(pid_segments) - 1
            set pid_segment to pid_segments[pid_index]
            set pid_lower to text.lowercase(text.trim(pid_segment))
            if text.starts_with(pid_lower, "pages.") then
                set pid_language to normalize_language(text.slice(pid_lower, 6, length(pid_lower) - 6))
            else if is_known_language(pid_lower) then
                set pid_language to normalize_language(pid_lower)
            else if pid_lower is not "" and text.starts_with(pid_lower, ".") is no then
                set pid_platform to normalize_platform(pid_lower)
            end
            set pid_index to pid_index + 1
        end
        set pid_stem to pid_file
        if text.ends_with(text.lowercase(pid_file), ".md") then
            set pid_stem to text.slice(pid_file, 0, length(pid_file) - 3)
        end
        set pid_command to pid_stem
        set pid_dot to text.index_of(pid_stem, ".")
        if pid_dot is not nothing then
            if pid_dot > 0 then
                set pid_suffix to text.lowercase(text.slice(pid_stem, pid_dot + 1, length(pid_stem) - pid_dot - 1))
                if is_language_suffix(pid_suffix) then
                    set pid_command to text.slice(pid_stem, 0, pid_dot)
                    set pid_language to normalize_language(pid_suffix)
                end
            end
        end
        give back {command: sanitize_text(text.lowercase(text.trim(pid_command))), platform: sanitize_text(pid_platform), language: sanitize_text(pid_language), source: sanitize_text(pid_relative)}
    end
    // ---- Markdown pages --------------------------------------------------
    to strip_code_span(scs_value)
        set scs_clean to text.trim(scs_value)
        if length(scs_clean) < 2 then
            give back scs_clean
        end
        if text.starts_with(scs_clean, "`") and text.ends_with(scs_clean, "`") then
            give back text.slice(scs_clean, 1, length(scs_clean) - 2)
        end
        give back scs_clean
    end
    to parse_page(ppg_markdown, ppg_meta)
        set ppg_lines to split_lines(ppg_markdown)
        set ppg_title to record_get(ppg_meta, "command", "")
        set ppg_descriptions to []
        set ppg_examples to []
        set ppg_index to 0
        while ppg_index < length(ppg_lines)
            set ppg_trimmed to text.trim(ppg_lines[ppg_index])
            if text.starts_with(ppg_trimmed, "# ") then
                set ppg_title to sanitize_text(text.trim(text.slice(ppg_trimmed, 2, length(ppg_trimmed) - 2)))
            else if text.starts_with(ppg_trimmed, "> ") then
                set ppg_descriptions to push(ppg_descriptions, sanitize_text(text.trim(text.slice(ppg_trimmed, 2, length(ppg_trimmed) - 2))))
            else if text.starts_with(ppg_trimmed, "- ") then
                set ppg_description to sanitize_text(text.trim(text.slice(ppg_trimmed, 2, length(ppg_trimmed) - 2)))
                set ppg_look to ppg_index + 1
                while ppg_look < length(ppg_lines) and text.trim(ppg_lines[ppg_look]) is ""
                    set ppg_look to ppg_look + 1
                end
                if ppg_look < length(ppg_lines) then
                    set ppg_code to text.trim(ppg_lines[ppg_look])
                    if text.starts_with(ppg_code, "`") then
                        set ppg_examples to push(ppg_examples, {description: ppg_description, command: sanitize_text(strip_code_span(ppg_code))})
                        set ppg_index to ppg_look
                    end
                end
            end
            set ppg_index to ppg_index + 1
        end
        give back {command: sanitize_text(record_get(ppg_meta, "command", "")), platform: sanitize_text(record_get(ppg_meta, "platform", "common")), language: sanitize_text(record_get(ppg_meta, "language", "en")), source: sanitize_text(record_get(ppg_meta, "source", "")), title: ppg_title, description: sanitize_text(text.join(ppg_descriptions, " ")), examples: ppg_examples}
    end
    to read_text_status(rts_path)
        if not is_text(rts_path) then
            give back {ok: no, text: "", message: "no path given"}
        end
        if text.trim(rts_path) is "" then
            give back {ok: no, text: "", message: "no path given"}
        end
        if files.exists(rts_path) is no then
            give back {ok: no, text: "", message: sanitize_text("file not found: " + rts_path)}
        end
        try
            set rts_text to files.read(rts_path)
        catch error of Error rts_problem
            give back {ok: no, text: "", message: sanitize_text("cannot read " + rts_path + ": " + rts_problem.message)}
        end
        give back {ok: yes, text: rts_text, message: ""}
    end
    to walk_limits()
        give back {directories: MAX_WALK_DIRECTORIES, depth: MAX_WALK_DEPTH, files: MAX_WALK_FILES, entries: MAX_WALK_FILES, directory_entries: MAX_DIRECTORY_ENTRIES, index_bytes: MAX_INDEX_BYTES}
    end
    to walk_pages(wlk_root, wlk_start, wlk_depth)
        give back walk_pages_with(wlk_root, wlk_start, wlk_depth, walk_limits())
    end
    to walk_pages_with(wlk_root, wlk_start, wlk_depth, wlk_limits)
        set wlk_max_directories to record_get(wlk_limits, "directories", MAX_WALK_DIRECTORIES)
        set wlk_max_depth to record_get(wlk_limits, "depth", MAX_WALK_DEPTH)
        set wlk_max_files to record_get(wlk_limits, "files", MAX_WALK_FILES)
        set wlk_max_entries to record_get(wlk_limits, "entries", MAX_WALK_FILES)
        set wlk_max_directory_entries to record_get(wlk_limits, "directory_entries", MAX_DIRECTORY_ENTRIES)
        set wlk_max_index_bytes to record_get(wlk_limits, "index_bytes", MAX_INDEX_BYTES)
        set wlk_pages to []
        set wlk_errors to []
        set wlk_queue to [{relative: wlk_start, depth: wlk_depth, signatures: []}]
        set wlk_queue_index to 0
        set wlk_directories to 0
        set wlk_files to 0
        set wlk_entries_total to 0
        set wlk_total_bytes to 0
        while wlk_queue_index < length(wlk_queue)
            set wlk_frame to wlk_queue[wlk_queue_index]
            set wlk_queue_index to wlk_queue_index + 1
            set wlk_relative to wlk_frame.relative
            if wlk_directories >= wlk_max_directories then
                set wlk_errors to push(wlk_errors, {path: wlk_relative, message: "maximum directory budget reached"})
                set wlk_queue_index to length(wlk_queue)
            else if wlk_frame.depth > wlk_max_depth then
                set wlk_errors to push(wlk_errors, {path: wlk_relative, message: "maximum walk depth exceeded"})
            else
                set wlk_directories to wlk_directories + 1
                set wlk_directory to wlk_root
                if wlk_relative is not "" then
                    set wlk_directory to to_text(path.join(wlk_root, wlk_relative))
                end
                if is_directory_symlink(wlk_directory) is yes then
                    set wlk_errors to push(wlk_errors, {path: wlk_directory, message: "symlinked directories are not followed"})
                else
                    set wlk_entries to []
                    try
                        set wlk_entries to path.list(wlk_directory)
                    catch error of Error wlk_problem
                        set wlk_errors to push(wlk_errors, {path: wlk_directory, message: wlk_problem.message})
                        set wlk_entries to []
                    end
                    set wlk_signature to text.join(sort(wlk_entries), NUL_BYTE)
                    if contains(wlk_frame.signatures, wlk_signature) is yes then
                        set wlk_errors to push(wlk_errors, {path: wlk_directory, message: "directory cycle detected"})
                    else
                        set wlk_next_signatures to push(wlk_frame.signatures, wlk_signature)
                        set wlk_directory_entries to 0
                        for each wlk_entry in wlk_entries
                            set wlk_directory_entries to wlk_directory_entries + 1
                            set wlk_entries_total to wlk_entries_total + 1
                            if wlk_directory_entries > wlk_max_directory_entries then
                                set wlk_errors to push(wlk_errors, {path: wlk_directory, message: "maximum directory entry budget reached"})
                                set wlk_queue_index to length(wlk_queue)
                                break
                            end
                            if wlk_entries_total > wlk_max_entries then
                                set wlk_errors to push(wlk_errors, {path: wlk_directory, message: "maximum walk entry budget reached"})
                                set wlk_queue_index to length(wlk_queue)
                                break
                            end
                            if wlk_files >= wlk_max_files then
                                set wlk_errors to push(wlk_errors, {path: wlk_directory, message: "maximum file budget reached"})
                                set wlk_queue_index to length(wlk_queue)
                                break
                            end
                            if text.starts_with(wlk_entry, ".") is no then
                                set wlk_child_relative to wlk_entry
                                if wlk_relative is not "" then
                                    set wlk_child_relative to wlk_relative + "/" + wlk_entry
                                end
                                set wlk_child_path to to_text(path.join(wlk_root, wlk_child_relative))
                                set wlk_is_directory to no
                                try
                                    set wlk_is_directory to path.list(wlk_child_path) is not nothing
                                catch error
                                    set wlk_is_directory to no
                                end
                                if wlk_is_directory is yes then
                                    if is_directory_symlink(wlk_child_path) is yes then
                                        set wlk_errors to push(wlk_errors, {path: wlk_child_path, message: "symlinked directories are not followed"})
                                    else if wlk_frame.depth + 1 > wlk_max_depth then
                                        set wlk_errors to push(wlk_errors, {path: wlk_child_path, message: "maximum walk depth exceeded"})
                                    else if length(wlk_queue) >= wlk_max_directories then
                                        set wlk_errors to push(wlk_errors, {path: wlk_child_path, message: "maximum directory budget reached"})
                                        set wlk_queue_index to length(wlk_queue)
                                        break
                                    else
                                        set wlk_queue to push(wlk_queue, {relative: wlk_child_relative, depth: wlk_frame.depth + 1, signatures: wlk_next_signatures})
                                    end
                                else if text.ends_with(text.lowercase(wlk_entry), ".md") then
                                    set wlk_files to wlk_files + 1
                                    set wlk_read to read_text_status(wlk_child_path)
                                    if wlk_read.ok is yes then
                                        if utf8_byte_length(wlk_read.text) > MAX_PAGE_BYTES then
                                            set wlk_errors to push(wlk_errors, {path: wlk_child_path, message: "page exceeds " + to_text(MAX_PAGE_BYTES) + " byte limit"})
                                        else
                                            set wlk_identity to parse_identity(wlk_child_relative)
                                            set wlk_page to parse_page(wlk_read.text, wlk_identity)
                                            set wlk_page_bytes to utf8_byte_length(json.stringify(wlk_page))
                                            if wlk_total_bytes + wlk_page_bytes > wlk_max_index_bytes then
                                                set wlk_errors to push(wlk_errors, {path: wlk_child_path, message: "index exceeds " + to_text(wlk_max_index_bytes) + " byte limit"})
                                                set wlk_queue_index to length(wlk_queue)
                                                break
                                            end
                                            set wlk_total_bytes to wlk_total_bytes + wlk_page_bytes
                                            set wlk_pages to push(wlk_pages, wlk_page)
                                        end
                                    else
                                        set wlk_errors to push(wlk_errors, {path: wlk_child_path, message: wlk_read.message})
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        give back {pages: wlk_pages, errors: wlk_errors}
    end
    to describe_errors(des_errors)
        if length(des_errors) is 0 then
            give back ""
        end
        set des_first to des_errors[0]
        give back sanitize_text(to_text(length(des_errors)) + " error(s): " + record_get(des_first, "path", "") + ": " + record_get(des_first, "message", ""))
    end
    to sort_pages(srt_pages)
        set srt_ordered to sort(srt_pages, "source")
        set srt_ordered to sort(srt_ordered, "language")
        set srt_ordered to sort(srt_ordered, "platform")
        set srt_ordered to sort(srt_ordered, "command")
        give back srt_ordered
    end
    to build_index(bld_root)
        set bld_pages to []
        set bld_errors to []
        if files.exists(bld_root) is no then
            give back {ok: no, payload: nothing, pages: [], errors: [{path: bld_root, message: "pages directory not found"}], message: "pages directory not found: " + sanitize_text(bld_root)}
        end
        if is_directory(bld_root) is no then
            give back {ok: no, payload: nothing, pages: [], errors: [{path: bld_root, message: "pages path is not a directory"}], message: "pages path is not a directory: " + sanitize_text(bld_root)}
        end
        set bld_walked to walk_pages(bld_root, "", 0)
        set bld_pages to sort_pages(bld_walked.pages)
        set bld_errors to bld_walked.errors
        set bld_payload to {version: INDEX_VERSION, app: APP_NAME, app_version: APP_VERSION, generated_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S"), epoch: time.now().seconds, root: canonical_root(bld_root), count: length(bld_pages), pages: bld_pages}
        if length(bld_errors) is 0 and utf8_byte_length(json.stringify(bld_payload)) > MAX_INDEX_BYTES then
            set bld_errors to push(bld_errors, {path: bld_root, message: "index exceeds " + to_text(MAX_INDEX_BYTES) + " byte limit"})
        end
        if length(bld_errors) > 0 then
            give back {ok: no, payload: bld_payload, pages: bld_pages, errors: bld_errors, message: "page walk failed with " + describe_errors(bld_errors)}
        end
        give back {ok: yes, payload: bld_payload, pages: bld_pages, errors: bld_errors, message: ""}
    end
    // ---- Checksummed cache ----------------------------------------------
    to format_index(fmt_payload)
        set fmt_body to json.stringify(fmt_payload)
        give back hash_sha256(fmt_body) + " " + fmt_body + "\n"
    end
    to page_valid(pgv_page)
        if not is_record(pgv_page) then
            give back no
        end
        if not is_text(record_get(pgv_page, "command", nothing)) then
            give back no
        end
        if text.trim(record_get(pgv_page, "command", "")) is "" then
            give back no
        end
        if not is_text(record_get(pgv_page, "platform", nothing)) then
            give back no
        end
        if not is_text(record_get(pgv_page, "language", nothing)) then
            give back no
        end
        if not is_text(record_get(pgv_page, "source", nothing)) then
            give back no
        end
        if not is_text(record_get(pgv_page, "title", nothing)) then
            give back no
        end
        if not is_text(record_get(pgv_page, "description", nothing)) then
            give back no
        end
        if not is_list(record_get(pgv_page, "examples", nothing)) then
            give back no
        end
        for each pgv_example in record_get(pgv_page, "examples", [])
            if not is_record(pgv_example) then
                give back no
            end
            if not is_text(record_get(pgv_example, "command", nothing)) then
                give back no
            end
            if not is_text(record_get(pgv_example, "description", nothing)) then
                give back no
            end
        end
        give back yes
    end
    to index_valid(ixv_payload)
        if not is_record(ixv_payload) then
            give back no
        end
        if record_get(ixv_payload, "version", nothing) is not INDEX_VERSION then
            give back no
        end
        if record_get(ixv_payload, "app", nothing) is not APP_NAME then
            give back no
        end
        if not is_text(record_get(ixv_payload, "root", nothing)) then
            give back no
        end
        if text.trim(record_get(ixv_payload, "root", "")) is "" then
            give back no
        end
        if not is_text(record_get(ixv_payload, "app_version", nothing)) then
            give back no
        end
        if not is_text(record_get(ixv_payload, "generated_at", nothing)) then
            give back no
        end
        if not is_number(record_get(ixv_payload, "epoch", nothing)) then
            give back no
        end
        if not is_number(record_get(ixv_payload, "count", nothing)) then
            give back no
        end
        if record_get(ixv_payload, "count", 0) < 0 then
            give back no
        end
        set ixv_pages to record_get(ixv_payload, "pages", nothing)
        if not is_list(ixv_pages) then
            give back no
        end
        if record_get(ixv_payload, "count", 0) is not length(ixv_pages) then
            give back no
        end
        for each ixv_page in ixv_pages
            if page_valid(ixv_page) is no then
                give back no
            end
        end
        give back yes
    end
    to sanitize_page(snp_page)
        set snp_examples to []
        for each snp_example in record_get(snp_page, "examples", [])
            if is_record(snp_example) then
                set snp_examples to push(snp_examples, {description: sanitize_text(record_get(snp_example, "description", "")), command: sanitize_text(record_get(snp_example, "command", ""))})
            end
        end
        give back {command: sanitize_text(record_get(snp_page, "command", "")), platform: sanitize_text(record_get(snp_page, "platform", "common")), language: sanitize_text(record_get(snp_page, "language", "en")), source: sanitize_text(record_get(snp_page, "source", "")), title: sanitize_text(record_get(snp_page, "title", "")), description: sanitize_text(record_get(snp_page, "description", "")), examples: snp_examples}
    end
    to sanitize_pages(snps_pages)
        set snps_out to []
        for each snps_page in snps_pages
            if is_record(snps_page) then
                set snps_out to push(snps_out, sanitize_page(snps_page))
            end
        end
        give back snps_out
    end
    to sanitize_payload(snp_payload)
        set snp_pages to sanitize_pages(record_get(snp_payload, "pages", []))
        give back {version: record_get(snp_payload, "version", INDEX_VERSION), app: record_get(snp_payload, "app", APP_NAME), app_version: record_get(snp_payload, "app_version", APP_VERSION), generated_at: sanitize_text(record_get(snp_payload, "generated_at", "")), epoch: record_get(snp_payload, "epoch", 0), root: sanitize_text(record_get(snp_payload, "root", "")), count: length(snp_pages), pages: snp_pages}
    end
    to constant_time_text_equal(cte_left, cte_right)
        if not is_text(cte_left) or not is_text(cte_right) then
            give back no
        end
        set cte_left_bytes to bytes.from_text(cte_left)
        set cte_right_bytes to bytes.from_text(cte_right)
        if length(cte_left_bytes) is not length(cte_right_bytes) then
            give back no
        end
        set cte_diff to 0
        set cte_i to 0
        while cte_i < length(cte_left_bytes)
            set cte_diff to cte_diff + abs(cte_left_bytes[cte_i] - cte_right_bytes[cte_i])
            set cte_i to cte_i + 1
        end
        if cte_diff is 0 then
            give back yes
        end
        give back no
    end
    to load_index_payload(lip_text)
        if not is_text(lip_text) then
            give back {ok: no, payload: nothing, message: "index is empty"}
        end
        if text.trim(lip_text) is "" then
            give back {ok: no, payload: nothing, message: "index is empty"}
        end
        if utf8_byte_length(lip_text) > MAX_INDEX_BYTES then
            give back {ok: no, payload: nothing, message: "index is too large"}
        end
        set lip_lines to split_lines(lip_text)
        if length(lip_lines) is 0 then
            give back {ok: no, payload: nothing, message: "index is empty"}
        end
        set lip_line to lip_lines[0]
        set lip_separator to text.index_of(lip_line, " ")
        if lip_separator is nothing or lip_separator is 0 then
            give back {ok: no, payload: nothing, message: "index has no checksum"}
        end
        set lip_checksum to text.slice(lip_line, 0, lip_separator)
        set lip_body to text.slice(lip_line, lip_separator + 1, length(lip_line) - lip_separator - 1)
        if constant_time_text_equal(hash_sha256(lip_body), lip_checksum) is no then
            give back {ok: no, payload: nothing, message: "index checksum mismatch"}
        end
        set lip_index to 1
        while lip_index < length(lip_lines)
            if text.trim(lip_lines[lip_index]) is not "" then
                give back {ok: no, payload: nothing, message: "index has trailing data"}
            end
            set lip_index to lip_index + 1
        end
        set lip_payload to nothing
        try
            set lip_payload to json.parse(lip_body)
        catch error
            give back {ok: no, payload: nothing, message: "index is not valid JSON"}
        end
        if index_valid(lip_payload) is no then
            give back {ok: no, payload: nothing, message: "index is not valid app-tldr state"}
        end
        give back {ok: yes, payload: sanitize_payload(lip_payload), message: ""}
    end
    to read_index(rdi_path)
        set rdi_read to read_text_status(rdi_path)
        if rdi_read.ok is no then
            give back {ok: no, payload: nothing, message: rdi_read.message}
        end
        give back load_index_payload(rdi_read.text)
    end
    to unique_token(uni_value)
        give back to_text(time.now().seconds) + "-" + uuid.generate()
    end
    to write_index_atomic(wia_path, wia_payload, wia_token)
        set wia_token to sanitize_token(wia_token)
        if not is_text(wia_path) or text.trim(wia_path) is "" then
            give back {ok: no, message: "no cache path given", backup: ""}
        end
        if index_valid(wia_payload) is no then
            give back {ok: no, message: "refusing to write an invalid index", backup: ""}
        end
        set wia_text to format_index(wia_payload)
        if utf8_byte_length(wia_text) > MAX_INDEX_BYTES then
            give back {ok: no, message: "index is too large to write", backup: ""}
        end
        set wia_temp to wia_path + ".tmp." + wia_token
        set wia_backup to wia_path + BACKUP_SUFFIX
        set wia_backup_temp to wia_backup + ".tmp." + wia_token
        set wia_wrote_backup to no
        remove_file_quiet(wia_temp)
        remove_file_quiet(wia_backup_temp)
        try
            if files.exists(wia_path) is yes then
                set wia_existing to read_index(wia_path)
                if wia_existing.ok is yes then
                    files.write(wia_backup_temp, format_index(wia_existing.payload))
                    files.rename(wia_backup_temp, wia_backup)
                    set wia_wrote_backup to yes
                end
            end
            files.write(wia_temp, wia_text)
            files.rename(wia_temp, wia_path)
        catch error of Error wia_problem
            remove_file_quiet(wia_temp)
            remove_file_quiet(wia_backup_temp)
            give back {ok: no, message: sanitize_text("cannot write index " + wia_path + ": " + wia_problem.message), backup: ""}
        end
        give back {ok: yes, message: "", backup: wia_backup, wrote_backup: wia_wrote_backup}
    end
    to quarantine_index(qti_path, qti_token)
        set qti_token to sanitize_token(qti_token)
        if files.exists(qti_path) is no then
            give back ""
        end
        set qti_target to qti_path + ".corrupt." + qti_token
        try
            files.rename(qti_path, qti_target)
        catch error
            give back ""
        end
        give back qti_target
    end
    to load_or_rebuild_index(lrb_path, lrb_root, lrb_options)
        set lrb_token to sanitize_token(record_get(lrb_options, "token", unique_token("")))
        set lrb_force to record_get(lrb_options, "rebuild", no)
        set lrb_recovered to no
        set lrb_quarantine to ""
        set lrb_message to ""
        if files.exists(lrb_root) is no then
            give back {ok: no, payload: nothing, pages: [], rebuilt: no, recovered: no, backup: "", source: "", message: "pages directory not found: " + sanitize_text(lrb_root)}
        end
        if is_directory(lrb_root) is no then
            give back {ok: no, payload: nothing, pages: [], rebuilt: no, recovered: no, backup: "", source: "", message: "pages path is not a directory: " + sanitize_text(lrb_root)}
        end
        set lrb_canonical to canonical_root(lrb_root)
        if files.exists(lrb_path) is yes and lrb_force is no then
            set lrb_loaded to read_index(lrb_path)
            if lrb_loaded.ok is yes and record_get(lrb_loaded.payload, "root", "") is lrb_canonical then
                give back {ok: yes, payload: lrb_loaded.payload, pages: record_get(lrb_loaded.payload, "pages", []), rebuilt: no, recovered: no, backup: "", source: "cache", message: ""}
            end
            if lrb_loaded.ok is no then
                set lrb_recovered to yes
                set lrb_message to lrb_loaded.message
                set lrb_quarantine to quarantine_index(lrb_path, lrb_token)
            end
        end
        if lrb_recovered is yes and lrb_force is no then
            set lrb_backup_read to read_index(lrb_path + BACKUP_SUFFIX)
            if lrb_backup_read.ok is yes and record_get(lrb_backup_read.payload, "root", "") is lrb_canonical then
                set lrb_restored to write_index_atomic(lrb_path, lrb_backup_read.payload, lrb_token)
                if lrb_restored.ok is yes then
                    give back {ok: yes, payload: lrb_backup_read.payload, pages: record_get(lrb_backup_read.payload, "pages", []), rebuilt: no, recovered: yes, backup: lrb_quarantine, source: "backup", message: "restored index backup after: " + lrb_message}
                end
            end
        end
        set lrb_built to build_index(lrb_root)
        if lrb_built.ok is no then
            give back {ok: no, payload: lrb_built.payload, pages: lrb_built.pages, rebuilt: no, recovered: lrb_recovered, backup: lrb_quarantine, source: "", message: lrb_built.message}
        end
        set lrb_saved to write_index_atomic(lrb_path, lrb_built.payload, lrb_token)
        if lrb_saved.ok is no then
            give back {ok: yes, payload: lrb_built.payload, pages: lrb_built.pages, rebuilt: yes, recovered: lrb_recovered, backup: lrb_quarantine, source: "pages", message: "index cache not written: " + lrb_saved.message}
        end
        give back {ok: yes, payload: lrb_built.payload, pages: lrb_built.pages, rebuilt: yes, recovered: lrb_recovered, backup: lrb_quarantine, source: "pages", message: lrb_message}
    end
    // ---- Fuzzy lookup and variant resolution ----------------------------
    to fuzzy_match(fzm_query, fzm_candidate)
        set fzm_query_text to text_or(fzm_query, "")
        set fzm_candidate_text to text_or(fzm_candidate, "")
        if fzm_query_text is "" then
            give back {matched: yes, score: 0, positions: [], span: 0}
        end
        set fzm_sensitive to fzm_query_text is not text.lowercase(fzm_query_text)
        set fzm_q to fzm_query_text
        set fzm_c to fzm_candidate_text
        if fzm_sensitive is no then
            set fzm_q to text.lowercase(fzm_query_text)
            set fzm_c to text.lowercase(fzm_candidate_text)
        end
        if length(fzm_q) > length(fzm_c) then
            give back {matched: no, score: 0, positions: [], span: 0}
        end
        set fzm_positions to []
        set fzm_cursor to 0
        set fzm_qi to 0
        while fzm_qi < length(fzm_q)
            set fzm_found to nothing
            set fzm_scan to fzm_cursor
            while fzm_scan < length(fzm_c)
                if char_at(fzm_c, fzm_scan) is char_at(fzm_q, fzm_qi) then
                    set fzm_found to fzm_scan
                    set fzm_scan to length(fzm_c)
                else
                    set fzm_scan to fzm_scan + 1
                end
            end
            if fzm_found is nothing then
                give back {matched: no, score: 0, positions: [], span: 0}
            end
            set fzm_positions to push(fzm_positions, fzm_found)
            set fzm_cursor to fzm_found + 1
            set fzm_qi to fzm_qi + 1
        end
        set fzm_score to 100
        set fzm_prev to -2
        for each fzm_position in fzm_positions
            if fzm_prev < 0 then
                if fzm_position is 0 then
                    set fzm_score to fzm_score + 30
                else
                    set fzm_score to fzm_score - fzm_position
                end
            else
                if fzm_position is fzm_prev + 1 then
                    set fzm_score to fzm_score + 25
                else
                    set fzm_score to fzm_score - (fzm_position - fzm_prev - 1) * 10
                end
            end
            if fzm_position > 0 then
                set fzm_before to char_at(fzm_c, fzm_position - 1)
                if fzm_before is " " or fzm_before is "/" or fzm_before is "_" or fzm_before is "-" or fzm_before is "." then
                    set fzm_score to fzm_score + 8
                end
            end
            set fzm_prev to fzm_position
        end
        set fzm_span to fzm_positions[length(fzm_positions) - 1] - fzm_positions[0] + 1
        set fzm_score to fzm_score - fzm_span
        if fzm_score < 0 then
            set fzm_score to 0
        end
        give back {matched: yes, score: fzm_score, positions: fzm_positions, span: fzm_span}
    end
    to typo_threshold(tyt_query)
        set tyt_length to length(tyt_query)
        if tyt_length < 3 then
            give back 0
        end
        if tyt_length < 6 then
            give back 1
        end
        give back 2
    end
    to edit_distance(edt_left, edt_right)
        set edt_a to text_or(edt_left, "")
        set edt_b to text_or(edt_right, "")
        set edt_len_a to length(edt_a)
        set edt_len_b to length(edt_b)
        if edt_a is edt_b then
            give back 0
        end
        if edt_len_a is 0 then
            give back edt_len_b
        end
        if edt_len_b is 0 then
            give back edt_len_a
        end
        set edt_prevprev to []
        set edt_prev to []
        set edt_j to 0
        while edt_j <= edt_len_b
            set edt_prev to push(edt_prev, edt_j)
            set edt_j to edt_j + 1
        end
        set edt_i to 1
        while edt_i <= edt_len_a
            set edt_cur to [edt_i]
            set edt_j to 1
            while edt_j <= edt_len_b
                set edt_cost to 1
                if char_at(edt_a, edt_i - 1) is char_at(edt_b, edt_j - 1) then
                    set edt_cost to 0
                end
                set edt_value to edt_prev[edt_j] + 1
                if edt_cur[edt_j - 1] + 1 < edt_value then
                    set edt_value to edt_cur[edt_j - 1] + 1
                end
                if edt_prev[edt_j - 1] + edt_cost < edt_value then
                    set edt_value to edt_prev[edt_j - 1] + edt_cost
                end
                if edt_i > 1 and edt_j > 1 then
                    if char_at(edt_a, edt_i - 1) is char_at(edt_b, edt_j - 2) and char_at(edt_a, edt_i - 2) is char_at(edt_b, edt_j - 1) then
                        if edt_prevprev[edt_j - 2] + 1 < edt_value then
                            set edt_value to edt_prevprev[edt_j - 2] + 1
                        end
                    end
                end
                set edt_cur to push(edt_cur, edt_value)
                set edt_j to edt_j + 1
            end
            set edt_prevprev to edt_prev
            set edt_prev to edt_cur
            set edt_i to edt_i + 1
        end
        give back edt_prev[edt_len_b]
    end
    to command_score(cms_query, cms_command)
        set cms_fuzzy to fuzzy_match(cms_query, cms_command)
        if cms_fuzzy.matched is no then
            set cms_q to text.lowercase(text_or(cms_query, ""))
            set cms_c to text.lowercase(text_or(cms_command, ""))
            if cms_q is not text_or(cms_query, "") then
                give back cms_fuzzy
            end
            set cms_threshold to typo_threshold(cms_q)
            if cms_threshold is 0 then
                give back cms_fuzzy
            end
            if abs(length(cms_q) - length(cms_c)) > cms_threshold then
                give back cms_fuzzy
            end
            set cms_distance to edit_distance(cms_q, cms_c)
            if cms_distance > cms_threshold then
                give back cms_fuzzy
            end
            set cms_score to 50 - cms_distance * 10
            if starts_at(cms_c, 0, char_at(cms_q, 0)) then
                set cms_score to cms_score + 5
            end
            if cms_score < 1 then
                set cms_score to 1
            end
            give back {matched: yes, score: cms_score, positions: [], span: 0, distance: cms_distance, typo: yes}
        end
        if cms_query is "" then
            give back {matched: yes, score: 0, positions: [], span: 0}
        end
        set cms_q to text.lowercase(cms_query)
        set cms_c to text.lowercase(cms_command)
        set cms_score to cms_fuzzy.score
        if cms_q is cms_c then
            set cms_score to cms_score + 10000
        else if text.starts_with(cms_c, cms_q) then
            set cms_score to cms_score + 5000
        else
            set cms_at to text.index_of(cms_c, cms_q)
            if cms_at is not nothing then
                set cms_score to cms_score + 2000 - cms_at * 5
            end
        end
        give back {matched: yes, score: cms_score, positions: cms_fuzzy.positions, span: cms_fuzzy.span}
    end
    to pages_of(pgo_index)
        if is_list(pgo_index) then
            give back pgo_index
        end
        give back record_get(pgo_index, "pages", [])
    end
    to page_lookup_key(plk_command, plk_platform, plk_language)
        give back plk_command + NUL_BYTE + plk_platform + NUL_BYTE + plk_language
    end
    to build_page_lookup(bpl_pages)
        set bpl_lookup to collections.defaultdict(nothing)
        for each bpl_page in bpl_pages
            if is_record(bpl_page) then
                set bpl_key to page_lookup_key(record_get(bpl_page, "command", ""), record_get(bpl_page, "platform", "common"), record_get(bpl_page, "language", "en"))
                if collections.get(bpl_lookup, bpl_key).value is nothing then
                    set bpl_lookup to collections.put(bpl_lookup, bpl_key, bpl_page)
                end
            end
        end
        give back bpl_lookup
    end
    to resolve_page_lookup(rpl_lookup, rpl_command, rpl_platform, rpl_language)
        set rpl_wanted to text.lowercase(text.trim(text_or(rpl_command, "")))
        set rpl_platform_wanted to normalize_platform(rpl_platform)
        set rpl_language_wanted to normalize_language(rpl_language)
        set rpl_languages to language_candidates(rpl_language_wanted)
        set rpl_candidates to []
        if rpl_platform_wanted is not "common" then
            for each rpl_language_option in rpl_languages
                set rpl_candidates to push(rpl_candidates, {platform: rpl_platform_wanted, language: rpl_language_option})
            end
        end
        for each rpl_language_option in rpl_languages
            set rpl_candidates to push(rpl_candidates, {platform: "common", language: rpl_language_option})
        end
        for each rpl_candidate in rpl_candidates
            set rpl_found to collections.get(rpl_lookup, page_lookup_key(rpl_wanted, rpl_candidate.platform, rpl_candidate.language))
            if is_record(rpl_found.value) then
                give back {ok: yes, page: rpl_found.value, command: rpl_wanted, requested_platform: rpl_platform_wanted, requested_language: rpl_language_wanted, matched_platform: rpl_found.value.platform, matched_language: rpl_found.value.language, message: ""}
            end
        end
        give back {ok: no, page: nothing, command: rpl_wanted, requested_platform: rpl_platform_wanted, requested_language: rpl_language_wanted, matched_platform: "", matched_language: "", message: "No tldr page for command '" + sanitize_text(rpl_wanted) + "' on platform '" + sanitize_text(rpl_platform_wanted) + "' (language '" + sanitize_text(rpl_language_wanted) + "')."}
    end
    to resolve_page(rsp_index, rsp_command, rsp_platform, rsp_language)
        give back resolve_page_lookup(build_page_lookup(pages_of(rsp_index)), rsp_command, rsp_platform, rsp_language)
    end
    to ranked_matches(rkm_index, rkm_query, rkm_platform, rkm_language, rkm_limit)
        set rkm_pages to pages_of(rkm_index)
        set rkm_lookup to build_page_lookup(rkm_pages)
        set rkm_seen to collections.defaultdict(no)
        set rkm_rows to []
        for each rkm_page in rkm_pages
            if collections.get(rkm_seen, rkm_page.command).value is no then
                set rkm_seen to collections.put(rkm_seen, rkm_page.command, yes)
                set rkm_score to command_score(rkm_query, rkm_page.command)
                if rkm_score.matched is yes then
                    set rkm_resolved to resolve_page_lookup(rkm_lookup, rkm_page.command, rkm_platform, rkm_language)
                    if rkm_resolved.ok is yes then
                        set rkm_rows to push(rkm_rows, {command: rkm_page.command, rank_key: 0 - rkm_score.score, score: rkm_score.score, positions: rkm_score.positions, platform: rkm_resolved.page.platform, language: rkm_resolved.page.language, platform_order: platform_rank(rkm_resolved.page.platform), title: record_get(rkm_resolved.page, "title", ""), source: record_get(rkm_resolved.page, "source", ""), page: rkm_resolved.page})
                    end
                end
            end
        end
        set rkm_ordered to sort(rkm_rows, "command")
        set rkm_ordered to sort(rkm_ordered, "platform_order")
        set rkm_ordered to sort(rkm_ordered, "language")
        set rkm_ordered to sort(rkm_ordered, "rank_key")
        set rkm_result to []
        set rkm_count to 0
        for each rkm_row in rkm_ordered
            if rkm_limit is 0 or rkm_count < rkm_limit then
                set rkm_result to push(rkm_result, rkm_row)
                set rkm_count to rkm_count + 1
            end
        end
        give back rkm_result
    end
    // ---- Rendering -------------------------------------------------------
    to ansi_text(ant_code, ant_value, ant_enabled)
        if ant_enabled is yes then
            give back ESC + "[" + ant_code + "m" + ant_value + ESC + "[0m"
        end
        give back ant_value
    end
    to highlight_placeholders(hpl_command, hpl_color)
        set hpl_command to sanitize_text(hpl_command)
        if hpl_color is no then
            give back hpl_command
        end
        set hpl_out to []
        set hpl_text to []
        set hpl_index to 0
        while hpl_index < length(hpl_command)
            if starts_at(hpl_command, hpl_index, "{{") then
                set hpl_scan to hpl_index + 2
                set hpl_found to nothing
                while hpl_scan < length(hpl_command) - 1
                    if char_at(hpl_command, hpl_scan) is "}" and char_at(hpl_command, hpl_scan + 1) is "}" then
                        set hpl_found to hpl_scan
                        set hpl_scan to length(hpl_command)
                    else
                        set hpl_scan to hpl_scan + 1
                    end
                end
                if hpl_found is nothing then
                    set hpl_text to push(hpl_text, text.slice(hpl_command, hpl_index, length(hpl_command) - hpl_index))
                    set hpl_index to length(hpl_command)
                else
                    set hpl_out to push(hpl_out, text.join(hpl_text, ""))
                    set hpl_text to []
                    set hpl_inner to text.slice(hpl_command, hpl_index + 2, hpl_found - hpl_index - 2)
                    set hpl_out to push(hpl_out, "{{" + ansi_text("1;33", hpl_inner, yes) + "}}")
                    set hpl_index to hpl_found + 2
                end
            else
                set hpl_text to push(hpl_text, char_at(hpl_command, hpl_index))
                set hpl_index to hpl_index + 1
            end
        end
        set hpl_out to push(hpl_out, text.join(hpl_text, ""))
        give back text.join(hpl_out, "")
    end
    to should_color(shc_mode, shc_tty)
        set shc_clean to text.lowercase(text.trim(text_or(shc_mode, "auto")))
        if shc_clean is "always" or shc_clean is "yes" or shc_clean is "true" or shc_clean is "on" then
            give back yes
        end
        if shc_clean is "never" or shc_clean is "no" or shc_clean is "false" or shc_clean is "off" then
            give back no
        end
        give back shc_tty
    end
    to detect_tty(dtt_options)
        set dtt_hint to record_get(dtt_options, "tty_hint", nothing)
        if dtt_hint is yes then
            give back yes
        end
        if dtt_hint is no then
            give back no
        end
        // Redblue exposes no isatty/terminal API, so auto mode is deliberately
        // conservative: no ANSI escapes when stdout support cannot be proven.
        give back no
    end
    to render_page(rnd_page, rnd_options)
        set rnd_color to record_get(rnd_options, "color", no)
        set rnd_lines to []
        set rnd_command to sanitize_text(record_get(rnd_page, "command", ""))
        set rnd_header to rnd_command
        set rnd_platform to sanitize_text(record_get(rnd_page, "platform", "common"))
        set rnd_language to sanitize_text(record_get(rnd_page, "language", "en"))
        if rnd_platform is not "common" or rnd_language is not "en" then
            set rnd_header to rnd_header + " [" + rnd_platform + "/" + rnd_language + "]"
        end
        set rnd_lines to push(rnd_lines, ansi_text("1;36", rnd_header, rnd_color))
        set rnd_title to sanitize_text(record_get(rnd_page, "title", ""))
        if rnd_title is not "" and rnd_title is not rnd_command then
            set rnd_lines to push(rnd_lines, rnd_title)
        end
        set rnd_description to sanitize_text(record_get(rnd_page, "description", ""))
        if rnd_description is not "" then
            set rnd_lines to push(rnd_lines, rnd_description)
        end
        set rnd_source to sanitize_text(record_get(rnd_page, "source", ""))
        if record_get(rnd_options, "show_source", no) is yes and rnd_source is not "" then
            set rnd_lines to push(rnd_lines, "Page: " + rnd_source)
        end
        set rnd_examples to record_get(rnd_page, "examples", [])
        if length(rnd_examples) > 0 then
            set rnd_lines to push(rnd_lines, "")
        end
        for each rnd_example in rnd_examples
            set rnd_lines to push(rnd_lines, "- " + sanitize_text(record_get(rnd_example, "description", "")))
            set rnd_lines to push(rnd_lines, "  " + highlight_placeholders(record_get(rnd_example, "command", ""), rnd_color))
            set rnd_lines to push(rnd_lines, "")
        end
        set rnd_text to text.join(rnd_lines, "\n")
        set rnd_text to regex.replace(rnd_text, "[ \n]+$", "")
        give back rnd_text
    end
    to render_search_results(rsr_matches, rsr_options)
        set rsr_color to record_get(rsr_options, "color", no)
        set rsr_lines to []
        if length(rsr_matches) is 0 then
            give back "(no matches)"
        end
        for each rsr_match in rsr_matches
            set rsr_command to sanitize_text(rsr_match.command)
            set rsr_line to ansi_text("1;32", rsr_command, rsr_color)
            set rsr_line to rsr_line + "  " + sanitize_text(rsr_match.platform) + "/" + sanitize_text(rsr_match.language)
            set rsr_title to sanitize_text(record_get(rsr_match, "title", ""))
            if rsr_title is not "" then
                set rsr_line to rsr_line + "  " + rsr_title
            end
            set rsr_lines to push(rsr_lines, rsr_line)
        end
        give back text.join(rsr_lines, "\n")
    end
    to render_index_summary(ris_payload, ris_options)
        set ris_color to record_get(ris_options, "color", no)
        set ris_pages to record_get(ris_payload, "pages", [])
        set ris_commands to []
        set ris_platforms to []
        set ris_languages to []
        set ris_seen_commands to collections.defaultdict(no)
        set ris_seen_platforms to collections.defaultdict(no)
        set ris_seen_languages to collections.defaultdict(no)
        for each ris_page in ris_pages
            set ris_command to sanitize_text(ris_page.command)
            if collections.get(ris_seen_commands, ris_command).value is no then
                set ris_seen_commands to collections.put(ris_seen_commands, ris_command, yes)
                set ris_commands to push(ris_commands, ris_command)
            end
            set ris_platform to sanitize_text(ris_page.platform)
            if collections.get(ris_seen_platforms, ris_platform).value is no then
                set ris_seen_platforms to collections.put(ris_seen_platforms, ris_platform, yes)
                set ris_platforms to push(ris_platforms, ris_platform)
            end
            set ris_language to sanitize_text(ris_page.language)
            if collections.get(ris_seen_languages, ris_language).value is no then
                set ris_seen_languages to collections.put(ris_seen_languages, ris_language, yes)
                set ris_languages to push(ris_languages, ris_language)
            end
        end
        set ris_lines to [ansi_text("1;36", APP_NAME + " " + APP_VERSION, ris_color), "Pages: " + to_text(length(ris_pages)), "Commands: " + to_text(length(ris_commands)), "Platforms: " + text.join(sort(ris_platforms), ", "), "Languages: " + text.join(sort(ris_languages), ", "), "Root: " + sanitize_text(record_get(ris_payload, "root", "")), "Cache version: " + to_text(record_get(ris_payload, "version", 0))]
        give back text.join(ris_lines, "\n")
    end
    to page_json(pgj_page)
        set pgj_examples to []
        for each pgj_example in record_get(pgj_page, "examples", [])
            set pgj_examples to push(pgj_examples, {description: sanitize_text(record_get(pgj_example, "description", "")), command: sanitize_text(record_get(pgj_example, "command", ""))})
        end
        give back {command: sanitize_text(record_get(pgj_page, "command", "")), platform: sanitize_text(record_get(pgj_page, "platform", "common")), language: sanitize_text(record_get(pgj_page, "language", "en")), title: sanitize_text(record_get(pgj_page, "title", "")), description: sanitize_text(record_get(pgj_page, "description", "")), source: sanitize_text(record_get(pgj_page, "source", "")), examples: pgj_examples}
    end
    to matches_json(mtj_matches)
        set mtj_rows to []
        for each mtj_match in mtj_matches
            set mtj_rows to push(mtj_rows, {command: sanitize_text(mtj_match.command), score: mtj_match.score, positions: mtj_match.positions, platform: sanitize_text(mtj_match.platform), language: sanitize_text(mtj_match.language), title: sanitize_text(record_get(mtj_match, "title", "")), source: sanitize_text(record_get(mtj_match, "source", "")), page: page_json(mtj_match.page)})
        end
        give back mtj_rows
    end
    // ---- Command line ----------------------------------------------------
    to default_options()
        give back {pages: DEFAULT_PAGES, cache: DEFAULT_CACHE, platform: "common", language: "en", command: "", search: nothing, list: no, rebuild: no, no_cache: no, json: no, index: no, color_mode: "auto", tty_hint: nothing, limit: 0, show_source: no, help: no, version: no, errors: []}
    end
    to take_value(tkv_arguments, tkv_index, tkv_inline, tkv_name)
        if tkv_inline is not nothing then
            give back {value: tkv_inline, next: tkv_index + 1, error: nothing}
        end
        if tkv_index + 1 >= length(tkv_arguments) then
            give back {value: "", next: tkv_index + 1, error: tkv_name + " needs a value."}
        end
        give back {value: tkv_arguments[tkv_index + 1], next: tkv_index + 2, error: nothing}
    end
    to parse_limit(plm_value)
        set plm_clean to text.trim(text_or(plm_value, ""))
        if is_digits(plm_clean) is no then
            give back nothing
        end
        if length(plm_clean) > MAX_LIMIT_DIGITS then
            give back nothing
        end
        set plm_number to nothing
        try
            set plm_number to to_number(plm_clean)
        catch error
            give back nothing
        end
        if is_number(plm_number) is no then
            give back nothing
        end
        give back plm_number
    end
    to parse_args(par_arguments)
        set par_options to default_options()
        set par_i to 0
        set par_stop to no
        while par_i < length(par_arguments)
            set par_argument to par_arguments[par_i]
            if par_stop is yes then
                if par_options.command is "" then
                    set par_options.command to par_argument
                else
                    set par_options.errors to push(par_options.errors, "Unexpected argument: " + par_argument)
                end
                set par_i to par_i + 1
            else if par_argument is "--" then
                set par_stop to yes
                set par_i to par_i + 1
            else if par_argument is "--help" or par_argument is "-h" then
                set par_options.help to yes
                set par_i to par_i + 1
            else if par_argument is "--version" or par_argument is "-V" or par_argument is "-v" then
                set par_options.version to yes
                set par_i to par_i + 1
            else if par_argument is "--rebuild" then
                set par_options.rebuild to yes
                set par_i to par_i + 1
            else if par_argument is "--no-cache" then
                set par_options.no_cache to yes
                set par_i to par_i + 1
            else if par_argument is "--json" then
                set par_options.json to yes
                set par_i to par_i + 1
            else if par_argument is "--list" then
                set par_options.list to yes
                set par_i to par_i + 1
            else if par_argument is "--index" or par_argument is "--stats" then
                set par_options.index to yes
                set par_i to par_i + 1
            else if par_argument is "--show-source" then
                set par_options.show_source to yes
                set par_i to par_i + 1
            else if par_argument is "--color" then
                set par_options.color_mode to "always"
                set par_i to par_i + 1
            else if par_argument is "--no-color" then
                set par_options.color_mode to "never"
                set par_i to par_i + 1
            else if par_argument is "--tty" then
                set par_options.tty_hint to yes
                set par_i to par_i + 1
            else if par_argument is "--no-tty" then
                set par_options.tty_hint to no
                set par_i to par_i + 1
            else if text.starts_with(par_argument, "--") then
                set par_name to par_argument
                set par_inline to nothing
                set par_equal to text.index_of(par_argument, "=")
                if par_equal is not nothing then
                    set par_name to text.slice(par_argument, 0, par_equal)
                    set par_inline to text.slice(par_argument, par_equal + 1, length(par_argument) - par_equal - 1)
                end
                if par_name is "--pages" then
                    set par_take to take_value(par_arguments, par_i, par_inline, par_name)
                    if par_take.error is not nothing then
                        set par_options.errors to push(par_options.errors, par_take.error)
                        give back par_options
                    end
                    set par_options.pages to par_take.value
                    set par_i to par_take.next
                else if par_name is "--cache" then
                    set par_take to take_value(par_arguments, par_i, par_inline, par_name)
                    if par_take.error is not nothing then
                        set par_options.errors to push(par_options.errors, par_take.error)
                        give back par_options
                    end
                    set par_options.cache to par_take.value
                    set par_i to par_take.next
                else if par_name is "--platform" then
                    set par_take to take_value(par_arguments, par_i, par_inline, par_name)
                    if par_take.error is not nothing then
                        set par_options.errors to push(par_options.errors, par_take.error)
                        give back par_options
                    end
                    set par_options.platform to par_take.value
                    set par_i to par_take.next
                else if par_name is "--language" or par_name is "--lang" then
                    set par_take to take_value(par_arguments, par_i, par_inline, par_name)
                    if par_take.error is not nothing then
                        set par_options.errors to push(par_options.errors, par_take.error)
                        give back par_options
                    end
                    set par_options.language to par_take.value
                    set par_i to par_take.next
                else if par_name is "--search" or par_name is "--find" then
                    set par_take to take_value(par_arguments, par_i, par_inline, par_name)
                    if par_take.error is not nothing then
                        set par_options.errors to push(par_options.errors, par_take.error)
                        give back par_options
                    end
                    set par_options.search to par_take.value
                    set par_i to par_take.next
                else if par_name is "--limit" then
                    set par_take to take_value(par_arguments, par_i, par_inline, par_name)
                    if par_take.error is not nothing then
                        set par_options.errors to push(par_options.errors, par_take.error)
                        give back par_options
                    end
                    set par_limit to parse_limit(par_take.value)
                    if par_limit is nothing then
                        set par_options.errors to push(par_options.errors, "--limit needs a non-negative number.")
                        give back par_options
                    end
                    set par_options.limit to par_limit
                    set par_i to par_take.next
                else if par_name is "--color" then
                    set par_color to text.lowercase(text.trim(text_or(par_inline, "auto")))
                    if par_color is not "auto" and par_color is not "always" and par_color is not "never" and par_color is not "yes" and par_color is not "no" then
                        set par_options.errors to push(par_options.errors, "--color needs auto, always or never.")
                        give back par_options
                    end
                    set par_options.color_mode to par_color
                    set par_i to par_i + 1
                else
                    set par_options.errors to push(par_options.errors, "Unknown option: " + par_name)
                    give back par_options
                end
            else if text.starts_with(par_argument, "-") then
                set par_options.errors to push(par_options.errors, "Unknown option: " + par_argument)
                give back par_options
            else
                if par_options.command is "" then
                    set par_options.command to par_argument
                else
                    set par_options.errors to push(par_options.errors, "Unexpected argument: " + par_argument)
                end
                set par_i to par_i + 1
            end
        end
        if is_text(par_options.pages) then
            set par_options.pages to text.trim(par_options.pages)
        end
        if is_text(par_options.cache) then
            set par_options.cache to text.trim(par_options.cache)
        end
        if par_options.pages is "" then
            set par_options.errors to push(par_options.errors, "--pages must not be empty.")
        end
        if par_options.cache is "" and par_options.no_cache is no then
            set par_options.errors to push(par_options.errors, "--cache must not be empty.")
        end
        if is_text(par_options.search) then
            if length(par_options.search) > MAX_QUERY_CHARS then
                set par_options.errors to push(par_options.errors, "Search query is too long (maximum " + to_text(MAX_QUERY_CHARS) + " characters).")
            end
        end
        if is_text(par_options.command) then
            if length(par_options.command) > MAX_QUERY_CHARS then
                set par_options.errors to push(par_options.errors, "Query is too long (maximum " + to_text(MAX_QUERY_CHARS) + " characters).")
            end
        end
        give back par_options
    end
    to help_text()
        set hlp_lines to [APP_NAME + " " + APP_VERSION + " - offline tldr cheatsheet browser", "", "Usage:", "  rb run src/app-tldr.rb [options] COMMAND", "  rb run src/app-tldr.rb --search QUERY", "  rb run src/app-tldr.rb --list [QUERY]", "  rb run src/app-tldr.rb --index", "", "Options:", "  --pages DIR          bundled Markdown pages directory (default pages)", "  --cache FILE         checksummed index cache (default .tldr.index)", "  --rebuild            rebuild the index even when the cache is valid", "  --no-cache           read pages directly without a cache file", "  --platform NAME      target platform: common, linux, osx, windows, ...", "  --language LANG      preferred page language (default en)", "  --search QUERY       rank fuzzy command matches", "  --list [QUERY]       list commands, optionally filtered", "  --limit N            cap search or list results", "  --index, --stats     show index statistics", "  --json               print pages or matches as JSON", "  --show-source        include the page path in rendered output", "  --color[=MODE]       auto, always or never; bare --color means always", "  --no-color           disable ANSI color", "  --tty / --no-tty     override color auto-detection", "  --help, -h           show this help", "  --version, -V        show the version", "", "Variant order is exact platform/language, exact platform/en, common/language,", "then common/en. A missing page is reported as an error with exit_code 1.", "", "The cache is written with a per-process temporary file and an atomic rename;", "a corrupt cache is quarantined and rebuilt from the bundled pages."]
        give back text.join(hlp_lines, "\n")
    end
    to run_cli(rcl_options)
        if rcl_options.help is yes then
            give back {ok: yes, output: help_text(), exit_code: 0, message: "", page: nothing, index: nothing, matches: []}
        end
        if rcl_options.version is yes then
            give back {ok: yes, output: APP_NAME + " " + APP_VERSION, exit_code: 0, message: "", page: nothing, index: nothing, matches: []}
        end
        if length(rcl_options.errors) > 0 then
            give back {ok: no, output: "", exit_code: 2, message: sanitize_text(text.join(rcl_options.errors, "; ")), page: nothing, index: nothing, matches: []}
        end
        set rcl_platform to normalize_platform(rcl_options.platform)
        set rcl_language to normalize_language(rcl_options.language)
        set rcl_payload to nothing
        set rcl_warning to ""
        if rcl_options.no_cache is yes then
            set rcl_built to build_index(rcl_options.pages)
            if rcl_built.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: rcl_built.message, page: nothing, index: nothing, matches: []}
            end
            set rcl_payload to rcl_built.payload
        else
            set rcl_loaded to load_or_rebuild_index(rcl_options.cache, rcl_options.pages, {rebuild: rcl_options.rebuild})
            if rcl_loaded.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: rcl_loaded.message, page: nothing, index: nothing, matches: []}
            end
            set rcl_payload to rcl_loaded.payload
            set rcl_warning to rcl_loaded.message
        end
        set rcl_color to should_color(rcl_options.color_mode, detect_tty(rcl_options))
        set rcl_render_options to {color: rcl_color, show_source: rcl_options.show_source}
        if rcl_options.search is not nothing then
            set rcl_matches to ranked_matches(rcl_payload, rcl_options.search, rcl_platform, rcl_language, rcl_options.limit)
            if length(rcl_matches) is 0 then
                give back {ok: no, output: "", exit_code: 1, message: "No tldr pages match '" + sanitize_text(rcl_options.search) + "'.", page: nothing, index: rcl_payload, matches: []}
            end
            set rcl_output to render_search_results(rcl_matches, rcl_render_options)
            if rcl_options.json is yes then
                set rcl_output to json.stringify({query: sanitize_text(rcl_options.search), platform: rcl_platform, language: rcl_language, matches: matches_json(rcl_matches)})
            end
            give back {ok: yes, output: rcl_output, exit_code: 0, message: rcl_warning, page: nothing, index: rcl_payload, matches: rcl_matches}
        end
        if rcl_options.list is yes then
            set rcl_matches to ranked_matches(rcl_payload, rcl_options.command, rcl_platform, rcl_language, rcl_options.limit)
            if rcl_options.command is not "" and length(rcl_matches) is 0 then
                give back {ok: no, output: "", exit_code: 1, message: "No tldr pages match '" + sanitize_text(rcl_options.command) + "'.", page: nothing, index: rcl_payload, matches: []}
            end
            set rcl_output to render_search_results(rcl_matches, rcl_render_options)
            if rcl_options.json is yes then
                set rcl_output to json.stringify({query: sanitize_text(rcl_options.command), platform: rcl_platform, language: rcl_language, matches: matches_json(rcl_matches)})
            end
            give back {ok: yes, output: rcl_output, exit_code: 0, message: rcl_warning, page: nothing, index: rcl_payload, matches: rcl_matches}
        end
        if rcl_options.index is yes or rcl_options.command is "" then
            set rcl_output to render_index_summary(rcl_payload, rcl_render_options)
            if rcl_options.json is yes then
                set rcl_output to json.stringify({count: record_get(rcl_payload, "count", 0), root: record_get(rcl_payload, "root", ""), version: record_get(rcl_payload, "version", 0), pages: record_get(rcl_payload, "pages", [])})
            end
            give back {ok: yes, output: rcl_output, exit_code: 0, message: rcl_warning, page: nothing, index: rcl_payload, matches: []}
        end
        set rcl_resolved to resolve_page(rcl_payload, rcl_options.command, rcl_platform, rcl_language)
        if rcl_resolved.ok is no then
            set rcl_suggestions to ranked_matches(rcl_payload, rcl_options.command, rcl_platform, rcl_language, 5)
            set rcl_message to rcl_resolved.message
            if length(rcl_suggestions) > 0 then
                set rcl_names to []
                for each rcl_suggestion in rcl_suggestions
                    set rcl_names to push(rcl_names, sanitize_text(rcl_suggestion.command))
                end
                set rcl_message to rcl_message + " Did you mean: " + text.join(rcl_names, ", ") + "?"
            end
            give back {ok: no, output: "", exit_code: 1, message: rcl_message, page: nothing, index: rcl_payload, matches: rcl_suggestions}
        end
        set rcl_output to render_page(rcl_resolved.page, rcl_render_options)
        if rcl_options.json is yes then
            set rcl_output to json.stringify({command: rcl_resolved.command, requested_platform: rcl_resolved.requested_platform, requested_language: rcl_resolved.requested_language, matched_platform: rcl_resolved.matched_platform, matched_language: rcl_resolved.matched_language, page: page_json(rcl_resolved.page)})
        end
        give back {ok: yes, output: rcl_output, exit_code: 0, message: rcl_warning, page: rcl_resolved.page, index: rcl_payload, matches: []}
    end
    to main(mna_arguments)
        set mna_options to parse_args(mna_arguments)
        set mna_result to run_cli(mna_options)
        if mna_result.output is not "" then
            say mna_result.output
        end
        if mna_result.ok is no and mna_result.message is not "" then
            console.error("Error: " + sanitize_text(mna_result.message))
        else if mna_result.ok is yes and mna_result.message is not "" then
            console.error("Warning: " + sanitize_text(mna_result.message))
        end
        give back mna_result
    end
    export all
end
