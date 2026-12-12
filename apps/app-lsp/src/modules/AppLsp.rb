// app-lsp: a stdio JSON-RPC Language Server Protocol prototype for Redblue.
//
// The server keeps an in-memory copy of every open document and answers the
// lifecycle requests an editor sends.  It publishes lightweight diagnostics
// (unterminated strings, unbalanced delimiters, and unbalanced blocks) and a
// document outline (modules, objects, functions, constants, and tests).
//
// LSP frames use a Content-Length header followed by a JSON body.  The Redblue
// standard library exposes only line-oriented input, so the live daemon expects
// each frame to be newline-terminated.  The pure in-memory codec used by the
// tests understands ordinary LSP framing without that restriction.
module AppLsp

    constant SERVER_NAME to "app-lsp"
    constant SERVER_VERSION to "0.1.0"

    constant KIND_MODULE to 2
    constant KIND_CLASS to 5
    constant KIND_METHOD to 6
    constant KIND_FUNCTION to 12
    constant KIND_CONSTANT to 14

    constant SEVERITY_ERROR to 1

    constant WORD_CHARS to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"

    constant STATE_FORMAT to "app-lsp-state"
    constant STATE_VERSION to 1
    constant BACKUP_SUFFIX to ".bak"
    constant MAX_STATE_BYTES to 8388608
    constant MAX_FRAME_BYTES to 8388608
    constant MAX_PENDING_REQUESTS to 256
    constant MAX_CANCELLED_REQUESTS to 256
    constant MAX_COMPLETIONS to 100

    constant ERROR_PARSE to -32700
    constant ERROR_INVALID_REQUEST to -32600
    constant ERROR_METHOD_NOT_FOUND to -32601
    constant ERROR_INVALID_PARAMS to -32602
    constant ERROR_REQUEST_CANCELLED to -32800

    // ---- guarded value helpers ---------------------------------------------
    //
    // Redblue evaluates both sides of `and`/`or`, so guards must be nested
    // instead of written as `not is_text(x) or trim(x) is ""`.  These helpers
    // keep every public entry point safe when a caller supplies nothing, a
    // number, or a malformed record.

    to htext_present(htp_value)
        if not is_text(htp_value) then
            give back no
        end
        if trim(htp_value) is "" then
            give back no
        end
        give back yes
    end

    to hnumber_at_least(hna_value, hna_minimum)
        if not is_number(hna_value) then
            give back no
        end
        if hna_value < hna_minimum then
            give back no
        end
        give back yes
    end

    to hvalid_id(hvi_value)
        if is_text(hvi_value) then
            give back yes
        end
        if is_number(hvi_value) then
            give back yes
        end
        give back no
    end

    // Redblue list indices and byte counts must be whole numbers.  LSP
    // positions arrive as JSON numbers, so a malicious or buggy client can
    // send 1.5 and every helper that slices by position has to reject it
    // instead of reaching a runtime `take`/index error.
    to hwhole_number(hwn_value)
        if not is_number(hwn_value) then
            give back no
        end
        if floor(hwn_value) is not hwn_value then
            give back no
        end
        give back yes
    end

    // Counters are monotonic non-negative integers.  A hand-edited snapshot
    // (or a foreign format) may carry negatives or fractions; sanitise them so
    // summaries and subsequent increments stay meaningful.
    to hcount_clean(hcc_value)
        if not is_number(hcc_value) then
            give back 0
        end
        if hcc_value < 0 then
            give back 0
        end
        give back floor(hcc_value)
    end

    // ---- small text helpers -------------------------------------------------

    to char_at(cch_value, cch_index)
        if not is_text(cch_value) then
            give back ""
        end
        if hwhole_number(cch_index) is no then
            give back ""
        end
        if cch_index < 0 or cch_index >= length(cch_value) then
            give back ""
        end
        give back text.slice(cch_value, cch_index, 1)
    end

    to is_word_char(iwc_value)
        if not is_text(iwc_value) then
            give back no
        end
        if length(iwc_value) is not 1 then
            give back no
        end
        give back text.index_of(WORD_CHARS, iwc_value) is not nothing
    end

    to strip_cr(scr_line)
        if not is_text(scr_line) then
            give back ""
        end
        if ends_with(scr_line, "\r") then
            give back text.slice(scr_line, 0, length(scr_line) - 1)
        end
        give back scr_line
    end

    to first_word(fw_value)
        if not is_text(fw_value) then
            give back ""
        end
        set fw_i to 0
        while fw_i < length(fw_value) and is_word_char(char_at(fw_value, fw_i)) is no
            set fw_i to fw_i + 1
        end
        set fw_start to fw_i
        while fw_i < length(fw_value) and is_word_char(char_at(fw_value, fw_i)) is yes
            set fw_i to fw_i + 1
        end
        give back text.slice(fw_value, fw_start, fw_i - fw_start)
    end

    to word_after(waf_line, waf_prefix)
        if not is_text(waf_line) or not is_text(waf_prefix) then
            give back {text: "", col: 0}
        end
        set waf_pos to text.index_of(waf_line, waf_prefix)
        if waf_pos is nothing then
            give back {text: "", col: 0}
        end
        set waf_i to waf_pos + length(waf_prefix)
        while waf_i < length(waf_line)
            set waf_ch to char_at(waf_line, waf_i)
            if waf_ch is " " or waf_ch is "\t" then
                set waf_i to waf_i + 1
            else
                break
            end
        end
        set waf_start to waf_i
        while waf_i < length(waf_line) and is_word_char(char_at(waf_line, waf_i)) is yes
            set waf_i to waf_i + 1
        end
        give back {text: text.slice(waf_line, waf_start, waf_i - waf_start), col: waf_start}
    end

    to find_word(fwd_text, fwd_word)
        if not is_text(fwd_text) or not is_text(fwd_word) then
            give back nothing
        end
        if length(fwd_word) is 0 then
            give back nothing
        end
        set fwd_offset to 0
        set fwd_limit to length(fwd_text) - length(fwd_word)
        while fwd_offset <= fwd_limit
            set fwd_rest to text.slice(fwd_text, fwd_offset, length(fwd_text) - fwd_offset)
            set fwd_rel to text.index_of(fwd_rest, fwd_word)
            if fwd_rel is nothing then
                break
            end
            set fwd_pos to fwd_offset + fwd_rel
            set fwd_before to ""
            if fwd_pos > 0 then
                set fwd_before to char_at(fwd_text, fwd_pos - 1)
            end
            set fwd_after to ""
            if fwd_pos + length(fwd_word) < length(fwd_text) then
                set fwd_after to char_at(fwd_text, fwd_pos + length(fwd_word))
            end
            if is_word_char(fwd_before) is no and is_word_char(fwd_after) is no then
                give back fwd_pos
            end
            set fwd_offset to fwd_pos + length(fwd_word)
        end
        give back nothing
    end

    to count_word(cwd_text, cwd_word)
        if not is_text(cwd_text) or not is_text(cwd_word) then
            give back 0
        end
        if length(cwd_word) is 0 then
            give back 0
        end
        set cwd_count to 0
        set cwd_offset to 0
        set cwd_limit to length(cwd_text) - length(cwd_word)
        while cwd_offset <= cwd_limit
            set cwd_rest to text.slice(cwd_text, cwd_offset, length(cwd_text) - cwd_offset)
            set cwd_rel to text.index_of(cwd_rest, cwd_word)
            if cwd_rel is nothing then
                break
            end
            set cwd_pos to cwd_offset + cwd_rel
            set cwd_before to ""
            if cwd_pos > 0 then
                set cwd_before to char_at(cwd_text, cwd_pos - 1)
            end
            set cwd_after to ""
            if cwd_pos + length(cwd_word) < length(cwd_text) then
                set cwd_after to char_at(cwd_text, cwd_pos + length(cwd_word))
            end
            if is_word_char(cwd_before) is no and is_word_char(cwd_after) is no then
                set cwd_count to cwd_count + 1
            end
            set cwd_offset to cwd_pos + length(cwd_word)
        end
        give back cwd_count
    end

    // Replace string contents and line comments with spaces while keeping the
    // original column positions.  The returned string still contains the quote
    // characters so delimiter scanning never sees text inside a literal.
    to clean_line(cln_line)
        if not is_text(cln_line) then
            give back {clean: "", string_error: no, string_col: 0}
        end
        set cln_out to ""
        set cln_i to 0
        set cln_in_string to no
        set cln_escaped to no
        set cln_string_col to 0
        while cln_i < length(cln_line)
            set cln_ch to char_at(cln_line, cln_i)
            if cln_in_string is yes then
                if cln_escaped is yes then
                    set cln_out to cln_out + " "
                    set cln_escaped to no
                else if cln_ch is "\\" then
                    set cln_out to cln_out + " "
                    set cln_escaped to yes
                else if cln_ch is "\"" then
                    set cln_out to cln_out + "\""
                    set cln_in_string to no
                else
                    set cln_out to cln_out + " "
                end
            else if cln_ch is "\"" then
                set cln_out to cln_out + "\""
                set cln_in_string to yes
                set cln_string_col to cln_i
            else if cln_ch is "/" and cln_i + 1 < length(cln_line) and char_at(cln_line, cln_i + 1) is "/" then
                set cln_out to cln_out + " "
                set cln_i to cln_i + 1
                while cln_i < length(cln_line)
                    set cln_out to cln_out + " "
                    set cln_i to cln_i + 1
                end
                break
            else
                set cln_out to cln_out + cln_ch
            end
            set cln_i to cln_i + 1
        end
        give back {clean: cln_out, string_error: cln_in_string, string_col: cln_string_col}
    end

    to string_after(str_line, str_start)
        if not is_text(str_line) or not is_number(str_start) then
            give back {found: no, text: "", col: 0}
        end
        set str_i to str_start
        while str_i < length(str_line)
            if char_at(str_line, str_i) is "\"" then
                break
            end
            set str_i to str_i + 1
        end
        if str_i >= length(str_line) then
            give back {found: no, text: "", col: 0}
        end
        set str_open to str_i
        set str_i to str_i + 1
        set str_value to ""
        set str_escaped to no
        while str_i < length(str_line)
            set str_ch to char_at(str_line, str_i)
            if str_escaped is yes then
                set str_value to str_value + str_ch
                set str_escaped to no
            else if str_ch is "\\" then
                set str_escaped to yes
            else if str_ch is "\"" then
                give back {found: yes, text: str_value, col: str_open + 1}
            else
                set str_value to str_value + str_ch
            end
            set str_i to str_i + 1
        end
        give back {found: no, text: str_value, col: str_open + 1}
    end

    // ---- spans, diagnostics, and symbols ------------------------------------

    to make_span(msp_line, msp_start, msp_end_line, msp_end_char)
        set msp_start_position to {line: msp_line, character: msp_start}
        set msp_end_position to {line: msp_end_line, character: msp_end_char}
        give back collections.namedtuple(["start", "end"], [msp_start_position, msp_end_position])
    end

    to add_diagnostic(adi_list, adi_line, adi_start, adi_end, adi_severity, adi_message)
        set adi_out to []
        if is_list(adi_list) then
            set adi_out to adi_list
        end
        set adi_safe_line to hcount_clean(adi_line)
        set adi_safe_start to hcount_clean(adi_start)
        set adi_safe_end to hcount_clean(adi_end)
        if adi_safe_end < adi_safe_start then
            set adi_safe_end to adi_safe_start
        end
        set adi_item to {range: make_span(adi_safe_line, adi_safe_start, adi_safe_line, adi_safe_end), severity: adi_severity, source: SERVER_NAME, message: adi_message}
        give back push(adi_out, adi_item)
    end

    to make_symbol(msy_name, msy_detail, msy_kind, msy_line, msy_line_length, msy_name_col)
        set msy_clean_name to ""
        if is_text(msy_name) then
            set msy_clean_name to msy_name
        end
        if msy_clean_name is "" then
            set msy_clean_name to "(anonymous)"
        end
        // A caller (or a corrupted symbol cache) may supply a fractional,
        // negative, or non-numeric line/column.  Clamp before any comparison
        // so a malformed symbol can never raise while an outline is built.
        set msy_safe_line to hcount_clean(msy_line)
        set msy_safe_length to hcount_clean(msy_line_length)
        set msy_sel_start to hcount_clean(msy_name_col)
        if msy_sel_start > msy_safe_length then
            set msy_sel_start to msy_safe_length
        end
        set msy_sel_end to msy_sel_start + length(msy_clean_name)
        if msy_sel_end > msy_safe_length then
            set msy_sel_end to msy_safe_length
        end
        give back {name: msy_clean_name, detail: msy_detail, kind: msy_kind, range: make_span(msy_safe_line, 0, msy_safe_line, msy_safe_length), selectionRange: make_span(msy_safe_line, msy_sel_start, msy_safe_line, msy_sel_end)}
    end

    to delimiters_match(dma_open, dma_close)
        if dma_open is "(" and dma_close is ")" then
            give back yes
        end
        if dma_open is "[" and dma_close is "]" then
            give back yes
        end
        if dma_open is "{" and dma_close is "}" then
            give back yes
        end
        give back no
    end

    // ---- source analysis ----------------------------------------------------

    to analyze_source(ans_text)
        if not is_text(ans_text) then
            give back {diagnostics: [], symbols: []}
        end
        set ans_lines to text.split(ans_text, "\n")
        set ans_diagnostics to []
        set ans_symbols to []
        set ans_blocks to []
        set ans_delims to []
        set ans_index to 0
        while ans_index < length(ans_lines)
            set ans_line to ans_lines[ans_index]
            set ans_line_length to length(ans_line)
            set ans_clean_info to clean_line(ans_line)
            set ans_clean to ans_clean_info.clean

            if ans_clean_info.string_error is yes then
                set ans_string_end to ans_line_length
                if ans_string_end <= ans_clean_info.string_col then
                    set ans_string_end to ans_clean_info.string_col + 1
                end
                set ans_diagnostics to add_diagnostic(ans_diagnostics, ans_index, ans_clean_info.string_col, ans_string_end, SEVERITY_ERROR, "Unterminated string literal.")
            end

            set ans_col to 0
            while ans_col < length(ans_clean)
                set ans_char to char_at(ans_clean, ans_col)
                if ans_char is "(" or ans_char is "[" or ans_char is "{" then
                    set ans_delims to push(ans_delims, {open: ans_char, line: ans_index, col: ans_col})
                else if ans_char is ")" or ans_char is "]" or ans_char is "}" then
                    if length(ans_delims) is 0 then
                        set ans_diagnostics to add_diagnostic(ans_diagnostics, ans_index, ans_col, ans_col + 1, SEVERITY_ERROR, "Unmatched closing delimiter '" + ans_char + "'.")
                    else
                        set ans_top to ans_delims[length(ans_delims) - 1]
                        if delimiters_match(ans_top.open, ans_char) is no then
                            set ans_diagnostics to add_diagnostic(ans_diagnostics, ans_index, ans_col, ans_col + 1, SEVERITY_ERROR, "Mismatched closing delimiter '" + ans_char + "'; expected the partner of '" + ans_top.open + "'.")
                        end
                        set ans_delims to take(ans_delims, length(ans_delims) - 1)
                    end
                end
                set ans_col to ans_col + 1
            end

            set ans_trimmed to trim(ans_clean)
            set ans_word to first_word(ans_trimmed)
            set ans_word_col to 0
            if ans_word is not "" then
                set ans_word_col to text.index_of(ans_clean, ans_word)
                if ans_word_col is nothing then
                    set ans_word_col to 0
                end
            end

            if ans_word is "module" then
                set ans_named to word_after(ans_line, "module")
                set ans_symbols to push(ans_symbols, make_symbol(ans_named.text, "module", KIND_MODULE, ans_index, ans_line_length, ans_named.col))
                set ans_blocks to push(ans_blocks, {kind: "module", line: ans_index, col: ans_word_col})
            else if ans_word is "object" then
                set ans_named to word_after(ans_line, "object")
                set ans_symbols to push(ans_symbols, make_symbol(ans_named.text, "object", KIND_CLASS, ans_index, ans_line_length, ans_named.col))
                set ans_blocks to push(ans_blocks, {kind: "object", line: ans_index, col: ans_word_col})
            else if ans_word is "to" then
                set ans_named to word_after(ans_line, "to")
                set ans_kind to KIND_FUNCTION
                for each ans_block in ans_blocks
                    if ans_block.kind is "object" then
                        set ans_kind to KIND_METHOD
                    end
                end
                set ans_symbols to push(ans_symbols, make_symbol(ans_named.text, "function", ans_kind, ans_index, ans_line_length, ans_named.col))
                set ans_blocks to push(ans_blocks, {kind: "to", line: ans_index, col: ans_word_col})
            else if ans_word is "test" then
                set ans_test_name to string_after(ans_line, 0)
                set ans_display_name to ans_test_name.text
                if ans_display_name is "" then
                    set ans_display_name to "test"
                end
                set ans_symbols to push(ans_symbols, make_symbol(ans_display_name, "test", KIND_FUNCTION, ans_index, ans_line_length, ans_test_name.col))
                set ans_blocks to push(ans_blocks, {kind: "test", line: ans_index, col: ans_word_col})
            else if ans_word is "constant" then
                set ans_named to word_after(ans_line, "constant")
                set ans_symbols to push(ans_symbols, make_symbol(ans_named.text, "constant", KIND_CONSTANT, ans_index, ans_line_length, ans_named.col))
            else if ans_word is "if" or ans_word is "unless" or ans_word is "while" or ans_word is "until" or ans_word is "for" or ans_word is "repeat" or ans_word is "try" then
                set ans_blocks to push(ans_blocks, {kind: ans_word, line: ans_index, col: ans_word_col})
            end

            set ans_end_count to count_word(ans_clean, "end")
            set ans_end_index to 0
            while ans_end_index < ans_end_count
                if length(ans_blocks) is 0 then
                    set ans_end_col to find_word(ans_clean, "end")
                    if ans_end_col is nothing then
                        set ans_end_col to 0
                    end
                    set ans_diagnostics to add_diagnostic(ans_diagnostics, ans_index, ans_end_col, ans_end_col + 3, SEVERITY_ERROR, "Unexpected 'end' with no open block.")
                else
                    set ans_blocks to take(ans_blocks, length(ans_blocks) - 1)
                end
                set ans_end_index to ans_end_index + 1
            end

            set ans_index to ans_index + 1
        end

        for each ans_left in ans_delims
            set ans_diagnostics to add_diagnostic(ans_diagnostics, ans_left.line, ans_left.col, ans_left.col + 1, SEVERITY_ERROR, "Unclosed delimiter '" + ans_left.open + "'.")
        end
        for each ans_open in ans_blocks
            set ans_diagnostics to add_diagnostic(ans_diagnostics, ans_open.line, ans_open.col, ans_open.col + length(ans_open.kind), SEVERITY_ERROR, "Unclosed '" + ans_open.kind + "' block; expected 'end'.")
        end

        give back {diagnostics: ans_diagnostics, symbols: ans_symbols}
    end

    to diagnostics_for(dgf_text)
        give back analyze_source(dgf_text).diagnostics
    end

    to outline_for(olf_text)
        give back analyze_source(olf_text).symbols
    end

    // ---- JSON-RPC framing ---------------------------------------------------

    to byte_length(btl_text)
        if not is_text(btl_text) then
            give back 0
        end
        give back length(bytes_from_text(btl_text))
    end

    to take_bytes(tkb_text, tkb_count)
        if not is_text(tkb_text) then
            give back ""
        end
        if hwhole_number(tkb_count) is no then
            give back ""
        end
        set tkb_bytes to bytes_from_text(tkb_text)
        set tkb_size to tkb_count
        if tkb_size < 0 then
            set tkb_size to 0
        end
        if tkb_size > length(tkb_bytes) then
            set tkb_size to length(tkb_bytes)
        end
        give back bytes_text(take(tkb_bytes, tkb_size))
    end

    to find_header_end(fhe_text, fhe_from)
        if not is_text(fhe_text) or hwhole_number(fhe_from) is no then
            give back {found: no, index: 0, width: 0}
        end
        if fhe_from < 0 then
            give back {found: no, index: 0, width: 0}
        end
        if fhe_from >= length(fhe_text) then
            give back {found: no, index: fhe_from, width: 0}
        end
        set fhe_rest to text.slice(fhe_text, fhe_from, length(fhe_text) - fhe_from)
        set fhe_crlf to text.index_of(fhe_rest, "\r\n\r\n")
        set fhe_lf to text.index_of(fhe_rest, "\n\n")
        set fhe_pos to nothing
        set fhe_width to 0
        if fhe_crlf is not nothing then
            set fhe_pos to fhe_crlf
            set fhe_width to 4
        end
        if fhe_lf is not nothing then
            if fhe_pos is nothing then
                set fhe_pos to fhe_lf
                set fhe_width to 2
            else if fhe_lf < fhe_pos then
                set fhe_pos to fhe_lf
                set fhe_width to 2
            end
        end
        if fhe_pos is nothing then
            give back {found: no, index: fhe_from, width: 0}
        end
        give back {found: yes, index: fhe_from + fhe_pos, width: fhe_width}
    end

    to parse_content_length(pcl_headers)
        if not is_list(pcl_headers) then
            give back nothing
        end
        set pcl_value to nothing
        for each pcl_line in pcl_headers
            set pcl_clean to trim(strip_cr(pcl_line))
            set pcl_colon to text.index_of(pcl_clean, ":")
            if pcl_colon is not nothing then
                set pcl_name to trim(text.slice(pcl_clean, 0, pcl_colon))
                if lowercase(pcl_name) is "content-length" then
                    set pcl_raw to trim(text.slice(pcl_clean, pcl_colon + 1, length(pcl_clean) - pcl_colon - 1))
                    if regex.is_match(pcl_raw, "^[0-9]+$") is no then
                        give back nothing
                    end
                    set pcl_number to nothing
                    try
                        set pcl_number to to_number(pcl_raw)
                    catch error
                        set pcl_number to nothing
                    end
                    if not is_number(pcl_number) then
                        give back nothing
                    end
                    if pcl_number < 0 then
                        give back nothing
                    end
                    set pcl_parsed to floor(pcl_number)
                    if pcl_value is not nothing and pcl_value is not pcl_parsed then
                        give back nothing
                    end
                    set pcl_value to pcl_parsed
                end
            end
        end
        give back pcl_value
    end

    to parse_frames(pfs_text)
        set pfs_bodies to []
        if not is_text(pfs_text) then
            give back pfs_bodies
        end
        set pfs_pos to 0
        while pfs_pos < length(pfs_text)
            while pfs_pos < length(pfs_text) and (char_at(pfs_text, pfs_pos) is "\r" or char_at(pfs_text, pfs_pos) is "\n")
                set pfs_pos to pfs_pos + 1
            end
            if pfs_pos >= length(pfs_text) then
                break
            end
            set pfs_head to find_header_end(pfs_text, pfs_pos)
            if pfs_head.found is no then
                break
            end
            set pfs_header_text to text.slice(pfs_text, pfs_pos, pfs_head.index - pfs_pos)
            set pfs_headers to text.split(pfs_header_text, "\n")
            set pfs_length to parse_content_length(pfs_headers)
            if pfs_length is nothing then
                break
            end
            set pfs_body_start to pfs_head.index + pfs_head.width
            set pfs_remainder to text.slice(pfs_text, pfs_body_start, length(pfs_text) - pfs_body_start)
            set pfs_body to take_bytes(pfs_remainder, pfs_length)
            set pfs_bodies to push(pfs_bodies, pfs_body)
            set pfs_pos to pfs_body_start + length(pfs_body)
        end
        give back pfs_bodies
    end

    to frame_message(frm_message)
        set frm_body to json.stringify(frm_message)
        give back "Content-Length: " + to_text(byte_length(frm_body)) + "\r\n\r\n" + frm_body
    end

    to response_message(rsm_id, rsm_result)
        give back {jsonrpc: "2.0", id: rsm_id, result: rsm_result}
    end

    to error_message(erm_id, erm_code, erm_text)
        give back {jsonrpc: "2.0", id: erm_id, error: {code: erm_code, message: erm_text}}
    end

    to notification_message(ntm_method, ntm_params)
        give back {jsonrpc: "2.0", method: ntm_method, params: ntm_params}
    end

    to render_messages(rdm_messages)
        set rdm_output to ""
        if not is_list(rdm_messages) then
            give back rdm_output
        end
        for each rdm_message in rdm_messages
            set rdm_output to rdm_output + frame_message(rdm_message)
        end
        give back rdm_output
    end

    // ---- document store -----------------------------------------------------

    to new_state(nst_marker)
        give back {documents: [], initialized: no, shutdown: no, received: 0, pending: [], cancelled: [], cache: [], journal: [], stats: {requests: 0, notifications: 0, errors: 0, cancellations: 0, persisted: 0, recovered: 0, rejected: 0, restarted: 0}}
    end

    // ---- immutable state helpers -------------------------------------------

    to hrecord_get(hrg_record, hrg_name, hrg_fallback)
        if not is_record(hrg_record) then
            give back hrg_fallback
        end
        for each hrg_key in keys(hrg_record)
            if hrg_key is hrg_name then
                set hrg_found to collections.field(hrg_record, hrg_key)
                if hrg_found is not nothing then
                    give back hrg_found
                end
                give back hrg_fallback
            end
        end
        give back hrg_fallback
    end

    to hstats_ensure(hse_stats)
        set hse_out to {requests: 0, notifications: 0, errors: 0, cancellations: 0, persisted: 0, recovered: 0, rejected: 0, restarted: 0}
        if not is_record(hse_stats) then
            give back hse_out
        end
        set hse_out.requests to hcount_clean(hrecord_get(hse_stats, "requests", 0))
        set hse_out.notifications to hcount_clean(hrecord_get(hse_stats, "notifications", 0))
        set hse_out.errors to hcount_clean(hrecord_get(hse_stats, "errors", 0))
        set hse_out.cancellations to hcount_clean(hrecord_get(hse_stats, "cancellations", 0))
        set hse_out.persisted to hcount_clean(hrecord_get(hse_stats, "persisted", 0))
        set hse_out.recovered to hcount_clean(hrecord_get(hse_stats, "recovered", 0))
        set hse_out.rejected to hcount_clean(hrecord_get(hse_stats, "rejected", 0))
        set hse_out.restarted to hcount_clean(hrecord_get(hse_stats, "restarted", 0))
        give back hse_out
    end

    to hstats_bump(hsb_stats, hsb_name, hsb_amount)
        set hsb_out to hstats_ensure(hsb_stats)
        // Amounts are usually +/-1, but a defensive caller may pass a fraction
        // or a non-number.  Keep whole deltas (including the negative rollback
        // used by persistence) and ignore anything that cannot be added.
        set hsb_delta to 0
        if is_number(hsb_amount) then
            set hsb_delta to floor(hsb_amount)
        end
        if hsb_name is "requests" then
            set hsb_out.requests to hsb_out.requests + hsb_delta
        else if hsb_name is "notifications" then
            set hsb_out.notifications to hsb_out.notifications + hsb_delta
        else if hsb_name is "errors" then
            set hsb_out.errors to hsb_out.errors + hsb_delta
        else if hsb_name is "cancellations" then
            set hsb_out.cancellations to hsb_out.cancellations + hsb_delta
        else if hsb_name is "persisted" then
            set hsb_out.persisted to hsb_out.persisted + hsb_delta
        else if hsb_name is "recovered" then
            set hsb_out.recovered to hsb_out.recovered + hsb_delta
        else if hsb_name is "rejected" then
            set hsb_out.rejected to hsb_out.rejected + hsb_delta
        else if hsb_name is "restarted" then
            set hsb_out.restarted to hsb_out.restarted + hsb_delta
        end
        give back hsb_out
    end

    to hstate_ensure(hsn_state)
        set hsn_documents to []
        set hsn_initialized to no
        set hsn_shutdown to no
        set hsn_received to 0
        set hsn_pending to []
        set hsn_cancelled to []
        set hsn_cache to []
        set hsn_journal to []
        set hsn_stats to hstats_ensure(nothing)
        if is_record(hsn_state) then
            set hsn_documents to hrecord_get(hsn_state, "documents", [])
            set hsn_pending to hrecord_get(hsn_state, "pending", [])
            set hsn_cancelled to hrecord_get(hsn_state, "cancelled", [])
            set hsn_cache to hrecord_get(hsn_state, "cache", [])
            set hsn_journal to hrecord_get(hsn_state, "journal", [])
            set hsn_stats to hstats_ensure(hrecord_get(hsn_state, "stats", nothing))
            if hrecord_get(hsn_state, "initialized", no) is yes then
                set hsn_initialized to yes
            end
            if hrecord_get(hsn_state, "shutdown", no) is yes then
                set hsn_shutdown to yes
            end
            set hsn_received to hrecord_get(hsn_state, "received", 0)
        end
        if not is_list(hsn_documents) then
            set hsn_documents to []
        end
        if not is_list(hsn_pending) then
            set hsn_pending to []
        end
        if not is_list(hsn_cancelled) then
            set hsn_cancelled to []
        end
        if not is_list(hsn_cache) then
            set hsn_cache to []
        end
        if not is_list(hsn_journal) then
            set hsn_journal to []
        end
        if not is_number(hsn_received) then
            set hsn_received to 0
        end
        set hsn_received to hcount_clean(hsn_received)
        give back {documents: hsn_documents, initialized: hsn_initialized, shutdown: hsn_shutdown, received: hsn_received, pending: hsn_pending, cancelled: hsn_cancelled, cache: hsn_cache, journal: hsn_journal, stats: hsn_stats}
    end

    to hstate_clone(hsc_state)
        give back hstate_ensure(hsc_state)
    end

    // Record that a persisted snapshot has been adopted by a fresh process.
    // Daemon and replay restore paths call this so the `restarted` counter is
    // accurate even though ordinary loads (for example `--state-info`) do not
    // imply a restart.
    to mark_restarted(rst_state)
        set rst_next to hstate_clone(rst_state)
        set rst_next.stats to hstats_bump(rst_next.stats, "restarted", 1)
        give back rst_next
    end

    to hid_key(hik_id)
        if hik_id is nothing then
            give back "nothing"
        end
        if is_number(hik_id) then
            give back "number:" + to_text(hik_id)
        end
        if is_text(hik_id) then
            give back "string:" + hik_id
        end
        give back "other:" + to_text(hik_id)
    end

    to id_key(idk_id)
        give back hid_key(idk_id)
    end

    to hlist_remove_text(hlr_items, hlr_value)
        set hlr_out to []
        if not is_list(hlr_items) then
            give back hlr_out
        end
        for each hlr_item in hlr_items
            if hlr_item is not hlr_value then
                set hlr_out to push(hlr_out, hlr_item)
            end
        end
        give back hlr_out
    end

    // Cancellation keys accumulate until a matching request is handled.  A
    // client (or a foreign snapshot) can therefore name arbitrarily many ids
    // that never arrive, so the set has to be bounded or it eventually bloats
    // every snapshot.  Keep the most recent keys, matching the way a bounded
    // scheduler favours recent work, and drop non-text/duplicate entries.
    to hcancelled_trim(hct_items)
        set hct_unique to []
        if not is_list(hct_items) then
            give back hct_unique
        end
        for each hct_item in hct_items
            if is_text(hct_item) then
                set hct_found to no
                for each hct_existing in hct_unique
                    if hct_existing is hct_item then
                        set hct_found to yes
                    end
                end
                if hct_found is no then
                    set hct_unique to push(hct_unique, hct_item)
                end
            end
        end
        if length(hct_unique) <= MAX_CANCELLED_REQUESTS then
            give back hct_unique
        end
        set hct_start to length(hct_unique) - MAX_CANCELLED_REQUESTS
        set hct_result to []
        set hct_index to hct_start
        while hct_index < length(hct_unique)
            set hct_result to push(hct_result, hct_unique[hct_index])
            set hct_index to hct_index + 1
        end
        give back hct_result
    end

    to hcancelled_has(hch_state, hch_id)
        set hch_key to hid_key(hch_id)
        for each hch_item in hstate_ensure(hch_state).cancelled
            if hch_item is hch_key then
                give back yes
            end
        end
        give back no
    end

    to hcancelled_add(hca_state, hca_id)
        set hca_next to hstate_clone(hca_state)
        set hca_key to hid_key(hca_id)
        set hca_found to no
        for each hca_item in hca_next.cancelled
            if hca_item is hca_key then
                set hca_found to yes
            end
        end
        if hca_found is no then
            set hca_next.cancelled to hcancelled_trim(push(hca_next.cancelled, hca_key))
            set hca_next.stats to hstats_bump(hca_next.stats, "cancellations", 1)
        end
        give back hca_next
    end

    to hcancelled_remove(hcr_state, hcr_id)
        set hcr_next to hstate_clone(hcr_state)
        set hcr_next.cancelled to hlist_remove_text(hcr_next.cancelled, hid_key(hcr_id))
        give back hcr_next
    end

    to find_document(fdc_documents, fdc_uri)
        if not is_list(fdc_documents) then
            give back nothing
        end
        for each fdc_document in fdc_documents
            if is_record(fdc_document) then
                if hrecord_get(fdc_document, "uri", nothing) is fdc_uri then
                    give back fdc_document
                end
            end
        end
        give back nothing
    end

    to put_document(pdc_documents, pdc_document)
        set pdc_result to []
        if not is_record(pdc_document) then
            if is_list(pdc_documents) then
                give back pdc_documents
            end
            give back pdc_result
        end
        if not is_list(pdc_documents) then
            give back push(pdc_result, pdc_document)
        end
        for each pdc_existing in pdc_documents
            if is_record(pdc_existing) then
                if hrecord_get(pdc_existing, "uri", nothing) is not hrecord_get(pdc_document, "uri", nothing) then
                    set pdc_result to push(pdc_result, pdc_existing)
                end
            end
        end
        give back push(pdc_result, pdc_document)
    end

    to remove_document(rmd_documents, rmd_uri)
        set rmd_result to []
        if not is_list(rmd_documents) then
            give back rmd_result
        end
        for each rmd_existing in rmd_documents
            if is_record(rmd_existing) then
                if hrecord_get(rmd_existing, "uri", nothing) is not rmd_uri then
                    set rmd_result to push(rmd_result, rmd_existing)
                end
            end
        end
        give back rmd_result
    end

    to offset_for_position(ofp_text, ofp_line, ofp_character)
        if not is_text(ofp_text) then
            give back 0
        end
        if hwhole_number(ofp_line) is no or hwhole_number(ofp_character) is no then
            give back 0
        end
        if ofp_line < 0 or ofp_character < 0 then
            give back 0
        end
        set ofp_lines to text.split(ofp_text, "\n")
        set ofp_index to 0
        set ofp_offset to 0
        while ofp_index < ofp_line and ofp_index < length(ofp_lines)
            set ofp_offset to ofp_offset + length(ofp_lines[ofp_index]) + 1
            set ofp_index to ofp_index + 1
        end
        if ofp_index >= length(ofp_lines) then
            give back length(ofp_text)
        end
        set ofp_char to ofp_character
        if ofp_char > length(ofp_lines[ofp_index]) then
            set ofp_char to length(ofp_lines[ofp_index])
        end
        give back ofp_offset + ofp_char
    end

    to apply_edit(ape_text, ape_range, ape_new_text)
        if not is_text(ape_text) then
            if is_text(ape_new_text) then
                give back ape_new_text
            end
            give back ""
        end
        if not is_record(ape_range) then
            if is_text(ape_new_text) then
                give back ape_new_text
            end
            give back ape_text
        end
        set ape_start_range to hrecord_get(ape_range, "start", nothing)
        set ape_end_range to hrecord_get(ape_range, "end", nothing)
        if not is_record(ape_start_range) or not is_record(ape_end_range) then
            if is_text(ape_new_text) then
                give back ape_new_text
            end
            give back ape_text
        end
        set ape_replacement to ""
        if is_text(ape_new_text) then
            set ape_replacement to ape_new_text
        end
        set ape_start to offset_for_position(ape_text, hrecord_get(ape_start_range, "line", nothing), hrecord_get(ape_start_range, "character", nothing))
        set ape_end to offset_for_position(ape_text, hrecord_get(ape_end_range, "line", nothing), hrecord_get(ape_end_range, "character", nothing))
        if ape_end < ape_start then
            set ape_end to ape_start
        end
        set ape_before to text.slice(ape_text, 0, ape_start)
        set ape_after to text.slice(ape_text, ape_end, length(ape_text) - ape_end)
        give back ape_before + ape_replacement + ape_after
    end

    // ---- LSP notifications --------------------------------------------------

    to publish_notification(pbn_uri, pbn_diagnostics, pbn_version)
        set pbn_params to {uri: pbn_uri, diagnostics: pbn_diagnostics}
        if is_number(pbn_version) then
            set pbn_params to {uri: pbn_uri, diagnostics: pbn_diagnostics, version: pbn_version}
        end
        give back notification_message("textDocument/publishDiagnostics", pbn_params)
    end

    // ---- LSP request handlers ----------------------------------------------

    to initialize_result(ini_params)
        give back {capabilities: {textDocumentSync: {openClose: yes, change: 1, save: {includeText: yes}}, documentSymbolProvider: yes, definitionProvider: yes, referencesProvider: yes, documentHighlightProvider: yes, completionProvider: {resolveProvider: no, triggerCharacters: []}, hoverProvider: yes}, serverInfo: {name: SERVER_NAME, version: SERVER_VERSION}}
    end

    to open_document(opd_state, opd_params)
        if not is_record(opd_params) then
            give back {ok: no, state: opd_state, notification: nothing}
        end
        if not is_record(opd_params.textDocument) then
            give back {ok: no, state: opd_state, notification: nothing}
        end
        set opd_document to opd_params.textDocument
        if not is_text(opd_document.uri) then
            give back {ok: no, state: opd_state, notification: nothing}
        end
        set opd_text to ""
        if is_text(opd_document.text) then
            set opd_text to opd_document.text
        end
        set opd_version to nothing
        if is_number(opd_document.version) then
            set opd_version to opd_document.version
        end
        set opd_language to ""
        if is_text(opd_document.languageId) then
            set opd_language to opd_document.languageId
        end
        set opd_entry to {uri: opd_document.uri, text: opd_text, version: opd_version, language_id: opd_language}
        set opd_next to hstate_clone(opd_state)
        set opd_next.documents to put_document(opd_next.documents, opd_entry)
        give back {ok: yes, state: opd_next, notification: publish_notification(opd_document.uri, diagnostics_for(opd_text), opd_version)}
    end

    to change_document(chd_state, chd_params)
        if not is_record(chd_params) then
            give back {ok: no, state: chd_state, notification: nothing}
        end
        if not is_record(chd_params.textDocument) then
            give back {ok: no, state: chd_state, notification: nothing}
        end
        set chd_document to chd_params.textDocument
        if not is_text(chd_document.uri) then
            give back {ok: no, state: chd_state, notification: nothing}
        end
        set chd_existing to find_document(chd_state.documents, chd_document.uri)
        if chd_existing is nothing then
            give back {ok: no, state: chd_state, notification: nothing}
        end
        set chd_incoming_version to hrecord_get(chd_document, "version", nothing)
        set chd_existing_version to hrecord_get(chd_existing, "version", nothing)
        if is_number(chd_incoming_version) and is_number(chd_existing_version) then
            if chd_incoming_version < chd_existing_version then
                set chd_stale_next to hstate_clone(chd_state)
                give back {ok: yes, state: chd_stale_next, notification: publish_notification(chd_document.uri, diagnostics_for(chd_existing.text), chd_existing_version), stale: yes}
            end
        end
        set chd_text to chd_existing.text
        if is_list(chd_params.contentChanges) then
            for each chd_change in chd_params.contentChanges
                if is_record(chd_change) then
                    if is_text(chd_change.text) then
                        if is_record(chd_change.range) then
                            set chd_text to apply_edit(chd_text, chd_change.range, chd_change.text)
                        else
                            set chd_text to chd_change.text
                        end
                    end
                end
            end
        end
        set chd_version to chd_existing.version
        if is_number(chd_document.version) then
            set chd_version to chd_document.version
        end
        set chd_entry to {uri: chd_document.uri, text: chd_text, version: chd_version, language_id: chd_existing.language_id}
        set chd_next to hstate_clone(chd_state)
        set chd_next.documents to put_document(chd_next.documents, chd_entry)
        give back {ok: yes, state: chd_next, notification: publish_notification(chd_document.uri, diagnostics_for(chd_text), chd_version)}
    end

    to save_document(svd_state, svd_params)
        if not is_record(svd_params) then
            give back {ok: no, state: svd_state, notification: nothing}
        end
        if not is_record(svd_params.textDocument) then
            give back {ok: no, state: svd_state, notification: nothing}
        end
        set svd_document to svd_params.textDocument
        if not is_text(svd_document.uri) then
            give back {ok: no, state: svd_state, notification: nothing}
        end
        set svd_existing to find_document(svd_state.documents, svd_document.uri)
        if svd_existing is nothing then
            give back {ok: no, state: svd_state, notification: nothing}
        end
        set svd_text to svd_existing.text
        if is_text(svd_params.text) then
            set svd_text to svd_params.text
        end
        set svd_version to svd_existing.version
        if is_number(svd_document.version) then
            set svd_version to svd_document.version
        end
        set svd_entry to {uri: svd_document.uri, text: svd_text, version: svd_version, language_id: svd_existing.language_id}
        set svd_next to hstate_clone(svd_state)
        set svd_next.documents to put_document(svd_next.documents, svd_entry)
        give back {ok: yes, state: svd_next, notification: publish_notification(svd_document.uri, diagnostics_for(svd_text), svd_version)}
    end

    to close_document(cld_state, cld_params)
        if not is_record(cld_params) then
            give back {ok: no, state: cld_state, notification: nothing}
        end
        if not is_record(cld_params.textDocument) then
            give back {ok: no, state: cld_state, notification: nothing}
        end
        set cld_document to cld_params.textDocument
        if not is_text(cld_document.uri) then
            give back {ok: no, state: cld_state, notification: nothing}
        end
        set cld_next to hstate_clone(cld_state)
        set cld_next.documents to remove_document(cld_next.documents, cld_document.uri)
        give back {ok: yes, state: cld_next, notification: publish_notification(cld_document.uri, [], nothing)}
    end

    to symbols_result(syr_state, syr_params)
        set syr_safe to hstate_ensure(syr_state)
        if is_record(syr_params) then
            if is_record(syr_params.textDocument) then
                if is_text(syr_params.textDocument.uri) then
                    set syr_document to find_document(syr_safe.documents, syr_params.textDocument.uri)
                    if syr_document is not nothing then
                        give back outline_for(syr_document.text)
                    end
                end
            end
        end
        give back []
    end

    to workspace_symbols_result(wsr_state, wsr_params)
        set wsr_query to ""
        if is_record(wsr_params) then
            if is_text(wsr_params.query) then
                set wsr_query to lowercase(wsr_params.query)
            end
        end
        set wsr_result to []
        set wsr_safe to hstate_ensure(wsr_state)
        for each wsr_document in wsr_safe.documents
            set wsr_uri to hrecord_get(wsr_document, "uri", "")
            for each wsr_symbol in outline_for(hrecord_get(wsr_document, "text", ""))
                if wsr_query is "" or contains(lowercase(wsr_symbol.name), wsr_query) then
                    set wsr_entry to {name: wsr_symbol.name, kind: wsr_symbol.kind, detail: wsr_symbol.detail, location: {uri: wsr_uri, range: wsr_symbol.range}, range: wsr_symbol.range, selectionRange: wsr_symbol.selectionRange}
                    set wsr_result to push(wsr_result, wsr_entry)
                end
            end
        end
        give back wsr_result
    end

    // ---- durable state snapshots -------------------------------------------

    to htext_or(hto_value, hto_fallback)
        if is_text(hto_value) then
            give back hto_value
        end
        give back hto_fallback
    end

    to hread_text(hrd_path)
        if not is_text(hrd_path) then
            give back {ok: no, text: "", message: "no path given"}
        end
        if trim(hrd_path) is "" then
            give back {ok: no, text: "", message: "no path given"}
        end
        if files.exists(hrd_path) is no then
            give back {ok: no, text: "", message: "file not found: " + hrd_path}
        end
        set hrd_text to ""
        try
            set hrd_text to files.read(hrd_path)
        catch error of Error hrd_problem
            give back {ok: no, text: "", message: hrd_problem.message}
        end
        give back {ok: yes, text: hrd_text, message: ""}
    end

    to hremove_quiet(hrq_path)
        if not is_text(hrq_path) then
            give back no
        end
        try
            if files.exists(hrq_path) is yes then
                files.delete(hrq_path)
            end
        catch error
            give back no
        end
        give back yes
    end

    to hunique_temp(hut_base, hut_tag)
        if htext_present(hut_base) is no then
            give back ""
        end
        if not is_text(hut_tag) then
            set hut_tag to "tmp"
        end
        set hut_now to time.now()
        set hut_stamp to to_text(hut_now.seconds) + "." + to_text(hut_now.nanoseconds) + "." + to_text(random())
        set hut_candidate to hut_base + "." + hut_tag + "." + hut_stamp
        set hut_tries to 0
        while files.exists(hut_candidate) is yes and hut_tries < 100
            set hut_tries to hut_tries + 1
            set hut_candidate to hut_base + "." + hut_tag + "." + hut_stamp + "." + to_text(hut_tries)
        end
        if files.exists(hut_candidate) is yes then
            give back ""
        end
        give back hut_candidate
    end

    to hatomic_write(haw_path, haw_text)
        if htext_present(haw_path) is no then
            give back {ok: no, message: "no path given"}
        end
        if not is_text(haw_text) then
            give back {ok: no, message: "content is not text"}
        end
        set haw_temporary to hunique_temp(haw_path, "tmp")
        if haw_temporary is "" then
            give back {ok: no, message: "cannot choose a temporary path for " + haw_path}
        end
        try
            files.write(haw_temporary, haw_text)
            files.rename(haw_temporary, haw_path)
        catch error of Error haw_problem
            hremove_quiet(haw_temporary)
            give back {ok: no, message: "cannot write " + haw_path + ": " + haw_problem.message}
        end
        give back {ok: yes, message: ""}
    end

    to hstate_payload(hsp_state)
        set hsp_next to hstate_ensure(hsp_state)
        give back {documents: hsp_next.documents, initialized: hsp_next.initialized, shutdown: hsp_next.shutdown, received: hsp_next.received, pending: hsp_next.pending, cancelled: hsp_next.cancelled, stats: hsp_next.stats}
    end

    to hstate_payload_text(hpt_state)
        give back json.stringify(hstate_payload(hpt_state))
    end

    to hstate_checksum(hsc_state)
        give back hash_sha256(hstate_payload_text(hsc_state))
    end

    to hstate_snapshot(hss_state)
        set hss_payload to hstate_payload(hss_state)
        set hss_body to json.stringify(hss_payload)
        give back {format: STATE_FORMAT, version: STATE_VERSION, server: SERVER_NAME, server_version: SERVER_VERSION, saved_at: time.now().seconds, checksum: hash_sha256(hss_body), body: hss_body}
    end

    to hstate_text(hst_state)
        give back json.stringify(hstate_snapshot(hst_state)) + "\n"
    end

    // Persisted cancellation keys are plain strings such as "number:7" or
    // "string:abc".  Only text entries are meaningful; duplicates and foreign
    // value types are dropped so a hand-edited snapshot cannot poison dispatch.
    to hstate_restore_cancelled(hrc_items)
        if not is_list(hrc_items) then
            give back []
        end
        give back hcancelled_trim(hrc_items)
    end

    // Rebuild queued requests from a snapshot.  The id key and sequence number
    // are recomputed instead of trusted, invalid entries are ignored, duplicate
    // ids are collapsed, and the existing queue bound is enforced.
    to hstate_restore_pending(hpx_items)
        set hpx_result to []
        if not is_list(hpx_items) then
            give back hpx_result
        end
        for each hpx_item in hpx_items
            if length(hpx_result) >= MAX_PENDING_REQUESTS then
                break
            end
            if is_record(hpx_item) then
                set hpx_id to hrecord_get(hpx_item, "id", nothing)
                set hpx_method to hrecord_get(hpx_item, "method", nothing)
                if hvalid_id(hpx_id) is yes and is_text(hpx_method) then
                    set hpx_key to hid_key(hpx_id)
                    set hpx_duplicate to no
                    for each hpx_existing in hpx_result
                        if hrecord_get(hpx_existing, "id_key", "") is hpx_key then
                            set hpx_duplicate to yes
                        end
                    end
                    if hpx_duplicate is no then
                        set hpx_result to push(hpx_result, {id: hpx_id, id_key: hpx_key, method: hpx_method, params: hrecord_get(hpx_item, "params", nothing), seq: length(hpx_result)})
                    end
                end
            end
        end
        give back hpx_result
    end

    to hstate_restore_payload(hrp_payload)
        set hrp_documents to []
        set hrp_raw_documents to hrecord_get(hrp_payload, "documents", [])
        if is_list(hrp_raw_documents) then
            for each hrp_document in hrp_raw_documents
                if is_record(hrp_document) and is_text(hrecord_get(hrp_document, "uri", nothing)) then
                    set hrp_text to htext_or(hrecord_get(hrp_document, "text", ""), "")
                    set hrp_version to hrecord_get(hrp_document, "version", nothing)
                    if not is_number(hrp_version) then
                        set hrp_version to nothing
                    end
                    set hrp_language to htext_or(hrecord_get(hrp_document, "language_id", ""), "")
                    if hrp_language is "" then
                        set hrp_language to htext_or(hrecord_get(hrp_document, "languageId", ""), "")
                    end
                    // Duplicate URIs can only come from a hand-edited snapshot;
                    // last-wins matches put_document so lookup, outlines, and
                    // references never double-count one document.
                    set hrp_documents to put_document(hrp_documents, {uri: hrecord_get(hrp_document, "uri", ""), text: hrp_text, version: hrp_version, language_id: hrp_language})
                end
            end
        end
        set hrp_state to new_state(0)
        set hrp_state.documents to hrp_documents
        if hrecord_get(hrp_payload, "initialized", no) is yes then
            set hrp_state.initialized to yes
        end
        if hrecord_get(hrp_payload, "shutdown", no) is yes then
            set hrp_state.shutdown to yes
        end
        set hrp_received to hrecord_get(hrp_payload, "received", 0)
        set hrp_state.received to hcount_clean(hrp_received)
        set hrp_state.stats to hstats_ensure(hrecord_get(hrp_payload, "stats", nothing))
        set hrp_state.pending to hstate_restore_pending(hrecord_get(hrp_payload, "pending", []))
        set hrp_state.cancelled to hstate_restore_cancelled(hrecord_get(hrp_payload, "cancelled", []))
        give back hrp_state
    end

    to hstate_parse_text(hpt_text)
        if not is_text(hpt_text) then
            give back {ok: no, state: new_state(0), version: 0, message: "state text is not text"}
        end
        if trim(hpt_text) is "" then
            give back {ok: no, state: new_state(0), version: 0, message: "state file is empty"}
        end
        if byte_length(hpt_text) > MAX_STATE_BYTES then
            give back {ok: no, state: new_state(0), version: 0, message: "state file exceeds the 8 MiB limit"}
        end
        set hpt_envelope to nothing
        try
            set hpt_envelope to json.parse(hpt_text)
        catch error of Error hpt_problem
            give back {ok: no, state: new_state(0), version: 0, message: "cannot parse state JSON: " + hpt_problem.message}
        end
        if not is_record(hpt_envelope) then
            give back {ok: no, state: new_state(0), version: 0, message: "state envelope is not a JSON object"}
        end
        if hrecord_get(hpt_envelope, "format", "") is not STATE_FORMAT then
            give back {ok: no, state: new_state(0), version: 0, message: "unsupported state format"}
        end
        set hpt_version to hrecord_get(hpt_envelope, "version", 0)
        if hpt_version is not STATE_VERSION then
            give back {ok: no, state: new_state(0), version: 0, message: "unsupported state version: " + to_text(hpt_version)}
        end
        set hpt_body to hrecord_get(hpt_envelope, "body", nothing)
        set hpt_checksum to hrecord_get(hpt_envelope, "checksum", nothing)
        if not is_text(hpt_body) or not is_text(hpt_checksum) then
            give back {ok: no, state: new_state(0), version: 0, message: "state envelope is missing its checksum or body"}
        end
        if hash_sha256(hpt_body) is not hpt_checksum then
            give back {ok: no, state: new_state(0), version: 0, message: "state checksum does not match its body"}
        end
        set hpt_payload to nothing
        try
            set hpt_payload to json.parse(hpt_body)
        catch error of Error hpt_body_problem
            give back {ok: no, state: new_state(0), version: 0, message: "cannot parse state body: " + hpt_body_problem.message}
        end
        if not is_record(hpt_payload) then
            give back {ok: no, state: new_state(0), version: 0, message: "state body is not a JSON object"}
        end
        give back {ok: yes, state: hstate_restore_payload(hpt_payload), version: hpt_version, checksum: hpt_checksum, message: ""}
    end

    to hstate_load(hsl_path)
        if htext_present(hsl_path) is no then
            give back {ok: no, state: new_state(0), recovered: no, source: "", path: hsl_path, version: 0, checksum: "", message: "no state path given"}
        end
        set hsl_primary to hread_text(hsl_path)
        set hsl_primary_message to ""
        if hsl_primary.ok is yes then
            set hsl_parsed to hstate_parse_text(hsl_primary.text)
            if hsl_parsed.ok is yes then
                give back {ok: yes, state: hsl_parsed.state, recovered: no, source: hsl_path, path: hsl_path, version: hsl_parsed.version, checksum: hsl_parsed.checksum, message: ""}
            end
            set hsl_primary_message to hsl_parsed.message
        else
            set hsl_primary_message to hsl_primary.message
        end

        set hsl_backup_path to hsl_path + BACKUP_SUFFIX
        set hsl_backup to hread_text(hsl_backup_path)
        if hsl_backup.ok is no then
            give back {ok: no, state: new_state(0), recovered: no, source: "", path: hsl_path, version: 0, checksum: "", message: "cannot load state: " + hsl_primary_message}
        end
        set hsl_backup_parsed to hstate_parse_text(hsl_backup.text)
        if hsl_backup_parsed.ok is no then
            give back {ok: no, state: new_state(0), recovered: no, source: "", path: hsl_path, version: 0, checksum: "", message: "primary state is invalid (" + hsl_primary_message + ") and backup is invalid (" + hsl_backup_parsed.message + ")"}
        end
        set hsl_restore to hatomic_write(hsl_path, hsl_backup.text)
        set hsl_note to "recovered from backup"
        if hsl_restore.ok is no then
            set hsl_note to "recovered from backup in memory; could not rewrite primary: " + hsl_restore.message
        end
        set hsl_recovered_state to hsl_backup_parsed.state
        set hsl_recovered_state.stats to hstats_bump(hsl_recovered_state.stats, "recovered", 1)
        give back {ok: yes, state: hsl_recovered_state, recovered: yes, source: hsl_backup_path, path: hsl_path, version: hsl_backup_parsed.version, checksum: hsl_backup_parsed.checksum, message: hsl_note}
    end

    to hstate_save(hsv_path, hsv_state)
        if htext_present(hsv_path) is no then
            give back {ok: no, path: hsv_path, bytes: 0, checksum: "", backed_up: no, message: "no state path given"}
        end
        set hsv_snapshot to hstate_snapshot(hsv_state)
        set hsv_text to json.stringify(hsv_snapshot) + "\n"
        if byte_length(hsv_text) > MAX_STATE_BYTES then
            give back {ok: no, path: hsv_path, bytes: 0, checksum: hsv_snapshot.checksum, backed_up: no, message: "state snapshot exceeds the 8 MiB limit"}
        end
        set hsv_existing to hread_text(hsv_path)
        set hsv_backed_up to no
        set hsv_backup_message to ""
        if hsv_existing.ok is yes then
            set hsv_existing_parsed to hstate_parse_text(hsv_existing.text)
            if hsv_existing_parsed.ok is yes then
                set hsv_backup to hatomic_write(hsv_path + BACKUP_SUFFIX, hsv_existing.text)
                if hsv_backup.ok is yes then
                    set hsv_backed_up to yes
                else
                    set hsv_backup_message to hsv_backup.message
                end
            end
        end
        set hsv_write to hatomic_write(hsv_path, hsv_text)
        if hsv_write.ok is no then
            give back {ok: no, path: hsv_path, bytes: 0, checksum: hsv_snapshot.checksum, backed_up: hsv_backed_up, message: hsv_write.message}
        end
        give back {ok: yes, path: hsv_path, bytes: byte_length(hsv_text), checksum: hsv_snapshot.checksum, backed_up: hsv_backed_up, message: hsv_backup_message}
    end

    to save_state(svs_path, svs_state)
        give back hstate_save(svs_path, svs_state)
    end

    to load_state(lds_path)
        give back hstate_load(lds_path)
    end

    to state_info(sta_path)
        set sta_loaded to hstate_load(sta_path)
        if sta_loaded.ok is no then
            give back {ok: no, path: sta_path, documents: 0, pending: 0, cancelled: 0, received: 0, initialized: no, shutdown: no, recovered: no, stats: hstats_ensure(nothing), message: sta_loaded.message}
        end
        give back {ok: yes, path: sta_path, documents: length(sta_loaded.state.documents), pending: length(sta_loaded.state.pending), cancelled: length(sta_loaded.state.cancelled), received: sta_loaded.state.received, initialized: sta_loaded.state.initialized, shutdown: sta_loaded.state.shutdown, recovered: sta_loaded.recovered, checksum: sta_loaded.checksum, stats: sta_loaded.state.stats, message: sta_loaded.message}
    end

    // Optimistic concurrency for snapshots: a caller reads a checksum, then
    // asks to write only if nobody else replaced the file in the meantime.

    to hstate_disk_checksum(hdc_path)
        if htext_present(hdc_path) is no then
            give back {ok: no, exists: no, checksum: "", message: "no state path given"}
        end
        if files.exists(hdc_path) is no then
            give back {ok: yes, exists: no, checksum: "", message: "state file is absent"}
        end
        set hdc_read to hread_text(hdc_path)
        if hdc_read.ok is no then
            give back {ok: no, exists: yes, checksum: "", message: hdc_read.message}
        end
        set hdc_parsed to hstate_parse_text(hdc_read.text)
        if hdc_parsed.ok is no then
            give back {ok: no, exists: yes, checksum: "", message: hdc_parsed.message}
        end
        give back {ok: yes, exists: yes, checksum: hdc_parsed.checksum, message: ""}
    end

    to hstate_save_checked(hscp_path, hscp_state, hscp_expected)
        if htext_present(hscp_path) is no then
            give back {ok: no, conflict: no, path: hscp_path, checksum: "", backed_up: no, message: "no state path given"}
        end
        set hscp_expected_value to ""
        if is_text(hscp_expected) then
            set hscp_expected_value to hscp_expected
        else if hscp_expected is not nothing then
            give back {ok: no, conflict: no, path: hscp_path, checksum: "", backed_up: no, message: "expected checksum must be text"}
        end
        set hscp_disk to hstate_disk_checksum(hscp_path)
        if hscp_disk.ok is no then
            give back {ok: no, conflict: yes, path: hscp_path, checksum: "", backed_up: no, message: "cannot verify the current state: " + hscp_disk.message}
        end
        if hscp_disk.checksum is not hscp_expected_value then
            give back {ok: no, conflict: yes, path: hscp_path, checksum: hscp_disk.checksum, backed_up: no, message: "state changed on disk; expected checksum " + hscp_expected_value}
        end
        set hscp_saved to hstate_save(hscp_path, hscp_state)
        if hscp_saved.ok is no then
            give back {ok: no, conflict: no, path: hscp_path, checksum: hscp_saved.checksum, backed_up: hscp_saved.backed_up, message: hscp_saved.message}
        end
        give back {ok: yes, conflict: no, path: hscp_path, checksum: hscp_saved.checksum, backed_up: hscp_saved.backed_up, message: hscp_saved.message}
    end

    to save_state_checked(ssc_path, ssc_state, ssc_expected)
        give back hstate_save_checked(ssc_path, ssc_state, ssc_expected)
    end

    to state_disk_checksum(sdc_path)
        give back hstate_disk_checksum(sdc_path)
    end

    // ---- lossless frame diagnostics ----------------------------------------

    // Locate the next Content-Length header token so a malformed frame can
    // resynchronize.  Header names are case-insensitive and may have optional
    // horizontal whitespace before the colon, matching the main
    // Content-Length parser.
    to hfind_header_token(fht_text, fht_from)
        if not is_text(fht_text) then
            give back nothing
        end
        if hwhole_number(fht_from) is no then
            give back nothing
        end
        set fht_start to fht_from
        if fht_start < 0 then
            set fht_start to 0
        end
        if fht_start >= length(fht_text) then
            give back nothing
        end
        set fht_lower to lowercase(fht_text)
        set fht_needle to "content-length"
        set fht_search to fht_start
        while fht_search < length(fht_lower)
            set fht_rest to text.slice(fht_lower, fht_search, length(fht_lower) - fht_search)
            set fht_rel to text.index_of(fht_rest, fht_needle)
            if fht_rel is nothing then
                give back nothing
            end
            set fht_token to fht_search + fht_rel
            set fht_after to fht_token + length(fht_needle)
            while fht_after < length(fht_lower) and (char_at(fht_lower, fht_after) is " " or char_at(fht_lower, fht_after) is "\t")
                set fht_after to fht_after + 1
            end
            if fht_after < length(fht_lower) and char_at(fht_lower, fht_after) is ":" then
                give back fht_token
            end
            set fht_search to fht_token + length(fht_needle)
        end
        give back nothing
    end

    to parse_frames_report(prt_text, prt_max_bytes)
        set prt_bodies to []
        set prt_errors to []
        if not is_text(prt_text) then
            return {bodies: prt_bodies, errors: prt_errors}
        end
        set prt_max to prt_max_bytes
        if hnumber_at_least(prt_max, 1) is no then
            set prt_max to MAX_FRAME_BYTES
        end
        set prt_pos to 0
        while prt_pos < length(prt_text)
            while prt_pos < length(prt_text) and (char_at(prt_text, prt_pos) is "\r" or char_at(prt_text, prt_pos) is "\n")
                set prt_pos to prt_pos + 1
            end
            if prt_pos < length(prt_text) then
                set prt_head to find_header_end(prt_text, prt_pos)
                if prt_head.found is no then
                    set prt_errors to push(prt_errors, {kind: "incomplete-headers", offset: prt_pos, message: "frame headers ended without a blank line"})
                    set prt_pos to length(prt_text)
                else
                    set prt_header_text to text.slice(prt_text, prt_pos, prt_head.index - prt_pos)
                    set prt_headers to text.split(prt_header_text, "\n")
                    set prt_length to parse_content_length(prt_headers)
                    if prt_length is nothing then
                        set prt_errors to push(prt_errors, {kind: "missing-content-length", offset: prt_pos, message: "frame is missing a valid Content-Length header"})
                        set prt_resync to hfind_header_token(prt_text, prt_pos + 1)
                        if prt_resync is nothing then
                            set prt_pos to length(prt_text)
                        else
                            set prt_pos to prt_resync
                        end
                    else if prt_length > prt_max then
                        set prt_errors to push(prt_errors, {kind: "frame-too-large", offset: prt_pos, length: prt_length, max: prt_max, message: "frame body exceeds the configured byte limit"})
                        set prt_resync to hfind_header_token(prt_text, prt_pos + 1)
                        if prt_resync is nothing then
                            set prt_pos to length(prt_text)
                        else
                            set prt_pos to prt_resync
                        end
                    else
                        set prt_body_start to prt_head.index + prt_head.width
                        set prt_remainder to text.slice(prt_text, prt_body_start, length(prt_text) - prt_body_start)
                        set prt_available to byte_length(prt_remainder)
                        if prt_available < prt_length then
                            set prt_errors to push(prt_errors, {kind: "truncated-body", offset: prt_pos, expected: prt_length, actual: prt_available, message: "frame body is shorter than Content-Length"})
                            set prt_pos to length(prt_text)
                        else
                            set prt_body to take_bytes(prt_remainder, prt_length)
                            set prt_bodies to push(prt_bodies, prt_body)
                            set prt_pos to prt_body_start + length(prt_body)
                        end
                    end
                end
            end
        end
        give back {bodies: prt_bodies, errors: prt_errors}
    end

    // ---- cooperative request queue -----------------------------------------

    to queue_request(qrq_state, qrq_message)
        if not is_record(qrq_message) or not is_text(hrecord_get(qrq_message, "method", nothing)) then
            give back {ok: no, state: hstate_clone(qrq_state), entry: nothing, message: "request must contain a method"}
        end
        set qrq_id to hrecord_get(qrq_message, "id", nothing)
        if qrq_id is nothing then
            give back {ok: no, state: hstate_clone(qrq_state), entry: nothing, message: "only requests with ids can be queued"}
        end
        if hvalid_id(qrq_id) is no then
            give back {ok: no, state: hstate_clone(qrq_state), entry: nothing, message: "request id must be a string or number"}
        end
        set qrq_next to hstate_clone(qrq_state)
        if length(qrq_next.pending) >= MAX_PENDING_REQUESTS then
            set qrq_next.stats to hstats_bump(qrq_next.stats, "rejected", 1)
            give back {ok: no, state: qrq_next, entry: nothing, message: "request queue is full"}
        end
        set qrq_key to hid_key(qrq_id)
        for each qrq_pending in qrq_next.pending
            if hrecord_get(qrq_pending, "id_key", "") is qrq_key then
                set qrq_next.stats to hstats_bump(qrq_next.stats, "rejected", 1)
                give back {ok: no, state: qrq_next, entry: nothing, message: "duplicate pending request id"}
            end
        end
        set qrq_entry to {id: qrq_id, id_key: qrq_key, method: hrecord_get(qrq_message, "method", ""), params: hrecord_get(qrq_message, "params", nothing), seq: length(qrq_next.pending)}
        set qrq_next.pending to push(qrq_next.pending, qrq_entry)
        give back {ok: yes, state: qrq_next, entry: qrq_entry, message: ""}
    end

    to cancel_request(cnr_state, cnr_id)
        if cnr_id is nothing then
            give back {ok: no, state: hstate_clone(cnr_state), message: "cancel request needs an id"}
        end
        if hvalid_id(cnr_id) is no then
            give back {ok: no, state: hstate_clone(cnr_state), message: "cancel request id must be a string or number"}
        end
        give back {ok: yes, state: hcancelled_add(cnr_state, cnr_id), message: ""}
    end

    // ---- navigation helpers ------------------------------------------------

    to word_at_position(wap_text, wap_line, wap_character)
        if not is_text(wap_text) then
            give back ""
        end
        if hwhole_number(wap_line) is no or hwhole_number(wap_character) is no then
            give back ""
        end
        if wap_line < 0 or wap_character < 0 then
            give back ""
        end
        set wap_lines to text.split(wap_text, "\n")
        if wap_line >= length(wap_lines) then
            give back ""
        end
        set wap_source to wap_lines[wap_line]
        set wap_index to wap_character
        if wap_index > length(wap_source) then
            set wap_index to length(wap_source)
        end
        if wap_index is length(wap_source) and wap_index > 0 then
            set wap_index to wap_index - 1
        end
        if wap_index >= length(wap_source) or is_word_char(char_at(wap_source, wap_index)) is no then
            if wap_index > 0 and is_word_char(char_at(wap_source, wap_index - 1)) is yes then
                set wap_index to wap_index - 1
            else if wap_index < length(wap_source) and is_word_char(char_at(wap_source, wap_index)) is yes then
                set wap_index to wap_index
            else if wap_index + 1 < length(wap_source) and is_word_char(char_at(wap_source, wap_index + 1)) is yes then
                set wap_index to wap_index + 1
            else
                give back ""
            end
        end
        set wap_start to wap_index
        while wap_start > 0 and is_word_char(char_at(wap_source, wap_start - 1)) is yes
            set wap_start to wap_start - 1
        end
        set wap_end to wap_index
        while wap_end < length(wap_source) and is_word_char(char_at(wap_source, wap_end)) is yes
            set wap_end to wap_end + 1
        end
        give back text.slice(wap_source, wap_start, wap_end - wap_start)
    end

    to definition_result(dfr_state, dfr_params)
        if not is_record(dfr_params) then
            give back []
        end
        set dfr_document_info to hrecord_get(dfr_params, "textDocument", nothing)
        set dfr_position to hrecord_get(dfr_params, "position", nothing)
        if not is_record(dfr_document_info) or not is_record(dfr_position) then
            give back []
        end
        set dfr_uri to hrecord_get(dfr_document_info, "uri", nothing)
        if not is_text(dfr_uri) then
            give back []
        end
        set dfr_document to find_document(hstate_ensure(dfr_state).documents, dfr_uri)
        if dfr_document is nothing then
            give back []
        end
        set dfr_word to word_at_position(dfr_document.text, hrecord_get(dfr_position, "line", -1), hrecord_get(dfr_position, "character", -1))
        if dfr_word is "" then
            give back []
        end
        set dfr_result to []
        for each dfr_open in hstate_ensure(dfr_state).documents
            for each dfr_symbol in outline_for(dfr_open.text)
                if dfr_symbol.name is dfr_word then
                    set dfr_result to push(dfr_result, {uri: dfr_open.uri, range: dfr_symbol.range})
                end
            end
        end
        give back dfr_result
    end

    to completion_result(cpr_state, cpr_params)
        if not is_record(cpr_params) then
            give back []
        end
        set cpr_document_info to hrecord_get(cpr_params, "textDocument", nothing)
        set cpr_position to hrecord_get(cpr_params, "position", nothing)
        if not is_record(cpr_document_info) or not is_record(cpr_position) then
            give back []
        end
        set cpr_uri to hrecord_get(cpr_document_info, "uri", nothing)
        if not is_text(cpr_uri) then
            give back []
        end
        set cpr_document to find_document(hstate_ensure(cpr_state).documents, cpr_uri)
        if cpr_document is nothing then
            give back []
        end
        set cpr_prefix to lowercase(word_at_position(cpr_document.text, hrecord_get(cpr_position, "line", -1), hrecord_get(cpr_position, "character", -1)))
        set cpr_result to []
        for each cpr_symbol in outline_for(cpr_document.text)
            set cpr_name to hrecord_get(cpr_symbol, "name", "")
            if cpr_prefix is "" or starts_with(lowercase(cpr_name), cpr_prefix) then
                if length(cpr_result) < MAX_COMPLETIONS then
                    set cpr_result to push(cpr_result, {label: cpr_name, kind: hrecord_get(cpr_symbol, "kind", KIND_FUNCTION), detail: hrecord_get(cpr_symbol, "detail", "")})
                end
            end
        end
        give back cpr_result
    end

    to hword_occurrences(hwo_text, hwo_word)
        set hwo_result to []
        if not is_text(hwo_text) or not is_text(hwo_word) then
            give back hwo_result
        end
        if hwo_word is "" then
            give back hwo_result
        end
        set hwo_lines to text.split(hwo_text, "\n")
        set hwo_line_index to 0
        while hwo_line_index < length(hwo_lines)
            set hwo_clean to clean_line(hwo_lines[hwo_line_index]).clean
            set hwo_from to 0
            set hwo_limit to length(hwo_clean) - length(hwo_word)
            while hwo_from <= hwo_limit
                set hwo_rest to text.slice(hwo_clean, hwo_from, length(hwo_clean) - hwo_from)
                set hwo_rel to text.index_of(hwo_rest, hwo_word)
                if hwo_rel is nothing then
                    break
                end
                set hwo_pos to hwo_from + hwo_rel
                set hwo_before to ""
                if hwo_pos > 0 then
                    set hwo_before to char_at(hwo_clean, hwo_pos - 1)
                end
                set hwo_after to ""
                if hwo_pos + length(hwo_word) < length(hwo_clean) then
                    set hwo_after to char_at(hwo_clean, hwo_pos + length(hwo_word))
                end
                if is_word_char(hwo_before) is no and is_word_char(hwo_after) is no then
                    set hwo_result to push(hwo_result, {line: hwo_line_index, character: hwo_pos})
                end
                set hwo_from to hwo_pos + length(hwo_word)
            end
            set hwo_line_index to hwo_line_index + 1
        end
        give back hwo_result
    end

    to references_result(rfr_state, rfr_params)
        set rfr_result to []
        if not is_record(rfr_params) then
            give back rfr_result
        end
        set rfr_document_info to hrecord_get(rfr_params, "textDocument", nothing)
        set rfr_position to hrecord_get(rfr_params, "position", nothing)
        if not is_record(rfr_document_info) or not is_record(rfr_position) then
            give back rfr_result
        end
        set rfr_uri to hrecord_get(rfr_document_info, "uri", nothing)
        if not is_text(rfr_uri) then
            give back rfr_result
        end
        set rfr_safe to hstate_ensure(rfr_state)
        set rfr_document to find_document(rfr_safe.documents, rfr_uri)
        if rfr_document is nothing then
            give back rfr_result
        end
        set rfr_word to word_at_position(hrecord_get(rfr_document, "text", ""), hrecord_get(rfr_position, "line", -1), hrecord_get(rfr_position, "character", -1))
        if rfr_word is "" then
            give back rfr_result
        end
        set rfr_include to yes
        set rfr_context to hrecord_get(rfr_params, "context", nothing)
        if is_record(rfr_context) then
            if hrecord_get(rfr_context, "includeDeclaration", yes) is no then
                set rfr_include to no
            end
        end
        set rfr_declarations to []
        if rfr_include is no then
            for each rfr_open in rfr_safe.documents
                for each rfr_symbol in outline_for(hrecord_get(rfr_open, "text", ""))
                    if rfr_symbol.name is rfr_word then
                        set rfr_declarations to push(rfr_declarations, hrecord_get(rfr_open, "uri", "") + "|" + to_text(rfr_symbol.selectionRange.start.line) + ":" + to_text(rfr_symbol.selectionRange.start.character))
                    end
                end
            end
        end
        for each rfr_open in rfr_safe.documents
            for each rfr_occurrence in hword_occurrences(hrecord_get(rfr_open, "text", ""), rfr_word)
                set rfr_key to hrecord_get(rfr_open, "uri", "") + "|" + to_text(rfr_occurrence.line) + ":" + to_text(rfr_occurrence.character)
                set rfr_skip to no
                if rfr_include is no then
                    for each rfr_declaration in rfr_declarations
                        if rfr_declaration is rfr_key then
                            set rfr_skip to yes
                        end
                    end
                end
                if rfr_skip is no then
                    set rfr_result to push(rfr_result, {uri: hrecord_get(rfr_open, "uri", ""), range: make_span(rfr_occurrence.line, rfr_occurrence.character, rfr_occurrence.line, rfr_occurrence.character + length(rfr_word))})
                end
            end
        end
        give back rfr_result
    end

    to hover_result(hvr_state, hvr_params)
        if not is_record(hvr_params) then
            give back nothing
        end
        set hvr_document_info to hrecord_get(hvr_params, "textDocument", nothing)
        set hvr_position to hrecord_get(hvr_params, "position", nothing)
        if not is_record(hvr_document_info) or not is_record(hvr_position) then
            give back nothing
        end
        set hvr_uri to hrecord_get(hvr_document_info, "uri", nothing)
        if not is_text(hvr_uri) then
            give back nothing
        end
        set hvr_document to find_document(hstate_ensure(hvr_state).documents, hvr_uri)
        if hvr_document is nothing then
            give back nothing
        end
        set hvr_word to word_at_position(hvr_document.text, hrecord_get(hvr_position, "line", -1), hrecord_get(hvr_position, "character", -1))
        if hvr_word is "" then
            give back nothing
        end
        for each hvr_open in hstate_ensure(hvr_state).documents
            for each hvr_symbol in outline_for(hvr_open.text)
                if hvr_symbol.name is hvr_word then
                    give back {contents: {kind: "plaintext", value: hvr_symbol.detail + " " + hvr_symbol.name}}
                end
            end
        end
        give back nothing
    end

    // Highlight every whole-word occurrence of the identifier under the
    // cursor in the active document.  This mirrors the reference search but is
    // scoped to one document, as editors expect for textDocument/documentHighlight.
    to document_highlight_result(dhr_state, dhr_params)
        set dhr_result to []
        if not is_record(dhr_params) then
            give back dhr_result
        end
        set dhr_document_info to hrecord_get(dhr_params, "textDocument", nothing)
        set dhr_position to hrecord_get(dhr_params, "position", nothing)
        if not is_record(dhr_document_info) or not is_record(dhr_position) then
            give back dhr_result
        end
        set dhr_uri to hrecord_get(dhr_document_info, "uri", nothing)
        if not is_text(dhr_uri) then
            give back dhr_result
        end
        set dhr_document to find_document(hstate_ensure(dhr_state).documents, dhr_uri)
        if dhr_document is nothing then
            give back dhr_result
        end
        set dhr_text to hrecord_get(dhr_document, "text", "")
        set dhr_word to word_at_position(dhr_text, hrecord_get(dhr_position, "line", -1), hrecord_get(dhr_position, "character", -1))
        if dhr_word is "" then
            give back dhr_result
        end
        for each dhr_occurrence in hword_occurrences(dhr_text, dhr_word)
            set dhr_result to push(dhr_result, {range: make_span(dhr_occurrence.line, dhr_occurrence.character, dhr_occurrence.line, dhr_occurrence.character + length(dhr_word)), kind: 1})
        end
        give back dhr_result
    end

    // ---- JSON-RPC dispatch --------------------------------------------------

    to handle_request(hrq_state, hrq_message)
        set hrq_state to hstate_ensure(hrq_state)
        set hrq_method to htext_or(hrecord_get(hrq_message, "method", ""), "")
        set hrq_id to hrecord_get(hrq_message, "id", nothing)
        set hrq_params to hrecord_get(hrq_message, "params", nothing)
        set hrq_is_request to no
        if hrq_id is not nothing then
            set hrq_is_request to yes
        end
        set hrq_messages to []
        set hrq_next to hstate_clone(hrq_state)
        set hrq_exit to no

        // A cancellation request may legitimately reference its own id (or an
        // id that was cancelled earlier); it still deserves its JSON-RPC
        // acknowledgement instead of being short-circuited as the victim.
        if hrq_is_request is yes and hrq_method is not "$/cancelRequest" and hcancelled_has(hrq_state, hrq_id) is yes then
            set hrq_next to hcancelled_remove(hrq_next, hrq_id)
            set hrq_next.received to hrq_next.received + 1
            set hrq_next.stats to hstats_bump(hrq_next.stats, "requests", 1)
            set hrq_next.stats to hstats_bump(hrq_next.stats, "errors", 1)
            give back {state: hrq_next, messages: [error_message(hrq_id, ERROR_REQUEST_CANCELLED, "Request cancelled.")], exit: no}
        end

        if hrq_state.shutdown is yes and hrq_method is not "exit" and hrq_method is not "shutdown" then
            if hrq_is_request then
                set hrq_next.received to hrq_next.received + 1
                set hrq_next.stats to hstats_bump(hrq_next.stats, "requests", 1)
                set hrq_next.stats to hstats_bump(hrq_next.stats, "errors", 1)
                give back {state: hrq_next, messages: [error_message(hrq_id, ERROR_INVALID_REQUEST, "Invalid Request: server is shutting down.")], exit: no}
            end
            set hrq_next.received to hrq_next.received + 1
            set hrq_next.stats to hstats_bump(hrq_next.stats, "notifications", 1)
            give back {state: hrq_next, messages: [], exit: no}
        end

        if hrq_method is "initialize" then
            set hrq_next.initialized to yes
        else if hrq_method is "initialized" then
            set hrq_next.initialized to hrq_state.initialized
        else if hrq_method is "shutdown" then
            set hrq_next.shutdown to yes
            if hrq_is_request then
                set hrq_messages to push(hrq_messages, response_message(hrq_id, nothing))
            end
        else if hrq_method is "exit" then
            set hrq_exit to yes
        else if hrq_method is "textDocument/didOpen" then
            set hrq_opened to open_document(hrq_state, hrq_params)
            set hrq_next to hrq_opened.state
            if hrq_opened.ok is yes then
                set hrq_messages to push(hrq_messages, hrq_opened.notification)
            end
        else if hrq_method is "textDocument/didChange" then
            set hrq_changed to change_document(hrq_state, hrq_params)
            set hrq_next to hrq_changed.state
            if hrq_changed.ok is yes then
                set hrq_messages to push(hrq_messages, hrq_changed.notification)
            end
        else if hrq_method is "textDocument/didSave" then
            set hrq_saved to save_document(hrq_state, hrq_params)
            set hrq_next to hrq_saved.state
            if hrq_saved.ok is yes then
                set hrq_messages to push(hrq_messages, hrq_saved.notification)
            end
        else if hrq_method is "textDocument/didClose" then
            set hrq_closed to close_document(hrq_state, hrq_params)
            set hrq_next to hrq_closed.state
            if hrq_closed.ok is yes then
                set hrq_messages to push(hrq_messages, hrq_closed.notification)
            end
        else if hrq_method is "textDocument/documentSymbol" then
            if hrq_is_request then
                set hrq_messages to push(hrq_messages, response_message(hrq_id, symbols_result(hrq_state, hrq_params)))
            end
        else if hrq_method is "workspace/symbol" then
            if hrq_is_request then
                set hrq_messages to push(hrq_messages, response_message(hrq_id, workspace_symbols_result(hrq_state, hrq_params)))
            end
        else if hrq_method is "textDocument/definition" then
            if hrq_is_request then
                set hrq_messages to push(hrq_messages, response_message(hrq_id, definition_result(hrq_state, hrq_params)))
            end
        else if hrq_method is "textDocument/completion" then
            if hrq_is_request then
                set hrq_messages to push(hrq_messages, response_message(hrq_id, completion_result(hrq_state, hrq_params)))
            end
        else if hrq_method is "textDocument/references" then
            if hrq_is_request then
                set hrq_messages to push(hrq_messages, response_message(hrq_id, references_result(hrq_state, hrq_params)))
            end
        else if hrq_method is "textDocument/hover" then
            if hrq_is_request then
                set hrq_messages to push(hrq_messages, response_message(hrq_id, hover_result(hrq_state, hrq_params)))
            end
        else if hrq_method is "textDocument/documentHighlight" then
            if hrq_is_request then
                set hrq_messages to push(hrq_messages, response_message(hrq_id, document_highlight_result(hrq_state, hrq_params)))
            end
        else if hrq_method is "$/cancelRequest" then
            set hrq_cancel_id to hrecord_get(hrq_params, "id", nothing)
            if hrq_cancel_id is not nothing and hvalid_id(hrq_cancel_id) is yes then
                set hrq_next to hcancelled_add(hrq_next, hrq_cancel_id)
            end
            if hrq_is_request then
                set hrq_messages to push(hrq_messages, response_message(hrq_id, nothing))
            end
        else if hrq_method is "workspace/didChangeConfiguration" then
            set hrq_next.initialized to hrq_state.initialized
        else if hrq_method is "workspace/didChangeWatchedFiles" then
            set hrq_next.initialized to hrq_state.initialized
        else if hrq_method is "$/setTrace" then
            set hrq_next.initialized to hrq_state.initialized
        else if hrq_method is "$/logTrace" then
            set hrq_next.initialized to hrq_state.initialized
        else if hrq_method is "telemetry/event" then
            set hrq_next.initialized to hrq_state.initialized
        else
            if hrq_is_request then
                set hrq_messages to push(hrq_messages, error_message(hrq_id, ERROR_METHOD_NOT_FOUND, "Method not found: " + hrq_method))
                set hrq_next.stats to hstats_bump(hrq_next.stats, "errors", 1)
            end
        end

        // `received` counts each dispatched message exactly once.  Document
        // helpers intentionally avoid bumping it so open/change/save/close do
        // not double-count a single notification.
        set hrq_next.received to hrq_next.received + 1
        if hrq_is_request then
            set hrq_next.stats to hstats_bump(hrq_next.stats, "requests", 1)
            if hrq_method is "initialize" then
                set hrq_messages to push(hrq_messages, response_message(hrq_id, initialize_result(hrq_params)))
            end
        else
            set hrq_next.stats to hstats_bump(hrq_next.stats, "notifications", 1)
        end

        give back {state: hrq_next, messages: hrq_messages, exit: hrq_exit}
    end

    to handle_body(hbd_state, hbd_body)
        set hbd_next to hstate_clone(hbd_state)
        set hbd_parsed to nothing
        try
            set hbd_parsed to json.parse(hbd_body)
        catch error of Error hbd_problem
            set hbd_next.stats to hstats_bump(hbd_next.stats, "errors", 1)
            give back {state: hbd_next, messages: [error_message(nothing, ERROR_PARSE, "Parse error: " + hbd_problem.message)], exit: no}
        end
        if not is_record(hbd_parsed) then
            set hbd_next.stats to hstats_bump(hbd_next.stats, "errors", 1)
            give back {state: hbd_next, messages: [error_message(nothing, ERROR_INVALID_REQUEST, "Invalid Request: expected a JSON object.")], exit: no}
        end
        set hbd_version to hrecord_get(hbd_parsed, "jsonrpc", nothing)
        set hbd_early_id to hrecord_get(hbd_parsed, "id", nothing)
        if hbd_version is not "2.0" then
            set hbd_next.stats to hstats_bump(hbd_next.stats, "errors", 1)
            give back {state: hbd_next, messages: [error_message(hbd_early_id, ERROR_INVALID_REQUEST, "Invalid Request: jsonrpc must be \"2.0\".")], exit: no}
        end
        if hbd_early_id is not nothing and hvalid_id(hbd_early_id) is no then
            set hbd_next.stats to hstats_bump(hbd_next.stats, "errors", 1)
            give back {state: hbd_next, messages: [error_message(nothing, ERROR_INVALID_REQUEST, "Invalid Request: id must be a string or number.")], exit: no}
        end
        set hbd_method to hrecord_get(hbd_parsed, "method", nothing)
        set hbd_id to hrecord_get(hbd_parsed, "id", nothing)
        if not is_text(hbd_method) then
            set hbd_next.stats to hstats_bump(hbd_next.stats, "errors", 1)
            if hbd_id is not nothing then
                give back {state: hbd_next, messages: [error_message(hbd_id, ERROR_INVALID_REQUEST, "Invalid Request: missing method.")], exit: no}
            end
            give back {state: hbd_next, messages: [], exit: no}
        end
        set hbd_params to hrecord_get(hbd_parsed, "params", nothing)
        if hbd_id is not nothing and hbd_params is not nothing then
            if not is_record(hbd_params) and not is_list(hbd_params) then
                set hbd_next.stats to hstats_bump(hbd_next.stats, "errors", 1)
                give back {state: hbd_next, messages: [error_message(hbd_id, ERROR_INVALID_PARAMS, "Invalid params: expected an object or array.")], exit: no}
            end
        end
        give back handle_request(hbd_next, hbd_parsed)
    end

    to drain_queue(drq_state, drq_limit)
        set drq_next to hstate_clone(drq_state)
        set drq_messages to []
        set drq_remaining to []
        set drq_processed to 0
        set drq_limit_value to 0
        if hnumber_at_least(drq_limit, 1) is yes then
            set drq_limit_value to floor(drq_limit)
        end
        set drq_index to 0
        while drq_index < length(drq_next.pending)
            set drq_entry to drq_next.pending[drq_index]
            set drq_valid to no
            if is_record(drq_entry) then
                set drq_entry_id to hrecord_get(drq_entry, "id", nothing)
                set drq_entry_method to hrecord_get(drq_entry, "method", nothing)
                if hvalid_id(drq_entry_id) is yes and is_text(drq_entry_method) then
                    set drq_valid to yes
                end
            end
            if drq_valid is no then
                // A malformed record can only arrive from a hand-edited state
                // because queue_request validates first.  Drop it and account
                // for the rejection instead of crashing the drain loop.
                set drq_next.stats to hstats_bump(drq_next.stats, "rejected", 1)
            else if drq_limit_value > 0 and drq_processed >= drq_limit_value then
                set drq_remaining to push(drq_remaining, drq_entry)
            else
                set drq_body to json.stringify({jsonrpc: "2.0", id: drq_entry_id, method: drq_entry_method, params: hrecord_get(drq_entry, "params", nothing)})
                set drq_result to handle_body(drq_next, drq_body)
                set drq_next to drq_result.state
                for each drq_message in drq_result.messages
                    set drq_messages to push(drq_messages, drq_message)
                end
                set drq_processed to drq_processed + 1
            end
            set drq_index to drq_index + 1
        end
        set drq_next.pending to drq_remaining
        give back {state: drq_next, messages: drq_messages, output: render_messages(drq_messages), processed: drq_processed}
    end

    // ---- fault tolerant stream drivers -------------------------------------

    to serve_stream_hardened(ssh_state, ssh_text, ssh_options)
        set ssh_report to parse_frames_report(ssh_text, hrecord_get(ssh_options, "max_frame_bytes", MAX_FRAME_BYTES))
        set ssh_next to hstate_ensure(ssh_state)
        set ssh_messages to []
        set ssh_errors to []
        for each ssh_error in ssh_report.errors
            set ssh_errors to push(ssh_errors, ssh_error)
        end
        set ssh_exit to no
        set ssh_persisted to 0
        set ssh_processed to 0
        set ssh_persist_error to ""
        set ssh_path to hrecord_get(ssh_options, "state_path", nothing)
        set ssh_persist to no
        if is_text(ssh_path) then
            if trim(ssh_path) is not "" then
                set ssh_persist to yes
            end
        end
        for each ssh_body in ssh_report.bodies
            // LSP `exit` is terminal; ignore any frames that follow it instead
            // of acting on a request the client sent after asking us to quit.
            if ssh_exit is yes then
                break
            end
            set ssh_result to handle_body(ssh_next, ssh_body)
            set ssh_next to ssh_result.state
            set ssh_processed to ssh_processed + 1
            for each ssh_message in ssh_result.messages
                set ssh_messages to push(ssh_messages, ssh_message)
            end
            if ssh_persist is yes then
                // The snapshot must already contain this write's increment so a
                // reloaded state reports the same persisted count as the live
                // state.  Revert the counter if the write itself fails.
                set ssh_next.stats to hstats_bump(ssh_next.stats, "persisted", 1)
                set ssh_saved to hstate_save(ssh_path, ssh_next)
                if ssh_saved.ok is yes then
                    set ssh_persisted to ssh_persisted + 1
                else
                    set ssh_next.stats to hstats_bump(ssh_next.stats, "persisted", -1)
                    set ssh_persist_error to ssh_saved.message
                    set ssh_errors to push(ssh_errors, {kind: "persist-failed", offset: 0, message: ssh_saved.message})
                end
            end
            if ssh_result.exit is yes then
                set ssh_exit to yes
            end
        end
        give back {state: ssh_next, messages: ssh_messages, errors: ssh_errors, exit: ssh_exit, output: render_messages(ssh_messages), persisted: ssh_persisted, processed: ssh_processed, persist_error: ssh_persist_error}
    end

    to serve_stream_scheduled(sss_state, sss_text, sss_options)
        set sss_report to parse_frames_report(sss_text, hrecord_get(sss_options, "max_frame_bytes", MAX_FRAME_BYTES))
        set sss_next to hstate_ensure(sss_state)
        set sss_errors to []
        for each sss_error in sss_report.errors
            set sss_errors to push(sss_errors, sss_error)
        end
        set sss_path to hrecord_get(sss_options, "state_path", nothing)
        set sss_persist to no
        if is_text(sss_path) then
            if trim(sss_path) is not "" then
                set sss_persist to yes
            end
        end
        set sss_stage to []
        set sss_cancel_dirty to no
        set sss_saw_exit to no
        for each sss_body in sss_report.bodies
            // `exit` is terminal; do not stage or act on later frames.
            if sss_saw_exit is yes then
                break
            end
            set sss_message to nothing
            try
                set sss_message to json.parse(sss_body)
            catch error
                set sss_message to nothing
            end
            if is_record(sss_message) then
                if hrecord_get(sss_message, "method", "") is "exit" then
                    set sss_saw_exit to yes
                end
            end
            set sss_cancel to no
            if is_record(sss_message) then
                if hrecord_get(sss_message, "method", "") is "$/cancelRequest" then
                    set sss_params to hrecord_get(sss_message, "params", nothing)
                    if is_record(sss_params) then
                        set sss_id to hrecord_get(sss_params, "id", nothing)
                        if hvalid_id(sss_id) is yes then
                            set sss_before to length(sss_next.cancelled)
                            set sss_next to hcancelled_add(sss_next, sss_id)
                            if length(sss_next.cancelled) > sss_before then
                                set sss_cancel_dirty to yes
                            end
                            if hrecord_get(sss_message, "id", nothing) is nothing then
                                set sss_cancel to yes
                            end
                        end
                    end
                end
            end
            if sss_cancel is no then
                set sss_stage to push(sss_stage, {body: sss_body, message: sss_message})
            end
        end
        set sss_messages to []
        set sss_exit to no
        set sss_persisted to 0
        set sss_persist_error to ""
        set sss_processed to 0
        for each sss_entry in sss_stage
            set sss_result to handle_body(sss_next, sss_entry.body)
            set sss_processed to sss_processed + 1
            set sss_next to sss_result.state
            for each sss_message in sss_result.messages
                set sss_messages to push(sss_messages, sss_message)
            end
            if sss_persist is yes then
                // Persist the incremented counter atomically with the snapshot
                // and roll it back only when the write fails.
                set sss_next.stats to hstats_bump(sss_next.stats, "persisted", 1)
                set sss_saved to hstate_save(sss_path, sss_next)
                if sss_saved.ok is yes then
                    set sss_persisted to sss_persisted + 1
                else
                    set sss_next.stats to hstats_bump(sss_next.stats, "persisted", -1)
                    set sss_persist_error to sss_saved.message
                    set sss_errors to push(sss_errors, {kind: "persist-failed", offset: 0, message: sss_saved.message})
                end
                // This snapshot already carries every cancellation seen so far.
                set sss_cancel_dirty to no
            end
            if sss_result.exit is yes then
                set sss_exit to yes
            end
        end
        // A notification-form cancel is staged only for its side effect, so a
        // trailing one has no later message to trigger a write.  Flush the
        // accumulated cancellation state once so a restart can honour it.
        if sss_persist is yes then
            if sss_cancel_dirty is yes then
                set sss_next.stats to hstats_bump(sss_next.stats, "persisted", 1)
                set sss_saved to hstate_save(sss_path, sss_next)
                if sss_saved.ok is yes then
                    set sss_persisted to sss_persisted + 1
                else
                    set sss_next.stats to hstats_bump(sss_next.stats, "persisted", -1)
                    set sss_persist_error to sss_saved.message
                    set sss_errors to push(sss_errors, {kind: "persist-failed", offset: 0, message: sss_saved.message})
                end
            end
        end
        give back {state: sss_next, messages: sss_messages, errors: sss_errors, exit: sss_exit, output: render_messages(sss_messages), persisted: sss_persisted, persist_error: sss_persist_error, processed: sss_processed}
    end

    to append_messages(apm_target, apm_items)
        set apm_result to []
        if is_list(apm_target) then
            set apm_result to apm_target
        end
        if is_list(apm_items) then
            for each apm_item in apm_items
                set apm_result to push(apm_result, apm_item)
            end
        end
        give back apm_result
    end

    to serve_stream(svs_state, svs_text)
        set svs_bodies to parse_frames(svs_text)
        set svs_state_next to hstate_ensure(svs_state)
        set svs_messages to []
        set svs_exit to no
        for each svs_body in svs_bodies
            set svs_result to handle_body(svs_state_next, svs_body)
            set svs_state_next to svs_result.state
            set svs_messages to append_messages(svs_messages, svs_result.messages)
            if svs_result.exit is yes then
                set svs_exit to yes
            end
        end
        give back {state: svs_state_next, messages: svs_messages, exit: svs_exit, output: render_messages(svs_messages)}
    end

    // ---- stdio daemon -------------------------------------------------------

    to read_frame(rdf_placeholder)
        set rdf_line to ""
        set rdf_have_line to no
        set rdf_blank_run to 0
        while rdf_have_line is no
            set rdf_read to ""
            try
                set rdf_read to input()
            catch error
                give back {ok: no, eof: yes, body: ""}
            end
            set rdf_line to strip_cr(rdf_read)
            if trim(rdf_line) is "" then
                // stdin reports end-of-input as an empty line.  A single blank
                // line is a legal separator between frames, but two empty reads
                // in a row cannot be anything except a closed stream.
                set rdf_blank_run to rdf_blank_run + 1
                if rdf_blank_run >= 2 then
                    give back {ok: no, eof: yes, body: ""}
                end
            else
                set rdf_have_line to yes
            end
        end

        set rdf_headers to [rdf_line]
        while yes
            set rdf_next to ""
            try
                set rdf_next to input()
            catch error
                set rdf_next to ""
            end
            set rdf_next to strip_cr(rdf_next)
            if trim(rdf_next) is "" then
                break
            end
            set rdf_headers to push(rdf_headers, rdf_next)
        end

        set rdf_length to parse_content_length(rdf_headers)
        if rdf_length is nothing then
            give back {ok: no, eof: no, body: ""}
        end
        if rdf_length is 0 then
            give back {ok: yes, eof: no, body: ""}
        end

        set rdf_body to ""
        set rdf_body_blank_run to 0
        while byte_length(rdf_body) < rdf_length
            set rdf_more to ""
            try
                set rdf_more to input()
            catch error
                break
            end
            if rdf_more is "" then
                set rdf_body_blank_run to rdf_body_blank_run + 1
                if rdf_body_blank_run >= 2 then
                    break
                end
            else
                set rdf_body_blank_run to 0
            end
            if length(rdf_body) is 0 then
                set rdf_body to rdf_more
            else
                set rdf_body to rdf_body + "\n" + rdf_more
            end
        end
        if byte_length(rdf_body) < rdf_length then
            give back {ok: no, eof: no, body: ""}
        end
        set rdf_body to take_bytes(rdf_body, rdf_length)
        give back {ok: yes, eof: no, body: rdf_body}
    end

    to run_stdio(rns_placeholder)
        set rns_state to new_state(0)
        set rns_running to yes
        while rns_running is yes
            set rns_frame to read_frame(0)
            if rns_frame.eof is yes then
                set rns_running to no
            else if rns_frame.ok is no then
                console.log(frame_message(error_message(nothing, -32700, "Parse error: invalid or missing Content-Length header.")))
            else
                set rns_result to handle_body(rns_state, rns_frame.body)
                set rns_state to rns_result.state
                for each rns_message in rns_result.messages
                    console.log(frame_message(rns_message))
                end
                if rns_result.exit is yes then
                    set rns_running to no
                end
            end
        end
        give back rns_state
    end

    // ---- command line -------------------------------------------------------

    to help_text(hlt_placeholder)
        give back "app-lsp - stdio JSON-RPC language server for Redblue\n\nUsage:\n  rb run src/app-lsp.rbl                 run the LSP daemon on stdin/stdout\n  rb run src/app-lsp.rbl --stdio         run the LSP daemon on stdin/stdout\n  rb run src/app-lsp.rbl --check FILE    print diagnostics for a file as JSON\n  rb run src/app-lsp.rbl --outline FILE  print the document outline as JSON\n  rb run src/app-lsp.rbl --serve FILE    replay framed messages from FILE\n  rb run src/app-lsp.rbl --frame-report FILE\n                                         report decoded frame count and framing faults\n  rb run src/app-lsp.rbl --state FILE    persist server state to FILE\n  rb run src/app-lsp.rbl --restore       restore --state before serving\n  rb run src/app-lsp.rbl --state-info    print persisted state metadata\n  rb run src/app-lsp.rbl --recover       restore state from its backup copy\n  rb run src/app-lsp.rbl --schedule      drain requests with cancellation\n  rb run src/app-lsp.rbl --max-frame-bytes N\n                                         reject frames larger than N bytes\n  rb run src/app-lsp.rbl --no-persist    disable state writes for this run\n  rb run src/app-lsp.rbl --verbose       print extra diagnostics to stderr\n  rb run src/app-lsp.rbl --quiet         suppress non-error output\n  rb run src/app-lsp.rbl --help          show this help\n  rb run src/app-lsp.rbl --version       show the server version\n\nEach frame is a Content-Length header, a blank line, and a JSON body.  The\nRedblue standard library reads stdin by line, so the live daemon expects a\nnewline after every frame body."
    end

    to hparse_cli_number(hcn_raw)
        if not is_text(hcn_raw) then
            give back nothing
        end
        set hcn_value to trim(hcn_raw)
        if regex.is_match(hcn_value, "^[0-9]+$") is no then
            give back nothing
        end
        set hcn_number to nothing
        try
            set hcn_number to to_number(hcn_value)
        catch error
            give back nothing
        end
        if hnumber_at_least(hcn_number, 1) is no then
            give back nothing
        end
        give back floor(hcn_number)
    end

    to hparse_missing_value(hmv_arg)
        if not is_text(hmv_arg) then
            give back yes
        end
        if hmv_arg is "--" then
            give back yes
        end
        if length(hmv_arg) > 1 and starts_with(hmv_arg, "-") then
            give back yes
        end
        give back no
    end

    to parse_args(par_args)
        set par_options to {ok: yes, command: "serve", file: nothing, state_path: nothing, max_frame_bytes: MAX_FRAME_BYTES, restore: no, schedule: no, no_persist: no, verbose: no, quiet: no, help: no, version: no, errors: []}
        if not is_list(par_args) then
            set par_options.errors to push(par_options.errors, "arguments must be a list of option strings.")
            set par_options.ok to no
            give back par_options
        end
        set par_index to 0
        set par_literal to no
        while par_index < length(par_args)
            set par_arg to par_args[par_index]
            if not is_text(par_arg) then
                set par_options.errors to push(par_options.errors, "argument at index " + to_text(par_index) + " must be text.")
            else if par_literal is no and par_arg is "--" then
                set par_literal to yes
            else if par_literal is no and (par_arg is "--help" or par_arg is "-h") then
                set par_options.help to yes
                set par_options.command to "help"
            else if par_literal is no and (par_arg is "--version" or par_arg is "-V") then
                set par_options.version to yes
                set par_options.command to "version"
            else if par_literal is no and par_arg is "--stdio" then
                set par_options.command to "serve"
            else if par_literal is no and par_arg is "--restore" then
                set par_options.restore to yes
            else if par_literal is no and par_arg is "--schedule" then
                set par_options.schedule to yes
            else if par_literal is no and par_arg is "--no-persist" then
                set par_options.no_persist to yes
            else if par_literal is no and par_arg is "--verbose" then
                set par_options.verbose to yes
            else if par_literal is no and (par_arg is "--quiet" or par_arg is "-q") then
                set par_options.quiet to yes
            else if par_literal is no and par_arg is "--recover" then
                set par_options.command to "recover"
            else if par_literal is no and par_arg is "--state-info" then
                set par_options.command to "state-info"
            else if par_literal is no and (par_arg is "--check" or par_arg is "--outline" or par_arg is "--serve" or par_arg is "--frame-report") then
                set par_options.command to text.slice(par_arg, 2, length(par_arg) - 2)
                if par_index + 1 < length(par_args) then
                    if par_args[par_index + 1] is "--" then
                        if par_index + 2 < length(par_args) then
                            set par_index to par_index + 2
                            set par_options.file to par_args[par_index]
                        else
                            set par_options.errors to push(par_options.errors, par_arg + " needs a file path.")
                        end
                    else if hparse_missing_value(par_args[par_index + 1]) is no then
                        set par_index to par_index + 1
                        set par_options.file to par_args[par_index]
                    else
                        set par_options.errors to push(par_options.errors, par_arg + " needs a file path.")
                    end
                else
                    set par_options.errors to push(par_options.errors, par_arg + " needs a file path.")
                end
            else if par_literal is no and par_arg is "--state" then
                if par_index + 1 < length(par_args) then
                    if hparse_missing_value(par_args[par_index + 1]) is no then
                        set par_index to par_index + 1
                        set par_options.state_path to par_args[par_index]
                    else
                        set par_options.errors to push(par_options.errors, "--state needs a file path.")
                    end
                else
                    set par_options.errors to push(par_options.errors, "--state needs a file path.")
                end
            else if par_literal is no and starts_with(par_arg, "--state=") then
                set par_state_value to text.slice(par_arg, 8, length(par_arg) - 8)
                if trim(par_state_value) is "" then
                    set par_options.errors to push(par_options.errors, "--state needs a file path.")
                else
                    set par_options.state_path to par_state_value
                end
            else if par_literal is no and (starts_with(par_arg, "--check=") or starts_with(par_arg, "--outline=") or starts_with(par_arg, "--serve=") or starts_with(par_arg, "--frame-report=")) then
                // Inline form: --check=FILE, --outline=FILE, --serve=FILE,
                // --frame-report=FILE.  The value after '=' is treated as a
                // literal path even when it begins with a dash.
                set par_equals to text.index_of(par_arg, "=")
                set par_command_name to text.slice(par_arg, 2, par_equals - 2)
                set par_command_value to text.slice(par_arg, par_equals + 1, length(par_arg) - par_equals - 1)
                if trim(par_command_value) is "" then
                    set par_options.errors to push(par_options.errors, "--" + par_command_name + " needs a file path.")
                else
                    set par_options.command to par_command_name
                    set par_options.file to par_command_value
                end
            else if par_literal is no and par_arg is "--max-frame-bytes" then
                if par_index + 1 < length(par_args) then
                    if hparse_missing_value(par_args[par_index + 1]) is no then
                        set par_index to par_index + 1
                        set par_number to hparse_cli_number(par_args[par_index])
                        if par_number is nothing then
                            set par_options.errors to push(par_options.errors, "--max-frame-bytes needs a positive integer.")
                        else
                            set par_options.max_frame_bytes to par_number
                        end
                    else
                        set par_options.errors to push(par_options.errors, "--max-frame-bytes needs a positive integer.")
                    end
                else
                    set par_options.errors to push(par_options.errors, "--max-frame-bytes needs a positive integer.")
                end
            else if par_literal is no and starts_with(par_arg, "--max-frame-bytes=") then
                set par_number to hparse_cli_number(text.slice(par_arg, 18, length(par_arg) - 18))
                if par_number is nothing then
                    set par_options.errors to push(par_options.errors, "--max-frame-bytes needs a positive integer.")
                else
                    set par_options.max_frame_bytes to par_number
                end
            else if par_literal is no and starts_with(par_arg, "-") then
                set par_options.errors to push(par_options.errors, "unknown option '" + par_arg + "'")
            else
                if par_options.file is nothing and (par_options.command is "check" or par_options.command is "outline" or par_options.command is "serve") then
                    set par_options.file to par_arg
                else
                    set par_options.errors to push(par_options.errors, "Unexpected argument: " + par_arg)
                end
            end
            set par_index to par_index + 1
        end
        if length(par_options.errors) > 0 then
            set par_options.ok to no
        end
        give back par_options
    end

    // Build a deterministic, machine-readable summary of a CLI run.  `main`
    // prints it to stderr when --verbose is active, and tests can call this
    // directly without spawning a daemon.
    to hdescribe_result(hdr_result)
        set hdr_lines to []
        if not is_record(hdr_result) then
            give back "ok: no"
        end
        set hdr_ok_text to "no"
        if hrecord_get(hdr_result, "ok", no) is yes then
            set hdr_ok_text to "yes"
        end
        set hdr_lines to push(hdr_lines, "ok: " + hdr_ok_text)
        set hdr_options to hrecord_get(hdr_result, "options", nothing)
        if is_record(hdr_options) then
            set hdr_command to htext_or(hrecord_get(hdr_options, "command", ""), "")
            if hdr_command is not "" then
                set hdr_lines to push(hdr_lines, "command: " + hdr_command)
            end
            set hdr_file to hrecord_get(hdr_options, "file", nothing)
            if is_text(hdr_file) then
                set hdr_lines to push(hdr_lines, "file: " + hdr_file)
            end
            set hdr_state_path to hrecord_get(hdr_options, "state_path", nothing)
            if is_text(hdr_state_path) then
                set hdr_lines to push(hdr_lines, "state: " + hdr_state_path)
            end
            set hdr_max to hrecord_get(hdr_options, "max_frame_bytes", nothing)
            if is_number(hdr_max) then
                set hdr_lines to push(hdr_lines, "max_frame_bytes: " + to_text(hdr_max))
            end
        end
        set hdr_state to hrecord_get(hdr_result, "state", nothing)
        if is_record(hdr_state) then
            set hdr_documents to hrecord_get(hdr_state, "documents", [])
            if is_list(hdr_documents) then
                set hdr_lines to push(hdr_lines, "documents: " + to_text(length(hdr_documents)))
            end
            set hdr_received to hrecord_get(hdr_state, "received", 0)
            if is_number(hdr_received) then
                set hdr_lines to push(hdr_lines, "received: " + to_text(hdr_received))
            end
            set hdr_stats to hrecord_get(hdr_state, "stats", nothing)
            if is_record(hdr_stats) then
                set hdr_lines to push(hdr_lines, "stats: requests=" + to_text(hrecord_get(hdr_stats, "requests", 0)) + " notifications=" + to_text(hrecord_get(hdr_stats, "notifications", 0)) + " errors=" + to_text(hrecord_get(hdr_stats, "errors", 0)))
            end
        end
        set hdr_run to hrecord_get(hdr_result, "result", nothing)
        if is_record(hdr_run) then
            set hdr_messages to hrecord_get(hdr_run, "messages", [])
            if is_list(hdr_messages) then
                set hdr_lines to push(hdr_lines, "messages: " + to_text(length(hdr_messages)))
            end
            set hdr_errors to hrecord_get(hdr_run, "errors", [])
            if is_list(hdr_errors) then
                set hdr_lines to push(hdr_lines, "errors: " + to_text(length(hdr_errors)))
            end
            set hdr_processed to hrecord_get(hdr_run, "processed", nothing)
            if is_number(hdr_processed) then
                set hdr_lines to push(hdr_lines, "processed: " + to_text(hdr_processed))
            end
            set hdr_persisted to hrecord_get(hdr_run, "persisted", nothing)
            if is_number(hdr_persisted) then
                set hdr_lines to push(hdr_lines, "persisted: " + to_text(hdr_persisted))
            end
        end
        set hdr_error to hrecord_get(hdr_result, "error", "")
        if is_text(hdr_error) then
            if hdr_error is not "" then
                set hdr_lines to push(hdr_lines, "error: " + hdr_error)
            end
        end
        give back text.join(hdr_lines, "\n")
    end

    to hrun_result(hrr_ok, hrr_output, hrr_error, hrr_options, hrr_extra)
        set hrr_base to {ok: hrr_ok, output: hrr_output, error: hrr_error, options: hrr_options, run_stdio: no, state: nothing, result: nothing, verbose: ""}
        if is_record(hrr_extra) then
            for each hrr_key in keys(hrr_extra)
                if hrr_key is "run_stdio" then
                    set hrr_base.run_stdio to collections.field(hrr_extra, hrr_key)
                else if hrr_key is "state" then
                    set hrr_base.state to collections.field(hrr_extra, hrr_key)
                else if hrr_key is "result" then
                    set hrr_base.result to collections.field(hrr_extra, hrr_key)
                end
            end
        end
        if is_record(hrr_options) then
            if hrecord_get(hrr_options, "verbose", no) is yes then
                set hrr_base.verbose to hdescribe_result(hrr_base)
            end
        end
        give back hrr_base
    end

    to run_command(rcm_arguments)
        set rcm_parsed to parse_args(rcm_arguments)
        // `--help`/`--version` are informational and win over unrelated option
        // errors, matching conventional CLI behaviour.  A malformed argument
        // container still reports its error because neither flag is parsed.
        if rcm_parsed.help is yes then
            give back hrun_result(yes, help_text(0), "", rcm_parsed, nothing)
        end
        if rcm_parsed.version is yes then
            give back hrun_result(yes, SERVER_NAME + " " + SERVER_VERSION, "", rcm_parsed, nothing)
        end
        if length(rcm_parsed.errors) > 0 then
            give back hrun_result(no, "", rcm_parsed.errors[0], rcm_parsed, nothing)
        end
        if rcm_parsed.command is "check" or rcm_parsed.command is "outline" then
            if rcm_parsed.file is nothing then
                give back hrun_result(no, "", "--" + rcm_parsed.command + " needs a file path.", rcm_parsed, nothing)
            end
            set rcm_read to hread_text(rcm_parsed.file)
            if rcm_read.ok is no then
                give back hrun_result(no, "", "cannot read " + rcm_parsed.file + ": " + rcm_read.message, rcm_parsed, nothing)
            end
            if rcm_parsed.command is "check" then
                give back hrun_result(yes, json.stringify(diagnostics_for(rcm_read.text)), "", rcm_parsed, nothing)
            end
            give back hrun_result(yes, json.stringify(outline_for(rcm_read.text)), "", rcm_parsed, nothing)
        end
        if rcm_parsed.command is "frame-report" then
            if rcm_parsed.file is nothing then
                give back hrun_result(no, "", "--frame-report needs a file path.", rcm_parsed, nothing)
            end
            set rcm_read to hread_text(rcm_parsed.file)
            if rcm_read.ok is no then
                give back hrun_result(no, "", "cannot read " + rcm_parsed.file + ": " + rcm_read.message, rcm_parsed, nothing)
            end
            set rcm_report to parse_frames_report(rcm_read.text, rcm_parsed.max_frame_bytes)
            set rcm_summary to {ok: yes, frames: length(rcm_report.bodies), errors: rcm_report.errors}
            give back hrun_result(yes, json.stringify(rcm_summary), "", rcm_parsed, nothing)
        end
        if rcm_parsed.command is "state-info" then
            if rcm_parsed.state_path is nothing then
                give back hrun_result(no, "", "--state-info needs --state FILE.", rcm_parsed, nothing)
            end
            set rcm_info to state_info(rcm_parsed.state_path)
            if rcm_info.ok is no then
                give back hrun_result(no, "", rcm_info.message, rcm_parsed, nothing)
            end
            give back hrun_result(yes, json.stringify(rcm_info), rcm_info.message, rcm_parsed, nothing)
        end
        if rcm_parsed.command is "recover" then
            if rcm_parsed.state_path is nothing then
                give back hrun_result(no, "", "--recover needs --state FILE.", rcm_parsed, nothing)
            end
            set rcm_loaded to load_state(rcm_parsed.state_path)
            if rcm_loaded.ok is no then
                give back hrun_result(no, "", rcm_loaded.message, rcm_parsed, nothing)
            end
            set rcm_note to rcm_loaded.message
            if rcm_loaded.recovered is yes then
                set rcm_saved to save_state(rcm_parsed.state_path, rcm_loaded.state)
                if rcm_saved.ok is no then
                    set rcm_note to "recovered in memory; cannot rewrite primary: " + rcm_saved.message
                end
            end
            set rcm_info to {ok: yes, path: rcm_parsed.state_path, recovered: rcm_loaded.recovered, documents: length(rcm_loaded.state.documents), received: rcm_loaded.state.received, message: rcm_note}
            give back hrun_result(yes, json.stringify(rcm_info), rcm_note, rcm_parsed, {state: rcm_loaded.state})
        end
        if rcm_parsed.command is "serve" and rcm_parsed.file is not nothing then
            if rcm_parsed.restore is yes and rcm_parsed.state_path is nothing then
                give back hrun_result(no, "", "--restore needs --state FILE.", rcm_parsed, nothing)
            end
            set rcm_read to hread_text(rcm_parsed.file)
            if rcm_read.ok is no then
                give back hrun_result(no, "", "cannot read " + rcm_parsed.file + ": " + rcm_read.message, rcm_parsed, nothing)
            end
            set rcm_state to new_state(0)
            if rcm_parsed.restore is yes and rcm_parsed.state_path is not nothing then
                set rcm_loaded to load_state(rcm_parsed.state_path)
                if rcm_loaded.ok is no then
                    give back hrun_result(no, "", rcm_loaded.message, rcm_parsed, nothing)
                end
                set rcm_state to mark_restarted(rcm_loaded.state)
            end
            set rcm_state_path to rcm_parsed.state_path
            if rcm_parsed.no_persist is yes then
                set rcm_state_path to nothing
            end
            set rcm_options to {max_frame_bytes: rcm_parsed.max_frame_bytes, state_path: rcm_state_path}
            set rcm_result to nothing
            if rcm_parsed.schedule is yes then
                set rcm_result to serve_stream_scheduled(rcm_state, rcm_read.text, rcm_options)
            else
                set rcm_result to serve_stream_hardened(rcm_state, rcm_read.text, rcm_options)
            end
            set rcm_error to ""
            if length(rcm_result.errors) > 0 then
                set rcm_error to hrecord_get(rcm_result.errors[0], "message", "stream error")
            end
            give back hrun_result(length(rcm_result.errors) is 0, rcm_result.output, rcm_error, rcm_parsed, {state: rcm_result.state, result: rcm_result})
        end
        if rcm_parsed.restore is yes and rcm_parsed.state_path is nothing then
            give back hrun_result(no, "", "--restore needs --state FILE.", rcm_parsed, nothing)
        end
        give back hrun_result(yes, "", "", rcm_parsed, {run_stdio: yes})
    end

    to run_stdio_with_options(rso_options)
        set rso_state to new_state(0)
        set rso_state_path to hrecord_get(rso_options, "state_path", nothing)
        set rso_max to hrecord_get(rso_options, "max_frame_bytes", MAX_FRAME_BYTES)
        if hrecord_get(rso_options, "no_persist", no) is yes then
            set rso_state_path to nothing
        end
        if hrecord_get(rso_options, "restore", no) is yes and is_text(rso_state_path) then
            set rso_loaded to load_state(rso_state_path)
            if rso_loaded.ok is yes then
                set rso_state to mark_restarted(rso_loaded.state)
            else
                console.error("Error: " + rso_loaded.message)
            end
        end
        set rso_running to yes
        while rso_running is yes
            set rso_frame to read_frame(0)
            if rso_frame.eof is yes then
                set rso_running to no
            else if rso_frame.ok is no then
                console.log(frame_message(error_message(nothing, ERROR_PARSE, "Parse error: invalid or missing Content-Length header.")))
            else
                if is_number(rso_max) and byte_length(rso_frame.body) > rso_max then
                    console.log(frame_message(error_message(nothing, ERROR_PARSE, "Parse error: frame body exceeds the configured byte limit.")))
                else
                    set rso_result to handle_body(rso_state, rso_frame.body)
                    set rso_state to rso_result.state
                    for each rso_message in rso_result.messages
                        console.log(frame_message(rso_message))
                    end
                    if is_text(rso_state_path) then
                        if trim(rso_state_path) is not "" then
                            set rso_state.stats to hstats_bump(rso_state.stats, "persisted", 1)
                            set rso_saved to save_state(rso_state_path, rso_state)
                            if rso_saved.ok is no then
                                set rso_state.stats to hstats_bump(rso_state.stats, "persisted", -1)
                                console.error("Error: " + rso_saved.message)
                            end
                        end
                    end
                    if rso_result.exit is yes then
                        set rso_running to no
                    end
                end
            end
        end
        give back rso_state
    end

    to main(mna_arguments)
        set mna_result to run_command(mna_arguments)
        set mna_error to hrecord_get(mna_result, "error", "")
        if is_text(mna_error) and mna_error is not "" then
            console.error("Error: " + mna_error)
        end
        set mna_output to hrecord_get(mna_result, "output", "")
        if is_text(mna_output) and mna_output is not "" and hrecord_get(mna_result, "options", nothing) is not nothing then
            if hrecord_get(hrecord_get(mna_result, "options", nothing), "quiet", no) is no then
                say mna_output
            end
        end
        set mna_verbose to hrecord_get(mna_result, "verbose", "")
        if is_text(mna_verbose) then
            if mna_verbose is not "" then
                console.error(mna_verbose)
            end
        end
        if hrecord_get(mna_result, "run_stdio", no) is yes then
            run_stdio_with_options(hrecord_get(mna_result, "options", nothing))
        end
        give back nothing
    end

    export all
end

AppLsp.main(sys.argv())
