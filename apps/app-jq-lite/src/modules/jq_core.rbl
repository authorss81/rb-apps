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
    constant MAX_JSON_DEPTH to 128
    constant MAX_VALUE_CHARS to 16777216
    constant MAX_INPUT_BYTES to 16777216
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
            while yes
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
            while yes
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
        set jss_raw to bytes.from_text(jss_text)
        set jss_byte to jq_byte_offset(jss_text, jss_index)
        set jss_scan to jq_scan_string_bytes(jss_text, jss_raw, jss_byte, jss_index)
        give back {ok: jss_scan.ok, next: jss_scan.char_next, message: jss_scan.message}
    end
    to jq_scan_number(jsn_text, jsn_index)
        import jq_core
        if not is_text(jsn_text) then
            give back {ok: no, next: jsn_index, message: "number input must be text"}
        end
        set jsn_raw to bytes.from_text(jsn_text)
        set jsn_byte to jq_byte_offset(jsn_text, jsn_index)
        set jsn_scan to jq_scan_number_bytes(jsn_raw, jsn_byte, jsn_index)
        give back {ok: jsn_scan.ok, next: jsn_scan.char_next, message: jsn_scan.message}
    end
    to jq_scan_value(jsv_text, jsv_index, jsv_depth)
        import jq_core
        if not is_text(jsv_text) then
            give back {ok: no, next: jsv_index, message: "JSON input must be text"}
        end
        set jsv_raw to bytes.from_text(jsv_text)
        set jsv_byte to jq_byte_offset(jsv_text, jsv_index)
        set jsv_scan to jq_scan_value_bytes(jsv_text, jsv_raw, jsv_byte, jsv_index, jsv_depth)
        if jsv_scan.ok is yes then
            give back {ok: yes, next: jsv_scan.char_next, kind: jsv_scan.kind, message: ""}
        end
        give back {ok: no, next: jsv_scan.char_next, message: jsv_scan.message}
    end
    to jq_parse_json_trusted(jpt_text, jpt_base)
        if not is_text(jpt_text) then
            give back {ok: no, value: nothing, message: "JSON input must be text", offset: jpt_base, next: 0}
        end
        if length(jpt_text) > MAX_VALUE_CHARS then
            give back {ok: no, value: nothing, message: "JSON value is larger than " + to_text(MAX_VALUE_CHARS) + " characters", offset: jpt_base, next: 0}
        end
        set jpt_parsed to nothing
        try
            set jpt_parsed to json.parse(jpt_text)
        catch error of Error jpt_problem
            give back {ok: no, value: nothing, message: "invalid JSON: " + jq_clean_problem(jpt_problem.message), offset: jpt_base, next: 0}
        end
        give back {ok: yes, value: jpt_parsed, message: "", offset: jpt_base, next: length(jpt_text)}
    end
    to jq_parse_json_value(jpv_text, jpv_base)
        if not is_text(jpv_text) then
            give back {ok: no, value: nothing, message: "JSON input must be text", offset: jpv_base, next: 0}
        end
        if length(jpv_text) > MAX_VALUE_CHARS then
            give back {ok: no, value: nothing, message: "JSON value is larger than " + to_text(MAX_VALUE_CHARS) + " characters", offset: jpv_base, next: 0}
        end
        set jpv_raw to bytes.from_text(jpv_text)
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
        set jps_raw to bytes.from_text(jps_text)
        set jps_i to 0
        set jps_byte to 0
        set jps_line to 1
        set jps_column to 1
        set jps_records to []
        set jps_values to []
        set jps_errors to []
        set jps_index to 0
        while jps_i < length(jps_text)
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
