test "reason phrases cover common server statuses and unknown codes"
    import AppMiniserve
    expect AppMiniserve.reason_phrase(200) to be "OK"
    expect AppMiniserve.reason_phrase(201) to be "Created"
    expect AppMiniserve.reason_phrase(206) to be "Partial Content"
    expect AppMiniserve.reason_phrase(301) to be "Moved Permanently"
    expect AppMiniserve.reason_phrase(304) to be "Not Modified"
    expect AppMiniserve.reason_phrase(400) to be "Bad Request"
    expect AppMiniserve.reason_phrase(403) to be "Forbidden"
    expect AppMiniserve.reason_phrase(404) to be "Not Found"
    expect AppMiniserve.reason_phrase(405) to be "Method Not Allowed"
    expect AppMiniserve.reason_phrase(409) to be "Conflict"
    expect AppMiniserve.reason_phrase(413) to be "Payload Too Large"
    expect AppMiniserve.reason_phrase(416) to be "Range Not Satisfiable"
    expect AppMiniserve.reason_phrase(500) to be "Internal Server Error"
    expect AppMiniserve.reason_phrase(599) to be "Unknown"
end

test "percent encoding decoding and size formatting are deterministic"
    import AppMiniserve
    expect AppMiniserve.percent_encode("a b.txt") to be "a%20b.txt"
    expect AppMiniserve.percent_encode("safe-name_1.txt") to be "safe-name_1.txt"
    expect AppMiniserve.percent_encode("café") to be "caf%C3%A9"
    expect AppMiniserve.percent_decode("a%20b.txt", no) to be "a b.txt"
    expect AppMiniserve.percent_decode("caf%C3%A9", no) to be "café"
    expect AppMiniserve.percent_decode("%2e%2e", no) to be ".."
    expect AppMiniserve.format_size(512) to be "512 B"
    expect AppMiniserve.format_size(2048) to be "2 KiB"
    expect AppMiniserve.format_size(1048576) to be "1 MiB"
    expect AppMiniserve.format_size(2147483648) to be "2 GiB"
    expect AppMiniserve.format_size("bad") to be "-"
end

test "html escaping protects directory listing markup"
    import AppMiniserve
    expect AppMiniserve.html_escape("<a & b>") to be "&lt;a &amp; b&gt;"
    expect AppMiniserve.html_attr("a\"b'c") to be "a&quot;b&#39;c"
    expect AppMiniserve.html_escape(nothing) to be ""
end

test "parse a GET request with host headers and query parameters"
    import AppMiniserve
    set raw to "GET /about.txt?download=1 HTTP/1.1\r\nHost: example.test\r\nAccept: */*\r\n\r\n"
    set parsed to AppMiniserve.parse_request(raw)
    expect parsed.ok to be yes
    expect parsed.need_more to be no
    expect parsed.consumed to be length(raw)
    expect parsed.request.method to be "GET"
    expect parsed.request.path to be "/about.txt"
    expect parsed.request.query to be "download=1"
    expect AppMiniserve.query_value(parsed.request.query_params, "download") to be "1"
    expect AppMiniserve.header_get(parsed.request.headers, "HOST") to be "example.test"
end

test "parse POST bodies measured in bytes and chunked uploads"
    import AppMiniserve
    set payload to "héllo"
    set raw to "POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Type: text/plain\r\nContent-Length: " + to_text(AppMiniserve.byte_length(payload)) + "\r\n\r\n" + payload
    set parsed to AppMiniserve.parse_request(raw)
    expect parsed.ok to be yes
    expect parsed.request.body to be payload
    expect AppMiniserve.byte_length(parsed.request.body) to be 6
    set chunked to AppMiniserve.parse_request("POST /upload/ HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\n5\r\nhello\r\n6\r\n world\r\n0\r\n\r\n")
    expect chunked.ok to be yes
    expect chunked.request.body to be "hello world"
end

test "parse reports incomplete requests and rejects malformed framing"
    import AppMiniserve
    set headers_only to AppMiniserve.parse_request("GET / HTTP/1.1\r\nHost: x\r\n")
    expect headers_only.ok to be no
    expect headers_only.need_more to be yes
    set body_only to AppMiniserve.parse_request("POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Length: 10\r\n\r\nabc")
    expect body_only.ok to be no
    expect body_only.need_more to be yes
    expect AppMiniserve.parse_request("GET /x HTTP/2.0\r\n\r\n").ok to be no
    expect AppMiniserve.parse_request("GET /x HTTP/1.1\r\nBrokenHeader\r\n\r\n").ok to be no
    expect AppMiniserve.parse_request("POST / HTTP/1.1\r\nHost: x\r\nContent-Length: 1\r\nContent-Length: 2\r\n\r\nab").ok to be no
    expect AppMiniserve.parse_request("POST / HTTP/1.1\r\nHost: x\r\nContent-Length: 1\r\nTransfer-Encoding: chunked\r\n\r\n0\r\n\r\n").ok to be no
end

test "normalized paths detect traversal before serving"
    import AppMiniserve
    expect AppMiniserve.normalize_path("/a/./b/../c") to be "/a/c"
    expect AppMiniserve.normalize_path("") to be "/"
    expect AppMiniserve.normalize_path("a//b/") to be "/a/b/"
    expect AppMiniserve.has_parent_segment("/../etc/passwd") to be yes
    expect AppMiniserve.has_parent_segment("/safe/file.txt") to be no
    set encoded to AppMiniserve.parse_request("GET /%2e%2e/etc/passwd HTTP/1.1\r\nHost: x\r\n\r\n")
    expect encoded.ok to be yes
    expect AppMiniserve.has_parent_segment(encoded.request.raw_path) to be yes
    set response to AppMiniserve.handle_request(AppMiniserve.new_router(0), encoded.request, "tests/fixtures/public")
    expect response.status to be 403
end

test "header helpers are case insensitive and list aware"
    import AppMiniserve
    set headers to []
    set headers to AppMiniserve.header_add(headers, "Content-Type", "text/plain")
    set headers to AppMiniserve.header_add(headers, "X-Trace", "one")
    set headers to AppMiniserve.header_add(headers, "X-Trace", "two")
    set headers to AppMiniserve.header_set(headers, "content-type", "application/json")
    expect AppMiniserve.header_get(headers, "CONTENT-TYPE") to be "application/json"
    expect length(AppMiniserve.header_values(headers, "x-trace")) to be 2
    expect AppMiniserve.header_join_values(headers, "X-Trace") to be "one, two"
    expect AppMiniserve.header_has_token(headers, "X-Trace", "two") to be yes
    set headers to AppMiniserve.header_remove(headers, "X-TRACE")
    expect AppMiniserve.header_get(headers, "X-Trace") to be nothing
end

