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
import path

module Jq
    constant MAX_JSON_DEPTH to 128
    constant MAX_OBJECT_KEYS to 1024
    constant MAX_VALUE_CHARS to 16777216
    constant MAX_INPUT_BYTES to 16777216
    constant MAX_NUMBER_TEXT to 512
    constant MAX_STREAM_RECORDS to 100000
    constant MAX_STREAM_VALUES to 100000
    constant MAX_ARRAY_ITEMS to 100000
    constant MAX_REPEAT_CHARS to 16777216
    constant MAX_REPEAT_BYTES to 16777216
    constant HEX_DIGITS to "0123456789abcdefABCDEF"

    // ---- Small generic helpers -------------------------------------------
    to jq_strip_bom(jsb_text)
        if not is_text(jsb_text) then
            give back jsb_text
        end
        if text.starts_with(jsb_text, bytes.text([239, 187, 191])) then
            give back text.slice(jsb_text, 1, length(jsb_text) - 1)
        end
        give back jsb_text
    end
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
        import jq_core
        if not is_text(jqr_v) or not is_number(jqr_n) then
            give back ""
        end
        if jqr_n <= 0 or math.floor(jqr_n) is not jqr_n then
            give back ""
        end
        if jqr_v is "" then
            give back ""
        end
        if jqr_n > MAX_REPEAT_CHARS or length(jqr_v) * jqr_n > MAX_REPEAT_CHARS then
            give back ""
        end
        set jqr_bytes to jq_core.jq_text_bytes(jqr_v)
        if jqr_bytes < 0 then
            give back ""
        end
        if jqr_bytes * jqr_n > MAX_REPEAT_BYTES then
            give back ""
        end
        set jqr_out to []
        set jqr_i to 0
        while jqr_i < jqr_n
            set jqr_out to push(jqr_out, jqr_v)
            set jqr_i to jqr_i + 1
        end
        give back text.join(jqr_out, "")
    end
    to jq_text_bytes(jtb_text)
        import jq_core
        if not is_text(jtb_text) then
            give back -1
        end
        set jtb_total to 0
        set jtb_len to length(jtb_text)
        set jtb_pos to 0
        while jtb_pos < jtb_len
            set jtb_take to jtb_len - jtb_pos
            if jtb_take > 16384 then
                set jtb_take to 16384
            end
            set jtb_chunk to text.slice(jtb_text, jtb_pos, jtb_take)
            try
                set jtb_raw to bytes.from_text(jtb_chunk)
                if not is_list(jtb_raw) then
                    give back -1
                end
                set jtb_total to jtb_total + length(jtb_raw)
            catch error
                give back -1
            end
            set jtb_pos to jtb_pos + jtb_take
        end
        give back jtb_total
    end
    to jq_utf8_error(jue_text, jue_label)
        import jq_core
        if not is_text(jue_text) then
            give back jue_label + " must be text"
        end
        set jue_len to length(jue_text)
        set jue_pos to 0
        while jue_pos < jue_len
            set jue_take to jue_len - jue_pos
            if jue_take > 16384 then
                set jue_take to 16384
            end
            set jue_chunk to text.slice(jue_text, jue_pos, jue_take)
            try
                set jue_raw to bytes.from_text(jue_chunk)
                if not is_list(jue_raw) then
                    give back jue_label + " is not valid UTF-8"
                end
            catch error
                give back jue_label + " is not valid UTF-8"
            end
            set jue_pos to jue_pos + jue_take
        end
        give back ""
    end
    to jq_byte_limit_error(jble_text, jble_max, jble_label)
        import jq_core
        set jble_bytes to jq_core.jq_text_bytes(jble_text)
        if jble_bytes < 0 then
            give back jble_label + " is not valid UTF-8"
        end
        if jble_bytes > jble_max then
            give back jble_label + " is larger than " + to_text(jble_max) + " bytes"
        end
        give back ""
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
        if not is_text(jqcp_ch) then
            give back 0
        end
        set jqcp_raw to []
        try
            set jqcp_raw to bytes.from_text(jqcp_ch)
        catch error
            give back 0
        end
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
        // UTF-8 byte order matches Unicode scalar-value order, so compare the
        // encoded bytes once instead of slicing and decoding each character.
        set jqtc_lb to []
        set jqtc_rb to []
        try
            set jqtc_lb to bytes.from_text(jqtc_l)
            set jqtc_rb to bytes.from_text(jqtc_r)
        catch error
            give back 0
        end
        if not is_list(jqtc_lb) or not is_list(jqtc_rb) then
            give back 0
        end
        set jqtc_li to 0
        set jqtc_ri to 0
        while jqtc_li < length(jqtc_lb) and jqtc_ri < length(jqtc_rb)
            if jqtc_lb[jqtc_li] < jqtc_rb[jqtc_ri] then
                give back -1
            end
            if jqtc_lb[jqtc_li] > jqtc_rb[jqtc_ri] then
                give back 1
            end
            set jqtc_li to jqtc_li + 1
            set jqtc_ri to jqtc_ri + 1
        end
        if length(jqtc_lb) < length(jqtc_rb) then
            give back -1
        end
        if length(jqtc_lb) > length(jqtc_rb) then
            give back 1
        end
        give back 0
    end
    to jq_utf8_byte_length(jqul_v)
        import jq_core
        if not is_text(jqul_v) then
            give back 0
        end
        give back jq_core.jq_text_bytes(jqul_v)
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
        set jqbo_len to jq_utf8_byte_length(text.slice(jqbo_v, 0, jqbo_i))
        if jqbo_len < 0 then
            give back 0
        end
        give back jqbo_len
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
            set jqap_clen to 0
            try
                set jqap_clen to length(bytes.from_text(jqap_ch))
            catch error
                set jqap_clen to 0
            end
            set jqap_b to jqap_b + jqap_clen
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
        if jqpb_total > MAX_INPUT_BYTES then
            give back {ok: no, text: "", message: "byte input is larger than " + to_text(MAX_INPUT_BYTES) + " bytes", offset: 0}
        end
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
            give back {ok: no, text: "", message: "invalid UTF-8: " + jq_clean_problem(jqpb_problem.message), offset: 0}
        end
        give back {ok: yes, text: jqpb_decoded, message: "", offset: 0}
    end

    // ---- JSON scanner ----------------------------------------------------
    //
    // The hot path scans the UTF-8 bytes once and indexes a list of integers.
    // The previous text scanner re-sliced and re-decoded every character, which
    // made large strings and arrays quadratic in practice. Byte-indexed scans
    // stay linear and also let callers recover both byte and character offsets.
    to jq_clean_problem(jqcp_message)
        if not is_text(jqcp_message) then
            give back ""
        end
        set jqcp_text to jqcp_message
        set jqcp_cut to text.index_of(jqcp_text, "\n")
        if jqcp_cut is not nothing then
            set jqcp_text to text.slice(jqcp_text, 0, jqcp_cut)
        end
        if text.starts_with(jqcp_text, "RuntimeError: ") then
            set jqcp_text to text.slice(jqcp_text, 14, length(jqcp_text) - 14)
        else if text.starts_with(jqcp_text, "Error: ") then
            set jqcp_text to text.slice(jqcp_text, 7, length(jqcp_text) - 7)
        end
        if text.contains(jqcp_text, "infinity is not a finite number") or text.contains(jqcp_text, "not a finite number") then
            give back "number is out of range"
        end
        give back jqcp_text
    end
    to jq_decimal_canon(dc_token)
        import jq_core
        if not is_text(dc_token) or dc_token is "" then
            give back nothing
        end
        set dc_n to length(dc_token)
        set dc_i to 0
        set dc_neg to no
        set dc_first to text.slice(dc_token, 0, 1)
        if dc_first is "-" then
            set dc_neg to yes
            set dc_i to 1
        else if dc_first is "+" then
            set dc_i to 1
        end
        set dc_digits to ""
        set dc_frac to 0
        set dc_dot to no
        set dc_any_digit to no
        set dc_exp_at to -1
        while dc_i < dc_n
            set dc_ch to text.slice(dc_token, dc_i, 1)
            if dc_ch is "e" or dc_ch is "E" then
                set dc_exp_at to dc_i + 1
                break
            else if dc_ch is "." then
                if dc_dot is yes then
                    give back nothing
                end
                set dc_dot to yes
            else if text.index_of("0123456789", dc_ch) is not nothing then
                set dc_digits to dc_digits + dc_ch
                set dc_any_digit to yes
                if dc_dot is yes then
                    set dc_frac to dc_frac + 1
                end
            else
                give back nothing
            end
            set dc_i to dc_i + 1
        end
        if dc_any_digit is no then
            give back nothing
        end
        set dc_exp to 0
        if dc_exp_at >= 0 then
            if dc_exp_at >= dc_n then
                give back nothing
            end
            set dc_ei to dc_exp_at
            set dc_es to 1
            set dc_esign to text.slice(dc_token, dc_ei, 1)
            if dc_esign is "-" then
                set dc_es to -1
                set dc_ei to dc_ei + 1
            else if dc_esign is "+" then
                set dc_ei to dc_ei + 1
            end
            if dc_ei >= dc_n then
                give back nothing
            end
            while dc_ei < dc_n
                set dc_ec to text.slice(dc_token, dc_ei, 1)
                if text.index_of("0123456789", dc_ec) is nothing then
                    give back nothing
                end
                set dc_exp to dc_exp * 10 + to_number(dc_ec)
                if dc_exp > 100000000 then
                    give back nothing
                end
                set dc_ei to dc_ei + 1
            end
            set dc_exp to dc_exp * dc_es
        end
        set dc_lead to 0
        while dc_lead < length(dc_digits)
            if text.slice(dc_digits, dc_lead, 1) is not "0" then
                break
            end
            set dc_lead to dc_lead + 1
        end
        if dc_lead >= length(dc_digits) then
            give back {sign: "0", digits: "0", exp: 0}
        end
        set dc_digits to text.slice(dc_digits, dc_lead, length(dc_digits) - dc_lead)
        set dc_e to dc_exp - dc_frac
        while length(dc_digits) > 1
            if text.slice(dc_digits, length(dc_digits) - 1, 1) is not "0" then
                break
            end
            set dc_digits to text.slice(dc_digits, 0, length(dc_digits) - 1)
            set dc_e to dc_e + 1
        end
        set dc_sign to ""
        if dc_neg is yes then
            set dc_sign to "-"
        end
        give back {sign: dc_sign, digits: dc_digits, exp: dc_e}
    end
    to jq_decimal_same(dcs_a, dcs_b)
        if not is_record(dcs_a) or not is_record(dcs_b) then
            give back no
        end
        if dcs_a.sign is not dcs_b.sign then
            give back no
        end
        if dcs_a.digits is not dcs_b.digits then
            give back no
        end
        if dcs_a.exp is not dcs_b.exp then
            give back no
        end
        give back yes
    end
    to jq_number_is_finite(jqnf_value)
        if not is_number(jqnf_value) then
            give back no
        end
        try
            if jqnf_value is not jqnf_value then
                give back no
            end
        catch error
            give back no
        end
        set jqnf_text to ""
        try
            set jqnf_text to to_text(jqnf_value)
        catch error
            give back no
        end
        if not is_text(jqnf_text) or jqnf_text is "" then
            give back no
        end
        if length(jqnf_text) > MAX_NUMBER_TEXT then
            give back no
        end
        set jqnf_lower to text.lowercase(jqnf_text)
        if text.contains(jqnf_lower, "nan") or text.contains(jqnf_lower, "inf") then
            give back no
        end
        try
            if jqnf_value > 1.7976931348623157e308 or jqnf_value < -1.7976931348623157e308 then
                give back no
            end
        catch error
            give back no
        end
        give back yes
    end
    to jq_finite_error(jqfe_value)
        import jq_core
        // Walk with an explicit site queue so deep finite documents reach the
        // consumers' own depth checks (serializer, comparator) instead of
        // failing early in this helper with an unrelated nesting error.
        set jqfe_items to [jqfe_value]
        set jqfe_i to 0
        while jqfe_i < length(jqfe_items)
            set jqfe_cur to jqfe_items[jqfe_i]
            set jqfe_i to jqfe_i + 1
            if is_number(jqfe_cur) then
                if jq_core.jq_number_is_finite(jqfe_cur) is no then
                    give back "number is not finite"
                end
            else if is_list(jqfe_cur) then
                for each jqfe_item in jqfe_cur
                    set jqfe_items to push(jqfe_items, jqfe_item)
                end
            else if is_record(jqfe_cur) then
                for each jqfe_key in keys(jqfe_cur)
                    set jqfe_items to push(jqfe_items, collections.field(jqfe_cur, jqfe_key))
                end
            end
        end
        give back ""
    end
    to jq_finite_error_depth(jqfed_value, jqfed_depth)
        import jq_core
        give back jq_core.jq_finite_error(jqfed_value)
    end
    to jq_number_token_error(jnte_token, jnte_max)
        import jq_core
        if not is_text(jnte_token) or jnte_token is "" then
            give back "invalid number literal"
        end
        if length(jnte_token) > jnte_max then
            give back "number literal is too long"
        end
        set jnte_val to nothing
        try
            set jnte_val to to_number(jnte_token)
        catch error
            give back "number literal is out of range"
        end
        if not is_number(jnte_val) then
            give back "number literal is not finite"
        end
        if jq_core.jq_number_is_finite(jnte_val) is no then
            give back "number literal is not finite"
        end
        if jnte_val is not 0 and math.abs(jnte_val) < 2.2250738585072014e-308 then
            give back "number literal loses precision"
        end
        set jnte_text to ""
        try
            set jnte_text to to_text(jnte_val)
        catch error
            give back "number literal is out of range"
        end
        if length(jnte_text) > jnte_max then
            give back "number literal is too long"
        end
        // Exactness is decided by decimal canonical equality below, not by a
        // fixed significant-digit count. That accepts exact safe integers
        // such as 1000000000000000 and doubles whose shortest round-trip text
        // has 16 or 17 digits, while still rejecting tokens that to_number
        // silently rounds (for example 9007199254740993).
        set jnte_canon_token to jq_core.jq_decimal_canon(jnte_token)
        if jnte_canon_token is nothing then
            give back "invalid number literal"
        end
        set jnte_canon_text to jq_core.jq_decimal_canon(jnte_text)
        if jnte_canon_text is nothing then
            give back "number literal is out of range"
        end
        if jq_core.jq_decimal_same(jnte_canon_token, jnte_canon_text) is no then
            give back "number literal loses precision"
        end
        give back ""
    end
    to jq_bytes_range_text(jbrt_raw, jbrt_from, jbrt_to)
        set jbrt_out to []
        set jbrt_i to jbrt_from
        while jbrt_i < jbrt_to
            set jbrt_out to push(jbrt_out, jbrt_raw[jbrt_i])
            set jbrt_i to jbrt_i + 1
        end
        give back bytes.text(jbrt_out)
    end
    to jq_is_ws_byte(jqwb_b)
        if not is_number(jqwb_b) then
            give back no
        end
        give back jqwb_b is 32 or jqwb_b is 9 or jqwb_b is 13 or jqwb_b is 10
    end
    to jq_is_digit_byte(jqdb_b)
        if not is_number(jqdb_b) then
            give back no
        end
        give back jqdb_b >= 48 and jqdb_b <= 57
    end
    to jq_is_hex_byte(jqhb_b)
        if not is_number(jqhb_b) then
            give back no
        end
        if jqhb_b >= 48 and jqhb_b <= 57 then
            give back yes
        end
        if jqhb_b >= 65 and jqhb_b <= 70 then
            give back yes
        end
        if jqhb_b >= 97 and jqhb_b <= 102 then
            give back yes
        end
        give back no
    end
    to jq_is_utf8_continuation(jqiuc_b)
        give back is_number(jqiuc_b) and jqiuc_b >= 128 and jqiuc_b < 192
    end
    to jq_byte_is_ws(jqbw_raw, jqbw_index)
        if jqbw_index < 0 or jqbw_index >= length(jqbw_raw) then
            give back no
        end
        give back jq_is_ws_byte(jqbw_raw[jqbw_index])
    end
    to jq_byte_is_digit(jqbd_raw, jqbd_index)
        if jqbd_index < 0 or jqbd_index >= length(jqbd_raw) then
            give back no
        end
        give back jq_is_digit_byte(jqbd_raw[jqbd_index])
    end
    to jq_byte_is_hex(jqbh_raw, jqbh_index)
        if jqbh_index < 0 or jqbh_index >= length(jqbh_raw) then
            give back no
        end
        give back jq_is_hex_byte(jqbh_raw[jqbh_index])
    end
    to jq_byte_equals(jqbe_raw, jqbe_index, jqbe_value)
        if jqbe_index < 0 or jqbe_index >= length(jqbe_raw) then
            give back no
        end
        give back jqbe_raw[jqbe_index] is jqbe_value
    end
    to jq_advance_bytes(jqab_raw, jqab_from, jqab_to, jqab_line, jqab_column)
        set jqab_i to jqab_from
        set jqab_l to jqab_line
        set jqab_c to jqab_column
        if jqab_to > length(jqab_raw) then
            set jqab_to to length(jqab_raw)
        end
        while jqab_i < jqab_to
            set jqab_b to jqab_raw[jqab_i]
            if jqab_b is 10 then
                set jqab_l to jqab_l + 1
                set jqab_c to 1
            else if jq_is_utf8_continuation(jqab_b) is no then
                set jqab_c to jqab_c + 1
            end
            set jqab_i to jqab_i + 1
        end
        give back {byte: jqab_i, line: jqab_l, column: jqab_c}
    end
    to jq_next_line_byte(jqnlb_raw, jqnlb_index)
        set jqnlb_i to jqnlb_index
        while jqnlb_i < length(jqnlb_raw)
            if jqnlb_raw[jqnlb_i] is 10 then
                give back jqnlb_i + 1
            end
            set jqnlb_i to jqnlb_i + 1
        end
        give back length(jqnlb_raw)
    end
    to jq_advance_char_bytes(jqacb_raw, jqacb_char, jqacb_from, jqacb_to)
        set jqacb_i to jqacb_from
        set jqacb_c to jqacb_char
        if jqacb_to > length(jqacb_raw) then
            set jqacb_to to length(jqacb_raw)
        end
        while jqacb_i < jqacb_to
            if jq_is_utf8_continuation(jqacb_raw[jqacb_i]) is no then
                set jqacb_c to jqacb_c + 1
            end
            set jqacb_i to jqacb_i + 1
        end
        give back jqacb_c
    end
    to jq_error_at_bytes(jqeab_text, jqeab_byte, jqeab_char, jqeab_msg)
        set jqeab_lc to jq_line_column(jqeab_text, jqeab_char)
        give back {ok: no, message: jqeab_msg + " at byte " + to_text(jqeab_byte) + " (line " + to_text(jqeab_lc.line) + ", column " + to_text(jqeab_lc.column) + ")", offset: jqeab_byte, line: jqeab_lc.line, column: jqeab_lc.column}
    end
    to jq_scan_hex4_bytes(jshb_raw, jshb_index)
        set jshb_i to jshb_index
        set jshb_n to 0
        while jshb_n < 4
            if jq_byte_is_hex(jshb_raw, jshb_i) is no then
                give back {ok: no, next: jshb_i, message: "incomplete unicode escape"}
            end
            set jshb_i to jshb_i + 1
            set jshb_n to jshb_n + 1
        end
        give back {ok: yes, next: jshb_i, message: ""}
    end
    to jq_scan_string_bytes(jssb_text, jssb_raw, jssb_index, jssb_char)
        set jssb_n to length(jssb_raw)
        set jssb_i to jssb_index + 1
        set jssb_ci to jssb_char + 1
        while jssb_i < jssb_n
            set jssb_b to jssb_raw[jssb_i]
            if jssb_b is 34 then
                give back {ok: yes, next: jssb_i + 1, char_next: jssb_ci + 1, message: ""}
            end
            if jssb_b is 92 then
                if jssb_i + 1 >= jssb_n then
                    give back {ok: no, next: jssb_i, char_next: jssb_ci, message: "unterminated string escape"}
                end
                set jssb_esc to jssb_raw[jssb_i + 1]
                if jssb_esc is 34 or jssb_esc is 92 or jssb_esc is 47 or jssb_esc is 98 or jssb_esc is 102 or jssb_esc is 110 or jssb_esc is 114 or jssb_esc is 116 then
                    set jssb_i to jssb_i + 2
                    set jssb_ci to jssb_ci + 2
                else if jssb_esc is 117 then
                    set jssb_hex to jq_scan_hex4_bytes(jssb_raw, jssb_i + 2)
                    if jssb_hex.ok is no then
                        give back {ok: no, next: jssb_hex.next, char_next: jssb_ci + (jssb_hex.next - jssb_i), message: jssb_hex.message}
                    end
                    set jssb_ci to jssb_ci + (jssb_hex.next - jssb_i)
                    set jssb_i to jssb_hex.next
                else
                    give back {ok: no, next: jssb_i + 1, char_next: jssb_ci + 1, message: "invalid string escape"}
                end
            else
                if jssb_b < 32 then
                    give back {ok: no, next: jssb_i, char_next: jssb_ci, message: "control character in string is not allowed"}
                end
                if jq_is_utf8_continuation(jssb_b) is no then
                    set jssb_ci to jssb_ci + 1
                end
                set jssb_i to jssb_i + 1
            end
        end
        give back {ok: no, next: jssb_i, char_next: jssb_ci, message: "unterminated string"}
    end
    to jq_scan_number_bytes(jsnb_raw, jsnb_index, jsnb_char)
        set jsnb_n to length(jsnb_raw)
        set jsnb_i to jsnb_index
        if jq_byte_equals(jsnb_raw, jsnb_i, 45) is yes then
            set jsnb_i to jsnb_i + 1
        end
        if jsnb_i >= jsnb_n then
            give back {ok: no, next: jsnb_i, char_next: jsnb_char + (jsnb_i - jsnb_index), message: "invalid number"}
        end
        set jsnb_ch to jsnb_raw[jsnb_i]
        if jsnb_ch is 48 then
            set jsnb_i to jsnb_i + 1
        else if jq_is_digit_byte(jsnb_ch) is yes then
            while jq_byte_is_digit(jsnb_raw, jsnb_i) is yes
                set jsnb_i to jsnb_i + 1
            end
        else
            give back {ok: no, next: jsnb_i, char_next: jsnb_char + (jsnb_i - jsnb_index), message: "invalid number"}
        end
        if jq_byte_equals(jsnb_raw, jsnb_i, 46) is yes then
            set jsnb_i to jsnb_i + 1
            if jq_byte_is_digit(jsnb_raw, jsnb_i) is no then
                give back {ok: no, next: jsnb_i, char_next: jsnb_char + (jsnb_i - jsnb_index), message: "invalid number fraction"}
            end
            while jq_byte_is_digit(jsnb_raw, jsnb_i) is yes
                set jsnb_i to jsnb_i + 1
            end
        end
        if jq_byte_equals(jsnb_raw, jsnb_i, 101) is yes or jq_byte_equals(jsnb_raw, jsnb_i, 69) is yes then
            set jsnb_i to jsnb_i + 1
            if jq_byte_equals(jsnb_raw, jsnb_i, 43) is yes or jq_byte_equals(jsnb_raw, jsnb_i, 45) is yes then
                set jsnb_i to jsnb_i + 1
            end
            if jq_byte_is_digit(jsnb_raw, jsnb_i) is no then
                give back {ok: no, next: jsnb_i, char_next: jsnb_char + (jsnb_i - jsnb_index), message: "invalid number exponent"}
            end
            while jq_byte_is_digit(jsnb_raw, jsnb_i) is yes
                set jsnb_i to jsnb_i + 1
            end
        end
        if jsnb_i - jsnb_index > MAX_NUMBER_TEXT then
            give back {ok: no, next: jsnb_i, char_next: jsnb_char + (jsnb_i - jsnb_index), message: "number literal is too long"}
        end
        set jsnb_slice to jq_bytes_range_text(jsnb_raw, jsnb_index, jsnb_i)
        set jsnb_err to jq_number_token_error(jsnb_slice, MAX_NUMBER_TEXT)
        if jsnb_err is not "" then
            give back {ok: no, next: jsnb_i, char_next: jsnb_char + (jsnb_i - jsnb_index), message: jsnb_err}
        end
        give back {ok: yes, next: jsnb_i, char_next: jsnb_char + (jsnb_i - jsnb_index), message: ""}
    end
    to jq_scan_literal_bytes(jslb_raw, jslb_index, jslb_char, jslb_literal, jslb_kind)
        set jslb_bytes to bytes.from_text(jslb_literal)
        if jslb_index + length(jslb_bytes) > length(jslb_raw) then
            give back {ok: no, next: jslb_index, char_next: jslb_char, message: "invalid literal"}
        end
        set jslb_k to 0
        while jslb_k < length(jslb_bytes)
            if jslb_raw[jslb_index + jslb_k] is not jslb_bytes[jslb_k] then
                give back {ok: no, next: jslb_index, char_next: jslb_char, message: "invalid literal"}
            end
            set jslb_k to jslb_k + 1
        end
        give back {ok: yes, next: jslb_index + length(jslb_bytes), char_next: jslb_char + length(jslb_bytes), kind: jslb_kind, message: ""}
    end
    to jq_scan_value_bytes(jsvb_text, jsvb_raw, jsvb_index, jsvb_char, jsvb_depth)
        import jq_core
        if jsvb_depth > MAX_JSON_DEPTH then
            give back {ok: no, next: jsvb_index, char_next: jsvb_char, message: "JSON nesting exceeds the maximum depth of " + to_text(MAX_JSON_DEPTH)}
        end
        set jsvb_n to length(jsvb_raw)
        set jsvb_i to jsvb_index
        set jsvb_ci to jsvb_char
        while jq_byte_is_ws(jsvb_raw, jsvb_i) is yes
            set jsvb_i to jsvb_i + 1
            set jsvb_ci to jsvb_ci + 1
        end
        if jsvb_i >= jsvb_n then
            give back {ok: no, next: jsvb_i, char_next: jsvb_ci, message: "unexpected end of input"}
        end
        set jsvb_b to jsvb_raw[jsvb_i]
        if jsvb_b is 34 then
            set jsvb_scanned to jq_scan_string_bytes(jsvb_text, jsvb_raw, jsvb_i, jsvb_ci)
            if jsvb_scanned.ok is no then
                give back {ok: no, next: jsvb_scanned.next, char_next: jsvb_scanned.char_next, message: jsvb_scanned.message}
            end
            give back {ok: yes, next: jsvb_scanned.next, char_next: jsvb_scanned.char_next, kind: "string", message: ""}
        end
        if jsvb_b is 91 then
            set jsvb_j to jsvb_i + 1
            set jsvb_cj to jsvb_ci + 1
            while jq_byte_is_ws(jsvb_raw, jsvb_j) is yes
                set jsvb_j to jsvb_j + 1
                set jsvb_cj to jsvb_cj + 1
            end
            if jq_byte_equals(jsvb_raw, jsvb_j, 93) is yes then
                give back {ok: yes, next: jsvb_j + 1, char_next: jsvb_cj + 1, kind: "array", message: ""}
            end
            set jsvb_items to 0
            while yes
                if jsvb_items >= MAX_ARRAY_ITEMS then
                    give back {ok: no, next: jsvb_j, char_next: jsvb_cj, message: "JSON array exceeds " + to_text(MAX_ARRAY_ITEMS) + " items"}
                end
                set jsvb_child to jq_core.jq_scan_value_bytes(jsvb_text, jsvb_raw, jsvb_j, jsvb_cj, jsvb_depth + 1)
                if jsvb_child.ok is no then
                    give back {ok: no, next: jsvb_child.next, char_next: jsvb_child.char_next, message: jsvb_child.message}
                end
                set jsvb_items to jsvb_items + 1
                set jsvb_j to jsvb_child.next
                set jsvb_cj to jsvb_child.char_next
                while jq_byte_is_ws(jsvb_raw, jsvb_j) is yes
                    set jsvb_j to jsvb_j + 1
                    set jsvb_cj to jsvb_cj + 1
                end
                if jsvb_j >= jsvb_n then
                    give back {ok: no, next: jsvb_j, char_next: jsvb_cj, message: "unterminated array"}
                end
                if jsvb_raw[jsvb_j] is 93 then
                    give back {ok: yes, next: jsvb_j + 1, char_next: jsvb_cj + 1, kind: "array", message: ""}
                end
                if jsvb_raw[jsvb_j] is not 44 then
                    give back {ok: no, next: jsvb_j, char_next: jsvb_cj, message: "expected ',' or ']' in array"}
                end
                set jsvb_j to jsvb_j + 1
                set jsvb_cj to jsvb_cj + 1
                while jq_byte_is_ws(jsvb_raw, jsvb_j) is yes
                    set jsvb_j to jsvb_j + 1
                    set jsvb_cj to jsvb_cj + 1
                end
                if jq_byte_equals(jsvb_raw, jsvb_j, 93) is yes then
                    give back {ok: no, next: jsvb_j, char_next: jsvb_cj, message: "trailing comma in array"}
                end
            end
        end
        if jsvb_b is 123 then
            set jsvb_j to jsvb_i + 1
            set jsvb_cj to jsvb_ci + 1
            while jq_byte_is_ws(jsvb_raw, jsvb_j) is yes
                set jsvb_j to jsvb_j + 1
                set jsvb_cj to jsvb_cj + 1
            end
            if jq_byte_equals(jsvb_raw, jsvb_j, 125) is yes then
                give back {ok: yes, next: jsvb_j + 1, char_next: jsvb_cj + 1, kind: "object", message: ""}
            end
            set jsvb_keys to 0
            set jsvb_seen_keys to collections.defaultdict(no)
            while yes
                if jsvb_keys >= MAX_OBJECT_KEYS then
                    give back {ok: no, next: jsvb_j, char_next: jsvb_cj, message: "JSON object exceeds " + to_text(MAX_OBJECT_KEYS) + " keys"}
                end
                if jsvb_j >= jsvb_n then
                    give back {ok: no, next: jsvb_j, char_next: jsvb_cj, message: "unterminated object"}
                end
                if jsvb_raw[jsvb_j] is not 34 then
                    give back {ok: no, next: jsvb_j, char_next: jsvb_cj, message: "object key must be a string"}
                end
                set jsvb_key to jq_scan_string_bytes(jsvb_text, jsvb_raw, jsvb_j, jsvb_cj)
                if jsvb_key.ok is no then
                    give back {ok: no, next: jsvb_key.next, char_next: jsvb_key.char_next, message: jsvb_key.message}
                end
                set jsvb_key_raw to text.slice(jsvb_text, jsvb_cj, jsvb_key.char_next - jsvb_cj)
                set jsvb_key_value to jsvb_key_raw
                try
                    set jsvb_key_value to json.parse(jsvb_key_raw)
                catch error
                    set jsvb_key_value to jsvb_key_raw
                end
                set jsvb_seen_entry to collections.get(jsvb_seen_keys, jsvb_key_value)
                if jsvb_seen_entry is not nothing and jsvb_seen_entry.value is yes then
                    give back {ok: no, next: jsvb_j, char_next: jsvb_cj, message: "duplicate object key '" + to_text(jsvb_key_value) + "'"}
                end
                set jsvb_seen_keys to collections.put(jsvb_seen_keys, jsvb_key_value, yes)
                set jsvb_keys to jsvb_keys + 1
                set jsvb_j to jsvb_key.next
                set jsvb_cj to jsvb_key.char_next
                while jq_byte_is_ws(jsvb_raw, jsvb_j) is yes
                    set jsvb_j to jsvb_j + 1
                    set jsvb_cj to jsvb_cj + 1
                end
                if jsvb_j >= jsvb_n or jsvb_raw[jsvb_j] is not 58 then
                    give back {ok: no, next: jsvb_j, char_next: jsvb_cj, message: "expected ':' after object key"}
                end
                set jsvb_j to jsvb_j + 1
                set jsvb_cj to jsvb_cj + 1
                set jsvb_child to jq_core.jq_scan_value_bytes(jsvb_text, jsvb_raw, jsvb_j, jsvb_cj, jsvb_depth + 1)
                if jsvb_child.ok is no then
                    give back {ok: no, next: jsvb_child.next, char_next: jsvb_child.char_next, message: jsvb_child.message}
                end
                set jsvb_j to jsvb_child.next
                set jsvb_cj to jsvb_child.char_next
                while jq_byte_is_ws(jsvb_raw, jsvb_j) is yes
                    set jsvb_j to jsvb_j + 1
                    set jsvb_cj to jsvb_cj + 1
                end
                if jsvb_j >= jsvb_n then
                    give back {ok: no, next: jsvb_j, char_next: jsvb_cj, message: "unterminated object"}
                end
                if jsvb_raw[jsvb_j] is 125 then
                    give back {ok: yes, next: jsvb_j + 1, char_next: jsvb_cj + 1, kind: "object", message: ""}
                end
                if jsvb_raw[jsvb_j] is not 44 then
                    give back {ok: no, next: jsvb_j, char_next: jsvb_cj, message: "expected ',' or '}' in object"}
                end
                set jsvb_j to jsvb_j + 1
                set jsvb_cj to jsvb_cj + 1
                while jq_byte_is_ws(jsvb_raw, jsvb_j) is yes
                    set jsvb_j to jsvb_j + 1
                    set jsvb_cj to jsvb_cj + 1
                end
                if jq_byte_equals(jsvb_raw, jsvb_j, 125) is yes then
                    give back {ok: no, next: jsvb_j, char_next: jsvb_cj, message: "trailing comma in object"}
                end
            end
        end
        if jsvb_b is 116 then
            give back jq_scan_literal_bytes(jsvb_raw, jsvb_i, jsvb_ci, "true", "boolean")
        end
        if jsvb_b is 102 then
            give back jq_scan_literal_bytes(jsvb_raw, jsvb_i, jsvb_ci, "false", "boolean")
        end
        if jsvb_b is 110 then
            give back jq_scan_literal_bytes(jsvb_raw, jsvb_i, jsvb_ci, "null", "null")
        end
        if jsvb_b is 45 or jq_is_digit_byte(jsvb_b) is yes then
            set jsvb_scanned to jq_scan_number_bytes(jsvb_raw, jsvb_i, jsvb_ci)
            if jsvb_scanned.ok is no then
                give back {ok: no, next: jsvb_scanned.next, char_next: jsvb_scanned.char_next, message: jsvb_scanned.message}
            end
            give back {ok: yes, next: jsvb_scanned.next, char_next: jsvb_scanned.char_next, kind: "number", message: ""}
        end
        set jsvb_shown to text.slice(jsvb_text, jsvb_ci, 1)
        if jsvb_shown is "" then
            set jsvb_shown to "?"
        end
        give back {ok: no, next: jsvb_i, char_next: jsvb_ci, message: "unexpected character '" + jsvb_shown + "'"}
    end
    to jq_scan_string(jss_text, jss_index)
        import jq_core
        if not is_text(jss_text) then
            give back {ok: no, next: jss_index, message: "string input must be text"}
        end
        set jss_utf8 to jq_core.jq_utf8_error(jss_text, "string input")
        if jss_utf8 is not "" then
            give back {ok: no, next: jss_index, message: jss_utf8}
        end
        set jss_raw to []
        try
            set jss_raw to bytes.from_text(jss_text)
        catch error
            give back {ok: no, next: jss_index, message: "string input is not valid UTF-8"}
        end
        set jss_byte to jq_byte_offset(jss_text, jss_index)
        set jss_scan to jq_scan_string_bytes(jss_text, jss_raw, jss_byte, jss_index)
        give back {ok: jss_scan.ok, next: jss_scan.char_next, message: jss_scan.message}
    end
    to jq_scan_number(jsn_text, jsn_index)
        import jq_core
        if not is_text(jsn_text) then
            give back {ok: no, next: jsn_index, message: "number input must be text"}
        end
        set jsn_utf8 to jq_core.jq_utf8_error(jsn_text, "number input")
        if jsn_utf8 is not "" then
            give back {ok: no, next: jsn_index, message: jsn_utf8}
        end
        set jsn_raw to []
        try
            set jsn_raw to bytes.from_text(jsn_text)
        catch error
            give back {ok: no, next: jsn_index, message: "number input is not valid UTF-8"}
        end
        set jsn_byte to jq_byte_offset(jsn_text, jsn_index)
        set jsn_scan to jq_scan_number_bytes(jsn_raw, jsn_byte, jsn_index)
        give back {ok: jsn_scan.ok, next: jsn_scan.char_next, message: jsn_scan.message}
    end
    to jq_scan_value(jsv_text, jsv_index, jsv_depth)
        import jq_core
        if not is_text(jsv_text) then
            give back {ok: no, next: jsv_index, message: "JSON input must be text"}
        end
        set jsv_utf8 to jq_core.jq_utf8_error(jsv_text, "JSON input")
        if jsv_utf8 is not "" then
            give back {ok: no, next: jsv_index, message: jsv_utf8}
        end
        set jsv_raw to []
        try
            set jsv_raw to bytes.from_text(jsv_text)
        catch error
            give back {ok: no, next: jsv_index, message: "JSON input is not valid UTF-8"}
        end
        set jsv_byte to jq_byte_offset(jsv_text, jsv_index)
        set jsv_scan to jq_scan_value_bytes(jsv_text, jsv_raw, jsv_byte, jsv_index, jsv_depth)
        if jsv_scan.ok is yes then
            give back {ok: yes, next: jsv_scan.char_next, kind: jsv_scan.kind, message: ""}
        end
        give back {ok: no, next: jsv_scan.char_next, message: jsv_scan.message}
    end
    to jq_parse_json_trusted(jpt_text, jpt_base)
        import jq_core
        if not is_text(jpt_text) then
            give back {ok: no, value: nothing, message: "JSON input must be text", offset: jpt_base, next: 0}
        end
        set jpt_utf8 to jq_core.jq_utf8_error(jpt_text, "JSON input")
        if jpt_utf8 is not "" then
            give back {ok: no, value: nothing, message: jpt_utf8, offset: jpt_base, next: 0}
        end
        if length(jpt_text) > MAX_VALUE_CHARS then
            give back {ok: no, value: nothing, message: "JSON value is larger than " + to_text(MAX_VALUE_CHARS) + " characters", offset: jpt_base, next: 0}
        end
        set jpt_byte_error to jq_core.jq_byte_limit_error(jpt_text, MAX_INPUT_BYTES, "JSON value")
        if jpt_byte_error is not "" then
            give back {ok: no, value: nothing, message: jpt_byte_error, offset: jpt_base, next: 0}
        end
        set jpt_parsed to nothing
        try
            set jpt_parsed to json.parse(jpt_text)
        catch error of Error jpt_problem
            give back {ok: no, value: nothing, message: "invalid JSON: " + jq_clean_problem(jpt_problem.message), offset: jpt_base, next: 0}
        end
        set jpt_finite to jq_core.jq_finite_error(jpt_parsed)
        if jpt_finite is not "" then
            give back {ok: no, value: nothing, message: jpt_finite, offset: jpt_base, next: 0}
        end
        give back {ok: yes, value: jpt_parsed, message: "", offset: jpt_base, next: length(jpt_text)}
    end
    to jq_parse_json_value(jpv_text, jpv_base)
        import jq_core
        if not is_text(jpv_text) then
            give back {ok: no, value: nothing, message: "JSON input must be text", offset: jpv_base, next: 0}
        end
        set jpv_text to jq_core.jq_strip_bom(jpv_text)
        if length(jpv_text) > MAX_VALUE_CHARS then
            give back {ok: no, value: nothing, message: "JSON value is larger than " + to_text(MAX_VALUE_CHARS) + " characters", offset: jpv_base, next: 0}
        end
        set jpv_byte_error to jq_core.jq_byte_limit_error(jpv_text, MAX_INPUT_BYTES, "JSON value")
        if jpv_byte_error is not "" then
            give back {ok: no, value: nothing, message: jpv_byte_error, offset: jpv_base, next: 0}
        end
        set jpv_utf8 to jq_core.jq_utf8_error(jpv_text, "JSON input")
        if jpv_utf8 is not "" then
            give back {ok: no, value: nothing, message: jpv_utf8, offset: jpv_base, next: 0}
        end
        set jpv_raw to []
        try
            set jpv_raw to bytes.from_text(jpv_text)
        catch error
            give back {ok: no, value: nothing, message: "JSON input is not valid UTF-8", offset: jpv_base, next: 0}
        end
        set jpv_scan to jq_scan_value_bytes(jpv_text, jpv_raw, 0, 0, 1)
        if jpv_scan.ok is no then
            set jpv_problem to jq_error_at_bytes(jpv_text, jpv_scan.next, jpv_scan.char_next, jpv_scan.message)
            give back {ok: no, value: nothing, message: jpv_problem.message, offset: jpv_base + jpv_problem.offset, next: jpv_scan.char_next}
        end
        set jpv_i to jpv_scan.next
        set jpv_ci to jpv_scan.char_next
        while jq_byte_is_ws(jpv_raw, jpv_i) is yes
            set jpv_i to jpv_i + 1
            set jpv_ci to jpv_ci + 1
        end
        if jpv_i < length(jpv_raw) then
            set jpv_problem to jq_error_at_bytes(jpv_text, jpv_i, jpv_ci, "unexpected trailing data")
            give back {ok: no, value: nothing, message: jpv_problem.message, offset: jpv_base + jpv_problem.offset, next: jpv_ci}
        end
        set jpv_parsed to jq_parse_json_trusted(jpv_text, jpv_base)
        give back {ok: jpv_parsed.ok, value: jpv_parsed.value, message: jpv_parsed.message, offset: jpv_parsed.offset, next: jpv_scan.char_next}
    end
    to jq_parse_json(jpj_text)
        import jq_core
        if not is_text(jpj_text) then
            give back {ok: no, value: nothing, message: "JSON input must be text", offset: 0, line: 1, column: 1}
        end
        set jpj_text to jq_core.jq_strip_bom(jpj_text)
        if length(jpj_text) > MAX_VALUE_CHARS then
            give back {ok: no, value: nothing, message: "JSON value is larger than " + to_text(MAX_VALUE_CHARS) + " characters", offset: 0, line: 1, column: 1}
        end
        set jpj_byte_error to jq_core.jq_byte_limit_error(jpj_text, MAX_INPUT_BYTES, "JSON input")
        if jpj_byte_error is not "" then
            give back {ok: no, value: nothing, message: jpj_byte_error, offset: 0, line: 1, column: 1}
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
        import jq_core
        if not is_text(jps_text) then
            give back {ok: no, values: [], records: [], errors: [{message: "JSON input must be text", offset: 0, line: 1, column: 1}]}
        end
        set jps_text to jq_core.jq_strip_bom(jps_text)
        if length(jps_text) > MAX_VALUE_CHARS then
            give back {ok: no, values: [], records: [], errors: [{message: "input is larger than " + to_text(MAX_VALUE_CHARS) + " characters", offset: 0, line: 1, column: 1}]}
        end
        set jps_byte_error to jq_core.jq_byte_limit_error(jps_text, MAX_INPUT_BYTES, "input")
        if jps_byte_error is not "" then
            give back {ok: no, values: [], records: [], errors: [{message: jps_byte_error, offset: 0, line: 1, column: 1}]}
        end
        set jps_utf8 to jq_core.jq_utf8_error(jps_text, "JSON input")
        if jps_utf8 is not "" then
            give back {ok: no, values: [], records: [], errors: [{message: jps_utf8, offset: 0, line: 1, column: 1}]}
        end
        set jps_raw to []
        try
            set jps_raw to bytes.from_text(jps_text)
        catch error
            give back {ok: no, values: [], records: [], errors: [{message: "JSON input is not valid UTF-8", offset: 0, line: 1, column: 1}]}
        end
        set jps_i to 0
        set jps_byte to 0
        set jps_line to 1
        set jps_column to 1
        set jps_records to []
        set jps_values to []
        set jps_errors to []
        set jps_index to 0
        while jps_i < length(jps_text)
            if jps_index >= MAX_STREAM_RECORDS then
                set jps_errors to push(jps_errors, {message: "JSON stream exceeds " + to_text(MAX_STREAM_RECORDS) + " records", offset: jps_byte, line: jps_line, column: jps_column})
                break
            end
            set jps_skipping to yes
            while jps_skipping is yes
                if jps_byte >= length(jps_raw) then
                    set jps_skipping to no
                else if jq_is_ws_byte(jps_raw[jps_byte]) is yes then
                    if jps_raw[jps_byte] is 10 then
                        set jps_line to jps_line + 1
                        set jps_column to 1
                    else
                        set jps_column to jps_column + 1
                    end
                    set jps_byte to jps_byte + 1
                    set jps_i to jps_i + 1
                else
                    set jps_skipping to no
                end
            end
            if jps_i >= length(jps_text) then
                set jps_i to length(jps_text)
            else
                set jps_start_byte to jps_byte
                set jps_start_line to jps_line
                set jps_start_column to jps_column
                set jps_scan to jq_scan_value_bytes(jps_text, jps_raw, jps_byte, jps_i, 1)
                if jps_scan.ok is yes then
                    set jps_char_next to jps_scan.char_next
                    set jps_piece to text.slice(jps_text, jps_i, jps_char_next - jps_i)
                    set jps_parsed to jq_parse_json_trusted(jps_piece, jps_start_byte)
                    set jps_cursor to jq_advance_bytes(jps_raw, jps_byte, jps_scan.next, jps_line, jps_column)
                    set jps_byte to jps_cursor.byte
                    set jps_line to jps_cursor.line
                    set jps_column to jps_cursor.column
                    if jps_parsed.ok is yes then
                        if length(jps_values) >= MAX_STREAM_VALUES then
                            set jps_errors to push(jps_errors, {message: "JSON stream exceeds " + to_text(MAX_STREAM_VALUES) + " values", offset: jps_start_byte, line: jps_start_line, column: jps_start_column})
                            break
                        end
                        set jps_records to push(jps_records, {ok: yes, value: jps_parsed.value, index: jps_index, start: jps_start_byte, finish: jps_byte, line: jps_start_line, column: jps_start_column, message: ""})
                        set jps_values to push(jps_values, jps_parsed.value)
                        set jps_index to jps_index + 1
                        set jps_i to jps_char_next
                    else
                        set jps_records to push(jps_records, {ok: no, value: nothing, index: jps_index, start: jps_start_byte, finish: jps_start_byte, line: jps_start_line, column: jps_start_column, message: jps_parsed.message})
                        set jps_errors to push(jps_errors, {message: jps_parsed.message, offset: jps_parsed.offset, line: jps_start_line, column: jps_start_column})
                        set jps_index to jps_index + 1
                        set jps_next_byte to jq_next_line_byte(jps_raw, jps_byte)
                        set jps_next_char to jq_advance_char_bytes(jps_raw, jps_char_next, jps_byte, jps_next_byte)
                        set jps_cursor to jq_advance_bytes(jps_raw, jps_byte, jps_next_byte, jps_line, jps_column)
                        set jps_byte to jps_cursor.byte
                        set jps_line to jps_cursor.line
                        set jps_column to jps_cursor.column
                        set jps_i to jps_next_char
                    end
                else
                    set jps_err_byte to jps_scan.next
                    set jps_err_char to jps_scan.char_next
                    set jps_cursor to jq_advance_bytes(jps_raw, jps_byte, jps_err_byte, jps_line, jps_column)
                    set jps_byte to jps_cursor.byte
                    set jps_line to jps_cursor.line
                    set jps_column to jps_cursor.column
                    set jps_problem_text to jps_scan.message + " at byte " + to_text(jps_byte) + " (line " + to_text(jps_line) + ", column " + to_text(jps_column) + ")"
                    set jps_records to push(jps_records, {ok: no, value: nothing, index: jps_index, start: jps_start_byte, finish: jps_start_byte, line: jps_start_line, column: jps_start_column, message: jps_problem_text})
                    set jps_errors to push(jps_errors, {message: jps_problem_text, offset: jps_byte, line: jps_line, column: jps_column})
                    set jps_index to jps_index + 1
                    set jps_next_byte to jq_next_line_byte(jps_raw, jps_err_byte)
                    set jps_next_char to jq_advance_char_bytes(jps_raw, jps_err_char, jps_err_byte, jps_next_byte)
                    set jps_cursor to jq_advance_bytes(jps_raw, jps_err_byte, jps_next_byte, jps_line, jps_column)
                    set jps_byte to jps_cursor.byte
                    set jps_line to jps_cursor.line
                    set jps_column to jps_cursor.column
                    set jps_i to jps_next_char
                end
            end
        end
        give back {ok: length(jps_errors) is 0, values: jps_values, records: jps_records, errors: jps_errors}
    end
    to jq_drop_last(jdl_items)
        import jq_core
        set jdl_out to []
        set jdl_i to 0
        while jdl_i < length(jdl_items) - 1
            set jdl_out to push(jdl_out, jdl_items[jdl_i])
            set jdl_i to jdl_i + 1
        end
        give back jdl_out
    end
    to jq_parse_ndjson(jpn_text)
        import jq_core
        if not is_text(jpn_text) then
            give back {ok: no, values: [], records: [], errors: [{message: "JSON input must be text", offset: 0, line: 1, column: 1}]}
        end
        set jpn_text to jq_core.jq_strip_bom(jpn_text)
        set jpn_utf8 to jq_core.jq_utf8_error(jpn_text, "JSON input")
        if jpn_utf8 is not "" then
            give back {ok: no, values: [], records: [], errors: [{message: jpn_utf8, offset: 0, line: 1, column: 1}]}
        end
        if length(jpn_text) > MAX_VALUE_CHARS then
            give back {ok: no, values: [], records: [], errors: [{message: "input is larger than " + to_text(MAX_VALUE_CHARS) + " characters", offset: 0, line: 1, column: 1}]}
        end
        set jpn_byte_error to jq_core.jq_byte_limit_error(jpn_text, MAX_INPUT_BYTES, "input")
        if jpn_byte_error is not "" then
            give back {ok: no, values: [], records: [], errors: [{message: jpn_byte_error, offset: 0, line: 1, column: 1}]}
        end
        set jpn_records to []
        set jpn_values to []
        set jpn_errors to []
        set jpn_lines to text.split(jpn_text, "\n")
        if text.ends_with(jpn_text, "\n") and length(jpn_lines) > 0 then
            set jpn_lines to jq_core.jq_drop_last(jpn_lines)
        end
        if length(jpn_lines) > MAX_STREAM_RECORDS then
            give back {ok: no, values: [], records: [], errors: [{message: "JSON stream exceeds " + to_text(MAX_STREAM_RECORDS) + " records", offset: 0, line: MAX_STREAM_RECORDS + 1, column: 1}]}
        end
        set jpn_byte_start to 0
        set jpn_line_no to 1
        set jpn_li to 0
        while jpn_li < length(jpn_lines)
            set jpn_line to jpn_lines[jpn_li]
            set jpn_clean to text.trim(jpn_line)
            if jpn_clean is not "" then
                if length(jpn_records) >= MAX_STREAM_RECORDS then
                    set jpn_errors to push(jpn_errors, {message: "JSON stream exceeds " + to_text(MAX_STREAM_RECORDS) + " records", offset: jpn_byte_start, line: jpn_line_no, column: 1})
                    set jpn_li to length(jpn_lines)
                else
                    set jpn_at to text.index_of(jpn_line, jpn_clean)
                    if jpn_at is nothing then
                        set jpn_at to 0
                    end
                    set jpn_offset to jpn_byte_start + jq_utf8_byte_length(text.slice(jpn_line, 0, jpn_at))
                    set jpn_parsed to jq_parse_json_value(jpn_clean, jpn_offset)
                    if jpn_parsed.ok is yes then
                        if length(jpn_values) >= MAX_STREAM_VALUES then
                            set jpn_errors to push(jpn_errors, {message: "JSON stream exceeds " + to_text(MAX_STREAM_VALUES) + " values", offset: jpn_parsed.offset, line: jpn_line_no, column: 1})
                            set jpn_li to length(jpn_lines)
                        else
                            set jpn_records to push(jpn_records, {ok: yes, value: jpn_parsed.value, index: length(jpn_records), start: jpn_parsed.offset, finish: jpn_parsed.offset + jq_utf8_byte_length(jpn_clean), line: jpn_line_no, column: 1, message: ""})
                            set jpn_values to push(jpn_values, jpn_parsed.value)
                            set jpn_byte_start to jpn_byte_start + jq_utf8_byte_length(jpn_line) + 1
                            set jpn_line_no to jpn_line_no + 1
                            set jpn_li to jpn_li + 1
                        end
                    else
                        set jpn_records to push(jpn_records, {ok: no, value: nothing, index: length(jpn_records), start: jpn_parsed.offset, finish: jpn_parsed.offset, line: jpn_line_no, column: 1, message: jpn_parsed.message})
                        set jpn_errors to push(jpn_errors, {message: jpn_parsed.message, offset: jpn_parsed.offset, line: jpn_line_no, column: 1})
                        set jpn_byte_start to jpn_byte_start + jq_utf8_byte_length(jpn_line) + 1
                        set jpn_line_no to jpn_line_no + 1
                        set jpn_li to jpn_li + 1
                    end
                end
            else
                set jpn_byte_start to jpn_byte_start + jq_utf8_byte_length(jpn_line) + 1
                set jpn_line_no to jpn_line_no + 1
                set jpn_li to jpn_li + 1
            end
        end
        give back {ok: length(jpn_errors) is 0, values: jpn_values, records: jpn_records, errors: jpn_errors}
    end

    // ---- handle-anchored regular-file helpers -----------------------------
    // Core exposes file reader handles from files.open_lines with a path
    // field but no descriptor number, openat/O_NOFOLLOW, or descriptor-bound
    // fstat. App-yq therefore uses the single path reported by the opened
    // handle (never scanning /proc/self/fd or guessing a descriptor number)
    // and revalidates lstat/realpath/same_file identity before and after I/O.
    // A residual path-based TOCTOU window remains and is documented in
    // docs/ledger/app-yq.md and docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md.
    to jq_path_lstat(jpl_path)
        set jpl_meta to nothing
        if not is_text(jpl_path) or jpl_path is "" then
            give back nothing
        end
        try
            set jpl_meta to path.lstat(jpl_path)
        catch error
            set jpl_meta to nothing
        end
        give back jpl_meta
    end

    to jq_path_regular(jpr_meta)
        if not is_record(jpr_meta) then
            give back no
        end
        if jpr_meta.is_symlink is yes or jpr_meta.kind is "symlink" then
            give back no
        end
        if jpr_meta.kind is not "file" then
            give back no
        end
        give back yes
    end

    to jq_path_realpath(jprp_path)
        set jprp_real to nothing
        try
            set jprp_real to to_text(path.realpath(jprp_path))
        catch error
            set jprp_real to nothing
        end
        if not is_text(jprp_real) or jprp_real is "" then
            give back nothing
        end
        give back jprp_real
    end

    to jq_path_same_file(jps_left, jps_right)
        if not is_text(jps_left) or not is_text(jps_right) then
            give back no
        end
        set jps_same to no
        try
            if path.same_file(jps_left, jps_right) is yes then
                set jps_same to yes
            end
        catch error
            set jps_same to no
        end
        give back jps_same
    end

    to jq_handle_path(jhp_handle)
        import jq_core
        if not is_record(jhp_handle) then
            give back nothing
        end
        set jhp_path to nothing
        try
            if is_text(jhp_handle.path) and jhp_handle.path is not "" then
                set jhp_path to to_text(jhp_handle.path)
            end
        catch error
            set jhp_path to nothing
        end
        give back jhp_path
    end

    to jq_fd_matches(jfm_expected)
        import jq_core
        if not is_text(jfm_expected) or jfm_expected is "" then
            give back {available: no, paths: [], ambiguous: no, message: "expected path is invalid"}
        end
        set jfm_entries to []
        set jfm_available to no
        try
            set jfm_entries to path.list("/proc/self/fd")
            set jfm_available to yes
        catch error
            set jfm_available to no
        end
        if jfm_available is no then
            give back {available: no, paths: [], ambiguous: no, message: "procfs descriptor directory is unavailable"}
        end
        set jfm_paths to []
        for each jfm_entry in jfm_entries
            set jfm_raw to to_text(jfm_entry)
            set jfm_digits_ok to jfm_raw is not ""
            set jfm_di to 0
            while jfm_di < length(jfm_raw)
                if text.contains("0123456789", text.slice(jfm_raw, jfm_di, 1)) is no then
                    set jfm_digits_ok to no
                end
                set jfm_di to jfm_di + 1
            end
            if jfm_digits_ok is yes then
                set jfm_candidate to "/proc/self/fd/" + jfm_raw
                try
                    if path.same_file(jfm_candidate, jfm_expected) is yes then
                        set jfm_paths to push(jfm_paths, jfm_candidate)
                    end
                catch error
                end
            end
        end
        give back {available: yes, paths: jfm_paths, ambiguous: length(jfm_paths) > 1, message: ""}
    end

    to jq_list_contains(jlc_items, jlc_want)
        for each jlc_item in jlc_items
            if jlc_item is jlc_want then
                give back yes
            end
        end
        give back no
    end

    // Recover the Linux /proc/self/fd/N magic path for an already-open
    // file/directory handle. The caller snapshots pre-existing descriptors
    // matching the expected inode before opening the handle, so only the
    // newly-created descriptor is selected. This avoids aliasing an unrelated
    // descriptor that references the same inode (for example a retained
    // rollback pin or redirected stdin). Without a snapshot, ambiguous
    // matches are rejected instead of guessed.
    to jq_handle_fd_path_owned(jhf_handle, jhf_expected, jhf_before)
        import jq_core
        if not is_record(jhf_handle) or not is_text(jhf_expected) or jhf_expected is "" then
            give back {available: no, fd_path: nothing, message: "handle or expected path is invalid"}
        end
        set jhf_handle_path to jq_core.jq_handle_path(jhf_handle)
        if jhf_handle_path is nothing or jhf_handle_path is not jhf_expected then
            give back {available: no, fd_path: nothing, message: "opened handle path changed"}
        end
        if not is_record(jhf_before) or jhf_before.available is not yes or not is_list(jhf_before.paths) then
            give back {available: no, fd_path: nothing, message: "procfs descriptor baseline is unavailable"}
        end
        set jhf_after to jq_core.jq_fd_matches(jhf_expected)
        if jhf_after.available is no then
            give back {available: no, fd_path: nothing, message: jhf_after.message}
        end
        set jhf_new to []
        for each jhf_candidate in jhf_after.paths
            if jq_core.jq_list_contains(jhf_before.paths, jhf_candidate) is no then
                set jhf_new to push(jhf_new, jhf_candidate)
            end
        end
        if length(jhf_new) is 0 then
            give back {available: yes, fd_path: nothing, message: "no new descriptor matches opened handle"}
        end
        if length(jhf_new) > 1 then
            give back {available: yes, fd_path: nothing, message: "multiple new descriptors match opened handle"}
        end
        give back {available: yes, fd_path: jhf_new[0], message: ""}
    end

    to jq_handle_fd_path(jhf_handle, jhf_expected)
        import jq_core
        if not is_record(jhf_handle) or not is_text(jhf_expected) or jhf_expected is "" then
            give back {available: no, fd_path: nothing, message: "handle or expected path is invalid"}
        end
        set jhf_handle_path to jq_core.jq_handle_path(jhf_handle)
        if jhf_handle_path is nothing or jhf_handle_path is not jhf_expected then
            give back {available: no, fd_path: nothing, message: "opened handle path changed"}
        end
        set jhf_match to jq_core.jq_fd_matches(jhf_expected)
        if jhf_match.available is no then
            give back {available: no, fd_path: nothing, message: jhf_match.message}
        end
        if length(jhf_match.paths) is 0 then
            give back {available: yes, fd_path: nothing, message: "no descriptor matches opened handle"}
        end
        if jhf_match.ambiguous is yes then
            give back {available: yes, fd_path: nothing, message: "ambiguous descriptors match opened handle"}
        end
        give back {available: yes, fd_path: jhf_match.paths[0], message: ""}
    end

    to jq_handle_fd_path_filtered(jhf_handle, jhf_expected)
        import jq_core
        if not is_record(jhf_handle) or not is_text(jhf_expected) or jhf_expected is "" then
            give back {available: no, fd_path: nothing, message: "handle or expected path is invalid"}
        end
        set jhf_handle_path to jq_core.jq_handle_path(jhf_handle)
        if jhf_handle_path is nothing or jhf_handle_path is not jhf_expected then
            give back {available: no, fd_path: nothing, message: "opened handle path changed"}
        end
        set jhf_match to jq_core.jq_fd_matches(jhf_expected)
        if jhf_match.available is no then
            give back {available: no, fd_path: nothing, message: jhf_match.message}
        end
        // Ignore the process's inherited stdio descriptors: a handle opened
        // through /dev/stdin also has a fresh descriptor >= 3 referring to the
        // same pipe/file, and fd 0 must not make that handle ambiguous.
        set jhf_paths to []
        for each jhf_candidate in jhf_match.paths
            if jhf_candidate is not "/proc/self/fd/0" and jhf_candidate is not "/proc/self/fd/1" and jhf_candidate is not "/proc/self/fd/2" then
                set jhf_paths to push(jhf_paths, jhf_candidate)
            end
        end
        if length(jhf_paths) is 0 then
            give back {available: yes, fd_path: nothing, message: "no descriptor matches opened handle"}
        end
        if length(jhf_paths) > 1 then
            give back {available: yes, fd_path: nothing, message: "ambiguous descriptors match opened handle"}
        end
        give back {available: yes, fd_path: jhf_paths[0], message: ""}
    end

    to jq_anchor_open(jao_dir)
        import jq_core
        if not is_text(jao_dir) or jao_dir is "" then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "anchor directory is invalid"}
        end
        set jao_real to jq_core.jq_path_realpath(jao_dir)
        if jao_real is nothing then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "cannot resolve directory '" + jao_dir + "'"}
        end
        set jao_stat to jq_core.jq_path_lstat(jao_real)
        if not is_record(jao_stat) or jao_stat.is_symlink is yes or jao_stat.kind is not "directory" then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "directory '" + jao_dir + "' is not a regular directory"}
        end
        set jao_before to jq_core.jq_fd_matches(jao_real)
        if jao_before.available is no then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "descriptor anchoring unavailable for directory '" + jao_dir + "'"}
        end
        set jao_handle to nothing
        try
            set jao_handle to files.open_lines(jao_real)
        catch error of Error jao_problem
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "cannot open directory '" + jao_dir + "': " + jao_problem.message}
        end
        if jao_handle is nothing then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "cannot open directory '" + jao_dir + "'"}
        end
        set jao_fd_info to jq_core.jq_handle_fd_path_owned(jao_handle, jao_real, jao_before)
        if jao_fd_info.fd_path is nothing then
            try
                files.close(jao_handle)
            catch close_error
            end
            if jao_fd_info.available is yes then
                give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "cannot bind directory handle descriptor for '" + jao_dir + "'"}
            end
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "descriptor anchoring unavailable for directory '" + jao_dir + "'"}
        end
        set jao_linked_real to jq_core.jq_path_realpath(jao_fd_info.fd_path)
        if jao_linked_real is not jao_real or jq_core.jq_path_same_file(jao_fd_info.fd_path, jao_real) is no then
            try
                files.close(jao_handle)
            catch close_error
            end
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "opened directory handle changed identity for '" + jao_dir + "'"}
        end
        give back {ok: yes, handle: jao_handle, fd_path: jao_fd_info.fd_path, dir: jao_real, message: ""}
    end

    to jq_anchor_close(jac_anchor)
        if is_record(jac_anchor) and jac_anchor.handle is not nothing then
            try
                files.close(jac_anchor.handle)
            catch error
            end
        end
        give back nothing
    end

    to jq_pinned_open(jpo_anchored)
        import jq_core
        set jpo_pre to jq_core.jq_path_lstat(jpo_anchored)
        if jq_core.jq_path_regular(jpo_pre) is no then
            give back {ok: no, handle: nothing, fd_path: "", real: "", size: 0, message: "refusing symlink or non-regular file"}
        end
        set jpo_real to jq_core.jq_path_realpath(jpo_anchored)
        if jpo_real is nothing then
            give back {ok: no, handle: nothing, fd_path: "", real: "", size: 0, message: "cannot resolve regular file"}
        end
        if jq_core.jq_path_same_file(jpo_anchored, jpo_real) is no then
            give back {ok: no, handle: nothing, fd_path: "", real: "", size: 0, message: "file identity changed before open"}
        end
        set jpo_before to jq_core.jq_fd_matches(jpo_anchored)
        if jpo_before.available is no then
            give back {ok: no, handle: nothing, fd_path: "", real: "", size: 0, message: "descriptor anchoring unavailable for file handle"}
        end
        set jpo_handle to nothing
        try
            set jpo_handle to files.open_lines(jpo_anchored)
        catch error of Error jpo_problem
            give back {ok: no, handle: nothing, fd_path: "", real: "", size: 0, message: "cannot open file: " + jpo_problem.message}
        end
        if jpo_handle is nothing then
            give back {ok: no, handle: nothing, fd_path: "", real: "", size: 0, message: "cannot open file"}
        end
        set jpo_fd_info to jq_core.jq_handle_fd_path_owned(jpo_handle, jpo_anchored, jpo_before)
        if jpo_fd_info.fd_path is nothing then
            try
                files.close(jpo_handle)
            catch close_error
            end
            if jpo_fd_info.available is yes then
                give back {ok: no, handle: nothing, fd_path: "", real: "", size: 0, message: "cannot bind file handle descriptor"}
            end
            give back {ok: no, handle: nothing, fd_path: "", real: "", size: 0, message: "descriptor anchoring unavailable for file handle"}
        end
        set jpo_fd_path to jpo_fd_info.fd_path
        set jpo_stat to jq_core.jq_path_lstat(jpo_anchored)
        if jq_core.jq_path_regular(jpo_stat) is no then
            try
                files.close(jpo_handle)
            catch close_error
            end
            give back {ok: no, handle: nothing, fd_path: "", real: "", size: 0, message: "opened file handle is not a regular file"}
        end
        if jq_core.jq_path_realpath(jpo_fd_path) is not jpo_real or jq_core.jq_path_same_file(jpo_fd_path, jpo_anchored) is no then
            try
                files.close(jpo_handle)
            catch close_error
            end
            give back {ok: no, handle: nothing, fd_path: "", real: "", size: 0, message: "opened file handle identity changed"}
        end
        if not is_number(jpo_stat.size) or jpo_stat.size < 0 then
            try
                files.close(jpo_handle)
            catch close_error
            end
            give back {ok: no, handle: nothing, fd_path: "", real: "", size: 0, message: "cannot determine file size"}
        end
        if is_number(jpo_pre.size) and jpo_stat.size is not jpo_pre.size then
            try
                files.close(jpo_handle)
            catch close_error
            end
            give back {ok: no, handle: nothing, fd_path: "", real: "", size: 0, message: "file size changed before open"}
        end
        give back {ok: yes, handle: jpo_handle, fd_path: jpo_fd_path, real: jpo_real, size: jpo_stat.size, message: ""}
    end

    to jq_pinned_close(jpp_pinned)
        if is_record(jpp_pinned) and jpp_pinned.handle is not nothing then
            try
                files.close(jpp_pinned.handle)
            catch error
            end
        end
        give back nothing
    end

    to jq_read_stream_exact_limits(jrs_handle, jrs_max_chars, jrs_max_bytes)
        import jq_core
        if not is_record(jrs_handle) then
            give back {ok: no, text: "", message: "cannot read standard input: no stream handle"}
        end
        set jrs_path to nothing
        try
            if is_text(jrs_handle.path) and jrs_handle.path is not "" then
                set jrs_path to jrs_handle.path
            end
        catch error
            set jrs_path to nothing
        end
        if jrs_path is nothing then
            give back {ok: no, text: "", message: "cannot read standard input: no stream handle"}
        end
        if not is_number(jrs_max_chars) or not is_number(jrs_max_bytes) or jrs_max_chars < 0 or jrs_max_bytes < 0 then
            give back {ok: no, text: "", message: "cannot read standard input: invalid stream limit"}
        end
        // Resolve a regular backing file (including a symlinked handle) and
        // reject it from metadata before allocating anything. Only regular
        // files use files.read; pipes, FIFOs and other non-regular streams use
        // the already-open caller handle directly with incremental line caps.
        set jrs_regular_path to nothing
        set jrs_pre to jq_core.jq_path_lstat(jrs_path)
        if jq_core.jq_path_regular(jrs_pre) is yes then
            set jrs_regular_path to jrs_path
        else
            set jrs_real to jq_core.jq_path_realpath(jrs_path)
            if is_text(jrs_real) and jrs_real is not "" then
                set jrs_real_pre to jq_core.jq_path_lstat(jrs_real)
                if jq_core.jq_path_regular(jrs_real_pre) is yes then
                    set jrs_regular_path to jrs_real
                end
            end
        end
        if jrs_regular_path is not nothing then
            set jrs_path_stat to jq_core.jq_path_lstat(jrs_regular_path)
            if not is_record(jrs_path_stat) or not is_number(jrs_path_stat.size) or jrs_path_stat.size < 0 then
                give back {ok: no, text: "", message: "cannot read standard input: cannot determine file size"}
            end
            if jrs_path_stat.size > jrs_max_bytes then
                give back {ok: no, text: "", message: "standard input is larger than " + to_text(jrs_max_bytes) + " bytes"}
            end
            // Prefer the caller's opened handle itself: recover its unique
            // freshly-opened /proc/self/fd/N descriptor (ignoring inherited
            // stdio fds) so a path swap after open cannot redirect the read.
            set jrs_fd_info to jq_core.jq_handle_fd_path_filtered(jrs_handle, jrs_path)
            if is_text(jrs_fd_info.fd_path) and jrs_fd_info.fd_path is not "" then
                set jrs_fd_path to jrs_fd_info.fd_path
                if jq_core.jq_path_same_file(jrs_path, jrs_fd_path) is no then
                    give back {ok: no, text: "", message: "standard input changed identity before read"}
                end
                set jrs_fd_real to jq_core.jq_path_realpath(jrs_fd_path)
                if not is_text(jrs_fd_real) or jrs_fd_real is "" then
                    give back {ok: no, text: "", message: "cannot read standard input: cannot resolve opened descriptor"}
                end
                set jrs_fd_stat to jq_core.jq_path_lstat(jrs_fd_real)
                if jq_core.jq_path_regular(jrs_fd_stat) is no or jq_core.jq_path_same_file(jrs_fd_path, jrs_fd_real) is no then
                    give back {ok: no, text: "", message: "standard input is not a regular file"}
                end
                if not is_number(jrs_fd_stat.size) or jrs_fd_stat.size < 0 then
                    give back {ok: no, text: "", message: "cannot read standard input: cannot determine file size"}
                end
                if jrs_fd_stat.size > jrs_max_bytes then
                    give back {ok: no, text: "", message: "standard input is larger than " + to_text(jrs_max_bytes) + " bytes"}
                end
                if jrs_fd_stat.size is not jrs_path_stat.size then
                    give back {ok: no, text: "", message: "standard input changed size before read"}
                end
                set jrs_pre_size to jrs_fd_stat.size
                set jrs_text to nothing
                try
                    // Open /proc/self/fd/N rather than the backing real path:
                    // this reads the already-opened inode pinned by the handle.
                    set jrs_text to files.read(jrs_fd_path)
                catch error of Error jrs_problem
                    give back {ok: no, text: "", message: "cannot read standard input: " + jrs_problem.message}
                end
                if not is_text(jrs_text) then
                    give back {ok: no, text: "", message: "cannot read standard input: stream did not return text"}
                end
                set jrs_post_fd_real to jq_core.jq_path_realpath(jrs_fd_path)
                set jrs_post_fd_stat to jq_core.jq_path_lstat(jrs_fd_real)
                if not is_text(jrs_post_fd_real) or jrs_post_fd_real is not jrs_fd_real then
                    give back {ok: no, text: "", message: "standard input identity changed during read"}
                end
                if jq_core.jq_path_same_file(jrs_fd_path, jrs_fd_real) is no or jq_core.jq_path_same_file(jrs_path, jrs_fd_path) is no then
                    give back {ok: no, text: "", message: "standard input identity changed during read"}
                end
                if jq_core.jq_path_regular(jrs_post_fd_stat) is no or not is_number(jrs_post_fd_stat.size) or jrs_post_fd_stat.size is not jrs_pre_size then
                    give back {ok: no, text: "", message: "standard input size or kind changed during read"}
                end
                if length(jrs_text) > jrs_max_chars then
                    give back {ok: no, text: "", message: "standard input is larger than " + to_text(jrs_max_chars) + " characters"}
                end
                set jrs_bytes to jq_core.jq_text_bytes(jrs_text)
                if jrs_bytes < 0 then
                    give back {ok: no, text: "", message: "standard input is not valid UTF-8"}
                end
                if jrs_bytes > jrs_max_bytes then
                    give back {ok: no, text: "", message: "standard input is larger than " + to_text(jrs_max_bytes) + " bytes"}
                end
                if jrs_bytes is not jrs_pre_size then
                    give back {ok: no, text: "", message: "standard input size changed during read"}
                end
                give back {ok: yes, text: jrs_text, message: ""}
            end
            if jrs_fd_info.available is yes then
                // The caller's live handle could not be uniquely bound to a
                // non-stdio descriptor while procfs is available. That means
                // the path was swapped away from the opened handle or the
                // handle is closed/ambiguous; fail closed instead of falling
                // back to reading the potentially replaced path.
                give back {ok: no, text: "", message: "cannot bind standard input handle descriptor: " + jrs_fd_info.message}
            end
            // Fallback only when procfs handle binding is completely
            // unavailable: pin the path itself through the bounded helper.
            set jrs_file to jq_core.jq_read_regular_file_bounded(jrs_regular_path, jrs_max_bytes)
            if jrs_file.ok is no then
                if jrs_file.too_large is yes then
                    give back {ok: no, text: "", message: "standard input is larger than " + to_text(jrs_max_bytes) + " bytes"}
                end
                give back {ok: no, text: "", message: "cannot read standard input: " + jrs_file.message}
            end
            if length(jrs_file.text) > jrs_max_chars then
                give back {ok: no, text: "", message: "standard input is larger than " + to_text(jrs_max_chars) + " characters"}
            end
            set jrs_file_bytes to jq_core.jq_text_bytes(jrs_file.text)
            if jrs_file_bytes < 0 then
                give back {ok: no, text: "", message: "standard input is not valid UTF-8"}
            end
            if jrs_file_bytes > jrs_max_bytes then
                give back {ok: no, text: "", message: "standard input is larger than " + to_text(jrs_max_bytes) + " bytes"}
            end
            give back {ok: yes, text: jrs_file.text, message: ""}
        end
        // Non-regular streams have no trusted metadata size. Use the caller's
        // already-open handle (never reopen the path, which could be swapped)
        // and stream incrementally through next_line with both hard caps
        // enforced before appending each line. When procfs is available,
        // verify the handle descriptor still resolves to the current stream
        // path so a regular handle cannot silently fall into this branch after
        // its path is replaced by a symlink or non-regular leaf.
        set jrs_nr_fd_info to jq_core.jq_handle_fd_path_filtered(jrs_handle, jrs_path)
        if jrs_nr_fd_info.available is yes and (not is_text(jrs_nr_fd_info.fd_path) or jrs_nr_fd_info.fd_path is "") then
            give back {ok: no, text: "", message: "cannot bind non-regular standard input handle descriptor: " + jrs_nr_fd_info.message}
        end
        set jrs_chars_used to 0
        set jrs_bytes_used to 0
        set jrs_line_count to 0
        set jrs_lines to []
        set jrs_keep to yes
        set jrs_failed to no
        set jrs_fail_message to ""
        while jrs_keep is yes
            set jrs_line to nothing
            try
                set jrs_line to files.next_line(jrs_handle)
            catch error of Error jrs_line_problem
                set jrs_failed to yes
                set jrs_fail_message to "cannot read standard input: " + jrs_line_problem.message
                set jrs_keep to no
            end
            if jrs_keep is yes then
                if jrs_line is nothing then
                    set jrs_keep to no
                else if is_text(jrs_line) is no then
                    set jrs_failed to yes
                    set jrs_fail_message to "cannot read standard input: stream did not return text"
                    set jrs_keep to no
                else
                    set jrs_line_chars to length(jrs_line)
                    set jrs_line_bytes to jq_core.jq_text_bytes(jrs_line)
                    if jrs_line_bytes < 0 then
                        set jrs_failed to yes
                        set jrs_fail_message to "standard input is not valid UTF-8"
                        set jrs_keep to no
                    else
                        if jrs_line_count > 0 then
                            set jrs_chars_used to jrs_chars_used + 1
                            set jrs_bytes_used to jrs_bytes_used + 1
                        end
                        set jrs_chars_used to jrs_chars_used + jrs_line_chars
                        set jrs_bytes_used to jrs_bytes_used + jrs_line_bytes
                        if jrs_chars_used > jrs_max_chars then
                            set jrs_failed to yes
                            set jrs_fail_message to "standard input is larger than " + to_text(jrs_max_chars) + " characters"
                            set jrs_keep to no
                        else if jrs_bytes_used > jrs_max_bytes then
                            set jrs_failed to yes
                            set jrs_fail_message to "standard input is larger than " + to_text(jrs_max_bytes) + " bytes"
                            set jrs_keep to no
                        else
                            set jrs_lines to push(jrs_lines, jrs_line)
                            set jrs_line_count to jrs_line_count + 1
                        end
                    end
                end
            end
        end
        if jrs_failed is yes then
            give back {ok: no, text: "", message: jrs_fail_message}
        end
        if jrs_line_count is 0 then
            give back {ok: yes, text: "", message: ""}
        end
        // Core lacks a bounded raw-chunk or terminator-preserving line reader:
        // next_line strips both LF and CRLF and cannot report whether the final
        // line ended with a newline. The legacy joining heuristic is retained
        // only for non-regular streams and documented as YQ-002; regular-file
        // streams are read byte-exactly above.
        set jrs_chars_used to jrs_chars_used + 1
        set jrs_bytes_used to jrs_bytes_used + 1
        if jrs_chars_used > jrs_max_chars then
            give back {ok: no, text: "", message: "standard input is larger than " + to_text(jrs_max_chars) + " characters"}
        end
        if jrs_bytes_used > jrs_max_bytes then
            give back {ok: no, text: "", message: "standard input is larger than " + to_text(jrs_max_bytes) + " bytes"}
        end
        give back {ok: yes, text: text.join(jrs_lines, "\n") + "\n", message: ""}
    end

    to jq_read_regular_file_bounded(jrfb_path, jrfb_max_bytes)
        import jq_core
        if not is_text(jrfb_path) or jrfb_path is "" then
            give back {ok: no, text: "", message: "cannot read empty file path", too_large: no}
        end
        if not is_number(jrfb_max_bytes) then
            give back {ok: no, text: "", message: "read limit is invalid", too_large: no}
        end
        set jrfb_parent_obj to path.parent(jrfb_path)
        set jrfb_parent to "."
        if jrfb_parent_obj is not nothing then
            set jrfb_parent to to_text(jrfb_parent_obj)
        end
        set jrfb_name_obj to path.filename(jrfb_path)
        if jrfb_name_obj is nothing then
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': path has no file name", too_large: no}
        end
        set jrfb_name to to_text(jrfb_name_obj)
        if jrfb_name is "" or jrfb_name is "." or jrfb_name is ".." then
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': path has no file name", too_large: no}
        end
        set jrfb_anchor to jq_core.jq_anchor_open(jrfb_parent)
        if jrfb_anchor.ok is no then
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': " + jrfb_anchor.message, too_large: no}
        end
        set jrfb_anchored to jrfb_anchor.fd_path + "/" + jrfb_name
        set jrfb_pre to jq_core.jq_path_lstat(jrfb_anchored)
        if not is_record(jrfb_pre) then
            jq_core.jq_anchor_close(jrfb_anchor)
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': file does not exist", too_large: no}
        end
        if jrfb_pre.is_symlink is yes or jrfb_pre.kind is "symlink" or jrfb_pre.kind is not "file" then
            jq_core.jq_anchor_close(jrfb_anchor)
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': refusing symlink or non-regular file", too_large: no}
        end
        set jrfb_orig_pre to jq_core.jq_path_lstat(jrfb_path)
        if not is_record(jrfb_orig_pre) then
            jq_core.jq_anchor_close(jrfb_anchor)
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': file does not exist", too_large: no}
        end
        if jrfb_orig_pre.is_symlink is yes or jrfb_orig_pre.kind is "symlink" or jrfb_orig_pre.kind is not "file" then
            jq_core.jq_anchor_close(jrfb_anchor)
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': refusing symlink or non-regular file", too_large: no}
        end
        if jq_core.jq_path_same_file(jrfb_path, jrfb_anchored) is no then
            jq_core.jq_anchor_close(jrfb_anchor)
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': file identity changed before read", too_large: no}
        end
        if not is_number(jrfb_pre.size) or jrfb_pre.size < 0 then
            jq_core.jq_anchor_close(jrfb_anchor)
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': cannot determine file size", too_large: no}
        end
        if jrfb_pre.size > jrfb_max_bytes then
            jq_core.jq_anchor_close(jrfb_anchor)
            give back {ok: no, text: "", message: "input '" + jrfb_path + "' is larger than " + to_text(jrfb_max_bytes) + " bytes", too_large: yes}
        end
        set jrfb_pinned to jq_core.jq_pinned_open(jrfb_anchored)
        if jrfb_pinned.ok is no then
            jq_core.jq_anchor_close(jrfb_anchor)
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': " + jrfb_pinned.message, too_large: no}
        end
        if jrfb_pinned.size is not jrfb_pre.size then
            jq_core.jq_pinned_close(jrfb_pinned)
            jq_core.jq_anchor_close(jrfb_anchor)
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': file size changed before read", too_large: no}
        end
        if jrfb_pinned.size > jrfb_max_bytes then
            jq_core.jq_pinned_close(jrfb_pinned)
            jq_core.jq_anchor_close(jrfb_anchor)
            give back {ok: no, text: "", message: "input '" + jrfb_path + "' is larger than " + to_text(jrfb_max_bytes) + " bytes", too_large: yes}
        end
        if jq_core.jq_path_regular(jq_core.jq_path_lstat(jrfb_anchored)) is no or jq_core.jq_path_same_file(jrfb_anchored, jrfb_pinned.fd_path) is no or jq_core.jq_path_regular(jq_core.jq_path_lstat(jrfb_path)) is no or jq_core.jq_path_same_file(jrfb_path, jrfb_anchored) is no then
            jq_core.jq_pinned_close(jrfb_pinned)
            jq_core.jq_anchor_close(jrfb_anchor)
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': file identity changed before read", too_large: no}
        end
        set jrfb_content to nothing
        try
            set jrfb_content to files.read(jrfb_pinned.fd_path)
        catch error of Error jrfb_problem
            jq_core.jq_pinned_close(jrfb_pinned)
            jq_core.jq_anchor_close(jrfb_anchor)
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': " + jrfb_problem.message, too_large: no}
        end
        if not is_text(jrfb_content) then
            jq_core.jq_pinned_close(jrfb_pinned)
            jq_core.jq_anchor_close(jrfb_anchor)
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': read did not return text", too_large: no}
        end
        set jrfb_post_real to jq_core.jq_path_realpath(jrfb_pinned.fd_path)
        set jrfb_post_same to jq_core.jq_path_same_file(jrfb_pinned.fd_path, jrfb_pinned.real)
        set jrfb_post_stat to jq_core.jq_path_lstat(jrfb_pinned.real)
        set jrfb_post_leaf to jq_core.jq_path_lstat(jrfb_anchored)
        set jrfb_post_orig to jq_core.jq_path_lstat(jrfb_path)
        set jrfb_orig_same to jq_core.jq_path_same_file(jrfb_path, jrfb_anchored)
        jq_core.jq_pinned_close(jrfb_pinned)
        jq_core.jq_anchor_close(jrfb_anchor)
        if jrfb_post_real is not jrfb_pinned.real or jrfb_post_same is no then
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': file descriptor identity changed during read", too_large: no}
        end
        if jq_core.jq_path_regular(jrfb_post_stat) is no or jrfb_post_stat.size is not jrfb_pre.size then
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': file size or kind changed during read", too_large: no}
        end
        if jq_core.jq_path_regular(jrfb_post_leaf) is no then
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': file changed to symlink or non-regular", too_large: no}
        end
        if jq_core.jq_path_regular(jrfb_post_orig) is no or jrfb_orig_same is no then
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': file identity changed during read", too_large: no}
        end
        set jrfb_bytes to jq_core.jq_text_bytes(jrfb_content)
        if jrfb_bytes > jrfb_max_bytes then
            give back {ok: no, text: "", message: "input '" + jrfb_path + "' is larger than " + to_text(jrfb_max_bytes) + " bytes", too_large: yes}
        end
        if jrfb_bytes is not jrfb_pre.size then
            give back {ok: no, text: "", message: "cannot read '" + jrfb_path + "': file size changed during read", too_large: no}
        end
        give back {ok: yes, text: jrfb_content, message: "", too_large: no}
    end

    export all
end
