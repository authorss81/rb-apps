// app-goaccess tests: parser fixtures, deterministic metric aggregation, TUI
// state transitions, and HTML dashboard generation.
test "goaccess: slice_safe bounds every range"
    import goaccess_core
    expect goaccess_core.slice_safe("abcdef", 1, 3) to be "bcd"
    expect goaccess_core.slice_safe("abcdef", -2, 2) to be "ab"
    expect goaccess_core.slice_safe("abcdef", 4, 99) to be "ef"
    expect goaccess_core.slice_safe("abcdef", 9, 1) to be ""
    expect goaccess_core.slice_safe("abcdef", 2, -1) to be ""
end
test "goaccess: char_at and is_blank handle edges"
    import goaccess_core
    expect goaccess_core.char_at("abc", 1) to be "b"
    expect goaccess_core.char_at("abc", 9) to be ""
    expect goaccess_core.char_at("abc", -1) to be ""
    expect goaccess_core.is_blank("   ") to be yes
    expect goaccess_core.is_blank("") to be yes
    expect goaccess_core.is_blank("x") to be no
    expect goaccess_core.is_not_blank("x") to be yes
end
test "goaccess: number helpers parse validate and clamp"
    import goaccess_core
    expect goaccess_core.is_digits("123") to be yes
    expect goaccess_core.is_digits("12a") to be no
    expect goaccess_core.is_digits("") to be no
    expect goaccess_core.number_or("42", 0) to be 42
    expect goaccess_core.number_or("nope", 7) to be 7
    expect goaccess_core.clamp(5, 1, 3) to be 3
    expect goaccess_core.clamp(-5, 1, 3) to be 1
    expect goaccess_core.smaller(2, 4) to be 2
    expect goaccess_core.larger(2, 4) to be 4
    expect goaccess_core.pad2(3) to be "03"
    expect goaccess_core.pad2(12) to be "12"
end
test "goaccess: hex and percent decoding round trip"
    import goaccess_core
    expect goaccess_core.hex_value("F") to be 15
    expect goaccess_core.hex_value("g") is nothing to be yes
    expect goaccess_core.hex_to_number("1f") to be 31
    expect goaccess_core.hex_to_number("zz") is nothing to be yes
    expect goaccess_core.hex_to_number("f") is nothing to be yes
    expect goaccess_core.hex_to_number(" 1") is nothing to be yes
    expect goaccess_core.hex_to_number("1 ") is nothing to be yes
    expect goaccess_core.hex_to_number("1ff") is nothing to be yes
    expect goaccess_core.percent_decode("a%20b+c", yes) to be "a b c"
    expect goaccess_core.percent_decode("a%20b+c", no) to be "a b+c"
    expect goaccess_core.percent_decode("%2Fpath", no) to be "/path"
    expect goaccess_core.percent_decode("plain", no) to be "plain"
    expect goaccess_core.percent_decode("/a% 1b", no) to be "/a% 1b"
    expect goaccess_core.percent_decode("/a%1 b", no) to be "/a%1 b"
    expect goaccess_core.percent_decode("/a%g1b", no) to be "/a%g1b"
    expect goaccess_core.percent_decode("/a%", no) to be "/a%"
    expect goaccess_core.parse_request("GET /a% 1b HTTP/1.1").path to be "/a% 1b"
    expect goaccess_core.parse_request("GET /a%1 b HTTP/1.1").path to be "/a%1 b"
    expect goaccess_core.normalize_path(goaccess_core.percent_decode("/a% 1b", no)) to be "/a% 1b"
end
test "goaccess: normalize_path removes dot segments and extra slashes"
    import goaccess_core
    expect goaccess_core.normalize_path("") to be "/"
    expect goaccess_core.normalize_path("a/b") to be "/a/b"
    expect goaccess_core.normalize_path("//a//b") to be "/a/b"
    expect goaccess_core.normalize_path("/a/../b/./c") to be "/b/c"
    expect goaccess_core.normalize_path("/a/b/") to be "/a/b/"
    expect goaccess_core.path_segments("/a/b/") to be ["a", "b"]
    expect goaccess_core.path_segments("/") to be []
end
test "goaccess: month_number maps names and rejects junk"
    import goaccess_core
    expect goaccess_core.month_number("Jan") to be 1
    expect goaccess_core.month_number("OCT") to be 10
    expect goaccess_core.month_number("dec") to be 12
    expect goaccess_core.month_number("nope") to be 0
    expect goaccess_core.month_number("January<script>") to be 0
    expect goaccess_core.month_number("Jan1") to be 0
end
test "goaccess: parse_time reads Apache timestamps"
    import goaccess_core
    set parsed to goaccess_core.parse_time("10/Oct/2000:13:55:36 -0700")
    expect parsed.ok to be yes
    expect parsed.date to be "2000-10-10"
    expect parsed.hour to be "13"
    expect parsed.minute to be 55
    expect parsed.second to be 36
    set broken to goaccess_core.parse_time("not a date")
    expect broken.ok to be no
    set bad_hour to goaccess_core.parse_time("10/Oct/2000:99:55:36 -0700")
    expect bad_hour.ok to be no
    set bad_month to goaccess_core.parse_time("10/Foo/2000:13:55:36 -0700")
    expect bad_month.ok to be no
end
test "goaccess: parse_time validates calendar dates and sane years"
    import goaccess_core
    set feb31 to goaccess_core.parse_time("31/Feb/2000:13:55:36 -0700")
    expect feb31.ok to be no
    set apr31 to goaccess_core.parse_time("31/Apr/2000:13:55:36 -0700")
    expect apr31.ok to be no
    set nonleap to goaccess_core.parse_time("29/Feb/2001:13:55:36 -0700")
    expect nonleap.ok to be no
    set leap to goaccess_core.parse_time("29/Feb/2000:13:55:36 -0700")
    expect leap.ok to be yes
    set century to goaccess_core.parse_time("29/Feb/2100:13:55:36 -0700")
    expect century.ok to be no
    set huge_year to goaccess_core.parse_time("10/Oct/999999999999:13:55:36 -0700")
    expect huge_year.ok to be no
    set wide_year to goaccess_core.parse_time("10/Oct/10000:13:55:36 -0700")
    expect wide_year.ok to be no
    set old_year to goaccess_core.parse_time("10/Oct/1969:13:55:36 -0700")
    expect old_year.ok to be no
    set zero_day to goaccess_core.parse_time("00/Oct/2000:13:55:36 -0700")
    expect zero_day.ok to be no
    set fractional_hour to goaccess_core.parse_time("10/Oct/2000:1.5:55:36 -0700")
    expect fractional_hour.ok to be no
    set trailing_z to goaccess_core.parse_time("10/Oct/2000:13:55:36Z")
    expect trailing_z.ok to be no
    set trailing_zone to goaccess_core.parse_time("10/Oct/2000:13:55:36 -0700junk")
    expect trailing_zone.ok to be no
    set extra_colon to goaccess_core.parse_time("10/Oct/2000:13:55:36:00 -0700")
    expect extra_colon.ok to be no
    set bad_zone to goaccess_core.parse_time("10/Oct/2000:13:55:36 -24:00")
    expect bad_zone.ok to be no
end
test "goaccess: sanitizer rejects bidi and invisible formatting controls"
    import goaccess_core
    expect goaccess_core.is_unsafe_codepoint(1564) to be yes
    expect goaccess_core.is_unsafe_codepoint(6158) to be yes
    expect goaccess_core.is_unsafe_codepoint(8207) to be yes
    expect goaccess_core.is_unsafe_codepoint(8238) to be yes
    set control to bytes.text([226, 128, 142])
    set sanitized to goaccess_core.sanitize_display("a" + control + "b", 40)
    expect text.contains(sanitized, "?") to be yes
    expect text.contains(sanitized, control) to be no
end
test "goaccess: parse_request splits method path and query"
    import goaccess_core
    set basic to goaccess_core.parse_request("GET /a/b?x=1&y=2 HTTP/1.1")
    expect basic.method to be "GET"
    expect basic.path to be "/a/b"
    expect basic.query to be "x=1&y=2"
    expect basic.protocol to be "HTTP/1.1"
    set absolute to goaccess_core.parse_request("GET http://example.com/x/y?q=1 HTTP/1.1")
    expect absolute.path to be "/x/y"
    expect absolute.query to be "q=1"
    set dotted to goaccess_core.parse_request("GET /a/../b/./c HTTP/1.1")
    expect dotted.path to be "/b/c"
    set missing to goaccess_core.parse_request("-")
    expect missing.method to be "-"
    expect missing.path to be "-"
    set short to goaccess_core.parse_request("GET /only")
    expect short.method to be "GET"
    expect short.path to be "/only"
end
test "goaccess: split_log_tokens respects quotes and brackets"
    import goaccess_core
    set tokens to goaccess_core.split_log_tokens("a \"hello world\" [10/Oct/2000:13:55:36 -0700] z")
    expect length(tokens) to be 4
    expect tokens[0] to be "a"
    expect tokens[1] to be "hello world"
    expect tokens[2] to be "10/Oct/2000:13:55:36 -0700"
    expect tokens[3] to be "z"
end
test "goaccess: parse_line reads combined common and vhost logs"
    import goaccess_core
    set combined to goaccess_core.parse_line("127.0.0.1 - frank [10/Oct/2000:13:55:36 -0700] \"GET /index.html HTTP/1.0\" 200 2326 \"http://www.example.com/start.html\" \"Mozilla/4.08 [en] (Win98; I ;Nav)\"", "combined")
    expect combined.ok to be yes
    expect combined.entry.host to be "127.0.0.1"
    expect combined.entry.user to be "frank"
    expect combined.entry.status to be 200
    expect combined.entry.bytes to be 2326
    expect combined.entry.path to be "/index.html"
    expect combined.entry.referrer to be "http://www.example.com/start.html"
    set common to goaccess_core.parse_line("10.0.0.2 - - [10/Oct/2000:14:05:00 -0700] \"GET /style.css HTTP/1.1\" 200 512", "common")
    expect common.ok to be yes
    expect common.entry.referrer to be "-"
    expect common.entry.user_agent to be "-"
    set vhost to goaccess_core.parse_line("www.example.com 10.0.0.2 - - [10/Oct/2000:14:05:00 -0700] \"GET / HTTP/1.1\" 200 12 \"-\" \"curl/7.68.0\"", "vhost")
    expect vhost.ok to be yes
    expect vhost.entry.vhost to be "www.example.com"
    expect vhost.entry.host to be "10.0.0.2"
end
test "goaccess: parse_line rejects malformed records"
    import goaccess_core
    set empty to goaccess_core.parse_line("   ", "combined")
    expect empty.ok to be no
    set short to goaccess_core.parse_line("127.0.0.1 - - [10/Oct/2000:13:55:36 -0700]", "combined")
    expect short.ok to be no
    set status to goaccess_core.parse_line("127.0.0.1 - - [10/Oct/2000:13:55:36 -0700] \"GET / HTTP/1.0\" 999 1 \"-\" \"x\"", "combined")
    expect status.ok to be no
    set time to goaccess_core.parse_line("127.0.0.1 - - [nope] \"GET / HTTP/1.0\" 200 1 \"-\" \"x\"", "combined")
    expect time.ok to be no
    set dash to goaccess_core.parse_line("127.0.0.1 - - [10/Oct/2000:13:55:36 -0700] \"GET / HTTP/1.0\" 304 - \"-\" \"x\"", "combined")
    expect dash.ok to be yes
    expect dash.entry.bytes to be 0
end
test "goaccess: parse_line rejects fractional status and junk bytes"
    import goaccess_core
    set prefix to "127.0.0.1 - - [10/Oct/2000:13:55:36 -0700] \"GET / HTTP/1.0\" "
    set fractional_status to goaccess_core.parse_line(prefix + "200.9 1 \"-\" \"x\"", "combined")
    expect fractional_status.ok to be no
    set junk_bytes to goaccess_core.parse_line(prefix + "200 abc \"-\" \"x\"", "combined")
    expect junk_bytes.ok to be no
    set negative_bytes to goaccess_core.parse_line(prefix + "200 -5 \"-\" \"x\"", "combined")
    expect negative_bytes.ok to be no
    set fractional_bytes to goaccess_core.parse_line(prefix + "200 1.5 \"-\" \"x\"", "combined")
    expect fractional_bytes.ok to be no
    set low_status to goaccess_core.parse_line(prefix + "099 1 \"-\" \"x\"", "combined")
    expect low_status.ok to be no
    set high_status to goaccess_core.parse_line(prefix + "600 1 \"-\" \"x\"", "combined")
    expect high_status.ok to be no
    set zero_bytes to goaccess_core.parse_line(prefix + "200 0 \"-\" \"x\"", "combined")
    expect zero_bytes.ok to be yes
    expect zero_bytes.entry.bytes to be 0
end
test "goaccess: referrer_site strips schemes and paths"
    import goaccess_core
    expect goaccess_core.referrer_site("http://www.example.com/start.html") to be "www.example.com"
    expect goaccess_core.referrer_site("https://news.example.org/a/b?c=1") to be "news.example.org"
    expect goaccess_core.referrer_site("//cdn.example.net/x") to be "cdn.example.net"
    expect goaccess_core.referrer_site("-") to be "-"
    expect goaccess_core.referrer_site("") to be "-"
end
test "goaccess: MIME and static file classification"
    import goaccess_core
    expect goaccess_core.mime_type("/index.html") to be "text/html"
    expect goaccess_core.mime_type("/app.js") to be "application/javascript"
    expect goaccess_core.mime_type("/pic.jpeg") to be "image/jpeg"
    expect goaccess_core.mime_type("/x.woff2") to be "font/woff2"
    expect goaccess_core.mime_type("/x.unknown") to be "application/octet-stream"
    expect goaccess_core.mime_type("/noext") to be "-"
    expect goaccess_core.is_static_path("/a.css") to be yes
    expect goaccess_core.is_static_path("/a.png") to be yes
    expect goaccess_core.is_static_path("/a.html") to be no
    expect goaccess_core.is_static_path("/a") to be no
end
test "goaccess: browser operating system and bot detection"
    import goaccess_core
    set chrome to "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/91.0.4472.124 Safari/537.36"
    set firefox to "Mozilla/5.0 (X11; Linux x86_64; rv:89.0) Gecko/20100101 Firefox/89.0"
    set edge to "Mozilla/5.0 (Windows NT 10.0) AppleWebKit/537.36 Chrome/91.0.4472.124 Safari/537.36 Edg/91.0.864.59"
    expect goaccess_core.detect_browser(chrome) to be "Chrome"
    expect goaccess_core.detect_browser(firefox) to be "Firefox"
    expect goaccess_core.detect_browser(edge) to be "Edge"
    expect goaccess_core.detect_browser("curl/7.68.0") to be "Bot"
    expect goaccess_core.detect_browser("Googlebot/2.1") to be "Bot"
    expect goaccess_core.detect_browser("-") to be "Unknown"
    expect goaccess_core.detect_browser("some odd client") to be "Other"
    expect goaccess_core.detect_os(chrome) to be "Windows"
    expect goaccess_core.detect_os(firefox) to be "Linux"
    expect goaccess_core.detect_os("Mozilla/5.0 (iPhone; CPU iPhone OS 14_6)") to be "iOS"
    expect goaccess_core.detect_os("Mozilla/5.0 (Linux; Android 11)") to be "Android"
    expect goaccess_core.detect_os("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15)") to be "macOS"
    expect goaccess_core.detect_os("-") to be "Unknown"
    expect goaccess_core.is_bot("Googlebot/2.1") to be yes
    expect goaccess_core.is_bot(chrome) to be no
end
test "goaccess: classify enriches a parsed entry"
    import goaccess_core
    set parsed to goaccess_core.parse_line("10.0.0.2 - - [10/Oct/2000:14:05:00 -0700] \"GET /style.css HTTP/1.1\" 200 512 \"https://www.example.com/start.html\" \"Mozilla/5.0 (Windows NT 10.0) Chrome/91.0 Safari/537.36\"", "combined")
    set entry to goaccess_core.classify(parsed.entry)
    expect entry.status_class to be "2xx"
    expect entry.browser to be "Chrome"
    expect entry.os to be "Windows"
    expect entry.mime to be "text/css"
    expect entry.referrer_site to be "www.example.com"
    expect entry.is_static to be yes
    expect entry.is_bot to be no
end
test "goaccess: list and map helpers keep unique keys"
    import goaccess_core
    expect goaccess_core.list_has(["a", "b"], "b") to be yes
    expect goaccess_core.list_has(["a", "b"], "c") to be no
    expect goaccess_core.list_add(["a"], "a") to be ["a"]
    expect goaccess_core.list_add(["a"], "b") to be ["a", "b"]
    set map to collections.defaultdict(nothing)
    set map to goaccess_core.map_put(map, "x", 1)
    expect goaccess_core.map_get(map, "x") to be 1
    expect goaccess_core.map_get(map, "y") is nothing to be yes
    set groups to collections.defaultdict(nothing)
    set groups to goaccess_core.group_visit(groups, "x", 10, "visitor")
    set groups to goaccess_core.group_visit(groups, "x", 10, "visitor")
    expect goaccess_core.map_get(groups, "x").hits to be 2
    expect goaccess_core.map_get(groups, "x").bandwidth to be 20
    expect length(goaccess_core.map_get(groups, "x").visitors) to be 1
    set rows to goaccess_core.groups_to_rows(groups)
    expect length(rows) to be 1
    expect rows[0].label to be "x"
    expect rows[0].visitors to be 1
