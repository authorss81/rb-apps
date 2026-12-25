module MarkdownInline

    constant MAX_EMPHASIS_DEPTH to 64
    constant MI_INLINE_CONTROL_PATTERN to "[\u0000-\u001f\u007f-\u009f\u061c\u200e\u200f\u2028\u2029\u202a-\u202e\u2066-\u2069\ufeff]"
    constant MI_INLINE_SPECIAL_PATTERN to "[\\\\<!`~*_\\[]"
    constant INLINE_RUN_CHUNK to 4096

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
                give back ir_cursor + ir_match.start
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

    to find_from(f1_haystack, f1_needle, f1_start)
        if is_text(f1_haystack) is no or is_text(f1_needle) is no then
            give back nothing
        end
        if f1_needle is "" then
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
        set f1_tail to MarkdownInline.safe_slice(f1_haystack, f1_start, length(f1_haystack) - f1_start)
        set f1_found to text.index_of(f1_tail, f1_needle)
        if f1_found is nothing then
            give back nothing
        end
        give back f1_start + f1_found
    end

    to is_escaped_at(f1_source, f1_index)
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
        set ie_odd to no
        set ie_i to f1_index - 1
        while ie_i >= 0 and MarkdownInline.safe_slice(f1_source, ie_i, 1) is "\\"
            if ie_odd is yes then
                set ie_odd to no
            else
                set ie_odd to yes
            end
            set ie_i to ie_i - 1
        end
        give back ie_odd
    end

    to find_unescaped(f1_haystack, f1_needle, f1_start)
        if is_text(f1_haystack) is no or is_text(f1_needle) is no then
            give back nothing
        end
        if f1_needle is "" then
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
        while fu_i < length(f1_haystack)
            set fu_at to MarkdownInline.find_from(f1_haystack, f1_needle, fu_i)
            if fu_at is nothing then
                give back nothing
            end
            if MarkdownInline.is_escaped_at(f1_haystack, fu_at) is no then
                give back fu_at
            end
            set fu_i to fu_at + 1
        end
        give back nothing
    end

    to find_unescaped_cached(fuc_haystack, fuc_needle, fuc_start, fuc_cache)
        if is_text(fuc_haystack) is no or is_text(fuc_needle) is no or fuc_needle is "" then
            give back {at: nothing, cache: fuc_cache}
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
        set fuc_cache_ok to no
        if is_record(fuc_cache) is yes then
            set fuc_cache_ok to yes
        end
        if fuc_cache_ok is no then
            set fuc_cache to collections.defaultdict(nothing)
        end
        set fuc_entry to collections.get(fuc_cache, fuc_needle).value
        if is_record(fuc_entry) is yes then
            if is_number(fuc_entry.started_at) is yes and is_number(fuc_entry.at) is yes then
                if fuc_from >= fuc_entry.started_at and fuc_from <= fuc_entry.at then
                    give back {at: floor(fuc_entry.at), cache: fuc_cache}
                end
            else if is_number(fuc_entry.started_at) is yes and fuc_entry.at is nothing then
                if fuc_from >= fuc_entry.started_at then
                    give back {at: nothing, cache: fuc_cache}
                end
            end
        end
        set fuc_found to MarkdownInline.find_unescaped(fuc_haystack, fuc_needle, fuc_from)
        set fuc_cache to collections.put(fuc_cache, fuc_needle, {started_at: fuc_from, at: fuc_found})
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
        give back push(f2_nodes, {type: "text", text: f2_buffer})
    end

    to backtick_run(bt_source, bt_start)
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
        while bt_start + bt_count < length(bt_source) and MarkdownInline.safe_slice(bt_source, bt_start + bt_count, 1) is "`"
            set bt_count to bt_count + 1
        end
        give back bt_count
    end

    to find_code_close(bt_source, bt_start, bt_run)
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
        while bt_i < length(bt_source)
            if MarkdownInline.safe_slice(bt_source, bt_i, 1) is "`" then
                set bt_count to MarkdownInline.backtick_run(bt_source, bt_i)
                if bt_count is bt_run then
                    give back bt_i
                end
                set bt_i to bt_i + bt_count
            else
                set bt_i to bt_i + 1
            end
        end
        give back nothing
    end

    to backtick_close_index(bti_source)
        if is_text(bti_source) is no then
            set bti_source to ""
        end
        set bti_closes to collections.defaultdict(nothing)
        if text.index_of(bti_source, "`") is nothing then
            give back {closes: bti_closes}
        end
        set bti_last to collections.defaultdict(nothing)
        set bti_i to 0
        set bti_total to length(bti_source)
        while bti_i < bti_total
            if MarkdownInline.safe_slice(bti_source, bti_i, 1) is "`" then
                set bti_run to MarkdownInline.backtick_run(bti_source, bti_i)
                if bti_run > 0 then
                    set bti_key to to_text(bti_run)
                    set bti_previous to collections.get(bti_last, bti_key).value
                    if is_number(bti_previous) is yes and bti_previous is bti_previous then
                        set bti_closes to collections.put(bti_closes, to_text(floor(bti_previous)), bti_i)
                    end
                    set bti_last to collections.put(bti_last, bti_key, bti_i)
                    set bti_i to bti_i + bti_run
                else
                    set bti_i to bti_i + 1
                end
            else
                set bti_i to bti_i + 1
            end
        end
        give back {closes: bti_closes}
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
        while fl_i < length(fl_source)
            if fl_scanned >= fl_limit then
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
        if is_text(f3_source) is no then
            give back {ok: no, node: nothing, next: 0, reason: "invalid"}
        end
        if is_record(f3_cache) is no then
            set f3_cache to {no_label: no, label_from: -1, label_at: nothing, paren_from: -1, paren_at: nothing, paren_failed: no, paren_check: no, no_close_paren: no, work_budget: -1, work_spent: 0, work_exhausted: no}
        end
        if type_of(f3_cache.no_label) is not "yes/no" then
            set f3_cache.no_label to no
        end
        if is_number(f3_cache.label_from) is no then
            set f3_cache.label_from to -1
        else if f3_cache.label_from is not f3_cache.label_from then
            set f3_cache.label_from to -1
        else if f3_cache.label_from > 9007199254740991 then
            set f3_cache.label_from to -1
        else if f3_cache.label_from < -9007199254740991 then
            set f3_cache.label_from to -1
        end
        if f3_cache.label_at is not nothing then
            if is_number(f3_cache.label_at) is no then
                set f3_cache.label_at to nothing
            else if f3_cache.label_at is not f3_cache.label_at then
                set f3_cache.label_at to nothing
            else if f3_cache.label_at > 9007199254740991 then
                set f3_cache.label_at to nothing
            else if f3_cache.label_at < -9007199254740991 then
                set f3_cache.label_at to nothing
            end
        end
        if is_number(f3_cache.paren_from) is no then
            set f3_cache.paren_from to -1
        else if f3_cache.paren_from is not f3_cache.paren_from then
            set f3_cache.paren_from to -1
        else if f3_cache.paren_from > 9007199254740991 then
            set f3_cache.paren_from to -1
        else if f3_cache.paren_from < -9007199254740991 then
            set f3_cache.paren_from to -1
        end
        if f3_cache.paren_at is not nothing then
            if is_number(f3_cache.paren_at) is no then
                set f3_cache.paren_at to nothing
            else if f3_cache.paren_at is not f3_cache.paren_at then
                set f3_cache.paren_at to nothing
            else if f3_cache.paren_at > 9007199254740991 then
                set f3_cache.paren_at to nothing
            else if f3_cache.paren_at < -9007199254740991 then
                set f3_cache.paren_at to nothing
            end
        end
        if type_of(f3_cache.paren_failed) is not "yes/no" then
            set f3_cache.paren_failed to no
        end
        if type_of(f3_cache.paren_check) is not "yes/no" then
            set f3_cache.paren_check to no
        end
        if type_of(f3_cache.no_close_paren) is not "yes/no" then
            set f3_cache.no_close_paren to no
        end
        if is_number(f3_cache.work_budget) is no then
            set f3_cache.work_budget to length(f3_source) + 4096
        else if f3_cache.work_budget is not f3_cache.work_budget then
            set f3_cache.work_budget to length(f3_source) + 4096
        else if f3_cache.work_budget <= 0 then
            set f3_cache.work_budget to length(f3_source) + 4096
        end
        if is_number(f3_cache.work_spent) is no then
            set f3_cache.work_spent to 0
        else if f3_cache.work_spent is not f3_cache.work_spent or f3_cache.work_spent < 0 then
            set f3_cache.work_spent to 0
        end
        if type_of(f3_cache.work_exhausted) is not "yes/no" then
            set f3_cache.work_exhausted to no
        end
        if is_number(f3_open_index) is no then
            give back {ok: no, node: nothing, next: 0, reason: "invalid"}
        end
        if f3_open_index is not f3_open_index then
            give back {ok: no, node: nothing, next: 0, reason: "invalid"}
        end
        if f3_open_index > 9007199254740991 or f3_open_index < -9007199254740991 then
            give back {ok: no, node: nothing, next: 0, reason: "invalid"}
        end
        set f3_open_index to floor(f3_open_index)
        if f3_open_index < 0 then
            give back {ok: no, node: nothing, next: 0, reason: "invalid"}
        end
        if f3_cache.paren_check is no then
            set f3_cache.paren_check to yes
            if text.index_of(f3_source, ")") is nothing then
                set f3_cache.no_close_paren to yes
            end
        end
        set f3_label_start to f3_open_index + 1
        set f3_label_end to nothing
        if f3_cache.no_label is yes and f3_label_start >= f3_cache.label_from then
            set f3_label_end to nothing
        else if f3_cache.label_at is nothing then
            set f3_label_end to MarkdownInline.find_unescaped(f3_source, "]", f3_label_start)
            set f3_cache.label_from to f3_label_start
            set f3_cache.label_at to f3_label_end
            if f3_label_end is nothing then
                set f3_cache.no_label to yes
            end
        else if f3_label_start >= f3_cache.label_from and f3_label_start <= f3_cache.label_at then
            set f3_label_end to f3_cache.label_at
        else
            set f3_label_end to MarkdownInline.find_unescaped(f3_source, "]", f3_label_start)
            set f3_cache.label_from to f3_label_start
            set f3_cache.label_at to f3_label_end
            if f3_label_end is nothing then
                set f3_cache.no_label to yes
            end
        end
        if f3_label_end is nothing then
            give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "no_label", at: nothing}
        end
        if f3_label_end + 1 >= length(f3_source) then
            give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "no_paren", at: f3_label_end}
        end
        if MarkdownInline.safe_slice(f3_source, f3_label_end + 1, 1) is not "(" then
            give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "no_paren", at: f3_label_end}
        end
        set f3_paren_start to f3_label_end + 2
        set f3_url_end to nothing
        if f3_cache.no_close_paren is yes then
            give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "unclosed_paren", at: f3_label_end}
        end
        if f3_cache.work_exhausted is yes then
            give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "unclosed_paren", at: f3_label_end}
        end
        if f3_cache.paren_from is f3_paren_start then
            set f3_url_end to f3_cache.paren_at
        else
            set f3_remaining to f3_cache.work_budget - f3_cache.work_spent
            if f3_remaining <= 0 then
                set f3_cache.work_exhausted to yes
                give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "unclosed_paren", at: f3_label_end}
            end
            set f3_limited to MarkdownInline.find_link_paren_limited(f3_source, f3_paren_start, f3_remaining)
            set f3_cache.work_spent to f3_cache.work_spent + f3_limited.scanned
            if f3_limited.exhausted is yes then
                set f3_cache.work_exhausted to yes
            end
            set f3_url_end to f3_limited.at
            set f3_cache.paren_from to f3_paren_start
            set f3_cache.paren_at to f3_url_end
        end
        if f3_url_end is nothing then
            give back {ok: no, node: nothing, next: f3_open_index + 1, reason: "unclosed_paren", at: f3_label_end}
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
        if f3_image is yes then
            set f3_alt to MarkdownInline.plain(MarkdownInline.parse_simple(f3_label))
            set f3_node to {type: "image", alt: f3_alt, src: f3_location, title: f3_title}
        else
            set f3_node to {type: "link", text: f3_label, href: f3_location, title: f3_title, children: MarkdownInline.parse_simple(f3_label)}
        end
        give back {ok: yes, node: f3_node, next: f3_url_end + 1, reason: "", at: f3_label_end}
    end

    to parse_link(f3_source, f3_open_index, f3_image)
        set f3_fresh_cache to {no_label: no, label_from: -1, label_at: nothing, paren_from: -1, paren_at: nothing, paren_failed: no, paren_check: no, no_close_paren: no, work_budget: -1, work_spent: 0, work_exhausted: no}
        give back MarkdownInline.parse_link_cached(f3_source, f3_open_index, f3_image, f3_fresh_cache)
    end

    to autolink_at(al_source, al_open_index)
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
        set al_i to al_open_index + 1
        set al_close_index to nothing
        while al_i < al_total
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
            give back {ok: no, node: nothing, next: al_open_index + 1}
        end
        set al_inside to MarkdownInline.safe_slice(al_source, al_open_index + 1, al_close_index - al_open_index - 1)
        if al_inside is "" then
            give back {ok: no, node: nothing, next: al_open_index + 1}
        end
        if text.index_of(al_inside, " ") is not nothing or text.index_of(al_inside, "\t") is not nothing or text.index_of(al_inside, "\n") is not nothing then
            give back {ok: no, node: nothing, next: al_open_index + 1}
        end
        set al_lowered to lowercase(al_inside)
        if starts_with(al_lowered, "http://") or starts_with(al_lowered, "https://") then
            give back {ok: yes, node: {type: "link", text: al_inside, href: al_inside, title: nothing, children: [{type: "text", text: al_inside}]}, next: al_close_index + 1}
        end
        if starts_with(al_lowered, "mailto:") and length(al_inside) > 7 then
            set al_address to MarkdownInline.safe_slice(al_inside, 7, length(al_inside) - 7)
            give back {ok: yes, node: {type: "link", text: al_address, href: al_inside, title: nothing, children: [{type: "text", text: al_address}]}, next: al_close_index + 1}
        end
        if text.index_of(al_inside, "@") is not nothing and text.index_of(al_inside, ".") is not nothing and starts_with(al_inside, "@") is no then
            give back {ok: yes, node: {type: "link", text: al_inside, href: "mailto:" + al_inside, title: nothing, children: [{type: "text", text: al_inside}]}, next: al_close_index + 1}
        end
        give back {ok: no, node: nothing, next: al_open_index + 1}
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
            if fl_work_close is not "" then
                set fl_parent.nodes to push(fl_parent.nodes, {type: "text", text: fl_work_close})
            end
            for each fl_child in fl_work_nodes
                set fl_parent.nodes to push(fl_parent.nodes, fl_child)
            end
            set fl_parent.nodes to MarkdownInline.add_text(fl_parent.nodes, fl_parent.buffer)
            set fl_work_nodes to fl_parent.nodes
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
        set fc_current_nodes to MarkdownInline.add_text(fc_nodes, MarkdownInline.buffer_text(fc_buffer))
        set fc_current_close to fc_close
        while length(fc_parents) > 0
            set fc_last_index to length(fc_parents) - 1
            set fc_parent to fc_parents[fc_last_index]
            set fc_parents to MarkdownInline.drop_last(fc_parents)
            if fc_current_close is not "" then
                set fc_parent.nodes to push(fc_parent.nodes, {type: "text", text: fc_current_close})
            end
            for each fc_child in fc_current_nodes
                set fc_parent.nodes to push(fc_parent.nodes, fc_child)
            end
            set fc_parent.nodes to MarkdownInline.add_text(fc_parent.nodes, MarkdownInline.buffer_text(fc_parent.buffer))
            set fc_current_nodes to fc_parent.nodes
            set fc_current_close to fc_parent.close
        end
        give back fc_current_nodes
    end

    to parse_full(ip_source)
        if is_text(ip_source) is no then
            give back []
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
        set ip_link_cache to {no_label: no, label_from: -1, label_at: nothing, paren_from: -1, paren_at: nothing, paren_failed: no, paren_check: no, no_close_paren: no, work_budget: -1, work_spent: 0, work_exhausted: no}
        set ip_emphasis_cache to collections.defaultdict(nothing)
        set ip_code_index to MarkdownInline.backtick_close_index(ip_source)
        set ip_link_budget to 64
        set ip_no_links to no
        set ip_skip_until to -1
        while ip_i < ip_total
            set ip_closed to no
            if ip_close is not "" then
                if MarkdownInline.safe_slice(ip_source, ip_i, length(ip_close)) is ip_close then
                    set ip_nodes to MarkdownInline.add_text(ip_nodes, MarkdownInline.buffer_text(ip_buffer))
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
                        set ip_nodes to push(ip_nodes, ip_node)
                    end
                    set ip_i to ip_i + ip_closed_length
                    set ip_closed to yes
                end
            end
            if ip_closed is no then
                set ip_ch to MarkdownInline.safe_slice(ip_source, ip_i, 1)
                if ip_ch is "\\" then
                    if ip_i + 1 < ip_total then
                        set ip_buffer to push(ip_buffer, MarkdownInline.safe_slice(ip_source, ip_i + 1, 1))
                        set ip_i to ip_i + 2
                    else
                        set ip_buffer to push(ip_buffer, ip_ch)
                        set ip_i to ip_i + 1
                    end
                else if ip_ch is "<" then
                    set ip_auto to MarkdownInline.autolink_at(ip_source, ip_i)
                    if ip_auto.ok is yes then
                        set ip_nodes to MarkdownInline.add_text(ip_nodes, MarkdownInline.buffer_text(ip_buffer))
                        set ip_buffer to []
                        set ip_nodes to push(ip_nodes, ip_auto.node)
                        set ip_i to ip_auto.next
                    else
                        set ip_buffer to push(ip_buffer, ip_ch)
                        set ip_i to ip_i + 1
                    end
                else if ip_ch is "`" then
                    set ip_run to MarkdownInline.backtick_run(ip_source, ip_i)
                    set ip_close_at to MarkdownInline.find_code_close_indexed(ip_source, ip_i + ip_run, ip_run, ip_code_index)
                    if ip_close_at is nothing then
                        set ip_buffer to push(ip_buffer, MarkdownInline.safe_slice(ip_source, ip_i, ip_run))
                        set ip_i to ip_i + ip_run
                    else
                        set ip_code_text to MarkdownInline.safe_slice(ip_source, ip_i + ip_run, ip_close_at - ip_i - ip_run)
                        set ip_nodes to MarkdownInline.add_text(ip_nodes, MarkdownInline.buffer_text(ip_buffer))
                        set ip_buffer to []
                        set ip_nodes to push(ip_nodes, {type: "code", text: MarkdownInline.code_span_text(ip_code_text)})
                        set ip_i to ip_close_at + ip_run
                    end
                else if ip_ch is "!" and yes and ip_no_links is no and ip_i + 1 < ip_total and MarkdownInline.safe_slice(ip_source, ip_i + 1, 1) is "[" and ip_i + 1 >= ip_skip_until then
                    set ip_parsed to MarkdownInline.parse_link_cached(ip_source, ip_i + 1, yes, ip_link_cache)
                    if ip_parsed.ok is yes then
                        set ip_nodes to MarkdownInline.add_text(ip_nodes, MarkdownInline.buffer_text(ip_buffer))
                        set ip_buffer to []
                        set ip_nodes to push(ip_nodes, ip_parsed.node)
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
                        set ip_buffer to push(ip_buffer, ip_ch)
                        set ip_i to ip_i + 1
                    end
                else if ip_ch is "[" and yes and ip_no_links is no and ip_i >= ip_skip_until then
                    set ip_parsed to MarkdownInline.parse_link_cached(ip_source, ip_i, no, ip_link_cache)
                    if ip_parsed.ok is yes then
                        set ip_nodes to MarkdownInline.add_text(ip_nodes, MarkdownInline.buffer_text(ip_buffer))
                        set ip_buffer to []
                        set ip_nodes to push(ip_nodes, ip_parsed.node)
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
                        set ip_buffer to push(ip_buffer, ip_ch)
                        set ip_i to ip_i + 1
                    end
                else if MarkdownInline.safe_slice(ip_source, ip_i, 2) is "~~" then
                    set ip_strike_close to nothing
                    if length(ip_parents) < MAX_EMPHASIS_DEPTH then
                        set ip_emphasis_cache_result to MarkdownInline.find_unescaped_cached(ip_source, "~~", ip_i + 2, ip_emphasis_cache)
                        set ip_emphasis_cache to ip_emphasis_cache_result.cache
                        set ip_strike_close to ip_emphasis_cache_result.at
                    end
                    if ip_strike_close is nothing or ip_strike_close is ip_i + 2 or MarkdownInline.opens_emphasis(ip_source, ip_i, 2) is no then
                        set ip_buffer to push(ip_buffer, "~~")
                        set ip_i to ip_i + 2
                    else if length(ip_parents) < MAX_EMPHASIS_DEPTH then
                        set ip_nodes to MarkdownInline.add_text(ip_nodes, MarkdownInline.buffer_text(ip_buffer))
                        set ip_buffer to []
                        set ip_parents to push(ip_parents, {kind: ip_kind, close: ip_close, nodes: ip_nodes, buffer: []})
                        set ip_kind to "del"
                        set ip_close to "~~"
                        set ip_nodes to []
                        set ip_i to ip_i + 2
                    else
                        set ip_buffer to push(ip_buffer, "~~")
                        set ip_i to ip_i + 2
                    end
                else if MarkdownInline.safe_slice(ip_source, ip_i, 3) is "***" then
                    set ip_close_at to nothing
                    if length(ip_parents) < MAX_EMPHASIS_DEPTH then
                        set ip_emphasis_cache_result to MarkdownInline.find_unescaped_cached(ip_source, "***", ip_i + 3, ip_emphasis_cache)
                        set ip_emphasis_cache to ip_emphasis_cache_result.cache
                        set ip_close_at to ip_emphasis_cache_result.at
                    end
                    if ip_close_at is nothing or ip_close_at is ip_i + 3 or MarkdownInline.opens_emphasis(ip_source, ip_i, 3) is no then
                        set ip_buffer to push(ip_buffer, "***")
                        set ip_i to ip_i + 3
                    else if length(ip_parents) < MAX_EMPHASIS_DEPTH then
                        set ip_nodes to MarkdownInline.add_text(ip_nodes, MarkdownInline.buffer_text(ip_buffer))
                        set ip_buffer to []
                        set ip_parents to push(ip_parents, {kind: ip_kind, close: ip_close, nodes: ip_nodes, buffer: []})
                        set ip_kind to "strong_em"
                        set ip_close to "***"
                        set ip_nodes to []
                        set ip_i to ip_i + 3
                    else
                        set ip_buffer to push(ip_buffer, "***")
                        set ip_i to ip_i + 3
                    end
                else if MarkdownInline.safe_slice(ip_source, ip_i, 2) is "**" then
                    set ip_close_at to nothing
                    if length(ip_parents) < MAX_EMPHASIS_DEPTH then
                        set ip_emphasis_cache_result to MarkdownInline.find_unescaped_cached(ip_source, "**", ip_i + 2, ip_emphasis_cache)
                        set ip_emphasis_cache to ip_emphasis_cache_result.cache
                        set ip_close_at to ip_emphasis_cache_result.at
                    end
                    if ip_close_at is nothing or ip_close_at is ip_i + 2 or MarkdownInline.opens_emphasis(ip_source, ip_i, 2) is no then
                        set ip_buffer to push(ip_buffer, "**")
                        set ip_i to ip_i + 2
                    else if length(ip_parents) < MAX_EMPHASIS_DEPTH then
                        set ip_nodes to MarkdownInline.add_text(ip_nodes, MarkdownInline.buffer_text(ip_buffer))
                        set ip_buffer to []
                        set ip_parents to push(ip_parents, {kind: ip_kind, close: ip_close, nodes: ip_nodes, buffer: []})
                        set ip_kind to "strong"
                        set ip_close to "**"
                        set ip_nodes to []
                        set ip_i to ip_i + 2
                    else
                        set ip_buffer to push(ip_buffer, "**")
                        set ip_i to ip_i + 2
                    end
                else if ip_ch is "*" or ip_ch is "_" then
                    set ip_close_at to nothing
                    if length(ip_parents) < MAX_EMPHASIS_DEPTH then
                        set ip_emphasis_cache_result to MarkdownInline.find_unescaped_cached(ip_source, ip_ch, ip_i + 1, ip_emphasis_cache)
                        set ip_emphasis_cache to ip_emphasis_cache_result.cache
                        set ip_close_at to ip_emphasis_cache_result.at
                    end
                    if ip_close_at is nothing or ip_close_at is ip_i + 1 or MarkdownInline.opens_emphasis(ip_source, ip_i, 1) is no then
                        set ip_buffer to push(ip_buffer, ip_ch)
                        set ip_i to ip_i + 1
                    else if length(ip_parents) < MAX_EMPHASIS_DEPTH then
                        set ip_nodes to MarkdownInline.add_text(ip_nodes, MarkdownInline.buffer_text(ip_buffer))
                        set ip_buffer to []
                        set ip_parents to push(ip_parents, {kind: ip_kind, close: ip_close, nodes: ip_nodes, buffer: []})
                        set ip_kind to "em"
                        set ip_close to ip_ch
                        set ip_nodes to []
                        set ip_i to ip_i + 1
                    else
                        set ip_buffer to push(ip_buffer, ip_ch)
                        set ip_i to ip_i + 1
                    end
                else
                    set ip_run_start to ip_i
                    set ip_run_end to MarkdownInline.inline_run_end(ip_source, ip_run_start, ip_total)
                    set ip_buffer to push(ip_buffer, MarkdownInline.safe_slice(ip_source, ip_run_start, ip_run_end - ip_run_start))
                    set ip_i to ip_run_end
                end
            end
        end
        give back MarkdownInline.flush_current(ip_close, ip_nodes, ip_buffer, ip_parents)
    end

    to parse_simple_impl(is_source)
        if is_text(is_source) is no then
            give back []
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
        set is_link_cache to {no_label: no, label_from: -1, label_at: nothing, paren_from: -1, paren_at: nothing, paren_failed: no, paren_check: no, no_close_paren: no, work_budget: -1, work_spent: 0, work_exhausted: no}
        set is_emphasis_cache to collections.defaultdict(nothing)
        set is_code_index to MarkdownInline.backtick_close_index(is_source)
        set is_link_budget to 64
        set is_no_links to no
        set is_skip_until to -1
        while is_i < is_total
            set is_closed to no
            if is_close is not "" then
                if MarkdownInline.safe_slice(is_source, is_i, length(is_close)) is is_close then
                    set is_nodes to MarkdownInline.add_text(is_nodes, MarkdownInline.buffer_text(is_buffer))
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
                        set is_nodes to push(is_nodes, is_node)
                    end
                    set is_i to is_i + is_closed_length
                    set is_closed to yes
                end
            end
            if is_closed is no then
                set is_ch to MarkdownInline.safe_slice(is_source, is_i, 1)
                if is_ch is "\\" then
                    if is_i + 1 < is_total then
                        set is_buffer to push(is_buffer, MarkdownInline.safe_slice(is_source, is_i + 1, 1))
                        set is_i to is_i + 2
                    else
                        set is_buffer to push(is_buffer, is_ch)
                        set is_i to is_i + 1
                    end
                else if is_ch is "<" then
                    set is_auto to MarkdownInline.autolink_at(is_source, is_i)
                    if is_auto.ok is yes then
                        set is_nodes to MarkdownInline.add_text(is_nodes, MarkdownInline.buffer_text(is_buffer))
                        set is_buffer to []
                        set is_nodes to push(is_nodes, is_auto.node)
                        set is_i to is_auto.next
                    else
                        set is_buffer to push(is_buffer, is_ch)
                        set is_i to is_i + 1
                    end
                else if is_ch is "`" then
                    set is_run to MarkdownInline.backtick_run(is_source, is_i)
                    set is_close_at to MarkdownInline.find_code_close_indexed(is_source, is_i + is_run, is_run, is_code_index)
                    if is_close_at is nothing then
                        set is_buffer to push(is_buffer, MarkdownInline.safe_slice(is_source, is_i, is_run))
                        set is_i to is_i + is_run
                    else
                        set is_code_text to MarkdownInline.safe_slice(is_source, is_i + is_run, is_close_at - is_i - is_run)
                        set is_nodes to MarkdownInline.add_text(is_nodes, MarkdownInline.buffer_text(is_buffer))
                        set is_buffer to []
                        set is_nodes to push(is_nodes, {type: "code", text: MarkdownInline.code_span_text(is_code_text)})
                        set is_i to is_close_at + is_run
                    end
                else if is_ch is "!" and no and is_no_links is no and is_i + 1 < is_total and MarkdownInline.safe_slice(is_source, is_i + 1, 1) is "[" and is_i + 1 >= is_skip_until then
                    set is_parsed to MarkdownInline.parse_link_cached(is_source, is_i + 1, yes, is_link_cache)
                    if is_parsed.ok is yes then
                        set is_nodes to MarkdownInline.add_text(is_nodes, MarkdownInline.buffer_text(is_buffer))
                        set is_buffer to []
                        set is_nodes to push(is_nodes, is_parsed.node)
                        set is_i to is_parsed.next
                    else
                        if is_parsed.reason is "no_label" then
                            set is_skip_until to is_i + 1
                        else if is_parsed.reason is "no_paren" then
                            if is_parsed.at is not nothing then
                                set is_skip_until to is_parsed.at + 1
                            end
                        else if is_parsed.reason is "unclosed_paren" then
                            set is_link_budget to is_link_budget - 1
                            if is_link_budget <= 0 then
                                set is_no_links to yes
                            end
                            if is_parsed.at is not nothing then
                                set is_skip_until to is_parsed.at + 1
                            end
                        end
                        set is_buffer to push(is_buffer, is_ch)
                        set is_i to is_i + 1
                    end
                else if is_ch is "[" and no and is_no_links is no and is_i >= is_skip_until then
                    set is_parsed to MarkdownInline.parse_link_cached(is_source, is_i, no, is_link_cache)
                    if is_parsed.ok is yes then
                        set is_nodes to MarkdownInline.add_text(is_nodes, MarkdownInline.buffer_text(is_buffer))
                        set is_buffer to []
                        set is_nodes to push(is_nodes, is_parsed.node)
                        set is_i to is_parsed.next
                    else
                        if is_parsed.reason is "no_label" then
                            set is_skip_until to is_i + 1
                        else if is_parsed.reason is "no_paren" then
                            if is_parsed.at is not nothing then
                                set is_skip_until to is_parsed.at + 1
                            end
                        else if is_parsed.reason is "unclosed_paren" then
                            set is_link_budget to is_link_budget - 1
                            if is_link_budget <= 0 then
                                set is_no_links to yes
                            end
                            if is_parsed.at is not nothing then
                                set is_skip_until to is_parsed.at + 1
                            end
                        end
                        set is_buffer to push(is_buffer, is_ch)
                        set is_i to is_i + 1
                    end
                else if MarkdownInline.safe_slice(is_source, is_i, 2) is "~~" then
                    set is_strike_close to nothing
                    if length(is_parents) < MAX_EMPHASIS_DEPTH then
                        set is_emphasis_cache_result to MarkdownInline.find_unescaped_cached(is_source, "~~", is_i + 2, is_emphasis_cache)
                        set is_emphasis_cache to is_emphasis_cache_result.cache
                        set is_strike_close to is_emphasis_cache_result.at
                    end
                    if is_strike_close is nothing or is_strike_close is is_i + 2 or MarkdownInline.opens_emphasis(is_source, is_i, 2) is no then
                        set is_buffer to push(is_buffer, "~~")
                        set is_i to is_i + 2
                    else if length(is_parents) < MAX_EMPHASIS_DEPTH then
                        set is_nodes to MarkdownInline.add_text(is_nodes, MarkdownInline.buffer_text(is_buffer))
                        set is_buffer to []
                        set is_parents to push(is_parents, {kind: is_kind, close: is_close, nodes: is_nodes, buffer: []})
                        set is_kind to "del"
                        set is_close to "~~"
                        set is_nodes to []
                        set is_i to is_i + 2
                    else
                        set is_buffer to push(is_buffer, "~~")
                        set is_i to is_i + 2
                    end
                else if MarkdownInline.safe_slice(is_source, is_i, 3) is "***" then
                    set is_close_at to nothing
                    if length(is_parents) < MAX_EMPHASIS_DEPTH then
                        set is_emphasis_cache_result to MarkdownInline.find_unescaped_cached(is_source, "***", is_i + 3, is_emphasis_cache)
                        set is_emphasis_cache to is_emphasis_cache_result.cache
                        set is_close_at to is_emphasis_cache_result.at
                    end
                    if is_close_at is nothing or is_close_at is is_i + 3 or MarkdownInline.opens_emphasis(is_source, is_i, 3) is no then
                        set is_buffer to push(is_buffer, "***")
                        set is_i to is_i + 3
                    else if length(is_parents) < MAX_EMPHASIS_DEPTH then
                        set is_nodes to MarkdownInline.add_text(is_nodes, MarkdownInline.buffer_text(is_buffer))
                        set is_buffer to []
                        set is_parents to push(is_parents, {kind: is_kind, close: is_close, nodes: is_nodes, buffer: []})
                        set is_kind to "strong_em"
                        set is_close to "***"
                        set is_nodes to []
                        set is_i to is_i + 3
                    else
                        set is_buffer to push(is_buffer, "***")
                        set is_i to is_i + 3
                    end
                else if MarkdownInline.safe_slice(is_source, is_i, 2) is "**" then
                    set is_close_at to nothing
                    if length(is_parents) < MAX_EMPHASIS_DEPTH then
                        set is_emphasis_cache_result to MarkdownInline.find_unescaped_cached(is_source, "**", is_i + 2, is_emphasis_cache)
                        set is_emphasis_cache to is_emphasis_cache_result.cache
                        set is_close_at to is_emphasis_cache_result.at
                    end
                    if is_close_at is nothing or is_close_at is is_i + 2 or MarkdownInline.opens_emphasis(is_source, is_i, 2) is no then
                        set is_buffer to push(is_buffer, "**")
                        set is_i to is_i + 2
                    else if length(is_parents) < MAX_EMPHASIS_DEPTH then
                        set is_nodes to MarkdownInline.add_text(is_nodes, MarkdownInline.buffer_text(is_buffer))
                        set is_buffer to []
                        set is_parents to push(is_parents, {kind: is_kind, close: is_close, nodes: is_nodes, buffer: []})
                        set is_kind to "strong"
                        set is_close to "**"
                        set is_nodes to []
                        set is_i to is_i + 2
                    else
                        set is_buffer to push(is_buffer, "**")
                        set is_i to is_i + 2
                    end
                else if is_ch is "*" or is_ch is "_" then
                    set is_close_at to nothing
                    if length(is_parents) < MAX_EMPHASIS_DEPTH then
                        set is_emphasis_cache_result to MarkdownInline.find_unescaped_cached(is_source, is_ch, is_i + 1, is_emphasis_cache)
                        set is_emphasis_cache to is_emphasis_cache_result.cache
                        set is_close_at to is_emphasis_cache_result.at
                    end
                    if is_close_at is nothing or is_close_at is is_i + 1 or MarkdownInline.opens_emphasis(is_source, is_i, 1) is no then
                        set is_buffer to push(is_buffer, is_ch)
                        set is_i to is_i + 1
                    else if length(is_parents) < MAX_EMPHASIS_DEPTH then
                        set is_nodes to MarkdownInline.add_text(is_nodes, MarkdownInline.buffer_text(is_buffer))
                        set is_buffer to []
                        set is_parents to push(is_parents, {kind: is_kind, close: is_close, nodes: is_nodes, buffer: []})
                        set is_kind to "em"
                        set is_close to is_ch
                        set is_nodes to []
                        set is_i to is_i + 1
                    else
                        set is_buffer to push(is_buffer, is_ch)
                        set is_i to is_i + 1
                    end
                else
                    set is_run_start to is_i
                    set is_run_end to MarkdownInline.inline_run_end(is_source, is_run_start, is_total)
                    set is_buffer to push(is_buffer, MarkdownInline.safe_slice(is_source, is_run_start, is_run_end - is_run_start))
                    set is_i to is_run_end
                end
            end
        end
        give back MarkdownInline.flush_current(is_close, is_nodes, is_buffer, is_parents)
    end

    to parse(f4_source)
        give back MarkdownInline.parse_full(f4_source)
    end

    to parse_simple(is_source)
        give back MarkdownInline.parse_simple_impl(is_source)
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
        set f5_escaped to text.replace(f5_source, "&", "&amp;")
        set f5_escaped to text.replace(f5_escaped, "<", "&lt;")
        set f5_escaped to text.replace(f5_escaped, ">", "&gt;")
        set f5_escaped to text.replace(f5_escaped, "\"", "&quot;")
        set f5_escaped to text.replace(f5_escaped, "'", "&#39;")
        give back f5_escaped
    end

    to has_control_char(hc_value)
        if is_text(hc_value) is no then
            give back no
        end
        if regex.is_match(hc_value, MI_INLINE_CONTROL_PATTERN) then
            give back yes
        end
        give back no
    end

    to strip_controls(sc_value)
        if is_text(sc_value) is no then
            give back ""
        end
        give back regex.replace(sc_value, MI_INLINE_CONTROL_PATTERN, "")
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
            set sl_output to push(sl_output, items[sl_i])
            set sl_i to sl_i + 1
        end
        set sl_output to push(sl_output, value)
        give back sl_output
    end

    to drop_last(items)
        if type_of(items) is not "list" then
            give back []
        end
        set id_output to []
        set id_i to 0
        while id_i < length(items) - 1
            set id_output to push(id_output, items[id_i])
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
            set work to push(work, {kind: "node", node: children[ic_i]})
            set ic_i to ic_i - 1
        end
        give back work
    end

    to url_scheme(us_value)
        if is_text(us_value) is no then
            give back ""
        end
        set us_scheme to ""
        set us_i to 0
        while us_i < length(us_value)
            set us_ch to MarkdownInline.safe_slice(us_value, us_i, 1)
            if us_ch is ":" then
                give back lowercase(us_scheme)
            end
            if us_ch is " " or us_ch is "\t" or us_ch is "\n" or us_ch is "\r" then
                set us_i to us_i + 1
            else if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789+-.", us_ch) is nothing then
                give back ""
            else
                set us_scheme to us_scheme + us_ch
                set us_i to us_i + 1
            end
        end
        give back ""
    end

    to safe_url(su_value)
        if is_text(su_value) is no then
            give back ""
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
        if type_of(f6_nodes) is not "list" then
            give back ""
        end
        set ir_work to []
        set ir_i to length(f6_nodes) - 1
        while ir_i >= 0
            set ir_work to push(ir_work, {kind: "node", node: f6_nodes[ir_i]})
            set ir_i to ir_i - 1
        end
        set ir_parts to []
        while length(ir_work) > 0
            set ir_item to ir_work[length(ir_work) - 1]
            set ir_work to MarkdownInline.drop_last(ir_work)
            if ir_item.kind is "html" then
                set ir_parts to push(ir_parts, ir_item.value)
            else
                set ir_node to ir_item.node
                if is_record(ir_node) is no then
                    set ir_node to {type: "text", text: ""}
                end
                if ir_node.type is "text" then
                    set ir_parts to push(ir_parts, MarkdownInline.escape_html(MarkdownInline.text_or_empty(ir_node.text)))
                else if ir_node.type is "strong" then
                    set ir_parts to push(ir_parts, "<strong>")
                    set ir_work to push(ir_work, {kind: "html", value: "</strong>"})
                    set ir_work to MarkdownInline.push_children(ir_work, ir_node.children)
                else if ir_node.type is "em" then
                    set ir_parts to push(ir_parts, "<em>")
                    set ir_work to push(ir_work, {kind: "html", value: "</em>"})
                    set ir_work to MarkdownInline.push_children(ir_work, ir_node.children)
                else if ir_node.type is "del" then
                    set ir_parts to push(ir_parts, "<del>")
                    set ir_work to push(ir_work, {kind: "html", value: "</del>"})
                    set ir_work to MarkdownInline.push_children(ir_work, ir_node.children)
                else if ir_node.type is "code" then
                    set ir_parts to push(ir_parts, "<code>" + MarkdownInline.escape_html(MarkdownInline.text_or_empty(ir_node.text)) + "</code>")
                else if ir_node.type is "link" then
                    set ir_link to "<a href=\"" + MarkdownInline.escape_attr(MarkdownInline.safe_url(ir_node.href)) + "\""
                    if ir_node.title is not nothing then
                        set ir_link to ir_link + " title=\"" + MarkdownInline.escape_attr(ir_node.title) + "\""
                    end
                    set ir_link to ir_link + ">"
                    set ir_parts to push(ir_parts, ir_link)
                    set ir_work to push(ir_work, {kind: "html", value: "</a>"})
                    set ir_work to MarkdownInline.push_children(ir_work, ir_node.children)
                else if ir_node.type is "image" then
                    set ir_image to "<img src=\"" + MarkdownInline.escape_attr(MarkdownInline.safe_url(ir_node.src)) + "\" alt=\"" + MarkdownInline.escape_attr(ir_node.alt) + "\""
                    if ir_node.title is not nothing then
                        set ir_image to ir_image + " title=\"" + MarkdownInline.escape_attr(ir_node.title) + "\""
                    end
                    set ir_image to ir_image + ">"
                    set ir_parts to push(ir_parts, ir_image)
                end
            end
        end
        give back join(ir_parts, "")
    end

    to plain(f7_nodes)
        if type_of(f7_nodes) is not "list" then
            give back ""
        end
        set il_work to []
        set il_i to length(f7_nodes) - 1
        while il_i >= 0
            set il_work to push(il_work, {kind: "node", node: f7_nodes[il_i]})
            set il_i to il_i - 1
        end
        set il_parts to []
        while length(il_work) > 0
            set il_item to il_work[length(il_work) - 1]
            set il_work to MarkdownInline.drop_last(il_work)
            set il_node to il_item.node
            if is_record(il_node) is no then
                set il_node to {type: "text", text: ""}
            end
            if il_node.type is "text" then
                set il_parts to push(il_parts, MarkdownInline.text_or_empty(il_node.text))
            else if il_node.type is "strong" then
                set il_work to MarkdownInline.push_children(il_work, il_node.children)
            else if il_node.type is "em" then
                set il_work to MarkdownInline.push_children(il_work, il_node.children)
            else if il_node.type is "del" then
                set il_work to MarkdownInline.push_children(il_work, il_node.children)
            else if il_node.type is "code" then
                set il_parts to push(il_parts, MarkdownInline.text_or_empty(il_node.text))
            else if il_node.type is "link" then
                set il_work to MarkdownInline.push_children(il_work, il_node.children)
            else if il_node.type is "image" then
                set il_parts to push(il_parts, MarkdownInline.text_or_empty(il_node.alt))
            end
        end
        give back join(il_parts, "")
    end

    export all
end
