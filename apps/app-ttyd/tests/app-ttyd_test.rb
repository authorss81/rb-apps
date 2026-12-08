test "text helpers clamp bytes parse headers queries and cookies"
    import TtydText
    expect TtydText.slice_safe("abcdef", 2, 3) to be "cde"
    expect TtydText.slice_safe("abc", -4, 2) to be "ab"
    expect TtydText.slice_safe("abc", 9, 2) to be ""
    expect TtydText.char_at("abc", 1) to be "b"
    expect TtydText.char_at("abc", 9) to be ""
    expect TtydText.byte_length("hé") to be 3
    expect TtydText.byte_length(42) to be 0
    expect TtydText.take_bytes("héllo", 3) to be "hé"
    expect TtydText.strip_cr("line\r") to be "line"
    expect TtydText.parse_int(" 42 ") to be 42
    expect TtydText.parse_int("4.5") to be nothing
    expect TtydText.parse_uint("-1") to be nothing
    expect TtydText.parse_uint("7") to be 7
    expect TtydText.clamp(9, 1, 5) to be 5
    expect TtydText.non_negative(-3, 8) to be 0
    expect TtydText.positive_count(0, 8) to be 1
    expect TtydText.list_concat([1, 2], [3]) to be [1, 2, 3]
    set th_headers to TtydText.header_add([], "X-Token", "one")
    set th_headers to TtydText.header_add(th_headers, "x-token", "two")
    expect TtydText.header_get(th_headers, "X-TOKEN") to be "one"
    expect TtydText.header_values(th_headers, "x-token") to be ["one", "two"]
    expect TtydText.header_set(th_headers, "x-token", "three") to be [{name: "X-Token", value: "three"}]
    expect TtydText.header_tokens([{name: "Connection", value: "keep-alive, Upgrade"}], "connection") to be ["keep-alive", "upgrade"]
    expect TtydText.header_has_token([{name: "Connection", value: "keep-alive, Upgrade"}], "connection", "UPGRADE") to be yes
    expect TtydText.percent_decode("a%20b+c", yes) to be "a b c"
    expect TtydText.percent_decode("%zz", no) to be "%zz"
    expect TtydText.query_get("a=1&token=sec%20ret&empty=", "token") to be "sec ret"
    expect TtydText.cookie_get([{name: "Cookie", value: "a=1; ttyd_token=sec%20ret"}], "ttyd_token") to be "sec ret"
    expect TtydText.split_target("/ws?token=x").path to be "/ws"
    expect TtydText.split_target("/ws?token=x").query to be "token=x"
    expect TtydText.header_name_ok("X-Test_1") to be yes
    expect TtydText.header_name_ok("Bad Name") to be no
    expect TtydText.one_line("a\r\nb", 20) to be "a  b"
    expect length(TtydText.one_line("abcdef", 3)) to be 3
end

test "http parser is strict about framing and serializes responses safely"
    import TtydHttp
    import TtydText
    set hp_raw to "GET /ws?token=abc HTTP/1.1\r\nHost: localhost:7681\r\nConnection: keep-alive\r\n\r\n"
    set hp_parsed to TtydHttp.parse_request(hp_raw, 4096, 1024)
    expect hp_parsed.ok to be yes
    expect hp_parsed.request.method to be "GET"
    expect hp_parsed.request.path to be "/ws"
    expect hp_parsed.request.query to be "token=abc"
    expect hp_parsed.request.keep_alive to be yes
    expect hp_parsed.consumed to be length(hp_raw)
    set hp_incomplete to TtydHttp.parse_request("GET / HTTP/1.1\r\nHost: x\r\n", 4096, 1024)
    expect hp_incomplete.need_more to be yes
    set hp_missing_host to TtydHttp.parse_request("GET / HTTP/1.1\r\n\r\n", 4096, 1024)
    expect hp_missing_host.ok to be no
    expect hp_missing_host.message to be "missing Host header"
    set hp_folded to TtydHttp.parse_request("GET / HTTP/1.1\r\nHost: x\r\n continuation\r\n\r\n", 4096, 1024)
    expect hp_folded.message to be "folded header rejected"
    set hp_te to TtydHttp.parse_request("POST / HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\n", 4096, 1024)
    expect hp_te.message to be "unsupported transfer-encoding"
    set hp_dup to TtydHttp.parse_request("POST / HTTP/1.1\r\nHost: x\r\nContent-Length: 1\r\nContent-Length: 1\r\n\r\nx", 4096, 1024)
    expect hp_dup.message to be "duplicate content-length"
    set hp_large to TtydHttp.parse_request("POST / HTTP/1.1\r\nHost: x\r\nContent-Length: 9\r\n\r\n", 4096, 8)
    expect hp_large.status to be 413
    set hp_head to TtydHttp.parse_request("HEAD / HTTP/1.1\r\nHost: x\r\n\r\n", 4096, 1024)
    expect hp_head.request.method to be "HEAD"
    set hp_response to TtydHttp.text_response(200, "hello", "")
    set hp_wire to TtydHttp.serialize_response(hp_response, "HEAD")
    expect starts_with(hp_wire, "HTTP/1.1 200 OK\r\n") to be yes
    expect (text.index_of(hp_wire, "Server: app-ttyd/0.2.0") is not nothing) to be yes
    expect (text.index_of(hp_wire, "Content-Length: 5") is not nothing) to be yes
    expect ends_with(hp_wire, "\r\n\r\n") to be yes
    set hp_big to TtydHttp.parse_request("GET / HTTP/1.1\r\nHost: x\r\nX-Long: " + "a" + "\r\n\r\n", 32, 1024)
    expect hp_big.status to be 431
