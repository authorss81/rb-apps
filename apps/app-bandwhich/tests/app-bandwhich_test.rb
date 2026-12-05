test "bandwhich: split_words trims tabs and drops empty fields"
    import bandwhich_core
    set words to bandwhich_core.split_words("  tcp\t1   2\t\t3  ")
    expect words to be ["tcp", "1", "2", "3"]
    expect bandwhich_core.split_words("   ") to be []
end
test "bandwhich: split_key_value separates a fdinfo line"
    import bandwhich_core
    set pair to bandwhich_core.split_key_value("ino:\t25867")
    expect pair.key to be "ino"
    expect pair.value to be "25867"
    set missing to bandwhich_core.split_key_value("no separator here")
    expect missing.key to be ""
    expect missing.value to be ""
end
test "bandwhich: is_digits accepts only decimal names"
    import bandwhich_core
    expect bandwhich_core.is_digits("123") to be yes
    expect bandwhich_core.is_digits("12a") to be no
    expect bandwhich_core.is_digits("") to be no
    expect bandwhich_core.is_digits("-1") to be no
end
test "bandwhich: hex helpers convert digits bytes and groups"
    import bandwhich_core
    expect bandwhich_core.hex_to_number("1F90") to be 8080
    expect bandwhich_core.hex_to_number("ff") to be 255
    expect bandwhich_core.hex_to_number("zz") is nothing to be yes
    expect bandwhich_core.hex_byte("0A") to be 10
    expect bandwhich_core.hex_group_text(255) to be "00ff"
    expect bandwhich_core.hex_group_text(4660) to be "1234"
    expect bandwhich_core.char_at("abc", 1) to be "b"
    expect bandwhich_core.char_at("abc", 9) to be ""
end
test "bandwhich: parse_ipv4_hex reverses kernel little endian bytes"
    import bandwhich_core
    expect bandwhich_core.parse_ipv4_hex("0100007F") to be "127.0.0.1"
    expect bandwhich_core.parse_ipv4_hex("00000000") to be "0.0.0.0"
    expect bandwhich_core.parse_ipv4_hex("4701010A") to be "10.1.1.71"
    expect bandwhich_core.parse_ipv4_hex("0100") to be ""
end
test "bandwhich: parse_ipv6_hex formats zero mapped and compressed addresses"
    import bandwhich_core
    expect bandwhich_core.parse_ipv6_hex("00000000000000000000000000000000") to be "::"
    expect bandwhich_core.parse_ipv6_hex("00000000000000000000000001000000") to be "::1"
    expect bandwhich_core.parse_ipv6_hex("0000000000000000FFFF00000100007F") to be "::ffff:127.0.0.1"
    expect bandwhich_core.parse_ipv6_hex("0000000000000000FFFF00004701010A") to be "::ffff:10.1.1.71"
    expect bandwhich_core.parse_ipv6_hex("B80D0120000000000000000001000000") to be "2001:db8::1"
    expect bandwhich_core.parse_ipv6_hex("short") to be ""
end
test "bandwhich: format_ipv6_groups compresses the longest zero run"
    import bandwhich_core
    expect bandwhich_core.format_ipv6_groups([0, 0, 0, 0, 0, 0, 0, 0]) to be "::"
    expect bandwhich_core.format_ipv6_groups([0, 0, 0, 0, 0, 0, 0, 1]) to be "::1"
    expect bandwhich_core.format_ipv6_groups([8193, 3512, 0, 0, 0, 0, 0, 1]) to be "2001:db8::1"
    expect bandwhich_core.format_ipv6_groups([1, 2, 3, 4, 5, 6, 7, 8]) to be "1:2:3:4:5:6:7:8"
end
test "bandwhich: parse_endpoint reads ipv4 and ipv6 endpoints"
    import bandwhich_core
    set ipv4 to bandwhich_core.parse_endpoint("0100007F:0035")
    expect ipv4.ip to be "127.0.0.1"
    expect ipv4.port to be 53
    expect ipv4.family to be "ipv4"
    set ipv6 to bandwhich_core.parse_endpoint("00000000000000000000000001000000:01BB")
    expect ipv6.ip to be "::1"
    expect ipv6.port to be 443
    expect ipv6.family to be "ipv6"
    set broken to bandwhich_core.parse_endpoint("no-colon")
    expect broken.port to be 0
    expect broken.family to be "unknown"
