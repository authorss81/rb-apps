// TtydWs implements the RFC 6455 opening handshake and frame codec used by the
// PTY bridge.  The SHA-1 and frame routines are adapted from the proven
// pure-Redblue implementation in rb-proxy (MIT-compatible project code).
module TtydWs
    import TtydHttp
    constant WS_GUID to "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
    constant WS_DEFAULT_MAX_FRAME to 1048576
    constant WS_OPCODE_CONT to 0
    constant WS_OPCODE_TEXT to 1
    constant WS_OPCODE_BINARY to 2
    constant WS_OPCODE_CLOSE to 8
    constant WS_OPCODE_PING to 9
    constant WS_OPCODE_PONG to 10

    // ---- SHA-1 ---------------------------------------------------------------

    to sha_u32(tau_value)
        set tau_n to floor(tau_value)
        set tau_n to tau_n mod 4294967296
        if tau_n < 0 then
            set tau_n to tau_n + 4294967296
        end
        give back tau_n
    end

    to sha_nibbles_of(tan_value)
        set tan_n to sha_u32(tan_value)
        set tan_out to []
        set tan_i to 0
        while tan_i < 8
            set tan_out to push(tan_out, tan_n mod 16)
            set tan_n to floor(tan_n / 16)
            set tan_i to tan_i + 1
        end
        give back tan_out
    end

    to sha_nibbles_to_num(tat_value)
        set tat_out to 0
        set tat_i to length(tat_value) - 1
        while tat_i >= 0
            set tat_out to tat_out * 16 + tat_value[tat_i]
            set tat_i to tat_i - 1
        end
        give back tat_out
    end

    to sha_build_xor_table(tax_marker)
        set tax_out to []
        set tax_a to 0
        while tax_a < 16
            set tax_b to 0
            while tax_b < 16
                set tax_v to 0
                set tax_bit to 1
                set tax_i to 0
                while tax_i < 4
                    set tax_ab to floor(tax_a / tax_bit) mod 2
                    set tax_bb to floor(tax_b / tax_bit) mod 2
                    if tax_ab is not tax_bb then
                        set tax_v to tax_v + tax_bit
                    end
                    set tax_bit to tax_bit * 2
                    set tax_i to tax_i + 1
                end
                set tax_out to push(tax_out, tax_v)
                set tax_b to tax_b + 1
            end
            set tax_a to tax_a + 1
        end
        give back tax_out
    end

    to sha_build_and_table(tab_marker)
        set tab_out to []
        set tab_a to 0
        while tab_a < 16
            set tab_b to 0
            while tab_b < 16
                set tab_v to 0
                set tab_bit to 1
                set tab_i to 0
                while tab_i < 4
                    set tab_ab to floor(tab_a / tab_bit) mod 2
                    set tab_bb to floor(tab_b / tab_bit) mod 2
                    if tab_ab is 1 and tab_bb is 1 then
                        set tab_v to tab_v + tab_bit
                    end
                    set tab_bit to tab_bit * 2
                    set tab_i to tab_i + 1
                end
                set tab_out to push(tab_out, tab_v)
                set tab_b to tab_b + 1
            end
            set tab_a to tab_a + 1
        end
        give back tab_out
    end

    to sha_build_or_table(tao_marker)
        set tao_out to []
        set tao_a to 0
        while tao_a < 16
            set tao_b to 0
            while tao_b < 16
                set tao_v to 0
                set tao_bit to 1
                set tao_i to 0
                while tao_i < 4
                    set tao_ab to floor(tao_a / tao_bit) mod 2
                    set tao_bb to floor(tao_b / tao_bit) mod 2
                    if tao_ab is 1 or tao_bb is 1 then
                        set tao_v to tao_v + tao_bit
                    end
                    set tao_bit to tao_bit * 2
                    set tao_i to tao_i + 1
                end
                set tao_out to push(tao_out, tao_v)
                set tao_b to tao_b + 1
            end
            set tao_a to tao_a + 1
        end
        give back tao_out
    end

    to sha_nxor(tnx_a, tnx_b, tnx_table)
        set tnx_out to []
        set tnx_i to 0
        while tnx_i < 8
            set tnx_out to push(tnx_out, tnx_table[tnx_a[tnx_i] * 16 + tnx_b[tnx_i]])
            set tnx_i to tnx_i + 1
        end
        give back tnx_out
    end

    to sha_nand(tnd_a, tnd_b, tnd_table)
        set tnd_out to []
        set tnd_i to 0
        while tnd_i < 8
            set tnd_out to push(tnd_out, tnd_table[tnd_a[tnd_i] * 16 + tnd_b[tnd_i]])
            set tnd_i to tnd_i + 1
        end
        give back tnd_out
    end

    to sha_nor(tnr_a, tnr_b, tnr_table)
        set tnr_out to []
        set tnr_i to 0
        while tnr_i < 8
            set tnr_out to push(tnr_out, tnr_table[tnr_a[tnr_i] * 16 + tnr_b[tnr_i]])
            set tnr_i to tnr_i + 1
        end
        give back tnr_out
    end

    to sha_nnot(tnn_a, tnn_table)
        set tnn_out to []
        set tnn_i to 0
        while tnn_i < 8
            set tnn_out to push(tnn_out, tnn_table[tnn_a[tnn_i] * 16 + 15])
            set tnn_i to tnn_i + 1
        end
        give back tnn_out
    end

    to sha_nadd(tna_a, tna_b)
        set tna_out to []
        set tna_carry to 0
        set tna_i to 0
        while tna_i < 8
            set tna_s to tna_a[tna_i] + tna_b[tna_i] + tna_carry
            set tna_out to push(tna_out, tna_s mod 16)
            set tna_carry to floor(tna_s / 16)
            set tna_i to tna_i + 1
        end
        give back tna_out
    end

    to sha_nrotl(tro_a, tro_c)
        set tro_n to tro_c mod 32
        set tro_q to floor(tro_n / 4)
        set tro_r to tro_n mod 4
        set tro_m to []
        set tro_i to 0
        while tro_i < 8
            set tro_m to push(tro_m, tro_a[(tro_i - tro_q + 8) mod 8])
            set tro_i to tro_i + 1
        end
        if tro_r is 0 then
            give back tro_m
        end
        set tro_p2 to 1
        set tro_i to 0
        while tro_i < tro_r
            set tro_p2 to tro_p2 * 2
            set tro_i to tro_i + 1
        end
        set tro_p2_inv to 16 / tro_p2
        set tro_out to []
        set tro_i to 0
        while tro_i < 8
            set tro_low to (tro_m[tro_i] * tro_p2) mod 16
            set tro_high to floor(tro_m[(tro_i - 1 + 8) mod 8] / tro_p2_inv)
            set tro_out to push(tro_out, tro_low + tro_high)
            set tro_i to tro_i + 1
        end
        give back tro_out
    end

    to sha1_bytes(tsb_msg)
        set tsb_xt to sha_build_xor_table(0)
        set tsb_at to sha_build_and_table(0)
        set tsb_ot to sha_build_or_table(0)
        set tsb_data to []
        for each tsb_b in tsb_msg
            set tsb_data to push(tsb_data, tsb_b)
        end
        set tsb_bitlen to length(tsb_data) * 8
        set tsb_data to push(tsb_data, 128)
        while (length(tsb_data) mod 64) is not 56
            set tsb_data to push(tsb_data, 0)
        end
        set tsb_hi to floor(tsb_bitlen / 4294967296)
        set tsb_lo to tsb_bitlen mod 4294967296
        for each tsb_b in [floor(tsb_hi / 16777216) mod 256, floor(tsb_hi / 65536) mod 256, floor(tsb_hi / 256) mod 256, tsb_hi mod 256]
            set tsb_data to push(tsb_data, tsb_b)
        end
        for each tsb_b in [floor(tsb_lo / 16777216) mod 256, floor(tsb_lo / 65536) mod 256, floor(tsb_lo / 256) mod 256, tsb_lo mod 256]
            set tsb_data to push(tsb_data, tsb_b)
        end
        set tsb_h0 to sha_nibbles_of(1732584193)
        set tsb_h1 to sha_nibbles_of(4023233417)
        set tsb_h2 to sha_nibbles_of(2562383102)
        set tsb_h3 to sha_nibbles_of(271733878)
        set tsb_h4 to sha_nibbles_of(3285377520)
        set tsb_k1 to sha_nibbles_of(1518500249)
        set tsb_k2 to sha_nibbles_of(1859775393)
        set tsb_k3 to sha_nibbles_of(2400959708)
        set tsb_k4 to sha_nibbles_of(3395469782)
        set tsb_off to 0
        while tsb_off < length(tsb_data)
            set tsb_w to []
            set tsb_j to 0
            while tsb_j < 16
                set tsb_p to tsb_off + tsb_j * 4
                set tsb_word to tsb_data[tsb_p] * 16777216 + tsb_data[tsb_p + 1] * 65536 + tsb_data[tsb_p + 2] * 256 + tsb_data[tsb_p + 3]
                set tsb_w to push(tsb_w, sha_nibbles_of(tsb_word))
                set tsb_j to tsb_j + 1
            end
            while tsb_j < 80
                set tsb_w to push(tsb_w, sha_nrotl(sha_nxor(sha_nxor(sha_nxor(tsb_w[tsb_j - 3], tsb_w[tsb_j - 8], tsb_xt), tsb_w[tsb_j - 14], tsb_xt), tsb_w[tsb_j - 16], tsb_xt), 1))
                set tsb_j to tsb_j + 1
            end
            set tsb_a to tsb_h0
            set tsb_b to tsb_h1
            set tsb_c to tsb_h2
            set tsb_d to tsb_h3
            set tsb_e to tsb_h4
            set tsb_i to 0
            while tsb_i < 80
                set tsb_f to sha_nxor(sha_nxor(tsb_b, tsb_c, tsb_xt), tsb_d, tsb_xt)
                set tsb_k to tsb_k4
                if tsb_i < 20 then
                    set tsb_f to sha_nor(sha_nand(tsb_b, tsb_c, tsb_at), sha_nand(sha_nnot(tsb_b, tsb_xt), tsb_d, tsb_at), tsb_ot)
                    set tsb_k to tsb_k1
                else if tsb_i < 40 then
                    set tsb_f to sha_nxor(sha_nxor(tsb_b, tsb_c, tsb_xt), tsb_d, tsb_xt)
                    set tsb_k to tsb_k2
                else if tsb_i < 60 then
                    set tsb_f to sha_nor(sha_nor(sha_nand(tsb_b, tsb_c, tsb_at), sha_nand(tsb_b, tsb_d, tsb_at), tsb_ot), sha_nand(tsb_c, tsb_d, tsb_at), tsb_ot)
                    set tsb_k to tsb_k3
                end
                set tsb_temp to sha_nadd(sha_nadd(sha_nadd(sha_nadd(sha_nrotl(tsb_a, 5), tsb_f), tsb_e), tsb_k), tsb_w[tsb_i])
                set tsb_e to tsb_d
                set tsb_d to tsb_c
                set tsb_c to sha_nrotl(tsb_b, 30)
                set tsb_b to tsb_a
                set tsb_a to tsb_temp
                set tsb_i to tsb_i + 1
            end
            set tsb_h0 to sha_nadd(tsb_h0, tsb_a)
            set tsb_h1 to sha_nadd(tsb_h1, tsb_b)
            set tsb_h2 to sha_nadd(tsb_h2, tsb_c)
            set tsb_h3 to sha_nadd(tsb_h3, tsb_d)
            set tsb_h4 to sha_nadd(tsb_h4, tsb_e)
            set tsb_off to tsb_off + 64
        end
        set tsb_out to []
        for each tsb_h in [tsb_h0, tsb_h1, tsb_h2, tsb_h3, tsb_h4]
            set tsb_v to sha_nibbles_to_num(tsb_h)
            set tsb_out to push(tsb_out, floor(tsb_v / 16777216) mod 256)
            set tsb_out to push(tsb_out, floor(tsb_v / 65536) mod 256)
            set tsb_out to push(tsb_out, floor(tsb_v / 256) mod 256)
            set tsb_out to push(tsb_out, tsb_v mod 256)
        end
        give back tsb_out
    end

    to sha1_hex(tsh_text)
        give back hex.encode(sha1_bytes(bytes_from_text(tsh_text)))
    end

    // ---- masks and frames ----------------------------------------------------

    to xor_byte(txb_a, txb_b, txb_table)
        set txb_ahi to floor(txb_a / 16)
        set txb_alo to txb_a mod 16
        set txb_bhi to floor(txb_b / 16)
        set txb_blo to txb_b mod 16
        set txb_hi to txb_table[txb_ahi * 16 + txb_bhi]
        set txb_lo to txb_table[txb_alo * 16 + txb_blo]
        give back txb_hi * 16 + txb_lo
    end

    to unmask_payload(tum_payload, tum_mask)
        if not is_list(tum_payload) or not is_list(tum_mask) then
            give back tum_payload
        end
        if length(tum_mask) is not 4 then
            give back tum_payload
        end
        set tum_table to sha_build_xor_table(0)
        set tum_out to []
        set tum_i to 0
        while tum_i < length(tum_payload)
            set tum_key to tum_mask[tum_i mod 4]
            set tum_out to push(tum_out, xor_byte(tum_payload[tum_i], tum_key, tum_table))
            set tum_i to tum_i + 1
        end
        give back tum_out
    end

    to websocket_accept_key(wak_key)
        set wak_source to to_text(wak_key) + WS_GUID
        give back base64.encode(sha1_bytes(bytes_from_text(wak_source)))
    end

    to is_upgrade_request(tup_request)
        import TtydText
        if not is_record(tup_request) then
            give back no
        end
        if uppercase(to_text(tup_request.method)) is not "GET" then
            give back no
        end
        if to_text(tup_request.version) is not "HTTP/1.1" then
            give back no
        end
        if lowercase(trim(to_text(TtydText.header_get(tup_request.headers, "upgrade")))) is not "websocket" then
            give back no
        end
        if TtydText.header_has_token(tup_request.headers, "connection", "upgrade") is no then
            give back no
        end
        if TtydText.header_get(tup_request.headers, "sec-websocket-key") is nothing then
            give back no
        end
        if TtydText.header_has_token(tup_request.headers, "sec-websocket-version", "13") is no then
            give back no
        end
        give back yes
    end

    to valid_client_key(vck_key)
        import TtydText
        if not is_text(vck_key) then
            give back no
        else if trim(vck_key) is "" then
            give back no
        end
        set vck_bytes to nothing
        try
            set vck_bytes to base64.decode(trim(vck_key))
        catch error
            give back no
        end
        if not is_list(vck_bytes) then
            give back no
        end
        if length(vck_bytes) is not 16 then
            give back no
        end
        give back yes
    end

    to validate_handshake(tvh_request)
        import TtydText
        import TtydHttp
        if not is_record(tvh_request) then
            set tvh_headers to TtydText.header_add([], "Content-Type", "text/plain; charset=utf-8")
            give back {ok: no, status: 400, response: TtydHttp.make_response(400, tvh_headers, "Bad Request\n"), key: "", message: "request is not an object"}
        end
        if uppercase(to_text(tvh_request.method)) is not "GET" then
            set tvh_headers to TtydText.header_add([], "Allow", "GET")
            set tvh_headers to TtydText.header_add(tvh_headers, "Content-Type", "text/plain; charset=utf-8")
            give back {ok: no, status: 405, response: TtydHttp.make_response(405, tvh_headers, "WebSocket upgrade requires GET\n"), key: "", message: "upgrade method must be GET"}
        end
        if to_text(tvh_request.version) is not "HTTP/1.1" then
            set tvh_headers to TtydText.header_add([], "Content-Type", "text/plain; charset=utf-8")
            give back {ok: no, status: 400, response: TtydHttp.make_response(400, tvh_headers, "WebSocket upgrade requires HTTP/1.1\n"), key: "", message: "upgrade version must be HTTP/1.1"}
        end
        if lowercase(trim(to_text(TtydText.header_get(tvh_request.headers, "upgrade")))) is not "websocket" then
            set tvh_headers to TtydText.header_add([], "Content-Type", "text/plain; charset=utf-8")
            give back {ok: no, status: 400, response: TtydHttp.make_response(400, tvh_headers, "Expected WebSocket upgrade\n"), key: "", message: "missing Upgrade: websocket"}
        end
        if TtydText.header_has_token(tvh_request.headers, "connection", "upgrade") is no then
            set tvh_headers to TtydText.header_add([], "Content-Type", "text/plain; charset=utf-8")
            give back {ok: no, status: 400, response: TtydHttp.make_response(400, tvh_headers, "Expected Connection: Upgrade\n"), key: "", message: "missing Connection: Upgrade"}
        end
        if TtydText.header_has_token(tvh_request.headers, "sec-websocket-version", "13") is no then
            set tvh_headers to TtydText.header_add([], "Sec-WebSocket-Version", "13")
            set tvh_headers to TtydText.header_add(tvh_headers, "Content-Type", "text/plain; charset=utf-8")
            give back {ok: no, status: 426, response: TtydHttp.make_response(426, tvh_headers, "Unsupported WebSocket version\n"), key: "", message: "unsupported WebSocket version"}
        end
        set tvh_key to TtydText.header_get(tvh_request.headers, "sec-websocket-key")
        if tvh_key is nothing then
            set tvh_headers to TtydText.header_add([], "Content-Type", "text/plain; charset=utf-8")
            give back {ok: no, status: 400, response: TtydHttp.make_response(400, tvh_headers, "Missing Sec-WebSocket-Key\n"), key: "", message: "missing Sec-WebSocket-Key"}
        end
        if valid_client_key(tvh_key) is no then
            set tvh_headers to TtydText.header_add([], "Content-Type", "text/plain; charset=utf-8")
            give back {ok: no, status: 400, response: TtydHttp.make_response(400, tvh_headers, "Invalid Sec-WebSocket-Key\n"), key: "", message: "invalid Sec-WebSocket-Key"}
        end
        set tvh_accept to websocket_accept_key(trim(tvh_key))
        set tvh_headers to TtydText.header_add([], "Upgrade", "websocket")
        set tvh_headers to TtydText.header_add(tvh_headers, "Connection", "Upgrade")
        set tvh_headers to TtydText.header_add(tvh_headers, "Sec-WebSocket-Accept", tvh_accept)
        give back {ok: yes, status: 101, response: TtydHttp.make_response(101, tvh_headers, ""), key: tvh_accept, message: ""}
    end

    to frame_payload_bytes(tpb_frame)
        if not is_record(tpb_frame) then
            give back []
        end
        if not is_list(tpb_frame.payload) then
            give back []
        end
        set tpb_out to []
        for each tpb_byte in tpb_frame.payload
            set tpb_out to push(tpb_out, tpb_byte)
        end
        give back tpb_out
    end

    to frame_payload_text(tft_frame)
        if not is_record(tft_frame) then
            give back ""
        end
        if not is_list(tft_frame.payload) then
            give back ""
        end
        set tft_bytes to tft_frame.payload
        if is_number(tft_frame.opcode) and tft_frame.opcode is 8 then
            if length(tft_bytes) < 2 then
                give back ""
            end
            set tft_bytes to skip(tft_bytes, 2)
        end
        set tft_text to ""
        try
            set tft_text to bytes_text(tft_bytes)
        catch error
            give back ""
        end
        give back tft_text
    end

    to parse_frame(tpf_raw, tpf_max)
        if not is_list(tpf_raw) then
            give back {ok: no, need_more: no, consumed: 0, frame: nothing, message: "frame bytes must be a list"}
        end
        set tpf_i to 0
        while tpf_i < length(tpf_raw)
            set tpf_byte to tpf_raw[tpf_i]
            if not is_number(tpf_byte) then
                give back {ok: no, need_more: no, consumed: 0, frame: nothing, message: "invalid byte value"}
            end
            if floor(tpf_byte) is not tpf_byte then
                give back {ok: no, need_more: no, consumed: 0, frame: nothing, message: "invalid byte value"}
            end
            if tpf_byte < 0 or tpf_byte > 255 then
                give back {ok: no, need_more: no, consumed: 0, frame: nothing, message: "invalid byte value"}
            end
            set tpf_i to tpf_i + 1
        end
        set tpf_limit to tpf_max
        if not is_number(tpf_limit) then
            set tpf_limit to WS_DEFAULT_MAX_FRAME
        end
        if length(tpf_raw) < 2 then
            give back {ok: no, need_more: yes, consumed: 0, frame: nothing, message: "incomplete frame header"}
        end
        set tpf_b0 to tpf_raw[0]
        set tpf_b1 to tpf_raw[1]
        set tpf_fin to tpf_b0 >= 128
        set tpf_rsv to floor((tpf_b0 mod 128) / 16)
        set tpf_opcode to tpf_b0 mod 16
        set tpf_masked to tpf_b1 >= 128
        set tpf_len7 to tpf_b1 mod 128
        set tpf_offset to 2
        set tpf_length to tpf_len7
        if tpf_len7 is 126 then
            if length(tpf_raw) < tpf_offset + 2 then
                give back {ok: no, need_more: yes, consumed: 0, frame: nothing, message: "incomplete 16-bit length"}
            end
            set tpf_length to tpf_raw[tpf_offset] * 256 + tpf_raw[tpf_offset + 1]
            if tpf_length < 126 then
                give back {ok: no, need_more: no, consumed: 0, frame: nothing, message: "non-minimal length"}
            end
            set tpf_offset to tpf_offset + 2
        else if tpf_len7 is 127 then
            if length(tpf_raw) < tpf_offset + 8 then
                give back {ok: no, need_more: yes, consumed: 0, frame: nothing, message: "incomplete 64-bit length"}
            end
            if tpf_raw[tpf_offset] >= 128 then
                give back {ok: no, need_more: no, consumed: 0, frame: nothing, message: "invalid 64-bit length"}
            end
            set tpf_hi to tpf_raw[tpf_offset] * 16777216 + tpf_raw[tpf_offset + 1] * 65536 + tpf_raw[tpf_offset + 2] * 256 + tpf_raw[tpf_offset + 3]
            set tpf_lo to tpf_raw[tpf_offset + 4] * 16777216 + tpf_raw[tpf_offset + 5] * 65536 + tpf_raw[tpf_offset + 6] * 256 + tpf_raw[tpf_offset + 7]
            set tpf_length to tpf_hi * 4294967296 + tpf_lo
            if tpf_length < 65536 then
                give back {ok: no, need_more: no, consumed: 0, frame: nothing, message: "non-minimal length"}
            end
            set tpf_offset to tpf_offset + 8
        end
        if tpf_length > tpf_limit then
            give back {ok: no, need_more: no, consumed: 0, frame: nothing, message: "payload too large"}
        end
        set tpf_mask to []
        if tpf_masked is yes then
            if length(tpf_raw) < tpf_offset + 4 then
                give back {ok: no, need_more: yes, consumed: 0, frame: nothing, message: "incomplete mask key"}
            end
            set tpf_mask to take(skip(tpf_raw, tpf_offset), 4)
            set tpf_offset to tpf_offset + 4
        end
        if length(tpf_raw) < tpf_offset + tpf_length then
            give back {ok: no, need_more: yes, consumed: 0, frame: nothing, message: "incomplete payload"}
        end
        set tpf_payload to take(skip(tpf_raw, tpf_offset), tpf_length)
        if tpf_masked is yes then
            set tpf_payload to unmask_payload(tpf_payload, tpf_mask)
        end
        if tpf_rsv is not 0 then
            give back {ok: no, need_more: no, consumed: tpf_offset + tpf_length, frame: nothing, message: "reserved bits set"}
        end
        if (tpf_opcode >= 3 and tpf_opcode <= 7) or tpf_opcode >= 11 then
            give back {ok: no, need_more: no, consumed: tpf_offset + tpf_length, frame: nothing, message: "reserved opcode"}
        end
        if tpf_opcode >= 8 then
            if tpf_fin is not yes then
                give back {ok: no, need_more: no, consumed: tpf_offset + tpf_length, frame: nothing, message: "fragmented control frame"}
            end
            if tpf_length > 125 then
                give back {ok: no, need_more: no, consumed: tpf_offset + tpf_length, frame: nothing, message: "control frame too large"}
            end
            if tpf_opcode is 8 and tpf_length is 1 then
                give back {ok: no, need_more: no, consumed: tpf_offset + tpf_length, frame: nothing, message: "invalid close payload"}
            end
            if tpf_opcode is 8 and tpf_length >= 2 then
                set tpf_close_code to tpf_payload[0] * 256 + tpf_payload[1]
                set tpf_close_bad to no
                if tpf_close_code < 1000 or tpf_close_code > 4999 then
                    set tpf_close_bad to yes
                end
                if tpf_close_code is 1004 or tpf_close_code is 1005 or tpf_close_code is 1006 or tpf_close_code is 1015 then
                    set tpf_close_bad to yes
                end
                if tpf_close_code >= 1016 and tpf_close_code <= 2999 then
                    set tpf_close_bad to yes
                end
                if tpf_close_bad is yes then
                    give back {ok: no, need_more: no, consumed: tpf_offset + tpf_length, frame: nothing, message: "invalid close code"}
                end
            end
        end
        set tpf_frame to {
            fin: tpf_fin,
            rsv: tpf_rsv,
            opcode: tpf_opcode,
            masked: tpf_masked,
            mask: tpf_mask,
            payload: tpf_payload,
            length: tpf_length
        }
        give back {ok: yes, need_more: no, consumed: tpf_offset + tpf_length, frame: tpf_frame, message: ""}
    end

    to encode_frame(tef_opcode, tef_payload, tef_mask)
        set tef_bytes to []
        if is_text(tef_payload) then
            set tef_bytes to bytes_from_text(tef_payload)
        else if is_list(tef_payload) then
            for each tef_byte in tef_payload
                if is_number(tef_byte) then
                    set tef_bytes to push(tef_bytes, floor(tef_byte) mod 256)
                else
                    set tef_bytes to push(tef_bytes, 0)
                end
            end
        end
        set tef_mask_ok to no
        if is_list(tef_mask) then
            if length(tef_mask) is 4 then
                set tef_mask_ok to yes
            end
        end
        set tef_length to length(tef_bytes)
        set tef_out to [128 + tef_opcode]
        if tef_length <= 125 then
            if tef_mask_ok is yes then
                set tef_out to push(tef_out, 128 + tef_length)
            else
                set tef_out to push(tef_out, tef_length)
            end
        else if tef_length <= 65535 then
            if tef_mask_ok is yes then
                set tef_out to push(tef_out, 128 + 126)
            else
                set tef_out to push(tef_out, 126)
            end
            set tef_out to push(tef_out, floor(tef_length / 256) mod 256)
            set tef_out to push(tef_out, tef_length mod 256)
        else
            if tef_mask_ok is yes then
                set tef_out to push(tef_out, 128 + 127)
            else
                set tef_out to push(tef_out, 127)
            end
            set tef_hi to floor(tef_length / 4294967296)
            set tef_lo to tef_length mod 4294967296
            set tef_out to push(tef_out, floor(tef_hi / 16777216) mod 256)
            set tef_out to push(tef_out, floor(tef_hi / 65536) mod 256)
            set tef_out to push(tef_out, floor(tef_hi / 256) mod 256)
            set tef_out to push(tef_out, tef_hi mod 256)
            set tef_out to push(tef_out, floor(tef_lo / 16777216) mod 256)
            set tef_out to push(tef_out, floor(tef_lo / 65536) mod 256)
            set tef_out to push(tef_out, floor(tef_lo / 256) mod 256)
            set tef_out to push(tef_out, tef_lo mod 256)
        end
        set tef_payload_out to tef_bytes
        if tef_mask_ok is yes then
            for each tef_byte in tef_mask
                set tef_out to push(tef_out, tef_byte)
            end
            set tef_payload_out to unmask_payload(tef_bytes, tef_mask)
        end
        for each tef_byte in tef_payload_out
            set tef_out to push(tef_out, tef_byte)
        end
        give back tef_out
    end

    to encode_close(tcf_code, tcf_reason)
        set tcf_payload to [floor(tcf_code / 256) mod 256, tcf_code mod 256]
        if is_text(tcf_reason) then
            set tcf_reason_bytes to bytes_from_text(tcf_reason)
            set tcf_count to length(tcf_reason_bytes)
            if tcf_count > 123 then
                set tcf_count to 123
            end
            set tcf_payload to skip(tcf_reason_bytes, 0)
            set tcf_payload to []
            set tcf_payload to push(tcf_payload, floor(tcf_code / 256) mod 256)
            set tcf_payload to push(tcf_payload, tcf_code mod 256)
            set tcf_i to 0
            while tcf_i < tcf_count
                set tcf_payload to push(tcf_payload, tcf_reason_bytes[tcf_i])
                set tcf_i to tcf_i + 1
            end
        end
        give back encode_frame(WS_OPCODE_CLOSE, tcf_payload, nothing)
    end

    to encode_ping(tpg_payload)
        give back encode_frame(WS_OPCODE_PING, tpg_payload, nothing)
    end

    to encode_pong(tpo_payload)
        give back encode_frame(WS_OPCODE_PONG, tpo_payload, nothing)
    end
end