end
test "goaccess: group_visit sanitizes keys before lookup and storage"
    import goaccess_core
    set groups to collections.defaultdict(nothing)
    set raw_key to "a" + bytes.text([10]) + "b"
    set groups to goaccess_core.group_visit(groups, raw_key, 5, "1.1.1.1")
    set groups to goaccess_core.group_visit(groups, "a?b", 7, "1.1.1.1")
    set rows to goaccess_core.groups_to_rows(groups)
    expect length(rows) to be 1
    expect rows[0].label to be "a?b"
    expect rows[0].hits to be 2
    expect rows[0].bandwidth to be 12
    expect rows[0].visitors to be 1
    set indexed to collections.defaultdict(nothing)
    set indexes to collections.defaultdict(no)
    set one to goaccess_core.group_visit_indexed(indexed, raw_key, 5, "1.1.1.1", indexes, "file")
    set two to goaccess_core.group_visit_indexed(one.groups, "a?b", 7, "1.1.1.1", one.indexes, "file")
    set got to goaccess_core.map_get(two.groups, "a?b")
    expect got is not nothing to be yes
    expect got.hits to be 2
    expect got.bandwidth to be 12
    expect length(got.visitors) to be 1
end
test "goaccess: aggregate_lines computes all dashboard panels"
    import goaccess_core
    set read to goaccess_core.read_log_lines("tests/fixtures/access.log")
    expect read.ok to be yes
    set stats to goaccess_core.aggregate_lines(read.lines, "combined")
    expect stats.total to be 5
    expect stats.valid to be 5
    expect stats.invalid to be 1
    expect stats.bandwidth to be 7062
    expect stats.unique_visitors to be 3
    expect stats.unique_files to be 5
    expect stats.unique_static_files to be 2
    expect stats.unique_404 to be 1
    expect stats.unique_referrers to be 3
    expect stats.unique_user_agents to be 5
    expect stats.unique_hosts to be 3
    expect stats.first_date to be "2000-10-10"
    expect stats.last_date to be "2000-10-11"
    expect length(stats.errors) to be 1
    expect length(stats.visitors_by_date) to be 2
    expect stats.visitors_by_date[0].label to be "2000-10-10"
    expect stats.visitors_by_date[0].hits to be 3
    expect stats.visitors_by_date[0].visitors to be 2
    expect stats.visitors_by_date[1].hits to be 2
    expect length(stats.hosts) to be 3
    expect length(stats.files) to be 5
    expect length(stats.static_files) to be 2
    expect length(stats.not_found) to be 1
    expect stats.not_found[0].label to be "/missing"
    expect length(stats.referrers) to be 3
    expect length(stats.referrer_sites) to be 2
    expect length(stats.user_agents) to be 5
    expect length(stats.browsers) to be 5
    expect length(stats.operating_systems) to be 4
    expect length(stats.status_codes) to be 3
    expect length(stats.methods) to be 2
    expect length(stats.mime_types) to be 4
    expect length(stats.hours) to be 3
    expect stats.hours[0].label to be "09"
    expect stats.hours[2].label to be "14"
end
test "goaccess: aggregate_lines values for specific groups"
    import goaccess_core
    set read to goaccess_core.read_log_lines("tests/fixtures/access.log")
    set stats to goaccess_core.aggregate_lines(read.lines, "combined")
    set found_host to nothing
    for each host in stats.hosts
        if host.label is "192.168.1.5" then
            set found_host to host
        end
    end
    expect found_host is not nothing to be yes
    expect found_host.hits to be 2
    expect found_host.bandwidth to be 4224
    set found_site to nothing
    for each site in stats.referrer_sites
        if site.label is "www.example.com" then
            set found_site to site
        end
    end
    expect found_site is not nothing to be yes
    expect found_site.hits to be 2
    set found_status to nothing
    for each status in stats.status_codes
        if status.label is "200" then
            set found_status to status
        end
    end
    expect found_status is not nothing to be yes
    expect found_status.hits to be 3
    set found_method to nothing
    for each method in stats.methods
        if method.label is "POST" then
            set found_method to method
        end
    end
    expect found_method.hits to be 1
    set found_browser to nothing
    for each browser in stats.browsers
        if browser.label is "Chrome" then
            set found_browser to browser
        end
    end
    expect found_browser is not nothing to be yes
    expect found_browser.hits to be 1
    set found_os to nothing
    for each os in stats.operating_systems
        if os.label is "Windows" then
            set found_os to os
        end
    end
    expect found_os.hits to be 1
end
test "goaccess: aggregate_lines handles an empty stream"
    import goaccess_core
    set stats to goaccess_core.aggregate_lines([], "combined")
    expect stats.total to be 0
    expect stats.invalid to be 0
    expect stats.first_date to be "-"
    expect stats.last_date to be "-"
    expect stats.visitors_by_date to be []
    expect stats.bandwidth to be 0
    expect length(stats.generated_at) > 0 to be yes
end
test "goaccess: aggregate_lines supports incremental re-analysis"
    import goaccess_core
    set first to goaccess_core.aggregate_lines(["1.1.1.1 - - [10/Oct/2000:01:00:00 +0000] \"GET /a HTTP/1.1\" 200 10 \"-\" \"curl/7.68.0\""], "combined")
    expect first.total to be 1
    set second to goaccess_core.aggregate_lines(["1.1.1.1 - - [10/Oct/2000:01:00:00 +0000] \"GET /a HTTP/1.1\" 200 10 \"-\" \"curl/7.68.0\"", "2.2.2.2 - - [10/Oct/2000:01:00:01 +0000] \"GET /b HTTP/1.1\" 404 5 \"-\" \"curl/7.68.0\""], "combined")
    expect second.total to be 2
    expect second.unique_visitors to be 2
    expect second.unique_404 to be 1
    expect second.bandwidth to be 15
end
test "goaccess: panel metadata covers every panel"
    import goaccess_core
    expect goaccess_core.panel_title("visitors") to be "Visitors by date"
    expect goaccess_core.panel_title("not_found") to be "404 URLs"
    expect goaccess_core.panel_title("operating_systems") to be "Operating systems"
    expect goaccess_core.panel_title("custom") to be "custom"
    expect goaccess_core.panel_short("visitors") to be "Visitors"
    expect goaccess_core.panel_short("not_found") to be "404s"
    expect goaccess_core.panel_short("hours") to be "Hours"
    expect goaccess_core.panel_index("visitors") to be 0
    expect goaccess_core.panel_index("hours") to be 14
    expect goaccess_core.next_panel("visitors", 1) to be "requests"
    expect goaccess_core.next_panel("visitors", -1) to be "hours"
    expect goaccess_core.next_panel("hours", 1) to be "visitors"
end
test "goaccess: sort_panel orders by hits visitors and label"
    import goaccess_core
    set rows to [{label: "b", hits: 2, visitors: 1, bandwidth: 5}, {label: "a", hits: 1, visitors: 3, bandwidth: 9}, {label: "c", hits: 2, visitors: 0, bandwidth: 1}]
    set by_hits to goaccess_core.sort_panel(rows, "hits", yes)
    expect by_hits[0].hits to be 2
    expect by_hits[2].hits to be 1
    set by_label to goaccess_core.sort_panel(rows, "label", no)
    expect by_label[0].label to be "a"
    expect by_label[2].label to be "c"
    set by_visitors to goaccess_core.sort_panel(rows, "visitors", yes)
    expect by_visitors[0].label to be "a"
    set by_bandwidth to goaccess_core.sort_panel(rows, "bandwidth", no)
    expect by_bandwidth[0].label to be "c"
    expect goaccess_core.sort_panel([], "hits", yes) to be []
end
test "goaccess: rows_for follows the selected panel"
    import goaccess_core
    set read to goaccess_core.read_log_lines("tests/fixtures/access.log")
    set stats to goaccess_core.aggregate_lines(read.lines, "combined")
    set state to goaccess_core.initial_state(10)
    set rows to goaccess_core.rows_for(stats, state)
    expect length(rows) to be 2
    set state.panel to "not_found"
    set rows to goaccess_core.rows_for(stats, state)
    expect length(rows) to be 1
    expect rows[0].label to be "/missing"
    set state.panel to "status_codes"
    set state.sort_field to "label"
    set state.sort_desc to no
    set rows to goaccess_core.rows_for(stats, state)
    expect rows[0].label to be "200"
end
test "goaccess: TUI state clamps navigation and paging"
    import goaccess_core
    set state to goaccess_core.initial_state(10)
    expect state.panel to be "visitors"
    expect state.selected to be 0
    expect state.sort_field to be "hits"
    expect state.sort_desc to be yes
    expect goaccess_core.initial_state(0).page_size to be 15
    set state.selected to 25
    set state to goaccess_core.keep_visible(state, 100)
    expect state.offset to be 16
    set state.selected to 5
    set state to goaccess_core.keep_visible(state, 100)
    expect state.offset to be 5
    set state.selected to 999
    set state to goaccess_core.keep_visible(state, 100)
    expect state.selected to be 99
    set empty to goaccess_core.keep_visible(goaccess_core.initial_state(10), 0)
    expect empty.selected to be 0
    expect empty.offset to be 0
end
test "goaccess: cycle_sort rotates through all fields"
    import goaccess_core
    set state to goaccess_core.initial_state(10)
    set order to goaccess_core.cycle_sort(state)
    expect order.field to be "visitors"
    set state.sort_field to "visitors"
    set order to goaccess_core.cycle_sort(state)
    expect order.field to be "bandwidth"
    set state.sort_field to "bandwidth"
    set order to goaccess_core.cycle_sort(state)
    expect order.field to be "label"
    expect order.desc to be no
    set state.sort_field to "label"
    set order to goaccess_core.cycle_sort(state)
    expect order.field to be "hits"
end
test "goaccess: apply_key drives panels selection sort and quit"
    import goaccess_core
    set state to goaccess_core.initial_state(10)
    set state to goaccess_core.apply_key(state, "tab", 100)
    expect state.panel to be "requests"
    set state to goaccess_core.apply_key(state, "[", 100)
    expect state.panel to be "visitors"
    set state to goaccess_core.apply_key(state, "j", 100)
    expect state.selected to be 1
    set state to goaccess_core.apply_key(state, "k", 100)
    expect state.selected to be 0
    set state to goaccess_core.apply_key(state, "end", 100)
    expect state.selected to be 99
    set state to goaccess_core.apply_key(state, "g", 100)
    expect state.selected to be 0
    set state to goaccess_core.apply_key(state, "next", 100)
    expect state.selected to be 10
    set state to goaccess_core.apply_key(state, "prev", 100)
    expect state.selected to be 0
    set state to goaccess_core.apply_key(state, "s", 100)
    expect state.sort_field to be "visitors"
    set state to goaccess_core.apply_key(state, "p", 100)
    expect state.paused to be yes
    set state to goaccess_core.apply_key(state, "p", 100)
    expect state.paused to be no
    set state to goaccess_core.apply_key(state, "h", 100)
    expect state.show_help to be yes
    set state to goaccess_core.apply_key(state, "h", 100)
    expect state.show_help to be no
    set state to goaccess_core.apply_key(state, "z", 100)
    expect text.contains(state.message, "Unknown key") to be yes
    set state to goaccess_core.apply_key(state, "c", 100)
    expect state.message to be ""
    set state to goaccess_core.apply_key(state, "q", 100)
    expect state.running to be no
end
test "goaccess: formatting helpers render bytes and columns"
    import goaccess_core
    expect goaccess_core.format_bytes(0) to be "0 B"
    expect goaccess_core.format_bytes(512) to be "512 B"
    expect goaccess_core.format_bytes(1024) to be "1 kB"
    expect goaccess_core.format_bytes(1048576) to be "1 MB"
    expect goaccess_core.format_bytes(-5) to be "0 B"
    expect goaccess_core.format_decimal(1.234, 2) to be "1.23"
    expect goaccess_core.format_decimal(1, 2) to be "1.00"
    expect goaccess_core.format_decimal(1.5, 2) to be "1.50"
    expect goaccess_core.format_decimal(-1.005, 2) to be "-1.01"
    expect goaccess_core.fit("abc", 5) to be "abc  "
    expect length(goaccess_core.fit("abcdef", 3)) to be 3
    expect goaccess_core.fit("abcdef", 3) to be "abc"
    expect goaccess_core.fit_right("7", 3) to be "  7"
    set line to goaccess_core.panel_line({label: "/index.html", hits: 4, visitors: 2, bandwidth: 2048}, yes)
    expect text.starts_with(line, ">") to be yes
    expect text.contains(line, "/index.html") to be yes
    expect text.contains(line, "2 kB") to be yes
end
test "goaccess: formatting handles terabyte values"
    import goaccess_core
    expect goaccess_core.format_bytes(1099511627775) to be "1024 GB"
    expect goaccess_core.format_bytes(1099511627776) to be "1 TB"
    expect goaccess_core.format_bytes(1125899906842624) to be "1024 TB"
end
test "goaccess: percent decoding preserves invalid escapes"
    import goaccess_core
    expect goaccess_core.percent_decode("%41%42", no) to be "AB"
    expect goaccess_core.percent_decode("bad%zz", no) to be "bad%zz"
    expect goaccess_core.percent_decode("bad%2", no) to be "bad%2"
end
test "goaccess: malformed percent escapes do not create parser differentials"
    import goaccess_core
    set plus_space to goaccess_core.parse_line("1.1.1.1 - - [10/Oct/2000:13:55:36 -0700] \"GET /a%2+b HTTP/1.0\" 200 1 \"-\" \"x\"", "combined")
    expect plus_space.ok to be yes
    expect plus_space.entry.path to be "/a%2+b"
    set space_one to goaccess_core.parse_line("1.1.1.1 - - [10/Oct/2000:13:55:36 -0700] \"GET /a% 1b HTTP/1.0\" 200 1 \"-\" \"x\"", "combined")
    expect space_one.ok to be yes
    expect space_one.entry.path to be "/a% 1b"
    set one_space to goaccess_core.parse_line("1.1.1.1 - - [10/Oct/2000:13:55:36 -0700] \"GET /a%1 b HTTP/1.0\" 200 1 \"-\" \"x\"", "combined")
    expect one_space.ok to be yes
    expect one_space.entry.path to be "/a%1 b"
end
test "goaccess: raw backslashes and percent-encoded separators normalize alike"
    import goaccess_core
    set raw_slash to goaccess_core.parse_line("1.1.1.1 - - [10/Oct/2000:13:55:36 -0700] \"GET /a\\b HTTP/1.1\" 200 1 \"-\" \"x\"", "combined")
    set pct_slash to goaccess_core.parse_line("1.1.1.1 - - [10/Oct/2000:13:55:36 -0700] \"GET /a%5cb HTTP/1.1\" 200 1 \"-\" \"x\"", "combined")
    expect raw_slash.ok to be yes
    expect pct_slash.ok to be yes
    expect raw_slash.entry.path to be "/a/b"
    expect pct_slash.entry.path to be "/a/b"
    expect raw_slash.entry.path to be pct_slash.entry.path
    set raw_traversal to goaccess_core.parse_line("1.1.1.1 - - [10/Oct/2000:13:55:36 -0700] \"GET /..\\admin HTTP/1.1\" 200 1 \"-\" \"x\"", "combined")
    set pct_traversal to goaccess_core.parse_line("1.1.1.1 - - [10/Oct/2000:13:55:36 -0700] \"GET /..%5cadmin HTTP/1.1\" 200 1 \"-\" \"x\"", "combined")
    expect raw_traversal.entry.path to be "/admin"
    expect pct_traversal.entry.path to be raw_traversal.entry.path
    set tokens to goaccess_core.split_log_tokens("\"Agent a\\qb\" tail")
    expect length(tokens) to be 2
    expect tokens[0] to be "Agent a\\qb"
end
test "goaccess: empty-line amplification is bounded by the line ceiling"
    import goaccess_core
    import files
    set path to "tests/fixtures/tmp-" + text.replace(uuid.generate(), "-", "") + "-blank.log"
    try
        set block to ""
        set part to 0
        while part < 1000
            set block to block + "\n"
            set part to part + 1
        end
        set blanks to ""
        set chunks to 0
        while chunks < 102
            set blanks to blanks + block
            set chunks to chunks + 1
        end
        files.write(path, blanks)
        set read to goaccess_core.read_log_lines(path)
        expect read.ok to be no
        expect text.contains(read.message, "too large") to be yes
        set direct to goaccess_core.safe_read_regular(path, 50000000, yes)
        expect direct.ok to be no
        expect direct.code to be "too_large"
        expect text.contains(direct.message, "too many lines") to be yes
    finally
        if files.exists(path) then
            files.delete(path)
        end
    end
end
test "goaccess: parser handles IPv6 escaped quotes and extra fields"
    import goaccess_core
    set ipv6_line to "2001:db8::1 - - [10/Oct/2000:13:55:36 -0700] \"GET /v6 HTTP/1.1\" 200 9 \"-\" \"curl/7.68.0\""
    set ipv6 to goaccess_core.parse_line(ipv6_line, "combined")
    expect ipv6.ok to be yes
    expect ipv6.entry.host to be "2001:db8::1"
    set ipv6_stats to goaccess_core.aggregate_lines([ipv6_line], "combined")
    expect ipv6_stats.hosts[0].label to be "2001:db8::1"
    set tokens to goaccess_core.split_log_tokens("a \"Agent \\\"quoted\\\" value\" b")
    expect length(tokens) to be 3
    expect tokens[1] to be "Agent \"quoted\" value"
    set extra_line to "1.1.1.1 - - [10/Oct/2000:13:55:36 -0700] \"GET /e HTTP/1.1\" 200 1 \"-\" \"x\" extra trailing"
    set extra to goaccess_core.parse_line(extra_line, "combined")
    expect extra.ok to be yes
    expect extra.entry.user_agent to be "x"
    set extra_stats to goaccess_core.aggregate_lines([extra_line], "combined")
    expect extra_stats.total to be 1
    expect extra_stats.invalid to be 0
