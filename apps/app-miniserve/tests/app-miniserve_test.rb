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
    set response to MiniServeHttp.range_response(request, body, "text/css; charset=utf-8", "\"etag\"", no)
    expect response.status to be 206
    expect MiniServeHttp.header_get(response.headers, "Content-Type") to be "multipart/byteranges; boundary=app-miniserve-range-boundary"
    expect contains(response.body, "Content-Range: bytes 0-1/22") to be yes
    expect contains(response.body, "Content-Range: bytes 4-5/22") to be yes
    set stale to {method: "GET", path: "/assets/app.css", raw_path: "/assets/app.css", headers: [{name: "Range", value: "bytes=0-1"}, {name: "If-Range", value: "\"stale\""}], body: "", params: []}
    expect MiniServeHttp.range_response(stale, body, "text/css", "\"etag\"", no) to be nothing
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
    set raw_big to MiniServeFiles.handle_upload({method: "POST", path: "/uploads/post-raw-big.txt", raw_path: "/uploads/post-raw-big.txt", headers: [{name: "Content-Type", value: "text/plain"}], body: "12345", params: []}, root, MiniServe.new_options({uploads: yes, max_upload: 3}))
    expect raw_big.status to be 413
    expect files.exists(root + "/uploads/post-raw-big.txt") to be no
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
    expect MiniServeHttp.header_get(response.headers, "Location") to be "https://example.test:8443/a%20b?x=1"
    set unicode to MiniServeTls.tls_redirect_response("example.test", "/café?q=1")
    expect MiniServeHttp.header_get(unicode.headers, "Location") to be "https://example.test/caf%C3%A9?q=1"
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
    set redirected to MiniServe.run_command(["--request", request_path, "--redirect-tls", "--public-host", "example.test:8080"])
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
    import MiniServeText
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
    expect MiniServe.expect_is_acceptable([]) to be yes
    expect MiniServe.path_has_control("ok") to be no
    expect MiniServe.path_has_control(MiniServeText.percent_decode("bad%00", no)) to be yes
    expect MiniServe.host_is_safe("example.test:8443") to be yes
    expect MiniServe.host_is_safe("evil.test@attacker.test") to be no
    expect MiniServe.options_response(MiniServe.new_options(nothing)).status to be 204
end

test "responses always include baseline security headers"
    import MiniServeHttp
    set wire to MiniServeHttp.serialize_response(MiniServeHttp.text_response(200, "ok", "text/plain; charset=utf-8"), "GET")
    expect contains(wire, "X-Content-Type-Options: nosniff\r\n") to be yes
    expect contains(wire, "X-Frame-Options: DENY\r\n") to be yes
    expect contains(wire, "Referrer-Policy: no-referrer\r\n") to be yes
    set custom to MiniServeHttp.make_response(200, [{name: "X-Frame-Options", value: "SAMEORIGIN"}], "body")
    set custom_wire to MiniServeHttp.serialize_response(custom, "GET")
    expect contains(custom_wire, "X-Frame-Options: SAMEORIGIN\r\n") to be yes
    expect contains(custom_wire, "X-Frame-Options: DENY") to be no
    set listing_wire to MiniServeHttp.serialize_response(MiniServeHttp.html_response(200, "<h1>x</h1>"), "GET")
    expect contains(listing_wire, "X-Content-Type-Options: nosniff\r\n") to be yes
end

test "decoded targets reject control bytes and encoded traversal"
    import MiniServe
    import MiniServeFiles
    import MiniServeText
    set options to {root: "tests/fixtures/public"}
    set nul to MiniServe.process_request("GET /bad%00name HTTP/1.1\r\nHost: x\r\n\r\n", options)
    expect nul.response.status to be 400
    expect contains(nul.output, "HTTP/1.1 400 Bad Request") to be yes
    set traversal to MiniServe.process_request("GET /%2e%2e/outside/secret.txt HTTP/1.1\r\nHost: x\r\n\r\n", options)
    expect traversal.response.status to be 403
    set upload to MiniServeFiles.upload_target("tests/fixtures/public", MiniServeText.percent_decode("/bad%00.txt", no))
    expect upload.ok to be no
    expect upload.status to be 400
    set directory to MiniServeFiles.upload_directory("tests/fixtures/public", MiniServeText.percent_decode("/up%00loads", no))
    expect directory.ok to be no
    expect directory.status to be 400
end