end
test "bandwhich: state_name maps kernel tcp states"
    import bandwhich_core
    expect bandwhich_core.state_name("01") to be "ESTABLISHED"
    expect bandwhich_core.state_name("06") to be "TIME_WAIT"
    expect bandwhich_core.state_name("0A") to be "LISTEN"
    expect bandwhich_core.state_name("0C") to be "NEW_SYN_RECV"
    expect bandwhich_core.state_name("99") to be "UNKNOWN"
end
test "bandwhich: parse_net_dev reads rx and tx counters for every interface"
    import bandwhich_core
    set text to "Inter-|   Receive                                                |  Transmit\n face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed\n    lo: 1000 10 1 2 0 0 0 0 2000 20 3 4 0 0 0 0\n  eth0: 10000 100 5 6 0 0 0 1 50000 500 7 8 0 0 0 0\n"
    set interfaces to bandwhich_core.parse_net_dev(text)
    expect length(interfaces) to be 2
    expect interfaces[0].name to be "lo"
    expect interfaces[0].rx_bytes to be 1000
    expect interfaces[0].rx_packets to be 10
    expect interfaces[0].rx_errors to be 1
    expect interfaces[0].rx_dropped to be 2
    expect interfaces[0].tx_bytes to be 2000
    expect interfaces[0].tx_packets to be 20
    expect interfaces[0].tx_errors to be 3
    expect interfaces[0].tx_dropped to be 4
    expect interfaces[1].name to be "eth0"
    expect interfaces[1].rx_bytes to be 10000
    expect interfaces[1].tx_bytes to be 50000
end
test "bandwhich: parse_net_dev ignores headers and short rows"
    import bandwhich_core
    expect bandwhich_core.parse_net_dev("") to be []
    expect bandwhich_core.parse_net_dev("face |bytes packets\n  lo: 1 2 3\n") to be []
end
test "bandwhich: parse_net_table reads a tcp connection record"
    import bandwhich_core
    set text to "  sl  local_address rem_address   st tx_queue rx_queue tr tm->when retrnsmt   uid  timeout inode\n   0: 0100007F:1F90 4701010A:01BB 01 0000000A:00000005 00:00000000 00000000  1000        0 12345 1 0000000000000000 20 4 30 10 -1\n"
    set connections to bandwhich_core.parse_net_table(text, "tcp", "ipv4")
    expect length(connections) to be 1
    set connection to connections[0]
    expect connection.protocol to be "tcp"
    expect connection.family to be "ipv4"
    expect connection.local_ip to be "127.0.0.1"
    expect connection.local_port to be 8080
    expect connection.remote_ip to be "10.1.1.71"
    expect connection.remote_port to be 443
    expect connection.state to be "01"
    expect connection.state_text to be "ESTABLISHED"
    expect connection.tx_queue to be 10
    expect connection.rx_queue to be 5
    expect connection.uid to be 1000
    expect connection.inode to be 12345
    expect connection.pid to be 0
    expect connection.process to be "unknown"
end
test "bandwhich: parse_net_table reads udp rows and skips the header"
    import bandwhich_core
    set text to "  sl  local_address rem_address   st tx_queue rx_queue tr tm->when retrnsmt   uid  timeout inode ref pointer drops\n   7: 00000000:0044 00000000:0000 07 00000000:00000000 00:00000000 00000000     0        0 999 2 0000000000000000 0\n   8: 0100007F:0035 0100007F:C350 01 00000001:00000002 00:00000000 00000000   989        0 1000 2 0000000000000000 0\n"
    set connections to bandwhich_core.parse_net_table(text, "udp", "ipv4")
    expect length(connections) to be 2
    expect connections[0].protocol to be "udp"
    expect connections[0].local_port to be 68
    expect connections[0].state_text to be "CLOSE"
    expect connections[0].inode to be 999
    expect connections[1].local_port to be 53
    expect connections[1].remote_port to be 50000
    expect connections[1].tx_queue to be 1
    expect connections[1].rx_queue to be 2
