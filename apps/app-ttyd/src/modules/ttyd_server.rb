// TtydServer is the deterministic HTTP/WebSocket server and PTY bridge state
// machine.  A caller supplies parsed connection bytes and receives the exact
// responses and WebSocket frames the server would write.  This keeps the full
// handshake, authentication, origin, limit, reaping and idle-timeout logic
// testable without an OS socket or a real PTY.
import TtydText
import TtydHttp
import TtydWs
import TtydAuth
import TtydPty
import TtydLog
module TtydServer
    constant TS_SERVER_NAME to "app-ttyd"
    constant TS_SERVER_VERSION to "0.2.0"
    constant TS_DEFAULT_MAX_FRAME to 1048576
    constant TS_DEFAULT_MAX_INPUT to 1048576
    constant TS_DEFAULT_MAX_OUTPUT to 1048576
    constant TS_DEFAULT_MAX_HTTP_HEADER to 65536
    constant TS_DEFAULT_MAX_HTTP_BODY to 1048576
    constant TS_DEFAULT_MAX_SESSIONS to 64
    constant TS_DEFAULT_MAX_PER_CLIENT to 4
    constant TS_DEFAULT_MAX_CONNECTIONS_PER_CLIENT to 8
    constant TS_DEFAULT_IDLE_TIMEOUT to 300
    constant TS_DEFAULT_HANDSHAKE_TIMEOUT to 10
    constant TS_DEFAULT_MAX_LIFETIME to 3600
    constant TS_DEFAULT_HEARTBEAT to 30
    constant TS_DEFAULT_COLS to 80
    constant TS_DEFAULT_ROWS to 24
    constant TS_DEFAULT_MAX_LOGS to 1000

    to default_options(dop_marker)
        give back {
            server_name: TS_SERVER_NAME,
            version: TS_SERVER_VERSION,
            tokens: [],
            token_entries: [],
            allow_anonymous: no,
            token_header: "x-ttyd-token",
            cookie_name: "ttyd_token",
            allow_query_token: yes,
            allowed_origins: [],
            require_origin: yes,
            max_sessions_total: TS_DEFAULT_MAX_SESSIONS,
            max_sessions_per_client: TS_DEFAULT_MAX_PER_CLIENT,
            max_connections_per_client: TS_DEFAULT_MAX_CONNECTIONS_PER_CLIENT,
            max_frame: TS_DEFAULT_MAX_FRAME,
            max_input: TS_DEFAULT_MAX_INPUT,
            max_output: TS_DEFAULT_MAX_OUTPUT,
            max_input_total: 0,
            max_http_header: TS_DEFAULT_MAX_HTTP_HEADER,
            max_http_body: TS_DEFAULT_MAX_HTTP_BODY,
            idle_timeout: TS_DEFAULT_IDLE_TIMEOUT,
            handshake_timeout: TS_DEFAULT_HANDSHAKE_TIMEOUT,
            max_session_lifetime: TS_DEFAULT_MAX_LIFETIME,
            heartbeat_interval: TS_DEFAULT_HEARTBEAT,
            command: "/bin/sh",
            args: ["-l"],
            cols: TS_DEFAULT_COLS,
            rows: TS_DEFAULT_ROWS,
            health_path: "/health",
            ws_path: "/ws",
            max_logs: TS_DEFAULT_MAX_LOGS
        }
    end

    to normalize_path(nop_path, nop_default)
        set nop_value to nop_path
        if not is_text(nop_value) then
            set nop_value to nop_default
        else if trim(nop_value) is "" then
            set nop_value to nop_default
        end
        set nop_value to trim(nop_value)
        if not starts_with(nop_value, "/") then
            set nop_value to "/" + nop_value
        end
        if length(nop_value) > 1 and ends_with(nop_value, "/") then
            set nop_value to TtydText.slice_safe(nop_value, 0, length(nop_value) - 1)
        end
        give back nop_value
    end

    to normalize_options(nom_options)
        import TtydText
        import TtydAuth
        set nom_result to default_options(0)
        if is_record(nom_options) then
            if is_list(nom_options.tokens) or is_record(nom_options.tokens) then
                set nom_result.tokens to nom_options.tokens
            end
            if nom_options.allow_anonymous is yes then
                set nom_result.allow_anonymous to yes
            else if nom_options.allow_anonymous is no then
                set nom_result.allow_anonymous to no
            end
            if is_text(nom_options.token_header) then
                if trim(nom_options.token_header) is not "" then
                    set nom_result.token_header to lowercase(trim(nom_options.token_header))
                end
            end
            if is_text(nom_options.cookie_name) then
                if trim(nom_options.cookie_name) is not "" then
                    set nom_result.cookie_name to trim(nom_options.cookie_name)
                end
            end
            if nom_options.allow_query_token is yes then
                set nom_result.allow_query_token to yes
            else if nom_options.allow_query_token is no then
                set nom_result.allow_query_token to no
            end
            if is_list(nom_options.allowed_origins) then
                set nom_result.allowed_origins to nom_options.allowed_origins
            end
            if nom_options.require_origin is yes then
                set nom_result.require_origin to yes
            else if nom_options.require_origin is no then
                set nom_result.require_origin to no
            end
            if is_number(nom_options.max_sessions_total) then
                set nom_result.max_sessions_total to TtydText.positive_count(nom_options.max_sessions_total, TS_DEFAULT_MAX_SESSIONS)
            end
            if is_number(nom_options.max_sessions_per_client) then
                set nom_result.max_sessions_per_client to TtydText.positive_count(nom_options.max_sessions_per_client, TS_DEFAULT_MAX_PER_CLIENT)
            end
            if is_number(nom_options.max_connections_per_client) then
                set nom_result.max_connections_per_client to TtydText.positive_count(nom_options.max_connections_per_client, TS_DEFAULT_MAX_CONNECTIONS_PER_CLIENT)
            end
            if is_number(nom_options.max_frame) then
                set nom_result.max_frame to TtydText.positive_count(nom_options.max_frame, TS_DEFAULT_MAX_FRAME)
            end
            if is_number(nom_options.max_input) then
                set nom_result.max_input to TtydText.positive_count(nom_options.max_input, TS_DEFAULT_MAX_INPUT)
            end
            if is_number(nom_options.max_output) then
                set nom_result.max_output to TtydText.positive_count(nom_options.max_output, TS_DEFAULT_MAX_OUTPUT)
            end
            if is_number(nom_options.max_input_total) then
                set nom_result.max_input_total to TtydText.non_negative(nom_options.max_input_total, 0)
            end
            if is_number(nom_options.max_http_header) then
                set nom_result.max_http_header to TtydText.positive_count(nom_options.max_http_header, TS_DEFAULT_MAX_HTTP_HEADER)
            end
            if is_number(nom_options.max_http_body) then
                set nom_result.max_http_body to TtydText.non_negative(nom_options.max_http_body, TS_DEFAULT_MAX_HTTP_BODY)
            end
            if is_number(nom_options.idle_timeout) then
                set nom_result.idle_timeout to TtydText.non_negative(nom_options.idle_timeout, TS_DEFAULT_IDLE_TIMEOUT)
            end
            if is_number(nom_options.handshake_timeout) then
                set nom_result.handshake_timeout to TtydText.non_negative(nom_options.handshake_timeout, TS_DEFAULT_HANDSHAKE_TIMEOUT)
            end
            if is_number(nom_options.max_session_lifetime) then
                set nom_result.max_session_lifetime to TtydText.non_negative(nom_options.max_session_lifetime, TS_DEFAULT_MAX_LIFETIME)
            end
            if is_number(nom_options.heartbeat_interval) then
                set nom_result.heartbeat_interval to TtydText.non_negative(nom_options.heartbeat_interval, TS_DEFAULT_HEARTBEAT)
            end
            if is_text(nom_options.command) then
                if trim(nom_options.command) is not "" then
                    set nom_result.command to trim(nom_options.command)
                end
            end
            if is_list(nom_options.args) then
                set nom_result.args to nom_options.args
            end
            if is_number(nom_options.cols) then
                set nom_result.cols to nom_options.cols
            end
            if is_number(nom_options.rows) then
                set nom_result.rows to nom_options.rows
            end
            if is_number(nom_options.max_logs) then
                set nom_result.max_logs to TtydText.positive_count(nom_options.max_logs, TS_DEFAULT_MAX_LOGS)
            end
        end
        set nom_result.health_path to normalize_path(nom_result.health_path, "/health")
        set nom_result.ws_path to normalize_path(nom_result.ws_path, "/ws")
        set nom_result.token_entries to TtydAuth.normalize_tokens(nom_result.tokens)
        give back nom_result
    end

    to empty_stats(est_marker)
        give back {
            requests: 0,
            rejected: 0,
            ws_opened: 0,
            ws_closed: 0,
            frames_in: 0,
            frames_out: 0,
            bytes_in: 0,
            bytes_out: 0,
            sessions_started: 0,
            reaped: 0,
            timeouts: 0,
            auth_failures: 0,
            origin_failures: 0,
            limit_rejections: 0,
            malformed_frames: 0,
            oversized_frames: 0,
            backpressure: 0,
            errors: 0
        }
    end

    to new_server(nsv_options)
        set nsv_config to normalize_options(nsv_options)
        give back {
            options: nsv_config,
            clock: 0,
            started_at: 0,
            next_ws: 1,
            next_session: 1,
            next_pid: 1000,
            sessions: [],
            connections: [],
            clients: [],
            logs: [],
            stats: empty_stats(0),
            shutdown: no,
            max_logs: nsv_config.max_logs
        }
    end

    to bump_stat(bsv_server, bsv_name, bsv_amount)
        set bsv_stats to bsv_server.stats
        if bsv_name is "requests" then
            set bsv_stats.requests to bsv_stats.requests + bsv_amount
        else if bsv_name is "rejected" then
            set bsv_stats.rejected to bsv_stats.rejected + bsv_amount
        else if bsv_name is "ws_opened" then
            set bsv_stats.ws_opened to bsv_stats.ws_opened + bsv_amount
        else if bsv_name is "ws_closed" then
            set bsv_stats.ws_closed to bsv_stats.ws_closed + bsv_amount
        else if bsv_name is "frames_in" then
            set bsv_stats.frames_in to bsv_stats.frames_in + bsv_amount
        else if bsv_name is "frames_out" then
            set bsv_stats.frames_out to bsv_stats.frames_out + bsv_amount
        else if bsv_name is "bytes_in" then
            set bsv_stats.bytes_in to bsv_stats.bytes_in + bsv_amount
        else if bsv_name is "bytes_out" then
            set bsv_stats.bytes_out to bsv_stats.bytes_out + bsv_amount
        else if bsv_name is "sessions_started" then
            set bsv_stats.sessions_started to bsv_stats.sessions_started + bsv_amount
        else if bsv_name is "reaped" then
            set bsv_stats.reaped to bsv_stats.reaped + bsv_amount
        else if bsv_name is "timeouts" then
            set bsv_stats.timeouts to bsv_stats.timeouts + bsv_amount
        else if bsv_name is "auth_failures" then
            set bsv_stats.auth_failures to bsv_stats.auth_failures + bsv_amount
        else if bsv_name is "origin_failures" then
            set bsv_stats.origin_failures to bsv_stats.origin_failures + bsv_amount
        else if bsv_name is "limit_rejections" then
            set bsv_stats.limit_rejections to bsv_stats.limit_rejections + bsv_amount
        else if bsv_name is "malformed_frames" then
            set bsv_stats.malformed_frames to bsv_stats.malformed_frames + bsv_amount
        else if bsv_name is "oversized_frames" then
            set bsv_stats.oversized_frames to bsv_stats.oversized_frames + bsv_amount
        else if bsv_name is "backpressure" then
            set bsv_stats.backpressure to bsv_stats.backpressure + bsv_amount
        else if bsv_name is "errors" then
            set bsv_stats.errors to bsv_stats.errors + bsv_amount
        end
        set bsv_server.stats to bsv_stats
        give back bsv_server
    end

    to find_ws(fww_server, fww_id)
        if not is_record(fww_server) then
            give back nothing
        end
        if not is_list(fww_server.connections) then
            give back nothing
        end
        for each fww_ws in fww_server.connections
            if fww_ws.id is fww_id then
                give back fww_ws
            end
        end
        give back nothing
    end

    to replace_ws(rws_server, rws_ws)
        set rws_out to []
        if is_list(rws_server.connections) then
            for each rws_entry in rws_server.connections
                if rws_entry.id is rws_ws.id then
                    set rws_out to push(rws_out, rws_ws)
                else
                    set rws_out to push(rws_out, rws_entry)
                end
            end
        end
        set rws_server.connections to rws_out
        give back rws_server
    end

    to find_session(fss_server, fss_id)
        if not is_record(fss_server) then
            give back nothing
        end
        if not is_list(fss_server.sessions) then
            give back nothing
        end
        for each fss_session in fss_server.sessions
            if fss_session.id is fss_id then
                give back fss_session
            end
        end
        give back nothing
    end

    to replace_session(rse_server, rse_session)
        set rse_out to []
        if is_list(rse_server.sessions) then
            for each rse_entry in rse_server.sessions
                if rse_entry.id is rse_session.id then
                    set rse_out to push(rse_out, rse_session)
                else
                    set rse_out to push(rse_out, rse_entry)
                end
            end
        end
        set rse_server.sessions to rse_out
        give back rse_server
    end

    to find_client(fcl_server, fcl_key)
        if not is_record(fcl_server) then
            give back nothing
        end
        if not is_list(fcl_server.clients) then
            give back nothing
        end
        for each fcl_client in fcl_server.clients
            if fcl_client.key is fcl_key then
                give back fcl_client
            end
        end
        give back nothing
    end

    to adjust_client(adj_server, adj_key, adj_sessions, adj_connections, adj_now)
        set adj_out to []
        set adj_found to no
        if is_list(adj_server.clients) then
            for each adj_client in adj_server.clients
                if adj_client.key is adj_key then
                    set adj_client.sessions to adj_client.sessions + adj_sessions
                    if adj_client.sessions < 0 then
                        set adj_client.sessions to 0
                    end
                    set adj_client.connections to adj_client.connections + adj_connections
                    if adj_client.connections < 0 then
                        set adj_client.connections to 0
                    end
                    set adj_client.last_seen to adj_now
                    set adj_found to yes
                end
                set adj_out to push(adj_out, adj_client)
            end
        end
        if adj_found is no then
            set adj_sessions_ok to adj_sessions
            if adj_sessions_ok < 0 then
                set adj_sessions_ok to 0
            end
            set adj_connections_ok to adj_connections
            if adj_connections_ok < 0 then
                set adj_connections_ok to 0
            end
            set adj_out to push(adj_out, {
                key: adj_key,
                sessions: adj_sessions_ok,
                connections: adj_connections_ok,
                created_at: adj_now,
                last_seen: adj_now
            })
        end
        set adj_server.clients to adj_out
        give back adj_server
    end

    to client_session_count(csc_server, csc_key)
        set csc_client to find_client(csc_server, csc_key)
        if csc_client is nothing then
            give back 0
        end
        give back csc_client.sessions
    end

    to open_ws_count(owc_server)
        set owc_count to 0
        if is_list(owc_server.connections) then
            for each owc_ws in owc_server.connections
                if owc_ws.state is "open" then
                    set owc_count to owc_count + 1
                end
            end
        end
        give back owc_count
    end

    to open_session_count(osc_server)
        set osc_count to 0
        if is_list(osc_server.sessions) then
            for each osc_session in osc_server.sessions
                if TtydPty.is_open(osc_session) is yes then
                    set osc_count to osc_count + 1
                end
            end
        end
        give back osc_count
    end

    to send_frame(sfr_server, sfr_id, sfr_bytes)
        set sfr_ws to find_ws(sfr_server, sfr_id)
        if sfr_ws is nothing then
            give back sfr_server
        end
        if not is_list(sfr_bytes) then
            give back sfr_server
        end
        set sfr_ws.outbox to push(sfr_ws.outbox, sfr_bytes)
        set sfr_ws.outbox_bytes to sfr_ws.outbox_bytes + length(sfr_bytes)
        set sfr_ws.frames_out to sfr_ws.frames_out + 1
        set sfr_server to replace_ws(sfr_server, sfr_ws)
        set sfr_server to bump_stat(sfr_server, "frames_out", 1)
        set sfr_server to bump_stat(sfr_server, "bytes_out", length(sfr_bytes))
        give back sfr_server
    end

    to send_text(stx_server, stx_id, stx_prefix, stx_text)
        set stx_payload to to_text(stx_prefix) + to_text(stx_text)
        set stx_frame to TtydWs.encode_frame(1, stx_payload, nothing)
        give back send_frame(stx_server, stx_id, stx_frame)
    end

    to send_control(sct_server, sct_id, sct_value)
        give back send_text(sct_server, sct_id, "2", json.stringify(sct_value))
    end

    to send_exit(sex_server, sex_id, sex_code, sex_reason)
        give back send_text(sex_server, sex_id, "1", json.stringify({type: "exit", code: sex_code, reason: to_text(sex_reason)}))
    end

    to send_pty_output(spo_server, spo_id, spo_text)
        give back send_text(spo_server, spo_id, "0", spo_text)
    end

    to send_pong(spg_server, spg_id, spg_text)
        give back send_text(spg_server, spg_id, "3", spg_text)
    end

    to close_connection_id(ccn_server, ccn_id, ccn_code, ccn_reason, ccn_now)
        set ccn_ws to find_ws(ccn_server, ccn_id)
        if ccn_ws is nothing then
            give back ccn_server
        end
        if ccn_ws.close_sent is no then
            set ccn_server to send_frame(ccn_server, ccn_id, TtydWs.encode_close(ccn_code, ccn_reason))
            set ccn_ws to find_ws(ccn_server, ccn_id)
            set ccn_ws.close_sent to yes
            set ccn_ws.close_code to ccn_code
            set ccn_ws.close_reason to ccn_reason
            set ccn_server to replace_ws(ccn_server, ccn_ws)
        end
        set ccn_ws to find_ws(ccn_server, ccn_id)
        if ccn_ws.state is not "closed" then
            set ccn_ws.state to "closed"
            set ccn_ws.closed_at to ccn_now
            set ccn_server to replace_ws(ccn_server, ccn_ws)
            set ccn_server to adjust_client(ccn_server, ccn_ws.client_key, 0, -1, ccn_now)
            set ccn_server to bump_stat(ccn_server, "ws_closed", 1)
        end
        give back ccn_server
    end

    to mark_ws_activity(mwa_server, mwa_id, mwa_now)
        set mwa_ws to find_ws(mwa_server, mwa_id)
        if mwa_ws is nothing then
            give back mwa_server
        end
        set mwa_ws.last_activity to mwa_now
        set mwa_server to replace_ws(mwa_server, mwa_ws)
        give back mwa_server
    end

    to error_response(erp_status, erp_message, erp_headers)
        set erp_out to TtydHttp.text_response(erp_status, erp_message, "")
        if is_list(erp_headers) then
            for each erp_header in erp_headers
                set erp_out.headers to TtydText.header_set(erp_out.headers, erp_header.name, erp_header.value)
            end
        end
        give back erp_out
    end

    to health(hlt_server)
        set hlt_stats to hlt_server.stats
        set hlt_status to "ok"
        if hlt_server.shutdown is yes then
            set hlt_status to "shutting_down"
        end
        give back {
            status: hlt_status,
            server: TS_SERVER_NAME,
            version: TS_SERVER_VERSION,
            uptime: hlt_server.clock - hlt_server.started_at,
            sessions: open_session_count(hlt_server),
            connections: open_ws_count(hlt_server),
            clients: length(hlt_server.clients),
            limits: {
                max_sessions_total: hlt_server.options.max_sessions_total,
                max_sessions_per_client: hlt_server.options.max_sessions_per_client,
                max_frame: hlt_server.options.max_frame,
                max_input: hlt_server.options.max_input,
                max_output: hlt_server.options.max_output,
                idle_timeout: hlt_server.options.idle_timeout,
                max_session_lifetime: hlt_server.options.max_session_lifetime
            },
            stats: hlt_stats
        }
    end

    to health_response(hrp_server, hrp_method)
        set hrp_response to TtydHttp.json_response(200, health(hrp_server))
        set hrp_response.headers to TtydText.header_set(hrp_response.headers, "Cache-Control", "no-store")
        set hrp_response.headers to TtydText.header_set(hrp_response.headers, "Pragma", "no-cache")
        give back hrp_response
    end

    to index_response(irp_method)
        set irp_response to TtydHttp.text_response(200, TtydHttp.index_page(TS_SERVER_NAME, TS_SERVER_VERSION), TtydHttp.HT_HTML_TYPE)
        set irp_response.headers to TtydText.header_set(irp_response.headers, "Cache-Control", "no-store")
        give back irp_response
    end

    to start_ws(hwr_server, hwr_connection, hwr_request, hwr_auth)
        import TtydText
        import TtydWs
        import TtydPty
        import TtydLog
        set hwr_handshake to TtydWs.validate_handshake(hwr_request)
        if hwr_handshake.ok is no then
            set hwr_server to bump_stat(hwr_server, "rejected", 1)
            set hwr_server to TtydLog.append(hwr_server, "warn", "ws_rejected", {status: hwr_handshake.status, reason: hwr_handshake.message})
            set hwr_text to TtydHttp.serialize_response(hwr_handshake.response, hwr_request.method)
            give back {ok: no, server: hwr_server, connection: hwr_connection, response: hwr_text, status: hwr_handshake.status, ws: nothing, session: nothing, message: hwr_handshake.message}
        end
        set hwr_key to TtydAuth.client_key(hwr_request, hwr_connection, hwr_auth)
        set hwr_total to open_session_count(hwr_server)
        if hwr_total >= hwr_server.options.max_sessions_total then
            set hwr_server to bump_stat(hwr_server, "limit_rejections", 1)
            set hwr_server to bump_stat(hwr_server, "rejected", 1)
            set hwr_server to TtydLog.append(hwr_server, "warn", "ws_rejected", {status: 429, reason: "total session limit", client: hwr_key})
            set hwr_resp to error_response(429, "Too Many Requests\n", [{name: "Retry-After", value: "1"}])
            give back {ok: no, server: hwr_server, connection: hwr_connection, response: TtydHttp.serialize_response(hwr_resp, hwr_request.method), status: 429, ws: nothing, session: nothing, message: "total session limit reached"}
        end
        set hwr_client_count to client_session_count(hwr_server, hwr_key)
        if hwr_client_count >= hwr_server.options.max_sessions_per_client then
            set hwr_server to bump_stat(hwr_server, "limit_rejections", 1)
            set hwr_server to bump_stat(hwr_server, "rejected", 1)
            set hwr_server to TtydLog.append(hwr_server, "warn", "ws_rejected", {status: 429, reason: "client session limit", client: hwr_key})
            set hwr_resp to error_response(429, "Too Many Requests\n", [{name: "Retry-After", value: "1"}])
            give back {ok: no, server: hwr_server, connection: hwr_connection, response: TtydHttp.serialize_response(hwr_resp, hwr_request.method), status: 429, ws: nothing, session: nothing, message: "client session limit reached"}
        end
        set hwr_client to find_client(hwr_server, hwr_key)
        set hwr_connections to 0
        if hwr_client is not nothing then
            set hwr_connections to hwr_client.connections
        end
        if hwr_connections >= hwr_server.options.max_connections_per_client then
            set hwr_server to bump_stat(hwr_server, "limit_rejections", 1)
            set hwr_server to bump_stat(hwr_server, "rejected", 1)
            set hwr_server to TtydLog.append(hwr_server, "warn", "ws_rejected", {status: 429, reason: "client connection limit", client: hwr_key})
            set hwr_resp to error_response(429, "Too Many Requests\n", [{name: "Retry-After", value: "1"}])
            give back {ok: no, server: hwr_server, connection: hwr_connection, response: TtydHttp.serialize_response(hwr_resp, hwr_request.method), status: 429, ws: nothing, session: nothing, message: "client connection limit reached"}
        end
        set hwr_ws_id to hwr_server.next_ws
        set hwr_session_id to hwr_server.next_session
        set hwr_pid to hwr_server.next_pid
        set hwr_session to TtydPty.new_session(hwr_session_id, hwr_pid, hwr_ws_id, hwr_key, hwr_server.options)
        set hwr_session.created_at to hwr_server.clock
        set hwr_session.last_activity to hwr_server.clock
        set hwr_ws to {
            id: hwr_ws_id,
            session_id: hwr_session_id,
            client_key: hwr_key,
            state: "open",
            created_at: hwr_server.clock,
            last_activity: hwr_server.clock,
            last_ping: hwr_server.clock,
            last_pong: hwr_server.clock,
            closed_at: nothing,
            origin: TtydText.header_get(hwr_request.headers, "origin"),
            token_hash: hwr_auth.token_hash,
            token_source: hwr_auth.source,
            inbox: [],
            frag_opcode: nothing,
            frag_payload: [],
            frag_bytes: 0,
            outbox: [],
            outbox_bytes: 0,
            close_sent: no,
            close_code: 0,
            close_reason: "",
            frames_in: 0,
            frames_out: 0,
            bytes_in: 0,
            bytes_out: 0
        }
        set hwr_server.connections to push(hwr_server.connections, hwr_ws)
        set hwr_server.sessions to push(hwr_server.sessions, hwr_session)
        set hwr_server.next_ws to hwr_ws_id + 1
        set hwr_server.next_session to hwr_session_id + 1
        set hwr_server.next_pid to hwr_pid + 1
        set hwr_server to adjust_client(hwr_server, hwr_key, 1, 1, hwr_server.clock)
        set hwr_server to bump_stat(hwr_server, "ws_opened", 1)
        set hwr_server to bump_stat(hwr_server, "sessions_started", 1)
        set hwr_server to TtydLog.append(hwr_server, "info", "ws_open", {ws: hwr_ws_id, session: hwr_session_id, pid: hwr_pid, client: hwr_key, origin: hwr_ws.origin, auth: hwr_auth.source})
        set hwr_text to TtydHttp.serialize_response(hwr_handshake.response, hwr_request.method)
        give back {ok: yes, server: hwr_server, connection: hwr_connection, response: hwr_text, status: 101, ws: hwr_ws, session: hwr_session, message: ""}
    end

    to handle_ws_request(hwr_server, hwr_connection, hwr_request)
        import TtydText
        import TtydAuth
        import TtydLog
        if uppercase(hwr_request.method) is not "GET" then
            set hwr_server to bump_stat(hwr_server, "rejected", 1)
            set hwr_resp to error_response(405, "Method Not Allowed\n", [{name: "Allow", value: "GET"}])
            give back {ok: no, server: hwr_server, connection: hwr_connection, response: TtydHttp.serialize_response(hwr_resp, hwr_request.method), status: 405, ws: nothing, session: nothing, message: "WebSocket endpoint requires GET"}
        end
        set hwr_origin to TtydAuth.check_origin(hwr_request, hwr_server.options)
        if hwr_origin.ok is no then
            set hwr_server to bump_stat(hwr_server, "origin_failures", 1)
            set hwr_server to bump_stat(hwr_server, "rejected", 1)
            set hwr_server to TtydLog.append(hwr_server, "warn", "ws_rejected", {status: hwr_origin.status, reason: hwr_origin.message, origin: hwr_origin.origin})
            set hwr_resp to error_response(403, "Forbidden\n", [{name: "Vary", value: "Origin"}])
            give back {ok: no, server: hwr_server, connection: hwr_connection, response: TtydHttp.serialize_response(hwr_resp, hwr_request.method), status: 403, ws: nothing, session: nothing, message: hwr_origin.message}
        end
        set hwr_auth to TtydAuth.authenticate(hwr_request, hwr_server.options)
        if hwr_auth.ok is no then
            set hwr_server to bump_stat(hwr_server, "auth_failures", 1)
            set hwr_server to bump_stat(hwr_server, "rejected", 1)
            set hwr_server to TtydLog.append(hwr_server, "warn", "ws_rejected", {status: 401, reason: hwr_auth.message, source: hwr_auth.source})
            set hwr_resp to error_response(401, "Unauthorized\n", [{name: "WWW-Authenticate", value: "Bearer realm=\"ttyd\""}])
            give back {ok: no, server: hwr_server, connection: hwr_connection, response: TtydHttp.serialize_response(hwr_resp, hwr_request.method), status: 401, ws: nothing, session: nothing, message: hwr_auth.message}
        end
        give back start_ws(hwr_server, hwr_connection, hwr_request, hwr_auth)
    end

    to handle_http(hhp_server, hhp_connection, hhp_raw)
        import TtydText
        import TtydHttp
        import TtydLog
        set hhp_conn to hhp_connection
        if not is_record(hhp_conn) then
            set hhp_conn to {id: 0, client_id: "", peer: ""}
        end
        set hhp_parsed to TtydHttp.parse_request(hhp_raw, hhp_server.options.max_http_header, hhp_server.options.max_http_body)
        set hhp_server to bump_stat(hhp_server, "requests", 1)
        if hhp_parsed.ok is no then
            if hhp_parsed.need_more is yes then
                give back {ok: no, server: hhp_server, connection: hhp_conn, response: "", status: 0, need_more: yes, ws: nothing, session: nothing, message: hhp_parsed.message}
            end
            set hhp_status to hhp_parsed.status
            if not is_number(hhp_status) or hhp_status < 400 then
                set hhp_status to 400
            end
            set hhp_server to bump_stat(hhp_server, "rejected", 1)
            set hhp_server to TtydLog.append(hhp_server, "warn", "request_rejected", {status: hhp_status, reason: hhp_parsed.message, client: hhp_conn.client_id})
            set hhp_resp to error_response(hhp_status, TtydHttp.reason_phrase(hhp_status) + "\n", [])
            give back {
                ok: no,
                server: hhp_server,
                connection: hhp_conn,
                response: TtydHttp.serialize_response(hhp_resp, "GET"),
                status: hhp_status,
                need_more: no,
                ws: nothing,
                session: nothing,
                message: hhp_parsed.message
            }
        end
        set hhp_request to hhp_parsed.request
        set hhp_path to hhp_request.path
        if not is_text(hhp_path) or hhp_path is "" then
            set hhp_path to "/"
        end
        set hhp_method to hhp_request.method
        if hhp_path is hhp_server.options.health_path or hhp_path is "/health" or hhp_path is "/healthz" then
            if hhp_method is "GET" or hhp_method is "HEAD" then
                set hhp_resp to health_response(hhp_server, hhp_method)
                give back {
                    ok: yes,
                    server: hhp_server,
                    connection: hhp_conn,
                    response: TtydHttp.serialize_response(hhp_resp, hhp_method),
                    status: 200,
                    need_more: no,
                    ws: nothing,
                    session: nothing,
                    message: ""
                }
            end
            set hhp_resp to error_response(405, "Method Not Allowed\n", [{name: "Allow", value: "GET, HEAD"}])
            give back {ok: no, server: hhp_server, connection: hhp_conn, response: TtydHttp.serialize_response(hhp_resp, hhp_method), status: 405, need_more: no, ws: nothing, session: nothing, message: "health endpoint requires GET or HEAD"}
        end
        if hhp_path is hhp_server.options.ws_path or hhp_path is "/ws" then
            set hhp_upgrade to handle_ws_request(hhp_server, hhp_conn, hhp_request)
            set hhp_upgrade.need_more to no
            give back hhp_upgrade
        end
        if hhp_path is "/" or hhp_path is "/index.html" then
            if hhp_method is "GET" or hhp_method is "HEAD" then
                set hhp_resp to index_response(hhp_method)
                give back {ok: yes, server: hhp_server, connection: hhp_conn, response: TtydHttp.serialize_response(hhp_resp, hhp_method), status: 200, need_more: no, ws: nothing, session: nothing, message: ""}
            end
            set hhp_resp to error_response(405, "Method Not Allowed\n", [{name: "Allow", value: "GET, HEAD"}])
            give back {ok: no, server: hhp_server, connection: hhp_conn, response: TtydHttp.serialize_response(hhp_resp, hhp_method), status: 405, need_more: no, ws: nothing, session: nothing, message: "index requires GET or HEAD"}
        end
        set hhp_resp to error_response(404, "Not Found\n", [])
        give back {ok: no, server: hhp_server, connection: hhp_conn, response: TtydHttp.serialize_response(hhp_resp, hhp_method), status: 404, need_more: no, ws: nothing, session: nothing, message: "path not found"}
    end

    to protocol_error(per_server, per_id, per_message, per_now)
        import TtydLog
        set per_server to bump_stat(per_server, "malformed_frames", 1)
        set per_server to bump_stat(per_server, "errors", 1)
        set per_server to TtydLog.append(per_server, "warn", "ws_protocol_error", {ws: per_id, reason: per_message})
        set per_server to close_connection_id(per_server, per_id, 1002, per_message, per_now)
        give back {ok: no, server: per_server, closed: yes, message: per_message}
    end

    to oversized_error(ove_server, ove_id, ove_message, ove_now)
        import TtydLog
        set ove_server to bump_stat(ove_server, "oversized_frames", 1)
        set ove_server to bump_stat(ove_server, "errors", 1)
        set ove_server to TtydLog.append(ove_server, "warn", "ws_oversized_frame", {ws: ove_id, reason: ove_message})
        set ove_server to close_connection_id(ove_server, ove_id, 1009, ove_message, ove_now)
        give back {ok: no, server: ove_server, closed: yes, message: ove_message}
    end

    to dispatch_message(dms_server, dms_id, dms_opcode, dms_payload, dms_now)
        import TtydText
        import TtydPty
        import TtydLog
        set dms_ws to find_ws(dms_server, dms_id)
        if dms_ws is nothing then
            give back {ok: no, server: dms_server, closed: no, message: "unknown connection"}
        end
        set dms_session to find_session(dms_server, dms_ws.session_id)
        if dms_session is nothing then
            set dms_server to close_connection_id(dms_server, dms_id, 1011, "session missing", dms_now)
            give back {ok: no, server: dms_server, closed: yes, message: "session missing"}
        end
        set dms_mode to "input"
        set dms_data to dms_payload
        if dms_opcode is 1 then
            set dms_text to nothing
            try
                set dms_text to bytes_text(dms_payload)
            catch error
                set dms_text to nothing
            end
            if dms_text is nothing then
                set dms_server to send_control(dms_server, dms_id, {type: "error", code: "invalid_utf8", message: "text frame is not valid UTF-8"})
                set dms_server to bump_stat(dms_server, "errors", 1)
                set dms_server to mark_ws_activity(dms_server, dms_id, dms_now)
                give back {ok: no, server: dms_server, closed: no, message: "text frame is not valid UTF-8"}
            end
            if dms_text is "" then
                set dms_server to mark_ws_activity(dms_server, dms_id, dms_now)
                give back {ok: yes, server: dms_server, closed: no, message: ""}
            end
            set dms_first to TtydText.char_at(dms_text, 0)
            if dms_first is "1" then
                set dms_resize_text to TtydText.slice_safe(dms_text, 1, length(dms_text) - 1)
                set dms_parsed to nothing
                try
                    set dms_parsed to json.parse(dms_resize_text)
                catch error
                    set dms_parsed to nothing
                end
                if not is_record(dms_parsed) then
                    set dms_server to send_control(dms_server, dms_id, {type: "error", code: "invalid_resize", message: "resize payload must be a JSON object"})
                    set dms_server to mark_ws_activity(dms_server, dms_id, dms_now)
                    give back {ok: no, server: dms_server, closed: no, message: "invalid resize payload"}
                end
                set dms_cols to dms_parsed.columns
                set dms_rows to dms_parsed.rows
                if not is_number(dms_cols) and is_number(dms_parsed.cols) then
                    set dms_cols to dms_parsed.cols
                end
                if not is_number(dms_rows) and is_number(dms_parsed.rows_count) then
                    set dms_rows to dms_parsed.rows_count
                end
                set dms_resized to TtydPty.resize(dms_session, dms_cols, dms_rows, dms_now)
                if dms_resized.ok is yes then
                    set dms_server to replace_session(dms_server, dms_resized.session)
                    set dms_server to send_control(dms_server, dms_id, {type: "resize", columns: dms_resized.session.cols, rows: dms_resized.session.rows})
                    set dms_server to mark_ws_activity(dms_server, dms_id, dms_now)
                    give back {ok: yes, server: dms_server, closed: no, message: ""}
                end
                set dms_server to send_control(dms_server, dms_id, {type: "error", code: "invalid_resize", message: dms_resized.message})
                set dms_server to mark_ws_activity(dms_server, dms_id, dms_now)
                give back {ok: no, server: dms_server, closed: no, message: dms_resized.message}
            end
            if dms_first is "2" then
                set dms_ping_text to TtydText.slice_safe(dms_text, 1, length(dms_text) - 1)
                set dms_server to send_pong(dms_server, dms_id, dms_ping_text)
                set dms_server to mark_ws_activity(dms_server, dms_id, dms_now)
                give back {ok: yes, server: dms_server, closed: no, message: ""}
            end
            if dms_first is "3" then
                set dms_server to mark_ws_activity(dms_server, dms_id, dms_now)
                give back {ok: yes, server: dms_server, closed: no, message: ""}
            end
            if dms_first is "0" then
                set dms_data to TtydText.slice_safe(dms_text, 1, length(dms_text) - 1)
            else
                set dms_data to dms_text
            end
        end
        set dms_written to TtydPty.write_input(dms_session, dms_data, dms_now)
        if dms_written.ok is no then
            if dms_written.blocked is yes then
                set dms_drain to TtydPty.take_output(dms_written.session)
                set dms_server to replace_session(dms_server, dms_drain.session)
                if dms_drain.output is not "" then
                    set dms_server to send_pty_output(dms_server, dms_id, dms_drain.output)
                end
                set dms_server to bump_stat(dms_server, "backpressure", 1)
                set dms_server to send_control(dms_server, dms_id, {type: "backpressure", message: dms_written.message})
                set dms_server to mark_ws_activity(dms_server, dms_id, dms_now)
                give back {ok: no, server: dms_server, closed: no, message: dms_written.message}
            end
            set dms_server to send_control(dms_server, dms_id, {type: "error", code: "pty", message: dms_written.message})
            set dms_server to bump_stat(dms_server, "errors", 1)
            set dms_server to close_connection_id(dms_server, dms_id, 1008, dms_written.message, dms_now)
            give back {ok: no, server: dms_server, closed: yes, message: dms_written.message}
        end
        set dms_drain to TtydPty.take_output(dms_written.session)
        set dms_server to replace_session(dms_server, dms_drain.session)
        if dms_drain.output is not "" then
            set dms_server to send_pty_output(dms_server, dms_id, dms_drain.output)
        end
        if dms_written.exited is yes then
            set dms_server to send_exit(dms_server, dms_id, dms_written.session.exit_code, dms_written.session.exit_reason)
            set dms_server to TtydLog.append(dms_server, "info", "session_exit", {ws: dms_id, session: dms_written.session.id, pid: dms_written.session.pid, code: dms_written.session.exit_code})
            set dms_server to close_connection_id(dms_server, dms_id, 1000, "session ended", dms_now)
            give back {ok: yes, server: dms_server, closed: yes, message: ""}
        end
        set dms_server to mark_ws_activity(dms_server, dms_id, dms_now)
        give back {ok: yes, server: dms_server, closed: no, message: ""}
    end

    to process_frame(pcf_server, pcf_id, pcf_frame, pcf_now)
        import TtydWs
        set pcf_ws to find_ws(pcf_server, pcf_id)
        if pcf_ws is nothing then
            give back {ok: no, server: pcf_server, closed: no, message: "unknown connection"}
        end
        if pcf_ws.state is "closed" then
            give back {ok: no, server: pcf_server, closed: yes, message: "connection is closed"}
        end
        set pcf_opcode to pcf_frame.opcode
        set pcf_payload to TtydWs.frame_payload_bytes(pcf_frame)
        if pcf_opcode is 8 then
            set pcf_code to 1000
            if length(pcf_payload) >= 2 then
                set pcf_code to pcf_payload[0] * 256 + pcf_payload[1]
            end
            set pcf_server to close_connection_id(pcf_server, pcf_id, pcf_code, "peer closed", pcf_now)
            give back {ok: yes, server: pcf_server, closed: yes, message: ""}
        end
        if pcf_opcode is 9 then
            set pcf_server to send_frame(pcf_server, pcf_id, TtydWs.encode_pong(pcf_payload))
            set pcf_server to mark_ws_activity(pcf_server, pcf_id, pcf_now)
            give back {ok: yes, server: pcf_server, closed: no, message: ""}
        end
        if pcf_opcode is 10 then
            set pcf_server to mark_ws_activity(pcf_server, pcf_id, pcf_now)
            give back {ok: yes, server: pcf_server, closed: no, message: ""}
        end
        if pcf_opcode is 0 then
            if pcf_ws.frag_opcode is nothing then
                give back protocol_error(pcf_server, pcf_id, "unexpected continuation frame", pcf_now)
            end
            set pcf_ws.frag_payload to TtydText.list_concat(pcf_ws.frag_payload, pcf_payload)
            set pcf_ws.frag_bytes to pcf_ws.frag_bytes + length(pcf_payload)
            if pcf_ws.frag_bytes > pcf_server.options.max_frame then
                give back oversized_error(pcf_server, pcf_id, "fragmented message too large", pcf_now)
            end
            if pcf_frame.fin is yes then
                set pcf_full_opcode to pcf_ws.frag_opcode
                set pcf_full_payload to pcf_ws.frag_payload
                set pcf_ws.frag_opcode to nothing
                set pcf_ws.frag_payload to []
                set pcf_ws.frag_bytes to 0
                set pcf_server to replace_ws(pcf_server, pcf_ws)
                give back dispatch_message(pcf_server, pcf_id, pcf_full_opcode, pcf_full_payload, pcf_now)
            end
            set pcf_server to replace_ws(pcf_server, pcf_ws)
            give back {ok: yes, server: pcf_server, closed: no, message: ""}
        end
        if pcf_opcode is 1 or pcf_opcode is 2 then
            if pcf_ws.frag_opcode is not nothing then
                give back protocol_error(pcf_server, pcf_id, "new data frame during fragmented message", pcf_now)
            end
            if pcf_frame.fin is no then
                set pcf_ws.frag_opcode to pcf_opcode
                set pcf_ws.frag_payload to pcf_payload
                set pcf_ws.frag_bytes to length(pcf_payload)
                set pcf_server to replace_ws(pcf_server, pcf_ws)
                give back {ok: yes, server: pcf_server, closed: no, message: ""}
            end
            give back dispatch_message(pcf_server, pcf_id, pcf_opcode, pcf_payload, pcf_now)
        end
        give back protocol_error(pcf_server, pcf_id, "unsupported opcode", pcf_now)
    end

    to feed_ws(ffw_server, ffw_id, ffw_data)
        import TtydText
        import TtydWs
        import TtydLog
        set ffw_ws to find_ws(ffw_server, ffw_id)
        if ffw_ws is nothing then
            give back {ok: no, server: ffw_server, ws: nothing, frames: [], errors: ["unknown connection"], closed: no, message: "unknown connection"}
        end
        if ffw_ws.state is "closed" then
            give back {ok: no, server: ffw_server, ws: ffw_ws, frames: [], errors: ["connection is closed"], closed: yes, message: "connection is closed"}
        end
        set ffw_bytes to []
        if is_text(ffw_data) then
            set ffw_bytes to bytes_from_text(ffw_data)
        else if is_list(ffw_data) then
            set ffw_bytes to ffw_data
        else
            give back {ok: no, server: ffw_server, ws: ffw_ws, frames: [], errors: ["data must be text or bytes"], closed: no, message: "data must be text or bytes"}
        end
        set ffw_inbox to TtydText.list_concat(ffw_ws.inbox, ffw_bytes)
        set ffw_ws.inbox to ffw_inbox
        set ffw_ws.bytes_in to ffw_ws.bytes_in + length(ffw_bytes)
        set ffw_server to replace_ws(ffw_server, ffw_ws)
        set ffw_server to bump_stat(ffw_server, "bytes_in", length(ffw_bytes))
        if length(ffw_inbox) > ffw_server.options.max_input then
            set ffw_ws to find_ws(ffw_server, ffw_id)
            set ffw_ws.inbox to []
            set ffw_server to replace_ws(ffw_server, ffw_ws)
            set ffw_result to oversized_error(ffw_server, ffw_id, "input buffer limit exceeded", ffw_server.clock)
            give back {ok: no, server: ffw_result.server, ws: find_ws(ffw_result.server, ffw_id), frames: [], errors: [ffw_result.message], closed: yes, message: ffw_result.message}
        end
        set ffw_frames to []
        set ffw_errors to []
        set ffw_closed to no
        set ffw_message to ""
        while length(ffw_inbox) > 0
            set ffw_ws to find_ws(ffw_server, ffw_id)
            if ffw_ws is nothing then
                set ffw_closed to yes
                set ffw_inbox to []
                break
            end
            if ffw_ws.state is "closed" then
                set ffw_closed to yes
                set ffw_inbox to []
                break
            end
            set ffw_parsed to TtydWs.parse_frame(ffw_inbox, ffw_server.options.max_frame)
            if ffw_parsed.need_more is yes then
                break
            end
            if ffw_parsed.ok is no then
                set ffw_errors to push(ffw_errors, ffw_parsed.message)
                set ffw_message to ffw_parsed.message
                if ffw_parsed.message is "payload too large" then
                    set ffw_result to oversized_error(ffw_server, ffw_id, ffw_parsed.message, ffw_server.clock)
                else
                    set ffw_result to protocol_error(ffw_server, ffw_id, ffw_parsed.message, ffw_server.clock)
                end
                set ffw_server to ffw_result.server
                set ffw_closed to yes
                set ffw_inbox to []
                break
            end
            set ffw_frame to ffw_parsed.frame
            if ffw_frame.masked is no then
                set ffw_errors to push(ffw_errors, "client frames must be masked")
                set ffw_message to "client frames must be masked"
                set ffw_result to protocol_error(ffw_server, ffw_id, "client frames must be masked", ffw_server.clock)
                set ffw_server to ffw_result.server
                set ffw_closed to yes
                set ffw_inbox to []
                break
            end
            set ffw_consumed to ffw_parsed.consumed
            if ffw_consumed <= 0 then
                break
            end
            set ffw_inbox to skip(ffw_inbox, ffw_consumed)
            set ffw_frames to push(ffw_frames, ffw_frame)
            set ffw_server to bump_stat(ffw_server, "frames_in", 1)
            set ffw_proc to process_frame(ffw_server, ffw_id, ffw_frame, ffw_server.clock)
            set ffw_server to ffw_proc.server
            if ffw_proc.ok is no then
                set ffw_errors to push(ffw_errors, ffw_proc.message)
                set ffw_message to ffw_proc.message
            end
            if ffw_proc.closed is yes then
                set ffw_closed to yes
                set ffw_inbox to []
                break
            end
        end
        set ffw_ws to find_ws(ffw_server, ffw_id)
        if ffw_ws is not nothing then
            if ffw_ws.state is "closed" then
                set ffw_ws.inbox to []
            else
                set ffw_ws.inbox to ffw_inbox
            end
            set ffw_server to replace_ws(ffw_server, ffw_ws)
        end
        give back {ok: length(ffw_errors) is 0, server: ffw_server, ws: find_ws(ffw_server, ffw_id), frames: ffw_frames, errors: ffw_errors, closed: ffw_closed, message: ffw_message}
    end

    to tick(tik_server, tik_seconds)
        import TtydPty
        import TtydWs
        import TtydLog
        set tik_delta to tik_seconds
        if not is_number(tik_delta) or tik_delta < 0 then
            set tik_delta to 0
        end
        set tik_server.clock to tik_server.clock + tik_delta
        set tik_closed to 0
        set tik_ids to []
        if is_list(tik_server.connections) then
            for each tik_ws in tik_server.connections
                set tik_ids to push(tik_ids, tik_ws.id)
            end
        end
        for each tik_id in tik_ids
            set tik_ws to find_ws(tik_server, tik_id)
            if tik_ws is not nothing and tik_ws.state is "open" then
                set tik_session to find_session(tik_server, tik_ws.session_id)
                if tik_session is nothing then
                    set tik_server to close_connection_id(tik_server, tik_id, 1011, "session missing", tik_server.clock)
                    set tik_closed to tik_closed + 1
                else if tik_session.process_state is "exited" then
                    set tik_server to send_exit(tik_server, tik_id, tik_session.exit_code, tik_session.exit_reason)
                    set tik_server to TtydLog.append(tik_server, "info", "session_exit", {ws: tik_id, session: tik_session.id, pid: tik_session.pid, code: tik_session.exit_code})
                    set tik_server to close_connection_id(tik_server, tik_id, 1000, "session ended", tik_server.clock)
                    set tik_closed to tik_closed + 1
                else if TtydPty.is_expired(tik_session, tik_server.clock, tik_server.options.max_session_lifetime) is yes then
                    set tik_killed to TtydPty.kill(tik_session, "session lifetime exceeded", tik_server.clock)
                    set tik_server to replace_session(tik_server, tik_killed.session)
                    set tik_server to send_exit(tik_server, tik_id, 124, "session lifetime exceeded")
                    set tik_server to bump_stat(tik_server, "timeouts", 1)
                    set tik_server to TtydLog.append(tik_server, "warn", "ws_timeout", {ws: tik_id, session: tik_session.id, reason: "session lifetime exceeded"})
                    set tik_server to close_connection_id(tik_server, tik_id, 1001, "session lifetime exceeded", tik_server.clock)
                    set tik_closed to tik_closed + 1
                else if TtydPty.is_idle(tik_session, tik_server.clock, tik_server.options.idle_timeout) is yes then
                    set tik_killed to TtydPty.kill(tik_session, "idle timeout", tik_server.clock)
                    set tik_server to replace_session(tik_server, tik_killed.session)
                    set tik_server to send_exit(tik_server, tik_id, 124, "idle timeout")
                    set tik_server to bump_stat(tik_server, "timeouts", 1)
                    set tik_server to TtydLog.append(tik_server, "warn", "ws_idle_timeout", {ws: tik_id, session: tik_session.id, reason: "idle timeout"})
                    set tik_server to close_connection_id(tik_server, tik_id, 1001, "idle timeout", tik_server.clock)
                    set tik_closed to tik_closed + 1
                else if tik_server.options.heartbeat_interval > 0 and tik_server.clock - tik_ws.last_ping >= tik_server.options.heartbeat_interval then
                    set tik_server to send_frame(tik_server, tik_id, TtydWs.encode_ping("ttyd"))
                    set tik_ws to find_ws(tik_server, tik_id)
                    if tik_ws is not nothing then
                        set tik_ws.last_ping to tik_server.clock
                        set tik_server to replace_ws(tik_server, tik_ws)
                    end
                end
            end
        end
        set tik_reap to TtydPty.reap(tik_server.sessions, tik_server.clock)
        set tik_server.sessions to tik_reap.sessions
        for each tik_reaped in tik_reap.reaped
            set tik_server to adjust_client(tik_server, tik_reaped.client_key, -1, 0, tik_server.clock)
            set tik_server to bump_stat(tik_server, "reaped", 1)
            set tik_server to TtydLog.append(tik_server, "info", "session_reaped", {session: tik_reaped.id, pid: tik_reaped.pid, code: tik_reaped.exit_code, reason: tik_reaped.exit_reason})
        end
        give back {ok: yes, server: tik_server, closed: tik_closed, reaped: tik_reap.count, message: ""}
    end

    to drain_ws(dws_server, dws_id)
        set dws_ws to find_ws(dws_server, dws_id)
        if dws_ws is nothing then
            give back {ok: no, server: dws_server, ws: nothing, chunks: [], text: "", message: "unknown connection"}
        end
        set dws_chunks to dws_ws.outbox
        set dws_all to []
        for each dws_chunk in dws_chunks
            if is_list(dws_chunk) then
                for each dws_byte in dws_chunk
                    set dws_all to push(dws_all, dws_byte)
                end
            end
        end
        set dws_ws.outbox to []
        set dws_ws.outbox_bytes to 0
        set dws_server to replace_ws(dws_server, dws_ws)
        set dws_text to ""
        try
            set dws_text to bytes_text(dws_all)
        catch error
            set dws_text to ""
        end
        give back {ok: yes, server: dws_server, ws: find_ws(dws_server, dws_id), chunks: dws_chunks, text: dws_text, message: ""}
    end

    to session_statuses(ses_server)
        set ses_out to []
        if is_list(ses_server.sessions) then
            for each ses_session in ses_server.sessions
                set ses_out to push(ses_out, TtydPty.session_status(ses_session))
            end
        end
        give back ses_out
    end

    to server_status(sst_server)
        give back {
            health: health(sst_server),
            sessions: session_statuses(sst_server),
            connections: open_ws_count(sst_server),
            clients: length(sst_server.clients),
            logs: sst_server.logs
        }
    end
end
