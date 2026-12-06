test "text helpers clamp bytes parse numbers and validate identifiers"
    import BoreText
    expect BoreText.slice_safe("abcdef", 2, 3) to be "cde"
    expect BoreText.slice_safe("abc", -1, 2) to be "ab"
    expect BoreText.slice_safe("abc", 9, 2) to be ""
    expect BoreText.char_at("abc", 1) to be "b"
    expect BoreText.char_at("abc", 9) to be ""
    expect BoreText.byte_length("hé") to be 3
    expect BoreText.byte_length(42) to be 0
    expect BoreText.parse_int(" 42 ") to be 42
    expect BoreText.parse_int("4.5") to be nothing
    expect BoreText.parse_int("nope") to be nothing
    expect BoreText.parse_uint("-1") to be nothing
    expect BoreText.parse_uint("7") to be 7
    expect BoreText.clamp(9, 1, 5) to be 5
    expect BoreText.non_negative(-3, 8) to be 0
    expect BoreText.positive_count(0, 8) to be 8
    expect BoreText.list_concat([1, 2], [3]) to be [1, 2, 3]
    expect BoreText.list_contains([1, 2], 2) to be yes
    expect BoreText.list_remove([1, 2, 1], 1) to be [2]
    expect BoreText.is_hex_text("09afAF") to be yes
    expect BoreText.is_hex_text("xyz") to be no
    expect BoreText.is_hex_text("") to be no
    expect BoreText.hex_pad(255, 4) to be "00ff"
    expect BoreText.counter_uuid(1) to be "00000000-0000-4000-8000-000000000001"
    expect BoreText.is_uuid_text("123e4567-e89b-12d3-a456-426614174000") to be yes
    expect BoreText.is_uuid_text("123e4567e89b12d3a456426614174000") to be no
    expect BoreText.is_uuid_text("123e4567-e89b-12d3-a456-42661417400z") to be no
    expect BoreText.safe_message("a\r\nb", 20) to be "a  b"
    expect length(BoreText.safe_message("abcdef", 3)) to be 3
    set th_unicode to "ééé"
    expect BoreText.safe_message(th_unicode, 4) to be "éé"
    expect BoreText.byte_length(BoreText.safe_message(th_unicode, 5)) to be 4
    expect BoreText.byte_length(BoreText.safe_message(th_unicode, 200)) to be 6
end
test "protocol encodes every bore message as null terminated tagged JSON"
    import BoreProtocol
    set pe_nul to bytes_text([0])
    set pe_tag to "0000000000000000000000000000000000000000000000000000000000000000"
    set pe_auth to BoreProtocol.encode_frame(BoreProtocol.authenticate_message(pe_tag))
    expect pe_auth.ok to be yes
    expect pe_auth.wire to be "{\"Authenticate\": \"" + pe_tag + "\"}" + pe_nul
    expect BoreProtocol.encode_frame(BoreProtocol.hello_message(8000)).wire to be "{\"Hello\": 8000}" + pe_nul
    expect BoreProtocol.encode_frame(BoreProtocol.accept_message("123e4567-e89b-12d3-a456-426614174000")).wire to be "{\"Accept\": \"123e4567-e89b-12d3-a456-426614174000\"}" + pe_nul
    expect BoreProtocol.encode_frame(BoreProtocol.challenge_message("123e4567-e89b-12d3-a456-426614174000")).wire to be "{\"Challenge\": \"123e4567-e89b-12d3-a456-426614174000\"}" + pe_nul
    expect BoreProtocol.encode_frame(BoreProtocol.connection_message("123e4567-e89b-12d3-a456-426614174000")).wire to be "{\"Connection\": \"123e4567-e89b-12d3-a456-426614174000\"}" + pe_nul
    expect BoreProtocol.encode_frame(BoreProtocol.error_message("no")).wire to be "{\"Error\": \"no\"}" + pe_nul
    expect BoreProtocol.encode_frame(BoreProtocol.heartbeat_message(0)).wire to be "\"Heartbeat\"" + pe_nul
    expect BoreProtocol.encode_frame(BoreProtocol.hello_message(0)).ok to be yes
    expect BoreProtocol.encode_frame(BoreProtocol.hello_message(65535)).ok to be yes
    expect BoreProtocol.encode_frame(BoreProtocol.hello_message(65536)).ok to be no
    expect BoreProtocol.encode_frame(BoreProtocol.hello_message(1.5)).ok to be no
    expect BoreProtocol.encode_frame(BoreProtocol.error_message("")).ok to be no
    expect BoreProtocol.encode_frame({kind: "unknown"}).ok to be no
    expect BoreProtocol.encode_frame(42).ok to be no
end
test "protocol decodes frames validates tags and rejects ambiguity"
    import BoreProtocol
    set pd_nul to bytes_text([0])
    expect BoreProtocol.decode_frame("{\"Hello\":8000}").message.port to be 8000
    expect BoreProtocol.decode_frame("\"Heartbeat\"").message.kind to be "heartbeat"
    expect BoreProtocol.decode_frame("{\"Connection\":\"123e4567-e89b-12d3-a456-426614174000\"}").message.id to be "123e4567-e89b-12d3-a456-426614174000"
    expect BoreProtocol.decode_frame("{\"Error\":\"problem\"}").message.message to be "problem"
    expect BoreProtocol.decode_frame("").ok to be no
    expect BoreProtocol.decode_frame("nope").ok to be no
    expect BoreProtocol.decode_frame("null").ok to be no
    expect BoreProtocol.decode_frame("{\"Hello\":1,\"Accept\":\"123e4567-e89b-12d3-a456-426614174000\"}").ok to be no
    expect BoreProtocol.decode_frame("{\"Bogus\":1}").ok to be no
    expect BoreProtocol.decode_frame("{\"Hello\":8000,\"Bogus\":1}").ok to be no
    expect BoreProtocol.decode_frame("{\"Hello\":\"8000\"}").ok to be no
    expect BoreProtocol.decode_frame("{\"Accept\":\"not-a-uuid\"}").ok to be no
    expect BoreProtocol.decode_frame("{\"Authenticate\":\"zz\"}").ok to be no
    expect BoreProtocol.decode_frame("{\"Error\":\"\"}").ok to be no
    set pd_parsed to BoreProtocol.parse_frame("{\"Hel", 256)
    expect pd_parsed.need_more to be yes
    expect pd_parsed.consumed to be 0
    set pd_empty to BoreProtocol.parse_frame(pd_nul, 256)
    expect pd_empty.ok to be no
    expect pd_empty.message to be "empty frame"
    set pd_two to BoreProtocol.feed_frames(BoreProtocol.new_frame_buffer(0), "{\"Hello\":8000}" + pd_nul + "\"Heartbeat\"" + pd_nul + "{\"Conn", 256, 1024)
    expect length(pd_two.frames) to be 2
    expect pd_two.frames[0].kind to be "hello"
    expect pd_two.frames[1].kind to be "heartbeat"
    expect pd_two.buffer to be "{\"Conn"
    set pd_partial to BoreProtocol.feed_frames(pd_two, "ection\":\"123e4567-e89b-12d3-a456-426614174000\"}" + pd_nul, 256, 1024)
    expect length(pd_partial.frames) to be 1
    expect pd_partial.frames[0].kind to be "connection"
    expect pd_partial.buffer to be ""
end
test "protocol enforces frame size input limits and closes on malformed data"
    import BoreProtocol
    set pf_nul to bytes_text([0])
    set pf_long to ""
    repeat 257 times
        set pf_long to pf_long + "a"
    end
    set pf_no_nul to BoreProtocol.parse_frame(pf_long, 256)
    expect pf_no_nul.oversized to be yes
    expect pf_no_nul.need_more to be no
    set pf_with_nul to BoreProtocol.parse_frame(pf_long + pf_nul, 256)
    expect pf_with_nul.oversized to be yes
    expect BoreProtocol.parse_frame("x" + pf_nul, 256).ok to be no
    set pf_feed to BoreProtocol.feed_frames(BoreProtocol.new_frame_buffer(0), pf_long, 256, 512)
    expect pf_feed.closed to be yes
    expect pf_feed.oversized to be yes
    set pf_bad to BoreProtocol.feed_frames(BoreProtocol.new_frame_buffer(0), "{\"Nope\":1}" + pf_nul, 256, 1024)
    expect pf_bad.closed to be yes
    expect length(pf_bad.errors) to be 1
    set pf_limit to BoreProtocol.feed_frames(BoreProtocol.new_frame_buffer(0), "abc", 2, 2)
    expect pf_limit.closed to be yes
    set pf_encoded to BoreProtocol.encode_frames([BoreProtocol.hello_message(1), BoreProtocol.heartbeat_message(0)])
    expect length(pf_encoded.wires) to be 2
    expect length(pf_encoded.errors) to be 0
