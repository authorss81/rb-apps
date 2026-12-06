test "text helpers clamp slices decode paths and format sizes"
    import MiniServeText
    expect MiniServeText.slice_safe("abc", 1, 5) to be "bc"
    expect MiniServeText.slice_safe("abc", -2, 2) to be "ab"
    expect MiniServeText.slice_safe("abc", 9, 2) to be ""
    expect MiniServeText.char_at("abc", 1) to be "b"
    expect MiniServeText.char_at("abc", 9) to be ""
    expect MiniServeText.byte_length("hé") to be 3
    expect MiniServeText.byte_length(42) to be 0
    expect MiniServeText.strip_cr("line\r") to be "line"
    expect MiniServeText.parse_int("+42") to be 42
    expect MiniServeText.parse_int("-7") to be -7
    expect MiniServeText.parse_int("nope") to be nothing
    expect MiniServeText.parse_uint("42") to be 42
    expect MiniServeText.parse_uint("007") to be 7
    expect MiniServeText.parse_uint("+5") to be nothing
    expect MiniServeText.parse_uint("-0") to be nothing
    expect MiniServeText.parse_uint(" 12 ") to be 12
    expect MiniServeText.parse_uint("") to be nothing
    expect MiniServeText.percent_decode("%41%42", no) to be "AB"
    expect MiniServeText.percent_decode("a+b", yes) to be "a b"
    expect MiniServeText.percent_decode("%FF", no) to be "%FF"
    expect MiniServeText.percent_decode("a%2Gb", no) to be "a%2Gb"
    expect MiniServeText.normalize_path("/a/./b/../c") to be "/a/c"
    expect MiniServeText.normalize_path("a\\b") to be "/a/b"
    expect MiniServeText.normalize_path("/dir/") to be "/dir/"
    expect MiniServeText.has_parent_segment("/a/../b") to be yes
    expect MiniServeText.has_parent_segment("/a/..b") to be no
    expect MiniServeText.html_escape("<a&\"'>") to be "&lt;a&amp;&quot;&#39;&gt;"
    expect MiniServeText.url_escape_path("a b/é") to be "a%20b/%C3%A9"
    expect MiniServeText.format_size(0) to be "0 B"
    expect MiniServeText.format_size(1024) to be "1 KiB"
    expect MiniServeText.format_size(1536) to be "1.5 KiB"
    expect MiniServeText.format_size(-1) to be "-"
end

test "header helpers add get set remove values and tokens"
    import MiniServeHttp
    set headers to MiniServeHttp.header_add([], "X-One", "a")
    set headers to MiniServeHttp.header_add(headers, "X-One", "b")
    set headers to MiniServeHttp.header_add(headers, "Connection", "keep-alive, Upgrade")
    expect length(headers) to be 3
    expect MiniServeHttp.header_get(headers, "x-one") to be "a"
    expect MiniServeHttp.header_get(headers, "missing") to be nothing
    expect length(MiniServeHttp.header_values(headers, "X-ONE")) to be 2
    expect MiniServeHttp.header_join_values(headers, "x-one") to be "a, b"
    set replaced to MiniServeHttp.header_set(headers, "x-one", "z")
    expect length(replaced) to be 2
    expect MiniServeHttp.header_get(replaced, "x-one") to be "z"
    set removed to MiniServeHttp.header_remove(headers, "connection")
    expect length(removed) to be 2
    expect MiniServeHttp.header_get(removed, "connection") to be nothing
    expect MiniServeHttp.header_tokens(headers, "connection") to be ["keep-alive", "upgrade"]
    expect MiniServeHttp.header_has_token(headers, "connection", "UPGRADE") to be yes
    expect MiniServeHttp.header_has_token(headers, "connection", "close") to be no
    expect MiniServeHttp.is_header_token("X-Test") to be yes
    expect MiniServeHttp.is_header_token("Bad Name") to be no
end

test "parse GET request headers query and absolute targets"
    import MiniServeHttp
    set raw to "GET /hello%20world?name=Ada+Lovelace&x=%2F HTTP/1.1\r\nHost: Example.TEST\r\nUser-Agent: probe\r\n\r\n"
    set parsed to MiniServeHttp.parse_request(raw)
    expect parsed.ok to be yes
    expect parsed.need_more to be no
    expect parsed.consumed to be length(raw)
    expect parsed.request.method to be "GET"
    expect parsed.request.target to be "/hello%20world?name=Ada+Lovelace&x=%2F"
    expect parsed.request.path to be "/hello world"
    expect parsed.request.query to be "name=Ada+Lovelace&x=%2F"
    expect parsed.request.version to be "HTTP/1.1"
    expect length(parsed.request.headers) to be 2
    expect MiniServeHttp.header_get(parsed.request.headers, "host") to be "Example.TEST"
    expect MiniServeHttp.query_value(parsed.request.query_params, "name") to be "Ada Lovelace"
    expect MiniServeHttp.query_value(parsed.request.query_params, "x") to be "/"
    expect MiniServeHttp.query_value(parsed.request.query_params, "missing") to be nothing
    set absolute to MiniServeHttp.parse_request("GET http://example.test/a%20b?q=one%20two HTTP/1.1\r\nHost: example.test\r\n\r\n")
    expect absolute.ok to be yes
    expect absolute.request.path to be "/a b"
    expect MiniServeHttp.query_value(absolute.request.query_params, "q") to be "one two"
