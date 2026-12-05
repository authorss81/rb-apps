test "reason phrases cover common statuses and unknown codes"
    import AppHttpd
    expect AppHttpd.reason_phrase(200) to be "OK"
    expect AppHttpd.reason_phrase(201) to be "Created"
    expect AppHttpd.reason_phrase(204) to be "No Content"
    expect AppHttpd.reason_phrase(304) to be "Not Modified"
    expect AppHttpd.reason_phrase(400) to be "Bad Request"
    expect AppHttpd.reason_phrase(403) to be "Forbidden"
    expect AppHttpd.reason_phrase(404) to be "Not Found"
    expect AppHttpd.reason_phrase(405) to be "Method Not Allowed"
    expect AppHttpd.reason_phrase(500) to be "Internal Server Error"
    expect AppHttpd.reason_phrase(599) to be "Unknown"
end

test "parse a GET request with headers and query parameters"
    import AppHttpd
    set raw to "GET /hello/Ada?name=Grace&mode=full HTTP/1.1\r\nHost: example.test\r\nUser-Agent: probe\r\n\r\n"
    set parsed to AppHttpd.parse_request(raw)
    expect parsed.ok to be yes
    expect parsed.need_more to be no
    expect parsed.consumed to be length(raw)
    expect parsed.request.method to be "GET"
    expect parsed.request.target to be "/hello/Ada?name=Grace&mode=full"
    expect parsed.request.path to be "/hello/Ada"
    expect parsed.request.query to be "name=Grace&mode=full"
    expect parsed.request.version to be "HTTP/1.1"
    expect parsed.request.body to be ""
    expect length(parsed.request.headers) to be 2
    expect AppHttpd.header_get(parsed.request.headers, "host") to be "example.test"
    expect AppHttpd.header_get(parsed.request.headers, "USER-AGENT") to be "probe"
    expect AppHttpd.query_value(parsed.request.query_params, "name") to be "Grace"
    expect AppHttpd.query_value(parsed.request.query_params, "mode") to be "full"
    expect AppHttpd.query_value(parsed.request.query_params, "missing") to be nothing
end

test "parse a POST request whose content length is measured in bytes"
    import AppHttpd
    set payload to "héllo"
    set raw to "POST /echo HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\nContent-Length: " + to_text(AppHttpd.byte_length(payload)) + "\r\n\r\n" + payload
    set parsed to AppHttpd.parse_request(raw)
    expect parsed.ok to be yes
    expect parsed.request.method to be "POST"
    expect parsed.request.body to be payload
    expect parsed.request.body to be "héllo"
    expect parsed.consumed to be length(raw)
    expect AppHttpd.byte_length(parsed.request.body) to be 6
end

test "parse reports incomplete headers and incomplete bodies"
    import AppHttpd
    set headers_only to AppHttpd.parse_request("GET / HTTP/1.1\r\nHost: x\r\n")
    expect headers_only.ok to be no
    expect headers_only.need_more to be yes
    expect headers_only.message to be "incomplete headers"
    set body_only to AppHttpd.parse_request("POST /echo HTTP/1.1\r\nContent-Length: 10\r\n\r\nabc")
    expect body_only.ok to be no
    expect body_only.need_more to be yes
    expect body_only.message to be "incomplete body"
end

test "parse rejects malformed request lines headers and content length"
    import AppHttpd
    expect AppHttpd.parse_request("GET /x\r\n\r\n").ok to be no
    expect AppHttpd.parse_request("GET /x HTTP/2.0\r\n\r\n").ok to be no
    expect AppHttpd.parse_request("GET /x HTTP/1.1\r\nBrokenHeader\r\n\r\n").ok to be no
    expect AppHttpd.parse_request("GET /x HTTP/1.1\r\nContent-Length: nope\r\n\r\n").ok to be no
    expect AppHttpd.parse_request("GET /x HTTP/1.1\r\n: value\r\n\r\n").ok to be no
    expect AppHttpd.parse_request(42).ok to be no
end

test "parse decodes chunked request bodies with extensions and trailers"
    import AppHttpd
    set raw to "POST /echo HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\n5;part=a\r\nhello\r\n6\r\n world\r\n0\r\nX-Trailer: done\r\n\r\n"
    set parsed to AppHttpd.parse_request(raw)
    expect parsed.ok to be yes
    expect parsed.request.body to be "hello world"
    expect parsed.consumed to be length(raw)
    set truncated to AppHttpd.parse_request("POST /echo HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n5\r\nhel")
    expect truncated.ok to be no
    expect truncated.need_more to be yes
    set bad_size to AppHttpd.parse_request("POST /echo HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\nzz\r\n")
    expect bad_size.ok to be no
    expect bad_size.need_more to be no
end

test "parse handles absolute-form targets and percent decoding"
    import AppHttpd
    set absolute to AppHttpd.parse_request("GET http://example.test/a%20b?q=one%20two HTTP/1.1\r\nHost: example.test\r\n\r\n")
    expect absolute.ok to be yes
    expect absolute.request.path to be "/a b"
    expect AppHttpd.query_value(absolute.request.query_params, "q") to be "one two"
    set plus to AppHttpd.parse_request("GET /search?q=a+b&x=%2F HTTP/1.1\r\nHost: example.test\r\n\r\n")
    expect AppHttpd.query_value(plus.request.query_params, "q") to be "a b"
    expect AppHttpd.query_value(plus.request.query_params, "x") to be "/"
    expect AppHttpd.percent_decode("%FF", no) to be "%FF"
    expect AppHttpd.percent_decode("%41%42", no) to be "AB"
    expect AppHttpd.percent_decode("a%2Gb", no) to be "a%2Gb"
end