end
test "authentication matches HMAC-SHA256 reference vectors and challenges"
    import BoreAuth
    import BoreText
    expect hex.encode(BoreAuth.hmac_sha256_text("Jefe", "what do ya want for nothing?")) to be "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
    set au_result to BoreAuth.new_authenticator("secret")
    expect au_result.ok to be yes
    expect length(au_result.authenticator.key) to be 32
    expect au_result.authenticator.key_bytes to be 32
    set au_challenge to "123e4567-e89b-12d3-a456-426614174000"
    set au_answer to BoreAuth.answer(au_result.authenticator, au_challenge)
    expect au_answer to be "18b3b4831906475434f1fed36e6522cf8b8e40963a864b8eccc549ca49d79f1c"
    expect BoreAuth.validate(au_result.authenticator, au_challenge, au_answer) to be yes
    expect BoreAuth.validate(au_result.authenticator, au_challenge, uppercase(au_answer)) to be yes
    expect BoreAuth.validate(au_result.authenticator, au_challenge, "00") to be no
    expect BoreAuth.validate(au_result.authenticator, au_challenge, "zz") to be no
    expect BoreAuth.validate(au_result.authenticator, "00000000-0000-4000-8000-000000000002", au_answer) to be no
    expect BoreAuth.validate(nothing, au_challenge, au_answer) to be no
    expect BoreAuth.new_authenticator(42).ok to be no
    expect BoreAuth.answer(nothing, au_challenge) to be ""
    expect BoreText.hex_pad(1, 2) to be "01"
end
test "server registers tunnels validates requested ports and rejects collisions"
    import BoreServer
    import BoreProtocol
    set sv_server to BoreServer.new_server({min_port: 20000, max_port: 20010, deterministic: yes})
    set sv_open to BoreServer.open_control(sv_server, "198.51.100.1")
    expect sv_open.ok to be yes
    expect sv_open.output to be ""
    expect sv_open.session.state to be "await_hello"
    set sv_server to sv_open.server
    set sv_hello to BoreProtocol.encode_frame(BoreProtocol.hello_message(20005))
    set sv_feed to BoreServer.feed_session(sv_server, sv_open.session.id, sv_hello.wire)
    set sv_server to sv_feed.server
    expect sv_feed.ok to be yes
    set sv_reply to BoreProtocol.parse_frame(sv_feed.output, 256)
    expect sv_reply.frame.kind to be "hello"
    expect sv_reply.frame.port to be 20005
    expect length(sv_server.tunnels) to be 1
    expect sv_server.tunnels[0].port to be 20005
    set sv_second to BoreServer.open_control(sv_server, "198.51.100.2")
    set sv_server to sv_second.server
    set sv_dup to BoreServer.feed_session(sv_server, sv_second.session.id, sv_hello.wire)
    set sv_server to sv_dup.server
    expect sv_dup.ok to be no
    set sv_dup_reply to BoreProtocol.parse_frame(sv_dup.output, 256)
    expect sv_dup_reply.frame.kind to be "error"
    expect sv_dup_reply.frame.message to be "port already in use"
    expect length(sv_server.tunnels) to be 1
    set sv_outside to BoreServer.open_control(sv_server, "198.51.100.3")
    set sv_server to sv_outside.server
    set sv_bad_port to BoreServer.feed_session(sv_server, sv_outside.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(80)).wire)
    expect sv_bad_port.ok to be no
    expect BoreProtocol.parse_frame(sv_bad_port.output, 256).frame.message to be "client port number not in allowed range"
end
test "server auto allocates distinct ports inside the allowed range"
    import BoreServer
    import BoreProtocol
    set sa_server to BoreServer.new_server({min_port: 21000, max_port: 21002, deterministic: yes, seed: 9})
    set sa_first to BoreServer.open_control(sa_server, "a")
    set sa_server to sa_first.server
    set sa_one to BoreServer.feed_session(sa_server, sa_first.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(0)).wire)
    set sa_server to sa_one.server
    set sa_port_one to BoreProtocol.parse_frame(sa_one.output, 256).frame.port
    expect sa_port_one >= 21000 to be yes
    expect sa_port_one <= 21002 to be yes
    set sa_second to BoreServer.open_control(sa_server, "b")
    set sa_server to sa_second.server
    set sa_two to BoreServer.feed_session(sa_server, sa_second.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(0)).wire)
    set sa_server to sa_two.server
    set sa_port_two to BoreProtocol.parse_frame(sa_two.output, 256).frame.port
    expect sa_port_two is not sa_port_one to be yes
    expect sa_port_two >= 21000 to be yes
    expect sa_port_two <= 21002 to be yes
    set sa_third to BoreServer.open_control(sa_server, "c")
    set sa_server to sa_third.server
    set sa_three to BoreServer.feed_session(sa_server, sa_third.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(0)).wire)
    set sa_server to sa_three.server
    expect sa_three.ok to be yes
    set sa_port_three to BoreProtocol.parse_frame(sa_three.output, 256).frame.port
    expect sa_port_three is not sa_port_one to be yes
    expect sa_port_three is not sa_port_two to be yes
    expect sa_port_three >= 21000 to be yes
    expect sa_port_three <= 21002 to be yes
    set sa_fourth to BoreServer.open_control(sa_server, "d")
    set sa_server to sa_fourth.server
    set sa_four to BoreServer.feed_session(sa_server, sa_fourth.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(0)).wire)
    expect sa_four.ok to be no
    expect BoreProtocol.parse_frame(sa_four.output, 256).frame.message to be "failed to find an available port"
end
test "server authentication challenges control and accept streams"
    import BoreServer
    import BoreProtocol
    import BoreAuth
    set sh_server to BoreServer.new_server({min_port: 22000, max_port: 22010, secret: "hunter2", deterministic: yes})
    set sh_open to BoreServer.open_control(sh_server, "a")
    set sh_server to sh_open.server
    expect sh_open.session.state to be "await_auth"
    set sh_challenge_frame to BoreProtocol.parse_frame(sh_open.output, 256).frame
    expect sh_challenge_frame.kind to be "challenge"
    set sh_wrong to BoreServer.feed_session(sh_server, sh_open.session.id, BoreProtocol.encode_frame(BoreProtocol.authenticate_message("0000000000000000000000000000000000000000000000000000000000000000")).wire)
    set sh_server to sh_wrong.server
    expect sh_wrong.ok to be no
    expect BoreProtocol.parse_frame(sh_wrong.output, 256).frame.message to be "invalid secret"
    expect sh_server.stats.auth_failures to be 1
    expect BoreServer.find_session(sh_server, sh_open.session.id).closed to be yes
    set sh_open2 to BoreServer.open_control(sh_server, "b")
    set sh_server to sh_open2.server
    set sh_challenge2 to BoreProtocol.parse_frame(sh_open2.output, 256).frame
    set sh_auth to BoreAuth.new_authenticator("hunter2")
    set sh_tag to BoreAuth.answer(sh_auth.authenticator, sh_challenge2.id)
    set sh_bundle to BoreProtocol.encode_frames([BoreProtocol.authenticate_message(sh_tag), BoreProtocol.hello_message(22005)])
    set sh_fed to BoreServer.feed_session(sh_server, sh_open2.session.id, sh_bundle.wire)
    set sh_server to sh_fed.server
    expect sh_fed.ok to be yes
    expect BoreProtocol.parse_frame(sh_fed.output, 256).frame.port to be 22005
    set sh_accept to BoreServer.open_accept(sh_server, "c")
    set sh_server to sh_accept.server
    expect sh_accept.session.state to be "await_auth"
    expect BoreProtocol.parse_frame(sh_accept.output, 256).frame.kind to be "challenge"
    set sh_accept_bad to BoreServer.feed_session(sh_server, sh_accept.session.id, BoreProtocol.encode_frame(BoreProtocol.accept_message("123e4567-e89b-12d3-a456-426614174000")).wire)
    expect sh_accept_bad.ok to be no
    expect BoreProtocol.parse_frame(sh_accept_bad.output, 256).frame.message to be "server requires a secret, but no secret was provided"
end
test "client connects without authentication and tracks notices"
    import BoreClient
    import BoreProtocol
    set cl_result to BoreClient.new_client({local_port: 8080, remote_port: 0})
    expect cl_result.ok to be yes
    set cl_client to cl_result.client
    set cl_start to BoreClient.start(cl_client, "relay")
    set cl_client to cl_start.client
    set cl_hello to BoreProtocol.parse_frame(cl_start.output, 256).frame
    expect cl_hello.kind to be "hello"
    expect cl_hello.port to be 0
    expect cl_client.state to be "await_hello"
    set cl_ok to BoreClient.feed_control(cl_client, BoreProtocol.encode_frame(BoreProtocol.hello_message(20000)).wire)
    set cl_client to cl_ok.client
    expect cl_client.state to be "active"
    expect cl_client.remote_port to be 20000
    expect cl_client.stats.hello_received to be 1
    set cl_hb to BoreClient.feed_control(cl_client, BoreProtocol.encode_frame(BoreProtocol.heartbeat_message(0)).wire)
    set cl_client to cl_hb.client
    expect cl_client.stats.heartbeats to be 1
    set cl_notice to BoreClient.feed_control(cl_client, BoreProtocol.encode_frame(BoreProtocol.connection_message("123e4567-e89b-12d3-a456-426614174000")).wire)
    set cl_client to cl_notice.client
    expect length(cl_client.pending) to be 1
    expect cl_client.stats.connections_notified to be 1
    set cl_again to BoreClient.feed_control(cl_client, BoreProtocol.encode_frame(BoreProtocol.connection_message("123e4567-e89b-12d3-a456-426614174000")).wire)
    set cl_client to cl_again.client
    expect length(cl_client.pending) to be 1
    expect cl_client.stats.connections_ignored to be 1
    set cl_err to BoreClient.feed_control(cl_client, BoreProtocol.encode_frame(BoreProtocol.error_message("temporary")).wire)
    set cl_client to cl_err.client
    expect cl_client.state to be "active"
    expect length(cl_client.errors) to be 1