end

test "parse content length in bytes and chunked bodies"
    import MiniServeText
    import MiniServeHttp
    set payload to "héllo"
    set raw to "POST /u HTTP/1.1\r\nHost: x\r\nContent-Type: text/plain\r\nContent-Length: " + to_text(MiniServeText.byte_length(payload)) + "\r\n\r\n" + payload
    set parsed to MiniServeHttp.parse_request(raw)
    expect parsed.ok to be yes
    expect parsed.request.body to be payload
    expect MiniServeText.byte_length(parsed.request.body) to be 6
    expect parsed.consumed to be length(raw)
    set chunked to MiniServeHttp.parse_request("POST /u HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\n5;part=a\r\nhello\r\n6\r\n world\r\n0\r\nX-Trailer: done\r\n\r\n")
    expect chunked.ok to be yes
    expect chunked.request.body to be "hello world"
    expect chunked.consumed > 0 to be yes
    set truncated to MiniServeHttp.parse_request("POST /u HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\n5\r\nhel")
    expect truncated.ok to be no
    expect truncated.need_more to be yes
end

test "parse reports incomplete and malformed requests"
    import MiniServeHttp
    set headers_only to MiniServeHttp.parse_request("GET / HTTP/1.1\r\nHost: x\r\n")
    expect headers_only.ok to be no
    expect headers_only.need_more to be yes
    expect headers_only.message to be "incomplete headers"
    set body_only to MiniServeHttp.parse_request("POST /u HTTP/1.1\r\nHost: x\r\nContent-Length: 10\r\n\r\nabc")
    expect body_only.ok to be no
    expect body_only.need_more to be yes
    expect body_only.message to be "incomplete body"
    expect MiniServeHttp.parse_request("GET /x\r\n\r\n").ok to be no
    expect MiniServeHttp.parse_request("GET /x HTTP/2.0\r\n\r\n").ok to be no
    expect MiniServeHttp.parse_request("GET /x HTTP/1.1\r\nBrokenHeader\r\n\r\n").ok to be no
    expect MiniServeHttp.parse_request("GET /x HTTP/1.1\r\nContent-Length: nope\r\n\r\n").ok to be no
    expect MiniServeHttp.parse_request(42).ok to be no
    set missing_host to MiniServeHttp.parse_request("GET / HTTP/1.1\r\n\r\n")
    expect missing_host.ok to be no
    expect missing_host.message to be "invalid host"
    set duplicate_host to MiniServeHttp.parse_request("GET / HTTP/1.1\r\nHost: a\r\nHost: b\r\n\r\n")
    expect duplicate_host.ok to be no
    expect duplicate_host.message to be "invalid host"
    expect MiniServeHttp.parse_request("GET / HTTP/1.0\r\n\r\n").ok to be yes
end

test "request smuggling defenses reject ambiguous framing"
    import MiniServeHttp
    set both to MiniServeHttp.parse_request("POST /u HTTP/1.1\r\nHost: x\r\nContent-Length: 5\r\nTransfer-Encoding: chunked\r\n\r\n0\r\n\r\n")
    expect both.ok to be no
    expect both.fatal to be yes
    expect both.message to be "conflicting content-length and transfer-encoding"
    set conflicting to MiniServeHttp.parse_request("POST /u HTTP/1.1\r\nHost: x\r\nContent-Length: 5\r\nContent-Length: 6\r\n\r\nhello")
    expect conflicting.ok to be no
    expect conflicting.fatal to be yes
    set folded to MiniServeHttp.parse_request("GET / HTTP/1.1\r\nHost: x\r\nX-Test: a\r\n  b\r\n\r\n")
    expect folded.ok to be no
    expect folded.fatal to be yes
    set plus_cl to MiniServeHttp.parse_request("POST /u HTTP/1.1\r\nHost: x\r\nContent-Length: +5\r\n\r\nhello")
    expect plus_cl.ok to be no
    expect plus_cl.fatal to be yes
    set minus_cl to MiniServeHttp.parse_request("POST /u HTTP/1.1\r\nHost: x\r\nContent-Length: -0\r\n\r\n")
    expect minus_cl.ok to be no
    expect minus_cl.fatal to be yes
end

test "bounded parser enforces header and body limits"
    import MiniServeHttp
    set header_raw to ""
    set index to 0
    while index < 80
        set header_raw to header_raw + "y"
        set index to index + 1
    end
    set bounded to MiniServeHttp.parse_request_bounded("GET / HTTP/1.1\r\nHost: x\r\nX-Long: " + header_raw + "\r\n\r\n", 1024, 32)
    expect bounded.ok to be no
    expect bounded.header_oversized to be yes
    expect bounded.fatal to be yes
    set big_body to MiniServeHttp.parse_request_bounded("POST /u HTTP/1.1\r\nHost: x\r\nContent-Length: 5\r\n\r\nhello", 3, 100)
    expect big_body.ok to be no
    expect big_body.oversized to be yes
    expect big_body.message to be "payload too large"
    set big_chunk to MiniServeHttp.parse_request_bounded("POST /u HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\n5\r\nhello\r\n0\r\n\r\n", 3, 100)
    expect big_chunk.ok to be no
    expect big_chunk.oversized to be yes
