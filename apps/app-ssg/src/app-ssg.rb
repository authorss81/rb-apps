// app-ssg: a static site generator with frontmatter, templates and clean HTML.
//
// Content files are Markdown documents that may begin with a YAML-style
// frontmatter block delimited by `---` lines. Templates use `{{ value }}`,
// `{% if %}`, `{% for %}` and `{% include %}` tags. The renderer always escapes
// interpolated values unless the caller asks for raw output with `{{{ value }}}`.
//
// Redblue stores every function's `set` names in one shared namespace, so each
// function uses a distinct variable prefix. Recursive helpers save and restore
// their working state through a module-level frame stack.
module AppSsg
    constant DEFAULT_CONTENT_DIR to "content"
    constant DEFAULT_OUTPUT_DIR to "public"
    constant DEFAULT_LAYOUT to "layout.html"
    constant CONTENT_EXTENSIONS to [".md", ".markdown"]
    constant PUNCTUATION to "!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~"
    constant PLACEHOLDER_PREFIX to "@@SSGPROTECT"
    constant PLACEHOLDER_SUFFIX to "@@"
    // ---- Small text helpers ----------------------------------------------
    to slice_safe(ss_value, ss_start, ss_count)
        if ss_start < 0 then
            set ss_start to 0
        end
        if ss_start > length(ss_value) then
            give back ""
        end
        set ss_stop to ss_start + ss_count
        if ss_stop > length(ss_value) then
            set ss_stop to length(ss_value)
        end
        if ss_stop < ss_start then
            set ss_stop to ss_start
        end
        give back text.slice(ss_value, ss_start, ss_stop - ss_start)
    end
    to is_blank_impl(ib_value)
        if not is_text(ib_value) then
            give back no
        end
        give back trim(ib_value) is ""
    end
    to char_at_impl(ca_value, ca_index)
        if ca_index < 0 or ca_index >= length(ca_value) then
            give back ""
        end
        give back slice_safe(ca_value, ca_index, 1)
    end
    to repeat_text_impl(rtx_value, rtx_count)
        set rtx_out to ""
        set rtx_i to 0
        while rtx_i < rtx_count
            set rtx_out to rtx_out + rtx_value
            set rtx_i to rtx_i + 1
        end
        give back rtx_out
    end
    to is_digit_char_impl(idc_value)
        if length(idc_value) is not 1 then
            give back no
        end
        give back text.index_of("0123456789", idc_value) is not nothing
    end
    to is_ident_start_impl(iis_value)
        if length(iis_value) is not 1 then
            give back no
        end
        set iis_lower to lowercase(iis_value)
        if iis_lower is not uppercase(iis_value) then
            give back yes
        end
        give back iis_value is "_"
    end
    to is_ident_char_impl(iic_value)
        if is_ident_start_impl(iic_value) is yes then
            give back yes
        end
        if is_digit_char_impl(iic_value) is yes then
            give back yes
        end
        give back iic_value is "." or iic_value is "-"
    end
    to is_space_char_impl(isc_value)
        if isc_value is "" then
            give back yes
        end
        give back isc_value is " " or isc_value is "\t" or isc_value is "\n" or isc_value is "\r"
    end
    to is_punct_char_impl(ipc_value)
        if ipc_value is "" then
            give back no
        end
        give back text.index_of(PUNCTUATION, ipc_value) is not nothing
    end
    to leading_spaces_impl(ls_value)
        set ls_i to 0
        while ls_i < length(ls_value) and char_at_impl(ls_value, ls_i) is " "
            set ls_i to ls_i + 1
        end
        give back ls_i
    end
    to trim_trailing_spaces_impl(tts_value)
        set tts_end to length(tts_value)
        while tts_end > 0 and char_at_impl(tts_value, tts_end - 1) is " "
            set tts_end to tts_end - 1
        end
        give back slice_safe(tts_value, 0, tts_end)
    end
    to trim_trailing_whitespace_impl(ttw_value)
        set ttw_end to length(ttw_value)
        while ttw_end > 0
            set ttw_ch to char_at_impl(ttw_value, ttw_end - 1)
            if ttw_ch is not " " and ttw_ch is not "\t" and ttw_ch is not "\n" and ttw_ch is not "\r" then
                break
            end
            set ttw_end to ttw_end - 1
        end
        give back slice_safe(ttw_value, 0, ttw_end)
    end
    to normalize_newlines_impl(nn_value)
        set nn_out to text.replace(nn_value, "\r\n", "\n")
        set nn_out to text.replace(nn_out, "\r", "\n")
        set nn_out to text.replace(nn_out, "\t", "    ")
        give back nn_out
    end
    to list_at_safe(las_items, las_index)
        if las_index < 0 or las_index >= length(las_items) then
            give back nothing
        end
        give back las_items[las_index]
    end
    to split_lines_impl(sl_value)
        set sl_lines to text.split(sl_value, "\n")
        if length(sl_lines) > 0 and sl_lines[length(sl_lines) - 1] is "" then
            set sl_lines to list_drop_last_impl(sl_lines)
        end
        give back sl_lines
    end
    to list_slice_impl(lsl_items, lsl_start, lsl_count)
        set lsl_out to []
        set lsl_i to lsl_start
        set lsl_stop to lsl_start + lsl_count
        while lsl_i < lsl_stop and lsl_i < length(lsl_items)
            set lsl_out to push(lsl_out, lsl_items[lsl_i])
            set lsl_i to lsl_i + 1
        end
        give back lsl_out
    end
    to list_drop_last_impl(ldl_items)
        if length(ldl_items) is 0 then
            give back []
        end
        give back list_slice_impl(ldl_items, 0, length(ldl_items) - 1)
    end
    to starts_with_word_impl(sww_value, sww_word)
        if length(sww_value) < length(sww_word) then
            give back no
        end
        if lowercase(slice_safe(sww_value, 0, length(sww_word))) is not lowercase(sww_word) then
            give back no
        end
        if length(sww_value) is length(sww_word) then
            give back yes
        end
        set sww_next to char_at_impl(sww_value, length(sww_word))
        give back is_space_char_impl(sww_next)
    end
    to first_word_impl(fw_value)
        set fw_trimmed to trim(fw_value)
        set fw_index to text.index_of(fw_trimmed, " ")
        if fw_index is nothing then
            give back lowercase(fw_trimmed)
        end
        give back lowercase(slice_safe(fw_trimmed, 0, fw_index))
    end
    // ---- HTML escaping ---------------------------------------------------
    to escape_html_impl(eh_value)
        set eh_out to to_text_value_impl(eh_value)
        set eh_out to text.replace(eh_out, "&", "&amp;")
        set eh_out to text.replace(eh_out, "<", "&lt;")
        set eh_out to text.replace(eh_out, ">", "&gt;")
        give back eh_out
    end
    to escape_attr_impl(ea_value)
        set ea_out to to_text_value_impl(ea_value)
        set ea_out to text.replace(ea_out, "&", "&amp;")
        set ea_out to text.replace(ea_out, "<", "&lt;")
        set ea_out to text.replace(ea_out, ">", "&gt;")
        set ea_out to text.replace(ea_out, "\"", "&quot;")
        set ea_out to text.replace(ea_out, "'", "&#39;")
        give back ea_out
    end
    to to_text_value_impl(ttv_value)
        if ttv_value is nothing then
            give back ""
        end
        give back to_text(ttv_value)
    end
    // ---- Truthiness and dynamic maps -------------------------------------
    to truthy_impl(tr_value)
        set tr_type to type_of(tr_value)
        if tr_type is "nothing" then
            give back no
        end
        if tr_type is "yes/no" then
            give back tr_value
        end
        if tr_type is "text" then
            give back tr_value is not ""
        end
        if tr_type is "number" then
            give back tr_value is not 0
        end
        if tr_type is "list" then
            give back length(tr_value) > 0
        end
        give back yes
    end
    to is_map_impl(im_value)
        if not is_record(im_value) then
            give back no
        end
        give back im_value.kind is "map"
    end
    to map_new_impl(mn_value)
        give back {kind: "map", entries: []}
    end
    to map_put_impl(mp_map, mp_key, mp_value)
        set mp_entries to []
        set mp_found to no
        for each mp_pair in mp_map.entries
            if mp_pair[0] is mp_key then
                if mp_found is no then
                    set mp_entries to push(mp_entries, [mp_key, mp_value])
                    set mp_found to yes
                end
            else
                set mp_entries to push(mp_entries, mp_pair)
            end
        end
        if mp_found is no then
            set mp_entries to push(mp_entries, [mp_key, mp_value])
        end
        give back {kind: "map", entries: mp_entries}
    end
    to map_get_impl(mg_map, mg_key)
        if not is_map_impl(mg_map) then
            give back {found: no, value: nothing}
        end
        for each mg_pair in mg_map.entries
            if mg_pair[0] is mg_key then
                give back {found: yes, value: mg_pair[1]}
            end
        end
        give back {found: no, value: nothing}
    end
    to map_keys_impl(mk_map)
        set mk_keys to []
        if not is_map_impl(mk_map) then
            give back mk_keys
        end
        for each mk_pair in mk_map.entries
            set mk_keys to push(mk_keys, mk_pair[0])
        end
        give back mk_keys
    end
    to map_from_record_impl(mfr_value)
        set mfr_map to map_new_impl(nothing)
        if not is_record(mfr_value) then
            give back mfr_map
        end
        for each mfr_key in keys(mfr_value)
            set mfr_map to map_put_impl(mfr_map, mfr_key, collections.field(mfr_value, mfr_key))
        end
        give back mfr_map
    end
    to normalize_context_impl(nc_value)
        if nc_value is nothing then
            give back map_new_impl(nothing)
        end
        if is_map_impl(nc_value) then
            give back nc_value
        end
        if is_record(nc_value) then
            give back map_from_record_impl(nc_value)
        end
        give back map_new_impl(nothing)
    end
    to normalize_partials_impl(np_value)
        if np_value is nothing then
            give back map_new_impl(nothing)
        end
        if is_map_impl(np_value) then
            give back np_value
        end
        if is_record(np_value) then
            give back map_from_record_impl(np_value)
        end
        give back map_new_impl(nothing)
    end
    to field_get_impl(fg_value, fg_name)
        if not is_record(fg_value) then
            give back {found: no, value: nothing}
        end
        for each fg_key in keys(fg_value)
            if fg_key is fg_name then
                give back {found: yes, value: collections.field(fg_value, fg_name)}
            end
        end
        give back {found: no, value: nothing}
    end
    to lookup_segment_impl(lsg_value, lsg_name)
        if is_map_impl(lsg_value) then
            give back map_get_impl(lsg_value, lsg_name).value
        end
        if is_record(lsg_value) then
            give back field_get_impl(lsg_value, lsg_name).value
        end
        if is_list(lsg_value) then
            if regex.is_match(lsg_name, "^[0-9]+$") is yes then
                set lsg_index to to_number(lsg_name)
                if lsg_index >= 0 and lsg_index < length(lsg_value) then
                    give back lsg_value[lsg_index]
                end
            end
        end
        give back nothing
    end
    to lookup_path_impl(lp_context, lp_path)
        set lp_parts to text.split(lp_path, ".")
        if length(lp_parts) is 0 then
            give back nothing
        end
        set lp_value to map_get_impl(normalize_context_impl(lp_context), lp_parts[0]).value
        set lp_index to 1
        while lp_index < length(lp_parts)
            if lp_value is nothing then
                give back nothing
            end
            set lp_value to lookup_segment_impl(lp_value, lp_parts[lp_index])
            set lp_index to lp_index + 1
        end
        give back lp_value
    end
    to context_put_impl(cp_context, cp_name, cp_value)
        give back map_put_impl(normalize_context_impl(cp_context), cp_name, cp_value)
    end
    // ---- Slugs and titles ------------------------------------------------
    to slugify_impl(sg_value)
        set sg_out to lowercase(to_text_value_impl(sg_value))
        set sg_out to regex.replace(sg_out, "[^a-z0-9]+", "-")
        while starts_with(sg_out, "-")
            set sg_out to slice_safe(sg_out, 1, length(sg_out) - 1)
        end
        while ends_with(sg_out, "-")
            set sg_out to slice_safe(sg_out, 0, length(sg_out) - 1)
        end
        if sg_out is "" then
            give back "page"
        end
        give back sg_out
    end
    to capitalize_word_impl(cw_value)
        if cw_value is "" then
            give back ""
        end
        give back uppercase(char_at_impl(cw_value, 0)) + slice_safe(cw_value, 1, length(cw_value) - 1)
    end
    to derive_title_impl(dt_value)
        set dt_words to text.split(text.replace(text.replace(to_text_value_impl(dt_value), "-", " "), "_", " "), " ")
        set dt_out to []
        for each dt_word in dt_words
            if trim(dt_word) is not "" then
                set dt_out to push(dt_out, capitalize_word_impl(dt_word))
            end
        end
        if length(dt_out) is 0 then
            give back "Page"
        end
        give back join(dt_out, " ")
    end
    // ---- Frontmatter -----------------------------------------------------
    to unquote_impl(uq_value)
        set uq_text to trim(uq_value)
        if length(uq_text) < 2 then
            give back uq_text
        end
        set uq_first to char_at_impl(uq_text, 0)
        set uq_last to char_at_impl(uq_text, length(uq_text) - 1)
        if uq_first is not uq_last then
            give back uq_text
        end
        if uq_first is not "\"" and uq_first is not "'" then
            give back uq_text
        end
        set uq_inner to slice_safe(uq_text, 1, length(uq_text) - 2)
        set uq_out to ""
        set uq_i to 0
        while uq_i < length(uq_inner)
            set uq_ch to char_at_impl(uq_inner, uq_i)
            if uq_ch is "\\" and uq_i + 1 < length(uq_inner) then
                set uq_next to char_at_impl(uq_inner, uq_i + 1)
                if uq_next is "n" then
                    set uq_out to uq_out + "\n"
                else if uq_next is "t" then
                    set uq_out to uq_out + "\t"
                else if uq_next is "r" then
                    set uq_out to uq_out + "\r"
                else
                    set uq_out to uq_out + uq_next
                end
                set uq_i to uq_i + 2
            else
                set uq_out to uq_out + uq_ch
                set uq_i to uq_i + 1
            end
        end
        give back uq_out
    end
    to strip_inline_comment_impl(sic_value)
        set sic_quote to ""
        set sic_i to 0
        while sic_i < length(sic_value)
            set sic_ch to char_at_impl(sic_value, sic_i)
            if sic_quote is not "" then
                if sic_ch is "\\" then
                    set sic_i to sic_i + 2
                else if sic_ch is sic_quote then
                    set sic_quote to ""
                    set sic_i to sic_i + 1
                else
                    set sic_i to sic_i + 1
                end
            else if sic_ch is "\"" or sic_ch is "'" then
                set sic_quote to sic_ch
                set sic_i to sic_i + 1
            else if sic_ch is "#" and (sic_i is 0 or is_space_char_impl(char_at_impl(sic_value, sic_i - 1)) is yes) then
                give back trim(slice_safe(sic_value, 0, sic_i))
            else
                set sic_i to sic_i + 1
            end
        end
        give back trim(sic_value)
    end
    to parse_inline_list_impl(pil_value)
        set pil_text to trim(pil_value)
        if length(pil_text) < 2 then
            give back []
        end
        if char_at_impl(pil_text, 0) is not "[" or char_at_impl(pil_text, length(pil_text) - 1) is not "]" then
            give back []
        end
        set pil_inner to slice_safe(pil_text, 1, length(pil_text) - 2)
        if trim(pil_inner) is "" then
            give back []
        end
        set pil_parts to split_top_level_impl(pil_inner, ",")
        set pil_items to []
        for each pil_part in pil_parts
            set pil_items to push(pil_items, parse_value_impl(pil_part))
        end
        give back pil_items
    end
    to parse_value_impl(pv_value)
        set pv_text to trim(pv_value)
        if pv_text is "" then
            give back ""
        end
        if char_at_impl(pv_text, 0) is "[" and char_at_impl(pv_text, length(pv_text) - 1) is "]" then
            give back parse_inline_list_impl(pv_text)
        end
        if char_at_impl(pv_text, 0) is "\"" or char_at_impl(pv_text, 0) is "'" then
            give back unquote_impl(pv_text)
        end
        set pv_text to strip_inline_comment_impl(pv_text)
        set pv_lower to lowercase(pv_text)
        if pv_lower is "yes" or pv_lower is "true" then
            give back yes
        end
        if pv_lower is "no" or pv_lower is "false" then
            give back no
        end
        if pv_lower is "nothing" or pv_lower is "null" or pv_text is "~" then
            give back nothing
        end
        if regex.is_match(pv_text, "^-?[0-9]+([.][0-9]+)?$") is yes then
            give back to_number(pv_text)
        end
        give back pv_text
    end
    to parse_frontmatter_impl(pf_source)
        set pf_normalized to normalize_newlines_impl(pf_source)
        set pf_lines to text.split(pf_normalized, "\n")
        if length(pf_lines) > 0 and pf_lines[length(pf_lines) - 1] is "" then
            set pf_lines to list_drop_last_impl(pf_lines)
        end
        if length(pf_lines) is 0 then
            give back {ok: yes, data: map_new_impl(nothing), body: pf_normalized, has_frontmatter: no, message: ""}
        end
        if trim(pf_lines[0]) is not "---" then
            give back {ok: yes, data: map_new_impl(nothing), body: pf_normalized, has_frontmatter: no, message: ""}
        end
        set pf_close to -1
        set pf_scan to 1
        while pf_scan < length(pf_lines)
            set pf_marker to trim(pf_lines[pf_scan])
            if pf_marker is "---" or pf_marker is "..." then
                set pf_close to pf_scan
                break
            end
            set pf_scan to pf_scan + 1
        end
        if pf_close < 0 then
            give back {ok: no, data: map_new_impl(nothing), body: "", has_frontmatter: yes, message: "Frontmatter is missing a closing --- line."}
        end
        set pf_data to map_new_impl(nothing)
        set pf_index to 1
        while pf_index < pf_close
            set pf_line to pf_lines[pf_index]
            if trim(pf_line) is "" or starts_with(trim(pf_line), "#") then
                set pf_index to pf_index + 1
            else
                set pf_match to regex.match(pf_line, "^([A-Za-z0-9_.-]+):[ ]*(.*)$")
                if pf_match is nothing then
                    give back {ok: no, data: pf_data, body: "", has_frontmatter: yes, message: "Invalid frontmatter line " + to_text(pf_index + 1) + ": " + pf_line}
                end
                set pf_key to pf_match.groups[1]
                set pf_raw to pf_match.groups[2]
                if trim(pf_raw) is "" and pf_index + 1 < pf_close then
                    set pf_list_match to regex.match(pf_lines[pf_index + 1], "^[ ]*-[ ]+(.*)$")
                    if pf_list_match is not nothing then
                        set pf_items to []
                        set pf_index to pf_index + 1
                        while pf_index < pf_close
                            set pf_item_match to regex.match(pf_lines[pf_index], "^[ ]*-[ ]+(.*)$")
                            if pf_item_match is nothing then
                                break
                            end
                            set pf_items to push(pf_items, parse_value_impl(pf_item_match.groups[1]))
                            set pf_index to pf_index + 1
                        end
                        set pf_data to map_put_impl(pf_data, pf_key, pf_items)
                        set pf_index to pf_index - 1
                    else
                        set pf_data to map_put_impl(pf_data, pf_key, "")
                    end
                else
                    set pf_data to map_put_impl(pf_data, pf_key, parse_value_impl(pf_raw))
                end
                set pf_index to pf_index + 1
            end
        end
        set pf_body_lines to []
        set pf_body_index to pf_close + 1
        while pf_body_index < length(pf_lines)
            set pf_body_lines to push(pf_body_lines, pf_lines[pf_body_index])
            set pf_body_index to pf_body_index + 1
        end
        give back {ok: yes, data: pf_data, body: join(pf_body_lines, "\n"), has_frontmatter: yes, message: ""}
    end
    // ---- Markdown block rendering ---------------------------------------
    set md_frames to []
    to markdown_block_start_impl(mbs_line)
        if trim(mbs_line) is "" then
            give back yes
        end
        if regex.is_match(mbs_line, "^[ ]{0,3}(`{3,}|~{3,})") is yes then
            give back yes
        end
        if regex.is_match(mbs_line, "^[ ]{0,3}#{1,6}[ ]+") is yes then
            give back yes
        end
        if regex.is_match(mbs_line, "^[ ]{0,3}(([*][ ]*){3,}|([-][ ]*){3,}|([_][ ]*){3,})$") is yes then
            give back yes
        end
        if regex.is_match(mbs_line, "^[ ]{0,3}>") is yes then
            give back yes
        end
        if regex.is_match(mbs_line, "^[ ]*([-+*]|[0-9]+[.)])[ ]+") is yes then
            give back yes
        end
        if regex.is_match(mbs_line, "^[ ]*(=+|-+)[ ]*$") is yes then
            give back yes
        end
        give back no
    end
    to markdown_heading_impl(mh_line)
        set mh_match to regex.match(mh_line, "^[ ]{0,3}(#{1,6})[ ]+(.*)$")
        if mh_match is nothing then
            give back nothing
        end
        set mh_text to trim(regex.replace(mh_match.groups[2], "[ ]+#+[ ]*$", ""))
        give back {level: length(mh_match.groups[1]), text: mh_text}
    end
    to markdown_fence_impl(mf_line)
        set mf_match to regex.match(mf_line, "^[ ]{0,3}(`{3,}|~{3,})[ ]*(.*)$")
        if mf_match is nothing then
            give back nothing
        end
        give back {fence: mf_match.groups[1], info: trim(mf_match.groups[2])}
    end
    to render_markdown_impl(rm_source)
        set rm_normalized to normalize_newlines_impl(rm_source)
        set rm_lines to split_lines_impl(rm_normalized)
        give back render_blocks_impl(rm_lines)
    end
    to render_blocks_impl(mb_lines)
        set mb_parts to []
        set mb_index to 0
        while mb_index < length(mb_lines)
            set mb_line to mb_lines[mb_index]
            if trim(mb_line) is "" then
                set mb_index to mb_index + 1
            else if markdown_fence_impl(mb_line) is not nothing then
                set mb_fence to markdown_fence_impl(mb_line)
                set mb_code_lines to []
                set mb_index to mb_index + 1
                while mb_index < length(mb_lines)
                    set mb_close_line to trim(mb_lines[mb_index])
                    if regex.is_match(mb_close_line, "^`{3,}[ ]*$") is yes and starts_with(mb_fence.fence, "`") is yes then
                        set mb_index to mb_index + 1
                        break
                    end
                    if regex.is_match(mb_close_line, "^~{3,}[ ]*$") is yes and starts_with(mb_fence.fence, "~") is yes then
                        set mb_index to mb_index + 1
                        break
                    end
                    set mb_code_lines to push(mb_code_lines, mb_lines[mb_index])
                    set mb_index to mb_index + 1
                end
                set mb_code to join(mb_code_lines, "\n")
                set mb_attributes to ""
                if mb_fence.info is not "" then
                    set mb_language to first_word_impl(mb_fence.info)
                    set mb_attributes to " class=\"language-" + escape_attr_impl(mb_language) + "\""
                end
                set mb_literal to escape_html_impl(mb_code)
                if mb_code is not "" then
                    set mb_literal to mb_literal + "\n"
                end
                set mb_parts to push(mb_parts, "<pre><code" + mb_attributes + ">" + mb_literal + "</code></pre>")
            else if leading_spaces_impl(mb_line) >= 4 then
                set mb_code_lines to []
                while mb_index < length(mb_lines)
                    if trim(mb_lines[mb_index]) is "" then
                        set mb_code_lines to push(mb_code_lines, "")
                    else if leading_spaces_impl(mb_lines[mb_index]) >= 4 then
                        set mb_code_lines to push(mb_code_lines, slice_safe(mb_lines[mb_index], 4, length(mb_lines[mb_index]) - 4))
                    else
                        break
                    end
                    set mb_index to mb_index + 1
                end
                while length(mb_code_lines) > 0 and trim(mb_code_lines[length(mb_code_lines) - 1]) is ""
                    set mb_code_lines to list_drop_last_impl(mb_code_lines)
                end
                set mb_code to join(mb_code_lines, "\n")
                set mb_literal to escape_html_impl(mb_code)
                if mb_code is not "" then
                    set mb_literal to mb_literal + "\n"
                end
                set mb_parts to push(mb_parts, "<pre><code>" + mb_literal + "</code></pre>")
            else if markdown_heading_impl(mb_line) is not nothing then
                set mb_heading to markdown_heading_impl(mb_line)
                set mb_parts to push(mb_parts, "<h" + to_text(mb_heading.level) + ">" + render_inline_impl(mb_heading.text) + "</h" + to_text(mb_heading.level) + ">")
                set mb_index to mb_index + 1
            else if regex.is_match(mb_line, "^[ ]{0,3}(([*][ ]*){3,}|([-][ ]*){3,}|([_][ ]*){3,})$") is yes then
                set mb_parts to push(mb_parts, "<hr />")
                set mb_index to mb_index + 1
            else if regex.is_match(mb_line, "^[ ]{0,3}>") is yes then
                set mb_quote_lines to []
                while mb_index < length(mb_lines)
                    set mb_quote_match to regex.match(mb_lines[mb_index], "^[ ]{0,3}>[ ]?(.*)$")
                    if mb_quote_match is nothing then
                        break
                    end
                    set mb_quote_lines to push(mb_quote_lines, mb_quote_match.groups[1])
                    set mb_index to mb_index + 1
                end
                set md_frames to push(md_frames, {lines: mb_lines, index: mb_index, parts: mb_parts})
                set mb_inner to render_blocks_impl(mb_quote_lines)
                set mb_frame to md_frames[length(md_frames) - 1]
                set md_frames to list_drop_last_impl(md_frames)
                set mb_lines to mb_frame.lines
                set mb_index to mb_frame.index
                set mb_parts to mb_frame.parts
                if mb_inner is "" then
                    set mb_parts to push(mb_parts, "<blockquote>\n</blockquote>")
                else
                    set mb_parts to push(mb_parts, "<blockquote>\n" + mb_inner + "\n</blockquote>")
                end
            else if regex.is_match(mb_line, "^[ ]*([-+*]|[0-9]+[.)])[ ]+") is yes then
                set md_frames to push(md_frames, {lines: mb_lines, index: mb_index, parts: mb_parts})
                set mb_list to collect_list_impl(mb_lines, mb_index)
                set mb_frame to md_frames[length(md_frames) - 1]
                set md_frames to list_drop_last_impl(md_frames)
                set mb_lines to mb_frame.lines
                set mb_index to mb_frame.index
                set mb_parts to mb_frame.parts
                set mb_parts to push(mb_parts, mb_list.html)
                set mb_index to mb_list.next
            else if regex.is_match(to_text_value_impl(list_at_safe(mb_lines, mb_index + 1)), "^[ ]*(=+|-+)[ ]*$") is yes then
                set mb_underline to trim(mb_lines[mb_index + 1])
                set mb_level to 1
                if starts_with(mb_underline, "-") is yes then
                    set mb_level to 2
                end
                set mb_parts to push(mb_parts, "<h" + to_text(mb_level) + ">" + render_inline_impl(mb_line) + "</h" + to_text(mb_level) + ">")
                set mb_index to mb_index + 2
            else
                set mb_paragraph_lines to []
                while mb_index < length(mb_lines)
                    if trim(mb_lines[mb_index]) is "" then
                        break
                    end
                    if length(mb_paragraph_lines) > 0 and markdown_block_start_impl(mb_lines[mb_index]) is yes then
                        break
                    end
                    set mb_paragraph_line to mb_lines[mb_index]
                    if ends_with(mb_paragraph_line, "  ") is no then
                        set mb_paragraph_line to trim_trailing_spaces_impl(mb_paragraph_line)
                    end
                    set mb_paragraph_lines to push(mb_paragraph_lines, mb_paragraph_line)
                    set mb_index to mb_index + 1
                end
                set mb_parts to push(mb_parts, "<p>" + render_inline_impl(join(mb_paragraph_lines, "\n")) + "</p>")
            end
        end
        give back join(mb_parts, "\n")
    end
    set ml_frames to []
    to collect_list_impl(cl_lines, cl_start)
        set cl_first to regex.match(cl_lines[cl_start], "^([ ]*)([-+*]|[0-9]+[.)])[ ]+(.*)$")
        set cl_indent to length(cl_first.groups[1])
        set cl_content_indent to length(cl_lines[cl_start]) - length(cl_first.groups[3])
        set cl_ordered to regex.is_match(cl_first.groups[2], "^[0-9]")
        set cl_start_number to 1
        if cl_ordered is yes then
            set cl_start_number to to_number(regex.replace(cl_first.groups[2], "[^0-9]", ""))
        end
        set cl_items to []
        set cl_index to cl_start
        while cl_index < length(cl_lines)
            set cl_match to regex.match(cl_lines[cl_index], "^([ ]*)([-+*]|[0-9]+[.)])[ ]+(.*)$")
            if cl_match is nothing then
                break
            end
            if length(cl_match.groups[1]) is not cl_indent then
                break
            end
            set cl_marker_ordered to regex.is_match(cl_match.groups[2], "^[0-9]")
            if cl_marker_ordered is not cl_ordered then
                break
            end
            set cl_item_lines to [cl_match.groups[3]]
            set cl_index to cl_index + 1
            while cl_index < length(cl_lines)
                set cl_next to cl_lines[cl_index]
                if trim(cl_next) is "" then
                    break
                end
                set cl_next_match to regex.match(cl_next, "^([ ]*)([-+*]|[0-9]+[.)])[ ]+(.*)$")
                if cl_next_match is not nothing then
                    if length(cl_next_match.groups[1]) is cl_indent then
                        break
                    end
                end
                set cl_lead to leading_spaces_impl(cl_next)
                if cl_lead <= cl_indent then
                    break
                end
                set cl_strip to cl_content_indent
                if cl_strip > cl_lead then
                    set cl_strip to cl_lead
                end
                set cl_item_lines to push(cl_item_lines, slice_safe(cl_next, cl_strip, length(cl_next) - cl_strip))
                set cl_index to cl_index + 1
            end
            set cl_items to push(cl_items, cl_item_lines)
        end
        set cl_parts to []
        set cl_item_index to 0
        while cl_item_index < length(cl_items)
            set cl_item_lines to cl_items[cl_item_index]
            set ml_frames to push(ml_frames, {items: cl_items, parts: cl_parts, index: cl_index, item_index: cl_item_index, ordered: cl_ordered, start_number: cl_start_number, indent: cl_indent})
            set cl_html to render_blocks_impl(cl_item_lines)
            set cl_frame to ml_frames[length(ml_frames) - 1]
            set ml_frames to list_drop_last_impl(ml_frames)
            set cl_items to cl_frame.items
            set cl_parts to cl_frame.parts
            set cl_index to cl_frame.index
            set cl_item_index to cl_frame.item_index
            set cl_ordered to cl_frame.ordered
            set cl_start_number to cl_frame.start_number
            set cl_indent to cl_frame.indent
            set cl_item_lines to cl_items[cl_item_index]
            set cl_tight_start to 0
            while cl_tight_start < length(cl_item_lines)
                if markdown_block_start_impl(cl_item_lines[cl_tight_start]) is yes then
                    break
                end
                set cl_tight_start to cl_tight_start + 1
            end
            set cl_tight_done to no
            if cl_tight_start > 0 then
                if starts_with(cl_html, "<p>") is yes then
                    set cl_tight_end to text.index_of(cl_html, "</p>")
                    if cl_tight_end is not nothing then
                        set cl_tight_inline to slice_safe(cl_html, 3, cl_tight_end - 3)
                        set cl_tight_tail to slice_safe(cl_html, cl_tight_end + 4, length(cl_html) - cl_tight_end - 4)
                        if starts_with(cl_tight_tail, "\n") is yes then
                            set cl_tight_tail to slice_safe(cl_tight_tail, 1, length(cl_tight_tail) - 1)
                        end
                        set cl_tight_html to cl_tight_inline
                        set cl_tight_close to "</li>"
                        if cl_tight_tail is not "" then
                            set cl_tight_html to cl_tight_html + "\n" + cl_tight_tail
                            set cl_tight_close to "\n</li>"
                        end
                        set cl_parts to push(cl_parts, "<li>" + cl_tight_html + cl_tight_close)
                        set cl_tight_done to yes
                    end
                end
            end
            if cl_tight_done is no then
                set cl_parts to push(cl_parts, "<li>\n" + cl_html + "\n</li>")
            end
            set cl_item_index to cl_item_index + 1
        end
        set cl_tag to "ul"
        if cl_ordered is yes then
            set cl_tag to "ol"
        end
        set cl_open to "<" + cl_tag
        if cl_ordered is yes and cl_start_number is not 1 then
            set cl_open to cl_open + " start=\"" + to_text(cl_start_number) + "\""
        end
        set cl_open to cl_open + ">"
        give back {html: cl_open + "\n" + join(cl_parts, "\n") + "\n</" + cl_tag + ">", next: cl_index}
    end
    // ---- Markdown inline rendering --------------------------------------
    to delim_closeable(dc_value)
        if is_record(dc_value) is no then
            give back no
        end
        if dc_value.kind is not "delim" then
            give back no
        end
        if dc_value.can_close is not yes then
            give back no
        end
        if dc_value.length < 1 then
            give back no
        end
        give back yes
    end
    to render_emphasis_impl(em_text)
        set em_nodes to []
        set em_buffer to ""
        set em_i to 0
        while em_i < length(em_text)
            set em_ch to char_at_impl(em_text, em_i)
            if em_ch is "*" or em_ch is "_" then
                if em_buffer is not "" then
                    set em_nodes to push(em_nodes, {kind: "text", value: em_buffer})
                    set em_buffer to ""
                end
                set em_run to 0
                while em_i + em_run < length(em_text) and char_at_impl(em_text, em_i + em_run) is em_ch
                    set em_run to em_run + 1
                end
                set em_before to ""
                if em_i > 0 then
                    set em_before to char_at_impl(em_text, em_i - 1)
                end
                set em_after to ""
                if em_i + em_run < length(em_text) then
                    set em_after to char_at_impl(em_text, em_i + em_run)
                end
                set em_left to is_space_char_impl(em_after) is no and (is_punct_char_impl(em_after) is no or is_space_char_impl(em_before) is yes or is_punct_char_impl(em_before) is yes)
                set em_right to is_space_char_impl(em_before) is no and (is_punct_char_impl(em_before) is no or is_space_char_impl(em_after) is yes or is_punct_char_impl(em_after) is yes)
                set em_can_open to em_left
                set em_can_close to em_right
                if em_ch is "_" then
                    set em_can_open to em_left and (em_right is no or is_punct_char_impl(em_before) is yes)
                    set em_can_close to em_right and (em_left is no or is_punct_char_impl(em_after) is yes)
                end
                set em_nodes to push(em_nodes, {kind: "delim", char: em_ch, length: em_run, can_open: em_can_open, can_close: em_can_close})
                set em_i to em_i + em_run
            else
                set em_buffer to em_buffer + em_ch
                set em_i to em_i + 1
            end
        end
        if em_buffer is not "" then
            set em_nodes to push(em_nodes, {kind: "text", value: em_buffer})
        end
        set em_changed to yes
        while em_changed is yes
            set em_changed to no
            set em_index to 0
            while em_index < length(em_nodes) and em_changed is no
                set em_node to em_nodes[em_index]
                if delim_closeable(em_node) is yes then
                    set em_opener_index to em_find_opener_impl(em_nodes, em_index)
                    if em_opener_index is not nothing then
                        set em_opener to em_nodes[em_opener_index]
                        set em_use to 1
                        if em_opener.length >= 2 and em_node.length >= 2 then
                            set em_use to 2
                        end
                        set em_inner to list_slice_impl(em_nodes, em_opener_index + 1, em_index - em_opener_index - 1)
                        set em_wrapped to {kind: "em", children: em_inner}
                        if em_use is 2 then
                            set em_wrapped to {kind: "strong", children: em_inner}
                        end
                        set em_left_nodes to []
                        set em_k to 0
                        while em_k < em_opener_index
                            set em_left_nodes to push(em_left_nodes, em_nodes[em_k])
                            set em_k to em_k + 1
                        end
                        if em_opener.length - em_use > 0 then
                            set em_left_nodes to push(em_left_nodes, {kind: "delim", char: em_opener.char, length: em_opener.length - em_use, can_open: em_opener.can_open, can_close: em_opener.can_close})
                        end
                        set em_left_nodes to push(em_left_nodes, em_wrapped)
                        if em_node.length - em_use > 0 then
                            set em_left_nodes to push(em_left_nodes, {kind: "delim", char: em_node.char, length: em_node.length - em_use, can_open: em_node.can_open, can_close: em_node.can_close})
                        end
                        set em_k to em_index + 1
                        while em_k < length(em_nodes)
                            set em_left_nodes to push(em_left_nodes, em_nodes[em_k])
                            set em_k to em_k + 1
                        end
                        set em_nodes to em_left_nodes
                        set em_changed to yes
                    end
                end
                set em_index to em_index + 1
            end
        end
        give back render_emphasis_nodes_impl(em_nodes)
    end
    to em_find_opener_impl(efo_nodes, efo_closer_index)
        set efo_closer to efo_nodes[efo_closer_index]
        set efo_i to efo_closer_index - 1
        while efo_i >= 0
            set efo_candidate to efo_nodes[efo_i]
            if efo_candidate.kind is "delim" then
                if efo_candidate.char is efo_closer.char and efo_candidate.can_open is yes and efo_candidate.length > 0 then
                    if em_rule_ok_impl(efo_candidate, efo_closer) is yes then
                        give back efo_i
                    end
                end
            end
            set efo_i to efo_i - 1
        end
        give back nothing
    end
    to em_rule_ok_impl(ero_opener, ero_closer)
        if ero_opener.can_close is yes or ero_closer.can_open is yes then
            set ero_total to ero_opener.length + ero_closer.length
            if ero_total % 3 is 0 then
                if ero_opener.length % 3 is not 0 or ero_closer.length % 3 is not 0 then
                    give back no
                end
            end
        end
        give back yes
    end
    to render_emphasis_nodes_impl(ren_nodes)
        set ren_parts to []
        set ren_work to [{kind: "nodes", nodes: ren_nodes, index: 0}]
        while length(ren_work) > 0
            set ren_frame to ren_work[length(ren_work) - 1]
            set ren_work to list_drop_last_impl(ren_work)
            if ren_frame.kind is "text" then
                set ren_parts to push(ren_parts, ren_frame.value)
            else if ren_frame.index < length(ren_frame.nodes) then
                set ren_node to ren_frame.nodes[ren_frame.index]
                set ren_work to push(ren_work, {kind: "nodes", nodes: ren_frame.nodes, index: ren_frame.index + 1})
                if ren_node.kind is "text" then
                    set ren_parts to push(ren_parts, ren_node.value)
                else if ren_node.kind is "delim" then
                    set ren_parts to push(ren_parts, repeat_text_impl(ren_node.char, ren_node.length))
                else if ren_node.kind is "em" then
                    set ren_parts to push(ren_parts, "<em>")
                    set ren_work to push(ren_work, {kind: "text", value: "</em>"})
                    set ren_work to push(ren_work, {kind: "nodes", nodes: ren_node.children, index: 0})
                else if ren_node.kind is "strong" then
                    set ren_parts to push(ren_parts, "<strong>")
                    set ren_work to push(ren_work, {kind: "text", value: "</strong>"})
                    set ren_work to push(ren_work, {kind: "nodes", nodes: ren_node.children, index: 0})
                end
            end
        end
        give back join(ren_parts, "")
    end
    to parse_link_target_impl(plt_raw)
        set plt_text to trim(plt_raw)
        set plt_url to plt_text
        set plt_title to ""
        if contains(plt_text, "\"") is yes then
            set plt_first to text.index_of(plt_text, "\"")
            set plt_last to text.last_index_of(plt_text, "\"")
            if plt_last > plt_first then
                set plt_url to trim(slice_safe(plt_text, 0, plt_first))
                set plt_title to slice_safe(plt_text, plt_first + 1, plt_last - plt_first - 1)
            end
        else if contains(plt_text, "'") is yes then
            set plt_first to text.index_of(plt_text, "'")
            set plt_last to text.last_index_of(plt_text, "'")
            if plt_last > plt_first then
                set plt_url to trim(slice_safe(plt_text, 0, plt_first))
                set plt_title to slice_safe(plt_text, plt_first + 1, plt_last - plt_first - 1)
            end
        end
        give back {url: plt_url, title: plt_title}
    end
    to find_bracket_close_impl(fbc_text, fbc_open)
        set fbc_depth to 0
        set fbc_i to fbc_open
        while fbc_i < length(fbc_text)
            set fbc_ch to char_at_impl(fbc_text, fbc_i)
            if fbc_ch is "\\" then
                set fbc_i to fbc_i + 2
            else if fbc_ch is "[" then
                set fbc_depth to fbc_depth + 1
                set fbc_i to fbc_i + 1
            else if fbc_ch is "]" then
                set fbc_depth to fbc_depth - 1
                if fbc_depth is 0 then
                    give back fbc_i
                end
                set fbc_i to fbc_i + 1
            else
                set fbc_i to fbc_i + 1
            end
        end
        give back nothing
    end
    to parse_inline_link_impl(pil_text, pil_open, pil_is_image)
        set pil_close to find_bracket_close_impl(pil_text, pil_open)
        if pil_close is nothing then
            give back nothing
        end
        if pil_close + 1 >= length(pil_text) or char_at_impl(pil_text, pil_close + 1) is not "(" then
            give back nothing
        end
        set pil_target_close to text.index_of(slice_safe(pil_text, pil_close + 2, length(pil_text) - pil_close - 2), ")")
        if pil_target_close is nothing then
            give back nothing
        end
        set pil_target_raw to slice_safe(pil_text, pil_close + 2, pil_target_close)
        set pil_target to parse_link_target_impl(pil_target_raw)
        set pil_label to slice_safe(pil_text, pil_open + 1, pil_close - pil_open - 1)
        set pil_html to ""
        if pil_is_image is yes then
            set pil_html to "<img src=\"" + escape_attr_impl(pil_target.url) + "\" alt=\"" + escape_attr_impl(pil_label) + "\""
            if pil_target.title is not "" then
                set pil_html to pil_html + " title=\"" + escape_attr_impl(pil_target.title) + "\""
            end
            set pil_html to pil_html + " />"
        else
            set pil_html to "<a href=\"" + escape_attr_impl(pil_target.url) + "\""
            if pil_target.title is not "" then
                set pil_html to pil_html + " title=\"" + escape_attr_impl(pil_target.title) + "\""
            end
            set pil_html to pil_html + ">" + render_emphasis_impl(escape_html_impl(pil_label)) + "</a>"
        end
        give back {html: pil_html, next: pil_close + pil_target_close + 3}
    end
    to render_inline_impl(ri_text)
        set ri_source to normalize_newlines_impl(ri_text)
        set ri_protected to []
        set ri_buffer to ""
        set ri_i to 0
        while ri_i < length(ri_source)
            set ri_ch to char_at_impl(ri_source, ri_i)
            if ri_ch is "\\" and ri_i + 1 < length(ri_source) then
                set ri_next to char_at_impl(ri_source, ri_i + 1)
                if is_punct_char_impl(ri_next) is yes then
                    set ri_protected to ri_protect_value_impl(ri_protected, escape_html_impl(ri_next))
                    set ri_buffer to ri_buffer + ri_marker_impl(length(ri_protected) - 1)
                    set ri_i to ri_i + 2
                else
                    set ri_buffer to ri_buffer + "\\"
                    set ri_i to ri_i + 1
                end
            else if ri_ch is "`" then
                set ri_run to 0
                while ri_i + ri_run < length(ri_source) and char_at_impl(ri_source, ri_i + ri_run) is "`"
                    set ri_run to ri_run + 1
                end
                set ri_rest to slice_safe(ri_source, ri_i + ri_run, length(ri_source) - ri_i - ri_run)
                set ri_close to text.index_of(ri_rest, repeat_text_impl("`", ri_run))
                if ri_close is nothing then
                    set ri_buffer to ri_buffer + repeat_text_impl("`", ri_run)
                    set ri_i to ri_i + ri_run
                else
                    set ri_code to slice_safe(ri_rest, 0, ri_close)
                    set ri_code to text.replace(ri_code, "\n", " ")
                    if length(ri_code) >= 2 and starts_with(ri_code, " ") is yes and ends_with(ri_code, " ") is yes and trim(ri_code) is not "" then
                        set ri_code to slice_safe(ri_code, 1, length(ri_code) - 2)
                    end
                    set ri_protected to ri_protect_value_impl(ri_protected, "<code>" + escape_html_impl(ri_code) + "</code>")
                    set ri_buffer to ri_buffer + ri_marker_impl(length(ri_protected) - 1)
                    set ri_i to ri_i + ri_run + ri_close + ri_run
                end
            else if ri_ch is "!" and ri_i + 1 < length(ri_source) and char_at_impl(ri_source, ri_i + 1) is "[" then
                set ri_link to parse_inline_link_impl(ri_source, ri_i + 1, yes)
                if ri_link is nothing then
                    set ri_buffer to ri_buffer + "!"
                    set ri_i to ri_i + 1
                else
                    set ri_protected to ri_protect_value_impl(ri_protected, ri_link.html)
                    set ri_buffer to ri_buffer + ri_marker_impl(length(ri_protected) - 1)
                    set ri_i to ri_link.next
                end
            else if ri_ch is "[" then
                set ri_link to parse_inline_link_impl(ri_source, ri_i, no)
                if ri_link is nothing then
                    set ri_buffer to ri_buffer + "["
                    set ri_i to ri_i + 1
                else
                    set ri_protected to ri_protect_value_impl(ri_protected, ri_link.html)
                    set ri_buffer to ri_buffer + ri_marker_impl(length(ri_protected) - 1)
                    set ri_i to ri_link.next
                end
            else if ri_ch is "<" then
                set ri_rest to slice_safe(ri_source, ri_i + 1, length(ri_source) - ri_i - 1)
                set ri_close to text.index_of(ri_rest, ">")
                if ri_close is not nothing then
                    set ri_inside to slice_safe(ri_rest, 0, ri_close)
                    if contains(ri_inside, " ") is no and contains(ri_inside, "<") is no and (contains(ri_inside, "://") is yes or contains(ri_inside, "@") is yes) then
                        if contains(ri_inside, "://") is yes then
                            set ri_protected to ri_protect_value_impl(ri_protected, "<a href=\"" + escape_attr_impl(ri_inside) + "\">" + escape_html_impl(ri_inside) + "</a>")
                        else
                            set ri_protected to ri_protect_value_impl(ri_protected, "<a href=\"mailto:" + escape_attr_impl(ri_inside) + "\">" + escape_html_impl(ri_inside) + "</a>")
                        end
                        set ri_buffer to ri_buffer + ri_marker_impl(length(ri_protected) - 1)
                        set ri_i to ri_i + ri_close + 2
                    else
                        set ri_buffer to ri_buffer + "&lt;"
                        set ri_i to ri_i + 1
                    end
                else
                    set ri_buffer to ri_buffer + "&lt;"
                    set ri_i to ri_i + 1
                end
            else if ri_ch is "\n" then
                if ends_with(ri_buffer, "  ") is yes then
                    set ri_buffer to trim_trailing_spaces_impl(ri_buffer)
                    set ri_buffer to ri_buffer + "<br />\n"
                else if ends_with(ri_buffer, "\\") is yes then
                    set ri_buffer to slice_safe(ri_buffer, 0, length(ri_buffer) - 1) + "<br />\n"
                else
                    set ri_buffer to ri_buffer + "\n"
                end
                set ri_i to ri_i + 1
            else
                set ri_buffer to ri_buffer + escape_html_impl(ri_ch)
                set ri_i to ri_i + 1
            end
        end
        set ri_html to render_emphasis_impl(ri_buffer)
        set ri_index to 0
        while ri_index < length(ri_protected)
            set ri_html to text.replace(ri_html, ri_marker_impl(ri_index), ri_protected[ri_index])
            set ri_index to ri_index + 1
        end
        give back ri_html
    end
    to ri_marker_impl(rm_index)
        give back PLACEHOLDER_PREFIX + to_text(rm_index) + PLACEHOLDER_SUFFIX
    end
    to ri_protect_impl(rp_list, rp_value)
        set rp_new to []
        for each rp_item in rp_list
            set rp_new to push(rp_new, rp_item)
        end
        set rp_new to push(rp_new, rp_value)
        give back rp_new
    end
    to ri_protect_value_impl(rpv_list, rpv_value)
        set rpv_new to []
        for each rpv_item in rpv_list
            set rpv_new to push(rpv_new, rpv_item)
        end
        set rpv_new to push(rpv_new, rpv_value)
        give back rpv_new
    end
    // ---- Expression evaluation -------------------------------------------
    to split_top_level_impl(stl_source, stl_sep)
        set stl_parts to []
        set stl_current to ""
        set stl_quote to ""
        set stl_parens to 0
        set stl_brackets to 0
        set stl_i to 0
        while stl_i < length(stl_source)
            set stl_ch to char_at_impl(stl_source, stl_i)
            if stl_quote is not "" then
                set stl_current to stl_current + stl_ch
                if stl_ch is "\\" and stl_i + 1 < length(stl_source) then
                    set stl_current to stl_current + char_at_impl(stl_source, stl_i + 1)
                    set stl_i to stl_i + 2
                else if stl_ch is stl_quote then
                    set stl_quote to ""
                    set stl_i to stl_i + 1
                else
                    set stl_i to stl_i + 1
                end
            else if stl_ch is "\"" or stl_ch is "'" then
                set stl_quote to stl_ch
                set stl_current to stl_current + stl_ch
                set stl_i to stl_i + 1
            else if stl_ch is "(" then
                set stl_parens to stl_parens + 1
                set stl_current to stl_current + stl_ch
                set stl_i to stl_i + 1
            else if stl_ch is ")" then
                set stl_parens to stl_parens - 1
                set stl_current to stl_current + stl_ch
                set stl_i to stl_i + 1
            else if stl_ch is "[" then
                set stl_brackets to stl_brackets + 1
                set stl_current to stl_current + stl_ch
                set stl_i to stl_i + 1
            else if stl_ch is "]" then
                set stl_brackets to stl_brackets - 1
                set stl_current to stl_current + stl_ch
                set stl_i to stl_i + 1
            else if stl_parens is 0 and stl_brackets is 0 and length(stl_sep) > 0 and slice_safe(stl_source, stl_i, length(stl_sep)) is stl_sep then
                set stl_parts to push(stl_parts, stl_current)
                set stl_current to ""
                set stl_i to stl_i + length(stl_sep)
            else
                set stl_current to stl_current + stl_ch
                set stl_i to stl_i + 1
            end
        end
        set stl_parts to push(stl_parts, stl_current)
        give back stl_parts
    end
    to eval_expr_impl(ee_source, ee_context)
        set ee_text to trim(ee_source)
        if ee_text is "" then
            give back nothing
        end
        set ee_parts to split_top_level_impl(ee_text, "|")
        set ee_value to eval_core_impl(trim(ee_parts[0]), ee_context)
        set ee_index to 1
        while ee_index < length(ee_parts)
            set ee_value to apply_filter_impl(ee_value, trim(ee_parts[ee_index]), ee_context)
            set ee_index to ee_index + 1
        end
        give back ee_value
    end
    to expr_tokenize_impl(et_source)
        set et_tokens to []
        set et_i to 0
        while et_i < length(et_source)
            set et_ch to char_at_impl(et_source, et_i)
            if et_ch is " " or et_ch is "\t" or et_ch is "\n" or et_ch is "\r" then
                set et_i to et_i + 1
            else if et_ch is "\"" or et_ch is "'" then
                set et_quote to et_ch
                set et_i to et_i + 1
                set et_buf to ""
                while et_i < length(et_source) and char_at_impl(et_source, et_i) is not et_quote
                    if char_at_impl(et_source, et_i) is "\\" and et_i + 1 < length(et_source) then
                        set et_next to char_at_impl(et_source, et_i + 1)
                        if et_next is "n" then
                            set et_buf to et_buf + "\n"
                        else if et_next is "t" then
                            set et_buf to et_buf + "\t"
                        else if et_next is "r" then
                            set et_buf to et_buf + "\r"
                        else
                            set et_buf to et_buf + et_next
                        end
                        set et_i to et_i + 2
                    else
                        set et_buf to et_buf + char_at_impl(et_source, et_i)
                        set et_i to et_i + 1
                    end
                end
                set et_i to et_i + 1
                set et_tokens to push(et_tokens, {kind: "text", value: et_buf})
            else if is_digit_char_impl(et_ch) is yes then
                set et_start to et_i
                set et_i to et_i + 1
                while et_i < length(et_source) and (is_digit_char_impl(char_at_impl(et_source, et_i)) is yes or char_at_impl(et_source, et_i) is ".")
                    set et_i to et_i + 1
                end
                set et_tokens to push(et_tokens, {kind: "number", value: slice_safe(et_source, et_start, et_i - et_start)})
            else if is_ident_start_impl(et_ch) is yes then
                set et_start to et_i
                set et_i to et_i + 1
                while et_i < length(et_source) and is_ident_char_impl(char_at_impl(et_source, et_i)) is yes
                    set et_i to et_i + 1
                end
                set et_tokens to push(et_tokens, {kind: "ident", value: slice_safe(et_source, et_start, et_i - et_start)})
            else if et_ch is "=" and et_i + 1 < length(et_source) and char_at_impl(et_source, et_i + 1) is "=" then
                set et_tokens to push(et_tokens, {kind: "op", value: "=="})
                set et_i to et_i + 2
            else if et_ch is "!" and et_i + 1 < length(et_source) and char_at_impl(et_source, et_i + 1) is "=" then
                set et_tokens to push(et_tokens, {kind: "op", value: "!="})
                set et_i to et_i + 2
            else if et_ch is "<" and et_i + 1 < length(et_source) and char_at_impl(et_source, et_i + 1) is "=" then
                set et_tokens to push(et_tokens, {kind: "op", value: "<="})
                set et_i to et_i + 2
            else if et_ch is ">" and et_i + 1 < length(et_source) and char_at_impl(et_source, et_i + 1) is "=" then
                set et_tokens to push(et_tokens, {kind: "op", value: ">="})
                set et_i to et_i + 2
            else if et_ch is "(" then
                set et_tokens to push(et_tokens, {kind: "lparen", value: "("})
                set et_i to et_i + 1
            else if et_ch is ")" then
                set et_tokens to push(et_tokens, {kind: "rparen", value: ")"})
                set et_i to et_i + 1
            else if et_ch is "[" then
                set et_i to et_i + 1
                set et_depth to 1
                set et_list_start to et_i
                set et_list_quote to ""
                while et_i < length(et_source) and et_depth > 0
                    set et_list_ch to char_at_impl(et_source, et_i)
                    if et_list_quote is not "" then
                        if et_list_ch is "\\" and et_i + 1 < length(et_source) then
                            set et_i to et_i + 2
                        else if et_list_ch is et_list_quote then
                            set et_list_quote to ""
                            set et_i to et_i + 1
                        else
                            set et_i to et_i + 1
                        end
                    else if et_list_ch is "\"" or et_list_ch is "'" then
                        set et_list_quote to et_list_ch
                        set et_i to et_i + 1
                    else if et_list_ch is "[" then
                        set et_depth to et_depth + 1
                        set et_i to et_i + 1
                    else if et_list_ch is "]" then
                        set et_depth to et_depth - 1
                        if et_depth is 0 then
                            set et_tokens to push(et_tokens, {kind: "list", value: slice_safe(et_source, et_list_start, et_i - et_list_start)})
                        end
                        set et_i to et_i + 1
                    else
                        set et_i to et_i + 1
                    end
                end
            else if et_ch is "]" then
                set et_i to et_i + 1
            else if et_ch is "," then
                set et_tokens to push(et_tokens, {kind: "comma", value: ","})
                set et_i to et_i + 1
            else if et_ch is "<" or et_ch is ">" or et_ch is "-" then
                set et_tokens to push(et_tokens, {kind: "op", value: et_ch})
                set et_i to et_i + 1
            else
                set et_i to et_i + 1
            end
        end
        give back et_tokens
    end
    to expr_precedence_impl(ep_op)
        set ep_lower to lowercase(ep_op)
        if ep_lower is "or" then
            give back 1
        end
        if ep_lower is "and" then
            give back 2
        end
        if ep_lower is "is" or ep_lower is "is not" or ep_lower is "==" or ep_lower is "!=" or ep_lower is "<" or ep_lower is ">" or ep_lower is "<=" or ep_lower is ">=" or ep_lower is "in" then
            give back 3
        end
        if ep_lower is "not" or ep_lower is "-" then
            give back 4
        end
        give back 0
    end
    to expr_to_rpn_impl(er_source)
        set er_tokens to expr_tokenize_impl(er_source)
        set er_output to []
        set er_ops to []
        set er_i to 0
        while er_i < length(er_tokens)
            set er_token to er_tokens[er_i]
            if er_token.kind is "text" or er_token.kind is "number" or er_token.kind is "list" then
                set er_output to push(er_output, er_token)
            else if er_token.kind is "ident" then
                set er_word to lowercase(er_token.value)
                if er_word is "and" or er_word is "or" or er_word is "in" then
                    set er_op to {kind: "op", value: er_word, unary: no}
                    while length(er_ops) > 0
                        set er_top to er_ops[length(er_ops) - 1]
                        if er_top.kind is "lparen" then
                            break
                        end
                        if expr_precedence_impl(er_top.value) >= expr_precedence_impl(er_op.value) then
                            set er_output to push(er_output, er_top)
                            set er_ops to list_drop_last_impl(er_ops)
                        else
                            break
                        end
                    end
                    set er_ops to push(er_ops, er_op)
                else if er_word is "is" then
                    set er_value to "is"
                    if er_i + 1 < length(er_tokens) then
                        if er_tokens[er_i + 1].kind is "ident" and lowercase(er_tokens[er_i + 1].value) is "not" then
                            set er_value to "is not"
                            set er_i to er_i + 1
                        end
                    end
                    set er_op to {kind: "op", value: er_value, unary: no}
                    while length(er_ops) > 0
                        set er_top to er_ops[length(er_ops) - 1]
                        if er_top.kind is "lparen" then
                            break
                        end
                        if expr_precedence_impl(er_top.value) >= expr_precedence_impl(er_op.value) then
                            set er_output to push(er_output, er_top)
                            set er_ops to list_drop_last_impl(er_ops)
                        else
                            break
                        end
                    end
                    set er_ops to push(er_ops, er_op)
                else if er_word is "not" then
                    set er_op to {kind: "op", value: "not", unary: yes}
                    set er_ops to push(er_ops, er_op)
                else
                    set er_output to push(er_output, er_token)
                end
            else if er_token.kind is "op" then
                set er_op to er_token
                set er_op.unary to no
                if er_token.value is "-" then
                    if er_i is 0 then
                        set er_op.unary to yes
                    else
                        set er_prev to er_tokens[er_i - 1]
                        if er_prev.kind is "op" or er_prev.kind is "lparen" or er_prev.kind is "comma" then
                            set er_op.unary to yes
                        end
                    end
                end
                if er_op.unary is yes then
                    while length(er_ops) > 0
                        set er_top to er_ops[length(er_ops) - 1]
                        if er_top.kind is "lparen" then
                            break
                        end
                        if expr_precedence_impl(er_top.value) > expr_precedence_impl(er_op.value) then
                            set er_output to push(er_output, er_top)
                            set er_ops to list_drop_last_impl(er_ops)
                        else
                            break
                        end
                    end
                    set er_ops to push(er_ops, er_op)
                else
                    while length(er_ops) > 0
                        set er_top to er_ops[length(er_ops) - 1]
                        if er_top.kind is "lparen" then
                            break
                        end
                        if expr_precedence_impl(er_top.value) >= expr_precedence_impl(er_op.value) then
                            set er_output to push(er_output, er_top)
                            set er_ops to list_drop_last_impl(er_ops)
                        else
                            break
                        end
                    end
                    set er_ops to push(er_ops, er_op)
                end
            else if er_token.kind is "lparen" then
                set er_ops to push(er_ops, er_token)
            else if er_token.kind is "rparen" then
                while length(er_ops) > 0
                    set er_top to er_ops[length(er_ops) - 1]
                    if er_top.kind is "lparen" then
                        set er_ops to list_drop_last_impl(er_ops)
                        break
                    end
                    set er_output to push(er_output, er_top)
                    set er_ops to list_drop_last_impl(er_ops)
                end
            end
            set er_i to er_i + 1
        end
        while length(er_ops) > 0
            set er_output to push(er_output, er_ops[length(er_ops) - 1])
            set er_ops to list_drop_last_impl(er_ops)
        end
        give back er_output
    end
    to expr_literal_impl(el_value)
        set el_lower to lowercase(el_value)
        if el_lower is "yes" or el_lower is "true" then
            give back yes
        end
        if el_lower is "no" or el_lower is "false" then
            give back no
        end
        if el_lower is "nothing" or el_lower is "null" then
            give back nothing
        end
        give back "not-a-literal"
    end
    to expr_equal_impl(eeq_left, eeq_right)
        give back eeq_left is eeq_right
    end
    to expr_compare_impl(ecm_left, ecm_op, ecm_right)
        if ecm_op is "is" or ecm_op is "==" then
            give back expr_equal_impl(ecm_left, ecm_right)
        end
        if ecm_op is "is not" or ecm_op is "!=" then
            give back expr_equal_impl(ecm_left, ecm_right) is no
        end
        if ecm_op is "<" then
            give back ecm_left < ecm_right
        end
        if ecm_op is ">" then
            give back ecm_left > ecm_right
        end
        if ecm_op is "<=" then
            give back ecm_left <= ecm_right
        end
        if ecm_op is ">=" then
            give back ecm_left >= ecm_right
        end
        if ecm_op is "in" then
            if is_list(ecm_right) then
                for each ecm_item in ecm_right
                    if ecm_item is ecm_left then
                        give back yes
                    end
                end
                give back no
            end
            if is_text(ecm_right) then
                give back contains(ecm_right, to_text_value_impl(ecm_left))
            end
            give back no
        end
        give back no
    end
    to eval_list_item_impl(eli_part, eli_context)
        set eli_text to trim(eli_part)
        if eli_text is "" then
            give back nothing
        end
        set eli_tokens to expr_tokenize_impl(eli_text)
        if length(eli_tokens) is 1 then
            set eli_token to eli_tokens[0]
            if eli_token.kind is "text" then
                give back eli_token.value
            end
            if eli_token.kind is "number" then
                give back to_number(eli_token.value)
            end
            if eli_token.kind is "ident" then
                set eli_literal to expr_literal_impl(eli_token.value)
                if eli_literal is not "not-a-literal" then
                    give back eli_literal
                end
                give back lookup_path_impl(eli_context, eli_token.value)
            end
        end
        if length(eli_tokens) is 2 then
            set eli_first to eli_tokens[0]
            set eli_second to eli_tokens[1]
            if eli_first.kind is "op" and eli_first.value is "-" and eli_second.kind is "number" then
                give back 0 - to_number(eli_second.value)
            end
        end
        give back eli_text
    end
    to rpn_eval_impl(rpe_rpn, rpe_context)
        set rpe_values to []
        set rpe_i to 0
        while rpe_i < length(rpe_rpn)
            set rpe_token to rpe_rpn[rpe_i]
            if rpe_token.kind is "text" then
                set rpe_values to push(rpe_values, rpe_token.value)
            else if rpe_token.kind is "number" then
                set rpe_values to push(rpe_values, to_number(rpe_token.value))
            else if rpe_token.kind is "list" then
                set rpe_list to []
                if trim(rpe_token.value) is not "" then
                    set rpe_parts to split_top_level_impl(rpe_token.value, ",")
                    for each rpe_part in rpe_parts
                        set rpe_list to push(rpe_list, eval_list_item_impl(rpe_part, rpe_context))
                    end
                end
                set rpe_values to push(rpe_values, rpe_list)
            else if rpe_token.kind is "ident" then
                set rpe_literal to expr_literal_impl(rpe_token.value)
                if rpe_literal is not "not-a-literal" then
                    set rpe_values to push(rpe_values, rpe_literal)
                else
                    set rpe_values to push(rpe_values, lookup_path_impl(rpe_context, rpe_token.value))
                end
            else if rpe_token.kind is "op" then
                set rpe_op to lowercase(rpe_token.value)
                if rpe_op is "not" then
                    set rpe_a to rpe_values[length(rpe_values) - 1]
                    set rpe_values to list_drop_last_impl(rpe_values)
                    set rpe_values to push(rpe_values, truthy_impl(rpe_a) is no)
                else if rpe_op is "-" and rpe_token.unary is yes then
                    set rpe_a to rpe_values[length(rpe_values) - 1]
                    set rpe_values to list_drop_last_impl(rpe_values)
                    set rpe_values to push(rpe_values, 0 - rpe_a)
                else
                    set rpe_b to rpe_values[length(rpe_values) - 1]
                    set rpe_values to list_drop_last_impl(rpe_values)
                    set rpe_a to rpe_values[length(rpe_values) - 1]
                    set rpe_values to list_drop_last_impl(rpe_values)
                    if rpe_op is "and" then
                        set rpe_values to push(rpe_values, truthy_impl(rpe_a) is yes and truthy_impl(rpe_b) is yes)
                    else if rpe_op is "or" then
                        set rpe_values to push(rpe_values, truthy_impl(rpe_a) is yes or truthy_impl(rpe_b) is yes)
                    else
                        set rpe_values to push(rpe_values, expr_compare_impl(rpe_a, rpe_op, rpe_b))
                    end
                end
            end
            set rpe_i to rpe_i + 1
        end
        if length(rpe_values) is 0 then
            give back nothing
        end
        give back rpe_values[length(rpe_values) - 1]
    end
    to eval_core_impl(ec_source, ec_context)
        if trim(ec_source) is "" then
            give back nothing
        end
        give back rpn_eval_impl(expr_to_rpn_impl(ec_source), ec_context)
    end
    to apply_filter_impl(af_value, af_spec, af_context)
        set af_spec to trim(af_spec)
        if af_spec is "" then
            give back af_value
        end
        set af_name to af_spec
        set af_args to []
        set af_open to text.index_of(af_spec, "(")
        if af_open is not nothing and ends_with(af_spec, ")") is yes then
            set af_name to trim(slice_safe(af_spec, 0, af_open))
            set af_arg_text to slice_safe(af_spec, af_open + 1, length(af_spec) - af_open - 2)
            if trim(af_arg_text) is not "" then
                set af_args to split_top_level_impl(af_arg_text, ",")
            end
        end
        set af_name to lowercase(af_name)
        if af_name is "upper" or af_name is "uppercase" then
            give back uppercase(to_text_value_impl(af_value))
        end
        if af_name is "lower" or af_name is "lowercase" then
            give back lowercase(to_text_value_impl(af_value))
        end
        if af_name is "trim" then
            give back trim(to_text_value_impl(af_value))
        end
        if af_name is "escape" or af_name is "html" then
            give back escape_html_impl(af_value)
        end
        if af_name is "length" then
            if is_list(af_value) or is_text(af_value) then
                give back length(af_value)
            end
            if is_map_impl(af_value) then
                give back length(af_value.entries)
            end
            give back 0
        end
        if af_name is "default" then
            if truthy_impl(af_value) is no and length(af_args) > 0 then
                give back eval_core_impl(trim(af_args[0]), af_context)
            end
            give back af_value
        end
        if af_name is "join" then
            set af_sep to ", "
            if length(af_args) > 0 then
                set af_sep to to_text_value_impl(eval_core_impl(trim(af_args[0]), af_context))
            end
            if is_list(af_value) then
                give back join(af_value, af_sep)
            end
            give back to_text_value_impl(af_value)
        end
        if af_name is "first" then
            if is_list(af_value) and length(af_value) > 0 then
                give back af_value[0]
            end
            give back nothing
        end
        if af_name is "last" then
            if is_list(af_value) and length(af_value) > 0 then
                give back af_value[length(af_value) - 1]
            end
            give back nothing
        end
        if af_name is "reverse" then
            if is_list(af_value) then
                give back reverse(af_value)
            end
            give back af_value
        end
        give back af_value
    end
    // ---- Template tokenizing, linking and rendering ----------------------
    to template_tokenize_impl(tt_source)
        set tt_tokens to []
        set tt_buffer to ""
        set tt_i to 0
        while tt_i < length(tt_source)
            if slice_safe(tt_source, tt_i, 3) is "{{{" then
                set tt_rest to slice_safe(tt_source, tt_i + 3, length(tt_source) - tt_i - 3)
                set tt_close to text.index_of(tt_rest, "}}}")
                if tt_close is nothing then
                    set tt_buffer to tt_buffer + "{"
                    set tt_i to tt_i + 1
                else
                    set tt_inner to slice_safe(tt_rest, 0, tt_close)
                    if starts_with(tt_inner, "-") then
                        set tt_buffer to trim_trailing_whitespace_impl(tt_buffer)
                        set tt_inner to slice_safe(tt_inner, 1, length(tt_inner) - 1)
                    end
                    set tt_skip to no
                    if ends_with(tt_inner, "-") then
                        set tt_inner to slice_safe(tt_inner, 0, length(tt_inner) - 1)
                        set tt_skip to yes
                    end
                    if tt_buffer is not "" then
                        set tt_tokens to push(tt_tokens, {kind: "text", value: tt_buffer})
                    end
                    set tt_buffer to ""
                    set tt_tokens to push(tt_tokens, {kind: "var", expr: trim(tt_inner), raw: yes})
                    set tt_i to tt_i + 3 + tt_close + 3
                    if tt_skip is yes then
                        while tt_i < length(tt_source) and is_space_char_impl(char_at_impl(tt_source, tt_i)) is yes
                            set tt_i to tt_i + 1
                        end
                    end
                end
            else if slice_safe(tt_source, tt_i, 2) is "{{" then
                set tt_rest to slice_safe(tt_source, tt_i + 2, length(tt_source) - tt_i - 2)
                set tt_close to text.index_of(tt_rest, "}}")
                if tt_close is nothing then
                    set tt_buffer to tt_buffer + "{"
                    set tt_i to tt_i + 1
                else
                    set tt_inner to slice_safe(tt_rest, 0, tt_close)
                    if starts_with(tt_inner, "-") then
                        set tt_buffer to trim_trailing_whitespace_impl(tt_buffer)
                        set tt_inner to slice_safe(tt_inner, 1, length(tt_inner) - 1)
                    end
                    set tt_skip to no
                    if ends_with(tt_inner, "-") then
                        set tt_inner to slice_safe(tt_inner, 0, length(tt_inner) - 1)
                        set tt_skip to yes
                    end
                    if tt_buffer is not "" then
                        set tt_tokens to push(tt_tokens, {kind: "text", value: tt_buffer})
                    end
                    set tt_buffer to ""
                    set tt_tokens to push(tt_tokens, {kind: "var", expr: trim(tt_inner), raw: no})
                    set tt_i to tt_i + 2 + tt_close + 2
                    if tt_skip is yes then
                        while tt_i < length(tt_source) and is_space_char_impl(char_at_impl(tt_source, tt_i)) is yes
                            set tt_i to tt_i + 1
                        end
                    end
                end
            else if slice_safe(tt_source, tt_i, 2) is "{%" then
                set tt_rest to slice_safe(tt_source, tt_i + 2, length(tt_source) - tt_i - 2)
                set tt_close to text.index_of(tt_rest, "%}")
                if tt_close is nothing then
                    set tt_buffer to tt_buffer + "{"
                    set tt_i to tt_i + 1
                else
                    set tt_inner to slice_safe(tt_rest, 0, tt_close)
                    if starts_with(tt_inner, "-") then
                        set tt_buffer to trim_trailing_whitespace_impl(tt_buffer)
                        set tt_inner to slice_safe(tt_inner, 1, length(tt_inner) - 1)
                    end
                    set tt_skip to no
                    if ends_with(tt_inner, "-") then
                        set tt_inner to slice_safe(tt_inner, 0, length(tt_inner) - 1)
                        set tt_skip to yes
                    end
                    if tt_buffer is not "" then
                        set tt_tokens to push(tt_tokens, {kind: "text", value: tt_buffer})
                    end
                    set tt_buffer to ""
                    set tt_tokens to push(tt_tokens, {kind: "tag", value: trim(tt_inner)})
                    set tt_i to tt_i + 2 + tt_close + 2
                    if tt_skip is yes then
                        while tt_i < length(tt_source) and is_space_char_impl(char_at_impl(tt_source, tt_i)) is yes
                            set tt_i to tt_i + 1
                        end
                    end
                end
            else if slice_safe(tt_source, tt_i, 2) is "{#" then
                set tt_rest to slice_safe(tt_source, tt_i + 2, length(tt_source) - tt_i - 2)
                set tt_close to text.index_of(tt_rest, "#}")
                if tt_close is nothing then
                    set tt_buffer to tt_buffer + "{"
                    set tt_i to tt_i + 1
                else
                    set tt_i to tt_i + 2 + tt_close + 2
                end
            else
                set tt_buffer to tt_buffer + char_at_impl(tt_source, tt_i)
                set tt_i to tt_i + 1
            end
        end
        if tt_buffer is not "" then
            set tt_tokens to push(tt_tokens, {kind: "text", value: tt_buffer})
        end
        give back tt_tokens
    end
    to template_link_impl(tl_tokens)
        set tl_links to []
        set tl_stack to []
        set tl_i to 0
        while tl_i < length(tl_tokens)
            set tl_token to tl_tokens[tl_i]
            if tl_token.kind is "tag" then
                set tl_name to first_word_impl(tl_token.value)
                if tl_name is "if" then
                    set tl_stack to push(tl_stack, {type: "if", index: tl_i, else_index: -1})
                else if tl_name is "for" then
                    set tl_stack to push(tl_stack, {type: "for", index: tl_i, else_index: -1})
                else if tl_name is "else" then
                    if length(tl_stack) > 0 then
                        set tl_top to tl_stack[length(tl_stack) - 1]
                        set tl_stack to list_drop_last_impl(tl_stack)
                        if tl_top.type is "if" then
                            set tl_top.else_index to tl_i
                            set tl_stack to push(tl_stack, tl_top)
                        else
                            set tl_stack to push(tl_stack, tl_top)
                        end
                    end
                else if tl_name is "endif" then
                    if length(tl_stack) > 0 then
                        set tl_top to tl_stack[length(tl_stack) - 1]
                        set tl_stack to list_drop_last_impl(tl_stack)
                        if tl_top.type is "if" then
                            set tl_links to push(tl_links, {index: tl_top.index, kind: "if", else_index: tl_top.else_index, end_index: tl_i})
                        end
                    end
                else if tl_name is "endfor" then
                    if length(tl_stack) > 0 then
                        set tl_top to tl_stack[length(tl_stack) - 1]
                        set tl_stack to list_drop_last_impl(tl_stack)
                        if tl_top.type is "for" then
                            set tl_links to push(tl_links, {index: tl_top.index, kind: "for", else_index: -1, end_index: tl_i})
                        end
                    end
                end
            end
            set tl_i to tl_i + 1
        end
        give back tl_links
    end
    to template_link_find_impl(tlf_links, tlf_index)
        for each tlf_link in tlf_links
            if tlf_link.index is tlf_index then
                give back tlf_link
            end
        end
        give back nothing
    end
    to loop_context_impl(lc_context, lc_name, lc_value, lc_position, lc_total)
        set lc_loop to map_new_impl(nothing)
        set lc_loop to map_put_impl(lc_loop, "index", lc_position + 1)
        set lc_loop to map_put_impl(lc_loop, "index0", lc_position)
        set lc_loop to map_put_impl(lc_loop, "first", lc_position is 0)
        set lc_loop to map_put_impl(lc_loop, "last", lc_position + 1 is lc_total)
        set lc_loop to map_put_impl(lc_loop, "length", lc_total)
        set lc_child to context_put_impl(lc_context, lc_name, lc_value)
        set lc_child to context_put_impl(lc_child, "loop", lc_loop)
        give back lc_child
    end
    to render_template_impl(rt_source, rt_context, rt_partials)
        set rt_tokens to template_tokenize_impl(rt_source)
        set rt_links to template_link_impl(rt_tokens)
        set rt_context to normalize_context_impl(rt_context)
        set rt_partials to normalize_partials_impl(rt_partials)
        set rt_parts to []
        set rt_work to [{kind: "block", tokens: rt_tokens, links: rt_links, index: 0, stop: length(rt_tokens), context: rt_context, depth: 0}]
        while length(rt_work) > 0
            set rt_frame to rt_work[length(rt_work) - 1]
            set rt_work to list_drop_last_impl(rt_work)
            if rt_frame.kind is "loop" then
                if rt_frame.pos < length(rt_frame.items) then
                    set rt_child_ctx to loop_context_impl(rt_frame.context, rt_frame.var, rt_frame.items[rt_frame.pos], rt_frame.pos, length(rt_frame.items))
                    set rt_work to push(rt_work, {kind: "loop", tokens: rt_frame.tokens, links: rt_frame.links, body_start: rt_frame.body_start, body_stop: rt_frame.body_stop, items: rt_frame.items, var: rt_frame.var, pos: rt_frame.pos + 1, context: rt_frame.context, depth: rt_frame.depth})
                    set rt_work to push(rt_work, {kind: "block", tokens: rt_frame.tokens, links: rt_frame.links, index: rt_frame.body_start, stop: rt_frame.body_stop, context: rt_child_ctx, depth: rt_frame.depth})
                end
            else if rt_frame.index < rt_frame.stop then
                set rt_token to rt_frame.tokens[rt_frame.index]
                set rt_next to rt_frame.index + 1
                set rt_children to []
                if rt_token.kind is "text" then
                    set rt_parts to push(rt_parts, rt_token.value)
                else if rt_token.kind is "var" then
                    set rt_value to eval_expr_impl(rt_token.expr, rt_frame.context)
                    if rt_token.raw is yes then
                        set rt_parts to push(rt_parts, to_text_value_impl(rt_value))
                    else
                        set rt_parts to push(rt_parts, escape_html_impl(rt_value))
                    end
                else if rt_token.kind is "tag" then
                    set rt_tag to trim(rt_token.value)
                    set rt_name to first_word_impl(rt_tag)
                    if rt_name is "if" then
                        set rt_link to template_link_find_impl(rt_frame.links, rt_frame.index)
                        if rt_link is nothing then
                            give back {ok: no, output: "", message: "Unclosed if tag."}
                        end
                        set rt_condition to trim(slice_safe(rt_tag, 2, length(rt_tag) - 2))
                        set rt_next to rt_link.end_index + 1
                        if truthy_impl(eval_expr_impl(rt_condition, rt_frame.context)) is yes then
                            set rt_branch_stop to rt_link.end_index
                            if rt_link.else_index >= 0 then
                                set rt_branch_stop to rt_link.else_index
                            end
                            set rt_children to push(rt_children, {kind: "block", tokens: rt_frame.tokens, links: rt_frame.links, index: rt_frame.index + 1, stop: rt_branch_stop, context: rt_frame.context, depth: rt_frame.depth})
                        else if rt_link.else_index >= 0 then
                            set rt_children to push(rt_children, {kind: "block", tokens: rt_frame.tokens, links: rt_frame.links, index: rt_link.else_index + 1, stop: rt_link.end_index, context: rt_frame.context, depth: rt_frame.depth})
                        end
                    else if rt_name is "for" then
                        set rt_link to template_link_find_impl(rt_frame.links, rt_frame.index)
                        if rt_link is nothing then
                            give back {ok: no, output: "", message: "Unclosed for tag."}
                        end
                        set rt_rest to trim(slice_safe(rt_tag, 3, length(rt_tag) - 3))
                        set rt_in_pos to text.index_of(rt_rest, " in ")
                        if rt_in_pos is nothing then
                            give back {ok: no, output: "", message: "for tag needs 'name in expression'."}
                        end
                        set rt_var to trim(slice_safe(rt_rest, 0, rt_in_pos))
                        set rt_expr to trim(slice_safe(rt_rest, rt_in_pos + 4, length(rt_rest) - rt_in_pos - 4))
                        set rt_next to rt_link.end_index + 1
                        set rt_items to eval_expr_impl(rt_expr, rt_frame.context)
                        if not is_list(rt_items) then
                            set rt_items to []
                        end
                        if length(rt_items) > 0 then
                            set rt_loop_ctx to loop_context_impl(rt_frame.context, rt_var, rt_items[0], 0, length(rt_items))
                            set rt_children to push(rt_children, {kind: "loop", tokens: rt_frame.tokens, links: rt_frame.links, body_start: rt_frame.index + 1, body_stop: rt_link.end_index, items: rt_items, var: rt_var, pos: 1, context: rt_frame.context, depth: rt_frame.depth})
                            set rt_children to push(rt_children, {kind: "block", tokens: rt_frame.tokens, links: rt_frame.links, index: rt_frame.index + 1, stop: rt_link.end_index, context: rt_loop_ctx, depth: rt_frame.depth})
                        end
                    else if rt_name is "include" then
                        set rt_include_expr to trim(slice_safe(rt_tag, 7, length(rt_tag) - 7))
                        set rt_include_name to to_text_value_impl(eval_expr_impl(rt_include_expr, rt_frame.context))
                        set rt_include to map_get_impl(rt_partials, rt_include_name)
                        if rt_include.found is yes and rt_frame.depth < 20 then
                            set rt_inc_tokens to template_tokenize_impl(to_text_value_impl(rt_include.value))
                            set rt_inc_links to template_link_impl(rt_inc_tokens)
                            set rt_children to push(rt_children, {kind: "block", tokens: rt_inc_tokens, links: rt_inc_links, index: 0, stop: length(rt_inc_tokens), context: rt_frame.context, depth: rt_frame.depth + 1})
                        end
                    end
                end
                if rt_next < rt_frame.stop then
                    set rt_work to push(rt_work, {kind: "block", tokens: rt_frame.tokens, links: rt_frame.links, index: rt_next, stop: rt_frame.stop, context: rt_frame.context, depth: rt_frame.depth})
                end
                set rt_child_index to 0
                while rt_child_index < length(rt_children)
                    set rt_work to push(rt_work, rt_children[rt_child_index])
                    set rt_child_index to rt_child_index + 1
                end
            end
        end
        give back {ok: yes, output: join(rt_parts, ""), message: ""}
    end
    // ---- Page and site generation ----------------------------------------
    to option_get_impl(og_options, og_name, og_default)
        if og_options is nothing then
            give back og_default
        end
        if is_map_impl(og_options) then
            set og_found to map_get_impl(og_options, og_name)
            if og_found.found is yes then
                give back og_found.value
            end
            give back og_default
        end
        if is_record(og_options) then
            set og_field to field_get_impl(og_options, og_name)
            if og_field.found is yes then
                give back og_field.value
            end
            give back og_default
        end
        give back og_default
    end
    to content_file_impl(lp_name)
        set lp_lower to lowercase(lp_name)
        for each lp_ext in CONTENT_EXTENSIONS
            if ends_with(lp_lower, lp_ext) is yes then
                give back yes
            end
        end
        give back no
    end
    to collect_content_files_impl(cc_dir)
        set cc_files to []
        set cc_stack to [cc_dir]
        while length(cc_stack) > 0
            set cc_current to cc_stack[length(cc_stack) - 1]
            set cc_stack to list_drop_last_impl(cc_stack)
            set cc_names to []
            try
                set cc_names to sort(path.list(cc_current))
            catch cc_error
                set cc_names to []
            end
            for each cc_name in cc_names
                set cc_full to to_text(path.join(cc_current, cc_name))
                set cc_is_dir to no
                try
                    set cc_probe to path.list(cc_full)
                    if is_list(cc_probe) then
                        set cc_is_dir to yes
                    end
                catch cc_error
                    set cc_is_dir to no
                end
                if cc_is_dir is yes then
                    set cc_stack to push(cc_stack, cc_full)
                else if content_file_impl(cc_name) is yes then
                    set cc_files to push(cc_files, cc_full)
                end
            end
        end
        give back sort(cc_files)
    end
    to page_from_file_impl(pff_path, pff_root)
        set pff_source to ""
        try
            set pff_source to files.read(pff_path)
        catch pff_error
            give back {ok: no, page: map_new_impl(nothing), body: "", message: "Cannot read " + pff_path + ": " + to_text(pff_error)}
        end
        set pff_parsed to parse_frontmatter_impl(pff_source)
        if pff_parsed.ok is no then
            give back {ok: no, page: map_new_impl(nothing), body: "", message: pff_path + ": " + pff_parsed.message}
        end
        set pff_page to pff_parsed.data
        set pff_filename to path.filename(pff_path)
        set pff_stem to path.stem(pff_filename)
        set pff_slug to slugify_impl(pff_stem)
        set pff_date to ""
        set pff_date_match to regex.match(pff_stem, "^([0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9])-(.*)$")
        if pff_date_match is not nothing then
            set pff_date to pff_date_match.groups[1]
            set pff_slug to slugify_impl(pff_date_match.groups[2])
        end
        set pff_slug_field to map_get_impl(pff_page, "slug")
        if pff_slug_field.found is yes and to_text_value_impl(pff_slug_field.value) is not "" then
            set pff_slug to slugify_impl(pff_slug_field.value)
        end
        set pff_title_field to map_get_impl(pff_page, "title")
        if pff_title_field.found is no or to_text_value_impl(pff_title_field.value) is "" then
            set pff_page to map_put_impl(pff_page, "title", derive_title_impl(pff_slug))
        end
        set pff_date_field to map_get_impl(pff_page, "date")
        if pff_date_field.found is no or to_text_value_impl(pff_date_field.value) is "" then
            set pff_page to map_put_impl(pff_page, "date", pff_date)
        end
        set pff_output_field to map_get_impl(pff_page, "output")
        set pff_output to pff_slug + ".html"
        if pff_output_field.found is yes and to_text_value_impl(pff_output_field.value) is not "" then
            set pff_output to to_text_value_impl(pff_output_field.value)
        end
        set pff_url_field to map_get_impl(pff_page, "url")
        set pff_url to "/" + pff_output
        if pff_url_field.found is yes and to_text_value_impl(pff_url_field.value) is not "" then
            set pff_url to to_text_value_impl(pff_url_field.value)
        end
        set pff_page to map_put_impl(pff_page, "slug", pff_slug)
        set pff_page to map_put_impl(pff_page, "output", pff_output)
        set pff_page to map_put_impl(pff_page, "url", pff_url)
        set pff_page to map_put_impl(pff_page, "source", pff_path)
        set pff_page to map_put_impl(pff_page, "filename", pff_filename)
        give back {ok: yes, page: pff_page, body: pff_parsed.body, message: ""}
    end
    to read_layout_source_impl(rls_options, rls_layout)
        set rls_inline to option_get_impl(rls_options, "layout_source", nothing)
        if rls_inline is not nothing then
            give back {ok: yes, source: to_text_value_impl(rls_inline), message: ""}
        end
        if rls_layout is "none" or rls_layout is "" then
            give back {ok: yes, source: "", message: ""}
        end
        if files.exists(rls_layout) is no then
            give back {ok: no, source: "", message: "Layout not found: " + rls_layout}
        end
        try
            give back {ok: yes, source: files.read(rls_layout), message: ""}
        catch rls_error
            give back {ok: no, source: "", message: "Cannot read layout: " + to_text(rls_error)}
        end
    end
    to build_site_impl(bs_options)
        set bs_content_dir to to_text_value_impl(option_get_impl(bs_options, "content_dir", DEFAULT_CONTENT_DIR))
        set bs_output_dir to to_text_value_impl(option_get_impl(bs_options, "output_dir", DEFAULT_OUTPUT_DIR))
        set bs_layout to to_text_value_impl(option_get_impl(bs_options, "layout", DEFAULT_LAYOUT))
        set bs_partials to normalize_partials_impl(option_get_impl(bs_options, "partials", nothing))
        set bs_site to normalize_context_impl(option_get_impl(bs_options, "site", nothing))
        set bs_write to option_get_impl(bs_options, "write", yes)
        set bs_drafts to option_get_impl(bs_options, "drafts", no)
        if files.exists(bs_content_dir) is no then
            give back {ok: no, pages: [], outputs: [], errors: ["Content directory not found: " + bs_content_dir], message: "Content directory not found: " + bs_content_dir}
        end
        set bs_files to collect_content_files_impl(bs_content_dir)
        set bs_docs to []
        set bs_errors to []
        for each bs_file in bs_files
            set bs_loaded to page_from_file_impl(bs_file, bs_content_dir)
            if bs_loaded.ok is no then
                set bs_errors to push(bs_errors, bs_loaded.message)
            else
                set bs_draft_field to map_get_impl(bs_loaded.page, "draft")
                set bs_is_draft to bs_draft_field.found is yes and truthy_impl(bs_draft_field.value) is yes
                if bs_is_draft is no or truthy_impl(bs_drafts) is yes then
                    set bs_docs to push(bs_docs, bs_loaded)
                end
            end
        end
        if length(bs_errors) > 0 then
            give back {ok: no, pages: [], outputs: [], errors: bs_errors, message: "Failed to load " + to_text(length(bs_errors)) + " content file(s)."}
        end
        set bs_summaries to []
        for each bs_doc in bs_docs
            set bs_summaries to push(bs_summaries, bs_doc.page)
        end
        set bs_sortable to []
        for each bs_doc in bs_docs
            set bs_sort_key to to_text_value_impl(map_get_impl(bs_doc.page, "slug").value)
            set bs_sortable to push(bs_sortable, {sort_key: bs_sort_key, doc: bs_doc})
        end
        set bs_sortable to sort(bs_sortable, "sort_key")
        set bs_docs to []
        for each bs_sorted in bs_sortable
            set bs_docs to push(bs_docs, bs_sorted.doc)
        end
        set bs_summaries to []
        for each bs_doc in bs_docs
            set bs_summaries to push(bs_summaries, bs_doc.page)
        end
        set bs_outputs to []
        set bs_built_pages to []
        set bs_index to 0
        while bs_index < length(bs_docs)
            set bs_doc to bs_docs[bs_index]
            set bs_page to bs_doc.page
            set bs_html to render_markdown_impl(bs_doc.body)
            set bs_page to map_put_impl(bs_page, "content", bs_html)
            set bs_built_pages to push(bs_built_pages, bs_page)
            set bs_context to map_new_impl(nothing)
            set bs_context to map_put_impl(bs_context, "site", bs_site)
            set bs_context to map_put_impl(bs_context, "page", bs_page)
            set bs_context to map_put_impl(bs_context, "content", bs_html)
            set bs_context to map_put_impl(bs_context, "pages", bs_summaries)
            set bs_page_layout to to_text_value_impl(map_get_impl(bs_page, "layout").value)
            set bs_layout_path to bs_layout
            if bs_page_layout is not "" then
                set bs_layout_path to bs_page_layout
            end
            set bs_layout_source to read_layout_source_impl(bs_options, bs_layout_path)
            if bs_layout_source.ok is no then
                set bs_errors to push(bs_errors, bs_layout_source.message)
            else
                set bs_rendered to {ok: yes, output: bs_html, message: ""}
                if bs_layout_source.source is not "" then
                    set bs_rendered to render_template_impl(bs_layout_source.source, bs_context, bs_partials)
                end
                if bs_rendered.ok is no then
                    set bs_errors to push(bs_errors, bs_rendered.message)
                else
                    set bs_output to to_text_value_impl(map_get_impl(bs_page, "output").value)
                    set bs_output_path to to_text(path.join(bs_output_dir, bs_output))
                    if truthy_impl(bs_write) is yes then
                        set bs_parent to path.parent(bs_output_path)
                        set bs_parent_missing to no
                        if bs_parent is not nothing then
                            if files.exists(bs_parent) is no then
                                set bs_parent_missing to yes
                            end
                        end
                        if bs_parent_missing is yes then
                            set bs_errors to push(bs_errors, "Output directory does not exist: " + to_text(bs_parent) + ". Redblue has no mkdir API.")
                        else
                            try
                                files.write(bs_output_path, bs_rendered.output)
                                set bs_outputs to push(bs_outputs, bs_output_path)
                            catch bs_error
                                set bs_errors to push(bs_errors, "Cannot write " + bs_output_path + ": " + to_text(bs_error))
                            end
                        end
                    else
                        set bs_outputs to push(bs_outputs, bs_output_path)
                    end
                end
            end
            set bs_index to bs_index + 1
        end
        if length(bs_errors) > 0 then
            give back {ok: no, pages: bs_built_pages, outputs: bs_outputs, errors: bs_errors, message: "Built with errors."}
        end
        give back {ok: yes, pages: bs_built_pages, outputs: bs_outputs, errors: [], message: "Built " + to_text(length(bs_outputs)) + " page(s)."}
    end
    // ---- CLI -------------------------------------------------------------
    to usage_impl()
        set us_lines to ["app-ssg - a static site generator with frontmatter, templates and clean HTML", "", "Usage:", "  rb run src/app-ssg.rb build [options]", "  rb run src/app-ssg.rb render FILE [--layout FILE]", "  rb run src/app-ssg.rb --help", "", "Build options:", "  --content DIR    Content directory (default: content)", "  --output DIR     Output directory (default: public)", "  --layout FILE    Layout template (default: layout.html)", "  --drafts         Include pages marked draft: yes", "  --dry-run        Render without writing files", "  --site KEY=VALUE Set a site value (repeatable)", "", "Markdown files may start with a --- frontmatter block. Templates support", "variables, conditionals, loops and includes."]
        give back join(us_lines, "\n")
    end
    to cli_error_impl(ce_message)
        give back {ok: no, output: "", message: ce_message}
    end
    to cli_success_impl(cs_output)
        give back {ok: yes, output: cs_output, message: ""}
    end
    to parse_site_values_impl(psv_arguments, psv_start)
        set psv_site to map_new_impl(nothing)
        set psv_index to psv_start
        while psv_index < length(psv_arguments)
            if psv_arguments[psv_index] is "--site" and psv_index + 1 < length(psv_arguments) then
                set psv_pair to psv_arguments[psv_index + 1]
                set psv_sep to text.index_of(psv_pair, "=")
                if psv_sep is not nothing then
                    set psv_site to map_put_impl(psv_site, slice_safe(psv_pair, 0, psv_sep), slice_safe(psv_pair, psv_sep + 1, length(psv_pair) - psv_sep - 1))
                end
                set psv_index to psv_index + 2
            else
                set psv_index to psv_index + 1
            end
        end
        give back psv_site
    end
    to run_command_impl(rc_arguments)
        if length(rc_arguments) is 0 then
            give back cli_error_impl("No command. Try 'help'.")
        end
        set rc_command to lowercase(rc_arguments[0])
        if rc_command is "help" or rc_command is "--help" or rc_command is "-h" then
            give back cli_success_impl(usage_impl())
        end
        if rc_command is "build" then
            set rc_options to {content_dir: DEFAULT_CONTENT_DIR, output_dir: DEFAULT_OUTPUT_DIR, layout: DEFAULT_LAYOUT, write: yes, drafts: no, site: map_new_impl(nothing)}
            set rc_i to 1
            while rc_i < length(rc_arguments)
                set rc_arg to rc_arguments[rc_i]
                if rc_arg is "--content" and rc_i + 1 < length(rc_arguments) then
                    set rc_options.content_dir to rc_arguments[rc_i + 1]
                    set rc_i to rc_i + 2
                else if rc_arg is "--output" and rc_i + 1 < length(rc_arguments) then
                    set rc_options.output_dir to rc_arguments[rc_i + 1]
                    set rc_i to rc_i + 2
                else if rc_arg is "--layout" and rc_i + 1 < length(rc_arguments) then
                    set rc_options.layout to rc_arguments[rc_i + 1]
                    set rc_i to rc_i + 2
                else if rc_arg is "--drafts" then
                    set rc_options.drafts to yes
                    set rc_i to rc_i + 1
                else if rc_arg is "--dry-run" then
                    set rc_options.write to no
                    set rc_i to rc_i + 1
                else if rc_arg is "--site" and rc_i + 1 < length(rc_arguments) then
                    set rc_pair to rc_arguments[rc_i + 1]
                    set rc_sep to text.index_of(rc_pair, "=")
                    if rc_sep is not nothing then
                        set rc_options.site to map_put_impl(rc_options.site, slice_safe(rc_pair, 0, rc_sep), slice_safe(rc_pair, rc_sep + 1, length(rc_pair) - rc_sep - 1))
                    end
                    set rc_i to rc_i + 2
                else
                    give back cli_error_impl("Unknown build option: " + rc_arg)
                end
            end
            set rc_built to build_site_impl(rc_options)
            if rc_built.ok is no then
                give back cli_error_impl(rc_built.message + " " + join(rc_built.errors, " "))
            end
            give back cli_success_impl(rc_built.message)
        end
        if rc_command is "render" then
            if length(rc_arguments) < 2 then
                give back cli_error_impl("render needs a file path.")
            end
            set rc_path to rc_arguments[1]
            set rc_layout to ""
            set rc_i to 2
            while rc_i < length(rc_arguments)
                if rc_arguments[rc_i] is "--layout" and rc_i + 1 < length(rc_arguments) then
                    set rc_layout to rc_arguments[rc_i + 1]
                    set rc_i to rc_i + 2
                else
                    give back cli_error_impl("Unknown render option: " + rc_arguments[rc_i])
                end
            end
            set rc_loaded to page_from_file_impl(rc_path, "")
            if rc_loaded.ok is no then
                give back cli_error_impl(rc_loaded.message)
            end
            set rc_html to render_markdown_impl(rc_loaded.body)
            if rc_layout is not "" then
                set rc_layout_read to read_layout_source_impl({layout_source: nothing}, rc_layout)
                if rc_layout_read.ok is no then
                    give back cli_error_impl(rc_layout_read.message)
                end
                set rc_context to map_new_impl(nothing)
                set rc_context to map_put_impl(rc_context, "page", map_put_impl(rc_loaded.page, "content", rc_html))
                set rc_context to map_put_impl(rc_context, "content", rc_html)
                set rc_context to map_put_impl(rc_context, "site", map_new_impl(nothing))
                set rc_context to map_put_impl(rc_context, "pages", [])
                set rc_rendered to render_template_impl(rc_layout_read.source, rc_context, map_new_impl(nothing))
                if rc_rendered.ok is no then
                    give back cli_error_impl(rc_rendered.message)
                end
                give back cli_success_impl(rc_rendered.output)
            end
            give back cli_success_impl(rc_html)
        end
        give back cli_error_impl("Unknown command '" + rc_command + "'. Try 'help'.")
    end
    to main_impl(mn_arguments)
        set mn_result to run_command_impl(mn_arguments)
        if mn_result.ok is yes then
            if mn_result.output is not "" then
                say mn_result.output
            end
        else
            console.error("Error: " + mn_result.message)
        end
    end
    // ---- Public API wrappers ---------------------------------------------
    //
    // Redblue resolves free function calls from the calling scope, so the
    // implementation functions are exposed through wrappers declared last.
    to is_blank(ib_value)
        give back is_blank_impl(ib_value)
    end
    to char_at(ca_value, ca_index)
        give back char_at_impl(ca_value, ca_index)
    end
    to repeat_text(rtx_value, rtx_count)
        give back repeat_text_impl(rtx_value, rtx_count)
    end
    to is_digit_char(idc_value)
        give back is_digit_char_impl(idc_value)
    end
    to is_ident_start(iis_value)
        give back is_ident_start_impl(iis_value)
    end
    to is_ident_char(iic_value)
        give back is_ident_char_impl(iic_value)
    end
    to is_space_char(isc_value)
        give back is_space_char_impl(isc_value)
    end
    to is_punct_char(ipc_value)
        give back is_punct_char_impl(ipc_value)
    end
    to leading_spaces(ls_value)
        give back leading_spaces_impl(ls_value)
    end
    to trim_trailing_spaces(tts_value)
        give back trim_trailing_spaces_impl(tts_value)
    end
    to trim_trailing_whitespace(ttw_value)
        give back trim_trailing_whitespace_impl(ttw_value)
    end
    to normalize_newlines(nn_value)
        give back normalize_newlines_impl(nn_value)
    end
    to split_lines(sl_value)
        give back split_lines_impl(sl_value)
    end
    to list_slice(lsl_items, lsl_start, lsl_count)
        give back list_slice_impl(lsl_items, lsl_start, lsl_count)
    end
    to list_drop_last(ldl_items)
        give back list_drop_last_impl(ldl_items)
    end
    to starts_with_word(sww_value, sww_word)
        give back starts_with_word_impl(sww_value, sww_word)
    end
    to first_word(fw_value)
        give back first_word_impl(fw_value)
    end
    to escape_html(eh_value)
        give back escape_html_impl(eh_value)
    end
    to escape_attr(ea_value)
        give back escape_attr_impl(ea_value)
    end
    to to_text_value(ttv_value)
        give back to_text_value_impl(ttv_value)
    end
    to truthy(tr_value)
        give back truthy_impl(tr_value)
    end
    to is_map(im_value)
        give back is_map_impl(im_value)
    end
    to map_new(mn_value)
        give back map_new_impl(mn_value)
    end
    to map_put(mp_map, mp_key, mp_value)
        give back map_put_impl(mp_map, mp_key, mp_value)
    end
    to map_get(mg_map, mg_key)
        give back map_get_impl(mg_map, mg_key)
    end
    to map_keys(mk_map)
        give back map_keys_impl(mk_map)
    end
    to map_from_record(mfr_value)
        give back map_from_record_impl(mfr_value)
    end
    to normalize_context(nc_value)
        give back normalize_context_impl(nc_value)
    end
    to normalize_partials(np_value)
        give back normalize_partials_impl(np_value)
    end
    to field_get(fg_value, fg_name)
        give back field_get_impl(fg_value, fg_name)
    end
    to lookup_segment(lsg_value, lsg_name)
        give back lookup_segment_impl(lsg_value, lsg_name)
    end
    to lookup_path(lp_context, lp_path)
        give back lookup_path_impl(lp_context, lp_path)
    end
    to context_put(cp_context, cp_name, cp_value)
        give back context_put_impl(cp_context, cp_name, cp_value)
    end
    to slugify(sg_value)
        give back slugify_impl(sg_value)
    end
    to capitalize_word(cw_value)
        give back capitalize_word_impl(cw_value)
    end
    to derive_title(dt_value)
        give back derive_title_impl(dt_value)
    end
    to unquote(uq_value)
        give back unquote_impl(uq_value)
    end
    to strip_inline_comment(sic_value)
        give back strip_inline_comment_impl(sic_value)
    end
    to parse_inline_list(pil_value)
        give back parse_inline_list_impl(pil_value)
    end
    to parse_value(pv_value)
        give back parse_value_impl(pv_value)
    end
    to parse_frontmatter(pf_source)
        give back parse_frontmatter_impl(pf_source)
    end
    to markdown_block_start(mbs_line)
        give back markdown_block_start_impl(mbs_line)
    end
    to markdown_heading(mh_line)
        give back markdown_heading_impl(mh_line)
    end
    to markdown_fence(mf_line)
        give back markdown_fence_impl(mf_line)
    end
    to render_markdown(rm_source)
        give back render_markdown_impl(rm_source)
    end
    to render_blocks(mb_lines)
        give back render_blocks_impl(mb_lines)
    end
    to collect_list(cl_lines, cl_start)
        give back collect_list_impl(cl_lines, cl_start)
    end
    to render_emphasis(em_text)
        give back render_emphasis_impl(em_text)
    end
    to em_find_opener(efo_nodes, efo_closer_index)
        give back em_find_opener_impl(efo_nodes, efo_closer_index)
    end
    to em_rule_ok(ero_opener, ero_closer)
        give back em_rule_ok_impl(ero_opener, ero_closer)
    end
    to render_emphasis_nodes(ren_nodes)
        give back render_emphasis_nodes_impl(ren_nodes)
    end
    to parse_link_target(plt_raw)
        give back parse_link_target_impl(plt_raw)
    end
    to find_bracket_close(fbc_text, fbc_open)
        give back find_bracket_close_impl(fbc_text, fbc_open)
    end
    to parse_inline_link(pil_text, pil_open, pil_is_image)
        give back parse_inline_link_impl(pil_text, pil_open, pil_is_image)
    end
    to render_inline(ri_text)
        give back render_inline_impl(ri_text)
    end
    to ri_marker(rm_index)
        give back ri_marker_impl(rm_index)
    end
    to ri_protect(rp_list, rp_value)
        give back ri_protect_impl(rp_list, rp_value)
    end
    to ri_protect_value(rpv_list, rpv_value)
        give back ri_protect_value_impl(rpv_list, rpv_value)
    end
    to split_top_level(stl_source, stl_sep)
        give back split_top_level_impl(stl_source, stl_sep)
    end
    to eval_expr(ee_source, ee_context)
        give back eval_expr_impl(ee_source, ee_context)
    end
    to expr_tokenize(et_source)
        give back expr_tokenize_impl(et_source)
    end
    to expr_precedence(ep_op)
        give back expr_precedence_impl(ep_op)
    end
    to expr_to_rpn(er_source)
        give back expr_to_rpn_impl(er_source)
    end
    to expr_literal(el_value)
        give back expr_literal_impl(el_value)
    end
    to expr_equal(eeq_left, eeq_right)
        give back expr_equal_impl(eeq_left, eeq_right)
    end
    to expr_compare(ecm_left, ecm_op, ecm_right)
        give back expr_compare_impl(ecm_left, ecm_op, ecm_right)
    end
    to rpn_eval(rpe_rpn, rpe_context)
        give back rpn_eval_impl(rpe_rpn, rpe_context)
    end
    to eval_core(ec_source, ec_context)
        give back eval_core_impl(ec_source, ec_context)
    end
    to apply_filter(af_value, af_spec, af_context)
        give back apply_filter_impl(af_value, af_spec, af_context)
    end
    to template_tokenize(tt_source)
        give back template_tokenize_impl(tt_source)
    end
    to template_link(tl_tokens)
        give back template_link_impl(tl_tokens)
    end
    to template_link_find(tlf_links, tlf_index)
        give back template_link_find_impl(tlf_links, tlf_index)
    end
    to loop_context(lc_context, lc_name, lc_value, lc_position, lc_total)
        give back loop_context_impl(lc_context, lc_name, lc_value, lc_position, lc_total)
    end
    to render_template(rt_source, rt_context, rt_partials)
        give back render_template_impl(rt_source, rt_context, rt_partials)
    end
    to option_get(og_options, og_name, og_default)
        give back option_get_impl(og_options, og_name, og_default)
    end
    to content_file(lp_name)
        give back content_file_impl(lp_name)
    end
    to collect_content_files(cc_dir)
        give back collect_content_files_impl(cc_dir)
    end
    to page_from_file(pff_path, pff_root)
        give back page_from_file_impl(pff_path, pff_root)
    end
    to read_layout_source(rls_options, rls_layout)
        give back read_layout_source_impl(rls_options, rls_layout)
    end
    to build_site(bs_options)
        give back build_site_impl(bs_options)
    end
    to usage()
        give back usage_impl()
    end
    to cli_error(ce_message)
        give back cli_error_impl(ce_message)
    end
    to cli_success(cs_output)
        give back cli_success_impl(cs_output)
    end
    to parse_site_values(psv_arguments, psv_start)
        give back parse_site_values_impl(psv_arguments, psv_start)
    end
    to run_command(rc_arguments)
        give back run_command_impl(rc_arguments)
    end
    to main(mn_arguments)
        give back main_impl(mn_arguments)
    end
    export all
end
AppSsg.main(sys.argv())