test "response serialization blocks header injection and bodyless framing"
    import AppMiniserve
    set injected to AppMiniserve.make_response(200, [{name: "X-Test", value: "a\r\nX-Injected: yes"}, {name: "Bad Name", value: "ok"}, {name: "X-Good", value: "fine"}], "b")
    set wire to AppMiniserve.serialize_response(injected, "GET")
    expect contains(wire, "X-Injected") to be no
    expect contains(wire, "Bad Name") to be no
    expect contains(wire, "X-Good: fine\r\n") to be yes
    set no_content to AppMiniserve.make_response(204, [{name: "Content-Length", value: "5"}, {name: "Transfer-Encoding", value: "chunked"}], "ignored")
    set no_content_wire to AppMiniserve.serialize_response(no_content, "GET")
    expect contains(no_content_wire, "Content-Length") to be no
    expect contains(no_content_wire, "Transfer-Encoding") to be no
end

test "MIME type lookup covers common static assets"
    import AppMiniserve
    expect AppMiniserve.mime_type("index.html") to be "text/html; charset=utf-8"
    expect AppMiniserve.mime_type("app.css") to be "text/css; charset=utf-8"
    expect AppMiniserve.mime_type("app.js") to be "application/javascript; charset=utf-8"
    expect AppMiniserve.mime_type("data.json") to be "application/json; charset=utf-8"
    expect AppMiniserve.mime_type("logo.svg") to be "image/svg+xml"
    expect AppMiniserve.mime_type("photo.PNG") to be "image/png"
    expect AppMiniserve.mime_type("font.woff2") to be "font/woff2"
    expect AppMiniserve.mime_type("archive") to be "application/octet-stream"
end

test "static resolution finds files directories indexes and rejects traversal"
    import AppMiniserve
    set root to "tests/fixtures/public"
    expect AppMiniserve.resolve_static(root, "/about.txt").ok to be yes
    expect AppMiniserve.resolve_static(root, "/about.txt").is_dir to be no
    expect AppMiniserve.resolve_static(root, "/docs/").ok to be yes
    expect AppMiniserve.resolve_static(root, "/docs/").is_dir to be yes
    expect AppMiniserve.resolve_static(root, "/missing.txt").ok to be no
    expect AppMiniserve.resolve_static(root, "/missing.txt").status to be 404
    expect AppMiniserve.resolve_static(root, "/../about.txt").status to be 403
    expect AppMiniserve.resolve_static(nothing, "/about.txt").status to be 404
end

test "serve index files and redirect directory paths without a slash"
    import AppMiniserve
    set root to "tests/fixtures/public"
    set router to AppMiniserve.new_router(0)
    set home to AppMiniserve.parse_request("GET / HTTP/1.1\r\nHost: x\r\n\r\n")
    set home_response to AppMiniserve.handle_request(router, home.request, root)
    expect home_response.status to be 200
    expect contains(home_response.body, "miniserve home") to be yes
    set docs to AppMiniserve.parse_request("GET /docs/ HTTP/1.1\r\nHost: x\r\n\r\n")
    set docs_response to AppMiniserve.handle_request(router, docs.request, root)
    expect docs_response.status to be 200
    expect contains(docs_response.body, "Docs index") to be yes
    set redirect to AppMiniserve.parse_request("GET /docs HTTP/1.1\r\nHost: x\r\n\r\n")
    set redirect_response to AppMiniserve.handle_request(router, redirect.request, root)
    expect redirect_response.status to be 301
    expect AppMiniserve.header_get(redirect_response.headers, "Location") to be "/docs/"
end

test "directory listings are sorted escaped linked and hide dotfiles"
    import AppMiniserve
    set router to AppMiniserve.new_router(0)
    set parsed to AppMiniserve.parse_request("GET /listing/ HTTP/1.1\r\nHost: x\r\n\r\n")
    set response to AppMiniserve.handle_request(router, parsed.request, "tests/fixtures/public")
    expect response.status to be 200
    expect AppMiniserve.header_get(response.headers, "Content-Type") to be "text/html; charset=utf-8"
    expect contains(response.body, "Index of /listing/") to be yes
    expect contains(response.body, "alpha.txt") to be yes
    expect contains(response.body, "nested/") to be yes
    expect contains(response.body, "space%20name.txt") to be yes
    expect contains(response.body, "space name.txt") to be yes
    expect contains(response.body, "&lt;script&gt;.txt") to be yes
    expect contains(response.body, "<script>.txt") to be no
    expect contains(response.body, ".hidden.txt") to be no
    expect text.index_of(response.body, "nested/") < text.index_of(response.body, "alpha.txt") to be yes
    expect AppMiniserve.header_get(response.headers, "X-Content-Type-Options") to be "nosniff"
    set hidden_router to AppMiniserve.new_router({hidden: yes, uploads: yes})
    set hidden_response to AppMiniserve.handle_request(hidden_router, parsed.request, "tests/fixtures/public")
    expect contains(hidden_response.body, ".hidden.txt") to be yes
    expect contains(hidden_response.body, "enctype=\"multipart/form-data\"") to be yes
end

test "empty directories say so and disabled listings return forbidden"
    import AppMiniserve
    set parsed to AppMiniserve.parse_request("GET /empty/ HTTP/1.1\r\nHost: x\r\n\r\n")
    set listing to AppMiniserve.handle_request(AppMiniserve.new_router(0), parsed.request, "tests/fixtures/public")
    expect listing.status to be 200
    expect contains(listing.body, "This directory is empty.") to be yes
    set disabled to AppMiniserve.new_router({listing: no})
    set forbidden to AppMiniserve.handle_request(disabled, parsed.request, "tests/fixtures/public")
    expect forbidden.status to be 403
end

test "static files carry MIME security headers and HEAD omits the body"
    import AppMiniserve
    set router to AppMiniserve.new_router(0)
    set parsed to AppMiniserve.parse_request("GET /assets/app.css HTTP/1.1\r\nHost: x\r\n\r\n")
    set response to AppMiniserve.handle_request(router, parsed.request, "tests/fixtures/public")
    expect response.status to be 200
    expect AppMiniserve.header_get(response.headers, "Content-Type") to be "text/css; charset=utf-8"
    expect AppMiniserve.header_get(response.headers, "Accept-Ranges") to be "bytes"
    expect AppMiniserve.header_get(response.headers, "X-Content-Type-Options") to be "nosniff"
    expect AppMiniserve.header_get(response.headers, "X-Frame-Options") to be "DENY"
    set head to AppMiniserve.parse_request("HEAD /assets/app.css HTTP/1.1\r\nHost: x\r\n\r\n")
    set head_response to AppMiniserve.handle_request(router, head.request, "tests/fixtures/public")
    set head_wire to AppMiniserve.serialize_response(head_response, "HEAD")
    expect contains(head_wire, "Content-Type: text/css") to be yes
    expect contains(head_wire, "body { color") to be no
end