end
test "client rejects invalid initial states and public port assignments"
    import BoreClient
    import BoreProtocol
    set ci_client to BoreClient.new_client({local_port: 8080}).client
    set ci_start to BoreClient.start(ci_client, "relay")
    set ci_client to ci_start.client
    set ci_bad to BoreClient.feed_control(ci_client, BoreProtocol.encode_frame(BoreProtocol.connection_message("123e4567-e89b-12d3-a456-426614174000")).wire)
    set ci_client to ci_bad.client
    expect ci_bad.ok to be no
    expect ci_client.state to be "closed"
    expect ci_client.stats.handshake_failures to be 1
    set ci_client2 to BoreClient.new_client({local_port: 8080}).client
    set ci_start2 to BoreClient.start(ci_client2, "relay")
    set ci_client2 to ci_start2.client
    set ci_zero to BoreClient.feed_control(ci_client2, BoreProtocol.encode_frame(BoreProtocol.hello_message(0)).wire)
    expect ci_zero.ok to be no
    expect ci_zero.client.state to be "closed"
    expect BoreClient.new_client({local_port: 0}).ok to be no
    expect BoreClient.new_client({local_port: 70000}).ok to be no
end
test "client authentication answers the challenge before hello"
    import BoreClient
    import BoreProtocol
    import BoreAuth
    import BoreText
    set ca_client to BoreClient.new_client({local_port: 8080, remote_port: 23000, secret: "topsecret"}).client
    set ca_start to BoreClient.start(ca_client, "relay")
    set ca_client to ca_start.client
    expect ca_start.output to be ""
    expect ca_client.state to be "await_challenge"
    set ca_challenge to "123e4567-e89b-12d3-a456-426614174000"
    set ca_feed to BoreClient.feed_control(ca_client, BoreProtocol.encode_frame(BoreProtocol.challenge_message(ca_challenge)).wire)
    set ca_client to ca_feed.client
    set ca_first to BoreProtocol.parse_frame(ca_feed.output, 256)
    expect ca_first.frame.kind to be "authenticate"
    set ca_auth to BoreAuth.new_authenticator("topsecret")
    expect ca_first.frame.tag to be BoreAuth.answer(ca_auth.authenticator, ca_challenge)
    set ca_second to BoreProtocol.parse_frame(BoreText.slice_safe(ca_feed.output, ca_first.consumed, length(ca_feed.output) - ca_first.consumed), 256)
    expect ca_second.frame.kind to be "hello"
    expect ca_second.frame.port to be 23000
    expect ca_client.state to be "await_hello"
    set ca_hello to BoreClient.feed_control(ca_client, BoreProtocol.encode_frame(BoreProtocol.hello_message(23000)).wire)
    set ca_client to ca_hello.client
    expect ca_client.state to be "active"
end
test "public connections become pending then expire after the deadline"
    import BoreServer
    import BoreProtocol
    set pc_server to BoreServer.new_server({min_port: 24000, max_port: 24010, deterministic: yes})
    set pc_open to BoreServer.open_control(pc_server, "a")
    set pc_server to pc_open.server
    set pc_hello to BoreServer.feed_session(pc_server, pc_open.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(24000)).wire)
    set pc_server to pc_hello.server
    set pc_none to BoreServer.public_connect(pc_server, 24001, "203.0.113.1")
    expect pc_none.ok to be no
    set pc_public to BoreServer.public_connect(pc_server, 24000, "203.0.113.2")
    set pc_server to pc_public.server
    expect pc_public.ok to be yes
    expect pc_public.output is not "" to be yes
    expect length(pc_server.connections) to be 1
    set pc_tick1 to BoreServer.tick(pc_server, 9)
    set pc_server to pc_tick1.server
    expect length(pc_server.connections) to be 1
    set pc_tick2 to BoreServer.tick(pc_server, 1)
    set pc_server to pc_tick2.server
    expect length(pc_server.connections) to be 0
    expect pc_server.stats.pending_expired to be 1
    expect length(pc_tick2.expired) to be 1
    set pc_accept to BoreServer.open_accept(pc_server, "b")
    set pc_server to pc_accept.server
    set pc_stale to BoreServer.feed_session(pc_server, pc_accept.session.id, BoreProtocol.encode_frame(BoreProtocol.accept_message(pc_public.id)).wire)
    expect pc_stale.ok to be no
    expect BoreProtocol.parse_frame(pc_stale.output, 256).frame.message to be "unknown connection id"
end
test "server binds accept streams and rejects duplicate or unknown ids"
    import BoreServer
    import BoreProtocol
    set ba_server to BoreServer.new_server({min_port: 25000, max_port: 25010, deterministic: yes})
    set ba_open to BoreServer.open_control(ba_server, "a")
    set ba_server to ba_open.server
    set ba_hello to BoreServer.feed_session(ba_server, ba_open.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(25000)).wire)
    set ba_server to ba_hello.server
    set ba_public to BoreServer.public_connect(ba_server, 25000, "203.0.113.9")
    set ba_server to ba_public.server
    set ba_accept to BoreServer.open_accept(ba_server, "b")
    set ba_server to ba_accept.server
    set ba_bind to BoreServer.feed_session(ba_server, ba_accept.session.id, BoreProtocol.encode_frame(BoreProtocol.accept_message(ba_public.id)).wire)
    set ba_server to ba_bind.server
    expect ba_bind.ok to be yes
    expect BoreServer.find_session(ba_server, ba_accept.session.id).state to be "proxying"
    expect BoreServer.find_connection(ba_server, ba_public.id).state to be "open"
    expect ba_server.stats.connections_accepted to be 1
    set ba_dup to BoreServer.open_accept(ba_server, "c")
    set ba_server to ba_dup.server
    set ba_dup_feed to BoreServer.feed_session(ba_server, ba_dup.session.id, BoreProtocol.encode_frame(BoreProtocol.accept_message(ba_public.id)).wire)
    expect ba_dup_feed.ok to be no
    expect BoreProtocol.parse_frame(ba_dup_feed.output, 256).frame.message to be "connection has already been accepted"
    set ba_unknown to BoreServer.open_accept(ba_server, "d")
    set ba_server to ba_unknown.server
    set ba_unknown_feed to BoreServer.feed_session(ba_server, ba_unknown.session.id, BoreProtocol.encode_frame(BoreProtocol.accept_message("123e4567-e89b-12d3-a456-426614174000")).wire)
    expect ba_unknown_feed.ok to be no
    expect BoreProtocol.parse_frame(ba_unknown_feed.output, 256).frame.message to be "unknown connection id"
end
test "accept stream leftovers become client to public relay bytes"
    import BoreServer
    import BoreProtocol
    set lb_server to BoreServer.new_server({min_port: 26000, max_port: 26010, deterministic: yes})
    set lb_open to BoreServer.open_control(lb_server, "a")
    set lb_server to lb_open.server
    set lb_server to BoreServer.feed_session(lb_server, lb_open.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(26000)).wire).server
    set lb_public to BoreServer.public_connect(lb_server, 26000, "203.0.113.3")
    set lb_server to lb_public.server
    set lb_accept to BoreServer.open_accept(lb_server, "b")
    set lb_server to lb_accept.server
    set lb_accept_frame to BoreProtocol.encode_frame(BoreProtocol.accept_message(lb_public.id))
    set lb_feed to BoreServer.feed_session(lb_server, lb_accept.session.id, lb_accept_frame.wire + "first")
    set lb_server to lb_feed.server
    expect lb_feed.ok to be yes
    set lb_take to BoreServer.connection_take(lb_server, lb_public.id, "public")
    set lb_server to lb_take.server
    expect lb_take.text to be "first"
    set lb_more to BoreServer.feed_session(lb_server, lb_accept.session.id, "second")
    set lb_server to lb_more.server
    set lb_take2 to BoreServer.connection_take(lb_server, lb_public.id, "public")
    set lb_server to lb_take2.server
    expect lb_take2.text to be "second"
    set lb_client_side to BoreServer.connection_feed(lb_server, lb_public.id, "client", "reply")
    set lb_server to lb_client_side.server
    set lb_take3 to BoreServer.connection_take(lb_server, lb_public.id, "public")
    set lb_server to lb_take3.server
    expect lb_take3.text to be "reply"
    expect BoreServer.connection_feed(lb_server, lb_public.id, "sideways", "x").ok to be no
    expect BoreServer.connection_take(lb_server, lb_public.id, "sideways").ok to be no
    expect BoreServer.connection_feed(lb_server, lb_public.id, nothing, "x").ok to be no
    expect BoreServer.connection_take(lb_server, lb_public.id, nothing).ok to be no