end
test "bandwhich: parse_fdinfo_inode and parse_socket_link discover socket ids"
    import bandwhich_core
    set fdinfo to "pos:\t0\nflags:\t02000002\nmnt_id:\t12\nino:\t25867\n"
    expect bandwhich_core.parse_fdinfo_inode(fdinfo) to be 25867
    expect bandwhich_core.parse_fdinfo_inode("pos:\t0\n") is nothing to be yes
    expect bandwhich_core.parse_socket_link("socket:[25867]") to be 25867
    expect bandwhich_core.parse_socket_link("pipe:[12]") is nothing to be yes
    expect bandwhich_core.parse_socket_link("socket:broken") is nothing to be yes
end
test "bandwhich: connection_key keeps protocol endpoints and inode"
    import bandwhich_core
    set connection to {protocol: "tcp", local_ip: "127.0.0.1", local_port: 80, remote_ip: "10.0.0.1", remote_port: 443, inode: 7}
    expect bandwhich_core.connection_key(connection) to be "tcp|127.0.0.1:80|10.0.0.1:443|7"
end
test "bandwhich: loopback detection covers ipv4 ipv6 and mapped addresses"
    import bandwhich_core
    expect bandwhich_core.is_loopback_ip("127.0.0.1") to be yes
    expect bandwhich_core.is_loopback_ip("::1") to be yes
    expect bandwhich_core.is_loopback_ip("::ffff:127.0.0.1") to be yes
    expect bandwhich_core.is_loopback_ip("10.0.0.1") to be no
    set connection to {local_ip: "10.0.0.1", remote_ip: "127.0.0.1"}
    expect bandwhich_core.is_loopback_connection(connection) to be yes
end
test "bandwhich: active connections exclude listens and unconnected udp"
    import bandwhich_core
    expect bandwhich_core.is_active_connection({remote_port: 443, state: "01"}) to be yes
    expect bandwhich_core.is_active_connection({remote_port: 0, state: "0A"}) to be no
    expect bandwhich_core.is_active_connection({remote_port: 443, state: "0A"}) to be no
    expect bandwhich_core.is_active_connection({remote_port: 0, state: "07"}) to be no
end
test "bandwhich: connection_weight uses queued bytes with a stable floor"
    import bandwhich_core
    expect bandwhich_core.connection_weight({tx_queue: 0, rx_queue: 0}) to be 1
    expect bandwhich_core.connection_weight({tx_queue: 3, rx_queue: 2}) to be 6
    expect bandwhich_core.connection_weight({tx_queue: -5, rx_queue: -5}) to be 1
end
test "bandwhich: find helpers locate interfaces owners and processes"
    import bandwhich_core
    set interfaces to [{name: "lo", rx_rate: 1}, {name: "eth0", rx_rate: 2}]
    expect bandwhich_core.find_interface(interfaces, "eth0").rx_rate to be 2
    expect bandwhich_core.find_interface(interfaces, "wlan0") is nothing to be yes
    set owners to [{inode: 7, pid: 10, name: "alpha"}]
    expect bandwhich_core.find_owner(owners, 7).pid to be 10
    expect bandwhich_core.find_owner(owners, 8) is nothing to be yes
    set processes to [{pid: 10, name: "alpha"}]
    expect bandwhich_core.find_process_entry(processes, 10).name to be "alpha"
    expect bandwhich_core.find_process_entry(processes, 11) is nothing to be yes
end
test "bandwhich: sort_records orders numbers and text both ways"
    import bandwhich_core
    set records to [{pid: 2, name: "b", rx_rate: 5}, {pid: 1, name: "a", rx_rate: 9}, {pid: 3, name: "c", rx_rate: 1}]
    expect bandwhich_core.sort_records(records, "rx_rate", no)[0].pid to be 3
    expect bandwhich_core.sort_records(records, "rx_rate", yes)[0].pid to be 1
    expect bandwhich_core.sort_records(records, "name", no)[0].name to be "a"
    expect bandwhich_core.sort_records([], "rx_rate", yes) to be []
