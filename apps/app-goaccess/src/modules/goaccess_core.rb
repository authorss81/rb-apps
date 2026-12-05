// app-goaccess: a real-time web log analyzer written in pure Redblue.
//
// The analyzer parses Apache/Nginx combined and common access logs, computes
// the same kind of panels GoAccess reports (visitors, requests, hosts, files,
// 404s, referrers, user agents, browsers, operating systems, status codes,
// methods, MIME types and the hourly distribution), renders an interactive
// terminal dashboard, and emits a self-contained HTML dashboard.
//
// Redblue has no TCP listener or raw terminal event API, so the HTML dashboard
// is written to a file (or standard output) and the TUI consumes line input.
// See docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md for the tracked core limitations.
module Goaccess
    constant APP_NAME to "app-goaccess"
    constant APP_VERSION to "0.1.0"
    constant DEFAULT_LIMIT to 20
    constant DEFAULT_PAGE_SIZE to 15
    constant PANEL_ORDER to ["visitors", "requests", "hosts", "files", "static", "not_found", "referrers", "referrer_sites", "user_agents", "browsers", "operating_systems", "status_codes", "methods", "mime_types", "hours"]
    // ---- small text and number helpers --------------------------------------
    to slice_safe(ssv_value, ssv_start, ssv_count)
        if not is_text(ssv_value) then
            give back ""
        end
        set ssv_from to ssv_start
        if ssv_from < 0 then
            set ssv_from to 0
        end
        if ssv_from > length(ssv_value) then
            set ssv_from to length(ssv_value)
        end
        set ssv_size to ssv_count
        if ssv_size < 0 then
            set ssv_size to 0
        end
        set ssv_to to ssv_from + ssv_size
        if ssv_to > length(ssv_value) then
            set ssv_to to length(ssv_value)
        end
        if ssv_to < ssv_from then
            set ssv_to to ssv_from
        end
        give back text.slice(ssv_value, ssv_from, ssv_to - ssv_from)
    end
    to char_at(cav_value, cav_index)
        if not is_text(cav_value) then
            give back ""
        end
        if cav_index < 0 or cav_index >= length(cav_value) then
            give back ""
        end
        give back text.slice(cav_value, cav_index, 1)
    end
    to is_blank(ibv_value)
        if not is_text(ibv_value) then
            give back yes
        end
        give back text.trim(ibv_value) is ""
    end
    to is_not_blank(inb_value)
        give back is_blank(inb_value) is no
    end
    to is_digits(idg_value)
        if not is_text(idg_value) or idg_value is "" then
            give back no
        end
        give back regex.is_match(idg_value, "^[0-9]+$")
    end
    to number_or(nor_value, nor_fallback)
        set nor_number to nothing
        try
            set nor_number to to_number(nor_value)
        catch error
            set nor_number to nothing
        end
        if nor_number is nothing then
            give back nor_fallback
        end
        give back nor_number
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
    to pad2(pa2_value)
        set pa2_number to math.floor(pa2_value)
        if pa2_number < 10 then
            give back "0" + to_text(pa2_number)
        end
        give back to_text(pa2_number)
    end
    to date_key(dtk_date)
        if not is_text(dtk_date) then
            give back 0
        end
        give back number_or(text.replace(dtk_date, "-", ""), 0)
    end
    to hex_value(hxv_char)
        if length(hxv_char) is not 1 then
            give back nothing
        end
        give back text.index_of("0123456789abcdef", text.lowercase(hxv_char))
    end
    to hex_to_number(hxn_text)
        if not is_text(hxn_text) then
            give back nothing
        end
        set hxn_clean to text.trim(hxn_text)
        if hxn_clean is "" then
            give back nothing
        end
        set hxn_result to 0
        set hxn_index to 0
        while hxn_index < length(hxn_clean)
            set hxn_digit to hex_value(char_at(hxn_clean, hxn_index))
            if hxn_digit is nothing then
                give back nothing
            end
            set hxn_result to hxn_result * 16 + hxn_digit
            set hxn_index to hxn_index + 1
        end
        give back hxn_result
    end
    to percent_decode(pdc_text, pdc_plus)
        if not is_text(pdc_text) then
            give back ""
        end
        set pdc_bytes to []
        set pdc_index to 0
        while pdc_index < length(pdc_text)
            set pdc_ch to char_at(pdc_text, pdc_index)
            if pdc_ch is "%" and pdc_index + 2 < length(pdc_text) then
                set pdc_hi to hex_value(char_at(pdc_text, pdc_index + 1))
                set pdc_lo to hex_value(char_at(pdc_text, pdc_index + 2))
                if pdc_hi is not nothing and pdc_lo is not nothing then
                    set pdc_bytes to push(pdc_bytes, pdc_hi * 16 + pdc_lo)
                    set pdc_index to pdc_index + 3
                else
                    for each pdc_raw in bytes.from_text(pdc_ch)
                        set pdc_bytes to push(pdc_bytes, pdc_raw)
                    end
                    set pdc_index to pdc_index + 1
                end
            else if pdc_ch is "+" and pdc_plus is yes then
                set pdc_bytes to push(pdc_bytes, 32)
                set pdc_index to pdc_index + 1
            else
                for each pdc_raw in bytes.from_text(pdc_ch)
                    set pdc_bytes to push(pdc_bytes, pdc_raw)
                end
                set pdc_index to pdc_index + 1
            end
        end
        set pdc_result to ""
        try
            set pdc_result to bytes.text(pdc_bytes)
        catch error
            give back pdc_text
        end
        give back pdc_result
    end
    to normalize_path(npp_path)
        set npp_value to npp_path
        if not is_text(npp_value) or npp_value is "" then
            give back "/"
        end
        set npp_value to text.replace(npp_value, "\\", "/")
        if not text.starts_with(npp_value, "/") then
            set npp_value to "/" + npp_value
        end
        set npp_parts to text.split(npp_value, "/")
        set npp_stack to []
        for each npp_part in npp_parts
            if npp_part is ".." then
                if length(npp_stack) > 0 then
                    set npp_stack to take(npp_stack, length(npp_stack) - 1)
                end
            else if npp_part is not "" and npp_part is not "." then
                set npp_stack to push(npp_stack, npp_part)
            end
        end
        set npp_out to "/" + text.join(npp_stack, "/")
        if text.ends_with(npp_value, "/") and npp_out is not "/" then
            set npp_out to npp_out + "/"
        end
        give back npp_out
    end
    to path_segments(pse_path)
        set pse_clean to normalize_path(pse_path)
        if pse_clean is "/" then
            give back []
        end
        set pse_work to pse_clean
        if text.ends_with(pse_work, "/") then
            set pse_work to slice_safe(pse_work, 0, length(pse_work) - 1)
        end
        give back text.split(slice_safe(pse_work, 1, length(pse_work) - 1), "/")
    end
    // ---- log parsing --------------------------------------------------------
    to month_number(mon_name)
        set mon_key to text.lowercase(slice_safe(mon_name, 0, 3))
        if mon_key is "jan" then
            give back 1
        else if mon_key is "feb" then
            give back 2
        else if mon_key is "mar" then
            give back 3
        else if mon_key is "apr" then
            give back 4
        else if mon_key is "may" then
            give back 5
        else if mon_key is "jun" then
            give back 6
        else if mon_key is "jul" then
            give back 7
        else if mon_key is "aug" then
            give back 8
        else if mon_key is "sep" then
            give back 9
        else if mon_key is "oct" then
            give back 10
        else if mon_key is "nov" then
            give back 11
        else if mon_key is "dec" then
            give back 12
        end
        give back 0
    end
    to parse_time(pat_value)
        if not is_text(pat_value) then
            give back {ok: no, message: "timestamp is not text"}
        end
        set pat_clean to text.trim(pat_value)
        set pat_parts to text.split(pat_clean, ":")
        if length(pat_parts) < 4 then
            give back {ok: no, message: "timestamp has no time fields"}
        end
        set pat_date_parts to text.split(pat_parts[0], "/")
        if length(pat_date_parts) is not 3 then
            give back {ok: no, message: "timestamp has no date fields"}
        end
        set pat_day to number_or(pat_date_parts[0], -1)
        set pat_month to month_number(pat_date_parts[1])
        set pat_year to number_or(pat_date_parts[2], -1)
        if pat_day < 1 or pat_day > 31 or pat_month < 1 or pat_year < 1970 then
            give back {ok: no, message: "timestamp has an invalid date"}
        end
        set pat_hour to number_or(pat_parts[1], -1)
        set pat_minute to number_or(pat_parts[2], -1)
        set pat_second_text to pat_parts[3]
        set pat_space to text.index_of(pat_second_text, " ")
        set pat_second_raw to pat_second_text
        if pat_space is not nothing then
            set pat_second_raw to slice_safe(pat_second_text, 0, pat_space)
        end
        set pat_second to number_or(pat_second_raw, -1)
        if pat_hour < 0 or pat_hour > 23 or pat_minute < 0 or pat_minute > 59 or pat_second < 0 or pat_second > 60 then
            give back {ok: no, message: "timestamp has an invalid time"}
        end
        set pat_date to to_text(math.floor(pat_year)) + "-" + pad2(pat_month) + "-" + pad2(pat_day)
        give back {ok: yes, message: "", date: pat_date, hour: pad2(pat_hour), minute: pat_minute, second: pat_second}
    end
    to parse_request(prq_request)
        set prq_value to prq_request
        if not is_text(prq_value) or prq_value is "-" or prq_value is "" then
            give back {method: "-", target: "-", protocol: "-", path: "-", query: ""}
        end
        set prq_words to filter(text.split(prq_value, " "), is_not_blank)
        set prq_method to "-"
        set prq_target to prq_value
        set prq_protocol to "-"
        if length(prq_words) >= 3 then
            set prq_method to text.uppercase(prq_words[0])
            set prq_target to prq_words[1]
            set prq_protocol to prq_words[2]
        else if length(prq_words) is 2 then
            set prq_method to text.uppercase(prq_words[0])
            set prq_target to prq_words[1]
        else if length(prq_words) is 1 then
            set prq_target to prq_words[0]
        end
        if text.starts_with(text.lowercase(prq_target), "http://") then
            set prq_rest to slice_safe(prq_target, 7, length(prq_target) - 7)
            set prq_slash to text.index_of(prq_rest, "/")
            if prq_slash is nothing then
                set prq_target to "/"
            else
                set prq_target to slice_safe(prq_rest, prq_slash, length(prq_rest) - prq_slash)
            end
        else if text.starts_with(text.lowercase(prq_target), "https://") then
            set prq_rest to slice_safe(prq_target, 8, length(prq_target) - 8)
            set prq_slash to text.index_of(prq_rest, "/")
            if prq_slash is nothing then
                set prq_target to "/"
            else
                set prq_target to slice_safe(prq_rest, prq_slash, length(prq_rest) - prq_slash)
            end
        end
        set prq_question to text.index_of(prq_target, "?")
        set prq_fragment to text.index_of(prq_target, "#")
        set prq_raw_path to prq_target
        set prq_query to ""
        set prq_stop to length(prq_target)
        if prq_fragment is not nothing then
            set prq_stop to prq_fragment
        end
        if prq_question is not nothing then
            if prq_question < prq_stop then
                set prq_raw_path to slice_safe(prq_target, 0, prq_question)
                set prq_query to slice_safe(prq_target, prq_question + 1, prq_stop - prq_question - 1)
            else
                set prq_raw_path to slice_safe(prq_target, 0, prq_stop)
            end
        else
            set prq_raw_path to slice_safe(prq_target, 0, prq_stop)
        end
        set prq_path to normalize_path(percent_decode(prq_raw_path, no))
        give back {method: prq_method, target: prq_target, protocol: prq_protocol, path: prq_path, query: prq_query}
    end
    to split_log_tokens(slt_line)
        set slt_tokens to []
        set slt_index to 0
        set slt_size to length(slt_line)
        while slt_index < slt_size
            set slt_ch to char_at(slt_line, slt_index)
            if slt_ch is " " or slt_ch is "\t" or slt_ch is "\r" then
                set slt_index to slt_index + 1
            else if slt_ch is "\"" then
                set slt_index to slt_index + 1
                set slt_current to ""
                while slt_index < slt_size
                    set slt_inner to char_at(slt_line, slt_index)
                    if slt_inner is "\\" and slt_index + 1 < slt_size then
                        set slt_current to slt_current + char_at(slt_line, slt_index + 1)
                        set slt_index to slt_index + 2
                    else if slt_inner is "\"" then
                        set slt_index to slt_index + 1
                        break
                    else
                        set slt_current to slt_current + slt_inner
                        set slt_index to slt_index + 1
                    end
                end
                set slt_tokens to push(slt_tokens, slt_current)
            else if slt_ch is "[" then
                set slt_index to slt_index + 1
                set slt_current to ""
                while slt_index < slt_size
                    set slt_inner to char_at(slt_line, slt_index)
                    if slt_inner is "]" then
                        set slt_index to slt_index + 1
                        break
                    end
                    set slt_current to slt_current + slt_inner
                    set slt_index to slt_index + 1
                end
                set slt_tokens to push(slt_tokens, slt_current)
            else
                set slt_current to ""
                while slt_index < slt_size
                    set slt_inner to char_at(slt_line, slt_index)
                    if slt_inner is " " or slt_inner is "\t" or slt_inner is "\r" then
                        break
                    end
                    set slt_current to slt_current + slt_inner
                    set slt_index to slt_index + 1
                end
                set slt_tokens to push(slt_tokens, slt_current)
            end
        end
        give back slt_tokens
    end
    to parse_line(pln_raw, pln_format)
        if not is_text(pln_raw) then
            give back {ok: no, message: "line is not text", entry: nothing}
        end
        set pln_line to text.trim(pln_raw)
        if pln_line is "" then
            give back {ok: no, message: "empty line", entry: nothing}
        end
        set pln_tokens to split_log_tokens(pln_line)
        set pln_offset to 0
        set pln_vhost to ""
        if pln_format is "vhost" and length(pln_tokens) >= 10 then
            set pln_vhost to pln_tokens[0]
            set pln_offset to 1
        end
        set pln_count to length(pln_tokens) - pln_offset
        if pln_count < 7 then
            give back {ok: no, message: "line has too few fields", entry: nothing}
        end
        set pln_host to pln_tokens[pln_offset]
        set pln_ident to pln_tokens[pln_offset + 1]
        set pln_user to pln_tokens[pln_offset + 2]
        set pln_time_text to pln_tokens[pln_offset + 3]
        set pln_request_text to pln_tokens[pln_offset + 4]
        set pln_status_text to pln_tokens[pln_offset + 5]
        set pln_bytes_text to pln_tokens[pln_offset + 6]
        set pln_referrer to "-"
        set pln_agent to "-"
        if pln_count >= 9 then
            set pln_referrer to pln_tokens[pln_offset + 7]
            set pln_agent to pln_tokens[pln_offset + 8]
        else if pln_count is 8 then
            set pln_referrer to pln_tokens[pln_offset + 7]
        end
        if pln_host is "" then
            give back {ok: no, message: "line has no host", entry: nothing}
        end
        set pln_status to number_or(pln_status_text, -1)
        if pln_status < 100 or pln_status > 599 then
            give back {ok: no, message: "line has an invalid status", entry: nothing}
        end
        set pln_bytes to 0
        if pln_bytes_text is not "-" then
            set pln_bytes to number_or(pln_bytes_text, 0)
        end
        if pln_bytes < 0 then
            set pln_bytes to 0
        end
        set pln_time to parse_time(pln_time_text)
        if pln_time.ok is no then
            give back {ok: no, message: pln_time.message, entry: nothing}
        end
        set pln_request to parse_request(pln_request_text)
        set pln_entry to {host: pln_host, ident: pln_ident, user: pln_user, vhost: pln_vhost, date: pln_time.date, hour: pln_time.hour, minute: pln_time.minute, second: pln_time.second, method: pln_request.method, target: pln_request.target, protocol: pln_request.protocol, path: pln_request.path, query: pln_request.query, status: math.floor(pln_status), bytes: math.floor(pln_bytes), referrer: pln_referrer, user_agent: pln_agent}
        give back {ok: yes, message: "", entry: pln_entry}
    end
    to referrer_site(rfs_referrer)
        if not is_text(rfs_referrer) or rfs_referrer is "-" or rfs_referrer is "" then
            give back "-"
        end
        set rfs_value to rfs_referrer
        set rfs_lower to text.lowercase(rfs_value)
        if text.starts_with(rfs_lower, "http://") then
            set rfs_value to slice_safe(rfs_value, 7, length(rfs_value) - 7)
        else if text.starts_with(rfs_lower, "https://") then
            set rfs_value to slice_safe(rfs_value, 8, length(rfs_value) - 8)
        else if text.starts_with(rfs_value, "//") then
            set rfs_value to slice_safe(rfs_value, 2, length(rfs_value) - 2)
        end
        set rfs_slash to text.index_of(rfs_value, "/")
        if rfs_slash is not nothing then
            set rfs_value to slice_safe(rfs_value, 0, rfs_slash)
        end
        if rfs_value is "" then
            give back "-"
        end
        give back rfs_value
    end
    to mime_type(mtp_path)
        set mtp_ext to path.extension(mtp_path)
        if mtp_ext is nothing then
            give back "-"
        end
        set mtp_ext to text.lowercase(mtp_ext)
        if mtp_ext is "html" or mtp_ext is "htm" then
            give back "text/html"
        else if mtp_ext is "css" then
            give back "text/css"
        else if mtp_ext is "js" or mtp_ext is "mjs" then
            give back "application/javascript"
        else if mtp_ext is "json" then
            give back "application/json"
        else if mtp_ext is "txt" or mtp_ext is "log" then
            give back "text/plain"
        else if mtp_ext is "md" or mtp_ext is "markdown" then
            give back "text/markdown"
        else if mtp_ext is "xml" or mtp_ext is "rss" or mtp_ext is "atom" then
            give back "application/xml"
        else if mtp_ext is "svg" then
            give back "image/svg+xml"
        else if mtp_ext is "png" then
            give back "image/png"
        else if mtp_ext is "jpg" or mtp_ext is "jpeg" then
            give back "image/jpeg"
        else if mtp_ext is "gif" then
            give back "image/gif"
        else if mtp_ext is "webp" then
            give back "image/webp"
        else if mtp_ext is "avif" then
            give back "image/avif"
        else if mtp_ext is "ico" then
            give back "image/x-icon"
        else if mtp_ext is "woff" then
            give back "font/woff"
        else if mtp_ext is "woff2" then
            give back "font/woff2"
        else if mtp_ext is "ttf" then
            give back "font/ttf"
        else if mtp_ext is "otf" then
            give back "font/otf"
        else if mtp_ext is "eot" then
            give back "application/vnd.ms-fontobject"
        else if mtp_ext is "pdf" then
            give back "application/pdf"
        else if mtp_ext is "zip" then
            give back "application/zip"
        else if mtp_ext is "gz" or mtp_ext is "tar" then
            give back "application/gzip"
        else if mtp_ext is "wasm" then
            give back "application/wasm"
        else if mtp_ext is "mp4" or mtp_ext is "webm" then
            give back "video/" + mtp_ext
        else if mtp_ext is "mp3" or mtp_ext is "ogg" or mtp_ext is "wav" then
            give back "audio/" + mtp_ext
        end
        give back "application/octet-stream"
    end
    to is_static_path(isp_path)
        set isp_ext to path.extension(isp_path)
        if isp_ext is nothing then
            give back no
        end
        set isp_ext to text.lowercase(isp_ext)
        set isp_static to ["css", "js", "mjs", "json", "xml", "rss", "atom", "txt", "log", "map", "png", "jpg", "jpeg", "gif", "svg", "webp", "avif", "bmp", "tif", "tiff", "ico", "woff", "woff2", "ttf", "otf", "eot", "mp4", "webm", "mp3", "ogg", "wav", "pdf", "zip", "gz", "tar", "rar", "exe", "wasm"]
        for each isp_candidate in isp_static
            if isp_ext is isp_candidate then
                give back yes
            end
        end
        give back no
    end
    to is_bot(ibt_agent)
        if not is_text(ibt_agent) then
            give back no
        end
        set ibt_lower to text.lowercase(ibt_agent)
        set ibt_markers to ["bot", "crawler", "spider", "slurp", "bingpreview", "facebookexternalhit", "headlesschrome", "curl/", "wget/", "python-requests", "scrapy", "httpclient"]
        for each ibt_marker in ibt_markers
            if text.contains(ibt_lower, ibt_marker) then
                give back yes
            end
        end
        give back no
    end
    to detect_browser(dbr_agent)
        if not is_text(dbr_agent) or dbr_agent is "-" then
            give back "Unknown"
        end
        set dbr_lower to text.lowercase(dbr_agent)
        if is_bot(dbr_agent) is yes then
            give back "Bot"
        else if text.contains(dbr_lower, "edg/") or text.contains(dbr_lower, "edge/") then
            give back "Edge"
        else if text.contains(dbr_lower, "opr/") or text.contains(dbr_lower, "opera") then
            give back "Opera"
        else if text.contains(dbr_lower, "chrome/") or text.contains(dbr_lower, "crios/") then
            give back "Chrome"
        else if text.contains(dbr_lower, "firefox/") or text.contains(dbr_lower, "fxios/") then
            give back "Firefox"
        else if text.contains(dbr_lower, "safari/") then
            give back "Safari"
        else if text.contains(dbr_lower, "msie ") or text.contains(dbr_lower, "trident/") then
            give back "Internet Explorer"
        else if text.contains(dbr_lower, "curl/") then
            give back "curl"
        else if text.contains(dbr_lower, "wget/") then
            give back "wget"
        end
        give back "Other"
    end
    to detect_os(dos_agent)
        if not is_text(dos_agent) or dos_agent is "-" then
            give back "Unknown"
        end
        set dos_lower to text.lowercase(dos_agent)
        if text.contains(dos_lower, "android") then
            give back "Android"
        else if text.contains(dos_lower, "iphone") or text.contains(dos_lower, "ipad") or text.contains(dos_lower, "ipod") then
            give back "iOS"
        else if text.contains(dos_lower, "windows") then
            give back "Windows"
        else if text.contains(dos_lower, "mac os") or text.contains(dos_lower, "macintosh") then
            give back "macOS"
        else if text.contains(dos_lower, "cros") then
            give back "Chrome OS"
        else if text.contains(dos_lower, "freebsd") or text.contains(dos_lower, "openbsd") or text.contains(dos_lower, "netbsd") then
            give back "BSD"
        else if text.contains(dos_lower, "linux") or text.contains(dos_lower, "x11") then
            give back "Linux"
        else if text.contains(dos_lower, "bot") or text.contains(dos_lower, "spider") or text.contains(dos_lower, "crawler") then
            give back "Bot"
        end
        give back "Other"
    end
    to classify(cle_entry)
        set cle_browser to detect_browser(cle_entry.user_agent)
        set cle_os to detect_os(cle_entry.user_agent)
        set cle_mime to mime_type(cle_entry.path)
        set cle_site to referrer_site(cle_entry.referrer)
        set cle_static to is_static_path(cle_entry.path)
        set cle_bot to is_bot(cle_entry.user_agent)
        set cle_status_class to to_text(math.floor(cle_entry.status / 100)) + "xx"
        give back {host: cle_entry.host, ident: cle_entry.ident, user: cle_entry.user, vhost: cle_entry.vhost, date: cle_entry.date, hour: cle_entry.hour, minute: cle_entry.minute, second: cle_entry.second, method: cle_entry.method, target: cle_entry.target, protocol: cle_entry.protocol, path: cle_entry.path, query: cle_entry.query, status: cle_entry.status, status_class: cle_status_class, bytes: cle_entry.bytes, referrer: cle_entry.referrer, referrer_site: cle_site, user_agent: cle_entry.user_agent, browser: cle_browser, os: cle_os, mime: cle_mime, is_static: cle_static, is_bot: cle_bot}
    end
    // ---- collection helpers -------------------------------------------------
    to list_has(lhs_values, lhs_wanted)
        if not is_list(lhs_values) then
            give back no
        end
        for each lhs_value in lhs_values
            if lhs_value is lhs_wanted then
                give back yes
            end
        end
        give back no
    end
    to list_add(lad_values, lad_value)
        set lad_result to lad_values
        if not is_list(lad_result) then
            set lad_result to []
        end
        if list_has(lad_result, lad_value) is no then
            give back push(lad_result, lad_value)
        end
        give back lad_result
    end
    to map_get(mge_map, mge_key)
        if not is_record(mge_map) then
            give back nothing
        end
        for each mge_pair in mge_map.entries
            if mge_pair[0] is mge_key then
                give back mge_pair[1]
            end
        end
        give back nothing
    end
    to map_put(mpt_map, mpt_key, mpt_value)
        give back collections.put(mpt_map, mpt_key, mpt_value)
    end
    to group_visit(gvs_groups, gvs_key, gvs_bytes, gvs_visitor)
        set gvs_existing to map_get(gvs_groups, gvs_key)
        set gvs_hits to 1
        set gvs_bandwidth to gvs_bytes
        set gvs_visitors to []
        if gvs_existing is not nothing then
            set gvs_hits to gvs_existing.hits + 1
            set gvs_bandwidth to gvs_existing.bandwidth + gvs_bytes
            set gvs_visitors to gvs_existing.visitors
        end
        if gvs_bandwidth < 0 then
            set gvs_bandwidth to 0
        end
        if gvs_visitor is not nothing then
            set gvs_visitors to list_add(gvs_visitors, gvs_visitor)
        end
        set gvs_record to {key: gvs_key, hits: gvs_hits, visitors: gvs_visitors, bandwidth: gvs_bandwidth}
        give back collections.put(gvs_groups, gvs_key, gvs_record)
    end
    to groups_to_rows(gtr_groups)
        set gtr_rows to []
        if not is_record(gtr_groups) then
            give back gtr_rows
        end
        for each gtr_pair in gtr_groups.entries
            set gtr_record to gtr_pair[1]
            set gtr_rows to push(gtr_rows, {label: gtr_record.key, key: gtr_record.key, hits: gtr_record.hits, visitors: length(gtr_record.visitors), bandwidth: gtr_record.bandwidth})
        end
        give back gtr_rows
    end
    // ---- aggregation --------------------------------------------------------
    to empty_stats(ems_marker)
        give back {total: 0, valid: 0, invalid: 0, bandwidth: 0, unique_visitors: 0, unique_files: 0, unique_static_files: 0, unique_404: 0, unique_referrers: 0, unique_user_agents: 0, unique_hosts: 0, visitors_by_date: [], requests_by_date: [], hosts: [], files: [], static_files: [], not_found: [], referrers: [], referrer_sites: [], user_agents: [], browsers: [], operating_systems: [], status_codes: [], methods: [], mime_types: [], hours: [], errors: [], first_date: "-", last_date: "-", generated_at: ""}
    end
    to aggregate_lines(agl_lines, agl_format)
        set agl_stats to empty_stats(0)
        set agl_date_groups to collections.defaultdict(nothing)
        set agl_host_groups to collections.defaultdict(nothing)
        set agl_file_groups to collections.defaultdict(nothing)
        set agl_static_groups to collections.defaultdict(nothing)
        set agl_missing_groups to collections.defaultdict(nothing)
        set agl_referrer_groups to collections.defaultdict(nothing)
        set agl_site_groups to collections.defaultdict(nothing)
        set agl_agent_groups to collections.defaultdict(nothing)
        set agl_browser_groups to collections.defaultdict(nothing)
        set agl_os_groups to collections.defaultdict(nothing)
        set agl_status_groups to collections.defaultdict(nothing)
        set agl_method_groups to collections.defaultdict(nothing)
        set agl_mime_groups to collections.defaultdict(nothing)
        set agl_hour_groups to collections.defaultdict(nothing)
        set agl_visitors to []
        set agl_files to []
        set agl_static_files to []
        set agl_missing to []
        set agl_referrers to []
        set agl_agents to []
        set agl_hosts to []
        if not is_list(agl_lines) then
            give back agl_stats
        end
        for each agl_line in agl_lines
            set agl_parsed to parse_line(agl_line, agl_format)
            if agl_parsed.ok is no then
                if text.trim(agl_line) is not "" then
                    set agl_stats.invalid to agl_stats.invalid + 1
                    if length(agl_stats.errors) < 50 then
                        set agl_stats.errors to push(agl_stats.errors, agl_parsed.message)
                    end
                end
            else
                set agl_entry to classify(agl_parsed.entry)
                set agl_stats.total to agl_stats.total + 1
                set agl_stats.valid to agl_stats.valid + 1
                set agl_stats.bandwidth to agl_stats.bandwidth + agl_entry.bytes
                set agl_host to agl_entry.host
                set agl_path to agl_entry.path
                set agl_visitors to list_add(agl_visitors, agl_host)
                set agl_hosts to list_add(agl_hosts, agl_host)
                set agl_files to list_add(agl_files, agl_path)
                if agl_stats.first_date is "-" then
                    set agl_stats.first_date to agl_entry.date
                else if date_key(agl_entry.date) < date_key(agl_stats.first_date) then
                    set agl_stats.first_date to agl_entry.date
                end
                if agl_stats.last_date is "-" then
                    set agl_stats.last_date to agl_entry.date
                else if date_key(agl_entry.date) > date_key(agl_stats.last_date) then
                    set agl_stats.last_date to agl_entry.date
                end
                set agl_date_groups to group_visit(agl_date_groups, agl_entry.date, agl_entry.bytes, agl_host)
                set agl_host_groups to group_visit(agl_host_groups, agl_host, agl_entry.bytes, agl_host)
                set agl_file_groups to group_visit(agl_file_groups, agl_path, agl_entry.bytes, agl_host)
                set agl_browser_groups to group_visit(agl_browser_groups, agl_entry.browser, agl_entry.bytes, agl_host)
                set agl_os_groups to group_visit(agl_os_groups, agl_entry.os, agl_entry.bytes, agl_host)
                set agl_status_groups to group_visit(agl_status_groups, to_text(agl_entry.status), agl_entry.bytes, agl_host)
                set agl_method_groups to group_visit(agl_method_groups, agl_entry.method, agl_entry.bytes, agl_host)
                set agl_mime_groups to group_visit(agl_mime_groups, agl_entry.mime, agl_entry.bytes, agl_host)
                set agl_hour_groups to group_visit(agl_hour_groups, agl_entry.hour, agl_entry.bytes, agl_host)
                if agl_entry.is_static is yes then
                    set agl_static_files to list_add(agl_static_files, agl_path)
                    set agl_static_groups to group_visit(agl_static_groups, agl_path, agl_entry.bytes, agl_host)
                end
                if agl_entry.status is 404 then
                    set agl_missing to list_add(agl_missing, agl_path)
                    set agl_missing_groups to group_visit(agl_missing_groups, agl_path, agl_entry.bytes, agl_host)
                end
                if agl_entry.referrer is not "-" and agl_entry.referrer is not "" then
                    set agl_referrers to list_add(agl_referrers, agl_entry.referrer)
                    set agl_referrer_groups to group_visit(agl_referrer_groups, agl_entry.referrer, agl_entry.bytes, agl_host)
                end
                if agl_entry.referrer_site is not "-" and agl_entry.referrer_site is not "" then
                    set agl_site_groups to group_visit(agl_site_groups, agl_entry.referrer_site, agl_entry.bytes, agl_host)
                end
                if agl_entry.user_agent is not "-" and agl_entry.user_agent is not "" then
                    set agl_agents to list_add(agl_agents, agl_entry.user_agent)
                    set agl_agent_groups to group_visit(agl_agent_groups, agl_entry.user_agent, agl_entry.bytes, agl_host)
                end
            end
        end
        set agl_stats.unique_visitors to length(agl_visitors)
        set agl_stats.unique_files to length(agl_files)
        set agl_stats.unique_static_files to length(agl_static_files)
        set agl_stats.unique_404 to length(agl_missing)
        set agl_stats.unique_referrers to length(agl_referrers)
        set agl_stats.unique_user_agents to length(agl_agents)
        set agl_stats.unique_hosts to length(agl_hosts)
        set agl_stats.visitors_by_date to sort(groups_to_rows(agl_date_groups), "label")
        set agl_stats.requests_by_date to agl_stats.visitors_by_date
        set agl_stats.hosts to groups_to_rows(agl_host_groups)
        set agl_stats.files to groups_to_rows(agl_file_groups)
        set agl_stats.static_files to groups_to_rows(agl_static_groups)
        set agl_stats.not_found to groups_to_rows(agl_missing_groups)
        set agl_stats.referrers to groups_to_rows(agl_referrer_groups)
        set agl_stats.referrer_sites to groups_to_rows(agl_site_groups)
        set agl_stats.user_agents to groups_to_rows(agl_agent_groups)
        set agl_stats.browsers to groups_to_rows(agl_browser_groups)
        set agl_stats.operating_systems to groups_to_rows(agl_os_groups)
        set agl_stats.status_codes to groups_to_rows(agl_status_groups)
        set agl_stats.methods to groups_to_rows(agl_method_groups)
        set agl_stats.mime_types to groups_to_rows(agl_mime_groups)
        set agl_stats.hours to sort(groups_to_rows(agl_hour_groups), "label")
        set agl_stats.generated_at to time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S")
        give back agl_stats
    end
    // ---- panels and sorting -------------------------------------------------
    to panel_title(pnt_panel)
        if pnt_panel is "visitors" then
            give back "Visitors by date"
        else if pnt_panel is "requests" then
            give back "Requests by date"
        else if pnt_panel is "hosts" then
            give back "Hosts"
        else if pnt_panel is "files" then
            give back "Requested files"
        else if pnt_panel is "static" then
            give back "Static files"
        else if pnt_panel is "not_found" then
            give back "404 URLs"
        else if pnt_panel is "referrers" then
            give back "Referrers"
        else if pnt_panel is "referrer_sites" then
            give back "Referring sites"
        else if pnt_panel is "user_agents" then
            give back "User agents"
        else if pnt_panel is "browsers" then
            give back "Browsers"
        else if pnt_panel is "operating_systems" then
            give back "Operating systems"
        else if pnt_panel is "status_codes" then
            give back "Status codes"
        else if pnt_panel is "methods" then
            give back "Methods"
        else if pnt_panel is "mime_types" then
            give back "MIME types"
        else if pnt_panel is "hours" then
            give back "Hourly distribution"
        end
        give back pnt_panel
    end
    to panel_short(pns_panel)
        if pns_panel is "visitors" then
            give back "Visitors"
        else if pns_panel is "requests" then
            give back "Requests"
        else if pns_panel is "hosts" then
            give back "Hosts"
        else if pns_panel is "files" then
            give back "Files"
        else if pns_panel is "static" then
            give back "Static"
        else if pns_panel is "not_found" then
            give back "404s"
        else if pns_panel is "referrers" then
            give back "Referrers"
        else if pns_panel is "referrer_sites" then
            give back "Sites"
        else if pns_panel is "user_agents" then
            give back "Agents"
        else if pns_panel is "browsers" then
            give back "Browsers"
        else if pns_panel is "operating_systems" then
            give back "OS"
        else if pns_panel is "status_codes" then
            give back "Status"
        else if pns_panel is "methods" then
            give back "Methods"
        else if pns_panel is "mime_types" then
            give back "MIME"
        else if pns_panel is "hours" then
            give back "Hours"
        end
        give back pns_panel
    end
    to panel_rows(pnr_stats, pnr_panel)
        if pnr_panel is "visitors" then
            give back pnr_stats.visitors_by_date
        else if pnr_panel is "requests" then
            give back pnr_stats.requests_by_date
        else if pnr_panel is "hosts" then
            give back pnr_stats.hosts
        else if pnr_panel is "files" then
            give back pnr_stats.files
        else if pnr_panel is "static" then
            give back pnr_stats.static_files
        else if pnr_panel is "not_found" then
            give back pnr_stats.not_found
        else if pnr_panel is "referrers" then
            give back pnr_stats.referrers
        else if pnr_panel is "referrer_sites" then
            give back pnr_stats.referrer_sites
        else if pnr_panel is "user_agents" then
            give back pnr_stats.user_agents
        else if pnr_panel is "browsers" then
            give back pnr_stats.browsers
        else if pnr_panel is "operating_systems" then
            give back pnr_stats.operating_systems
        else if pnr_panel is "status_codes" then
            give back pnr_stats.status_codes
        else if pnr_panel is "methods" then
            give back pnr_stats.methods
        else if pnr_panel is "mime_types" then
            give back pnr_stats.mime_types
        else if pnr_panel is "hours" then
            give back pnr_stats.hours
        end
        give back []
    end
    to sort_panel(sop_rows, sop_field, sop_desc)
        set sop_sorted to sop_rows
        if not is_list(sop_sorted) or length(sop_sorted) is 0 then
            give back []
        end
        if sop_field is "label" then
            set sop_sorted to sort(sop_rows, "label")
        else if sop_field is "bandwidth" then
            set sop_sorted to sort(sop_rows, "bandwidth")
        else if sop_field is "visitors" then
            set sop_sorted to sort(sop_rows, "visitors")
        else
            set sop_sorted to sort(sop_rows, "hits")
        end
        if sop_desc is yes then
            set sop_sorted to reverse(sop_sorted)
        end
        give back sop_sorted
    end
    to rows_for(rwf_stats, rwf_state)
        give back sort_panel(panel_rows(rwf_stats, rwf_state.panel), rwf_state.sort_field, rwf_state.sort_desc)
    end
    to panel_index(pni_panel)
        set pni_index to 0
        while pni_index < length(PANEL_ORDER)
            if PANEL_ORDER[pni_index] is pni_panel then
                give back pni_index
            end
            set pni_index to pni_index + 1
        end
        give back 0
    end
    to next_panel(nxp_panel, nxp_delta)
        set nxp_index to panel_index(nxp_panel) + nxp_delta
        if nxp_index < 0 then
            set nxp_index to length(PANEL_ORDER) - 1
        end
        if nxp_index >= length(PANEL_ORDER) then
            set nxp_index to 0
        end
        give back PANEL_ORDER[nxp_index]
    end
    // ---- terminal state and rendering --------------------------------------
    to initial_state(ins_page_size)
        set ins_size to ins_page_size
        if ins_size < 1 then
            set ins_size to DEFAULT_PAGE_SIZE
        end
        give back {panel: "visitors", selected: 0, offset: 0, page_size: ins_size, sort_field: "hits", sort_desc: yes, show_help: no, paused: no, running: yes, message: ""}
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
        if cys_state.sort_field is "hits" then
            give back {field: "visitors", desc: yes}
        else if cys_state.sort_field is "visitors" then
            give back {field: "bandwidth", desc: yes}
        else if cys_state.sort_field is "bandwidth" then
            give back {field: "label", desc: no}
        end
        give back {field: "hits", desc: yes}
    end
    to apply_key(apk_state, apk_key, apk_count)
        set apk_command to text.lowercase(text.trim(apk_key))
        if apk_command is "q" or apk_command is "quit" or apk_command is "exit" then
            set apk_state.running to no
            give back apk_state
        end
        if apk_command is "tab" or apk_command is "t" or apk_command is "right" or apk_command is "]" then
            set apk_state.panel to next_panel(apk_state.panel, 1)
            set apk_state.selected to 0
            set apk_state.offset to 0
            set apk_state.sort_field to "hits"
            set apk_state.sort_desc to yes
            set apk_state.message to "Showing " + panel_title(apk_state.panel)
        else if apk_command is "[" or apk_command is "left" or apk_command is "backtab" then
            set apk_state.panel to next_panel(apk_state.panel, -1)
            set apk_state.selected to 0
            set apk_state.offset to 0
            set apk_state.sort_field to "hits"
            set apk_state.sort_desc to yes
            set apk_state.message to "Showing " + panel_title(apk_state.panel)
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
    to panel_line(pnl_row, pnl_selected)
        set pnl_marker to " "
        if pnl_selected is yes then
            set pnl_marker to ">"
        end
        give back pnl_marker + " " + fit(pnl_row.label, 42) + " " + fit_right(to_text(pnl_row.hits), 8) + " " + fit_right(to_text(pnl_row.visitors), 10) + " " + fit_right(format_bytes(pnl_row.bandwidth), 12)
    end
    to ansi_clear(anc_marker)
        set anc_escape to bytes.text([27])
        give back anc_escape + "[2J" + anc_escape + "[H"
    end
    to render_tabs(rts_stats, rts_state)
        set rts_parts to []
        for each rts_panel in PANEL_ORDER
            if rts_panel is rts_state.panel then
                set rts_parts to push(rts_parts, "[" + panel_short(rts_panel) + "]")
            else
                set rts_parts to push(rts_parts, " " + panel_short(rts_panel) + " ")
            end
        end
        give back text.join(rts_parts, "")
    end
    to render_screen(rsc_stats, rsc_state)
        set rsc_lines to []
        set rsc_lines to push(rsc_lines, ansi_clear(0))
        set rsc_lines to push(rsc_lines, "GOACCESS  " + APP_NAME + " " + APP_VERSION + "  " + rsc_stats.generated_at)
        set rsc_lines to push(rsc_lines, "Requests " + to_text(rsc_stats.total) + "  Valid " + to_text(rsc_stats.valid) + "  Invalid " + to_text(rsc_stats.invalid) + "  Visitors " + to_text(rsc_stats.unique_visitors) + "  Files " + to_text(rsc_stats.unique_files) + "  Bandwidth " + format_bytes(rsc_stats.bandwidth))
        set rsc_lines to push(rsc_lines, "Range " + rsc_stats.first_date + " to " + rsc_stats.last_date + "  404s " + to_text(rsc_stats.unique_404) + "  Referrers " + to_text(rsc_stats.unique_referrers) + "  Agents " + to_text(rsc_stats.unique_user_agents))
        set rsc_lines to push(rsc_lines, "")
        set rsc_lines to push(rsc_lines, render_tabs(rsc_stats, rsc_state))
        set rsc_lines to push(rsc_lines, panel_title(rsc_state.panel) + "   sort=" + rsc_state.sort_field)
        if rsc_state.paused is yes then
            set rsc_lines to push(rsc_lines, "PAUSED")
        end
        set rsc_lines to push(rsc_lines, "  " + fit("LABEL", 42) + " " + fit_right("HITS", 8) + " " + fit_right("VISITORS", 10) + " " + fit_right("BANDWIDTH", 12))
        set rsc_rows to rows_for(rsc_stats, rsc_state)
        if length(rsc_rows) is 0 then
            set rsc_lines to push(rsc_lines, "  (no data for this panel)")
        else
            set rsc_last to smaller(rsc_state.offset + rsc_state.page_size - 1, length(rsc_rows) - 1)
            for each rsc_index from rsc_state.offset to rsc_last
                set rsc_lines to push(rsc_lines, panel_line(rsc_rows[rsc_index], rsc_index is rsc_state.selected))
            end
        end
        set rsc_lines to push(rsc_lines, "")
        if rsc_state.show_help is yes then
            set rsc_lines to push(rsc_lines, "Keys: tab next panel, [/left previous panel, j/down next, k/up previous")
            set rsc_lines to push(rsc_lines, "      g/home first, end last, next/pgdn page down, prev/pgup page up")
            set rsc_lines to push(rsc_lines, "      s sort, p pause, h/? help, c clear, r/Enter refresh, q quit")
        else
            set rsc_lines to push(rsc_lines, "Keys: tab panel  j/k move  next/prev page  s sort  p pause  h help  q quit")
        end
        set rsc_lines to push(rsc_lines, "Selected " + to_text(rsc_state.selected + 1) + " of " + to_text(length(rsc_rows)) + "  " + rsc_state.message)
        give back text.join(rsc_lines, "\n")
    end
    to help_text(hlt_marker)
        give back APP_NAME + " " + APP_VERSION + " - a real-time Redblue web log analyzer\n\nUsage:\n  rb run src/app-goaccess.rb --log FILE [--tui]\n  rb run src/app-goaccess.rb --log FILE --report\n  rb run src/app-goaccess.rb --log FILE --json\n  rb run src/app-goaccess.rb --log FILE --html OUT.html\n  rb run src/app-goaccess.rb --serve --out OUT.html\n  rb run src/app-goaccess.rb --help\n\nOptions:\n  --log FILE         access log to analyze\n  --format FORMAT    combined (default), common, or vhost\n  --html FILE        write the HTML dashboard and exit\n  --report           print a plain-text report and exit\n  --json             print the aggregate stats as JSON and exit\n  --tui              run the interactive terminal dashboard\n  --serve            read log lines from stdin and rewrite --out HTML\n  --out FILE         HTML file refreshed by --serve\n  --interval N       seconds between refreshes (default 1)\n  --page-size N      TUI rows per page (default 15)\n  --limit N          rows per panel in HTML/report (default 20)\n  --help             show this help\n\nKeys:\n  tab / [            next or previous panel\n  j/down, k/up       move the selection\n  next/prev          page down or up\n  g/home, end        first or last row\n  s                  cycle sort: hits, visitors, bandwidth, label\n  p                  pause or resume refresh\n  h/?                toggle help\n  c                  clear the status message\n  r/Enter            refresh the analyzer\n  q                  quit\n\nRedblue has no TCP listener, raw key or terminal-size API, so --serve rewrites\nan HTML file for an external static server and the TUI waits for Enter. See\ndocs/OUT_OF_SCOPE_FINDINGS_LEDGER.md for the tracked core limitations."
    end
    // ---- plain text and HTML dashboards ------------------------------------
    to render_report(rrp_stats, rrp_options)
        set rrp_limit to rrp_options.limit
        if rrp_limit < 1 then
            set rrp_limit to DEFAULT_LIMIT
        end
        set rrp_lines to []
        set rrp_lines to push(rrp_lines, "GOACCESS  " + APP_NAME + " " + APP_VERSION)
        set rrp_lines to push(rrp_lines, "Generated " + rrp_stats.generated_at)
        set rrp_lines to push(rrp_lines, "Requests " + to_text(rrp_stats.total) + "  Valid " + to_text(rrp_stats.valid) + "  Invalid " + to_text(rrp_stats.invalid))
        set rrp_lines to push(rrp_lines, "Unique visitors " + to_text(rrp_stats.unique_visitors) + "  Files " + to_text(rrp_stats.unique_files) + "  Static " + to_text(rrp_stats.unique_static_files) + "  404s " + to_text(rrp_stats.unique_404))
        set rrp_lines to push(rrp_lines, "Referrers " + to_text(rrp_stats.unique_referrers) + "  User agents " + to_text(rrp_stats.unique_user_agents) + "  Hosts " + to_text(rrp_stats.unique_hosts))
        set rrp_lines to push(rrp_lines, "Bandwidth " + format_bytes(rrp_stats.bandwidth) + "  Range " + rrp_stats.first_date + " to " + rrp_stats.last_date)
        for each rrp_panel in PANEL_ORDER
            set rrp_rows to sort_panel(panel_rows(rrp_stats, rrp_panel), "hits", yes)
            set rrp_lines to push(rrp_lines, "")
            set rrp_lines to push(rrp_lines, panel_title(rrp_panel))
            set rrp_lines to push(rrp_lines, "  " + fit("LABEL", 42) + " " + fit_right("HITS", 8) + " " + fit_right("VISITORS", 10) + " " + fit_right("BANDWIDTH", 12))
            if length(rrp_rows) is 0 then
                set rrp_lines to push(rrp_lines, "  (no data)")
            else
                set rrp_last to smaller(rrp_limit - 1, length(rrp_rows) - 1)
                for each rrp_index from 0 to rrp_last
                    set rrp_lines to push(rrp_lines, panel_line(rrp_rows[rrp_index], no))
                end
            end
        end
        give back text.join(rrp_lines, "\n")
    end
    to html_escape(hte_value)
        set hte_text to to_text(hte_value)
        set hte_text to text.replace(hte_text, "&", "&amp;")
        set hte_text to text.replace(hte_text, "<", "&lt;")
        set hte_text to text.replace(hte_text, ">", "&gt;")
        set hte_text to text.replace(hte_text, "\"", "&quot;")
        set hte_text to text.replace(hte_text, "'", "&#39;")
        give back hte_text
    end
    to panel_max_hits(pmh_rows)
        set pmh_max to 1
        for each pmh_row in pmh_rows
            if pmh_row.hits > pmh_max then
                set pmh_max to pmh_row.hits
            end
        end
        give back pmh_max
    end
    to render_panel_html(rph_stats, rph_panel, rph_limit)
        set rph_rows to sort_panel(panel_rows(rph_stats, rph_panel), "hits", yes)
        set rph_max to panel_max_hits(rph_rows)
        set rph_lines to []
        set rph_lines to push(rph_lines, "<section class=\"panel\">")
        set rph_lines to push(rph_lines, "<h2>" + html_escape(panel_title(rph_panel)) + "</h2>")
        if length(rph_rows) is 0 then
            set rph_lines to push(rph_lines, "<p class=\"empty\">No data.</p>")
        else
            set rph_lines to push(rph_lines, "<table>")
            set rph_lines to push(rph_lines, "<thead><tr><th>Label</th><th class=\"num\">Hits</th><th class=\"num\">Visitors</th><th class=\"num\">Bandwidth</th><th>Share</th></tr></thead>")
            set rph_lines to push(rph_lines, "<tbody>")
            set rph_last to smaller(rph_limit - 1, length(rph_rows) - 1)
            for each rph_index from 0 to rph_last
                set rph_row to rph_rows[rph_index]
                set rph_pct to 0
                if rph_max > 0 then
                    set rph_pct to math.round(rph_row.hits * 100 / rph_max)
                end
                set rph_lines to push(rph_lines, "<tr><td class=\"label\">" + html_escape(rph_row.label) + "</td><td class=\"num\">" + to_text(rph_row.hits) + "</td><td class=\"num\">" + to_text(rph_row.visitors) + "</td><td class=\"num\">" + html_escape(format_bytes(rph_row.bandwidth)) + "</td><td><span class=\"bar\" style=\"width:" + to_text(rph_pct) + "%\"></span></td></tr>")
            end
            set rph_lines to push(rph_lines, "</tbody>")
            set rph_lines to push(rph_lines, "</table>")
        end
        set rph_lines to push(rph_lines, "</section>")
        give back text.join(rph_lines, "\n")
    end
    to render_html(rht_stats, rht_options)
        set rht_limit to rht_options.limit
        if rht_limit < 1 then
            set rht_limit to DEFAULT_LIMIT
        end
        set rht_lines to []
        set rht_lines to push(rht_lines, "<!DOCTYPE html>")
        set rht_lines to push(rht_lines, "<html lang=\"en\"><head><meta charset=\"utf-8\">")
        if rht_options.interval > 0 then
            set rht_lines to push(rht_lines, "<meta http-equiv=\"refresh\" content=\"" + to_text(math.floor(rht_options.interval)) + "\">")
        end
        set rht_lines to push(rht_lines, "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">")
        set rht_lines to push(rht_lines, "<title>" + APP_NAME + " dashboard</title>")
        set rht_lines to push(rht_lines, "<style>")
        set rht_lines to push(rht_lines, ":root{color-scheme:dark}*{box-sizing:border-box}body{margin:0;padding:24px;background:#0f1419;color:#e6edf3;font:14px/1.5 ui-monospace,Menlo,Consolas,monospace}h1{font-size:22px;margin:0 0 4px}h2{font-size:15px;margin:0 0 12px;color:#79c0ff}.meta{color:#8b949e;margin-bottom:18px}.cards{display:flex;flex-wrap:wrap;gap:12px;margin-bottom:22px}.card{background:#161b22;border:1px solid #30363d;border-radius:8px;padding:10px 16px;min-width:150px}.card b{display:block;font-size:20px;color:#f0f6fc}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(420px,1fr));gap:18px}.panel{background:#161b22;border:1px solid #30363d;border-radius:8px;padding:14px;overflow:auto}table{width:100%;border-collapse:collapse}th,td{text-align:left;padding:5px 8px;border-bottom:1px solid #21262d;white-space:nowrap}.num{text-align:right}th{color:#8b949e;font-weight:600}.label{max-width:320px;overflow:hidden;text-overflow:ellipsis}.bar{display:block;height:8px;min-width:2px;background:linear-gradient(90deg,#1f6feb,#3fb950);border-radius:4px}.empty{color:#8b949e}</style>")
        set rht_lines to push(rht_lines, "</head><body>")
        set rht_lines to push(rht_lines, "<h1>" + APP_NAME + " dashboard</h1>")
        set rht_lines to push(rht_lines, "<div class=\"meta\">Generated " + html_escape(rht_stats.generated_at) + " &middot; " + html_escape(rht_stats.first_date) + " to " + html_escape(rht_stats.last_date) + "</div>")
        set rht_lines to push(rht_lines, "<div class=\"cards\">")
        set rht_lines to push(rht_lines, "<div class=\"card\">Requests<b>" + to_text(rht_stats.total) + "</b></div>")
        set rht_lines to push(rht_lines, "<div class=\"card\">Valid<b>" + to_text(rht_stats.valid) + "</b></div>")
        set rht_lines to push(rht_lines, "<div class=\"card\">Invalid<b>" + to_text(rht_stats.invalid) + "</b></div>")
        set rht_lines to push(rht_lines, "<div class=\"card\">Visitors<b>" + to_text(rht_stats.unique_visitors) + "</b></div>")
        set rht_lines to push(rht_lines, "<div class=\"card\">Files<b>" + to_text(rht_stats.unique_files) + "</b></div>")
        set rht_lines to push(rht_lines, "<div class=\"card\">404s<b>" + to_text(rht_stats.unique_404) + "</b></div>")
        set rht_lines to push(rht_lines, "<div class=\"card\">Bandwidth<b>" + html_escape(format_bytes(rht_stats.bandwidth)) + "</b></div>")
        set rht_lines to push(rht_lines, "</div>")
        set rht_lines to push(rht_lines, "<div class=\"grid\">")
        for each rht_panel in PANEL_ORDER
            set rht_lines to push(rht_lines, render_panel_html(rht_stats, rht_panel, rht_limit))
        end
        set rht_lines to push(rht_lines, "</div>")
        if length(rht_stats.errors) > 0 then
            set rht_lines to push(rht_lines, "<section class=\"panel\"><h2>Parse warnings</h2><ul>")
            set rht_error_limit to smaller(9, length(rht_stats.errors) - 1)
            for each rht_error_index from 0 to rht_error_limit
                set rht_lines to push(rht_lines, "<li>" + html_escape(rht_stats.errors[rht_error_index]) + "</li>")
            end
            set rht_lines to push(rht_lines, "</ul></section>")
        end
        set rht_lines to push(rht_lines, "</body></html>")
        give back text.join(rht_lines, "\n")
    end
    // ---- command line -------------------------------------------------------
    to parse_args(par_arguments)
        set par_options to {log: nothing, html: nothing, out: nothing, json: no, report: no, tui: no, serve: no, help: no, format: "combined", interval: 1, page_size: DEFAULT_PAGE_SIZE, limit: DEFAULT_LIMIT}
        set par_index to 0
        while par_index < length(par_arguments)
            set par_argument to par_arguments[par_index]
            if par_argument is "--help" or par_argument is "-h" or par_argument is "help" then
                set par_options.help to yes
            else if par_argument is "--json" then
                set par_options.json to yes
            else if par_argument is "--report" then
                set par_options.report to yes
            else if par_argument is "--tui" then
                set par_options.tui to yes
            else if par_argument is "--serve" then
                set par_options.serve to yes
            else if par_argument is "--log" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options.log to par_arguments[par_index]
                end
            else if text.starts_with(par_argument, "--log=") then
                set par_options.log to slice_safe(par_argument, 6, length(par_argument) - 6)
            else if par_argument is "--html" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options.html to par_arguments[par_index]
                end
            else if text.starts_with(par_argument, "--html=") then
                set par_options.html to slice_safe(par_argument, 7, length(par_argument) - 7)
            else if par_argument is "--out" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options.out to par_arguments[par_index]
                end
            else if text.starts_with(par_argument, "--out=") then
                set par_options.out to slice_safe(par_argument, 6, length(par_argument) - 6)
            else if par_argument is "--format" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options.format to text.lowercase(par_arguments[par_index])
                end
            else if text.starts_with(par_argument, "--format=") then
                set par_options.format to text.lowercase(slice_safe(par_argument, 9, length(par_argument) - 9))
            else if par_argument is "--interval" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options.interval to larger(0, number_or(par_arguments[par_index], 1))
                end
            else if text.starts_with(par_argument, "--interval=") then
                set par_options.interval to larger(0, number_or(slice_safe(par_argument, 11, length(par_argument) - 11), 1))
            else if par_argument is "--page-size" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options.page_size to larger(1, math.floor(number_or(par_arguments[par_index], DEFAULT_PAGE_SIZE)))
                end
            else if text.starts_with(par_argument, "--page-size=") then
                set par_options.page_size to larger(1, math.floor(number_or(slice_safe(par_argument, 12, length(par_argument) - 12), DEFAULT_PAGE_SIZE)))
            else if par_argument is "--limit" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options.limit to larger(1, math.floor(number_or(par_arguments[par_index], DEFAULT_LIMIT)))
                end
            else if text.starts_with(par_argument, "--limit=") then
                set par_options.limit to larger(1, math.floor(number_or(slice_safe(par_argument, 8, length(par_argument) - 8), DEFAULT_LIMIT)))
            end
            set par_index to par_index + 1
        end
        give back par_options
    end
    to read_log_lines(rll_path)
        if not is_text(rll_path) or rll_path is "" then
            give back {ok: no, lines: [], message: "no log file given"}
        end
        if files.exists(rll_path) is no then
            give back {ok: no, lines: [], message: "log file not found: " + rll_path}
        end
        set rll_text to ""
        try
            set rll_text to files.read(rll_path)
        catch error of Error rll_problem
            give back {ok: no, lines: [], message: "cannot read " + rll_path + ": " + rll_problem.message}
        end
        set rll_lines to text.split(rll_text, "\n")
        give back {ok: yes, lines: rll_lines, message: ""}
    end
    to read_and_aggregate(raa_options)
        set raa_read to read_log_lines(raa_options.log)
        if raa_read.ok is no then
            give back {ok: no, stats: empty_stats(0), message: raa_read.message}
        end
        give back {ok: yes, stats: aggregate_lines(raa_read.lines, raa_options.format), message: ""}
    end
    to write_html(wht_path, wht_stats, wht_options)
        set wht_html to render_html(wht_stats, wht_options)
        try
            files.write(wht_path, wht_html)
        catch error of Error wht_problem
            give back {ok: no, message: "cannot write " + wht_path + ": " + wht_problem.message}
        end
        give back {ok: yes, message: ""}
    end
    to run_once(ron_options)
        set ron_result to read_and_aggregate(ron_options)
        if ron_result.ok is no then
            console.error("Error: " + ron_result.message)
            give back nothing
        end
        if ron_options.json is yes then
            say json.stringify(ron_result.stats)
            give back nothing
        end
        if ron_options.report is yes then
            say render_report(ron_result.stats, ron_options)
            give back nothing
        end
        if ron_options.html is not nothing then
            set ron_write to write_html(ron_options.html, ron_result.stats, ron_options)
            if ron_write.ok is no then
                console.error("Error: " + ron_write.message)
            else
                say "Wrote HTML dashboard to " + ron_options.html
            end
        end
        give back nothing
    end
    to run_tui(rtu_options)
        if rtu_options.log is nothing then
            console.error("Error: --log FILE is required for the TUI.")
            give back nothing
        end
        set rtu_stats to empty_stats(0)
        set rtu_state to initial_state(rtu_options.page_size)
        while rtu_state.running is yes
            set rtu_result to read_and_aggregate(rtu_options)
            if rtu_result.ok is no then
                console.error("Error: " + rtu_result.message)
                give back nothing
            end
            set rtu_stats to rtu_result.stats
            say render_screen(rtu_stats, rtu_state)
            print "> "
            set rtu_key to ""
            try
                set rtu_key to input()
            catch error
                set rtu_key to "q"
            end
            set rtu_count to length(rows_for(rtu_stats, rtu_state))
            set rtu_state to apply_key(rtu_state, rtu_key, rtu_count)
            if rtu_state.running is yes and rtu_state.paused is no then
                if rtu_options.interval > 0 then
                    time.sleep(rtu_options.interval)
                end
            end
        end
        say "Goodbye."
        give back nothing
    end
    to run_server(rsv_options)
        set rsv_lines to []
        if rsv_options.log is not nothing then
            set rsv_seed to read_log_lines(rsv_options.log)
            if rsv_seed.ok is no then
                console.error("Error: " + rsv_seed.message)
                give back nothing
            end
            set rsv_lines to rsv_seed.lines
        end
        if rsv_options.out is nothing then
            while yes
                set rsv_line to ""
                set rsv_more to yes
                try
                    set rsv_line to input()
                catch error
                    set rsv_more to no
                end
                if rsv_more is no then
                    break
                end
                if rsv_line is "" then
                    break
                end
                set rsv_lines to push(rsv_lines, rsv_line)
            end
            set rsv_stats to aggregate_lines(rsv_lines, rsv_options.format)
            say render_html(rsv_stats, rsv_options)
            give back nothing
        end
        set rsv_stats to aggregate_lines(rsv_lines, rsv_options.format)
        set rsv_write to write_html(rsv_options.out, rsv_stats, rsv_options)
        if rsv_write.ok is no then
            console.error("Error: " + rsv_write.message)
            give back nothing
        end
        say "Serving dashboard to " + rsv_options.out + " (stdin line stream; Ctrl-D to stop)."
        while yes
            set rsv_line to ""
            set rsv_more to yes
            try
                set rsv_line to input()
            catch error
                set rsv_more to no
            end
            if rsv_more is no then
                break
            end
            if rsv_line is "" then
                break
            end
            if text.trim(rsv_line) is not "" then
                set rsv_lines to push(rsv_lines, rsv_line)
                set rsv_stats to aggregate_lines(rsv_lines, rsv_options.format)
                set rsv_write to write_html(rsv_options.out, rsv_stats, rsv_options)
            end
        end
        give back nothing
    end
    to main(mna_arguments)
        set mna_options to parse_args(mna_arguments)
        if mna_options.help is yes then
            say help_text(0)
            give back nothing
        end
        if mna_options.serve is yes then
            run_server(mna_options)
            give back nothing
        end
        if mna_options.json is yes or mna_options.report is yes or mna_options.html is not nothing then
            run_once(mna_options)
            give back nothing
        end
        run_tui(mna_options)
    end
    export all
end