end

test "websocket handshake sha1 accept key and frame codec match rfc vectors"
    import TtydWs
    expect TtydWs.websocket_accept_key("dGhlIHNhbXBsZSBub25jZQ==") to be "s3pPLMBiTxaQ9kYGzzhZRbK+xOo="
    expect TtydWs.sha1_hex("abc") to be "a9993e364706816aba3e25717850c26c9cd0d89d"
    set wf_key to "dGhlIHNhbXBsZSBub25jZQ=="
    set wf_request to {method: "GET", version: "HTTP/1.1", headers: [
        {name: "Host", value: "localhost:7681"},
        {name: "Upgrade", value: "websocket"},
        {name: "Connection", value: "Upgrade"},
        {name: "Sec-WebSocket-Key", value: wf_key},
        {name: "Sec-WebSocket-Version", value: "13"}
    ]}
    set wf_handshake to TtydWs.validate_handshake(wf_request)
    expect wf_handshake.ok to be yes
    expect wf_handshake.status to be 101
    expect wf_handshake.key to be "s3pPLMBiTxaQ9kYGzzhZRbK+xOo="
    set wf_bad_version to TtydWs.validate_handshake({method: "GET", version: "HTTP/1.1", headers: [
        {name: "Upgrade", value: "websocket"},
        {name: "Connection", value: "Upgrade"},
        {name: "Sec-WebSocket-Key", value: wf_key},
        {name: "Sec-WebSocket-Version", value: "12"}
    ]})
    expect wf_bad_version.status to be 426
    set wf_wire to TtydWs.encode_frame(1, "hello", [1, 2, 3, 4])
    expect wf_wire[0] to be 129
    expect wf_wire[1] to be 133
    set wf_parsed to TtydWs.parse_frame(wf_wire, 1024)
    expect wf_parsed.ok to be yes
    expect wf_parsed.frame.masked to be yes
    expect TtydWs.frame_payload_text(wf_parsed.frame) to be "hello"
    set wf_unmasked to TtydWs.encode_frame(2, "abc", nothing)
    set wf_unmasked_parsed to TtydWs.parse_frame(wf_unmasked, 1024)
    expect wf_unmasked_parsed.frame.masked to be no
    expect TtydWs.frame_payload_text(wf_unmasked_parsed.frame) to be "abc"
    set wf_close to TtydWs.encode_close(1000, "bye")
    set wf_close_parsed to TtydWs.parse_frame(wf_close, 1024)
    expect wf_close_parsed.frame.opcode to be 8
    expect TtydWs.frame_payload_text(wf_close_parsed.frame) to be "bye"
    expect TtydWs.parse_frame(TtydWs.encode_frame(1, "x", [1, 2, 3, 4]), 0).message to be "payload too large"
end

