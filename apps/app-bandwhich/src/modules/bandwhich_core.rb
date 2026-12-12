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
    to record_has_field(rhf_record, rhf_field)
        if is_record(rhf_record) is no then
            give back no
        end
        for each rhf_key in keys(rhf_record)
            if rhf_key is rhf_field then
                give back yes
            end
        end
        give back no
    end
    to records_have_field(rcf_records, rcf_field)
        for each rcf_record in rcf_records
            if record_has_field(rcf_record, rcf_field) is no then
                give back no
            end
        end
        give back yes
    end
    to record_field_value(rfv_record, rfv_field)
        if is_record(rfv_record) is no then
            give back nothing
        end
        for each rfv_key in keys(rfv_record)
            if rfv_key is rfv_field then
                give back collections.field(rfv_record, rfv_key)
            end
        end
        give back nothing
    end
    to sort_kind(srt_values)
        set srt_has_number to no
        for each srt_value in srt_values
            if srt_value is not nothing then
                if type_of(srt_value) is "number" then
                    set srt_has_number to yes
                end
            end
        end
        if srt_has_number is yes then
            give back "number"
        end
        give back "text"
    end
    to sort_value(srt_value, srt_kind)
        if srt_kind is "number" then
            if is_number(srt_value) is yes then
                give back srt_value
            end
            give back 0
        end
        if srt_value is nothing then
            give back ""
        end
        if is_text(srt_value) is yes then
            give back srt_value
        end
        give back to_text(srt_value)
    end
    to sort_records(srt_records, srt_field, srt_descending)
        if length(srt_records) is 0 then
            give back []
        end
        set srt_effective to srt_field
        if records_have_field(srt_records, srt_effective) is no then
            set srt_effective to ""
            set srt_candidates to ["rx_rate", "tx_rate", "name", "pid", "connections", "process", "host", "remote_ip", "local_port", "protocol", "state_text", "active"]
            for each srt_candidate in srt_candidates
                if srt_effective is "" and records_have_field(srt_records, srt_candidate) is yes then
                    set srt_effective to srt_candidate
                end
            end
            if srt_effective is "" then
                give back srt_records
            end
        end
        set srt_values to []
        for each srt_record in srt_records
            set srt_values to push(srt_values, record_field_value(srt_record, srt_effective))
        end
        set srt_kind to sort_kind(srt_values)
        set srt_wrapped to []
        for each srt_record in srt_records
            set srt_key to sort_value(record_field_value(srt_record, srt_effective), srt_kind)
            set srt_wrapped to push(srt_wrapped, {sort_key: srt_key, sort_record: srt_record})
        end
        set srt_ordered to sort(srt_wrapped, "sort_key")
        if srt_descending is yes then
            set srt_ordered to reverse(srt_ordered)
        end
        set srt_result to []
        for each srt_wrapper in srt_ordered
            set srt_result to push(srt_result, srt_wrapper.sort_record)
        end
        give back srt_result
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
        if is_text(ili_ip) is no then
            give back no
        end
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
        set ilc_local to record_field_value(ilc_connection, "local_ip")
        set ilc_remote to record_field_value(ilc_connection, "remote_ip")
        if is_loopback_ip(ilc_local) is yes then
            give back yes
        end
        give back is_loopback_ip(ilc_remote)
    end
    to is_active_connection(iac_connection)
        set iac_remote_port to record_field_value(iac_connection, "remote_port")
        if is_number(iac_remote_port) is no then
            set iac_remote_port to 0
        end
        if iac_remote_port is 0 then
            give back no
        end
        set iac_state to record_field_value(iac_connection, "state")
        if iac_state is "0A" then
            give back no
        end
        give back yes
    end
    to connection_weight(cwt_connection)
        set cwt_tx to record_field_value(cwt_connection, "tx_queue")
        set cwt_rx to record_field_value(cwt_connection, "rx_queue")
        if is_number(cwt_tx) is no then
            set cwt_tx to 0
        end
        if is_number(cwt_rx) is no then
            set cwt_rx to 0
        end
        set cwt_pending to cwt_tx + cwt_rx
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
            set brp_record to {protocol: brp_connection.protocol, family: brp_connection.family, local_ip: brp_connection.local_ip, local_port: brp_connection.local_port, remote_ip: brp_connection.remote_ip, remote_port: brp_connection.remote_port, state: brp_connection.state, state_text: brp_connection.state_text, tx_queue: brp_connection.tx_queue, rx_queue: brp_connection.rx_queue, uid: brp_connection.uid, inode: brp_connection.inode, pid: brp_connection.pid, process: brp_connection.process, host: "", active: brp_active, weight: brp_weight, rx_rate: brp_rx_rate, tx_rate: brp_tx_rate}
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
    // ---- capture, DNS, history and filtering helpers --------------------
    to dns_new_state()
        import bandwhich_protocol
        give back bandwhich_protocol.bp_dns_default()
    end
    to dns_read_hosts(hosts_path)
        import bandwhich_protocol
        set drh_text to ""
        try
            set drh_text to files.read(hosts_path)
        catch error
            set drh_text to ""
        end
        give back bandwhich_protocol.bp_parse_hosts(drh_text)
    end
    to dns_enrich_report(der_report, der_state, der_now, der_limit, der_hosts)
        import bandwhich_protocol
        set der_result to bandwhich_protocol.bp_dns_enrich(der_state, der_report.connections, der_now, der_limit, der_hosts)
        set der_report.connections to der_result.connections
        set der_report.dns_pending to der_result.pending
        set der_report.dns_resolved to der_result.resolved
        give back {report: der_report, state: der_result.state, requested: der_result.requested, resolved: der_result.resolved}
    end
    to history_new_state(ttl_seconds, max_entries)
        import bandwhich_protocol
        give back bandwhich_protocol.bp_empty_history(ttl_seconds, max_entries)
    end
    to history_update_report(hur_report, hur_state, hur_now, hur_seconds)
        import bandwhich_protocol
        set hur_work to bandwhich_protocol.bp_track_connections(hur_state, hur_report.connections, hur_now, hur_seconds)
        set hur_report.history_connections to bandwhich_protocol.bp_history_records(hur_work, hur_now, no)
        set hur_report.retained_connections to length(hur_report.history_connections)
        set hur_report.history_expired to hur_work.expired
        give back {report: hur_report, state: hur_work}
    end
    to interface_diff(ifd_previous, ifd_current)
        import bandwhich_protocol
        set ifd_diff to bandwhich_protocol.bp_diff_interfaces(ifd_previous, ifd_current)
        give back {diff: ifd_diff, message: bandwhich_protocol.bp_interface_event(ifd_diff)}
    end
    to capture_diagnostics()
        import bandwhich_protocol
        set cgd_proc to files.exists("/proc/net/dev")
        set cgd_bpf to files.exists("/dev/bpf0")
        set cgd_platform to bandwhich_protocol.bp_platform(cgd_proc, cgd_bpf)
        set cgd_errors to []
        set cgd_interfaces to []
        set cgd_connections to []
        if cgd_platform is "linux" then
            set cgd_sources to ["/proc/net/dev", "/proc/net/tcp", "/proc/net/tcp6", "/proc/net/udp", "/proc/net/udp6"]
            for each cgd_source in cgd_sources
                if files.exists(cgd_source) is yes then
                    try
                        set cgd_text to files.read(cgd_source)
                        if text.ends_with(cgd_source, "/dev") then
                            set cgd_interfaces to parse_net_dev(cgd_text)
                        end
                    catch error of Error cgd_problem
                        set cgd_errors to push(cgd_errors, bandwhich_protocol.bp_capture_error(cgd_source, to_text(cgd_problem.message)))
                    end
                end
            end
        end
        try
            set cgd_connections to collect_connections(0)
        catch error
            set cgd_connections to []
        end
        set cgd_status to bandwhich_protocol.bp_capture_status(cgd_platform, cgd_interfaces, cgd_connections, cgd_errors)
        give back cgd_status
    end
    // ---- production snapshot and /proc health ---------------------------
    to proc_sources()
        give back ["/proc/net/dev", "/proc/net/tcp", "/proc/net/udp"]
    end
    to proc_source_status(psp_paths)
        set psp_missing to []
        set psp_unreadable to []
        set psp_errors to []
        for each psp_path in psp_paths
            if files.exists(psp_path) is no then
                set psp_missing to push(psp_missing, psp_path)
            else
                try
                    set psp_text to files.read(psp_path)
                    if is_text(psp_text) is no then
                        set psp_unreadable to push(psp_unreadable, psp_path + ": unreadable table")
                        set psp_errors to push(psp_errors, {path: psp_path, message: "unreadable table", permission: no})
                    end
                catch error of Error psp_problem
                    set psp_unreadable to push(psp_unreadable, psp_path + ": " + to_text(psp_problem.message))
                    set psp_errors to push(psp_errors, {path: psp_path, message: to_text(psp_problem.message), permission: no})
                end
            end
        end
        set psp_ok to no
        if length(psp_missing) is 0 and length(psp_errors) is 0 then
            set psp_ok to yes
        end
        set psp_message to "reading kernel network tables from /proc"
        if psp_ok is no then
            set psp_parts to []
            if length(psp_missing) > 0 then
                set psp_parts to push(psp_parts, "missing " + text.join(psp_missing, ", "))
            end
            if length(psp_unreadable) > 0 then
                set psp_parts to push(psp_parts, "unreadable " + text.join(psp_unreadable, "; "))
            end
            set psp_message to "bandwhich: cannot read kernel network tables: " + text.join(psp_parts, "; ") + ". Run on Linux with /proc mounted, or replay a capture with --pcap."
        end
        give back {ok: psp_ok, platform: "linux", mode: "proc", missing: psp_missing, unreadable: psp_unreadable, errors: psp_errors, message: psp_message}
    end
    to snapshot_source_status()
        give back proc_source_status(proc_sources())
    end
    to snapshot_field_number(sfn_record, sfn_field)
        set sfn_value to record_field_value(sfn_record, sfn_field)
        if is_number(sfn_value) is yes then
            give back sfn_value
        end
        give back 0
    end
    to snapshot_field_text(sfn_record, sfn_field)
        set sfn_value to record_field_value(sfn_record, sfn_field)
        if sfn_value is nothing then
            give back ""
        end
        if is_text(sfn_value) is yes then
            give back sfn_value
        end
        give back to_text(sfn_value)
    end
    to snapshot_connection(scn_entry)
        set scn_rx to snapshot_field_number(scn_entry, "rx_bytes")
        set scn_tx to snapshot_field_number(scn_entry, "tx_bytes")
        give back {key: snapshot_field_text(scn_entry, "key"), protocol: snapshot_field_text(scn_entry, "protocol"), family: snapshot_field_text(scn_entry, "family"), local_ip: snapshot_field_text(scn_entry, "local_ip"), local_port: snapshot_field_number(scn_entry, "local_port"), remote_ip: snapshot_field_text(scn_entry, "remote_ip"), remote_port: snapshot_field_number(scn_entry, "remote_port"), process: snapshot_field_text(scn_entry, "process"), host: snapshot_field_text(scn_entry, "host"), pid: snapshot_field_number(scn_entry, "pid"), state: snapshot_field_text(scn_entry, "state"), state_text: snapshot_field_text(scn_entry, "state_text"), inode: snapshot_field_number(scn_entry, "inode"), active: record_field_value(scn_entry, "active"), first_seen: snapshot_field_number(scn_entry, "first_seen"), last_seen: snapshot_field_number(scn_entry, "last_seen"), samples: snapshot_field_number(scn_entry, "samples"), rx_rate: snapshot_field_number(scn_entry, "rx_rate"), tx_rate: snapshot_field_number(scn_entry, "tx_rate"), rx_bytes: scn_rx, tx_bytes: scn_tx, rx_total: scn_rx, tx_total: scn_tx}
    end
    to snapshot_process_totals(spt_process, spt_entries)
        set spt_rx_bytes to 0
        set spt_tx_bytes to 0
        for each spt_entry in spt_entries
            if snapshot_field_number(spt_entry, "pid") is snapshot_field_number(spt_process, "pid") then
                set spt_connection_name to snapshot_field_text(spt_entry, "process")
                set spt_process_name to snapshot_field_text(spt_process, "name")
                if spt_connection_name is spt_process_name or spt_connection_name is "" then
                    set spt_rx_bytes to spt_rx_bytes + snapshot_field_number(spt_entry, "rx_bytes")
                    set spt_tx_bytes to spt_tx_bytes + snapshot_field_number(spt_entry, "tx_bytes")
                end
            end
        end
        give back {rx_bytes: spt_rx_bytes, tx_bytes: spt_tx_bytes}
    end
    to build_snapshot_report(bsr_report, bsr_lru, bsr_generated_at, bsr_options, bsr_status)
        import bandwhich_protocol
        set bsr_interfaces to []
        for each bsr_interface in bsr_report.interfaces
            set bsr_interfaces to push(bsr_interfaces, {name: bsr_interface.name, rx_bytes: bsr_interface.rx_bytes, tx_bytes: bsr_interface.tx_bytes, rx_delta: bsr_interface.rx_delta, tx_delta: bsr_interface.tx_delta, rx_rate: bsr_interface.rx_rate, tx_rate: bsr_interface.tx_rate, rx_packets: snapshot_field_number(bsr_interface, "rx_packets"), tx_packets: snapshot_field_number(bsr_interface, "tx_packets")})
        end
        set bsr_connections to []
        for each bsr_entry in bsr_lru.entries
            set bsr_connections to push(bsr_connections, snapshot_connection(bsr_entry))
        end
        set bsr_processes to []
        for each bsr_process in bsr_report.processes
            set bsr_process_bytes to snapshot_process_totals(bsr_process, bsr_lru.entries)
            set bsr_processes to push(bsr_processes, {pid: snapshot_field_number(bsr_process, "pid"), name: snapshot_field_text(bsr_process, "name"), connections: snapshot_field_number(bsr_process, "connections"), rx_rate: snapshot_field_number(bsr_process, "rx_rate"), tx_rate: snapshot_field_number(bsr_process, "tx_rate"), rx_bytes: bsr_process_bytes.rx_bytes, tx_bytes: bsr_process_bytes.tx_bytes})
        end
        set bsr_kernel_rx to 0
        set bsr_kernel_tx to 0
        for each bsr_kernel_interface in bsr_report.interfaces
            set bsr_kernel_rx to bsr_kernel_rx + snapshot_field_number(bsr_kernel_interface, "rx_delta")
            set bsr_kernel_tx to bsr_kernel_tx + snapshot_field_number(bsr_kernel_interface, "tx_delta")
        end
        set bsr_attributed_rx to bandwhich_protocol.bp_lru_total(bsr_lru, "rx_bytes")
        set bsr_attributed_tx to bandwhich_protocol.bp_lru_total(bsr_lru, "tx_bytes")
        set bsr_tolerance_ratio to 0.05
        set bsr_tolerance_bytes to larger(4096, math.floor(larger(bsr_kernel_rx, bsr_kernel_tx) * bsr_tolerance_ratio))
        set bsr_error_rx to abs(bsr_kernel_rx - bsr_attributed_rx)
        set bsr_error_tx to abs(bsr_kernel_tx - bsr_attributed_tx)
        set bsr_within to yes
        if bsr_error_rx > bsr_tolerance_bytes or bsr_error_tx > bsr_tolerance_bytes then
            set bsr_within to no
        end
        set bsr_capture to record_field_value(bsr_report, "capture")
        if bsr_capture is nothing then
            set bsr_capture to {platform: bsr_status.platform, mode: bsr_status.mode, healthy: bsr_status.ok, permission_denied: no, messages: [], summary: bsr_status.message, recovery: ""}
        end
        give back {schema: "app-bandwhich.snapshot/v1", version: APP_VERSION, generated_at: bsr_generated_at, source: bsr_status.mode, interval_seconds: snapshot_field_number(bsr_report, "seconds"), limits: {max_connections: bsr_options.max_connections, history_ttl: bsr_options.history_ttl, lru_capacity: bsr_lru.capacity, lru_evicted: bsr_lru.evicted}, interfaces: bsr_interfaces, processes: bsr_processes, connections: bsr_connections, totals: {rx_rate: snapshot_field_number(bsr_report.totals, "rx_rate"), tx_rate: snapshot_field_number(bsr_report.totals, "tx_rate"), rx_bytes: bsr_attributed_rx, tx_bytes: bsr_attributed_tx, attributed_rx_bytes: bsr_attributed_rx, attributed_tx_bytes: bsr_attributed_tx, kernel_rx_bytes: bsr_kernel_rx, kernel_tx_bytes: bsr_kernel_tx}, reconciliation: {kernel_rx_bytes: bsr_kernel_rx, kernel_tx_bytes: bsr_kernel_tx, attributed_rx_bytes: bsr_attributed_rx, attributed_tx_bytes: bsr_attributed_tx, tolerance_bytes: bsr_tolerance_bytes, tolerance_ratio: bsr_tolerance_ratio, within_tolerance: bsr_within}, capture: bsr_capture, errors: bsr_status.errors}
    end
    to snapshot_text_connection(stc_connection)
        give back fit(text.uppercase(snapshot_field_text(stc_connection, "protocol")), 5) + " " + fit_right(to_text(snapshot_field_number(stc_connection, "pid")), 7) + " " + fit_right(format_rate(snapshot_field_number(stc_connection, "rx_rate")), 11) + " " + fit_right(format_rate(snapshot_field_number(stc_connection, "tx_rate")), 11) + " " + fit(endpoint_text(snapshot_field_text(stc_connection, "local_ip"), snapshot_field_number(stc_connection, "local_port")), 22) + " -> " + fit(endpoint_text(snapshot_field_text(stc_connection, "remote_ip"), snapshot_field_number(stc_connection, "remote_port")), 22) + " " + fit(snapshot_field_text(stc_connection, "state_text"), 12) + " " + fit(snapshot_field_text(stc_connection, "host"), 20) + " " + fit(snapshot_field_text(stc_connection, "process"), 20) + " " + fit_right(format_bytes(snapshot_field_number(stc_connection, "rx_total")), 12) + " " + fit_right(format_bytes(snapshot_field_number(stc_connection, "tx_total")), 12)
    end
    to snapshot_text_process(stp_process)
        give back fit_right(to_text(snapshot_field_number(stp_process, "pid")), 7) + " " + fit_right(format_rate(snapshot_field_number(stp_process, "rx_rate")), 13) + " " + fit_right(format_rate(snapshot_field_number(stp_process, "tx_rate")), 13) + " " + fit_right(to_text(snapshot_field_number(stp_process, "connections")), 4) + " " + fit(snapshot_field_text(stp_process, "name"), 32) + " " + fit_right(format_bytes(snapshot_field_number(stp_process, "rx_bytes")), 12) + " " + fit_right(format_bytes(snapshot_field_number(stp_process, "tx_bytes")), 12)
    end
    to format_snapshot_text(fst_snapshot)
        set fst_lines to []
        set fst_lines to push(fst_lines, APP_NAME + " snapshot " + snapshot_field_text(fst_snapshot, "schema"))
        set fst_lines to push(fst_lines, "version: " + snapshot_field_text(fst_snapshot, "version") + "  source: " + snapshot_field_text(fst_snapshot, "source") + "  generated_at: " + to_text(snapshot_field_number(fst_snapshot, "generated_at")))
        set fst_totals to record_field_value(fst_snapshot, "totals")
        set fst_reconciliation to record_field_value(fst_snapshot, "reconciliation")
        set fst_lines to push(fst_lines, "totals: RX " + format_rate(snapshot_field_number(fst_totals, "rx_rate")) + " TX " + format_rate(snapshot_field_number(fst_totals, "tx_rate")) + "  bytes RX " + format_bytes(snapshot_field_number(fst_totals, "rx_bytes")) + " TX " + format_bytes(snapshot_field_number(fst_totals, "tx_bytes")))
        set fst_lines to push(fst_lines, "kernel: RX " + format_bytes(snapshot_field_number(fst_totals, "kernel_rx_bytes")) + " TX " + format_bytes(snapshot_field_number(fst_totals, "kernel_tx_bytes")))
        set fst_lines to push(fst_lines, "reconciliation: within_tolerance=" + to_text(record_field_value(fst_reconciliation, "within_tolerance")) + " tolerance_bytes=" + to_text(snapshot_field_number(fst_reconciliation, "tolerance_bytes")) + " tolerance_ratio=" + to_text(snapshot_field_number(fst_reconciliation, "tolerance_ratio")))
        set fst_lines to push(fst_lines, "")
        set fst_lines to push(fst_lines, "interfaces:")
        set fst_interfaces to record_field_value(fst_snapshot, "interfaces")
        if length(fst_interfaces) is 0 then
            set fst_lines to push(fst_lines, "  (none)")
        else
            for each fst_interface in fst_interfaces
                set fst_lines to push(fst_lines, "  " + fit(snapshot_field_text(fst_interface, "name"), 12) + " RX " + fit_right(format_rate(snapshot_field_number(fst_interface, "rx_rate")), 13) + " TX " + fit_right(format_rate(snapshot_field_number(fst_interface, "tx_rate")), 13))
            end
        end
        set fst_lines to push(fst_lines, "")
        set fst_lines to push(fst_lines, "processes:")
        set fst_processes to record_field_value(fst_snapshot, "processes")
        if length(fst_processes) is 0 then
            set fst_lines to push(fst_lines, "  (none)")
        else
            for each fst_process in fst_processes
                set fst_lines to push(fst_lines, "  " + snapshot_text_process(fst_process))
            end
        end
        set fst_lines to push(fst_lines, "")
        set fst_lines to push(fst_lines, "connections:")
        set fst_connections to record_field_value(fst_snapshot, "connections")
        if length(fst_connections) is 0 then
            set fst_lines to push(fst_lines, "  (none)")
        else
            for each fst_connection in fst_connections
                set fst_lines to push(fst_lines, "  " + snapshot_text_connection(fst_connection))
            end
        end
        give back text.join(fst_lines, "\n")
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
    to filter_rows(frl_rows, frl_state, frl_tab)
        import bandwhich_protocol
        set frl_filtered to frl_rows
        set frl_query to ""
        if frl_state.filter is not nothing then
            set frl_query to frl_state.filter
        end
        set frl_host to ""
        if frl_state.host_filter is not nothing then
            set frl_host to frl_state.host_filter
        end
        if frl_tab is "connections" then
            if frl_state.show_all is no and frl_state.show_history is no then
                set frl_filtered to filter(frl_filtered, is_connection_visible)
            end
            if frl_host is not "" then
                set frl_filtered to bandwhich_protocol.bp_filter_hosts(frl_filtered, frl_host)
            end
            if frl_query is not "" then
                set frl_filtered to bandwhich_protocol.bp_filter_connections(frl_filtered, frl_query)
            end
        else
            if frl_query is not "" then
                set frl_filtered to bandwhich_protocol.bp_filter_processes(frl_filtered, frl_query)
            end
        end
        give back frl_filtered
    end
    to normalize_sort_field(nsf_field, nsf_fallback)
        import bandwhich_protocol
        give back bandwhich_protocol.bp_normalize_sort(nsf_field, nsf_fallback)
    end
    to pcap_report_from_text(prt_text, prt_local_ips, prt_max_records, prt_now)
        import bandwhich_protocol
        set prt_parsed to bandwhich_protocol.bp_parse_pcap(prt_text, prt_max_records)
        if prt_parsed.ok is no then
            give back {ok: no, error: prt_parsed.reason, report: nothing, parsed: prt_parsed}
        end
        set prt_packets to bandwhich_protocol.bp_pcap_packets(prt_parsed)
        set prt_seconds to bandwhich_protocol.bp_pcap_duration(prt_packets)
        if prt_seconds <= 0 then
            set prt_seconds to 1
        end
        set prt_flows to bandwhich_protocol.bp_aggregate_flows(prt_packets, prt_local_ips)
        set prt_connections to bandwhich_protocol.bp_add_flow_rates(prt_flows, prt_seconds)
        set prt_rx to 0
        set prt_tx to 0
        for each prt_connection in prt_connections
            set prt_rx to prt_rx + prt_connection.rx_rate
            set prt_tx to prt_tx + prt_connection.tx_rate
        end
        set prt_report to {seconds: prt_seconds, time_text: time.format(time.now().seconds, "%H:%M:%S"), interfaces: [], connections: prt_connections, processes: [], totals: {rx_rate: prt_rx, tx_rate: prt_tx}, active_connections: length(prt_connections), process_count: 0, interface_events: {added: [], removed: [], reset: [], added_count: 0, removed_count: 0, reset_count: 0}, history_connections: [], retained_connections: 0, capture: {platform: "pcap", mode: "pcap", healthy: yes, permission_denied: no, messages: [], summary: "capturing from pcap", recovery: ""}, pcap: {packet_count: prt_parsed.packet_count, byte_count: prt_parsed.byte_count, linktype: prt_parsed.linktype, truncated: prt_parsed.truncated, nano: prt_parsed.nano}}
        give back {ok: yes, error: "", report: prt_report, parsed: prt_parsed, packets: prt_packets}
    end
    to read_pcap_report(rpr_path, rpr_local_ips, rpr_max_records, rpr_now)
        set rpr_text to ""
        try
            set rpr_text to files.read(rpr_path)
        catch error of Error rpr_problem
            give back {ok: no, error: "cannot read " + rpr_path + ": " + to_text(rpr_problem.message), report: nothing, parsed: nothing, packets: []}
        end
        give back pcap_report_from_text(rpr_text, rpr_local_ips, rpr_max_records, rpr_now)
    end
    to initial_state(ins_page_size)
        give back {tab: "processes", selected: 0, offset: 0, page_size: ins_page_size, sort_field: "rx_rate", sort_desc: yes, paused: no, show_help: no, show_all: no, message: "", running: yes, filter: "", host_filter: "", show_history: no, dns_enabled: yes, auto: no}
    end
    to keep_visible(kpv_state, kpv_count)
        if kpv_state.page_size <= 0 then
            set kpv_state.page_size to 1
        end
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
            else if cys_state.sort_field is "state_text" then
                give back {field: "host", desc: no}
            else if cys_state.sort_field is "host" then
                give back {field: "process", desc: no}
            else if cys_state.sort_field is "process" then
                give back {field: "remote_ip", desc: no}
            else if cys_state.sort_field is "remote_ip" then
                give back {field: "local_port", desc: no}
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
        else if text.starts_with(apk_command, "/") then
            set apk_state.filter to text.trim(text.slice(apk_command, 1, length(apk_command) - 1))
            set apk_state.selected to 0
            set apk_state.offset to 0
            if apk_state.filter is "" then
                set apk_state.message to "Filter cleared"
            else
                set apk_state.message to "Filter: " + apk_state.filter
            end
        else if text.starts_with(apk_command, ":host ") then
            set apk_state.host_filter to text.trim(text.slice(apk_command, 6, length(apk_command) - 6))
            set apk_state.selected to 0
            set apk_state.offset to 0
            set apk_state.message to "Host filter: " + apk_state.host_filter
        else if text.starts_with(apk_command, ":filter ") then
            set apk_state.filter to text.trim(text.slice(apk_command, 8, length(apk_command) - 8))
            set apk_state.selected to 0
            set apk_state.offset to 0
            set apk_state.message to "Filter: " + apk_state.filter
        else if text.starts_with(apk_command, ":sort ") then
            set apk_state.sort_field to normalize_sort_field(text.trim(text.slice(apk_command, 6, length(apk_command) - 6)), apk_state.sort_field)
            if apk_state.sort_field is "rx_rate" or apk_state.sort_field is "tx_rate" or apk_state.sort_field is "connections" then
                set apk_state.sort_desc to yes
            else
                set apk_state.sort_desc to no
            end
            set apk_state.selected to 0
            set apk_state.offset to 0
            set apk_state.message to "Sorted by " + apk_state.sort_field
        else if apk_command is ":history" then
            if apk_state.show_history is yes then
                set apk_state.show_history to no
                set apk_state.message to "History hidden"
            else
                set apk_state.show_history to yes
                set apk_state.message to "History shown"
            end
        else if apk_command is ":dns" then
            if apk_state.dns_enabled is yes then
                set apk_state.dns_enabled to no
                set apk_state.message to "DNS resolution off"
            else
                set apk_state.dns_enabled to yes
                set apk_state.message to "DNS resolution on"
            end
        else if apk_command is ":clear" or apk_command is "x" then
            set apk_state.filter to ""
            set apk_state.host_filter to ""
            set apk_state.message to "Filters cleared"
        else if apk_command is "" or apk_command is "r" or apk_command is "refresh" or apk_command is "enter" or apk_command is "return" then
            set apk_state.message to "Refreshed"
        else
            set apk_state.message to "Unknown key: " + apk_command
        end
        give back keep_visible(apk_state, apk_count)
    end
    to panel_sort_field(psf_field, psf_tab)
        set psf_result to psf_field
        if psf_result is "download" or psf_result is "download_rate" then
            set psf_result to "rx_rate"
        else if psf_result is "upload" or psf_result is "upload_rate" then
            set psf_result to "tx_rate"
        end
        if psf_tab is "processes" then
            if psf_result is "process" then
                set psf_result to "name"
            else if psf_result is "host" or psf_result is "remote_ip" or psf_result is "local_ip" or psf_result is "remote_port" or psf_result is "local_port" or psf_result is "protocol" or psf_result is "state_text" or psf_result is "state" or psf_result is "family" then
                set psf_result to "rx_rate"
            end
        else
            if psf_result is "name" then
                set psf_result to "process"
            else if psf_result is "connections" then
                set psf_result to "rx_rate"
            end
        end
        give back psf_result
    end
    to rows_for(rwf_report, rwf_state)
        set rwf_rows to rwf_report.processes
        set rwf_tab to "processes"
        if rwf_state.tab is "connections" then
            set rwf_tab to "connections"
            set rwf_rows to rwf_report.connections
            set rwf_history to rwf_report.history_connections
            if rwf_state.show_history is yes and rwf_history is not nothing then
                if length(rwf_history) > 0 then
                    for each rwf_retained in rwf_history
                        set rwf_rows to push(rwf_rows, rwf_retained)
                    end
                end
            end
            set rwf_rows to filter_rows(rwf_rows, rwf_state, "connections")
        else
            set rwf_rows to filter_rows(rwf_rows, rwf_state, "processes")
        end
        give back sort_records(rwf_rows, panel_sort_field(rwf_state.sort_field, rwf_tab), rwf_state.sort_desc)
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
        set ccr_host to ccr_connection.host
        if ccr_host is nothing then
            set ccr_host to ""
        end
        set ccr_active to " "
        if ccr_connection.active is no then
            set ccr_active to "~"
        end
        give back ccr_marker + ccr_active + fit(text.uppercase(ccr_connection.protocol), 5) + " " + fit_right(to_text(ccr_connection.pid), 7) + " " + fit_right(format_rate(ccr_connection.rx_rate), 11) + " " + fit_right(format_rate(ccr_connection.tx_rate), 11) + " " + fit(endpoint_text(ccr_connection.local_ip, ccr_connection.local_port), 22) + " -> " + fit(endpoint_text(ccr_connection.remote_ip, ccr_connection.remote_port), 22) + " " + fit(ccr_connection.state_text, 12) + " " + fit(ccr_host, 20) + " " + fit(ccr_connection.process, 20)
    end
    to interface_row(inr_interface)
        give back fit(inr_interface.name, 12) + " " + fit_right(format_rate(inr_interface.rx_rate), 13) + " " + fit_right(format_rate(inr_interface.tx_rate), 13) + " " + fit_right(format_bytes(inr_interface.rx_delta), 12) + " " + fit_right(format_bytes(inr_interface.tx_delta), 12)
    end
    to ansi_clear(anc_marker)
        set anc_escape to bytes.text([27])
        give back anc_escape + "[H" + anc_escape + "[0J"
    end
    to render_screen(rsc_report, rsc_state)
        set rsc_lines to []
        set rsc_lines to push(rsc_lines, ansi_clear(0))
        set rsc_lines to push(rsc_lines, HEARTBEAT + "  " + rsc_report.time_text + "  RX " + format_rate(rsc_report.totals.rx_rate) + "  TX " + format_rate(rsc_report.totals.tx_rate) + "  " + to_text(rsc_report.active_connections) + " conns  " + to_text(rsc_report.process_count) + " procs")
        set rsc_retained to rsc_report.retained_connections
        if rsc_retained is not nothing then
            if rsc_retained > 0 then
                set rsc_lines to push(rsc_lines, "Retained short-lived connections: " + to_text(rsc_retained))
            end
        end
        if rsc_state.show_history is yes then
            set rsc_history_count to 0
            set rsc_history_rows to rsc_report.history_connections
            if rsc_history_rows is not nothing then
                set rsc_history_count to length(rsc_history_rows)
            end
            set rsc_lines to push(rsc_lines, "history shown: " + to_text(rsc_history_count) + " retained connections")
        end
        set rsc_capture to rsc_report.capture
        if rsc_capture is not nothing then
            if rsc_capture.permission_denied is yes then
                set rsc_lines to push(rsc_lines, "CAPTURE ERROR: " + rsc_capture.summary + " (" + rsc_capture.recovery + ")")
            end
        end
        set rsc_events to rsc_report.interface_events
        if rsc_events is not nothing then
            set rsc_event_parts to []
            if rsc_events.added_count > 0 then
                set rsc_event_parts to push(rsc_event_parts, "added " + text.join(rsc_events.added, ","))
            end
            if rsc_events.removed_count > 0 then
                set rsc_event_parts to push(rsc_event_parts, "removed " + text.join(rsc_events.removed, ","))
            end
            if rsc_events.reset_count > 0 then
                set rsc_event_parts to push(rsc_event_parts, "reset " + text.join(rsc_events.reset, ","))
            end
            if length(rsc_event_parts) > 0 then
                set rsc_lines to push(rsc_lines, "INTERFACES " + text.join(rsc_event_parts, "; "))
            end
        end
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
        set rsc_filter_text to ""
        if rsc_state.filter is not nothing and rsc_state.filter is not "" then
            set rsc_filter_text to "filter=" + rsc_state.filter
        end
        if rsc_state.host_filter is not nothing and rsc_state.host_filter is not "" then
            if rsc_filter_text is not "" then
                set rsc_filter_text to rsc_filter_text + " "
            end
            set rsc_filter_text to rsc_filter_text + "host=" + rsc_state.host_filter
        end
        if rsc_filter_text is not "" then
            set rsc_lines to push(rsc_lines, "FILTER " + rsc_filter_text)
        end
        if rsc_state.paused is yes then
            set rsc_lines to push(rsc_lines, "PAUSED")
        end
        set rsc_rows to rows_for(rsc_report, rsc_state)
        if rsc_state.tab is "connections" then
            set rsc_lines to push(rsc_lines, "  " + " " + fit("PROTO", 5) + " " + fit_right("PID", 7) + " " + fit_right("RX/s", 11) + " " + fit_right("TX/s", 11) + " " + fit("LOCAL", 22) + " -> " + fit("REMOTE", 22) + " " + fit("STATE", 12) + " " + fit("HOST", 20) + " PROCESS")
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
            set rsc_lines to push(rsc_lines, "      /TEXT filter, :host HOST filter, :sort FIELD, :history, :dns")
            set rsc_lines to push(rsc_lines, "      p pause, h/? help, c clear, r/Enter refresh, q quit")
        else
            set rsc_lines to push(rsc_lines, "Keys: tab panel  j/k move  next/prev page  s sort  a all  / filter  :host host  p pause  h help  q quit")
        end
        set rsc_lines to push(rsc_lines, "Selected " + to_text(rsc_state.selected + 1) + " of " + to_text(length(rsc_rows)) + "  " + rsc_state.message)
        give back text.join(rsc_lines, "\n")
    end
    to help_text(hlt_marker)
        give back APP_NAME + " " + APP_VERSION + " - a Redblue bandwidth monitor\n\nUsage:\n  rb run src/app-bandwhich.rbl                 interactive monitor\n  rb run src/app-bandwhich.rbl --once          print one report\n  rb run src/app-bandwhich.rbl --json          print one report as JSON\n  rb run src/app-bandwhich.rbl --snapshot json stable headless snapshot\n  rb run src/app-bandwhich.rbl --auto --frames=5  fixed-interval live frames\n  rb run src/app-bandwhich.rbl --interval=2    seconds between samples\n  rb run src/app-bandwhich.rbl --connections   start on the connection panel\n  rb run src/app-bandwhich.rbl --all           include idle connections\n  rb run src/app-bandwhich.rbl --filter=ssh    filter process/connection fields\n  rb run src/app-bandwhich.rbl --host=example  filter by resolved host or IP\n  rb run src/app-bandwhich.rbl --sort=tx_rate  choose the initial sort key\n  rb run src/app-bandwhich.rbl --pcap=FILE     replay a classic pcap capture\n  rb run src/app-bandwhich.rbl --local=IP      local address for pcap direction\n  rb run src/app-bandwhich.rbl --history-ttl=N keep short-lived rows N seconds\n  rb run src/app-bandwhich.rbl --max-connections=N bound retained connections\n  rb run src/app-bandwhich.rbl --no-dns        disable hostname lookups\n  rb run src/app-bandwhich.rbl --diagnose      print capture diagnostics\n\nKeys:\n  tab             switch between processes and connections\n  j/down, k/up    move the selection\n  next/prev       page down or up\n  g/home, end     first or last row\n  s               cycle the sort field\n  a               show or hide idle connections\n  /TEXT           filter the current panel\n  :host HOST      filter connections by host or remote IP\n  :sort FIELD     jump to a sort field (rx_rate, tx_rate, host, process)\n  :history        show retained short-lived connections\n  :dns            toggle hostname resolution\n  :clear / x      clear filters\n  p               pause or resume sampling\n  h/?             toggle help\n  c               clear the status message\n  r/Enter         take a fresh sample\n  q               quit\n\nRedblue exposes line-oriented input rather than raw key events; press Enter\nafter each command. The core has no raw socket, BPF, thread or async-DNS API.\nLive Linux capture reads /proc, pcap replay covers Linux/macOS captures, and the\nbounded DNS queue resolves from the hosts file without blocking sampling. See\ndocs/ledger/app-bandwhich.md."
    end
    to parse_args(par_arguments)
        set par_options to {once: no, json: no, help: no, interval: 1, page_size: 15, all: no, tab: "processes", filter: "", host_filter: "", hosts_file: "/etc/hosts", sort_field: "", sort_set: no, dns: yes, history_ttl: 30, max_connections: 2048, frames: 0, auto: no, pcap: "", local_ips: [], diagnose: no, dns_step: 8, snapshot: "", snapshot_format: "json"}
        set par_index to 0
        while par_index < length(par_arguments)
            set par_argument to par_arguments[par_index]
            set par_next to nothing
            set par_has_value to no
            if par_index + 1 < length(par_arguments) then
                set par_next to par_arguments[par_index + 1]
                if text.starts_with(par_next, "--") is no then
                    set par_has_value to yes
                end
            end
            if par_argument is "--once" or par_argument is "-1" then
                set par_options.once to yes
            else if par_argument is "--json" then
                set par_options.json to yes
                set par_options.once to yes
            else if par_argument is "--snapshot" then
                set par_options.snapshot to "yes"
                set par_options.once to yes
                if par_has_value is yes then
                    set par_index to par_index + 1
                    if text.lowercase(par_next) is "text" then
                        set par_options.snapshot_format to "text"
                    else
                        set par_options.snapshot_format to "json"
                    end
                end
            else if text.starts_with(par_argument, "--snapshot=") then
                set par_options.snapshot to "yes"
                set par_options.once to yes
                set par_options.snapshot_format to "json"
                if text.lowercase(text.slice(par_argument, 11, length(par_argument) - 11)) is "text" then
                    set par_options.snapshot_format to "text"
                end
            else if par_argument is "--help" or par_argument is "-h" then
                set par_options.help to yes
            else if par_argument is "--all" then
                set par_options.all to yes
            else if par_argument is "--auto" then
                set par_options.auto to yes
            else if par_argument is "--diagnose" then
                set par_options.diagnose to yes
                set par_options.once to yes
            else if par_argument is "--dns" then
                set par_options.dns to yes
            else if par_argument is "--no-dns" then
                set par_options.dns to no
            else if par_argument is "--connections" or par_argument is "-c" then
                set par_options.tab to "connections"
            else if par_argument is "--processes" then
                set par_options.tab to "processes"
            else if par_argument is "--interval" and par_has_value is yes then
                set par_index to par_index + 1
                set par_interval to nothing
                try
                    set par_interval to to_number(par_next)
                catch error
                    set par_interval to nothing
                end
                if par_interval is not nothing and par_interval >= 0 then
                    set par_options.interval to par_interval
                end
            else if text.starts_with(par_argument, "--interval=") then
                set par_interval to nothing
                try
                    set par_interval to to_number(text.slice(par_argument, 11, length(par_argument) - 11))
                catch error
                    set par_interval to nothing
                end
                if par_interval is not nothing and par_interval >= 0 then
                    set par_options.interval to par_interval
                end
            else if par_argument is "--page-size" and par_has_value is yes then
                set par_index to par_index + 1
                set par_page_size to nothing
                try
                    set par_page_size to to_number(par_next)
                catch error
                    set par_page_size to nothing
                end
                if par_page_size is not nothing and par_page_size > 0 then
                    set par_options.page_size to math.floor(par_page_size)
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
            else if par_argument is "--frames" and par_has_value is yes then
                set par_index to par_index + 1
                set par_frames to nothing
                try
                    set par_frames to to_number(par_next)
                catch error
                    set par_frames to nothing
                end
                if par_frames is not nothing and par_frames >= 0 then
                    set par_options.frames to math.floor(par_frames)
                    if par_options.frames > 0 then
                        set par_options.auto to yes
                    end
                end
            else if text.starts_with(par_argument, "--frames=") then
                set par_frames to nothing
                try
                    set par_frames to to_number(text.slice(par_argument, 9, length(par_argument) - 9))
                catch error
                    set par_frames to nothing
                end
                if par_frames is not nothing and par_frames >= 0 then
                    set par_options.frames to math.floor(par_frames)
                    if par_options.frames > 0 then
                        set par_options.auto to yes
                    end
                end
            else if par_argument is "--filter" and par_has_value is yes then
                set par_index to par_index + 1
                set par_options.filter to par_next
            else if text.starts_with(par_argument, "--filter=") then
                set par_options.filter to text.slice(par_argument, 9, length(par_argument) - 9)
            else if par_argument is "--host" and par_has_value is yes then
                set par_index to par_index + 1
                set par_options.host_filter to par_next
            else if text.starts_with(par_argument, "--host=") then
                set par_options.host_filter to text.slice(par_argument, 7, length(par_argument) - 7)
            else if par_argument is "--hosts-file" and par_has_value is yes then
                set par_index to par_index + 1
                set par_options.hosts_file to par_next
            else if text.starts_with(par_argument, "--hosts-file=") then
                set par_options.hosts_file to text.slice(par_argument, 13, length(par_argument) - 13)
            else if par_argument is "--sort" and par_has_value is yes then
                set par_index to par_index + 1
                set par_options.sort_field to normalize_sort_field(par_next, "rx_rate")
                set par_options.sort_set to yes
            else if text.starts_with(par_argument, "--sort=") then
                set par_options.sort_field to normalize_sort_field(text.slice(par_argument, 7, length(par_argument) - 7), "rx_rate")
                set par_options.sort_set to yes
            else if par_argument is "--pcap" and par_has_value is yes then
                set par_index to par_index + 1
                set par_options.pcap to par_next
                set par_options.once to yes
            else if text.starts_with(par_argument, "--pcap=") then
                set par_options.pcap to text.slice(par_argument, 7, length(par_argument) - 7)
                set par_options.once to yes
            else if par_argument is "--local" and par_has_value is yes then
                set par_index to par_index + 1
                set par_options.local_ips to push(par_options.local_ips, par_next)
            else if text.starts_with(par_argument, "--local=") then
                set par_options.local_ips to push(par_options.local_ips, text.slice(par_argument, 8, length(par_argument) - 8))
            else if par_argument is "--history-ttl" and par_has_value is yes then
                set par_index to par_index + 1
                set par_ttl to nothing
                try
                    set par_ttl to to_number(par_next)
                catch error
                    set par_ttl to nothing
                end
                if par_ttl is not nothing and par_ttl >= 0 then
                    set par_options.history_ttl to par_ttl
                end
            else if text.starts_with(par_argument, "--history-ttl=") then
                set par_ttl to nothing
                try
                    set par_ttl to to_number(text.slice(par_argument, 14, length(par_argument) - 14))
                catch error
                    set par_ttl to nothing
                end
                if par_ttl is not nothing and par_ttl >= 0 then
                    set par_options.history_ttl to par_ttl
                end
            else if par_argument is "--max-connections" and par_has_value is yes then
                set par_index to par_index + 1
                set par_max to nothing
                try
                    set par_max to to_number(par_next)
                catch error
                    set par_max to nothing
                end
                if par_max is not nothing and par_max >= 0 then
                    set par_options.max_connections to math.floor(par_max)
                end
            else if text.starts_with(par_argument, "--max-connections=") then
                set par_max to nothing
                try
                    set par_max to to_number(text.slice(par_argument, 18, length(par_argument) - 18))
                catch error
                    set par_max to nothing
                end
                if par_max is not nothing and par_max >= 0 then
                    set par_options.max_connections to math.floor(par_max)
                end
            else if par_argument is "--dns-step" and par_has_value is yes then
                set par_index to par_index + 1
                set par_step to nothing
                try
                    set par_step to to_number(par_next)
                catch error
                    set par_step to nothing
                end
                if par_step is not nothing and par_step > 0 then
                    set par_options.dns_step to math.floor(par_step)
                end
            else if text.starts_with(par_argument, "--dns-step=") then
                set par_step to nothing
                try
                    set par_step to to_number(text.slice(par_argument, 11, length(par_argument) - 11))
                catch error
                    set par_step to nothing
                end
                if par_step is not nothing and par_step > 0 then
                    set par_options.dns_step to math.floor(par_step)
                end
            end
            set par_index to par_index + 1
        end
        give back par_options
    end
    to build_live_report(bwl_previous, bwl_current, bwl_dns, bwl_history, bwl_hosts, bwl_options, bwl_now)
        set bwl_report to build_report(bwl_previous, bwl_current)
        set bwl_diff to interface_diff(bwl_previous.interfaces, bwl_current.interfaces)
        set bwl_report.interface_events to bwl_diff.diff
        set bwl_report.interface_message to bwl_diff.message
        set bwl_report.capture to capture_diagnostics()
        set bwl_dns_result to {report: bwl_report, state: bwl_dns, requested: 0, resolved: 0}
        if bwl_options.dns is yes then
            set bwl_dns_result to dns_enrich_report(bwl_report, bwl_dns, bwl_now, bwl_options.dns_step, bwl_hosts)
        end
        set bwl_report to bwl_dns_result.report
        if bwl_options.dns is no then
            set bwl_report.dns_pending to 0
            set bwl_report.dns_resolved to 0
        end
        set bwl_history_result to history_update_report(bwl_report, bwl_history, bwl_now, bwl_report.seconds)
        set bwl_report to bwl_history_result.report
        give back {report: bwl_report, dns: bwl_dns_result.state, history: bwl_history_result.state, event: bwl_diff.message}
    end
    to apply_options_to_state(aos_state, aos_options)
        set aos_state.show_all to aos_options.all
        set aos_state.tab to aos_options.tab
        set aos_state.filter to aos_options.filter
        set aos_state.host_filter to aos_options.host_filter
        set aos_state.auto to aos_options.auto
        set aos_state.dns_enabled to aos_options.dns
        if aos_options.sort_set is yes then
            set aos_state.sort_field to aos_options.sort_field
            if aos_options.sort_field is "rx_rate" or aos_options.sort_field is "tx_rate" or aos_options.sort_field is "connections" then
                set aos_state.sort_desc to yes
            else
                set aos_state.sort_desc to no
            end
        end
        give back aos_state
    end
    to run_pcap(rpc_options)
        set rpc_now to time.now().seconds
        set rpc_result to read_pcap_report(rpc_options.pcap, rpc_options.local_ips, 100000, rpc_now)
        if rpc_result.ok is no then
            say "Error: " + rpc_result.error
            give back nothing
        end
        set rpc_report to rpc_result.report
        if rpc_options.dns is yes then
            set rpc_hosts to dns_read_hosts(rpc_options.hosts_file)
            set rpc_enriched to dns_enrich_report(rpc_report, dns_new_state(), rpc_now, rpc_options.dns_step, rpc_hosts)
            set rpc_report to rpc_enriched.report
        end
        if rpc_options.json is yes then
            say json.stringify(rpc_report)
            give back nothing
        end
        set rpc_state to initial_state(rpc_options.page_size)
        set rpc_state to apply_options_to_state(rpc_state, rpc_options)
        set rpc_state.show_all to yes
        set rpc_state.tab to "connections"
        say render_screen(rpc_report, rpc_state)
        give back nothing
    end
    to diagnose_output(dgo_status)
        set dgo_lines to []
        set dgo_lines to push(dgo_lines, APP_NAME + " capture diagnostics")
        set dgo_lines to push(dgo_lines, "platform: " + dgo_status.platform)
        set dgo_lines to push(dgo_lines, "mode: " + dgo_status.mode)
        set dgo_lines to push(dgo_lines, "healthy: " + to_text(dgo_status.healthy))
        set dgo_lines to push(dgo_lines, "permission denied: " + to_text(dgo_status.permission_denied))
        set dgo_lines to push(dgo_lines, "summary: " + dgo_status.summary)
        set dgo_lines to push(dgo_lines, "recovery: " + dgo_status.recovery)
        for each dgo_message in dgo_status.messages
            set dgo_lines to push(dgo_lines, "message: " + dgo_message)
        end
        give back text.join(dgo_lines, "\n")
    end
    to run_snapshot(rsn_options)
        import bandwhich_protocol
        set rsn_status to snapshot_source_status()
        if rsn_status.ok is no then
            say rsn_status.message
            give back {exit_code: 2, ok: no, message: rsn_status.message, snapshot: nothing}
        end
        set rsn_previous to collect_snapshot(0)
        if rsn_options.interval > 0 then
            time.sleep(rsn_options.interval)
        end
        set rsn_current to collect_snapshot(0)
        set rsn_now to time.now().seconds
        set rsn_hosts to dns_read_hosts(rsn_options.hosts_file)
        set rsn_live to build_live_report(rsn_previous, rsn_current, dns_new_state(), history_new_state(rsn_options.history_ttl, rsn_options.max_connections), rsn_hosts, rsn_options, rsn_now)
        set rsn_lru to bandwhich_protocol.bp_lru_update(bandwhich_protocol.bp_empty_lru(rsn_options.max_connections), rsn_live.report.connections, rsn_now, rsn_live.report.seconds)
        set rsn_snapshot to build_snapshot_report(rsn_live.report, rsn_lru, rsn_now, rsn_options, rsn_status)
        if rsn_options.snapshot_format is "text" then
            say format_snapshot_text(rsn_snapshot)
        else
            say json.stringify(rsn_snapshot)
        end
        give back {exit_code: 0, ok: yes, message: "", snapshot: rsn_snapshot}
    end
    to run_once(ron_options)
        set ron_status to snapshot_source_status()
        if ron_status.ok is no and ron_options.pcap is "" and ron_options.diagnose is no then
            say ron_status.message
            give back {exit_code: 2, ok: no, message: ron_status.message}
        end
        if ron_options.diagnose is yes then
            set ron_diagnostics to capture_diagnostics()
            if ron_options.json is yes then
                say json.stringify(ron_diagnostics)
            else
                say diagnose_output(ron_diagnostics)
            end
            give back {exit_code: 0, ok: yes, message: ""}
        end
        if ron_options.pcap is not "" then
            run_pcap(ron_options)
            give back {exit_code: 0, ok: yes, message: ""}
        end
        set ron_previous to collect_snapshot(0)
        if ron_options.interval > 0 then
            time.sleep(ron_options.interval)
        end
        set ron_current to collect_snapshot(0)
        set ron_now to time.now().seconds
        set ron_hosts to dns_read_hosts(ron_options.hosts_file)
        set ron_live to build_live_report(ron_previous, ron_current, dns_new_state(), history_new_state(ron_options.history_ttl, ron_options.max_connections), ron_hosts, ron_options, ron_now)
        set ron_report to ron_live.report
        if ron_options.json is yes then
            say json.stringify(ron_report)
            give back {exit_code: 0, ok: yes, message: ""}
        end
        set ron_state to initial_state(ron_options.page_size)
        set ron_state to apply_options_to_state(ron_state, ron_options)
        say render_screen(ron_report, ron_state)
        give back {exit_code: 0, ok: yes, message: ""}
    end
    to run_tui(rtu_options)
        set rtu_health to snapshot_source_status()
        if rtu_health.ok is no then
            say rtu_health.message
            give back {exit_code: 2, ok: no, message: rtu_health.message}
        end
        set rtu_hosts to dns_read_hosts(rtu_options.hosts_file)
        set rtu_dns to dns_new_state()
        set rtu_history to history_new_state(rtu_options.history_ttl, rtu_options.max_connections)
        set rtu_previous to collect_snapshot(0)
        if rtu_options.interval > 0 then
            time.sleep(rtu_options.interval)
        end
        set rtu_current to collect_snapshot(0)
        set rtu_now to time.now().seconds
        set rtu_live to build_live_report(rtu_previous, rtu_current, rtu_dns, rtu_history, rtu_hosts, rtu_options, rtu_now)
        set rtu_report to rtu_live.report
        set rtu_dns to rtu_live.dns
        set rtu_history to rtu_live.history
        set rtu_state to initial_state(rtu_options.page_size)
        set rtu_state to apply_options_to_state(rtu_state, rtu_options)
        set rtu_refreshes to 0
        while rtu_state.running is yes
            say render_screen(rtu_report, rtu_state)
            set rtu_refreshes to rtu_refreshes + 1
            if rtu_options.frames > 0 then
                if rtu_refreshes >= rtu_options.frames then
                    set rtu_state.running to no
                end
            end
            if rtu_state.running is yes then
                if rtu_state.auto is yes then
                    if rtu_options.interval > 0 then
                        time.sleep(rtu_options.interval)
                    end
                    if rtu_state.paused is no then
                        set rtu_previous to rtu_current
                        set rtu_current to collect_snapshot(0)
                        set rtu_now to time.now().seconds
                        set rtu_live to build_live_report(rtu_previous, rtu_current, rtu_dns, rtu_history, rtu_hosts, rtu_options, rtu_now)
                        set rtu_report to rtu_live.report
                        set rtu_dns to rtu_live.dns
                        set rtu_history to rtu_live.history
                        if rtu_live.event is not "" then
                            set rtu_state.message to rtu_live.event
                        end
                    end
                else
                    print "> "
                    set rtu_key to ""
                    try
                        set rtu_key to input()
                    catch error
                        set rtu_key to "q"
                    end
                    set rtu_count to length(rows_for(rtu_report, rtu_state))
                    set rtu_state to apply_key(rtu_state, rtu_key, rtu_count)
                    set rtu_options.dns to rtu_state.dns_enabled
                    if rtu_state.running is yes and rtu_state.paused is no then
                        set rtu_previous to rtu_current
                        if rtu_options.interval > 0 then
                            time.sleep(rtu_options.interval)
                        end
                        set rtu_current to collect_snapshot(0)
                        set rtu_now to time.now().seconds
                        set rtu_live to build_live_report(rtu_previous, rtu_current, rtu_dns, rtu_history, rtu_hosts, rtu_options, rtu_now)
                        set rtu_report to rtu_live.report
                        set rtu_dns to rtu_live.dns
                        set rtu_history to rtu_live.history
                        if rtu_live.event is not "" then
                            set rtu_state.message to rtu_live.event
                        end
                    end
                end
            end
        end
        say "Goodbye."
        give back {exit_code: 0, ok: yes, message: ""}
    end
    to main(mna_arguments)
        set mna_options to parse_args(mna_arguments)
        if mna_options.help is yes then
            say help_text(0)
            give back {exit_code: 0, ok: yes, message: ""}
        end
        if mna_options.snapshot is not "" then
            give back run_snapshot(mna_options)
        end
        if mna_options.once is yes then
            give back run_once(mna_options)
        end
        give back run_tui(mna_options)
    end
    export all
end