end
test "goaccess: render_screen shows summary tabs and rows"
    import goaccess_core
    set read to goaccess_core.read_log_lines("tests/fixtures/access.log")
    set stats to goaccess_core.aggregate_lines(read.lines, "combined")
    set state to goaccess_core.initial_state(10)
    set screen to goaccess_core.render_screen(stats, state)
    expect text.contains(screen, "GOACCESS") to be yes
    expect text.contains(screen, "Requests 5") to be yes
    expect text.contains(screen, "Visitors 3") to be yes
    expect text.contains(screen, "Bandwidth 6.9 kB") to be yes
    expect text.contains(screen, "[Visitors]") to be yes
    expect text.contains(screen, "2000-10-10") to be yes
    expect text.contains(screen, "Selected 1 of 2") to be yes
    expect text.contains(screen, "tab panel") to be yes
    set state.panel to "not_found"
    set state.show_help to yes
    set screen to goaccess_core.render_screen(stats, state)
    expect text.contains(screen, "404 URLs") to be yes
    expect text.contains(screen, "/missing") to be yes
    expect text.contains(screen, "tab next panel") to be yes
    set state.paused to yes
    set screen to goaccess_core.render_screen(stats, state)
    expect text.contains(screen, "PAUSED") to be yes
end
test "goaccess: render_screen handles empty panels"
    import goaccess_core
    set stats to goaccess_core.aggregate_lines([], "combined")
    set screen to goaccess_core.render_screen(stats, goaccess_core.initial_state(10))
    expect text.contains(screen, "(no data for this panel)") to be yes
    expect text.contains(screen, "Selected 1 of 0") to be yes
end
test "goaccess: help_text documents every mode"
    import goaccess_core
    set help to goaccess_core.help_text(0)
    expect text.contains(help, "app-goaccess") to be yes
    expect text.contains(help, "--json") to be yes
    expect text.contains(help, "--html") to be yes
    expect text.contains(help, "--serve") to be yes
    expect text.contains(help, "quit") to be yes
    expect text.contains(help, "OUT_OF_SCOPE_FINDINGS_LEDGER") to be yes
end
test "goaccess: render_report includes all panels"
    import goaccess_core
    set read to goaccess_core.read_log_lines("tests/fixtures/access.log")
    set stats to goaccess_core.aggregate_lines(read.lines, "combined")
    set report to goaccess_core.render_report(stats, {limit: 5})
    expect text.contains(report, "GOACCESS") to be yes
    expect text.contains(report, "Visitors by date") to be yes
    expect text.contains(report, "Requested files") to be yes
    expect text.contains(report, "Hourly distribution") to be yes
    expect text.contains(report, "/index.html") to be yes
    expect text.contains(report, "6.9 kB") to be yes
end
test "goaccess: render_report surfaces capped parse warnings"
    import goaccess_core
    set read to goaccess_core.read_log_lines("tests/fixtures/access.log")
    set stats to goaccess_core.aggregate_lines(read.lines, "combined")
    set report to goaccess_core.render_report(stats, {limit: 5})
    expect text.contains(report, "Invalid 1") to be yes
    expect text.contains(report, "Parse warnings:") to be yes
    expect text.contains(report, stats.errors[0]) to be yes
    set empty_stats to goaccess_core.aggregate_lines([], "combined")
    set empty_report to goaccess_core.render_report(empty_stats, {limit: 5})
    expect text.contains(empty_report, "Parse warnings:") to be no
end
test "goaccess: html_escape protects special characters"
    import goaccess_core
    set escaped to goaccess_core.html_escape("<a href=\"x\">&'")
    expect text.contains(escaped, "&lt;") to be yes
    expect text.contains(escaped, "&gt;") to be yes
    expect text.contains(escaped, "&amp;") to be yes
    expect text.contains(escaped, "&quot;") to be yes
    expect text.contains(escaped, "&#39;") to be yes
    expect text.contains(escaped, "<a") to be no
end
test "goaccess: panel HTML renders bars and rows"
    import goaccess_core
    set read to goaccess_core.read_log_lines("tests/fixtures/access.log")
    set stats to goaccess_core.aggregate_lines(read.lines, "combined")
    set html to goaccess_core.render_panel_html(stats, "files", 20)
    expect text.contains(html, "<table>") to be yes
    expect text.contains(html, "Requested files") to be yes
    expect text.contains(html, "class=\"bar\"") to be yes
    expect text.contains(html, "/index.html") to be yes
    set empty to goaccess_core.render_panel_html(stats, "not_found", 0)
    expect text.contains(empty, "No data.") to be no
    set truly_empty to goaccess_core.aggregate_lines([], "combined")
    set empty_panel to goaccess_core.render_panel_html(truly_empty, "files", 20)
    expect text.contains(empty_panel, "No data.") to be yes
    expect text.contains(empty_panel, "<table>") to be no
end
test "goaccess: render_html builds a self-contained dashboard"
    import goaccess_core
    set read to goaccess_core.read_log_lines("tests/fixtures/access.log")
    set stats to goaccess_core.aggregate_lines(read.lines, "combined")
    set html to goaccess_core.render_html(stats, {limit: 5, interval: 0})
    expect text.contains(html, "<!DOCTYPE html>") to be yes
    expect text.contains(html, "app-goaccess dashboard") to be yes
    expect text.contains(html, "201") to be yes
    expect text.contains(html, "Hourly distribution") to be yes
    expect text.contains(html, "http-equiv=\"refresh\"") to be no
    expect text.contains(html, "</html>") to be yes
    expect text.contains(html, "Parse warnings") to be yes
    set live to goaccess_core.render_html(stats, {limit: 5, interval: 5})
    expect text.contains(live, "http-equiv=\"refresh\"") to be yes
    expect text.contains(live, "content=\"5\"") to be yes
end
test "goaccess: aggregate stats serialise to JSON"
    import goaccess_core
    set read to goaccess_core.read_log_lines("tests/fixtures/access.log")
    set stats to goaccess_core.aggregate_lines(read.lines, "combined")
    set encoded to json.stringify(stats)
    expect text.contains(encoded, "\"total\": 5") to be yes
    set decoded to json.parse(encoded)
    expect decoded.total to be 5
    expect decoded.unique_visitors to be 3
    expect length(decoded.visitors_by_date) to be 2
    expect length(decoded.hosts) to be 3
    expect decoded.first_date to be "2000-10-10"
end
test "goaccess: render_html escapes hostile labels"
    import goaccess_core
    set lines to ["1.1.1.1 - - [10/Oct/2000:13:55:36 -0700] \"GET /<script>alert(1)</script> HTTP/1.1\" 200 1 \"-\" \"x\""]
    set stats to goaccess_core.aggregate_lines(lines, "combined")
    set html to goaccess_core.render_html(stats, {limit: 5, interval: 0})
    expect text.contains(html, "&lt;script&gt;") to be yes
    expect text.contains(html, "<script>alert(1)</script>") to be no
end
test "goaccess: parse_args reads every option"
    import goaccess_core
    set defaults to goaccess_core.parse_args([])
    expect defaults.log is nothing to be yes
    expect defaults.format to be "combined"
    expect defaults.interval to be 1
    expect defaults.page_size to be 15
    expect defaults.limit to be 20
    expect defaults.json to be no
    set options to goaccess_core.parse_args(["--log", "a.log", "--json", "--report", "--html", "d.html", "--out", "o.html", "--serve", "--tui", "--format", "vhost", "--interval=2", "--page-size", "8", "--limit=5"])
    expect options.log to be "a.log"
    expect options.json to be yes
    expect options.report to be yes
    expect options.html to be "d.html"
    expect options.out to be "o.html"
    expect options.serve to be yes
    expect options.tui to be yes
    expect options.format to be "vhost"
    expect options.interval to be 2
    expect options.page_size to be 8
    expect options.limit to be 5
    set equal to goaccess_core.parse_args(["--log=b.log", "--html=c.html", "--out=d.html", "--format=common", "--interval=0", "--page-size=0", "--limit=0"])
    expect equal.log to be "b.log"
    expect equal.html to be "c.html"
    expect equal.out to be "d.html"
    expect equal.format to be "common"
    expect equal.interval to be 0
    expect equal.page_size to be 1
    expect equal.limit to be 1
    set help to goaccess_core.parse_args(["--help"])
    expect help.help to be yes
    set short to goaccess_core.parse_args(["-h"])
    expect short.help to be yes
end
test "goaccess: read_log_lines and read_and_aggregate load fixtures"
    import goaccess_core
    set read to goaccess_core.read_log_lines("tests/fixtures/access.log")
    expect read.ok to be yes
    expect length(read.lines) >= 6 to be yes
    set missing to goaccess_core.read_log_lines("tests/fixtures/does-not-exist.log")
    expect missing.ok to be no
    expect text.contains(missing.message, "not found") to be yes
    set none to goaccess_core.read_log_lines("")
    expect none.ok to be no
    set aggregate to goaccess_core.read_and_aggregate({log: "tests/fixtures/access.log", format: "combined"})
    expect aggregate.ok to be yes
    expect aggregate.stats.total to be 5
    set broken to goaccess_core.read_and_aggregate({log: "tests/fixtures/does-not-exist.log", format: "combined"})
    expect broken.ok to be no
end
test "goaccess: write_html writes and cleans up a dashboard"
    import goaccess_core
    set output to "tests/fixtures/tmp-" + text.replace(uuid.generate(), "-", "") + "-dashboard.html"
    try
        if files.exists(output) then
            files.delete(output)
        end
        set read to goaccess_core.read_log_lines("tests/fixtures/access.log")
        set stats to goaccess_core.aggregate_lines(read.lines, "combined")
        set write to goaccess_core.write_html(output, stats, {limit: 5, interval: 0})
        expect write.ok to be yes
        expect files.exists(output) to be yes
        expect text.contains(files.read(output), "app-goaccess dashboard") to be yes
    finally
        if files.exists(output) then
            files.delete(output)
        end
    end
end
test "goaccess: common and vhost formats aggregate"
    import goaccess_core
    set common_lines to ["10.0.0.2 - - [10/Oct/2000:14:05:00 -0700] \"GET /style.css HTTP/1.1\" 200 512"]
    set common to goaccess_core.aggregate_lines(common_lines, "common")
    expect common.total to be 1
    expect common.unique_referrers to be 0
    expect common.unique_user_agents to be 0
    expect common.unique_static_files to be 1
    set vhost_lines to ["www.example.com 10.0.0.2 - - [10/Oct/2000:14:05:00 -0700] \"GET / HTTP/1.1\" 200 12 \"-\" \"curl/7.68.0\""]
    set vhost to goaccess_core.aggregate_lines(vhost_lines, "vhost")
    expect vhost.total to be 1
    expect vhost.unique_hosts to be 1
    expect vhost.hosts[0].label to be "10.0.0.2"
end
test "goaccess: vhost common and missing-agent records aggregate"
    import goaccess_core
    set common_lines to ["www.example.com 10.0.0.2 - - [10/Oct/2000:14:05:00 -0700] \"GET / HTTP/1.1\" 200 12"]
    set common to goaccess_core.aggregate_lines(common_lines, "vhost")
    expect common.total to be 1
    expect common.invalid to be 0
    expect common.unique_hosts to be 1
    expect common.hosts[0].label to be "10.0.0.2"
    expect common.unique_referrers to be 0
    expect common.unique_user_agents to be 0
    set missing_agent_lines to ["www.example.com 10.0.0.2 - - [10/Oct/2000:14:05:00 -0700] \"GET / HTTP/1.1\" 200 12 \"http://ref.example.com/\""]
    set missing to goaccess_core.aggregate_lines(missing_agent_lines, "vhost")
    expect missing.total to be 1
    expect missing.invalid to be 0
    expect missing.unique_referrers to be 1
    expect missing.unique_user_agents to be 0
    set parsed to goaccess_core.parse_line(missing_agent_lines[0], "vhost")
    expect parsed.ok to be yes
    expect parsed.entry.vhost to be "www.example.com"
    expect parsed.entry.host to be "10.0.0.2"
    expect parsed.entry.user_agent to be "-"
end
test "goaccess: incremental accumulator matches batch aggregation"
    import goaccess_core
    set read to goaccess_core.read_log_lines("tests/fixtures/access.log")
    set batch to goaccess_core.aggregate_lines(read.lines, "combined")
    set acc to goaccess_core.empty_accumulator(0)
    for each line in read.lines
        set acc to goaccess_core.accumulate_line(acc, line, "combined")
    end
    set incremental to goaccess_core.finalize_accumulator(acc)
    expect incremental.total to be batch.total
    expect incremental.valid to be batch.valid
    expect incremental.invalid to be batch.invalid
    expect incremental.bandwidth to be batch.bandwidth
    expect incremental.unique_visitors to be batch.unique_visitors
    expect incremental.unique_files to be batch.unique_files
    expect incremental.unique_static_files to be batch.unique_static_files
    expect incremental.unique_404 to be batch.unique_404
    expect incremental.unique_referrers to be batch.unique_referrers
    expect incremental.unique_user_agents to be batch.unique_user_agents
    expect incremental.unique_hosts to be batch.unique_hosts
    expect incremental.first_date to be batch.first_date
    expect incremental.last_date to be batch.last_date
    expect length(incremental.status_codes) to be length(batch.status_codes)
    expect length(incremental.hours) to be length(batch.hours)
    expect length(incremental.errors) to be length(batch.errors)
end
test "goaccess: accumulate_line separates blank invalid and valid lines"
    import goaccess_core
    set acc to goaccess_core.empty_accumulator(0)
    set acc to goaccess_core.accumulate_line(acc, "   ", "combined")
    set acc to goaccess_core.accumulate_line(acc, "not a log line", "combined")
    set acc to goaccess_core.accumulate_line(acc, "10.0.0.2 - - [10/Oct/2000:14:05:00 -0700] \"GET /style.css HTTP/1.1\" 200 512", "combined")
    expect acc.invalid to be 1
    expect acc.valid to be 1
    expect acc.total to be 1
    expect acc.bandwidth to be 512
    expect length(acc.errors) to be 1
    set stats to goaccess_core.finalize_accumulator(acc)
    expect stats.total to be 1
    expect stats.invalid to be 1
    expect length(stats.errors) to be 1
end
test "goaccess: accumulator caps recorded parse errors"
    import goaccess_core
    set acc to goaccess_core.empty_accumulator(0)
    set index to 0
    while index < 60
        set acc to goaccess_core.accumulate_line(acc, "broken line " + to_text(index), "combined")
        set index to index + 1
    end
    expect acc.invalid to be 60
    expect length(acc.errors) to be 50
end
test "goaccess: empty accumulator and stats finalize cleanly"
    import goaccess_core
    set stats to goaccess_core.finalize_accumulator(goaccess_core.empty_accumulator(0))
    expect stats.total to be 0
    expect stats.invalid to be 0
    expect stats.first_date to be "-"
    expect stats.last_date to be "-"
    expect stats.visitors_by_date to be []
    expect stats.bandwidth to be 0
    expect length(stats.generated_at) > 0 to be yes
end
test "goaccess: tailer holds back a partial trailing line"
    import goaccess_core
    set tailer to goaccess_core.new_tailer("combined", "tests/fixtures/access.log", nothing)
    set first to goaccess_core.tailer_refresh(tailer, "10.0.0.2 - - [10/Oct/2000:14:05:00 -0700] \"GET /a HTTP/1.1\" 200 5\n10.0.0.3 - - [10/Oct/2000:14:06:00 -0700] \"GET /b HTTP/1.1\" 200 7")
    expect first.tailer.offset to be 1
    expect first.tailer.stats.total to be 1
    expect first.appended to be 1
    set second to goaccess_core.tailer_refresh(first.tailer, "10.0.0.2 - - [10/Oct/2000:14:05:00 -0700] \"GET /a HTTP/1.1\" 200 5\n10.0.0.3 - - [10/Oct/2000:14:06:00 -0700] \"GET /b HTTP/1.1\" 200 7\n")
    expect second.tailer.offset to be 2
    expect second.tailer.stats.total to be 2
    expect second.appended to be 1
    expect second.tailer.stats.bandwidth to be 12
end
test "goaccess: complete_lines holds back a log without a trailing newline"
    import goaccess_core
    expect goaccess_core.complete_lines("a\nb\n") to be ["a", "b"]
    expect goaccess_core.complete_lines("a\nb") to be ["a"]
    expect goaccess_core.complete_lines("a") to be []
    expect goaccess_core.complete_lines("") to be []
    set line to "1.1.1.1 - - [10/Oct/2000:13:55:36 -0700] \"GET /a HTTP/1.1\" 200 1 \"-\" \"x\""
    set tailer to goaccess_core.new_tailer("combined", "x.log", nothing)
    set held to goaccess_core.tailer_refresh(tailer, line)
    expect held.tailer.offset to be 0
    expect held.tailer.stats.total to be 0
    set completed to goaccess_core.tailer_refresh(held.tailer, line + "\n")
    expect completed.tailer.offset to be 1
    expect completed.tailer.stats.total to be 1
    set static_stats to goaccess_core.aggregate_lines([line], "combined")
    expect static_stats.total to be 1
end
test "goaccess: tailer appends only new lines on refresh"
    import goaccess_core
    set text to files.read("tests/fixtures/access.log")
    set tailer to goaccess_core.new_tailer("combined", "tests/fixtures/access.log", nothing)
    set first to goaccess_core.tailer_refresh(tailer, text)
    expect first.tailer.offset to be 6
    expect first.tailer.stats.total to be 5
    expect first.tailer.stats.invalid to be 1
    expect first.appended to be 6
    set same to goaccess_core.tailer_refresh(first.tailer, text)
    expect same.appended to be 0
    expect same.tailer.stats.total to be 5
    set extra to "1.1.1.1 - - [12/Oct/2000:01:00:00 +0000] \"GET /a HTTP/1.1\" 200 10 \"-\" \"curl/7.68.0\"\n"
    set second to goaccess_core.tailer_refresh(first.tailer, text + extra)
    expect second.appended to be 1
    expect second.tailer.offset to be 7
    expect second.tailer.stats.total to be 6
    expect second.tailer.stats.bandwidth to be 7072