end
test "bandwhich: parse_args reads flags interval and page size"
    import bandwhich_core
    set defaults to bandwhich_core.parse_args([])
    expect defaults.once to be no
    expect defaults.json to be no
    expect defaults.help to be no
    expect defaults.interval to be 1
    expect defaults.page_size to be 15
    expect defaults.all to be no
    expect defaults.tab to be "processes"
    set once to bandwhich_core.parse_args(["--once"])
    expect once.once to be yes
    set json to bandwhich_core.parse_args(["--json"])
    expect json.json to be yes
    expect json.once to be yes
    set help to bandwhich_core.parse_args(["--help"])
    expect help.help to be yes
    set timed to bandwhich_core.parse_args(["--interval=2.5", "--page-size=8", "--all", "--connections"])
    expect timed.interval to be 2.5
    expect timed.page_size to be 8
    expect timed.all to be yes
    expect timed.tab to be "connections"
end
test "bandwhich: formatting helpers produce stable display text"
    import bandwhich_core
    expect bandwhich_core.format_decimal(12.345, 1) to be "12.3"
    expect bandwhich_core.format_decimal(99.99, 1) to be "100"
    expect bandwhich_core.format_bytes(0) to be "0 B"
    expect bandwhich_core.format_bytes(512) to be "512 B"
    expect bandwhich_core.format_bytes(2048) to be "2 kB"
    expect bandwhich_core.format_bytes(1048576) to be "1 MB"
    expect bandwhich_core.format_bytes(1073741824) to be "1 GB"
    expect bandwhich_core.format_rate(1536) to be "1.5 kB/s"
end
test "bandwhich: bar fit and fit_right stay inside their widths"
    import bandwhich_core
    expect bandwhich_core.bar(0, 4) to be "----"
    expect bandwhich_core.bar(50, 10) to be "=====-----"
    expect bandwhich_core.bar(100, 4) to be "===="
    expect bandwhich_core.bar(150, 4) to be "===="
    expect bandwhich_core.bar(50, 0) to be ""
    expect bandwhich_core.fit("hello", 3) to be "hel"
    expect bandwhich_core.fit("a", 3) to be "a  "
    expect bandwhich_core.fit("a", 0) to be ""
    expect bandwhich_core.fit_right("1", 4) to be "   1"
end
test "bandwhich: endpoint_text brackets ipv6 addresses"
    import bandwhich_core
    expect bandwhich_core.endpoint_text("127.0.0.1", 80) to be "127.0.0.1:80"
    expect bandwhich_core.endpoint_text("::1", 443) to be "[::1]:443"
end
test "bandwhich: elapsed_seconds clamps a backwards clock"
    import bandwhich_core
    expect bandwhich_core.elapsed_seconds({time_seconds: 10}, {time_seconds: 12.5}) to be 2.5
    expect bandwhich_core.elapsed_seconds({time_seconds: 10}, {time_seconds: 9}) to be 0
end
test "bandwhich: compute_interface_rates uses deltas and clamps resets"
    import bandwhich_core
    set before to [{name: "lo", rx_bytes: 1000, tx_bytes: 2000}, {name: "eth0", rx_bytes: 5000, tx_bytes: 6000}]
    set current to [{name: "lo", rx_bytes: 1100, tx_bytes: 2200}, {name: "eth0", rx_bytes: 500, tx_bytes: 900}, {name: "wlan0", rx_bytes: 100, tx_bytes: 200}]
    set rates to bandwhich_core.compute_interface_rates(before, current, 2)
    expect length(rates) to be 3
    expect rates[0].rx_delta to be 100
    expect rates[0].tx_delta to be 200
    expect rates[0].rx_rate to be 50
    expect rates[0].tx_rate to be 100
    expect rates[1].rx_delta to be 0
    expect rates[1].tx_delta to be 0
    expect rates[2].rx_delta to be 0
    expect rates[2].rx_rate to be 0
end
test "bandwhich: compute_interface_rates reports zero without elapsed time"
    import bandwhich_core
    set before to [{name: "lo", rx_bytes: 100, tx_bytes: 200}]
    set current to [{name: "lo", rx_bytes: 300, tx_bytes: 500}]
    set rates to bandwhich_core.compute_interface_rates(before, current, 0)
    expect rates[0].rx_rate to be 0
    expect rates[0].tx_rate to be 0
