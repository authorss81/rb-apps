test "text helpers clamp slices and count bytes"
    import RbProxy
    expect RbProxy.slice_safe("abc", 1, 5) to be "bc"
    expect RbProxy.slice_safe("abc", -2, 2) to be "ab"
    expect RbProxy.slice_safe("abc", 9, 2) to be ""
    expect RbProxy.char_at("abc", 1) to be "b"
    expect RbProxy.char_at("abc", 9) to be ""
    expect RbProxy.byte_length("hé") to be 3
    expect RbProxy.take_bytes("héllo", 3) to be "hé"
    expect RbProxy.strip_cr("line\r") to be "line"
    expect RbProxy.parse_int("42") to be 42
    expect RbProxy.parse_int("4.5") to be nothing
    expect RbProxy.parse_int("nope") to be nothing
end

test "parse_url extracts scheme host port and base path"
    import RbProxy
    set parsed to RbProxy.parse_url("http://Example.test:8080/base/")
    expect parsed.ok to be yes
    expect parsed.scheme to be "http"
    expect parsed.host to be "Example.test"
    expect parsed.port to be 8080
    expect parsed.base_path to be "/base"
    expect RbProxy.parse_url("https://api.test").port to be 443
    expect RbProxy.parse_url("https://api.test").base_path to be ""
    expect RbProxy.parse_url("ws://sock.test:9000/chat/").base_path to be "/chat"
    expect RbProxy.parse_url("wss://sock.test").port to be 443
    expect RbProxy.parse_url("http://user:pass@host.test:81/x").host to be "host.test"
    expect RbProxy.parse_url("http://user:pass@host.test:81/x").port to be 81
    expect RbProxy.parse_url("http://[::1]:8080/x").host to be "[::1]"
    expect RbProxy.parse_url("http://[::1]:8080/x").port to be 8080
    expect RbProxy.parse_url("").ok to be no
    expect RbProxy.parse_url("http://").ok to be no
    expect RbProxy.parse_url("http://host.test:nope").ok to be no
end

test "join_paths and host_header preserve base prefixes"
    import RbProxy
    expect RbProxy.join_paths("", "/x") to be "/x"
    expect RbProxy.join_paths("/api", "/x") to be "/api/x"
    expect RbProxy.join_paths("/api/", "x") to be "/api/x"
    expect RbProxy.join_paths("/", "") to be "/"
    set upstream to RbProxy.new_upstream("http://host.test:8080/api").upstream
    expect RbProxy.host_header(upstream) to be "host.test:8080"
    set plain to RbProxy.new_upstream("http://host.test").upstream
    expect RbProxy.host_header(plain) to be "host.test"
    set secure to RbProxy.new_upstream("https://host.test").upstream
    expect RbProxy.host_header(secure) to be "host.test"
    expect RbProxy.host_header(RbProxy.new_upstream("https://host.test:8443").upstream) to be "host.test:8443"
end

test "add and remove upstreams assigns stable ids and rejects duplicates"
    import RbProxy
    set proxy to RbProxy.new_proxy(0)
    set first to RbProxy.add_upstream(proxy, "http://a.test:8001")
    expect first.ok to be yes
    expect first.upstream.id to be 1
    set proxy to first.proxy
    set second to RbProxy.add_upstream(proxy, "http://b.test:8002/base")
    expect second.upstream.id to be 2
    set proxy to second.proxy
    set third to RbProxy.add_upstream(proxy, "http://c.test:8003")
    expect third.upstream.id to be 3
    set proxy to third.proxy
    expect length(proxy.upstreams) to be 3
    set duplicate to RbProxy.add_upstream(proxy, "http://a.test:8001")
    expect duplicate.ok to be no
    expect contains(duplicate.message, "duplicate") to be yes
    set ideal to RbProxy.add_upstream(proxy, "http://a.test:abc")
    expect ideal.ok to be no
    set removed to RbProxy.remove_upstream(proxy, 2)
    expect removed.ok to be yes
    expect removed.upstream.id to be 2
    expect length(removed.proxy.upstreams) to be 2
    expect RbProxy.remove_upstream(removed.proxy, 2).ok to be no
    expect RbProxy.find_upstream(removed.proxy, 1).id to be 1
    expect RbProxy.find_upstream(removed.proxy, "http://c.test:8003").id to be 3
end