test "OPTIONS advertises supported methods with and without uploads"
    import MiniServe
    import MiniServeHttp
    set request to {method: "OPTIONS", path: "*", raw_path: "*", headers: [], body: "", params: []}
    set plain to MiniServe.serve_request(request, MiniServe.new_options(nothing))
    expect plain.status to be 204
    expect MiniServeHttp.header_get(plain.headers, "Allow") to be "GET, HEAD, OPTIONS"
    set enabled to MiniServe.serve_request(request, MiniServe.new_options({uploads: yes}))
    expect enabled.status to be 204
    expect MiniServeHttp.header_get(enabled.headers, "Allow") to be "GET, HEAD, PUT, POST, DELETE, OPTIONS"
    set parsed to MiniServe.process_request("OPTIONS * HTTP/1.1\r\nHost: x\r\n\r\n", {root: "tests/fixtures/public"})
    expect parsed.response.status to be 204
    expect contains(parsed.output, "Allow: GET, HEAD, OPTIONS\r\n") to be yes
end

test "directory redirects preserve queries and escape paths"
    import MiniServeFiles
    import MiniServeHttp
    import MiniServe
    set request to {method: "GET", path: "/listme", raw_path: "/listme", query: "a=1&b=two", headers: [], body: "", params: []}
    set redirect to MiniServeFiles.serve_static(request, "tests/fixtures/public", MiniServe.new_options(nothing))
    expect redirect.status to be 301
    expect MiniServeHttp.header_get(redirect.headers, "Location") to be "/listme/?a=1&b=two"
    set plain to MiniServeFiles.serve_static({method: "GET", path: "/listme", raw_path: "/listme", headers: [], body: "", params: []}, "tests/fixtures/public", MiniServe.new_options(nothing))
    expect MiniServeHttp.header_get(plain.headers, "Location") to be "/listme/"
end

test "directory listings support ETag conditional requests"
    import MiniServeFiles
    import MiniServeHttp
    import MiniServe
    set options to MiniServe.new_options(nothing)
    set request to {method: "GET", path: "/listme/", raw_path: "/listme/", headers: [], body: "", params: []}
    set listing to MiniServeFiles.directory_listing_html(request, "tests/fixtures/public", options)
    set etag to MiniServeHttp.header_get(listing.headers, "ETag")
    expect is_text(etag) to be yes
    expect starts_with(etag, "\"") to be yes
    set cached_request to {method: "GET", path: "/listme/", raw_path: "/listme/", headers: [{name: "If-None-Match", value: etag}], body: "", params: []}
    set cached to MiniServeFiles.directory_listing_html(cached_request, "tests/fixtures/public", options)
    expect cached.status to be 304
    expect cached.body to be ""
    expect MiniServeHttp.header_get(cached.headers, "ETag") to be etag
end

test "Expect headers are accepted or rejected deterministically"
    import MiniServe
    set options to {root: "tests/fixtures/public"}
    set accepted to MiniServe.process_request("GET /about.html HTTP/1.1\r\nHost: x\r\nExpect: 100-continue\r\n\r\n", options)
    expect accepted.ok to be yes
    expect accepted.response.status to be 200
    set rejected to MiniServe.process_request("POST /uploads/x HTTP/1.1\r\nHost: x\r\nExpect: something-else\r\nContent-Length: 1\r\n\r\nx", options)
    expect rejected.ok to be no
    expect rejected.response.status to be 417
    expect contains(rejected.output, "Connection: close\r\n") to be yes
    set duplicate to MiniServe.process_request("GET /about.html HTTP/1.1\r\nHost: x\r\nExpect: 100-continue\r\nExpect: 100-continue\r\n\r\n", options)
    expect duplicate.response.status to be 417
end

test "connection headers reflect keep-alive policy"
    import MiniServe
    set options to {root: "tests/fixtures/public"}
    set http10 to MiniServe.process_request("GET /about.html HTTP/1.0\r\nHost: x\r\n\r\n", options)
    expect contains(http10.output, "Connection: close\r\n") to be yes
    set keep10 to MiniServe.process_request("GET /about.html HTTP/1.0\r\nHost: x\r\nConnection: keep-alive\r\n\r\n", options)
    expect contains(keep10.output, "Connection: keep-alive\r\n") to be yes
    set close11 to MiniServe.process_request("GET /about.html HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n", options)
    expect contains(close11.output, "Connection: close\r\n") to be yes
    set normal to MiniServe.process_request("GET /about.html HTTP/1.1\r\nHost: x\r\n\r\n", options)
    expect contains(normal.output, "Connection: close\r\n") to be no
end

test "oversized request targets return URI too long"
    import MiniServe
    set target to "/"
    set index to 0
    while index < 9000
        set target to target + "a"
        set index to index + 1
    end
    set served to MiniServe.process_request("GET " + target + " HTTP/1.1\r\nHost: x\r\n\r\n", {root: "tests/fixtures/public", max_header: 20000})
    expect served.ok to be no
    expect served.response.status to be 414
    expect served.message to be "request target too large"
end