end
test "closing a control connection frees the port and all tunnel connections"
    import BoreServer
    import BoreProtocol
    set fr_server to BoreServer.new_server({min_port: 27000, max_port: 27010, deterministic: yes})
    set fr_open to BoreServer.open_control(fr_server, "a")
    set fr_server to fr_open.server
    set fr_hello to BoreServer.feed_session(fr_server, fr_open.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(27000)).wire)
    set fr_server to fr_hello.server
    set fr_public to BoreServer.public_connect(fr_server, 27000, "203.0.113.4")
    set fr_server to fr_public.server
    set fr_accept to BoreServer.open_accept(fr_server, "b")
    set fr_server to fr_accept.server
    set fr_server to BoreServer.feed_session(fr_server, fr_accept.session.id, BoreProtocol.encode_frame(BoreProtocol.accept_message(fr_public.id)).wire).server
    expect length(fr_server.connections) to be 1
    set fr_close to BoreServer.close_session(fr_server, fr_open.session.id, "control closed")
    set fr_server to fr_close.server
    expect length(fr_server.tunnels) to be 0
    expect length(fr_server.connections) to be 0
    expect fr_server.stats.tunnels_closed to be 1
    expect BoreServer.find_session(fr_server, fr_accept.session.id).closed to be yes
    set fr_reopen to BoreServer.open_control(fr_server, "c")
    set fr_server to fr_reopen.server
    set fr_reuse to BoreServer.feed_session(fr_server, fr_reopen.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(27000)).wire)
    expect fr_reuse.ok to be yes
    expect BoreProtocol.parse_frame(fr_reuse.output, 256).frame.port to be 27000
end
test "server heartbeat ticks and handshake timeouts are deterministic"
    import BoreServer
    import BoreProtocol
    set tk_server to BoreServer.new_server({min_port: 28000, max_port: 28010, deterministic: yes})
    set tk_open to BoreServer.open_control(tk_server, "a")
    set tk_server to tk_open.server
    set tk_hello to BoreServer.feed_session(tk_server, tk_open.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(28000)).wire)
    set tk_server to tk_hello.server
    set tk_quiet to BoreServer.tick(tk_server, 0)
    expect length(tk_quiet.outputs) to be 0
    set tk_tick to BoreServer.tick(tk_quiet.server, 0.5)
    set tk_server to tk_tick.server
    expect length(tk_tick.outputs) to be 1
    expect tk_tick.outputs[0].session to be tk_open.session.id
    expect BoreProtocol.parse_frame(tk_tick.outputs[0].output, 256).frame.kind to be "heartbeat"
    expect tk_server.stats.heartbeats to be 1
    set tk_slow to BoreServer.open_control(tk_server, "b")
    set tk_server to tk_slow.server
    set tk_timeout to BoreServer.tick(tk_server, 10)
    set tk_server to tk_timeout.server
    expect BoreServer.find_session(tk_server, tk_slow.session.id).closed to be yes
    expect BoreServer.find_session(tk_server, tk_open.session.id).closed to be no
end
test "server connection and pending capacity limits are enforced"
    import BoreServer
    import BoreProtocol
    set cp_server to BoreServer.new_server({min_port: 29000, max_port: 29010, deterministic: yes, max_pending_per_tunnel: 1, max_tunnels: 1})
    set cp_open to BoreServer.open_control(cp_server, "a")
    set cp_server to cp_open.server
    set cp_hello to BoreServer.feed_session(cp_server, cp_open.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(29000)).wire)
    set cp_server to cp_hello.server
    set cp_one to BoreServer.public_connect(cp_server, 29000, "a")
    set cp_server to cp_one.server
    expect cp_one.ok to be yes
    set cp_two to BoreServer.public_connect(cp_server, 29000, "b")
    expect cp_two.ok to be no
    expect cp_two.message to be "too many pending connections for tunnel"
    expect cp_two.server.stats.connections_rejected to be 1
    set cp_second_tunnel to BoreServer.open_control(cp_server, "c")
    set cp_server to cp_second_tunnel.server
    set cp_limit to BoreServer.feed_session(cp_server, cp_second_tunnel.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(29001)).wire)
    expect cp_limit.ok to be no
    expect BoreProtocol.parse_frame(cp_limit.output, 256).frame.message to be "too many tunnels"
end
test "server relay buffers have hard bounds and close overflowing connections"
    import BoreServer
    import BoreProtocol
    set bf_server to BoreServer.new_server({min_port: 30000, max_port: 30010, deterministic: yes, max_buffer: 4})
    set bf_open to BoreServer.open_control(bf_server, "a")
    set bf_server to bf_open.server
    set bf_server to BoreServer.feed_session(bf_server, bf_open.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(30000)).wire).server
    set bf_public to BoreServer.public_connect(bf_server, 30000, "a")
    set bf_server to bf_public.server
    set bf_accept to BoreServer.open_accept(bf_server, "b")
    set bf_server to bf_accept.server
    set bf_server to BoreServer.feed_session(bf_server, bf_accept.session.id, BoreProtocol.encode_frame(BoreProtocol.accept_message(bf_public.id)).wire).server
    set bf_feed to BoreServer.connection_feed(bf_server, bf_public.id, "public", "12345")
    expect bf_feed.ok to be no
    expect bf_feed.server.stats.connections_rejected to be 0
    expect length(bf_feed.server.connections) to be 0
    expect bf_feed.server.stats.connections_closed to be 1
    expect BoreServer.connection_feed(bf_feed.server, "missing", "public", "x").ok to be no
    expect BoreServer.connection_take(bf_feed.server, "missing", "client").ok to be no
end
test "client pending handshake and heartbeat deadlines close stale state"
    import BoreClient
    import BoreProtocol
    set cd_client to BoreClient.new_client({local_port: 8080, pending_timeout: 5, heartbeat_timeout: 10}).client
    set cd_start to BoreClient.start(cd_client, "relay")
    set cd_client to BoreClient.feed_control(cd_start.client, BoreProtocol.encode_frame(BoreProtocol.hello_message(20000)).wire).client
    set cd_notice to BoreClient.feed_control(cd_client, BoreProtocol.encode_frame(BoreProtocol.connection_message("123e4567-e89b-12d3-a456-426614174000")).wire)
    set cd_client to cd_notice.client
    expect length(cd_client.pending) to be 1
    set cd_tick to BoreClient.tick(cd_client, 5)
    set cd_client to cd_tick.client
    expect length(cd_client.pending) to be 0
    expect cd_client.stats.pending_expired to be 1
    expect length(cd_tick.expired) to be 1
    set cd_old to BoreClient.tick(cd_client, 6)
    set cd_client to cd_old.client
    expect cd_client.state to be "closed"
    expect cd_client.stats.stale_closes to be 1
    set cd_slow to BoreClient.new_client({local_port: 8080, handshake_timeout: 3}).client
    set cd_slow_start to BoreClient.start(cd_slow, "relay")
    set cd_slow to cd_slow_start.client
    set cd_handshake to BoreClient.tick(cd_slow, 3)
    expect cd_handshake.client.state to be "closed"
    expect cd_handshake.client.stats.handshake_failures to be 1
end
test "client enforces pending limits and local buffer bounds"
    import BoreClient
    import BoreProtocol
    set cb_client to BoreClient.new_client({local_port: 8080, max_pending: 1, max_buffer: 4}).client
    set cb_start to BoreClient.start(cb_client, "relay")
    set cb_client to BoreClient.feed_control(cb_start.client, BoreProtocol.encode_frame(BoreProtocol.hello_message(20000)).wire).client
    set cb_one to BoreClient.feed_control(cb_client, BoreProtocol.encode_frame(BoreProtocol.connection_message("123e4567-e89b-12d3-a456-426614174000")).wire)
    set cb_client to cb_one.client
    set cb_two to BoreClient.feed_control(cb_client, BoreProtocol.encode_frame(BoreProtocol.connection_message("123e4567-e89b-12d3-a456-426614174001")).wire)
    expect cb_two.ok to be no
    expect length(cb_two.client.pending) to be 1
    expect cb_two.client.stats.connections_ignored to be 1
    set cb_open to BoreClient.open_accept(cb_two.client, "123e4567-e89b-12d3-a456-426614174000")
    expect cb_open.ok to be yes
    set cb_accept_feed to BoreClient.feed_accept(cb_open.client, cb_open.session.id, "12345")
    expect cb_accept_feed.ok to be no
    expect cb_accept_feed.closed to be yes
    expect BoreClient.open_accept(cb_open.client, "123e4567-e89b-12d3-a456-426614174001").ok to be no
