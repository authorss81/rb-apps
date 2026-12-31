// app-yq: format detection, document pipeline, path expressions, assignment,
// deletion, merging and serialization.
//
// Queries without mutations are handed to the shared jq evaluator, so
// select/map/constructors and the rest of the jq filter language work on YAML,
// JSON and XML documents. Assignment and deletion expressions are implemented
// here because jq's update operators are not exposed by the copied evaluator.
import yq_yaml
import yq_xml
import jq_core
import jq_filter
import jq_eval
import jq_cli

module YqEngine
    to ye_pool_init()
        set pinit_pool to new channel(24)
        set pinit_i to 0
        while pinit_i < 24
            set pinit_ctx to new channel(1)
            channel.send(pinit_ctx, {frames: []})
            channel.send(pinit_pool, pinit_ctx)
            set pinit_i to pinit_i + 1
        end
        give back pinit_pool
    end
    to ye_pool_acquire()
        give back channel.receive(YE_CTX_POOL)
    end
    to ye_pool_release(prel_ctx)
        channel.send(YE_CTX_POOL, prel_ctx)
        give back nothing
    end
    constant YE_CTX_POOL to ye_pool_init()
    constant YE_APP_NAME to "app-yq"
    constant YE_APP_VERSION to "0.1.0"
    constant YE_MAX_DEPTH to 128
    constant YE_MAX_PATH_CHARS to 4096
    constant YE_MAX_PATH_SEGS to 128
    constant YE_MAX_STATES to 10000
    constant YE_MAX_INDEX to 10000
    constant YE_MAX_FRAMES to 1024
    constant YE_MAX_INPUT_CHARS to 16777216
    constant YE_MAX_INPUT_BYTES to 16777216
    constant YE_MAX_STRING_REPEAT to 100000
    constant YE_MAX_STRING_LENGTH to 1000000
    constant YE_MAX_LIST_LENGTH to 100000
    constant YE_MAX_SPLIT_PARTS to 100000
    constant YE_MAX_LIST_SUBTRACT_OPS to 250000
    constant YE_MAX_NUMBER_TEXT to 512
    constant YE_MAX_VALUES to 100000
    constant YE_MAX_OUTPUT_BYTES to 33554432

    to ye_char(yc_text, yc_i)
        if not is_text(yc_text) then
            give back ""
        end
        if yc_i < 0 or yc_i >= length(yc_text) then
            give back ""
        end
        give back text.slice(yc_text, yc_i, 1)
    end

    to ye_repeat(yr_text, yr_n)
        import yq_engine
        if not is_text(yr_text) or not is_number(yr_n) then
            give back ""
        end
        set yr_floor to 0
        try
            set yr_floor to math.floor(yr_n)
        catch error
            give back ""
        end
        if yr_floor is not yr_n then
            give back ""
        end
        if yr_floor <= 0 or yr_floor > YE_MAX_STRING_REPEAT then
            give back ""
        end
        if length(yr_text) > 0 then
            if yr_floor > math.floor(YE_MAX_STRING_LENGTH / length(yr_text)) then
                give back ""
            end
        end
        if length(yr_text) * yr_floor > YE_MAX_STRING_LENGTH then
            give back ""
        end
        set yr_count to yr_floor
        set yr_out to ""
        set yr_base to yr_text
        while yr_count > 0
            if yr_count % 2 is 1 then
                set yr_out to yr_out + yr_base
            end
            set yr_count to math.floor(yr_count / 2)
            if yr_count > 0 then
                set yr_base to yr_base + yr_base
            end
        end
        give back yr_out
    end

    to ye_split_bounded(ysb_text, ysb_sep)
        import yq_engine
        if not is_text(ysb_text) or not is_text(ysb_sep) then
            give back {ok: no, value: [], message: "split requires text"}
        end
        if ysb_sep is "" then
            if length(ysb_text) > YE_MAX_SPLIT_PARTS then
                give back {ok: no, value: [], message: "split result exceeds " + to_text(YE_MAX_SPLIT_PARTS) + " parts"}
            end
            set ysb_parts to []
            set ysb_i to 0
            while ysb_i < length(ysb_text)
                set ysb_parts to push(ysb_parts, text.slice(ysb_text, ysb_i, 1))
                set ysb_i to ysb_i + 1
            end
            give back {ok: yes, value: ysb_parts, message: ""}
        end
        set ysb_count to text.count(ysb_text, ysb_sep) + 1
        if ysb_count > YE_MAX_SPLIT_PARTS then
            give back {ok: no, value: [], message: "split result exceeds " + to_text(YE_MAX_SPLIT_PARTS) + " parts"}
        end
        set ysb_split to nothing
        try
            set ysb_split to text.split(ysb_text, ysb_sep)
        catch error
            give back {ok: no, value: [], message: "split could not process these strings"}
        end
        if length(ysb_split) > YE_MAX_SPLIT_PARTS then
            give back {ok: no, value: [], message: "split result exceeds " + to_text(YE_MAX_SPLIT_PARTS) + " parts"}
        end
        give back {ok: yes, value: ysb_split, message: ""}
    end

    to ye_drop_first(ydf_items)
        set ydf_out to []
        set ydf_i to 1
        while ydf_i < length(ydf_items)
            set ydf_out to push(ydf_out, ydf_items[ydf_i])
            set ydf_i to ydf_i + 1
        end
        give back ydf_out
    end

    to ye_drop_last(ydl_items)
        set ydl_out to []
        set ydl_i to 0
        while ydl_i < length(ydl_items) - 1
            set ydl_out to push(ydl_out, ydl_items[ydl_i])
            set ydl_i to ydl_i + 1
        end
        give back ydl_out
    end

    to ye_new_ctx()
        set ync_ctx to new channel(1)
        channel.send(ync_ctx, {frames: []})
        give back ync_ctx
    end

    to ye_ctx_reset(ync_ctx)
        set ync_state to channel.receive(ync_ctx)
        try
            set ync_state.frames to []
        finally
            channel.send(ync_ctx, ync_state)
        end
        give back ync_ctx
    end

    to ye_push(yf_ctx, yf_frame)
        import yq_engine
        set yf_state to channel.receive(yf_ctx)
        set yf_ok to no
        try
            if length(yf_state.frames) < YE_MAX_FRAMES then
                set yf_state.frames to push(yf_state.frames, yf_frame)
                set yf_ok to yes
            end
        finally
            channel.send(yf_ctx, yf_state)
        end
        give back yf_ok
    end

    to ye_pop(yf_ctx)
        import yq_engine
        set yp_state to channel.receive(yf_ctx)
        set yp_frame to {}
        try
            set yp_n to length(yp_state.frames)
            if yp_n > 0 then
                set yp_frame to yp_state.frames[yp_n - 1]
                set yp_state.frames to yq_engine.ye_drop_last(yp_state.frames)
            end
        finally
            channel.send(yf_ctx, yp_state)
        end
        give back yp_frame
    end

    to ye_has_key(yh_record, yh_key)
        import yq_engine
        if not is_record(yh_record) then
            give back no
        end
        for each yh_name in keys(yh_record)
            if yh_name is yh_key then
                give back yes
            end
        end
        give back no
    end

    // ---- formats -----------------------------------------------------------
    to ye_normalize_format(yf_value)
        import yq_engine
        if not is_text(yf_value) then
            give back ""
        end
        set yf_text to text.lowercase(yq_engine.ye_trim(yf_value))
        if yf_text is "yml" or yf_text is "yaml" then
            give back "yaml"
        end
        if yf_text is "json" then
            give back "json"
        end
        if yf_text is "xml" then
            give back "xml"
        end
        give back ""
    end

    to ye_trim(yt_text)
        if not is_text(yt_text) then
            give back ""
        end
        set yt_start to 0
        set yt_stop to length(yt_text)
        while yt_start < yt_stop
            set yt_ch to text.slice(yt_text, yt_start, 1)
            if yt_ch is " " or yt_ch is "\t" or yt_ch is "\r" or yt_ch is "\n" then
                set yt_start to yt_start + 1
            else
                break
            end
        end
        while yt_stop > yt_start
            set yt_ch2 to text.slice(yt_text, yt_stop - 1, 1)
            if yt_ch2 is " " or yt_ch2 is "\t" or yt_ch2 is "\r" or yt_ch2 is "\n" then
                set yt_stop to yt_stop - 1
            else
                break
            end
        end
        give back text.slice(yt_text, yt_start, yt_stop - yt_start)
    end

    to ye_detect_format(yf_path, yf_text)
        import yq_engine
        import jq_core
        if is_text(yf_path) then
            set yf_lower to text.lowercase(yf_path)
            if text.ends_with(yf_lower, ".json") then
                give back "json"
            end
            if text.ends_with(yf_lower, ".yaml") or text.ends_with(yf_lower, ".yml") then
                give back "yaml"
            end
            if text.ends_with(yf_lower, ".xml") then
                give back "xml"
            end
        end
        if not is_text(yf_text) then
            give back "yaml"
        end
        set yf_text to jq_core.jq_strip_bom(yf_text)
        set yf_clean to yq_engine.ye_trim(yf_text)
        if yf_clean is "" then
            give back "yaml"
        end
        if yq_engine.ye_starts(yf_clean, "---") is yes then
            give back "yaml"
        end
        if yq_engine.ye_starts(yf_clean, "<") is yes then
            give back "xml"
        end
        if yq_engine.ye_starts(yf_clean, "{") is yes or yq_engine.ye_starts(yf_clean, "[") is yes then
            // Flow collections are valid in both JSON and YAML. Commit to
            // JSON only when the whole input actually parses as JSON; YAML
            // flow mappings/sequences such as {a: 1} or [a, b] fall back.
            set yf_json to jq_core.jq_parse_stream(yf_text)
            if yf_json is not nothing then
                if length(yf_json.errors) is 0 and length(yf_json.records) > 0 then
                    set yf_all_ok to yes
                    for each yf_rec in yf_json.records
                        if yf_rec.ok is no then
                            set yf_all_ok to no
                        end
                    end
                    if yf_all_ok is yes then
                        give back "json"
                    end
                end
            end
            give back "yaml"
        end
        give back "yaml"
    end

    to ye_starts(ys_text, ys_pat)
        if not is_text(ys_text) or not is_text(ys_pat) then
            give back no
        end
        if length(ys_text) < length(ys_pat) then
            give back no
        end
        give back text.slice(ys_text, 0, length(ys_pat)) is ys_pat
    end

    to ye_normalize_errors(yne_errors, yne_source)
        import yq_engine
        set yne_out to []
        set yne_i to 0
        while yne_i < length(yne_errors)
            set yne_error to yne_errors[yne_i]
            set yne_line to 1
            set yne_column to 1
            if is_record(yne_error) then
                if yq_engine.ye_has_key(yne_error, "line") then
                    set yne_line to collections.field(yne_error, "line")
                end
                if yq_engine.ye_has_key(yne_error, "column") then
                    set yne_column to collections.field(yne_error, "column")
                end
            end
            set yne_out to push(yne_out, {message: yne_error.message, line: yne_line, column: yne_column, source: yne_source, index: yne_i})
            set yne_i to yne_i + 1
        end
        give back yne_out
    end

    to ye_parse_text(ypt_text, ypt_format, ypt_source)
        import yq_engine
        import yq_yaml
        import yq_xml
        import jq_core
        set ypt_parsed_result to yq_engine.ye_parse_text_inner(ypt_text, ypt_format, ypt_source)
        if is_record(ypt_parsed_result) and ypt_parsed_result.ok is yes then
            set ypt_out_finite to jq_core.jq_finite_error(ypt_parsed_result.docs)
            if ypt_out_finite is not "" then
                give back {ok: no, format: ypt_parsed_result.format, docs: [], errors: [{message: ypt_out_finite, line: 1, column: 1, source: ypt_source, index: 0}], message: ypt_out_finite}
            end
        end
        give back ypt_parsed_result
    end

    to ye_parse_text_inner(ypt_text, ypt_format, ypt_source)
        import yq_engine
        import yq_yaml
        import yq_xml
        import jq_core
        if not is_text(ypt_text) then
            give back {ok: no, format: "yaml", docs: [], errors: [{message: "input must be text", line: 1, column: 1, source: ypt_source, index: 0}], message: "input must be text"}
        end
        if length(ypt_text) > YE_MAX_INPUT_CHARS then
            give back {ok: no, format: "yaml", docs: [], errors: [{message: "input is larger than " + to_text(YE_MAX_INPUT_CHARS) + " characters", line: 1, column: 1, source: ypt_source, index: 0}], message: "input is larger than " + to_text(YE_MAX_INPUT_CHARS) + " characters"}
        end
        set ypt_utf8 to jq_core.jq_utf8_error(ypt_text, "input")
        if ypt_utf8 is not "" then
            give back {ok: no, format: "yaml", docs: [], errors: [{message: ypt_utf8, line: 1, column: 1, source: ypt_source, index: 0}], message: ypt_utf8}
        end
        set ypt_bytes to jq_core.jq_utf8_byte_length(ypt_text)
        if ypt_bytes < 0 then
            give back {ok: no, format: "yaml", docs: [], errors: [{message: "input is not valid UTF-8", line: 1, column: 1, source: ypt_source, index: 0}], message: "input is not valid UTF-8"}
        end
        if ypt_bytes > YE_MAX_INPUT_BYTES then
            give back {ok: no, format: "yaml", docs: [], errors: [{message: "input is larger than " + to_text(YE_MAX_INPUT_BYTES) + " bytes", line: 1, column: 1, source: ypt_source, index: 0}], message: "input is larger than " + to_text(YE_MAX_INPUT_BYTES) + " bytes"}
        end
        set ypt_fmt to yq_engine.ye_normalize_format(ypt_format)
        set ypt_explicit to ypt_fmt is not ""
        if ypt_fmt is "" then
            set ypt_fmt to yq_engine.ye_detect_format(ypt_source, ypt_text)
        end
        if ypt_fmt is "json" then
            set ypt_parsed to jq_core.jq_parse_stream(ypt_text)
            set ypt_docs to []
            set ypt_i to 0
            while ypt_i < length(ypt_parsed.records)
                if ypt_parsed.records[ypt_i].ok is yes then
                    set ypt_docs to push(ypt_docs, ypt_parsed.records[ypt_i].value)
                end
                set ypt_i to ypt_i + 1
            end
            if length(ypt_parsed.errors) > 0 then
                if ypt_explicit is no then
                    // Auto-detected JSON may actually be a valid YAML flow
                    // collection; retry with YAML before reporting failure.
                    set ypt_yaml_fallback to yq_yaml.yy_parse_documents(ypt_text)
                    if ypt_yaml_fallback.ok is yes then
                        give back {ok: yes, format: "yaml", docs: ypt_yaml_fallback.docs, errors: [], message: ""}
                    end
                end
                give back {ok: no, format: "json", docs: ypt_docs, errors: yq_engine.ye_normalize_errors(ypt_parsed.errors, ypt_source), message: ypt_parsed.errors[0].message}
            end
            give back {ok: yes, format: "json", docs: ypt_docs, errors: [], message: ""}
        end
        if ypt_fmt is "xml" then
            set ypt_xml to yq_xml.xx_parse_documents(ypt_text)
            if ypt_xml.ok is no then
                give back {ok: no, format: "xml", docs: ypt_xml.docs, errors: yq_engine.ye_normalize_errors(ypt_xml.errors, ypt_source), message: ypt_xml.message}
            end
            give back {ok: yes, format: "xml", docs: ypt_xml.docs, errors: [], message: ""}
        end
        set ypt_yaml to yq_yaml.yy_parse_documents(ypt_text)
        if ypt_yaml.ok is no then
            give back {ok: no, format: "yaml", docs: ypt_yaml.docs, errors: yq_engine.ye_normalize_errors(ypt_yaml.errors, ypt_source), message: ypt_yaml.message}
        end
        give back {ok: yes, format: "yaml", docs: ypt_yaml.docs, errors: [], message: ""}
    end

    // ---- path parsing ------------------------------------------------------
    to ye_read_quoted(yr_text, yr_i)
        import yq_engine
        import yq_yaml
        if yq_engine.ye_char(yr_text, yr_i) is "\"" then
            set yr_dec to yq_yaml.yy_decode_double(yr_text, yr_i)
            if yr_dec.ok is no then
                give back {ok: no, key: "", next: yr_i + 1, message: yr_dec.message}
            end
            give back {ok: yes, key: yr_dec.text, next: yr_dec.next, message: ""}
        end
        if yq_engine.ye_char(yr_text, yr_i) is "'" then
            set yr_dec2 to yq_yaml.yy_decode_single(yr_text, yr_i)
            if yr_dec2.ok is no then
                give back {ok: no, key: "", next: yr_i + 1, message: yr_dec2.message}
            end
            give back {ok: yes, key: yr_dec2.text, next: yr_dec2.next, message: ""}
        end
        give back {ok: no, key: "", next: yr_i, message: "expected a quoted key"}
    end

    to ye_find_bracket(yf_text, yf_start)
        set yf_i to yf_start + 1
        set yf_depth to 0
        set yf_quote to ""
        while yf_i < length(yf_text)
            set yf_ch to text.slice(yf_text, yf_i, 1)
            if yf_quote is not "" then
                if yf_ch is "\\" and yf_quote is "\"" then
                    set yf_i to yf_i + 2
                else if yf_ch is yf_quote then
                    set yf_quote to ""
                    set yf_i to yf_i + 1
                else
                    set yf_i to yf_i + 1
                end
            else if yf_ch is "\"" or yf_ch is "'" then
                set yf_quote to yf_ch
                set yf_i to yf_i + 1
            else if yf_ch is "[" then
                set yf_depth to yf_depth + 1
                set yf_i to yf_i + 1
            else if yf_ch is "]" then
                if yf_depth is 0 then
                    give back {ok: yes, close: yf_i, message: ""}
                end
                set yf_depth to yf_depth - 1
                set yf_i to yf_i + 1
            else
                set yf_i to yf_i + 1
            end
        end
        give back {ok: no, close: yf_i, message: "unterminated '[' in path expression"}
    end

    to ye_is_int_text(yit_text)
        import yq_engine
        if not is_text(yit_text) or length(yit_text) is 0 then
            give back no
        end
        set yit_i to 0
        if yq_engine.ye_char(yit_text, 0) is "-" then
            if length(yit_text) is 1 then
                give back no
            end
            set yit_i to 1
        end
        while yit_i < length(yit_text)
            set yit_ch to yq_engine.ye_char(yit_text, yit_i)
            if text.contains("0123456789", yit_ch) is no then
                give back no
            end
            set yit_i to yit_i + 1
        end
        give back yes
    end

    to ye_parse_slice(ys_text)
        import yq_engine
        set ys_raw to yq_engine.ye_trim(ys_text)
        set ys_colon to -1
        set ys_quote to ""
        set ys_i to 0
        while ys_i < length(ys_raw)
            set ys_ch to text.slice(ys_raw, ys_i, 1)
            if ys_quote is not "" then
                if ys_ch is "\\" and ys_quote is "\"" then
                    set ys_i to ys_i + 2
                else if ys_ch is ys_quote then
                    set ys_quote to ""
                    set ys_i to ys_i + 1
                else
                    set ys_i to ys_i + 1
                end
            else if ys_ch is "\"" or ys_ch is "'" then
                set ys_quote to ys_ch
                set ys_i to ys_i + 1
            else if ys_ch is ":" then
                set ys_colon to ys_i
                break
            else
                set ys_i to ys_i + 1
            end
        end
        if ys_colon < 0 then
            give back {ok: no, start: nothing, stop: nothing, message: "invalid slice"}
        end
        set ys_left to yq_engine.ye_trim(text.slice(ys_raw, 0, ys_colon))
        set ys_right to yq_engine.ye_trim(text.slice(ys_raw, ys_colon + 1, length(ys_raw) - ys_colon - 1))
        set ys_start to nothing
        set ys_stop to nothing
        if ys_left is not "" then
            if yq_engine.ye_is_int_text(ys_left) is no then
                give back {ok: no, start: nothing, stop: nothing, message: "slice start must be a bounded integer"}
            end
            if length(ys_left) > 6 then
                give back {ok: no, start: nothing, stop: nothing, message: "path index exceeds the supported range"}
            end
            try
                set ys_start to to_number(ys_left)
            catch error
                give back {ok: no, start: nothing, stop: nothing, message: "slice start must be an integer"}
            end
            if not is_number(ys_start) or math.floor(ys_start) is not ys_start then
                give back {ok: no, start: nothing, stop: nothing, message: "slice start must be an integer"}
            end
            set ys_start to math.floor(ys_start)
            if ys_start < -YE_MAX_INDEX or ys_start > YE_MAX_INDEX then
                give back {ok: no, start: nothing, stop: nothing, message: "path index exceeds the supported range"}
            end
        end
        if ys_right is not "" then
            if yq_engine.ye_is_int_text(ys_right) is no then
                give back {ok: no, start: nothing, stop: nothing, message: "slice end must be a bounded integer"}
            end
            if length(ys_right) > 6 then
                give back {ok: no, start: nothing, stop: nothing, message: "path index exceeds the supported range"}
            end
            try
                set ys_stop to to_number(ys_right)
            catch error
                give back {ok: no, start: nothing, stop: nothing, message: "slice end must be an integer"}
            end
            if not is_number(ys_stop) or math.floor(ys_stop) is not ys_stop then
                give back {ok: no, start: nothing, stop: nothing, message: "slice end must be an integer"}
            end
            set ys_stop to math.floor(ys_stop)
            if ys_stop < -YE_MAX_INDEX or ys_stop > YE_MAX_INDEX then
                give back {ok: no, start: nothing, stop: nothing, message: "path index exceeds the supported range"}
            end
        end
        give back {ok: yes, start: ys_start, stop: ys_stop, message: ""}
    end

    to ye_parse_path(yp_text)
        import yq_engine
        if not is_text(yp_text) then
            give back {ok: no, segs: [], message: "path expression must be text"}
        end
        if length(yp_text) > YE_MAX_PATH_CHARS then
            give back {ok: no, segs: [], message: "path expression exceeds " + to_text(YE_MAX_PATH_CHARS) + " characters"}
        end
        set yp_source to yq_engine.ye_trim(yp_text)
        if yp_source is "" then
            give back {ok: no, segs: [], message: "empty path expression"}
        end
        set yp_segs to []
        set yp_i to 0
        set yp_started to no
        while yp_i < length(yp_source)
            set yp_ch to text.slice(yp_source, yp_i, 1)
            if yp_ch is " " or yp_ch is "\t" or yp_ch is "\r" or yp_ch is "\n" then
                set yp_i to yp_i + 1
            else if yp_ch is "." then
                if yq_engine.ye_char(yp_source, yp_i + 1) is "." then
                    set yp_segs to push(yp_segs, {kind: "descend"})
                    set yp_i to yp_i + 2
                    set yp_started to yes
                else
                    set yp_i to yp_i + 1
                    set yp_started to yes
                    set yp_next to yq_engine.ye_char(yp_source, yp_i)
                    if yp_next is "[" then
                        set yp_keep to yes
                    else if yp_next is "\"" or yp_next is "'" then
                        set yp_quoted to yq_engine.ye_read_quoted(yp_source, yp_i)
                        if yp_quoted.ok is no then
                            give back {ok: no, segs: yp_segs, message: yp_quoted.message}
                        end
                        set yp_segs to push(yp_segs, {kind: "key", key: yp_quoted.key})
                        set yp_i to yp_quoted.next
                    else if yp_next is "" or yp_next is "." or yp_next is " " then
                        set yp_dummy to yes
                    else
                        set yp_name to yq_engine.ye_read_name(yp_source, yp_i)
                        if yp_name.name is "" then
                            give back {ok: no, segs: yp_segs, message: "expected a field name after '.'"}
                        end
                        set yp_segs to push(yp_segs, {kind: "key", key: yp_name.name})
                        set yp_i to yp_name.next
                    end
                end
            else if yp_ch is "[" then
                set yp_br to yq_engine.ye_find_bracket(yp_source, yp_i)
                if yp_br.ok is no then
                    give back {ok: no, segs: yp_segs, message: yp_br.message}
                end
                set yp_content to yq_engine.ye_trim(text.slice(yp_source, yp_i + 1, yp_br.close - yp_i - 1))
                if yp_content is "" or yp_content is "*" then
                    set yp_segs to push(yp_segs, {kind: "each"})
                else if yq_engine.ye_starts(yp_content, "\"") is yes or yq_engine.ye_starts(yp_content, "'") is yes then
                    set yp_q to yq_engine.ye_read_quoted(yp_content, 0)
                    if yp_q.ok is no then
                        give back {ok: no, segs: yp_segs, message: yp_q.message}
                    end
                    if yq_engine.ye_trim(text.slice(yp_content, yp_q.next, length(yp_content) - yp_q.next)) is not "" then
                        give back {ok: no, segs: yp_segs, message: "invalid quoted key in path expression"}
                    end
                    set yp_segs to push(yp_segs, {kind: "key", key: yp_q.key})
                else if text.contains(yp_content, ":") then
                    set yp_slice to yq_engine.ye_parse_slice(yp_content)
                    if yp_slice.ok is no then
                        give back {ok: no, segs: yp_segs, message: yp_slice.message}
                    end
                    set yp_segs to push(yp_segs, {kind: "slice", start: yp_slice.start, stop: yp_slice.stop})
                else if yq_engine.ye_is_int_text(yp_content) is yes then
                    if length(yp_content) > 6 then
                        give back {ok: no, segs: yp_segs, message: "path index exceeds the supported range"}
                    end
                    set yp_idx to 0
                    try
                        set yp_idx to to_number(yp_content)
                    catch error
                        give back {ok: no, segs: yp_segs, message: "invalid path index"}
                    end
                    if yp_idx < -YE_MAX_INDEX or yp_idx > YE_MAX_INDEX then
                        give back {ok: no, segs: yp_segs, message: "path index exceeds the supported range"}
                    end
                    set yp_segs to push(yp_segs, {kind: "index", index: yp_idx})
                else
                    give back {ok: no, segs: yp_segs, message: "unsupported path segment '[" + yp_content + "]'"}
                end
                set yp_i to yp_br.close + 1
                set yp_started to yes
            else if yp_ch is "*" then
                set yp_segs to push(yp_segs, {kind: "each"})
                set yp_i to yp_i + 1
                set yp_started to yes
            else if yp_ch is "?" then
                set yp_i to yp_i + 1
            else if yp_started is no then
                set yp_name2 to yq_engine.ye_read_name(yp_source, yp_i)
                if yp_name2.name is "" then
                    give back {ok: no, segs: yp_segs, message: "unexpected character '" + yp_ch + "' in path expression"}
                end
                set yp_segs to push(yp_segs, {kind: "key", key: yp_name2.name})
                set yp_i to yp_name2.next
                set yp_started to yes
            else
                give back {ok: no, segs: yp_segs, message: "unexpected character '" + yp_ch + "' in path expression"}
            end
        end
        if length(yp_segs) > YE_MAX_PATH_SEGS then
            give back {ok: no, segs: [], message: "path expression exceeds " + to_text(YE_MAX_PATH_SEGS) + " segments"}
        end
        give back {ok: yes, segs: yp_segs, message: ""}
    end

    to ye_is_name_char(yn_ch)
        if not is_text(yn_ch) or length(yn_ch) is not 1 then
            give back no
        end
        if text.contains("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-", yn_ch) then
            give back yes
        end
        give back no
    end

    to ye_read_name(yn_text, yn_i)
        import yq_engine
        set yn_j to yn_i
        while yn_j < length(yn_text)
            if yq_engine.ye_is_name_char(text.slice(yn_text, yn_j, 1)) is no then
                break
            end
            set yn_j to yn_j + 1
        end
        give back {name: text.slice(yn_text, yn_i, yn_j - yn_i), next: yn_j}
    end

    to ye_normalize_index(ni_value, ni_length)
        if ni_value < 0 then
            give back ni_length + ni_value
        end
        give back ni_value
    end

    to ye_resolve(yr_value, yr_segs)
        import yq_engine
        if length(yr_segs) > YE_MAX_PATH_SEGS then
            give back {ok: no, matches: [], message: "path expression exceeds " + to_text(YE_MAX_PATH_SEGS) + " segments"}
        end
        set yr_states to [{value: yr_value, path: [], index: 0}]
        set yr_head to 0
        set yr_out to []
        set yr_visited to 0
        while yr_head < length(yr_states)
            set yr_visited to yr_visited + 1
            if yr_visited > YE_MAX_STATES then
                give back {ok: no, matches: [], message: "path expansion exceeds the state limit"}
            end
            set yr_state to yr_states[yr_head]
            set yr_head to yr_head + 1
            if yr_state.index >= length(yr_segs) then
                set yr_out to push(yr_out, {path: yr_state.path, value: yr_state.value})
            else
                set yr_seg to yr_segs[yr_state.index]
                if yr_seg.kind is "key" then
                    if is_record(yr_state.value) then
                        if yq_engine.ye_has_key(yr_state.value, yr_seg.key) is yes then
                            set yr_states to push(yr_states, {value: collections.field(yr_state.value, yr_seg.key), path: push(yr_state.path, yr_seg.key), index: yr_state.index + 1})
                        end
                    end
                else if yr_seg.kind is "index" then
                    if is_list(yr_state.value) then
                        set yr_pos to yq_engine.ye_normalize_index(yr_seg.index, length(yr_state.value))
                        if yr_pos >= 0 and yr_pos < length(yr_state.value) then
                            set yr_states to push(yr_states, {value: yr_state.value[yr_pos], path: push(yr_state.path, yr_pos), index: yr_state.index + 1})
                        end
                    end
                else if yr_seg.kind is "each" then
                    if is_list(yr_state.value) then
                        set yr_i to 0
                        while yr_i < length(yr_state.value)
                            if (length(yr_states) - yr_head) + length(yr_out) >= YE_MAX_STATES then
                                give back {ok: no, matches: [], message: "path expansion exceeds the state limit"}
                            end
                            set yr_states to push(yr_states, {value: yr_state.value[yr_i], path: push(yr_state.path, yr_i), index: yr_state.index + 1})
                            set yr_i to yr_i + 1
                        end
                    else if is_record(yr_state.value) then
                        for each yr_key in keys(yr_state.value)
                            if (length(yr_states) - yr_head) + length(yr_out) >= YE_MAX_STATES then
                                give back {ok: no, matches: [], message: "path expansion exceeds the state limit"}
                            end
                            set yr_states to push(yr_states, {value: collections.field(yr_state.value, yr_key), path: push(yr_state.path, yr_key), index: yr_state.index + 1})
                        end
                    end
                else if yr_seg.kind is "slice" then
                    if is_list(yr_state.value) then
                        set yr_len to length(yr_state.value)
                        set yr_start to 0
                        set yr_stop to yr_len
                        if yr_seg.start is not nothing then
                            set yr_start to yq_engine.ye_normalize_index(yr_seg.start, yr_len)
                        end
                        if yr_seg.stop is not nothing then
                            set yr_stop to yq_engine.ye_normalize_index(yr_seg.stop, yr_len)
                        end
                        if yr_start < 0 then
                            set yr_start to 0
                        end
                        if yr_stop > yr_len then
                            set yr_stop to yr_len
                        end
                        set yr_si to yr_start
                        while yr_si < yr_stop
                            if (length(yr_states) - yr_head) + length(yr_out) >= YE_MAX_STATES then
                                give back {ok: no, matches: [], message: "path expansion exceeds the state limit"}
                            end
                            set yr_states to push(yr_states, {value: yr_state.value[yr_si], path: push(yr_state.path, yr_si), index: yr_state.index + 1})
                            set yr_si to yr_si + 1
                        end
                    end
                else if yr_seg.kind is "descend" then
                    set yr_states to push(yr_states, {value: yr_state.value, path: yr_state.path, index: yr_state.index + 1})
                    if is_list(yr_state.value) then
                        set yr_di to 0
                        while yr_di < length(yr_state.value)
                            if (length(yr_states) - yr_head) + length(yr_out) >= YE_MAX_STATES then
                                give back {ok: no, matches: [], message: "path expansion exceeds the state limit"}
                            end
                            set yr_states to push(yr_states, {value: yr_state.value[yr_di], path: push(yr_state.path, yr_di), index: yr_state.index + 1})
                            set yr_di to yr_di + 1
                        end
                    else if is_record(yr_state.value) then
                        for each yr_dkey in keys(yr_state.value)
                            if (length(yr_states) - yr_head) + length(yr_out) >= YE_MAX_STATES then
                                give back {ok: no, matches: [], message: "path expansion exceeds the state limit"}
                            end
                            set yr_states to push(yr_states, {value: collections.field(yr_state.value, yr_dkey), path: push(yr_state.path, yr_dkey), index: yr_state.index + 1})
                        end
                    end
                end
            end
        end
        if length(yr_out) > YE_MAX_STATES then
            give back {ok: no, matches: [], message: "path resolution exceeds the state limit"}
        end
        give back {ok: yes, matches: yr_out, message: ""}
    end

    to ye_concrete_path(yc_segs)
        set yc_path to []
        set yc_i to 0
        while yc_i < length(yc_segs)
            set yc_seg to yc_segs[yc_i]
            if yc_seg.kind is "key" then
                set yc_path to push(yc_path, yc_seg.key)
            else if yc_seg.kind is "index" then
                set yc_path to push(yc_path, yc_seg.index)
            else
                give back nothing
            end
            set yc_i to yc_i + 1
        end
        give back yc_path
    end

    to ye_get_at(yg_value, yg_path)
        set yg_current to yg_value
        set yg_i to 0
        while yg_i < length(yg_path)
            set yg_token to yg_path[yg_i]
            if is_text(yg_token) then
                if is_record(yg_current) is no then
                    give back {found: no, value: nothing}
                end
                if yq_engine.ye_has_key(yg_current, yg_token) is no then
                    give back {found: no, value: nothing}
                end
                set yg_current to collections.field(yg_current, yg_token)
            else
                if is_list(yg_current) is no then
                    give back {found: no, value: nothing}
                end
                set yg_pos to yq_engine.ye_normalize_index(yg_token, length(yg_current))
                if yg_pos < 0 or yg_pos >= length(yg_current) then
                    give back {found: no, value: nothing}
                end
                set yg_current to yg_current[yg_pos]
            end
            set yg_i to yg_i + 1
        end
        give back {found: yes, value: yg_current}
    end

    to ye_sync_nodes_for_child(ysn_record, ysn_key, ysn_value)
        import yq_engine
        if not is_record(ysn_record) then
            give back ysn_record
        end
        if yq_engine.ye_has_key(ysn_record, "+nodes") is no then
            give back ysn_record
        end
        if text.starts_with(ysn_key, "+") then
            give back ysn_record
        end
        set ysn_nodes to collections.field(ysn_record, "+nodes")
        if is_list(ysn_nodes) is no then
            give back ysn_record
        end
        set ysn_values to [ysn_value]
        if is_list(ysn_value) then
            set ysn_values to ysn_value
        end
        set ysn_out to []
        set ysn_index to 0
        set ysn_last to -1
        for each ysn_node in ysn_nodes
            if is_record(ysn_node) and ysn_node.kind is "elem" and ysn_node.name is ysn_key then
                if ysn_index < length(ysn_values) then
                    set ysn_out to push(ysn_out, {kind: "elem", name: ysn_key, value: ysn_values[ysn_index]})
                    set ysn_index to ysn_index + 1
                    set ysn_last to length(ysn_out) - 1
                end
            else
                set ysn_out to push(ysn_out, ysn_node)
            end
        end
        if ysn_index < length(ysn_values) then
            set ysn_rebuilt to []
            set ysn_at to 0
            set ysn_stop to length(ysn_out)
            if ysn_last >= 0 then
                set ysn_stop to ysn_last + 1
            end
            while ysn_at < ysn_stop
                set ysn_rebuilt to push(ysn_rebuilt, ysn_out[ysn_at])
                set ysn_at to ysn_at + 1
            end
            while ysn_index < length(ysn_values)
                set ysn_rebuilt to push(ysn_rebuilt, {kind: "elem", name: ysn_key, value: ysn_values[ysn_index]})
                set ysn_index to ysn_index + 1
            end
            while ysn_at < length(ysn_out)
                set ysn_rebuilt to push(ysn_rebuilt, ysn_out[ysn_at])
                set ysn_at to ysn_at + 1
            end
            set ysn_out to ysn_rebuilt
        end
        set ysn_base to yq_engine.ye_record_without(ysn_record, "+nodes")
        give back yq_engine.ye_set_raw_field(ysn_base, "+nodes", ysn_out)
    end

    to ye_set_raw_field(ysr_record, ysr_key, ysr_value)
        import yq_yaml
        give back yq_yaml.yy_obj_set(ysr_record, ysr_key, ysr_value)
    end

    to ye_sync_nodes_delete(ysd_record, ysd_key)
        import yq_engine
        if not is_record(ysd_record) then
            give back ysd_record
        end
        if text.starts_with(ysd_key, "+") then
            give back ysd_record
        end
        if yq_engine.ye_has_key(ysd_record, "+nodes") is no then
            give back ysd_record
        end
        set ysd_nodes to collections.field(ysd_record, "+nodes")
        if is_list(ysd_nodes) is no then
            give back ysd_record
        end
        set ysd_out to []
        for each ysd_node in ysd_nodes
            if is_record(ysd_node) and ysd_node.kind is "elem" and ysd_node.name is ysd_key then
                set ysd_dummy to yes
            else
                set ysd_out to push(ysd_out, ysd_node)
            end
        end
        give back yq_engine.ye_set_raw_field(ysd_record, "+nodes", ysd_out)
    end

    to ye_concrete_path_error(ycp_doc, ycp_path)
        import yq_engine
        set ycp_cur to ycp_doc
        set ycp_i to 0
        while ycp_i < length(ycp_path)
            set ycp_token to ycp_path[ycp_i]
            if is_text(ycp_token) then
                if is_record(ycp_cur) and yq_engine.ye_has_key(ycp_cur, ycp_token) then
                    set ycp_cur to collections.field(ycp_cur, ycp_token)
                else
                    set ycp_cur to nothing
                end
            else
                if ycp_token < 0 then
                    if is_list(ycp_cur) is no then
                        give back "out of bounds negative array index"
                    end
                    set ycp_pos to yq_engine.ye_normalize_index(ycp_token, length(ycp_cur))
                    if ycp_pos < 0 or ycp_pos >= length(ycp_cur) then
                        give back "out of bounds negative array index"
                    end
                    set ycp_cur to ycp_cur[ycp_pos]
                else
                    if is_list(ycp_cur) then
                        if ycp_token < length(ycp_cur) then
                            set ycp_cur to ycp_cur[ycp_token]
                        else
                            set ycp_cur to nothing
                        end
                    else
                        set ycp_cur to nothing
                    end
                end
            end
            set ycp_i to ycp_i + 1
        end
        give back ""
    end

    to ye_assignment_path_error(ap_doc, ap_path)
        import yq_engine
        set ap_cur to ap_doc
        set ap_i to 0
        while ap_i < length(ap_path)
            set ap_token to ap_path[ap_i]
            if is_text(ap_token) then
                if ap_cur is "" then
                    set ap_cur to nothing
                end
                if ap_cur is not nothing then
                    if is_record(ap_cur) is no then
                        give back "cannot assign key '" + ap_token + "' on " + to_text(type_of(ap_cur))
                    end
                    if yq_engine.ye_has_key(ap_cur, ap_token) is yes then
                        set ap_cur to collections.field(ap_cur, ap_token)
                    else
                        set ap_cur to nothing
                    end
                end
            else
                if is_number(ap_token) is no then
                    give back "array index must be a number"
                end
                if ap_token < -YE_MAX_INDEX or ap_token > YE_MAX_INDEX then
                    give back "path index exceeds the supported range"
                end
                if ap_cur is nothing or ap_cur is "" then
                    if ap_token < 0 then
                        give back "out of bounds negative array index"
                    end
                else
                    if is_list(ap_cur) is no then
                        give back "cannot index " + to_text(type_of(ap_cur)) + " with number"
                    end
                    set ap_pos to yq_engine.ye_normalize_index(ap_token, length(ap_cur))
                    if ap_pos < 0 or ap_pos >= length(ap_cur) then
                        if ap_token < 0 then
                            give back "out of bounds negative array index"
                        end
                        set ap_cur to nothing
                    else
                        set ap_cur to ap_cur[ap_pos]
                    end
                end
            end
            set ap_i to ap_i + 1
        end
        give back ""
    end

    to ye_set_at(ys_value, ys_path, ys_new, ye_ctx)
        import yq_engine
        import yq_yaml
        if length(ys_path) is 0 then
            give back ys_new
        end
        set ys_token to ys_path[0]
        set ys_rest to yq_engine.ye_drop_first(ys_path)
        if is_text(ys_token) then
            set ys_record to ys_value
            if is_record(ys_record) is no then
                set ys_record to {}
            end
            set ys_child to nothing
            if yq_engine.ye_has_key(ys_record, ys_token) is yes then
                set ys_child to collections.field(ys_record, ys_token)
            end
            yq_engine.ye_push(ye_ctx, {value: ys_value, path: ys_path, new: ys_new, token: ys_token, rest: ys_rest, record: ys_record})
            set ys_child to yq_engine.ye_set_at(ys_child, ys_rest, ys_new, ye_ctx)
            set ys_frame to yq_engine.ye_pop(ye_ctx)
            set ys_value to ys_frame.value
            set ys_path to ys_frame.path
            set ys_new to ys_frame.new
            set ys_token to ys_frame.token
            set ys_rest to ys_frame.rest
            set ys_record to ys_frame.record
            set ys_updated to yq_yaml.yy_obj_set(ys_record, ys_token, ys_child)
            give back yq_engine.ye_sync_nodes_for_child(ys_updated, ys_token, ys_child)
        end
        set ys_list to ys_value
        if is_list(ys_list) is no then
            set ys_list to []
        end
        set ys_pos to yq_engine.ye_normalize_index(ys_token, length(ys_list))
        if ys_pos < 0 then
            set ys_pos to 0
        end
        if ys_pos > YE_MAX_INDEX then
            set ys_pos to YE_MAX_INDEX
        end
        yq_engine.ye_push(ye_ctx, {value: ys_value, path: ys_path, new: ys_new, token: ys_token, rest: ys_rest, list: ys_list, pos: ys_pos})
        set ys_child2 to nothing
        if ys_pos < length(ys_list) then
            set ys_child2 to yq_engine.ye_set_at(ys_list[ys_pos], ys_rest, ys_new, ye_ctx)
        else
            set ys_child2 to yq_engine.ye_set_at(nothing, ys_rest, ys_new, ye_ctx)
        end
        set ys_frame2 to yq_engine.ye_pop(ye_ctx)
        set ys_value to ys_frame2.value
        set ys_path to ys_frame2.path
        set ys_new to ys_frame2.new
        set ys_token to ys_frame2.token
        set ys_rest to ys_frame2.rest
        set ys_list to ys_frame2.list
        set ys_pos to ys_frame2.pos
        set ys_out to []
        set ys_i to 0
        while ys_i < length(ys_list)
            if ys_i is ys_pos then
                set ys_out to push(ys_out, ys_child2)
            else
                set ys_out to push(ys_out, ys_list[ys_i])
            end
            set ys_i to ys_i + 1
        end
        if ys_pos >= length(ys_list) then
            while length(ys_out) < ys_pos
                set ys_out to push(ys_out, nothing)
            end
            set ys_out to push(ys_out, ys_child2)
        end
        give back ys_out
    end

    to ye_record_without(yrw_record, yrw_key)
        import yq_engine
        set yrw_names to []
        set yrw_values to []
        for each yrw_name in keys(yrw_record)
            if yrw_name is not yrw_key then
                set yrw_names to push(yrw_names, yrw_name)
                set yrw_values to push(yrw_values, collections.field(yrw_record, yrw_name))
            end
        end
        give back collections.namedtuple(yrw_names, yrw_values)
    end

    to ye_del_at(yd_value, yd_path, ye_ctx)
        import yq_engine
        if length(yd_path) is 0 then
            give back {ok: yes, value: nothing, removed: yes}
        end
        set yd_token to yd_path[0]
        set yd_rest to yq_engine.ye_drop_first(yd_path)
        if is_text(yd_token) then
            if is_record(yd_value) is no then
                give back {ok: yes, value: yd_value, removed: no}
            end
            if yq_engine.ye_has_key(yd_value, yd_token) is no then
                give back {ok: yes, value: yd_value, removed: no}
            end
            if length(yd_rest) is 0 then
                set yd_removed to yq_engine.ye_record_without(yd_value, yd_token)
                set yd_removed to yq_engine.ye_sync_nodes_delete(yd_removed, yd_token)
                give back {ok: yes, value: yd_removed, removed: yes}
            end
            yq_engine.ye_push(ye_ctx, {value: yd_value, path: yd_path, token: yd_token, rest: yd_rest})
            set yd_child to yq_engine.ye_del_at(collections.field(yd_value, yd_token), yd_rest, ye_ctx)
            set yd_frame to yq_engine.ye_pop(ye_ctx)
            set yd_value to yd_frame.value
            set yd_path to yd_frame.path
            set yd_token to yd_frame.token
            set yd_rest to yd_frame.rest
            if yd_child.ok is no then
                give back yd_child
            end
            set yd_out to yq_engine.ye_set_at(yd_value, [yd_token], yd_child.value, ye_ctx)
            give back {ok: yes, value: yd_out, removed: yd_child.removed}
        end
        if is_list(yd_value) is no then
            give back {ok: yes, value: yd_value, removed: no}
        end
        set yd_pos to yq_engine.ye_normalize_index(yd_token, length(yd_value))
        if yd_pos < 0 or yd_pos >= length(yd_value) then
            give back {ok: yes, value: yd_value, removed: no}
        end
        if length(yd_rest) is 0 then
            set yd_list to []
            set yd_i to 0
            while yd_i < length(yd_value)
                if yd_i is not yd_pos then
                    set yd_list to push(yd_list, yd_value[yd_i])
                end
                set yd_i to yd_i + 1
            end
            give back {ok: yes, value: yd_list, removed: yes}
        end
        yq_engine.ye_push(ye_ctx, {value: yd_value, path: yd_path, token: yd_token, rest: yd_rest, pos: yd_pos})
        set yd_child2 to yq_engine.ye_del_at(yd_value[yd_pos], yd_rest, ye_ctx)
        set yd_frame2 to yq_engine.ye_pop(ye_ctx)
        set yd_value to yd_frame2.value
        set yd_path to yd_frame2.path
        set yd_token to yd_frame2.token
        set yd_rest to yd_frame2.rest
        set yd_pos to yd_frame2.pos
        if yd_child2.ok is no then
            give back yd_child2
        end
        set yd_out2 to []
        set yd_j to 0
        while yd_j < length(yd_value)
            if yd_j is yd_pos then
                set yd_out2 to push(yd_out2, yd_child2.value)
            else
                set yd_out2 to push(yd_out2, yd_value[yd_j])
            end
            set yd_j to yd_j + 1
        end
        give back {ok: yes, value: yd_out2, removed: yd_child2.removed}
    end

    // ---- expression scanning ----------------------------------------------
    to ye_split_top(ys_text, ys_separator)
        import yq_engine
        set ys_parts to []
        set ys_chars to []
        set ys_i to 0
        set ys_depth to 0
        set ys_quote to ""
        while ys_i < length(ys_text)
            set ys_ch to text.slice(ys_text, ys_i, 1)
            if ys_quote is not "" then
                set ys_chars to push(ys_chars, ys_ch)
                if ys_ch is "\\" and ys_quote is "\"" then
                    set ys_chars to push(ys_chars, yq_engine.ye_char(ys_text, ys_i + 1))
                    set ys_i to ys_i + 2
                else if ys_ch is ys_quote then
                    set ys_quote to ""
                    set ys_i to ys_i + 1
                else
                    set ys_i to ys_i + 1
                end
            else if ys_ch is "\"" or ys_ch is "'" then
                set ys_quote to ys_ch
                set ys_chars to push(ys_chars, ys_ch)
                set ys_i to ys_i + 1
            else if ys_ch is "#" then
                set ys_chars to push(ys_chars, ys_ch)
                set ys_i to ys_i + 1
                set ys_comment_done to no
                while ys_i < length(ys_text) and ys_comment_done is no
                    set ys_comment_ch to text.slice(ys_text, ys_i, 1)
                    set ys_chars to push(ys_chars, ys_comment_ch)
                    set ys_i to ys_i + 1
                    if ys_comment_ch is "\n" then
                        set ys_comment_done to yes
                    end
                end
            else if ys_ch is "(" or ys_ch is "[" or ys_ch is "{" then
                set ys_depth to ys_depth + 1
                set ys_chars to push(ys_chars, ys_ch)
                set ys_i to ys_i + 1
            else if ys_ch is ")" or ys_ch is "]" or ys_ch is "}" then
                set ys_depth to ys_depth - 1
                set ys_chars to push(ys_chars, ys_ch)
                set ys_i to ys_i + 1
            else if ys_depth is 0 and ys_ch is ys_separator then
                if ys_separator is "|" then
                    set ys_next_ch to yq_engine.ye_char(ys_text, ys_i + 1)
                    set ys_prev_ch to yq_engine.ye_char(ys_text, ys_i - 1)
                    if ys_next_ch is "=" or ys_next_ch is "|" or ys_prev_ch is "|" then
                        set ys_chars to push(ys_chars, ys_ch)
                        set ys_i to ys_i + 1
                    else
                        set ys_parts to push(ys_parts, yq_engine.ye_trim(text.join(ys_chars, "")))
                        set ys_chars to []
                        set ys_i to ys_i + 1
                    end
                else
                    set ys_parts to push(ys_parts, yq_engine.ye_trim(text.join(ys_chars, "")))
                    set ys_chars to []
                    set ys_i to ys_i + 1
                end
            else
                set ys_chars to push(ys_chars, ys_ch)
                set ys_i to ys_i + 1
            end
        end
        set ys_parts to push(ys_parts, yq_engine.ye_trim(text.join(ys_chars, "")))
        set ys_out to []
        for each ys_part in ys_parts
            if ys_part is not "" then
                set ys_out to push(ys_out, ys_part)
            end
        end
        give back ys_out
    end

    to ye_find_assignment(yf_text)
        import yq_engine
        set yf_i to 0
        set yf_depth to 0
        set yf_quote to ""
        while yf_i < length(yf_text)
            set yf_ch to text.slice(yf_text, yf_i, 1)
            if yf_quote is not "" then
                if yf_ch is "\\" and yf_quote is "\"" then
                    set yf_i to yf_i + 2
                else if yf_ch is yf_quote then
                    set yf_quote to ""
                    set yf_i to yf_i + 1
                else
                    set yf_i to yf_i + 1
                end
            else if yf_ch is "\"" or yf_ch is "'" then
                set yf_quote to yf_ch
                set yf_i to yf_i + 1
            else if yf_ch is "#" then
                set yf_i to yf_i + 1
                while yf_i < length(yf_text) and text.slice(yf_text, yf_i, 1) is not "\n"
                    set yf_i to yf_i + 1
                end
            else if yf_ch is "(" or yf_ch is "[" or yf_ch is "{" then
                set yf_depth to yf_depth + 1
                set yf_i to yf_i + 1
            else if yf_ch is ")" or yf_ch is "]" or yf_ch is "}" then
                set yf_depth to yf_depth - 1
                set yf_i to yf_i + 1
            else if yf_depth is 0 then
                set yf_two to yq_engine.ye_char(yf_text, yf_i) + yq_engine.ye_char(yf_text, yf_i + 1)
                set yf_three to yf_two + yq_engine.ye_char(yf_text, yf_i + 2)
                if yf_three is "//=" then
                    give back {found: yes, op: "//=", left: text.slice(yf_text, 0, yf_i), right: text.slice(yf_text, yf_i + 3, length(yf_text) - yf_i - 3), index: yf_i}
                else if yf_two is "|=" or yf_two is "+=" or yf_two is "-=" or yf_two is "*=" or yf_two is "/=" then
                    give back {found: yes, op: yf_two, left: text.slice(yf_text, 0, yf_i), right: text.slice(yf_text, yf_i + 2, length(yf_text) - yf_i - 2), index: yf_i}
                else if yf_ch is "=" then
                    set yf_prev to yq_engine.ye_char(yf_text, yf_i - 1)
                    set yf_next to yq_engine.ye_char(yf_text, yf_i + 1)
                    if yf_next is not "=" and yf_prev is not "=" and yf_prev is not "!" and yf_prev is not "<" and yf_prev is not ">" and yf_prev is not "/" then
                        give back {found: yes, op: "=", left: text.slice(yf_text, 0, yf_i), right: text.slice(yf_text, yf_i + 1, length(yf_text) - yf_i - 1), index: yf_i}
                    else
                        set yf_i to yf_i + 1
                    end
                else
                    set yf_i to yf_i + 1
                end
            else
                set yf_i to yf_i + 1
            end
        end
        give back {found: no, op: "", left: "", right: "", index: -1}
    end

    to ye_normalize_stars(zust_text)
        set zust_parts to []
        set zust_i to 0
        set zust_quote to ""
        while zust_i < length(zust_text)
            set zust_ch to text.slice(zust_text, zust_i, 1)
            if zust_quote is not "" then
                set zust_parts to push(zust_parts, zust_ch)
                if zust_ch is "\\" and zust_quote is "\"" then
                    set zust_parts to push(zust_parts, yq_engine.ye_char(zust_text, zust_i + 1))
                    set zust_i to zust_i + 2
                else if zust_ch is zust_quote then
                    set zust_quote to ""
                    set zust_i to zust_i + 1
                else
                    set zust_i to zust_i + 1
                end
            else if zust_ch is "\"" or zust_ch is "'" then
                set zust_quote to zust_ch
                set zust_parts to push(zust_parts, zust_ch)
                set zust_i to zust_i + 1
            else if zust_ch is "[" and yq_engine.ye_char(zust_text, zust_i + 1) is "*" and yq_engine.ye_char(zust_text, zust_i + 2) is "]" then
                set zust_parts to push(zust_parts, "[]")
                set zust_i to zust_i + 3
            else
                set zust_parts to push(zust_parts, zust_ch)
                set zust_i to zust_i + 1
            end
        end
        give back text.join(zust_parts, "")
    end

    to ye_eval_jq(yj_expression, yj_value)
        import jq_cli
        import yq_engine
        import jq_core
        set yj_input_finite to jq_core.jq_finite_error(yj_value)
        if yj_input_finite is not "" then
            give back {ok: no, values: [], message: yj_input_finite, line: 1, column: 1}
        end
        set yj_normalized to yq_engine.ye_normalize_stars(yj_expression)
        set yj_run to jq_cli.run_filter(yj_normalized, yj_value)
        if yj_run.ok is no then
            give back {ok: no, values: [], message: yj_run.message, line: yj_run.line, column: yj_run.column}
        end
        set yj_out_finite to jq_core.jq_finite_error(yj_run.values)
        if yj_out_finite is not "" then
            give back {ok: no, values: [], message: yj_out_finite, line: 1, column: 1}
        end
        give back {ok: yes, values: yj_run.values, message: ""}
    end

    to ye_number_ok(yno_value)
        if not is_number(yno_value) then
            give back no
        end
        // NaN is the only value that is not equal to itself. Reject it (and
        // infinities) so non-finite values never reach JSON/YAML serializers.
        try
            if yno_value is not yno_value then
                give back no
            end
        catch error of Error yno_equal_problem
            give back no
        end
        try
            set yno_text to to_text(yno_value)
        catch error of Error yno_problem
            give back no
        end
        if not is_text(yno_text) then
            give back no
        end
        if length(yno_text) > YE_MAX_NUMBER_TEXT then
            give back no
        end
        set yno_lower to text.lowercase(yno_text)
        if text.contains(yno_lower, "nan") or text.contains(yno_lower, "inf") then
            give back no
        end
        // Extra guard for runtimes that format infinities as a huge literal.
        try
            if yno_value > 1.7976931348623157e308 or yno_value < -1.7976931348623157e308 then
                give back no
            end
        catch error of Error yno_range_problem
            give back no
        end
        give back yes
    end

    to ye_checked_arith(yca_op, yca_left, yca_right)
        import yq_engine
        import jq_core
        if not is_number(yca_left) or not is_number(yca_right) then
            give back {ok: no, value: nothing, message: "arithmetic requires numbers"}
        end
        if jq_core.jq_number_is_finite(yca_left) is no or jq_core.jq_number_is_finite(yca_right) is no then
            give back {ok: no, value: nothing, message: "arithmetic operand is not finite"}
        end
        set yca_value to nothing
        try
            if yca_op is "+" then
                set yca_value to yca_left + yca_right
            else if yca_op is "-" then
                set yca_value to yca_left - yca_right
            else if yca_op is "*" then
                set yca_value to yca_left * yca_right
            else if yca_op is "/" then
                if yca_right is 0 then
                    give back {ok: no, value: nothing, message: "division by zero"}
                end
                set yca_value to yca_left / yca_right
            else
                give back {ok: no, value: nothing, message: "unsupported arithmetic operator"}
            end
        catch error of Error yca_problem
            give back {ok: no, value: nothing, message: "arithmetic result is out of range"}
        end
        if yq_engine.ye_number_ok(yca_value) is no then
            give back {ok: no, value: nothing, message: "arithmetic result is not a finite number"}
        end
        give back {ok: yes, value: yca_value, message: ""}
    end

    to ye_combine(yc_op, yc_left, yc_right)
        import yq_engine
        import yq_yaml
        if yc_op is "+" then
            if is_list(yc_left) and is_list(yc_right) then
                if length(yc_left) + length(yc_right) > YE_MAX_LIST_LENGTH then
                    give back {ok: no, value: nothing, message: "list result exceeds " + to_text(YE_MAX_LIST_LENGTH) + " elements"}
                end
                give back {ok: yes, value: chain(yc_left, yc_right), message: ""}
            end
            if is_text(yc_left) and is_text(yc_right) then
                if length(yc_left) + length(yc_right) > YE_MAX_STRING_LENGTH then
                    give back {ok: no, value: nothing, message: "string result exceeds " + to_text(YE_MAX_STRING_LENGTH) + " characters"}
                end
                give back {ok: yes, value: yc_left + yc_right, message: ""}
            end
            if yc_left is nothing then
                give back {ok: yes, value: yc_right, message: ""}
            end
            if yc_right is nothing then
                give back {ok: yes, value: yc_left, message: ""}
            end
            if is_record(yc_left) and is_record(yc_right) then
                give back {ok: yes, value: yq_yaml.yy_obj_merge_entries(yc_left, yc_right), message: ""}
            end
            if is_number(yc_left) and is_number(yc_right) then
                give back yq_engine.ye_checked_arith("+", yc_left, yc_right)
            end
            give back {ok: no, value: nothing, message: "cannot add " + to_text(type_of(yc_left)) + " and " + to_text(type_of(yc_right))}
        end
        if yc_op is "-" then
            if is_number(yc_left) and is_number(yc_right) then
                give back yq_engine.ye_checked_arith("-", yc_left, yc_right)
            end
            if is_list(yc_left) and is_list(yc_right) then
                if length(yc_left) * length(yc_right) > YE_MAX_LIST_SUBTRACT_OPS then
                    give back {ok: no, value: nothing, message: "list subtraction is too large"}
                end
                set yc_rest to []
                set yc_i to 0
                while yc_i < length(yc_left)
                    set yc_remove to no
                    set yc_j to 0
                    while yc_j < length(yc_right)
                        if yc_left[yc_i] is yc_right[yc_j] then
                            set yc_remove to yes
                        end
                        set yc_j to yc_j + 1
                    end
                    if yc_remove is no then
                        set yc_rest to push(yc_rest, yc_left[yc_i])
                    end
                    set yc_i to yc_i + 1
                end
                give back {ok: yes, value: yc_rest, message: ""}
            end
            give back {ok: no, value: nothing, message: "cannot subtract " + to_text(type_of(yc_left)) + " and " + to_text(type_of(yc_right))}
        end
        if yc_op is "*" then
            if is_record(yc_left) and is_record(yc_right) then
                set yc_mctx to yq_engine.ye_pool_acquire()
                try
                    yq_engine.ye_ctx_reset(yc_mctx)
                    set yc_mval to yq_engine.ye_merge_two(yc_left, yc_right, yes, yc_mctx)
                    give back {ok: yes, value: yc_mval, message: ""}
                finally
                    yq_engine.ye_pool_release(yc_mctx)
                end
            end
            if is_text(yc_left) and is_number(yc_right) then
                if math.floor(yc_right) is not yc_right or yc_right < 0 or yc_right > YE_MAX_STRING_REPEAT then
                    give back {ok: no, value: nothing, message: "string repetition count must be an integer between 0 and " + to_text(YE_MAX_STRING_REPEAT)}
                end
                if length(yc_left) * yc_right > YE_MAX_STRING_LENGTH then
                    give back {ok: no, value: nothing, message: "string result exceeds " + to_text(YE_MAX_STRING_LENGTH) + " characters"}
                end
                set yc_parts to []
                set yc_r to 0
                while yc_r < yc_right
                    set yc_parts to push(yc_parts, yc_left)
                    set yc_r to yc_r + 1
                end
                give back {ok: yes, value: text.join(yc_parts, ""), message: ""}
            end
            if is_number(yc_left) and is_number(yc_right) then
                give back yq_engine.ye_checked_arith("*", yc_left, yc_right)
            end
            give back {ok: no, value: nothing, message: "cannot multiply " + to_text(type_of(yc_left)) + " and " + to_text(type_of(yc_right))}
        end
        if yc_op is "/" then
            if is_text(yc_left) and is_text(yc_right) then
                if yc_right is "" then
                    give back {ok: no, value: nothing, message: "division by zero"}
                end
                set yc_split to yq_engine.ye_split_bounded(yc_left, yc_right)
                if yc_split.ok is no then
                    give back {ok: no, value: nothing, message: yc_split.message}
                end
                give back {ok: yes, value: yc_split.value, message: ""}
            end
            if is_number(yc_left) and is_number(yc_right) then
                if yc_right is 0 then
                    give back {ok: no, value: nothing, message: "division by zero"}
                end
                give back yq_engine.ye_checked_arith("/", yc_left, yc_right)
            end
            give back {ok: no, value: nothing, message: "cannot divide " + to_text(type_of(yc_left)) + " by " + to_text(type_of(yc_right))}
        end
        give back {ok: no, value: nothing, message: "unsupported operator '" + to_text(yc_op) + "'"}
    end

    to ye_apply_assignment(ya_doc, ya_part, ya_ctx)
        import yq_engine
        set ya_found to yq_engine.ye_find_assignment(ya_part)
        if ya_found.found is no then
            give back {ok: no, doc: ya_doc, mutated: no, message: "not an assignment expression"}
        end
        set ya_left to yq_engine.ye_trim(ya_found.left)
        set ya_right to yq_engine.ye_trim(ya_found.right)
        if ya_left is "" then
            give back {ok: no, doc: ya_doc, mutated: yes, message: "assignment is missing a target path"}
        end
        set ya_parsed to yq_engine.ye_parse_path(ya_left)
        if ya_parsed.ok is no then
            give back {ok: no, doc: ya_doc, mutated: yes, message: ya_parsed.message}
        end
        set ya_doc to ya_doc
        set ya_resolve to yq_engine.ye_resolve(ya_doc, ya_parsed.segs)
        if ya_resolve.ok is no then
            give back {ok: no, doc: ya_doc, mutated: yes, message: ya_resolve.message}
        end
        set ya_targets to ya_resolve.matches
        if length(ya_targets) is 0 then
            set ya_concrete0 to yq_engine.ye_concrete_path(ya_parsed.segs)
            if ya_concrete0 is not nothing then
                set ya_cerr0 to yq_engine.ye_concrete_path_error(ya_doc, ya_concrete0)
                if ya_cerr0 is not "" then
                    give back {ok: no, doc: ya_doc, mutated: yes, message: ya_cerr0}
                end
                set ya_aerr0 to yq_engine.ye_assignment_path_error(ya_doc, ya_concrete0)
                if ya_aerr0 is not "" then
                    give back {ok: no, doc: ya_doc, mutated: no, message: ya_aerr0}
                end
            end
        else
            set ya_vt to 0
            while ya_vt < length(ya_targets)
                set ya_aerr to yq_engine.ye_assignment_path_error(ya_doc, ya_targets[ya_vt].path)
                if ya_aerr is not "" then
                    give back {ok: no, doc: ya_doc, mutated: no, message: ya_aerr}
                end
                set ya_vt to ya_vt + 1
            end
        end
        if ya_found.op is "=" then
            set ya_eval to yq_engine.ye_eval_jq(ya_right, ya_doc)
            if ya_eval.ok is no then
                give back {ok: no, doc: ya_doc, mutated: yes, message: ya_eval.message, line: ya_eval.line, column: ya_eval.column}
            end
            set ya_new to nothing
            if length(ya_eval.values) > 0 then
                set ya_new to ya_eval.values[0]
            end
            if length(ya_targets) is 0 then
                set ya_concrete to yq_engine.ye_concrete_path(ya_parsed.segs)
                if ya_concrete is not nothing then
                    set ya_cerr to yq_engine.ye_concrete_path_error(ya_doc, ya_concrete)
                    if ya_cerr is not "" then
                        give back {ok: no, doc: ya_doc, mutated: yes, message: ya_cerr}
                    end
                    set ya_doc to yq_engine.ye_set_at(ya_doc, ya_concrete, ya_new, ya_ctx)
                end
                give back {ok: yes, doc: ya_doc, mutated: yes, message: ""}
            end
            set ya_t to 0
            while ya_t < length(ya_targets)
                set ya_doc to yq_engine.ye_set_at(ya_doc, ya_targets[ya_t].path, ya_new, ya_ctx)
                set ya_t to ya_t + 1
            end
            give back {ok: yes, doc: ya_doc, mutated: yes, message: ""}
        end
        if ya_found.op is "|=" then
            if length(ya_targets) is 0 then
                give back {ok: yes, doc: ya_doc, mutated: yes, message: ""}
            end
            set ya_t2 to 0
            while ya_t2 < length(ya_targets)
                set ya_current to yq_engine.ye_get_at(ya_doc, ya_targets[ya_t2].path)
                set ya_val to nothing
                if ya_current.found is yes then
                    set ya_val to ya_current.value
                end
                set ya_eval2 to yq_engine.ye_eval_jq(ya_right, ya_val)
                if ya_eval2.ok is no then
                    give back {ok: no, doc: ya_doc, mutated: yes, message: ya_eval2.message, line: ya_eval2.line, column: ya_eval2.column}
                end
                set ya_new2 to nothing
                if length(ya_eval2.values) > 0 then
                    set ya_new2 to ya_eval2.values[0]
                end
                set ya_doc to yq_engine.ye_set_at(ya_doc, ya_targets[ya_t2].path, ya_new2, ya_ctx)
                set ya_t2 to ya_t2 + 1
            end
            give back {ok: yes, doc: ya_doc, mutated: yes, message: ""}
        end
        if ya_found.op is "//=" then
            if length(ya_targets) is 0 then
                set ya_eval3m to yq_engine.ye_eval_jq(ya_right, ya_doc)
                if ya_eval3m.ok is no then
                    give back {ok: no, doc: ya_doc, mutated: yes, message: ya_eval3m.message, line: ya_eval3m.line, column: ya_eval3m.column}
                end
                set ya_new3m to nothing
                if length(ya_eval3m.values) > 0 then
                    set ya_new3m to ya_eval3m.values[0]
                end
                set ya_concrete3 to yq_engine.ye_concrete_path(ya_parsed.segs)
                if ya_concrete3 is not nothing then
                    set ya_cerr3 to yq_engine.ye_concrete_path_error(ya_doc, ya_concrete3)
                    if ya_cerr3 is not "" then
                        give back {ok: no, doc: ya_doc, mutated: yes, message: ya_cerr3}
                    end
                    set ya_cur3m to yq_engine.ye_get_at(ya_doc, ya_concrete3)
                    if ya_cur3m.found is no or ya_cur3m.value is nothing or ya_cur3m.value is no then
                        set ya_doc to yq_engine.ye_set_at(ya_doc, ya_concrete3, ya_new3m, ya_ctx)
                    end
                end
                give back {ok: yes, doc: ya_doc, mutated: yes, message: ""}
            end
            set ya_t3 to 0
            while ya_t3 < length(ya_targets)
                set ya_cur3 to yq_engine.ye_get_at(ya_doc, ya_targets[ya_t3].path)
                if ya_cur3.found is no or ya_cur3.value is nothing or ya_cur3.value is no then
                    set ya_eval3 to yq_engine.ye_eval_jq(ya_right, ya_doc)
                    if ya_eval3.ok is no then
                        give back {ok: no, doc: ya_doc, mutated: yes, message: ya_eval3.message, line: ya_eval3.line, column: ya_eval3.column}
                    end
                    set ya_new3 to nothing
                    if length(ya_eval3.values) > 0 then
                        set ya_new3 to ya_eval3.values[0]
                    end
                    set ya_doc to yq_engine.ye_set_at(ya_doc, ya_targets[ya_t3].path, ya_new3, ya_ctx)
                end
                set ya_t3 to ya_t3 + 1
            end
            give back {ok: yes, doc: ya_doc, mutated: yes, message: ""}
        end
        // arithmetic update operators
        set ya_base to "|="
        set ya_binop to ""
        if ya_found.op is "+=" then
            set ya_binop to "+"
        else if ya_found.op is "-=" then
            set ya_binop to "-"
        else if ya_found.op is "*=" then
            set ya_binop to "*"
        else if ya_found.op is "/=" then
            set ya_binop to "/"
        end
        set ya_t4 to 0
        while ya_t4 < length(ya_targets)
            set ya_cur4 to yq_engine.ye_get_at(ya_doc, ya_targets[ya_t4].path)
            set ya_val4 to nothing
            if ya_cur4.found is yes then
                set ya_val4 to ya_cur4.value
            end
            set ya_eval4 to yq_engine.ye_eval_jq(ya_right, ya_doc)
            if ya_eval4.ok is no then
                give back {ok: no, doc: ya_doc, mutated: yes, message: ya_eval4.message, line: ya_eval4.line, column: ya_eval4.column}
            end
            set ya_rhs4 to nothing
            if length(ya_eval4.values) > 0 then
                set ya_rhs4 to ya_eval4.values[0]
            end
            set ya_comb4 to yq_engine.ye_combine(ya_binop, ya_val4, ya_rhs4)
            if ya_comb4.ok is no then
                give back {ok: no, doc: ya_doc, mutated: yes, message: ya_comb4.message}
            end
            set ya_doc to yq_engine.ye_set_at(ya_doc, ya_targets[ya_t4].path, ya_comb4.value, ya_ctx)
            set ya_t4 to ya_t4 + 1
        end
        give back {ok: yes, doc: ya_doc, mutated: yes, message: ""}
    end

    to ye_group_add(yg_groups, yg_token, yg_rest)
        set yg_out to []
        set yg_found to no
        for each yg_group in yg_groups
            if yg_group.token is yg_token then
                set yg_found to yes
                set yg_paths to push(yg_group.paths, yg_rest)
                set yg_remove to yg_group.remove
                if length(yg_rest) is 0 then
                    set yg_remove to yes
                end
                set yg_out to push(yg_out, {token: yg_group.token, paths: yg_paths, remove: yg_remove})
            else
                set yg_out to push(yg_out, yg_group)
            end
        end
        if yg_found is no then
            set yg_remove2 to no
            if length(yg_rest) is 0 then
                set yg_remove2 to yes
            end
            set yg_out to push(yg_out, {token: yg_token, paths: [yg_rest], remove: yg_remove2})
        end
        give back yg_out
    end

    to ye_group_find(yg_groups, yg_token)
        for each yg_group in yg_groups
            if yg_group.token is yg_token then
                give back yg_group
            end
        end
        give back nothing
    end

    to ye_del_many(ydm_value, ydm_paths)
        import yq_engine
        set ydm_ctx to yq_engine.ye_pool_acquire()
        try
            yq_engine.ye_ctx_reset(ydm_ctx)
            give back yq_engine.ye_del_many_ctx(ydm_value, ydm_paths, ydm_ctx)
        finally
            yq_engine.ye_pool_release(ydm_ctx)
        end
    end

    to ye_del_many_ctx(ydm_value, ydm_paths, ydm_ctx)
        import yq_engine
        import yq_yaml
        if length(ydm_paths) is 0 then
            give back ydm_value
        end
        set ydm_groups to []
        for each ydm_path in ydm_paths
            if length(ydm_path) is 0 then
                give back nothing
            end
            set ydm_groups to yq_engine.ye_group_add(ydm_groups, ydm_path[0], yq_engine.ye_drop_first(ydm_path))
        end
        if is_record(ydm_value) then
            set ydm_out to {}
            for each ydm_key in keys(ydm_value)
                set ydm_group to yq_engine.ye_group_find(ydm_groups, ydm_key)
                if ydm_group is nothing then
                    set ydm_out to yq_yaml.yy_obj_set(ydm_out, ydm_key, collections.field(ydm_value, ydm_key))
                else if ydm_group.remove is no then
                    yq_engine.ye_push(ydm_ctx, {value: ydm_value, paths: ydm_paths, groups: ydm_groups, out: ydm_out, key: ydm_key})
                    set ydm_child to yq_engine.ye_del_many_ctx(collections.field(ydm_value, ydm_key), ydm_group.paths, ydm_ctx)
                    set ydm_frame to yq_engine.ye_pop(ydm_ctx)
                    set ydm_value to ydm_frame.value
                    set ydm_paths to ydm_frame.paths
                    set ydm_groups to ydm_frame.groups
                    set ydm_out to ydm_frame.out
                    set ydm_key to ydm_frame.key
                    set ydm_out to yq_yaml.yy_obj_set(ydm_out, ydm_key, ydm_child)
                end
            end
            set ydm_keys2 to keys(ydm_value)
            for each ydm_key2 in ydm_keys2
                set ydm_group2 to yq_engine.ye_group_find(ydm_groups, ydm_key2)
                if ydm_group2 is not nothing and is_text(ydm_key2) and text.starts_with(ydm_key2, "+") is no then
                    if ydm_group2.remove is yes then
                        set ydm_out to yq_engine.ye_sync_nodes_delete(ydm_out, ydm_key2)
                    else if is_record(ydm_out) and yq_engine.ye_has_key(ydm_out, ydm_key2) then
                        set ydm_out to yq_engine.ye_sync_nodes_for_child(ydm_out, ydm_key2, collections.field(ydm_out, ydm_key2))
                    end
                end
            end
            give back ydm_out
        end
        if is_list(ydm_value) then
            set ydm_out2 to []
            set ydm_i to 0
            while ydm_i < length(ydm_value)
                set ydm_group2 to yq_engine.ye_group_find(ydm_groups, ydm_i)
                if ydm_group2 is nothing then
                    set ydm_out2 to push(ydm_out2, ydm_value[ydm_i])
                else if ydm_group2.remove is no then
                    yq_engine.ye_push(ydm_ctx, {value: ydm_value, paths: ydm_paths, groups: ydm_groups, out2: ydm_out2, i: ydm_i})
                    set ydm_child2 to yq_engine.ye_del_many_ctx(ydm_value[ydm_i], ydm_group2.paths, ydm_ctx)
                    set ydm_frame2 to yq_engine.ye_pop(ydm_ctx)
                    set ydm_value to ydm_frame2.value
                    set ydm_paths to ydm_frame2.paths
                    set ydm_groups to ydm_frame2.groups
                    set ydm_out2 to ydm_frame2.out2
                    set ydm_i to ydm_frame2.i
                    set ydm_out2 to push(ydm_out2, ydm_child2)
                end
                set ydm_i to ydm_i + 1
            end
            give back ydm_out2
        end
        give back ydm_value
    end

    to ye_apply_del(yd_doc, yd_part, yd_ctx)
        import yq_engine
        set yd_trim to yq_engine.ye_trim(yd_part)
        if yq_engine.ye_starts(yd_trim, "del(") is no then
            give back {ok: no, doc: yd_doc, mutated: no, message: "not a del expression"}
        end
        if text.ends_with(yd_trim, ")") is no then
            give back {ok: no, doc: yd_doc, mutated: yes, message: "unterminated del(...) expression"}
        end
        set yd_args to yq_engine.ye_trim(text.slice(yd_trim, 4, length(yd_trim) - 5))
        set yd_paths to yq_engine.ye_split_top(yd_args, ",")
        set yd_all_paths to []
        set yd_p to 0
        while yd_p < length(yd_paths)
            set yd_parsed to yq_engine.ye_parse_path(yd_paths[yd_p])
            if yd_parsed.ok is no then
                give back {ok: no, doc: yd_doc, mutated: yes, message: yd_parsed.message}
            end
            set yd_resolved to yq_engine.ye_resolve(yd_doc, yd_parsed.segs)
            if yd_resolved.ok is no then
                give back {ok: no, doc: yd_doc, mutated: yes, message: yd_resolved.message}
            end
            for each yd_match in yd_resolved.matches
                if length(yd_all_paths) >= YE_MAX_STATES then
                    give back {ok: no, doc: yd_doc, mutated: yes, message: "deletion exceeds the target limit"}
                end
                set yd_all_paths to push(yd_all_paths, yd_match.path)
            end
            set yd_p to yd_p + 1
        end
        set yd_new_doc to yq_engine.ye_del_many(yd_doc, yd_all_paths)
        give back {ok: yes, doc: yd_new_doc, mutated: yes, message: ""}
    end

    to ye_is_mutation(ym_expression)
        import yq_engine
        set ym_parts to yq_engine.ye_split_top(ym_expression, "|")
        set ym_i to 0
        while ym_i < length(ym_parts)
            set ym_part to yq_engine.ye_trim(ym_parts[ym_i])
            if yq_engine.ye_starts(ym_part, "del(") is yes then
                give back yes
            end
            if yq_engine.ye_find_assignment(ym_part).found is yes then
                give back yes
            end
            set ym_i to ym_i + 1
        end
        give back no
    end

    to ye_is_pure_path(yp_expression)
        import yq_engine
        set yp_trim to yq_engine.ye_trim(yp_expression)
        if yp_trim is "" then
            give back no
        end
        if yq_engine.ye_starts(yp_trim, ".") is no then
            give back no
        end
        // reject function-style or pipe/comma/constructor expressions
        if text.contains(yp_trim, "(") then
            give back no
        end
        if text.contains(yp_trim, "|") then
            give back no
        end
        if text.contains(yp_trim, ",") then
            give back no
        end
        if text.contains(yp_trim, " ") then
            give back no
        end
        give back yes
    end

    to ye_eval_expression(f34_expression, f34_doc)
        import yq_engine
        import jq_core
        set f34_finite to jq_core.jq_finite_error(f34_doc)
        if f34_finite is not "" then
            give back {ok: no, values: [], mutated: no, doc: f34_doc, message: f34_finite, line: 1, column: 1}
        end
        set f34_ctx to yq_engine.ye_pool_acquire()
        try
            yq_engine.ye_ctx_reset(f34_ctx)
            set f34_res to yq_engine.ye_eval_expression_ctx(f34_expression, f34_doc, f34_ctx)
            if f34_res.ok is yes then
                set f34_out_finite to jq_core.jq_finite_error(f34_res.values)
                if f34_out_finite is not "" then
                    give back {ok: no, values: [], mutated: f34_res.mutated, doc: f34_doc, message: f34_out_finite, line: 1, column: 1}
                end
            end
            give back f34_res
        finally
            yq_engine.ye_pool_release(f34_ctx)
        end
    end

    to ye_eval_expression_ctx(f34_expression, f34_doc, f34_ctx)
        import yq_engine
        import jq_core
        if not is_text(f34_expression) then
            give back {ok: no, values: [], mutated: no, doc: f34_doc, message: "expression must be text", line: 1, column: 1}
        end
        set f34_doc_finite to jq_core.jq_finite_error(f34_doc)
        if f34_doc_finite is not "" then
            give back {ok: no, values: [], mutated: no, doc: f34_doc, message: f34_doc_finite, line: 1, column: 1}
        end
        set f34_parts to yq_engine.ye_split_top(f34_expression, "|")
        if yq_engine.ye_is_mutation(f34_expression) is no then
            if yq_engine.ye_is_pure_path(f34_expression) is yes then
                set f34_p to yq_engine.ye_parse_path(f34_expression)
                if f34_p.ok is yes then
                    set f34_resolved to yq_engine.ye_resolve(f34_doc, f34_p.segs)
                    if f34_resolved.ok is no then
                        give back {ok: no, values: [], mutated: no, doc: f34_doc, message: f34_resolved.message, line: 1, column: 1}
                    end
                    set f34_matches to f34_resolved.matches
                    if length(f34_matches) is 0 then
                        give back {ok: yes, values: [nothing], mutated: no, doc: f34_doc, message: "", line: 1, column: 1}
                    end
                    set f34_vals to []
                    for each f34_match in f34_matches
                        set f34_vals to push(f34_vals, f34_match.value)
                    end
                    give back {ok: yes, values: f34_vals, mutated: no, doc: f34_doc, message: "", line: 1, column: 1}
                end
                if text.contains(f34_p.message, "path index exceeds") then
                    give back {ok: no, values: [], mutated: no, doc: f34_doc, message: f34_p.message, line: 1, column: 1}
                end
            end
            set f34_plain to yq_engine.ye_eval_jq(f34_expression, f34_doc)
            if f34_plain.ok is no then
                give back {ok: no, values: [], mutated: no, doc: f34_doc, message: f34_plain.message, line: f34_plain.line, column: f34_plain.column}
            end
            give back {ok: yes, values: f34_plain.values, mutated: no, doc: f34_doc, message: "", line: 1, column: 1}
        end
        set f34_current to f34_doc
        set f34_values to [f34_doc]
        set f34_i to 0
        while f34_i < length(f34_parts)
            set f34_part to f34_parts[f34_i]
            if yq_engine.ye_starts(f34_part, "del(") is yes then
                set f34_del to yq_engine.ye_apply_del(f34_current, f34_part, f34_ctx)
                if f34_del.ok is no then
                    give back {ok: no, values: [], mutated: yes, doc: f34_current, message: f34_del.message, line: 1, column: 1}
                end
                set f34_current to f34_del.doc
                set f34_values to [f34_current]
            else if yq_engine.ye_find_assignment(f34_part).found is yes then
                set f34_assign to yq_engine.ye_apply_assignment(f34_current, f34_part, f34_ctx)
                if f34_assign.ok is no then
                    give back {ok: no, values: [], mutated: yes, doc: f34_current, message: f34_assign.message, line: 1, column: 1}
                end
                set f34_current to f34_assign.doc
                set f34_values to [f34_current]
            else
                set f34_plain2 to yq_engine.ye_eval_jq(f34_part, f34_current)
                if f34_plain2.ok is no then
                    give back {ok: no, values: [], mutated: yes, doc: f34_current, message: f34_plain2.message, line: f34_plain2.line, column: f34_plain2.column}
                end
                set f34_values to f34_plain2.values
                if length(f34_values) is 1 then
                    set f34_current to f34_values[0]
                else
                    set f34_current to f34_values
                end
            end
            set f34_i to f34_i + 1
        end
        give back {ok: yes, values: f34_values, mutated: yes, doc: f34_current, message: "", line: 1, column: 1}
    end

    // ---- merging -----------------------------------------------------------
    to ye_merge_two(ym_left, ym_right, ym_deep, ye_ctx)
        import yq_engine
        import yq_yaml
        if ym_deep is no then
            if is_record(ym_left) and is_record(ym_right) then
                give back yq_yaml.yy_obj_merge_entries(ym_left, ym_right)
            end
            give back ym_right
        end
        if is_record(ym_left) and is_record(ym_right) then
            set ym_out to {}
            for each ym_key in keys(ym_left)
                set ym_out to yq_yaml.yy_obj_set(ym_out, ym_key, collections.field(ym_left, ym_key))
            end
            for each ym_key2 in keys(ym_right)
                set ym_right_value to collections.field(ym_right, ym_key2)
                if yq_engine.ye_has_key(ym_out, ym_key2) is yes then
                    yq_engine.ye_push(ye_ctx, {left: ym_left, right: ym_right, deep: ym_deep, out: ym_out, key2: ym_key2, rv: ym_right_value})
                    set ym_child to yq_engine.ye_merge_two(collections.field(ym_out, ym_key2), ym_right_value, yes, ye_ctx)
                    set ym_frame to yq_engine.ye_pop(ye_ctx)
                    set ym_left to ym_frame.left
                    set ym_right to ym_frame.right
                    set ym_deep to ym_frame.deep
                    set ym_out to ym_frame.out
                    set ym_key2 to ym_frame.key2
                    set ym_right_value to ym_frame.rv
                    set ym_out to yq_yaml.yy_obj_set(ym_out, ym_key2, ym_child)
                else
                    set ym_out to yq_yaml.yy_obj_set(ym_out, ym_key2, ym_right_value)
                end
            end
            give back ym_out
        end
        if is_list(ym_left) and is_list(ym_right) then
            give back chain(ym_left, ym_right)
        end
        give back ym_right
    end

    to ye_merge_documents(ym_docs, ym_deep)
        import yq_engine
        set ym_ctx to yq_engine.ye_pool_acquire()
        try
            yq_engine.ye_ctx_reset(ym_ctx)
            if length(ym_docs) is 0 then
                give back []
            end
            set ym_current to ym_docs[0]
            set ym_i to 1
            while ym_i < length(ym_docs)
                set ym_current to yq_engine.ye_merge_two(ym_current, ym_docs[ym_i], ym_deep, ym_ctx)
                set ym_i to ym_i + 1
            end
            give back [ym_current]
        finally
            yq_engine.ye_pool_release(ym_ctx)
        end
    end

    to ye_safe_limit(ysl_value, ysl_max)
        if not is_number(ysl_value) then
            give back ysl_max
        end
        try
            if ysl_value is not ysl_value then
                give back ysl_max
            end
            if ysl_value < 1 then
                give back ysl_max
            end
            if ysl_value > ysl_max then
                give back ysl_max
            end
            set ysl_int to math.floor(ysl_value)
            if ysl_int is not ysl_value then
                give back ysl_max
            end
            give back ysl_int
        catch error
            give back ysl_max
        end
    end

    to ye_output_limit(yol_options)
        import yq_engine
        set yol_limit to YE_MAX_OUTPUT_BYTES
        if is_record(yol_options) then
            if yq_engine.ye_has_key(yol_options, "max_output_bytes") then
                set yol_limit to yq_engine.ye_safe_limit(yol_options.max_output_bytes, YE_MAX_OUTPUT_BYTES)
            end
        end
        give back yol_limit
    end

    to ye_output_bytes(yob_text)
        import jq_core
        give back jq_core.jq_text_bytes(yob_text)
    end

    // ---- serialization -----------------------------------------------------
    to ye_serialize_docs(ys_docs, ys_format, ys_options)
        import yq_engine
        import yq_yaml
        import yq_xml
        import jq_core
        set ys_docs_finite to jq_core.jq_finite_error(ys_docs)
        if ys_docs_finite is not "" then
            give back {ok: no, output: "", message: ys_docs_finite}
        end
        set ys_fmt to yq_engine.ye_normalize_format(ys_format)
        if ys_fmt is "" then
            set ys_fmt to "yaml"
        end
        set ys_no_sep to no
        if is_record(ys_options) then
            if yq_engine.ye_has_key(ys_options, "no_doc_separators") and ys_options.no_doc_separators is yes then
                set ys_no_sep to yes
            end
        end
        set ys_max_bytes to yq_engine.ye_output_limit(ys_options)
        if ys_fmt is "yaml" then
            if ys_no_sep is no then
                set ys_rendered to yq_yaml.yy_stringify_documents_checked(ys_docs)
                if ys_rendered.ok is no then
                    give back {ok: no, output: "", message: ys_rendered.message}
                end
                if yq_engine.ye_output_bytes(ys_rendered.output) > ys_max_bytes then
                    give back {ok: no, output: "", message: "output exceeds " + to_text(ys_max_bytes) + " bytes"}
                end
                give back {ok: yes, output: ys_rendered.output, message: ""}
            end
            set ys_parts to []
            set ys_used to 0
            for each ys_doc in ys_docs
                set ys_doc_rendered to yq_yaml.yy_stringify_checked(ys_doc)
                if ys_doc_rendered.ok is no then
                    give back {ok: no, output: "", message: ys_doc_rendered.message}
                end
                set ys_part_bytes to yq_engine.ye_output_bytes(ys_doc_rendered.output) + 1
                set ys_used to ys_used + ys_part_bytes
                if ys_used > ys_max_bytes then
                    give back {ok: no, output: "", message: "output exceeds " + to_text(ys_max_bytes) + " bytes"}
                end
                set ys_parts to push(ys_parts, ys_doc_rendered.output)
            end
            if length(ys_parts) is 0 then
                give back {ok: yes, output: "", message: ""}
            end
            give back {ok: yes, output: text.join(ys_parts, "\n") + "\n", message: ""}
        end
        if ys_fmt is "json" then
            set ys_parts2 to []
            set ys_used2 to 0
            for each ys_doc2 in ys_docs
                set ys_json_part to json.stringify(ys_doc2)
                set ys_used2 to ys_used2 + yq_engine.ye_output_bytes(ys_json_part) + 1
                if ys_used2 > ys_max_bytes then
                    give back {ok: no, output: "", message: "output exceeds " + to_text(ys_max_bytes) + " bytes"}
                end
                set ys_parts2 to push(ys_parts2, ys_json_part)
            end
            if length(ys_parts2) is 0 then
                give back {ok: yes, output: "", message: ""}
            end
            give back {ok: yes, output: text.join(ys_parts2, "\n") + "\n", message: ""}
        end
        if ys_fmt is "xml" then
            if length(ys_docs) > 1 then
                give back {ok: no, output: "", message: "XML output supports one root document at a time"}
            end
            if length(ys_docs) is 0 then
                give back {ok: yes, output: "", message: ""}
            end
            set ys_xml to yq_xml.xx_stringify_checked(ys_docs[0])
            if ys_xml.ok is no then
                give back {ok: no, output: "", message: ys_xml.message}
            end
            if yq_engine.ye_output_bytes(ys_xml.output) > ys_max_bytes then
                give back {ok: no, output: "", message: "output exceeds " + to_text(ys_max_bytes) + " bytes"}
            end
            give back {ok: yes, output: ys_xml.output, message: ""}
        end
        give back {ok: no, output: "", message: "unsupported output format '" + ys_fmt + "'"}
    end

    to ye_render_values(yrv_values, yrv_format, yrv_options)
        import yq_engine
        import jq_core
        if not is_list(yrv_values) then
            give back {ok: no, output: "", message: "values must be a list"}
        end
        set yrv_values_finite to jq_core.jq_finite_error(yrv_values)
        if yrv_values_finite is not "" then
            give back {ok: no, output: "", message: yrv_values_finite}
        end
        set yrv_raw to no
        if is_record(yrv_options) then
            if yq_engine.ye_has_key(yrv_options, "raw_output") and yrv_options.raw_output is yes then
                set yrv_raw to yes
            end
        end
        if yrv_raw is yes then
            set yrv_max_bytes to yq_engine.ye_output_limit(yrv_options)
            set yrv_parts to []
            set yrv_used to 0
            set yrv_j to 0
            while yrv_j < length(yrv_values)
                set yrv_part to ""
                if is_text(yrv_values[yrv_j]) then
                    set yrv_part to yrv_values[yrv_j]
                else
                    set yrv_one to yq_engine.ye_serialize_docs([yrv_values[yrv_j]], yrv_format, yrv_options)
                    if yrv_one.ok is no then
                        give back yrv_one
                    end
                    set yrv_part to yq_engine.ye_trim_right_newlines(yrv_one.output)
                end
                set yrv_used to yrv_used + yq_engine.ye_output_bytes(yrv_part) + 1
                if yrv_used > yrv_max_bytes then
                    give back {ok: no, output: "", message: "output exceeds " + to_text(yrv_max_bytes) + " bytes"}
                end
                set yrv_parts to push(yrv_parts, yrv_part)
                set yrv_j to yrv_j + 1
            end
            if length(yrv_parts) is 0 then
                give back {ok: yes, output: "", message: ""}
            end
            give back {ok: yes, output: text.join(yrv_parts, "\n") + "\n", message: ""}
        end
        give back yq_engine.ye_serialize_docs(yrv_values, yrv_format, yrv_options)
    end

    to ye_trim_right_newlines(yt_text)
        set yt_stop to length(yt_text)
        while yt_stop > 0
            set yt_ch to text.slice(yt_text, yt_stop - 1, 1)
            if yt_ch is "\n" or yt_ch is "\r" then
                set yt_stop to yt_stop - 1
            else
                break
            end
        end
        give back text.slice(yt_text, 0, yt_stop)
    end

    export all
end