test "CLI exposes request and upload limit flags"
    import MiniServe
    set listed to MiniServe.run_command(["--list", "tests/fixtures/public/listme", "--max-body", "1024", "--max-header", "2048", "--max-requests", "5", "--no-redirect-tls"])
    expect listed.ok to be yes
    expect contains(listed.output, "one.txt") to be yes
    set bad_body to MiniServe.run_command(["--list", "tests/fixtures/public/listme", "--max-body", "nope"])
    expect bad_body.ok to be no
    expect contains(bad_body.message, "--max-body") to be yes
    set negative to MiniServe.run_command(["--list", "tests/fixtures/public/listme", "--max-header", "-1"])
    expect negative.ok to be no
    expect contains(negative.message, "--max-header") to be yes
    set bad_requests to MiniServe.run_command(["--list", "tests/fixtures/public/listme", "--max-requests", "nope"])
    expect bad_requests.ok to be no
    expect contains(bad_requests.message, "--max-requests") to be yes
end

test "TLS redirects reject unsafe host values"
    import MiniServeTls
    import MiniServeHttp
    set at_host to MiniServeTls.tls_redirect_response("evil.test@attacker.test", "/x")
    expect at_host.status to be 400
    set slash_host to MiniServeTls.tls_redirect_response("evil.test/x", "/x")
    expect slash_host.status to be 400
    set space_host to MiniServeTls.tls_redirect_response("example.test :8080", "/x")
    expect space_host.status to be 400
    set ipv6 to MiniServeTls.tls_redirect_response("[::1]:8443", "/x")
    expect ipv6.status to be 308
    expect MiniServeHttp.header_get(ipv6.headers, "Location") to be "https://[::1]:8443/x"
end

test "MIME types cover additional modern assets"
    import MiniServeFiles
    expect MiniServeFiles.mime_type("app.webmanifest") to be "application/manifest+json; charset=utf-8"
    expect MiniServeFiles.mime_type("bundle.map") to be "application/json; charset=utf-8"
    expect MiniServeFiles.mime_type("photo.avif") to be "image/avif"
    expect MiniServeFiles.mime_type("font.otf") to be "font/otf"
    expect MiniServeFiles.mime_type("data.csv") to be "text/csv; charset=utf-8"
    expect MiniServeFiles.mime_type("config.toml") to be "application/toml; charset=utf-8"
end

test "overlapping ranges coalesce and HEAD avoids range body amplification"
    import MiniServeHttp
    import MiniServeText
    set body to ""
    set index to 0
    while index < 4096
        set body to body + "a"
        set index to index + 1
    end
    set range_header to "bytes="
    set index to 0
    while index < 64
        if index > 0 then
            set range_header to range_header + ","
        end
        set range_header to range_header + "0-"
        set index to index + 1
    end
    set request to {method: "GET", path: "/big.txt", raw_path: "/big.txt", headers: [{name: "Range", value: range_header}], body: "", params: []}
    set response to MiniServeHttp.range_response(request, body, "text/plain", "\"etag\"", no)
    expect response.status to be 206
    expect response.body to be body
    expect length(MiniServeHttp.header_values(response.headers, "Content-Range")) to be 1
    set head_request to {method: "HEAD", path: "/big.txt", raw_path: "/big.txt", headers: [{name: "Range", value: "bytes=0-9,20-29"}], body: "", params: []}
    set head_response to MiniServeHttp.range_response(head_request, body, "text/plain", "\"etag\"", yes)
    expect head_response.status to be 206
    expect head_response.body to be ""
    set head_length to MiniServeHttp.header_get(head_response.headers, "Content-Length")
    expect is_text(head_length) to be yes
    expect MiniServeText.parse_uint(head_length) > 0 to be yes
    set head_wire to MiniServeHttp.serialize_response(head_response, "HEAD")
    expect contains(head_wire, "Content-Length: " + head_length + "\r\n") to be yes
    expect contains(head_wire, "Range Not Satisfiable") to be no
    set tricky to "app-miniserve-range-boundary"
    set index to 0
    while index < 1000
        set tricky to tricky + "x"
        set index to index + 1
    end
    set tricky_request to {method: "GET", path: "/tricky.txt", raw_path: "/tricky.txt", headers: [{name: "Range", value: "bytes=0-4,10-14"}], body: "", params: []}
    set tricky_response to MiniServeHttp.range_response(tricky_request, tricky, "text/plain", "\"etag\"", no)
    expect tricky_response.status to be 206
    expect starts_with(MiniServeHttp.header_get(tricky_response.headers, "Content-Type"), "multipart/byteranges; boundary=") to be yes
end

