module ApiRequests
    constant MAX_REQUEST_RETRIES to 10
    constant MAX_REQUEST_RETRY_DELAY to 60
    constant MAX_SUITE_FILE_BYTES to 8388608
    constant MAX_SUITE_REQUESTS to 100000
    constant MAX_REQUEST_ASSERTIONS to 512
    constant MAX_SUITE_ASSERTIONS to 100000
    constant MAX_CLONE_NODES to 200000
    constant MAX_CLONE_BYTES to 16777216
    constant MAX_SUITE_CLONE_NODES to 500000
    constant MAX_SUITE_CLONE_BYTES to 33554432
    constant MAX_RESPONSE_BYTES to 1048576
    constant MAX_RESPONSE_CHARS to 262144
    constant MAX_JSON_DEPTH to 64
    constant MAX_JSON_NODES to 1000000
    constant MAX_JSON_NUMBER_CHARS to 128
    constant DEFAULT_NETWORK_TIMEOUT_NOTE to "core network API has no timeout option; see docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md"
    to is_finite_number(ifn_value)
        if is_number(ifn_value) is no then
            give back no
        end
        if ifn_value is not ifn_value then
            give back no
        end
        if ifn_value - ifn_value is not 0 then
            give back no
        end
        give back yes
    end
    to code_unit(code_value)
        if is_finite_number(code_value) is no then
            give back 0
        end
        set code_floor to math.floor(code_value)
        if is_finite_number(code_floor) is no then
            give back 0
        end
        give back code_floor
    end
    to utf8_codepoint(uc_value)
        if is_text(uc_value) is no then
            give back -1
        end
        set uc_bytes to bytes.from_text(uc_value)
        set uc_count to length(uc_bytes)
        if uc_count <= 0 then
            give back 0
        end
        if uc_count is 1 then
            set uc_b0 to uc_bytes[0]
            if uc_b0 < 128 then
                give back uc_b0
            end
            give back -1
        end
        if uc_count is 2 then
            set uc_b0 to uc_bytes[0]
            set uc_b1 to uc_bytes[1]
            if uc_b0 < 194 or uc_b0 > 223 then
                give back -1
            end
            if uc_b1 < 128 or uc_b1 > 191 then
                give back -1
            end
            give back uc_b0 % 32 * 64 + uc_b1 % 64
        end
        if uc_count is 3 then
            set uc_b0 to uc_bytes[0]
            set uc_b1 to uc_bytes[1]
            set uc_b2 to uc_bytes[2]
            if uc_b0 < 224 or uc_b0 > 239 then
                give back -1
            end
            if uc_b1 < 128 or uc_b1 > 191 then
                give back -1
            end
            if uc_b2 < 128 or uc_b2 > 191 then
                give back -1
            end
            if uc_b0 is 224 and uc_b1 < 160 then
                give back -1
            end
            if uc_b0 is 237 and uc_b1 > 159 then
                give back -1
            end
            give back uc_b0 % 16 * 4096 + uc_b1 % 64 * 64 + uc_b2 % 64
        end
        if uc_count is 4 then
            set uc_b0 to uc_bytes[0]
            set uc_b1 to uc_bytes[1]
            set uc_b2 to uc_bytes[2]
            set uc_b3 to uc_bytes[3]
            if uc_b0 < 240 or uc_b0 > 244 then
                give back -1
            end
            if uc_b1 < 128 or uc_b1 > 191 then
                give back -1
            end
            if uc_b2 < 128 or uc_b2 > 191 then
                give back -1
            end
            if uc_b3 < 128 or uc_b3 > 191 then
                give back -1
            end
            if uc_b0 is 240 and uc_b1 < 144 then
                give back -1
            end
            if uc_b0 is 244 and uc_b1 > 143 then
                give back -1
            end
            give back uc_b0 % 8 * 262144 + uc_b1 % 64 * 4096 + uc_b2 % 64 * 64 + uc_b3 % 64
        end
        give back -1
    end
    to unsafe_url_codepoint(uc_value)
        set uu_code to code_unit(uc_value)
        if uu_code <= 32 then
            give back yes
        end
        if uu_code is 127 then
            give back yes
        end
        if uu_code >= 128 and uu_code <= 159 then
            give back yes
        end
        if uu_code is 173 or uu_code is 1564 then
            give back yes
        end
        if uu_code >= 8203 and uu_code <= 8207 then
            give back yes
        end
        if uu_code >= 8232 and uu_code <= 8238 then
            give back yes
        end
        if uu_code >= 8288 and uu_code <= 8297 then
            give back yes
        end
        if uu_code is 65279 then
            give back yes
        end
        if uu_code >= 65529 and uu_code <= 65531 then
            give back yes
        end
        give back no
    end
    to url_has_forbidden_characters(uh_value)
        set uh_source to to_text(uh_value)
        set uh_index to 0
        while uh_index < length(uh_source)
            set uh_char to text.slice(uh_source, uh_index, 1)
            if unsafe_url_codepoint(utf8_codepoint(uh_char)) is yes then
                give back yes
            end
            set uh_index to uh_index + 1
        end
        give back no
    end
    to url_first_index(ufi_text, ufi_needles, ufi_fallback)
        set ufi_best to ufi_fallback
        for each ufi_needle in ufi_needles
            set ufi_found to text.index_of(ufi_text, ufi_needle)
            if ufi_found is not nothing then
                if ufi_found < ufi_best then
                    set ufi_best to ufi_found
                end
            end
        end
        give back ufi_best
    end
    to url_port_valid(upv_port)
        if upv_port is "" then
            give back no
        end
        if regex.is_match(upv_port, "^[0-9]+$") is no then
            give back no
        end
        set upv_number to nothing
        try
            set upv_number to to_number(upv_port)
        catch upv_error
            give back no
        end
        if upv_number < 1 or upv_number > 65535 then
            give back no
        end
        give back yes
    end
    to url_host_valid(uhv_host)
        if uhv_host is "" then
            give back no
        end
        if regex.is_match(uhv_host, "^[.]+$") then
            give back no
        end
        if starts_with(uhv_host, ".") then
            give back no
        end
        if contains(uhv_host, "..") then
            give back no
        end
        set uhv_i to 0
        while uhv_i < length(uhv_host)
            set uhv_char to text.slice(uhv_host, uhv_i, 1)
            if uhv_char is "\\" or uhv_char is "\"" or uhv_char is "'" or uhv_char is "<" or uhv_char is ">" or uhv_char is "`" or uhv_char is "{" or uhv_char is "}" or uhv_char is "|" or uhv_char is "^" or uhv_char is "[" or uhv_char is "]" or uhv_char is "%" then
                give back no
            end
            set uhv_i to uhv_i + 1
        end
        give back yes
    end
    to url_digit_value(udv_ch, udv_base)
        if is_text(udv_ch) is no then
            give back -1
        end
        set udv_lower to lowercase(udv_ch)
        set udv_pos to text.index_of("0123456789abcdef", udv_lower)
        if udv_pos is nothing then
            give back -1
        end
        if udv_pos >= udv_base then
            give back -1
        end
        give back udv_pos
    end
    to url_parse_uint(upu_text, upu_base, upu_limit)
        if is_text(upu_text) is no or upu_text is "" then
            give back {ok: no, value: 0}
        end
        set upu_out to 0
        set upu_i to 0
        while upu_i < length(upu_text)
            set upu_digit to url_digit_value(text.slice(upu_text, upu_i, 1), upu_base)
            if upu_digit < 0 then
                give back {ok: no, value: 0}
            end
            if upu_out > math.floor((upu_limit - upu_digit) / upu_base) then
                give back {ok: no, value: 0}
            end
            set upu_out to upu_out * upu_base + upu_digit
            set upu_i to upu_i + 1
        end
        give back {ok: yes, value: upu_out}
    end
    to url_ipv4_parse(uip_host)
        if is_text(uip_host) is no then
            give back {ok: no, octets: []}
        end
        set uip_parts to text.split(uip_host, ".")
        if length(uip_parts) < 1 or length(uip_parts) > 4 then
            give back {ok: no, octets: []}
        end
        set uip_nums to []
        for each uip_part in uip_parts
            if uip_part is "" then
                give back {ok: no, octets: []}
            end
            set uip_base to 10
            set uip_digits to uip_part
            if starts_with(lowercase(uip_part), "0x") then
                set uip_base to 16
                set uip_digits to text.slice(uip_part, 2, length(uip_part) - 2)
                if uip_digits is "" then
                    give back {ok: no, octets: []}
                end
            else if length(uip_part) > 1 and starts_with(uip_part, "0") then
                set uip_base to 8
                set uip_digits to text.slice(uip_part, 1, length(uip_part) - 1)
            end
            set uip_parsed to url_parse_uint(uip_digits, uip_base, 4294967295)
            if uip_parsed.ok is no then
                give back {ok: no, octets: []}
            end
            append("uip_nums", uip_parsed.value)
        end
        set uip_count to length(uip_nums)
        set uip_i to 0
        while uip_i < uip_count - 1
            if uip_nums[uip_i] > 255 then
                give back {ok: no, octets: []}
            end
            set uip_i to uip_i + 1
        end
        set uip_tail_max to 4294967295
        if uip_count is 2 then
            set uip_tail_max to 16777215
        else if uip_count is 3 then
            set uip_tail_max to 65535
        else if uip_count is 4 then
            set uip_tail_max to 255
        end
        if uip_nums[uip_count - 1] > uip_tail_max then
            give back {ok: no, octets: []}
        end
        set uip_value to 0
        set uip_i to 0
        while uip_i < uip_count - 1
            set uip_value to uip_value * 256 + uip_nums[uip_i]
            set uip_i to uip_i + 1
        end
        set uip_value to uip_value * (uip_tail_max + 1) + uip_nums[uip_count - 1]
        set uip_a to math.floor(uip_value / 16777216) % 256
        set uip_b to math.floor(uip_value / 65536) % 256
        set uip_c to math.floor(uip_value / 256) % 256
        set uip_d to uip_value % 256
        give back {ok: yes, octets: [uip_a, uip_b, uip_c, uip_d]}
    end
    to url_ipv4_octets_private(uop_octets)
        if is_list(uop_octets) is no then
            give back yes
        end
        if length(uop_octets) is not 4 then
            give back yes
        end
        set uip_a to uop_octets[0]
        set uip_b to uop_octets[1]
        set uip_c to uop_octets[2]
        if uip_a is 0 or uip_a is 10 or uip_a is 127 then
            give back yes
        end
        if uip_a is 169 and uip_b is 254 then
            give back yes
        end
        if uip_a is 172 and uip_b >= 16 and uip_b <= 31 then
            give back yes
        end
        if uip_a is 192 and uip_b is 168 then
            give back yes
        end
        if uip_a is 100 and uip_b >= 64 and uip_b <= 127 then
            give back yes
        end
        if uip_a is 192 and uip_b is 0 and uip_c is 0 then
            give back yes
        end
        if uip_a is 192 and uip_b is 0 and uip_c is 2 then
            give back yes
        end
        if uip_a is 192 and uip_b is 88 and uip_c is 99 then
            give back yes
        end
        if uip_a is 198 and uip_b >= 18 and uip_b <= 19 then
            give back yes
        end
        if uip_a is 198 and uip_b is 51 and uip_c is 100 then
            give back yes
        end
        if uip_a is 203 and uip_b is 0 and uip_c is 113 then
            give back yes
        end
        if uip_a >= 224 then
            give back yes
        end
        give back no
    end
    to url_ipv4_private(uip_host)
        set uip_parsed to url_ipv4_parse(uip_host)
        if uip_parsed.ok is no then
            give back yes
        end
        give back url_ipv4_octets_private(uip_parsed.octets)
    end
    to url_ipv6_side(uis_side, uis_allow_v4)
        set uis_groups to []
        if is_text(uis_side) is no then
            give back {ok: no, groups: []}
        end
        if uis_side is "" then
            give back {ok: yes, groups: uis_groups}
        end
        set uis_parts to text.split(uis_side, ":")
        set uis_i to 0
        while uis_i < length(uis_parts)
            set uis_part to uis_parts[uis_i]
            if uis_part is "" then
                give back {ok: no, groups: []}
            end
            if contains(uis_part, ".") then
                if uis_allow_v4 is no or uis_i is not length(uis_parts) - 1 then
                    give back {ok: no, groups: []}
                end
                set uis_v4 to url_ipv4_parse(uis_part)
                if uis_v4.ok is no then
                    give back {ok: no, groups: []}
                end
                set uis_hi to uis_v4.octets[0] * 256 + uis_v4.octets[1]
                set uis_lo to uis_v4.octets[2] * 256 + uis_v4.octets[3]
                append("uis_groups", uis_hi)
                append("uis_groups", uis_lo)
            else
                if length(uis_part) > 4 then
                    give back {ok: no, groups: []}
                end
                set uis_parsed to url_parse_uint(uis_part, 16, 65535)
                if uis_parsed.ok is no then
                    give back {ok: no, groups: []}
                end
                append("uis_groups", uis_parsed.value)
            end
            set uis_i to uis_i + 1
        end
        give back {ok: yes, groups: uis_groups}
    end
    to url_ipv6_parse(uip_host)
        if is_text(uip_host) is no then
            give back {ok: no, groups: []}
        end
        set uip_lower to lowercase(uip_host)
        if uip_lower is "" or contains(uip_lower, "%") then
            give back {ok: no, groups: []}
        end
        set uip_double to text.index_of(uip_lower, "::")
        if uip_double is nothing then
            if contains(uip_lower, ":::") then
                give back {ok: no, groups: []}
            end
            set uip_whole to url_ipv6_side(uip_lower, yes)
            if uip_whole.ok is no or length(uip_whole.groups) is not 8 then
                give back {ok: no, groups: []}
            end
            give back {ok: yes, groups: uip_whole.groups}
        end
        set uip_after to text.slice(uip_lower, uip_double + 2, length(uip_lower) - uip_double - 2)
        if contains(uip_after, "::") then
            give back {ok: no, groups: []}
        end
        set uip_left_text to text.slice(uip_lower, 0, uip_double)
        set uip_left to url_ipv6_side(uip_left_text, no)
        if uip_left.ok is no then
            give back {ok: no, groups: []}
        end
        set uip_right_v4 to no
        if contains(uip_after, ".") then
            set uip_right_v4 to yes
        end
        set uip_right to url_ipv6_side(uip_after, uip_right_v4)
        if uip_right.ok is no then
            give back {ok: no, groups: []}
        end
        if length(uip_left.groups) + length(uip_right.groups) >= 8 then
            give back {ok: no, groups: []}
        end
        set uip_groups to []
        for each uip_g in uip_left.groups
            append("uip_groups", uip_g)
        end
        set uip_zeros to 8 - length(uip_left.groups) - length(uip_right.groups)
        set uip_z to 0
        while uip_z < uip_zeros
            append("uip_groups", 0)
            set uip_z to uip_z + 1
        end
        for each uip_g2 in uip_right.groups
            append("uip_groups", uip_g2)
        end
        if length(uip_groups) is not 8 then
            give back {ok: no, groups: []}
        end
        give back {ok: yes, groups: uip_groups}
    end
    to url_ipv6_groups_private(u6g_groups)
        if is_list(u6g_groups) is no then
            give back yes
        end
        if length(u6g_groups) is not 8 then
            give back yes
        end
        set u6g_g0 to u6g_groups[0]
        set u6g_g1 to u6g_groups[1]
        set u6g_all_zero to yes
        for each u6g_g in u6g_groups
            if u6g_g is not 0 then
                set u6g_all_zero to no
            end
        end
        if u6g_all_zero is yes then
            give back yes
        end
        if u6g_g0 is 0 and u6g_g1 is 0 and u6g_groups[2] is 0 and u6g_groups[3] is 0 and u6g_groups[4] is 0 then
            if u6g_groups[5] is 0 and u6g_groups[6] is 0 and u6g_groups[7] is 1 then
                give back yes
            end
            if u6g_groups[5] is 0 or u6g_groups[5] is 65535 then
                set u6g_v4 to [math.floor(u6g_groups[6] / 256) % 256, u6g_groups[6] % 256, math.floor(u6g_groups[7] / 256) % 256, u6g_groups[7] % 256]
                give back url_ipv4_octets_private(u6g_v4)
            end
        end
        if u6g_g0 is 100 and u6g_g1 is 0 and u6g_groups[2] is 0 and u6g_groups[3] is 0 then
            give back yes
        end
        if u6g_g0 is 100 and u6g_g1 is 65435 then
            set u6g_nat64 to [math.floor(u6g_groups[6] / 256) % 256, u6g_groups[6] % 256, math.floor(u6g_groups[7] / 256) % 256, u6g_groups[7] % 256]
            give back url_ipv4_octets_private(u6g_nat64)
        end
        if u6g_g0 is 8194 then
            set u6g_6to4 to [math.floor(u6g_g1 / 256) % 256, u6g_g1 % 256, math.floor(u6g_groups[2] / 256) % 256, u6g_groups[2] % 256]
            give back url_ipv4_octets_private(u6g_6to4)
        end
        if u6g_g0 is 256 and u6g_g1 is 0 and u6g_groups[2] is 0 and u6g_groups[3] is 0 then
            give back yes
        end
        if math.floor(u6g_g0 / 8192) is not 1 then
            give back yes
        end
        if u6g_g0 is 8193 and u6g_g1 is 0 then
            give back yes
        end
        give back no
    end
    to url_host_is_private(uhp_host)
        set uhp_lower to lowercase(trim(to_text(uhp_host)))
        if ends_with(uhp_lower, ".") then
            set uhp_lower to text.slice(uhp_lower, 0, length(uhp_lower) - 1)
        end
        if uhp_lower is "" then
            give back yes
        end
        if ends_with(uhp_lower, ".") then
            give back yes
        end
        if uhp_lower is "localhost" or uhp_lower is "localhost.localdomain" or uhp_lower is "ip6-localhost" or uhp_lower is "ip6-loopback" or uhp_lower is "metadata.google.internal" or uhp_lower is "metadata" then
            give back yes
        end
        if ends_with(uhp_lower, ".localhost") or ends_with(uhp_lower, ".local") or ends_with(uhp_lower, ".internal") or ends_with(uhp_lower, ".home.arpa") then
            give back yes
        end
        if contains(uhp_lower, ":") then
            set uhp_v6 to url_ipv6_parse(uhp_lower)
            if uhp_v6.ok is no then
                give back yes
            end
            give back url_ipv6_groups_private(uhp_v6.groups)
        end
        set uhp_numeric_like to no
        if regex.is_match(uhp_lower, "^([0-9]+|0[xX][0-9a-fA-F]+)(\\.([0-9]+|0[xX][0-9a-fA-F]+))*$") then
            set uhp_numeric_like to yes
        end
        if uhp_numeric_like is yes then
            give back url_ipv4_private(uhp_lower)
        end
        give back no
    end
    to url_authority_checked(uac_rest, uac_index)
        set uac_end to url_first_index(uac_rest, ["/", "?", "#"], length(uac_rest))
        set uac_authority to text.slice(uac_rest, 0, uac_end)
        if uac_authority is "" then
            give back {ok: no, error: "request " + to_text(uac_index) + " url must include a host"}
        end
        set uac_hostport to uac_authority
        set uac_search to 0
        while uac_search < length(uac_authority)
            set uac_rel to text.index_of(text.slice(uac_authority, uac_search, length(uac_authority) - uac_search), "@")
            if uac_rel is nothing then
                break
            end
            set uac_search to uac_search + uac_rel + 1
            set uac_hostport to text.slice(uac_authority, uac_search, length(uac_authority) - uac_search)
        end
        if uac_hostport is "" then
            give back {ok: no, error: "request " + to_text(uac_index) + " url must include a host"}
        end
        set uac_host to uac_hostport
        set uac_port to ""
        set uac_port_present to no
        if starts_with(uac_hostport, "[") then
            set uac_close to text.index_of(uac_hostport, "]")
            if uac_close is nothing then
                give back {ok: no, error: "request " + to_text(uac_index) + " url has an invalid host"}
            end
            set uac_host to text.slice(uac_hostport, 1, uac_close - 1)
            set uac_after to text.slice(uac_hostport, uac_close + 1, length(uac_hostport) - uac_close - 1)
            if uac_after is not "" then
                if starts_with(uac_after, ":") is no then
                    give back {ok: no, error: "request " + to_text(uac_index) + " url has an invalid host"}
                end
                set uac_port to text.slice(uac_after, 1, length(uac_after) - 1)
                set uac_port_present to yes
            end
        else
            set uac_colon to text.index_of(uac_hostport, ":")
            if uac_colon is not nothing then
                set uac_host to text.slice(uac_hostport, 0, uac_colon)
                set uac_port to text.slice(uac_hostport, uac_colon + 1, length(uac_hostport) - uac_colon - 1)
                set uac_port_present to yes
                if text.index_of(uac_port, ":") is not nothing then
                    give back {ok: no, error: "request " + to_text(uac_index) + " url has an invalid host"}
                end
            end
        end
        if url_host_valid(uac_host) is no then
            give back {ok: no, error: "request " + to_text(uac_index) + " url has an invalid host"}
        end
        if uac_port_present is yes then
            if url_port_valid(uac_port) is no then
                give back {ok: no, error: "request " + to_text(uac_index) + " url has an invalid port"}
            end
        end
        give back {ok: yes, host: uac_host, error: nothing}
    end
    to json_expand_exponent(je_token)
        if is_text(je_token) is no then
            give back nothing
        end
        set je_lower to lowercase(je_token)
        set je_pos to text.index_of(je_lower, "e")
        if je_pos is nothing then
            give back je_token
        end
        set je_mantissa to text.slice(je_token, 0, je_pos)
        set je_exp_text to text.slice(je_token, je_pos + 1, length(je_token) - je_pos - 1)
        if je_exp_text is "" then
            give back nothing
        end
        set je_exp_clean to je_exp_text
        if starts_with(je_exp_clean, "+") or starts_with(je_exp_clean, "-") then
            set je_exp_clean to text.slice(je_exp_clean, 1, length(je_exp_clean) - 1)
        end
        if je_exp_clean is "" or regex.is_match(je_exp_clean, "^[0-9]+$") is no then
            give back nothing
        end
        if length(je_exp_clean) > 6 then
            give back nothing
        end
        set je_exp to nothing
        try
            set je_exp to math.floor(to_number(je_exp_text))
        catch je_exp_error
            give back nothing
        end
        if is_finite_number(je_exp) is no then
            give back nothing
        end
        if je_exp < -400 or je_exp > 400 then
            give back nothing
        end
        set je_sign to ""
        set je_body to je_mantissa
        if starts_with(je_body, "-") then
            set je_sign to "-"
            set je_body to text.slice(je_body, 1, length(je_body) - 1)
        end
        set je_dot to text.index_of(je_body, ".")
        set je_int_part to je_body
        set je_frac_part to ""
        if je_dot is not nothing then
            set je_int_part to text.slice(je_body, 0, je_dot)
            set je_frac_part to text.slice(je_body, je_dot + 1, length(je_body) - je_dot - 1)
        end
        set je_digits to je_int_part + je_frac_part
        set je_point to length(je_int_part) + je_exp
        if je_point <= 0 then
            set je_zero_count to -je_point
            if je_zero_count > 400 then
                give back nothing
            end
            set je_pad to ""
            set je_i to 0
            while je_i < je_zero_count
                set je_pad to je_pad + "0"
                set je_i to je_i + 1
            end
            set je_out to je_sign + "0." + je_pad + je_digits
        else if je_point >= length(je_digits) then
            set je_pad_len to je_point - length(je_digits)
            if je_pad_len > 400 then
                give back nothing
            end
            set je_pad to ""
            set je_i to 0
            while je_i < je_pad_len
                set je_pad to je_pad + "0"
                set je_i to je_i + 1
            end
            set je_out to je_sign + je_digits + je_pad
        else
            set je_out to je_sign + text.slice(je_digits, 0, je_point) + "." + text.slice(je_digits, je_point, length(je_digits) - je_point)
        end
        if length(je_out) > MAX_JSON_NUMBER_CHARS then
            give back nothing
        end
        give back je_out
    end
    to json_number_safe(jn_token)
        if is_text(jn_token) is no then
            give back no
        end
        if length(jn_token) <= 0 or length(jn_token) > MAX_JSON_NUMBER_CHARS then
            give back no
        end
        if regex.is_match(jn_token, "^-?(0|[1-9][0-9]*)(\\.[0-9]+)?([eE][+-]?[0-9]+)?$") is no then
            give back no
        end
        set jn_plain to json_expand_exponent(jn_token)
        if jn_plain is nothing then
            give back no
        end
        if length(jn_plain) > MAX_JSON_NUMBER_CHARS then
            give back no
        end
        set jn_decimal to nothing
        try
            set jn_decimal to decimal.from_text(jn_plain)
        catch jn_parse_error
            give back no
        end
        set jn_number to nothing
        try
            set jn_number to decimal.to_number(jn_decimal)
        catch jn_number_error
            give back no
        end
        if is_finite_number(jn_number) is no then
            give back no
        end
        set jn_round to decimal.from_number(jn_number)
        if jn_round == jn_decimal then
            give back yes
        end
        give back no
    end
    to json_text_safe_small(jts_text, jts_max_depth, jts_max_nodes)
        if is_text(jts_text) is no then
            give back {ok: no, error: "JSON input must be text"}
        end
        set jts_depth to 0
        set jts_nodes to 0
        set jts_i to 0
        set jts_size to length(jts_text)
        while jts_i < jts_size
            set jts_char to text.slice(jts_text, jts_i, 1)
            if jts_char is " " or jts_char is "\t" or jts_char is "\n" or jts_char is "\r" then
                set jts_i to jts_i + 1
            else if jts_char is "{" or jts_char is "[" then
                set jts_depth to jts_depth + 1
                if jts_depth > jts_max_depth then
                    give back {ok: no, error: "JSON nesting is too deep"}
                end
                set jts_nodes to jts_nodes + 1
                if jts_nodes > jts_max_nodes then
                    give back {ok: no, error: "JSON contains too many values"}
                end
                set jts_i to jts_i + 1
            else if jts_char is "}" or jts_char is "]" then
                set jts_depth to jts_depth - 1
                if jts_depth < 0 then
                    give back {ok: no, error: "JSON brackets are unbalanced"}
                end
                set jts_i to jts_i + 1
            else if jts_char is "," or jts_char is ":" then
                set jts_i to jts_i + 1
            else if jts_char is "\"" then
                set jts_nodes to jts_nodes + 1
                if jts_nodes > jts_max_nodes then
                    give back {ok: no, error: "JSON contains too many values"}
                end
                set jts_i to jts_i + 1
                set jts_closed to no
                while jts_i < jts_size
                    set jts_inner to text.slice(jts_text, jts_i, 1)
                    if jts_inner is "\\" then
                        if jts_i + 1 >= jts_size then
                            give back {ok: no, error: "JSON string escape is truncated"}
                        end
                        set jts_i to jts_i + 2
                    else if jts_inner is "\"" then
                        set jts_i to jts_i + 1
                        set jts_closed to yes
                        break
                    else
                        set jts_i to jts_i + 1
                    end
                end
                if jts_closed is no then
                    give back {ok: no, error: "JSON string is not terminated"}
                end
            else
                set jts_start to jts_i
                while jts_i < jts_size
                    set jts_inner to text.slice(jts_text, jts_i, 1)
                    if jts_inner is " " or jts_inner is "\t" or jts_inner is "\n" or jts_inner is "\r" or jts_inner is "," or jts_inner is "}" or jts_inner is "]" or jts_inner is ":" or jts_inner is "[" or jts_inner is "{" or jts_inner is "\"" then
                        break
                    end
                    set jts_i to jts_i + 1
                end
                if jts_i is jts_start then
                    give back {ok: no, error: "JSON token is empty"}
                end
                set jts_token to text.slice(jts_text, jts_start, jts_i - jts_start)
                set jts_nodes to jts_nodes + 1
                if jts_nodes > jts_max_nodes then
                    give back {ok: no, error: "JSON contains too many values"}
                end
                if jts_token is not "true" and jts_token is not "false" and jts_token is not "null" then
                    if json_number_safe(jts_token) is no then
                        if regex.is_match(jts_token, "^-?(0|[1-9][0-9]*)(\\.[0-9]+)?([eE][+-]?[0-9]+)?$") then
                            give back {ok: no, error: "JSON number cannot be represented exactly or is out of range"}
                        end
                        give back {ok: no, error: "JSON contains an invalid token"}
                    end
                end
            end
        end
        if jts_depth is not 0 then
            give back {ok: no, error: "JSON brackets are unbalanced"}
        end
        give back {ok: yes, error: nothing}
    end
    to json_text_safe(jt_text, jt_max_depth, jt_max_nodes)
        if is_text(jt_text) is no then
            give back {ok: no, error: "JSON input must be text"}
        end
        if length(jt_text) <= 2048 then
            give back json_text_safe_small(jt_text, jt_max_depth, jt_max_nodes)
        end
        set jt_masked to regex.replace(jt_text, "\"(?:[^\"\\\\]|\\\\.)*\"", "\"S\"")
        if text.count(jt_masked, "\"") is not 2 * text.count(jt_masked, "\"S\"") then
            give back {ok: no, error: "JSON string is not terminated"}
        end
        set jt_flat to regex.replace(jt_masked, "[ \\t\\r\\n]+", "\n")
        set jt_flat to regex.replace(jt_flat, "(\\{|\\}|\\[|\\]|,|:)", "\n$1\n")
        set jt_depth to 0
        set jt_nodes to 0
        for each jt_chunk in text.split(jt_flat, "\n")
            set jt_token to trim(jt_chunk)
            if jt_token is not "" then
                if jt_token is "{" or jt_token is "[" then
                    set jt_depth to jt_depth + 1
                    if jt_depth > jt_max_depth then
                        give back {ok: no, error: "JSON nesting is too deep"}
                    end
                    set jt_nodes to jt_nodes + 1
                    if jt_nodes > jt_max_nodes then
                        give back {ok: no, error: "JSON contains too many values"}
                    end
                else if jt_token is "}" or jt_token is "]" then
                    set jt_depth to jt_depth - 1
                    if jt_depth < 0 then
                        give back {ok: no, error: "JSON brackets are unbalanced"}
                    end
                else if jt_token is "," or jt_token is ":" then
                    set jt_token to jt_token
                else
                    set jt_nodes to jt_nodes + 1
                    if jt_nodes > jt_max_nodes then
                        give back {ok: no, error: "JSON contains too many values"}
                    end
                    if jt_token is not "\"S\"" and jt_token is not "true" and jt_token is not "false" and jt_token is not "null" then
                        if json_number_safe(jt_token) is no then
                            if regex.is_match(jt_token, "^-?(0|[1-9][0-9]*)(\\.[0-9]+)?([eE][+-]?[0-9]+)?$") then
                                give back {ok: no, error: "JSON number cannot be represented exactly or is out of range"}
                            end
                            give back {ok: no, error: "JSON contains an invalid token"}
                        end
                    end
                end
            end
        end
        if jt_depth is not 0 then
            give back {ok: no, error: "JSON brackets are unbalanced"}
        end
        give back {ok: yes, error: nothing}
    end
    to json_parse_safe(jp_text, jp_max_depth, jp_max_nodes)
        set jp_depth to MAX_JSON_DEPTH
        if is_number(jp_max_depth) and is_finite_number(jp_max_depth) then
            if jp_max_depth > 0 then
                set jp_depth to math.floor(jp_max_depth)
            end
        end
        set jp_nodes to MAX_JSON_NODES
        if is_number(jp_max_nodes) and is_finite_number(jp_max_nodes) then
            if jp_max_nodes > 0 then
                set jp_nodes to math.floor(jp_max_nodes)
            end
        end
        set jp_preflight to json_text_safe(jp_text, jp_depth, jp_nodes)
        if jp_preflight.ok is no then
            give back {ok: no, value: nothing, error: jp_preflight.error}
        end
        set jp_value to nothing
        try
            set jp_value to json.parse(jp_text)
        catch jp_error
            give back {ok: no, value: nothing, error: to_text(jp_error)}
        end
        give back {ok: yes, value: jp_value, error: nothing}
    end
    to clone_value_budgeted(cvb_value, cvb_depth, cvb_max_nodes, cvb_max_bytes)
        set cvb_tasks to collections.deque()
        set cvb_tasks to collections.push_right(cvb_tasks, {kind: "visit", value: cvb_value, depth: 0})
        set cvb_results to collections.deque()
        set cvb_nodes to 0
        set cvb_bytes to 0
        while length(cvb_tasks) > 0
            set cvb_pop to collections.pop_right(cvb_tasks)
            set cvb_tasks to cvb_pop.deque
            set cvb_task to cvb_pop.value
            if cvb_task.kind is "visit" then
                if cvb_task.depth > 64 then
                    give back {ok: no, value: nothing, error: "value nesting exceeds maximum depth of 64", nodes: cvb_nodes, bytes: cvb_bytes}
                end
                set cvb_nodes to cvb_nodes + 1
                if cvb_nodes > cvb_max_nodes then
                    give back {ok: no, value: nothing, error: "value exceeds maximum clone node count", nodes: cvb_nodes, bytes: cvb_bytes}
                end
                if is_text(cvb_task.value) then
                    set cvb_bytes to cvb_bytes + length(bytes.from_text(cvb_task.value)) + 8
                else if is_list(cvb_task.value) then
                    set cvb_bytes to cvb_bytes + 16
                else if is_record(cvb_task.value) then
                    set cvb_bytes to cvb_bytes + 16
                    set cvb_key_list to keys(cvb_task.value)
                    for each cvb_key in cvb_key_list
                        set cvb_bytes to cvb_bytes + length(bytes.from_text(cvb_key))
                    end
                else
                    set cvb_bytes to cvb_bytes + 8
                end
                if cvb_bytes > cvb_max_bytes then
                    give back {ok: no, value: nothing, error: "value exceeds maximum clone byte budget", nodes: cvb_nodes, bytes: cvb_bytes}
                end
                if is_record(cvb_task.value) then
                    set cvb_rkeys to keys(cvb_task.value)
                    set cvb_tasks to collections.push_right(cvb_tasks, {kind: "build_record", keys: cvb_rkeys, count: length(cvb_rkeys)})
                    for each cvb_rkey in cvb_rkeys
                        set cvb_tasks to collections.push_right(cvb_tasks, {kind: "visit", value: collections.field(cvb_task.value, cvb_rkey), depth: cvb_task.depth + 1})
                    end
                else if is_list(cvb_task.value) then
                    set cvb_tasks to collections.push_right(cvb_tasks, {kind: "build_list", count: length(cvb_task.value)})
                    for each cvb_item in cvb_task.value
                        set cvb_tasks to collections.push_right(cvb_tasks, {kind: "visit", value: cvb_item, depth: cvb_task.depth + 1})
                    end
                else
                    set cvb_results to collections.push_right(cvb_results, cvb_task.value)
                end
            else if cvb_task.kind is "build_record" then
                set cvb_rvalues to []
                set cvb_ri to 0
                while cvb_ri < cvb_task.count
                    set cvb_rp to collections.pop_right(cvb_results)
                    set cvb_results to cvb_rp.deque
                    set cvb_rvalues to push(cvb_rvalues, cvb_rp.value)
                    set cvb_ri to cvb_ri + 1
                end
                set cvb_rout to nothing
                try
                    set cvb_rout to collections.namedtuple(cvb_task.keys, cvb_rvalues)
                catch cvb_record_error
                    give back {ok: no, value: nothing, error: "cannot rebuild record value while cloning", nodes: cvb_nodes, bytes: cvb_bytes}
                end
                if is_record(cvb_rout) is no then
                    give back {ok: no, value: nothing, error: "cannot rebuild record value while cloning", nodes: cvb_nodes, bytes: cvb_bytes}
                end
                set cvb_results to collections.push_right(cvb_results, cvb_rout)
            else if cvb_task.kind is "build_list" then
                set cvb_lout to []
                set cvb_li to 0
                while cvb_li < cvb_task.count
                    set cvb_lp to collections.pop_right(cvb_results)
                    set cvb_results to cvb_lp.deque
                    set cvb_lout to push(cvb_lout, cvb_lp.value)
                    set cvb_li to cvb_li + 1
                end
                set cvb_results to collections.push_right(cvb_results, cvb_lout)
            else
                give back {ok: no, value: nothing, error: "invalid clone task", nodes: cvb_nodes, bytes: cvb_bytes}
            end
        end
        if length(cvb_results) is not 1 then
            give back {ok: no, value: nothing, error: "cloning failed", nodes: cvb_nodes, bytes: cvb_bytes}
        end
        set cvb_final to collections.pop_right(cvb_results)
        give back {ok: yes, value: cvb_final.value, error: nothing, nodes: cvb_nodes, bytes: cvb_bytes}
    end
    to clone_value_limited(cvl_value, cvl_depth)
        set cvl_result to clone_value_budgeted(cvl_value, cvl_depth, MAX_CLONE_NODES, MAX_CLONE_BYTES)
        give back {ok: cvl_result.ok, value: cvl_result.value, error: cvl_result.error}
    end
    to clone_request_value_checked(crv_value)
        give back clone_value_limited(crv_value, 0)
    end
    to clone_request_value(crv_value)
        set crv_result to clone_value_limited(crv_value, 0)
        if crv_result.ok is yes then
            give back crv_result.value
        end
        give back nothing
    end
    to normalize_request_path(nrp_path)
        if is_text(nrp_path) is no then
            give back ""
        end
        set nrp_value to text.replace(nrp_path, "\\", "/")
        set nrp_absolute to starts_with(nrp_value, "/")
        set nrp_stack to []
        for each nrp_part in text.split(nrp_value, "/")
            if nrp_part is not "" and nrp_part is not "." then
                if nrp_part is ".." then
                    if length(nrp_stack) > 0 then
                        if nrp_stack[length(nrp_stack) - 1] is not ".." then
                            set nrp_stack to take(nrp_stack, length(nrp_stack) - 1)
                        else if nrp_absolute is no then
                            set nrp_stack to push(nrp_stack, nrp_part)
                        end
                    else if nrp_absolute is no then
                        set nrp_stack to push(nrp_stack, nrp_part)
                    end
                else
                    set nrp_stack to push(nrp_stack, nrp_part)
                end
            end
        end
        if nrp_absolute is yes then
            give back "/" + join(nrp_stack, "/")
        end
        if length(nrp_stack) is 0 then
            give back "."
        end
        give back join(nrp_stack, "/")
    end
    to path_component_stat(pcs_path)
        try
            set pcs_stat to path.lstat(pcs_path)
            if is_record(pcs_stat) then
                give back pcs_stat
            end
        catch pcs_error
            give back nothing
        end
        give back nothing
    end
    to path_parents_safe(pps_path, pps_label)
        if is_text(pps_path) is no then
            give back {ok: no, error: "no " + to_text(pps_label) + " path given"}
        end
        if trim(pps_path) is "" then
            give back {ok: no, error: "no " + to_text(pps_label) + " path given"}
        end
        set pps_text to normalize_request_path(trim(pps_path))
        if contains(pps_text, "\u0000") then
            give back {ok: no, error: "refusing invalid path for " + to_text(pps_label)}
        end
        set pps_parts to []
        for each pps_raw in text.split(pps_text, "/")
            if pps_raw is "" or pps_raw is "." then
                // skip empty and current directory components
            else if pps_raw is ".." then
                give back {ok: no, error: "refusing parent traversal in " + to_text(pps_label) + " path: " + pps_text}
            else
                append("pps_parts", pps_raw)
            end
        end
        if length(pps_parts) is 0 then
            give back {ok: no, error: "refusing invalid path for " + to_text(pps_label) + ": " + pps_text}
        end
        set pps_prefix to ""
        if starts_with(pps_text, "/") then
            set pps_prefix to "/"
        end
        set pps_i to 0
        while pps_i < length(pps_parts)
            if pps_prefix is "" then
                set pps_prefix to pps_parts[pps_i]
            else if pps_prefix is "/" then
                set pps_prefix to "/" + pps_parts[pps_i]
            else
                set pps_prefix to pps_prefix + "/" + pps_parts[pps_i]
            end
            set pps_stat to path_component_stat(pps_prefix)
            if pps_stat is not nothing then
                if pps_stat.is_symlink is yes or pps_stat.kind is "symlink" then
                    give back {ok: no, error: "refusing symbolic link path component for " + to_text(pps_label) + ": " + pps_prefix}
                end
                if pps_i < length(pps_parts) - 1 and pps_stat.kind is not "directory" then
                    give back {ok: no, error: "refusing non-directory path component for " + to_text(pps_label) + ": " + pps_prefix}
                end
            end
            set pps_i to pps_i + 1
        end
        give back {ok: yes, error: nothing}
    end
    to rf_lstat_checked(rlc_path, rlc_label)
        if is_text(rlc_path) is no then
            give back {ok: no, exists: no, stat: nothing, missing: yes, error: "no " + to_text(rlc_label) + " path given"}
        end
        if trim(rlc_path) is "" then
            give back {ok: no, exists: no, stat: nothing, missing: yes, error: "no " + to_text(rlc_label) + " path given"}
        end
        try
            set rlc_stat to path.lstat(rlc_path)
            if is_record(rlc_stat) then
                give back {ok: yes, exists: yes, stat: rlc_stat, missing: no, error: nothing}
            end
            give back {ok: no, exists: no, stat: nothing, missing: no, error: "cannot inspect " + to_text(rlc_label) + " metadata"}
        catch error of Error rlc_err
            set rlc_msg to to_text(rlc_err.message)
            set rlc_lower to lowercase(rlc_msg)
            if contains(rlc_lower, "no such file") or contains(rlc_lower, "os error 2") then
                give back {ok: yes, exists: no, stat: nothing, missing: yes, error: nothing}
            end
            give back {ok: no, exists: no, stat: nothing, missing: no, error: "cannot inspect " + to_text(rlc_label) + ": " + rlc_msg}
        end
    end
    to rf_fd_identity(fd_path)
        if is_text(fd_path) is no then
            give back ""
        end
        if starts_with(fd_path, "/proc/self/fd/") is no then
            give back ""
        end
        set rfi_leaf to text.slice(fd_path, 14, length(fd_path) - 14)
        if rfi_leaf is "" or regex.is_match(rfi_leaf, "^[0-9]+$") is no then
            give back ""
        end
        set rfi_raw to ""
        try
            set rfi_raw to files.read("/proc/self/fdinfo/" + rfi_leaf)
        catch rfi_error
            give back ""
        end
        set rfi_ino to ""
        set rfi_mnt to ""
        for each rfi_line in text.split(rfi_raw, "\n")
            if starts_with(rfi_line, "ino:") then
                set rfi_ino to trim(text.slice(rfi_line, 4, length(rfi_line) - 4))
            else if starts_with(rfi_line, "mnt_id:") then
                set rfi_mnt to trim(text.slice(rfi_line, 7, length(rfi_line) - 7))
            end
        end
        if rfi_ino is "" or rfi_mnt is "" then
            give back ""
        end
        give back rfi_mnt + ":" + rfi_ino
    end
    to rf_matching_fds(real_path)
        set rfm_result to []
        try
            set rfm_entries to path.list("/proc/self/fd")
        catch rfm_error
            give back rfm_result
        end
        if is_list(rfm_entries) is no then
            give back rfm_result
        end
        for each rfm_entry in rfm_entries
            if is_text(rfm_entry) and regex.is_match(rfm_entry, "^[0-9]+$") then
                set rfm_cand to "/proc/self/fd/" + rfm_entry
                try
                    if to_text(path.readlink(rfm_cand)) is real_path then
                        append("rfm_result", rfm_cand)
                    end
                catch rfm_link_error
                end
            end
        end
        give back rfm_result
    end
    to rf_close_quiet(handle)
        if handle is not nothing then
            try
                files.close(handle)
            catch rf_close_error
            end
        end
        give back nothing
    end
    to rf_live_fd_names(entries)
        set rfl_out to []
        if is_list(entries) is no then
            give back rfl_out
        end
        for each rfl_entry in entries
            set rfl_name to to_text(rfl_entry)
            if regex.is_match(rfl_name, "^[0-9]+$") then
                try
                    set rfl_link to to_text(path.readlink("/proc/self/fd/" + rfl_name))
                    if rfl_link is not "" then
                        append("rfl_out", rfl_name)
                    end
                catch rfl_error
                end
            end
        end
        give back rfl_out
    end
    to rf_new_fd_for_target(rfn_before, rfn_after, rfn_target)
        if is_list(rfn_before) is no or is_list(rfn_after) is no or is_text(rfn_target) is no or rfn_target is "" then
            give back ""
        end
        set rfn_matches to []
        for each rfn_entry in rfn_after
            set rfn_name to to_text(rfn_entry)
            set rfn_seen to no
            for each rfn_old in rfn_before
                if to_text(rfn_old) is rfn_name then
                    set rfn_seen to yes
                    break
                end
            end
            if rfn_seen is no then
                try
                    set rfn_link to to_text(path.readlink("/proc/self/fd/" + rfn_name))
                    if rfn_link is rfn_target then
                        append("rfn_matches", rfn_name)
                    end
                catch rfn_error
                end
            end
        end
        if length(rfn_matches) is not 1 then
            give back ""
        end
        give back rfn_matches[0]
    end
    to rf_realpath_text(rfr_path)
        if is_text(rfr_path) is no or rfr_path is "" then
            give back ""
        end
        try
            set rfr_out to to_text(path.realpath(rfr_path))
            if is_text(rfr_out) then
                give back rfr_out
            end
        catch rfr_error
        end
        give back ""
    end
    to rf_same_file_safe(rfs_left, rfs_right)
        if is_text(rfs_left) is no or is_text(rfs_right) is no or rfs_left is "" or rfs_right is "" then
            give back no
        end
        try
            if path.same_file(rfs_left, rfs_right) is yes then
                give back yes
            end
        catch rfs_error
        end
        give back no
    end
    to rf_close_pair(rfcp_first, rfcp_second)
        rf_close_quiet(rfcp_first)
        rf_close_quiet(rfcp_second)
        give back nothing
    end
    to read_pinned_text_limited(rf_path, rf_limit, rf_label)
        if is_text(rf_path) is no then
            give back {ok: no, text: "", missing: no, error: "no " + to_text(rf_label) + " path given"}
        end
        if trim(rf_path) is "" then
            give back {ok: no, text: "", missing: no, error: "no " + to_text(rf_label) + " path given"}
        end
        set rf_parents to path_parents_safe(rf_path, rf_label)
        if rf_parents.ok is no then
            give back {ok: no, text: "", missing: no, error: rf_parents.error}
        end
        set rf_wanted to MAX_SUITE_FILE_BYTES
        if is_finite_number(rf_limit) is yes and rf_limit >= 0 then
            set rf_wanted to math.floor(rf_limit)
        end
        set rf_before to rf_lstat_checked(rf_path, rf_label)
        if rf_before.ok is no then
            give back {ok: no, text: "", missing: no, error: rf_before.error}
        end
        if rf_before.exists is no then
            give back {ok: no, text: "", missing: yes, error: to_text(rf_label) + " not found: " + rf_path}
        end
        set rf_before_stat to rf_before.stat
        if rf_before_stat.is_symlink is yes or rf_before_stat.kind is "symlink" then
            give back {ok: no, text: "", missing: no, error: "refusing symbolic link " + to_text(rf_label) + ": " + rf_path}
        end
        if rf_before_stat.kind is not "file" then
            give back {ok: no, text: "", missing: no, error: "refusing non-regular file " + to_text(rf_label) + ": " + rf_path}
        end
        if is_finite_number(rf_before_stat.size) is no or rf_before_stat.size < 0 then
            give back {ok: no, text: "", missing: no, error: "cannot verify " + to_text(rf_label) + " size: " + rf_path}
        end
        if rf_before_stat.size > rf_wanted then
            give back {ok: no, text: "", missing: no, error: to_text(rf_label) + " is too large: " + to_text(rf_before_stat.size) + " bytes (max " + to_text(rf_wanted) + ")"}
        end
        set rf_real to rf_realpath_text(rf_path)
        if rf_real is "" then
            give back {ok: no, text: "", missing: no, error: "cannot resolve " + to_text(rf_label) + ": " + rf_path}
        end
        set rf_real_before to rf_lstat_checked(rf_real, rf_label)
        if rf_real_before.ok is no or rf_real_before.exists is no then
            give back {ok: no, text: "", missing: no, error: "cannot inspect resolved " + to_text(rf_label) + ": " + rf_path}
        end
        if rf_real_before.stat.is_symlink is yes or rf_real_before.stat.kind is not "file" then
            give back {ok: no, text: "", missing: no, error: "refusing non-regular file " + to_text(rf_label) + ": " + rf_path}
        end
        if is_finite_number(rf_real_before.stat.size) is no or rf_real_before.stat.size < 0 or rf_real_before.stat.size > rf_wanted then
            give back {ok: no, text: "", missing: no, error: to_text(rf_label) + " is too large: " + rf_path}
        end
        set rf_expected to rf_real_before.stat.size
        set rf_before_fds to []
        try
            set rf_before_fds to rf_live_fd_names(path.list("/proc/self/fd"))
        catch rf_fdlist_error
            give back {ok: no, text: "", missing: no, error: "cannot pin " + to_text(rf_label) + " descriptor: " + rf_path}
        end
        if length(rf_before_fds) is 0 then
            give back {ok: no, text: "", missing: no, error: "cannot pin " + to_text(rf_label) + " descriptor: process descriptor table is unavailable"}
        end
        // Revalidate immediately before the single open. Core exposes no
        // O_NOFOLLOW/O_NONBLOCK open flags, so minimize the pre-open window
        // and bind the opened descriptor identity before reading.
        set rf_precheck to rf_lstat_checked(rf_real, rf_label)
        if rf_precheck.ok is no or rf_precheck.exists is no or rf_precheck.stat.is_symlink is yes or rf_precheck.stat.kind is not "file" then
            give back {ok: no, text: "", missing: no, error: to_text(rf_label) + " changed while reading: " + rf_path}
        end
        if rf_precheck.stat.size is not rf_expected then
            give back {ok: no, text: "", missing: no, error: to_text(rf_label) + " changed while reading: " + rf_path}
        end
        if rf_realpath_text(rf_path) is not rf_real or rf_same_file_safe(rf_path, rf_real) is no then
            give back {ok: no, text: "", missing: no, error: to_text(rf_label) + " changed while reading: " + rf_path}
        end
        set rf_handle to nothing
        try
            set rf_handle to files.open_lines(rf_real)
        catch error of Error rf_open_err
            give back {ok: no, text: "", missing: no, error: "cannot read " + to_text(rf_label) + ": " + to_text(rf_open_err.message)}
        end
        if rf_handle is nothing then
            give back {ok: no, text: "", missing: no, error: "cannot read " + to_text(rf_label) + ": " + rf_path}
        end
        set rf_after_fds to []
        try
            set rf_after_fds to rf_live_fd_names(path.list("/proc/self/fd"))
        catch rf_after_error
            rf_close_quiet(rf_handle)
            give back {ok: no, text: "", missing: no, error: "cannot pin " + to_text(rf_label) + " descriptor: " + rf_path}
        end
        set rf_fd to rf_new_fd_for_target(rf_before_fds, rf_after_fds, rf_real)
        if rf_fd is "" then
            rf_close_quiet(rf_handle)
            give back {ok: no, text: "", missing: no, error: "cannot pin " + to_text(rf_label) + " descriptor: " + rf_path}
        end
        set rf_fd_path to "/proc/self/fd/" + rf_fd
        set rf_fd_id to rf_fd_identity(rf_fd_path)
        if rf_fd_id is "" then
            rf_close_quiet(rf_handle)
            give back {ok: no, text: "", missing: no, error: "cannot verify " + to_text(rf_label) + " descriptor identity: " + rf_path}
        end
        if rf_realpath_text(rf_fd_path) is not rf_real or rf_same_file_safe(rf_fd_path, rf_real) is no or rf_same_file_safe(rf_fd_path, rf_path) is no then
            rf_close_quiet(rf_handle)
            give back {ok: no, text: "", missing: no, error: to_text(rf_label) + " changed while reading: " + rf_path}
        end
        set rf_post_open to rf_lstat_checked(rf_real, rf_label)
        if rf_post_open.ok is no or rf_post_open.exists is no or rf_post_open.stat.is_symlink is yes or rf_post_open.stat.kind is not "file" then
            rf_close_quiet(rf_handle)
            give back {ok: no, text: "", missing: no, error: to_text(rf_label) + " changed while reading: " + rf_path}
        end
        if rf_post_open.stat.size is not rf_expected then
            rf_close_quiet(rf_handle)
            give back {ok: no, text: "", missing: no, error: to_text(rf_label) + " changed while reading: " + rf_path}
        end
        if rf_lstat_checked(rf_path, rf_label).ok is no or rf_lstat_checked(rf_path, rf_label).exists is no or rf_lstat_checked(rf_path, rf_label).stat.is_symlink is yes or rf_lstat_checked(rf_path, rf_label).stat.kind is not "file" then
            rf_close_quiet(rf_handle)
            give back {ok: no, text: "", missing: no, error: to_text(rf_label) + " changed while reading: " + rf_path}
        end
        // Keep rf_handle open as a pinned identity token and read through a
        // separate stream on the verified descriptor path: the line reader
        // auto-closes the stream at EOF, which would otherwise release the
        // descriptor before the post-read identity checks.
        set rf_stream to nothing
        try
            set rf_stream to files.open_lines(rf_fd_path)
        catch error of Error rf_stream_err
            rf_close_quiet(rf_handle)
            give back {ok: no, text: "", missing: no, error: "cannot read " + to_text(rf_label) + ": " + to_text(rf_stream_err.message)}
        end
        if rf_stream is nothing then
            rf_close_quiet(rf_handle)
            give back {ok: no, text: "", missing: no, error: "cannot read " + to_text(rf_label) + ": " + rf_path}
        end
        set rf_lines to []
        set rf_content_bytes to 0
        set rf_read_error to ""
        while yes
            set rf_line to nothing
            try
                set rf_line to files.next_line(rf_stream)
            catch error of Error rf_next_err
                set rf_read_error to "cannot read " + to_text(rf_label) + ": " + to_text(rf_next_err.message)
                break
            end
            if rf_line is nothing then
                break
            end
            if is_text(rf_line) is no then
                set rf_read_error to "cannot read " + to_text(rf_label) + ": stream line is not text"
                break
            end
            set rf_line_bytes to 0
            set rf_line_roundtrip to no
            try
                set rf_line_bytes to length(bytes.from_text(rf_line))
                if bytes.text(bytes.from_text(rf_line)) is rf_line then
                    set rf_line_roundtrip to yes
                end
            catch rf_line_error
                set rf_line_bytes to 0
            end
            if rf_line_roundtrip is no then
                set rf_read_error to "cannot read " + to_text(rf_label) + ": invalid UTF-8 text"
                break
            end
            if contains(rf_line, bytes.text([0])) then
                set rf_read_error to "cannot read " + to_text(rf_label) + ": NUL byte"
                break
            end
            if rf_content_bytes + rf_line_bytes > rf_wanted then
                set rf_read_error to to_text(rf_label) + " is too large: " + rf_path
                break
            end
            append("rf_lines", rf_line)
            set rf_content_bytes to rf_content_bytes + rf_line_bytes
        end
        rf_close_quiet(rf_stream)
        if rf_read_error is not "" then
            rf_close_quiet(rf_handle)
            give back {ok: no, text: "", missing: no, error: rf_read_error}
        end
        set rf_text to ""
        set rf_line_count to length(rf_lines)
        if rf_line_count is 0 then
            if rf_expected is not 0 then
                rf_close_quiet(rf_handle)
                give back {ok: no, text: "", missing: no, error: to_text(rf_label) + " changed while reading: " + rf_path}
            end
        else
            set rf_newline_bytes to rf_expected - rf_content_bytes
            if rf_newline_bytes is rf_line_count - 1 then
                set rf_text to join(rf_lines, "\n")
            else if rf_newline_bytes is rf_line_count then
                set rf_text to join(rf_lines, "\n") + "\n"
            else if rf_newline_bytes is 2 * (rf_line_count - 1) then
                set rf_text to join(rf_lines, "\r\n")
            else if rf_newline_bytes is 2 * rf_line_count then
                set rf_text to join(rf_lines, "\r\n") + "\r\n"
            else
                rf_close_quiet(rf_handle)
                give back {ok: no, text: "", missing: no, error: to_text(rf_label) + " changed while reading: " + rf_path}
            end
        end
        set rf_text_bytes to nothing
        try
            set rf_text_bytes to length(bytes.from_text(rf_text))
            if bytes.text(bytes.from_text(rf_text)) is rf_text then
            else
                set rf_text_bytes to nothing
            end
        catch rf_text_error
            set rf_text_bytes to nothing
        end
        if rf_text_bytes is nothing then
            rf_close_quiet(rf_handle)
            give back {ok: no, text: "", missing: no, error: "cannot read " + to_text(rf_label) + ": invalid UTF-8 text"}
        end
        if rf_text_bytes > rf_wanted then
            rf_close_quiet(rf_handle)
            give back {ok: no, text: "", missing: no, error: to_text(rf_label) + " is too large: " + to_text(rf_text_bytes) + " bytes (max " + to_text(rf_wanted) + ")"}
        end
        set rf_path_after to rf_lstat_checked(rf_path, rf_label)
        set rf_real_after to rf_lstat_checked(rf_real, rf_label)
        set rf_fd_id_after to rf_fd_identity(rf_fd_path)
        if rf_path_after.ok is no or rf_path_after.exists is no or rf_path_after.stat.is_symlink is yes or rf_path_after.stat.kind is not "file" then
            rf_close_quiet(rf_handle)
            give back {ok: no, text: "", missing: no, error: to_text(rf_label) + " changed while reading: " + rf_path}
        end
        if rf_real_after.ok is no or rf_real_after.exists is no or rf_real_after.stat.is_symlink is yes or rf_real_after.stat.kind is not "file" then
            rf_close_quiet(rf_handle)
            give back {ok: no, text: "", missing: no, error: to_text(rf_label) + " changed while reading: " + rf_path}
        end
        if rf_path_after.stat.size is not rf_expected or rf_real_after.stat.size is not rf_expected then
            rf_close_quiet(rf_handle)
            give back {ok: no, text: "", missing: no, error: to_text(rf_label) + " changed while reading: " + rf_path}
        end
        if rf_fd_id_after is not rf_fd_id or rf_realpath_text(rf_path) is not rf_real or rf_realpath_text(rf_fd_path) is not rf_real or rf_same_file_safe(rf_path, rf_fd_path) is no or rf_same_file_safe(rf_real, rf_fd_path) is no then
            rf_close_quiet(rf_handle)
            give back {ok: no, text: "", missing: no, error: to_text(rf_label) + " changed while reading: " + rf_path}
        end
        rf_close_quiet(rf_handle)
        give back {ok: yes, text: rf_text, missing: no, error: nothing}
    end
    to read_regular_file_limited(rf_path, rf_limit, rf_label)
        give back read_pinned_text_limited(rf_path, rf_limit, rf_label)
    end
    to normalize_method(rm_method)
        if rm_method is nothing then
            give back "GET"
        end
        set rm_text to uppercase(trim(to_text(rm_method)))
        if rm_text is "" then
            give back "GET"
        end
        give back rm_text
    end
    to normalize_body(rb_body)
        if rb_body is nothing then
            give back nothing
        end
        if is_text(rb_body) then
            give back rb_body
        end
        if is_record(rb_body) or is_list(rb_body) then
            give back json.stringify(rb_body)
        end
        give back to_text(rb_body)
    end
    to clamp_request_retries(cr_value)
        set cr_number to code_unit(cr_value)
        if cr_number < 0 then
            give back 0
        end
        if cr_number > MAX_REQUEST_RETRIES then
            give back MAX_REQUEST_RETRIES
        end
        give back cr_number
    end
    to clamp_request_retry_delay(crd_value)
        if is_finite_number(crd_value) is no then
            give back 0
        end
        if crd_value < 0 then
            give back 0
        end
        if crd_value > MAX_REQUEST_RETRY_DELAY then
            give back MAX_REQUEST_RETRY_DELAY
        end
        give back crd_value
    end
    to optional_count(oc_value, oc_label, oc_index)
        if oc_value is nothing then
            give back {ok: yes, value: nothing, error: nothing}
        end
        if is_number(oc_value) then
            if is_finite_number(oc_value) is no then
                give back {ok: no, value: nothing, error: "request " + to_text(oc_index) + " " + oc_label + " must be a whole number"}
            end
            set oc_number to math.floor(oc_value)
            if oc_number is not oc_value then
                give back {ok: no, value: nothing, error: "request " + to_text(oc_index) + " " + oc_label + " must be a whole number"}
            end
            if oc_number < 0 then
                give back {ok: no, value: nothing, error: "request " + to_text(oc_index) + " " + oc_label + " must not be negative"}
            end
            give back {ok: yes, value: clamp_request_retries(oc_number), error: nothing}
        end
        if is_text(oc_value) then
            if regex.is_match(trim(oc_value), "^[0-9]+$") then
                set oc_number to nothing
                try
                    set oc_number to to_number(trim(oc_value))
                catch oc_error
                    give back {ok: no, value: nothing, error: "request " + to_text(oc_index) + " " + oc_label + " is too large"}
                end
                if is_finite_number(oc_number) is no then
                    give back {ok: no, value: nothing, error: "request " + to_text(oc_index) + " " + oc_label + " is too large"}
                end
                give back {ok: yes, value: clamp_request_retries(oc_number), error: nothing}
            end
        end
        give back {ok: no, value: nothing, error: "request " + to_text(oc_index) + " " + oc_label + " must be a whole number"}
    end
    to optional_decimal(od_value, od_label, od_index)
        if od_value is nothing then
            give back {ok: yes, value: nothing, error: nothing}
        end
        if is_number(od_value) then
            if is_finite_number(od_value) is no then
                give back {ok: no, value: nothing, error: "request " + to_text(od_index) + " " + od_label + " must be a number"}
            end
            if od_value < 0 then
                give back {ok: no, value: nothing, error: "request " + to_text(od_index) + " " + od_label + " must not be negative"}
            end
            give back {ok: yes, value: clamp_request_retry_delay(od_value), error: nothing}
        end
        if is_text(od_value) then
            if regex.is_match(trim(od_value), "^[0-9]+(\\.[0-9]+)?$") then
                set od_number to nothing
                try
                    set od_number to to_number(trim(od_value))
                catch od_error
                    give back {ok: no, value: nothing, error: "request " + to_text(od_index) + " " + od_label + " is too large"}
                end
                if is_finite_number(od_number) is no then
                    give back {ok: no, value: nothing, error: "request " + to_text(od_index) + " " + od_label + " is too large"}
                end
                give back {ok: yes, value: clamp_request_retry_delay(od_number), error: nothing}
            end
        end
        give back {ok: no, value: nothing, error: "request " + to_text(od_index) + " " + od_label + " must be a number"}
    end
    to request_tags(rt_value, rt_index)
        set rt_tags to []
        if rt_value is nothing then
            give back {ok: yes, tags: rt_tags, error: nothing}
        end
        if is_list(rt_value) is no then
            give back {ok: no, tags: rt_tags, error: "request " + to_text(rt_index) + " tags must be a list"}
        end
        for each rt_tag in rt_value
            if is_text(rt_tag) then
                set rt_clean to trim(rt_tag)
                if rt_clean is not "" then
                    append("rt_tags", rt_clean)
                end
            else
                give back {ok: no, tags: rt_tags, error: "request " + to_text(rt_index) + " tags must contain text values"}
            end
        end
        give back {ok: yes, tags: rt_tags, error: nothing}
    end
    to request_text_without_bom(rbw_text)
        if is_text(rbw_text) is no then
            give back ""
        end
        if length(rbw_text) >= 1 then
            if text.slice(rbw_text, 0, 1) is "\uFEFF" then
                give back text.slice(rbw_text, 1, length(rbw_text) - 1)
            end
        end
        give back rbw_text
    end
    to validate_url(vu_value, vu_index)
        if is_text(vu_value) is no then
            give back {ok: no, url: "", error: "request " + to_text(vu_index) + " url must be text"}
        end
        if url_has_forbidden_characters(vu_value) is yes then
            give back {ok: no, url: "", error: "request " + to_text(vu_index) + " url must not contain whitespace or control characters"}
        end
        if contains(vu_value, "\\") then
            give back {ok: no, url: "", error: "request " + to_text(vu_index) + " url must not contain backslashes"}
        end
        set vu_url to vu_value
        if vu_url is "" then
            give back {ok: no, url: "", error: "request " + to_text(vu_index) + " has an empty URL"}
        end
        set vu_lower to lowercase(vu_url)
        set vu_rest to ""
        if starts_with(vu_lower, "http://") then
            set vu_rest to text.slice(vu_url, 7, length(vu_url) - 7)
        else if starts_with(vu_lower, "https://") then
            set vu_rest to text.slice(vu_url, 8, length(vu_url) - 8)
        else
            give back {ok: no, url: "", error: "request " + to_text(vu_index) + " url scheme must be http or https"}
        end
        set vu_checked to url_authority_checked(vu_rest, vu_index)
        if vu_checked.ok is no then
            give back {ok: no, url: "", error: vu_checked.error}
        end
        if url_host_is_private(vu_checked.host) is yes then
            give back {ok: no, url: "", error: "request " + to_text(vu_index) + " url host is not allowed: private or local network target"}
        end
        give back {ok: yes, url: vu_url, error: nothing}
    end
    to clone_suite_value_budgeted(csvb_value, csvb_budget)
        set csvb_nodes to 0
        set csvb_bytes to 0
        if is_record(csvb_budget) then
            if is_number(csvb_budget.nodes) then
                set csvb_nodes to csvb_budget.nodes
            end
            if is_number(csvb_budget.bytes) then
                set csvb_bytes to csvb_budget.bytes
            end
        end
        set csvb_rem_nodes to MAX_SUITE_CLONE_NODES - csvb_nodes
        set csvb_rem_bytes to MAX_SUITE_CLONE_BYTES - csvb_bytes
        if csvb_rem_nodes <= 0 or csvb_rem_bytes <= 0 then
            give back {ok: no, value: nothing, error: "suite clone budget exceeded", budget: {nodes: csvb_nodes, bytes: csvb_bytes}}
        end
        set csvb_result to clone_value_budgeted(csvb_value, 0, csvb_rem_nodes, csvb_rem_bytes)
        if csvb_result.ok is no then
            give back {ok: no, value: nothing, error: csvb_result.error, budget: {nodes: csvb_nodes, bytes: csvb_bytes}}
        end
        give back {ok: yes, value: csvb_result.value, error: nothing, budget: {nodes: csvb_nodes + csvb_result.nodes, bytes: csvb_bytes + csvb_result.bytes}}
    end
    to parse_request_core(pr_raw, pr_index, pr_default_assertions, pr_budget_in)
        set pr_budget to pr_budget_in
        if is_text(pr_raw) then
            set pr_text_checked to validate_url(pr_raw, pr_index)
            if pr_text_checked.ok is no then
                give back {ok: no, request: nothing, error: pr_text_checked.error, budget: pr_budget}
            end
            set pr_text to pr_text_checked.url
            give back {ok: yes, request: {id: nothing, name: "GET " + pr_text, method: "GET", url: pr_text, body: nothing, assertions: [], tags: [], retries: nothing, retry_delay: nothing}, error: nothing, budget: pr_budget}
        end
        if is_record(pr_raw) is no then
            give back {ok: no, request: nothing, error: "request " + to_text(pr_index) + " must be an object or a URL text", budget: pr_budget}
        end
        set pr_method to normalize_method(pr_raw.method)
        if pr_method is not "GET" and pr_method is not "POST" then
            give back {ok: no, request: nothing, error: "request " + to_text(pr_index) + " uses unsupported method " + pr_method, budget: pr_budget}
        end
        set pr_url_checked to validate_url(pr_raw.url, pr_index)
        if pr_url_checked.ok is no then
            give back {ok: no, request: nothing, error: pr_url_checked.error, budget: pr_budget}
        end
        set pr_url to pr_url_checked.url
        set pr_id to nothing
        if pr_raw.id is not nothing then
            if is_text(pr_raw.id) is no then
                give back {ok: no, request: nothing, error: "request " + to_text(pr_index) + " id must be text", budget: pr_budget}
            end
            if trim(pr_raw.id) is not "" then
                set pr_id to trim(pr_raw.id)
            end
        end
        set pr_body to normalize_body(pr_raw.body)
        if pr_method is "GET" then
            if pr_body is not nothing then
                if trim(to_text(pr_body)) is not "" then
                    give back {ok: no, request: nothing, error: "request " + to_text(pr_index) + " is GET but has a body; use POST", budget: pr_budget}
                end
            end
            set pr_body to nothing
        end
        if pr_method is "POST" and pr_body is nothing then
            set pr_body to ""
        end
        set pr_safe_default_assertions to []
        if is_list(pr_default_assertions) then
            set pr_safe_default_assertions to pr_default_assertions
        end
        set pr_raw_assertions to []
        if pr_raw.assertions is not nothing then
            if is_list(pr_raw.assertions) is no then
                give back {ok: no, request: nothing, error: "request " + to_text(pr_index) + " assertions must be a list", budget: pr_budget}
            end
            set pr_raw_assertions to pr_raw.assertions
        end
        if length(pr_safe_default_assertions) + length(pr_raw_assertions) > MAX_REQUEST_ASSERTIONS then
            give back {ok: no, request: nothing, error: "request " + to_text(pr_index) + " has too many assertions (max " + to_text(MAX_REQUEST_ASSERTIONS) + ")", budget: pr_budget}
        end
        set pr_assertions to []
        for each pr_default_assertion in pr_safe_default_assertions
            append("pr_assertions", pr_default_assertion)
        end
        for each pr_assertion in pr_raw_assertions
            if is_record(pr_budget) then
                set pr_cloned_assertion to clone_suite_value_budgeted(pr_assertion, pr_budget)
                if pr_cloned_assertion.ok is no then
                    give back {ok: no, request: nothing, error: "request " + to_text(pr_index) + " assertion could not be cloned: " + to_text(pr_cloned_assertion.error), budget: pr_budget}
                end
                set pr_budget to pr_cloned_assertion.budget
                append("pr_assertions", pr_cloned_assertion.value)
            else
                set pr_cloned_assertion to clone_request_value_checked(pr_assertion)
                if pr_cloned_assertion.ok is no then
                    give back {ok: no, request: nothing, error: "request " + to_text(pr_index) + " assertion could not be cloned: " + to_text(pr_cloned_assertion.error), budget: pr_budget}
                end
                append("pr_assertions", pr_cloned_assertion.value)
            end
        end
        set pr_tags_parsed to request_tags(pr_raw.tags, pr_index)
        if pr_tags_parsed.ok is no then
            give back {ok: no, request: nothing, error: pr_tags_parsed.error, budget: pr_budget}
        end
        set pr_retries_parsed to optional_count(pr_raw.retries, "retries", pr_index)
        if pr_retries_parsed.ok is no then
            give back {ok: no, request: nothing, error: pr_retries_parsed.error, budget: pr_budget}
        end
        set pr_delay_parsed to optional_decimal(pr_raw.retry_delay, "retry delay", pr_index)
        if pr_delay_parsed.ok is no then
            give back {ok: no, request: nothing, error: pr_delay_parsed.error, budget: pr_budget}
        end
        set pr_name to pr_method + " " + pr_url
        if is_text(pr_raw.name) then
            if trim(pr_raw.name) is not "" then
                set pr_name to trim(pr_raw.name)
            end
        end
        give back {ok: yes, request: {id: pr_id, name: pr_name, method: pr_method, url: pr_url, body: pr_body, assertions: pr_assertions, tags: pr_tags_parsed.tags, retries: pr_retries_parsed.value, retry_delay: pr_delay_parsed.value}, error: nothing, budget: pr_budget}
    end
    to parse_request(pr_raw, pr_index)
        set pr_wrapped to parse_request_core(pr_raw, pr_index, [], nothing)
        give back {ok: pr_wrapped.ok, request: pr_wrapped.request, error: pr_wrapped.error}
    end
    to request_matches_selector(rms_request, rms_filter_text, rms_tag_text)
        if is_record(rms_request) is no then
            give back no
        end
        set rms_filter to lowercase(trim(to_text(rms_filter_text)))
        set rms_tag to lowercase(trim(to_text(rms_tag_text)))
        if rms_filter is not "" then
            set rms_haystack to lowercase(to_text(rms_request.name) + " " + to_text(rms_request.url))
            if contains(rms_haystack, rms_filter) is no then
                give back no
            end
        end
        if rms_tag is not "" then
            set rms_tags to rms_request.tags
            set rms_found to no
            if is_list(rms_tags) then
                for each rms_item in rms_tags
                    if lowercase(trim(to_text(rms_item))) is rms_tag then
                        set rms_found to yes
                    end
                end
            end
            if rms_found is no then
                give back no
            end
        end
        give back yes
    end
    to defaults_count(dc_value, dc_label)
        if is_number(dc_value) then
            if is_finite_number(dc_value) is no then
                give back {ok: no, value: nothing, error: "suite defaults " + dc_label + " must be a whole number"}
            end
            set dc_number to math.floor(dc_value)
            if dc_number is not dc_value then
                give back {ok: no, value: nothing, error: "suite defaults " + dc_label + " must be a whole number"}
            end
            if dc_number < 0 then
                give back {ok: no, value: nothing, error: "suite defaults " + dc_label + " must not be negative"}
            end
            give back {ok: yes, value: clamp_request_retries(dc_number), error: nothing}
        end
        if is_text(dc_value) then
            if regex.is_match(trim(dc_value), "^[0-9]+$") then
                set dc_number to nothing
                try
                    set dc_number to to_number(trim(dc_value))
                catch dc_error
                    give back {ok: no, value: nothing, error: "suite defaults " + dc_label + " is too large"}
                end
                if is_finite_number(dc_number) is no then
                    give back {ok: no, value: nothing, error: "suite defaults " + dc_label + " is too large"}
                end
                give back {ok: yes, value: clamp_request_retries(dc_number), error: nothing}
            end
        end
        give back {ok: no, value: nothing, error: "suite defaults " + dc_label + " must be a whole number"}
    end
    to defaults_decimal(dd_value, dd_label)
        if is_number(dd_value) then
            if is_finite_number(dd_value) is no then
                give back {ok: no, value: nothing, error: "suite defaults " + dd_label + " must be a number"}
            end
            if dd_value < 0 then
                give back {ok: no, value: nothing, error: "suite defaults " + dd_label + " must not be negative"}
            end
            give back {ok: yes, value: clamp_request_retry_delay(dd_value), error: nothing}
        end
        if is_text(dd_value) then
            if regex.is_match(trim(dd_value), "^[0-9]+(\\.[0-9]+)?$") then
                set dd_number to nothing
                try
                    set dd_number to to_number(trim(dd_value))
                catch dd_error
                    give back {ok: no, value: nothing, error: "suite defaults " + dd_label + " is too large"}
                end
                if is_finite_number(dd_number) is no then
                    give back {ok: no, value: nothing, error: "suite defaults " + dd_label + " is too large"}
                end
                give back {ok: yes, value: clamp_request_retry_delay(dd_number), error: nothing}
            end
        end
        give back {ok: no, value: nothing, error: "suite defaults " + dd_label + " must be a number"}
    end
    to parse_suite_defaults_budgeted(psd_raw, psdb_budget_in)
        set psdb_budget to psdb_budget_in
        set psd_defaults to {retries: nothing, retry_delay: nothing, tags: [], assertions: []}
        if psd_raw is nothing then
            give back {ok: yes, defaults: psd_defaults, error: nothing, budget: psdb_budget}
        end
        if is_record(psd_raw) is no then
            give back {ok: no, defaults: nothing, error: "suite defaults must be an object", budget: psdb_budget}
        end
        if psd_raw.retries is not nothing then
            set psd_retries to defaults_count(psd_raw.retries, "retries")
            if psd_retries.ok is no then
                give back {ok: no, defaults: nothing, error: psd_retries.error, budget: psdb_budget}
            end
            set psd_defaults.retries to psd_retries.value
        end
        if psd_raw.retry_delay is not nothing then
            set psd_delay to defaults_decimal(psd_raw.retry_delay, "retry delay")
            if psd_delay.ok is no then
                give back {ok: no, defaults: nothing, error: psd_delay.error, budget: psdb_budget}
            end
            set psd_defaults.retry_delay to psd_delay.value
        end
        if psd_raw.tags is not nothing then
            if is_list(psd_raw.tags) is no then
                give back {ok: no, defaults: nothing, error: "suite defaults tags must be a list", budget: psdb_budget}
            end
            set psd_tags to []
            for each psd_tag in psd_raw.tags
                if is_text(psd_tag) then
                    if trim(psd_tag) is not "" then
                        append("psd_tags", trim(psd_tag))
                    end
                else
                    give back {ok: no, defaults: nothing, error: "suite defaults tags must contain text values", budget: psdb_budget}
                end
            end
            set psd_defaults.tags to psd_tags
        end
        if psd_raw.assertions is not nothing then
            if is_list(psd_raw.assertions) is no then
                give back {ok: no, defaults: nothing, error: "suite defaults assertions must be a list", budget: psdb_budget}
            end
            if length(psd_raw.assertions) > MAX_REQUEST_ASSERTIONS then
                give back {ok: no, defaults: nothing, error: "suite defaults have too many assertions (max " + to_text(MAX_REQUEST_ASSERTIONS) + ")", budget: psdb_budget}
            end
            set psd_assertions to []
            for each psd_assertion in psd_raw.assertions
                set psd_cloned_assertion to clone_suite_value_budgeted(psd_assertion, psdb_budget)
                if psd_cloned_assertion.ok is no then
                    give back {ok: no, defaults: nothing, error: "suite defaults assertion could not be cloned: " + to_text(psd_cloned_assertion.error), budget: psdb_budget}
                end
                set psdb_budget to psd_cloned_assertion.budget
                append("psd_assertions", psd_cloned_assertion.value)
            end
            set psd_defaults.assertions to psd_assertions
        end
        give back {ok: yes, defaults: psd_defaults, error: nothing, budget: psdb_budget}
    end
    to parse_suite_defaults(psd_raw)
        set psd_full to parse_suite_defaults_budgeted(psd_raw, {nodes: 0, bytes: 0})
        give back {ok: psd_full.ok, defaults: psd_full.defaults, error: psd_full.error}
    end
    to merge_suite_defaults_checked(msd_request, msd_defaults_safe)
        if is_record(msd_request) is no then
            give back {ok: yes, request: msd_request, error: nothing}
        end
        if is_record(msd_defaults_safe) is no then
            give back {ok: yes, request: msd_request, error: nothing}
        end
        set msd_req_clone to clone_request_value_checked(msd_request)
        if msd_req_clone.ok is no then
            give back {ok: no, request: nothing, error: "suite request could not be cloned: " + to_text(msd_req_clone.error)}
        end
        set msd_def_clone to clone_request_value_checked(msd_defaults_safe)
        if msd_def_clone.ok is no then
            give back {ok: no, request: nothing, error: "suite defaults could not be cloned: " + to_text(msd_def_clone.error)}
        end
        set msd_out to msd_req_clone.value
        set msd_defaults_safe to msd_def_clone.value
        if msd_defaults_safe.retries is not nothing and msd_out.retries is nothing then
            set msd_out.retries to msd_defaults_safe.retries
        end
        if msd_defaults_safe.retry_delay is not nothing and msd_out.retry_delay is nothing then
            set msd_out.retry_delay to msd_defaults_safe.retry_delay
        end
        if is_list(msd_defaults_safe.tags) then
            if length(msd_defaults_safe.tags) > 0 then
                if msd_out.tags is nothing then
                    set msd_out.tags to msd_defaults_safe.tags
                else if is_list(msd_out.tags) then
                    set msd_tags to []
                    for each msd_tag in msd_defaults_safe.tags
                        append("msd_tags", msd_tag)
                    end
                    for each msd_tag in msd_out.tags
                        append("msd_tags", msd_tag)
                    end
                    set msd_out.tags to msd_tags
                end
            end
        end
        if is_list(msd_defaults_safe.assertions) then
            if length(msd_defaults_safe.assertions) > 0 then
                if msd_out.assertions is nothing then
                    set msd_out.assertions to msd_defaults_safe.assertions
                else if is_list(msd_out.assertions) then
                    set msd_assertions to []
                    for each msd_assertion in msd_defaults_safe.assertions
                        append("msd_assertions", msd_assertion)
                    end
                    for each msd_assertion in msd_out.assertions
                        append("msd_assertions", msd_assertion)
                    end
                    set msd_out.assertions to msd_assertions
                end
            end
        end
        give back {ok: yes, request: msd_out, error: nothing}
    end
    to merge_suite_defaults(msd_request, msd_defaults_safe)
        set msd_checked to merge_suite_defaults_checked(msd_request, msd_defaults_safe)
        if msd_checked.ok is yes then
            give back msd_checked.request
        end
        give back nothing
    end
    to merge_suite_defaults_shallow(msds_request, msds_defaults_safe)
        if is_record(msds_request) is no then
            give back msds_request
        end
        if is_record(msds_defaults_safe) is no then
            give back msds_request
        end
        set msds_out to {id: msds_request.id, name: msds_request.name, method: msds_request.method, url: msds_request.url, body: msds_request.body, assertions: msds_request.assertions, tags: msds_request.tags, retries: msds_request.retries, retry_delay: msds_request.retry_delay}
        if msds_defaults_safe.retries is not nothing and msds_out.retries is nothing then
            set msds_out.retries to msds_defaults_safe.retries
        end
        if msds_defaults_safe.retry_delay is not nothing and msds_out.retry_delay is nothing then
            set msds_out.retry_delay to msds_defaults_safe.retry_delay
        end
        if is_list(msds_defaults_safe.tags) then
            if length(msds_defaults_safe.tags) > 0 then
                if msds_out.tags is nothing then
                    set msds_tags to []
                    for each msds_tag in msds_defaults_safe.tags
                        append("msds_tags", msds_tag)
                    end
                    set msds_out.tags to msds_tags
                else if is_list(msds_out.tags) then
                    set msds_tags to []
                    for each msds_tag in msds_defaults_safe.tags
                        append("msds_tags", msds_tag)
                    end
                    for each msds_tag in msds_out.tags
                        append("msds_tags", msds_tag)
                    end
                    set msds_out.tags to msds_tags
                end
            end
        end
        give back msds_out
    end
    to parse_suite_limited(ps_raw, ps_max, ps_filter, ps_tag, ps_prefilter)
        set ps_name to "api_tester"
        set ps_source to nothing
        if is_list(ps_raw) then
            set ps_source to ps_raw
        else if is_record(ps_raw) then
            if is_text(ps_raw.name) then
                if trim(ps_raw.name) is not "" then
                    set ps_name to trim(ps_raw.name)
                end
            end
            if ps_raw.requests is not nothing then
                set ps_source to ps_raw.requests
            else if ps_raw.url is not nothing then
                set ps_source to [ps_raw]
            end
        end
        if ps_source is nothing then
            give back {ok: no, suite: nothing, error: "a suite must be a list of requests or an object with requests"}
        end
        if is_list(ps_source) is no then
            give back {ok: no, suite: nothing, error: "suite requests must be a list"}
        end
        if length(ps_source) > MAX_SUITE_REQUESTS then
            give back {ok: no, suite: nothing, error: "suite has too many requests: " + to_text(length(ps_source)) + " (max " + to_text(MAX_SUITE_REQUESTS) + ")"}
        end
        set ps_defaults to {retries: nothing, retry_delay: nothing, tags: [], assertions: []}
        set ps_budget to {nodes: 0, bytes: 0}
        if is_record(ps_raw) then
            if ps_raw.defaults is not nothing then
                set ps_defaults_parsed to parse_suite_defaults_budgeted(ps_raw.defaults, ps_budget)
                if ps_defaults_parsed.ok is no then
                    give back {ok: no, suite: nothing, error: ps_defaults_parsed.error}
                end
                set ps_defaults to ps_defaults_parsed.defaults
                set ps_budget to ps_defaults_parsed.budget
            end
        end
        set ps_limit to 0
        if is_finite_number(ps_max) is yes then
            set ps_limit to math.floor(ps_max)
            if ps_limit < 0 then
                set ps_limit to 0
            end
        end
        set ps_requests to []
        set ps_filtered_out to 0
        set ps_limited_out to 0
        set ps_truncated to no
        set ps_scanned to 0
        set ps_total_assertions to 0
        set ps_i to 0
        while ps_i < length(ps_source)
            set ps_scanned to ps_scanned + 1
            set ps_request_raw to ps_source[ps_i]
            if is_record(ps_request_raw) then
                set ps_merged_request to merge_suite_defaults_shallow(ps_request_raw, ps_defaults)
                set ps_parsed to parse_request_core(ps_merged_request, ps_i + 1, ps_defaults.assertions, ps_budget)
            else
                set ps_parsed to parse_request_core(ps_request_raw, ps_i + 1, [], ps_budget)
            end
            if ps_parsed.ok is no then
                give back {ok: no, suite: nothing, error: ps_parsed.error}
            end
            set ps_budget to ps_parsed.budget
            if is_list(ps_parsed.request.assertions) then
                set ps_total_assertions to ps_total_assertions + length(ps_parsed.request.assertions)
            end
            if ps_total_assertions > MAX_SUITE_ASSERTIONS then
                give back {ok: no, suite: nothing, error: "suite has too many assertions (max " + to_text(MAX_SUITE_ASSERTIONS) + ")"}
            end
            if ps_prefilter is yes then
                if request_matches_selector(ps_parsed.request, ps_filter, ps_tag) is no then
                    set ps_filtered_out to ps_filtered_out + 1
                else if ps_limit > 0 and length(ps_requests) >= ps_limit then
                    set ps_limited_out to ps_limited_out + 1
                    set ps_truncated to yes
                else
                    append("ps_requests", ps_parsed.request)
                end
            else
                append("ps_requests", ps_parsed.request)
            end
            set ps_i to ps_i + 1
        end
        set ps_suite to {name: ps_name, requests: ps_requests}
        if ps_prefilter is yes then
            set ps_suite.prefiltered to yes
            set ps_suite.scanned to ps_scanned
            set ps_suite.filtered_out to ps_filtered_out
            set ps_suite.limited_out to ps_limited_out
            set ps_suite.truncated to ps_truncated
        end
        give back {ok: yes, suite: ps_suite, error: nothing}
    end
    to parse_suite(ps_raw)
        give back parse_suite_limited(ps_raw, 0, "", "", no)
    end
    to load_suite_raw(lsr_path)
        set lsr_loaded to read_regular_file_limited(lsr_path, MAX_SUITE_FILE_BYTES, "suite file")
        if lsr_loaded.ok is no then
            give back {ok: no, raw: nothing, error: lsr_loaded.error}
        end
        set lsr_text to request_text_without_bom(lsr_loaded.text)
        set lsr_parsed to json_parse_safe(lsr_text, MAX_JSON_DEPTH, MAX_JSON_NODES)
        if lsr_parsed.ok is no then
            give back {ok: no, raw: nothing, error: "cannot parse suite JSON: " + to_text(lsr_parsed.error)}
        end
        give back {ok: yes, raw: lsr_parsed.value, error: nothing}
    end
    to load_suite(ls_path)
        set ls_loaded to load_suite_raw(ls_path)
        if ls_loaded.ok is no then
            give back {ok: no, suite: nothing, error: ls_loaded.error}
        end
        give back parse_suite(ls_loaded.raw)
    end
    to load_suite_limited(ls_path, ls_max, ls_filter, ls_tag)
        set lsl_loaded to load_suite_raw(ls_path)
        if lsl_loaded.ok is no then
            give back {ok: no, suite: nothing, error: lsl_loaded.error}
        end
        give back parse_suite_limited(lsl_loaded.raw, ls_max, ls_filter, ls_tag, yes)
    end
    to default_transport(dt_request)
        if is_record(dt_request) is no then
            give back {ok: no, body: "", error: "request must be an object"}
        end
        set dt_checked to validate_url(dt_request.url, 1)
        if dt_checked.ok is no then
            give back {ok: no, body: "", error: dt_checked.error}
        end
        try
            if dt_request.method is "POST" then
                give back {ok: yes, body: network.post(dt_checked.url, to_text(dt_request.body)), error: nothing}
            end
            give back {ok: yes, body: network.get(dt_checked.url), error: nothing}
        catch dt_error
            give back {ok: no, body: "", error: to_text(dt_error)}
        end
    end
    to bounded_response_body(brb_body)
        set brb_text to to_text(brb_body)
        set brb_chars to length(brb_text)
        set brb_total to brb_chars
        if brb_chars <= MAX_RESPONSE_BYTES then
            set brb_total to length(bytes.from_text(brb_text))
            if brb_total <= MAX_RESPONSE_BYTES then
                give back brb_text
            end
        end
        set brb_kept to brb_text
        if length(brb_kept) > MAX_RESPONSE_CHARS then
            set brb_kept to text.slice(brb_kept, 0, MAX_RESPONSE_CHARS)
        end
        set brb_kept_bytes to length(bytes.from_text(brb_kept))
        set brb_suffix to "\n[api_tester: response truncated; kept " + to_text(brb_kept_bytes) + " of " + to_text(brb_total) + " bytes]"
        while brb_kept_bytes + length(bytes.from_text(brb_suffix)) > MAX_RESPONSE_BYTES and length(brb_kept) > 0
            set brb_trim to 64
            if length(brb_kept) < brb_trim then
                set brb_trim to length(brb_kept)
            end
            set brb_kept to text.slice(brb_kept, 0, length(brb_kept) - brb_trim)
            set brb_kept_bytes to length(bytes.from_text(brb_kept))
            set brb_suffix to "\n[api_tester: response truncated; kept " + to_text(brb_kept_bytes) + " of " + to_text(brb_total) + " bytes]"
        end
        give back brb_kept + brb_suffix
    end
    to execute(ex_request, ex_transport)
        set ex_safe_clone to clone_request_value_checked(ex_request)
        if ex_safe_clone.ok is no then
            give back {ok: no, request: nothing, body: "", error: "cannot clone request: " + to_text(ex_safe_clone.error)}
        end
        set ex_transport_clone to clone_request_value_checked(ex_request)
        if ex_transport_clone.ok is no then
            give back {ok: no, request: ex_safe_clone.value, body: "", error: "cannot clone request: " + to_text(ex_transport_clone.error)}
        end
        set ex_safe_request to ex_safe_clone.value
        set ex_transport_request to ex_transport_clone.value
        set ex_result to nothing
        try
            set ex_result to ex_transport(ex_transport_request)
        catch ex_error
            give back {ok: no, request: ex_safe_request, body: "", error: to_text(ex_error)}
        end
        if is_text(ex_result) then
            give back {ok: yes, request: ex_safe_request, body: bounded_response_body(ex_result), error: nothing}
        end
        if is_record(ex_result) is no then
            give back {ok: no, request: ex_safe_request, body: "", error: "transport must return text or a response object"}
        end
        set ex_ok to yes
        if ex_result.ok is not nothing then
            if ex_result.ok is yes or ex_result.ok is no then
                set ex_ok to ex_result.ok
            else
                give back {ok: no, request: ex_safe_request, body: "", error: "transport response ok must be a boolean"}
            end
        end
        set ex_body to ""
        if ex_result.body is not nothing then
            set ex_body to bounded_response_body(ex_result.body)
        end
        set ex_error to ex_result.error
        if ex_error is not nothing and is_text(ex_error) is no then
            set ex_error to to_text(ex_error)
        end
        give back {ok: ex_ok, request: ex_safe_request, body: ex_body, error: ex_error}
    end
    export all
end