test "round robin selection cycles through healthy upstreams"
    import RbProxy
    set proxy to RbProxy.new_proxy(0)
    set proxy to RbProxy.add_upstream(proxy, "http://a.test:1").proxy
    set proxy to RbProxy.add_upstream(proxy, "http://b.test:2").proxy
    set proxy to RbProxy.add_upstream(proxy, "http://c.test:3").proxy
    set first to RbProxy.select_upstream(proxy)
    expect first.upstream.id to be 1
    set second to RbProxy.select_upstream(first.proxy)
    expect second.upstream.id to be 2
    set third to RbProxy.select_upstream(second.proxy)
    expect third.upstream.id to be 3
    set fourth to RbProxy.select_upstream(third.proxy)
    expect fourth.upstream.id to be 1
    expect RbProxy.select_upstream(RbProxy.new_proxy(0)).ok to be no
end

test "round robin selection skips unhealthy and inactive upstreams"
    import RbProxy
    set proxy to RbProxy.new_proxy(0)
    set proxy to RbProxy.add_upstream(proxy, "http://a.test:1").proxy
    set proxy to RbProxy.add_upstream(proxy, "http://b.test:2").proxy
    set proxy to RbProxy.add_upstream(proxy, "http://c.test:3").proxy
    set proxy to RbProxy.record_health(proxy, 2, {ok: no, status: 500}).proxy
    set proxy to RbProxy.record_health(proxy, 2, {ok: no, status: 500}).proxy
    set proxy to RbProxy.record_health(proxy, 2, {ok: no, status: 500}).proxy
    expect RbProxy.find_upstream(proxy, 2).healthy to be no
    set selected to RbProxy.select_upstream(proxy)
    expect selected.upstream.id to be 1
    set selected to RbProxy.select_upstream(selected.proxy)
    expect selected.upstream.id to be 3
    set selected to RbProxy.select_upstream(selected.proxy)
    expect selected.upstream.id to be 1
    set proxy to RbProxy.find_upstream(proxy, 2).id
    expect proxy to be 2
end

test "health checks require consecutive successes and failures to flip state"
    import RbProxy
    set proxy to RbProxy.new_proxy(0)
    set proxy to RbProxy.add_upstream(proxy, "http://a.test:1").proxy
    set proxy to RbProxy.record_health(proxy, 1, {ok: yes, status: 200}).proxy
    expect RbProxy.find_upstream(proxy, 1).successes to be 1
    set down to RbProxy.record_health(proxy, 1, {ok: no, status: 500, latency: 12})
    expect down.changed to be no
    expect RbProxy.find_upstream(down.proxy, 1).failures to be 1
    set proxy to down.proxy
    set proxy to RbProxy.record_health(proxy, 1, {ok: no, status: 500}).proxy
    set down to RbProxy.record_health(proxy, 1, {ok: no, status: 500})
    expect down.changed to be yes
    expect down.upstream.healthy to be no
    expect down.upstream.last_status to be 500
    set proxy to down.proxy
    set proxy to RbProxy.record_health(proxy, 1, {ok: yes, status: 200}).proxy
    expect RbProxy.find_upstream(proxy, 1).healthy to be no
    set up to RbProxy.record_health(proxy, 1, {ok: yes, status: 204})
    expect up.changed to be yes
    expect up.upstream.healthy to be yes
    expect up.proxy.stats.health_checks to be 6
    expect up.proxy.stats.health_failures to be 3
end

test "health results accept text status and healthy fields"
    import RbProxy
    set proxy to RbProxy.new_proxy(0)
    set proxy to RbProxy.add_upstream(proxy, "http://a.test:1").proxy
    set proxy to RbProxy.record_health(proxy, 1, "down").proxy
    set proxy to RbProxy.record_health(proxy, 1, {healthy: no}).proxy
    set proxy to RbProxy.record_health(proxy, 1, "down").proxy
    expect RbProxy.find_upstream(proxy, 1).healthy to be no
    set proxy to RbProxy.record_health(proxy, 1, "up").proxy
    set proxy to RbProxy.record_health(proxy, 1, {healthy: yes}).proxy
    expect RbProxy.find_upstream(proxy, 1).healthy to be yes
    expect RbProxy.record_health(proxy, 99, "up").ok to be no
end

test "next_health_check visits upstreams in round robin order"
    import RbProxy
    set proxy to RbProxy.new_proxy(0)
    set proxy to RbProxy.add_upstream(proxy, "http://a.test:1/api").proxy
    set proxy to RbProxy.add_upstream(proxy, "http://b.test:2").proxy
    set proxy to RbProxy.add_upstream(proxy, "http://c.test:3").proxy
    set first to RbProxy.next_health_check(proxy)
    expect first.ok to be yes
    expect first.check.upstream to be 1
    expect first.check.target to be "/api/health"
    expect first.check.method to be "GET"
    expect first.check.url to be "http://a.test:1/api/health"
    set second to RbProxy.next_health_check(first.proxy)
    expect second.check.upstream to be 2
    set third to RbProxy.next_health_check(second.proxy)
    expect third.check.upstream to be 3
    set fourth to RbProxy.next_health_check(third.proxy)
    expect fourth.check.upstream to be 1
    set round to RbProxy.health_check_round(fourth.proxy)
    expect length(round.checks) to be 3
    expect round.checks[0].upstream to be 2
    expect round.checks[1].upstream to be 3
    expect round.checks[2].upstream to be 1