test "request line validation handles host targets asterisk forms and token methods"
    import AppHttpd
    set missing_host to AppHttpd.parse_request("GET / HTTP/1.1\r\n\r\n")
    expect missing_host.ok to be no
    expect missing_host.fatal to be yes
    expect missing_host.message to be "invalid host"
    set duplicate_host to AppHttpd.parse_request("GET / HTTP/1.1\r\nHost: a\r\nHost: b\r\n\r\n")
    expect duplicate_host.ok to be no
    expect duplicate_host.message to be "invalid host"
    set empty_host to AppHttpd.parse_request("GET / HTTP/1.1\r\nHost:   \r\n\r\n")
    expect empty_host.ok to be no
    expect empty_host.message to be "invalid host"
    expect AppHttpd.parse_request("GET / HTTP/1.0\r\n\r\n").ok to be yes
    set nul_target to AppHttpd.parse_request("GET /a" + bytes_text([0]) + "b HTTP/1.1\r\nHost: x\r\n\r\n")
    expect nul_target.ok to be no
    expect nul_target.message to be "invalid control character in request target"
    set del_target to AppHttpd.parse_request("GET /a" + bytes_text([127]) + "b HTTP/1.1\r\nHost: x\r\n\r\n")
    expect del_target.ok to be no
    set asterisk to AppHttpd.parse_request("OPTIONS * HTTP/1.1\r\nHost: x\r\n\r\n")
    expect asterisk.ok to be yes
    expect asterisk.request.method to be "OPTIONS"
    expect asterisk.request.target to be "*"
    expect asterisk.request.path to be "*"
    set absolute_query to AppHttpd.parse_request("GET http://example.test?x=1 HTTP/1.1\r\nHost: example.test\r\n\r\n")
    expect absolute_query.request.path to be "/"
    expect absolute_query.request.query to be "x=1"
    expect AppHttpd.query_value(absolute_query.request.query_params, "x") to be "1"
    set search to AppHttpd.parse_request("M-SEARCH * HTTP/1.1\r\nHost: x\r\n\r\n")
    expect search.ok to be yes
    expect search.request.method to be "M-SEARCH"
    expect search.request.path to be "*"
    set custom to AppHttpd.parse_request("X-CUSTOM / HTTP/1.1\r\nHost: x\r\n\r\n")
    expect custom.ok to be yes
    expect custom.request.method to be "X-CUSTOM"
end

test "normalize path collapses dot segments and detects parent traversal"
    import AppHttpd
    expect AppHttpd.normalize_path("/a/./b/../c") to be "/a/c"
    expect AppHttpd.normalize_path("/") to be "/"
    expect AppHttpd.normalize_path("") to be "/"
    expect AppHttpd.normalize_path("a//b/") to be "/a/b/"
    expect AppHttpd.normalize_path("/../etc/passwd") to be "/etc/passwd"
    expect AppHttpd.has_parent_segment("/safe/file.txt") to be no
    expect AppHttpd.has_parent_segment("/../etc/passwd") to be yes
    expect AppHttpd.has_parent_segment("/a/../../b") to be yes
end

test "header helpers are case insensitive and preserve order"
    import AppHttpd
    set headers to []
    set headers to AppHttpd.header_add(headers, "Content-Type", "text/plain")
    set headers to AppHttpd.header_add(headers, "X-Trace", "one")
    set headers to AppHttpd.header_set(headers, "content-type", "application/json")
    expect AppHttpd.header_get(headers, "CONTENT-TYPE") to be "application/json"
    expect AppHttpd.header_get(headers, "x-trace") to be "one"
    expect length(headers) to be 2
    set headers to AppHttpd.header_remove(headers, "X-TRACE")
    expect AppHttpd.header_get(headers, "X-Trace") to be nothing
    expect length(headers) to be 1
    set headers to AppHttpd.header_set(headers, "Server", "custom")
    expect AppHttpd.header_get(headers, "server") to be "custom"
end

test "serialize a response with status reason headers and content length"
    import AppHttpd
    set response to AppHttpd.text_response(201, "created", "text/plain")
    set wire to AppHttpd.serialize_response(response, "GET")
    expect starts_with(wire, "HTTP/1.1 201 Created\r\n") to be yes
    expect contains(wire, "Content-Type: text/plain\r\n") to be yes
    expect contains(wire, "Content-Length: 7\r\n") to be yes
    expect contains(wire, "Server: app-httpd/0.1.0\r\n") to be yes
    expect ends_with(wire, "\r\n\r\ncreated") to be yes
    set custom to AppHttpd.make_response(418, [], "teapot")
    expect contains(AppHttpd.serialize_response(custom, "GET"), "HTTP/1.1 418 Unknown") to be yes
end

test "serialize omits bodies for HEAD 204 and 304 responses"
    import AppHttpd
    set response to AppHttpd.text_response(200, "hello", "text/plain")
    set head_wire to AppHttpd.serialize_response(response, "HEAD")
    expect contains(head_wire, "Content-Length: 5\r\n") to be yes
    expect ends_with(head_wire, "\r\n\r\n") to be yes
    expect contains(head_wire, "hello") to be no
    set no_content to AppHttpd.empty_response(204)
    set no_content_wire to AppHttpd.serialize_response(no_content, "GET")
    expect ends_with(no_content_wire, "\r\n\r\n") to be yes
    expect contains(no_content_wire, "Content-Length") to be no
    set not_modified to AppHttpd.make_response(304, [], "ignored")
    set not_modified_wire to AppHttpd.serialize_response(not_modified, "GET")
    expect ends_with(not_modified_wire, "\r\n\r\n") to be yes
    expect contains(not_modified_wire, "Content-Length") to be no
end

test "json and html responses set content types and encode values"
    import AppHttpd
    set response to AppHttpd.json_response(200, {ok: yes, items: [1, 2]}, [])
    expect AppHttpd.header_get(response.headers, "Content-Type") to be "application/json; charset=utf-8"
    expect response.status to be 200
    expect json.parse(response.body).ok to be yes
    expect json.parse(response.body).items[1] to be 2
    set html to AppHttpd.html_response(200, "<h1>Hi</h1>")
    expect AppHttpd.header_get(html.headers, "Content-Type") to be "text/html; charset=utf-8"
    set moved to AppHttpd.redirect_response(302, "/new")
    expect AppHttpd.header_get(moved.headers, "Location") to be "/new"
end

test "router matches static parameters wildcards and HEAD fallback"
    import AppHttpd
    set route_ok to to(route_req, route_params)
        give back AppHttpd.json_response(200, {ok: yes, path: route_req.path}, [])
    end
    set router to AppHttpd.new_router(0)
    set router to AppHttpd.add_route(router, "GET", "/users/:id", route_ok)
    set router to AppHttpd.add_route(router, "GET", "/assets/*path", route_ok)
    set static_match to AppHttpd.route_match(router, "GET", "/users/42")
    expect static_match.ok to be yes
    expect static_match.params[0].name to be "id"
    expect static_match.params[0].value to be "42"
    set wildcard_match to AppHttpd.route_match(router, "GET", "/assets/css/app.css")
    expect wildcard_match.ok to be yes
    expect wildcard_match.params[0].name to be "path"
    expect wildcard_match.params[0].value to be "css/app.css"
    set head_match to AppHttpd.route_match(router, "HEAD", "/users/42")
    expect head_match.ok to be yes
    set missing to AppHttpd.route_match(router, "GET", "/nope")
    expect missing.ok to be no
    expect missing.allowed to be []
end

