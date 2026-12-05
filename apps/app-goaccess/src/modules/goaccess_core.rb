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
    constant APP_VERSION to "0.2.0"
    constant DEFAULT_LIMIT to 20
    constant DEFAULT_PAGE_SIZE to 15
    constant CHECKPOINT_VERSION to 1
    constant DEFAULT_CHECKPOINT_SUFFIX to ".goaccess.ckpt"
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
                set pdc_pair to hex_to_number(slice_safe(pdc_text, pdc_index + 1, 2))
                if pdc_pair is not nothing then
                    set pdc_bytes to push(pdc_bytes, pdc_pair)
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
    to is_leap_year(ily_year)
        if ily_year % 4 is not 0 then
            give back no
        end
        if ily_year % 100 is not 0 then
            give back yes
        end
        if ily_year % 400 is 0 then
            give back yes
        end
        give back no
    end
    to days_in_month(dim_month, dim_year)
        if dim_month is 2 then
            if is_leap_year(dim_year) is yes then
                give back 29
            end
            give back 28
        end
        set dim_days to [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        if dim_month < 1 or dim_month > 12 then
            give back 0
        end
        give back dim_days[dim_month - 1]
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
        if not is_digits(pat_date_parts[0]) or not is_digits(pat_date_parts[2]) then
            give back {ok: no, message: "timestamp has an invalid date"}
        end
        set pat_day to number_or(pat_date_parts[0], -1)
        set pat_month to month_number(pat_date_parts[1])
        set pat_year to number_or(pat_date_parts[2], -1)
        if pat_day < 1 or pat_month < 1 or pat_year < 1970 or pat_year > 9999 then
            give back {ok: no, message: "timestamp has an invalid date"}
        end
        if pat_day > days_in_month(pat_month, pat_year) then
            give back {ok: no, message: "timestamp has an invalid date"}
        end
        if not is_digits(pat_parts[1]) or not is_digits(pat_parts[2]) then
            give back {ok: no, message: "timestamp has an invalid time"}
        end
        set pat_hour to number_or(pat_parts[1], -1)
        set pat_minute to number_or(pat_parts[2], -1)
        set pat_second_text to pat_parts[3]
        set pat_space to text.index_of(pat_second_text, " ")
        set pat_second_raw to pat_second_text
        if pat_space is not nothing then
            set pat_second_raw to slice_safe(pat_second_text, 0, pat_space)
        end
        if not is_digits(pat_second_raw) then
            give back {ok: no, message: "timestamp has an invalid time"}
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
        if pln_format is "vhost" and length(pln_tokens) >= 8 then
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
        if not is_digits(pln_status_text) then
            give back {ok: no, message: "line has an invalid status", entry: nothing}
        end
        set pln_status to number_or(pln_status_text, -1)
        if pln_status < 100 or pln_status > 599 then
            give back {ok: no, message: "line has an invalid status", entry: nothing}
        end
        set pln_bytes to 0
        if pln_bytes_text is not "-" then
            if not is_digits(pln_bytes_text) then
                give back {ok: no, message: "line has an invalid byte count", entry: nothing}
            end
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
        if not is_list(mge_map.entries) then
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
    to field_or(for_record, for_key, for_fallback)
        if not is_record(for_record) then
            give back for_fallback
        end
        set for_value to nothing
        if for_key is "offset" then
            set for_value to for_record.offset
        else if for_key is "appended" then
            set for_value to for_record.appended
        else if for_key is "rebuilds" then
            set for_value to for_record.rebuilds
        else if for_key is "checkpoint_saves" then
            set for_value to for_record.checkpoint_saves
        else if for_key is "checkpoint_errors" then
            set for_value to for_record.checkpoint_errors
        else if for_key is "up" then
            set for_value to for_record.up
        else if for_key is "valid_total" then
            set for_value to for_record.valid_total
        else if for_key is "invalid_total" then
            set for_value to for_record.invalid_total
        else if for_key is "bandwidth_total" then
            set for_value to for_record.bandwidth_total
        end
        if for_value is nothing then
            give back for_fallback
        end
        give back for_value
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
    to empty_accumulator(eac_marker)
        give back {total: 0, valid: 0, invalid: 0, bandwidth: 0, first_date: "-", last_date: "-", errors: [], visitors_list: [], files_list: [], static_list: [], missing_list: [], referrers_list: [], agents_list: [], hosts_list: [], date_groups: collections.defaultdict(nothing), host_groups: collections.defaultdict(nothing), file_groups: collections.defaultdict(nothing), static_groups: collections.defaultdict(nothing), missing_groups: collections.defaultdict(nothing), referrer_groups: collections.defaultdict(nothing), site_groups: collections.defaultdict(nothing), agent_groups: collections.defaultdict(nothing), browser_groups: collections.defaultdict(nothing), os_groups: collections.defaultdict(nothing), status_groups: collections.defaultdict(nothing), method_groups: collections.defaultdict(nothing), mime_groups: collections.defaultdict(nothing), hour_groups: collections.defaultdict(nothing)}
    end
    to accumulate_entry(ace_acc, ace_raw)
        set ace_entry to classify(ace_raw)
        set ace_acc.total to ace_acc.total + 1
        set ace_acc.valid to ace_acc.valid + 1
        set ace_acc.bandwidth to ace_acc.bandwidth + ace_entry.bytes
        set ace_host to ace_entry.host
        set ace_path to ace_entry.path
        set ace_acc.visitors_list to list_add(ace_acc.visitors_list, ace_host)
        set ace_acc.hosts_list to list_add(ace_acc.hosts_list, ace_host)
        set ace_acc.files_list to list_add(ace_acc.files_list, ace_path)
        if ace_acc.first_date is "-" then
            set ace_acc.first_date to ace_entry.date
        else if date_key(ace_entry.date) < date_key(ace_acc.first_date) then
            set ace_acc.first_date to ace_entry.date
        end
        if ace_acc.last_date is "-" then
            set ace_acc.last_date to ace_entry.date
        else if date_key(ace_entry.date) > date_key(ace_acc.last_date) then
            set ace_acc.last_date to ace_entry.date
        end
        set ace_acc.date_groups to group_visit(ace_acc.date_groups, ace_entry.date, ace_entry.bytes, ace_host)
        set ace_acc.host_groups to group_visit(ace_acc.host_groups, ace_host, ace_entry.bytes, ace_host)
        set ace_acc.file_groups to group_visit(ace_acc.file_groups, ace_path, ace_entry.bytes, ace_host)
        set ace_acc.browser_groups to group_visit(ace_acc.browser_groups, ace_entry.browser, ace_entry.bytes, ace_host)
        set ace_acc.os_groups to group_visit(ace_acc.os_groups, ace_entry.os, ace_entry.bytes, ace_host)
        set ace_acc.status_groups to group_visit(ace_acc.status_groups, to_text(ace_entry.status), ace_entry.bytes, ace_host)
        set ace_acc.method_groups to group_visit(ace_acc.method_groups, ace_entry.method, ace_entry.bytes, ace_host)
        set ace_acc.mime_groups to group_visit(ace_acc.mime_groups, ace_entry.mime, ace_entry.bytes, ace_host)
        set ace_acc.hour_groups to group_visit(ace_acc.hour_groups, ace_entry.hour, ace_entry.bytes, ace_host)
        if ace_entry.is_static is yes then
            set ace_acc.static_list to list_add(ace_acc.static_list, ace_path)
            set ace_acc.static_groups to group_visit(ace_acc.static_groups, ace_path, ace_entry.bytes, ace_host)
        end
        if ace_entry.status is 404 then
            set ace_acc.missing_list to list_add(ace_acc.missing_list, ace_path)
            set ace_acc.missing_groups to group_visit(ace_acc.missing_groups, ace_path, ace_entry.bytes, ace_host)
        end
        if ace_entry.referrer is not "-" and ace_entry.referrer is not "" then
            set ace_acc.referrers_list to list_add(ace_acc.referrers_list, ace_entry.referrer)
            set ace_acc.referrer_groups to group_visit(ace_acc.referrer_groups, ace_entry.referrer, ace_entry.bytes, ace_host)
        end
        if ace_entry.referrer_site is not "-" and ace_entry.referrer_site is not "" then
            set ace_acc.site_groups to group_visit(ace_acc.site_groups, ace_entry.referrer_site, ace_entry.bytes, ace_host)
        end
        if ace_entry.user_agent is not "-" and ace_entry.user_agent is not "" then
            set ace_acc.agents_list to list_add(ace_acc.agents_list, ace_entry.user_agent)
            set ace_acc.agent_groups to group_visit(ace_acc.agent_groups, ace_entry.user_agent, ace_entry.bytes, ace_host)
        end
        give back ace_acc
    end
    to accumulate_line(acl_acc, acl_raw, acl_format)
        set acl_parsed to parse_line(acl_raw, acl_format)
        if acl_parsed.ok is no then
            if is_text(acl_raw) and text.trim(acl_raw) is not "" then
                set acl_acc.invalid to acl_acc.invalid + 1
                if length(acl_acc.errors) < 50 then
                    set acl_acc.errors to push(acl_acc.errors, acl_parsed.message)
                end
            end
            give back acl_acc
        end
        give back accumulate_entry(acl_acc, acl_parsed.entry)
    end
    to finalize_accumulator(fac_acc)
        set fac_stats to empty_stats(0)
        set fac_stats.total to fac_acc.total
        set fac_stats.valid to fac_acc.valid
        set fac_stats.invalid to fac_acc.invalid
        set fac_stats.bandwidth to fac_acc.bandwidth
        set fac_stats.errors to fac_acc.errors
        set fac_stats.first_date to fac_acc.first_date
        set fac_stats.last_date to fac_acc.last_date
        set fac_stats.unique_visitors to length(fac_acc.visitors_list)
        set fac_stats.unique_files to length(fac_acc.files_list)
        set fac_stats.unique_static_files to length(fac_acc.static_list)
        set fac_stats.unique_404 to length(fac_acc.missing_list)
        set fac_stats.unique_referrers to length(fac_acc.referrers_list)
        set fac_stats.unique_user_agents to length(fac_acc.agents_list)
        set fac_stats.unique_hosts to length(fac_acc.hosts_list)
        set fac_stats.visitors_by_date to sort(groups_to_rows(fac_acc.date_groups), "label")
        set fac_stats.requests_by_date to fac_stats.visitors_by_date
        set fac_stats.hosts to groups_to_rows(fac_acc.host_groups)
        set fac_stats.files to groups_to_rows(fac_acc.file_groups)
        set fac_stats.static_files to groups_to_rows(fac_acc.static_groups)
        set fac_stats.not_found to groups_to_rows(fac_acc.missing_groups)
        set fac_stats.referrers to groups_to_rows(fac_acc.referrer_groups)
        set fac_stats.referrer_sites to groups_to_rows(fac_acc.site_groups)
        set fac_stats.user_agents to groups_to_rows(fac_acc.agent_groups)
        set fac_stats.browsers to groups_to_rows(fac_acc.browser_groups)
        set fac_stats.operating_systems to groups_to_rows(fac_acc.os_groups)
        set fac_stats.status_codes to groups_to_rows(fac_acc.status_groups)
        set fac_stats.methods to groups_to_rows(fac_acc.method_groups)
        set fac_stats.mime_types to groups_to_rows(fac_acc.mime_groups)
        set fac_stats.hours to sort(groups_to_rows(fac_acc.hour_groups), "label")
        set fac_stats.generated_at to time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S")
        give back fac_stats
    end
    to aggregate_lines(agl_lines, agl_format)
        set agl_acc to empty_accumulator(0)
        if is_list(agl_lines) then
            for each agl_line in agl_lines
                set agl_acc to accumulate_line(agl_acc, agl_line, agl_format)
            end
        end
        give back finalize_accumulator(agl_acc)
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
        if apk_command is "" then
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
        else if apk_command is "r" or apk_command is "refresh" then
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
            set rsc_lines to push(rsc_lines, "      s sort, p pause, h/? help, c clear, r refresh, q/blank quit")
        else
            set rsc_lines to push(rsc_lines, "Keys: tab panel  j/k move  next/prev page  s sort  p pause  h help  r refresh  q/blank quit")
        end
        set rsc_lines to push(rsc_lines, "Selected " + to_text(rsc_state.selected + 1) + " of " + to_text(length(rsc_rows)) + "  " + rsc_state.message)
        give back text.join(rsc_lines, "\n")
    end
    to help_text(hlt_marker)
        give back APP_NAME + " " + APP_VERSION + " - a real-time Redblue web log analyzer\n\nUsage:\n  rb run src/app-goaccess.rb --log FILE [--tui]\n  rb run src/app-goaccess.rb --log FILE --report\n  rb run src/app-goaccess.rb --log FILE --json\n  rb run src/app-goaccess.rb --log FILE --html OUT.html\n  rb run src/app-goaccess.rb --log FILE --follow --html OUT.html\n  rb run src/app-goaccess.rb --log FILE --metrics metrics.prom\n  rb run src/app-goaccess.rb --serve --out OUT.html\n  rb run src/app-goaccess.rb --help\n\nOptions:\n  --log FILE         access log to analyze\n  --format FORMAT    combined (default), common, or vhost\n  --html FILE        write the HTML dashboard and exit\n  --report           print a plain-text report and exit\n  --json             print the aggregate stats as JSON and exit\n  --tui              run the interactive terminal dashboard\n  --serve            read log lines from stdin and rewrite --out HTML\n  --follow           tail the log with incremental aggregation\n  --out FILE         HTML file refreshed by --follow or --serve\n  --checkpoint FILE  crash-safe tailer checkpoint (default FILE.goaccess.ckpt)\n  --metrics FILE     write Prometheus metrics (text exposition format)\n  --max-refreshes N  stop --follow after N refresh rounds (default: forever)\n  --interval N       seconds between refreshes (default 1)\n  --page-size N      TUI rows per page (default 15)\n  --limit N          rows per panel in HTML/report (default 20)\n  --help             show this help\n\nKeys:\n  tab / [            next or previous panel\n  j/down, k/up       move the selection\n  next/prev          page down or up\n  g/home, end        first or last row\n  s                  cycle sort: hits, visitors, bandwidth, label\n  p                  pause or resume refresh\n  h/?                toggle help\n  c                  clear the status message\n  r                  refresh the analyzer\n  q / blank line     quit (a blank line is also end-of-input)\n\nRedblue has no TCP listener, raw key or terminal-size API, so --serve rewrites\nan HTML file for an external static server and the TUI waits for Enter. --follow\nre-reads the log and feeds only new complete lines into the incremental\naccumulator, saving an atomic checksummed checkpoint after every round. See\ndocs/OUT_OF_SCOPE_FINDINGS_LEDGER.md for the tracked core limitations."
    end
    // ---- Prometheus metrics -------------------------------------------------
    to prom_escape_label(pel_value)
        set pel_text to to_text(pel_value)
        set pel_text to text.replace(pel_text, "\\", "\\\\")
        set pel_text to text.replace(pel_text, "\"", "\\\"")
        set pel_text to text.replace(pel_text, "\n", "\\n")
        give back pel_text
    end
    to prom_value(pva_value)
        if not is_number(pva_value) then
            give back "0"
        end
        give back to_text(math.round(pva_value * 1000000) / 1000000)
    end
    to prom_labels(plb_pairs)
        if not is_list(plb_pairs) or length(plb_pairs) is 0 then
            give back ""
        end
        set plb_parts to []
        for each plb_pair in plb_pairs
            set plb_parts to push(plb_parts, plb_pair[0] + "=\"" + prom_escape_label(plb_pair[1]) + "\"")
        end
        give back "{" + text.join(plb_parts, ",") + "}"
    end
    to prom_sample(psm_name, psm_pairs, psm_value)
        give back psm_name + prom_labels(psm_pairs) + " " + prom_value(psm_value)
    end
    to prom_panel_lines(ppl_stats)
        set ppl_lines to []
        for each ppl_panel in PANEL_ORDER
            set ppl_rows to sort_panel(panel_rows(ppl_stats, ppl_panel), "hits", yes)
            for each ppl_row in ppl_rows
                set ppl_pairs to [["panel", ppl_panel], ["label", ppl_row.label]]
                set ppl_lines to push(ppl_lines, prom_sample("goaccess_panel_hits", ppl_pairs, ppl_row.hits))
                set ppl_lines to push(ppl_lines, prom_sample("goaccess_panel_visitors", ppl_pairs, ppl_row.visitors))
                set ppl_lines to push(ppl_lines, prom_sample("goaccess_panel_bandwidth_bytes", ppl_pairs, ppl_row.bandwidth))
            end
        end
        give back ppl_lines
    end
    to render_prometheus(rpm_stats, rpm_extra)
        set rpm_meta to rpm_extra
        if not is_record(rpm_meta) then
            set rpm_meta to {offset: 0, appended: 0, rebuilds: 0, checkpoint_saves: 0, checkpoint_errors: 0, up: 1}
        end
        set rpm_lines to []
        set rpm_lines to push(rpm_lines, "# HELP goaccess_info Build and version information.")
        set rpm_lines to push(rpm_lines, "# TYPE goaccess_info gauge")
        set rpm_lines to push(rpm_lines, prom_sample("goaccess_info", [["name", APP_NAME], ["version", APP_VERSION]], 1))
        set rpm_lines to push(rpm_lines, "# HELP goaccess_requests_total Access-log lines processed (monotonic lifetime).")
        set rpm_lines to push(rpm_lines, "# TYPE goaccess_requests_total counter")
        set rpm_lines to push(rpm_lines, prom_sample("goaccess_requests_total", [["result", "valid"]], field_or(rpm_meta, "valid_total", rpm_stats.valid)))
        set rpm_lines to push(rpm_lines, prom_sample("goaccess_requests_total", [["result", "invalid"]], field_or(rpm_meta, "invalid_total", rpm_stats.invalid)))
        set rpm_lines to push(rpm_lines, "# HELP goaccess_bandwidth_bytes_total Response bytes served (monotonic lifetime).")
        set rpm_lines to push(rpm_lines, "# TYPE goaccess_bandwidth_bytes_total counter")
        set rpm_lines to push(rpm_lines, prom_sample("goaccess_bandwidth_bytes_total", [], field_or(rpm_meta, "bandwidth_total", rpm_stats.bandwidth)))
        set rpm_lines to push(rpm_lines, "# HELP goaccess_unique_visitors Unique client hosts seen.")
        set rpm_lines to push(rpm_lines, "# TYPE goaccess_unique_visitors gauge")
        set rpm_lines to push(rpm_lines, prom_sample("goaccess_unique_visitors", [], rpm_stats.unique_visitors))
        set rpm_lines to push(rpm_lines, "# HELP goaccess_unique_files Unique requested files.")
        set rpm_lines to push(rpm_lines, "# TYPE goaccess_unique_files gauge")
        set rpm_lines to push(rpm_lines, prom_sample("goaccess_unique_files", [], rpm_stats.unique_files))
        set rpm_lines to push(rpm_lines, prom_sample("goaccess_unique_static_files", [], rpm_stats.unique_static_files))
        set rpm_lines to push(rpm_lines, prom_sample("goaccess_unique_404", [], rpm_stats.unique_404))
        set rpm_lines to push(rpm_lines, prom_sample("goaccess_unique_referrers", [], rpm_stats.unique_referrers))
        set rpm_lines to push(rpm_lines, prom_sample("goaccess_unique_user_agents", [], rpm_stats.unique_user_agents))
        set rpm_lines to push(rpm_lines, prom_sample("goaccess_unique_hosts", [], rpm_stats.unique_hosts))
        set rpm_lines to push(rpm_lines, "# HELP goaccess_panel_hits Hits per dashboard panel row.")
        set rpm_lines to push(rpm_lines, "# TYPE goaccess_panel_hits gauge")
        set rpm_lines to push(rpm_lines, "# HELP goaccess_panel_visitors Visitors per dashboard panel row.")
        set rpm_lines to push(rpm_lines, "# TYPE goaccess_panel_visitors gauge")
        set rpm_lines to push(rpm_lines, "# HELP goaccess_panel_bandwidth_bytes Bandwidth per dashboard panel row.")
        set rpm_lines to push(rpm_lines, "# TYPE goaccess_panel_bandwidth_bytes gauge")
        for each rpm_panel_line in prom_panel_lines(rpm_stats)
            set rpm_lines to push(rpm_lines, rpm_panel_line)
        end
        set rpm_lines to push(rpm_lines, "# HELP goaccess_tail_offset_lines Complete log lines consumed by the tailer.")
        set rpm_lines to push(rpm_lines, "# TYPE goaccess_tail_offset_lines gauge")
        set rpm_lines to push(rpm_lines, prom_sample("goaccess_tail_offset_lines", [], field_or(rpm_meta, "offset", 0)))
        set rpm_lines to push(rpm_lines, "# HELP goaccess_tail_lines_appended_total Lines appended to the incremental accumulator.")
        set rpm_lines to push(rpm_lines, "# TYPE goaccess_tail_lines_appended_total counter")
        set rpm_lines to push(rpm_lines, prom_sample("goaccess_tail_lines_appended_total", [], field_or(rpm_meta, "appended", 0)))
        set rpm_lines to push(rpm_lines, "# HELP goaccess_tail_rebuilds_total Times the tailer rebuilt after rotation or truncation.")
        set rpm_lines to push(rpm_lines, "# TYPE goaccess_tail_rebuilds_total counter")
        set rpm_lines to push(rpm_lines, prom_sample("goaccess_tail_rebuilds_total", [], field_or(rpm_meta, "rebuilds", 0)))
        set rpm_lines to push(rpm_lines, "# HELP goaccess_checkpoint_saves_total Successful checkpoint writes.")
        set rpm_lines to push(rpm_lines, "# TYPE goaccess_checkpoint_saves_total counter")
        set rpm_lines to push(rpm_lines, prom_sample("goaccess_checkpoint_saves_total", [], field_or(rpm_meta, "checkpoint_saves", 0)))
        set rpm_lines to push(rpm_lines, "# HELP goaccess_checkpoint_errors_total Failed checkpoint writes.")
        set rpm_lines to push(rpm_lines, "# TYPE goaccess_checkpoint_errors_total counter")
        set rpm_lines to push(rpm_lines, prom_sample("goaccess_checkpoint_errors_total", [], field_or(rpm_meta, "checkpoint_errors", 0)))
        set rpm_lines to push(rpm_lines, "# HELP goaccess_tailer_up Whether the tailer has loaded the log.")
        set rpm_lines to push(rpm_lines, "# TYPE goaccess_tailer_up gauge")
        set rpm_lines to push(rpm_lines, prom_sample("goaccess_tailer_up", [], field_or(rpm_meta, "up", 1)))
        give back text.join(rpm_lines, "\n") + "\n"
    end
    to write_metrics(wmt_path, wmt_stats, wmt_extra)
        set wmt_text to render_prometheus(wmt_stats, wmt_extra)
        try
            files.write(wmt_path, wmt_text)
        catch error of Error wmt_problem
            give back {ok: no, message: "cannot write metrics " + wmt_path + ": " + wmt_problem.message}
        end
        give back {ok: yes, message: ""}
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
        if length(rrp_stats.errors) > 0 then
            set rrp_lines to push(rrp_lines, "")
            set rrp_lines to push(rrp_lines, "Parse warnings:")
            set rrp_error_limit to smaller(9, length(rrp_stats.errors) - 1)
            for each rrp_error_index from 0 to rrp_error_limit
                set rrp_lines to push(rrp_lines, "  - " + rrp_stats.errors[rrp_error_index])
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
        set par_options to {log: nothing, html: nothing, out: nothing, checkpoint: nothing, metrics: nothing, json: no, report: no, tui: no, serve: no, follow: no, help: no, format: "combined", interval: 1, page_size: DEFAULT_PAGE_SIZE, limit: DEFAULT_LIMIT, max_refreshes: 0, errors: []}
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
            else if par_argument is "--follow" or par_argument is "--tail" then
                set par_options.follow to yes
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
            else if par_argument is "--checkpoint" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options.checkpoint to par_arguments[par_index]
                end
            else if text.starts_with(par_argument, "--checkpoint=") then
                set par_options.checkpoint to slice_safe(par_argument, 13, length(par_argument) - 13)
            else if par_argument is "--metrics" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options.metrics to par_arguments[par_index]
                end
            else if text.starts_with(par_argument, "--metrics=") then
                set par_options.metrics to slice_safe(par_argument, 10, length(par_argument) - 10)
            else if par_argument is "--max-refreshes" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options.max_refreshes to larger(0, math.floor(number_or(par_arguments[par_index], 0)))
                end
            else if text.starts_with(par_argument, "--max-refreshes=") then
                set par_options.max_refreshes to larger(0, math.floor(number_or(slice_safe(par_argument, 16, length(par_argument) - 16), 0)))
            else
                set par_options.errors to push(par_options.errors, "unknown option: " + par_argument)
            end
            set par_index to par_index + 1
        end
        if par_options.format is not "combined" and par_options.format is not "common" and par_options.format is not "vhost" then
            set par_options.errors to push(par_options.errors, "invalid --format: " + par_options.format + " (expected combined, common, or vhost)")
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
    // ---- crash-safe checkpointing -----------------------------------------
    to checkpoint_payload(cpl_tailer)
        give back {version: CHECKPOINT_VERSION, format: cpl_tailer.format, offset: cpl_tailer.offset, prefix_hash: cpl_tailer.prefix_hash, valid_total: cpl_tailer.valid_total, invalid_total: cpl_tailer.invalid_total, bandwidth_total: cpl_tailer.bandwidth_total, acc: cpl_tailer.acc, saved_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S")}
    end
    to format_checkpoint(fcp_payload)
        set fcp_body to json.stringify(fcp_payload)
        give back hash_sha256(fcp_body) + " " + fcp_body + "\n"
    end
    to save_checkpoint(scp_path, scp_tailer)
        if not is_text(scp_path) or scp_path is "" then
            give back {ok: no, message: "no checkpoint path given"}
        end
        set scp_content to format_checkpoint(checkpoint_payload(scp_tailer))
        set scp_temporary to scp_path + ".tmp"
        try
            files.write(scp_temporary, scp_content)
            files.rename(scp_temporary, scp_path)
        catch error of Error scp_problem
            give back {ok: no, message: "cannot write checkpoint " + scp_path + ": " + scp_problem.message}
        end
        give back {ok: yes, message: ""}
    end
    to load_payload(lpl_line)
        if not is_text(lpl_line) or text.trim(lpl_line) is "" then
            give back {ok: no, payload: nothing, message: "checkpoint is empty"}
        end
        set lpl_separator to text.index_of(lpl_line, " ")
        if lpl_separator is nothing or lpl_separator is 0 then
            give back {ok: no, payload: nothing, message: "checkpoint has no checksum"}
        end
        set lpl_checksum to text.slice(lpl_line, 0, lpl_separator)
        set lpl_body to text.slice(lpl_line, lpl_separator + 1, length(lpl_line) - lpl_separator - 1)
        if hash_sha256(lpl_body) is not lpl_checksum then
            give back {ok: no, payload: nothing, message: "checkpoint checksum mismatch"}
        end
        set lpl_payload to nothing
        try
            set lpl_payload to json.parse(lpl_body)
        catch error
            give back {ok: no, payload: nothing, message: "checkpoint is not valid JSON"}
        end
        if not is_record(lpl_payload) then
            give back {ok: no, payload: nothing, message: "checkpoint payload is not an object"}
        end
        give back {ok: yes, payload: lpl_payload, message: ""}
    end
    to accumulator_valid(acv_acc)
        if not is_record(acv_acc) then
            give back no
        end
        if not is_number(acv_acc.total) or not is_number(acv_acc.valid) or not is_number(acv_acc.invalid) or not is_number(acv_acc.bandwidth) then
            give back no
        end
        if not is_text(acv_acc.first_date) or not is_text(acv_acc.last_date) then
            give back no
        end
        if not is_list(acv_acc.errors) or not is_list(acv_acc.visitors_list) or not is_list(acv_acc.files_list) or not is_list(acv_acc.static_list) or not is_list(acv_acc.missing_list) or not is_list(acv_acc.referrers_list) or not is_list(acv_acc.agents_list) or not is_list(acv_acc.hosts_list) then
            give back no
        end
        if not is_record(acv_acc.date_groups) or not is_record(acv_acc.host_groups) or not is_record(acv_acc.file_groups) or not is_record(acv_acc.static_groups) or not is_record(acv_acc.missing_groups) or not is_record(acv_acc.referrer_groups) or not is_record(acv_acc.site_groups) or not is_record(acv_acc.agent_groups) or not is_record(acv_acc.browser_groups) or not is_record(acv_acc.os_groups) or not is_record(acv_acc.status_groups) or not is_record(acv_acc.method_groups) or not is_record(acv_acc.mime_groups) or not is_record(acv_acc.hour_groups) then
            give back no
        end
        give back yes
    end
    to load_checkpoint(lcp_path)
        if not is_text(lcp_path) or lcp_path is "" then
            give back {ok: no, state: nothing, message: "no checkpoint path given"}
        end
        if files.exists(lcp_path) is no then
            give back {ok: no, state: nothing, message: "checkpoint not found: " + lcp_path}
        end
        set lcp_lines to []
        try
            set lcp_lines to files.lines(lcp_path)
        catch error of Error lcp_problem
            give back {ok: no, state: nothing, message: "cannot read checkpoint: " + lcp_problem.message}
        end
        if length(lcp_lines) is 0 then
            give back {ok: no, state: nothing, message: "checkpoint is empty"}
        end
        set lcp_loaded to load_payload(lcp_lines[0])
        if lcp_loaded.ok is no then
            give back {ok: no, state: nothing, message: lcp_loaded.message}
        end
        set lcp_state to lcp_loaded.payload
        if not is_number(lcp_state.version) or lcp_state.version is not CHECKPOINT_VERSION then
            give back {ok: no, state: nothing, message: "unsupported checkpoint version"}
        end
        if not is_text(lcp_state.format) or not is_text(lcp_state.prefix_hash) then
            give back {ok: no, state: nothing, message: "checkpoint metadata is invalid"}
        end
        if not is_number(lcp_state.offset) or lcp_state.offset < 0 then
            give back {ok: no, state: nothing, message: "checkpoint offset is invalid"}
        end
        if accumulator_valid(lcp_state.acc) is no then
            give back {ok: no, state: nothing, message: "checkpoint accumulator is invalid"}
        end
        give back {ok: yes, state: lcp_state, message: ""}
    end
    // ---- incremental file tailer ------------------------------------------
    to new_tailer(nwt_format, nwt_log, nwt_checkpoint)
        give back {format: nwt_format, log_path: nwt_log, checkpoint_path: nwt_checkpoint, offset: 0, prefix_hash: hash_sha256(""), acc: empty_accumulator(0), stats: empty_stats(0), ingested: 0, appended: 0, rebuilds: 0, checkpoint_saves: 0, checkpoint_errors: 0, valid_total: 0, invalid_total: 0, bandwidth_total: 0, up: 1, last_error: "", last_refresh: "", started_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S")}
    end
    to open_tailer(opt_log, opt_format, opt_checkpoint)
        set opt_tailer to new_tailer(opt_format, opt_log, opt_checkpoint)
        if not is_text(opt_checkpoint) or opt_checkpoint is "" then
            give back {ok: yes, tailer: opt_tailer, resumed: no, message: ""}
        end
        set opt_loaded to load_checkpoint(opt_checkpoint)
        if opt_loaded.ok is no then
            give back {ok: yes, tailer: opt_tailer, resumed: no, message: opt_loaded.message}
        end
        if opt_loaded.state.format is not opt_format then
            give back {ok: yes, tailer: opt_tailer, resumed: no, message: "checkpoint format does not match " + opt_format}
        end
        set opt_tailer.offset to math.floor(opt_loaded.state.offset)
        set opt_tailer.prefix_hash to opt_loaded.state.prefix_hash
        set opt_tailer.acc to opt_loaded.state.acc
        set opt_tailer.ingested to opt_tailer.offset
        set opt_tailer.stats to finalize_accumulator(opt_tailer.acc)
        if is_number(opt_loaded.state.valid_total) then
            set opt_tailer.valid_total to opt_loaded.state.valid_total
        else
            set opt_tailer.valid_total to opt_tailer.acc.valid
        end
        if is_number(opt_loaded.state.invalid_total) then
            set opt_tailer.invalid_total to opt_loaded.state.invalid_total
        else
            set opt_tailer.invalid_total to opt_tailer.acc.invalid
        end
        if is_number(opt_loaded.state.bandwidth_total) then
            set opt_tailer.bandwidth_total to opt_loaded.state.bandwidth_total
        else
            set opt_tailer.bandwidth_total to opt_tailer.acc.bandwidth
        end
        give back {ok: yes, tailer: opt_tailer, resumed: yes, message: ""}
    end
    to complete_lines(cml_text)
        if not is_text(cml_text) or cml_text is "" then
            give back []
        end
        set cml_lines to text.split(cml_text, "\n")
        if length(cml_lines) > 0 then
            set cml_lines to take(cml_lines, length(cml_lines) - 1)
        end
        give back cml_lines
    end
    to list_prefix(lpf_values, lpf_count)
        set lpf_result to []
        set lpf_index to 0
        set lpf_end to smaller(lpf_count, length(lpf_values))
        while lpf_index < lpf_end
            set lpf_result to push(lpf_result, lpf_values[lpf_index])
            set lpf_index to lpf_index + 1
        end
        give back lpf_result
    end
    to lines_prefix_hash(lph_lines, lph_count)
        if lph_count <= 0 then
            give back hash_sha256("")
        end
        give back hash_sha256(text.join(list_prefix(lph_lines, lph_count), "\n"))
    end
    to tailer_refresh(trf_tailer, trf_text)
        set trf_lines to complete_lines(trf_text)
        set trf_total to length(trf_lines)
        set trf_rebuilt to no
        set trf_processed to 0
        if trf_total < trf_tailer.offset then
            set trf_tailer.acc to empty_accumulator(0)
            set trf_tailer.offset to 0
            set trf_tailer.prefix_hash to hash_sha256("")
            set trf_tailer.rebuilds to trf_tailer.rebuilds + 1
            set trf_rebuilt to yes
        else if trf_tailer.offset > 0 then
            if lines_prefix_hash(trf_lines, trf_tailer.offset) is not trf_tailer.prefix_hash then
                set trf_tailer.acc to empty_accumulator(0)
                set trf_tailer.offset to 0
                set trf_tailer.prefix_hash to hash_sha256("")
                set trf_tailer.rebuilds to trf_tailer.rebuilds + 1
                set trf_rebuilt to yes
            end
        end
        set trf_before_valid to trf_tailer.acc.valid
        set trf_before_invalid to trf_tailer.acc.invalid
        set trf_before_bandwidth to trf_tailer.acc.bandwidth
        set trf_index to trf_tailer.offset
        while trf_index < trf_total
            set trf_tailer.acc to accumulate_line(trf_tailer.acc, trf_lines[trf_index], trf_tailer.format)
            set trf_tailer.ingested to trf_tailer.ingested + 1
            set trf_processed to trf_processed + 1
            set trf_index to trf_index + 1
        end
        set trf_tailer.offset to trf_total
        set trf_tailer.prefix_hash to lines_prefix_hash(trf_lines, trf_total)
        set trf_tailer.appended to trf_tailer.appended + trf_processed
        set trf_tailer.valid_total to trf_tailer.valid_total + (trf_tailer.acc.valid - trf_before_valid)
        set trf_tailer.invalid_total to trf_tailer.invalid_total + (trf_tailer.acc.invalid - trf_before_invalid)
        set trf_tailer.bandwidth_total to trf_tailer.bandwidth_total + (trf_tailer.acc.bandwidth - trf_before_bandwidth)
        set trf_tailer.stats to finalize_accumulator(trf_tailer.acc)
        set trf_tailer.last_refresh to time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S")
        give back {tailer: trf_tailer, appended: trf_processed, rebuilt: trf_rebuilt}
    end
    to tailer_text(txt_tailer)
        if not is_text(txt_tailer.log_path) or txt_tailer.log_path is "" then
            give back {ok: no, text: "", message: "no log file given"}
        end
        if files.exists(txt_tailer.log_path) is no then
            give back {ok: no, text: "", message: "log file not found: " + txt_tailer.log_path}
        end
        set txt_text to ""
        try
            set txt_text to files.read(txt_tailer.log_path)
        catch error of Error txt_problem
            give back {ok: no, text: "", message: "cannot read " + txt_tailer.log_path + ": " + txt_problem.message}
        end
        give back {ok: yes, text: txt_text, message: ""}
    end
    to tailer_read(tlr_tailer)
        set tlr_read to tailer_text(tlr_tailer)
        if tlr_read.ok is no then
            if tlr_tailer.offset > 0 or tlr_tailer.ingested > 0 then
                set tlr_tailer.up to 0
                set tlr_tailer.last_error to tlr_read.message
                give back {ok: yes, tailer: tlr_tailer, appended: 0, rebuilt: no, transient: yes, message: tlr_read.message}
            end
            give back {ok: no, tailer: tlr_tailer, appended: 0, rebuilt: no, transient: no, message: tlr_read.message}
        end
        set tlr_result to tailer_refresh(tlr_tailer, tlr_read.text)
        set tlr_tailer to tlr_result.tailer
        set tlr_tailer.up to 1
        set tlr_tailer.last_error to ""
        give back {ok: yes, tailer: tlr_tailer, appended: tlr_result.appended, rebuilt: tlr_result.rebuilt, transient: no, message: ""}
    end
    to tailer_checkpoint(tcp_tailer)
        if not is_text(tcp_tailer.checkpoint_path) or tcp_tailer.checkpoint_path is "" then
            give back {ok: no, tailer: tcp_tailer, message: "no checkpoint path"}
        end
        set tcp_saved to save_checkpoint(tcp_tailer.checkpoint_path, tcp_tailer)
        if tcp_saved.ok is yes then
            set tcp_tailer.checkpoint_saves to tcp_tailer.checkpoint_saves + 1
        else
            set tcp_tailer.checkpoint_errors to tcp_tailer.checkpoint_errors + 1
            set tcp_tailer.last_error to tcp_saved.message
        end
        give back {ok: tcp_saved.ok, tailer: tcp_tailer, message: tcp_saved.message}
    end
    to default_checkpoint_path(dcp_log)
        if not is_text(dcp_log) or dcp_log is "" then
            give back ""
        end
        give back dcp_log + DEFAULT_CHECKPOINT_SUFFIX
    end
    to run_once(ron_options)
        set ron_result to read_and_aggregate(ron_options)
        if ron_result.ok is no then
            console.error("Error: " + ron_result.message)
            give back {ok: no, message: ron_result.message}
        end
        set ron_ok to yes
        set ron_message to ""
        if ron_options.metrics is not nothing then
            set ron_metrics to write_metrics(ron_options.metrics, ron_result.stats, {offset: 0, appended: 0, rebuilds: 0, checkpoint_saves: 0, checkpoint_errors: 0, up: 0})
            if ron_metrics.ok is no then
                console.error("Error: " + ron_metrics.message)
                set ron_ok to no
                set ron_message to ron_metrics.message
            end
        end
        if ron_options.json is yes then
            say json.stringify(ron_result.stats)
            give back {ok: ron_ok, message: ron_message}
        end
        if ron_options.report is yes then
            say render_report(ron_result.stats, ron_options)
            give back {ok: ron_ok, message: ron_message}
        end
        if ron_options.html is not nothing then
            set ron_write to write_html(ron_options.html, ron_result.stats, ron_options)
            if ron_write.ok is no then
                console.error("Error: " + ron_write.message)
                set ron_ok to no
                set ron_message to ron_write.message
            else
                say "Wrote HTML dashboard to " + ron_options.html
            end
        end
        give back {ok: ron_ok, message: ron_message}
    end
    to run_tui(rtu_options)
        if rtu_options.log is nothing then
            console.error("Error: --log FILE is required for the TUI.")
            give back {ok: no, message: "--log FILE is required for the TUI."}
        end
        set rtu_open to open_tailer(rtu_options.log, rtu_options.format, rtu_options.checkpoint)
        set rtu_tailer to rtu_open.tailer
        set rtu_stats to rtu_tailer.stats
        set rtu_state to initial_state(rtu_options.page_size)
        set rtu_warned to no
        while rtu_state.running is yes
            set rtu_result to tailer_read(rtu_tailer)
            if rtu_result.ok is no then
                console.error("Error: " + rtu_result.message)
                give back {ok: no, message: rtu_result.message}
            end
            set rtu_tailer to rtu_result.tailer
            if rtu_result.transient is yes then
                if rtu_warned is no then
                    console.error("Warning: " + rtu_result.message + " (waiting for the log to return)")
                    set rtu_warned to yes
                end
            else
                set rtu_warned to no
            end
            set rtu_saved to tailer_checkpoint(rtu_tailer)
            set rtu_tailer to rtu_saved.tailer
            if rtu_options.metrics is not nothing then
                set rtu_metrics to write_metrics(rtu_options.metrics, rtu_tailer.stats, rtu_tailer)
                if rtu_metrics.ok is no then
                    console.error("Error: " + rtu_metrics.message)
                end
            end
            set rtu_stats to rtu_tailer.stats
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
        give back {ok: yes, message: ""}
    end
    to run_server(rsv_options)
        set rsv_acc to empty_accumulator(0)
        if rsv_options.log is not nothing then
            set rsv_seed to read_log_lines(rsv_options.log)
            if rsv_seed.ok is no then
                console.error("Error: " + rsv_seed.message)
                give back nothing
            end
            for each rsv_seed_line in rsv_seed.lines
                set rsv_acc to accumulate_line(rsv_acc, rsv_seed_line, rsv_options.format)
            end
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
                set rsv_acc to accumulate_line(rsv_acc, rsv_line, rsv_options.format)
            end
            set rsv_stats to finalize_accumulator(rsv_acc)
            if rsv_options.metrics is not nothing then
                set rsv_metrics to write_metrics(rsv_options.metrics, rsv_stats, {offset: 0, appended: 0, rebuilds: 0, checkpoint_saves: 0, checkpoint_errors: 0, up: 1})
                if rsv_metrics.ok is no then
                    console.error("Error: " + rsv_metrics.message)
                end
            end
            say render_html(rsv_stats, rsv_options)
            give back nothing
        end
        set rsv_stats to finalize_accumulator(rsv_acc)
        set rsv_write to write_html(rsv_options.out, rsv_stats, rsv_options)
        if rsv_write.ok is no then
            console.error("Error: " + rsv_write.message)
            give back nothing
        end
        if rsv_options.metrics is not nothing then
            set rsv_metrics to write_metrics(rsv_options.metrics, rsv_stats, {offset: 0, appended: 0, rebuilds: 0, checkpoint_saves: 0, checkpoint_errors: 0, up: 1})
            if rsv_metrics.ok is no then
                console.error("Error: " + rsv_metrics.message)
            end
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
                set rsv_acc to accumulate_line(rsv_acc, rsv_line, rsv_options.format)
                set rsv_stats to finalize_accumulator(rsv_acc)
                set rsv_write to write_html(rsv_options.out, rsv_stats, rsv_options)
                if rsv_write.ok is no then
                    console.error("Error: " + rsv_write.message)
                end
                if rsv_options.metrics is not nothing then
                    set rsv_metrics to write_metrics(rsv_options.metrics, rsv_stats, {offset: 0, appended: 0, rebuilds: 0, checkpoint_saves: 0, checkpoint_errors: 0, up: 1})
                    if rsv_metrics.ok is no then
                        console.error("Error: " + rsv_metrics.message)
                    end
                end
            end
        end
        give back nothing
    end
    to follow_interval(fiv_options)
        set fiv_interval to fiv_options.interval
        if not is_number(fiv_interval) then
            set fiv_interval to 1
        end
        if fiv_interval < 0 then
            set fiv_interval to 0
        end
        if fiv_interval < 1 and fiv_options.max_refreshes is 0 then
            set fiv_interval to 1
        end
        give back fiv_interval
    end
    to run_follow(rfl_options)
        if not is_text(rfl_options.log) or rfl_options.log is "" then
            console.error("Error: --log FILE is required for --follow.")
            give back {ok: no, message: "--log FILE is required for --follow."}
        end
        set rfl_checkpoint to rfl_options.checkpoint
        if rfl_checkpoint is nothing then
            set rfl_checkpoint to default_checkpoint_path(rfl_options.log)
        end
        set rfl_open to open_tailer(rfl_options.log, rfl_options.format, rfl_checkpoint)
        set rfl_tailer to rfl_open.tailer
        if rfl_open.resumed is yes then
            say "Resumed from checkpoint at line " + to_text(rfl_tailer.offset) + "."
        else if rfl_open.message is not "" then
            say "Starting fresh (" + rfl_open.message + ")."
        end
        if rfl_options.html is nothing and rfl_options.out is not nothing then
            set rfl_options.html to rfl_options.out
        end
        set rfl_interval to follow_interval(rfl_options)
        set rfl_rounds to 0
        set rfl_warned to no
        while yes
            set rfl_read to tailer_read(rfl_tailer)
            if rfl_read.ok is no then
                console.error("Error: " + rfl_read.message)
                give back {ok: no, message: rfl_read.message}
            end
            set rfl_tailer to rfl_read.tailer
            if rfl_read.transient is yes then
                if rfl_warned is no then
                    console.error("Warning: " + rfl_read.message + " (waiting for the log to return)")
                    set rfl_warned to yes
                end
            else
                set rfl_warned to no
            end
            set rfl_saved to tailer_checkpoint(rfl_tailer)
            set rfl_tailer to rfl_saved.tailer
            if rfl_saved.ok is no and rfl_saved.message is not "no checkpoint path" then
                console.error("Warning: " + rfl_saved.message)
            end
            if rfl_options.html is not nothing then
                set rfl_write to write_html(rfl_options.html, rfl_tailer.stats, rfl_options)
                if rfl_write.ok is no then
                    console.error("Error: " + rfl_write.message)
                end
            end
            if rfl_options.metrics is not nothing then
                set rfl_metrics to write_metrics(rfl_options.metrics, rfl_tailer.stats, rfl_tailer)
                if rfl_metrics.ok is no then
                    console.error("Error: " + rfl_metrics.message)
                end
            end
            set rfl_rounds to rfl_rounds + 1
            if rfl_options.max_refreshes > 0 and rfl_rounds >= rfl_options.max_refreshes then
                break
            end
            if rfl_interval > 0 then
                time.sleep(rfl_interval)
            end
        end
        give back {ok: yes, message: ""}
    end
    to main(mna_arguments)
        set mna_options to parse_args(mna_arguments)
        if mna_options.help is yes then
            say help_text(0)
            give back {ok: yes, message: ""}
        end
        if length(mna_options.errors) > 0 then
            for each mna_error in mna_options.errors
                console.error("Error: " + mna_error)
            end
            give back {ok: no, message: text.join(mna_options.errors, "; ")}
        end
        if mna_options.serve is yes then
            run_server(mna_options)
            give back {ok: yes, message: ""}
        end
        if mna_options.follow is yes then
            give back run_follow(mna_options)
        end
        if mna_options.json is yes or mna_options.report is yes or mna_options.html is not nothing or mna_options.metrics is not nothing then
            give back run_once(mna_options)
        end
        give back run_tui(mna_options)
    end
    export all
end