end

test "custom health path and tick schedule due checks"
    import RbProxy
    set proxy to RbProxy.new_proxy(0)
    set proxy to RbProxy.add_upstream(proxy, "http://a.test:1").proxy
    set proxy to RbProxy.add_upstream(proxy, "http://b.test:2").proxy
    set proxy to RbProxy.apply_config(proxy, {health_path: "/status", check_interval: 10}).proxy
    set first to RbProxy.next_health_check(proxy)
    expect first.check.target to be "/status"
    set ticked to RbProxy.tick(proxy, 0)
    expect ticked.proxy.clock to be 0
    expect length(ticked.checks) to be 2
    set proxy to ticked.proxy
    set quiet to RbProxy.tick(proxy, 5)
    expect length(quiet.checks) to be 0
    set due to RbProxy.tick(quiet.proxy, 5)
    expect length(due.checks) to be 2
    expect due.proxy.clock to be 10
end

test "header helpers and token matching are case insensitive"
    import RbProxy
    set headers to []
    set headers to RbProxy.header_add(headers, "Content-Type", "text/plain")
    set headers to RbProxy.header_add(headers, "Connection", "keep-alive, Upgrade")
    set headers to RbProxy.header_set(headers, "content-type", "application/json")
    expect RbProxy.header_get(headers, "CONTENT-TYPE") to be "application/json"
    expect RbProxy.header_has_token(headers, "connection", "upgrade") to be yes
    expect RbProxy.header_has_token(headers, "connection", "close") to be no
    expect RbProxy.header_has_token(headers, "missing", "upgrade") to be no
    set headers to RbProxy.header_remove(headers, "CONNECTION")
    expect RbProxy.header_get(headers, "connection") to be nothing
    expect length(headers) to be 1
end

test "parse_http_request handles request line headers query and body"
    import RbProxy
    set raw to "GET /hello/Ada?name=Grace HTTP/1.1\r\nHost: example.test\r\nX-Trace: one\r\n\r\n"
    set parsed to RbProxy.parse_http_request(raw)
    expect parsed.ok to be yes
    expect parsed.need_more to be no
    expect parsed.consumed to be length(raw)
    expect parsed.request.method to be "GET"
    expect parsed.request.path to be "/hello/Ada"
    expect parsed.request.query to be "name=Grace"
    expect RbProxy.query_value(parsed.request.query_params, "name") to be "Grace"
    expect RbProxy.header_get(parsed.request.headers, "host") to be "example.test"
    set payload to "héllo"
    set post to "POST /echo HTTP/1.1\r\nContent-Length: " + to_text(RbProxy.byte_length(payload)) + "\r\n\r\n" + payload
    set parsed_post to RbProxy.parse_http_request(post)
    expect parsed_post.ok to be yes
    expect parsed_post.request.body to be payload
    set chunked to RbProxy.parse_http_request("POST /e HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n5\r\nhello\r\n0\r\n\r\n")
    expect chunked.ok to be yes
    expect chunked.request.body to be "hello"
    set absolute to RbProxy.parse_http_request("GET http://example.test/a?q=1 HTTP/1.1\r\nHost: example.test\r\n\r\n")
    expect absolute.request.path to be "/a"
    expect absolute.request.query to be "q=1"
end

test "parse_http_request reports incomplete and malformed input"
    import RbProxy
    set incomplete to RbProxy.parse_http_request("GET / HTTP/1.1\r\nHost: x\r\n")
    expect incomplete.ok to be no
    expect incomplete.need_more to be yes
    set short_body to RbProxy.parse_http_request("POST /x HTTP/1.1\r\nContent-Length: 5\r\n\r\nabc")
    expect short_body.ok to be no
    expect short_body.need_more to be yes
    expect RbProxy.parse_http_request("GET /x\r\n\r\n").ok to be no
    expect RbProxy.parse_http_request("GET /x HTTP/2.0\r\n\r\n").ok to be no
    expect RbProxy.parse_http_request("GET /x HTTP/1.1\r\nBroken\r\n\r\n").ok to be no
    expect RbProxy.parse_http_request("GET /x HTTP/1.1\r\nContent-Length: nope\r\n\r\n").ok to be no
    expect RbProxy.parse_http_request(42).ok to be no
end

