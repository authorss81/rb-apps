// app-httpd Slice 3 completeness and defensive-input tests.
//
// These exercise the last public helper without direct coverage (route
// segment matching) and the text/header helpers with malformed arguments.
// Every expectation is deterministic and creates no files.

test "slice3 completeness route matching handles empty greedy and backtracking cases"
    import AppHttpd
    set c1_root to AppHttpd.match_pattern("/", "/")
    expect c1_root.matched to be yes
    expect length(c1_root.params) to be 0
    set c1_leftover to AppHttpd.match_pattern("/", "/extra")
    expect c1_leftover.matched to be no
    expect length(c1_leftover.params) to be 0
    expect AppHttpd.match_pattern("/a/b", "/a/b").matched to be yes
    expect AppHttpd.match_pattern("/a/b", "/a/c").matched to be no
    set c1_param to AppHttpd.match_pattern("/users/:id", "/users/42")
    expect c1_param.matched to be yes
    expect c1_param.params[0].name to be "id"
    expect c1_param.params[0].value to be "42"
    expect AppHttpd.match_pattern("/users/:id", "/users").matched to be no
    set c1_empty_wild to AppHttpd.match_pattern("/a/*rest", "/a")
    expect c1_empty_wild.matched to be yes
    expect c1_empty_wild.params[0].name to be "rest"
    expect c1_empty_wild.params[0].value to be ""
    set c1_multi to AppHttpd.match_pattern("/*rest", "/a/b/c")
    expect c1_multi.matched to be yes
    expect c1_multi.params[0].value to be "a/b/c"
    set c1_back to AppHttpd.match_pattern("/a/*mid/b", "/a/x/y/b")
    expect c1_back.matched to be yes
    expect c1_back.params[0].value to be "x/y"
    set c1_tail to AppHttpd.match_pattern("/*rest/:tail", "/a/b")
    expect c1_tail.matched to be yes
    expect c1_tail.params[0].value to be "a"
    expect c1_tail.params[1].name to be "tail"
    expect c1_tail.params[1].value to be "b"
    expect AppHttpd.match_pattern("/*rest/b", "/a/c").matched to be no
end

test "slice3 completeness text byte helpers reject non-text and clamp ranges"
    import AppHttpd
    expect AppHttpd.slice_safe(nothing, 0, 2) to be ""
    expect AppHttpd.slice_safe("abc", 0, -5) to be ""
    expect AppHttpd.slice_safe("abc", 99, 5) to be ""
    expect AppHttpd.char_at(nothing, 0) to be ""
    expect AppHttpd.char_at("abc", -1) to be ""
    expect AppHttpd.char_at("abc", 3) to be ""
    expect AppHttpd.byte_length(nothing) to be 0
    expect AppHttpd.byte_length("é") to be 2
    expect AppHttpd.take_bytes(nothing, 1) to be ""
    expect AppHttpd.take_bytes("abc", -1) to be ""
    expect AppHttpd.take_bytes("abc", 99) to be "abc"
    expect AppHttpd.take_bytes_checked(42, 1).ok to be no
    expect AppHttpd.take_bytes_checked(42, 1).message to be "invalid body encoding"
    expect AppHttpd.take_bytes_checked("abc", -1).text to be ""
    expect AppHttpd.take_bytes_checked("é", 1).ok to be no
    expect AppHttpd.strip_cr(42) to be ""
    expect AppHttpd.strip_cr("line\r") to be "line"
    expect AppHttpd.is_blank_text(nothing) to be yes
    expect AppHttpd.is_blank_text("  \t ") to be yes
    expect AppHttpd.is_blank_text(" x ") to be no
    expect AppHttpd.hex_value(nothing) to be nothing
    expect AppHttpd.hex_value(42) to be nothing
    expect AppHttpd.hex_value("") to be nothing
    expect AppHttpd.hex_value("A") to be 10
    expect AppHttpd.hex_to_number(nothing) to be nothing
    expect AppHttpd.hex_to_number("  1f  ") to be 31
    expect AppHttpd.hex_to_number("1g") to be nothing
    expect length(AppHttpd.split_whitespace(nothing)) to be 0
    expect length(AppHttpd.split_whitespace(42)) to be 0
    expect AppHttpd.split_whitespace("a\tb  c")[2] to be "c"
end

test "slice3 completeness header and target helpers reject non-text"
    import AppHttpd
    expect length(AppHttpd.split_header_lines(nothing)) to be 0
    expect length(AppHttpd.split_header_lines(42)) to be 0
    expect AppHttpd.find_header_end(nothing).found to be no
    expect AppHttpd.find_header_end(nothing).width to be 0
    expect AppHttpd.absolute_target_tail(nothing) to be "/"
    expect AppHttpd.parse_header_line(nothing).ok to be no
    expect AppHttpd.parse_header_line(nothing).message to be "malformed header"
    expect AppHttpd.parse_request_line(nothing).ok to be no
    expect AppHttpd.parse_request_line(nothing).message to be "malformed request line"
    expect AppHttpd.header_declared_length(nothing) to be nothing
    expect AppHttpd.header_declared_length(42) to be nothing
    expect AppHttpd.parse_target(nothing).path to be "/"
    expect length(AppHttpd.parse_query(nothing)) to be 0
    expect AppHttpd.normalize_path(nothing) to be "/"
    expect length(AppHttpd.pattern_segments(nothing)) to be 0
    expect AppHttpd.mime_type(nothing) to be "application/octet-stream"
    expect AppHttpd.mime_type(42) to be "application/octet-stream"
    set c3_chunk to AppHttpd.decode_chunked(nothing, 10)
    expect c3_chunk.ok to be no
    expect c3_chunk.message to be "chunked body is not text"
    expect AppHttpd.is_header_token(nothing) to be no
    expect AppHttpd.is_method_token(nothing) to be no
    expect AppHttpd.has_control_char(nothing) to be no
    expect AppHttpd.has_bare_lf(nothing) to be no
    expect AppHttpd.normalize_etag(nothing) to be ""
    expect AppHttpd.parse_int(nothing) to be nothing
    expect AppHttpd.reason_phrase(200) to be "OK"
    expect AppHttpd.reason_phrase(999) to be "Unknown"
    expect AppHttpd.match_pattern(nothing, nothing).matched to be yes
end

test "slice3 completeness route lookup tolerates missing router state"
    import AppHttpd
    set c4_missing to AppHttpd.route_match(nothing, "GET", "/")
    expect c4_missing.ok to be no
    expect length(c4_missing.allowed) to be 0
    set c4_bad_routes to AppHttpd.route_match({routes: "not-a-list"}, "GET", "/")
    expect c4_bad_routes.ok to be no
    set c4_handler to to(c4_req, c4_params)
        give back AppHttpd.text_response(200, "lower")
    end
    set c4_lower to AppHttpd.add_route(AppHttpd.new_router(0), "get", "/lower", c4_handler)
    expect AppHttpd.route_match(c4_lower, "GET", "/lower").ok to be yes
    expect AppHttpd.route_match(c4_lower, "HEAD", "/lower").ok to be yes
    expect AppHttpd.route_match(c4_lower, "POST", "/lower").allowed[0] to be "GET"
end
