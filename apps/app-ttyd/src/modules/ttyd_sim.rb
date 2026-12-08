// TtydSim drives the HTTP/WebSocket server and PTY model with deterministic
// in-memory connections.  It builds real upgrade requests and masked client
// frames, feeds them through the parser, and decodes the server's outbound
// frames so the complete bridge can be tested without sockets or processes.
import TtydText
import TtydHttp
import TtydWs
import TtydAuth
import TtydPty
import TtydServer
import TtydLog
module TtydSim
    constant SIM_DEFAULT_HOST to "localhost:7681"
    constant SIM_DEFAULT_ORIGIN to "http://localhost:7681"

    to new_sim(ns_options)
        import TtydServer
        set ns_server_options to {}
        if is_record(ns_options) then
            set ns_server_options to ns_options
        end
        set ns_server to TtydServer.new_server(ns_server_options)
        give back {
            ok: yes,
            sim: {
                server: ns_server,
                connection: {id: 1, client_id: "", peer: "127.0.0.1"},
                next_connection: 2,
                ws_id: 0,
                token: "",
                token_source: "",
                transcript: [],
                errors: [],
                last_response: "",
                last_status: 0
            },
            message: ""
        }
    end

    to record_event(re_sim, re_kind, re_detail)
        set re_sim.transcript to push(re_sim.transcript, {kind: re_kind, detail: re_detail})
        give back re_sim
    end

    to request_origin(ro_server)
        set ro_origin to SIM_DEFAULT_ORIGIN
        if is_record(ro_server) then
            if is_record(ro_server.options) then
                if is_list(ro_server.options.allowed_origins) then
                    if length(ro_server.options.allowed_origins) > 0 then
                        set ro_first to ro_server.options.allowed_origins[0]
                        if is_text(ro_first) then
                            if trim(ro_first) is not "" and trim(ro_first) is not "*" then
                                set ro_origin to trim(ro_first)
                            end
                        end
                    end
                end
            end
        end
        give back ro_origin
    end

    to request_host(rh_server)
        set rh_origin to request_origin(rh_server)
        set rh_mark to text.index_of(rh_origin, "://")
        if rh_mark is nothing then
            give back SIM_DEFAULT_HOST
        end
        set rh_host to TtydText.slice_safe(rh_origin, rh_mark + 3, length(rh_origin) - rh_mark - 3)
        set rh_slash to text.index_of(rh_host, "/")
        if rh_slash is not nothing then
            set rh_host to TtydText.slice_safe(rh_host, 0, rh_slash)
        end
        if rh_host is "" then
            give back SIM_DEFAULT_HOST
        end
        give back rh_host
    end

    to ws_request(wr_server, wr_token, wr_query, wr_origin_flag)
        import TtydText
        set wr_path to "/ws"
        if is_record(wr_server) then
            if is_record(wr_server.options) then
                set wr_path to wr_server.options.ws_path
            end
        end
        if wr_query is yes and is_text(wr_token) and wr_token is not "" then
            set wr_path to wr_path + "?token=" + wr_token
        end
        set wr_lines to []
        set wr_lines to push(wr_lines, "GET " + wr_path + " HTTP/1.1")
        set wr_lines to push(wr_lines, "Host: " + request_host(wr_server))
        set wr_lines to push(wr_lines, "Upgrade: websocket")
        set wr_lines to push(wr_lines, "Connection: Upgrade")
        set wr_lines to push(wr_lines, "Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==")
        set wr_lines to push(wr_lines, "Sec-WebSocket-Version: 13")
        if wr_origin_flag is yes then
            set wr_lines to push(wr_lines, "Origin: " + request_origin(wr_server))
        end
        if wr_query is no and is_text(wr_token) and wr_token is not "" then
            set wr_lines to push(wr_lines, "X-Ttyd-Token: " + wr_token)
        end
        give back join(wr_lines, "\r\n") + "\r\n\r\n"
    end

    to connect_with(cw_sim, cw_token, cw_query, cw_origin)
        import TtydServer
        set cw_raw to ws_request(cw_sim.server, cw_token, cw_query, cw_origin)
        set cw_connection to cw_sim.connection
        set cw_result to TtydServer.handle_http(cw_sim.server, cw_connection, cw_raw)
        set cw_sim.server to cw_result.server
        set cw_sim.last_response to cw_result.response
        set cw_sim.last_status to cw_result.status
        if cw_result.ok is no then
            set cw_sim.errors to push(cw_sim.errors, cw_result.message)
            set cw_sim to record_event(cw_sim, "connect_failed", {status: cw_result.status, message: cw_result.message})
            give back {ok: no, sim: cw_sim, result: cw_result, ws_id: 0, message: cw_result.message}
        end
        set cw_sim.ws_id to cw_result.ws.id
        set cw_sim.token to cw_token
        set cw_sim.token_source to cw_result.ws.token_source
        set cw_sim.connection to {
            id: cw_sim.next_connection,
            client_id: "",
            peer: "127.0.0." + to_text(cw_sim.next_connection)
        }
        set cw_sim.next_connection to cw_sim.next_connection + 1
        set cw_sim to record_event(cw_sim, "connect", {ws: cw_result.ws.id, session: cw_result.session.id, auth: cw_result.ws.token_source})
        give back {ok: yes, sim: cw_sim, result: cw_result, ws_id: cw_result.ws.id, message: ""}
    end

    to connect(cs_sim, cs_token)
        give back connect_with(cs_sim, cs_token, no, yes)
    end

    to connect_query(cq_sim, cq_token)
        give back connect_with(cq_sim, cq_token, yes, yes)
    end

    to connect_raw(cr_sim, cr_raw)
        import TtydServer
        set cr_result to TtydServer.handle_http(cr_sim.server, cr_sim.connection, cr_raw)
        set cr_sim.server to cr_result.server
        set cr_sim.last_response to cr_result.response
        set cr_sim.last_status to cr_result.status
        if cr_result.ok is yes then
            set cr_sim.ws_id to cr_result.ws.id
        else
            set cr_sim.errors to push(cr_sim.errors, cr_result.message)
        end
        give back {ok: cr_result.ok, sim: cr_sim, result: cr_result, ws_id: cr_sim.ws_id, message: cr_result.message}
    end

    to client_frame(cf_sim, cf_opcode, cf_payload)
        give back TtydWs.encode_frame(cf_opcode, cf_payload, [1, 2, 3, 4])
    end

    to send_client(sc_sim, sc_opcode, sc_payload)
        import TtydServer
        if sc_sim.ws_id is 0 then
            set sc_sim.errors to push(sc_sim.errors, "not connected")
            give back {ok: no, sim: sc_sim, frames: [], closed: no, message: "not connected"}
        end
        set sc_wire to client_frame(sc_sim, sc_opcode, sc_payload)
        set sc_feed to TtydServer.feed_ws(sc_sim.server, sc_sim.ws_id, sc_wire)
        set sc_sim.server to sc_feed.server
        if length(sc_feed.errors) > 0 then
            for each sc_error in sc_feed.errors
                set sc_sim.errors to push(sc_sim.errors, sc_error)
            end
        end
        give back {ok: sc_feed.ok, sim: sc_sim, frames: sc_feed.frames, closed: sc_feed.closed, message: sc_feed.message}
    end

    to send_text(st_sim, st_text)
        give back send_client(st_sim, 1, st_text)
    end

    to send_input(si_sim, si_text)
        give back send_client(si_sim, 1, "0" + to_text(si_text))
    end

    to send_binary(sb_sim, sb_text)
        give back send_client(sb_sim, 2, sb_text)
    end

    to send_resize(sr_sim, sr_cols, sr_rows)
        set sr_payload to "1" + json.stringify({columns: sr_cols, rows: sr_rows})
        give back send_client(sr_sim, 1, sr_payload)
    end

    to send_ping(sp_sim, sp_text)
        give back send_client(sp_sim, 1, "2" + to_text(sp_text))
    end

    to send_pong(so_sim, so_text)
        give back send_client(so_sim, 1, "3" + to_text(so_text))
    end

    to send_close(scl_sim, scl_code, scl_reason)
        set scl_payload to [floor(scl_code / 256) mod 256, scl_code mod 256]
        if is_text(scl_reason) then
            set scl_bytes to bytes_from_text(scl_reason)
            set scl_count to length(scl_bytes)
            if scl_count > 123 then
                set scl_count to 123
            end
            set scl_i to 0
            while scl_i < scl_count
                set scl_payload to push(scl_payload, scl_bytes[scl_i])
                set scl_i to scl_i + 1
            end
        end
        give back send_client(scl_sim, 8, scl_payload)
    end

    to decode_frames(df_raw, df_max)
        set df_offset to 0
        set df_frames to []
        set df_errors to []
        while df_offset < length(df_raw)
            set df_remaining to skip(df_raw, df_offset)
            set df_parsed to TtydWs.parse_frame(df_remaining, df_max)
            if df_parsed.need_more is yes then
                set df_errors to push(df_errors, df_parsed.message)
                set df_offset to length(df_raw)
                break
            end
            if df_parsed.ok is no then
                set df_errors to push(df_errors, df_parsed.message)
                set df_offset to length(df_raw)
                break
            end
            set df_frame to df_parsed.frame
            set df_text to TtydWs.frame_payload_text(df_frame)
            set df_frames to push(df_frames, {
                opcode: df_frame.opcode,
                fin: df_frame.fin,
                masked: df_frame.masked,
                length: df_frame.length,
                payload: df_frame.payload,
                text: df_text
            })
            if df_parsed.consumed <= 0 then
                set df_offset to length(df_raw)
            else
                set df_offset to df_offset + df_parsed.consumed
            end
        end
        give back {frames: df_frames, errors: df_errors}
    end

    to read_frames(rf_sim, rf_ws)
        import TtydServer
        set rf_id to rf_ws
        if not is_number(rf_id) or rf_id is 0 then
            set rf_id to rf_sim.ws_id
        end
        set rf_drain to TtydServer.drain_ws(rf_sim.server, rf_id)
        set rf_sim.server to rf_drain.server
        set rf_bytes to []
        for each rf_chunk in rf_drain.chunks
            if is_list(rf_chunk) then
                set rf_bytes to TtydText.list_concat(rf_bytes, rf_chunk)
            end
        end
        set rf_decoded to decode_frames(rf_bytes, rf_sim.server.options.max_frame)
        if length(rf_decoded.errors) > 0 then
            for each rf_error in rf_decoded.errors
                set rf_sim.errors to push(rf_sim.errors, rf_error)
            end
        end
        give back {ok: length(rf_decoded.errors) is 0, sim: rf_sim, frames: rf_decoded.frames, bytes: rf_bytes, errors: rf_decoded.errors, message: join(rf_decoded.errors, "; ")}
    end

    to frame_texts(fr_frames)
        set fr_out to []
        for each fr_frame in fr_frames
            set fr_out to push(fr_out, fr_frame.text)
        end
        give back fr_out
    end

    to step(st_sim, st_text)
        set st_sent to send_input(st_sim, st_text)
        set st_sim to st_sent.sim
        set st_read to read_frames(st_sim, 0)
        set st_sim to st_read.sim
        set st_sim to record_event(st_sim, "input", {text: st_text, frames: length(st_read.frames)})
        give back {ok: st_sent.ok and st_read.ok, sim: st_sim, sent: st_sent, read: st_read, frames: st_read.frames, message: st_sent.message + st_read.message}
    end

    to health(h_sim)
        import TtydServer
        give back TtydServer.health(h_sim.server)
    end

    to scenario_summary(ss_sim)
        import TtydServer
        set ss_health to TtydServer.health(ss_sim.server)
        give back {
            connected: ss_sim.ws_id is not 0,
            ws_id: ss_sim.ws_id,
            token_source: ss_sim.token_source,
            health: ss_health,
            sessions: TtydServer.session_statuses(ss_sim.server),
            transcript: ss_sim.transcript,
            errors: ss_sim.errors
        }
    end

    to run_scenario(rs_options)
        set rs_config to {}
        if is_record(rs_options) then
            set rs_config to rs_options
        end
        set rs_server_options to rs_config
        if is_record(rs_config.server) then
            set rs_server_options to rs_config.server
        end
        set rs_has_auth to no
        if is_list(rs_server_options.tokens) then
            if length(rs_server_options.tokens) > 0 then
                set rs_has_auth to yes
            end
        end
        if is_record(rs_server_options.tokens) then
            if length(keys(rs_server_options.tokens)) > 0 then
                set rs_has_auth to yes
            end
        end
        if rs_has_auth is no and rs_server_options.allow_anonymous is not no then
            set rs_server_options.allow_anonymous to yes
        end
        set rs_new to new_sim(rs_server_options)
        set rs_sim to rs_new.sim
        set rs_token to ""
        if is_text(rs_config.token) then
            set rs_token to rs_config.token
        else
            if is_list(rs_server_options.tokens) then
                if length(rs_server_options.tokens) > 0 then
                    if is_text(rs_server_options.tokens[0]) then
                        set rs_token to rs_server_options.tokens[0]
                    end
                end
            end
        end
        set rs_connect to connect(rs_sim, rs_token)
        set rs_sim to rs_connect.sim
        if rs_connect.ok is no then
            give back {ok: no, sim: rs_sim, responses: [], summary: scenario_summary(rs_sim), message: rs_connect.message}
        end
        if is_record(rs_config.resize) then
            set rs_resize to send_resize(rs_sim, rs_config.resize.columns, rs_config.resize.rows)
            set rs_sim to rs_resize.sim
            set rs_read to read_frames(rs_sim, 0)
            set rs_sim to rs_read.sim
        end
        set rs_responses to []
        if is_list(rs_config.messages) then
            for each rs_message in rs_config.messages
                set rs_step to step(rs_sim, to_text(rs_message))
                set rs_sim to rs_step.sim
                for each rs_text in frame_texts(rs_step.frames)
                    set rs_responses to push(rs_responses, rs_text)
                end
            end
        end
        set rs_read_last to read_frames(rs_sim, 0)
        set rs_sim to rs_read_last.sim
        for each rs_text in frame_texts(rs_read_last.frames)
            set rs_responses to push(rs_responses, rs_text)
        end
        give back {
            ok: length(rs_sim.errors) is 0,
            sim: rs_sim,
            responses: rs_responses,
            summary: scenario_summary(rs_sim),
            message: join(rs_sim.errors, "; ")
        }
    end
end