end

test "reason phrases cover common statuses and unknown codes"
    import MiniServeHttp
    expect MiniServeHttp.reason_phrase(200) to be "OK"
    expect MiniServeHttp.reason_phrase(201) to be "Created"
    expect MiniServeHttp.reason_phrase(204) to be "No Content"
    expect MiniServeHttp.reason_phrase(206) to be "Partial Content"
    expect MiniServeHttp.reason_phrase(301) to be "Moved Permanently"
    expect MiniServeHttp.reason_phrase(304) to be "Not Modified"
    expect MiniServeHttp.reason_phrase(308) to be "Permanent Redirect"
    expect MiniServeHttp.reason_phrase(400) to be "Bad Request"
    expect MiniServeHttp.reason_phrase(403) to be "Forbidden"
    expect MiniServeHttp.reason_phrase(404) to be "Not Found"
    expect MiniServeHttp.reason_phrase(405) to be "Method Not Allowed"
    expect MiniServeHttp.reason_phrase(409) to be "Conflict"
    expect MiniServeHttp.reason_phrase(413) to be "Payload Too Large"
    expect MiniServeHttp.reason_phrase(416) to be "Range Not Satisfiable"
    expect MiniServeHttp.reason_phrase(431) to be "Request Header Fields Too Large"
    expect MiniServeHttp.reason_phrase(500) to be "Internal Server Error"
    expect MiniServeHttp.reason_phrase(599) to be "Unknown"
end

test "response serialization rejects header injection and bodyless framing"
    import MiniServeHttp
    set injected to MiniServeHttp.make_response(200, [{name: "X-Test", value: "a\r\nX-Injected: yes"}, {name: "Bad Name", value: "ok"}, {name: "X\r\nEvil", value: "bad"}, {name: "X-Good", value: "fine"}], "b")
    set wire to MiniServeHttp.serialize_response(injected, "GET")
    expect contains(wire, "X-Injected") to be no
    expect contains(wire, "Bad Name") to be no
    expect contains(wire, "Evil") to be no
    expect contains(wire, "X-Good: fine\r\n") to be yes
    expect starts_with(wire, "HTTP/1.1 200 OK\r\n") to be yes
    set no_content to MiniServeHttp.make_response(204, [{name: "Content-Length", value: "5"}, {name: "Transfer-Encoding", value: "chunked"}, {name: "X-Keep", value: "yes"}], "ignored")
    set no_content_wire to MiniServeHttp.serialize_response(no_content, "GET")
    expect contains(no_content_wire, "Content-Length") to be no
    expect contains(no_content_wire, "Transfer-Encoding") to be no
    expect contains(no_content_wire, "X-Keep: yes\r\n") to be yes
    set not_modified to MiniServeHttp.make_response(304, [{name: "Transfer-Encoding", value: "chunked"}, {name: "ETag", value: "\"x\""}], "")
    set not_modified_wire to MiniServeHttp.serialize_response(not_modified, "GET")
    expect contains(not_modified_wire, "Transfer-Encoding") to be no
    expect contains(not_modified_wire, "ETag: \"x\"\r\n") to be yes
    set response to MiniServeHttp.text_response(200, "hello", "text/plain; charset=utf-8")
    set head_wire to MiniServeHttp.serialize_response(response, "HEAD")
    expect contains(head_wire, "hello") to be no
    set unsafe_reason to MiniServeHttp.make_response(200, [], "x")
    set unsafe_reason.reason to "ok\r\nX-Injected: yes"
    set reason_wire to MiniServeHttp.serialize_response(unsafe_reason, "GET")
    expect starts_with(reason_wire, "HTTP/1.1 200 OK\r\n") to be yes
    expect contains(reason_wire, "X-Injected") to be no
    set safe_reason to MiniServeHttp.make_response(299, [], "")
    set safe_reason.reason to "Custom"
    expect starts_with(MiniServeHttp.serialize_response(safe_reason, "GET"), "HTTP/1.1 299 Custom\r\n") to be yes
end

test "conditional ETags and ranges produce deterministic responses"
    import MiniServeHttp
    expect MiniServeHttp.normalize_etag("W/\"abc\"") to be "\"abc\""
    expect MiniServeHttp.etag_matches("\"abc\", \"def\"", "\"def\"") to be yes
    expect MiniServeHttp.etag_matches("*", "\"abc\"") to be yes
    expect MiniServeHttp.etag_matches("\"abc\"", "\"def\"") to be no
    set ranges to MiniServeHttp.parse_ranges("bytes=0-1,4-5", 22)
    expect ranges.ok to be yes
    expect length(ranges.ranges) to be 2
    expect ranges.ranges[0].start to be 0
    expect ranges.ranges[0].finish to be 1
    set suffix to MiniServeHttp.parse_ranges("bytes=-3", 22)
    expect suffix.ok to be yes
    expect suffix.ranges[0].start to be 19
    expect suffix.ranges[0].finish to be 21
    set unsat to MiniServeHttp.parse_ranges("bytes=99-100", 22)
    expect unsat.unsatisfiable to be yes
    set body to "0123456789012345678901"
    set request to {method: "GET", path: "/assets/app.css", raw_path: "/assets/app.css", headers: [{name: "Range", value: "bytes=0-1,4-5"}], body: "", params: []}
    set response to MiniServeHttp.range_response(request, body, "text/css; charset=utf-8", "\"etag\"")
    expect response.status to be 206
    expect MiniServeHttp.header_get(response.headers, "Content-Type") to be "multipart/byteranges; boundary=app-miniserve-range-boundary"
    expect contains(response.body, "Content-Range: bytes 0-1/22") to be yes
    expect contains(response.body, "Content-Range: bytes 4-5/22") to be yes
    set stale to {method: "GET", path: "/assets/app.css", raw_path: "/assets/app.css", headers: [{name: "Range", value: "bytes=0-1"}, {name: "If-Range", value: "\"stale\""}], body: "", params: []}
    expect MiniServeHttp.range_response(stale, body, "text/css", "\"etag\"") to be nothing