test "serialize_response adds content length and suppresses upgrade bodies"
    import RbProxy
    set response to RbProxy.text_response(200, "hello", "")
    set wire to RbProxy.serialize_response(response, "GET")
    expect starts_with(wire, "HTTP/1.1 200 OK\r\n") to be yes
    expect contains(wire, "Content-Length: 5\r\n") to be yes
    expect contains(wire, "Server: rb-proxy/0.2.0\r\n") to be yes
    expect ends_with(wire, "\r\n\r\nhello") to be yes
    set empty to RbProxy.make_response(101, [{name: "Upgrade", value: "websocket"}], "")
    set upgrade to RbProxy.serialize_response(empty, "GET")
    expect starts_with(upgrade, "HTTP/1.1 101 Switching Protocols\r\n") to be yes
    expect contains(upgrade, "Content-Length: 0\r\n") to be yes
    expect ends_with(upgrade, "\r\n\r\n") to be yes
    expect contains(RbProxy.serialize_response(response, "HEAD"), "hello") to be no
end

test "sha1 matches the published test vectors"
    import RbProxy
    expect RbProxy.sha1_hex("abc") to be "a9993e364706816aba3e25717850c26c9cd0d89d"
    expect RbProxy.sha1_hex("") to be "da39a3ee5e6b4b0d3255bfef95601890afd80709"
    expect RbProxy.sha1_hex("The quick brown fox jumps over the lazy dog") to be "2fd4e1c67a2d28fced849ee1bb76e7391b93eb12"
end

test "websocket accept key matches RFC 6455 and handshake returns 101"
    import RbProxy
    expect RbProxy.websocket_accept_key("dGhlIHNhbXBsZSBub25jZQ==") to be "s3pPLMBiTxaQ9kYGzzhZRbK+xOo="
    set request to {
        method: "GET",
        path: "/chat",
        query: "room=1",
        version: "HTTP/1.1",
        headers: [
            {name: "Host", value: "proxy.test"},
            {name: "Connection", value: "keep-alive, Upgrade"},
            {name: "Upgrade", value: "websocket"},
            {name: "Sec-WebSocket-Key", value: "dGhlIHNhbXBsZSBub25jZQ=="},
            {name: "Sec-WebSocket-Version", value: "13"}
        ],
        body: ""
    }
    expect RbProxy.is_websocket_upgrade(request) to be yes
    set handshake to RbProxy.websocket_handshake(request)
    expect handshake.ok to be yes
    expect handshake.response.status to be 101
    expect RbProxy.header_get(handshake.response.headers, "Upgrade") to be "websocket"
    expect RbProxy.header_get(handshake.response.headers, "Connection") to be "Upgrade"
    expect RbProxy.header_get(handshake.response.headers, "Sec-WebSocket-Accept") to be "s3pPLMBiTxaQ9kYGzzhZRbK+xOo="
    set no_upgrade to {method: "GET", path: "/", query: "", version: "HTTP/1.1", headers: [], body: ""}
    expect RbProxy.is_websocket_upgrade(no_upgrade) to be no
    expect RbProxy.websocket_handshake(no_upgrade).ok to be no
    set wrong_version to {
        method: "GET",
        path: "/",
        query: "",
        version: "HTTP/1.1",
        headers: [
            {name: "Connection", value: "Upgrade"},
            {name: "Upgrade", value: "websocket"},
            {name: "Sec-WebSocket-Key", value: "abc"},
            {name: "Sec-WebSocket-Version", value: "8"}
        ],
        body: ""
    }
    set rejected to RbProxy.websocket_handshake(wrong_version)
    expect rejected.ok to be no
    expect rejected.response.status to be 426
    expect RbProxy.header_get(rejected.response.headers, "Sec-WebSocket-Version") to be "13"
end

test "frame codec round trips unmasked and masked text"
    import RbProxy
    set plain to RbProxy.encode_text_frame("Hello", yes, nothing)
    expect plain[0] to be 129
    expect plain[1] to be 5
    expect length(plain) to be 7
    set parsed to RbProxy.parse_frame(plain, 1024)
    expect parsed.ok to be yes
    expect parsed.consumed to be 7
    expect parsed.frame.fin to be yes
    expect parsed.frame.opcode to be 1
    expect parsed.frame.masked to be no
    expect RbProxy.frame_payload_text(parsed.frame) to be "Hello"
    set mask to [55, 250, 33, 61]
    set masked to RbProxy.encode_text_frame("Hello", yes, mask)
    expect hex.encode(masked) to be "818537fa213d7f9f4d5158"
    set parsed_masked to RbProxy.parse_frame(masked, 1024)
    expect parsed_masked.ok to be yes
    expect parsed_masked.frame.masked to be yes
    expect RbProxy.frame_payload_text(parsed_masked.frame) to be "Hello"
    expect RbProxy.unmask_payload(bytes_from_text("Hello"), mask) to be [127, 159, 77, 81, 88]
    expect RbProxy.unmask_payload(RbProxy.unmask_payload(bytes_from_text("Hello"), mask), mask) to be bytes_from_text("Hello")
