// app-markdown: a pure Redblue CommonMark-style parser and HTML emitter.
//
// The parser works in two stages. Block parsing turns the source text into a
// list of block records and collects link reference definitions. Inline
// parsing then turns each block's raw text into inline records, and the
// emitter renders those records as deterministic HTML.
module AppMarkdown

    constant PUNCTUATION to "!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~"
    constant BLOCK_TAGS to "address,article,aside,base,basefont,blockquote,body,caption,center,col,colgroup,dd,details,dialog,dir,div,dl,dt,fieldset,figcaption,figure,footer,form,frame,frameset,h1,h2,h3,h4,h5,h6,head,header,hr,html,iframe,legend,li,link,main,menu,menuitem,nav,noframes,ol,optgroup,option,p,param,pre,script,section,source,style,summary,table,tbody,td,textarea,tfoot,th,thead,title,tr,track,ul"

    // Redblue stores each function's `set` names in one shared namespace, so a
    // recursive call would overwrite its caller's working variables.  These
    // module-level stacks hold a suspended caller's state while it recurses.
    set md_block_frames to []
    set md_list_frames to []
    set md_inline_frames to []
    set md_finalize_frames to []
    set md_plain_frames to []
    set md_emit_frames to []
    set md_render_blocks_frames to []
    set md_render_list_frames to []

    // ---- Small text and list helpers -------------------------------------
    to char_at(md1_value, md1_index)
        if md1_index < 0 or md1_index >= length(md1_value) then
            give back ""
        end
        give back text.slice(md1_value, md1_index, 1)
    end

    to repeat_text(md2_value, md2_count)
        set md2_out to ""
        set md2_i to 0
        while md2_i < md2_count
            set md2_out to md2_out + md2_value
            set md2_i to md2_i + 1
        end
        give back md2_out
    end

    to count_run(md3_value, md3_start, md3_marker)
        set md3_i to md3_start
        while md3_i < length(md3_value) and char_at(md3_value, md3_i) is md3_marker
            set md3_i to md3_i + 1
        end
        give back md3_i - md3_start
    end

    to count_digits(md4_value, md4_start)
        set md4_i to md4_start
        while md4_i < length(md4_value) and is_digit_char(char_at(md4_value, md4_i)) is yes
            set md4_i to md4_i + 1
        end
        give back md4_i - md4_start
    end

    to is_digit_char(md5_value)
        give back length(md5_value) is 1 and text.index_of("0123456789", md5_value) is not nothing
    end

    to is_hex_digit_char(md6_value)
        set md6_lowered to lowercase(md6_value)
        give back length(md6_value) is 1 and text.index_of("0123456789abcdef", md6_lowered) is not nothing
    end

    to is_letter_char(md7_value)
        if length(md7_value) is not 1 then
            give back no
        end
        set md7_lowered to lowercase(md7_value)
        if md7_lowered is " " then
            give back no
        end
        set md7_upper to uppercase(md7_value)
        give back md7_lowered is not md7_upper
    end

    to is_space_char(md8_value)
        if md8_value is "" then
            give back yes
        end
        give back md8_value is " " or md8_value is "\t" or md8_value is "\n" or md8_value is "\r"
    end

    to is_punctuation_char(md9_value)
        if md9_value is "" then
            give back no
        end
        give back text.index_of(PUNCTUATION, md9_value) is not nothing
    end

    to is_blank(md10_value)
        give back trim(md10_value) is ""
    end

    to leading_spaces(md11_value)
        set md11_i to 0
        while md11_i < length(md11_value) and char_at(md11_value, md11_i) is " "
            set md11_i to md11_i + 1
        end
        give back md11_i
    end

    to strip_up_to(md12_value, md12_count)
        set md12_i to 0
        while md12_i < md12_count and md12_i < length(md12_value) and char_at(md12_value, md12_i) is " "
            set md12_i to md12_i + 1
        end
        give back text.slice(md12_value, md12_i, length(md12_value) - md12_i)
    end

    to strip_paragraph_indent(md13_value)
        give back strip_up_to(md13_value, 3)
    end

    to trim_trailing_spaces(md14_value)
        set md14_end_index to length(md14_value)
        while md14_end_index > 0 and char_at(md14_value, md14_end_index - 1) is " "
            set md14_end_index to md14_end_index - 1
        end
        give back text.slice(md14_value, 0, md14_end_index)
    end

    to list_slice(md15_items, md15_start, md15_count)
        set md15_out to []
        set md15_i to md15_start
        set md15_stop to md15_start + md15_count
        while md15_i < md15_stop and md15_i < length(md15_items)
            set md15_out to push(md15_out, md15_items[md15_i])
            set md15_i to md15_i + 1
        end
        give back md15_out
    end

    to list_drop_last(md16_items)
        if length(md16_items) is 0 then
            give back []
        end
        give back list_slice(md16_items, 0, length(md16_items) - 1)
    end

    to push_text_node(md17_tokens, md17_value)
        if md17_value is "" then
            give back md17_tokens
        end
        if length(md17_tokens) is 0 then
            give back push(md17_tokens, {kind: "text", value: md17_value})
        end
        set md17_last to md17_tokens[length(md17_tokens) - 1]
        if md17_last.kind is "text" then
            set md17_out to []
            set md17_i to 0
            while md17_i < length(md17_tokens)
                if md17_i is length(md17_tokens) - 1 then
                    set md17_out to push(md17_out, {kind: "text", value: md17_last.value + md17_value})
                else
                    set md17_out to push(md17_out, md17_tokens[md17_i])
                end
                set md17_i to md17_i + 1
            end
            give back md17_out
        end
        give back push(md17_tokens, {kind: "text", value: md17_value})
    end

    // ---- Entity handling --------------------------------------------------
    to codepoint_text(md18_code)
        set md18_point to md18_code
        if md18_point < 0 or md18_point > 1114111 or (md18_point >= 55296 and md18_point <= 57343) then
            set md18_point to 65533
        end
        if md18_point < 128 then
            give back bytes.text([md18_point])
        end
        if md18_point < 2048 then
            set md18_b1 to 192 + floor(md18_point / 64)
            set md18_b2 to 128 + md18_point % 64
            give back bytes.text([md18_b1, md18_b2])
        end
        if md18_point < 65536 then
            set md18_b1 to 224 + floor(md18_point / 4096)
            set md18_b2 to 128 + floor(md18_point / 64) % 64
            set md18_b3 to 128 + md18_point % 64
            give back bytes.text([md18_b1, md18_b2, md18_b3])
        end
        set md18_b1 to 240 + floor(md18_point / 262144)
        set md18_b2 to 128 + floor(md18_point / 4096) % 64
        set md18_b3 to 128 + floor(md18_point / 64) % 64
        set md18_b4 to 128 + md18_point % 64
        give back bytes.text([md18_b1, md18_b2, md18_b3, md18_b4])
    end

    to hex_value(md19_value)
        set md19_lowered to lowercase(md19_value)
        set md19_digits to "0123456789abcdef"
        set md19_index to text.index_of(md19_digits, md19_lowered)
        if md19_index is nothing then
            give back 0
        end
        give back md19_index
    end

    to hex_to_number(md20_value)
        set md20_total to 0
        set md20_i to 0
        while md20_i < length(md20_value)
            set md20_total to md20_total * 16 + hex_value(char_at(md20_value, md20_i))
            set md20_i to md20_i + 1
        end
        give back md20_total
    end

    to lookup_entity(md21_name)
        if md21_name is "amp" then
            give back "&"
        end
        if md21_name is "lt" then
            give back "<"
        end
        if md21_name is "gt" then
            give back ">"
        end
        if md21_name is "quot" then
            give back "\""
        end
        if md21_name is "apos" then
            give back "'"
        end
        if md21_name is "nbsp" then
            give back "\u00A0"
        end
        if md21_name is "copy" then
            give back "\u00A9"
        end
        if md21_name is "reg" then
            give back "\u00AE"
        end
        if md21_name is "trade" then
            give back "\u2122"
        end
        if md21_name is "hellip" then
            give back "\u2026"
        end
        if md21_name is "mdash" then
            give back "\u2014"
        end
        if md21_name is "ndash" then
            give back "\u2013"
        end
        if md21_name is "lsquo" then
            give back "\u2018"
        end
        if md21_name is "rsquo" then
            give back "\u2019"
        end
        if md21_name is "ldquo" then
            give back "\u201C"
        end
        if md21_name is "rdquo" then
            give back "\u201D"
        end
        if md21_name is "bull" then
            give back "\u2022"
        end
        if md21_name is "middot" then
            give back "\u00B7"
        end
        if md21_name is "deg" then
            give back "\u00B0"
        end
        if md21_name is "plusmn" then
            give back "\u00B1"
        end
        if md21_name is "times" then
            give back "\u00D7"
        end
        if md21_name is "divide" then
            give back "\u00F7"
        end
        if md21_name is "frac12" then
            give back "\u00BD"
        end
        if md21_name is "frac14" then
            give back "\u00BC"
        end
        if md21_name is "frac34" then
            give back "\u00BE"
        end
        if md21_name is "sup2" then
            give back "\u00B2"
        end
        if md21_name is "sup3" then
            give back "\u00B3"
        end
        if md21_name is "micro" then
            give back "\u00B5"
        end
        if md21_name is "para" then
            give back "\u00B6"
        end
        if md21_name is "sect" then
            give back "\u00A7"
        end
        if md21_name is "euro" then
            give back "\u20AC"
        end
        if md21_name is "pound" then
            give back "\u00A3"
        end
        if md21_name is "yen" then
            give back "\u00A5"
        end
        if md21_name is "cent" then
            give back "\u00A2"
        end
        if md21_name is "larr" then
            give back "\u2190"
        end
        if md21_name is "rarr" then
            give back "\u2192"
        end
        if md21_name is "uarr" then
            give back "\u2191"
        end
        if md21_name is "darr" then
            give back "\u2193"
        end
        if md21_name is "harr" then
            give back "\u2194"
        end
        if md21_name is "ne" then
            give back "\u2260"
        end
        if md21_name is "le" then
            give back "\u2264"
        end
        if md21_name is "ge" then
            give back "\u2265"
        end
        if md21_name is "infin" then
            give back "\u221E"
        end
        if md21_name is "sum" then
            give back "\u2211"
        end
        if md21_name is "prod" then
            give back "\u220F"
        end
        if md21_name is "radic" then
            give back "\u221A"
        end
        if md21_name is "int" then
            give back "\u222B"
        end
        if md21_name is "part" then
            give back "\u2202"
        end
        if md21_name is "forall" then
            give back "\u2200"
        end
        if md21_name is "exist" then
            give back "\u2203"
        end
        if md21_name is "empty" then
            give back "\u2205"
        end
        if md21_name is "isin" then
            give back "\u2208"
        end
        if md21_name is "notin" then
            give back "\u2209"
        end
        if md21_name is "and" then
            give back "\u2227"
        end
        if md21_name is "or" then
            give back "\u2228"
        end
        if md21_name is "cap" then
            give back "\u2229"
        end
        if md21_name is "cup" then
            give back "\u222A"
        end
        if md21_name is "sub" then
            give back "\u2282"
        end
        if md21_name is "sup" then
            give back "\u2283"
        end
        if md21_name is "sube" then
            give back "\u2286"
        end
        if md21_name is "supe" then
            give back "\u2287"
        end
        if md21_name is "oplus" then
            give back "\u2295"
        end
        if md21_name is "otimes" then
            give back "\u2297"
        end
        if md21_name is "perp" then
            give back "\u22A5"
        end
        if md21_name is "ang" then
            give back "\u2220"
        end
        if md21_name is "sim" then
            give back "\u223C"
        end
        if md21_name is "cong" then
            give back "\u2245"
        end
        if md21_name is "alpha" then
            give back "\u03B1"
        end
        if md21_name is "beta" then
            give back "\u03B2"
        end
        if md21_name is "gamma" then
            give back "\u03B3"
        end
        if md21_name is "delta" then
            give back "\u03B4"
        end
        if md21_name is "pi" then
            give back "\u03C0"
        end
        if md21_name is "sigma" then
            give back "\u03C3"
        end
        if md21_name is "omega" then
            give back "\u03C9"
        end
        if md21_name is "Alpha" then
            give back "\u0391"
        end
        if md21_name is "Beta" then
            give back "\u0392"
        end
        if md21_name is "Gamma" then
            give back "\u0393"
        end
        if md21_name is "Delta" then
            give back "\u0394"
        end
        if md21_name is "Pi" then
            give back "\u03A0"
        end
        if md21_name is "Sigma" then
            give back "\u03A3"
        end
        if md21_name is "Omega" then
            give back "\u03A9"
        end
        give back nothing
    end

    to parse_entity(md22_value, md22_start)
        set md22_i to md22_start + 1
        while md22_i < length(md22_value) and md22_i < md22_start + 33 and char_at(md22_value, md22_i) is not ";"
            set md22_i to md22_i + 1
        end
        if md22_i >= length(md22_value) or char_at(md22_value, md22_i) is not ";" then
            give back {ok: no, value: "", next: md22_start}
        end
        set md22_body to text.slice(md22_value, md22_start + 1, md22_i - md22_start - 1)
        if md22_body is "" then
            give back {ok: no, value: "", next: md22_start}
        end
        if starts_with(md22_body, "#x") or starts_with(md22_body, "#X") then
            set md22_digits to text.slice(md22_body, 2, length(md22_body) - 2)
            if md22_digits is "" then
                give back {ok: no, value: "", next: md22_start}
            end
            set md22_k to 0
            while md22_k < length(md22_digits)
                if is_hex_digit_char(char_at(md22_digits, md22_k)) is no then
                    give back {ok: no, value: "", next: md22_start}
                end
                set md22_k to md22_k + 1
            end
            give back {ok: yes, value: codepoint_text(hex_to_number(md22_digits)), next: md22_i + 1}
        end
        if starts_with(md22_body, "#") then
            set md22_digits to text.slice(md22_body, 1, length(md22_body) - 1)
            if md22_digits is "" then
                give back {ok: no, value: "", next: md22_start}
            end
            set md22_k to 0
            while md22_k < length(md22_digits)
                if is_digit_char(char_at(md22_digits, md22_k)) is no then
                    give back {ok: no, value: "", next: md22_start}
                end
                set md22_k to md22_k + 1
            end
            give back {ok: yes, value: codepoint_text(to_number(md22_digits)), next: md22_i + 1}
        end
        set md22_named to lookup_entity(md22_body)
        if md22_named is nothing then
            give back {ok: no, value: "", next: md22_start}
        end
        give back {ok: yes, value: md22_named, next: md22_i + 1}
    end

    to decode_entities(md23_value)
        set md23_out to ""
        set md23_i to 0
        while md23_i < length(md23_value)
            if char_at(md23_value, md23_i) is "&" then
                set md23_parsed to parse_entity(md23_value, md23_i)
                if md23_parsed.ok is yes then
                    set md23_out to md23_out + md23_parsed.value
                    set md23_i to md23_parsed.next
                else
                    set md23_out to md23_out + "&"
                    set md23_i to md23_i + 1
                end
            else
                set md23_out to md23_out + char_at(md23_value, md23_i)
                set md23_i to md23_i + 1
            end
        end
        give back md23_out
    end

    to unescape_backslashes(md24_value)
        set md24_out to ""
        set md24_i to 0
        while md24_i < length(md24_value)
            if char_at(md24_value, md24_i) is "\\" and md24_i + 1 < length(md24_value) and is_punctuation_char(char_at(md24_value, md24_i + 1)) then
                set md24_out to md24_out + char_at(md24_value, md24_i + 1)
                set md24_i to md24_i + 2
            else
                set md24_out to md24_out + char_at(md24_value, md24_i)
                set md24_i to md24_i + 1
            end
        end
        give back md24_out
    end

    to decode_link_text(md25_value)
        give back decode_entities(unescape_backslashes(md25_value))
    end

    // ---- Block parsing ----------------------------------------------------
    to parse_atx_heading(md26_value)
        if leading_spaces(md26_value) > 3 then
            give back {ok: no, level: 0, text: ""}
        end
        set md26_source to strip_up_to(md26_value, 3)
        set md26_count to count_run(md26_source, 0, "#")
        if md26_count < 1 or md26_count > 6 then
            give back {ok: no, level: 0, text: ""}
        end
        if md26_count < length(md26_source) then
            set md26_after to char_at(md26_source, md26_count)
            if md26_after is not " " and md26_after is not "\t" then
                give back {ok: no, level: 0, text: ""}
            end
        end
        set md26_rest to ""
        if md26_count < length(md26_source) then
            set md26_rest to text.slice(md26_source, md26_count, length(md26_source) - md26_count)
        end
        set md26_content to trim(md26_rest)
        give back {ok: yes, level: md26_count, text: strip_closing_hashes(md26_content)}
    end

    to strip_closing_hashes(md27_value)
        if md27_value is "" then
            give back ""
        end
        set md27_index to length(md27_value) - 1
        while md27_index >= 0 and char_at(md27_value, md27_index) is "#"
            set md27_index to md27_index - 1
        end
        if md27_index is length(md27_value) - 1 then
            give back md27_value
        end
        if md27_index < 0 then
            give back ""
        end
        set md27_before to char_at(md27_value, md27_index)
        if md27_before is " " or md27_before is "\t" then
            give back trim(text.slice(md27_value, 0, md27_index))
        end
        give back md27_value
    end

    to setext_level(md28_value)
        if leading_spaces(md28_value) > 3 then
            give back 0
        end
        set md28_source to trim_trailing_spaces(strip_up_to(md28_value, 3))
        if md28_source is "" then
            give back 0
        end
        set md28_marker to char_at(md28_source, 0)
        if md28_marker is not "=" and md28_marker is not "-" then
            give back 0
        end
        set md28_i to 0
        while md28_i < length(md28_source)
            if char_at(md28_source, md28_i) is not md28_marker then
                give back 0
            end
            set md28_i to md28_i + 1
        end
        if md28_marker is "=" then
            give back 1
        end
        give back 2
    end

    to is_thematic_break(md29_value)
        if leading_spaces(md29_value) > 3 then
            give back no
        end
        set md29_source to text.replace(trim(md29_value), " ", "")
        set md29_source to text.replace(md29_source, "\t", "")
        if length(md29_source) < 3 then
            give back no
        end
        set md29_marker to char_at(md29_source, 0)
        if md29_marker is not "*" and md29_marker is not "-" and md29_marker is not "_" then
            give back no
        end
        set md29_i to 0
        while md29_i < length(md29_source)
            if char_at(md29_source, md29_i) is not md29_marker then
                give back no
            end
            set md29_i to md29_i + 1
        end
        give back yes
    end

    to parse_fence_open(md30_value)
        if leading_spaces(md30_value) > 3 then
            give back {ok: no, char: "", length: 0, indent: 0, info: ""}
        end
        set md30_source to strip_up_to(md30_value, 3)
        set md30_marker to char_at(md30_source, 0)
        if md30_marker is not "`" and md30_marker is not "~" then
            give back {ok: no, char: "", length: 0, indent: 0, info: ""}
        end
        set md30_count to count_run(md30_source, 0, md30_marker)
        if md30_count < 3 then
            give back {ok: no, char: "", length: 0, indent: 0, info: ""}
        end
        set md30_rest to text.slice(md30_source, md30_count, length(md30_source) - md30_count)
        if md30_marker is "`" and contains(md30_rest, "`") then
            give back {ok: no, char: "", length: 0, indent: 0, info: ""}
        end
        give back {ok: yes, char: md30_marker, length: md30_count, indent: leading_spaces(md30_value), info: trim(md30_rest)}
    end

    to is_closing_fence(md31_value, md31_marker, md31_run)
        if leading_spaces(md31_value) > 3 then
            give back no
        end
        set md31_source to strip_up_to(md31_value, 3)
        set md31_count to count_run(md31_source, 0, md31_marker)
        if md31_count < md31_run then
            give back no
        end
        set md31_rest to text.slice(md31_source, md31_count, length(md31_source) - md31_count)
        give back trim(md31_rest) is ""
    end

    to collect_fence(md32_lines, md32_start, md32_fence)
        set md32_content to []
        set md32_i to md32_start + 1
        while md32_i < length(md32_lines)
            if is_closing_fence(md32_lines[md32_i], md32_fence.char, md32_fence.length) then
                give back {block: {kind: "code_block", info: md32_fence.info, text: join(md32_content, "\n")}, next: md32_i + 1}
            end
            set md32_content to push(md32_content, strip_up_to(md32_lines[md32_i], md32_fence.indent))
            set md32_i to md32_i + 1
        end
        give back {block: {kind: "code_block", info: md32_fence.info, text: join(md32_content, "\n")}, next: md32_i}
    end

    to collect_indented_code(md33_lines, md33_start)
        set md33_content to []
        set md33_i to md33_start
        while md33_i < length(md33_lines)
            if is_blank(md33_lines[md33_i]) then
                set md33_content to push(md33_content, "")
                set md33_i to md33_i + 1
            else if leading_spaces(md33_lines[md33_i]) >= 4 then
                set md33_content to push(md33_content, strip_up_to(md33_lines[md33_i], 4))
                set md33_i to md33_i + 1
            else
                break
            end
        end
        set md33_trimming to yes
        while md33_trimming is yes
            if length(md33_content) is 0 then
                set md33_trimming to no
            else if is_blank(md33_content[length(md33_content) - 1]) is yes then
                set md33_content to list_drop_last(md33_content)
            else
                set md33_trimming to no
            end
        end
        give back {text: join(md33_content, "\n"), next: md33_i}
    end

    to is_blockquote_line(md34_value)
        if leading_spaces(md34_value) > 3 then
            give back no
        end
        give back starts_with(strip_up_to(md34_value, 3), ">")
    end

    to strip_blockquote_marker(md35_value)
        set md35_source to strip_up_to(md35_value, 3)
        if starts_with(md35_source, ">") then
            set md35_source to text.slice(md35_source, 1, length(md35_source) - 1)
            if starts_with(md35_source, " ") then
                set md35_source to text.slice(md35_source, 1, length(md35_source) - 1)
            end
        end
        give back md35_source
    end

    to collect_blockquote(md36_lines, md36_start)
        set md36_collected to []
        set md36_i to md36_start
        while md36_i < length(md36_lines)
            if is_blank(md36_lines[md36_i]) then
                set md36_next_is_quote to no
                if md36_i + 1 < length(md36_lines) then
                    if is_blockquote_line(md36_lines[md36_i + 1]) is yes then
                        set md36_next_is_quote to yes
                    end
                end
                if md36_next_is_quote is yes then
                    set md36_collected to push(md36_collected, "")
                    set md36_i to md36_i + 1
                else
                    break
                end
            else if is_blockquote_line(md36_lines[md36_i]) then
                set md36_collected to push(md36_collected, strip_blockquote_marker(md36_lines[md36_i]))
                set md36_i to md36_i + 1
            else
                set md36_lazy to no
                if length(md36_collected) > 0 then
                    if can_lazy_continue(md36_collected[length(md36_collected) - 1]) is yes and interrupts_paragraph(md36_lines[md36_i]) is no then
                        set md36_lazy to yes
                    end
                end
                if md36_lazy is yes then
                    set md36_collected to push(md36_collected, strip_paragraph_indent(md36_lines[md36_i]))
                    set md36_i to md36_i + 1
                else
                    break
                end
            end
        end
        give back {lines: md36_collected, next: md36_i}
    end

    to parse_list_marker(md37_value)
        set md37_lead to leading_spaces(md37_value)
        if md37_lead > 3 then
            give back {ok: no, ordered: no, marker: "", start: 1, content: "", content_indent: 0}
        end
        set md37_source to strip_up_to(md37_value, 3)
        set md37_marker to char_at(md37_source, 0)
        if md37_marker is "-" or md37_marker is "*" or md37_marker is "+" then
            if length(md37_source) is 1 then
                give back {ok: yes, ordered: no, marker: md37_marker, start: 1, content: "", content_indent: md37_lead + 2}
            end
            set md37_after to char_at(md37_source, 1)
            if md37_after is " " or md37_after is "\t" then
                set md37_k to 1
                while md37_k < length(md37_source) and (char_at(md37_source, md37_k) is " " or char_at(md37_source, md37_k) is "\t")
                    set md37_k to md37_k + 1
                end
                set md37_spaces to md37_k - 1
                if md37_spaces > 4 then
                    set md37_k to 2
                    set md37_spaces to 1
                end
                give back {ok: yes, ordered: no, marker: md37_marker, start: 1, content: text.slice(md37_source, md37_k, length(md37_source) - md37_k), content_indent: md37_lead + 1 + md37_spaces}
            end
            give back {ok: no, ordered: no, marker: "", start: 1, content: "", content_indent: 0}
        end
        if is_digit_char(md37_marker) then
            set md37_digits to count_digits(md37_source, 0)
            if md37_digits < 1 or md37_digits > 9 then
                give back {ok: no, ordered: yes, marker: "", start: 1, content: "", content_indent: 0}
            end
            set md37_delimiter to char_at(md37_source, md37_digits)
            if md37_delimiter is not "." and md37_delimiter is not ")" then
                give back {ok: no, ordered: yes, marker: "", start: 1, content: "", content_indent: 0}
            end
            set md37_number to to_number(text.slice(md37_source, 0, md37_digits))
            if length(md37_source) is md37_digits + 1 then
                give back {ok: yes, ordered: yes, marker: md37_delimiter, start: md37_number, content: "", content_indent: md37_lead + md37_digits + 2}
            end
            set md37_after to char_at(md37_source, md37_digits + 1)
            if md37_after is " " or md37_after is "\t" then
                set md37_k to md37_digits + 1
                while md37_k < length(md37_source) and (char_at(md37_source, md37_k) is " " or char_at(md37_source, md37_k) is "\t")
                    set md37_k to md37_k + 1
                end
                set md37_spaces to md37_k - md37_digits - 1
                if md37_spaces > 4 then
                    set md37_k to md37_digits + 2
                    set md37_spaces to 1
                end
                give back {ok: yes, ordered: yes, marker: md37_delimiter, start: md37_number, content: text.slice(md37_source, md37_k, length(md37_source) - md37_k), content_indent: md37_lead + md37_digits + 1 + md37_spaces}
            end
            give back {ok: no, ordered: yes, marker: "", start: 1, content: "", content_indent: 0}
        end
        give back {ok: no, ordered: no, marker: "", start: 1, content: "", content_indent: 0}
    end

    to collect_list(md38_lines, md38_start, md38_first)
        set md38_items to []
        set md38_defs to []
        set md38_loose to no
        set md38_list_ordered to md38_first.ordered
        set md38_list_marker to md38_first.marker
        set md38_i to md38_start
        while md38_i < length(md38_lines)
            set md38_marker to parse_list_marker(md38_lines[md38_i])
            if md38_marker.ok is no or md38_marker.ordered is not md38_list_ordered or md38_marker.marker is not md38_list_marker then
                break
            end
            set md38_content_indent to md38_marker.content_indent
            set md38_item_lines to [md38_marker.content]
            set md38_pending_blank to no
            set md38_j to md38_i + 1
            while md38_j < length(md38_lines)
                set md38_current_line to md38_lines[md38_j]
                if is_blank(md38_current_line) then
                    set md38_item_lines to push(md38_item_lines, "")
                    set md38_pending_blank to yes
                    set md38_j to md38_j + 1
                else
                    set md38_next_marker to parse_list_marker(md38_current_line)
                    set md38_same_next to no
                    if md38_next_marker.ok is yes and md38_next_marker.ordered is md38_list_ordered and md38_next_marker.marker is md38_list_marker then
                        set md38_same_next to yes
                    end
                    if md38_same_next is yes and leading_spaces(md38_current_line) < md38_content_indent then
                        if md38_pending_blank is yes then
                            set md38_loose to yes
                        end
                        break
                    end
                    if leading_spaces(md38_current_line) >= md38_content_indent then
                        if md38_pending_blank is yes then
                            set md38_loose to yes
                            set md38_pending_blank to no
                        end
                        set md38_item_lines to push(md38_item_lines, strip_up_to(md38_current_line, md38_content_indent))
                        set md38_j to md38_j + 1
                    else if interrupts_paragraph(md38_current_line) is no then
                        if md38_pending_blank is yes then
                            set md38_loose to yes
                            set md38_pending_blank to no
                        end
                        set md38_item_lines to push(md38_item_lines, strip_paragraph_indent(md38_current_line))
                        set md38_j to md38_j + 1
                    else
                        break
                    end
                end
            end
            set md38_trimming to yes
            while md38_trimming is yes
                if length(md38_item_lines) is 0 then
                    set md38_trimming to no
                else if is_blank(md38_item_lines[length(md38_item_lines) - 1]) is yes then
                    set md38_item_lines to list_drop_last(md38_item_lines)
                else
                    set md38_trimming to no
                end
            end
            set md_list_frames to push(md_list_frames, {lines: md38_lines, items: md38_items, defs: md38_defs, loose: md38_loose, ordered: md38_list_ordered, marker: md38_list_marker, i: md38_i, j: md38_j, first: md38_first})
            set md38_parsed to parse_blocks(md38_item_lines)
            set md38_frame to md_list_frames[length(md_list_frames) - 1]
            set md_list_frames to list_drop_last(md_list_frames)
            set md38_lines to md38_frame.lines
            set md38_items to md38_frame.items
            set md38_defs to md38_frame.defs
            set md38_loose to md38_frame.loose
            set md38_list_ordered to md38_frame.ordered
            set md38_list_marker to md38_frame.marker
            set md38_i to md38_frame.i
            set md38_j to md38_frame.j
            set md38_first to md38_frame.first
            set md38_items to push(md38_items, md38_parsed.blocks)
            set md38_defs to chain(md38_defs, md38_parsed.defs)
            set md38_i to md38_j
        end
        set md38_tight to no
        if md38_loose is no then
            set md38_tight to yes
        end
        give back {block: {kind: "list", ordered: md38_list_ordered, start: md38_first.start, tight: md38_tight, items: md38_items}, defs: md38_defs, next: md38_i}
    end

    to find_simple_bracket(md39_value, md39_start)
        set md39_i to md39_start + 1
        while md39_i < length(md39_value)
            if char_at(md39_value, md39_i) is "\\" then
                set md39_i to md39_i + 2
            else if char_at(md39_value, md39_i) is "]" then
                give back md39_i
            else
                set md39_i to md39_i + 1
            end
        end
        give back nothing
    end

    to parse_definition_target(md40_value)
        set md40_i to 0
        while md40_i < length(md40_value) and is_space_char(char_at(md40_value, md40_i))
            set md40_i to md40_i + 1
        end
        if md40_i >= length(md40_value) then
            give back {ok: no, url: "", title: nothing, next: md40_i}
        end
        set md40_url to ""
        if char_at(md40_value, md40_i) is "<" then
            set md40_i to md40_i + 1
            while md40_i < length(md40_value) and char_at(md40_value, md40_i) is not ">" and char_at(md40_value, md40_i) is not "\n"
                if char_at(md40_value, md40_i) is "\\" and md40_i + 1 < length(md40_value) then
                    set md40_url to md40_url + char_at(md40_value, md40_i + 1)
                    set md40_i to md40_i + 2
                else
                    set md40_url to md40_url + char_at(md40_value, md40_i)
                    set md40_i to md40_i + 1
                end
            end
            if md40_i >= length(md40_value) or char_at(md40_value, md40_i) is not ">" then
                give back {ok: no, url: "", title: nothing, next: md40_i}
            end
            set md40_i to md40_i + 1
        else
            while md40_i < length(md40_value) and is_space_char(char_at(md40_value, md40_i)) is no
                if char_at(md40_value, md40_i) is "\\" and md40_i + 1 < length(md40_value) then
                    set md40_url to md40_url + char_at(md40_value, md40_i + 1)
                    set md40_i to md40_i + 2
                else
                    set md40_url to md40_url + char_at(md40_value, md40_i)
                    set md40_i to md40_i + 1
                end
            end
        end
        while md40_i < length(md40_value) and is_space_char(char_at(md40_value, md40_i))
            set md40_i to md40_i + 1
        end
        set md40_title to nothing
        if md40_i < length(md40_value) then
            set md40_opener to char_at(md40_value, md40_i)
            if md40_opener is not "\"" and md40_opener is not "'" and md40_opener is not "(" then
                give back {ok: no, url: "", title: nothing, next: md40_i}
            end
            set md40_closer to md40_opener
            if md40_opener is "(" then
                set md40_closer to ")"
            end
            set md40_i to md40_i + 1
            set md40_text_value to ""
            while md40_i < length(md40_value) and char_at(md40_value, md40_i) is not md40_closer
                if char_at(md40_value, md40_i) is "\\" and md40_i + 1 < length(md40_value) then
                    set md40_text_value to md40_text_value + char_at(md40_value, md40_i + 1)
                    set md40_i to md40_i + 2
                else
                    set md40_text_value to md40_text_value + char_at(md40_value, md40_i)
                    set md40_i to md40_i + 1
                end
            end
            if md40_i >= length(md40_value) or char_at(md40_value, md40_i) is not md40_closer then
                give back {ok: no, url: "", title: nothing, next: md40_i}
            end
            set md40_i to md40_i + 1
            set md40_title to decode_link_text(md40_text_value)
            while md40_i < length(md40_value) and is_space_char(char_at(md40_value, md40_i))
                set md40_i to md40_i + 1
            end
        end
        if md40_i is not length(md40_value) then
            give back {ok: no, url: "", title: nothing, next: md40_i}
        end
        give back {ok: yes, url: decode_link_text(md40_url), title: md40_title, next: md40_i}
    end

    to parse_link_definition(md41_value)
        if leading_spaces(md41_value) > 3 then
            give back {ok: no, def: nothing}
        end
        set md41_source to strip_up_to(md41_value, 3)
        if starts_with(md41_source, "[") is no then
            give back {ok: no, def: nothing}
        end
        set md41_close to find_simple_bracket(md41_source, 0)
        if md41_close is nothing then
            give back {ok: no, def: nothing}
        end
        if char_at(md41_source, md41_close + 1) is not ":" then
            give back {ok: no, def: nothing}
        end
        set md41_label to normalize_label(text.slice(md41_source, 1, md41_close - 1))
        if md41_label is "" then
            give back {ok: no, def: nothing}
        end
        set md41_rest to trim(text.slice(md41_source, md41_close + 2, length(md41_source) - md41_close - 2))
        if md41_rest is "" then
            give back {ok: no, def: nothing}
        end
        set md41_target to parse_definition_target(md41_rest)
        if md41_target.ok is no then
            give back {ok: no, def: nothing}
        end
        give back {ok: yes, def: {label: md41_label, url: md41_target.url, title: md41_target.title}}
    end

    to normalize_label(md42_value)
        set md42_collapsed to regex.replace(md42_value, "[ \t\r\n]+", " ")
        give back lowercase(trim(md42_collapsed))
    end

    to is_html_block_start(md43_value)
        if leading_spaces(md43_value) > 3 then
            give back {ok: no, kind: "", tag: ""}
        end
        set md43_source to trim(strip_up_to(md43_value, 3))
        if starts_with(md43_source, "<!--") then
            give back {ok: yes, kind: "comment", tag: ""}
        end
        if starts_with(md43_source, "<?") then
            give back {ok: yes, kind: "processing", tag: ""}
        end
        if starts_with(md43_source, "<![CDATA[") then
            give back {ok: yes, kind: "cdata", tag: ""}
        end
        if starts_with(md43_source, "<!") and length(md43_source) > 2 and is_letter_char(char_at(md43_source, 2)) then
            give back {ok: yes, kind: "declaration", tag: ""}
        end
        if starts_with(md43_source, "<") is no then
            give back {ok: no, kind: "", tag: ""}
        end
        set md43_i to 1
        if char_at(md43_source, md43_i) is "/" then
            set md43_i to md43_i + 1
        end
        set md43_start to md43_i
        while md43_i < length(md43_source) and is_letter_char(char_at(md43_source, md43_i)) is yes
            set md43_i to md43_i + 1
        end
        if md43_i is md43_start then
            give back {ok: no, kind: "", tag: ""}
        end
        set md43_tag to lowercase(text.slice(md43_source, md43_start, md43_i - md43_start))
        if contains("," + BLOCK_TAGS + ",", "," + md43_tag + ",") then
            if md43_tag is "script" or md43_tag is "pre" or md43_tag is "style" or md43_tag is "textarea" then
                give back {ok: yes, kind: "raw", tag: md43_tag}
            end
            give back {ok: yes, kind: "blank", tag: md43_tag}
        end
        set md43_attribute to "[A-Za-z_:][A-Za-z0-9_.:-]*(?:[ \\t]*=[ \\t]*(?:[^ \\t\"'=<>`]+|'[^']*'|\"[^\"]*\"))?"
        set md43_pattern to "^</?[A-Za-z][A-Za-z0-9-]*(?:[ \\t]+" + md43_attribute + ")*[ \\t]*/?>[ \\t]*$"
        if regex.is_match(md43_source, md43_pattern) is yes then
            give back {ok: yes, kind: "tag", tag: md43_tag}
        end
        give back {ok: no, kind: "", tag: ""}
    end

    to collect_html_block(md44_lines, md44_start, md44_info)
        set md44_content to []
        set md44_i to md44_start
        while md44_i < length(md44_lines)
            set md44_current_line to md44_lines[md44_i]
            if md44_info.kind is "blank" or md44_info.kind is "tag" then
                if is_blank(md44_current_line) then
                    break
                end
            end
            set md44_content to push(md44_content, md44_current_line)
            set md44_i to md44_i + 1
            if md44_info.kind is "comment" and contains(md44_current_line, "-->") then
                break
            end
            if md44_info.kind is "processing" and contains(md44_current_line, "?>") then
                break
            end
            if md44_info.kind is "cdata" and contains(md44_current_line, "]]>") then
                break
            end
            if md44_info.kind is "declaration" and contains(md44_current_line, ">") then
                break
            end
            if md44_info.kind is "raw" and contains(lowercase(md44_current_line), "</" + md44_info.tag + ">") then
                break
            end
        end
        give back {text: join(md44_content, "\n"), next: md44_i}
    end

    to interrupts_paragraph(md45_value)
        if is_blank(md45_value) then
            give back yes
        end
        if parse_atx_heading(md45_value).ok is yes then
            give back yes
        end
        if parse_fence_open(md45_value).ok is yes then
            give back yes
        end
        if is_thematic_break(md45_value) is yes then
            give back yes
        end
        if is_blockquote_line(md45_value) is yes then
            give back yes
        end
        set md45_marker to parse_list_marker(md45_value)
        if md45_marker.ok is yes then
            if md45_marker.ordered is no then
                give back yes
            end
            if md45_marker.start is 1 then
                give back yes
            end
        end
        set md45_html to is_html_block_start(md45_value)
        if md45_html.ok is yes and md45_html.kind is not "tag" then
            give back yes
        end
        give back no
    end

    to can_lazy_continue(md92_value)
        if is_blank(md92_value) then
            give back no
        end
        if parse_atx_heading(md92_value).ok is yes then
            give back no
        end
        if parse_fence_open(md92_value).ok is yes then
            give back no
        end
        if is_thematic_break(md92_value) is yes then
            give back no
        end
        if leading_spaces(md92_value) >= 4 then
            give back no
        end
        if parse_link_definition(md92_value).ok is yes then
            give back no
        end
        if is_html_block_start(md92_value).ok is yes then
            give back no
        end
        give back yes
    end

    to collect_paragraph(md46_lines, md46_start)
        set md46_parts to []
        set md46_i to md46_start
        while md46_i < length(md46_lines)
            if is_blank(md46_lines[md46_i]) then
                break
            end
            if md46_i > md46_start then
                set md46_level to setext_level(md46_lines[md46_i])
                if md46_level > 0 then
                    give back {text: join(md46_parts, "\n"), next: md46_i + 1, setext: md46_level}
                end
                if interrupts_paragraph(md46_lines[md46_i]) is yes then
                    break
                end
            end
            set md46_parts to push(md46_parts, strip_paragraph_indent(md46_lines[md46_i]))
            set md46_i to md46_i + 1
        end
        give back {text: join(md46_parts, "\n"), next: md46_i, setext: 0}
    end

    to parse_blocks(md47_lines)
        set md47_blocks to []
        set md47_defs to []
        set md47_i to 0
        while md47_i < length(md47_lines)
            set md47_current_line to md47_lines[md47_i]
            if is_blank(md47_current_line) then
                set md47_i to md47_i + 1
            else if parse_link_definition(md47_current_line).ok is yes then
                set md47_definition to parse_link_definition(md47_current_line)
                if md47_definition.def.title is nothing and md47_i + 1 < length(md47_lines) then
                    set md47_title_line to trim(md47_lines[md47_i + 1])
                    set md47_title_opener to ""
                    if md47_title_line is not "" then
                        set md47_title_opener to char_at(md47_title_line, 0)
                    end
                    if md47_title_opener is "\"" or md47_title_opener is "'" or md47_title_opener is "(" then
                        set md47_combined to md47_current_line
                        set md47_scan to md47_i + 1
                        set md47_found_title to no
                        while md47_scan < length(md47_lines) and md47_found_title is no
                            set md47_scan_line to trim(md47_lines[md47_scan])
                            if md47_scan_line is "" then
                                break
                            end
                            set md47_combined to md47_combined + "\n" + md47_scan_line
                            set md47_next_definition to parse_link_definition(md47_combined)
                            if md47_next_definition.ok is yes then
                                set md47_definition to md47_next_definition
                                set md47_i to md47_scan
                                set md47_found_title to yes
                            end
                            set md47_scan to md47_scan + 1
                        end
                    end
                end
                set md47_defs to push(md47_defs, md47_definition.def)
                set md47_i to md47_i + 1
            else if parse_fence_open(md47_current_line).ok is yes then
                set md47_fence to parse_fence_open(md47_current_line)
                set md47_collected to collect_fence(md47_lines, md47_i, md47_fence)
                set md47_blocks to push(md47_blocks, md47_collected.block)
                set md47_i to md47_collected.next
            else if parse_atx_heading(md47_current_line).ok is yes then
                set md47_heading to parse_atx_heading(md47_current_line)
                set md47_blocks to push(md47_blocks, {kind: "heading", level: md47_heading.level, text: md47_heading.text})
                set md47_i to md47_i + 1
            else if is_thematic_break(md47_current_line) is yes then
                set md47_blocks to push(md47_blocks, {kind: "thematic_break"})
                set md47_i to md47_i + 1
            else if is_blockquote_line(md47_current_line) is yes then
                set md47_collected to collect_blockquote(md47_lines, md47_i)
                set md_block_frames to push(md_block_frames, {lines: md47_lines, blocks: md47_blocks, defs: md47_defs, i: md47_i, collected: md47_collected})
                set md47_inner to parse_blocks(md47_collected.lines)
                set md47_frame to md_block_frames[length(md_block_frames) - 1]
                set md_block_frames to list_drop_last(md_block_frames)
                set md47_lines to md47_frame.lines
                set md47_blocks to md47_frame.blocks
                set md47_defs to md47_frame.defs
                set md47_i to md47_frame.i
                set md47_collected to md47_frame.collected
                set md47_blocks to push(md47_blocks, {kind: "block_quote", children: md47_inner.blocks})
                set md47_defs to chain(md47_defs, md47_inner.defs)
                set md47_i to md47_collected.next
            else if parse_list_marker(md47_current_line).ok is yes then
                set md47_marker to parse_list_marker(md47_current_line)
                set md_block_frames to push(md_block_frames, {lines: md47_lines, blocks: md47_blocks, defs: md47_defs, i: md47_i})
                set md47_collected to collect_list(md47_lines, md47_i, md47_marker)
                set md47_frame to md_block_frames[length(md_block_frames) - 1]
                set md_block_frames to list_drop_last(md_block_frames)
                set md47_lines to md47_frame.lines
                set md47_blocks to md47_frame.blocks
                set md47_defs to md47_frame.defs
                set md47_i to md47_frame.i
                set md47_blocks to push(md47_blocks, md47_collected.block)
                set md47_defs to chain(md47_defs, md47_collected.defs)
                set md47_i to md47_collected.next
            else if leading_spaces(md47_current_line) >= 4 then
                set md47_collected to collect_indented_code(md47_lines, md47_i)
                set md47_blocks to push(md47_blocks, {kind: "code_block", info: "", text: md47_collected.text})
                set md47_i to md47_collected.next
            else if is_html_block_start(md47_current_line).ok is yes then
                set md47_info to is_html_block_start(md47_current_line)
                set md47_collected to collect_html_block(md47_lines, md47_i, md47_info)
                set md47_blocks to push(md47_blocks, {kind: "html_block", text: md47_collected.text})
                set md47_i to md47_collected.next
            else
                set md47_paragraph to collect_paragraph(md47_lines, md47_i)
                if md47_paragraph.setext > 0 then
                    set md47_blocks to push(md47_blocks, {kind: "heading", level: md47_paragraph.setext, text: md47_paragraph.text})
                else
                    set md47_blocks to push(md47_blocks, {kind: "paragraph", text: md47_paragraph.text})
                end
                set md47_i to md47_paragraph.next
            end
        end
        give back {blocks: md47_blocks, defs: md47_defs}
    end

    // ---- Inline parsing ---------------------------------------------------
    to is_left_flanking(md48_before, md48_after)
        if is_space_char(md48_after) is yes then
            give back no
        end
        if is_punctuation_char(md48_after) is no then
            give back yes
        end
        if is_space_char(md48_before) is yes then
            give back yes
        end
        if is_punctuation_char(md48_before) is yes then
            give back yes
        end
        give back no
    end

    to is_right_flanking(md49_before, md49_after)
        if is_space_char(md49_before) is yes then
            give back no
        end
        if is_punctuation_char(md49_before) is no then
            give back yes
        end
        if is_space_char(md49_after) is yes then
            give back yes
        end
        if is_punctuation_char(md49_after) is yes then
            give back yes
        end
        give back no
    end

    to find_backtick_close(md50_value, md50_start, md50_run)
        set md50_i to md50_start
        while md50_i < length(md50_value)
            if char_at(md50_value, md50_i) is "`" then
                set md50_count to count_run(md50_value, md50_i, "`")
                if md50_count is md50_run then
                    give back md50_i
                end
                set md50_i to md50_i + md50_count
            else
                set md50_i to md50_i + 1
            end
        end
        give back nothing
    end

    to find_closing_bracket(md51_value, md51_open_index)
        set md51_depth to 0
        set md51_i to md51_open_index
        while md51_i < length(md51_value)
            set md51_ch to char_at(md51_value, md51_i)
            if md51_ch is "\\" then
                set md51_i to md51_i + 2
            else if md51_ch is "`" then
                set md51_run to count_run(md51_value, md51_i, "`")
                set md51_close to find_backtick_close(md51_value, md51_i + md51_run, md51_run)
                if md51_close is not nothing then
                    set md51_i to md51_close + md51_run
                else
                    set md51_i to md51_i + md51_run
                end
            else if md51_ch is "[" then
                set md51_depth to md51_depth + 1
                set md51_i to md51_i + 1
            else if md51_ch is "]" then
                set md51_depth to md51_depth - 1
                if md51_depth is 0 then
                    give back md51_i
                end
                set md51_i to md51_i + 1
            else
                set md51_i to md51_i + 1
            end
        end
        give back nothing
    end

    to parse_inline_destination(md52_value, md52_open_index)
        set md52_i to md52_open_index + 1
        while md52_i < length(md52_value) and is_space_char(char_at(md52_value, md52_i)) is yes
            set md52_i to md52_i + 1
        end
        set md52_url to ""
        if md52_i < length(md52_value) and char_at(md52_value, md52_i) is "<" then
            set md52_i to md52_i + 1
            while md52_i < length(md52_value) and char_at(md52_value, md52_i) is not ">" and char_at(md52_value, md52_i) is not "\n"
                if char_at(md52_value, md52_i) is "\\" and md52_i + 1 < length(md52_value) then
                    set md52_url to md52_url + char_at(md52_value, md52_i + 1)
                    set md52_i to md52_i + 2
                else
                    set md52_url to md52_url + char_at(md52_value, md52_i)
                    set md52_i to md52_i + 1
                end
            end
            if md52_i >= length(md52_value) or char_at(md52_value, md52_i) is not ">" then
                give back {ok: no, url: "", title: nothing, next: md52_i}
            end
            set md52_i to md52_i + 1
        else
            set md52_depth to 0
            while md52_i < length(md52_value)
                set md52_ch to char_at(md52_value, md52_i)
                if md52_ch is "\\" and md52_i + 1 < length(md52_value) then
                    set md52_url to md52_url + char_at(md52_value, md52_i + 1)
                    set md52_i to md52_i + 2
                else if md52_ch is "(" then
                    set md52_depth to md52_depth + 1
                    set md52_url to md52_url + md52_ch
                    set md52_i to md52_i + 1
                else if md52_ch is ")" then
                    if md52_depth is 0 then
                        break
                    end
                    set md52_depth to md52_depth - 1
                    set md52_url to md52_url + md52_ch
                    set md52_i to md52_i + 1
                else if is_space_char(md52_ch) is yes then
                    break
                else
                    set md52_url to md52_url + md52_ch
                    set md52_i to md52_i + 1
                end
            end
        end
        while md52_i < length(md52_value) and is_space_char(char_at(md52_value, md52_i)) is yes
            set md52_i to md52_i + 1
        end
        set md52_title to nothing
        if md52_i < length(md52_value) and char_at(md52_value, md52_i) is not ")" then
            set md52_opener to char_at(md52_value, md52_i)
            if md52_opener is not "\"" and md52_opener is not "'" and md52_opener is not "(" then
                give back {ok: no, url: "", title: nothing, next: md52_i}
            end
            set md52_closer to md52_opener
            if md52_opener is "(" then
                set md52_closer to ")"
            end
            set md52_i to md52_i + 1
            set md52_text_value to ""
            while md52_i < length(md52_value) and char_at(md52_value, md52_i) is not md52_closer
                if char_at(md52_value, md52_i) is "\\" and md52_i + 1 < length(md52_value) then
                    set md52_text_value to md52_text_value + char_at(md52_value, md52_i + 1)
                    set md52_i to md52_i + 2
                else
                    set md52_text_value to md52_text_value + char_at(md52_value, md52_i)
                    set md52_i to md52_i + 1
                end
            end
            if md52_i >= length(md52_value) or char_at(md52_value, md52_i) is not md52_closer then
                give back {ok: no, url: "", title: nothing, next: md52_i}
            end
            set md52_i to md52_i + 1
            set md52_title to decode_link_text(md52_text_value)
            while md52_i < length(md52_value) and is_space_char(char_at(md52_value, md52_i)) is yes
                set md52_i to md52_i + 1
            end
        end
        if md52_i >= length(md52_value) or char_at(md52_value, md52_i) is not ")" then
            give back {ok: no, url: "", title: nothing, next: md52_i}
        end
        give back {ok: yes, url: decode_link_text(md52_url), title: md52_title, next: md52_i + 1}
    end

    to find_reference(md53_refs, md53_label)
        for each md53_ref in md53_refs
            if md53_ref.label is md53_label then
                give back md53_ref
            end
        end
        give back nothing
    end

    to parse_link_children(md90_label, md90_refs, md90_kind, md90_url, md90_title, md90_next)
        set md90_children to parse_inlines(md90_label, md90_refs)
        give back {ok: yes, kind: md90_kind, url: md90_url, title: md90_title, children: md90_children, next_index: md90_next}
    end

    to parse_link_at(md54_value, md54_open_index, md54_refs, md54_is_image)
        set md54_close to find_closing_bracket(md54_value, md54_open_index)
        if md54_close is nothing then
            give back {ok: no, kind: "", url: "", title: nothing, children: [], next_index: md54_open_index}
        end
        set md54_label to text.slice(md54_value, md54_open_index + 1, md54_close - md54_open_index - 1)
        set md54_after to md54_close + 1
        if md54_after < length(md54_value) and char_at(md54_value, md54_after) is "(" then
            set md54_target to parse_inline_destination(md54_value, md54_after)
            if md54_target.ok is yes then
                set md54_kind to "link"
                if md54_is_image is yes then
                    set md54_kind to "image"
                end
                give back parse_link_children(md54_label, md54_refs, md54_kind, md54_target.url, md54_target.title, md54_target.next)
            end
            give back {ok: no, kind: "", url: "", title: nothing, children: [], next_index: md54_open_index}
        end
        if md54_after < length(md54_value) and char_at(md54_value, md54_after) is "[" then
            set md54_ref_close to find_closing_bracket(md54_value, md54_after)
            if md54_ref_close is not nothing then
                set md54_ref_label to text.slice(md54_value, md54_after + 1, md54_ref_close - md54_after - 1)
                if trim(md54_ref_label) is "" then
                    set md54_ref_label to md54_label
                end
                set md54_ref to find_reference(md54_refs, normalize_label(md54_ref_label))
                if md54_ref is not nothing then
                    set md54_kind to "link"
                    if md54_is_image is yes then
                        set md54_kind to "image"
                    end
                    give back parse_link_children(md54_label, md54_refs, md54_kind, md54_ref.url, md54_ref.title, md54_ref_close + 1)
                end
            end
        end
        set md54_shortcut to find_reference(md54_refs, normalize_label(md54_label))
        if md54_shortcut is not nothing then
            set md54_kind to "link"
            if md54_is_image is yes then
                set md54_kind to "image"
            end
            give back parse_link_children(md54_label, md54_refs, md54_kind, md54_shortcut.url, md54_shortcut.title, md54_close + 1)
        end
        give back {ok: no, kind: "", url: "", title: nothing, children: [], next_index: md54_open_index}
    end

    to is_uri_autolink(md55_value)
        if contains(md55_value, " ") is yes then
            give back no
        end
        set md55_colon to text.index_of(md55_value, ":")
        if md55_colon is nothing then
            give back no
        end
        if md55_colon < 2 or md55_colon > 32 then
            give back no
        end
        set md55_scheme to text.slice(md55_value, 0, md55_colon)
        if is_letter_char(char_at(md55_scheme, 0)) is no then
            give back no
        end
        set md55_i to 0
        while md55_i < length(md55_scheme)
            set md55_ch to char_at(md55_scheme, md55_i)
            if is_letter_char(md55_ch) is no and is_digit_char(md55_ch) is no and md55_ch is not "+" and md55_ch is not "-" and md55_ch is not "." then
                give back no
            end
            set md55_i to md55_i + 1
        end
        give back yes
    end

    to find_tag_end(md91_value, md91_start)
        set md91_i to md91_start + 1
        set md91_quote to ""
        while md91_i < length(md91_value)
            set md91_ch to char_at(md91_value, md91_i)
            if md91_quote is not "" then
                if md91_ch is md91_quote then
                    set md91_quote to ""
                end
            else if md91_ch is "\"" or md91_ch is "'" then
                set md91_quote to md91_ch
            else if md91_ch is ">" then
                give back md91_i
            else if md91_ch is "\n" then
                give back nothing
            end
            set md91_i to md91_i + 1
        end
        give back nothing
    end

    to parse_angle(md56_value, md56_start)
        if starts_with(text.slice(md56_value, md56_start, length(md56_value) - md56_start), "<!--") then
            set md56_close_comment to text.index_of(text.slice(md56_value, md56_start, length(md56_value) - md56_start), "-->")
            if md56_close_comment is nothing then
                give back {ok: no, node: nothing, next_index: md56_start}
            end
            set md56_end_index to md56_start + md56_close_comment + 3
            give back {ok: yes, node: {kind: "html", value: text.slice(md56_value, md56_start, md56_end_index - md56_start)}, next_index: md56_end_index}
        end
        set md56_i to find_tag_end(md56_value, md56_start)
        if md56_i is nothing then
            give back {ok: no, node: nothing, next_index: md56_start}
        end
        set md56_inside to text.slice(md56_value, md56_start + 1, md56_i - md56_start - 1)
        if md56_inside is not "" and contains(md56_inside, " ") is no and contains(md56_inside, "<") is no then
            if is_uri_autolink(md56_inside) is yes then
                set md56_children to [{kind: "text", value: md56_inside}]
                give back {ok: yes, node: {kind: "link", url: md56_inside, title: nothing, children: md56_children}, next_index: md56_i + 1}
            end
            if contains(md56_inside, "@") is yes and text.index_of(md56_inside, ":") is nothing then
                set md56_children to [{kind: "text", value: md56_inside}]
                give back {ok: yes, node: {kind: "link", url: "mailto:" + md56_inside, title: nothing, children: md56_children}, next_index: md56_i + 1}
            end
        end
        set md56_first to char_at(md56_value, md56_start + 1)
        set md56_tag to text.slice(md56_value, md56_start, md56_i - md56_start + 1)
        if is_letter_char(md56_first) is yes or md56_first is "/" then
            set md56_attribute to "[A-Za-z_:][A-Za-z0-9_.:-]*(?:[ \\t]*=[ \\t]*(?:[^ \\t\"'=<>`]+|'[^']*'|\"[^\"]*\"))?"
            set md56_pattern to "^</?[A-Za-z][A-Za-z0-9-]*(?:[ \\t]+" + md56_attribute + ")*[ \\t]*/?>$"
            if regex.is_match(md56_tag, md56_pattern) is yes then
                give back {ok: yes, node: {kind: "html", value: md56_tag}, next_index: md56_i + 1}
            end
            give back {ok: no, node: nothing, next_index: md56_start}
        end
        if md56_first is "!" or md56_first is "?" then
            give back {ok: yes, node: {kind: "html", value: md56_tag}, next_index: md56_i + 1}
        end
        give back {ok: no, node: nothing, next_index: md56_start}
    end

    to process_emphasis(md57_nodes)
        set md57_current to md57_nodes
        set md57_changed to yes
        while md57_changed is yes
            set md57_changed to no
            set md57_i to 0
            while md57_i < length(md57_current) and md57_changed is no
                set md57_node to md57_current[md57_i]
                if md57_node.kind is "delim" then
                    if md57_node.can_close is yes then
                        if md57_node.length > 0 then
                            set md57_opener_index to find_opener(md57_current, md57_i)
                            if md57_opener_index is not nothing then
                                set md57_opener to md57_current[md57_opener_index]
                                set md57_use to 1
                                if md57_opener.length >= 2 and md57_node.length >= 2 then
                                    set md57_use to 2
                                end
                                set md57_opener_left to md57_opener.length - md57_use
                                set md57_closer_left to md57_node.length - md57_use
                                set md57_inner to list_slice(md57_current, md57_opener_index + 1, md57_i - md57_opener_index - 1)
                                set md57_wrapped to {kind: "em", children: md57_inner}
                                if md57_use is 2 then
                                    set md57_wrapped to {kind: "strong", children: md57_inner}
                                end
                                set md57_left to []
                                set md57_k to 0
                                while md57_k < md57_opener_index
                                    set md57_left to push(md57_left, md57_current[md57_k])
                                    set md57_k to md57_k + 1
                                end
                                if md57_opener_left > 0 then
                                    set md57_left to push(md57_left, {kind: "delim", char: md57_opener.char, length: md57_opener_left, can_open: md57_opener.can_open, can_close: md57_opener.can_close})
                                end
                                set md57_left to push(md57_left, md57_wrapped)
                                if md57_closer_left > 0 then
                                    set md57_left to push(md57_left, {kind: "delim", char: md57_node.char, length: md57_closer_left, can_open: md57_node.can_open, can_close: md57_node.can_close})
                                end
                                set md57_k to md57_i + 1
                                while md57_k < length(md57_current)
                                    set md57_left to push(md57_left, md57_current[md57_k])
                                    set md57_k to md57_k + 1
                                end
                                set md57_current to md57_left
                                set md57_changed to yes
                            end
                        end
                    end
                end
                set md57_i to md57_i + 1
            end
        end
        give back md57_current
    end

    to find_opener(md58_nodes, md58_closer_index)
        set md58_closer to md58_nodes[md58_closer_index]
        set md58_i to md58_closer_index - 1
        while md58_i >= 0
            set md58_candidate to md58_nodes[md58_i]
            if md58_candidate.kind is "delim" then
                if md58_candidate.char is md58_closer.char then
                    if md58_candidate.can_open is yes then
                        if md58_candidate.length > 0 then
                            if emphasis_rule_ok(md58_candidate, md58_closer) is yes then
                                give back md58_i
                            end
                        end
                    end
                end
            end
            set md58_i to md58_i - 1
        end
        give back nothing
    end

    to emphasis_rule_ok(md59_opener, md59_closer)
        if md59_opener.can_close is yes or md59_closer.can_open is yes then
            set md59_total to md59_opener.length + md59_closer.length
            if md59_total % 3 is 0 then
                if md59_opener.length % 3 is not 0 or md59_closer.length % 3 is not 0 then
                    give back no
                end
            end
        end
        give back yes
    end

    to finalize_inline(md60_nodes)
        set md60_out to []
        set md60_i to 0
        while md60_i < length(md60_nodes)
            set md60_node to md60_nodes[md60_i]
            if md60_node.kind is "delim" then
                set md60_out to push_text_node(md60_out, repeat_text(md60_node.char, md60_node.length))
            else if md60_node.kind is "em" or md60_node.kind is "strong" then
                set md_finalize_frames to push(md_finalize_frames, {nodes: md60_nodes, i: md60_i, out: md60_out, node: md60_node})
                set md60_child to finalize_inline(md60_node.children)
                set md60_frame to md_finalize_frames[length(md_finalize_frames) - 1]
                set md_finalize_frames to list_drop_last(md_finalize_frames)
                set md60_nodes to md60_frame.nodes
                set md60_i to md60_frame.i
                set md60_out to md60_frame.out
                set md60_node to md60_frame.node
                set md60_out to push(md60_out, {kind: md60_node.kind, children: md60_child})
            else if md60_node.kind is "link" or md60_node.kind is "image" then
                set md_finalize_frames to push(md_finalize_frames, {nodes: md60_nodes, i: md60_i, out: md60_out, node: md60_node})
                set md60_child to finalize_inline(md60_node.children)
                set md60_frame to md_finalize_frames[length(md_finalize_frames) - 1]
                set md_finalize_frames to list_drop_last(md_finalize_frames)
                set md60_nodes to md60_frame.nodes
                set md60_i to md60_frame.i
                set md60_out to md60_frame.out
                set md60_node to md60_frame.node
                set md60_out to push(md60_out, {kind: md60_node.kind, url: md60_node.url, title: md60_node.title, children: md60_child})
            else
                set md60_out to push(md60_out, md60_node)
            end
            set md60_i to md60_i + 1
        end
        give back md60_out
    end

    to parse_inlines(md61_value, md61_refs)
        set md61_tokens to []
        set md61_buffer to ""
        set md61_i to 0
        while md61_i < length(md61_value)
            set md61_ch to char_at(md61_value, md61_i)
            if md61_ch is "\\" then
                if md61_i + 1 < length(md61_value) and is_punctuation_char(char_at(md61_value, md61_i + 1)) is yes then
                    set md61_buffer to md61_buffer + char_at(md61_value, md61_i + 1)
                    set md61_i to md61_i + 2
                else
                    set md61_buffer to md61_buffer + "\\"
                    set md61_i to md61_i + 1
                end
            else if md61_ch is "`" then
                set md61_run to count_run(md61_value, md61_i, "`")
                set md61_close to find_backtick_close(md61_value, md61_i + md61_run, md61_run)
                if md61_close is not nothing then
                    set md61_tokens to push_text_node(md61_tokens, md61_buffer)
                    set md61_buffer to ""
                    set md61_raw to text.slice(md61_value, md61_i + md61_run, md61_close - md61_i - md61_run)
                    set md61_raw to text.replace(md61_raw, "\n", " ")
                    if length(md61_raw) >= 2 and starts_with(md61_raw, " ") is yes and ends_with(md61_raw, " ") is yes and trim(md61_raw) is not "" then
                        set md61_raw to text.slice(md61_raw, 1, length(md61_raw) - 2)
                    end
                    set md61_tokens to push(md61_tokens, {kind: "code", value: md61_raw})
                    set md61_i to md61_close + md61_run
                else
                    set md61_buffer to md61_buffer + repeat_text("`", md61_run)
                    set md61_i to md61_i + md61_run
                end
            else if md61_ch is "*" or md61_ch is "_" then
                set md61_run to count_run(md61_value, md61_i, md61_ch)
                set md61_tokens to push_text_node(md61_tokens, md61_buffer)
                set md61_buffer to ""
                set md61_before to ""
                if md61_i > 0 then
                    set md61_before to char_at(md61_value, md61_i - 1)
                end
                set md61_after to ""
                if md61_i + md61_run < length(md61_value) then
                    set md61_after to char_at(md61_value, md61_i + md61_run)
                end
                set md61_left_flanking to is_left_flanking(md61_before, md61_after)
                set md61_right_flanking to is_right_flanking(md61_before, md61_after)
                set md61_can_open to md61_left_flanking
                set md61_can_close to md61_right_flanking
                if md61_ch is "_" then
                    set md61_can_open to md61_left_flanking and (md61_right_flanking is no or is_punctuation_char(md61_before) is yes)
                    set md61_can_close to md61_right_flanking and (md61_left_flanking is no or is_punctuation_char(md61_after) is yes)
                end
                set md61_tokens to push(md61_tokens, {kind: "delim", char: md61_ch, length: md61_run, can_open: md61_can_open, can_close: md61_can_close})
                set md61_i to md61_i + md61_run
            else if md61_ch is "!" and md61_i + 1 < length(md61_value) and char_at(md61_value, md61_i + 1) is "[" then
                set md_inline_frames to push(md_inline_frames, {value: md61_value, refs: md61_refs, tokens: md61_tokens, buffer: md61_buffer, i: md61_i})
                set md61_parsed to parse_link_at(md61_value, md61_i + 1, md61_refs, yes)
                set md61_frame to md_inline_frames[length(md_inline_frames) - 1]
                set md_inline_frames to list_drop_last(md_inline_frames)
                set md61_value to md61_frame.value
                set md61_refs to md61_frame.refs
                set md61_tokens to md61_frame.tokens
                set md61_buffer to md61_frame.buffer
                set md61_i to md61_frame.i
                if md61_parsed.ok is yes then
                    set md61_tokens to push_text_node(md61_tokens, md61_buffer)
                    set md61_buffer to ""
                    set md61_tokens to push(md61_tokens, {kind: md61_parsed.kind, url: md61_parsed.url, title: md61_parsed.title, children: md61_parsed.children})
                    set md61_i to md61_parsed.next_index
                else
                    set md61_buffer to md61_buffer + "!"
                    set md61_i to md61_i + 1
                end
            else if md61_ch is "[" then
                set md_inline_frames to push(md_inline_frames, {value: md61_value, refs: md61_refs, tokens: md61_tokens, buffer: md61_buffer, i: md61_i})
                set md61_parsed to parse_link_at(md61_value, md61_i, md61_refs, no)
                set md61_frame to md_inline_frames[length(md_inline_frames) - 1]
                set md_inline_frames to list_drop_last(md_inline_frames)
                set md61_value to md61_frame.value
                set md61_refs to md61_frame.refs
                set md61_tokens to md61_frame.tokens
                set md61_buffer to md61_frame.buffer
                set md61_i to md61_frame.i
                if md61_parsed.ok is yes then
                    set md61_tokens to push_text_node(md61_tokens, md61_buffer)
                    set md61_buffer to ""
                    set md61_tokens to push(md61_tokens, {kind: md61_parsed.kind, url: md61_parsed.url, title: md61_parsed.title, children: md61_parsed.children})
                    set md61_i to md61_parsed.next_index
                else
                    set md61_buffer to md61_buffer + "["
                    set md61_i to md61_i + 1
                end
            else if md61_ch is "<" then
                set md61_parsed to parse_angle(md61_value, md61_i)
                if md61_parsed.ok is yes then
                    set md61_tokens to push_text_node(md61_tokens, md61_buffer)
                    set md61_buffer to ""
                    set md61_tokens to push(md61_tokens, md61_parsed.node)
                    set md61_i to md61_parsed.next_index
                else
                    set md61_buffer to md61_buffer + "<"
                    set md61_i to md61_i + 1
                end
            else if md61_ch is "&" then
                set md61_parsed to parse_entity(md61_value, md61_i)
                if md61_parsed.ok is yes then
                    set md61_buffer to md61_buffer + md61_parsed.value
                    set md61_i to md61_parsed.next
                else
                    set md61_buffer to md61_buffer + "&"
                    set md61_i to md61_i + 1
                end
            else if md61_ch is "\n" then
                if ends_with(md61_buffer, "  ") is yes then
                    set md61_buffer to trim_trailing_spaces(md61_buffer)
                    set md61_tokens to push_text_node(md61_tokens, md61_buffer)
                    set md61_buffer to ""
                    set md61_tokens to push(md61_tokens, {kind: "hardbreak"})
                else if ends_with(md61_buffer, "\\") is yes then
                    set md61_buffer to text.slice(md61_buffer, 0, length(md61_buffer) - 1)
                    set md61_tokens to push_text_node(md61_tokens, md61_buffer)
                    set md61_buffer to ""
                    set md61_tokens to push(md61_tokens, {kind: "hardbreak"})
                else
                    set md61_buffer to trim_trailing_spaces(md61_buffer)
                    set md61_tokens to push_text_node(md61_tokens, md61_buffer)
                    set md61_buffer to ""
                    set md61_tokens to push(md61_tokens, {kind: "softbreak"})
                end
                set md61_i to md61_i + 1
            else
                set md61_buffer to md61_buffer + md61_ch
                set md61_i to md61_i + 1
            end
        end
        set md61_tokens to push_text_node(md61_tokens, md61_buffer)
        give back finalize_inline(process_emphasis(md61_tokens))
    end

    // ---- HTML emitter -----------------------------------------------------
    to escape_html(md62_value)
        set md62_out to text.replace(md62_value, "&", "&amp;")
        set md62_out to text.replace(md62_out, "<", "&lt;")
        set md62_out to text.replace(md62_out, ">", "&gt;")
        give back md62_out
    end

    to escape_attr(md63_value)
        set md63_out to text.replace(md63_value, "&", "&amp;")
        set md63_out to text.replace(md63_out, "<", "&lt;")
        set md63_out to text.replace(md63_out, ">", "&gt;")
        set md63_out to text.replace(md63_out, "\"", "&quot;")
        give back md63_out
    end

    to render_title(md64_title)
        if md64_title is nothing then
            give back ""
        end
        give back " title=\"" + escape_attr(md64_title) + "\""
    end

    to render_plain(md65_nodes)
        set md65_out to ""
        set md65_i to 0
        while md65_i < length(md65_nodes)
            set md65_node to md65_nodes[md65_i]
            if md65_node.kind is "text" or md65_node.kind is "code" then
                set md65_out to md65_out + md65_node.value
            else if md65_node.kind is "em" or md65_node.kind is "strong" or md65_node.kind is "link" or md65_node.kind is "image" then
                set md_plain_frames to push(md_plain_frames, {nodes: md65_nodes, i: md65_i, out: md65_out, node: md65_node})
                set md65_child to render_plain(md65_node.children)
                set md65_frame to md_plain_frames[length(md_plain_frames) - 1]
                set md_plain_frames to list_drop_last(md_plain_frames)
                set md65_nodes to md65_frame.nodes
                set md65_i to md65_frame.i
                set md65_out to md65_frame.out
                set md65_node to md65_frame.node
                set md65_out to md65_out + md65_child
            else if md65_node.kind is "softbreak" or md65_node.kind is "hardbreak" then
                set md65_out to md65_out + " "
            end
            set md65_i to md65_i + 1
        end
        give back md65_out
    end

    to render_inline_nodes(md66_nodes)
        set md66_out to ""
        set md66_i to 0
        while md66_i < length(md66_nodes)
            set md66_node to md66_nodes[md66_i]
            if md66_node.kind is "text" then
                set md66_out to md66_out + escape_html(md66_node.value)
            else if md66_node.kind is "code" then
                set md66_out to md66_out + "<code>" + escape_html(md66_node.value) + "</code>"
            else if md66_node.kind is "em" then
                set md_emit_frames to push(md_emit_frames, {nodes: md66_nodes, i: md66_i, out: md66_out, node: md66_node})
                set md66_child to render_inline_nodes(md66_node.children)
                set md66_frame to md_emit_frames[length(md_emit_frames) - 1]
                set md_emit_frames to list_drop_last(md_emit_frames)
                set md66_nodes to md66_frame.nodes
                set md66_i to md66_frame.i
                set md66_out to md66_frame.out
                set md66_node to md66_frame.node
                set md66_out to md66_out + "<em>" + md66_child + "</em>"
            else if md66_node.kind is "strong" then
                set md_emit_frames to push(md_emit_frames, {nodes: md66_nodes, i: md66_i, out: md66_out, node: md66_node})
                set md66_child to render_inline_nodes(md66_node.children)
                set md66_frame to md_emit_frames[length(md_emit_frames) - 1]
                set md_emit_frames to list_drop_last(md_emit_frames)
                set md66_nodes to md66_frame.nodes
                set md66_i to md66_frame.i
                set md66_out to md66_frame.out
                set md66_node to md66_frame.node
                set md66_out to md66_out + "<strong>" + md66_child + "</strong>"
            else if md66_node.kind is "link" then
                set md_emit_frames to push(md_emit_frames, {nodes: md66_nodes, i: md66_i, out: md66_out, node: md66_node})
                set md66_child to render_inline_nodes(md66_node.children)
                set md66_frame to md_emit_frames[length(md_emit_frames) - 1]
                set md_emit_frames to list_drop_last(md_emit_frames)
                set md66_nodes to md66_frame.nodes
                set md66_i to md66_frame.i
                set md66_out to md66_frame.out
                set md66_node to md66_frame.node
                set md66_out to md66_out + "<a href=\"" + escape_attr(md66_node.url) + "\"" + render_title(md66_node.title) + ">" + md66_child + "</a>"
            else if md66_node.kind is "image" then
                set md66_out to md66_out + "<img src=\"" + escape_attr(md66_node.url) + "\" alt=\"" + escape_attr(render_plain(md66_node.children)) + "\"" + render_title(md66_node.title) + " />"
            else if md66_node.kind is "softbreak" then
                set md66_out to md66_out + "\n"
            else if md66_node.kind is "hardbreak" then
                set md66_out to md66_out + "<br />\n"
            else if md66_node.kind is "html" then
                set md66_out to md66_out + md66_node.value
            end
            set md66_i to md66_i + 1
        end
        give back md66_out
    end

    to render_inlines(md67_value, md67_refs)
        give back render_inline_nodes(parse_inlines(md67_value, md67_refs))
    end

    to render_list(md68_block, md68_refs)
        set md68_tag to "ul"
        if md68_block.ordered is yes then
            set md68_tag to "ol"
        end
        set md68_opening to "<" + md68_tag
        if md68_block.ordered is yes and md68_block.start is not 1 then
            set md68_opening to md68_opening + " start=\"" + to_text(md68_block.start) + "\""
        end
        set md68_opening to md68_opening + ">"
        set md68_parts to []
        set md68_items to md68_block.items
        set md68_i to 0
        while md68_i < length(md68_items)
            set md68_item_blocks to md68_items[md68_i]
            set md_render_list_frames to push(md_render_list_frames, {block: md68_block, refs: md68_refs, tag: md68_tag, opening: md68_opening, parts: md68_parts, items: md68_items, i: md68_i, item_blocks: md68_item_blocks})
            set md68_content to render_blocks(md68_item_blocks, md68_refs, md68_block.tight)
            set md68_frame to md_render_list_frames[length(md_render_list_frames) - 1]
            set md_render_list_frames to list_drop_last(md_render_list_frames)
            set md68_block to md68_frame.block
            set md68_refs to md68_frame.refs
            set md68_tag to md68_frame.tag
            set md68_opening to md68_frame.opening
            set md68_parts to md68_frame.parts
            set md68_items to md68_frame.items
            set md68_i to md68_frame.i
            set md68_item_blocks to md68_frame.item_blocks
            if md68_content is "" then
                set md68_parts to push(md68_parts, "<li></li>")
            else if md68_block.tight is yes and length(md68_item_blocks) > 0 and md68_item_blocks[0].kind is "paragraph" then
                if length(md68_item_blocks) is 1 then
                    set md68_parts to push(md68_parts, "<li>" + md68_content + "</li>")
                else
                    set md68_parts to push(md68_parts, "<li>" + md68_content + "\n</li>")
                end
            else if md68_block.tight is yes then
                set md68_parts to push(md68_parts, "<li>\n" + md68_content + "\n</li>")
            else
                set md68_parts to push(md68_parts, "<li>\n" + md68_content + "\n</li>")
            end
            set md68_i to md68_i + 1
        end
        give back md68_opening + "\n" + join(md68_parts, "\n") + "\n</" + md68_tag + ">"
    end

    to render_block(md69_block, md69_refs, md69_tight)
        if md69_block.kind is "paragraph" then
            set md69_content to render_inlines(md69_block.text, md69_refs)
            if md69_tight is yes then
                give back md69_content
            end
            give back "<p>" + md69_content + "</p>"
        end
        if md69_block.kind is "heading" then
            give back "<h" + to_text(md69_block.level) + ">" + render_inlines(md69_block.text, md69_refs) + "</h" + to_text(md69_block.level) + ">"
        end
        if md69_block.kind is "thematic_break" then
            give back "<hr />"
        end
        if md69_block.kind is "code_block" then
            set md69_attributes to ""
            if md69_block.info is not "" then
                set md69_language to md69_block.info
                set md69_space to text.index_of(md69_language, " ")
                if md69_space is not nothing then
                    set md69_language to text.slice(md69_language, 0, md69_space)
                end
                set md69_attributes to " class=\"language-" + escape_attr(md69_language) + "\""
            end
            set md69_literal to escape_html(md69_block.text)
            if md69_block.text is not "" then
                set md69_literal to md69_literal + "\n"
            end
            give back "<pre><code" + md69_attributes + ">" + md69_literal + "</code></pre>"
        end
        if md69_block.kind is "html_block" then
            give back md69_block.text
        end
        if md69_block.kind is "block_quote" then
            set md69_content to render_blocks(md69_block.children, md69_refs, no)
            if md69_content is "" then
                give back "<blockquote>\n</blockquote>"
            end
            give back "<blockquote>\n" + md69_content + "\n</blockquote>"
        end
        if md69_block.kind is "list" then
            give back render_list(md69_block, md69_refs)
        end
        give back ""
    end

    to render_blocks(md70_blocks, md70_refs, md70_tight)
        set md70_parts to []
        set md70_i to 0
        while md70_i < length(md70_blocks)
            set md70_block to md70_blocks[md70_i]
            set md_render_blocks_frames to push(md_render_blocks_frames, {blocks: md70_blocks, refs: md70_refs, tight: md70_tight, parts: md70_parts, i: md70_i, block: md70_block})
            set md70_rendered to render_block(md70_block, md70_refs, md70_tight)
            set md70_frame to md_render_blocks_frames[length(md_render_blocks_frames) - 1]
            set md_render_blocks_frames to list_drop_last(md_render_blocks_frames)
            set md70_blocks to md70_frame.blocks
            set md70_refs to md70_frame.refs
            set md70_tight to md70_frame.tight
            set md70_parts to md70_frame.parts
            set md70_i to md70_frame.i
            set md70_block to md70_frame.block
            if md70_rendered is not "" then
                set md70_parts to push(md70_parts, md70_rendered)
            end
            set md70_i to md70_i + 1
        end
        give back join(md70_parts, "\n")
    end

    to render(md71_source)
        set md_block_frames to []
        set md_list_frames to []
        set md_inline_frames to []
        set md_finalize_frames to []
        set md_plain_frames to []
        set md_emit_frames to []
        set md_render_blocks_frames to []
        set md_render_list_frames to []
        set md71_normalized to text.replace(md71_source, "\r\n", "\n")
        set md71_normalized to text.replace(md71_normalized, "\r", "\n")
        set md71_normalized to text.replace(md71_normalized, "\t", "    ")
        set md71_lines to text.split(md71_normalized, "\n")
        if length(md71_lines) > 0 and md71_lines[length(md71_lines) - 1] is "" then
            set md71_lines to list_drop_last(md71_lines)
        end
        set md71_parsed to parse_blocks(md71_lines)
        give back render_blocks(md71_parsed.blocks, md71_parsed.defs, no)
    end

    to render_file(md72_path)
        give back render(files.read(md72_path))
    end

    to usage()
        set md73_lines to ["app-markdown - a pure Redblue CommonMark parser and HTML emitter", "", "Usage:", "  rb run src/main.rb <file.md>", "  rb run src/main.rb --help", "", "Reads a Markdown file and prints the rendered HTML fragment."]
        give back join(md73_lines, "\n")
    end

    to main(md74_arguments)
        if length(md74_arguments) is 0 then
            say usage()
            give back nothing
        end
        if md74_arguments[0] is "--help" or md74_arguments[0] is "-h" then
            say usage()
            give back nothing
        end
        try
            say render_file(md74_arguments[0])
        catch md74_error
            console.error("Error: " + to_text(md74_error))
        end
        give back nothing
    end

    export all
end
