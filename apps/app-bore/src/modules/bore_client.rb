// BoreClient is the transport-free client half of the bore protocol.
//
// It mirrors the Rust client: authenticate (optionally), request a remote port,
// wait for the server's assigned port, then answer every Connection notice by
// opening a fresh accept stream, authenticating again, and sending Accept.  The
// caller injects received bytes and drains the bytes the client would write.
// Raw relay buffers are exposed separately from control frames so a relay can
// deliver them to a local service without losing protocol delimiting.
import BoreText
import BoreProtocol
import BoreAuth
module BoreClient
    constant BC_DEFAULT_MAX_FRAME to 256
    constant BC_DEFAULT_MAX_INPUT to 16384
    constant BC_DEFAULT_MAX_PENDING to 128
    constant BC_DEFAULT_PENDING_TIMEOUT to 10
    constant BC_DEFAULT_HEARTBEAT_TIMEOUT to 15
    constant BC_DEFAULT_HANDSHAKE_TIMEOUT to 10
    constant BC_DEFAULT_MAX_BUFFER to 1048576
    constant BC_DEFAULT_MAX_BUFFER_TOTAL to 67108864
    constant BC_DEFAULT_ACCEPT_IDLE to 300
    constant BC_DEFAULT_MAX_SESSIONS to 4096
    to new_stats(ns_marker)
        import BoreText
        import BoreProtocol
        import BoreAuth
        give back {control_connected: 0, hello_received: 0, heartbeats: 0, connections_notified: 0, connections_accepted: 0, connections_ignored: 0, pending_expired: 0, accept_expired: 0, handshake_failures: 0, stale_closes: 0, bytes_to_server: 0, bytes_to_local: 0, buffer_overflows: 0}
    end
    to normalize_config(nc_options)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set nc_local_port to 0
        if is_record(nc_options) and is_number(nc_options.local_port) then
            set nc_local_port to floor(nc_options.local_port)
        end
        set nc_remote_port to 0
        if is_record(nc_options) and is_number(nc_options.remote_port) then
            set nc_remote_port to floor(nc_options.remote_port)
        end
        if nc_remote_port < 0 then
            set nc_remote_port to 0
        end
        if nc_remote_port > 65535 then
            set nc_remote_port to 0
        end
        set nc_local_host to "localhost"
        if is_record(nc_options) and is_text(nc_options.local_host) then
            set nc_local_host to nc_options.local_host
        end
        set nc_to to ""
        if is_record(nc_options) and is_text(nc_options.server_addr) then
            set nc_to to nc_options.server_addr
        end
        set nc_max_pending to BC_DEFAULT_MAX_PENDING
        set nc_pending_timeout to BC_DEFAULT_PENDING_TIMEOUT
        set nc_heartbeat_timeout to BC_DEFAULT_HEARTBEAT_TIMEOUT
        set nc_handshake_timeout to BC_DEFAULT_HANDSHAKE_TIMEOUT
        set nc_max_frame to BC_DEFAULT_MAX_FRAME
        set nc_max_input to BC_DEFAULT_MAX_INPUT
        set nc_max_buffer to BC_DEFAULT_MAX_BUFFER
        set nc_max_buffer_total to BC_DEFAULT_MAX_BUFFER_TOTAL
        set nc_accept_idle to BC_DEFAULT_ACCEPT_IDLE
        set nc_max_sessions to BC_DEFAULT_MAX_SESSIONS
        if is_record(nc_options) then
            if is_number(nc_options.max_pending) then
                set nc_max_pending to BoreText.positive_count(nc_options.max_pending, BC_DEFAULT_MAX_PENDING)
            end
            if is_number(nc_options.pending_timeout) then
                set nc_pending_timeout to BoreText.non_negative(nc_options.pending_timeout, BC_DEFAULT_PENDING_TIMEOUT)
            end
            if is_number(nc_options.heartbeat_timeout) then
                set nc_heartbeat_timeout to BoreText.non_negative(nc_options.heartbeat_timeout, BC_DEFAULT_HEARTBEAT_TIMEOUT)
            end
            if is_number(nc_options.handshake_timeout) then
                set nc_handshake_timeout to BoreText.non_negative(nc_options.handshake_timeout, BC_DEFAULT_HANDSHAKE_TIMEOUT)
            end
            if is_number(nc_options.max_frame) then
                set nc_max_frame to BoreText.positive_count(nc_options.max_frame, BC_DEFAULT_MAX_FRAME)
            end
            if is_number(nc_options.max_input) then
                set nc_max_input to BoreText.positive_count(nc_options.max_input, BC_DEFAULT_MAX_INPUT)
            end
            if is_number(nc_options.max_buffer) then
                set nc_max_buffer to BoreText.positive_count(nc_options.max_buffer, BC_DEFAULT_MAX_BUFFER)
            end
            if is_number(nc_options.max_buffer_total) then
                set nc_max_buffer_total to BoreText.positive_count(nc_options.max_buffer_total, BC_DEFAULT_MAX_BUFFER_TOTAL)
            end
            if is_number(nc_options.accept_idle_timeout) then
                set nc_accept_idle to BoreText.non_negative(nc_options.accept_idle_timeout, BC_DEFAULT_ACCEPT_IDLE)
            end
            if is_number(nc_options.max_sessions) then
                set nc_max_sessions to BoreText.positive_count(nc_options.max_sessions, BC_DEFAULT_MAX_SESSIONS)
            end
        end
        if nc_max_frame > nc_max_input then
            set nc_max_input to nc_max_frame
        end
        give back {local_host: nc_local_host, local_port: nc_local_port, remote_port: nc_remote_port, server_addr: nc_to, max_pending: nc_max_pending, pending_timeout: nc_pending_timeout, heartbeat_timeout: nc_heartbeat_timeout, handshake_timeout: nc_handshake_timeout, max_frame: nc_max_frame, max_input: nc_max_input, max_buffer: nc_max_buffer, max_buffer_total: nc_max_buffer_total, accept_idle_timeout: nc_accept_idle, max_sessions: nc_max_sessions}
    end
    to new_client(nc_options)
        import BoreText
        import BoreProtocol
        import BoreAuth
        if not is_record(nc_options) then
            set nc_options to {}
        end
        set nc_config to normalize_config(nc_options)
        if nc_config.local_port < 1 or nc_config.local_port > 65535 then
            give back {ok: no, client: nothing, message: "local port must be between 1 and 65535"}
        end
        set nc_auth to nothing
        set nc_require_auth to no
        if is_record(nc_options) and BoreText.list_contains(keys(nc_options), "secret") then
            if not is_text(nc_options.secret) then
                give back {ok: no, client: nothing, message: "secret must be text"}
            end
            set nc_auth_result to BoreAuth.new_authenticator(nc_options.secret)
            if nc_auth_result.ok is yes then
                set nc_auth to nc_auth_result.authenticator
                set nc_require_auth to yes
            else
                give back {ok: no, client: nothing, message: nc_auth_result.message}
            end
        end
        set nc_client to {config: nc_config, auth: nc_auth, require_auth: nc_require_auth, state: "new", clock: 0, remote_port: nothing, control_session: nothing, sessions: [], pending: [], next_session: 1, buffer: "", errors: [], to_send: [], last_heartbeat: 0, closed_reason: "", stats: new_stats(0)}
        give back {ok: yes, client: nc_client, message: ""}
    end
    to live_session_count(lsc_client)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set lsc_count to 0
        for each lsc_session in lsc_client.sessions
            if lsc_session.closed is no then
                set lsc_count to lsc_count + 1
            end
        end
        give back lsc_count
    end
    to buffered_bytes(hbb_client)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set hbb_total to 0
        for each hbb_session in hbb_client.sessions
            if is_number(hbb_session.to_local_bytes) then
                set hbb_total to hbb_total + hbb_session.to_local_bytes
            end
            if is_number(hbb_session.to_server_bytes) then
                set hbb_total to hbb_total + hbb_session.to_server_bytes
            end
        end
        give back hbb_total
    end
    to client_status(hcs_client)
        import BoreText
        import BoreProtocol
        import BoreAuth
        give back {clock: hcs_client.clock, state: hcs_client.state, remote_port: hcs_client.remote_port, live_sessions: live_session_count(hcs_client), sessions: length(hcs_client.sessions), pending_connections: length(hcs_client.pending), buffered_bytes: buffered_bytes(hcs_client), last_heartbeat: hcs_client.last_heartbeat, require_auth: hcs_client.require_auth, stats: hcs_client.stats, closed_reason: hcs_client.closed_reason}
    end
    to prune_closed_accepts(pca_client)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set pca_list to []
        for each pca_session in pca_client.sessions
            if not (pca_session.role is "accept" and pca_session.closed is yes) then
                set pca_list to push(pca_list, pca_session)
            end
        end
        set pca_client.sessions to pca_list
        give back pca_client
    end
    to bump_stat(bs_client, bs_key, bs_amount)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set bs_stats to bs_client.stats
        if bs_key is "control_connected" then
            set bs_stats.control_connected to bs_stats.control_connected + bs_amount
        else if bs_key is "hello_received" then
            set bs_stats.hello_received to bs_stats.hello_received + bs_amount
        else if bs_key is "heartbeats" then
            set bs_stats.heartbeats to bs_stats.heartbeats + bs_amount
        else if bs_key is "connections_notified" then
            set bs_stats.connections_notified to bs_stats.connections_notified + bs_amount
        else if bs_key is "connections_accepted" then
            set bs_stats.connections_accepted to bs_stats.connections_accepted + bs_amount
        else if bs_key is "connections_ignored" then
            set bs_stats.connections_ignored to bs_stats.connections_ignored + bs_amount
        else if bs_key is "pending_expired" then
            set bs_stats.pending_expired to bs_stats.pending_expired + bs_amount
        else if bs_key is "accept_expired" then
            set bs_stats.accept_expired to bs_stats.accept_expired + bs_amount
        else if bs_key is "handshake_failures" then
            set bs_stats.handshake_failures to bs_stats.handshake_failures + bs_amount
        else if bs_key is "stale_closes" then
            set bs_stats.stale_closes to bs_stats.stale_closes + bs_amount
        else if bs_key is "bytes_to_server" then
            set bs_stats.bytes_to_server to bs_stats.bytes_to_server + bs_amount
        else if bs_key is "bytes_to_local" then
            set bs_stats.bytes_to_local to bs_stats.bytes_to_local + bs_amount
        else if bs_key is "buffer_overflows" then
            set bs_stats.buffer_overflows to bs_stats.buffer_overflows + bs_amount
        end
        set bs_client.stats to bs_stats
        give back bs_client
    end
    to find_session(fs_client, fs_id)
        import BoreText
        import BoreProtocol
        import BoreAuth
        for each fs_session in fs_client.sessions
            if fs_session.id is fs_id then
                give back fs_session
            end
        end
        give back nothing
    end
    to replace_session(rs_client, rs_session)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set rs_list to []
        set rs_done to no
        for each rs_existing in rs_client.sessions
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
        set rs_client.sessions to rs_list
        give back rs_client
    end
    to find_pending(fp_client, fp_id)
        import BoreText
        import BoreProtocol
        import BoreAuth
        for each fp_entry in fp_client.pending
            if fp_entry.id is fp_id then
                give back fp_entry
            end
        end
        give back nothing
    end
    to remove_pending(rp_client, rp_id)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set rp_list to []
        for each rp_entry in rp_client.pending
            if rp_entry.id is not rp_id then
                set rp_list to push(rp_list, rp_entry)
            end
        end
        set rp_client.pending to rp_list
        give back rp_client
    end
    to new_session(ns_client, ns_role, ns_connection_id)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set ns_client to prune_closed_accepts(ns_client)
        set ns_id to "c" + to_text(ns_client.next_session)
        set ns_client.next_session to ns_client.next_session + 1
        set ns_state to "await_challenge"
        if ns_client.require_auth is no then
            set ns_state to "await_hello"
            if ns_role is "accept" then
                set ns_state to "proxying"
            end
        end
        set ns_session to {id: ns_id, role: ns_role, state: ns_state, connection_id: ns_connection_id, challenge: nothing, created: ns_client.clock, last_seen: ns_client.clock, last_activity: ns_client.clock, buffer: "", to_send: [], to_local: [], to_server: [], to_local_bytes: 0, to_server_bytes: 0, bytes_to_local: 0, bytes_to_server: 0, errors: [], closed: no, close_reason: ""}
        set ns_client.sessions to push(ns_client.sessions, ns_session)
        give back {client: ns_client, session: ns_session}
    end
    to drain_session(ds_client, ds_session)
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
            set ds_client to replace_session(ds_client, ds_session)
        end
        give back {client: ds_client, session: ds_session, output: ds_encoded.wire, errors: ds_encoded.errors}
    end
    to close_accept(ca_client, ca_id, ca_reason)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set ca_session to find_session(ca_client, ca_id)
        if ca_session is nothing then
            give back {ok: no, client: ca_client, session: nothing, message: "unknown accept session"}
        end
        set ca_session.state to "closed"
        set ca_session.closed to yes
        set ca_session.close_reason to ca_reason
        set ca_session.to_local to []
        set ca_session.to_server to []
        set ca_session.to_local_bytes to 0
        set ca_session.to_server_bytes to 0
        set ca_client to replace_session(ca_client, ca_session)
        give back {ok: yes, client: ca_client, session: ca_session, message: ""}
    end
    to close_client(cc_client, cc_reason)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set cc_client.state to "closed"
        set cc_client.closed_reason to cc_reason
        set cc_sessions to []
        for each cc_session in cc_client.sessions
            if cc_session.closed is no then
                set cc_session.state to "closed"
                set cc_session.closed to yes
                set cc_session.close_reason to cc_reason
            end
            set cc_sessions to push(cc_sessions, cc_session)
        end
        set cc_client.sessions to cc_sessions
        set cc_client.pending to []
        give back cc_client
    end
    to append_error(ae_client, ae_session, ae_message)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set ae_safe to BoreText.safe_message(ae_message, 200)
        set ae_client.errors to push(ae_client.errors, ae_safe)
        if is_record(ae_session) then
            set ae_session.errors to push(ae_session.errors, ae_safe)
        end
        give back ae_client
    end
    to process_control(pc_client, pc_session, pc_message)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set pc_state to pc_client.state
        if pc_state is "await_challenge" then
            if pc_message.kind is not "challenge" then
                set pc_client to bump_stat(pc_client, "handshake_failures", 1)
                set pc_client to append_error(pc_client, pc_session, "expected an authentication challenge")
                set pc_session.state to "closed"
                set pc_session.closed to yes
                set pc_session.close_reason to "expected an authentication challenge"
                set pc_client.state to "closed"
                set pc_client.closed_reason to "expected an authentication challenge"
                give back {ok: no, client: replace_session(pc_client, pc_session), session: pc_session, message: pc_session.close_reason}
            end
            set pc_session.challenge to pc_message.id
            set pc_tag to BoreAuth.answer(pc_client.auth, pc_message.id)
            set pc_session.to_send to push(pc_session.to_send, BoreProtocol.authenticate_message(pc_tag))
            set pc_session.to_send to push(pc_session.to_send, BoreProtocol.hello_message(pc_client.config.remote_port))
            set pc_client.state to "await_hello"
            set pc_session.state to "await_hello"
            give back {ok: yes, client: replace_session(pc_client, pc_session), session: pc_session, message: ""}
        end
        if pc_state is "await_hello" then
            if pc_message.kind is "error" then
                set pc_client to append_error(pc_client, pc_session, pc_message.message)
                set pc_client to bump_stat(pc_client, "handshake_failures", 1)
                set pc_client.state to "closed"
                set pc_client.closed_reason to pc_message.message
                set pc_session.state to "closed"
                set pc_session.closed to yes
                set pc_session.close_reason to pc_message.message
                give back {ok: no, client: replace_session(pc_client, pc_session), session: pc_session, message: pc_message.message}
            end
            if pc_message.kind is not "hello" then
                set pc_client to bump_stat(pc_client, "handshake_failures", 1)
                set pc_client to append_error(pc_client, pc_session, "unexpected initial non-hello message")
                set pc_client.state to "closed"
                set pc_client.closed_reason to "unexpected initial non-hello message"
                set pc_session.state to "closed"
                set pc_session.closed to yes
                set pc_session.close_reason to "unexpected initial non-hello message"
                give back {ok: no, client: replace_session(pc_client, pc_session), session: pc_session, message: pc_session.close_reason}
            end
            if pc_message.port < 1 or pc_message.port > 65535 then
                set pc_client to bump_stat(pc_client, "handshake_failures", 1)
                set pc_client to append_error(pc_client, pc_session, "server returned an invalid public port")
                set pc_client.state to "closed"
                set pc_client.closed_reason to "server returned an invalid public port"
                set pc_session.state to "closed"
                set pc_session.closed to yes
                set pc_session.close_reason to "server returned an invalid public port"
                give back {ok: no, client: replace_session(pc_client, pc_session), session: pc_session, message: pc_session.close_reason}
            end
            set pc_client.remote_port to pc_message.port
            set pc_client.state to "active"
            set pc_client.last_heartbeat to pc_client.clock
            set pc_session.state to "active"
            set pc_client to bump_stat(pc_client, "control_connected", 1)
            set pc_client to bump_stat(pc_client, "hello_received", 1)
            give back {ok: yes, client: replace_session(pc_client, pc_session), session: pc_session, message: ""}
        end
        if pc_state is "active" then
            if pc_message.kind is "heartbeat" then
                set pc_client.last_heartbeat to pc_client.clock
                set pc_client to bump_stat(pc_client, "heartbeats", 1)
                set pc_session.to_send to push(pc_session.to_send, BoreProtocol.heartbeat_message(0))
                give back {ok: yes, client: replace_session(pc_client, pc_session), session: pc_session, message: ""}
            end
            if pc_message.kind is "connection" then
                if find_pending(pc_client, pc_message.id) is not nothing then
                    set pc_client to bump_stat(pc_client, "connections_ignored", 1)
                    give back {ok: yes, client: replace_session(pc_client, pc_session), session: pc_session, message: ""}
                end
                if length(pc_client.pending) >= pc_client.config.max_pending then
                    set pc_client to bump_stat(pc_client, "connections_ignored", 1)
                    set pc_client to append_error(pc_client, pc_session, "too many pending connections")
                    give back {ok: no, client: replace_session(pc_client, pc_session), session: pc_session, message: "too many pending connections"}
                end
                set pc_client.pending to push(pc_client.pending, {id: pc_message.id, created: pc_client.clock})
                set pc_client to bump_stat(pc_client, "connections_notified", 1)
                give back {ok: yes, client: replace_session(pc_client, pc_session), session: pc_session, message: ""}
            end
            if pc_message.kind is "error" then
                set pc_client to append_error(pc_client, pc_session, pc_message.message)
                give back {ok: no, client: replace_session(pc_client, pc_session), session: pc_session, message: pc_message.message}
            end
            set pc_client to append_error(pc_client, pc_session, "unexpected message on active control connection")
            give back {ok: yes, client: replace_session(pc_client, pc_session), session: pc_session, message: "unexpected message on active control connection"}
        end
        give back {ok: no, client: pc_client, session: pc_session, message: "client is not connected"}
    end
    to start(client, remote_addr)
        import BoreText
        import BoreProtocol
        import BoreAuth
        if client.state is not "new" then
            give back {ok: no, client: client, session: nothing, output: "", message: "client has already been started"}
        end
        set st_made to new_session(client, "control", nothing)
        set st_client to st_made.client
        set st_session to st_made.session
        set st_session.state to "await_challenge"
        if st_client.require_auth is no then
            set st_session.state to "await_hello"
            set st_session.to_send to push(st_session.to_send, BoreProtocol.hello_message(st_client.config.remote_port))
            set st_client.state to "await_hello"
        else
            set st_client.state to "await_challenge"
        end
        set st_client.control_session to st_session.id
        set st_client to replace_session(st_client, st_session)
        set st_drained to drain_session(st_client, st_session)
        give back {ok: yes, client: st_drained.client, session: st_drained.session, output: st_drained.output, message: ""}
    end
    to feed_control(fc_client, fc_chunk)
        import BoreText
        import BoreProtocol
        import BoreAuth
        if fc_client.control_session is nothing then
            give back {ok: no, client: fc_client, session: nothing, messages: [], output: "", errors: ["client has not started"], closed: no, message: "client has not started"}
        end
        set fc_session to find_session(fc_client, fc_client.control_session)
        if fc_session is nothing then
            give back {ok: no, client: fc_client, session: nothing, messages: [], output: "", errors: ["control session is missing"], closed: no, message: "control session is missing"}
        end
        if fc_session.closed is yes then
            give back {ok: no, client: fc_client, session: fc_session, messages: [], output: "", errors: ["control session is closed"], closed: yes, message: "control session is closed"}
        end
        if is_text(fc_chunk) then
            set fc_session.buffer to fc_session.buffer + fc_chunk
        end
        set fc_messages to []
        set fc_errors to []
        set fc_closed to no
        set fc_reason to ""
        set fc_running to yes
        while fc_running is yes
            if fc_session.buffer is "" then
                set fc_running to no
            else
                set fc_parsed to BoreProtocol.parse_frame(fc_session.buffer, fc_client.config.max_frame)
                if fc_parsed.need_more is yes then
                    if BoreText.byte_length(fc_session.buffer) > fc_client.config.max_input then
                        set fc_errors to push(fc_errors, "input buffer exceeds size limit")
                        set fc_closed to yes
                        set fc_reason to "input buffer exceeds size limit"
                    end
                    set fc_running to no
                else
                    if fc_parsed.ok is no then
                        set fc_errors to push(fc_errors, fc_parsed.message)
                        set fc_closed to yes
                        set fc_reason to fc_parsed.message
                        set fc_running to no
                    else
                        set fc_messages to push(fc_messages, fc_parsed.frame)
                        if fc_parsed.consumed > 0 then
                            set fc_session.buffer to BoreText.slice_safe(fc_session.buffer, fc_parsed.consumed, length(fc_session.buffer) - fc_parsed.consumed)
                        else
                            set fc_session.buffer to ""
                        end
                        set fc_processed to process_control(fc_client, fc_session, fc_parsed.frame)
                        set fc_client to fc_processed.client
                        set fc_session to fc_processed.session
                        if fc_processed.ok is no then
                            set fc_errors to push(fc_errors, fc_processed.message)
                            if fc_client.state is "closed" then
                                set fc_closed to yes
                                set fc_reason to fc_processed.message
                                set fc_running to no
                            end
                        end
                    end
                end
            end
        end
        set fc_session.last_seen to fc_client.clock
        set fc_client to replace_session(fc_client, fc_session)
        set fc_drained to drain_session(fc_client, fc_session)
        set fc_client to fc_drained.client
        set fc_session to fc_drained.session
        if fc_closed is yes then
            set fc_client to close_client(fc_client, fc_reason)
        end
        give back {ok: length(fc_errors) is 0, client: fc_client, session: fc_session, messages: fc_messages, output: fc_drained.output, errors: fc_errors, closed: fc_closed, message: fc_reason}
    end
    to open_accept(oa_client, oa_connection_id)
        import BoreText
        import BoreProtocol
        import BoreAuth
        if oa_client.state is not "active" then
            give back {ok: no, client: oa_client, session: nothing, output: "", message: "client is not connected"}
        end
        set oa_client to prune_closed_accepts(oa_client)
        if length(oa_client.sessions) >= oa_client.config.max_sessions then
            give back {ok: no, client: oa_client, session: nothing, output: "", message: "too many client sessions"}
        end
        set oa_pending to find_pending(oa_client, oa_connection_id)
        if oa_pending is nothing then
            give back {ok: no, client: oa_client, session: nothing, output: "", message: "connection id was not announced or has expired"}
        end
        set oa_client to remove_pending(oa_client, oa_connection_id)
        set oa_made to new_session(oa_client, "accept", oa_connection_id)
        set oa_client to oa_made.client
        set oa_session to oa_made.session
        if oa_client.require_auth is no then
            set oa_session.to_send to push(oa_session.to_send, BoreProtocol.accept_message(oa_connection_id))
            set oa_session.state to "proxying"
            set oa_client to bump_stat(oa_client, "connections_accepted", 1)
        else
            set oa_session.state to "await_challenge"
            set oa_client.state to "active"
        end
        set oa_client to replace_session(oa_client, oa_session)
        set oa_drained to drain_session(oa_client, oa_session)
        give back {ok: yes, client: oa_drained.client, session: oa_drained.session, output: oa_drained.output, message: ""}
    end
    to process_accept(pa_client, pa_session, pa_message)
        import BoreText
        import BoreProtocol
        import BoreAuth
        if pa_session.state is "await_challenge" then
            if pa_message.kind is not "challenge" then
                set pa_session.state to "closed"
                set pa_session.closed to yes
                set pa_session.close_reason to "expected an authentication challenge"
                set pa_client to append_error(pa_client, pa_session, pa_session.close_reason)
                give back {ok: no, client: replace_session(pa_client, pa_session), session: pa_session, message: pa_session.close_reason}
            end
            set pa_session.challenge to pa_message.id
            set pa_tag to BoreAuth.answer(pa_client.auth, pa_message.id)
            set pa_session.to_send to push(pa_session.to_send, BoreProtocol.authenticate_message(pa_tag))
            set pa_session.to_send to push(pa_session.to_send, BoreProtocol.accept_message(pa_session.connection_id))
            set pa_session.state to "proxying"
            set pa_client to bump_stat(pa_client, "connections_accepted", 1)
            give back {ok: yes, client: replace_session(pa_client, pa_session), session: pa_session, message: ""}
        end
        if pa_message.kind is "error" then
            set pa_session.state to "closed"
            set pa_session.closed to yes
            set pa_session.close_reason to pa_message.message
            set pa_client to append_error(pa_client, pa_session, pa_message.message)
            give back {ok: no, client: replace_session(pa_client, pa_session), session: pa_session, message: pa_message.message}
        end
        if pa_session.state is "proxying" then
            set pa_client to append_error(pa_client, pa_session, "unexpected framed message on raw relay stream")
            give back {ok: no, client: replace_session(pa_client, pa_session), session: pa_session, message: "unexpected framed message on raw relay stream"}
        end
        give back {ok: no, client: replace_session(pa_client, pa_session), session: pa_session, message: "unexpected accept stream state"}
    end
    to feed_accept(fa_client, fa_id, fa_chunk)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set fa_session to find_session(fa_client, fa_id)
        if fa_session is nothing then
            give back {ok: no, client: fa_client, session: nothing, messages: [], output: "", local_data: "", errors: ["unknown accept session"], closed: no, message: "unknown accept session"}
        end
        if fa_session.closed is yes then
            give back {ok: no, client: fa_client, session: fa_session, messages: [], output: "", local_data: "", errors: ["accept session is closed"], closed: yes, message: "accept session is closed"}
        end
        if fa_session.state is "proxying" then
            if is_text(fa_chunk) then
                set fa_chunk_bytes to BoreText.byte_length(fa_chunk)
                set fa_projected to buffered_bytes(fa_client) + fa_chunk_bytes
                if fa_projected > fa_client.config.max_buffer_total then
                    set fa_client to bump_stat(fa_client, "buffer_overflows", 1)
                    set fa_closed to close_accept(fa_client, fa_id, "global local buffer overflow")
                    give back {ok: no, client: fa_closed.client, session: fa_closed.session, messages: [], output: "", local_data: "", errors: ["global local buffer overflow"], closed: yes, message: "global local buffer overflow"}
                end
                if fa_session.to_local_bytes + fa_chunk_bytes > fa_client.config.max_buffer then
                    set fa_client to bump_stat(fa_client, "buffer_overflows", 1)
                    set fa_closed to close_accept(fa_client, fa_id, "local buffer overflow")
                    give back {ok: no, client: fa_closed.client, session: fa_closed.session, messages: [], output: "", local_data: "", errors: ["local buffer overflow"], closed: yes, message: "local buffer overflow"}
                end
                set fa_session.to_local to push(fa_session.to_local, fa_chunk)
                set fa_session.to_local_bytes to fa_session.to_local_bytes + fa_chunk_bytes
                set fa_session.bytes_to_local to fa_session.bytes_to_local + fa_chunk_bytes
                set fa_session.last_activity to fa_client.clock
                set fa_client to bump_stat(fa_client, "bytes_to_local", fa_chunk_bytes)
            end
            set fa_client to replace_session(fa_client, fa_session)
            give back {ok: yes, client: fa_client, session: fa_session, messages: [], output: "", local_data: "", errors: [], closed: no, message: ""}
        end
        if is_text(fa_chunk) then
            set fa_session.buffer to fa_session.buffer + fa_chunk
        end
        set fa_messages to []
        set fa_errors to []
        set fa_closed to no
        set fa_reason to ""
        set fa_running to yes
        while fa_running is yes
            if fa_session.buffer is "" then
                set fa_running to no
            else
                set fa_parsed to BoreProtocol.parse_frame(fa_session.buffer, fa_client.config.max_frame)
                if fa_parsed.need_more is yes then
                    if BoreText.byte_length(fa_session.buffer) > fa_client.config.max_input then
                        set fa_errors to push(fa_errors, "input buffer exceeds size limit")
                        set fa_closed to yes
                        set fa_reason to "input buffer exceeds size limit"
                    end
                    set fa_running to no
                else
                    if fa_parsed.ok is no then
                        set fa_errors to push(fa_errors, fa_parsed.message)
                        set fa_closed to yes
                        set fa_reason to fa_parsed.message
                        set fa_running to no
                    else
                        set fa_messages to push(fa_messages, fa_parsed.frame)
                        if fa_parsed.consumed > 0 then
                            set fa_session.buffer to BoreText.slice_safe(fa_session.buffer, fa_parsed.consumed, length(fa_session.buffer) - fa_parsed.consumed)
                        else
                            set fa_session.buffer to ""
                        end
                        set fa_processed to process_accept(fa_client, fa_session, fa_parsed.frame)
                        set fa_client to fa_processed.client
                        set fa_session to fa_processed.session
                        if fa_processed.ok is no then
                            set fa_errors to push(fa_errors, fa_processed.message)
                            set fa_closed to yes
                            set fa_reason to fa_processed.message
                            set fa_running to no
                        else if fa_session.state is "proxying" then
                            if fa_session.buffer is not "" then
                                set fa_left_bytes to BoreText.byte_length(fa_session.buffer)
                                set fa_left_projected to buffered_bytes(fa_client) + fa_left_bytes
                                if fa_left_projected > fa_client.config.max_buffer_total or fa_session.to_local_bytes + fa_left_bytes > fa_client.config.max_buffer then
                                    set fa_client to bump_stat(fa_client, "buffer_overflows", 1)
                                    set fa_errors to push(fa_errors, "local buffer overflow")
                                    set fa_closed to yes
                                    set fa_reason to "local buffer overflow"
                                    set fa_running to no
                                else
                                    set fa_session.to_local to push(fa_session.to_local, fa_session.buffer)
                                    set fa_session.to_local_bytes to fa_session.to_local_bytes + fa_left_bytes
                                    set fa_session.bytes_to_local to fa_session.bytes_to_local + fa_left_bytes
                                    set fa_session.last_activity to fa_client.clock
                                    set fa_client to bump_stat(fa_client, "bytes_to_local", fa_left_bytes)
                                    set fa_session.buffer to ""
                                end
                            end
                            set fa_running to no
                        end
                    end
                end
            end
        end
        set fa_client to replace_session(fa_client, fa_session)
        set fa_drained to drain_session(fa_client, fa_session)
        set fa_client to fa_drained.client
        set fa_session to fa_drained.session
        if fa_closed is yes then
            set fa_closed_result to close_accept(fa_client, fa_id, fa_reason)
            set fa_client to fa_closed_result.client
            if fa_closed_result.session is not nothing then
                set fa_session to fa_closed_result.session
            end
        end
        give back {ok: length(fa_errors) is 0, client: fa_client, session: fa_session, messages: fa_messages, output: fa_drained.output, local_data: "", errors: fa_errors, closed: fa_closed, message: fa_reason}
    end
    to accept_reply(ar_client, ar_id, ar_data)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set ar_session to find_session(ar_client, ar_id)
        if ar_session is nothing then
            give back {ok: no, client: ar_client, session: nothing, message: "unknown accept session"}
        end
        if ar_session.state is not "proxying" then
            give back {ok: no, client: ar_client, session: ar_session, message: "accept session is not proxying"}
        end
        if not is_text(ar_data) then
            give back {ok: no, client: ar_client, session: ar_session, message: "relay data must be text"}
        end
        set ar_data_bytes to BoreText.byte_length(ar_data)
        set ar_projected to buffered_bytes(ar_client) + ar_data_bytes
        if ar_projected > ar_client.config.max_buffer_total then
            set ar_client to bump_stat(ar_client, "buffer_overflows", 1)
            set ar_closed to close_accept(ar_client, ar_id, "global server buffer overflow")
            give back {ok: no, client: ar_closed.client, session: ar_closed.session, message: "global server buffer overflow"}
        end
        if ar_session.to_server_bytes + ar_data_bytes > ar_client.config.max_buffer then
            set ar_client to bump_stat(ar_client, "buffer_overflows", 1)
            set ar_closed to close_accept(ar_client, ar_id, "server buffer overflow")
            give back {ok: no, client: ar_closed.client, session: ar_closed.session, message: "server buffer overflow"}
        end
        set ar_session.to_server to push(ar_session.to_server, ar_data)
        set ar_session.to_server_bytes to ar_session.to_server_bytes + ar_data_bytes
        set ar_session.bytes_to_server to ar_session.bytes_to_server + ar_data_bytes
        set ar_session.last_activity to ar_client.clock
        set ar_client to bump_stat(ar_client, "bytes_to_server", ar_data_bytes)
        set ar_client to replace_session(ar_client, ar_session)
        give back {ok: yes, client: ar_client, session: ar_session, message: ""}
    end
    to accept_take(at_client, at_id, at_side)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set at_session to find_session(at_client, at_id)
        if at_session is nothing then
            give back {ok: no, client: at_client, session: nothing, data: [], text: "", message: "unknown accept session"}
        end
        if not is_text(at_side) then
            give back {ok: no, client: at_client, session: at_session, data: [], text: "", message: "side must be local or server"}
        end
        set at_side_ok to lowercase(at_side)
        if at_side_ok is "local" then
            set at_data to at_session.to_local
            set at_session.to_local to []
            set at_session.to_local_bytes to 0
        else if at_side_ok is "server" then
            set at_data to at_session.to_server
            set at_session.to_server to []
            set at_session.to_server_bytes to 0
        else
            give back {ok: no, client: at_client, session: at_session, data: [], text: "", message: "side must be local or server"}
        end
        set at_text to join(at_data, "")
        set at_client to replace_session(at_client, at_session)
        give back {ok: yes, client: at_client, session: at_session, data: at_data, text: at_text, message: ""}
    end
    to tick(tk_client, tk_seconds)
        import BoreText
        import BoreProtocol
        import BoreAuth
        set tk_delta to tk_seconds
        if not is_number(tk_delta) or tk_delta < 0 then
            set tk_delta to 0
        end
        set tk_client.clock to tk_client.clock + tk_delta
        set tk_expired to []
        set tk_errors to []
        set tk_remaining to []
        for each tk_entry in tk_client.pending
            if tk_client.clock - tk_entry.created >= tk_client.config.pending_timeout then
                set tk_expired to push(tk_expired, tk_entry.id)
                set tk_client to bump_stat(tk_client, "pending_expired", 1)
            else
                set tk_remaining to push(tk_remaining, tk_entry)
            end
        end
        set tk_client.pending to tk_remaining
        if tk_client.state is "active" and tk_client.config.heartbeat_timeout > 0 then
            if tk_client.clock - tk_client.last_heartbeat > tk_client.config.heartbeat_timeout then
                set tk_client to bump_stat(tk_client, "stale_closes", 1)
                set tk_expired to push(tk_expired, "control heartbeat timeout")
                set tk_client to close_client(tk_client, "control heartbeat timeout")
            end
        end
        if tk_client.state is "await_challenge" or tk_client.state is "await_hello" then
            if tk_client.control_session is not nothing then
                set tk_control to find_session(tk_client, tk_client.control_session)
                if tk_control is not nothing and tk_control.closed is no then
                    if tk_client.clock - tk_control.created >= tk_client.config.handshake_timeout then
                        set tk_client to bump_stat(tk_client, "handshake_failures", 1)
                        set tk_expired to push(tk_expired, "control handshake timeout")
                        set tk_client to close_client(tk_client, "control handshake timeout")
                    end
                end
            end
        end
        set tk_sessions to []
        for each tk_session in tk_client.sessions
            if tk_session.closed is no and tk_session.state is "await_challenge" then
                if tk_client.clock - tk_session.created >= tk_client.config.handshake_timeout then
                    set tk_session.state to "closed"
                    set tk_session.closed to yes
                    set tk_session.close_reason to "accept handshake timeout"
                    set tk_expired to push(tk_expired, tk_session.id)
                end
            end
            set tk_sessions to push(tk_sessions, tk_session)
        end
        set tk_client.sessions to tk_sessions
        set tk_idle_accepts to []
        if tk_client.config.accept_idle_timeout > 0 then
            for each tk_live_session in tk_client.sessions
                if tk_live_session.closed is no and tk_live_session.role is "accept" then
                    if tk_client.clock - tk_live_session.last_activity >= tk_client.config.accept_idle_timeout then
                        set tk_idle_accepts to push(tk_idle_accepts, tk_live_session.id)
                    end
                end
            end
        end
        for each tk_idle_id in tk_idle_accepts
            set tk_idle_closed to close_accept(tk_client, tk_idle_id, "accept idle timeout")
            set tk_client to tk_idle_closed.client
            set tk_client to bump_stat(tk_client, "accept_expired", 1)
            set tk_expired to push(tk_expired, tk_idle_id)
        end
        set tk_client to prune_closed_accepts(tk_client)
        give back {client: tk_client, outputs: [], expired: tk_expired, errors: tk_errors}
    end
end
