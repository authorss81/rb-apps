
module MarkdownEditor

    constant MAX_EDITOR_BYTES to 16777216
    constant MAX_EDITOR_LINES to 100000
    constant MAX_SEARCH_MATCHES to 10000
    constant MAX_REPLACE_MATCHES to 10000
    constant SEARCH_CHUNK_CHARS to 4096

    to finite_or_nothing(fv_value)
        import MarkdownParser
        import MarkdownHtml
        if is_number(fv_value) is no then
            give back nothing
        end
        if fv_value is not fv_value then
            give back nothing
        end
        if fv_value > 9007199254740991 then
            give back nothing
        end
        if fv_value < -9007199254740991 then
            give back nothing
        end
        give back fv_value
    end

    to safe_slice(f0_value, f0_start, f0_count)
        import MarkdownParser
        import MarkdownHtml
        if is_text(f0_value) is no then
            give back ""
        end
        set f0_start_value to MarkdownEditor.finite_or_nothing(f0_start)
        set f0_count_value to MarkdownEditor.finite_or_nothing(f0_count)
        if f0_start_value is nothing or f0_count_value is nothing then
            give back ""
        end
        set f0_start to f0_start_value
        set f0_count to f0_count_value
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
        set f1_left_finite to MarkdownEditor.finite_or_nothing(f1_left)
        set f1_right_finite to MarkdownEditor.finite_or_nothing(f1_right)
        if f1_left_finite is nothing and f1_right_finite is nothing then
            give back nothing
        end
        if f1_left_finite is nothing then
            give back f1_right_finite
        end
        if f1_right_finite is nothing then
            give back f1_left_finite
        end
        if f1_left_finite < f1_right_finite then
            give back f1_left_finite
        end
        give back f1_right_finite
    end

    to lines_from_text(f2a_value)
        import MarkdownParser
        import MarkdownHtml
        set f2a_normalized to MarkdownParser.normalize(f2a_value)
        if f2a_normalized is "" then
            give back [""]
        end
        if MarkdownParser.line_count(f2a_normalized) > MAX_EDITOR_LINES then
            give back [""]
        end
        set f2a_lines to text.split(f2a_normalized, "\n")
        if length(f2a_lines) > 1 and f2a_lines[length(f2a_lines) - 1] is "" then
            set f2a_trimmed to []
            set f2a_i to 0
            while f2a_i < length(f2a_lines) - 1
                append("f2a_trimmed", f2a_lines[f2a_i])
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

    to copy_line_list(cll_value)
        set cll_output to []
        if type_of(cll_value) is not "list" then
            give back cll_output
        end
        if length(cll_value) > MAX_EDITOR_LINES then
            give back cll_output
        end
        set cll_index to 0
        while cll_index < length(cll_value)
            append("cll_output", cll_value[cll_index])
            set cll_index to cll_index + 1
        end
        give back cll_output
    end

    to state_copy_for_status(es_state)
        set es_lines to [""]
        set es_cursor_line to 0
        set es_cursor_col to 0
        if is_record(es_state) is yes then
            try
                if type_of(es_state.lines) is "list" then
                    set es_copied_lines to MarkdownEditor.copy_line_list(es_state.lines)
                    if length(es_copied_lines) > 0 then
                        set es_lines to es_copied_lines
                    end
                end
            catch error
                set es_lines to [""]
            end
            try
                set es_cl_value to MarkdownEditor.finite_or_nothing(es_state.cursor_line)
                if es_cl_value is not nothing then
                    set es_cursor_line to floor(es_cl_value)
                end
            catch error
                set es_cursor_line to 0
            end
            try
                set es_cc_value to MarkdownEditor.finite_or_nothing(es_state.cursor_col)
                if es_cc_value is not nothing then
                    set es_cursor_col to floor(es_cc_value)
                end
            catch error
                set es_cursor_col to 0
            end
        end
        give back MarkdownEditor.copy_state_fields(es_state, es_lines, es_cursor_line, es_cursor_col)
    end

    to editor_error_state(es_state, es_message, es_code)
        import MarkdownParser
        import MarkdownHtml
        set es_copy to MarkdownEditor.state_copy_for_status(es_state)
        set es_copy.ok to no
        set es_copy.error_code to MarkdownEditor.safe_text(es_code)
        set es_copy.message to MarkdownEditor.safe_text(es_message)
        give back es_copy
    end

    to editor_notice_state(es_state, es_message, es_code)
        import MarkdownParser
        import MarkdownHtml
        set es_copy to MarkdownEditor.state_copy_for_status(es_state)
        set es_copy.ok to yes
        set es_copy.error_code to MarkdownEditor.safe_text(es_code)
        set es_copy.message to MarkdownEditor.safe_text(es_message)
        give back es_copy
    end

    to editor_success_state(es_state, es_message)
        import MarkdownParser
        import MarkdownHtml
        set es_copy to MarkdownEditor.state_copy_for_status(es_state)
        set es_copy.ok to yes
        set es_copy.error_code to ""
        set es_copy.message to MarkdownEditor.safe_text(es_message)
        give back es_copy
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
        if length(ep_state.lines) > MAX_EDITOR_LINES then
            give back "document has too many lines"
        end
        if ep_state.ok is not yes then
            if is_text(ep_state.message) is yes then
                if trim(ep_state.message) is not "" then
                    give back ep_state.message
                end
            end
            give back "editor state is not valid"
        end
        set ep_total to 0
        set ep_index to 0
        set ep_nul to bytes.text([0])
        for each ep_line in ep_state.lines
            if is_text(ep_line) is no then
                give back "editor state contains a non-text line"
            end
            // Character count is a lower bound on UTF-8 bytes; reject huge
            // lines before any UTF-8 conversion or regex validation.
            if length(ep_line) > MAX_EDITOR_BYTES then
                give back "document is too large"
            end
            set ep_encoded to nothing
            try
                set ep_encoded to bytes.from_text(ep_line)
                if bytes.text(ep_encoded) is not ep_line then
                    give back "content is not valid UTF-8 text"
                end
            catch error
                give back "content is not valid UTF-8 text"
            end
            if ep_encoded is nothing then
                give back "content is not valid UTF-8 text"
            end
            if text.index_of(ep_line, ep_nul) is not nothing then
                give back "content contains NUL bytes"
            end
            if text.index_of(ep_line, "\n") is not nothing or text.index_of(ep_line, "\r") is not nothing then
                give back "editor line contains a line break"
            end
            if ep_index > 0 then
                set ep_total to ep_total + 1
                if ep_total > MAX_EDITOR_BYTES then
                    give back "document is too large"
                end
            end
            set ep_total to ep_total + length(ep_encoded)
            if ep_total > MAX_EDITOR_BYTES then
                give back "document is too large"
            end
            set ep_index to ep_index + 1
        end
        if ep_state.ends_with_newline is yes then
            set ep_total to ep_total + 1
            if ep_total > MAX_EDITOR_BYTES then
                give back "document is too large"
            end
        end
        // Validate path and baseline/session metadata after the document
        // body so untrusted session state cannot inject control-character or
        // non-text paths or forged booleans into later saves.
        if ep_state.path is not nothing then
            if is_text(ep_state.path) is no then
                give back "editor path is not text"
            end
            if MarkdownStore.path_text_invalid(ep_state.path) is yes then
                give back "editor path is invalid"
            end
        end
        if ep_state.dirty is not yes and ep_state.dirty is not no then
            give back "editor dirty flag is not a boolean"
        end
        if ep_state.ends_with_newline is not yes and ep_state.ends_with_newline is not no then
            give back "editor newline flag is not a boolean"
        end
        if is_text(ep_state.baseline_kind) is no then
            give back "editor baseline kind is not text"
        end
        if is_text(ep_state.baseline_hash) is no then
            give back "editor baseline hash is not text"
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
            if length(f2_value) > MAX_EDITOR_BYTES then
                set f2_code to "too_large"
                set f2_message to "Document is too large"
            else if MarkdownStore.text_is_utf8(f2_value) is no then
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
            set f2_code to "invalid_text"
            set f2_message to MarkdownEditor.text_invalid_message("invalid_text")
        end
        if f2_code is "" then
            if MarkdownParser.line_count(MarkdownParser.normalize(f2_input)) > MAX_EDITOR_LINES then
                set f2_code to "too_many_lines"
                set f2_message to "Document has too many lines"
            end
        end
        // Validate the optional path before returning a usable state so raw
        // non-text/control/special paths never leak through ok: yes states.
        set f2_path_value to f2_path
        set f2_path_code to ""
        set f2_path_message to ""
        if f2_path is not nothing then
            if is_text(f2_path) is no then
                set f2_path_code to "invalid_path"
                set f2_path_message to "editor path is not text"
                set f2_path_value to nothing
            else if MarkdownStore.path_text_invalid(f2_path) is yes then
                set f2_path_code to "invalid_path"
                set f2_path_message to "editor path is invalid"
                set f2_path_value to nothing
            else if trim(f2_path) is not "" then
                if MarkdownStore.path_is_special(f2_path) is yes or MarkdownStore.path_is_directory(f2_path) is yes then
                    set f2_path_code to "invalid_path"
                    set f2_path_message to "editor path is not a regular file"
                    set f2_path_value to nothing
                end
            end
        end
        set f2_baseline to MarkdownEditor.disk_baseline_db(f2_path)
        if f2_code is not "" then
            give back {lines: [""], cursor_line: 0, cursor_col: 0, path: f2_path_value, dirty: no, message: f2_message, ok: no, error_code: f2_code, baseline_kind: f2_baseline.kind, baseline_hash: f2_baseline.hash, ends_with_newline: no}
        end
        set f2_lines to MarkdownEditor.lines_from_text(f2_input)
        if f2_path_code is not "" then
            give back {lines: f2_lines, cursor_line: 0, cursor_col: 0, path: f2_path_value, dirty: no, message: f2_path_message, ok: no, error_code: f2_path_code, baseline_kind: f2_baseline.kind, baseline_hash: f2_baseline.hash, ends_with_newline: MarkdownEditor.text_ends_with_newline(f2_input)}
        end
        give back {lines: f2_lines, cursor_line: 0, cursor_col: 0, path: f2_path_value, dirty: no, message: "", ok: yes, error_code: "", baseline_kind: f2_baseline.kind, baseline_hash: f2_baseline.hash, ends_with_newline: MarkdownEditor.text_ends_with_newline(f2_input)}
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
        // Reject excessive line counts before any per-line validation or
        // encoding work so huge empty-line lists cannot burn CPU.
        if length(cb_lines) > MAX_EDITOR_LINES then
            give back MAX_EDITOR_BYTES + 1
        end
        set cb_total to 0
        set cb_count to 0
        while cb_count < length(cb_lines)
            set cb_line to cb_lines[cb_count]
            // Reject non-text or non-UTF-8 lines instead of coercing them via
            // safe_text, matching editor_state_problem and state_lines_invalid_code.
            if is_text(cb_line) is no then
                give back MAX_EDITOR_BYTES + 1
            end
            if length(cb_line) > MAX_EDITOR_BYTES then
                give back MAX_EDITOR_BYTES + 1
            end
            if cb_count > 0 then
                set cb_total to cb_total + 1
                if cb_total > MAX_EDITOR_BYTES then
                    give back MAX_EDITOR_BYTES + 1
                end
            end
            set cb_line_bytes to nothing
            try
                set cb_encoded to bytes.from_text(cb_line)
                if bytes.text(cb_encoded) is not cb_line then
                    give back MAX_EDITOR_BYTES + 1
                end
                set cb_line_bytes to length(cb_encoded)
            catch error
                give back MAX_EDITOR_BYTES + 1
            end
            if cb_line_bytes is nothing then
                give back MAX_EDITOR_BYTES + 1
            end
            set cb_total to cb_total + cb_line_bytes
            if cb_total > MAX_EDITOR_BYTES then
                give back MAX_EDITOR_BYTES + 1
            end
            set cb_count to cb_count + 1
        end
        if cb_ends_with_newline is yes then
            set cb_total to cb_total + 1
        end
        give back cb_total
    end

    to state_lines_invalid_code(sl_state)
        import MarkdownStore
        if is_record(sl_state) is no then
            give back "invalid_text"
        end
        if type_of(sl_state.lines) is not "list" then
            give back "invalid_text"
        end
        if length(sl_state.lines) > MAX_EDITOR_LINES then
            give back "too_many_lines"
        end
        set sl_index to 0
        while sl_index < length(sl_state.lines)
            set sl_line to sl_state.lines[sl_index]
            if is_text(sl_line) is no then
                give back "invalid_text"
            end
            set sl_code to MarkdownEditor.text_invalid_code(sl_line)
            if sl_code is not "" then
                give back sl_code
            end
            set sl_index to sl_index + 1
        end
        give back ""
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
        if length(f3_state.lines) > MAX_EDITOR_LINES then
            give back ""
        end
        set f3_parts to []
        set f3_index to 0
        while f3_index < length(f3_state.lines)
            append("f3_parts", MarkdownEditor.safe_text(f3_state.lines[f3_index]))
            set f3_index to f3_index + 1
        end
        set f3_output to join(f3_parts, "\n")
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
        set f5_line_value to MarkdownEditor.finite_or_nothing(f5_state.cursor_line)
        if f5_line_value is nothing then
            give back ""
        end
        set f5_index to floor(f5_line_value)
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
        if MarkdownEditor.text_invalid_code(f8_value) is not "" then
            give back []
        end
        set f8_result to []
        set f8_in_word to no
        set f8_start to 0
        set f8_i to 0
        set f8_len to length(f8_value)
        while f8_i < f8_len
            set f8_ch to MarkdownEditor.safe_slice(f8_value, f8_i, 1)
            if f8_ch is " " or f8_ch is "\t" then
                if f8_in_word is yes then
                    append("f8_result", MarkdownEditor.safe_slice(f8_value, f8_start, f8_i - f8_start))
                    set f8_in_word to no
                end
            else
                if f8_in_word is no then
                    set f8_start to f8_i
                    set f8_in_word to yes
                end
            end
            set f8_i to f8_i + 1
        end
        if f8_in_word is yes then
            append("f8_result", MarkdownEditor.safe_slice(f8_value, f8_start, f8_len - f8_start))
        end
        give back f8_result
    end

    to word_count_in(f8a_value)
        import MarkdownParser
        import MarkdownHtml
        if is_text(f8a_value) is no then
            give back 0
        end
        if length(f8a_value) > MAX_EDITOR_BYTES then
            give back 0
        end
        if MarkdownEditor.text_invalid_code(f8a_value) is not "" then
            give back 0
        end
        set f8a_count to 0
        set f8a_in_word to no
        set f8a_i to 0
        set f8a_len to length(f8a_value)
        while f8a_i < f8a_len
            set f8a_ch to MarkdownEditor.safe_slice(f8a_value, f8a_i, 1)
            if f8a_ch is " " or f8a_ch is "\t" then
                set f8a_in_word to no
            else
                if f8a_in_word is no then
                    set f8a_count to f8a_count + 1
                    set f8a_in_word to yes
                end
            end
            set f8a_i to f8a_i + 1
        end
        give back f8a_count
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
        if length(f9_state.lines) > MAX_EDITOR_LINES then
            give back 0
        end
        set f9_total to 0
        for each f9_line in f9_state.lines
            set f9_total to f9_total + MarkdownEditor.word_count_in(f9_line)
        end
        give back f9_total
    end

    to text_invalid_code(tv_value)
        import MarkdownStore
        if is_text(tv_value) is no then
            give back "invalid_text"
        end
        if length(tv_value) > MAX_EDITOR_BYTES then
            give back "too_large"
        end
        if MarkdownStore.text_is_utf8(tv_value) is no then
            give back "invalid_utf8"
        end
        set tv_bytes to nothing
        try
            set tv_bytes to bytes.from_text(tv_value)
            if bytes.text(tv_bytes) is not tv_value then
                give back "invalid_utf8"
            end
        catch error
            give back "invalid_utf8"
        end
        if tv_bytes is nothing then
            give back "invalid_utf8"
        end
        if length(tv_bytes) > MAX_EDITOR_BYTES then
            give back "too_large"
        end
        if MarkdownStore.text_has_nul(tv_value) is yes then
            give back "nul"
        end
        if text.index_of(tv_value, "\n") is not nothing or text.index_of(tv_value, "\r") is not nothing then
            give back "line_break"
        end
        give back ""
    end

    to text_invalid_code_multiline(tm_value)
        import MarkdownStore
        if is_text(tm_value) is no then
            give back "invalid_text"
        end
        if length(tm_value) > MAX_EDITOR_BYTES then
            give back "too_large"
        end
        if MarkdownStore.text_is_utf8(tm_value) is no then
            give back "invalid_utf8"
        end
        set tm_bytes to nothing
        try
            set tm_bytes to bytes.from_text(tm_value)
            if bytes.text(tm_bytes) is not tm_value then
                give back "invalid_utf8"
            end
        catch error
            give back "invalid_utf8"
        end
        if tm_bytes is nothing then
            give back "invalid_utf8"
        end
        if length(tm_bytes) > MAX_EDITOR_BYTES then
            give back "too_large"
        end
        if MarkdownStore.text_has_nul(tm_value) is yes then
            give back "nul"
        end
        give back ""
    end

    to text_invalid_message(tm_code)
        if tm_code is "invalid_utf8" then
            give back "content is not valid UTF-8 text"
        end
        if tm_code is "nul" then
            give back "content contains NUL bytes"
        end
        if tm_code is "line_break" then
            give back "content contains a line break"
        end
        if tm_code is "too_large" then
            give back "Document is too large"
        end
        if tm_code is "too_many_lines" then
            give back "Document has too many lines"
        end
        give back "content is not valid text"
    end

    to single_line(sl_value)
        import MarkdownStore
        if is_text(sl_value) is no then
            set sl_value to MarkdownEditor.safe_text(sl_value)
        end
        if sl_value is "" then
            give back ""
        end
        if length(sl_value) > MAX_EDITOR_BYTES then
            give back ""
        end
        set sl_encoded to nothing
        try
            set sl_encoded to bytes.from_text(sl_value)
            if bytes.text(sl_encoded) is not sl_value then
                give back ""
            end
        catch error
            give back ""
        end
        if sl_encoded is nothing or length(sl_encoded) > MAX_EDITOR_BYTES then
            give back ""
        end
        set sl_text to sl_value
        try
            set sl_text to text.replace(sl_value, "\r\n", " ")
            set sl_text to text.replace(sl_text, "\r", " ")
            set sl_text to text.replace(sl_text, "\n", " ")
        catch error
            give back ""
        end
        if MarkdownStore.text_is_utf8(sl_text) is no then
            give back ""
        end
        if MarkdownStore.text_has_nul(sl_text) is yes then
            give back ""
        end
        give back sl_text
    end

    to replace_line(f10_lines, f10_index, f10_value)
        import MarkdownParser
        import MarkdownHtml
        if type_of(f10_lines) is not "list" then
            give back []
        end
        if is_text(f10_value) is no then
            set f10_value to MarkdownEditor.safe_text(f10_value)
        end
        if MarkdownEditor.text_invalid_code_multiline(f10_value) is not "" then
            give back f10_lines
        end
        set f10_clean to MarkdownEditor.single_line(f10_value)
        set f10_output to []
        set f10_i to 0
        while f10_i < length(f10_lines)
            if f10_i is f10_index then
                append("f10_output", f10_clean)
            else
                append("f10_output", f10_lines[f10_i])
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
                append("f11_output", f11_lines[f11_i])
            end
            set f11_i to f11_i + 1
        end
        give back f11_output
    end

    to safe_state_cursor(sc_value)
        try
            set sc_finite to MarkdownEditor.finite_or_nothing(sc_value)
            if sc_finite is not nothing then
                give back floor(sc_finite)
            end
        catch error
        end
        give back 0
    end

    to copy_state_fields(cs_state, cs_lines, cs_cursor_line, cs_cursor_col)
        set cs_copied_lines to MarkdownEditor.copy_line_list(cs_lines)
        set cs_cl to MarkdownEditor.safe_state_cursor(cs_cursor_line)
        set cs_cc to MarkdownEditor.safe_state_cursor(cs_cursor_col)
        if is_record(cs_state) is no then
            give back {
                lines: cs_copied_lines,
                cursor_line: cs_cl,
                cursor_col: cs_cc,
                path: nothing,
                dirty: no,
                message: "",
                ok: no,
                error_code: "invalid_text",
                baseline_kind: "none",
                baseline_hash: "",
                ends_with_newline: no
            }
        end
        set cs_path to nothing
        set cs_dirty to no
        set cs_message to ""
        set cs_ok to no
        set cs_error_code to ""
        set cs_baseline_kind to "none"
        set cs_baseline_hash to ""
        set cs_ends_with_newline to no
        import MarkdownStore
        try
            set cs_raw to cs_state.path
            if cs_raw is nothing then
                set cs_path to nothing
            else if is_text(cs_raw) is yes and length(cs_raw) <= MAX_EDITOR_BYTES and MarkdownStore.path_text_invalid(cs_raw) is no then
                set cs_path to cs_raw
            else
                set cs_path to nothing
            end
        catch error
            set cs_path to nothing
        end
        try
            set cs_raw to cs_state.dirty
            if cs_raw is yes or cs_raw is no then
                set cs_dirty to cs_raw
            else
                set cs_dirty to no
            end
        catch error
            set cs_dirty to no
        end
        try
            set cs_raw to cs_state.message
            if is_text(cs_raw) is yes and length(cs_raw) <= MAX_EDITOR_BYTES then
                set cs_message to cs_raw
            else
                set cs_message to ""
            end
        catch error
            set cs_message to ""
        end
        try
            set cs_raw to cs_state.ok
            if cs_raw is yes or cs_raw is no then
                set cs_ok to cs_raw
            else
                set cs_ok to no
            end
        catch error
            set cs_ok to no
        end
        try
            set cs_raw to cs_state.error_code
            if is_text(cs_raw) is yes and length(cs_raw) <= 4096 then
                set cs_error_code to cs_raw
            else
                set cs_error_code to ""
            end
        catch error
            set cs_error_code to ""
        end
        try
            set cs_raw to cs_state.baseline_kind
            if is_text(cs_raw) is yes and (cs_raw is "none" or cs_raw is "file" or cs_raw is "missing" or cs_raw is "unreadable") then
                set cs_baseline_kind to cs_raw
            else
                set cs_baseline_kind to "none"
            end
        catch error
            set cs_baseline_kind to "none"
        end
        try
            set cs_raw to cs_state.baseline_hash
            if is_text(cs_raw) is yes and length(cs_raw) <= 4096 then
                set cs_baseline_hash to cs_raw
            else
                set cs_baseline_hash to ""
            end
        catch error
            set cs_baseline_hash to ""
        end
        try
            set cs_raw to cs_state.ends_with_newline
            if cs_raw is yes or cs_raw is no then
                set cs_ends_with_newline to cs_raw
            else
                set cs_ends_with_newline to no
            end
        catch error
            set cs_ends_with_newline to no
        end
        give back {
            lines: cs_copied_lines,
            cursor_line: cs_cl,
            cursor_col: cs_cc,
            path: cs_path,
            dirty: cs_dirty,
            message: cs_message,
            ok: cs_ok,
            error_code: cs_error_code,
            baseline_kind: cs_baseline_kind,
            baseline_hash: cs_baseline_hash,
            ends_with_newline: cs_ends_with_newline
        }
    end

    to edit_working_state(ws_state)
        if is_record(ws_state) is no then
            give back ws_state
        end
        set ws_flag to no
        try
            set ws_flag to ws_state.ends_with_newline
        catch error
            set ws_flag to no
        end
        if ws_flag is not yes then
            give back ws_state
        end
        set ws_lines to nothing
        try
            set ws_lines to ws_state.lines
        catch error
            set ws_lines to nothing
        end
        if type_of(ws_lines) is not "list" then
            give back ws_state
        end
        set ws_cl to MarkdownEditor.safe_state_cursor(ws_state.cursor_line)
        if ws_cl is not length(ws_lines) then
            give back ws_state
        end
        if length(ws_lines) >= MAX_EDITOR_LINES then
            // Materializing the virtual trailing line would exceed the line
            // invariant. Keep the existing bounded lines and clamp the cursor
            // onto a real line; callers still enforce their own growth caps.
            set ws_bounded_lines to MarkdownEditor.copy_line_list(ws_lines)
            if length(ws_bounded_lines) is 0 then
                set ws_bounded_lines to [""]
            end
            set ws_bounded_cl to length(ws_bounded_lines) - 1
            set ws_bounded_out to MarkdownEditor.copy_state_fields(ws_state, ws_bounded_lines, ws_bounded_cl, 0)
            set ws_bounded_out.ends_with_newline to yes
            give back ws_bounded_out
        end
        set ws_new_lines to MarkdownEditor.copy_line_list(ws_lines)
        append("ws_new_lines", "")
        set ws_out to MarkdownEditor.copy_state_fields(ws_state, ws_new_lines, ws_cl, 0)
        set ws_out.ends_with_newline to no
        give back ws_out
    end

    to normalize_newline_state(nl_lines, nl_flag, nl_cursor_line, nl_cursor_col)
        set nl_out to MarkdownEditor.copy_line_list(nl_lines)
        if length(nl_out) is 0 then
            set nl_out to [""]
        end
        set nl_flag_out to no
        if nl_flag is yes then
            set nl_flag_out to yes
        end
        set nl_orig_len to length(nl_out)
        set nl_trimmed_tail to no
        if nl_flag_out is no and nl_orig_len > 1 then
            if nl_out[nl_orig_len - 1] is "" then
                set nl_trimmed to []
                set nl_i to 0
                while nl_i < nl_orig_len - 1
                    append("nl_trimmed", nl_out[nl_i])
                    set nl_i to nl_i + 1
                end
                set nl_out to nl_trimmed
                set nl_flag_out to yes
                set nl_trimmed_tail to yes
            end
        end
        set nl_last to length(nl_out) - 1
        set nl_raw_cl to 0
        try
            set nl_raw_cl to MarkdownEditor.safe_state_cursor(nl_cursor_line)
        catch error
            set nl_raw_cl to 0
        end
        set nl_raw_cc to 0
        try
            set nl_raw_cc to MarkdownEditor.safe_state_cursor(nl_cursor_col)
        catch error
            set nl_raw_cc to 0
        end
        set nl_virtual_tail to no
        if nl_trimmed_tail is yes then
            if nl_raw_cl is nl_orig_len - 1 then
                set nl_virtual_tail to yes
            end
        else if nl_flag_out is yes then
            if nl_raw_cl is nl_orig_len then
                set nl_virtual_tail to yes
            end
        end
        if nl_virtual_tail is yes then
            give back {lines: nl_out, ends_with_newline: nl_flag_out, cursor_line: length(nl_out), cursor_col: 0}
        end
        set nl_cl to nl_raw_cl
        set nl_was_clamped to no
        if nl_cl < 0 then
            set nl_cl to 0
            set nl_was_clamped to yes
        end
        if nl_cl > nl_last then
            set nl_cl to nl_last
            set nl_was_clamped to yes
        end
        set nl_cc to nl_raw_cc
        if nl_cc < 0 then
            set nl_cc to 0
        end
        if nl_was_clamped is yes then
            set nl_cc to length(nl_out[nl_cl])
        else if nl_cc > length(nl_out[nl_cl]) then
            set nl_cc to length(nl_out[nl_cl])
        end
        give back {lines: nl_out, ends_with_newline: nl_flag_out, cursor_line: nl_cl, cursor_col: nl_cc}
    end

    to clamp_column(f12_state)
        import MarkdownParser
        import MarkdownHtml
        if is_record(f12_state) is no then
            set f12_fallback to MarkdownEditor.new_editor("", nothing)
            give back MarkdownEditor.editor_error_state(f12_fallback, MarkdownEditor.text_invalid_message("invalid_text"), "invalid_text")
        end
        set f12_raw_lines to nothing
        try
            set f12_raw_lines to f12_state.lines
        catch error
            set f12_raw_lines to nothing
        end
        set f12_source_ok to type_of(f12_raw_lines) is "list"
        if f12_source_ok is no then
            set f12_bad to MarkdownEditor.copy_state_fields(f12_state, [""], 0, 0)
            give back MarkdownEditor.editor_error_state(f12_bad, MarkdownEditor.text_invalid_message("invalid_text"), "invalid_text")
        end
        set f12_raw_cl to 0
        set f12_raw_cc to 0
        try
            set f12_raw_cl to f12_state.cursor_line
            set f12_raw_cc to f12_state.cursor_col
        catch error
            set f12_raw_cl to 0
            set f12_raw_cc to 0
        end
        if length(f12_raw_lines) > MAX_EDITOR_LINES then
            set f12_too_many to MarkdownEditor.copy_state_fields(f12_state, [""], 0, 0)
            set f12_too_many.ok to no
            set f12_too_many.error_code to "too_many_lines"
            set f12_too_many.message to "Document has too many lines"
            give back f12_too_many
        end
        set f12_source_lines to []
        for each f12_source_line in f12_raw_lines
            append("f12_source_lines", f12_source_line)
        end
        set f12_total_bytes to 0
        if length(f12_source_lines) is 0 then
            set f12_new_lines to [""]
        else
            set f12_new_lines to []
            for each f12_line in f12_source_lines
                if is_text(f12_line) is no then
                    set f12_error to MarkdownEditor.copy_state_fields(f12_state, f12_source_lines, f12_raw_cl, f12_raw_cc)
                    set f12_error.ok to no
                    set f12_error.error_code to "invalid_text"
                    set f12_error.message to MarkdownEditor.text_invalid_message("invalid_text")
                    give back f12_error
                end
                set f12_line_code to MarkdownEditor.text_invalid_code(f12_line)
                if f12_line_code is not "" then
                    set f12_error to MarkdownEditor.copy_state_fields(f12_state, f12_source_lines, f12_raw_cl, f12_raw_cc)
                    set f12_error.ok to no
                    set f12_error.error_code to f12_line_code
                    set f12_error.message to MarkdownEditor.text_invalid_message(f12_line_code)
                    give back f12_error
                end
                set f12_line_bytes to 0
                try
                    set f12_line_bytes to length(bytes.from_text(f12_line))
                catch error
                    set f12_error to MarkdownEditor.copy_state_fields(f12_state, f12_source_lines, f12_raw_cl, f12_raw_cc)
                    set f12_error.ok to no
                    set f12_error.error_code to "invalid_utf8"
                    set f12_error.message to MarkdownEditor.text_invalid_message("invalid_utf8")
                    give back f12_error
                end
                if length(f12_new_lines) > 0 then
                    set f12_total_bytes to f12_total_bytes + 1
                end
                set f12_total_bytes to f12_total_bytes + f12_line_bytes
                if f12_total_bytes > MAX_EDITOR_BYTES then
                    set f12_error to MarkdownEditor.copy_state_fields(f12_state, f12_source_lines, f12_raw_cl, f12_raw_cc)
                    set f12_error.ok to no
                    set f12_error.error_code to "too_large"
                    set f12_error.message to MarkdownEditor.text_invalid_message("too_large")
                    give back f12_error
                end
                append("f12_new_lines", f12_line)
            end
        end
        set f12_flag to no
        try
            set f12_flag to f12_state.ends_with_newline
        catch error
            set f12_flag to no
        end
        if f12_flag is yes then
            if f12_total_bytes + 1 > MAX_EDITOR_BYTES then
                set f12_error to MarkdownEditor.copy_state_fields(f12_state, f12_source_lines, f12_raw_cl, f12_raw_cc)
                set f12_error.ok to no
                set f12_error.error_code to "too_large"
                set f12_error.message to MarkdownEditor.text_invalid_message("too_large")
                give back f12_error
            end
            set f12_total_bytes to f12_total_bytes + 1
        end
        set f12_last_line to length(f12_new_lines) - 1
        set f12_cursor_line to MarkdownEditor.safe_state_cursor(f12_raw_cl)
        if f12_cursor_line < 0 then
            set f12_cursor_line to 0
        end
        if f12_cursor_line > f12_last_line then
            set f12_cursor_line to f12_last_line
        end
        set f12_length_of_line to length(f12_new_lines[f12_cursor_line])
        set f12_cursor_col to MarkdownEditor.safe_state_cursor(f12_raw_cc)
        if f12_cursor_col > f12_length_of_line then
            set f12_cursor_col to f12_length_of_line
        end
        if f12_cursor_col < 0 then
            set f12_cursor_col to 0
        end
        give back MarkdownEditor.copy_state_fields(f12_state, f12_new_lines, f12_cursor_line, f12_cursor_col)
    end

    to prepare_edit_state(pe_state)
        import MarkdownParser
        import MarkdownHtml
        import MarkdownStore
        if is_record(pe_state) is no then
            give back {ok: no, code: "invalid_text", message: MarkdownEditor.text_invalid_message("invalid_text"), state: MarkdownEditor.new_editor("", nothing), bytes: 0}
        end
        set pe_lines to [""]
        set pe_total to 0
        set pe_nul to bytes.text([0])
        set pe_source_lines to nothing
        try
            set pe_source_lines to pe_state.lines
        catch error
            set pe_source_lines to nothing
        end
        if type_of(pe_source_lines) is not "list" then
            give back {ok: no, code: "invalid_text", message: MarkdownEditor.text_invalid_message("invalid_text"), state: MarkdownEditor.copy_state_fields(pe_state, [""], 0, 0), bytes: 0}
        end
        if type_of(pe_source_lines) is "list" then
            if length(pe_source_lines) > MAX_EDITOR_LINES then
                give back {ok: no, code: "too_many_lines", message: "Document has too many lines", state: MarkdownEditor.copy_state_fields(pe_state, [""], 0, 0), bytes: 0}
            end
            // Validate every line and measure its exact UTF-8 byte size in a
            // single pass. Operations that replace only one line can then
            // adjust the measured total locally instead of rescanning the
            // whole document for every edit.
            set pe_lines to MarkdownEditor.copy_line_list(pe_source_lines)
            for each pe_line in pe_lines
                if is_text(pe_line) is no then
                    give back {ok: no, code: "invalid_text", message: MarkdownEditor.text_invalid_message("invalid_text"), state: MarkdownEditor.copy_state_fields(pe_state, pe_lines, 0, 0), bytes: 0}
                end
                if length(pe_line) > MAX_EDITOR_BYTES then
                    give back {ok: no, code: "too_large", message: "Document is too large", state: MarkdownEditor.copy_state_fields(pe_state, pe_lines, 0, 0), bytes: MAX_EDITOR_BYTES + 1}
                end
                set pe_encoded to nothing
                try
                    set pe_encoded to bytes.from_text(pe_line)
                catch error
                    give back {ok: no, code: "invalid_utf8", message: MarkdownEditor.text_invalid_message("invalid_utf8"), state: MarkdownEditor.copy_state_fields(pe_state, pe_lines, 0, 0), bytes: 0}
                end
                if pe_encoded is nothing then
                    give back {ok: no, code: "invalid_utf8", message: MarkdownEditor.text_invalid_message("invalid_utf8"), state: MarkdownEditor.copy_state_fields(pe_state, pe_lines, 0, 0), bytes: 0}
                end
                try
                    if bytes.text(pe_encoded) is not pe_line then
                        give back {ok: no, code: "invalid_utf8", message: MarkdownEditor.text_invalid_message("invalid_utf8"), state: MarkdownEditor.copy_state_fields(pe_state, pe_lines, 0, 0), bytes: 0}
                    end
                catch error
                    give back {ok: no, code: "invalid_utf8", message: MarkdownEditor.text_invalid_message("invalid_utf8"), state: MarkdownEditor.copy_state_fields(pe_state, pe_lines, 0, 0), bytes: 0}
                end
                if text.index_of(pe_line, pe_nul) is not nothing then
                    give back {ok: no, code: "nul", message: MarkdownEditor.text_invalid_message("nul"), state: MarkdownEditor.copy_state_fields(pe_state, pe_lines, 0, 0), bytes: 0}
                end
                if text.index_of(pe_line, "\n") is not nothing or text.index_of(pe_line, "\r") is not nothing then
                    give back {ok: no, code: "line_break", message: MarkdownEditor.text_invalid_message("line_break"), state: MarkdownEditor.copy_state_fields(pe_state, pe_lines, 0, 0), bytes: 0}
                end
                set pe_total to pe_total + length(pe_encoded)
                if pe_total > MAX_EDITOR_BYTES then
                    give back {ok: no, code: "too_large", message: "Document is too large", state: MarkdownEditor.copy_state_fields(pe_state, pe_lines, 0, 0), bytes: pe_total}
                end
            end
            if length(pe_lines) is 0 then
                set pe_lines to [""]
            end
            if length(pe_lines) > 1 then
                set pe_total to pe_total + length(pe_lines) - 1
            end
            set pe_flag to no
            try
                set pe_flag to pe_state.ends_with_newline
            catch error
                set pe_flag to no
            end
            if pe_flag is yes then
                set pe_total to pe_total + 1
            end
            if pe_total > MAX_EDITOR_BYTES then
                give back {ok: no, code: "too_large", message: "Document is too large", state: MarkdownEditor.copy_state_fields(pe_state, pe_lines, 0, 0), bytes: pe_total}
            end
        else
            set pe_lines to [""]
            set pe_flag to no
            try
                set pe_flag to pe_state.ends_with_newline
            catch error
                set pe_flag to no
            end
            if pe_flag is yes then
                set pe_total to 1
            end
        end
        set pe_last to length(pe_lines) - 1
        set pe_raw_cl to 0
        try
            set pe_raw_cl to MarkdownEditor.safe_state_cursor(pe_state.cursor_line)
        catch error
            set pe_raw_cl to 0
        end
        set pe_raw_cc to 0
        try
            set pe_raw_cc to MarkdownEditor.safe_state_cursor(pe_state.cursor_col)
        catch error
            set pe_raw_cc to 0
        end
        set pe_cl to pe_raw_cl
        set pe_virtual_tail to no
        if pe_cl < 0 then
            set pe_cl to 0
        end
        if pe_cl > pe_last then
            if pe_flag is yes and pe_cl is pe_last + 1 then
                set pe_virtual_tail to yes
                set pe_cl to pe_last + 1
            else
                set pe_cl to pe_last
            end
        end
        if pe_virtual_tail is yes then
            set pe_new_state to MarkdownEditor.copy_state_fields(pe_state, pe_lines, pe_cl, 0)
        else
            set pe_line_length to length(pe_lines[pe_cl])
            set pe_cc to pe_raw_cc
            if pe_cc > pe_line_length then
                set pe_cc to pe_line_length
            end
            if pe_cc < 0 then
                set pe_cc to 0
            end
            set pe_new_state to MarkdownEditor.copy_state_fields(pe_state, pe_lines, pe_cl, pe_cc)
        end
        give back {ok: yes, code: "", message: "", state: pe_new_state, bytes: pe_total}
    end

    to line_bytes_or_limit(lb_value)
        if is_text(lb_value) is no then
            give back MAX_EDITOR_BYTES + 1
        end
        if length(lb_value) > MAX_EDITOR_BYTES then
            give back MAX_EDITOR_BYTES + 1
        end
        try
            set lb_encoded to bytes.from_text(lb_value)
            if bytes.text(lb_encoded) is not lb_value then
                give back MAX_EDITOR_BYTES + 1
            end
            give back length(lb_encoded)
        catch error
            give back MAX_EDITOR_BYTES + 1
        end
    end

    to valid_byte_count(vb_value)
        if is_number(vb_value) is no then
            give back no
        end
        if vb_value is not vb_value then
            give back no
        end
        if vb_value < 0 or vb_value > MAX_EDITOR_BYTES then
            give back no
        end
        if floor(vb_value) is not vb_value then
            give back no
        end
        give back yes
    end

    to adjusted_bytes(ab_base, ab_old_count, ab_new_count, ab_removed, ab_added)
        if MarkdownEditor.valid_byte_count(ab_base) is no then
            give back MAX_EDITOR_BYTES + 1
        end
        if MarkdownEditor.valid_byte_count(ab_old_count) is no then
            give back MAX_EDITOR_BYTES + 1
        end
        if MarkdownEditor.valid_byte_count(ab_new_count) is no then
            give back MAX_EDITOR_BYTES + 1
        end
        if MarkdownEditor.valid_byte_count(ab_removed) is no then
            give back MAX_EDITOR_BYTES + 1
        end
        if MarkdownEditor.valid_byte_count(ab_added) is no then
            give back MAX_EDITOR_BYTES + 1
        end
        set ab_value to ab_base - ab_removed + ab_added + (ab_new_count - ab_old_count)
        if MarkdownEditor.valid_byte_count(ab_value) is no then
            give back MAX_EDITOR_BYTES + 1
        end
        give back ab_value
    end

    to prepared_error_state(pe_state, pe_prep)
        if is_record(pe_state) is no then
            set pe_state to MarkdownEditor.new_editor("", nothing)
        end
        set pe_lines to [""]
        try
            if type_of(pe_state.lines) is "list" then
                set pe_lines to MarkdownEditor.copy_line_list(pe_state.lines)
                if length(pe_lines) is 0 then
                    set pe_lines to [""]
                end
            end
        catch error
            set pe_lines to [""]
        end
        set pe_message to "invalid editor state"
        set pe_code to "invalid_text"
        if is_record(pe_prep) is yes then
            try
                if is_text(pe_prep.message) is yes then
                    set pe_message to pe_prep.message
                end
            catch error
                set pe_message to "invalid editor state"
            end
            try
                if is_text(pe_prep.code) is yes and pe_prep.code is not "" then
                    set pe_code to pe_prep.code
                end
            catch error
                set pe_code to "invalid_text"
            end
        end
        set pe_cursor_line to 0
        set pe_cursor_col to 0
        try
            set pe_cursor_line to MarkdownEditor.safe_state_cursor(pe_state.cursor_line)
            set pe_cursor_col to MarkdownEditor.safe_state_cursor(pe_state.cursor_col)
        catch error
            set pe_cursor_line to 0
            set pe_cursor_col to 0
        end
        set pe_copy to MarkdownEditor.copy_state_fields(pe_state, pe_lines, pe_cursor_line, pe_cursor_col)
        give back MarkdownEditor.editor_error_state(pe_copy, pe_message, pe_code)
    end

    to goto_position(f13_state, f13_line_number, f13_column_number)
        import MarkdownParser
        import MarkdownHtml
        if is_record(f13_state) is no then
            set f13_fallback to MarkdownEditor.new_editor("", nothing)
            give back MarkdownEditor.editor_error_state(f13_fallback, MarkdownEditor.text_invalid_message("invalid_text"), "invalid_text")
        end
        set f13_state to MarkdownEditor.clamp_column(f13_state)
        if f13_state.ok is no then
            give back f13_state
        end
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
            set f14_fallback to MarkdownEditor.new_editor("", nothing)
            give back MarkdownEditor.editor_error_state(f14_fallback, MarkdownEditor.text_invalid_message("invalid_text"), "invalid_text")
        end
        set f14_col to 0
        set f14_col_value to MarkdownEditor.finite_or_nothing(f14_state.cursor_col)
        if f14_col_value is not nothing then
            set f14_col to floor(f14_col_value)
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
        set f21_prep to MarkdownEditor.prepare_edit_state(f21_state)
        if f21_prep.ok is no then
            give back MarkdownEditor.prepared_error_state(f21_state, f21_prep)
        end
        set f21_state to MarkdownEditor.edit_working_state(f21_prep.state)
        if is_text(f21_value) is no then
            set f21_value to MarkdownEditor.safe_text(f21_value)
        end
        if f21_value is "" then
            give back f21_state
        end
        set f21_invalid to MarkdownEditor.text_invalid_code_multiline(f21_value)
        if f21_invalid is not "" then
            set f21_state to MarkdownEditor.editor_error_state(f21_state, MarkdownEditor.text_invalid_message(f21_invalid), f21_invalid)
            give back f21_state
        end
        set f21_value to MarkdownParser.normalize(f21_value)
        if f21_value is "" then
            give back f21_state
        end
        set f21_existing_lines to length(f21_state.lines)
        if f21_existing_lines + text.count(f21_value, "\n") > MAX_EDITOR_LINES then
            set f21_state to MarkdownEditor.editor_error_state(f21_state, "Document has too many lines", "too_many_lines")
            give back f21_state
        end
        set f21_current to f21_state.lines[f21_state.cursor_line]
        set f21_before to MarkdownEditor.safe_slice(f21_current, 0, f21_state.cursor_col)
        set f21_after to MarkdownEditor.safe_slice(f21_current, f21_state.cursor_col, length(f21_current) - f21_state.cursor_col)
        set f21_parts to text.split(f21_value, "\n")
        set f21_replacement to []
        if length(f21_parts) is 1 then
            append("f21_replacement", f21_before + f21_parts[0] + f21_after)
        else
            append("f21_replacement", f21_before + f21_parts[0])
            set f21_part_index to 1
            while f21_part_index < length(f21_parts) - 1
                append("f21_replacement", f21_parts[f21_part_index])
                set f21_part_index to f21_part_index + 1
            end
            set f21_last_part to f21_parts[length(f21_parts) - 1]
            append("f21_replacement", f21_last_part + f21_after)
        end
        set f21_removed_bytes to MarkdownEditor.line_bytes_or_limit(f21_current)
        set f21_added_bytes to 0
        for each f21_repl_line in f21_replacement
            set f21_line_bytes to MarkdownEditor.line_bytes_or_limit(f21_repl_line)
            if f21_line_bytes > MAX_EDITOR_BYTES or f21_added_bytes + f21_line_bytes > MAX_EDITOR_BYTES then
                set f21_state to MarkdownEditor.editor_error_state(f21_state, "Document is too large", "too_large")
                give back f21_state
            end
            set f21_added_bytes to f21_added_bytes + f21_line_bytes
        end
        set f21_new_count to f21_existing_lines + length(f21_replacement) - 1
        if MarkdownEditor.adjusted_bytes(f21_prep.bytes, f21_existing_lines, f21_new_count, f21_removed_bytes, f21_added_bytes) > MAX_EDITOR_BYTES then
            set f21_state to MarkdownEditor.editor_error_state(f21_state, "Document is too large", "too_large")
            give back f21_state
        end
        set f21_output to []
        set f21_i to 0
        while f21_i < f21_state.cursor_line
            append("f21_output", f21_state.lines[f21_i])
            set f21_i to f21_i + 1
        end
        for each f21_repl_line in f21_replacement
            append("f21_output", f21_repl_line)
        end
        set f21_i to f21_state.cursor_line + 1
        while f21_i < f21_existing_lines
            append("f21_output", f21_state.lines[f21_i])
            set f21_i to f21_i + 1
        end
        set f21_new_line to f21_state.cursor_line + length(f21_parts) - 1
        set f21_new_col to 0
        if length(f21_parts) is 1 then
            set f21_new_col to length(f21_before) + length(f21_parts[0])
        else
            set f21_new_col to length(f21_last_part)
        end
        set f21_norm to MarkdownEditor.normalize_newline_state(f21_output, f21_state.ends_with_newline, f21_new_line, f21_new_col)
        set f21_state.lines to f21_norm.lines
        set f21_state.ends_with_newline to f21_norm.ends_with_newline
        set f21_state.cursor_line to f21_norm.cursor_line
        set f21_state.cursor_col to f21_norm.cursor_col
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
        set f23_prep to MarkdownEditor.prepare_edit_state(f23_state)
        if f23_prep.ok is no then
            give back MarkdownEditor.prepared_error_state(f23_state, f23_prep)
        end
        set f23_state to MarkdownEditor.edit_working_state(f23_prep.state)
        if f23_state.cursor_col > 0 then
            set f23_current to f23_state.lines[f23_state.cursor_line]
            set f23_before to MarkdownEditor.safe_slice(f23_current, 0, f23_state.cursor_col - 1)
            set f23_after to MarkdownEditor.safe_slice(f23_current, f23_state.cursor_col, length(f23_current) - f23_state.cursor_col)
            set f23_merged to f23_before + f23_after
            if MarkdownEditor.adjusted_bytes(f23_prep.bytes, length(f23_state.lines), length(f23_state.lines), MarkdownEditor.line_bytes_or_limit(f23_current), MarkdownEditor.line_bytes_or_limit(f23_merged)) > MAX_EDITOR_BYTES then
                set f23_state to MarkdownEditor.editor_error_state(f23_state, "Document is too large", "too_large")
                give back f23_state
            end
            set f23_state.lines to MarkdownEditor.replace_line(f23_state.lines, f23_state.cursor_line, f23_merged)
            set f23_state.cursor_col to f23_state.cursor_col - 1
            set f23_state.dirty to yes
            set f23_state to MarkdownEditor.editor_success_state(f23_state, "Deleted character")
        else if f23_state.cursor_line > 0 then
            set f23_previous_line to f23_state.lines[f23_state.cursor_line - 1]
            set f23_current to f23_state.lines[f23_state.cursor_line]
            set f23_merged to f23_previous_line + f23_current
            if MarkdownEditor.adjusted_bytes(f23_prep.bytes, length(f23_state.lines), length(f23_state.lines) - 1, MarkdownEditor.line_bytes_or_limit(f23_previous_line) + MarkdownEditor.line_bytes_or_limit(f23_current), MarkdownEditor.line_bytes_or_limit(f23_merged)) > MAX_EDITOR_BYTES then
                set f23_state to MarkdownEditor.editor_error_state(f23_state, "Document is too large", "too_large")
                give back f23_state
            end
            set f23_output to []
            set f23_i to 0
            while f23_i < length(f23_state.lines)
                if f23_i is f23_state.cursor_line - 1 then
                    append("f23_output", f23_merged)
                else if f23_i is not f23_state.cursor_line then
                    append("f23_output", f23_state.lines[f23_i])
                end
                set f23_i to f23_i + 1
            end
            set f23_state.lines to f23_output
            set f23_state.cursor_line to f23_state.cursor_line - 1
            set f23_state.cursor_col to length(f23_previous_line)
            set f23_state.dirty to yes
            set f23_state to MarkdownEditor.editor_success_state(f23_state, "Joined lines")
        end
        set f23_norm to MarkdownEditor.normalize_newline_state(f23_state.lines, f23_state.ends_with_newline, f23_state.cursor_line, f23_state.cursor_col)
        set f23_state.lines to f23_norm.lines
        set f23_state.ends_with_newline to f23_norm.ends_with_newline
        set f23_state.cursor_line to f23_norm.cursor_line
        set f23_state.cursor_col to f23_norm.cursor_col
        give back f23_state
    end

    to delete_forward(f24_state)
        import MarkdownParser
        import MarkdownHtml
        set f24_prep to MarkdownEditor.prepare_edit_state(f24_state)
        if f24_prep.ok is no then
            give back MarkdownEditor.prepared_error_state(f24_state, f24_prep)
        end
        set f24_state to MarkdownEditor.edit_working_state(f24_prep.state)
        set f24_current to f24_state.lines[f24_state.cursor_line]
        if f24_state.cursor_col < length(f24_current) then
            set f24_before to MarkdownEditor.safe_slice(f24_current, 0, f24_state.cursor_col)
            set f24_after to MarkdownEditor.safe_slice(f24_current, f24_state.cursor_col + 1, length(f24_current) - f24_state.cursor_col - 1)
            set f24_merged to f24_before + f24_after
            if MarkdownEditor.adjusted_bytes(f24_prep.bytes, length(f24_state.lines), length(f24_state.lines), MarkdownEditor.line_bytes_or_limit(f24_current), MarkdownEditor.line_bytes_or_limit(f24_merged)) > MAX_EDITOR_BYTES then
                set f24_state to MarkdownEditor.editor_error_state(f24_state, "Document is too large", "too_large")
                give back f24_state
            end
            set f24_state.lines to MarkdownEditor.replace_line(f24_state.lines, f24_state.cursor_line, f24_merged)
            set f24_state.dirty to yes
            set f24_state to MarkdownEditor.editor_success_state(f24_state, "Deleted character")
        else if f24_state.cursor_line < length(f24_state.lines) - 1 then
            set f24_merged to f24_current + f24_state.lines[f24_state.cursor_line + 1]
            if MarkdownEditor.adjusted_bytes(f24_prep.bytes, length(f24_state.lines), length(f24_state.lines) - 1, MarkdownEditor.line_bytes_or_limit(f24_current) + MarkdownEditor.line_bytes_or_limit(f24_state.lines[f24_state.cursor_line + 1]), MarkdownEditor.line_bytes_or_limit(f24_merged)) > MAX_EDITOR_BYTES then
                set f24_state to MarkdownEditor.editor_error_state(f24_state, "Document is too large", "too_large")
                give back f24_state
            end
            set f24_output to []
            set f24_i to 0
            while f24_i < length(f24_state.lines)
                if f24_i is f24_state.cursor_line then
                    append("f24_output", f24_merged)
                else if f24_i is not f24_state.cursor_line + 1 then
                    append("f24_output", f24_state.lines[f24_i])
                end
                set f24_i to f24_i + 1
            end
            set f24_state.lines to f24_output
            set f24_state.dirty to yes
            set f24_state to MarkdownEditor.editor_success_state(f24_state, "Joined lines")
        end
        set f24_norm to MarkdownEditor.normalize_newline_state(f24_state.lines, f24_state.ends_with_newline, f24_state.cursor_line, f24_state.cursor_col)
        set f24_state.lines to f24_norm.lines
        set f24_state.ends_with_newline to f24_norm.ends_with_newline
        set f24_state.cursor_line to f24_norm.cursor_line
        set f24_state.cursor_col to f24_norm.cursor_col
        give back f24_state
    end

    to delete_line(f25_state)
        import MarkdownParser
        import MarkdownHtml
        set f25_prep to MarkdownEditor.prepare_edit_state(f25_state)
        if f25_prep.ok is no then
            give back MarkdownEditor.prepared_error_state(f25_state, f25_prep)
        end
        set f25_state to MarkdownEditor.edit_working_state(f25_prep.state)
        if length(f25_state.lines) is 1 then
            if MarkdownEditor.safe_text(f25_state.lines[0]) is "" and f25_state.ends_with_newline is no then
                set f25_state.cursor_line to 0
                set f25_state.cursor_col to 0
                set f25_state to MarkdownEditor.editor_success_state(f25_state, "Deleted line")
                give back f25_state
            end
            set f25_state.lines to [""]
            set f25_state.cursor_line to 0
            set f25_state.cursor_col to 0
            set f25_state.ends_with_newline to no
        else
            set f25_removed to f25_state.lines[f25_state.cursor_line]
            set f25_output to []
            set f25_i to 0
            while f25_i < length(f25_state.lines)
                if f25_i is not f25_state.cursor_line then
                    append("f25_output", f25_state.lines[f25_i])
                end
                set f25_i to f25_i + 1
            end
            if MarkdownEditor.adjusted_bytes(f25_prep.bytes, length(f25_state.lines), length(f25_output), MarkdownEditor.line_bytes_or_limit(f25_removed), 0) > MAX_EDITOR_BYTES then
                set f25_state to MarkdownEditor.editor_error_state(f25_state, "Document is too large", "too_large")
                give back f25_state
            end
            set f25_state.lines to f25_output
            if f25_state.cursor_line >= length(f25_state.lines) then
                set f25_state.cursor_line to length(f25_state.lines) - 1
            end
            if f25_state.cursor_col > length(f25_state.lines[f25_state.cursor_line]) then
                set f25_state.cursor_col to length(f25_state.lines[f25_state.cursor_line])
            end
        end
        set f25_norm to MarkdownEditor.normalize_newline_state(f25_state.lines, f25_state.ends_with_newline, f25_state.cursor_line, f25_state.cursor_col)
        set f25_state.lines to f25_norm.lines
        set f25_state.ends_with_newline to f25_norm.ends_with_newline
        set f25_state.cursor_line to f25_norm.cursor_line
        set f25_state.cursor_col to f25_norm.cursor_col
        set f25_state.dirty to yes
        set f25_state to MarkdownEditor.editor_success_state(f25_state, "Deleted line")
        give back f25_state
    end

    to insert_adjacent_line(ia_state, ia_bytes, ia_value, ia_below, ia_message)
        import MarkdownParser
        import MarkdownHtml
        if is_record(ia_state) is no then
            set ia_fallback to MarkdownEditor.new_editor("", nothing)
            set ia_bad to MarkdownEditor.editor_error_state(ia_fallback, MarkdownEditor.text_invalid_message("invalid_text"), "invalid_text")
            give back ia_bad
        end
        set ia_state to MarkdownEditor.edit_working_state(ia_state)
        set ia_source_lines to nothing
        try
            set ia_source_lines to ia_state.lines
        catch error
            set ia_source_lines to nothing
        end
        if type_of(ia_source_lines) is not "list" then
            set ia_bad to MarkdownEditor.editor_error_state(ia_state, MarkdownEditor.text_invalid_message("invalid_text"), "invalid_text")
            give back ia_bad
        end
        set ia_lines to MarkdownEditor.copy_line_list(ia_source_lines)
        if length(ia_lines) is 0 then
            set ia_lines to [""]
        end
        if length(ia_lines) + 1 > MAX_EDITOR_LINES then
            set ia_state to MarkdownEditor.editor_error_state(ia_state, "Document has too many lines", "too_many_lines")
            give back ia_state
        end
        if is_text(ia_value) is no then
            set ia_value to MarkdownEditor.safe_text(ia_value)
        end
        set ia_invalid to MarkdownEditor.text_invalid_code_multiline(ia_value)
        if ia_invalid is not "" then
            set ia_state to MarkdownEditor.editor_error_state(ia_state, MarkdownEditor.text_invalid_message(ia_invalid), ia_invalid)
            give back ia_state
        end
        set ia_value to MarkdownEditor.single_line(ia_value)
        set ia_line_bytes to MarkdownEditor.line_bytes_or_limit(ia_value)
        if MarkdownEditor.adjusted_bytes(ia_bytes, length(ia_lines), length(ia_lines) + 1, 0, ia_line_bytes) > MAX_EDITOR_BYTES then
            set ia_state to MarkdownEditor.editor_error_state(ia_state, "Document is too large", "too_large")
            give back ia_state
        end
        set ia_cursor_line to 0
        try
            set ia_raw_cl to MarkdownEditor.safe_state_cursor(ia_state.cursor_line)
            if ia_raw_cl >= 0 and ia_raw_cl < length(ia_lines) then
                set ia_cursor_line to ia_raw_cl
            else if ia_raw_cl >= length(ia_lines) then
                set ia_cursor_line to length(ia_lines) - 1
            end
        catch error
            set ia_cursor_line to 0
        end
        set ia_insert_at to ia_cursor_line
        if ia_below is yes then
            set ia_insert_at to ia_cursor_line + 1
        end
        set ia_output to []
        set ia_i to 0
        while ia_i < length(ia_lines)
            if ia_i is ia_insert_at then
                append("ia_output", ia_value)
            end
            append("ia_output", ia_lines[ia_i])
            set ia_i to ia_i + 1
        end
        if ia_insert_at >= length(ia_lines) then
            append("ia_output", ia_value)
        end
        set ia_new_cursor_line to ia_cursor_line
        if ia_below is yes then
            set ia_new_cursor_line to ia_cursor_line + 1
        end
        set ia_norm to MarkdownEditor.normalize_newline_state(ia_output, ia_state.ends_with_newline, ia_new_cursor_line, length(ia_value))
        set ia_state.lines to ia_norm.lines
        set ia_state.ends_with_newline to ia_norm.ends_with_newline
        set ia_state.cursor_line to ia_norm.cursor_line
        set ia_state.cursor_col to ia_norm.cursor_col
        set ia_state.dirty to yes
        set ia_state to MarkdownEditor.editor_success_state(ia_state, ia_message)
        give back ia_state
    end

    to duplicate_line(du_state)
        import MarkdownParser
        import MarkdownHtml
        set du_prep to MarkdownEditor.prepare_edit_state(du_state)
        if du_prep.ok is no then
            give back MarkdownEditor.prepared_error_state(du_state, du_prep)
        end
        set du_state to MarkdownEditor.edit_working_state(du_prep.state)
        if length(du_state.lines) + 1 > MAX_EDITOR_LINES then
            set du_state to MarkdownEditor.editor_error_state(du_state, "Document has too many lines", "too_many_lines")
            give back du_state
        end
        set du_value to du_state.lines[du_state.cursor_line]
        set du_was_ok to du_state.ok
        set du_state to MarkdownEditor.insert_adjacent_line(du_state, du_prep.bytes, du_value, yes, "Opened line below")
        if du_state.ok is yes and du_was_ok is not no then
            set du_state to MarkdownEditor.editor_success_state(du_state, "Duplicated line")
        end
        give back du_state
    end

    to move_line_up(mu_state)
        import MarkdownParser
        import MarkdownHtml
        set mu_prep to MarkdownEditor.prepare_edit_state(mu_state)
        if mu_prep.ok is no then
            give back MarkdownEditor.prepared_error_state(mu_state, mu_prep)
        end
        set mu_state to MarkdownEditor.edit_working_state(mu_prep.state)
        if mu_state.cursor_line > 0 then
            set mu_index to mu_state.cursor_line
            set mu_previous to mu_state.lines[mu_index - 1]
            set mu_current to mu_state.lines[mu_index]
            set mu_output to []
            set mu_i to 0
            while mu_i < length(mu_state.lines)
                if mu_i is mu_index - 1 then
                    append("mu_output", mu_current)
                else if mu_i is mu_index then
                    append("mu_output", mu_previous)
                else
                    append("mu_output", mu_state.lines[mu_i])
                end
                set mu_i to mu_i + 1
            end
            set mu_state.lines to mu_output
            set mu_state.cursor_line to mu_index - 1
            set mu_state.dirty to yes
            set mu_state to MarkdownEditor.editor_success_state(mu_state, "Moved line up")
        end
        set mu_norm to MarkdownEditor.normalize_newline_state(mu_state.lines, mu_state.ends_with_newline, mu_state.cursor_line, mu_state.cursor_col)
        set mu_state.lines to mu_norm.lines
        set mu_state.ends_with_newline to mu_norm.ends_with_newline
        set mu_state.cursor_line to mu_norm.cursor_line
        set mu_state.cursor_col to mu_norm.cursor_col
        give back mu_state
    end

    to move_line_down(md_state)
        import MarkdownParser
        import MarkdownHtml
        set md_prep to MarkdownEditor.prepare_edit_state(md_state)
        if md_prep.ok is no then
            give back MarkdownEditor.prepared_error_state(md_state, md_prep)
        end
        set md_state to MarkdownEditor.edit_working_state(md_prep.state)
        if md_state.cursor_line < length(md_state.lines) - 1 then
            set md_index to md_state.cursor_line
            set md_next to md_state.lines[md_index + 1]
            set md_current to md_state.lines[md_index]
            set md_output to []
            set md_i to 0
            while md_i < length(md_state.lines)
                if md_i is md_index then
                    append("md_output", md_next)
                else if md_i is md_index + 1 then
                    append("md_output", md_current)
                else
                    append("md_output", md_state.lines[md_i])
                end
                set md_i to md_i + 1
            end
            set md_state.lines to md_output
            set md_state.cursor_line to md_index + 1
            set md_state.dirty to yes
            set md_state to MarkdownEditor.editor_success_state(md_state, "Moved line down")
        end
        set md_norm to MarkdownEditor.normalize_newline_state(md_state.lines, md_state.ends_with_newline, md_state.cursor_line, md_state.cursor_col)
        set md_state.lines to md_norm.lines
        set md_state.ends_with_newline to md_norm.ends_with_newline
        set md_state.cursor_line to md_norm.cursor_line
        set md_state.cursor_col to md_norm.cursor_col
        give back md_state
    end

    to indent_line(il_state, il_prefix)
        import MarkdownParser
        import MarkdownHtml
        set il_prep to MarkdownEditor.prepare_edit_state(il_state)
        if il_prep.ok is no then
            give back MarkdownEditor.prepared_error_state(il_state, il_prep)
        end
        set il_state to MarkdownEditor.edit_working_state(il_prep.state)
        if is_text(il_prefix) is no or il_prefix is "" then
            give back il_state
        end
        set il_invalid to MarkdownEditor.text_invalid_code_multiline(il_prefix)
        if il_invalid is not "" then
            set il_state to MarkdownEditor.editor_error_state(il_state, MarkdownEditor.text_invalid_message(il_invalid), il_invalid)
            give back il_state
        end
        set il_prefix to MarkdownEditor.single_line(il_prefix)
        if il_prefix is "" then
            give back il_state
        end
        set il_current to il_state.lines[il_state.cursor_line]
        set il_new_line to il_prefix + il_current
        if MarkdownEditor.adjusted_bytes(il_prep.bytes, length(il_state.lines), length(il_state.lines), MarkdownEditor.line_bytes_or_limit(il_current), MarkdownEditor.line_bytes_or_limit(il_new_line)) > MAX_EDITOR_BYTES then
            set il_state to MarkdownEditor.editor_error_state(il_state, "Document is too large", "too_large")
            give back il_state
        end
        set il_state.lines to MarkdownEditor.replace_line(il_state.lines, il_state.cursor_line, il_new_line)
        set il_state.cursor_col to il_state.cursor_col + length(il_prefix)
        set il_norm to MarkdownEditor.normalize_newline_state(il_state.lines, il_state.ends_with_newline, il_state.cursor_line, il_state.cursor_col)
        set il_state.lines to il_norm.lines
        set il_state.ends_with_newline to il_norm.ends_with_newline
        set il_state.cursor_line to il_norm.cursor_line
        set il_state.cursor_col to il_norm.cursor_col
        set il_state.dirty to yes
        set il_state to MarkdownEditor.editor_success_state(il_state, "Indented line")
        give back il_state
    end

    to dedent_line(dl_state, dl_count)
        import MarkdownParser
        import MarkdownHtml
        set dl_prep to MarkdownEditor.prepare_edit_state(dl_state)
        if dl_prep.ok is no then
            give back MarkdownEditor.prepared_error_state(dl_state, dl_prep)
        end
        set dl_state to MarkdownEditor.edit_working_state(dl_prep.state)
        set dl_count_value to MarkdownEditor.finite_or_nothing(dl_count)
        if dl_count_value is nothing then
            give back dl_state
        end
        if dl_count_value <= 0 then
            give back dl_state
        end
        if dl_count_value > 100000 then
            set dl_count_value to 100000
        end
        set dl_limit to floor(dl_count_value)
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
            if MarkdownEditor.adjusted_bytes(dl_prep.bytes, length(dl_state.lines), length(dl_state.lines), MarkdownEditor.line_bytes_or_limit(dl_current), MarkdownEditor.line_bytes_or_limit(dl_rest)) > MAX_EDITOR_BYTES then
                set dl_state to MarkdownEditor.editor_error_state(dl_state, "Document is too large", "too_large")
                give back dl_state
            end
            set dl_state.lines to MarkdownEditor.replace_line(dl_state.lines, dl_state.cursor_line, dl_rest)
            set dl_state.cursor_col to dl_state.cursor_col - dl_removed
            if dl_state.cursor_col < 0 then
                set dl_state.cursor_col to 0
            end
            set dl_norm to MarkdownEditor.normalize_newline_state(dl_state.lines, dl_state.ends_with_newline, dl_state.cursor_line, dl_state.cursor_col)
            set dl_state.lines to dl_norm.lines
            set dl_state.ends_with_newline to dl_norm.ends_with_newline
            set dl_state.cursor_line to dl_norm.cursor_line
            set dl_state.cursor_col to dl_norm.cursor_col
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
        set tw_prep to MarkdownEditor.prepare_edit_state(tw_state)
        if tw_prep.ok is no then
            give back MarkdownEditor.prepared_error_state(tw_state, tw_prep)
        end
        set tw_state to MarkdownEditor.edit_working_state(tw_prep.state)
        set tw_output to []
        set tw_changed to no
        set tw_i to 0
        while tw_i < length(tw_state.lines)
            set tw_line to tw_state.lines[tw_i]
            set tw_trimmed to MarkdownEditor.trim_line_end(tw_line)
            if tw_trimmed is not tw_line then
                set tw_changed to yes
            end
            if tw_i is tw_state.cursor_line then
                if tw_state.cursor_col > length(tw_trimmed) then
                    set tw_state.cursor_col to length(tw_trimmed)
                end
            end
            append("tw_output", tw_trimmed)
            set tw_i to tw_i + 1
        end
        if tw_changed is yes then
            set tw_state.lines to tw_output
            set tw_state.dirty to yes
            set tw_state to MarkdownEditor.editor_success_state(tw_state, "Trimmed trailing whitespace")
        end
        set tw_norm to MarkdownEditor.normalize_newline_state(tw_state.lines, tw_state.ends_with_newline, tw_state.cursor_line, tw_state.cursor_col)
        set tw_state.lines to tw_norm.lines
        set tw_state.ends_with_newline to tw_norm.ends_with_newline
        set tw_state.cursor_line to tw_norm.cursor_line
        set tw_state.cursor_col to tw_norm.cursor_col
        give back tw_state
    end

    to find_matches_result(fm_state, fm_needle)
        import MarkdownParser
        import MarkdownHtml
        if is_text(fm_needle) is no then
            give back {ok: no, matches: [], error: "search query must be text", error_code: "invalid_text", truncated: no}
        end
        if fm_needle is "" then
            give back {ok: no, matches: [], error: "search query is empty", error_code: "empty_query", truncated: no}
        end
        if length(fm_needle) > MAX_EDITOR_BYTES then
            give back {ok: no, matches: [], error: "search query is too large", error_code: "too_large", truncated: no}
        end
        set fm_needle_invalid to MarkdownEditor.text_invalid_code(fm_needle)
        if fm_needle_invalid is not "" then
            give back {ok: no, matches: [], error: MarkdownEditor.text_invalid_message(fm_needle_invalid), error_code: fm_needle_invalid, truncated: no}
        end
        if is_record(fm_state) is no then
            give back {ok: no, matches: [], error: "invalid editor state", error_code: "invalid_state", truncated: no}
        end
        if type_of(fm_state.lines) is not "list" then
            give back {ok: no, matches: [], error: "invalid editor state", error_code: "invalid_state", truncated: no}
        end
        if length(fm_state.lines) > MAX_EDITOR_LINES then
            give back {ok: no, matches: [], error: "Document has too many lines", error_code: "too_many_lines", truncated: no}
        end
        // Validate the whole document before searching so malformed trailing
        // lines can never be hidden behind an early match limit. Legacy
        // non-text values are coerced line-by-line exactly as the historical
        // list API did; text corruption (NUL/invalid UTF-8) fails closed.
        set fm_total_bytes to 0
        for each fm_check_line in fm_state.lines
            set fm_checked to fm_check_line
            if is_text(fm_checked) is no then
                set fm_checked to MarkdownEditor.safe_text(fm_checked)
            end
            set fm_check_code to MarkdownEditor.text_invalid_code(fm_checked)
            if fm_check_code is not "" then
                give back {ok: no, matches: [], error: MarkdownEditor.text_invalid_message(fm_check_code), error_code: fm_check_code, truncated: no}
            end
            set fm_check_bytes to nothing
            try
                set fm_check_encoded to bytes.from_text(fm_checked)
                if bytes.text(fm_check_encoded) is not fm_checked then
                    set fm_check_bytes to nothing
                else
                    set fm_check_bytes to length(fm_check_encoded)
                end
            catch error
                set fm_check_bytes to nothing
            end
            if fm_check_bytes is nothing then
                give back {ok: no, matches: [], error: "content is not valid UTF-8 text", error_code: "invalid_utf8", truncated: no}
            end
            set fm_total_bytes to fm_total_bytes + fm_check_bytes
            if fm_total_bytes > MAX_EDITOR_BYTES then
                give back {ok: no, matches: [], error: "Document is too large", error_code: "too_large", truncated: no}
            end
        end
        if length(fm_state.lines) > 1 then
            set fm_total_bytes to fm_total_bytes + length(fm_state.lines) - 1
        end
        if fm_state.ends_with_newline is yes then
            set fm_total_bytes to fm_total_bytes + 1
        end
        if fm_total_bytes > MAX_EDITOR_BYTES then
            give back {ok: no, matches: [], error: "Document is too large", error_code: "too_large", truncated: no}
        end
        set fm_output to []
        set fm_truncated to no
        set fm_needle_len to length(fm_needle)
        // Keep the probe window at least as wide as the needle so every
        // non-matching step advances by the full search window instead of
        // repeatedly rescanning a huge needle in small fixed chunks.
        set fm_window to SEARCH_CHUNK_CHARS
        if fm_needle_len > fm_window then
            set fm_window to fm_needle_len
        end
        set fm_work to 0
        set fm_work_limit to MAX_EDITOR_BYTES * 4
        set fm_line_index to 0
        while fm_line_index < length(fm_state.lines) and fm_truncated is no
            set fm_line to fm_state.lines[fm_line_index]
            if is_text(fm_line) is no then
                set fm_line to MarkdownEditor.safe_text(fm_line)
            end
            set fm_total to length(fm_line)
            set fm_pos to 0
            while fm_pos + fm_needle_len <= fm_total and fm_truncated is no
                set fm_step to fm_total - fm_pos
                if fm_step > fm_window then
                    set fm_step to fm_window
                end
                set fm_probe to fm_step + fm_needle_len - 1
                if fm_probe > fm_total - fm_pos then
                    set fm_probe to fm_total - fm_pos
                end
                set fm_work to fm_work + fm_probe
                if fm_work > fm_work_limit then
                    give back {ok: no, matches: [], error: "search exceeded work budget", error_code: "work_exhausted", truncated: no}
                end
                set fm_chunk to MarkdownEditor.safe_slice(fm_line, fm_pos, fm_probe)
                set fm_found_rel to nothing
                try
                    set fm_found_rel to text.index_of(fm_chunk, fm_needle)
                catch error
                    give back {ok: no, matches: [], error: "cannot search document text", error_code: "invalid_text", truncated: no}
                end
                if fm_found_rel is nothing then
                    if fm_step < 1 then
                        set fm_step to 1
                    end
                    set fm_pos to fm_pos + fm_step
                else
                    if length(fm_output) >= MAX_SEARCH_MATCHES then
                        set fm_truncated to yes
                        break
                    end
                    set fm_found to fm_pos + fm_found_rel
                    append("fm_output", {line: fm_line_index, column: fm_found, text: fm_line})
                    set fm_pos to fm_found + fm_needle_len
                end
            end
            set fm_line_index to fm_line_index + 1
        end
        give back {ok: yes, matches: fm_output, error: "", error_code: "", truncated: fm_truncated}
    end

    to find_matches(fm_state, fm_needle)
        set fm_result to MarkdownEditor.find_matches_result(fm_state, fm_needle)
        if is_record(fm_result) is no then
            give back []
        end
        if type_of(fm_result.matches) is not "list" then
            give back []
        end
        give back fm_result.matches
    end

    to replace_all_text(ra_state, ra_needle, ra_replacement)
        import MarkdownParser
        import MarkdownHtml
        if is_record(ra_state) is no then
            set ra_fallback to MarkdownEditor.new_editor("", nothing)
            give back MarkdownEditor.editor_error_state(ra_fallback, MarkdownEditor.text_invalid_message("invalid_text"), "invalid_text")
        end
        set ra_raw_lines to nothing
        try
            set ra_raw_lines to ra_state.lines
        catch error
            set ra_raw_lines to nothing
        end
        if type_of(ra_raw_lines) is not "list" then
            set ra_bad to MarkdownEditor.copy_state_fields(ra_state, [""], 0, 0)
            give back MarkdownEditor.editor_error_state(ra_bad, MarkdownEditor.text_invalid_message("invalid_text"), "invalid_text")
        end
        // Validate dimensions, line shape, UTF-8 bytes and ends_with_newline
        // before text_of/text.count can allocate or scan an oversized state.
        set ra_prep to MarkdownEditor.prepare_edit_state(ra_state)
        if is_record(ra_prep) is no then
            set ra_bad to MarkdownEditor.copy_state_fields(ra_state, [""], 0, 0)
            give back MarkdownEditor.editor_error_state(ra_bad, MarkdownEditor.text_invalid_message("invalid_text"), "invalid_text")
        end
        if ra_prep.ok is no then
            give back MarkdownEditor.prepared_error_state(ra_state, ra_prep)
        end
        // Work on a cloned state so failures and replacements never mutate
        // the caller's record or its line list.
        set ra_state to MarkdownEditor.copy_state_fields(ra_prep.state, ra_prep.state.lines, ra_prep.state.cursor_line, ra_prep.state.cursor_col)
        if is_text(ra_needle) is no or ra_needle is "" then
            set ra_state to MarkdownEditor.editor_notice_state(ra_state, "Nothing to replace", "nothing_to_replace")
            give back ra_state
        end
        if is_text(ra_replacement) is no then
            set ra_state to MarkdownEditor.editor_error_state(ra_state, "Replacement must be text", "invalid_replacement")
            give back ra_state
        end
        set ra_needle_invalid to MarkdownEditor.text_invalid_code(ra_needle)
        if ra_needle_invalid is not "" then
            set ra_state to MarkdownEditor.editor_error_state(ra_state, MarkdownEditor.text_invalid_message(ra_needle_invalid), ra_needle_invalid)
            give back ra_state
        end
        set ra_replacement_invalid to MarkdownEditor.text_invalid_code_multiline(ra_replacement)
        if ra_replacement_invalid is not "" then
            set ra_replacement_message to MarkdownEditor.text_invalid_message(ra_replacement_invalid)
            if ra_replacement_invalid is "too_large" then
                set ra_replacement_message to "Replacement result is too large"
            end
            set ra_state to MarkdownEditor.editor_error_state(ra_state, ra_replacement_message, ra_replacement_invalid)
            give back ra_state
        end
        set ra_source to MarkdownEditor.text_of(ra_state)
        set ra_source_invalid to MarkdownEditor.state_lines_invalid_code(ra_state)
        if ra_source_invalid is not "" then
            set ra_state to MarkdownEditor.editor_error_state(ra_state, MarkdownEditor.text_invalid_message(ra_source_invalid), ra_source_invalid)
            give back ra_state
        end
        set ra_count_value to nothing
        try
            set ra_count_value to text.count(ra_source, ra_needle)
        catch error
            set ra_count_value to nothing
        end
        if ra_count_value is nothing or is_number(ra_count_value) is no then
            set ra_state to MarkdownEditor.editor_error_state(ra_state, "cannot count document matches", "invalid_text")
            give back ra_state
        end
        set ra_count to floor(ra_count_value)
        if ra_count <= 0 then
            set ra_state to MarkdownEditor.editor_notice_state(ra_state, "No matches found", "no_matches")
            give back ra_state
        end
        if ra_count > MAX_REPLACE_MATCHES then
            set ra_state to MarkdownEditor.editor_error_state(ra_state, "Replacement has too many matches", "too_large")
            give back ra_state
        end
        set ra_source_bytes to 0
        set ra_needle_bytes to 0
        set ra_replacement_bytes to 0
        try
            set ra_source_bytes to length(bytes.from_text(ra_source))
            set ra_needle_bytes to length(bytes.from_text(ra_needle))
            set ra_replacement_bytes to length(bytes.from_text(ra_replacement))
        catch error
            set ra_state to MarkdownEditor.editor_error_state(ra_state, "content is not valid UTF-8 text", "invalid_utf8")
            give back ra_state
        end
        // Bound every intermediate before multiplying so float precision can
        // never turn an oversized replacement into a small/negative total.
        if ra_count > MAX_EDITOR_BYTES or ra_replacement_bytes > MAX_EDITOR_BYTES or ra_needle_bytes > MAX_EDITOR_BYTES then
            set ra_state to MarkdownEditor.editor_error_state(ra_state, "Replacement result is too large", "too_large")
            give back ra_state
        end
        set ra_output_bytes to ra_source_bytes
        if ra_replacement_bytes >= ra_needle_bytes then
            set ra_growth to ra_replacement_bytes - ra_needle_bytes
            if ra_growth > 0 then
                if ra_growth > 0 and ra_count > floor((MAX_EDITOR_BYTES - ra_source_bytes) / ra_growth) then
                    set ra_state to MarkdownEditor.editor_error_state(ra_state, "Replacement result is too large", "too_large")
                    give back ra_state
                end
                set ra_output_bytes to ra_source_bytes + ra_count * ra_growth
            end
        else
            set ra_shrink to ra_needle_bytes - ra_replacement_bytes
            if ra_count * ra_shrink > ra_source_bytes then
                set ra_output_bytes to 0
            else
                set ra_output_bytes to ra_source_bytes - ra_count * ra_shrink
            end
        end
        if ra_output_bytes > MAX_EDITOR_BYTES then
            set ra_state to MarkdownEditor.editor_error_state(ra_state, "Replacement result is too large", "too_large")
            give back ra_state
        end
        set ra_parts to []
        try
            set ra_parts to text.split(ra_source, ra_needle)
        catch error
            set ra_state to MarkdownEditor.editor_error_state(ra_state, "cannot split document text", "invalid_text")
            give back ra_state
        end
        if length(ra_parts) - 1 is not ra_count then
            set ra_state to MarkdownEditor.editor_error_state(ra_state, "cannot split document text", "invalid_text")
            give back ra_state
        end
        set ra_output to ""
        try
            set ra_output to join(ra_parts, ra_replacement)
        catch error
            set ra_state to MarkdownEditor.editor_error_state(ra_state, "cannot build replacement text", "invalid_text")
            give back ra_state
        end
        set ra_ends_with_newline to MarkdownEditor.text_ends_with_newline(ra_output)
        set ra_state to MarkdownEditor.replace_text(ra_state, ra_output)
        if ra_state.ok is no then
            give back ra_state
        end
        set ra_state.ends_with_newline to ra_ends_with_newline
        set ra_state to MarkdownEditor.editor_success_state(ra_state, "Replaced " + to_text(ra_count) + " occurrence(s)")
        give back ra_state
    end

    to replace_all_text_result(ra_state, ra_needle, ra_replacement)
        import MarkdownParser
        import MarkdownHtml
        set ra_next to MarkdownEditor.replace_all_text(ra_state, ra_needle, ra_replacement)
        if is_record(ra_next) is no then
            give back {ok: no, state: MarkdownEditor.new_editor("", nothing), error: "replace failed", error_code: "invalid_state"}
        end
        set ra_code to ""
        if is_text(ra_next.error_code) is yes then
            set ra_code to ra_next.error_code
        end
        set ra_ok to yes
        if ra_next.ok is no then
            set ra_ok to no
        end
        if ra_code is not "" and ra_code is not "no_matches" and ra_code is not "nothing_to_replace" then
            set ra_ok to no
        end
        if ra_ok is no then
            give back {ok: no, state: ra_next, error: MarkdownEditor.safe_text(ra_next.message), error_code: ra_code}
        end
        give back {ok: yes, state: ra_next, error: "", error_code: ra_code}
    end

    to save_temporary_path(st_path)
        import MarkdownParser
        import MarkdownHtml
        import MarkdownStore
        if is_text(st_path) is no then
            give back nothing
        end
        if trim(st_path) is "" then
            give back nothing
        end
        // Unpredictable token plus lstat (not exists/follow) so a dangling
        // symlink cannot masquerade as an available temporary name.
        set st_token to MarkdownStore.fresh_token(MarkdownStore.current_pid())
        if is_text(st_token) is no then
            give back nothing
        end
        if trim(st_token) is "" then
            give back nothing
        end
        set st_base to st_path + ".tmp." + st_token
        set st_candidate to st_base
        set st_attempt to 0
        while MarkdownStore.lstat_safe(st_candidate) is not nothing and st_attempt < 100
            set st_attempt to st_attempt + 1
            set st_candidate to st_base + "-" + to_text(st_attempt)
        end
        if MarkdownStore.lstat_safe(st_candidate) is not nothing then
            give back nothing
        end
        give back st_candidate
    end

    to delete_quiet(dq_path)
        import MarkdownParser
        import MarkdownHtml
        import MarkdownStore
        if is_text(dq_path) is no then
            give back nothing
        end
        if trim(dq_path) is "" then
            give back nothing
        end
        MarkdownStore.anchored_remove_path(dq_path)
        give back nothing
    end

    to open_line_below(f26_state, f26_value)
        import MarkdownParser
        import MarkdownHtml
        set f26_prep to MarkdownEditor.prepare_edit_state(f26_state)
        if f26_prep.ok is no then
            give back MarkdownEditor.prepared_error_state(f26_state, f26_prep)
        end
        give back MarkdownEditor.insert_adjacent_line(f26_prep.state, f26_prep.bytes, f26_value, yes, "Opened line below")
    end

    to open_line_above(f27_state, f27_value)
        import MarkdownParser
        import MarkdownHtml
        set f27_prep to MarkdownEditor.prepare_edit_state(f27_state)
        if f27_prep.ok is no then
            give back MarkdownEditor.prepared_error_state(f27_state, f27_prep)
        end
        give back MarkdownEditor.insert_adjacent_line(f27_prep.state, f27_prep.bytes, f27_value, no, "Opened line above")
    end

    to set_current_line(f28_state, f28_value)
        import MarkdownParser
        import MarkdownHtml
        set f28_prep to MarkdownEditor.prepare_edit_state(f28_state)
        if f28_prep.ok is no then
            give back MarkdownEditor.prepared_error_state(f28_state, f28_prep)
        end
        set f28_state to MarkdownEditor.edit_working_state(f28_prep.state)
        if is_text(f28_value) is no then
            set f28_value to MarkdownEditor.safe_text(f28_value)
        end
        set f28_invalid to MarkdownEditor.text_invalid_code_multiline(f28_value)
        if f28_invalid is not "" then
            set f28_state to MarkdownEditor.editor_error_state(f28_state, MarkdownEditor.text_invalid_message(f28_invalid), f28_invalid)
            give back f28_state
        end
        set f28_clean to MarkdownEditor.single_line(f28_value)
        set f28_current to f28_state.lines[f28_state.cursor_line]
        if MarkdownEditor.adjusted_bytes(f28_prep.bytes, length(f28_state.lines), length(f28_state.lines), MarkdownEditor.line_bytes_or_limit(f28_current), MarkdownEditor.line_bytes_or_limit(f28_clean)) > MAX_EDITOR_BYTES then
            set f28_state to MarkdownEditor.editor_error_state(f28_state, "Document is too large", "too_large")
            give back f28_state
        end
        set f28_state.lines to MarkdownEditor.replace_line(f28_state.lines, f28_state.cursor_line, f28_clean)
        if f28_state.cursor_col > length(f28_clean) then
            set f28_state.cursor_col to length(f28_clean)
        end
        set f28_norm to MarkdownEditor.normalize_newline_state(f28_state.lines, f28_state.ends_with_newline, f28_state.cursor_line, f28_state.cursor_col)
        set f28_state.lines to f28_norm.lines
        set f28_state.ends_with_newline to f28_norm.ends_with_newline
        set f28_state.cursor_line to f28_norm.cursor_line
        set f28_state.cursor_col to f28_norm.cursor_col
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
        else
            set f29_lines_raw to nothing
            try
                set f29_lines_raw to f29_state.lines
            catch error
                set f29_lines_raw to nothing
            end
            if type_of(f29_lines_raw) is not "list" then
                set f29_bad to MarkdownEditor.copy_state_fields(f29_state, [""], 0, 0)
                give back MarkdownEditor.editor_error_state(f29_bad, MarkdownEditor.text_invalid_message("invalid_text"), "invalid_text")
            end
            set f29_cl to MarkdownEditor.safe_state_cursor(f29_state.cursor_line)
            set f29_cc to MarkdownEditor.safe_state_cursor(f29_state.cursor_col)
            set f29_state to MarkdownEditor.copy_state_fields(f29_state, f29_lines_raw, f29_cl, f29_cc)
        end
        set f29_state_invalid to MarkdownEditor.state_lines_invalid_code(f29_state)
        if f29_state_invalid is not "" then
            set f29_state to MarkdownEditor.editor_error_state(f29_state, MarkdownEditor.text_invalid_message(f29_state_invalid), f29_state_invalid)
            give back f29_state
        end
        if is_text(f29_value) is no then
            set f29_value to MarkdownEditor.safe_text(f29_value)
        end
        if length(f29_value) > MAX_EDITOR_BYTES then
            set f29_state to MarkdownEditor.editor_error_state(f29_state, "Document is too large", "too_large")
            give back f29_state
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
        if MarkdownParser.line_count(f29_normalized) > MAX_EDITOR_LINES then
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
        if MarkdownStore.paths_same_target(f31_state.path, f31_target) is yes then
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

    to editor_html_result(f34_state, f34_title)
        import MarkdownParser
        import MarkdownHtml
        if is_record(f34_state) is no then
            set f34_state to MarkdownEditor.new_editor("", nothing)
        end
        set f34_page_title to f34_title
        if f34_page_title is nothing then
            set f34_page_title to f34_state.path
        end
        give back MarkdownHtml.render_document_result(MarkdownEditor.editor_document(f34_state), f34_page_title)
    end

    export all
end
