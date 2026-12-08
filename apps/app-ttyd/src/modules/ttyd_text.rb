// TtydText contains the small text, byte, header, query and cookie helpers used
// by the app-ttyd HTTP and WebSocket layers.  Every function keeps a distinct
// set-name prefix because Redblue stores set names in one shared namespace.
module TtydText
    constant TT_CRLF to "\r\n"
    constant TT_HEADER_TOKEN_CHARS to "!#$%&'*+-.^_`|~0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"

    to slice_safe(txa_value, txa_start, txa_count)
        if not is_text(txa_value) then
            give back ""
        end
        set txa_start_ok to txa_start
        if txa_start_ok < 0 then
            set txa_start_ok to 0
        end
        if txa_start_ok > length(txa_value) then
            set txa_start_ok to length(txa_value)
        end
        set txa_count_ok to txa_count
        if txa_count_ok < 0 then
            set txa_count_ok to 0
        end
        set txa_stop to txa_start_ok + txa_count_ok
        if txa_stop > length(txa_value) then
            set txa_stop to length(txa_value)
        end
        if txa_stop < txa_start_ok then
            set txa_stop to txa_start_ok
        end
        give back text.slice(txa_value, txa_start_ok, txa_stop - txa_start_ok)
    end

    to char_at(txb_value, txb_index)
        if not is_text(txb_value) then
            give back ""
        end
        if txb_index < 0 or txb_index >= length(txb_value) then
            give back ""
        end
        give back text.slice(txb_value, txb_index, 1)
    end

    to byte_length(txc_value)
        if not is_text(txc_value) then
            if is_list(txc_value) then
                give back length(txc_value)
            end
            give back 0
        end
        give back length(bytes_from_text(txc_value))
    end

    to take_bytes(txd_value, txd_count)
        if not is_text(txd_value) then
            give back ""
        end
        set txd_bytes to bytes_from_text(txd_value)
        set txd_size to txd_count
        if txd_size < 0 then
            set txd_size to 0
        end
        if txd_size > length(txd_bytes) then
            set txd_size to length(txd_bytes)
        end
        give back bytes_text(take(txd_bytes, txd_size))
    end

    to strip_cr(txe_line)
        if not is_text(txe_line) then
            give back ""
        end
        if ends_with(txe_line, "\r") then
            give back slice_safe(txe_line, 0, length(txe_line) - 1)
        end
        give back txe_line
    end

    to list_concat(txf_a, txf_b)
        set txf_out to []
        if is_list(txf_a) then
            for each txf_item in txf_a
                set txf_out to push(txf_out, txf_item)
            end
        end
        if is_list(txf_b) then
            for each txf_item in txf_b
                set txf_out to push(txf_out, txf_item)
            end
        end
        give back txf_out
    end

    to parse_int(txg_text)
        if not is_text(txg_text) then
            give back nothing
        end
        set txg_clean to trim(txg_text)
        if txg_clean is "" then
            give back nothing
        end
        set txg_value to nothing
        try
            set txg_value to to_number(txg_clean)
        catch error
            give back nothing
        end
        if txg_value is nothing then
            give back nothing
        end
        if floor(txg_value) is not txg_value then
            give back nothing
        end
        give back txg_value
    end

    to parse_uint(txh_text)
        set txh_value to parse_int(txh_text)
        if txh_value is nothing then
            give back nothing
        end
        if txh_value < 0 then
            give back nothing
        end
        give back txh_value
    end

    to clamp(txi_value, txi_low, txi_high)
        set txi_out to txi_value
        if txi_out < txi_low then
            set txi_out to txi_low
        end
        if txi_out > txi_high then
            set txi_out to txi_high
        end
        give back txi_out
    end

    to non_negative(txj_value, txj_default)
        if not is_number(txj_value) then
            give back txj_default
        end
        if txj_value < 0 then
            give back 0
        end
        give back txj_value
    end

    to positive_count(txk_value, txk_default)
        if not is_number(txk_value) then
            give back txk_default
        end
        set txk_number to floor(txk_value)
        if txk_number < 1 then
            give back 1
        end
        give back txk_number
    end

    to header_get(txl_headers, txl_name)
        if not is_list(txl_headers) then
            give back nothing
        end
        set txl_wanted to lowercase(trim(to_text(txl_name)))
        for each txl_header in txl_headers
            if is_record(txl_header) then
                if lowercase(trim(to_text(txl_header.name))) is txl_wanted then
                    give back to_text(txl_header.value)
                end
            end
        end
        give back nothing
    end

    to header_values(txm_headers, txm_name)
        set txm_out to []
        if not is_list(txm_headers) then
            give back txm_out
        end
        set txm_wanted to lowercase(trim(to_text(txm_name)))
        for each txm_header in txm_headers
            if is_record(txm_header) then
                if lowercase(trim(to_text(txm_header.name))) is txm_wanted then
                    set txm_out to push(txm_out, to_text(txm_header.value))
                end
            end
        end
        give back txm_out
    end

    to header_add(txn_headers, txn_name, txn_value)
        set txn_out to []
        if is_list(txn_headers) then
            for each txn_header in txn_headers
                set txn_out to push(txn_out, txn_header)
            end
        end
        set txn_out to push(txn_out, {name: to_text(txn_name), value: to_text(txn_value)})
        give back txn_out
    end

    to header_remove(txp_headers, txp_name)
        set txp_out to []
        if not is_list(txp_headers) then
            give back txp_out
        end
        set txp_wanted to lowercase(trim(to_text(txp_name)))
        for each txp_header in txp_headers
            set txp_keep to yes
            if is_record(txp_header) then
                if lowercase(trim(to_text(txp_header.name))) is txp_wanted then
                    set txp_keep to no
                end
            end
            if txp_keep is yes then
                set txp_out to push(txp_out, txp_header)
            end
        end
        give back txp_out
    end

    to header_set(txo_headers, txo_name, txo_value)
        set txo_out to []
        set txo_found to no
        set txo_wanted to lowercase(trim(to_text(txo_name)))
        set txo_name_out to to_text(txo_name)
        if is_list(txo_headers) then
            for each txo_header in txo_headers
                set txo_keep to yes
                if is_record(txo_header) then
                    if lowercase(trim(to_text(txo_header.name))) is txo_wanted then
                        if txo_found is no then
                            set txo_name_out to to_text(txo_header.name)
                            set txo_out to push(txo_out, {name: txo_name_out, value: to_text(txo_value)})
                            set txo_found to yes
                        end
                        set txo_keep to no
                    end
                end
                if txo_keep is yes then
                    set txo_out to push(txo_out, txo_header)
                end
            end
        end
        if txo_found is no then
            set txo_out to push(txo_out, {name: txo_name_out, value: to_text(txo_value)})
        end
        give back txo_out
    end

    to header_has_token(txq_headers, txq_name, txq_token)
        set txq_wanted to lowercase(trim(to_text(txq_token)))
        for each txq_value in header_values(txq_headers, txq_name)
            for each txq_part in text.split(txq_value, ",")
                if lowercase(trim(txq_part)) is txq_wanted then
                    give back yes
                end
            end
        end
        give back no
    end

    to header_tokens(txr_headers, txr_name)
        set txr_out to []
        for each txr_value in header_values(txr_headers, txr_name)
            for each txr_part in text.split(txr_value, ",")
                set txr_clean to lowercase(trim(txr_part))
                if txr_clean is not "" then
                    set txr_out to push(txr_out, txr_clean)
                end
            end
        end
        give back txr_out
    end

    to hex_value(txs_char)
        if length(txs_char) is not 1 then
            give back nothing
        end
        give back text.index_of("0123456789abcdef", lowercase(txs_char))
    end

    to percent_decode(txt_text, txt_plus)
        if not is_text(txt_text) then
            give back nothing
        end
        set txt_bytes to []
        set txt_i to 0
        while txt_i < length(txt_text)
            set txt_ch to char_at(txt_text, txt_i)
            if txt_ch is "%" and txt_i + 2 < length(txt_text) then
                set txt_hi to hex_value(char_at(txt_text, txt_i + 1))
                set txt_lo to hex_value(char_at(txt_text, txt_i + 2))
                if txt_hi is not nothing and txt_lo is not nothing then
                    set txt_bytes to push(txt_bytes, txt_hi * 16 + txt_lo)
                    set txt_i to txt_i + 3
                else
                    for each txt_raw in bytes_from_text(txt_ch)
                        set txt_bytes to push(txt_bytes, txt_raw)
                    end
                    set txt_i to txt_i + 1
                end
            else if txt_ch is "+" and txt_plus is yes then
                set txt_bytes to push(txt_bytes, 32)
                set txt_i to txt_i + 1
            else
                for each txt_raw in bytes_from_text(txt_ch)
                    set txt_bytes to push(txt_bytes, txt_raw)
                end
                set txt_i to txt_i + 1
            end
        end
        set txt_decoded to nothing
        try
            set txt_decoded to bytes_text(txt_bytes)
        catch error
            give back nothing
        end
        give back txt_decoded
    end

    to query_get(txu_query, txu_name)
        if not is_text(txu_query) or not is_text(txu_name) then
            give back nothing
        end
        for each txu_part in text.split(txu_query, "&")
            if txu_part is not "" then
                set txu_eq to text.index_of(txu_part, "=")
                set txu_raw_name to txu_part
                set txu_raw_value to ""
                if txu_eq is not nothing then
                    set txu_raw_name to slice_safe(txu_part, 0, txu_eq)
                    set txu_raw_value to slice_safe(txu_part, txu_eq + 1, length(txu_part) - txu_eq - 1)
                end
                set txu_decoded_name to percent_decode(txu_raw_name, no)
                set txu_decoded_value to percent_decode(txu_raw_value, yes)
                if txu_decoded_name is nothing then
                    set txu_decoded_name to txu_raw_name
                end
                if txu_decoded_value is nothing then
                    set txu_decoded_value to txu_raw_value
                end
                if txu_decoded_name is txu_name then
                    give back txu_decoded_value
                end
            end
        end
        give back nothing
    end

    to cookie_get(txv_headers, txv_name)
        if not is_text(txv_name) then
            give back nothing
        end
        set txv_wanted to lowercase(trim(txv_name))
        for each txv_header in header_values(txv_headers, "cookie")
            for each txv_part in text.split(txv_header, ";")
                set txv_pair to trim(txv_part)
                set txv_eq to text.index_of(txv_pair, "=")
                if txv_eq is not nothing then
                    set txv_key to lowercase(trim(slice_safe(txv_pair, 0, txv_eq)))
                    if txv_key is txv_wanted then
                        set txv_raw to slice_safe(txv_pair, txv_eq + 1, length(txv_pair) - txv_eq - 1)
                        set txv_decoded to percent_decode(txv_raw, no)
                        if txv_decoded is nothing then
                            set txv_decoded to txv_raw
                        end
                        give back txv_decoded
                    end
                end
            end
        end
        give back nothing
    end

    to split_target(txw_target)
        set txw_value to txw_target
        if not is_text(txw_value) then
            set txw_value to "/"
        end
        set txw_pos to text.index_of(txw_value, "?")
        if txw_pos is nothing then
            give back {path: txw_value, query: ""}
        end
        give back {
            path: slice_safe(txw_value, 0, txw_pos),
            query: slice_safe(txw_value, txw_pos + 1, length(txw_value) - txw_pos - 1)
        }
    end

    to header_name_ok(txx_name)
        if not is_text(txx_name) then
            give back no
        end
        if txx_name is "" then
            give back no
        end
        set txx_i to 0
        while txx_i < length(txx_name)
            set txx_ch to char_at(txx_name, txx_i)
            if text.index_of(TT_HEADER_TOKEN_CHARS, txx_ch) is nothing then
                give back no
            end
            set txx_i to txx_i + 1
        end
        give back yes
    end

    to one_line(txy_text, txy_limit)
        if not is_text(txy_text) then
            give back ""
        end
        set txy_out to ""
        set txy_i to 0
        while txy_i < length(txy_text)
            set txy_ch to char_at(txy_text, txy_i)
            set txy_byte to bytes_from_text(txy_ch)[0]
            if txy_byte >= 32 and txy_byte is not 127 then
                set txy_out to txy_out + txy_ch
            else
                set txy_out to txy_out + " "
            end
            if txy_limit > 0 and length(txy_out) >= txy_limit then
                break
            end
            set txy_i to txy_i + 1
        end
        give back txy_out
    end
end
