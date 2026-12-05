module Bandwhich
    constant APP_NAME to "app-bandwhich"
    constant APP_VERSION to "0.1.0"
    constant HEARTBEAT to "BANDWHICH"
    to is_not_empty(ine_value)
        give back ine_value is not ""
    end
    to is_digits(idg_value)
        give back regex.is_match(idg_value, "^[0-9]+$")
    end
    to split_lines(sln_value)
        give back text.split(sln_value, "\n")
    end
    to split_words(swd_value)
        set swd_normalized to text.replace(swd_value, "\t", " ")
        set swd_normalized to text.replace(swd_normalized, "\r", " ")
        set swd_normalized to text.replace(swd_normalized, "\n", " ")
        give back filter(text.split(swd_normalized, " "), is_not_empty)
    end
    to split_key_value(skv_line)
        set skv_separator to text.index_of(skv_line, ":")
        if skv_separator is nothing then
            give back {key: "", value: ""}
        end
        set skv_key to text.trim(text.slice(skv_line, 0, skv_separator))
        set skv_value to text.trim(text.slice(skv_line, skv_separator + 1, length(skv_line) - skv_separator - 1))
        give back {key: skv_key, value: skv_value}
    end
    to number_at(nma_words, nma_index)
        if nma_index < length(nma_words) then
            set nma_value to nothing
            try
                set nma_value to to_number(nma_words[nma_index])
            catch error
                set nma_value to nothing
            end
            if nma_value is not nothing then
                give back nma_value
            end
        end
        give back 0
    end
    to text_at(txa_words, txa_index, txa_fallback)
        if txa_index < length(txa_words) then
            give back txa_words[txa_index]
        end
        give back txa_fallback
    end
    to clamp(clp_value, clp_low, clp_high)
        if clp_value < clp_low then
            give back clp_low
        end
        if clp_value > clp_high then
            give back clp_high
        end
        give back clp_value
    end
    to smaller(sml_left, sml_right)
        if sml_left < sml_right then
            give back sml_left
        end
        give back sml_right
    end
    to larger(lgr_left, lgr_right)
        if lgr_left > lgr_right then
            give back lgr_left
        end
        give back lgr_right
    end
    to char_at(cha_value, cha_index)
        if cha_index < 0 or cha_index >= length(cha_value) then
            give back ""
        end
        give back text.slice(cha_value, cha_index, 1)
    end
    to hex_digit(hxd_char)
        if length(hxd_char) is not 1 then
            give back nothing
        end
        give back text.index_of("0123456789abcdef", text.lowercase(hxd_char))
    end
    to hex_to_number(hxn_value)
        if not is_text(hxn_value) then
            give back nothing
        end
        set hxn_clean to text.trim(hxn_value)
        if hxn_clean is "" then
            give back nothing
        end
        set hxn_result to 0
        set hxn_index to 0
        while hxn_index < length(hxn_clean)
            set hxn_digit to hex_digit(char_at(hxn_clean, hxn_index))
            if hxn_digit is nothing then
                give back nothing
            end
            set hxn_result to hxn_result * 16 + hxn_digit
            set hxn_index to hxn_index + 1
        end
        give back hxn_result
    end
    to hex_byte(hxb_value)
        set hxb_number to hex_to_number(hxb_value)
        if hxb_number is nothing then
            give back 0
        end
        give back hxb_number
    end
    to contains_number(cnn_values, cnn_wanted)
        for each cnn_value in cnn_values
            if cnn_value is cnn_wanted then
                give back yes
            end
        end
        give back no
    end
    to find_interface(fif_interfaces, fif_name)
        for each fif_interface in fif_interfaces
            if fif_interface.name is fif_name then
                give back fif_interface
            end
        end
        give back nothing
    end
    to find_owner(fow_owners, fow_inode)
        for each fow_owner in fow_owners
            if fow_owner.inode is fow_inode then
                give back fow_owner
            end
        end
        give back nothing
    end
    to find_process_entry(fpe_processes, fpe_pid)
        for each fpe_process in fpe_processes
            if fpe_process.pid is fpe_pid then
                give back fpe_process
            end
        end
        give back nothing
    end
    to sort_records(srt_records, srt_field, srt_descending)
        if length(srt_records) is 0 then
            give back []
        end
        set srt_ordered to sort(srt_records, srt_field)
        if srt_descending is yes then
            give back reverse(srt_ordered)
        end
        give back srt_ordered
    end
    to hex_group_text(hgt_value)
        set hgt_digits to "0123456789abcdef"
        set hgt_working to hgt_value
        if hgt_working < 0 then
            set hgt_working to 0
        end
        set hgt_result to ""
        repeat 4 times
            set hgt_digit to math.floor(hgt_working) % 16
            set hgt_result to text.slice(hgt_digits, hgt_digit, 1) + hgt_result
            set hgt_working to math.floor(hgt_working / 16)
        end
        give back hgt_result
    end
    to ipv6_group_text(igt_value)
        set igt_text to hex_group_text(igt_value)
        set igt_index to 0
        while igt_index < length(igt_text)
            if char_at(igt_text, igt_index) is not "0" then
                break
            end
            set igt_index to igt_index + 1
        end
        if igt_index >= length(igt_text) then
            give back "0"
        end
        give back text.slice(igt_text, igt_index, length(igt_text) - igt_index)
    end
    to format_ipv6_groups(f6g_groups)
        set f6g_best_start to -1
        set f6g_best_length to 0
        set f6g_index to 0
        while f6g_index < length(f6g_groups)
            if f6g_groups[f6g_index] is 0 then
                set f6g_end to f6g_index
                while f6g_end < length(f6g_groups)
                    if f6g_groups[f6g_end] is not 0 then
                        break
                    end
                    set f6g_end to f6g_end + 1
                end
                set f6g_run to f6g_end - f6g_index
                if f6g_run > f6g_best_length then
                    set f6g_best_length to f6g_run
                    set f6g_best_start to f6g_index
                end
                set f6g_index to f6g_end
            else
                set f6g_index to f6g_index + 1
            end
        end
        if f6g_best_length < 2 then
            set f6g_best_start to -1
        end
        if f6g_best_start < 0 then
            set f6g_parts to []
            for each f6g_group in f6g_groups
                set f6g_parts to push(f6g_parts, ipv6_group_text(f6g_group))
            end
            give back text.join(f6g_parts, ":")
        end
        set f6g_left_parts to []
        set f6g_right_parts to []
        set f6g_cursor to 0
        while f6g_cursor < length(f6g_groups)
            if f6g_cursor < f6g_best_start then
                set f6g_left_parts to push(f6g_left_parts, ipv6_group_text(f6g_groups[f6g_cursor]))
            else if f6g_cursor >= f6g_best_start + f6g_best_length then
                set f6g_right_parts to push(f6g_right_parts, ipv6_group_text(f6g_groups[f6g_cursor]))
            end
            set f6g_cursor to f6g_cursor + 1
        end
        give back text.join(f6g_left_parts, ":") + "::" + text.join(f6g_right_parts, ":")
    end
    to parse_ipv4_hex(p4h_raw)
        if length(p4h_raw) is not 8 then
            give back ""
        end
        set p4h_a to hex_byte(text.slice(p4h_raw, 6, 2))
        set p4h_b to hex_byte(text.slice(p4h_raw, 4, 2))
        set p4h_c to hex_byte(text.slice(p4h_raw, 2, 2))
        set p4h_d to hex_byte(text.slice(p4h_raw, 0, 2))
        give back to_text(p4h_a) + "." + to_text(p4h_b) + "." + to_text(p4h_c) + "." + to_text(p4h_d)
    end
    to parse_ipv6_hex(p6h_raw)
        if length(p6h_raw) is not 32 then
            give back ""
        end
        set p6h_bytes to []
        set p6h_word to 0
        while p6h_word < 4
            set p6h_base to p6h_word * 8
            set p6h_bytes to push(p6h_bytes, hex_byte(text.slice(p6h_raw, p6h_base + 6, 2)))
            set p6h_bytes to push(p6h_bytes, hex_byte(text.slice(p6h_raw, p6h_base + 4, 2)))
            set p6h_bytes to push(p6h_bytes, hex_byte(text.slice(p6h_raw, p6h_base + 2, 2)))
            set p6h_bytes to push(p6h_bytes, hex_byte(text.slice(p6h_raw, p6h_base, 2)))
            set p6h_word to p6h_word + 1
        end
        set p6h_mapped to yes
        set p6h_mapped_index to 0
        while p6h_mapped_index < 10
            if p6h_bytes[p6h_mapped_index] is not 0 then
                set p6h_mapped to no
            end
            set p6h_mapped_index to p6h_mapped_index + 1
        end
        if p6h_mapped is yes and p6h_bytes[10] is 255 and p6h_bytes[11] is 255 then
            give back "::ffff:" + to_text(p6h_bytes[12]) + "." + to_text(p6h_bytes[13]) + "." + to_text(p6h_bytes[14]) + "." + to_text(p6h_bytes[15])
        end
        set p6h_groups to []
        set p6h_group_index to 0
        while p6h_group_index < 8
            set p6h_high to p6h_bytes[p6h_group_index * 2]
            set p6h_low to p6h_bytes[p6h_group_index * 2 + 1]
            set p6h_groups to push(p6h_groups, p6h_high * 256 + p6h_low)
            set p6h_group_index to p6h_group_index + 1
        end
        give back format_ipv6_groups(p6h_groups)
    end
    to parse_endpoint(pen_raw)
        set pen_separator to text.last_index_of(pen_raw, ":")
        if pen_separator is nothing then
            give back {ip: "", port: 0, family: "unknown"}
        end
        set pen_ip_hex to text.slice(pen_raw, 0, pen_separator)
        set pen_port_hex to text.slice(pen_raw, pen_separator + 1, length(pen_raw) - pen_separator - 1)
        set pen_port to hex_to_number(pen_port_hex)
        if pen_port is nothing then
            set pen_port to 0
        end
        if length(pen_ip_hex) is 8 then
            give back {ip: parse_ipv4_hex(pen_ip_hex), port: pen_port, family: "ipv4"}
        end
        if length(pen_ip_hex) is 32 then
            give back {ip: parse_ipv6_hex(pen_ip_hex), port: pen_port, family: "ipv6"}
        end
        give back {ip: pen_ip_hex, port: pen_port, family: "unknown"}
    end
    to state_name(stn_code)
        if stn_code is "01" then
            give back "ESTABLISHED"
        else if stn_code is "02" then
            give back "SYN_SENT"
        else if stn_code is "03" then
            give back "SYN_RECV"
        else if stn_code is "04" then
            give back "FIN_WAIT1"
        else if stn_code is "05" then
            give back "FIN_WAIT2"
        else if stn_code is "06" then
            give back "TIME_WAIT"
        else if stn_code is "07" then
            give back "CLOSE"
        else if stn_code is "08" then
            give back "CLOSE_WAIT"
        else if stn_code is "09" then
            give back "LAST_ACK"
        else if stn_code is "0A" then
            give back "LISTEN"
        else if stn_code is "0B" then
            give back "CLOSING"
        else if stn_code is "0C" then
            give back "NEW_SYN_RECV"
        end
        give back "UNKNOWN"
    end
    to parse_net_dev(pnd_text)
        set pnd_interfaces to []
        for each pnd_line in split_lines(pnd_text)
            set pnd_separator to text.index_of(pnd_line, ":")
            if pnd_separator is not nothing then
                set pnd_name to text.trim(text.slice(pnd_line, 0, pnd_separator))
                set pnd_values to split_words(text.slice(pnd_line, pnd_separator + 1, length(pnd_line) - pnd_separator - 1))
                if pnd_name is not "" and length(pnd_values) >= 12 then
                    set pnd_interface to {name: pnd_name, rx_bytes: number_at(pnd_values, 0), rx_packets: number_at(pnd_values, 1), rx_errors: number_at(pnd_values, 2), rx_dropped: number_at(pnd_values, 3), tx_bytes: number_at(pnd_values, 8), tx_packets: number_at(pnd_values, 9), tx_errors: number_at(pnd_values, 10), tx_dropped: number_at(pnd_values, 11)}
                    set pnd_interfaces to push(pnd_interfaces, pnd_interface)
                end
            end
        end
        give back pnd_interfaces
    end
    to parse_net_table(pnt_text, pnt_protocol, pnt_family)
        set pnt_connections to []
        for each pnt_line in split_lines(pnt_text)
            set pnt_words to split_words(pnt_line)
            if length(pnt_words) >= 11 then
                if text.ends_with(pnt_words[0], ":") then
                    set pnt_local to parse_endpoint(pnt_words[1])
                    set pnt_remote to parse_endpoint(pnt_words[2])
                    set pnt_queues to text.split(pnt_words[4], ":")
                    set pnt_tx_queue to 0
                    set pnt_rx_queue to 0
                    if length(pnt_queues) >= 2 then
                        set pnt_tx_value to hex_to_number(pnt_queues[0])
                        set pnt_rx_value to hex_to_number(pnt_queues[1])
                        if pnt_tx_value is not nothing then
                            set pnt_tx_queue to pnt_tx_value
                        end
                        if pnt_rx_value is not nothing then
                            set pnt_rx_queue to pnt_rx_value
                        end
                    end
                    set pnt_state to text_at(pnt_words, 3, "")
                    set pnt_connection to {protocol: pnt_protocol, family: pnt_family, local_ip: pnt_local.ip, local_port: pnt_local.port, remote_ip: pnt_remote.ip, remote_port: pnt_remote.port, state: pnt_state, state_text: state_name(pnt_state), tx_queue: pnt_tx_queue, rx_queue: pnt_rx_queue, uid: number_at(pnt_words, 7), inode: number_at(pnt_words, 9), pid: 0, process: "unknown"}
                    set pnt_connections to push(pnt_connections, pnt_connection)
                end
            end
        end
        give back pnt_connections
    end
    to parse_fdinfo_inode(pfi_text)
        for each pfi_line in split_lines(pfi_text)
            set pfi_pair to split_key_value(pfi_line)
            if pfi_pair.key is "ino" then
                set pfi_value to nothing
                try
                    set pfi_value to to_number(pfi_pair.value)
                catch error
                    set pfi_value to nothing
                end
                give back pfi_value
            end
        end
        give back nothing
    end
    to parse_socket_link(psl_value)
        if not text.starts_with(psl_value, "socket:[") then
            give back nothing
        end
        if not text.ends_with(psl_value, "]") then
            give back nothing
        end
        set psl_inner to text.slice(psl_value, 8, length(psl_value) - 9)
        set psl_inode to nothing
        try
            set psl_inode to to_number(psl_inner)
        catch error
            set psl_inode to nothing
        end
        give back psl_inode
    end
    to connection_key(cky_connection)
        give back cky_connection.protocol + "|" + cky_connection.local_ip + ":" + to_text(cky_connection.local_port) + "|" + cky_connection.remote_ip + ":" + to_text(cky_connection.remote_port) + "|" + to_text(cky_connection.inode)
    end
    to is_loopback_ip(ili_ip)
        if ili_ip is "::1" then
            give back yes
        end
        if text.starts_with(ili_ip, "127.") then
            give back yes
        end
        if text.starts_with(ili_ip, "::ffff:127.") then
            give back yes
        end
        give back no
    end
    to is_loopback_connection(ilc_connection)
        if is_loopback_ip(ilc_connection.local_ip) is yes then
            give back yes
        end
        give back is_loopback_ip(ilc_connection.remote_ip)
    end
    to is_active_connection(iac_connection)
        if iac_connection.remote_port is 0 then
            give back no
        end
        if iac_connection.state is "0A" then
            give back no
        end
        give back yes
    end
    to connection_weight(cwt_connection)
        set cwt_pending to cwt_connection.tx_queue + cwt_connection.rx_queue
        if cwt_pending < 0 then
            set cwt_pending to 0
        end
        give back 1 + cwt_pending
    end
    to read_process_name(rpn_pid)
        set rpn_name to ""
        try
            set rpn_name to text.trim(files.read("/proc/" + rpn_pid + "/comm"))
        catch error
            set rpn_name to ""
        end
        if rpn_name is "" then
            try
                set rpn_cmdline to files.read("/proc/" + rpn_pid + "/cmdline")
                set rpn_parts to filter(text.split(rpn_cmdline, bytes.text([0])), is_not_empty)
                if length(rpn_parts) > 0 then
                    set rpn_name to rpn_parts[0]
                end
            catch error
                set rpn_name to ""
            end
        end
        if rpn_name is "" then
            set rpn_name to "pid " + rpn_pid
        end
        give back rpn_name
    end
    to collect_socket_owners(cso_connections)
        set cso_owners to []
        set cso_inodes to []
        for each cso_connection in cso_connections
            if contains_number(cso_inodes, cso_connection.inode) is no then
                set cso_inodes to push(cso_inodes, cso_connection.inode)
            end
        end
        if length(cso_inodes) is 0 then
            give back cso_owners
        end
        set cso_pids to []
        try
            set cso_pids to path.list("/proc")
        catch error
            set cso_pids to []
        end
        for each cso_pid in cso_pids
            if is_digits(cso_pid) then
                set cso_fd_dir to "/proc/" + cso_pid + "/fdinfo"
                set cso_fds to []
                try
                    set cso_fds to path.list(cso_fd_dir)
                catch error
                    set cso_fds to []
                end
                for each cso_fd in cso_fds
                    if is_digits(cso_fd) then
                        set cso_text to nothing
                        try
                            set cso_text to files.read(cso_fd_dir + "/" + cso_fd)
                        catch error
                            set cso_text to nothing
                        end
                        if cso_text is not nothing then
                            set cso_inode to parse_fdinfo_inode(cso_text)
                            if cso_inode is not nothing and contains_number(cso_inodes, cso_inode) then
                                if find_owner(cso_owners, cso_inode) is nothing then
                                    set cso_owner to {inode: cso_inode, pid: to_number(cso_pid), name: read_process_name(cso_pid)}
                                    set cso_owners to push(cso_owners, cso_owner)
                                end
                            end
                        end
                    end
                end
            end
        end
        give back cso_owners
    end
    to collect_interfaces(cin_marker)
        set cin_text to ""
        try
            set cin_text to files.read("/proc/net/dev")
        catch error
            give back []
        end
        give back parse_net_dev(cin_text)
    end
    to collect_connections(cco_marker)
        set cco_connections to []
        set cco_files to [{path: "/proc/net/tcp", protocol: "tcp", family: "ipv4"}, {path: "/proc/net/tcp6", protocol: "tcp", family: "ipv6"}, {path: "/proc/net/udp", protocol: "udp", family: "ipv4"}, {path: "/proc/net/udp6", protocol: "udp", family: "ipv6"}]
        for each cco_file in cco_files
            set cco_text to nothing
            try
                set cco_text to files.read(cco_file.path)
            catch error
                set cco_text to nothing
            end
            if cco_text is not nothing then
                for each cco_connection in parse_net_table(cco_text, cco_file.protocol, cco_file.family)
                    set cco_connections to push(cco_connections, cco_connection)
                end
            end
        end
        set cco_owners to collect_socket_owners(cco_connections)
        set cco_owned to []
        for each cco_connection in cco_connections
            set cco_pid to 0
            set cco_process to "unknown"
            for each cco_owner in cco_owners
                if cco_connection.inode is cco_owner.inode then
                    set cco_pid to cco_owner.pid
                    set cco_process to cco_owner.name
                end
            end
            set cco_record to {protocol: cco_connection.protocol, family: cco_connection.family, local_ip: cco_connection.local_ip, local_port: cco_connection.local_port, remote_ip: cco_connection.remote_ip, remote_port: cco_connection.remote_port, state: cco_connection.state, state_text: cco_connection.state_text, tx_queue: cco_connection.tx_queue, rx_queue: cco_connection.rx_queue, uid: cco_connection.uid, inode: cco_connection.inode, pid: cco_pid, process: cco_process}
            set cco_owned to push(cco_owned, cco_record)
        end
        give back cco_owned
    end
    to collect_snapshot(csn_marker)
        set csn_clock to time.now()
        set csn_seconds to csn_clock.seconds + csn_clock.nanoseconds / 1000000000
        give back {time_seconds: csn_seconds, time_text: time.format(csn_clock.seconds, "%H:%M:%S"), interfaces: collect_interfaces(0), connections: collect_connections(0)}
    end
    to elapsed_seconds(els_previous, els_current)
        set els_value to els_current.time_seconds - els_previous.time_seconds
        if els_value < 0 then
            give back 0
        end
        give back els_value
    end
    to compute_interface_rates(cir_previous, cir_current, cir_seconds)
        set cir_rates to []
        for each cir_interface in cir_current
            set cir_before to find_interface(cir_previous, cir_interface.name)
            set cir_rx_delta to 0
            set cir_tx_delta to 0
            if cir_before is not nothing then
                set cir_rx_delta to cir_interface.rx_bytes - cir_before.rx_bytes
                set cir_tx_delta to cir_interface.tx_bytes - cir_before.tx_bytes
                if cir_rx_delta < 0 then
                    set cir_rx_delta to 0
                end
                if cir_tx_delta < 0 then
                    set cir_tx_delta to 0
                end
            end
            set cir_rx_rate to 0
            set cir_tx_rate to 0
            if cir_seconds > 0 then
                set cir_rx_rate to cir_rx_delta / cir_seconds
                set cir_tx_rate to cir_tx_delta / cir_seconds
            end
            set cir_rate to {name: cir_interface.name, rx_bytes: cir_interface.rx_bytes, tx_bytes: cir_interface.tx_bytes, rx_delta: cir_rx_delta, tx_delta: cir_tx_delta, rx_rate: cir_rx_rate, tx_rate: cir_tx_rate}
            set cir_rates to push(cir_rates, cir_rate)
        end
        give back cir_rates
    end
    to total_rates(trt_interfaces)
        set trt_rx to 0
        set trt_tx to 0
        for each trt_interface in trt_interfaces
            set trt_rx to trt_rx + trt_interface.rx_rate
            set trt_tx to trt_tx + trt_interface.tx_rate
        end
        give back {rx_rate: trt_rx, tx_rate: trt_tx}
    end
    to scope_rates(scp_interfaces)
        set scp_loopback to {rx_rate: 0, tx_rate: 0}
        set scp_external to {rx_rate: 0, tx_rate: 0}
        for each scp_interface in scp_interfaces
            if scp_interface.name is "lo" then
                set scp_loopback to {rx_rate: scp_interface.rx_rate, tx_rate: scp_interface.tx_rate}
            else
                set scp_external.rx_rate to scp_external.rx_rate + scp_interface.rx_rate
                set scp_external.tx_rate to scp_external.tx_rate + scp_interface.tx_rate
            end
        end
        give back {loopback: scp_loopback, external: scp_external}
    end
    to sum_connection_weights(scw_connections)
        set scw_total to 0
        for each scw_connection in scw_connections
            set scw_total to scw_total + connection_weight(scw_connection)
        end
        give back scw_total
    end
    to process_entries(ppe_connections)
        set ppe_processes to []
        set ppe_seen to []
        for each ppe_connection in ppe_connections
            if ppe_connection.active is yes and ppe_connection.pid > 0 then
                set ppe_found to no
                for each ppe_pid in ppe_seen
                    if ppe_pid is ppe_connection.pid then
                        set ppe_found to yes
                    end
                end
                if ppe_found is no then
                    set ppe_seen to push(ppe_seen, ppe_connection.pid)
                    set ppe_count to 0
                    set ppe_rx to 0
                    set ppe_tx to 0
                    for each ppe_other in ppe_connections
                        if ppe_other.pid is ppe_connection.pid and ppe_other.active is yes then
                            set ppe_count to ppe_count + 1
                            set ppe_rx to ppe_rx + ppe_other.rx_rate
                            set ppe_tx to ppe_tx + ppe_other.tx_rate
                        end
                    end
                    set ppe_processes to push(ppe_processes, {pid: ppe_connection.pid, name: ppe_connection.process, connections: ppe_count, rx_rate: ppe_rx, tx_rate: ppe_tx})
                end
            end
        end
        give back ppe_processes
    end
    to build_report(brp_previous, brp_current)
        set brp_seconds to elapsed_seconds(brp_previous, brp_current)
        set brp_interfaces to compute_interface_rates(brp_previous.interfaces, brp_current.interfaces, brp_seconds)
        set brp_totals to total_rates(brp_interfaces)
        set brp_scopes to scope_rates(brp_interfaces)
        set brp_loopback_connections to []
        set brp_external_connections to []
        for each brp_connection in brp_current.connections
            if is_active_connection(brp_connection) is yes then
                if is_loopback_connection(brp_connection) is yes then
                    set brp_loopback_connections to push(brp_loopback_connections, brp_connection)
                else
                    set brp_external_connections to push(brp_external_connections, brp_connection)
                end
            end
        end
        set brp_loopback_weight to sum_connection_weights(brp_loopback_connections)
        set brp_external_weight to sum_connection_weights(brp_external_connections)
        set brp_connections to []
        set brp_active_count to 0
        for each brp_connection in brp_current.connections
            set brp_active to is_active_connection(brp_connection)
            set brp_weight to connection_weight(brp_connection)
            set brp_rx_rate to 0
            set brp_tx_rate to 0
            if brp_active is yes then
                set brp_active_count to brp_active_count + 1
                if is_loopback_connection(brp_connection) is yes then
                    if brp_loopback_weight > 0 then
                        set brp_rx_rate to brp_scopes.loopback.rx_rate * brp_weight / brp_loopback_weight
                        set brp_tx_rate to brp_scopes.loopback.tx_rate * brp_weight / brp_loopback_weight
                    end
                else
                    if brp_external_weight > 0 then
                        set brp_rx_rate to brp_scopes.external.rx_rate * brp_weight / brp_external_weight
                        set brp_tx_rate to brp_scopes.external.tx_rate * brp_weight / brp_external_weight
                    end
                end
            end
            set brp_record to {protocol: brp_connection.protocol, family: brp_connection.family, local_ip: brp_connection.local_ip, local_port: brp_connection.local_port, remote_ip: brp_connection.remote_ip, remote_port: brp_connection.remote_port, state: brp_connection.state, state_text: brp_connection.state_text, tx_queue: brp_connection.tx_queue, rx_queue: brp_connection.rx_queue, uid: brp_connection.uid, inode: brp_connection.inode, pid: brp_connection.pid, process: brp_connection.process, active: brp_active, weight: brp_weight, rx_rate: brp_rx_rate, tx_rate: brp_tx_rate}
            set brp_connections to push(brp_connections, brp_record)
        end
        set brp_processes to process_entries(brp_connections)
        give back {seconds: brp_seconds, time_text: brp_current.time_text, interfaces: brp_interfaces, connections: brp_connections, processes: sort_records(brp_processes, "rx_rate", yes), totals: brp_totals, active_connections: brp_active_count, process_count: length(brp_processes)}
    end
    to format_decimal(fdc_value, fdc_places)
        set fdc_factor to 1
        repeat fdc_places times
            set fdc_factor to fdc_factor * 10
        end
        give back to_text(math.round(fdc_value * fdc_factor) / fdc_factor)
    end
    to format_bytes(fby_value)
        set fby_amount to fby_value
        if fby_amount < 0 then
            set fby_amount to 0
        end
        if fby_amount < 1024 then
            give back to_text(math.floor(fby_amount)) + " B"
        end
        if fby_amount < 1048576 then
            give back format_decimal(fby_amount / 1024, 1) + " kB"
        end
        if fby_amount < 1073741824 then
            give back format_decimal(fby_amount / 1048576, 1) + " MB"
        end
        if fby_amount < 1099511627776 then
            give back format_decimal(fby_amount / 1073741824, 1) + " GB"
        end
        give back format_decimal(fby_amount / 1099511627776, 1) + " TB"
    end
    to format_rate(frt_value)
        give back format_bytes(frt_value) + "/s"
    end
    to bar(bar_percent, bar_width)
        if bar_width <= 0 then
            give back ""
        end
        set bar_filled to math.floor(clamp(bar_percent, 0, 100) / 100 * bar_width)
        set bar_result to ""
        for each bar_column from 1 to bar_width
            if bar_column <= bar_filled then
                set bar_result to bar_result + "="
            else
                set bar_result to bar_result + "-"
            end
        end
        give back bar_result
    end
    to fit(fit_value, fit_width)
        if fit_width <= 0 then
            give back ""
        end
        if length(fit_value) > fit_width then
            give back text.slice(fit_value, 0, fit_width)
        end
        give back text.pad(fit_value, fit_width, " ")
    end
    to fit_right(fgr_value, fgr_width)
        if fgr_width <= 0 then
            give back ""
        end
        set fgr_shortened to fgr_value
        if length(fgr_value) > fgr_width then
            set fgr_shortened to text.slice(fgr_value, 0, fgr_width)
        end
        give back text.align(fgr_shortened, fgr_width, "right")
    end
    to endpoint_text(ept_ip, ept_port)
        if text.contains(ept_ip, ":") then
            give back "[" + ept_ip + "]:" + to_text(ept_port)
        end
        give back ept_ip + ":" + to_text(ept_port)
    end
    to is_connection_visible(icv_connection)
        if icv_connection.active is yes then
            give back yes
        end
        if icv_connection.rx_rate > 0 or icv_connection.tx_rate > 0 then
            give back yes
        end
        give back no
    end
    to initial_state(ins_page_size)
        give back {tab: "processes", selected: 0, offset: 0, page_size: ins_page_size, sort_field: "rx_rate", sort_desc: yes, paused: no, show_help: no, show_all: no, message: "", running: yes}
    end
    to keep_visible(kpv_state, kpv_count)
        if kpv_count <= 0 then
            set kpv_state.selected to 0
            set kpv_state.offset to 0
            give back kpv_state
        end
        set kpv_state.selected to clamp(kpv_state.selected, 0, kpv_count - 1)
        if kpv_state.selected < kpv_state.offset then
            set kpv_state.offset to kpv_state.selected
        end
        if kpv_state.selected >= kpv_state.offset + kpv_state.page_size then
            set kpv_state.offset to kpv_state.selected - kpv_state.page_size + 1
        end
        set kpv_state.offset to clamp(kpv_state.offset, 0, larger(0, kpv_count - kpv_state.page_size))
        give back kpv_state
    end
    to cycle_sort(cys_state)
        if cys_state.tab is "connections" then
            if cys_state.sort_field is "rx_rate" then
                give back {field: "tx_rate", desc: yes}
            else if cys_state.sort_field is "tx_rate" then
                give back {field: "pid", desc: no}
            else if cys_state.sort_field is "pid" then
                give back {field: "protocol", desc: no}
            else if cys_state.sort_field is "protocol" then
                give back {field: "state_text", desc: no}
            end
            give back {field: "rx_rate", desc: yes}
        end
        if cys_state.sort_field is "rx_rate" then
            give back {field: "tx_rate", desc: yes}
        else if cys_state.sort_field is "tx_rate" then
            give back {field: "name", desc: no}
        else if cys_state.sort_field is "name" then
            give back {field: "pid", desc: no}
        else if cys_state.sort_field is "pid" then
            give back {field: "connections", desc: yes}
        end
        give back {field: "rx_rate", desc: yes}
    end
    to apply_key(apk_state, apk_key, apk_count)
        set apk_command to text.lowercase(text.trim(apk_key))
        if apk_command is "q" or apk_command is "quit" or apk_command is "exit" then
            set apk_state.running to no
            give back apk_state
        end
        if apk_command is "tab" or apk_command is "t" then
            if apk_state.tab is "processes" then
                set apk_state.tab to "connections"
            else
                set apk_state.tab to "processes"
            end
            set apk_state.selected to 0
            set apk_state.offset to 0
            set apk_state.sort_field to "rx_rate"
            set apk_state.sort_desc to yes
            set apk_state.message to "Showing " + apk_state.tab
        else if apk_command is "j" or apk_command is "down" then
            set apk_state.selected to apk_state.selected + 1
            set apk_state.message to ""
        else if apk_command is "k" or apk_command is "up" then
            set apk_state.selected to apk_state.selected - 1
            set apk_state.message to ""
        else if apk_command is "g" or apk_command is "home" then
            set apk_state.selected to 0
            set apk_state.message to ""
        else if apk_command is "end" then
            set apk_state.selected to apk_count - 1
            set apk_state.message to ""
        else if apk_command is "next" or apk_command is "pagedown" or apk_command is "pgdn" then
            set apk_state.selected to apk_state.selected + apk_state.page_size
            set apk_state.message to ""
        else if apk_command is "prev" or apk_command is "pageup" or apk_command is "pgup" then
            set apk_state.selected to apk_state.selected - apk_state.page_size
            set apk_state.message to ""
        else if apk_command is "s" or apk_command is "sort" then
            set apk_order to cycle_sort(apk_state)
            set apk_state.sort_field to apk_order.field
            set apk_state.sort_desc to apk_order.desc
            set apk_state.selected to 0
            set apk_state.offset to 0
            set apk_state.message to "Sorted by " + apk_order.field
        else if apk_command is "p" or apk_command is "pause" then
            if apk_state.paused is yes then
                set apk_state.paused to no
                set apk_state.message to "Resumed"
            else
                set apk_state.paused to yes
                set apk_state.message to "Paused"
            end
        else if apk_command is "a" or apk_command is "all" then
            if apk_state.show_all is yes then
                set apk_state.show_all to no
                set apk_state.message to "Active connections only"
            else
                set apk_state.show_all to yes
                set apk_state.message to "Showing all connections"
            end
        else if apk_command is "h" or apk_command is "?" then
            if apk_state.show_help is yes then
                set apk_state.show_help to no
            else
                set apk_state.show_help to yes
            end
            set apk_state.message to ""
        else if apk_command is "c" or apk_command is "clear" then
            set apk_state.message to ""
        else if apk_command is "" or apk_command is "r" or apk_command is "refresh" then
            set apk_state.message to "Refreshed"
        else
            set apk_state.message to "Unknown key: " + apk_command
        end
        give back keep_visible(apk_state, apk_count)
    end
    to rows_for(rwf_report, rwf_state)
        set rwf_rows to rwf_report.processes
        if rwf_state.tab is "connections" then
            set rwf_rows to rwf_report.connections
            if rwf_state.show_all is no then
                set rwf_rows to filter(rwf_rows, is_connection_visible)
            end
        end
        give back sort_records(rwf_rows, rwf_state.sort_field, rwf_state.sort_desc)
    end
    to process_row(pcr_process, pcr_selected)
        set pcr_marker to " "
        if pcr_selected is yes then
            set pcr_marker to ">"
        end
        give back pcr_marker + " " + fit_right(to_text(pcr_process.pid), 7) + " " + fit_right(format_rate(pcr_process.rx_rate), 13) + " " + fit_right(format_rate(pcr_process.tx_rate), 13) + " " + fit_right(to_text(pcr_process.connections), 4) + " " + fit(pcr_process.name, 32)
    end
    to connection_row(ccr_connection, ccr_selected)
        set ccr_marker to " "
        if ccr_selected is yes then
            set ccr_marker to ">"
        end
        give back ccr_marker + " " + fit(text.uppercase(ccr_connection.protocol), 5) + " " + fit_right(to_text(ccr_connection.pid), 7) + " " + fit_right(format_rate(ccr_connection.rx_rate), 11) + " " + fit_right(format_rate(ccr_connection.tx_rate), 11) + " " + fit(endpoint_text(ccr_connection.local_ip, ccr_connection.local_port), 22) + " -> " + fit(endpoint_text(ccr_connection.remote_ip, ccr_connection.remote_port), 22) + " " + fit(ccr_connection.state_text, 12) + " " + fit(ccr_connection.process, 20)
    end
    to interface_row(inr_interface)
        give back fit(inr_interface.name, 12) + " " + fit_right(format_rate(inr_interface.rx_rate), 13) + " " + fit_right(format_rate(inr_interface.tx_rate), 13) + " " + fit_right(format_bytes(inr_interface.rx_delta), 12) + " " + fit_right(format_bytes(inr_interface.tx_delta), 12)
    end
    to ansi_clear(anc_marker)
        set anc_escape to bytes.text([27])
        give back anc_escape + "[2J" + anc_escape + "[H"
    end
    to render_screen(rsc_report, rsc_state)
        set rsc_lines to []
        set rsc_lines to push(rsc_lines, ansi_clear(0))
        set rsc_lines to push(rsc_lines, HEARTBEAT + "  " + rsc_report.time_text + "  RX " + format_rate(rsc_report.totals.rx_rate) + "  TX " + format_rate(rsc_report.totals.tx_rate) + "  " + to_text(rsc_report.active_connections) + " conns  " + to_text(rsc_report.process_count) + " procs")
        set rsc_lines to push(rsc_lines, "IFACE        RX/s          TX/s          RX delta     TX delta")
        set rsc_interface_rows to sort_records(rsc_report.interfaces, "rx_rate", yes)
        set rsc_interface_limit to smaller(4, length(rsc_interface_rows))
        if rsc_interface_limit > 0 then
            for each rsc_index from 0 to rsc_interface_limit - 1
                set rsc_lines to push(rsc_lines, interface_row(rsc_interface_rows[rsc_index]))
            end
        end
        set rsc_lines to push(rsc_lines, "")
        set rsc_tab_text to "TAB  [processes]  connections"
        if rsc_state.tab is "connections" then
            set rsc_tab_text to "TAB  processes  [connections]"
        end
        set rsc_lines to push(rsc_lines, rsc_tab_text + "   sort=" + rsc_state.sort_field)
        if rsc_state.paused is yes then
            set rsc_lines to push(rsc_lines, "PAUSED")
        end
        set rsc_rows to rows_for(rsc_report, rsc_state)
        if rsc_state.tab is "connections" then
            set rsc_lines to push(rsc_lines, "  " + fit("PROTO", 5) + " " + fit_right("PID", 7) + " " + fit_right("RX/s", 11) + " " + fit_right("TX/s", 11) + " " + fit("LOCAL", 22) + " -> " + fit("REMOTE", 22) + " " + fit("STATE", 12) + " PROCESS")
            if length(rsc_rows) is 0 then
                set rsc_lines to push(rsc_lines, "  (no active connections)")
            else
                set rsc_last to smaller(rsc_state.offset + rsc_state.page_size - 1, length(rsc_rows) - 1)
                for each rsc_index from rsc_state.offset to rsc_last
                    set rsc_lines to push(rsc_lines, connection_row(rsc_rows[rsc_index], rsc_index is rsc_state.selected))
                end
            end
        else
            set rsc_lines to push(rsc_lines, "  " + fit_right("PID", 7) + " " + fit_right("RX/s", 13) + " " + fit_right("TX/s", 13) + " " + fit_right("CONN", 4) + " PROCESS")
            if length(rsc_rows) is 0 then
                set rsc_lines to push(rsc_lines, "  (no active processes)")
            else
                set rsc_last to smaller(rsc_state.offset + rsc_state.page_size - 1, length(rsc_rows) - 1)
                for each rsc_index from rsc_state.offset to rsc_last
                    set rsc_lines to push(rsc_lines, process_row(rsc_rows[rsc_index], rsc_index is rsc_state.selected))
                end
            end
        end
        set rsc_lines to push(rsc_lines, "")
        if rsc_state.show_help is yes then
            set rsc_lines to push(rsc_lines, "Keys: tab switch panel, j/down next, k/up previous, g/home first, end last")
            set rsc_lines to push(rsc_lines, "      next/pgdn page down, prev/pgup page up, s sort, a show all")
            set rsc_lines to push(rsc_lines, "      p pause, h/? help, c clear, r/Enter refresh, q quit")
        else
            set rsc_lines to push(rsc_lines, "Keys: tab panel  j/k move  next/prev page  s sort  a all  p pause  h help  q quit")
        end
        set rsc_lines to push(rsc_lines, "Selected " + to_text(rsc_state.selected + 1) + " of " + to_text(length(rsc_rows)) + "  " + rsc_state.message)
        give back text.join(rsc_lines, "\n")
    end
    to help_text(hlt_marker)
        give back APP_NAME + " " + APP_VERSION + " - a Redblue bandwidth monitor\n\nUsage:\n  rb run src/app-bandwhich.rb               interactive monitor\n  rb run src/app-bandwhich.rb --once        print one report\n  rb run src/app-bandwhich.rb --json        print one report as JSON\n  rb run src/app-bandwhich.rb --interval=2  seconds between samples\n  rb run src/app-bandwhich.rb --connections start on the connection panel\n  rb run src/app-bandwhich.rb --all         include idle connections\n\nKeys:\n  tab             switch between processes and connections\n  j/down, k/up    move the selection\n  next/prev       page down or up\n  g/home, end     first or last row\n  s               cycle the sort field\n  a               show or hide idle connections\n  p               pause or resume sampling\n  h/?             toggle help\n  c               clear the status message\n  r/Enter         take a fresh sample\n  q               quit"
    end
    to parse_args(par_arguments)
        set par_options to {once: no, json: no, help: no, interval: 1, page_size: 15, all: no, tab: "processes"}
        for each par_argument in par_arguments
            if par_argument is "--once" or par_argument is "-1" then
                set par_options.once to yes
            else if par_argument is "--json" then
                set par_options.json to yes
                set par_options.once to yes
            else if par_argument is "--help" or par_argument is "-h" then
                set par_options.help to yes
            else if par_argument is "--all" then
                set par_options.all to yes
            else if par_argument is "--connections" or par_argument is "-c" then
                set par_options.tab to "connections"
            else if par_argument is "--processes" then
                set par_options.tab to "processes"
            else if text.starts_with(par_argument, "--interval=") then
                set par_interval to nothing
                try
                    set par_interval to to_number(text.slice(par_argument, 11, length(par_argument) - 11))
                catch error
                    set par_interval to nothing
                end
                if par_interval is not nothing and par_interval > 0 then
                    set par_options.interval to par_interval
                end
            else if text.starts_with(par_argument, "--page-size=") then
                set par_page_size to nothing
                try
                    set par_page_size to to_number(text.slice(par_argument, 12, length(par_argument) - 12))
                catch error
                    set par_page_size to nothing
                end
                if par_page_size is not nothing and par_page_size > 0 then
                    set par_options.page_size to math.floor(par_page_size)
                end
            end
        end
        give back par_options
    end
    to run_once(ron_options)
        set ron_previous to collect_snapshot(0)
        if ron_options.interval > 0 then
            time.sleep(ron_options.interval)
        end
        set ron_current to collect_snapshot(0)
        set ron_report to build_report(ron_previous, ron_current)
        if ron_options.json is yes then
            say json.stringify(ron_report)
            give back nothing
        end
        set ron_state to initial_state(ron_options.page_size)
        set ron_state.show_all to ron_options.all
        set ron_state.tab to ron_options.tab
        say render_screen(ron_report, ron_state)
        give back nothing
    end
    to run_tui(rtu_options)
        set rtu_previous to collect_snapshot(0)
        if rtu_options.interval > 0 then
            time.sleep(rtu_options.interval)
        end
        set rtu_current to collect_snapshot(0)
        set rtu_report to build_report(rtu_previous, rtu_current)
        set rtu_state to initial_state(rtu_options.page_size)
        set rtu_state.show_all to rtu_options.all
        set rtu_state.tab to rtu_options.tab
        while rtu_state.running is yes
            say render_screen(rtu_report, rtu_state)
            print "> "
            set rtu_key to ""
            try
                set rtu_key to input()
            catch error
                set rtu_key to "q"
            end
            set rtu_count to length(rows_for(rtu_report, rtu_state))
            set rtu_state to apply_key(rtu_state, rtu_key, rtu_count)
            if rtu_state.running is yes and rtu_state.paused is no then
                set rtu_previous to rtu_current
                if rtu_options.interval > 0 then
                    time.sleep(rtu_options.interval)
                end
                set rtu_current to collect_snapshot(0)
                set rtu_report to build_report(rtu_previous, rtu_current)
            end
        end
        say "Goodbye."
        give back nothing
    end
    to main(mna_arguments)
        set mna_options to parse_args(mna_arguments)
        if mna_options.help is yes then
            say help_text(0)
            give back nothing
        end
        if mna_options.once is yes then
            run_once(mna_options)
            give back nothing
        end
        run_tui(mna_options)
    end
    export all
end
