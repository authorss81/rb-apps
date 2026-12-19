import MiniServeText
import MiniServeHttp
module MiniServeTls
    constant MSL_MAX_CRYPTO_COMPARE_BYTES to 1048576
    constant MSL_TLS_VERSION_10 to 769
    constant MSL_TLS_VERSION_11 to 770
    constant MSL_TLS_VERSION_12 to 771
    constant MSL_TLS_VERSION_13 to 772
    constant MSL_TLS_CONTENT_HANDSHAKE to 22
    constant MSL_TLS_HANDSHAKE_CLIENT_HELLO to 1
    constant MSL_CURVE_P256_P_HEX to "FFFFFFFF00000001000000000000000000000000FFFFFFFFFFFFFFFFFFFFFFFF"
    constant MSL_CURVE_P256_A_HEX to "FFFFFFFF00000001000000000000000000000000FFFFFFFFFFFFFFFFFFFFFFFC"
    constant MSL_CURVE_P256_B_HEX to "5AC635D8AA3A93E7B3EBBD55769886BC651D06B0CC53B0F63BCE3C3E27D2604B"
    constant MSL_CURVE_P256_R2_HEX to "00000004FFFFFFFDFFFFFFFFFFFFFFFEFFFFFFFBFFFFFFFF0000000000000003"
    constant MSL_CURVE_P384_P_HEX to "FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEFFFFFFFF0000000000000000FFFFFFFF"
    constant MSL_CURVE_P384_A_HEX to "FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEFFFFFFFF0000000000000000FFFFFFFC"
    constant MSL_CURVE_P384_B_HEX to "B3312FA7E23EE7E4988E056BE3F82D19181D9C6EFE8141120314088F5013875AC656398D8A2ED19D2A85C8EDD3EC2AEF"
    constant MSL_CURVE_P384_R2_HEX to "000000000000000000000000000000010000000200000000FFFFFFFE000000000000000200000000FFFFFFFE00000001"
    constant MSL_CURVE_P521_P_HEX to "01FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF"
    constant MSL_CURVE_P521_A_HEX to "01FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFC"
    constant MSL_CURVE_P521_B_HEX to "0051953EB9618E1C9A1F929A21A0B68540EEA2DA725B99B315F3B8B489918EF109E156193951EC7E937B1652C0BD3BB1BF073573DF883D2C34F1EF451FD46B503F00"
    constant MSL_CURVE_P521_R2_HEX to "000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000004000"
    constant MSL_CURVE_P256_N_HEX to "FFFFFFFF00000000FFFFFFFFFFFFFFFFBCE6FAADA7179E84F3B9CAC2FC632551"
    constant MSL_CURVE_P384_N_HEX to "FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFC7634D81F4372DDF581A0DB248B0A77AECEC196ACCC52973"
    constant MSL_CURVE_P521_N_HEX to "01FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFA51868783BF2F966B7FCC0148F709A5D03BB5C9B8899C47AEBB6FB71E91386409"

    to tls_version_text(tv_code)
        import MiniServeText
        import MiniServeHttp
        if tv_code is MSL_TLS_VERSION_10 then
            give back "1.0"
        else if tv_code is MSL_TLS_VERSION_11 then
            give back "1.1"
        else if tv_code is MSL_TLS_VERSION_12 then
            give back "1.2"
        else if tv_code is MSL_TLS_VERSION_13 then
            give back "1.3"
        end
        give back "unknown"
    end

    to tls_version_rank(tv_version)
        import MiniServeText
        import MiniServeHttp
        if tv_version is "1.2" then
            give back 12
        else if tv_version is "1.3" then
            give back 13
        end
        give back -1
    end

    to read_u8(ru_bytes, ru_pos)
        import MiniServeText
        import MiniServeHttp
        if ru_pos < 0 or ru_pos >= length(ru_bytes) then
            give back nothing
        end
        give back ru_bytes[ru_pos]
    end

    to read_u16(ru_bytes, ru_pos)
        import MiniServeText
        import MiniServeHttp
        set ru_hi to read_u8(ru_bytes, ru_pos)
        set ru_lo to read_u8(ru_bytes, ru_pos + 1)
        if ru_hi is nothing or ru_lo is nothing then
            give back nothing
        end
        give back ru_hi * 256 + ru_lo
    end

    to read_u24(ru_bytes, ru_pos)
        import MiniServeText
        import MiniServeHttp
        set ru_a to read_u8(ru_bytes, ru_pos)
        set ru_b to read_u8(ru_bytes, ru_pos + 1)
        set ru_c to read_u8(ru_bytes, ru_pos + 2)
        if ru_a is nothing or ru_b is nothing or ru_c is nothing then
            give back nothing
        end
        give back ru_a * 65536 + ru_b * 256 + ru_c
    end

    to read_bytes_text(rbt_bytes, rbt_start, rbt_count)
        import MiniServeText
        import MiniServeHttp
        if rbt_start < 0 or rbt_count < 0 then
            give back ""
        end
        if rbt_start + rbt_count > length(rbt_bytes) then
            give back ""
        end
        set rbt_text to ""
        try
            set rbt_text to bytes_text(take(skip(rbt_bytes, rbt_start), rbt_count))
        catch error
            set rbt_text to ""
        end
        give back rbt_text
    end

    to looks_like_tls(ll_data)
        import MiniServeText
        import MiniServeHttp
        set ll_bytes to MiniServeText.bytes_of(ll_data)
        if length(ll_bytes) < 3 then
            give back no
        end
        if ll_bytes[0] is not MSL_TLS_CONTENT_HANDSHAKE then
            give back no
        end
        if ll_bytes[1] is not 3 then
            give back no
        end
        if ll_bytes[2] < 0 or ll_bytes[2] > 4 then
            give back no
        end
        give back yes
    end

    to host_is_safe(hs_host)
        import MiniServeText
        import MiniServeHttp
        if not is_text(hs_host) then
            give back no
        end
        set hs_text to trim(hs_host)
        if hs_text is "" then
            give back no
        end
        give back MiniServeHttp.host_header_is_valid(hs_text)
    end

    to parse_client_hello(pc_data)
        import MiniServeText
        import MiniServeHttp
        set pc_bytes to MiniServeText.bytes_of(pc_data)
        if length(pc_bytes) < 5 then
            give back {ok: no, need_more: yes, sni: "", legacy_version: "", versions: [], cipher_count: 0, message: "incomplete TLS record"}
        end
        if pc_bytes[0] is not MSL_TLS_CONTENT_HANDSHAKE then
            give back {ok: no, need_more: no, sni: "", legacy_version: "", versions: [], cipher_count: 0, message: "not a TLS handshake record"}
        end
        set pc_record_version to read_u16(pc_bytes, 1)
        set pc_record_length to read_u16(pc_bytes, 3)
        if pc_record_length is nothing then
            give back {ok: no, need_more: yes, sni: "", legacy_version: "", versions: [], cipher_count: 0, message: "incomplete TLS record header"}
        end
        if length(pc_bytes) < 5 + pc_record_length then
            give back {ok: no, need_more: yes, sni: "", legacy_version: "", versions: [], cipher_count: 0, message: "incomplete TLS record body"}
        end
        if length(pc_bytes) < 9 then
            give back {ok: no, need_more: yes, sni: "", legacy_version: "", versions: [], cipher_count: 0, message: "incomplete TLS handshake"}
        end
        if pc_bytes[5] is not MSL_TLS_HANDSHAKE_CLIENT_HELLO then
            give back {ok: no, need_more: no, sni: "", legacy_version: "", versions: [], cipher_count: 0, message: "not a ClientHello"}
        end
        set pc_hello_length to read_u24(pc_bytes, 6)
        if pc_hello_length is nothing then
            give back {ok: no, need_more: yes, sni: "", legacy_version: "", versions: [], cipher_count: 0, message: "incomplete ClientHello header"}
        end
        if length(pc_bytes) < 9 + pc_hello_length then
            give back {ok: no, need_more: yes, sni: "", legacy_version: "", versions: [], cipher_count: 0, message: "incomplete ClientHello body"}
        end
        set pc_pos to 9
        set pc_strict to yes
        set pc_strict_reason to ""
        set pc_record_end to 5 + pc_record_length
        if pc_record_end > length(pc_bytes) then
            set pc_record_end to length(pc_bytes)
            set pc_strict to no
            set pc_strict_reason to "truncated TLS extension data"
        end
        if 9 + pc_hello_length > pc_record_end then
            set pc_strict to no
            set pc_strict_reason to "truncated TLS extension data"
        end
        set pc_client_version to read_u16(pc_bytes, pc_pos)
        if pc_client_version is nothing then
            give back {ok: no, need_more: no, sni: "", legacy_version: "", versions: [], cipher_count: 0, message: "missing ClientHello version"}
        end
        set pc_pos to pc_pos + 2
        if pc_pos + 32 > length(pc_bytes) then
            give back {ok: no, need_more: yes, sni: "", legacy_version: tls_version_text(pc_client_version), versions: [], cipher_count: 0, message: "incomplete client random"}
        end
        set pc_pos to pc_pos + 32
        set pc_session_length to read_u8(pc_bytes, pc_pos)
        if pc_session_length is nothing then
            give back {ok: no, need_more: yes, sni: "", legacy_version: tls_version_text(pc_client_version), versions: [], cipher_count: 0, message: "missing session id"}
        end
        set pc_pos to pc_pos + 1 + pc_session_length
        set pc_cipher_length to read_u16(pc_bytes, pc_pos)
        if pc_cipher_length is nothing then
            give back {ok: no, need_more: yes, sni: "", legacy_version: tls_version_text(pc_client_version), versions: [], cipher_count: 0, message: "missing cipher suites"}
        end
        // A cipher suite is exactly two bytes; an odd length is a malformed
        // record and must not be silently floored into a smaller suite count.
        if pc_cipher_length - 2 * floor(pc_cipher_length / 2) is not 0 then
            give back {ok: no, need_more: no, sni: "", legacy_version: tls_version_text(pc_client_version), versions: [], cipher_count: 0, message: "odd cipher suite length"}
        end
        set pc_cipher_count to floor(pc_cipher_length / 2)
        set pc_pos to pc_pos + 2 + pc_cipher_length
        set pc_compression_length to read_u8(pc_bytes, pc_pos)
        if pc_compression_length is nothing then
            give back {ok: no, need_more: yes, sni: "", legacy_version: tls_version_text(pc_client_version), versions: [], cipher_count: pc_cipher_count, message: "missing compression methods"}
        end
        set pc_pos to pc_pos + 1 + pc_compression_length
        if pc_pos > pc_record_end then
            set pc_strict to no
            set pc_strict_reason to "truncated TLS extension data"
        end
        if pc_pos + 2 > length(pc_bytes) or pc_pos + 2 > pc_record_end then
            // A record that ends before a complete extensions length field is
            // malformed when the handshake length claimed more bytes.
            if 9 + pc_hello_length > pc_pos then
                set pc_strict to no
                if pc_strict_reason is "" then
                    set pc_strict_reason to "truncated TLS extension data"
                end
            end
            give back {ok: yes, need_more: no, sni: "", legacy_version: tls_version_text(pc_client_version), versions: [], cipher_count: pc_cipher_count, strict_bounds: pc_strict, strict_reason: pc_strict_reason, message: ""}
        end
        set pc_extensions_length to read_u16(pc_bytes, pc_pos)
        if pc_extensions_length is nothing then
            give back {ok: yes, need_more: no, sni: "", legacy_version: tls_version_text(pc_client_version), versions: [], cipher_count: pc_cipher_count, strict_bounds: pc_strict, strict_reason: pc_strict_reason, message: ""}
        end
        set pc_pos to pc_pos + 2
        set pc_hello_end to 9 + pc_hello_length
        set pc_extensions_end to pc_pos + pc_extensions_length
        if pc_extensions_end is not pc_hello_end then
            set pc_strict to no
            if pc_strict_reason is "" then
                set pc_strict_reason to "misaligned TLS extensions"
            end
        end
        if pc_extensions_end > pc_record_end or pc_extensions_end > length(pc_bytes) then
            set pc_extensions_end to pc_record_end
            if pc_extensions_end > length(pc_bytes) then
                set pc_extensions_end to length(pc_bytes)
            end
            set pc_strict to no
            if pc_strict_reason is "" then
                set pc_strict_reason to "truncated TLS extension data"
            end
        end
        if pc_extensions_end > pc_record_end then
            set pc_extensions_end to pc_record_end
            set pc_strict to no
        end
        set pc_sni to ""
        set pc_versions to []
        set pc_seen_extensions to collections.defaultdict(no)
        while pc_pos + 4 <= pc_extensions_end
            set pc_ext_type to read_u16(pc_bytes, pc_pos)
            set pc_ext_length to read_u16(pc_bytes, pc_pos + 2)
            if pc_ext_type is nothing or pc_ext_length is nothing then
                set pc_strict to no
                break
            end
            if collections.get(pc_seen_extensions, pc_ext_type).value is yes then
                set pc_strict to no
                if pc_strict_reason is "" then
                    set pc_strict_reason to "duplicate TLS extension"
                end
            else
                set pc_seen_extensions to collections.put(pc_seen_extensions, pc_ext_type, yes)
            end
            set pc_data_start to pc_pos + 4
            set pc_data_end to pc_data_start + pc_ext_length
            if pc_data_end > pc_extensions_end then
                set pc_strict to no
                if pc_strict_reason is "" then
                    set pc_strict_reason to "truncated TLS extension data"
                end
                break
            end
            if pc_ext_type is 0 then
                if pc_data_start + 2 <= pc_data_end then
                    set pc_sni_list_length to read_u16(pc_bytes, pc_data_start)
                    set pc_sni_pos to pc_data_start + 2
                    set pc_sni_end to pc_data_start + 2 + pc_sni_list_length
                    if pc_sni_list_length is nothing or pc_sni_end is not pc_data_end then
                        set pc_strict to no
                        if pc_strict_reason is "" then
                            set pc_strict_reason to "malformed TLS extension length"
                        end
                    end
                    if pc_sni_end > pc_data_end then
                        set pc_sni_end to pc_data_end
                        set pc_strict to no
                    end
                    if pc_sni_list_length is not nothing then
                        set pc_sni_names to 0
                        while pc_sni_pos + 3 <= pc_sni_end
                            set pc_name_type to read_u8(pc_bytes, pc_sni_pos)
                            set pc_name_length to read_u16(pc_bytes, pc_sni_pos + 1)
                            if pc_name_type is nothing or pc_name_length is nothing then
                                set pc_strict to no
                                break
                            end
                            set pc_name_start to pc_sni_pos + 3
                            if pc_name_start + pc_name_length > pc_sni_end then
                                set pc_strict to no
                                if pc_strict_reason is "" then
                                    set pc_strict_reason to "malformed TLS extension length"
                                end
                                break
                            end
                            set pc_sni_names to pc_sni_names + 1
                            if pc_name_type is 0 then
                                set pc_name_text to ""
                                set pc_name_valid to yes
                                if pc_name_length is nothing or pc_name_length <= 0 then
                                    set pc_name_valid to no
                                else
                                    try
                                        set pc_name_text to bytes_text(take(skip(pc_bytes, pc_name_start), pc_name_length))
                                    catch error
                                        set pc_name_valid to no
                                    end
                                end
                                if pc_name_valid is yes then
                                    if host_is_safe(pc_name_text) is no then
                                        set pc_name_valid to no
                                    end
                                end
                                if pc_name_valid is no then
                                    set pc_strict to no
                                    if pc_strict_reason is "" then
                                        set pc_strict_reason to "invalid TLS SNI"
                                    end
                                else
                                    if pc_sni is not "" then
                                        set pc_strict to no
                                        if pc_strict_reason is "" then
                                            set pc_strict_reason to "duplicate TLS SNI"
                                        end
                                    end
                                    set pc_sni to pc_name_text
                                end
                            end
                            set pc_sni_pos to pc_name_start + pc_name_length
                        end
                        if pc_sni_pos is not pc_sni_end then
                            set pc_strict to no
                            if pc_strict_reason is "" then
                                set pc_strict_reason to "malformed TLS extension length"
                            end
                        end
                        if pc_sni_names is 0 and pc_strict_reason is "" then
                            set pc_strict to no
                            set pc_strict_reason to "invalid TLS SNI"
                        end
                        if pc_sni is "" and pc_strict_reason is "" then
                            set pc_strict to no
                            set pc_strict_reason to "invalid TLS SNI"
                        end
                    end
                else
                    set pc_strict to no
                    if pc_strict_reason is "" then
                        set pc_strict_reason to "malformed TLS extension length"
                    end
                end
            else if pc_ext_type is 43 then
                set pc_versions_pos to pc_data_start
                if pc_versions_pos + 1 <= pc_data_end then
                    set pc_versions_length to read_u8(pc_bytes, pc_versions_pos)
                    set pc_versions_pos to pc_versions_pos + 1
                    if pc_versions_length is not nothing then
                        if pc_versions_length - 2 * floor(pc_versions_length / 2) is not 0 then
                            set pc_strict to no
                            if pc_strict_reason is "" then
                                set pc_strict_reason to "odd supported versions length"
                            end
                        end
                        set pc_version_end to pc_versions_pos + pc_versions_length
                        if pc_version_end > pc_data_end then
                            set pc_version_end to pc_data_end
                            set pc_strict to no
                        end
                        if pc_versions_pos + pc_versions_length is not pc_data_end then
                            set pc_strict to no
                            if pc_strict_reason is "" then
                                set pc_strict_reason to "malformed TLS extension length"
                            end
                        end
                        while pc_versions_pos + 2 <= pc_version_end
                            set pc_version_code to read_u16(pc_bytes, pc_versions_pos)
                            if pc_version_code is nothing then
                                break
                            end
                            set pc_versions to push(pc_versions, tls_version_text(pc_version_code))
                            set pc_versions_pos to pc_versions_pos + 2
                        end
                        if pc_versions_pos is not pc_version_end then
                            set pc_strict to no
                        end
                    end
                else
                    set pc_strict to no
                    if pc_strict_reason is "" then
                        set pc_strict_reason to "malformed TLS extension length"
                    end
                end
            end
            set pc_pos to pc_data_end
        end
        if pc_pos is not pc_extensions_end then
            set pc_strict to no
            if pc_strict_reason is "" then
                set pc_strict_reason to "misaligned TLS extensions"
            end
        end
        if length(pc_bytes) > 5 + pc_record_length then
            set pc_strict to no
            if pc_strict_reason is "" then
                set pc_strict_reason to "trailing TLS record data"
            end
        end
        if 9 + pc_hello_length is not 5 + pc_record_length then
            set pc_strict to no
            if pc_strict_reason is "" then
                set pc_strict_reason to "trailing TLS record data"
            end
        end
        give back {ok: yes, need_more: no, sni: pc_sni, legacy_version: tls_version_text(pc_client_version), versions: pc_versions, cipher_count: pc_cipher_count, strict_bounds: pc_strict, strict_reason: pc_strict_reason, message: ""}
    end

    // Strict variant for callers that must fail closed on truncated or
    // over-declared extension data instead of best-effort parsing it.
    to parse_client_hello_strict(pch_data)
        set pch_parsed to parse_client_hello(pch_data)
        if pch_parsed.ok is no then
            give back pch_parsed
        end
        if pch_parsed.strict_bounds is no then
            set pch_parsed.ok to no
            if is_text(pch_parsed.strict_reason) and pch_parsed.strict_reason is not "" then
                set pch_parsed.message to pch_parsed.strict_reason
            else
                set pch_parsed.message to "truncated TLS extension data"
            end
            give back pch_parsed
        end
        give back pch_parsed
    end

    to read_text_file(rt_path)
        import MiniServeText
        import MiniServeHttp
        if not is_text(rt_path) or rt_path is "" then
            give back {ok: no, text: "", message: "missing path"}
        end
        set rt_lower to lowercase(text.replace(rt_path, "\\", "/"))
        if starts_with(rt_lower, "/dev/") or starts_with(rt_lower, "/proc/") or starts_with(rt_lower, "/sys/") then
            give back {ok: no, text: "", message: "special file path: " + rt_path}
        end
        if files.exists(rt_path) is no then
            give back {ok: no, text: "", message: "file not found: " + rt_path}
        end
        try
            set rt_list to path.list(rt_path)
            if is_list(rt_list) then
                give back {ok: no, text: "", message: "path is a directory: " + rt_path}
            end
        catch error
            set rt_list to nothing
        end
        set rt_size to -1
        try
            set rt_size to files.size(rt_path)
        catch error
            set rt_size to -1
        end
        if is_number(rt_size) and rt_size >= 0 and rt_size > 1048576 then
            give back {ok: no, text: "", message: "file too large: " + rt_path}
        end
        set rt_text to ""
        try
            set rt_text to files.read(rt_path)
        catch error of Error rt_problem
            give back {ok: no, text: "", message: rt_problem.message}
        end
        if MiniServeText.byte_length(rt_text) > 1048576 then
            give back {ok: no, text: "", message: "file too large: " + rt_path}
        end
        give back {ok: yes, text: rt_text, message: ""}
    end

    to msl_bytes_slice(bs_bytes, bs_start, bs_count)
        import MiniServeText
        import MiniServeHttp
        set bs_from to floor(bs_start)
        set bs_size to floor(bs_count)
        if bs_from < 0 then
            set bs_from to 0
        end
        if bs_size < 0 then
            set bs_size to 0
        end
        if bs_from > length(bs_bytes) then
            set bs_from to length(bs_bytes)
        end
        if bs_from + bs_size > length(bs_bytes) then
            set bs_size to length(bs_bytes) - bs_from
        end
        give back take(skip(bs_bytes, bs_from), bs_size)
    end

    to msl_der_tlv(dt_bytes, dt_pos)
        import MiniServeText
        import MiniServeHttp
        if dt_pos < 0 or dt_pos >= length(dt_bytes) then
            give back {ok: no, tag: 0, length: 0, start: 0, finish: 0, message: "truncated DER tag"}
        end
        set dt_tag to dt_bytes[dt_pos]
        set dt_cursor to dt_pos + 1
        if dt_cursor >= length(dt_bytes) then
            give back {ok: no, tag: dt_tag, length: 0, start: 0, finish: 0, message: "truncated DER length"}
        end
        set dt_first to dt_bytes[dt_cursor]
        set dt_cursor to dt_cursor + 1
        set dt_len to 0
        if dt_first < 128 then
            set dt_len to dt_first
        else
            set dt_count to dt_first - 128
            if dt_count is 0 then
                give back {ok: no, tag: dt_tag, length: 0, start: 0, finish: 0, message: "indefinite DER length"}
            end
            if dt_count > 4 or dt_cursor + dt_count > length(dt_bytes) then
                give back {ok: no, tag: dt_tag, length: 0, start: 0, finish: 0, message: "truncated DER length"}
            end
            if dt_bytes[dt_cursor] is 0 then
                give back {ok: no, tag: dt_tag, length: 0, start: 0, finish: 0, message: "non-minimal DER length"}
            end
            set dt_i to 0
            while dt_i < dt_count
                set dt_len to dt_len * 256 + dt_bytes[dt_cursor]
                set dt_cursor to dt_cursor + 1
                set dt_i to dt_i + 1
            end
            if dt_len < 128 then
                give back {ok: no, tag: dt_tag, length: dt_len, start: 0, finish: 0, message: "non-minimal DER length"}
            end
        end
        set dt_start to dt_cursor
        set dt_finish to dt_cursor + dt_len
        if dt_finish > length(dt_bytes) then
            give back {ok: no, tag: dt_tag, length: dt_len, start: dt_start, finish: dt_finish, message: "truncated DER value"}
        end
        if dt_tag is 2 then
            if dt_len is 0 then
                give back {ok: no, tag: dt_tag, length: dt_len, start: dt_start, finish: dt_finish, message: "invalid DER integer"}
            end
            if dt_len > 1 then
                if dt_bytes[dt_start] is 0 and dt_bytes[dt_start + 1] < 128 then
                    give back {ok: no, tag: dt_tag, length: dt_len, start: dt_start, finish: dt_finish, message: "non-minimal DER integer"}
                end
                if dt_bytes[dt_start] is 255 and dt_bytes[dt_start + 1] >= 128 then
                    give back {ok: no, tag: dt_tag, length: dt_len, start: dt_start, finish: dt_finish, message: "non-minimal DER integer"}
                end
            end
        end
        give back {ok: yes, tag: dt_tag, length: dt_len, start: dt_start, finish: dt_finish, message: ""}
    end

    to msl_der_positive_integer(pi_bytes, pi_tlv)
        if not is_record(pi_tlv) or pi_tlv.ok is no or pi_tlv.tag is not 2 or pi_tlv.length < 1 then
            give back no
        end
        if pi_tlv.start < 0 or pi_tlv.finish > length(pi_bytes) or pi_tlv.start >= pi_tlv.finish then
            give back no
        end
        // DER positive integers must have no redundant leading zero/FF pair
        // and the sign bit must be clear.
        set pi_first to pi_bytes[pi_tlv.start]
        if pi_first >= 128 then
            give back no
        end
        if pi_tlv.length > 1 and pi_first is 0 then
            if pi_bytes[pi_tlv.start + 1] < 128 then
                give back no
            end
        end
        give back yes
    end

    to msl_der_validate_children(vc_bytes, vc_start, vc_finish, vc_depth)
        if vc_depth > 64 then
            give back {ok: no, message: "DER nesting too deep"}
        end
        set vc_pos to vc_start
        while vc_pos < vc_finish
            set vc_tlv to msl_der_tlv(vc_bytes, vc_pos)
            if vc_tlv.ok is no or vc_tlv.finish > vc_finish then
                give back {ok: no, message: "invalid DER child"}
            end
            set vc_constructed to floor(vc_tlv.tag / 32) % 2
            if vc_constructed is 1 then
                set vc_kids to msl_der_validate_children(vc_bytes, vc_tlv.start, vc_tlv.finish, vc_depth + 1)
                if vc_kids.ok is no then
                    give back vc_kids
                end
            end
            set vc_pos to vc_tlv.finish
        end
        give back {ok: yes, message: ""}
    end

    to msl_der_children(dc_bytes, dc_start, dc_finish)
        import MiniServeText
        import MiniServeHttp
        set dc_out to []
        set dc_pos to dc_start
        while dc_pos < dc_finish
            set dc_tlv to msl_der_tlv(dc_bytes, dc_pos)
            if dc_tlv.ok is no then
                give back {ok: no, children: [], message: dc_tlv.message}
            end
            if dc_tlv.finish > dc_finish then
                give back {ok: no, children: [], message: "DER child exceeds parent"}
            end
            set dc_out to push(dc_out, dc_tlv)
            set dc_pos to dc_tlv.finish
        end
        give back {ok: yes, children: dc_out, message: ""}
    end

    to msl_der_validate_sequence(dv_bytes)
        import MiniServeText
        import MiniServeHttp
        set dv_outer to msl_der_tlv(dv_bytes, 0)
        if dv_outer.ok is no then
            give back {ok: no, message: dv_outer.message}
        end
        if dv_outer.tag is not 48 then
            give back {ok: no, message: "DER outer value is not a sequence"}
        end
        if dv_outer.finish is not length(dv_bytes) then
            give back {ok: no, message: "DER has trailing data"}
        end
        set dv_tree to msl_der_validate_children(dv_bytes, dv_outer.start, dv_outer.finish, 0)
        if dv_tree.ok is no then
            give back {ok: no, message: dv_tree.message}
        end
        give back {ok: yes, message: ""}
    end

    to msl_pem_extract(pe_text, pe_label)
        import MiniServeText
        import MiniServeHttp
        set pe_begin to "-----BEGIN " + pe_label + "-----"
        set pe_end to "-----END " + pe_label + "-----"
        set pe_begin_at to text.index_of(pe_text, pe_begin)
        if pe_begin_at is nothing then
            give back {ok: no, der: [], message: pe_label + " PEM is missing BEGIN marker"}
        end
        set pe_after to pe_begin_at + length(pe_begin)
        set pe_tail to MiniServeText.slice_safe(pe_text, pe_after, length(pe_text) - pe_after)
        set pe_end_at to text.index_of(pe_tail, pe_end)
        if pe_end_at is nothing then
            give back {ok: no, der: [], message: pe_label + " PEM is incomplete"}
        end
        set pe_after_end to pe_after + pe_end_at + length(pe_end)
        set pe_remaining to trim(MiniServeText.slice_safe(pe_text, pe_after_end, length(pe_text) - pe_after_end))
        if pe_remaining is not "" then
            give back {ok: no, der: [], message: pe_label + " PEM has trailing or extra blocks"}
        end
        if text.index_of(pe_tail, pe_begin) is not nothing then
            give back {ok: no, der: [], message: pe_label + " PEM has multiple blocks"}
        end
        set pe_body to MiniServeText.slice_safe(pe_tail, 0, pe_end_at)
        set pe_compact to ""
        for each pe_line in text.split(pe_body, "\n")
            set pe_clean to trim(pe_line)
            if pe_clean is not "" then
                set pe_compact to pe_compact + pe_clean
            end
        end
        if pe_compact is "" then
            give back {ok: no, der: [], message: pe_label + " PEM body is empty"}
        end
        set pe_der to []
        try
            set pe_der to base64.decode(pe_compact)
        catch error
            give back {ok: no, der: [], message: pe_label + " PEM body is not valid base64"}
        end
        if length(pe_der) is 0 then
            give back {ok: no, der: [], message: pe_label + " PEM body is empty"}
        end
        give back {ok: yes, der: pe_der, message: ""}
    end

    to msl_der_bits(db_bytes, db_tlv)
        if not is_record(db_tlv) or db_tlv.tag is not 2 then
            give back 0
        end
        if msl_der_positive_integer(db_bytes, db_tlv) is no then
            give back 0
        end
        if db_tlv.length is 0 then
            give back 0
        end
        set db_i to 0
        while db_i < db_tlv.length and db_bytes[db_tlv.start + db_i] is 0
            set db_i to db_i + 1
        end
        if db_i is db_tlv.length then
            give back 0
        end
        set db_first to db_bytes[db_tlv.start + db_i]
        set db_lead to 0
        while db_first < 128 and db_lead < 7
            set db_first to db_first * 2
            set db_lead to db_lead + 1
        end
        give back (db_tlv.length - db_i) * 8 - db_lead
    end

    to msl_der_smallint(ds_bytes, ds_tlv)
        if not is_record(ds_tlv) or ds_tlv.tag is not 2 then
            give back 0
        end
        if msl_der_positive_integer(ds_bytes, ds_tlv) is no then
            give back 0
        end
        if ds_tlv.length is 0 or ds_tlv.length > 6 then
            give back 0
        end
        set ds_value to 0
        set ds_i to 0
        while ds_i < ds_tlv.length
            set ds_value to ds_value * 256 + ds_bytes[ds_tlv.start + ds_i]
            set ds_i to ds_i + 1
        end
        give back ds_value
    end

    to msl_bytes_equal(be_left, be_right)
        import MiniServeText
        if not is_list(be_left) or not is_list(be_right) then
            give back no
        end
        // Constant-time comparison over the maximum length: never return early
        // on length mismatch or the first differing byte.
        set be_left_len to length(be_left)
        set be_right_len to length(be_right)
        if be_left_len > MSL_MAX_CRYPTO_COMPARE_BYTES or be_right_len > MSL_MAX_CRYPTO_COMPARE_BYTES then
            give back no
        end
        set be_check to 0
        while be_check < be_left_len
            set be_el to be_left[be_check]
            if MiniServeText.is_finite_safe_number(be_el) is no then
                give back no
            end
            if floor(be_el) is not be_el or be_el < 0 or be_el > 255 then
                give back no
            end
            set be_check to be_check + 1
        end
        set be_check to 0
        while be_check < be_right_len
            set be_er to be_right[be_check]
            if MiniServeText.is_finite_safe_number(be_er) is no then
                give back no
            end
            if floor(be_er) is not be_er or be_er < 0 or be_er > 255 then
                give back no
            end
            set be_check to be_check + 1
        end
        set be_max to be_left_len
        if be_right_len > be_max then
            set be_max to be_right_len
        end
        set be_diff to abs(be_left_len - be_right_len)
        set be_i to 0
        while be_i < be_max
            set be_lb to 0
            set be_rb to 0
            if be_i < be_left_len then
                set be_lb to be_left[be_i]
            end
            if be_i < be_right_len then
                set be_rb to be_right[be_i]
            end
            set be_diff to be_diff + abs(be_lb - be_rb)
            set be_i to be_i + 1
        end
        give back be_diff is 0
    end

    to msl_hex_bytes(hb_text)
        import MiniServeText
        import MiniServeHttp
        set hb_out to []
        if not is_text(hb_text) then
            give back hb_out
        end
        set hb_i to 0
        while hb_i + 1 < length(hb_text)
            set hb_hi to MiniServeText.hex_value(MiniServeText.char_at(hb_text, hb_i))
            set hb_lo to MiniServeText.hex_value(MiniServeText.char_at(hb_text, hb_i + 1))
            if hb_hi is nothing or hb_lo is nothing then
                give back []
            end
            set hb_out to push(hb_out, hb_hi * 16 + hb_lo)
            set hb_i to hb_i + 2
        end
        give back hb_out
    end

    to msl_curve_info(ci_curve)
        if ci_curve is "p256" then
            give back {ok: yes, curve: "p256", limbs: 16, point_length: 65, p_hex: MSL_CURVE_P256_P_HEX, a_hex: MSL_CURVE_P256_A_HEX, b_hex: MSL_CURVE_P256_B_HEX, r2_hex: MSL_CURVE_P256_R2_HEX, order_hex: MSL_CURVE_P256_N_HEX}
        else if ci_curve is "p384" then
            give back {ok: yes, curve: "p384", limbs: 24, point_length: 97, p_hex: MSL_CURVE_P384_P_HEX, a_hex: MSL_CURVE_P384_A_HEX, b_hex: MSL_CURVE_P384_B_HEX, r2_hex: MSL_CURVE_P384_R2_HEX, order_hex: MSL_CURVE_P384_N_HEX}
        else if ci_curve is "p521" then
            give back {ok: yes, curve: "p521", limbs: 33, point_length: 133, p_hex: MSL_CURVE_P521_P_HEX, a_hex: MSL_CURVE_P521_A_HEX, b_hex: MSL_CURVE_P521_B_HEX, r2_hex: MSL_CURVE_P521_R2_HEX, order_hex: MSL_CURVE_P521_N_HEX}
        end
        give back {ok: no, curve: "", limbs: 0, point_length: 0, p_hex: "", a_hex: "", b_hex: "", r2_hex: "", order_hex: ""}
    end

    to msl_limbs_from_bytes(lfb_bytes, lfb_count)
        set lfb_out to []
        set lfb_i to length(lfb_bytes) - 1
        while length(lfb_out) < lfb_count
            set lfb_lo to 0
            set lfb_hi to 0
            if lfb_i >= 0 then
                set lfb_lo to lfb_bytes[lfb_i]
            end
            if lfb_i - 1 >= 0 then
                set lfb_hi to lfb_bytes[lfb_i - 1]
            end
            set lfb_out to push(lfb_out, lfb_hi * 256 + lfb_lo)
            set lfb_i to lfb_i - 2
        end
        give back lfb_out
    end

    to msl_limbs_compare(lc_left, lc_right)
        set lc_i to length(lc_left) - 1
        while lc_i >= 0
            if lc_left[lc_i] < lc_right[lc_i] then
                give back -1
            end
            if lc_left[lc_i] > lc_right[lc_i] then
                give back 1
            end
            set lc_i to lc_i - 1
        end
        give back 0
    end

    to msl_limbs_equal(le_left, le_right)
        give back msl_limbs_compare(le_left, le_right) is 0
    end

    to msl_limbs_sub(ls_left, ls_right)
        set ls_out to []
        set ls_borrow to 0
        set ls_i to 0
        while ls_i < length(ls_left)
            set ls_diff to ls_left[ls_i] - ls_right[ls_i] - ls_borrow
            if ls_diff < 0 then
                set ls_diff to ls_diff + 65536
                set ls_borrow to 1
            else
                set ls_borrow to 0
            end
            set ls_out to push(ls_out, ls_diff)
            set ls_i to ls_i + 1
        end
        give back ls_out
    end

    to msl_limbs_add_mod(la_left, la_right, la_mod)
        set la_out to []
        set la_carry to 0
        set la_i to 0
        while la_i < length(la_left)
            set la_sum to la_left[la_i] + la_right[la_i] + la_carry
            set la_out to push(la_out, la_sum % 65536)
            set la_carry to floor(la_sum / 65536)
            set la_i to la_i + 1
        end
        if la_carry > 0 or msl_limbs_compare(la_out, la_mod) >= 0 then
            set la_out to msl_limbs_sub(la_out, la_mod)
        end
        give back la_out
    end

    to msl_list_set(ls_items, ls_index, ls_value)
        set ls_out to []
        set ls_i to 0
        while ls_i < length(ls_items)
            if ls_i is ls_index then
                set ls_out to push(ls_out, ls_value)
            else
                set ls_out to push(ls_out, ls_items[ls_i])
            end
            set ls_i to ls_i + 1
        end
        give back ls_out
    end

    to msl_mont_mul(ma_left, ma_right, ma_mod)
        set ma_n to length(ma_mod)
        set ma_t to []
        set ma_init to 0
        while ma_init < ma_n + 2
            set ma_t to push(ma_t, 0)
            set ma_init to ma_init + 1
        end
        // CIOS Montgomery multiplication in base 2^16. For P-256, P-384 and
        // P-521 the low modulus limb is 0xFFFF, so -p^-1 mod 2^16 is 1.
        set ma_i to 0
        while ma_i < ma_n
            set ma_b to ma_right[ma_i]
            set ma_carry to 0
            set ma_j to 0
            while ma_j < ma_n
                set ma_uv to ma_t[ma_j] + ma_left[ma_j] * ma_b + ma_carry
                set ma_t to msl_list_set(ma_t, ma_j, ma_uv % 65536)
                set ma_carry to floor(ma_uv / 65536)
                set ma_j to ma_j + 1
            end
            set ma_uv to ma_t[ma_n] + ma_carry
            set ma_t to msl_list_set(ma_t, ma_n, ma_uv % 65536)
            set ma_t to msl_list_set(ma_t, ma_n + 1, floor(ma_uv / 65536))
            set ma_m to ma_t[0]
            set ma_carry to floor((ma_t[0] + ma_m * ma_mod[0]) / 65536)
            set ma_j to 1
            while ma_j < ma_n
                set ma_uv to ma_t[ma_j] + ma_m * ma_mod[ma_j] + ma_carry
                set ma_t to msl_list_set(ma_t, ma_j - 1, ma_uv % 65536)
                set ma_carry to floor(ma_uv / 65536)
                set ma_j to ma_j + 1
            end
            set ma_uv to ma_t[ma_n] + ma_carry
            set ma_t to msl_list_set(ma_t, ma_n - 1, ma_uv % 65536)
            set ma_t to msl_list_set(ma_t, ma_n, ma_t[ma_n + 1] + floor(ma_uv / 65536))
            set ma_t to msl_list_set(ma_t, ma_n + 1, 0)
            set ma_i to ma_i + 1
        end
        set ma_result to []
        set ma_i to 0
        while ma_i < ma_n
            set ma_result to push(ma_result, ma_t[ma_i])
            set ma_i to ma_i + 1
        end
        if ma_t[ma_n] > 0 or msl_limbs_compare(ma_result, ma_mod) >= 0 then
            set ma_result to msl_limbs_sub(ma_result, ma_mod)
        end
        give back ma_result
    end

    to msl_big_mul(mm_left, mm_right)
        set mm_n to length(mm_left)
        set mm_out to []
        set mm_carry to 0
        set mm_k to 0
        while mm_k < 2 * mm_n - 1
            set mm_sum to mm_carry
            set mm_i to 0
            if mm_k >= mm_n then
                set mm_i to mm_k - mm_n + 1
            end
            while mm_i < mm_n and mm_i <= mm_k
                set mm_sum to mm_sum + mm_left[mm_i] * mm_right[mm_k - mm_i]
                set mm_i to mm_i + 1
            end
            set mm_out to push(mm_out, mm_sum % 65536)
            set mm_carry to floor(mm_sum / 65536)
            set mm_k to mm_k + 1
        end
        set mm_out to push(mm_out, mm_carry)
        give back mm_out
    end

    to msl_mont_reduce_gen(mr_product, mr_mod, mr_ninv)
        set mr_n to length(mr_mod)
        // Compute M such that product + M*mod is divisible by R = 2^(16*n),
        // then return (product + M*mod) / R. All sums are column-wise so no
        // quadratic list rewriting is needed.
        set mr_m to []
        set mr_carry to 0
        set mr_i to 0
        while mr_i < mr_n
            set mr_sum to mr_product[mr_i] + mr_carry
            set mr_j to 0
            while mr_j < mr_i
                set mr_idx to mr_i - mr_j
                if mr_idx < mr_n then
                    set mr_sum to mr_sum + mr_m[mr_j] * mr_mod[mr_idx]
                end
                set mr_j to mr_j + 1
            end
            set mr_mi to ((mr_sum % 65536) * mr_ninv) % 65536
            set mr_m to push(mr_m, mr_mi)
            set mr_carry to floor((mr_sum + mr_mi * mr_mod[0]) / 65536)
            set mr_i to mr_i + 1
        end
        set mr_high to []
        set mr_k to mr_n
        while mr_k <= 2 * mr_n
            set mr_sum to mr_carry
            if mr_k < length(mr_product) then
                set mr_sum to mr_sum + mr_product[mr_k]
            end
            set mr_j to 0
            while mr_j < mr_n
                set mr_idx to mr_k - mr_j
                if mr_idx >= 0 and mr_idx < mr_n then
                    set mr_sum to mr_sum + mr_m[mr_j] * mr_mod[mr_idx]
                end
                set mr_j to mr_j + 1
            end
            set mr_high to push(mr_high, mr_sum % 65536)
            set mr_carry to floor(mr_sum / 65536)
            set mr_k to mr_k + 1
        end
        // Conditionally subtract the modulus once: result is < 2*mod.
        set mr_ge to no
        set mr_cmp to length(mr_high) - 1
        while mr_cmp >= 0
            set mr_want to 0
            if mr_cmp < mr_n then
                set mr_want to mr_mod[mr_cmp]
            end
            if mr_high[mr_cmp] > mr_want then
                set mr_ge to yes
                set mr_cmp to -1
            else if mr_high[mr_cmp] < mr_want then
                set mr_cmp to -1
            else
                set mr_cmp to mr_cmp - 1
            end
        end
        set mr_out to []
        if mr_ge is yes then
            set mr_borrow to 0
            set mr_i to 0
            while mr_i < mr_n
                set mr_diff to mr_high[mr_i] - mr_mod[mr_i] - mr_borrow
                if mr_diff < 0 then
                    set mr_diff to mr_diff + 65536
                    set mr_borrow to 1
                else
                    set mr_borrow to 0
                end
                set mr_out to push(mr_out, mr_diff)
                set mr_i to mr_i + 1
            end
        else
            set mr_i to 0
            while mr_i < mr_n
                set mr_out to push(mr_out, mr_high[mr_i])
                set mr_i to mr_i + 1
            end
        end
        give back mr_out
    end

    to msl_mont_mul_gen(ma_left, ma_right, ma_mod, ma_ninv)
        set ma_product to msl_big_mul(ma_left, ma_right)
        give back msl_mont_reduce_gen(ma_product, ma_mod, ma_ninv)
    end

    to msl_strip_leading_zero(sz_bytes)
        if not is_list(sz_bytes) then
            give back []
        end
        set sz_i to 0
        while sz_i < length(sz_bytes) and sz_bytes[sz_i] is 0
            set sz_i to sz_i + 1
        end
        if sz_i >= length(sz_bytes) then
            give back []
        end
        give back take(skip(sz_bytes, sz_i), length(sz_bytes) - sz_i)
    end

    to msl_limbs_to_bytes(lb_limbs, lb_count)
        set lb_out to []
        set lb_i to 0
        while lb_i < lb_count
            set lb_d to lb_count - 1 - lb_i
            set lb_limb_index to floor(lb_d / 2)
            set lb_limb to 0
            if lb_limb_index < length(lb_limbs) then
                set lb_limb to lb_limbs[lb_limb_index]
            end
            if lb_d % 2 is 0 then
                set lb_out to push(lb_out, lb_limb % 256)
            else
                set lb_out to push(lb_out, floor(lb_limb / 256))
            end
            set lb_i to lb_i + 1
        end
        give back lb_out
    end

    to msl_rsa_powmod(rp_base, rp_exponent, rp_modulus)
        import MiniServeText
        set rp_mod to msl_strip_leading_zero(rp_modulus)
        if length(rp_mod) is 0 then
            give back []
        end
        set rp_k to length(rp_mod)
        if rp_mod[rp_k - 1] % 2 is not 1 then
            give back []
        end
        set rp_n to floor((rp_k + 1) / 2)
        set rp_mod_limbs to msl_limbs_from_bytes(rp_mod, rp_n)
        if rp_mod_limbs[0] % 2 is not 1 then
            give back []
        end
        set rp_base_mod to msl_strip_leading_zero(rp_base)
        if length(rp_base_mod) > rp_k then
            give back []
        end
        set rp_base_limbs to msl_limbs_from_bytes(rp_base_mod, rp_n)
        if msl_limbs_compare(rp_base_limbs, rp_mod_limbs) >= 0 then
            give back []
        end
        // Inverse of odd modulus limb modulo 2^16 via Newton iteration,
        // then negate to get -m^-1 mod 2^16 for Montgomery reduction.
        set rp_inv to 1
        set rp_mod0 to rp_mod_limbs[0]
        set rp_iter to 0
        while rp_iter < 5
            set rp_ax to (rp_mod0 * rp_inv) % 65536
            set rp_term to (2 - rp_ax + 65536) % 65536
            set rp_inv to (rp_inv * rp_term) % 65536
            set rp_iter to rp_iter + 1
        end
        set rp_ninv to (65536 - rp_inv) % 65536
        // R = 2^(16*n); R2 = R^2 mod n = 2^(32*n) mod n.
        set rp_one to []
        set rp_z to 0
        while rp_z < rp_n
            set rp_one to push(rp_one, 0)
            set rp_z to rp_z + 1
        end
        set rp_one to msl_list_set(rp_one, 0, 1)
        set rp_r2 to rp_one
        set rp_doublings to 32 * rp_n
        set rp_d to 0
        while rp_d < rp_doublings
            set rp_r2 to msl_limbs_add_mod(rp_r2, rp_r2, rp_mod_limbs)
            set rp_d to rp_d + 1
        end
        set rp_base_m to msl_mont_mul_gen(rp_base_limbs, rp_r2, rp_mod_limbs, rp_ninv)
        set rp_result_m to msl_mont_mul_gen(rp_one, rp_r2, rp_mod_limbs, rp_ninv)
        // Collect exponent bits least-significant first, then square-and-multiply.
        set rp_bits to []
        set rp_exp to rp_exponent
        while rp_exp > 0
            set rp_bits to push(rp_bits, rp_exp % 2)
            set rp_exp to floor(rp_exp / 2)
        end
        set rp_bi to length(rp_bits) - 1
        while rp_bi >= 0
            set rp_result_m to msl_mont_mul_gen(rp_result_m, rp_result_m, rp_mod_limbs, rp_ninv)
            if rp_bits[rp_bi] is 1 then
                set rp_result_m to msl_mont_mul_gen(rp_result_m, rp_base_m, rp_mod_limbs, rp_ninv)
            end
            set rp_bi to rp_bi - 1
        end
        set rp_out_m to msl_mont_mul_gen(rp_result_m, rp_one, rp_mod_limbs, rp_ninv)
        give back msl_limbs_to_bytes(rp_out_m, rp_k)
    end

    to msl_pkcs1_expected(pe_hash_hex, pe_prefix)
        import MiniServeText
        set pe_digest to msl_hex_bytes(lowercase(pe_hash_hex))
        set pe_tail to []
        for each pe_b in pe_prefix
            set pe_tail to push(pe_tail, pe_b)
        end
        for each pe_db in pe_digest
            set pe_tail to push(pe_tail, pe_db)
        end
        give back pe_tail
    end

    to msl_rsa_verify_signature(rv_modulus, rv_exponent, rv_signature, rv_hash_hex, rv_prefix)
        import MiniServeText
        set rv_mod to msl_strip_leading_zero(rv_modulus)
        set rv_exp_bytes to msl_strip_leading_zero(rv_exponent)
        set rv_sig to msl_strip_leading_zero(rv_signature)
        if length(rv_mod) is 0 or length(rv_sig) is 0 or length(rv_sig) > length(rv_mod) then
            give back no
        end
        if length(rv_exp_bytes) is 0 or length(rv_exp_bytes) > 8 then
            give back no
        end
        set rv_exponent to 0
        set rv_exp_i to 0
        while rv_exp_i < length(rv_exp_bytes)
            set rv_exponent to rv_exponent * 256 + rv_exp_bytes[rv_exp_i]
            set rv_exp_i to rv_exp_i + 1
        end
        if rv_exponent < 3 or rv_exponent % 2 is not 1 then
            give back no
        end
        set rv_em to msl_rsa_powmod(rv_sig, rv_exponent, rv_mod)
        if length(rv_em) is not length(rv_mod) then
            give back no
        end
        set rv_tail to msl_pkcs1_expected(rv_hash_hex, rv_prefix)
        if length(rv_mod) < length(rv_tail) + 11 then
            give back no
        end
        set rv_expected to []
        set rv_i to 0
        while rv_i < length(rv_tail)
            set rv_expected to push(rv_expected, rv_tail[rv_i])
            set rv_i to rv_i + 1
        end
        // Build EMSA-PKCS1-v1_5: 0x00 0x01 0xFF... 0x00 || DigestInfo.
        set rv_prefix_len to length(rv_mod) - length(rv_expected)
        set rv_full to []
        set rv_j to 0
        while rv_j < rv_prefix_len
            if rv_j is 0 then
                set rv_full to push(rv_full, 0)
            else if rv_j is 1 then
                set rv_full to push(rv_full, 1)
            else if rv_j is rv_prefix_len - 1 then
                set rv_full to push(rv_full, 0)
            else
                set rv_full to push(rv_full, 255)
            end
            set rv_j to rv_j + 1
        end
        for each rv_eb in rv_expected
            set rv_full to push(rv_full, rv_eb)
        end
        give back msl_bytes_equal(rv_em, rv_full)
    end

    to msl_ec_point_on_curve(op_point, op_curve)
        import MiniServeText
        import MiniServeHttp
        set op_info to msl_curve_info(op_curve)
        if op_info.ok is no then
            give back no
        end
        if not is_list(op_point) or length(op_point) is not op_info.point_length then
            give back no
        end
        if op_point[0] is not 4 then
            give back no
        end
        set op_coord_len to (op_info.point_length - 1) / 2
        set op_x_bytes to msl_bytes_slice(op_point, 1, op_coord_len)
        set op_y_bytes to msl_bytes_slice(op_point, op_coord_len + 1, op_coord_len)
        set op_n to op_info.limbs
        set op_p to msl_limbs_from_bytes(msl_hex_bytes(op_info.p_hex), op_n)
        set op_a to msl_limbs_from_bytes(msl_hex_bytes(op_info.a_hex), op_n)
        set op_b to msl_limbs_from_bytes(msl_hex_bytes(op_info.b_hex), op_n)
        set op_r2 to msl_limbs_from_bytes(msl_hex_bytes(op_info.r2_hex), op_n)
        set op_x to msl_limbs_from_bytes(op_x_bytes, op_n)
        set op_y to msl_limbs_from_bytes(op_y_bytes, op_n)
        if msl_limbs_compare(op_x, op_p) >= 0 or msl_limbs_compare(op_y, op_p) >= 0 then
            give back no
        end
        set op_x_m to msl_mont_mul(op_x, op_r2, op_p)
        set op_y_m to msl_mont_mul(op_y, op_r2, op_p)
        set op_a_m to msl_mont_mul(op_a, op_r2, op_p)
        set op_b_m to msl_mont_mul(op_b, op_r2, op_p)
        set op_lhs to msl_mont_mul(op_y_m, op_y_m, op_p)
        set op_x2 to msl_mont_mul(op_x_m, op_x_m, op_p)
        set op_x3 to msl_mont_mul(op_x2, op_x_m, op_p)
        set op_ax to msl_mont_mul(op_a_m, op_x_m, op_p)
        set op_rhs to msl_limbs_add_mod(msl_limbs_add_mod(op_x3, op_ax, op_p), op_b_m, op_p)
        give back msl_limbs_equal(op_lhs, op_rhs)
    end

    to msl_bytes_all_zero(az_bytes)
        if not is_list(az_bytes) then
            give back yes
        end
        set az_i to 0
        while az_i < length(az_bytes)
            if az_bytes[az_i] is not 0 then
                give back no
            end
            set az_i to az_i + 1
        end
        give back yes
    end

    to msl_ec_point_strong(es_point)
        if not is_list(es_point) then
            give back no
        end
        set es_length to length(es_point)
        if es_length is 0 then
            give back no
        end
        if es_point[0] is not 4 then
            give back no
        end
        set es_curve to ""
        if es_length is 65 then
            set es_curve to "p256"
        else if es_length is 97 then
            set es_curve to "p384"
        else if es_length is 133 then
            set es_curve to "p521"
        end
        if es_curve is "" then
            give back no
        end
        set es_info to msl_curve_info(es_curve)
        if es_info.ok is no then
            give back no
        end
        set es_coord_len to (es_info.point_length - 1) / 2
        set es_x to msl_limbs_from_bytes(msl_bytes_slice(es_point, 1, es_coord_len), es_info.limbs)
        set es_y to msl_limbs_from_bytes(msl_bytes_slice(es_point, es_coord_len + 1, es_coord_len), es_info.limbs)
        set es_p to msl_limbs_from_bytes(msl_hex_bytes(es_info.p_hex), es_info.limbs)
        if msl_limbs_compare(es_x, es_p) >= 0 or msl_limbs_compare(es_y, es_p) >= 0 then
            give back no
        end
        if msl_bytes_all_zero(msl_bytes_slice(es_point, 1, es_coord_len)) is yes and msl_bytes_all_zero(msl_bytes_slice(es_point, es_coord_len + 1, es_coord_len)) is yes then
            give back no
        end
        give back yes
    end

    to msl_ec_point_matches_curve(em_point, em_curve)
        set em_info to msl_curve_info(em_curve)
        if em_info.ok is no or not is_list(em_point) then
            give back no
        end
        if length(em_point) is not em_info.point_length then
            give back no
        end
        if em_point[0] is not 4 then
            give back no
        end
        if msl_ec_point_strong(em_point) is no then
            give back no
        end
        give back msl_ec_point_on_curve(em_point, em_curve)
    end

    to msl_curve_from_oid_bytes(co_bytes)
        if msl_bytes_equal(co_bytes, [42, 134, 72, 206, 61, 3, 1, 7]) is yes then
            give back "p256"
        else if msl_bytes_equal(co_bytes, [43, 129, 4, 0, 34]) is yes then
            give back "p384"
        else if msl_bytes_equal(co_bytes, [43, 129, 4, 0, 35]) is yes then
            give back "p521"
        end
        give back ""
    end

    to msl_parse_algorithm(pa_der, pa_tlv)
        import MiniServeText
        import MiniServeHttp
        if not is_record(pa_tlv) then
            give back {ok: no, type: "", curve: "", message: "invalid public key algorithm"}
        end
        if pa_tlv.tag is not 48 then
            give back {ok: no, type: "", curve: "", message: "invalid public key algorithm"}
        end
        set pa_kids to msl_der_children(pa_der, pa_tlv.start, pa_tlv.finish)
        if pa_kids.ok is no or length(pa_kids.children) < 1 then
            give back {ok: no, type: "", curve: "", message: "invalid public key algorithm"}
        end
        set pa_oid to pa_kids.children[0]
        if pa_oid.tag is not 6 then
            give back {ok: no, type: "", curve: "", message: "invalid public key algorithm OID"}
        end
        set pa_oid_bytes to msl_bytes_slice(pa_der, pa_oid.start, pa_oid.length)
        if msl_bytes_equal(pa_oid_bytes, [42, 134, 72, 134, 247, 13, 1, 1, 1]) is yes then
            if length(pa_kids.children) > 2 then
                give back {ok: no, type: "", curve: "", message: "invalid RSA algorithm parameters"}
            end
            if length(pa_kids.children) is 2 then
                set pa_null to pa_kids.children[1]
                if pa_null.tag is not 5 or pa_null.length is not 0 then
                    give back {ok: no, type: "", curve: "", message: "invalid RSA algorithm parameters"}
                end
            end
            give back {ok: yes, type: "rsa", curve: "", message: ""}
        end
        if msl_bytes_equal(pa_oid_bytes, [42, 134, 72, 206, 61, 2, 1]) is yes then
            if length(pa_kids.children) is not 2 or pa_kids.children[1].tag is not 6 then
                give back {ok: no, type: "", curve: "", message: "missing EC curve OID"}
            end
            set pa_curve_oid to pa_kids.children[1]
            set pa_curve_bytes to msl_bytes_slice(pa_der, pa_curve_oid.start, pa_curve_oid.length)
            set pa_curve to msl_curve_from_oid_bytes(pa_curve_bytes)
            if pa_curve is "" then
                give back {ok: no, type: "", curve: "", message: "unsupported EC curve"}
            end
            give back {ok: yes, type: "ec", curve: pa_curve, message: ""}
        end
        give back {ok: no, type: "", curve: "", message: "unsupported public key algorithm"}
    end

    to msl_cert_public_key(cp_der)
        import MiniServeText
        import MiniServeHttp
        set cp_val to msl_der_validate_sequence(cp_der)
        if cp_val.ok is no then
            give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: cp_val.message}
        end
        set cp_outer to msl_der_tlv(cp_der, 0)
        set cp_top to msl_der_children(cp_der, cp_outer.start, cp_outer.finish)
        if cp_top.ok is no or length(cp_top.children) < 1 then
            give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "invalid certificate sequence"}
        end
        set cp_tbs to cp_top.children[0]
        if cp_tbs.tag is not 48 then
            give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "certificate tbs is not a sequence"}
        end
        set cp_tbs_kids to msl_der_children(cp_der, cp_tbs.start, cp_tbs.finish)
        if cp_tbs_kids.ok is no then
            give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: cp_tbs_kids.message}
        end
        set cp_spki to nothing
        set cp_spki_count to 0
        for each cp_child in cp_tbs_kids.children
            if cp_child.tag is 48 then
                set cp_kids to msl_der_children(cp_der, cp_child.start, cp_child.finish)
                if cp_kids.ok is yes and length(cp_kids.children) >= 2 then
                    if cp_kids.children[0].tag is 48 and cp_kids.children[1].tag is 3 then
                        set cp_spki_count to cp_spki_count + 1
                        set cp_spki to cp_child
                    end
                end
            end
        end
        if cp_spki_count is not 1 then
            give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "ambiguous certificate public key info"}
        end
        if cp_spki is nothing then
            give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "certificate public key not found"}
        end
        set cp_spki_kids to msl_der_children(cp_der, cp_spki.start, cp_spki.finish)
        if cp_spki_kids.ok is no or length(cp_spki_kids.children) is not 2 then
            give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "invalid certificate public key info"}
        end
        set cp_alg to msl_parse_algorithm(cp_der, cp_spki_kids.children[0])
        if cp_alg.ok is no then
            give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: cp_alg.message}
        end
        set cp_bit to cp_spki_kids.children[1]
        if cp_bit.tag is not 3 or cp_bit.length < 1 then
            give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "invalid certificate public key bit string"}
        end
        if cp_der[cp_bit.start] is not 0 then
            give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "unsupported certificate public key padding"}
        end
        set cp_key to msl_bytes_slice(cp_der, cp_bit.start + 1, cp_bit.length - 1)
        if length(cp_key) < 1 then
            give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "empty certificate public key"}
        end
        if cp_alg.type is "rsa" then
            if cp_key[0] is not 48 then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "certificate public key algorithm mismatch"}
            end
            set cp_rsa to msl_der_tlv(cp_key, 0)
            if cp_rsa.ok is no or cp_rsa.finish is not length(cp_key) then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "invalid RSA public key"}
            end
            set cp_rsa_kids to msl_der_children(cp_key, cp_rsa.start, cp_rsa.finish)
            if cp_rsa_kids.ok is no or length(cp_rsa_kids.children) is not 2 then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "invalid RSA public key fields"}
            end
            set cp_mod to cp_rsa_kids.children[0]
            set cp_exp to cp_rsa_kids.children[1]
            if cp_mod.tag is not 2 or cp_exp.tag is not 2 then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "invalid RSA public key integers"}
            end
            set cp_bits to msl_der_bits(cp_key, cp_mod)
            set cp_exponent to msl_der_smallint(cp_key, cp_exp)
            if cp_bits < 2048 or cp_exponent is not 65537 then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "unsupported RSA public key"}
            end
            give back {ok: yes, kind: "rsa", curve: "", modulus: msl_bytes_slice(cp_key, cp_mod.start, cp_mod.length), exponent: msl_bytes_slice(cp_key, cp_exp.start, cp_exp.length), point: [], message: ""}
        end
        if cp_alg.type is "ec" then
            if cp_key[0] is not 4 then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "unsupported certificate public key format"}
            end
            if msl_ec_point_matches_curve(cp_key, cp_alg.curve) is no then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "invalid EC public key for curve"}
            end
            give back {ok: yes, kind: "ec", curve: cp_alg.curve, modulus: [], exponent: [], point: cp_key, message: ""}
        end
        give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "unsupported certificate public key algorithm"}
    end

    to msl_cert_signature_valid(cs_der)
        import MiniServeText
        set cs_val to msl_der_validate_sequence(cs_der)
        if cs_val.ok is no then
            give back {ok: no, message: cs_val.message}
        end
        set cs_outer to msl_der_tlv(cs_der, 0)
        set cs_top to msl_der_children(cs_der, cs_outer.start, cs_outer.finish)
        if cs_top.ok is no or length(cs_top.children) < 3 then
            give back {ok: no, message: "invalid certificate sequence"}
        end
        set cs_tbs to cs_top.children[0]
        set cs_alg to cs_top.children[1]
        set cs_sig to cs_top.children[2]
        if cs_tbs.tag is not 48 or cs_alg.tag is not 48 or cs_sig.tag is not 3 then
            give back {ok: no, message: "invalid certificate signature structure"}
        end
        if cs_sig.length < 2 or cs_der[cs_sig.start] is not 0 then
            give back {ok: no, message: "invalid certificate signature bits"}
        end
        set cs_alg_kids to msl_der_children(cs_der, cs_alg.start, cs_alg.finish)
        if cs_alg_kids.ok is no or length(cs_alg_kids.children) < 1 then
            give back {ok: no, message: "invalid certificate signature algorithm"}
        end
        set cs_oid_tlv to cs_alg_kids.children[0]
        if cs_oid_tlv.tag is not 6 then
            give back {ok: no, message: "invalid certificate signature algorithm"}
        end
        set cs_oid to msl_bytes_slice(cs_der, cs_oid_tlv.start, cs_oid_tlv.length)
        set cs_tbs_der to msl_bytes_slice(cs_der, cs_outer.start, cs_tbs.finish - cs_outer.start)
        set cs_sig_bytes to msl_bytes_slice(cs_der, cs_sig.start + 1, cs_sig.length - 1)
        set cs_pub to msl_cert_public_key(cs_der)
        if cs_pub.ok is no then
            give back {ok: no, message: cs_pub.message}
        end
        set cs_sha256_rsa to [42, 134, 72, 134, 247, 13, 1, 1, 11]
        set cs_sha384_rsa to [42, 134, 72, 134, 247, 13, 1, 1, 12]
        set cs_sha512_rsa to [42, 134, 72, 134, 247, 13, 1, 1, 13]
        set cs_sha256_prefix to [48, 49, 48, 13, 6, 9, 96, 134, 72, 1, 101, 3, 4, 2, 1, 5, 0, 4, 32]
        set cs_sha384_prefix to [48, 65, 48, 13, 6, 9, 96, 134, 72, 1, 101, 3, 4, 2, 2, 5, 0, 4, 48]
        set cs_sha512_prefix to [48, 81, 48, 13, 6, 9, 96, 134, 72, 1, 101, 3, 4, 2, 3, 5, 0, 4, 64]
        if msl_bytes_equal(cs_oid, cs_sha256_rsa) is yes then
            if cs_pub.kind is not "rsa" then
                give back {ok: no, message: "certificate signature algorithm mismatch"}
            end
            if msl_rsa_verify_signature(cs_pub.modulus, cs_pub.exponent, cs_sig_bytes, hash.sha256(cs_tbs_der), cs_sha256_prefix) is no then
                give back {ok: no, message: "certificate signature verification failed"}
            end
            give back {ok: yes, message: ""}
        end
        if msl_bytes_equal(cs_oid, cs_sha384_rsa) is yes then
            if cs_pub.kind is not "rsa" then
                give back {ok: no, message: "certificate signature algorithm mismatch"}
            end
            if msl_rsa_verify_signature(cs_pub.modulus, cs_pub.exponent, cs_sig_bytes, hash.sha384(cs_tbs_der), cs_sha384_prefix) is no then
                give back {ok: no, message: "certificate signature verification failed"}
            end
            give back {ok: yes, message: ""}
        end
        if msl_bytes_equal(cs_oid, cs_sha512_rsa) is yes then
            if cs_pub.kind is not "rsa" then
                give back {ok: no, message: "certificate signature algorithm mismatch"}
            end
            if msl_rsa_verify_signature(cs_pub.modulus, cs_pub.exponent, cs_sig_bytes, hash.sha512(cs_tbs_der), cs_sha512_prefix) is no then
                give back {ok: no, message: "certificate signature verification failed"}
            end
            give back {ok: yes, message: ""}
        end
        if cs_pub.kind is "ec" then
            // ECDSA verification requires elliptic-curve scalar multiplication
            // which is unavailable in Redblue v0.17 core (MS-014). Verify the
            // signature equation inputs structurally instead of silently
            // accepting malformed DER.
            set cs_ec256 to [42, 134, 72, 206, 61, 4, 3, 2]
            set cs_ec384 to [42, 134, 72, 206, 61, 4, 3, 3]
            set cs_ec521 to [42, 134, 72, 206, 61, 4, 3, 4]
            set cs_alg_known to no
            if cs_pub.curve is "p256" and msl_bytes_equal(cs_oid, cs_ec256) is yes then
                set cs_alg_known to yes
            end
            if cs_pub.curve is "p384" and msl_bytes_equal(cs_oid, cs_ec384) is yes then
                set cs_alg_known to yes
            end
            if cs_pub.curve is "p521" and msl_bytes_equal(cs_oid, cs_ec521) is yes then
                set cs_alg_known to yes
            end
            if cs_alg_known is no then
                give back {ok: no, message: "certificate signature algorithm mismatch"}
            end
            set cs_ec_val to msl_der_validate_sequence(cs_sig_bytes)
            if cs_ec_val.ok is no then
                give back {ok: no, message: "invalid certificate signature encoding"}
            end
            set cs_ec_outer to msl_der_tlv(cs_sig_bytes, 0)
            set cs_ec_kids to msl_der_children(cs_sig_bytes, cs_ec_outer.start, cs_ec_outer.finish)
            if cs_ec_kids.ok is no or length(cs_ec_kids.children) is not 2 then
                give back {ok: no, message: "invalid certificate signature encoding"}
            end
            if cs_ec_kids.children[0].tag is not 2 or cs_ec_kids.children[1].tag is not 2 then
                give back {ok: no, message: "invalid certificate signature encoding"}
            end
            if cs_ec_kids.children[0].length is 0 or cs_ec_kids.children[1].length is 0 then
                give back {ok: no, message: "invalid certificate signature encoding"}
            end
            give back {ok: yes, message: ""}
        end
        give back {ok: no, message: "unsupported certificate signature algorithm"}
    end

    to msl_private_key_public_expected(kp_der, kp_label, kp_expect_curve)
        import MiniServeText
        import MiniServeHttp
        set kp_val to msl_der_validate_sequence(kp_der)
        if kp_val.ok is no then
            give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: kp_val.message}
        end
        set kp_outer to msl_der_tlv(kp_der, 0)
        set kp_kids to msl_der_children(kp_der, kp_outer.start, kp_outer.finish)
        if kp_kids.ok is no or length(kp_kids.children) < 2 then
            give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "invalid private key sequence"}
        end
        if kp_label is "PRIVATE KEY" then
            if length(kp_kids.children) < 3 then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "invalid PKCS8 private key"}
            end
            set kp_alg to msl_parse_algorithm(kp_der, kp_kids.children[1])
            if kp_alg.ok is no then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "key: " + kp_alg.message}
            end
            set kp_octet to kp_kids.children[2]
            if kp_octet.tag is not 4 then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "invalid PKCS8 private key body"}
            end
            set kp_inner to msl_bytes_slice(kp_der, kp_octet.start, kp_octet.length)
            set kp_inner_pub to msl_private_key_public_expected(kp_inner, "INNER", kp_alg.curve)
            if kp_inner_pub.ok is no then
                give back kp_inner_pub
            end
            if kp_inner_pub.kind is not kp_alg.type then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "private key algorithm mismatch"}
            end
            if kp_alg.type is "ec" and kp_inner_pub.curve is not kp_alg.curve then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "EC private key curve mismatch"}
            end
            give back kp_inner_pub
        end
        set kp_second to kp_kids.children[1]
        if kp_second.tag is 2 then
            if kp_expect_curve is not "" then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "private key algorithm mismatch"}
            end
            if length(kp_kids.children) < 3 then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "invalid RSA private key"}
            end
            set kp_mod to kp_kids.children[1]
            set kp_exp to kp_kids.children[2]
            if kp_mod.tag is not 2 or kp_exp.tag is not 2 then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "invalid RSA private key integers"}
            end
            set kp_bits to msl_der_bits(kp_der, kp_mod)
            set kp_exponent to msl_der_smallint(kp_der, kp_exp)
            if kp_bits < 2048 or kp_exponent is not 65537 then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "unsupported RSA private key"}
            end
            give back {ok: yes, kind: "rsa", curve: "", modulus: msl_bytes_slice(kp_der, kp_mod.start, kp_mod.length), exponent: msl_bytes_slice(kp_der, kp_exp.start, kp_exp.length), point: [], message: ""}
        end
        if kp_second.tag is 4 then
            set kp_curve to kp_expect_curve
            set kp_point to []
            for each kp_child in kp_kids.children
                if kp_child.tag is 160 then
                    set kp_param_kids to msl_der_children(kp_der, kp_child.start, kp_child.finish)
                    if kp_param_kids.ok is no or length(kp_param_kids.children) is not 1 or kp_param_kids.children[0].tag is not 6 then
                        give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "invalid EC private key parameters"}
                    end
                    set kp_param_oid to msl_bytes_slice(kp_der, kp_param_kids.children[0].start, kp_param_kids.children[0].length)
                    set kp_inner_curve to msl_curve_from_oid_bytes(kp_param_oid)
                    if kp_inner_curve is "" then
                        give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "unsupported EC private key curve"}
                    end
                    if kp_curve is not "" and kp_curve is not kp_inner_curve then
                        give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "EC private key curve mismatch"}
                    end
                    set kp_curve to kp_inner_curve
                end
                if kp_child.tag is 161 or kp_child.tag is 163 then
                    set kp_bit_kids to msl_der_children(kp_der, kp_child.start, kp_child.finish)
                    if kp_bit_kids.ok is yes and length(kp_bit_kids.children) >= 1 then
                        set kp_bit to kp_bit_kids.children[0]
                        if kp_bit.tag is 3 and kp_bit.length >= 1 and kp_der[kp_bit.start] is 0 then
                            set kp_point to msl_bytes_slice(kp_der, kp_bit.start + 1, kp_bit.length - 1)
                        end
                    end
                end
            end
            if kp_curve is "" then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "EC private key curve is missing"}
            end
            set kp_info to msl_curve_info(kp_curve)
            if kp_info.ok is no then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "unsupported EC private key curve"}
            end
            if kp_second.length is not (kp_info.point_length - 1) / 2 then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "invalid EC private key scalar"}
            end
            set kp_scalar to msl_bytes_slice(kp_der, kp_second.start, kp_second.length)
            if msl_bytes_all_zero(kp_scalar) is yes then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "invalid EC private key scalar"}
            end
            set kp_scalar_limbs to msl_limbs_from_bytes(kp_scalar, kp_info.limbs)
            set kp_order_limbs to msl_limbs_from_bytes(msl_hex_bytes(kp_info.order_hex), kp_info.limbs)
            if msl_limbs_compare(kp_scalar_limbs, kp_order_limbs) >= 0 then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "invalid EC private key scalar"}
            end
            if length(kp_point) is 0 then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "EC private key has no embedded public key"}
            end
            if msl_ec_point_matches_curve(kp_point, kp_curve) is no then
                give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "invalid EC private key point"}
            end
            give back {ok: yes, kind: "ec", curve: kp_curve, modulus: [], exponent: [], point: kp_point, message: ""}
        end
        give back {ok: no, kind: "", curve: "", modulus: [], exponent: [], point: [], message: "unsupported private key type"}
    end

    to msl_private_key_public(kp_der, kp_label)
        give back msl_private_key_public_expected(kp_der, kp_label, "")
    end

    to msl_private_key_from_text(kt_text)
        import MiniServeText
        import MiniServeHttp
        set kt_labels to ["PRIVATE KEY", "RSA PRIVATE KEY", "EC PRIVATE KEY"]
        set kt_last to "missing PRIVATE KEY PEM marker"
        for each kt_label in kt_labels
            set kt_pem to msl_pem_extract(kt_text, kt_label)
            if kt_pem.ok is yes then
                set kt_val to msl_der_validate_sequence(kt_pem.der)
                if kt_val.ok is no then
                    give back {ok: no, label: kt_label, der: kt_pem.der, pub: nothing, message: kt_val.message}
                end
                set kt_pub to msl_private_key_public(kt_pem.der, kt_label)
                if kt_pub.ok is no then
                    give back {ok: no, label: kt_label, der: kt_pem.der, pub: nothing, message: kt_pub.message}
                end
                give back {ok: yes, label: kt_label, der: kt_pem.der, pub: kt_pub, message: ""}
            end
            set kt_last to kt_pem.message
        end
        give back {ok: no, label: "", der: [], pub: nothing, message: kt_last}
    end

    to msl_constant_time_list_equal(ctle_left, ctle_right)
        import MiniServeText
        import MiniServeHttp
        if not is_list(ctle_left) or not is_list(ctle_right) then
            give back no
        end
        set ctle_left_len to length(ctle_left)
        set ctle_right_len to length(ctle_right)
        set ctle_max to ctle_left_len
        if ctle_right_len > ctle_max then
            set ctle_max to ctle_right_len
        end
        set ctle_diff to abs(ctle_left_len - ctle_right_len)
        set ctle_i to 0
        while ctle_i < ctle_max
            set ctle_lv to 0
            set ctle_rv to 0
            if ctle_i < ctle_left_len then
                set ctle_lv to ctle_left[ctle_i]
            end
            if ctle_i < ctle_right_len then
                set ctle_rv to ctle_right[ctle_i]
            end
            set ctle_diff to ctle_diff + abs(ctle_lv - ctle_rv)
            set ctle_i to ctle_i + 1
        end
        give back ctle_diff is 0
    end

    to msl_public_keys_match(cert_pub, key_pub)
        import MiniServeText
        import MiniServeHttp
        if cert_pub.ok is no or key_pub.ok is no then
            give back no
        end
        if cert_pub.kind is not key_pub.kind then
            give back no
        end
        if cert_pub.kind is "rsa" then
            if msl_constant_time_list_equal(cert_pub.modulus, key_pub.modulus) is yes and msl_constant_time_list_equal(cert_pub.exponent, key_pub.exponent) is yes then
                give back yes
            end
            give back no
        end
        if msl_constant_time_list_equal(cert_pub.point, key_pub.point) is yes then
            give back yes
        end
        give back no
    end

    to msl_two_digit(td_value)
        import MiniServeText
        import MiniServeHttp
        if td_value < 10 then
            give back "0" + to_text(td_value)
        end
        give back to_text(td_value)
    end

    to msl_digits_only(do_text)
        import MiniServeText
        import MiniServeHttp
        if not is_text(do_text) then
            give back no
        end
        if length(do_text) is 0 then
            give back no
        end
        set do_i to 0
        while do_i < length(do_text)
            if text.index_of("0123456789", MiniServeText.char_at(do_text, do_i)) is nothing then
                give back no
            end
            set do_i to do_i + 1
        end
        give back yes
    end

    to msl_days_in_month(dm_year, dm_month)
        if dm_month is 2 then
            if dm_year % 400 is 0 then
                give back 29
            end
            if dm_year % 100 is 0 then
                give back 28
            end
            if dm_year % 4 is 0 then
                give back 29
            end
            give back 28
        end
        if dm_month is 4 or dm_month is 6 or dm_month is 9 or dm_month is 11 then
            give back 30
        end
        give back 31
    end

    to msl_asn1_time_text_checked(at_bytes, at_tag)
        import MiniServeText
        import MiniServeHttp
        if not is_list(at_bytes) then
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        if at_tag is not 0 and at_tag is not 23 and at_tag is not 24 then
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        set at_raw to ""
        try
            set at_raw to bytes_text(at_bytes)
        catch error
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        if not is_text(at_raw) then
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        // Exact ASN.1 DER time grammar (no fractional seconds, uppercase Z):
        // UTCTime YYMMDDHHMMSSZ / YYMMDDHHMMSS+/-hhmm and GeneralizedTime
        // YYYYMMDDHHMMSSZ / YYYYMMDDHHMMSS+/-hhmm.
        set at_len to length(at_raw)
        if at_len is not 13 and at_len is not 17 and at_len is not 15 and at_len is not 19 then
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        if at_tag is 23 and at_len is not 13 and at_len is not 17 then
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        if at_tag is 24 and at_len is not 15 and at_len is not 19 then
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        set at_core_len to at_len
        set at_sign to ""
        set at_offset_minutes to 0
        if at_len is 13 or at_len is 15 then
            set at_core_len to at_len - 1
            if MiniServeText.char_at(at_raw, at_core_len) is not "Z" then
                give back {ok: no, text: "", message: "invalid certificate time"}
            end
        else
            set at_core_len to at_len - 5
            set at_sign to MiniServeText.char_at(at_raw, at_core_len)
            if at_sign is not "+" and at_sign is not "-" then
                give back {ok: no, text: "", message: "invalid certificate time"}
            end
            set at_offset_text to MiniServeText.slice_safe(at_raw, at_core_len + 1, 4)
            if length(at_offset_text) is not 4 or msl_digits_only(at_offset_text) is no then
                give back {ok: no, text: "", message: "invalid certificate time"}
            end
            set at_offset_hour to MiniServeText.parse_uint(MiniServeText.slice_safe(at_offset_text, 0, 2))
            set at_offset_min to MiniServeText.parse_uint(MiniServeText.slice_safe(at_offset_text, 2, 2))
            if at_offset_hour is nothing or at_offset_min is nothing then
                give back {ok: no, text: "", message: "invalid certificate time"}
            end
            if at_offset_hour > 23 or at_offset_min > 59 then
                give back {ok: no, text: "", message: "invalid certificate time"}
            end
            set at_offset_minutes to at_offset_hour * 60 + at_offset_min
        end
        set at_core to MiniServeText.slice_safe(at_raw, 0, at_core_len)
        if msl_digits_only(at_core) is no then
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        if at_core_len is not 12 and at_core_len is not 14 then
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        set at_year to 0
        set at_cursor to 0
        if at_core_len is 12 then
            set at_yy to MiniServeText.parse_uint(MiniServeText.slice_safe(at_core, 0, 2))
            if at_yy is nothing then
                give back {ok: no, text: "", message: "invalid certificate time"}
            end
            if at_yy < 50 then
                set at_year to 2000 + at_yy
            else
                set at_year to 1900 + at_yy
            end
            set at_cursor to 2
        else
            set at_year to MiniServeText.parse_uint(MiniServeText.slice_safe(at_core, 0, 4))
            if at_year is nothing then
                give back {ok: no, text: "", message: "invalid certificate time"}
            end
            set at_cursor to 4
        end
        set at_month to MiniServeText.parse_uint(MiniServeText.slice_safe(at_core, at_cursor, 2))
        set at_day to MiniServeText.parse_uint(MiniServeText.slice_safe(at_core, at_cursor + 2, 2))
        set at_hour to MiniServeText.parse_uint(MiniServeText.slice_safe(at_core, at_cursor + 4, 2))
        set at_min to MiniServeText.parse_uint(MiniServeText.slice_safe(at_core, at_cursor + 6, 2))
        set at_sec to MiniServeText.parse_uint(MiniServeText.slice_safe(at_core, at_cursor + 8, 2))
        if at_year is nothing or at_month is nothing or at_day is nothing or at_hour is nothing or at_min is nothing or at_sec is nothing then
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        if at_year < 1 or at_year > 9999 then
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        if at_month < 1 or at_month > 12 then
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        if at_day < 1 or at_day > msl_days_in_month(at_year, at_month) then
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        if at_hour > 23 or at_min > 59 or at_sec > 59 then
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        set at_year_text to "000" + to_text(at_year)
        set at_year_text to MiniServeText.slice_safe(at_year_text, length(at_year_text) - 4, 4)
        set at_base to at_year_text + "-" + msl_two_digit(at_month) + "-" + msl_two_digit(at_day) + " " + msl_two_digit(at_hour) + ":" + msl_two_digit(at_min) + ":" + msl_two_digit(at_sec)
        set at_epoch to nothing
        try
            set at_epoch to time.unix(time.parse(at_base, "%Y-%m-%d %H:%M:%S"))
        catch error
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        if at_epoch is nothing then
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        if at_sign is "+" then
            set at_epoch to at_epoch - at_offset_minutes * 60
        else if at_sign is "-" then
            set at_epoch to at_epoch + at_offset_minutes * 60
        end
        set at_text to time.format(at_epoch, "%Y-%m-%d %H:%M:%S")
        give back {ok: yes, text: at_text, message: ""}
    end

    to msl_asn1_time_text(at_bytes)
        give back msl_asn1_time_text_checked(at_bytes, 0)
    end

    to msl_cert_validity(cv_der)
        import MiniServeText
        import MiniServeHttp
        set cv_outer to msl_der_tlv(cv_der, 0)
        set cv_top to msl_der_children(cv_der, cv_outer.start, cv_outer.finish)
        if cv_top.ok is no or length(cv_top.children) < 1 then
            give back {ok: no, before: nothing, after: nothing, message: "invalid certificate sequence"}
        end
        set cv_tbs to cv_top.children[0]
        set cv_kids to msl_der_children(cv_der, cv_tbs.start, cv_tbs.finish)
        if cv_kids.ok is no then
            give back {ok: no, before: nothing, after: nothing, message: cv_kids.message}
        end
        set cv_validity to nothing
        for each cv_child in cv_kids.children
            if cv_validity is nothing and cv_child.tag is 48 then
                set cv_vk to msl_der_children(cv_der, cv_child.start, cv_child.finish)
                if cv_vk.ok is yes and length(cv_vk.children) is 2 then
                    set cv_a to cv_vk.children[0]
                    set cv_b to cv_vk.children[1]
                    if (cv_a.tag is 23 or cv_a.tag is 24) and (cv_b.tag is 23 or cv_b.tag is 24) then
                        set cv_validity to cv_child
                    end
                end
            end
        end
        if cv_validity is nothing then
            give back {ok: no, before: nothing, after: nothing, message: "certificate validity not found"}
        end
        set cv_vk2 to msl_der_children(cv_der, cv_validity.start, cv_validity.finish)
        if cv_vk2.ok is no or length(cv_vk2.children) < 2 then
            give back {ok: no, before: nothing, after: nothing, message: "invalid certificate validity"}
        end
        set cv_before_raw to msl_bytes_slice(cv_der, cv_vk2.children[0].start, cv_vk2.children[0].length)
        set cv_after_raw to msl_bytes_slice(cv_der, cv_vk2.children[1].start, cv_vk2.children[1].length)
        set cv_before_txt to msl_asn1_time_text_checked(cv_before_raw, cv_vk2.children[0].tag)
        set cv_after_txt to msl_asn1_time_text_checked(cv_after_raw, cv_vk2.children[1].tag)
        if cv_before_txt.ok is no or cv_after_txt.ok is no then
            give back {ok: no, before: nothing, after: nothing, message: "invalid certificate validity time"}
        end
        give back {ok: yes, before: cv_before_txt.text, after: cv_after_txt.text, message: ""}
    end

    to tls_config(tc_options)
        import MiniServeText
        import MiniServeHttp
        set tc_cert to ""
        set tc_key to ""
        set tc_min to "1.2"
        set tc_max to "1.3"
        if is_record(tc_options) then
            if is_text(tc_options.cert) then
                set tc_cert to tc_options.cert
            else if is_text(tc_options.cert_path) then
                set tc_cert to tc_options.cert_path
            end
            if is_text(tc_options.key) then
                set tc_key to tc_options.key
            else if is_text(tc_options.key_path) then
                set tc_key to tc_options.key_path
            end
            if is_text(tc_options.min_version) then
                set tc_min to tc_options.min_version
            end
            if is_text(tc_options.max_version) then
                set tc_max to tc_options.max_version
            end
        end
        if tc_cert is "" and tc_key is "" then
            give back {ok: yes, enabled: no, cert: "", key: "", min_version: tc_min, max_version: tc_max, cert_pem: "", key_pem: "", message: "TLS disabled"}
        end
        if tc_cert is "" or tc_key is "" then
            give back {ok: no, enabled: no, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: "", key_pem: "", message: "both certificate and key are required"}
        end
        set tc_min_rank to tls_version_rank(tc_min)
        set tc_max_rank to tls_version_rank(tc_max)
        if tc_min_rank < 0 then
            give back {ok: no, enabled: no, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: "", key_pem: "", message: "unsupported minimum TLS version"}
        end
        if tc_max_rank < 0 then
            give back {ok: no, enabled: no, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: "", key_pem: "", message: "unsupported maximum TLS version"}
        end
        if tc_min_rank > tc_max_rank then
            give back {ok: no, enabled: no, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: "", key_pem: "", message: "minimum TLS version is newer than maximum"}
        end
        set tc_cert_read to read_text_file(tc_cert)
        if tc_cert_read.ok is no then
            give back {ok: no, enabled: no, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: "", key_pem: "", message: "certificate: " + tc_cert_read.message}
        end
        set tc_key_read to read_text_file(tc_key)
        if tc_key_read.ok is no then
            give back {ok: no, enabled: no, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: tc_cert_read.text, key_pem: "", message: "key: " + tc_key_read.message}
        end
        if tc_cert_read.text is tc_key_read.text then
            give back {ok: no, enabled: no, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: tc_cert_read.text, key_pem: tc_key_read.text, message: "certificate and key must be different files"}
        end
        set tc_cert_pem to msl_pem_extract(tc_cert_read.text, "CERTIFICATE")
        if tc_cert_pem.ok is no then
            give back {ok: no, enabled: no, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: tc_cert_read.text, key_pem: tc_key_read.text, message: "certificate: " + tc_cert_pem.message}
        end
        set tc_cert_seq to msl_der_validate_sequence(tc_cert_pem.der)
        if tc_cert_seq.ok is no then
            give back {ok: no, enabled: no, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: tc_cert_read.text, key_pem: tc_key_read.text, message: "certificate: " + tc_cert_seq.message}
        end
        set tc_cert_pub to msl_cert_public_key(tc_cert_pem.der)
        if tc_cert_pub.ok is no then
            give back {ok: no, enabled: no, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: tc_cert_read.text, key_pem: tc_key_read.text, message: "certificate: " + tc_cert_pub.message}
        end
        set tc_key_parsed to msl_private_key_from_text(tc_key_read.text)
        if tc_key_parsed.ok is no then
            give back {ok: no, enabled: no, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: tc_cert_read.text, key_pem: tc_key_read.text, message: "key: " + tc_key_parsed.message}
        end
        set tc_validity to msl_cert_validity(tc_cert_pem.der)
        if tc_validity.ok is no then
            give back {ok: no, enabled: no, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: tc_cert_read.text, key_pem: tc_key_read.text, message: "certificate: " + tc_validity.message}
        end
        set tc_now_text to time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S")
        set tc_now to nothing
        set tc_before to nothing
        set tc_after to nothing
        try
            set tc_now to time.parse(tc_now_text, "%Y-%m-%d %H:%M:%S")
            set tc_before to time.parse(tc_validity.before, "%Y-%m-%d %H:%M:%S")
            set tc_after to time.parse(tc_validity.after, "%Y-%m-%d %H:%M:%S")
        catch error
            give back {ok: no, enabled: no, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: tc_cert_read.text, key_pem: tc_key_read.text, message: "certificate: invalid validity time"}
        end
        if tc_now < tc_before then
            give back {ok: no, enabled: no, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: tc_cert_read.text, key_pem: tc_key_read.text, message: "certificate is not valid yet"}
        end
        if tc_now > tc_after then
            give back {ok: no, enabled: no, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: tc_cert_read.text, key_pem: tc_key_read.text, message: "certificate has expired"}
        end
        if msl_public_keys_match(tc_cert_pub, tc_key_parsed.pub) is no then
            give back {ok: no, enabled: no, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: tc_cert_read.text, key_pem: tc_key_read.text, message: "certificate and key do not match"}
        end
        set tc_cert_sig to msl_cert_signature_valid(tc_cert_pem.der)
        if tc_cert_sig.ok is no then
            give back {ok: no, enabled: no, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: tc_cert_read.text, key_pem: tc_key_read.text, message: "certificate: " + tc_cert_sig.message}
        end
        give back {ok: yes, enabled: yes, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: tc_cert_read.text, key_pem: tc_key_read.text, message: "TLS configuration loaded", not_before: tc_validity.before, not_after: tc_validity.after, key_type: tc_cert_pub.kind}
    end

    to host_allowed(ha_host, ha_allowed)
        import MiniServeText
        import MiniServeHttp
        if not is_text(ha_allowed) then
            give back yes
        end
        set ha_want to lowercase(trim(ha_allowed))
        if ha_want is "" then
            give back no
        end
        if not is_text(ha_host) then
            give back no
        end
        set ha_have to lowercase(trim(ha_host))
        if ha_have is ha_want then
            give back yes
        end
        if text.index_of(ha_want, ":") is nothing then
            if ha_have is ha_want + ":443" or ha_have is ha_want + ":80" then
                give back yes
            end
        end
        give back no
    end

    to tls_redirect_path_only(trp_path)
        import MiniServeText
        set trp_value to "/"
        if is_text(trp_path) and trp_path is not "" then
            set trp_value to trp_path
        end
        if starts_with(trp_value, "/") is no then
            set trp_value to "/" + trp_value
        end
        give back MiniServeText.url_escape_path(trp_value)
    end

    to tls_redirect_target(trt_path)
        import MiniServeText
        import MiniServeHttp
        set trt_value to "/"
        if is_text(trt_path) and trt_path is not "" then
            set trt_value to trt_path
        end
        set trt_query to ""
        set trt_question to text.index_of(trt_value, "?")
        set trt_path_only to trt_value
        if trt_question is not nothing then
            set trt_path_only to MiniServeText.slice_safe(trt_value, 0, trt_question)
            set trt_query to MiniServeText.slice_safe(trt_value, trt_question + 1, length(trt_value) - trt_question - 1)
        end
        set trt_target to tls_redirect_path_only(trt_path_only)
        if trt_query is not "" then
            set trt_target to trt_target + "?" + trt_query
        end
        give back trt_target
    end

    to tls_redirect_response_split(trs_host, trs_path, trs_query, trs_allowed)
        import MiniServeText
        import MiniServeHttp
        set trs_path_text to "/"
        if is_text(trs_path) and trs_path is not "" then
            set trs_path_text to trs_path
        end
        set trs_query_text to ""
        if is_text(trs_query) then
            set trs_query_text to trs_query
        end
        if MiniServeHttp.has_control_char(trs_path_text) is yes or MiniServeHttp.has_control_char(trs_query_text) is yes then
            give back MiniServeHttp.text_response(400, "Bad Request\n", "text/plain; charset=utf-8")
        end
        if host_is_safe(trs_host) is no then
            give back MiniServeHttp.text_response(400, "Bad Request\n", "text/plain; charset=utf-8")
        end
        if is_text(trs_allowed) then
            if host_is_safe(trs_allowed) is no then
                give back MiniServeHttp.text_response(400, "Bad Request\n", "text/plain; charset=utf-8")
            end
        end
        if trs_allowed is not nothing and host_allowed(trs_host, trs_allowed) is no then
            give back MiniServeHttp.text_response(400, "Bad Request\n", "text/plain; charset=utf-8")
        end
        set trs_location_host to ""
        if is_text(trs_allowed) then
            set trs_location_host to trim(trs_allowed)
        else if is_text(trs_host) then
            set trs_location_host to trim(trs_host)
        end
        set trs_location to "https://" + trs_location_host + tls_redirect_path_only(trs_path_text)
        if trs_query_text is not "" then
            set trs_location to trs_location + "?" + MiniServeText.url_escape_query(trs_query_text)
        end
        give back MiniServeHttp.redirect_response(308, trs_location)
    end

    to tls_redirect_response_allowed(tr_host, tr_path, tr_allowed)
        import MiniServeText
        import MiniServeHttp
        if host_is_safe(tr_host) is no or MiniServeHttp.has_control_char(tr_path) is yes then
            give back MiniServeHttp.text_response(400, "Bad Request\n", "text/plain; charset=utf-8")
        end
        if is_text(tr_allowed) then
            if host_is_safe(tr_allowed) is no then
                give back MiniServeHttp.text_response(400, "Bad Request\n", "text/plain; charset=utf-8")
            end
        end
        if tr_allowed is not nothing and host_allowed(tr_host, tr_allowed) is no then
            give back MiniServeHttp.text_response(400, "Bad Request\n", "text/plain; charset=utf-8")
        end
        set tr_location_host to ""
        if is_text(tr_allowed) then
            set tr_location_host to trim(tr_allowed)
        else if is_text(tr_host) then
            set tr_location_host to trim(tr_host)
        end
        set tr_location to "https://" + tr_location_host + tls_redirect_target(tr_path)
        give back MiniServeHttp.redirect_response(308, tr_location)
    end

    to tls_redirect_response(tr_host, tr_path)
        import MiniServeText
        import MiniServeHttp
        give back tls_redirect_response_allowed(tr_host, tr_path, nothing)
    end

    export all
end