test "ETag conditionals support 304 and 412 responses"
    import AppMiniserve
    set root to "tests/fixtures/public"
    set router to AppMiniserve.new_router(0)
    set body to "about miniserve\n"
    set etag to "\"" + hash.sha256(body) + "\""
    set request to AppMiniserve.parse_request("GET /about.txt HTTP/1.1\r\nHost: x\r\nIf-None-Match: " + etag + "\r\n\r\n")
    set response to AppMiniserve.handle_request(router, request.request, root)
    expect response.status to be 304
    expect AppMiniserve.header_get(response.headers, "ETag") to be etag
    set failed to AppMiniserve.parse_request("GET /about.txt HTTP/1.1\r\nHost: x\r\nIf-Match: \"stale\"\r\n\r\n")
    set failed_response to AppMiniserve.handle_request(router, failed.request, root)
    expect failed_response.status to be 412
end

test "single open suffix multipart and unsatisfiable ranges"
    import AppMiniserve
    set root to "tests/fixtures/public"
    set router to AppMiniserve.new_router(0)
    set body to files.read("tests/fixtures/public/assets/app.css")
    set etag to "\"" + hash.sha256(body) + "\""
    set single to AppMiniserve.parse_request("GET /assets/app.css HTTP/1.1\r\nHost: x\r\nRange: bytes=0-9\r\n\r\n")
    set single_response to AppMiniserve.handle_request(router, single.request, root)
    expect single_response.status to be 206
    expect AppMiniserve.byte_length(single_response.body) to be 10
    expect AppMiniserve.header_get(single_response.headers, "Content-Range") to be "bytes 0-9/" + to_text(AppMiniserve.byte_length(body))
    set open to AppMiniserve.parse_request("GET /assets/app.css HTTP/1.1\r\nHost: x\r\nRange: bytes=-8\r\n\r\n")
    set open_response to AppMiniserve.handle_request(router, open.request, root)
    expect open_response.status to be 206
    expect AppMiniserve.byte_length(open_response.body) to be 8
    set multi to AppMiniserve.parse_request("GET /assets/app.css HTTP/1.1\r\nHost: x\r\nRange: bytes=0-3,5-8\r\n\r\n")
    set multi_response to AppMiniserve.handle_request(router, multi.request, root)
    expect multi_response.status to be 206
    expect starts_with(AppMiniserve.header_get(multi_response.headers, "Content-Type"), "multipart/byteranges") to be yes
    expect text.count(multi_response.body, "Content-Range:") to be 2
    set unsat to AppMiniserve.parse_request("GET /assets/app.css HTTP/1.1\r\nHost: x\r\nRange: bytes=99999-100000\r\n\r\n")
    set unsat_response to AppMiniserve.handle_request(router, unsat.request, root)
    expect unsat_response.status to be 416
    expect AppMiniserve.header_get(unsat_response.headers, "Content-Range") to be "bytes */" + to_text(AppMiniserve.byte_length(body))
    set stale to AppMiniserve.parse_request("GET /assets/app.css HTTP/1.1\r\nHost: x\r\nRange: bytes=0-3\r\nIf-Range: \"stale\"\r\n\r\n")
    set stale_response to AppMiniserve.handle_request(router, stale.request, root)
    expect stale_response.status to be 200
    set fresh to AppMiniserve.parse_request("GET /assets/app.css HTTP/1.1\r\nHost: x\r\nRange: bytes=0-3\r\nIf-Range: " + etag + "\r\n\r\n")
    set fresh_response to AppMiniserve.handle_request(router, fresh.request, root)
    expect fresh_response.status to be 206
end

test "range amplification is bounded to a full response"
    import AppMiniserve
    set ranges to ""
    set i to 0
    while i < 70
        if ranges is "" then
            set ranges to "0-0"
        else
            set ranges to ranges + ",0-0"
        end
        set i to i + 1
    end
    set request to AppMiniserve.parse_request("GET /about.txt HTTP/1.1\r\nHost: x\r\nRange: bytes=" + ranges + "\r\n\r\n")
    set response to AppMiniserve.handle_request(AppMiniserve.new_router(0), request.request, "tests/fixtures/public")
    expect response.status to be 200
end

test "uploads are rejected unless enabled"
    import AppMiniserve
    set body to "raw data"
    set raw to "PUT /upload/raw-disabled.txt HTTP/1.1\r\nHost: x\r\nContent-Length: " + to_text(AppMiniserve.byte_length(body)) + "\r\n\r\n" + body
    set parsed to AppMiniserve.parse_request(raw)
    set response to AppMiniserve.handle_request(AppMiniserve.new_router(0), parsed.request, "tests/fixtures/public")
    expect response.status to be 405
    expect contains(AppMiniserve.header_get(response.headers, "Allow"), "GET") to be yes
end

test "multipart uploads write files and report created"
    import AppMiniserve
    set boundary to "miniserve-test-boundary"
    set body to "--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"upload-one.txt\"\r\nContent-Type: text/plain\r\n\r\nhello upload\r\n--" + boundary + "--\r\n"
    set raw to "POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Type: multipart/form-data; boundary=" + boundary + "\r\nContent-Length: " + to_text(AppMiniserve.byte_length(body)) + "\r\n\r\n" + body
    set parsed to AppMiniserve.parse_request(raw)
    set router to AppMiniserve.new_router({uploads: yes})
    set response to AppMiniserve.handle_request(router, parsed.request, "tests/fixtures/public")
    expect response.status to be 201
    expect contains(response.body, "upload-one.txt") to be yes
    expect AppMiniserve.header_get(response.headers, "Location") to be "/upload/"
    expect files.exists("tests/fixtures/public/upload/upload-one.txt") to be yes
    expect files.read("tests/fixtures/public/upload/upload-one.txt") to be "hello upload"
    files.delete("tests/fixtures/public/upload/upload-one.txt")
end

test "multipart uploads accept several files in one request"
    import AppMiniserve
    set boundary to "multi-boundary"
    set body to "--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"multi-a.txt\"\r\n\r\nA\r\n--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"multi-b.txt\"\r\n\r\nB\r\n--" + boundary + "--\r\n"
    set raw to "POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Type: multipart/form-data; boundary=" + boundary + "\r\nContent-Length: " + to_text(AppMiniserve.byte_length(body)) + "\r\n\r\n" + body
    set parsed to AppMiniserve.parse_request(raw)
    set response to AppMiniserve.handle_request(AppMiniserve.new_router({uploads: yes}), parsed.request, "tests/fixtures/public")
    expect response.status to be 201
    expect files.exists("tests/fixtures/public/upload/multi-a.txt") to be yes
    expect files.exists("tests/fixtures/public/upload/multi-b.txt") to be yes
    expect files.read("tests/fixtures/public/upload/multi-b.txt") to be "B"
    files.delete("tests/fixtures/public/upload/multi-a.txt")
    files.delete("tests/fixtures/public/upload/multi-b.txt")
end

