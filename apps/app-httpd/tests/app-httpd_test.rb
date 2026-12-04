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
    set plus to AppHttpd.parse_request("GET /search?q=a+b&x=%2F HTTP/1.1\r\n\r\n")
    expect AppHttpd.query_value(plus.request.query_params, "q") to be "a b"
    expect AppHttpd.query_value(plus.request.query_params, "x") to be "/"
    expect AppHttpd.percent_decode("%FF", no) to be "%FF"
    expect AppHttpd.percent_decode("%41%42", no) to be "AB"
    expect AppHttpd.percent_decode("a%2Gb", no) to be "a%2Gb"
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
    expect ends_with(AppHttpd.serialize_response(no_content, "GET"), "\r\n\r\n") to be yes
    set not_modified to AppHttpd.make_response(304, [], "ignored")
    expect ends_with(AppHttpd.serialize_response(not_modified, "GET"), "\r\n\r\n") to be yes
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
    set hello to AppHttpd.process_request("GET /hello/Ada HTTP/1.1\r\n\r\n", router, nothing)
    expect json.parse(hello.response.body).message to be "Hello, Ada!"
    set query to AppHttpd.process_request("GET /hello/Ada?name=Grace HTTP/1.1\r\n\r\n", router, nothing)
    expect json.parse(query.response.body).message to be "Hello, Grace!"
    set echo_body to "{\"name\":\"Ada\"}"
    set echo to AppHttpd.process_request("POST /echo HTTP/1.1\r\nContent-Type: application/json\r\nContent-Length: " + to_text(AppHttpd.byte_length(echo_body)) + "\r\n\r\n" + echo_body, router, nothing)
    expect echo.response.status to be 200
    expect json.parse(echo.response.body).received.name to be "Ada"
    set bad_json to AppHttpd.process_request("POST /echo HTTP/1.1\r\nContent-Length: 3\r\n\r\nbad", router, nothing)
    expect bad_json.response.status to be 400
    set missing to AppHttpd.process_request("GET /nope HTTP/1.1\r\n\r\n", router, nothing)
    expect missing.response.status to be 404
    set wrong to AppHttpd.process_request("POST /health HTTP/1.1\r\n\r\n", router, nothing)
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
    set raw to "GET /a HTTP/1.1\r\n\r\nGET /b HTTP/1.1\r\n\r\n"
    set parsed to AppHttpd.parse_requests(raw)
    expect length(parsed) to be 2
    expect parsed[0].request.path to be "/a"
    expect parsed[1].request.path to be "/b"
    set with_tail to AppHttpd.parse_requests("GET /a HTTP/1.1\r\n\r\nGET /b HTTP/1.1\r\n")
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
