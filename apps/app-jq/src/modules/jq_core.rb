// app-jq: a self-contained, jq-compatible JSON query engine for Redblue.
//
// Layers:
//   1. byte and JSON helpers with deterministic offsets and depth limits,
//   2. a jq filter lexer and recursive-descent parser,
//   3. a stream-returning filter evaluator,
//   4. a CLI shell with jq-style --slurp, --raw-output and --exit-status.
//
// Redblue locals are dynamically scoped, so every helper below prefixes its
// variables with a function-specific tag. That convention keeps nested calls
// from clobbering their caller's loop counters.
module Jq
    constant APP_NAME to "app-jq"
    constant APP_VERSION to "0.1.0"
    constant MAX_JSON_DEPTH to 128
    constant MAX_EVAL_DEPTH to 256
    constant MAX_FILTER_CHARS to 65536
    constant MAX_VALUE_CHARS to 16777216
    constant UNSAFE_CONTROL_PATTERN to "[\u0000-\u0008\u000b-\u001f\u007f]"
    constant HEX_DIGITS to "0123456789abcdefABCDEF"

    // ---- Small generic helpers -------------------------------------------
    to jq_text(jqt_v, jqt_f)
        if is_text(jqt_v) then
            give back jqt_v
        end
        give back jqt_f
    end
    to jq_is_blank(jqb_v)
        if not is_text(jqb_v) then
            give back yes
        end
        give back text.trim(jqb_v) is ""
    end
    to jq_char_at(jqc_v, jqc_i)
        if not is_text(jqc_v) then
            give back ""
        end
        if jqc_i < 0 or jqc_i >= length(jqc_v) then
            give back ""
        end
        give back text.slice(jqc_v, jqc_i, 1)
    end
    to jq_starts_at(jqs_v, jqs_i, jqs_p)
        if not is_text(jqs_v) or not is_text(jqs_p) then
            give back no
        end
        if jqs_i < 0 or jqs_i + length(jqs_p) > length(jqs_v) then
            give back no
        end
        give back text.slice(jqs_v, jqs_i, length(jqs_p)) is jqs_p
    end
    to jq_is_ws_char(jqw_c)
        if not is_text(jqw_c) or length(jqw_c) is not 1 then
            give back no
        end
        give back jqw_c is " " or jqw_c is "\t" or jqw_c is "\r" or jqw_c is "\n"
    end
    to jq_is_digit_char(jqd_c)
        if not is_text(jqd_c) or length(jqd_c) is not 1 then
            give back no
        end
        give back text.index_of("0123456789", jqd_c) is not nothing
    end
    to jq_is_hex_char(jqh_c)
        if not is_text(jqh_c) or length(jqh_c) is not 1 then
            give back no
        end
        give back text.index_of(HEX_DIGITS, jqh_c) is not nothing
    end
    to jq_is_ident_start(jqi_c)
        if not is_text(jqi_c) or length(jqi_c) is not 1 then
            give back no
        end
        set jqi_src to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_"
        give back text.index_of(jqi_src, jqi_c) is not nothing
    end
    to jq_is_ident_char(jxic_c)
        if jq_is_ident_start(jxic_c) is yes then
            give back yes
        end
        give back jq_is_digit_char(jxic_c)
    end
    to jq_repeat_text(jqr_v, jqr_n)
        set jqr_out to []
        set jqr_i to 0
        while jqr_i < jqr_n
            set jqr_out to push(jqr_out, jqr_v)
            set jqr_i to jqr_i + 1
        end
        give back text.join(jqr_out, "")
    end
    to jq_contains_value(jqcv_values, jqcv_wanted)
        for each jqcv_item in jqcv_values
            if jqcv_item is jqcv_wanted then
                give back yes
            end
        end
        give back no
    end
    to jq_list_index(jqli_values, jqli_wanted)
        set jqli_i to 0
        while jqli_i < length(jqli_values)
            if jqli_values[jqli_i] is jqli_wanted then
                give back jqli_i
            end
            set jqli_i to jqli_i + 1
        end
        give back nothing
    end
    to jq_slice_safe(jqss_v, jqss_s, jqss_len)
        if not is_text(jqss_v) then
            give back ""
        end
        if jqss_s < 0 then
            set jqss_s to 0
        end
        if jqss_s > length(jqss_v) then
            set jqss_s to length(jqss_v)
        end
        if jqss_len < 0 then
            set jqss_len to 0
        end
        if jqss_s + jqss_len > length(jqss_v) then
            set jqss_len to length(jqss_v) - jqss_s
        end
        give back text.slice(jqss_v, jqss_s, jqss_len)
    end
    to jq_join_list(jqjl_values, jqjl_sep)
        set jqjl_parts to []
        for each jqjl_item in jqjl_values
            set jqjl_parts to push(jqjl_parts, jq_text(jqjl_item, ""))
        end
        give back text.join(jqjl_parts, jqjl_sep)
    end
    to jq_sorted_unique(jqsu_values)
        set jqsu_out to []
        for each jqsu_item in jqsu_values
            if jq_contains_value(jqsu_out, jqsu_item) is no then
                set jqsu_out to push(jqsu_out, jqsu_item)
            end
        end
        give back jqsu_out
    end
    to jq_prefix_of(jqpo_v, jqpo_p)
        if not is_text(jqpo_v) or not is_text(jqpo_p) then
            give back no
        end
        if length(jqpo_p) > length(jqpo_v) then
            give back no
        end
        give back text.slice(jqpo_v, 0, length(jqpo_p)) is jqpo_p
    end
    to jq_suffix_of(jqso_v, jqso_s)
        if not is_text(jqso_v) or not is_text(jqso_s) then
            give back no
        end
        if length(jqso_s) > length(jqso_v) then
            give back no
        end
        give back text.slice(jqso_v, length(jqso_v) - length(jqso_s), length(jqso_s)) is jqso_s
    end
    to jq_reverse_list(jqrl_values)
        set jqrl_out to []
        set jqrl_i to length(jqrl_values) - 1
        while jqrl_i >= 0
            set jqrl_out to push(jqrl_out, jqrl_values[jqrl_i])
            set jqrl_i to jqrl_i - 1
        end
        give back jqrl_out
    end
    to jq_codepoint(jqcp_ch)
        set jqcp_raw to bytes.from_text(jqcp_ch)
        set jqcp_n to length(jqcp_raw)
        if jqcp_n <= 0 then
            give back 0
        end
        set jqcp_b0 to jqcp_raw[0]
        if jqcp_n is 1 then
            give back jqcp_b0
        end
        if jqcp_n is 2 then
            give back jqcp_b0 % 32 * 64 + jqcp_raw[1] % 64
        end
        if jqcp_n is 3 then
            give back jqcp_b0 % 16 * 4096 + jqcp_raw[1] % 64 * 64 + jqcp_raw[2] % 64
        end
        if jqcp_n is 4 then
            give back jqcp_b0 % 8 * 262144 + jqcp_raw[1] % 64 * 4096 + jqcp_raw[2] % 64 * 64 + jqcp_raw[3] % 64
        end
        give back 0
    end
    to jq_text_compare(jqtc_l, jqtc_r)
        set jqtc_li to 0
        set jqtc_ri to 0
        while jqtc_li < length(jqtc_l) and jqtc_ri < length(jqtc_r)
            set jqtc_lc to jq_codepoint(text.slice(jqtc_l, jqtc_li, 1))
            set jqtc_rc to jq_codepoint(text.slice(jqtc_r, jqtc_ri, 1))
            if jqtc_lc < jqtc_rc then
                give back -1
            end
            if jqtc_lc > jqtc_rc then
                give back 1
            end
            set jqtc_li to jqtc_li + 1
            set jqtc_ri to jqtc_ri + 1
        end
        if length(jqtc_l) < length(jqtc_r) then
            give back -1
        end
        if length(jqtc_l) > length(jqtc_r) then
            give back 1
        end
        give back 0
    end
    to jq_utf8_byte_length(jqul_v)
        if not is_text(jqul_v) then
            give back 0
        end
        set jqul_total to 0
        set jqul_i to 0
        while jqul_i < length(jqul_v)
            set jqul_total to jqul_total + length(bytes.from_text(text.slice(jqul_v, jqul_i, 1)))
            set jqul_i to jqul_i + 1
        end
        give back jqul_total
    end
    to jq_byte_offset(jqbo_v, jqbo_i)
        if not is_text(jqbo_v) then
            give back 0
        end
        if jqbo_i <= 0 then
            give back 0
        end
        if jqbo_i > length(jqbo_v) then
            set jqbo_i to length(jqbo_v)
        end
        give back jq_utf8_byte_length(text.slice(jqbo_v, 0, jqbo_i))
    end
    to jq_line_column(jqlc_v, jqlc_i)
        if not is_text(jqlc_v) then
            give back {line: 1, column: 1}
        end
        if jqlc_i > length(jqlc_v) then
            set jqlc_i to length(jqlc_v)
        end
        set jqlc_line to 1
        set jqlc_last to -1
        set jqlc_i2 to 0
        while jqlc_i2 < jqlc_i
            if jq_char_at(jqlc_v, jqlc_i2) is "\n" then
                set jqlc_line to jqlc_line + 1
                set jqlc_last to jqlc_i2
            end
            set jqlc_i2 to jqlc_i2 + 1
        end
        give back {line: jqlc_line, column: jqlc_i - jqlc_last}
    end
    // Advance a byte/line/column cursor from one character index to another.
    // Stream parsing calls this once per consumed slice so position tracking is
    // linear in the input size instead of rescanning from index zero.
    to jq_advance_pos(jqap_text, jqap_from, jqap_to, jqap_byte, jqap_line, jqap_column)
        set jqap_i to jqap_from
        set jqap_b to jqap_byte
        set jqap_l to jqap_line
        set jqap_c to jqap_column
        if jqap_to > length(jqap_text) then
            set jqap_to to length(jqap_text)
        end
        if jqap_from < 0 then
            set jqap_i to 0
        end
        while jqap_i < jqap_to
            set jqap_ch to text.slice(jqap_text, jqap_i, 1)
            set jqap_b to jqap_b + length(bytes.from_text(jqap_ch))
            if jqap_ch is "\n" then
                set jqap_l to jqap_l + 1
                set jqap_c to 1
            else
                set jqap_c to jqap_c + 1
            end
            set jqap_i to jqap_i + 1
        end
        give back {index: jqap_i, byte: jqap_b, line: jqap_l, column: jqap_c}
    end
    to jq_error_at(jqea_text, jqea_index, jqea_msg)
        set jqea_byte to jq_byte_offset(jqea_text, jqea_index)
        set jqea_lc to jq_line_column(jqea_text, jqea_index)
        give back {ok: no, message: jqea_msg + " at byte " + to_text(jqea_byte) + " (line " + to_text(jqea_lc.line) + ", column " + to_text(jqea_lc.column) + ")", offset: jqea_byte, line: jqea_lc.line, column: jqea_lc.column}
    end
    to jq_trim_json_ws(jqtw_v)
        set jqtw_start to 0
        set jqtw_fin to length(jqtw_v)
        while jqtw_start < jqtw_fin and jq_is_ws_char(jq_char_at(jqtw_v, jqtw_start))
            set jqtw_start to jqtw_start + 1
        end
        while jqtw_fin > jqtw_start and jq_is_ws_char(jq_char_at(jqtw_v, jqtw_fin - 1))
            set jqtw_fin to jqtw_fin - 1
        end
        give back text.slice(jqtw_v, jqtw_start, jqtw_fin - jqtw_start)
    end

    // ---- UTF-8 validation for raw byte input ------------------------------
    to jq_parse_bytes(jqpb_raw)
        if not is_list(jqpb_raw) then
            give back {ok: no, text: "", message: "bytes must be a list", offset: 0}
        end
        set jqpb_total to length(jqpb_raw)
        set jqpb_i to 0
        while jqpb_i < jqpb_total
            set jqpb_b0 to jqpb_raw[jqpb_i]
            if not is_number(jqpb_b0) or jqpb_b0 < 0 or jqpb_b0 > 255 then
                give back {ok: no, text: "", message: "invalid byte value at byte " + to_text(jqpb_i), offset: jqpb_i}
            end
            set jqpb_need to 0
            if jqpb_b0 <= 127 then
                set jqpb_need to 0
            else if jqpb_b0 >= 194 and jqpb_b0 <= 223 then
                set jqpb_need to 1
            else if jqpb_b0 >= 224 and jqpb_b0 <= 239 then
                set jqpb_need to 2
            else if jqpb_b0 >= 240 and jqpb_b0 <= 244 then
                set jqpb_need to 3
            else
                give back {ok: no, text: "", message: "invalid UTF-8 leading byte at byte " + to_text(jqpb_i), offset: jqpb_i}
            end
            if jqpb_i + jqpb_need >= jqpb_total then
                give back {ok: no, text: "", message: "truncated UTF-8 sequence at byte " + to_text(jqpb_i), offset: jqpb_i}
            end
            set jqpb_k to 1
            while jqpb_k <= jqpb_need
                set jqpb_bn to jqpb_raw[jqpb_i + jqpb_k]
                if not is_number(jqpb_bn) or jqpb_bn < 128 or jqpb_bn > 191 then
                    give back {ok: no, text: "", message: "invalid UTF-8 continuation byte at byte " + to_text(jqpb_i + jqpb_k), offset: jqpb_i + jqpb_k}
                end
                set jqpb_k to jqpb_k + 1
            end
            if jqpb_need is 2 then
                if jqpb_b0 is 224 and jqpb_raw[jqpb_i + 1] < 160 then
                    give back {ok: no, text: "", message: "overlong UTF-8 sequence at byte " + to_text(jqpb_i), offset: jqpb_i}
                end
                if jqpb_b0 is 237 and jqpb_raw[jqpb_i + 1] >= 160 then
                    give back {ok: no, text: "", message: "UTF-8 surrogate is not valid JSON text at byte " + to_text(jqpb_i), offset: jqpb_i}
                end
            end
            if jqpb_need is 3 then
                if jqpb_b0 is 240 and jqpb_raw[jqpb_i + 1] < 144 then
                    give back {ok: no, text: "", message: "overlong UTF-8 sequence at byte " + to_text(jqpb_i), offset: jqpb_i}
                end
                if jqpb_b0 is 244 and jqpb_raw[jqpb_i + 1] >= 144 then
                    give back {ok: no, text: "", message: "UTF-8 code point is out of range at byte " + to_text(jqpb_i), offset: jqpb_i}
                end
            end
            set jqpb_i to jqpb_i + 1 + jqpb_need
        end
        set jqpb_decoded to nothing
        try
            set jqpb_decoded to bytes.text(jqpb_raw)
        catch error of Error jqpb_problem
            give back {ok: no, text: "", message: "invalid UTF-8: " + jqpb_problem.message, offset: 0}
        end
        give back {ok: yes, text: jqpb_decoded, message: "", offset: 0}
    end

    // ---- JSON scanner ----------------------------------------------------
    to jq_scan_digits(jsd_text, jsd_index)
        set jsd_i to jsd_index
        while jq_is_digit_char(jq_char_at(jsd_text, jsd_i)) is yes
            set jsd_i to jsd_i + 1
        end
        give back jsd_i
    end
    to jq_scan_hex4(jsh_text, jsh_index)
        set jsh_i to jsh_index
        set jsh_n to 0
        while jsh_n < 4
            if jq_is_hex_char(jq_char_at(jsh_text, jsh_i)) is no then
                give back {ok: no, next: jsh_i, message: "incomplete unicode escape"}
            end
            set jsh_i to jsh_i + 1
            set jsh_n to jsh_n + 1
        end
        give back {ok: yes, next: jsh_i, message: ""}
    end
    to jq_scan_string(jss_text, jss_index)
        set jss_i to jss_index + 1
        while jss_i < length(jss_text)
            set jss_ch to jq_char_at(jss_text, jss_i)
            if jss_ch is "\"" then
                give back {ok: yes, next: jss_i + 1, message: ""}
            end
            if jss_ch is "\\" then
                set jss_esc to jq_char_at(jss_text, jss_i + 1)
                if jss_esc is "" then
                    give back {ok: no, next: jss_i, message: "unterminated string escape"}
                end
                if jss_esc is "\"" or jss_esc is "\\" or jss_esc is "/" or jss_esc is "b" or jss_esc is "f" or jss_esc is "n" or jss_esc is "r" or jss_esc is "t" then
                    set jss_i to jss_i + 2
                else if jss_esc is "u" then
                    set jss_hex to jq_scan_hex4(jss_text, jss_i + 2)
                    if jss_hex.ok is no then
                        give back {ok: no, next: jss_hex.next, message: jss_hex.message}
                    end
                    set jss_i to jss_hex.next
                else
                    give back {ok: no, next: jss_i + 1, message: "invalid string escape"}
                end
            else
                if jq_codepoint(jss_ch) < 32 then
                    give back {ok: no, next: jss_i, message: "control character in string is not allowed"}
                end
                set jss_i to jss_i + 1
            end
        end
        give back {ok: no, next: jss_i, message: "unterminated string"}
    end
    to jq_scan_number(jsn_text, jsn_index)
        set jsn_i to jsn_index
        if jq_char_at(jsn_text, jsn_i) is "-" then
            set jsn_i to jsn_i + 1
        end
        set jsn_ch to jq_char_at(jsn_text, jsn_i)
        if jsn_ch is "" then
            give back {ok: no, next: jsn_i, message: "invalid number"}
        end
        if jsn_ch is "0" then
            set jsn_i to jsn_i + 1
        else if jq_is_digit_char(jsn_ch) is yes then
            set jsn_i to jq_scan_digits(jsn_text, jsn_i)
        else
            give back {ok: no, next: jsn_i, message: "invalid number"}
        end
        if jq_char_at(jsn_text, jsn_i) is "." then
            set jsn_i to jsn_i + 1
            if jq_is_digit_char(jq_char_at(jsn_text, jsn_i)) is no then
                give back {ok: no, next: jsn_i, message: "invalid number fraction"}
            end
            set jsn_i to jq_scan_digits(jsn_text, jsn_i)
        end
        if jq_char_at(jsn_text, jsn_i) is "e" or jq_char_at(jsn_text, jsn_i) is "E" then
            set jsn_i to jsn_i + 1
            if jq_char_at(jsn_text, jsn_i) is "+" or jq_char_at(jsn_text, jsn_i) is "-" then
                set jsn_i to jsn_i + 1
            end
            if jq_is_digit_char(jq_char_at(jsn_text, jsn_i)) is no then
                give back {ok: no, next: jsn_i, message: "invalid number exponent"}
            end
            set jsn_i to jq_scan_digits(jsn_text, jsn_i)
        end
        give back {ok: yes, next: jsn_i, message: ""}
    end
    to jq_scan_literal(jsl_text, jsl_index, jsl_literal, jsl_kind)
        if jq_starts_at(jsl_text, jsl_index, jsl_literal) is no then
            give back {ok: no, next: jsl_index, message: "invalid literal"}
        end
        give back {ok: yes, next: jsl_index + length(jsl_literal), kind: jsl_kind, message: ""}
    end
    to jq_scan_value(jsv_text, jsv_index, jsv_depth)
        import jq_core
        if jsv_depth > MAX_JSON_DEPTH then
            give back {ok: no, next: jsv_index, message: "JSON nesting exceeds the maximum depth of " + to_text(MAX_JSON_DEPTH)}
        end
        set jsv_i to jsv_index
        while jq_is_ws_char(jq_char_at(jsv_text, jsv_i))
            set jsv_i to jsv_i + 1
        end
        set jsv_ch to jq_char_at(jsv_text, jsv_i)
        if jsv_ch is "" then
            give back {ok: no, next: jsv_i, message: "unexpected end of input"}
        end
        if jsv_ch is "\"" then
            set jsv_scanned to jq_scan_string(jsv_text, jsv_i)
            if jsv_scanned.ok is no then
                give back {ok: no, next: jsv_scanned.next, message: jsv_scanned.message}
            end
            give back {ok: yes, next: jsv_scanned.next, kind: "string", message: ""}
        end
        if jsv_ch is "[" then
            set jsv_j to jsv_i + 1
            while jq_is_ws_char(jq_char_at(jsv_text, jsv_j))
                set jsv_j to jsv_j + 1
            end
            if jq_char_at(jsv_text, jsv_j) is "]" then
                give back {ok: yes, next: jsv_j + 1, kind: "array", message: ""}
            end
            while yes
                set jsv_value_scan to jq_core.jq_scan_value(jsv_text, jsv_j, jsv_depth + 1)
                if jsv_value_scan.ok is no then
                    give back {ok: no, next: jsv_value_scan.next, message: jsv_value_scan.message}
                end
                set jsv_j to jsv_value_scan.next
                while jq_is_ws_char(jq_char_at(jsv_text, jsv_j))
                    set jsv_j to jsv_j + 1
                end
                if jq_char_at(jsv_text, jsv_j) is "" then
                    give back {ok: no, next: jsv_j, message: "unterminated array"}
                end
                if jq_char_at(jsv_text, jsv_j) is "]" then
                    give back {ok: yes, next: jsv_j + 1, kind: "array", message: ""}
                end
                if jq_char_at(jsv_text, jsv_j) is not "," then
                    give back {ok: no, next: jsv_j, message: "expected ',' or ']' in array"}
                end
                set jsv_j to jsv_j + 1
                while jq_is_ws_char(jq_char_at(jsv_text, jsv_j))
                    set jsv_j to jsv_j + 1
                end
                if jq_char_at(jsv_text, jsv_j) is "]" then
                    give back {ok: no, next: jsv_j, message: "trailing comma in array"}
                end
            end
        end
        if jsv_ch is "{" then
            set jsv_j to jsv_i + 1
            while jq_is_ws_char(jq_char_at(jsv_text, jsv_j))
                set jsv_j to jsv_j + 1
            end
            if jq_char_at(jsv_text, jsv_j) is "}" then
                give back {ok: yes, next: jsv_j + 1, kind: "object", message: ""}
            end
            while yes
                if jq_char_at(jsv_text, jsv_j) is not "\"" then
                    give back {ok: no, next: jsv_j, message: "object key must be a string"}
                end
                set jsv_key_scan to jq_scan_string(jsv_text, jsv_j)
                if jsv_key_scan.ok is no then
                    give back {ok: no, next: jsv_key_scan.next, message: jsv_key_scan.message}
                end
                set jsv_j to jsv_key_scan.next
                while jq_is_ws_char(jq_char_at(jsv_text, jsv_j))
                    set jsv_j to jsv_j + 1
                end
                if jq_char_at(jsv_text, jsv_j) is not ":" then
                    give back {ok: no, next: jsv_j, message: "expected ':' after object key"}
                end
                set jsv_j to jsv_j + 1
                set jsv_value_scan to jq_core.jq_scan_value(jsv_text, jsv_j, jsv_depth + 1)
                if jsv_value_scan.ok is no then
                    give back {ok: no, next: jsv_value_scan.next, message: jsv_value_scan.message}
                end
                set jsv_j to jsv_value_scan.next
                while jq_is_ws_char(jq_char_at(jsv_text, jsv_j))
                    set jsv_j to jsv_j + 1
                end
                if jq_char_at(jsv_text, jsv_j) is "" then
                    give back {ok: no, next: jsv_j, message: "unterminated object"}
                end
                if jq_char_at(jsv_text, jsv_j) is "}" then
                    give back {ok: yes, next: jsv_j + 1, kind: "object", message: ""}
                end
                if jq_char_at(jsv_text, jsv_j) is not "," then
                    give back {ok: no, next: jsv_j, message: "expected ',' or '}' in object"}
                end
                set jsv_j to jsv_j + 1
                while jq_is_ws_char(jq_char_at(jsv_text, jsv_j))
                    set jsv_j to jsv_j + 1
                end
                if jq_char_at(jsv_text, jsv_j) is "}" then
                    give back {ok: no, next: jsv_j, message: "trailing comma in object"}
                end
            end
        end
        if jsv_ch is "t" then
            give back jq_scan_literal(jsv_text, jsv_i, "true", "boolean")
        end
        if jsv_ch is "f" then
            give back jq_scan_literal(jsv_text, jsv_i, "false", "boolean")
        end
        if jsv_ch is "n" then
            give back jq_scan_literal(jsv_text, jsv_i, "null", "null")
        end
        if jsv_ch is "-" or jq_is_digit_char(jsv_ch) is yes then
            set jsv_scanned to jq_scan_number(jsv_text, jsv_i)
            if jsv_scanned.ok is no then
                give back {ok: no, next: jsv_scanned.next, message: jsv_scanned.message}
            end
            give back {ok: yes, next: jsv_scanned.next, kind: "number", message: ""}
        end
        give back {ok: no, next: jsv_i, message: "unexpected character '" + jsv_ch + "'"}
    end
    to jq_parse_json_value(jpv_text, jpv_base)
        if not is_text(jpv_text) then
            give back {ok: no, value: nothing, message: "JSON input must be text", offset: jpv_base, next: 0}
        end
        if length(jpv_text) > MAX_VALUE_CHARS then
            give back {ok: no, value: nothing, message: "JSON value is larger than " + to_text(MAX_VALUE_CHARS) + " characters", offset: jpv_base, next: 0}
        end
        set jpv_scan to jq_scan_value(jpv_text, 0, 1)
        if jpv_scan.ok is no then
            set jpv_problem to jq_error_at(jpv_text, jpv_scan.next, jpv_scan.message)
            give back {ok: no, value: nothing, message: jpv_problem.message, offset: jpv_base + jpv_problem.offset, next: jpv_scan.next}
        end
        set jpv_i to jpv_scan.next
        while jq_is_ws_char(jq_char_at(jpv_text, jpv_i))
            set jpv_i to jpv_i + 1
        end
        if jpv_i < length(jpv_text) then
            set jpv_problem to jq_error_at(jpv_text, jpv_i, "unexpected trailing data")
            give back {ok: no, value: nothing, message: jpv_problem.message, offset: jpv_base + jpv_problem.offset, next: jpv_i}
        end
        set jpv_parsed to nothing
        try
            set jpv_parsed to json.parse(jq_trim_json_ws(jpv_text))
        catch error of Error jpv_problem2
            give back {ok: no, value: nothing, message: "invalid JSON: " + jpv_problem2.message, offset: jpv_base, next: jpv_scan.next}
        end
        give back {ok: yes, value: jpv_parsed, message: "", offset: jpv_base, next: jpv_scan.next}
    end
    to jq_parse_json(jpj_text)
        if not is_text(jpj_text) then
            give back {ok: no, value: nothing, message: "JSON input must be text", offset: 0, line: 1, column: 1}
        end
        if length(jpj_text) > MAX_VALUE_CHARS then
            give back {ok: no, value: nothing, message: "JSON value is larger than " + to_text(MAX_VALUE_CHARS) + " characters", offset: 0, line: 1, column: 1}
        end
        set jpj_scanned to jq_parse_json_value(jpj_text, 0)
        give back jpj_scanned
    end
    to jq_next_line_index(jnli_text, jnli_index)
        set jnli_i to jnli_index
        while jnli_i < length(jnli_text)
            if jq_char_at(jnli_text, jnli_i) is "\n" then
                give back jnli_i + 1
            end
            set jnli_i to jnli_i + 1
        end
        give back length(jnli_text)
    end
    to jq_parse_stream(jps_text)
        if not is_text(jps_text) then
            give back {ok: no, values: [], records: [], errors: [{message: "JSON input must be text", offset: 0, line: 1, column: 1}]}
        end
        if length(jps_text) > MAX_VALUE_CHARS then
            give back {ok: no, values: [], records: [], errors: [{message: "input is larger than " + to_text(MAX_VALUE_CHARS) + " characters", offset: 0, line: 1, column: 1}]}
        end
        set jps_i to 0
        set jps_pos to 0
        set jps_byte to 0
        set jps_line to 1
        set jps_column to 1
        set jps_records to []
        set jps_values to []
        set jps_errors to []
        set jps_index to 0
        while jps_i < length(jps_text)
            while jq_is_ws_char(jq_char_at(jps_text, jps_i))
                set jps_i to jps_i + 1
            end
            set jps_cursor to jq_advance_pos(jps_text, jps_pos, jps_i, jps_byte, jps_line, jps_column)
            set jps_pos to jps_cursor.index
            set jps_byte to jps_cursor.byte
            set jps_line to jps_cursor.line
            set jps_column to jps_cursor.column
            if jps_i >= length(jps_text) then
                set jps_i to length(jps_text)
            else
                set jps_start_byte to jps_byte
                set jps_start_line to jps_line
                set jps_start_column to jps_column
                set jps_scan to jq_scan_value(jps_text, jps_i, 1)
                if jps_scan.ok is yes then
                    set jps_piece to text.slice(jps_text, jps_i, jps_scan.next - jps_i)
                    set jps_parsed to jq_parse_json_value(jps_piece, jps_start_byte)
                    set jps_cursor to jq_advance_pos(jps_text, jps_pos, jps_scan.next, jps_byte, jps_line, jps_column)
                    set jps_pos to jps_cursor.index
                    set jps_byte to jps_cursor.byte
                    set jps_line to jps_cursor.line
                    set jps_column to jps_cursor.column
                    if jps_parsed.ok is yes then
                        set jps_records to push(jps_records, {ok: yes, value: jps_parsed.value, index: jps_index, start: jps_start_byte, finish: jps_byte, line: jps_start_line, column: jps_start_column, message: ""})
                        set jps_values to push(jps_values, jps_parsed.value)
                        set jps_index to jps_index + 1
                        set jps_i to jps_scan.next
                    else
                        set jps_records to push(jps_records, {ok: no, value: nothing, index: jps_index, start: jps_start_byte, finish: jps_start_byte, line: jps_start_line, column: jps_start_column, message: jps_parsed.message})
                        set jps_errors to push(jps_errors, {message: jps_parsed.message, offset: jps_parsed.offset, line: jps_start_line, column: jps_start_column})
                        set jps_index to jps_index + 1
                        set jps_i to jq_next_line_index(jps_text, jps_scan.next)
                        set jps_cursor to jq_advance_pos(jps_text, jps_pos, jps_i, jps_byte, jps_line, jps_column)
                        set jps_pos to jps_cursor.index
                        set jps_byte to jps_cursor.byte
                        set jps_line to jps_cursor.line
                        set jps_column to jps_cursor.column
                    end
                else
                    set jps_cursor to jq_advance_pos(jps_text, jps_pos, jps_scan.next, jps_byte, jps_line, jps_column)
                    set jps_pos to jps_cursor.index
                    set jps_byte to jps_cursor.byte
                    set jps_line to jps_cursor.line
                    set jps_column to jps_cursor.column
                    set jps_problem_text to jps_scan.message + " at byte " + to_text(jps_byte) + " (line " + to_text(jps_line) + ", column " + to_text(jps_column) + ")"
                    set jps_records to push(jps_records, {ok: no, value: nothing, index: jps_index, start: jps_start_byte, finish: jps_start_byte, line: jps_start_line, column: jps_start_column, message: jps_problem_text})
                    set jps_errors to push(jps_errors, {message: jps_problem_text, offset: jps_byte, line: jps_line, column: jps_column})
                    set jps_index to jps_index + 1
                    set jps_i to jq_next_line_index(jps_text, jps_scan.next)
                    set jps_cursor to jq_advance_pos(jps_text, jps_pos, jps_i, jps_byte, jps_line, jps_column)
                    set jps_pos to jps_cursor.index
                    set jps_byte to jps_cursor.byte
                    set jps_line to jps_cursor.line
                    set jps_column to jps_cursor.column
                end
            end
        end
        give back {ok: length(jps_errors) is 0, values: jps_values, records: jps_records, errors: jps_errors}
    end
    to jq_parse_ndjson(jpn_text)
        if not is_text(jpn_text) then
            give back {ok: no, values: [], records: [], errors: [{message: "JSON input must be text", offset: 0, line: 1, column: 1}]}
        end
        if length(jpn_text) > MAX_VALUE_CHARS then
            give back {ok: no, values: [], records: [], errors: [{message: "input is larger than " + to_text(MAX_VALUE_CHARS) + " characters", offset: 0, line: 1, column: 1}]}
        end
        set jpn_lines to text.split(jpn_text, "\n")
        set jpn_records to []
        set jpn_values to []
        set jpn_errors to []
        set jpn_byte_start to 0
        set jpn_line_no to 1
        for each jpn_line in jpn_lines
            set jpn_clean to text.trim(jpn_line)
            if jpn_clean is not "" then
                set jpn_at to text.index_of(jpn_line, jpn_clean)
                if jpn_at is nothing then
                    set jpn_at to 0
                end
                set jpn_parsed to jq_parse_json_value(jpn_clean, jpn_byte_start + jq_utf8_byte_length(text.slice(jpn_line, 0, jpn_at)))
                if jpn_parsed.ok is yes then
                    set jpn_records to push(jpn_records, {ok: yes, value: jpn_parsed.value, index: length(jpn_records), start: jpn_parsed.offset, finish: jpn_parsed.offset + jq_utf8_byte_length(jpn_clean), line: jpn_line_no, column: 1, message: ""})
                    set jpn_values to push(jpn_values, jpn_parsed.value)
                else
                    set jpn_records to push(jpn_records, {ok: no, value: nothing, index: length(jpn_records), start: jpn_parsed.offset, finish: jpn_parsed.offset, line: jpn_line_no, column: 1, message: jpn_parsed.message})
                    set jpn_errors to push(jpn_errors, {message: jpn_parsed.message, offset: jpn_parsed.offset, line: jpn_line_no, column: 1})
                end
            end
            set jpn_byte_start to jpn_byte_start + jq_utf8_byte_length(jpn_line) + 1
            set jpn_line_no to jpn_line_no + 1
        end
        give back {ok: length(jpn_errors) is 0, values: jpn_values, records: jpn_records, errors: jpn_errors}
    end
    export all
end
