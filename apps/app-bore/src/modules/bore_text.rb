// BoreText contains the small, dependency-free text, byte, and number helpers
// shared by the tunnel protocol, authenticator, and the deterministic relay.
//
// Every function uses a unique local-variable prefix because Redblue keeps the
// set names of a module in one shared namespace.
module BoreText
    constant BT_HEX_DIGITS to "0123456789abcdef"
    to slice_safe(bts_value, bts_start, bts_count)
        if not is_text(bts_value) then
            give back ""
        end
        set bts_start_ok to floor(bts_start)
        if bts_start_ok < 0 then
            set bts_start_ok to 0
        end
        if bts_start_ok > length(bts_value) then
            set bts_start_ok to length(bts_value)
        end
        set bts_count_ok to floor(bts_count)
        if bts_count_ok < 0 then
            set bts_count_ok to 0
        end
        set bts_stop to bts_start_ok + bts_count_ok
        if bts_stop > length(bts_value) then
            set bts_stop to length(bts_value)
        end
        if bts_stop < bts_start_ok then
            set bts_stop to bts_start_ok
        end
        give back text.slice(bts_value, bts_start_ok, bts_stop - bts_start_ok)
    end
    to char_at(bca_value, bca_index)
        if not is_text(bca_value) then
            give back ""
        end
        if bca_index < 0 or bca_index >= length(bca_value) then
            give back ""
        end
        give back text.slice(bca_value, bca_index, 1)
    end
    to byte_length(bbl_value)
        if not is_text(bbl_value) then
            give back 0
        end
        give back length(bytes.from_text(bbl_value))
    end
    to to_number_or(bno_value, bno_fallback)
        if is_number(bno_value) then
            give back bno_value
        end
        give back bno_fallback
    end
    to parse_int(bpi_text)
        if not is_text(bpi_text) then
            give back nothing
        end
        set bpi_clean to trim(bpi_text)
        if bpi_clean is "" then
            give back nothing
        end
        set bpi_value to nothing
        try
            set bpi_value to to_number(bpi_clean)
        catch error
            give back nothing
        end
        if not is_number(bpi_value) then
            give back nothing
        end
        if floor(bpi_value) is not bpi_value then
            give back nothing
        end
        give back bpi_value
    end
    to parse_uint(bpu_text)
        set bpu_value to parse_int(bpu_text)
        if bpu_value is nothing then
            give back nothing
        end
        if bpu_value < 0 then
            give back nothing
        end
        give back bpu_value
    end
    to clamp(bcl_value, bcl_low, bcl_high)
        if bcl_value < bcl_low then
            give back bcl_low
        end
        if bcl_value > bcl_high then
            give back bcl_high
        end
        give back bcl_value
    end
    to non_negative(bnn_value, bnn_fallback)
        if not is_number(bnn_value) then
            give back bnn_fallback
        end
        if bnn_value < 0 then
            give back 0
        end
        give back floor(bnn_value)
    end
    to positive_count(bpc_value, bpc_fallback)
        if not is_number(bpc_value) then
            give back bpc_fallback
        end
        set bpc_value_ok to floor(bpc_value)
        if bpc_value_ok < 1 then
            give back bpc_fallback
        end
        give back bpc_value_ok
    end
    to list_concat(blc_left, blc_right)
        set blc_out to []
        if is_list(blc_left) then
            for each blc_item in blc_left
                set blc_out to push(blc_out, blc_item)
            end
        end
        if is_list(blc_right) then
            for each blc_item in blc_right
                set blc_out to push(blc_out, blc_item)
            end
        end
        give back blc_out
    end
    to list_contains(bln_items, bln_wanted)
        if not is_list(bln_items) then
            give back no
        end
        for each bln_item in bln_items
            if bln_item is bln_wanted then
                give back yes
            end
        end
        give back no
    end
    to list_remove(blr_items, blr_wanted)
        set blr_out to []
        if is_list(blr_items) then
            for each blr_item in blr_items
                if blr_item is not blr_wanted then
                    set blr_out to push(blr_out, blr_item)
                end
            end
        end
        give back blr_out
    end
    to is_hex_text(iht_text)
        if not is_text(iht_text) then
            give back no
        end
        if length(iht_text) is 0 then
            give back no
        end
        set iht_i to 0
        while iht_i < length(iht_text)
            if text.index_of(BT_HEX_DIGITS, lowercase(char_at(iht_text, iht_i))) is nothing then
                give back no
            end
            set iht_i to iht_i + 1
        end
        give back yes
    end
    to hex_pad(bhp_value, bhp_width)
        set bhp_remaining to floor(bhp_value)
        if bhp_remaining < 0 then
            set bhp_remaining to 0
        end
        set bhp_out to ""
        set bhp_count to 0
        while bhp_count < bhp_width
            set bhp_digit to bhp_remaining % 16
            set bhp_out to char_at(BT_HEX_DIGITS, bhp_digit) + bhp_out
            set bhp_remaining to floor(bhp_remaining / 16)
            set bhp_count to bhp_count + 1
        end
        give back bhp_out
    end
    to counter_uuid(bcu_counter)
        set bcu_text to hex_pad(bcu_counter, 12)
        give back "00000000-0000-4000-8000-" + bcu_text
    end
    to is_uuid_text(iut_text)
        if not is_text(iut_text) then
            give back no
        end
        if length(iut_text) is not 36 then
            give back no
        end
        if char_at(iut_text, 8) is not "-" then
            give back no
        end
        if char_at(iut_text, 13) is not "-" then
            give back no
        end
        if char_at(iut_text, 18) is not "-" then
            give back no
        end
        if char_at(iut_text, 23) is not "-" then
            give back no
        end
        set iut_i to 0
        while iut_i < length(iut_text)
            if iut_i is not 8 and iut_i is not 13 and iut_i is not 18 and iut_i is not 23 then
                set iut_char to lowercase(char_at(iut_text, iut_i))
                if text.index_of(BT_HEX_DIGITS, iut_char) is nothing then
                    give back no
                end
            end
            set iut_i to iut_i + 1
        end
        give back yes
    end
    to safe_message(bms_value, bms_limit)
        if not is_text(bms_value) then
            give back ""
        end
        set bms_limit_ok to bms_limit
        if not is_number(bms_limit_ok) or bms_limit_ok < 1 then
            set bms_limit_ok to 512
        end
        set bms_clean to text.replace(bms_value, "\r", " ")
        set bms_clean to text.replace(bms_clean, "\n", " ")
        set bms_clean to text.replace(bms_clean, bytes_text([0]), " ")
        if byte_length(bms_clean) <= bms_limit_ok then
            give back bms_clean
        end
        set bms_out to ""
        set bms_bytes to 0
        set bms_i to 0
        while bms_i < length(bms_clean)
            set bms_char to char_at(bms_clean, bms_i)
            set bms_char_bytes to byte_length(bms_char)
            if bms_bytes + bms_char_bytes > bms_limit_ok then
                give back bms_out
            end
            set bms_out to bms_out + bms_char
            set bms_bytes to bms_bytes + bms_char_bytes
            set bms_i to bms_i + 1
        end
        give back bms_out
    end
end
