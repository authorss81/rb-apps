// app-yq: YAML stream parser and block-style serializer.
//
// The parser is a deterministic, indentation-driven recursive descent reader
// for the YAML subset used by configuration files: block mappings and
// sequences, flow collections, quoted and block scalars, comments, inline
// anchors and aliases, and multi-document streams. Every failure carries a 1-based line and
// column so the CLI can report a precise diagnostic.
import jq_core

module YqYaml
    to yy_pool_init()
        set pinit_pool to new channel(24)
        set pinit_i to 0
        while pinit_i < 24
            set pinit_ctx to new channel(1)
            channel.send(pinit_ctx, {anchors: {}, frames: [], nodes: 0, alias_nodes: 0, serialize_error: "", serialize_bytes: 0, serialize_lines: 0})
            channel.send(pinit_pool, pinit_ctx)
            set pinit_i to pinit_i + 1
        end
        give back pinit_pool
    end
    to yy_pool_acquire()
        give back channel.receive(YY_CTX_POOL)
    end
    to yy_pool_release(prel_ctx)
        channel.send(YY_CTX_POOL, prel_ctx)
        give back nothing
    end
    constant YY_CTX_POOL to yy_pool_init()
    constant YY_MAX_DEPTH to 128
    constant YY_MAX_FRAMES to 1024
    constant YY_MAX_SERIALIZE_DEPTH to 512
    constant YY_MAX_KEYS to 1024
    constant YY_MAX_ITEMS to 10000
    constant YY_MAX_NODES to 50000
    constant YY_MAX_ALIAS_NODES to 1024
    constant YY_MAX_DOCUMENTS to 1024
    constant YY_MAX_LINES to 20000
    constant YY_MAX_ANCHORS to 1024
    constant YY_MAX_NUMBER_TEXT to 512
    constant YY_MAX_REPEAT_CHARS to 16777216
    constant YY_MAX_OUTPUT_BYTES to 4194304
    constant YY_MAX_INPUT_BYTES to 16777216

    // ---- tiny text helpers ------------------------------------------------
    to yy_char(yc_text, yc_i)
        if not is_text(yc_text) then
            give back ""
        end
        if yc_i < 0 or yc_i >= length(yc_text) then
            give back ""
        end
        give back text.slice(yc_text, yc_i, 1)
    end

    to yy_repeat(yrup_text, yrup_n)
        import yq_yaml
        if not is_text(yrup_text) or not is_number(yrup_n) then
            give back ""
        end
        if yrup_n <= 0 then
            give back ""
        end
        if math.floor(yrup_n) is not yrup_n then
            give back ""
        end
        if length(yrup_text) > 0 then
            if yrup_n > math.floor(YY_MAX_REPEAT_CHARS / length(yrup_text)) then
                give back ""
            end
        end
        if yrup_n > YY_MAX_REPEAT_CHARS then
            give back ""
        end
        set yrup_out to ""
        set yrup_chunk to yrup_text
        set yrup_remaining to math.floor(yrup_n)
        while yrup_remaining > 0
            if yrup_remaining % 2 is 1 then
                set yrup_out to yrup_out + yrup_chunk
            end
            set yrup_remaining to math.floor(yrup_remaining / 2)
            if yrup_remaining > 0 then
                set yrup_chunk to yrup_chunk + yrup_chunk
            end
        end
        give back yrup_out
    end

    to yy_is_space_char(yisc_ch)
        if not is_text(yisc_ch) or length(yisc_ch) is not 1 then
            give back no
        end
        give back yisc_ch is " " or yisc_ch is "\t"
    end

    to yy_trim_left(ytl_text)
        set ytl_i to 0
        while ytl_i < length(ytl_text) and yy_is_space_char(yy_char(ytl_text, ytl_i)) is yes
            set ytl_i to ytl_i + 1
        end
        give back text.slice(ytl_text, ytl_i, length(ytl_text) - ytl_i)
    end

    to yy_trim_right(ytr_text)
        set ytr_i to length(ytr_text)
        while ytr_i > 0 and yy_is_space_char(yy_char(ytr_text, ytr_i - 1)) is yes
            set ytr_i to ytr_i - 1
        end
        give back text.slice(ytr_text, 0, ytr_i)
    end

    to yy_trim(ytrm_text)
        give back yy_trim_right(yy_trim_left(ytrm_text))
    end

    to yy_is_noncharacter(yncc_code)
        if yncc_code >= 64976 and yncc_code <= 65007 then
            give back yes
        end
        if (yncc_code % 65536) is 65534 or (yncc_code % 65536) is 65535 then
            give back yes
        end
        give back no
    end

    to yy_is_format_control(yfcc_code)
        // C1 controls, soft hyphen, Arabic letter mark, Zh/ZW controls,
        // bidi embedding/override/isolate marks, line/paragraph separators,
        // word joiner/invisible operators, BOM and interlinear annotations.
        if yfcc_code >= 128 and yfcc_code <= 159 then
            give back yes
        end
        if yfcc_code is 173 or yfcc_code is 1564 or yfcc_code is 6158 then
            give back yes
        end
        if yfcc_code >= 8203 and yfcc_code <= 8207 then
            give back yes
        end
        if yfcc_code >= 8232 and yfcc_code <= 8238 then
            give back yes
        end
        if yfcc_code >= 8288 and yfcc_code <= 8303 then
            give back yes
        end
        if yfcc_code is 65279 then
            give back yes
        end
        if yfcc_code >= 65529 and yfcc_code <= 65531 then
            give back yes
        end
        give back no
    end

    to yy_text_validation_error(ytve_text, ytve_allow_ws)
        import yq_yaml
        if not is_text(ytve_text) then
            give back "YAML input must be text"
        end
        // Fast path for plain ASCII text: avoids byte-list allocation and a
        // per-character interpreter loop on large scalar payloads.
        if ytve_allow_ws is yes then
            if regex.is_match(ytve_text, "[^\\x20-\\x7E\\x09\\x0A\\x0D]") is no then
                give back ""
            end
        else
            if regex.is_match(ytve_text, "[^\\x20-\\x7E]") is no then
                give back ""
            end
        end
        set ytve_pos to 0
        set ytve_total to length(ytve_text)
        while ytve_pos < ytve_total
            set ytve_take to ytve_total - ytve_pos
            if ytve_take > 16384 then
                set ytve_take to 16384
            end
            set ytve_chunk to text.slice(ytve_text, ytve_pos, ytve_take)
            set ytve_raw to nothing
            try
                set ytve_raw to bytes.from_text(ytve_chunk)
            catch error
                give back "YAML input is not valid UTF-8"
            end
            if not is_list(ytve_raw) then
                give back "YAML input is not valid UTF-8"
            end
            set ytve_i to 0
            set ytve_n to length(ytve_raw)
            while ytve_i < ytve_n
                set ytve_b0 to ytve_raw[ytve_i]
                if ytve_b0 < 128 then
                    if ytve_b0 < 32 then
                        if ytve_allow_ws is no or (ytve_b0 is not 9 and ytve_b0 is not 10 and ytve_b0 is not 13) then
                            give back "YAML input contains a forbidden control character"
                        end
                    else if ytve_b0 is 127 then
                        give back "YAML input contains a forbidden control character"
                    end
                    set ytve_i to ytve_i + 1
                else
                    set ytve_need to 0
                    if ytve_b0 >= 194 and ytve_b0 <= 223 then
                        set ytve_need to 1
                    else if ytve_b0 >= 224 and ytve_b0 <= 239 then
                        set ytve_need to 2
                    else if ytve_b0 >= 240 and ytve_b0 <= 244 then
                        set ytve_need to 3
                    else
                        give back "YAML input is not valid UTF-8"
                    end
                    if ytve_i + ytve_need >= ytve_n then
                        give back "YAML input is not valid UTF-8"
                    end
                    set ytve_k to 1
                    while ytve_k <= ytve_need
                        set ytve_cont to ytve_raw[ytve_i + ytve_k]
                        if ytve_cont < 128 or ytve_cont > 191 then
                            give back "YAML input is not valid UTF-8"
                        end
                        set ytve_k to ytve_k + 1
                    end
                    if ytve_need is 1 then
                        set ytve_code to (ytve_b0 % 32) * 64 + (ytve_raw[ytve_i + 1] % 64)
                    else if ytve_need is 2 then
                        if ytve_b0 is 224 and ytve_raw[ytve_i + 1] < 160 then
                            give back "YAML input is not valid UTF-8"
                        end
                        if ytve_b0 is 237 and ytve_raw[ytve_i + 1] >= 160 then
                            give back "YAML input contains an invalid surrogate"
                        end
                        set ytve_code to (ytve_b0 % 16) * 4096 + (ytve_raw[ytve_i + 1] % 64) * 64 + (ytve_raw[ytve_i + 2] % 64)
                    else
                        if ytve_b0 is 240 and ytve_raw[ytve_i + 1] < 144 then
                            give back "YAML input is not valid UTF-8"
                        end
                        if ytve_b0 is 244 and ytve_raw[ytve_i + 1] >= 144 then
                            give back "YAML input is not valid UTF-8"
                        end
                        set ytve_code to (ytve_b0 % 8) * 262144 + (ytve_raw[ytve_i + 1] % 64) * 4096 + (ytve_raw[ytve_i + 2] % 64) * 64 + (ytve_raw[ytve_i + 3] % 64)
                    end
                    if ytve_code > 1114111 then
                        give back "YAML input is not valid UTF-8"
                    end
                    if ytve_code >= 55296 and ytve_code <= 57343 then
                        give back "YAML input contains an invalid surrogate"
                    end
                    if yq_yaml.yy_is_noncharacter(ytve_code) is yes then
                        give back "YAML input contains a forbidden noncharacter"
                    end
                    if yq_yaml.yy_is_format_control(ytve_code) is yes then
                        give back "YAML input contains a forbidden format or control character"
                    end
                    set ytve_i to ytve_i + ytve_need + 1
                end
            end
            set ytve_pos to ytve_pos + ytve_take
        end
        give back ""
    end

    to yy_u4(yu_code)
        set yu_out to ""
        set yu_i to 0
        while yu_i < 4
            set yu_d to yu_code % 16
            set yu_out to text.slice("0123456789abcdef", yu_d, 1) + yu_out
            set yu_code to math.floor(yu_code / 16)
            set yu_i to yu_i + 1
        end
        give back "\\u" + yu_out
    end

    to yy_unicode_escape(yue_code)
        if yue_code <= 65535 then
            give back yy_u4(yue_code)
        end
        set yue_v to yue_code - 65536
        set yue_hi to 55296 + math.floor(yue_v / 1024)
        set yue_lo to 56320 + (yue_v % 1024)
        give back yy_u4(yue_hi) + yy_u4(yue_lo)
    end

    to yy_utf8_step(yus_raw, yus_i, yus_total)
        import yq_yaml
        if yus_i < 0 or yus_i >= yus_total then
            give back {ok: no, width: 0, code: 0, message: "invalid UTF-8 offset"}
        end
        set yus_b0 to yus_raw[yus_i]
        if not is_number(yus_b0) or yus_b0 < 0 or yus_b0 > 255 then
            give back {ok: no, width: 0, code: 0, message: "invalid UTF-8 byte"}
        end
        if yus_b0 < 128 then
            give back {ok: yes, width: 1, code: yus_b0, message: ""}
        end
        set yus_need to 0
        if yus_b0 >= 194 and yus_b0 <= 223 then
            set yus_need to 1
        else if yus_b0 >= 224 and yus_b0 <= 239 then
            set yus_need to 2
        else if yus_b0 >= 240 and yus_b0 <= 244 then
            set yus_need to 3
        else
            give back {ok: no, width: 0, code: 0, message: "invalid UTF-8 leading byte"}
        end
        if yus_i + yus_need >= yus_total then
            give back {ok: no, width: 0, code: 0, message: "truncated UTF-8 sequence"}
        end
        set yus_k to 1
        while yus_k <= yus_need
            set yus_cont to yus_raw[yus_i + yus_k]
            if not is_number(yus_cont) or yus_cont < 128 or yus_cont > 191 then
                give back {ok: no, width: 0, code: 0, message: "invalid UTF-8 continuation byte"}
            end
            set yus_k to yus_k + 1
        end
        if yus_need is 1 then
            set yus_code to (yus_b0 % 32) * 64 + (yus_raw[yus_i + 1] % 64)
        else if yus_need is 2 then
            if yus_b0 is 224 and yus_raw[yus_i + 1] < 160 then
                give back {ok: no, width: 0, code: 0, message: "overlong UTF-8 sequence"}
            end
            if yus_b0 is 237 and yus_raw[yus_i + 1] >= 160 then
                give back {ok: no, width: 0, code: 0, message: "UTF-8 surrogate is not valid"}
            end
            set yus_code to (yus_b0 % 16) * 4096 + (yus_raw[yus_i + 1] % 64) * 64 + (yus_raw[yus_i + 2] % 64)
        else
            if yus_b0 is 240 and yus_raw[yus_i + 1] < 144 then
                give back {ok: no, width: 0, code: 0, message: "overlong UTF-8 sequence"}
            end
            if yus_b0 is 244 and yus_raw[yus_i + 1] >= 144 then
                give back {ok: no, width: 0, code: 0, message: "UTF-8 code point is out of range"}
            end
            set yus_code to (yus_b0 % 8) * 262144 + (yus_raw[yus_i + 1] % 64) * 4096 + (yus_raw[yus_i + 2] % 64) * 64 + (yus_raw[yus_i + 3] % 64)
        end
        if yus_code > 1114111 then
            give back {ok: no, width: 0, code: 0, message: "UTF-8 code point is out of range"}
        end
        if yus_code >= 55296 and yus_code <= 57343 then
            give back {ok: no, width: 0, code: 0, message: "UTF-8 surrogate is not valid"}
        end
        give back {ok: yes, width: yus_need + 1, code: yus_code, message: ""}
    end

    to yy_utf8_width(yuw_code)
        if yuw_code <= 127 then
            give back 1
        end
        if yuw_code <= 2047 then
            give back 2
        end
        if yuw_code <= 65535 then
            give back 3
        end
        give back 4
    end

    to yy_quote_text_checked(qtc_text)
        import yq_yaml
        if not is_text(qtc_text) then
            give back {ok: no, text: "", message: "YAML scalar must be text"}
        end
        set qtc_parts to ["\""]
        set qtc_bytes to 1
        set qtc_total_chars to length(qtc_text)
        set qtc_pos to 0
        set qtc_limit to "YAML string output exceeds " + to_text(YY_MAX_OUTPUT_BYTES) + " bytes"
        while qtc_pos < qtc_total_chars
            set qtc_take to qtc_total_chars - qtc_pos
            if qtc_take > 4096 then
                set qtc_take to 4096
            end
            set qtc_chunk to text.slice(qtc_text, qtc_pos, qtc_take)
            // ASCII fast path: common YAML scalars avoid a per-byte loop.
            if regex.is_match(qtc_chunk, "[^\\x00-\\x7F]") is no then
                set qtc_fast to text.replace(qtc_chunk, "\\", "\\\\")
                set qtc_fast to text.replace(qtc_fast, "\"", "\\\"")
                if regex.is_match(qtc_chunk, "[\\x00-\\x1F\\x7F]") is yes then
                    set qtc_fast to text.replace(qtc_fast, bytes.text([8]), "\\b")
                    set qtc_fast to text.replace(qtc_fast, "\t", "\\t")
                    set qtc_fast to text.replace(qtc_fast, "\n", "\\n")
                    set qtc_fast to text.replace(qtc_fast, bytes.text([12]), "\\f")
                    set qtc_fast to text.replace(qtc_fast, "\r", "\\r")
                    set qtc_cc to 0
                    while qtc_cc < 32
                        // Check the original chunk so rare escapes do not rescan
                        // an already-expanded 6x payload for every control byte.
                        if qtc_cc is not 8 and qtc_cc is not 9 and qtc_cc is not 10 and qtc_cc is not 12 and qtc_cc is not 13 and text.contains(qtc_chunk, bytes.text([qtc_cc])) is yes then
                            set qtc_fast to text.replace(qtc_fast, bytes.text([qtc_cc]), yq_yaml.yy_u4(qtc_cc))
                        end
                        set qtc_cc to qtc_cc + 1
                    end
                    if text.contains(qtc_chunk, bytes.text([127])) is yes then
                        set qtc_fast to text.replace(qtc_fast, bytes.text([127]), "\\u007f")
                    end
                end
                set qtc_fast_bytes to length(qtc_fast)
                if qtc_bytes + qtc_fast_bytes > YY_MAX_OUTPUT_BYTES then
                    give back {ok: no, text: "", message: qtc_limit}
                end
                set qtc_bytes to qtc_bytes + qtc_fast_bytes
                set qtc_parts to push(qtc_parts, qtc_fast)
                set qtc_pos to qtc_pos + qtc_take
                skip
            end
            set qtc_raw to nothing
            try
                set qtc_raw to bytes.from_text(qtc_chunk)
            catch error
                give back {ok: no, text: "", message: "YAML quoted scalar contains invalid UTF-8"}
            end
            if not is_list(qtc_raw) then
                give back {ok: no, text: "", message: "YAML quoted scalar contains invalid UTF-8"}
            end
            set qtc_cparts to []
            set qtc_ci to 0
            set qtc_run_ci to 0
            set qtc_run_bi to 0
            set qtc_bi to 0
            set qtc_rawlen to length(qtc_raw)
            while qtc_bi < qtc_rawlen
                set qtc_b0 to qtc_raw[qtc_bi]
                set qtc_width to 1
                set qtc_code to qtc_b0
                set qtc_esc to ""
                if qtc_b0 >= 128 then
                    set qtc_step to yq_yaml.yy_utf8_step(qtc_raw, qtc_bi, qtc_rawlen)
                    if qtc_step.ok is no then
                        give back {ok: no, text: "", message: "YAML quoted scalar contains invalid UTF-8"}
                    end
                    set qtc_width to qtc_step.width
                    set qtc_code to qtc_step.code
                    if yq_yaml.yy_is_format_control(qtc_code) is yes or yq_yaml.yy_is_noncharacter(qtc_code) is yes or (qtc_code >= 55296 and qtc_code <= 57343) then
                        set qtc_esc to yq_yaml.yy_unicode_escape(qtc_code)
                    end
                else
                    if qtc_b0 is 34 then
                        set qtc_esc to "\\\""
                    else if qtc_b0 is 92 then
                        set qtc_esc to "\\\\"
                    else if qtc_b0 is 8 then
                        set qtc_esc to "\\b"
                    else if qtc_b0 is 9 then
                        set qtc_esc to "\\t"
                    else if qtc_b0 is 10 then
                        set qtc_esc to "\\n"
                    else if qtc_b0 is 12 then
                        set qtc_esc to "\\f"
                    else if qtc_b0 is 13 then
                        set qtc_esc to "\\r"
                    else if qtc_b0 < 32 or qtc_b0 is 127 then
                        set qtc_esc to yq_yaml.yy_u4(qtc_b0)
                    end
                end
                if qtc_esc is "" then
                    set qtc_ci to qtc_ci + 1
                    set qtc_bi to qtc_bi + qtc_width
                    skip
                end
                set qtc_esc_len to length(qtc_esc)
                if qtc_ci > qtc_run_ci then
                    set qtc_add to qtc_bi - qtc_run_bi
                    if qtc_bytes + qtc_add + qtc_esc_len > YY_MAX_OUTPUT_BYTES then
                        give back {ok: no, text: "", message: qtc_limit}
                    end
                    set qtc_cparts to push(qtc_cparts, text.slice(qtc_chunk, qtc_run_ci, qtc_ci - qtc_run_ci))
                    set qtc_bytes to qtc_bytes + qtc_add
                else if qtc_bytes + qtc_esc_len > YY_MAX_OUTPUT_BYTES then
                    give back {ok: no, text: "", message: qtc_limit}
                end
                set qtc_cparts to push(qtc_cparts, qtc_esc)
                set qtc_bytes to qtc_bytes + qtc_esc_len
                set qtc_ci to qtc_ci + 1
                set qtc_bi to qtc_bi + qtc_width
                set qtc_run_ci to qtc_ci
                set qtc_run_bi to qtc_bi
            end
            if qtc_ci > qtc_run_ci then
                set qtc_add2 to qtc_bi - qtc_run_bi
                if qtc_bytes + qtc_add2 > YY_MAX_OUTPUT_BYTES then
                    give back {ok: no, text: "", message: qtc_limit}
                end
                set qtc_cparts to push(qtc_cparts, text.slice(qtc_chunk, qtc_run_ci, qtc_ci - qtc_run_ci))
                set qtc_bytes to qtc_bytes + qtc_add2
            end
            if length(qtc_cparts) > 0 then
                set qtc_parts to push(qtc_parts, text.join(qtc_cparts, ""))
            end
            set qtc_pos to qtc_pos + qtc_take
        end
        if qtc_bytes + 1 > YY_MAX_OUTPUT_BYTES then
            give back {ok: no, text: "", message: qtc_limit}
        end
        set qtc_parts to push(qtc_parts, "\"")
        give back {ok: yes, text: text.join(qtc_parts, ""), message: ""}
    end

    to yy_quote_text(yqt_text)
        import yq_yaml
        set yqt_res to yq_yaml.yy_quote_text_checked(yqt_text)
        if yqt_res.ok is no then
            give back ""
        end
        give back yqt_res.text
    end

    to yy_hex4(yh_text, yh_start)
        import yq_yaml
        if yh_start < 0 or yh_start + 4 > length(yh_text) then
            give back {ok: no, code: 0, message: "incomplete \\u escape in double-quoted string"}
        end
        set yh_hex to text.slice(yh_text, yh_start, 4)
        set yh_code to 0
        set yh_i to 0
        while yh_i < 4
            set yh_digit to text.index_of("0123456789abcdef", text.lowercase(text.slice(yh_hex, yh_i, 1)))
            if yh_digit is nothing then
                give back {ok: no, code: 0, message: "invalid \\u escape in double-quoted string"}
            end
            if yh_digit > 15 then
                give back {ok: no, code: 0, message: "invalid \\u escape in double-quoted string"}
            end
            set yh_code to yh_code * 16 + yh_digit
            set yh_i to yh_i + 1
        end
        give back {ok: yes, code: yh_code, message: ""}
    end

    to yy_utf8_text(yut_code)
        if not is_number(yut_code) then
            give back ""
        end
        if math.floor(yut_code) is not yut_code then
            give back ""
        end
        if yut_code < 0 or yut_code > 1114111 then
            give back ""
        end
        if yut_code >= 55296 and yut_code <= 57343 then
            give back ""
        end
        if yut_code <= 127 then
            give back bytes.text([yut_code])
        end
        if yut_code <= 2047 then
            set yut_b1 to 192 + math.floor(yut_code / 64)
            set yut_b2 to 128 + yut_code % 64
            give back bytes.text([yut_b1, yut_b2])
        end
        if yut_code <= 65535 then
            set yut_b1 to 224 + math.floor(yut_code / 4096)
            set yut_b2 to 128 + math.floor(yut_code / 64) % 64
            set yut_b3 to 128 + yut_code % 64
            give back bytes.text([yut_b1, yut_b2, yut_b3])
        end
        set yut_b1 to 240 + math.floor(yut_code / 262144)
        set yut_b2 to 128 + math.floor(yut_code / 4096) % 64
        set yut_b3 to 128 + math.floor(yut_code / 64) % 64
        set yut_b4 to 128 + yut_code % 64
        give back bytes.text([yut_b1, yut_b2, yut_b3, yut_b4])
    end

    to yy_decode_double_escape(de_text, de_i)
        import yq_yaml
        set de_at to de_i + 1
        if de_at >= length(de_text) then
            give back {ok: no, text: "", bytes: 0, next: de_at, message: "unterminated escape in double-quoted string"}
        end
        set de_esc to text.slice(de_text, de_at, 1)
        if de_esc is "n" then
            give back {ok: yes, text: "\n", bytes: 1, next: de_at + 1, message: ""}
        end
        if de_esc is "t" then
            give back {ok: yes, text: "\t", bytes: 1, next: de_at + 1, message: ""}
        end
        if de_esc is "r" then
            give back {ok: yes, text: "\r", bytes: 1, next: de_at + 1, message: ""}
        end
        if de_esc is "b" then
            give back {ok: yes, text: bytes.text([8]), bytes: 1, next: de_at + 1, message: ""}
        end
        if de_esc is "f" then
            give back {ok: yes, text: bytes.text([12]), bytes: 1, next: de_at + 1, message: ""}
        end
        if de_esc is "\"" or de_esc is "\\" or de_esc is "/" then
            give back {ok: yes, text: de_esc, bytes: 1, next: de_at + 1, message: ""}
        end
        if de_esc is not "u" then
            give back {ok: no, text: "", bytes: 0, next: de_at, message: "unsupported escape \\" + de_esc + " in double-quoted string"}
        end
        set de_h1 to yq_yaml.yy_hex4(de_text, de_at + 1)
        if de_h1.ok is no then
            give back {ok: no, text: "", bytes: 0, next: de_at, message: de_h1.message}
        end
        set de_code to de_h1.code
        set de_next to de_at
        if de_code >= 55296 and de_code <= 56319 then
            if de_at + 7 > length(de_text) then
                give back {ok: no, text: "", bytes: 0, next: de_at, message: "lone high surrogate in \\u escape"}
            end
            if text.slice(de_text, de_at + 5, 2) is not "\\u" then
                give back {ok: no, text: "", bytes: 0, next: de_at, message: "lone high surrogate in \\u escape"}
            end
            set de_h2 to yq_yaml.yy_hex4(de_text, de_at + 7)
            if de_h2.ok is no then
                give back {ok: no, text: "", bytes: 0, next: de_at, message: de_h2.message}
            end
            if de_h2.code < 56320 or de_h2.code > 57343 then
                give back {ok: no, text: "", bytes: 0, next: de_at, message: "invalid low surrogate in \\u escape"}
            end
            set de_code to 65536 + (de_code - 55296) * 1024 + (de_h2.code - 56320)
            set de_next to de_at + 11
        else if de_code >= 56320 and de_code <= 57343 then
            give back {ok: no, text: "", bytes: 0, next: de_at, message: "lone low surrogate in \\u escape"}
        else
            set de_next to de_at + 5
        end
        if de_code < 32 and de_code is not 9 and de_code is not 10 and de_code is not 13 then
            give back {ok: no, text: "", bytes: 0, next: de_at, message: "forbidden control character in \\u escape"}
        end
        if de_code is 127 or (de_code >= 128 and de_code <= 159) or yq_yaml.yy_is_format_control(de_code) is yes then
            give back {ok: no, text: "", bytes: 0, next: de_at, message: "forbidden format or control character in \\u escape"}
        end
        if yq_yaml.yy_is_noncharacter(de_code) is yes then
            give back {ok: no, text: "", bytes: 0, next: de_at, message: "forbidden noncharacter in \\u escape"}
        end
        set de_utf to yq_yaml.yy_utf8_text(de_code)
        if de_utf is "" then
            give back {ok: no, text: "", bytes: 0, next: de_at, message: "invalid unicode scalar value in \\u escape"}
        end
        give back {ok: yes, text: de_utf, bytes: yq_yaml.yy_utf8_width(de_code), next: de_next, message: ""}
    end

    to yy_decode_double(yd_text, yd_start)
        import yq_yaml
        set yd_i to yd_start + 1
        set yd_total_chars to length(yd_text)
        set yd_parts to []
        set yd_bytes to 0
        set yd_closed to no
        set yd_limit to "YAML string output exceeds " + to_text(YY_MAX_OUTPUT_BYTES) + " bytes"
        while yd_i < yd_total_chars
            set yd_take to yd_total_chars - yd_i
            if yd_take > 4096 then
                set yd_take to 4096
            end
            set yd_chunk to text.slice(yd_text, yd_i, yd_take)
            if regex.is_match(yd_chunk, "[\\\\\"]") is no then
                set yd_chunk_bytes to 0
                try
                    set yd_chunk_bytes to length(bytes.from_text(yd_chunk))
                catch error
                    give back {ok: no, text: "", next: yd_i, message: "invalid UTF-8 in double-quoted string"}
                end
                if yd_bytes + yd_chunk_bytes > YY_MAX_OUTPUT_BYTES then
                    give back {ok: no, text: "", next: yd_i, message: yd_limit}
                end
                if yd_take > 0 then
                    set yd_parts to push(yd_parts, yd_chunk)
                    set yd_bytes to yd_bytes + yd_chunk_bytes
                end
                set yd_i to yd_i + yd_take
                skip
            end
            set yd_raw to nothing
            try
                set yd_raw to bytes.from_text(yd_chunk)
            catch error
                give back {ok: no, text: "", next: yd_i, message: "invalid UTF-8 in double-quoted string"}
            end
            if not is_list(yd_raw) then
                give back {ok: no, text: "", next: yd_i, message: "invalid UTF-8 in double-quoted string"}
            end
            set yd_ci to 0
            set yd_run_ci to 0
            set yd_run_bi to 0
            set yd_bi to 0
            set yd_rawlen to length(yd_raw)
            set yd_restart to no
            while yd_bi < yd_rawlen
                set yd_b0 to yd_raw[yd_bi]
                set yd_width to 1
                if yd_b0 >= 128 then
                    set yd_step to yq_yaml.yy_utf8_step(yd_raw, yd_bi, yd_rawlen)
                    if yd_step.ok is no then
                        give back {ok: no, text: "", next: yd_i + yd_ci, message: "invalid UTF-8 in double-quoted string"}
                    end
                    set yd_width to yd_step.width
                end
                if yd_b0 is 34 or yd_b0 is 92 then
                    if yd_ci > yd_run_ci then
                        set yd_add to yd_bi - yd_run_bi
                        if yd_bytes + yd_add > YY_MAX_OUTPUT_BYTES then
                            give back {ok: no, text: "", next: yd_i, message: yd_limit}
                        end
                        set yd_parts to push(yd_parts, text.slice(yd_chunk, yd_run_ci, yd_ci - yd_run_ci))
                        set yd_bytes to yd_bytes + yd_add
                    end
                    if yd_b0 is 34 then
                        set yd_i to yd_i + yd_ci + 1
                        set yd_closed to yes
                        set yd_restart to yes
                        break
                    end
                    set yd_esc to yq_yaml.yy_decode_double_escape(yd_text, yd_i + yd_ci)
                    if yd_esc.ok is no then
                        give back {ok: no, text: "", next: yd_esc.next, message: yd_esc.message}
                    end
                    if yd_bytes + yd_esc.bytes > YY_MAX_OUTPUT_BYTES then
                        give back {ok: no, text: "", next: yd_i, message: yd_limit}
                    end
                    set yd_parts to push(yd_parts, yd_esc.text)
                    set yd_bytes to yd_bytes + yd_esc.bytes
                    set yd_i to yd_esc.next
                    set yd_restart to yes
                    break
                end
                set yd_ci to yd_ci + 1
                set yd_bi to yd_bi + yd_width
            end
            if yd_closed is yes then
                break
            end
            if yd_restart is yes then
                skip
            end
            if yd_ci > yd_run_ci then
                set yd_add2 to yd_bi - yd_run_bi
                if yd_bytes + yd_add2 > YY_MAX_OUTPUT_BYTES then
                    give back {ok: no, text: "", next: yd_i, message: yd_limit}
                end
                set yd_parts to push(yd_parts, text.slice(yd_chunk, yd_run_ci, yd_ci - yd_run_ci))
                set yd_bytes to yd_bytes + yd_add2
            end
            set yd_i to yd_i + yd_take
        end
        if yd_closed is no then
            give back {ok: no, text: "", next: yd_i, message: "unterminated double-quoted string"}
        end
        give back {ok: yes, text: text.join(yd_parts, ""), next: yd_i, message: ""}
    end

    to yy_decode_single(yds_text, yds_start)
        import yq_yaml
        set yds_i to yds_start + 1
        set yds_total_chars to length(yds_text)
        set yds_parts to []
        set yds_bytes to 0
        set yds_limit to "YAML string output exceeds " + to_text(YY_MAX_OUTPUT_BYTES) + " bytes"
        while yds_i < yds_total_chars
            set yds_take to yds_total_chars - yds_i
            if yds_take > 4096 then
                set yds_take to 4096
            end
            set yds_chunk to text.slice(yds_text, yds_i, yds_take)
            if text.index_of(yds_chunk, "'") is nothing then
                set yds_chunk_bytes to 0
                try
                    set yds_chunk_bytes to length(bytes.from_text(yds_chunk))
                catch error
                    give back {ok: no, text: "", next: yds_i, message: "invalid UTF-8 in single-quoted string"}
                end
                if yds_bytes + yds_chunk_bytes > YY_MAX_OUTPUT_BYTES then
                    give back {ok: no, text: "", next: yds_i, message: yds_limit}
                end
                if yds_take > 0 then
                    set yds_parts to push(yds_parts, yds_chunk)
                    set yds_bytes to yds_bytes + yds_chunk_bytes
                end
                set yds_i to yds_i + yds_take
                skip
            end
            set yds_raw to nothing
            try
                set yds_raw to bytes.from_text(yds_chunk)
            catch error
                give back {ok: no, text: "", next: yds_i, message: "invalid UTF-8 in single-quoted string"}
            end
            if not is_list(yds_raw) then
                give back {ok: no, text: "", next: yds_i, message: "invalid UTF-8 in single-quoted string"}
            end
            set yds_ci to 0
            set yds_run_ci to 0
            set yds_run_bi to 0
            set yds_bi to 0
            set yds_rawlen to length(yds_raw)
            set yds_restart to no
            while yds_bi < yds_rawlen
                set yds_b0 to yds_raw[yds_bi]
                set yds_width to 1
                if yds_b0 >= 128 then
                    set yds_step to yq_yaml.yy_utf8_step(yds_raw, yds_bi, yds_rawlen)
                    if yds_step.ok is no then
                        give back {ok: no, text: "", next: yds_i + yds_ci, message: "invalid UTF-8 in single-quoted string"}
                    end
                    set yds_width to yds_step.width
                end
                if yds_b0 is 39 then
                    if yds_ci > yds_run_ci then
                        set yds_add to yds_bi - yds_run_bi
                        if yds_bytes + yds_add > YY_MAX_OUTPUT_BYTES then
                            give back {ok: no, text: "", next: yds_i, message: yds_limit}
                        end
                        set yds_parts to push(yds_parts, text.slice(yds_chunk, yds_run_ci, yds_ci - yds_run_ci))
                        set yds_bytes to yds_bytes + yds_add
                    end
                    if yy_char(yds_text, yds_i + yds_ci + 1) is "'" then
                        if yds_bytes + 1 > YY_MAX_OUTPUT_BYTES then
                            give back {ok: no, text: "", next: yds_i, message: yds_limit}
                        end
                        set yds_parts to push(yds_parts, "'")
                        set yds_bytes to yds_bytes + 1
                        set yds_i to yds_i + yds_ci + 2
                        set yds_restart to yes
                        break
                    end
                    give back {ok: yes, text: text.join(yds_parts, ""), next: yds_i + yds_ci + 1, message: ""}
                end
                set yds_ci to yds_ci + 1
                set yds_bi to yds_bi + yds_width
            end
            if yds_restart is yes then
                skip
            end
            if yds_ci > yds_run_ci then
                set yds_add2 to yds_bi - yds_run_bi
                if yds_bytes + yds_add2 > YY_MAX_OUTPUT_BYTES then
                    give back {ok: no, text: "", next: yds_i, message: yds_limit}
                end
                set yds_parts to push(yds_parts, text.slice(yds_chunk, yds_run_ci, yds_ci - yds_run_ci))
                set yds_bytes to yds_bytes + yds_add2
            end
            set yds_i to yds_i + yds_take
        end
        give back {ok: no, text: "", next: yds_i, message: "unterminated single-quoted string"}
    end

    // ---- comments and scalar typing --------------------------------------
    to yy_strip_comment(ysc_text)
        if text.contains(ysc_text, "\"") is no and text.contains(ysc_text, "'") is no and text.contains(ysc_text, "#") is no then
            give back ysc_text
        end
        set ysc_i to 0
        set ysc_single to no
        set ysc_double to no
        set ysc_escape to no
        while ysc_i < length(ysc_text)
            set ysc_ch to text.slice(ysc_text, ysc_i, 1)
            if ysc_double is yes then
                if ysc_escape is yes then
                    set ysc_escape to no
                else if ysc_ch is "\\" then
                    set ysc_escape to yes
                else if ysc_ch is "\"" then
                    set ysc_double to no
                end
            else if ysc_single is yes then
                if ysc_ch is "'" then
                    if yy_char(ysc_text, ysc_i + 1) is "'" then
                        set ysc_i to ysc_i + 1
                    else
                        set ysc_single to no
                    end
                end
            else if ysc_ch is "\"" then
                set ysc_double to yes
            else if ysc_ch is "'" then
                set ysc_single to yes
            else if ysc_ch is "#" then
                if ysc_i is 0 then
                    give back ""
                end
                set ysc_prev to text.slice(ysc_text, ysc_i - 1, 1)
                if ysc_prev is " " or ysc_prev is "\t" then
                    give back text.slice(ysc_text, 0, ysc_i)
                end
            end
            set ysc_i to ysc_i + 1
        end
        give back ysc_text
    end

    to yy_is_blank(ysb_text)
        set ysb_clean to yy_strip_comment(ysb_text)
        give back yy_trim(ysb_clean) is ""
    end

    to yy_is_number_text(ynt_text)
        import yq_yaml
        if not is_text(ynt_text) then
            give back no
        end
        set ynt_n to length(ynt_text)
        if ynt_n is 0 then
            give back no
        end
        set ynt_i to 0
        set ynt_ch to yq_yaml.yy_char(ynt_text, 0)
        if ynt_ch is not "+" and ynt_ch is not "-" and ynt_ch is not "." and text.contains("0123456789", ynt_ch) is no then
            give back no
        end
        if ynt_ch is "+" or ynt_ch is "-" then
            set ynt_i to 1
            if ynt_i >= ynt_n then
                give back no
            end
        end
        set ynt_whole to 0
        while ynt_i < ynt_n and text.contains("0123456789", yq_yaml.yy_char(ynt_text, ynt_i)) is yes
            set ynt_i to ynt_i + 1
            set ynt_whole to ynt_whole + 1
        end
        set ynt_frac to 0
        if ynt_i < ynt_n and yq_yaml.yy_char(ynt_text, ynt_i) is "." then
            set ynt_i to ynt_i + 1
            while ynt_i < ynt_n and text.contains("0123456789", yq_yaml.yy_char(ynt_text, ynt_i)) is yes
                set ynt_i to ynt_i + 1
                set ynt_frac to ynt_frac + 1
            end
        end
        if ynt_whole + ynt_frac is 0 then
            give back no
        end
        if ynt_i < ynt_n then
            set ynt_exp to yq_yaml.yy_char(ynt_text, ynt_i)
            if ynt_exp is not "e" and ynt_exp is not "E" then
                give back no
            end
            set ynt_i to ynt_i + 1
            if ynt_i < ynt_n then
                set ynt_sign to yq_yaml.yy_char(ynt_text, ynt_i)
                if ynt_sign is "+" or ynt_sign is "-" then
                    set ynt_i to ynt_i + 1
                end
            end
            if ynt_i >= ynt_n or text.contains("0123456789", yq_yaml.yy_char(ynt_text, ynt_i)) is no then
                give back no
            end
            while ynt_i < ynt_n and text.contains("0123456789", yq_yaml.yy_char(ynt_text, ynt_i)) is yes
                set ynt_i to ynt_i + 1
            end
        end
        give back ynt_i is ynt_n
    end

    to yy_has_key(yh_record, yh_key)
        import yq_yaml
        for each yh_name in keys(yh_record)
            if yh_name is yh_key then
                give back yes
            end
        end
        give back no
    end

    to yy_anchor_count(ya_ctx)
        import yq_yaml
        set yac_state to channel.receive(ya_ctx)
        set yac_count to 0
        try
            set yac_count to length(keys(yac_state.anchors))
        finally
            channel.send(ya_ctx, yac_state)
        end
        give back yac_count
    end

    to yy_anchor_set(ya_ctx, ya_name, ya_value)
        import yq_yaml
        set yas_state to channel.receive(ya_ctx)
        set yas_result to {}
        try
            if yq_yaml.yy_has_key(yas_state.anchors, ya_name) is yes or length(keys(yas_state.anchors)) < YY_MAX_ANCHORS then
                set yas_state.anchors to yq_yaml.yy_obj_set(yas_state.anchors, ya_name, ya_value)
            end
            set yas_result to yas_state.anchors
        finally
            channel.send(ya_ctx, yas_state)
        end
        give back yas_result
    end

    to yy_anchor_get(ya_ctx, ya_name)
        import yq_yaml
        set yag_state to channel.receive(ya_ctx)
        set yag_found to {found: no, value: nothing}
        try
            for each ya_key in keys(yag_state.anchors)
                if ya_key is ya_name then
                    set yag_found to {found: yes, value: collections.field(yag_state.anchors, ya_key)}
                end
            end
        finally
            channel.send(ya_ctx, yag_state)
        end
        give back yag_found
    end

    to yy_alias_charge(yac_ctx)
        import yq_yaml
        set yac_state to channel.receive(yac_ctx)
        set yac_ok to no
        try
            if yac_state.alias_nodes + 1 <= YY_MAX_ALIAS_NODES then
                set yac_next_nodes to yac_state.nodes + 1
                if yac_next_nodes <= YY_MAX_NODES then
                    set yac_state.alias_nodes to yac_state.alias_nodes + 1
                    set yac_state.nodes to yac_next_nodes
                    set yac_ok to yes
                end
            end
        finally
            channel.send(yac_ctx, yac_state)
        end
        give back yac_ok
    end

    to yy_alias_expand(yxa_value, yxa_depth, yy_ctx)
        import yq_yaml
        if yxa_depth > YY_MAX_DEPTH then
            give back {ok: no, value: nothing, message: "YAML alias expansion nesting exceeds " + to_text(YY_MAX_DEPTH)}
        end
        if yq_yaml.yy_alias_charge(yy_ctx) is no then
            give back {ok: no, value: nothing, message: "YAML alias expansion exceeds " + to_text(YY_MAX_ALIAS_NODES) + " nodes"}
        end
        if is_list(yxa_value) then
            if length(yxa_value) > YY_MAX_ITEMS then
                give back {ok: no, value: nothing, message: "YAML alias expansion exceeds " + to_text(YY_MAX_ITEMS) + " items"}
            end
            set yxa_out to []
            set yxa_i to 0
            while yxa_i < length(yxa_value)
                set yxa_childv to yxa_value[yxa_i]
                if is_list(yxa_childv) is no and is_record(yxa_childv) is no then
                    if yq_yaml.yy_alias_charge(yy_ctx) is no then
                        give back {ok: no, value: nothing, message: "YAML alias expansion exceeds " + to_text(YY_MAX_ALIAS_NODES) + " nodes"}
                    end
                    set yxa_out to push(yxa_out, yxa_childv)
                    set yxa_i to yxa_i + 1
                else
                    if yq_yaml.yy_push(yy_ctx, {alias_kind: "list", alias_value: yxa_value, alias_depth: yxa_depth, alias_out: yxa_out, alias_i: yxa_i}) is no then
                        give back {ok: no, value: nothing, message: "YAML parser frame stack exceeds " + to_text(YY_MAX_FRAMES)}
                    end
                    set yxa_child to yq_yaml.yy_alias_expand(yxa_childv, yxa_depth + 1, yy_ctx)
                    set yxa_frame to yq_yaml.yy_pop(yy_ctx)
                    set yxa_value to yxa_frame.alias_value
                    set yxa_depth to yxa_frame.alias_depth
                    set yxa_out to yxa_frame.alias_out
                    set yxa_i to yxa_frame.alias_i
                    if yxa_child.ok is no then
                        give back yxa_child
                    end
                    set yxa_out to push(yxa_out, yxa_child.value)
                    set yxa_i to yxa_i + 1
                end
            end
            give back {ok: yes, value: yxa_out, message: ""}
        end
        if is_record(yxa_value) then
            set yxa_names to keys(yxa_value)
            if length(yxa_names) > YY_MAX_KEYS then
                give back {ok: no, value: nothing, message: "YAML alias expansion mapping exceeds " + to_text(YY_MAX_KEYS) + " keys"}
            end
            set yxa_vals to []
            set yxa_ri to 0
            while yxa_ri < length(yxa_names)
                set yxa_childv to collections.field(yxa_value, yxa_names[yxa_ri])
                if is_list(yxa_childv) is no and is_record(yxa_childv) is no then
                    if yq_yaml.yy_alias_charge(yy_ctx) is no then
                        give back {ok: no, value: nothing, message: "YAML alias expansion exceeds " + to_text(YY_MAX_ALIAS_NODES) + " nodes"}
                    end
                    set yxa_vals to push(yxa_vals, yxa_childv)
                    set yxa_ri to yxa_ri + 1
                else
                    if yq_yaml.yy_push(yy_ctx, {alias_kind: "record", alias_value: yxa_value, alias_depth: yxa_depth, alias_names: yxa_names, alias_vals: yxa_vals, alias_i: yxa_ri}) is no then
                        give back {ok: no, value: nothing, message: "YAML parser frame stack exceeds " + to_text(YY_MAX_FRAMES)}
                    end
                    set yxa_child to yq_yaml.yy_alias_expand(yxa_childv, yxa_depth + 1, yy_ctx)
                    set yxa_frame to yq_yaml.yy_pop(yy_ctx)
                    set yxa_value to yxa_frame.alias_value
                    set yxa_depth to yxa_frame.alias_depth
                    set yxa_names to yxa_frame.alias_names
                    set yxa_vals to yxa_frame.alias_vals
                    set yxa_ri to yxa_frame.alias_i
                    if yxa_child.ok is no then
                        give back yxa_child
                    end
                    set yxa_vals to push(yxa_vals, yxa_child.value)
                    set yxa_ri to yxa_ri + 1
                end
            end
            give back {ok: yes, value: collections.namedtuple(yxa_names, yxa_vals), message: ""}
        end
        give back {ok: yes, value: yxa_value, message: ""}
    end

    to yy_anchor_name_ok(ya_name)
        import yq_yaml
        if not is_text(ya_name) or ya_name is "" then
            give back no
        end
        set ya_i to 0
        while ya_i < length(ya_name)
            set ya_ch to text.slice(ya_name, ya_i, 1)
            if text.contains("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-", ya_ch) is no then
                give back no
            end
            set ya_i to ya_i + 1
        end
        give back yes
    end

    to yy_parse_number_text(ypnt_text)
        import yq_yaml
        import jq_core
        if not is_text(ypnt_text) then
            give back {ok: no, value: nothing, message: "invalid number literal"}
        end
        if length(ypnt_text) > YY_MAX_NUMBER_TEXT then
            give back {ok: no, value: nothing, message: "number literal is too long"}
        end
        if yq_yaml.yy_is_number_text(ypnt_text) is no then
            give back {ok: no, value: nothing, message: "invalid number literal"}
        end
        set ypnt_num_error to jq_core.jq_number_token_error(ypnt_text, YY_MAX_NUMBER_TEXT)
        if ypnt_num_error is not "" then
            give back {ok: no, value: nothing, message: ypnt_num_error}
        end
        set ypnt_value to nothing
        try
            set ypnt_value to to_number(ypnt_text)
            if is_number(ypnt_value) is no then
                give back {ok: no, value: nothing, message: "number literal is not finite"}
            end
        catch error of Error ypnt_problem
            give back {ok: no, value: nothing, message: "number literal is out of range"}
        end
        give back {ok: yes, value: ypnt_value, message: ""}
    end

    to yy_entries_index(yoe_entries, yoe_key)
        set yoe_i to 0
        while yoe_i < length(yoe_entries)
            if yoe_entries[yoe_i].key is yoe_key then
                give back yoe_i
            end
            set yoe_i to yoe_i + 1
        end
        give back -1
    end

    to yy_entries_has(yoe_entries, yoe_key)
        import yq_yaml
        if yq_yaml.yy_entries_index(yoe_entries, yoe_key) >= 0 then
            give back yes
        end
        give back no
    end

    to yy_entries_put(yoe_entries, yoe_key, yoe_value)
        import yq_yaml
        set yoe_idx to yq_yaml.yy_entries_index(yoe_entries, yoe_key)
        if yoe_idx < 0 then
            give back push(yoe_entries, {key: yoe_key, value: yoe_value})
        end
        set yoe_out to []
        set yoe_i to 0
        while yoe_i < length(yoe_entries)
            if yoe_i is yoe_idx then
                set yoe_out to push(yoe_out, {key: yoe_key, value: yoe_value})
            else
                set yoe_out to push(yoe_out, yoe_entries[yoe_i])
            end
            set yoe_i to yoe_i + 1
        end
        give back yoe_out
    end

    to yy_obj_from_entries(yoef_entries)
        set yoef_names to []
        set yoef_values to []
        for each yoef_entry in yoef_entries
            set yoef_names to push(yoef_names, yoef_entry.key)
            set yoef_values to push(yoef_values, yoef_entry.value)
        end
        give back collections.namedtuple(yoef_names, yoef_values)
    end

    to yy_obj_merge_entries(yome_left, yome_right)
        import yq_yaml
        set yome_entries to []
        for each yome_key in keys(yome_left)
            set yome_entries to push(yome_entries, {key: yome_key, value: collections.field(yome_left, yome_key)})
        end
        for each yome_key2 in keys(yome_right)
            set yome_entries to yq_yaml.yy_entries_put(yome_entries, yome_key2, collections.field(yome_right, yome_key2))
        end
        give back yq_yaml.yy_obj_from_entries(yome_entries)
    end

    to yy_scalar(ys_text, yy_ctx)
        import yq_yaml
        if yq_yaml.yy_charge_node(yy_ctx) is no then
            give back {ok: no, value: nothing, message: "YAML document exceeds " + to_text(YY_MAX_NODES) + " nodes"}
        end
        set ys_clean to yy_trim(yy_strip_comment(ys_text))
        if ys_clean is "" then
            give back {ok: yes, value: nothing, message: ""}
        end
        if text.starts_with(ys_clean, "&") then
            set ys_sep to -1
            set ys_si to 1
            while ys_si < length(ys_clean)
                if yy_is_space_char(text.slice(ys_clean, ys_si, 1)) is yes then
                    set ys_sep to ys_si
                    break
                end
                set ys_si to ys_si + 1
            end
            if ys_sep < 1 then
                give back {ok: no, value: nothing, message: "anchor requires an inline value"}
            end
            set ys_aname to text.slice(ys_clean, 1, ys_sep - 1)
            if yy_anchor_name_ok(ys_aname) is no then
                give back {ok: no, value: nothing, message: "invalid anchor name '&" + ys_aname + "'"}
            end
            set ys_arest to yy_trim(text.slice(ys_clean, ys_sep, length(ys_clean) - ys_sep))
            if ys_arest is "" then
                give back {ok: no, value: nothing, message: "anchor requires an inline value"}
            end
            set ys_aval to nothing
            set ys_arest_first to text.slice(ys_arest, 0, 1)
            if ys_arest_first is "[" or ys_arest_first is "{" then
                set ys_flow_aval to yq_yaml.yy_flow_value(ys_arest, 0, 0, yy_ctx)
                if ys_flow_aval.ok is no then
                    give back {ok: no, value: nothing, message: ys_flow_aval.message}
                end
                if yq_yaml.yy_trim(text.slice(ys_arest, ys_flow_aval.next, length(ys_arest) - ys_flow_aval.next)) is not "" then
                    give back {ok: no, value: nothing, message: "unexpected trailing text after flow collection"}
                end
                set ys_aval to {ok: yes, value: ys_flow_aval.value, message: ""}
            else
                set ys_aval to yq_yaml.yy_scalar(ys_arest, yy_ctx)
            end
            if ys_aval.ok is no then
                give back ys_aval
            end
            set ys_aprev to yq_yaml.yy_anchor_get(yy_ctx, ys_aname)
            if ys_aprev.found is no and yq_yaml.yy_anchor_count(yy_ctx) >= YY_MAX_ANCHORS then
                give back {ok: no, value: nothing, message: "YAML anchors exceed " + to_text(YY_MAX_ANCHORS)}
            end
            yq_yaml.yy_anchor_set(yy_ctx, ys_aname, ys_aval.value)
            give back ys_aval
        end
        if text.starts_with(ys_clean, "*") then
            set ys_alias to yy_trim(text.slice(ys_clean, 1, length(ys_clean) - 1))
            if yy_anchor_name_ok(ys_alias) is no then
                give back {ok: no, value: nothing, message: "invalid alias '*" + ys_alias + "'"}
            end
            set ys_aget to yq_yaml.yy_anchor_get(yy_ctx, ys_alias)
            if ys_aget.found is no then
                give back {ok: no, value: nothing, message: "unknown alias '*" + ys_alias + "'"}
            end
            set ys_expanded to yq_yaml.yy_alias_expand(ys_aget.value, 0, yy_ctx)
            if ys_expanded.ok is no then
                give back {ok: no, value: nothing, message: ys_expanded.message}
            end
            give back {ok: yes, value: ys_expanded.value, message: ""}
        end
        if text.starts_with(ys_clean, "\"") then
            set ys_decoded to yy_decode_double(ys_clean, 0)
            if ys_decoded.ok is no then
                give back {ok: no, value: nothing, message: ys_decoded.message}
            end
            if yy_trim(text.slice(ys_clean, ys_decoded.next, length(ys_clean) - ys_decoded.next)) is not "" then
                give back {ok: no, value: nothing, message: "unexpected trailing text after quoted string"}
            end
            give back {ok: yes, value: ys_decoded.text, message: ""}
        end
        if text.starts_with(ys_clean, "'") then
            set ys_single to yy_decode_single(ys_clean, 0)
            if ys_single.ok is no then
                give back {ok: no, value: nothing, message: ys_single.message}
            end
            if yy_trim(text.slice(ys_clean, ys_single.next, length(ys_clean) - ys_single.next)) is not "" then
                give back {ok: no, value: nothing, message: "unexpected trailing text after quoted string"}
            end
            give back {ok: yes, value: ys_single.text, message: ""}
        end
        if ys_clean is "~" or ys_clean is "null" or ys_clean is "Null" or ys_clean is "NULL" then
            give back {ok: yes, value: nothing, message: ""}
        end
        if ys_clean is "true" or ys_clean is "True" or ys_clean is "TRUE" then
            give back {ok: yes, value: yes, message: ""}
        end
        if ys_clean is "false" or ys_clean is "False" or ys_clean is "FALSE" then
            give back {ok: yes, value: no, message: ""}
        end
        if yy_is_number_text(ys_clean) is yes then
            set ys_num to yy_parse_number_text(ys_clean)
            if ys_num.ok is no then
                give back {ok: no, value: nothing, message: ys_num.message + " '" + ys_clean + "'"}
            end
            give back {ok: yes, value: ys_num.value, message: ""}
        end
        give back {ok: yes, value: ys_clean, message: ""}
    end

    to yy_parse_key(yk_text)
        set yk_clean to yy_trim(yk_text)
        if text.starts_with(yk_clean, "\"") then
            set yk_d to yy_decode_double(yk_clean, 0)
            if yk_d.ok is no then
                give back {ok: no, key: "", message: yk_d.message}
            end
            if yy_trim(text.slice(yk_clean, yk_d.next, length(yk_clean) - yk_d.next)) is not "" then
                give back {ok: no, key: "", message: "unexpected trailing text after quoted key"}
            end
            give back {ok: yes, key: yk_d.text, message: ""}
        end
        if text.starts_with(yk_clean, "'") then
            set yk_s to yy_decode_single(yk_clean, 0)
            if yk_s.ok is no then
                give back {ok: no, key: "", message: yk_s.message}
            end
            if yy_trim(text.slice(yk_clean, yk_s.next, length(yk_clean) - yk_s.next)) is not "" then
                give back {ok: no, key: "", message: "unexpected trailing text after quoted key"}
            end
            give back {ok: yes, key: yk_s.text, message: ""}
        end
        give back {ok: yes, key: yk_clean, message: ""}
    end

    // ---- mapping separator -------------------------------------------------
    to yy_is_flow_open(yfo_ch)
        give back yfo_ch is "[" or yfo_ch is "{"
    end

    to yy_map_separator(yms_text)
        set yms_i to 0
        set yms_single to no
        set yms_double to no
        set yms_escape to no
        set yms_flow to 0
        while yms_i < length(yms_text)
            set yms_ch to text.slice(yms_text, yms_i, 1)
            if yms_double is yes then
                if yms_escape is yes then
                    set yms_escape to no
                else if yms_ch is "\\" then
                    set yms_escape to yes
                else if yms_ch is "\"" then
                    set yms_double to no
                end
            else if yms_single is yes then
                if yms_ch is "'" then
                    if yy_char(yms_text, yms_i + 1) is "'" then
                        set yms_i to yms_i + 1
                    else
                        set yms_single to no
                    end
                end
            else if yms_ch is "\"" then
                set yms_double to yes
            else if yms_ch is "'" then
                set yms_single to yes
            else if yy_is_flow_open(yms_ch) is yes then
                set yms_flow to yms_flow + 1
            else if yms_ch is "]" or yms_ch is "}" then
                if yms_flow > 0 then
                    set yms_flow to yms_flow - 1
                end
            else if yms_ch is ":" and yms_flow is 0 then
                set yms_next to yy_char(yms_text, yms_i + 1)
                if yms_next is "" or yy_is_space_char(yms_next) is yes then
                    give back yms_i
                end
            end
            set yms_i to yms_i + 1
        end
        give back -1
    end

    to yy_is_seq_item(yis_text)
        if not text.starts_with(yis_text, "-") then
            give back no
        end
        if length(yis_text) is 1 then
            give back yes
        end
        give back yy_is_space_char(text.slice(yis_text, 1, 1))
    end

    // ---- flow collections --------------------------------------------------
    to yy_flow_sequence_overflow(yfso_text, yfso_start)
        import yq_yaml
        set yfso_i to yfso_start
        set yfso_n to length(yfso_text)
        set yfso_depth to 0
        set yfso_commas to 0
        set yfso_quote to ""
        set yfso_escape to no
        while yfso_i < yfso_n
            set yfso_ch to text.slice(yfso_text, yfso_i, 1)
            if yfso_quote is "\"" then
                if yfso_escape is yes then
                    set yfso_escape to no
                else if yfso_ch is "\\" then
                    set yfso_escape to yes
                else if yfso_ch is "\"" then
                    set yfso_quote to ""
                end
            else if yfso_quote is "'" then
                if yfso_ch is "'" then
                    if text.slice(yfso_text, yfso_i + 1, 1) is "'" then
                        set yfso_i to yfso_i + 1
                    else
                        set yfso_quote to ""
                    end
                end
            else if yfso_ch is "\"" or yfso_ch is "'" then
                set yfso_quote to yfso_ch
            else if yfso_ch is "[" or yfso_ch is "{" then
                set yfso_depth to yfso_depth + 1
            else if yfso_ch is "]" or yfso_ch is "}" then
                set yfso_depth to yfso_depth - 1
                if yfso_depth <= 0 then
                    give back no
                end
            else if yfso_ch is "," and yfso_depth is 1 then
                set yfso_commas to yfso_commas + 1
                if yfso_commas > YY_MAX_ITEMS then
                    give back yes
                end
            end
            set yfso_i to yfso_i + 1
        end
        give back no
    end

    to yy_flow_value(yf_text, yf_i, yf_depth, yy_ctx)
        import yq_yaml
        if yf_depth > YY_MAX_DEPTH then
            give back {ok: no, value: nothing, next: yf_i, message: "flow collection nesting exceeds " + to_text(YY_MAX_DEPTH)}
        end
        if yq_yaml.yy_charge_node(yy_ctx) is no then
            give back {ok: no, value: nothing, next: yf_i, message: "YAML document exceeds " + to_text(YY_MAX_NODES) + " nodes"}
        end
        set yf_i to yq_yaml.yy_skip_flow_space(yf_text, yf_i)
        if yf_i >= length(yf_text) then
            give back {ok: no, value: nothing, next: yf_i, message: "expected a flow value"}
        end
        set yf_ch to text.slice(yf_text, yf_i, 1)
        if yf_ch is "[" then
            // Item, node and depth budgets are charged during the single
            // recursive parse pass; avoid rescanning the remaining input for
            // each nested flow sequence (quadratic on deeply nested input).
            set yf_items to []
            set yf_i to yq_yaml.yy_skip_flow_space(yf_text, yf_i + 1)
            if text.slice(yf_text, yf_i, 1) is "]" then
                give back {ok: yes, value: [], next: yf_i + 1, message: ""}
            end
            set yf_go to yes
            while yf_go is yes
                if length(yf_items) >= YY_MAX_ITEMS then
                    give back {ok: no, value: nothing, next: yf_i, message: "flow sequence exceeds " + to_text(YY_MAX_ITEMS) + " items"}
                end
                if yq_yaml.yy_push(yy_ctx, {text: yf_text, i: yf_i, depth: yf_depth, items: yf_items, go: yf_go}) is no then
                    give back {ok: no, value: nothing, next: yf_i, message: "YAML parser frame stack exceeds " + to_text(YY_MAX_FRAMES)}
                end
                set yf_item to yq_yaml.yy_flow_value(yf_text, yf_i, yf_depth + 1, yy_ctx)
                set yf_frame to yq_yaml.yy_pop(yy_ctx)
                set yf_text to yf_frame.text
                set yf_i to yf_frame.i
                set yf_depth to yf_frame.depth
                set yf_items to yf_frame.items
                set yf_go to yf_frame.go
                if yf_item.ok is no then
                    give back yf_item
                end
                set yf_items to push(yf_items, yf_item.value)
                set yf_i to yq_yaml.yy_skip_flow_space(yf_text, yf_item.next)
                set yf_sep to text.slice(yf_text, yf_i, 1)
                if yf_sep is "," then
                    set yf_i to yq_yaml.yy_skip_flow_space(yf_text, yf_i + 1)
                    if text.slice(yf_text, yf_i, 1) is "]" then
                        set yf_go to no
                        set yf_i to yf_i + 1
                    end
                else if yf_sep is "]" then
                    set yf_go to no
                    set yf_i to yf_i + 1
                else
                    give back {ok: no, value: nothing, next: yf_i, message: "expected ',' or ']' in flow sequence"}
                end
            end
            give back {ok: yes, value: yf_items, next: yf_i, message: ""}
        end
        if yf_ch is "{" then
            set yf_entries to []
            set yf_seen to collections.defaultdict(no)
            set yf_i to yq_yaml.yy_skip_flow_space(yf_text, yf_i + 1)
            if text.slice(yf_text, yf_i, 1) is "}" then
                give back {ok: yes, value: {}, next: yf_i + 1, message: ""}
            end
            set yf_go to yes
            while yf_go is yes
                if length(yf_entries) >= YY_MAX_KEYS then
                    give back {ok: no, value: nothing, next: yf_i, message: "mapping exceeds " + to_text(YY_MAX_KEYS) + " keys"}
                end
                set yf_key_start to yf_i
                set yf_key to ""
                if text.slice(yf_text, yf_i, 1) is "\"" then
                    set yf_kd to yq_yaml.yy_decode_double(yf_text, yf_i)
                    if yf_kd.ok is no then
                        give back {ok: no, value: nothing, next: yf_i, message: yf_kd.message}
                    end
                    set yf_key to yf_kd.text
                    set yf_i to yq_yaml.yy_skip_flow_space(yf_text, yf_kd.next)
                else if text.slice(yf_text, yf_i, 1) is "'" then
                    set yf_ks to yq_yaml.yy_decode_single(yf_text, yf_i)
                    if yf_ks.ok is no then
                        give back {ok: no, value: nothing, next: yf_i, message: yf_ks.message}
                    end
                    set yf_key to yf_ks.text
                    set yf_i to yq_yaml.yy_skip_flow_space(yf_text, yf_ks.next)
                else
                    set yf_kc to yf_i
                    while yf_kc < length(yf_text) and yy_char(yf_text, yf_kc) is not ":" and yy_char(yf_text, yf_kc) is not "," and yy_char(yf_text, yf_kc) is not "}"
                        set yf_kc to yf_kc + 1
                    end
                    set yf_key to yq_yaml.yy_trim(text.slice(yf_text, yf_i, yf_kc - yf_i))
                    set yf_i to yf_kc
                end
                if text.slice(yf_text, yf_i, 1) is not ":" then
                    give back {ok: no, value: nothing, next: yf_i, message: "expected ':' in flow mapping"}
                end
                if yq_yaml.yy_push(yy_ctx, {text: yf_text, i: yf_i, depth: yf_depth, out: yf_entries, seen: yf_seen, key: yf_key, go: yf_go}) is no then
                    give back {ok: no, value: nothing, next: yf_i, message: "YAML parser frame stack exceeds " + to_text(YY_MAX_FRAMES)}
                end
                set yf_val to yq_yaml.yy_flow_value(yf_text, yf_i + 1, yf_depth + 1, yy_ctx)
                set yf_frame to yq_yaml.yy_pop(yy_ctx)
                set yf_text to yf_frame.text
                set yf_i to yf_frame.i
                set yf_depth to yf_frame.depth
                set yf_entries to yf_frame.out
                set yf_seen to yf_frame.seen
                set yf_key to yf_frame.key
                set yf_go to yf_frame.go
                if yf_val.ok is no then
                    give back yf_val
                end
                if length(yf_entries) >= YY_MAX_KEYS then
                    give back {ok: no, value: nothing, next: yf_i, message: "mapping exceeds " + to_text(YY_MAX_KEYS) + " keys"}
                end
                set yf_seen_entry to collections.get(yf_seen, yf_key)
                if yf_seen_entry is not nothing and yf_seen_entry.value is yes then
                    give back {ok: no, value: nothing, next: yf_i, message: "duplicate mapping key '" + to_text(yf_key) + "'"}
                end
                set yf_seen to collections.put(yf_seen, yf_key, yes)
                set yf_entries to push(yf_entries, {key: yf_key, value: yf_val.value})
                set yf_i to yq_yaml.yy_skip_flow_space(yf_text, yf_val.next)
                set yf_sep to text.slice(yf_text, yf_i, 1)
                if yf_sep is "," then
                    set yf_i to yq_yaml.yy_skip_flow_space(yf_text, yf_i + 1)
                    if text.slice(yf_text, yf_i, 1) is "}" then
                        set yf_go to no
                        set yf_i to yf_i + 1
                    end
                else if yf_sep is "}" then
                    set yf_go to no
                    set yf_i to yf_i + 1
                else
                    give back {ok: no, value: nothing, next: yf_i, message: "expected ',' or '}' in flow mapping"}
                end
            end
            give back {ok: yes, value: yq_yaml.yy_obj_from_entries(yf_entries), next: yf_i, message: ""}
        end
        if yf_ch is "\"" then
            set yf_d to yq_yaml.yy_decode_double(yf_text, yf_i)
            if yf_d.ok is no then
                give back {ok: no, value: nothing, next: yf_i, message: yf_d.message}
            end
            give back {ok: yes, value: yf_d.text, next: yf_d.next, message: ""}
        end
        if yf_ch is "'" then
            set yf_s to yq_yaml.yy_decode_single(yf_text, yf_i)
            if yf_s.ok is no then
                give back {ok: no, value: nothing, next: yf_i, message: yf_s.message}
            end
            give back {ok: yes, value: yf_s.text, next: yf_s.next, message: ""}
        end
        set yf_end to yf_i
        while yf_end < length(yf_text)
            set yf_ec to text.slice(yf_text, yf_end, 1)
            if yf_ec is "," or yf_ec is "]" or yf_ec is "}" then
                break
            end
            set yf_end to yf_end + 1
        end
        set yf_plain to yq_yaml.yy_trim(text.slice(yf_text, yf_i, yf_end - yf_i))
        set yf_scalar to yq_yaml.yy_scalar(yf_plain, yy_ctx)
        if yf_scalar.ok is no then
            give back {ok: no, value: nothing, next: yf_end, message: yf_scalar.message}
        end
        give back {ok: yes, value: yf_scalar.value, next: yf_end, message: ""}
    end

    to yy_skip_flow_space(ysf_text, ysf_i)
        set ysf_j to ysf_i
        while ysf_j < length(ysf_text)
            set ysf_ch to text.slice(ysf_text, ysf_j, 1)
            if ysf_ch is " " or ysf_ch is "\t" or ysf_ch is "\n" or ysf_ch is "\r" then
                set ysf_j to ysf_j + 1
            else
                break
            end
        end
        give back ysf_j
    end

    to yy_parse_inline(yi_text, yi_line, yi_column, yy_ctx)
        import yq_yaml
        set yi_clean to yq_yaml.yy_trim(yq_yaml.yy_strip_comment(yi_text))
        if yi_clean is "" then
            give back {ok: yes, value: nothing, message: "", line: yi_line, column: yi_column}
        end
        set yi_first to text.slice(yi_clean, 0, 1)
        if yi_first is "[" or yi_first is "{" then
            set yi_flow to yq_yaml.yy_flow_value(yi_clean, 0, 0, yy_ctx)
            if yi_flow.ok is no then
                give back {ok: no, value: nothing, message: yi_flow.message, line: yi_line, column: yi_column + yi_flow.next}
            end
            if yq_yaml.yy_trim(text.slice(yi_clean, yi_flow.next, length(yi_clean) - yi_flow.next)) is not "" then
                give back {ok: no, value: nothing, message: "unexpected trailing text after flow collection", line: yi_line, column: yi_column + yi_flow.next}
            end
            give back {ok: yes, value: yi_flow.value, message: "", line: yi_line, column: yi_column}
        end
        set yi_scalar to yq_yaml.yy_scalar(yi_clean, yy_ctx)
        give back {ok: yi_scalar.ok, value: yi_scalar.value, message: yi_scalar.message, line: yi_line, column: yi_column}
    end

    to yy_obj_set(yos_record, yos_key, yos_value)
        import yq_yaml
        set yos_names to []
        set yos_values to []
        set yos_found to no
        for each yos_name in keys(yos_record)
            set yos_names to push(yos_names, yos_name)
            if yos_name is yos_key then
                set yos_values to push(yos_values, yos_value)
                set yos_found to yes
            else
                set yos_values to push(yos_values, collections.field(yos_record, yos_name))
            end
        end
        if yos_found is no then
            set yos_names to push(yos_names, yos_key)
            set yos_values to push(yos_values, yos_value)
        end
        give back collections.namedtuple(yos_names, yos_values)
    end

    // ---- recursion frame stack --------------------------------------------
    to yy_new_ctx()
        import yq_yaml
        give back yq_yaml.yy_new_ctx_from_nodes(0)
    end
    to yy_new_ctx_from_nodes(ync_start_nodes)
        set ync_ctx to new channel(1)
        channel.send(ync_ctx, {anchors: {}, frames: [], nodes: ync_start_nodes, alias_nodes: 0, serialize_error: "", serialize_bytes: 0, serialize_lines: 0})
        give back ync_ctx
    end
    to yy_ctx_reset(ync_ctx, ync_start_nodes)
        set ync_state to channel.receive(ync_ctx)
        try
            set ync_state.anchors to {}
            set ync_state.frames to []
            set ync_state.nodes to ync_start_nodes
            set ync_state.alias_nodes to 0
            set ync_state.serialize_error to ""
            set ync_state.serialize_bytes to 0
            set ync_state.serialize_lines to 0
        finally
            channel.send(ync_ctx, ync_state)
        end
        give back ync_ctx
    end
    to yy_ctx_nodes(ycn_nodes_ctx)
        set ycn_nodes_state to channel.receive(ycn_nodes_ctx)
        set ycn_node_count to 0
        try
            set ycn_node_count to ycn_nodes_state.nodes
        finally
            channel.send(ycn_nodes_ctx, ycn_nodes_state)
        end
        give back ycn_node_count
    end
    to yy_charge_node(ycn_ctx)
        import yq_yaml
        set ycn_state to channel.receive(ycn_ctx)
        set ycn_ok to no
        try
            set ycn_next to ycn_state.nodes + 1
            if ycn_next <= YY_MAX_NODES then
                set ycn_state.nodes to ycn_next
                set ycn_ok to yes
            end
        finally
            channel.send(ycn_ctx, ycn_state)
        end
        give back ycn_ok
    end
    to yy_serialize_get_error(ysge_ctx)
        set ysge_state to channel.receive(ysge_ctx)
        set ysge_error to ""
        try
            set ysge_error to ysge_state.serialize_error
        finally
            channel.send(ysge_ctx, ysge_state)
        end
        give back ysge_error
    end
    to yy_serialize_set_error(ysse_ctx, ysse_message)
        set ysse_state to channel.receive(ysse_ctx)
        try
            set ysse_state.serialize_error to ysse_message
        finally
            channel.send(ysse_ctx, ysse_state)
        end
        give back ysse_message
    end

    to yy_drop_last(ydl_items)
        import yq_yaml
        set ydl_out to []
        set ydl_i to 0
        while ydl_i < length(ydl_items) - 1
            set ydl_out to push(ydl_out, ydl_items[ydl_i])
            set ydl_i to ydl_i + 1
        end
        give back ydl_out
    end

    to yy_push(yy_ctx, yp_frame)
        import yq_yaml
        set yp_state to channel.receive(yy_ctx)
        set yp_ok to no
        try
            if length(yp_state.frames) < YY_MAX_FRAMES then
                set yp_state.frames to push(yp_state.frames, yp_frame)
                set yp_ok to yes
            end
        finally
            channel.send(yy_ctx, yp_state)
        end
        give back yp_ok
    end

    to yy_pop(yy_ctx)
        import yq_yaml
        set ypop_state to channel.receive(yy_ctx)
        set ypop_frame to {}
        try
            set ypop_n to length(ypop_state.frames)
            if ypop_n > 0 then
                set ypop_frame to ypop_state.frames[ypop_n - 1]
                set ypop_state.frames to yq_yaml.yy_drop_last(ypop_state.frames)
            end
        finally
            channel.send(yy_ctx, ypop_state)
        end
        give back ypop_frame
    end

    // ---- lines and documents ----------------------------------------------
    to yy_line_info(yli_lines, yli_index)
        set yli_line to yli_lines[yli_index]
        set yli_text to yli_line.text
        set yli_i to 0
        while yli_i < length(yli_text)
            set yli_ch to text.slice(yli_text, yli_i, 1)
            if yli_ch is " " then
                set yli_i to yli_i + 1
            else if yli_ch is "\t" then
                give back {ok: no, indent: 0, content: "", text: yli_text, number: yli_line.number, message: "tabs are not allowed for YAML indentation"}
            else
                break
            end
        end
        give back {ok: yes, indent: yli_i, content: text.slice(yli_text, yli_i, length(yli_text) - yli_i), text: yli_text, number: yli_line.number, message: ""}
    end

    to yy_next_sig(yns_lines, yns_i)
        set yns_j to yns_i
        while yns_j < length(yns_lines)
            if yq_yaml.yy_is_blank(yns_lines[yns_j].text) is no then
                give back yns_j
            end
            set yns_j to yns_j + 1
        end
        give back yns_j
    end

    to yy_make_lines(yml_text)
        import yq_yaml
        if not is_text(yml_text) then
            give back {ok: no, lines: [], message: "YAML input must be text"}
        end
        if yq_yaml.yy_output_bytes(yml_text) > YY_MAX_INPUT_BYTES then
            give back {ok: no, lines: [], message: "YAML input is larger than " + to_text(YY_MAX_INPUT_BYTES) + " bytes"}
        end
        set yml_normal to text.replace(yml_text, "\r\n", "\n")
        set yml_normal to text.replace(yml_normal, "\r", "\n")
        if text.starts_with(yml_normal, bytes.text([239, 187, 191])) then
            set yml_normal to text.slice(yml_normal, 1, length(yml_normal) - 1)
        end
        if length(yml_normal) > YY_MAX_REPEAT_CHARS then
            give back {ok: no, lines: [], message: "YAML input is larger than " + to_text(YY_MAX_REPEAT_CHARS) + " characters"}
        end
        set yml_scan_err to yq_yaml.yy_text_validation_error(yml_normal, yes)
        if yml_scan_err is not "" then
            give back {ok: no, lines: [], message: yml_scan_err}
        end
        set yml_line_bound to text.count(yml_normal, "\n") + 1
        if text.ends_with(yml_normal, "\n") then
            set yml_line_bound to yml_line_bound - 1
        end
        if yml_line_bound > YY_MAX_LINES then
            give back {ok: no, lines: [], message: "YAML input exceeds " + to_text(YY_MAX_LINES) + " lines"}
        end
        set yml_parts to text.split(yml_normal, "\n")
        if text.ends_with(yml_normal, "\n") and length(yml_parts) > 0 then
            set yml_parts to yq_yaml.yy_drop_last(yml_parts)
        end
        set yml_out to []
        set yml_n to 0
        for each yml_line in yml_parts
            set yml_n to yml_n + 1
            set yml_expanded to yq_yaml.yy_expand_compact(yml_line, yml_n)
            if yml_expanded.ok is no then
                give back {ok: no, lines: [], message: yml_expanded.message}
            end
            if length(yml_out) + length(yml_expanded.lines) > YY_MAX_LINES then
                give back {ok: no, lines: [], message: "YAML input exceeds " + to_text(YY_MAX_LINES) + " lines"}
            end
            set yml_out to chain(yml_out, yml_expanded.lines)
        end
        give back {ok: yes, lines: yml_out, message: ""}
    end

    to yy_expand_compact(yec_text, yec_number)
        set yec_lead to 0
        while yec_lead < length(yec_text) and yy_char(yec_text, yec_lead) is " "
            set yec_lead to yec_lead + 1
        end
        set yec_indent to text.slice(yec_text, 0, yec_lead)
        set yec_rest to text.slice(yec_text, yec_lead, length(yec_text) - yec_lead)
        set yec_out to []
        set yec_go to yes
        set yec_depth to 0
        while yec_go is yes
            if not text.starts_with(yec_rest, "-") then
                set yec_go to no
            end
            if length(yec_rest) is not 1 and yq_yaml.yy_is_space_char(yq_yaml.yy_char(yec_rest, 1)) is no then
                set yec_go to no
            end
            if yec_go is no then
                break
            end
            if length(yec_rest) <= 2 then
                set yec_go to no
                break
            end
            set yec_after to text.slice(yec_rest, 2, length(yec_rest) - 2)
            if text.starts_with(yec_after, "-") is yes and (length(yec_after) is 1 or yq_yaml.yy_is_space_char(yq_yaml.yy_char(yec_after, 1)) is yes) then
                set yec_depth to yec_depth + 1
                if yec_depth > YY_MAX_DEPTH then
                    give back {ok: no, lines: [], message: "YAML compact nesting exceeds " + to_text(YY_MAX_DEPTH)}
                end
                set yec_out to push(yec_out, {text: yec_indent + "-", number: yec_number})
                set yec_indent to yec_indent + "  "
                set yec_rest to yec_after
            else
                set yec_go to no
            end
        end
        set yec_out to push(yec_out, {text: yec_indent + yec_rest, number: yec_number})
        give back {ok: yes, lines: yec_out, message: ""}
    end

    to yy_split_documents(ysd_text)
        import yq_yaml
        set ysd_made to yq_yaml.yy_make_lines(ysd_text)
        if ysd_made.ok is no then
            give back {ok: no, docs: [], message: ysd_made.message}
        end
        set ysd_lines to ysd_made.lines
        set ysd_docs to []
        set ysd_current to []
        set ysd_started to no
        for each ysd_line in ysd_lines
            set ysd_clean to yq_yaml.yy_trim(yq_yaml.yy_strip_comment(ysd_line.text))
            if yq_yaml.yy_is_doc_start(ysd_line.text) is yes then
                if ysd_started is yes or yq_yaml.yy_has_content(ysd_current) is yes then
                    if length(ysd_docs) >= YY_MAX_DOCUMENTS then
                        give back {ok: no, docs: [], message: "YAML stream exceeds " + to_text(YY_MAX_DOCUMENTS) + " documents"}
                    end
                    set ysd_docs to push(ysd_docs, ysd_current)
                end
                set ysd_current to []
                set ysd_started to yes
                set ysd_tail to yq_yaml.yy_doc_start_tail(ysd_line.text)
                if yq_yaml.yy_trim(ysd_tail) is not "" then
                    set ysd_current to push(ysd_current, {text: ysd_tail, number: ysd_line.number})
                end
            else if yq_yaml.yy_is_doc_end(ysd_line.text) is yes then
                if ysd_started is yes or yq_yaml.yy_has_content(ysd_current) is yes then
                    if length(ysd_docs) >= YY_MAX_DOCUMENTS then
                        give back {ok: no, docs: [], message: "YAML stream exceeds " + to_text(YY_MAX_DOCUMENTS) + " documents"}
                    end
                    set ysd_docs to push(ysd_docs, ysd_current)
                end
                set ysd_current to []
                set ysd_started to no
            else
                set ysd_current to push(ysd_current, ysd_line)
            end
        end
        if ysd_started is yes or yq_yaml.yy_has_content(ysd_current) is yes then
            if length(ysd_docs) >= YY_MAX_DOCUMENTS then
                give back {ok: no, docs: [], message: "YAML stream exceeds " + to_text(YY_MAX_DOCUMENTS) + " documents"}
            end
            set ysd_docs to push(ysd_docs, ysd_current)
        end
        give back {ok: yes, docs: ysd_docs, message: ""}
    end

    to yy_is_doc_start(yds_text)
        set yds_trim to yq_yaml.yy_trim_left(yds_text)
        if not text.starts_with(yds_trim, "---") then
            give back no
        end
        if length(yds_trim) is 3 then
            give back yes
        end
        give back yq_yaml.yy_is_space_char(text.slice(yds_trim, 3, 1))
    end

    to yy_doc_start_tail(ydt_text)
        set ydt_trim to yq_yaml.yy_trim_left(ydt_text)
        if length(ydt_trim) <= 3 then
            give back ""
        end
        set ydt_tail to text.slice(ydt_trim, 3, length(ydt_trim) - 3)
        if yq_yaml.yy_is_space_char(text.slice(ydt_tail, 0, 1)) then
            set ydt_tail to text.slice(ydt_tail, 1, length(ydt_tail) - 1)
        end
        give back yq_yaml.yy_trim_left(ydt_tail)
    end

    to yy_is_doc_end(yds_text)
        set yds_trim to yq_yaml.yy_trim_left(yds_text)
        give back yds_trim is "..." or text.starts_with(yds_trim, "... ")
    end

    to yy_has_content(yhc_lines)
        import yq_yaml
        for each yhc_line in yhc_lines
            if yq_yaml.yy_is_blank(yhc_line.text) is no then
                give back yes
            end
        end
        give back no
    end

    // ---- block parsing -----------------------------------------------------
    to yy_parse_block(yb_lines, yb_start, yb_min, yb_depth, yy_ctx)
        import yq_yaml
        if yb_depth > YY_MAX_DEPTH then
            give back {ok: no, value: nothing, next: yb_start, message: "YAML nesting exceeds " + to_text(YY_MAX_DEPTH), line: 1, column: 1}
        end
        set yb_j to yq_yaml.yy_next_sig(yb_lines, yb_start)
        if yb_j >= length(yb_lines) then
            give back {ok: yes, value: nothing, next: yb_j, message: "", line: 1, column: 1}
        end
        set yb_info to yq_yaml.yy_line_info(yb_lines, yb_j)
        if yb_info.ok is no then
            give back {ok: no, value: nothing, next: yb_j, message: yb_info.message, line: yb_info.number, column: yb_info.indent + 1}
        end
        if yb_info.indent < yb_min then
            give back {ok: yes, value: nothing, next: yb_j, message: "", line: yb_info.number, column: yb_info.indent + 1}
        end
        set yb_content to yq_yaml.yy_trim(yq_yaml.yy_strip_comment(yb_info.content))
        if yq_yaml.yy_is_block_header(yb_content) is yes then
            set yb_block to yq_yaml.yy_parse_block_scalar(yb_lines, yb_j + 1, yb_info.indent, yb_content)
            if yb_block.ok is no then
                give back {ok: no, value: nothing, next: yb_block.next, message: yb_block.message, line: yb_info.number, column: yb_info.indent + 1}
            end
            give back {ok: yes, value: yb_block.value, next: yb_block.next, message: "", line: yb_info.number, column: yb_info.indent + 1}
        end
        if yq_yaml.yy_is_seq_item(yb_content) is yes then
            give back yq_yaml.yy_parse_seq(yb_lines, yb_j, yb_info.indent, yb_depth, yy_ctx)
        end
        if yq_yaml.yy_map_separator(yb_content) >= 0 then
            give back yq_yaml.yy_parse_map(yb_lines, yb_j, yb_info.indent, yb_depth, yy_ctx)
        end
        set yb_inline to yq_yaml.yy_parse_inline(yb_info.content, yb_info.number, yb_info.indent + 1, yy_ctx)
        if yb_inline.ok is no then
            give back {ok: no, value: nothing, next: yb_j + 1, message: yb_inline.message, line: yb_inline.line, column: yb_inline.column}
        end
        give back {ok: yes, value: yb_inline.value, next: yb_j + 1, message: "", line: yb_info.number, column: yb_info.indent + 1}
    end

    to yy_parse_map_entry(yme_lines, yme_index, yme_indent, yme_content, yme_depth, yy_ctx)
        import yq_yaml
        if yq_yaml.yy_charge_node(yy_ctx) is no then
            give back {ok: no, key: "", value: nothing, next: yme_index + 1, message: "YAML document exceeds " + to_text(YY_MAX_NODES) + " nodes", line: yme_lines[yme_index].number, column: yme_indent + 1}
        end
        set yme_sep to yq_yaml.yy_map_separator(yme_content)
        if yme_sep < 0 then
            give back {ok: no, key: "", value: nothing, next: yme_index + 1, message: "expected 'key: value'", line: yme_lines[yme_index].number, column: yme_indent + 1}
        end
        set yme_key_res to yq_yaml.yy_parse_key(text.slice(yme_content, 0, yme_sep))
        if yme_key_res.ok is no then
            give back {ok: no, key: "", value: nothing, next: yme_index + 1, message: yme_key_res.message, line: yme_lines[yme_index].number, column: yme_indent + 1}
        end
        set yme_key to yme_key_res.key
        set yme_value_text to yq_yaml.yy_trim(yq_yaml.yy_strip_comment(text.slice(yme_content, yme_sep + 1, length(yme_content) - yme_sep - 1)))
        set yme_line to yme_lines[yme_index].number
        if yme_value_text is "" then
            set yme_j to yq_yaml.yy_next_sig(yme_lines, yme_index + 1)
            set yme_value to nothing
            set yme_next to yme_index + 1
            if yme_j < length(yme_lines) then
                set yme_child_info to yq_yaml.yy_line_info(yme_lines, yme_j)
                if yme_child_info.ok is no then
                    give back {ok: no, key: yme_key, value: nothing, next: yme_j, message: yme_child_info.message, line: yme_child_info.number, column: yme_child_info.indent + 1}
                end
                set yme_child_content to yq_yaml.yy_trim(yq_yaml.yy_strip_comment(yme_child_info.content))
                if yme_child_info.indent > yme_indent or (yme_child_info.indent is yme_indent and yq_yaml.yy_is_seq_item(yme_child_content) is yes) then
                    if yq_yaml.yy_push(yy_ctx, {index: yme_index, indent: yme_indent, key: yme_key, line: yme_line}) is no then
                        give back {ok: no, key: yme_key, value: nothing, next: yme_index, message: "YAML parser frame stack exceeds " + to_text(YY_MAX_FRAMES), line: yme_line, column: yme_indent + 1}
                    end
                    set yme_child to yq_yaml.yy_parse_block(yme_lines, yme_index + 1, yme_indent, yme_depth + 1, yy_ctx)
                    set yme_frame to yq_yaml.yy_pop(yy_ctx)
                    set yme_index to yme_frame.index
                    set yme_indent to yme_frame.indent
                    set yme_key to yme_frame.key
                    set yme_line to yme_frame.line
                    if yme_child.ok is no then
                        give back yme_child
                    end
                    set yme_value to yme_child.value
                    set yme_next to yme_child.next
                end
            end
            give back {ok: yes, key: yme_key, value: yme_value, next: yme_next, message: "", line: yme_line, column: yme_indent + 1}
        end
        if yq_yaml.yy_is_block_header(yme_value_text) is yes then
            set yme_block to yq_yaml.yy_parse_block_scalar(yme_lines, yme_index + 1, yme_indent, yme_value_text)
            if yme_block.ok is no then
                give back {ok: no, key: yme_key, value: nothing, next: yme_block.next, message: yme_block.message, line: yme_line, column: yme_indent + 1}
            end
            give back {ok: yes, key: yme_key, value: yme_block.value, next: yme_block.next, message: "", line: yme_line, column: yme_indent + 1}
        end
        set yme_inline to yq_yaml.yy_parse_inline(yme_value_text, yme_line, yme_indent + yme_sep + 2, yy_ctx)
        if yme_inline.ok is no then
            give back {ok: no, key: yme_key, value: nothing, next: yme_index + 1, message: yme_inline.message, line: yme_inline.line, column: yme_inline.column}
        end
        give back {ok: yes, key: yme_key, value: yme_inline.value, next: yme_index + 1, message: "", line: yme_line, column: yme_indent + 1}
    end

    to yy_parse_map(ym_lines, ym_start, ym_indent, ym_depth, yy_ctx)
        import yq_yaml
        set ym_out to []
        set ym_seen to collections.defaultdict(no)
        set ym_i to ym_start
        while ym_i < length(ym_lines)
            set ym_i to yq_yaml.yy_next_sig(ym_lines, ym_i)
            if ym_i >= length(ym_lines) then
                break
            end
            set ym_info to yq_yaml.yy_line_info(ym_lines, ym_i)
            if ym_info.ok is no then
                give back {ok: no, value: nothing, next: ym_i, message: ym_info.message, line: ym_info.number, column: ym_info.indent + 1}
            end
            if ym_info.indent < ym_indent then
                break
            end
            if ym_info.indent > ym_indent then
                give back {ok: no, value: nothing, next: ym_i, message: "unexpected indentation", line: ym_info.number, column: ym_info.indent + 1}
            end
            set ym_content to yq_yaml.yy_trim(yq_yaml.yy_strip_comment(ym_info.content))
            if yq_yaml.yy_is_seq_item(ym_content) is yes then
                break
            end
            if yq_yaml.yy_push(yy_ctx, {i: ym_i, indent: ym_indent, depth: ym_depth, out: ym_out, seen: ym_seen}) is no then
                give back {ok: no, value: nothing, next: ym_i, message: "YAML parser frame stack exceeds " + to_text(YY_MAX_FRAMES), line: ym_info.number, column: ym_info.indent + 1}
            end
            set ym_entry to yq_yaml.yy_parse_map_entry(ym_lines, ym_i, ym_indent, ym_content, ym_depth, yy_ctx)
            set ym_frame to yq_yaml.yy_pop(yy_ctx)
            set ym_i to ym_frame.i
            set ym_indent to ym_frame.indent
            set ym_depth to ym_frame.depth
            set ym_out to ym_frame.out
            set ym_seen to ym_frame.seen
            if ym_entry.ok is no then
                give back {ok: no, value: nothing, next: ym_entry.next, message: ym_entry.message, line: ym_entry.line, column: ym_entry.column}
            end
            if length(ym_out) >= YY_MAX_KEYS then
                give back {ok: no, value: nothing, next: ym_i, message: "mapping exceeds " + to_text(YY_MAX_KEYS) + " keys", line: ym_entry.line, column: ym_indent + 1}
            end
            set ym_seen_entry to collections.get(ym_seen, ym_entry.key)
            if ym_seen_entry is not nothing and ym_seen_entry.value is yes then
                give back {ok: no, value: nothing, next: ym_i, message: "duplicate mapping key '" + to_text(ym_entry.key) + "'", line: ym_entry.line, column: ym_indent + 1}
            end
            set ym_seen to collections.put(ym_seen, ym_entry.key, yes)
            set ym_out to push(ym_out, {key: ym_entry.key, value: ym_entry.value})
            set ym_i to ym_entry.next
        end
        give back {ok: yes, value: yq_yaml.yy_obj_from_entries(ym_out), next: ym_i, message: "", line: 1, column: 1}
    end

    to yy_parse_seq_item(ysi_lines, ysi_index, ysi_indent, ysi_depth, yy_ctx)
        import yq_yaml
        if yq_yaml.yy_charge_node(yy_ctx) is no then
            give back {ok: no, value: nothing, next: ysi_index + 1, message: "YAML document exceeds " + to_text(YY_MAX_NODES) + " nodes", line: ysi_index + 1, column: ysi_indent + 1}
        end
        set ysi_info to yq_yaml.yy_line_info(ysi_lines, ysi_index)
        if ysi_info.ok is no then
            give back {ok: no, value: nothing, next: ysi_index + 1, message: ysi_info.message, line: ysi_info.number, column: ysi_info.indent + 1}
        end
        set ysi_rest to text.slice(ysi_info.content, 1, length(ysi_info.content) - 1)
        if length(ysi_rest) > 0 and yq_yaml.yy_is_space_char(yq_yaml.yy_char(ysi_rest, 0)) is yes then
            set ysi_rest to text.slice(ysi_rest, 1, length(ysi_rest) - 1)
        end
        set ysi_left to yq_yaml.yy_trim_left(ysi_rest)
        set ysi_lead to length(ysi_rest) - length(ysi_left)
        set ysi_child_indent to ysi_indent + 2 + ysi_lead
        set ysi_content to yq_yaml.yy_trim(yq_yaml.yy_strip_comment(ysi_left))
        if ysi_content is "" then
            set ysi_j to yq_yaml.yy_next_sig(ysi_lines, ysi_index + 1)
            if ysi_j < length(ysi_lines) then
                set ysi_ci to yq_yaml.yy_line_info(ysi_lines, ysi_j)
                if ysi_ci.ok is no then
                    give back {ok: no, value: nothing, next: ysi_j, message: ysi_ci.message, line: ysi_ci.number, column: ysi_ci.indent + 1}
                end
                if ysi_ci.indent > ysi_indent then
                    if yq_yaml.yy_push(yy_ctx, {index: ysi_index, indent: ysi_indent, depth: ysi_depth}) is no then
                        give back {ok: no, value: nothing, next: ysi_index, message: "YAML parser frame stack exceeds " + to_text(YY_MAX_FRAMES), line: ysi_info.number, column: ysi_indent + 1}
                    end
                    set ysi_child to yq_yaml.yy_parse_block(ysi_lines, ysi_index + 1, ysi_indent + 1, ysi_depth + 1, yy_ctx)
                    set ysi_frame to yq_yaml.yy_pop(yy_ctx)
                    set ysi_index to ysi_frame.index
                    set ysi_indent to ysi_frame.indent
                    set ysi_depth to ysi_frame.depth
                    if ysi_child.ok is no then
                        give back ysi_child
                    end
                    give back {ok: yes, value: ysi_child.value, next: ysi_child.next, message: "", line: ysi_info.number, column: ysi_indent + 1}
                end
            end
            give back {ok: yes, value: nothing, next: ysi_index + 1, message: "", line: ysi_info.number, column: ysi_indent + 1}
        end
        if yq_yaml.yy_is_block_header(ysi_content) is yes then
            set ysi_block to yq_yaml.yy_parse_block_scalar(ysi_lines, ysi_index + 1, ysi_indent, ysi_content)
            if ysi_block.ok is no then
                give back {ok: no, value: nothing, next: ysi_block.next, message: ysi_block.message, line: ysi_info.number, column: ysi_indent + 1}
            end
            give back {ok: yes, value: ysi_block.value, next: ysi_block.next, message: "", line: ysi_info.number, column: ysi_indent + 1}
        end
        if yq_yaml.yy_map_separator(ysi_content) >= 0 then
            set ysi_out to []
            if yq_yaml.yy_push(yy_ctx, {index: ysi_index, indent: ysi_indent, depth: ysi_depth, out: ysi_out, content: ysi_content, child_indent: ysi_child_indent}) is no then
                give back {ok: no, value: nothing, next: ysi_index, message: "YAML parser frame stack exceeds " + to_text(YY_MAX_FRAMES), line: ysi_info.number, column: ysi_indent + 1}
            end
            set ysi_first to yq_yaml.yy_parse_map_entry(ysi_lines, ysi_index, ysi_child_indent, ysi_content, ysi_depth + 1, yy_ctx)
            set ysi_frame to yq_yaml.yy_pop(yy_ctx)
            set ysi_index to ysi_frame.index
            set ysi_indent to ysi_frame.indent
            set ysi_depth to ysi_frame.depth
            set ysi_out to ysi_frame.out
            set ysi_content to ysi_frame.content
            set ysi_child_indent to ysi_frame.child_indent
            if ysi_first.ok is no then
                give back {ok: no, value: nothing, next: ysi_first.next, message: ysi_first.message, line: ysi_first.line, column: ysi_first.column}
            end
            set ysi_out to push(ysi_out, {key: ysi_first.key, value: ysi_first.value})
            set ysi_i to ysi_first.next
            set ysi_map to yq_yaml.yy_parse_map_continue(ysi_lines, ysi_i, ysi_child_indent, ysi_depth + 1, ysi_out, yy_ctx)
            if ysi_map.ok is no then
                give back ysi_map
            end
            give back {ok: yes, value: ysi_map.value, next: ysi_map.next, message: "", line: ysi_info.number, column: ysi_indent + 1}
        end
        set ysi_inline to yq_yaml.yy_parse_inline(ysi_left, ysi_info.number, ysi_indent + 1, yy_ctx)
        if ysi_inline.ok is no then
            give back {ok: no, value: nothing, next: ysi_index + 1, message: ysi_inline.message, line: ysi_inline.line, column: ysi_inline.column}
        end
        set ysi_after to yq_yaml.yy_next_sig(ysi_lines, ysi_index + 1)
        if ysi_after < length(ysi_lines) then
            set ysi_ai to yq_yaml.yy_line_info(ysi_lines, ysi_after)
            if ysi_ai.indent > ysi_indent then
                give back {ok: no, value: nothing, next: ysi_after, message: "unexpected nested content after a sequence scalar", line: ysi_ai.number, column: ysi_ai.indent + 1}
            end
        end
        give back {ok: yes, value: ysi_inline.value, next: ysi_index + 1, message: "", line: ysi_info.number, column: ysi_indent + 1}
    end

    to yy_parse_map_continue(ymc_lines, ymc_start, ymc_indent, ymc_depth, ymc_out, yy_ctx)
        import yq_yaml
        set ymc_seen to collections.defaultdict(no)
        for each ymc_existing_entry in ymc_out
            set ymc_seen to collections.put(ymc_seen, ymc_existing_entry.key, yes)
        end
        set ymc_out2 to ymc_out
        set ymc_i to ymc_start
        while ymc_i < length(ymc_lines)
            set ymc_i to yq_yaml.yy_next_sig(ymc_lines, ymc_i)
            if ymc_i >= length(ymc_lines) then
                break
            end
            set ymc_info to yq_yaml.yy_line_info(ymc_lines, ymc_i)
            if ymc_info.ok is no then
                give back {ok: no, value: nothing, next: ymc_i, message: ymc_info.message, line: ymc_info.number, column: ymc_info.indent + 1}
            end
            if ymc_info.indent < ymc_indent then
                break
            end
            if ymc_info.indent > ymc_indent then
                give back {ok: no, value: nothing, next: ymc_i, message: "unexpected indentation", line: ymc_info.number, column: ymc_info.indent + 1}
            end
            set ymc_content to yq_yaml.yy_trim(yq_yaml.yy_strip_comment(ymc_info.content))
            if yq_yaml.yy_is_seq_item(ymc_content) is yes then
                break
            end
            if yq_yaml.yy_push(yy_ctx, {i: ymc_i, indent: ymc_indent, depth: ymc_depth, out: ymc_out2, seen: ymc_seen}) is no then
                give back {ok: no, value: nothing, next: ymc_i, message: "YAML parser frame stack exceeds " + to_text(YY_MAX_FRAMES), line: ymc_info.number, column: ymc_info.indent + 1}
            end
            set ymc_entry to yq_yaml.yy_parse_map_entry(ymc_lines, ymc_i, ymc_indent, ymc_content, ymc_depth, yy_ctx)
            set ymc_frame to yq_yaml.yy_pop(yy_ctx)
            set ymc_i to ymc_frame.i
            set ymc_indent to ymc_frame.indent
            set ymc_depth to ymc_frame.depth
            set ymc_out2 to ymc_frame.out
            set ymc_seen to ymc_frame.seen
            if ymc_entry.ok is no then
                give back {ok: no, value: nothing, next: ymc_entry.next, message: ymc_entry.message, line: ymc_entry.line, column: ymc_entry.column}
            end
            if length(ymc_out2) >= YY_MAX_KEYS then
                give back {ok: no, value: nothing, next: ymc_i, message: "mapping exceeds " + to_text(YY_MAX_KEYS) + " keys", line: ymc_entry.line, column: ymc_indent + 1}
            end
            set ymc_seen_entry to collections.get(ymc_seen, ymc_entry.key)
            if ymc_seen_entry is not nothing and ymc_seen_entry.value is yes then
                give back {ok: no, value: nothing, next: ymc_i, message: "duplicate mapping key '" + to_text(ymc_entry.key) + "'", line: ymc_entry.line, column: ymc_indent + 1}
            end
            set ymc_seen to collections.put(ymc_seen, ymc_entry.key, yes)
            set ymc_out2 to push(ymc_out2, {key: ymc_entry.key, value: ymc_entry.value})
            set ymc_i to ymc_entry.next
        end
        give back {ok: yes, value: yq_yaml.yy_obj_from_entries(ymc_out2), next: ymc_i, message: "", line: 1, column: 1}
    end

    to yy_parse_seq(ys_lines, ys_start, ys_indent, ys_depth, yy_ctx)
        import yq_yaml
        set ys_out to []
        set ys_i to ys_start
        while ys_i < length(ys_lines)
            set ys_i to yq_yaml.yy_next_sig(ys_lines, ys_i)
            if ys_i >= length(ys_lines) then
                break
            end
            set ys_info to yq_yaml.yy_line_info(ys_lines, ys_i)
            if ys_info.ok is no then
                give back {ok: no, value: nothing, next: ys_i, message: ys_info.message, line: ys_info.number, column: ys_info.indent + 1}
            end
            if ys_info.indent < ys_indent then
                break
            end
            if ys_info.indent > ys_indent then
                give back {ok: no, value: nothing, next: ys_i, message: "unexpected indentation", line: ys_info.number, column: ys_info.indent + 1}
            end
            if yq_yaml.yy_is_seq_item(yq_yaml.yy_trim(yq_yaml.yy_strip_comment(ys_info.content))) is no then
                break
            end
            if length(ys_out) >= YY_MAX_ITEMS then
                give back {ok: no, value: nothing, next: ys_i, message: "sequence exceeds " + to_text(YY_MAX_ITEMS) + " items", line: ys_info.number, column: ys_info.indent + 1}
            end
            if yq_yaml.yy_push(yy_ctx, {i: ys_i, indent: ys_indent, depth: ys_depth, out: ys_out}) is no then
                give back {ok: no, value: nothing, next: ys_i, message: "YAML parser frame stack exceeds " + to_text(YY_MAX_FRAMES), line: ys_info.number, column: ys_info.indent + 1}
            end
            set ys_item to yq_yaml.yy_parse_seq_item(ys_lines, ys_i, ys_indent, ys_depth, yy_ctx)
            set ys_frame to yq_yaml.yy_pop(yy_ctx)
            set ys_i to ys_frame.i
            set ys_indent to ys_frame.indent
            set ys_depth to ys_frame.depth
            set ys_out to ys_frame.out
            if ys_item.ok is no then
                give back {ok: no, value: nothing, next: ys_item.next, message: ys_item.message, line: ys_item.line, column: ys_item.column}
            end
            set ys_out to push(ys_out, ys_item.value)
            set ys_i to ys_item.next
        end
        give back {ok: yes, value: ys_out, next: ys_i, message: "", line: 1, column: 1}
    end

    // ---- block scalars -----------------------------------------------------
    to yy_is_block_header(ybh_text)
        set ybh_t to yq_yaml.yy_trim(ybh_text)
        if ybh_t is "" then
            give back no
        end
        set ybh_first to text.slice(ybh_t, 0, 1)
        if ybh_first is not "|" and ybh_first is not ">" then
            give back no
        end
        set ybh_rest to text.slice(ybh_t, 1, length(ybh_t) - 1)
        if ybh_rest is "" then
            give back yes
        end
        if regex.is_match(ybh_rest, "^[+-]?[1-9]?$") is yes then
            give back yes
        end
        if regex.is_match(ybh_rest, "^[1-9][+-]$") is yes then
            give back yes
        end
        give back no
    end

    to yy_parse_block_scalar(ybs_lines, ybs_start, ybs_parent_indent, ybs_header)
        import yq_yaml
        set ybs_header_t to yq_yaml.yy_trim(ybs_header)
        set ybs_style to text.slice(ybs_header_t, 0, 1)
        set ybs_rest to text.slice(ybs_header_t, 1, length(ybs_header_t) - 1)
        set ybs_chomp to "clip"
        set ybs_explicit to 0
        set ybs_r to 0
        while ybs_r < length(ybs_rest)
            set ybs_rc to text.slice(ybs_rest, ybs_r, 1)
            if ybs_rc is "-" then
                set ybs_chomp to "strip"
            else if ybs_rc is "+" then
                set ybs_chomp to "keep"
            else if ybs_rc is "1" or ybs_rc is "2" or ybs_rc is "3" or ybs_rc is "4" or ybs_rc is "5" or ybs_rc is "6" or ybs_rc is "7" or ybs_rc is "8" or ybs_rc is "9" then
                set ybs_explicit to to_number(ybs_rc)
            end
            set ybs_r to ybs_r + 1
        end
        set ybs_i to ybs_start
        set ybs_raw to []
        while ybs_i < length(ybs_lines)
            set ybs_text to ybs_lines[ybs_i].text
            if yq_yaml.yy_trim(ybs_text) is "" then
                set ybs_raw to push(ybs_raw, "")
                set ybs_i to ybs_i + 1
            else
                set ybs_info to yq_yaml.yy_line_info(ybs_lines, ybs_i)
                if ybs_info.ok is no then
                    give back {ok: no, value: nothing, next: ybs_i, message: ybs_info.message, line: ybs_info.number, column: ybs_info.indent + 1}
                end
                if ybs_info.indent <= ybs_parent_indent then
                    break
                end
                set ybs_raw to push(ybs_raw, {text: ybs_text, indent: ybs_info.indent, number: ybs_info.number})
                set ybs_i to ybs_i + 1
            end
        end
        set ybs_content_indent to -1
        if ybs_explicit > 0 then
            set ybs_content_indent to ybs_parent_indent + ybs_explicit
        end
        if ybs_content_indent < 0 then
            for each ybs_probe in ybs_raw
                if is_record(ybs_probe) then
                    if ybs_content_indent < 0 or ybs_probe.indent < ybs_content_indent then
                        set ybs_content_indent to ybs_probe.indent
                    end
                end
            end
        end
        if ybs_content_indent < 0 then
            set ybs_content_indent to ybs_parent_indent + 1
        end
        set ybs_texts to []
        for each ybs_item in ybs_raw
            if is_record(ybs_item) then
                if ybs_item.indent >= ybs_content_indent then
                    set ybs_texts to push(ybs_texts, text.slice(ybs_item.text, ybs_content_indent, length(ybs_item.text) - ybs_content_indent))
                else
                    set ybs_texts to push(ybs_texts, yq_yaml.yy_trim_left(ybs_item.text))
                end
            else
                set ybs_texts to push(ybs_texts, "")
            end
        end
        set ybs_value to ""
        if ybs_style is "|" then
            set ybs_value to text.join(ybs_texts, "\n")
        else
            set ybs_fold_parts to []
            set ybs_prev_blank to yes
            for each ybs_line in ybs_texts
                if ybs_line is "" then
                    set ybs_fold_parts to push(ybs_fold_parts, "\n")
                    set ybs_prev_blank to yes
                else
                    if ybs_prev_blank is no then
                        set ybs_fold_parts to push(ybs_fold_parts, " ")
                    end
                    set ybs_fold_parts to push(ybs_fold_parts, ybs_line)
                    set ybs_prev_blank to no
                end
            end
            set ybs_value to text.join(ybs_fold_parts, "")
        end
        if ybs_chomp is "clip" then
            set ybs_value to yy_trim_right_newlines(ybs_value) + "\n"
        else if ybs_chomp is "strip" then
            set ybs_value to yy_trim_right_newlines(ybs_value)
        else
            set ybs_value to ybs_value + "\n"
        end
        give back {ok: yes, value: ybs_value, next: ybs_i, message: "", line: 1, column: 1}
    end

    to yy_trim_right_newlines(ytrn_text)
        set ytrn_i to length(ytrn_text)
        while ytrn_i > 0 and yy_char(ytrn_text, ytrn_i - 1) is "\n"
            set ytrn_i to ytrn_i - 1
        end
        give back text.slice(ytrn_text, 0, ytrn_i)
    end

    // ---- public API --------------------------------------------------------
    to yy_parse_documents(ypd_text)
        import yq_yaml
        import jq_core
        if not is_text(ypd_text) then
            give back {ok: no, docs: [], records: [], errors: [{message: "YAML input must be text", line: 1, column: 1}], message: "YAML input must be text"}
        end
        set ypd_ctx to yq_yaml.yy_pool_acquire()
        try
        yq_yaml.yy_ctx_reset(ypd_ctx, 0)
        set ypd_split to yq_yaml.yy_split_documents(ypd_text)
        if ypd_split.ok is no then
            give back {ok: no, docs: [], records: [], errors: [{message: ypd_split.message, line: 1, column: 1}], message: ypd_split.message}
        end
        set ypd_segments to ypd_split.docs
        set ypd_docs to []
        set ypd_records to []
        set ypd_error to nothing
        set ypd_nodes_used to 0
        for each ypd_segment in ypd_segments
            if yq_yaml.yy_has_content(ypd_segment) is no then
                set ypd_docs to push(ypd_docs, nothing)
                set ypd_records to push(ypd_records, {ok: yes, value: nothing, line: 1})
            else
                yq_yaml.yy_ctx_reset(ypd_ctx, ypd_nodes_used)
                set ypd_parsed to yq_yaml.yy_parse_block(ypd_segment, 0, 0, 0, ypd_ctx)
                set ypd_nodes_used to yq_yaml.yy_ctx_nodes(ypd_ctx)
                if ypd_parsed.ok is no then
                    set ypd_error to {message: ypd_parsed.message, line: ypd_parsed.line, column: ypd_parsed.column}
                else
                    set ypd_docs to push(ypd_docs, ypd_parsed.value)
                    set ypd_records to push(ypd_records, {ok: yes, value: ypd_parsed.value, line: 1})
                end
            end
        end
        if ypd_error is not nothing then
            give back {ok: no, docs: ypd_docs, records: ypd_records, errors: [ypd_error], message: ypd_error.message}
        end
        set ypd_finite to jq_core.jq_finite_error(ypd_docs)
        if ypd_finite is not "" then
            give back {ok: no, docs: [], records: [], errors: [{message: ypd_finite, line: 1, column: 1}], message: ypd_finite}
        end
        give back {ok: yes, docs: ypd_docs, records: ypd_records, errors: [], message: ""}
        finally
            yq_yaml.yy_pool_release(ypd_ctx)
        end
    end

    to yy_parse_document(ypdv_text)
        set ypdv_result to yy_parse_documents(ypdv_text)
        if ypdv_result.ok is no then
            give back ypdv_result
        end
        if length(ypdv_result.docs) is 0 then
            give back {ok: yes, value: nothing, docs: [], message: ""}
        end
        give back {ok: yes, value: ypdv_result.docs[0], docs: ypdv_result.docs, message: ""}
    end

    // ---- serialization -----------------------------------------------------
    to yy_text_block_safe(ytbs_text)
        import yq_yaml
        if not is_text(ytbs_text) then
            give back no
        end
        if yq_yaml.yy_text_validation_error(ytbs_text, yes) is not "" then
            give back no
        end
        if text.contains(ytbs_text, "\r") or text.contains(ytbs_text, "\t") then
            give back no
        end
        for each ytbs_line in text.split(ytbs_text, "\n")
            if ytbs_line is not "" and yy_trim(ytbs_line) is "" then
                give back no
            end
        end
        give back yes
    end

    to yy_render_text_checked(yrt_text)
        import yq_yaml
        set yrt_limit to "YAML output exceeds " + to_text(YY_MAX_OUTPUT_BYTES) + " bytes"
        if yrt_text is "" then
            give back {ok: yes, text: "\"\"", message: ""}
        end
        if text.contains(yrt_text, "\n") then
            if yq_yaml.yy_text_block_safe(yrt_text) is yes then
                set yrt_ml to yq_yaml.yy_render_multiline(yrt_text)
                if yq_yaml.yy_output_bytes(yrt_ml) > YY_MAX_OUTPUT_BYTES then
                    give back {ok: no, text: "", message: yrt_limit}
                end
                give back {ok: yes, text: yrt_ml, message: ""}
            end
            give back yq_yaml.yy_quote_text_checked(yrt_text)
        end
        if yq_yaml.yy_plain_safe(yrt_text) is yes then
            if yq_yaml.yy_output_bytes(yrt_text) > YY_MAX_OUTPUT_BYTES then
                give back {ok: no, text: "", message: yrt_limit}
            end
            give back {ok: yes, text: yrt_text, message: ""}
        end
        give back yq_yaml.yy_quote_text_checked(yrt_text)
    end

    to yy_render_text(yrt_text)
        import yq_yaml
        set yrt_res to yq_yaml.yy_render_text_checked(yrt_text)
        if yrt_res.ok is no then
            give back ""
        end
        give back yrt_res.text
    end

    to yy_number_text_checked(yntc_value)
        import yq_yaml
        if not is_number(yntc_value) then
            give back {ok: no, text: "", message: "number is not finite"}
        end
        try
            if yntc_value is not yntc_value then
                give back {ok: no, text: "", message: "number is not finite"}
            end
        catch error
            give back {ok: no, text: "", message: "number is not finite"}
        end
        set yntc_text to ""
        try
            set yntc_text to to_text(yntc_value)
        catch error
            give back {ok: no, text: "", message: "number is not finite"}
        end
        if not is_text(yntc_text) or yntc_text is "" then
            give back {ok: no, text: "", message: "number is not finite"}
        end
        if length(yntc_text) > YY_MAX_NUMBER_TEXT then
            give back {ok: no, text: "", message: "number is not finite"}
        end
        set yntc_lower to text.lowercase(yntc_text)
        if text.contains(yntc_lower, "nan") or text.contains(yntc_lower, "inf") then
            give back {ok: no, text: "", message: "number is not finite"}
        end
        try
            if yntc_value > 1.7976931348623157e308 or yntc_value < -1.7976931348623157e308 then
                give back {ok: no, text: "", message: "number is not finite"}
            end
        catch error
            give back {ok: no, text: "", message: "number is not finite"}
        end
        try
            set yntc_back to to_number(yntc_text)
            if not is_number(yntc_back) then
                give back {ok: no, text: "", message: "number is not round-trippable"}
            end
        catch error
            give back {ok: no, text: "", message: "number is not round-trippable"}
        end
        if yq_yaml.yy_output_bytes(yntc_text) > YY_MAX_OUTPUT_BYTES then
            give back {ok: no, text: "", message: "YAML output exceeds " + to_text(YY_MAX_OUTPUT_BYTES) + " bytes"}
        end
        give back {ok: yes, text: yntc_text, message: ""}
    end

    to yy_render_scalar_ctx(ysrc_value, ysrc_ctx)
        import yq_yaml
        if is_number(ysrc_value) then
            set ysrc_num to yq_yaml.yy_number_text_checked(ysrc_value)
            if ysrc_num.ok is no then
                yq_yaml.yy_serialize_set_error(ysrc_ctx, ysrc_num.message)
                give back "null"
            end
        end
        set ysrc_out to yq_yaml.yy_render_scalar(ysrc_value)
        if ysrc_out is "" then
            if yq_yaml.yy_serialize_get_error(ysrc_ctx) is "" then
                yq_yaml.yy_serialize_set_error(ysrc_ctx, "YAML output exceeds " + to_text(YY_MAX_OUTPUT_BYTES) + " bytes")
            end
            give back "\"\""
        end
        give back ysrc_out
    end

    to yy_render_scalar(ysr_value)
        import yq_yaml
        if ysr_value is nothing then
            give back "null"
        end
        if ysr_value is yes then
            give back "true"
        end
        if ysr_value is no then
            give back "false"
        end
        if is_number(ysr_value) then
            set ysr_num to yq_yaml.yy_number_text_checked(ysr_value)
            if ysr_num.ok is no then
                give back "null"
            end
            give back ysr_num.text
        end
        if is_text(ysr_value) then
            set ysr_res to yq_yaml.yy_render_text_checked(ysr_value)
            if ysr_res.ok is no then
                give back ""
            end
            give back ysr_res.text
        end
        set ysr_fb to yq_yaml.yy_quote_text_checked(to_text(ysr_value))
        if ysr_fb.ok is no then
            give back ""
        end
        give back ysr_fb.text
    end

    to yy_plain_safe(yps_text)
        import yq_yaml
        if yps_text is "" then
            give back no
        end
        if yq_yaml.yy_text_validation_error(yps_text, yes) is not "" then
            give back no
        end
        if yy_trim(yps_text) is not yps_text then
            give back no
        end
        if text.contains(yps_text, ": ") or text.contains(yps_text, " #") then
            give back no
        end
        if text.ends_with(yps_text, ":") then
            give back no
        end
        if yps_text is "..." or text.starts_with(yps_text, "... ") or yps_text is "---" or text.starts_with(yps_text, "--- ") then
            give back no
        end
        if yy_looks_typed(yps_text) is yes then
            give back no
        end
        set yps_first to text.slice(yps_text, 0, 1)
        if text.contains("-?:,[]{}#&*!|>'\"%@`", yps_first) then
            give back no
        end
        if text.contains(yps_text, "\n") or text.contains(yps_text, "\r") or text.contains(yps_text, "\t") then
            give back no
        end
        give back yes
    end

    to yy_looks_typed(ylt_text)
        if ylt_text is "null" or ylt_text is "Null" or ylt_text is "NULL" or ylt_text is "~" then
            give back yes
        end
        if ylt_text is "true" or ylt_text is "True" or ylt_text is "TRUE" then
            give back yes
        end
        if ylt_text is "false" or ylt_text is "False" or ylt_text is "FALSE" then
            give back yes
        end
        if length(ylt_text) > YY_MAX_NUMBER_TEXT then
            give back no
        end
        give back yy_is_number_text(ylt_text)
    end

    to yy_multiline_parts(ymp_text)
        set ymp_trailing to 0
        set ymp_end to length(ymp_text)
        while ymp_end > 0 and yy_char(ymp_text, ymp_end - 1) is "\n"
            set ymp_trailing to ymp_trailing + 1
            set ymp_end to ymp_end - 1
        end
        set ymp_base to text.slice(ymp_text, 0, ymp_end)
        if ymp_trailing is 0 then
            give back {header: "|2-", lines: text.split(ymp_text, "\n")}
        end
        if ymp_trailing is 1 then
            give back {header: "|2", lines: text.split(ymp_base, "\n")}
        end
        set ymp_all to text.split(ymp_text, "\n")
        set ymp_lines to []
        set ymp_i to 0
        while ymp_i < length(ymp_all) - 1
            set ymp_lines to push(ymp_lines, ymp_all[ymp_i])
            set ymp_i to ymp_i + 1
        end
        give back {header: "|2+", lines: ymp_lines}
    end

    to yy_render_multiline(ym_text)
        import yq_yaml
        set ym_parts to yq_yaml.yy_multiline_parts(ym_text)
        set ym_out to [ym_parts.header]
        for each ym_line in ym_parts.lines
            set ym_out to push(ym_out, "  " + ym_line)
        end
        give back text.join(ym_out, "\n")
    end

    to yy_key_text(yk_value)
        import yq_yaml
        set yk_text to yk_value
        if yk_text is "" then
            give back "\"\""
        end
        if yq_yaml.yy_plain_safe(yk_text) is yes then
            give back yk_text
        end
        set yk_quoted to yq_yaml.yy_quote_text_checked(yk_text)
        if yk_quoted.ok is no then
            give back ""
        end
        give back yk_quoted.text
    end

    to yy_key_text_ctx(yk_value, yk_ctx)
        import yq_yaml
        set yk_text to yk_value
        if yk_text is "" then
            give back "\"\""
        end
        if yq_yaml.yy_plain_safe(yk_text) is yes then
            give back yk_text
        end
        set yk_quoted to yq_yaml.yy_quote_text_checked(yk_text)
        if yk_quoted.ok is no then
            yq_yaml.yy_serialize_set_error(yk_ctx, yk_quoted.message)
            give back "\"\""
        end
        give back yk_quoted.text
    end

    to yy_push_line(ypl_lines, ypl_line, ypl_ctx)
        import yq_yaml
        set ypl_state to channel.receive(ypl_ctx)
        set ypl_result to ypl_lines
        try
            set ypl_line_bytes to 0
            try
                set ypl_line_bytes to length(bytes.from_text(ypl_line))
            catch error
                set ypl_line_bytes to length(ypl_line)
            end
            set ypl_add to ypl_line_bytes
            if ypl_state.serialize_lines > 0 then
                set ypl_add to ypl_add + 1
            end
            set ypl_next to ypl_state.serialize_bytes + ypl_add
            if ypl_next > YY_MAX_OUTPUT_BYTES then
                set ypl_state.serialize_error to "YAML output exceeds " + to_text(YY_MAX_OUTPUT_BYTES) + " bytes"
            else
                set ypl_state.serialize_bytes to ypl_next
                set ypl_state.serialize_lines to ypl_state.serialize_lines + 1
                set ypl_result to push(ypl_lines, ypl_line)
            end
        finally
            channel.send(ypl_ctx, ypl_state)
        end
        give back ypl_result
    end

    to yy_output_bytes(yob_text)
        import yq_yaml
        if not is_text(yob_text) then
            give back 0
        end
        // ASCII fast path avoids allocating a byte list for large plain
        // payloads; non-ASCII text is measured in bounded chunks.
        if regex.is_match(yob_text, "[^\\x00-\\x7F]") is no then
            give back length(yob_text)
        end
        set yob_total to 0
        set yob_pos to 0
        set yob_total_chars to length(yob_text)
        while yob_pos < yob_total_chars
            set yob_take to yob_total_chars - yob_pos
            if yob_take > 16384 then
                set yob_take to 16384
            end
            set yob_chunk to text.slice(yob_text, yob_pos, yob_take)
            try
                set yob_total to yob_total + length(bytes.from_text(yob_chunk))
            catch error
                set yob_total to yob_total + length(yob_chunk)
            end
            set yob_pos to yob_pos + yob_take
        end
        give back yob_total
    end

    to yy_emit_block(yeb_value, yeb_indent, yeb_lines, yy_ctx)
        import yq_yaml
        // Iterative emitter: recursion in Redblue shares caller locals through
        // dynamic scoping, so an explicit linked task stack keeps traversal
        // order and depth accounting deterministic without clobbering frames.
        set yeb_out to yeb_lines
        set yeb_stack to {empty: no, task: {kind: "block", value: yeb_value, indent: yeb_indent, depth: 0}, next: {empty: yes, task: {}, next: nothing}}
        while yeb_stack.empty is no and yq_yaml.yy_serialize_get_error(yy_ctx) is ""
            set yeb_task to yeb_stack.task
            set yeb_stack to yeb_stack.next
            if yeb_task.kind is "line" then
                set yeb_out to yq_yaml.yy_push_line(yeb_out, yeb_task.text, yy_ctx)
            else
                set yeb_d to yeb_task.depth
                if yeb_d >= YY_MAX_SERIALIZE_DEPTH then
                    yq_yaml.yy_serialize_set_error(yy_ctx, "YAML serializer nesting depth exceeds " + to_text(YY_MAX_SERIALIZE_DEPTH))
                else
                    set yeb_v to yeb_task.value
                    set yeb_ind to yeb_task.indent
                    set yeb_pad to yq_yaml.yy_repeat(" ", yeb_ind)
                    if is_record(yeb_v) then
                        set yeb_keys to keys(yeb_v)
                        if length(yeb_keys) is 0 then
                            set yeb_out to yq_yaml.yy_push_line(yeb_out, yeb_pad + "{}", yy_ctx)
                        else
                            set yeb_i to length(yeb_keys) - 1
                            while yeb_i >= 0
                                set yeb_key to yeb_keys[yeb_i]
                                set yeb_child to collections.field(yeb_v, yeb_key)
                                set yeb_key_text to yq_yaml.yy_key_text_ctx(yeb_key, yy_ctx)
                                if yq_yaml.yy_is_multiline_text(yeb_child) is yes and yq_yaml.yy_text_block_safe(yeb_child) is yes then
                                    set yeb_parts to yq_yaml.yy_multiline_parts(yeb_child)
                                    set yeb_ml_pad to yq_yaml.yy_repeat(" ", yeb_ind + 2)
                                    set yeb_mi to length(yeb_parts.lines) - 1
                                    while yeb_mi >= 0
                                        set yeb_stack to {empty: no, task: {kind: "line", text: yeb_ml_pad + yeb_parts.lines[yeb_mi], indent: 0, depth: 0}, next: yeb_stack}
                                        set yeb_mi to yeb_mi - 1
                                    end
                                    set yeb_stack to {empty: no, task: {kind: "line", text: yeb_pad + yeb_key_text + ": " + yeb_parts.header, indent: 0, depth: 0}, next: yeb_stack}
                                else if yq_yaml.yy_is_container_scalar(yeb_child) is yes then
                                    set yeb_stack to {empty: no, task: {kind: "line", text: yeb_pad + yeb_key_text + ": " + yq_yaml.yy_render_scalar_ctx(yeb_child, yy_ctx), indent: 0, depth: 0}, next: yeb_stack}
                                else if yq_yaml.yy_is_empty_container(yeb_child) is yes then
                                    set yeb_stack to {empty: no, task: {kind: "line", text: yeb_pad + yeb_key_text + ": " + yq_yaml.yy_empty_container_text(yeb_child), indent: 0, depth: 0}, next: yeb_stack}
                                else
                                    set yeb_stack to {empty: no, task: {kind: "block", value: yeb_child, indent: yeb_ind + 2, depth: yeb_d + 1}, next: yeb_stack}
                                    set yeb_stack to {empty: no, task: {kind: "line", text: yeb_pad + yeb_key_text + ":", indent: 0, depth: 0}, next: yeb_stack}
                                end
                                set yeb_i to yeb_i - 1
                            end
                        end
                    else if is_list(yeb_v) then
                        if length(yeb_v) is 0 then
                            set yeb_out to yq_yaml.yy_push_line(yeb_out, yeb_pad + "[]", yy_ctx)
                        else
                            set yeb_i to length(yeb_v) - 1
                            while yeb_i >= 0
                                set yeb_child to yeb_v[yeb_i]
                                if yq_yaml.yy_is_multiline_text(yeb_child) is yes and yq_yaml.yy_text_block_safe(yeb_child) is yes then
                                    set yeb_parts to yq_yaml.yy_multiline_parts(yeb_child)
                                    set yeb_ml_pad to yq_yaml.yy_repeat(" ", yeb_ind + 2)
                                    set yeb_mi to length(yeb_parts.lines) - 1
                                    while yeb_mi >= 0
                                        set yeb_stack to {empty: no, task: {kind: "line", text: yeb_ml_pad + yeb_parts.lines[yeb_mi], indent: 0, depth: 0}, next: yeb_stack}
                                        set yeb_mi to yeb_mi - 1
                                    end
                                    set yeb_stack to {empty: no, task: {kind: "line", text: yeb_pad + "- " + yeb_parts.header, indent: 0, depth: 0}, next: yeb_stack}
                                else if yq_yaml.yy_is_container_scalar(yeb_child) is yes then
                                    set yeb_stack to {empty: no, task: {kind: "line", text: yeb_pad + "- " + yq_yaml.yy_render_scalar_ctx(yeb_child, yy_ctx), indent: 0, depth: 0}, next: yeb_stack}
                                else if yq_yaml.yy_is_empty_container(yeb_child) is yes then
                                    set yeb_stack to {empty: no, task: {kind: "line", text: yeb_pad + "- " + yq_yaml.yy_empty_container_text(yeb_child), indent: 0, depth: 0}, next: yeb_stack}
                                else
                                    set yeb_stack to {empty: no, task: {kind: "block", value: yeb_child, indent: yeb_ind + 2, depth: yeb_d + 1}, next: yeb_stack}
                                    set yeb_stack to {empty: no, task: {kind: "line", text: yeb_pad + "-", indent: 0, depth: 0}, next: yeb_stack}
                                end
                                set yeb_i to yeb_i - 1
                            end
                        end
                    else
                        set yeb_out to yq_yaml.yy_push_line(yeb_out, yeb_pad + yq_yaml.yy_render_scalar_ctx(yeb_v, yy_ctx), yy_ctx)
                    end
                end
            end
        end
        give back yeb_out
    end

    to yy_is_multiline_text(ymt_value)
        if is_text(ymt_value) is no then
            give back no
        end
        if text.contains(ymt_value, "\n") is yes then
            give back yes
        end
        give back no
    end

    to yy_is_container_scalar(ycs_value)
        if ycs_value is nothing or ycs_value is yes or ycs_value is no then
            give back yes
        end
        if is_number(ycs_value) or is_text(ycs_value) then
            give back yes
        end
        give back no
    end

    to yy_is_empty_container(yec_value)
        if is_list(yec_value) then
            if length(yec_value) is 0 then
                give back yes
            end
        end
        if is_record(yec_value) then
            if length(keys(yec_value)) is 0 then
                give back yes
            end
        end
        give back no
    end

    to yy_empty_container_text(yet_value)
        if is_list(yet_value) then
            give back "[]"
        end
        give back "{}"
    end

    to yy_preflight_overflow(yyb_value)
        import yq_yaml
        // Fast lower-bound scan using UTF-8 byte lengths. Serialized YAML is
        // never smaller than the raw text bytes it contains, so an oversized
        // tree can be rejected before expensive per-character validation.
        set yyb_stack to [yyb_value]
        set yyb_i to 0
        set yyb_total to 0
        while yyb_i < length(yyb_stack)
            set yyb_cur to yyb_stack[yyb_i]
            set yyb_i to yyb_i + 1
            if is_text(yyb_cur) then
                set yyb_total to yyb_total + yq_yaml.yy_output_bytes(yyb_cur)
            else if is_record(yyb_cur) then
                for each yyb_key in keys(yyb_cur)
                    set yyb_total to yyb_total + yq_yaml.yy_output_bytes(yyb_key) + 1
                    set yyb_stack to push(yyb_stack, collections.field(yyb_cur, yyb_key))
                end
            else if is_list(yyb_cur) then
                for each yyb_item in yyb_cur
                    set yyb_stack to push(yyb_stack, yyb_item)
                end
            end
            if yyb_total > YY_MAX_OUTPUT_BYTES then
                give back yes
            end
        end
        give back no
    end

    to yy_serialize_validation_error(ysv_value)
        import yq_yaml
        set ysv_stack to [ysv_value]
        set ysv_i to 0
        while ysv_i < length(ysv_stack)
            set ysv_cur to ysv_stack[ysv_i]
            set ysv_i to ysv_i + 1
            if is_text(ysv_cur) then
                set ysv_err to yq_yaml.yy_text_validation_error(ysv_cur, yes)
                if ysv_err is not "" then
                    give back ysv_err
                end
            else if is_record(ysv_cur) then
                for each ysv_key in keys(ysv_cur)
                    set ysv_kerr to yq_yaml.yy_text_validation_error(ysv_key, yes)
                    if ysv_kerr is not "" then
                        give back ysv_kerr
                    end
                    set ysv_stack to push(ysv_stack, collections.field(ysv_cur, ysv_key))
                end
            else if is_list(ysv_cur) then
                for each ysv_item in ysv_cur
                    set ysv_stack to push(ysv_stack, ysv_item)
                end
            end
        end
        give back ""
    end

    to yy_stringify_checked(ysf_value)
        import yq_yaml
        import jq_core
        set ysf_finite to jq_core.jq_finite_error(ysf_value)
        if ysf_finite is not "" then
            give back {ok: no, output: "", message: ysf_finite}
        end
        set ysf_validate to yq_yaml.yy_serialize_validation_error(ysf_value)
        if ysf_validate is not "" then
            give back {ok: no, output: "", message: "YAML output cannot serialize: " + ysf_validate}
        end
        if ysf_value is nothing then
            give back {ok: yes, output: "null", message: ""}
        end
        if ysf_value is yes then
            give back {ok: yes, output: "true", message: ""}
        end
        if ysf_value is no then
            give back {ok: yes, output: "false", message: ""}
        end
        if is_number(ysf_value) then
            set ysf_num to yq_yaml.yy_number_text_checked(ysf_value)
            if ysf_num.ok is no then
                give back {ok: no, output: "", message: ysf_num.message}
            end
            if yq_yaml.yy_output_bytes(ysf_num.text) > YY_MAX_OUTPUT_BYTES then
                give back {ok: no, output: "", message: "YAML output exceeds " + to_text(YY_MAX_OUTPUT_BYTES) + " bytes"}
            end
            give back {ok: yes, output: ysf_num.text, message: ""}
        end
        if is_text(ysf_value) then
            if yq_yaml.yy_output_bytes(ysf_value) > YY_MAX_OUTPUT_BYTES then
                give back {ok: no, output: "", message: "YAML output exceeds " + to_text(YY_MAX_OUTPUT_BYTES) + " bytes"}
            end
            set ysf_text_res to yq_yaml.yy_render_text_checked(ysf_value)
            if ysf_text_res.ok is no then
                give back {ok: no, output: "", message: ysf_text_res.message}
            end
            give back {ok: yes, output: ysf_text_res.text, message: ""}
        end
        if is_list(ysf_value) then
            if yq_yaml.yy_preflight_overflow(ysf_value) is yes then
                give back {ok: no, output: "", message: "YAML output exceeds " + to_text(YY_MAX_OUTPUT_BYTES) + " bytes"}
            end
            set yy_ctx to yq_yaml.yy_pool_acquire()
            try
                yq_yaml.yy_ctx_reset(yy_ctx, 0)
                set ysf_lines to yq_yaml.yy_emit_block(ysf_value, 0, [], yy_ctx)
                set ysf_error to yq_yaml.yy_serialize_get_error(yy_ctx)
                if ysf_error is not "" then
                    give back {ok: no, output: "", message: ysf_error}
                end
                set ysf_joined to text.join(ysf_lines, "\n")
                if yq_yaml.yy_output_bytes(ysf_joined) > YY_MAX_OUTPUT_BYTES then
                    give back {ok: no, output: "", message: "YAML output exceeds " + to_text(YY_MAX_OUTPUT_BYTES) + " bytes"}
                end
                give back {ok: yes, output: ysf_joined, message: ""}
            finally
                yq_yaml.yy_pool_release(yy_ctx)
            end
        end
        if is_record(ysf_value) then
            if yq_yaml.yy_preflight_overflow(ysf_value) is yes then
                give back {ok: no, output: "", message: "YAML output exceeds " + to_text(YY_MAX_OUTPUT_BYTES) + " bytes"}
            end
            set yy_ctx2 to yq_yaml.yy_pool_acquire()
            try
                yq_yaml.yy_ctx_reset(yy_ctx2, 0)
                set ysf_lines2 to yq_yaml.yy_emit_block(ysf_value, 0, [], yy_ctx2)
                set ysf_error2 to yq_yaml.yy_serialize_get_error(yy_ctx2)
                if ysf_error2 is not "" then
                    give back {ok: no, output: "", message: ysf_error2}
                end
                set ysf_joined2 to text.join(ysf_lines2, "\n")
                if yq_yaml.yy_output_bytes(ysf_joined2) > YY_MAX_OUTPUT_BYTES then
                    give back {ok: no, output: "", message: "YAML output exceeds " + to_text(YY_MAX_OUTPUT_BYTES) + " bytes"}
                end
                give back {ok: yes, output: ysf_joined2, message: ""}
            finally
                yq_yaml.yy_pool_release(yy_ctx2)
            end
        end
        set ysf_fallback to yq_yaml.yy_quote_text_checked(to_text(ysf_value))
        if ysf_fallback.ok is no then
            give back {ok: no, output: "", message: ysf_fallback.message}
        end
        give back {ok: yes, output: ysf_fallback.text, message: ""}
    end

    to yy_stringify(ysf_value)
        import yq_yaml
        set ysf_checked to yq_yaml.yy_stringify_checked(ysf_value)
        give back ysf_checked.output
    end

    to yy_stringify_documents_checked(ysd_value)
        import yq_yaml
        if yq_yaml.yy_preflight_overflow(ysd_value) is yes then
            give back {ok: no, output: "", message: "YAML output exceeds " + to_text(YY_MAX_OUTPUT_BYTES) + " bytes"}
        end
        if not is_list(ysd_value) then
            set ysd_one to yq_yaml.yy_stringify_checked(ysd_value)
            if ysd_one.ok is no then
                give back {ok: no, output: "", message: ysd_one.message}
            end
            set ysd_one_out to ysd_one.output + "\n"
            if yq_yaml.yy_output_bytes(ysd_one_out) > YY_MAX_OUTPUT_BYTES then
                give back {ok: no, output: "", message: "YAML output exceeds " + to_text(YY_MAX_OUTPUT_BYTES) + " bytes"}
            end
            give back {ok: yes, output: ysd_one_out, message: ""}
        end
        set ysd_parts to []
        set ysd_total to 0
        for each ysd_doc in ysd_value
            set ysd_doc_res to yq_yaml.yy_stringify_checked(ysd_doc)
            if ysd_doc_res.ok is no then
                give back {ok: no, output: "", message: ysd_doc_res.message}
            end
            set ysd_total to ysd_total + yq_yaml.yy_output_bytes(ysd_doc_res.output) + 7
            if ysd_total > YY_MAX_OUTPUT_BYTES then
                give back {ok: no, output: "", message: "YAML output exceeds " + to_text(YY_MAX_OUTPUT_BYTES) + " bytes"}
            end
            set ysd_parts to push(ysd_parts, ysd_doc_res.output)
        end
        if length(ysd_parts) is 0 then
            give back {ok: yes, output: "", message: ""}
        end
        if length(ysd_parts) is 1 then
            set ysd_single to ysd_parts[0] + "\n"
            if yq_yaml.yy_output_bytes(ysd_single) > YY_MAX_OUTPUT_BYTES then
                give back {ok: no, output: "", message: "YAML output exceeds " + to_text(YY_MAX_OUTPUT_BYTES) + " bytes"}
            end
            give back {ok: yes, output: ysd_single, message: ""}
        end
        set ysd_joined to "---\n" + text.join(ysd_parts, "\n---\n") + "\n"
        if yq_yaml.yy_output_bytes(ysd_joined) > YY_MAX_OUTPUT_BYTES then
            give back {ok: no, output: "", message: "YAML output exceeds " + to_text(YY_MAX_OUTPUT_BYTES) + " bytes"}
        end
        give back {ok: yes, output: ysd_joined, message: ""}
    end

    to yy_stringify_documents(ysd_value)
        import yq_yaml
        set ysd_checked to yq_yaml.yy_stringify_documents_checked(ysd_value)
        give back ysd_checked.output
    end

    export all
end