end

test "static resolution serves indexes extension fallbacks and mime types"
    import MiniServeFiles
    import MiniServe
    set root to "tests/fixtures/public"
    set options to MiniServe.new_options(nothing)
    set index to MiniServeFiles.resolve_static(root, "/", options)
    expect index.ok to be yes
    expect index.path to be "tests/fixtures/public/index.html"
    expect index.content_type to be "text/html; charset=utf-8"
    set fallback to MiniServeFiles.resolve_static(root, "/about", options)
    expect fallback.ok to be yes
    expect fallback.path to be "tests/fixtures/public/about.html"
    set directory to MiniServeFiles.resolve_static(root, "/listme/", options)
    expect directory.ok to be yes
    expect directory.is_directory to be yes
    set traversal to MiniServeFiles.resolve_static(root, "/../outside/secret.txt", options)
    expect traversal.ok to be no
    expect traversal.status to be 403
    set link to MiniServeFiles.resolve_static(root, "/leakdir", options)
    expect link.ok to be no
    expect link.status to be 403
    expect MiniServeFiles.mime_type("x.css") to be "text/css; charset=utf-8"
    expect MiniServeFiles.mime_type("x.json") to be "application/json; charset=utf-8"
    expect MiniServeFiles.mime_type("x.unknown") to be "application/octet-stream"
end

test "directory listing is sorted redirects missing slashes and hides dot files"
    import MiniServeFiles
    import MiniServeHttp
    import MiniServe
    set root to "tests/fixtures/public"
    set options to MiniServe.new_options(nothing)
    set redirect to MiniServeFiles.serve_static({method: "GET", path: "/listme", raw_path: "/listme", headers: [], body: "", params: []}, root, options)
    expect redirect.status to be 301
    expect MiniServeHttp.header_get(redirect.headers, "Location") to be "/listme/"
    set listing to MiniServeFiles.directory_listing_html({method: "GET", path: "/listme/", raw_path: "/listme/", headers: [], body: "", params: []}, root, options)
    expect listing.status to be 200
    expect contains(listing.body, "Index of /listme/") to be yes
    expect contains(listing.body, "sub/") to be yes
    expect contains(listing.body, "one.txt") to be yes
    expect contains(listing.body, "two.txt") to be yes
    expect contains(listing.body, "multipart/form-data") to be no
    expect contains(listing.body, "method=\"post\"") to be no
    set upload_listing to MiniServeFiles.directory_listing_html({method: "GET", path: "/listme/", raw_path: "/listme/", headers: [], body: "", params: []}, root, MiniServe.new_options({uploads: yes}))
    expect contains(upload_listing.body, "multipart/form-data") to be yes
    expect contains(upload_listing.body, "method=\"post\"") to be yes
    set one_at to text.index_of(listing.body, "one.txt")
    set two_at to text.index_of(listing.body, "two.txt")
    expect one_at < two_at to be yes
    set hidden to MiniServeFiles.listing_entries(root, "listing", options)
    expect length(hidden.entries) to be 1
    set shown to MiniServeFiles.listing_entries(root, "listing", MiniServe.new_options({show_hidden: yes}))
    expect length(shown.entries) to be 2
    expect shown.entries[0].name to be ".hidden"
    expect shown.entries[1].name to be "visible.txt"
    set no_listing to MiniServeFiles.serve_static({method: "GET", path: "/listme/", raw_path: "/listme/", headers: [], body: "", params: []}, root, MiniServe.new_options({listing: no}))
    expect no_listing.status to be 403
end