test "uploads refuse overwrites unless overwrite is enabled"
    import AppMiniserve
    set target to "tests/fixtures/public/upload/conflict.txt"
    files.write(target, "old")
    set body to "new"
    set raw to "PUT /upload/conflict.txt HTTP/1.1\r\nHost: x\r\nContent-Length: 3\r\n\r\n" + body
    set parsed to AppMiniserve.parse_request(raw)
    set conflict to AppMiniserve.handle_request(AppMiniserve.new_router({uploads: yes}), parsed.request, "tests/fixtures/public")
    expect conflict.status to be 409
    expect files.read(target) to be "old"
    set replaced to AppMiniserve.handle_request(AppMiniserve.new_router({uploads: yes, overwrite: yes}), parsed.request, "tests/fixtures/public")
    expect replaced.status to be 201
    expect files.read(target) to be "new"
    files.delete(target)
end

test "raw PUT uploads and nested HTTP paths"
    import AppMiniserve
    set body to "put body"
    set raw to "PUT /upload/raw-put.txt HTTP/1.1\r\nHost: x\r\nContent-Type: text/plain\r\nContent-Length: " + to_text(AppMiniserve.byte_length(body)) + "\r\n\r\n" + body
    set parsed to AppMiniserve.parse_request(raw)
    set response to AppMiniserve.handle_request(AppMiniserve.new_router({uploads: yes}), parsed.request, "tests/fixtures/public")
    expect response.status to be 201
    expect files.read("tests/fixtures/public/upload/raw-put.txt") to be "put body"
    files.delete("tests/fixtures/public/upload/raw-put.txt")
end

test "upload validation rejects traversal duplicates and oversized bodies"
    import AppMiniserve
    set boundary to "unsafe-boundary"
    set body to "--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"../escape.txt\"\r\n\r\nbad\r\n--" + boundary + "--\r\n"
    set raw to "POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Type: multipart/form-data; boundary=" + boundary + "\r\nContent-Length: " + to_text(AppMiniserve.byte_length(body)) + "\r\n\r\n" + body
    set parsed to AppMiniserve.parse_request(raw)
    set response to AppMiniserve.handle_request(AppMiniserve.new_router({uploads: yes}), parsed.request, "tests/fixtures/public")
    expect response.status to be 400
    expect files.exists("tests/fixtures/public/escape.txt") to be no
    set duplicate_body to "--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"same.txt\"\r\n\r\nA\r\n--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"same.txt\"\r\n\r\nB\r\n--" + boundary + "--\r\n"
    set duplicate_raw to "POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Type: multipart/form-data; boundary=" + boundary + "\r\nContent-Length: " + to_text(AppMiniserve.byte_length(duplicate_body)) + "\r\n\r\n" + duplicate_body
    set duplicate_parsed to AppMiniserve.parse_request(duplicate_raw)
    set duplicate_response to AppMiniserve.handle_request(AppMiniserve.new_router({uploads: yes}), duplicate_parsed.request, "tests/fixtures/public")
    expect duplicate_response.status to be 400
    set big_body to "1234567890"
    set big_raw to "PUT /upload/big.txt HTTP/1.1\r\nHost: x\r\nContent-Length: 10\r\n\r\n" + big_body
    set big_parsed to AppMiniserve.parse_request(big_raw)
    set big_response to AppMiniserve.handle_request(AppMiniserve.new_router({uploads: yes, max_upload_bytes: 4}), big_parsed.request, "tests/fixtures/public")
    expect big_response.status to be 413
    expect files.exists("tests/fixtures/public/upload/big.txt") to be no
end

test "upload errors cover missing directories bad boundaries and empty bodies"
    import AppMiniserve
    set boundary to "empty-boundary"
    set empty_body to "--" + boundary + "--\r\n"
    set empty_raw to "POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Type: multipart/form-data; boundary=" + boundary + "\r\nContent-Length: " + to_text(AppMiniserve.byte_length(empty_body)) + "\r\n\r\n" + empty_body
    set empty_parsed to AppMiniserve.parse_request(empty_raw)
    expect AppMiniserve.handle_request(AppMiniserve.new_router({uploads: yes}), empty_parsed.request, "tests/fixtures/public").status to be 400
    set no_boundary to AppMiniserve.parse_request("POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Type: multipart/form-data\r\nContent-Length: 1\r\n\r\nx")
    expect AppMiniserve.handle_request(AppMiniserve.new_router({uploads: yes}), no_boundary.request, "tests/fixtures/public").status to be 400
    set missing_dir to AppMiniserve.parse_request("POST /does-not-exist/ HTTP/1.1\r\nHost: x\r\nContent-Type: multipart/form-data; boundary=" + boundary + "\r\nContent-Length: " + to_text(AppMiniserve.byte_length(empty_body)) + "\r\n\r\n" + empty_body)
    expect AppMiniserve.handle_request(AppMiniserve.new_router({uploads: yes}), missing_dir.request, "tests/fixtures/public").status to be 404
end

test "upload helpers parse filenames and multipart parts"
    import AppMiniserve
    set meta to AppMiniserve.content_disposition_parts("form-data; name=\"file\"; filename=\"report final.txt\"")
    expect meta.name to be "file"
    expect meta.filename to be "report final.txt"
    expect AppMiniserve.multipart_boundary("multipart/form-data; boundary=abc123") to be "abc123"
    expect AppMiniserve.multipart_boundary("multipart/form-data; boundary=\"quoted\"") to be "quoted"
    expect AppMiniserve.multipart_boundary("text/plain") to be nothing
    expect AppMiniserve.safe_upload_name("ok.txt").ok to be yes
    expect AppMiniserve.safe_upload_name("../bad.txt").ok to be no
    expect AppMiniserve.safe_upload_name("sub/bad.txt").ok to be no
    expect AppMiniserve.safe_upload_name("..").ok to be no
end

test "TLS configuration validates PEM files and reports the core blocker"
    import AppMiniserve
    expect AppMiniserve.load_tls_config(nothing, nothing).ok to be no
    expect AppMiniserve.load_tls_config("tests/fixtures/tls/cert.pem", nothing).ok to be no
    expect AppMiniserve.load_tls_config("tests/fixtures/tls/missing.pem", "tests/fixtures/tls/key.pem").ok to be no
    expect AppMiniserve.load_tls_config("tests/fixtures/request.txt", "tests/fixtures/tls/key.pem").ok to be no
    expect AppMiniserve.load_tls_config("tests/fixtures/tls/cert.pem", "tests/fixtures/request.txt").ok to be no
    set valid to AppMiniserve.load_tls_config("tests/fixtures/tls/cert.pem", "tests/fixtures/tls/key.pem")
    expect valid.ok to be yes
    expect valid.enabled to be yes
    set capability to AppMiniserve.tls_capability(0)
    expect capability.available to be no
    expect capability.code to be "MINISERVE-TLS-001"
    expect contains(capability.message, "listener") to be yes
    expect contains(AppMiniserve.tls_status_text("tests/fixtures/tls/cert.pem", "tests/fixtures/tls/key.pem"), "valid") to be yes
end

