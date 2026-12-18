import MiniServeText
import MiniServeHttp
module MiniServeTls
    constant MSL_TLS_VERSION_10 to 769
    constant MSL_TLS_VERSION_11 to 770
    constant MSL_TLS_VERSION_12 to 771
    constant MSL_TLS_VERSION_13 to 772
    constant MSL_TLS_CONTENT_HANDSHAKE to 22
    constant MSL_TLS_HANDSHAKE_CLIENT_HELLO to 1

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
        set pc_seen_extensions to []
        while pc_pos + 4 <= pc_extensions_end
            set pc_ext_type to read_u16(pc_bytes, pc_pos)
            set pc_ext_length to read_u16(pc_bytes, pc_pos + 2)
            if pc_ext_type is nothing or pc_ext_length is nothing then
                set pc_strict to no
                break
            end
            set pc_ext_seen to no
            for each pc_seen_type in pc_seen_extensions
                if pc_seen_type is pc_ext_type then
                    set pc_ext_seen to yes
                end
            end
            if pc_ext_seen is yes then
                set pc_strict to no
                if pc_strict_reason is "" then
                    set pc_strict_reason to "duplicate TLS extension"
                end
            else
                set pc_seen_extensions to push(pc_seen_extensions, pc_ext_type)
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
                                if pc_sni is not "" then
                                    set pc_strict to no
                                    if pc_strict_reason is "" then
                                        set pc_strict_reason to "duplicate TLS SNI"
                                    end
                                end
                                set pc_sni to read_bytes_text(pc_bytes, pc_name_start, pc_name_length)
                            end
                            set pc_sni_pos to pc_name_start + pc_name_length
                        end
                        if pc_sni_pos is not pc_sni_end then
                            set pc_strict to no
                            if pc_strict_reason is "" then
                                set pc_strict_reason to "malformed TLS extension length"
                            end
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
        if files.exists(rt_path) is no then
            give back {ok: no, text: "", message: "file not found: " + rt_path}
        end
        set rt_text to ""
        try
            set rt_text to files.read(rt_path)
        catch error of Error rt_problem
            give back {ok: no, text: "", message: rt_problem.message}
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
            set dt_i to 0
            while dt_i < dt_count
                set dt_len to dt_len * 256 + dt_bytes[dt_cursor]
                set dt_cursor to dt_cursor + 1
                set dt_i to dt_i + 1
            end
        end
        set dt_start to dt_cursor
        set dt_finish to dt_cursor + dt_len
        if dt_finish > length(dt_bytes) then
            give back {ok: no, tag: dt_tag, length: dt_len, start: dt_start, finish: dt_finish, message: "truncated DER value"}
        end
        give back {ok: yes, tag: dt_tag, length: dt_len, start: dt_start, finish: dt_finish, message: ""}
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

    to msl_ec_point_strong(es_point)
        if not is_list(es_point) then
            give back no
        end
        set es_length to length(es_point)
        // Uncompressed points are 1 + 2*coordinate_bytes bytes; P-256 is the
        // smallest accepted curve. Odd length also rejects compressed points.
        if es_length < 65 or es_length - 2 * floor(es_length / 2) is not 1 then
            give back no
        end
        give back yes
    end

    to msl_cert_public_key(cp_der)
        import MiniServeText
        import MiniServeHttp
        set cp_val to msl_der_validate_sequence(cp_der)
        if cp_val.ok is no then
            give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: cp_val.message}
        end
        set cp_outer to msl_der_tlv(cp_der, 0)
        set cp_top to msl_der_children(cp_der, cp_outer.start, cp_outer.finish)
        if cp_top.ok is no or length(cp_top.children) < 1 then
            give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "invalid certificate sequence"}
        end
        set cp_tbs to cp_top.children[0]
        if cp_tbs.tag is not 48 then
            give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "certificate tbs is not a sequence"}
        end
        set cp_tbs_kids to msl_der_children(cp_der, cp_tbs.start, cp_tbs.finish)
        if cp_tbs_kids.ok is no then
            give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: cp_tbs_kids.message}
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
            give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "ambiguous certificate public key info"}
        end
        if cp_spki is nothing then
            give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "certificate public key not found"}
        end
        set cp_spki_kids to msl_der_children(cp_der, cp_spki.start, cp_spki.finish)
        if cp_spki_kids.ok is no or length(cp_spki_kids.children) < 2 then
            give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "invalid certificate public key info"}
        end
        set cp_bit to cp_spki_kids.children[1]
        if cp_bit.tag is not 3 or cp_bit.length < 1 then
            give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "invalid certificate public key bit string"}
        end
        if cp_der[cp_bit.start] is not 0 then
            give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "unsupported certificate public key padding"}
        end
        set cp_key to msl_bytes_slice(cp_der, cp_bit.start + 1, cp_bit.length - 1)
        if length(cp_key) < 1 then
            give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "empty certificate public key"}
        end
        if cp_key[0] is 48 then
            set cp_rsa to msl_der_tlv(cp_key, 0)
            if cp_rsa.ok is no or cp_rsa.finish is not length(cp_key) then
                give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "invalid RSA public key"}
            end
            set cp_rsa_kids to msl_der_children(cp_key, cp_rsa.start, cp_rsa.finish)
            if cp_rsa_kids.ok is no or length(cp_rsa_kids.children) is not 2 then
                give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "invalid RSA public key fields"}
            end
            set cp_mod to cp_rsa_kids.children[0]
            set cp_exp to cp_rsa_kids.children[1]
            if cp_mod.tag is not 2 or cp_exp.tag is not 2 then
                give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "invalid RSA public key integers"}
            end
            set cp_bits to msl_der_bits(cp_key, cp_mod)
            set cp_exponent to msl_der_smallint(cp_key, cp_exp)
            if cp_bits < 2048 or cp_exponent is not 65537 then
                give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "unsupported RSA public key"}
            end
            give back {ok: yes, kind: "rsa", modulus: msl_bytes_slice(cp_key, cp_mod.start, cp_mod.length), exponent: msl_bytes_slice(cp_key, cp_exp.start, cp_exp.length), point: [], message: ""}
        end
        if cp_key[0] is not 4 then
            give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "unsupported certificate public key format"}
        end
        if msl_ec_point_strong(cp_key) is no then
            give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "unsupported EC public key strength"}
        end
        give back {ok: yes, kind: "ec", modulus: [], exponent: [], point: cp_key, message: ""}
    end

    to msl_private_key_public(kp_der, kp_label)
        import MiniServeText
        import MiniServeHttp
        set kp_val to msl_der_validate_sequence(kp_der)
        if kp_val.ok is no then
            give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: kp_val.message}
        end
        set kp_outer to msl_der_tlv(kp_der, 0)
        set kp_kids to msl_der_children(kp_der, kp_outer.start, kp_outer.finish)
        if kp_kids.ok is no or length(kp_kids.children) < 2 then
            give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "invalid private key sequence"}
        end
        if kp_label is "PRIVATE KEY" then
            if length(kp_kids.children) < 3 then
                give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "invalid PKCS8 private key"}
            end
            set kp_octet to kp_kids.children[2]
            if kp_octet.tag is not 4 then
                give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "invalid PKCS8 private key body"}
            end
            set kp_inner to msl_bytes_slice(kp_der, kp_octet.start, kp_octet.length)
            give back msl_private_key_public(kp_inner, "INNER")
        end
        set kp_second to kp_kids.children[1]
        if kp_second.tag is 2 then
            if length(kp_kids.children) < 3 then
                give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "invalid RSA private key"}
            end
            set kp_mod to kp_kids.children[1]
            set kp_exp to kp_kids.children[2]
            if kp_mod.tag is not 2 or kp_exp.tag is not 2 then
                give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "invalid RSA private key integers"}
            end
            give back {ok: yes, kind: "rsa", modulus: msl_bytes_slice(kp_der, kp_mod.start, kp_mod.length), exponent: msl_bytes_slice(kp_der, kp_exp.start, kp_exp.length), point: [], message: ""}
        end
        if kp_second.tag is 4 then
            set kp_point to []
            for each kp_child in kp_kids.children
                if kp_child.tag is 163 then
                    set kp_bit_kids to msl_der_children(kp_der, kp_child.start, kp_child.finish)
                    if kp_bit_kids.ok is yes and length(kp_bit_kids.children) >= 1 then
                        set kp_bit to kp_bit_kids.children[0]
                        if kp_bit.tag is 3 and kp_bit.length >= 1 then
                            set kp_point to msl_bytes_slice(kp_der, kp_bit.start + 1, kp_bit.length - 1)
                        end
                    end
                end
            end
            if length(kp_point) is 0 then
                give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "EC private key has no embedded public key"}
            end
            give back {ok: yes, kind: "ec", modulus: [], exponent: [], point: kp_point, message: ""}
        end
        give back {ok: no, kind: "", modulus: [], exponent: [], point: [], message: "unsupported private key type"}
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

    to msl_asn1_time_text(at_bytes)
        import MiniServeText
        import MiniServeHttp
        set at_raw to ""
        try
            set at_raw to bytes_text(at_bytes)
        catch error
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        if not is_text(at_raw) then
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        set at_cut to length(at_raw)
        set at_sign to ""
        set at_plus to text.index_of(at_raw, "+")
        set at_minus to text.index_of(at_raw, "-")
        if at_plus is not nothing then
            if at_plus < at_cut then
                set at_cut to at_plus
                set at_sign to "+"
            end
        end
        if at_minus is not nothing then
            if at_minus < at_cut then
                set at_cut to at_minus
                set at_sign to "-"
            end
        end
        set at_core to MiniServeText.slice_safe(at_raw, 0, at_cut)
        set at_clean to ""
        set at_i to 0
        while at_i < length(at_core)
            set at_ch to MiniServeText.char_at(at_core, at_i)
            if at_ch is not "Z" and at_ch is not "z" then
                set at_clean to at_clean + at_ch
            end
            set at_i to at_i + 1
        end
        if length(at_clean) < 12 then
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        set at_offset_minutes to 0
        if at_sign is not "" then
            set at_offset_text to MiniServeText.slice_safe(at_raw, at_cut + 1, 4)
            if length(at_offset_text) < 4 then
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
        set at_year to 0
        set at_cursor to 0
        if length(at_clean) >= 14 then
            set at_year to MiniServeText.parse_uint(MiniServeText.slice_safe(at_clean, 0, 4))
            set at_cursor to 4
        else
            set at_yy to MiniServeText.parse_uint(MiniServeText.slice_safe(at_clean, 0, 2))
            if at_yy < 50 then
                set at_year to 2000 + at_yy
            else
                set at_year to 1900 + at_yy
            end
            set at_cursor to 2
        end
        set at_month to MiniServeText.parse_uint(MiniServeText.slice_safe(at_clean, at_cursor, 2))
        set at_day to MiniServeText.parse_uint(MiniServeText.slice_safe(at_clean, at_cursor + 2, 2))
        set at_hour to MiniServeText.parse_uint(MiniServeText.slice_safe(at_clean, at_cursor + 4, 2))
        set at_min to MiniServeText.parse_uint(MiniServeText.slice_safe(at_clean, at_cursor + 6, 2))
        set at_sec to MiniServeText.parse_uint(MiniServeText.slice_safe(at_clean, at_cursor + 8, 2))
        if at_year is nothing or at_month is nothing or at_day is nothing or at_hour is nothing or at_min is nothing or at_sec is nothing then
            give back {ok: no, text: "", message: "invalid certificate time"}
        end
        set at_base to to_text(at_year) + "-" + msl_two_digit(at_month) + "-" + msl_two_digit(at_day) + " " + msl_two_digit(at_hour) + ":" + msl_two_digit(at_min) + ":" + msl_two_digit(at_sec)
        set at_epoch to nothing
        try
            set at_epoch to time.unix(time.parse(at_base, "%Y-%m-%d %H:%M:%S"))
        catch error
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
        set cv_before_txt to msl_asn1_time_text(cv_before_raw)
        set cv_after_txt to msl_asn1_time_text(cv_after_raw)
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
        give back {ok: yes, enabled: yes, cert: tc_cert, key: tc_key, min_version: tc_min, max_version: tc_max, cert_pem: tc_cert_read.text, key_pem: tc_key_read.text, message: "TLS configuration loaded", not_before: tc_validity.before, not_after: tc_validity.after, key_type: tc_cert_pub.kind}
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
        set hs_allowed to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-:[]_"
        set hs_i to 0
        while hs_i < length(hs_text)
            if text.index_of(hs_allowed, MiniServeText.char_at(hs_text, hs_i)) is nothing then
                give back no
            end
            set hs_i to hs_i + 1
        end
        give back yes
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
        if starts_with(trt_path_only, "/") is no then
            set trt_path_only to "/" + trt_path_only
        end
        set trt_target to MiniServeText.url_escape_path(trt_path_only)
        if trt_query is not "" then
            set trt_target to trt_target + "?" + trt_query
        end
        give back trt_target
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