end
test "bandwhich: total scope and weight helpers agree on sums"
    import bandwhich_core
    set rates to [{name: "lo", rx_rate: 10, tx_rate: 20}, {name: "eth0", rx_rate: 100, tx_rate: 200}, {name: "wlan0", rx_rate: 5, tx_rate: 6}]
    set totals to bandwhich_core.total_rates(rates)
    expect totals.rx_rate to be 115
    expect totals.tx_rate to be 226
    set scopes to bandwhich_core.scope_rates(rates)
    expect scopes.loopback.rx_rate to be 10
    expect scopes.loopback.tx_rate to be 20
    expect scopes.external.rx_rate to be 105
    expect scopes.external.tx_rate to be 206
    expect bandwhich_core.sum_connection_weights([{tx_queue: 0, rx_queue: 0}, {tx_queue: 2, rx_queue: 1}]) to be 5
end
test "bandwhich: build_report joins interface deltas with connections and processes"
    import bandwhich_core
    set before to {time_seconds: 100, time_text: "00:01:40", interfaces: [{name: "lo", rx_bytes: 1000, tx_bytes: 2000}, {name: "eth0", rx_bytes: 10000, tx_bytes: 50000}], connections: []}
    set loopback to {protocol: "tcp", family: "ipv4", local_ip: "127.0.0.1", local_port: 5000, remote_ip: "127.0.0.1", remote_port: 6000, state: "01", state_text: "ESTABLISHED", tx_queue: 0, rx_queue: 0, uid: 1000, inode: 1, pid: 10, process: "alpha"}
    set external_a to {protocol: "tcp", family: "ipv4", local_ip: "10.0.0.2", local_port: 5001, remote_ip: "8.8.8.8", remote_port: 443, state: "01", state_text: "ESTABLISHED", tx_queue: 0, rx_queue: 0, uid: 1000, inode: 2, pid: 10, process: "alpha"}
    set external_b to {protocol: "tcp", family: "ipv4", local_ip: "10.0.0.2", local_port: 5002, remote_ip: "1.1.1.1", remote_port: 443, state: "01", state_text: "ESTABLISHED", tx_queue: 0, rx_queue: 0, uid: 1001, inode: 3, pid: 20, process: "beta"}
    set listening to {protocol: "tcp", family: "ipv4", local_ip: "0.0.0.0", local_port: 80, remote_ip: "0.0.0.0", remote_port: 0, state: "0A", state_text: "LISTEN", tx_queue: 0, rx_queue: 0, uid: 0, inode: 4, pid: 0, process: "unknown"}
    set after to {time_seconds: 101, time_text: "00:01:41", interfaces: [{name: "lo", rx_bytes: 1100, tx_bytes: 2200}, {name: "eth0", rx_bytes: 11000, tx_bytes: 52000}], connections: [loopback, external_a, external_b, listening]}
    set report to bandwhich_core.build_report(before, after)
    expect report.seconds to be 1
    expect report.time_text to be "00:01:41"
    expect report.totals.rx_rate to be 1100
    expect report.totals.tx_rate to be 2200
    expect report.active_connections to be 3
    expect report.process_count to be 2
    set loopback_row to report.connections[0]
    expect loopback_row.rx_rate to be 100
    expect loopback_row.tx_rate to be 200
    expect loopback_row.active to be yes
    set external_a_row to report.connections[1]
    expect external_a_row.rx_rate to be 500
    expect external_a_row.tx_rate to be 1000
    set external_b_row to report.connections[2]
    expect external_b_row.rx_rate to be 500
    expect external_b_row.tx_rate to be 1000
    expect report.connections[3].active to be no
    expect report.connections[3].rx_rate to be 0
    expect report.processes[0].pid to be 10
    expect report.processes[0].name to be "alpha"
    expect report.processes[0].connections to be 2
    expect report.processes[0].rx_rate to be 600
    expect report.processes[0].tx_rate to be 1200
    expect report.processes[1].pid to be 20
    expect report.processes[1].rx_rate to be 500
    expect report.processes[1].tx_rate to be 1000
