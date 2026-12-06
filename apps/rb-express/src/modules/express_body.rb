import ExpressHttp
import ExpressErrors
module ExpressBody
    constant DEFAULT_LIMIT to 1048576
    constant DEFAULT_CHARSET to "utf-8"
    constant DEFAULT_PARAMETER_LIMIT to 1000
    constant MAX_PARAM_DEPTH to 32
    constant MAX_ARRAY_INDEX to 10000
    constant MAX_BODY_CHUNK_LINE to 8192

    to framing_tokens(ft_headers, ft_name, ft_distinct)
        import ExpressHttp
        set ft_result to []
        set ft_values to ExpressHttp.header_get_all(ft_headers, ft_name)
        for each ft_value in ft_values
            set ft_parts to text.split(to_text(ft_value), ",")
            for each ft_part in ft_parts
                set ft_part_text to trim(ft_part)
                if ft_part_text is "" then
                    if ft_distinct is yes then
                        set ft_result to push(ft_result, ft_part_text)
                    end
                else
                    if ft_distinct is no or contains(ft_result, ft_part_text) is no then
                        set ft_result to push(ft_result, ft_part_text)
                    end
                end
            end
        end
        give back ft_result
    end

    to normalize_options(no_values)
        set no_source to no_values
        if not is_record(no_source) then
            set no_source to {}
        end
        set no_limit to DEFAULT_LIMIT
        if is_number(no_source.limit) then
            set no_limit to floor(no_source.limit)
        end
        if no_limit < 0 then
            set no_limit to DEFAULT_LIMIT
        end
        set no_strict to yes
        if no_source.strict is no then
            set no_strict to no
        end
        set no_extended to no
        if no_source.extended is yes then
            set no_extended to yes
        end
        set no_type to no_source.type
        set no_charset to DEFAULT_CHARSET
        if is_text(no_source.charset) then
            if trim(no_source.charset) is not "" then
                set no_charset to lowercase(trim(no_source.charset))
            end
        end
        set no_parameter_limit to DEFAULT_PARAMETER_LIMIT
        if is_number(no_source.parameter_limit) then
            set no_parameter_limit to floor(no_source.parameter_limit)
        end
        if no_parameter_limit < 0 then
            set no_parameter_limit to DEFAULT_PARAMETER_LIMIT
        end
        set no_array_limit to MAX_ARRAY_INDEX
        if is_number(no_source.array_limit) then
            set no_array_limit to floor(no_source.array_limit)
        end
        if no_array_limit < 0 or no_array_limit > MAX_ARRAY_INDEX then
            set no_array_limit to MAX_ARRAY_INDEX
        end
        give back {
            limit: no_limit,
            strict: no_strict,
            extended: no_extended,
            type: no_type,
            charset: no_charset,
            verify: no_source.verify,
            parameter_limit: no_parameter_limit,
            array_limit: no_array_limit
        }
    end

    to new_body_parser(nbp_kind, nbp_options)
        set nbp_actual_kind to "auto"
        if is_text(nbp_kind) then
            if trim(nbp_kind) is not "" then
                set nbp_actual_kind to lowercase(trim(nbp_kind))
            end
        end
        give back {kind: nbp_actual_kind, options: normalize_options(nbp_options)}
    end

    to new_body(nb_marker)
        give back new_body_parser("auto", nb_marker)
    end

    to content_type_parts(ctp_value)
        set ctp_text to ctp_value
        if not is_text(ctp_text) then
            set ctp_text to ""
        end
        set ctp_parts to text.split(ctp_text, ";")
        set ctp_mime to ""
        if length(ctp_parts) > 0 then
            set ctp_mime to lowercase(trim(ctp_parts[0]))
        end
        set ctp_charset to nothing
        set ctp_boundary to nothing
        set ctp_index to 1
        while ctp_index < length(ctp_parts)
            set ctp_part to trim(ctp_parts[ctp_index])
            set ctp_lower to lowercase(ctp_part)
            if starts_with(ctp_lower, "charset=") then
                set ctp_charset to trim(text.slice(ctp_part, 8, length(ctp_part) - 8))
                set ctp_charset to text.replace(ctp_charset, "\"", "")
                set ctp_charset to text.replace(ctp_charset, "'", "")
                set ctp_charset to lowercase(trim(ctp_charset))
            else if starts_with(ctp_lower, "boundary=") then
                set ctp_boundary to trim(text.slice(ctp_part, 9, length(ctp_part) - 9))
                set ctp_boundary to text.replace(ctp_boundary, "\"", "")
            end
            set ctp_index to ctp_index + 1
        end
        give back {mime: ctp_mime, charset: ctp_charset, boundary: ctp_boundary}
    end

    to type_matches(tm_mime, tm_spec)
        if tm_spec is nothing then
            give back yes
        end
        if is_text(tm_spec) then
            set tm_lower to lowercase(trim(tm_spec))
            if tm_lower is "" or tm_lower is "*" or tm_lower is "*/*" then
                give back yes
            end
            if tm_lower is "json" then
                if tm_mime is "application/json" then
                    give back yes
                end
                if ends_with(tm_mime, "+json") then
                    give back yes
                end
                give back no
            end
            if tm_lower is "urlencoded" or tm_lower is "form" then
                give back tm_mime is "application/x-www-form-urlencoded"
            end
            if tm_lower is "text" then
                give back starts_with(tm_mime, "text/")
            end
            if tm_lower is "raw" then
                give back yes
            end
            if text.index_of(tm_lower, "/") is nothing then
                give back no
            end
            if contains(tm_lower, "*") then
                set tm_prefix to text.replace(tm_lower, "*", "")
                give back starts_with(tm_mime, tm_prefix)
            end
            give back tm_mime is tm_lower
        end
        if is_list(tm_spec) then
            for each tm_entry in tm_spec
                if type_matches(tm_mime, tm_entry) is yes then
                    give back yes
                end
            end
            give back no
        end
        set tm_called to nothing
        try
            set tm_called to tm_spec(tm_mime)
        catch error
            give back no
        end
        give back tm_called is yes
    end

    to detect_mode(dm_parser, dm_mime)
        set dm_kind to lowercase(dm_parser.kind)
        set dm_options to dm_parser.options
        if dm_kind is "auto" then
            if dm_mime is "application/json" or ends_with(dm_mime, "+json") then
                give back "json"
            end
            if dm_mime is "application/x-www-form-urlencoded" then
                give back "urlencoded"
            end
            if starts_with(dm_mime, "text/") then
                give back "text"
            end
            give back "raw"
        end
        if dm_options.type is not nothing then
            if type_matches(dm_mime, dm_options.type) is no then
                give back "skip"
            end
        else if dm_kind is "json" then
            if dm_mime is not "application/json" then
                if ends_with(dm_mime, "+json") is no then
                    give back "skip"
                end
            end
        else if dm_kind is "urlencoded" then
            if dm_mime is not "application/x-www-form-urlencoded" then
                give back "skip"
            end
        else if dm_kind is "text" then
            if starts_with(dm_mime, "text/") is no then
                give back "skip"
            end
        end
        if dm_kind is "json" or dm_kind is "urlencoded" or dm_kind is "text" or dm_kind is "raw" then
            give back dm_kind
        end
        give back "skip"
    end

    to charset_supported(cs_value)
        if cs_value is nothing or cs_value is "" then
            give back yes
        end
        set cs_lower to lowercase(trim(cs_value))
        if cs_lower is "utf-8" or cs_lower is "utf8" then
            give back yes
        end
        if cs_lower is "ascii" or cs_lower is "us-ascii" then
            give back yes
        end
        give back no
    end

    to state_error(se_state, se_status, se_code, se_message, se_details)
        import ExpressErrors
        set se_state.error to ExpressErrors.http_error(se_status, se_message, se_code, se_details)
        set se_state.done to yes
        set se_state.complete to yes
        give back se_state
    end

    to begin_body(bb_parser, bb_request)
        import ExpressHttp
        set bb_actual_parser to bb_parser
        if not is_record(bb_actual_parser) then
            set bb_actual_parser to new_body_parser("auto", bb_parser)
        else if not is_text(bb_actual_parser.kind) then
            set bb_actual_parser to new_body_parser("auto", bb_parser)
        end
        set bb_options to bb_actual_parser.options
        if not is_record(bb_options) then
            set bb_options to normalize_options({})
        end
        set bb_request_value to bb_request
        if not is_record(bb_request_value) then
            set bb_request_value to {headers: [], body: nothing, raw_body: ""}
        end
        set bb_content_type to ExpressHttp.header_get(bb_request_value.headers, "content-type")
        set bb_type_parts to content_type_parts(bb_content_type)
        set bb_mode to detect_mode(bb_actual_parser, bb_type_parts.mime)
        set bb_charset to bb_type_parts.charset
        if bb_charset is nothing then
            set bb_charset to bb_options.charset
        end
        set bb_state to {
            parser: bb_actual_parser,
            request: bb_request_value,
            framing: "none",
            mode: bb_mode,
            content_type: bb_type_parts.mime,
            charset: bb_charset,
            limit: bb_options.limit,
            strict: bb_options.strict,
            extended: bb_options.extended,
            parameter_limit: bb_options.parameter_limit,
            array_limit: bb_options.array_limit,
            verify: bb_options.verify,
            raw_fed: 0,
            body: "",
            leftover: "",
            pending: "",
            remaining: 0,
            chunk_phase: "size",
            chunk_remaining: 0,
            trailers: [],
            done: no,
            complete: no,
            error: nothing,
            value: nothing
        }
        if charset_supported(bb_charset) is no then
            give back state_error(bb_state, 415, "unsupported_charset", "Unsupported charset", {charset: bb_charset})
        end
        set bb_transfer_values to ExpressHttp.header_get_all(bb_request_value.headers, "transfer-encoding")
        set bb_length_values to ExpressHttp.header_get_all(bb_request_value.headers, "content-length")
        set bb_transfer_tokens to framing_tokens(bb_request_value.headers, "transfer-encoding", no)
        set bb_length_tokens to framing_tokens(bb_request_value.headers, "content-length", yes)
        if length(bb_length_values) > 0 and length(bb_length_tokens) is 0 then
            give back state_error(bb_state, 400, "invalid_content_length", "Invalid Content-Length header", {value: ""})
        end
        set bb_empty_length to no
        for each bb_length_token in bb_length_tokens
            if trim(bb_length_token) is "" then
                set bb_empty_length to yes
            end
        end
        if bb_empty_length is yes then
            give back state_error(bb_state, 400, "invalid_content_length", "Invalid Content-Length header", {value: ""})
        end
        if length(bb_length_tokens) > 1 then
            give back state_error(bb_state, 400, "invalid_content_length", "Multiple Content-Length headers", {values: bb_length_tokens})
        end
        if length(bb_transfer_values) > 0 and length(bb_transfer_tokens) is 0 then
            give back state_error(bb_state, 400, "unsupported_transfer_encoding", "Unsupported transfer encoding", {encoding: ""})
        end
        if length(bb_transfer_tokens) > 0 then
            set bb_chunked_tokens to 0
            for each bb_transfer_token in bb_transfer_tokens
                if lowercase(trim(bb_transfer_token)) is "chunked" then
                    set bb_chunked_tokens to bb_chunked_tokens + 1
                else
                    give back state_error(bb_state, 400, "unsupported_transfer_encoding", "Unsupported transfer encoding", {encoding: bb_transfer_token})
                end
            end
            if bb_chunked_tokens > 1 then
                give back state_error(bb_state, 400, "invalid_transfer_encoding", "Multiple chunked transfer encodings", {encoding: join(bb_transfer_tokens, ",")})
            end
            if length(bb_length_tokens) > 0 then
                give back state_error(bb_state, 400, "conflicting_framing", "Content-Length cannot be combined with Transfer-Encoding", {transfer_encoding: join(bb_transfer_tokens, ","), content_length: bb_length_tokens[0]})
            end
            set bb_state.framing to "chunked"
        end
        if bb_state.framing is not "chunked" and length(bb_length_tokens) > 0 then
            set bb_length_header to trim(bb_length_tokens[0])
            if ExpressHttp.is_digit_text(bb_length_header) is no then
                give back state_error(bb_state, 400, "invalid_content_length", "Invalid Content-Length header", {value: bb_length_header})
            end
            set bb_length to nothing
            try
                set bb_length to to_number(bb_length_header)
            catch error
                set bb_length to nothing
            end
            if bb_length is nothing then
                give back state_error(bb_state, 400, "invalid_content_length", "Invalid Content-Length header", {value: bb_length_header})
            end
            set bb_state.framing to "length"
            set bb_state.remaining to floor(bb_length)
            if bb_state.remaining > bb_options.limit then
                give back state_error(bb_state, 413, "payload_too_large", "Payload Too Large", {limit: bb_options.limit, size: bb_state.remaining})
            end
        end
        give back bb_state
    end

    to split_bracket_key(sb_key)
        import ExpressHttp
        set sb_path to []
        set sb_base to ""
        set sb_index to 0
        while sb_index < length(sb_key) and ExpressHttp.char_at(sb_key, sb_index) is not "["
            set sb_base to sb_base + ExpressHttp.char_at(sb_key, sb_index)
            set sb_index to sb_index + 1
        end
        set sb_path to push(sb_path, sb_base)
        while sb_index < length(sb_key)
            if ExpressHttp.char_at(sb_key, sb_index) is "[" then
                set sb_index to sb_index + 1
                set sb_segment to ""
                while sb_index < length(sb_key) and ExpressHttp.char_at(sb_key, sb_index) is not "]"
                    set sb_segment to sb_segment + ExpressHttp.char_at(sb_key, sb_index)
                    set sb_index to sb_index + 1
                end
                if sb_index < length(sb_key) and ExpressHttp.char_at(sb_key, sb_index) is "]" then
                    set sb_index to sb_index + 1
                end
                set sb_path to push(sb_path, sb_segment)
            else
                set sb_index to sb_index + 1
            end
        end
        give back sb_path
    end

    to count_get(cg_counts, cg_key)
        if not is_list(cg_counts) then
            give back 0
        end
        for each cg_entry in cg_counts
            if is_record(cg_entry) then
                if cg_entry.key is cg_key then
                    give back cg_entry.count
                end
            end
        end
        give back 0
    end

    to count_set(cs_counts, cs_key, cs_value)
        set cs_result to []
        set cs_found to no
        if is_list(cs_counts) then
            for each cs_entry in cs_counts
                set cs_matches to no
                if is_record(cs_entry) then
                    if cs_entry.key is cs_key then
                        set cs_matches to yes
                    end
                end
                if cs_matches is yes then
                    set cs_result to push(cs_result, {key: cs_key, count: cs_value})
                    set cs_found to yes
                else
                    set cs_result to push(cs_result, cs_entry)
                end
            end
        end
        if cs_found is no then
            set cs_result to push(cs_result, {key: cs_key, count: cs_value})
        end
        give back cs_result
    end

    to expand_empty_path(ep_path, ep_counts, ep_limit)
        set ep_result to []
        set ep_counts_result to ep_counts
        set ep_index to 0
        while ep_index < length(ep_path)
            set ep_segment to to_text(ep_path[ep_index])
            set ep_key to json.stringify(ep_result)
            if ep_segment is "" then
                set ep_next to count_get(ep_counts_result, ep_key)
                if ep_next > ep_limit then
                    give back {path: ep_result, counts: ep_counts_result, ok: no, message: "array index exceeds limit"}
                end
                set ep_segment to to_text(ep_next)
                set ep_counts_result to count_set(ep_counts_result, ep_key, ep_next + 1)
            else
                set ep_numeric to nothing
                try
                    set ep_numeric to to_number(ep_segment)
                catch error
                    set ep_numeric to nothing
                end
                if ep_numeric is not nothing then
                    if ep_numeric >= 0 and floor(ep_numeric) is ep_numeric then
                        if ep_numeric > ep_limit then
                            give back {path: ep_result, counts: ep_counts_result, ok: no, message: "array index exceeds limit"}
                        end
                        set ep_current to count_get(ep_counts_result, ep_key)
                        if ep_numeric + 1 > ep_current then
                            set ep_counts_result to count_set(ep_counts_result, ep_key, ep_numeric + 1)
                        end
                    end
                end
            end
            set ep_result to push(ep_result, ep_segment)
            set ep_index to ep_index + 1
        end
        give back {path: ep_result, counts: ep_counts_result, ok: yes, message: ""}
    end

    to trie_numeric_index(tni_segment)
        set tni_number to nothing
        try
            set tni_number to to_number(tni_segment)
        catch error
            set tni_number to nothing
        end
        if tni_number is nothing then
            give back nothing
        end
        if tni_number < 0 then
            give back nothing
        end
        if floor(tni_number) is not tni_number then
            give back nothing
        end
        give back tni_number
    end

    to trie_array_next(tan_children)
        set tan_max to -1
        for each tan_child in tan_children
            set tan_number to trie_numeric_index(tan_child.segment)
            if tan_number is not nothing then
                if tan_number > tan_max then
                    set tan_max to tan_number
                end
            end
        end
        if tan_max < 0 then
            give back length(tan_children)
        end
        give back tan_max + 1
    end

    to trie_is_array(tia_children)
        if length(tia_children) is 0 then
            give back no
        end
        set tia_all to yes
        for each tia_child in tia_children
            if trie_numeric_index(tia_child.segment) is nothing then
                set tia_all to no
            end
        end
        give back tia_all
    end

    to trie_find_path(tfp_children, tfp_path)
        set tfp_current to tfp_children
        set tfp_index to 0
        while tfp_index < length(tfp_path)
            set tfp_position to trie_index(tfp_current, tfp_path[tfp_index], 0)
            if tfp_position < 0 then
                give back nothing
            end
            set tfp_current to tfp_current[tfp_position].children
            set tfp_index to tfp_index + 1
        end
        give back tfp_current
    end

    to trie_find_index_child(tfic_children, tfic_index)
        for each tfic_child in tfic_children
            set tfic_number to trie_numeric_index(tfic_child.segment)
            if tfic_number is not nothing and tfic_number is tfic_index then
                give back tfic_child
            end
        end
        give back nothing
    end

    to trie_index(ti_children, ti_segment, ti_start)
        set ti_walk to ti_start
        while ti_walk < length(ti_children)
            if ti_children[ti_walk].segment is ti_segment then
                give back ti_walk
            end
            set ti_walk to ti_walk + 1
        end
        give back -1
    end

    to trie_replace(tr_children, tr_position, tr_node)
        set tr_result to []
        set tr_walk to 0
        while tr_walk < length(tr_children)
            if tr_walk is tr_position then
                set tr_result to push(tr_result, tr_node)
            else
                set tr_result to push(tr_result, tr_children[tr_walk])
            end
            set tr_walk to tr_walk + 1
        end
        give back tr_result
    end

    to trie_with_value(tw_node, tw_value)
        set tw_children to []
        if is_list(tw_node.children) then
            set tw_children to tw_node.children
        end
        if tw_node.has_value is yes then
            if trie_is_array(tw_children) is yes and length(tw_children) > 0 then
                set tw_new_children to push(tw_children, {segment: to_text(trie_array_next(tw_children)), children: [], value: tw_value, has_value: yes})
                give back {segment: tw_node.segment, children: tw_new_children, value: nothing, has_value: no}
            end
            set tw_new_children to [
                {segment: "0", children: tw_children, value: tw_node.value, has_value: yes},
                {segment: "1", children: [], value: tw_value, has_value: yes}
            ]
            give back {segment: tw_node.segment, children: tw_new_children, value: nothing, has_value: no}
        end
        if trie_is_array(tw_children) is yes and length(tw_children) > 0 then
            set tw_new_children to push(tw_children, {segment: to_text(trie_array_next(tw_children)), children: [], value: tw_value, has_value: yes})
            give back {segment: tw_node.segment, children: tw_new_children, value: nothing, has_value: no}
        end
        give back {segment: tw_node.segment, children: tw_children, value: tw_value, has_value: yes}
    end

    to trie_add(ta_children, ta_path, ta_index, ta_value)
        set ta_guard to 0
        while ta_guard < length(ta_path)
            set ta_guard_number to trie_numeric_index(ta_path[ta_guard])
            if ta_guard_number is not nothing then
                if ta_guard_number > MAX_ARRAY_INDEX then
                    give back ta_children
                end
            end
            set ta_guard to ta_guard + 1
        end
        set ta_frames to []
        set ta_current to ta_children
        set ta_level to ta_index
        set ta_stop to length(ta_path)
        set ta_missing to no
        while ta_level < length(ta_path)
            set ta_position to trie_index(ta_current, ta_path[ta_level], 0)
            set ta_frames to push(ta_frames, {children: ta_current, position: ta_position})
            if ta_position < 0 then
                set ta_stop to ta_level
                set ta_missing to yes
                set ta_level to length(ta_path)
            else
                set ta_current to ta_current[ta_position].children
                set ta_level to ta_level + 1
            end
        end
        set ta_last to length(ta_path) - 1
        if ta_missing is no then
            set ta_leaf_frame to ta_frames[ta_last - ta_index]
            set ta_old_leaf to ta_leaf_frame.children[ta_leaf_frame.position]
            set ta_node to trie_with_value(ta_old_leaf, ta_value)
            set ta_level to ta_last
            set ta_root to ta_children
            while ta_level >= ta_index
                set ta_frame to ta_frames[ta_level - ta_index]
                set ta_new_children to trie_replace(ta_frame.children, ta_frame.position, ta_node)
                if ta_level is ta_index then
                    set ta_root to ta_new_children
                else
                    set ta_parent_frame to ta_frames[ta_level - ta_index - 1]
                    set ta_parent_old to ta_parent_frame.children[ta_parent_frame.position]
                    set ta_node to {
                        segment: ta_parent_old.segment,
                        children: ta_new_children,
                        value: ta_parent_old.value,
                        has_value: ta_parent_old.has_value
                    }
                end
                set ta_level to ta_level - 1
            end
            give back ta_root
        end
        set ta_node to {segment: ta_path[ta_last], children: [], value: ta_value, has_value: yes}
        set ta_level to ta_last - 1
        while ta_level >= ta_stop
            set ta_node to {segment: ta_path[ta_level], children: [ta_node], value: nothing, has_value: no}
            set ta_level to ta_level - 1
        end
        if ta_stop is ta_index then
            give back push(ta_children, ta_node)
        end
        set ta_frame_stop to ta_frames[ta_stop - ta_index]
        set ta_new_children to push(ta_frame_stop.children, ta_node)
        set ta_level to ta_stop - 1
        set ta_parent_frame to ta_frames[ta_level - ta_index]
        set ta_parent_old to ta_parent_frame.children[ta_parent_frame.position]
        set ta_node to {
            segment: ta_parent_old.segment,
            children: ta_new_children,
            value: ta_parent_old.value,
            has_value: ta_parent_old.has_value
        }
        set ta_root to ta_children
        while ta_level >= ta_index
            set ta_frame to ta_frames[ta_level - ta_index]
            set ta_updated to trie_replace(ta_frame.children, ta_frame.position, ta_node)
            if ta_level is ta_index then
                set ta_root to ta_updated
            else
                set ta_outer_frame to ta_frames[ta_level - ta_index - 1]
                set ta_outer_old to ta_outer_frame.children[ta_outer_frame.position]
                set ta_node to {
                    segment: ta_outer_old.segment,
                    children: ta_updated,
                    value: ta_outer_old.value,
                    has_value: ta_outer_old.has_value
                }
            end
            set ta_level to ta_level - 1
        end
        give back ta_root
    end

    to trie_render_list(trl_children, trl_index, trl_is_array, trl_parts)
        if trl_index >= length(trl_children) then
            give back trl_parts
        end
        set trl_part to trie_render_child(trl_children[trl_index], trl_is_array)
        give back trie_render_list(trl_children, trl_index + 1, trl_is_array, push(trl_parts, trl_part))
    end

    to trie_render_object(tro_children)
        if trie_is_array(tro_children) is yes then
            set tro_max to -1
            for each tro_child in tro_children
                set tro_number to trie_numeric_index(tro_child.segment)
                if tro_number is not nothing then
                    if tro_number > tro_max then
                        set tro_max to tro_number
                    end
                end
            end
            if tro_max > MAX_ARRAY_INDEX then
                set tro_parts to trie_render_list(tro_children, 0, no, [])
                give back "{" + join(tro_parts, ",") + "}"
            end
            set tro_parts to []
            set tro_index to 0
            while tro_index <= tro_max
                set tro_child to trie_find_index_child(tro_children, tro_index)
                if tro_child is nothing then
                    set tro_parts to push(tro_parts, "null")
                else
                    set tro_parts to push(tro_parts, trie_render_child(tro_child, yes))
                end
                set tro_index to tro_index + 1
            end
            give back "[" + join(tro_parts, ",") + "]"
        end
        set tro_parts to trie_render_list(tro_children, 0, no, [])
        give back "{" + join(tro_parts, ",") + "}"
    end

    to trie_render_child(trc_node, trc_is_array)
        if length(trc_node.children) > 0 then
            set trc_body to trie_render_object(trc_node.children)
            set trc_prefix to json.stringify(trc_node.segment) + ":"
            if trc_is_array is yes then
                set trc_prefix to ""
            end
            give back trc_prefix + trc_body
        end
        set trc_prefix to json.stringify(trc_node.segment) + ":"
        if trc_is_array is yes then
            set trc_prefix to ""
        end
        set trc_value to "null"
        if trc_node.has_value is yes then
            set trc_value to trc_node.value
        end
        give back trc_prefix + trc_value
    end

    to trie_to_json(ttj_children)
        give back trie_render_object(ttj_children)
    end

    to parse_urlencoded(pu_text, pu_extended, pu_options)
        import ExpressHttp
        if not is_text(pu_text) or trim(pu_text) is "" then
            give back {ok: yes, value: {}, message: ""}
        end
        set pu_pairs to ExpressHttp.parse_query(pu_text)
        set pu_limit to DEFAULT_PARAMETER_LIMIT
        if is_record(pu_options) then
            if is_number(pu_options.parameter_limit) then
                set pu_limit to floor(pu_options.parameter_limit)
            end
        end
        if pu_limit < 0 then
            set pu_limit to DEFAULT_PARAMETER_LIMIT
        end
        set pu_array_limit to MAX_ARRAY_INDEX
        if is_record(pu_options) then
            if is_number(pu_options.array_limit) then
                set pu_array_limit to floor(pu_options.array_limit)
            end
        end
        if pu_array_limit < 0 or pu_array_limit > MAX_ARRAY_INDEX then
            set pu_array_limit to MAX_ARRAY_INDEX
        end
        if length(pu_pairs) > pu_limit then
            give back {ok: no, value: nothing, message: "too many parameters"}
        end
        set pu_children to []
        set pu_counts to []
        for each pu_pair in pu_pairs
            set pu_path to [pu_pair.name]
            if pu_extended is yes then
                set pu_path to split_bracket_key(pu_pair.name)
                set pu_expanded to expand_empty_path(pu_path, pu_counts, pu_array_limit)
                if pu_expanded.ok is no then
                    give back {ok: no, value: nothing, message: pu_expanded.message}
                end
                set pu_path to pu_expanded.path
                set pu_counts to pu_expanded.counts
            end
            if length(pu_path) > MAX_PARAM_DEPTH then
                give back {ok: no, value: nothing, message: "parameter nesting too deep"}
            end
            if pu_extended is yes and length(pu_path) > 0 then
                set pu_ancestor to pu_children
                set pu_walk to 0
                set pu_conflict to no
                while pu_walk < length(pu_path) - 1
                    set pu_position to trie_index(pu_ancestor, pu_path[pu_walk], 0)
                    if pu_position < 0 then
                        set pu_walk to length(pu_path)
                    else
                        set pu_ancestor_node to pu_ancestor[pu_position]
                        if pu_ancestor_node.has_value is yes then
                            set pu_conflict to yes
                        end
                        set pu_ancestor to pu_ancestor_node.children
                        set pu_walk to pu_walk + 1
                    end
                end
                if pu_conflict is yes then
                    give back {ok: no, value: nothing, message: "object/array conflict"}
                end
                set pu_last_segment to to_text(pu_path[length(pu_path) - 1])
                if trie_numeric_index(pu_last_segment) is nothing then
                    set pu_target_children to trie_find_path(pu_children, pu_path)
                    if pu_target_children is not nothing then
                        if is_list(pu_target_children) then
                            if length(pu_target_children) > 0 then
                                if trie_is_array(pu_target_children) is yes then
                                    if trie_array_next(pu_target_children) > pu_array_limit then
                                        give back {ok: no, value: nothing, message: "array index exceeds limit"}
                                    end
                                else
                                    give back {ok: no, value: nothing, message: "object/array conflict"}
                                end
                            end
                        end
                    end
                end
            end
            set pu_children to trie_add(pu_children, pu_path, 0, json.stringify(pu_pair.value))
        end
        set pu_json to trie_to_json(pu_children)
        set pu_value to nothing
        try
            set pu_value to json.parse(pu_json)
        catch error of Error pu_problem
            give back {ok: no, value: nothing, message: pu_problem.message}
        end
        give back {ok: yes, value: pu_value, message: ""}
    end

    to finalize_body(fb_final_state)
        if fb_final_state.error is not nothing then
            give back fb_final_state
        end
        set fb_final_state.done to yes
        set fb_final_state.complete to yes
        set fbv_verify to fb_final_state.verify
        if fbv_verify is not nothing and fb_final_state.mode is not "skip" then
            set fbv_result to nothing
            try
                set fbv_result to fbv_verify(fb_final_state.request, fb_final_state.body)
            catch error of Error fbv_problem
                set fb_final_state to state_error(fb_final_state, 400, "verify_failed", "Body verification failed", {reason: fbv_problem.message})
                give back fb_final_state
            end
            set fbv_failed to no
            set fbv_reason to ""
            if fbv_result is no then
                set fbv_failed to yes
            else if is_record(fbv_result) then
                if fbv_result.ok is no then
                    set fbv_failed to yes
                    if is_text(fbv_result.message) then
                        set fbv_reason to fbv_result.message
                    end
                end
            end
            if fbv_failed is yes then
                set fb_final_state to state_error(fb_final_state, 400, "verify_failed", "Body verification failed", {reason: fbv_reason})
                give back fb_final_state
            end
        end
        if fb_final_state.mode is "skip" or fb_final_state.mode is "raw" then
            set fb_final_state.value to fb_final_state.body
            give back fb_final_state
        end
        if fb_final_state.mode is "text" then
            set fb_final_state.value to fb_final_state.body
            give back fb_final_state
        end
        if fb_final_state.mode is "json" then
            if trim(fb_final_state.body) is "" then
                set fb_final_state.value to {}
                give back fb_final_state
            end
            set fb_json_value to nothing
            try
                set fb_json_value to json.parse(fb_final_state.body)
            catch error of Error fb_json_problem
                set fb_final_state to state_error(fb_final_state, 400, "invalid_json", "Invalid JSON body", {reason: fb_json_problem.message})
                give back fb_final_state
            end
            if fb_final_state.strict is yes then
                if not is_record(fb_json_value) and not is_list(fb_json_value) then
                    set fb_final_state to state_error(fb_final_state, 400, "invalid_json", "JSON body must be an object or array", nothing)
                    give back fb_final_state
                end
            end
            set fb_final_state.value to fb_json_value
            give back fb_final_state
        end
        if fb_final_state.mode is "urlencoded" then
            set fb_url to parse_urlencoded(fb_final_state.body, fb_final_state.extended, fb_final_state)
            if fb_url.ok is no then
                set fb_final_state to state_error(fb_final_state, 400, "invalid_urlencoded", "Invalid URL-encoded body", {reason: fb_url.message})
                give back fb_final_state
            end
            set fb_final_state.value to fb_url.value
            give back fb_final_state
        end
        set fb_final_state.value to fb_final_state.body
        give back fb_final_state
    end

    to feed_body(fb_state, fb_chunk)
        import ExpressHttp
        import ExpressErrors
        if not is_record(fb_state) then
            give back {ok: no, state: fb_state, complete: no, need_more: no, error: ExpressErrors.http_error(500, "Body parser state is invalid", "invalid_body_state", nothing)}
        end
        if fb_state.error is not nothing then
            give back {ok: no, state: fb_state, complete: fb_state.complete, need_more: no, error: fb_state.error}
        end
        if fb_state.done is yes then
            if is_text(fb_chunk) then
                set fb_state.leftover to fb_state.leftover + fb_chunk
                set fb_state.raw_fed to fb_state.raw_fed + ExpressHttp.byte_length(fb_chunk)
            end
            give back {ok: yes, state: fb_state, complete: yes, need_more: no, error: nothing}
        end
        if not is_text(fb_chunk) then
            set fb_state to state_error(fb_state, 400, "invalid_body_chunk", "Body chunk must be text", nothing)
            give back {ok: no, state: fb_state, complete: yes, need_more: no, error: fb_state.error}
        end
        set fb_state.raw_fed to fb_state.raw_fed + ExpressHttp.byte_length(fb_chunk)
        if fb_state.framing is "none" then
            set fb_state.body to fb_state.body + fb_chunk
            if ExpressHttp.byte_length(fb_state.body) > fb_state.limit then
                set fb_state to state_error(fb_state, 413, "payload_too_large", "Payload Too Large", {limit: fb_state.limit})
                give back {ok: no, state: fb_state, complete: yes, need_more: no, error: fb_state.error}
            end
            give back {ok: yes, state: fb_state, complete: no, need_more: yes, error: nothing}
        end
        if fb_state.framing is "length" then
            set fb_take_count to fb_state.remaining
            if ExpressHttp.byte_length(fb_chunk) < fb_take_count then
                set fb_take_count to ExpressHttp.byte_length(fb_chunk)
            end
            set fb_taken_result to ExpressHttp.take_bytes_checked(fb_chunk, fb_take_count)
            if fb_taken_result.ok is no then
                set fb_state to state_error(fb_state, 400, "invalid_content_length", "Invalid Content-Length header", {value: to_text(fb_take_count)})
                give back {ok: no, state: fb_state, complete: yes, need_more: no, error: fb_state.error}
            end
            set fb_taken to fb_taken_result.text
            set fb_state.body to fb_state.body + fb_taken
            set fb_state.remaining to fb_state.remaining - fb_take_count
            set fb_leftover to ExpressHttp.slice_safe(fb_chunk, length(fb_taken), length(fb_chunk) - length(fb_taken))
            set fb_state.leftover to fb_state.leftover + fb_leftover
            if ExpressHttp.byte_length(fb_state.body) > fb_state.limit then
                set fb_state to state_error(fb_state, 413, "payload_too_large", "Payload Too Large", {limit: fb_state.limit})
                give back {ok: no, state: fb_state, complete: yes, need_more: no, error: fb_state.error}
            end
            if fb_state.remaining is 0 then
                set fb_state.done to yes
                set fb_state.complete to yes
                set fb_state to finalize_body(fb_state)
            end
            give back {ok: yes, state: fb_state, complete: fb_state.complete, need_more: fb_state.done is no, error: nothing}
        end
        if fb_state.framing is "chunked" then
            set fb_state.pending to fb_state.pending + fb_chunk
            set fb_progress to yes
            while fb_progress is yes and fb_state.done is no and fb_state.error is nothing
                set fb_before to length(fb_state.pending)
                set fb_phase to fb_state.chunk_phase
                if fb_state.chunk_phase is "size" then
                    set fb_newline to text.index_of(fb_state.pending, "\n")
                    if fb_newline is nothing then
                        if length(fb_state.pending) > MAX_BODY_CHUNK_LINE then
                            set fb_state to state_error(fb_state, 400, "invalid_chunk_size", "Chunk size line is too long", nothing)
                        end
                        set fb_progress to no
                    else
                        set fb_line to ExpressHttp.strip_cr(ExpressHttp.slice_safe(fb_state.pending, 0, fb_newline))
                        set fb_state.pending to ExpressHttp.slice_safe(fb_state.pending, fb_newline + 1, length(fb_state.pending) - fb_newline - 1)
                        set fb_semi to text.index_of(fb_line, ";")
                        if fb_semi is not nothing then
                            set fb_line to ExpressHttp.slice_safe(fb_line, 0, fb_semi)
                        end
                        set fb_size to ExpressHttp.hex_to_number(trim(fb_line))
                        if fb_size is nothing then
                            set fb_state to state_error(fb_state, 400, "invalid_chunk_size", "Invalid chunk size", {line: fb_line})
                        else if fb_size is 0 then
                            set fb_state.chunk_phase to "trailer"
                        else
                            set fb_remaining_budget to fb_state.limit - ExpressHttp.byte_length(fb_state.body)
                            if fb_size > fb_remaining_budget then
                                set fb_state to state_error(fb_state, 413, "payload_too_large", "Payload Too Large", {limit: fb_state.limit, size: ExpressHttp.byte_length(fb_state.body) + fb_size})
                            else
                                set fb_state.chunk_remaining to fb_size
                                set fb_state.chunk_phase to "data"
                            end
                        end
                    end
                else if fb_state.chunk_phase is "data" then
                    if fb_state.pending is "" then
                        set fb_progress to no
                    else
                        set fb_available to ExpressHttp.byte_length(fb_state.pending)
                        if fb_available < fb_state.chunk_remaining then
                            set fb_data_budget to fb_state.limit - ExpressHttp.byte_length(fb_state.body)
                            if fb_available > fb_data_budget then
                                set fb_state to state_error(fb_state, 413, "payload_too_large", "Payload Too Large", {limit: fb_state.limit})
                            else
                                set fb_state.body to fb_state.body + fb_state.pending
                                set fb_state.chunk_remaining to fb_state.chunk_remaining - fb_available
                                set fb_state.pending to ""
                                set fb_progress to no
                            end
                        else
                            set fb_chunk_result to ExpressHttp.take_bytes_checked(fb_state.pending, fb_state.chunk_remaining)
                            if fb_chunk_result.ok is no then
                                set fb_state to state_error(fb_state, 400, "invalid_body_encoding", "Invalid body encoding", nothing)
                            else
                                set fb_chunk_text to fb_chunk_result.text
                                set fb_state.body to fb_state.body + fb_chunk_text
                                set fb_consumed_length to length(fb_chunk_text)
                                set fb_state.pending to ExpressHttp.slice_safe(fb_state.pending, fb_consumed_length, length(fb_state.pending) - fb_consumed_length)
                                set fb_state.chunk_remaining to 0
                                set fb_state.chunk_phase to "data_crlf"
                            end
                        end
                        if ExpressHttp.byte_length(fb_state.body) > fb_state.limit then
                            set fb_state to state_error(fb_state, 413, "payload_too_large", "Payload Too Large", {limit: fb_state.limit})
                        end
                    end
                else if fb_state.chunk_phase is "data_crlf" then
                    if starts_with(fb_state.pending, "\r\n") then
                        set fb_state.pending to ExpressHttp.slice_safe(fb_state.pending, 2, length(fb_state.pending) - 2)
                        set fb_state.chunk_phase to "size"
                    else if starts_with(fb_state.pending, "\n") then
                        set fb_state.pending to ExpressHttp.slice_safe(fb_state.pending, 1, length(fb_state.pending) - 1)
                        set fb_state.chunk_phase to "size"
                    else if fb_state.pending is "" or fb_state.pending is "\r" then
                        set fb_progress to no
                    else
                        set fb_state to state_error(fb_state, 400, "invalid_chunk_terminator", "Invalid chunk terminator", nothing)
                    end
                else if fb_state.chunk_phase is "trailer" then
                    set fb_newline to text.index_of(fb_state.pending, "\n")
                    if fb_newline is nothing then
                        if length(fb_state.pending) > MAX_BODY_CHUNK_LINE then
                            set fb_state to state_error(fb_state, 400, "invalid_chunk_trailer", "Chunk trailer line is too long", nothing)
                        end
                        set fb_progress to no
                    else
                        set fb_line to ExpressHttp.strip_cr(ExpressHttp.slice_safe(fb_state.pending, 0, fb_newline))
                        set fb_state.pending to ExpressHttp.slice_safe(fb_state.pending, fb_newline + 1, length(fb_state.pending) - fb_newline - 1)
                        if trim(fb_line) is "" then
                            set fb_state.done to yes
                            set fb_state.complete to yes
                            set fb_state.leftover to fb_state.pending
                            set fb_state.pending to ""
                            set fb_state to finalize_body(fb_state)
                        else
                            set fb_header to ExpressHttp.parse_header_line(fb_line)
                            if fb_header.ok is yes then
                                set fb_state.trailers to push(fb_state.trailers, fb_header.header)
                            else
                                set fb_state to state_error(fb_state, 400, "invalid_chunk_trailer", "Invalid chunk trailer", nothing)
                            end
                        end
                    end
                else
                    set fb_state to state_error(fb_state, 400, "invalid_chunk_phase", "Invalid chunk parser state", nothing)
                end
                if length(fb_state.pending) is fb_before and fb_state.chunk_phase is fb_phase then
                    set fb_progress to no
                end
            end
            if fb_state.error is not nothing then
                give back {ok: no, state: fb_state, complete: yes, need_more: no, error: fb_state.error}
            end
            give back {ok: yes, state: fb_state, complete: fb_state.complete, need_more: fb_state.done is no, error: nothing}
        end
        set fb_state to state_error(fb_state, 400, "invalid_framing", "Invalid body framing", nothing)
        give back {ok: no, state: fb_state, complete: yes, need_more: no, error: fb_state.error}
    end

    to finish_body(fb_finish_state)
        if not is_record(fb_finish_state) then
            give back fb_finish_state
        end
        if fb_finish_state.error is not nothing or fb_finish_state.done is yes then
            give back fb_finish_state
        end
        if fb_finish_state.framing is "length" then
            if fb_finish_state.remaining is 0 then
                set fb_finish_state.done to yes
                set fb_finish_state.complete to yes
                set fb_finish_state to finalize_body(fb_finish_state)
            end
        else if fb_finish_state.framing is "none" then
            set fb_finish_state.done to yes
            set fb_finish_state.complete to yes
            set fb_finish_state to finalize_body(fb_finish_state)
        end
        give back fb_finish_state
    end

    to apply_to_request(ar_state)
        set ar_request to ar_state.request
        if is_record(ar_request) then
            set ar_request.raw_body to ar_state.body
            set ar_request.body_error to ar_state.error
            set ar_request.body_mode to ar_state.mode
            if ar_state.error is nothing then
                set ar_request.body to ar_state.value
            else
                set ar_request.body to nothing
            end
        end
        give back ar_request
    end

    to parse_body(pb_request, pb_chunks, pb_parser)
        import ExpressHttp
        set pb_actual_parser to pb_parser
        if not is_record(pb_actual_parser) then
            set pb_actual_parser to new_body_parser("auto", pb_parser)
        else if not is_text(pb_actual_parser.kind) then
            set pb_actual_parser to new_body_parser("auto", pb_parser)
        end
        set pb_state to begin_body(pb_actual_parser, pb_request)
        set pb_chunk_list to pb_chunks
        if is_text(pb_chunk_list) then
            set pb_chunk_list to [pb_chunk_list]
        end
        if not is_list(pb_chunk_list) then
            set pb_chunk_list to []
        end
        if pb_state.error is nothing then
            for each pb_chunk in pb_chunk_list
                if pb_state.error is nothing then
                    set pb_fed to feed_body(pb_state, pb_chunk)
                    set pb_state to pb_fed.state
                end
            end
        end
        set pb_state to finish_body(pb_state)
        set pb_request_value to apply_to_request(pb_state)
        set pb_consumed to pb_state.raw_fed - ExpressHttp.byte_length(pb_state.leftover)
        if pb_consumed < 0 then
            set pb_consumed to 0
        end
        set pb_ok to pb_state.error is nothing
        give back {
            ok: pb_ok,
            complete: pb_state.done,
            need_more: pb_state.done is no and pb_state.error is nothing,
            consumed: pb_consumed,
            leftover: pb_state.leftover,
            state: pb_state,
            request: pb_request_value,
            body: pb_state.body,
            value: pb_state.value,
            trailers: pb_state.trailers,
            error: pb_state.error,
            message: ""
        }
    end

    to parse_request(pb_raw, pb_parser)
        import ExpressHttp
        set pb_parsed to ExpressHttp.parse_head(pb_raw)
        if pb_parsed.ok is no then
            set pb_status to 400
            if is_number(pb_parsed.status) then
                set pb_status to pb_parsed.status
            end
            set pb_code to "bad_request"
            if is_text(pb_parsed.code) then
                set pb_code to pb_parsed.code
            end
            give back {ok: no, need_more: pb_parsed.need_more, consumed: 0, request: nothing, response: nothing, output: "", error: nothing, status: pb_status, code: pb_code, message: pb_parsed.message}
        end
        set pb_head_length to pb_parsed.head_length
        set pb_body_text to ExpressHttp.slice_safe(pb_raw, pb_head_length, length(pb_raw) - pb_head_length)
        set pb_transfer to ExpressHttp.header_get(pb_parsed.request.headers, "transfer-encoding")
        set pb_length_header to ExpressHttp.header_get(pb_parsed.request.headers, "content-length")
        if pb_transfer is nothing then
            if pb_length_header is nothing then
                set pb_body_text to ""
            end
        end
        set pb_result to parse_body(pb_parsed.request, pb_body_text, pb_parser)
        if pb_result.error is not nothing then
            give back {
                ok: no,
                need_more: no,
                consumed: 0,
                request: pb_result.request,
                response: nothing,
                output: "",
                error: pb_result.error,
                message: pb_result.error.message
            }
        end
        if pb_result.complete is no then
            give back {
                ok: no,
                need_more: yes,
                consumed: 0,
                request: pb_result.request,
                response: nothing,
                output: "",
                error: nothing,
                message: "incomplete body"
            }
        end
        set pb_body_consumed_text to ExpressHttp.take_bytes(pb_body_text, pb_result.consumed)
        give back {
            ok: yes,
            need_more: no,
            consumed: pb_head_length + length(pb_body_consumed_text),
            request: pb_result.request,
            response: nothing,
            output: "",
            body: pb_result.body,
            value: pb_result.value,
            trailers: pb_result.trailers,
            error: nothing,
            message: ""
        }
    end

    to middleware(bm_kind, bm_options)
        import ExpressErrors
        set bm_parser to new_body_parser(bm_kind, bm_options)
        give back to(bm_req, bm_res, bm_next)
            set bm_chunks to []
            if is_record(bm_req) then
                if is_list(bm_req.body_chunks) then
                    set bm_chunks to bm_req.body_chunks
                else if is_text(bm_req.raw_body) then
                    set bm_chunks to [bm_req.raw_body]
                end
            end
            set bm_result to parse_body(bm_req, bm_chunks, bm_parser)
            if bm_result.error is not nothing then
                give back {ok: no, error: bm_result.error, response: nothing, message: bm_result.error.message}
            end
            if bm_result.need_more is yes then
                set bm_error to ExpressErrors.http_error(400, "Incomplete body", "incomplete_body", nothing)
                give back {ok: no, error: bm_error, response: nothing, message: bm_error.message}
            end
            give back bm_next({
                ok: yes,
                request: bm_result.request,
                value: bm_result.value,
                consumed: bm_result.consumed,
                trailers: bm_result.trailers,
                error: nothing
            })
        end
    end

    to body_middleware(bm_marker)
        give back middleware("auto", bm_marker)
    end

    export all
end
