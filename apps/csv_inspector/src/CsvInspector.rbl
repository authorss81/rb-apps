module CsvInspector

    constant DEFAULT_MAX_WIDTH to 24
    constant APP_NAME to "csv_inspector"
    constant APP_VERSION to "0.3.0"
    constant SNAPSHOT_VERSION to 1
    constant DEFAULT_LOCK_SUFFIX to ".lock"
    constant DETECT_SAMPLE_CHARS to 262144
    constant LOOP_CHUNK to 200000
    constant SCAN_CHUNK to 400000
    constant MAX_LOCK_WAIT to 5
    constant MIN_LOCK_POLL to 0.001
    constant MAX_LOCK_ATTEMPTS to 5000
    constant UNSAFE_TEXT_PATTERN to "[\u0000-\u001F\u007F-\u009F\u034F\u061C\u180B-\u180F\u200B-\u200F\u2028-\u202E\u2060-\u206F\uFEFF\uFFF9-\uFFFB󠀀-󠁿]"
    constant MAX_INPUT_BYTES to 67108864
    constant MAX_SNAPSHOT_BYTES to 16777216
    constant MAX_SNAPSHOT_DEPTH to 64
    constant MAX_SNAPSHOT_ROWS to 1000000
    constant MAX_SNAPSHOT_COLUMNS to 10000
    constant MAX_SNAPSHOT_CELL_CHARS to 1000000
    constant MAX_SNAPSHOT_CELLS to 5000000
    constant MAX_JSON_NODES to 2000000
    constant MAX_PARSE_RECORDS to 1000000
    constant MAX_PARSE_COLUMNS to 10000
    constant MAX_PARSE_ERRORS to 100000
    constant MAX_PARSE_CELLS to 200000
    constant MAX_RENDER_WIDTH to 4096
    constant MAX_LOCK_BYTES to 65536
    constant MAX_FILTERS to 1000
    constant MAX_FILTER_WORK to 100000
    constant MAX_FILTER_BYTE_WORK to 8000000
    constant MAX_FILTER_CELL_CHARS to 65536
    constant MAX_NUMERIC_TEXT_CHARS to 8192
    constant MAX_NUMERIC_DIGITS to 4096
    constant MAX_DECIMAL_WORK to 1000000
    constant MAX_STATS_COLUMNS to 128
    constant MAX_STATS_ROWS to 100000
    constant MAX_STATS_WORK to 1000000
    constant MAX_STATS_CELL_CHARS to 65536
    constant MAX_SORT_ROWS to 100000
    constant MAX_SORT_WORK to 4000000
    constant MAX_SORT_BYTE_WORK to 8000000
    constant MAX_SORT_CELL_CHARS to 65536
    constant MAX_RENDER_CELLS to 1000000
    constant FORMULA_PREFIX_PATTERN to "^[\u0000-\u0020\u007F-\u009F\u00A0\u00AD\u034F\u061C\u1680\u180B-\u180F\u2000-\u200F\u2028-\u202F\u205F-\u206F\u3000\uFEFF\uFFF9-\uFFFB󠀀-󠁿]*[=+@-]"

    to lstat_optional(h_path)
        set h_result to nothing
        try
            set h_result to path.lstat(h_path)
        catch h_error
            set h_result to nothing
        end
        give back h_result
    end

    to close_handle_quiet(h_handle)
        if h_handle is nothing then
            give back nothing
        end
        try
            files.close(h_handle)
        catch h_close_error
        end
        give back nothing
    end

    to find_bound_descriptor(h_real)
        if not is_text(h_real) or h_real is "" then
            give back ""
        end
        set h_entries to []
        try
            set h_entries to path.list("/proc/self/fd")
        catch h_fd_list_error
            give back ""
        end
        set h_best to -1
        set h_fd_path to ""
        for each h_entry in h_entries
            set h_num to CsvInspector.valid_pid_number(h_entry)
            if h_num > 0 then
                set h_candidate to "/proc/self/fd/" + to_text(h_entry)
                set h_match to no
                try
                    set h_link to to_text(path.readlink(h_candidate))
                    if h_link is h_real then
                        if path.same_file(h_candidate, h_real) is yes then
                            set h_match to yes
                        end
                    end
                catch h_link_error
                    set h_match to no
                end
                if h_match is yes and h_num > h_best then
                    set h_best to h_num
                    set h_fd_path to h_candidate
                end
            end
        end
        give back h_fd_path
    end

    to find_new_bound_descriptor(h_real, h_before)
        if not is_text(h_real) or h_real is "" then
            give back ""
        end
        set h_entries to []
        try
            set h_entries to path.list("/proc/self/fd")
        catch h_fd_list_error
            give back ""
        end
        set h_best to -1
        set h_fd_path to ""
        for each h_entry in h_entries
            set h_seen to no
            if is_list(h_before) then
                for each h_old in h_before
                    if h_old is h_entry then
                        set h_seen to yes
                        break
                    end
                end
            end
            if h_seen is no then
                set h_num to CsvInspector.valid_pid_number(h_entry)
                if h_num > 0 then
                    set h_candidate to "/proc/self/fd/" + to_text(h_entry)
                    set h_match to no
                    try
                        set h_link to to_text(path.readlink(h_candidate))
                        if h_link is h_real then
                            if path.same_file(h_candidate, h_real) is yes then
                                set h_match to yes
                            end
                        end
                    catch h_link_error
                        set h_match to no
                    end
                    if h_match is yes and h_num > h_best then
                        set h_best to h_num
                        set h_fd_path to h_candidate
                    end
                end
            end
        end
        give back h_fd_path
    end

    to read_text_bounded(h_path, h_max_bytes)
        if not is_text(h_path) then
            give back {ok: no, text: "", message: "no file path given"}
        end
        if trim(h_path) is "" then
            give back {ok: no, text: "", message: "no file path given"}
        end
        if not is_number(h_max_bytes) or CsvInspector.is_finite_number(h_max_bytes) is no or h_max_bytes < 0 then
            give back {ok: no, text: "", message: "invalid size limit: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_stat to CsvInspector.lstat_optional(h_path)
        if h_stat is nothing then
            give back {ok: no, text: "", message: "file not found: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_stat.is_symlink is yes or h_stat.kind is "symlink" then
            give back {ok: no, text: "", message: "refusing to read symbolic link: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_stat.kind is not "file" then
            give back {ok: no, text: "", message: "not a regular file: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_expected_size to h_stat.size
        if h_expected_size is nothing then
            give back {ok: no, text: "", message: "cannot verify file size: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if not is_number(h_expected_size) or CsvInspector.is_finite_number(h_expected_size) is no or h_expected_size < 0 then
            give back {ok: no, text: "", message: "cannot verify file size: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_expected_size > h_max_bytes then
            give back {ok: no, text: "", message: "file exceeds size limit: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_real to ""
        try
            set h_real to to_text(path.realpath(h_path))
        catch h_real_error
            give back {ok: no, text: "", message: "cannot resolve file: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_real is "" then
            give back {ok: no, text: "", message: "cannot resolve file: " + CsvInspector.escape_for_terminal(h_path)}
        end
        // Re-check immediately before opening to narrow the pre-open window.
        set h_pre to CsvInspector.lstat_optional(h_path)
        if h_pre is nothing or h_pre.is_symlink is yes or h_pre.kind is not "file" then
            give back {ok: no, text: "", message: "file changed before opening: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_pre.size is not h_expected_size then
            give back {ok: no, text: "", message: "file changed before opening: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_pre_real to ""
        try
            set h_pre_real to to_text(path.realpath(h_path))
        catch h_pre_error
            set h_pre_real to ""
        end
        if h_pre_real is not h_real then
            give back {ok: no, text: "", message: "file changed before opening: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_before_fds to []
        try
            set h_before_fds to path.list("/proc/self/fd")
        catch h_before_error
            set h_before_fds to []
        end
        set h_handle to nothing
        try
            set h_handle to files.open_lines(h_path)
        catch h_open_error
            give back {ok: no, text: "", message: "cannot read file: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_handle is nothing then
            give back {ok: no, text: "", message: "cannot read file: " + CsvInspector.escape_for_terminal(h_path)}
        end
        // Bind the newly opened handle to its /proc/self/fd entry and read
        // through that descriptor path so a swap-and-restore of the pathname
        // cannot redirect the payload after the pre-open checks. Core still
        // lacks O_NOFOLLOW/fstat open flags; an open-time FIFO/symlink swap
        // remains a documented BLOCKED_BY_CORE residual.
        set h_fd_path to CsvInspector.find_new_bound_descriptor(h_real, h_before_fds)
        if h_fd_path is "" then
            set h_fd_path to CsvInspector.find_bound_descriptor(h_real)
        end
        if h_fd_path is "" then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "file identity changed while opening: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_mid to CsvInspector.lstat_optional(h_path)
        if h_mid is nothing or h_mid.is_symlink is yes or h_mid.kind is not "file" then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "file changed while opening: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_mid.size is not h_expected_size then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "file changed while opening: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_bound to no
        try
            set h_fd_link to to_text(path.readlink(h_fd_path))
            if h_fd_link is h_real and path.same_file(h_fd_path, h_path) is yes then
                set h_bound to yes
            end
        catch h_bound_error
            set h_bound to no
        end
        if h_bound is no then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "file identity changed while opening: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_text to ""
        try
            set h_text to files.read(h_fd_path)
        catch h_read_error
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "cannot read file: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_post_bound to no
        try
            if path.same_file(h_fd_path, h_path) is yes then
                set h_post_bound to yes
            end
        catch h_post_error
            set h_post_bound to no
        end
        CsvInspector.close_handle_quiet(h_handle)
        if h_post_bound is no then
            give back {ok: no, text: "", message: "file changed while reading: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if length(bytes.from_text(h_text)) > h_max_bytes then
            give back {ok: no, text: "", message: "file exceeds size limit: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if length(bytes.from_text(h_text)) is not h_expected_size then
            give back {ok: no, text: "", message: "file changed while reading: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_after to CsvInspector.lstat_optional(h_path)
        if h_after is nothing then
            give back {ok: no, text: "", message: "file changed while reading: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_after.is_symlink is yes or h_after.kind is not "file" then
            give back {ok: no, text: "", message: "file changed while reading: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_after.size is not h_expected_size then
            give back {ok: no, text: "", message: "file changed while reading: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_after.size > h_max_bytes then
            give back {ok: no, text: "", message: "file exceeds size limit: " + CsvInspector.escape_for_terminal(h_path)}
        end
        give back {ok: yes, text: h_text, message: ""}
    end

    to secure_text_equal(h_left, h_right)
        if not is_text(h_left) or not is_text(h_right) then
            give back no
        end
        set h_lb to bytes.from_text(h_left)
        set h_rb to bytes.from_text(h_right)
        set h_ll to length(h_lb)
        set h_rl to length(h_rb)
        set h_limit to h_ll
        if h_rl < h_limit then
            set h_limit to h_rl
        end
        // Fold the length difference into the accumulator and scan the full
        // common prefix without an early return or per-byte control branch.
        set h_diff to math.abs(h_ll - h_rl)
        set h_i to 0
        while h_i < h_limit
            set h_diff to h_diff + math.abs(h_lb[h_i] - h_rb[h_i])
            set h_i to h_i + 1
        end
        give back h_diff is 0
    end

    to is_finite_number(h_value)
        if not is_number(h_value) then
            give back no
        end
        if h_value is not h_value then
            give back no
        end
        if math.abs(h_value) > 1.7976931348623157e308 then
            give back no
        end
        give back yes
    end

    to json_budget(h_value, h_depth)
        if h_depth > MAX_SNAPSHOT_DEPTH then
            give back -1
        end
        if is_list(h_value) then
            set h_total to 1
            for each h_item in h_value
                set h_child to CsvInspector.json_budget(h_item, h_depth + 1)
                if h_child < 0 then
                    give back -1
                end
                set h_total to h_total + h_child
                if h_total > MAX_JSON_NODES then
                    give back -1
                end
            end
            give back h_total
        end
        if is_record(h_value) then
            set h_total to 1
            for each h_key in keys(h_value)
                set h_child to CsvInspector.json_budget(collections.field(h_value, h_key), h_depth + 1)
                if h_child < 0 then
                    give back -1
                end
                set h_total to h_total + h_child
                if h_total > MAX_JSON_NODES then
                    give back -1
                end
            end
            give back h_total
        end
        give back 1
    end

    to json_text_within_budget(h_text, h_max_depth, h_max_nodes)
        if is_text(h_text) is no or is_text(h_max_depth) is yes or is_text(h_max_nodes) is yes then
            give back no
        end
        if not is_number(h_max_depth) or not is_number(h_max_nodes) then
            give back no
        end
        if h_max_depth <= 0 or h_max_nodes <= 0 then
            give back no
        end
        if not is_number(MAX_SNAPSHOT_BYTES) then
            give back no
        end
        set h_bytes to []
        try
            set h_bytes to bytes.from_text(h_text)
        catch h_budget_error
            give back no
        end
        set h_len to length(h_bytes)
        if h_len > MAX_SNAPSHOT_BYTES then
            give back no
        end
        // Bounded string-aware structural precheck performed before json.parse
        // so deeply nested or node-flooded snapshots never reach recursion.
        set h_in_string to no
        set h_escaped to no
        set h_depth to 0
        set h_nodes to 0
        set h_i to 0
        while h_i < h_len
            set h_stop to h_i + SCAN_CHUNK
            if h_stop > h_len then
                set h_stop to h_len
            end
            while h_i < h_stop
                set h_byte to h_bytes[h_i]
                if h_in_string is yes then
                    if h_escaped is yes then
                        set h_escaped to no
                    else if h_byte is 92 then
                        set h_escaped to yes
                    else if h_byte is 34 then
                        set h_in_string to no
                    end
                else
                    if h_byte is 34 then
                        set h_in_string to yes
                        set h_nodes to h_nodes + 1
                        if h_nodes > h_max_nodes then
                            give back no
                        end
                    else if h_byte is 123 or h_byte is 91 then
                        set h_depth to h_depth + 1
                        if h_depth > h_max_depth then
                            give back no
                        end
                        set h_nodes to h_nodes + 1
                        if h_nodes > h_max_nodes then
                            give back no
                        end
                    else if h_byte is 125 or h_byte is 93 then
                        set h_depth to h_depth - 1
                        if h_depth < 0 then
                            give back no
                        end
                    else if h_byte is 44 or h_byte is 58 then
                        set h_nodes to h_nodes + 1
                        if h_nodes > h_max_nodes then
                            give back no
                        end
                    end
                end
                set h_i to h_i + 1
            end
        end
        if h_in_string is yes or h_escaped is yes or h_depth is not 0 then
            give back no
        end
        give back yes
    end

    to parse(f0_text)
        if is_text(f0_text) is no then
            give back {headers: [], rows: []}
        end
        set f0_ci_table to nothing
        try
            set f0_ci_table to CsvInspector.parse_with_options(f0_text, {delimiter: ","})
        catch error
            give back {headers: [], rows: []}
        end
        if f0_ci_table is nothing or f0_ci_table.ok is no then
            give back {headers: [], rows: []}
        end
        give back {headers: f0_ci_table.headers, rows: f0_ci_table.rows}
    end

    to load(f1_path)
        set f1_ci_read to CsvInspector.read_text_bounded(f1_path, MAX_INPUT_BYTES)
        if f1_ci_read.ok is no then
            give back {headers: [], rows: []}
        end
        give back CsvInspector.parse(f1_ci_read.text)
    end

    to strip_bom(f2_text)
        if is_text(f2_text) is no then
            give back ""
        end
        if length(f2_text) is 0 then
            give back f2_text
        end
        if starts_with(f2_text, "\uFEFF") then
            give back text.slice(f2_text, 1, length(f2_text) - 1)
        end
        give back f2_text
    end

    to is_blank_row(f3_row)
        if length(f3_row) is 0 then
            give back yes
        end
        for each f3_ci_value in f3_row
            if trim(to_text(f3_ci_value)) is not "" then
                give back no
            end
        end
        give back yes
    end

    to normalize_headers(f4_ci_raw, f4_ci_width)
        set f4_ci_headers to []
        set f4_ci_used to collections.defaultdict(no)
        set f4_ci_next to collections.defaultdict(2)
        set f4_ci_i to 0
        while f4_ci_i < f4_ci_width
            set f4_ci_candidate to ""
            if f4_ci_i < length(f4_ci_raw) then
                set f4_ci_candidate to trim(to_text(f4_ci_raw[f4_ci_i]))
            end
            if f4_ci_i is 0 then
                set f4_ci_candidate to CsvInspector.strip_bom(f4_ci_candidate)
            end
            if f4_ci_candidate is "" then
                set f4_ci_candidate to "column_" + to_text(f4_ci_i + 1)
            end
            set f4_ci_reserved to CsvInspector.reserve_header(f4_ci_used, f4_ci_next, f4_ci_candidate)
            append("f4_ci_headers", f4_ci_reserved.name)
            set f4_ci_used to f4_ci_reserved.used
            set f4_ci_next to f4_ci_reserved.next
            set f4_ci_i to f4_ci_i + 1
        end
        give back f4_ci_headers
    end

    to reserve_header(f5_ci_used, f5_ci_next, f5_ci_candidate)
        set f5_ci_base to lowercase(f5_ci_candidate)
        set f5_ci_name to f5_ci_candidate
        if collections.get(f5_ci_used, lowercase(f5_ci_name)).value is yes then
            set f5_ci_suffix to collections.get(f5_ci_next, f5_ci_base).value
            while collections.get(f5_ci_used, lowercase(f5_ci_name)).value is yes
                set f5_ci_name to f5_ci_candidate + "_" + to_text(f5_ci_suffix)
                set f5_ci_suffix to f5_ci_suffix + 1
            end
            set f5_ci_next to collections.put(f5_ci_next, f5_ci_base, f5_ci_suffix)
        end
        set f5_ci_used to collections.put(f5_ci_used, lowercase(f5_ci_name), yes)
        give back {name: f5_ci_name, used: f5_ci_used, next: f5_ci_next}
    end

    to unique_header(f5_ci_headers, f5_ci_candidate)
        set f5_ci_used to collections.defaultdict(no)
        set f5_ci_next to collections.defaultdict(2)
        for each f5_ci_header in f5_ci_headers
            set f5_ci_used to collections.put(f5_ci_used, lowercase(f5_ci_header), yes)
        end
        give back CsvInspector.reserve_header(f5_ci_used, f5_ci_next, f5_ci_candidate).name
    end

    to header_taken(f6_ci_headers, f6_ci_name)
        for each f6_header in f6_ci_headers
            if lowercase(f6_header) is lowercase(f6_ci_name) then
                give back yes
            end
        end
        give back no
    end

    to normalize_row(f7_row, f7_ci_width)
        set f7_ci_out to []
        set f7_ci_i to 0
        while f7_ci_i < f7_ci_width
            if f7_ci_i < length(f7_row) then
                append("f7_ci_out", to_text(f7_row[f7_ci_i]))
            else
                append("f7_ci_out", "")
            end
            set f7_ci_i to f7_ci_i + 1
        end
        give back f7_ci_out
    end

    to cell(f8_row, f8_ci_index)
        if not is_list(f8_row) then
            give back ""
        end
        if f8_ci_index < length(f8_row) then
            give back f8_row[f8_ci_index]
        end
        give back ""
    end

    to column_index(f9_ci_table, f9_ci_name)
        if f9_ci_table is nothing or not is_record(f9_ci_table) then
            give back nothing
        end
        if not is_list(f9_ci_table.headers) then
            give back nothing
        end
        set f9_ci_wanted to lowercase(trim(to_text(f9_ci_name)))
        set f9_ci_i to 0
        while f9_ci_i < length(f9_ci_table.headers)
            if lowercase(f9_ci_table.headers[f9_ci_i]) is f9_ci_wanted then
                give back f9_ci_i
            end
            set f9_ci_i to f9_ci_i + 1
        end
        give back nothing
    end

    to column_values(f10_ci_table, f10_ci_name)
        if CsvInspector.table_shape_valid(f10_ci_table) is no then
            give back []
        end
        set f10_ci_index to CsvInspector.column_index(f10_ci_table, f10_ci_name)
        if f10_ci_index is nothing then
            give back []
        end
        set f10_ci_out to []
        for each f10_row in f10_ci_table.rows
            append("f10_ci_out", CsvInspector.cell(f10_row, f10_ci_index))
        end
        give back f10_ci_out
    end

    to preserve_table_metadata(h_source, h_result)
        if not is_record(h_result) or not is_record(h_source) then
            give back h_result
        end
        if h_result.errors is nothing and h_source.errors is not nothing then
            set h_result.errors to h_source.errors
        end
        if h_result.ok is nothing and h_source.ok is not nothing then
            set h_result.ok to h_source.ok
        end
        if h_result.message is nothing and h_source.message is not nothing then
            set h_result.message to h_source.message
        end
        if h_result.delimiter is nothing and h_source.delimiter is not nothing then
            set h_result.delimiter to h_source.delimiter
        end
        give back h_result
    end

    to table_shape_valid(h2_table)
        if h2_table is nothing or not is_record(h2_table) then
            give back no
        end
        if not is_list(h2_table.headers) or not is_list(h2_table.rows) then
            give back no
        end
        for each h2_header in h2_table.headers
            if is_list(h2_header) or is_record(h2_header) then
                give back no
            end
        end
        set h2_index to 0
        set h2_total to length(h2_table.rows)
        while h2_index < h2_total
            set h2_stop to h2_index + LOOP_CHUNK
            if h2_stop > h2_total then
                set h2_stop to h2_total
            end
            while h2_index < h2_stop
                if not is_list(h2_table.rows[h2_index]) then
                    give back no
                end
                set h2_index to h2_index + 1
            end
        end
        give back yes
    end

    to invalid_table_result(h2_message)
        give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: h2_message}], message: h2_message}
    end

    to select_columns(f11_ci_table, f11_names)
        if CsvInspector.table_shape_valid(f11_ci_table) is no then
            give back CsvInspector.invalid_table_result("invalid table for select_columns")
        end
        set f11_ci_wanted to CsvInspector.names_list(f11_names)
        set f11_ci_indexes to []
        set f11_ci_headers to []
        for each f11_ci_name in f11_ci_wanted
            set f11_ci_index to CsvInspector.column_index(f11_ci_table, f11_ci_name)
            if f11_ci_index is not nothing then
                append("f11_ci_indexes", f11_ci_index)
                append("f11_ci_headers", f11_ci_table.headers[f11_ci_index])
            end
        end
        set f11_ci_rows to []
        set f11_ci_total to length(f11_ci_table.rows)
        set f11_ci_i to 0
        while f11_ci_i < f11_ci_total
            set f11_ci_stop to f11_ci_i + LOOP_CHUNK
            if f11_ci_stop > f11_ci_total then
                set f11_ci_stop to f11_ci_total
            end
            while f11_ci_i < f11_ci_stop
                set f11_row to f11_ci_table.rows[f11_ci_i]
                set f11_ci_out to []
                for each f11_ci_index in f11_ci_indexes
                    append("f11_ci_out", CsvInspector.cell(f11_row, f11_ci_index))
                end
                append("f11_ci_rows", f11_ci_out)
                set f11_ci_i to f11_ci_i + 1
            end
        end
        give back CsvInspector.preserve_table_metadata(f11_ci_table, {headers: f11_ci_headers, rows: f11_ci_rows})
    end

    to names_list(f12_names)
        if is_text(f12_names) then
            set f12_ci_out to []
            for each f12_part in split(f12_names, ",")
                set f12_ci_trimmed to trim(f12_part)
                if f12_ci_trimmed is not "" then
                    append("f12_ci_out", f12_ci_trimmed)
                end
            end
            give back f12_ci_out
        end
        if is_list(f12_names) then
            give back f12_names
        end
        give back []
    end

    to limit_rows(f13_ci_table, f13_ci_limit)
        if CsvInspector.table_shape_valid(f13_ci_table) is no then
            give back CsvInspector.invalid_table_result("invalid table for limit_rows")
        end
        set f13_ci_count to math.floor(CsvInspector.to_number_or(f13_ci_limit, 0))
        if f13_ci_count < 0 then
            set f13_ci_count to 0
        end
        set f13_ci_total to length(f13_ci_table.rows)
        if f13_ci_count > f13_ci_total then
            set f13_ci_count to f13_ci_total
        end
        set f13_ci_out to []
        set f13_ci_i to 0
        while f13_ci_i < f13_ci_count
            set f13_ci_stop to f13_ci_i + LOOP_CHUNK
            if f13_ci_stop > f13_ci_count then
                set f13_ci_stop to f13_ci_count
            end
            while f13_ci_i < f13_ci_stop
                append("f13_ci_out", f13_ci_table.rows[f13_ci_i])
                set f13_ci_i to f13_ci_i + 1
            end
        end
        give back CsvInspector.preserve_table_metadata(f13_ci_table, {headers: f13_ci_table.headers, rows: f13_ci_out})
    end

    to filter_rows(f14_ci_table, f14_ci_column, f14_ci_operator, f14_ci_value)
        if CsvInspector.table_shape_valid(f14_ci_table) is no then
            give back CsvInspector.invalid_table_result("invalid table for filter_rows")
        end
        set f14_ci_index to CsvInspector.column_index(f14_ci_table, f14_ci_column)
        if f14_ci_index is nothing then
            give back f14_ci_table
        end
        set f14_ci_op to CsvInspector.normalize_operator(f14_ci_operator)
        set f14_ci_wanted to to_text(f14_ci_value)
        if length(f14_ci_wanted) > MAX_FILTER_CELL_CHARS then
            give back {headers: f14_ci_table.headers, rows: [], errors: [{row: 0, message: "filter work budget exceeded"}], ok: no, message: "filter work budget exceeded"}
        end
        set f14_ci_lower_wanted to lowercase(f14_ci_wanted)
        set f14_ci_out to []
        set f14_ci_total to length(f14_ci_table.rows)
        if f14_ci_total > MAX_FILTER_WORK then
            give back {headers: f14_ci_table.headers, rows: [], errors: [{row: 0, message: "filter work budget exceeded"}], ok: no, message: "filter work budget exceeded"}
        end
        set f14_ci_work to 0
        set f14_ci_i to 0
        while f14_ci_i < f14_ci_total
            set f14_ci_stop to f14_ci_i + LOOP_CHUNK
            if f14_ci_stop > f14_ci_total then
                set f14_ci_stop to f14_ci_total
            end
            while f14_ci_i < f14_ci_stop
                set f14_row to f14_ci_table.rows[f14_ci_i]
                set f14_ci_cell to to_text(CsvInspector.cell(f14_row, f14_ci_index))
                if length(f14_ci_cell) > MAX_FILTER_CELL_CHARS then
                    give back {headers: f14_ci_table.headers, rows: [], errors: [{row: 0, message: "filter work budget exceeded"}], ok: no, message: "filter work budget exceeded"}
                end
                set f14_ci_work to f14_ci_work + length(f14_ci_cell) + length(f14_ci_wanted) + 1
                if f14_ci_work > MAX_FILTER_BYTE_WORK then
                    give back {headers: f14_ci_table.headers, rows: [], errors: [{row: 0, message: "filter work budget exceeded"}], ok: no, message: "filter work budget exceeded"}
                end
                if CsvInspector.row_matches_prepared(f14_ci_cell, f14_ci_op, f14_ci_wanted, f14_ci_lower_wanted) then
                    append("f14_ci_out", f14_row)
                end
                set f14_ci_i to f14_ci_i + 1
            end
        end
        give back CsvInspector.preserve_table_metadata(f14_ci_table, {headers: f14_ci_table.headers, rows: f14_ci_out})
    end

    to filter_spec_valid(f15_spec)
        if not is_record(f15_spec) then
            give back no
        end
        set f15_has_value to no
        for each f15_key in keys(f15_spec)
            if f15_key is "value" then
                set f15_has_value to yes
            end
        end
        if f15_has_value is no then
            give back no
        end
        if f15_spec.column is nothing or not is_text(f15_spec.column) then
            give back no
        end
        if trim(f15_spec.column) is "" then
            give back no
        end
        if f15_spec.operator is not nothing and not is_text(f15_spec.operator) then
            give back no
        end
        if is_list(f15_spec.value) or is_record(f15_spec.value) then
            give back no
        end
        give back yes
    end

    to apply_filters(f15_ci_table, f15_ci_filters)
        if CsvInspector.table_shape_valid(f15_ci_table) is no then
            give back CsvInspector.invalid_table_result("invalid table for apply_filters")
        end
        set f15_ci_result to f15_ci_table
        if f15_ci_filters is nothing or not is_list(f15_ci_filters) then
            give back f15_ci_result
        end
        if length(f15_ci_filters) > MAX_FILTERS then
            give back {headers: f15_ci_result.headers, rows: [], errors: [{row: 0, message: "too many filters"}], ok: no, message: "too many filters"}
        end
        set f15_ci_work to 0
        set f15_ci_bytes to 0
        for each f15_spec in f15_ci_filters
            if CsvInspector.filter_spec_valid(f15_spec) is yes then
                set f15_ci_rows to length(f15_ci_result.rows)
                if f15_ci_work + f15_ci_rows > MAX_FILTER_WORK then
                    // Fail closed rather than returning a partially filtered
                    // allowlist that could leak rows.
                    give back {headers: f15_ci_result.headers, rows: [], errors: [{row: 0, message: "filter work budget exceeded"}], ok: no, message: "filter work budget exceeded"}
                end
                set f15_ci_work to f15_ci_work + f15_ci_rows
                set f15_ci_index to CsvInspector.column_index(f15_ci_result, f15_spec.column)
                if f15_ci_index is not nothing then
                    set f15_ci_wanted_text to to_text(f15_spec.value)
                    if length(f15_ci_wanted_text) > MAX_FILTER_CELL_CHARS then
                        give back {headers: f15_ci_result.headers, rows: [], errors: [{row: 0, message: "filter work budget exceeded"}], ok: no, message: "filter work budget exceeded"}
                    end
                    for each f15_scan_row in f15_ci_result.rows
                        set f15_scan_cell to to_text(CsvInspector.cell(f15_scan_row, f15_ci_index))
                        if length(f15_scan_cell) > MAX_FILTER_CELL_CHARS then
                            give back {headers: f15_ci_result.headers, rows: [], errors: [{row: 0, message: "filter work budget exceeded"}], ok: no, message: "filter work budget exceeded"}
                        end
                        set f15_ci_bytes to f15_ci_bytes + length(f15_scan_cell) + length(f15_ci_wanted_text) + 1
                        if f15_ci_bytes > MAX_FILTER_BYTE_WORK then
                            give back {headers: f15_ci_result.headers, rows: [], errors: [{row: 0, message: "filter work budget exceeded"}], ok: no, message: "filter work budget exceeded"}
                        end
                    end
                end
                set f15_ci_op to f15_spec.operator
                if f15_ci_op is nothing then
                    set f15_ci_op to "equals"
                end
                set f15_ci_result to CsvInspector.filter_rows(f15_ci_result, f15_spec.column, f15_ci_op, f15_spec.value)
                if f15_ci_result.ok is no then
                    give back CsvInspector.preserve_table_metadata(f15_ci_table, f15_ci_result)
                end
            end
        end
        give back CsvInspector.preserve_table_metadata(f15_ci_table, f15_ci_result)
    end

    to normalize_operator(f16_ci_operator)
        set f16_ci_op to lowercase(trim(to_text(f16_ci_operator)))
        if f16_ci_op is "=" or f16_ci_op is "==" or f16_ci_op is "is" or f16_ci_op is "equal" or f16_ci_op is "equals" then
            give back "equals"
        end
        if f16_ci_op is "!=" or f16_ci_op is "is not" or f16_ci_op is "not equal" or f16_ci_op is "not equals" then
            give back "not equals"
        end
        if f16_ci_op is ">" or f16_ci_op is "gt" or f16_ci_op is "greater than" then
            give back "greater than"
        end
        if f16_ci_op is "<" or f16_ci_op is "lt" or f16_ci_op is "less than" then
            give back "less than"
        end
        if f16_ci_op is ">=" or f16_ci_op is "gte" or f16_ci_op is "greater or equal" or f16_ci_op is "greater than or equal to" then
            give back "greater or equal"
        end
        if f16_ci_op is "<=" or f16_ci_op is "lte" or f16_ci_op is "less or equal" or f16_ci_op is "less than or equal to" then
            give back "less or equal"
        end
        if f16_ci_op is "contains" or f16_ci_op is "has" then
            give back "contains"
        end
        if f16_ci_op is "starts with" or f16_ci_op is "starts_with" or f16_ci_op is "prefix" then
            give back "starts with"
        end
        if f16_ci_op is "ends with" or f16_ci_op is "ends_with" or f16_ci_op is "suffix" then
            give back "ends with"
        end
        if f16_ci_op is "empty" or f16_ci_op is "is empty" or f16_ci_op is "blank" then
            give back "empty"
        end
        if f16_ci_op is "not empty" or f16_ci_op is "is not empty" or f16_ci_op is "present" then
            give back "not empty"
        end
        give back f16_ci_op
    end

    to row_matches(f17_actual, f17_ci_op, f17_ci_wanted)
        set f17_ci_wanted_text to to_text(f17_ci_wanted)
        give back CsvInspector.row_matches_prepared(f17_actual, f17_ci_op, f17_ci_wanted_text, lowercase(f17_ci_wanted_text))
    end

    to row_matches_prepared(f17_actual, f17_ci_op, f17_ci_wanted, f17_ci_wanted_lower)
        set f17_ci_value to to_text(f17_actual)
        if length(f17_ci_value) > MAX_FILTER_CELL_CHARS or length(f17_ci_wanted) > MAX_FILTER_CELL_CHARS then
            give back no
        end
        if f17_ci_op is "empty" then
            give back f17_ci_value is ""
        end
        if f17_ci_op is "not empty" then
            give back f17_ci_value is not ""
        end
        if f17_ci_op is "contains" then
            give back contains(lowercase(f17_ci_value), f17_ci_wanted_lower)
        end
        if f17_ci_op is "starts with" then
            give back starts_with(lowercase(f17_ci_value), f17_ci_wanted_lower)
        end
        if f17_ci_op is "ends with" then
            give back ends_with(lowercase(f17_ci_value), f17_ci_wanted_lower)
        end
        if f17_ci_op is "equals" then
            give back CsvInspector.cell_equals(f17_ci_value, f17_ci_wanted)
        end
        if f17_ci_op is "not equals" then
            give back not CsvInspector.cell_equals(f17_ci_value, f17_ci_wanted)
        end
        if f17_ci_value is "" then
            give back no
        end
        set f17_ci_comparison to CsvInspector.compare_values(f17_ci_value, f17_ci_wanted)
        if f17_ci_op is "greater than" then
            give back f17_ci_comparison > 0
        end
        if f17_ci_op is "less than" then
            give back f17_ci_comparison < 0
        end
        if f17_ci_op is "greater or equal" then
            give back f17_ci_comparison >= 0
        end
        if f17_ci_op is "less or equal" then
            give back f17_ci_comparison <= 0
        end
        give back no
    end

    // ---- exact decimal helpers ---------------------------------------------
    to int_text_normalize(int_raw)
        if is_text(int_raw) is no then
            give back "0"
        end
        set int_text to trim(int_raw)
        if int_text is "" then
            give back "0"
        end
        set int_negative to no
        if starts_with(int_text, "-") then
            set int_negative to yes
            set int_text to text.slice(int_text, 1, length(int_text) - 1)
        else if starts_with(int_text, "+") then
            set int_text to text.slice(int_text, 1, length(int_text) - 1)
        end
        set int_i to 0
        while int_i < length(int_text)
            if text.slice(int_text, int_i, 1) is not "0" then
                break
            end
            set int_i to int_i + 1
        end
        set int_text to text.slice(int_text, int_i, length(int_text) - int_i)
        if int_text is "" then
            give back "0"
        end
        if int_negative is yes then
            give back "-" + int_text
        end
        give back int_text
    end

    to int_text_abs(int_text)
        if starts_with(int_text, "-") then
            give back text.slice(int_text, 1, length(int_text) - 1)
        end
        give back int_text
    end

    to digit_at(dig_text, dig_index)
        set dig_value to text.index_of("0123456789", text.slice(dig_text, dig_index, 1))
        if dig_value is nothing then
            give back 0
        end
        give back dig_value
    end

    to unsigned_add_text(ua_left, ua_right)
        set ua_i to length(ua_left) - 1
        set ua_j to length(ua_right) - 1
        set ua_carry to 0
        set ua_digits to []
        while ua_i >= 0 or ua_j >= 0 or ua_carry > 0
            set ua_a to 0
            if ua_i >= 0 then
                set ua_a to CsvInspector.digit_at(ua_left, ua_i)
            end
            set ua_b to 0
            if ua_j >= 0 then
                set ua_b to CsvInspector.digit_at(ua_right, ua_j)
            end
            set ua_sum to ua_a + ua_b + ua_carry
            append("ua_digits", to_text(ua_sum % 10))
            set ua_carry to math.floor(ua_sum / 10)
            set ua_i to ua_i - 1
            set ua_j to ua_j - 1
        end
        set ua_out to ""
        set ua_k to length(ua_digits) - 1
        while ua_k >= 0
            set ua_out to ua_out + ua_digits[ua_k]
            set ua_k to ua_k - 1
        end
        give back CsvInspector.int_text_normalize(ua_out)
    end

    to unsigned_compare_text(uc_left, uc_right)
        set uc_a to CsvInspector.int_text_abs(uc_left)
        set uc_b to CsvInspector.int_text_abs(uc_right)
        if length(uc_a) < length(uc_b) then
            give back -1
        end
        if length(uc_a) > length(uc_b) then
            give back 1
        end
        if uc_a is uc_b then
            give back 0
        end
        set uc_pair to sort([uc_a, uc_b])
        if uc_pair[0] is uc_a then
            give back -1
        end
        give back 1
    end

    to unsigned_mul_text(um_left, um_right)
        set um_a to CsvInspector.int_text_abs(CsvInspector.int_text_normalize(um_left))
        set um_b to CsvInspector.int_text_abs(CsvInspector.int_text_normalize(um_right))
        if um_a is "0" or um_b is "0" then
            give back "0"
        end
        if length(um_a) > MAX_NUMERIC_DIGITS or length(um_b) > MAX_NUMERIC_DIGITS then
            give back "0"
        end
        if length(um_a) * length(um_b) > MAX_DECIMAL_WORK then
            give back "0"
        end
        set um_result to "0"
        set um_shift to 0
        set um_li to length(um_a) - 1
        while um_li >= 0
            set um_digit to CsvInspector.digit_at(um_a, um_li)
            if um_digit > 0 then
                set um_carry to 0
                set um_partial_digits to []
                set um_ri to length(um_b) - 1
                while um_ri >= 0
                    set um_prod to um_digit * CsvInspector.digit_at(um_b, um_ri) + um_carry
                    append("um_partial_digits", to_text(um_prod % 10))
                    set um_carry to math.floor(um_prod / 10)
                    set um_ri to um_ri - 1
                end
                if um_carry > 0 then
                    append("um_partial_digits", to_text(um_carry))
                end
                set um_partial to ""
                set um_pi to length(um_partial_digits) - 1
                while um_pi >= 0
                    set um_partial to um_partial + um_partial_digits[um_pi]
                    set um_pi to um_pi - 1
                end
                if um_shift > 0 then
                    set um_partial to um_partial + CsvInspector.repeat_zero_text(um_shift)
                end
                set um_result to CsvInspector.unsigned_add_text(um_result, um_partial)
            end
            set um_shift to um_shift + 1
            set um_li to um_li - 1
        end
        give back CsvInspector.int_text_normalize(um_result)
    end

    to unsigned_sub_text(us_left, us_right)
        // Requires left >= right as non-negative decimal integers.
        set us_i to length(us_left) - 1
        set us_j to length(us_right) - 1
        set us_borrow to 0
        set us_digits to []
        while us_i >= 0
            set us_a to CsvInspector.digit_at(us_left, us_i) - us_borrow
            set us_b to 0
            if us_j >= 0 then
                set us_b to CsvInspector.digit_at(us_right, us_j)
            end
            if us_a < us_b then
                set us_a to us_a + 10
                set us_borrow to 1
            else
                set us_borrow to 0
            end
            append("us_digits", to_text(us_a - us_b))
            set us_i to us_i - 1
            set us_j to us_j - 1
        end
        set us_out to ""
        set us_k to length(us_digits) - 1
        while us_k >= 0
            set us_out to us_out + us_digits[us_k]
            set us_k to us_k - 1
        end
        give back CsvInspector.int_text_normalize(us_out)
    end

    to int_text_add(int_left, int_right)
        set ia to CsvInspector.int_text_normalize(int_left)
        set ib to CsvInspector.int_text_normalize(int_right)
        if ia is "0" then
            give back ib
        end
        if ib is "0" then
            give back ia
        end
        set ia_neg to starts_with(ia, "-")
        set ib_neg to starts_with(ib, "-")
        set ia_mag to CsvInspector.int_text_abs(ia)
        set ib_mag to CsvInspector.int_text_abs(ib)
        if ia_neg is ib_neg then
            set ia_sum to CsvInspector.unsigned_add_text(ia_mag, ib_mag)
            if ia_neg is yes then
                give back "-" + ia_sum
            end
            give back ia_sum
        end
        set ia_cmp to CsvInspector.unsigned_compare_text(ia_mag, ib_mag)
        if ia_cmp is 0 then
            give back "0"
        end
        if ia_cmp > 0 then
            set ia_diff to CsvInspector.unsigned_sub_text(ia_mag, ib_mag)
            if ia_neg is yes then
                give back "-" + ia_diff
            end
            give back ia_diff
        end
        set ia_diff to CsvInspector.unsigned_sub_text(ib_mag, ia_mag)
        if ib_neg is yes then
            give back "-" + ia_diff
        end
        give back ia_diff
    end

    to int_text_compare(int_left, int_right)
        set ic_a to CsvInspector.int_text_normalize(int_left)
        set ic_b to CsvInspector.int_text_normalize(int_right)
        if ic_a is ic_b then
            give back 0
        end
        set ic_an to starts_with(ic_a, "-")
        set ic_bn to starts_with(ic_b, "-")
        if ic_an is yes and ic_bn is no then
            give back -1
        end
        if ic_an is no and ic_bn is yes then
            give back 1
        end
        set ic_mag to CsvInspector.unsigned_compare_text(ic_a, ic_b)
        if ic_an is yes then
            give back -ic_mag
        end
        give back ic_mag
    end

    to repeat_zero_text(rz_count)
        if rz_count <= 0 then
            give back ""
        end
        set rz_parts to []
        set rz_done to 0
        while rz_done < rz_count
            set rz_step to rz_count - rz_done
            if rz_step > 4096 then
                set rz_step to 4096
            end
            set rz_chunk to ""
            set rz_i to 0
            while rz_i < rz_step
                set rz_chunk to rz_chunk + "0"
                set rz_i to rz_i + 1
            end
            append("rz_parts", rz_chunk)
            set rz_done to rz_done + rz_step
        end
        give back text.join(rz_parts, "")
    end

    to decimal_parts_add(dpa_left, dpa_right)
        if length(to_text(dpa_left.digits)) > MAX_NUMERIC_DIGITS or length(to_text(dpa_right.digits)) > MAX_NUMERIC_DIGITS then
            give back {ok: no}
        end
        if dpa_left.sign is 0 then
            give back {ok: yes, sign: dpa_right.sign, digits: dpa_right.digits, exp_num: dpa_right.exp_num, exp_text: dpa_right.exp_text}
        end
        if dpa_right.sign is 0 then
            give back {ok: yes, sign: dpa_left.sign, digits: dpa_left.digits, exp_num: dpa_left.exp_num, exp_text: dpa_left.exp_text}
        end
        if dpa_left.exp_num is nothing or dpa_right.exp_num is nothing then
            give back {ok: no}
        end
        set dpa_sa to dpa_left.exp_num - (length(dpa_left.digits) - 1)
        set dpa_sb to dpa_right.exp_num - (length(dpa_right.digits) - 1)
        set dpa_min to dpa_sa
        if dpa_sb < dpa_min then
            set dpa_min to dpa_sb
        end
        set dpa_da to dpa_sa - dpa_min
        set dpa_db to dpa_sb - dpa_min
        if dpa_da < 0 or dpa_db < 0 or dpa_da > 4096 or dpa_db > 4096 then
            give back {ok: no}
        end
        set dpa_a to dpa_left.digits + CsvInspector.repeat_zero_text(dpa_da)
        set dpa_b to dpa_right.digits + CsvInspector.repeat_zero_text(dpa_db)
        set dpa_sign to 1
        set dpa_mag to ""
        if dpa_left.sign is dpa_right.sign then
            set dpa_sign to dpa_left.sign
            set dpa_mag to CsvInspector.unsigned_add_text(dpa_a, dpa_b)
        else
            set dpa_cmp to CsvInspector.unsigned_compare_text(dpa_a, dpa_b)
            if dpa_cmp is 0 then
                give back {ok: yes, sign: 0, digits: "", exp_num: 0, exp_text: "0"}
            end
            if dpa_cmp > 0 then
                set dpa_sign to dpa_left.sign
                set dpa_mag to CsvInspector.unsigned_sub_text(dpa_a, dpa_b)
            else
                set dpa_sign to dpa_right.sign
                set dpa_mag to CsvInspector.unsigned_sub_text(dpa_b, dpa_a)
            end
        end
        set dpa_mag to CsvInspector.int_text_normalize(dpa_mag)
        if dpa_mag is "0" then
            give back {ok: yes, sign: 0, digits: "", exp_num: 0, exp_text: "0"}
        end
        while length(dpa_mag) > 1 and ends_with(dpa_mag, "0")
            set dpa_mag to text.slice(dpa_mag, 0, length(dpa_mag) - 1)
            set dpa_min to dpa_min + 1
        end
        set dpa_exp to dpa_min + length(dpa_mag) - 1
        give back {ok: yes, sign: dpa_sign, digits: dpa_mag, exp_num: dpa_exp, exp_text: to_text(dpa_exp)}
    end

    to decimal_parts_to_text(dpt_parts)
        if dpt_parts.sign is 0 or dpt_parts.digits is "" then
            give back "0"
        end
        if length(to_text(dpt_parts.digits)) > MAX_NUMERIC_DIGITS then
            give back nothing
        end
        if dpt_parts.exp_num is nothing then
            give back nothing
        end
        set dpt_scale to dpt_parts.exp_num - (length(dpt_parts.digits) - 1)
        if dpt_scale > 4096 or dpt_scale < -4096 then
            give back nothing
        end
        set dpt_body to ""
        if dpt_scale >= 0 then
            set dpt_body to dpt_parts.digits + CsvInspector.repeat_zero_text(dpt_scale)
        else
            set dpt_pos to length(dpt_parts.digits) + dpt_scale
            if dpt_pos > 0 then
                set dpt_body to text.slice(dpt_parts.digits, 0, dpt_pos) + "." + text.slice(dpt_parts.digits, dpt_pos, length(dpt_parts.digits) - dpt_pos)
            else
                set dpt_body to "0." + CsvInspector.repeat_zero_text(-dpt_pos) + dpt_parts.digits
            end
        end
        if starts_with(dpt_body, ".") then
            set dpt_body to "0" + dpt_body
        end
        if dpt_parts.sign < 0 then
            give back "-" + dpt_body
        end
        give back dpt_body
    end

    to decimal_parts_mul(dpm_left, dpm_right)
        if dpm_left.sign is 0 or dpm_right.sign is 0 then
            give back {ok: yes, sign: 0, digits: "", exp_num: 0, exp_text: "0"}
        end
        if dpm_left.exp_num is nothing or dpm_right.exp_num is nothing then
            give back {ok: no}
        end
        if dpm_left.sign is dpm_right.sign then
            set dpm_sign to 1
        else
            set dpm_sign to -1
        end
        set dpm_left_len to length(to_text(dpm_left.digits))
        set dpm_right_len to length(to_text(dpm_right.digits))
        if dpm_left_len > MAX_NUMERIC_DIGITS or dpm_right_len > MAX_NUMERIC_DIGITS then
            give back {ok: no}
        end
        if dpm_left_len * dpm_right_len > MAX_DECIMAL_WORK then
            give back {ok: no}
        end
        set dpm_digits to CsvInspector.unsigned_mul_text(dpm_left.digits, dpm_right.digits)
        if dpm_digits is "" then
            give back {ok: no}
        end
        if dpm_digits is "0" then
            give back {ok: yes, sign: 0, digits: "", exp_num: 0, exp_text: "0"}
        end
        set dpm_exp to dpm_left.exp_num + dpm_right.exp_num + length(dpm_digits) - dpm_left_len - dpm_right_len + 1
        while length(dpm_digits) > 1 and ends_with(dpm_digits, "0")
            set dpm_digits to text.slice(dpm_digits, 0, length(dpm_digits) - 1)
            set dpm_exp to dpm_exp + 1
        end
        give back {ok: yes, sign: dpm_sign, digits: dpm_digits, exp_num: dpm_exp, exp_text: to_text(dpm_exp)}
    end

    to decimal_parts_negate(dpn_parts)
        if dpn_parts.sign is 0 then
            give back dpn_parts
        end
        set dpn_exp_text to dpn_parts.exp_text
        if dpn_exp_text is nothing then
            set dpn_exp_text to "0"
        end
        give back {ok: yes, sign: -dpn_parts.sign, digits: dpn_parts.digits, exp_num: dpn_parts.exp_num, exp_text: dpn_exp_text}
    end

    to decimal_sum_text(values)
        if not is_list(values) or length(values) is 0 then
            give back {ok: no, text: nothing}
        end
        set dsum_acc to {ok: yes, sign: 0, digits: "", exp_num: 0, exp_text: "0"}
        for each dsum_value in values
            set dsum_part to CsvInspector.numeric_parts(dsum_value)
            if dsum_part.ok is no or dsum_part.exp_num is nothing then
                give back {ok: no, text: nothing}
            end
            set dsum_acc to CsvInspector.decimal_parts_add(dsum_acc, dsum_part)
            if dsum_acc.ok is no then
                give back {ok: no, text: nothing}
            end
        end
        set dsum_text to CsvInspector.decimal_parts_to_text(dsum_acc)
        if dsum_text is nothing then
            give back {ok: no, text: nothing}
        end
        give back {ok: yes, text: dsum_text, parts: dsum_acc}
    end

    to decimal_divide_text(div_parts, div_count)
        if div_parts.sign is 0 then
            give back {ok: yes, text: "0"}
        end
        if div_parts.exp_num is nothing then
            give back {ok: no, text: nothing}
        end
        if not is_number(div_count) or div_count <= 0 then
            give back {ok: no, text: nothing}
        end
        set div_divisor to math.floor(div_count)
        if div_divisor <= 0 then
            give back {ok: no, text: nothing}
        end
        set div_scale to div_parts.exp_num - (length(div_parts.digits) - 1)
        set div_frac to 18
        if -div_scale > div_frac then
            set div_frac to -div_scale
        end
        if div_scale + div_frac < 0 or div_scale + div_frac > 4096 then
            give back {ok: no, text: nothing}
        end
        set div_work to div_parts.digits + CsvInspector.repeat_zero_text(div_scale + div_frac)
        if length(div_work) > 200000 then
            give back {ok: no, text: nothing}
        end
        set div_carry to 0
        set div_digits to []
        set div_i to 0
        while div_i < length(div_work)
            set div_value to div_carry * 10 + CsvInspector.digit_at(div_work, div_i)
            set div_digit to math.floor(div_value / div_divisor)
            set div_carry to div_value - div_digit * div_divisor
            append("div_digits", to_text(div_digit))
            set div_i to div_i + 1
        end
        set div_q to text.join(div_digits, "")
        if length(div_q) <= div_frac then
            set div_text to "0." + CsvInspector.repeat_zero_text(div_frac - length(div_q)) + div_q
        else
            set div_pos to length(div_q) - div_frac
            set div_text to text.slice(div_q, 0, div_pos) + "." + text.slice(div_q, div_pos, length(div_q) - div_pos)
        end
        while ends_with(div_text, "0")
            set div_text to text.slice(div_text, 0, length(div_text) - 1)
        end
        if ends_with(div_text, ".") then
            set div_text to text.slice(div_text, 0, length(div_text) - 1)
        end
        while length(div_text) > 1 and starts_with(div_text, "0") and not starts_with(div_text, "0.")
            set div_text to text.slice(div_text, 1, length(div_text) - 1)
        end
        if div_text is "" then
            set div_text to "0"
        end
        if div_parts.sign < 0 and div_text is not "0" then
            set div_text to "-" + div_text
        end
        give back {ok: yes, text: div_text}
    end

    to sort_numeric_raws(values)
        if not is_list(values) or length(values) < 2 then
            give back values
        end
        set snr_out to values
        set snr_size to length(snr_out)
        set snr_width to 1
        while snr_width < snr_size
            set snr_next to []
            set snr_start to 0
            while snr_start < snr_size
                set snr_mid to snr_start + snr_width
                if snr_mid > snr_size then
                    set snr_mid to snr_size
                end
                set snr_stop to snr_start + snr_width * 2
                if snr_stop > snr_size then
                    set snr_stop to snr_size
                end
                set snr_l to snr_start
                set snr_r to snr_mid
                while snr_l < snr_mid and snr_r < snr_stop
                    set snr_cmp to CsvInspector.numeric_text_compare(snr_out[snr_l], snr_out[snr_r])
                    if snr_cmp is nothing then
                        set snr_cmp to CsvInspector.compare_text(snr_out[snr_l], snr_out[snr_r])
                    end
                    if snr_cmp <= 0 then
                        append("snr_next", snr_out[snr_l])
                        set snr_l to snr_l + 1
                    else
                        append("snr_next", snr_out[snr_r])
                        set snr_r to snr_r + 1
                    end
                end
                while snr_l < snr_mid
                    append("snr_next", snr_out[snr_l])
                    set snr_l to snr_l + 1
                end
                while snr_r < snr_stop
                    append("snr_next", snr_out[snr_r])
                    set snr_r to snr_r + 1
                end
                set snr_start to snr_stop
            end
            set snr_out to snr_next
            set snr_width to snr_width * 2
        end
        give back snr_out
    end

    to numeric_parts(f18_ci_value)
        set f18_ci_text to ""
        if is_number(f18_ci_value) then
            if CsvInspector.is_finite_number(f18_ci_value) is no then
                give back {ok: no}
            end
            if f18_ci_value is 0 then
                give back {ok: yes, sign: 0, exp: 0, exp_num: 0, exp_text: "0", digits: ""}
            end
            set f18_ci_text to to_text(f18_ci_value)
        else if is_text(f18_ci_value) then
            set f18_ci_text to trim(f18_ci_value)
        else
            give back {ok: no}
        end
        if f18_ci_text is "" then
            give back {ok: no}
        end
        if length(f18_ci_text) > MAX_NUMERIC_TEXT_CHARS then
            give back {ok: no}
        end
        set f18_ci_match to nothing
        try
            set f18_ci_match to regex.match(f18_ci_text, "^([+-]?)([0-9]*)([.][0-9]*)?([eE][+-]?[0-9]+)?$")
        catch f18_ci_error
            set f18_ci_match to nothing
        end
        if f18_ci_match is nothing then
            give back {ok: no}
        end
        set f18_ci_int to f18_ci_match.groups[2]
        if f18_ci_int is nothing then
            set f18_ci_int to ""
        end
        set f18_ci_frac to ""
        if f18_ci_match.groups[3] is not nothing then
            set f18_ci_frac to f18_ci_match.groups[3]
        end
        if length(f18_ci_frac) > 0 then
            set f18_ci_frac to text.slice(f18_ci_frac, 1, length(f18_ci_frac) - 1)
        end
        set f18_ci_exp_text to "0"
        if f18_ci_match.groups[4] is not nothing then
            set f18_ci_exp_raw to text.slice(f18_ci_match.groups[4], 1, length(f18_ci_match.groups[4]) - 1)
            set f18_ci_exp_text to CsvInspector.int_text_normalize(f18_ci_exp_raw)
        end
        set f18_ci_combined to f18_ci_int + f18_ci_frac
        if length(f18_ci_combined) is 0 or length(f18_ci_combined) > MAX_NUMERIC_DIGITS then
            give back {ok: no}
        end
        set f18_ci_lead to 0
        while f18_ci_lead < length(f18_ci_combined)
            if text.slice(f18_ci_combined, f18_ci_lead, 1) is not "0" then
                break
            end
            set f18_ci_lead to f18_ci_lead + 1
        end
        if f18_ci_lead is length(f18_ci_combined) then
            give back {ok: yes, sign: 0, exp: 0, exp_num: 0, exp_text: "0", digits: ""}
        end
        set f18_ci_digits to text.slice(f18_ci_combined, f18_ci_lead, length(f18_ci_combined) - f18_ci_lead)
        while length(f18_ci_digits) > 1 and ends_with(f18_ci_digits, "0")
            set f18_ci_digits to text.slice(f18_ci_digits, 0, length(f18_ci_digits) - 1)
        end
        set f18_ci_sign to 1
        if f18_ci_match.groups[1] is "-" then
            set f18_ci_sign to -1
        end
        set f18_ci_offset to length(f18_ci_int) - f18_ci_lead - 1
        set f18_ci_sci_text to CsvInspector.int_text_add(f18_ci_exp_text, to_text(f18_ci_offset))
        set f18_ci_exp_num to nothing
        if length(CsvInspector.int_text_abs(f18_ci_sci_text)) <= 9 then
            try
                set f18_ci_candidate_exp to to_number(f18_ci_sci_text)
                if CsvInspector.is_finite_number(f18_ci_candidate_exp) is yes then
                    set f18_ci_exp_num to f18_ci_candidate_exp
                end
            catch f18_ci_error
                set f18_ci_exp_num to nothing
            end
        end
        give back {ok: yes, sign: f18_ci_sign, exp: f18_ci_exp_num, exp_num: f18_ci_exp_num, exp_text: f18_ci_sci_text, digits: f18_ci_digits}
    end

    to padded_digits(f18_ci_digits, f18_ci_width)
        set f18_ci_out to f18_ci_digits
        while length(f18_ci_out) < f18_ci_width
            set f18_ci_out to f18_ci_out + "0"
        end
        give back f18_ci_out
    end

    to numeric_parts_compare(f18_ci_left, f18_ci_right)
        if f18_ci_left.sign < f18_ci_right.sign then
            give back -1
        end
        if f18_ci_left.sign > f18_ci_right.sign then
            give back 1
        end
        if f18_ci_left.sign is 0 then
            give back 0
        end
        set f18_ci_exp_cmp to CsvInspector.int_text_compare(f18_ci_left.exp_text, f18_ci_right.exp_text)
        if f18_ci_exp_cmp < 0 then
            if f18_ci_left.sign > 0 then
                give back -1
            end
            give back 1
        end
        if f18_ci_exp_cmp > 0 then
            if f18_ci_left.sign > 0 then
                give back 1
            end
            give back -1
        end
        set f18_ci_width to length(f18_ci_left.digits)
        if length(f18_ci_right.digits) > f18_ci_width then
            set f18_ci_width to length(f18_ci_right.digits)
        end
        set f18_ci_a to CsvInspector.padded_digits(f18_ci_left.digits, f18_ci_width)
        set f18_ci_b to CsvInspector.padded_digits(f18_ci_right.digits, f18_ci_width)
        if f18_ci_a is f18_ci_b then
            give back 0
        end
        set f18_ci_mag to 1
        set f18_ci_pair to sort([f18_ci_a, f18_ci_b])
        if f18_ci_pair[0] is f18_ci_a then
            set f18_ci_mag to -1
        end
        if f18_ci_left.sign < 0 then
            give back -f18_ci_mag
        end
        give back f18_ci_mag
    end

    to numeric_text_compare(f18_ci_left, f18_ci_right)
        set f18_ci_a to CsvInspector.numeric_parts(f18_ci_left)
        set f18_ci_b to CsvInspector.numeric_parts(f18_ci_right)
        if f18_ci_a.ok is no or f18_ci_b.ok is no then
            give back nothing
        end
        give back CsvInspector.numeric_parts_compare(f18_ci_a, f18_ci_b)
    end

    to cell_equals(f18_actual, f18_ci_wanted)
        set f18_actual_text to to_text(f18_actual)
        set f18_wanted_text to to_text(f18_ci_wanted)
        if f18_actual_text is f18_wanted_text then
            give back yes
        end
        if lowercase(f18_actual_text) is lowercase(f18_wanted_text) then
            give back yes
        end
        set f18_ci_comparison to CsvInspector.numeric_text_compare(f18_actual_text, f18_wanted_text)
        if f18_ci_comparison is not nothing then
            if f18_ci_comparison is 0 then
                give back yes
            end
        end
        give back no
    end

    to compare_values(f19_ci_left, f19_ci_right)
        set f19_ci_a to CsvInspector.numeric_parts(f19_ci_left)
        set f19_ci_b to CsvInspector.numeric_parts(f19_ci_right)
        if f19_ci_a.ok is yes and f19_ci_b.ok is yes then
            give back CsvInspector.numeric_parts_compare(f19_ci_a, f19_ci_b)
        end
        if f19_ci_a.ok is yes then
            give back -1
        end
        if f19_ci_b.ok is yes then
            give back 1
        end
        give back CsvInspector.compare_text(f19_ci_left, f19_ci_right)
    end

    to compare_text(f20_ci_left, f20_ci_right)
        set f20_ci_left_text to lowercase(to_text(f20_ci_left))
        set f20_ci_right_text to lowercase(to_text(f20_ci_right))
        if f20_ci_left_text is f20_ci_right_text then
            give back 0
        end
        set f20_ci_pair to sort([f20_ci_left_text, f20_ci_right_text])
        if f20_ci_pair[0] is f20_ci_left_text then
            give back -1
        end
        give back 1
    end

    to sort_key_for_value(h2_value)
        set h2_text to to_text(h2_value)
        give back {text: h2_text, lower: lowercase(h2_text), parts: CsvInspector.numeric_parts(h2_text)}
    end

    to compare_sort_keys(h2_left, h2_right, h2_descending)
        if h2_left.text is "" and h2_right.text is "" then
            give back 0
        end
        if h2_left.text is "" then
            give back 1
        end
        if h2_right.text is "" then
            give back -1
        end
        set h2_cmp to 0
        if h2_left.parts.ok is yes and h2_right.parts.ok is yes then
            set h2_cmp to CsvInspector.numeric_parts_compare(h2_left.parts, h2_right.parts)
        else if h2_left.parts.ok is yes then
            set h2_cmp to -1
        else if h2_right.parts.ok is yes then
            set h2_cmp to 1
        else if h2_left.lower is not h2_right.lower then
            set h2_pair to sort([h2_left.lower, h2_right.lower])
            if h2_pair[0] is h2_left.lower then
                set h2_cmp to -1
            else
                set h2_cmp to 1
            end
        end
        if h2_descending is yes then
            give back -h2_cmp
        end
        give back h2_cmp
    end

    to sort_rows(f21_ci_table, f21_ci_column, f21_ci_descending)
        if CsvInspector.table_shape_valid(f21_ci_table) is no then
            give back CsvInspector.invalid_table_result("invalid table for sort_rows")
        end
        set f21_ci_index to CsvInspector.column_index(f21_ci_table, f21_ci_column)
        if f21_ci_index is nothing then
            give back f21_ci_table
        end
        set f21_ci_descending_flag to no
        if f21_ci_descending is yes then
            set f21_ci_descending_flag to yes
        end
        set f21_ci_size to length(f21_ci_table.rows)
        if f21_ci_size > MAX_SORT_ROWS then
            give back {headers: f21_ci_table.headers, rows: [], errors: [{row: 0, message: "sort exceeds row limit"}], ok: no, message: "sort exceeds row limit"}
        end
        set f21_ci_items to []
        set f21_ci_input_bytes to 0
        for each f21_ci_row in f21_ci_table.rows
            set f21_ci_cell_text to to_text(CsvInspector.cell(f21_ci_row, f21_ci_index))
            if length(f21_ci_cell_text) > MAX_SORT_CELL_CHARS then
                give back {headers: f21_ci_table.headers, rows: [], errors: [{row: 0, message: "sort work budget exceeded"}], ok: no, message: "sort work budget exceeded"}
            end
            set f21_ci_input_bytes to f21_ci_input_bytes + length(f21_ci_cell_text) + 1
            if f21_ci_input_bytes > MAX_SORT_BYTE_WORK then
                give back {headers: f21_ci_table.headers, rows: [], errors: [{row: 0, message: "sort work budget exceeded"}], ok: no, message: "sort work budget exceeded"}
            end
            append("f21_ci_items", {row: f21_ci_row, key: CsvInspector.sort_key_for_value(f21_ci_cell_text)})
        end
        set f21_ci_work to 0
        set f21_ci_width to 1
        while f21_ci_width < f21_ci_size
            set f21_ci_next_items to []
            set f21_ci_start to 0
            while f21_ci_start < f21_ci_size
                set f21_ci_middle to f21_ci_start + f21_ci_width
                if f21_ci_middle > f21_ci_size then
                    set f21_ci_middle to f21_ci_size
                end
                set f21_ci_stop to f21_ci_start + f21_ci_width * 2
                if f21_ci_stop > f21_ci_size then
                    set f21_ci_stop to f21_ci_size
                end
                set f21_ci_left to f21_ci_start
                set f21_ci_right to f21_ci_middle
                while f21_ci_left < f21_ci_middle and f21_ci_right < f21_ci_stop
                    set f21_ci_left_key to f21_ci_items[f21_ci_left].key
                    set f21_ci_right_key to f21_ci_items[f21_ci_right].key
                    set f21_ci_work to f21_ci_work + length(f21_ci_left_key.text) + length(f21_ci_right_key.text) + 1
                    if f21_ci_work > MAX_SORT_WORK then
                        give back {headers: f21_ci_table.headers, rows: [], errors: [{row: 0, message: "sort work budget exceeded"}], ok: no, message: "sort work budget exceeded"}
                    end
                    set f21_ci_order to CsvInspector.compare_sort_keys(f21_ci_left_key, f21_ci_right_key, f21_ci_descending_flag)
                    if f21_ci_order <= 0 then
                        append("f21_ci_next_items", f21_ci_items[f21_ci_left])
                        set f21_ci_left to f21_ci_left + 1
                    else
                        append("f21_ci_next_items", f21_ci_items[f21_ci_right])
                        set f21_ci_right to f21_ci_right + 1
                    end
                end
                while f21_ci_left < f21_ci_middle
                    append("f21_ci_next_items", f21_ci_items[f21_ci_left])
                    set f21_ci_left to f21_ci_left + 1
                end
                while f21_ci_right < f21_ci_stop
                    append("f21_ci_next_items", f21_ci_items[f21_ci_right])
                    set f21_ci_right to f21_ci_right + 1
                end
                set f21_ci_start to f21_ci_stop
            end
            set f21_ci_items to f21_ci_next_items
            set f21_ci_width to f21_ci_width * 2
        end
        set f21_ci_out to []
        for each f21_ci_item in f21_ci_items
            append("f21_ci_out", f21_ci_item.row)
        end
        give back CsvInspector.preserve_table_metadata(f21_ci_table, {headers: f21_ci_table.headers, rows: f21_ci_out})
    end

    to compare_rows_for_sort(f22_left_row, f22_right_row, f22_ci_index, f22_ci_descending)
        set f22_ci_left to CsvInspector.cell(f22_left_row, f22_ci_index)
        set f22_ci_right to CsvInspector.cell(f22_right_row, f22_ci_index)
        if f22_ci_left is "" and f22_ci_right is "" then
            give back 0
        end
        if f22_ci_left is "" then
            give back 1
        end
        if f22_ci_right is "" then
            give back -1
        end
        set f22_ci_comparison to CsvInspector.compare_values(f22_ci_left, f22_ci_right)
        if f22_ci_descending is yes then
            give back -f22_ci_comparison
        end
        give back f22_ci_comparison
    end

    to stats(f23_ci_table)
        set f23_ci_out to []
        if f23_ci_table is nothing or not is_record(f23_ci_table) then
            give back f23_ci_out
        end
        if not is_list(f23_ci_table.headers) or not is_list(f23_ci_table.rows) then
            give back f23_ci_out
        end
        set f23_ci_rows to length(f23_ci_table.rows)
        if f23_ci_rows > MAX_STATS_ROWS then
            give back f23_ci_out
        end
        set f23_ci_headers to length(f23_ci_table.headers)
        if f23_ci_headers > MAX_STATS_COLUMNS then
            give back f23_ci_out
        end
        set f23_ci_work to 0
        set f23_ci_i to 0
        while f23_ci_i < f23_ci_headers
            if f23_ci_work + f23_ci_rows > MAX_STATS_WORK then
                give back f23_ci_out
            end
            set f23_ci_work to f23_ci_work + f23_ci_rows
            append("f23_ci_out", CsvInspector.column_stats(f23_ci_table, f23_ci_i))
            set f23_ci_i to f23_ci_i + 1
        end
        give back f23_ci_out
    end

    to stats_for_column(f24_ci_table, f24_ci_name)
        if f24_ci_table is nothing or not is_record(f24_ci_table) then
            give back nothing
        end
        if not is_list(f24_ci_table.rows) or not is_list(f24_ci_table.headers) then
            give back nothing
        end
        if length(f24_ci_table.rows) > MAX_STATS_ROWS or length(f24_ci_table.headers) > MAX_STATS_COLUMNS then
            give back nothing
        end
        set f24_ci_index to CsvInspector.column_index(f24_ci_table, f24_ci_name)
        if f24_ci_index is nothing then
            give back nothing
        end
        give back CsvInspector.column_stats(f24_ci_table, f24_ci_index)
    end

    to exact_stat_value(f25_ci_raw, f25_ci_number)
        if f25_ci_number is nothing then
            give back trim(to_text(f25_ci_raw))
        end
        set f25_ci_cmp to CsvInspector.numeric_text_compare(trim(to_text(f25_ci_raw)), to_text(f25_ci_number))
        if f25_ci_cmp is not nothing then
            if f25_ci_cmp is 0 then
                give back f25_ci_number
            end
        end
        give back trim(to_text(f25_ci_raw))
    end

    to exact_stat_numeric(f25_ci_raw)
        set f25_ci_trimmed to trim(to_text(f25_ci_raw))
        set f25_ci_num to CsvInspector.number_or_nothing(f25_ci_trimmed)
        if f25_ci_num is nothing then
            give back nothing
        end
        set f25_ci_cmp to CsvInspector.numeric_text_compare(f25_ci_trimmed, to_text(f25_ci_num))
        if f25_ci_cmp is not nothing then
            if f25_ci_cmp is 0 then
                give back f25_ci_num
            end
        end
        give back f25_ci_trimmed
    end

    to column_stats(f25_ci_table, f25_ci_index)
        if f25_ci_table is nothing or not is_record(f25_ci_table) then
            give back nothing
        end
        if not is_list(f25_ci_table.rows) or not is_list(f25_ci_table.headers) then
            give back nothing
        end
        if length(f25_ci_table.rows) > MAX_STATS_ROWS or length(f25_ci_table.headers) > MAX_STATS_COLUMNS then
            give back nothing
        end
        if f25_ci_index is nothing or f25_ci_index < 0 or f25_ci_index >= length(f25_ci_table.headers) then
            give back nothing
        end
        set f25_ci_present to []
        set f25_ci_numbers to []
        set f25_ci_number_raws to []
        set f25_ci_bytes to 0
        for each f25_row in f25_ci_table.rows
            set f25_ci_value to CsvInspector.cell(f25_row, f25_ci_index)
            set f25_ci_value_text to to_text(f25_ci_value)
            if length(f25_ci_value_text) > MAX_STATS_CELL_CHARS then
                give back nothing
            end
            set f25_ci_bytes to f25_ci_bytes + length(f25_ci_value_text) + 1
            if f25_ci_bytes > MAX_STATS_WORK then
                give back nothing
            end
            if f25_ci_value is not "" then
                append("f25_ci_present", f25_ci_value)
                set f25_ci_number to CsvInspector.number_or_nothing(f25_ci_value)
                if f25_ci_number is not nothing then
                    append("f25_ci_numbers", f25_ci_number)
                    append("f25_ci_number_raws", trim(to_text(f25_ci_value)))
                end
            end
        end
        set f25_ci_counter to collections.counter(f25_ci_present)
        set f25_ci_result to {
            name: f25_ci_table.headers[f25_ci_index],
            count: length(f25_ci_table.rows),
            present: length(f25_ci_present),
            missing: length(f25_ci_table.rows) - length(f25_ci_present),
            numeric: length(f25_ci_numbers),
            distinct: length(f25_ci_counter.counts),
            min: nothing,
            max: nothing,
            sum: nothing,
            mean: nothing,
            median: nothing,
            variance: nothing,
            stddev: nothing,
            top: nothing,
            top_count: 0
        }
        if length(f25_ci_numbers) > 0 then
            set f25_ci_min_raw to f25_ci_number_raws[0]
            set f25_ci_max_raw to f25_ci_number_raws[0]
            for each f25_ci_raw in f25_ci_number_raws
                set f25_ci_cmp_min to CsvInspector.numeric_text_compare(f25_ci_raw, f25_ci_min_raw)
                if f25_ci_cmp_min is not nothing then
                    if f25_ci_cmp_min < 0 then
                        set f25_ci_min_raw to f25_ci_raw
                    end
                end
                set f25_ci_cmp_max to CsvInspector.numeric_text_compare(f25_ci_raw, f25_ci_max_raw)
                if f25_ci_cmp_max is not nothing then
                    if f25_ci_cmp_max > 0 then
                        set f25_ci_max_raw to f25_ci_raw
                    end
                end
            end
            set f25_ci_sorted to sort(f25_ci_numbers)
            set f25_ci_sorted_raws to CsvInspector.sort_numeric_raws(f25_ci_number_raws)
            set f25_ci_result.min to CsvInspector.exact_stat_value(f25_ci_min_raw, CsvInspector.number_or_nothing(f25_ci_min_raw))
            set f25_ci_result.max to CsvInspector.exact_stat_value(f25_ci_max_raw, CsvInspector.number_or_nothing(f25_ci_max_raw))
            set f25_ci_raw_count to length(f25_ci_sorted_raws)
            set f25_ci_median_raw to f25_ci_sorted_raws[floor(f25_ci_raw_count / 2)]
            if f25_ci_raw_count mod 2 is 1 then
                set f25_ci_median_exact to f25_ci_median_raw
            else
                set f25_ci_median_pair to CsvInspector.decimal_sum_text([f25_ci_sorted_raws[f25_ci_raw_count / 2 - 1], f25_ci_sorted_raws[f25_ci_raw_count / 2]])
                set f25_ci_median_exact to nothing
                if f25_ci_median_pair.ok is yes then
                    set f25_ci_median_div to CsvInspector.decimal_divide_text(f25_ci_median_pair.parts, 2)
                    if f25_ci_median_div.ok is yes then
                        set f25_ci_median_exact to f25_ci_median_div.text
                    end
                end
            end
            if f25_ci_median_exact is not nothing then
                set f25_ci_result.median to CsvInspector.exact_stat_value(f25_ci_median_exact, CsvInspector.number_or_nothing(f25_ci_median_exact))
            else
                set f25_ci_result.median to CsvInspector.median_of_sorted(f25_ci_sorted)
            end
            // Use exact decimal arithmetic across the full finite range so
            // close large values (for example 1e200 and 1e200 + 1) retain
            // their difference in sum, mean, and variance.
            set f25_ci_exact_sum to CsvInspector.decimal_sum_text(f25_ci_number_raws)
            if f25_ci_exact_sum.ok is yes then
                set f25_ci_result.sum to CsvInspector.exact_stat_numeric(f25_ci_exact_sum.text)
                set f25_ci_exact_mean to CsvInspector.decimal_divide_text(f25_ci_exact_sum.parts, length(f25_ci_number_raws))
                if f25_ci_exact_mean.ok is yes then
                    set f25_ci_result.mean to CsvInspector.exact_stat_numeric(f25_ci_exact_mean.text)
                    set f25_ci_mean_parts to CsvInspector.numeric_parts(f25_ci_exact_mean.text)
                    if f25_ci_mean_parts.ok is yes and f25_ci_mean_parts.exp_num is not nothing then
                        set f25_ci_neg_mean to CsvInspector.decimal_parts_negate(f25_ci_mean_parts)
                        set f25_ci_dev_squares to []
                        set f25_ci_dev_ok to yes
                        for each f25_ci_raw_dev in f25_ci_number_raws
                            set f25_ci_raw_parts to CsvInspector.numeric_parts(f25_ci_raw_dev)
                            if f25_ci_raw_parts.ok is no or f25_ci_raw_parts.exp_num is nothing then
                                set f25_ci_dev_ok to no
                                break
                            end
                            set f25_ci_dev to CsvInspector.decimal_parts_add(f25_ci_raw_parts, f25_ci_neg_mean)
                            if f25_ci_dev.ok is no then
                                set f25_ci_dev_ok to no
                                break
                            end
                            set f25_ci_sq to CsvInspector.decimal_parts_mul(f25_ci_dev, f25_ci_dev)
                            if f25_ci_sq.ok is no then
                                set f25_ci_dev_ok to no
                                break
                            end
                            set f25_ci_sq_text to CsvInspector.decimal_parts_to_text(f25_ci_sq)
                            if f25_ci_sq_text is nothing then
                                set f25_ci_dev_ok to no
                                break
                            end
                            append("f25_ci_dev_squares", f25_ci_sq_text)
                        end
                        if f25_ci_dev_ok is yes then
                            set f25_ci_sq_sum to CsvInspector.decimal_sum_text(f25_ci_dev_squares)
                            if f25_ci_sq_sum.ok is yes then
                                set f25_ci_exact_var to CsvInspector.decimal_divide_text(f25_ci_sq_sum.parts, length(f25_ci_number_raws))
                                if f25_ci_exact_var.ok is yes then
                                    set f25_ci_result.variance to CsvInspector.exact_stat_numeric(f25_ci_exact_var.text)
                                    set f25_ci_exact_var_num to CsvInspector.number_or_nothing(f25_ci_exact_var.text)
                                    if f25_ci_exact_var_num is not nothing and f25_ci_exact_var_num >= 0 then
                                        set f25_ci_result.stddev to sqrt(f25_ci_exact_var_num)
                                    end
                                end
                            end
                        end
                    end
                end
            end
            if f25_ci_result.sum is nothing or f25_ci_result.mean is nothing or f25_ci_result.variance is nothing or f25_ci_result.stddev is nothing then
                set f25_ci_large to CsvInspector.large_number_stats(f25_ci_numbers, f25_ci_sorted)
                if f25_ci_result.sum is nothing then
                    set f25_ci_result.sum to f25_ci_large.sum
                end
                if f25_ci_result.mean is nothing then
                    set f25_ci_result.mean to f25_ci_large.mean
                end
                if f25_ci_result.variance is nothing then
                    set f25_ci_result.variance to f25_ci_large.variance
                end
                if f25_ci_result.stddev is nothing then
                    set f25_ci_result.stddev to f25_ci_large.stddev
                end
            end
        end
        if length(f25_ci_counter.counts) > 0 then
            set f25_ci_common to collections.most_common(f25_ci_counter)
            set f25_ci_result.top to f25_ci_common[0][0]
            set f25_ci_result.top_count to f25_ci_common[0][1]
        end
        give back f25_ci_result
    end

    to magnitude_of(f26_ci_value)
        if f26_ci_value < 0 then
            give back -f26_ci_value
        end
        give back f26_ci_value
    end

    to large_number_stats(f26_ci_numbers, f26_ci_sorted)
        set f26_ci_size to length(f26_ci_numbers)
        set f26_ci_scale to CsvInspector.magnitude_of(f26_ci_sorted[0])
        set f26_ci_last to CsvInspector.magnitude_of(f26_ci_sorted[f26_ci_size - 1])
        if f26_ci_last > f26_ci_scale then
            set f26_ci_scale to f26_ci_last
        end
        set f26_ci_result to {sum: nothing, mean: nothing, variance: nothing, stddev: nothing}
        if f26_ci_scale is 0 then
            set f26_ci_result.sum to 0
            set f26_ci_result.mean to 0
            set f26_ci_result.variance to 0
            set f26_ci_result.stddev to 0
            give back f26_ci_result
        end
        set f26_ci_sum_scaled to 0
        for each f26_ci_number in f26_ci_numbers
            set f26_ci_sum_scaled to f26_ci_sum_scaled + f26_ci_number / f26_ci_scale
        end
        set f26_ci_mean to f26_ci_scale * (f26_ci_sum_scaled / f26_ci_size)
        set f26_ci_result.mean to f26_ci_mean
        if f26_ci_sum_scaled is 0 then
            set f26_ci_result.sum to 0
        else if CsvInspector.magnitude_of(f26_ci_sum_scaled) <= 1.7e308 / f26_ci_scale then
            set f26_ci_result.sum to f26_ci_scale * f26_ci_sum_scaled
        end
        set f26_ci_mean_scaled to f26_ci_mean / f26_ci_scale
        set f26_ci_variance_scaled to 0
        for each f26_ci_number in f26_ci_numbers
            set f26_ci_difference to f26_ci_number / f26_ci_scale - f26_ci_mean_scaled
            set f26_ci_variance_scaled to f26_ci_variance_scaled + f26_ci_difference * f26_ci_difference
        end
        set f26_ci_variance_scaled to f26_ci_variance_scaled / f26_ci_size
        set f26_ci_std_scaled to sqrt(f26_ci_variance_scaled)
        if f26_ci_std_scaled is 0 then
            set f26_ci_result.variance to 0
            set f26_ci_result.stddev to 0
        else if f26_ci_scale <= 1.7e308 / f26_ci_std_scaled then
            set f26_ci_result.stddev to f26_ci_scale * f26_ci_std_scaled
            if f26_ci_result.stddev <= 1e150 then
                set f26_ci_result.variance to f26_ci_result.stddev * f26_ci_result.stddev
            end
        end
        give back f26_ci_result
    end

    to median_of_sorted(f26_ci_sorted)
        set f26_ci_size to length(f26_ci_sorted)
        if f26_ci_size is 0 then
            give back nothing
        end
        if f26_ci_size mod 2 is 1 then
            give back f26_ci_sorted[floor(f26_ci_size / 2)]
        end
        set f26_ci_upper to f26_ci_size / 2
        set f26_ci_lower to f26_ci_upper - 1
        give back f26_ci_sorted[f26_ci_lower] / 2 + f26_ci_sorted[f26_ci_upper] / 2
    end

    to number_or_nothing(f27_ci_value)
        if is_number(f27_ci_value) then
            if CsvInspector.is_finite_number(f27_ci_value) is no then
                give back nothing
            end
            give back f27_ci_value
        end
        if is_text(f27_ci_value) is no then
            give back nothing
        end
        set f27_ci_trimmed to trim(f27_ci_value)
        if f27_ci_trimmed is "" then
            give back nothing
        end
        set f27_ci_result to nothing
        try
            set f27_ci_result to to_number(f27_ci_trimmed)
        catch f27_error
            set f27_ci_result to nothing
        end
        if f27_ci_result is not nothing then
            if CsvInspector.is_finite_number(f27_ci_result) is no then
                set f27_ci_result to nothing
            end
        end
        give back f27_ci_result
    end

    to to_number_or(f28_ci_value, f28_fallback)
        set f28_ci_result to CsvInspector.number_or_nothing(f28_ci_value)
        if f28_ci_result is nothing then
            give back f28_fallback
        end
        give back f28_ci_result
    end

    to render(f29_ci_table)
        give back CsvInspector.render_with_width(f29_ci_table, DEFAULT_MAX_WIDTH)
    end

    to render_within_budget(f30_ci_table)
        if f30_ci_table is nothing or not is_record(f30_ci_table) then
            give back no
        end
        if not is_list(f30_ci_table.headers) or not is_list(f30_ci_table.rows) then
            give back no
        end
        set f30_ci_headers to length(f30_ci_table.headers)
        set f30_ci_rows to length(f30_ci_table.rows)
        if f30_ci_headers is 0 then
            if f30_ci_rows > MAX_RENDER_CELLS then
                give back no
            end
        else
            if f30_ci_rows + 1 > MAX_RENDER_CELLS then
                give back no
            end
            if f30_ci_headers > math.floor(MAX_RENDER_CELLS / (f30_ci_rows + 1)) then
                give back no
            end
        end
        if CsvInspector.json_budget({headers: f30_ci_table.headers, rows: f30_ci_table.rows}, 0) < 0 then
            give back no
        end
        give back yes
    end

    to render_with_width(f30_ci_table, f30_max_width)
        if CsvInspector.render_within_budget(f30_ci_table) is no then
            give back "Error: render exceeds cell limit"
        end
        set f30_ci_number to CsvInspector.number_or_nothing(f30_max_width)
        if f30_ci_number is nothing then
            set f30_ci_number to DEFAULT_MAX_WIDTH
        end
        set f30_ci_limit to math.floor(f30_ci_number)
        if f30_ci_limit < 4 then
            set f30_ci_limit to 4
        end
        if f30_ci_limit > MAX_RENDER_WIDTH then
            set f30_ci_limit to MAX_RENDER_WIDTH
        end
        set f30_ci_widths to CsvInspector.column_widths(f30_ci_table, f30_ci_limit)
        set f30_ci_lines to []
        set f30_ci_header_cells to []
        set f30_ci_i to 0
        while f30_ci_i < length(f30_ci_table.headers)
            append("f30_ci_header_cells", CsvInspector.pad_cell(f30_ci_table.headers[f30_ci_i], f30_ci_widths[f30_ci_i]))
            set f30_ci_i to f30_ci_i + 1
        end
        append("f30_ci_lines", text.join(f30_ci_header_cells, " | "))
        set f30_ci_separator_cells to []
        for each f30_ci_width in f30_ci_widths
            append("f30_ci_separator_cells", CsvInspector.repeat_text("-", f30_ci_width))
        end
        append("f30_ci_lines", text.join(f30_ci_separator_cells, "-+-"))
        if length(f30_ci_table.rows) is 0 then
            append("f30_ci_lines", "(no rows)")
        else
            for each f30_row in f30_ci_table.rows
                set f30_ci_cells to []
                set f30_ci_column to 0
                while f30_ci_column < length(f30_ci_table.headers)
                    append("f30_ci_cells", CsvInspector.pad_cell(CsvInspector.cell(f30_row, f30_ci_column), f30_ci_widths[f30_ci_column]))
                    set f30_ci_column to f30_ci_column + 1
                end
                append("f30_ci_lines", text.join(f30_ci_cells, " | "))
            end
        end
        give back text.join(f30_ci_lines, "\n")
    end

    to column_widths(f31_ci_table, f31_ci_limit)
        if CsvInspector.render_within_budget(f31_ci_table) is no then
            give back []
        end
        set f31_ci_widths to []
        set f31_ci_i to 0
        while f31_ci_i < length(f31_ci_table.headers)
            set f31_ci_width to length(CsvInspector.display_cell(f31_ci_table.headers[f31_ci_i]))
            if f31_ci_width > f31_ci_limit then
                set f31_ci_width to f31_ci_limit
            end
            for each f31_row in f31_ci_table.rows
                set f31_ci_cell_width to length(CsvInspector.display_cell(CsvInspector.cell(f31_row, f31_ci_i)))
                if f31_ci_cell_width > f31_ci_width then
                    set f31_ci_width to f31_ci_cell_width
                end
            end
            if f31_ci_width > f31_ci_limit then
                set f31_ci_width to f31_ci_limit
            end
            append("f31_ci_widths", f31_ci_width)
            set f31_ci_i to f31_ci_i + 1
        end
        give back f31_ci_widths
    end

    to display_cell(f32_ci_value)
        set f32_ci_out to CsvInspector.sanitize_control_text(to_text(f32_ci_value))
        set f32_ci_out to text.replace(f32_ci_out, "\r", " ")
        set f32_ci_out to text.replace(f32_ci_out, "\n", " ")
        set f32_ci_out to text.replace(f32_ci_out, "\t", " ")
        give back f32_ci_out
    end

    to escape_for_terminal(f32_ci_value)
        give back CsvInspector.sanitize_control_text(to_text(f32_ci_value))
    end

    to sanitize_control_text(f32_ci_text)
        give back CsvInspector.sanitize_text_model(f32_ci_text, no)
    end

    to sanitize_structured_text(f32_ci_text)
        give back CsvInspector.sanitize_text_model(f32_ci_text, yes)
    end

    to sanitize_text_model(f32_ci_text, f32_ci_keep_layout)
        if is_text(f32_ci_text) is no then
            give back to_text(f32_ci_text)
        end
        try
            if regex.is_match(f32_ci_text, "^[\u0020-\u007E]*$") is yes then
                give back f32_ci_text
            end
        catch error
            set f32_ci_regex_problem to nothing
        end
        set f32_ci_bytes to bytes.from_text(f32_ci_text)
        set f32_ci_length to length(f32_ci_bytes)
        set f32_ci_out to []
        set f32_ci_index to 0
        while f32_ci_index < f32_ci_length
            set f32_ci_byte to f32_ci_bytes[f32_ci_index]
            set f32_ci_width to 1
            set f32_ci_keep to yes
            set f32_ci_replace to no
            set f32_ci_valid to yes
            if f32_ci_byte < 32 then
                if f32_ci_keep_layout is yes and (f32_ci_byte is 9 or f32_ci_byte is 10 or f32_ci_byte is 13) then
                    set f32_ci_keep to yes
                else
                    set f32_ci_replace to yes
                end
            else if f32_ci_byte is 127 then
                set f32_ci_keep to no
            else if f32_ci_byte < 128 then
                set f32_ci_keep to yes
            else
                if f32_ci_byte >= 194 and f32_ci_byte <= 223 then
                    set f32_ci_width to 2
                else if f32_ci_byte >= 224 and f32_ci_byte <= 239 then
                    set f32_ci_width to 3
                else if f32_ci_byte >= 240 and f32_ci_byte <= 244 then
                    set f32_ci_width to 4
                else
                    set f32_ci_valid to no
                end
                if f32_ci_valid is yes and f32_ci_index + f32_ci_width > f32_ci_length then
                    set f32_ci_valid to no
                end
                if f32_ci_valid is yes and f32_ci_width is 2 then
                    set f32_ci_c1 to f32_ci_bytes[f32_ci_index + 1]
                    if f32_ci_c1 < 128 or f32_ci_c1 > 191 then
                        set f32_ci_valid to no
                    else if f32_ci_byte is 194 and f32_ci_c1 >= 128 and f32_ci_c1 <= 159 then
                        set f32_ci_keep to no
                    else if f32_ci_byte is 216 and f32_ci_c1 is 156 then
                        set f32_ci_keep to no
                    else if f32_ci_byte is 205 and f32_ci_c1 is 143 then
                        set f32_ci_keep to no
                    end
                end
                if f32_ci_valid is yes and f32_ci_width is 3 then
                    set f32_ci_c1 to f32_ci_bytes[f32_ci_index + 1]
                    set f32_ci_c2 to f32_ci_bytes[f32_ci_index + 2]
                    if f32_ci_c1 < 128 or f32_ci_c1 > 191 or f32_ci_c2 < 128 or f32_ci_c2 > 191 then
                        set f32_ci_valid to no
                    else if f32_ci_byte is 224 and f32_ci_c1 < 160 then
                        set f32_ci_valid to no
                    else if f32_ci_byte is 237 and f32_ci_c1 > 159 then
                        set f32_ci_valid to no
                    else if f32_ci_byte is 226 and CsvInspector.is_bidi_or_separator(f32_ci_c1, f32_ci_c2) is yes then
                        set f32_ci_keep to no
                    else if f32_ci_byte is 239 and f32_ci_c1 is 191 and f32_ci_c2 >= 185 and f32_ci_c2 <= 187 then
                        set f32_ci_keep to no
                    else if f32_ci_byte is 225 and f32_ci_c1 is 160 and f32_ci_c2 >= 139 and f32_ci_c2 <= 143 then
                        set f32_ci_keep to no
                    else if f32_ci_byte is 239 and f32_ci_c1 is 187 and f32_ci_c2 is 191 then
                        set f32_ci_keep to no
                    end
                end
                if f32_ci_valid is yes and f32_ci_width is 4 then
                    set f32_ci_c1 to f32_ci_bytes[f32_ci_index + 1]
                    set f32_ci_c2 to f32_ci_bytes[f32_ci_index + 2]
                    set f32_ci_c3 to f32_ci_bytes[f32_ci_index + 3]
                    if f32_ci_c1 < 128 or f32_ci_c1 > 191 or f32_ci_c2 < 128 or f32_ci_c2 > 191 or f32_ci_c3 < 128 or f32_ci_c3 > 191 then
                        set f32_ci_valid to no
                    else if f32_ci_byte is 240 and f32_ci_c1 < 144 then
                        set f32_ci_valid to no
                    else if f32_ci_byte is 244 and f32_ci_c1 > 143 then
                        set f32_ci_valid to no
                    else if f32_ci_byte is 243 and f32_ci_c1 is 160 and f32_ci_c2 >= 128 and f32_ci_c2 <= 129 then
                        set f32_ci_keep to no
                    end
                end
                if f32_ci_valid is no then
                    set f32_ci_keep to no
                    set f32_ci_width to 1
                end
            end
            if f32_ci_replace is yes then
                append("f32_ci_out", 32)
                set f32_ci_index to f32_ci_index + 1
            else
                if f32_ci_keep is yes then
                    set f32_ci_j to 0
                    while f32_ci_j < f32_ci_width
                        append("f32_ci_out", f32_ci_bytes[f32_ci_index + f32_ci_j])
                        set f32_ci_j to f32_ci_j + 1
                    end
                end
                set f32_ci_index to f32_ci_index + f32_ci_width
            end
        end
        give back bytes.text(f32_ci_out)
    end

    to is_bidi_or_separator(f32_ci_second, f32_ci_third)
        if f32_ci_second is 128 then
            if f32_ci_third >= 139 and f32_ci_third <= 143 then
                give back yes
            end
            if f32_ci_third >= 168 and f32_ci_third <= 174 then
                give back yes
            end
        end
        if f32_ci_second is 129 then
            if f32_ci_third >= 160 and f32_ci_third <= 175 then
                give back yes
            end
        end
        give back no
    end

    to pad_cell(f33_ci_value, f33_ci_width)
        give back text.pad(CsvInspector.truncate_text(CsvInspector.display_cell(f33_ci_value), f33_ci_width), f33_ci_width, " ")
    end

    to truncate_text(f34_ci_value, f34_ci_width)
        if f34_ci_width <= 0 then
            give back ""
        end
        if length(f34_ci_value) <= f34_ci_width then
            give back f34_ci_value
        end
        if f34_ci_width <= 3 then
            give back text.slice(f34_ci_value, 0, f34_ci_width)
        end
        give back text.slice(f34_ci_value, 0, f34_ci_width - 3) + "..."
    end

    to repeat_text(f35_ci_value, f35_ci_count)
        set f35_ci_parts to []
        set f35_ci_i to 0
        while f35_ci_i < f35_ci_count
            append("f35_ci_parts", f35_ci_value)
            set f35_ci_i to f35_ci_i + 1
        end
        give back text.join(f35_ci_parts, "")
    end

    to render_stats(f36_ci_table)
        set f36_ci_headers to ["column", "count", "present", "missing", "numeric", "distinct", "min", "max", "mean", "median", "stddev", "top"]
        set f36_ci_rows to []
        for each f36_stat in CsvInspector.stats(f36_ci_table)
            append("f36_ci_rows", [
                f36_stat.name,
                to_text(f36_stat.count),
                to_text(f36_stat.present),
                to_text(f36_stat.missing),
                to_text(f36_stat.numeric),
                to_text(f36_stat.distinct),
                CsvInspector.stat_text(f36_stat.min),
                CsvInspector.stat_text(f36_stat.max),
                CsvInspector.stat_text(f36_stat.mean),
                CsvInspector.stat_text(f36_stat.median),
                CsvInspector.stat_text(f36_stat.stddev),
                CsvInspector.stat_text(f36_stat.top)
            ])
        end
        give back CsvInspector.render_with_width({headers: f36_ci_headers, rows: f36_ci_rows}, 18)
    end

    to stat_text(f37_ci_value)
        if f37_ci_value is nothing then
            give back "-"
        end
        if is_number(f37_ci_value) then
            give back CsvInspector.format_number(f37_ci_value)
        end
        give back to_text(f37_ci_value)
    end

    to format_number(f38_ci_value)
        if CsvInspector.magnitude_of(f38_ci_value) > 1e150 then
            give back to_text(f38_ci_value)
        end
        set f38_ci_rounded to round(f38_ci_value * 10000) / 10000
        give back to_text(f38_ci_rounded)
    end

    to inspect_text(f39_text, f39_ci_options)
        set f39_ci_opts to f39_ci_options
        if f39_ci_opts is nothing then
            set f39_ci_opts to {}
        else if not is_record(f39_ci_opts) then
            set f39_ci_opts to {}
        end
        set f39_ci_parsed to CsvInspector.parse_with_options(f39_text, f39_ci_opts)
        set f39_ci_table to CsvInspector.transform_table(f39_ci_parsed, f39_ci_opts)
        if f39_ci_table is not nothing and is_record(f39_ci_table) then
            if f39_ci_table.ok is no then
                give back "Error: " + CsvInspector.escape_for_terminal(to_text(f39_ci_table.message))
            end
        end
        give back CsvInspector.render_output(f39_ci_table, f39_ci_opts)
    end

    to inspect_file(f40_path, f40_ci_options)
        set f40_ci_read to CsvInspector.read_text_bounded(f40_path, MAX_INPUT_BYTES)
        if f40_ci_read.ok is no then
            give back "Error: cannot read " + CsvInspector.escape_for_terminal(f40_path) + ": " + CsvInspector.escape_for_terminal(f40_ci_read.message)
        end
        give back CsvInspector.inspect_text(f40_ci_read.text, f40_ci_options)
    end

    to usage()
        set f41_ci_lines to [
            "Usage: rb run src/main.rb <file.csv> [options]",
            "  --columns a,b        show only these columns",
            "  --filter col op val  keep rows matching a column filter",
            "  --sort col           sort rows by a column",
            "  --desc               sort descending",
            "  --asc                sort ascending",
            "  --limit n            show at most n rows",
            "  --stats              print a stats summary",
            "  --max-width n        cap each rendered column width",
            "  --delimiter c        auto, comma, tab, semicolon, pipe or a character",
            "  --no-header          treat the first row as data",
            "  --output text|json|csv  choose the output format",
            "  --count              print only the number of rows",
            "  --errors             print parse errors",
            "  --unique col         keep the first row for each value in col",
            "  --offset n           skip the first n rows after sorting",
            "  --strict             fail when a row has the wrong field count",
            "  --save FILE          write a checksummed snapshot",
            "  --load FILE          read a checksummed snapshot",
            "  --lock FILE          lock file used while saving",
            "  --no-lock            skip the cooperative save lock",
            "  --lock-timeout s     wait up to s seconds for the save lock",
            "  --lock-poll s        seconds between save lock attempts",
            "  --no-backup          keep the existing .bak instead of rotating it",
            "  --no-recover         do not fall back to .bak or quarantine a corrupt snapshot",
            "  --sanitize-csv       prefix spreadsheet formula cells on CSV export (default)",
            "  --no-sanitize-csv    export CSV cells exactly as parsed",
            "  --version            print the version",
            "  --help               show this help"
        ]
        give back text.join(f41_ci_lines, "\n")
    end

    to parse_arguments(f42_arguments)
        set f42_arguments to CsvInspector.normalize_cli_arguments(f42_arguments)
        set f42_ci_result to {path: nothing, options: nothing, error: nothing}
        set f42_ci_options to {filters: [], delimiter: nothing, has_header: yes, output: "text", count_only: no, errors_only: no, unique_column: nothing, offset: 0, snapshot_save: nothing, snapshot_load: nothing, lock_path: nothing, use_lock: yes, lock_timeout: 0, lock_poll: 0.05, no_backup: no, recover: yes, strict: no, show_stats: no, max_width: nothing, limit: nothing, columns: nothing, sort_column: nothing, descending: nothing, filter_column: nothing, filter_operator: nothing, filter_value: nothing, sanitize_csv: yes}
        if length(f42_arguments) is 0 then
            set f42_ci_result.error to "No CSV file given."
            give back f42_ci_result
        end
        set f42_ci_first to f42_arguments[0]
        if f42_ci_first is "--help" or f42_ci_first is "-h" then
            set f42_ci_result.error to "help"
            give back f42_ci_result
        end
        if f42_ci_first is "--version" or f42_ci_first is "-V" then
            set f42_ci_result.error to "version"
            give back f42_ci_result
        end
        set f42_ci_filters to []
        set f42_ci_i to 1
        if f42_ci_first is "--" then
            if length(f42_arguments) < 2 then
                set f42_ci_result.error to "No CSV file given."
                give back f42_ci_result
            end
            set f42_ci_result.path to f42_arguments[1]
            set f42_ci_i to 2
        else if starts_with(f42_ci_first, "-") then
            set f42_ci_i to 0
        else
            set f42_ci_result.path to f42_ci_first
        end
        while f42_ci_i < length(f42_arguments)
            set f42_ci_argument to f42_arguments[f42_ci_i]
            if f42_ci_argument is "--filter" then
                if f42_ci_i + 3 >= length(f42_arguments) then
                    set f42_ci_result.error to "--filter needs a column, an operator and a value."
                    give back f42_ci_result
                end
                append("f42_ci_filters", {column: f42_arguments[f42_ci_i + 1], operator: f42_arguments[f42_ci_i + 2], value: f42_arguments[f42_ci_i + 3]})
                set f42_ci_i to f42_ci_i + 4
            else if f42_ci_argument is "--sort" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--sort needs a column."
                    give back f42_ci_result
                end
                set f42_ci_options.sort_column to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--desc" then
                set f42_ci_options.descending to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--asc" then
                set f42_ci_options.descending to no
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--columns" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--columns needs a comma separated list."
                    give back f42_ci_result
                end
                set f42_ci_options.columns to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--limit" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--limit needs a number."
                    give back f42_ci_result
                end
                set f42_ci_number to CsvInspector.number_or_nothing(f42_arguments[f42_ci_i + 1])
                if f42_ci_number is nothing then
                    set f42_ci_result.error to "--limit must be a number."
                    give back f42_ci_result
                end
                if math.floor(f42_ci_number) is not f42_ci_number then
                    set f42_ci_result.error to "--limit must be an integer."
                    give back f42_ci_result
                end
                if f42_ci_number < 0 then
                    set f42_ci_result.error to "--limit must not be negative."
                    give back f42_ci_result
                end
                set f42_ci_options.limit to f42_ci_number
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--stats" then
                set f42_ci_options.show_stats to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--max-width" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--max-width needs a number."
                    give back f42_ci_result
                end
                set f42_ci_number to CsvInspector.number_or_nothing(f42_arguments[f42_ci_i + 1])
                if f42_ci_number is nothing then
                    set f42_ci_result.error to "--max-width must be a number."
                    give back f42_ci_result
                end
                if math.floor(f42_ci_number) is not f42_ci_number then
                    set f42_ci_result.error to "--max-width must be an integer."
                    give back f42_ci_result
                end
                set f42_ci_width to math.floor(f42_ci_number)
                if f42_ci_width < 4 then
                    set f42_ci_width to 4
                end
                if f42_ci_width > MAX_RENDER_WIDTH then
                    set f42_ci_width to MAX_RENDER_WIDTH
                end
                set f42_ci_options.max_width to f42_ci_width
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--delimiter" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--delimiter needs a character."
                    give back f42_ci_result
                end
                set f42_ci_options.delimiter to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--no-header" then
                set f42_ci_options.has_header to no
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--output" or f42_ci_argument is "-o" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--output needs text, json or csv."
                    give back f42_ci_result
                end
                set f42_ci_options.output to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--json" then
                set f42_ci_options.output to "json"
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--csv" then
                set f42_ci_options.output to "csv"
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--count" then
                set f42_ci_options.count_only to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--errors" then
                set f42_ci_options.errors_only to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--strict" then
                set f42_ci_options.strict to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--unique" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--unique needs a column."
                    give back f42_ci_result
                end
                set f42_ci_options.unique_column to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--offset" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--offset needs a number."
                    give back f42_ci_result
                end
                set f42_ci_number to CsvInspector.number_or_nothing(f42_arguments[f42_ci_i + 1])
                if f42_ci_number is nothing then
                    set f42_ci_result.error to "--offset must be a number."
                    give back f42_ci_result
                end
                if math.floor(f42_ci_number) is not f42_ci_number then
                    set f42_ci_result.error to "--offset must be an integer."
                    give back f42_ci_result
                end
                if f42_ci_number < 0 then
                    set f42_ci_result.error to "--offset must not be negative."
                    give back f42_ci_result
                end
                set f42_ci_options.offset to f42_ci_number
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--save" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--save needs a file."
                    give back f42_ci_result
                end
                set f42_ci_options.snapshot_save to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--load" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--load needs a file."
                    give back f42_ci_result
                end
                set f42_ci_options.snapshot_load to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--lock" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--lock needs a file."
                    give back f42_ci_result
                end
                set f42_ci_options.lock_path to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--no-lock" then
                set f42_ci_options.use_lock to no
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--lock-timeout" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--lock-timeout needs a number."
                    give back f42_ci_result
                end
                set f42_ci_number to CsvInspector.number_or_nothing(f42_arguments[f42_ci_i + 1])
                if f42_ci_number is nothing then
                    set f42_ci_result.error to "--lock-timeout must be a number."
                    give back f42_ci_result
                end
                set f42_ci_options.lock_timeout to f42_ci_number
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--lock-poll" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--lock-poll needs a number."
                    give back f42_ci_result
                end
                set f42_ci_number to CsvInspector.number_or_nothing(f42_arguments[f42_ci_i + 1])
                if f42_ci_number is nothing then
                    set f42_ci_result.error to "--lock-poll must be a number."
                    give back f42_ci_result
                end
                set f42_ci_options.lock_poll to f42_ci_number
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--no-backup" then
                set f42_ci_options.no_backup to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--backup" then
                set f42_ci_options.no_backup to no
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--no-recover" then
                set f42_ci_options.recover to no
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--recover" then
                set f42_ci_options.recover to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--sanitize-csv" or f42_ci_argument is "--safe-csv" then
                set f42_ci_options.sanitize_csv to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--no-sanitize-csv" or f42_ci_argument is "--unsafe-csv" then
                set f42_ci_options.sanitize_csv to no
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--" then
                if f42_ci_i + 1 < length(f42_arguments) then
                    if f42_ci_result.path is nothing then
                        set f42_ci_result.path to f42_arguments[f42_ci_i + 1]
                        set f42_ci_i to f42_ci_i + 2
                    else
                        set f42_ci_i to f42_ci_i + 1
                    end
                else
                    set f42_ci_i to f42_ci_i + 1
                end
            else if f42_ci_argument is "--version" or f42_ci_argument is "-V" then
                set f42_ci_result.error to "version"
                give back f42_ci_result
            else if f42_ci_argument is "--help" or f42_ci_argument is "-h" then
                set f42_ci_result.error to "help"
                give back f42_ci_result
            else
                set f42_ci_result.error to "Unknown option: " + CsvInspector.escape_for_terminal(f42_ci_argument)
                give back f42_ci_result
            end
        end
        if length(f42_ci_filters) > MAX_FILTERS then
            set f42_ci_result.error to "too many --filter options (maximum " + to_text(MAX_FILTERS) + ")."
            give back f42_ci_result
        end
        if length(f42_ci_filters) > 0 then
            set f42_ci_options.filters to f42_ci_filters
        end
        set f42_ci_resolved_delimiter to CsvInspector.resolve_delimiter(f42_ci_options.delimiter)
        if f42_ci_resolved_delimiter is "" then
            set f42_ci_result.error to "Invalid delimiter: " + CsvInspector.escape_for_terminal(f42_ci_options.delimiter)
            give back f42_ci_result
        end
        set f42_ci_options.delimiter to f42_ci_resolved_delimiter
        set f42_ci_options.output to lowercase(trim(to_text(f42_ci_options.output)))
        if f42_ci_options.output is not "text" and f42_ci_options.output is not "json" and f42_ci_options.output is not "csv" then
            set f42_ci_result.error to "Invalid output: " + CsvInspector.escape_for_terminal(f42_ci_options.output) + " (expected text, json or csv)"
            give back f42_ci_result
        end
        if f42_ci_options.snapshot_save is not nothing then
            set f42_ci_backup to f42_ci_options.snapshot_save + ".bak"
            if f42_ci_options.lock_path is not nothing then
                if CsvInspector.paths_alias(f42_ci_options.snapshot_save, f42_ci_options.lock_path) then
                    set f42_ci_result.error to "--lock must not be the same file as --save."
                    give back f42_ci_result
                end
                if CsvInspector.paths_alias(f42_ci_options.lock_path, f42_ci_backup) then
                    set f42_ci_result.error to "--lock must not match the snapshot, backup, or input path."
                    give back f42_ci_result
                end
                if f42_ci_result.path is not nothing then
                    if CsvInspector.paths_alias(f42_ci_options.lock_path, f42_ci_result.path) then
                        set f42_ci_result.error to "--lock must not match the snapshot, backup, or input path."
                        give back f42_ci_result
                    end
                end
                if f42_ci_options.snapshot_load is not nothing then
                    if CsvInspector.paths_alias(f42_ci_options.lock_path, f42_ci_options.snapshot_load) then
                        set f42_ci_result.error to "--lock must not match the snapshot, backup, or input path."
                        give back f42_ci_result
                    end
                end
            end
            if f42_ci_result.path is not nothing then
                if CsvInspector.paths_alias(f42_ci_result.path, f42_ci_options.snapshot_save) then
                    set f42_ci_result.error to "--save must not overwrite the input file."
                    give back f42_ci_result
                end
                if CsvInspector.paths_alias(f42_ci_result.path, f42_ci_backup) then
                    set f42_ci_result.error to "--save backup must not overwrite the input file."
                    give back f42_ci_result
                end
            end
            if f42_ci_options.snapshot_load is not nothing then
                if CsvInspector.paths_alias(f42_ci_options.snapshot_load, f42_ci_options.snapshot_save) then
                    set f42_ci_result.error to "--save must not overwrite the input file."
                    give back f42_ci_result
                end
                if CsvInspector.paths_alias(f42_ci_options.snapshot_load, f42_ci_backup) then
                    set f42_ci_result.error to "--save backup must not overwrite the input file."
                    give back f42_ci_result
                end
            end
        end
        if f42_ci_options.lock_timeout < 0 then
            set f42_ci_options.lock_timeout to 0
        end
        if f42_ci_options.lock_poll <= 0 then
            set f42_ci_options.lock_poll to 0.05
        end
        set f42_ci_result.options to f42_ci_options
        give back f42_ci_result
    end

    to version_text()
        give back APP_NAME + " " + APP_VERSION
    end

    // ---- option normalization and delimiter handling -----------------------
    to option_value_count(h2_option)
        if not is_text(h2_option) then
            give back 0
        end
        if h2_option is "--filter" then
            give back 3
        end
        if h2_option is "--sort" or h2_option is "--columns" or h2_option is "--limit" then
            give back 1
        end
        if h2_option is "--max-width" or h2_option is "--delimiter" then
            give back 1
        end
        if h2_option is "--output" or h2_option is "-o" or h2_option is "--unique" then
            give back 1
        end
        if h2_option is "--offset" or h2_option is "--save" or h2_option is "--load" then
            give back 1
        end
        if h2_option is "--lock" or h2_option is "--lock-timeout" or h2_option is "--lock-poll" then
            give back 1
        end
        give back 0
    end

    to normalize_cli_arguments(h2_arguments)
        if not is_list(h2_arguments) then
            give back []
        end
        set h2_out to []
        set h2_pending to 0
        set h2_i to 0
        while h2_i < length(h2_arguments)
            set h2_raw to h2_arguments[h2_i]
            if h2_pending > 0 then
                append("h2_out", h2_raw)
                set h2_pending to h2_pending - 1
                set h2_i to h2_i + 1
            else if is_text(h2_raw) and h2_raw is "--" then
                append("h2_out", h2_raw)
                if h2_i + 1 < length(h2_arguments) then
                    append("h2_out", h2_arguments[h2_i + 1])
                    set h2_i to h2_i + 2
                else
                    set h2_i to h2_i + 1
                end
            else
                set h2_split to no
                if is_text(h2_raw) then
                    if starts_with(h2_raw, "--") or starts_with(h2_raw, "-o=") then
                        set h2_equals to text.index_of(h2_raw, "=")
                        if h2_equals is not nothing then
                            if h2_equals > 0 then
                                set h2_left to text.slice(h2_raw, 0, h2_equals)
                                set h2_left_count to CsvInspector.option_value_count(h2_left)
                                if h2_left_count > 0 then
                                    append("h2_out", h2_left)
                                    append("h2_out", text.slice(h2_raw, h2_equals + 1, length(h2_raw) - h2_equals - 1))
                                    set h2_split to yes
                                    set h2_pending to h2_left_count - 1
                                end
                            end
                        end
                    end
                end
                if h2_split is no then
                    append("h2_out", h2_raw)
                    set h2_pending to CsvInspector.option_value_count(h2_raw)
                end
                set h2_i to h2_i + 1
            end
        end
        give back h2_out
    end

    to safe_delimiter_char(h2_char)
        if not is_text(h2_char) then
            give back no
        end
        if length(h2_char) is not 1 then
            give back no
        end
        set h2_bytes to bytes.from_text(h2_char)
        if length(h2_bytes) is not 1 then
            give back no
        end
        set h2_code to h2_bytes[0]
        if h2_code < 32 or h2_code is 127 then
            give back no
        end
        if h2_code is 34 then
            give back no
        end
        give back yes
    end

    to resolve_delimiter(h2_value)
        if h2_value is nothing then
            give back "auto"
        end
        set h2_raw to to_text(h2_value)
        if h2_raw is "" then
            give back ""
        end
        if h2_raw is " " or h2_raw is "\t" or h2_raw is "," or h2_raw is ";" or h2_raw is "|" then
            give back h2_raw
        end
        set h2_text to lowercase(trim(h2_raw))
        if h2_text is "" then
            give back ""
        end
        if h2_text is "auto" then
            give back "auto"
        end
        if h2_text is "comma" or h2_text is "," then
            give back ","
        end
        if h2_text is "tab" or h2_text is "\\t" or h2_text is "\t" then
            give back "\t"
        end
        if h2_text is "semicolon" or h2_text is ";" then
            give back ";"
        end
        if h2_text is "pipe" or h2_text is "|" then
            give back "|"
        end
        if h2_text is "space" then
            give back " "
        end
        if CsvInspector.safe_delimiter_char(h2_text) then
            give back h2_text
        end
        give back ""
    end

    to detect_delimiter(h2_text)
        set h2_candidates to [",", ";", "\t", "|"]
        set h2_sample to h2_text
        if is_text(h2_text) is no then
            set h2_sample to ""
        else if length(h2_text) > DETECT_SAMPLE_CHARS then
            set h2_sample to text.slice(h2_text, 0, DETECT_SAMPLE_CHARS)
            set h2_last_newline to text.last_index_of(h2_sample, "\n")
            if h2_last_newline is not nothing then
                if h2_last_newline > 0 then
                    set h2_sample to text.slice(h2_sample, 0, h2_last_newline + 1)
                end
            end
        end
        set h2_best to ","
        set h2_best_score to -1
        for each h2_candidate in h2_candidates
            set h2_scanned to CsvInspector.scan_records_checked(h2_sample, h2_candidate)
            set h2_score to CsvInspector.delimiter_score(h2_scanned.records)
            if h2_score > h2_best_score then
                set h2_best to h2_candidate
                set h2_best_score to h2_score
            end
        end
        give back h2_best
    end

    to delimiter_score(h2_records)
        set h2_width to 0
        set h2_seen to 0
        set h2_multi to 0
        set h2_max_width to 0
        set h2_total_fields to 0
        set h2_mismatches to 0
        for each h2_record in h2_records
            if h2_seen < 50 then
                if CsvInspector.is_blank_row(h2_record) is no then
                    set h2_seen to h2_seen + 1
                    set h2_length to length(h2_record)
                    set h2_total_fields to h2_total_fields + h2_length
                    if h2_length > h2_max_width then
                        set h2_max_width to h2_length
                    end
                    if h2_length > 1 then
                        set h2_multi to h2_multi + 1
                    end
                    if h2_width is 0 then
                        set h2_width to h2_length
                    else if h2_length is not h2_width then
                        set h2_mismatches to h2_mismatches + 1
                    end
                end
            end
        end
        if h2_max_width <= 1 or h2_seen is 0 then
            give back 0
        end
        give back h2_multi * 100 + (h2_max_width - 1) * 10 + (h2_total_fields - h2_seen) - h2_mismatches * 2
    end

    to scan_linebreak_over_limit(h2_text)
        if is_text(h2_text) is no then
            give back no
        end
        if contains(h2_text, "\"") is yes then
            // Quoted fields may legally contain any number of embedded line
            // breaks. The quoted scanner enforces record, column, error, and
            // cell budgets while tracking quote state.
            give back no
        end
        if text.count(h2_text, "\n") > MAX_PARSE_RECORDS then
            give back yes
        end
        if text.count(h2_text, "\r") > MAX_PARSE_RECORDS then
            give back yes
        end
        give back no
    end

    to scan_records_checked(h2_text, h2_delimiter)
        if is_text(h2_text) is no then
            give back {records: [], errors: [], limit: nothing}
        end
        if length(h2_text) is 0 then
            give back {records: [], errors: [], limit: nothing}
        end
        if CsvInspector.scan_linebreak_over_limit(h2_text) is yes then
            give back {records: [], errors: [{row: 0, message: "CSV has too many records"}], limit: "CSV has too many records"}
        end
        if contains(h2_text, "\"") is no then
            give back CsvInspector.scan_records_unquoted_checked(h2_text, h2_delimiter)
        end
        give back CsvInspector.scan_records_quoted(h2_text, h2_delimiter)
    end

    to scan_records(h2_text, h2_delimiter)
        give back CsvInspector.scan_records_checked(h2_text, h2_delimiter).records
    end

    to scan_records_unquoted(h2_text, h2_delimiter)
        give back CsvInspector.scan_records_unquoted_checked(h2_text, h2_delimiter).records
    end

    to scan_records_unquoted_checked(h2_text, h2_delimiter)
        set h2_normalized to text.replace(h2_text, "\r\n", "\n")
        set h2_normalized to text.replace(h2_normalized, "\r", "\n")
        set h2_lines to text.split(h2_normalized, "\n")
        set h2_total to length(h2_lines)
        if h2_total is 0 then
            give back {records: [], errors: [], limit: nothing}
        end
        set h2_count to h2_total
        if h2_lines[h2_total - 1] is "" then
            set h2_count to h2_total - 1
        end
        if h2_count > MAX_PARSE_RECORDS then
            give back {records: [], errors: [{row: 0, message: "CSV has too many records"}], limit: "CSV has too many records"}
        end
        set h2_records to []
        set h2_cells to 0
        set h2_i to 0
        while h2_i < h2_count
            set h2_stop to h2_i + LOOP_CHUNK
            if h2_stop > h2_count then
                set h2_stop to h2_count
            end
            while h2_i < h2_stop
                set h2_line to h2_lines[h2_i]
                set h2_line_fields to text.count(h2_line, h2_delimiter) + 1
                if h2_line_fields > MAX_PARSE_COLUMNS then
                    give back {records: [], errors: [{row: h2_i + 1, message: "CSV has too many columns"}], limit: "CSV has too many columns"}
                end
                set h2_cells to h2_cells + h2_line_fields
                if h2_cells > MAX_PARSE_CELLS then
                    give back {records: [], errors: [{row: h2_i + 1, message: "CSV has too many cells"}], limit: "CSV has too many cells"}
                end
                append("h2_records", text.split(h2_line, h2_delimiter))
                set h2_i to h2_i + 1
            end
        end
        give back {records: h2_records, errors: [], limit: nothing}
    end

    to scan_records_quoted(h2_text, h2_delimiter)
        set h2_records to []
        set h2_errors to []
        set h2_fields to []
        set h2_parts to []
        set h2_buffer to ""
        set h2_in_quotes to no
        set h2_just_closed to no
        set h2_started to no
        set h2_index to 0
        set h2_limit to nothing
        set h2_cells to 0
        set h2_size to length(h2_text)
        if CsvInspector.scan_linebreak_over_limit(h2_text) is yes then
            give back {records: [], errors: [{row: 0, message: "CSV has too many records"}], limit: "CSV has too many records"}
        end
        while h2_index < h2_size and h2_limit is nothing
            set h2_chunk_stop to h2_index + SCAN_CHUNK
            if h2_chunk_stop > h2_size then
                set h2_chunk_stop to h2_size
            end
            while h2_index < h2_chunk_stop and h2_limit is nothing
                set h2_char to text.slice(h2_text, h2_index, 1)
                if h2_in_quotes is yes then
                    if h2_char is "\"" then
                        if h2_index + 1 < h2_size and text.slice(h2_text, h2_index + 1, 1) is "\"" then
                            set h2_buffer to h2_buffer + "\""
                            set h2_index to h2_index + 2
                        else
                            set h2_in_quotes to no
                            set h2_just_closed to yes
                            set h2_index to h2_index + 1
                        end
                    else
                        set h2_buffer to h2_buffer + h2_char
                        set h2_index to h2_index + 1
                    end
                else
                    if h2_char is "\"" then
                        if h2_just_closed is yes then
                            append("h2_errors", {row: length(h2_records) + 1, message: "unexpected data after closing quote"})
                            set h2_just_closed to no
                            set h2_buffer to h2_buffer + h2_char
                            set h2_index to h2_index + 1
                        else if length(h2_parts) is 0 and length(h2_buffer) is 0 then
                            set h2_in_quotes to yes
                            set h2_started to yes
                            set h2_index to h2_index + 1
                        else
                            append("h2_errors", {row: length(h2_records) + 1, message: "unexpected quote in unquoted field"})
                            set h2_buffer to h2_buffer + h2_char
                            set h2_index to h2_index + 1
                        end
                    else if h2_char is h2_delimiter then
                        if length(h2_fields) >= MAX_PARSE_COLUMNS then
                            set h2_limit to "CSV has too many columns"
                        else if h2_cells + 1 > MAX_PARSE_CELLS then
                            set h2_limit to "CSV has too many cells"
                        else
                            append("h2_fields", text.join(h2_parts, "") + h2_buffer)
                            set h2_cells to h2_cells + 1
                            set h2_parts to []
                            set h2_buffer to ""
                            set h2_just_closed to no
                            set h2_started to yes
                            set h2_index to h2_index + 1
                        end
                    else if h2_char is "\r" or h2_char is "\n" then
                        append("h2_fields", text.join(h2_parts, "") + h2_buffer)
                        set h2_parts to []
                        set h2_buffer to ""
                        set h2_cells to h2_cells + 1
                        if length(h2_fields) > MAX_PARSE_COLUMNS then
                            set h2_limit to "CSV has too many columns"
                        else if h2_cells > MAX_PARSE_CELLS then
                            set h2_limit to "CSV has too many cells"
                        else if length(h2_records) >= MAX_PARSE_RECORDS then
                            set h2_limit to "CSV has too many records"
                        else
                            append("h2_records", h2_fields)
                            set h2_fields to []
                            set h2_parts to []
                            set h2_buffer to ""
                            set h2_just_closed to no
                            set h2_started to no
                            set h2_index to h2_index + 1
                            if h2_char is "\r" then
                                if h2_index < h2_size and text.slice(h2_text, h2_index, 1) is "\n" then
                                    set h2_index to h2_index + 1
                                end
                            end
                        end
                    else if h2_just_closed is yes then
                        append("h2_errors", {row: length(h2_records) + 1, message: "unexpected data after closing quote"})
                        set h2_just_closed to no
                        set h2_buffer to h2_buffer + h2_char
                        set h2_started to yes
                        set h2_index to h2_index + 1
                    else
                        set h2_buffer to h2_buffer + h2_char
                        set h2_started to yes
                        set h2_index to h2_index + 1
                    end
                end
                if length(h2_buffer) >= 1024 then
                    append("h2_parts", h2_buffer)
                    set h2_buffer to ""
                end
                if h2_limit is nothing and length(h2_errors) >= MAX_PARSE_ERRORS then
                    set h2_limit to "CSV has too many parse errors"
                end
            end
        end
        if h2_limit is not nothing then
            set h2_limit_errors to [{row: 0, message: h2_limit}]
            give back {records: [], errors: h2_limit_errors, limit: h2_limit}
        end
        if h2_in_quotes is yes then
            append("h2_errors", {row: length(h2_records) + 1, message: "unclosed quoted field"})
            if length(h2_fields) >= MAX_PARSE_COLUMNS then
                give back {records: [], errors: [{row: 0, message: "CSV has too many columns"}], limit: "CSV has too many columns"}
            end
            if h2_cells + 1 > MAX_PARSE_CELLS then
                give back {records: [], errors: [{row: 0, message: "CSV has too many cells"}], limit: "CSV has too many cells"}
            end
            append("h2_fields", text.join(h2_parts, "") + h2_buffer)
            set h2_cells to h2_cells + 1
            if length(h2_records) >= MAX_PARSE_RECORDS then
                give back {records: [], errors: [{row: 0, message: "CSV has too many records"}], limit: "CSV has too many records"}
            end
            append("h2_records", h2_fields)
        else if h2_started is yes then
            if length(h2_fields) >= MAX_PARSE_COLUMNS then
                give back {records: [], errors: [{row: 0, message: "CSV has too many columns"}], limit: "CSV has too many columns"}
            end
            if h2_cells + 1 > MAX_PARSE_CELLS then
                give back {records: [], errors: [{row: 0, message: "CSV has too many cells"}], limit: "CSV has too many cells"}
            end
            append("h2_fields", text.join(h2_parts, "") + h2_buffer)
            set h2_cells to h2_cells + 1
            if length(h2_records) >= MAX_PARSE_RECORDS then
                give back {records: [], errors: [{row: 0, message: "CSV has too many records"}], limit: "CSV has too many records"}
            end
            append("h2_records", h2_fields)
        end
        give back {records: h2_records, errors: h2_errors, limit: nothing}
    end

    to parse_raw_checked(h2_text, h2_delimiter)
        give back CsvInspector.scan_records_checked(h2_text, h2_delimiter)
    end

    to parse_raw_text(h2_text, h2_delimiter)
        give back CsvInspector.scan_records_checked(h2_text, h2_delimiter).records
    end

    to raw_tail(h2_values)
        set h2_out to []
        set h2_total to length(h2_values)
        set h2_index to 1
        while h2_index < h2_total
            set h2_stop to h2_index + LOOP_CHUNK
            if h2_stop > h2_total then
                set h2_stop to h2_total
            end
            while h2_index < h2_stop
                append("h2_out", h2_values[h2_index])
                set h2_index to h2_index + 1
            end
        end
        give back h2_out
    end

    to build_table_from_raw(h2_raw, h2_opts)
        set h2_result to {headers: [], rows: [], errors: [], header: h2_opts.has_header, record_count: length(h2_raw), limit: nothing}
        if not is_list(h2_raw) or length(h2_raw) is 0 then
            give back h2_result
        end
        // Filter blank rows before header selection so leading blank lines do
        // not shift the real header row into the data rows.
        set h2_effective to []
        for each h2_raw_row in h2_raw
            if h2_opts.skip_blank is yes and CsvInspector.is_blank_row(h2_raw_row) is yes then
                set h2_effective to h2_effective
            else
                append("h2_effective", h2_raw_row)
            end
        end
        if length(h2_effective) is 0 then
            give back h2_result
        end
        set h2_raw_headers to []
        set h2_width to 0
        set h2_data to []
        if h2_opts.has_header is yes then
            set h2_raw_headers to h2_effective[0]
            set h2_width to length(h2_raw_headers)
            set h2_index to 1
            while h2_index < length(h2_effective)
                append("h2_data", h2_effective[h2_index])
                set h2_index to h2_index + 1
            end
        else
            set h2_data to h2_effective
        end
        for each h2_data_row in h2_data
            if length(h2_data_row) > h2_width then
                set h2_width to length(h2_data_row)
            end
        end
        if h2_width > 0 and length(h2_data) > 0 and length(h2_data) * h2_width > MAX_PARSE_CELLS then
            set h2_result.limit to "CSV has too many cells"
            set h2_result.errors to [{row: 0, message: "CSV has too many cells"}]
            give back h2_result
        end
        if h2_opts.has_header is no then
            set h2_raw_headers to []
            set h2_column_index to 0
            while h2_column_index < h2_width
                append("h2_raw_headers", "column_" + to_text(h2_column_index + 1))
                set h2_column_index to h2_column_index + 1
            end
        end
        set h2_headers to CsvInspector.normalize_headers(h2_raw_headers, h2_width)
        set h2_rows to []
        set h2_errors to []
        set h2_row_number to 0
        for each h2_data_row in h2_data
            set h2_row_number to h2_row_number + 1
            if h2_opts.report_ragged is yes and length(h2_data_row) is not h2_width then
                if length(h2_errors) >= MAX_PARSE_ERRORS then
                    set h2_result.limit to "CSV has too many parse errors"
                    set h2_result.errors to [{row: 0, message: "CSV has too many parse errors"}]
                    give back h2_result
                end
                append("h2_errors", {row: h2_row_number, message: "ragged row has " + to_text(length(h2_data_row)) + " fields, expected " + to_text(h2_width)})
            end
            append("h2_rows", CsvInspector.normalize_row(h2_data_row, h2_width))
        end
        set h2_result.headers to h2_headers
        set h2_result.rows to h2_rows
        set h2_result.errors to h2_errors
        give back h2_result
    end

    to parse_with_options(h2_text, h2_options)
        set h2_opts to {has_header: yes, skip_blank: yes, strict: no, report_ragged: yes, delimiter: "auto"}
        if h2_options is not nothing and is_record(h2_options) then
            if h2_options.has_header is not nothing then
                set h2_opts.has_header to h2_options.has_header
            end
            if h2_options.skip_blank is not nothing then
                set h2_opts.skip_blank to h2_options.skip_blank
            end
            if h2_options.strict is not nothing then
                set h2_opts.strict to h2_options.strict
            end
            if h2_options.report_ragged is not nothing then
                set h2_opts.report_ragged to h2_options.report_ragged
            end
            if h2_options.delimiter is not nothing then
                set h2_opts.delimiter to h2_options.delimiter
            end
            if h2_opts.strict is yes then
                set h2_opts.report_ragged to yes
            end
        end
        if is_text(h2_text) is no then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "input is not text"}], delimiter: ",", record_count: 0, width: 0, message: "input is not text"}
        end
        if length(bytes.from_text(h2_text)) > MAX_INPUT_BYTES then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "input exceeds maximum size"}], delimiter: ",", record_count: 0, width: 0, message: "input exceeds maximum size"}
        end
        set h2_clean_text to CsvInspector.strip_bom(h2_text)
        set h2_delimiter to CsvInspector.resolve_delimiter(h2_opts.delimiter)
        if h2_delimiter is "" then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "invalid delimiter"}], delimiter: "", record_count: 0, width: 0, message: "invalid delimiter"}
        end
        if h2_delimiter is "auto" then
            set h2_delimiter to CsvInspector.detect_delimiter(h2_clean_text)
        end
        set h2_raw to []
        set h2_scan_errors to []
        set h2_problem to nothing
        set h2_scan_limit to nothing
        try
            set h2_scanned to CsvInspector.parse_raw_checked(h2_clean_text, h2_delimiter)
            set h2_raw to h2_scanned.records
            set h2_scan_errors to h2_scanned.errors
            if h2_scanned.limit is not nothing then
                set h2_scan_limit to h2_scanned.limit
            end
        catch error
            set h2_problem to CsvInspector.escape_for_terminal(to_text(error))
        end
        if h2_problem is not nothing then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "cannot parse CSV: " + h2_problem}], delimiter: h2_delimiter, record_count: 0, width: 0, message: "cannot parse CSV: " + h2_problem}
        end
        if h2_scan_limit is not nothing then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: h2_scan_limit}], delimiter: h2_delimiter, record_count: 0, width: 0, message: h2_scan_limit}
        end
        if length(h2_raw) > MAX_PARSE_RECORDS then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "CSV has too many records"}], delimiter: h2_delimiter, record_count: length(h2_raw), width: 0, message: "CSV has too many records"}
        end
        for each h2_raw_row in h2_raw
            if length(h2_raw_row) > MAX_PARSE_COLUMNS then
                give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "CSV has too many columns"}], delimiter: h2_delimiter, record_count: length(h2_raw), width: length(h2_raw_row), message: "CSV has too many columns"}
            end
        end
        set h2_table to CsvInspector.build_table_from_raw(h2_raw, h2_opts)
        if h2_table.limit is not nothing then
            set h2_limit_message to h2_table.limit
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: h2_limit_message}], delimiter: h2_delimiter, record_count: length(h2_raw), width: 0, message: h2_limit_message}
        end
        set h2_all_errors to []
        for each h2_scan_error in h2_scan_errors
            append("h2_all_errors", h2_scan_error)
        end
        for each h2_table_error in h2_table.errors
            append("h2_all_errors", h2_table_error)
        end
        set h2_table.errors to h2_all_errors
        set h2_table.ok to yes
        set h2_table.delimiter to h2_delimiter
        set h2_table.message to ""
        if h2_opts.strict is yes and length(h2_table.errors) > 0 then
            set h2_table.ok to no
            set h2_table.message to "CSV has " + to_text(length(h2_table.errors)) + " malformed row(s): " + to_text(h2_table.errors[0].message)
        end
        give back h2_table
    end

    // ---- table transform helpers ------------------------------------------
    to offset_rows(h2_table, h2_count)
        if CsvInspector.table_shape_valid(h2_table) is no then
            give back CsvInspector.invalid_table_result("invalid table for offset_rows")
        end
        set h2_start to math.floor(CsvInspector.to_number_or(h2_count, 0))
        if h2_start < 0 then
            set h2_start to 0
        end
        set h2_total to length(h2_table.rows)
        if h2_start > h2_total then
            set h2_start to h2_total
        end
        set h2_out to []
        set h2_index to 0
        while h2_index < h2_total
            set h2_stop to h2_index + LOOP_CHUNK
            if h2_stop > h2_total then
                set h2_stop to h2_total
            end
            while h2_index < h2_stop
                if h2_index >= h2_start then
                    append("h2_out", h2_table.rows[h2_index])
                end
                set h2_index to h2_index + 1
            end
        end
        give back CsvInspector.preserve_table_metadata(h2_table, {headers: h2_table.headers, rows: h2_out})
    end

    to list_contains_text(h2_values, h2_wanted)
        for each h2_value in h2_values
            if h2_value is h2_wanted then
                give back yes
            end
        end
        give back no
    end

    to unique_rows(h2_table, h2_column)
        if CsvInspector.table_shape_valid(h2_table) is no then
            give back CsvInspector.invalid_table_result("invalid table for unique_rows")
        end
        set h2_index to nothing
        set h2_whole_row to no
        if h2_column is nothing or trim(to_text(h2_column)) is "" then
            set h2_whole_row to yes
        else
            set h2_index to CsvInspector.column_index(h2_table, h2_column)
            if h2_index is nothing then
                give back h2_table
            end
        end
        set h2_keyed to []
        set h2_row_index to 0
        set h2_rows_total to length(h2_table.rows)
        set h2_cursor to 0
        while h2_cursor < h2_rows_total
            set h2_cursor_stop to h2_cursor + LOOP_CHUNK
            if h2_cursor_stop > h2_rows_total then
                set h2_cursor_stop to h2_rows_total
            end
            while h2_cursor < h2_cursor_stop
                set h2_row to h2_table.rows[h2_cursor]
                set h2_key to ""
                if h2_whole_row is yes then
                    set h2_key to json.stringify(h2_row)
                else
                    set h2_key to CsvInspector.cell(h2_row, h2_index)
                end
                append("h2_keyed", {key: h2_key, index: h2_row_index})
                set h2_row_index to h2_row_index + 1
                set h2_cursor to h2_cursor + 1
            end
        end
        set h2_ordered to sort(h2_keyed, "key")
        set h2_selected to []
        set h2_have_group to no
        set h2_group_key to ""
        set h2_group_min to 0
        set h2_ordered_total to length(h2_ordered)
        set h2_cursor to 0
        while h2_cursor < h2_ordered_total
            set h2_cursor_stop to h2_cursor + LOOP_CHUNK
            if h2_cursor_stop > h2_ordered_total then
                set h2_cursor_stop to h2_ordered_total
            end
            while h2_cursor < h2_cursor_stop
                set h2_item to h2_ordered[h2_cursor]
                if h2_have_group is no then
                    set h2_group_key to h2_item.key
                    set h2_group_min to h2_item.index
                    set h2_have_group to yes
                else if h2_item.key is h2_group_key then
                    if h2_item.index < h2_group_min then
                        set h2_group_min to h2_item.index
                    end
                else
                    append("h2_selected", h2_group_min)
                    set h2_group_key to h2_item.key
                    set h2_group_min to h2_item.index
                end
                set h2_cursor to h2_cursor + 1
            end
        end
        if h2_have_group is yes then
            append("h2_selected", h2_group_min)
        end
        set h2_selected to sort(h2_selected)
        set h2_out to []
        set h2_selected_total to length(h2_selected)
        set h2_cursor to 0
        while h2_cursor < h2_selected_total
            set h2_cursor_stop to h2_cursor + LOOP_CHUNK
            if h2_cursor_stop > h2_selected_total then
                set h2_cursor_stop to h2_selected_total
            end
            while h2_cursor < h2_cursor_stop
                append("h2_out", h2_table.rows[h2_selected[h2_cursor]])
                set h2_cursor to h2_cursor + 1
            end
        end
        give back CsvInspector.preserve_table_metadata(h2_table, {headers: h2_table.headers, rows: h2_out})
    end

    to transform_table(h2_table, h2_options)
        if CsvInspector.table_shape_valid(h2_table) is no then
            give back CsvInspector.invalid_table_result("invalid table for transform_table")
        end
        if h2_table.ok is no then
            give back h2_table
        end
        set h2_result to h2_table
        if h2_options is nothing then
            give back h2_result
        end
        if not is_record(h2_options) then
            give back h2_result
        end
        if h2_options.filters is not nothing then
            set h2_result to CsvInspector.apply_filters(h2_result, h2_options.filters)
            if h2_result.ok is no then
                give back h2_result
            end
        end
        if h2_options.filter_column is not nothing then
            set h2_operator to h2_options.filter_operator
            if h2_operator is nothing then
                set h2_operator to "equals"
            end
            set h2_result to CsvInspector.filter_rows(h2_result, h2_options.filter_column, h2_operator, h2_options.filter_value)
            if h2_result.ok is no then
                give back h2_result
            end
        end
        if h2_options.sort_column is not nothing then
            set h2_descending to h2_options.descending
            if h2_descending is nothing then
                set h2_descending to no
            end
            set h2_result to CsvInspector.sort_rows(h2_result, h2_options.sort_column, h2_descending)
            if h2_result.ok is no then
                give back h2_result
            end
        end
        if h2_options.unique_column is not nothing then
            set h2_result to CsvInspector.unique_rows(h2_result, h2_options.unique_column)
        end
        if h2_options.offset is not nothing then
            set h2_result to CsvInspector.offset_rows(h2_result, h2_options.offset)
        end
        if h2_options.limit is not nothing then
            set h2_result to CsvInspector.limit_rows(h2_result, h2_options.limit)
        end
        if h2_options.columns is not nothing then
            set h2_result to CsvInspector.select_columns(h2_result, h2_options.columns)
        end
        give back CsvInspector.preserve_table_metadata(h2_table, h2_result)
    end

    // ---- output formats ----------------------------------------------------
    to char_codepoint(h2_char)
        if not is_text(h2_char) or h2_char is "" then
            give back nothing
        end
        set h2_bytes to bytes.from_text(h2_char)
        set h2_len to length(h2_bytes)
        if h2_len < 1 or h2_len > 4 then
            give back nothing
        end
        set h2_b0 to h2_bytes[0]
        if h2_len is 1 then
            if h2_b0 < 128 then
                give back h2_b0
            end
            give back nothing
        end
        if h2_len is 2 then
            if h2_b0 < 194 or h2_b0 > 223 then
                give back nothing
            end
            set h2_b1 to h2_bytes[1]
            if h2_b1 < 128 or h2_b1 > 191 then
                give back nothing
            end
            give back (h2_b0 - 192) * 64 + (h2_b1 - 128)
        end
        if h2_len is 3 then
            set h2_b1 to h2_bytes[1]
            set h2_b2 to h2_bytes[2]
            if h2_b0 < 224 or h2_b0 > 239 or h2_b1 < 128 or h2_b1 > 191 or h2_b2 < 128 or h2_b2 > 191 then
                give back nothing
            end
            give back (h2_b0 - 224) * 4096 + (h2_b1 - 128) * 64 + (h2_b2 - 128)
        end
        set h2_b1 to h2_bytes[1]
        set h2_b2 to h2_bytes[2]
        set h2_b3 to h2_bytes[3]
        if h2_b0 < 240 or h2_b0 > 244 or h2_b1 < 128 or h2_b1 > 191 or h2_b2 < 128 or h2_b2 > 191 or h2_b3 < 128 or h2_b3 > 191 then
            give back nothing
        end
        give back (h2_b0 - 240) * 262144 + (h2_b1 - 128) * 4096 + (h2_b2 - 128) * 64 + (h2_b3 - 128)
    end

    to is_formula_ignorable(h2_char)
        set h2_code to CsvInspector.char_codepoint(h2_char)
        if h2_code is nothing then
            give back no
        end
        if h2_code <= 32 then
            give back yes
        end
        if h2_code >= 127 and h2_code <= 159 then
            give back yes
        end
        if h2_code is 160 or h2_code is 173 or h2_code is 847 or h2_code is 1564 then
            give back yes
        end
        if h2_code >= 6155 and h2_code <= 6159 then
            give back yes
        end
        if h2_code is 5760 or h2_code is 6158 or h2_code is 8192 then
            give back yes
        end
        if h2_code >= 917504 and h2_code <= 917631 then
            give back yes
        end
        if h2_code >= 8192 and h2_code <= 8207 then
            give back yes
        end
        if h2_code >= 8232 and h2_code <= 8239 then
            give back yes
        end
        if h2_code >= 8287 and h2_code <= 8303 then
            give back yes
        end
        if h2_code is 12288 or h2_code is 65279 then
            give back yes
        end
        if h2_code >= 65529 and h2_code <= 65533 then
            give back yes
        end
        if h2_code >= 65024 and h2_code <= 65039 then
            give back yes
        end
        if h2_code >= 917760 and h2_code <= 917999 then
            give back yes
        end
        if h2_code >= 56192 and h2_code <= 56255 then
            give back yes
        end
        give back no
    end

    to first_significant_char(h2_text)
        set h2_i to 0
        while h2_i < length(h2_text)
            set h2_char to text.slice(h2_text, h2_i, 1)
            if CsvInspector.is_formula_ignorable(h2_char) is no then
                give back h2_char
            end
            set h2_i to h2_i + 1
        end
        give back ""
    end

    to csv_safe_cell(h2_value)
        set h2_text to to_text(h2_value)
        if length(h2_text) is 0 then
            give back h2_text
        end
        set h2_dangerous to no
        if starts_with(h2_text, "\t") or starts_with(h2_text, "\r") or starts_with(h2_text, "\n") then
            set h2_dangerous to yes
        end
        if h2_dangerous is no then
            set h2_first to CsvInspector.first_significant_char(h2_text)
            if h2_first is "=" or h2_first is "+" or h2_first is "-" or h2_first is "@" then
                set h2_dangerous to yes
            end
        end
        if h2_dangerous is yes then
            give back "'" + h2_text
        end
        give back h2_text
    end

    to csv_quote_cell(h2_value)
        // Safe by default: callers of the quote helper always get formula
        // neutralization. Use render_csv_with_options(..., {sanitize_csv: no})
        // or csv_quote_cell_raw only when an explicit raw export is required.
        give back CsvInspector.csv_export_cell(h2_value, yes)
    end

    to csv_quote_cell_raw(h2_value)
        give back CsvInspector.csv_export_cell(h2_value, no)
    end

    to csv_export_cell(h2_value, h2_sanitize)
        set h2_text to CsvInspector.sanitize_structured_text(to_text(h2_value))
        if h2_sanitize is not no then
            set h2_text to CsvInspector.csv_safe_cell(h2_text)
        end
        if contains(h2_text, ",") or contains(h2_text, "\"") or contains(h2_text, "\n") or contains(h2_text, "\r") then
            give back "\"" + text.replace(h2_text, "\"", "\"\"") + "\""
        end
        give back h2_text
    end

    to render_csv(h2_table)
        give back CsvInspector.render_csv_with_options(h2_table, nothing)
    end

    to render_csv_with_options(h2_table, h2_options)
        if CsvInspector.render_within_budget(h2_table) is no then
            give back "Error: render exceeds cell limit"
        end
        set h2_sanitize to yes
        if h2_options is not nothing then
            if is_record(h2_options) then
                if h2_options.sanitize_csv is no then
                    set h2_sanitize to no
                end
            end
        end
        set h2_lines to []
        set h2_header_cells to []
        for each h2_header in h2_table.headers
            append("h2_header_cells", CsvInspector.csv_export_cell(h2_header, h2_sanitize))
        end
        append("h2_lines", text.join(h2_header_cells, ","))
        set h2_rows_total to length(h2_table.rows)
        set h2_row_index to 0
        while h2_row_index < h2_rows_total
            set h2_row_stop to h2_row_index + LOOP_CHUNK
            if h2_row_stop > h2_rows_total then
                set h2_row_stop to h2_rows_total
            end
            while h2_row_index < h2_row_stop
                set h2_row to h2_table.rows[h2_row_index]
                set h2_cells to []
                for each h2_cell in h2_row
                    append("h2_cells", CsvInspector.csv_export_cell(h2_cell, h2_sanitize))
                end
                append("h2_lines", text.join(h2_cells, ","))
                set h2_row_index to h2_row_index + 1
            end
        end
        give back text.join(h2_lines, "\n")
    end

    to sanitize_json_text(h2_value)
        // Iterative bounded traversal: snapshots and JSON rendering may see
        // nested lists/records supplied by API callers, so every node and key
        // is sanitized without depending on host recursion depth.
        set h2_state to {ok: yes, nodes: 0, stack: [{mode: "value", value: h2_value, depth: 0}], results: []}
        while length(h2_state.stack) > 0
            if h2_state.ok is no then
                break
            end
            set h2_top to length(h2_state.stack) - 1
            set h2_task to h2_state.stack[h2_top]
            set h2_state.stack to take(h2_state.stack, h2_top)
            if h2_task.mode is "combine_list" then
                set h2_count to h2_task.count
                set h2_results_len to length(h2_state.results)
                set h2_start to h2_results_len - h2_count
                if h2_start < 0 then
                    set h2_state.ok to no
                    break
                end
                set h2_out to []
                set h2_i to h2_start
                while h2_i < h2_results_len
                    append("h2_out", h2_state.results[h2_i])
                    set h2_i to h2_i + 1
                end
                set h2_state.results to take(h2_state.results, h2_start)
                set h2_state.results to push(h2_state.results, h2_out)
            else if h2_task.mode is "combine_record" then
                set h2_keys to h2_task.keys
                set h2_count to length(h2_keys)
                set h2_results_len to length(h2_state.results)
                set h2_start to h2_results_len - h2_count
                if h2_start < 0 then
                    set h2_state.ok to no
                    break
                end
                set h2_new_keys to []
                set h2_values to []
                set h2_i to 0
                while h2_i < h2_count
                    set h2_clean_key to CsvInspector.sanitize_structured_text(h2_keys[h2_i])
                    set h2_candidate to h2_clean_key
                    set h2_suffix to 2
                    while CsvInspector.list_contains_text(h2_new_keys, h2_candidate)
                        set h2_candidate to h2_clean_key + "_" + to_text(h2_suffix)
                        set h2_suffix to h2_suffix + 1
                    end
                    append("h2_new_keys", h2_candidate)
                    append("h2_values", h2_state.results[h2_start + h2_i])
                    set h2_i to h2_i + 1
                end
                set h2_state.results to take(h2_state.results, h2_start)
                set h2_state.results to push(h2_state.results, collections.namedtuple(h2_new_keys, h2_values))
            else
                set h2_depth to h2_task.depth
                if h2_depth > MAX_SNAPSHOT_DEPTH or h2_state.nodes >= MAX_JSON_NODES then
                    set h2_state.ok to no
                    break
                end
                set h2_state.nodes to h2_state.nodes + 1
                set h2_value to h2_task.value
                if is_text(h2_value) then
                    set h2_state.results to push(h2_state.results, CsvInspector.sanitize_structured_text(h2_value))
                else if is_number(h2_value) then
                    if CsvInspector.is_finite_number(h2_value) is no then
                        set h2_state.results to push(h2_state.results, "")
                    else
                        set h2_state.results to push(h2_state.results, h2_value)
                    end
                else if is_list(h2_value) then
                    set h2_count to length(h2_value)
                    set h2_state.stack to push(h2_state.stack, {mode: "combine_list", count: h2_count})
                    set h2_j to h2_count - 1
                    while h2_j >= 0
                        set h2_state.stack to push(h2_state.stack, {mode: "value", value: h2_value[h2_j], depth: h2_depth + 1})
                        set h2_j to h2_j - 1
                    end
                else if is_record(h2_value) then
                    set h2_keys to keys(h2_value)
                    set h2_count to length(h2_keys)
                    set h2_state.stack to push(h2_state.stack, {mode: "combine_record", keys: h2_keys})
                    set h2_j to h2_count - 1
                    while h2_j >= 0
                        set h2_state.stack to push(h2_state.stack, {mode: "value", value: collections.field(h2_value, h2_keys[h2_j]), depth: h2_depth + 1})
                        set h2_j to h2_j - 1
                    end
                else if h2_value is yes or h2_value is no or h2_value is nothing then
                    set h2_state.results to push(h2_state.results, h2_value)
                else
                    set h2_state.results to push(h2_state.results, CsvInspector.sanitize_structured_text(to_text(h2_value)))
                end
            end
        end
        if h2_state.ok is no then
            give back ""
        end
        if length(h2_state.results) is not 1 then
            give back ""
        end
        give back h2_state.results[0]
    end

    to sanitize_table_for_json(h2_table)
        set h2_headers to []
        for each h2_header in h2_table.headers
            append("h2_headers", CsvInspector.sanitize_json_text(h2_header))
        end
        set h2_rows to []
        for each h2_row in h2_table.rows
            set h2_cells to []
            for each h2_cell in h2_row
                append("h2_cells", CsvInspector.sanitize_json_text(h2_cell))
            end
            append("h2_rows", h2_cells)
        end
        give back {headers: h2_headers, rows: h2_rows}
    end

    to sanitize_stats_for_json(h2_stats)
        set h2_out to []
        for each h2_stat in h2_stats
            append("h2_out", {
                name: CsvInspector.sanitize_json_text(h2_stat.name),
                count: h2_stat.count,
                present: h2_stat.present,
                missing: h2_stat.missing,
                numeric: h2_stat.numeric,
                distinct: h2_stat.distinct,
                min: CsvInspector.sanitize_json_text(h2_stat.min),
                max: CsvInspector.sanitize_json_text(h2_stat.max),
                sum: CsvInspector.sanitize_json_text(h2_stat.sum),
                mean: CsvInspector.sanitize_json_text(h2_stat.mean),
                median: CsvInspector.sanitize_json_text(h2_stat.median),
                variance: CsvInspector.sanitize_json_text(h2_stat.variance),
                stddev: CsvInspector.sanitize_json_text(h2_stat.stddev),
                top: CsvInspector.sanitize_json_text(h2_stat.top),
                top_count: h2_stat.top_count
            })
        end
        give back h2_out
    end

    to render_json(h2_table, h2_options)
        if CsvInspector.render_within_budget(h2_table) is no then
            give back "Error: render exceeds cell limit"
        end
        set h2_clean to CsvInspector.sanitize_table_for_json(h2_table)
        set h2_payload to {headers: h2_clean.headers, rows: h2_clean.rows, count: length(h2_clean.rows)}
        if h2_options is not nothing then
            if is_record(h2_options) then
                if h2_options.show_stats is yes then
                    set h2_payload.stats to CsvInspector.sanitize_stats_for_json(CsvInspector.stats(h2_table))
                end
            end
        end
        give back json.stringify(h2_payload)
    end

    to render_output(h2_table, h2_options)
        set h2_opts to {}
        if h2_options is not nothing then
            if is_record(h2_options) then
                set h2_opts to h2_options
            end
        end
        if h2_opts.count_only is yes then
            give back to_text(length(h2_table.rows))
        end
        set h2_output to "text"
        if h2_opts.output is not nothing then
            set h2_output to lowercase(trim(to_text(h2_opts.output)))
        end
        if h2_output is "json" then
            give back CsvInspector.render_json(h2_table, h2_opts)
        end
        if h2_output is "csv" then
            give back CsvInspector.render_csv_with_options(h2_table, h2_opts)
        end
        set h2_width to DEFAULT_MAX_WIDTH
        if h2_opts.max_width is not nothing then
            set h2_width to h2_opts.max_width
        end
        set h2_body to CsvInspector.render_with_width(h2_table, h2_width)
        if h2_opts.show_stats is yes then
            give back h2_body + "\n\n" + CsvInspector.render_stats(h2_table)
        end
        give back h2_body
    end

    to render_errors(h2_errors)
        if length(h2_errors) is 0 then
            give back "No parse errors."
        end
        set h2_lines to []
        for each h2_error in h2_errors
            append("h2_lines", "row " + CsvInspector.escape_for_terminal(to_text(h2_error.row)) + ": " + CsvInspector.escape_for_terminal(to_text(h2_error.message)))
        end
        give back text.join(h2_lines, "\n")
    end

    // ---- crash-safe snapshots ---------------------------------------------
    to snapshot_table(h2_table)
        set h2_raw_headers to []
        for each h2_header in h2_table.headers
            append("h2_raw_headers", to_text(h2_header))
        end
        set h2_width to length(h2_raw_headers)
        for each h2_row in h2_table.rows
            if length(h2_row) > h2_width then
                set h2_width to length(h2_row)
            end
        end
        set h2_headers to CsvInspector.normalize_headers(h2_raw_headers, h2_width)
        set h2_rows to []
        for each h2_row in h2_table.rows
            append("h2_rows", CsvInspector.normalize_row(h2_row, h2_width))
        end
        give back {headers: h2_headers, rows: h2_rows}
    end

    to snapshot_boolean_field_valid(h2_value)
        if h2_value is yes or h2_value is no then
            give back yes
        end
        give back no
    end

    to snapshot_columns_field_valid(h2_value)
        if is_text(h2_value) then
            if length(h2_value) > MAX_SNAPSHOT_CELL_CHARS then
                give back no
            end
            give back yes
        end
        if is_list(h2_value) then
            if length(h2_value) > MAX_SNAPSHOT_COLUMNS then
                give back no
            end
            for each h2_col in h2_value
                if not is_text(h2_col) then
                    give back no
                end
                if length(h2_col) > MAX_SNAPSHOT_CELL_CHARS then
                    give back no
                end
            end
            give back yes
        end
        give back no
    end

    to snapshot_options_checked(h2_options)
        set h2_out to {}
        if h2_options is nothing then
            give back {ok: yes, options: h2_out, message: ""}
        end
        if not is_record(h2_options) then
            give back {ok: no, options: {}, message: "snapshot options must be an object"}
        end
        if h2_options.filters is not nothing then
            if not is_list(h2_options.filters) or length(h2_options.filters) > MAX_FILTERS then
                give back {ok: no, options: {}, message: "invalid snapshot filter options"}
            end
            for each h2_spec in h2_options.filters
                if CsvInspector.snapshot_filter_valid(h2_spec) is no then
                    give back {ok: no, options: {}, message: "invalid snapshot filter options"}
                end
            end
            set h2_out.filters to h2_options.filters
        end
        if h2_options.delimiter is not nothing then
            if not is_text(h2_options.delimiter) or CsvInspector.resolve_delimiter(h2_options.delimiter) is "" then
                give back {ok: no, options: {}, message: "invalid snapshot delimiter option"}
            end
            set h2_out.delimiter to h2_options.delimiter
        end
        if h2_options.has_header is not nothing then
            if CsvInspector.snapshot_boolean_field_valid(h2_options.has_header) is no then
                give back {ok: no, options: {}, message: "invalid snapshot boolean option"}
            end
            set h2_out.has_header to h2_options.has_header
        end
        if h2_options.output is not nothing then
            if not is_text(h2_options.output) then
                give back {ok: no, options: {}, message: "invalid snapshot output option"}
            end
            set h2_output to lowercase(trim(h2_options.output))
            if h2_output is not "text" and h2_output is not "json" and h2_output is not "csv" then
                give back {ok: no, options: {}, message: "invalid snapshot output option"}
            end
            set h2_out.output to h2_output
        end
        if h2_options.count_only is not nothing then
            if CsvInspector.snapshot_boolean_field_valid(h2_options.count_only) is no then
                give back {ok: no, options: {}, message: "invalid snapshot boolean option"}
            end
            set h2_out.count_only to h2_options.count_only
        end
        if h2_options.errors_only is not nothing then
            if CsvInspector.snapshot_boolean_field_valid(h2_options.errors_only) is no then
                give back {ok: no, options: {}, message: "invalid snapshot boolean option"}
            end
            set h2_out.errors_only to h2_options.errors_only
        end
        if h2_options.unique_column is not nothing then
            if not is_text(h2_options.unique_column) then
                give back {ok: no, options: {}, message: "invalid snapshot column option"}
            end
            set h2_out.unique_column to h2_options.unique_column
        end
        if h2_options.offset is not nothing then
            set h2_offset to h2_options.offset
            if is_number(h2_offset) and CsvInspector.is_finite_number(h2_offset) and h2_offset >= 0 then
                set h2_out.offset to math.floor(h2_offset)
            else
                set h2_out.offset to 0
            end
        end
        if h2_options.limit is not nothing then
            set h2_limit to h2_options.limit
            if is_number(h2_limit) and CsvInspector.is_finite_number(h2_limit) and h2_limit >= 0 then
                set h2_out.limit to math.floor(h2_limit)
            else
                set h2_out.limit to 0
            end
        end
        if h2_options.sort_column is not nothing then
            if not is_text(h2_options.sort_column) then
                give back {ok: no, options: {}, message: "invalid snapshot column option"}
            end
            set h2_out.sort_column to h2_options.sort_column
        end
        if h2_options.descending is not nothing then
            if CsvInspector.snapshot_boolean_field_valid(h2_options.descending) is no then
                give back {ok: no, options: {}, message: "invalid snapshot boolean option"}
            end
            set h2_out.descending to h2_options.descending
        end
        if h2_options.columns is not nothing then
            if CsvInspector.snapshot_columns_field_valid(h2_options.columns) is no then
                give back {ok: no, options: {}, message: "invalid snapshot columns option"}
            end
            set h2_out.columns to h2_options.columns
        end
        if h2_options.strict is not nothing then
            if CsvInspector.snapshot_boolean_field_valid(h2_options.strict) is no then
                give back {ok: no, options: {}, message: "invalid snapshot boolean option"}
            end
            set h2_out.strict to h2_options.strict
        end
        if h2_options.show_stats is not nothing then
            if CsvInspector.snapshot_boolean_field_valid(h2_options.show_stats) is no then
                give back {ok: no, options: {}, message: "invalid snapshot boolean option"}
            end
            set h2_out.show_stats to h2_options.show_stats
        end
        if h2_options.max_width is not nothing then
            set h2_width to h2_options.max_width
            if is_number(h2_width) and CsvInspector.is_finite_number(h2_width) and h2_width >= 0 then
                set h2_out.max_width to math.floor(h2_width)
            else
                set h2_out.max_width to DEFAULT_MAX_WIDTH
            end
        end
        if h2_options.sanitize_csv is not nothing then
            if CsvInspector.snapshot_boolean_field_valid(h2_options.sanitize_csv) is no then
                give back {ok: no, options: {}, message: "invalid snapshot boolean option"}
            end
            set h2_out.sanitize_csv to h2_options.sanitize_csv
        end
        if h2_options.no_backup is not nothing then
            if CsvInspector.snapshot_boolean_field_valid(h2_options.no_backup) is no then
                give back {ok: no, options: {}, message: "invalid snapshot boolean option"}
            end
            set h2_out.no_backup to h2_options.no_backup
        end
        if h2_options.lock_timeout is not nothing then
            set h2_timeout to h2_options.lock_timeout
            if is_number(h2_timeout) and CsvInspector.is_finite_number(h2_timeout) and h2_timeout >= 0 then
                set h2_out.lock_timeout to h2_timeout
            else
                set h2_out.lock_timeout to 0
            end
        end
        if h2_options.lock_poll is not nothing then
            set h2_poll to h2_options.lock_poll
            if is_number(h2_poll) and CsvInspector.is_finite_number(h2_poll) and h2_poll > 0 then
                set h2_out.lock_poll to h2_poll
            else
                set h2_out.lock_poll to 0.05
            end
        end
        if CsvInspector.snapshot_options_valid(h2_out) is no then
            give back {ok: no, options: {}, message: "invalid snapshot options"}
        end
        give back {ok: yes, options: h2_out, message: ""}
    end

    to snapshot_options(h2_options)
        set h2_checked to CsvInspector.snapshot_options_checked(h2_options)
        if h2_checked.ok is no then
            give back {}
        end
        give back h2_checked.options
    end

    to backup_wanted(h2_options)
        if h2_options is nothing then
            give back yes
        end
        if h2_options.no_backup is yes then
            give back no
        end
        give back yes
    end

    to snapshot_payload_checked(h2_table, h2_meta)
        set h2_source to ""
        set h2_delimiter to ","
        set h2_has_header to yes
        set h2_saved_options to {}
        if h2_meta is not nothing then
            if not is_record(h2_meta) then
                give back {ok: no, payload: nothing, message: "invalid snapshot metadata"}
            end
            if h2_meta.source is not nothing then
                if not is_text(h2_meta.source) then
                    give back {ok: no, payload: nothing, message: "invalid snapshot source metadata"}
                end
                set h2_source to h2_meta.source
            end
            if h2_meta.delimiter is not nothing then
                if not is_text(h2_meta.delimiter) or CsvInspector.resolve_delimiter(h2_meta.delimiter) is "" then
                    give back {ok: no, payload: nothing, message: "invalid snapshot delimiter metadata"}
                end
                set h2_delimiter to h2_meta.delimiter
            end
            if h2_meta.has_header is not nothing then
                if CsvInspector.snapshot_boolean_field_valid(h2_meta.has_header) is no then
                    give back {ok: no, payload: nothing, message: "invalid snapshot header metadata"}
                end
                set h2_has_header to h2_meta.has_header
            end
            if h2_meta.saved_options is not nothing then
                set h2_options_checked to CsvInspector.snapshot_options_checked(h2_meta.saved_options)
                if h2_options_checked.ok is no then
                    give back {ok: no, payload: nothing, message: h2_options_checked.message}
                end
                set h2_saved_options to h2_options_checked.options
            end
        end
        set h2_table_payload to CsvInspector.snapshot_table(h2_table)
        give back {ok: yes, payload: {version: SNAPSHOT_VERSION, app: APP_NAME, app_version: APP_VERSION, saved_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S"), source: h2_source, source_hash: hash_sha256(json.stringify(h2_table_payload)), delimiter: h2_delimiter, has_header: h2_has_header, table: h2_table_payload, options: h2_saved_options}, message: ""}
    end

    to snapshot_payload(h2_table, h2_meta)
        set h2_checked to CsvInspector.snapshot_payload_checked(h2_table, h2_meta)
        if h2_checked.ok is no then
            give back nothing
        end
        give back h2_checked.payload
    end

    to format_snapshot(h2_snapshot)
        // Integrity only: the unkeyed SHA-256 checksum and source_hash detect
        // accidental corruption and stale-table mismatches. They are not an
        // authentication mechanism; anyone who can rewrite the file can
        // recompute both digests. A keyed MAC requires core crypto support.
        set h2_body to json.stringify(h2_snapshot)
        give back hash_sha256(h2_body) + " " + h2_body + "\n"
    end

    to unique_temp_path(h2_base, h2_tag)
        set h2_pid to CsvInspector.current_pid()
        set h2_now to time.now()
        set h2_counter to 0
        set h2_candidate to h2_base + "." + h2_tag + "." + to_text(h2_pid) + "." + to_text(h2_now.seconds) + "." + to_text(h2_now.nanoseconds) + "." + to_text(h2_counter) + ".tmp"
        while CsvInspector.lstat_optional(h2_candidate) is not nothing and h2_counter < 100
            set h2_counter to h2_counter + 1
            set h2_candidate to h2_base + "." + h2_tag + "." + to_text(h2_pid) + "." + to_text(h2_now.seconds) + "." + to_text(h2_now.nanoseconds) + "." + to_text(h2_counter) + ".tmp"
        end
        if CsvInspector.lstat_optional(h2_candidate) is not nothing then
            give back ""
        end
        give back h2_candidate
    end

    to reserve_exclusive_temp(h2_base, h2_tag, h2_content)
        set h2_pid to CsvInspector.current_pid()
        set h2_now to time.now()
        set h2_counter to 0
        while h2_counter < 200
            set h2_candidate to h2_base + "." + h2_tag + "." + to_text(h2_pid) + "." + to_text(h2_now.seconds) + "." + to_text(h2_now.nanoseconds) + "." + to_text(h2_counter) + "." + uuid.generate() + ".tmp"
            set h2_created to no
            try
                set h2_created to files.create_exclusive(h2_candidate, h2_content)
            catch h2_error
                set h2_created to no
            end
            if h2_created is yes then
                give back h2_candidate
            end
            set h2_counter to h2_counter + 1
        end
        give back ""
    end

    to remove_file_quiet(h2_path)
        if not is_text(h2_path) then
            give back nothing
        end
        if trim(h2_path) is "" then
            give back nothing
        end
        if files.exists(h2_path) is no then
            give back nothing
        end
        try
            files.delete(h2_path)
        catch error
            give back nothing
        end
        give back nothing
    end

    to unique_quarantine_path(h2_base)
        if not is_text(h2_base) then
            give back ""
        end
        if trim(h2_base) is "" then
            give back ""
        end
        if CsvInspector.lstat_optional(h2_base) is nothing then
            give back h2_base
        end
        set h2_now to time.now()
        set h2_candidate to h2_base + "." + to_text(h2_now.nanoseconds)
        set h2_counter to 0
        while CsvInspector.lstat_optional(h2_candidate) is not nothing and h2_counter < 1000
            set h2_counter to h2_counter + 1
            set h2_candidate to h2_base + "." + to_text(h2_now.nanoseconds) + "." + to_text(h2_counter)
        end
        if CsvInspector.lstat_optional(h2_candidate) is not nothing then
            give back ""
        end
        give back h2_candidate
    end

    to snapshot_input_within_limits(h2_table)
        if h2_table is nothing or not is_record(h2_table) then
            give back no
        end
        if not is_list(h2_table.headers) or not is_list(h2_table.rows) then
            give back no
        end
        set h2_header_count to length(h2_table.headers)
        set h2_row_count to length(h2_table.rows)
        if h2_header_count > MAX_SNAPSHOT_COLUMNS or h2_row_count > MAX_SNAPSHOT_ROWS then
            give back no
        end
        set h2_width to h2_header_count
        set h2_cell_count to 0
        set h2_total to 0
        for each h2_header in h2_table.headers
            set h2_total to h2_total + length(to_text(h2_header)) + 4
            if h2_total > MAX_SNAPSHOT_BYTES then
                give back no
            end
        end
        for each h2_row in h2_table.rows
            if not is_list(h2_row) then
                give back no
            end
            set h2_row_width to length(h2_row)
            if h2_row_width > MAX_SNAPSHOT_COLUMNS then
                give back no
            end
            if h2_row_width > h2_width then
                set h2_width to h2_row_width
            end
            set h2_cell_count to h2_cell_count + h2_row_width
            if h2_width > MAX_SNAPSHOT_COLUMNS then
                give back no
            end
            if h2_cell_count > MAX_SNAPSHOT_CELLS then
                give back no
            end
            for each h2_cell in h2_row
                set h2_text to to_text(h2_cell)
                if length(h2_text) > MAX_SNAPSHOT_CELL_CHARS then
                    give back no
                end
                set h2_total to h2_total + length(h2_text) + 4
                if h2_total > MAX_SNAPSHOT_BYTES then
                    give back no
                end
            end
        end
        if h2_header_count > 0 and h2_width > h2_header_count then
            if h2_row_count * h2_width > MAX_SNAPSHOT_CELLS then
                give back no
            end
        end
        give back yes
    end

    to save_snapshot(h2_path, h2_table, h2_meta)
        set h2_safe_path to CsvInspector.escape_for_terminal(h2_path)
        if not is_text(h2_path) then
            give back {ok: no, message: "no snapshot path given"}
        end
        if trim(h2_path) is "" then
            give back {ok: no, message: "no snapshot path given"}
        end
        if CsvInspector.snapshot_input_within_limits(h2_table) is no then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": snapshot exceeds size limit"}
        end
        set h2_make_backup to yes
        if h2_meta is not nothing then
            if not is_record(h2_meta) then
                give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": invalid snapshot metadata"}
            end
            if h2_meta.backup is not nothing then
                if CsvInspector.snapshot_boolean_field_valid(h2_meta.backup) is no then
                    give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": invalid snapshot metadata"}
                end
                if h2_meta.backup is no then
                    set h2_make_backup to no
                end
            end
        end
        set h2_payload_checked to CsvInspector.snapshot_payload_checked(h2_table, h2_meta)
        if h2_payload_checked.ok is no then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": " + h2_payload_checked.message}
        end
        set h2_payload to h2_payload_checked.payload
        if CsvInspector.snapshot_valid(h2_payload) is no then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": invalid snapshot metadata"}
        end
        set h2_expected_source_hash to hash_sha256(json.stringify(h2_payload.table))
        if CsvInspector.secure_text_equal(lowercase(h2_expected_source_hash), lowercase(h2_payload.source_hash)) is no then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": snapshot table hash mismatch"}
        end
        set h2_content to CsvInspector.format_snapshot(h2_payload)
        if length(bytes.from_text(h2_content)) > MAX_SNAPSHOT_BYTES then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": snapshot exceeds size limit"}
        end
        set h2_roundtrip to CsvInspector.parse_snapshot_text(h2_content)
        if h2_roundtrip.ok is no then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": " + h2_roundtrip.message}
        end
        if CsvInspector.snapshot_valid(h2_roundtrip.payload) is no then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": invalid snapshot metadata"}
        end
        if CsvInspector.secure_text_equal(lowercase(hash_sha256(json.stringify(h2_roundtrip.payload.table))), lowercase(h2_roundtrip.payload.source_hash)) is no then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": snapshot table hash mismatch"}
        end
        set h2_existing_target to CsvInspector.lstat_optional(h2_path)
        if h2_existing_target is not nothing then
            if h2_existing_target.is_symlink is yes or h2_existing_target.kind is not "file" then
                give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": target is not a regular file"}
            end
        end
        set h2_backup to h2_path + ".bak"
        set h2_existing_backup to CsvInspector.lstat_optional(h2_backup)
        if h2_existing_backup is not nothing then
            if h2_existing_backup.is_symlink is yes or h2_existing_backup.kind is not "file" then
                give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": backup is not a regular file"}
            end
        end
        set h2_temporary to ""
        set h2_backup_temporary to ""
        try
            if h2_make_backup is yes and h2_existing_target is not nothing then
                set h2_old_read to CsvInspector.read_text_bounded(h2_path, MAX_SNAPSHOT_BYTES)
                if h2_old_read.ok is yes then
                    set h2_old_loaded to CsvInspector.parse_snapshot_text(h2_old_read.text)
                    set h2_old_valid to no
                    if h2_old_loaded.ok is yes then
                        if CsvInspector.snapshot_valid(h2_old_loaded.payload) is yes then
                            set h2_old_actual_hash to hash_sha256(json.stringify(h2_old_loaded.payload.table))
                            set h2_old_expected_hash to h2_old_loaded.payload.source_hash
                            if CsvInspector.secure_text_equal(lowercase(h2_old_actual_hash), lowercase(h2_old_expected_hash)) is yes then
                                set h2_old_valid to yes
                            end
                        end
                    end
                    if h2_old_valid is yes then
                        set h2_backup_temporary to CsvInspector.reserve_exclusive_temp(h2_path, "backup", h2_old_read.text)
                        if h2_backup_temporary is "" then
                            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": cannot create backup temporary file"}
                        end
                        files.rename(h2_backup_temporary, h2_backup)
                    end
                end
            end
            set h2_temporary to CsvInspector.reserve_exclusive_temp(h2_path, "write", h2_content)
            if h2_temporary is "" then
                CsvInspector.remove_file_quiet(h2_backup_temporary)
                give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": cannot create temporary file"}
            end
            files.rename(h2_temporary, h2_path)
        catch error of Error h2_problem
            CsvInspector.remove_file_quiet(h2_temporary)
            CsvInspector.remove_file_quiet(h2_backup_temporary)
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": " + CsvInspector.escape_for_terminal(h2_problem.message)}
        end
        give back {ok: yes, message: ""}
    end

    to parse_snapshot_line(h2_line)
        if not is_text(h2_line) then
            give back {ok: no, payload: nothing, message: "snapshot is empty"}
        end
        if trim(h2_line) is "" then
            give back {ok: no, payload: nothing, message: "snapshot is empty"}
        end
        if length(bytes.from_text(h2_line)) > MAX_SNAPSHOT_BYTES + 128 then
            give back {ok: no, payload: nothing, message: "snapshot exceeds size limit"}
        end
        set h2_separator to text.index_of(h2_line, " ")
        if h2_separator is nothing then
            give back {ok: no, payload: nothing, message: "snapshot has no checksum"}
        end
        if h2_separator is 0 then
            give back {ok: no, payload: nothing, message: "snapshot has no checksum"}
        end
        set h2_checksum to text.slice(h2_line, 0, h2_separator)
        set h2_body to text.slice(h2_line, h2_separator + 1, length(h2_line) - h2_separator - 1)
        if CsvInspector.is_sha256_hex(h2_checksum) is no then
            give back {ok: no, payload: nothing, message: "snapshot checksum mismatch"}
        end
        set h2_actual_checksum to hash_sha256(h2_body)
        if CsvInspector.secure_text_equal(lowercase(h2_actual_checksum), lowercase(h2_checksum)) is no then
            give back {ok: no, payload: nothing, message: "snapshot checksum mismatch"}
        end
        if length(bytes.from_text(h2_body)) > MAX_SNAPSHOT_BYTES then
            give back {ok: no, payload: nothing, message: "snapshot exceeds size limit"}
        end
        if CsvInspector.json_text_within_budget(h2_body, MAX_SNAPSHOT_DEPTH, MAX_JSON_NODES) is no then
            give back {ok: no, payload: nothing, message: "snapshot exceeds structure limits"}
        end
        set h2_payload to nothing
        try
            set h2_payload to json.parse(h2_body)
        catch error
            give back {ok: no, payload: nothing, message: "snapshot is not valid JSON"}
        end
        if CsvInspector.json_budget(h2_payload, 0) < 0 then
            give back {ok: no, payload: nothing, message: "snapshot exceeds structure limits"}
        end
        if not is_record(h2_payload) then
            give back {ok: no, payload: nothing, message: "snapshot payload is not an object"}
        end
        give back {ok: yes, payload: h2_payload, message: ""}
    end

    to parse_snapshot_text(h2_text)
        if not is_text(h2_text) then
            give back {ok: no, payload: nothing, message: "snapshot is empty"}
        end
        if trim(h2_text) is "" then
            give back {ok: no, payload: nothing, message: "snapshot is empty"}
        end
        if length(bytes.from_text(h2_text)) > MAX_SNAPSHOT_BYTES then
            give back {ok: no, payload: nothing, message: "snapshot exceeds size limit"}
        end
        // Do not split the whole payload: a newline flood inside the byte
        // limit would materialize millions of list entries. Parse the first
        // line and verify the remaining bytes are only whitespace.
        set h2_newline to text.index_of(h2_text, "\n")
        set h2_first_line to h2_text
        set h2_trailing to ""
        if h2_newline is not nothing then
            set h2_first_line to text.slice(h2_text, 0, h2_newline)
            set h2_trailing to text.slice(h2_text, h2_newline + 1, length(h2_text) - h2_newline - 1)
        end
        if trim(h2_trailing) is not "" then
            give back {ok: no, payload: nothing, message: "snapshot has trailing data"}
        end
        give back CsvInspector.parse_snapshot_line(trim(h2_first_line))
    end

    to is_sha256_hex(sv_text)
        if not is_text(sv_text) then
            give back no
        end
        if length(sv_text) is not 64 then
            give back no
        end
        try
            if regex.is_match(sv_text, "^[0-9a-fA-F]+$") is yes then
                give back yes
            end
        catch error
            give back no
        end
        give back no
    end

    to snapshot_headers_unique(sv_headers)
        set sv_seen to collections.defaultdict(no)
        for each sv_header in sv_headers
            set sv_key to lowercase(sv_header)
            if collections.get(sv_seen, sv_key).value is yes then
                give back no
            end
            set sv_seen to collections.put(sv_seen, sv_key, yes)
        end
        give back yes
    end

    to snapshot_scalar_valid(sv_value)
        if is_text(sv_value) then
            give back yes
        end
        if is_number(sv_value) then
            if CsvInspector.is_finite_number(sv_value) is yes then
                give back yes
            end
            give back no
        end
        if sv_value is yes or sv_value is no or sv_value is nothing then
            give back yes
        end
        give back no
    end

    to snapshot_filter_valid(sv_spec)
        if not is_record(sv_spec) then
            give back no
        end
        set sv_has_column to no
        set sv_has_value to no
        for each sv_key in keys(sv_spec)
            if sv_key is "column" then
                set sv_has_column to yes
            end
            if sv_key is "value" then
                set sv_has_value to yes
            end
            if sv_key is not "column" and sv_key is not "operator" and sv_key is not "value" then
                give back no
            end
        end
        if sv_has_column is no or sv_has_value is no then
            give back no
        end
        if sv_spec.column is nothing then
            give back no
        end
        if not is_text(sv_spec.column) then
            give back no
        end
        if trim(sv_spec.column) is "" then
            give back no
        end
        if sv_spec.operator is not nothing and not is_text(sv_spec.operator) then
            give back no
        end
        if CsvInspector.snapshot_scalar_valid(sv_spec.value) is no then
            give back no
        end
        give back yes
    end

    to snapshot_options_valid(sv_options)
        if sv_options is nothing then
            give back yes
        end
        if not is_record(sv_options) then
            give back no
        end
        set sv_keys to keys(sv_options)
        if length(sv_keys) > 64 then
            give back no
        end
        for each sv_key in sv_keys
            set sv_value to collections.field(sv_options, sv_key)
            if sv_key is "filters" then
                if not is_list(sv_value) then
                    give back no
                end
                if length(sv_value) > MAX_FILTERS then
                    give back no
                end
                for each sv_spec in sv_value
                    if CsvInspector.snapshot_filter_valid(sv_spec) is no then
                        give back no
                    end
                end
            else if sv_key is "delimiter" then
                if not is_text(sv_value) then
                    give back no
                end
                if CsvInspector.resolve_delimiter(sv_value) is "" then
                    give back no
                end
            else if sv_key is "has_header" or sv_key is "strict" or sv_key is "show_stats" or sv_key is "sanitize_csv" or sv_key is "no_backup" or sv_key is "count_only" or sv_key is "errors_only" or sv_key is "descending" then
                if sv_value is not yes and sv_value is not no then
                    give back no
                end
            else if sv_key is "output" then
                if not is_text(sv_value) then
                    give back no
                end
                set sv_output to lowercase(trim(sv_value))
                if sv_output is not "text" and sv_output is not "json" and sv_output is not "csv" then
                    give back no
                end
            else if sv_key is "columns" then
                if is_text(sv_value) then
                    set sv_columns_ok to yes
                    if length(sv_value) > MAX_SNAPSHOT_CELL_CHARS then
                        set sv_columns_ok to no
                    end
                else if is_list(sv_value) then
                    set sv_columns_ok to yes
                    if length(sv_value) > MAX_SNAPSHOT_COLUMNS then
                        set sv_columns_ok to no
                    end
                    for each sv_col in sv_value
                        if not is_text(sv_col) then
                            set sv_columns_ok to no
                        else if length(sv_col) > MAX_SNAPSHOT_CELL_CHARS then
                            set sv_columns_ok to no
                        end
                    end
                else
                    set sv_columns_ok to no
                end
                if sv_columns_ok is no then
                    give back no
                end
            else if sv_key is "unique_column" or sv_key is "sort_column" then
                if not is_text(sv_value) then
                    give back no
                end
            else if sv_key is "offset" or sv_key is "limit" or sv_key is "max_width" then
                if CsvInspector.is_finite_number(sv_value) is no then
                    give back no
                end
                if math.floor(sv_value) is not sv_value then
                    give back no
                end
                if sv_value < 0 then
                    give back no
                end
            else if sv_key is "lock_timeout" then
                if CsvInspector.is_finite_number(sv_value) is no then
                    give back no
                end
                if sv_value < 0 then
                    give back no
                end
            else if sv_key is "lock_poll" then
                if CsvInspector.is_finite_number(sv_value) is no then
                    give back no
                end
                if sv_value <= 0 then
                    give back no
                end
            else
                give back no
            end
        end
        give back yes
    end

    to optional_snapshot_fields_valid(h2_payload)
        if h2_payload.app_version is not nothing then
            if not is_text(h2_payload.app_version) then
                give back no
            end
        end
        if h2_payload.saved_at is not nothing then
            if not is_text(h2_payload.saved_at) then
                give back no
            end
        end
        if h2_payload.source is not nothing then
            if not is_text(h2_payload.source) then
                give back no
            end
        end
        if h2_payload.delimiter is not nothing then
            if not is_text(h2_payload.delimiter) then
                give back no
            end
            if CsvInspector.resolve_delimiter(h2_payload.delimiter) is "" then
                give back no
            end
        end
        if h2_payload.has_header is not nothing then
            if h2_payload.has_header is not yes and h2_payload.has_header is not no then
                give back no
            end
        end
        if CsvInspector.snapshot_options_valid(h2_payload.options) is no then
            give back no
        end
        if h2_payload.source_hash is nothing then
            give back no
        end
        if CsvInspector.is_sha256_hex(h2_payload.source_hash) is no then
            give back no
        end
        give back yes
    end

    to snapshot_valid(h2_payload)
        if not is_record(h2_payload) then
            give back no
        end
        if CsvInspector.json_budget(h2_payload, 0) < 0 then
            give back no
        end
        if not is_number(h2_payload.version) or h2_payload.version is not SNAPSHOT_VERSION then
            give back no
        end
        if not is_text(h2_payload.app) or h2_payload.app is not APP_NAME then
            give back no
        end
        if CsvInspector.optional_snapshot_fields_valid(h2_payload) is no then
            give back no
        end
        if not is_record(h2_payload.table) then
            give back no
        end
        if not is_list(h2_payload.table.headers) or not is_list(h2_payload.table.rows) then
            give back no
        end
        set h2_header_count to length(h2_payload.table.headers)
        set h2_row_count to length(h2_payload.table.rows)
        if h2_header_count > MAX_SNAPSHOT_COLUMNS or h2_row_count > MAX_SNAPSHOT_ROWS then
            give back no
        end
        if h2_header_count is 0 and h2_row_count > 0 then
            give back no
        end
        if h2_header_count > 0 and h2_row_count * h2_header_count > MAX_SNAPSHOT_CELLS then
            give back no
        end
        for each h2_header in h2_payload.table.headers
            if not is_text(h2_header) then
                give back no
            end
            if trim(h2_header) is "" then
                give back no
            end
            if length(h2_header) > MAX_SNAPSHOT_CELL_CHARS then
                give back no
            end
        end
        if CsvInspector.snapshot_headers_unique(h2_payload.table.headers) is no then
            give back no
        end
        for each h2_row in h2_payload.table.rows
            if not is_list(h2_row) then
                give back no
            end
            if length(h2_row) is not h2_header_count then
                give back no
            end
            for each h2_cell in h2_row
                if not is_text(h2_cell) then
                    give back no
                end
                if length(h2_cell) > MAX_SNAPSHOT_CELL_CHARS then
                    give back no
                end
            end
        end
        give back yes
    end

    to read_snapshot_file(h2_path)
        if not is_text(h2_path) then
            give back {ok: no, payload: nothing, table: nothing, message: "no snapshot path given"}
        end
        if trim(h2_path) is "" then
            give back {ok: no, payload: nothing, table: nothing, message: "no snapshot path given"}
        end
        set h2_safe_path to CsvInspector.escape_for_terminal(h2_path)
        set h2_stat to CsvInspector.lstat_optional(h2_path)
        if h2_stat is nothing then
            give back {ok: no, payload: nothing, table: nothing, message: "snapshot not found: " + h2_safe_path}
        end
        if h2_stat.is_symlink is yes or h2_stat.kind is "symlink" then
            give back {ok: no, payload: nothing, table: nothing, message: "snapshot path is a symbolic link: " + h2_safe_path}
        end
        if h2_stat.kind is not "file" then
            give back {ok: no, payload: nothing, table: nothing, message: "snapshot path is not a regular file: " + h2_safe_path}
        end
        if h2_stat.size is not nothing then
            if h2_stat.size > MAX_SNAPSHOT_BYTES then
                give back {ok: no, payload: nothing, table: nothing, message: "snapshot exceeds size limit"}
            end
        end
        set h2_read to CsvInspector.read_text_bounded(h2_path, MAX_SNAPSHOT_BYTES)
        if h2_read.ok is no then
            if contains(h2_read.message, "not found") then
                give back {ok: no, payload: nothing, table: nothing, message: "snapshot not found: " + h2_safe_path}
            end
            give back {ok: no, payload: nothing, table: nothing, message: "cannot read snapshot: " + CsvInspector.escape_for_terminal(h2_read.message)}
        end
        set h2_loaded to CsvInspector.parse_snapshot_text(h2_read.text)
        if h2_loaded.ok is no then
            give back {ok: no, payload: nothing, table: nothing, message: h2_loaded.message}
        end
        if CsvInspector.snapshot_valid(h2_loaded.payload) is no then
            give back {ok: no, payload: nothing, table: nothing, message: "snapshot is not a valid csv_inspector state"}
        end
        set h2_expected_hash to h2_loaded.payload.source_hash
        set h2_actual_hash to hash_sha256(json.stringify(h2_loaded.payload.table))
        if CsvInspector.secure_text_equal(lowercase(h2_actual_hash), lowercase(h2_expected_hash)) is no then
            give back {ok: no, payload: nothing, table: nothing, message: "snapshot table hash mismatch"}
        end
        give back {ok: yes, payload: h2_loaded.payload, table: {headers: h2_loaded.payload.table.headers, rows: h2_loaded.payload.table.rows}, message: ""}
    end

    to load_snapshot(h2_path)
        give back CsvInspector.read_snapshot_file(h2_path)
    end

    to looks_like_snapshot(h2_path)
        if not is_text(h2_path) then
            give back no
        end
        if trim(h2_path) is "" then
            give back no
        end
        set h2_stat to CsvInspector.lstat_optional(h2_path)
        if h2_stat is nothing then
            give back no
        end
        if h2_stat.is_symlink is yes or h2_stat.kind is not "file" then
            give back no
        end
        if h2_stat.size is not nothing then
            if h2_stat.size > MAX_SNAPSHOT_BYTES then
                give back no
            end
        end
        set h2_read to CsvInspector.read_text_bounded(h2_path, MAX_SNAPSHOT_BYTES)
        if h2_read.ok is no then
            give back no
        end
        set h2_first_newline to text.index_of(h2_read.text, "\n")
        set h2_first to h2_read.text
        if h2_first_newline is not nothing then
            set h2_first to text.slice(h2_read.text, 0, h2_first_newline)
        end
        if length(h2_first) < 66 then
            give back no
        end
        set h2_checksum to text.slice(h2_first, 0, 64)
        if regex.is_match(h2_checksum, "^[0-9a-fA-F]+$") is no then
            give back no
        end
        if text.slice(h2_first, 64, 1) is not " " then
            give back no
        end
        set h2_body to text.slice(h2_first, 65, length(h2_first) - 65)
        if CsvInspector.json_text_within_budget(h2_body, MAX_SNAPSHOT_DEPTH, MAX_JSON_NODES) is no then
            give back no
        end
        set h2_payload to nothing
        try
            set h2_payload to json.parse(h2_body)
        catch error
            give back no
        end
        if is_record(h2_payload) is no then
            give back no
        end
        if is_number(h2_payload.version) is no or h2_payload.version is not SNAPSHOT_VERSION then
            give back no
        end
        if is_text(h2_payload.app) is no or h2_payload.app is not APP_NAME then
            give back no
        end
        if is_record(h2_payload.table) is no then
            give back no
        end
        if is_list(h2_payload.table.headers) is no or is_list(h2_payload.table.rows) is no then
            give back no
        end
        give back yes
    end

    to quarantine_snapshot(h2_path)
        if not is_text(h2_path) then
            give back ""
        end
        if trim(h2_path) is "" then
            give back ""
        end
        if CsvInspector.lstat_optional(h2_path) is nothing then
            give back ""
        end
        if CsvInspector.looks_like_snapshot(h2_path) is no then
            give back ""
        end
        set h2_backup to CsvInspector.unique_quarantine_path(h2_path + ".corrupt." + to_text(time.now().seconds))
        if h2_backup is "" then
            give back ""
        end
        try
            files.rename(h2_path, h2_backup)
        catch error
            give back ""
        end
        give back h2_backup
    end

    to load_or_recover_snapshot(h2_path)
        if not is_text(h2_path) then
            give back {ok: no, payload: nothing, table: nothing, recovered: no, fresh: yes, backup: "", backup_used: no, message: "no snapshot path given"}
        end
        if trim(h2_path) is "" then
            give back {ok: no, payload: nothing, table: nothing, recovered: no, fresh: yes, backup: "", backup_used: no, message: "no snapshot path given"}
        end
        set h2_backup_path to h2_path + ".bak"
        if files.exists(h2_path) is no then
            if files.exists(h2_backup_path) is yes then
                set h2_missing_backup to CsvInspector.read_snapshot_file(h2_backup_path)
                if h2_missing_backup.ok is yes then
                    give back {ok: yes, payload: h2_missing_backup.payload, table: h2_missing_backup.table, recovered: no, fresh: no, backup: "", backup_used: yes, message: ""}
                end
                CsvInspector.quarantine_snapshot(h2_backup_path)
            end
            give back {ok: no, payload: nothing, table: nothing, recovered: no, fresh: yes, backup: "", backup_used: no, message: "snapshot not found: " + CsvInspector.escape_for_terminal(h2_path)}
        end
        set h2_loaded to CsvInspector.read_snapshot_file(h2_path)
        if h2_loaded.ok is yes then
            give back {ok: yes, payload: h2_loaded.payload, table: h2_loaded.table, recovered: no, fresh: no, backup: "", backup_used: no, message: ""}
        end
        set h2_backup to CsvInspector.quarantine_snapshot(h2_path)
        set h2_backup_loaded to CsvInspector.read_snapshot_file(h2_backup_path)
        if h2_backup_loaded.ok is yes then
            give back {ok: yes, payload: h2_backup_loaded.payload, table: h2_backup_loaded.table, recovered: yes, fresh: no, backup: h2_backup, backup_used: yes, message: h2_loaded.message}
        end
        set h2_backup_quarantine to CsvInspector.quarantine_snapshot(h2_backup_path)
        if h2_backup_quarantine is not "" then
            set h2_backup to h2_backup_quarantine
        end
        give back {ok: no, payload: nothing, table: nothing, recovered: yes, fresh: yes, backup: h2_backup, backup_used: no, message: h2_loaded.message}
    end

    // ---- cooperative single-writer lock -----------------------------------
    to normalize_path(h2_path)
        if not is_text(h2_path) then
            give back ""
        end
        set h2_value to text.replace(h2_path, "\\", "/")
        set h2_absolute to starts_with(h2_value, "/")
        set h2_parts to text.split(h2_value, "/")
        set h2_stack to []
        for each h2_part in h2_parts
            if h2_part is not "" and h2_part is not "." then
                if h2_part is ".." then
                    if length(h2_stack) > 0 then
                        if h2_stack[length(h2_stack) - 1] is not ".." then
                            set h2_stack to take(h2_stack, length(h2_stack) - 1)
                        else if h2_absolute is no then
                            set h2_stack to push(h2_stack, h2_part)
                        end
                    else if h2_absolute is no then
                        set h2_stack to push(h2_stack, h2_part)
                    end
                else
                    set h2_stack to push(h2_stack, h2_part)
                end
            end
        end
        if h2_absolute is yes then
            give back "/" + join(h2_stack, "/")
        end
        if length(h2_stack) is 0 then
            give back "."
        end
        give back join(h2_stack, "/")
    end

    to canonical_path_key(h2_path)
        if not is_text(h2_path) then
            give back ""
        end
        if trim(h2_path) is "" then
            give back ""
        end
        set h2_norm to CsvInspector.normalize_path(h2_path)
        set h2_resolved to h2_norm
        try
            set h2_resolved to to_text(path.resolve(h2_path))
        catch h2_resolve_error
            set h2_resolved to h2_norm
        end
        set h2_real to ""
        try
            set h2_real to to_text(path.realpath(h2_path))
        catch h2_real_error
            set h2_real to ""
        end
        if h2_real is not "" then
            give back lowercase(h2_real)
        end
        set h2_base to h2_resolved
        if h2_base is "" then
            set h2_base to h2_norm
        end
        if h2_base is "" then
            give back ""
        end
        set h2_parent to "."
        set h2_leaf to h2_base
        set h2_slash to text.last_index_of(h2_base, "/")
        if h2_slash is not nothing then
            if h2_slash > 0 then
                set h2_parent to text.slice(h2_base, 0, h2_slash)
            else
                set h2_parent to "/"
            end
            set h2_leaf to text.slice(h2_base, h2_slash + 1, length(h2_base) - h2_slash - 1)
        end
        set h2_parent_real to ""
        try
            set h2_parent_real to to_text(path.realpath(h2_parent))
        catch h2_parent_error
            set h2_parent_real to ""
        end
        if h2_parent_real is not "" then
            if ends_with(h2_parent_real, "/") then
                give back lowercase(h2_parent_real + h2_leaf)
            end
            give back lowercase(h2_parent_real + "/" + h2_leaf)
        end
        give back lowercase(h2_base)
    end

    to paths_alias(h2_left, h2_right)
        if not is_text(h2_left) or not is_text(h2_right) then
            give back no
        end
        if trim(h2_left) is "" or trim(h2_right) is "" then
            give back no
        end
        set h2_left_key to CsvInspector.canonical_path_key(h2_left)
        set h2_right_key to CsvInspector.canonical_path_key(h2_right)
        if h2_left_key is not "" and h2_left_key is h2_right_key then
            give back yes
        end
        set h2_left_exists to CsvInspector.lstat_optional(h2_left)
        set h2_right_exists to CsvInspector.lstat_optional(h2_right)
        if h2_left_exists is not nothing then
            if h2_right_exists is not nothing then
                try
                    if path.same_file(h2_left, h2_right) is yes then
                        give back yes
                    end
                catch h2_same_error
                    set h2_same_error to nothing
                end
            end
        end
        give back no
    end

    to current_pid()
        set h2_text to ""
        try
            set h2_text to files.read("/proc/self/stat")
        catch error
            give back 0
        end
        set h2_words to split(h2_text, " ")
        if length(h2_words) is 0 then
            give back 0
        end
        give back math.floor(CsvInspector.to_number_or(h2_words[0], 0))
    end

    to default_lock_path(h2_path)
        if not is_text(h2_path) then
            give back ""
        end
        if trim(h2_path) is "" then
            give back ""
        end
        give back h2_path + DEFAULT_LOCK_SUFFIX
    end

    to new_session(h2_pid)
        set h2_now to time.now()
        set h2_token to ""
        try
            set h2_token to uuid.generate()
        catch h2_token_error
            set h2_token to to_text(h2_now.nanoseconds)
        end
        give back to_text(h2_pid) + "-" + to_text(h2_now.seconds) + "-" + to_text(h2_now.nanoseconds) + "-" + h2_token
    end

    to process_start_time(h2_pid, h2_root)
        if h2_pid is nothing then
            give back ""
        end
        set h2_root_text to "/proc"
        if h2_root is not nothing then
            if trim(to_text(h2_root)) is not "" then
                set h2_root_text to to_text(h2_root)
            end
        end
        set h2_proc_dir to path.join(h2_root_text, trim(to_text(h2_pid)))
        set h2_stat_text to ""
        try
            set h2_stat_text to files.read(h2_proc_dir + "/stat")
        catch h2_stat_error
            give back ""
        end
        set h2_close to text.last_index_of(h2_stat_text, ")")
        if h2_close is nothing then
            give back ""
        end
        if h2_close + 2 >= length(h2_stat_text) then
            give back ""
        end
        set h2_rest to text.slice(h2_stat_text, h2_close + 2, length(h2_stat_text) - h2_close - 2)
        set h2_parts to split(h2_rest, " ")
        if length(h2_parts) <= 19 then
            give back ""
        end
        give back h2_parts[19]
    end

    to valid_pid_number(h2_pid)
        set h2_num to CsvInspector.number_or_nothing(h2_pid)
        if h2_num is nothing then
            give back 0
        end
        if CsvInspector.is_finite_number(h2_num) is no then
            give back 0
        end
        if h2_num <= 0 then
            give back 0
        end
        if math.floor(h2_num) is not h2_num then
            give back 0
        end
        give back math.floor(h2_num)
    end

    to lock_payload(h2_pid, h2_session)
        give back CsvInspector.lock_payload_for(h2_pid, h2_session, "/proc")
    end

    to lock_payload_for(h2_pid, h2_session, h2_root)
        set h2_start to CsvInspector.process_start_time(h2_pid, h2_root)
        give back {pid: h2_pid, session: h2_session, pid_start: h2_start, started_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S"), app: APP_NAME, version: APP_VERSION}
    end

    to read_lock(h2_path)
        if not is_text(h2_path) then
            give back {ok: no, owner: nothing, message: "no lock path given"}
        end
        if trim(h2_path) is "" then
            give back {ok: no, owner: nothing, message: "no lock path given"}
        end
        set h2_stat to CsvInspector.lstat_optional(h2_path)
        if h2_stat is nothing then
            give back {ok: no, owner: nothing, message: "lock not found"}
        end
        if h2_stat.is_symlink is yes or h2_stat.kind is "symlink" then
            give back {ok: no, owner: nothing, message: "lock is a symbolic link"}
        end
        if h2_stat.kind is not "file" then
            give back {ok: no, owner: nothing, message: "lock is not a regular file"}
        end
        if h2_stat.size is not nothing then
            if h2_stat.size > MAX_LOCK_BYTES then
                give back {ok: no, owner: nothing, message: "lock exceeds size limit"}
            end
        end
        set h2_read to CsvInspector.read_text_bounded(h2_path, MAX_LOCK_BYTES)
        if h2_read.ok is no then
            give back {ok: no, owner: nothing, message: "cannot read lock: " + CsvInspector.escape_for_terminal(h2_read.message)}
        end
        if CsvInspector.json_text_within_budget(trim(h2_read.text), MAX_SNAPSHOT_DEPTH, 4096) is no then
            give back {ok: no, owner: nothing, message: "lock exceeds structure limits"}
        end
        set h2_owner to nothing
        try
            set h2_owner to json.parse(trim(h2_read.text))
        catch error
            give back {ok: no, owner: nothing, message: "lock is not valid JSON"}
        end
        if not is_record(h2_owner) then
            give back {ok: no, owner: nothing, message: "lock payload is not an object"}
        end
        give back {ok: yes, owner: h2_owner, message: ""}
    end

    to valid_lock_owner(h2_owner)
        if not is_record(h2_owner) then
            give back no
        end
        if CsvInspector.valid_pid_number(h2_owner.pid) <= 0 then
            give back no
        end
        if h2_owner.session is nothing or not is_text(h2_owner.session) then
            give back no
        end
        if trim(h2_owner.session) is "" then
            give back no
        end
        if h2_owner.pid_start is not nothing then
            if not is_text(h2_owner.pid_start) then
                give back no
            end
        end
        give back yes
    end

    to pid_alive(h2_pid, h2_root)
        set h2_number to CsvInspector.valid_pid_number(h2_pid)
        if h2_number <= 0 then
            give back no
        end
        set h2_proc_root to h2_root
        if h2_root is nothing then
            set h2_proc_root to "/proc"
        else if trim(to_text(h2_root)) is "" then
            set h2_proc_root to "/proc"
        end
        give back files.exists(path.join(to_text(h2_proc_root), to_text(h2_number)))
    end

    to pid_alive_with_start(h2_pid, h2_expected_start, h2_root)
        if CsvInspector.pid_alive(h2_pid, h2_root) is no then
            give back no
        end
        if h2_expected_start is nothing then
            give back yes
        end
        if not is_text(h2_expected_start) then
            give back no
        end
        if trim(h2_expected_start) is "" then
            give back yes
        end
        set h2_actual_start to CsvInspector.process_start_time(h2_pid, h2_root)
        if h2_actual_start is "" then
            give back no
        end
        give back h2_actual_start is trim(h2_expected_start)
    end

    to lock_stale(h2_path, h2_root)
        set h2_current to CsvInspector.read_lock(h2_path)
        if h2_current.ok is no then
            give back yes
        end
        if CsvInspector.valid_lock_owner(h2_current.owner) is no then
            give back yes
        end
        set h2_owner_pid to CsvInspector.valid_pid_number(h2_current.owner.pid)
        set h2_expected_start to nothing
        if h2_current.owner.pid_start is not nothing then
            set h2_expected_start to to_text(h2_current.owner.pid_start)
        end
        give back not CsvInspector.pid_alive_with_start(h2_owner_pid, h2_expected_start, h2_root)
    end

    to same_lock_owner(h2_left, h2_right)
        if not is_record(h2_left) or not is_record(h2_right) then
            give back no
        end
        if CsvInspector.valid_lock_owner(h2_left) is no or CsvInspector.valid_lock_owner(h2_right) is no then
            give back no
        end
        if CsvInspector.valid_pid_number(h2_left.pid) is not CsvInspector.valid_pid_number(h2_right.pid) then
            give back no
        end
        if trim(to_text(h2_left.session)) is not trim(to_text(h2_right.session)) then
            give back no
        end
        set h2_left_start to ""
        if h2_left.pid_start is not nothing then
            set h2_left_start to trim(to_text(h2_left.pid_start))
        end
        set h2_right_start to ""
        if h2_right.pid_start is not nothing then
            set h2_right_start to trim(to_text(h2_right.pid_start))
        end
        give back h2_left_start is h2_right_start
    end

    to restore_detached_lock(h2_tombstone, h2_path)
        if CsvInspector.lstat_optional(h2_path) is nothing then
            try
                files.rename(h2_tombstone, h2_path)
            catch h2_restore_error
                give back no
            end
            give back yes
        end
        give back no
    end

    to detach_lock_path(h2_path, h2_tag)
        set h2_tombstone to CsvInspector.unique_temp_path(h2_path, h2_tag)
        if h2_tombstone is "" then
            give back {ok: no, path: "", message: "cannot allocate lock tombstone"}
        end
        try
            files.rename(h2_path, h2_tombstone)
        catch h2_detach_error
            give back {ok: no, path: "", message: "cannot detach lock: " + CsvInspector.escape_for_terminal(to_text(h2_detach_error))}
        end
        give back {ok: yes, path: h2_tombstone, message: ""}
    end

    to acquire_lock(h2_path, h2_pid, h2_session, h2_root)
        if not is_text(h2_path) then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        if trim(h2_path) is "" then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        if CsvInspector.valid_pid_number(h2_pid) <= 0 then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "invalid lock owner pid"}
        end
        if not is_text(h2_session) then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "invalid lock session"}
        end
        if trim(h2_session) is "" then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "invalid lock session"}
        end
        set h2_stale to no
        set h2_stat to CsvInspector.lstat_optional(h2_path)
        if h2_stat is not nothing then
            if h2_stat.is_symlink is yes or h2_stat.kind is "symlink" then
                give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot use symbolic link as lock path: " + CsvInspector.escape_for_terminal(h2_path)}
            end
            if h2_stat.kind is not "file" then
                give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot use non-regular lock path: " + CsvInspector.escape_for_terminal(h2_path)}
            end
            set h2_current to CsvInspector.read_lock(h2_path)
            if h2_current.ok is no then
                give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot reclaim malformed lock " + CsvInspector.escape_for_terminal(h2_path) + ": " + CsvInspector.escape_for_terminal(h2_current.message)}
            end
            if CsvInspector.valid_lock_owner(h2_current.owner) is no then
                give back {ok: no, acquired: no, stale: no, owner: h2_current.owner, message: "cannot reclaim malformed lock " + CsvInspector.escape_for_terminal(h2_path) + ": invalid owner fields"}
            end
            set h2_owner_pid to CsvInspector.valid_pid_number(h2_current.owner.pid)
            set h2_owner_session to trim(to_text(h2_current.owner.session))
            set h2_wanted_session to trim(to_text(h2_session))
            if h2_owner_pid is CsvInspector.valid_pid_number(h2_pid) and h2_owner_session is h2_wanted_session then
                give back {ok: yes, acquired: yes, stale: no, owner: h2_current.owner, message: ""}
            end
            set h2_expected_start to nothing
            if h2_current.owner.pid_start is not nothing then
                set h2_expected_start to to_text(h2_current.owner.pid_start)
            end
            if CsvInspector.pid_alive_with_start(h2_owner_pid, h2_expected_start, h2_root) is yes then
                give back {ok: no, acquired: no, stale: no, owner: h2_current.owner, message: "csv_inspector is already running (pid " + to_text(h2_owner_pid) + ")"}
            end
            set h2_stale to yes
            set h2_detached to CsvInspector.detach_lock_path(h2_path, "stale")
            if h2_detached.ok is no then
                if CsvInspector.lstat_optional(h2_path) is not nothing then
                    give back {ok: no, acquired: no, stale: yes, owner: h2_current.owner, message: "cannot remove stale lock " + CsvInspector.escape_for_terminal(h2_path) + ": " + CsvInspector.escape_for_terminal(h2_detached.message)}
                end
            end
            if h2_detached.ok is yes then
                set h2_detached_owner to CsvInspector.read_lock(h2_detached.path)
                if h2_detached_owner.ok is yes and CsvInspector.same_lock_owner(h2_detached_owner.owner, h2_current.owner) is yes then
                    CsvInspector.remove_file_quiet(h2_detached.path)
                else
                    CsvInspector.restore_detached_lock(h2_detached.path, h2_path)
                    give back {ok: no, acquired: no, stale: yes, owner: h2_current.owner, message: "lock changed during stale reclamation: " + CsvInspector.escape_for_terminal(h2_path)}
                end
            end
        end
        set h2_payload to CsvInspector.lock_payload_for(h2_pid, h2_session, h2_root)
        set h2_created to no
        set h2_create_problem to ""
        try
            set h2_created to files.create_exclusive(h2_path, json.stringify(h2_payload) + "\n")
        catch error of Error h2_problem
            set h2_create_problem to h2_problem.message
        end
        if h2_created is no then
            set h2_failure_message to "cannot write lock " + CsvInspector.escape_for_terminal(h2_path)
            if h2_create_problem is not "" then
                set h2_failure_message to h2_failure_message + ": " + CsvInspector.escape_for_terminal(h2_create_problem)
            else
                set h2_failure_message to h2_failure_message + ": lock changed during acquisition"
            end
            give back {ok: no, acquired: no, stale: h2_stale, owner: h2_payload, message: h2_failure_message}
        end
        set h2_created_stat to CsvInspector.lstat_optional(h2_path)
        if h2_created_stat is nothing then
            give back {ok: no, acquired: no, stale: h2_stale, owner: h2_payload, message: "cannot verify lock " + CsvInspector.escape_for_terminal(h2_path) + ": file disappeared"}
        end
        if h2_created_stat.is_symlink is yes or h2_created_stat.kind is not "file" then
            CsvInspector.remove_file_quiet(h2_path)
            give back {ok: no, acquired: no, stale: h2_stale, owner: h2_payload, message: "cannot verify lock " + CsvInspector.escape_for_terminal(h2_path) + ": not a regular file"}
        end
        give back {ok: yes, acquired: yes, stale: h2_stale, owner: h2_payload, message: ""}
    end

    to acquire_lock_wait(h2_path, h2_pid, h2_session, h2_root, h2_timeout, h2_poll)
        set h2_wait to CsvInspector.to_number_or(h2_timeout, 0)
        if h2_wait <= 0 then
            give back CsvInspector.acquire_lock(h2_path, h2_pid, h2_session, h2_root)
        end
        if h2_wait > MAX_LOCK_WAIT then
            set h2_wait to MAX_LOCK_WAIT
        end
        set h2_interval to CsvInspector.to_number_or(h2_poll, 0.05)
        if h2_interval <= 0 then
            set h2_interval to 0.05
        end
        if h2_interval < MIN_LOCK_POLL then
            set h2_interval to MIN_LOCK_POLL
        end
        set h2_attempts to math.floor(h2_wait / h2_interval)
        if h2_attempts < 1 then
            set h2_attempts to 1
        end
        if h2_attempts > MAX_LOCK_ATTEMPTS then
            set h2_attempts to MAX_LOCK_ATTEMPTS
            set h2_interval to h2_wait / h2_attempts
        end
        set h2_result to CsvInspector.acquire_lock(h2_path, h2_pid, h2_session, h2_root)
        set h2_tries to 1
        while h2_result.acquired is no and h2_tries < h2_attempts
            if starts_with(to_text(h2_result.message), "cannot ") then
                give back h2_result
            end
            time.sleep(h2_interval)
            set h2_result to CsvInspector.acquire_lock(h2_path, h2_pid, h2_session, h2_root)
            set h2_tries to h2_tries + 1
        end
        if h2_result.acquired is no and h2_result.ok is no then
            set h2_result.message to h2_result.message + " (waited " + to_text(h2_wait) + "s)"
        end
        give back h2_result
    end

    to release_lock(h2_path, h2_pid)
        if not is_text(h2_path) then
            give back {ok: no, message: "no lock path given"}
        end
        if trim(h2_path) is "" then
            give back {ok: no, message: "no lock path given"}
        end
        set h2_stat to CsvInspector.lstat_optional(h2_path)
        if h2_stat is nothing then
            give back {ok: yes, message: ""}
        end
        if h2_stat.is_symlink is yes or h2_stat.kind is "symlink" then
            give back {ok: no, message: "refusing to remove symbolic link lock " + CsvInspector.escape_for_terminal(h2_path)}
        end
        if h2_stat.kind is not "file" then
            give back {ok: no, message: "refusing to remove non-regular lock " + CsvInspector.escape_for_terminal(h2_path)}
        end
        set h2_current to CsvInspector.read_lock(h2_path)
        if h2_current.ok is yes then
            set h2_owner_pid to CsvInspector.valid_pid_number(h2_current.owner.pid)
            if h2_owner_pid is not CsvInspector.valid_pid_number(h2_pid) then
                give back {ok: no, message: "lock is owned by pid " + to_text(h2_owner_pid)}
            end
        end
        set h2_detached to CsvInspector.detach_lock_path(h2_path, "release")
        if h2_detached.ok is no then
            give back {ok: no, message: "cannot remove lock " + CsvInspector.escape_for_terminal(h2_path) + ": " + CsvInspector.escape_for_terminal(h2_detached.message)}
        end
        if h2_current.ok is yes and CsvInspector.valid_lock_owner(h2_current.owner) is yes then
            set h2_detached_owner to CsvInspector.read_lock(h2_detached.path)
            if h2_detached_owner.ok is no or CsvInspector.same_lock_owner(h2_detached_owner.owner, h2_current.owner) is no then
                CsvInspector.restore_detached_lock(h2_detached.path, h2_path)
                give back {ok: no, message: "lock changed during release"}
            end
        end
        CsvInspector.remove_file_quiet(h2_detached.path)
        give back {ok: yes, message: ""}
    end

    to release_lock_session(h2_path, h2_pid, h2_session)
        if not is_text(h2_path) then
            give back {ok: no, message: "no lock path given"}
        end
        if trim(h2_path) is "" then
            give back {ok: no, message: "no lock path given"}
        end
        set h2_stat to CsvInspector.lstat_optional(h2_path)
        if h2_stat is nothing then
            give back {ok: yes, message: ""}
        end
        if h2_stat.is_symlink is yes or h2_stat.kind is "symlink" then
            give back {ok: no, message: "refusing to remove symbolic link lock " + CsvInspector.escape_for_terminal(h2_path)}
        end
        if h2_stat.kind is not "file" then
            give back {ok: no, message: "refusing to remove non-regular lock " + CsvInspector.escape_for_terminal(h2_path)}
        end
        set h2_current to CsvInspector.read_lock(h2_path)
        if h2_current.ok is no then
            give back {ok: no, message: "cannot verify lock before release: " + CsvInspector.escape_for_terminal(h2_current.message)}
        end
        if CsvInspector.valid_lock_owner(h2_current.owner) is no then
            give back {ok: no, message: "cannot verify lock owner before release"}
        end
        set h2_owner_pid to CsvInspector.valid_pid_number(h2_current.owner.pid)
        if h2_owner_pid is not CsvInspector.valid_pid_number(h2_pid) then
            give back {ok: no, message: "lock is owned by pid " + to_text(h2_owner_pid)}
        end
        if h2_session is not nothing then
            set h2_wanted_session to trim(to_text(h2_session))
            if h2_wanted_session is not "" then
                set h2_owner_session to trim(to_text(h2_current.owner.session))
                if h2_owner_session is not h2_wanted_session then
                    give back {ok: no, message: "lock is owned by another session"}
                end
            end
        end
        set h2_detached to CsvInspector.detach_lock_path(h2_path, "release")
        if h2_detached.ok is no then
            give back {ok: no, message: "cannot remove lock " + CsvInspector.escape_for_terminal(h2_path) + ": " + CsvInspector.escape_for_terminal(h2_detached.message)}
        end
        set h2_detached_owner to CsvInspector.read_lock(h2_detached.path)
        if h2_detached_owner.ok is no or CsvInspector.same_lock_owner(h2_detached_owner.owner, h2_current.owner) is no then
            CsvInspector.restore_detached_lock(h2_detached.path, h2_path)
            give back {ok: no, message: "lock changed during release"}
        end
        CsvInspector.remove_file_quiet(h2_detached.path)
        give back {ok: yes, message: ""}
    end

    to count_rows_from_raw(ck_raw, ck_has_header, ck_skip_blank)
        if not is_list(ck_raw) then
            give back 0
        end
        set ck_effective to []
        for each ck_row in ck_raw
            if ck_skip_blank is yes and CsvInspector.is_blank_row(ck_row) is yes then
                set ck_effective to ck_effective
            else
                append("ck_effective", ck_row)
            end
        end
        set ck_count to length(ck_effective)
        if ck_has_header is yes and ck_count > 0 then
            set ck_count to ck_count - 1
        end
        give back ck_count
    end

    to plain_count_options(po_options)
        if po_options.count_only is no then
            give back no
        end
        if po_options.errors_only is yes then
            give back no
        end
        if po_options.strict is yes then
            give back no
        end
        if po_options.snapshot_save is not nothing then
            give back no
        end
        if po_options.filters is not nothing then
            if length(po_options.filters) > 0 then
                give back no
            end
        end
        if po_options.sort_column is not nothing or po_options.unique_column is not nothing then
            give back no
        end
        if po_options.limit is not nothing or po_options.columns is not nothing then
            give back no
        end
        if po_options.offset is not nothing then
            if CsvInspector.to_number_or(po_options.offset, 0) > 0 then
                give back no
            end
        end
        give back yes
    end

    // ---- command runner ----------------------------------------------------
    to run_cli(h2_arguments)
        set h2_result to nothing
        try
            set h2_result to CsvInspector.run_cli_inner(h2_arguments)
        catch error of Error h2_problem
            set h2_failure to "unexpected failure: " + CsvInspector.escape_for_terminal(to_text(h2_problem.message))
            console.error("Error: " + h2_failure)
            set h2_result to {ok: no, message: h2_failure, output: ""}
        end
        if is_record(h2_result) is no then
            set h2_result to {ok: no, message: "unexpected failure", output: ""}
        end
        if h2_result.exit_code is nothing then
            if h2_result.ok is yes then
                set h2_result.exit_code to 0
            else
                set h2_result.exit_code to 1
            end
        end
        give back h2_result
    end

    to run_cli_inner(h2_arguments)
        set h2_parsed to CsvInspector.parse_arguments(h2_arguments)
        if h2_parsed.error is "help" then
            set h2_help_text to CsvInspector.usage()
            say h2_help_text
            give back {ok: yes, message: "", output: h2_help_text}
        end
        if h2_parsed.error is "version" then
            set h2_version_text to CsvInspector.version_text()
            say h2_version_text
            give back {ok: yes, message: "", output: h2_version_text}
        end
        if h2_parsed.error is not nothing then
            console.error("Error: " + CsvInspector.escape_for_terminal(h2_parsed.error))
            console.error(CsvInspector.usage())
            give back {ok: no, message: to_text(h2_parsed.error), output: ""}
        end
        set h2_options to h2_parsed.options
        set h2_table to nothing
        set h2_errors to []
        set h2_message to ""
        set h2_input_path to nothing
        if h2_options.snapshot_load is not nothing then
            set h2_input_path to h2_options.snapshot_load
            if h2_options.recover is no then
                set h2_loaded to CsvInspector.read_snapshot_file(h2_options.snapshot_load)
            else
                set h2_loaded to CsvInspector.load_or_recover_snapshot(h2_options.snapshot_load)
            end
            if h2_loaded.ok is no then
                console.error("Error: " + CsvInspector.escape_for_terminal(h2_loaded.message))
                give back {ok: no, message: h2_loaded.message, output: ""}
            end
            if h2_loaded.recovered is yes then
                console.error("Warning: recovered snapshot after error: " + CsvInspector.escape_for_terminal(h2_loaded.message))
            end
            set h2_table to h2_loaded.table
            set h2_loaded_delimiter to h2_loaded.payload.delimiter
            if h2_loaded_delimiter is nothing then
                set h2_loaded_delimiter to ","
            end
            set h2_loaded_header to h2_loaded.payload.has_header
            if h2_loaded_header is nothing then
                set h2_loaded_header to yes
            end
            set h2_meta to {source: to_text(h2_options.snapshot_load), delimiter: h2_loaded_delimiter, has_header: h2_loaded_header, saved_options: {}}
        else
            if h2_parsed.path is nothing then
                console.error("Error: No CSV file given.")
                give back {ok: no, message: "No CSV file given.", output: ""}
            end
            set h2_input_path to h2_parsed.path
            set h2_text_read to CsvInspector.read_text_bounded(h2_parsed.path, MAX_INPUT_BYTES)
            if h2_text_read.ok is no then
                set h2_read_message to "cannot read " + to_text(h2_parsed.path) + ": " + to_text(h2_text_read.message)
                console.error("Error: " + CsvInspector.escape_for_terminal(h2_read_message))
                give back {ok: no, message: CsvInspector.escape_for_terminal(h2_read_message), output: ""}
            end
            set h2_text to h2_text_read.text
            if CsvInspector.plain_count_options(h2_options) is yes then
                set ci_count_body to CsvInspector.strip_bom(h2_text)
                set ci_count_delimiter to CsvInspector.resolve_delimiter(h2_options.delimiter)
                if ci_count_delimiter is "auto" then
                    set ci_count_delimiter to CsvInspector.detect_delimiter(ci_count_body)
                end
                set ci_count_raw to []
                set ci_count_limit to nothing
                try
                    set ci_count_checked to CsvInspector.parse_raw_checked(ci_count_body, ci_count_delimiter)
                    set ci_count_raw to ci_count_checked.records
                    set ci_count_limit to ci_count_checked.limit
                catch error
                    set ci_count_raw to []
                end
                if ci_count_limit is not nothing then
                    console.error("Error: " + CsvInspector.escape_for_terminal(ci_count_limit))
                    give back {ok: no, message: ci_count_limit, output: ""}
                end
                set ci_count_text to to_text(CsvInspector.count_rows_from_raw(ci_count_raw, h2_options.has_header, yes))
                say ci_count_text
                give back {ok: yes, message: "", output: ci_count_text}
            end
            set h2_parsed_table to CsvInspector.parse_with_options(h2_text, h2_options)
            if h2_parsed_table.ok is no then
                for each h2_error in h2_parsed_table.errors
                    console.error("Error: row " + CsvInspector.escape_for_terminal(h2_error.row) + ": " + CsvInspector.escape_for_terminal(h2_error.message))
                end
                give back {ok: no, message: h2_parsed_table.message, output: ""}
            end
            set h2_table to h2_parsed_table
            set h2_errors to h2_parsed_table.errors
            set h2_meta to {source: h2_parsed.path, delimiter: h2_parsed_table.delimiter, has_header: h2_options.has_header, saved_options: {}}
        end
        set h2_meta.saved_options to CsvInspector.snapshot_options(h2_options)
        set h2_meta.backup to CsvInspector.backup_wanted(h2_options)
        if h2_options.snapshot_save is not nothing then
            set h2_save_backup to h2_options.snapshot_save + ".bak"
            if h2_input_path is not nothing then
                if CsvInspector.paths_alias(h2_save_backup, h2_input_path) then
                    set h2_backup_alias_message to "--save backup must not overwrite the input file."
                    console.error("Error: " + h2_backup_alias_message)
                    give back {ok: no, message: h2_backup_alias_message, output: ""}
                end
            end
            set h2_lock_path to h2_options.lock_path
            if h2_lock_path is nothing then
                set h2_lock_path to CsvInspector.default_lock_path(h2_options.snapshot_save)
            end
            if h2_options.use_lock is yes then
                set h2_alias to CsvInspector.paths_alias(h2_lock_path, h2_options.snapshot_save)
                if CsvInspector.paths_alias(h2_lock_path, h2_options.snapshot_save + ".bak") then
                    set h2_alias to yes
                end
                if h2_input_path is not nothing then
                    if CsvInspector.paths_alias(h2_lock_path, h2_input_path) then
                        set h2_alias to yes
                    end
                end
                if h2_alias is yes then
                    set h2_alias_message to "--lock must not match the snapshot, backup, or input path."
                    console.error("Error: " + h2_alias_message)
                    give back {ok: no, message: h2_alias_message, output: ""}
                end
            end
            set h2_pid to CsvInspector.current_pid()
            set h2_session to CsvInspector.new_session(h2_pid)
            if h2_options.use_lock is yes then
                set h2_acquired to CsvInspector.acquire_lock_wait(h2_lock_path, h2_pid, h2_session, "/proc", h2_options.lock_timeout, h2_options.lock_poll)
                if h2_acquired.acquired is no then
                    console.error("Error: " + CsvInspector.escape_for_terminal(h2_acquired.message))
                    give back {ok: no, message: h2_acquired.message, output: ""}
                end
            end
            set h2_saved to {ok: no, message: "cannot write snapshot"}
            try
                set h2_saved to CsvInspector.save_snapshot(h2_options.snapshot_save, h2_table, h2_meta)
            catch error of Error h2_save_problem
                set h2_saved to {ok: no, message: "cannot write snapshot " + CsvInspector.escape_for_terminal(h2_options.snapshot_save) + ": " + CsvInspector.escape_for_terminal(h2_save_problem.message)}
            end
            if h2_options.use_lock is yes then
                set h2_released to CsvInspector.release_lock_session(h2_lock_path, h2_pid, h2_session)
                if h2_released.ok is no then
                    console.error("Warning: " + CsvInspector.escape_for_terminal(h2_released.message))
                end
            end
            if h2_saved.ok is no then
                console.error("Error: " + CsvInspector.escape_for_terminal(h2_saved.message))
                give back {ok: no, message: h2_saved.message, output: ""}
            end
        end
        if h2_options.errors_only is yes then
            set h2_error_text to CsvInspector.render_errors(h2_errors)
            say h2_error_text
            give back {ok: yes, message: h2_message, output: h2_error_text}
        end
        set h2_final to CsvInspector.transform_table(h2_table, h2_options)
        if h2_final is nothing or not is_record(h2_final) then
            give back {ok: no, message: "transform failed", output: ""}
        end
        if h2_final.ok is no then
            set h2_transform_message to CsvInspector.escape_for_terminal(to_text(h2_final.message))
            console.error("Error: " + h2_transform_message)
            give back {ok: no, message: h2_transform_message, output: ""}
        end
        set h2_rendered to CsvInspector.render_output(h2_final, h2_options)
        if starts_with(h2_rendered, "Error: render exceeds") then
            console.error(h2_rendered)
            give back {ok: no, message: h2_rendered, output: ""}
        end
        say h2_rendered
        give back {ok: yes, message: h2_message, output: h2_rendered}
    end

    to main(f43_arguments)
        set f43_result to CsvInspector.run_cli(f43_arguments)
        give back f43_result
    end

    export all
end