end
test "simulator forwards public bytes to an echo local service and back"
    import BoreSim
    set es_result to BoreSim.new_sim({server: {min_port: 31000, max_port: 31010, deterministic: yes}, client: {local_port: 8080, remote_port: 31000}})
    expect es_result.ok to be yes
    set es_sim to BoreSim.start(BoreSim.add_local_service(es_result.sim, 8080, BoreSim.echo_behavior("echo:", "!")))
    expect es_sim.started to be yes
    expect es_sim.client.state to be "active"
    expect es_sim.client.remote_port to be 31000
    set es_one to BoreSim.send_public(es_sim, "hello")
    expect es_one.ok to be yes
    expect es_one.response to be "echo:hello!"
    set es_sim to es_one.sim
    set es_two to BoreSim.send_public(es_sim, "world")
    expect es_two.response to be "echo:world!"
    set es_sim to es_two.sim
    expect length(es_sim.transcript) to be 6
    set es_closed to BoreSim.close_public(es_sim)
    expect es_closed.accept to be nothing
    expect length(es_closed.server.connections) to be 0
end
test "simulator supports authenticated tunnels and silent local services"
    import BoreSim
    set as_result to BoreSim.new_sim({server: {min_port: 32000, max_port: 32010, secret: "relay-secret", deterministic: yes}, client: {local_port: 8080, remote_port: 32000, secret: "relay-secret"}, local: {kind: "upper"}, messages: ["mixed Case"]})
    expect as_result.ok to be yes
    set as_run to BoreSim.run_scenario({server: {min_port: 32000, max_port: 32010, secret: "relay-secret", deterministic: yes}, client: {local_port: 8080, remote_port: 32000, secret: "relay-secret"}, local: {kind: "upper"}, messages: ["mixed Case"]})
    expect as_run.ok to be yes
    expect as_run.responses to be ["MIXED CASE"]
    expect length(as_run.sim.server.tunnels) to be 1
    expect as_run.sim.server.stats.auth_failures to be 0
    set ss_result to BoreSim.new_sim({server: {min_port: 32100, max_port: 32110, deterministic: yes}, client: {local_port: 8080, remote_port: 32100}})
    set ss_sim to BoreSim.start(BoreSim.add_local_service(ss_result.sim, 8080, {kind: "silent"}))
    set ss_sent to BoreSim.send_public(ss_sim, "no reply")
    expect ss_sent.ok to be yes
    expect ss_sent.response to be ""
    expect length(ss_sent.sim.accept.connection_id) to be 36
end
test "simulator tick keeps heartbeat accounting and scenario errors are visible"
    import BoreSim
    set st_result to BoreSim.new_sim({server: {min_port: 33000, max_port: 33010, deterministic: yes}, client: {local_port: 8080, remote_port: 33000}})
    set st_sim to BoreSim.start(st_result.sim)
    set st_tick to BoreSim.tick(st_sim, 0.5)
    expect st_tick.server.stats.heartbeats to be 1
    expect st_tick.client.stats.heartbeats to be 1
    set st_bad to BoreSim.new_sim({client: {local_port: 0}})
    expect st_bad.ok to be no
    set st_wrong to BoreSim.run_scenario({server: {min_port: 33010, max_port: 33020, secret: "a", deterministic: yes}, client: {local_port: 8080, remote_port: 33010, secret: "b"}, messages: ["x"]})
    expect st_wrong.ok to be no
end
test "application facade exposes server client protocol and auth helpers"
    import Bore
    import BoreProtocol
    set fa_server to Bore.new_server({min_port: 34000, max_port: 34010})
    expect is_record(fa_server) to be yes
    set fa_client to Bore.new_client({local_port: 8080})
    expect fa_client.ok to be yes
    set fa_encoding to Bore.encode_message(BoreProtocol.hello_message(34000))
    expect fa_encoding.ok to be yes
    set fa_decoding to Bore.decode_frame("{\"Hello\":34000}")
    expect fa_decoding.message.port to be 34000
    set fa_auth to Bore.authenticate("secret")
    expect fa_auth.ok to be yes
    set fa_answer to Bore.answer_challenge("secret", "123e4567-e89b-12d3-a456-426614174000")
    expect fa_answer.ok to be yes
    expect length(fa_answer.answer) to be 64
    expect Bore.answer_challenge(42, "123e4567-e89b-12d3-a456-426614174000").ok to be no
end
test "command line help version auth and error paths"
    import Bore
    set cl_help to Bore.run_command(["--help"])
    expect cl_help.ok to be yes
    expect text.contains(cl_help.output, "app-bore") to be yes
    set cl_version to Bore.run_command(["--version"])
    expect cl_version.output to be "app-bore 0.2.0"
    expect Bore.run_command([]).ok to be yes
    set cl_unknown to Bore.run_command(["--bogus"])
    expect cl_unknown.ok to be no
    expect text.contains(cl_unknown.message, "unknown option") to be yes
    set cl_auth to Bore.run_command(["--auth", "secret", "--challenge", "123e4567-e89b-12d3-a456-426614174000"])
    expect cl_auth.ok to be yes
    expect cl_auth.output to be "18b3b4831906475434f1fed36e6522cf8b8e40963a864b8eccc549ca49d79f1c"
    expect Bore.run_command(["--auth", "secret"]).ok to be no
    expect Bore.run_command(["--scenario"]).ok to be no
    expect Bore.run_command(["--scenario", "does-not-exist.json"]).ok to be no
    expect Bore.run_command(42).ok to be no
end
test "command line replays scenario and protocol capture files"
    import Bore
    import BoreProtocol
    set rf_scenario to "tests/fixtures/tmp-bore-scenario.json"
    files.write(rf_scenario, "{\"server\":{\"min_port\":35000,\"max_port\":35010,\"deterministic\":true},\"client\":{\"local_port\":8080,\"remote_port\":35000},\"local\":{\"kind\":\"echo\",\"prefix\":\"re:\"},\"messages\":[\"one\",\"two\"]}")
    set rf_run to Bore.run_command(["--scenario", rf_scenario])
    expect rf_run.ok to be yes
    expect text.contains(rf_run.output, "re:one") to be yes
    expect text.contains(rf_run.output, "re:two") to be yes
    files.delete(rf_scenario)
    set rf_capture to "tests/fixtures/tmp-bore-capture.bin"
    set rf_nul to bytes_text([0])
    files.write(rf_capture, "{\"Hello\":35000}" + rf_nul + "\"Heartbeat\"" + rf_nul + "{\"Accept\":\"123e4567-e89b-12d3-a456-426614174000\"}" + rf_nul)
    set rf_protocol to Bore.run_command(["--protocol", rf_capture])
    expect rf_protocol.ok to be yes
    expect text.contains(rf_protocol.output, "hello 35000") to be yes
    expect text.contains(rf_protocol.output, "heartbeat") to be yes
    files.delete(rf_capture)
    files.write(rf_capture, "{\"Nope\":1}" + rf_nul)
    set rf_bad to Bore.run_command(["--protocol", rf_capture])
    expect rf_bad.ok to be no
    files.delete(rf_capture)
end
test "scenario summary reports public port responses and statistics safely"
    import Bore
    set sm_run to Bore.run_scenario({server: {min_port: 36000, max_port: 36010, deterministic: yes}, client: {local_port: 8080, remote_port: 36000}, local: {kind: "echo"}, messages: ["abc"]})
    expect sm_run.ok to be yes
    expect sm_run.responses to be ["abc"]
    expect sm_run.sim.server.stats.bytes_public to be 3
    expect sm_run.sim.server.stats.bytes_client to be 3
    expect sm_run.sim.client.stats.bytes_to_server to be 3
    expect sm_run.sim.client.stats.bytes_to_local to be 3
end
test "server prunes closed sessions and keeps the relay usable after churn"
    import BoreServer
    set sc_server to BoreServer.new_server({min_port: 45000, max_port: 45000, deterministic: yes, max_sessions: 1})
    set sc_n to 0
    while sc_n < 6
        set sc_open to BoreServer.open_control(sc_server, "peer")
        expect sc_open.ok to be yes
        set sc_server to sc_open.server
        set sc_close to BoreServer.close_session(sc_server, sc_open.session.id, "done")
        expect sc_close.ok to be yes
        set sc_server to sc_close.server
        set sc_n to sc_n + 1
    end
    expect BoreServer.live_session_count(sc_server) to be 0
    expect length(sc_server.sessions) <= 2 to be yes
    expect sc_server.stats.sessions_opened to be 6
    expect sc_server.stats.sessions_closed to be 6