end

test "frame codec handles partial input at every boundary"
    import RbProxy
    set frame to RbProxy.encode_text_frame("Hello", yes, [1, 2, 3, 4])
    set prefix0 to RbProxy.parse_frame([], 1024)
    expect prefix0.need_more to be yes
    set prefix1 to RbProxy.parse_frame(take(frame, 1), 1024)
    expect prefix1.need_more to be yes
    set prefix2 to RbProxy.parse_frame(take(frame, 2), 1024)
    expect prefix2.need_more to be yes
    set prefix5 to RbProxy.parse_frame(take(frame, 5), 1024)
    expect prefix5.need_more to be yes
    set prefix6 to RbProxy.parse_frame(take(frame, 6), 1024)
    expect prefix6.need_more to be yes
    set full to RbProxy.parse_frame(frame, 1024)
    expect full.ok to be yes
    expect full.consumed to be length(frame)
    set both to RbProxy.parse_frame(RbProxy.list_concat(frame, frame), 1024)
    expect both.consumed to be length(frame)
end

test "frame codec supports extended lengths and rejects invalid control frames"
    import RbProxy
    set payload to ""
    set i to 0
    while i < 130
        set payload to payload + "x"
        set i to i + 1
    end
    set long to RbProxy.encode_text_frame(payload, yes, nothing)
    expect long[1] to be 126
    set parsed to RbProxy.parse_frame(long, 1024)
    expect parsed.ok to be yes
    expect parsed.frame.length to be 130
    expect RbProxy.frame_payload_text(parsed.frame) to be payload
    set too_big to RbProxy.parse_frame(long, 100)
    expect too_big.ok to be no
    expect too_big.message to be "payload too large"
    set control to RbProxy.encode_frame(9, bytes_from_text("ping"), yes, nothing)
    expect RbProxy.parse_frame(control, 1024).frame.opcode to be 9
    set fragmented to [9, 0]
    set bad to RbProxy.parse_frame(fragmented, 1024)
    expect bad.ok to be no
    expect bad.message to be "fragmented control frame"
    set reserved to [193, 0]
    set rsv_bad to RbProxy.parse_frame(reserved, 1024)
    expect rsv_bad.ok to be no
    expect rsv_bad.message to be "reserved bits set"
end

test "prepare_forward selects an upstream and rewrites the request"
    import RbProxy
    set proxy to RbProxy.new_proxy(0)
    set proxy to RbProxy.add_upstream(proxy, "http://a.test:8080/api").proxy
    set request to {
        method: "GET",
        target: "/users?limit=10",
        path: "/users",
        query: "limit=10",
        version: "HTTP/1.1",
        headers: [
            {name: "Host", value: "front.test"},
            {name: "Connection", value: "keep-alive"},
            {name: "X-Keep", value: "yes"}
        ],
        body: "",
        client: "10.0.0.7"
    }
    set handled to RbProxy.prepare_forward(proxy, request)
    expect handled.ok to be yes
    expect handled.action to be "forward"
    expect handled.upstream.id to be 1
    expect handled.forwarded.target to be "/api/users?limit=10"
    expect RbProxy.header_get(handled.forwarded.headers, "Host") to be "a.test:8080"
    expect RbProxy.header_get(handled.forwarded.headers, "X-Forwarded-Host") to be "front.test"
    expect RbProxy.header_get(handled.forwarded.headers, "X-Forwarded-For") to be "10.0.0.7"
    expect RbProxy.header_get(handled.forwarded.headers, "X-Keep") to be "yes"
    expect RbProxy.header_get(handled.forwarded.headers, "Connection") to be "close"
    expect handled.proxy.stats.requests to be 1
    set rejected to RbProxy.prepare_forward(RbProxy.new_proxy(0), request)
    expect rejected.ok to be no
    expect rejected.action to be "reject"
    expect rejected.response.status to be 503
    expect rejected.proxy.stats.rejected to be 1
end