test "CLI help version tls validation and blocked TLS serving"
    import AppMiniserve
    expect AppMiniserve.run_command(["--help"]).ok to be yes
    expect contains(AppMiniserve.run_command(["--help"]).output, "--upload") to be yes
    expect AppMiniserve.run_command(["--version"]).output to be "app-miniserve 0.2.0"
    set check to AppMiniserve.run_command(["--check-tls", "--tls-cert", "tests/fixtures/tls/cert.pem", "--tls-key", "tests/fixtures/tls/key.pem"])
    expect check.ok to be yes
    expect contains(check.output, "TLS configuration is valid") to be yes
    set blocked to AppMiniserve.run_command(["--serve", "--tls", "--tls-cert", "tests/fixtures/tls/cert.pem", "--tls-key", "tests/fixtures/tls/key.pem"])
    expect blocked.ok to be no
    expect contains(blocked.message, "BLOCKED_BY_CORE") to be yes
    expect contains(blocked.message, "MINISERVE-TLS-001") to be yes
    expect AppMiniserve.run_command(["--bogus"]).ok to be no
    set parsed to AppMiniserve.parse_server_options(["--serve", "--no-listing", "--listing", "--upload", "--max-upload-bytes", "99"], 1)
    expect parsed.ok to be yes
    expect parsed.options.listing to be yes
    expect parsed.options.uploads to be yes
    expect parsed.options.max_upload_bytes to be 99
end

test "CLI request replay serves a static file from a document root"
    import AppMiniserve
    set result to AppMiniserve.run_command(["--request", "tests/fixtures/request.txt", "--root", "tests/fixtures/public"])
    expect result.ok to be yes
    expect starts_with(result.output, "HTTP/1.1 200 OK\r\n") to be yes
    expect contains(result.output, "about miniserve") to be yes
    expect contains(result.output, "Server: app-miniserve/0.2.0") to be yes
end

test "pipelined connections keep alive and serve multiple static requests"
    import AppMiniserve
    set raw to "GET /about.txt HTTP/1.1\r\nHost: x\r\n\r\nGET /docs/ HTTP/1.1\r\nHost: x\r\n\r\n"
    set served to AppMiniserve.serve_connection(raw, AppMiniserve.new_router(0), "tests/fixtures/public", {max_requests: 10})
    expect served.count to be 2
    expect text.count(served.output, "HTTP/1.1 200 OK") to be 2
    expect contains(served.output, "about miniserve") to be yes
    expect contains(served.output, "Docs index") to be yes
end

test "line stream and serve text helpers process static request streams"
    import AppMiniserve
    set router to AppMiniserve.new_router(0)
    set lines to AppMiniserve.serve_line_stream(["GET /about.txt HTTP/1.1", "Host: x", "", "GET /docs/ HTTP/1.1", "Host: x", ""], router, "tests/fixtures/public")
    expect lines.count to be 2
    expect text.count(lines.output, "HTTP/1.1 200 OK") to be 2
    set text_served to AppMiniserve.serve_text("GET /about.txt HTTP/1.1\r\nHost: x\r\n\r\n", router, "tests/fixtures/public")
    expect text_served.count to be 1
    expect contains(text_served.output, "about miniserve") to be yes
end

test "static server rejects unsupported methods and reports allowed methods"
    import AppMiniserve
    set parsed to AppMiniserve.parse_request("DELETE /about.txt HTTP/1.1\r\nHost: x\r\n\r\n")
    set response to AppMiniserve.handle_request(AppMiniserve.new_router(0), parsed.request, "tests/fixtures/public")
    expect response.status to be 405
    expect AppMiniserve.header_get(response.headers, "Allow") to be "GET, HEAD"
    set upload_router to AppMiniserve.new_router({uploads: yes})
    set upload_response to AppMiniserve.handle_request(upload_router, parsed.request, "tests/fixtures/public")
    expect upload_response.status to be 405
    expect AppMiniserve.header_get(upload_response.headers, "Allow") to be "GET, HEAD, POST, PUT"
end

test "security headers are present on errors and listings"
    import AppMiniserve
    set parsed to AppMiniserve.parse_request("GET /missing.txt HTTP/1.1\r\nHost: x\r\n\r\n")
    set missing to AppMiniserve.handle_request(AppMiniserve.new_router(0), parsed.request, "tests/fixtures/public")
    expect missing.status to be 404
    expect AppMiniserve.header_get(missing.headers, "X-Content-Type-Options") to be "nosniff"
    set listing to AppMiniserve.parse_request("GET /listing/ HTTP/1.1\r\nHost: x\r\n\r\n")
    set listing_response to AppMiniserve.handle_request(AppMiniserve.new_router(0), listing.request, "tests/fixtures/public")
    expect AppMiniserve.header_get(listing_response.headers, "Content-Security-Policy") to be "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'"
end

test "separator-only and prefixed malformed requests return clean 400"
    import AppMiniserve
    set router to AppMiniserve.new_router(0)
    set root to "tests/fixtures/public"
    set crlf to AppMiniserve.process_request("\r\n\r\n", router, root)
    expect crlf.ok to be no
    expect crlf.response.status to be 400
    set lf to AppMiniserve.process_request("\n\n", router, root)
    expect lf.ok to be no
    expect lf.response.status to be 400
    set prefixed to AppMiniserve.process_request("\r\n\r\nGET /about.txt HTTP/1.1\r\nHost: x\r\n\r\n", router, root)
    expect prefixed.ok to be no
    expect prefixed.response.status to be 400
    set served to AppMiniserve.serve_connection("\r\n\r\nGET /about.txt HTTP/1.1\r\nHost: x\r\n\r\n", router, root, {max_requests: 5})
    expect contains(served.output, "HTTP/1.1 400") to be yes
end

test "content disposition handles quoted separators equals spaces and extended filenames"
    import AppMiniserve
    set semicolon to AppMiniserve.content_disposition_parts("form-data; name=\"file\"; filename=\"a;b.txt\"")
    expect semicolon.name to be "file"
    expect semicolon.filename to be "a;b.txt"
    set equals to AppMiniserve.content_disposition_parts("form-data; filename=\"a=b.txt\"")
    expect equals.filename to be "a=b.txt"
    set spaced to AppMiniserve.content_disposition_parts("form-data; filename=\"report final.txt\"")
    expect spaced.filename to be "report final.txt"
    set extended to AppMiniserve.content_disposition_parts("form-data; filename*=UTF-8''caf%C3%A9.txt")
    expect extended.filename to be "café.txt"
    set escaped to AppMiniserve.content_disposition_parts("form-data; filename=\"a\\\"b.txt\"")
    expect escaped.filename to be "a\"b.txt"
    set fallback to AppMiniserve.content_disposition_parts("form-data; filename=\"plain.txt\"; filename*=UTF-8''better.txt")
    expect fallback.filename to be "better.txt"
end

