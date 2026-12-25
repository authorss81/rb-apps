
module MarkdownEditor

    constant MAX_EDITOR_BYTES to 16777216
    constant MAX_EDITOR_LINES to 100000

    to safe_slice(f0_value, f0_start, f0_count)
        import MarkdownParser
        import MarkdownHtml
        if is_text(f0_value) is no then
            give back ""
        end
        if is_number(f0_start) is no or is_number(f0_count) is no then
            give back ""
        end
        if f0_start is not f0_start or f0_count is not f0_count then
            give back ""
        end
        set f0_total to length(f0_value)
        set f0_safe_start to 0
        if f0_start > f0_total then
            set f0_safe_start to f0_total
        else if f0_start > 0 then
            set f0_safe_start to floor(f0_start)
        end
        set f0_safe_count to f0_total
        if f0_count > f0_total then
            set f0_safe_count to f0_total
        else if f0_count > 0 then
            set f0_safe_count to floor(f0_count)
        else
            set f0_safe_count to 0
        end
        if f0_safe_start + f0_safe_count > f0_total then
            set f0_safe_count to f0_total - f0_safe_start
        end
        give back text.slice(f0_value, f0_safe_start, f0_safe_count)
    end

    to smaller(f1_left, f1_right)
        import MarkdownParser
        import MarkdownHtml
        if f1_left < f1_right then
            give back f1_left
        end
        give back f1_right
    end

    to lines_from_text(f2a_value)
        import MarkdownParser
        import MarkdownHtml
        set f2a_normalized to MarkdownParser.normalize(f2a_value)
        if f2a_normalized is "" then
            give back [""]
        end
        if text.count(f2a_normalized, "\n") + 1 > MAX_EDITOR_LINES then
            give back [""]
        end
        set f2a_lines to text.split(f2a_normalized, "\n")
        if length(f2a_lines) > 1 and f2a_lines[length(f2a_lines) - 1] is "" then
            set f2a_trimmed to []
            set f2a_i to 0
            while f2a_i < length(f2a_lines) - 1
                set f2a_trimmed to push(f2a_trimmed, f2a_lines[f2a_i])
                set f2a_i to f2a_i + 1
            end
            give back f2a_trimmed
        end
        give back f2a_lines
    end

    to text_ends_with_newline(tn_value)
        import MarkdownParser
        import MarkdownHtml
        if is_text(tn_value) is no then
            give back no
        end
        set tn_normalized to MarkdownParser.normalize(tn_value)
        if tn_normalized is "" then
            give back no
        end
        give back ends_with(tn_normalized, "\n")
    end

    to disk_baseline_db(fdb_path)
        import MarkdownStore
        if is_text(fdb_path) is no then
            give back {kind: "none", hash: ""}
        end
        if trim(fdb_path) is "" then
            give back {kind: "none", hash: ""}
        end
        if MarkdownStore.path_text_invalid(fdb_path) is yes then
            give back {kind: "unreadable", hash: ""}
        end
        if MarkdownStore.path_is_special(fdb_path) is yes then
            give back {kind: "unreadable", hash: ""}
        end
        set fdb_exists to no
        try
            set fdb_exists to files.exists(fdb_path)
        catch error
            give back {kind: "unreadable", hash: ""}
        end
        if fdb_exists is no then
            give back {kind: "missing", hash: ""}
        end
        set fdb_meta to MarkdownStore.lstat_safe(fdb_path)
        if is_record(fdb_meta) is no then
            give back {kind: "unreadable", hash: ""}
        end
        if fdb_meta.is_symlink is yes then
            give back {kind: "unreadable", hash: ""}
        end
        if is_text(fdb_meta.kind) is yes and fdb_meta.kind is not "file" then
            give back {kind: "unreadable", hash: ""}
        end
        if is_number(fdb_meta.size) is yes then
            if MarkdownStore.whole_number_or_nothing(fdb_meta.size) is nothing then
                give back {kind: "unreadable", hash: ""}
            end
            if fdb_meta.size < 0 or fdb_meta.size > MAX_EDITOR_BYTES then
                give back {kind: "unreadable", hash: ""}
            end
        end
        // Read through the anchored bounded loader so a racing file grow or
        // symlink swap cannot force an unbounded allocation after lstat.
        set fdb_loaded to MarkdownStore.read_bounded(fdb_path, MAX_EDITOR_BYTES)
        if fdb_loaded.ok is no then
            if fdb_loaded.code is "missing" then
                give back {kind: "missing", hash: ""}
            end
            give back {kind: "unreadable", hash: ""}
        end
        set fdb_text to fdb_loaded.text
        try
            set fdb_encoded to bytes.from_text(fdb_text)
            if bytes.text(fdb_encoded) is not fdb_text then
                give back {kind: "unreadable", hash: ""}
            end
            if length(fdb_encoded) > MAX_EDITOR_BYTES then
                give back {kind: "unreadable", hash: ""}
            end
            if text.index_of(fdb_text, bytes.text([0])) is not nothing then
                give back {kind: "unreadable", hash: ""}
            end
            give back {kind: "file", hash: "sha256:" + hash.sha256(fdb_encoded)}
        catch error
            give back {kind: "unreadable", hash: ""}
        end
    end

    to editor_error_state(es_state, es_message, es_code)
        import MarkdownParser
        import MarkdownHtml
        set es_state.ok to no
        set es_state.error_code to es_code
        set es_state.message to es_message
        give back es_state
    end

    to editor_notice_state(es_state, es_message, es_code)
        import MarkdownParser
        import MarkdownHtml
        set es_state.ok to yes
        set es_state.error_code to es_code
        set es_state.message to es_message
        give back es_state
    end

    to editor_success_state(es_state, es_message)
        import MarkdownParser
        import MarkdownHtml
        set es_state.ok to yes
        set es_state.error_code to ""
        set es_state.message to es_message
        give back es_state
    end

    to editor_state_problem(ep_state)
        import MarkdownParser
        import MarkdownHtml
        import MarkdownStore
        if is_record(ep_state) is no then
            give back "invalid editor state"
        end
        if type_of(ep_state.lines) is not "list" then
            give back "invalid editor state"
        end
        if ep_state.ok is not yes then
            if is_text(ep_state.message) is yes and trim(ep_state.message) is not "" then
                give back ep_state.message
            end
            give back "editor state is not valid"
        end
        set ep_total to 0
        for each ep_line in ep_state.lines
            if is_text(ep_line) is no then
                give back "editor state contains a non-text line"
            end
            if MarkdownStore.text_is_utf8(ep_line) is no then
                give back "content is not valid UTF-8 text"
            end
            if MarkdownStore.text_has_nul(ep_line) is yes then
                give back "content contains NUL bytes"
            end
            if text.index_of(ep_line, "\n") is not nothing or text.index_of(ep_line, "\r") is not nothing then
                give back "editor line contains a line break"
            end
            set ep_total to ep_total + length(bytes.from_text(ep_line))
        end
        if length(ep_state.lines) > 1 then
            set ep_total to ep_total + length(ep_state.lines) - 1
        end
        if ep_state.ends_with_newline is yes then
            set ep_total to ep_total + 1
        end
        if ep_total > MAX_EDITOR_BYTES then
            give back "document is too large"
        end
        if length(ep_state.lines) > MAX_EDITOR_LINES then
            give back "document has too many lines"
        end
        give back ""
    end

    to new_editor(f2_value, f2_path)
        import MarkdownParser
        import MarkdownHtml
        import MarkdownStore
        set f2_code to ""
        set f2_message to ""
        set f2_input to f2_value
        if is_text(f2_value) is yes then
            if MarkdownStore.text_is_utf8(f2_value) is no then
                set f2_code to "invalid_utf8"
                set f2_message to "content is not valid UTF-8 text"
            else if MarkdownStore.text_has_nul(f2_value) is yes then
                set f2_code to "nul"
                set f2_message to "content contains NUL bytes"
            else if length(bytes.from_text(f2_value)) > MAX_EDITOR_BYTES then
                set f2_code to "too_large"
                set f2_message to "Document is too large"
            end
        else
            set f2_input to ""
        end
        if f2_code is "" then
            if text.count(MarkdownParser.normalize(f2_input), "\n") + 1 > MAX_EDITOR_LINES then
                set f2_code to "too_many_lines"
                set f2_message to "Document has too many lines"
            end
        end
        set f2_baseline to MarkdownEditor.disk_baseline_db(f2_path)
        if f2_code is not "" then
            give back {lines: [""], cursor_line: 0, cursor_col: 0, path: f2_path, dirty: no, message: f2_message, ok: no, error_code: f2_code, baseline_kind: f2_baseline.kind, baseline_hash: f2_baseline.hash, ends_with_newline: no}
        end
        set f2_lines to MarkdownEditor.lines_from_text(f2_input)
        give back {lines: f2_lines, cursor_line: 0, cursor_col: 0, path: f2_path, dirty: no, message: "", ok: yes, error_code: "", baseline_kind: f2_baseline.kind, baseline_hash: f2_baseline.hash, ends_with_newline: MarkdownEditor.text_ends_with_newline(f2_input)}
    end

    to safe_text(st_value)
        import MarkdownParser
        import MarkdownHtml
        if is_text(st_value) is yes then
            give back st_value
        end
        if st_value is nothing then
            give back ""
        end
        try
            give back to_text(st_value)
        catch error
            give back ""
        end
    end

    to candidate_bytes(cb_lines, cb_ends_with_newline)
        import MarkdownParser
        import MarkdownHtml
        if type_of(cb_lines) is not "list" then
            give back 0
        end
        set cb_total to 0
        for each cb_line in cb_lines
            set cb_total to cb_total + length(bytes.from_text(MarkdownEditor.safe_text(cb_line)))
        end
        if length(cb_lines) > 1 then
            set cb_total to cb_total + length(cb_lines) - 1
        end
        if cb_ends_with_newline is yes then
            set cb_total to cb_total + 1
        end
        give back cb_total
    end

    to editor_bytes(eb_state)
        import MarkdownParser
        import MarkdownHtml
        if is_record(eb_state) is no then
            give back 0
        end
        give back MarkdownEditor.candidate_bytes(eb_state.lines, eb_state.ends_with_newline)
    end

    to text_of(f3_state)
        import MarkdownParser
        import MarkdownHtml
        if is_record(f3_state) is no then
            give back ""
        end
        if type_of(f3_state.lines) is not "list" then
            give back ""
        end
        set f3_output to ""
        set f3_index to 0
        while f3_index < length(f3_state.lines)
            if f3_index > 0 then
                set f3_output to f3_output + "\n"
            end
            set f3_line to f3_state.lines[f3_index]
            set f3_output to f3_output + MarkdownEditor.safe_text(f3_line)
            set f3_index to f3_index + 1
        end
        if f3_state.ends_with_newline is yes then
            set f3_output to f3_output + "\n"
        end
        give back f3_output
    end

    to line_count(f4_state)
        import MarkdownParser
        import MarkdownHtml
        if is_record(f4_state) is no then
            give back 0
        end
        if type_of(f4_state.lines) is not "list" then
            give back 0
        end
        give back length(f4_state.lines)
    end

    to current_line(f5_state)
        import MarkdownParser
        import MarkdownHtml
        if is_record(f5_state) is no then
            give back ""
        end
        if type_of(f5_state.lines) is not "list" then
            give back ""
        end
        if length(f5_state.lines) is 0 then
            give back ""
        end
        if is_number(f5_state.cursor_line) is no or f5_state.cursor_line is not f5_state.cursor_line then
            give back ""
        end
        set f5_index to floor(f5_state.cursor_line)
        if f5_index < 0 or f5_index >= length(f5_state.lines) then
            give back ""
        end
        give back f5_state.lines[f5_index]
    end

    to character_count(f6_state)
        import MarkdownParser
        import MarkdownHtml
        if is_record(f6_state) is no then
            give back 0
        end
        if type_of(f6_state.lines) is not "list" then
            give back 0
        end
        set f6_total to 0
        for each f6_line in f6_state.lines
            set f6_total to f6_total + length(MarkdownEditor.safe_text(f6_line))
        end
        give back f6_total
    end

    to is_not_empty(f7_value)
        import MarkdownParser
        import MarkdownHtml
        if is_text(f7_value) is no then
            give back no
        end
        give back f7_value is not ""
    end

    to words_in(f8_value)
        import MarkdownParser
        import MarkdownHtml
        if is_text(f8_value) is no then
            give back []
        end
        set f8_normalized to text.replace(f8_value, "\t", " ")
        give back filter(text.split(f8_normalized, " "), is_not_empty)
    end

    to word_count(f9_state)
        import MarkdownParser
        import MarkdownHtml
        if is_record(f9_state) is no then
            give back 0
        end
        if type_of(f9_state.lines) is not "list" then
            give back 0
        end
        set f9_total to 0
        for each f9_line in f9_state.lines
            set f9_total to f9_total + length(MarkdownEditor.words_in(f9_line))
        end
        give back f9_total
    end

    to single_line(sl_value)
        if is_text(sl_value) is no then
            give back MarkdownEditor.safe_text(sl_value)
        end
        set sl_text to text.replace(sl_value, "\r\n", " ")
        set sl_text to text.replace(sl_text, "\r", " ")
        set sl_text to text.replace(sl_text, "\n", " ")
        give back sl_text
    end

    to replace_line(f10_lines, f10_index, f10_value)
        import MarkdownParser
        import MarkdownHtml
        if type_of(f10_lines) is not "list" then
            give back []
        end
        set f10_clean to MarkdownEditor.single_line(f10_value)
        set f10_output to []
        set f10_i to 0
        while f10_i < length(f10_lines)
            if f10_i is f10_index then
                set f10_output to push(f10_output, f10_clean)
            else
                set f10_output to push(f10_output, f10_lines[f10_i])
            end
            set f10_i to f10_i + 1
        end
        give back f10_output
    end

    to remove_line(f11_lines, f11_index)
        import MarkdownParser
        import MarkdownHtml
        if type_of(f11_lines) is not "list" then
            give back []
        end
        set f11_output to []
        set f11_i to 0
        while f11_i < length(f11_lines)
            if f11_i is not f11_index then
                set f11_output to push(f11_output, f11_lines[f11_i])
            end
            set f11_i to f11_i + 1
        end
        give back f11_output
    end

    to clamp_column(f12_state)
        import MarkdownParser
        import MarkdownHtml
        if is_record(f12_state) is no then
            give back MarkdownEditor.new_editor("", nothing)
        end
        if type_of(f12_state.lines) is not "list" or length(f12_state.lines) is 0 then
            set f12_state.lines to [""]
        end
        set f12_clean_lines to []
        for each f12_line in f12_state.lines
            set f12_clean_lines to push(f12_clean_lines, MarkdownEditor.safe_text(f12_line))
        end
        set f12_state.lines to f12_clean_lines
        set f12_last_line to length(f12_state.lines) - 1
        if is_number(f12_state.cursor_line) is no or f12_state.cursor_line is not f12_state.cursor_line then
            set f12_state.cursor_line to 0
        else
            set f12_state.cursor_line to floor(f12_state.cursor_line)
        end
        if f12_state.cursor_line < 0 then
            set f12_state.cursor_line to 0
        end
        if f12_state.cursor_line > f12_last_line then
            set f12_state.cursor_line to f12_last_line
        end
        set f12_length_of_line to length(f12_state.lines[f12_state.cursor_line])
        if is_number(f12_state.cursor_col) is no or f12_state.cursor_col is not f12_state.cursor_col then
            set f12_state.cursor_col to 0
        else
            set f12_state.cursor_col to floor(f12_state.cursor_col)
        end
        if f12_state.cursor_col > f12_length_of_line then
            set f12_state.cursor_col to f12_length_of_line
        end
        if f12_state.cursor_col < 0 then
            set f12_state.cursor_col to 0
        end
        give back f12_state
    end

    to goto_position(f13_state, f13_line_number, f13_column_number)
        import MarkdownParser
        import MarkdownHtml
        if is_record(f13_state) is no then
            set f13_state to MarkdownEditor.new_editor("", nothing)
        end
        if type_of(f13_state.lines) is not "list" or length(f13_state.lines) is 0 then
            set f13_state.lines to [""]
        end
        set f13_state to MarkdownEditor.clamp_column(f13_state)
        set f13_line_value to f13_line_number
        if is_number(f13_line_value) is no or f13_line_value is not f13_line_value then
            set f13_line_value to 1
        end
        if f13_line_value > 9007199254740991 then
            set f13_line_value to 9007199254740991
        end
        if f13_line_value < -9007199254740991 then
            set f13_line_value to -9007199254740991
        end
        set f13_target_line to floor(f13_line_value) - 1
        if f13_target_line < 0 then
            set f13_target_line to 0
        end
        if f13_target_line >= length(f13_state.lines) then
            set f13_target_line to length(f13_state.lines) - 1
        end
        set f13_column_value to f13_column_number
        if is_number(f13_column_value) is no or f13_column_value is not f13_column_value then
            set f13_column_value to 1
        end
        if f13_column_value > 9007199254740991 then
            set f13_column_value to 9007199254740991
        end
        if f13_column_value < -9007199254740991 then
            set f13_column_value to -9007199254740991
        end
        set f13_target_col to floor(f13_column_value) - 1
        if f13_target_col < 0 then
            set f13_target_col to 0
        end
        if f13_target_col > length(f13_state.lines[f13_target_line]) then
            set f13_target_col to length(f13_state.lines[f13_target_line])
        end
        set f13_state.cursor_line to f13_target_line
        set f13_state.cursor_col to f13_target_col
        give back f13_state
    end

    to goto_line(f14_state, f14_line_number)
        import MarkdownParser
        import MarkdownHtml
        if is_record(f14_state) is no then
            set f14_state to MarkdownEditor.new_editor("", nothing)
        end
        set f14_col to 0
        if is_number(f14_state.cursor_col) is yes and f14_state.cursor_col is f14_state.cursor_col then
            set f14_col to floor(f14_state.cursor_col)
        end
        if f14_col < 0 then
            set f14_col to 0
        end
        if f14_col > 9007199254740991 then
            set f14_col to 9007199254740991
        end
        give back MarkdownEditor.goto_position(f14_state, f14_line_number, f14_col + 1)
    end

    to move_left(f15_state)
        import MarkdownParser
        import MarkdownHtml
        set f15_state to MarkdownEditor.clamp_column(f15_state)
        if f15_state.cursor_col > 0 then
            set f15_state.cursor_col to f15_state.cursor_col - 1
        else if f15_state.cursor_line > 0 then
            set f15_state.cursor_line to f15_state.cursor_line - 1
            set f15_state.cursor_col to length(f15_state.lines[f15_state.cursor_line])
        end
        give back f15_state
    end

    to move_right(f16_state)
        import MarkdownParser
        import MarkdownHtml
        set f16_state to MarkdownEditor.clamp_column(f16_state)
        if f16_state.cursor_col < length(f16_state.lines[f16_state.cursor_line]) then
            set f16_state.cursor_col to f16_state.cursor_col + 1
        else if f16_state.cursor_line < length(f16_state.lines) - 1 then
            set f16_state.cursor_line to f16_state.cursor_line + 1
            set f16_state.cursor_col to 0
        end
        give back f16_state
    end

    to move_up(f17_state)
        import MarkdownParser
        import MarkdownHtml
        set f17_state to MarkdownEditor.clamp_column(f17_state)
        if f17_state.cursor_line > 0 then
            set f17_state.cursor_line to f17_state.cursor_line - 1
        end
        give back MarkdownEditor.clamp_column(f17_state)
    end

    to move_down(f18_state)
        import MarkdownParser
        import MarkdownHtml
        set f18_state to MarkdownEditor.clamp_column(f18_state)
        if f18_state.cursor_line < length(f18_state.lines) - 1 then
            set f18_state.cursor_line to f18_state.cursor_line + 1
            give back MarkdownEditor.clamp_column(f18_state)
        end
        give back f18_state
    end

    to move_line_start(f19_state)
        import MarkdownParser
        import MarkdownHtml
        set f19_state to MarkdownEditor.clamp_column(f19_state)
        set f19_state.cursor_col to 0
        give back f19_state
    end

    to move_line_end(f20_state)
        import MarkdownParser
        import MarkdownHtml
        set f20_state to MarkdownEditor.clamp_column(f20_state)
        set f20_state.cursor_col to length(f20_state.lines[f20_state.cursor_line])
        give back f20_state
    end

    to insert_text(f21_state, f21_value)
        import MarkdownParser
        import MarkdownHtml
        set f21_state to MarkdownEditor.clamp_column(f21_state)
        if is_text(f21_value) is no then
            set f21_value to MarkdownEditor.safe_text(f21_value)
        end
        if f21_value is "" then
            give back f21_state
        end
        set f21_value to MarkdownParser.normalize(f21_value)
        if f21_value is "" then
            give back f21_state
        end
        set f21_existing_lines to 0
        if type_of(f21_state.lines) is "list" then
            set f21_existing_lines to length(f21_state.lines)
        end
        if f21_existing_lines + text.count(f21_value, "\n") > MAX_EDITOR_LINES then
            set f21_state to MarkdownEditor.editor_error_state(f21_state, "Document has too many lines", "too_many_lines")
            give back f21_state
        end
        set f21_current to f21_state.lines[f21_state.cursor_line]
        set f21_before to MarkdownEditor.safe_slice(f21_current, 0, f21_state.cursor_col)
        set f21_after to MarkdownEditor.safe_slice(f21_current, f21_state.cursor_col, length(f21_current) - f21_state.cursor_col)
        set f21_parts to text.split(f21_value, "\n")
        set f21_output to []
        set f21_i to 0
        while f21_i < f21_state.cursor_line
            set f21_output to push(f21_output, f21_state.lines[f21_i])
            set f21_i to f21_i + 1
        end
        if length(f21_parts) is 1 then
            set f21_output to push(f21_output, f21_before + f21_parts[0] + f21_after)
        else
            set f21_output to push(f21_output, f21_before + f21_parts[0])
            set f21_part_index to 1
            while f21_part_index < length(f21_parts) - 1
                set f21_output to push(f21_output, f21_parts[f21_part_index])
                set f21_part_index to f21_part_index + 1
            end
            set f21_last_part to f21_parts[length(f21_parts) - 1]
            set f21_output to push(f21_output, f21_last_part + f21_after)
        end
        set f21_i to f21_state.cursor_line + 1
        while f21_i < length(f21_state.lines)
            set f21_output to push(f21_output, f21_state.lines[f21_i])
            set f21_i to f21_i + 1
        end
        if MarkdownEditor.candidate_bytes(f21_output, f21_state.ends_with_newline) > MAX_EDITOR_BYTES then
            set f21_state to MarkdownEditor.editor_error_state(f21_state, "Document is too large", "too_large")
            give back f21_state
        end
        set f21_state.lines to f21_output
        set f21_state.cursor_line to f21_state.cursor_line + length(f21_parts) - 1
        if length(f21_parts) is 1 then
            set f21_state.cursor_col to length(f21_before) + length(f21_parts[0])
        else
            set f21_last_part to f21_parts[length(f21_parts) - 1]
            set f21_state.cursor_col to length(f21_last_part)
        end
        set f21_state.dirty to yes
        set f21_state to MarkdownEditor.editor_success_state(f21_state, "Inserted text")
        give back f21_state
    end

    to insert_newline(f22_state)
        import MarkdownParser
        import MarkdownHtml
        give back MarkdownEditor.insert_text(f22_state, "\n")
    end

    to backspace(f23_state)
        import MarkdownParser
        import MarkdownHtml
        set f23_state to MarkdownEditor.clamp_column(f23_state)
        if f23_state.cursor_col > 0 then
            set f23_current to f23_state.lines[f23_state.cursor_line]
            set f23_before to MarkdownEditor.safe_slice(f23_current, 0, f23_state.cursor_col - 1)
            set f23_after to MarkdownEditor.safe_slice(f23_current, f23_state.cursor_col, length(f23_current) - f23_state.cursor_col)
            set f23_state.lines to MarkdownEditor.replace_line(f23_state.lines, f23_state.cursor_line, f23_before + f23_after)
            set f23_state.cursor_col to f23_state.cursor_col - 1
            set f23_state.dirty to yes
            set f23_state to MarkdownEditor.editor_success_state(f23_state, "Deleted character")
        else if f23_state.cursor_line > 0 then
            set f23_previous_line to f23_state.lines[f23_state.cursor_line - 1]
            set f23_current to f23_state.lines[f23_state.cursor_line]
            set f23_merged to f23_previous_line + f23_current
            set f23_output to []
            set f23_i to 0
            while f23_i < f23_state.cursor_line - 1
                set f23_output to push(f23_output, f23_state.lines[f23_i])
                set f23_i to f23_i + 1
            end
            set f23_output to push(f23_output, f23_merged)
            set f23_i to f23_state.cursor_line + 1
            while f23_i < length(f23_state.lines)
                set f23_output to push(f23_output, f23_state.lines[f23_i])
                set f23_i to f23_i + 1
            end
            set f23_state.lines to f23_output
            set f23_state.cursor_line to f23_state.cursor_line - 1
            set f23_state.cursor_col to length(f23_previous_line)
            set f23_state.dirty to yes
            set f23_state to MarkdownEditor.editor_success_state(f23_state, "Joined lines")
        end
        give back f23_state
    end

    to delete_forward(f24_state)
        import MarkdownParser
        import MarkdownHtml
        set f24_state to MarkdownEditor.clamp_column(f24_state)
        set f24_current to f24_state.lines[f24_state.cursor_line]
        if f24_state.cursor_col < length(f24_current) then
            set f24_before to MarkdownEditor.safe_slice(f24_current, 0, f24_state.cursor_col)
            set f24_after to MarkdownEditor.safe_slice(f24_current, f24_state.cursor_col + 1, length(f24_current) - f24_state.cursor_col - 1)
            set f24_state.lines to MarkdownEditor.replace_line(f24_state.lines, f24_state.cursor_line, f24_before + f24_after)
            set f24_state.dirty to yes
            set f24_state to MarkdownEditor.editor_success_state(f24_state, "Deleted character")
        else if f24_state.cursor_line < length(f24_state.lines) - 1 then
            set f24_merged to f24_current + f24_state.lines[f24_state.cursor_line + 1]
            set f24_output to []
            set f24_i to 0
            while f24_i <= f24_state.cursor_line
                set f24_output to push(f24_output, f24_state.lines[f24_i])
                set f24_i to f24_i + 1
            end
            set f24_output to MarkdownEditor.replace_line(f24_output, f24_state.cursor_line, f24_merged)
            set f24_i to f24_state.cursor_line + 2
            while f24_i < length(f24_state.lines)
                set f24_output to push(f24_output, f24_state.lines[f24_i])
                set f24_i to f24_i + 1
            end
            set f24_state.lines to f24_output
            set f24_state.dirty to yes
            set f24_state to MarkdownEditor.editor_success_state(f24_state, "Joined lines")
        end
        give back f24_state
    end

    to delete_line(f25_state)
        import MarkdownParser
        import MarkdownHtml
        set f25_state to MarkdownEditor.clamp_column(f25_state)
        if length(f25_state.lines) is 1 then
            set f25_state.lines to [""]
            set f25_state.cursor_line to 0
            set f25_state.cursor_col to 0
            set f25_state.ends_with_newline to no
        else
            set f25_state.lines to MarkdownEditor.remove_line(f25_state.lines, f25_state.cursor_line)
            if f25_state.cursor_line >= length(f25_state.lines) then
                set f25_state.cursor_line to length(f25_state.lines) - 1
            end
            set f25_state to MarkdownEditor.clamp_column(f25_state)
        end
        set f25_state.dirty to yes
        set f25_state to MarkdownEditor.editor_success_state(f25_state, "Deleted line")
        give back f25_state
    end

    to duplicate_line(du_state)
        import MarkdownParser
        import MarkdownHtml
        set du_state to MarkdownEditor.clamp_column(du_state)
        set du_value to du_state.lines[du_state.cursor_line]
        set du_state to MarkdownEditor.open_line_below(du_state, du_value)
        set du_state to MarkdownEditor.editor_success_state(du_state, "Duplicated line")
        give back du_state
    end

    to move_line_up(mu_state)
        import MarkdownParser
        import MarkdownHtml
        set mu_state to MarkdownEditor.clamp_column(mu_state)
        if mu_state.cursor_line > 0 then
            set mu_index to mu_state.cursor_line
            set mu_previous to mu_state.lines[mu_index - 1]
            set mu_current to mu_state.lines[mu_index]
            set mu_state.lines to MarkdownEditor.replace_line(mu_state.lines, mu_index - 1, mu_current)
            set mu_state.lines to MarkdownEditor.replace_line(mu_state.lines, mu_index, mu_previous)
            set mu_state.cursor_line to mu_index - 1
            set mu_state.dirty to yes
            set mu_state to MarkdownEditor.editor_success_state(mu_state, "Moved line up")
        end
        give back mu_state
    end

    to move_line_down(md_state)
        import MarkdownParser
        import MarkdownHtml
        set md_state to MarkdownEditor.clamp_column(md_state)
        if md_state.cursor_line < length(md_state.lines) - 1 then
            set md_index to md_state.cursor_line
            set md_next to md_state.lines[md_index + 1]
            set md_current to md_state.lines[md_index]
            set md_state.lines to MarkdownEditor.replace_line(md_state.lines, md_index + 1, md_current)
            set md_state.lines to MarkdownEditor.replace_line(md_state.lines, md_index, md_next)
            set md_state.cursor_line to md_index + 1
            set md_state.dirty to yes
            set md_state to MarkdownEditor.editor_success_state(md_state, "Moved line down")
        end
        give back md_state
    end

    to indent_line(il_state, il_prefix)
        import MarkdownParser
        import MarkdownHtml
        if is_text(il_prefix) is no or il_prefix is "" then
            give back il_state
        end
        set il_prefix to MarkdownEditor.single_line(il_prefix)
        if il_prefix is "" then
            give back il_state
        end
        set il_state to MarkdownEditor.clamp_column(il_state)
        if MarkdownEditor.editor_bytes(il_state) + length(bytes.from_text(il_prefix)) > MAX_EDITOR_BYTES then
            set il_state to MarkdownEditor.editor_error_state(il_state, "Document is too large", "too_large")
            give back il_state
        end
        set il_current to il_state.lines[il_state.cursor_line]
        set il_state.lines to MarkdownEditor.replace_line(il_state.lines, il_state.cursor_line, il_prefix + il_current)
        set il_state.cursor_col to il_state.cursor_col + length(il_prefix)
        set il_state to MarkdownEditor.clamp_column(il_state)
        set il_state.dirty to yes
        set il_state to MarkdownEditor.editor_success_state(il_state, "Indented line")
        give back il_state
    end

    to dedent_line(dl_state, dl_count)
        import MarkdownParser
        import MarkdownHtml
        if is_number(dl_count) is no or dl_count is not dl_count then
            give back dl_state
        end
        if dl_count <= 0 then
            give back dl_state
        end
        if dl_count > 100000 then
            set dl_count to 100000
        end
        set dl_state to MarkdownEditor.clamp_column(dl_state)
        set dl_limit to floor(dl_count)
        set dl_current to dl_state.lines[dl_state.cursor_line]
        set dl_removed to 0
        while dl_removed < dl_limit and dl_removed < length(dl_current)
            set dl_ch to MarkdownEditor.safe_slice(dl_current, dl_removed, 1)
            if dl_ch is " " or dl_ch is "\t" then
                set dl_removed to dl_removed + 1
            else
                break
            end
        end
        if dl_removed > 0 then
            set dl_rest to MarkdownEditor.safe_slice(dl_current, dl_removed, length(dl_current) - dl_removed)
            set dl_state.lines to MarkdownEditor.replace_line(dl_state.lines, dl_state.cursor_line, dl_rest)
            set dl_state.cursor_col to dl_state.cursor_col - dl_removed
            if dl_state.cursor_col < 0 then
                set dl_state.cursor_col to 0
            end
            set dl_state.dirty to yes
            set dl_state to MarkdownEditor.editor_success_state(dl_state, "Dedented line")
        end
        give back dl_state
    end

    to trim_line_end(te_value)
        import MarkdownParser
        import MarkdownHtml
        if is_text(te_value) is no then
            give back ""
        end
        set te_end to length(te_value)
        while te_end > 0
            set te_ch to MarkdownEditor.safe_slice(te_value, te_end - 1, 1)
            if te_ch is " " or te_ch is "\t" then
                set te_end to te_end - 1
            else
                break
            end
        end
        give back MarkdownEditor.safe_slice(te_value, 0, te_end)
    end

    to trim_trailing_whitespace(tw_state)
        import MarkdownParser
        import MarkdownHtml
        set tw_state to MarkdownEditor.clamp_column(tw_state)
        set tw_output to []
        set tw_changed to no
        for each tw_line in tw_state.lines
            set tw_trimmed to MarkdownEditor.trim_line_end(tw_line)
            if tw_trimmed is not tw_line then
                set tw_changed to yes
            end
            set tw_output to push(tw_output, tw_trimmed)
        end
        if tw_changed is yes then
            set tw_state.lines to tw_output
            set tw_state to MarkdownEditor.clamp_column(tw_state)
            set tw_state.dirty to yes
            set tw_state to MarkdownEditor.editor_success_state(tw_state, "Trimmed trailing whitespace")
        end
        give back tw_state
    end

    to find_matches(fm_state, fm_needle)
        import MarkdownParser
        import MarkdownHtml
        set fm_output to []
        if is_text(fm_needle) is no or fm_needle is "" then
            give back fm_output
        end
        if is_record(fm_state) is no then
            give back fm_output
        end
        if type_of(fm_state.lines) is not "list" then
            give back fm_output
        end
        set fm_line_index to 0
        while fm_line_index < length(fm_state.lines)
            set fm_line to fm_state.lines[fm_line_index]
            if is_text(fm_line) is no then
                set fm_line to MarkdownEditor.safe_text(fm_line)
            end
            set fm_parts to text.split(fm_line, fm_needle)
            if length(fm_parts) > 1 then
                set fm_column to 0
                set fm_part_index to 0
                while fm_part_index < length(fm_parts) - 1
                    set fm_column to fm_column + length(fm_parts[fm_part_index])
                    set fm_output to push(fm_output, {line: fm_line_index, column: fm_column, text: fm_line})
                    set fm_column to fm_column + length(fm_needle)
                    set fm_part_index to fm_part_index + 1
                end
            end
            set fm_line_index to fm_line_index + 1
        end
        give back fm_output
    end

    to replace_all_text(ra_state, ra_needle, ra_replacement)
        import MarkdownParser
        import MarkdownHtml
        if is_record(ra_state) is no then
            give back MarkdownEditor.new_editor("", nothing)
        end
        if type_of(ra_state.lines) is not "list" then
            set ra_state.lines to MarkdownEditor.lines_from_text(MarkdownEditor.text_of(ra_state))
        end
        if is_text(ra_needle) is no or ra_needle is "" then
            set ra_state to MarkdownEditor.editor_notice_state(ra_state, "Nothing to replace", "nothing_to_replace")
            give back ra_state
        end
        if is_text(ra_replacement) is no then
            set ra_state to MarkdownEditor.editor_error_state(ra_state, "Replacement must be text", "invalid_replacement")
            give back ra_state
        end
        set ra_source to MarkdownEditor.text_of(ra_state)
        set ra_parts to text.split(ra_source, ra_needle)
        set ra_count to length(ra_parts) - 1
        if ra_count <= 0 then
            set ra_state to MarkdownEditor.editor_notice_state(ra_state, "No matches found", "no_matches")
            give back ra_state
        end
        set ra_source_bytes to length(bytes.from_text(ra_source))
        set ra_needle_bytes to length(bytes.from_text(ra_needle))
        set ra_replacement_bytes to length(bytes.from_text(ra_replacement))
        set ra_output_bytes to ra_source_bytes - ra_count * ra_needle_bytes + ra_count * ra_replacement_bytes
        if ra_output_bytes > MAX_EDITOR_BYTES then
            set ra_state to MarkdownEditor.editor_error_state(ra_state, "Replacement result is too large", "too_large")
            give back ra_state
        end
        set ra_output to join(ra_parts, ra_replacement)
        set ra_ends_with_newline to MarkdownEditor.text_ends_with_newline(ra_output)
        set ra_state to MarkdownEditor.replace_text(ra_state, ra_output)
        set ra_state.ends_with_newline to ra_ends_with_newline
        set ra_state to MarkdownEditor.editor_success_state(ra_state, "Replaced " + to_text(ra_count) + " occurrence(s)")
        give back ra_state
    end

    to save_temporary_path(st_path)
        import MarkdownParser
        import MarkdownHtml
        if is_text(st_path) is no then
            give back nothing
        end
        if trim(st_path) is "" then
            give back nothing
        end
        set st_now to time.now()
        set st_base to st_path + ".tmp." + to_text(st_now.seconds) + "." + to_text(st_now.nanoseconds)
        set st_candidate to st_base
        set st_attempt to 0
        while files.exists(st_candidate) and st_attempt < 100
            set st_attempt to st_attempt + 1
            set st_candidate to st_base + "-" + to_text(st_attempt)
        end
        if files.exists(st_candidate) then
            give back nothing
        end
        give back st_candidate
    end

    to delete_quiet(dq_path)
        import MarkdownParser
        import MarkdownHtml
        if is_text(dq_path) is no then
            give back nothing
        end
        if trim(dq_path) is "" then
            give back nothing
        end
        if files.exists(dq_path) is no then
            give back nothing
        end
        try
            set dq_meta to path.lstat(dq_path)
            if is_record(dq_meta) is yes then
                if dq_meta.is_symlink is yes then
                    give back nothing
                end
                if is_text(dq_meta.kind) is yes and dq_meta.kind is not "file" then
                    give back nothing
                end
            end
        catch error
            give back nothing
        end
        set dq_resolved to dq_path
        try
            set dq_resolved to to_text(path.resolve(dq_path))
        catch error
            set dq_resolved to dq_path
        end
        if dq_resolved is "/dev" or starts_with(dq_resolved, "/dev/") or dq_resolved is "/proc" or starts_with(dq_resolved, "/proc/") or dq_resolved is "/sys" or starts_with(dq_resolved, "/sys/") then
            give back nothing
        end
        set dq_is_directory to no
        try
            set dq_entries to path.list(dq_path)
            set dq_is_directory to yes
        catch error
            set dq_is_directory to no
        end
        if dq_is_directory is yes then
            give back nothing
        end
        try
            files.delete(dq_path)
        catch error
            give back nothing
        end
        give back nothing
    end

    to open_line_below(f26_state, f26_value)
        import MarkdownParser
        import MarkdownHtml
        set f26_state to MarkdownEditor.clamp_column(f26_state)
        set f26_value to MarkdownEditor.single_line(f26_value)
        set f26_output to []
        set f26_i to 0
        while f26_i <= f26_state.cursor_line
            set f26_output to push(f26_output, f26_state.lines[f26_i])
            set f26_i to f26_i + 1
        end
        set f26_output to push(f26_output, f26_value)
        set f26_i to f26_state.cursor_line + 1
        while f26_i < length(f26_state.lines)
            set f26_output to push(f26_output, f26_state.lines[f26_i])
            set f26_i to f26_i + 1
        end
        if MarkdownEditor.candidate_bytes(f26_output, f26_state.ends_with_newline) > MAX_EDITOR_BYTES then
            set f26_state to MarkdownEditor.editor_error_state(f26_state, "Document is too large", "too_large")
            give back f26_state
        end
        set f26_state.lines to f26_output
        set f26_state.cursor_line to f26_state.cursor_line + 1
        set f26_state.cursor_col to length(f26_value)
        set f26_state.dirty to yes
        set f26_state to MarkdownEditor.editor_success_state(f26_state, "Opened line below")
        give back f26_state
    end

    to open_line_above(f27_state, f27_value)
        import MarkdownParser
        import MarkdownHtml
        set f27_state to MarkdownEditor.clamp_column(f27_state)
        set f27_value to MarkdownEditor.single_line(f27_value)
        set f27_output to []
        set f27_i to 0
        while f27_i < f27_state.cursor_line
            set f27_output to push(f27_output, f27_state.lines[f27_i])
            set f27_i to f27_i + 1
        end
        set f27_output to push(f27_output, f27_value)
        set f27_i to f27_state.cursor_line
        while f27_i < length(f27_state.lines)
            set f27_output to push(f27_output, f27_state.lines[f27_i])
            set f27_i to f27_i + 1
        end
        if MarkdownEditor.candidate_bytes(f27_output, f27_state.ends_with_newline) > MAX_EDITOR_BYTES then
            set f27_state to MarkdownEditor.editor_error_state(f27_state, "Document is too large", "too_large")
            give back f27_state
        end
        set f27_state.lines to f27_output
        set f27_state.cursor_col to length(f27_value)
        set f27_state.dirty to yes
        set f27_state to MarkdownEditor.editor_success_state(f27_state, "Opened line above")
        give back f27_state
    end

    to set_current_line(f28_state, f28_value)
        import MarkdownParser
        import MarkdownHtml
        set f28_state to MarkdownEditor.clamp_column(f28_state)
        set f28_clean to MarkdownEditor.single_line(f28_value)
        set f28_candidate to MarkdownEditor.replace_line(f28_state.lines, f28_state.cursor_line, f28_clean)
        if MarkdownEditor.candidate_bytes(f28_candidate, f28_state.ends_with_newline) > MAX_EDITOR_BYTES then
            set f28_state to MarkdownEditor.editor_error_state(f28_state, "Document is too large", "too_large")
            give back f28_state
        end
        set f28_state.lines to f28_candidate
        if f28_state.cursor_col > length(f28_clean) then
            set f28_state.cursor_col to length(f28_clean)
        end
        set f28_state.dirty to yes
        set f28_state to MarkdownEditor.editor_success_state(f28_state, "Replaced line")
        give back f28_state
    end

    to replace_text(f29_state, f29_value)
        import MarkdownParser
        import MarkdownHtml
        import MarkdownStore
        if is_record(f29_state) is no then
            set f29_state to MarkdownEditor.new_editor("", nothing)
        end
        if is_text(f29_value) is no then
            set f29_value to MarkdownEditor.safe_text(f29_value)
        end
        if MarkdownStore.text_is_utf8(f29_value) is no then
            set f29_state to MarkdownEditor.editor_error_state(f29_state, "content is not valid UTF-8 text", "invalid_utf8")
            give back f29_state
        end
        if MarkdownStore.text_has_nul(f29_value) is yes then
            set f29_state to MarkdownEditor.editor_error_state(f29_state, "content contains NUL bytes", "nul")
            give back f29_state
        end
        set f29_normalized to MarkdownParser.normalize(f29_value)
        if text.count(f29_normalized, "\n") + 1 > MAX_EDITOR_LINES then
            set f29_state to MarkdownEditor.editor_error_state(f29_state, "Document has too many lines", "too_many_lines")
            give back f29_state
        end
        set f29_lines to MarkdownEditor.lines_from_text(f29_value)
        set f29_ends_with_newline to MarkdownEditor.text_ends_with_newline(f29_value)
        if MarkdownEditor.candidate_bytes(f29_lines, f29_ends_with_newline) > MAX_EDITOR_BYTES then
            set f29_state to MarkdownEditor.editor_error_state(f29_state, "Document is too large", "too_large")
            give back f29_state
        end
        set f29_state.lines to f29_lines
        set f29_state.cursor_line to 0
        set f29_state.cursor_col to 0
        set f29_state.ends_with_newline to f29_ends_with_newline
        set f29_state.dirty to yes
        set f29_state to MarkdownEditor.editor_success_state(f29_state, "Replaced document")
        give back f29_state
    end

    to open_file(f30_path)
        import MarkdownParser
        import MarkdownHtml
        import MarkdownStore
        if is_text(f30_path) is no then
            give back {ok: no, state: MarkdownEditor.new_editor("", f30_path), message: "No file path to open."}
        end
        if trim(f30_path) is "" then
            give back {ok: no, state: MarkdownEditor.new_editor("", f30_path), message: "No file path to open."}
        end
        set f30_loaded to MarkdownStore.load_document(f30_path)
        if f30_loaded.ok is yes then
            set f30_state to MarkdownEditor.new_editor(f30_loaded.text, f30_path)
            if f30_state.ok is no then
                set f30_problem to MarkdownEditor.editor_state_problem(f30_state)
                if f30_problem is "" then
                    set f30_problem to "cannot open document"
                end
                give back {ok: no, state: f30_state, message: f30_problem}
            end
            give back {ok: yes, state: f30_state, message: ""}
        end
        if f30_loaded.kind is "missing" then
            give back {ok: yes, state: MarkdownEditor.new_editor("", f30_path), message: ""}
        end
        set f30_message to MarkdownStore.sanitize_message(f30_loaded.error)
        if f30_message is "" then
            set f30_message to "cannot open document"
        end
        give back {ok: no, state: MarkdownEditor.new_editor("", f30_path), message: f30_message}
    end

    to save_file(f31_state, f31_path)
        import MarkdownParser
        import MarkdownHtml
        import MarkdownStore
        if is_record(f31_state) is no then
            give back {ok: no, state: f31_state, message: "cannot save: invalid editor state"}
        end
        if type_of(f31_state.lines) is not "list" then
            give back {ok: no, state: f31_state, message: "cannot save: invalid editor state"}
        end
        set f31_target to f31_path
        if f31_target is nothing then
            set f31_target to f31_state.path
        end
        if f31_target is nothing then
            give back {ok: no, state: f31_state, message: "No file path to save."}
        end
        if is_text(f31_target) is no then
            give back {ok: no, state: f31_state, message: "cannot save: file path is not text"}
        end
        if trim(f31_target) is "" then
            give back {ok: no, state: f31_state, message: "No file path to save."}
        end
        set f31_problem to MarkdownEditor.editor_state_problem(f31_state)
        if f31_problem is not "" then
            give back {ok: no, state: f31_state, message: "cannot save: " + f31_problem}
        end
        set f31_content to MarkdownEditor.text_of(f31_state)
        set f31_options to {}
        set f31_same_target to no
        if is_text(f31_state.path) is yes and f31_state.path is f31_target then
            set f31_same_target to yes
        end
        if f31_same_target is yes then
            if f31_state.baseline_kind is "unreadable" then
                give back {ok: no, state: f31_state, message: "cannot save: existing document is not a readable regular file"}
            end
            if f31_state.baseline_kind is "file" and is_text(f31_state.baseline_hash) is yes and f31_state.baseline_hash is not "" then
                set f31_options.expected_hash to f31_state.baseline_hash
            else if f31_state.baseline_kind is "missing" then
                set f31_options.create_only to yes
            end
        end
        set f31_saved to MarkdownStore.save_document_locked(f31_target, f31_content, f31_options)
        if f31_saved.ok is no then
            give back {ok: no, state: f31_state, message: "cannot save: " + f31_saved.error}
        end
        set f31_state.path to f31_target
        set f31_state.dirty to no
        set f31_state.message to "Saved " + f31_target
        set f31_state.ok to yes
        set f31_state.error_code to ""
        set f31_state.baseline_kind to "file"
        set f31_state.baseline_hash to MarkdownStore.document_hash(f31_content)
        give back {ok: yes, state: f31_state, message: "Saved " + f31_target}
    end

    to editor_document(f32_state)
        import MarkdownParser
        import MarkdownHtml
        give back MarkdownParser.parse(MarkdownEditor.text_of(f32_state))
    end

    to editor_outline(f33_state)
        import MarkdownParser
        import MarkdownHtml
        give back MarkdownEditor.editor_document(f33_state).outline
    end

    to editor_html(f34_state, f34_title)
        import MarkdownParser
        import MarkdownHtml
        if is_record(f34_state) is no then
            set f34_state to MarkdownEditor.new_editor("", nothing)
        end
        set f34_page_title to f34_title
        if f34_page_title is nothing then
            set f34_page_title to f34_state.path
        end
        give back MarkdownHtml.render_document(MarkdownEditor.editor_document(f34_state), f34_page_title)
    end

    export all
end