test "large directory listings sort linearly and cap size reads"
    import MiniServeFiles
    import MiniServe
    set root to "tests/fixtures/public/uploads"
    set created to []
    set index to 0
    while index < 140
        set target to root + "/bulk-" + to_text(index) + ".txt"
        files.write(target, "x")
        set created to push(created, target)
        set index to index + 1
    end
    set listing to MiniServeFiles.listing_entries(root, "", MiniServe.new_options(nothing))
    expect listing.ok to be yes
    set names to []
    set sized to 0
    for each entry in listing.entries
        if starts_with(entry.name, "bulk-") then
            set names to push(names, entry.name)
            if entry.size >= 0 then
                set sized to sized + 1
            end
        end
    end
    expect length(names) to be 140
    expect names to be sort(names)
    expect sized to be 0
    set capped to MiniServeFiles.listing_entries(root, "", MiniServe.new_options({listing_size_limit: 0}))
    set capped_names to []
    for each entry in capped.entries
        if starts_with(entry.name, "bulk-") then
            set capped_names to push(capped_names, entry.name)
        end
    end
    expect length(capped_names) to be 140
    for each target in created
        if files.exists(target) is yes then
            files.delete(target)
        end
    end
end

test "HTTPS redirects require and enforce a canonical public host"
    import MiniServe
    import MiniServeTls
    import MiniServeHttp
    set rejected to MiniServeTls.tls_redirect_response_allowed("attacker.example", "/", "example.test")
    expect rejected.status to be 400
    set accepted to MiniServeTls.tls_redirect_response_allowed("example.test", "/x y", "example.test")
    expect accepted.status to be 308
    expect MiniServeHttp.header_get(accepted.headers, "Location") to be "https://example.test/x%20y"
    set port_ok to MiniServeTls.tls_redirect_response_allowed("example.test:443", "/", "example.test")
    expect port_ok.status to be 308
    set request to {method: "GET", path: "/", raw_path: "/", query: "", headers: [{name: "Host", value: "attacker.example"}], body: "", params: [], version: "HTTP/1.1"}
    set served to MiniServe.serve_request(request, {redirect_tls: yes, public_host: "example.test"})
    expect served.status to be 400
    expect MiniServeHttp.header_get(served.headers, "Location") to be nothing
    set unconfigured to MiniServe.serve_request(request, {redirect_tls: yes})
    expect unconfigured.status to be 400
    set good_request to {method: "GET", path: "/", raw_path: "/", query: "", headers: [{name: "Host", value: "example.test"}], body: "", params: [], version: "HTTP/1.1"}
    set good to MiniServe.serve_request(good_request, {redirect_tls: yes, public_host: "example.test"})
    expect good.status to be 308
    expect MiniServeHttp.header_get(good.headers, "Location") to be "https://example.test/"
end

test "TLS versions ASN1 offsets headers and unbounded parser are hardened"
    import MiniServeTls
    import MiniServeHttp
    import MiniServeText
    expect MiniServeTls.tls_version_rank("1.0") to be -1
    expect MiniServeTls.tls_version_rank("1.1") to be -1
    expect MiniServeTls.tls_version_rank("1.2") to be 12
    expect MiniServeTls.tls_version_rank("1.3") to be 13
    set cert to "tests/fixtures/tls/cert.pem"
    set key to "tests/fixtures/tls/key.pem"
    expect MiniServeTls.tls_config({cert: cert, key: key, min_version: "1.0"}).ok to be no
    expect MiniServeTls.tls_config({cert: cert, key: key, min_version: "1.1"}).ok to be no
    set plus to MiniServeTls.msl_asn1_time_text(bytes_from_text("20000101000000+0530"))
    expect plus.ok to be yes
    expect plus.text to be "1999-12-31 18:30:00"
    set minus to MiniServeTls.msl_asn1_time_text(bytes_from_text("20000101000000-0500"))
    expect minus.ok to be yes
    expect minus.text to be "2000-01-01 05:00:00"
    expect MiniServeTls.msl_asn1_time_text(42).ok to be no
    expect MiniServeTls.msl_asn1_time_text(bytes_from_text("20000101000000+9999")).ok to be no
    expect MiniServeHttp.header_get([{name: 42, value: "x"}, {name: "ok", value: "v"}, {value: "z"}], "ok") to be "v"
    expect MiniServeHttp.header_get([], nothing) to be nothing
    expect MiniServeHttp.header_values([{name: nothing, value: "x"}, {name: "X", value: "y"}], "x") to be ["y"]
    set parsed to MiniServeHttp.parse_request_bounded("GET / HTTP/1.1\r\nHost: x\r\n\r\n", nothing, nothing)
    expect parsed.ok to be yes
end

test "raw POST uploads are bounded end to end"
    import MiniServe
    set root to "tests/fixtures/public"
    set target to root + "/uploads/raw-e2e-big.txt"
    if files.exists(target) is yes then
        files.delete(target)
    end
    set served to MiniServe.process_request("POST /uploads/raw-e2e-big.txt HTTP/1.1\r\nHost: x\r\nContent-Type: text/plain\r\nContent-Length: 5\r\n\r\n12345", {root: root, uploads: yes, max_upload: 1})
    expect served.response.status to be 413
    expect files.exists(target) to be no
end