end
test "goaccess: tailer detects truncation and rewrites"
    import goaccess_core
    set tailer to goaccess_core.new_tailer("combined", "tests/fixtures/access.log", nothing)
    set full to goaccess_core.tailer_refresh(tailer, "a\nb\nc\n")
    expect full.tailer.offset to be 3
    expect full.rebuilt to be no
    expect full.appended to be 3
    expect full.tailer.stats.total to be 0
    set truncated to goaccess_core.tailer_refresh(full.tailer, "a\n")
    expect truncated.rebuilt to be yes
    expect truncated.tailer.offset to be 1
    expect truncated.tailer.rebuilds to be 1
    expect truncated.appended to be 1
    expect truncated.tailer.prefix_hash is not full.tailer.prefix_hash to be yes
    expect truncated.tailer.stats.total to be 0
    set rewritten to goaccess_core.tailer_refresh(full.tailer, "x\ny\nz\n")
    expect rewritten.rebuilt to be yes
    expect rewritten.tailer.offset to be 3
    expect rewritten.tailer.rebuilds to be 1
    expect rewritten.appended to be 3
    expect rewritten.tailer.prefix_hash is not full.tailer.prefix_hash to be yes
end
test "goaccess: tailer_read reports missing and empty files"
    import goaccess_core
    set missing to goaccess_core.tailer_read(goaccess_core.new_tailer("combined", "tests/fixtures/no-such.log", nothing))
    expect missing.ok to be no
    expect text.contains(missing.message, "not found") to be yes
    set temp_name to "tests/fixtures/tmp-" + text.replace(uuid.generate(), "-", "") + "-empty.log"
    try
        files.write(temp_name, "")
        set empty to goaccess_core.tailer_read(goaccess_core.new_tailer("combined", temp_name, nothing))
        expect empty.ok to be yes
        expect empty.tailer.offset to be 0
        expect empty.tailer.stats.total to be 0
    finally
        if files.exists(temp_name) then
            files.delete(temp_name)
        end
    end
end
test "goaccess: checkpoint round trip preserves the accumulator"
    import goaccess_core
    set checkpoint to "tests/fixtures/tmp-" + text.replace(uuid.generate(), "-", "") + "-roundtrip.ckpt"
    try
        set text to files.read("tests/fixtures/access.log")
        set tailer to goaccess_core.new_tailer("combined", "tests/fixtures/access.log", checkpoint)
        set refreshed to goaccess_core.tailer_refresh(tailer, text)
        set saved to goaccess_core.save_checkpoint(checkpoint, refreshed.tailer)
        expect saved.ok to be yes
        expect files.exists(checkpoint) to be yes
        set loaded to goaccess_core.load_checkpoint(checkpoint)
        expect loaded.ok to be yes
        expect loaded.state.version to be 1
        expect loaded.state.format to be "combined"
        expect loaded.state.offset to be 6
        expect loaded.state.acc.total to be 5
        expect loaded.state.acc.bandwidth to be 7062
        set opened to goaccess_core.open_tailer("tests/fixtures/access.log", "combined", checkpoint)
        expect opened.resumed to be yes
        expect opened.tailer.offset to be 6
        expect opened.tailer.stats.total to be 5
    finally
        if files.exists(checkpoint) then
            files.delete(checkpoint)
        end
    end
end
test "goaccess: checkpoint resume counts only appended lines"
    import goaccess_core
    set suffix to text.replace(uuid.generate(), "-", "")
    set log to "tests/fixtures/tmp-" + suffix + "-resume.log"
    set checkpoint to "tests/fixtures/tmp-" + suffix + "-resume.ckpt"
    try
        set base to files.read("tests/fixtures/access.log")
        files.write(log, base)
        set tailer to goaccess_core.new_tailer("combined", log, checkpoint)
        set first to goaccess_core.tailer_read(tailer)
        expect first.ok to be yes
        expect first.tailer.stats.total to be 5
        set saved to goaccess_core.tailer_checkpoint(first.tailer)
        expect saved.ok to be yes
        files.append(log, "192.168.1.5 - - [12/Oct/2000:01:00:00 +0000] \"GET /index.html HTTP/1.1\" 200 2326 \"-\" \"curl/7.68.0\"\n")
        files.append(log, "1.1.1.1 - - [12/Oct/2000:02:00:00 +0000] \"GET /a HTTP/1.1\" 200 10 \"-\" \"curl/7.68.0\"\n")
        set reopened to goaccess_core.open_tailer(log, "combined", checkpoint)
        expect reopened.resumed to be yes
        expect reopened.tailer.offset to be 6
        set second to goaccess_core.tailer_read(reopened.tailer)
        expect second.appended to be 2
        expect second.tailer.offset to be 8
        expect second.tailer.stats.total to be 7
        expect second.tailer.stats.bandwidth to be 9398
        expect second.tailer.stats.unique_hosts to be 4
        expect second.tailer.stats.unique_visitors to be 4
        expect second.tailer.stats.unique_files to be 6
        set repeat_file_visitors to -1
        set repeat_file_hits to -1
        for each row in second.tailer.stats.files
            if row.label is "/index.html" then
                set repeat_file_visitors to row.visitors
                set repeat_file_hits to row.hits
            end
        end
        expect repeat_file_visitors to be 1
        expect repeat_file_hits to be 2
        set repeat_host_visitors to -1
        set repeat_host_hits to -1
        for each row in second.tailer.stats.hosts
            if row.label is "192.168.1.5" then
                set repeat_host_visitors to row.visitors
                set repeat_host_hits to row.hits
            end
        end
        expect repeat_host_visitors to be 1
        expect repeat_host_hits to be 3
    finally
        if files.exists(log) then
            files.delete(log)
        end
        if files.exists(checkpoint) then
            files.delete(checkpoint)
        end
        if files.exists(checkpoint + ".lock") then
            files.delete(checkpoint + ".lock")
        end
    end
end
test "goaccess: checkpoint rejects corruption and empty files"
    import goaccess_core
    set suffix to text.replace(uuid.generate(), "-", "")
    set missing_path to "tests/fixtures/tmp-" + suffix + "-missing.ckpt"
    set empty_path to "tests/fixtures/tmp-" + suffix + "-empty.ckpt"
    set bad_path to "tests/fixtures/tmp-" + suffix + "-bad.ckpt"
    try
        set missing to goaccess_core.load_checkpoint(missing_path)
        expect missing.ok to be no
        expect text.contains(missing.message, "not found") to be yes
        files.write(empty_path, "")
        set empty to goaccess_core.load_checkpoint(empty_path)
        expect empty.ok to be no
        expect text.contains(empty.message, "empty") to be yes
        files.write(bad_path, "garbage without a checksum\n")
        set bad to goaccess_core.load_checkpoint(bad_path)
        expect bad.ok to be no
        expect text.contains(bad.message, "checksum") to be yes
    finally
        for each tmp_file in [empty_path, bad_path]
            if files.exists(tmp_file) then
                files.delete(tmp_file)
            end
        end
    end
end
test "goaccess: checkpoint rejects tampered bodies and versions"
    import goaccess_core
    set path to "tests/fixtures/tmp-" + text.replace(uuid.generate(), "-", "") + "-tamper.ckpt"
    try
        set payload to {version: 1, format: "combined", offset: 2, prefix_hash: "abc", acc: goaccess_core.empty_accumulator(0)}
        set body to json.stringify(payload)
        files.write(path, goaccess_core.checkpoint_digest(body) + " " + body + "\n")
        set tampered to "{\"version\": 1, \"format\": \"combined\", \"offset\": 9}"
        files.write(path, goaccess_core.checkpoint_digest(body) + " " + tampered + "\n")
        set checked to goaccess_core.load_checkpoint(path)
        expect checked.ok to be no
        expect text.contains(checked.message, "checksum") to be yes
        set versioned to {version: 99, format: "combined", offset: 2, prefix_hash: "abc", acc: goaccess_core.empty_accumulator(0)}
        set version_body to json.stringify(versioned)
        files.write(path, goaccess_core.checkpoint_digest(version_body) + " " + version_body + "\n")
        set old to goaccess_core.load_checkpoint(path)
        expect old.ok to be no
        expect text.contains(old.message, "version") to be yes
        set broken to {version: 1, format: "combined", offset: 2, prefix_hash: "abc", acc: {total: 1}}
        set broken_body to json.stringify(broken)
        files.write(path, goaccess_core.checkpoint_digest(broken_body) + " " + broken_body + "\n")
        set invalid to goaccess_core.load_checkpoint(path)
        expect invalid.ok to be no
        expect text.contains(invalid.message, "accumulator") to be yes
    finally
        if files.exists(path) then
            files.delete(path)
        end
    end
end
test "goaccess: open_tailer ignores a format mismatch"
    import goaccess_core
    set checkpoint to "tests/fixtures/tmp-" + text.replace(uuid.generate(), "-", "") + "-format.ckpt"
    try
        set tailer to goaccess_core.new_tailer("combined", "tests/fixtures/access.log", checkpoint)
        set refreshed to goaccess_core.tailer_refresh(tailer, files.read("tests/fixtures/access.log"))
        set saved to goaccess_core.save_checkpoint(checkpoint, refreshed.tailer)
        expect saved.ok to be yes
        set opened to goaccess_core.open_tailer("tests/fixtures/access.log", "vhost", checkpoint)
        expect opened.resumed to be no
        expect opened.tailer.offset to be 0
        expect text.contains(opened.message, "format") to be yes
    finally
        if files.exists(checkpoint) then
            files.delete(checkpoint)
        end
    end
end
test "goaccess: tailer_checkpoint counts saves and errors"
    import goaccess_core
    set checkpoint to "tests/fixtures/tmp-" + text.replace(uuid.generate(), "-", "") + "-count.ckpt"
    try
        set tailer to goaccess_core.new_tailer("combined", "tests/fixtures/access.log", checkpoint)
        set tailer to goaccess_core.tailer_refresh(tailer, files.read("tests/fixtures/access.log")).tailer
        set first to goaccess_core.tailer_checkpoint(tailer)
        expect first.ok to be yes
        set second to goaccess_core.tailer_checkpoint(first.tailer)
        expect second.ok to be yes
        expect second.tailer.checkpoint_saves to be 2
    finally
        if files.exists(checkpoint) then
            files.delete(checkpoint)
        end
    end
    set broken to goaccess_core.new_tailer("combined", "tests/fixtures/access.log", "/nonexistent-dir-app-goaccess/checkpoint")
    set failed to goaccess_core.tailer_checkpoint(broken)
    expect failed.ok to be no
    expect failed.tailer.checkpoint_errors to be 1
    expect length(failed.tailer.last_error) > 0 to be yes
    set none to goaccess_core.tailer_checkpoint(goaccess_core.new_tailer("combined", "tests/fixtures/access.log", nothing))
    expect none.ok to be no
    expect none.message to be "no checkpoint path"
end
test "goaccess: default_checkpoint_path derives from the log"
    import goaccess_core
    expect goaccess_core.default_checkpoint_path("access.log") to be "access.log.goaccess.ckpt"
    expect goaccess_core.default_checkpoint_path("") to be ""
    expect goaccess_core.default_checkpoint_path(nothing) to be ""
end
test "goaccess: render_prometheus exposes counters and panels"
    import goaccess_core
    set read to goaccess_core.read_log_lines("tests/fixtures/access.log")
    set stats to goaccess_core.aggregate_lines(read.lines, "combined")
    set metrics to goaccess_core.render_prometheus(stats, nothing)
    expect text.contains(metrics, "# HELP goaccess_info") to be yes
    expect text.contains(metrics, "# TYPE goaccess_requests_total counter") to be yes
    expect text.contains(metrics, "goaccess_requests_total{" + "result=\"valid\"} 5") to be yes
    expect text.contains(metrics, "goaccess_requests_total{" + "result=\"invalid\"} 1") to be yes
    expect text.contains(metrics, "goaccess_bandwidth_bytes_total 7062") to be yes
    expect text.contains(metrics, "goaccess_unique_visitors 3") to be yes
    expect text.contains(metrics, "goaccess_unique_hosts 3") to be yes
    expect text.contains(metrics, "goaccess_panel_hits{" + "panel=\"status_codes\",label=\"200\"} 3") to be yes
    expect text.contains(metrics, "goaccess_tail_offset_lines 0") to be yes
    expect text.contains(metrics, "goaccess_tailer_up 1") to be yes
    expect text.ends_with(metrics, "\n") to be yes
end
test "goaccess: render_prometheus reports tailer metadata"
    import goaccess_core
    set stats to goaccess_core.aggregate_lines([], "combined")
    set tailer to goaccess_core.new_tailer("combined", "tests/fixtures/access.log", nothing)
    set tailer to goaccess_core.tailer_refresh(tailer, files.read("tests/fixtures/access.log")).tailer
    set tailer.rebuilds to 2
    set tailer.checkpoint_saves to 4
    set tailer.checkpoint_errors to 1
    set metrics to goaccess_core.render_prometheus(tailer.stats, tailer)
    expect text.contains(metrics, "goaccess_tail_offset_lines 6") to be yes
    expect text.contains(metrics, "goaccess_tail_lines_appended_total 6") to be yes
    expect text.contains(metrics, "goaccess_tail_rebuilds_total 2") to be yes
    expect text.contains(metrics, "goaccess_checkpoint_saves_total 4") to be yes
    expect text.contains(metrics, "goaccess_checkpoint_errors_total 1") to be yes
end
test "goaccess: prom helpers escape labels and format values"
    import goaccess_core
    set escaped to goaccess_core.prom_escape_label("a\"b\\c\nd")
    expect text.contains(escaped, "\\\"") to be yes
    expect text.contains(escaped, "\\\\") to be yes
    expect text.contains(escaped, "\\n") to be yes
    expect goaccess_core.prom_value(5) to be "5"
    expect goaccess_core.prom_value(5.5) to be "5.5"
    expect goaccess_core.prom_value("nope") to be "0"
    expect goaccess_core.prom_labels([]) to be ""
    expect goaccess_core.prom_labels([["a", "b"]]) to be "{" + "a=\"b\"}"
    set hostile to goaccess_core.render_prometheus(goaccess_core.aggregate_lines(["1.1.1.1 - - [10/Oct/2000:13:55:36 -0700] \"GET /a HTTP/1.1\" 200 1 \"-\" \"x\""], "combined"), nothing)
    expect text.contains(hostile, "goaccess_panel_hits") to be yes
end
test "goaccess: write_metrics writes an exposition file"
    import goaccess_core
    set output to "tests/fixtures/tmp-" + text.replace(uuid.generate(), "-", "") + "-metrics.prom"
    try
        set read to goaccess_core.read_log_lines("tests/fixtures/access.log")
        set stats to goaccess_core.aggregate_lines(read.lines, "combined")
        set written to goaccess_core.write_metrics(output, stats, nothing)
        expect written.ok to be yes
        expect files.exists(output) to be yes
        set content to files.read(output)
        expect text.contains(content, "goaccess_requests_total") to be yes
        expect text.contains(content, "goaccess_info") to be yes
    finally
        if files.exists(output) then
            files.delete(output)
        end
    end
end
test "goaccess: run_once writes metrics for a one-shot analysis"
    import goaccess_core
    set output to "tests/fixtures/tmp-" + text.replace(uuid.generate(), "-", "") + "-run-metrics.prom"
    try
        set options to goaccess_core.parse_args(["--log", "tests/fixtures/access.log", "--metrics", output])
        goaccess_core.run_once(options)
        expect files.exists(output) to be yes
        expect text.contains(files.read(output), "goaccess_bandwidth_bytes_total 7062") to be yes
    finally
        if files.exists(output) then
            files.delete(output)
        end
    end
end
test "goaccess: parse_args reads slice two streaming options"
    import goaccess_core
    set defaults to goaccess_core.parse_args([])
    expect defaults.follow to be no
    expect defaults.checkpoint is nothing to be yes
    expect defaults.metrics is nothing to be yes
    expect defaults.max_refreshes to be 0
    set options to goaccess_core.parse_args(["--follow", "--log", "a.log", "--checkpoint", "a.ckpt", "--metrics", "a.prom", "--max-refreshes", "3"])
    expect options.follow to be yes
    expect options.log to be "a.log"
    expect options.checkpoint to be "a.ckpt"
    expect options.metrics to be "a.prom"
    expect options.max_refreshes to be 3
    set equal to goaccess_core.parse_args(["--tail", "--log=b.log", "--checkpoint=b.ckpt", "--metrics=b.prom", "--max-refreshes=0"])
    expect equal.follow to be yes
    expect equal.log to be "b.log"
    expect equal.checkpoint to be "b.ckpt"
    expect equal.metrics to be "b.prom"
    expect equal.max_refreshes to be 0
    set help to goaccess_core.help_text(0)
    expect text.contains(help, "--follow") to be yes
    expect text.contains(help, "--checkpoint") to be yes
    expect text.contains(help, "--metrics") to be yes
end
test "goaccess: run_follow performs a bounded refresh with checkpoint and metrics"
    import goaccess_core
    set suffix to text.replace(uuid.generate(), "-", "")
    set checkpoint to "tests/fixtures/tmp-" + suffix + "-follow.ckpt"
    set html to "tests/fixtures/tmp-" + suffix + "-follow.html"
    set metrics to "tests/fixtures/tmp-" + suffix + "-follow.prom"
    try
        set options to {log: "tests/fixtures/access.log", format: "combined", checkpoint: checkpoint, html: html, out: nothing, metrics: metrics, max_refreshes: 1, interval: 0, limit: 5}
        goaccess_core.run_follow(options)
        expect files.exists(checkpoint) to be yes
        expect files.exists(html) to be yes
        expect files.exists(metrics) to be yes
        expect text.contains(files.read(html), "app-goaccess dashboard") to be yes
        set exposition to files.read(metrics)
        expect text.contains(exposition, "goaccess_tail_offset_lines 6") to be yes
        expect text.contains(exposition, "goaccess_requests_total{" + "result=\"valid\"} 5") to be yes
        set loaded to goaccess_core.load_checkpoint(checkpoint)
        expect loaded.ok to be yes
        expect loaded.state.offset to be 6
    finally
        for each tmp_file in [checkpoint, html, metrics]
            if files.exists(tmp_file) then
                files.delete(tmp_file)
            end
        end
    end