test "authentication extracts bearer header cookie and query tokens and checks origins"
    import TtydAuth
    import TtydHttp
    set au_request to TtydHttp.parse_request("GET /ws?token=query-secret HTTP/1.1\r\nHost: localhost:7681\r\nOrigin: http://localhost:7681\r\nAuthorization: Bearer bearer-secret\r\nX-Ttyd-Token: header-secret\r\nCookie: ttyd_token=cookie-secret\r\n\r\n", 4096, 1024).request
    expect TtydAuth.extract_token(au_request, {allow_query_token: yes}).source to be "bearer"
    set au_no_bearer to {headers: [
        {name: "Host", value: "localhost:7681"},
        {name: "X-Ttyd-Token", value: "header-secret"},
        {name: "Cookie", value: "ttyd_token=cookie-secret"}
    ], query: "token=query-secret"}
    expect TtydAuth.extract_token(au_no_bearer, {allow_query_token: yes}).source to be "header"
    set au_no_header to {headers: [
        {name: "Host", value: "localhost:7681"},
        {name: "Cookie", value: "ttyd_token=cookie-secret"}
    ], query: "token=query-secret"}
    expect TtydAuth.extract_token(au_no_header, {allow_query_token: yes}).source to be "cookie"
    set au_query_only to {headers: [{name: "Host", value: "localhost:7681"}], query: "token=query-secret"}
    expect TtydAuth.extract_token(au_query_only, {allow_query_token: yes}).source to be "query"
    set au_tokens to TtydAuth.normalize_tokens(["alpha", "alpha", "beta"])
    expect length(au_tokens) to be 2
    expect TtydAuth.constant_time_equal("abc", "abc") to be yes
    expect TtydAuth.constant_time_equal("abc", "abd") to be no
    expect TtydAuth.constant_time_equal("abc", "abcd") to be no
    set au_options to {token_entries: au_tokens, require_origin: yes, allowed_origins: []}
    set au_ok to TtydAuth.authenticate(au_no_bearer, au_options)
    expect au_ok.ok to be no
    set au_good_request to {headers: [{name: "Host", value: "localhost:7681"}, {name: "X-Ttyd-Token", value: "beta"}], query: ""}
    set au_good to TtydAuth.authenticate(au_good_request, au_options)
    expect au_good.ok to be yes
    expect au_good.client to be ""
    set au_anon to TtydAuth.authenticate({headers: [], query: ""}, {allow_anonymous: yes, tokens: [], require_origin: no})
    expect au_anon.ok to be yes
    expect au_anon.source to be "anonymous"
    expect TtydAuth.check_origin(au_request, {require_origin: yes, allowed_origins: []}).ok to be yes
    expect TtydAuth.check_origin({headers: [{name: "Host", value: "localhost:7681"}]}, {require_origin: yes}).message to be "missing Origin header"
    expect TtydAuth.check_origin({headers: [{name: "Host", value: "localhost:7681"}, {name: "Origin", value: "http://evil.test"}]}, {require_origin: yes}).ok to be no
    expect TtydAuth.check_origin({headers: [{name: "Host", value: "localhost:7681"}, {name: "Origin", value: "https://allowed.test"}]}, {require_origin: yes, allowed_origins: ["https://allowed.test"]}).ok to be yes
    expect TtydAuth.check_origin({headers: [{name: "Host", value: "localhost:7681"}, {name: "Origin", value: "http://localhost:7681"}]}, {require_origin: no}).ok to be yes
end

test "pty session echoes input resizes exits and enforces lifecycle limits"
    import TtydPty
    set pt_session to TtydPty.new_session(1, 1000, 7, "127.0.0.1", {command: "/bin/sh", max_output: 64, max_input_total: 20})
    expect TtydPty.is_open(pt_session) to be yes
    set pt_write to TtydPty.write_input(pt_session, "hello", 1)
    expect pt_write.ok to be yes
    expect pt_write.output to be "hello"
    set pt_session to pt_write.session
    expect pt_session.input_bytes to be 5
    set pt_take to TtydPty.take_output(pt_session)
    expect pt_take.output to be "hello"
    set pt_session to pt_take.session
    expect pt_session.pending_bytes to be 0
    set pt_resize to TtydPty.resize(pt_session, 120.9, 40.2, 2)
    expect pt_resize.ok to be yes
    expect pt_resize.session.cols to be 120
    expect pt_resize.session.rows to be 40
    expect TtydPty.resize(pt_session, 0, 10, 2).ok to be no
    set pt_exit to TtydPty.write_input(pt_resize.session, "exit 7\n", 3)
    expect pt_exit.exited to be yes
    expect pt_exit.session.exit_code to be 7
    expect pt_exit.session.state to be "exited"
    expect TtydPty.is_open(pt_exit.session) to be no
    set pt_idle to TtydPty.new_session(2, 1001, 8, "c", {max_output: 100})
    set pt_idle_write to TtydPty.write_input(pt_idle, "a", 10)
    set pt_idle to pt_idle_write.session
    expect TtydPty.is_idle(pt_idle, 14, 5) to be no
    expect TtydPty.is_idle(pt_idle, 15, 5) to be yes
    expect TtydPty.is_expired(pt_idle, 40, 30) to be yes
    set pt_full to TtydPty.new_session(3, 1002, 9, "c", {max_output: 2})
    set pt_blocked to TtydPty.append_output(pt_full, "abc", 1)
    expect pt_blocked.ok to be no
    expect pt_blocked.blocked to be yes
    set pt_killed to TtydPty.kill(pt_full, "test kill", 2)
    expect pt_killed.ok to be yes
    expect pt_killed.session.exit_code to be 143
    set pt_reap to TtydPty.reap([pt_idle, pt_killed.session, pt_exit.session], 50)
    expect pt_reap.count to be 2
    expect length(pt_reap.sessions) to be 1
    expect TtydPty.session_status(pt_exit.session).exit_code to be 7