test "dispatch returns route output and reports method mismatch and handler errors"
    import AppHttpd
    set dispatch_ok to to(dispatch_req, dispatch_params)
        give back AppHttpd.json_response(200, {ok: yes, path: dispatch_req.path}, [])
    end
    set dispatch_echo to to(echo_req, echo_params)
        set echo_body to AppHttpd.json_body(echo_req)
        if echo_body.ok is no then
            give back AppHttpd.json_response(400, {ok: no, error: echo_body.message}, [])
        end
        give back AppHttpd.json_response(200, {ok: yes, received: echo_body.value}, [])
    end
    set dispatch_boom to to(boom_req, boom_params)
        set boom_number to to_number("not-a-number")
        give back AppHttpd.json_response(200, {value: boom_number}, [])
    end
    set router to AppHttpd.new_router(0)
    set router to AppHttpd.add_route(router, "GET", "/ok", dispatch_ok)
    set router to AppHttpd.add_route(router, "POST", "/echo", dispatch_echo)
    set router to AppHttpd.add_route(router, "GET", "/boom", dispatch_boom)
    set request to {method: "GET", path: "/ok", headers: [], body: "", params: []}
    set response to AppHttpd.dispatch(router, request)
    expect response.status to be 200
    expect json.parse(response.body).path to be "/ok"
    set wrong_method to AppHttpd.dispatch(router, {method: "POST", path: "/ok", headers: [], body: "", params: []})
    expect wrong_method.status to be 405
    expect contains(AppHttpd.header_get(wrong_method.headers, "Allow"), "GET") to be yes
    set missing to AppHttpd.dispatch(router, {method: "GET", path: "/missing", headers: [], body: "", params: []})
    expect missing.status to be 404
    set boom to AppHttpd.dispatch(router, {method: "GET", path: "/boom", headers: [], body: "", params: []})
    expect boom.status to be 500
    set echo to AppHttpd.dispatch(router, {method: "POST", path: "/echo", headers: [], body: "{\"name\":\"Ada\"}", params: []})
    expect echo.status to be 200
    expect json.parse(echo.body).received.name to be "Ada"
end

test "static server resolves index files extensions and mime types"
    import AppHttpd
    set root to "tests/fixtures/public"
    set index to AppHttpd.serve_static({method: "GET", path: "/", headers: [], body: "", params: []}, root)
    expect index.status to be 200
    expect AppHttpd.header_get(index.headers, "Content-Type") to be "text/html; charset=utf-8"
    expect contains(index.body, "Hello from app-httpd") to be yes
    set css to AppHttpd.serve_static({method: "GET", path: "/assets/app.css", headers: [], body: "", params: []}, root)
    expect css.status to be 200
    expect AppHttpd.header_get(css.headers, "Content-Type") to be "text/css; charset=utf-8"
    set data to AppHttpd.serve_static({method: "GET", path: "/assets/data.json", headers: [], body: "", params: []}, root)
    expect AppHttpd.header_get(data.headers, "Content-Type") to be "application/json; charset=utf-8"
    expect json.parse(data.body).name to be "app-httpd"
    set about to AppHttpd.serve_static({method: "GET", path: "/about", headers: [], body: "", params: []}, root)
    expect about.status to be 200
    expect contains(about.body, "About") to be yes
    set docs to AppHttpd.serve_static({method: "GET", path: "/docs/", headers: [], body: "", params: []}, root)
    expect docs.status to be 200
    expect contains(docs.body, "Docs") to be yes
    expect AppHttpd.mime_type("x.unknown") to be "application/octet-stream"
end

test "static server rejects traversal and reports missing assets"
    import AppHttpd
    set root to "tests/fixtures/public"
    set forbidden to AppHttpd.serve_static({method: "GET", path: "/../secret.txt", headers: [], body: "", params: []}, root)
    expect forbidden.status to be 403
    set missing to AppHttpd.serve_static({method: "GET", path: "/no-such-file.txt", headers: [], body: "", params: []}, root)
    expect missing.status to be 404
    set post to AppHttpd.serve_static({method: "POST", path: "/", headers: [], body: "", params: []}, root)
    expect post.status to be 405
    expect AppHttpd.resolve_static(nothing, "/").status to be 404
end

test "static traversal is rejected through the request pipeline"
    import AppHttpd
    set router to AppHttpd.demo_router(0)
    set root to "tests/fixtures/public"
    set plain to AppHttpd.process_request("GET /../secret.txt HTTP/1.1\r\nHost: x\r\n\r\n", router, root)
    expect plain.response.status to be 403
    set encoded to AppHttpd.process_request("GET /%2e%2e/secret.txt HTTP/1.1\r\nHost: x\r\n\r\n", router, root)
    expect encoded.response.status to be 403
    set encoded_slash to AppHttpd.process_request("GET /..%2fsecret.txt HTTP/1.1\r\nHost: x\r\n\r\n", router, root)
    expect encoded_slash.response.status to be 403
    set backslash to AppHttpd.process_request("GET /%2e%2e%5csecret.txt HTTP/1.1\r\nHost: x\r\n\r\n", router, root)
    expect backslash.response.status to be 403
    set no_host to AppHttpd.process_request("GET /../secret.txt HTTP/1.1\r\n\r\n", router, root)
    expect no_host.response.status to be 403
    set piped to AppHttpd.serve_connection("GET /%2e%2e/secret.txt HTTP/1.1\r\n\r\n", router, root, {max_requests: 10})
    expect piped.count to be 1
    expect starts_with(piped.output, "HTTP/1.1 403 Forbidden\r\n") to be yes
    expect piped.closed to be yes
    set handled to AppHttpd.handle_request(router, {method: "GET", path: "/etc/passwd", raw_path: "/../etc/passwd", headers: [], body: "", params: []}, root)
    expect handled.status to be 403
    set handled_encoded to AppHttpd.handle_request(router, {method: "GET", path: "/%2e%2e/etc/passwd", headers: [], body: "", params: []}, root)
    expect handled_encoded.status to be 403
    set served_encoded to AppHttpd.serve_static({method: "GET", path: "/%2e%2e/etc/passwd", headers: [], body: "", params: []}, root)
    expect served_encoded.status to be 403
    set parsed to AppHttpd.parse_request("GET /%2e%2e/etc/passwd HTTP/1.1\r\nHost: x\r\n\r\n")
    expect parsed.request.raw_path to be "/../etc/passwd"
    expect parsed.request.path to be "/etc/passwd"
end