end
test "bandwhich: build_report splits a scope by connection weight"
    import bandwhich_core
    set before to {time_seconds: 1, time_text: "00:00:01", interfaces: [{name: "eth0", rx_bytes: 0, tx_bytes: 0}], connections: []}
    set connection_a to {protocol: "tcp", family: "ipv4", local_ip: "10.0.0.2", local_port: 1, remote_ip: "8.8.8.8", remote_port: 443, state: "01", state_text: "ESTABLISHED", tx_queue: 3, rx_queue: 0, uid: 1, inode: 1, pid: 10, process: "alpha"}
    set connection_b to {protocol: "tcp", family: "ipv4", local_ip: "10.0.0.2", local_port: 2, remote_ip: "1.1.1.1", remote_port: 443, state: "01", state_text: "ESTABLISHED", tx_queue: 0, rx_queue: 0, uid: 2, inode: 2, pid: 20, process: "beta"}
    set after to {time_seconds: 2, time_text: "00:00:02", interfaces: [{name: "eth0", rx_bytes: 1000, tx_bytes: 2000}], connections: [connection_a, connection_b]}
    set report to bandwhich_core.build_report(before, after)
    expect report.connections[0].weight to be 4
    expect report.connections[0].rx_rate to be 800
    expect report.connections[0].tx_rate to be 1600
    expect report.connections[1].rx_rate to be 200
    expect report.connections[1].tx_rate to be 400
    expect report.processes[0].name to be "alpha"
    expect report.processes[0].rx_rate to be 800
end
test "bandwhich: build_report leaves unowned and listening traffic idle"
    import bandwhich_core
    set before to {time_seconds: 1, time_text: "00:00:01", interfaces: [{name: "eth0", rx_bytes: 0, tx_bytes: 0}], connections: []}
    set unowned to {protocol: "tcp", family: "ipv4", local_ip: "10.0.0.2", local_port: 1, remote_ip: "8.8.8.8", remote_port: 443, state: "01", state_text: "ESTABLISHED", tx_queue: 0, rx_queue: 0, uid: 0, inode: 1, pid: 0, process: "unknown"}
    set after to {time_seconds: 2, time_text: "00:00:02", interfaces: [{name: "eth0", rx_bytes: 1000, tx_bytes: 2000}], connections: [unowned]}
    set report to bandwhich_core.build_report(before, after)
    expect report.connections[0].rx_rate to be 1000
    expect report.connections[0].pid to be 0
    expect report.process_count to be 0
    expect report.processes to be []
end
test "bandwhich: initial_state starts sorted descending on the process panel"
    import bandwhich_core
    set state to bandwhich_core.initial_state(12)
    expect state.tab to be "processes"
    expect state.selected to be 0
    expect state.offset to be 0
    expect state.page_size to be 12
    expect state.sort_field to be "rx_rate"
    expect state.sort_desc to be yes
    expect state.paused to be no
    expect state.show_help to be no
    expect state.show_all to be no
    expect state.running to be yes
end
test "bandwhich: apply_key moves clamps and pages the selection"
    import bandwhich_core
    set state to bandwhich_core.initial_state(5)
    set state to bandwhich_core.apply_key(state, "j", 12)
    expect state.selected to be 1
    set state to bandwhich_core.apply_key(state, "down", 12)
    expect state.selected to be 2
    set state to bandwhich_core.apply_key(state, "end", 12)
    expect state.selected to be 11
    set state to bandwhich_core.apply_key(state, "home", 12)
    expect state.selected to be 0
    set state to bandwhich_core.apply_key(state, "next", 12)
    expect state.selected to be 5
    set state to bandwhich_core.apply_key(state, "prev", 12)
    expect state.selected to be 0
    set state to bandwhich_core.apply_key(state, "j", 0)
    expect state.selected to be 0
    expect state.offset to be 0