test "serve static returns files conditionals ranges and method errors"
    import MiniServeFiles
    import MiniServeHttp
    import MiniServe
    set root to "tests/fixtures/public"
    set options to MiniServe.new_options(nothing)
    set request to {method: "GET", path: "/about.html", raw_path: "/about.html", headers: [], body: "", params: []}
    set response to MiniServeFiles.serve_static(request, root, options)
    expect response.status to be 200
    expect contains(response.body, "About MiniServe") to be yes
    set etag to MiniServeHttp.header_get(response.headers, "ETag")
    expect is_text(etag) to be yes
    expect MiniServeHttp.header_get(response.headers, "Accept-Ranges") to be "bytes"
    set cached to MiniServeFiles.serve_static({method: "GET", path: "/about.html", raw_path: "/about.html", headers: [{name: "If-None-Match", value: etag}], body: "", params: []}, root, options)
    expect cached.status to be 304
    expect cached.body to be ""
    set range to MiniServeFiles.serve_static({method: "GET", path: "/assets/app.css", raw_path: "/assets/app.css", headers: [{name: "Range", value: "bytes=0-4"}], body: "", params: []}, root, options)
    expect range.status to be 206
    expect range.body to be "body "
    expect MiniServeHttp.header_get(range.headers, "Content-Range") to be "bytes 0-4/22"
    set missing to MiniServeFiles.serve_static({method: "GET", path: "/missing", raw_path: "/missing", headers: [], body: "", params: []}, root, options)
    expect missing.status to be 404
    set forbidden to MiniServeFiles.serve_static({method: "GET", path: "/../outside/secret.txt", raw_path: "/../outside/secret.txt", headers: [], body: "", params: []}, root, options)
    expect forbidden.status to be 403
    set method to MiniServeFiles.serve_static({method: "POST", path: "/about.html", raw_path: "/about.html", headers: [], body: "", params: []}, root, options)
    expect method.status to be 405
    expect MiniServeHttp.header_get(method.headers, "Allow") to be "GET, HEAD"
    set link to MiniServeFiles.serve_static({method: "GET", path: "/leakdir", raw_path: "/leakdir", headers: [], body: "", params: []}, root, options)
    expect link.status to be 403
end

test "symlink targets are read and written through as documented limitations"
    import MiniServeFiles
    import MiniServe
    set root to "tests/fixtures/public"
    set outside to "tests/fixtures/outside"
    files.write(outside + "/upload-target.txt", "OUTSIDE-UPLOAD\n")
    set read_through to MiniServeFiles.serve_static({method: "GET", path: "/leakfile", raw_path: "/leakfile", headers: [], body: "", params: []}, root, MiniServe.new_options(nothing))
    expect read_through.status to be 200
    expect contains(read_through.body, "SYMLINK-SECRET") to be yes
    set write_through to MiniServeFiles.handle_upload({method: "PUT", path: "/leakwrite", raw_path: "/leakwrite", headers: [], body: "THROUGH", params: []}, root, MiniServe.new_options({uploads: yes}))
    expect write_through.status to be 204
    expect files.read(outside + "/upload-target.txt") to be "THROUGH"
    files.write(outside + "/upload-target.txt", "OUTSIDE-UPLOAD\n")
end

test "serve text pipelines requests and reports incomplete buffers"
    import MiniServe
    set options to {root: "tests/fixtures/public"}
    set pipelined to "GET /about.html HTTP/1.1\r\nHost: x\r\n\r\nGET /missing HTTP/1.1\r\nHost: x\r\n\r\n"
    set served to MiniServe.serve_text(pipelined, options)
    expect served.count to be 2
    expect length(served.errors) to be 0
    expect text.count(served.output, "HTTP/1.1 200 OK") to be 1
    expect text.count(served.output, "HTTP/1.1 404 Not Found") to be 1
    expect served.buffered to be ""
    set incomplete to MiniServe.serve_text("GET /about.html HTTP/1.1\r\nHost: x\r\n", options)
    expect incomplete.count to be 0
    expect incomplete.errors to be ["incomplete request"]
    expect contains(incomplete.buffered, "GET /about.html") to be yes
    set lines to MiniServe.serve_lines(["GET /about.html HTTP/1.1", "Host: x", ""], options)
    expect lines.count to be 1
    expect text.count(lines.output, "HTTP/1.1 200 OK") to be 1
end

test "pipelined requests stop at the configured request limit"
    import MiniServe
    set options to {root: "tests/fixtures/public", max_requests: 1}
    set pipelined to "GET /about.html HTTP/1.1\r\nHost: x\r\n\r\nGET /missing HTTP/1.1\r\nHost: x\r\n\r\n"
    set served to MiniServe.serve_text(pipelined, options)
    expect served.count to be 1
    expect served.errors to be ["request limit reached"]
    expect served.limited to be yes
    expect contains(served.buffered, "GET /missing") to be yes
    expect text.count(served.output, "HTTP/1.1 200 OK") to be 1
    expect text.count(served.output, "HTTP/1.1 404 Not Found") to be 0
    set lines to MiniServe.serve_lines(["GET /about.html HTTP/1.1", "Host: x", "", "GET /missing HTTP/1.1", "Host: x", ""], options)
    expect lines.count to be 1
    expect lines.limited to be yes
end

test "multipart parsing caps parts without splitting the whole body"
    import MiniServeFiles
    set body to ""
    set index to 0
    while index < 140
        set body to body + "--X-BOUNDARY\r\n"
        set index to index + 1
    end
    set parsed to MiniServeFiles.parse_multipart(body, "X-BOUNDARY")
    expect parsed.ok to be no
    expect parsed.message to be "too many multipart parts"
end