end

test "server rejects unauthenticated bad origin and over-limit websocket upgrades"
    import TtydServer
    import TtydSim
    import TtydHttp

    set s1 to TtydServer.new_server({tokens: ["secret"], allowed_origins: ["http://localhost:7681"], require_origin: yes, max_sessions_total: 1, max_sessions_per_client: 1})
    set bad_auth to "GET /ws HTTP/1.1\r\nHost: localhost:7681\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\nSec-WebSocket-Version: 13\r\nOrigin: http://localhost:7681\r\nX-Ttyd-Token: wrong\r\n\r\n"
    set r1 to TtydServer.handle_http(s1, {id: 1, client_id: "c1", peer: "127.0.0.1"}, bad_auth)
    expect r1.ok to be no
    expect r1.status to be 401
    expect (text.index_of(r1.response, "401 Unauthorized") is not nothing) to be yes

    set bad_origin to "GET /ws HTTP/1.1\r\nHost: localhost:7681\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\nSec-WebSocket-Version: 13\r\nOrigin: http://evil.test\r\nX-Ttyd-Token: secret\r\n\r\n"
    set r2 to TtydServer.handle_http(r1.server, {id: 2, client_id: "c2", peer: "127.0.0.1"}, bad_origin)
    expect r2.ok to be no
    expect r2.status to be 403
    expect (text.index_of(r2.response, "403 Forbidden") is not nothing) to be yes

    set good to "GET /ws HTTP/1.1\r\nHost: localhost:7681\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\nSec-WebSocket-Version: 13\r\nOrigin: http://localhost:7681\r\nX-Ttyd-Token: secret\r\n\r\n"
    set r3 to TtydServer.handle_http(r2.server, {id: 3, client_id: "c3", peer: "127.0.0.1"}, good)
    expect r3.ok to be yes
    expect r3.status to be 101
    expect (text.index_of(r3.response, "101 Switching Protocols") is not nothing) to be yes

    set r4 to TtydServer.handle_http(r3.server, {id: 4, client_id: "c4", peer: "127.0.0.1"}, good)
    expect r4.ok to be no
    expect r4.status to be 429
    expect (text.index_of(r4.response, "429 Too Many Requests") is not nothing) to be yes
end