test "static server supports HEAD and conditional ETag requests"
    import AppHttpd
    set root to "tests/fixtures/public"
    set request to {method: "GET", path: "/assets/app.css", headers: [], body: "", params: []}
    set response to AppHttpd.serve_static(request, root)
    set etag to AppHttpd.header_get(response.headers, "ETag")
    expect etag is not nothing to be yes
    expect starts_with(etag, "\"") to be yes
    set head_wire to AppHttpd.serialize_response(response, "HEAD")
    expect contains(head_wire, "Content-Length: " + to_text(AppHttpd.byte_length(response.body))) to be yes
    expect contains(head_wire, response.body) to be no
    set conditional to {method: "GET", path: "/assets/app.css", headers: [{name: "If-None-Match", value: etag}], body: "", params: []}
    expect AppHttpd.serve_static(conditional, root).status to be 304
end

test "handle_request combines routes static files and errors"
    import AppHttpd
    set handle_ok to to(handle_req, handle_params)
        give back AppHttpd.json_response(200, {ok: yes, path: handle_req.path}, [])
    end
    set router to AppHttpd.new_router(0)
    set router to AppHttpd.add_route(router, "GET", "/health", handle_ok)
    set root to "tests/fixtures/public"
    set routed to AppHttpd.handle_request(router, {method: "GET", path: "/health", headers: [], body: "", params: []}, root)
    expect routed.status to be 200
    set static to AppHttpd.handle_request(router, {method: "GET", path: "/about.html", headers: [], body: "", params: []}, root)
    expect static.status to be 200
    set missing to AppHttpd.handle_request(router, {method: "GET", path: "/missing", headers: [], body: "", params: []}, root)
    expect missing.status to be 404
    set wrong to AppHttpd.handle_request(router, {method: "POST", path: "/health", headers: [], body: "", params: []}, root)
    expect wrong.status to be 405
end

test "process_request runs the demo router end to end"
    import AppHttpd
    set router to AppHttpd.demo_router(0)
    set health to AppHttpd.process_request("GET /health HTTP/1.1\r\nHost: x\r\n\r\n", router, nothing)
    expect health.ok to be yes
    expect health.response.status to be 200
    expect starts_with(health.output, "HTTP/1.1 200 OK\r\n") to be yes
    expect json.parse(health.response.body).service to be "app-httpd"
    set hello to AppHttpd.process_request("GET /hello/Ada HTTP/1.1\r\nHost: x\r\n\r\n", router, nothing)
    expect json.parse(hello.response.body).message to be "Hello, Ada!"
    set query to AppHttpd.process_request("GET /hello/Ada?name=Grace HTTP/1.1\r\nHost: x\r\n\r\n", router, nothing)
    expect json.parse(query.response.body).message to be "Hello, Grace!"
    set echo_body to "{\"name\":\"Ada\"}"
    set echo to AppHttpd.process_request("POST /echo HTTP/1.1\r\nHost: x\r\nContent-Type: application/json\r\nContent-Length: " + to_text(AppHttpd.byte_length(echo_body)) + "\r\n\r\n" + echo_body, router, nothing)
    expect echo.response.status to be 200
    expect json.parse(echo.response.body).received.name to be "Ada"
    set bad_json to AppHttpd.process_request("POST /echo HTTP/1.1\r\nHost: x\r\nContent-Length: 3\r\n\r\nbad", router, nothing)
    expect bad_json.response.status to be 400
    set missing to AppHttpd.process_request("GET /nope HTTP/1.1\r\nHost: x\r\n\r\n", router, nothing)
    expect missing.response.status to be 404
    set wrong to AppHttpd.process_request("POST /health HTTP/1.1\r\nHost: x\r\n\r\n", router, nothing)
    expect wrong.response.status to be 405
end

test "process_request turns a malformed request into a 400 response"
    import AppHttpd
    set result to AppHttpd.process_request("BROKEN\r\n\r\n", AppHttpd.demo_router(0), nothing)
    expect result.ok to be no
    expect result.need_more to be no
    expect result.response.status to be 400
    expect starts_with(result.output, "HTTP/1.1 400 Bad Request\r\n") to be yes
end

test "serve_text handles pipelined requests and reports incomplete tails"
    import AppHttpd
    set router to AppHttpd.demo_router(0)
    set first to "GET /health HTTP/1.1\r\nHost: x\r\n\r\n"
    set second to "GET / HTTP/1.1\r\nHost: x\r\n\r\n"
    set served to AppHttpd.serve_text(first + second, router, nothing)
    expect served.count to be 2
    expect length(served.errors) to be 0
    expect text.count(served.output, "HTTP/1.1 200 OK") to be 2
    set incomplete to AppHttpd.serve_text("GET /health HTTP/1.1\r\nHost: x\r\n", router, nothing)
    expect incomplete.count to be 0
    expect length(incomplete.errors) to be 1
    expect incomplete.errors[0] to be "incomplete headers"
end

test "parse_requests reads multiple concatenated requests"
    import AppHttpd
    set raw to "GET /a HTTP/1.1\r\nHost: x\r\n\r\nGET /b HTTP/1.1\r\nHost: x\r\n\r\n"
    set parsed to AppHttpd.parse_requests(raw)
    expect length(parsed) to be 2
    expect parsed[0].request.path to be "/a"
    expect parsed[1].request.path to be "/b"
    set with_tail to AppHttpd.parse_requests("GET /a HTTP/1.1\r\nHost: x\r\n\r\nGET /b HTTP/1.1\r\nHost: x\r\n")
    expect length(with_tail) to be 2
    expect with_tail[1].ok to be no
    expect with_tail[1].need_more to be yes
end

test "json_body validates empty malformed and valid bodies"
    import AppHttpd
    set valid to AppHttpd.json_body({body: "{\"a\": [1, 2, 3]}"})
    expect valid.ok to be yes
    expect valid.value.a[2] to be 3
    set empty to AppHttpd.json_body({body: "   "})
    expect empty.ok to be no
    expect empty.message to be "body is empty"
    set malformed to AppHttpd.json_body({body: "{"})
    expect malformed.ok to be no
    expect malformed.value to be nothing
    set not_text to AppHttpd.json_body({body: 12})
    expect not_text.ok to be no
    set not_record to AppHttpd.json_body("nope")
    expect not_record.ok to be no
end

test "the CLI reports usage and processes a raw request file"
    import AppHttpd
    set help to AppHttpd.run_command(["--help"])
    expect help.ok to be yes
    expect contains(help.output, "app-httpd") to be yes
    expect contains(help.output, "--request FILE") to be yes
    expect AppHttpd.run_command([]).ok to be yes
    expect AppHttpd.run_command(["nope"]).ok to be no
    expect AppHttpd.run_command(["--request"]).ok to be no
    expect AppHttpd.run_command(["--request", "tests/fixtures/no-such-request.txt"]).ok to be no
    set path to "tests/.app_httpd_request.txt"
    files.write(path, "GET /health HTTP/1.1\r\nHost: x\r\n\r\n")
    set served to AppHttpd.run_command(["--request", path])
    expect served.ok to be yes
    expect starts_with(served.output, "HTTP/1.1 200 OK\r\n") to be yes
    expect contains(served.output, "\"service\": \"app-httpd\"") to be yes
    set static_path to "tests/.app_httpd_static_request.txt"
    files.write(static_path, "GET /about.html HTTP/1.1\r\nHost: x\r\n\r\n")
    set static_served to AppHttpd.run_command(["--request", static_path, "--root", "tests/fixtures/public"])
    expect static_served.ok to be yes
    expect contains(static_served.output, "About") to be yes
    files.delete(path)
    files.delete(static_path)