test "process request reports parse and body limit errors on the wire"
    import MiniServe
    set options to {root: "tests/fixtures/public"}
    set served to MiniServe.process_request("GET /about.html HTTP/1.1\r\nHost: x\r\n\r\n", options)
    expect served.ok to be yes
    expect served.consumed > 0 to be yes
    expect starts_with(served.output, "HTTP/1.1 200 OK\r\n") to be yes
    set too_big to MiniServe.process_request("POST /u HTTP/1.1\r\nHost: x\r\nContent-Length: 9\r\n\r\n", {root: "tests/fixtures/public", max_body: 3})
    expect too_big.ok to be no
    expect too_big.response.status to be 413
    set missing_host to MiniServe.process_request("GET / HTTP/1.1\r\n\r\n", options)
    expect missing_host.ok to be no
    expect missing_host.response.status to be 400
    expect contains(missing_host.output, "Connection: close") to be yes
end

test "PUT upload creates overwrites and DELETE removes files"
    import MiniServeFiles
    import MiniServeHttp
    import MiniServe
    set root to "tests/fixtures/public"
    set target to root + "/uploads/put-test.txt"
    if files.exists(target) is yes then
        files.delete(target)
    end
    set created to MiniServeFiles.handle_upload({method: "PUT", path: "/uploads/put-test.txt", raw_path: "/uploads/put-test.txt", headers: [], body: "hello", params: []}, root, MiniServe.new_options({uploads: yes}))
    expect created.status to be 201
    expect MiniServeHttp.header_get(created.headers, "Location") to be "/uploads/put-test.txt"
    expect files.read(target) to be "hello"
    set overwritten to MiniServeFiles.handle_upload({method: "PUT", path: "/uploads/put-test.txt", raw_path: "/uploads/put-test.txt", headers: [], body: "again", params: []}, root, MiniServe.new_options({uploads: yes}))
    expect overwritten.status to be 204
    expect files.read(target) to be "again"
    set deleted to MiniServeFiles.handle_upload({method: "DELETE", path: "/uploads/put-test.txt", raw_path: "/uploads/put-test.txt", headers: [], body: "", params: []}, root, MiniServe.new_options({uploads: yes}))
    expect deleted.status to be 204
    expect files.exists(target) to be no
    set disabled to MiniServeFiles.handle_upload({method: "PUT", path: "/uploads/x.txt", raw_path: "/uploads/x.txt", headers: [], body: "x", params: []}, root, MiniServe.new_options({uploads: no}))
    expect disabled.status to be 405
    expect MiniServeHttp.header_get(disabled.headers, "Allow") to be "GET, HEAD"
    set traversal to MiniServeFiles.handle_upload({method: "PUT", path: "/../evil.txt", raw_path: "/../evil.txt", headers: [], body: "x", params: []}, root, MiniServe.new_options({uploads: yes}))
    expect traversal.status to be 403
    set options to MiniServeFiles.handle_upload({method: "OPTIONS", path: "/uploads/", raw_path: "/uploads/", headers: [], body: "", params: []}, root, MiniServe.new_options({uploads: yes}))
    expect options.status to be 204
    expect MiniServeHttp.header_get(options.headers, "Allow") to be "GET, HEAD, PUT, POST, DELETE, OPTIONS"
end

test "POST raw uploads report JSON and respect upload limits"
    import MiniServeFiles
    import MiniServe
    set root to "tests/fixtures/public"
    set target to root + "/uploads/post-test.txt"
    if files.exists(target) is yes then
        files.delete(target)
    end
    set created to MiniServeFiles.handle_upload({method: "POST", path: "/uploads/post-test.txt", raw_path: "/uploads/post-test.txt", headers: [{name: "Content-Type", value: "text/plain"}], body: "raw body", params: []}, root, MiniServe.new_options({uploads: yes}))
    expect created.status to be 201
    expect contains(created.body, "\"bytes\": 8") to be yes
    expect files.read(target) to be "raw body"
    files.delete(target)
    set too_big to MiniServeFiles.handle_upload({method: "PUT", path: "/uploads/post-big.txt", raw_path: "/uploads/post-big.txt", headers: [], body: "12345", params: []}, root, MiniServe.new_options({uploads: yes, max_upload: 3}))
    expect too_big.status to be 413
    expect files.exists(root + "/uploads/post-big.txt") to be no
end

test "multipart uploads sanitize file names and create multiple files"
    import MiniServeFiles
    import MiniServe
    set root to "tests/fixtures/public"
    set first to root + "/uploads/mp-a.txt"
    set second to root + "/uploads/mp-b.txt"
    if files.exists(first) is yes then
        files.delete(first)
    end
    if files.exists(second) is yes then
        files.delete(second)
    end
    set body to "--X-BOUNDARY\r\nContent-Disposition: form-data; name=\"file\"; filename=\"mp-a.txt\"\r\nContent-Type: text/plain\r\n\r\nAAA\r\n--X-BOUNDARY\r\nContent-Disposition: form-data; name=\"file\"; filename=\"sub\\mp-b.txt\"\r\n\r\nBBB\r\n--X-BOUNDARY--\r\n"
    set request to {method: "POST", path: "/uploads/", raw_path: "/uploads/", headers: [{name: "Content-Type", value: "multipart/form-data; boundary=X-BOUNDARY"}], body: body, params: []}
    set created to MiniServeFiles.handle_upload(request, root, MiniServe.new_options({uploads: yes}))
    expect created.status to be 201
    expect contains(created.body, "mp-a.txt") to be yes
    expect contains(created.body, "mp-b.txt") to be yes
    expect files.read(first) to be "AAA"
    expect files.read(second) to be "BBB"
    files.delete(first)
    files.delete(second)
    set no_file to {method: "POST", path: "/uploads/", raw_path: "/uploads/", headers: [{name: "Content-Type", value: "multipart/form-data; boundary=X-BOUNDARY"}], body: "--X-BOUNDARY--\r\n", params: []}
    expect MiniServeFiles.handle_upload(no_file, root, MiniServe.new_options({uploads: yes})).status to be 400
    set missing_boundary to {method: "POST", path: "/uploads/", raw_path: "/uploads/", headers: [{name: "Content-Type", value: "multipart/form-data"}], body: "x", params: []}
    expect MiniServeFiles.handle_upload(missing_boundary, root, MiniServe.new_options({uploads: yes})).status to be 415