end
test "server expires idle active control sessions and releases tunnel ports"
    import BoreServer
    import BoreProtocol
    set it_server to BoreServer.new_server({min_port: 45100, max_port: 45100, deterministic: yes, idle_timeout: 30})
    set it_open to BoreServer.open_control(it_server, "a")
    set it_server to it_open.server
    set it_hello to BoreServer.feed_session(it_server, it_open.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(45100)).wire)
    set it_server to it_hello.server
    expect it_hello.ok to be yes
    expect length(it_server.tunnels) to be 1
    set it_tick1 to BoreServer.tick(it_server, 29)
    set it_server to it_tick1.server
    expect BoreServer.find_session(it_server, it_open.session.id).closed to be no
    expect length(it_server.tunnels) to be 1
    set it_tick2 to BoreServer.tick(it_server, 2)
    set it_server to it_tick2.server
    expect BoreServer.find_session(it_server, it_open.session.id).closed to be yes
    expect length(it_server.tunnels) to be 0
    expect it_server.stats.sessions_closed >= 1 to be yes
    set it_reopen to BoreServer.open_control(it_server, "b")
    set it_server to it_reopen.server
    set it_reuse to BoreServer.feed_session(it_server, it_reopen.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(45100)).wire)
    expect it_reuse.ok to be yes
    expect BoreProtocol.parse_frame(it_reuse.output, 256).frame.port to be 45100
end
test "server frees per tunnel connection slots after connections close"
    import BoreServer
    import BoreProtocol
    set cs_server to BoreServer.new_server({min_port: 45200, max_port: 45200, deterministic: yes, max_connections_per_tunnel: 2})
    set cs_open to BoreServer.open_control(cs_server, "a")
    set cs_server to cs_open.server
    set cs_server to BoreServer.feed_session(cs_server, cs_open.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(45200)).wire).server
    set cs_n to 0
    while cs_n < 3
        set cs_pub to BoreServer.public_connect(cs_server, 45200, "r")
        expect cs_pub.ok to be yes
        set cs_server to cs_pub.server
        set cs_acc to BoreServer.open_accept(cs_server, "a")
        set cs_server to cs_acc.server
        set cs_bind to BoreServer.feed_session(cs_server, cs_acc.session.id, BoreProtocol.encode_frame(BoreProtocol.accept_message(cs_pub.id)).wire)
        set cs_server to cs_bind.server
        expect cs_bind.ok to be yes
        set cs_closed to BoreServer.connection_close(cs_server, cs_pub.id, "done")
        set cs_server to cs_closed.server
        expect length(BoreServer.find_tunnel_on_port(cs_server, 45200).connection_ids) to be 0
        set cs_n to cs_n + 1
    end
end
test "simulator surfaces relay buffer overflow instead of fabricating replies"
    import BoreSim
    set so_run to BoreSim.run_scenario({server: {min_port: 45300, max_port: 45300, deterministic: yes, max_buffer: 4}, client: {local_port: 8080, remote_port: 45300}, local: {kind: "echo", prefix: "XXXX"}, messages: ["a"]})
    expect so_run.ok to be no
    expect length(so_run.responses) to be 1
    expect so_run.responses[0] to be ""
    expect text.contains(so_run.message, "relay buffer overflow") to be yes
    expect so_run.sim.server.stats.bytes_client to be 0
end
test "command line auth rejects missing and option-like values"
    import Bore
    set ca_missing to Bore.run_command(["--auth"])
    expect ca_missing.ok to be no
    expect text.contains(ca_missing.message, "requires a secret") to be yes
    set ca_option to Bore.run_command(["--auth", "--challenge", "123e4567-e89b-12d3-a456-426614174000"])
    expect ca_option.ok to be no
    expect text.contains(ca_option.message, "requires a secret") to be yes
    set ca_nochallenge to Bore.run_command(["--auth", "secret", "--challenge"])
    expect ca_nochallenge.ok to be no
    expect text.contains(ca_nochallenge.message, "requires a UUID") to be yes
    set ca_dashsecret to Bore.run_command(["--auth", "-secret", "--challenge", "123e4567-e89b-12d3-a456-426614174000"])
    expect ca_dashsecret.ok to be no
end
test "server and client reject non-text secrets instead of failing open"
    import BoreServer
    import BoreClient
    import BoreSim
    set af_server to BoreServer.new_server({secret: 42})
    expect af_server.ok to be no
    expect af_server.require_auth to be yes
    expect text.contains(af_server.message, "secret must be text") to be yes
    expect BoreServer.new_server({secret: nothing}).ok to be no
    expect BoreServer.new_server({}).ok to be yes
    set af_client to BoreClient.new_client({local_port: 8080, secret: 42})
    expect af_client.ok to be no
    set af_sim to BoreSim.new_sim({server: {secret: nothing}, client: {local_port: 8080}})
    expect af_sim.ok to be no
end
test "client prunes closed accept sessions and enforces a session cap"
    import BoreClient
    import BoreProtocol
    set csp_client to BoreClient.new_client({local_port: 8080, max_sessions: 2}).client
    set csp_start to BoreClient.start(csp_client, "relay")
    set csp_client to BoreClient.feed_control(csp_start.client, BoreProtocol.encode_frame(BoreProtocol.hello_message(45400)).wire).client
    set csp_n to 0
    while csp_n < 5
        set csp_id to "123e4567-e89b-12d3-a456-42661417400" + to_text(csp_n)
        set csp_notice to BoreClient.feed_control(csp_client, BoreProtocol.encode_frame(BoreProtocol.connection_message(csp_id)).wire)
        set csp_client to csp_notice.client
        set csp_open to BoreClient.open_accept(csp_client, csp_id)
        expect csp_open.ok to be yes
        set csp_client to csp_open.client
        set csp_close to BoreClient.close_accept(csp_client, csp_open.session.id, "done")
        set csp_client to csp_close.client
        set csp_n to csp_n + 1
    end
    expect length(csp_client.sessions) <= 2 to be yes
    expect BoreClient.live_session_count(csp_client) to be 1
    set csp_id_a to "123e4567-e89b-12d3-a456-426614174006"
    set csp_id_b to "123e4567-e89b-12d3-a456-426614174007"
    set csp_notice_a to BoreClient.feed_control(csp_client, BoreProtocol.encode_frame(BoreProtocol.connection_message(csp_id_a)).wire)
    set csp_client to csp_notice_a.client
    set csp_notice_b to BoreClient.feed_control(csp_client, BoreProtocol.encode_frame(BoreProtocol.connection_message(csp_id_b)).wire)
    set csp_client to csp_notice_b.client
    set csp_open_a to BoreClient.open_accept(csp_client, csp_id_a)
    expect csp_open_a.ok to be yes
    set csp_client to csp_open_a.client
    set csp_open_b to BoreClient.open_accept(csp_client, csp_id_b)
    expect csp_open_b.ok to be no
    expect text.contains(csp_open_b.message, "too many client sessions") to be yes
    set csp_client to csp_open_b.client
    set csp_close_a to BoreClient.close_accept(csp_client, csp_open_a.session.id, "done")
    set csp_client to csp_close_a.client
    set csp_open_b2 to BoreClient.open_accept(csp_client, csp_id_b)
    expect csp_open_b2.ok to be yes
end
test "server and client parse complete frames before bounding the input buffer"
    import BoreServer
    import BoreProtocol
    import BoreClient
    set bp_nul to bytes_text([0])
    set bp_heartbeat to "\"Heartbeat\"" + bp_nul
    set bp_partial to "\"Heartbeat"
    set bp_server to BoreServer.new_server({min_port: 45500, max_port: 45500, deterministic: yes, max_frame: 20, max_input: 32})
    set bp_open to BoreServer.open_control(bp_server, "a")
    set bp_server to bp_open.server
    set bp_hello to BoreServer.feed_session(bp_server, bp_open.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(45500)).wire)
    set bp_server to bp_hello.server
    expect bp_hello.ok to be yes
    set bp_feed to BoreServer.feed_session(bp_server, bp_open.session.id, bp_heartbeat + bp_heartbeat + bp_partial)
    set bp_server to bp_feed.server
    expect bp_feed.ok to be yes
    expect bp_feed.closed to be no
    expect length(bp_feed.messages) to be 2
    expect length(BoreServer.find_session(bp_server, bp_open.session.id).buffer) to be 10
    set bp_finish to BoreServer.feed_session(bp_server, bp_open.session.id, "\"" + bp_nul)
    expect bp_finish.ok to be yes
    expect length(BoreServer.find_session(bp_finish.server, bp_open.session.id).buffer) to be 0
    set bp_client to BoreClient.new_client({local_port: 8080, max_frame: 20, max_input: 32}).client
    set bp_start to BoreClient.start(bp_client, "relay")
    set bp_client to BoreClient.feed_control(bp_start.client, BoreProtocol.encode_frame(BoreProtocol.hello_message(45500)).wire).client
    set bp_cfeed to BoreClient.feed_control(bp_client, bp_heartbeat + bp_heartbeat + bp_partial)
    set bp_client to bp_cfeed.client
    expect bp_cfeed.ok to be yes
    expect bp_cfeed.closed to be no
    expect length(bp_cfeed.messages) to be 2
    expect length(BoreClient.find_session(bp_client, bp_client.control_session).buffer) to be 10
    set bp_cfinish to BoreClient.feed_control(bp_client, "\"" + bp_nul)
    expect bp_cfinish.ok to be yes
    expect length(BoreClient.find_session(bp_cfinish.client, bp_cfinish.client.control_session).buffer) to be 0
