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

    // ---- small text helpers -------------------------------------------------

    to char_at(cch_value, cch_index)
        if cch_index < 0 or cch_index >= length(cch_value) then
            give back ""
        end
        give back text.slice(cch_value, cch_index, 1)
    end

    to is_word_char(iwc_value)
        if length(iwc_value) is not 1 then
            give back no
        end
        give back text.index_of(WORD_CHARS, iwc_value) is not nothing
    end

    to strip_cr(scr_line)
        if ends_with(scr_line, "\r") then
            give back text.slice(scr_line, 0, length(scr_line) - 1)
        end
        give back scr_line
    end

    to first_word(fw_value)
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
        set adi_safe_start to adi_start
        set adi_safe_end to adi_end
        if adi_safe_start < 0 then
            set adi_safe_start to 0
        end
        if adi_safe_end < adi_safe_start then
            set adi_safe_end to adi_safe_start
        end
        set adi_item to {range: make_span(adi_line, adi_safe_start, adi_line, adi_safe_end), severity: adi_severity, source: SERVER_NAME, message: adi_message}
        give back push(adi_list, adi_item)
    end

    to make_symbol(msy_name, msy_detail, msy_kind, msy_line, msy_line_length, msy_name_col)
        set msy_clean_name to msy_name
        if msy_clean_name is "" then
            set msy_clean_name to "(anonymous)"
        end
        set msy_sel_start to msy_name_col
        if msy_sel_start < 0 then
            set msy_sel_start to 0
        end
        if msy_sel_start > msy_line_length then
            set msy_sel_start to msy_line_length
        end
        set msy_sel_end to msy_sel_start + length(msy_clean_name)
        if msy_sel_end > msy_line_length then
            set msy_sel_end to msy_line_length
        end
        give back {name: msy_clean_name, detail: msy_detail, kind: msy_kind, range: make_span(msy_line, 0, msy_line, msy_line_length), selectionRange: make_span(msy_line, msy_sel_start, msy_line, msy_sel_end)}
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
        give back length(bytes_from_text(btl_text))
    end

    to take_bytes(tkb_text, tkb_count)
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
        for each pcl_line in pcl_headers
            set pcl_clean to trim(strip_cr(pcl_line))
            if starts_with(lowercase(pcl_clean), "content-length:") then
                set pcl_raw to trim(text.slice(pcl_clean, 15, length(pcl_clean) - 15))
                set pcl_number to nothing
                try
                    set pcl_number to to_number(pcl_raw)
                catch error
                    set pcl_number to nothing
                end
                if is_number(pcl_number) then
                    if pcl_number >= 0 then
                        give back floor(pcl_number)
                    end
                end
            end
        end
        give back nothing
    end

    to parse_frames(pfs_text)
        set pfs_bodies to []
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
        for each rdm_message in rdm_messages
            set rdm_output to rdm_output + frame_message(rdm_message)
        end
        give back rdm_output
    end

    // ---- document store -----------------------------------------------------

    to new_state(nst_marker)
        give back {documents: [], initialized: no, shutdown: no, received: 0}
    end

    to find_document(fdc_documents, fdc_uri)
        for each fdc_document in fdc_documents
            if fdc_document.uri is fdc_uri then
                give back fdc_document
            end
        end
        give back nothing
    end

    to put_document(pdc_documents, pdc_document)
        set pdc_result to []
        for each pdc_existing in pdc_documents
            if pdc_existing.uri is not pdc_document.uri then
                set pdc_result to push(pdc_result, pdc_existing)
            end
        end
        give back push(pdc_result, pdc_document)
    end

    to remove_document(rmd_documents, rmd_uri)
        set rmd_result to []
        for each rmd_existing in rmd_documents
            if rmd_existing.uri is not rmd_uri then
                set rmd_result to push(rmd_result, rmd_existing)
            end
        end
        give back rmd_result
    end

    to offset_for_position(ofp_text, ofp_line, ofp_character)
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
        if not is_record(ape_range) then
            give back ape_new_text
        end
        set ape_start_range to ape_range.start
        set ape_end_range to collections.field(ape_range, "end")
        if not is_record(ape_start_range) or not is_record(ape_end_range) then
            give back ape_new_text
        end
        set ape_start to offset_for_position(ape_text, ape_start_range.line, ape_start_range.character)
        set ape_end to offset_for_position(ape_text, ape_end_range.line, ape_end_range.character)
        if ape_end < ape_start then
            set ape_end to ape_start
        end
        set ape_before to text.slice(ape_text, 0, ape_start)
        set ape_after to text.slice(ape_text, ape_end, length(ape_text) - ape_end)
        give back ape_before + ape_new_text + ape_after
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
        give back {capabilities: {textDocumentSync: {openClose: yes, change: 1, save: {includeText: yes}}, documentSymbolProvider: yes}, serverInfo: {name: SERVER_NAME, version: SERVER_VERSION}}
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
        set opd_next to {documents: put_document(opd_state.documents, opd_entry), initialized: opd_state.initialized, shutdown: opd_state.shutdown, received: opd_state.received + 1}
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
        set chd_next to {documents: put_document(chd_state.documents, chd_entry), initialized: chd_state.initialized, shutdown: chd_state.shutdown, received: chd_state.received + 1}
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
        set svd_next to {documents: put_document(svd_state.documents, svd_entry), initialized: svd_state.initialized, shutdown: svd_state.shutdown, received: svd_state.received + 1}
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
        set cld_next to {documents: remove_document(cld_state.documents, cld_document.uri), initialized: cld_state.initialized, shutdown: cld_state.shutdown, received: cld_state.received + 1}
        give back {ok: yes, state: cld_next, notification: publish_notification(cld_document.uri, [], nothing)}
    end

    to symbols_result(syr_state, syr_params)
        if is_record(syr_params) then
            if is_record(syr_params.textDocument) then
                if is_text(syr_params.textDocument.uri) then
                    set syr_document to find_document(syr_state.documents, syr_params.textDocument.uri)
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
        for each wsr_document in wsr_state.documents
            for each wsr_symbol in outline_for(wsr_document.text)
                if wsr_query is "" or contains(lowercase(wsr_symbol.name), wsr_query) then
                    set wsr_result to push(wsr_result, wsr_symbol)
                end
            end
        end
        give back wsr_result
    end

    // ---- JSON-RPC dispatch --------------------------------------------------

    to handle_request(hrq_state, hrq_message)
        set hrq_method to hrq_message.method
        set hrq_is_request to no
        if not (hrq_message.id is nothing) then
            set hrq_is_request to yes
        end
        set hrq_messages to []
        set hrq_next to hrq_state
        set hrq_exit to no

        if hrq_method is "initialize" then
            set hrq_next to {documents: hrq_state.documents, initialized: yes, shutdown: hrq_state.shutdown, received: hrq_state.received + 1}
            if hrq_is_request then
                set hrq_messages to push(hrq_messages, response_message(hrq_message.id, initialize_result(hrq_message.params)))
            end
        else if hrq_method is "initialized" then
            set hrq_next to {documents: hrq_state.documents, initialized: hrq_state.initialized, shutdown: hrq_state.shutdown, received: hrq_state.received + 1}
        else if hrq_method is "shutdown" then
            set hrq_next to {documents: hrq_state.documents, initialized: hrq_state.initialized, shutdown: yes, received: hrq_state.received + 1}
            if hrq_is_request then
                set hrq_messages to push(hrq_messages, response_message(hrq_message.id, nothing))
            end
        else if hrq_method is "exit" then
            set hrq_exit to yes
            set hrq_next to {documents: hrq_state.documents, initialized: hrq_state.initialized, shutdown: hrq_state.shutdown, received: hrq_state.received + 1}
        else if hrq_method is "textDocument/didOpen" then
            set hrq_opened to open_document(hrq_state, hrq_message.params)
            set hrq_next to hrq_opened.state
            if hrq_opened.ok is yes then
                set hrq_messages to push(hrq_messages, hrq_opened.notification)
            end
        else if hrq_method is "textDocument/didChange" then
            set hrq_changed to change_document(hrq_state, hrq_message.params)
            set hrq_next to hrq_changed.state
            if hrq_changed.ok is yes then
                set hrq_messages to push(hrq_messages, hrq_changed.notification)
            end
        else if hrq_method is "textDocument/didSave" then
            set hrq_saved to save_document(hrq_state, hrq_message.params)
            set hrq_next to hrq_saved.state
            if hrq_saved.ok is yes then
                set hrq_messages to push(hrq_messages, hrq_saved.notification)
            end
        else if hrq_method is "textDocument/didClose" then
            set hrq_closed to close_document(hrq_state, hrq_message.params)
            set hrq_next to hrq_closed.state
            if hrq_closed.ok is yes then
                set hrq_messages to push(hrq_messages, hrq_closed.notification)
            end
        else if hrq_method is "textDocument/documentSymbol" then
            if hrq_is_request then
                set hrq_messages to push(hrq_messages, response_message(hrq_message.id, symbols_result(hrq_state, hrq_message.params)))
            end
        else if hrq_method is "workspace/symbol" then
            if hrq_is_request then
                set hrq_messages to push(hrq_messages, response_message(hrq_message.id, workspace_symbols_result(hrq_state, hrq_message.params)))
            end
        else if hrq_method is "textDocument/hover" then
            if hrq_is_request then
                set hrq_messages to push(hrq_messages, response_message(hrq_message.id, nothing))
            end
        else if hrq_method is "$/cancelRequest" then
            set hrq_next to {documents: hrq_state.documents, initialized: hrq_state.initialized, shutdown: hrq_state.shutdown, received: hrq_state.received + 1}
        else
            if hrq_is_request then
                set hrq_messages to push(hrq_messages, error_message(hrq_message.id, -32601, "Method not found: " + hrq_method))
            end
        end

        give back {state: hrq_next, messages: hrq_messages, exit: hrq_exit}
    end

    to handle_body(hbd_state, hbd_body)
        set hbd_parsed to nothing
        try
            set hbd_parsed to json.parse(hbd_body)
        catch error of Error hbd_problem
            give back {state: hbd_state, messages: [error_message(nothing, -32700, "Parse error: " + hbd_problem.message)], exit: no}
        end
        if not is_record(hbd_parsed) then
            give back {state: hbd_state, messages: [error_message(nothing, -32600, "Invalid Request: expected a JSON object.")], exit: no}
        end
        if not is_text(hbd_parsed.method) then
            if not (hbd_parsed.id is nothing) then
                give back {state: hbd_state, messages: [error_message(hbd_parsed.id, -32600, "Invalid Request: missing method.")], exit: no}
            end
            give back {state: hbd_state, messages: [], exit: no}
        end
        give back handle_request(hbd_state, hbd_parsed)
    end

    to append_messages(apm_target, apm_items)
        set apm_result to apm_target
        for each apm_item in apm_items
            set apm_result to push(apm_result, apm_item)
        end
        give back apm_result
    end

    to serve_stream(svs_state, svs_text)
        set svs_bodies to parse_frames(svs_text)
        set svs_state_next to svs_state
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
        while rdf_have_line is no
            try
                set rdf_line to input()
            catch error
                give back {ok: no, eof: yes, body: ""}
            end
            set rdf_line to strip_cr(rdf_line)
            if trim(rdf_line) is not "" then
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
        while byte_length(rdf_body) < rdf_length
            set rdf_more to ""
            try
                set rdf_more to input()
            catch error
                break
            end
            if length(rdf_body) is 0 then
                set rdf_body to rdf_more
            else
                set rdf_body to rdf_body + "\n" + rdf_more
            end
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
        give back "app-lsp - stdio JSON-RPC language server prototype for Redblue\n\nUsage:\n  rb run src/app-lsp.rb            run the LSP daemon on stdin/stdout\n  rb run src/app-lsp.rb --stdio    run the LSP daemon on stdin/stdout\n  rb run src/app-lsp.rb --check FILE\n                                   print diagnostics for a file as JSON\n  rb run src/app-lsp.rb --outline FILE\n                                   print the document outline as JSON\n  rb run src/app-lsp.rb --help     show this help\n  rb run src/app-lsp.rb --version  show the server version\n\nEach frame is a Content-Length header, a blank line, and a JSON body.  The\nRedblue standard library reads stdin by line, so the live daemon expects a\nnewline after every frame body."
    end

    to main(mna_arguments)
        if length(mna_arguments) is 0 then
            run_stdio(0)
            give back nothing
        end
        set mna_first to mna_arguments[0]
        if mna_first is "--help" or mna_first is "-h" then
            say help_text(0)
            give back nothing
        end
        if mna_first is "--version" then
            say SERVER_NAME + " " + SERVER_VERSION
            give back nothing
        end
        if mna_first is "--stdio" then
            run_stdio(0)
            give back nothing
        end
        if mna_first is "--check" or mna_first is "--outline" then
            if length(mna_arguments) < 2 then
                console.error("Error: " + mna_first + " needs a file path.")
                give back nothing
            end
            set mna_path to mna_arguments[1]
            set mna_text to ""
            try
                set mna_text to files.read(mna_path)
            catch error of Error mna_problem
                console.error("Error: cannot read " + mna_path + ": " + mna_problem.message)
                give back nothing
            end
            if mna_first is "--check" then
                say json.stringify(diagnostics_for(mna_text))
            else
                say json.stringify(outline_for(mna_text))
            end
            give back nothing
        end
        console.error("Error: unknown option '" + mna_first + "'. Try --help.")
        give back nothing
    end

    export all
end

AppLsp.main(sys.argv())