end

test "TLS configuration validates versions and PEM files"
    import MiniServeTls
    set disabled to MiniServeTls.tls_config({cert: "", key: ""})
    expect disabled.ok to be yes
    expect disabled.enabled to be no
    set cert to "tests/fixtures/tls/cert.pem"
    set key to "tests/fixtures/tls/key.pem"
    set valid to MiniServeTls.tls_config({cert: cert, key: key, min_version: "1.2", max_version: "1.3"})
    expect valid.ok to be yes
    expect valid.enabled to be yes
    expect valid.min_version to be "1.2"
    expect valid.max_version to be "1.3"
    expect contains(valid.cert_pem, "BEGIN CERTIFICATE") to be yes
    expect contains(valid.key_pem, "PRIVATE KEY") to be yes
    expect valid.not_before to be "2020-01-01 00:00:00"
    expect valid.not_after to be "2120-01-01 00:00:00"
    set expired to MiniServeTls.tls_config({cert: "tests/fixtures/tls/expired-cert.pem", key: "tests/fixtures/tls/expired-key.pem"})
    expect expired.ok to be no
    expect contains(expired.message, "expired") to be yes
    set mismatch to MiniServeTls.tls_config({cert: cert, key: "tests/fixtures/tls/mismatch-key.pem"})
    expect mismatch.ok to be no
    expect contains(mismatch.message, "do not match") to be yes
    set truncated to MiniServeTls.tls_config({cert: "tests/fixtures/tls/truncated.pem", key: key})
    expect truncated.ok to be no
    expect length(truncated.message) > 0 to be yes
    expect MiniServeTls.tls_config({cert: cert}).ok to be no
    expect MiniServeTls.tls_config({cert: cert, key: key, min_version: "2.0"}).ok to be no
    expect MiniServeTls.tls_config({cert: cert, key: key, min_version: "1.3", max_version: "1.2"}).ok to be no
    expect MiniServeTls.tls_config({cert: "tests/fixtures/tls/missing.pem", key: key}).ok to be no
    set bad to MiniServeTls.tls_config({cert: "tests/fixtures/tls/bad.pem", key: key})
    expect bad.ok to be no
    expect contains(bad.message, "PEM") to be yes
end

test "TLS client hello exposes SNI and supported versions"
    import MiniServeTls
    set raw to [22, 3, 1, 0, 81, 1, 0, 0, 77, 3, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 19, 1, 1, 0, 0, 34, 0, 0, 0, 21, 0, 19, 0, 0, 16, 97, 112, 105, 46, 101, 120, 97, 109, 112, 108, 101, 46, 116, 101, 115, 116, 0, 43, 0, 5, 4, 3, 4, 3, 3]
    expect MiniServeTls.looks_like_tls(raw) to be yes
    set hello to MiniServeTls.parse_client_hello(raw)
    expect hello.ok to be yes
    expect hello.need_more to be no
    expect hello.sni to be "api.example.test"
    expect hello.legacy_version to be "1.2"
    expect hello.versions to be ["1.3", "1.2"]
    expect hello.cipher_count to be 1
    set truncated to take(raw, 20)
    set partial to MiniServeTls.parse_client_hello(truncated)
    expect partial.ok to be no
    expect partial.need_more to be yes
    set not_tls to [23, 3, 1, 0, 0]
    expect MiniServeTls.looks_like_tls(not_tls) to be no
    expect MiniServeTls.parse_client_hello(not_tls).message to be "not a TLS handshake record"
end

test "TLS redirect responses point plain HTTP at HTTPS"
    import MiniServeTls
    import MiniServeHttp
    set response to MiniServeTls.tls_redirect_response("example.test:8443", "/a b?x=1")
    expect response.status to be 308
    expect MiniServeHttp.header_get(response.headers, "Location") to be "https://example.test:8443/a b?x=1"
    set bare to MiniServeTls.tls_redirect_response("example.test", "path")
    expect MiniServeHttp.header_get(bare.headers, "Location") to be "https://example.test/path"
end

test "CLI prints help version and validates options"
    import MiniServe
    set help to MiniServe.run_command(["--help"])
    expect help.ok to be yes
    expect contains(help.output, "app-miniserve") to be yes
    expect contains(help.output, "no TCP listener") to be yes
    set version to MiniServe.run_command(["--version"])
    expect version.ok to be yes
    expect version.output to be "app-miniserve 0.1.0"
    set unknown to MiniServe.run_command(["--nope"])
    expect unknown.ok to be no
    expect contains(unknown.message, "unknown option") to be yes
    set missing_root to MiniServe.run_command(["--serve", "--root"])
    expect missing_root.ok to be no
    expect contains(missing_root.message, "--root") to be yes
    set bad_max to MiniServe.run_command(["--serve", "--max-upload", "nope"])
    expect bad_max.ok to be no
    expect contains(bad_max.message, "non-negative") to be yes