end
test "relay buffer accounting resets after take and enforces exact byte bounds"
    import BoreServer
    import BoreProtocol
    set rb_server to BoreServer.new_server({min_port: 45600, max_port: 45600, deterministic: yes, max_buffer: 4})
    set rb_open to BoreServer.open_control(rb_server, "a")
    set rb_server to rb_open.server
    set rb_server to BoreServer.feed_session(rb_server, rb_open.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(45600)).wire).server
    set rb_pub to BoreServer.public_connect(rb_server, 45600, "r")
    set rb_server to rb_pub.server
    set rb_acc to BoreServer.open_accept(rb_server, "b")
    set rb_server to rb_acc.server
    set rb_server to BoreServer.feed_session(rb_server, rb_acc.session.id, BoreProtocol.encode_frame(BoreProtocol.accept_message(rb_pub.id)).wire).server
    set rb_one to BoreServer.connection_feed(rb_server, rb_pub.id, "public", "1234")
    expect rb_one.ok to be yes
    set rb_server to rb_one.server
    set rb_take1 to BoreServer.connection_take(rb_server, rb_pub.id, "client")
    expect rb_take1.text to be "1234"
    set rb_server to rb_take1.server
    set rb_more to BoreServer.connection_feed(rb_server, rb_pub.id, "public", "5")
    expect rb_more.ok to be yes
    set rb_server to rb_more.server
    set rb_take2 to BoreServer.connection_take(rb_server, rb_pub.id, "client")
    expect rb_take2.text to be "5"
    set rb_server to rb_take2.server
    set rb_over to BoreServer.connection_feed(rb_server, rb_pub.id, "public", "12345")
    expect rb_over.ok to be no
    expect text.contains(rb_over.message, "relay buffer overflow") to be yes
end
test "server enforces a global relay buffer budget across connections"
    import BoreServer
    import BoreProtocol
    set g1_server to BoreServer.new_server({min_port: 46000, max_port: 46000, deterministic: yes, max_buffer: 100, max_buffer_total: 5})
    set g1_open to BoreServer.open_control(g1_server, "a")
    set g1_server to g1_open.server
    set g1_server to BoreServer.feed_session(g1_server, g1_open.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(46000)).wire).server
    set g1_pub_one to BoreServer.public_connect(g1_server, 46000, "r1")
    set g1_server to g1_pub_one.server
    set g1_acc_one to BoreServer.open_accept(g1_server, "a1")
    set g1_server to g1_acc_one.server
    set g1_server to BoreServer.feed_session(g1_server, g1_acc_one.session.id, BoreProtocol.encode_frame(BoreProtocol.accept_message(g1_pub_one.id)).wire).server
    set g1_pub_two to BoreServer.public_connect(g1_server, 46000, "r2")
    set g1_server to g1_pub_two.server
    set g1_acc_two to BoreServer.open_accept(g1_server, "a2")
    set g1_server to g1_acc_two.server
    set g1_server to BoreServer.feed_session(g1_server, g1_acc_two.session.id, BoreProtocol.encode_frame(BoreProtocol.accept_message(g1_pub_two.id)).wire).server
    set g1_first to BoreServer.connection_feed(g1_server, g1_pub_one.id, "public", "abc")
    expect g1_first.ok to be yes
    set g1_server to g1_first.server
    expect BoreServer.buffered_bytes(g1_server) to be 3
    set g1_second to BoreServer.connection_feed(g1_server, g1_pub_two.id, "public", "def")
    expect g1_second.ok to be no
    expect text.contains(g1_second.message, "global relay buffer overflow") to be yes
    set g1_server to g1_second.server
    expect g1_server.stats.buffer_overflows to be 1
    expect BoreServer.find_connection(g1_server, g1_pub_two.id) to be nothing
    expect length(g1_server.connections) to be 1
    expect BoreServer.buffered_bytes(g1_server) to be 3
end
test "server expires idle and overlong relay connections"
    import BoreServer
    import BoreProtocol
    set h2_server to BoreServer.new_server({min_port: 46100, max_port: 46100, deterministic: yes, connection_idle_timeout: 5})
    set h2_open to BoreServer.open_control(h2_server, "a")
    set h2_server to h2_open.server
    set h2_server to BoreServer.feed_session(h2_server, h2_open.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(46100)).wire).server
    set h2_pub to BoreServer.public_connect(h2_server, 46100, "r")
    set h2_server to h2_pub.server
    set h2_acc to BoreServer.open_accept(h2_server, "a")
    set h2_server to h2_acc.server
    set h2_server to BoreServer.feed_session(h2_server, h2_acc.session.id, BoreProtocol.encode_frame(BoreProtocol.accept_message(h2_pub.id)).wire).server
    set h2_feed to BoreServer.connection_feed(h2_server, h2_pub.id, "public", "x")
    set h2_server to h2_feed.server
    set h2_tick_four to BoreServer.tick(h2_server, 4)
    set h2_server to h2_tick_four.server
    expect BoreServer.find_connection(h2_server, h2_pub.id) is not nothing to be yes
    expect h2_server.stats.connections_expired to be 0
    set h2_tick_six to BoreServer.tick(h2_server, 2)
    set h2_server to h2_tick_six.server
    expect BoreServer.find_connection(h2_server, h2_pub.id) to be nothing
    expect h2_server.stats.connections_expired to be 1
    expect h2_server.stats.connections_closed to be 1
    expect BoreServer.find_session(h2_server, h2_acc.session.id).closed to be yes
    expect BoreServer.find_session(h2_server, h2_acc.session.id).close_reason to be "connection idle timeout"
    set h2_long to BoreServer.new_server({min_port: 46101, max_port: 46101, deterministic: yes, connection_idle_timeout: 0, max_connection_lifetime: 5})
    set h2_long_open to BoreServer.open_control(h2_long, "a")
    set h2_long to h2_long_open.server
    set h2_long to BoreServer.feed_session(h2_long, h2_long_open.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(46101)).wire).server
    set h2_long_pub to BoreServer.public_connect(h2_long, 46101, "r")
    set h2_long to h2_long_pub.server
    set h2_long_acc to BoreServer.open_accept(h2_long, "a")
    set h2_long to h2_long_acc.server
    set h2_long to BoreServer.feed_session(h2_long, h2_long_acc.session.id, BoreProtocol.encode_frame(BoreProtocol.accept_message(h2_long_pub.id)).wire).server
    set h2_long_tick to BoreServer.tick(h2_long, 4)
    set h2_long to h2_long_tick.server
    expect BoreServer.find_connection(h2_long, h2_long_pub.id) is not nothing to be yes
    set h2_long_done to BoreServer.tick(h2_long, 2)
    set h2_long to h2_long_done.server
    expect BoreServer.find_connection(h2_long, h2_long_pub.id) to be nothing
    expect BoreServer.find_session(h2_long, h2_long_acc.session.id).close_reason to be "connection lifetime exceeded"
    expect h2_long.stats.connections_expired to be 1
end
test "server shutdown drains every tunnel connection and frees ports"
    import BoreServer
    import BoreProtocol
    set h4_server to BoreServer.new_server({min_port: 46200, max_port: 46200, deterministic: yes})
    set h4_open to BoreServer.open_control(h4_server, "a")
    set h4_server to h4_open.server
    set h4_server to BoreServer.feed_session(h4_server, h4_open.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(46200)).wire).server
    set h4_pub_one to BoreServer.public_connect(h4_server, 46200, "r1")
    set h4_server to h4_pub_one.server
    set h4_acc to BoreServer.open_accept(h4_server, "a")
    set h4_server to h4_acc.server
    set h4_server to BoreServer.feed_session(h4_server, h4_acc.session.id, BoreProtocol.encode_frame(BoreProtocol.accept_message(h4_pub_one.id)).wire).server
    set h4_pub_two to BoreServer.public_connect(h4_server, 46200, "r2")
    set h4_server to h4_pub_two.server
    expect length(h4_server.tunnels) to be 1
    expect length(h4_server.connections) to be 2
    set h4_shutdown to BoreServer.shutdown(h4_server, "bye\nnow")
    expect h4_shutdown.ok to be yes
    expect h4_shutdown.message to be "bye now"
    expect h4_shutdown.closed_tunnels to be 1
    expect h4_shutdown.closed_connections >= 1 to be yes
    set h4_server to h4_shutdown.server
    expect length(h4_server.tunnels) to be 0
    expect length(h4_server.connections) to be 0
    expect BoreServer.live_session_count(h4_server) to be 0
    set h4_reopen to BoreServer.open_control(h4_server, "again")
    set h4_server to h4_reopen.server
    set h4_reuse to BoreServer.feed_session(h4_server, h4_reopen.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(46200)).wire)
    expect h4_reuse.ok to be yes
    expect BoreProtocol.parse_frame(h4_reuse.output, 256).frame.port to be 46200