test "prepare_forward keeps upgrade headers for a websocket request"
    import RbProxy
    set proxy to RbProxy.new_proxy(0)
    set proxy to RbProxy.add_upstream(proxy, "http://a.test:8080/socket").proxy
    set request to {
        method: "GET",
        target: "/chat?room=1",
        path: "/chat",
        query: "room=1",
        version: "HTTP/1.1",
        headers: [
            {name: "Host", value: "front.test"},
            {name: "Connection", value: "Upgrade"},
            {name: "Upgrade", value: "websocket"},
            {name: "Sec-WebSocket-Key", value: "dGhlIHNhbXBsZSBub25jZQ=="},
            {name: "Sec-WebSocket-Version", value: "13"}
        ],
        body: "",
        client: nothing
    }
    set handled to RbProxy.prepare_forward(proxy, request)
    expect handled.action to be "websocket"
    expect handled.forwarded.target to be "/socket/chat?room=1"
    expect RbProxy.header_get(handled.forwarded.headers, "Upgrade") to be "websocket"
    expect RbProxy.header_get(handled.forwarded.headers, "Connection") to be "Upgrade"
    expect RbProxy.header_get(handled.forwarded.headers, "Sec-WebSocket-Key") to be "dGhlIHNhbXBsZSBub25jZQ=="
end

test "websocket_upgrade creates a tunnel and relays frames both ways"
    import RbProxy
    set proxy to RbProxy.new_proxy(0)
    set proxy to RbProxy.add_upstream(proxy, "http://a.test:8080/socket").proxy
    set request to {
        method: "GET",
        path: "/chat",
        query: "room=1",
        version: "HTTP/1.1",
        headers: [
            {name: "Connection", value: "Upgrade"},
            {name: "Upgrade", value: "websocket"},
            {name: "Sec-WebSocket-Key", value: "dGhlIHNhbXBsZSBub25jZQ=="},
            {name: "Sec-WebSocket-Version", value: "13"}
        ],
        body: ""
    }
    set upgraded to RbProxy.websocket_upgrade(proxy, 7, request)
    expect upgraded.ok to be yes
    expect upgraded.response.status to be 101
    expect upgraded.tunnel.id to be 1
    expect upgraded.tunnel.client to be 7
    expect upgraded.tunnel.upstream to be 1
    expect upgraded.tunnel.target to be "/socket/chat?room=1"
    expect upgraded.proxy.stats.ws_upgrades to be 1
    set proxy to upgraded.proxy
    set client_frame to RbProxy.encode_text_frame("hello", yes, [1, 2, 3, 4])
    set fed to RbProxy.tunnel_feed(proxy, 1, "client", client_frame)
    expect fed.ok to be yes
    expect length(fed.frames) to be 1
    expect fed.frames[0].opcode to be 1
    expect fed.tunnel.to_upstream to be client_frame
    set proxy to fed.proxy
    set taken to RbProxy.tunnel_take(proxy, 1, "upstream")
    expect taken.data to be client_frame
    expect length(taken.tunnel.to_upstream) to be 0
    set proxy to taken.proxy
    set server_frame to RbProxy.encode_text_frame("welcome", yes, nothing)
    set fed_back to RbProxy.tunnel_feed(proxy, 1, "upstream", server_frame)
    expect fed_back.ok to be yes
    expect fed_back.tunnel.to_client to be server_frame
    set proxy to fed_back.proxy
    set taken_client to RbProxy.tunnel_take(proxy, 1, "client")
    expect taken_client.data to be server_frame
    expect taken_client.proxy.stats.ws_frames to be 2
    set closed to RbProxy.close_tunnel(taken_client.proxy, 1)
    expect closed.ok to be yes
    expect length(closed.proxy.tunnels) to be 0
    expect closed.proxy.stats.tunnels_closed to be 1
end

test "websocket tunnel buffers partial frames and enforces masking rules"
    import RbProxy
    set proxy to RbProxy.new_proxy(0)
    set proxy to RbProxy.add_upstream(proxy, "http://a.test:8080").proxy
    set request to {
        method: "GET",
        path: "/chat",
        query: "",
        version: "HTTP/1.1",
        headers: [
            {name: "Connection", value: "Upgrade"},
            {name: "Upgrade", value: "websocket"},
            {name: "Sec-WebSocket-Key", value: "dGhlIHNhbXBsZSBub25jZQ=="},
            {name: "Sec-WebSocket-Version", value: "13"}
        ],
        body: ""
    }
    set proxy to RbProxy.websocket_upgrade(proxy, 1, request).proxy
    set frame to RbProxy.encode_text_frame("split", yes, [9, 8, 7, 6])
    set first_half to take(frame, 4)
    set second_half to skip(frame, 4)
    set fed to RbProxy.tunnel_feed(proxy, 1, "client", first_half)
    expect length(fed.frames) to be 0
    expect length(fed.tunnel.client_buffer) to be 4
    set fed_two to RbProxy.tunnel_feed(fed.proxy, 1, "client", second_half)
    expect length(fed_two.frames) to be 1
    expect fed_two.tunnel.to_upstream to be frame
    set bad_mask to RbProxy.tunnel_feed(fed_two.proxy, 1, "client", RbProxy.encode_text_frame("no", yes, nothing))
    expect bad_mask.ok to be yes
    expect length(bad_mask.frames) to be 0
    expect length(bad_mask.errors) to be 1
    expect contains(bad_mask.errors[0], "masked") to be yes
    expect bad_mask.tunnel.state to be "closing"
    set upstream_bad to RbProxy.tunnel_feed(proxy, 1, "upstream", RbProxy.encode_text_frame("no", yes, [1, 2, 3, 4]))
    expect length(upstream_bad.frames) to be 0
    expect contains(upstream_bad.errors[0], "must not be masked") to be yes