end
test "bandwhich: apply_key toggles tabs pause help all and quit"
    import bandwhich_core
    set state to bandwhich_core.initial_state(5)
    set state to bandwhich_core.apply_key(state, "tab", 5)
    expect state.tab to be "connections"
    expect state.sort_field to be "rx_rate"
    set state to bandwhich_core.apply_key(state, "s", 5)
    expect state.sort_field to be "tx_rate"
    set state to bandwhich_core.apply_key(state, "p", 5)
    expect state.paused to be yes
    set state to bandwhich_core.apply_key(state, "p", 5)
    expect state.paused to be no
    set state to bandwhich_core.apply_key(state, "a", 5)
    expect state.show_all to be yes
    set state to bandwhich_core.apply_key(state, "h", 5)
    expect state.show_help to be yes
    set state to bandwhich_core.apply_key(state, "?", 5)
    expect state.show_help to be no
    set state to bandwhich_core.apply_key(state, "bogus", 5)
    expect text.contains(state.message, "Unknown key") to be yes
    set state to bandwhich_core.apply_key(state, "c", 5)
    expect state.message to be ""
    set state to bandwhich_core.apply_key(state, "q", 5)
    expect state.running to be no
end
test "bandwhich: keep_visible scrolls the window with the selection"
    import bandwhich_core
    set state to bandwhich_core.initial_state(5)
    set state.selected to 10
    set state to bandwhich_core.keep_visible(state, 12)
    expect state.offset to be 6
    set state.selected to 2
    set state to bandwhich_core.keep_visible(state, 12)
    expect state.offset to be 2
    set state.selected to 11
    set state to bandwhich_core.keep_visible(state, 12)
    expect state.offset to be 7
end
test "bandwhich: rows_for filters idle connections and sorts both panels"
    import bandwhich_core
    set active_a to {pid: 10, name: "alpha", connections: 1, rx_rate: 10, tx_rate: 1, active: yes}
    set active_b to {pid: 20, name: "beta", connections: 2, rx_rate: 30, tx_rate: 3, active: yes}
    set idle to {pid: 30, name: "gamma", connections: 0, rx_rate: 0, tx_rate: 0, active: no}
    set report to {processes: [active_a, active_b], connections: [active_a, active_b, idle]}
    set state to bandwhich_core.initial_state(10)
    set rows to bandwhich_core.rows_for(report, state)
    expect length(rows) to be 2
    expect rows[0].pid to be 20
    set state.tab to "connections"
    set rows to bandwhich_core.rows_for(report, state)
    expect length(rows) to be 2
    expect rows[0].pid to be 20
    set state.show_all to yes
    set rows to bandwhich_core.rows_for(report, state)
    expect length(rows) to be 3
    set state.sort_field to "pid"
    set state.sort_desc to no
    set rows to bandwhich_core.rows_for(report, state)
    expect rows[0].pid to be 10
end
test "bandwhich: render_screen shows interfaces totals processes and selection"
    import bandwhich_core
    set report to {seconds: 1, time_text: "12:00:00", interfaces: [{name: "eth0", rx_bytes: 1000, tx_bytes: 2000, rx_delta: 100, tx_delta: 200, rx_rate: 100, tx_rate: 200}], connections: [], processes: [{pid: 2, name: "beta", connections: 1, rx_rate: 500, tx_rate: 1000}, {pid: 1, name: "alpha", connections: 2, rx_rate: 100, tx_rate: 200}], totals: {rx_rate: 600, tx_rate: 1200}, active_connections: 3, process_count: 2}
    set state to bandwhich_core.initial_state(20)
    set screen to bandwhich_core.render_screen(report, state)
    expect text.contains(screen, "BANDWHICH") to be yes
    expect text.contains(screen, "12:00:00") to be yes
    expect text.contains(screen, "eth0") to be yes
    expect text.contains(screen, "600 B/s") to be yes
    expect text.contains(screen, "3 conns") to be yes
    expect text.contains(screen, "2 procs") to be yes
    expect text.contains(screen, "PROCESS") to be yes
    expect text.contains(screen, "> ") to be yes
    expect text.contains(screen, "beta") to be yes
    expect text.contains(screen, "Selected 1 of 2") to be yes