end

test "small text helpers clamp slices and count bytes"
    import AppHttpd
    expect AppHttpd.slice_safe("abc", 1, 5) to be "bc"
    expect AppHttpd.slice_safe("abc", -2, 2) to be "ab"
    expect AppHttpd.slice_safe("abc", 9, 2) to be ""
    expect AppHttpd.char_at("abc", 1) to be "b"
    expect AppHttpd.char_at("abc", 9) to be ""
    expect AppHttpd.byte_length("hé") to be 3
    expect AppHttpd.take_bytes("héllo", 3) to be "hé"
    expect AppHttpd.strip_cr("line\r") to be "line"
    expect AppHttpd.is_blank_text("  \t") to be yes
    expect AppHttpd.is_blank_text("x") to be no
end

test "request smuggling defenses reject ambiguous framing"
    import AppHttpd
    set both to AppHttpd.parse_request("POST /echo HTTP/1.1\r\nContent-Length: 5\r\nTransfer-Encoding: chunked\r\n\r\n0\r\n\r\n")
    expect both.ok to be no
    expect both.fatal to be yes
    expect both.message to be "conflicting content-length and transfer-encoding"
    set conflicting to AppHttpd.parse_request("POST /echo HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 6\r\n\r\nhello")
    expect conflicting.ok to be no
    expect conflicting.fatal to be yes
    expect conflicting.message to be "conflicting content-length"
    set duplicate to AppHttpd.parse_request("POST /echo HTTP/1.1\r\nHost: x\r\nContent-Length: 5, 5\r\n\r\nhello")
    expect duplicate.ok to be yes
    expect duplicate.request.body to be "hello"
    set unsupported to AppHttpd.parse_request("POST /echo HTTP/1.1\r\nTransfer-Encoding: gzip\r\n\r\n")
    expect unsupported.ok to be no
    expect unsupported.message to be "unsupported transfer-encoding"
    set multiple to AppHttpd.parse_request("POST /echo HTTP/1.1\r\nTransfer-Encoding: chunked, chunked\r\n\r\n0\r\n\r\n")
    expect multiple.ok to be no
    expect multiple.message to be "unsupported transfer-encoding"
    set folded to AppHttpd.parse_request("GET / HTTP/1.1\r\nHost: x\r\n X-Folded: y\r\n\r\n")
    expect folded.ok to be no
    expect folded.fatal to be yes
    expect folded.message to be "obsolete line folding"
    set spaced to AppHttpd.parse_request("GET / HTTP/1.1\r\nHost : x\r\n\r\n")
    expect spaced.ok to be no
    expect spaced.message to be "whitespace before header colon"
    set fractional to AppHttpd.parse_request("POST /echo HTTP/1.1\r\nContent-Length: 1.5\r\n\r\nx")
    expect fractional.ok to be no
    expect fractional.message to be "invalid content-length"
    set exponent to AppHttpd.parse_request("POST /echo HTTP/1.1\r\nContent-Length: 1e2\r\n\r\nx")
    expect exponent.ok to be no
    expect exponent.message to be "invalid content-length"
    set empty_transfer to AppHttpd.parse_request("POST /echo HTTP/1.1\r\nTransfer-Encoding: \r\n\r\n")
    expect empty_transfer.ok to be no
    expect empty_transfer.message to be "unsupported transfer-encoding"
    set bare_cr to AppHttpd.parse_request("GET / HTTP/1.1\rHost: x\r\n\r\n")
    expect bare_cr.ok to be no
    expect bare_cr.fatal to be yes
    expect bare_cr.message to be "bare carriage return"
end

test "header value and token helpers expose duplicate headers"
    import AppHttpd
    set headers to [{name: "Connection", value: "keep-alive, Upgrade"}, {name: "Connection", value: "close"}, {name: "X-Trace", value: "a"}]
    expect AppHttpd.header_values(headers, "connection") to be ["keep-alive, Upgrade", "close"]
    expect AppHttpd.header_tokens(headers, "connection") to be ["keep-alive", "upgrade", "close"]
    expect AppHttpd.header_has_token(headers, "Connection", "close") to be yes
    expect AppHttpd.header_has_token(headers, "Connection", "te") to be no
    expect AppHttpd.header_values(headers, "missing") to be []
    expect AppHttpd.is_header_token("X-Trace_1") to be yes
    expect AppHttpd.is_header_token("X Trace") to be no
    expect AppHttpd.is_header_token("") to be no
    expect AppHttpd.has_control_char("ok") to be no
    expect AppHttpd.has_control_char("a\tb") to be no
    expect AppHttpd.has_control_char(bytes_text([0])) to be yes
    expect AppHttpd.has_control_char(bytes_text([127])) to be yes
    expect AppHttpd.parse_int(" 42 ") to be 42
    expect AppHttpd.parse_int("4.5") to be nothing
    expect AppHttpd.parse_int("x") to be nothing
end

test "range parser handles single suffix open multiple and invalid ranges"
    import AppHttpd
    set single to AppHttpd.parse_ranges("bytes=0-9", 100)
    expect single.ok to be yes
    expect single.unsatisfiable to be no
    expect length(single.ranges) to be 1
    expect single.ranges[0].start to be 0
    expect single.ranges[0].finish to be 9
    set suffix to AppHttpd.parse_ranges("bytes=-10", 100)
    expect suffix.ranges[0].start to be 90
    expect suffix.ranges[0].finish to be 99
    set open_ended to AppHttpd.parse_ranges("bytes=90-", 100)
    expect open_ended.ranges[0].start to be 90
    expect open_ended.ranges[0].finish to be 99
    set multi to AppHttpd.parse_ranges("bytes=0-4, 10-14", 100)
    expect length(multi.ranges) to be 2
    expect multi.ranges[0].finish to be 4
    expect multi.ranges[1].start to be 10
    expect multi.ranges[1].finish to be 14
    set clamped to AppHttpd.parse_ranges("bytes=90-1000", 100)
    expect clamped.ranges[0].finish to be 99
    set unsat to AppHttpd.parse_ranges("bytes=200-300", 100)
    expect unsat.ok to be yes
    expect unsat.unsatisfiable to be yes
    expect length(unsat.ranges) to be 0
    set reversed to AppHttpd.parse_ranges("bytes=9-1", 100)
    expect reversed.ok to be yes
    expect reversed.unsatisfiable to be yes
    expect AppHttpd.parse_ranges("items=0-1", 100).ok to be no
    expect AppHttpd.parse_ranges("bytes=x-y", 100).ok to be no
    expect AppHttpd.parse_ranges("bytes=", 100).ok to be no
    expect AppHttpd.content_range_header(1, 3, 10) to be "bytes 1-3/10"
    expect AppHttpd.byte_slice_text("hello", 1, 3) to be "ell"
    expect AppHttpd.byte_slice_text("hello", 4, 1) to be ""
