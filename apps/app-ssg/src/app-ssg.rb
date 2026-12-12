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
    constant CACHE_VERSION to 1
    constant DEFAULT_CACHE_FILE to ".ssg-cache.json"
    constant DEFAULT_FEED_PATH to "feed.xml"
    constant DEFAULT_SITEMAP_PATH to "sitemap.xml"
    constant DEFAULT_TAXONOMY_FIELDS to ["tags", "categories"]
    constant PARTIAL_EXTENSIONS to [".html", ".htm", ".tmpl", ".part", ".partial"]
    constant APP_VERSION to "0.1.0"
    constant LOCK_SUFFIX to ".lock"
    constant CACHE_BACKUP_SUFFIX to ".bak"
    constant LOCK_STALE_SECONDS to 300
    // ---- Small text helpers ----------------------------------------------
    to slice_safe_impl(ss_value, ss_start, ss_count)
        set ss_value to to_text_value_impl(ss_value)
        set ss_start to number_value_impl(ss_start, 0)
        set ss_count to number_value_impl(ss_count, 0)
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
        set ca_value to to_text_value_impl(ca_value)
        set ca_index to number_value_impl(ca_index, -1)
        if ca_index < 0 or ca_index >= length(ca_value) then
            give back ""
        end
        give back slice_safe_impl(ca_value, ca_index, 1)
    end
    to repeat_text_impl(rtx_value, rtx_count)
        set rtx_value to to_text_value_impl(rtx_value)
        set rtx_count to number_value_impl(rtx_count, 0)
        set rtx_out to ""
        set rtx_i to 0
        while rtx_i < rtx_count
            set rtx_out to rtx_out + rtx_value
            set rtx_i to rtx_i + 1
        end
        give back rtx_out
    end
    to is_digit_char_impl(idc_value)
        set idc_value to to_text_value_impl(idc_value)
        if length(idc_value) is not 1 then
            give back no
        end
        give back text.index_of("0123456789", idc_value) is not nothing
    end
    to is_ident_start_impl(iis_value)
        set iis_value to to_text_value_impl(iis_value)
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
        set isc_value to to_text_value_impl(isc_value)
        if isc_value is "" then
            give back yes
        end
        give back isc_value is " " or isc_value is "\t" or isc_value is "\n" or isc_value is "\r"
    end
    to is_punct_char_impl(ipc_value)
        set ipc_value to to_text_value_impl(ipc_value)
        if ipc_value is "" then
            give back no
        end
        give back text.index_of(PUNCTUATION, ipc_value) is not nothing
    end
    to leading_spaces_impl(ls_value)
        set ls_value to to_text_value_impl(ls_value)
        set ls_i to 0
        while ls_i < length(ls_value) and char_at_impl(ls_value, ls_i) is " "
            set ls_i to ls_i + 1
        end
        give back ls_i
    end
    to trim_trailing_spaces_impl(tts_value)
        set tts_value to to_text_value_impl(tts_value)
        set tts_end to length(tts_value)
        while tts_end > 0 and char_at_impl(tts_value, tts_end - 1) is " "
            set tts_end to tts_end - 1
        end
        give back slice_safe_impl(tts_value, 0, tts_end)
    end
    to trim_trailing_whitespace_impl(ttw_value)
        set ttw_value to to_text_value_impl(ttw_value)
        set ttw_end to length(ttw_value)
        while ttw_end > 0
            set ttw_ch to char_at_impl(ttw_value, ttw_end - 1)
            if ttw_ch is not " " and ttw_ch is not "\t" and ttw_ch is not "\n" and ttw_ch is not "\r" then
                break
            end
            set ttw_end to ttw_end - 1
        end
        give back slice_safe_impl(ttw_value, 0, ttw_end)
    end
    to normalize_newlines_impl(nn_value)
        set nn_value to to_text_value_impl(nn_value)
        set nn_out to text.replace(nn_value, "\r\n", "\n")
        set nn_out to text.replace(nn_out, "\r", "\n")
        set nn_out to text.replace(nn_out, "\t", "    ")
        give back nn_out
    end
    to list_at_safe_impl(las_items, las_index)
        if is_list(las_items) is no then
            give back nothing
        end
        set las_index to number_value_impl(las_index, -1)
        if las_index < 0 or las_index >= length(las_items) then
            give back nothing
        end
        give back las_items[las_index]
    end
    to split_lines_impl(sl_value)
        set sl_value to to_text_value_impl(sl_value)
        set sl_lines to text.split(sl_value, "\n")
        if length(sl_lines) > 0 and sl_lines[length(sl_lines) - 1] is "" then
            set sl_lines to list_drop_last_impl(sl_lines)
        end
        give back sl_lines
    end
    to list_slice_impl(lsl_items, lsl_start, lsl_count)
        set lsl_out to []
        if is_list(lsl_items) is no then
            give back lsl_out
        end
        set lsl_start to number_value_impl(lsl_start, 0)
        set lsl_count to number_value_impl(lsl_count, 0)
        if lsl_start < 0 then
            set lsl_start to 0
        end
        if lsl_count < 0 then
            set lsl_count to 0
        end
        set lsl_i to lsl_start
        set lsl_stop to lsl_start + lsl_count
        while lsl_i < lsl_stop and lsl_i < length(lsl_items)
            set lsl_out to push(lsl_out, lsl_items[lsl_i])
            set lsl_i to lsl_i + 1
        end
        give back lsl_out
    end
    to list_drop_last_impl(ldl_items)
        if is_list(ldl_items) is no then
            give back []
        end
        if length(ldl_items) is 0 then
            give back []
        end
        give back list_slice_impl(ldl_items, 0, length(ldl_items) - 1)
    end
    to starts_with_word_impl(sww_value, sww_word)
        set sww_value to to_text_value_impl(sww_value)
        set sww_word to to_text_value_impl(sww_word)
        if length(sww_value) < length(sww_word) then
            give back no
        end
        if lowercase(slice_safe_impl(sww_value, 0, length(sww_word))) is not lowercase(sww_word) then
            give back no
        end
        if length(sww_value) is length(sww_word) then
            give back yes
        end
        set sww_next to char_at_impl(sww_value, length(sww_word))
        give back is_space_char_impl(sww_next)
    end
    to first_word_impl(fw_value)
        set fw_value to to_text_value_impl(fw_value)
        set fw_trimmed to trim(fw_value)
        set fw_index to text.index_of(fw_trimmed, " ")
        if fw_index is nothing then
            give back lowercase(fw_trimmed)
        end
        give back lowercase(slice_safe_impl(fw_trimmed, 0, fw_index))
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
    to accent_fold_impl(af_value)
        set af_pairs to [
            ["\u00e0", "a"], ["\u00e1", "a"], ["\u00e2", "a"], ["\u00e3", "a"], ["\u00e4", "a"], ["\u00e5", "a"],
            ["\u0101", "a"], ["\u0103", "a"], ["\u0105", "a"],
            ["\u00e7", "c"], ["\u0107", "c"], ["\u010d", "c"],
            ["\u010f", "d"], ["\u0111", "d"],
            ["\u00e8", "e"], ["\u00e9", "e"], ["\u00ea", "e"], ["\u00eb", "e"], ["\u0113", "e"], ["\u0117", "e"], ["\u0119", "e"], ["\u011b", "e"],
            ["\u011f", "g"],
            ["\u00ec", "i"], ["\u00ed", "i"], ["\u00ee", "i"], ["\u00ef", "i"], ["\u012b", "i"], ["\u012f", "i"], ["\u0131", "i"],
            ["\u0142", "l"],
            ["\u00f1", "n"], ["\u0144", "n"], ["\u0148", "n"],
            ["\u00f2", "o"], ["\u00f3", "o"], ["\u00f4", "o"], ["\u00f5", "o"], ["\u00f6", "o"], ["\u00f8", "o"], ["\u014d", "o"], ["\u0151", "o"],
            ["\u0159", "r"],
            ["\u00df", "ss"], ["\u015b", "s"], ["\u0161", "s"],
            ["\u0165", "t"], ["\u0163", "t"],
            ["\u00f9", "u"], ["\u00fa", "u"], ["\u00fb", "u"], ["\u00fc", "u"], ["\u016b", "u"], ["\u016f", "u"], ["\u0171", "u"],
            ["\u00fd", "y"], ["\u00ff", "y"],
            ["\u017a", "z"], ["\u017c", "z"], ["\u017e", "z"],
            ["\u00e6", "ae"], ["\u0153", "oe"]
        ]
        set af_out to af_value
        for each af_pair in af_pairs
            set af_out to text.replace(af_out, af_pair[0], af_pair[1])
        end
        give back af_out
    end
    to text_has_non_ascii_impl(tna_value)
        for each tna_byte in bytes.from_text(tna_value)
            if tna_byte > 127 then
                give back yes
            end
        end
        give back no
    end
    to slugify_impl(sg_value)
        set sg_source to to_text_value_impl(sg_value)
        set sg_out to lowercase(sg_source)
        set sg_out to accent_fold_impl(sg_out)
        set sg_out to regex.replace(sg_out, "[^a-z0-9]+", "-")
        while starts_with(sg_out, "-")
            set sg_out to slice_safe_impl(sg_out, 1, length(sg_out) - 1)
        end
        while ends_with(sg_out, "-")
            set sg_out to slice_safe_impl(sg_out, 0, length(sg_out) - 1)
        end
        if sg_out is "" then
            if text_has_non_ascii_impl(sg_source) is yes then
                give back "page-" + slice_safe_impl(hash_sha256(sg_source), 0, 10)
            end
            give back "page"
        end
        give back sg_out
    end
    to capitalize_word_impl(cw_value)
        set cw_value to to_text_value_impl(cw_value)
        if cw_value is "" then
            give back ""
        end
        give back uppercase(char_at_impl(cw_value, 0)) + slice_safe_impl(cw_value, 1, length(cw_value) - 1)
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
        set uq_value to to_text_value_impl(uq_value)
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
        set uq_inner to slice_safe_impl(uq_text, 1, length(uq_text) - 2)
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
        set sic_value to to_text_value_impl(sic_value)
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
                give back trim(slice_safe_impl(sic_value, 0, sic_i))
            else
                set sic_i to sic_i + 1
            end
        end
        give back trim(sic_value)
    end
    to parse_inline_list_impl(pil_value)
        set pil_value to to_text_value_impl(pil_value)
        set pil_text to trim(pil_value)
        if length(pil_text) < 2 then
            give back []
        end
        if char_at_impl(pil_text, 0) is not "[" or char_at_impl(pil_text, length(pil_text) - 1) is not "]" then
            give back []
        end
        set pil_inner to slice_safe_impl(pil_text, 1, length(pil_text) - 2)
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
        set pv_value to to_text_value_impl(pv_value)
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
        set pf_source to to_text_value_impl(pf_source)
        if starts_with(pf_source, "\uFEFF") is yes then
            set pf_source to slice_safe_impl(pf_source, 1, length(pf_source) - 1)
        end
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
        set rm_source to to_text_value_impl(rm_source)
        set rm_normalized to normalize_newlines_impl(rm_source)
        set rm_lines to split_lines_impl(rm_normalized)
        give back render_blocks_impl(rm_lines)
    end
    to render_blocks_impl(mb_lines)
        if is_list(mb_lines) is no then
            give back ""
        end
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
                    set mb_close_match to regex.match(mb_close_line, "^(`{3,}|~{3,})[ ]*$")
                    if mb_close_match is not nothing then
                        set mb_close_fence to mb_close_match.groups[1]
                        if char_at_impl(mb_close_fence, 0) is char_at_impl(mb_fence.fence, 0) and length(mb_close_fence) >= length(mb_fence.fence) then
                            set mb_index to mb_index + 1
                            break
                        end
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
                        set mb_code_lines to push(mb_code_lines, slice_safe_impl(mb_lines[mb_index], 4, length(mb_lines[mb_index]) - 4))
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
            else if regex.is_match(to_text_value_impl(list_at_safe_impl(mb_lines, mb_index + 1)), "^[ ]*(=+|-+)[ ]*$") is yes then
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
        set cl_loose to no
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
                    set cl_look to cl_index + 1
                    while cl_look < length(cl_lines) and trim(cl_lines[cl_look]) is ""
                        set cl_look to cl_look + 1
                    end
                    if cl_look < length(cl_lines) then
                        set cl_look_match to regex.match(cl_lines[cl_look], "^([ ]*)([-+*]|[0-9]+[.)])[ ]+(.*)$")
                        if cl_look_match is not nothing then
                            if length(cl_look_match.groups[1]) is cl_indent then
                                set cl_look_ordered to regex.is_match(cl_look_match.groups[2], "^[0-9]")
                                set cl_marker_same to cl_look_match.groups[2] is cl_first.groups[2]
                                if cl_ordered is yes and cl_look_ordered is yes then
                                    set cl_marker_same to yes
                                end
                                if cl_look_ordered is cl_ordered and cl_marker_same is yes then
                                    set cl_loose to yes
                                    set cl_index to cl_look
                                    break
                                end
                            end
                        end
                    end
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
                set cl_item_lines to push(cl_item_lines, slice_safe_impl(cl_next, cl_strip, length(cl_next) - cl_strip))
                set cl_index to cl_index + 1
            end
            set cl_items to push(cl_items, cl_item_lines)
        end
        set cl_parts to []
        set cl_item_index to 0
        while cl_item_index < length(cl_items)
            set cl_item_lines to cl_items[cl_item_index]
            set ml_frames to push(ml_frames, {items: cl_items, parts: cl_parts, index: cl_index, item_index: cl_item_index, ordered: cl_ordered, start_number: cl_start_number, indent: cl_indent, loose: cl_loose})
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
            set cl_loose to cl_frame.loose
            set cl_item_lines to cl_items[cl_item_index]
            set cl_tight_done to no
            if cl_loose is no then
                set cl_tight_start to 0
                while cl_tight_start < length(cl_item_lines)
                    if markdown_block_start_impl(cl_item_lines[cl_tight_start]) is yes then
                        break
                    end
                    set cl_tight_start to cl_tight_start + 1
                end
                if cl_tight_start > 0 then
                    if starts_with(cl_html, "<p>") is yes then
                        set cl_tight_end to text.index_of(cl_html, "</p>")
                        if cl_tight_end is not nothing then
                            set cl_tight_inline to slice_safe_impl(cl_html, 3, cl_tight_end - 3)
                            set cl_tight_tail to slice_safe_impl(cl_html, cl_tight_end + 4, length(cl_html) - cl_tight_end - 4)
                            if starts_with(cl_tight_tail, "\n") is yes then
                                set cl_tight_tail to slice_safe_impl(cl_tight_tail, 1, length(cl_tight_tail) - 1)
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
    to delim_closeable_impl(dc_value)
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
        set em_text to to_text_value_impl(em_text)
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
                if delim_closeable_impl(em_node) is yes then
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
                set plt_url to trim(slice_safe_impl(plt_text, 0, plt_first))
                set plt_title to slice_safe_impl(plt_text, plt_first + 1, plt_last - plt_first - 1)
            end
        else if contains(plt_text, "'") is yes then
            set plt_first to text.index_of(plt_text, "'")
            set plt_last to text.last_index_of(plt_text, "'")
            if plt_last > plt_first then
                set plt_url to trim(slice_safe_impl(plt_text, 0, plt_first))
                set plt_title to slice_safe_impl(plt_text, plt_first + 1, plt_last - plt_first - 1)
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
    to find_link_target_close_impl(flt_text, flt_start)
        set flt_depth to 0
        set flt_quote to ""
        set flt_i to flt_start
        while flt_i < length(flt_text)
            set flt_ch to char_at_impl(flt_text, flt_i)
            if flt_quote is not "" then
                if flt_ch is "\\" and flt_i + 1 < length(flt_text) then
                    set flt_i to flt_i + 2
                else if flt_ch is flt_quote then
                    set flt_quote to ""
                    set flt_i to flt_i + 1
                else
                    set flt_i to flt_i + 1
                end
            else if flt_ch is "\\" then
                set flt_i to flt_i + 2
            else if flt_ch is "\"" or flt_ch is "'" then
                set flt_quote to flt_ch
                set flt_i to flt_i + 1
            else if flt_ch is "(" then
                set flt_depth to flt_depth + 1
                set flt_i to flt_i + 1
            else if flt_ch is ")" then
                if flt_depth is 0 then
                    give back flt_i
                end
                set flt_depth to flt_depth - 1
                set flt_i to flt_i + 1
            else
                set flt_i to flt_i + 1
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
        set pil_target_close to find_link_target_close_impl(pil_text, pil_close + 2)
        if pil_target_close is nothing then
            give back nothing
        end
        set pil_target_raw to slice_safe_impl(pil_text, pil_close + 2, pil_target_close - pil_close - 2)
        set pil_target to parse_link_target_impl(pil_target_raw)
        set pil_label to slice_safe_impl(pil_text, pil_open + 1, pil_close - pil_open - 1)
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
        give back {html: pil_html, next: pil_target_close + 1}
    end
    to render_inline_impl(ri_text)
        set ri_text to to_text_value_impl(ri_text)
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
                set ri_rest to slice_safe_impl(ri_source, ri_i + ri_run, length(ri_source) - ri_i - ri_run)
                set ri_close to text.index_of(ri_rest, repeat_text_impl("`", ri_run))
                if ri_close is nothing then
                    set ri_buffer to ri_buffer + repeat_text_impl("`", ri_run)
                    set ri_i to ri_i + ri_run
                else
                    set ri_code to slice_safe_impl(ri_rest, 0, ri_close)
                    set ri_code to text.replace(ri_code, "\n", " ")
                    if length(ri_code) >= 2 and starts_with(ri_code, " ") is yes and ends_with(ri_code, " ") is yes and trim(ri_code) is not "" then
                        set ri_code to slice_safe_impl(ri_code, 1, length(ri_code) - 2)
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
                set ri_rest to slice_safe_impl(ri_source, ri_i + 1, length(ri_source) - ri_i - 1)
                set ri_close to text.index_of(ri_rest, ">")
                if ri_close is not nothing then
                    set ri_inside to slice_safe_impl(ri_rest, 0, ri_close)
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
                    set ri_buffer to slice_safe_impl(ri_buffer, 0, length(ri_buffer) - 1) + "<br />\n"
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
        if is_list(rp_list) is no then
            set rp_list to []
        end
        set rp_new to []
        for each rp_item in rp_list
            set rp_new to push(rp_new, rp_item)
        end
        set rp_new to push(rp_new, rp_value)
        give back rp_new
    end
    to ri_protect_value_impl(rpv_list, rpv_value)
        if is_list(rpv_list) is no then
            set rpv_list to []
        end
        set rpv_new to []
        for each rpv_item in rpv_list
            set rpv_new to push(rpv_new, rpv_item)
        end
        set rpv_new to push(rpv_new, rpv_value)
        give back rpv_new
    end
    // ---- Expression evaluation -------------------------------------------
    to split_top_level_impl(stl_source, stl_sep)
        set stl_source to to_text_value_impl(stl_source)
        set stl_sep to to_text_value_impl(stl_sep)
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
            else if stl_parens is 0 and stl_brackets is 0 and length(stl_sep) > 0 and slice_safe_impl(stl_source, stl_i, length(stl_sep)) is stl_sep then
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
        set ee_text to trim(to_text_value_impl(ee_source))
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
    to expr_validate_core_impl(evc_source)
        if trim(evc_source) is "" then
            give back {ok: no, message: "Invalid expression: empty expression."}
        end
        set evc_rpn to expr_to_rpn_impl(evc_source)
        set evc_depth to 0
        for each evc_token in evc_rpn
            if evc_token.kind is "text" or evc_token.kind is "number" or evc_token.kind is "list" or evc_token.kind is "ident" then
                set evc_depth to evc_depth + 1
            else if evc_token.kind is "op" then
                if evc_token.unary is yes then
                    if evc_depth < 1 then
                        give back {ok: no, message: "Invalid expression: missing operand."}
                    end
                else
                    if evc_depth < 2 then
                        give back {ok: no, message: "Invalid expression: missing operand."}
                    end
                    set evc_depth to evc_depth - 1
                end
            else
                give back {ok: no, message: "Invalid expression: unbalanced parentheses."}
            end
        end
        if evc_depth is not 1 then
            give back {ok: no, message: "Invalid expression: incomplete expression."}
        end
        give back {ok: yes, message: ""}
    end
    to template_eval_expr_impl(tee_source, tee_context)
        set tee_text to trim(tee_source)
        set tee_parts to split_top_level_impl(tee_text, "|")
        set tee_valid to expr_validate_core_impl(trim(tee_parts[0]))
        if tee_valid.ok is no then
            give back {ok: no, value: nothing, message: tee_valid.message}
        end
        set tee_filters to validate_filters_impl(tee_parts)
        if tee_filters.ok is no then
            give back {ok: no, value: nothing, message: tee_filters.message}
        end
        try
            give back {ok: yes, value: eval_expr_impl(tee_text, tee_context), message: ""}
        catch tee_error
            give back {ok: no, value: nothing, message: "Invalid expression: " + to_text(tee_error)}
        end
    end
    to template_validate_impl(tv_tokens)
        set tv_stack to []
        for each tv_token in tv_tokens
            if tv_token.kind is "var" then
                set tv_filters to validate_filters_impl(split_top_level_impl(trim(tv_token.expr), "|"))
                if tv_filters.ok is no then
                    give back tv_filters
                end
            else if tv_token.kind is "tag" then
                set tv_filters to validate_filters_impl(split_top_level_impl(trim(tv_token.value), "|"))
                if tv_filters.ok is no then
                    give back tv_filters
                end
                set tv_name to first_word_impl(tv_token.value)
                if tv_name is "if" or tv_name is "for" then
                    set tv_stack to push(tv_stack, {name: tv_name, else_seen: no})
                else if tv_name is "else" then
                    if length(tv_stack) is 0 then
                        give back {ok: no, message: "Unexpected else tag."}
                    end
                    set tv_top to tv_stack[length(tv_stack) - 1]
                    if tv_top.name is not "if" then
                        give back {ok: no, message: "Unexpected else tag."}
                    end
                    if tv_top.else_seen is yes then
                        give back {ok: no, message: "Unexpected else tag: duplicate else inside if."}
                    end
                    set tv_top.else_seen to yes
                    set tv_stack to list_drop_last_impl(tv_stack)
                    set tv_stack to push(tv_stack, tv_top)
                else if tv_name is "endif" then
                    if length(tv_stack) is 0 then
                        give back {ok: no, message: "Unexpected endif tag."}
                    end
                    set tv_top to tv_stack[length(tv_stack) - 1]
                    if tv_top.name is not "if" then
                        give back {ok: no, message: "Unexpected endif tag."}
                    end
                    set tv_stack to list_drop_last_impl(tv_stack)
                else if tv_name is "endfor" then
                    if length(tv_stack) is 0 then
                        give back {ok: no, message: "Unexpected endfor tag."}
                    end
                    set tv_top to tv_stack[length(tv_stack) - 1]
                    if tv_top.name is not "for" then
                        give back {ok: no, message: "Unexpected endfor tag."}
                    end
                    set tv_stack to list_drop_last_impl(tv_stack)
                else if tv_name is not "include" then
                    give back {ok: no, message: "Unknown tag '" + tv_name + "'."}
                end
            end
        end
        if length(tv_stack) > 0 then
            give back {ok: no, message: "Unclosed " + tv_stack[length(tv_stack) - 1].name + " tag."}
        end
        give back {ok: yes, message: ""}
    end
    to expr_tokenize_impl(et_source)
        set et_source to to_text_value_impl(et_source)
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
                set et_tokens to push(et_tokens, {kind: "number", value: slice_safe_impl(et_source, et_start, et_i - et_start)})
            else if is_ident_start_impl(et_ch) is yes then
                set et_start to et_i
                set et_i to et_i + 1
                while et_i < length(et_source) and is_ident_char_impl(char_at_impl(et_source, et_i)) is yes
                    set et_i to et_i + 1
                end
                set et_tokens to push(et_tokens, {kind: "ident", value: slice_safe_impl(et_source, et_start, et_i - et_start)})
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
                            set et_tokens to push(et_tokens, {kind: "list", value: slice_safe_impl(et_source, et_list_start, et_i - et_list_start)})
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
        set ep_lower to lowercase(to_text_value_impl(ep_op))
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
        set el_lower to lowercase(to_text_value_impl(el_value))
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
        if ecm_op is "<" or ecm_op is ">" or ecm_op is "<=" or ecm_op is ">=" then
            if type_of(ecm_left) is not "number" or type_of(ecm_right) is not "number" then
                give back no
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
        if is_list(rpe_rpn) is no then
            give back nothing
        end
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
                    if length(rpe_values) < 1 then
                        give back nothing
                    end
                    set rpe_a to rpe_values[length(rpe_values) - 1]
                    set rpe_values to list_drop_last_impl(rpe_values)
                    set rpe_values to push(rpe_values, truthy_impl(rpe_a) is no)
                else if rpe_op is "-" and rpe_token.unary is yes then
                    if length(rpe_values) < 1 then
                        give back nothing
                    end
                    set rpe_a to rpe_values[length(rpe_values) - 1]
                    set rpe_values to list_drop_last_impl(rpe_values)
                    set rpe_values to push(rpe_values, 0 - rpe_a)
                else
                    if length(rpe_values) < 2 then
                        give back nothing
                    end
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
        set ec_source to to_text_value_impl(ec_source)
        if trim(ec_source) is "" then
            give back nothing
        end
        give back rpn_eval_impl(expr_to_rpn_impl(ec_source), ec_context)
    end
    to filter_name_impl(fni_spec)
        set fni_text to trim(to_text_value_impl(fni_spec))
        set fni_name to fni_text
        set fni_open to text.index_of(fni_text, "(")
        if fni_open is not nothing and ends_with(fni_text, ")") is yes then
            set fni_name to trim(slice_safe_impl(fni_text, 0, fni_open))
        end
        give back lowercase(fni_name)
    end
    to filter_known_impl(fkn_name)
        set fkn_names to ["upper", "uppercase", "lower", "lowercase", "trim", "escape", "html", "length", "default", "join", "first", "last", "reverse"]
        for each fkn_candidate in fkn_names
            if fkn_name is fkn_candidate then
                give back yes
            end
        end
        give back no
    end
    to validate_filters_impl(vf_parts)
        set vf_index to 1
        while vf_index < length(vf_parts)
            set vf_name to filter_name_impl(vf_parts[vf_index])
            if filter_known_impl(vf_name) is no then
                give back {ok: no, message: "Unknown filter '" + vf_name + "'."}
            end
            set vf_index to vf_index + 1
        end
        give back {ok: yes, message: ""}
    end
    to apply_filter_impl(af_value, af_spec, af_context)
        set af_spec to trim(to_text_value_impl(af_spec))
        if af_spec is "" then
            give back af_value
        end
        set af_name to af_spec
        set af_args to []
        set af_open to text.index_of(af_spec, "(")
        if af_open is not nothing and ends_with(af_spec, ")") is yes then
            set af_name to trim(slice_safe_impl(af_spec, 0, af_open))
            set af_arg_text to slice_safe_impl(af_spec, af_open + 1, length(af_spec) - af_open - 2)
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
        give back nothing
    end
    // ---- Template tokenizing, linking and rendering ----------------------
    to template_tokenize_impl(tt_source)
        set tt_source to to_text_value_impl(tt_source)
        set tt_tokens to []
        set tt_buffer to ""
        set tt_i to 0
        while tt_i < length(tt_source)
            if slice_safe_impl(tt_source, tt_i, 3) is "{{{" then
                set tt_rest to slice_safe_impl(tt_source, tt_i + 3, length(tt_source) - tt_i - 3)
                set tt_close to text.index_of(tt_rest, "}}}")
                if tt_close is nothing then
                    set tt_buffer to tt_buffer + "{"
                    set tt_i to tt_i + 1
                else
                    set tt_inner to slice_safe_impl(tt_rest, 0, tt_close)
                    if starts_with(tt_inner, "-") then
                        set tt_buffer to trim_trailing_whitespace_impl(tt_buffer)
                        set tt_inner to slice_safe_impl(tt_inner, 1, length(tt_inner) - 1)
                    end
                    set tt_skip to no
                    if ends_with(tt_inner, "-") then
                        set tt_inner to slice_safe_impl(tt_inner, 0, length(tt_inner) - 1)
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
            else if slice_safe_impl(tt_source, tt_i, 2) is "{{" then
                set tt_rest to slice_safe_impl(tt_source, tt_i + 2, length(tt_source) - tt_i - 2)
                set tt_close to text.index_of(tt_rest, "}}")
                if tt_close is nothing then
                    set tt_buffer to tt_buffer + "{"
                    set tt_i to tt_i + 1
                else
                    set tt_inner to slice_safe_impl(tt_rest, 0, tt_close)
                    if starts_with(tt_inner, "-") then
                        set tt_buffer to trim_trailing_whitespace_impl(tt_buffer)
                        set tt_inner to slice_safe_impl(tt_inner, 1, length(tt_inner) - 1)
                    end
                    set tt_skip to no
                    if ends_with(tt_inner, "-") then
                        set tt_inner to slice_safe_impl(tt_inner, 0, length(tt_inner) - 1)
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
            else if slice_safe_impl(tt_source, tt_i, 2) is "{%" then
                set tt_rest to slice_safe_impl(tt_source, tt_i + 2, length(tt_source) - tt_i - 2)
                set tt_close to text.index_of(tt_rest, "%}")
                if tt_close is nothing then
                    set tt_buffer to tt_buffer + "{"
                    set tt_i to tt_i + 1
                else
                    set tt_inner to slice_safe_impl(tt_rest, 0, tt_close)
                    if starts_with(tt_inner, "-") then
                        set tt_buffer to trim_trailing_whitespace_impl(tt_buffer)
                        set tt_inner to slice_safe_impl(tt_inner, 1, length(tt_inner) - 1)
                    end
                    set tt_skip to no
                    if ends_with(tt_inner, "-") then
                        set tt_inner to slice_safe_impl(tt_inner, 0, length(tt_inner) - 1)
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
            else if slice_safe_impl(tt_source, tt_i, 2) is "{#" then
                set tt_rest to slice_safe_impl(tt_source, tt_i + 2, length(tt_source) - tt_i - 2)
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
        if is_list(tl_tokens) is no then
            give back tl_links
        end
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
        set rt_structure to template_validate_impl(rt_tokens)
        if rt_structure.ok is no then
            give back {ok: no, output: "", message: rt_structure.message}
        end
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
                    set rt_eval to template_eval_expr_impl(rt_token.expr, rt_frame.context)
                    if rt_eval.ok is no then
                        give back {ok: no, output: "", message: rt_eval.message}
                    end
                    set rt_value to rt_eval.value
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
                        set rt_condition to trim(slice_safe_impl(rt_tag, 2, length(rt_tag) - 2))
                        set rt_next to rt_link.end_index + 1
                        set rt_condition_eval to template_eval_expr_impl(rt_condition, rt_frame.context)
                        if rt_condition_eval.ok is no then
                            give back {ok: no, output: "", message: rt_condition_eval.message}
                        end
                        if truthy_impl(rt_condition_eval.value) is yes then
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
                        set rt_rest to trim(slice_safe_impl(rt_tag, 3, length(rt_tag) - 3))
                        set rt_in_pos to text.index_of(rt_rest, " in ")
                        if rt_in_pos is nothing then
                            give back {ok: no, output: "", message: "for tag needs 'name in expression'."}
                        end
                        set rt_var to trim(slice_safe_impl(rt_rest, 0, rt_in_pos))
                        set rt_expr to trim(slice_safe_impl(rt_rest, rt_in_pos + 4, length(rt_rest) - rt_in_pos - 4))
                        set rt_next to rt_link.end_index + 1
                        set rt_items_eval to template_eval_expr_impl(rt_expr, rt_frame.context)
                        if rt_items_eval.ok is no then
                            give back {ok: no, output: "", message: rt_items_eval.message}
                        end
                        set rt_items to rt_items_eval.value
                        if not is_list(rt_items) then
                            set rt_items to []
                        end
                        if length(rt_items) > 0 then
                            set rt_loop_ctx to loop_context_impl(rt_frame.context, rt_var, rt_items[0], 0, length(rt_items))
                            set rt_children to push(rt_children, {kind: "loop", tokens: rt_frame.tokens, links: rt_frame.links, body_start: rt_frame.index + 1, body_stop: rt_link.end_index, items: rt_items, var: rt_var, pos: 1, context: rt_frame.context, depth: rt_frame.depth})
                            set rt_children to push(rt_children, {kind: "block", tokens: rt_frame.tokens, links: rt_frame.links, index: rt_frame.index + 1, stop: rt_link.end_index, context: rt_loop_ctx, depth: rt_frame.depth})
                        end
                    else if rt_name is "include" then
                        set rt_include_expr to trim(slice_safe_impl(rt_tag, 7, length(rt_tag) - 7))
                        set rt_include_eval to template_eval_expr_impl(rt_include_expr, rt_frame.context)
                        if rt_include_eval.ok is no then
                            give back {ok: no, output: "", message: rt_include_eval.message}
                        end
                        set rt_include_name to to_text_value_impl(rt_include_eval.value)
                        set rt_include to map_get_impl(rt_partials, rt_include_name)
                        if rt_include.found is no then
                            give back {ok: no, output: "", message: "Missing include '" + rt_include_name + "'."}
                        end
                        if rt_frame.depth >= 20 then
                            give back {ok: no, output: "", message: "Include depth exceeded while including '" + rt_include_name + "'."}
                        end
                        if rt_include.found is yes and rt_frame.depth < 20 then
                            set rt_inc_tokens to template_tokenize_impl(to_text_value_impl(rt_include.value))
                            set rt_inc_structure to template_validate_impl(rt_inc_tokens)
                            if rt_inc_structure.ok is no then
                                give back {ok: no, output: "", message: rt_inc_structure.message}
                            end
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
    to count_words_impl(pwc_value)
        set pwc_text to trim(to_text_value_impl(pwc_value))
        if pwc_text is "" then
            give back 0
        end
        set pwc_text to regex.replace(pwc_text, "[ \t\r\n]+", " ")
        set pwc_count to 0
        for each pwc_part in text.split(pwc_text, " ")
            if trim(pwc_part) is not "" then
                set pwc_count to pwc_count + 1
            end
        end
        give back pwc_count
    end
    to page_excerpt_impl(pex_body)
        set pex_body to to_text_value_impl(pex_body)
        set pex_lines to split_lines_impl(normalize_newlines_impl(pex_body))
        set pex_block to []
        set pex_started to no
        set pex_in_code to no
        for each pex_line in pex_lines
            set pex_trimmed to trim(pex_line)
            if pex_in_code is yes then
                if regex.is_match(pex_trimmed, "^(`{3,}|~{3,})[ ]*$") is yes then
                    set pex_in_code to no
                end
            else if pex_trimmed is "" then
                if pex_started is yes then
                    break
                end
            else if pex_started is yes then
                set pex_block to push(pex_block, pex_line)
            else
                if regex.is_match(pex_trimmed, "^[ ]{0,3}#{1,6}[ ]+") is no then
                    if regex.is_match(pex_trimmed, "^[ ]{0,3}(`{3,}|~{3,})") is yes then
                        set pex_in_code to yes
                    else
                        set pex_block to push(pex_block, pex_line)
                        set pex_started to yes
                    end
                end
            end
        end
        if length(pex_block) is 0 then
            give back ""
        end
        set pex_text to html_to_text_impl(render_markdown_impl(join(pex_block, "\n")))
        give back truncate_text_impl(trim(pex_text), 200)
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
        set pff_excerpt_field to map_get_impl(pff_page, "excerpt")
        if pff_excerpt_field.found is no or to_text_value_impl(pff_excerpt_field.value) is "" then
            set pff_generated_excerpt to page_excerpt_impl(pff_parsed.body)
            if pff_generated_excerpt is not "" then
                set pff_page to map_put_impl(pff_page, "excerpt", pff_generated_excerpt)
            end
        end
        set pff_words to count_words_impl(html_to_text_impl(render_markdown_impl(pff_parsed.body)))
        set pff_minutes to floor(pff_words / 200)
        if pff_words > 0 and pff_minutes < 1 then
            set pff_minutes to 1
        end
        set pff_page to map_put_impl(pff_page, "word_count", pff_words)
        set pff_page to map_put_impl(pff_page, "reading_time", pff_minutes)
        give back {ok: yes, page: pff_page, body: pff_parsed.body, message: ""}
    end
    to duplicate_page_errors_impl(dpe_pages)
        set dpe_errors to []
        set dpe_slugs to map_new_impl(nothing)
        set dpe_outputs to map_new_impl(nothing)
        for each dpe_page in dpe_pages
            set dpe_source to to_text_value_impl(map_get_impl(dpe_page, "source").value)
            set dpe_slug to to_text_value_impl(map_get_impl(dpe_page, "slug").value)
            set dpe_output to to_text_value_impl(map_get_impl(dpe_page, "output").value)
            set dpe_slug_found to map_get_impl(dpe_slugs, dpe_slug)
            if dpe_slug_found.found is yes then
                set dpe_errors to push(dpe_errors, "Duplicate page slug '" + dpe_slug + "' from " + to_text_value_impl(dpe_slug_found.value) + " and " + dpe_source + ".")
            else
                set dpe_slugs to map_put_impl(dpe_slugs, dpe_slug, dpe_source)
            end
            set dpe_output_found to map_get_impl(dpe_outputs, dpe_output)
            if dpe_output_found.found is yes then
                set dpe_errors to push(dpe_errors, "Duplicate page output '" + dpe_output + "' from " + to_text_value_impl(dpe_output_found.value) + " and " + dpe_source + ".")
            else
                set dpe_outputs to map_put_impl(dpe_outputs, dpe_output, dpe_source)
            end
        end
        give back dpe_errors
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
    // ---- Canonical values, XML and date helpers --------------------------
    to canonical_value_impl(cvv_value)
        set cvv_type to type_of(cvv_value)
        if cvv_type is "text" then
            give back cvv_value
        end
        if cvv_type is "number" then
            give back to_text(cvv_value)
        end
        if cvv_type is "yes/no" then
            if cvv_value is yes then
                give back "true"
            end
            give back "false"
        end
        if cvv_type is "nothing" then
            give back "null"
        end
        if is_list(cvv_value) then
            set cvv_parts to []
            for each cvv_item in cvv_value
                set cvv_parts to push(cvv_parts, canonical_value_impl(cvv_item))
            end
            give back "[" + join(cvv_parts, ",") + "]"
        end
        if is_map_impl(cvv_value) then
            set cvv_keys to sort(map_keys_impl(cvv_value))
            set cvv_parts to []
            for each cvv_key in cvv_keys
                set cvv_parts to push(cvv_parts, to_text_value_impl(cvv_key) + "=" + canonical_value_impl(map_get_impl(cvv_value, cvv_key).value))
            end
            give back "{" + join(cvv_parts, ";") + "}"
        end
        if is_record(cvv_value) then
            set cvv_keys to sort(keys(cvv_value))
            set cvv_parts to []
            for each cvv_key in cvv_keys
                set cvv_parts to push(cvv_parts, to_text_value_impl(cvv_key) + "=" + canonical_value_impl(collections.field(cvv_value, cvv_key)))
            end
            give back "{" + join(cvv_parts, ";") + "}"
        end
        give back to_text_value_impl(cvv_value)
    end
    to xml_escape_impl(xee_value)
        set xee_out to to_text_value_impl(xee_value)
        set xee_out to text.replace(xee_out, "&", "&amp;")
        set xee_out to text.replace(xee_out, "<", "&lt;")
        set xee_out to text.replace(xee_out, ">", "&gt;")
        set xee_out to text.replace(xee_out, "\"", "&quot;")
        set xee_out to text.replace(xee_out, "'", "&#39;")
        give back xee_out
    end
    to html_to_text_impl(h2t_value)
        set h2t_out to to_text_value_impl(h2t_value)
        set h2t_out to text.replace(h2t_out, "<br />", " ")
        set h2t_out to text.replace(h2t_out, "<br>", " ")
        set h2t_out to regex.replace(h2t_out, "<[^>]*>", " ")
        set h2t_out to text.replace(h2t_out, "&lt;", "<")
        set h2t_out to text.replace(h2t_out, "&gt;", ">")
        set h2t_out to text.replace(h2t_out, "&quot;", "\"")
        set h2t_out to text.replace(h2t_out, "&#39;", "'")
        set h2t_out to text.replace(h2t_out, "&nbsp;", " ")
        set h2t_out to text.replace(h2t_out, "&amp;", "&")
        set h2t_out to regex.replace(h2t_out, "[ \t\r\n]+", " ")
        give back trim(h2t_out)
    end
    to truncate_text_impl(tru_value, tru_limit)
        set tru_text to to_text_value_impl(tru_value)
        set tru_limit to number_value_impl(tru_limit, 0)
        if tru_limit <= 0 then
            give back tru_text
        end
        if length(tru_text) <= tru_limit then
            give back tru_text
        end
        give back slice_safe_impl(tru_text, 0, tru_limit) + "..."
    end
    to days_in_month_impl(dim_year, dim_month)
        if dim_month is 2 then
            if dim_year % 4 is 0 and (dim_year % 100 is not 0 or dim_year % 400 is 0) then
                give back 29
            end
            give back 28
        end
        if dim_month is 4 or dim_month is 6 or dim_month is 9 or dim_month is 11 then
            give back 30
        end
        give back 31
    end
    to date_iso_impl(dti_value)
        set dti_text to trim(to_text_value_impl(dti_value))
        if length(dti_text) < 10 then
            give back ""
        end
        set dti_candidate to slice_safe_impl(dti_text, 0, 10)
        if regex.is_match(dti_candidate, "^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$") is no then
            give back ""
        end
        set dti_year to to_number(slice_safe_impl(dti_candidate, 0, 4))
        set dti_month to to_number(slice_safe_impl(dti_candidate, 5, 2))
        set dti_day to to_number(slice_safe_impl(dti_candidate, 8, 2))
        if dti_year < 1 or dti_month < 1 or dti_month > 12 then
            give back ""
        end
        if dti_day < 1 or dti_day > days_in_month_impl(dti_year, dti_month) then
            give back ""
        end
        give back dti_candidate
    end
    to date_rfc822_impl(drf_value)
        set drf_iso to date_iso_impl(drf_value)
        if drf_iso is "" then
            give back ""
        end
        try
            set drf_parsed to time.parse(drf_iso, "%Y-%m-%d")
            give back time.format(drf_parsed, "%a, %d %b %Y %H:%M:%S +0000")
        catch drf_error
            give back ""
        end
    end
    to url_absolute_impl(uab_base, uab_path)
        set uab_target to trim(to_text_value_impl(uab_path))
        if starts_with(uab_target, "http://") is yes or starts_with(uab_target, "https://") is yes then
            give back uab_target
        end
        set uab_root to trim(to_text_value_impl(uab_base))
        while ends_with(uab_root, "/") and uab_root is not "/" and uab_root is not ""
            set uab_root to slice_safe_impl(uab_root, 0, length(uab_root) - 1)
        end
        if uab_root is "/" then
            set uab_root to ""
        end
        if uab_root is "" then
            if uab_target is "" then
                give back "/"
            end
            if starts_with(uab_target, "/") is no then
                give back "/" + uab_target
            end
            give back uab_target
        end
        if uab_target is "" then
            give back uab_root + "/"
        end
        if starts_with(uab_target, "/") is yes then
            give back uab_root + uab_target
        end
        give back uab_root + "/" + uab_target
    end
    to options_base_url_impl(obr_options)
        set obr_direct to option_get_impl(obr_options, "base_url", nothing)
        if obr_direct is not nothing then
            give back trim(to_text_value_impl(obr_direct))
        end
        set obr_site to normalize_context_impl(option_get_impl(obr_options, "site", nothing))
        set obr_found to map_get_impl(obr_site, "base_url")
        if obr_found.found is yes and to_text_value_impl(obr_found.value) is not "" then
            give back trim(to_text_value_impl(obr_found.value))
        end
        set obr_url to map_get_impl(obr_site, "url")
        if obr_url.found is yes and to_text_value_impl(obr_url.value) is not "" then
            give back trim(to_text_value_impl(obr_url.value))
        end
        give back ""
    end
    to compare_text_impl(ct_left, ct_right)
        set ct_a to lowercase(to_text_value_impl(ct_left))
        set ct_b to lowercase(to_text_value_impl(ct_right))
        if ct_a is ct_b then
            give back 0
        end
        set ct_pair to sort([ct_a, ct_b])
        if ct_pair[0] is ct_a then
            give back -1
        end
        give back 1
    end
    to page_sort_compare_impl(psc_left, psc_right)
        set psc_left_date to date_iso_impl(page_field_get_impl(psc_left, "date").value)
        set psc_right_date to date_iso_impl(page_field_get_impl(psc_right, "date").value)
        if psc_left_date is not psc_right_date then
            if psc_left_date is "" then
                give back 1
            end
            if psc_right_date is "" then
                give back -1
            end
            if compare_text_impl(psc_left_date, psc_right_date) > 0 then
                give back -1
            end
            give back 1
        end
        set psc_left_slug to to_text_value_impl(page_field_get_impl(psc_left, "slug").value)
        set psc_right_slug to to_text_value_impl(page_field_get_impl(psc_right, "slug").value)
        give back compare_text_impl(psc_left_slug, psc_right_slug)
    end
    to sort_pages_recent_impl(spr_pages)
        set spr_out to []
        if is_list(spr_pages) is no then
            give back spr_out
        end
        for each spr_page in spr_pages
            set spr_pos to length(spr_out)
            while spr_pos > 0
                if page_sort_compare_impl(spr_page, spr_out[spr_pos - 1]) >= 0 then
                    break
                end
                set spr_pos to spr_pos - 1
            end
            set spr_head to list_slice_impl(spr_out, 0, spr_pos)
            set spr_tail to list_slice_impl(spr_out, spr_pos, length(spr_out) - spr_pos)
            set spr_out to spr_head
            set spr_out to push(spr_out, spr_page)
            for each spr_item in spr_tail
                set spr_out to push(spr_out, spr_item)
            end
        end
        give back spr_out
    end
    to append_unique_impl(apu_items, apu_value)
        set apu_out to []
        if is_list(apu_items) is no then
            give back [apu_value]
        end
        set apu_found to no
        for each apu_item in apu_items
            if apu_item is apu_value then
                set apu_found to yes
            end
            set apu_out to push(apu_out, apu_item)
        end
        if apu_found is no then
            set apu_out to push(apu_out, apu_value)
        end
        give back apu_out
    end
    // ---- Taxonomy helpers ------------------------------------------------
    to taxonomy_names_impl(txn_options)
        set txn_value to option_get_impl(txn_options, "taxonomies", nothing)
        if txn_value is nothing then
            set txn_value to option_get_impl(txn_options, "taxonomy", nothing)
        end
        if txn_value is nothing then
            set txn_value to option_get_impl(txn_options, "taxonomy_fields", nothing)
        end
        if txn_value is nothing then
            set txn_value to DEFAULT_TAXONOMY_FIELDS
        end
        if txn_value is yes then
            set txn_value to DEFAULT_TAXONOMY_FIELDS
        end
        if txn_value is no then
            give back []
        end
        set txn_out to []
        if is_list(txn_value) then
            for each txn_item in txn_value
                set txn_name to trim(to_text_value_impl(txn_item))
                if txn_name is not "" then
                    set txn_out to append_unique_impl(txn_out, txn_name)
                end
            end
            give back txn_out
        end
        set txn_text to trim(to_text_value_impl(txn_value))
        if txn_text is "" or txn_text is "yes" or txn_text is "true" then
            give back DEFAULT_TAXONOMY_FIELDS
        end
        if txn_text is "no" or txn_text is "false" then
            give back []
        end
        for each txn_part in text.split(txn_text, ",")
            set txn_name to trim(txn_part)
            if txn_name is not "" then
                set txn_out to append_unique_impl(txn_out, txn_name)
            end
        end
        give back txn_out
    end
    to taxonomy_values_impl(txv_page, txv_name)
        set txv_found to page_field_get_impl(txv_page, txv_name)
        if txv_found.found is no then
            give back []
        end
        set txv_value to txv_found.value
        if txv_value is nothing then
            give back []
        end
        set txv_out to []
        if is_list(txv_value) then
            for each txv_item in txv_value
                set txv_text to trim(to_text_value_impl(txv_item))
                if txv_text is not "" then
                    set txv_out to push(txv_out, txv_text)
                end
            end
            give back txv_out
        end
        set txv_text to trim(to_text_value_impl(txv_value))
        if txv_text is "" then
            give back txv_out
        end
        for each txv_part in text.split(txv_text, ",")
            set txv_item_text to trim(txv_part)
            if txv_item_text is not "" then
                set txv_out to push(txv_out, txv_item_text)
            end
        end
        give back txv_out
    end
    to page_field_get_impl(pfg_page, pfg_name)
        if is_map_impl(pfg_page) is yes then
            give back map_get_impl(pfg_page, pfg_name)
        end
        give back field_get_impl(pfg_page, pfg_name)
    end
    to taxonomy_page_key_impl(tpk_page)
        set tpk_source to page_field_get_impl(tpk_page, "source")
        if tpk_source.found is yes and to_text_value_impl(tpk_source.value) is not "" then
            give back "source:" + to_text_value_impl(tpk_source.value)
        end
        set tpk_output to page_field_get_impl(tpk_page, "output")
        if tpk_output.found is yes and to_text_value_impl(tpk_output.value) is not "" then
            give back "output:" + to_text_value_impl(tpk_output.value)
        end
        set tpk_url to page_field_get_impl(tpk_page, "url")
        if tpk_url.found is yes and to_text_value_impl(tpk_url.value) is not "" then
            give back "url:" + to_text_value_impl(tpk_url.value)
        end
        give back "title:" + to_text_value_impl(page_field_get_impl(tpk_page, "title").value)
    end
    to taxonomy_has_page_impl(thp_pages, thp_page)
        set thp_key to taxonomy_page_key_impl(thp_page)
        for each thp_item in thp_pages
            if taxonomy_page_key_impl(thp_item) is thp_key then
                give back yes
            end
        end
        give back no
    end
    to taxonomy_add_page_impl(tap_terms, tap_name, tap_label, tap_slug, tap_page)
        set tap_out to []
        if is_list(tap_terms) is no then
            set tap_terms to []
        end
        set tap_found to no
        for each tap_term in tap_terms
            if tap_term.taxonomy is tap_name and tap_term.slug is tap_slug then
                if tap_found is no then
                    if taxonomy_has_page_impl(tap_term.pages, tap_page) is no then
                        set tap_term.pages to push(tap_term.pages, tap_page)
                    end
                    set tap_out to push(tap_out, tap_term)
                    set tap_found to yes
                end
            else
                set tap_out to push(tap_out, tap_term)
            end
        end
        if tap_found is no then
            set tap_out to push(tap_out, {taxonomy: tap_name, label: tap_label, slug: tap_slug, pages: [tap_page]})
        end
        give back tap_out
    end
    to collect_taxonomies_impl(tcl_pages, tcl_options)
        set tcl_names to taxonomy_names_impl(tcl_options)
        set tcl_terms to []
        for each tcl_name in tcl_names
            set tcl_name_text to to_text_value_impl(tcl_name)
            for each tcl_page in tcl_pages
                set tcl_values to taxonomy_values_impl(tcl_page, tcl_name_text)
                for each tcl_value in tcl_values
                    set tcl_label to trim(to_text_value_impl(tcl_value))
                    if tcl_label is not "" then
                        set tcl_terms to taxonomy_add_page_impl(tcl_terms, tcl_name_text, tcl_label, slugify_impl(tcl_label), tcl_page)
                    end
                end
            end
        end
        set tcl_sorted to []
        for each tcl_term in tcl_terms
            set tcl_term.pages to sort_pages_recent_impl(tcl_term.pages)
            set tcl_sorted to push(tcl_sorted, tcl_term)
        end
        set tcl_wrapped to []
        for each tcl_term in tcl_sorted
            set tcl_wrapped to push(tcl_wrapped, {sort_key: tcl_term.taxonomy + "|" + lowercase(tcl_term.label) + "|" + tcl_term.slug, term: tcl_term})
        end
        set tcl_wrapped to sort(tcl_wrapped, "sort_key")
        set tcl_out to []
        for each tcl_item in tcl_wrapped
            set tcl_out to push(tcl_out, tcl_item.term)
        end
        give back tcl_out
    end
    to path_parent_exists_impl(ppo_path)
        set ppo_parent to path.parent(ppo_path)
        if ppo_parent is nothing then
            give back yes
        end
        give back files.exists(ppo_parent)
    end
    to taxonomy_output_path_impl(tno_name, tno_slug, tno_options, tno_is_index)
        set tno_dir to trim(to_text_value_impl(option_get_impl(tno_options, "taxonomy_dir", "")))
        set tno_base to trim(to_text_value_impl(option_get_impl(tno_options, "output_dir", "")))
        set tno_file to tno_name + "-index.html"
        if tno_is_index is no then
            set tno_file to tno_name + "-" + tno_slug + ".html"
        end
        set tno_flat to option_get_impl(tno_options, "taxonomy_flat", no)
        if tno_dir is not "" then
            if tno_is_index is yes then
                give back to_text(path.join(tno_dir, path.join(tno_name, "index.html")))
            end
            give back to_text(path.join(tno_dir, path.join(tno_name, tno_slug + ".html")))
        end
        if truthy_impl(tno_flat) is yes then
            give back to_text(path.join("", tno_file))
        end
        set tno_nested to tno_name + "/" + tno_file
        if tno_is_index is yes then
            set tno_nested to tno_name + "/index.html"
        else
            set tno_nested to tno_name + "/" + tno_slug + ".html"
        end
        set tno_check to tno_nested
        if tno_base is not "" then
            set tno_check to to_text(path.join(tno_base, tno_nested))
        end
        if path_parent_exists_impl(tno_check) is no then
            set tno_fallback to option_get_impl(tno_options, "taxonomy_fallback", yes)
            if truthy_impl(tno_fallback) is yes then
                give back to_text(path.join("", tno_file))
            end
        end
        give back tno_nested
    end
    to taxonomy_url_for_output_impl(tuo_output)
        set tuo_text to text.replace(to_text_value_impl(tuo_output), "\\", "/")
        if starts_with(tuo_text, "/") is yes then
            give back tuo_text
        end
        give back "/" + tuo_text
    end
    to template_include_names_impl(tin_source, tin_partials, tin_seen)
        set tin_out to []
        set tin_seen to tin_seen
        set tin_pending to [to_text_value_impl(tin_source)]
        set tin_pending_index to 0
        while tin_pending_index < length(tin_pending)
            set tin_current to tin_pending[tin_pending_index]
            set tin_pending_index to tin_pending_index + 1
            set tin_tokens to template_tokenize_impl(tin_current)
            for each tin_token in tin_tokens
                if tin_token.kind is "tag" then
                    set tin_name to first_word_impl(tin_token.value)
                    if tin_name is "include" then
                        set tin_expr to trim(slice_safe_impl(tin_token.value, 7, length(tin_token.value) - 7))
                        set tin_parts to split_top_level_impl(tin_expr, "|")
                        set tin_tokens2 to expr_tokenize_impl(trim(tin_parts[0]))
                        set tin_resolved to []
                        if length(tin_tokens2) is 1 then
                            if tin_tokens2[0].kind is "text" then
                                set tin_resolved to [tin_tokens2[0].value]
                            else if tin_tokens2[0].kind is "ident" and tin_tokens2[0].value is "none" then
                                set tin_resolved to []
                            end
                        end
                        if length(tin_resolved) is 0 then
                            for each tin_partial_key in map_keys_impl(tin_partials)
                                set tin_resolved to append_unique_impl(tin_resolved, to_text_value_impl(tin_partial_key))
                            end
                        end
                        for each tin_include in tin_resolved
                            set tin_include_name to to_text_value_impl(tin_include)
                            if contains(tin_seen, tin_include_name) is no then
                                set tin_out to append_unique_impl(tin_out, tin_include_name)
                                set tin_seen to push(tin_seen, tin_include_name)
                                set tin_child to map_get_impl(tin_partials, tin_include_name)
                                if tin_child.found is yes then
                                    set tin_pending to push(tin_pending, to_text_value_impl(tin_child.value))
                                end
                            end
                        end
                    end
                end
            end
        end
        give back tin_out
    end
    to page_dependencies_impl(pdp_source, pdp_layout_path, pdp_layout_source, pdp_partials, pdp_partial_files)
        set pdp_deps to [pdp_source]
        set pdp_layout_text to to_text_value_impl(pdp_layout_path)
        if pdp_layout_text is not "" and pdp_layout_text is not "none" then
            set pdp_deps to append_unique_impl(pdp_deps, pdp_layout_text)
        end
        set pdp_includes to template_include_names_impl(pdp_layout_source, pdp_partials, [])
        for each pdp_include in pdp_includes
            set pdp_file to map_get_impl(pdp_partial_files, pdp_include)
            if pdp_file.found is yes then
                set pdp_deps to append_unique_impl(pdp_deps, to_text_value_impl(pdp_file.value))
            else
                set pdp_deps to append_unique_impl(pdp_deps, "partial:" + pdp_include)
            end
        end
        set pdp_deps to append_unique_impl(pdp_deps, "@site")
        set pdp_deps to append_unique_impl(pdp_deps, "@config")
        give back pdp_deps
    end
    to taxonomy_layout_source_impl(tls_options)
        set tls_inline to option_get_impl(tls_options, "taxonomy_layout_source", nothing)
        if tls_inline is not nothing then
            give back {ok: yes, source: to_text_value_impl(tls_inline), message: ""}
        end
        set tls_path to to_text_value_impl(option_get_impl(tls_options, "taxonomy_layout", ""))
        if tls_path is "" or tls_path is "none" then
            give back {ok: yes, source: "", message: ""}
        end
        if files.exists(tls_path) is no then
            give back {ok: no, source: "", message: "Taxonomy layout not found: " + tls_path}
        end
        try
            give back {ok: yes, source: files.read(tls_path), message: ""}
        catch tls_error
            give back {ok: no, source: "", message: "Cannot read taxonomy layout: " + to_text(tls_error)}
        end
    end
    to render_taxonomy_builtin_index_impl(tbi_name, tbi_terms, tbi_options)
        set tbi_lines to []
        set tbi_lines to push(tbi_lines, "<!doctype html>")
        set tbi_lines to push(tbi_lines, "<html><head><meta charset=\"utf-8\"><title>" + escape_html_impl(derive_title_impl(tbi_name)) + "</title></head><body>")
        set tbi_lines to push(tbi_lines, "<h1>" + escape_html_impl(derive_title_impl(tbi_name)) + "</h1>")
        set tbi_lines to push(tbi_lines, "<ul>")
        for each tbi_term in tbi_terms
            set tbi_url to taxonomy_url_for_output_impl(taxonomy_output_path_impl(tbi_name, tbi_term.slug, tbi_options, no))
            set tbi_lines to push(tbi_lines, "<li><a href=\"" + escape_attr_impl(tbi_url) + "\">" + escape_html_impl(tbi_term.label) + "</a> (" + to_text(length(tbi_term.pages)) + ")</li>")
        end
        set tbi_lines to push(tbi_lines, "</ul>")
        set tbi_lines to push(tbi_lines, "</body></html>")
        give back join(tbi_lines, "\n")
    end
    to render_taxonomy_builtin_term_impl(tbt_name, tbt_term)
        set tbt_lines to []
        set tbt_lines to push(tbt_lines, "<!doctype html>")
        set tbt_lines to push(tbt_lines, "<html><head><meta charset=\"utf-8\"><title>" + escape_html_impl(derive_title_impl(tbt_name) + ": " + tbt_term.label) + "</title></head><body>")
        set tbt_lines to push(tbt_lines, "<h1>" + escape_html_impl(derive_title_impl(tbt_name) + ": " + tbt_term.label) + "</h1>")
        set tbt_lines to push(tbt_lines, "<ul>")
        for each tbt_page in tbt_term.pages
            set tbt_url to to_text_value_impl(map_get_impl(tbt_page, "url").value)
            set tbt_title to to_text_value_impl(map_get_impl(tbt_page, "title").value)
            set tbt_date to date_iso_impl(map_get_impl(tbt_page, "date").value)
            set tbt_extra to ""
            if tbt_date is not "" then
                set tbt_extra to " <time>" + escape_html_impl(tbt_date) + "</time>"
            end
            set tbt_lines to push(tbt_lines, "<li><a href=\"" + escape_attr_impl(tbt_url) + "\">" + escape_html_impl(tbt_title) + "</a>" + tbt_extra + "</li>")
        end
        set tbt_lines to push(tbt_lines, "</ul>")
        set tbt_lines to push(tbt_lines, "</body></html>")
        give back join(tbt_lines, "\n")
    end
    to taxonomy_render_page_impl(trp_options, trp_name, trp_term, trp_slug, trp_output, trp_url, trp_pages, trp_terms, trp_builtin, trp_site, trp_is_index)
        set trp_layout to taxonomy_layout_source_impl(trp_options)
        if trp_layout.ok is no then
            give back {ok: no, output: "", message: trp_layout.message}
        end
        if trp_layout.source is "" then
            give back {ok: yes, output: trp_builtin, message: ""}
        end
        set trp_page to map_new_impl(nothing)
        set trp_page to map_put_impl(trp_page, "title", trp_term)
        set trp_page to map_put_impl(trp_page, "slug", trp_slug)
        set trp_page to map_put_impl(trp_page, "taxonomy", trp_name)
        set trp_page to map_put_impl(trp_page, "term", trp_term)
        set trp_page to map_put_impl(trp_page, "output", trp_output)
        set trp_page to map_put_impl(trp_page, "url", trp_url)
        set trp_page to map_put_impl(trp_page, "content", trp_builtin)
        set trp_page to map_put_impl(trp_page, "pages", trp_pages)
        set trp_context to map_new_impl(nothing)
        set trp_context to map_put_impl(trp_context, "site", trp_site)
        set trp_context to map_put_impl(trp_context, "page", trp_page)
        set trp_context to map_put_impl(trp_context, "content", trp_builtin)
        set trp_context to map_put_impl(trp_context, "pages", trp_pages)
        set trp_context to map_put_impl(trp_context, "terms", trp_terms)
        set trp_context to map_put_impl(trp_context, "taxonomy", trp_name)
        set trp_context to map_put_impl(trp_context, "term", trp_term)
        set trp_context to map_put_impl(trp_context, "slug", trp_slug)
        set trp_context to map_put_impl(trp_context, "output", trp_output)
        set trp_context to map_put_impl(trp_context, "url", trp_url)
        set trp_context to map_put_impl(trp_context, "is_index", trp_is_index)
        give back render_template_impl(trp_layout.source, trp_context, normalize_partials_impl(option_get_impl(trp_options, "partials", nothing)))
    end
    to build_taxonomy_pages_impl(btp_pages, btp_options)
        if is_list(btp_pages) is no then
            set btp_pages to []
        end
        set btp_names to taxonomy_names_impl(btp_options)
        set btp_terms to collect_taxonomies_impl(btp_pages, btp_options)
        set btp_site to normalize_context_impl(option_get_impl(btp_options, "site", nothing))
        set btp_out_pages to []
        set btp_outputs to []
        set btp_errors to []
        for each btp_name in btp_names
            set btp_name_text to to_text_value_impl(btp_name)
            set btp_name_terms to []
            for each btp_term in btp_terms
                if btp_term.taxonomy is btp_name_text then
                    set btp_name_terms to push(btp_name_terms, btp_term)
                end
            end
            set btp_index_out to taxonomy_output_path_impl(btp_name_text, "", btp_options, yes)
            set btp_index_url to taxonomy_url_for_output_impl(btp_index_out)
            set btp_index_terms to []
            for each btp_term in btp_name_terms
                set btp_term_out to taxonomy_output_path_impl(btp_name_text, btp_term.slug, btp_options, no)
                set btp_index_terms to push(btp_index_terms, {label: btp_term.label, slug: btp_term.slug, taxonomy: btp_name_text, url: taxonomy_url_for_output_impl(btp_term_out), output: btp_term_out, count: length(btp_term.pages), pages: btp_term.pages})
            end
            set btp_index_builtin to render_taxonomy_builtin_index_impl(btp_name_text, btp_name_terms, btp_options)
            set btp_index_rendered to taxonomy_render_page_impl(btp_options, btp_name_text, "", btp_name_text, btp_index_out, btp_index_url, btp_index_terms, btp_index_terms, btp_index_builtin, btp_site, yes)
            if btp_index_rendered.ok is no then
                set btp_errors to push(btp_errors, btp_index_rendered.message)
            else
                set btp_index_page to map_new_impl(nothing)
                set btp_index_page to map_put_impl(btp_index_page, "title", derive_title_impl(btp_name_text))
                set btp_index_page to map_put_impl(btp_index_page, "slug", btp_name_text)
                set btp_index_page to map_put_impl(btp_index_page, "taxonomy", btp_name_text)
                set btp_index_page to map_put_impl(btp_index_page, "term", "")
                set btp_index_page to map_put_impl(btp_index_page, "output", btp_index_out)
                set btp_index_page to map_put_impl(btp_index_page, "url", btp_index_url)
                set btp_index_page to map_put_impl(btp_index_page, "content", btp_index_rendered.output)
                set btp_index_page to map_put_impl(btp_index_page, "pages", btp_index_terms)
                set btp_out_pages to push(btp_out_pages, btp_index_page)
                set btp_outputs to push(btp_outputs, btp_index_out)
            end
            for each btp_term in btp_name_terms
                set btp_term_out to taxonomy_output_path_impl(btp_name_text, btp_term.slug, btp_options, no)
                set btp_term_url to taxonomy_url_for_output_impl(btp_term_out)
                set btp_term_builtin to render_taxonomy_builtin_term_impl(btp_name_text, btp_term)
                set btp_term_rendered to taxonomy_render_page_impl(btp_options, btp_name_text, btp_term.label, btp_term.slug, btp_term_out, btp_term_url, btp_term.pages, btp_name_terms, btp_term_builtin, btp_site, no)
                if btp_term_rendered.ok is no then
                    set btp_errors to push(btp_errors, btp_term_rendered.message)
                else
                    set btp_term_page to map_new_impl(nothing)
                    set btp_term_page to map_put_impl(btp_term_page, "title", derive_title_impl(btp_name_text) + ": " + btp_term.label)
                    set btp_term_page to map_put_impl(btp_term_page, "slug", btp_term.slug)
                    set btp_term_page to map_put_impl(btp_term_page, "taxonomy", btp_name_text)
                    set btp_term_page to map_put_impl(btp_term_page, "term", btp_term.label)
                    set btp_term_page to map_put_impl(btp_term_page, "output", btp_term_out)
                    set btp_term_page to map_put_impl(btp_term_page, "url", btp_term_url)
                    set btp_term_page to map_put_impl(btp_term_page, "content", btp_term_rendered.output)
                    set btp_term_page to map_put_impl(btp_term_page, "pages", btp_term.pages)
                    set btp_out_pages to push(btp_out_pages, btp_term_page)
                    set btp_outputs to push(btp_outputs, btp_term_out)
                end
            end
        end
        give back {ok: length(btp_errors) is 0, terms: btp_terms, pages: btp_out_pages, outputs: btp_outputs, errors: btp_errors}
    end
    to number_value_impl(nv_value, nv_default)
        if nv_value is nothing then
            give back nv_default
        end
        set nv_type to type_of(nv_value)
        if nv_type is "number" then
            give back nv_value
        end
        if nv_type is "text" then
            set nv_text to trim(nv_value)
            if nv_text is "" then
                give back nv_default
            end
            try
                give back to_number(nv_text)
            catch nv_error
                give back nv_default
            end
        end
        give back nv_default
    end
    // ---- Feed and sitemap rendering --------------------------------------
    to feed_page_summary_impl(fps_page)
        set fps_found to page_field_get_impl(fps_page, "summary")
        if fps_found.found is no then
            set fps_found to page_field_get_impl(fps_page, "description")
        end
        if fps_found.found is no then
            set fps_found to page_field_get_impl(fps_page, "excerpt")
        end
        if fps_found.found is yes and to_text_value_impl(fps_found.value) is not "" then
            give back truncate_text_impl(trim(to_text_value_impl(fps_found.value)), 400)
        end
        give back truncate_text_impl(html_to_text_impl(page_field_get_impl(fps_page, "content").value), 280)
    end
    to render_feed_impl(rfx_pages, rfx_options)
        if is_list(rfx_pages) is no then
            set rfx_pages to []
        end
        set rfx_base to options_base_url_impl(rfx_options)
        if rfx_base is "" then
            give back {ok: no, output: "", count: 0, message: "Feed requires an absolute base URL; set base_url or site.url."}
        end
        set rfx_site to normalize_context_impl(option_get_impl(rfx_options, "site", nothing))
        set rfx_title to trim(to_text_value_impl(option_get_impl(rfx_options, "feed_title", "")))
        if rfx_title is "" then
            set rfx_title to trim(to_text_value_impl(map_get_impl(rfx_site, "title").value))
        end
        if rfx_title is "" then
            set rfx_title to trim(to_text_value_impl(map_get_impl(rfx_site, "name").value))
        end
        if rfx_title is "" then
            set rfx_title to "Site Feed"
        end
        set rfx_description to trim(to_text_value_impl(option_get_impl(rfx_options, "feed_description", "")))
        if rfx_description is "" then
            set rfx_description to trim(to_text_value_impl(map_get_impl(rfx_site, "description").value))
        end
        set rfx_language to trim(to_text_value_impl(option_get_impl(rfx_options, "feed_language", "")))
        if rfx_language is "" then
            set rfx_language to trim(to_text_value_impl(map_get_impl(rfx_site, "language").value))
        end
        if rfx_language is "" then
            set rfx_language to "en"
        end
        set rfx_limit to number_value_impl(option_get_impl(rfx_options, "feed_limit", 20), 20)
        set rfx_sorted to sort_pages_recent_impl(rfx_pages)
        set rfx_lines to []
        set rfx_lines to push(rfx_lines, "<?xml version=\"1.0\" encoding=\"UTF-8\"?>")
        set rfx_lines to push(rfx_lines, "<rss version=\"2.0\">")
        set rfx_lines to push(rfx_lines, "<channel>")
        set rfx_lines to push(rfx_lines, "<title>" + xml_escape_impl(rfx_title) + "</title>")
        set rfx_lines to push(rfx_lines, "<link>" + xml_escape_impl(url_absolute_impl(rfx_base, "/")) + "</link>")
        set rfx_lines to push(rfx_lines, "<description>" + xml_escape_impl(rfx_description) + "</description>")
        set rfx_lines to push(rfx_lines, "<language>" + xml_escape_impl(rfx_language) + "</language>")
        set rfx_lines to push(rfx_lines, "<generator>app-ssg</generator>")
        set rfx_count to 0
        set rfx_seen to []
        for each rfx_page in rfx_sorted
            set rfx_draft to page_field_get_impl(rfx_page, "draft")
            set rfx_is_draft to rfx_draft.found is yes and truthy_impl(rfx_draft.value) is yes
            if (rfx_limit <= 0 or rfx_count < rfx_limit) and rfx_is_draft is no then
                set rfx_url to trim(to_text_value_impl(page_field_get_impl(rfx_page, "url").value))
                set rfx_link to url_absolute_impl(rfx_base, rfx_url)
                if rfx_url is not "" and contains(rfx_seen, rfx_link) is no then
                    set rfx_seen to push(rfx_seen, rfx_link)
                    set rfx_page_title to to_text_value_impl(page_field_get_impl(rfx_page, "title").value)
                    set rfx_lines to push(rfx_lines, "<item>")
                    set rfx_lines to push(rfx_lines, "<title>" + xml_escape_impl(rfx_page_title) + "</title>")
                    set rfx_lines to push(rfx_lines, "<link>" + xml_escape_impl(rfx_link) + "</link>")
                    set rfx_lines to push(rfx_lines, "<guid isPermaLink=\"true\">" + xml_escape_impl(rfx_link) + "</guid>")
                    set rfx_pub to date_rfc822_impl(page_field_get_impl(rfx_page, "date").value)
                    if rfx_pub is not "" then
                        set rfx_lines to push(rfx_lines, "<pubDate>" + xml_escape_impl(rfx_pub) + "</pubDate>")
                    end
                    set rfx_lines to push(rfx_lines, "<description>" + xml_escape_impl(feed_page_summary_impl(rfx_page)) + "</description>")
                    set rfx_tags to taxonomy_values_impl(rfx_page, "tags")
                    for each rfx_tag in rfx_tags
                        set rfx_lines to push(rfx_lines, "<category>" + xml_escape_impl(rfx_tag) + "</category>")
                    end
                    set rfx_lines to push(rfx_lines, "</item>")
                    set rfx_count to rfx_count + 1
                end
            end
        end
        set rfx_lines to push(rfx_lines, "</channel>")
        set rfx_lines to push(rfx_lines, "</rss>")
        give back {ok: yes, output: join(rfx_lines, "\n") + "\n", count: rfx_count, message: ""}
    end
    to render_sitemap_impl(rsx_pages, rsx_options)
        if is_list(rsx_pages) is no then
            set rsx_pages to []
        end
        set rsx_base to options_base_url_impl(rsx_options)
        if rsx_base is "" then
            give back {ok: no, output: "", count: 0, message: "Sitemap requires an absolute base URL; set base_url or site.url."}
        end
        set rsx_all to []
        for each rsx_page in rsx_pages
            set rsx_draft to page_field_get_impl(rsx_page, "draft")
            if rsx_draft.found is no or truthy_impl(rsx_draft.value) is no then
                set rsx_all to push(rsx_all, rsx_page)
            end
        end
        set rsx_extra to option_get_impl(rsx_options, "extra_pages", [])
        if is_list(rsx_extra) then
            for each rsx_page in rsx_extra
                set rsx_extra_draft to page_field_get_impl(rsx_page, "draft")
                if rsx_extra_draft.found is no or truthy_impl(rsx_extra_draft.value) is no then
                    set rsx_all to push(rsx_all, rsx_page)
                end
            end
        end
        set rsx_wrapped to []
        set rsx_seen to []
        for each rsx_page in rsx_all
            set rsx_loc to url_absolute_impl(rsx_base, to_text_value_impl(page_field_get_impl(rsx_page, "url").value))
            if contains(rsx_seen, rsx_loc) is no then
                set rsx_seen to push(rsx_seen, rsx_loc)
                set rsx_wrapped to push(rsx_wrapped, {loc: rsx_loc, page: rsx_page})
            end
        end
        set rsx_wrapped to sort(rsx_wrapped, "loc")
        set rsx_lines to []
        set rsx_lines to push(rsx_lines, "<?xml version=\"1.0\" encoding=\"UTF-8\"?>")
        set rsx_lines to push(rsx_lines, "<urlset xmlns=\"http://www.sitemaps.org/schemas/sitemap/0.9\">")
        for each rsx_item in rsx_wrapped
            set rsx_lines to push(rsx_lines, "<url>")
            set rsx_lines to push(rsx_lines, "<loc>" + xml_escape_impl(rsx_item.loc) + "</loc>")
            set rsx_lastmod to date_iso_impl(page_field_get_impl(rsx_item.page, "date").value)
            if rsx_lastmod is not "" then
                set rsx_lines to push(rsx_lines, "<lastmod>" + xml_escape_impl(rsx_lastmod) + "</lastmod>")
            end
            set rsx_lines to push(rsx_lines, "</url>")
        end
        set rsx_lines to push(rsx_lines, "</urlset>")
        give back {ok: yes, output: join(rsx_lines, "\n") + "\n", count: length(rsx_wrapped), message: ""}
    end
    // ---- Incremental cache helpers ---------------------------------------
    to empty_cache_impl(ecx_value)
        give back {version: CACHE_VERSION, entries: [], artifacts: [], sources: []}
    end
    to cache_enabled_impl(cea_options)
        set cea_value to option_get_impl(cea_options, "cache", nothing)
        if cea_value is not nothing and truthy_impl(cea_value) is yes then
            give back yes
        end
        if option_get_impl(cea_options, "incremental", no) is yes then
            give back yes
        end
        if option_get_impl(cea_options, "incremental", no) is "yes" then
            give back yes
        end
        set cea_path to to_text_value_impl(option_get_impl(cea_options, "cache_path", ""))
        if cea_path is "" then
            set cea_path to to_text_value_impl(option_get_impl(cea_options, "cache_file", ""))
        end
        if cea_path is not "" then
            give back yes
        end
        if is_text(cea_value) and cea_value is not "no" and cea_value is not "false" and cea_value is not "" then
            give back yes
        end
        give back no
    end
    to cache_path_impl(cbp_options)
        set cbp_path to to_text_value_impl(option_get_impl(cbp_options, "cache_path", ""))
        if cbp_path is "" then
            set cbp_path to to_text_value_impl(option_get_impl(cbp_options, "cache_file", ""))
        end
        if cbp_path is "" then
            set cbp_cache to option_get_impl(cbp_options, "cache", nothing)
            if is_text(cbp_cache) and cbp_cache is not "yes" and cbp_cache is not "no" and cbp_cache is not "true" and cbp_cache is not "false" then
                set cbp_path to cbp_cache
            end
        end
        if cbp_path is "" then
            set cbp_output to to_text_value_impl(option_get_impl(cbp_options, "output_dir", DEFAULT_OUTPUT_DIR))
            set cbp_path to to_text(path.join(cbp_output, DEFAULT_CACHE_FILE))
        end
        give back cbp_path
    end
    to cache_entry_valid_impl(cev_entry)
        if is_record(cev_entry) is no then
            give back no
        end
        set cev_source to field_get_impl(cev_entry, "source")
        set cev_fingerprint to field_get_impl(cev_entry, "fingerprint")
        set cev_output_hash to field_get_impl(cev_entry, "output_hash")
        if cev_source.found is no or is_text(cev_source.value) is no or cev_source.value is "" then
            give back no
        end
        if cev_fingerprint.found is no or is_text(cev_fingerprint.value) is no then
            give back no
        end
        if cev_output_hash.found is no or is_text(cev_output_hash.value) is no then
            give back no
        end
        give back yes
    end
    to cache_normalize_entries_impl(cne_entries)
        set cne_out to []
        if is_list(cne_entries) is no then
            give back cne_out
        end
        for each cne_entry in cne_entries
            if cache_entry_valid_impl(cne_entry) is yes then
                set cne_out to cache_put_entry_impl(cne_out, cne_entry)
            end
        end
        give back cne_out
    end
    to cache_artifact_valid_impl(cav_entry)
        if is_record(cav_entry) is no then
            give back no
        end
        set cav_path to field_get_impl(cav_entry, "path")
        set cav_hash to field_get_impl(cav_entry, "hash")
        if cav_path.found is no or is_text(cav_path.value) is no or cav_path.value is "" then
            give back no
        end
        if cav_hash.found is no or is_text(cav_hash.value) is no then
            give back no
        end
        give back yes
    end
    to cache_normalize_artifacts_impl(cna_artifacts)
        set cna_out to []
        if is_list(cna_artifacts) is no then
            give back cna_out
        end
        for each cna_entry in cna_artifacts
            if cache_artifact_valid_impl(cna_entry) is yes then
                set cna_out to cache_artifact_put_impl(cna_out, to_text_value_impl(field_get_impl(cna_entry, "path").value), to_text_value_impl(field_get_impl(cna_entry, "hash").value))
            end
        end
        give back cna_out
    end
    to cache_snapshot_valid_impl(csv_entry)
        if is_record(csv_entry) is no then
            give back no
        end
        set csv_path to field_get_impl(csv_entry, "path")
        set csv_hash to field_get_impl(csv_entry, "hash")
        if csv_path.found is no or is_text(csv_path.value) is no or csv_path.value is "" then
            give back no
        end
        if csv_hash.found is no or is_text(csv_hash.value) is no then
            give back no
        end
        give back yes
    end
    to cache_normalize_sources_impl(cns_sources)
        set cns_out to []
        if is_list(cns_sources) is no then
            give back cns_out
        end
        for each cns_entry in cns_sources
            if cache_snapshot_valid_impl(cns_entry) is yes then
                set cns_out to snapshot_put_impl(cns_out, to_text_value_impl(field_get_impl(cns_entry, "path").value), to_text_value_impl(field_get_impl(cns_entry, "hash").value), to_text_value_impl(field_get_impl(cns_entry, "kind").value))
            end
        end
        give back cns_out
    end
    to cache_find_impl(caf_cache, caf_source)
        if caf_cache is nothing then
            give back nothing
        end
        if is_record(caf_cache) is no then
            give back nothing
        end
        set caf_field to field_get_impl(caf_cache, "entries")
        if caf_field.found is no or is_list(caf_field.value) is no then
            give back nothing
        end
        for each caf_entry in caf_field.value
            if is_record(caf_entry) is yes and field_get_impl(caf_entry, "source").value is caf_source then
                give back caf_entry
            end
        end
        give back nothing
    end
    to cache_put_entry_impl(cpe_entries, cpe_entry)
        set cpe_out to []
        if is_list(cpe_entries) is no then
            set cpe_entries to []
        end
        set cpe_found to no
        for each cpe_item in cpe_entries
            if cpe_item.source is cpe_entry.source then
                if cpe_found is no then
                    set cpe_out to push(cpe_out, cpe_entry)
                    set cpe_found to yes
                end
            else
                set cpe_out to push(cpe_out, cpe_item)
            end
        end
        if cpe_found is no then
            set cpe_out to push(cpe_out, cpe_entry)
        end
        give back cpe_out
    end
    to cache_remove_entry_impl(cre_entries, cre_source)
        set cre_out to []
        if is_list(cre_entries) is no then
            give back cre_out
        end
        for each cre_item in cre_entries
            if cre_item.source is not cre_source then
                set cre_out to push(cre_out, cre_item)
            end
        end
        give back cre_out
    end
    to cache_artifact_find_impl(caa_artifacts, caa_path)
        if is_list(caa_artifacts) is no then
            give back nothing
        end
        for each caa_entry in caa_artifacts
            if is_record(caa_entry) is yes and field_get_impl(caa_entry, "path").value is caa_path then
                give back caa_entry
            end
        end
        give back nothing
    end
    to cache_artifact_put_impl(cap_artifacts, cap_path, cap_hash)
        set cap_out to []
        if is_list(cap_artifacts) is no then
            set cap_artifacts to []
        end
        set cap_found to no
        for each cap_entry in cap_artifacts
            if cap_entry.path is cap_path then
                if cap_found is no then
                    set cap_out to push(cap_out, {path: cap_path, hash: cap_hash})
                    set cap_found to yes
                end
            else
                set cap_out to push(cap_out, cap_entry)
            end
        end
        if cap_found is no then
            set cap_out to push(cap_out, {path: cap_path, hash: cap_hash})
        end
        give back cap_out
    end
    to cache_load_impl(clp_path)
        set clp_empty to empty_cache_impl(nothing)
        if files.exists(clp_path) is no then
            give back {ok: yes, cache: clp_empty, message: "", status: "missing"}
        end
        try
            set clp_source to files.read(clp_path)
        catch clp_error
            give back {ok: yes, cache: clp_empty, message: "Cannot read cache: " + to_text(clp_error), status: "invalid"}
        end
        if trim(clp_source) is "" then
            give back {ok: yes, cache: clp_empty, message: "", status: "empty"}
        end
        try
            set clp_parsed to json.parse(clp_source)
        catch clp_error
            give back {ok: yes, cache: clp_empty, message: "Ignoring invalid cache: " + to_text(clp_error), status: "invalid"}
        end
        if is_record(clp_parsed) is no then
            give back {ok: yes, cache: clp_empty, message: "Ignoring cache with unexpected shape.", status: "invalid"}
        end
        set clp_version to field_get_impl(clp_parsed, "version")
        if clp_version.found is no or clp_version.value is not CACHE_VERSION then
            give back {ok: yes, cache: clp_empty, message: "Ignoring cache from another version.", status: "version"}
        end
        set clp_checksum to field_get_impl(clp_parsed, "checksum")
        if clp_checksum.found is yes then
            if is_text(clp_checksum.value) is no then
                give back {ok: yes, cache: clp_empty, message: "Ignoring cache with a malformed checksum.", status: "checksum"}
            end
            if clp_checksum.value is not cache_checksum_impl(clp_parsed) then
                give back {ok: yes, cache: clp_empty, message: "Ignoring cache with a mismatched checksum.", status: "checksum"}
            end
        end
        set clp_entries to field_get_impl(clp_parsed, "entries")
        set clp_artifacts to field_get_impl(clp_parsed, "artifacts")
        set clp_sources to field_get_impl(clp_parsed, "sources")
        set clp_cache to {version: CACHE_VERSION, entries: [], artifacts: [], sources: []}
        set clp_raw_entries to []
        set clp_raw_artifacts to []
        set clp_raw_sources to []
        if clp_entries.found is yes and is_list(clp_entries.value) then
            set clp_raw_entries to clp_entries.value
        end
        if clp_artifacts.found is yes and is_list(clp_artifacts.value) then
            set clp_raw_artifacts to clp_artifacts.value
        end
        if clp_sources.found is yes and is_list(clp_sources.value) then
            set clp_raw_sources to clp_sources.value
        end
        set clp_cache.entries to cache_normalize_entries_impl(clp_raw_entries)
        set clp_cache.artifacts to cache_normalize_artifacts_impl(clp_raw_artifacts)
        set clp_cache.sources to cache_normalize_sources_impl(clp_raw_sources)
        set clp_raw_count to length(clp_raw_entries) + length(clp_raw_artifacts) + length(clp_raw_sources)
        set clp_kept_count to length(clp_cache.entries) + length(clp_cache.artifacts) + length(clp_cache.sources)
        if clp_raw_count > clp_kept_count then
            give back {ok: yes, cache: clp_cache, message: "Ignored " + to_text(clp_raw_count - clp_kept_count) + " invalid cache record(s).", status: "ok"}
        end
        give back {ok: yes, cache: clp_cache, message: "", status: "ok"}
    end
    to cache_save_impl(cas_path, cas_cache)
        set cas_body to json.stringify(cas_cache)
        set cas_written to write_file_atomic_impl(cas_path, cas_body)
        if cas_written.ok is no then
            give back {ok: no, message: "Cannot write cache " + cas_path + ": " + cas_written.message}
        end
        give back {ok: yes, message: ""}
    end
    // ---- Cache integrity, backup and recovery ----------------------------
    to cache_field_list_impl(cfl_value, cfl_name)
        set cfl_field to field_get_impl(cfl_value, cfl_name)
        if cfl_field.found is yes and is_list(cfl_field.value) is yes then
            give back cfl_field.value
        end
        give back []
    end
    to cache_checksum_impl(ccs_cache)
        set ccs_payload to {entries: cache_field_list_impl(ccs_cache, "entries"), artifacts: cache_field_list_impl(ccs_cache, "artifacts"), sources: cache_field_list_impl(ccs_cache, "sources")}
        give back hash_sha256(canonical_value_impl(ccs_payload))
    end
    to cache_seal_impl(csl_cache)
        set csl_out to empty_cache_impl(nothing)
        set csl_out.version to CACHE_VERSION
        set csl_out.entries to cache_field_list_impl(csl_cache, "entries")
        set csl_out.artifacts to cache_field_list_impl(csl_cache, "artifacts")
        set csl_out.sources to cache_field_list_impl(csl_cache, "sources")
        set csl_out.checksum to cache_checksum_impl(csl_out)
        give back csl_out
    end
    to cache_validate_impl(cav_cache)
        if is_record(cav_cache) is no then
            give back {ok: no, status: "invalid", message: "Cache is not an object."}
        end
        set cav_version to field_get_impl(cav_cache, "version")
        if cav_version.found is no or cav_version.value is not CACHE_VERSION then
            give back {ok: no, status: "version", message: "Cache version mismatch."}
        end
        set cav_checksum to field_get_impl(cav_cache, "checksum")
        if cav_checksum.found is yes then
            if is_text(cav_checksum.value) is no then
                give back {ok: no, status: "checksum", message: "Cache checksum is malformed."}
            end
            if cav_checksum.value is not cache_checksum_impl(cav_cache) then
                give back {ok: no, status: "checksum", message: "Cache checksum does not match."}
            end
        end
        give back {ok: yes, status: "ok", message: ""}
    end
    to cache_backup_path_impl(cbp_value)
        give back to_text_value_impl(cbp_value) + CACHE_BACKUP_SUFFIX
    end
    to cache_load_with_recovery_impl(clr_path)
        set clr_primary to cache_load_impl(clr_path)
        set clr_backup_path to cache_backup_path_impl(clr_path)
        if clr_primary.status is "missing" or clr_primary.status is "ok" then
            give back {ok: yes, cache: clr_primary.cache, recovered: no, source: "primary", backup: clr_backup_path, quarantine: "", message: clr_primary.message, status: clr_primary.status}
        end
        // An empty file is a common symptom of an interrupted write, so try the
        // backup before falling back to the (empty) primary cache.

        set clr_backup to cache_load_impl(clr_backup_path)
        if clr_backup.status is "ok" then
            give back {ok: yes, cache: clr_backup.cache, recovered: yes, source: "backup", backup: clr_backup_path, quarantine: "", message: "Recovered cache from backup.", status: "recovered"}
        end
        give back {ok: yes, cache: clr_primary.cache, recovered: no, source: "primary", backup: clr_backup_path, quarantine: "", message: clr_primary.message, status: clr_primary.status}
    end
    to cache_health_impl(chh_path)
        set chh_primary to cache_load_impl(chh_path)
        set chh_backup_path to cache_backup_path_impl(chh_path)
        set chh_backup to cache_load_impl(chh_backup_path)
        set chh_recoverable to no
        if chh_primary.status is not "ok" and chh_primary.status is not "missing" and chh_backup.status is "ok" then
            set chh_recoverable to yes
        end
        set chh_primary_ok to no
        if chh_primary.status is "ok" then
            set chh_primary_ok to yes
        end
        give back {ok: yes, path: chh_path, status: chh_primary.status, primary_ok: chh_primary_ok, entries: length(chh_primary.cache.entries), artifacts: length(chh_primary.cache.artifacts), sources: length(chh_primary.cache.sources), message: chh_primary.message, backup_path: chh_backup_path, backup_exists: files.exists(chh_backup_path), backup_status: chh_backup.status, backup_entries: length(chh_backup.cache.entries), recoverable: chh_recoverable}
    end
    to cache_quarantine_impl(cqu_path)
        if trim(to_text_value_impl(cqu_path)) is "" then
            give back {ok: no, skipped: yes, path: "", status: "missing", message: "No cache path given."}
        end
        if files.exists(cqu_path) is no then
            give back {ok: yes, skipped: yes, path: "", status: "missing", message: "No cache to quarantine."}
        end
        set cqu_loaded to cache_load_impl(cqu_path)
        if cqu_loaded.status is "ok" then
            give back {ok: yes, skipped: yes, path: "", status: "ok", message: "Cache is valid; nothing to quarantine."}
        end
        try
            set cqu_source to files.read(cqu_path)
        catch cqu_error
            give back {ok: no, skipped: no, path: "", status: cqu_loaded.status, message: "Cannot read cache for quarantine: " + to_text(cqu_error)}
        end
        set cqu_target to cqu_path + ".corrupt"
        set cqu_written to write_file_atomic_impl(cqu_target, cqu_source)
        if cqu_written.ok is no then
            give back {ok: no, skipped: no, path: cqu_target, status: cqu_loaded.status, message: cqu_written.message}
        end
        give back {ok: yes, skipped: no, path: cqu_target, status: cqu_loaded.status, message: "Quarantined cache at " + cqu_target + "."}
    end
    to cache_repair_impl(crep_path)
        set crep_text to trim(to_text_value_impl(crep_path))
        if crep_text is "" then
            give back {ok: no, repaired: no, quarantined: "", path: "", source: "", entries: 0, message: "No cache path given."}
        end
        set crep_primary to cache_load_impl(crep_text)
        if crep_primary.status is "ok" then
            give back {ok: yes, repaired: no, quarantined: "", path: crep_text, source: "primary", entries: length(crep_primary.cache.entries), message: "Cache is healthy; nothing to repair."}
        end
        if crep_primary.status is "missing" then
            give back {ok: yes, repaired: no, quarantined: "", path: crep_text, source: "primary", entries: 0, message: "No cache to repair."}
        end
        set crep_recovered to cache_load_with_recovery_impl(crep_text)
        if crep_recovered.recovered is no then
            give back {ok: no, repaired: no, quarantined: "", path: crep_text, source: crep_recovered.source, entries: 0, message: "Cannot repair cache: " + crep_recovered.message}
        end
        set crep_quarantine to cache_quarantine_impl(crep_text)
        if crep_quarantine.ok is no then
            give back {ok: no, repaired: no, quarantined: "", path: crep_text, source: crep_recovered.source, entries: length(crep_recovered.cache.entries), message: crep_quarantine.message}
        end
        set crep_sealed to cache_seal_impl(crep_recovered.cache)
        set crep_saved to cache_save_impl(crep_text, crep_sealed)
        if crep_saved.ok is no then
            give back {ok: no, repaired: no, quarantined: crep_quarantine.path, path: crep_text, source: crep_recovered.source, entries: length(crep_recovered.cache.entries), message: crep_saved.message}
        end
        give back {ok: yes, repaired: yes, quarantined: crep_quarantine.path, path: crep_text, source: crep_recovered.source, entries: length(crep_recovered.cache.entries), message: "Repaired cache from " + crep_recovered.source + "."}
    end
    to cache_backup_impl(cbk_path)
        if trim(to_text_value_impl(cbk_path)) is "" then
            give back {ok: no, path: "", message: "No cache path given."}
        end
        if files.exists(cbk_path) is no then
            give back {ok: yes, path: cache_backup_path_impl(cbk_path), message: ""}
        end
        set cbk_existing to cache_load_impl(cbk_path)
        if cbk_existing.status is not "ok" then
            give back {ok: yes, path: cache_backup_path_impl(cbk_path), message: "Skipped backup of unreadable cache."}
        end
        try
            set cbk_source to files.read(cbk_path)
        catch cbk_error
            give back {ok: no, path: cache_backup_path_impl(cbk_path), message: "Cannot read cache for backup: " + to_text(cbk_error)}
        end
        set cbk_written to write_file_atomic_impl(cache_backup_path_impl(cbk_path), cbk_source)
        if cbk_written.ok is no then
            give back {ok: no, path: cache_backup_path_impl(cbk_path), message: cbk_written.message}
        end
        give back {ok: yes, path: cache_backup_path_impl(cbk_path), message: ""}
    end
    to cache_save_with_backup_impl(csb_path, csb_cache)
        set csb_backup to cache_backup_impl(csb_path)
        set csb_sealed to cache_seal_impl(csb_cache)
        set csb_saved to cache_save_impl(csb_path, csb_sealed)
        if csb_saved.ok is no then
            give back {ok: no, message: csb_saved.message, backup: csb_backup.path, backup_ok: csb_backup.ok, backup_message: csb_backup.message}
        end
        if csb_backup.ok is no then
            give back {ok: yes, message: csb_backup.message, backup: csb_backup.path, backup_ok: no, backup_message: csb_backup.message}
        end
        give back {ok: yes, message: "", backup: csb_backup.path, backup_ok: yes, backup_message: csb_backup.message}
    end
    // ---- Path safety and atomic file writes ------------------------------
    to output_path_safe_impl(ops_value)
        set ops_text to trim(to_text_value_impl(ops_value))
        if ops_text is "" then
            give back no
        end
        set ops_normal to text.replace(ops_text, "\\", "/")
        if starts_with(ops_normal, "/") is yes then
            give back no
        end
        if regex.is_match(ops_normal, "^[A-Za-z]:") is yes then
            give back no
        end
        for each ops_part in text.split(ops_normal, "/")
            if ops_part is ".." then
                give back no
            end
        end
        give back yes
    end
    to same_path_impl(smp_left, smp_right)
        if not is_text(smp_left) or not is_text(smp_right) then
            give back no
        end
        set smp_left_text to to_text(path.normalize(smp_left))
        set smp_right_text to to_text(path.normalize(smp_right))
        try
            set smp_left_text to to_text(path.resolve(smp_left))
            set smp_right_text to to_text(path.resolve(smp_right))
        catch smp_error
            set smp_left_text to to_text(path.normalize(smp_left))
            set smp_right_text to to_text(path.normalize(smp_right))
        end
        give back smp_left_text is smp_right_text
    end
    to path_within_impl(pwi_child, pwi_parent)
        if not is_text(pwi_child) or not is_text(pwi_parent) then
            give back no
        end
        set pwi_child_text to to_text(path.normalize(pwi_child))
        set pwi_parent_text to to_text(path.normalize(pwi_parent))
        try
            set pwi_child_text to to_text(path.resolve(pwi_child))
            set pwi_parent_text to to_text(path.resolve(pwi_parent))
        catch pwi_error
            set pwi_child_text to to_text(path.normalize(pwi_child))
            set pwi_parent_text to to_text(path.normalize(pwi_parent))
        end
        if pwi_child_text is pwi_parent_text then
            give back yes
        end
        set pwi_prefix to pwi_parent_text
        if ends_with(pwi_prefix, "/") is no then
            set pwi_prefix to pwi_prefix + "/"
        end
        if starts_with(pwi_child_text, pwi_prefix) is yes then
            give back yes
        end
        give back no
    end
    to current_pid_impl()
        try
            set asp_stat to files.read("/proc/self/stat")
            set asp_words to text.split(asp_stat, " ")
            if length(asp_words) > 0 then
                set asp_pid to number_value_impl(asp_words[0], 0)
                if asp_pid > 0 then
                    give back asp_pid
                end
            end
        catch asp_error
            give back 0
        end
        give back 0
    end
    to pid_alive_impl(pa_pid)
        set pa_number to number_value_impl(pa_pid, 0)
        if pa_number <= 0 then
            give back no
        end
        give back files.exists("/proc/" + to_text(pa_number))
    end
    to unique_temp_path_impl(utp_path, utp_suffix)
        set utp_now to time.now()
        set utp_base to utp_path + utp_suffix + "." + to_text(current_pid_impl()) + "." + to_text(utp_now.seconds) + "." + to_text(utp_now.nanoseconds)
        set utp_candidate to utp_base
        set utp_attempt to 0
        while files.exists(utp_candidate) and utp_attempt < 100
            set utp_attempt to utp_attempt + 1
            set utp_candidate to utp_base + "-" + to_text(utp_attempt)
        end
        if files.exists(utp_candidate) then
            give back nothing
        end
        give back utp_candidate
    end
    to write_file_atomic_impl(wfa_path, wfa_content)
        set wfa_text to to_text_value_impl(wfa_path)
        if trim(wfa_text) is "" then
            give back {ok: no, path: wfa_text, message: "No file path given."}
        end
        set wfa_parent to path.parent(wfa_text)
        if wfa_parent is not nothing then
            if files.exists(wfa_parent) is no then
                give back {ok: no, path: wfa_text, message: "Output directory does not exist: " + to_text(wfa_parent) + ". Redblue has no mkdir API."}
            end
        end
        set wfa_tmp to unique_temp_path_impl(wfa_text, ".tmp")
        if wfa_tmp is nothing then
            give back {ok: no, path: wfa_text, message: "Cannot write " + wfa_text + ": no temporary path available."}
        end
        try
            files.write(wfa_tmp, wfa_content)
            try
                files.rename(wfa_tmp, wfa_text)
            catch wfa_rename_error
                files.write(wfa_text, wfa_content)
                if files.exists(wfa_tmp) is yes then
                    files.delete(wfa_tmp)
                end
            end
            give back {ok: yes, path: wfa_text, message: ""}
        catch wfa_error
            if files.exists(wfa_tmp) is yes then
                try
                    files.delete(wfa_tmp)
                catch wfa_cleanup_error
                    set wfa_cleanup_error to wfa_cleanup_error
                end
            end
            give back {ok: no, path: wfa_text, message: "Cannot write " + wfa_text + ": " + to_text(wfa_error)}
        end
    end
    // ---- Build locking ----------------------------------------------------
    to lock_session_impl()
        set aslsn_now to time.now()
        give back to_text(current_pid_impl()) + "-" + to_text(aslsn_now.seconds) + "-" + to_text(aslsn_now.nanoseconds)
    end
    to lock_payload_impl(aslp_pid, aslp_session)
        set aslp_now to time.now().seconds
        give back {pid: aslp_pid, session: aslp_session, epoch: aslp_now, started_at: time.format(aslp_now, "%Y-%m-%d %H:%M:%S"), app: "app-ssg", version: APP_VERSION}
    end
    to lock_read_impl(aslr_path)
        if trim(to_text_value_impl(aslr_path)) is "" then
            give back {ok: no, owner: nothing, message: "No lock path given."}
        end
        if files.exists(aslr_path) is no then
            give back {ok: no, owner: nothing, message: "Lock not found: " + to_text_value_impl(aslr_path)}
        end
        try
            set aslr_text to files.read(aslr_path)
        catch aslr_error
            give back {ok: no, owner: nothing, message: "Cannot read lock: " + to_text(aslr_error)}
        end
        if trim(aslr_text) is "" then
            give back {ok: no, owner: nothing, message: "Lock is empty."}
        end
        set aslr_owner to nothing
        try
            set aslr_owner to json.parse(aslr_text)
        catch aslr_error
            give back {ok: no, owner: nothing, message: "Lock is not valid JSON."}
        end
        if is_record(aslr_owner) is no then
            give back {ok: no, owner: nothing, message: "Lock payload is not an object."}
        end
        give back {ok: yes, owner: aslr_owner, message: ""}
    end
    to lock_epoch_recent_impl(asler_epoch, asler_now)
        if asler_epoch <= 0 then
            give back no
        end
        if asler_epoch > asler_now + LOCK_STALE_SECONDS then
            give back no
        end
        if asler_now - asler_epoch <= LOCK_STALE_SECONDS then
            give back yes
        end
        give back no
    end
    to lock_stale_impl(asls_path)
        set asls_current to lock_read_impl(asls_path)
        if asls_current.ok is no then
            give back yes
        end
        set asls_pid to number_value_impl(field_get_impl(asls_current.owner, "pid").value, 0)
        if asls_pid > 0 then
            if asls_pid is current_pid_impl() then
                give back no
            end
            if pid_alive_impl(asls_pid) is yes then
                give back no
            end
            give back yes
        end
        set asls_epoch to number_value_impl(field_get_impl(asls_current.owner, "epoch").value, 0)
        if lock_epoch_recent_impl(asls_epoch, time.now().seconds) is yes then
            give back no
        end
        give back yes
    end
    to lock_status_impl(aslt_path)
        if trim(to_text_value_impl(aslt_path)) is "" then
            give back {held: no, stale: no, owner: nothing, pid: 0, session: "", epoch: 0, age: 0, message: "No lock path given."}
        end
        if files.exists(aslt_path) is no then
            give back {held: no, stale: no, owner: nothing, pid: 0, session: "", epoch: 0, age: 0, message: ""}
        end
        set aslt_current to lock_read_impl(aslt_path)
        if aslt_current.ok is no then
            give back {held: no, stale: yes, owner: nothing, pid: 0, session: "", epoch: 0, age: 0, message: aslt_current.message}
        end
        set aslt_pid to number_value_impl(field_get_impl(aslt_current.owner, "pid").value, 0)
        set aslt_session to to_text_value_impl(field_get_impl(aslt_current.owner, "session").value)
        set aslt_epoch to number_value_impl(field_get_impl(aslt_current.owner, "epoch").value, 0)
        set aslt_age to 0
        if aslt_epoch > 0 then
            set aslt_age to time.now().seconds - aslt_epoch
            if aslt_age < 0 then
                set aslt_age to 0
            end
        end
        if lock_stale_impl(aslt_path) is yes then
            give back {held: no, stale: yes, owner: aslt_current.owner, pid: aslt_pid, session: aslt_session, epoch: aslt_epoch, age: aslt_age, message: ""}
        end
        give back {held: yes, stale: no, owner: aslt_current.owner, pid: aslt_pid, session: aslt_session, epoch: aslt_epoch, age: aslt_age, message: ""}
    end
    to acquire_lock_impl(asal_path, asal_pid, asal_session)
        if trim(to_text_value_impl(asal_path)) is "" then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "No lock path given."}
        end
        set asal_stale to no
        if files.exists(asal_path) is yes then
            set asal_current to lock_read_impl(asal_path)
            if asal_current.ok is yes then
                set asal_owner_pid to number_value_impl(field_get_impl(asal_current.owner, "pid").value, 0)
                if asal_owner_pid > 0 then
                    if asal_owner_pid is not asal_pid then
                        if pid_alive_impl(asal_owner_pid) is yes then
                            give back {ok: no, acquired: no, stale: no, owner: asal_current.owner, message: "Another app-ssg build is already running (pid " + to_text(asal_owner_pid) + ")."}
                        end
                        set asal_stale to yes
                    end
                else
                    if lock_stale_impl(asal_path) is no then
                        give back {ok: no, acquired: no, stale: no, owner: asal_current.owner, message: "Lock " + asal_path + " is held by an unknown process."}
                    end
                    set asal_stale to yes
                end
            else
                set asal_stale to yes
            end
        end
        set asal_payload to lock_payload_impl(asal_pid, asal_session)
        set asal_write to write_file_atomic_impl(asal_path, json.stringify(asal_payload) + "\n")
        if asal_write.ok is no then
            give back {ok: no, acquired: no, stale: asal_stale, owner: asal_payload, message: asal_write.message}
        end
        set asal_verified to lock_read_impl(asal_path)
        if asal_verified.ok is no then
            give back {ok: no, acquired: no, stale: asal_stale, owner: asal_payload, message: "Cannot verify lock " + asal_path + ": " + asal_verified.message}
        end
        set asal_verified_session to to_text_value_impl(field_get_impl(asal_verified.owner, "session").value)
        if asal_verified_session is not asal_session then
            give back {ok: no, acquired: no, stale: asal_stale, owner: asal_verified.owner, message: "Another app-ssg build acquired lock " + asal_path + "."}
        end
        give back {ok: yes, acquired: yes, stale: asal_stale, owner: asal_payload, message: ""}
    end
    to release_lock_impl(asrl_path, asrl_pid)
        if trim(to_text_value_impl(asrl_path)) is "" then
            give back {ok: no, message: "No lock path given."}
        end
        if files.exists(asrl_path) is no then
            give back {ok: yes, message: ""}
        end
        set asrl_current to lock_read_impl(asrl_path)
        if asrl_current.ok is yes then
            set asrl_owner_pid to number_value_impl(field_get_impl(asrl_current.owner, "pid").value, 0)
            if asrl_owner_pid > 0 and asrl_owner_pid is not asrl_pid then
                give back {ok: no, message: "Lock is owned by pid " + to_text(asrl_owner_pid) + "."}
            end
        end
        try
            files.delete(asrl_path)
        catch asrl_error
            give back {ok: no, message: "Cannot remove lock " + asrl_path + ": " + to_text(asrl_error)}
        end
        give back {ok: yes, message: ""}
    end
    to lock_refresh_impl(lkref_path, lkref_pid, lkref_session)
        if trim(to_text_value_impl(lkref_path)) is "" then
            give back {ok: no, refreshed: no, owner: nothing, message: "No lock path given."}
        end
        set lkref_current to lock_read_impl(lkref_path)
        if lkref_current.ok is no then
            give back {ok: no, refreshed: no, owner: nothing, message: lkref_current.message}
        end
        set lkref_owner_pid to number_value_impl(field_get_impl(lkref_current.owner, "pid").value, 0)
        set lkref_owner_session to to_text_value_impl(field_get_impl(lkref_current.owner, "session").value)
        if lkref_owner_pid is not lkref_pid or lkref_owner_session is not lkref_session then
            give back {ok: no, refreshed: no, owner: lkref_current.owner, message: "Lock is owned by another build."}
        end
        set lkref_payload to lock_payload_impl(lkref_pid, lkref_session)
        // A heartbeat updates the freshness deadline but must never rewrite the
        // original acquisition time, otherwise lock history and diagnostics
        // silently lie about how long a build has owned the lock.
        set lkref_started to field_get_impl(lkref_current.owner, "started_at")
        if lkref_started.found is yes and is_text(lkref_started.value) and trim(lkref_started.value) is not "" then
            set lkref_payload.started_at to lkref_started.value
        end
        set lkref_write to write_file_atomic_impl(lkref_path, json.stringify(lkref_payload) + "\n")
        if lkref_write.ok is no then
            give back {ok: no, refreshed: no, owner: lkref_payload, message: lkref_write.message}
        end
        set lkref_verified to lock_read_impl(lkref_path)
        if lkref_verified.ok is no then
            give back {ok: no, refreshed: no, owner: lkref_payload, message: lkref_verified.message}
        end
        if to_text_value_impl(field_get_impl(lkref_verified.owner, "session").value) is not lkref_session then
            give back {ok: no, refreshed: no, owner: lkref_verified.owner, message: "Lock ownership changed while refreshing."}
        end
        give back {ok: yes, refreshed: yes, owner: lkref_verified.owner, message: ""}
    end
    to release_lock_session_impl(lkrel_path, lkrel_pid, lkrel_session)
        if trim(to_text_value_impl(lkrel_path)) is "" then
            give back {ok: no, message: "No lock path given."}
        end
        if files.exists(lkrel_path) is no then
            give back {ok: yes, message: ""}
        end
        set lkrel_current to lock_read_impl(lkrel_path)
        if lkrel_current.ok is yes then
            set lkrel_owner_pid to number_value_impl(field_get_impl(lkrel_current.owner, "pid").value, 0)
            set lkrel_owner_session to to_text_value_impl(field_get_impl(lkrel_current.owner, "session").value)
            if lkrel_owner_pid > 0 and lkrel_owner_pid is not lkrel_pid then
                give back {ok: no, message: "Lock is owned by pid " + to_text(lkrel_owner_pid) + "."}
            end
            if lkrel_session is not "" and lkrel_owner_session is not "" and lkrel_owner_session is not lkrel_session then
                give back {ok: no, message: "Lock is owned by another session."}
            end
        end
        try
            files.delete(lkrel_path)
        catch lkrel_error
            give back {ok: no, message: "Cannot remove lock " + lkrel_path + ": " + to_text(lkrel_error)}
        end
        give back {ok: yes, message: ""}
    end
    to cache_lock_path_impl(ascl_options)
        set ascl_path to to_text_value_impl(option_get_impl(ascl_options, "lock_path", ""))
        if ascl_path is "" then
            set ascl_path to cache_path_impl(ascl_options) + LOCK_SUFFIX
        end
        give back ascl_path
    end
    to page_fingerprint_impl(pfg_source_hash, pfg_layout_key, pfg_layout_hash, pfg_partials_hash, pfg_site_hash, pfg_summaries_hash, pfg_flags)
        give back hash_sha256(join([to_text(CACHE_VERSION), pfg_source_hash, pfg_layout_key, pfg_layout_hash, pfg_partials_hash, pfg_site_hash, pfg_summaries_hash, pfg_flags], "|"))
    end
    // ---- Partials, snapshots and watch helpers ---------------------------
    to collect_all_files_impl(cafile_dir)
        set cafile_files to []
        set cafile_stack to [cafile_dir]
        while length(cafile_stack) > 0
            set cafile_current to cafile_stack[length(cafile_stack) - 1]
            set cafile_stack to list_drop_last_impl(cafile_stack)
            set cafile_names to []
            try
                set cafile_names to sort(path.list(cafile_current))
            catch cafile_error
                set cafile_names to []
            end
            for each cafile_name in cafile_names
                set cafile_full to to_text(path.join(cafile_current, cafile_name))
                set cafile_is_dir to no
                try
                    set cafile_probe to path.list(cafile_full)
                    if is_list(cafile_probe) then
                        set cafile_is_dir to yes
                    end
                catch cafile_error
                    set cafile_is_dir to no
                end
                if cafile_is_dir is yes then
                    set cafile_stack to push(cafile_stack, cafile_full)
                else
                    set cafile_files to push(cafile_files, cafile_full)
                end
            end
        end
        give back sort(cafile_files)
    end
    to partial_file_impl(pfi_name)
        set pfi_lower to lowercase(pfi_name)
        for each pfi_ext in PARTIAL_EXTENSIONS
            if ends_with(pfi_lower, pfi_ext) is yes then
                give back yes
            end
        end
        give back no
    end
    to load_partials_dir_impl(lpd_dir, lpd_base)
        set lpd_partials to normalize_partials_impl(lpd_base)
        set lpd_files to map_new_impl(nothing)
        if files.exists(lpd_dir) is no then
            give back {ok: no, partials: lpd_partials, files: lpd_files, message: "Partials directory not found: " + lpd_dir}
        end
        for each lpd_path in collect_all_files_impl(lpd_dir)
            if partial_file_impl(lpd_path) is yes then
                try
                    set lpd_name to path.stem(path.filename(lpd_path))
                    set lpd_partials to map_put_impl(lpd_partials, lpd_name, files.read(lpd_path))
                    set lpd_files to map_put_impl(lpd_files, lpd_name, lpd_path)
                catch lpd_error
                    set lpd_error to lpd_error
                end
            end
        end
        give back {ok: yes, partials: lpd_partials, files: lpd_files, message: ""}
    end
    to snapshot_entry_impl(sne_path, sne_hash, sne_kind)
        give back {path: sne_path, hash: sne_hash, kind: sne_kind}
    end
    to snapshot_put_impl(snp_entries, snp_path, snp_hash, snp_kind)
        set snp_out to []
        if is_list(snp_entries) is no then
            set snp_entries to []
        end
        set snp_found to no
        for each snp_entry in snp_entries
            if snp_entry.path is snp_path then
                if snp_found is no then
                    set snp_out to push(snp_out, snapshot_entry_impl(snp_path, snp_hash, snp_kind))
                    set snp_found to yes
                end
            else
                set snp_out to push(snp_out, snp_entry)
            end
        end
        if snp_found is no then
            set snp_out to push(snp_out, snapshot_entry_impl(snp_path, snp_hash, snp_kind))
        end
        give back snp_out
    end
    to file_hash_or_missing_impl(fhm_path)
        if files.exists(fhm_path) is no then
            give back "@missing"
        end
        try
            give back hash_sha256(files.read(fhm_path))
        catch fhm_error
            give back "@unreadable"
        end
    end
    to collect_watch_snapshot_impl(cws_options)
        set cws_entries to []
        set cws_content to to_text_value_impl(option_get_impl(cws_options, "content_dir", DEFAULT_CONTENT_DIR))
        if files.exists(cws_content) is yes then
            for each cws_file in collect_content_files_impl(cws_content)
                set cws_hash to file_hash_or_missing_impl(cws_file)
                set cws_entries to snapshot_put_impl(cws_entries, cws_file, cws_hash, "content")
                try
                    set cws_parsed to parse_frontmatter_impl(files.read(cws_file))
                    if cws_parsed.ok is yes then
                        set cws_layout to to_text_value_impl(map_get_impl(cws_parsed.data, "layout").value)
                        if cws_layout is not "" and cws_layout is not "none" then
                            set cws_entries to snapshot_put_impl(cws_entries, cws_layout, file_hash_or_missing_impl(cws_layout), "layout")
                        end
                    end
                catch cws_error
                    set cws_error to cws_error
                end
            end
        end
        set cws_layout to to_text_value_impl(option_get_impl(cws_options, "layout", DEFAULT_LAYOUT))
        if cws_layout is not "" and cws_layout is not "none" then
            set cws_entries to snapshot_put_impl(cws_entries, cws_layout, file_hash_or_missing_impl(cws_layout), "layout")
        end
        set cws_tax_layout to to_text_value_impl(option_get_impl(cws_options, "taxonomy_layout", ""))
        if cws_tax_layout is not "" and cws_tax_layout is not "none" then
            set cws_entries to snapshot_put_impl(cws_entries, cws_tax_layout, file_hash_or_missing_impl(cws_tax_layout), "layout")
        end
        set cws_partials to normalize_partials_impl(option_get_impl(cws_options, "partials", nothing))
        for each cws_key in sort(map_keys_impl(cws_partials))
            set cws_entries to snapshot_put_impl(cws_entries, "partial:" + to_text_value_impl(cws_key), hash_sha256(to_text_value_impl(map_get_impl(cws_partials, cws_key).value)), "partial")
        end
        set cws_partials_dir to to_text_value_impl(option_get_impl(cws_options, "partials_dir", ""))
        if cws_partials_dir is not "" and files.exists(cws_partials_dir) is yes then
            for each cws_file in collect_all_files_impl(cws_partials_dir)
                if partial_file_impl(cws_file) is yes then
                    set cws_entries to snapshot_put_impl(cws_entries, cws_file, file_hash_or_missing_impl(cws_file), "partial")
                end
            end
        end
        set cws_site to normalize_context_impl(option_get_impl(cws_options, "site", nothing))
        set cws_entries to snapshot_put_impl(cws_entries, "@site", hash_sha256(canonical_value_impl(cws_site)), "config")
        set cws_flags to {layout: option_get_impl(cws_options, "layout", DEFAULT_LAYOUT), drafts: option_get_impl(cws_options, "drafts", no), base_url: options_base_url_impl(cws_options), layout_source: option_get_impl(cws_options, "layout_source", nothing), taxonomy: option_get_impl(cws_options, "taxonomy", nothing), taxonomies: option_get_impl(cws_options, "taxonomies", nothing), taxonomy_dir: option_get_impl(cws_options, "taxonomy_dir", ""), taxonomy_flat: option_get_impl(cws_options, "taxonomy_flat", no), taxonomy_layout: option_get_impl(cws_options, "taxonomy_layout", ""), taxonomy_layout_source: option_get_impl(cws_options, "taxonomy_layout_source", nothing), feed: option_get_impl(cws_options, "feed", nothing), rss: option_get_impl(cws_options, "rss", nothing), feed_limit: option_get_impl(cws_options, "feed_limit", 20), sitemap: option_get_impl(cws_options, "sitemap", nothing)}
        set cws_entries to snapshot_put_impl(cws_entries, "@config", hash_sha256(canonical_value_impl(cws_flags)), "config")
        set cws_wrapped to []
        for each cws_entry in cws_entries
            set cws_wrapped to push(cws_wrapped, {sort_key: cws_entry.path, entry: cws_entry})
        end
        set cws_wrapped to sort(cws_wrapped, "sort_key")
        set cws_out to []
        for each cws_item in cws_wrapped
            set cws_out to push(cws_out, cws_item.entry)
        end
        give back cws_out
    end
    to snapshot_find_impl(snf_snapshot, snf_path)
        for each snf_entry in snf_snapshot
            if snf_entry.path is snf_path then
                give back snf_entry
            end
        end
        give back nothing
    end
    to snapshot_compare_impl(snc_old, snc_new)
        set snc_changes to []
        for each snc_entry in snc_new
            set snc_old_entry to snapshot_find_impl(snc_old, snc_entry.path)
            if snc_old_entry is nothing then
                set snc_changes to push(snc_changes, {path: snc_entry.path, kind: snc_entry.kind, status: "added", old_hash: "", new_hash: snc_entry.hash})
            else if snc_old_entry.hash is not snc_entry.hash then
                set snc_changes to push(snc_changes, {path: snc_entry.path, kind: snc_entry.kind, status: "modified", old_hash: snc_old_entry.hash, new_hash: snc_entry.hash})
            end
        end
        for each snc_entry in snc_old
            if snapshot_find_impl(snc_new, snc_entry.path) is nothing then
                set snc_changes to push(snc_changes, {path: snc_entry.path, kind: snc_entry.kind, status: "removed", old_hash: snc_entry.hash, new_hash: ""})
            end
        end
        set snc_out to []
        for each snc_change in snc_changes
            set snc_out to push(snc_out, {sort_key: snc_change.path, change: snc_change})
        end
        set snc_out to sort(snc_out, "sort_key")
        set snc_result to []
        for each snc_item in snc_out
            set snc_result to push(snc_result, snc_item.change)
        end
        give back snc_result
    end
    to write_artifact_impl(waf_path, waf_content, waf_write, waf_artifacts)
        set waf_hash to hash_sha256(waf_content)
        set waf_parent to path.parent(waf_path)
        set waf_parent_ok to yes
        if truthy_impl(waf_write) is yes then
            if waf_parent is not nothing then
                if files.exists(waf_parent) is no then
                    set waf_parent_ok to no
                end
            end
        end
        if waf_parent_ok is no then
            give back {ok: no, path: waf_path, written: no, skipped: no, hash: waf_hash, message: "Output directory does not exist: " + to_text(waf_parent) + ". Redblue has no mkdir API."}
        end
        set waf_existing to cache_artifact_find_impl(waf_artifacts, waf_path)
        set waf_skip to no
        if waf_existing is not nothing then
            if waf_existing.hash is waf_hash then
                if files.exists(waf_path) is yes then
                    set waf_skip to yes
                end
            end
        end
        if waf_skip is yes then
            give back {ok: yes, path: waf_path, written: no, skipped: yes, hash: waf_hash, message: ""}
        end
        if truthy_impl(waf_write) is yes then
            set waf_written to write_file_atomic_impl(waf_path, waf_content)
            if waf_written.ok is no then
                give back {ok: no, path: waf_path, written: no, skipped: no, hash: waf_hash, message: waf_written.message}
            end
        end
        give back {ok: yes, path: waf_path, written: truthy_impl(waf_write) is yes, skipped: no, hash: waf_hash, message: ""}
    end
    to artifact_enabled_impl(are_options, are_name)
        set are_value to option_get_impl(are_options, are_name, nothing)
        if are_value is nothing then
            give back no
        end
        if are_value is no then
            give back no
        end
        if is_text(are_value) and (are_value is "no" or are_value is "false" or are_value is "") then
            give back no
        end
        if truthy_impl(are_value) is yes then
            give back yes
        end
        give back yes
    end
    to artifact_path_impl(arp_options, arp_names, arp_default)
        for each arp_name in arp_names
            set arp_value to option_get_impl(arp_options, arp_name, nothing)
            if arp_value is not nothing and is_text(arp_value) and arp_value is not "yes" and arp_value is not "true" and arp_value is not "no" and arp_value is not "false" and arp_value is not "" then
                give back to_text_value_impl(arp_value)
            end
        end
        set arp_artifacts to option_get_impl(arp_options, "artifacts", no)
        if truthy_impl(arp_artifacts) is yes then
            give back arp_default
        end
        give back arp_default
    end
    to emit_artifacts_impl(eaf_pages, eaf_options, eaf_output_dir, eaf_write, eaf_cache)
        set eaf_outputs to []
        set eaf_errors to []
        set eaf_taxonomies to []
        set eaf_taxonomy_pages to []
        set eaf_artifacts to []
        if is_record(eaf_cache) then
            set eaf_artifacts to eaf_cache.artifacts
        end
        set eaf_tax_on to artifact_enabled_impl(eaf_options, "taxonomy")
        if eaf_tax_on is no then
            set eaf_tax_on to artifact_enabled_impl(eaf_options, "taxonomies")
        end
        set eaf_artifacts_all to option_get_impl(eaf_options, "artifacts", no)
        if truthy_impl(eaf_artifacts_all) is yes then
            set eaf_tax_on to yes
        end
        if eaf_tax_on is yes then
            set eaf_built to build_taxonomy_pages_impl(eaf_pages, eaf_options)
            set eaf_taxonomies to eaf_built.terms
            set eaf_taxonomy_pages to eaf_built.pages
            for each eaf_error in eaf_built.errors
                set eaf_errors to push(eaf_errors, eaf_error)
            end
            for each eaf_tax_page in eaf_built.pages
                set eaf_rel to to_text_value_impl(map_get_impl(eaf_tax_page, "output").value)
                if output_path_safe_impl(eaf_rel) is no then
                    set eaf_errors to push(eaf_errors, "Unsafe taxonomy output path '" + eaf_rel + "'.")
                else
                    set eaf_path to to_text(path.join(eaf_output_dir, eaf_rel))
                    set eaf_content to to_text_value_impl(map_get_impl(eaf_tax_page, "content").value)
                    set eaf_written to write_artifact_impl(eaf_path, eaf_content, eaf_write, eaf_artifacts)
                    if eaf_written.ok is no then
                        set eaf_errors to push(eaf_errors, eaf_written.message)
                    else
                        set eaf_outputs to push(eaf_outputs, eaf_path)
                        set eaf_artifacts to cache_artifact_put_impl(eaf_artifacts, eaf_path, eaf_written.hash)
                    end
                end
            end
        end
        set eaf_feed_on to artifact_enabled_impl(eaf_options, "feed")
        if eaf_feed_on is no then
            set eaf_feed_on to artifact_enabled_impl(eaf_options, "rss")
        end
        if truthy_impl(eaf_artifacts_all) is yes then
            set eaf_feed_on to yes
        end
        if eaf_feed_on is yes then
            set eaf_feed_path to artifact_path_impl(eaf_options, ["feed", "rss", "feed_path", "rss_path"], DEFAULT_FEED_PATH)
            if output_path_safe_impl(eaf_feed_path) is no then
                set eaf_errors to push(eaf_errors, "Unsafe feed output path '" + eaf_feed_path + "'.")
            else
                set eaf_feed to render_feed_impl(eaf_pages, eaf_options)
                if eaf_feed.ok is no then
                    set eaf_errors to push(eaf_errors, eaf_feed.message)
                else
                    set eaf_path to to_text(path.join(eaf_output_dir, eaf_feed_path))
                    set eaf_written to write_artifact_impl(eaf_path, eaf_feed.output, eaf_write, eaf_artifacts)
                    if eaf_written.ok is no then
                        set eaf_errors to push(eaf_errors, eaf_written.message)
                    else
                        set eaf_outputs to push(eaf_outputs, eaf_path)
                        set eaf_artifacts to cache_artifact_put_impl(eaf_artifacts, eaf_path, eaf_written.hash)
                    end
                end
            end
        end
        set eaf_sitemap_on to artifact_enabled_impl(eaf_options, "sitemap")
        if truthy_impl(eaf_artifacts_all) is yes then
            set eaf_sitemap_on to yes
        end
        if eaf_sitemap_on is yes then
            set eaf_sitemap_path to artifact_path_impl(eaf_options, ["sitemap", "sitemap_path"], DEFAULT_SITEMAP_PATH)
            if output_path_safe_impl(eaf_sitemap_path) is no then
                set eaf_errors to push(eaf_errors, "Unsafe sitemap output path '" + eaf_sitemap_path + "'.")
            else
                set eaf_sitemap_extra to option_get_impl(eaf_options, "extra_pages", [])
                if is_list(eaf_sitemap_extra) is no then
                    set eaf_sitemap_extra to []
                end
                for each eaf_tax_page in eaf_taxonomy_pages
                    set eaf_sitemap_extra to append_unique_impl(eaf_sitemap_extra, eaf_tax_page)
                end
                set eaf_sitemap_options to options_with_impl(eaf_options, "extra_pages", eaf_sitemap_extra)
                set eaf_sitemap to render_sitemap_impl(eaf_pages, eaf_sitemap_options)
                if eaf_sitemap.ok is no then
                    set eaf_errors to push(eaf_errors, eaf_sitemap.message)
                else
                    set eaf_path to to_text(path.join(eaf_output_dir, eaf_sitemap_path))
                    set eaf_written to write_artifact_impl(eaf_path, eaf_sitemap.output, eaf_write, eaf_artifacts)
                    if eaf_written.ok is no then
                        set eaf_errors to push(eaf_errors, eaf_written.message)
                    else
                        set eaf_outputs to push(eaf_outputs, eaf_path)
                        set eaf_artifacts to cache_artifact_put_impl(eaf_artifacts, eaf_path, eaf_written.hash)
                    end
                end
            end
        end
        give back {ok: length(eaf_errors) is 0, outputs: eaf_outputs, artifacts: eaf_artifacts, taxonomies: eaf_taxonomies, taxonomy_pages: eaf_taxonomy_pages, errors: eaf_errors}
    end
    to build_site_impl(bs_options)
        set bs_content_dir to to_text_value_impl(option_get_impl(bs_options, "content_dir", DEFAULT_CONTENT_DIR))
        set bs_output_dir to to_text_value_impl(option_get_impl(bs_options, "output_dir", DEFAULT_OUTPUT_DIR))
        set bs_layout to to_text_value_impl(option_get_impl(bs_options, "layout", DEFAULT_LAYOUT))
        set bs_partials to normalize_partials_impl(option_get_impl(bs_options, "partials", nothing))
        set bs_partial_files to map_new_impl(nothing)
        set bs_partials_ok to yes
        set bs_partials_message to ""
        set bs_partials_dir to to_text_value_impl(option_get_impl(bs_options, "partials_dir", ""))
        if bs_partials_dir is not "" then
            set bs_partials_loaded to load_partials_dir_impl(bs_partials_dir, bs_partials)
            set bs_partials to bs_partials_loaded.partials
            set bs_partial_files to bs_partials_loaded.files
            set bs_partials_ok to bs_partials_loaded.ok
            set bs_partials_message to bs_partials_loaded.message
        end
        set bs_site to normalize_context_impl(option_get_impl(bs_options, "site", nothing))
        set bs_write to option_get_impl(bs_options, "write", yes)
        set bs_prune to option_get_impl(bs_options, "prune", no)
        set bs_drafts to option_get_impl(bs_options, "drafts", no)
        if files.exists(bs_content_dir) is no then
            set bs_missing_message to "Content directory not found: " + bs_content_dir
            give back {ok: no, pages: [], outputs: [], errors: [bs_missing_message], message: bs_missing_message, rebuilt: [], skipped: [], removed: [], artifacts: [], taxonomy_pages: [], taxonomies: [], dependencies: [], snapshot: [], cache: empty_cache_impl(nothing), cache_path: "", cache_errors: []}
        end
        set bs_content_is_dir to no
        try
            set bs_content_probe to path.list(bs_content_dir)
            if is_list(bs_content_probe) is yes then
                set bs_content_is_dir to yes
            end
        catch bs_content_error
            set bs_content_is_dir to no
        end
        if bs_content_is_dir is no then
            set bs_not_dir_message to "Content path is not a directory: " + bs_content_dir
            give back {ok: no, pages: [], outputs: [], errors: [bs_not_dir_message], message: bs_not_dir_message, rebuilt: [], skipped: [], removed: [], artifacts: [], taxonomy_pages: [], taxonomies: [], dependencies: [], snapshot: [], cache: empty_cache_impl(nothing), cache_path: "", cache_errors: []}
        end
        set bs_cache_on to cache_enabled_impl(bs_options)
        set bs_cache_path to cache_path_impl(bs_options)
        set bs_cache to empty_cache_impl(nothing)
        set bs_cache_message to ""
        set bs_cache_errors to []
        set bs_cache_recovered to no
        set bs_cache_source to "primary"
        set bs_cache_record to option_get_impl(bs_options, "cache_record", nothing)
        if bs_cache_on is yes then
            if bs_cache_record is not nothing and is_record(bs_cache_record) then
                set bs_cache to bs_cache_record
            else
                set bs_cache_recover to option_get_impl(bs_options, "cache_recover", yes)
                if truthy_impl(bs_cache_recover) is yes then
                    set bs_cache_loaded to cache_load_with_recovery_impl(bs_cache_path)
                    set bs_cache to bs_cache_loaded.cache
                    set bs_cache_message to bs_cache_loaded.message
                    set bs_cache_recovered to bs_cache_loaded.recovered
                    set bs_cache_source to bs_cache_loaded.source
                else
                    set bs_cache_loaded to cache_load_impl(bs_cache_path)
                    set bs_cache to bs_cache_loaded.cache
                    set bs_cache_message to bs_cache_loaded.message
                end
            end
        end
        set bs_lenient to option_get_impl(bs_options, "lenient", no)
        set bs_files to collect_content_files_impl(bs_content_dir)
        set bs_docs to []
        set bs_inactive to []
        set bs_errors to []
        if bs_partials_ok is no then
            set bs_errors to push(bs_errors, bs_partials_message)
        end
        for each bs_file in bs_files
            set bs_loaded to page_from_file_impl(bs_file, bs_content_dir)
            if bs_loaded.ok is no then
                set bs_errors to push(bs_errors, bs_loaded.message)
            else
                set bs_draft_field to map_get_impl(bs_loaded.page, "draft")
                set bs_is_draft to bs_draft_field.found is yes and truthy_impl(bs_draft_field.value) is yes
                if bs_is_draft is no or truthy_impl(bs_drafts) is yes then
                    set bs_docs to push(bs_docs, bs_loaded)
                else
                    // A draft that is not included in this build must not keep a
                    // stale cache entry alive, otherwise prune would leave the
                    // previously generated output behind after drafts are turned
                    // off.
                    set bs_inactive to push(bs_inactive, bs_file)
                end
            end
        end
        if length(bs_errors) > 0 and truthy_impl(bs_lenient) is no then
            give back {ok: no, pages: [], outputs: [], errors: bs_errors, message: "Failed to load " + to_text(length(bs_errors)) + " content file(s).", rebuilt: [], skipped: [], removed: [], artifacts: [], taxonomy_pages: [], taxonomies: [], dependencies: [], snapshot: collect_watch_snapshot_impl(bs_options), cache: bs_cache, cache_path: bs_cache_path, cache_message: bs_cache_message, cache_errors: bs_cache_errors, cache_recovered: bs_cache_recovered, cache_source: bs_cache_source}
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
        set bs_duplicate_errors to duplicate_page_errors_impl(bs_summaries)
        if length(bs_duplicate_errors) > 0 then
            give back {ok: no, pages: [], outputs: [], errors: bs_duplicate_errors, message: "Duplicate page output(s).", rebuilt: [], skipped: [], removed: [], artifacts: [], taxonomy_pages: [], taxonomies: [], dependencies: [], snapshot: collect_watch_snapshot_impl(bs_options), cache: bs_cache, cache_path: bs_cache_path, cache_message: bs_cache_message, cache_errors: bs_cache_errors, cache_recovered: bs_cache_recovered, cache_source: bs_cache_source}
        end
        set bs_unsafe_errors to []
        for each bs_doc in bs_docs
            set bs_page_output to to_text_value_impl(map_get_impl(bs_doc.page, "output").value)
            if output_path_safe_impl(bs_page_output) is no then
                set bs_unsafe_errors to push(bs_unsafe_errors, "Unsafe page output path '" + bs_page_output + "' from " + to_text_value_impl(map_get_impl(bs_doc.page, "source").value) + ".")
            end
        end
        if length(bs_unsafe_errors) > 0 then
            give back {ok: no, pages: [], outputs: [], errors: bs_unsafe_errors, message: "Unsafe page output path(s).", rebuilt: [], skipped: [], removed: [], artifacts: [], taxonomy_pages: [], taxonomies: [], dependencies: [], snapshot: collect_watch_snapshot_impl(bs_options), cache: bs_cache, cache_path: bs_cache_path, cache_message: bs_cache_message, cache_errors: bs_cache_errors, cache_recovered: bs_cache_recovered, cache_source: bs_cache_source}
        end
        set bs_summaries_hash to hash_sha256(canonical_value_impl(bs_summaries))
        set bs_partials_hash to hash_sha256(canonical_value_impl(bs_partials))
        set bs_site_hash to hash_sha256(canonical_value_impl(bs_site))
        set bs_flags_text to "drafts=" + to_text(truthy_impl(bs_drafts)) + "|layout=" + bs_layout + "|base=" + options_base_url_impl(bs_options)
        set bs_outputs to []
        set bs_built_pages to []
        set bs_rebuilt to []
        set bs_skipped to []
        set bs_dependencies to []
        set bs_removed to []
        set bs_index to 0
        while bs_index < length(bs_docs)
            set bs_doc to bs_docs[bs_index]
            set bs_page to bs_doc.page
            set bs_doc_source to to_text_value_impl(map_get_impl(bs_doc.page, "source").value)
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
                set bs_layout_source to read_layout_source_impl(map_new_impl(nothing), bs_layout_path)
            else
                set bs_layout_source to read_layout_source_impl(bs_options, bs_layout_path)
            end
            if bs_layout_source.ok is no then
                set bs_errors to push(bs_errors, bs_layout_source.message)
                set bs_cache.entries to cache_remove_entry_impl(bs_cache.entries, bs_doc_source)
            else
                set bs_source_hash to file_hash_or_missing_impl(bs_doc_source)
                set bs_layout_hash to hash_sha256(bs_layout_source.source)
                set bs_deps to page_dependencies_impl(bs_doc_source, bs_layout_path, bs_layout_source.source, bs_partials, bs_partial_files)
                set bs_dependencies to push(bs_dependencies, {source: bs_doc_source, deps: bs_deps})
                set bs_fingerprint to page_fingerprint_impl(bs_source_hash, bs_layout_path, bs_layout_hash, bs_partials_hash, bs_site_hash, bs_summaries_hash, bs_flags_text)
                set bs_entry to nothing
                if bs_cache_on is yes then
                    set bs_entry to cache_find_impl(bs_cache, bs_doc_source)
                end
                set bs_hit to no
                set bs_output to to_text_value_impl(map_get_impl(bs_page, "output").value)
                set bs_output_path to to_text(path.join(bs_output_dir, bs_output))
                set bs_entry_matches to no
                if bs_entry is not nothing then
                    if bs_entry.fingerprint is bs_fingerprint then
                        set bs_entry_matches to yes
                    end
                end
                if bs_entry_matches is yes then
                    if truthy_impl(bs_write) is no then
                        set bs_hit to yes
                    else if files.exists(bs_output_path) is yes then
                        try
                            set bs_existing_hash to hash_sha256(files.read(bs_output_path))
                            if bs_existing_hash is bs_entry.output_hash then
                                set bs_hit to yes
                            end
                        catch bs_read_error
                            set bs_hit to no
                        end
                    end
                end
                if bs_hit is yes then
                    set bs_outputs to push(bs_outputs, bs_output_path)
                    set bs_skipped to push(bs_skipped, bs_doc_source)
                else
                    set bs_rendered to {ok: yes, output: bs_html, message: ""}
                    if bs_layout_source.source is not "" then
                        set bs_rendered to render_template_impl(bs_layout_source.source, bs_context, bs_partials)
                    end
                    if bs_rendered.ok is no then
                        set bs_errors to push(bs_errors, bs_rendered.message)
                        set bs_cache.entries to cache_remove_entry_impl(bs_cache.entries, bs_doc_source)
                    else
                        set bs_parent to path.parent(bs_output_path)
                        set bs_parent_missing to no
                        if truthy_impl(bs_write) is yes then
                            if bs_parent is not nothing then
                                if files.exists(bs_parent) is no then
                                    set bs_parent_missing to yes
                                end
                            end
                        end
                        if bs_parent_missing is yes then
                            set bs_errors to push(bs_errors, "Output directory does not exist: " + to_text(bs_parent) + ". Redblue has no mkdir API.")
                            set bs_cache.entries to cache_remove_entry_impl(bs_cache.entries, bs_doc_source)
                        else
                            set bs_output_hash to hash_sha256(bs_rendered.output)
                            if truthy_impl(bs_write) is yes then
                                set bs_written to write_file_atomic_impl(bs_output_path, bs_rendered.output)
                                if bs_written.ok is no then
                                    set bs_errors to push(bs_errors, bs_written.message)
                                else
                                    set bs_outputs to push(bs_outputs, bs_output_path)
                                end
                            else
                                set bs_outputs to push(bs_outputs, bs_output_path)
                            end
                            set bs_rebuilt to push(bs_rebuilt, bs_doc_source)
                            if bs_entry is not nothing then
                                set bs_old_output_path to to_text_value_impl(field_get_impl(bs_entry, "output_path").value)
                                if bs_old_output_path is not "" and bs_old_output_path is not bs_output_path then
                                    if truthy_impl(bs_prune) is yes and truthy_impl(bs_write) is yes then
                                        if files.exists(bs_old_output_path) is yes then
                                            try
                                                files.delete(bs_old_output_path)
                                            catch bs_old_delete_error
                                                set bs_old_delete_error to bs_old_delete_error
                                            end
                                        end
                                    end
                                end
                            end
                            set bs_new_entry to {source: bs_doc_source, fingerprint: bs_fingerprint, source_hash: bs_source_hash, layout: bs_layout_path, layout_hash: bs_layout_hash, output: bs_output, output_path: bs_output_path, output_hash: bs_output_hash, dependencies: bs_deps}
                            set bs_cache.entries to cache_put_entry_impl(bs_cache.entries, bs_new_entry)
                        end
                    end
                end
            end
            set bs_index to bs_index + 1
        end
        set bs_kept_entries to []
        for each bs_cache_entry in bs_cache.entries
            set bs_is_current to no
            for each bs_file in bs_files
                if bs_file is bs_cache_entry.source then
                    set bs_is_current to yes
                end
            end
            if contains(bs_inactive, bs_cache_entry.source) is yes then
                set bs_is_current to no
            end
            if bs_is_current is yes then
                set bs_kept_entries to push(bs_kept_entries, bs_cache_entry)
            else
                set bs_removed to push(bs_removed, bs_cache_entry.source)
                set bs_old_output to field_get_impl(bs_cache_entry, "output_path")
                if truthy_impl(bs_prune) is yes and truthy_impl(bs_write) is yes and bs_old_output.found is yes then
                    if files.exists(to_text_value_impl(bs_old_output.value)) is yes then
                        try
                            files.delete(to_text_value_impl(bs_old_output.value))
                        catch bs_delete_error
                            set bs_delete_error to bs_delete_error
                        end
                    end
                end
            end
        end
        set bs_cache.entries to bs_kept_entries
        set bs_artifact_result to emit_artifacts_impl(bs_built_pages, bs_options, bs_output_dir, bs_write, bs_cache)
        for each bs_artifact_error in bs_artifact_result.errors
            set bs_errors to push(bs_errors, bs_artifact_error)
        end
        for each bs_artifact_output in bs_artifact_result.outputs
            set bs_outputs to push(bs_outputs, bs_artifact_output)
        end
        set bs_cache.artifacts to bs_artifact_result.artifacts
        set bs_snapshot to collect_watch_snapshot_impl(bs_options)
        if bs_cache_on is yes and truthy_impl(bs_write) is yes then
            set bs_cache.sources to bs_snapshot
            set bs_cache_backup_on to option_get_impl(bs_options, "cache_backup", no)
            if truthy_impl(bs_cache_backup_on) is yes then
                set bs_cache_saved to cache_save_with_backup_impl(bs_cache_path, bs_cache)
            else
                set bs_cache_saved to cache_save_impl(bs_cache_path, cache_seal_impl(bs_cache))
            end
            if bs_cache_saved.ok is no then
                set bs_cache_errors to push(bs_cache_errors, bs_cache_saved.message)
            end
        end
        set bs_result to {ok: yes, pages: bs_built_pages, outputs: bs_outputs, errors: bs_errors, message: "Built " + to_text(length(bs_outputs)) + " page(s).", rebuilt: bs_rebuilt, skipped: bs_skipped, removed: bs_removed, artifacts: bs_cache.artifacts, taxonomy_pages: bs_artifact_result.taxonomy_pages, taxonomies: bs_artifact_result.taxonomies, dependencies: bs_dependencies, snapshot: bs_snapshot, cache: bs_cache, cache_path: bs_cache_path, cache_message: bs_cache_message, cache_errors: bs_cache_errors, cache_recovered: bs_cache_recovered, cache_source: bs_cache_source}
        if length(bs_errors) > 0 then
            set bs_result.ok to no
            set bs_result.message to "Built with errors."
        end
        give back bs_result
    end
    // ---- Dependency-tracked watch mode ----------------------------------
    to options_with_impl(ow_options, ow_key, ow_value)
        set ow_map to normalize_context_impl(ow_options)
        set ow_map to map_put_impl(ow_map, ow_key, ow_value)
        give back ow_map
    end
    to changes_paths_impl(chp_changes)
        set chp_out to []
        if is_list(chp_changes) is no then
            give back chp_out
        end
        for each chp_change in chp_changes
            set chp_out to push(chp_out, chp_change.path)
        end
        give back chp_out
    end
    to affected_sources_impl(afs_changes, afs_dependencies)
        set afs_affected to []
        for each afs_change in afs_changes
            if afs_change.kind is "content" then
                if afs_change.status is "added" or afs_change.status is "removed" then
                    set afs_affected to append_unique_impl(afs_affected, afs_change.path)
                end
            end
            for each afs_dependency in afs_dependencies
                if contains(afs_dependency.deps, afs_change.path) is yes then
                    set afs_affected to append_unique_impl(afs_affected, afs_dependency.source)
                end
            end
        end
        give back sort(afs_affected)
    end
    to watch_tick_impl(wt_options, wt_state)
        set wt_previous_snapshot to []
        set wt_previous_cache to nothing
        set wt_iteration to 0
        if wt_state is not nothing then
            if is_record(wt_state) then
                set wt_snapshot_field to field_get_impl(wt_state, "snapshot")
                if wt_snapshot_field.found is yes and is_list(wt_snapshot_field.value) then
                    set wt_previous_snapshot to wt_snapshot_field.value
                end
                set wt_cache_field to field_get_impl(wt_state, "cache")
                if wt_cache_field.found is yes then
                    set wt_previous_cache to wt_cache_field.value
                end
                set wt_iteration_field to field_get_impl(wt_state, "iteration")
                if wt_iteration_field.found is yes then
                    set wt_iteration to number_value_impl(wt_iteration_field.value, 0)
                end
            end
        end
        set wt_build_options to normalize_context_impl(wt_options)
        set wt_build_options to map_put_impl(wt_build_options, "cache", yes)
        set wt_build_options to map_put_impl(wt_build_options, "cache_record", wt_previous_cache)
        set wt_prune to option_get_impl(wt_options, "prune", yes)
        set wt_build_options to map_put_impl(wt_build_options, "prune", wt_prune)
        set wt_build to build_site_impl(wt_build_options)
        set wt_new_snapshot to wt_build.snapshot
        set wt_changes to snapshot_compare_impl(wt_previous_snapshot, wt_new_snapshot)
        set wt_affected to affected_sources_impl(wt_changes, wt_build.dependencies)
        give back {ok: wt_build.ok, iteration: wt_iteration + 1, changes: wt_changes, changed: changes_paths_impl(wt_changes), affected: wt_affected, rebuilt: wt_build.rebuilt, skipped: wt_build.skipped, removed: wt_build.removed, result: wt_build, snapshot: wt_new_snapshot, cache: wt_build.cache, message: wt_build.message}
    end
    to watch_site_impl(wt_options)
        set wsx_iterations to number_value_impl(option_get_impl(wt_options, "iterations", 1), 1)
        if option_get_impl(wt_options, "once", no) is yes then
            set wsx_iterations to 1
        end
        if wsx_iterations < 1 then
            set wsx_iterations to 1
        end
        set wsx_interval to number_value_impl(option_get_impl(wt_options, "interval", 0), 0)
        set wsx_state to option_get_impl(wt_options, "state", nothing)
        set wsx_last to nothing
        set wsx_index to 0
        while wsx_index < wsx_iterations
            set wsx_last to watch_tick_impl(wt_options, wsx_state)
            set wsx_state to wsx_last
            set wsx_index to wsx_index + 1
            if wsx_last.ok is no then
                break
            end
            if wsx_index < wsx_iterations and wsx_interval > 0 then
                time.sleep(wsx_interval)
            end
        end
        if wsx_last is nothing then
            give back {ok: no, iterations: 0, changes: [], result: nothing, message: "Watch did not run."}
        end
        set wsx_message to "Watched " + to_text(length(wsx_last.changes)) + " change(s); rebuilt " + to_text(length(wsx_last.rebuilt)) + " page(s)."
        if wsx_last.ok is no then
            set wsx_message to wsx_last.message
        end
        give back {ok: wsx_last.ok, iterations: wsx_index, changes: wsx_last.changes, changed: wsx_last.changed, affected: wsx_last.affected, rebuilt: wsx_last.rebuilt, skipped: wsx_last.skipped, removed: wsx_last.removed, result: wsx_last.result, snapshot: wsx_last.snapshot, cache: wsx_last.cache, message: wsx_message}
    end
    // ---- CLI -------------------------------------------------------------
    to version_impl()
        give back "app-ssg " + APP_VERSION + " (cache v" + to_text(CACHE_VERSION) + ")"
    end
    to result_error_impl(rem_message)
        give back {ok: no, pages: [], outputs: [], errors: [rem_message], message: rem_message, rebuilt: [], skipped: [], removed: [], artifacts: [], taxonomy_pages: [], taxonomies: [], dependencies: [], snapshot: [], cache: empty_cache_impl(nothing), cache_path: "", cache_message: "", cache_errors: [], cache_recovered: no, cache_source: "primary", lock_path: "", lock_stale: no}
    end
    to expand_arguments_impl(exa_arguments, exa_start)
        set exa_out to []
        set exa_i to 0
        while exa_i < length(exa_arguments)
            set exa_arg to exa_arguments[exa_i]
            set exa_expanded to no
            if exa_i >= exa_start and starts_with(exa_arg, "--") is yes then
                set exa_sep to text.index_of(exa_arg, "=")
                if exa_sep is not nothing then
                    if exa_sep > 2 then
                        set exa_out to push(exa_out, slice_safe_impl(exa_arg, 0, exa_sep))
                        set exa_out to push(exa_out, slice_safe_impl(exa_arg, exa_sep + 1, length(exa_arg) - exa_sep - 1))
                        set exa_expanded to yes
                    end
                end
            end
            if exa_expanded is no then
                set exa_out to push(exa_out, exa_arg)
            end
            set exa_i to exa_i + 1
        end
        give back exa_out
    end
    to clean_impl(cln_options)
        set cln_content to to_text_value_impl(option_get_impl(cln_options, "content_dir", DEFAULT_CONTENT_DIR))
        set cln_output to to_text_value_impl(option_get_impl(cln_options, "output_dir", DEFAULT_OUTPUT_DIR))
        set cln_write to option_get_impl(cln_options, "write", yes)
        if same_path_impl(cln_content, cln_output) is yes then
            set cln_refusal to "Refusing to clean: output directory matches content directory."
            give back {ok: no, removed: [], skipped: [], errors: [cln_refusal], message: cln_refusal}
        end
        set cln_cache_path to cache_path_impl(cln_options)
        set cln_candidates to []
        set cln_loaded to cache_load_impl(cln_cache_path)
        for each cln_entry in cln_loaded.cache.entries
            set cln_out_field to field_get_impl(cln_entry, "output_path")
            if cln_out_field.found is yes then
                set cln_candidates to append_unique_impl(cln_candidates, to_text_value_impl(cln_out_field.value))
            end
        end
        for each cln_artifact in cln_loaded.cache.artifacts
            set cln_path_field to field_get_impl(cln_artifact, "path")
            if cln_path_field.found is yes then
                set cln_candidates to append_unique_impl(cln_candidates, to_text_value_impl(cln_path_field.value))
            end
        end
        set cln_candidates to append_unique_impl(cln_candidates, to_text(path.join(cln_output, DEFAULT_FEED_PATH)))
        set cln_candidates to append_unique_impl(cln_candidates, to_text(path.join(cln_output, DEFAULT_SITEMAP_PATH)))
        set cln_feed_path to artifact_path_impl(cln_options, ["feed", "rss", "feed_path", "rss_path"], "")
        if cln_feed_path is not "" then
            set cln_candidates to append_unique_impl(cln_candidates, to_text(path.join(cln_output, cln_feed_path)))
        end
        set cln_sitemap_path to artifact_path_impl(cln_options, ["sitemap", "sitemap_path"], "")
        if cln_sitemap_path is not "" then
            set cln_candidates to append_unique_impl(cln_candidates, to_text(path.join(cln_output, cln_sitemap_path)))
        end
        set cln_lock_path to to_text_value_impl(option_get_impl(cln_options, "lock_path", ""))
        if cln_lock_path is not "" then
            set cln_candidates to append_unique_impl(cln_candidates, cln_lock_path)
        end
        set cln_candidates to append_unique_impl(cln_candidates, cln_cache_path)
        set cln_candidates to append_unique_impl(cln_candidates, cln_cache_path + CACHE_BACKUP_SUFFIX)
        set cln_candidates to append_unique_impl(cln_candidates, cln_cache_path + ".corrupt")
        set cln_candidates to append_unique_impl(cln_candidates, cln_cache_path + LOCK_SUFFIX)
        set cln_removed to []
        set cln_skipped to []
        set cln_errors to []
        for each cln_file in cln_candidates
            set cln_state_file to no
            if cln_file is cln_cache_path or cln_file is cln_cache_path + CACHE_BACKUP_SUFFIX or cln_file is cln_cache_path + ".corrupt" or cln_file is cln_cache_path + LOCK_SUFFIX then
                set cln_state_file to yes
            end
            if cln_lock_path is not "" and cln_file is cln_lock_path then
                set cln_state_file to yes
            end
            if cln_file is "" then
                set cln_skipped to push(cln_skipped, cln_file)
            else if path_within_impl(cln_file, cln_content) is yes then
                set cln_skipped to push(cln_skipped, cln_file)
            else if path_within_impl(cln_file, cln_output) is no and cln_state_file is no then
                set cln_skipped to push(cln_skipped, cln_file)
            else if files.exists(cln_file) is no then
                set cln_skipped to push(cln_skipped, cln_file)
            else if truthy_impl(cln_write) is yes then
                try
                    files.delete(cln_file)
                    set cln_removed to push(cln_removed, cln_file)
                catch cln_delete_error
                    set cln_errors to push(cln_errors, "Cannot remove " + cln_file + ": " + to_text(cln_delete_error))
                end
            else
                set cln_removed to push(cln_removed, cln_file)
            end
        end
        set cln_ok to yes
        if length(cln_errors) > 0 then
            set cln_ok to no
        end
        set cln_message to "Cleaned " + to_text(length(cln_removed)) + " file(s)."
        if truthy_impl(cln_write) is no then
            set cln_message to "Would clean " + to_text(length(cln_removed)) + " file(s)."
        end
        give back {ok: cln_ok, removed: cln_removed, skipped: cln_skipped, errors: cln_errors, message: cln_message}
    end
    to usage_impl()
        set us_lines to ["app-ssg - a static site generator with frontmatter, templates and clean HTML", "", "Usage:", "  rb run src/app-ssg.rb build [options]", "  rb run src/app-ssg.rb watch [options]", "  rb run src/app-ssg.rb render FILE [--layout FILE]", "  rb run src/app-ssg.rb clean [options]", "  rb run src/app-ssg.rb cache-status [--cache-file FILE]", "  rb run src/app-ssg.rb cache-repair [--cache-file FILE]", "  rb run src/app-ssg.rb lock-status [--lock-file FILE]", "  rb run src/app-ssg.rb version", "  rb run src/app-ssg.rb --help", "", "Build options:", "  --content DIR      Content directory (default: content)", "  --output DIR       Output directory (default: public)", "  --layout FILE      Layout template (default: layout.html)", "  --drafts           Include pages marked draft: yes", "  --dry-run          Render without writing files", "  --prune            Remove outputs for deleted sources", "  --lenient          Keep building when a content file fails", "  --site KEY=VALUE   Set a site value (repeatable)", "  --partials-dir DIR Load templates from a partials directory", "  --cache            Reuse the incremental rebuild cache", "  --cache-file FILE  Cache file (default: OUTPUT/.ssg-cache.json)", "  --cache-backup     Keep a .bak copy of the cache", "  --no-cache-backup  Do not keep a cache backup", "  --no-cache-recover Do not recover from a cache backup", "  --incremental      Alias for --cache", "  --lock             Guard the build with a lock file", "  --lock-file FILE   Lock file (default: CACHE.lock)", "  --sitemap [FILE]   Emit sitemap.xml (default) or FILE", "  --feed [FILE]      Emit feed.xml (default) or FILE", "  --rss [FILE]       Alias for --feed", "  --taxonomy [NAMES] Emit taxonomy pages for tags,categories", "  --taxonomy-dir DIR Write taxonomy pages below DIR", "  --taxonomy-flat    Write taxonomy pages as flat files", "  --artifacts        Emit taxonomy pages, feed and sitemap", "  --base-url URL     Absolute site URL used by feeds and sitemaps", "  --feed-title T     Feed channel title", "  --feed-description D Feed channel description", "", "Watch options:", "  --once             Scan and rebuild once", "  --iterations N     Number of watch scans (default: 1)", "  --interval SECONDS Delay between scans", "", "Clean options:", "  --content DIR      Protected content directory (default: content)", "  --output DIR       Output directory to clean (default: public)", "  --cache-file FILE  Cache file to remove", "  --dry-run          Report files without deleting them", "", "Options may also be written as --name=value. Markdown files may start with", "a --- frontmatter block. Templates support variables, conditionals, loops", "and includes."]
        give back join(us_lines, "\n")
    end
    to cli_error_impl(ce_message)
        give back {ok: no, output: "", message: to_text_value_impl(ce_message)}
    end
    to cli_success_impl(cs_output)
        give back {ok: yes, output: to_text_value_impl(cs_output), message: ""}
    end
    to parse_site_values_impl(psv_arguments, psv_start)
        set psv_site to map_new_impl(nothing)
        set psv_index to psv_start
        while psv_index < length(psv_arguments)
            if psv_arguments[psv_index] is "--site" and psv_index + 1 < length(psv_arguments) then
                set psv_pair to psv_arguments[psv_index + 1]
                set psv_sep to text.index_of(psv_pair, "=")
                if psv_sep is not nothing then
                    set psv_site to map_put_impl(psv_site, slice_safe_impl(psv_pair, 0, psv_sep), slice_safe_impl(psv_pair, psv_sep + 1, length(psv_pair) - psv_sep - 1))
                end
                set psv_index to psv_index + 2
            else
                set psv_index to psv_index + 1
            end
        end
        give back psv_site
    end
    to parse_number_option_impl(pno_value)
        try
            give back {ok: yes, value: to_number(pno_value), message: ""}
        catch pno_error
            give back {ok: no, value: 0, message: "Invalid numeric value: " + to_text_value_impl(pno_value)}
        end
    end
    to bool_value_impl(bv_value)
        set bv_text to lowercase(trim(to_text_value_impl(bv_value)))
        if bv_text is "yes" or bv_text is "true" or bv_text is "1" or bv_text is "on" then
            give back {found: yes, value: yes}
        end
        if bv_text is "no" or bv_text is "false" or bv_text is "0" or bv_text is "off" then
            give back {found: yes, value: no}
        end
        give back {found: no, value: yes}
    end
    to bool_flag_impl(bf_arguments, bf_index)
        if bf_index + 1 < length(bf_arguments) then
            set bf_next to bf_arguments[bf_index + 1]
            if is_text(bf_next) and starts_with(bf_next, "--") is no then
                set bf_parsed to bool_value_impl(bf_next)
                if bf_parsed.found is yes then
                    give back {value: bf_parsed.value, next: bf_index + 2}
                end
            end
        end
        give back {value: yes, next: bf_index + 1}
    end
    to combine_message_errors_impl(cme_message, cme_errors)
        set cme_out to to_text_value_impl(cme_message)
        for each cme_error in cme_errors
            set cme_text to to_text_value_impl(cme_error)
            if cme_text is not "" and cme_text is not cme_out and contains(cme_out, cme_text) is no then
                if cme_out is "" then
                    set cme_out to cme_text
                else
                    set cme_out to cme_out + " " + cme_text
                end
            end
        end
        give back cme_out
    end
    to option_requires_value_impl(orv_name)
        for each orv_item in ["--content", "--output", "--layout", "--lock-file", "--site", "--cache-file", "--cache-path", "--taxonomy-dir", "--base-url", "--feed-title", "--feed-description", "--feed-limit", "--partials-dir", "--iterations", "--interval"]
            if orv_name is orv_item then
                give back yes
            end
        end
        give back no
    end
    to missing_option_value_impl(mov_arguments, mov_start)
        set mov_i to mov_start
        while mov_i < length(mov_arguments)
            set mov_arg to mov_arguments[mov_i]
            if option_requires_value_impl(mov_arg) is yes then
                set mov_has_value to mov_i + 1 < length(mov_arguments)
                if mov_has_value is yes then
                    set mov_next to mov_arguments[mov_i + 1]
                    if is_text(mov_next) and starts_with(mov_next, "--") is yes then
                        set mov_has_value to no
                    end
                end
                if mov_has_value is no then
                    give back {ok: no, message: "Missing value for " + mov_arg}
                end
                set mov_i to mov_i + 2
            else
                set mov_i to mov_i + 1
            end
        end
        give back {ok: yes, message: ""}
    end
    to parse_build_options_impl(pbo_arguments, pbo_start)
        set pbo_arguments to expand_arguments_impl(pbo_arguments, pbo_start)
        set pbo_options to {content_dir: DEFAULT_CONTENT_DIR, output_dir: DEFAULT_OUTPUT_DIR, layout: DEFAULT_LAYOUT, write: yes, drafts: no, site: map_new_impl(nothing), cache: no, cache_path: "", incremental: no, prune: no, lenient: no, lock: no, lock_path: "", cache_backup: no, cache_recover: yes, sitemap: no, feed: no, rss: no, taxonomy: no, taxonomies: nothing, taxonomy_dir: "", taxonomy_flat: no, artifacts: no, base_url: "", feed_title: "", feed_description: "", feed_limit: 20, partials_dir: "", once: no, iterations: 1, interval: 0, follow: no}
        set pbo_missing to missing_option_value_impl(pbo_arguments, pbo_start)
        if pbo_missing.ok is no then
            give back {ok: no, options: pbo_options, message: pbo_missing.message}
        end
        set pbo_i to pbo_start
        while pbo_i < length(pbo_arguments)
            set pbo_arg to pbo_arguments[pbo_i]
            if pbo_arg is "--content" and pbo_i + 1 < length(pbo_arguments) then
                set pbo_options.content_dir to pbo_arguments[pbo_i + 1]
                set pbo_i to pbo_i + 2
            else if pbo_arg is "--output" and pbo_i + 1 < length(pbo_arguments) then
                set pbo_options.output_dir to pbo_arguments[pbo_i + 1]
                set pbo_i to pbo_i + 2
            else if pbo_arg is "--layout" and pbo_i + 1 < length(pbo_arguments) then
                set pbo_options.layout to pbo_arguments[pbo_i + 1]
                set pbo_i to pbo_i + 2
            else if pbo_arg is "--drafts" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                set pbo_options.drafts to pbo_flag.value
                set pbo_i to pbo_flag.next
            else if pbo_arg is "--dry-run" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                if pbo_flag.value is yes then
                    set pbo_options.write to no
                else
                    set pbo_options.write to yes
                end
                set pbo_i to pbo_flag.next
            else if pbo_arg is "--prune" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                set pbo_options.prune to pbo_flag.value
                set pbo_i to pbo_flag.next
            else if pbo_arg is "--lenient" or pbo_arg is "--continue-on-error" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                set pbo_options.lenient to pbo_flag.value
                set pbo_i to pbo_flag.next
            else if pbo_arg is "--strict" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                if pbo_flag.value is yes then
                    set pbo_options.lenient to no
                else
                    set pbo_options.lenient to yes
                end
                set pbo_i to pbo_flag.next
            else if pbo_arg is "--lock" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                set pbo_options.lock to pbo_flag.value
                set pbo_i to pbo_flag.next
            else if pbo_arg is "--no-lock" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                if pbo_flag.value is yes then
                    set pbo_options.lock to no
                else
                    set pbo_options.lock to yes
                end
                set pbo_i to pbo_flag.next
            else if pbo_arg is "--lock-file" and pbo_i + 1 < length(pbo_arguments) then
                set pbo_options.lock_path to pbo_arguments[pbo_i + 1]
                set pbo_options.lock to yes
                set pbo_i to pbo_i + 2
            else if pbo_arg is "--cache-backup" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                set pbo_options.cache_backup to pbo_flag.value
                set pbo_i to pbo_flag.next
            else if pbo_arg is "--no-cache-backup" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                if pbo_flag.value is yes then
                    set pbo_options.cache_backup to no
                else
                    set pbo_options.cache_backup to yes
                end
                set pbo_i to pbo_flag.next
            else if pbo_arg is "--no-cache-recover" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                if pbo_flag.value is yes then
                    set pbo_options.cache_recover to no
                else
                    set pbo_options.cache_recover to yes
                end
                set pbo_i to pbo_flag.next
            else if pbo_arg is "--site" and pbo_i + 1 < length(pbo_arguments) then
                set pbo_pair to pbo_arguments[pbo_i + 1]
                set pbo_sep to text.index_of(pbo_pair, "=")
                if pbo_sep is not nothing then
                    set pbo_options.site to map_put_impl(pbo_options.site, slice_safe_impl(pbo_pair, 0, pbo_sep), slice_safe_impl(pbo_pair, pbo_sep + 1, length(pbo_pair) - pbo_sep - 1))
                end
                set pbo_i to pbo_i + 2
            else if pbo_arg is "--cache" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                set pbo_options.cache to pbo_flag.value
                if pbo_flag.value is no then
                    set pbo_options.incremental to no
                end
                set pbo_i to pbo_flag.next
            else if pbo_arg is "--no-cache" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                if pbo_flag.value is yes then
                    set pbo_options.cache to no
                    set pbo_options.incremental to no
                else
                    set pbo_options.cache to yes
                end
                set pbo_i to pbo_flag.next
            else if (pbo_arg is "--cache-file" or pbo_arg is "--cache-path") and pbo_i + 1 < length(pbo_arguments) then
                set pbo_options.cache_path to pbo_arguments[pbo_i + 1]
                set pbo_options.cache to yes
                set pbo_i to pbo_i + 2
            else if pbo_arg is "--incremental" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                set pbo_options.incremental to pbo_flag.value
                set pbo_options.cache to pbo_flag.value
                set pbo_i to pbo_flag.next
            else if pbo_arg is "--sitemap" then
                if pbo_i + 1 < length(pbo_arguments) and starts_with(pbo_arguments[pbo_i + 1], "--") is no then
                    set pbo_bool to bool_value_impl(pbo_arguments[pbo_i + 1])
                    if pbo_bool.found is yes then
                        set pbo_options.sitemap to pbo_bool.value
                    else
                        set pbo_options.sitemap to pbo_arguments[pbo_i + 1]
                    end
                    set pbo_i to pbo_i + 2
                else
                    set pbo_options.sitemap to yes
                    set pbo_i to pbo_i + 1
                end
            else if pbo_arg is "--no-sitemap" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                if pbo_flag.value is yes then
                    set pbo_options.sitemap to no
                else
                    set pbo_options.sitemap to yes
                end
                set pbo_i to pbo_flag.next
            else if (pbo_arg is "--feed" or pbo_arg is "--rss") then
                if pbo_i + 1 < length(pbo_arguments) and starts_with(pbo_arguments[pbo_i + 1], "--") is no then
                    set pbo_bool to bool_value_impl(pbo_arguments[pbo_i + 1])
                    if pbo_bool.found is yes then
                        set pbo_options.feed to pbo_bool.value
                    else
                        set pbo_options.feed to pbo_arguments[pbo_i + 1]
                    end
                    set pbo_i to pbo_i + 2
                else
                    set pbo_options.feed to yes
                    set pbo_i to pbo_i + 1
                end
            else if pbo_arg is "--no-feed" or pbo_arg is "--no-rss" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                if pbo_flag.value is yes then
                    set pbo_options.feed to no
                    set pbo_options.rss to no
                else
                    set pbo_options.feed to yes
                    set pbo_options.rss to yes
                end
                set pbo_i to pbo_flag.next
            else if pbo_arg is "--taxonomy" or pbo_arg is "--taxonomies" then
                if pbo_i + 1 < length(pbo_arguments) and starts_with(pbo_arguments[pbo_i + 1], "--") is no then
                    set pbo_bool to bool_value_impl(pbo_arguments[pbo_i + 1])
                    if pbo_bool.found is yes then
                        set pbo_options.taxonomy to pbo_bool.value
                        if pbo_bool.value is no then
                            set pbo_options.taxonomies to nothing
                        end
                    else
                        set pbo_options.taxonomy to yes
                        set pbo_options.taxonomies to pbo_arguments[pbo_i + 1]
                    end
                    set pbo_i to pbo_i + 2
                else
                    set pbo_options.taxonomy to yes
                    set pbo_i to pbo_i + 1
                end
            else if pbo_arg is "--no-taxonomy" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                if pbo_flag.value is yes then
                    set pbo_options.taxonomy to no
                    set pbo_options.taxonomies to nothing
                else
                    set pbo_options.taxonomy to yes
                end
                set pbo_i to pbo_flag.next
            else if pbo_arg is "--taxonomy-dir" and pbo_i + 1 < length(pbo_arguments) then
                set pbo_options.taxonomy_dir to pbo_arguments[pbo_i + 1]
                set pbo_options.taxonomy to yes
                set pbo_i to pbo_i + 2
            else if pbo_arg is "--taxonomy-flat" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                set pbo_options.taxonomy_flat to pbo_flag.value
                if pbo_flag.value is yes then
                    set pbo_options.taxonomy to yes
                end
                set pbo_i to pbo_flag.next
            else if pbo_arg is "--artifacts" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                set pbo_options.artifacts to pbo_flag.value
                set pbo_i to pbo_flag.next
            else if pbo_arg is "--base-url" and pbo_i + 1 < length(pbo_arguments) then
                set pbo_options.base_url to pbo_arguments[pbo_i + 1]
                set pbo_i to pbo_i + 2
            else if pbo_arg is "--feed-title" and pbo_i + 1 < length(pbo_arguments) then
                set pbo_options.feed_title to pbo_arguments[pbo_i + 1]
                set pbo_i to pbo_i + 2
            else if pbo_arg is "--feed-description" and pbo_i + 1 < length(pbo_arguments) then
                set pbo_options.feed_description to pbo_arguments[pbo_i + 1]
                set pbo_i to pbo_i + 2
            else if pbo_arg is "--feed-limit" and pbo_i + 1 < length(pbo_arguments) then
                set pbo_number to parse_number_option_impl(pbo_arguments[pbo_i + 1])
                if pbo_number.ok is no then
                    give back {ok: no, options: pbo_options, message: pbo_number.message}
                end
                set pbo_options.feed_limit to pbo_number.value
                set pbo_i to pbo_i + 2
            else if pbo_arg is "--partials-dir" and pbo_i + 1 < length(pbo_arguments) then
                set pbo_options.partials_dir to pbo_arguments[pbo_i + 1]
                set pbo_i to pbo_i + 2
            else if pbo_arg is "--once" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                set pbo_options.once to pbo_flag.value
                set pbo_i to pbo_flag.next
            else if pbo_arg is "--iterations" and pbo_i + 1 < length(pbo_arguments) then
                set pbo_number to parse_number_option_impl(pbo_arguments[pbo_i + 1])
                if pbo_number.ok is no then
                    give back {ok: no, options: pbo_options, message: pbo_number.message}
                end
                set pbo_options.iterations to pbo_number.value
                set pbo_i to pbo_i + 2
            else if pbo_arg is "--interval" and pbo_i + 1 < length(pbo_arguments) then
                set pbo_number to parse_number_option_impl(pbo_arguments[pbo_i + 1])
                if pbo_number.ok is no then
                    give back {ok: no, options: pbo_options, message: pbo_number.message}
                end
                set pbo_options.interval to pbo_number.value
                set pbo_i to pbo_i + 2
            else if pbo_arg is "--follow" or pbo_arg is "--watch" then
                set pbo_flag to bool_flag_impl(pbo_arguments, pbo_i)
                set pbo_options.follow to pbo_flag.value
                set pbo_i to pbo_flag.next
            else
                give back {ok: no, options: pbo_options, message: "Unknown build option: " + pbo_arg}
            end
        end
        give back {ok: yes, options: pbo_options, message: ""}
    end
    to run_command_impl(rc_arguments)
        set rc_arguments to expand_arguments_impl(rc_arguments, 1)
        if length(rc_arguments) is 0 then
            give back cli_error_impl("No command. Try 'help'.")
        end
        set rc_command to lowercase(rc_arguments[0])
        if rc_command is "help" or rc_command is "--help" or rc_command is "-h" then
            give back cli_success_impl(usage_impl())
        end
        if rc_command is "version" or rc_command is "--version" or rc_command is "-v" then
            give back cli_success_impl(version_impl())
        end
        set rc_help_requested to no
        for each rc_arg in rc_arguments
            if rc_arg is "--help" or rc_arg is "-h" then
                set rc_help_requested to yes
            end
        end
        if rc_help_requested is yes then
            give back cli_success_impl(usage_impl())
        end
        if rc_command is "cache-status" or rc_command is "cache-check" then
            set rc_cache_parsed to parse_build_options_impl(rc_arguments, 1)
            if rc_cache_parsed.ok is no then
                give back cli_error_impl(rc_cache_parsed.message)
            end
            set rc_health to cache_health_impl(cache_path_impl(rc_cache_parsed.options))
            set rc_health_message to "Cache " + rc_health.status + ": " + to_text(rc_health.entries) + " entr(ies), " + to_text(rc_health.artifacts) + " artifact(s), " + to_text(rc_health.sources) + " source(s)."
            if rc_health.recoverable is yes then
                set rc_health_message to rc_health_message + " Backup recovery is available."
            end
            give back cli_success_impl(rc_health_message)
        end
        if rc_command is "cache-repair" then
            set rc_repair_parsed to parse_build_options_impl(rc_arguments, 1)
            if rc_repair_parsed.ok is no then
                give back cli_error_impl(rc_repair_parsed.message)
            end
            set rc_repaired to cache_repair_impl(cache_path_impl(rc_repair_parsed.options))
            if rc_repaired.ok is no then
                give back cli_error_impl(rc_repaired.message)
            end
            give back cli_success_impl(rc_repaired.message)
        end
        if rc_command is "lock-status" or rc_command is "lock-check" then
            set rc_lock_parsed to parse_build_options_impl(rc_arguments, 1)
            if rc_lock_parsed.ok is no then
                give back cli_error_impl(rc_lock_parsed.message)
            end
            set rc_lock_path to cache_lock_path_impl(rc_lock_parsed.options)
            set rc_lock_state to lock_status_impl(rc_lock_path)
            set rc_lock_word to "free"
            if rc_lock_state.held is yes then
                set rc_lock_word to "held"
            else if rc_lock_state.stale is yes then
                set rc_lock_word to "stale"
            end
            set rc_lock_message to "Lock " + rc_lock_word + ": " + rc_lock_path
            if rc_lock_state.pid > 0 then
                set rc_lock_message to rc_lock_message + " (pid " + to_text(rc_lock_state.pid) + ")"
            end
            give back cli_success_impl(rc_lock_message)
        end
        if rc_command is "clean" then
            set rc_clean_parsed to parse_build_options_impl(rc_arguments, 1)
            if rc_clean_parsed.ok is no then
                give back cli_error_impl(rc_clean_parsed.message)
            end
            set rc_cleaned to clean_impl(rc_clean_parsed.options)
            if rc_cleaned.ok is no then
                give back cli_error_impl(combine_message_errors_impl(rc_cleaned.message, rc_cleaned.errors))
            end
            give back cli_success_impl(rc_cleaned.message)
        end
        if rc_command is "build" then
            set rc_parsed to parse_build_options_impl(rc_arguments, 1)
            if rc_parsed.ok is no then
                give back cli_error_impl(rc_parsed.message)
            end
            set rc_built to build_site(rc_parsed.options)
            if rc_built.ok is no then
                give back cli_error_impl(combine_message_errors_impl(rc_built.message, rc_built.errors))
            end
            give back cli_success_impl(rc_built.message)
        end
        if rc_command is "watch" then
            set rc_parsed to parse_build_options_impl(rc_arguments, 1)
            if rc_parsed.ok is no then
                give back cli_error_impl(rc_parsed.message)
            end
            set rc_watch_options to rc_parsed.options
            set rc_watch_options.cache to yes
            set rc_watched to watch_site_impl(rc_watch_options)
            if rc_watched.ok is no then
                give back cli_error_impl(rc_watched.message)
            end
            give back cli_success_impl(rc_watched.message)
        end
        if rc_command is "render" then
            if length(rc_arguments) < 2 then
                give back cli_error_impl("render needs a file path.")
            end
            set rc_path to rc_arguments[1]
            set rc_layout to ""
            set rc_i to 2
            while rc_i < length(rc_arguments)
                if rc_arguments[rc_i] is "--layout" then
                    if rc_i + 1 < length(rc_arguments) then
                        set rc_layout to rc_arguments[rc_i + 1]
                        set rc_i to rc_i + 2
                    else
                        give back cli_error_impl("Missing value for --layout")
                    end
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
                if rc_layout_read.source is "" then
                    give back cli_success_impl(rc_html)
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
    to slice_safe(ss_value, ss_start, ss_count)
        give back slice_safe_impl(ss_value, ss_start, ss_count)
    end
    to list_at_safe(las_items, las_index)
        give back list_at_safe_impl(las_items, las_index)
    end
    to delim_closeable(dc_value)
        give back delim_closeable_impl(dc_value)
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
        set bsw_lock_on to option_get_impl(bs_options, "lock", no)
        if truthy_impl(bsw_lock_on) is no then
            give back build_site_impl(bs_options)
        end
        set bsw_lock_path to cache_lock_path_impl(bs_options)
        set bsw_lock_pid to current_pid_impl()
        set bsw_lock_session to lock_session_impl()
        set bsw_lock_acquired to acquire_lock_impl(bsw_lock_path, bsw_lock_pid, bsw_lock_session)
        if bsw_lock_acquired.ok is no then
            set bsw_failure to result_error_impl(bsw_lock_acquired.message)
            set bsw_failure.lock_path to bsw_lock_path
            give back bsw_failure
        end
        set bsw_built to build_site_impl(bs_options)
        set bsw_released to release_lock_session_impl(bsw_lock_path, bsw_lock_pid, bsw_lock_session)
        set bsw_built.lock_path to bsw_lock_path
        set bsw_built.lock_stale to bsw_lock_acquired.stale
        if bsw_released.ok is no then
            set bsw_built.ok to no
            set bsw_built.errors to push(bsw_built.errors, bsw_released.message)
            set bsw_built.message to "Built with errors."
        end
        give back bsw_built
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
    to options_base_url(obr_options)
        give back options_base_url_impl(obr_options)
    end
    to compare_text(ct_left, ct_right)
        give back compare_text_impl(ct_left, ct_right)
    end
    to page_sort_compare(psc_left, psc_right)
        give back page_sort_compare_impl(psc_left, psc_right)
    end
    to taxonomy_add_page(tap_terms, tap_name, tap_label, tap_slug, tap_page)
        give back taxonomy_add_page_impl(tap_terms, tap_name, tap_label, tap_slug, tap_page)
    end
    to path_parent_exists(ppo_path)
        give back path_parent_exists_impl(ppo_path)
    end
    to template_include_names(tin_source, tin_partials, tin_seen)
        give back template_include_names_impl(tin_source, tin_partials, tin_seen)
    end
    to page_dependencies(pdp_source, pdp_layout_path, pdp_layout_source, pdp_partials, pdp_partial_files)
        give back page_dependencies_impl(pdp_source, pdp_layout_path, pdp_layout_source, pdp_partials, pdp_partial_files)
    end
    to taxonomy_layout_source(tls_options)
        give back taxonomy_layout_source_impl(tls_options)
    end
    to render_taxonomy_builtin_index(tbi_name, tbi_terms, tbi_options)
        give back render_taxonomy_builtin_index_impl(tbi_name, tbi_terms, tbi_options)
    end
    to render_taxonomy_builtin_term(tbt_name, tbt_term)
        give back render_taxonomy_builtin_term_impl(tbt_name, tbt_term)
    end
    to taxonomy_render_page(trp_options, trp_name, trp_term, trp_slug, trp_output, trp_url, trp_pages, trp_terms, trp_builtin, trp_site, trp_is_index)
        give back taxonomy_render_page_impl(trp_options, trp_name, trp_term, trp_slug, trp_output, trp_url, trp_pages, trp_terms, trp_builtin, trp_site, trp_is_index)
    end
    to number_value(nv_value, nv_default)
        give back number_value_impl(nv_value, nv_default)
    end
    to feed_page_summary(fps_page)
        give back feed_page_summary_impl(fps_page)
    end
    to cache_put_entry(cpe_entries, cpe_entry)
        give back cache_put_entry_impl(cpe_entries, cpe_entry)
    end
    to cache_remove_entry(cre_entries, cre_source)
        give back cache_remove_entry_impl(cre_entries, cre_source)
    end
    to cache_artifact_find(caa_artifacts, caa_path)
        give back cache_artifact_find_impl(caa_artifacts, caa_path)
    end
    to cache_artifact_put(cap_artifacts, cap_path, cap_hash)
        give back cache_artifact_put_impl(cap_artifacts, cap_path, cap_hash)
    end
    to partial_file(pfi_name)
        give back partial_file_impl(pfi_name)
    end
    to snapshot_entry(sne_path, sne_hash, sne_kind)
        give back snapshot_entry_impl(sne_path, sne_hash, sne_kind)
    end
    to snapshot_put(snp_entries, snp_path, snp_hash, snp_kind)
        give back snapshot_put_impl(snp_entries, snp_path, snp_hash, snp_kind)
    end
    to file_hash_or_missing(fhm_path)
        give back file_hash_or_missing_impl(fhm_path)
    end
    to artifact_enabled(are_options, are_name)
        give back artifact_enabled_impl(are_options, are_name)
    end
    to artifact_path(arp_options, arp_names, arp_default)
        give back artifact_path_impl(arp_options, arp_names, arp_default)
    end
    to options_with(ow_options, ow_key, ow_value)
        give back options_with_impl(ow_options, ow_key, ow_value)
    end
    to changes_paths(chp_changes)
        give back changes_paths_impl(chp_changes)
    end
    to canonical_value(cvv_value)
        give back canonical_value_impl(cvv_value)
    end
    to xml_escape(xee_value)
        give back xml_escape_impl(xee_value)
    end
    to html_to_text(h2t_value)
        give back html_to_text_impl(h2t_value)
    end
    to truncate_text(tru_value, tru_limit)
        give back truncate_text_impl(tru_value, tru_limit)
    end
    to date_iso(dti_value)
        give back date_iso_impl(dti_value)
    end
    to date_rfc822(drf_value)
        give back date_rfc822_impl(drf_value)
    end
    to url_absolute(uab_base, uab_path)
        give back url_absolute_impl(uab_base, uab_path)
    end
    to sort_pages_recent(spr_pages)
        give back sort_pages_recent_impl(spr_pages)
    end
    to append_unique(apu_items, apu_value)
        give back append_unique_impl(apu_items, apu_value)
    end
    to taxonomy_names(txn_options)
        give back taxonomy_names_impl(txn_options)
    end
    to taxonomy_values(txv_page, txv_name)
        give back taxonomy_values_impl(txv_page, txv_name)
    end
    to collect_taxonomies(tcl_pages, tcl_options)
        give back collect_taxonomies_impl(tcl_pages, tcl_options)
    end
    to build_taxonomies(tcl_pages, tcl_options)
        give back collect_taxonomies_impl(tcl_pages, tcl_options)
    end
    to taxonomy_output_path(tno_name, tno_slug, tno_options, tno_is_index)
        give back taxonomy_output_path_impl(tno_name, tno_slug, tno_options, tno_is_index)
    end
    to taxonomy_url_for_output(tuo_output)
        give back taxonomy_url_for_output_impl(tuo_output)
    end
    to build_taxonomy_pages(btp_pages, btp_options)
        give back build_taxonomy_pages_impl(btp_pages, btp_options)
    end
    to render_taxonomy_index(tbi_name, tbi_terms, tbi_options)
        give back render_taxonomy_builtin_index_impl(tbi_name, tbi_terms, tbi_options)
    end
    to render_taxonomy_term(tbt_name, tbt_term)
        give back render_taxonomy_builtin_term_impl(tbt_name, tbt_term)
    end
    to render_feed(rfx_pages, rfx_options)
        give back render_feed_impl(rfx_pages, rfx_options)
    end
    to render_rss(rfx_pages, rfx_options)
        give back render_feed_impl(rfx_pages, rfx_options)
    end
    to build_feed(rfx_pages, rfx_options)
        give back render_feed_impl(rfx_pages, rfx_options)
    end
    to build_rss(rfx_pages, rfx_options)
        give back render_feed_impl(rfx_pages, rfx_options)
    end
    to render_sitemap(rsx_pages, rsx_options)
        give back render_sitemap_impl(rsx_pages, rsx_options)
    end
    to build_sitemap(rsx_pages, rsx_options)
        give back render_sitemap_impl(rsx_pages, rsx_options)
    end
    to empty_cache(ecx_value)
        give back empty_cache_impl(ecx_value)
    end
    to cache_enabled(cea_options)
        give back cache_enabled_impl(cea_options)
    end
    to cache_path(cbp_options)
        give back cache_path_impl(cbp_options)
    end
    to cache_load(clp_path)
        give back cache_load_impl(clp_path)
    end
    to cache_save(cas_path, cas_cache)
        // Persisted caches are always sealed so a later load can detect byte
        // level tampering or a partially written file. Sealing is idempotent,
        // so callers that already sealed their cache are unaffected.
        give back cache_save_impl(cas_path, cache_seal_impl(cas_cache))
    end
    to cache_find(caf_cache, caf_source)
        give back cache_find_impl(caf_cache, caf_source)
    end
    to page_fingerprint(pfg_source_hash, pfg_layout_key, pfg_layout_hash, pfg_partials_hash, pfg_site_hash, pfg_summaries_hash, pfg_flags)
        give back page_fingerprint_impl(pfg_source_hash, pfg_layout_key, pfg_layout_hash, pfg_partials_hash, pfg_site_hash, pfg_summaries_hash, pfg_flags)
    end
    to collect_watch_snapshot(cws_options)
        give back collect_watch_snapshot_impl(cws_options)
    end
    to snapshot_compare(snc_old, snc_new)
        give back snapshot_compare_impl(snc_old, snc_new)
    end
    to snapshot_find(snf_snapshot, snf_path)
        give back snapshot_find_impl(snf_snapshot, snf_path)
    end
    to watch_tick(wt_options, wt_state)
        give back watch_tick_impl(wt_options, wt_state)
    end
    to watch_once(wt_options, wt_state)
        give back watch_tick_impl(wt_options, wt_state)
    end
    to watch_site(wt_options)
        give back watch_site_impl(wt_options)
    end
    to affected_sources(afs_changes, afs_dependencies)
        give back affected_sources_impl(afs_changes, afs_dependencies)
    end
    to write_artifact(waf_path, waf_content, waf_write, waf_artifacts)
        give back write_artifact_impl(waf_path, waf_content, waf_write, waf_artifacts)
    end
    to emit_artifacts(eaf_pages, eaf_options, eaf_output_dir, eaf_write, eaf_cache)
        give back emit_artifacts_impl(eaf_pages, eaf_options, eaf_output_dir, eaf_write, eaf_cache)
    end
    to load_partials_dir(lpd_dir, lpd_base)
        give back load_partials_dir_impl(lpd_dir, lpd_base)
    end
    to collect_all_files(cafile_dir)
        give back collect_all_files_impl(cafile_dir)
    end
    to parse_build_options(pbo_arguments, pbo_start)
        give back parse_build_options_impl(pbo_arguments, pbo_start)
    end
    to build_site_incremental(bsi_options)
        set bsi_map to normalize_context_impl(bsi_options)
        set bsi_map to map_put_impl(bsi_map, "cache", yes)
        give back build_site(bsi_map)
    end
    to build_site_cached(bsi_options)
        set bsi_map to normalize_context_impl(bsi_options)
        set bsi_map to map_put_impl(bsi_map, "cache", yes)
        give back build_site(bsi_map)
    end
    to version()
        give back version_impl()
    end
    to clean(cln_options)
        give back clean_impl(cln_options)
    end
    to expand_arguments(exa_arguments, exa_start)
        give back expand_arguments_impl(exa_arguments, exa_start)
    end
    to write_file_atomic(wfa_path, wfa_content)
        give back write_file_atomic_impl(wfa_path, wfa_content)
    end
    to output_path_safe(ops_value)
        give back output_path_safe_impl(ops_value)
    end
    to same_path(smp_left, smp_right)
        give back same_path_impl(smp_left, smp_right)
    end
    to path_within(pwi_child, pwi_parent)
        give back path_within_impl(pwi_child, pwi_parent)
    end
    to current_pid()
        give back current_pid_impl()
    end
    to pid_alive(pa_pid)
        give back pid_alive_impl(pa_pid)
    end
    to cache_checksum(ccs_cache)
        give back cache_checksum_impl(ccs_cache)
    end
    to cache_seal(csl_cache)
        give back cache_seal_impl(csl_cache)
    end
    to cache_validate(cav_cache)
        give back cache_validate_impl(cav_cache)
    end
    to cache_backup_path(cbp_value)
        give back cache_backup_path_impl(cbp_value)
    end
    to cache_backup(cbk_path)
        give back cache_backup_impl(cbk_path)
    end
    to cache_load_with_recovery(clr_path)
        give back cache_load_with_recovery_impl(clr_path)
    end
    to cache_save_with_backup(csb_path, csb_cache)
        give back cache_save_with_backup_impl(csb_path, csb_cache)
    end
    to cache_lock_path(ascl_options)
        give back cache_lock_path_impl(ascl_options)
    end
    to lock_session()
        give back lock_session_impl()
    end
    to lock_read(aslr_path)
        give back lock_read_impl(aslr_path)
    end
    to lock_status(aslt_path)
        give back lock_status_impl(aslt_path)
    end
    to acquire_lock(asal_path, asal_pid, asal_session)
        give back acquire_lock_impl(asal_path, asal_pid, asal_session)
    end
    to release_lock(asrl_path, asrl_pid)
        give back release_lock_impl(asrl_path, asrl_pid)
    end
    to release_lock_session(lkrel_path, lkrel_pid, lkrel_session)
        give back release_lock_session_impl(lkrel_path, lkrel_pid, lkrel_session)
    end
    to lock_refresh(lkref_path, lkref_pid, lkref_session)
        give back lock_refresh_impl(lkref_path, lkref_pid, lkref_session)
    end
    to cache_health(chh_path)
        give back cache_health_impl(chh_path)
    end
    to cache_quarantine(cqu_path)
        give back cache_quarantine_impl(cqu_path)
    end
    to cache_repair(crep_path)
        give back cache_repair_impl(crep_path)
    end
    to page_excerpt(pex_body)
        give back page_excerpt_impl(pex_body)
    end
    to word_count(pwc_value)
        give back count_words_impl(pwc_value)
    end
    export all
end
AppSsg.main(sys.argv())