end

test "websocket tunnel handles ping close and rejects unknown tunnels"
    import RbProxy
    set proxy to RbProxy.new_proxy(0)
    set proxy to RbProxy.add_upstream(proxy, "http://a.test:8080").proxy
    set request to {
        method: "GET",
        path: "/chat",
        query: "",
        version: "HTTP/1.1",
        headers: [
            {name: "Connection", value: "Upgrade"},
            {name: "Upgrade", value: "websocket"},
            {name: "Sec-WebSocket-Key", value: "dGhlIHNhbXBsZSBub25jZQ=="},
            {name: "Sec-WebSocket-Version", value: "13"}
        ],
        body: ""
    }
    set proxy to RbProxy.websocket_upgrade(proxy, 1, request).proxy
    set ping to RbProxy.encode_frame(9, bytes_from_text("ping"), yes, [1, 2, 3, 4])
    set fed to RbProxy.tunnel_feed(proxy, 1, "client", ping)
    expect fed.frames[0].opcode to be 9
    expect RbProxy.frame_payload_text(fed.frames[0]) to be "ping"
    set close to RbProxy.encode_frame(8, [3, 232], yes, [1, 2, 3, 4])
    set closed to RbProxy.tunnel_feed(fed.proxy, 1, "client", close)
    expect closed.frames[0].opcode to be 8
    expect closed.tunnel.state to be "closing"
    expect RbProxy.tunnel_feed(closed.proxy, 99, "client", ping).ok to be no
    expect RbProxy.tunnel_feed(closed.proxy, 1, "sideways", ping).ok to be no
    expect RbProxy.tunnel_take(closed.proxy, 1, "sideways").ok to be no
    expect RbProxy.close_tunnel(closed.proxy, 99).ok to be no
end

test "websocket upgrade rejects missing upstreams and bad handshakes"
    import RbProxy
    set request to {
        method: "GET",
        path: "/chat",
        query: "",
        version: "HTTP/1.1",
        headers: [
            {name: "Connection", value: "Upgrade"},
            {name: "Upgrade", value: "websocket"},
            {name: "Sec-WebSocket-Key", value: "abc"},
            {name: "Sec-WebSocket-Version", value: "13"}
        ],
        body: ""
    }
    set empty to RbProxy.websocket_upgrade(RbProxy.new_proxy(0), 1, request)
    expect empty.ok to be no
    expect empty.response.status to be 503
    expect empty.proxy.stats.rejected to be 1
    set proxy to RbProxy.new_proxy(0)
    set proxy to RbProxy.add_upstream(proxy, "http://a.test:1").proxy
    set bad to {method: "GET", path: "/", query: "", version: "HTTP/1.1", headers: [], body: ""}
    set rejected to RbProxy.websocket_upgrade(proxy, 1, bad)
    expect rejected.ok to be no
    expect rejected.response.status to be 400
    expect rejected.tunnel to be nothing
end

test "run_events replays health routing and websocket traffic"
    import RbProxy
    set events to [
        {kind: "upstream", url: "http://a.test:1/api"},
        {kind: "upstream", url: "http://b.test:2"},
        {kind: "health", id: 2, ok: no, status: 500},
        {kind: "health", id: 2, ok: no, status: 500},
        {kind: "health", id: 2, ok: no, status: 500},
        {kind: "request", target: "/one"},
        {kind: "request", target: "/two"},
        {kind: "health_check"},
        {kind: "ws_upgrade", client: 5, target: "/chat", headers: [
            {name: "Connection", value: "Upgrade"},
            {name: "Upgrade", value: "websocket"},
            {name: "Sec-WebSocket-Key", value: "dGhlIHNhbXBsZSBub25jZQ=="},
            {name: "Sec-WebSocket-Version", value: "13"}
        ]},
        {kind: "ws_data", tunnel: 1, side: "client", data: RbProxy.encode_text_frame("hello", yes, [1, 2, 3, 4])},
        {kind: "ws_close", tunnel: 1}
    ]
    set run to RbProxy.run_events(RbProxy.new_proxy(0), events)
    expect run.ok to be yes
    expect run.processed to be 11
    expect length(run.errors) to be 0
    expect length(run.transcript) to be 11
    expect run.transcript[0].id to be 1
    expect run.transcript[1].id to be 2
    expect run.transcript[5].upstream to be 1
    expect run.transcript[6].upstream to be 1
    expect run.transcript[7].check.upstream to be 1
    expect run.transcript[8].status to be 101
    expect run.transcript[8].tunnel to be 1
    expect run.transcript[9].frames to be 1
    expect run.transcript[9].opcodes[0] to be 1
    expect run.transcript[10].ok to be yes
    expect length(run.proxy.tunnels) to be 0
