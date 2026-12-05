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