test "multipart uploads keep legal filenames and reject extended traversal"
    import AppMiniserve
    set boundary to "disposition-boundary"
    set body to "--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"a;b.txt\"\r\n\r\nsemi\r\n--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"a=b.txt\"\r\n\r\nequals\r\n--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"report final.txt\"\r\n\r\nspaced\r\n--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename*=UTF-8''caf%C3%A9.txt\r\n\r\naccent\r\n--" + boundary + "--\r\n"
    set raw to "POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Type: multipart/form-data; boundary=" + boundary + "\r\nContent-Length: " + to_text(AppMiniserve.byte_length(body)) + "\r\n\r\n" + body
    set parsed to AppMiniserve.parse_request(raw)
    set response to AppMiniserve.handle_request(AppMiniserve.new_router({uploads: yes}), parsed.request, "tests/fixtures/public")
    expect response.status to be 201
    expect files.read("tests/fixtures/public/upload/a;b.txt") to be "semi"
    expect files.read("tests/fixtures/public/upload/a=b.txt") to be "equals"
    expect files.read("tests/fixtures/public/upload/report final.txt") to be "spaced"
    expect files.read("tests/fixtures/public/upload/café.txt") to be "accent"
    files.delete("tests/fixtures/public/upload/a;b.txt")
    files.delete("tests/fixtures/public/upload/a=b.txt")
    files.delete("tests/fixtures/public/upload/report final.txt")
    files.delete("tests/fixtures/public/upload/café.txt")
    set traversal_body to "--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename*=UTF-8''..%2Fescape-star.txt\r\n\r\nbad\r\n--" + boundary + "--\r\n"
    set traversal_raw to "POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Type: multipart/form-data; boundary=" + boundary + "\r\nContent-Length: " + to_text(AppMiniserve.byte_length(traversal_body)) + "\r\n\r\n" + traversal_body
    set traversal_parsed to AppMiniserve.parse_request(traversal_raw)
    set traversal_response to AppMiniserve.handle_request(AppMiniserve.new_router({uploads: yes}), traversal_parsed.request, "tests/fixtures/public")
    expect traversal_response.status to be 400
    expect files.exists("tests/fixtures/public/upload/escape-star.txt") to be no
    expect files.exists("tests/fixtures/public/escape-star.txt") to be no
end

test "default adapters enforce the body limit and agree with keep-alive"
    import AppMiniserve
    set router to AppMiniserve.new_router(0)
    set root to "tests/fixtures/public"
    set over_default to "POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Length: 1048577\r\n\r\n"
    set default_result to AppMiniserve.process_request(over_default, router, root)
    expect default_result.ok to be no
    expect default_result.response.status to be 413
    set streamed to AppMiniserve.line_stream_feed("", over_default, router, root)
    expect starts_with(streamed.output, "HTTP/1.1 413") to be yes
    set kept to AppMiniserve.serve_connection(over_default, router, root, {})
    expect starts_with(kept.output, "HTTP/1.1 413") to be yes
    set small to "POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Length: 10\r\n\r\n1234567890"
    expect AppMiniserve.process_request_limited(small, router, root, 4).response.status to be 413
    set kept_small to AppMiniserve.serve_connection(small, router, root, {max_body_bytes: 4})
    expect starts_with(kept_small.output, "HTTP/1.1 413") to be yes
end

test "connection timeouts answer buffered requests with 408 and close idle peers"
    import AppMiniserve
    set idle_conn to AppMiniserve.new_connection({clock: 0, idle_timeout: 5, request_timeout: 3})
    set idle_result to AppMiniserve.connection_advance(idle_conn, 5)
    expect idle_result.timed_out to be yes
    expect idle_result.closed to be yes
    expect idle_result.reason to be "idle timeout"
    expect idle_result.output to be ""
    set active_conn to AppMiniserve.new_connection({clock: 0, idle_timeout: 30, request_timeout: 2})
    set fed to AppMiniserve.connection_feed(active_conn, "GET /about.txt HTTP/1.1\r\nHost: x\r\n", AppMiniserve.new_router(0), "tests/fixtures/public")
    set timeout_result to AppMiniserve.connection_advance(fed.connection, 2)
    expect timeout_result.timed_out to be yes
    expect timeout_result.closed to be yes
    expect timeout_result.reason to be "request timeout"
    expect contains(timeout_result.output, "HTTP/1.1 408") to be yes
    set fresh_conn to AppMiniserve.new_connection({clock: 0, idle_timeout: 5})
    set backwards to AppMiniserve.connection_advance(fresh_conn, -10)
    expect backwards.connection.clock to be 0
    expect backwards.closed to be no
    set non_number to AppMiniserve.connection_advance(fresh_conn, "later")
    expect non_number.connection.clock to be 0
end

test "connection feed enforces header body and request limits"
    import AppMiniserve
    set router to AppMiniserve.new_router({uploads: yes})
    set root to "tests/fixtures/public"
    set header_conn to AppMiniserve.new_connection({max_header_bytes: 20})
    set header_feed to AppMiniserve.connection_feed(header_conn, "GET /about.txt HTTP/1.1\r\nHost: a-very-long-host-name.example\r\n\r\n", router, root)
    expect starts_with(header_feed.output, "HTTP/1.1 431") to be yes
    expect header_feed.connection.closed to be yes
    set length_conn to AppMiniserve.new_connection({max_body_bytes: 4})
    set length_feed to AppMiniserve.connection_feed(length_conn, "POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Length: 10\r\n\r\n1234567890", router, root)
    expect starts_with(length_feed.output, "HTTP/1.1 413") to be yes
    set chunk_conn to AppMiniserve.new_connection({max_body_bytes: 4})
    set chunk_feed to AppMiniserve.connection_feed(chunk_conn, "POST /upload/ HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\nA\r\n1234567890\r\n0\r\n\r\n", router, root)
    expect starts_with(chunk_feed.output, "HTTP/1.1 413") to be yes
    set one to AppMiniserve.serve_connection("GET /about.txt HTTP/1.1\r\nHost: x\r\n\r\nGET /docs/ HTTP/1.1\r\nHost: x\r\n\r\n", AppMiniserve.new_router(0), root, {max_requests: 1})
    expect one.count to be 1
    expect one.closed to be yes
    expect contains(one.output, "Connection: close") to be yes
end

test "HTTP 1.0 keep-alive requires an explicit token"
    import AppMiniserve
    set close_default to AppMiniserve.request_keep_alive({version: "HTTP/1.0", headers: []})
    expect close_default to be no
    set keep to AppMiniserve.request_keep_alive({version: "HTTP/1.0", headers: [{name: "Connection", value: "keep-alive"}]})
    expect keep to be yes
    set close_explicit to AppMiniserve.request_keep_alive({version: "HTTP/1.1", headers: [{name: "Connection", value: "close"}]})
    expect close_explicit to be no
    set served to AppMiniserve.serve_connection("GET /about.txt HTTP/1.0\r\nHost: x\r\n\r\n", AppMiniserve.new_router(0), "tests/fixtures/public", {max_requests: 5})
    expect served.count to be 1
    expect served.closed to be yes
    expect contains(served.output, "Connection: close") to be yes
end