end
test "server status reports live relay accounting and auth requirements"
    import BoreServer
    import BoreProtocol
    set h5_server to BoreServer.new_server({min_port: 46300, max_port: 46300, deterministic: yes})
    set h5_open to BoreServer.open_control(h5_server, "a")
    set h5_server to h5_open.server
    set h5_server to BoreServer.feed_session(h5_server, h5_open.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(46300)).wire).server
    set h5_status to BoreServer.server_status(h5_server)
    expect h5_status.tunnels to be 1
    expect h5_status.live_sessions to be 1
    expect h5_status.pending_connections to be 0
    expect h5_status.open_connections to be 0
    expect h5_status.buffered_bytes to be 0
    expect h5_status.require_auth to be no
    set h5_pub to BoreServer.public_connect(h5_server, 46300, "r")
    set h5_server to h5_pub.server
    set h5_pending to BoreServer.server_status(h5_server)
    expect h5_pending.pending_connections to be 1
    expect h5_pending.open_connections to be 0
    set h5_feed to BoreServer.connection_feed(h5_server, h5_pub.id, "public", "abc")
    set h5_server to h5_feed.server
    expect BoreServer.server_status(h5_server).buffered_bytes to be 3
    set h5_take to BoreServer.connection_take(h5_server, h5_pub.id, "client")
    set h5_server to h5_take.server
    expect BoreServer.server_status(h5_server).buffered_bytes to be 0
    set h5_auth to BoreServer.new_server({min_port: 46301, max_port: 46301, secret: "s", deterministic: yes})
    expect BoreServer.server_status(h5_auth).require_auth to be yes
end
test "server rejects malformed public connection requests"
    import BoreServer
    import BoreProtocol
    set h6_server to BoreServer.new_server({min_port: 46400, max_port: 46400, deterministic: yes})
    set h6_open to BoreServer.open_control(h6_server, "a")
    set h6_server to h6_open.server
    set h6_server to BoreServer.feed_session(h6_server, h6_open.session.id, BoreProtocol.encode_frame(BoreProtocol.hello_message(46400)).wire).server
    expect BoreServer.public_connect(h6_server, "46400", "r").ok to be no
    expect BoreServer.public_connect(h6_server, "46400", "r").message to be "invalid public port"
    expect BoreServer.public_connect(h6_server, 46400.5, "r").ok to be no
    expect BoreServer.public_connect(h6_server, 70000, "r").ok to be no
    expect BoreServer.public_connect(h6_server, -1, "r").ok to be no
    set h6_bad_remote to BoreServer.public_connect(h6_server, 46400, 42)
    expect h6_bad_remote.ok to be no
    expect h6_bad_remote.message to be "remote address must be text"
    expect length(h6_server.connections) to be 0
end
test "client enforces a global relay buffer budget across accept sessions"
    import BoreClient
    import BoreProtocol
    set g7_client to BoreClient.new_client({local_port: 8080, max_buffer: 100, max_buffer_total: 5}).client
    set g7_start to BoreClient.start(g7_client, "relay")
    set g7_client to g7_start.client
    set g7_client to BoreClient.feed_control(g7_client, BoreProtocol.encode_frame(BoreProtocol.hello_message(46500)).wire).client
    set g7_id_one to "123e4567-e89b-12d3-a456-426614174010"
    set g7_id_two to "123e4567-e89b-12d3-a456-426614174011"
    set g7_client to BoreClient.feed_control(g7_client, BoreProtocol.encode_frame(BoreProtocol.connection_message(g7_id_one)).wire).client
    set g7_client to BoreClient.feed_control(g7_client, BoreProtocol.encode_frame(BoreProtocol.connection_message(g7_id_two)).wire).client
    set g7_open_one to BoreClient.open_accept(g7_client, g7_id_one)
    set g7_client to g7_open_one.client
    set g7_open_two to BoreClient.open_accept(g7_client, g7_id_two)
    set g7_client to g7_open_two.client
    set g7_first to BoreClient.accept_reply(g7_client, g7_open_one.session.id, "abc")
    expect g7_first.ok to be yes
    set g7_client to g7_first.client
    expect BoreClient.buffered_bytes(g7_client) to be 3
    set g7_second to BoreClient.accept_reply(g7_client, g7_open_two.session.id, "def")
    expect g7_second.ok to be no
    expect text.contains(g7_second.message, "global server buffer overflow") to be yes
    set g7_client to g7_second.client
    expect g7_client.stats.buffer_overflows to be 1
    expect BoreClient.find_session(g7_client, g7_open_two.session.id).closed to be yes
    expect BoreClient.buffered_bytes(g7_client) to be 3
end
test "client expires idle accept sessions without closing the control link"
    import BoreClient
    import BoreProtocol
    set h8_client to BoreClient.new_client({local_port: 8080, accept_idle_timeout: 5, heartbeat_timeout: 0}).client
    set h8_start to BoreClient.start(h8_client, "relay")
    set h8_client to h8_start.client
    set h8_client to BoreClient.feed_control(h8_client, BoreProtocol.encode_frame(BoreProtocol.hello_message(46600)).wire).client
    set h8_id to "123e4567-e89b-12d3-a456-426614174020"
    set h8_client to BoreClient.feed_control(h8_client, BoreProtocol.encode_frame(BoreProtocol.connection_message(h8_id)).wire).client
    set h8_open to BoreClient.open_accept(h8_client, h8_id)
    set h8_client to h8_open.client
    set h8_reply to BoreClient.accept_reply(h8_client, h8_open.session.id, "x")
    set h8_client to h8_reply.client
    set h8_tick_four to BoreClient.tick(h8_client, 4)
    set h8_client to h8_tick_four.client
    expect BoreClient.find_session(h8_client, h8_open.session.id).closed to be no
    set h8_tick_six to BoreClient.tick(h8_client, 2)
    set h8_client to h8_tick_six.client
    expect BoreClient.find_session(h8_client, h8_open.session.id) to be nothing
    expect h8_client.state to be "active"
    expect h8_client.stats.accept_expired to be 1
    expect length(h8_tick_six.expired) >= 1 to be yes
    expect BoreClient.live_session_count(h8_client) to be 1
end
test "client status reports relay accounting and facade helpers expose it"
    import BoreClient
    import Bore
    import BoreProtocol
    set h9_client to BoreClient.new_client({local_port: 8080, remote_port: 46700}).client
    set h9_new to BoreClient.client_status(h9_client)
    expect h9_new.state to be "new"
    expect h9_new.remote_port to be nothing
    set h9_start to BoreClient.start(h9_client, "relay")
    set h9_client to h9_start.client
    set h9_client to BoreClient.feed_control(h9_client, BoreProtocol.encode_frame(BoreProtocol.hello_message(46700)).wire).client
    set h9_active to BoreClient.client_status(h9_client)
    expect h9_active.state to be "active"
    expect h9_active.remote_port to be 46700
    expect h9_active.live_sessions to be 1
    expect h9_active.pending_connections to be 0
    set h9_id to "123e4567-e89b-12d3-a456-426614174030"
    set h9_client to BoreClient.feed_control(h9_client, BoreProtocol.encode_frame(BoreProtocol.connection_message(h9_id)).wire).client
    set h9_open to BoreClient.open_accept(h9_client, h9_id)
    set h9_client to h9_open.client
    set h9_reply to BoreClient.accept_reply(h9_client, h9_open.session.id, "abc")
    set h9_client to h9_reply.client
    set h9_buffered to BoreClient.client_status(h9_client)
    expect h9_buffered.live_sessions to be 2
    expect h9_buffered.buffered_bytes to be 3
    expect h9_buffered.stats.bytes_to_server to be 3
    set h9_take to BoreClient.accept_take(h9_client, h9_open.session.id, "server")
    set h9_client to h9_take.client
    expect h9_take.text to be "abc"
    expect BoreClient.client_status(h9_client).buffered_bytes to be 0
    expect Bore.client_status(h9_client).state to be "active"
    expect is_record(Bore.server_status(Bore.new_server({min_port: 46701, max_port: 46701}))) to be yes
    set h9_shutdown to Bore.shutdown(Bore.new_server({min_port: 46702, max_port: 46702}), "done")
    expect h9_shutdown.ok to be yes
end
test "new hardening limits normalize and clamp configuration safely"
    import BoreServer
    import BoreClient
    set h10_server to BoreServer.new_server({min_port: 46800, max_port: 46800, max_buffer_total: 123, connection_idle_timeout: -5, max_connection_lifetime: 7})
    expect h10_server.config.max_buffer_total to be 123
    expect h10_server.config.connection_idle_timeout to be 0
    expect h10_server.config.max_connection_lifetime to be 7
    set h10_default to BoreServer.new_server({max_buffer_total: 0, connection_idle_timeout: 0})
    expect h10_default.config.max_buffer_total to be 67108864
    expect h10_default.config.connection_idle_timeout to be 0
    set h10_client to BoreClient.new_client({local_port: 8080, max_buffer_total: 234, accept_idle_timeout: -2}).client
    expect h10_client.config.max_buffer_total to be 234
    expect h10_client.config.accept_idle_timeout to be 0
    set h10_client_default to BoreClient.new_client({local_port: 8080, max_buffer_total: 0}).client
    expect h10_client_default.config.max_buffer_total to be 67108864
end