end

test "CLI replays requests lists directories and checks TLS"
    import MiniServe
    import MiniServeHttp
    set request_path to "tests/fixtures/public/uploads/cli-request.txt"
    if files.exists(request_path) is yes then
        files.delete(request_path)
    end
    files.write(request_path, "GET /about.html HTTP/1.1\r\nHost: x\r\n\r\n")
    set replayed to MiniServe.run_command(["--request", request_path, "--root", "tests/fixtures/public"])
    expect replayed.ok to be yes
    expect contains(replayed.output, "HTTP/1.1 200 OK") to be yes
    expect contains(replayed.output, "About MiniServe") to be yes
    files.write(request_path, "GET /about.html?a=1 HTTP/1.1\r\nHost: example.test:8080\r\n\r\n")
    set redirected to MiniServe.run_command(["--request", request_path, "--redirect-tls"])
    expect redirected.ok to be yes
    expect starts_with(redirected.output, "HTTP/1.1 308 Permanent Redirect\r\n") to be yes
    expect contains(redirected.output, "Location: https://example.test:8080/about.html?a=1") to be yes
    files.delete(request_path)
    set missing to MiniServe.run_command(["--request", "tests/fixtures/public/uploads/missing-request.txt"])
    expect missing.ok to be no
    expect contains(missing.message, "file not found") to be yes
    set listed to MiniServe.run_command(["--list", "tests/fixtures/public/listme"])
    expect listed.ok to be yes
    expect contains(listed.output, "one.txt") to be yes
    expect contains(listed.output, "two.txt") to be yes
    set tls to MiniServe.run_command(["--tls-check", "--tls-cert", "tests/fixtures/tls/cert.pem", "--tls-key", "tests/fixtures/tls/key.pem"])
    expect tls.ok to be yes
    expect contains(tls.output, "\"enabled\": true") to be yes
    set bad_tls to MiniServe.run_command(["--tls-check", "--tls-cert", "tests/fixtures/tls/bad.pem", "--tls-key", "tests/fixtures/tls/key.pem"])
    expect bad_tls.ok to be no
end

test "CLI parses a captured client hello file"
    import MiniServe
    set hello_path to "tests/fixtures/public/uploads/cli-hello.bin"
    if files.exists(hello_path) is yes then
        files.delete(hello_path)
    end
    set raw to [22, 3, 1, 0, 81, 1, 0, 0, 77, 3, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 19, 1, 1, 0, 0, 34, 0, 0, 0, 21, 0, 19, 0, 0, 16, 97, 112, 105, 46, 101, 120, 97, 109, 112, 108, 101, 46, 116, 101, 115, 116, 0, 43, 0, 5, 4, 3, 4, 3, 3]
    files.write(hello_path, bytes_text(raw))
    set parsed to MiniServe.run_command(["--client-hello", hello_path])
    expect parsed.ok to be yes
    expect contains(parsed.output, "\"sni\": \"api.example.test\"") to be yes
    expect contains(parsed.output, "\"versions\": [\"1.3\", \"1.2\"]") to be yes
    files.delete(hello_path)
end

test "options merge defaults and clone TLS records"
    import MiniServe
    set defaults to MiniServe.default_options(0)
    expect defaults.root to be "public"
    expect defaults.index to be "index.html"
    expect defaults.listing to be yes
    expect defaults.uploads to be no
    expect defaults.max_requests to be 100
    set merged to MiniServe.new_options({root: "site", listing: no, uploads: yes, max_upload: 42.9, max_requests: 7, tls: {cert: "cert", min_version: "1.3"}})
    expect merged.root to be "site"
    expect merged.listing to be no
    expect merged.uploads to be yes
    expect merged.max_requests to be 7
    expect merged.max_upload to be 42
    expect merged.tls.cert to be "cert"
    expect merged.tls.key to be ""
    expect merged.tls.min_version to be "1.3"
    expect defaults.tls.cert to be ""
    set fallback to MiniServe.new_options(nothing)
    expect fallback.root to be "public"
end

test "main module re-exports common helper APIs"
    import MiniServe
    set parsed to MiniServe.parse_request("GET /a%20b?q=1 HTTP/1.1\r\nHost: x\r\n\r\n")
    expect parsed.ok to be yes
    expect parsed.request.path to be "/a b"
    expect MiniServe.header_get(parsed.request.headers, "host") to be "x"
    expect MiniServe.query_value(parsed.request.query_params, "q") to be "1"
    expect MiniServe.normalize_path("/a/./b/../c") to be "/a/c"
    expect MiniServe.reason_phrase(200) to be "OK"
    expect MiniServe.mime_type("x.json") to be "application/json; charset=utf-8"
    expect MiniServe.parse_int("42") to be 42
    expect MiniServe.parse_uint("42") to be 42
    expect MiniServe.parse_uint("-1") to be nothing
end