end

test "range responses produce single multipart and unsatisfiable bodies"
    import AppHttpd
    set body to "0123456789"
    set single_request to {method: "GET", headers: [{name: "Range", value: "bytes=1-3"}], body: "", params: []}
    set single to AppHttpd.range_response(single_request, body, "text/plain", "\"tag\"")
    expect single.status to be 206
    expect single.body to be "123"
    expect AppHttpd.header_get(single.headers, "Content-Range") to be "bytes 1-3/10"
    expect AppHttpd.header_get(single.headers, "Accept-Ranges") to be "bytes"
    expect AppHttpd.header_get(single.headers, "ETag") to be "\"tag\""
    set suffix_request to {method: "GET", headers: [{name: "Range", value: "bytes=-2"}], body: "", params: []}
    expect AppHttpd.range_response(suffix_request, body, "text/plain", "\"tag\"").body to be "89"
    set multi_request to {method: "GET", headers: [{name: "Range", value: "bytes=0-1,8-9"}], body: "", params: []}
    set multi to AppHttpd.range_response(multi_request, body, "text/plain", "\"tag\"")
    expect multi.status to be 206
    expect contains(AppHttpd.header_get(multi.headers, "Content-Type"), "multipart/byteranges") to be yes
    expect contains(multi.body, "Content-Range: bytes 0-1/10") to be yes
    expect contains(multi.body, "Content-Range: bytes 8-9/10") to be yes
    expect contains(multi.body, "89") to be yes
    set unsat_request to {method: "GET", headers: [{name: "Range", value: "bytes=50-60"}], body: "", params: []}
    set unsat to AppHttpd.range_response(unsat_request, body, "text/plain", "\"tag\"")
    expect unsat.status to be 416
    expect AppHttpd.header_get(unsat.headers, "Content-Range") to be "bytes */10"
    expect AppHttpd.header_get(unsat.headers, "Accept-Ranges") to be "bytes"
    set stale_request to {method: "GET", headers: [{name: "Range", value: "bytes=0-1"}, {name: "If-Range", value: "\"other\""}], body: "", params: []}
    expect AppHttpd.range_response(stale_request, body, "text/plain", "\"tag\"") to be nothing
    set weak_range_request to {method: "GET", headers: [{name: "Range", value: "bytes=0-1"}, {name: "If-Range", value: "W/\"tag\""}], body: "", params: []}
    expect AppHttpd.range_response(weak_range_request, body, "text/plain", "\"tag\"") to be nothing
    set fresh_request to {method: "GET", headers: [{name: "Range", value: "bytes=0-1"}, {name: "If-Range", value: "\"tag\""}], body: "", params: []}
    expect AppHttpd.range_response(fresh_request, body, "text/plain", "\"tag\"").status to be 206
    expect AppHttpd.range_response({method: "GET", headers: [], body: "", params: []}, body, "text/plain", "\"tag\"") to be nothing
end

test "conditional requests honor etag lists wildcards weak tags and if-match"
    import AppHttpd
    set root to "tests/fixtures/public"
    set base to {method: "GET", path: "/assets/app.css", headers: [], body: "", params: []}
    set etag to AppHttpd.header_get(AppHttpd.serve_static(base, root).headers, "ETag")
    expect etag is not nothing to be yes
    expect AppHttpd.etag_matches("\"other\", " + etag, etag) to be yes
    expect AppHttpd.etag_matches("*", etag) to be yes
    expect AppHttpd.etag_matches("W/" + etag, etag) to be yes
    expect AppHttpd.etag_matches("\"other\"", etag) to be no
    expect AppHttpd.etag_matches(nothing, etag) to be no
    set list_request to {method: "GET", path: "/assets/app.css", headers: [{name: "If-None-Match", value: "\"other\", " + etag}], body: "", params: []}
    set list_response to AppHttpd.serve_static(list_request, root)
    expect list_response.status to be 304
    expect AppHttpd.header_get(list_response.headers, "Accept-Ranges") to be "bytes"
    expect AppHttpd.header_get(list_response.headers, "Cache-Control") to be "no-cache"
    set wildcard_request to {method: "GET", path: "/assets/app.css", headers: [{name: "If-None-Match", value: "*"}], body: "", params: []}
    expect AppHttpd.serve_static(wildcard_request, root).status to be 304
    set weak_request to {method: "GET", path: "/assets/app.css", headers: [{name: "If-None-Match", value: "W/" + etag}], body: "", params: []}
    expect AppHttpd.serve_static(weak_request, root).status to be 304
    set weak_match_request to {method: "GET", path: "/assets/app.css", headers: [{name: "If-Match", value: "W/" + etag}], body: "", params: []}
    expect AppHttpd.serve_static(weak_match_request, root).status to be 412
    set failed_match to {method: "GET", path: "/assets/app.css", headers: [{name: "If-Match", value: "\"other\""}], body: "", params: []}
    set failed_response to AppHttpd.serve_static(failed_match, root)
    expect failed_response.status to be 412
    set passed_match to {method: "GET", path: "/assets/app.css", headers: [{name: "If-Match", value: etag}], body: "", params: []}
    expect AppHttpd.serve_static(passed_match, root).status to be 200
    set post_condition to AppHttpd.evaluate_conditionals({method: "POST", headers: [{name: "If-None-Match", value: etag}], body: "", params: []}, etag, "POST")
    expect post_condition.handled to be yes
    expect post_condition.response.status to be 412
    set no_condition to AppHttpd.evaluate_conditionals({method: "GET", headers: [], body: "", params: []}, etag, "GET")
    expect no_condition.handled to be no
end

