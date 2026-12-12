// app-markdown: a pure Redblue CommonMark-style parser and HTML emitter.
//
// The parser works in two stages. Block parsing turns the source text into a
// list of block records and collects link reference definitions. Inline
// parsing then turns each block's raw text into inline records, and the
// emitter renders those records as deterministic HTML.
//
// The module also provides a production CLI (render/build/cache/lock), an
// incremental build cache, atomic persistence and advisory locking through the
// shared MarkdownStore helper module.
import MarkdownStore

module AppMarkdown

    constant PUNCTUATION to "!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~"
    constant BLOCK_TAGS to "address,article,aside,base,basefont,blockquote,body,caption,center,col,colgroup,dd,details,dialog,dir,div,dl,dt,fieldset,figcaption,figure,footer,form,frame,frameset,h1,h2,h3,h4,h5,h6,head,header,hr,html,iframe,legend,li,link,main,menu,menuitem,nav,noframes,ol,optgroup,option,p,param,pre,script,section,source,style,summary,table,tbody,td,textarea,tfoot,th,thead,title,tr,track,ul"
    constant APP_VERSION to "0.2.0"
    constant MARKDOWN_CACHE_FILE to ".markdown-cache.json"
    constant MARKDOWN_EXTENSIONS to [".md", ".markdown", ".mdown", ".mkd"]
    constant MARKDOWN_MAX_BYTES to 16777216
    constant MARKDOWN_MAX_FILES to 10000
    // `--name=--value` is split into two argv words before option parsing.  The
    // marker preserves the "this came from an equals form" intent so a value
    // that itself begins with `--` is not mistaken for the next option.
    constant CLI_EQUALS_VALUE to "\u0001"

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
    set md_heading_frames to []
    set md_anchor_ids to no
    set md_anchor_used to []
    set md_safe_mode to no

    // ---- Small text and list helpers -------------------------------------
    to char_at(md1_value, md1_index)
        if is_text(md1_value) is no then
            give back ""
        end
        if is_number(md1_index) is no then
            give back ""
        end
        if md1_index < 0 or md1_index >= length(md1_value) then
            give back ""
        end
        give back text.slice(md1_value, md1_index, 1)
    end

    to repeat_text(md2_value, md2_count)
        set md2_out to ""
        if is_text(md2_value) is no then
            give back md2_out
        end
        if is_number(md2_count) is no then
            give back md2_out
        end
        set md2_i to 0
        while md2_i < md2_count
            set md2_out to md2_out + md2_value
            set md2_i to md2_i + 1
        end
        give back md2_out
    end

    to count_run(md3_value, md3_start, md3_marker)
        if is_text(md3_value) is no or is_number(md3_start) is no then
            give back 0
        end
        set md3_i to md3_start
        while md3_i < length(md3_value) and char_at(md3_value, md3_i) is md3_marker
            set md3_i to md3_i + 1
        end
        give back md3_i - md3_start
    end

    to is_digit_char(md5_value)
        if is_text(md5_value) is no then
            give back no
        end
        if length(md5_value) is not 1 then
            give back no
        end
        give back text.index_of("0123456789", md5_value) is not nothing
    end

    to count_digits(md4_value, md4_start)
        if is_text(md4_value) is no or is_number(md4_start) is no then
            give back 0
        end
        set md4_i to md4_start
        while md4_i < length(md4_value) and is_digit_char(char_at(md4_value, md4_i)) is yes
            set md4_i to md4_i + 1
        end
        give back md4_i - md4_start
    end

    to is_hex_digit_char(md6_value)
        if is_text(md6_value) is no then
            give back no
        end
        set md6_lowered to lowercase(md6_value)
        if length(md6_value) is not 1 then
            give back no
        end
        give back text.index_of("0123456789abcdef", md6_lowered) is not nothing
    end

    to is_letter_char(md7_value)
        if is_text(md7_value) is no then
            give back no
        end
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
        if is_text(md8_value) is no then
            give back no
        end
        if md8_value is "" then
            give back yes
        end
        give back md8_value is " " or md8_value is "\t" or md8_value is "\n" or md8_value is "\r"
    end

    to is_punctuation_char(md9_value)
        if is_text(md9_value) is no then
            give back no
        end
        if md9_value is "" then
            give back no
        end
        give back text.index_of(PUNCTUATION, md9_value) is not nothing
    end

    to is_blank(md10_value)
        if is_text(md10_value) is no then
            give back yes
        end
        give back trim(md10_value) is ""
    end

    to leading_spaces(md11_value)
        if is_text(md11_value) is no then
            give back 0
        end
        set md11_i to 0
        while md11_i < length(md11_value) and char_at(md11_value, md11_i) is " "
            set md11_i to md11_i + 1
        end
        give back md11_i
    end

    to strip_up_to(md12_value, md12_count)
        if is_text(md12_value) is no then
            give back ""
        end
        if is_number(md12_count) is no then
            give back md12_value
        end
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
        if is_text(md14_value) is no then
            give back ""
        end
        set md14_end_index to length(md14_value)
        while md14_end_index > 0 and char_at(md14_value, md14_end_index - 1) is " "
            set md14_end_index to md14_end_index - 1
        end
        give back text.slice(md14_value, 0, md14_end_index)
    end

    to list_slice(md15_items, md15_start, md15_count)
        set md15_out to []
        if is_list(md15_items) is no or is_number(md15_start) is no or is_number(md15_count) is no then
            give back md15_out
        end
        set md15_i to md15_start
        set md15_stop to md15_start + md15_count
        while md15_i < md15_stop and md15_i < length(md15_items)
            set md15_out to push(md15_out, md15_items[md15_i])
            set md15_i to md15_i + 1
        end
        give back md15_out
    end

    to list_drop_last(md16_items)
        if is_list(md16_items) is no then
            give back []
        end
        if length(md16_items) is 0 then
            give back []
        end
        give back list_slice(md16_items, 0, length(md16_items) - 1)
    end

    to push_text_node(md17_tokens, md17_value)
        if is_list(md17_tokens) is no then
            give back []
        end
        if is_text(md17_value) is no then
            give back md17_tokens
        end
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
        if is_number(md18_point) is no then
            set md18_point to 65533
        end
        if md18_point <= 0 or md18_point > 1114111 or (md18_point >= 55296 and md18_point <= 57343) then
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
        if is_text(md19_value) is no then
            give back 0
        end
        set md19_lowered to lowercase(md19_value)
        set md19_digits to "0123456789abcdef"
        set md19_index to text.index_of(md19_digits, md19_lowered)
        if md19_index is nothing then
            give back 0
        end
        give back md19_index
    end

    to hex_to_number(md20_value)
        if is_text(md20_value) is no then
            give back 0
        end
        set md20_total to 0
        set md20_i to 0
        while md20_i < length(md20_value)
            set md20_total to md20_total * 16 + hex_value(char_at(md20_value, md20_i))
            set md20_i to md20_i + 1
        end
        give back md20_total
    end

    to lookup_entity(md21_name)
        if is_text(md21_name) is no then
            give back nothing
        end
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
        if is_text(md23_value) is no then
            give back md23_out
        end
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
        if is_text(md24_value) is no then
            give back md24_out
        end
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
        give back {ok: yes, level: md26_count, text: AppMarkdown.strip_closing_hashes(md26_content)}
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
                    if AppMarkdown.can_lazy_continue(md36_collected[length(md36_collected) - 1]) is yes and AppMarkdown.interrupts_paragraph(md36_lines[md36_i]) is no then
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
                    else if AppMarkdown.interrupts_paragraph(md38_current_line) is no then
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
            set md38_parsed to AppMarkdown.parse_blocks(md38_item_lines)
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
        set md41_label to AppMarkdown.normalize_label(text.slice(md41_source, 1, md41_close - 1))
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
                set md47_inner to AppMarkdown.parse_blocks(md47_collected.lines)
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
        set md90_children to AppMarkdown.parse_inlines(md90_label, md90_refs)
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
                            set md57_opener_index to AppMarkdown.find_opener(md57_current, md57_i)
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
                            if AppMarkdown.emphasis_rule_ok(md58_candidate, md58_closer) is yes then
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
                set md60_child to AppMarkdown.finalize_inline(md60_node.children)
                set md60_frame to md_finalize_frames[length(md_finalize_frames) - 1]
                set md_finalize_frames to list_drop_last(md_finalize_frames)
                set md60_nodes to md60_frame.nodes
                set md60_i to md60_frame.i
                set md60_out to md60_frame.out
                set md60_node to md60_frame.node
                set md60_out to push(md60_out, {kind: md60_node.kind, children: md60_child})
            else if md60_node.kind is "link" or md60_node.kind is "image" then
                set md_finalize_frames to push(md_finalize_frames, {nodes: md60_nodes, i: md60_i, out: md60_out, node: md60_node})
                set md60_child to AppMarkdown.finalize_inline(md60_node.children)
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

    // Safe mode keeps links to ordinary destinations but neutralises script,
    // data and other non-web schemes. Relative URLs (including fragments and
    // query strings) are always accepted because they cannot change scheme.
    to safe_url(mdsu_value)
        if is_text(mdsu_value) is no then
            give back "#"
        end
        set mdsu_text to trim(mdsu_value)
        if mdsu_text is "" then
            give back ""
        end
        set mdsu_lower to lowercase(mdsu_text)
        set mdsu_colon to text.index_of(mdsu_lower, ":")
        if mdsu_colon is nothing then
            give back mdsu_value
        end
        set mdsu_slash to text.index_of(mdsu_lower, "/")
        if mdsu_slash is not nothing then
            if mdsu_slash < mdsu_colon then
                give back mdsu_value
            end
        end
        set mdsu_query to text.index_of(mdsu_lower, "?")
        if mdsu_query is not nothing then
            if mdsu_query < mdsu_colon then
                give back mdsu_value
            end
        end
        set mdsu_hash to text.index_of(mdsu_lower, "#")
        if mdsu_hash is not nothing then
            if mdsu_hash < mdsu_colon then
                give back mdsu_value
            end
        end
        set mdsu_scheme to text.slice(mdsu_lower, 0, mdsu_colon)
        for each mdsu_allowed in ["http", "https", "mailto", "ftp", "ftps", "tel"]
            if mdsu_scheme is mdsu_allowed then
                give back mdsu_value
            end
        end
        give back "#"
    end

    to render_plain(md65_nodes)
        if is_list(md65_nodes) is no then
            give back ""
        end
        set md65_out to ""
        set md65_i to 0
        while md65_i < length(md65_nodes)
            set md65_node to md65_nodes[md65_i]
            if md65_node.kind is "text" or md65_node.kind is "code" then
                set md65_out to md65_out + md65_node.value
            else if md65_node.kind is "em" or md65_node.kind is "strong" or md65_node.kind is "link" or md65_node.kind is "image" then
                set md_plain_frames to push(md_plain_frames, {nodes: md65_nodes, i: md65_i, out: md65_out, node: md65_node})
                set md65_child to AppMarkdown.render_plain(md65_node.children)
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
        if is_list(md66_nodes) is no then
            give back ""
        end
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
                set md66_child to AppMarkdown.render_inline_nodes(md66_node.children)
                set md66_frame to md_emit_frames[length(md_emit_frames) - 1]
                set md_emit_frames to list_drop_last(md_emit_frames)
                set md66_nodes to md66_frame.nodes
                set md66_i to md66_frame.i
                set md66_out to md66_frame.out
                set md66_node to md66_frame.node
                set md66_out to md66_out + "<em>" + md66_child + "</em>"
            else if md66_node.kind is "strong" then
                set md_emit_frames to push(md_emit_frames, {nodes: md66_nodes, i: md66_i, out: md66_out, node: md66_node})
                set md66_child to AppMarkdown.render_inline_nodes(md66_node.children)
                set md66_frame to md_emit_frames[length(md_emit_frames) - 1]
                set md_emit_frames to list_drop_last(md_emit_frames)
                set md66_nodes to md66_frame.nodes
                set md66_i to md66_frame.i
                set md66_out to md66_frame.out
                set md66_node to md66_frame.node
                set md66_out to md66_out + "<strong>" + md66_child + "</strong>"
            else if md66_node.kind is "link" then
                set md_emit_frames to push(md_emit_frames, {nodes: md66_nodes, i: md66_i, out: md66_out, node: md66_node})
                set md66_child to AppMarkdown.render_inline_nodes(md66_node.children)
                set md66_frame to md_emit_frames[length(md_emit_frames) - 1]
                set md_emit_frames to list_drop_last(md_emit_frames)
                set md66_nodes to md66_frame.nodes
                set md66_i to md66_frame.i
                set md66_out to md66_frame.out
                set md66_node to md66_frame.node
                set md66_url to md66_node.url
                if md_safe_mode is yes then
                    set md66_url to safe_url(md66_url)
                end
                set md66_out to md66_out + "<a href=\"" + escape_attr(md66_url) + "\"" + render_title(md66_node.title) + ">" + md66_child + "</a>"
            else if md66_node.kind is "image" then
                set md66_url to md66_node.url
                if md_safe_mode is yes then
                    set md66_url to safe_url(md66_url)
                end
                set md66_out to md66_out + "<img src=\"" + escape_attr(md66_url) + "\" alt=\"" + escape_attr(render_plain(md66_node.children)) + "\"" + render_title(md66_node.title) + " />"
            else if md66_node.kind is "softbreak" then
                set md66_out to md66_out + "\n"
            else if md66_node.kind is "hardbreak" then
                set md66_out to md66_out + "<br />\n"
            else if md66_node.kind is "html" then
                if md_safe_mode is yes then
                    set md66_out to md66_out + escape_html(md66_node.value)
                else
                    set md66_out to md66_out + md66_node.value
                end
            end
            set md66_i to md66_i + 1
        end
        give back md66_out
    end

    to render_inlines(md67_value, md67_refs)
        give back render_inline_nodes(parse_inlines(md67_value, md67_refs))
    end

    to render_list(md68_block, md68_refs)
        if is_record(md68_block) is no then
            give back ""
        end
        if is_list(md68_refs) is no then
            set md68_refs to []
        end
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
            set md68_content to AppMarkdown.render_blocks(md68_item_blocks, md68_refs, md68_block.tight)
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
        if is_record(md69_block) is no then
            give back ""
        end
        if is_list(md69_refs) is no then
            set md69_refs to []
        end
        if md69_block.kind is "paragraph" then
            set md69_content to render_inlines(md69_block.text, md69_refs)
            if md69_tight is yes then
                give back md69_content
            end
            give back "<p>" + md69_content + "</p>"
        end
        if md69_block.kind is "heading" then
            set md69_anchor to ""
            if md_anchor_ids is yes then
                set md69_plain to render_plain(parse_inlines(md69_block.text, md69_refs))
                set md69_unique to AppMarkdown.unique_slug(AppMarkdown.slugify(md69_plain), md_anchor_used)
                set md_anchor_used to md69_unique.used
                set md69_anchor to " id=\"" + escape_attr(md69_unique.slug) + "\""
            end
            give back "<h" + to_text(md69_block.level) + md69_anchor + ">" + render_inlines(md69_block.text, md69_refs) + "</h" + to_text(md69_block.level) + ">"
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
            if md_safe_mode is yes then
                give back "<p>" + escape_html(md69_block.text) + "</p>"
            end
            give back md69_block.text
        end
        if md69_block.kind is "block_quote" then
            set md69_content to AppMarkdown.render_blocks(md69_block.children, md69_refs, no)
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
        if is_list(md70_blocks) is no then
            give back ""
        end
        if is_list(md70_refs) is no then
            set md70_refs to []
        end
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

    to strip_bom(mdbom_value)
        if is_text(mdbom_value) is no then
            give back ""
        end
        set mdbom_prefix to bytes.text([239, 187, 191])
        if length(mdbom_value) >= 1 then
            if text.slice(mdbom_value, 0, 1) is mdbom_prefix then
                give back text.slice(mdbom_value, 1, length(mdbom_value) - 1)
            end
        end
        give back mdbom_value
    end

    to render_mode(md71_source, md71_safe)
        set md_block_frames to []
        set md_list_frames to []
        set md_inline_frames to []
        set md_finalize_frames to []
        set md_plain_frames to []
        set md_emit_frames to []
        set md_render_blocks_frames to []
        set md_render_list_frames to []
        set md_heading_frames to []
        set md_anchor_ids to no
        set md_anchor_used to []
        set md_safe_mode to md71_safe
        set md71_source to strip_bom(md71_source)
        set md71_normalized to text.replace(md71_source, "\r\n", "\n")
        set md71_normalized to text.replace(md71_normalized, "\r", "\n")
        set md71_normalized to text.replace(md71_normalized, "\t", "    ")
        set md71_lines to text.split(md71_normalized, "\n")
        if length(md71_lines) > 0 and md71_lines[length(md71_lines) - 1] is "" then
            set md71_lines to list_drop_last(md71_lines)
        end
        set md71_parsed to parse_blocks(md71_lines)
        set md71_rendered to render_blocks(md71_parsed.blocks, md71_parsed.defs, no)
        set md_safe_mode to no
        give back md71_rendered
    end

    to render(md71_source)
        give back render_mode(md71_source, no)
    end

    to render_safe(md71_source)
        give back render_mode(md71_source, yes)
    end

    to render_file(md72_path)
        if is_text(md72_path) is no then
            give back ""
        end
        set md72_text to ""
        try
            set md72_text to files.read(md72_path)
        catch md72_error
            set md72_text to ""
        end
        give back render(md72_text)
    end

    // ---- Document outline, anchors and standalone HTML --------------------
    to source_blocks(ams_source)
        set md_block_frames to []
        set md_list_frames to []
        set md_inline_frames to []
        set md_finalize_frames to []
        set md_plain_frames to []
        set md_emit_frames to []
        set md_render_blocks_frames to []
        set md_render_list_frames to []
        set md_heading_frames to []
        set ams_text to strip_bom(ams_source)
        set ams_text to text.replace(ams_text, "\r\n", "\n")
        set ams_text to text.replace(ams_text, "\r", "\n")
        set ams_text to text.replace(ams_text, "\t", "    ")
        set ams_lines to text.split(ams_text, "\n")
        if length(ams_lines) > 0 then
            if ams_lines[length(ams_lines) - 1] is "" then
                set ams_lines to list_drop_last(ams_lines)
            end
        end
        give back parse_blocks(ams_lines)
    end

    to slugify(asl_text)
        set asl_lower to lowercase(to_text(asl_text))
        set asl_out to ""
        set asl_dash to no
        set asl_i to 0
        while asl_i < length(asl_lower)
            set asl_ch to char_at(asl_lower, asl_i)
            if text.index_of("abcdefghijklmnopqrstuvwxyz0123456789_", asl_ch) is not nothing then
                set asl_out to asl_out + asl_ch
                set asl_dash to no
            else
                if asl_out is not "" and asl_dash is no then
                    set asl_out to asl_out + "-"
                    set asl_dash to yes
                end
            end
            set asl_i to asl_i + 1
        end
        while ends_with(asl_out, "-") is yes
            set asl_out to text.slice(asl_out, 0, length(asl_out) - 1)
        end
        if asl_out is "" then
            give back "section"
        end
        give back asl_out
    end

    to unique_slug(asu_base, asu_used)
        if is_text(asu_base) is no then
            set asu_base to to_text(asu_base)
        end
        if is_list(asu_used) is no then
            set asu_used to []
        end
        set asu_candidate to asu_base
        set asu_n to 2
        while contains(asu_used, asu_candidate) is yes
            set asu_candidate to asu_base + "-" + to_text(asu_n)
            set asu_n to asu_n + 1
        end
        set asu_next to []
        for each asu_item in asu_used
            set asu_next to push(asu_next, asu_item)
        end
        set asu_next to push(asu_next, asu_candidate)
        give back {slug: asu_candidate, used: asu_next}
    end

    to heading_plain(ahp_text, ahp_defs)
        give back render_plain(parse_inlines(ahp_text, ahp_defs))
    end

    to collect_headings(ach_blocks, ach_defs, ach_out, ach_used)
        if is_list(ach_blocks) is no then
            set ach_blocks to []
        end
        if is_list(ach_defs) is no then
            set ach_defs to []
        end
        if is_list(ach_out) is no then
            set ach_out to []
        end
        if is_list(ach_used) is no then
            set ach_used to []
        end
        set ach_i to 0
        while ach_i < length(ach_blocks)
            set ach_block to ach_blocks[ach_i]
            if ach_block.kind is "heading" then
                set ach_text to heading_plain(ach_block.text, ach_defs)
                set ach_unique to unique_slug(slugify(ach_text), ach_used)
                set ach_used to ach_unique.used
                set ach_out to push(ach_out, {level: ach_block.level, text: ach_text, slug: ach_unique.slug})
            else if ach_block.kind is "block_quote" or ach_block.kind is "list" then
                set md_heading_frames to push(md_heading_frames, {blocks: ach_blocks, defs: ach_defs, out: ach_out, used: ach_used, i: ach_i, block: ach_block})
                set ach_child_blocks to []
                if ach_block.kind is "block_quote" then
                    set ach_child_blocks to ach_block.children
                else
                    for each ach_item_blocks in ach_block.items
                        set ach_child_blocks to chain(ach_child_blocks, ach_item_blocks)
                    end
                end
                set ach_child to AppMarkdown.collect_headings(ach_child_blocks, ach_defs, ach_out, ach_used)
                set ach_frame to md_heading_frames[length(md_heading_frames) - 1]
                set md_heading_frames to list_drop_last(md_heading_frames)
                set ach_blocks to ach_frame.blocks
                set ach_defs to ach_frame.defs
                set ach_out to ach_child.out
                set ach_used to ach_child.used
                set ach_i to ach_frame.i
                set ach_block to ach_frame.block
            end
            set ach_i to ach_i + 1
        end
        give back {out: ach_out, used: ach_used}
    end

    to outline(aol_source)
        set aol_parsed to source_blocks(aol_source)
        set aol_result to collect_headings(aol_parsed.blocks, aol_parsed.defs, [], [])
        give back aol_result.out
    end

    to toc_html(atc_source)
        set atc_entries to outline(atc_source)
        if length(atc_entries) is 0 then
            give back ""
        end
        set atc_levels to []
        set atc_parts to []
        for each atc_entry in atc_entries
            set atc_level to atc_entry.level
            while length(atc_levels) > 0
                if atc_level >= atc_levels[length(atc_levels) - 1] then
                    break
                end
                set atc_parts to push(atc_parts, "</li></ul>")
                set atc_levels to list_drop_last(atc_levels)
            end
            if length(atc_levels) is 0 then
                set atc_parts to push(atc_parts, "<ul>")
                set atc_levels to push(atc_levels, atc_level)
            else if atc_level > atc_levels[length(atc_levels) - 1] then
                set atc_parts to push(atc_parts, "<ul>")
                set atc_levels to push(atc_levels, atc_level)
            else
                set atc_parts to push(atc_parts, "</li>")
            end
            set atc_parts to push(atc_parts, "<li><a href=\"#" + escape_attr(atc_entry.slug) + "\">" + escape_html(atc_entry.text) + "</a>")
        end
        while length(atc_levels) > 0
            set atc_parts to push(atc_parts, "</li></ul>")
            set atc_levels to list_drop_last(atc_levels)
        end
        give back join(atc_parts, "")
    end

    to cache_verify(acv_path)
        import MarkdownStore
        set acv_loaded to MarkdownStore.cache_load(acv_path)
        if acv_loaded.status is "missing" then
            give back {ok: no, healthy: no, checked: 0, valid: 0, missing: 0, mismatched: 0, message: "No cache to verify."}
        end
        if acv_loaded.status is not "ok" then
            give back {ok: no, healthy: no, checked: 0, valid: 0, missing: 0, mismatched: 0, message: "Cache " + acv_loaded.status + ": cannot verify entries."}
        end
        set acv_entries to acv_loaded.cache.entries
        set acv_valid to 0
        set acv_missing to 0
        set acv_mismatched to 0
        for each acv_entry in acv_entries
            set acv_output to MarkdownStore.field_get(acv_entry, "output").value
            set acv_output_hash to MarkdownStore.field_get(acv_entry, "output_hash").value
            if is_text(acv_output) is no or acv_output is "" then
                set acv_missing to acv_missing + 1
            else if files.exists(acv_output) is no then
                set acv_missing to acv_missing + 1
            else
                set acv_read to MarkdownStore.read_status(acv_output)
                if acv_read.ok is no then
                    set acv_missing to acv_missing + 1
                else if is_text(acv_output_hash) is no or acv_output_hash is "" then
                    set acv_mismatched to acv_mismatched + 1
                else if MarkdownStore.hash_text(acv_read.text) is not acv_output_hash then
                    set acv_mismatched to acv_mismatched + 1
                else
                    set acv_valid to acv_valid + 1
                end
            end
        end
        set acv_healthy to no
        if acv_missing is 0 and acv_mismatched is 0 then
            set acv_healthy to yes
        end
        give back {ok: yes, healthy: acv_healthy, checked: length(acv_entries), valid: acv_valid, missing: acv_missing, mismatched: acv_mismatched, message: "Cache verify: " + to_text(acv_valid) + " ok, " + to_text(acv_missing) + " missing, " + to_text(acv_mismatched) + " mismatched."}
    end

    // ---- Option helpers ---------------------------------------------------
    to cli_bool(acb_value)
        if is_text(acb_value) is no then
            give back {found: no, value: no}
        end
        set acb_text to lowercase(trim(acb_value))
        if acb_text is "yes" or acb_text is "true" or acb_text is "on" or acb_text is "1" then
            give back {found: yes, value: yes}
        end
        if acb_text is "no" or acb_text is "false" or acb_text is "off" or acb_text is "0" then
            give back {found: yes, value: no}
        end
        give back {found: no, value: no}
    end

    to option_text(amot_options, amot_names, amot_default)
        import MarkdownStore
        if is_record(amot_options) is no then
            give back amot_default
        end
        for each amot_name in amot_names
            set amot_field to MarkdownStore.field_get(amot_options, amot_name)
            if amot_field.found is yes and is_text(amot_field.value) is yes then
                give back amot_field.value
            end
        end
        give back amot_default
    end

    to option_bool(amob_options, amob_names, amob_default)
        import MarkdownStore
        if is_record(amob_options) is no then
            give back amob_default
        end
        for each amob_name in amob_names
            set amob_field to MarkdownStore.field_get(amob_options, amob_name)
            if amob_field.found is yes then
                set amob_type to type_of(amob_field.value)
                if amob_type is "yes/no" then
                    give back amob_field.value
                end
                if amob_type is "number" then
                    give back amob_field.value is not 0
                end
                if amob_type is "text" then
                    set amob_parsed to cli_bool(amob_field.value)
                    if amob_parsed.found is yes then
                        give back amob_parsed.value
                    end
                end
                give back amob_default
            end
        end
        give back amob_default
    end

    to option_number(amon_options, amon_names, amon_default)
        import MarkdownStore
        if is_record(amon_options) is no then
            give back amon_default
        end
        for each amon_name in amon_names
            set amon_field to MarkdownStore.field_get(amon_options, amon_name)
            if amon_field.found is yes then
                set amon_value to MarkdownStore.number_or_nothing(amon_field.value)
                if amon_value is not nothing then
                    give back amon_value
                end
                give back amon_default
            end
        end
        give back amon_default
    end

    to render_document(adc_source, adc_options)
        set adc_title to option_text(adc_options, ["title"], "")
        if adc_title is "" then
            set adc_title to "Document"
        end
        set adc_lang to option_text(adc_options, ["lang", "language"], "en")
        set adc_css to option_text(adc_options, ["css", "stylesheet"], "")
        set adc_style to option_text(adc_options, ["style", "inline_css"], "")
        set adc_toc_on to option_bool(adc_options, ["toc"], no)
        set adc_anchor_on to option_bool(adc_options, ["anchor_ids", "anchors", "ids"], yes)
        set adc_safe_on to option_bool(adc_options, ["safe", "sanitize", "no_html"], no)
        set adc_parsed to source_blocks(adc_source)
        set md_anchor_ids to adc_anchor_on
        set md_anchor_used to []
        set md_safe_mode to adc_safe_on
        set adc_body to render_blocks(adc_parsed.blocks, adc_parsed.defs, no)
        set md_safe_mode to no
        set md_anchor_ids to no
        set adc_head_parts to []
        set adc_head_parts to push(adc_head_parts, "<meta charset=\"utf-8\" />")
        set adc_head_parts to push(adc_head_parts, "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\" />")
        set adc_head_parts to push(adc_head_parts, "<title>" + escape_html(adc_title) + "</title>")
        if adc_css is not "" then
            set adc_head_parts to push(adc_head_parts, "<link rel=\"stylesheet\" href=\"" + escape_attr(adc_css) + "\" />")
        end
        if adc_style is not "" then
            set adc_head_parts to push(adc_head_parts, "<style>\n" + adc_style + "\n</style>")
        end
        set adc_parts to []
        set adc_parts to push(adc_parts, "<!DOCTYPE html>")
        set adc_parts to push(adc_parts, "<html lang=\"" + escape_attr(adc_lang) + "\">")
        set adc_parts to push(adc_parts, "<head>")
        set adc_parts to push(adc_parts, join(adc_head_parts, "\n"))
        set adc_parts to push(adc_parts, "</head>")
        set adc_parts to push(adc_parts, "<body>")
        if adc_toc_on is yes then
            set adc_toc to toc_html(adc_source)
            if adc_toc is not "" then
                set adc_parts to push(adc_parts, "<nav class=\"toc\">")
                set adc_parts to push(adc_parts, adc_toc)
                set adc_parts to push(adc_parts, "</nav>")
            end
        end
        if adc_body is not "" then
            set adc_parts to push(adc_parts, adc_body)
        end
        set adc_parts to push(adc_parts, "</body>")
        set adc_parts to push(adc_parts, "</html>")
        give back join(adc_parts, "\n")
    end

    to render_document_to(adt_source, adt_output, adt_options)
        import MarkdownStore
        if adt_output is "" then
            give back {ok: no, output: "", message: "render --output needs a file path."}
        end
        if MarkdownStore.paths_equal(adt_source, adt_output) is yes then
            give back {ok: no, output: "", message: "render output must differ from the source file: " + adt_output}
        end
        set adt_doc to MarkdownStore.load_document(adt_source)
        if adt_doc.ok is no then
            give back {ok: no, output: "", message: adt_doc.error}
        end
        set adt_max_bytes to option_number(adt_options, ["max_bytes"], MARKDOWN_MAX_BYTES)
        if adt_max_bytes > 0 and length(bytes.from_text(adt_doc.text)) > adt_max_bytes then
            give back {ok: no, output: "", message: "document is too large (limit " + to_text(adt_max_bytes) + " bytes): " + adt_source}
        end
        set adt_html to render_document(adt_doc.text, adt_options)
        set adt_written to MarkdownStore.write_atomic(adt_output, adt_html)
        if adt_written.ok is no then
            give back {ok: no, output: "", message: adt_written.error}
        end
        give back {ok: yes, output: adt_html, message: "Rendered " + adt_source + " to " + adt_output + "."}
    end

    to cli_success(acs_output)
        give back {ok: yes, output: acs_output, message: ""}
    end

    to cli_error(ace_message)
        give back {ok: no, output: "", message: ace_message}
    end

    to expand_arguments(aea_arguments)
        set aea_out to []
        if is_list(aea_arguments) is no then
            give back aea_out
        end
        set aea_after_dash to no
        for each aea_arg in aea_arguments
            if aea_after_dash is yes then
                set aea_out to push(aea_out, aea_arg)
            else if aea_arg is "--" then
                set aea_after_dash to yes
                set aea_out to push(aea_out, aea_arg)
            else if starts_with(aea_arg, "--") is yes and text.index_of(aea_arg, "=") is not nothing then
                set aea_index to text.index_of(aea_arg, "=")
                if aea_index > 2 then
                    set aea_value to text.slice(aea_arg, aea_index + 1, length(aea_arg) - aea_index - 1)
                    if starts_with(aea_value, "--") is yes then
                        set aea_value to CLI_EQUALS_VALUE + aea_value
                    end
                    set aea_out to push(aea_out, text.slice(aea_arg, 0, aea_index))
                    set aea_out to push(aea_out, aea_value)
                else
                    set aea_out to push(aea_out, aea_arg)
                end
            else
                set aea_out to push(aea_out, aea_arg)
            end
        end
        give back aea_out
    end

    to bool_flag(abf_arguments, abf_index)
        if abf_index + 1 < length(abf_arguments) then
            if starts_with(abf_arguments[abf_index + 1], "-") is no then
                set abf_parsed to cli_bool(abf_arguments[abf_index + 1])
                if abf_parsed.found is yes then
                    give back {value: abf_parsed.value, next: abf_index + 2}
                end
            end
        end
        give back {value: yes, next: abf_index + 1}
    end

    to option_value(aov_arguments, aov_index, aov_name)
        if aov_index + 1 >= length(aov_arguments) then
            give back {ok: no, value: "", next: aov_index + 1, message: "Option " + aov_name + " needs a value."}
        end
        set aov_candidate to aov_arguments[aov_index + 1]
        if starts_with(aov_candidate, CLI_EQUALS_VALUE) is yes then
            set aov_marker to length(CLI_EQUALS_VALUE)
            give back {ok: yes, value: text.slice(aov_candidate, aov_marker, length(aov_candidate) - aov_marker), next: aov_index + 2, message: ""}
        end
        if starts_with(aov_candidate, "--") is yes then
            give back {ok: no, value: "", next: aov_index + 1, message: "Option " + aov_name + " needs a value."}
        end
        give back {ok: yes, value: aov_candidate, next: aov_index + 2, message: ""}
    end

    to build_defaults(abd_ignored)
        give back {source: "", output: "", cache: yes, cache_file: "", cache_backup: yes, lock: no, lock_file: "", prune: no, flat: no, lenient: no, max_bytes: MARKDOWN_MAX_BYTES, max_files: MARKDOWN_MAX_FILES, max_depth: 64, include_hidden: no, fail_empty: no, standalone: no, title: "", lang: "en", css: "", style: "", toc: no, anchor_ids: yes, safe: no, dry_run: no, report_json: no, content: "", content_set: no, text_file: "", expected: "", backup: no, recover: no, session: "", json: no, help: no}
    end

    to parse_build_options(apb_arguments, apb_start)
        import MarkdownStore
        set apb_options to build_defaults(0)
        set apb_positionals to []
        if is_list(apb_arguments) is no then
            give back {ok: yes, options: apb_options, positionals: apb_positionals, message: ""}
        end
        if is_number(apb_start) is no then
            set apb_start to 0
        end
        set apb_i to apb_start
        while apb_i < length(apb_arguments)
            set apb_arg to apb_arguments[apb_i]
            if apb_arg is "--" then
                set apb_i to apb_i + 1
                while apb_i < length(apb_arguments)
                    set apb_positionals to push(apb_positionals, apb_arguments[apb_i])
                    set apb_i to apb_i + 1
                end
            else if starts_with(apb_arg, "--") is yes then
                if apb_arg is "--help" or apb_arg is "-h" then
                    set apb_options.help to yes
                    set apb_i to apb_i + 1
                else if apb_arg is "--source" or apb_arg is "--from" or apb_arg is "--input" or apb_arg is "--source-dir" then
                    set apb_value to option_value(apb_arguments, apb_i, apb_arg)
                    if apb_value.ok is no then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: apb_value.message}
                    end
                    set apb_options.source to apb_value.value
                    set apb_i to apb_value.next
                else if apb_arg is "--output" or apb_arg is "--out" or apb_arg is "--to" or apb_arg is "--output-dir" then
                    set apb_value to option_value(apb_arguments, apb_i, apb_arg)
                    if apb_value.ok is no then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: apb_value.message}
                    end
                    set apb_options.output to apb_value.value
                    set apb_i to apb_value.next
                else if apb_arg is "--cache" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    set apb_options.cache to apb_flag.value
                    set apb_i to apb_flag.next
                else if apb_arg is "--no-cache" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    if apb_flag.value is yes then
                        set apb_options.cache to no
                    else
                        set apb_options.cache to yes
                    end
                    set apb_i to apb_flag.next
                else if apb_arg is "--cache-file" or apb_arg is "--cache-path" then
                    set apb_value to option_value(apb_arguments, apb_i, apb_arg)
                    if apb_value.ok is no then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: apb_value.message}
                    end
                    set apb_options.cache_file to apb_value.value
                    set apb_i to apb_value.next
                else if apb_arg is "--cache-backup" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    set apb_options.cache_backup to apb_flag.value
                    set apb_i to apb_flag.next
                else if apb_arg is "--no-cache-backup" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    if apb_flag.value is yes then
                        set apb_options.cache_backup to no
                    else
                        set apb_options.cache_backup to yes
                    end
                    set apb_i to apb_flag.next
                else if apb_arg is "--lock" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    set apb_options.lock to apb_flag.value
                    set apb_i to apb_flag.next
                else if apb_arg is "--no-lock" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    if apb_flag.value is yes then
                        set apb_options.lock to no
                    else
                        set apb_options.lock to yes
                    end
                    set apb_i to apb_flag.next
                else if apb_arg is "--lock-file" then
                    set apb_value to option_value(apb_arguments, apb_i, apb_arg)
                    if apb_value.ok is no then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: apb_value.message}
                    end
                    set apb_options.lock_file to apb_value.value
                    set apb_i to apb_value.next
                else if apb_arg is "--session" then
                    set apb_value to option_value(apb_arguments, apb_i, apb_arg)
                    if apb_value.ok is no then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: apb_value.message}
                    end
                    set apb_options.session to apb_value.value
                    set apb_i to apb_value.next
                else if apb_arg is "--prune" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    set apb_options.prune to apb_flag.value
                    set apb_i to apb_flag.next
                else if apb_arg is "--no-prune" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    if apb_flag.value is yes then
                        set apb_options.prune to no
                    else
                        set apb_options.prune to yes
                    end
                    set apb_i to apb_flag.next
                else if apb_arg is "--flat" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    set apb_options.flat to apb_flag.value
                    set apb_i to apb_flag.next
                else if apb_arg is "--no-flat" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    if apb_flag.value is yes then
                        set apb_options.flat to no
                    else
                        set apb_options.flat to yes
                    end
                    set apb_i to apb_flag.next
                else if apb_arg is "--lenient" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    set apb_options.lenient to apb_flag.value
                    set apb_i to apb_flag.next
                else if apb_arg is "--strict" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    if apb_flag.value is yes then
                        set apb_options.lenient to no
                    else
                        set apb_options.lenient to yes
                    end
                    set apb_i to apb_flag.next
                else if apb_arg is "--standalone" or apb_arg is "--document" or apb_arg is "--html" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    set apb_options.standalone to apb_flag.value
                    set apb_i to apb_flag.next
                else if apb_arg is "--title" then
                    set apb_value to option_value(apb_arguments, apb_i, apb_arg)
                    if apb_value.ok is no then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: apb_value.message}
                    end
                    set apb_options.title to apb_value.value
                    set apb_i to apb_value.next
                else if apb_arg is "--lang" or apb_arg is "--language" then
                    set apb_value to option_value(apb_arguments, apb_i, apb_arg)
                    if apb_value.ok is no then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: apb_value.message}
                    end
                    set apb_options.lang to apb_value.value
                    set apb_i to apb_value.next
                else if apb_arg is "--css" or apb_arg is "--stylesheet" then
                    set apb_value to option_value(apb_arguments, apb_i, apb_arg)
                    if apb_value.ok is no then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: apb_value.message}
                    end
                    set apb_options.css to apb_value.value
                    set apb_i to apb_value.next
                else if apb_arg is "--style" or apb_arg is "--inline-css" then
                    set apb_value to option_value(apb_arguments, apb_i, apb_arg)
                    if apb_value.ok is no then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: apb_value.message}
                    end
                    set apb_options.style to apb_value.value
                    set apb_i to apb_value.next
                else if apb_arg is "--toc" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    set apb_options.toc to apb_flag.value
                    set apb_i to apb_flag.next
                else if apb_arg is "--no-toc" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    if apb_flag.value is yes then
                        set apb_options.toc to no
                    else
                        set apb_options.toc to yes
                    end
                    set apb_i to apb_flag.next
                else if apb_arg is "--safe" or apb_arg is "--sanitize" or apb_arg is "--no-html" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    set apb_options.safe to apb_flag.value
                    set apb_i to apb_flag.next
                else if apb_arg is "--unsafe" or apb_arg is "--raw-html" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    if apb_flag.value is yes then
                        set apb_options.safe to no
                    else
                        set apb_options.safe to yes
                    end
                    set apb_i to apb_flag.next
                else if apb_arg is "--ids" or apb_arg is "--anchors" or apb_arg is "--anchor-ids" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    set apb_options.anchor_ids to apb_flag.value
                    set apb_i to apb_flag.next
                else if apb_arg is "--no-ids" or apb_arg is "--no-anchors" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    if apb_flag.value is yes then
                        set apb_options.anchor_ids to no
                    else
                        set apb_options.anchor_ids to yes
                    end
                    set apb_i to apb_flag.next
                else if apb_arg is "--dry-run" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    set apb_options.dry_run to apb_flag.value
                    set apb_i to apb_flag.next
                else if apb_arg is "--report-json" or apb_arg is "--json" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    set apb_options.report_json to apb_flag.value
                    set apb_options.json to apb_flag.value
                    set apb_i to apb_flag.next
                else if apb_arg is "--text" or apb_arg is "--content" then
                    set apb_value to option_value(apb_arguments, apb_i, apb_arg)
                    if apb_value.ok is no then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: apb_value.message}
                    end
                    set apb_options.content to apb_value.value
                    set apb_options.content_set to yes
                    set apb_i to apb_value.next
                else if apb_arg is "--text-file" then
                    set apb_value to option_value(apb_arguments, apb_i, apb_arg)
                    if apb_value.ok is no then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: apb_value.message}
                    end
                    set apb_options.text_file to apb_value.value
                    set apb_i to apb_value.next
                else if apb_arg is "--expected" then
                    set apb_value to option_value(apb_arguments, apb_i, apb_arg)
                    if apb_value.ok is no then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: apb_value.message}
                    end
                    set apb_options.expected to apb_value.value
                    set apb_i to apb_value.next
                else if apb_arg is "--backup" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    set apb_options.backup to apb_flag.value
                    set apb_i to apb_flag.next
                else if apb_arg is "--recover" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    set apb_options.recover to apb_flag.value
                    set apb_i to apb_flag.next
                else if apb_arg is "--no-backup" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    if apb_flag.value is yes then
                        set apb_options.backup to no
                    else
                        set apb_options.backup to yes
                    end
                    set apb_i to apb_flag.next
                else if apb_arg is "--max-bytes" then
                    set apb_value to option_value(apb_arguments, apb_i, apb_arg)
                    if apb_value.ok is no then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: apb_value.message}
                    end
                    set apb_number to MarkdownStore.number_or_nothing(apb_value.value)
                    if apb_number is nothing then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: "Option --max-bytes needs a positive number."}
                    end
                    if apb_number < 1 then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: "Option --max-bytes needs a positive number."}
                    end
                    set apb_options.max_bytes to floor(apb_number)
                    set apb_i to apb_value.next
                else if apb_arg is "--max-files" then
                    set apb_value to option_value(apb_arguments, apb_i, apb_arg)
                    if apb_value.ok is no then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: apb_value.message}
                    end
                    set apb_number to MarkdownStore.number_or_nothing(apb_value.value)
                    if apb_number is nothing then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: "Option --max-files needs a positive number."}
                    end
                    if apb_number < 1 then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: "Option --max-files needs a positive number."}
                    end
                    set apb_options.max_files to floor(apb_number)
                    set apb_i to apb_value.next
                else if apb_arg is "--max-depth" then
                    set apb_value to option_value(apb_arguments, apb_i, apb_arg)
                    if apb_value.ok is no then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: apb_value.message}
                    end
                    set apb_number to MarkdownStore.number_or_nothing(apb_value.value)
                    if apb_number is nothing then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: "Option --max-depth needs a non-negative number."}
                    end
                    if apb_number < 0 then
                        give back {ok: no, options: apb_options, positionals: apb_positionals, message: "Option --max-depth needs a non-negative number."}
                    end
                    set apb_options.max_depth to floor(apb_number)
                    set apb_i to apb_value.next
                else if apb_arg is "--include-hidden" or apb_arg is "--hidden" or apb_arg is "--all" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    set apb_options.include_hidden to apb_flag.value
                    set apb_i to apb_flag.next
                else if apb_arg is "--no-include-hidden" or apb_arg is "--no-hidden" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    if apb_flag.value is yes then
                        set apb_options.include_hidden to no
                    else
                        set apb_options.include_hidden to yes
                    end
                    set apb_i to apb_flag.next
                else if apb_arg is "--fail-empty" or apb_arg is "--require-sources" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    set apb_options.fail_empty to apb_flag.value
                    set apb_i to apb_flag.next
                else if apb_arg is "--allow-empty" then
                    set apb_flag to bool_flag(apb_arguments, apb_i)
                    if apb_flag.value is yes then
                        set apb_options.fail_empty to no
                    else
                        set apb_options.fail_empty to yes
                    end
                    set apb_i to apb_flag.next
                else
                    give back {ok: no, options: apb_options, positionals: apb_positionals, message: "Unknown option: " + apb_arg}
                end
            else if apb_arg is "-h" then
                set apb_options.help to yes
                set apb_i to apb_i + 1
            else if starts_with(apb_arg, "-") is yes then
                give back {ok: no, options: apb_options, positionals: apb_positionals, message: "Unknown option: " + apb_arg}
            else
                set apb_positionals to push(apb_positionals, apb_arg)
                set apb_i to apb_i + 1
            end
        end
        give back {ok: yes, options: apb_options, positionals: apb_positionals, message: ""}
    end

    // ---- Build path helpers -----------------------------------------------
    to is_markdown_name(amn_name)
        if is_text(amn_name) is no then
            give back no
        end
        set amn_lower to lowercase(amn_name)
        for each amn_ext in MARKDOWN_EXTENSIONS
            if ends_with(amn_lower, amn_ext) is yes then
                give back yes
            end
        end
        give back no
    end

    to base_name(abn_path)
        if is_text(abn_path) is no then
            give back ""
        end
        set abn_text to text.replace(abn_path, "\\", "/")
        set abn_i to length(abn_text) - 1
        while abn_i >= 0 and char_at(abn_text, abn_i) is not "/"
            set abn_i to abn_i - 1
        end
        give back text.slice(abn_text, abn_i + 1, length(abn_text) - abn_i - 1)
    end

    to relative_to(art_full, art_root)
        if is_text(art_full) is no then
            give back ""
        end
        if is_text(art_root) is no then
            set art_root to ""
        end
        set art_full_text to text.replace(art_full, "\\", "/")
        set art_root_text to text.replace(art_root, "\\", "/")
        while length(art_root_text) > 1 and ends_with(art_root_text, "/") is yes
            set art_root_text to text.slice(art_root_text, 0, length(art_root_text) - 1)
        end
        if art_root_text is "." or art_root_text is "" then
            give back art_full_text
        end
        if starts_with(art_full_text, art_root_text + "/") is yes then
            give back text.slice(art_full_text, length(art_root_text) + 1, length(art_full_text) - length(art_root_text) - 1)
        end
        give back base_name(art_full)
    end

    to html_name(ahn_rel, ahn_flat)
        if is_text(ahn_rel) is no then
            give back ""
        end
        set ahn_text to text.replace(ahn_rel, "\\", "/")
        if ahn_flat is yes then
            set ahn_text to text.replace(ahn_text, "/", "-")
        end
        set ahn_i to length(ahn_text) - 1
        while ahn_i >= 0
            set ahn_ch to char_at(ahn_text, ahn_i)
            if ahn_ch is "." then
                give back text.slice(ahn_text, 0, ahn_i) + ".html"
            end
            if ahn_ch is "/" then
                break
            end
            set ahn_i to ahn_i - 1
        end
        give back ahn_text + ".html"
    end

    to collect_markdown(acm_root, acm_skip, acm_hidden, acm_max_depth)
        import MarkdownStore
        set acm_out to []
        if is_text(acm_root) is no then
            give back acm_out
        end
        if trim(acm_root) is "" then
            give back acm_out
        end
        if is_text(acm_skip) is no then
            set acm_skip to ""
        end
        set acm_stack to [{path: acm_root, depth: 0}]
        set acm_skipped to 0
        while length(acm_stack) > 0
            set acm_current to acm_stack[length(acm_stack) - 1]
            set acm_stack to list_drop_last(acm_stack)
            if acm_current.depth <= acm_max_depth then
                set acm_names_raw to []
                try
                    set acm_names_raw to path.list(acm_current.path)
                catch acm_error
                    set acm_names_raw to []
                end
                set acm_names to []
                for each acm_name_value in acm_names_raw
                    set acm_names to push(acm_names, to_text(acm_name_value))
                end
                set acm_names to sort(acm_names)
                for each acm_name in acm_names
                    set acm_include to yes
                    if starts_with(acm_name, ".") is yes and acm_hidden is no then
                        set acm_include to no
                    end
                    if acm_include is yes then
                        set acm_full to to_text(path.join(acm_current.path, acm_name))
                        set acm_skip_hit to no
                        if acm_skip is not "" then
                            if MarkdownStore.paths_equal(acm_skip, acm_root) is no then
                                if MarkdownStore.path_within(acm_full, acm_skip) is yes then
                                    set acm_skip_hit to yes
                                end
                            end
                        end
                        if acm_skip_hit is yes then
                            set acm_skipped to acm_skipped + 1
                        else if MarkdownStore.path_is_directory(acm_full) is yes then
                            if acm_current.depth < acm_max_depth then
                                set acm_stack to push(acm_stack, {path: acm_full, depth: acm_current.depth + 1})
                            end
                        else if is_markdown_name(acm_name) is yes then
                            set acm_out to push(acm_out, acm_full)
                        end
                    end
                end
            end
        end
        give back sort(acm_out)
    end

    to build_cache_path(bcp_source, bcp_output, bcp_is_dir, bcp_cache_file)
        if bcp_cache_file is not "" then
            give back bcp_cache_file
        end
        if bcp_is_dir is yes then
            give back to_text(path.join(bcp_output, MARKDOWN_CACHE_FILE))
        end
        give back bcp_output + ".cache.json"
    end

    to cache_option_path(acp_options)
        import MarkdownStore
        set acp_file to option_text(acp_options, ["cache_file", "cache_path"], "")
        if acp_file is not "" then
            give back acp_file
        end
        set acp_output to option_text(acp_options, ["output", "output_dir", "out"], "")
        if acp_output is not "" then
            if MarkdownStore.path_is_directory(acp_output) is yes or ends_with(acp_output, "/") is yes then
                give back to_text(path.join(acp_output, MARKDOWN_CACHE_FILE))
            end
            give back acp_output + ".cache.json"
        end
        give back MARKDOWN_CACHE_FILE
    end

    to lock_option_path(alop_options)
        set alop_lock to option_text(alop_options, ["lock_file"], "")
        if alop_lock is not "" then
            give back alop_lock
        end
        give back cache_option_path(alop_options) + ".lock"
    end

    // ---- Render and build -------------------------------------------------
    to render_to(amrt_source, amrt_output)
        import MarkdownStore
        if amrt_output is "" then
            give back {ok: no, output: "", message: "render --output needs a file path.", source_hash: "", output_hash: "", path: ""}
        end
        if MarkdownStore.paths_equal(amrt_source, amrt_output) is yes then
            give back {ok: no, output: "", message: "render output must differ from the source file: " + amrt_output, source_hash: "", output_hash: "", path: ""}
        end
        set amrt_doc to MarkdownStore.load_document(amrt_source)
        if amrt_doc.ok is no then
            give back {ok: no, output: "", message: amrt_doc.error, source_hash: "", output_hash: "", path: ""}
        end
        set amrt_html to render(amrt_doc.text)
        set amrt_written to MarkdownStore.write_atomic(amrt_output, amrt_html)
        if amrt_written.ok is no then
            give back {ok: no, output: "", message: amrt_written.error, source_hash: amrt_doc.hash, output_hash: "", path: ""}
        end
        give back {ok: yes, output: amrt_html, message: "Rendered " + amrt_source + " to " + amrt_output + ".", source_hash: amrt_doc.hash, output_hash: MarkdownStore.hash_text(amrt_html), path: amrt_output}
    end

    to render_to_mode(amrtm_source, amrtm_output, amrtm_options)
        import MarkdownStore
        if amrtm_output is "" then
            give back {ok: no, output: "", message: "render --output needs a file path.", source_hash: "", output_hash: "", path: ""}
        end
        if MarkdownStore.paths_equal(amrtm_source, amrtm_output) is yes then
            give back {ok: no, output: "", message: "render output must differ from the source file: " + amrtm_output, source_hash: "", output_hash: "", path: ""}
        end
        set amrtm_doc to MarkdownStore.load_document(amrtm_source)
        if amrtm_doc.ok is no then
            give back {ok: no, output: "", message: amrtm_doc.error, source_hash: "", output_hash: "", path: ""}
        end
        set amrtm_max_bytes to option_number(amrtm_options, ["max_bytes"], MARKDOWN_MAX_BYTES)
        if amrtm_max_bytes > 0 and length(bytes.from_text(amrtm_doc.text)) > amrtm_max_bytes then
            give back {ok: no, output: "", message: "document is too large (limit " + to_text(amrtm_max_bytes) + " bytes): " + amrtm_source, source_hash: amrtm_doc.hash, output_hash: "", path: ""}
        end
        set amrtm_safe to option_bool(amrtm_options, ["safe", "sanitize", "no_html"], no)
        set amrtm_html to render_mode(amrtm_doc.text, amrtm_safe)
        set amrtm_written to MarkdownStore.write_atomic(amrtm_output, amrtm_html)
        if amrtm_written.ok is no then
            give back {ok: no, output: "", message: amrtm_written.error, source_hash: amrtm_doc.hash, output_hash: "", path: ""}
        end
        give back {ok: yes, output: amrtm_html, message: "Rendered " + amrtm_source + " to " + amrtm_output + ".", source_hash: amrtm_doc.hash, output_hash: MarkdownStore.hash_text(amrtm_html), path: amrtm_output}
    end

    to build_execute(abe_options)
        import MarkdownStore
        set abe_source to option_text(abe_options, ["source", "source_dir", "input"], "")
        set abe_output to option_text(abe_options, ["output", "output_dir", "out"], "")
        set abe_cache_on to option_bool(abe_options, ["cache"], yes)
        set abe_cache_file to option_text(abe_options, ["cache_file", "cache_path"], "")
        set abe_backup_on to option_bool(abe_options, ["cache_backup"], yes)
        set abe_prune_on to option_bool(abe_options, ["prune"], no)
        set abe_flat_on to option_bool(abe_options, ["flat"], no)
        set abe_lenient_on to option_bool(abe_options, ["lenient"], no)
        set abe_max_bytes to option_number(abe_options, ["max_bytes"], MARKDOWN_MAX_BYTES)
        set abe_max_files to option_number(abe_options, ["max_files"], MARKDOWN_MAX_FILES)
        if abe_max_files < 1 then
            set abe_max_files to MARKDOWN_MAX_FILES
        end
        set abe_max_depth to option_number(abe_options, ["max_depth"], 64)
        if abe_max_depth < 0 then
            set abe_max_depth to 64
        end
        set abe_include_hidden to option_bool(abe_options, ["include_hidden", "hidden"], no)
        set abe_fail_empty to option_bool(abe_options, ["fail_empty", "require_sources"], no)
        set abe_standalone_on to option_bool(abe_options, ["standalone", "document", "html"], no)
        set abe_title to option_text(abe_options, ["title"], "")
        set abe_lang to option_text(abe_options, ["lang", "language"], "en")
        set abe_css to option_text(abe_options, ["css", "stylesheet"], "")
        set abe_style to option_text(abe_options, ["style", "inline_css"], "")
        set abe_toc_on to option_bool(abe_options, ["toc"], no)
        set abe_anchor_on to option_bool(abe_options, ["anchor_ids", "anchors", "ids"], yes)
        set abe_safe_on to option_bool(abe_options, ["safe", "sanitize", "no_html"], no)
        set abe_dry_run to option_bool(abe_options, ["dry_run"], no)
        if abe_source is "" then
            give back {ok: no, built: 0, skipped: 0, removed: 0, errors: [], message: "build needs --source.", cache_path: "", lock_path: "", cache_status: "missing"}
        end
        if abe_output is "" then
            give back {ok: no, built: 0, skipped: 0, removed: 0, errors: [], message: "build needs --output.", cache_path: "", lock_path: "", cache_status: "missing"}
        end
        if files.exists(abe_source) is no then
            give back {ok: no, built: 0, skipped: 0, removed: 0, errors: [], message: "Source not found: " + abe_source, cache_path: "", lock_path: "", cache_status: "missing"}
        end
        set abe_source_is_dir to MarkdownStore.path_is_directory(abe_source)
        if abe_source_is_dir is yes then
            if MarkdownStore.path_is_directory(abe_output) is no then
                give back {ok: no, built: 0, skipped: 0, removed: 0, errors: [], message: "Output directory does not exist: " + abe_output, cache_path: "", lock_path: "", cache_status: "missing"}
            end
        else if MarkdownStore.paths_equal(abe_source, abe_output) is yes then
            give back {ok: no, built: 0, skipped: 0, removed: 0, errors: [], message: "Output path must differ from the source file: " + abe_output, cache_path: "", lock_path: "", cache_status: "missing"}
        end
        set abe_cache_path to build_cache_path(abe_source, abe_output, abe_source_is_dir, abe_cache_file)
        if abe_cache_on is yes and abe_source_is_dir is no and MarkdownStore.paths_equal(abe_cache_path, abe_source) is yes then
            give back {ok: no, built: 0, skipped: 0, removed: 0, errors: [], message: "Cache path must differ from the source file: " + abe_cache_path, cache_path: abe_cache_path, lock_path: "", cache_status: "missing"}
        end
        set abe_cache_status to "disabled"
        set abe_entries to []
        if abe_cache_on is yes then
            set abe_loaded_cache to MarkdownStore.cache_load_with_recovery(abe_cache_path)
            set abe_cache_status to abe_loaded_cache.status
            set abe_entries to abe_loaded_cache.cache.entries
        end
        if abe_source_is_dir is yes then
            set abe_files to collect_markdown(abe_source, abe_output, abe_include_hidden, abe_max_depth)
        else
            set abe_files to [abe_source]
        end
        if length(abe_files) > abe_max_files then
            give back {ok: no, built: 0, skipped: 0, removed: 0, errors: [], message: "Build contains " + to_text(length(abe_files)) + " source(s), which exceeds the limit of " + to_text(abe_max_files) + ". Raise it with --max-files.", cache_path: abe_cache_path, lock_path: "", cache_status: abe_cache_status, dry_run: abe_dry_run}
        end
        if length(abe_files) is 0 and abe_fail_empty is yes then
            give back {ok: no, built: 0, skipped: 0, removed: 0, errors: [], message: "Build found no Markdown sources in " + abe_source + ".", cache_path: abe_cache_path, lock_path: "", cache_status: abe_cache_status, dry_run: abe_dry_run}
        end
        set abe_planned to []
        set abe_collision_paths to []
        for each abe_plan_file in abe_files
            set abe_plan_rel to relative_to(abe_plan_file, abe_source)
            set abe_plan_name to html_name(abe_plan_rel, abe_flat_on)
            set abe_plan_output to abe_output
            if abe_source_is_dir is yes then
                set abe_plan_output to to_text(path.join(abe_output, abe_plan_name))
            end
            set abe_plan_duplicate to no
            for each abe_plan_prev in abe_planned
                if abe_plan_prev.output is abe_plan_output then
                    set abe_plan_duplicate to yes
                end
            end
            if abe_plan_duplicate is yes then
                if contains(abe_collision_paths, abe_plan_output) is no then
                    set abe_collision_paths to push(abe_collision_paths, abe_plan_output)
                end
                set abe_planned to push(abe_planned, {file: abe_plan_file, output: abe_plan_output, blocked: yes})
            else
                set abe_planned to push(abe_planned, {file: abe_plan_file, output: abe_plan_output, blocked: no})
            end
        end
        if length(abe_collision_paths) > 0 and abe_lenient_on is no then
            give back {ok: no, built: 0, skipped: 0, removed: 0, errors: [], message: "Output collision: multiple sources map to " + abe_collision_paths[0] + ".", cache_path: abe_cache_path, lock_path: "", cache_status: abe_cache_status, dry_run: abe_dry_run}
        end
        if abe_cache_on is yes then
            if MarkdownStore.path_is_directory(abe_cache_path) is yes then
                give back {ok: no, built: 0, skipped: 0, removed: 0, errors: [], message: "Cache path is a directory: " + abe_cache_path + ". Choose a different --cache-file.", cache_path: abe_cache_path, lock_path: "", cache_status: abe_cache_status, dry_run: abe_dry_run}
            end
            set abe_cache_conflict to ""
            for each abe_plan in abe_planned
                if MarkdownStore.paths_equal(abe_cache_path, abe_plan.output) is yes then
                    set abe_cache_conflict to abe_plan.output
                end
            end
            if abe_cache_conflict is "" then
                for each abe_file in abe_files
                    if MarkdownStore.paths_equal(abe_cache_path, abe_file) is yes then
                        set abe_cache_conflict to abe_file
                    end
                end
            end
            if abe_cache_conflict is not "" then
                give back {ok: no, built: 0, skipped: 0, removed: 0, errors: [], message: "Cache path collides with " + abe_cache_conflict + ". Choose a different --cache-file.", cache_path: abe_cache_path, lock_path: "", cache_status: abe_cache_status, dry_run: abe_dry_run}
            end
        end
        set abe_missing_dirs to []
        if abe_lenient_on is no and abe_dry_run is no then
            for each abe_plan in abe_planned
                set abe_plan_parent_value to nothing
                try
                    set abe_plan_parent_value to path.parent(abe_plan.output)
                catch abe_parent_error
                    set abe_plan_parent_value to nothing
                end
                set abe_plan_parent to ""
                if abe_plan_parent_value is not nothing then
                    set abe_plan_parent to to_text(abe_plan_parent_value)
                end
                if abe_plan_parent is not "" then
                    if files.exists(abe_plan_parent) is no then
                        if contains(abe_missing_dirs, abe_plan_parent) is no then
                            set abe_missing_dirs to push(abe_missing_dirs, abe_plan_parent)
                        end
                    end
                end
            end
        end
        if length(abe_missing_dirs) > 0 then
            give back {ok: no, built: 0, skipped: 0, removed: 0, errors: [], message: "Output directory does not exist: " + abe_missing_dirs[0] + ". Create it or use --flat.", cache_path: abe_cache_path, lock_path: "", cache_status: abe_cache_status, dry_run: abe_dry_run}
        end
        set abe_seen to []
        set abe_built to 0
        set abe_skipped to 0
        set abe_removed to 0
        set abe_errors to []
        set abe_abort to ""
        for each abe_file in abe_files
            if abe_abort is "" then
                set abe_seen to push(abe_seen, abe_file)
                set abe_file_blocked to no
                for each abe_plan in abe_planned
                    if abe_plan.file is abe_file then
                        set abe_file_blocked to abe_plan.blocked
                    end
                end
                if abe_file_blocked is yes then
                    set abe_doc to {ok: no, kind: "collision", text: "", hash: "", error: "output collision: " + abe_file + " maps to an output already produced by an earlier source"}
                else
                    set abe_doc to MarkdownStore.load_document(abe_file)
                end
                if abe_doc.ok is no then
                    if abe_lenient_on is yes then
                        set abe_errors to push(abe_errors, abe_doc.error)
                    else
                        set abe_abort to abe_doc.error
                    end
                else if abe_max_bytes > 0 and length(bytes.from_text(abe_doc.text)) > abe_max_bytes then
                    if abe_lenient_on is yes then
                        set abe_errors to push(abe_errors, "file is too large (limit " + to_text(abe_max_bytes) + " bytes): " + abe_file)
                    else
                        set abe_abort to "file is too large (limit " + to_text(abe_max_bytes) + " bytes): " + abe_file
                    end
                else
                    set abe_rel to relative_to(abe_file, abe_source)
                    set abe_out_name to html_name(abe_rel, abe_flat_on)
                    set abe_out_path to abe_output
                    if abe_source_is_dir is yes then
                        set abe_out_path to to_text(path.join(abe_output, abe_out_name))
                    end
                    set abe_render_key to "fragment|safe=" + to_text(abe_safe_on)
                    if abe_standalone_on is yes then
                        set abe_render_key to "document|" + abe_title + "|" + abe_lang + "|" + abe_css + "|" + abe_style + "|" + to_text(abe_toc_on) + "|" + to_text(abe_anchor_on) + "|safe=" + to_text(abe_safe_on)
                    end
                    set abe_fingerprint to MarkdownStore.hash_text("app-markdown|" + APP_VERSION + "|" + abe_render_key + "|" + abe_doc.hash + "|" + abe_out_path)
                    set abe_existing to nothing
                    if abe_cache_on is yes then
                        set abe_existing to MarkdownStore.cache_find({version: 1, entries: abe_entries}, abe_file)
                    end
                    set abe_skip to no
                    if abe_existing is not nothing then
                        set abe_existing_fp to MarkdownStore.field_get(abe_existing, "fingerprint")
                        set abe_existing_hash to MarkdownStore.field_get(abe_existing, "output_hash")
                        if abe_existing_fp.found is yes and abe_existing_fp.value is abe_fingerprint then
                            if abe_existing_hash.found is yes and is_text(abe_existing_hash.value) is yes then
                                if files.exists(abe_out_path) is yes then
                                    set abe_out_read to MarkdownStore.read_status(abe_out_path)
                                    if abe_out_read.ok is yes and MarkdownStore.hash_text(abe_out_read.text) is abe_existing_hash.value then
                                        set abe_skip to yes
                                    end
                                end
                            end
                        end
                    end
                    if abe_skip is yes then
                        set abe_skipped to abe_skipped + 1
                    else if abe_dry_run is yes then
                        set abe_built to abe_built + 1
                    else
                        set abe_html to ""
                        if abe_standalone_on is yes then
                            set abe_doc_options to {title: abe_title, lang: abe_lang, css: abe_css, style: abe_style, toc: abe_toc_on, anchor_ids: abe_anchor_on, safe: abe_safe_on}
                            set abe_html to render_document(abe_doc.text, abe_doc_options)
                        else
                            set abe_html to render_mode(abe_doc.text, abe_safe_on)
                        end
                        set abe_written to MarkdownStore.write_atomic(abe_out_path, abe_html)
                        if abe_written.ok is no then
                            if abe_lenient_on is yes then
                                set abe_errors to push(abe_errors, abe_written.error)
                            else
                                set abe_abort to abe_written.error
                            end
                        else
                            set abe_built to abe_built + 1
                            if abe_cache_on is yes then
                                set abe_entry to {source: abe_file, fingerprint: abe_fingerprint, source_hash: abe_doc.hash, output: abe_out_path, output_hash: MarkdownStore.hash_text(abe_html)}
                                set abe_entries to MarkdownStore.cache_put(abe_entries, abe_entry)
                            end
                        end
                    end
                end
            end
        end
        if abe_abort is not "" then
            give back {ok: no, built: abe_built, skipped: abe_skipped, removed: 0, errors: abe_errors, message: abe_abort, cache_path: abe_cache_path, lock_path: "", cache_status: abe_cache_status, dry_run: abe_dry_run}
        end
        if abe_cache_on is yes and abe_prune_on is yes then
            set abe_output_root to abe_output
            if abe_source_is_dir is no then
                set abe_output_root to to_text(path.parent(abe_output))
            end
            set abe_kept to []
            for each abe_entry in abe_entries
                set abe_entry_source to MarkdownStore.field_get(abe_entry, "source").value
                if contains(abe_seen, abe_entry_source) is yes then
                    set abe_kept to push(abe_kept, abe_entry)
                else
                    set abe_entry_output to MarkdownStore.field_get(abe_entry, "output").value
                    if is_text(abe_entry_output) is yes and MarkdownStore.path_within(abe_entry_output, abe_output_root) is yes then
                        if abe_dry_run is no and files.exists(abe_entry_output) is yes then
                            MarkdownStore.remove_quiet(abe_entry_output)
                        end
                    end
                    set abe_removed to abe_removed + 1
                end
            end
            set abe_entries to abe_kept
        end
        if abe_cache_on is yes and abe_dry_run is no then
            set abe_to_save to {version: 1, entries: abe_entries}
            if abe_backup_on is yes then
                set abe_saved to MarkdownStore.cache_save_with_backup(abe_cache_path, abe_to_save)
            else
                set abe_saved to MarkdownStore.cache_save(abe_cache_path, MarkdownStore.cache_seal(abe_to_save))
            end
            if abe_saved.ok is no then
                give back {ok: no, built: abe_built, skipped: abe_skipped, removed: abe_removed, errors: abe_errors, message: abe_saved.message, cache_path: abe_cache_path, lock_path: "", cache_status: abe_cache_status, dry_run: abe_dry_run}
            end
        end
        set abe_message to "Built " + to_text(abe_built) + " file(s), skipped " + to_text(abe_skipped) + ", removed " + to_text(abe_removed) + "."
        if abe_dry_run is yes then
            set abe_message to "Would build " + to_text(abe_built) + " file(s), skipped " + to_text(abe_skipped) + ", removed " + to_text(abe_removed) + "."
        end
        if length(abe_errors) > 0 then
            set abe_message to abe_message + " " + to_text(length(abe_errors)) + " error(s)."
        end
        give back {ok: yes, built: abe_built, skipped: abe_skipped, removed: abe_removed, errors: abe_errors, message: abe_message, cache_path: abe_cache_path, lock_path: "", cache_status: abe_cache_status, dry_run: abe_dry_run}
    end

    to build(amb_options)
        import MarkdownStore
        if is_record(amb_options) is no then
            set amb_options to build_defaults(0)
        end
        set amb_lock_on to option_bool(amb_options, ["lock"], no)
        if amb_lock_on is no then
            give back build_execute(amb_options)
        end
        set amb_source to option_text(amb_options, ["source", "source_dir", "input"], "")
        set amb_output to option_text(amb_options, ["output", "output_dir", "out"], "")
        set amb_source_is_dir to MarkdownStore.path_is_directory(amb_source)
        set amb_cache_path to build_cache_path(amb_source, amb_output, amb_source_is_dir, option_text(amb_options, ["cache_file", "cache_path"], ""))
        set amb_lock_path to option_text(amb_options, ["lock_file"], "")
        if amb_lock_path is "" then
            set amb_lock_path to amb_cache_path + ".lock"
        end
        if MarkdownStore.paths_equal(amb_lock_path, amb_cache_path) is yes then
            give back {ok: no, built: 0, skipped: 0, removed: 0, errors: [], message: "Lock path must differ from the cache path: " + amb_lock_path, cache_path: amb_cache_path, lock_path: amb_lock_path, cache_status: "invalid"}
        end
        if files.exists(amb_source) is yes then
            set amb_guard_files to []
            if amb_source_is_dir is yes then
                set amb_guard_hidden to option_bool(amb_options, ["include_hidden", "hidden"], no)
                set amb_guard_depth to option_number(amb_options, ["max_depth"], 64)
                set amb_guard_files to collect_markdown(amb_source, amb_output, amb_guard_hidden, amb_guard_depth)
            else
                set amb_guard_files to [amb_source]
            end
            set amb_guard_flat to option_bool(amb_options, ["flat"], no)
            for each amb_guard_file in amb_guard_files
                if MarkdownStore.paths_equal(amb_lock_path, amb_guard_file) is yes then
                    give back {ok: no, built: 0, skipped: 0, removed: 0, errors: [], message: "Lock path must differ from a source file: " + amb_guard_file, cache_path: amb_cache_path, lock_path: amb_lock_path, cache_status: "invalid"}
                end
                set amb_guard_rel to relative_to(amb_guard_file, amb_source)
                set amb_guard_name to html_name(amb_guard_rel, amb_guard_flat)
                set amb_guard_output to amb_output
                if amb_source_is_dir is yes then
                    set amb_guard_output to to_text(path.join(amb_output, amb_guard_name))
                end
                if MarkdownStore.paths_equal(amb_lock_path, amb_guard_output) is yes then
                    give back {ok: no, built: 0, skipped: 0, removed: 0, errors: [], message: "Lock path must differ from a build output: " + amb_guard_output, cache_path: amb_cache_path, lock_path: amb_lock_path, cache_status: "invalid"}
                end
            end
        end
        set amb_pid to MarkdownStore.current_pid(0)
        set amb_session to to_text(amb_pid) + "-" + to_text(time.now().seconds) + "-" + to_text(time.now().nanoseconds)
        set amb_acquired to MarkdownStore.acquire_lock(amb_lock_path, amb_pid, amb_session)
        if amb_acquired.ok is no then
            give back {ok: no, built: 0, skipped: 0, removed: 0, errors: [amb_acquired.error], message: amb_acquired.error, cache_path: amb_cache_path, lock_path: amb_lock_path, cache_status: "locked"}
        end
        set amb_result to build_execute(amb_options)
        set amb_released to MarkdownStore.release_lock_token(amb_lock_path, amb_pid, amb_session)
        set amb_result.lock_path to amb_lock_path
        set amb_result.lock_stale to amb_acquired.stale
        if amb_released.ok is no then
            set amb_result.ok to no
            set amb_result.errors to push(amb_result.errors, amb_released.error)
            set amb_result.message to amb_result.message + " " + amb_released.error
        end
        give back amb_result
    end

    // ---- CLI --------------------------------------------------------------
    to version()
        give back "app-markdown " + APP_VERSION
    end

    to cli_session(acses_options)
        import MarkdownStore
        set acses_explicit to option_text(acses_options, ["session"], "")
        if acses_explicit is not "" then
            give back acses_explicit
        end
        give back to_text(MarkdownStore.current_pid(0)) + "-" + to_text(time.now().seconds) + "-" + to_text(time.now().nanoseconds)
    end

    to usage()
        set md73_lines to ["app-markdown - a pure Redblue CommonMark parser and HTML emitter", "", "Usage:", "  rb run src/main.rb <file.md>", "  rb run src/main.rb render <file.md> [--output <file.html>] [--standalone]", "  rb run src/main.rb build --source <dir> --output <dir> [options]", "  rb run src/main.rb outline|toc <file.md>", "  rb run src/main.rb doc-status|doc-hash|doc-load|doc-backup|doc-recover <file.md>", "  rb run src/main.rb doc-save <file.md> --text <value> [--expected <hash>]", "  rb run src/main.rb doc-restore|doc-quarantine <file.md>", "  rb run src/main.rb cache-status|backup|restore|clean [options]", "  rb run src/main.rb cache-repair|cache-verify|cache-quarantine [options]", "  rb run src/main.rb lock-status|lock-acquire|lock-refresh|lock-release [options]", "  rb run src/main.rb lock-remove-stale [options]", "  rb run src/main.rb version", "  rb run src/main.rb --help", "", "Options:", "  --source, --output, --cache, --no-cache, --cache-file, --cache-backup", "  --lock, --lock-file, --prune, --flat, --lenient, --max-bytes, --max-files", "  --max-depth, --include-hidden, --fail-empty, --allow-empty", "  --standalone, --title, --lang, --css, --style, --toc, --no-ids", "  --safe, --unsafe, --dry-run, --report-json, --text, --text-file", "  --expected, --backup, --session", "", "Reads Markdown and prints the rendered HTML fragment, or builds files."]
        give back join(md73_lines, "\n")
    end

    to run_command(arc_arguments)
        import MarkdownStore
        set arc_args to expand_arguments(arc_arguments)
        if length(arc_args) is 0 then
            give back cli_success(usage())
        end
        set arc_command to lowercase(arc_args[0])
        if arc_command is "help" or arc_command is "--help" or arc_command is "-h" then
            give back cli_success(usage())
        end
        if arc_command is "version" or arc_command is "--version" or arc_command is "-v" then
            give back cli_success(version())
        end
        if arc_command is "render" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            if length(arc_parsed.positionals) is 0 then
                give back cli_error("render needs a Markdown file path.")
            end
            if length(arc_parsed.positionals) > 1 then
                give back cli_error("render accepts one Markdown file path.")
            end
            set arc_source to arc_parsed.positionals[0]
            set arc_output to option_text(arc_parsed.options, ["output", "output_dir", "out"], "")
            set arc_standalone_on to option_bool(arc_parsed.options, ["standalone", "document", "html"], no)
            set arc_safe_on to option_bool(arc_parsed.options, ["safe", "sanitize", "no_html"], no)
            set arc_doc_options to {title: option_text(arc_parsed.options, ["title"], ""), lang: option_text(arc_parsed.options, ["lang", "language"], "en"), css: option_text(arc_parsed.options, ["css", "stylesheet"], ""), style: option_text(arc_parsed.options, ["style", "inline_css"], ""), toc: option_bool(arc_parsed.options, ["toc"], no), anchor_ids: option_bool(arc_parsed.options, ["anchor_ids", "anchors", "ids"], yes), safe: arc_safe_on, max_bytes: option_number(arc_parsed.options, ["max_bytes"], MARKDOWN_MAX_BYTES)}
            if arc_output is not "" then
                if arc_standalone_on is yes then
                    set arc_rendered to render_document_to(arc_source, arc_output, arc_doc_options)
                else
                    set arc_rendered to render_to_mode(arc_source, arc_output, arc_doc_options)
                end
                if arc_rendered.ok is no then
                    give back cli_error(arc_rendered.message)
                end
                give back cli_success(arc_rendered.message)
            end
            set arc_doc to MarkdownStore.load_document(arc_source)
            if arc_doc.ok is no then
                give back cli_error(arc_doc.error)
            end
            set arc_max_bytes to option_number(arc_parsed.options, ["max_bytes"], MARKDOWN_MAX_BYTES)
            if arc_max_bytes > 0 and length(bytes.from_text(arc_doc.text)) > arc_max_bytes then
                give back cli_error("document is too large (limit " + to_text(arc_max_bytes) + " bytes): " + arc_source)
            end
            if arc_standalone_on is yes then
                give back cli_success(render_document(arc_doc.text, arc_doc_options))
            end
            give back cli_success(render_mode(arc_doc.text, arc_safe_on))
        end
        if arc_command is "outline" or arc_command is "headings" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            if length(arc_parsed.positionals) is not 1 then
                give back cli_error("outline needs one Markdown file path.")
            end
            set arc_doc to MarkdownStore.load_document(arc_parsed.positionals[0])
            if arc_doc.ok is no then
                give back cli_error(arc_doc.error)
            end
            give back cli_success(json.stringify(outline(arc_doc.text)))
        end
        if arc_command is "toc" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            if length(arc_parsed.positionals) is not 1 then
                give back cli_error("toc needs one Markdown file path.")
            end
            set arc_doc to MarkdownStore.load_document(arc_parsed.positionals[0])
            if arc_doc.ok is no then
                give back cli_error(arc_doc.error)
            end
            give back cli_success(toc_html(arc_doc.text))
        end
        if arc_command is "build" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            set arc_built to build(arc_parsed.options)
            if arc_built.ok is no then
                give back cli_error(arc_built.message)
            end
            if option_bool(arc_parsed.options, ["report_json", "json"], no) is yes then
                give back cli_success(json.stringify(arc_built))
            end
            give back cli_success(arc_built.message)
        end
        if arc_command is "cache-status" or arc_command is "cache-health" or arc_command is "cache-check" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            set arc_path to cache_option_path(arc_parsed.options)
            set arc_health to MarkdownStore.cache_health(arc_path)
            if option_bool(arc_parsed.options, ["report_json", "json"], no) is yes then
                give back cli_success(json.stringify(arc_health))
            end
            set arc_msg to "Cache " + arc_health.status + ": " + to_text(arc_health.entries) + " entr(ies), backup " + arc_health.backup_status + "."
            if arc_health.recoverable is yes then
                set arc_msg to arc_msg + " Backup recovery is available."
            end
            give back cli_success(arc_msg)
        end
        if arc_command is "cache-verify" or arc_command is "cache-integrity" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            set arc_path to cache_option_path(arc_parsed.options)
            set arc_verified to cache_verify(arc_path)
            if option_bool(arc_parsed.options, ["report_json", "json"], no) is yes then
                give back cli_success(json.stringify(arc_verified))
            end
            give back cli_success(arc_verified.message)
        end
        if arc_command is "cache-repair" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            set arc_path to cache_option_path(arc_parsed.options)
            set arc_repaired to MarkdownStore.cache_repair(arc_path)
            if arc_repaired.ok is no then
                give back cli_error(arc_repaired.message)
            end
            give back cli_success(arc_repaired.message)
        end
        if arc_command is "cache-quarantine" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            set arc_path to cache_option_path(arc_parsed.options)
            set arc_quarantined to MarkdownStore.cache_quarantine(arc_path)
            if arc_quarantined.ok is no then
                give back cli_error(arc_quarantined.message)
            end
            give back cli_success(arc_quarantined.message)
        end
        if arc_command is "cache-backup" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            set arc_path to cache_option_path(arc_parsed.options)
            set arc_backup_result to MarkdownStore.cache_backup(arc_path)
            if arc_backup_result.ok is no then
                give back cli_error(arc_backup_result.message)
            end
            if files.exists(arc_backup_result.path) is no then
                give back cli_success("No cache to back up.")
            end
            give back cli_success("Backed up cache to " + arc_backup_result.path + ".")
        end
        if arc_command is "cache-restore" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            set arc_path to cache_option_path(arc_parsed.options)
            set arc_restored to MarkdownStore.cache_restore(arc_path)
            if arc_restored.ok is no then
                give back cli_error(arc_restored.message)
            end
            give back cli_success(arc_restored.message)
        end
        if arc_command is "cache-clear" or arc_command is "clean" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            set arc_path to cache_option_path(arc_parsed.options)
            set arc_lock to lock_option_path(arc_parsed.options)
            set arc_removed to 0
            for each arc_candidate in [arc_path, arc_path + ".bak", arc_path + ".corrupt", arc_lock]
                if files.exists(arc_candidate) is yes then
                    MarkdownStore.remove_quiet(arc_candidate)
                    set arc_removed to arc_removed + 1
                end
            end
            set arc_artifacts to MarkdownStore.cleanup_artifacts(arc_path)
            if arc_artifacts.ok is yes then
                set arc_removed to arc_removed + arc_artifacts.removed
            end
            set arc_lock_artifacts to MarkdownStore.cleanup_artifacts(arc_lock)
            if arc_lock_artifacts.ok is yes then
                set arc_removed to arc_removed + arc_lock_artifacts.removed
            end
            give back cli_success("Removed " + to_text(arc_removed) + " cache/lock file(s).")
        end
        if arc_command is "lock-status" or arc_command is "lock-check" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            set arc_lock to lock_option_path(arc_parsed.options)
            set arc_status to MarkdownStore.lock_status(arc_lock)
            set arc_word to "free"
            if arc_status.present is yes then
                if arc_status.stale is yes then
                    set arc_word to "stale"
                else
                    set arc_word to "held"
                end
            end
            set arc_msg to "Lock " + arc_word + ": " + arc_lock
            if arc_status.pid > 0 then
                set arc_msg to arc_msg + " (pid " + to_text(arc_status.pid) + ")"
            end
            give back cli_success(arc_msg)
        end
        if arc_command is "lock-acquire" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            set arc_lock to lock_option_path(arc_parsed.options)
            set arc_pid to MarkdownStore.current_pid(0)
            set arc_session to cli_session(arc_parsed.options)
            set arc_acquired to MarkdownStore.acquire_lock(arc_lock, arc_pid, arc_session)
            if arc_acquired.ok is no then
                give back cli_error(arc_acquired.error)
            end
            set arc_msg to "Lock acquired: " + arc_lock + " (session " + arc_session + ")."
            if arc_acquired.stale is yes then
                set arc_msg to arc_msg + " Reclaimed a stale lock."
            end
            give back cli_success(arc_msg)
        end
        if arc_command is "lock-refresh" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            set arc_lock to lock_option_path(arc_parsed.options)
            set arc_pid to MarkdownStore.current_pid(0)
            set arc_session to option_text(arc_parsed.options, ["session"], "")
            if arc_session is "" then
                set arc_session to nothing
            end
            set arc_refreshed to MarkdownStore.refresh_lock(arc_lock, arc_pid, arc_session)
            if arc_refreshed.ok is no then
                give back cli_error(arc_refreshed.error)
            end
            give back cli_success("Lock refreshed: " + arc_lock + ".")
        end
        if arc_command is "lock-release" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            set arc_lock to lock_option_path(arc_parsed.options)
            set arc_pid to MarkdownStore.current_pid(0)
            set arc_session to option_text(arc_parsed.options, ["session"], "")
            if arc_session is "" then
                set arc_session to nothing
            end
            set arc_existed to files.exists(arc_lock)
            set arc_released to MarkdownStore.release_lock_token(arc_lock, arc_pid, arc_session)
            if arc_released.ok is no then
                give back cli_error(arc_released.error)
            end
            if arc_existed is no then
                give back cli_success("No lock to release: " + arc_lock + ".")
            end
            give back cli_success("Lock released: " + arc_lock + ".")
        end
        if arc_command is "lock-remove-stale" or arc_command is "lock-clear" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            set arc_lock to lock_option_path(arc_parsed.options)
            set arc_removed_stale to MarkdownStore.remove_stale_lock(arc_lock)
            if arc_removed_stale.ok is no then
                give back cli_error(arc_removed_stale.error)
            end
            if arc_removed_stale.removed is yes then
                give back cli_success("Removed stale lock: " + arc_lock + ".")
            end
            give back cli_success("No stale lock removed: " + arc_lock + ".")
        end
        if arc_command is "doc-status" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            if length(arc_parsed.positionals) is not 1 then
                give back cli_error("doc-status needs one document path.")
            end
            set arc_doc to MarkdownStore.load_document(arc_parsed.positionals[0])
            if arc_doc.ok is yes then
                give back cli_success("Document ok: " + arc_parsed.positionals[0] + " (" + to_text(length(bytes.from_text(arc_doc.text))) + " bytes, " + arc_doc.hash + ")")
            end
            give back cli_success("Document " + arc_doc.kind + ": " + arc_doc.error)
        end
        if arc_command is "doc-hash" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            if length(arc_parsed.positionals) is not 1 then
                give back cli_error("doc-hash needs one document path.")
            end
            set arc_hash to MarkdownStore.read_document_hash(arc_parsed.positionals[0])
            if arc_hash.ok is no then
                give back cli_error(arc_hash.error)
            end
            give back cli_success(arc_hash.hash)
        end
        if arc_command is "doc-load" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            if length(arc_parsed.positionals) is not 1 then
                give back cli_error("doc-load needs one document path.")
            end
            set arc_recover_on to option_bool(arc_parsed.options, ["recover"], no)
            if arc_recover_on is yes then
                set arc_doc to MarkdownStore.load_document_with_recovery(arc_parsed.positionals[0])
            else
                set arc_doc to MarkdownStore.load_document(arc_parsed.positionals[0])
            end
            if arc_doc.ok is no then
                give back cli_error(arc_doc.error)
            end
            give back cli_success(arc_doc.text)
        end
        if arc_command is "doc-save" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            if length(arc_parsed.positionals) is not 1 then
                give back cli_error("doc-save needs one document path.")
            end
            set arc_content to option_text(arc_parsed.options, ["content", "text"], "")
            set arc_text_file to option_text(arc_parsed.options, ["text_file"], "")
            set arc_save_limit to option_number(arc_parsed.options, ["max_bytes"], MARKDOWN_MAX_BYTES)
            set arc_content_set to option_bool(arc_parsed.options, ["content_set"], no)
            if arc_text_file is not "" and arc_content_set is yes then
                give back cli_error("doc-save accepts --text or --text-file, not both.")
            end
            if arc_text_file is not "" then
                set arc_read_limit to MARKDOWN_MAX_BYTES
                if arc_save_limit > 0 then
                    set arc_read_limit to arc_save_limit
                end
                set arc_source_read to MarkdownStore.read_regular(arc_text_file, arc_read_limit)
                if arc_source_read.ok is no then
                    give back cli_error("doc-save cannot read --text-file: " + arc_source_read.error)
                end
                set arc_content to arc_source_read.text
            end
            if arc_text_file is "" and arc_content_set is no then
                give back cli_error("doc-save needs --text or --text-file.")
            end
            set arc_expected to option_text(arc_parsed.options, ["expected"], "")
            set arc_backup_on to option_bool(arc_parsed.options, ["backup"], no)
            if arc_expected is not "" and arc_backup_on is yes then
                set arc_saved to MarkdownStore.save_document_checked_with_backup_limited(arc_parsed.positionals[0], arc_content, arc_expected, arc_save_limit)
            else if arc_expected is not "" then
                set arc_saved to MarkdownStore.save_document_checked_limited(arc_parsed.positionals[0], arc_content, arc_expected, arc_save_limit)
            else if arc_backup_on is yes then
                set arc_saved to MarkdownStore.save_document_with_backup_limited(arc_parsed.positionals[0], arc_content, arc_save_limit)
            else
                set arc_saved to MarkdownStore.save_document_limited(arc_parsed.positionals[0], arc_content, arc_save_limit)
            end
            if arc_saved.ok is no then
                give back cli_error(arc_saved.error)
            end
            give back cli_success("Saved " + arc_parsed.positionals[0] + ".")
        end
        if arc_command is "doc-backup" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            if length(arc_parsed.positionals) is not 1 then
                give back cli_error("doc-backup needs one document path.")
            end
            set arc_backup to MarkdownStore.backup_document(arc_parsed.positionals[0])
            if arc_backup.ok is no then
                give back cli_error(arc_backup.error)
            end
            if arc_backup.path is "" then
                give back cli_success("No document to back up.")
            end
            give back cli_success("Backed up " + arc_parsed.positionals[0] + " to " + arc_backup.path + ".")
        end
        if arc_command is "doc-restore" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            if length(arc_parsed.positionals) is not 1 then
                give back cli_error("doc-restore needs one document path.")
            end
            set arc_restored_doc to MarkdownStore.restore_document_backup(arc_parsed.positionals[0])
            if arc_restored_doc.ok is no then
                give back cli_error(arc_restored_doc.error)
            end
            give back cli_success("Restored " + arc_restored_doc.path + " from " + arc_restored_doc.backup + ".")
        end
        if arc_command is "doc-quarantine" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            if length(arc_parsed.positionals) is not 1 then
                give back cli_error("doc-quarantine needs one document path.")
            end
            set arc_quarantined_doc to MarkdownStore.quarantine_document(arc_parsed.positionals[0])
            if arc_quarantined_doc.ok is no then
                give back cli_error(arc_quarantined_doc.error)
            end
            if arc_quarantined_doc.path is "" then
                give back cli_success("No document to quarantine.")
            end
            give back cli_success("Quarantined " + arc_parsed.positionals[0] + " as " + arc_quarantined_doc.path + ".")
        end
        if arc_command is "doc-recover" then
            set arc_parsed to parse_build_options(arc_args, 1)
            if arc_parsed.ok is no then
                give back cli_error(arc_parsed.message)
            end
            if arc_parsed.options.help is yes then
                give back cli_success(usage())
            end
            if length(arc_parsed.positionals) is not 1 then
                give back cli_error("doc-recover needs one document path.")
            end
            set arc_doc to MarkdownStore.load_document_with_recovery(arc_parsed.positionals[0])
            if arc_doc.ok is no then
                give back cli_error(arc_doc.error)
            end
            give back cli_success(arc_doc.text)
        end
        if starts_with(arc_args[0], "-") is yes then
            give back cli_error("Unknown option: " + arc_args[0])
        end
        set arc_doc to MarkdownStore.load_document(arc_args[0])
        if arc_doc.ok is no then
            give back cli_error(arc_doc.error)
        end
        give back cli_success(render(arc_doc.text))
    end

    to main(md74_arguments)
        set md74_result to run_command(md74_arguments)
        if md74_result.ok is yes then
            if md74_result.output is not "" then
                say md74_result.output
            end
        else
            console.error("Error: " + md74_result.message)
        end
        give back nothing
    end

    export all
end
