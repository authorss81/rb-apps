module MarkdownInline

    // Reentrant state is held inside a closure captured by a module constant.
    // Every state transition is applied atomically inside one closure call, so
    // nested or interleaved frames cannot lose updates or deadlock.
    to mi_state_new()
        set mist to {
            work_depth: 0,
            work_used: 0,
            work_limit: 0,
            work_failed: no,
            work_orphan_failed: no,
            render_depth: 0,
            render_used: 0,
            render_limit: 0,
            render_failed: no,
            render_orphan_failed: no,
            validated_depth: 0
        }
        give back to(op, a)
            if op is 1 then
                give back mist.work_depth
            end
            if op is 2 then
                give back mist.work_used
            end
            if op is 3 then
                give back mist.work_limit
            end
            if op is 4 then
                if mist.work_depth > 0 then
                    give back mist.work_failed
                end
                give back mist.work_orphan_failed
            end
            if op is 5 then
                give back a
            end
            if op is 6 then
                give back mist.render_depth
            end
            if op is 7 then
                give back mist.render_used
            end
            if op is 8 then
                give back mist.render_limit
            end
            if op is 9 then
                if mist.render_depth > 0 then
                    give back mist.render_failed
                end
                give back mist.render_orphan_failed
            end
            if op is 10 then
                give back mist.validated_depth
            end
            if op is 11 then
                if mist.work_depth <= 0 then
                    set mist.work_depth to 0
                    set mist.work_used to 0
                    set mist.work_limit to a
                    set mist.work_failed to no
                    set mist.work_orphan_failed to no
                end
                set mist.work_depth to mist.work_depth + 1
                give back 0
            end
            if op is 12 then
                if mist.work_depth > 0 then
                    set mist.work_depth to mist.work_depth - 1
                end
                if mist.work_depth <= 0 then
                    set mist.work_depth to 0
                    set mist.work_used to 0
                    set mist.work_limit to 0
                    set mist.work_failed to no
                    set mist.work_orphan_failed to no
                end
                give back 0
            end
            if op is 13 then
                if mist.work_depth <= 0 then
                    set mist.work_orphan_failed to yes
                    give back no
                end
                if mist.work_limit <= 0 then
                    set mist.work_used to mist.work_limit + 1
                    set mist.work_failed to yes
                    give back no
                end
                if mist.work_failed is yes then
                    give back no
                end
                if is_number(a) is no then
                    set mist.work_failed to yes
                    set mist.work_used to mist.work_limit + 1
                    give back no
                end
                if a is not a or a < 1 or a > 9007199254740991 or a < -9007199254740991 or floor(a) is not a then
                    set mist.work_failed to yes
                    set mist.work_used to mist.work_limit + 1
                    give back no
                end
                set add to floor(a)
                if add < 1 or add > mist.work_limit or mist.work_used > mist.work_limit - add then
                    set mist.work_used to mist.work_limit + 1
                    set mist.work_failed to yes
                    give back no
                end
                set mist.work_used to mist.work_used + add
                give back yes
            end
            if op is 14 then
                if mist.render_depth <= 0 then
                    set mist.render_depth to 0
                    set mist.render_used to 0
                    set mist.render_limit to a
                    set mist.render_failed to no
                    set mist.render_orphan_failed to no
                end
                set mist.render_depth to mist.render_depth + 1
                give back 0
            end
            if op is 15 then
                if mist.render_depth > 0 then
                    set mist.render_depth to mist.render_depth - 1
                end
                if mist.render_depth <= 0 then
                    set mist.render_depth to 0
                    set mist.render_used to 0
                    set mist.render_limit to 0
                    set mist.render_failed to no
                    set mist.render_orphan_failed to no
                end
                give back 0
            end
            if op is 16 then
                if mist.render_depth <= 0 then
                    set mist.render_orphan_failed to yes
                    give back no
                end
                if mist.render_limit <= 0 then
                    set mist.render_used to mist.render_limit + 1
                    set mist.render_failed to yes
                    give back no
                end
                if mist.render_failed is yes then
                    give back no
                end
                if is_number(a) is no then
                    set mist.render_used to mist.render_limit + 1
                    set mist.render_failed to yes
                    give back no
                end
                if a is not a or a < 1 or a > 9007199254740991 or a < -9007199254740991 or floor(a) is not a then
                    set mist.render_used to mist.render_limit + 1
                    set mist.render_failed to yes
                    give back no
                end
                set add to floor(a)
                if add < 1 or add > mist.render_limit or mist.render_used > mist.render_limit - add then
                    set mist.render_used to mist.render_limit + 1
                    set mist.render_failed to yes
                    give back no
                end
                set mist.render_used to mist.render_used + add
                give back yes
            end
            if op is 17 then
                if mist.render_depth > 0 then
                    set mist.render_failed to yes
                else
                    set mist.render_orphan_failed to yes
                end
                give back 0
            end
            if op is 18 then
                set mist.validated_depth to mist.validated_depth + 1
                give back 0
            end
            if op is 19 then
                if mist.validated_depth > 0 then
                    set mist.validated_depth to mist.validated_depth - 1
                end
                give back 0
            end
            give back 0
        end
    end

    constant MI_STATE to mi_state_new()

    to mi_state_work_depth_get()
        give back MI_STATE(1, 0)
    end
    to mi_state_work_used_get()
        give back MI_STATE(2, 0)
    end
    to mi_state_work_limit_get()
        give back MI_STATE(3, 0)
    end
    to mi_state_work_failed_get()
        give back MI_STATE(4, 0)
    end
    to mi_state_validated_source_depth_get()
        give back MI_STATE(10, 0)
    end
    to mi_state_render_depth_get()
        give back MI_STATE(6, 0)
    end
    to mi_state_render_used_get()
        give back MI_STATE(7, 0)
    end
    to mi_state_render_limit_get()
        give back MI_STATE(8, 0)
    end
    to mi_state_render_failed_get()
        give back MI_STATE(9, 0)
    end

    constant MAX_EMPHASIS_DEPTH to 64
    constant MI_INLINE_CONTROL_PATTERN to "[\u0000-\u001f\u007f-\u009f\u00ad\u061c\u180e\u200b-\u200f\u2028\u2029\u202a-\u202e\u2060-\u206f\ufeff]"
    constant MI_HTML_CONTROL_PATTERN to "[\u0000-\u0008\u000b-\u001f\u007f-\u009f\u00ad\u061c\u180e\u200b-\u200f\u2028\u2029\u202a-\u202e\u2060-\u206f\ufeff]"
    constant MI_INLINE_SPECIAL_PATTERN to "[\\\\<!`~*_\\[]"
    constant INLINE_RUN_CHUNK to 4096
    constant INLINE_SEARCH_CHUNK to 128
    constant MAX_INLINE_WORK to 8000
    constant MAX_BACKTICK_INDEX_ENTRIES to 4096
    constant MAX_INLINE_BYTES to 16777216
    constant MAX_RENDER_DEPTH to 128
    constant MAX_RENDER_NODES to 200000
    constant MAX_RENDER_CHARS to 16777216
    constant MAX_URL_CHARS to 262144
    constant WORK_EXHAUSTED to "work_exhausted"
    constant MAX_CODE_SCAN_STEPS to 1048576


    to work_failed()
        give back MarkdownInline.mi_state_work_failed_get()
    end

    to work_active()
        give back MarkdownInline.mi_state_work_depth_get() > 0 and MarkdownInline.mi_state_work_limit_get() > 0
    end

    // Reject NaN, +/-Infinity and any non-finite or unsafe-magnitude limit
    // before floor(); callers fail closed rather than running unbounded.
    to bounded_limit_value(bl_value)
        if is_number(bl_value) is no then
            give back 0
        end
        if bl_value is not bl_value then
            give back 0
        end
        if bl_value <= 0 or bl_value > 9007199254740991 then
            give back 0
        end
        give back floor(bl_value)
    end

    to work_begin(wb_limit)
        MI_STATE(11, MarkdownInline.bounded_limit_value(wb_limit))
    end

    to work_end()
        MI_STATE(12, 0)
    end

    to work_charge(wc_cost)
        give back MI_STATE(13, wc_cost)
    end

    to render_begin(rb_limit)
        MI_STATE(14, MarkdownInline.bounded_limit_value(rb_limit))
    end

    to render_end()
        MI_STATE(15, 0)
    end

    to render_active()
        give back MarkdownInline.mi_state_render_depth_get() > 0
    end

    to render_default_limit()
        give back MAX_RENDER_NODES
    end

    to render_failed()
        give back MarkdownInline.mi_state_render_failed_get()
    end

    to render_mark_failed()
        MI_STATE(17, 0)
    end

    to render_charge(rc_cost)
        give back MI_STATE(16, rc_cost)
    end

    to buffer_append(ba_buffer, ba_text)
        if type_of(ba_buffer) is not "list" then
            set ba_buffer to []
        end
        if is_text(ba_text) is no or ba_text is "" then
            give back ba_buffer
        end
        append("ba_buffer", ba_text)
        give back ba_buffer
    end

    to utf8_bounded_code(ub_value, ub_limit)
        if is_text(ub_value) is no then
            give back "invalid_utf8"
        end
        if is_number(ub_limit) is no then
            give back "too_large"
        end
        if ub_limit is not ub_limit then
            give back "too_large"
        end
        if ub_limit < 0 then
            give back "too_large"
        end
        if ub_limit > 9007199254740991 then
            set ub_limit to 9007199254740991
        end
        set ub_limit to floor(ub_limit)
        set ub_total_chars to length(ub_value)
        // Every valid UTF-8 character costs at least one byte, so reject
        // oversized text by character count before converting any bytes.
        if ub_total_chars > ub_limit then
            give back "too_large"
        end
        // ASCII is always valid UTF-8 and exactly one byte per character.
        try
            if regex.is_match(ub_value, "[^\u0000-\u007f]") is no then
                give back ""
            end
        catch error
        end
        set ub_offset to 0
        set ub_bytes to 0
        while ub_offset < ub_total_chars
            set ub_take to ub_total_chars - ub_offset
            if ub_take > INLINE_RUN_CHUNK then
                set ub_take to INLINE_RUN_CHUNK
            end
            set ub_chunk to text.slice(ub_value, ub_offset, ub_take)
            set ub_encoded to nothing
            try
                set ub_encoded to bytes.from_text(ub_chunk)
            catch error
                give back "invalid_utf8"
            end
            if ub_encoded is nothing then
                give back "invalid_utf8"
            end
            try
                if bytes.text(ub_encoded) is not ub_chunk then
                    give back "invalid_utf8"
                end
            catch error
                give back "invalid_utf8"
            end
            set ub_bytes to ub_bytes + length(ub_encoded)
            if ub_bytes > ub_limit then
                give back "too_large"
            end
            set ub_offset to ub_offset + ub_take
        end
        give back ""
    end

    to inline_input_code(iv_value)
        if is_text(iv_value) is no then
            give back "invalid_text"
        end
        set iv_code to MarkdownInline.utf8_bounded_code(iv_value, MAX_INLINE_BYTES)
        if iv_code is not "" then
            give back iv_code
        end
        if text.index_of(iv_value, bytes.text([0])) is not nothing then
            give back "nul"
        end
        give back ""
    end

    to inline_input_message(im_code)
        if im_code is "invalid_text" then
            give back "inline input must be text"
        end
        if im_code is "invalid_utf8" then
            give back "inline input is not valid UTF-8"
        end
        if im_code is "too_large" then
            give back "inline input is too large"
        end
        if im_code is "nul" then
            give back "inline input contains NUL bytes"
        end
        if im_code is "work_exhausted" then
            give back "inline parse exceeded its work budget"
        end
        give back "inline input is invalid"
    end

    to inline_input_valid(iv_value)
        give back MarkdownInline.inline_input_code(iv_value) is ""
    end

    to inline_validation_held()
        give back MarkdownInline.mi_state_validated_source_depth_get() > 0
    end

    to inline_validation_enter()
        MI_STATE(18, 0)
    end

    to inline_validation_leave()
        MI_STATE(19, 0)
    end

    to inline_validate_source_charged(iv_source)
        if is_text(iv_source) is no then
            give back no
        end
        if MarkdownInline.work_active() is yes then
            if length(iv_source) > 0 then
                if MarkdownInline.work_charge(length(iv_source)) is no then
                    give back no
                end
            end
        end
        give back MarkdownInline.inline_input_valid(iv_source)
    end

    // Hot-path scanners run many times on the same already-validated source.
    // Avoid re-validating/re-encoding the whole source on every scan; charge
    // validation work for direct exported calls that have no parse context.
    to inline_search_precheck(spt_haystack, spt_needle)
        if MarkdownInline.mi_state_validated_source_depth_get() > 0 then
            if MarkdownInline.search_text_code(spt_needle) is not "" then
                give back "invalid"
            end
            give back ""
        end
        if MarkdownInline.work_active() is yes then
            set spt_cost to length(spt_haystack) + length(spt_needle)
            if spt_cost > 0 then
                if MarkdownInline.work_charge(spt_cost) is no then
                    give back WORK_EXHAUSTED
                end
            end
        end
        if MarkdownInline.search_text_code(spt_haystack) is not "" or MarkdownInline.search_text_code(spt_needle) is not "" then
            give back "invalid"
        end
        give back ""
    end

    to inline_run_end(ir_source, ir_start, ir_total)
        if is_text(ir_source) is no then
            give back ir_start
        end
        set ir_cursor to ir_start + 1
        if ir_cursor >= ir_total then
            give back ir_total
        end
        set ir_probe to 0
        while ir_cursor < ir_total and ir_probe < 8
            set ir_next_ch to MarkdownInline.safe_slice(ir_source, ir_cursor, 1)
            if regex.is_match(ir_next_ch, MI_INLINE_SPECIAL_PATTERN) then
                give back ir_cursor
            end
            set ir_cursor to ir_cursor + 1
            set ir_probe to ir_probe + 1
        end
        while ir_cursor < ir_total
            set ir_take to ir_total - ir_cursor
            if ir_take > INLINE_RUN_CHUNK then
                set ir_take to INLINE_RUN_CHUNK
            end
            set ir_chunk to MarkdownInline.safe_slice(ir_source, ir_cursor, ir_take)
            set ir_match to regex.match(ir_chunk, MI_INLINE_SPECIAL_PATTERN)
            if ir_match is nothing then
                set ir_cursor to ir_cursor + ir_take
            else
                // Regex engines may report spans in bytes while Redblue string
                // slicing and length are character-indexed. Never reuse the
                // engine offset directly: scan the matched chunk character by
                // character (at most one chunk's worth, so total work stays
                // linear) to locate the first special character exactly.
                set ir_scan to 0
                set ir_chunk_len to length(ir_chunk)
                while ir_scan < ir_chunk_len
                    set ir_scan_ch to MarkdownInline.safe_slice(ir_chunk, ir_scan, 1)
                    if regex.is_match(ir_scan_ch, MI_INLINE_SPECIAL_PATTERN) then
                        give back ir_cursor + ir_scan
                    end
                    set ir_scan to ir_scan + 1
                end
                set ir_cursor to ir_cursor + ir_take
            end
        end
        give back ir_total
    end

    to text_or_empty(te_value)
        if is_text(te_value) is yes then
            give back te_value
        end
        if te_value is nothing then
            give back ""
        end
        try
            give back to_text(te_value)
        catch error
            give back ""
        end
    end

    to byte_size_fail_closed(bs_value)
        if is_text(bs_value) is no then
            give back MAX_RENDER_CHARS + 1
        end
        // Reject oversized character counts before UTF-8 byte conversion.
        if length(bs_value) > MAX_RENDER_CHARS then
            give back MAX_RENDER_CHARS + 1
        end
        try
            if regex.is_match(bs_value, "[^\u0000-\u007f]") is no then
                give back length(bs_value)
            end
        catch error
        end
        try
            set bs_encoded to bytes.from_text(bs_value)
            if bytes.text(bs_encoded) is not bs_value then
                give back MAX_RENDER_CHARS + 1
            end
            give back length(bs_encoded)
        catch error
            give back MAX_RENDER_CHARS + 1
        end
    end

    to escaped_byte_upper_bound(eb_value)
        set eb_bytes to MarkdownInline.byte_size_fail_closed(eb_value)
        if eb_bytes > MAX_RENDER_CHARS then
            give back MAX_RENDER_CHARS + 1
        end
        try
            set eb_extra to 4 * text.count(eb_value, "&")
            set eb_extra to eb_extra + 3 * text.count(eb_value, "<")
            set eb_extra to eb_extra + 3 * text.count(eb_value, ">")
            set eb_extra to eb_extra + 5 * text.count(eb_value, "\"")
            set eb_extra to eb_extra + 4 * text.count(eb_value, "'")
            give back eb_bytes + eb_extra
        catch error
            give back MAX_RENDER_CHARS + 1
        end
    end

    to safe_slice(f0_value, f0_start, f0_count)
        if is_text(f0_value) is no then
            give back ""
        end
        if is_number(f0_start) is no or is_number(f0_count) is no then
            give back ""
        end
        if f0_start is not f0_start or f0_count is not f0_count then
            give back ""
        end
        if f0_start > 9007199254740991 or f0_start < -9007199254740991 then
            give back ""
        end
        if f0_count > 9007199254740991 or f0_count < -9007199254740991 then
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

    to search_text_code(stc_value)
        if is_text(stc_value) is no then
            give back "invalid_text"
        end
        set stc_utf8 to MarkdownInline.utf8_bounded_code(stc_value, MAX_INLINE_BYTES)
        if stc_utf8 is not "" then
            give back stc_utf8
        end
        try
            if text.index_of(stc_value, bytes.text([0])) is not nothing then
                give back "nul"
            end
        catch error
            give back "invalid_utf8"
        end
        give back ""
    end

    to inline_default_work_limit(il_value)
        set il_limit to MAX_INLINE_WORK
        if is_text(il_value) is yes then
            set il_len to length(il_value)
            if il_len > 67108864 then
                give back 268435456
            end
            set il_limit to il_len * 4 + MAX_INLINE_WORK
            if il_limit > 268435456 then
                set il_limit to 268435456
            end
        end
        give back il_limit
    end

    to inline_link_work_limit(il_value)
        set il_limit to 131072
        if is_text(il_value) is yes then
            set il_len to length(il_value)
            if il_len > 16000000 then
                give back 268435456
            end
            set il_limit to il_len * 16 + 131072
            if il_limit > 268435456 then
                set il_limit to 268435456
            end
        end
        give back il_limit
    end

    to find_from(f1_haystack, f1_needle, f1_start)
        MarkdownInline.work_begin(MarkdownInline.inline_default_work_limit(f1_haystack))
        set f1_result to nothing
        try
            set f1_result to MarkdownInline.find_from_inner(f1_haystack, f1_needle, f1_start)
        finally
            MarkdownInline.work_end()
        end
        give back f1_result
    end

    to find_from_inner(f1_haystack, f1_needle, f1_start)
        if is_text(f1_haystack) is no or is_text(f1_needle) is no then
            give back nothing
        end
        if f1_needle is "" then
            give back nothing
        end
        if MarkdownInline.work_active() is no then
            MarkdownInline.work_begin(MarkdownInline.inline_default_work_limit(f1_haystack))
            set f1_inner_result to nothing
            try
                set f1_inner_result to MarkdownInline.find_from_inner(f1_haystack, f1_needle, f1_start)
            finally
                MarkdownInline.work_end()
            end
            give back f1_inner_result
        end
        set f1_precheck to MarkdownInline.inline_search_precheck(f1_haystack, f1_needle)
        if f1_precheck is WORK_EXHAUSTED then
            give back WORK_EXHAUSTED
        end
        if f1_precheck is not "" then
            give back nothing
        end
        if is_number(f1_start) is no then
            give back nothing
        end
        if f1_start is not f1_start then
            give back nothing
        end
        if f1_start > 9007199254740991 or f1_start < -9007199254740991 then
            give back nothing
        end
        set f1_start to floor(f1_start)
        if f1_start < 0 then
            set f1_start to 0
        end
        if f1_start >= length(f1_haystack) then
            give back nothing
        end
        give back MarkdownInline.find_from_scan(f1_haystack, f1_needle, f1_start)
    end

    to find_from_scan(f1_haystack, f1_needle, f1_start)
        if is_text(f1_haystack) is no or is_text(f1_needle) is no or f1_needle is "" then
            give back nothing
        end
        if is_number(f1_start) is no then
            give back nothing
        end
        if f1_start is not f1_start then
            give back nothing
        end
        if f1_start > 9007199254740991 or f1_start < -9007199254740991 then
            give back nothing
        end
        set f1_start to floor(f1_start)
        if f1_start < 0 then
            set f1_start to 0
        end
        set f1_total to length(f1_haystack)
        if f1_start >= f1_total then
            give back nothing
        end
        set f1_needle_len to length(f1_needle)
        set f1_window to INLINE_SEARCH_CHUNK
        if f1_needle_len > f1_window then
            set f1_window to f1_needle_len
        end
        set f1_pos to f1_start
        while f1_pos < f1_total
            if MarkdownInline.work_failed() is yes then
                give back WORK_EXHAUSTED
            end
            set f1_step to f1_total - f1_pos
            if f1_step > f1_window then
                set f1_step to f1_window
            end
            set f1_probe_len to f1_step + f1_needle_len - 1
            if f1_probe_len > f1_total - f1_pos then
                set f1_probe_len to f1_total - f1_pos
            end
            // Charge the full probe window actually scanned, including the
            // needle overlap, so a hostile needle cannot underpay the budget.
            if f1_probe_len > 0 then
                if MarkdownInline.work_charge(f1_probe_len) is no then
                    give back WORK_EXHAUSTED
                end
            end
            try
                set f1_chunk to MarkdownInline.safe_slice(f1_haystack, f1_pos, f1_probe_len)
                set f1_found to text.index_of(f1_chunk, f1_needle)
            catch error
                if MarkdownInline.work_failed() is yes then
                    give back WORK_EXHAUSTED
                end
                give back nothing
            end
            if f1_found is not nothing then
                give back f1_pos + f1_found
            end
            if f1_step < 1 then
                give back nothing
            end
            set f1_pos to f1_pos + f1_step
        end
        give back nothing
    end

    to is_escaped_at(f1_source, f1_index)
        MarkdownInline.work_begin(MAX_INLINE_WORK)
        try
            give back MarkdownInline.is_escaped_at_inner(f1_source, f1_index)
        finally
            MarkdownInline.work_end()
        end
    end

    to is_escaped_at_inner(f1_source, f1_index)
        if is_text(f1_source) is no then
            give back no
        end
        if is_number(f1_index) is no then
            give back no
        end
        if f1_index is not f1_index then
            give back no
        end
        if f1_index > 9007199254740991 or f1_index < -9007199254740991 then
            give back no
        end
        set f1_index to floor(f1_index)
        if f1_index <= 0 then
            give back no
        end
        if MarkdownInline.work_failed() is yes then
            give back yes
        end
        set ie_odd to no
        set ie_i to f1_index - 1
        while ie_i >= 0 and MarkdownInline.safe_slice(f1_source, ie_i, 1) is "\\"
            if MarkdownInline.work_charge(1) is no then
                give back yes
            end
            if ie_odd is yes then
                set ie_odd to no
            else
                set ie_odd to yes
            end
            set ie_i to ie_i - 1
        end
        if MarkdownInline.work_failed() is yes then
            give back yes
        end
        give back ie_odd
    end

    to find_unescaped(f1_haystack, f1_needle, f1_start)
        MarkdownInline.work_begin(MarkdownInline.inline_default_work_limit(f1_haystack))
        set f1_result to nothing
        try
            set f1_result to MarkdownInline.find_unescaped_inner(f1_haystack, f1_needle, f1_start)
        finally
            MarkdownInline.work_end()
        end
        give back f1_result
    end

    to find_unescaped_inner(f1_haystack, f1_needle, f1_start)
        if is_text(f1_haystack) is no or is_text(f1_needle) is no then
            give back nothing
        end
        if f1_needle is "" then
            give back nothing
        end
        if MarkdownInline.work_active() is no then
            MarkdownInline.work_begin(MarkdownInline.inline_default_work_limit(f1_haystack))
            set fu_direct to nothing
            try
                set fu_direct to MarkdownInline.find_unescaped_inner(f1_haystack, f1_needle, f1_start)
            finally
                MarkdownInline.work_end()
            end
            give back fu_direct
        end
        set fu_precheck to MarkdownInline.inline_search_precheck(f1_haystack, f1_needle)
        if fu_precheck is WORK_EXHAUSTED then
            give back WORK_EXHAUSTED
        end
        if fu_precheck is not "" then
            give back nothing
        end
        if is_number(f1_start) is no then
            give back nothing
        end
        if f1_start is not f1_start then
            give back nothing
        end
        if f1_start > 9007199254740991 or f1_start < -9007199254740991 then
            give back nothing
        end
        set fu_i to floor(f1_start)
        if fu_i < 0 then
            set fu_i to 0
        end
        if fu_i >= length(f1_haystack) then
            give back nothing
        end
        while fu_i < length(f1_haystack)
            if MarkdownInline.work_failed() is yes then
                give back WORK_EXHAUSTED
            end
            set fu_at to MarkdownInline.find_from_scan(f1_haystack, f1_needle, fu_i)
            if fu_at is WORK_EXHAUSTED or MarkdownInline.work_failed() is yes then
                give back WORK_EXHAUSTED
            end
            if fu_at is nothing then
                give back nothing
            end
            set fu_escaped to MarkdownInline.is_escaped_at(f1_haystack, fu_at)
            if fu_escaped is WORK_EXHAUSTED or MarkdownInline.work_failed() is yes then
                give back WORK_EXHAUSTED
            end
            if fu_escaped is no then
                give back fu_at
            end
            set fu_i to fu_at + 1
        end
        give back nothing
    end

    to cache_source_key_valid(csk_value)
        if is_text(csk_value) is no or csk_value is "" then
            give back no
        end
        if length(csk_value) > 1024 then
            give back no
        end
        try
            if bytes.text(bytes.from_text(csk_value)) is not csk_value then
                give back no
            end
            if regex.is_match(csk_value, MI_INLINE_CONTROL_PATTERN) then
                give back no
            end
        catch error
            give back no
        end
        give back yes
    end

    to inline_source_key(sk_source)
        if is_text(sk_source) is no then
            give back ""
        end
        set sk_len to length(sk_source)
        if sk_len > MAX_INLINE_BYTES then
            give back ""
        end
        if MarkdownInline.mi_state_work_depth_get() > 0 then
            give back MarkdownInline.inline_source_key_charged(sk_source)
        end
        MarkdownInline.work_begin(MarkdownInline.inline_default_work_limit(sk_source))
        set sk_result to ""
        try
            set sk_result to MarkdownInline.inline_source_key_charged(sk_source)
        finally
            MarkdownInline.work_end()
        end
        give back sk_result
    end

    to inline_source_key_charged(sk_source)
        if is_text(sk_source) is no then
            give back ""
        end
        set sk_len to length(sk_source)
        if sk_len > MAX_INLINE_BYTES then
            give back ""
        end
        // Hashing the entire source is linear work. Charge it inside the
        // active work frame (the public entry above opens one when needed).
        if MarkdownInline.work_charge(sk_len + 1) is no then
            give back ""
        end
        try
            // Full-source digest: sampled windows can collide on large inputs
            // and would let reused lookup caches return stale positions.
            set sk_encoded to bytes.from_text(sk_source)
            if bytes.text(sk_encoded) is not sk_source then
                give back ""
            end
            give back to_text(sk_len) + ":" + hash.sha256(sk_encoded)
        catch error
            give back ""
        end
    end

    to find_unescaped_cached(fuc_haystack, fuc_needle, fuc_start, fuc_cache)
        MarkdownInline.work_begin(MAX_INLINE_WORK)
        try
            give back MarkdownInline.find_unescaped_cached_inner(fuc_haystack, fuc_needle, fuc_start, fuc_cache)
        finally
            MarkdownInline.work_end()
        end
    end

    to find_unescaped_cached_inner(fuc_haystack, fuc_needle, fuc_start, fuc_cache)
        give back MarkdownInline.find_unescaped_cached_known(fuc_haystack, fuc_needle, fuc_start, fuc_cache, MarkdownInline.inline_source_key(fuc_haystack))
    end

    to find_unescaped_cached_known(fuc_haystack, fuc_needle, fuc_start, fuc_cache, fuc_source_key)
        if is_text(fuc_haystack) is no or is_text(fuc_needle) is no or fuc_needle is "" then
            give back {at: nothing, cache: fuc_cache}
        end
        if MarkdownInline.cache_source_key_valid(fuc_source_key) is no then
            give back {at: nothing, cache: nothing}
        end
        if is_number(fuc_start) is no or fuc_start is not fuc_start then
            give back {at: nothing, cache: fuc_cache}
        end
        if fuc_start > 9007199254740991 or fuc_start < -9007199254740991 then
            give back {at: nothing, cache: fuc_cache}
        end
        set fuc_from to floor(fuc_start)
        if fuc_from < 0 then
            set fuc_from to 0
        end
        if MarkdownInline.work_failed() is yes then
            give back {at: nothing, cache: fuc_cache}
        end
        set fuc_cache_ok to no
        if is_record(fuc_cache) is yes then
            set fuc_cache_ok to yes
        end
        if fuc_cache_ok is no then
            set fuc_cache to collections.defaultdict(nothing)
        end
        set fuc_entry to nothing
        set fuc_lookup_ok to yes
        try
            set fuc_entry to collections.get(fuc_cache, fuc_needle).value
        catch error
            set fuc_lookup_ok to no
        end
        if fuc_lookup_ok is no then
            set fuc_cache to collections.defaultdict(nothing)
        end
        set fuc_total to length(fuc_haystack)
        if is_record(fuc_entry) is yes then
            if is_text(fuc_entry.source_key) is yes then
                if fuc_entry.source_key is fuc_source_key then
                    set fuc_entry_valid to no
                    if is_number(fuc_entry.started_at) is yes then
                        if fuc_entry.started_at is fuc_entry.started_at then
                            if floor(fuc_entry.started_at) is fuc_entry.started_at then
                                if fuc_entry.started_at >= 0 and fuc_entry.started_at <= fuc_total then
                                    if fuc_entry.at is nothing then
                                        set fuc_entry_valid to yes
                                    else if is_number(fuc_entry.at) is yes then
                                        if fuc_entry.at is fuc_entry.at then
                                            if floor(fuc_entry.at) is fuc_entry.at then
                                                if fuc_entry.at >= fuc_entry.started_at and fuc_entry.at < fuc_total then
                                                    set fuc_entry_valid to yes
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                    if fuc_entry_valid is yes then
                        if fuc_entry.at is nothing then
                            if fuc_from >= fuc_entry.started_at then
                                give back {at: nothing, cache: fuc_cache}
                            end
                        else if fuc_from >= fuc_entry.started_at and fuc_from <= fuc_entry.at then
                            give back {at: floor(fuc_entry.at), cache: fuc_cache}
                        end
                    end
                end
            end
        end
        set fuc_found to MarkdownInline.find_unescaped(fuc_haystack, fuc_needle, fuc_from)
        if fuc_found is WORK_EXHAUSTED or MarkdownInline.work_failed() is yes then
            give back {at: nothing, cache: fuc_cache, exhausted: yes}
        end
        set fuc_cache to collections.put(fuc_cache, fuc_needle, {source_key: fuc_source_key, started_at: fuc_from, at: fuc_found})
        give back {at: fuc_found, cache: fuc_cache}
    end

    to opens_emphasis(oe_source, oe_index, oe_length)
        if is_text(oe_source) is no then
            give back no
        end
        if is_number(oe_index) is no or is_number(oe_length) is no then
            give back no
        end
        if oe_index is not oe_index or oe_length is not oe_length then
            give back no
        end
        if oe_index > 9007199254740991 or oe_index < -9007199254740991 then
            give back no
        end
        if oe_length > 9007199254740991 or oe_length < -9007199254740991 then
            give back no
        end
        set oe_index to floor(oe_index)
        set oe_length to floor(oe_length)
        if oe_index < 0 or oe_length <= 0 then
            give back no
        end
        set oe_next to oe_index + oe_length
        if oe_next >= length(oe_source) then
            give back no
        end
        set oe_ch to MarkdownInline.safe_slice(oe_source, oe_next, 1)
        if oe_ch is " " or oe_ch is "\t" or oe_ch is "\n" then
            give back no
        end
        give back yes
    end

    to add_text(f2_nodes, f2_buffer)
        if type_of(f2_nodes) is not "list" then
            set f2_nodes to []
        end
        if is_text(f2_buffer) is no or f2_buffer is "" then
            give back f2_nodes
        end
        append("f2_nodes", {type: "text", text: f2_buffer})
        give back f2_nodes
    end

    to backtick_run(bt_source, bt_start)
        if MarkdownInline.work_active() is yes then
            give back MarkdownInline.backtick_run_inner(bt_source, bt_start)
        end
        MarkdownInline.work_begin(MAX_INLINE_WORK)
        set bt_outer_result to 0
        try
            set bt_outer_result to MarkdownInline.backtick_run_inner(bt_source, bt_start)
        finally
            MarkdownInline.work_end()
        end
        give back bt_outer_result
    end

    to backtick_run_inner(bt_source, bt_start)
        if is_text(bt_source) is no then
            give back 0
        end
        if is_number(bt_start) is no then
            give back 0
        end
        if bt_start is not bt_start then
            give back 0
        end
        if bt_start > 9007199254740991 or bt_start < -9007199254740991 then
            give back 0
        end
        set bt_start to floor(bt_start)
        if bt_start < 0 or bt_start >= length(bt_source) then
            give back 0
        end
        set bt_count to 0
        set bt_total to length(bt_source)
        while bt_count < MAX_CODE_SCAN_STEPS and bt_start + bt_count < bt_total
            if MarkdownInline.work_charge(1) is no then
                give back 0
            end
            if MarkdownInline.safe_slice(bt_source, bt_start + bt_count, 1) is not "`" then
                break
            end
            set bt_count to bt_count + 1
        end
        give back bt_count
    end

    to find_code_close(bt_source, bt_start, bt_run)
        if MarkdownInline.work_active() is yes then
            give back MarkdownInline.find_code_close_inner(bt_source, bt_start, bt_run)
        end
        MarkdownInline.work_begin(MAX_INLINE_WORK)
        set bt_outer_close to nothing
        try
            set bt_outer_close to MarkdownInline.find_code_close_inner(bt_source, bt_start, bt_run)
        finally
            MarkdownInline.work_end()
        end
        give back bt_outer_close
    end

    to find_code_close_inner(bt_source, bt_start, bt_run)
        if is_text(bt_source) is no then
            give back nothing
        end
        if is_number(bt_start) is no or is_number(bt_run) is no then
            give back nothing
        end
        if bt_start is not bt_start or bt_run is not bt_run then
            give back nothing
        end
        if bt_start > 9007199254740991 or bt_start < -9007199254740991 then
            give back nothing
        end
        if bt_run > 9007199254740991 or bt_run < -9007199254740991 then
            give back nothing
        end
        set bt_start to floor(bt_start)
        set bt_run to floor(bt_run)
        if bt_start < 0 or bt_run <= 0 then
            give back nothing
        end
        set bt_i to bt_start
        set bt_total to length(bt_source)
        set bt_steps to 0
        while bt_i < bt_total and bt_steps < MAX_CODE_SCAN_STEPS
            if MarkdownInline.work_failed() is yes then
                give back nothing
            end
            if MarkdownInline.work_charge(1) is no then
                give back nothing
            end
            set bt_steps to bt_steps + 1
            if MarkdownInline.safe_slice(bt_source, bt_i, 1) is "`" then
                set bt_count to MarkdownInline.backtick_run_inner(bt_source, bt_i)
                if MarkdownInline.work_failed() is yes then
                    give back nothing
                end
                if bt_count is bt_run then
                    give back bt_i
                end
                if bt_count <= 0 then
                    set bt_count to 1
                end
                set bt_i to bt_i + bt_count
            else
                set bt_i to bt_i + 1
            end
        end
        give back nothing
    end

    to backtick_close_index(bti_source)
        MarkdownInline.work_begin(MAX_INLINE_WORK)
        try
            give back MarkdownInline.backtick_close_index_inner(bti_source)
        finally
            MarkdownInline.work_end()
        end
    end

    to backtick_close_index_inner(bti_source)
        if is_text(bti_source) is no then
            set bti_source to ""
        end
        set bti_closes to collections.defaultdict(nothing)
        if text.index_of(bti_source, "`") is nothing then
            give back {closes: bti_closes, complete: yes}
        end
        set bti_last to collections.defaultdict(nothing)
        set bti_i to 0
        set bti_total to length(bti_source)
        set bti_entries to 0
        set bti_complete to yes
        while bti_i < bti_total
            if MarkdownInline.work_charge(1) is no then
                set bti_complete to no
                break
            end
            if bti_entries >= MAX_BACKTICK_INDEX_ENTRIES then
                set bti_complete to no
                break
            end
            if MarkdownInline.safe_slice(bti_source, bti_i, 1) is "`" then
                set bti_run to MarkdownInline.backtick_run(bti_source, bti_i)
                if bti_run > 0 then
                    set bti_key to to_text(bti_run)
                    set bti_previous to collections.get(bti_last, bti_key).value
                    if is_number(bti_previous) is yes and bti_previous is bti_previous then
                        set bti_closes to collections.put(bti_closes, to_text(floor(bti_previous)), bti_i)
                        set bti_entries to bti_entries + 1
                    end
                    set bti_last to collections.put(bti_last, bti_key, bti_i)
                    set bti_entries to bti_entries + 1
                    set bti_i to bti_i + bti_run
                else
                    set bti_i to bti_i + 1
                end
            else
                set bti_i to bti_i + 1
            end
        end
        give back {closes: bti_closes, complete: bti_complete}
    end

    to find_code_close_indexed(btci_source, btci_start, btci_run, btci_index)
        if is_text(btci_source) is no or is_record(btci_index) is no then
            give back MarkdownInline.find_code_close(btci_source, btci_start, btci_run)
        end
        if is_number(btci_start) is no or is_number(btci_run) is no then
            give back nothing
        end
        if btci_start is not btci_start or btci_run is not btci_run then
            give back nothing
        end
        if btci_start > 9007199254740991 or btci_start < -9007199254740991 then
            give back nothing
        end
        if btci_run > 9007199254740991 or btci_run < -9007199254740991 then
            give back nothing
        end
        set btci_start to floor(btci_start)
        set btci_run to floor(btci_run)
        if btci_start < 0 or btci_run <= 0 then
            give back nothing
        end
        set btci_open to btci_start - btci_run
        if btci_open < 0 then
            give back nothing
        end
        if is_record(btci_index.closes) is no then
            give back MarkdownInline.find_code_close(btci_source, btci_start, btci_run)
        end
        // Even a truncated index keeps all entries collected before the cap;
        // only over-limit runs are left as literal text instead of disabling
        // every inline construct in the block.
        set btci_at to collections.get(btci_index.closes, to_text(btci_open)).value
        if is_number(btci_at) is yes and btci_at is btci_at then
            set btci_at to floor(btci_at)
            if btci_at >= btci_start then
                give back btci_at
            end
        end
        give back nothing
    end

    to code_span_text(bt_value)
        if is_text(bt_value) is no then
            give back ""
        end
        set bt_text to text.replace(bt_value, "\n", " ")
        if starts_with(bt_text, " ") and ends_with(bt_text, " ") and trim(bt_text) is not "" then
            set bt_text to MarkdownInline.safe_slice(bt_text, 1, length(bt_text) - 2)
        end
        give back bt_text
    end

    to find_link_paren_limited(fl_source, fl_start, fl_limit)
        MarkdownInline.work_begin(MAX_INLINE_WORK)
        try
            give back MarkdownInline.find_link_paren_limited_inner(fl_source, fl_start, fl_limit)
        finally
            MarkdownInline.work_end()
        end
    end

    to find_link_paren_limited_inner(fl_source, fl_start, fl_limit)
        if is_text(fl_source) is no then
            give back {at: nothing, scanned: 0, exhausted: no}
        end
        if is_number(fl_start) is no then
            give back {at: nothing, scanned: 0, exhausted: no}
        end
        if fl_start is not fl_start then
            give back {at: nothing, scanned: 0, exhausted: no}
        end
        if fl_start > 9007199254740991 or fl_start < -9007199254740991 then
            give back {at: nothing, scanned: 0, exhausted: no}
        end
        set fl_start to floor(fl_start)
        if fl_start < 0 then
            give back {at: nothing, scanned: 0, exhausted: no}
        end
        if is_number(fl_limit) is no then
            give back {at: nothing, scanned: 0, exhausted: yes}
        end
        if fl_limit is not fl_limit or fl_limit <= 0 then
            give back {at: nothing, scanned: 0, exhausted: yes}
        end
        set fl_depth to 1
        set fl_i to fl_start
        set fl_scanned to 0
        if MarkdownInline.work_failed() is yes then
            give back {at: nothing, scanned: 0, exhausted: yes}
        end
        while fl_i < length(fl_source)
            if fl_scanned >= fl_limit then
                give back {at: nothing, scanned: fl_scanned, exhausted: yes}
            end
            if MarkdownInline.work_charge(1) is no then
                give back {at: nothing, scanned: fl_scanned, exhausted: yes}
            end
            set fl_ch to MarkdownInline.safe_slice(fl_source, fl_i, 1)
            set fl_scanned to fl_scanned + 1
            if fl_ch is "\\" then
                set fl_i to fl_i + 2
            else if fl_ch is "(" then
                set fl_depth to fl_depth + 1
                set fl_i to fl_i + 1
            else if fl_ch is ")" then
                set fl_depth to fl_depth - 1
                if fl_depth is 0 then
                    give back {at: fl_i, scanned: fl_scanned, exhausted: no}
                end
                set fl_i to fl_i + 1
            else
                set fl_i to fl_i + 1
            end
        end
        give back {at: nothing, scanned: fl_scanned, exhausted: no}
    end

    to find_link_paren(f3_source, f3_start)
        set f3_limited to MarkdownInline.find_link_paren_limited(f3_source, f3_start, 9007199254740991)
        give back f3_limited.at
    end

    to parse_link_cached(f3_source, f3_open_index, f3_image, f3_cache)
        if MarkdownInline.mi_state_work_depth_get() > 0 then
            give back MarkdownInline.parse_link_cached_known(f3_source, f3_open_index, f3_image, f3_cache, MarkdownInline.inline_source_key(f3_source))
        end
        MarkdownInline.work_begin(MarkdownInline.inline_link_work_limit(f3_source))
        set f3_wrapped_result to nothing
        try
            set f3_wrapped_result to MarkdownInline.parse_link_cached_known(f3_source, f3_open_index, f3_image, f3_cache, MarkdownInline.inline_source_key(f3_source))
        finally
            MarkdownInline.work_end()
        end
        give back f3_wrapped_result
    end

    to parse_link_cached_known(f3_source, f3_open_index, f3_image, f3_cache, f3_source_key)
        if MarkdownInline.mi_state_work_depth_get() > 0 then
            give back MarkdownInline.parse_link_cached_known_charged(f3_source, f3_open_index, f3_image, f3_cache, f3_source_key)
        end
        MarkdownInline.work_begin(MarkdownInline.inline_link_work_limit(f3_source))
        set f3_wrapped_result to nothing
        try
            set f3_wrapped_result to MarkdownInline.parse_link_cached_known_charged(f3_source, f3_open_index, f3_image, f3_cache, f3_source_key)
        finally
            MarkdownInline.work_end()
        end
        give back f3_wrapped_result
    end

    to parse_link_cached_known_charged(f3_source, f3_open_index, f3_image, f3_cache, f3_source_key)
        set f3_source_valid to is_text(f3_source)
        set f3_key_valid to MarkdownInline.cache_source_key_valid(f3_source_key)
        // Never mutate or alias the caller's cache record, even on error paths:
        // build and sanitize a fresh record before any early return.
        set f3_default_budget to 4096
        if f3_source_valid is yes then
            set f3_default_budget to length(f3_source) + 4096
        end
        if f3_default_budget < 1 then
            set f3_default_budget to 1
        end
        if f3_default_budget > 9007199254740991 then
            set f3_default_budget to 9007199254740991
        end
        set f3_clean_key to ""
        if is_text(f3_source_key) is yes then
            set f3_clean_key to f3_source_key
        end
        set f3_clean to {source_key: f3_clean_key, no_label: no, label_from: -1, label_at: nothing, paren_from: -1, paren_at: nothing, paren_failed: no, paren_check: no, no_close_paren: no, work_budget: f3_default_budget, work_spent: 0, work_exhausted: no}
        if f3_source_valid is yes and f3_key_valid is yes and is_record(f3_cache) is yes then
            if is_text(f3_cache.source_key) is yes and f3_cache.source_key is f3_source_key then
                if type_of(f3_cache.no_label) is "yes/no" then
                    set f3_clean.no_label to f3_cache.no_label
                end
                if is_number(f3_cache.label_from) is yes then
                    if f3_cache.label_from is f3_cache.label_from and f3_cache.label_from >= -9007199254740991 and f3_cache.label_from <= 9007199254740991 then
                        set f3_clean.label_from to f3_cache.label_from
                    end
                end
                if f3_cache.label_at is not nothing then
                    if is_number(f3_cache.label_at) is yes then
                        if f3_cache.label_at is f3_cache.label_at and f3_cache.label_at >= -9007199254740991 and f3_cache.label_at <= 9007199254740991 then
                            set f3_clean.label_at to f3_cache.label_at
                        end
                    end
                end
                if is_number(f3_cache.paren_from) is yes then
                    if f3_cache.paren_from is f3_cache.paren_from and f3_cache.paren_from >= -9007199254740991 and f3_cache.paren_from <= 9007199254740991 then
                        set f3_clean.paren_from to f3_cache.paren_from
                    end
                end
                if f3_cache.paren_at is not nothing then
                    if is_number(f3_cache.paren_at) is yes then
                        if f3_cache.paren_at is f3_cache.paren_at and f3_cache.paren_at >= -9007199254740991 and f3_cache.paren_at <= 9007199254740991 then
                            set f3_clean.paren_at to f3_cache.paren_at
                        end
                    end
                end
                if type_of(f3_cache.paren_failed) is "yes/no" then
                    set f3_clean.paren_failed to f3_cache.paren_failed
                end
                if type_of(f3_cache.paren_check) is "yes/no" then
                    set f3_clean.paren_check to f3_cache.paren_check
                end
                if type_of(f3_cache.no_close_paren) is "yes/no" then
                    set f3_clean.no_close_paren to f3_cache.no_close_paren
                end
                if is_number(f3_cache.work_budget) is yes then
                    if f3_cache.work_budget is f3_cache.work_budget and f3_cache.work_budget >= 1 and f3_cache.work_budget <= 9007199254740991 and floor(f3_cache.work_budget) is f3_cache.work_budget then
                        set f3_clean.work_budget to f3_cache.work_budget
                    end
                end
                if is_number(f3_cache.work_spent) is yes then
                    if f3_cache.work_spent is f3_cache.work_spent and f3_cache.work_spent >= 0 and f3_cache.work_spent <= 9007199254740991 and floor(f3_cache.work_spent) is f3_cache.work_spent and f3_cache.work_spent <= f3_clean.work_budget then
                        set f3_clean.work_spent to f3_cache.work_spent
                    end
                end
                if type_of(f3_cache.work_exhausted) is "yes/no" then
                    set f3_clean.work_exhausted to f3_cache.work_exhausted
                end
            end
        end
        set f3_cache to f3_clean
        if f3_source_valid is no then
            give back {ok: no, node: nothing, next: 0, reason: "invalid", cache: f3_cache}
        end
        if f3_key_valid is no then
            give back {ok: no, node: nothing, next: 0, reason: "invalid", cache: f3_cache}
        end
        // Caller-supplied cache positions must be finite whole indices inside
        // the source and monotonically ordered (from <= at). Reset any
        // poisoned pair rather than slicing negative/backward spans.
        set f3_total to length(f3_source)
        if f3_cache.label_from is not -1 then
            if floor(f3_cache.label_from) is not f3_cache.label_from then
                set f3_cache.label_from to -1
                set f3_cache.label_at to nothing
                set f3_cache.no_label to no
            else if f3_cache.label_from < 0 or f3_cache.label_from > f3_total then
                set f3_cache.label_from to -1
                set f3_cache.label_at to nothing
                set f3_cache.no_label to no
            end
        end
        if f3_cache.label_at is not nothing then
            if f3_cache.label_from is -1 then
                set f3_cache.label_at to nothing
                set f3_cache.no_label to no
            else if floor(f3_cache.label_at) is not f3_cache.label_at then
                set f3_cache.label_from to -1
                set f3_cache.label_at to nothing
                set f3_cache.no_label to no
            else if f3_cache.label_at < f3_cache.label_from or f3_cache.label_at >= f3_total then
                set f3_cache.label_from to -1
                set f3_cache.label_at to nothing
                set f3_cache.no_label to no
            end
        end
        if f3_cache.paren_from is not -1 then
            if floor(f3_cache.paren_from) is not f3_cache.paren_from then
                set f3_cache.paren_from to -1
                set f3_cache.paren_at to nothing
            else if f3_cache.paren_from < 0 or f3_cache.paren_from > f3_total then
                set f3_cache.paren_from to -1
                set f3_cache.paren_at to nothing
            end
        end
        if f3_cache.paren_at is not nothing then
            if f3_cache.paren_from is -1 then
                set f3_cache.paren_at to nothing
            else if floor(f3_cache.paren_at) is not f3_cache.paren_at then
                set f3_cache.paren_from to -1
                set f3_cache.paren_at to nothing
            else if f3_cache.paren_at < f3_cache.paren_from or f3_cache.paren_at >= f3_total then
                set f3_cache.paren_from to -1
                set f3_cache.paren_at to nothing
            end
        end
        // A poisoned no_label flag is only trustworthy with a valid cached
        // start position and no cached label index; otherwise it could hide
        // real links or contradict cached indices.
        if f3_cache.no_label is yes then
            if f3_cache.label_from < 0 or f3_cache.label_at is not nothing then
                set f3_cache.no_label to no
            end
        end
        if f3_cache.label_at is not nothing then
            set f3_cache.no_label to no
        end
        if is_number(f3_open_index) is no then
            give back {ok: no, node: nothing, next: 0, reason: "invalid", cache: f3_cache}
        end
        if f3_open_index is not f3_open_index then
            give back {ok: no, node: nothing, next: 0, reason: "invalid", cache: f3_cache}
        end
        if f3_open_index > 9007199254740991 or f3_open_index < -9007199254740991 then
            give back {ok: no, node: nothing, next: 0, reason: "invalid", cache: f3_cache}
        end
        set f3_open_index to floor(f3_open_index)
        if f3_open_index < 0 or f3_open_index >= f3_total then
            give back {ok: no, node: nothing, next: 0, reason: "invalid", cache: f3_cache}
        end
        if MarkdownInline.work_failed() is yes then
            set f3_cache.work_exhausted to yes
            give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "unclosed_paren", at: nothing, cache: f3_cache}
        end
        if f3_cache.paren_check is no then
            if MarkdownInline.work_charge(f3_total + 1) is no then
                set f3_cache.work_exhausted to yes
                give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "unclosed_paren", at: nothing, cache: f3_cache}
            end
            set f3_cache.paren_check to yes
            // Charge the full-source closing-paren probe inside the work frame
            // so direct repeated calls cannot bypass the shared work budget.
            set f3_close_probe to MarkdownInline.find_from_scan(f3_source, ")", 0)
            if f3_close_probe is WORK_EXHAUSTED or MarkdownInline.work_failed() is yes then
                set f3_cache.work_exhausted to yes
                give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "unclosed_paren", at: nothing, cache: f3_cache}
            end
            if f3_close_probe is nothing then
                set f3_cache.no_close_paren to yes
            end
        end
        set f3_label_start to f3_open_index + 1
        set f3_label_end to nothing
        if f3_cache.no_label is yes and f3_label_start >= f3_cache.label_from then
            set f3_label_end to nothing
        else if f3_cache.label_at is nothing then
            set f3_label_end to MarkdownInline.find_unescaped(f3_source, "]", f3_label_start)
            if f3_label_end is WORK_EXHAUSTED or MarkdownInline.work_failed() is yes then
                set f3_cache.work_exhausted to yes
                give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "unclosed_paren", at: nothing, cache: f3_cache}
            end
            set f3_cache.label_from to f3_label_start
            set f3_cache.label_at to f3_label_end
            if f3_label_end is nothing then
                set f3_cache.no_label to yes
            else
                set f3_cache.no_label to no
            end
        else if f3_label_start >= f3_cache.label_from and f3_label_start <= f3_cache.label_at then
            set f3_label_end to f3_cache.label_at
        else
            set f3_label_end to MarkdownInline.find_unescaped(f3_source, "]", f3_label_start)
            if f3_label_end is WORK_EXHAUSTED or MarkdownInline.work_failed() is yes then
                set f3_cache.work_exhausted to yes
                give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "unclosed_paren", at: nothing, cache: f3_cache}
            end
            set f3_cache.label_from to f3_label_start
            set f3_cache.label_at to f3_label_end
            if f3_label_end is nothing then
                set f3_cache.no_label to yes
            else
                set f3_cache.no_label to no
            end
        end
        if f3_label_end is nothing then
            give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "no_label", at: nothing, cache: f3_cache}
        end
        if floor(f3_label_end) is not f3_label_end or f3_label_end < f3_open_index + 1 or f3_label_end >= f3_total then
            set f3_cache.label_from to -1
            set f3_cache.label_at to nothing
            set f3_cache.no_label to no
            give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "no_label", at: nothing, cache: f3_cache}
        end
        if f3_label_end + 1 >= f3_total then
            give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "no_paren", at: f3_label_end, cache: f3_cache}
        end
        if MarkdownInline.safe_slice(f3_source, f3_label_end + 1, 1) is not "(" then
            give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "no_paren", at: f3_label_end, cache: f3_cache}
        end
        set f3_paren_start to f3_label_end + 2
        set f3_url_end to nothing
        if f3_cache.no_close_paren is yes then
            give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "unclosed_paren", at: f3_label_end, cache: f3_cache}
        end
        if f3_cache.work_exhausted is yes then
            give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "unclosed_paren", at: f3_label_end, cache: f3_cache}
        end
        if f3_cache.paren_from is f3_paren_start then
            set f3_url_end to f3_cache.paren_at
        else
            set f3_remaining to f3_cache.work_budget - f3_cache.work_spent
            if f3_remaining <= 0 then
                set f3_cache.work_exhausted to yes
                give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "unclosed_paren", at: f3_label_end, cache: f3_cache}
            end
            set f3_limited to MarkdownInline.find_link_paren_limited(f3_source, f3_paren_start, f3_remaining)
            set f3_cache.work_spent to f3_cache.work_spent + f3_limited.scanned
            if f3_limited.exhausted is yes or MarkdownInline.work_failed() is yes then
                set f3_cache.work_exhausted to yes
                set f3_url_end to f3_limited.at
                if f3_url_end is nothing then
                    give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "unclosed_paren", at: f3_label_end, cache: f3_cache}
                end
                set f3_cache.paren_from to f3_paren_start
                set f3_cache.paren_at to f3_url_end
            else
                set f3_url_end to f3_limited.at
                set f3_cache.paren_from to f3_paren_start
                set f3_cache.paren_at to f3_url_end
            end
        end
        if f3_url_end is nothing then
            give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "unclosed_paren", at: f3_label_end, cache: f3_cache}
        end
        if is_number(f3_url_end) is no or f3_url_end is not f3_url_end or floor(f3_url_end) is not f3_url_end or f3_url_end < f3_label_end + 2 or f3_url_end >= f3_total then
            set f3_cache.paren_from to -1
            set f3_cache.paren_at to nothing
            give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "unclosed_paren", at: f3_label_end, cache: f3_cache}
        end
        if f3_url_end + 1 <= f3_open_index or f3_url_end + 1 > f3_total then
            give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "unclosed_paren", at: f3_label_end, cache: f3_cache}
        end
        if MarkdownInline.work_charge(f3_url_end - f3_open_index + 1) is no then
            set f3_cache.work_exhausted to yes
            give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "unclosed_paren", at: nothing, cache: f3_cache}
        end
        set f3_label to MarkdownInline.safe_slice(f3_source, f3_open_index + 1, f3_label_end - f3_open_index - 1)
        set f3_target to trim(MarkdownInline.safe_slice(f3_source, f3_label_end + 2, f3_url_end - f3_label_end - 2))
        set f3_location to f3_target
        set f3_title to nothing
        set f3_angle_close to nothing
        if starts_with(f3_target, "<") then
            set f3_angle_close to text.index_of(f3_target, ">")
        end
        if f3_angle_close is not nothing then
            set f3_location to MarkdownInline.safe_slice(f3_target, 1, f3_angle_close - 1)
            set f3_rest to trim(MarkdownInline.safe_slice(f3_target, f3_angle_close + 1, length(f3_target) - f3_angle_close - 1))
            if length(f3_rest) >= 2 then
                set f3_first_char to MarkdownInline.safe_slice(f3_rest, 0, 1)
                set f3_last_char to MarkdownInline.safe_slice(f3_rest, length(f3_rest) - 1, 1)
                if (f3_first_char is "\"" and f3_last_char is "\"") or (f3_first_char is "'" and f3_last_char is "'") then
                    set f3_title to MarkdownInline.safe_slice(f3_rest, 1, length(f3_rest) - 2)
                end
            end
        else
            set f3_space_at to text.index_of(f3_target, " ")
            if f3_space_at is not nothing then
                set f3_location to trim(MarkdownInline.safe_slice(f3_target, 0, f3_space_at))
                set f3_rest to trim(MarkdownInline.safe_slice(f3_target, f3_space_at + 1, length(f3_target) - f3_space_at - 1))
                if length(f3_rest) >= 2 then
                    set f3_first_char to MarkdownInline.safe_slice(f3_rest, 0, 1)
                    set f3_last_char to MarkdownInline.safe_slice(f3_rest, length(f3_rest) - 1, 1)
                    if (f3_first_char is "\"" and f3_last_char is "\"") or (f3_first_char is "'" and f3_last_char is "'") then
                        set f3_title to MarkdownInline.safe_slice(f3_rest, 1, length(f3_rest) - 2)
                    end
                end
            end
        end
        // Never store unsanitized link/image targets in the AST. This keeps
        // exported parsing helpers safe even when callers inspect nodes
        // directly instead of going through the inline renderer.
        set f3_location to MarkdownInline.safe_url(f3_location)
        if MarkdownInline.url_entity_obfuscated(f3_location) is yes then
            set f3_location to "#"
        end
        if f3_image is yes then
            set f3_alt to MarkdownInline.plain(MarkdownInline.parse_simple(f3_label))
            set f3_node to {type: "image", alt: f3_alt, src: f3_location, title: f3_title}
        else
            set f3_node to {type: "link", text: f3_label, href: f3_location, title: f3_title, children: MarkdownInline.parse_simple(f3_label)}
        end
        give back {ok: yes, node: f3_node, next: f3_url_end + 1, reason: "", at: f3_label_end, cache: f3_cache}
    end

    to parse_link(f3_source, f3_open_index, f3_image)
        if MarkdownInline.mi_state_work_depth_get() > 0 then
            set f3_source_key to MarkdownInline.inline_source_key(f3_source)
            set f3_fresh_cache to {source_key: f3_source_key, no_label: no, label_from: -1, label_at: nothing, paren_from: -1, paren_at: nothing, paren_failed: no, paren_check: no, no_close_paren: no, work_budget: -1, work_spent: 0, work_exhausted: no}
            give back MarkdownInline.parse_link_cached_known(f3_source, f3_open_index, f3_image, f3_fresh_cache, f3_source_key)
        end
        MarkdownInline.work_begin(MarkdownInline.inline_link_work_limit(f3_source))
        set f3_link_result to nothing
        try
            set f3_source_key to MarkdownInline.inline_source_key(f3_source)
            set f3_fresh_cache to {source_key: f3_source_key, no_label: no, label_from: -1, label_at: nothing, paren_from: -1, paren_at: nothing, paren_failed: no, paren_check: no, no_close_paren: no, work_budget: -1, work_spent: 0, work_exhausted: no}
            set f3_link_result to MarkdownInline.parse_link_cached_known(f3_source, f3_open_index, f3_image, f3_fresh_cache, f3_source_key)
        finally
            MarkdownInline.work_end()
        end
        give back f3_link_result
    end

    to autolink_at(al_source, al_open_index)
        if is_text(al_source) is no then
            give back {ok: no, node: nothing, next: 0}
        end
        if MarkdownInline.inline_input_code(al_source) is not "" then
            give back {ok: no, node: nothing, next: 0}
        end
        MarkdownInline.work_begin(MAX_INLINE_WORK)
        set al_result to {ok: no, node: nothing, next: 0}
        try
            set al_result to MarkdownInline.autolink_at_validated(al_source, al_open_index)
        catch error
            set al_result to {ok: no, node: nothing, next: 0}
        finally
            MarkdownInline.work_end()
        end
        give back al_result
    end

    to autolink_at_validated(al_source, al_open_index)
        if is_text(al_source) is no then
            give back {ok: no, node: nothing, next: 0}
        end
        if is_number(al_open_index) is no then
            give back {ok: no, node: nothing, next: 0}
        end
        if al_open_index is not al_open_index then
            give back {ok: no, node: nothing, next: 0}
        end
        if al_open_index > 9007199254740991 or al_open_index < -9007199254740991 then
            give back {ok: no, node: nothing, next: 0}
        end
        set al_open_index to floor(al_open_index)
        if al_open_index < 0 then
            give back {ok: no, node: nothing, next: 0}
        end
        set al_total to length(al_source)
        if al_open_index >= al_total then
            give back {ok: no, node: nothing, next: al_open_index}
        end
        set al_next to al_open_index + 1
        set al_i to al_next
        set al_close_index to nothing
        while al_i < al_total
            if MarkdownInline.work_failed() is yes then
                give back {ok: no, node: nothing, next: al_next}
            end
            if MarkdownInline.work_charge(1) is no then
                give back {ok: no, node: nothing, next: al_next}
            end
            set al_ch to MarkdownInline.safe_slice(al_source, al_i, 1)
            if al_ch is ">" then
                set al_close_index to al_i
                break
            end
            if al_ch is "<" or al_ch is " " or al_ch is "\t" or al_ch is "\n" or al_ch is "\r" then
                break
            end
            set al_i to al_i + 1
        end
        if al_close_index is nothing then
            give back {ok: no, node: nothing, next: al_next}
        end
        if MarkdownInline.work_failed() is yes then
            give back {ok: no, node: nothing, next: al_next}
        end
        try
            set al_inside to MarkdownInline.safe_slice(al_source, al_next, al_close_index - al_next)
            if al_inside is "" then
                give back {ok: no, node: nothing, next: al_next}
            end
            if text.index_of(al_inside, " ") is not nothing or text.index_of(al_inside, "\t") is not nothing or text.index_of(al_inside, "\n") is not nothing then
                give back {ok: no, node: nothing, next: al_next}
            end
            set al_lowered to lowercase(al_inside)
            if starts_with(al_lowered, "http://") or starts_with(al_lowered, "https://") then
                set al_href to MarkdownInline.safe_url(al_inside)
                if MarkdownInline.url_entity_obfuscated(al_href) is yes then
                    set al_href to "#"
                end
                give back {ok: yes, node: {type: "link", text: al_inside, href: al_href, title: nothing, children: [{type: "text", text: al_inside}]}, next: al_close_index + 1}
            end
            if starts_with(al_lowered, "mailto:") and length(al_inside) > 7 then
                set al_address to MarkdownInline.safe_slice(al_inside, 7, length(al_inside) - 7)
                set al_href to MarkdownInline.safe_url(al_inside)
                if MarkdownInline.url_entity_obfuscated(al_href) is yes then
                    set al_href to "#"
                end
                give back {ok: yes, node: {type: "link", text: al_address, href: al_href, title: nothing, children: [{type: "text", text: al_address}]}, next: al_close_index + 1}
            end
            if text.index_of(al_inside, "@") is not nothing and text.index_of(al_inside, ".") is not nothing and starts_with(al_inside, "@") is no then
                set al_href to MarkdownInline.safe_url("mailto:" + al_inside)
                if MarkdownInline.url_entity_obfuscated(al_href) is yes then
                    set al_href to "#"
                end
                give back {ok: yes, node: {type: "link", text: al_inside, href: al_href, title: nothing, children: [{type: "text", text: al_inside}]}, next: al_close_index + 1}
            end
        catch error
            give back {ok: no, node: nothing, next: al_next}
        end
        give back {ok: no, node: nothing, next: al_next}
    end

    to flush_frames(fl_frames)
        if type_of(fl_frames) is not "list" then
            give back []
        end
        if length(fl_frames) is 0 then
            give back []
        end
        set fl_last_index to length(fl_frames) - 1
        set fl_top to fl_frames[fl_last_index]
        set fl_work_nodes to MarkdownInline.add_text(fl_top.nodes, fl_top.buffer)
        set fl_work_close to fl_top.close
        set fl_i to fl_last_index - 1
        while fl_i >= 0
            set fl_parent to fl_frames[fl_i]
            set fl_parent_nodes to fl_parent.nodes
            if type_of(fl_parent_nodes) is not "list" then
                set fl_parent_nodes to []
            end
            if fl_work_close is not "" then
                append("fl_parent_nodes", {type: "text", text: fl_work_close})
            end
            for each fl_child in fl_work_nodes
                append("fl_parent_nodes", fl_child)
            end
            if is_text(fl_parent.buffer) is yes and fl_parent.buffer is not "" then
                append("fl_parent_nodes", {type: "text", text: fl_parent.buffer})
            end
            set fl_work_nodes to fl_parent_nodes
            set fl_work_close to fl_parent.close
            set fl_i to fl_i - 1
        end
        give back fl_work_nodes
    end

    to buffer_text(bt_value)
        if type_of(bt_value) is "list" then
            give back join(bt_value, "")
        end
        if is_text(bt_value) is yes then
            give back bt_value
        end
        give back ""
    end

    to flush_current(fc_close, fc_nodes, fc_buffer, fc_parents)
        if type_of(fc_parents) is not "list" then
            set fc_parents to []
        end
        set fc_current_nodes to fc_nodes
        if type_of(fc_current_nodes) is not "list" then
            set fc_current_nodes to []
        end
        if MarkdownInline.work_active() is yes then
            if MarkdownInline.work_charge(1) is no then
                give back []
            end
        end
        set fc_buffer_text to MarkdownInline.buffer_text(fc_buffer)
        if fc_buffer_text is not "" then
            append("fc_current_nodes", {type: "text", text: fc_buffer_text})
        end
        set fc_current_close to fc_close
        while length(fc_parents) > 0
            if MarkdownInline.work_active() is yes then
                if MarkdownInline.work_charge(1) is no then
                    give back []
                end
            end
            set fc_last_index to length(fc_parents) - 1
            set fc_parent to fc_parents[fc_last_index]
            set fc_parents to MarkdownInline.drop_last(fc_parents)
            if MarkdownInline.work_failed() is yes then
                give back []
            end
            set fc_parent_nodes to fc_parent.nodes
            if type_of(fc_parent_nodes) is not "list" then
                set fc_parent_nodes to []
            end
            if fc_current_close is not "" then
                if MarkdownInline.work_active() is yes then
                    if MarkdownInline.work_charge(1) is no then
                        give back []
                    end
                end
                append("fc_parent_nodes", {type: "text", text: fc_current_close})
            end
            for each fc_child in fc_current_nodes
                if MarkdownInline.work_active() is yes then
                    if MarkdownInline.work_charge(1) is no then
                        give back []
                    end
                end
                append("fc_parent_nodes", fc_child)
            end
            set fc_parent_buffer_text to MarkdownInline.buffer_text(fc_parent.buffer)
            if fc_parent_buffer_text is not "" then
                if MarkdownInline.work_active() is yes then
                    if MarkdownInline.work_charge(1) is no then
                        give back []
                    end
                end
                append("fc_parent_nodes", {type: "text", text: fc_parent_buffer_text})
            end
            set fc_current_nodes to fc_parent_nodes
            set fc_current_close to fc_parent.close
        end
        if fc_current_close is not "" then
            // The outermost opened frame never found its closing delimiter;
            // restore its opening marker instead of silently dropping it.
            set fc_prefixed_nodes to [{type: "text", text: fc_current_close}]
            for each fc_child in fc_current_nodes
                if MarkdownInline.work_active() is yes then
                    if MarkdownInline.work_charge(1) is no then
                        give back []
                    end
                end
                append("fc_prefixed_nodes", fc_child)
            end
            set fc_current_nodes to fc_prefixed_nodes
        end
        give back fc_current_nodes
    end

    to parse_full_result(ip_source)
        set ip_code to MarkdownInline.inline_input_code(ip_source)
        if ip_code is not "" then
            give back {ok: no, nodes: [], error: MarkdownInline.inline_input_message(ip_code), error_code: ip_code}
        end
        set ip_work_limit to length(ip_source) * 64 + 131072
        if ip_work_limit > 268435456 then
            set ip_work_limit to 268435456
        end
        MarkdownInline.work_begin(ip_work_limit)
        set ip_result to {ok: no, nodes: [], error: "inline parse failed", error_code: "invalid_result"}
        try
            set ip_nodes to []
            set ip_failed to no
            MarkdownInline.inline_validation_enter()
            try
                set ip_nodes to MarkdownInline.parse_full_inner(ip_source)
                if MarkdownInline.work_failed() is yes then
                    set ip_failed to yes
                end
            catch error
                set ip_failed to yes
            finally
                MarkdownInline.inline_validation_leave()
            end
            if MarkdownInline.work_failed() is yes then
                set ip_failed to yes
            end
            if ip_failed is yes then
                set ip_result to {ok: no, nodes: [], error: MarkdownInline.inline_input_message("work_exhausted"), error_code: "work_exhausted"}
            else if type_of(ip_nodes) is not "list" then
                set ip_result to {ok: no, nodes: [], error: "inline parse failed", error_code: "invalid_result"}
            else
                set ip_result to {ok: yes, nodes: ip_nodes, error: "", error_code: ""}
            end
        finally
            MarkdownInline.work_end()
        end
        give back ip_result
    end

    to parse_full(ip_source)
        set ip_result to MarkdownInline.parse_full_result(ip_source)
        if is_record(ip_result) is no then
            give back []
        end
        if ip_result.ok is no then
            give back []
        end
        if type_of(ip_result.nodes) is not "list" then
            give back []
        end
        give back ip_result.nodes
    end

    to parse_full_inner(ip_source)
        if MarkdownInline.work_failed() is yes then
            give back []
        end
        if MarkdownInline.inline_validation_held() is no then
            if MarkdownInline.inline_validate_source_charged(ip_source) is no then
                give back []
            end
        end
        if regex.is_match(ip_source, MI_INLINE_SPECIAL_PATTERN) is no then
            if ip_source is "" then
                give back []
            end
            give back [{type: "text", text: ip_source}]
        end
        set ip_kind to "root"
        set ip_close to ""
        set ip_nodes to []
        set ip_buffer to []
        set ip_parents to []
        set ip_i to 0
        set ip_total to length(ip_source)
        set ip_source_key to MarkdownInline.inline_source_key(ip_source)
        set ip_link_cache to {source_key: ip_source_key, no_label: no, label_from: -1, label_at: nothing, paren_from: -1, paren_at: nothing, paren_failed: no, paren_check: no, no_close_paren: no, work_budget: -1, work_spent: 0, work_exhausted: no}
        set ip_emphasis_cache to collections.defaultdict(nothing)
        set ip_code_index to MarkdownInline.backtick_close_index(ip_source)
        if MarkdownInline.work_failed() is yes then
            give back []
        end
        set ip_link_budget to 64
        set ip_no_links to no
        set ip_skip_until to -1
        while ip_i < ip_total
            if MarkdownInline.work_failed() is yes then
                give back []
            end
            if MarkdownInline.work_charge(1) is no then
                give back []
            end
            set ip_closed to no
            if ip_close is not "" then
                if MarkdownInline.safe_slice(ip_source, ip_i, length(ip_close)) is ip_close then
                    set ip_node_pending_text to MarkdownInline.buffer_text(ip_buffer)
                    if ip_node_pending_text is not "" then
                        append("ip_nodes", {type: "text", text: ip_node_pending_text})
                    end
                    set ip_buffer to []
                    set ip_closing_close to ip_close
                    set ip_closing_kind to ip_kind
                    set ip_closing_nodes to ip_nodes
                    set ip_closed_length to length(ip_close)
                    if length(ip_parents) > 0 then
                        set ip_parent_index to length(ip_parents) - 1
                        set ip_parent to ip_parents[ip_parent_index]
                        set ip_parents to MarkdownInline.drop_last(ip_parents)
                        set ip_kind to ip_parent.kind
                        set ip_close to ip_parent.close
                        set ip_buffer to ip_parent.buffer
                        set ip_nodes to ip_parent.nodes
                    else
                        set ip_kind to "root"
                        set ip_close to ""
                        set ip_nodes to []
                        set ip_buffer to []
                        set ip_closing_kind to "root"
                        set ip_closing_nodes to []
                    end
                    set ip_node to {type: ip_closing_kind, children: ip_closing_nodes}
                    if ip_closing_kind is "strong_em" then
                        set ip_node to {type: "strong", children: [{type: "em", children: ip_closing_nodes}]}
                    end
                    if length(ip_parents) > 0 or ip_closing_kind is not "root" then
                        append("ip_nodes", ip_node)
                    end
                    set ip_i to ip_i + ip_closed_length
                    set ip_closed to yes
                end
            end
            if ip_closed is no then
                set ip_ch to text.slice(ip_source, ip_i, 1)
                if ip_ch is "\\" then
                    if ip_i + 1 < ip_total then
                        append("ip_buffer", MarkdownInline.safe_slice(ip_source, ip_i + 1, 1))
                        set ip_i to ip_i + 2
                    else
                        append("ip_buffer", ip_ch)
                        set ip_i to ip_i + 1
                    end
                else if ip_ch is "<" then
                    set ip_auto to MarkdownInline.autolink_at_validated(ip_source, ip_i)
                    if ip_auto.ok is yes then
                        set ip_node_pending_text to MarkdownInline.buffer_text(ip_buffer)
                        if ip_node_pending_text is not "" then
                            append("ip_nodes", {type: "text", text: ip_node_pending_text})
                        end
                        set ip_buffer to []
                        append("ip_nodes", ip_auto.node)
                        set ip_i to ip_auto.next
                    else
                        append("ip_buffer", ip_ch)
                        set ip_i to ip_i + 1
                    end
                else if ip_ch is "`" then
                    set ip_run to MarkdownInline.backtick_run(ip_source, ip_i)
                    set ip_close_at to MarkdownInline.find_code_close_indexed(ip_source, ip_i + ip_run, ip_run, ip_code_index)
                    if ip_close_at is nothing then
                        append("ip_buffer", MarkdownInline.safe_slice(ip_source, ip_i, ip_run))
                        set ip_i to ip_i + ip_run
                    else
                        set ip_code_text to MarkdownInline.safe_slice(ip_source, ip_i + ip_run, ip_close_at - ip_i - ip_run)
                        set ip_node_pending_text to MarkdownInline.buffer_text(ip_buffer)
                        if ip_node_pending_text is not "" then
                            append("ip_nodes", {type: "text", text: ip_node_pending_text})
                        end
                        set ip_buffer to []
                        append("ip_nodes", {type: "code", text: MarkdownInline.code_span_text(ip_code_text)})
                        set ip_i to ip_close_at + ip_run
                    end
                else if ip_ch is "!" and yes and ip_no_links is no and ip_i + 1 < ip_total and MarkdownInline.safe_slice(ip_source, ip_i + 1, 1) is "[" and ip_i + 1 >= ip_skip_until then
                    set ip_parsed to MarkdownInline.parse_link_cached_known(ip_source, ip_i + 1, yes, ip_link_cache, ip_source_key)
                    if is_record(ip_parsed) is yes and is_record(ip_parsed.cache) is yes then
                        set ip_link_cache to ip_parsed.cache
                    end
                    set ip_link_advance_ok to no
                    if is_record(ip_parsed) is yes then
                        if ip_parsed.ok is yes then
                            if is_number(ip_parsed.next) is yes then
                                if ip_parsed.next is ip_parsed.next then
                                    if floor(ip_parsed.next) is ip_parsed.next then
                                        if ip_parsed.next > ip_i and ip_parsed.next <= ip_total then
                                            set ip_link_advance_ok to yes
                                        end
                                    end
                                end
                            end
                        end
                    end
                    if ip_link_advance_ok is yes then
                        set ip_node_pending_text to MarkdownInline.buffer_text(ip_buffer)
                        if ip_node_pending_text is not "" then
                            append("ip_nodes", {type: "text", text: ip_node_pending_text})
                        end
                        set ip_buffer to []
                        append("ip_nodes", ip_parsed.node)
                        set ip_i to ip_parsed.next
                    else
                        if ip_parsed.reason is "no_label" then
                            set ip_skip_until to ip_i + 1
                        else if ip_parsed.reason is "no_paren" then
                            if ip_parsed.at is not nothing then
                                set ip_skip_until to ip_parsed.at + 1
                            end
                        else if ip_parsed.reason is "unclosed_paren" then
                            set ip_link_budget to ip_link_budget - 1
                            if ip_link_budget <= 0 then
                                set ip_no_links to yes
                            end
                            if ip_parsed.at is not nothing then
                                set ip_skip_until to ip_parsed.at + 1
                            end
                        end
                        append("ip_buffer", ip_ch)
                        set ip_i to ip_i + 1
                    end
                else if ip_ch is "[" and yes and ip_no_links is no and ip_i >= ip_skip_until then
                    set ip_parsed to MarkdownInline.parse_link_cached_known(ip_source, ip_i, no, ip_link_cache, ip_source_key)
                    if is_record(ip_parsed) is yes and is_record(ip_parsed.cache) is yes then
                        set ip_link_cache to ip_parsed.cache
                    end
                    set ip_link_advance_ok to no
                    if is_record(ip_parsed) is yes then
                        if ip_parsed.ok is yes then
                            if is_number(ip_parsed.next) is yes then
                                if ip_parsed.next is ip_parsed.next then
                                    if floor(ip_parsed.next) is ip_parsed.next then
                                        if ip_parsed.next > ip_i and ip_parsed.next <= ip_total then
                                            set ip_link_advance_ok to yes
                                        end
                                    end
                                end
                            end
                        end
                    end
                    if ip_link_advance_ok is yes then
                        set ip_node_pending_text to MarkdownInline.buffer_text(ip_buffer)
                        if ip_node_pending_text is not "" then
                            append("ip_nodes", {type: "text", text: ip_node_pending_text})
                        end
                        set ip_buffer to []
                        append("ip_nodes", ip_parsed.node)
                        set ip_i to ip_parsed.next
                    else
                        if ip_parsed.reason is "no_label" then
                            set ip_skip_until to ip_i + 1
                        else if ip_parsed.reason is "no_paren" then
                            if ip_parsed.at is not nothing then
                                set ip_skip_until to ip_parsed.at + 1
                            end
                        else if ip_parsed.reason is "unclosed_paren" then
                            set ip_link_budget to ip_link_budget - 1
                            if ip_link_budget <= 0 then
                                set ip_no_links to yes
                            end
                            if ip_parsed.at is not nothing then
                                set ip_skip_until to ip_parsed.at + 1
                            end
                        end
                        append("ip_buffer", ip_ch)
                        set ip_i to ip_i + 1
                    end
                else if ip_ch is "~" and MarkdownInline.safe_slice(ip_source, ip_i, 2) is "~~" then
                    set ip_strike_close to nothing
                    if length(ip_parents) < MAX_EMPHASIS_DEPTH then
                        set ip_emphasis_cache_result to MarkdownInline.find_unescaped_cached_known(ip_source, "~~", ip_i + 2, ip_emphasis_cache, ip_source_key)
                        set ip_emphasis_cache to ip_emphasis_cache_result.cache
                        set ip_strike_close to ip_emphasis_cache_result.at
                    end
                    if ip_strike_close is nothing or ip_strike_close is ip_i + 2 or MarkdownInline.opens_emphasis(ip_source, ip_i, 2) is no then
                        append("ip_buffer", "~~")
                        set ip_i to ip_i + 2
                    else if length(ip_parents) < MAX_EMPHASIS_DEPTH then
                        set ip_node_pending_text to MarkdownInline.buffer_text(ip_buffer)
                        if ip_node_pending_text is not "" then
                            append("ip_nodes", {type: "text", text: ip_node_pending_text})
                        end
                        set ip_buffer to []
                        append("ip_parents", {kind: ip_kind, close: ip_close, nodes: ip_nodes, buffer: []})
                        set ip_kind to "del"
                        set ip_close to "~~"
                        set ip_nodes to []
                        set ip_i to ip_i + 2
                    else
                        append("ip_buffer", "~~")
                        set ip_i to ip_i + 2
                    end
                else if ip_ch is "*" and MarkdownInline.safe_slice(ip_source, ip_i, 3) is "***" then
                    set ip_close_at to nothing
                    if length(ip_parents) < MAX_EMPHASIS_DEPTH then
                        set ip_emphasis_cache_result to MarkdownInline.find_unescaped_cached_known(ip_source, "***", ip_i + 3, ip_emphasis_cache, ip_source_key)
                        set ip_emphasis_cache to ip_emphasis_cache_result.cache
                        set ip_close_at to ip_emphasis_cache_result.at
                    end
                    if ip_close_at is nothing or ip_close_at is ip_i + 3 or MarkdownInline.opens_emphasis(ip_source, ip_i, 3) is no then
                        append("ip_buffer", "***")
                        set ip_i to ip_i + 3
                    else if length(ip_parents) < MAX_EMPHASIS_DEPTH then
                        set ip_node_pending_text to MarkdownInline.buffer_text(ip_buffer)
                        if ip_node_pending_text is not "" then
                            append("ip_nodes", {type: "text", text: ip_node_pending_text})
                        end
                        set ip_buffer to []
                        append("ip_parents", {kind: ip_kind, close: ip_close, nodes: ip_nodes, buffer: []})
                        set ip_kind to "strong_em"
                        set ip_close to "***"
                        set ip_nodes to []
                        set ip_i to ip_i + 3
                    else
                        append("ip_buffer", "***")
                        set ip_i to ip_i + 3
                    end
                else if ip_ch is "*" and MarkdownInline.safe_slice(ip_source, ip_i, 2) is "**" then
                    set ip_close_at to nothing
                    if length(ip_parents) < MAX_EMPHASIS_DEPTH then
                        set ip_emphasis_cache_result to MarkdownInline.find_unescaped_cached_known(ip_source, "**", ip_i + 2, ip_emphasis_cache, ip_source_key)
                        set ip_emphasis_cache to ip_emphasis_cache_result.cache
                        set ip_close_at to ip_emphasis_cache_result.at
                    end
                    if ip_close_at is nothing or ip_close_at is ip_i + 2 or MarkdownInline.opens_emphasis(ip_source, ip_i, 2) is no then
                        append("ip_buffer", "**")
                        set ip_i to ip_i + 2
                    else if length(ip_parents) < MAX_EMPHASIS_DEPTH then
                        set ip_node_pending_text to MarkdownInline.buffer_text(ip_buffer)
                        if ip_node_pending_text is not "" then
                            append("ip_nodes", {type: "text", text: ip_node_pending_text})
                        end
                        set ip_buffer to []
                        append("ip_parents", {kind: ip_kind, close: ip_close, nodes: ip_nodes, buffer: []})
                        set ip_kind to "strong"
                        set ip_close to "**"
                        set ip_nodes to []
                        set ip_i to ip_i + 2
                    else
                        append("ip_buffer", "**")
                        set ip_i to ip_i + 2
                    end
                else if ip_ch is "*" or ip_ch is "_" then
                    set ip_close_at to nothing
                    if MarkdownInline.opens_emphasis(ip_source, ip_i, 1) is no then
                        set ip_run_end to MarkdownInline.inline_run_end(ip_source, ip_i, ip_total)
                        append("ip_buffer", MarkdownInline.safe_slice(ip_source, ip_i, ip_run_end - ip_i))
                        set ip_i to ip_run_end
                    else if length(ip_parents) < MAX_EMPHASIS_DEPTH then
                        set ip_emphasis_cache_result to MarkdownInline.find_unescaped_cached_known(ip_source, ip_ch, ip_i + 1, ip_emphasis_cache, ip_source_key)
                        set ip_emphasis_cache to ip_emphasis_cache_result.cache
                        set ip_close_at to ip_emphasis_cache_result.at
                        if ip_close_at is nothing or ip_close_at is ip_i + 1 then
                            set ip_run_end to MarkdownInline.inline_run_end(ip_source, ip_i, ip_total)
                            append("ip_buffer", MarkdownInline.safe_slice(ip_source, ip_i, ip_run_end - ip_i))
                            set ip_i to ip_run_end
                        else
                            set ip_node_pending_text to MarkdownInline.buffer_text(ip_buffer)
                            if ip_node_pending_text is not "" then
                                append("ip_nodes", {type: "text", text: ip_node_pending_text})
                            end
                            set ip_buffer to []
                            append("ip_parents", {kind: ip_kind, close: ip_close, nodes: ip_nodes, buffer: []})
                            set ip_kind to "em"
                            set ip_close to ip_ch
                            set ip_nodes to []
                            set ip_i to ip_i + 1
                        end
                    else
                        append("ip_buffer", ip_ch)
                        set ip_i to ip_i + 1
                    end
                else
                    set ip_run_start to ip_i
                    set ip_run_end to MarkdownInline.inline_run_end(ip_source, ip_run_start, ip_total)
                    append("ip_buffer", MarkdownInline.safe_slice(ip_source, ip_run_start, ip_run_end - ip_run_start))
                    set ip_i to ip_run_end
                end
            end
        end
        if MarkdownInline.work_failed() is yes then
            give back []
        end
        set ip_result to MarkdownInline.flush_current(ip_close, ip_nodes, ip_buffer, ip_parents)
        give back ip_result
    end

    to parse_simple_result(is_source)
        set is_code to MarkdownInline.inline_input_code(is_source)
        if is_code is not "" then
            give back {ok: no, nodes: [], error: MarkdownInline.inline_input_message(is_code), error_code: is_code}
        end
        set is_work_limit to length(is_source) * 64 + 131072
        if is_work_limit > 268435456 then
            set is_work_limit to 268435456
        end
        MarkdownInline.work_begin(is_work_limit)
        set is_result to {ok: no, nodes: [], error: "inline parse failed", error_code: "invalid_result"}
        try
            set is_nodes to []
            set is_failed to no
            MarkdownInline.inline_validation_enter()
            try
                set is_nodes to MarkdownInline.parse_simple_inner(is_source)
                if MarkdownInline.work_failed() is yes then
                    set is_failed to yes
                end
            catch error
                set is_failed to yes
            finally
                MarkdownInline.inline_validation_leave()
            end
            if MarkdownInline.work_failed() is yes then
                set is_failed to yes
            end
            if is_failed is yes then
                set is_result to {ok: no, nodes: [], error: MarkdownInline.inline_input_message("work_exhausted"), error_code: "work_exhausted"}
            else if type_of(is_nodes) is not "list" then
                set is_result to {ok: no, nodes: [], error: "inline parse failed", error_code: "invalid_result"}
            else
                set is_result to {ok: yes, nodes: is_nodes, error: "", error_code: ""}
            end
        finally
            MarkdownInline.work_end()
        end
        give back is_result
    end

    to parse_simple_impl(is_source)
        set is_result to MarkdownInline.parse_simple_result(is_source)
        if is_record(is_result) is no then
            give back []
        end
        if is_result.ok is no then
            give back []
        end
        if type_of(is_result.nodes) is not "list" then
            give back []
        end
        give back is_result.nodes
    end

    to parse_simple_inner(is_source)
        // The simple parser intentionally supports emphasis, strike, code and
        // autolinks only; link and image markers are kept as literal text.
        // Full link/image parsing is provided exclusively by parse_full_inner.
        if MarkdownInline.work_failed() is yes then
            give back []
        end
        if MarkdownInline.inline_validation_held() is no then
            if MarkdownInline.inline_validate_source_charged(is_source) is no then
                give back []
            end
        end
        if regex.is_match(is_source, MI_INLINE_SPECIAL_PATTERN) is no then
            if is_source is "" then
                give back []
            end
            give back [{type: "text", text: is_source}]
        end
        set is_kind to "root"
        set is_close to ""
        set is_nodes to []
        set is_buffer to []
        set is_parents to []
        set is_i to 0
        set is_total to length(is_source)
        set is_source_key to MarkdownInline.inline_source_key(is_source)
        set is_link_cache to {source_key: is_source_key, no_label: no, label_from: -1, label_at: nothing, paren_from: -1, paren_at: nothing, paren_failed: no, paren_check: no, no_close_paren: no, work_budget: -1, work_spent: 0, work_exhausted: no}
        set is_emphasis_cache to collections.defaultdict(nothing)
        set is_code_index to MarkdownInline.backtick_close_index(is_source)
        if MarkdownInline.work_failed() is yes then
            give back []
        end
        set is_link_budget to 64
        set is_no_links to no
        set is_skip_until to -1
        while is_i < is_total
            if MarkdownInline.work_failed() is yes then
                give back []
            end
            if MarkdownInline.work_charge(1) is no then
                give back []
            end
            set is_closed to no
            if is_close is not "" then
                if MarkdownInline.safe_slice(is_source, is_i, length(is_close)) is is_close then
                    set is_node_pending_text to MarkdownInline.buffer_text(is_buffer)
                    if is_node_pending_text is not "" then
                        append("is_nodes", {type: "text", text: is_node_pending_text})
                    end
                    set is_buffer to []
                    set is_closing_close to is_close
                    set is_closing_kind to is_kind
                    set is_closing_nodes to is_nodes
                    set is_closed_length to length(is_close)
                    if length(is_parents) > 0 then
                        set is_parent_index to length(is_parents) - 1
                        set is_parent to is_parents[is_parent_index]
                        set is_parents to MarkdownInline.drop_last(is_parents)
                        set is_kind to is_parent.kind
                        set is_close to is_parent.close
                        set is_buffer to is_parent.buffer
                        set is_nodes to is_parent.nodes
                    else
                        set is_kind to "root"
                        set is_close to ""
                        set is_nodes to []
                        set is_buffer to []
                        set is_closing_kind to "root"
                        set is_closing_nodes to []
                    end
                    set is_node to {type: is_closing_kind, children: is_closing_nodes}
                    if is_closing_kind is "strong_em" then
                        set is_node to {type: "strong", children: [{type: "em", children: is_closing_nodes}]}
                    end
                    if length(is_parents) > 0 or is_closing_kind is not "root" then
                        append("is_nodes", is_node)
                    end
                    set is_i to is_i + is_closed_length
                    set is_closed to yes
                end
            end
            if is_closed is no then
                set is_ch to text.slice(is_source, is_i, 1)
                if is_ch is "\\" then
                    if is_i + 1 < is_total then
                        append("is_buffer", MarkdownInline.safe_slice(is_source, is_i + 1, 1))
                        set is_i to is_i + 2
                    else
                        append("is_buffer", is_ch)
                        set is_i to is_i + 1
                    end
                else if is_ch is "<" then
                    set is_auto to MarkdownInline.autolink_at_validated(is_source, is_i)
                    if is_auto.ok is yes then
                        set is_node_pending_text to MarkdownInline.buffer_text(is_buffer)
                        if is_node_pending_text is not "" then
                            append("is_nodes", {type: "text", text: is_node_pending_text})
                        end
                        set is_buffer to []
                        append("is_nodes", is_auto.node)
                        set is_i to is_auto.next
                    else
                        append("is_buffer", is_ch)
                        set is_i to is_i + 1
                    end
                else if is_ch is "`" then
                    set is_run to MarkdownInline.backtick_run(is_source, is_i)
                    set is_close_at to MarkdownInline.find_code_close_indexed(is_source, is_i + is_run, is_run, is_code_index)
                    if is_close_at is nothing then
                        append("is_buffer", MarkdownInline.safe_slice(is_source, is_i, is_run))
                        set is_i to is_i + is_run
                    else
                        set is_code_text to MarkdownInline.safe_slice(is_source, is_i + is_run, is_close_at - is_i - is_run)
                        set is_node_pending_text to MarkdownInline.buffer_text(is_buffer)
                        if is_node_pending_text is not "" then
                            append("is_nodes", {type: "text", text: is_node_pending_text})
                        end
                        set is_buffer to []
                        append("is_nodes", {type: "code", text: MarkdownInline.code_span_text(is_code_text)})
                        set is_i to is_close_at + is_run
                    end
                else if is_ch is "~" and MarkdownInline.safe_slice(is_source, is_i, 2) is "~~" then
                    set is_strike_close to nothing
                    if length(is_parents) < MAX_EMPHASIS_DEPTH then
                        set is_emphasis_cache_result to MarkdownInline.find_unescaped_cached_known(is_source, "~~", is_i + 2, is_emphasis_cache, is_source_key)
                        set is_emphasis_cache to is_emphasis_cache_result.cache
                        set is_strike_close to is_emphasis_cache_result.at
                    end
                    if is_strike_close is nothing or is_strike_close is is_i + 2 or MarkdownInline.opens_emphasis(is_source, is_i, 2) is no then
                        append("is_buffer", "~~")
                        set is_i to is_i + 2
                    else if length(is_parents) < MAX_EMPHASIS_DEPTH then
                        set is_node_pending_text to MarkdownInline.buffer_text(is_buffer)
                        if is_node_pending_text is not "" then
                            append("is_nodes", {type: "text", text: is_node_pending_text})
                        end
                        set is_buffer to []
                        append("is_parents", {kind: is_kind, close: is_close, nodes: is_nodes, buffer: []})
                        set is_kind to "del"
                        set is_close to "~~"
                        set is_nodes to []
                        set is_i to is_i + 2
                    else
                        append("is_buffer", "~~")
                        set is_i to is_i + 2
                    end
                else if is_ch is "*" and MarkdownInline.safe_slice(is_source, is_i, 3) is "***" then
                    set is_close_at to nothing
                    if length(is_parents) < MAX_EMPHASIS_DEPTH then
                        set is_emphasis_cache_result to MarkdownInline.find_unescaped_cached_known(is_source, "***", is_i + 3, is_emphasis_cache, is_source_key)
                        set is_emphasis_cache to is_emphasis_cache_result.cache
                        set is_close_at to is_emphasis_cache_result.at
                    end
                    if is_close_at is nothing or is_close_at is is_i + 3 or MarkdownInline.opens_emphasis(is_source, is_i, 3) is no then
                        append("is_buffer", "***")
                        set is_i to is_i + 3
                    else if length(is_parents) < MAX_EMPHASIS_DEPTH then
                        set is_node_pending_text to MarkdownInline.buffer_text(is_buffer)
                        if is_node_pending_text is not "" then
                            append("is_nodes", {type: "text", text: is_node_pending_text})
                        end
                        set is_buffer to []
                        append("is_parents", {kind: is_kind, close: is_close, nodes: is_nodes, buffer: []})
                        set is_kind to "strong_em"
                        set is_close to "***"
                        set is_nodes to []
                        set is_i to is_i + 3
                    else
                        append("is_buffer", "***")
                        set is_i to is_i + 3
                    end
                else if is_ch is "*" and MarkdownInline.safe_slice(is_source, is_i, 2) is "**" then
                    set is_close_at to nothing
                    if length(is_parents) < MAX_EMPHASIS_DEPTH then
                        set is_emphasis_cache_result to MarkdownInline.find_unescaped_cached_known(is_source, "**", is_i + 2, is_emphasis_cache, is_source_key)
                        set is_emphasis_cache to is_emphasis_cache_result.cache
                        set is_close_at to is_emphasis_cache_result.at
                    end
                    if is_close_at is nothing or is_close_at is is_i + 2 or MarkdownInline.opens_emphasis(is_source, is_i, 2) is no then
                        append("is_buffer", "**")
                        set is_i to is_i + 2
                    else if length(is_parents) < MAX_EMPHASIS_DEPTH then
                        set is_node_pending_text to MarkdownInline.buffer_text(is_buffer)
                        if is_node_pending_text is not "" then
                            append("is_nodes", {type: "text", text: is_node_pending_text})
                        end
                        set is_buffer to []
                        append("is_parents", {kind: is_kind, close: is_close, nodes: is_nodes, buffer: []})
                        set is_kind to "strong"
                        set is_close to "**"
                        set is_nodes to []
                        set is_i to is_i + 2
                    else
                        append("is_buffer", "**")
                        set is_i to is_i + 2
                    end
                else if is_ch is "*" or is_ch is "_" then
                    set is_close_at to nothing
                    if MarkdownInline.opens_emphasis(is_source, is_i, 1) is no then
                        set is_run_end to MarkdownInline.inline_run_end(is_source, is_i, is_total)
                        append("is_buffer", MarkdownInline.safe_slice(is_source, is_i, is_run_end - is_i))
                        set is_i to is_run_end
                    else if length(is_parents) < MAX_EMPHASIS_DEPTH then
                        set is_emphasis_cache_result to MarkdownInline.find_unescaped_cached_known(is_source, is_ch, is_i + 1, is_emphasis_cache, is_source_key)
                        set is_emphasis_cache to is_emphasis_cache_result.cache
                        set is_close_at to is_emphasis_cache_result.at
                        if is_close_at is nothing or is_close_at is is_i + 1 then
                            set is_run_end to MarkdownInline.inline_run_end(is_source, is_i, is_total)
                            append("is_buffer", MarkdownInline.safe_slice(is_source, is_i, is_run_end - is_i))
                            set is_i to is_run_end
                        else
                            set is_node_pending_text to MarkdownInline.buffer_text(is_buffer)
                            if is_node_pending_text is not "" then
                                append("is_nodes", {type: "text", text: is_node_pending_text})
                            end
                            set is_buffer to []
                            append("is_parents", {kind: is_kind, close: is_close, nodes: is_nodes, buffer: []})
                            set is_kind to "em"
                            set is_close to is_ch
                            set is_nodes to []
                            set is_i to is_i + 1
                        end
                    else
                        append("is_buffer", is_ch)
                        set is_i to is_i + 1
                    end
                else
                    set is_run_start to is_i
                    set is_run_end to MarkdownInline.inline_run_end(is_source, is_run_start, is_total)
                    append("is_buffer", MarkdownInline.safe_slice(is_source, is_run_start, is_run_end - is_run_start))
                    set is_i to is_run_end
                end
            end
        end
        if MarkdownInline.work_failed() is yes then
            give back []
        end
        set is_result to MarkdownInline.flush_current(is_close, is_nodes, is_buffer, is_parents)
        give back is_result
    end

    to parse(f4_source)
        give back MarkdownInline.parse_full(f4_source)
    end

    to parse_result(f4_source)
        give back MarkdownInline.parse_full_result(f4_source)
    end

    to parse_simple(is_source)
        give back MarkdownInline.parse_simple_impl(is_source)
    end

    to parse_simple_result_public(is_source)
        give back MarkdownInline.parse_simple_result(is_source)
    end

    to escape_html(f5_value)
        set f5_source to ""
        if is_text(f5_value) is yes then
            set f5_source to f5_value
        else
            try
                set f5_source to to_text(f5_value)
            catch error
                set f5_source to ""
            end
        end
        try
            set f5_ascii to no
            if regex.is_match(f5_source, "[^\u0000-\u007f]") is no then
                set f5_ascii to yes
            end
            if f5_ascii is no then
                set f5_encoded to bytes.from_text(f5_source)
                if bytes.text(f5_encoded) is not f5_source then
                    give back ""
                end
            end
            if regex.is_match(f5_source, MI_HTML_CONTROL_PATTERN) is yes then
                set f5_source to regex.replace(f5_source, MI_HTML_CONTROL_PATTERN, "")
            end
            set f5_escaped to text.replace(f5_source, "&", "&amp;")
            set f5_escaped to text.replace(f5_escaped, "<", "&lt;")
            set f5_escaped to text.replace(f5_escaped, ">", "&gt;")
            set f5_escaped to text.replace(f5_escaped, "\"", "&quot;")
            set f5_escaped to text.replace(f5_escaped, "'", "&#39;")
            give back f5_escaped
        catch error
            give back ""
        end
    end

    to has_control_char(hc_value)
        if is_text(hc_value) is no then
            give back no
        end
        try
            if regex.is_match(hc_value, MI_INLINE_CONTROL_PATTERN) then
                give back yes
            end
        catch error
            give back yes
        end
        give back no
    end

    to strip_controls(sc_value)
        if is_text(sc_value) is no then
            give back ""
        end
        try
            give back regex.replace(sc_value, MI_INLINE_CONTROL_PATTERN, "")
        catch error
            give back ""
        end
    end

    to escape_attr(ea_value)
        if ea_value is nothing then
            give back ""
        end
        if is_text(ea_value) is no then
            set ea_value to MarkdownInline.text_or_empty(ea_value)
        end
        give back MarkdownInline.escape_html(MarkdownInline.strip_controls(ea_value))
    end


    to set_last(items, value)
        if type_of(items) is not "list" then
            give back [value]
        end
        set sl_output to []
        set sl_i to 0
        while sl_i < length(items) - 1
            append("sl_output", items[sl_i])
            set sl_i to sl_i + 1
        end
        append("sl_output", value)
        give back sl_output
    end

    to drop_last(items)
        if type_of(items) is not "list" then
            give back []
        end
        if MarkdownInline.work_active() is yes then
            if length(items) > 0 then
                if MarkdownInline.work_charge(length(items)) is no then
                    give back []
                end
            end
        end
        set id_output to []
        set id_i to 0
        while id_i < length(items) - 1
            append("id_output", items[id_i])
            set id_i to id_i + 1
        end
        give back id_output
    end

    to push_children(work, children)
        if type_of(work) is not "list" then
            set work to []
        end
        if type_of(children) is not "list" then
            give back work
        end
        set ic_i to length(children) - 1
        while ic_i >= 0
            append("work", {kind: "node", node: children[ic_i]})
            set ic_i to ic_i - 1
        end
        give back work
    end

    to url_scheme(us_value)
        if is_text(us_value) is no then
            give back ""
        end
        if length(us_value) > MAX_URL_CHARS then
            give back ""
        end
        if MarkdownInline.utf8_bounded_code(us_value, MAX_URL_CHARS) is not "" then
            give back ""
        end
        set us_colon to text.index_of(us_value, ":")
        if us_colon is nothing then
            give back ""
        end
        set us_prefix to MarkdownInline.safe_slice(us_value, 0, us_colon)
        set us_clean to us_prefix
        try
            set us_clean to regex.replace(us_prefix, "[ \t\n\r]", "")
            if regex.is_match(us_clean, "^[A-Za-z0-9+.-]*$") is no then
                give back ""
            end
        catch error
            give back ""
        end
        give back lowercase(us_clean)
    end

    to url_entity_obfuscated(ue_value)
        if is_text(ue_value) is no then
            give back no
        end
        if length(ue_value) > MAX_URL_CHARS then
            give back yes
        end
        try
            if regex.is_match(ue_value, "&(#[0-9]+;?|#[xX][0-9A-Fa-f]+;?|[A-Za-z][A-Za-z0-9]*;)") then
                give back yes
            end
        catch error
            give back yes
        end
        give back no
    end

    to safe_url(su_value)
        if is_text(su_value) is no then
            give back ""
        end
        if length(su_value) > MAX_URL_CHARS then
            give back "#"
        end
        if MarkdownInline.utf8_bounded_code(su_value, MAX_URL_CHARS) is not "" then
            give back "#"
        end
        if MarkdownInline.has_control_char(su_value) is yes then
            give back "#"
        end
        set su_trimmed to trim(su_value)
        if su_trimmed is "" then
            give back ""
        end
        if MarkdownInline.has_control_char(su_trimmed) is yes then
            give back "#"
        end
        if text.index_of(su_trimmed, "\\") is not nothing then
            give back "#"
        end
        if starts_with(su_trimmed, "//") then
            give back "#"
        end
        set su_len to length(su_trimmed)
        set su_i to 0
        set su_colon to nothing
        while su_i < su_len
            set su_ch to MarkdownInline.safe_slice(su_trimmed, su_i, 1)
            if su_ch is ":" then
                set su_colon to su_i
                break
            end
            if su_ch is "/" or su_ch is "?" or su_ch is "#" then
                break
            end
            set su_i to su_i + 1
        end
        if su_colon is nothing then
            give back su_trimmed
        end
        if su_colon <= 0 then
            give back "#"
        end
        set su_prefix to MarkdownInline.safe_slice(su_trimmed, 0, su_colon)
        set su_scheme to MarkdownInline.url_scheme(su_trimmed)
        if lowercase(su_prefix) is not su_scheme then
            give back "#"
        end
        if su_scheme is "http" or su_scheme is "https" or su_scheme is "mailto" or su_scheme is "ftp" or su_scheme is "tel" then
            give back su_trimmed
        end
        give back "#"
    end

    to render(f6_nodes)
        set rr_outer to no
        if MarkdownInline.render_active() is no then
            MarkdownInline.render_begin(MAX_RENDER_NODES)
            set rr_outer to yes
        end
        try
            give back MarkdownInline.render_inner(f6_nodes)
        finally
            if rr_outer is yes then
                MarkdownInline.render_end()
            end
        end
    end

    to render_result(f6_nodes)
        if type_of(f6_nodes) is not "list" then
            give back {ok: no, html: "", error: "inline nodes must be a list", error_code: "invalid_input", truncated: no}
        end
        set rr_outer to no
        if MarkdownInline.render_active() is no then
            MarkdownInline.render_begin(MAX_RENDER_NODES)
            set rr_outer to yes
        end
        set rr_output to ""
        set rr_failed to no
        try
            try
                set rr_output to MarkdownInline.render_inner(f6_nodes)
                if MarkdownInline.render_failed() is yes then
                    set rr_failed to yes
                end
            catch error
                set rr_failed to yes
            end
            if MarkdownInline.render_failed() is yes then
                set rr_failed to yes
            end
            if rr_failed is yes then
                give back {ok: no, html: "", error: "inline render exceeded its safety budget", error_code: "render_failed", truncated: yes}
            end
            if is_text(rr_output) is no then
                give back {ok: no, html: "", error: "inline render produced invalid output", error_code: "invalid_output", truncated: no}
            end
            give back {ok: yes, html: rr_output, error: "", error_code: "", truncated: no}
        finally
            if rr_outer is yes then
                MarkdownInline.render_end()
            end
        end
    end

    to render_inner(f6_nodes)
        if type_of(f6_nodes) is not "list" then
            give back ""
        end
        set ir_stack to collections.push_right(collections.deque(), {nodes: f6_nodes, index: 0, depth: 0, close: ""})
        set ir_parts to []
        set ir_nodes to 0
        set ir_chars to 0
        while length(ir_stack) > 0
            set ir_pop to collections.pop_right(ir_stack)
            set ir_stack to ir_pop.deque
            set ir_frame to ir_pop.value
            if ir_frame.index >= length(ir_frame.nodes) then
                if ir_frame.close is not "" then
                    set ir_value to ir_frame.close
                    set ir_value_bytes to MarkdownInline.byte_size_fail_closed(ir_value)
                    if ir_value_bytes > MAX_RENDER_CHARS or ir_chars > MAX_RENDER_CHARS - ir_value_bytes then
                        MarkdownInline.render_mark_failed()
                        give back ""
                    end
                    set ir_chars to ir_chars + ir_value_bytes
                    append("ir_parts", ir_value)
                end
            else
                set ir_depth to ir_frame.depth
                if is_number(ir_depth) is no then
                    MarkdownInline.render_mark_failed()
                    give back ""
                end
                if ir_depth is not ir_depth or ir_depth > MAX_RENDER_DEPTH then
                    MarkdownInline.render_mark_failed()
                    give back ""
                end
                set ir_node to ir_frame.nodes[ir_frame.index]
                set ir_frame.index to ir_frame.index + 1
                if ir_frame.index < length(ir_frame.nodes) or ir_frame.close is not "" then
                    set ir_stack to collections.push_right(ir_stack, ir_frame)
                end
                set ir_nodes to ir_nodes + 1
                if ir_nodes > MAX_RENDER_NODES then
                    MarkdownInline.render_mark_failed()
                    give back ""
                end
                if MarkdownInline.render_charge(1) is no then
                    give back ""
                end
                if is_record(ir_node) is no then
                    set ir_node to {type: "text", text: ""}
                end
                if ir_node.type is "text" then
                    set ir_source to MarkdownInline.text_or_empty(ir_node.text)
                    set ir_source_bound to MarkdownInline.escaped_byte_upper_bound(ir_source)
                    if ir_source_bound > MAX_RENDER_CHARS or ir_chars > MAX_RENDER_CHARS - ir_source_bound then
                        MarkdownInline.render_mark_failed()
                        give back ""
                    end
                    set ir_piece to MarkdownInline.escape_html(ir_source)
                    set ir_piece_bytes to MarkdownInline.byte_size_fail_closed(ir_piece)
                    if ir_piece_bytes > MAX_RENDER_CHARS or ir_chars > MAX_RENDER_CHARS - ir_piece_bytes then
                        MarkdownInline.render_mark_failed()
                        give back ""
                    end
                    set ir_chars to ir_chars + ir_piece_bytes
                    append("ir_parts", ir_piece)
                else if ir_node.type is "strong" or ir_node.type is "em" or ir_node.type is "del" then
                    set ir_tag to ir_node.type
                    set ir_open to "<" + ir_tag + ">"
                    set ir_close to "</" + ir_tag + ">"
                    set ir_open_bytes to MarkdownInline.byte_size_fail_closed(ir_open)
                    set ir_close_bytes to MarkdownInline.byte_size_fail_closed(ir_close)
                    if ir_open_bytes > MAX_RENDER_CHARS or ir_close_bytes > MAX_RENDER_CHARS or ir_chars > MAX_RENDER_CHARS - ir_open_bytes or ir_chars + ir_open_bytes > MAX_RENDER_CHARS - ir_close_bytes then
                        MarkdownInline.render_mark_failed()
                        give back ""
                    end
                    set ir_chars to ir_chars + ir_open_bytes
                    append("ir_parts", ir_open)
                    if type_of(ir_node.children) is "list" then
                        if ir_depth + 1 > MAX_RENDER_DEPTH then
                            MarkdownInline.render_mark_failed()
                            give back ""
                        end
                        set ir_stack to collections.push_right(ir_stack, {nodes: ir_node.children, index: 0, depth: ir_depth + 1, close: ir_close})
                    else
                        if ir_chars > MAX_RENDER_CHARS - ir_close_bytes then
                            MarkdownInline.render_mark_failed()
                            give back ""
                        end
                        set ir_chars to ir_chars + ir_close_bytes
                        append("ir_parts", ir_close)
                    end
                else if ir_node.type is "code" then
                    set ir_source to MarkdownInline.text_or_empty(ir_node.text)
                    set ir_source_bound to MarkdownInline.escaped_byte_upper_bound(ir_source)
                    if ir_source_bound > MAX_RENDER_CHARS or ir_chars > MAX_RENDER_CHARS - ir_source_bound - 13 then
                        MarkdownInline.render_mark_failed()
                        give back ""
                    end
                    set ir_piece to "<code>" + MarkdownInline.escape_html(ir_source) + "</code>"
                    set ir_piece_bytes to MarkdownInline.byte_size_fail_closed(ir_piece)
                    if ir_piece_bytes > MAX_RENDER_CHARS or ir_chars > MAX_RENDER_CHARS - ir_piece_bytes then
                        MarkdownInline.render_mark_failed()
                        give back ""
                    end
                    set ir_chars to ir_chars + ir_piece_bytes
                    append("ir_parts", ir_piece)
                else if ir_node.type is "link" then
                    set ir_href_text to MarkdownInline.safe_url(ir_node.href)
                    set ir_href_bound to MarkdownInline.escaped_byte_upper_bound(ir_href_text)
                    set ir_title_bound to 0
                    if ir_node.title is not nothing then
                        set ir_title_bound to MarkdownInline.escaped_byte_upper_bound(MarkdownInline.text_or_empty(ir_node.title))
                    end
                    if ir_href_bound > MAX_RENDER_CHARS or ir_title_bound > MAX_RENDER_CHARS or ir_chars > MAX_RENDER_CHARS - ir_href_bound - ir_title_bound - 24 then
                        MarkdownInline.render_mark_failed()
                        give back ""
                    end
                    set ir_link to "<a href=\"" + MarkdownInline.escape_attr(ir_href_text) + "\""
                    if ir_node.title is not nothing then
                        set ir_link to ir_link + " title=\"" + MarkdownInline.escape_attr(ir_node.title) + "\""
                    end
                    set ir_link to ir_link + ">"
                    set ir_link_bytes to MarkdownInline.byte_size_fail_closed(ir_link)
                    if ir_link_bytes > MAX_RENDER_CHARS or ir_link_bytes + 4 > MAX_RENDER_CHARS or ir_chars > MAX_RENDER_CHARS - ir_link_bytes - 4 then
                        MarkdownInline.render_mark_failed()
                        give back ""
                    end
                    set ir_chars to ir_chars + ir_link_bytes
                    append("ir_parts", ir_link)
                    if type_of(ir_node.children) is "list" then
                        if ir_depth + 1 > MAX_RENDER_DEPTH then
                            MarkdownInline.render_mark_failed()
                            give back ""
                        end
                        set ir_stack to collections.push_right(ir_stack, {nodes: ir_node.children, index: 0, depth: ir_depth + 1, close: "</a>"})
                    else
                        if ir_chars > MAX_RENDER_CHARS - 4 then
                            MarkdownInline.render_mark_failed()
                            give back ""
                        end
                        set ir_chars to ir_chars + 4
                        append("ir_parts", "</a>")
                    end
                else if ir_node.type is "image" then
                    set ir_src_text to MarkdownInline.safe_url(ir_node.src)
                    set ir_alt_text to MarkdownInline.text_or_empty(ir_node.alt)
                    set ir_src_bound to MarkdownInline.escaped_byte_upper_bound(ir_src_text)
                    set ir_alt_bound to MarkdownInline.escaped_byte_upper_bound(ir_alt_text)
                    set ir_title_bound to 0
                    if ir_node.title is not nothing then
                        set ir_title_bound to MarkdownInline.escaped_byte_upper_bound(MarkdownInline.text_or_empty(ir_node.title))
                    end
                    if ir_src_bound > MAX_RENDER_CHARS or ir_alt_bound > MAX_RENDER_CHARS or ir_title_bound > MAX_RENDER_CHARS or ir_chars > MAX_RENDER_CHARS - ir_src_bound - ir_alt_bound - ir_title_bound - 24 then
                        MarkdownInline.render_mark_failed()
                        give back ""
                    end
                    set ir_image to "<img src=\"" + MarkdownInline.escape_attr(ir_src_text) + "\" alt=\"" + MarkdownInline.escape_attr(ir_node.alt) + "\""
                    if ir_node.title is not nothing then
                        set ir_image to ir_image + " title=\"" + MarkdownInline.escape_attr(ir_node.title) + "\""
                    end
                    set ir_image to ir_image + ">"
                    set ir_image_bytes to MarkdownInline.byte_size_fail_closed(ir_image)
                    if ir_image_bytes > MAX_RENDER_CHARS or ir_chars > MAX_RENDER_CHARS - ir_image_bytes then
                        MarkdownInline.render_mark_failed()
                        give back ""
                    end
                    set ir_chars to ir_chars + ir_image_bytes
                    append("ir_parts", ir_image)
                end
            end
        end
        give back join(ir_parts, "")
    end

    to plain(f7_nodes)
        if MarkdownInline.work_active() is yes then
            give back MarkdownInline.plain_limited(f7_nodes, MAX_RENDER_CHARS)
        end
        MarkdownInline.work_begin(MAX_INLINE_WORK * 512)
        set pl_result to ""
        try
            set pl_result to MarkdownInline.plain_limited(f7_nodes, MAX_RENDER_CHARS)
        finally
            MarkdownInline.work_end()
        end
        give back pl_result
    end

    to plain_limited(f7_nodes, pl_limit)
        give back MarkdownInline.plain_limited_result(f7_nodes, pl_limit).text
    end

    to plain_limited_result(f7_nodes, pl_limit)
        if type_of(f7_nodes) is not "list" then
            give back {ok: yes, text: ""}
        end
        if is_number(pl_limit) is no then
            give back {ok: no, text: ""}
        end
        if pl_limit is not pl_limit or pl_limit < 0 or pl_limit > MAX_RENDER_CHARS then
            give back {ok: no, text: ""}
        end
        set pl_limit to floor(pl_limit)
        set il_stack to collections.push_right(collections.deque(), {nodes: f7_nodes, index: 0, depth: 0})
        set il_parts to []
        set il_nodes to 0
        set il_chars to 0
        while length(il_stack) > 0
            set il_pop to collections.pop_right(il_stack)
            set il_stack to il_pop.deque
            set il_frame to il_pop.value
            if il_frame.index < length(il_frame.nodes) then
                if MarkdownInline.work_active() is yes then
                    if MarkdownInline.work_charge(1) is no then
                        give back {ok: no, text: ""}
                    end
                end
                set il_depth to il_frame.depth
                if is_number(il_depth) is no then
                    give back {ok: no, text: ""}
                end
                if il_depth is not il_depth or il_depth > MAX_RENDER_DEPTH then
                    give back {ok: no, text: ""}
                end
                set il_node to il_frame.nodes[il_frame.index]
                set il_frame.index to il_frame.index + 1
                if il_frame.index < length(il_frame.nodes) then
                    set il_stack to collections.push_right(il_stack, il_frame)
                end
                set il_nodes to il_nodes + 1
                if il_nodes > MAX_RENDER_NODES then
                    give back {ok: no, text: ""}
                end
                if is_record(il_node) is no then
                    set il_node to {type: "text", text: ""}
                end
                if il_node.type is "text" then
                    set il_piece to MarkdownInline.text_or_empty(il_node.text)
                    if length(il_piece) > pl_limit - il_chars then
                        give back {ok: no, text: ""}
                    end
                    if MarkdownInline.work_active() is yes then
                        set il_cost to 1 + floor(length(il_piece) / 256)
                        if MarkdownInline.work_charge(il_cost) is no then
                            give back {ok: no, text: ""}
                        end
                    end
                    set il_piece_bytes to MarkdownInline.byte_size_fail_closed(il_piece)
                    if il_piece_bytes > pl_limit or il_chars > pl_limit - il_piece_bytes then
                        give back {ok: no, text: ""}
                    end
                    set il_chars to il_chars + il_piece_bytes
                    append("il_parts", il_piece)
                else if il_node.type is "strong" or il_node.type is "em" or il_node.type is "del" or il_node.type is "link" then
                    if type_of(il_node.children) is "list" then
                        if il_depth + 1 > MAX_RENDER_DEPTH then
                            give back {ok: no, text: ""}
                        end
                        set il_stack to collections.push_right(il_stack, {nodes: il_node.children, index: 0, depth: il_depth + 1})
                    end
                else if il_node.type is "code" then
                    set il_piece to MarkdownInline.text_or_empty(il_node.text)
                    if length(il_piece) > pl_limit - il_chars then
                        give back {ok: no, text: ""}
                    end
                    if MarkdownInline.work_active() is yes then
                        set il_cost to 1 + floor(length(il_piece) / 256)
                        if MarkdownInline.work_charge(il_cost) is no then
                            give back {ok: no, text: ""}
                        end
                    end
                    set il_piece_bytes to MarkdownInline.byte_size_fail_closed(il_piece)
                    if il_piece_bytes > pl_limit or il_chars > pl_limit - il_piece_bytes then
                        give back {ok: no, text: ""}
                    end
                    set il_chars to il_chars + il_piece_bytes
                    append("il_parts", il_piece)
                else if il_node.type is "image" then
                    set il_piece to MarkdownInline.text_or_empty(il_node.alt)
                    if length(il_piece) > pl_limit - il_chars then
                        give back {ok: no, text: ""}
                    end
                    if MarkdownInline.work_active() is yes then
                        set il_cost to 1 + floor(length(il_piece) / 256)
                        if MarkdownInline.work_charge(il_cost) is no then
                            give back {ok: no, text: ""}
                        end
                    end
                    set il_piece_bytes to MarkdownInline.byte_size_fail_closed(il_piece)
                    if il_piece_bytes > pl_limit or il_chars > pl_limit - il_piece_bytes then
                        give back {ok: no, text: ""}
                    end
                    set il_chars to il_chars + il_piece_bytes
                    append("il_parts", il_piece)
                end
            end
        end
        give back {ok: yes, text: join(il_parts, "")}
    end

    export all
end