test "static server serves byte ranges and honors if-range"
    import AppHttpd
    set root to "tests/fixtures/public"
    set base to {method: "GET", path: "/assets/app.css", headers: [], body: "", params: []}
    set full to AppHttpd.serve_static(base, root)
    set total to AppHttpd.byte_length(full.body)
    expect total > 10 to be yes
    set etag to AppHttpd.header_get(full.headers, "ETag")
    expect AppHttpd.header_get(full.headers, "Accept-Ranges") to be "bytes"
    set range_request to {method: "GET", path: "/assets/app.css", headers: [{name: "Range", value: "bytes=0-4"}], body: "", params: []}
    set part to AppHttpd.serve_static(range_request, root)
    expect part.status to be 206
    expect AppHttpd.byte_length(part.body) to be 5
    expect part.body to be AppHttpd.take_bytes(full.body, 5)
    expect AppHttpd.header_get(part.headers, "Content-Range") to be "bytes 0-4/" + to_text(total)
    expect AppHttpd.header_get(part.headers, "Accept-Ranges") to be "bytes"
    expect AppHttpd.header_get(part.headers, "ETag") to be etag
    set unsat_request to {method: "GET", path: "/assets/app.css", headers: [{name: "Range", value: "bytes=9999-10000"}], body: "", params: []}
    set unsat to AppHttpd.serve_static(unsat_request, root)
    expect unsat.status to be 416
    expect AppHttpd.header_get(unsat.headers, "Content-Range") to be "bytes */" + to_text(total)
    set mismatch_request to {method: "GET", path: "/assets/app.css", headers: [{name: "Range", value: "bytes=0-4"}, {name: "If-Range", value: "\"stale\""}], body: "", params: []}
    set mismatch to AppHttpd.serve_static(mismatch_request, root)
    expect mismatch.status to be 200
    expect AppHttpd.byte_length(mismatch.body) to be total
    set match_request to {method: "GET", path: "/assets/app.css", headers: [{name: "Range", value: "bytes=0-4"}, {name: "If-Range", value: etag}], body: "", params: []}
    expect AppHttpd.serve_static(match_request, root).status to be 206
    set multi_request to {method: "GET", path: "/assets/app.css", headers: [{name: "Range", value: "bytes=0-1,2-3"}], body: "", params: []}
    set multi to AppHttpd.serve_static(multi_request, root)
    expect multi.status to be 206
    expect contains(AppHttpd.header_get(multi.headers, "Content-Type"), "multipart/byteranges") to be yes
    expect contains(multi.body, "Content-Range: bytes 0-1/" + to_text(total)) to be yes
    set head_request to {method: "HEAD", path: "/assets/app.css", headers: [{name: "Range", value: "bytes=0-4"}], body: "", params: []}
    set head_part to AppHttpd.serve_static(head_request, root)
    expect head_part.status to be 206
    set head_wire to AppHttpd.serialize_response(head_part, "HEAD")
    expect contains(head_wire, "Content-Length: 5\r\n") to be yes
    expect contains(head_wire, part.body) to be no
end

test "connection pipeline keeps alive and honors connection tokens"
    import AppHttpd
    set router to AppHttpd.demo_router(0)
    set first to "GET /health HTTP/1.1\r\nHost: x\r\n\r\n"
    set second to "GET / HTTP/1.1\r\nHost: x\r\n\r\n"
    set served to AppHttpd.serve_connection(first + second, router, nothing, {max_requests: 10})
    expect served.count to be 2
    expect served.closed to be no
    expect served.keep_alive to be yes
    expect served.requests to be 2
    expect length(served.errors) to be 0
    expect text.count(served.output, "Connection: keep-alive") to be 2
    expect served.buffered to be ""
    set closing to AppHttpd.serve_connection(first + "GET / HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n", router, nothing, {max_requests: 10})
    expect closing.count to be 2
    expect closing.closed to be yes
    expect closing.keep_alive to be no
    expect text.count(closing.output, "Connection: close") to be 1
    set http10 to AppHttpd.serve_connection("GET /health HTTP/1.0\r\n\r\nGET /health HTTP/1.0\r\n\r\n", router, nothing, {max_requests: 10})
    expect http10.count to be 1
    expect http10.closed to be yes
    expect http10.buffered to be "GET /health HTTP/1.0\r\n\r\n"
    set http10_keep to AppHttpd.serve_connection("GET /health HTTP/1.0\r\nConnection: keep-alive\r\n\r\nGET /health HTTP/1.0\r\nConnection: keep-alive\r\n\r\n", router, nothing, {max_requests: 10})
    expect http10_keep.count to be 2
    expect http10_keep.closed to be no
    expect AppHttpd.request_keep_alive({version: "HTTP/1.1", headers: []}) to be yes
    expect AppHttpd.request_keep_alive({version: "HTTP/1.1", headers: [{name: "Connection", value: "close"}]}) to be no
    expect AppHttpd.request_keep_alive({version: "HTTP/1.0", headers: []}) to be no
    expect AppHttpd.request_keep_alive({version: "HTTP/1.0", headers: [{name: "Connection", value: "keep-alive"}]}) to be yes
end

test "connection max requests closes cleanly and keeps the unread tail"
    import AppHttpd
    set router to AppHttpd.demo_router(0)
    set first to "GET /health HTTP/1.1\r\nHost: x\r\n\r\n"
    set second to "GET / HTTP/1.1\r\nHost: x\r\n\r\n"
    set limited to AppHttpd.serve_connection(first + second, router, nothing, {max_requests: 1})
    expect limited.count to be 1
    expect limited.requests to be 1
    expect limited.closed to be yes
    expect limited.keep_alive to be no
    expect contains(limited.output, "Connection: close") to be yes
    expect limited.buffered to be second
end