test "websocket bridge round-trips input resize and exit and reaps session"
    import TtydSim
    import TtydServer

    set sim_new to TtydSim.new_sim({tokens: ["secret"], allowed_origins: ["http://localhost:7681"], require_origin: yes, idle_timeout: 30, max_session_lifetime: 100})
    set sim to sim_new.sim
    set conn to TtydSim.connect(sim, "secret")
    expect conn.ok to be yes
    set sim to conn.sim

    set resized to TtydSim.send_resize(sim, 132, 43)
    set sim to resized.sim
    expect resized.ok to be yes
    set read_resize to TtydSim.read_frames(sim, 0)
    set sim to read_resize.sim
    set texts to TtydSim.frame_texts(read_resize.frames)
    expect (text.index_of(texts[0], "\"columns\": 132") is not nothing) to be yes
    expect (text.index_of(texts[0], "\"rows\": 43") is not nothing) to be yes

    set input_sent to TtydSim.send_input(sim, "echo hi")
    set sim to input_sent.sim
    expect input_sent.ok to be yes
    set read_out to TtydSim.read_frames(sim, 0)
    set sim to read_out.sim
    set out_texts to TtydSim.frame_texts(read_out.frames)
    expect out_texts[0] to be "0echo hi"

    set exit_sent to TtydSim.send_input(sim, "exit 7")
    set sim to exit_sent.sim
    set read_exit to TtydSim.read_frames(sim, 0)
    set sim to read_exit.sim
    set exit_texts to TtydSim.frame_texts(read_exit.frames)
    expect (text.index_of(exit_texts[0], "0exit 7") is not nothing) to be yes
    expect (text.index_of(exit_texts[1], "\"type\": \"exit\"") is not nothing) to be yes
    expect (text.index_of(exit_texts[1], "\"code\": 7") is not nothing) to be yes

    set ticked to TtydServer.tick(sim.server, 0)
    expect ticked.ok to be yes
    expect length(TtydServer.session_statuses(ticked.server)) to be 0
    expect TtydServer.health(ticked.server).sessions to be 0
    expect TtydServer.health(ticked.server).stats.reaped >= 1 to be yes
end

test "idle sessions time out and are closed without orphan session records"
    import TtydSim
    import TtydServer

    set sim_new to TtydSim.new_sim({tokens: ["secret"], allowed_origins: ["http://localhost:7681"], require_origin: yes, idle_timeout: 5, max_session_lifetime: 100})
    set sim to sim_new.sim
    set conn to TtydSim.connect(sim, "secret")
    expect conn.ok to be yes
    set sim to conn.sim
    set ticked to TtydServer.tick(sim.server, 6)
    set sim.server to ticked.server
    set read_out to TtydSim.read_frames(sim, 0)
    set sim to read_out.sim
    set texts to TtydSim.frame_texts(read_out.frames)
    expect length(texts) > 0 to be yes
    expect (text.index_of(texts[0], "idle timeout") is not nothing) to be yes
    expect TtydServer.health(sim.server).sessions to be 0
    expect length(TtydServer.session_statuses(sim.server)) to be 0
    expect TtydServer.health(sim.server).stats.timeouts >= 1 to be yes
end

test "malformed websocket frames and oversized payloads return protocol errors"
    import TtydSim
    import TtydServer
    import TtydWs

    set sim_new to TtydSim.new_sim({tokens: ["secret"], allowed_origins: ["http://localhost:7681"], require_origin: yes, max_frame: 16})
    set sim to sim_new.sim
    set conn to TtydSim.connect(sim, "secret")
    expect conn.ok to be yes
    set sim to conn.sim

    set bad to TtydSim.send_client(sim, 3, "oops")
    set sim to bad.sim
    expect bad.ok to be no
    expect bad.closed to be yes
    expect (text.index_of(bad.message, "reserved opcode") is not nothing) to be yes

    set sim2_new to TtydSim.new_sim({tokens: ["secret"], allowed_origins: ["http://localhost:7681"], require_origin: yes, max_frame: 8})
    set sim2 to sim2_new.sim
    set conn2 to TtydSim.connect(sim2, "secret")
    set sim2 to conn2.sim
    set big to TtydSim.send_input(sim2, "this payload is too large")
    set sim2 to big.sim
    expect big.ok to be no
    expect big.closed to be yes
    expect sim2.server.stats.oversized_frames >= 1 to be yes
end

test "health endpoint reports status without leaking command output"
    import TtydSim
    import TtydServer
    import TtydHttp

    set sim_new to TtydSim.new_sim({tokens: ["secret"], allowed_origins: ["http://localhost:7681"], require_origin: yes})
    set sim to sim_new.sim
    set conn to TtydSim.connect(sim, "secret")
    set sim to conn.sim
    set sent to TtydSim.send_input(sim, "super-secret-command")
    set sim to sent.sim
    set health_req to "GET /health HTTP/1.1\r\nHost: localhost:7681\r\n\r\n"
    set hr to TtydServer.handle_http(sim.server, {id: 99, client_id: "probe", peer: "127.0.0.1"}, health_req)
    expect hr.ok to be yes
    expect hr.status to be 200
    expect (text.index_of(hr.response, "\"status\": \"ok\"") is not nothing) to be yes
    expect (text.index_of(hr.response, "super-secret-command") is nothing) to be yes
    expect (text.index_of(hr.response, "Cache-Control: no-store") is not nothing) to be yes
end