end

test "run_events records unknown events and invalid operations"
    import RbProxy
    set run to RbProxy.run_events(RbProxy.new_proxy(0), [{kind: "wat"}])
    expect run.ok to be no
    expect length(run.errors) to be 1
    expect contains(run.errors[0], "unknown event kind") to be yes
    set bad to RbProxy.run_events(RbProxy.new_proxy(0), "not a list")
    expect bad.ok to be no
    expect length(bad.errors) to be 1
    set health to RbProxy.run_events(RbProxy.new_proxy(0), [{kind: "health", id: 9, ok: yes}])
    expect health.ok to be no
    expect length(health.errors) to be 1
end

test "config object adds upstreams and tunes health policy"
    import RbProxy
    set config to {
        health_path: "/ready",
        healthy_after: 1,
        unhealthy_after: 1,
        check_interval: 5,
        max_frame: 4096,
        upstreams: ["http://a.test:1", {url: "http://b.test:2", note: "ignored"}]
    }
    set created to RbProxy.proxy_from_config(config)
    expect created.ok to be yes
    expect length(created.proxy.upstreams) to be 2
    expect created.proxy.health_path to be "/ready"
    expect created.proxy.healthy_after to be 1
    expect created.proxy.unhealthy_after to be 1
    expect created.proxy.check_interval to be 5
    expect created.proxy.max_frame to be 4096
    set down to RbProxy.record_health(created.proxy, 1, {ok: no})
    expect down.changed to be yes
    expect down.upstream.healthy to be no
    expect RbProxy.next_health_check(down.proxy).check.target to be "/ready"
    expect RbProxy.proxy_from_config("nope").ok to be no
    expect RbProxy.apply_config(created.proxy, {upstreams: ["http://a.test:1"]}).ok to be no
end

test "the CLI prints usage accept keys routes health checks and events"
    import RbProxy
    set help to RbProxy.run_command(["--help"])
    expect help.ok to be yes
    expect contains(help.output, "rb-proxy") to be yes
    expect contains(help.output, "--upstream URL") to be yes
    expect RbProxy.run_command([]).ok to be yes
    expect RbProxy.run_command(["nope"]).ok to be no
    expect RbProxy.run_command(["--upstream"]).ok to be no
    set accept to RbProxy.run_command(["--accept", "dGhlIHNhbXBsZSBub25jZQ=="])
    expect accept.ok to be yes
    expect accept.output to be "s3pPLMBiTxaQ9kYGzzhZRbK+xOo="
    set routed to RbProxy.run_command(["--upstream", "http://a.test:8080/api", "--route", "/x?q=1"])
    expect routed.ok to be yes
    set summary to json.parse(routed.output)
    expect summary.action to be "forward"
    expect summary.upstream to be 1
    expect summary.target to be "/api/x?q=1"
    set health to RbProxy.run_command(["--upstream", "http://a.test:8080", "--health"])
    expect health.ok to be yes
    set check to json.parse(health.output)
    expect check.upstream to be 1
    expect check.target to be "/health"
    set request_path to "tests/.rb_proxy_request.txt"
    files.write(request_path, "GET /hello HTTP/1.1\r\nHost: front.test\r\n\r\n")
    set from_file to RbProxy.run_command(["--upstream", "http://a.test:8080", "--request", request_path])
    expect from_file.ok to be yes
    expect json.parse(from_file.output).target to be "/hello"
    files.delete(request_path)
    set events_path to "tests/.rb_proxy_events.json"
    files.write(events_path, json.stringify([
        {kind: "upstream", url: "http://a.test:1"},
        {kind: "request", target: "/ok"}
    ]))
    set replayed to RbProxy.run_command(["--events", events_path])
    expect replayed.ok to be yes
    set event_summary to json.parse(replayed.output)
    expect event_summary.processed to be 2
    expect event_summary.transcript[1].upstream to be 1
    files.delete(events_path)
    set config_path to "tests/.rb_proxy_config.json"
    files.write(config_path, json.stringify({health_path: "/healthz", upstreams: ["http://a.test:9"]}))
    set configured to RbProxy.run_command(["--config", config_path, "--route", "/z"])
    expect configured.ok to be yes
    expect json.parse(configured.output).target to be "/z"
    files.delete(config_path)
end