test "chunked framing rejects invalid sizes terminators trailers and mixed endings"
    import AppMiniserve
    set invalid to AppMiniserve.parse_request("POST / HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\nZ\r\nx\r\n0\r\n\r\n")
    expect invalid.ok to be no
    expect invalid.message to be "invalid chunk size"
    set terminator to AppMiniserve.parse_request("POST / HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\n1\r\nxX0\r\n\r\n")
    expect terminator.ok to be no
    expect terminator.message to be "invalid chunk terminator"
    set oversized to AppMiniserve.decode_chunked_limited("5\r\nhello\r\n0\r\n\r\n", 4, 1024, 4)
    expect oversized.oversized to be yes
    set trailer to AppMiniserve.parse_request("POST / HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\n0\r\nContent-Length: 1\r\n\r\n")
    expect trailer.ok to be no
    expect trailer.message to be "forbidden trailer header"
    set lf to AppMiniserve.parse_request("POST / HTTP/1.1\nHost: x\nTransfer-Encoding: chunked\n\n5\nhello\n0\n\n")
    expect lf.ok to be yes
    expect lf.request.body to be "hello"
    set mixed to AppMiniserve.decode_chunked_limited("5\r\nhello\n0\r\n\r\n", 1024, 1024, 2)
    expect mixed.ok to be no
    expect mixed.message to be "mixed line endings"
end

test "HEAD partial responses omit the body and empty files reject ranges"
    import AppMiniserve
    set router to AppMiniserve.new_router(0)
    set root to "tests/fixtures/public"
    set head to AppMiniserve.parse_request("HEAD /assets/app.css HTTP/1.1\r\nHost: x\r\nRange: bytes=0-9\r\n\r\n")
    set head_response to AppMiniserve.handle_request(router, head.request, root)
    expect head_response.status to be 206
    expect AppMiniserve.byte_length(head_response.body) to be 10
    set wire to AppMiniserve.serialize_response(head_response, "HEAD")
    expect contains(wire, "HTTP/1.1 206") to be yes
    expect contains(wire, "body { col") to be no
    set target to "tests/fixtures/public/upload/empty-range.txt"
    files.write(target, "")
    set empty_single to AppMiniserve.parse_request("GET /upload/empty-range.txt HTTP/1.1\r\nHost: x\r\nRange: bytes=0-0\r\n\r\n")
    set empty_response to AppMiniserve.handle_request(router, empty_single.request, root)
    expect empty_response.status to be 416
    expect AppMiniserve.header_get(empty_response.headers, "Content-Range") to be "bytes */0"
    set empty_suffix to AppMiniserve.parse_request("GET /upload/empty-range.txt HTTP/1.1\r\nHost: x\r\nRange: bytes=-1\r\n\r\n")
    expect AppMiniserve.handle_request(router, empty_suffix.request, root).status to be 416
    files.delete(target)
end

test "If-Range weak validators and dates fall back to full responses"
    import AppMiniserve
    set root to "tests/fixtures/public"
    set router to AppMiniserve.new_router(0)
    set body to files.read("tests/fixtures/public/assets/app.css")
    set etag to "\"" + hash.sha256(body) + "\""
    set weak to AppMiniserve.parse_request("GET /assets/app.css HTTP/1.1\r\nHost: x\r\nRange: bytes=0-3\r\nIf-Range: W/" + etag + "\r\n\r\n")
    expect AppMiniserve.handle_request(router, weak.request, root).status to be 200
    set dated to AppMiniserve.parse_request("GET /assets/app.css HTTP/1.1\r\nHost: x\r\nRange: bytes=0-3\r\nIf-Range: Wed, 21 Oct 2015 07:28:00 GMT\r\n\r\n")
    expect AppMiniserve.handle_request(router, dated.request, root).status to be 200
end

test "custom index names empty multipart files and listing caps are honored"
    import AppMiniserve
    set root to "tests/fixtures/public"
    set custom_index to "tests/fixtures/public/docs/custom-index.txt"
    files.write(custom_index, "custom index body")
    set custom_request to AppMiniserve.parse_request("GET /docs/ HTTP/1.1\r\nHost: x\r\n\r\n")
    set custom_response to AppMiniserve.handle_request(AppMiniserve.new_router({index: "custom-index.txt"}), custom_request.request, root)
    expect custom_response.status to be 200
    expect contains(custom_response.body, "custom index body") to be yes
    files.delete(custom_index)
    set boundary to "empty-file-boundary"
    set upload_body to "--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"empty-upload.txt\"\r\n\r\n\r\n--" + boundary + "--\r\n"
    set upload_raw to "POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Type: multipart/form-data; boundary=" + boundary + "\r\nContent-Length: " + to_text(AppMiniserve.byte_length(upload_body)) + "\r\n\r\n" + upload_body
    set upload_parsed to AppMiniserve.parse_request(upload_raw)
    set upload_response to AppMiniserve.handle_request(AppMiniserve.new_router({uploads: yes}), upload_parsed.request, root)
    expect upload_response.status to be 201
    expect files.exists("tests/fixtures/public/upload/empty-upload.txt") to be yes
    expect files.read("tests/fixtures/public/upload/empty-upload.txt") to be ""
    files.delete("tests/fixtures/public/upload/empty-upload.txt")
    set cap_request to AppMiniserve.parse_request("GET /listing/ HTTP/1.1\r\nHost: x\r\n\r\n")
    set cap_options to AppMiniserve.new_router({hidden: yes}).options
    set capped to AppMiniserve.directory_listing_limited(cap_request.request, "tests/fixtures/public/listing", "/", cap_options, 2)
    expect capped.status to be 200
    expect text.count(capped.body, "<tr><td><a href=") to be 2
    expect contains(capped.body, "alpha.txt") to be no
end

test "routed handler responses receive security headers when serialized"
    import AppMiniserve
    set router to AppMiniserve.demo_router(0)
    set parsed to AppMiniserve.parse_request("GET /health HTTP/1.1\r\nHost: x\r\n\r\n")
    set response to AppMiniserve.handle_request(router, parsed.request, nothing)
    expect response.status to be 200
    set wire to AppMiniserve.serialize_response(response, "GET")
    expect contains(wire, "X-Content-Type-Options: nosniff") to be yes
    expect contains(wire, "X-Frame-Options: DENY") to be yes
    expect contains(wire, "Referrer-Policy: no-referrer") to be yes
end