test "connection idle and request timeouts are driven by the injected clock"
    import AppHttpd
    set idle_conn to AppHttpd.new_connection({idle_timeout: 5, request_timeout: 10, clock: 100})
    expect idle_conn.clock to be 100
    set idle_wait to AppHttpd.connection_advance(idle_conn, 4)
    expect idle_wait.closed to be no
    expect idle_wait.timed_out to be no
    set idle_trip to AppHttpd.connection_advance(idle_wait.connection, 1)
    expect idle_trip.timed_out to be yes
    expect idle_trip.closed to be yes
    expect idle_trip.reason to be "idle timeout"
    expect idle_trip.output to be ""
    set partial_conn to AppHttpd.new_connection({idle_timeout: 5, request_timeout: 10, clock: 0})
    set fed to AppHttpd.connection_feed(partial_conn, "GET /health HTTP/1.1\r\nHost: x\r\n", AppHttpd.demo_router(0), nothing)
    expect fed.connection.buffer is not "" to be yes
    expect fed.connection.last_activity to be 0
    set slow to AppHttpd.connection_advance(fed.connection, 9)
    expect slow.closed to be no
    set timed to AppHttpd.connection_advance(slow.connection, 1)
    expect timed.timed_out to be yes
    expect timed.closed to be yes
    expect timed.reason to be "request timeout"
    expect starts_with(timed.output, "HTTP/1.1 408 Request Timeout\r\n") to be yes
    expect contains(timed.output, "Connection: close") to be yes
    set disabled to AppHttpd.new_connection({idle_timeout: 0, request_timeout: 0, clock: 0})
    set disabled_wait to AppHttpd.connection_advance(disabled, 1000)
    expect disabled_wait.closed to be no
    set slow_start to AppHttpd.new_connection({idle_timeout: 100, request_timeout: 10, clock: 0})
    set slow_first to AppHttpd.connection_feed(slow_start, "GET /health HTTP/1.1\r\n", AppHttpd.demo_router(0), nothing)
    set slow_wait to AppHttpd.connection_advance(slow_first.connection, 5)
    expect slow_wait.closed to be no
    set slow_more to AppHttpd.connection_feed(slow_wait.connection, "Host: x\r\n", AppHttpd.demo_router(0), nothing)
    set slow_expire to AppHttpd.connection_advance(slow_more.connection, 5)
    expect slow_expire.timed_out to be yes
    expect slow_expire.reason to be "request timeout"
    expect starts_with(slow_expire.output, "HTTP/1.1 408 Request Timeout\r\n") to be yes
end

test "connection enforces header and body limits and closes on smuggling"
    import AppHttpd
    set router to AppHttpd.demo_router(0)
    set header_conn to AppHttpd.new_connection({max_header_bytes: 16})
    set header_feed to AppHttpd.connection_feed(header_conn, "GET / HTTP/1.1\r\nX-Long: 0123456789", router, nothing)
    expect header_feed.connection.closed to be yes
    expect starts_with(header_feed.output, "HTTP/1.1 431 Request Header Fields Too Large\r\n") to be yes
    expect length(header_feed.errors) to be 1
    set complete_header_conn to AppHttpd.new_connection({max_header_bytes: 16})
    set complete_header_feed to AppHttpd.connection_feed(complete_header_conn, "GET / HTTP/1.1\r\nHost: x\r\n\r\n", router, nothing)
    expect complete_header_feed.connection.closed to be yes
    expect starts_with(complete_header_feed.output, "HTTP/1.1 431 Request Header Fields Too Large\r\n") to be yes
    set multibyte_conn to AppHttpd.new_connection({max_header_bytes: 24})
    set multibyte_feed to AppHttpd.connection_feed(multibyte_conn, "GET / HTTP/1.1\r\nX: é\r\n\r\n", router, nothing)
    expect multibyte_feed.connection.closed to be yes
    expect starts_with(multibyte_feed.output, "HTTP/1.1 431 Request Header Fields Too Large\r\n") to be yes
    set body_conn to AppHttpd.new_connection({max_body_bytes: 3})
    set body_feed to AppHttpd.connection_feed(body_conn, "POST /echo HTTP/1.1\r\nContent-Length: 5\r\n\r\nhelloGET /health HTTP/1.1\r\n\r\n", router, nothing)
    expect body_feed.connection.closed to be yes
    expect starts_with(body_feed.output, "HTTP/1.1 413 Payload Too Large\r\n") to be yes
    expect length(body_feed.responses) to be 1
    set early_body_conn to AppHttpd.new_connection({max_body_bytes: 3})
    set early_body_feed to AppHttpd.connection_feed(early_body_conn, "POST /echo HTTP/1.1\r\nContent-Length: 5\r\n\r\n", router, nothing)
    expect early_body_feed.connection.closed to be yes
    expect starts_with(early_body_feed.output, "HTTP/1.1 413 Payload Too Large\r\n") to be yes
    set chunk_conn to AppHttpd.new_connection({max_body_bytes: 3})
    set chunk_feed to AppHttpd.connection_feed(chunk_conn, "POST /echo HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\n4\r\nab", router, nothing)
    expect chunk_feed.connection.closed to be yes
    expect starts_with(chunk_feed.output, "HTTP/1.1 413 Payload Too Large\r\n") to be yes
    expect length(chunk_feed.responses) to be 1
    set chunk_ok_conn to AppHttpd.new_connection({max_body_bytes: 4})
    set chunk_ok_feed to AppHttpd.connection_feed(chunk_ok_conn, "POST /echo HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\n4\r\nnull\r\n0\r\n\r\n", router, nothing)
    expect chunk_ok_feed.connection.closed to be no
    expect starts_with(chunk_ok_feed.output, "HTTP/1.1 200 OK\r\n") to be yes
    set raw to "POST /echo HTTP/1.1\r\nContent-Length: 0\r\nTransfer-Encoding: chunked\r\n\r\n0\r\n\r\nGET /health HTTP/1.1\r\n\r\n"
    set smuggled to AppHttpd.serve_connection(raw, router, nothing, {max_requests: 10})
    expect smuggled.count to be 1
    expect smuggled.closed to be yes
    expect contains(smuggled.output, "HTTP/1.1 400 Bad Request") to be yes
    expect contains(smuggled.output, "Connection: close") to be yes
    expect smuggled.errors[0] to be "conflicting content-length and transfer-encoding"
end

test "reason phrases cover slice two statuses"
    import AppHttpd
    expect AppHttpd.reason_phrase(206) to be "Partial Content"
    expect AppHttpd.reason_phrase(304) to be "Not Modified"
    expect AppHttpd.reason_phrase(408) to be "Request Timeout"
    expect AppHttpd.reason_phrase(412) to be "Precondition Failed"
    expect AppHttpd.reason_phrase(416) to be "Range Not Satisfiable"
    expect AppHttpd.reason_phrase(431) to be "Request Header Fields Too Large"
    expect AppHttpd.reason_phrase(505) to be "HTTP Version Not Supported"
end

test "CLI advertises and validates keep-alive options"
    import AppHttpd
    set help to AppHttpd.run_command(["--help"])
    expect contains(help.output, "--keep-alive") to be yes
    expect contains(help.output, "--max-requests") to be yes
    expect contains(help.output, "--idle-timeout") to be yes
    set missing to AppHttpd.run_command(["--serve", "--max-requests"])
    expect missing.ok to be no
    set bad to AppHttpd.run_command(["--serve", "--max-requests", "nope"])
    expect bad.ok to be no
    set negative to AppHttpd.run_command(["--serve", "--max-requests", "-1"])
    expect negative.ok to be no
    set idle_bad to AppHttpd.run_command(["--serve", "--idle-timeout", "nope"])
    expect idle_bad.ok to be no
    set idle_negative to AppHttpd.run_command(["--serve", "--idle-timeout", "-5"])
    expect idle_negative.ok to be no
end
