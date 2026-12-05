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
    expect goaccess_core.percent_decode("a%20b+c", yes) to be "a b c"
    expect goaccess_core.percent_decode("a%20b+c", no) to be "a b+c"
    expect goaccess_core.percent_decode("%2Fpath", no) to be "/path"
    expect goaccess_core.percent_decode("plain", no) to be "plain"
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
    set output to "tests/fixtures/dashboard.html"
    if files.exists(output) then
        files.delete(output)
    end
    set read to goaccess_core.read_log_lines("tests/fixtures/access.log")
    set stats to goaccess_core.aggregate_lines(read.lines, "combined")
    set write to goaccess_core.write_html(output, stats, {limit: 5, interval: 0})
    expect write.ok to be yes
    expect files.exists(output) to be yes
    expect text.contains(files.read(output), "app-goaccess dashboard") to be yes
    files.delete(output)
    expect files.exists(output) to be no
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
    set truncated to goaccess_core.tailer_refresh(full.tailer, "a\n")
    expect truncated.rebuilt to be yes
    expect truncated.tailer.offset to be 1
    expect truncated.tailer.rebuilds to be 1
    set rewritten to goaccess_core.tailer_refresh(full.tailer, "x\ny\nz\n")
    expect rewritten.rebuilt to be yes
    expect rewritten.tailer.offset to be 3
    expect rewritten.tailer.rebuilds to be 1
end
test "goaccess: tailer_read reports missing and empty files"
    import goaccess_core
    set missing to goaccess_core.tailer_read(goaccess_core.new_tailer("combined", "tests/fixtures/no-such.log", nothing))
    expect missing.ok to be no
    expect text.contains(missing.message, "not found") to be yes
    set empty_path to "tests/fixtures/tmp-empty.log"
    files.write(empty_path, "")
    set empty to goaccess_core.tailer_read(goaccess_core.new_tailer("combined", empty_path, nothing))
    expect empty.ok to be yes
    expect empty.tailer.offset to be 0
    expect empty.tailer.stats.total to be 0
    files.delete(empty_path)
end
test "goaccess: checkpoint round trip preserves the accumulator"
    import goaccess_core
    set checkpoint to "tests/fixtures/tmp-roundtrip.ckpt"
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
    files.delete(checkpoint)
end
test "goaccess: checkpoint resume counts only appended lines"
    import goaccess_core
    set log to "tests/fixtures/tmp-resume.log"
    set checkpoint to "tests/fixtures/tmp-resume.ckpt"
    set base to files.read("tests/fixtures/access.log")
    files.write(log, base)
    set tailer to goaccess_core.new_tailer("combined", log, checkpoint)
    set first to goaccess_core.tailer_read(tailer)
    expect first.ok to be yes
    expect first.tailer.stats.total to be 5
    set saved to goaccess_core.tailer_checkpoint(first.tailer)
    expect saved.ok to be yes
    files.append(log, "1.1.1.1 - - [12/Oct/2000:01:00:00 +0000] \"GET /a HTTP/1.1\" 200 10 \"-\" \"curl/7.68.0\"\n")
    set reopened to goaccess_core.open_tailer(log, "combined", checkpoint)
    expect reopened.resumed to be yes
    expect reopened.tailer.offset to be 6
    set second to goaccess_core.tailer_read(reopened.tailer)
    expect second.appended to be 1
    expect second.tailer.offset to be 7
    expect second.tailer.stats.total to be 6
    expect second.tailer.stats.bandwidth to be 7072
    expect second.tailer.stats.unique_hosts to be 4
    files.delete(log)
    files.delete(checkpoint)
end
test "goaccess: checkpoint rejects corruption and empty files"
    import goaccess_core
    set missing to goaccess_core.load_checkpoint("tests/fixtures/tmp-missing.ckpt")
    expect missing.ok to be no
    expect text.contains(missing.message, "not found") to be yes
    set empty_path to "tests/fixtures/tmp-empty.ckpt"
    files.write(empty_path, "")
    set empty to goaccess_core.load_checkpoint(empty_path)
    expect empty.ok to be no
    expect text.contains(empty.message, "empty") to be yes
    set bad_path to "tests/fixtures/tmp-bad.ckpt"
    files.write(bad_path, "garbage without a checksum\n")
    set bad to goaccess_core.load_checkpoint(bad_path)
    expect bad.ok to be no
    expect text.contains(bad.message, "checksum") to be yes
    files.delete(empty_path)
    files.delete(bad_path)
end
test "goaccess: checkpoint rejects tampered bodies and versions"
    import goaccess_core
    set path to "tests/fixtures/tmp-tamper.ckpt"
    set payload to {version: 1, format: "combined", offset: 2, prefix_hash: "abc", acc: goaccess_core.empty_accumulator(0)}
    set body to json.stringify(payload)
    files.write(path, hash_sha256(body) + " " + body + "\n")
    set tampered to "{\"version\": 1, \"format\": \"combined\", \"offset\": 9}"
    files.write(path, hash_sha256(body) + " " + tampered + "\n")
    set checked to goaccess_core.load_checkpoint(path)
    expect checked.ok to be no
    expect text.contains(checked.message, "checksum") to be yes
    set versioned to {version: 99, format: "combined", offset: 2, prefix_hash: "abc", acc: goaccess_core.empty_accumulator(0)}
    set version_body to json.stringify(versioned)
    files.write(path, hash_sha256(version_body) + " " + version_body + "\n")
    set old to goaccess_core.load_checkpoint(path)
    expect old.ok to be no
    expect text.contains(old.message, "version") to be yes
    set broken to {version: 1, format: "combined", offset: 2, prefix_hash: "abc", acc: {total: 1}}
    set broken_body to json.stringify(broken)
    files.write(path, hash_sha256(broken_body) + " " + broken_body + "\n")
    set invalid to goaccess_core.load_checkpoint(path)
    expect invalid.ok to be no
    expect text.contains(invalid.message, "accumulator") to be yes
    files.delete(path)
