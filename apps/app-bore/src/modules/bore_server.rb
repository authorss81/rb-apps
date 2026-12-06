// BoreServer is a deterministic, transport-free model of the bore relay server.
//
// The public port, control stream, and accept stream are represented as plain
// values.  A caller supplies received bytes and receives the exact bytes the
// server would write; this makes the full handshake, port allocation, pending
// connection expiry, accept races, and relay buffers testable without a socket.
// The wire protocol and authentication are ports of ekzhang/bore (MIT).
import BoreText
import BoreProtocol
import BoreAuth
module BoreServer
    constant BS_DEFAULT_MIN_PORT to 1024
    constant BS_DEFAULT_MAX_PORT to 65535
    constant BS_DEFAULT_MAX_FRAME to 256
    constant BS_DEFAULT_MAX_INPUT to 16384
    constant BS_DEFAULT_MAX_TUNNELS to 1024
    constant BS_DEFAULT_MAX_SESSIONS to 4096
    constant BS_DEFAULT_MAX_PENDING to 128
    constant BS_DEFAULT_MAX_CONNECTIONS to 1024
    constant BS_DEFAULT_PENDING_TIMEOUT to 10
    constant BS_DEFAULT_HANDSHAKE_TIMEOUT to 10
    constant BS_DEFAULT_IDLE_TIMEOUT to 60
    constant BS_DEFAULT_HEARTBEAT to 0.5
    constant BS_DEFAULT_MAX_BUFFER to 1048576
    constant BS_DEFAULT_MAX_BUFFER_TOTAL to 67108864
    constant BS_DEFAULT_CONNECTION_IDLE to 300
    constant BS_DEFAULT_MAX_CONNECTION_LIFETIME to 0
    to clamp_port(cp_value, cp_fallback)
        import BoreText
        import BoreProtocol
        import BoreAuth
        if not is_number(cp_value) then
            give back cp_fallback
        end
        set cp_floor to floor(cp_value)
        if cp_floor < 1 then
            give back cp_fallback
        end
        if cp_floor > 65535 then
            give back 65535
        end
        give back cp_floor
    end
    to default_config(dc_marker)
        import BoreText
        import BoreProtocol
        import BoreAuth
        give back {min_port: BS_DEFAULT_MIN_PORT, max_port: BS_DEFAULT_MAX_PORT, max_tunnels: BS_DEFAULT_MAX_TUNNELS, max_sessions: BS_DEFAULT_MAX_SESSIONS, max_pending_per_tunnel: BS_DEFAULT_MAX_PENDING, max_pending_total: 4096, max_connections_per_tunnel: BS_DEFAULT_MAX_CONNECTIONS, max_connections_total: 8192, pending_timeout: BS_DEFAULT_PENDING_TIMEOUT, handshake_timeout: BS_DEFAULT_HANDSHAKE_TIMEOUT, idle_timeout: BS_DEFAULT_IDLE_TIMEOUT, heartbeat_interval: BS_DEFAULT_HEARTBEAT, max_frame: BS_DEFAULT_MAX_FRAME, max_input: BS_DEFAULT_MAX_INPUT, max_buffer: BS_DEFAULT_MAX_BUFFER, max_buffer_total: BS_DEFAULT_MAX_BUFFER_TOTAL, connection_idle_timeout: BS_DEFAULT_CONNECTION_IDLE, max_connection_lifetime: BS_DEFAULT_MAX_CONNECTION_LIFETIME}
    end
    to normalize_config(nc_options)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set nc_config to default_config(0)
        if is_record(nc_options) then
            if is_number(nc_options.min_port) then
                set nc_config.min_port to clamp_port(nc_options.min_port, BS_DEFAULT_MIN_PORT)
            end
            if is_number(nc_options.max_port) then
                set nc_config.max_port to clamp_port(nc_options.max_port, BS_DEFAULT_MAX_PORT)
            end
            if nc_config.max_port < nc_config.min_port then
                set nc_config.max_port to nc_config.min_port
            end
            if is_number(nc_options.max_tunnels) then
                set nc_config.max_tunnels to BoreText.positive_count(nc_options.max_tunnels, BS_DEFAULT_MAX_TUNNELS)
            end
            if is_number(nc_options.max_sessions) then
                set nc_config.max_sessions to BoreText.positive_count(nc_options.max_sessions, BS_DEFAULT_MAX_SESSIONS)
            end
            if is_number(nc_options.max_pending_per_tunnel) then
                set nc_config.max_pending_per_tunnel to BoreText.positive_count(nc_options.max_pending_per_tunnel, BS_DEFAULT_MAX_PENDING)
            end
            if is_number(nc_options.max_pending_total) then
                set nc_config.max_pending_total to BoreText.positive_count(nc_options.max_pending_total, 4096)
            end
            if is_number(nc_options.max_connections_per_tunnel) then
                set nc_config.max_connections_per_tunnel to BoreText.positive_count(nc_options.max_connections_per_tunnel, BS_DEFAULT_MAX_CONNECTIONS)
            end
            if is_number(nc_options.max_connections_total) then
                set nc_config.max_connections_total to BoreText.positive_count(nc_options.max_connections_total, 8192)
            end
            if is_number(nc_options.pending_timeout) then
                set nc_config.pending_timeout to BoreText.non_negative(nc_options.pending_timeout, BS_DEFAULT_PENDING_TIMEOUT)
            end
            if is_number(nc_options.handshake_timeout) then
                set nc_config.handshake_timeout to BoreText.non_negative(nc_options.handshake_timeout, BS_DEFAULT_HANDSHAKE_TIMEOUT)
            end
            if is_number(nc_options.idle_timeout) then
                set nc_config.idle_timeout to BoreText.non_negative(nc_options.idle_timeout, BS_DEFAULT_IDLE_TIMEOUT)
            end
            if is_number(nc_options.heartbeat_interval) then
                set nc_config.heartbeat_interval to BoreText.non_negative(nc_options.heartbeat_interval, BS_DEFAULT_HEARTBEAT)
            end
            if is_number(nc_options.max_frame) then
                set nc_config.max_frame to BoreText.positive_count(nc_options.max_frame, BS_DEFAULT_MAX_FRAME)
            end
            if is_number(nc_options.max_input) then
                set nc_config.max_input to BoreText.positive_count(nc_options.max_input, BS_DEFAULT_MAX_INPUT)
            end
            if is_number(nc_options.max_buffer) then
                set nc_config.max_buffer to BoreText.positive_count(nc_options.max_buffer, BS_DEFAULT_MAX_BUFFER)
            end
            if is_number(nc_options.max_buffer_total) then
                set nc_config.max_buffer_total to BoreText.positive_count(nc_options.max_buffer_total, BS_DEFAULT_MAX_BUFFER_TOTAL)
            end
            if is_number(nc_options.connection_idle_timeout) then
                set nc_config.connection_idle_timeout to BoreText.non_negative(nc_options.connection_idle_timeout, BS_DEFAULT_CONNECTION_IDLE)
            end
            if is_number(nc_options.max_connection_lifetime) then
                set nc_config.max_connection_lifetime to BoreText.non_negative(nc_options.max_connection_lifetime, BS_DEFAULT_MAX_CONNECTION_LIFETIME)
            end
        end
        if nc_config.heartbeat_interval <= 0 then
            set nc_config.heartbeat_interval to BS_DEFAULT_HEARTBEAT
        end
        if nc_config.max_frame > nc_config.max_input then
            set nc_config.max_input to nc_config.max_frame
        end
        give back nc_config
    end
    to new_stats(ns_marker)
        import BoreText
        import BoreProtocol
        import BoreAuth
        give back {tunnels_opened: 0, tunnels_closed: 0, connections_pending: 0, connections_accepted: 0, connections_closed: 0, connections_rejected: 0, connections_expired: 0, pending_expired: 0, sessions_opened: 0, sessions_closed: 0, heartbeats: 0, bytes_public: 0, bytes_client: 0, buffer_overflows: 0, auth_failures: 0}
    end
    to bump_stat(bs_server, bs_key, bs_amount)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set bs_stats to bs_server.stats
        if bs_key is "tunnels_opened" then
            set bs_stats.tunnels_opened to bs_stats.tunnels_opened + bs_amount
        else if bs_key is "tunnels_closed" then
            set bs_stats.tunnels_closed to bs_stats.tunnels_closed + bs_amount
        else if bs_key is "connections_pending" then
            set bs_stats.connections_pending to bs_stats.connections_pending + bs_amount
        else if bs_key is "connections_accepted" then
            set bs_stats.connections_accepted to bs_stats.connections_accepted + bs_amount
        else if bs_key is "connections_closed" then
            set bs_stats.connections_closed to bs_stats.connections_closed + bs_amount
        else if bs_key is "connections_rejected" then
            set bs_stats.connections_rejected to bs_stats.connections_rejected + bs_amount
        else if bs_key is "connections_expired" then
            set bs_stats.connections_expired to bs_stats.connections_expired + bs_amount
        else if bs_key is "pending_expired" then
            set bs_stats.pending_expired to bs_stats.pending_expired + bs_amount
        else if bs_key is "sessions_opened" then
            set bs_stats.sessions_opened to bs_stats.sessions_opened + bs_amount
        else if bs_key is "sessions_closed" then
            set bs_stats.sessions_closed to bs_stats.sessions_closed + bs_amount
        else if bs_key is "heartbeats" then
            set bs_stats.heartbeats to bs_stats.heartbeats + bs_amount
        else if bs_key is "bytes_public" then
            set bs_stats.bytes_public to bs_stats.bytes_public + bs_amount
        else if bs_key is "bytes_client" then
            set bs_stats.bytes_client to bs_stats.bytes_client + bs_amount
        else if bs_key is "buffer_overflows" then
            set bs_stats.buffer_overflows to bs_stats.buffer_overflows + bs_amount
        else if bs_key is "auth_failures" then
            set bs_stats.auth_failures to bs_stats.auth_failures + bs_amount
        end
        set bs_server.stats to bs_stats
        give back bs_server
    end
    to live_session_count(lsc_server)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set lsc_count to 0
        for each lsc_session in lsc_server.sessions
            if lsc_session.closed is no then
                set lsc_count to lsc_count + 1
            end
        end
        give back lsc_count
    end
    to buffered_bytes(bb_server)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set bb_total to 0
        for each bb_connection in bb_server.connections
            if is_number(bb_connection.to_public_bytes) then
                set bb_total to bb_total + bb_connection.to_public_bytes
            end
            if is_number(bb_connection.to_client_bytes) then
                set bb_total to bb_total + bb_connection.to_client_bytes
            end
        end
        give back bb_total
    end
    to pending_connection_count(hpc_server)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set hpc_count to 0
        for each hpc_connection in hpc_server.connections
            if hpc_connection.state is "pending" then
                set hpc_count to hpc_count + 1
            end
        end
        give back hpc_count
    end
    to server_status(hs_server)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set hs_pending to pending_connection_count(hs_server)
        set hs_open to length(hs_server.connections) - hs_pending
        give back {clock: hs_server.clock, live_sessions: live_session_count(hs_server), sessions: length(hs_server.sessions), tunnels: length(hs_server.tunnels), pending_connections: hs_pending, open_connections: hs_open, buffered_bytes: buffered_bytes(hs_server), next_heartbeat: hs_server.next_heartbeat, require_auth: hs_server.require_auth, stats: hs_server.stats, last_error: hs_server.last_error}
    end
    to prune_closed_sessions(pcs_server, pcs_keep)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set pcs_limit to pcs_keep
        if not is_number(pcs_limit) or pcs_limit < 0 then
            set pcs_limit to 0
        end
        set pcs_limit to floor(pcs_limit)
        set pcs_closed to 0
        for each pcs_session in pcs_server.sessions
            if pcs_session.closed is yes then
                set pcs_closed to pcs_closed + 1
            end
        end
        if pcs_closed <= pcs_limit then
            give back pcs_server
        end
        set pcs_drop to pcs_closed - pcs_limit
        set pcs_dropped to 0
        set pcs_list to []
        for each pcs_session in pcs_server.sessions
            if pcs_dropped < pcs_drop and pcs_session.closed is yes then
                set pcs_dropped to pcs_dropped + 1
            else
                set pcs_list to push(pcs_list, pcs_session)
            end
        end
        set pcs_server.sessions to pcs_list
        give back pcs_server
    end
    to new_server(ns_options)
        import BoreText
        import BoreProtocol
        import BoreAuth
        if not is_record(ns_options) then
            set ns_options to {}
        end
        set ns_config to normalize_config(ns_options)
        set ns_auth to nothing
        set ns_require_auth to no
        set ns_ok to yes
        set ns_message to ""
        if is_record(ns_options) and BoreText.list_contains(keys(ns_options), "secret") then
            if not is_text(ns_options.secret) then
                set ns_ok to no
                set ns_message to "secret must be text"
                set ns_require_auth to yes
            else
                set ns_auth_result to BoreAuth.new_authenticator(ns_options.secret)
                if ns_auth_result.ok is yes then
                    set ns_auth to ns_auth_result.authenticator
                    set ns_require_auth to yes
                else
                    set ns_ok to no
                    set ns_message to ns_auth_result.message
                    set ns_require_auth to yes
                end
            end
        end
        set ns_mode to "random"
        if is_record(ns_options) then
            if ns_options.deterministic is yes then
                set ns_mode to "counter"
            else if is_text(ns_options.uuid_mode) then
                set ns_mode to lowercase(ns_options.uuid_mode)
            end
        end
        set ns_seed to 1
        if is_record(ns_options) and is_number(ns_options.seed) then
            set ns_seed to floor(ns_options.seed) % 4294967296
        end
        give back {ok: ns_ok, message: ns_message, config: ns_config, auth: ns_auth, require_auth: ns_require_auth, clock: 0, uuid_mode: ns_mode, uuid_counter: 0, rng_state: ns_seed, sessions: [], tunnels: [], connections: [], next_session: 1, next_tunnel: 1, next_heartbeat: ns_config.heartbeat_interval, stats: new_stats(0), last_error: ""}
    end
    to next_random(nr_server)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set nr_state to nr_server.rng_state
        set nr_state to (nr_state * 1664525 + 1013904223) % 4294967296
        set nr_server.rng_state to nr_state
        give back nr_state
    end
    to take_uuid(tu_server)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set tu_counter to tu_server.uuid_counter + 1
        set tu_server.uuid_counter to tu_counter
        if tu_server.uuid_mode is "counter" then
            give back {server: tu_server, uuid: BoreText.counter_uuid(tu_counter), message: ""}
        end
        set tu_uuid to ""
        try
            set tu_uuid to uuid.generate()
        catch error
            give back {server: tu_server, uuid: "", message: "cannot generate UUID"}
        end
        if BoreText.is_uuid_text(tu_uuid) is no then
            give back {server: tu_server, uuid: "", message: "UUID generator returned an invalid value"}
        end
        give back {server: tu_server, uuid: lowercase(tu_uuid), message: ""}
    end
    to find_session(fs_server, fs_id)
        import BoreText
        import BoreProtocol
        import BoreAuth
        for each fs_session in fs_server.sessions
            if fs_session.id is fs_id then
                give back fs_session
            end
        end
        give back nothing
    end
    to replace_session(rs_server, rs_session)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set rs_list to []
        set rs_done to no
        for each rs_existing in rs_server.sessions
            if rs_existing.id is rs_session.id then
                set rs_list to push(rs_list, rs_session)
                set rs_done to yes
            else
                set rs_list to push(rs_list, rs_existing)
            end
        end
        if rs_done is no then
            set rs_list to push(rs_list, rs_session)
        end
        set rs_server.sessions to rs_list
        give back rs_server
    end
    to find_tunnel(ft_server, ft_id)
        import BoreText
        import BoreProtocol
        import BoreAuth
        for each ft_tunnel in ft_server.tunnels
            if ft_tunnel.id is ft_id then
                give back ft_tunnel
            end
        end
        give back nothing
    end
    to find_tunnel_on_port(ftp_server, ftp_port)
        import BoreText
        import BoreProtocol
        import BoreAuth
        for each ftp_tunnel in ftp_server.tunnels
            if ftp_tunnel.port is ftp_port then
                give back ftp_tunnel
            end
        end
        give back nothing
    end
    to replace_tunnel(rt_server, rt_tunnel)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set rt_list to []
        set rt_done to no
        for each rt_existing in rt_server.tunnels
            if rt_existing.id is rt_tunnel.id then
                set rt_list to push(rt_list, rt_tunnel)
                set rt_done to yes
            else
                set rt_list to push(rt_list, rt_existing)
            end
        end
        if rt_done is no then
            set rt_list to push(rt_list, rt_tunnel)
        end
        set rt_server.tunnels to rt_list
        give back rt_server
    end
    to find_connection(fc_server, fc_id)
        import BoreText
        import BoreProtocol
        import BoreAuth
        for each fc_connection in fc_server.connections
            if fc_connection.id is fc_id then
                give back fc_connection
            end
        end
        give back nothing
    end
    to replace_connection(rc_server, rc_connection)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set rc_list to []
        set rc_done to no
        for each rc_existing in rc_server.connections
            if rc_existing.id is rc_connection.id then
                set rc_list to push(rc_list, rc_connection)
                set rc_done to yes
            else
                set rc_list to push(rc_list, rc_existing)
            end
        end
        if rc_done is no then
            set rc_list to push(rc_list, rc_connection)
        end
        set rc_server.connections to rc_list
        give back rc_server
    end
    to remove_connection(rmc_server, rmc_id)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set rmc_list to []
        for each rmc_connection in rmc_server.connections
            if rmc_connection.id is not rmc_id then
                set rmc_list to push(rmc_list, rmc_connection)
            end
        end
        set rmc_server.connections to rmc_list
        give back rmc_server
    end
    to used_port(up_server, up_port)
        import BoreText
        import BoreProtocol
        import BoreAuth
        if find_tunnel_on_port(up_server, up_port) is nothing then
            give back no
        end
        give back yes
    end
    to allocate_port(ap_server, ap_requested)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set ap_config to ap_server.config
        if ap_requested > 0 then
            if ap_requested < ap_config.min_port or ap_requested > ap_config.max_port then
                give back {ok: no, server: ap_server, port: 0, message: "client port number not in allowed range"}
            end
            if used_port(ap_server, ap_requested) is yes then
                give back {ok: no, server: ap_server, port: 0, message: "port already in use"}
            end
            give back {ok: yes, server: ap_server, port: ap_requested, message: ""}
        end
        set ap_span to ap_config.max_port - ap_config.min_port + 1
        set ap_attempts to ap_span
        if ap_attempts > 150 then
            set ap_attempts to 150
        end
        set ap_i to 0
        while ap_i < ap_attempts
            set ap_random to next_random(ap_server)
            set ap_candidate to ap_config.min_port + ap_random % ap_span
            if used_port(ap_server, ap_candidate) is no then
                give back {ok: yes, server: ap_server, port: ap_candidate, message: ""}
            end
            set ap_i to ap_i + 1
        end
        set ap_offset to 0
        while ap_offset < ap_span
            set ap_candidate to ap_config.min_port + ap_offset
            if used_port(ap_server, ap_candidate) is no then
                give back {ok: yes, server: ap_server, port: ap_candidate, message: ""}
            end
            set ap_offset to ap_offset + 1
        end
        give back {ok: no, server: ap_server, port: 0, message: "failed to find an available port"}
    end
    to make_session(ms_server, ms_role, ms_remote)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set ms_server to prune_closed_sessions(ms_server, ms_server.config.max_sessions)
        set ms_id to "s" + to_text(ms_server.next_session)
        set ms_server.next_session to ms_server.next_session + 1
        set ms_state to "await_hello"
        set ms_challenge to nothing
        if ms_server.require_auth is yes then
            set ms_state to "await_auth"
            set ms_taken to take_uuid(ms_server)
            set ms_server to ms_taken.server
            if ms_taken.uuid is "" then
                give back {ok: no, server: ms_server, session: nothing, output: "", message: ms_taken.message}
            end
            set ms_challenge to ms_taken.uuid
        else if ms_role is "accept" then
            set ms_state to "await_accept"
        end
        set ms_session to {id: ms_id, role: ms_role, state: ms_state, tunnel_id: nothing, connection_id: nothing, challenge: ms_challenge, remote_addr: ms_remote, created: ms_server.clock, last_seen: ms_server.clock, buffer: "", to_send: [], errors: [], closed: no, close_reason: ""}
        if ms_challenge is not nothing then
            set ms_session.to_send to [BoreProtocol.challenge_message(ms_challenge)]
        end
        set ms_server.sessions to push(ms_server.sessions, ms_session)
        set ms_server to bump_stat(ms_server, "sessions_opened", 1)
        give back {ok: yes, server: ms_server, session: ms_session, output: "", message: ""}
    end
    to drain_session(ds_server, ds_session)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set ds_messages to []
        if is_record(ds_session) and is_list(ds_session.to_send) then
            set ds_messages to ds_session.to_send
        end
        set ds_encoded to BoreProtocol.encode_frames(ds_messages)
        if is_record(ds_session) then
            set ds_session.to_send to []
            set ds_server to replace_session(ds_server, ds_session)
        end
        give back {server: ds_server, session: ds_session, output: ds_encoded.wire, errors: ds_encoded.errors}
    end
    to open_control(oc_server, oc_remote)
        import BoreText
        import BoreProtocol
        import BoreAuth
        if live_session_count(oc_server) >= oc_server.config.max_sessions then
            give back {ok: no, server: oc_server, session: nothing, output: "", message: "too many control sessions"}
        end
        set oc_made to make_session(oc_server, "control", oc_remote)
        if oc_made.ok is no then
            give back oc_made
        end
        set oc_server to oc_made.server
        set oc_drained to drain_session(oc_server, oc_made.session)
        give back {ok: yes, server: oc_drained.server, session: oc_drained.session, output: oc_drained.output, message: ""}
    end
    to open_accept(oa_server, oa_remote)
        import BoreText
        import BoreProtocol
        import BoreAuth
        if live_session_count(oa_server) >= oa_server.config.max_sessions then
            give back {ok: no, server: oa_server, session: nothing, output: "", message: "too many control sessions"}
        end
        set oa_made to make_session(oa_server, "accept", oa_remote)
        if oa_made.ok is no then
            give back oa_made
        end
        set oa_server to oa_made.server
        set oa_drained to drain_session(oa_server, oa_made.session)
        give back {ok: yes, server: oa_drained.server, session: oa_drained.session, output: oa_drained.output, message: ""}
    end
    to send_session(ss_server, ss_session, ss_message)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set ss_session.to_send to push(ss_session.to_send, ss_message)
        give back ss_session
    end
    to close_connection(cc_server, cc_id, cc_reason)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set cc_connection to find_connection(cc_server, cc_id)
        if cc_connection is nothing then
            give back {ok: no, server: cc_server, message: "unknown connection"}
        end
        set cc_connection.state to "closed"
        set cc_connection.close_reason to cc_reason
        set cc_connection.to_client to []
        set cc_connection.to_public to []
        set cc_connection.to_client_bytes to 0
        set cc_connection.to_public_bytes to 0
        set cc_tunnel to find_tunnel(cc_server, cc_connection.tunnel_id)
        if cc_tunnel is not nothing then
            set cc_tunnel.connection_ids to BoreText.list_remove(cc_tunnel.connection_ids, cc_id)
            set cc_server to replace_tunnel(cc_server, cc_tunnel)
        end
        set cc_server to remove_connection(cc_server, cc_id)
        set cc_server to bump_stat(cc_server, "connections_closed", 1)
        set cc_sessions to []
        for each cc_session in cc_server.sessions
            if cc_session.connection_id is cc_id then
                set cc_session.state to "closed"
                set cc_session.closed to yes
                set cc_session.close_reason to cc_reason
                set cc_server to bump_stat(cc_server, "sessions_closed", 1)
            end
            set cc_sessions to push(cc_sessions, cc_session)
        end
        set cc_server.sessions to cc_sessions
        give back {ok: yes, server: cc_server, message: ""}
    end
    to release_tunnel(rt_server, rt_id, rt_reason)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set rt_tunnel to find_tunnel(rt_server, rt_id)
        if rt_tunnel is nothing then
            give back rt_server
        end
        set rt_list to []
        for each rt_existing in rt_server.tunnels
            if rt_existing.id is not rt_id then
                set rt_list to push(rt_list, rt_existing)
            end
        end
        set rt_server.tunnels to rt_list
        set rt_server to bump_stat(rt_server, "tunnels_closed", 1)
        set rt_remaining to []
        for each rt_connection in rt_server.connections
            if rt_connection.tunnel_id is rt_id then
                set rt_server to bump_stat(rt_server, "connections_closed", 1)
            else
                set rt_remaining to push(rt_remaining, rt_connection)
            end
        end
        set rt_server.connections to rt_remaining
        set rt_sessions to []
        for each rt_session in rt_server.sessions
            if rt_session.tunnel_id is rt_id and rt_session.role is "accept" then
                set rt_session.state to "closed"
                set rt_session.closed to yes
                set rt_session.close_reason to rt_reason
                set rt_server to bump_stat(rt_server, "sessions_closed", 1)
            end
            set rt_sessions to push(rt_sessions, rt_session)
        end
        set rt_server.sessions to rt_sessions
        give back rt_server
    end
    to close_session(cs_server, cs_id, cs_reason)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set cs_session to find_session(cs_server, cs_id)
        if cs_session is nothing then
            give back {ok: no, server: cs_server, session: nothing, message: "unknown session"}
        end
        if cs_session.role is "control" and cs_session.tunnel_id is not nothing then
            set cs_server to release_tunnel(cs_server, cs_session.tunnel_id, cs_reason)
        end
        if cs_session.role is "accept" and cs_session.connection_id is not nothing then
            set cs_closed_conn to close_connection(cs_server, cs_session.connection_id, cs_reason)
            set cs_server to cs_closed_conn.server
        end
        set cs_session to find_session(cs_server, cs_id)
        if cs_session is nothing then
            give back {ok: yes, server: cs_server, session: nothing, message: ""}
        end
        if cs_session.closed is no then
            set cs_session.state to "closed"
            set cs_session.closed to yes
            set cs_session.close_reason to cs_reason
            set cs_server to bump_stat(cs_server, "sessions_closed", 1)
            set cs_server to replace_session(cs_server, cs_session)
        end
        give back {ok: yes, server: cs_server, session: cs_session, message: ""}
    end
    to fail_session(fs_server, fs_session, fs_reason)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set fs_safe to BoreText.safe_message(fs_reason, 200)
        set fs_session.to_send to push(fs_session.to_send, BoreProtocol.error_message(fs_safe))
        set fs_session.errors to push(fs_session.errors, fs_safe)
        set fs_server.last_error to fs_safe
        give back {server: fs_server, session: fs_session, reason: fs_safe}
    end
    to process_control_message(pcm_server, pcm_session, pcm_message)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set pcm_state to pcm_session.state
        if pcm_state is "await_auth" then
            if pcm_message.kind is not "authenticate" then
                set pcm_failed to fail_session(pcm_server, pcm_session, "server requires a secret, but no secret was provided")
                give back {ok: no, server: pcm_failed.server, session: pcm_failed.session, message: pcm_failed.reason}
            end
            if BoreAuth.validate(pcm_server.auth, pcm_session.challenge, pcm_message.tag) is no then
                set pcm_server to bump_stat(pcm_server, "auth_failures", 1)
                set pcm_failed to fail_session(pcm_server, pcm_session, "invalid secret")
                give back {ok: no, server: pcm_failed.server, session: pcm_failed.session, message: pcm_failed.reason}
            end
            set pcm_session.state to "await_hello"
            if pcm_session.role is "accept" then
                set pcm_session.state to "await_accept"
            end
            set pcm_session.challenge to nothing
            give back {ok: yes, server: replace_session(pcm_server, pcm_session), session: pcm_session, message: ""}
        end
        if pcm_state is "await_hello" then
            if pcm_message.kind is not "hello" then
                set pcm_failed to fail_session(pcm_server, pcm_session, "expected a hello message")
                give back {ok: no, server: pcm_failed.server, session: pcm_failed.session, message: pcm_failed.reason}
            end
            if pcm_message.port < 0 or pcm_message.port > 65535 then
                set pcm_failed to fail_session(pcm_server, pcm_session, "invalid port")
                give back {ok: no, server: pcm_failed.server, session: pcm_failed.session, message: pcm_failed.reason}
            end
            if length(pcm_server.tunnels) >= pcm_server.config.max_tunnels then
                set pcm_failed to fail_session(pcm_server, pcm_session, "too many tunnels")
                give back {ok: no, server: pcm_failed.server, session: pcm_failed.session, message: pcm_failed.reason}
            end
            set pcm_alloc to allocate_port(pcm_server, pcm_message.port)
            set pcm_server to pcm_alloc.server
            if pcm_alloc.ok is no then
                set pcm_failed to fail_session(pcm_server, pcm_session, pcm_alloc.message)
                give back {ok: no, server: pcm_failed.server, session: pcm_failed.session, message: pcm_failed.reason}
            end
            set pcm_tunnel to {id: pcm_server.next_tunnel, port: pcm_alloc.port, control_session: pcm_session.id, remote_addr: pcm_session.remote_addr, state: "active", created: pcm_server.clock, accepted: 0, connection_ids: []}
            set pcm_server.next_tunnel to pcm_server.next_tunnel + 1
            set pcm_server.tunnels to push(pcm_server.tunnels, pcm_tunnel)
            set pcm_server to bump_stat(pcm_server, "tunnels_opened", 1)
            set pcm_session.tunnel_id to pcm_tunnel.id
            set pcm_session.state to "active"
            set pcm_session.to_send to push(pcm_session.to_send, BoreProtocol.hello_message(pcm_alloc.port))
            give back {ok: yes, server: replace_session(pcm_server, pcm_session), session: pcm_session, message: ""}
        end
        if pcm_state is "await_accept" then
            if pcm_message.kind is not "accept" then
                set pcm_failed to fail_session(pcm_server, pcm_session, "expected an accept message")
                give back {ok: no, server: pcm_failed.server, session: pcm_failed.session, message: pcm_failed.reason}
            end
            set pcm_connection to find_connection(pcm_server, pcm_message.id)
            if pcm_connection is nothing then
                set pcm_failed to fail_session(pcm_server, pcm_session, "unknown connection id")
                give back {ok: no, server: pcm_failed.server, session: pcm_failed.session, message: pcm_failed.reason}
            end
            if pcm_connection.state is not "pending" then
                set pcm_failed to fail_session(pcm_server, pcm_session, "connection has already been accepted")
                give back {ok: no, server: pcm_failed.server, session: pcm_failed.session, message: pcm_failed.reason}
            end
            set pcm_connection.state to "open"
            set pcm_connection.session_id to pcm_session.id
            set pcm_connection.accepted_at to pcm_server.clock
            set pcm_connection.last_activity to pcm_server.clock
            set pcm_server to replace_connection(pcm_server, pcm_connection)
            set pcm_session.connection_id to pcm_connection.id
            set pcm_session.tunnel_id to pcm_connection.tunnel_id
            set pcm_session.state to "proxying"
            set pcm_server to bump_stat(pcm_server, "connections_accepted", 1)
            set pcm_tunnel to find_tunnel(pcm_server, pcm_connection.tunnel_id)
            if pcm_tunnel is not nothing then
                set pcm_tunnel.accepted to pcm_tunnel.accepted + 1
                set pcm_tunnel.connection_ids to push(pcm_tunnel.connection_ids, pcm_connection.id)
                set pcm_server to replace_tunnel(pcm_server, pcm_tunnel)
            end
            give back {ok: yes, server: replace_session(pcm_server, pcm_session), session: pcm_session, message: ""}
        end
        if pcm_state is "active" then
            if pcm_message.kind is "heartbeat" then
                set pcm_session.last_seen to pcm_server.clock
                give back {ok: yes, server: replace_session(pcm_server, pcm_session), session: pcm_session, message: ""}
            end
            set pcm_failed to fail_session(pcm_server, pcm_session, "unexpected message on active control connection")
            give back {ok: no, server: pcm_failed.server, session: pcm_failed.session, message: pcm_failed.reason}
        end
        set pcm_failed to fail_session(pcm_server, pcm_session, "unexpected message for session state")
        give back {ok: no, server: pcm_failed.server, session: pcm_failed.session, message: pcm_failed.reason}
    end
    to connection_feed(cf_server, cf_id, cf_side, cf_data)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set cf_connection to find_connection(cf_server, cf_id)
        if cf_connection is nothing then
            give back {ok: no, server: cf_server, connection: nothing, message: "unknown connection"}
        end
        if cf_connection.state is "closed" then
            give back {ok: no, server: cf_server, connection: cf_connection, message: "connection is closed"}
        end
        if not is_text(cf_data) then
            give back {ok: no, server: cf_server, connection: cf_connection, message: "relay data must be text"}
        end
        if not is_text(cf_side) then
            give back {ok: no, server: cf_server, connection: cf_connection, message: "side must be public or client"}
        end
        set cf_side_ok to lowercase(cf_side)
        set cf_data_bytes to BoreText.byte_length(cf_data)
        if cf_side_ok is "public" or cf_side_ok is "client" then
            set cf_global_projected to buffered_bytes(cf_server) + cf_data_bytes
            if cf_global_projected > cf_server.config.max_buffer_total then
                set cf_server to bump_stat(cf_server, "buffer_overflows", 1)
                set cf_closed to close_connection(cf_server, cf_id, "global relay buffer overflow")
                give back {ok: no, server: cf_closed.server, connection: cf_connection, message: "global relay buffer overflow"}
            end
        end
        if cf_side_ok is "public" then
            if cf_connection.to_client_bytes + cf_data_bytes > cf_server.config.max_buffer then
                set cf_server to bump_stat(cf_server, "buffer_overflows", 1)
                set cf_closed to close_connection(cf_server, cf_id, "relay buffer overflow")
                give back {ok: no, server: cf_closed.server, connection: cf_connection, message: "relay buffer overflow"}
            end
            set cf_connection.to_client to push(cf_connection.to_client, cf_data)
            set cf_connection.to_client_bytes to cf_connection.to_client_bytes + cf_data_bytes
            set cf_connection.bytes_public to cf_connection.bytes_public + cf_data_bytes
            set cf_server to bump_stat(cf_server, "bytes_public", cf_data_bytes)
        else if cf_side_ok is "client" then
            if cf_connection.to_public_bytes + cf_data_bytes > cf_server.config.max_buffer then
                set cf_server to bump_stat(cf_server, "buffer_overflows", 1)
                set cf_closed to close_connection(cf_server, cf_id, "relay buffer overflow")
                give back {ok: no, server: cf_closed.server, connection: cf_connection, message: "relay buffer overflow"}
            end
            set cf_connection.to_public to push(cf_connection.to_public, cf_data)
            set cf_connection.to_public_bytes to cf_connection.to_public_bytes + cf_data_bytes
            set cf_connection.bytes_client to cf_connection.bytes_client + cf_data_bytes
            set cf_server to bump_stat(cf_server, "bytes_client", cf_data_bytes)
        else
            give back {ok: no, server: cf_server, connection: cf_connection, message: "side must be public or client"}
        end
        set cf_connection.last_activity to cf_server.clock
        set cf_server to replace_connection(cf_server, cf_connection)
        give back {ok: yes, server: cf_server, connection: cf_connection, message: ""}
    end
    to feed_session(fs_server, fs_id, fs_chunk)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set fs_session to find_session(fs_server, fs_id)
        if fs_session is nothing then
            give back {ok: no, server: fs_server, session: nothing, messages: [], output: "", errors: ["unknown session"], closed: no, message: "unknown session"}
        end
        if fs_session.closed is yes then
            give back {ok: no, server: fs_server, session: fs_session, messages: [], output: "", errors: ["session is closed"], closed: yes, message: "session is closed"}
        end
        if fs_session.state is "proxying" then
            set fs_relayed to connection_feed(fs_server, fs_session.connection_id, "client", fs_chunk)
            give back {ok: fs_relayed.ok, server: fs_relayed.server, session: fs_session, messages: [], output: "", errors: [], closed: fs_relayed.connection.state is "closed", message: fs_relayed.message}
        end
        if is_text(fs_chunk) then
            set fs_session.buffer to fs_session.buffer + fs_chunk
        end
        set fs_session.last_seen to fs_server.clock
        set fs_messages to []
        set fs_errors to []
        set fs_closed to no
        set fs_reason to ""
        set fs_running to yes
        while fs_running is yes
            if fs_session.buffer is "" then
                set fs_running to no
            else
                set fs_parsed to BoreProtocol.parse_frame(fs_session.buffer, fs_server.config.max_frame)
                if fs_parsed.need_more is yes then
                    if BoreText.byte_length(fs_session.buffer) > fs_server.config.max_input then
                        set fs_errors to push(fs_errors, "input buffer exceeds size limit")
                        set fs_closed to yes
                        set fs_reason to "input buffer exceeds size limit"
                    end
                    set fs_running to no
                else
                    if fs_parsed.ok is no then
                        set fs_errors to push(fs_errors, fs_parsed.message)
                        set fs_closed to yes
                        set fs_reason to fs_parsed.message
                        set fs_running to no
                    else
                        set fs_messages to push(fs_messages, fs_parsed.frame)
                        if fs_parsed.consumed > 0 then
                            set fs_session.buffer to BoreText.slice_safe(fs_session.buffer, fs_parsed.consumed, length(fs_session.buffer) - fs_parsed.consumed)
                        else
                            set fs_session.buffer to ""
                        end
                        set fs_processed to process_control_message(fs_server, fs_session, fs_parsed.frame)
                        set fs_server to fs_processed.server
                        set fs_session to fs_processed.session
                        if fs_processed.ok is no then
                            set fs_errors to push(fs_errors, fs_processed.message)
                            set fs_closed to yes
                            set fs_reason to fs_processed.message
                            set fs_running to no
                        else if fs_session.state is "proxying" then
                            if fs_session.buffer is not "" then
                                set fs_relayed to connection_feed(fs_server, fs_session.connection_id, "client", fs_session.buffer)
                                set fs_server to fs_relayed.server
                                set fs_session.buffer to ""
                            end
                            set fs_running to no
                        end
                    end
                end
            end
        end
        set fs_session.last_seen to fs_server.clock
        set fs_server to replace_session(fs_server, fs_session)
        set fs_drained to drain_session(fs_server, fs_session)
        set fs_server to fs_drained.server
        set fs_session to fs_drained.session
        if fs_closed is yes then
            set fs_closed_result to close_session(fs_server, fs_session.id, fs_reason)
            set fs_server to fs_closed_result.server
            if fs_closed_result.session is not nothing then
                set fs_session to fs_closed_result.session
            end
        end
        give back {ok: length(fs_errors) is 0, server: fs_server, session: fs_session, messages: fs_messages, output: fs_drained.output, errors: fs_errors, closed: fs_closed, message: fs_reason}
    end
    to public_connect(pc_server, pc_port, pc_remote)
        import BoreText
        import BoreProtocol
        import BoreAuth
        if not is_number(pc_port) then
            set pc_server to bump_stat(pc_server, "connections_rejected", 1)
            give back {ok: no, server: pc_server, id: nothing, output: "", message: "invalid public port"}
        end
        if floor(pc_port) is not pc_port or pc_port < 0 or pc_port > 65535 then
            set pc_server to bump_stat(pc_server, "connections_rejected", 1)
            give back {ok: no, server: pc_server, id: nothing, output: "", message: "invalid public port"}
        end
        if not is_text(pc_remote) then
            set pc_server to bump_stat(pc_server, "connections_rejected", 1)
            give back {ok: no, server: pc_server, id: nothing, output: "", message: "remote address must be text"}
        end
        set pc_tunnel to find_tunnel_on_port(pc_server, pc_port)
        if pc_tunnel is nothing then
            set pc_server to bump_stat(pc_server, "connections_rejected", 1)
            give back {ok: no, server: pc_server, id: nothing, output: "", message: "no tunnel is listening on that port"}
        end
        if pc_tunnel.state is not "active" then
            set pc_server to bump_stat(pc_server, "connections_rejected", 1)
            give back {ok: no, server: pc_server, id: nothing, output: "", message: "tunnel is not active"}
        end
        set pc_pending to 0
        set pc_for_tunnel to 0
        for each pc_connection in pc_server.connections
            if pc_connection.state is "pending" then
                set pc_pending to pc_pending + 1
                if pc_connection.tunnel_id is pc_tunnel.id then
                    set pc_for_tunnel to pc_for_tunnel + 1
                end
            end
        end
        if pc_pending >= pc_server.config.max_pending_total then
            set pc_server to bump_stat(pc_server, "connections_rejected", 1)
            give back {ok: no, server: pc_server, id: nothing, output: "", message: "too many pending connections"}
        end
        if pc_for_tunnel >= pc_server.config.max_pending_per_tunnel then
            set pc_server to bump_stat(pc_server, "connections_rejected", 1)
            give back {ok: no, server: pc_server, id: nothing, output: "", message: "too many pending connections for tunnel"}
        end
        if length(pc_tunnel.connection_ids) >= pc_server.config.max_connections_per_tunnel then
            set pc_server to bump_stat(pc_server, "connections_rejected", 1)
            give back {ok: no, server: pc_server, id: nothing, output: "", message: "too many connections for tunnel"}
        end
        set pc_total to length(pc_server.connections)
        if pc_total >= pc_server.config.max_connections_total then
            set pc_server to bump_stat(pc_server, "connections_rejected", 1)
            give back {ok: no, server: pc_server, id: nothing, output: "", message: "too many connections"}
        end
        set pc_taken to take_uuid(pc_server)
        set pc_server to pc_taken.server
        if pc_taken.uuid is "" then
            give back {ok: no, server: pc_server, id: nothing, output: "", message: pc_taken.message}
        end
        set pc_connection to {id: pc_taken.uuid, tunnel_id: pc_tunnel.id, port: pc_tunnel.port, remote_addr: pc_remote, state: "pending", created: pc_server.clock, last_activity: pc_server.clock, accepted_at: nothing, session_id: nothing, to_public: [], to_client: [], to_public_bytes: 0, to_client_bytes: 0, bytes_public: 0, bytes_client: 0, close_reason: ""}
        set pc_server.connections to push(pc_server.connections, pc_connection)
        set pc_server to bump_stat(pc_server, "connections_pending", 1)
        set pc_control to find_session(pc_server, pc_tunnel.control_session)
        if pc_control is nothing or pc_control.closed is yes then
            set pc_server to remove_connection(pc_server, pc_connection.id)
            set pc_server to bump_stat(pc_server, "connections_rejected", 1)
            give back {ok: no, server: pc_server, id: nothing, output: "", message: "tunnel control connection is closed"}
        end
        set pc_notice to send_session(pc_server, pc_control, BoreProtocol.connection_message(pc_connection.id))
        set pc_server to replace_session(pc_server, pc_notice)
        set pc_drained to drain_session(pc_server, pc_notice)
        give back {ok: yes, server: pc_drained.server, id: pc_connection.id, output: pc_drained.output, message: ""}
    end
    to connection_take(ct_server, ct_id, ct_side)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set ct_connection to find_connection(ct_server, ct_id)
        if ct_connection is nothing then
            give back {ok: no, server: ct_server, connection: nothing, data: [], text: "", message: "unknown connection"}
        end
        if not is_text(ct_side) then
            give back {ok: no, server: ct_server, connection: ct_connection, data: [], text: "", message: "side must be public or client"}
        end
        set ct_side_ok to lowercase(ct_side)
        if ct_side_ok is "client" then
            set ct_data to ct_connection.to_client
            set ct_connection.to_client to []
            set ct_connection.to_client_bytes to 0
        else if ct_side_ok is "public" then
            set ct_data to ct_connection.to_public
            set ct_connection.to_public to []
            set ct_connection.to_public_bytes to 0
        else
            give back {ok: no, server: ct_server, connection: ct_connection, data: [], text: "", message: "side must be public or client"}
        end
        set ct_text to join(ct_data, "")
        set ct_server to replace_connection(ct_server, ct_connection)
        give back {ok: yes, server: ct_server, connection: ct_connection, data: ct_data, text: ct_text, message: ""}
    end
    to connection_close(cc_server, cc_id, cc_reason)
        import BoreText
        import BoreProtocol
        import BoreAuth
        give back close_connection(cc_server, cc_id, cc_reason)
    end
    to shutdown(sh_server, sh_reason)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set sh_safe to BoreText.safe_message(sh_reason, 200)
        if sh_safe is "" then
            set sh_safe to "server shutdown"
        end
        set sh_tunnel_before to length(sh_server.tunnels)
        set sh_connection_before to length(sh_server.connections)
        set sh_ids to []
        for each sh_session in sh_server.sessions
            if sh_session.closed is no and sh_session.role is "control" then
                set sh_ids to push(sh_ids, sh_session.id)
            end
        end
        for each sh_id in sh_ids
            set sh_closed to close_session(sh_server, sh_id, sh_safe)
            set sh_server to sh_closed.server
        end
        set sh_accept_ids to []
        for each sh_session in sh_server.sessions
            if sh_session.closed is no then
                set sh_accept_ids to push(sh_accept_ids, sh_session.id)
            end
        end
        for each sh_id in sh_accept_ids
            set sh_closed_accept to close_session(sh_server, sh_id, sh_safe)
            set sh_server to sh_closed_accept.server
        end
        set sh_connection_ids to []
        for each sh_connection in sh_server.connections
            set sh_connection_ids to push(sh_connection_ids, sh_connection.id)
        end
        for each sh_id in sh_connection_ids
            set sh_closed_connection to close_connection(sh_server, sh_id, sh_safe)
            set sh_server to sh_closed_connection.server
        end
        give back {ok: yes, server: sh_server, closed_tunnels: sh_tunnel_before - length(sh_server.tunnels), closed_connections: sh_connection_before - length(sh_server.connections), message: sh_safe}
    end
    to tick(tk_server, tk_seconds)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set tk_delta to tk_seconds
        if not is_number(tk_delta) or tk_delta < 0 then
            set tk_delta to 0
        end
        set tk_server.clock to tk_server.clock + tk_delta
        set tk_outputs to []
        set tk_expired to []
        set tk_errors to []
        if tk_server.clock >= tk_server.next_heartbeat then
            set tk_server.next_heartbeat to tk_server.next_heartbeat + tk_server.config.heartbeat_interval
            if tk_server.next_heartbeat <= tk_server.clock then
                set tk_server.next_heartbeat to tk_server.clock + tk_server.config.heartbeat_interval
            end
            set tk_sessions to []
            for each tk_session in tk_server.sessions
                if tk_session.closed is no and tk_session.role is "control" and tk_session.state is "active" then
                    set tk_session.to_send to push(tk_session.to_send, BoreProtocol.heartbeat_message(0))
                    set tk_server to bump_stat(tk_server, "heartbeats", 1)
                    set tk_drained to drain_session(tk_server, tk_session)
                    set tk_server to tk_drained.server
                    set tk_session to tk_drained.session
                    if tk_drained.output is not "" then
                        set tk_outputs to push(tk_outputs, {session: tk_session.id, output: tk_drained.output})
                    end
                end
                set tk_sessions to push(tk_sessions, tk_session)
            end
            set tk_server.sessions to tk_sessions
        end
        set tk_remaining to []
        for each tk_connection in tk_server.connections
            if tk_connection.state is "pending" and tk_server.clock - tk_connection.created >= tk_server.config.pending_timeout then
                set tk_expired to push(tk_expired, tk_connection.id)
                set tk_server to bump_stat(tk_server, "pending_expired", 1)
                set tk_server to bump_stat(tk_server, "connections_closed", 1)
            else
                set tk_remaining to push(tk_remaining, tk_connection)
            end
        end
        set tk_server.connections to tk_remaining
        set tk_stale to []
        set tk_sessions to []
        for each tk_session in tk_server.sessions
            if tk_session.closed is no and (tk_session.state is "await_auth" or tk_session.state is "await_hello" or tk_session.state is "await_accept") then
                if tk_server.clock - tk_session.created >= tk_server.config.handshake_timeout then
                    set tk_session.state to "closed"
                    set tk_session.closed to yes
                    set tk_session.close_reason to "handshake timeout"
                    set tk_server to bump_stat(tk_server, "sessions_closed", 1)
                    set tk_expired to push(tk_expired, tk_session.id)
                end
            else if tk_session.closed is no and tk_session.role is "control" and tk_session.state is "active" and tk_server.config.idle_timeout > 0 then
                if tk_server.clock - tk_session.last_seen >= tk_server.config.idle_timeout then
                    set tk_stale to push(tk_stale, tk_session.id)
                end
            end
            set tk_sessions to push(tk_sessions, tk_session)
        end
        set tk_server.sessions to tk_sessions
        for each tk_stale_id in tk_stale
            set tk_closed_session to close_session(tk_server, tk_stale_id, "heartbeat timeout")
            set tk_server to tk_closed_session.server
            set tk_expired to push(tk_expired, tk_stale_id)
        end
        set tk_reap to []
        for each tk_open in tk_server.connections
            if tk_open.state is not "pending" then
                set tk_reap_reason to ""
                if tk_server.config.connection_idle_timeout > 0 and tk_server.clock - tk_open.last_activity >= tk_server.config.connection_idle_timeout then
                    set tk_reap_reason to "connection idle timeout"
                else if tk_server.config.max_connection_lifetime > 0 and tk_server.clock - tk_open.created >= tk_server.config.max_connection_lifetime then
                    set tk_reap_reason to "connection lifetime exceeded"
                end
                if tk_reap_reason is not "" then
                    set tk_reap to push(tk_reap, {id: tk_open.id, reason: tk_reap_reason})
                end
            end
        end
        for each tk_reap_item in tk_reap
            set tk_reaped to close_connection(tk_server, tk_reap_item.id, tk_reap_item.reason)
            set tk_server to tk_reaped.server
            set tk_server to bump_stat(tk_server, "connections_expired", 1)
            set tk_expired to push(tk_expired, tk_reap_item.id)
        end
        set tk_server to prune_closed_sessions(tk_server, tk_server.config.max_sessions)
        give back {server: tk_server, outputs: tk_outputs, expired: tk_expired, errors: tk_errors}
    end
end