end
test "goaccess: prometheus lifetime counters survive truncation and rebuild"
    import goaccess_core
    set line_one to "1.1.1.1 - - [10/Oct/2000:01:00:00 +0000] \"GET /a HTTP/1.1\" 200 100 \"-\" \"curl/7.68.0\""
    set line_two to "2.2.2.2 - - [10/Oct/2000:01:00:01 +0000] \"GET /b HTTP/1.1\" 404 100 \"-\" \"curl/7.68.0\""
    set tailer to goaccess_core.new_tailer("combined", "tests/fixtures/access.log", nothing)
    set first to goaccess_core.tailer_refresh(tailer, line_one + "\n" + line_two + "\n" + "not a log line\n")
    expect first.tailer.valid_total to be 2
    expect first.tailer.invalid_total to be 1
    expect first.tailer.bandwidth_total to be 200
    set first_metrics to goaccess_core.render_prometheus(first.tailer.stats, first.tailer)
    expect text.contains(first_metrics, "goaccess_requests_total{" + "result=\"valid\"} 2") to be yes
    expect text.contains(first_metrics, "goaccess_requests_total{" + "result=\"invalid\"} 1") to be yes
    expect text.contains(first_metrics, "goaccess_bandwidth_bytes_total 200") to be yes
    set truncated to goaccess_core.tailer_refresh(first.tailer, line_one + "\n")
    expect truncated.rebuilt to be yes
    expect truncated.tailer.stats.valid to be 1
    expect truncated.tailer.stats.bandwidth to be 100
    expect truncated.tailer.valid_total to be 2
    expect truncated.tailer.invalid_total to be 1
    expect truncated.tailer.bandwidth_total to be 200
    set second_metrics to goaccess_core.render_prometheus(truncated.tailer.stats, truncated.tailer)
    expect text.contains(second_metrics, "goaccess_requests_total{" + "result=\"valid\"} 2") to be yes
    expect text.contains(second_metrics, "goaccess_requests_total{" + "result=\"invalid\"} 1") to be yes
    expect text.contains(second_metrics, "goaccess_bandwidth_bytes_total 200") to be yes
    set line_three to "3.3.3.3 - - [10/Oct/2000:01:00:02 +0000] \"GET /c HTTP/1.1\" 200 100 \"-\" \"curl/7.68.0\""
    set after to goaccess_core.tailer_refresh(truncated.tailer, line_one + "\n" + line_three + "\n")
    expect after.rebuilt to be no
    expect after.tailer.stats.valid to be 2
    expect after.tailer.valid_total to be 3
    expect after.tailer.bandwidth_total to be 300
end
test "goaccess: tailer tolerates a transiently missing log"
    import goaccess_core
    set log to "tests/fixtures/tmp-" + text.replace(uuid.generate(), "-", "") + "-transient.log"
    set line_one to "1.1.1.1 - - [10/Oct/2000:01:00:00 +0000] \"GET /a HTTP/1.1\" 200 10 \"-\" \"curl/7.68.0\""
    set line_two to "2.2.2.2 - - [10/Oct/2000:01:00:01 +0000] \"GET /b HTTP/1.1\" 200 20 \"-\" \"curl/7.68.0\""
    set line_three to "3.3.3.3 - - [10/Oct/2000:01:00:02 +0000] \"GET /c HTTP/1.1\" 200 30 \"-\" \"curl/7.68.0\""
    try
        files.write(log, line_one + "\n" + line_two + "\n")
        set tailer to goaccess_core.new_tailer("combined", log, nothing)
        set first to goaccess_core.tailer_read(tailer)
        expect first.ok to be yes
        expect first.transient to be no
        expect first.tailer.up to be 1
        expect first.tailer.offset to be 2
        files.delete(log)
        set missing to goaccess_core.tailer_read(first.tailer)
        expect missing.ok to be yes
        expect missing.transient to be yes
        expect missing.tailer.up to be 0
        expect missing.tailer.offset to be 2
        expect missing.tailer.stats.total to be 2
        expect text.contains(missing.message, "not found") to be yes
        files.write(log, line_one + "\n" + line_two + "\n" + line_three + "\n")
        set returned to goaccess_core.tailer_read(missing.tailer)
        expect returned.ok to be yes
        expect returned.transient to be no
        expect returned.tailer.up to be 1
        expect returned.appended to be 1
        expect returned.tailer.offset to be 3
        expect returned.tailer.stats.total to be 3
    finally
        if files.exists(log) then
            files.delete(log)
        end
    end
end
test "goaccess: apply_key treats an empty command as end-of-input quit"
    import goaccess_core
    set state to goaccess_core.apply_key(goaccess_core.initial_state(10), "", 10)
    expect state.running to be no
    set refreshed to goaccess_core.apply_key(goaccess_core.initial_state(10), "r", 10)
    expect refreshed.running to be yes
    expect refreshed.message to be "Refreshed"
end
test "goaccess: parse_args reports unknown options and invalid formats"
    import goaccess_core
    set unknown to goaccess_core.parse_args(["--log", "a.log", "--bogus"])
    expect length(unknown.errors) to be 1
    expect text.contains(unknown.errors[0], "unknown option") to be yes
    expect text.contains(unknown.errors[0], "--bogus") to be yes
    set bad to goaccess_core.parse_args(["--format=banana", "--report"])
    expect length(bad.errors) to be 1
    expect text.contains(bad.errors[0], "invalid --format") to be yes
    set good to goaccess_core.parse_args(["--format", "vhost"])
    expect length(good.errors) to be 0
    set failed to goaccess_core.main(["--bogus"])
    expect failed.ok to be no
end
test "goaccess: run_once returns a failure result for a missing log"
    import goaccess_core
    set missing_log to "tests/fixtures/tmp-" + text.replace(uuid.generate(), "-", "") + "-missing-run.log"
    set options to goaccess_core.parse_args(["--log", missing_log, "--report"])
    set result to goaccess_core.run_once(options)
    expect result.ok to be no
    expect text.contains(result.message, "not found") to be yes
    set main_result to goaccess_core.main(["--log", missing_log, "--report"])
    expect main_result.ok to be no
end
test "goaccess: follow_interval clamps unbounded zero intervals"
    import goaccess_core
    expect goaccess_core.follow_interval({interval: 0, max_refreshes: 0}) to be 1
    expect goaccess_core.follow_interval({interval: 0, max_refreshes: 2}) to be 0
    expect goaccess_core.follow_interval({interval: 3, max_refreshes: 0}) to be 3
end
test "goaccess: CLI rejects missing operands and non-finite numeric values"
    import goaccess_core
    set missing_html to goaccess_core.parse_args(["--log", "a.log", "--html"])
    expect length(missing_html.errors) to be 1
    expect text.contains(missing_html.errors[0], "missing value") to be yes
    expect text.contains(missing_html.errors[0], "--html") to be yes
    set missing_metrics to goaccess_core.parse_args(["--log", "a.log", "--metrics"])
    expect text.contains(missing_metrics.errors[0], "--metrics") to be yes
    set missing_format to goaccess_core.parse_args(["--format"])
    expect text.contains(missing_format.errors[0], "--format") to be yes
    set missing_limit to goaccess_core.parse_args(["--limit"])
    expect text.contains(missing_limit.errors[0], "--limit") to be yes
    set negative_refreshes to goaccess_core.parse_args(["--max-refreshes", "-1"])
    expect length(negative_refreshes.errors) to be 1
    expect text.contains(negative_refreshes.errors[0], "invalid value") to be yes
    expect text.contains(negative_refreshes.errors[0], "--max-refreshes") to be yes
    set nonfinite_interval to goaccess_core.parse_args(["--interval=1e309"])
    expect length(nonfinite_interval.errors) to be 1
    expect text.contains(nonfinite_interval.errors[0], "--interval") to be yes
    set nonfinite_limit to goaccess_core.parse_args(["--limit=nan"])
    expect length(nonfinite_limit.errors) to be 1
    expect text.contains(nonfinite_limit.errors[0], "--limit") to be yes
    set failed_main to goaccess_core.main(["--log", "tests/fixtures/access.log", "--html"])
    expect failed_main.ok to be no
    expect text.contains(failed_main.message, "--html") to be yes
end
test "goaccess: log format mode is validated and common ignores combined tail"
    import goaccess_core
    set combined_like to "1.1.1.1 - - [10/Oct/2000:13:55:36 -0700] \"GET /a HTTP/1.1\" 200 1 \"http://ref.example/x\" \"Mozilla/5.0 Chrome/91.0\""
    set common to goaccess_core.parse_line(combined_like, "common")
    expect common.ok to be yes
    expect common.entry.referrer to be "-"
    expect common.entry.user_agent to be "-"
    set stats to goaccess_core.aggregate_lines([combined_like], "common")
    expect stats.unique_referrers to be 0
    expect stats.unique_user_agents to be 0
    set invalid to goaccess_core.parse_line(combined_like, "banana")
    expect invalid.ok to be no
    expect text.contains(invalid.message, "format") to be yes
    set invalid_stats to goaccess_core.aggregate_lines([combined_like], "banana")
    expect invalid_stats.total to be 0
    expect invalid_stats.invalid to be 1
end
test "goaccess: parser rejects huge numeric byte counts and timestamp fields"
    import goaccess_core
    set prefix to "1.1.1.1 - - [10/Oct/2000:13:55:36 -0700] \"GET / HTTP/1.1\" 200 "
    set huge to goaccess_core.parse_line(prefix + "999999999999999999999999999999 \"-\" \"x\"", "combined")
    expect huge.ok to be no
    expect text.contains(huge.message, "byte") to be yes
    set wide to goaccess_core.parse_line(prefix + "99999999999999999999 \"-\" \"x\"", "combined")
    expect wide.ok to be no
    set huge_status to goaccess_core.parse_line("1.1.1.1 - - [10/Oct/2000:13:55:36 -0700] \"GET / HTTP/1.1\" 999999999999 1 \"-\" \"x\"", "combined")
    expect huge_status.ok to be no
end
test "goaccess: Prometheus labels escape controls and output is bounded"
    import goaccess_core
    set esc to bytes.text([27])
    set bel to bytes.text([7])
    set escaped to goaccess_core.prom_escape_label("a\"b\\c\n" + esc + bel + "d")
    expect text.contains(escaped, "\\\"") to be yes
    expect text.contains(escaped, "\\\\") to be yes
    expect text.contains(escaped, "\\n") to be yes
    expect text.contains(escaped, esc) to be no
    expect text.contains(escaped, bel) to be no
    expect text.contains(escaped, "?") to be yes
    set long_label to goaccess_core.prom_escape_label("x")
    set repeated to ""
    set idx to 0
    while idx < 500
        set repeated to repeated + "abcdef"
        set idx to idx + 1
    end
    set capped to goaccess_core.prom_escape_label(repeated)
    expect length(capped) <= 160 to be yes
    set lines to []
    set host_idx to 0
    while host_idx < 80
        set lines to push(lines, "10.0.0." + to_text(host_idx) + " - - [10/Oct/2000:13:55:36 -0700] \"GET /p" + to_text(host_idx) + " HTTP/1.1\" 200 1 \"-\" \"x\"")
        set host_idx to host_idx + 1
    end
    set stats to goaccess_core.aggregate_lines(lines, "combined")
    set panel_lines to goaccess_core.prom_panel_lines(stats)
    set max_lines to 15 * 50 * 3
    expect length(panel_lines) <= max_lines to be yes
    set hostile_line to "1.1.1.1 - - [10/Oct/2000:13:55:36 -0700] \"GET /a%1b%5b2J HTTP/1.1\" 200 1 \"-\" \"x%07y\""
    set hostile_metrics to goaccess_core.render_prometheus(goaccess_core.aggregate_lines([hostile_line], "combined"), nothing)
    expect text.contains(hostile_metrics, esc) to be no
    expect text.contains(hostile_metrics, bel) to be no
end
test "goaccess: TUI and report sanitize ANSI and control injection"
    import goaccess_core
    set esc to bytes.text([27])
    set bel to bytes.text([7])
    set hostile_line to "1.1.1.1 - - [10/Oct/2000:13:55:36 -0700] \"GET /a%1b%5b99m%07evil HTTP/1.1\" 200 1 \"-\" \"x%1b%07\""
    set stats to goaccess_core.aggregate_lines([hostile_line], "combined")
    set report to goaccess_core.render_report(stats, {limit: 5})
    expect text.contains(report, esc) to be no
    expect text.contains(report, bel) to be no
    expect text.contains(report, "?[99m?") to be yes
    set state to goaccess_core.initial_state(10)
    set state.message to "bad" + esc + "[31m" + bel
    set screen to goaccess_core.render_screen(stats, state)
    expect text.contains(screen, "?[31m?") to be yes
    expect text.contains(screen, bel) to be no
    expect text.contains(screen, "bad?[31m?") to be yes
    set state.panel to "files"
    set file_screen to goaccess_core.render_screen(stats, state)
    expect text.contains(file_screen, "?[99m?") to be yes
    expect text.contains(file_screen, bel) to be no
end
test "goaccess: panel HTML enforces row limits"
    import goaccess_core
    set lines to []
    set idx to 0
    while idx < 6
        set lines to push(lines, "1.1.1.1 - - [10/Oct/2000:13:55:36 -0700] \"GET /p" + to_text(idx) + " HTTP/1.1\" 200 1 \"-\" \"x\"")
        set idx to idx + 1
    end
    set stats to goaccess_core.aggregate_lines(lines, "combined")
    set html to goaccess_core.render_panel_html(stats, "files", 2)
    set cells to text.split(html, "<td class=\"label\">")
    expect length(cells) to be 3
    set zero to goaccess_core.render_panel_html(stats, "files", 0)
    expect text.contains(zero, "No data.") to be no
    expect length(text.split(zero, "<td class=\"label\">")) to be 1