end
test "goaccess: open_tailer ignores a format mismatch"
    import goaccess_core
    set checkpoint to "tests/fixtures/tmp-format.ckpt"
    set tailer to goaccess_core.new_tailer("combined", "tests/fixtures/access.log", checkpoint)
    set refreshed to goaccess_core.tailer_refresh(tailer, files.read("tests/fixtures/access.log"))
    set saved to goaccess_core.save_checkpoint(checkpoint, refreshed.tailer)
    expect saved.ok to be yes
    set opened to goaccess_core.open_tailer("tests/fixtures/access.log", "vhost", checkpoint)
    expect opened.resumed to be no
    expect opened.tailer.offset to be 0
    expect text.contains(opened.message, "format") to be yes
    files.delete(checkpoint)
end
test "goaccess: tailer_checkpoint counts saves and errors"
    import goaccess_core
    set checkpoint to "tests/fixtures/tmp-count.ckpt"
    set tailer to goaccess_core.new_tailer("combined", "tests/fixtures/access.log", checkpoint)
    set tailer to goaccess_core.tailer_refresh(tailer, files.read("tests/fixtures/access.log")).tailer
    set first to goaccess_core.tailer_checkpoint(tailer)
    expect first.ok to be yes
    set second to goaccess_core.tailer_checkpoint(first.tailer)
    expect second.ok to be yes
    expect second.tailer.checkpoint_saves to be 2
    files.delete(checkpoint)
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
    set output to "tests/fixtures/tmp-metrics.prom"
    set read to goaccess_core.read_log_lines("tests/fixtures/access.log")
    set stats to goaccess_core.aggregate_lines(read.lines, "combined")
    set written to goaccess_core.write_metrics(output, stats, nothing)
    expect written.ok to be yes
    expect files.exists(output) to be yes
    set content to files.read(output)
    expect text.contains(content, "goaccess_requests_total") to be yes
    expect text.contains(content, "goaccess_info") to be yes
    files.delete(output)
end
test "goaccess: run_once writes metrics for a one-shot analysis"
    import goaccess_core
    set output to "tests/fixtures/tmp-run-metrics.prom"
    if files.exists(output) then
        files.delete(output)
    end
    set options to goaccess_core.parse_args(["--log", "tests/fixtures/access.log", "--metrics", output])
    goaccess_core.run_once(options)
    expect files.exists(output) to be yes
    expect text.contains(files.read(output), "goaccess_bandwidth_bytes_total 7062") to be yes
    files.delete(output)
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
    set checkpoint to "tests/fixtures/tmp-follow.ckpt"
    set html to "tests/fixtures/tmp-follow.html"
    set metrics to "tests/fixtures/tmp-follow.prom"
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
    files.delete(checkpoint)
    files.delete(html)
    files.delete(metrics)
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
    expect truncated.tailer.valid_total >= first.tailer.valid_total to be yes
    expect truncated.tailer.invalid_total >= first.tailer.invalid_total to be yes
    expect truncated.tailer.bandwidth_total >= first.tailer.bandwidth_total to be yes
    set second_metrics to goaccess_core.render_prometheus(truncated.tailer.stats, truncated.tailer)
    expect text.contains(second_metrics, "goaccess_requests_total{" + "result=\"valid\"} 3") to be yes
    expect text.contains(second_metrics, "goaccess_requests_total{" + "result=\"invalid\"} 1") to be yes
    expect text.contains(second_metrics, "goaccess_bandwidth_bytes_total 300") to be yes
end
test "goaccess: tailer tolerates a transiently missing log"
    import goaccess_core
    set log to "tests/fixtures/tmp-transient.log"
    set line_one to "1.1.1.1 - - [10/Oct/2000:01:00:00 +0000] \"GET /a HTTP/1.1\" 200 10 \"-\" \"curl/7.68.0\""
    set line_two to "2.2.2.2 - - [10/Oct/2000:01:00:01 +0000] \"GET /b HTTP/1.1\" 200 20 \"-\" \"curl/7.68.0\""
    set line_three to "3.3.3.3 - - [10/Oct/2000:01:00:02 +0000] \"GET /c HTTP/1.1\" 200 30 \"-\" \"curl/7.68.0\""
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
    files.delete(log)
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
    set options to goaccess_core.parse_args(["--log", "tests/fixtures/tmp-missing-run.log", "--report"])
    set result to goaccess_core.run_once(options)
    expect result.ok to be no
    expect text.contains(result.message, "not found") to be yes
    set main_result to goaccess_core.main(["--log", "tests/fixtures/tmp-missing-run.log", "--report"])
    expect main_result.ok to be no
end
test "goaccess: follow_interval clamps unbounded zero intervals"
    import goaccess_core
    expect goaccess_core.follow_interval({interval: 0, max_refreshes: 0}) to be 1
    expect goaccess_core.follow_interval({interval: 0, max_refreshes: 2}) to be 0
    expect goaccess_core.follow_interval({interval: 3, max_refreshes: 0}) to be 3
end
