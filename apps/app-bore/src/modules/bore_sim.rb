// BoreSim wires the server and client models together with deterministic
// in-memory public and local endpoints.  It is the integration layer used to
// prove that a byte written on the public port reaches the local service and
// that its reply comes back through the accepted tunnel connection.
import BoreServer
import BoreClient
module BoreSim
    constant BSM_MAX_EXCHANGES to 32
    to new_sim(ns_options)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        set ns_server_options to {}
        set ns_client_options to {}
        if is_record(ns_options) then
            if is_record(ns_options.server) then
                set ns_server_options to ns_options.server
            end
            if is_record(ns_options.client) then
                set ns_client_options to ns_options.client
            end
            if is_record(ns_options.server) is no then
                set ns_server_options to ns_options
            end
            if is_record(ns_options.client) is no then
                set ns_client_options to ns_options
            end
        end
        set ns_server to BoreServer.new_server(ns_server_options)
        if ns_server.ok is no then
            give back {ok: no, sim: nothing, message: ns_server.message}
        end
        set ns_client_result to BoreClient.new_client(ns_client_options)
        if ns_client_result.ok is no then
            give back {ok: no, sim: nothing, message: ns_client_result.message}
        end
        give back {ok: yes, sim: {server: ns_server, client: ns_client_result.client, control_id: nothing, accept: nothing, local_services: [], transcript: [], errors: [], started: no, message: ""}, message: ""}
    end
    to add_local_service(als_sim, als_port, als_behavior)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        set als_services to []
        set als_replaced to no
        for each als_service in als_sim.local_services
            if als_service.port is als_port then
                set als_services to push(als_services, {port: als_port, behavior: als_behavior})
                set als_replaced to yes
            else
                set als_services to push(als_services, als_service)
            end
        end
        if als_replaced is no then
            set als_services to push(als_services, {port: als_port, behavior: als_behavior})
        end
        set als_sim.local_services to als_services
        give back als_sim
    end
    to find_local_service(fls_sim, fls_port)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        for each fls_service in fls_sim.local_services
            if fls_service.port is fls_port then
                give back fls_service
            end
        end
        give back nothing
    end
    to echo_behavior(eb_prefix, eb_suffix)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        give back {kind: "echo", prefix: eb_prefix, suffix: eb_suffix}
    end
    to service_response(sr_sim, sr_data)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        set sr_service to find_local_service(sr_sim, sr_sim.client.config.local_port)
        if sr_service is nothing then
            give back sr_data
        end
        set sr_behavior to sr_service.behavior
        if not is_record(sr_behavior) then
            give back sr_data
        end
        if sr_behavior.kind is "upper" then
            give back uppercase(sr_data)
        else if sr_behavior.kind is "silent" then
            give back ""
        end
        set sr_prefix to ""
        if is_text(sr_behavior.prefix) then
            set sr_prefix to sr_behavior.prefix
        end
        set sr_suffix to ""
        if is_text(sr_behavior.suffix) then
            set sr_suffix to sr_behavior.suffix
        end
        give back sr_prefix + sr_data + sr_suffix
    end
    to transcript_record(tr_kind, tr_detail)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        give back {kind: tr_kind, detail: tr_detail}
    end
    to pump_start(ps_sim)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        set ps_server to ps_sim.server
        set ps_client to ps_sim.client
        set ps_control to BoreServer.open_control(ps_server, "client")
        if ps_control.ok is no then
            set ps_sim.errors to push(ps_sim.errors, ps_control.message)
            give back ps_sim
        end
        set ps_server to ps_control.server
        set ps_sim.control_id to ps_control.session.id
        set ps_client_start to BoreClient.start(ps_client, "server")
        if ps_client_start.ok is no then
            set ps_sim.errors to push(ps_sim.errors, ps_client_start.message)
            give back ps_sim
        end
        set ps_client to ps_client_start.client
        set ps_from_client to ps_client_start.output
        set ps_from_server to ps_control.output
        set ps_round to 0
        while ps_round < BSM_MAX_EXCHANGES
            if ps_from_client is not "" then
                set ps_feed to BoreServer.feed_session(ps_server, ps_sim.control_id, ps_from_client)
                set ps_server to ps_feed.server
                set ps_from_client to ""
                if ps_feed.output is not "" then
                    set ps_from_server to ps_from_server + ps_feed.output
                end
                if ps_feed.ok is no then
                    set ps_sim.errors to push(ps_sim.errors, ps_feed.message)
                end
            end
            if ps_from_server is not "" then
                set ps_cfeed to BoreClient.feed_control(ps_client, ps_from_server)
                set ps_client to ps_cfeed.client
                set ps_from_server to ""
                if ps_cfeed.output is not "" then
                    set ps_from_client to ps_from_client + ps_cfeed.output
                end
                if ps_cfeed.ok is no then
                    set ps_sim.errors to push(ps_sim.errors, ps_cfeed.message)
                end
            end
            if ps_from_client is "" and ps_from_server is "" then
                set ps_round to BSM_MAX_EXCHANGES
            else
                set ps_round to ps_round + 1
            end
        end
        set ps_sim.server to ps_server
        set ps_sim.client to ps_client
        if ps_client.state is "active" then
            set ps_sim.started to yes
            set ps_sim.transcript to push(ps_sim.transcript, transcript_record("connected", to_text(ps_client.remote_port)))
        else
            set ps_sim.errors to push(ps_sim.errors, "tunnel did not become active")
        end
        give back ps_sim
    end
    to start(st_sim)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        if st_sim.started is yes then
            give back st_sim
        end
        give back pump_start(st_sim)
    end
    to pump_accept(pa_sim)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        set pa_server to pa_sim.server
        set pa_client to pa_sim.client
        if pa_client.remote_port is nothing then
            set pa_sim.errors to push(pa_sim.errors, "client has no remote port")
            give back pa_sim
        end
        set pa_public to BoreServer.public_connect(pa_server, pa_client.remote_port, "203.0.113.7")
        set pa_server to pa_public.server
        if pa_public.ok is no then
            set pa_sim.errors to push(pa_sim.errors, pa_public.message)
            give back pa_sim
        end
        set pa_notice to BoreClient.feed_control(pa_client, pa_public.output)
        set pa_client to pa_notice.client
        set pa_open to BoreClient.open_accept(pa_client, pa_public.id)
        set pa_client to pa_open.client
        if pa_open.ok is no then
            set pa_sim.errors to push(pa_sim.errors, pa_open.message)
            give back pa_sim
        end
        set pa_server_accept to BoreServer.open_accept(pa_server, "203.0.113.7")
        set pa_server to pa_server_accept.server
        if pa_server_accept.ok is no then
            set pa_sim.errors to push(pa_sim.errors, pa_server_accept.message)
            give back pa_sim
        end
        set pa_from_client to pa_open.output
        set pa_from_server to pa_server_accept.output
        set pa_round to 0
        while pa_round < BSM_MAX_EXCHANGES
            if pa_from_client is not "" then
                set pa_feed_server to BoreServer.feed_session(pa_server, pa_server_accept.session.id, pa_from_client)
                set pa_server to pa_feed_server.server
                set pa_from_client to ""
                if pa_feed_server.output is not "" then
                    set pa_from_server to pa_from_server + pa_feed_server.output
                end
                if pa_feed_server.ok is no then
                    set pa_sim.errors to push(pa_sim.errors, pa_feed_server.message)
                end
            end
            if pa_from_server is not "" then
                set pa_feed_client to BoreClient.feed_accept(pa_client, pa_open.session.id, pa_from_server)
                set pa_client to pa_feed_client.client
                set pa_from_server to ""
                if pa_feed_client.output is not "" then
                    set pa_from_client to pa_from_client + pa_feed_client.output
                end
                if pa_feed_client.ok is no then
                    set pa_sim.errors to push(pa_sim.errors, pa_feed_client.message)
                end
            end
            if pa_from_client is "" and pa_from_server is "" then
                set pa_round to BSM_MAX_EXCHANGES
            else
                set pa_round to pa_round + 1
            end
        end
        set pa_sim.server to pa_server
        set pa_sim.client to pa_client
        set pa_sim.accept to {connection_id: pa_public.id, server_session: pa_server_accept.session.id, client_session: pa_open.session.id, remote_addr: "203.0.113.7"}
        set pa_sim.transcript to push(pa_sim.transcript, transcript_record("accepted", pa_public.id))
        give back pa_sim
    end
    to accept(ac_sim)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        if ac_sim.accept is not nothing then
            give back ac_sim
        end
        give back pump_accept(ac_sim)
    end
    to send_public(sp_sim, sp_data)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        set sp_sim to accept(sp_sim)
        if sp_sim.accept is nothing then
            give back {ok: no, sim: sp_sim, response: "", message: "no tunnel connection"}
        end
        set sp_conn to sp_sim.accept.connection_id
        set sp_feed_public to BoreServer.connection_feed(sp_sim.server, sp_conn, "public", sp_data)
        set sp_sim.server to sp_feed_public.server
        if sp_feed_public.ok is no then
            set sp_sim.errors to push(sp_sim.errors, sp_feed_public.message)
            give back {ok: no, sim: sp_sim, response: "", message: sp_feed_public.message}
        end
        set sp_take_client to BoreServer.connection_take(sp_sim.server, sp_conn, "client")
        set sp_sim.server to sp_take_client.server
        if sp_take_client.ok is no then
            set sp_sim.errors to push(sp_sim.errors, sp_take_client.message)
            give back {ok: no, sim: sp_sim, response: "", message: sp_take_client.message}
        end
        set sp_feed_client to BoreClient.feed_accept(sp_sim.client, sp_sim.accept.client_session, sp_take_client.text)
        set sp_sim.client to sp_feed_client.client
        if sp_feed_client.ok is no then
            set sp_sim.errors to push(sp_sim.errors, sp_feed_client.message)
            give back {ok: no, sim: sp_sim, response: "", message: sp_feed_client.message}
        end
        set sp_local to BoreClient.accept_take(sp_sim.client, sp_sim.accept.client_session, "local")
        set sp_sim.client to sp_local.client
        if sp_local.ok is no then
            set sp_sim.errors to push(sp_sim.errors, sp_local.message)
            give back {ok: no, sim: sp_sim, response: "", message: sp_local.message}
        end
        set sp_reply to service_response(sp_sim, sp_local.text)
        if sp_reply is not "" then
            set sp_client_reply to BoreClient.accept_reply(sp_sim.client, sp_sim.accept.client_session, sp_reply)
            set sp_sim.client to sp_client_reply.client
            if sp_client_reply.ok is no then
                set sp_sim.errors to push(sp_sim.errors, sp_client_reply.message)
                give back {ok: no, sim: sp_sim, response: "", message: sp_client_reply.message}
            end
            set sp_to_server to BoreClient.accept_take(sp_sim.client, sp_sim.accept.client_session, "server")
            set sp_sim.client to sp_to_server.client
            if sp_to_server.ok is no then
                set sp_sim.errors to push(sp_sim.errors, sp_to_server.message)
                give back {ok: no, sim: sp_sim, response: "", message: sp_to_server.message}
            end
            set sp_feed_server to BoreServer.connection_feed(sp_sim.server, sp_conn, "client", sp_to_server.text)
            set sp_sim.server to sp_feed_server.server
            if sp_feed_server.ok is no then
                set sp_sim.errors to push(sp_sim.errors, sp_feed_server.message)
                give back {ok: no, sim: sp_sim, response: "", message: sp_feed_server.message}
            end
        end
        set sp_take_public to BoreServer.connection_take(sp_sim.server, sp_conn, "public")
        set sp_sim.server to sp_take_public.server
        if sp_take_public.ok is no then
            set sp_sim.errors to push(sp_sim.errors, sp_take_public.message)
            give back {ok: no, sim: sp_sim, response: "", message: sp_take_public.message}
        end
        set sp_response to sp_take_public.text
        set sp_sim.transcript to push(sp_sim.transcript, transcript_record("request", sp_data))
        set sp_sim.transcript to push(sp_sim.transcript, transcript_record("response", sp_response))
        give back {ok: yes, sim: sp_sim, response: sp_response, message: ""}
    end
    to close_public(cp_sim)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        if cp_sim.accept is nothing then
            give back cp_sim
        end
        set cp_closed to BoreServer.connection_close(cp_sim.server, cp_sim.accept.connection_id, "public closed")
        set cp_sim.server to cp_closed.server
        set cp_client_closed to BoreClient.close_accept(cp_sim.client, cp_sim.accept.client_session, "public closed")
        set cp_sim.client to cp_client_closed.client
        set cp_sim.accept to nothing
        set cp_sim.transcript to push(cp_sim.transcript, transcript_record("closed", cp_closed.message))
        give back cp_sim
    end
    to tick(tk_sim, tk_seconds)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        set tk_server_result to BoreServer.tick(tk_sim.server, tk_seconds)
        set tk_sim.server to tk_server_result.server
        set tk_client_result to BoreClient.tick(tk_sim.client, tk_seconds)
        set tk_sim.client to tk_client_result.client
        for each tk_output in tk_server_result.outputs
            if tk_sim.control_id is not nothing and tk_output.session is tk_sim.control_id then
                set tk_feed to BoreClient.feed_control(tk_sim.client, tk_output.output)
                set tk_sim.client to tk_feed.client
                if tk_feed.ok is no then
                    set tk_sim.errors to push(tk_sim.errors, tk_feed.message)
                else if tk_feed.output is not "" then
                    set tk_control to BoreServer.find_session(tk_sim.server, tk_sim.control_id)
                    if tk_control is not nothing and tk_control.closed is no then
                        set tk_back to BoreServer.feed_session(tk_sim.server, tk_sim.control_id, tk_feed.output)
                        set tk_sim.server to tk_back.server
                        if tk_back.ok is no then
                            set tk_sim.errors to push(tk_sim.errors, tk_back.message)
                        end
                    end
                end
            end
        end
        give back tk_sim
    end
    to run_scenario(rs_options)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        set rs_created to new_sim(rs_options)
        if rs_created.ok is no then
            give back {ok: no, sim: nothing, responses: [], message: rs_created.message}
        end
        set rs_sim to start(rs_created.sim)
        if is_record(rs_options) and is_record(rs_options.local) then
            set rs_sim to add_local_service(rs_sim, rs_sim.client.config.local_port, rs_options.local)
        end
        set rs_responses to []
        if is_record(rs_options) and is_list(rs_options.messages) then
            for each rs_message in rs_options.messages
                if is_text(rs_message) then
                    set rs_sent to send_public(rs_sim, rs_message)
                    set rs_sim to rs_sent.sim
                    set rs_responses to push(rs_responses, rs_sent.response)
                end
            end
        end
        set rs_ok to length(rs_sim.errors) is 0 and rs_sim.client.state is "active"
        give back {ok: rs_ok, sim: rs_sim, responses: rs_responses, message: join(rs_sim.errors, "; ")}
    end
end