test "multibyte ranges fall back to a full response instead of an empty partial"
    import AppMiniserve
    set root to "tests/fixtures/public"
    set target to root + "/upload/cafe-range.txt"
    files.write(target, "café")
    set router to AppMiniserve.new_router(0)
    set broken to AppMiniserve.parse_request("GET /upload/cafe-range.txt HTTP/1.1\r\nHost: x\r\nRange: bytes=0-3\r\n\r\n")
    set broken_response to AppMiniserve.handle_request(router, broken.request, root)
    expect broken_response.status to be 200
    expect broken_response.body to be "café"
    expect AppMiniserve.header_get(broken_response.headers, "Content-Range") to be nothing
    set broken_wire to AppMiniserve.serialize_response(broken_response, "GET")
    expect contains(broken_wire, "Content-Length: 5") to be yes
    set whole_char to AppMiniserve.parse_request("GET /upload/cafe-range.txt HTTP/1.1\r\nHost: x\r\nRange: bytes=3-4\r\n\r\n")
    set whole_response to AppMiniserve.handle_request(router, whole_char.request, root)
    expect whole_response.status to be 206
    expect whole_response.body to be "é"
    expect AppMiniserve.header_get(whole_response.headers, "Content-Range") to be "bytes 3-4/5"
    set whole_wire to AppMiniserve.serialize_response(whole_response, "GET")
    expect contains(whole_wire, "Content-Length: 2") to be yes
    set mixed to AppMiniserve.parse_request("GET /upload/cafe-range.txt HTTP/1.1\r\nHost: x\r\nRange: bytes=0-3,3-4\r\n\r\n")
    set mixed_response to AppMiniserve.handle_request(router, mixed.request, root)
    expect mixed_response.status to be 200
    expect mixed_response.body to be "café"
    files.delete(target)
end

test "multipart upload limits apply to decoded content not encoding overhead"
    import AppMiniserve
    set root to "tests/fixtures/public"
    set boundary to "decoded-limit-boundary"
    set target to root + "/upload/decoded-limit.txt"
    if files.exists(target) is yes then
        files.delete(target)
    end
    set exact_body to "--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"decoded-limit.txt\"\r\n\r\n0123456789\r\n--" + boundary + "--\r\n"
    set exact_raw to "POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Type: multipart/form-data; boundary=" + boundary + "\r\nContent-Length: " + to_text(AppMiniserve.byte_length(exact_body)) + "\r\n\r\n" + exact_body
    expect AppMiniserve.byte_length(exact_body) > 10 to be yes
    set router to AppMiniserve.new_router({uploads: yes, max_upload_bytes: 10})
    set exact_parsed to AppMiniserve.parse_request(exact_raw)
    set exact_response to AppMiniserve.handle_request(router, exact_parsed.request, root)
    expect exact_response.status to be 201
    expect files.read(target) to be "0123456789"
    files.delete(target)
    set served_exact to AppMiniserve.serve_connection(exact_raw, router, root, {max_requests: 1})
    expect starts_with(served_exact.output, "HTTP/1.1 201") to be yes
    expect files.read(target) to be "0123456789"
    files.delete(target)
    set request_file to "tests/fixtures/cli-limit-request.txt"
    files.write(request_file, exact_raw)
    set cli_exact to AppMiniserve.run_command(["--request", request_file, "--root", root, "--upload", "--max-upload-bytes", "10"])
    expect cli_exact.ok to be yes
    expect contains(cli_exact.output, "HTTP/1.1 201") to be yes
    expect files.read(target) to be "0123456789"
    files.delete(target)
    files.delete(request_file)
    set over_body to "--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"decoded-limit.txt\"\r\n\r\n01234567890\r\n--" + boundary + "--\r\n"
    set over_raw to "POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Type: multipart/form-data; boundary=" + boundary + "\r\nContent-Length: " + to_text(AppMiniserve.byte_length(over_body)) + "\r\n\r\n" + over_body
    set over_parsed to AppMiniserve.parse_request(over_raw)
    set over_response to AppMiniserve.handle_request(router, over_parsed.request, root)
    expect over_response.status to be 413
    expect files.exists(target) to be no
    set served_over to AppMiniserve.serve_connection(over_raw, router, root, {max_requests: 1})
    expect starts_with(served_over.output, "HTTP/1.1 413") to be yes
    expect files.exists(target) to be no
end

test "multipart uploads preflight every target before writing any file"
    import AppMiniserve
    set root to "tests/fixtures/public"
    set first to root + "/upload/atomic-first.txt"
    set existing to root + "/upload/atomic-existing.txt"
    if files.exists(first) is yes then
        files.delete(first)
    end
    files.write(existing, "old")
    set boundary to "atomic-boundary"
    set body to "--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"atomic-first.txt\"\r\n\r\nnew\r\n--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"atomic-existing.txt\"\r\n\r\nnewer\r\n--" + boundary + "--\r\n"
    set raw to "POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Type: multipart/form-data; boundary=" + boundary + "\r\nContent-Length: " + to_text(AppMiniserve.byte_length(body)) + "\r\n\r\n" + body
    set parsed to AppMiniserve.parse_request(raw)
    set response to AppMiniserve.handle_request(AppMiniserve.new_router({uploads: yes}), parsed.request, root)
    expect response.status to be 409
    expect files.exists(first) to be no
    expect files.read(existing) to be "old"
    set replaced to AppMiniserve.handle_request(AppMiniserve.new_router({uploads: yes, overwrite: yes}), parsed.request, root)
    expect replaced.status to be 201
    expect files.read(first) to be "new"
    expect files.read(existing) to be "newer"
    files.delete(first)
    files.delete(existing)
end

test "multipart bodies without a closing delimiter are rejected"
    import AppMiniserve
    set root to "tests/fixtures/public"
    set boundary to "terminated-boundary"
    set target to root + "/upload/truncated.txt"
    set truncated to "--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"truncated.txt\"\r\n\r\nhi\r\n"
    set parsed to AppMiniserve.parse_multipart_limited(truncated, boundary, 1024)
    expect parsed.ok to be no
    expect parsed.message to be "multipart body is not terminated"
    set raw to "POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Type: multipart/form-data; boundary=" + boundary + "\r\nContent-Length: " + to_text(AppMiniserve.byte_length(truncated)) + "\r\n\r\n" + truncated
    set request to AppMiniserve.parse_request(raw)
    set response to AppMiniserve.handle_request(AppMiniserve.new_router({uploads: yes}), request.request, root)
    expect response.status to be 400
    expect files.exists(target) to be no
    set epilogue_body to "--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"epilogue.txt\"\r\n\r\nok\r\n--" + boundary + "--\r\nepilogue after close\r\n"
    set epilogue_parsed to AppMiniserve.parse_multipart_limited(epilogue_body, boundary, 1024)
    expect epilogue_parsed.ok to be yes
    expect length(epilogue_parsed.parts) to be 1
    set epilogue_raw to "POST /upload/ HTTP/1.1\r\nHost: x\r\nContent-Type: multipart/form-data; boundary=" + boundary + "\r\nContent-Length: " + to_text(AppMiniserve.byte_length(epilogue_body)) + "\r\n\r\n" + epilogue_body
    set epilogue_request to AppMiniserve.parse_request(epilogue_raw)
    set epilogue_response to AppMiniserve.handle_request(AppMiniserve.new_router({uploads: yes}), epilogue_request.request, root)
    expect epilogue_response.status to be 201
    expect files.read(root + "/upload/epilogue.txt") to be "ok"
    files.delete(root + "/upload/epilogue.txt")
end