end
test "bandwhich: render_screen shows the connection table"
    import bandwhich_core
    set connection to {protocol: "tcp", family: "ipv4", local_ip: "10.0.0.2", local_port: 5000, remote_ip: "8.8.8.8", remote_port: 443, state: "01", state_text: "ESTABLISHED", tx_queue: 0, rx_queue: 0, uid: 1000, inode: 1, pid: 10, process: "alpha", active: yes, weight: 1, rx_rate: 500, tx_rate: 1000}
    set report to {seconds: 1, time_text: "12:00:00", interfaces: [], connections: [connection], processes: [], totals: {rx_rate: 500, tx_rate: 1000}, active_connections: 1, process_count: 0}
    set state to bandwhich_core.initial_state(20)
    set state.tab to "connections"
    set screen to bandwhich_core.render_screen(report, state)
    expect text.contains(screen, "PROTO") to be yes
    expect text.contains(screen, "TCP") to be yes
    expect text.contains(screen, "ESTABLISHED") to be yes
    expect text.contains(screen, "10.0.0.2:5000") to be yes
    expect text.contains(screen, "8.8.8.8:443") to be yes
    expect text.contains(screen, "alpha") to be yes
end
test "bandwhich: render_screen handles empty panels and help"
    import bandwhich_core
    set report to {seconds: 0, time_text: "00:00:00", interfaces: [], connections: [], processes: [], totals: {rx_rate: 0, tx_rate: 0}, active_connections: 0, process_count: 0}
    set state to bandwhich_core.initial_state(10)
    set state.show_help to yes
    set screen to bandwhich_core.render_screen(report, state)
    expect text.contains(screen, "no active processes") to be yes
    expect text.contains(screen, "Selected 1 of 0") to be yes
    expect text.contains(screen, "switch panel") to be yes
    set state.tab to "connections"
    set screen to bandwhich_core.render_screen(report, state)
    expect text.contains(screen, "no active connections") to be yes
end
test "bandwhich: help_text names the interactive keys"
    import bandwhich_core
    set help to bandwhich_core.help_text(0)
    expect text.contains(help, "app-bandwhich") to be yes
    expect text.contains(help, "--json") to be yes
    expect text.contains(help, "quit") to be yes
end
test "bandwhich: live snapshot reads interfaces and socket tables"
    import bandwhich_core
    set snapshot to bandwhich_core.collect_snapshot(0)
    expect length(snapshot.time_text) to be 8
    expect type_of(snapshot.time_seconds) to be "number"
    expect length(snapshot.interfaces) > 0 to be yes
    expect is_list(snapshot.connections) to be yes
    expect length(snapshot.connections) > 0 to be yes
    set found_interface to no
    for each interface in snapshot.interfaces
        expect length(interface.name) > 0 to be yes
        expect interface.rx_bytes >= 0 to be yes
        expect interface.tx_bytes >= 0 to be yes
        if interface.name is "lo" then
            set found_interface to yes
        end
    end
    expect found_interface to be yes
    set connection to snapshot.connections[0]
    expect is_number(connection.local_port) to be yes
    expect is_number(connection.remote_port) to be yes
    expect is_number(connection.inode) to be yes
    expect text.contains(connection.protocol, "tcp") or text.contains(connection.protocol, "udp") to be yes
end
test "bandwhich: live report keeps every rate non negative"
    import bandwhich_core
    set before to bandwhich_core.collect_snapshot(0)
    set after to bandwhich_core.collect_snapshot(0)
    set report to bandwhich_core.build_report(before, after)
    expect report.seconds >= 0 to be yes
    expect report.totals.rx_rate >= 0 to be yes
    expect report.totals.tx_rate >= 0 to be yes
    expect report.active_connections >= 0 to be yes
    expect report.process_count to be length(report.processes)
    for each interface in report.interfaces
        expect interface.rx_rate >= 0 to be yes
        expect interface.tx_rate >= 0 to be yes
    end
    for each connection in report.connections
        expect connection.rx_rate >= 0 to be yes
        expect connection.tx_rate >= 0 to be yes
    end
    for each process in report.processes
        expect process.rx_rate >= 0 to be yes
        expect process.tx_rate >= 0 to be yes
    end
end
test "bandwhich: live screen render includes real data"
    import bandwhich_core
    set before to bandwhich_core.collect_snapshot(0)
    set after to bandwhich_core.collect_snapshot(0)
    set report to bandwhich_core.build_report(before, after)
    set screen to bandwhich_core.render_screen(report, bandwhich_core.initial_state(10))
    expect text.contains(screen, "BANDWHICH") to be yes
    expect text.contains(screen, "IFACE") to be yes
    expect text.contains(screen, "RX/s") to be yes
    expect length(screen) > 100 to be yes
end