end
test "goaccess: checkpoint rejects cross-field inconsistencies and trailing data"
    import goaccess_core
    set path to "tests/fixtures/tmp-" + text.replace(uuid.generate(), "-", "") + "-malicious.ckpt"
    set empty_hash to goaccess_core.lines_prefix_hash([], 0)
    set base to {version: 1, format: "combined", offset: 0, prefix_hash: empty_hash, valid_total: 0, invalid_total: 0, bandwidth_total: 0, rebuilds: 0, acc: goaccess_core.empty_accumulator(0)}
    set body to json.stringify(base)
    try
    files.write(path, goaccess_core.checkpoint_digest(body) + " " + body + "\n")
    set ok_load to goaccess_core.load_checkpoint(path)
    expect ok_load.ok to be yes
    set bad_format to {version: 1, format: "banana", offset: 0, prefix_hash: empty_hash, valid_total: 0, invalid_total: 0, bandwidth_total: 0, rebuilds: 0, acc: goaccess_core.empty_accumulator(0)}
    set bad_format_body to json.stringify(bad_format)
    files.write(path, goaccess_core.checkpoint_digest(bad_format_body) + " " + bad_format_body + "\n")
    set bad_format_result to goaccess_core.load_checkpoint(path)
    expect bad_format_result.ok to be no
    expect text.contains(bad_format_result.message, "metadata") to be yes
    set bad_offset to {version: 1, format: "combined", offset: 1.5, prefix_hash: empty_hash, valid_total: 0, invalid_total: 0, bandwidth_total: 0, rebuilds: 0, acc: goaccess_core.empty_accumulator(0)}
    set bad_offset_body to json.stringify(bad_offset)
    files.write(path, goaccess_core.checkpoint_digest(bad_offset_body) + " " + bad_offset_body + "\n")
    set bad_offset_result to goaccess_core.load_checkpoint(path)
    expect bad_offset_result.ok to be no
    expect text.contains(bad_offset_result.message, "offset") to be yes
    set bad_acc to goaccess_core.empty_accumulator(0)
    set bad_acc.total to "not-a-number"
    set bad_acc_payload to {version: 1, format: "combined", offset: 0, prefix_hash: empty_hash, valid_total: 0, invalid_total: 0, bandwidth_total: 0, rebuilds: 0, acc: bad_acc}
    set bad_acc_body to json.stringify(bad_acc_payload)
    files.write(path, goaccess_core.checkpoint_digest(bad_acc_body) + " " + bad_acc_body + "\n")
    set bad_acc_result to goaccess_core.load_checkpoint(path)
    expect bad_acc_result.ok to be no
    expect text.contains(bad_acc_result.message, "accumulator") to be yes
    set bad_groups to goaccess_core.empty_accumulator(0)
    set bad_groups.host_groups to {entries: [["h", {key: "h", hits: 1, bandwidth: 1, visitors: [123]}]]}
    set bad_groups_payload to {version: 1, format: "combined", offset: 0, prefix_hash: empty_hash, valid_total: 0, invalid_total: 0, bandwidth_total: 0, rebuilds: 0, acc: bad_groups}
    set bad_groups_body to json.stringify(bad_groups_payload)
    files.write(path, goaccess_core.checkpoint_digest(bad_groups_body) + " " + bad_groups_body + "\n")
    set bad_groups_result to goaccess_core.load_checkpoint(path)
    expect bad_groups_result.ok to be no
    expect text.contains(bad_groups_result.message, "accumulator") to be yes
    files.write(path, goaccess_core.checkpoint_digest(body) + " " + body + "\n{\"x\": 1}\n")
    set trailing to goaccess_core.load_checkpoint(path)
    expect trailing.ok to be no
    expect text.contains(trailing.message, "trailing") to be yes
    set bad_hash to {version: 1, format: "combined", offset: 0, prefix_hash: "not-a-hash", valid_total: 0, invalid_total: 0, bandwidth_total: 0, rebuilds: 0, acc: goaccess_core.empty_accumulator(0)}
    set bad_hash_body to json.stringify(bad_hash)
    files.write(path, goaccess_core.checkpoint_digest(bad_hash_body) + " " + bad_hash_body + "\n")
    set bad_hash_result to goaccess_core.load_checkpoint(path)
    expect bad_hash_result.ok to be no
    expect text.contains(bad_hash_result.message, "metadata") to be yes
    set wrong_consumed to goaccess_core.empty_accumulator(0)
    set wrong_consumed.lines_consumed to 1
    set wrong_consumed_payload to {version: 1, format: "combined", offset: 0, prefix_hash: empty_hash, valid_total: 0, invalid_total: 0, bandwidth_total: 0, rebuilds: 0, acc: wrong_consumed}
    set wrong_consumed_body to json.stringify(wrong_consumed_payload)
    files.write(path, goaccess_core.checkpoint_digest(wrong_consumed_body) + " " + wrong_consumed_body + "\n")
    set wrong_consumed_result to goaccess_core.load_checkpoint(path)
    expect wrong_consumed_result.ok to be no
    expect text.contains(wrong_consumed_result.message, "offset") to be yes
    set wrong_totals to {version: 1, format: "combined", offset: 0, prefix_hash: empty_hash, valid_total: 1, invalid_total: 0, bandwidth_total: 0, rebuilds: 0, acc: goaccess_core.empty_accumulator(0)}
    set wrong_totals_body to json.stringify(wrong_totals)
    files.write(path, goaccess_core.checkpoint_digest(wrong_totals_body) + " " + wrong_totals_body + "\n")
    set wrong_totals_result to goaccess_core.load_checkpoint(path)
    expect wrong_totals_result.ok to be no
    expect text.contains(wrong_totals_result.message, "totals") to be yes
    set wrong_prefix_zero to {version: 1, format: "combined", offset: 0, prefix_hash: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", valid_total: 0, invalid_total: 0, bandwidth_total: 0, rebuilds: 0, acc: goaccess_core.empty_accumulator(0)}
    set wrong_prefix_zero_body to json.stringify(wrong_prefix_zero)
    files.write(path, goaccess_core.checkpoint_digest(wrong_prefix_zero_body) + " " + wrong_prefix_zero_body + "\n")
    set wrong_prefix_zero_result to goaccess_core.load_checkpoint(path)
    expect wrong_prefix_zero_result.ok to be no
    expect text.contains(wrong_prefix_zero_result.message, "prefix") to be yes
    set one_line_acc to goaccess_core.empty_accumulator(0)
    set one_line_acc.lines_consumed to 1
    set wrong_prefix_one to {version: 1, format: "combined", offset: 1, prefix_hash: empty_hash, valid_total: 0, invalid_total: 0, bandwidth_total: 0, rebuilds: 0, acc: one_line_acc}
    set wrong_prefix_one_body to json.stringify(wrong_prefix_one)
    files.write(path, goaccess_core.checkpoint_digest(wrong_prefix_one_body) + " " + wrong_prefix_one_body + "\n")
    set wrong_prefix_one_result to goaccess_core.load_checkpoint(path)
    expect wrong_prefix_one_result.ok to be no
    expect text.contains(wrong_prefix_one_result.message, "prefix") to be yes
    set duplicate_json to "{\"version\": 1, \"version\": 1}"
    files.write(path, goaccess_core.checkpoint_digest(duplicate_json) + " " + duplicate_json + "\n")
    set duplicate_result to goaccess_core.load_checkpoint(path)
    expect duplicate_result.ok to be no
    expect text.contains(duplicate_result.message, "duplicate") to be yes
    finally
        if files.exists(path) then
            files.delete(path)
        end
    end
end
test "goaccess: checkpoint writes use unique temp files and reject symlink targets"
    import goaccess_core
    set checkpoint to "tests/fixtures/tmp-" + text.replace(uuid.generate(), "-", "") + "-secure.ckpt"
    set legacy_temp to checkpoint + ".tmp"
    try
        set tailer to goaccess_core.new_tailer("combined", "tests/fixtures/access.log", checkpoint)
        set refreshed to goaccess_core.tailer_refresh(tailer, files.read("tests/fixtures/access.log"))
        files.write(legacy_temp, "sentinel")
        set saved to goaccess_core.save_checkpoint(checkpoint, refreshed.tailer)
        expect saved.ok to be yes
        expect files.read(legacy_temp) to be "sentinel"
        expect files.exists(checkpoint) to be yes
        set loaded to goaccess_core.load_checkpoint(checkpoint)
        expect loaded.ok to be yes
        set symlink_path to "tests/fixtures/symlink-entry"
        set symlink_load to goaccess_core.load_checkpoint(symlink_path)
        expect symlink_load.ok to be no
        expect text.contains(symlink_load.message, "symbolic link") to be yes
        set symlink_save to goaccess_core.save_checkpoint(symlink_path, refreshed.tailer)
        expect symlink_save.ok to be no
        expect text.contains(symlink_save.message, "regular file") to be yes
        set log_symlink to goaccess_core.read_log_lines(symlink_path)
        expect log_symlink.ok to be no
        expect text.contains(log_symlink.message, "regular file") to be yes
        set dir_symlink_path to "tests/fixtures/symlink-dir/access.log"
        expect files.exists(dir_symlink_path) to be yes
        set dir_symlink_load to goaccess_core.load_checkpoint(dir_symlink_path)
        expect dir_symlink_load.ok to be no
        expect text.contains(dir_symlink_load.message, "symbolic link") to be yes
        set dir_symlink_log to goaccess_core.read_log_lines(dir_symlink_path)
        expect dir_symlink_log.ok to be no
        expect text.contains(dir_symlink_log.message, "regular file") to be yes
    finally
        if files.exists(legacy_temp) then
            files.delete(legacy_temp)
        end
        if files.exists(checkpoint) then
            files.delete(checkpoint)
        end
        if files.exists(checkpoint + ".lock") then
            files.delete(checkpoint + ".lock")
        end
    end
end
test "goaccess: write and mode failures propagate through run_follow and run_server"
    import goaccess_core
    set suffix to text.replace(uuid.generate(), "-", "")
    set bad_html to "/nonexistent-dir-app-goaccess/out.html"
    set fail_ckpt_html to "tests/fixtures/tmp-" + suffix + "-fail-html.ckpt"
    set fail_ckpt_metrics to "tests/fixtures/tmp-" + suffix + "-fail-metrics.ckpt"
    set serve_out to "tests/fixtures/tmp-" + suffix + "-serve-metrics.html"
    try
        set follow_html to {log: "tests/fixtures/access.log", format: "combined", checkpoint: fail_ckpt_html, html: bad_html, out: nothing, metrics: nothing, max_refreshes: 1, interval: 0, limit: 5}
        set follow_html_result to goaccess_core.run_follow(follow_html)
        expect follow_html_result.ok to be no
        expect text.contains(follow_html_result.message, "cannot write") to be yes
        set bad_metrics to "/nonexistent-dir-app-goaccess/metrics.prom"
        set follow_metrics to {log: "tests/fixtures/access.log", format: "combined", checkpoint: fail_ckpt_metrics, html: nothing, out: nothing, metrics: bad_metrics, max_refreshes: 1, interval: 0, limit: 5}
        set follow_metrics_result to goaccess_core.run_follow(follow_metrics)
        expect follow_metrics_result.ok to be no
        expect text.contains(follow_metrics_result.message, "cannot write") to be yes
        set follow_checkpoint to {log: "tests/fixtures/access.log", format: "combined", checkpoint: "/nonexistent-dir-app-goaccess/state.ckpt", html: nothing, out: nothing, metrics: nothing, max_refreshes: 1, interval: 0, limit: 5}
        set follow_checkpoint_result to goaccess_core.run_follow(follow_checkpoint)
        expect follow_checkpoint_result.ok to be no
        expect text.contains(follow_checkpoint_result.message, "checkpoint") to be yes
        set serve_missing to goaccess_core.main(["--serve", "--log", "tests/fixtures/no-such-serve-" + suffix + ".log", "--out", "tests/fixtures/tmp-" + suffix + "-serve.html"])
        expect serve_missing.ok to be no
        set serve_options to goaccess_core.parse_args(["--serve", "--log", "tests/fixtures/access.log", "--out", bad_html])
        set serve_result to goaccess_core.run_server(serve_options)
        expect serve_result.ok to be no
        expect text.contains(serve_result.message, "cannot write") to be yes
        set serve_metrics_options to goaccess_core.parse_args(["--serve", "--log", "tests/fixtures/access.log", "--out", serve_out, "--metrics", bad_metrics])
        set serve_metrics_result to goaccess_core.run_server(serve_metrics_options)
        expect serve_metrics_result.ok to be no
        expect text.contains(serve_metrics_result.message, "cannot write") to be yes
        set tui_options to {log: "tests/fixtures/access.log", format: "combined", checkpoint: nothing, html: nothing, out: nothing, metrics: bad_metrics, interval: 0, page_size: 5, limit: 5}
        set tui_result to goaccess_core.run_tui(tui_options)
        expect tui_result.ok to be no
        expect text.contains(tui_result.message, "cannot write") to be yes
    finally
        for each tmp_file in [fail_ckpt_html, fail_ckpt_metrics, serve_out, "tests/fixtures/access.log.goaccess.ckpt"]
            if files.exists(tmp_file) then
                files.delete(tmp_file)
            end
        end
    end
end
test "goaccess: main propagates run_once write failures"
    import goaccess_core
    set result to goaccess_core.main(["--log", "tests/fixtures/access.log", "--html", "/nonexistent-dir-app-goaccess/out.html"])
    expect result.ok to be no
    expect text.contains(result.message, "cannot write") to be yes
    set metrics_result to goaccess_core.main(["--log", "tests/fixtures/access.log", "--metrics", "/nonexistent-dir-app-goaccess/metrics.prom"])
    expect metrics_result.ok to be no
    expect text.contains(metrics_result.message, "cannot write") to be yes
end
test "goaccess: special files are rejected for logs checkpoints and outputs"
    import goaccess_core
    set zero_read to goaccess_core.read_log_lines("/dev/zero")
    expect zero_read.ok to be no
    expect text.contains(zero_read.message, "regular file") to be yes
    set null_read to goaccess_core.read_log_lines("/dev/null")
    expect null_read.ok to be no
    expect text.contains(null_read.message, "regular file") to be yes
    set dir_read to goaccess_core.read_log_lines("tests/fixtures")
    expect dir_read.ok to be no
    expect text.contains(dir_read.message, "regular file") to be yes
    set zero_tailer to goaccess_core.new_tailer("combined", "/dev/zero", nothing)
    set zero_text to goaccess_core.tailer_text(zero_tailer)
    expect zero_text.ok to be no
    expect text.contains(zero_text.message, "regular file") to be yes
    set zero_read_result to goaccess_core.tailer_read(zero_tailer)
    expect zero_read_result.ok to be no
    expect text.contains(zero_read_result.message, "regular file") to be yes
    set zero_checkpoint to goaccess_core.load_checkpoint("/dev/zero")
    expect zero_checkpoint.ok to be no
    expect text.contains(zero_checkpoint.message, "regular file") to be yes
    set read to goaccess_core.read_log_lines("tests/fixtures/access.log")
    set stats to goaccess_core.aggregate_lines(read.lines, "combined")
    set tailer to goaccess_core.new_tailer("combined", "tests/fixtures/access.log", nothing)
    set refreshed to goaccess_core.tailer_refresh(tailer, files.read("tests/fixtures/access.log"))
    set null_save to goaccess_core.save_checkpoint("/dev/null", refreshed.tailer)
    expect null_save.ok to be no
    expect text.contains(null_save.message, "regular file") to be yes
    set null_html to goaccess_core.write_html("/dev/null", stats, {limit: 5})
    expect null_html.ok to be no
    expect text.contains(null_html.message, "regular file") to be yes
    set symlink_html to goaccess_core.write_html("tests/fixtures/symlink-entry", stats, {limit: 5})
    expect symlink_html.ok to be no
    expect text.contains(symlink_html.message, "symbolic link") to be yes
end
test "goaccess: indexed list helpers deduplicate and cap entries"
    import goaccess_core
    set indexes to collections.defaultdict(no)
    set first to goaccess_core.indexed_list_add([], indexes, "v", "a", 3)
    expect length(first.values) to be 1
    expect goaccess_core.map_get(first.indexes, goaccess_core.index_key("v", "a", "")) to be yes
    set duplicate to goaccess_core.indexed_list_add(first.values, first.indexes, "v", "a", 3)
    expect length(duplicate.values) to be 1
    set second to goaccess_core.indexed_list_add(duplicate.values, duplicate.indexes, "v", "b", 3)
    expect length(second.values) to be 2
    set third to goaccess_core.indexed_list_add(second.values, second.indexes, "v", "c", 3)
    expect length(third.values) to be 3
    set capped to goaccess_core.indexed_list_add(third.values, third.indexes, "v", "d", 3)
    expect length(capped.values) to be 3
    set groups to collections.defaultdict(nothing)
    set group_indexes to collections.defaultdict(no)
    set visit_one to goaccess_core.group_visit_indexed(groups, "key", 10, "visitor-a", group_indexes, "host")
    set visit_two to goaccess_core.group_visit_indexed(visit_one.groups, "key", 10, "visitor-a", visit_one.indexes, "host")
    expect goaccess_core.map_get(visit_two.groups, "key").hits to be 2
    expect length(goaccess_core.map_get(visit_two.groups, "key").visitors) to be 1
    set visit_three to goaccess_core.group_visit_indexed(visit_two.groups, "key", 10, "visitor-b", visit_two.indexes, "host")
    expect length(goaccess_core.map_get(visit_three.groups, "key").visitors) to be 2
    expect goaccess_core.unique_text_list_valid(["a", "a"], 10) to be no
    expect goaccess_core.unique_text_list_valid(["a", "b"], 10) to be yes
end
test "goaccess: render output bounds truncate oversized panels and writes"
    import goaccess_core
    set long_label to ""
    set part_index to 0
    while part_index < 64
        set long_label to long_label + "abcdefghijklmnopqrstuvwxyz0123456789"
        set part_index to part_index + 1
    end
    set stats to goaccess_core.empty_stats(0)
    set rows to []
    set row_index to 0
    while row_index < 200
        set rows to push(rows, {label: long_label + to_text(row_index), key: to_text(row_index), hits: 1, visitors: 1, bandwidth: 1})
        set row_index to row_index + 1
    end
    set stats.files to rows
    set panel to goaccess_core.render_panel_html_bounded(stats, "files", 200, 1200)
    expect length(bytes.from_text(panel)) <= 1200 to be yes
    expect text.contains(panel, "Output truncated.") to be yes
    set bounded to goaccess_core.bounded_lines_add([], 0, long_label, 100)
    expect bounded.added to be no
    set output to "tests/fixtures/tmp-" + text.replace(uuid.generate(), "-", "") + "-oversized.html"
    try
        set wrote to goaccess_core.write_text_atomic_limited(output, long_label, "", 100, "HTML dashboard")
        expect wrote.ok to be no
        expect text.contains(wrote.message, "too large") to be yes
        expect files.exists(output) to be no
    finally
        if files.exists(output) then
            files.delete(output)
        end
    end
end
test "goaccess: state and formatting helpers reject invalid and unbounded inputs"
    import goaccess_core
    expect goaccess_core.initial_state(nothing).page_size to be 15
    expect goaccess_core.initial_state("nan").page_size to be 15
    expect goaccess_core.initial_state(-5).page_size to be 15
    expect goaccess_core.initial_state(1e300).page_size to be 1000000
    expect goaccess_core.format_decimal(1, 1e9) to be "1"
    expect goaccess_core.format_decimal(1, 1e300) to be "1"
    expect goaccess_core.format_decimal("bad", 2) to be "0"
    expect goaccess_core.format_decimal(1, "bad") to be "1"
    set state to {panel: "files", selected: "bad", offset: nothing, page_size: 1e300, sort_field: "hits", sort_desc: yes, show_help: no, paused: no, running: yes, message: ""}
    set bounded to goaccess_core.keep_visible(state, 10)
    expect bounded.selected to be 0
    expect bounded.offset to be 0
    expect bounded.page_size to be 1000000
    set tiny_page to {panel: "files", selected: 5, offset: 0, page_size: "bad", sort_field: "hits", sort_desc: yes, show_help: no, paused: no, running: yes, message: ""}
    set bounded_tiny to goaccess_core.keep_visible(tiny_page, 10)
    expect bounded_tiny.selected to be 5
    expect bounded_tiny.page_size to be 15
    expect bounded_tiny.offset to be 0
end
test "goaccess: tailer signature catches middle rewrites and checkpoint lifetime survives rebuild"
    import goaccess_core
    set suffix to text.replace(uuid.generate(), "-", "")
    set log to "tests/fixtures/tmp-" + suffix + "-middle.log"
    set checkpoint to "tests/fixtures/tmp-" + suffix + "-middle.ckpt"
    try
        set lines to []
        set line_index to 0
        while line_index < 100
            set lines to push(lines, "10.0.0." + to_text(line_index) + " - - [10/Oct/2000:13:55:36 -0700] \"GET /p" + to_text(line_index) + " HTTP/1.1\" 200 1 \"-\" \"x\"")
            set line_index to line_index + 1
        end
        set first_text to text.join(lines, "\n") + "\n"
        set tailer to goaccess_core.new_tailer("combined", log, checkpoint)
        set first to goaccess_core.tailer_refresh(tailer, first_text)
        expect first.tailer.offset to be 100
        // Line index 2 is deliberately not one of the 64 sampled prefix
        // positions; the full prefix hash must still detect the rewrite.
        set changed_lines to goaccess_core.list_set(lines, 2, "10.0.0.99 - - [10/10/2000:13:55:36 -0700] \"GET /changed HTTP/1.1\" 200 1 \"-\" \"x\"")
        set changed_text to text.join(changed_lines, "\n") + "\n"
        set rewritten to goaccess_core.tailer_refresh(first.tailer, changed_text)
        expect rewritten.rebuilt to be yes
        expect rewritten.tailer.offset to be 100
        expect rewritten.tailer.stats.total to be 99
        files.write(log, text.join(lines, "\n") + "\n")
        set full to goaccess_core.tailer_refresh(goaccess_core.new_tailer("combined", log, checkpoint), files.read(log))
        set truncated to goaccess_core.tailer_refresh(full.tailer, lines[0] + "\n")
        expect truncated.rebuilt to be yes
        expect truncated.tailer.acc.valid to be 1
        expect truncated.tailer.valid_total to be 100
        set saved to goaccess_core.save_checkpoint(checkpoint, truncated.tailer)
        expect saved.ok to be yes
        set loaded to goaccess_core.load_checkpoint(checkpoint)
        expect loaded.ok to be yes
        expect loaded.state.rebuilds to be 1
        expect loaded.state.acc.valid to be 1
        expect loaded.state.valid_total to be 100
    finally
        if files.exists(log) then
            files.delete(log)
        end
        if files.exists(checkpoint) then
            files.delete(checkpoint)
        end
    end
end

test "goaccess: char_codepoint and utf8_sanitize_bytes reject malformed sequences"
    import goaccess_core
    expect goaccess_core.char_codepoint("A") to be 65
    expect goaccess_core.char_codepoint("é") to be 233
    expect goaccess_core.char_codepoint("€") to be 8364
    expect goaccess_core.char_codepoint("😀") to be 128512
    expect goaccess_core.char_codepoint("") to be 0
    expect goaccess_core.char_codepoint(nothing) to be 65533
    expect goaccess_core.char_codepoint(65) to be 65533
    expect goaccess_core.char_codepoint("AB") to be 65533
    expect goaccess_core.utf8_sanitize_bytes(nothing) to be ""
    expect goaccess_core.utf8_sanitize_bytes("not-a-list") to be ""
    expect goaccess_core.utf8_sanitize_bytes([65, 195, 169]) to be "Aé"
    expect goaccess_core.utf8_sanitize_bytes([240, 159, 152, 128]) to be "😀"
    // Overlong, truncated, surrogate, out-of-range, and non-byte entries.
    expect goaccess_core.utf8_sanitize_bytes([192, 128]) to be "??"
    expect goaccess_core.utf8_sanitize_bytes([224, 128, 128]) to be "???"
    expect goaccess_core.utf8_sanitize_bytes([237, 160, 128]) to be "???"
    expect goaccess_core.utf8_sanitize_bytes([244, 144, 128, 128]) to be "????"
    expect goaccess_core.utf8_sanitize_bytes([226, 130]) to be "??"
    expect goaccess_core.utf8_sanitize_bytes([255, 65]) to be "?A"
    expect goaccess_core.utf8_sanitize_bytes([65, "x", 1.5, -1, 256, nothing]) to be "A?????"
    expect goaccess_core.utf8_sanitize_bytes([226, "x", 130]) to be "???"
    set sanitized_bad to goaccess_core.utf8_sanitize_bytes([240, 128, 128, 128, 65])
    expect length(bytes.from_text(sanitized_bad)) > 0 to be yes
    set decoded_ok to yes
    try
        set ignored_text to bytes.text(bytes.from_text(sanitized_bad))
    catch error of Error decode_problem
        set decoded_ok to no
    end
    expect decoded_ok to be yes
end
test "goaccess: apply_key validates counts before end selection"
    import goaccess_core
    set state to goaccess_core.initial_state(5)
    set end_nothing to goaccess_core.apply_key(state, "end", nothing)
    expect end_nothing.selected to be 0
    set end_string to goaccess_core.apply_key(state, "end", "not-a-number")
    expect end_string.selected to be 0
    set end_negative to goaccess_core.apply_key(state, "end", -5)
    expect end_negative.selected to be 0
    set end_zero to goaccess_core.apply_key(state, "end", 0)
    expect end_zero.selected to be 0
    set end_float to goaccess_core.apply_key(state, "end", 10.9)
    expect end_float.selected to be 9
    set end_valid to goaccess_core.apply_key(state, "end", 10)
    expect end_valid.selected to be 9
    set end_huge to goaccess_core.apply_key(state, "end", 1e300)
    expect end_huge.selected to be 9007199254740990
    set down_nothing to goaccess_core.apply_key(state, "down", nothing)
    expect down_nothing.selected to be 0
    set down_valid to goaccess_core.apply_key(state, "down", 10)
    expect down_valid.selected to be 1
end
test "goaccess: parse_args rejects non-text and unsafe path operands safely"
    import goaccess_core
    set weird_values to [5, ["x"], {a: 1}, yes, nothing, 1.5]
    for each weird in weird_values
        set o_format to goaccess_core.parse_args(["--format", weird])
        expect length(o_format.errors) > 0 to be yes
        expect o_format.format to be "combined"
        set o_log to goaccess_core.parse_args(["--log", weird])
        expect length(o_log.errors) > 0 to be yes
        expect o_log.log is nothing to be yes
        set o_html to goaccess_core.parse_args(["--html", weird])
        expect length(o_html.errors) > 0 to be yes
        expect o_html.html is nothing to be yes
        set o_out to goaccess_core.parse_args(["--out", weird])
        expect length(o_out.errors) > 0 to be yes
        expect o_out.out is nothing to be yes
        set o_ckpt to goaccess_core.parse_args(["--checkpoint", weird])
        expect length(o_ckpt.errors) > 0 to be yes
        expect o_ckpt.checkpoint is nothing to be yes
        set o_metrics to goaccess_core.parse_args(["--metrics", weird])
        expect length(o_metrics.errors) > 0 to be yes
        expect o_metrics.metrics is nothing to be yes
        set o_interval to goaccess_core.parse_args(["--interval", weird])
        expect length(o_interval.errors) > 0 to be yes
        expect o_interval.interval to be 1
    end
    set o_blank to goaccess_core.parse_args(["--format=   ", "--html=", "--out=", "--checkpoint=", "--metrics="])
    expect length(o_blank.errors) to be 5
    set nul to bytes.text([0])
    set bad_paths to ["a" + bytes.text([10]) + "b", "a" + bytes.text([13]) + "b", "a" + nul + "b"]
    for each bad_path in bad_paths
        set o_bad_log to goaccess_core.parse_args(["--log", bad_path])
        expect text.contains(o_bad_log.errors[0], "--log") to be yes
        expect o_bad_log.log is nothing to be yes
        set o_bad_html to goaccess_core.parse_args(["--html=" + bad_path])
        expect text.contains(o_bad_html.errors[0], "--html") to be yes
        expect o_bad_html.html is nothing to be yes
        set o_bad_ckpt to goaccess_core.parse_args(["--checkpoint", bad_path])
        expect text.contains(o_bad_ckpt.errors[0], "--checkpoint") to be yes
        expect o_bad_ckpt.checkpoint is nothing to be yes
    end
    set o_nonlist to goaccess_core.parse_args(nothing)
    expect length(o_nonlist.errors) to be 1
    set o_valid to goaccess_core.parse_args(["--format", "VHOST", "--html", "out.html", "--checkpoint", "state.ckpt"])
    expect o_valid.format to be "vhost"
    expect o_valid.html to be "out.html"
    expect o_valid.checkpoint to be "state.ckpt"
end
test "goaccess: path_text_safe rejects CR LF and NUL"
    import goaccess_core
    expect goaccess_core.path_text_safe("ok/path.log") to be "ok/path.log"
    expect goaccess_core.path_text_safe("bad\npath") to be ""
    expect goaccess_core.path_text_safe("bad\rpath") to be ""
    expect goaccess_core.path_text_safe("bad" + bytes.text([0]) + "path") to be ""
    expect goaccess_core.path_text_safe(nothing) to be ""
    expect goaccess_core.path_text_safe("") to be ""
end
test "goaccess: prom_value preserves large finite gauges and escapes labels safely"
    import goaccess_core
    set huge to goaccess_core.prom_value(1e308)
    expect huge is not "0" to be yes
    expect length(huge) > 100 to be yes
    set huge2 to goaccess_core.prom_value(1e307)
    expect huge2 is not "0" to be yes
    set neg_huge to goaccess_core.prom_value(-1e308)
    expect text.starts_with(neg_huge, "-") to be yes
    expect goaccess_core.prom_value(1e302) is not "0" to be yes
    expect goaccess_core.prom_value(nothing) to be "0"
    expect goaccess_core.prom_value("bad") to be "0"
    set quote to bytes.text([34])
    set slash to bytes.text([92])
    set many_quotes to ""
    set idx to 0
    while idx < 160
        set many_quotes to many_quotes + quote
        set idx to idx + 1
    end
    set escaped_quotes to goaccess_core.prom_escape_label(many_quotes)
    expect length(bytes.from_text(escaped_quotes)) <= 160 to be yes
    expect text.ends_with(escaped_quotes, slash) to be no
    set many_slashes to ""
    set idx to 0
    while idx < 160
        set many_slashes to many_slashes + slash
        set idx to idx + 1
    end
    set escaped_slashes to goaccess_core.prom_escape_label(many_slashes)
    expect length(bytes.from_text(escaped_slashes)) <= 160 to be yes
    expect text.ends_with(escaped_slashes, slash) to be no
    set base to ""
    set idx to 0
    while idx < 40
        set base to base + "abcdefghij"
        set idx to idx + 1
    end
    set first_long to goaccess_core.prom_escape_label(base + "a")
    set second_long to goaccess_core.prom_escape_label(base + "b")
    expect first_long is not second_long to be yes
    expect length(bytes.from_text(first_long)) <= 160 to be yes
    expect length(bytes.from_text(second_long)) <= 160 to be yes
    expect goaccess_core.prom_escape_label(base + "a") to be first_long
    expect goaccess_core.prom_labels([]) to be ""
    expect goaccess_core.prom_labels(["bad"]) to be ""
    expect goaccess_core.prom_labels([["only-name"]]) to be ""
    set label_sample to goaccess_core.prom_labels([[5, "v"]])
    expect text.contains(label_sample, "5=") to be yes
    expect text.contains(label_sample, "v") to be yes
    expect is_text(label_sample) to be yes
    set bad_label to goaccess_core.prom_escape_label(["x"])
    expect is_text(bad_label) to be yes
end
test "goaccess: render inputs are normalized against malformed stats"
    import goaccess_core
    set esc to bytes.text([27])
    set hostile_stats to {total: "bad", valid: 1e308, invalid: -4, bandwidth: nothing, generated_at: "g" + esc + "x", first_date: "f" + esc, last_date: 5, errors: ["e" + esc, 7, ["nested"]], hosts: [{label: "h" + esc + "z", hits: "bad", visitors: nothing, bandwidth: -2}, "not-a-row"], files: "not-a-list", status_codes: [{label: 200, hits: 1e308, visitors: 1, bandwidth: 1}]}
    set report to goaccess_core.render_report(hostile_stats, {limit: 5})
    expect text.contains(report, esc) to be no
    expect text.contains(report, "GOACCESS") to be yes
    set html to goaccess_core.render_html(hostile_stats, {limit: 5, interval: "bad"})
    expect text.contains(html, esc) to be no
    expect text.contains(html, "<!DOCTYPE html>") to be yes
    set prom to goaccess_core.render_prometheus(hostile_stats, nothing)
    expect text.contains(prom, esc) to be no
    expect text.contains(prom, "goaccess_info") to be yes
    set panel to goaccess_core.render_panel_html(hostile_stats, "status_codes", 5)
    expect text.contains(panel, esc) to be no
    set screen to goaccess_core.render_screen(hostile_stats, {panel: "files", selected: "bad", offset: nothing, page_size: 1e300, sort_field: "bogus", sort_desc: yes, show_help: no, paused: no, running: yes, message: "m" + esc})
    expect text.contains(screen, "m" + esc) to be no
    expect text.contains(screen, "g" + esc) to be no
    expect text.contains(screen, "GOACCESS") to be yes
    expect text.contains(goaccess_core.render_report(nothing, nothing), "GOACCESS") to be yes
    expect text.contains(goaccess_core.render_html(nothing, nothing), "<!DOCTYPE html>") to be yes
    expect text.contains(goaccess_core.render_prometheus(nothing, nothing), "goaccess_info") to be yes
    expect is_text(goaccess_core.render_panel_html_bounded(nothing, "files", 5, 200000)) to be yes
end
test "goaccess: CRLF and NUL log inputs sanitize safely"
    import goaccess_core
    import files
    set line to "1.1.1.1 - - [10/Oct/2000:13:55:36 -0700] \"GET /a HTTP/1.1\" 200 5 \"-\" \"agent\""
    set crlf to goaccess_core.parse_line(line + "\r", "combined")
    expect crlf.ok to be yes
    expect crlf.entry.path to be "/a"
    set nul to bytes.text([0])
    set esc to bytes.text([27])
    set hostile to "2.2.2.2 - - [10/Oct/2000:13:55:37 -0700] \"GET /b" + nul + "%1b%5b31m HTTP/1.1\" 404 7 \"http://ref" + nul + ".example/x\" \"ag" + nul + "ent\""
    set parsed to goaccess_core.parse_line(hostile, "combined")
    expect parsed.ok to be yes
    expect text.contains(parsed.entry.path, nul) to be no
    expect text.contains(parsed.entry.path, "?") to be yes
    expect text.contains(parsed.entry.path, esc) to be no
    expect text.contains(parsed.entry.user_agent, nul) to be no
    expect text.contains(parsed.entry.referrer, nul) to be no
    set suffix to text.replace(uuid.generate(), "-", "")
    set log to "tests/fixtures/tmp-" + suffix + "-crlf-nul.log"
    set out to "tests/fixtures/tmp-" + suffix + "-crlf-nul.html"
    try
        files.write(log, line + "\r\n" + hostile + "\r\n\r\n")
        set loaded to goaccess_core.read_log_lines(log)
        expect loaded.ok to be yes
        expect length(loaded.lines) to be 3
        set result to goaccess_core.read_and_aggregate({log: log, format: "combined"})
        expect result.ok to be yes
        expect result.stats.total to be 2
        expect result.stats.valid to be 2
        expect result.stats.invalid to be 0
        expect result.stats.bandwidth to be 12
        expect result.stats.unique_hosts to be 2
        set report to goaccess_core.render_report(result.stats, {limit: 5})
        set html to goaccess_core.render_html(result.stats, {limit: 5})
        set metrics to goaccess_core.render_prometheus(result.stats, nothing)
        for each rendered in [report, html, metrics]
            expect text.contains(rendered, nul) to be no
            expect text.contains(rendered, esc) to be no
        end
        set wrote to goaccess_core.write_html(out, result.stats, {limit: 5})
        expect wrote.ok to be yes
        set written_html to files.read(out)
        expect text.contains(written_html, nul) to be no
        expect text.contains(written_html, esc) to be no
    finally
        if files.exists(out) then
            files.delete(out)
        end
        if files.exists(log) then
            files.delete(log)
        end
    end
end
test "goaccess: log line counting matches tailer across trailing blank lines"
    import goaccess_core
    import files
    set line_one to "1.1.1.1 - - [10/Oct/2000:01:00:00 +0000] \"GET /a HTTP/1.1\" 200 10 \"-\" \"curl/7.68.0\""
    set line_two to "2.2.2.2 - - [10/Oct/2000:01:00:01 +0000] \"GET /b HTTP/1.1\" 200 20 \"-\" \"curl/7.68.0\""
    set cases to ["", line_one + "\n", line_one + "\n\n", line_one + "\n" + line_two + "\n\n\n", line_one + "\r\n" + line_two + "\r\n\r\n"]
    set case_index to 0
    for each content in cases
        set path to "tests/fixtures/tmp-" + text.replace(uuid.generate(), "-", "") + "-lines-" + to_text(case_index) + ".log"
        try
            files.write(path, content)
            set loaded to goaccess_core.read_log_lines(path)
            expect loaded.ok to be yes
            set expected_lines to goaccess_core.complete_lines(content)
            expect length(loaded.lines) to be length(expected_lines)
            set acc to goaccess_core.empty_accumulator(0)
            for each log_line in loaded.lines
                set acc to goaccess_core.accumulate_line(acc, log_line, "combined")
            end
            set tailer to goaccess_core.new_tailer("combined", path, nothing)
            set refreshed to goaccess_core.tailer_refresh(tailer, content)
            expect acc.lines_consumed to be length(expected_lines)
            expect refreshed.tailer.acc.lines_consumed to be length(expected_lines)
            expect refreshed.tailer.offset to be length(expected_lines)
            expect refreshed.appended to be length(expected_lines)
            expect refreshed.tailer.stats.valid to be acc.valid
            expect refreshed.tailer.stats.total to be acc.total
        finally
            if files.exists(path) then
                files.delete(path)
            end
        end
        set case_index to case_index + 1
    end
    set append_path to "tests/fixtures/tmp-" + text.replace(uuid.generate(), "-", "") + "-lines-append.log"
    try
        files.write(append_path, line_one + "\n\n")
        set first_tailer to goaccess_core.new_tailer("combined", append_path, nothing)
        set first to goaccess_core.tailer_refresh(first_tailer, line_one + "\n\n")
        expect first.tailer.offset to be 2
        expect first.tailer.acc.lines_consumed to be 2
        files.append(append_path, line_two + "\n")
        set second to goaccess_core.tailer_read(first.tailer)
        expect second.ok to be yes
        expect second.appended to be 1
        expect second.tailer.offset to be 3
        expect second.tailer.acc.lines_consumed to be 3
        expect second.tailer.stats.valid to be 2
    finally
        if files.exists(append_path) then
            files.delete(append_path)
        end
    end
end
test "goaccess: checkpoint counters HMAC and permissions are crash safe"
    import goaccess_core
    import files
    import path
    expect goaccess_core.hmac_sha256("key", "The quick brown fox jumps over the lazy dog") to be "f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8"
    set suffix to text.replace(uuid.generate(), "-", "")
    set log to "tests/fixtures/tmp-" + suffix + "-counters.log"
    set checkpoint to "tests/fixtures/tmp-" + suffix + "-counters.ckpt"
    set legacy_path to "tests/fixtures/tmp-" + suffix + "-legacy.ckpt"
    set perm_path to "tests/fixtures/tmp-" + suffix + "-perm.ckpt"
    set ro_path to "tests/fixtures/tmp-" + suffix + "-readonly.ckpt"
    set extra_line to "4.4.4.4 - - [12/Oct/2000:01:00:00 +0000] \"GET /z HTTP/1.1\" 200 30 \"-\" \"curl/7.68.0\""
    try
        set base to files.read("tests/fixtures/access.log")
        files.write(log, base)
        set tailer to goaccess_core.new_tailer("combined", log, checkpoint)
        set first_read to goaccess_core.tailer_read(tailer)
        expect first_read.ok to be yes
        expect first_read.tailer.appended to be 6
        set save_one to goaccess_core.tailer_checkpoint(first_read.tailer)
        expect save_one.ok to be yes
        expect save_one.tailer.checkpoint_saves to be 1
        expect save_one.tailer.checkpoint_errors to be 0
        set loaded_one to goaccess_core.load_checkpoint(checkpoint)
        expect loaded_one.ok to be yes
        expect loaded_one.state.appended to be 6
        expect loaded_one.state.checkpoint_saves to be 1
        expect loaded_one.state.checkpoint_errors to be 0
        set opened to goaccess_core.open_tailer(log, "combined", checkpoint)
        expect opened.resumed to be yes
        expect opened.tailer.appended to be 6
        expect opened.tailer.checkpoint_saves to be 1
        expect opened.tailer.checkpoint_errors to be 0
        files.append(log, extra_line + "\n")
        set second_read to goaccess_core.tailer_read(opened.tailer)
        expect second_read.appended to be 1
        set save_two to goaccess_core.tailer_checkpoint(second_read.tailer)
        expect save_two.ok to be yes
        expect save_two.tailer.checkpoint_saves to be 2
        set loaded_two to goaccess_core.load_checkpoint(checkpoint)
        expect loaded_two.ok to be yes
        expect loaded_two.state.appended to be 7
        expect loaded_two.state.checkpoint_saves to be 2
        set with_errors to save_two.tailer
        set with_errors.checkpoint_errors to 3
        set saved_errors to goaccess_core.save_checkpoint(checkpoint, with_errors)
        expect saved_errors.ok to be yes
        set error_opened to goaccess_core.open_tailer(log, "combined", checkpoint)
        expect error_opened.resumed to be yes
        expect error_opened.tailer.checkpoint_errors to be 3
        set bad_tailer to error_opened.tailer
        set bad_tailer.checkpoint_path to "/nonexistent-dir-app-goaccess/counters.ckpt"
        set fail_one to goaccess_core.tailer_checkpoint(bad_tailer)
        expect fail_one.ok to be no
        expect fail_one.tailer.checkpoint_errors to be 4
        expect fail_one.tailer.checkpoint_saves to be 2
        set fail_two to goaccess_core.tailer_checkpoint(fail_one.tailer)
        expect fail_two.ok to be no
        expect fail_two.tailer.checkpoint_errors to be 5
        expect fail_two.tailer.checkpoint_saves to be 2
        set empty_hash to goaccess_core.lines_prefix_hash([], 0)
        set legacy_payload to {version: 1, format: "combined", log_path: log, offset: 0, prefix_hash: empty_hash, valid_total: 0, invalid_total: 0, bandwidth_total: 0, rebuilds: 0, acc: goaccess_core.empty_accumulator(0)}
        set legacy_body to json.stringify(legacy_payload)
        files.write(legacy_path, goaccess_core.checkpoint_digest(legacy_body) + " " + legacy_body + "\n")
        set legacy_loaded to goaccess_core.load_checkpoint(legacy_path)
        expect legacy_loaded.ok to be yes
        expect legacy_loaded.state.appended to be 0
        expect legacy_loaded.state.checkpoint_saves to be 0
        expect legacy_loaded.state.checkpoint_errors to be 0
        set tampered_body to text.replace(legacy_body, "\"offset\": 0", "\"offset\": 1")
        files.write(legacy_path, goaccess_core.checkpoint_digest(legacy_body) + " " + tampered_body + "\n")
        set tampered_loaded to goaccess_core.load_checkpoint(legacy_path)
        expect tampered_loaded.ok to be no
        expect text.contains(tampered_loaded.message, "checksum") to be yes
        set keyed_secret to "test-key-" + suffix
        set hmac_digest to goaccess_core.checkpoint_digest_keyed(legacy_body, keyed_secret)
        expect hmac_digest to be goaccess_core.hmac_sha256(keyed_secret, "goaccess-checkpoint-v1\n" + legacy_body)
        expect goaccess_core.checkpoint_digest_keyed(legacy_body, "") to be ""
        files.write(legacy_path, hmac_digest + " " + legacy_body + "\n")
        set hmac_loaded to goaccess_core.load_checkpoint_keyed(legacy_path, keyed_secret)
        expect hmac_loaded.ok to be yes
        set hmac_loaded_ok to goaccess_core.load_payload_keyed(hmac_digest + " " + legacy_body, keyed_secret)
        expect hmac_loaded_ok.ok to be yes
        set hmac_wrong to goaccess_core.load_checkpoint_keyed(legacy_path, "wrong-" + keyed_secret)
        expect hmac_wrong.ok to be no
        expect text.contains(hmac_wrong.message, "checksum") to be yes
        set hmac_empty to goaccess_core.load_checkpoint_keyed(legacy_path, "")
        expect hmac_empty.ok to be no
        expect text.contains(hmac_empty.message, "empty") to be yes
        set hmac_unkeyed to goaccess_core.load_checkpoint(legacy_path)
        expect hmac_unkeyed.ok to be no
        expect text.contains(hmac_unkeyed.message, "checksum") to be yes
        set keyed_saved to goaccess_core.save_checkpoint_keyed(legacy_path, first_read.tailer, keyed_secret)
        expect keyed_saved.ok to be yes
        set keyed_roundtrip to goaccess_core.load_checkpoint_keyed(legacy_path, keyed_secret)
        expect keyed_roundtrip.ok to be yes
        expect keyed_roundtrip.state.offset to be 6
        set keyed_wrong_roundtrip to goaccess_core.load_checkpoint_keyed(legacy_path, "wrong-" + keyed_secret)
        expect keyed_wrong_roundtrip.ok to be no
        set keyed_empty_save to goaccess_core.save_checkpoint_keyed(legacy_path, first_read.tailer, "")
        expect keyed_empty_save.ok to be no
        expect text.contains(keyed_empty_save.message, "empty") to be yes
        set sh_before to path.lstat("/bin/sh")
        files.copy("/bin/sh", perm_path)
        set perm_tailer to goaccess_core.new_tailer("combined", log, perm_path)
        set perm_refresh to goaccess_core.tailer_refresh(perm_tailer, files.read(log))
        set perm_saved to goaccess_core.save_checkpoint(perm_path, perm_refresh.tailer)
        expect perm_saved.ok to be yes
        set perm_loaded to goaccess_core.load_checkpoint(perm_path)
        expect perm_loaded.ok to be yes
        expect perm_loaded.state.format to be "combined"
        expect path.lstat(perm_path).kind to be "file"
        expect path.lstat(perm_path).is_symlink to be no
        set sh_after to path.lstat("/bin/sh")
        expect sh_after.kind to be sh_before.kind
        expect sh_after.is_symlink to be sh_before.is_symlink
        expect sh_after.size to be sh_before.size
        files.copy("/proc/self/environ", ro_path)
        set ro_before to length(bytes.from_text(files.read(ro_path)))
        set ro_tailer to goaccess_core.new_tailer("combined", log, ro_path)
        set ro_refresh to goaccess_core.tailer_refresh(ro_tailer, files.read(log))
        set ro_saved to goaccess_core.save_checkpoint(ro_path, ro_refresh.tailer)
        expect ro_saved.ok to be no
        expect text.contains(ro_saved.message, "cannot write checkpoint") to be yes
        set ro_after to length(bytes.from_text(files.read(ro_path)))
        expect ro_after to be ro_before
        set leftover to no
        for each name in path.list("tests/fixtures")
            if text.contains(name, suffix) and (text.contains(name, ".tmp-") or text.ends_with(name, ".lock")) then
                set leftover to yes
            end
        end
        expect leftover to be no
    finally
        for each tmp_file in [log, checkpoint, legacy_path, perm_path, ro_path]
            if files.exists(tmp_file) then
                files.delete(tmp_file)
            end
        end
        for each name in path.list("tests/fixtures")
            if text.contains(name, suffix) and (text.contains(name, ".tmp-") or text.ends_with(name, ".lock")) then
                files.delete("tests/fixtures/" + name)
            end
        end
    end
end
test "goaccess: output paths reject aliases symlinks and sanitize terminal errors"
    import goaccess_core
    import files
    set suffix to text.replace(uuid.generate(), "-", "")
    set leaf to "tmp-" + suffix + "-collision.log"
    set log to "tests/fixtures/" + leaf
    set alias_path to "tests/fixtures/./" + leaf
    set out_path to "tests/fixtures/tmp-" + suffix + "-collision-out.html"
    set metrics_path to "tests/fixtures/tmp-" + suffix + "-collision-out.prom"
    set dest_path to "tests/fixtures/tmp-" + suffix + "-collision-dest.html"
    set esc to bytes.text([27])
    try
        set base to files.read("tests/fixtures/access.log")
        files.write(log, base)
        set stats to goaccess_core.aggregate_lines(goaccess_core.read_log_lines(log).lines, "combined")
        set equal_result to goaccess_core.main(["--log", log, "--html", log])
        expect equal_result.ok to be no
        expect text.contains(equal_result.message, "aliases the input log") to be yes
        expect files.read(log) to be base
        set alias_result to goaccess_core.main(["--log", log, "--metrics", alias_path])
        expect alias_result.ok to be no
        expect text.contains(alias_result.message, "aliases the input log") to be yes
        expect files.read(log) to be base
        set checkpoint_result to goaccess_core.main(["--follow", "--log", log, "--checkpoint", log, "--max-refreshes", "1"])
        expect checkpoint_result.ok to be no
        expect text.contains(checkpoint_result.message, "aliases the input log") to be yes
        expect files.read(log) to be base
        set serve_result to goaccess_core.main(["--serve", "--log", log, "--out", alias_path])
        expect serve_result.ok to be no
        expect text.contains(serve_result.message, "aliases the input log") to be yes
        expect files.read(log) to be base
        set pair_result to goaccess_core.main(["--log", log, "--html", out_path, "--metrics", out_path])
        expect pair_result.ok to be no
        expect text.contains(pair_result.message, "alias each other") to be yes
        expect files.exists(out_path) to be no
        set symlink_result to goaccess_core.main(["--log", "tests/fixtures/access.log", "--html", "tests/fixtures/symlink-entry"])
        expect symlink_result.ok to be no
        expect text.contains(symlink_result.message, "aliases the input log") to be yes
        expect files.read("tests/fixtures/access.log") to be base
        set dir_link_result to goaccess_core.main(["--log", "tests/fixtures/access.log", "--html", "tests/fixtures/symlink-dir/access.log"])
        expect dir_link_result.ok to be no
        expect text.contains(dir_link_result.message, "aliases the input log") to be yes
        expect files.read("tests/fixtures/access.log") to be base
        set direct_html to goaccess_core.write_html(log, stats, {log: log})
        expect direct_html.ok to be no
        expect text.contains(direct_html.message, "aliases the input log") to be yes
        expect files.read(log) to be base
        set direct_metrics to goaccess_core.write_metrics(log, stats, {log_path: log})
        expect direct_metrics.ok to be no
        expect text.contains(direct_metrics.message, "aliases the input log") to be yes
        expect files.read(log) to be base
        set direct_symlink to goaccess_core.write_html("tests/fixtures/symlink-entry", stats, {log: "tests/fixtures/access.log"})
        expect direct_symlink.ok to be no
        expect text.contains(direct_symlink.message, "aliases the input log") to be yes
        set direct_tailer to goaccess_core.new_tailer("combined", log, log)
        set direct_refresh to goaccess_core.tailer_refresh(direct_tailer, base)
        set direct_checkpoint to goaccess_core.save_checkpoint(log, direct_refresh.tailer)
        expect direct_checkpoint.ok to be no
        expect text.contains(direct_checkpoint.message, "aliases the input log") to be yes
        expect files.read(log) to be base
        set tui_default to {log: log, format: "combined", checkpoint: nothing, html: nothing, out: nothing, metrics: log + ".goaccess.ckpt", interval: 0, page_size: 5, limit: 5}
        set tui_result to goaccess_core.run_tui(tui_default)
        expect tui_result.ok to be no
        expect text.contains(tui_result.message, "alias each other") to be yes
        expect text.contains(tui_result.message, "--checkpoint") to be yes
        expect files.exists(log + ".goaccess.ckpt") to be no
        expect files.read(log) to be base
        set tui_alias to {log: log, format: "combined", checkpoint: log, html: nothing, out: nothing, metrics: nothing, interval: 0, page_size: 5, limit: 5}
        set tui_alias_result to goaccess_core.run_tui(tui_alias)
        expect tui_alias_result.ok to be no
        expect text.contains(tui_alias_result.message, "aliases the input log") to be yes
        expect files.read(log) to be base
        set hostile_out to "tests/fixtures/no-such-" + esc + "[31m/out.html"
        set hostile_once to goaccess_core.parse_args(["--log", "tests/fixtures/access.log", "--html", hostile_out])
        set hostile_once_result to goaccess_core.run_once(hostile_once)
        expect hostile_once_result.ok to be no
        expect text.contains(hostile_once_result.message, esc) to be no
        expect text.contains(hostile_once_result.message, "?") to be yes
        set hostile_serve to goaccess_core.parse_args(["--serve", "--log", "tests/fixtures/access.log", "--out", hostile_out])
        set hostile_serve_result to goaccess_core.run_server(hostile_serve)
        expect hostile_serve_result.ok to be no
        expect text.contains(hostile_serve_result.message, esc) to be no
        expect text.contains(hostile_serve_result.message, "?") to be yes
        set hostile_follow to goaccess_core.parse_args(["--follow", "--log", "tests/fixtures/access.log", "--html", hostile_out, "--max-refreshes", "1"])
        set hostile_follow_result to goaccess_core.run_follow(hostile_follow)
        expect hostile_follow_result.ok to be no
        expect text.contains(hostile_follow_result.message, esc) to be no
        expect text.contains(hostile_follow_result.message, "?") to be yes
    finally
        for each tmp_file in [log, out_path, metrics_path, dest_path, log + ".goaccess.ckpt", "tests/fixtures/access.log.goaccess.ckpt"]
            if files.exists(tmp_file) then
                files.delete(tmp_file)
            end
        end
    end
end
test "goaccess: interleaved checkpoint writers stay atomic and leave no temp files"
    import goaccess_core
    import files
    import path
    set suffix to text.replace(uuid.generate(), "-", "")
    set leaf to "tmp-" + suffix + "-atomic.ckpt"
    set checkpoint to "tests/fixtures/" + leaf
    set log to "tests/fixtures/tmp-" + suffix + "-atomic.log"
    set extra_line to "5.5.5.5 - - [12/Oct/2000:01:00:01 +0000] \"GET /y HTTP/1.1\" 200 40 \"-\" \"curl/7.68.0\""
    try
        files.write(log, files.read("tests/fixtures/access.log"))
        set first_tailer to goaccess_core.new_tailer("combined", log, checkpoint)
        set first_read to goaccess_core.tailer_read(first_tailer)
        set first_save to goaccess_core.tailer_checkpoint(first_read.tailer)
        expect first_save.ok to be yes
        files.append(log, extra_line + "\n")
        set second_tailer to goaccess_core.new_tailer("combined", log, checkpoint)
        set second_read to goaccess_core.tailer_read(second_tailer)
        expect second_read.tailer.offset to be 7
        set second_save to goaccess_core.tailer_checkpoint(second_read.tailer)
        expect second_save.ok to be yes
        set loaded_second to goaccess_core.load_checkpoint(checkpoint)
        expect loaded_second.ok to be yes
        expect loaded_second.state.offset to be 7
        set stale_save to goaccess_core.tailer_checkpoint(first_read.tailer)
        expect stale_save.ok to be no
        expect text.contains(stale_save.message, "stale") to be yes
        expect stale_save.tailer.checkpoint_errors to be 1
        expect stale_save.tailer.checkpoint_saves to be 0
        set loaded_stale to goaccess_core.load_checkpoint(checkpoint)
        expect loaded_stale.ok to be yes
        expect loaded_stale.state.offset to be 7
        files.write(checkpoint + ".lock", "held")
        set locked_save to goaccess_core.tailer_checkpoint(second_read.tailer)
        expect locked_save.ok to be no
        expect text.contains(locked_save.message, "locked") to be yes
        expect locked_save.tailer.checkpoint_errors to be 1
        expect locked_save.tailer.checkpoint_saves to be 0
        files.delete(checkpoint + ".lock")
        set fresh_save to goaccess_core.tailer_checkpoint(second_read.tailer)
        expect fresh_save.ok to be yes
        set loaded_fresh to goaccess_core.load_checkpoint(checkpoint)
        expect loaded_fresh.ok to be yes
        expect loaded_fresh.state.offset to be 7
        set leftover to no
        for each name in path.list("tests/fixtures")
            if text.starts_with(name, leaf + ".tmp-") or name is leaf + ".lock" then
                set leftover to yes
            end
        end
        expect leftover to be no
    finally
        if files.exists(checkpoint) then
            files.delete(checkpoint)
        end
        if files.exists(checkpoint + ".lock") then
            files.delete(checkpoint + ".lock")
        end
        if files.exists(log) then
            files.delete(log)
        end
        for each name in path.list("tests/fixtures")
            if text.starts_with(name, leaf + ".tmp-") then
                files.delete("tests/fixtures/" + name)
            end
        end
    end
end
test "goaccess: serve flush gating is time based"
    import goaccess_core
    expect goaccess_core.serve_flush_due(10, 10) to be no
    expect goaccess_core.serve_flush_due(10.9, 10) to be no
    expect goaccess_core.serve_flush_due(11, 10) to be yes
    expect goaccess_core.serve_flush_due(12, 10) to be yes
    expect goaccess_core.serve_flush_due("bad", 10) to be no
    expect goaccess_core.serve_flush_due(10, nothing) to be no
end
