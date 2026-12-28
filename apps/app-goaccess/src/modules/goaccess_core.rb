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
    constant MAX_SAFE_INTEGER to 9007199254740991
    constant MAX_PROM_PANEL_ROWS to 50
    constant MAX_PROM_LABEL_LENGTH to 160
    constant MAX_CHECKPOINT_BYTES to 5000000
    constant MAX_CHECKPOINT_ITEMS to 100000
    constant MAX_LOG_LINE_BYTES to 65536
    constant MAX_LOG_BYTES to 50000000
    constant MAX_LOG_LINES to 100000
    constant MAX_LOG_TOKENS to 64
    constant MAX_GROUP_KEYS to 100000
    constant MAX_JSON_DEPTH to 32
    constant MAX_JSON_NODES to 200000
    constant MAX_DISPLAY_SANITIZE_CHARS to 4096
    constant MAX_FORMAT_PLACES to 12
    constant MAX_HTML_BYTES to 8000000
    constant MAX_REPORT_BYTES to 8000000
    constant MAX_PANEL_HTML_BYTES to 4000000
    constant MAX_UNIQUE_ITEMS to 100000
    constant SERVE_FLUSH_SECONDS to 1
    constant PREFIX_MOD to 1000000007
    constant PREFIX_BASES to [257, 263, 269, 271, 277, 281, 283, 293]
    constant PREFIX_SEEDS to [911382323, 972663749, 100000003, 100000019, 100000043, 100000057, 100000069, 100000079]
    constant MAX_PREFIX_SAMPLES to 64
    constant NUL_BYTE to bytes.text([0])
    constant PANEL_ORDER to ["visitors", "requests", "hosts", "files", "static", "not_found", "referrers", "referrer_sites", "user_agents", "browsers", "operating_systems", "status_codes", "methods", "mime_types", "hours"]
    to checkpoint_lstat(cls_path)
        try
            set cls_stat to path.lstat(cls_path)
            if is_record(cls_stat) then
                give back cls_stat
            end
        catch error
            give back nothing
        end
        give back nothing
    end
    // ---- small text and number helpers --------------------------------------
    to is_finite_number(ifn_value)
        if not is_number(ifn_value) then
            give back no
        end
        if ifn_value is not ifn_value then
            give back no
        end
        if ifn_value > 1e308 or ifn_value < -1e308 then
            give back no
        end
        give back yes
    end
    to slice_safe(ssv_value, ssv_start, ssv_count)
        if not is_text(ssv_value) then
            give back ""
        end
        set ssv_from to 0
        if is_finite_number(ssv_start) then
            set ssv_from to math.floor(ssv_start)
        end
        if ssv_from < 0 then
            set ssv_from to 0
        end
        if ssv_from > length(ssv_value) then
            set ssv_from to length(ssv_value)
        end
        set ssv_size to 0
        if is_finite_number(ssv_count) then
            set ssv_size to math.floor(ssv_count)
        end
        if ssv_size < 0 then
            set ssv_size to 0
        end
        if ssv_size > MAX_LOG_LINE_BYTES then
            set ssv_size to MAX_LOG_LINE_BYTES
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
    to list_set(lts_values, lts_index, lts_value)
        if not is_list(lts_values) then
            give back []
        end
        set lts_out to []
        set lts_i to 0
        while lts_i < length(lts_values)
            if lts_i is lts_index then
                set lts_out to push(lts_out, lts_value)
            else
                set lts_out to push(lts_out, lts_values[lts_i])
            end
            set lts_i to lts_i + 1
        end
        give back lts_out
    end
    to char_at(cav_value, cav_index)
        if not is_text(cav_value) or not is_finite_number(cav_index) then
            give back ""
        end
        set cav_position to math.floor(cav_index)
        if cav_position < 0 or cav_position >= length(cav_value) then
            give back ""
        end
        give back text.slice(cav_value, cav_position, 1)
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
        if is_number(nor_value) then
            if is_finite_number(nor_value) then
                give back nor_value
            end
            give back nor_fallback
        end
        set nor_number to nothing
        try
            set nor_number to to_number(nor_value)
        catch error
            set nor_number to nothing
        end
        if nor_number is nothing then
            give back nor_fallback
        end
        if is_finite_number(nor_number) is no then
            give back nor_fallback
        end
        give back nor_number
    end
    to is_safe_int(isn_value)
        if is_finite_number(isn_value) is no then
            give back no
        end
        if math.floor(isn_value) is not isn_value then
            give back no
        end
        if isn_value < 0 or isn_value > MAX_SAFE_INTEGER then
            give back no
        end
        give back yes
    end
    to char_codepoint(chr_value)
        if not is_text(chr_value) then
            give back 65533
        end
        set chr_bytes to bytes.from_text(chr_value)
        set chr_len to length(chr_bytes)
        if chr_len is 0 then
            give back 0
        end
        if chr_len is 1 then
            if chr_bytes[0] > 127 then
                give back 65533
            end
            give back chr_bytes[0]
        end
        if chr_len is 2 then
            if chr_bytes[0] < 194 or chr_bytes[0] > 223 or chr_bytes[1] < 128 or chr_bytes[1] > 191 then
                give back 65533
            end
            give back (chr_bytes[0] - 192) * 64 + (chr_bytes[1] - 128)
        end
        if chr_len is 3 then
            set chr_b1 to chr_bytes[1]
            set chr_b2 to chr_bytes[2]
            if chr_b1 < 128 or chr_b1 > 191 or chr_b2 < 128 or chr_b2 > 191 then
                give back 65533
            end
            set chr_b0 to chr_bytes[0]
            if chr_b0 is 224 then
                if chr_b1 < 160 then
                    give back 65533
                end
            else if chr_b0 is 237 then
                if chr_b1 > 159 then
                    give back 65533
                end
            else if chr_b0 < 225 or chr_b0 > 239 then
                give back 65533
            end
            give back (chr_b0 - 224) * 4096 + (chr_b1 - 128) * 64 + (chr_b2 - 128)
        end
        if chr_len is 4 then
            set chr_b1 to chr_bytes[1]
            set chr_b2 to chr_bytes[2]
            set chr_b3 to chr_bytes[3]
            if chr_b1 < 128 or chr_b1 > 191 or chr_b2 < 128 or chr_b2 > 191 or chr_b3 < 128 or chr_b3 > 191 then
                give back 65533
            end
            set chr_b0 to chr_bytes[0]
            if chr_b0 is 240 then
                if chr_b1 < 144 then
                    give back 65533
                end
            else if chr_b0 is 244 then
                if chr_b1 > 143 then
                    give back 65533
                end
            else if chr_b0 < 241 or chr_b0 > 243 then
                give back 65533
            end
            give back (chr_b0 - 240) * 262144 + (chr_b1 - 128) * 4096 + (chr_b2 - 128) * 64 + (chr_b3 - 128)
        end
        give back 65533
    end
    to is_unsafe_codepoint(iuc_cp)
        if is_finite_number(iuc_cp) is no then
            give back yes
        end
        set iuc_cp to math.floor(iuc_cp)
        if iuc_cp < 32 or iuc_cp is 127 then
            give back yes
        end
        if iuc_cp >= 128 and iuc_cp <= 159 then
            give back yes
        end
        if iuc_cp >= 55296 and iuc_cp <= 57343 then
            give back yes
        end
        if iuc_cp % 65536 is 65534 or iuc_cp % 65536 is 65535 then
            give back yes
        end
        if iuc_cp >= 64976 and iuc_cp <= 65007 then
            give back yes
        end
        if iuc_cp >= 65024 and iuc_cp <= 65039 then
            give back yes
        end
        if iuc_cp is 1564 or iuc_cp is 6158 then
            give back yes
        end
        if iuc_cp >= 8203 and iuc_cp <= 8207 then
            give back yes
        end
        if iuc_cp >= 8234 and iuc_cp <= 8238 then
            give back yes
        end
        if iuc_cp >= 8294 and iuc_cp <= 8297 then
            give back yes
        end
        if iuc_cp >= 8288 and iuc_cp <= 8303 then
            give back yes
        end
        if iuc_cp is 8232 or iuc_cp is 8233 then
            give back yes
        end
        if iuc_cp is 65279 then
            give back yes
        end
        if iuc_cp >= 65529 and iuc_cp <= 65531 then
            give back yes
        end
        if iuc_cp >= 917504 and iuc_cp <= 917631 then
            give back yes
        end
        give back no
    end
    to text_or_empty(teo_value)
        if is_text(teo_value) then
            give back teo_value
        end
        try
            give back to_text(teo_value)
        catch error
            give back ""
        end
    end
    to sanitize_display(sds_value, sds_max)
        set sds_text to text_or_empty(sds_value)
        set sds_limit to MAX_DISPLAY_SANITIZE_CHARS
        if is_number(sds_max) and sds_max is sds_max then
            if sds_max >= 1 then
                set sds_limit to math.floor(sds_max)
            end
        end
        if sds_limit > MAX_DISPLAY_SANITIZE_CHARS then
            set sds_limit to MAX_DISPLAY_SANITIZE_CHARS
        end
        set sds_parts to []
        set sds_index to 0
        set sds_size to length(sds_text)
        while sds_index < sds_size and sds_index < sds_limit
            set sds_char to text.slice(sds_text, sds_index, 1)
            if is_unsafe_codepoint(char_codepoint(sds_char)) is yes then
                set sds_parts to push(sds_parts, "?")
            else
                set sds_parts to push(sds_parts, sds_char)
            end
            set sds_index to sds_index + 1
        end
        give back text.join(sds_parts, "")
    end
    to safe_text(sft_value, sft_max)
        give back sanitize_display(sft_value, sft_max)
    end
    to safe_text_value(stv_value, stv_max)
        set stv_text to ""
        try
            set stv_text to to_text(stv_value)
        catch error
            set stv_text to ""
        end
        give back sanitize_display(stv_text, stv_max)
    end
    to byte_value_safe(bvs_value)
        if is_finite_number(bvs_value) is no then
            give back -1
        end
        if bvs_value < 0 or bvs_value > 255 then
            give back -1
        end
        if math.floor(bvs_value) is not bvs_value then
            give back -1
        end
        give back math.floor(bvs_value)
    end
    to safe_stat_count(ssc_value)
        if is_finite_number(ssc_value) is no then
            give back 0
        end
        if ssc_value <= 0 then
            give back 0
        end
        if ssc_value >= MAX_SAFE_INTEGER then
            give back MAX_SAFE_INTEGER
        end
        give back math.floor(ssc_value)
    end
    to saturated_add(sad_left, sad_right)
        set sad_l to 0
        if is_finite_number(sad_left) then
            if sad_left > 0 then
                set sad_l to math.floor(sad_left)
                if sad_l > MAX_SAFE_INTEGER then
                    set sad_l to MAX_SAFE_INTEGER
                end
            end
        end
        set sad_r to 0
        if is_finite_number(sad_right) then
            if sad_right > 0 then
                set sad_r to math.floor(sad_right)
                if sad_r > MAX_SAFE_INTEGER then
                    set sad_r to MAX_SAFE_INTEGER
                end
            end
        end
        if sad_l >= MAX_SAFE_INTEGER - sad_r then
            give back MAX_SAFE_INTEGER
        end
        give back sad_l + sad_r
    end
    to safe_bytes_value(sbv_value)
        if is_finite_number(sbv_value) is no then
            give back 0
        end
        if sbv_value <= 0 then
            give back 0
        end
        if sbv_value >= MAX_SAFE_INTEGER then
            give back MAX_SAFE_INTEGER
        end
        give back math.floor(sbv_value)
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
        if not is_text(hxv_char) or length(hxv_char) is not 1 then
            give back nothing
        end
        give back text.index_of("0123456789abcdef", text.lowercase(hxv_char))
    end
    to hex_number_exact(hnx_text, hnx_length)
        if not is_text(hnx_text) or not is_finite_number(hnx_length) then
            give back nothing
        end
        set hnx_expect to math.floor(hnx_length)
        if hnx_expect < 1 or length(hnx_text) is not hnx_expect then
            give back nothing
        end
        set hnx_result to 0
        set hnx_index to 0
        while hnx_index < length(hnx_text)
            set hnx_digit to hex_value(char_at(hnx_text, hnx_index))
            if hnx_digit is nothing then
                give back nothing
            end
            set hnx_result to hnx_result * 16 + hnx_digit
            set hnx_index to hnx_index + 1
        end
        give back hnx_result
    end
    to hex_to_number(hxn_text)
        give back hex_number_exact(hxn_text, 2)
    end
    to utf8_sanitize_bytes(usb_bytes)
        if not is_list(usb_bytes) then
            give back ""
        end
        set usb_out to []
        set usb_i to 0
        set usb_size to length(usb_bytes)
        while usb_i < usb_size
            set usb_b0 to byte_value_safe(usb_bytes[usb_i])
            if usb_b0 < 0 then
                set usb_out to push(usb_out, 63)
                set usb_i to usb_i + 1
            else if usb_b0 < 128 then
                set usb_out to push(usb_out, usb_b0)
                set usb_i to usb_i + 1
            else if usb_b0 >= 194 and usb_b0 <= 223 then
                set usb_b1 to -1
                if usb_i + 1 < usb_size then
                    set usb_b1 to byte_value_safe(usb_bytes[usb_i + 1])
                end
                if usb_b1 >= 128 and usb_b1 <= 191 then
                    set usb_out to push(usb_out, usb_b0)
                    set usb_out to push(usb_out, usb_b1)
                    set usb_i to usb_i + 2
                else
                    set usb_out to push(usb_out, 63)
                    set usb_i to usb_i + 1
                end
            else if usb_b0 >= 224 and usb_b0 <= 239 then
                set usb_ok to no
                set usb_b1 to -1
                set usb_b2 to -1
                if usb_i + 2 < usb_size then
                    set usb_b1 to byte_value_safe(usb_bytes[usb_i + 1])
                    set usb_b2 to byte_value_safe(usb_bytes[usb_i + 2])
                    if usb_b1 >= 128 and usb_b1 <= 191 and usb_b2 >= 128 and usb_b2 <= 191 then
                        if usb_b0 is 224 then
                            if usb_b1 >= 160 then
                                set usb_ok to yes
                            end
                        else if usb_b0 is 237 then
                            if usb_b1 <= 159 then
                                set usb_ok to yes
                            end
                        else
                            set usb_ok to yes
                        end
                    end
                end
                if usb_ok is yes then
                    set usb_out to push(usb_out, usb_b0)
                    set usb_out to push(usb_out, usb_b1)
                    set usb_out to push(usb_out, usb_b2)
                    set usb_i to usb_i + 3
                else
                    set usb_out to push(usb_out, 63)
                    set usb_i to usb_i + 1
                end
            else if usb_b0 >= 240 and usb_b0 <= 244 then
                set usb_ok to no
                set usb_b1 to -1
                set usb_b2 to -1
                set usb_b3 to -1
                if usb_i + 3 < usb_size then
                    set usb_b1 to byte_value_safe(usb_bytes[usb_i + 1])
                    set usb_b2 to byte_value_safe(usb_bytes[usb_i + 2])
                    set usb_b3 to byte_value_safe(usb_bytes[usb_i + 3])
                    if usb_b1 >= 128 and usb_b1 <= 191 and usb_b2 >= 128 and usb_b2 <= 191 and usb_b3 >= 128 and usb_b3 <= 191 then
                        if usb_b0 is 240 then
                            if usb_b1 >= 144 then
                                set usb_ok to yes
                            end
                        else if usb_b0 is 244 then
                            if usb_b1 <= 143 then
                                set usb_ok to yes
                            end
                        else
                            set usb_ok to yes
                        end
                    end
                end
                if usb_ok is yes then
                    set usb_out to push(usb_out, usb_b0)
                    set usb_out to push(usb_out, usb_b1)
                    set usb_out to push(usb_out, usb_b2)
                    set usb_out to push(usb_out, usb_b3)
                    set usb_i to usb_i + 4
                else
                    set usb_out to push(usb_out, 63)
                    set usb_i to usb_i + 1
                end
            else
                set usb_out to push(usb_out, 63)
                set usb_i to usb_i + 1
            end
        end
        try
            give back bytes.text(usb_out)
        catch error
            give back ""
        end
    end
    to percent_decode(pdc_text, pdc_plus)
        if not is_text(pdc_text) then
            give back ""
        end
        if length(bytes.from_text(pdc_text)) > MAX_LOG_LINE_BYTES then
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
        give back utf8_sanitize_bytes(pdc_bytes)
    end
    to normalize_path(npp_path)
        set npp_value to npp_path
        if not is_text(npp_value) or npp_value is "" then
            give back "/"
        end
        if length(bytes.from_text(npp_value)) > MAX_LOG_LINE_BYTES then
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
        if not is_text(mon_name) then
            give back 0
        end
        set mon_key to text.lowercase(text.trim(mon_name))
        if mon_key is not "jan" and mon_key is not "january" and mon_key is not "feb" and mon_key is not "february" and mon_key is not "mar" and mon_key is not "march" and mon_key is not "apr" and mon_key is not "april" and mon_key is not "may" and mon_key is not "jun" and mon_key is not "june" and mon_key is not "jul" and mon_key is not "july" and mon_key is not "aug" and mon_key is not "august" and mon_key is not "sep" and mon_key is not "september" and mon_key is not "oct" and mon_key is not "october" and mon_key is not "nov" and mon_key is not "november" and mon_key is not "dec" and mon_key is not "december" then
            give back 0
        end
        if mon_key is "jan" or mon_key is "january" then
            give back 1
        else if mon_key is "feb" or mon_key is "february" then
            give back 2
        else if mon_key is "mar" or mon_key is "march" then
            give back 3
        else if mon_key is "apr" or mon_key is "april" then
            give back 4
        else if mon_key is "may" then
            give back 5
        else if mon_key is "jun" or mon_key is "june" then
            give back 6
        else if mon_key is "jul" or mon_key is "july" then
            give back 7
        else if mon_key is "aug" or mon_key is "august" then
            give back 8
        else if mon_key is "sep" or mon_key is "september" then
            give back 9
        else if mon_key is "oct" or mon_key is "october" then
            give back 10
        else if mon_key is "nov" or mon_key is "november" then
            give back 11
        else if mon_key is "dec" or mon_key is "december" then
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
        if length(pat_parts) is not 4 then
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
            set pat_zone to slice_safe(pat_second_text, pat_space + 1, length(pat_second_text) - pat_space - 1)
            if length(pat_zone) is not 5 or not regex.is_match(pat_zone, "^[+-][0-9][0-9][0-9][0-9]$") then
                give back {ok: no, message: "timestamp has an invalid timezone"}
            end
            set pat_zone_hour to number_or(slice_safe(pat_zone, 1, 2), -1)
            set pat_zone_minute to number_or(slice_safe(pat_zone, 3, 2), -1)
            if pat_zone_hour < 0 or pat_zone_hour > 23 or pat_zone_minute < 0 or pat_zone_minute > 59 then
                give back {ok: no, message: "timestamp has an invalid timezone"}
            end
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
        if length(bytes.from_text(prq_value)) > MAX_LOG_LINE_BYTES then
            give back {method: "-", target: "-", protocol: "-", path: "-", query: ""}
        end
        set prq_words to filter(text.split(prq_value, " "), is_not_blank)
        set prq_method to "-"
        set prq_target to prq_value
        set prq_protocol to "-"
        if length(prq_words) >= 3 then
            set prq_method to text.uppercase(prq_words[0])
            set prq_protocol to prq_words[length(prq_words) - 1]
            set prq_target_parts to []
            set prq_target_index to 1
            while prq_target_index < length(prq_words) - 1
                set prq_target_parts to push(prq_target_parts, prq_words[prq_target_index])
                set prq_target_index to prq_target_index + 1
            end
            set prq_target to text.join(prq_target_parts, " ")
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
        if not is_text(slt_line) then
            give back slt_tokens
        end
        if length(bytes.from_text(slt_line)) > MAX_LOG_LINE_BYTES then
            give back slt_tokens
        end
        set slt_index to 0
        set slt_size to length(slt_line)
        while slt_index < slt_size and length(slt_tokens) < MAX_LOG_TOKENS
            set slt_ch to char_at(slt_line, slt_index)
            if slt_ch is " " or slt_ch is "\t" or slt_ch is "\r" then
                set slt_index to slt_index + 1
            else if slt_ch is "\"" then
                set slt_index to slt_index + 1
                set slt_parts to []
                set slt_seg_start to slt_index
                set slt_closed to no
                while slt_index < slt_size
                    set slt_inner to char_at(slt_line, slt_index)
                    if slt_inner is "\\" and slt_index + 1 < slt_size then
                        set slt_next_ch to char_at(slt_line, slt_index + 1)
                        if slt_next_ch is "\"" or slt_next_ch is "\\" then
                            if slt_index > slt_seg_start then
                                set slt_parts to push(slt_parts, slice_safe(slt_line, slt_seg_start, slt_index - slt_seg_start))
                            end
                            set slt_parts to push(slt_parts, slt_next_ch)
                            set slt_index to slt_index + 2
                            set slt_seg_start to slt_index
                        else
                            // Keep unknown backslash escapes verbatim so raw
                            // backslashes normalize the same as %5c.
                            set slt_index to slt_index + 1
                        end
                    else if slt_inner is "\"" then
                        if slt_index > slt_seg_start then
                            set slt_parts to push(slt_parts, slice_safe(slt_line, slt_seg_start, slt_index - slt_seg_start))
                        end
                        set slt_index to slt_index + 1
                        set slt_closed to yes
                        break
                    else
                        set slt_index to slt_index + 1
                    end
                end
                if slt_closed is no and slt_index > slt_seg_start then
                    set slt_parts to push(slt_parts, slice_safe(slt_line, slt_seg_start, slt_index - slt_seg_start))
                end
                set slt_tokens to push(slt_tokens, text.join(slt_parts, ""))
            else if slt_ch is "[" then
                set slt_index to slt_index + 1
                set slt_start to slt_index
                while slt_index < slt_size
                    set slt_inner to char_at(slt_line, slt_index)
                    if slt_inner is "]" then
                        set slt_tokens to push(slt_tokens, slice_safe(slt_line, slt_start, slt_index - slt_start))
                        set slt_index to slt_index + 1
                        set slt_start to -1
                        break
                    end
                    set slt_index to slt_index + 1
                end
                if slt_start is not -1 then
                    set slt_tokens to push(slt_tokens, slice_safe(slt_line, slt_start, slt_index - slt_start))
                end
            else
                set slt_start to slt_index
                while slt_index < slt_size
                    set slt_inner to char_at(slt_line, slt_index)
                    if slt_inner is " " or slt_inner is "\t" or slt_inner is "\r" then
                        break
                    end
                    set slt_index to slt_index + 1
                end
                set slt_tokens to push(slt_tokens, slice_safe(slt_line, slt_start, slt_index - slt_start))
            end
        end
        give back slt_tokens
    end
    to parse_line(pln_raw, pln_format)
        if pln_format is not "combined" and pln_format is not "common" and pln_format is not "vhost" then
            give back {ok: no, message: "invalid log format", entry: nothing}
        end
        if not is_text(pln_raw) then
            give back {ok: no, message: "line is not text", entry: nothing}
        end
        if length(bytes.from_text(pln_raw)) > MAX_LOG_LINE_BYTES then
            give back {ok: no, message: "line is too long", entry: nothing}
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
        if pln_format is not "common" then
            if pln_count >= 9 then
                set pln_referrer to pln_tokens[pln_offset + 7]
                set pln_agent to pln_tokens[pln_offset + 8]
            else if pln_count is 8 then
                set pln_referrer to pln_tokens[pln_offset + 7]
            end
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
            if length(pln_bytes_text) > 16 then
                give back {ok: no, message: "line has an invalid byte count", entry: nothing}
            end
            set pln_bytes to number_or(pln_bytes_text, -1)
            if pln_bytes < 0 or pln_bytes > MAX_SAFE_INTEGER then
                give back {ok: no, message: "line has an invalid byte count", entry: nothing}
            end
        end
        set pln_time to parse_time(pln_time_text)
        if pln_time.ok is no then
            give back {ok: no, message: pln_time.message, entry: nothing}
        end
        set pln_request to parse_request(pln_request_text)
        set pln_entry to {host: sanitize_display(pln_host, 512), ident: sanitize_display(pln_ident, 512), user: sanitize_display(pln_user, 512), vhost: sanitize_display(pln_vhost, 512), date: pln_time.date, hour: pln_time.hour, minute: pln_time.minute, second: pln_time.second, method: sanitize_display(pln_request.method, 64), target: sanitize_display(pln_request.target, 2048), protocol: sanitize_display(pln_request.protocol, 64), path: sanitize_display(pln_request.path, 2048), query: sanitize_display(pln_request.query, 2048), status: math.floor(pln_status), bytes: math.floor(pln_bytes), referrer: sanitize_display(pln_referrer, 2048), user_agent: sanitize_display(pln_agent, 2048)}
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
    to unwrap_collection_value(ucv_value)
        if is_record(ucv_value) then
            for each ucv_name in keys(ucv_value)
                if ucv_name is "value" then
                    give back collections.field(ucv_value, "value")
                end
            end
        end
        give back ucv_value
    end
    to map_has_key(mhk_map, mhk_key)
        if not is_record(mhk_map) then
            give back no
        end
        try
            set mhk_entry to unwrap_collection_value(collections.get(mhk_map, mhk_key))
            if mhk_entry is not nothing then
                give back yes
            end
        catch error
            give back no
        end
        give back no
    end
    to map_get(mge_map, mge_key)
        if not is_record(mge_map) then
            give back nothing
        end
        try
            give back unwrap_collection_value(collections.get(mge_map, mge_key))
        catch error
            give back nothing
        end
        give back nothing
    end
    to map_put(mpt_map, mpt_key, mpt_value)
        give back collections.put(mpt_map, mpt_key, mpt_value)
    end
    to record_field_value(rfv_record, rfv_key, rfv_fallback)
        if not is_record(rfv_record) then
            give back rfv_fallback
        end
        for each rfv_name in keys(rfv_record)
            if rfv_name is rfv_key then
                give back collections.field(rfv_record, rfv_key)
            end
        end
        give back rfv_fallback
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
    to index_key(ikd_domain, ikd_key, ikd_sub)
        give back to_text(length(ikd_domain)) + ":" + ikd_domain + to_text(length(ikd_key)) + ":" + ikd_key + to_text(length(ikd_sub)) + ":" + ikd_sub
    end
    to indexed_list_add(ila_values, ila_indexes, ila_domain, ila_value, ila_cap)
        if not is_list(ila_values) then
            set ila_values to []
        end
        if not is_record(ila_indexes) then
            set ila_indexes to collections.defaultdict(no)
        end
        if length(ila_values) >= ila_cap then
            give back {values: ila_values, indexes: ila_indexes}
        end
        set ila_key to index_key(ila_domain, ila_value, "")
        if map_get(ila_indexes, ila_key) is yes then
            give back {values: ila_values, indexes: ila_indexes}
        end
        set ila_indexes to collections.put(ila_indexes, ila_key, yes)
        give back {values: push(ila_values, ila_value), indexes: ila_indexes}
    end
    to group_visit_indexed(gvi_groups, gvi_key, gvi_bytes, gvi_visitor, gvi_indexes, gvi_domain)
        set gvi_safe_key to sanitize_display(gvi_key, 2048)
        if not is_record(gvi_indexes) then
            set gvi_indexes to collections.defaultdict(no)
        end
        set gvi_existing to map_get(gvi_groups, gvi_safe_key)
        set gvi_hits to 1
        set gvi_bandwidth to safe_bytes_value(gvi_bytes)
        set gvi_visitors to []
        if gvi_existing is not nothing then
            set gvi_hits to saturated_add(gvi_existing.hits, 1)
            set gvi_bandwidth to saturated_add(gvi_existing.bandwidth, safe_bytes_value(gvi_bytes))
            set gvi_visitors to gvi_existing.visitors
        end
        if gvi_existing is nothing and length(gvi_groups.entries) >= MAX_GROUP_KEYS then
            give back {groups: gvi_groups, indexes: gvi_indexes}
        end
        if gvi_visitor is not nothing and length(gvi_visitors) < MAX_UNIQUE_ITEMS then
            set gvi_vkey to index_key(gvi_domain, gvi_safe_key, gvi_visitor)
            if map_get(gvi_indexes, gvi_vkey) is not yes then
                set gvi_indexes to collections.put(gvi_indexes, gvi_vkey, yes)
                set gvi_visitors to push(gvi_visitors, gvi_visitor)
            end
        end
        set gvi_record to {key: gvi_safe_key, hits: gvi_hits, visitors: gvi_visitors, bandwidth: gvi_bandwidth}
        give back {groups: collections.put(gvi_groups, gvi_safe_key, gvi_record), indexes: gvi_indexes}
    end
    to group_visit(gvs_groups, gvs_key, gvs_bytes, gvs_visitor)
        // Normalize the key once before both lookup and storage so control
        // characters, unsafe code points, and over-long keys aggregate into the
        // same sanitized bucket instead of resetting or overwriting a group.
        set gvs_safe_key to sanitize_display(gvs_key, 2048)
        set gvs_existing to map_get(gvs_groups, gvs_safe_key)
        set gvs_hits to 1
        set gvs_bandwidth to safe_bytes_value(gvs_bytes)
        set gvs_visitors to []
        if gvs_existing is not nothing then
            set gvs_hits to saturated_add(gvs_existing.hits, 1)
            set gvs_bandwidth to saturated_add(gvs_existing.bandwidth, safe_bytes_value(gvs_bytes))
            set gvs_visitors to gvs_existing.visitors
        end
        if gvs_visitor is not nothing and length(gvs_visitors) < MAX_UNIQUE_ITEMS then
            set gvs_visitors to list_add(gvs_visitors, gvs_visitor)
        end
        set gvs_record to {key: gvs_safe_key, hits: gvs_hits, visitors: gvs_visitors, bandwidth: gvs_bandwidth}
        if gvs_existing is nothing and length(gvs_groups.entries) >= MAX_GROUP_KEYS then
            give back gvs_groups
        end
        give back collections.put(gvs_groups, gvs_safe_key, gvs_record)
    end
    to groups_to_rows(gtr_groups)
        set gtr_rows to []
        if not is_record(gtr_groups) or not is_list(gtr_groups.entries) then
            give back gtr_rows
        end
        for each gtr_pair in gtr_groups.entries
            set gtr_record to gtr_pair[1]
            set gtr_rows to push(gtr_rows, {label: gtr_record.key, key: gtr_record.key, hits: gtr_record.hits, visitors: length(gtr_record.visitors), bandwidth: gtr_record.bandwidth})
        end
        give back gtr_rows
    end
    to clone_rows(cln_rows)
        set cln_out to []
        if not is_list(cln_rows) then
            give back cln_out
        end
        for each cln_row in cln_rows
            set cln_out to push(cln_out, {label: cln_row.label, key: cln_row.key, hits: cln_row.hits, visitors: cln_row.visitors, bandwidth: cln_row.bandwidth})
        end
        give back cln_out
    end
    // ---- aggregation --------------------------------------------------------
    to empty_stats(ems_marker)
        give back {total: 0, valid: 0, invalid: 0, bandwidth: 0, unique_visitors: 0, unique_files: 0, unique_static_files: 0, unique_404: 0, unique_referrers: 0, unique_user_agents: 0, unique_hosts: 0, visitors_by_date: [], requests_by_date: [], hosts: [], files: [], static_files: [], not_found: [], referrers: [], referrer_sites: [], user_agents: [], browsers: [], operating_systems: [], status_codes: [], methods: [], mime_types: [], hours: [], errors: [], first_date: "-", last_date: "-", generated_at: ""}
    end
    to stats_row_normalize(srn_row)
        if not is_record(srn_row) then
            give back {label: "", key: "", hits: 0, visitors: 0, bandwidth: 0}
        end
        set srn_label to safe_text_value(record_field_value(srn_row, "label", ""), 2048)
        set srn_key to safe_text_value(record_field_value(srn_row, "key", srn_label), 2048)
        give back {label: srn_label, key: srn_key, hits: safe_stat_count(record_field_value(srn_row, "hits", 0)), visitors: safe_stat_count(record_field_value(srn_row, "visitors", 0)), bandwidth: safe_stat_count(record_field_value(srn_row, "bandwidth", 0))}
    end
    to stats_rows_normalize(srs_rows)
        set srs_out to []
        if not is_list(srs_rows) then
            give back srs_out
        end
        set srs_limit to length(srs_rows)
        if srs_limit > MAX_UNIQUE_ITEMS then
            set srs_limit to MAX_UNIQUE_ITEMS
        end
        set srs_i to 0
        while srs_i < srs_limit
            set srs_out to push(srs_out, stats_row_normalize(srs_rows[srs_i]))
            set srs_i to srs_i + 1
        end
        give back srs_out
    end
    to stats_normalize(sts_stats)
        set sts_out to empty_stats(0)
        if not is_record(sts_stats) then
            give back sts_out
        end
        set sts_out.total to safe_stat_count(record_field_value(sts_stats, "total", 0))
        set sts_out.valid to safe_stat_count(record_field_value(sts_stats, "valid", 0))
        set sts_out.invalid to safe_stat_count(record_field_value(sts_stats, "invalid", 0))
        set sts_out.bandwidth to safe_stat_count(record_field_value(sts_stats, "bandwidth", 0))
        set sts_out.unique_visitors to safe_stat_count(record_field_value(sts_stats, "unique_visitors", 0))
        set sts_out.unique_files to safe_stat_count(record_field_value(sts_stats, "unique_files", 0))
        set sts_out.unique_static_files to safe_stat_count(record_field_value(sts_stats, "unique_static_files", 0))
        set sts_out.unique_404 to safe_stat_count(record_field_value(sts_stats, "unique_404", 0))
        set sts_out.unique_referrers to safe_stat_count(record_field_value(sts_stats, "unique_referrers", 0))
        set sts_out.unique_user_agents to safe_stat_count(record_field_value(sts_stats, "unique_user_agents", 0))
        set sts_out.unique_hosts to safe_stat_count(record_field_value(sts_stats, "unique_hosts", 0))
        set sts_first_raw to record_field_value(sts_stats, "first_date", "-")
        if is_text(sts_first_raw) then
            set sts_out.first_date to sanitize_display(sts_first_raw, 32)
        end
        set sts_last_raw to record_field_value(sts_stats, "last_date", "-")
        if is_text(sts_last_raw) then
            set sts_out.last_date to sanitize_display(sts_last_raw, 32)
        end
        set sts_gen_raw to record_field_value(sts_stats, "generated_at", "")
        if is_text(sts_gen_raw) then
            set sts_out.generated_at to sanitize_display(sts_gen_raw, 64)
        end
        set sts_errors_raw to record_field_value(sts_stats, "errors", [])
        if is_list(sts_errors_raw) then
            set sts_error_limit to length(sts_errors_raw)
            if sts_error_limit > 1000 then
                set sts_error_limit to 1000
            end
            set sts_error_i to 0
            while sts_error_i < sts_error_limit
                set sts_out.errors to push(sts_out.errors, safe_text_value(sts_errors_raw[sts_error_i], 300))
                set sts_error_i to sts_error_i + 1
            end
        end
        set sts_out.visitors_by_date to stats_rows_normalize(record_field_value(sts_stats, "visitors_by_date", []))
        set sts_out.requests_by_date to stats_rows_normalize(record_field_value(sts_stats, "requests_by_date", []))
        set sts_out.hosts to stats_rows_normalize(record_field_value(sts_stats, "hosts", []))
        set sts_out.files to stats_rows_normalize(record_field_value(sts_stats, "files", []))
        set sts_out.static_files to stats_rows_normalize(record_field_value(sts_stats, "static_files", []))
        set sts_out.not_found to stats_rows_normalize(record_field_value(sts_stats, "not_found", []))
        set sts_out.referrers to stats_rows_normalize(record_field_value(sts_stats, "referrers", []))
        set sts_out.referrer_sites to stats_rows_normalize(record_field_value(sts_stats, "referrer_sites", []))
        set sts_out.user_agents to stats_rows_normalize(record_field_value(sts_stats, "user_agents", []))
        set sts_out.browsers to stats_rows_normalize(record_field_value(sts_stats, "browsers", []))
        set sts_out.operating_systems to stats_rows_normalize(record_field_value(sts_stats, "operating_systems", []))
        set sts_out.status_codes to stats_rows_normalize(record_field_value(sts_stats, "status_codes", []))
        set sts_out.methods to stats_rows_normalize(record_field_value(sts_stats, "methods", []))
        set sts_out.mime_types to stats_rows_normalize(record_field_value(sts_stats, "mime_types", []))
        set sts_out.hours to stats_rows_normalize(record_field_value(sts_stats, "hours", []))
        give back sts_out
    end
    to empty_accumulator(eac_marker)
        give back {total: 0, valid: 0, invalid: 0, bandwidth: 0, lines_consumed: 0, first_date: "-", last_date: "-", errors: [], visitors_list: [], files_list: [], static_list: [], missing_list: [], referrers_list: [], agents_list: [], hosts_list: [], date_groups: collections.defaultdict(nothing), host_groups: collections.defaultdict(nothing), file_groups: collections.defaultdict(nothing), static_groups: collections.defaultdict(nothing), missing_groups: collections.defaultdict(nothing), referrer_groups: collections.defaultdict(nothing), site_groups: collections.defaultdict(nothing), agent_groups: collections.defaultdict(nothing), browser_groups: collections.defaultdict(nothing), os_groups: collections.defaultdict(nothing), status_groups: collections.defaultdict(nothing), method_groups: collections.defaultdict(nothing), mime_groups: collections.defaultdict(nothing), hour_groups: collections.defaultdict(nothing), idx_lists: collections.defaultdict(nothing), idx_groups: collections.defaultdict(nothing)}
    end
    to accumulate_entry(ace_acc, ace_raw)
        set ace_entry to classify(ace_raw)
        set ace_acc.total to saturated_add(ace_acc.total, 1)
        set ace_acc.valid to saturated_add(ace_acc.valid, 1)
        set ace_acc.bandwidth to saturated_add(ace_acc.bandwidth, safe_bytes_value(ace_entry.bytes))
        set ace_host to ace_entry.host
        set ace_path to ace_entry.path
        if not is_record(ace_acc.idx_lists) then
            set ace_acc.idx_lists to collections.defaultdict(nothing)
        end
        if not is_record(ace_acc.idx_groups) then
            set ace_acc.idx_groups to collections.defaultdict(nothing)
        end
        set ace_added to indexed_list_add(ace_acc.visitors_list, map_get(ace_acc.idx_lists, "v"), "v", ace_host, MAX_UNIQUE_ITEMS)
        set ace_acc.visitors_list to ace_added.values
        set ace_acc.idx_lists to collections.put(ace_acc.idx_lists, "v", ace_added.indexes)
        set ace_added to indexed_list_add(ace_acc.hosts_list, map_get(ace_acc.idx_lists, "h"), "h", ace_host, MAX_UNIQUE_ITEMS)
        set ace_acc.hosts_list to ace_added.values
        set ace_acc.idx_lists to collections.put(ace_acc.idx_lists, "h", ace_added.indexes)
        set ace_added to indexed_list_add(ace_acc.files_list, map_get(ace_acc.idx_lists, "f"), "f", ace_path, MAX_UNIQUE_ITEMS)
        set ace_acc.files_list to ace_added.values
        set ace_acc.idx_lists to collections.put(ace_acc.idx_lists, "f", ace_added.indexes)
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
        set ace_gv to group_visit_indexed(ace_acc.date_groups, ace_entry.date, ace_entry.bytes, ace_host, map_get(ace_acc.idx_groups, "date"), "date")
        set ace_acc.date_groups to ace_gv.groups
        set ace_acc.idx_groups to collections.put(ace_acc.idx_groups, "date", ace_gv.indexes)
        set ace_gv to group_visit_indexed(ace_acc.host_groups, ace_host, ace_entry.bytes, ace_host, map_get(ace_acc.idx_groups, "host"), "host")
        set ace_acc.host_groups to ace_gv.groups
        set ace_acc.idx_groups to collections.put(ace_acc.idx_groups, "host", ace_gv.indexes)
        set ace_gv to group_visit_indexed(ace_acc.file_groups, ace_path, ace_entry.bytes, ace_host, map_get(ace_acc.idx_groups, "file"), "file")
        set ace_acc.file_groups to ace_gv.groups
        set ace_acc.idx_groups to collections.put(ace_acc.idx_groups, "file", ace_gv.indexes)
        set ace_gv to group_visit_indexed(ace_acc.browser_groups, ace_entry.browser, ace_entry.bytes, ace_host, map_get(ace_acc.idx_groups, "browser"), "browser")
        set ace_acc.browser_groups to ace_gv.groups
        set ace_acc.idx_groups to collections.put(ace_acc.idx_groups, "browser", ace_gv.indexes)
        set ace_gv to group_visit_indexed(ace_acc.os_groups, ace_entry.os, ace_entry.bytes, ace_host, map_get(ace_acc.idx_groups, "os"), "os")
        set ace_acc.os_groups to ace_gv.groups
        set ace_acc.idx_groups to collections.put(ace_acc.idx_groups, "os", ace_gv.indexes)
        set ace_gv to group_visit_indexed(ace_acc.status_groups, to_text(ace_entry.status), ace_entry.bytes, ace_host, map_get(ace_acc.idx_groups, "status"), "status")
        set ace_acc.status_groups to ace_gv.groups
        set ace_acc.idx_groups to collections.put(ace_acc.idx_groups, "status", ace_gv.indexes)
        set ace_gv to group_visit_indexed(ace_acc.method_groups, ace_entry.method, ace_entry.bytes, ace_host, map_get(ace_acc.idx_groups, "method"), "method")
        set ace_acc.method_groups to ace_gv.groups
        set ace_acc.idx_groups to collections.put(ace_acc.idx_groups, "method", ace_gv.indexes)
        set ace_gv to group_visit_indexed(ace_acc.mime_groups, ace_entry.mime, ace_entry.bytes, ace_host, map_get(ace_acc.idx_groups, "mime"), "mime")
        set ace_acc.mime_groups to ace_gv.groups
        set ace_acc.idx_groups to collections.put(ace_acc.idx_groups, "mime", ace_gv.indexes)
        set ace_gv to group_visit_indexed(ace_acc.hour_groups, ace_entry.hour, ace_entry.bytes, ace_host, map_get(ace_acc.idx_groups, "hour"), "hour")
        set ace_acc.hour_groups to ace_gv.groups
        set ace_acc.idx_groups to collections.put(ace_acc.idx_groups, "hour", ace_gv.indexes)
        if ace_entry.is_static is yes then
            set ace_added to indexed_list_add(ace_acc.static_list, map_get(ace_acc.idx_lists, "s"), "s", ace_path, MAX_UNIQUE_ITEMS)
            set ace_acc.static_list to ace_added.values
            set ace_acc.idx_lists to collections.put(ace_acc.idx_lists, "s", ace_added.indexes)
            set ace_gv to group_visit_indexed(ace_acc.static_groups, ace_path, ace_entry.bytes, ace_host, map_get(ace_acc.idx_groups, "static"), "static")
            set ace_acc.static_groups to ace_gv.groups
            set ace_acc.idx_groups to collections.put(ace_acc.idx_groups, "static", ace_gv.indexes)
        end
        if ace_entry.status is 404 then
            set ace_added to indexed_list_add(ace_acc.missing_list, map_get(ace_acc.idx_lists, "m"), "m", ace_path, MAX_UNIQUE_ITEMS)
            set ace_acc.missing_list to ace_added.values
            set ace_acc.idx_lists to collections.put(ace_acc.idx_lists, "m", ace_added.indexes)
            set ace_gv to group_visit_indexed(ace_acc.missing_groups, ace_path, ace_entry.bytes, ace_host, map_get(ace_acc.idx_groups, "missing"), "missing")
            set ace_acc.missing_groups to ace_gv.groups
            set ace_acc.idx_groups to collections.put(ace_acc.idx_groups, "missing", ace_gv.indexes)
        end
        if ace_entry.referrer is not "-" and ace_entry.referrer is not "" then
            set ace_added to indexed_list_add(ace_acc.referrers_list, map_get(ace_acc.idx_lists, "r"), "r", ace_entry.referrer, MAX_UNIQUE_ITEMS)
            set ace_acc.referrers_list to ace_added.values
            set ace_acc.idx_lists to collections.put(ace_acc.idx_lists, "r", ace_added.indexes)
            set ace_gv to group_visit_indexed(ace_acc.referrer_groups, ace_entry.referrer, ace_entry.bytes, ace_host, map_get(ace_acc.idx_groups, "referrer"), "referrer")
            set ace_acc.referrer_groups to ace_gv.groups
            set ace_acc.idx_groups to collections.put(ace_acc.idx_groups, "referrer", ace_gv.indexes)
        end
        if ace_entry.referrer_site is not "-" and ace_entry.referrer_site is not "" then
            set ace_gv to group_visit_indexed(ace_acc.site_groups, ace_entry.referrer_site, ace_entry.bytes, ace_host, map_get(ace_acc.idx_groups, "site"), "site")
            set ace_acc.site_groups to ace_gv.groups
            set ace_acc.idx_groups to collections.put(ace_acc.idx_groups, "site", ace_gv.indexes)
        end
        if ace_entry.user_agent is not "-" and ace_entry.user_agent is not "" then
            set ace_added to indexed_list_add(ace_acc.agents_list, map_get(ace_acc.idx_lists, "a"), "a", ace_entry.user_agent, MAX_UNIQUE_ITEMS)
            set ace_acc.agents_list to ace_added.values
            set ace_acc.idx_lists to collections.put(ace_acc.idx_lists, "a", ace_added.indexes)
            set ace_gv to group_visit_indexed(ace_acc.agent_groups, ace_entry.user_agent, ace_entry.bytes, ace_host, map_get(ace_acc.idx_groups, "agent"), "agent")
            set ace_acc.agent_groups to ace_gv.groups
            set ace_acc.idx_groups to collections.put(ace_acc.idx_groups, "agent", ace_gv.indexes)
        end
        give back ace_acc
    end
    to accumulate_line(acl_acc, acl_raw, acl_format)
        set acl_acc.lines_consumed to saturated_add(acl_acc.lines_consumed, 1)
        set acl_parsed to parse_line(acl_raw, acl_format)
        if acl_parsed.ok is no then
            if is_not_blank(acl_raw) is yes then
                set acl_acc.invalid to saturated_add(acl_acc.invalid, 1)
                if length(acl_acc.errors) < 50 then
                    set acl_acc.errors to push(acl_acc.errors, sanitize_display(acl_parsed.message, 300))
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
        set fac_date_rows to sort(groups_to_rows(fac_acc.date_groups), "label")
        set fac_stats.visitors_by_date to clone_rows(fac_date_rows)
        set fac_stats.requests_by_date to reverse(sort(clone_rows(fac_date_rows), "hits"))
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
            set agl_index to 0
            while agl_index < length(agl_lines) and agl_index < MAX_LOG_LINES
                set agl_acc to accumulate_line(agl_acc, agl_lines[agl_index], agl_format)
                set agl_index to agl_index + 1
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
        if not is_record(pnr_stats) then
            give back []
        end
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
        if not is_list(sop_sorted) then
            give back []
        end
        if length(sop_sorted) is 0 then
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
        if not is_record(rwf_state) then
            give back sort_panel(panel_rows(rwf_stats, "visitors"), "hits", yes)
        end
        set rwf_panel to record_field_value(rwf_state, "panel", "visitors")
        if not is_text(rwf_panel) or list_has(PANEL_ORDER, rwf_panel) is no then
            set rwf_panel to "visitors"
        end
        set rwf_sort to record_field_value(rwf_state, "sort_field", "hits")
        if not is_text(rwf_sort) or (rwf_sort is not "hits" and rwf_sort is not "visitors" and rwf_sort is not "bandwidth" and rwf_sort is not "label") then
            set rwf_sort to "hits"
        end
        set rwf_desc to record_field_value(rwf_state, "sort_desc", yes)
        if rwf_desc is not yes then
            set rwf_desc to no
        end
        give back sort_panel(panel_rows(rwf_stats, rwf_panel), rwf_sort, rwf_desc)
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
        set ins_size to DEFAULT_PAGE_SIZE
        if is_finite_number(ins_page_size) then
            if ins_page_size >= 1 then
                set ins_size to math.floor(ins_page_size)
            end
        end
        if ins_size < 1 then
            set ins_size to DEFAULT_PAGE_SIZE
        end
        if ins_size > 1000000 then
            set ins_size to 1000000
        end
        give back {panel: "visitors", selected: 0, offset: 0, page_size: ins_size, sort_field: "hits", sort_desc: yes, show_help: no, paused: no, running: yes, message: ""}
    end
    to state_normalize(sts_state)
        set sts_out to initial_state(DEFAULT_PAGE_SIZE)
        if not is_record(sts_state) then
            give back sts_out
        end
        set sts_panel to record_field_value(sts_state, "panel", "visitors")
        if is_text(sts_panel) and list_has(PANEL_ORDER, sts_panel) then
            set sts_out.panel to sts_panel
        end
        set sts_sort to record_field_value(sts_state, "sort_field", "hits")
        if is_text(sts_sort) then
            if sts_sort is "hits" or sts_sort is "visitors" or sts_sort is "bandwidth" or sts_sort is "label" then
                set sts_out.sort_field to sts_sort
            end
        end
        set sts_selected_raw to record_field_value(sts_state, "selected", 0)
        if is_finite_number(sts_selected_raw) then
            if sts_selected_raw >= 0 then
                set sts_out.selected to math.floor(smaller(sts_selected_raw, MAX_SAFE_INTEGER))
            end
        end
        set sts_offset_raw to record_field_value(sts_state, "offset", 0)
        if is_finite_number(sts_offset_raw) then
            if sts_offset_raw >= 0 then
                set sts_out.offset to math.floor(smaller(sts_offset_raw, MAX_SAFE_INTEGER))
            end
        end
        set sts_page_raw to record_field_value(sts_state, "page_size", DEFAULT_PAGE_SIZE)
        if is_finite_number(sts_page_raw) then
            if sts_page_raw >= 1 then
                set sts_out.page_size to math.floor(smaller(sts_page_raw, 1000000))
            end
        end
        if record_field_value(sts_state, "sort_desc", yes) is not yes then
            set sts_out.sort_desc to no
        end
        if record_field_value(sts_state, "show_help", no) is yes then
            set sts_out.show_help to yes
        end
        if record_field_value(sts_state, "paused", no) is yes then
            set sts_out.paused to yes
        end
        if record_field_value(sts_state, "running", yes) is not yes then
            set sts_out.running to no
        end
        set sts_out.message to safe_text_value(record_field_value(sts_state, "message", ""), 120)
        give back sts_out
    end
    to keep_visible(kpv_state, kpv_count)
        if not is_record(kpv_state) then
            give back initial_state(DEFAULT_PAGE_SIZE)
        end
        if record_field_value(kpv_state, "selected", nothing) is nothing then
            set kpv_state.selected to 0
        end
        if record_field_value(kpv_state, "offset", nothing) is nothing then
            set kpv_state.offset to 0
        end
        if record_field_value(kpv_state, "page_size", nothing) is nothing then
            set kpv_state.page_size to DEFAULT_PAGE_SIZE
        end
        set kpv_total to 0
        if is_finite_number(kpv_count) then
            if kpv_count > 0 then
                set kpv_total to math.floor(kpv_count)
                if kpv_total > MAX_SAFE_INTEGER then
                    set kpv_total to MAX_SAFE_INTEGER
                end
            end
        end
        set kpv_selected to 0
        if is_finite_number(kpv_state.selected) then
            set kpv_selected to math.floor(kpv_state.selected)
            if kpv_selected > MAX_SAFE_INTEGER then
                set kpv_selected to MAX_SAFE_INTEGER
            end
            if kpv_selected < 0 then
                set kpv_selected to 0
            end
        end
        set kpv_offset to 0
        if is_finite_number(kpv_state.offset) then
            set kpv_offset to math.floor(kpv_state.offset)
            if kpv_offset > MAX_SAFE_INTEGER then
                set kpv_offset to MAX_SAFE_INTEGER
            end
            if kpv_offset < 0 then
                set kpv_offset to 0
            end
        end
        set kpv_page to DEFAULT_PAGE_SIZE
        if is_finite_number(kpv_state.page_size) then
            if kpv_state.page_size >= 1 then
                set kpv_page to math.floor(kpv_state.page_size)
                if kpv_page > 1000000 then
                    set kpv_page to 1000000
                end
            end
        end
        if kpv_total <= 0 then
            set kpv_state.selected to 0
            set kpv_state.offset to 0
            set kpv_state.page_size to kpv_page
            give back kpv_state
        end
        set kpv_selected to clamp(kpv_selected, 0, kpv_total - 1)
        if kpv_selected < kpv_offset then
            set kpv_offset to kpv_selected
        end
        if kpv_selected >= kpv_offset + kpv_page then
            set kpv_offset to kpv_selected - kpv_page + 1
        end
        set kpv_offset to clamp(kpv_offset, 0, larger(0, kpv_total - kpv_page))
        set kpv_state.selected to kpv_selected
        set kpv_state.offset to kpv_offset
        set kpv_state.page_size to kpv_page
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
        set apk_state to state_normalize(apk_state)
        set apk_total to 0
        if is_finite_number(apk_count) then
            if apk_count > 0 then
                set apk_total to math.floor(smaller(apk_count, MAX_SAFE_INTEGER))
            end
        end
        if not is_text(apk_key) then
            set apk_state.message to "Unknown key: ?"
            give back keep_visible(apk_state, apk_count)
        end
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
            set apk_state.selected to larger(0, apk_total - 1)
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
    to decimal_increment(di_text)
        set di_digits to di_text
        set di_index to length(di_digits) - 1
        set di_carry to yes
        while di_carry is yes and di_index >= 0
            set di_char to char_at(di_digits, di_index)
            set di_digit to text.index_of("0123456789", di_char)
            if di_digit is nothing then
                set di_digit to 0
            end
            if di_digit < 9 then
                set di_digits to slice_safe(di_digits, 0, di_index) + to_text(di_digit + 1) + slice_safe(di_digits, di_index + 1, length(di_digits) - di_index - 1)
                set di_carry to no
            else
                set di_digits to slice_safe(di_digits, 0, di_index) + "0" + slice_safe(di_digits, di_index + 1, length(di_digits) - di_index - 1)
                set di_index to di_index - 1
            end
        end
        if di_carry is yes then
            set di_digits to "1" + di_digits
        end
        give back di_digits
    end
    to decimal_nonzero(dn_text)
        set dn_i to 0
        while dn_i < length(dn_text)
            if char_at(dn_text, dn_i) is not "0" then
                give back yes
            end
            set dn_i to dn_i + 1
        end
        give back no
    end
    to format_decimal(fdc_value, fdc_places)
        if is_finite_number(fdc_value) is no then
            give back "0"
        end
        set fdc_places_safe to 0
        if is_finite_number(fdc_places) then
            if fdc_places > 0 then
                set fdc_requested to math.floor(fdc_places)
                if fdc_requested <= MAX_FORMAT_PLACES then
                    set fdc_places_safe to fdc_requested
                end
            end
        end
        // Format from the shortest decimal text representation instead of
        // multiplying in binary floating point. This rounds decimal ties away
        // from zero and avoids an arbitrary additive bias near .5 boundaries.
        set fdc_raw to to_text(fdc_value)
        set fdc_sign to ""
        if text.starts_with(fdc_raw, "-") then
            set fdc_sign to "-"
            set fdc_raw to slice_safe(fdc_raw, 1, length(fdc_raw) - 1)
        end
        set fdc_exp to 0
        set fdc_ei to text.index_of(fdc_raw, "e")
        if fdc_ei is nothing then
            set fdc_ei to text.index_of(fdc_raw, "E")
        end
        if fdc_ei is not nothing then
            set fdc_e_cut to math.floor(fdc_ei)
            set fdc_exp_text to slice_safe(fdc_raw, fdc_e_cut + 1, length(fdc_raw) - fdc_e_cut - 1)
            try
                set fdc_exp to math.floor(to_number(fdc_exp_text))
            catch fdc_exp_error
                set fdc_exp to 0
            end
            set fdc_raw to slice_safe(fdc_raw, 0, fdc_e_cut)
        end
        set fdc_dot to text.index_of(fdc_raw, ".")
        set fdc_point to length(fdc_raw)
        set fdc_digits to fdc_raw
        if fdc_dot is not nothing then
            set fdc_cut to math.floor(fdc_dot)
            set fdc_point to fdc_cut
            set fdc_digits to slice_safe(fdc_raw, 0, fdc_cut) + slice_safe(fdc_raw, fdc_cut + 1, length(fdc_raw) - fdc_cut - 1)
        end
        set fdc_point to fdc_point + fdc_exp
        set fdc_lead to 0
        while fdc_lead < length(fdc_digits) and char_at(fdc_digits, fdc_lead) is "0"
            set fdc_lead to fdc_lead + 1
        end
        if fdc_lead >= length(fdc_digits) then
            if fdc_places_safe is 0 then
                give back "0"
            end
            set fdc_zero_frac to ""
            set fdc_z to 0
            while fdc_z < fdc_places_safe
                set fdc_zero_frac to fdc_zero_frac + "0"
                set fdc_z to fdc_z + 1
            end
            give back "0." + fdc_zero_frac
        end
        set fdc_digits to slice_safe(fdc_digits, fdc_lead, length(fdc_digits) - fdc_lead)
        set fdc_point to fdc_point - fdc_lead
        set fdc_shift to fdc_point - length(fdc_digits) + fdc_places_safe
        set fdc_scaled to ""
        if fdc_shift >= 0 then
            set fdc_pad to ""
            set fdc_p to 0
            while fdc_p < fdc_shift
                set fdc_pad to fdc_pad + "0"
                set fdc_p to fdc_p + 1
            end
            set fdc_scaled to fdc_digits + fdc_pad
        else
            set fdc_drop to 0 - fdc_shift
            set fdc_keep to length(fdc_digits) - fdc_drop
            set fdc_first_dropped to ""
            if fdc_keep <= 0 then
                set fdc_scaled to "0"
                set fdc_first_dropped to char_at(fdc_digits, 0)
            else
                set fdc_scaled to slice_safe(fdc_digits, 0, fdc_keep)
                set fdc_first_dropped to char_at(fdc_digits, fdc_keep)
            end
            set fdc_drop_value to 0
            if fdc_first_dropped is not "" then
                set fdc_drop_idx to text.index_of("0123456789", fdc_first_dropped)
                if fdc_drop_idx is not nothing then
                    set fdc_drop_value to fdc_drop_idx
                end
            end
            if fdc_drop_value >= 5 then
                set fdc_scaled to decimal_increment(fdc_scaled)
            end
        end
        if decimal_nonzero(fdc_scaled) is no then
            set fdc_sign to ""
        end
        if fdc_places_safe is 0 then
            give back fdc_sign + fdc_scaled
        end
        while length(fdc_scaled) <= fdc_places_safe
            set fdc_scaled to "0" + fdc_scaled
        end
        set fdc_whole_cut to length(fdc_scaled) - fdc_places_safe
        set fdc_whole to slice_safe(fdc_scaled, 0, fdc_whole_cut)
        set fdc_frac to slice_safe(fdc_scaled, fdc_whole_cut, fdc_places_safe)
        give back fdc_sign + fdc_whole + "." + fdc_frac
    end
    to format_bytes_decimal(fbd_value)
        set fbd_text to format_decimal(fbd_value, 1)
        if text.ends_with(fbd_text, ".0") then
            give back slice_safe(fbd_text, 0, length(fbd_text) - 2)
        end
        give back fbd_text
    end
    to format_bytes(fby_value)
        set fby_amount to fby_value
        if is_number(fby_amount) is no or fby_amount is not fby_amount then
            set fby_amount to 0
        end
        if fby_amount < 0 then
            set fby_amount to 0
        end
        if fby_amount > 1e18 then
            set fby_amount to 1e18
        end
        if fby_amount < 1024 then
            give back to_text(math.floor(fby_amount)) + " B"
        end
        if fby_amount < 1048576 then
            give back format_bytes_decimal(fby_amount / 1024) + " kB"
        end
        if fby_amount < 1073741824 then
            give back format_bytes_decimal(fby_amount / 1048576) + " MB"
        end
        if fby_amount < 1099511627776 then
            give back format_bytes_decimal(fby_amount / 1073741824) + " GB"
        end
        give back format_bytes_decimal(fby_amount / 1099511627776) + " TB"
    end
    to fit(fit_value, fit_width)
        if not is_text(fit_value) then
            set fit_value to ""
        end
        if is_finite_number(fit_width) is no then
            give back ""
        end
        set fit_width to math.floor(fit_width)
        if fit_width <= 0 then
            give back ""
        end
        if fit_width > MAX_LOG_LINE_BYTES then
            set fit_width to MAX_LOG_LINE_BYTES
        end
        if length(fit_value) > fit_width then
            give back text.slice(fit_value, 0, fit_width)
        end
        give back text.pad(fit_value, fit_width, " ")
    end
    to fit_right(fgr_value, fgr_width)
        if not is_text(fgr_value) then
            set fgr_value to ""
        end
        if is_finite_number(fgr_width) is no then
            give back ""
        end
        set fgr_width to math.floor(fgr_width)
        if fgr_width <= 0 then
            give back ""
        end
        if fgr_width > MAX_LOG_LINE_BYTES then
            set fgr_width to MAX_LOG_LINE_BYTES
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
        set pnl_label to ""
        set pnl_hits to 0
        set pnl_visitors to 0
        set pnl_bandwidth to 0
        if is_record(pnl_row) then
            set pnl_label to sanitize_display(record_field_value(pnl_row, "label", ""), 0)
            set pnl_hits to safe_stat_count(record_field_value(pnl_row, "hits", 0))
            set pnl_visitors to safe_stat_count(record_field_value(pnl_row, "visitors", 0))
            set pnl_bandwidth to safe_stat_count(record_field_value(pnl_row, "bandwidth", 0))
        end
        give back pnl_marker + " " + fit(pnl_label, 42) + " " + fit_right(to_text(pnl_hits), 8) + " " + fit_right(to_text(pnl_visitors), 10) + " " + fit_right(format_bytes(pnl_bandwidth), 12)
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
        set rsc_stats to stats_normalize(rsc_stats)
        set rsc_state to state_normalize(rsc_state)
        set rsc_rows to rows_for(rsc_stats, rsc_state)
        set rsc_state to keep_visible(rsc_state, length(rsc_rows))
        set rsc_lines to []
        set rsc_lines to push(rsc_lines, ansi_clear(0))
        set rsc_lines to push(rsc_lines, "GOACCESS  " + APP_NAME + " " + APP_VERSION + "  " + sanitize_display(rsc_stats.generated_at, 64))
        set rsc_lines to push(rsc_lines, "Requests " + to_text(rsc_stats.total) + "  Valid " + to_text(rsc_stats.valid) + "  Invalid " + to_text(rsc_stats.invalid) + "  Visitors " + to_text(rsc_stats.unique_visitors) + "  Files " + to_text(rsc_stats.unique_files) + "  Bandwidth " + format_bytes(rsc_stats.bandwidth))
        set rsc_lines to push(rsc_lines, "Range " + sanitize_display(rsc_stats.first_date, 32) + " to " + sanitize_display(rsc_stats.last_date, 32) + "  404s " + to_text(rsc_stats.unique_404) + "  Referrers " + to_text(rsc_stats.unique_referrers) + "  Agents " + to_text(rsc_stats.unique_user_agents))
        set rsc_lines to push(rsc_lines, "")
        set rsc_lines to push(rsc_lines, render_tabs(rsc_stats, rsc_state))
        set rsc_lines to push(rsc_lines, sanitize_display(panel_title(rsc_state.panel), 80) + "   sort=" + sanitize_display(rsc_state.sort_field, 32))
        if rsc_state.paused is yes then
            set rsc_lines to push(rsc_lines, "PAUSED")
        end
        set rsc_lines to push(rsc_lines, "  " + fit("LABEL", 42) + " " + fit_right("HITS", 8) + " " + fit_right("VISITORS", 10) + " " + fit_right("BANDWIDTH", 12))
        if length(rsc_rows) is 0 then
            set rsc_lines to push(rsc_lines, "  (no data for this panel)")
        else
            set rsc_last to smaller(rsc_state.offset + rsc_state.page_size - 1, length(rsc_rows) - 1)
            if rsc_last >= rsc_state.offset then
                for each rsc_index from rsc_state.offset to rsc_last
                    set rsc_lines to push(rsc_lines, panel_line(rsc_rows[rsc_index], rsc_index is rsc_state.selected))
                end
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
        set rsc_lines to push(rsc_lines, "Selected " + to_text(rsc_state.selected + 1) + " of " + to_text(length(rsc_rows)) + "  " + sanitize_display(rsc_state.message, 120))
        give back text.join(rsc_lines, "\n")
    end
    to help_text(hlt_marker)
        give back APP_NAME + " " + APP_VERSION + " - a real-time Redblue web log analyzer\n\nUsage:\n  rb run src/app-goaccess.rb --log FILE [--tui]\n  rb run src/app-goaccess.rb --log FILE --report\n  rb run src/app-goaccess.rb --log FILE --json\n  rb run src/app-goaccess.rb --log FILE --html OUT.html\n  rb run src/app-goaccess.rb --log FILE --follow --html OUT.html\n  rb run src/app-goaccess.rb --log FILE --metrics metrics.prom\n  rb run src/app-goaccess.rb --serve --out OUT.html\n  rb run src/app-goaccess.rb --help\n\nOptions:\n  --log FILE         access log to analyze\n  --format FORMAT    combined (default), common, or vhost\n  --html FILE        write the HTML dashboard and exit\n  --report           print a plain-text report and exit\n  --json             print the aggregate stats as JSON and exit\n  --tui              run the interactive terminal dashboard\n  --serve            read log lines from stdin and rewrite --out HTML\n  --follow           tail the log with incremental aggregation\n  --out FILE         HTML file refreshed by --follow or --serve\n  --checkpoint FILE  crash-safe tailer checkpoint (default FILE.goaccess.ckpt)\n  --metrics FILE     write Prometheus metrics (text exposition format)\n  --max-refreshes N  stop --follow after N refresh rounds (default: forever)\n  --interval N       seconds between refreshes (default 1)\n  --page-size N      TUI rows per page (default 15)\n  --limit N          rows per panel in HTML/report (default 20)\n  --help             show this help\n\nKeys:\n  tab / [            next or previous panel\n  j/down, k/up       move the selection\n  next/prev          page down or up\n  g/home, end        first or last row\n  s                  cycle sort: hits, visitors, bandwidth, label\n  p                  pause or resume refresh\n  h/?                toggle help\n  c                  clear the status message\n  r                  refresh the analyzer\n  q / blank line     quit (a blank line is also end-of-input)\n\nRedblue has no TCP listener, raw key or terminal-size API, so --serve rewrites\nan HTML file for an external static server and the TUI waits for Enter. --follow\nre-reads the log and feeds only new complete lines into the incremental\naccumulator, saving an atomic checksummed checkpoint after every round. See\ndocs/OUT_OF_SCOPE_FINDINGS_LEDGER.md for the tracked core limitations."
    end
    // ---- Prometheus metrics -------------------------------------------------
    to prom_escape_char(pec_char)
        if pec_char is "\\" then
            give back "\\\\"
        else if pec_char is "\"" then
            give back "\\\""
        else if pec_char is "\n" then
            give back "\\n"
        else if is_unsafe_codepoint(char_codepoint(pec_char)) is yes then
            give back "?"
        end
        give back pec_char
    end
    to prom_escape_label(pel_value)
        set pel_text to text_or_empty(pel_value)
        set pel_parts to []
        set pel_used to 0
        set pel_index to 0
        set pel_truncated to no
        set pel_size to length(pel_text)
        while pel_index < pel_size
            set pel_char to text.slice(pel_text, pel_index, 1)
            set pel_piece to prom_escape_char(pel_char)
            set pel_piece_size to length(bytes.from_text(pel_piece))
            if pel_used + pel_piece_size > MAX_PROM_LABEL_LENGTH then
                set pel_truncated to yes
                break
            end
            set pel_parts to push(pel_parts, pel_piece)
            set pel_used to pel_used + pel_piece_size
            set pel_index to pel_index + 1
        end
        if pel_truncated is yes then
            set pel_suffix to "~" + slice_safe(hash_sha256(pel_text), 0, 16)
            set pel_suffix_size to length(bytes.from_text(pel_suffix))
            while length(pel_parts) > 0 and pel_used + pel_suffix_size > MAX_PROM_LABEL_LENGTH
                set pel_last_index to length(pel_parts) - 1
                set pel_last_piece to pel_parts[pel_last_index]
                set pel_parts to take(pel_parts, pel_last_index)
                set pel_used to pel_used - length(bytes.from_text(pel_last_piece))
            end
            if pel_used + pel_suffix_size <= MAX_PROM_LABEL_LENGTH then
                set pel_parts to push(pel_parts, pel_suffix)
            end
        end
        give back text.join(pel_parts, "")
    end
    to prom_value(pva_value)
        if is_finite_number(pva_value) is no then
            give back "0"
        end
        if pva_value > 1e302 or pva_value < -1e302 then
            give back to_text(pva_value)
        end
        // Preserve exact integer counters/gauges (including odd values near and
        // beyond 2^53 that would be corrupted by scaling through 1_000_000).
        if pva_value is math.floor(pva_value) then
            give back to_text(pva_value)
        end
        set pva_scaled to pva_value * 1000000
        if is_finite_number(pva_scaled) is no then
            give back to_text(pva_value)
        end
        set pva_rounded to math.round(pva_scaled) / 1000000
        if is_finite_number(pva_rounded) is no then
            give back to_text(pva_value)
        end
        give back to_text(pva_rounded)
    end
    to prom_labels(plb_pairs)
        if not is_list(plb_pairs) or length(plb_pairs) is 0 then
            give back ""
        end
        set plb_parts to []
        for each plb_pair in plb_pairs
            if is_list(plb_pair) then
                if length(plb_pair) >= 2 then
                    set plb_name to text_or_empty(plb_pair[0])
                    set plb_parts to push(plb_parts, plb_name + "=\"" + prom_escape_label(plb_pair[1]) + "\"")
                end
            end
        end
        if length(plb_parts) is 0 then
            give back ""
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
            set ppl_limit to smaller(MAX_PROM_PANEL_ROWS, length(ppl_rows))
            set ppl_index to 0
            while ppl_index < ppl_limit
                set ppl_row to ppl_rows[ppl_index]
                set ppl_pairs to [["panel", ppl_panel], ["label", ppl_row.label]]
                set ppl_lines to push(ppl_lines, prom_sample("goaccess_panel_hits", ppl_pairs, ppl_row.hits))
                set ppl_lines to push(ppl_lines, prom_sample("goaccess_panel_visitors", ppl_pairs, ppl_row.visitors))
                set ppl_lines to push(ppl_lines, prom_sample("goaccess_panel_bandwidth_bytes", ppl_pairs, ppl_row.bandwidth))
                set ppl_index to ppl_index + 1
            end
        end
        give back ppl_lines
    end
    to render_prometheus(rpm_stats, rpm_extra)
        set rpm_stats to stats_normalize(rpm_stats)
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
    to close_handle_quiet(chq_handle)
        if chq_handle is nothing then
            give back nothing
        end
        try
            files.close(chq_handle)
        catch error
        end
        give back nothing
    end
    to live_fd_names(lfn_entries)
        set lfn_out to []
        if not is_list(lfn_entries) then
            give back lfn_out
        end
        for each lfn_entry in lfn_entries
            set lfn_text to to_text(lfn_entry)
            if lfn_text is not "" then
                try
                    set lfn_link to to_text(path.readlink("/proc/self/fd/" + lfn_text))
                    if lfn_link is not "" then
                        set lfn_out to push(lfn_out, lfn_text)
                    end
                catch error
                end
            end
        end
        give back lfn_out
    end
    to new_fd_for_target(nft_before, nft_after, nft_target)
        set nft_matches to []
        for each nft_entry in nft_after
            set nft_pre to no
            for each nft_old in nft_before
                if nft_old is nft_entry then
                    set nft_pre to yes
                    break
                end
            end
            if nft_pre is no then
                try
                    if to_text(path.readlink("/proc/self/fd/" + to_text(nft_entry))) is nft_target then
                        set nft_matches to push(nft_matches, to_text(nft_entry))
                    end
                catch error
                end
            end
        end
        if length(nft_matches) is not 1 then
            give back ""
        end
        give back nft_matches[0]
    end
    to path_text_safe(pts_path)
        if not is_text(pts_path) then
            give back ""
        end
        if pts_path is "" then
            give back ""
        end
        if text.index_of(pts_path, "\n") is not nothing then
            give back ""
        end
        if text.index_of(pts_path, "\r") is not nothing then
            give back ""
        end
        if text.index_of(pts_path, NUL_BYTE) is not nothing then
            give back ""
        end
        give back pts_path
    end
    to path_real_text(prt_path)
        if path_text_safe(prt_path) is "" then
            give back ""
        end
        try
            set prt_real to to_text(path.realpath(prt_path))
            if is_text(prt_real) and prt_real is not "" then
                give back prt_real
            end
        catch error
        end
        give back ""
    end
    to path_is_special_pseudo(psp_path)
        if not is_text(psp_path) or psp_path is "" then
            give back yes
        end
        set psp_norm to psp_path
        try
            set psp_norm to to_text(path.resolve(psp_path))
        catch error
            set psp_norm to psp_path
        end
        if psp_norm is "/dev" or text.starts_with(psp_norm, "/dev/") then
            give back yes
        end
        if psp_norm is "/proc" or text.starts_with(psp_norm, "/proc/") then
            give back yes
        end
        if psp_norm is "/sys" or text.starts_with(psp_norm, "/sys/") then
            give back yes
        end
        give back no
    end
    to same_file_safe_pst(sfs_left, sfs_right)
        if not is_text(sfs_left) or not is_text(sfs_right) or sfs_left is "" or sfs_right is "" then
            give back no
        end
        try
            if path.same_file(sfs_left, sfs_right) is yes then
                give back yes
            end
        catch error
        end
        if sfs_left is sfs_right then
            give back yes
        end
        return no
        give back no
    end
    to path_split_parent_leaf(psp_path)
        set psp_safe to path_text_safe(psp_path)
        if psp_safe is "" or psp_safe is "/" or text.ends_with(psp_safe, "/") then
            give back {ok: no, parent: "", leaf: ""}
        end
        set psp_idx to text.last_index_of(psp_safe, "/")
        if psp_idx is nothing then
            if psp_safe is "." or psp_safe is ".." then
                give back {ok: no, parent: "", leaf: ""}
            end
            give back {ok: yes, parent: ".", leaf: psp_safe}
        end
        set psp_cut to math.floor(psp_idx)
        set psp_parent to text.slice(psp_safe, 0, psp_cut)
        set psp_leaf to text.slice(psp_safe, psp_cut + 1, length(psp_safe) - psp_cut - 1)
        if psp_parent is "" then
            set psp_parent to "/"
        end
        if psp_leaf is "" or psp_leaf is "." or psp_leaf is ".." then
            give back {ok: no, parent: "", leaf: ""}
        end
        give back {ok: yes, parent: psp_parent, leaf: psp_leaf}
    end
    to anchor_directory_open(ado_dir)
        set ado_real to path_real_text(ado_dir)
        if ado_real is "" or path_is_special_pseudo(ado_real) then
            give back {ok: no, handle: nothing, fd_path: "", real: ""}
        end
        set ado_meta to checkpoint_lstat(ado_real)
        if ado_meta is nothing or ado_meta.is_symlink is yes or ado_meta.kind is not "directory" then
            give back {ok: no, handle: nothing, fd_path: "", real: ""}
        end
        set ado_before to []
        set ado_proc_ok to no
        try
            set ado_before to live_fd_names(path.list("/proc/self/fd"))
            set ado_proc_ok to yes
        catch error
            set ado_proc_ok to no
        end
        if ado_proc_ok is no then
            give back {ok: no, handle: nothing, fd_path: "", real: ""}
        end
        if path_real_text(ado_dir) is not ado_real then
            give back {ok: no, handle: nothing, fd_path: "", real: ""}
        end
        set ado_handle to nothing
        try
            set ado_handle to files.open_lines(ado_real)
        catch error
            set ado_handle to nothing
        end
        if ado_handle is nothing then
            give back {ok: no, handle: nothing, fd_path: "", real: ""}
        end
        set ado_after to []
        try
            set ado_after to live_fd_names(path.list("/proc/self/fd"))
        catch error
            close_handle_quiet(ado_handle)
            give back {ok: no, handle: nothing, fd_path: "", real: ""}
        end
        set ado_fd to new_fd_for_target(ado_before, ado_after, ado_real)
        if ado_fd is "" then
            close_handle_quiet(ado_handle)
            give back {ok: no, handle: nothing, fd_path: "", real: ""}
        end
        set ado_fd_path to "/proc/self/fd/" + ado_fd
        if path_real_text(ado_fd_path) is not ado_real or same_file_safe_pst(ado_fd_path, ado_real) is no then
            close_handle_quiet(ado_handle)
            give back {ok: no, handle: nothing, fd_path: "", real: ""}
        end
        if path_real_text(ado_dir) is not ado_real then
            close_handle_quiet(ado_handle)
            give back {ok: no, handle: nothing, fd_path: "", real: ""}
        end
        give back {ok: yes, handle: ado_handle, fd_path: ado_fd_path, real: ado_real}
    end
    to anchored_child_path(acp_anchor, acp_leaf)
        if not is_record(acp_anchor) or acp_anchor.ok is not yes then
            give back ""
        end
        if not is_text(acp_leaf) or acp_leaf is "" or text.index_of(acp_leaf, "/") is not nothing then
            give back ""
        end
        give back acp_anchor.fd_path + "/" + acp_leaf
    end
    to path_parent_has_symlink(phs_path)
        if not is_text(phs_path) then
            give back no
        end
        set phs_index to 1
        set phs_size to length(phs_path)
        while phs_index < phs_size
            if text.slice(phs_path, phs_index, 1) is "/" then
                set phs_prefix to text.slice(phs_path, 0, phs_index)
                set phs_stat to checkpoint_lstat(phs_prefix)
                if phs_stat is not nothing then
                    if phs_stat.is_symlink is yes or phs_stat.kind is "symlink" then
                        give back yes
                    end
                end
            end
            set phs_index to phs_index + 1
        end
        give back no
    end
    to path_is_symlink_entry(pis_path)
        set pis_stat to checkpoint_lstat(pis_path)
        if pis_stat is nothing then
            give back no
        end
        if pis_stat.is_symlink is yes or pis_stat.kind is "symlink" then
            give back yes
        end
        give back no
    end
    to paths_alias_safe(pas_left, pas_right)
        if not is_text(pas_left) or not is_text(pas_right) then
            give back no
        end
        if text.trim(pas_left) is "" or text.trim(pas_right) is "" then
            give back no
        end
        if pas_left is pas_right then
            give back yes
        end
        if same_file_safe_pst(pas_left, pas_right) is yes then
            give back yes
        end
        set pas_left_norm to pas_left
        set pas_right_norm to pas_right
        try
            set pas_left_norm to to_text(path.resolve(pas_left))
        catch error
            set pas_left_norm to pas_left
        end
        try
            set pas_right_norm to to_text(path.resolve(pas_right))
        catch error
            set pas_right_norm to pas_right
        end
        if pas_left_norm is pas_right_norm and pas_left_norm is not "" then
            give back yes
        end
        set pas_left_real to path_real_text(pas_left)
        set pas_right_real to path_real_text(pas_right)
        if pas_left_real is not "" and pas_right_real is not "" and pas_left_real is pas_right_real then
            give back yes
        end
        give back no
    end
    to validate_io_paths(vio_options, vio_checkpoint)
        if not is_record(vio_options) then
            give back {ok: yes, message: ""}
        end
        set vio_log to record_field_value(vio_options, "log", nothing)
        set vio_entries to []
        if vio_checkpoint is yes then
            set vio_entries to push(vio_entries, {label: "--checkpoint", path: record_field_value(vio_options, "checkpoint", nothing)})
        end
        set vio_entries to push(vio_entries, {label: "--html", path: record_field_value(vio_options, "html", nothing)})
        set vio_entries to push(vio_entries, {label: "--out", path: record_field_value(vio_options, "out", nothing)})
        set vio_entries to push(vio_entries, {label: "--metrics", path: record_field_value(vio_options, "metrics", nothing)})
        for each vio_entry in vio_entries
            if is_not_blank(vio_entry.path) is yes and is_not_blank(vio_log) is yes then
                if paths_alias_safe(vio_log, vio_entry.path) is yes then
                    give back {ok: no, message: "refusing output " + vio_entry.label + " path that aliases the input log"}
                end
            end
        end
        set vio_i to 0
        while vio_i < length(vio_entries)
            set vio_j to vio_i + 1
            while vio_j < length(vio_entries)
                set vio_a to vio_entries[vio_i]
                set vio_b to vio_entries[vio_j]
                if is_not_blank(vio_a.path) is yes and is_not_blank(vio_b.path) is yes then
                    set vio_alias to paths_alias_safe(vio_a.path, vio_b.path)
                    if vio_alias is yes and not ((vio_a.label is "--html" and vio_b.label is "--out") or (vio_a.label is "--out" and vio_b.label is "--html")) then
                        give back {ok: no, message: "refusing " + vio_a.label + " and " + vio_b.label + " paths that alias each other"}
                    end
                end
                set vio_j to vio_j + 1
            end
            set vio_i to vio_i + 1
        end
        give back {ok: yes, message: ""}
    end
    // Safe bounded regular-file read: validates regular-file metadata, pins the
    // parent directory descriptor, opens through the pinned parent, reads via a
    // bounded line handle, and revalidates identity/size after reading.
    to safe_read_regular(srr_path, srr_limit, srr_anchor_parent)
        if path_text_safe(srr_path) is "" then
            give back {ok: no, text: "", lines: [], code: "invalid_path", message: "invalid path"}
        end
        if path_parent_has_symlink(srr_path) is yes then
            give back {ok: no, text: "", lines: [], code: "symlink", message: "path is a symbolic link"}
        end
        set srr_entry to checkpoint_lstat(srr_path)
        if srr_entry is nothing then
            if files.exists(srr_path) is no then
                give back {ok: no, text: "", lines: [], code: "missing", message: "not found"}
            end
            give back {ok: no, text: "", lines: [], code: "io", message: "cannot inspect path"}
        end
        if srr_entry.is_symlink is yes or srr_entry.kind is "symlink" then
            give back {ok: no, text: "", lines: [], code: "symlink", message: "path is a symbolic link"}
        end
        if not is_text(srr_entry.kind) or srr_entry.kind is not "file" then
            give back {ok: no, text: "", lines: [], code: "not_regular", message: "path is not a regular file"}
        end
        if not is_number(srr_entry.size) or srr_entry.size < 0 then
            give back {ok: no, text: "", lines: [], code: "not_regular", message: "path is not a regular file"}
        end
        if srr_entry.size > srr_limit then
            give back {ok: no, text: "", lines: [], code: "too_large", message: "file is too large"}
        end
        set srr_real to path_real_text(srr_path)
        if srr_real is "" or path_is_special_pseudo(srr_real) then
            give back {ok: no, text: "", lines: [], code: "not_regular", message: "path is not a regular file"}
        end
        set srr_real_meta to checkpoint_lstat(srr_real)
        if srr_real_meta is nothing or srr_real_meta.is_symlink is yes or srr_real_meta.kind is not "file" or not is_number(srr_real_meta.size) or srr_real_meta.size is not srr_entry.size then
            give back {ok: no, text: "", lines: [], code: "not_regular", message: "path is not a regular file"}
        end
        set srr_split to path_split_parent_leaf(srr_real)
        if srr_split.ok is no then
            give back {ok: no, text: "", lines: [], code: "not_regular", message: "path is not a regular file"}
        end
        set srr_anchor to anchor_directory_open(srr_split.parent)
        if srr_anchor.ok is no then
            give back {ok: no, text: "", lines: [], code: "io", message: "cannot anchor parent directory"}
        end
        // The anchored descriptor open already requires procfs, and every
        // later identity check also fails closed if /proc/self/fd is missing.
        set srr_open_path to srr_real
        if srr_anchor_parent is yes then
            set srr_open_path to anchored_child_path(srr_anchor, srr_split.leaf)
        end
        set srr_child_meta to checkpoint_lstat(srr_open_path)
        if srr_child_meta is nothing or srr_child_meta.is_symlink is yes or srr_child_meta.kind is not "file" then
            close_handle_quiet(srr_anchor.handle)
            give back {ok: no, text: "", lines: [], code: "not_regular", message: "path is not a regular file"}
        end
        if not is_number(srr_child_meta.size) or srr_child_meta.size > srr_limit then
            close_handle_quiet(srr_anchor.handle)
            give back {ok: no, text: "", lines: [], code: "too_large", message: "file is too large"}
        end
        if srr_child_meta.size is not srr_entry.size then
            close_handle_quiet(srr_anchor.handle)
            give back {ok: no, text: "", lines: [], code: "changed", message: "file changed while opening"}
        end
        if path_real_text(srr_open_path) is not srr_real or same_file_safe_pst(srr_open_path, srr_real) is no then
            close_handle_quiet(srr_anchor.handle)
            give back {ok: no, text: "", lines: [], code: "changed", message: "file changed while opening"}
        end
        set srr_fds_before to []
        try
            set srr_fds_before to live_fd_names(path.list("/proc/self/fd"))
        catch srr_proc_error
            close_handle_quiet(srr_anchor.handle)
            give back {ok: no, text: "", lines: [], code: "io", message: "cannot verify file identity"}
        end
        set srr_handle to nothing
        try
            set srr_handle to files.open_lines(srr_open_path)
        catch srr_open_error
            set srr_handle to nothing
        end
        if srr_handle is nothing then
            close_handle_quiet(srr_anchor.handle)
            give back {ok: no, text: "", lines: [], code: "io", message: "cannot open file"}
        end
        set srr_fds_after to []
        try
            set srr_fds_after to live_fd_names(path.list("/proc/self/fd"))
        catch srr_after_error
            close_handle_quiet(srr_handle)
            close_handle_quiet(srr_anchor.handle)
            give back {ok: no, text: "", lines: [], code: "io", message: "cannot verify file identity"}
        end
        set srr_open_fd to new_fd_for_target(srr_fds_before, srr_fds_after, srr_real)
        if srr_open_fd is "" then
            close_handle_quiet(srr_handle)
            close_handle_quiet(srr_anchor.handle)
            give back {ok: no, text: "", lines: [], code: "changed", message: "file changed while opening"}
        end
        set srr_fd_path to "/proc/self/fd/" + srr_open_fd
        if path_real_text(srr_fd_path) is not srr_real or same_file_safe_pst(srr_fd_path, srr_real) is no then
            close_handle_quiet(srr_handle)
            close_handle_quiet(srr_anchor.handle)
            give back {ok: no, text: "", lines: [], code: "changed", message: "file changed while opening"}
        end
        set srr_post_meta to checkpoint_lstat(srr_open_path)
        if srr_post_meta is nothing or srr_post_meta.is_symlink is yes or srr_post_meta.kind is not "file" then
            close_handle_quiet(srr_handle)
            close_handle_quiet(srr_anchor.handle)
            give back {ok: no, text: "", lines: [], code: "not_regular", message: "path is not a regular file"}
        end
        if not is_number(srr_post_meta.size) or srr_post_meta.size is not srr_entry.size then
            close_handle_quiet(srr_handle)
            close_handle_quiet(srr_anchor.handle)
            give back {ok: no, text: "", lines: [], code: "changed", message: "file changed while opening"}
        end
        set srr_lines to []
        set srr_bytes to 0
        set srr_failed to ""
        set srr_fail_code to ""
        set srr_keep to yes
        set srr_anchor_fd_path to srr_anchor.fd_path
        while srr_keep is yes
            // Validate identity initially, periodically during long reads, and
            // again once the byte/separator accounting reaches the recorded
            // size. That last check runs after the final line but before the
            // EOF call that closes the descriptor in files.next_line.
            if length(srr_lines) % 1024 is 0 or srr_bytes + length(srr_lines) >= srr_entry.size then
                set srr_now_meta to checkpoint_lstat(srr_open_path)
                set srr_now_real_meta to checkpoint_lstat(srr_real)
                set srr_now_path_meta to checkpoint_lstat(srr_path)
                if srr_now_meta is nothing or srr_now_real_meta is nothing or srr_now_path_meta is nothing or srr_now_meta.is_symlink is yes or srr_now_real_meta.is_symlink is yes or srr_now_path_meta.is_symlink is yes or srr_now_meta.kind is not "file" or srr_now_real_meta.kind is not "file" or srr_now_path_meta.kind is not "file" then
                    set srr_failed to "file changed while reading"
                    set srr_fail_code to "not_regular"
                    set srr_keep to no
                else if not is_number(srr_now_meta.size) or not is_number(srr_now_real_meta.size) or not is_number(srr_now_path_meta.size) or srr_now_meta.size is not srr_entry.size or srr_now_real_meta.size is not srr_entry.size or srr_now_path_meta.size is not srr_entry.size then
                    set srr_failed to "file changed while reading"
                    set srr_fail_code to "changed"
                    set srr_keep to no
                else if path_real_text(srr_path) is not srr_real or same_file_safe_pst(srr_path, srr_real) is no or path_real_text(srr_open_path) is not srr_real or same_file_safe_pst(srr_open_path, srr_real) is no or path_real_text(srr_fd_path) is not srr_real or same_file_safe_pst(srr_fd_path, srr_real) is no or path_real_text(srr_anchor_fd_path) is not srr_anchor.real or same_file_safe_pst(srr_anchor_fd_path, srr_anchor.real) is no then
                    set srr_failed to "file changed while reading"
                    set srr_fail_code to "changed"
                    set srr_keep to no
                end
            end
            if srr_keep is yes then
                set srr_line to nothing
                try
                    set srr_line to files.next_line(srr_handle)
                catch error of Error srr_problem
                    set srr_failed to "cannot read line"
                    set srr_fail_code to "io"
                    set srr_keep to no
                end
            end
            if srr_failed is "" then
                if srr_line is nothing then
                    set srr_keep to no
                else if not is_text(srr_line) then
                    set srr_failed to "file is not valid text"
                    set srr_fail_code to "io"
                    set srr_keep to no
                else if length(srr_lines) >= MAX_LOG_LINES then
                    set srr_failed to "file has too many lines"
                    set srr_fail_code to "too_large"
                    set srr_keep to no
                else
                    set srr_line_bytes to length(bytes.from_text(srr_line))
                    // Count one separator byte per line as well as content so
                    // empty lines cannot amplify past the byte budget.
                    set srr_projected to srr_bytes + srr_line_bytes + length(srr_lines) + 1
                    if srr_projected > srr_limit + 1 then
                        set srr_failed to "file is too large"
                        set srr_fail_code to "too_large"
                        set srr_keep to no
                    else
                        set srr_bytes to srr_bytes + srr_line_bytes
                        set srr_lines to push(srr_lines, srr_line)
                    end
                end
            end
        end
        if srr_failed is not "" then
            close_handle_quiet(srr_handle)
            close_handle_quiet(srr_anchor.handle)
            if srr_fail_code is "too_large" then
                give back {ok: no, text: "", lines: [], code: "too_large", message: srr_failed}
            end
            if srr_fail_code is "changed" or srr_fail_code is "not_regular" then
                give back {ok: no, text: "", lines: [], code: srr_fail_code, message: srr_failed}
            end
            give back {ok: no, text: "", lines: [], code: "io", message: srr_failed}
        end
        set srr_final_meta to checkpoint_lstat(srr_real)
        set srr_path_meta to checkpoint_lstat(srr_path)
        if srr_final_meta is nothing or srr_final_meta.is_symlink is yes or srr_final_meta.kind is not "file" or not is_number(srr_final_meta.size) or srr_final_meta.size is not srr_entry.size then
            close_handle_quiet(srr_handle)
            close_handle_quiet(srr_anchor.handle)
            give back {ok: no, text: "", lines: [], code: "changed", message: "file changed while reading"}
        end
        if srr_path_meta is nothing or srr_path_meta.is_symlink is yes or srr_path_meta.kind is not "file" or not is_number(srr_path_meta.size) or srr_path_meta.size is not srr_entry.size then
            close_handle_quiet(srr_handle)
            close_handle_quiet(srr_anchor.handle)
            give back {ok: no, text: "", lines: [], code: "changed", message: "file changed while reading"}
        end
        if path_real_text(srr_path) is not srr_real or same_file_safe_pst(srr_path, srr_real) is no or path_real_text(srr_open_path) is not srr_real or same_file_safe_pst(srr_open_path, srr_real) is no or path_real_text(srr_anchor_fd_path) is not srr_anchor.real or same_file_safe_pst(srr_anchor_fd_path, srr_anchor.real) is no then
            close_handle_quiet(srr_handle)
            close_handle_quiet(srr_anchor.handle)
            give back {ok: no, text: "", lines: [], code: "changed", message: "file changed while reading"}
        end
        close_handle_quiet(srr_handle)
        close_handle_quiet(srr_anchor.handle)
        set srr_count to length(srr_lines)
        set srr_size to srr_entry.size
        set srr_seps to srr_size - srr_bytes
        set srr_text to ""
        if srr_count > 0 then
            set srr_text to text.join(srr_lines, "\n")
            if srr_seps >= srr_count then
                set srr_text to srr_text + "\n"
            end
        end
        if length(bytes.from_text(srr_text)) > srr_limit then
            give back {ok: no, text: "", lines: [], code: "too_large", message: "file is too large"}
        end
        give back {ok: yes, text: srr_text, lines: srr_lines, code: "", message: ""}
    end
    to write_text_atomic_limited(wta_path, wta_text, wta_label, wta_limit, wta_tag)
        set wta_safe to sanitize_display(wta_path, 240)
        if is_blank(wta_path) is yes then
            give back {ok: no, message: "cannot write " + wta_label + ": no path given"}
        end
        if path_text_safe(wta_path) is "" then
            give back {ok: no, message: "cannot write " + wta_label + wta_safe + ": invalid path"}
        end
        if not is_text(wta_text) then
            set wta_text to ""
        end
        set wta_text_size to length(bytes.from_text(wta_text))
        if wta_text_size > wta_limit then
            give back {ok: no, message: "cannot write " + wta_label + wta_safe + ": " + wta_tag + " is too large"}
        end
        if path_parent_has_symlink(wta_path) is yes or path_is_symlink_entry(wta_path) is yes then
            give back {ok: no, message: "cannot write " + wta_label + wta_safe + ": path is a symbolic link"}
        end
        if files.exists(wta_path) is yes then
            set wta_target_stat to checkpoint_lstat(wta_path)
            if wta_target_stat is nothing then
                give back {ok: no, message: "cannot write " + wta_label + wta_safe + ": cannot inspect path"}
            end
            if wta_target_stat.is_symlink is yes or wta_target_stat.kind is "symlink" then
                give back {ok: no, message: "cannot write " + wta_label + wta_safe + ": path is a symbolic link"}
            end
            if not is_text(wta_target_stat.kind) or wta_target_stat.kind is not "file" then
                give back {ok: no, message: "cannot write " + wta_label + wta_safe + ": path is not a regular file"}
            end
        end
        set wta_split to path_split_parent_leaf(wta_path)
        if wta_split.ok is no then
            give back {ok: no, message: "cannot write " + wta_label + wta_safe + ": invalid path"}
        end
        set wta_anchor to anchor_directory_open(wta_split.parent)
        if wta_anchor.ok is no then
            give back {ok: no, message: "cannot write " + wta_label + wta_safe + ": cannot anchor parent directory"}
        end
        set wta_target to anchored_child_path(wta_anchor, wta_split.leaf)
        if files.exists(wta_target) is yes then
            set wta_anchored_stat to checkpoint_lstat(wta_target)
            if wta_anchored_stat is nothing or wta_anchored_stat.is_symlink is yes or wta_anchored_stat.kind is not "file" then
                close_handle_quiet(wta_anchor.handle)
                give back {ok: no, message: "cannot write " + wta_label + wta_safe + ": path is not a regular file"}
            end
            // Refuse to replace a read-only target instead of copying its
            // mode (which could also copy executable or setuid bits) onto the
            // temporary file. An empty append only checks write permission.
            set wta_writable to no
            try
                files.append(wta_target, "")
                set wta_writable to yes
            catch error of Error wta_perm_problem
                set wta_writable to no
            end
            if wta_writable is no then
                close_handle_quiet(wta_anchor.handle)
                give back {ok: no, message: "cannot write " + wta_label + wta_safe + ": path is not writable"}
            end
        end
        if files.exists(wta_path) is yes or files.exists(wta_target) is yes then
            if path_real_text(wta_path) is not path_real_text(wta_target) or same_file_safe_pst(wta_path, wta_target) is no then
                close_handle_quiet(wta_anchor.handle)
                give back {ok: no, message: "cannot write " + wta_label + wta_safe + ": path changed while opening"}
            end
        end
        set wta_temp to ""
        set wta_attempt to 0
        set wta_last_problem to ""
        while wta_attempt < 8 and wta_temp is ""
            set wta_now to time.now()
            set wta_candidate_name to wta_split.leaf + ".tmp-" + to_text(wta_now.seconds) + "-" + to_text(wta_now.nanoseconds) + "-" + to_text(math.floor(random() * 1000000000))
            set wta_candidate to anchored_child_path(wta_anchor, wta_candidate_name)
            set wta_created to no
            try
                // create_exclusive writes the complete payload atomically with
                // respect to other creators; no path-based rewrite or mode copy
                // is performed on the staged file.
                set wta_created to files.create_exclusive(wta_candidate, wta_text)
            catch error of Error wta_problem
                set wta_created to no
                set wta_last_problem to wta_problem.message
            end
            if wta_created is yes then
                set wta_reserved_ok to yes
                set wta_reserved_stat to checkpoint_lstat(wta_candidate)
                if wta_reserved_stat is nothing or wta_reserved_stat.is_symlink is yes or wta_reserved_stat.kind is not "file" or not is_number(wta_reserved_stat.size) or wta_reserved_stat.size is not wta_text_size then
                    set wta_reserved_ok to no
                    set wta_last_problem to "temporary file verification failed"
                end
                if wta_reserved_ok is yes then
                    set wta_readback to nothing
                    try
                        set wta_readback to files.read(wta_candidate)
                    catch error of Error wta_read_problem
                        set wta_reserved_ok to no
                        set wta_last_problem to wta_read_problem.message
                    end
                    if wta_reserved_ok is yes and wta_readback is not wta_text then
                        set wta_reserved_ok to no
                        set wta_last_problem to "temporary file content mismatch"
                    end
                end
                if wta_reserved_ok is yes then
                    set wta_temp to wta_candidate
                else
                    checkpoint_delete_quiet(wta_candidate)
                end
            end
            set wta_attempt to wta_attempt + 1
        end
        if wta_temp is "" then
            close_handle_quiet(wta_anchor.handle)
            if wta_last_problem is not "" then
                give back {ok: no, message: "cannot write " + wta_label + wta_safe + ": " + sanitize_display(wta_last_problem, 240)}
            end
            give back {ok: no, message: "cannot write " + wta_label + wta_safe + ": cannot create a private temporary file"}
        end
        if path_parent_has_symlink(wta_path) is yes or path_is_symlink_entry(wta_path) is yes then
            checkpoint_delete_quiet(wta_temp)
            close_handle_quiet(wta_anchor.handle)
            give back {ok: no, message: "cannot write " + wta_label + wta_safe + ": path is a symbolic link"}
        end
        if files.exists(wta_path) is yes or files.exists(wta_target) is yes then
            if path_real_text(wta_path) is not path_real_text(wta_target) or same_file_safe_pst(wta_path, wta_target) is no then
                checkpoint_delete_quiet(wta_temp)
                close_handle_quiet(wta_anchor.handle)
                give back {ok: no, message: "cannot write " + wta_label + wta_safe + ": path changed while writing"}
            end
        end
        if files.exists(wta_target) is yes then
            set wta_pre_rename to checkpoint_lstat(wta_target)
            if wta_pre_rename is nothing or wta_pre_rename.is_symlink is yes or wta_pre_rename.kind is not "file" then
                checkpoint_delete_quiet(wta_temp)
                close_handle_quiet(wta_anchor.handle)
                give back {ok: no, message: "cannot write " + wta_label + wta_safe + ": path is not a regular file"}
            end
        end
        try
            files.rename(wta_temp, wta_target)
        catch error of Error wta_rename_problem
            checkpoint_delete_quiet(wta_temp)
            close_handle_quiet(wta_anchor.handle)
            give back {ok: no, message: "cannot write " + wta_label + wta_safe + ": " + sanitize_display(wta_rename_problem.message, 240)}
        end
        set wta_post_rename to checkpoint_lstat(wta_target)
        set wta_post_path to checkpoint_lstat(wta_path)
        if wta_post_rename is nothing or wta_post_rename.is_symlink is yes or wta_post_rename.kind is not "file" or not is_number(wta_post_rename.size) or wta_post_rename.size is not wta_text_size or wta_post_path is nothing or wta_post_path.is_symlink is yes or wta_post_path.kind is not "file" or not is_number(wta_post_path.size) or wta_post_path.size is not wta_text_size or path_real_text(wta_path) is not path_real_text(wta_target) or same_file_safe_pst(wta_path, wta_target) is no then
            close_handle_quiet(wta_anchor.handle)
            give back {ok: no, message: "cannot write " + wta_label + wta_safe + ": path changed while writing"}
        end
        close_handle_quiet(wta_anchor.handle)
        give back {ok: yes, message: ""}
    end
    to write_text_atomic(wta_path, wta_text, wta_label)
        give back write_text_atomic_limited(wta_path, wta_text, wta_label, MAX_LOG_BYTES, "output")
    end
    to write_metrics(wmt_path, wmt_stats, wmt_extra)
        if is_record(wmt_extra) then
            set wmt_log to record_field_value(wmt_extra, "log_path", nothing)
            if wmt_log is nothing then
                set wmt_log to record_field_value(wmt_extra, "log", nothing)
            end
            if paths_alias_safe(wmt_path, wmt_log) is yes then
                give back {ok: no, message: "refusing metrics output path that aliases the input log"}
            end
        end
        set wmt_text to render_prometheus(wmt_stats, wmt_extra)
        give back write_text_atomic(wmt_path, wmt_text, "metrics ")
    end
    // ---- plain text and HTML dashboards ------------------------------------
    to bounded_lines_add(bla_lines, bla_used, bla_line, bla_limit)
        set bla_text to to_text(bla_line)
        set bla_size to length(bytes.from_text(bla_text))
        set bla_extra to 0
        if is_list(bla_lines) and length(bla_lines) > 0 then
            set bla_extra to 1
        end
        if bla_used + bla_extra + bla_size > bla_limit then
            give back {added: no, lines: bla_lines, used: bla_used}
        end
        give back {added: yes, lines: push(bla_lines, bla_text), used: bla_used + bla_extra + bla_size}
    end
    to render_report(rrp_stats, rrp_options)
        set rrp_stats to stats_normalize(rrp_stats)
        set rrp_limit to DEFAULT_LIMIT
        if is_record(rrp_options) then
            set rrp_limit to number_or(rrp_options.limit, DEFAULT_LIMIT)
        end
        if is_finite_number(rrp_limit) is no then
            set rrp_limit to DEFAULT_LIMIT
        else if rrp_limit < 1 then
            set rrp_limit to DEFAULT_LIMIT
        end
        set rrp_limit to smaller(math.floor(rrp_limit), 10000)
        set rrp_lines to []
        set rrp_used to 0
        set rrp_truncated to no
        set rrp_added to bounded_lines_add(rrp_lines, rrp_used, "GOACCESS  " + APP_NAME + " " + APP_VERSION, MAX_REPORT_BYTES)
        set rrp_lines to rrp_added.lines
        set rrp_used to rrp_added.used
        set rrp_added to bounded_lines_add(rrp_lines, rrp_used, "Generated " + sanitize_display(rrp_stats.generated_at, 64), MAX_REPORT_BYTES)
        set rrp_lines to rrp_added.lines
        set rrp_used to rrp_added.used
        set rrp_added to bounded_lines_add(rrp_lines, rrp_used, "Requests " + to_text(rrp_stats.total) + "  Valid " + to_text(rrp_stats.valid) + "  Invalid " + to_text(rrp_stats.invalid), MAX_REPORT_BYTES)
        set rrp_lines to rrp_added.lines
        set rrp_used to rrp_added.used
        set rrp_added to bounded_lines_add(rrp_lines, rrp_used, "Unique visitors " + to_text(rrp_stats.unique_visitors) + "  Files " + to_text(rrp_stats.unique_files) + "  Static " + to_text(rrp_stats.unique_static_files) + "  404s " + to_text(rrp_stats.unique_404), MAX_REPORT_BYTES)
        set rrp_lines to rrp_added.lines
        set rrp_used to rrp_added.used
        set rrp_added to bounded_lines_add(rrp_lines, rrp_used, "Referrers " + to_text(rrp_stats.unique_referrers) + "  User agents " + to_text(rrp_stats.unique_user_agents) + "  Hosts " + to_text(rrp_stats.unique_hosts), MAX_REPORT_BYTES)
        set rrp_lines to rrp_added.lines
        set rrp_used to rrp_added.used
        set rrp_added to bounded_lines_add(rrp_lines, rrp_used, "Bandwidth " + format_bytes(rrp_stats.bandwidth) + "  Range " + sanitize_display(rrp_stats.first_date, 32) + " to " + sanitize_display(rrp_stats.last_date, 32), MAX_REPORT_BYTES)
        set rrp_lines to rrp_added.lines
        set rrp_used to rrp_added.used
        if rrp_truncated is no then
            for each rrp_panel in PANEL_ORDER
                if rrp_truncated is no then
                    set rrp_rows to sort_panel(panel_rows(rrp_stats, rrp_panel), "hits", yes)
                    set rrp_added to bounded_lines_add(rrp_lines, rrp_used, "", MAX_REPORT_BYTES)
                    set rrp_lines to rrp_added.lines
                    set rrp_used to rrp_added.used
                    set rrp_added to bounded_lines_add(rrp_lines, rrp_used, panel_title(rrp_panel), MAX_REPORT_BYTES)
                    set rrp_lines to rrp_added.lines
                    set rrp_used to rrp_added.used
                    set rrp_added to bounded_lines_add(rrp_lines, rrp_used, "  " + fit("LABEL", 42) + " " + fit_right("HITS", 8) + " " + fit_right("VISITORS", 10) + " " + fit_right("BANDWIDTH", 12), MAX_REPORT_BYTES)
                    set rrp_lines to rrp_added.lines
                    set rrp_used to rrp_added.used
                    if length(rrp_rows) is 0 then
                        set rrp_added to bounded_lines_add(rrp_lines, rrp_used, "  (no data)", MAX_REPORT_BYTES)
                        set rrp_lines to rrp_added.lines
                        set rrp_used to rrp_added.used
                        if rrp_added.added is no then
                            set rrp_truncated to yes
                        end
                    else
                        set rrp_last to smaller(rrp_limit - 1, length(rrp_rows) - 1)
                        for each rrp_index from 0 to rrp_last
                            set rrp_added to bounded_lines_add(rrp_lines, rrp_used, panel_line(rrp_rows[rrp_index], no), MAX_REPORT_BYTES)
                            set rrp_lines to rrp_added.lines
                            set rrp_used to rrp_added.used
                            if rrp_added.added is no then
                                set rrp_truncated to yes
                                break
                            end
                        end
                    end
                end
            end
        end
        if length(rrp_stats.errors) > 0 and rrp_truncated is no then
            set rrp_added to bounded_lines_add(rrp_lines, rrp_used, "", MAX_REPORT_BYTES)
            set rrp_lines to rrp_added.lines
            set rrp_used to rrp_added.used
            set rrp_added to bounded_lines_add(rrp_lines, rrp_used, "Parse warnings:", MAX_REPORT_BYTES)
            set rrp_lines to rrp_added.lines
            set rrp_used to rrp_added.used
            set rrp_error_limit to smaller(9, length(rrp_stats.errors) - 1)
            for each rrp_error_index from 0 to rrp_error_limit
                if rrp_truncated is no then
                    set rrp_added to bounded_lines_add(rrp_lines, rrp_used, "  - " + sanitize_display(rrp_stats.errors[rrp_error_index], 160), MAX_REPORT_BYTES)
                    set rrp_lines to rrp_added.lines
                    set rrp_used to rrp_added.used
                    if rrp_added.added is no then
                        set rrp_truncated to yes
                    end
                end
            end
        end
        if rrp_truncated is yes then
            set rrp_marker to "... output truncated ..."
            set rrp_marker_size to length(bytes.from_text(rrp_marker))
            // Always make room for the truncation marker instead of silently
            // dropping it when the report budget is already exhausted.
            while length(rrp_lines) > 0 and rrp_used + 1 + rrp_marker_size > MAX_REPORT_BYTES
                set rrp_last_index to length(rrp_lines) - 1
                set rrp_last_text to rrp_lines[rrp_last_index]
                set rrp_lines to take(rrp_lines, rrp_last_index)
                if length(rrp_lines) > 0 then
                    set rrp_used to rrp_used - length(bytes.from_text(rrp_last_text)) - 1
                else
                    set rrp_used to 0
                end
            end
            set rrp_added to bounded_lines_add(rrp_lines, rrp_used, rrp_marker, MAX_REPORT_BYTES)
            set rrp_lines to rrp_added.lines
        end
        give back text.join(rrp_lines, "\n")
    end
    to html_escape(hte_value)
        set hte_text to sanitize_display(hte_value, 4096)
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
    to render_panel_minimal()
        give back "<section class=\"panel\"><p class=\"empty\">No data.</p></section>"
    end
    to render_panel_body(rph_stats, rph_panel, rph_limit, rph_budget)
        if rph_budget < 600 then
            if rph_budget >= 65 then
                give back render_panel_minimal()
            end
            give back ""
        end
        set rph_safe_limit to rph_limit
        if is_finite_number(rph_safe_limit) is no then
            set rph_safe_limit to DEFAULT_LIMIT
        end
        set rph_safe_limit to math.floor(rph_safe_limit)
        if rph_safe_limit < 0 then
            set rph_safe_limit to 0
        end
        if rph_safe_limit > 10000 then
            set rph_safe_limit to 10000
        end
        set rph_rows to sort_panel(panel_rows(rph_stats, rph_panel), "hits", yes)
        set rph_max to panel_max_hits(rph_rows)
        set rph_prefix to ["<section class=\"panel\">", "<h2>" + html_escape(panel_title(rph_panel)) + "</h2>"]
        set rph_closing to ["</section>"]
        set rph_row_lines to []
        if length(rph_rows) is 0 then
            set rph_prefix to push(rph_prefix, "<p class=\"empty\">No data.</p>")
        else
            set rph_prefix to push(rph_prefix, "<table>")
            set rph_prefix to push(rph_prefix, "<thead><tr><th>Label</th><th class=\"num\">Hits</th><th class=\"num\">Visitors</th><th class=\"num\">Bandwidth</th><th>Share</th></tr></thead>")
            set rph_prefix to push(rph_prefix, "<tbody>")
            set rph_closing to ["</tbody>", "</table>", "</section>"]
            set rph_last to smaller(rph_safe_limit, length(rph_rows))
            set rph_index to 0
            while rph_index < rph_last
                set rph_row to rph_rows[rph_index]
                set rph_pct to 0
                if rph_max > 0 then
                    set rph_pct to math.round(rph_row.hits * 100 / rph_max)
                end
                set rph_row_html to "<tr><td class=\"label\">" + html_escape(rph_row.label) + "</td><td class=\"num\">" + to_text(rph_row.hits) + "</td><td class=\"num\">" + to_text(rph_row.visitors) + "</td><td class=\"num\">" + html_escape(format_bytes(rph_row.bandwidth)) + "</td><td><span class=\"bar\" style=\"width:" + to_text(rph_pct) + "%\"></span></td></tr>"
                set rph_row_lines to push(rph_row_lines, rph_row_html)
                set rph_index to rph_index + 1
            end
        end
        set rph_marker to "<tr><td class=\"label\" colspan=\"5\">Output truncated.</td></tr>"
        set rph_prefix_size to 0
        set rph_prefix_count to 0
        for each rph_line in rph_prefix
            if rph_prefix_count > 0 then
                set rph_prefix_size to rph_prefix_size + 1
            end
            set rph_prefix_size to rph_prefix_size + length(bytes.from_text(rph_line))
            set rph_prefix_count to rph_prefix_count + 1
        end
        set rph_close_size to 0
        for each rph_line in rph_closing
            set rph_close_size to rph_close_size + 1 + length(bytes.from_text(rph_line))
        end
        set rph_total_size to rph_prefix_size + rph_close_size
        for each rph_line in rph_row_lines
            set rph_total_size to rph_total_size + 1 + length(bytes.from_text(rph_line))
        end
        set rph_lines to rph_prefix
        set rph_used to rph_prefix_size
        set rph_truncated to no
        if rph_total_size <= rph_budget then
            for each rph_line in rph_row_lines
                set rph_lines to push(rph_lines, rph_line)
                set rph_used to rph_used + 1 + length(bytes.from_text(rph_line))
            end
        else
            set rph_marker_reserve to 1 + length(bytes.from_text(rph_marker))
            set rph_index to 0
            while rph_index < length(rph_row_lines)
                set rph_row_html to rph_row_lines[rph_index]
                set rph_candidate to rph_used + 1 + length(bytes.from_text(rph_row_html))
                if rph_candidate + rph_close_size + rph_marker_reserve <= rph_budget then
                    set rph_lines to push(rph_lines, rph_row_html)
                    set rph_used to rph_candidate
                    set rph_index to rph_index + 1
                else
                    set rph_truncated to yes
                    break
                end
            end
            if rph_truncated is yes then
                while length(rph_lines) > length(rph_prefix) and rph_used + rph_close_size + rph_marker_reserve > rph_budget
                    set rph_last_index to length(rph_lines) - 1
                    set rph_last_line to rph_lines[rph_last_index]
                    set rph_lines to take(rph_lines, rph_last_index)
                    set rph_used to rph_used - 1 - length(bytes.from_text(rph_last_line))
                end
                if rph_used + rph_close_size + rph_marker_reserve <= rph_budget then
                    set rph_lines to push(rph_lines, rph_marker)
                    set rph_used to rph_used + 1 + length(bytes.from_text(rph_marker))
                end
            end
        end
        for each rph_line in rph_closing
            set rph_lines to push(rph_lines, rph_line)
            set rph_used to rph_used + 1 + length(bytes.from_text(rph_line))
        end
        if rph_used > rph_budget then
            if rph_truncated is yes and rph_budget >= 65 then
                give back render_panel_minimal()
            end
            if rph_budget >= 65 then
                give back render_panel_minimal()
            end
            give back ""
        end
        give back text.join(rph_lines, "\n")
    end
    to render_panel_html_bounded(rph_stats, rph_panel, rph_limit, rph_budget)
        give back render_panel_body(stats_normalize(rph_stats), rph_panel, rph_limit, rph_budget)
    end
    to render_panel_html(rph_stats, rph_panel, rph_limit)
        give back render_panel_html_bounded(rph_stats, rph_panel, rph_limit, MAX_PANEL_HTML_BYTES)
    end
    to render_html(rht_stats, rht_options)
        set rht_stats to stats_normalize(rht_stats)
        set rht_limit to DEFAULT_LIMIT
        set rht_interval to 0
        if is_record(rht_options) then
            set rht_limit to number_or(rht_options.limit, DEFAULT_LIMIT)
            set rht_interval to number_or(rht_options.interval, 0)
        end
        if is_finite_number(rht_limit) is no then
            set rht_limit to DEFAULT_LIMIT
        else if rht_limit < 1 then
            set rht_limit to DEFAULT_LIMIT
        end
        set rht_limit to smaller(math.floor(rht_limit), 10000)
        if is_finite_number(rht_interval) is no then
            set rht_interval to 0
        else if rht_interval < 0 then
            set rht_interval to 0
        end
        if rht_interval > 86400 then
            set rht_interval to 86400
        end
        set rht_lines to []
        set rht_used to 0
        set rht_truncated to no
        set rht_body_limit to MAX_HTML_BYTES - 2048
        set rht_marker to "<section class=\"panel\"><p class=\"empty\">Output truncated.</p></section>"
        set rht_marker_reserve to 1 + length(bytes.from_text(rht_marker))
        set rht_content_limit to rht_body_limit - rht_marker_reserve
        set rht_add to bounded_lines_add(rht_lines, rht_used, "<!DOCTYPE html>", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        set rht_add to bounded_lines_add(rht_lines, rht_used, "<html lang=\"en\"><head><meta charset=\"utf-8\">", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        if rht_interval > 0 then
            set rht_add to bounded_lines_add(rht_lines, rht_used, "<meta http-equiv=\"refresh\" content=\"" + to_text(math.floor(rht_interval)) + "\">", rht_body_limit)
            set rht_lines to rht_add.lines
            set rht_used to rht_add.used
        end
        set rht_add to bounded_lines_add(rht_lines, rht_used, "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        set rht_add to bounded_lines_add(rht_lines, rht_used, "<title>" + APP_NAME + " dashboard</title>", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        set rht_add to bounded_lines_add(rht_lines, rht_used, "<style>", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        set rht_add to bounded_lines_add(rht_lines, rht_used, ":root{color-scheme:dark}*{box-sizing:border-box}body{margin:0;padding:24px;background:#0f1419;color:#e6edf3;font:14px/1.5 ui-monospace,Menlo,Consolas,monospace}h1{font-size:22px;margin:0 0 4px}h2{font-size:15px;margin:0 0 12px;color:#79c0ff}.meta{color:#8b949e;margin-bottom:18px}.cards{display:flex;flex-wrap:wrap;gap:12px;margin-bottom:22px}.card{background:#161b22;border:1px solid #30363d;border-radius:8px;padding:10px 16px;min-width:150px}.card b{display:block;font-size:20px;color:#f0f6fc}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(420px,1fr));gap:18px}.panel{background:#161b22;border:1px solid #30363d;border-radius:8px;padding:14px;overflow:auto}table{width:100%;border-collapse:collapse}th,td{text-align:left;padding:5px 8px;border-bottom:1px solid #21262d;white-space:nowrap}.num{text-align:right}th{color:#8b949e;font-weight:600}.label{max-width:320px;overflow:hidden;text-overflow:ellipsis}.bar{display:block;height:8px;min-width:2px;background:linear-gradient(90deg,#1f6feb,#3fb950);border-radius:4px}.empty{color:#8b949e}</style>", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        set rht_add to bounded_lines_add(rht_lines, rht_used, "</head><body>", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        set rht_add to bounded_lines_add(rht_lines, rht_used, "<h1>" + APP_NAME + " dashboard</h1>", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        set rht_add to bounded_lines_add(rht_lines, rht_used, "<div class=\"meta\">Generated " + html_escape(rht_stats.generated_at) + " &middot; " + html_escape(rht_stats.first_date) + " to " + html_escape(rht_stats.last_date) + "</div>", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        set rht_add to bounded_lines_add(rht_lines, rht_used, "<div class=\"cards\">", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        set rht_add to bounded_lines_add(rht_lines, rht_used, "<div class=\"card\">Requests<b>" + to_text(rht_stats.total) + "</b></div>", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        set rht_add to bounded_lines_add(rht_lines, rht_used, "<div class=\"card\">Valid<b>" + to_text(rht_stats.valid) + "</b></div>", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        set rht_add to bounded_lines_add(rht_lines, rht_used, "<div class=\"card\">Invalid<b>" + to_text(rht_stats.invalid) + "</b></div>", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        set rht_add to bounded_lines_add(rht_lines, rht_used, "<div class=\"card\">Visitors<b>" + to_text(rht_stats.unique_visitors) + "</b></div>", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        set rht_add to bounded_lines_add(rht_lines, rht_used, "<div class=\"card\">Files<b>" + to_text(rht_stats.unique_files) + "</b></div>", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        set rht_add to bounded_lines_add(rht_lines, rht_used, "<div class=\"card\">404s<b>" + to_text(rht_stats.unique_404) + "</b></div>", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        set rht_add to bounded_lines_add(rht_lines, rht_used, "<div class=\"card\">Bandwidth<b>" + html_escape(format_bytes(rht_stats.bandwidth)) + "</b></div>", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        set rht_add to bounded_lines_add(rht_lines, rht_used, "</div>", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        set rht_add to bounded_lines_add(rht_lines, rht_used, "<div class=\"grid\">", rht_body_limit)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        for each rht_panel in PANEL_ORDER
            if rht_truncated is no then
                set rht_remaining to rht_content_limit - rht_used - 1
                if rht_remaining < 600 then
                    set rht_truncated to yes
                else
                    set rht_panel_budget to smaller(MAX_PANEL_HTML_BYTES, rht_remaining)
                    set rht_panel_html to render_panel_body(rht_stats, rht_panel, rht_limit, rht_panel_budget)
                    set rht_add to bounded_lines_add(rht_lines, rht_used, rht_panel_html, rht_content_limit)
                    if rht_add.added is yes then
                        set rht_lines to rht_add.lines
                        set rht_used to rht_add.used
                    else
                        set rht_truncated to yes
                    end
                end
            end
        end
        if rht_truncated is yes then
            set rht_add to bounded_lines_add(rht_lines, rht_used, rht_marker, rht_body_limit)
            if rht_add.added is no then
                while length(rht_lines) > 0 and rht_add.added is no
                    set rht_last_index to length(rht_lines) - 1
                    set rht_last_line to rht_lines[rht_last_index]
                    set rht_lines to take(rht_lines, rht_last_index)
                    if length(rht_lines) > 0 then
                        set rht_used to rht_used - 1 - length(bytes.from_text(rht_last_line))
                    else
                        set rht_used to 0
                    end
                    set rht_add to bounded_lines_add(rht_lines, rht_used, rht_marker, rht_body_limit)
                end
            end
            if rht_add.added is yes then
                set rht_lines to rht_add.lines
                set rht_used to rht_add.used
            end
        end
        set rht_add to bounded_lines_add(rht_lines, rht_used, "</div>", MAX_HTML_BYTES)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        if length(rht_stats.errors) > 0 and rht_truncated is no then
            set rht_warn_limit to rht_body_limit - 40
            set rht_add to bounded_lines_add(rht_lines, rht_used, "<section class=\"panel\"><h2>Parse warnings</h2><ul>", rht_warn_limit)
            if rht_add.added is yes then
                set rht_lines to rht_add.lines
                set rht_used to rht_add.used
                set rht_error_limit to smaller(9, length(rht_stats.errors) - 1)
                for each rht_error_index from 0 to rht_error_limit
                    set rht_add to bounded_lines_add(rht_lines, rht_used, "<li>" + html_escape(rht_stats.errors[rht_error_index]) + "</li>", rht_warn_limit)
                    if rht_add.added is yes then
                        set rht_lines to rht_add.lines
                        set rht_used to rht_add.used
                    end
                end
                set rht_add to bounded_lines_add(rht_lines, rht_used, "</ul></section>", rht_body_limit)
                set rht_lines to rht_add.lines
                set rht_used to rht_add.used
            end
        end
        set rht_add to bounded_lines_add(rht_lines, rht_used, "</body></html>", MAX_HTML_BYTES)
        set rht_lines to rht_add.lines
        set rht_used to rht_add.used
        if rht_used > MAX_HTML_BYTES then
            give back "<!DOCTYPE html>\n<html lang=\"en\"><head><meta charset=\"utf-8\"><title>" + APP_NAME + " dashboard</title></head><body><p>Output truncated.</p></body></html>"
        end
        give back text.join(rht_lines, "\n")
    end
    to has_option_operand(hoo_arguments, hoo_index)
        if not is_list(hoo_arguments) then
            give back no
        end
        if hoo_index + 1 >= length(hoo_arguments) then
            give back no
        end
        set hoo_next to hoo_arguments[hoo_index + 1]
        if is_text(hoo_next) then
            if text.starts_with(hoo_next, "--") then
                give back no
            end
        end
        give back yes
    end
    to parse_cli_number(pcn_raw, pcn_low, pcn_high, pcn_whole)
        if not is_finite_number(pcn_low) then
            give back {ok: no, value: 0}
        end
        if not is_finite_number(pcn_high) then
            give back {ok: no, value: 0}
        end
        if pcn_low > pcn_high then
            give back {ok: no, value: 0}
        end
        if not is_text(pcn_raw) then
            give back {ok: no, value: 0}
        end
        if not regex.is_match(pcn_raw, "^[+-]?[0-9]+(\\.[0-9]+)?$") then
            give back {ok: no, value: 0}
        end
        set pcn_value to number_or(pcn_raw, nothing)
        if pcn_value is nothing or is_finite_number(pcn_value) is no then
            give back {ok: no, value: 0}
        end
        if pcn_whole is yes then
            if math.floor(pcn_value) is not pcn_value then
                give back {ok: no, value: 0}
            end
        end
        if pcn_value < pcn_low or pcn_value > pcn_high then
            give back {ok: no, value: 0}
        end
        give back {ok: yes, value: pcn_value}
    end
    to parse_args(par_arguments)
        set par_options to {log: nothing, html: nothing, out: nothing, checkpoint: nothing, metrics: nothing, json: no, report: no, tui: no, serve: no, follow: no, help: no, format: "combined", interval: 1, page_size: DEFAULT_PAGE_SIZE, limit: DEFAULT_LIMIT, max_refreshes: 0, errors: []}
        if not is_list(par_arguments) then
            set par_options.errors to ["arguments must be a list"]
            give back par_options
        end
        set par_index to 0
        while par_index < length(par_arguments)
            set par_argument to par_arguments[par_index]
            if not is_text(par_argument) then
                set par_options.errors to push(par_options.errors, "invalid non-text option")
            else if par_argument is "--help" or par_argument is "-h" or par_argument is "help" then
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
                if has_option_operand(par_arguments, par_index) is no then
                    set par_options.errors to push(par_options.errors, "missing value for --log")
                else
                    set par_log_value to par_arguments[par_index + 1]
                    set par_index to par_index + 1
                    if is_blank(par_log_value) is yes then
                        set par_options.errors to push(par_options.errors, "missing value for --log")
                    else if path_text_safe(par_log_value) is "" then
                        set par_options.errors to push(par_options.errors, "invalid path for --log")
                    else
                        set par_options.log to par_log_value
                    end
                end
            else if text.starts_with(par_argument, "--log=") then
                set par_value to slice_safe(par_argument, 6, length(par_argument) - 6)
                if is_blank(par_value) is yes then
                    set par_options.errors to push(par_options.errors, "missing value for --log")
                else if path_text_safe(par_value) is "" then
                    set par_options.errors to push(par_options.errors, "invalid path for --log")
                else
                    set par_options.log to par_value
                end
            else if par_argument is "--html" then
                if has_option_operand(par_arguments, par_index) is no then
                    set par_options.errors to push(par_options.errors, "missing value for --html")
                else
                    set par_html_value to par_arguments[par_index + 1]
                    set par_index to par_index + 1
                    if is_blank(par_html_value) is yes then
                        set par_options.errors to push(par_options.errors, "missing value for --html")
                    else if path_text_safe(par_html_value) is "" then
                        set par_options.errors to push(par_options.errors, "invalid path for --html")
                    else
                        set par_options.html to par_html_value
                    end
                end
            else if text.starts_with(par_argument, "--html=") then
                set par_value to slice_safe(par_argument, 7, length(par_argument) - 7)
                if is_blank(par_value) is yes then
                    set par_options.errors to push(par_options.errors, "missing value for --html")
                else if path_text_safe(par_value) is "" then
                    set par_options.errors to push(par_options.errors, "invalid path for --html")
                else
                    set par_options.html to par_value
                end
            else if par_argument is "--out" then
                if has_option_operand(par_arguments, par_index) is no then
                    set par_options.errors to push(par_options.errors, "missing value for --out")
                else
                    set par_out_value to par_arguments[par_index + 1]
                    set par_index to par_index + 1
                    if is_blank(par_out_value) is yes then
                        set par_options.errors to push(par_options.errors, "missing value for --out")
                    else if path_text_safe(par_out_value) is "" then
                        set par_options.errors to push(par_options.errors, "invalid path for --out")
                    else
                        set par_options.out to par_out_value
                    end
                end
            else if text.starts_with(par_argument, "--out=") then
                set par_value to slice_safe(par_argument, 6, length(par_argument) - 6)
                if is_blank(par_value) is yes then
                    set par_options.errors to push(par_options.errors, "missing value for --out")
                else if path_text_safe(par_value) is "" then
                    set par_options.errors to push(par_options.errors, "invalid path for --out")
                else
                    set par_options.out to par_value
                end
            else if par_argument is "--format" then
                if has_option_operand(par_arguments, par_index) is no then
                    set par_options.errors to push(par_options.errors, "missing value for --format")
                else
                    set par_format_value to par_arguments[par_index + 1]
                    set par_index to par_index + 1
                    if is_blank(par_format_value) is yes then
                        set par_options.errors to push(par_options.errors, "missing value for --format")
                    else
                        set par_options.format to text.lowercase(par_format_value)
                    end
                end
            else if text.starts_with(par_argument, "--format=") then
                set par_value to slice_safe(par_argument, 9, length(par_argument) - 9)
                if is_blank(par_value) is yes then
                    set par_options.errors to push(par_options.errors, "missing value for --format")
                else
                    set par_options.format to text.lowercase(par_value)
                end
            else if par_argument is "--interval" then
                if has_option_operand(par_arguments, par_index) is no then
                    set par_options.errors to push(par_options.errors, "missing value for --interval")
                else
                    set par_index to par_index + 1
                    set par_parsed to parse_cli_number(par_arguments[par_index], 0, 1000000000, no)
                    if par_parsed.ok is no then
                        set par_options.errors to push(par_options.errors, "invalid value for --interval: " + sanitize_display(par_arguments[par_index], 80))
                    else
                        set par_options.interval to par_parsed.value
                    end
                end
            else if text.starts_with(par_argument, "--interval=") then
                set par_value to slice_safe(par_argument, 11, length(par_argument) - 11)
                set par_parsed to parse_cli_number(par_value, 0, 1000000000, no)
                if par_value is "" then
                    set par_options.errors to push(par_options.errors, "missing value for --interval")
                else if par_parsed.ok is no then
                    set par_options.errors to push(par_options.errors, "invalid value for --interval: " + sanitize_display(par_value, 80))
                else
                    set par_options.interval to par_parsed.value
                end
            else if par_argument is "--page-size" then
                if has_option_operand(par_arguments, par_index) is no then
                    set par_options.errors to push(par_options.errors, "missing value for --page-size")
                else
                    set par_index to par_index + 1
                    set par_parsed to parse_cli_number(par_arguments[par_index], 0, 1000000000, yes)
                    if par_parsed.ok is no then
                        set par_options.errors to push(par_options.errors, "invalid value for --page-size: " + sanitize_display(par_arguments[par_index], 80))
                    else
                        set par_options.page_size to larger(1, math.floor(par_parsed.value))
                    end
                end
            else if text.starts_with(par_argument, "--page-size=") then
                set par_value to slice_safe(par_argument, 12, length(par_argument) - 12)
                set par_parsed to parse_cli_number(par_value, 0, 1000000000, yes)
                if par_value is "" then
                    set par_options.errors to push(par_options.errors, "missing value for --page-size")
                else if par_parsed.ok is no then
                    set par_options.errors to push(par_options.errors, "invalid value for --page-size: " + sanitize_display(par_value, 80))
                else
                    set par_options.page_size to larger(1, math.floor(par_parsed.value))
                end
            else if par_argument is "--limit" then
                if has_option_operand(par_arguments, par_index) is no then
                    set par_options.errors to push(par_options.errors, "missing value for --limit")
                else
                    set par_index to par_index + 1
                    set par_parsed to parse_cli_number(par_arguments[par_index], 0, 1000000000, yes)
                    if par_parsed.ok is no then
                        set par_options.errors to push(par_options.errors, "invalid value for --limit: " + sanitize_display(par_arguments[par_index], 80))
                    else
                        set par_options.limit to larger(1, math.floor(par_parsed.value))
                    end
                end
            else if text.starts_with(par_argument, "--limit=") then
                set par_value to slice_safe(par_argument, 8, length(par_argument) - 8)
                set par_parsed to parse_cli_number(par_value, 0, 1000000000, yes)
                if par_value is "" then
                    set par_options.errors to push(par_options.errors, "missing value for --limit")
                else if par_parsed.ok is no then
                    set par_options.errors to push(par_options.errors, "invalid value for --limit: " + sanitize_display(par_value, 80))
                else
                    set par_options.limit to larger(1, math.floor(par_parsed.value))
                end
            else if par_argument is "--checkpoint" then
                if has_option_operand(par_arguments, par_index) is no then
                    set par_options.errors to push(par_options.errors, "missing value for --checkpoint")
                else
                    set par_checkpoint_value to par_arguments[par_index + 1]
                    set par_index to par_index + 1
                    if is_blank(par_checkpoint_value) is yes then
                        set par_options.errors to push(par_options.errors, "missing value for --checkpoint")
                    else if path_text_safe(par_checkpoint_value) is "" then
                        set par_options.errors to push(par_options.errors, "invalid path for --checkpoint")
                    else
                        set par_options.checkpoint to par_checkpoint_value
                    end
                end
            else if text.starts_with(par_argument, "--checkpoint=") then
                set par_value to slice_safe(par_argument, 13, length(par_argument) - 13)
                if is_blank(par_value) is yes then
                    set par_options.errors to push(par_options.errors, "missing value for --checkpoint")
                else if path_text_safe(par_value) is "" then
                    set par_options.errors to push(par_options.errors, "invalid path for --checkpoint")
                else
                    set par_options.checkpoint to par_value
                end
            else if par_argument is "--metrics" then
                if has_option_operand(par_arguments, par_index) is no then
                    set par_options.errors to push(par_options.errors, "missing value for --metrics")
                else
                    set par_metrics_value to par_arguments[par_index + 1]
                    set par_index to par_index + 1
                    if is_blank(par_metrics_value) is yes then
                        set par_options.errors to push(par_options.errors, "missing value for --metrics")
                    else if path_text_safe(par_metrics_value) is "" then
                        set par_options.errors to push(par_options.errors, "invalid path for --metrics")
                    else
                        set par_options.metrics to par_metrics_value
                    end
                end
            else if text.starts_with(par_argument, "--metrics=") then
                set par_value to slice_safe(par_argument, 10, length(par_argument) - 10)
                if is_blank(par_value) is yes then
                    set par_options.errors to push(par_options.errors, "missing value for --metrics")
                else if path_text_safe(par_value) is "" then
                    set par_options.errors to push(par_options.errors, "invalid path for --metrics")
                else
                    set par_options.metrics to par_value
                end
            else if par_argument is "--max-refreshes" then
                if has_option_operand(par_arguments, par_index) is no then
                    set par_options.errors to push(par_options.errors, "missing value for --max-refreshes")
                else
                    set par_index to par_index + 1
                    set par_parsed to parse_cli_number(par_arguments[par_index], 0, 1000000000, yes)
                    if par_parsed.ok is no then
                        set par_options.errors to push(par_options.errors, "invalid value for --max-refreshes: " + sanitize_display(par_arguments[par_index], 80))
                    else
                        set par_options.max_refreshes to math.floor(par_parsed.value)
                    end
                end
            else if text.starts_with(par_argument, "--max-refreshes=") then
                set par_value to slice_safe(par_argument, 16, length(par_argument) - 16)
                set par_parsed to parse_cli_number(par_value, 0, 1000000000, yes)
                if par_value is "" then
                    set par_options.errors to push(par_options.errors, "missing value for --max-refreshes")
                else if par_parsed.ok is no then
                    set par_options.errors to push(par_options.errors, "invalid value for --max-refreshes: " + sanitize_display(par_value, 80))
                else
                    set par_options.max_refreshes to math.floor(par_parsed.value)
                end
            else
                set par_options.errors to push(par_options.errors, "unknown option: " + sanitize_display(par_argument, 120))
            end
            set par_index to par_index + 1
        end
        if par_options.format is not "combined" and par_options.format is not "common" and par_options.format is not "vhost" then
            set par_options.errors to push(par_options.errors, "invalid --format: " + sanitize_display(par_options.format, 60) + " (expected combined, common, or vhost)")
        end
        give back par_options
    end
    to read_log_lines(rll_path)
        if not is_text(rll_path) or rll_path is "" then
            give back {ok: no, lines: [], message: "no log file given"}
        end
        set rll_safe to sanitize_display(rll_path, 240)
        set rll_read to safe_read_regular(rll_path, MAX_LOG_BYTES, yes)
        if rll_read.ok is no then
            if rll_read.code is "missing" then
                give back {ok: no, lines: [], message: "log file not found: " + rll_safe}
            end
            if rll_read.code is "too_large" then
                give back {ok: no, lines: [], message: "log file is too large: " + rll_safe}
            end
            if rll_read.code is "symlink" or rll_read.code is "not_regular" then
                give back {ok: no, lines: [], message: "log file is not a regular file: " + rll_safe}
            end
            if rll_read.code is "changed" then
                give back {ok: no, lines: [], message: "log file changed while reading: " + rll_safe}
            end
            give back {ok: no, lines: [], message: "cannot read " + rll_safe + ": " + sanitize_display(rll_read.message, 240)}
        end
        set rll_lines to []
        if rll_read.text is not "" then
            set rll_lines to text.split(rll_read.text, "\n")
            if text.ends_with(rll_read.text, "\n") and length(rll_lines) > 0 then
                set rll_lines to take(rll_lines, length(rll_lines) - 1)
            end
        end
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
        if is_record(wht_options) then
            set wht_log to record_field_value(wht_options, "log", nothing)
            if paths_alias_safe(wht_path, wht_log) is yes then
                give back {ok: no, message: "refusing HTML output path that aliases the input log"}
            end
        end
        set wht_html to render_html(wht_stats, wht_options)
        give back write_text_atomic_limited(wht_path, wht_html, "", MAX_HTML_BYTES, "HTML dashboard")
    end
    // ---- crash-safe checkpointing -----------------------------------------
    to checkpoint_env_state()
        set ces_raw to nothing
        try
            set ces_raw to files.read("/proc/self/environ")
        catch ces_error
            give back {ok: no, configured: no, key: "", message: "cannot read process environment for checkpoint key"}
        end
        if not is_text(ces_raw) then
            give back {ok: no, configured: no, key: "", message: "cannot read process environment for checkpoint key"}
        end
        for each ces_entry in text.split(ces_raw, "\u0000")
            if text.starts_with(ces_entry, "GOACCESS_CHECKPOINT_KEY=") then
                set ces_value to text.trim(slice_safe(ces_entry, 24, length(ces_entry) - 24))
                if ces_value is "" then
                    give back {ok: no, configured: yes, key: "", message: "checkpoint key is empty"}
                end
                give back {ok: yes, configured: yes, key: ces_value, message: ""}
            end
        end
        give back {ok: yes, configured: no, key: "", message: ""}
    end
    to checkpoint_env_key()
        set cek_state to checkpoint_env_state()
        if cek_state.ok is yes then
            give back cek_state.key
        end
        give back ""
    end
    to checkpoint_explicit_state(cex_key)
        if not is_text(cex_key) or text.trim(cex_key) is "" then
            give back {ok: no, configured: yes, key: "", message: "checkpoint key is empty"}
        end
        give back {ok: yes, configured: yes, key: cex_key, message: ""}
    end
    to xor_byte(xb_a, xb_b)
        set xb_left_a to xb_a
        set xb_left_b to xb_b
        set xb_result to 0
        set xb_bit to 1
        while xb_bit <= 128
            set xb_bit_a to xb_left_a % 2
            set xb_bit_b to xb_left_b % 2
            if xb_bit_a is not xb_bit_b then
                set xb_result to xb_result + xb_bit
            end
            set xb_left_a to math.floor(xb_left_a / 2)
            set xb_left_b to math.floor(xb_left_b / 2)
            set xb_bit to xb_bit * 2
        end
        give back xb_result
    end
    to hmac_sha256(hmc_key, hmc_message)
        set hmc_block to 64
        set hmc_key_bytes to bytes.from_text(hmc_key)
        if length(hmc_key_bytes) > hmc_block then
            set hmc_key_bytes to hex.decode(hash.sha256(hmc_key_bytes))
        end
        set hmc_i to 0
        set hmc_ipad to []
        set hmc_opad to []
        while hmc_i < hmc_block
            set hmc_byte to 0
            if hmc_i < length(hmc_key_bytes) then
                set hmc_byte to hmc_key_bytes[hmc_i]
            end
            set hmc_ipad to push(hmc_ipad, xor_byte(hmc_byte, 54))
            set hmc_opad to push(hmc_opad, xor_byte(hmc_byte, 92))
            set hmc_i to hmc_i + 1
        end
        set hmc_msg_bytes to bytes.from_text(hmc_message)
        set hmc_j to 0
        while hmc_j < length(hmc_msg_bytes)
            set hmc_ipad to push(hmc_ipad, hmc_msg_bytes[hmc_j])
            set hmc_j to hmc_j + 1
        end
        set hmc_inner_hex to hash.sha256(hmc_ipad)
        set hmc_inner_bytes to hex.decode(hmc_inner_hex)
        set hmc_k to 0
        while hmc_k < length(hmc_inner_bytes)
            set hmc_opad to push(hmc_opad, hmc_inner_bytes[hmc_k])
            set hmc_k to hmc_k + 1
        end
        give back hash.sha256(hmc_opad)
    end
    to checkpoint_digest_state(chd_body, chd_state)
        if not is_text(chd_body) or not is_record(chd_state) or chd_state.ok is not yes then
            give back ""
        end
        if chd_state.key is not "" then
            give back hmac_sha256(chd_state.key, "goaccess-checkpoint-v1\n" + chd_body)
        end
        give back hash_sha256(chd_body)
    end
    to checkpoint_digest(chd_body)
        if not is_text(chd_body) then
            give back ""
        end
        give back checkpoint_digest_state(chd_body, checkpoint_env_state())
    end
    to checkpoint_digest_keyed(chd_body, chd_key)
        if not is_text(chd_body) then
            give back ""
        end
        give back checkpoint_digest_state(chd_body, checkpoint_explicit_state(chd_key))
    end
    to constant_time_text_equal(cte_left, cte_right)
        if not is_text(cte_left) or not is_text(cte_right) then
            give back no
        end
        if length(cte_left) is not length(cte_right) then
            give back no
        end
        set cte_diff to 0
        set cte_i to 0
        while cte_i < length(cte_left)
            if text.slice(cte_left, cte_i, 1) is not text.slice(cte_right, cte_i, 1) then
                set cte_diff to 1
            end
            set cte_i to cte_i + 1
        end
        give back cte_diff is 0
    end
    to checkpoint_payload(cpl_tailer)
        set cpl_acc to cpl_tailer.acc
        set cpl_public_acc to {total: cpl_acc.total, valid: cpl_acc.valid, invalid: cpl_acc.invalid, bandwidth: cpl_acc.bandwidth, lines_consumed: cpl_acc.lines_consumed, first_date: cpl_acc.first_date, last_date: cpl_acc.last_date, errors: cpl_acc.errors, visitors_list: cpl_acc.visitors_list, files_list: cpl_acc.files_list, static_list: cpl_acc.static_list, missing_list: cpl_acc.missing_list, referrers_list: cpl_acc.referrers_list, agents_list: cpl_acc.agents_list, hosts_list: cpl_acc.hosts_list, date_groups: cpl_acc.date_groups, host_groups: cpl_acc.host_groups, file_groups: cpl_acc.file_groups, static_groups: cpl_acc.static_groups, missing_groups: cpl_acc.missing_groups, referrer_groups: cpl_acc.referrer_groups, site_groups: cpl_acc.site_groups, agent_groups: cpl_acc.agent_groups, browser_groups: cpl_acc.browser_groups, os_groups: cpl_acc.os_groups, status_groups: cpl_acc.status_groups, method_groups: cpl_acc.method_groups, mime_groups: cpl_acc.mime_groups, hour_groups: cpl_acc.hour_groups}
        set cpl_rebuilds to record_field_value(cpl_tailer, "rebuilds", 0)
        set cpl_appended to record_field_value(cpl_tailer, "appended", 0)
        set cpl_saves to record_field_value(cpl_tailer, "checkpoint_saves", 0)
        set cpl_errors to record_field_value(cpl_tailer, "checkpoint_errors", 0)
        give back {version: CHECKPOINT_VERSION, format: cpl_tailer.format, log_path: cpl_tailer.log_path, offset: cpl_tailer.offset, prefix_hash: cpl_tailer.prefix_hash, valid_total: cpl_tailer.valid_total, invalid_total: cpl_tailer.invalid_total, bandwidth_total: cpl_tailer.bandwidth_total, rebuilds: cpl_rebuilds, appended: cpl_appended, checkpoint_saves: cpl_saves, checkpoint_errors: cpl_errors, acc: cpl_public_acc, saved_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S")}
    end
    to format_checkpoint_state(fcp_payload, fcp_state)
        if not is_record(fcp_state) or fcp_state.ok is not yes then
            set fcp_message to "checkpoint authentication is unavailable"
            if is_record(fcp_state) and is_text(fcp_state.message) and fcp_state.message is not "" then
                set fcp_message to fcp_state.message
            end
            give back {ok: no, content: "", message: fcp_message}
        end
        set fcp_body to json.stringify(fcp_payload)
        set fcp_digest to checkpoint_digest_state(fcp_body, fcp_state)
        if length(fcp_digest) is not 64 then
            give back {ok: no, content: "", message: "cannot authenticate checkpoint"}
        end
        give back {ok: yes, content: fcp_digest + " " + fcp_body + "\n", message: ""}
    end
    to format_checkpoint(fcp_payload)
        set fcp_formatted to format_checkpoint_state(fcp_payload, checkpoint_env_state())
        if fcp_formatted.ok is yes then
            give back fcp_formatted.content
        end
        give back ""
    end
    to checkpoint_lstat_safe(cls_path)
        if not is_text(cls_path) or cls_path is "" then
            give back no
        end
        set cls_stat to checkpoint_lstat(cls_path)
        if cls_stat is nothing then
            give back no
        end
        if cls_stat.is_symlink is yes or cls_stat.kind is "symlink" then
            give back no
        end
        if not is_text(cls_stat.kind) or cls_stat.kind is not "file" then
            give back no
        end
        if is_number(cls_stat.size) and cls_stat.size > MAX_CHECKPOINT_BYTES then
            give back no
        end
        give back yes
    end
    to checkpoint_delete_quiet(cdq_path)
        if not is_text(cdq_path) or cdq_path is "" then
            give back nothing
        end
        try
            if files.exists(cdq_path) is yes then
                files.delete(cdq_path)
            end
        catch error
            give back nothing
        end
        give back nothing
    end
    to json_structure_valid(jsv_text)
        if not is_text(jsv_text) then
            give back {ok: no, message: "checkpoint is not valid JSON"}
        end
        if length(bytes.from_text(jsv_text)) > MAX_CHECKPOINT_BYTES then
            give back {ok: no, message: "checkpoint is too large"}
        end
        set jsv_depth to 0
        set jsv_nodes to 0
        set jsv_items to 0
        set jsv_stack to []
        set jsv_i to 0
        set jsv_size to length(jsv_text)
        while jsv_i < jsv_size
            set jsv_ch to char_at(jsv_text, jsv_i)
            if jsv_ch is "\"" then
                set jsv_start to jsv_i
                set jsv_i to jsv_i + 1
                set jsv_closed to no
                while jsv_i < jsv_size
                    set jsv_inner to char_at(jsv_text, jsv_i)
                    if jsv_inner is "\\" and jsv_i + 1 < jsv_size then
                        set jsv_i to jsv_i + 2
                    else if jsv_inner is "\"" then
                        set jsv_i to jsv_i + 1
                        set jsv_closed to yes
                        break
                    else
                        set jsv_i to jsv_i + 1
                    end
                end
                if jsv_closed is no then
                    give back {ok: no, message: "checkpoint is not valid JSON"}
                end
                set jsv_nodes to jsv_nodes + 1
                if jsv_nodes > MAX_JSON_NODES then
                    give back {ok: no, message: "checkpoint JSON has too many nodes"}
                end
                if length(jsv_stack) > 0 then
                    set jsv_top_index to length(jsv_stack) - 1
                    set jsv_top to jsv_stack[jsv_top_index]
                    if jsv_top.kind is "obj" and jsv_top.expect_key is yes then
                        set jsv_raw to slice_safe(jsv_text, jsv_start + 1, jsv_i - jsv_start - 2)
                        set jsv_key to jsv_raw
                        try
                            set jsv_key to json.parse("\"" + jsv_raw + "\"")
                        catch error
                            set jsv_key to jsv_raw
                        end
                        if map_get(jsv_top.seen, jsv_key) is yes then
                            give back {ok: no, message: "checkpoint JSON has a duplicate key"}
                        end
                        if jsv_top.key_count >= MAX_CHECKPOINT_ITEMS then
                            give back {ok: no, message: "checkpoint JSON has too many keys"}
                        end
                        set jsv_top.seen to collections.put(jsv_top.seen, jsv_key, yes)
                        set jsv_top.key_count to jsv_top.key_count + 1
                        set jsv_top.expect_key to no
                        set jsv_items to jsv_items + 1
                        set jsv_stack to list_set(jsv_stack, jsv_top_index, jsv_top)
                    else if jsv_top.kind is "arr" then
                        set jsv_top.key_count to jsv_top.key_count + 1
                        if jsv_top.key_count > MAX_CHECKPOINT_ITEMS then
                            give back {ok: no, message: "checkpoint JSON has too many array items"}
                        end
                        set jsv_items to jsv_items + 1
                        set jsv_stack to list_set(jsv_stack, jsv_top_index, jsv_top)
                    end
                end
                if jsv_items > MAX_CHECKPOINT_ITEMS then
                    give back {ok: no, message: "checkpoint JSON has too many items"}
                end
            else if jsv_ch is "{" or jsv_ch is "[" then
                set jsv_nodes to jsv_nodes + 1
                if jsv_nodes > MAX_JSON_NODES then
                    give back {ok: no, message: "checkpoint JSON has too many nodes"}
                end
                if length(jsv_stack) > 0 then
                    set jsv_parent_index to length(jsv_stack) - 1
                    set jsv_parent to jsv_stack[jsv_parent_index]
                    if jsv_parent.kind is "arr" then
                        set jsv_parent.key_count to jsv_parent.key_count + 1
                        if jsv_parent.key_count > MAX_CHECKPOINT_ITEMS then
                            give back {ok: no, message: "checkpoint JSON has too many array items"}
                        end
                        set jsv_items to jsv_items + 1
                        set jsv_stack to list_set(jsv_stack, jsv_parent_index, jsv_parent)
                    end
                end
                if jsv_items > MAX_CHECKPOINT_ITEMS then
                    give back {ok: no, message: "checkpoint JSON has too many items"}
                end
                set jsv_depth to jsv_depth + 1
                if jsv_depth > MAX_JSON_DEPTH then
                    give back {ok: no, message: "checkpoint JSON is nested too deeply"}
                end
                if jsv_ch is "{" then
                    set jsv_stack to push(jsv_stack, {kind: "obj", expect_key: yes, seen: collections.defaultdict(no), key_count: 0})
                else
                    set jsv_stack to push(jsv_stack, {kind: "arr", expect_key: no, seen: collections.defaultdict(no), key_count: 0})
                end
                set jsv_i to jsv_i + 1
            else if jsv_ch is "}" or jsv_ch is "]" then
                if length(jsv_stack) is 0 then
                    give back {ok: no, message: "checkpoint is not valid JSON"}
                end
                set jsv_top to jsv_stack[length(jsv_stack) - 1]
                if jsv_ch is "}" and jsv_top.kind is not "obj" then
                    give back {ok: no, message: "checkpoint is not valid JSON"}
                end
                if jsv_ch is "]" and jsv_top.kind is not "arr" then
                    give back {ok: no, message: "checkpoint is not valid JSON"}
                end
                set jsv_stack to take(jsv_stack, length(jsv_stack) - 1)
                set jsv_depth to jsv_depth - 1
                set jsv_i to jsv_i + 1
            else if jsv_ch is "," then
                if length(jsv_stack) > 0 then
                    set jsv_top_index to length(jsv_stack) - 1
                    set jsv_top to jsv_stack[jsv_top_index]
                    if jsv_top.kind is "obj" then
                        set jsv_top.expect_key to yes
                        set jsv_stack to list_set(jsv_stack, jsv_top_index, jsv_top)
                    end
                end
                set jsv_i to jsv_i + 1
            else if jsv_ch is ":" or jsv_ch is " " or jsv_ch is "\t" or jsv_ch is "\n" or jsv_ch is "\r" then
                set jsv_i to jsv_i + 1
            else
                // Primitive token: number, true, false or null. Count it as a
                // node (and as an array item when directly inside an array)
                // before json.parse ever sees the document.
                set jsv_token_start to jsv_i
                while jsv_i < jsv_size
                    set jsv_tch to char_at(jsv_text, jsv_i)
                    if jsv_tch is "," or jsv_tch is "]" or jsv_tch is "}" or jsv_tch is " " or jsv_tch is "\t" or jsv_tch is "\n" or jsv_tch is "\r" then
                        break
                    end
                    set jsv_i to jsv_i + 1
                end
                if jsv_i is jsv_token_start then
                    set jsv_i to jsv_i + 1
                end
                set jsv_nodes to jsv_nodes + 1
                if jsv_nodes > MAX_JSON_NODES then
                    give back {ok: no, message: "checkpoint JSON has too many nodes"}
                end
                if length(jsv_stack) > 0 then
                    set jsv_top_index to length(jsv_stack) - 1
                    set jsv_top to jsv_stack[jsv_top_index]
                    if jsv_top.kind is "arr" then
                        set jsv_top.key_count to jsv_top.key_count + 1
                        if jsv_top.key_count > MAX_CHECKPOINT_ITEMS then
                            give back {ok: no, message: "checkpoint JSON has too many array items"}
                        end
                        set jsv_items to jsv_items + 1
                        set jsv_stack to list_set(jsv_stack, jsv_top_index, jsv_top)
                    end
                end
                if jsv_items > MAX_CHECKPOINT_ITEMS then
                    give back {ok: no, message: "checkpoint JSON has too many items"}
                end
            end
        end
        if jsv_depth is not 0 or length(jsv_stack) is not 0 then
            give back {ok: no, message: "checkpoint is not valid JSON"}
        end
        give back {ok: yes, message: ""}
    end
    to load_payload_state(lpl_line, lpl_key_state)
        if not is_record(lpl_key_state) or lpl_key_state.ok is not yes then
            set lpl_auth_message to "checkpoint authentication is unavailable"
            if is_record(lpl_key_state) and is_text(lpl_key_state.message) and lpl_key_state.message is not "" then
                set lpl_auth_message to lpl_key_state.message
            end
            give back {ok: no, payload: nothing, message: lpl_auth_message}
        end
        if is_blank(lpl_line) is yes then
            give back {ok: no, payload: nothing, message: "checkpoint is empty"}
        end
        set lpl_separator to text.index_of(lpl_line, " ")
        if lpl_separator is nothing or lpl_separator is 0 then
            give back {ok: no, payload: nothing, message: "checkpoint has no checksum"}
        end
        set lpl_checksum to text.slice(lpl_line, 0, lpl_separator)
        if length(lpl_checksum) is not 64 or not regex.is_match(lpl_checksum, "^[0-9a-f]+$") then
            give back {ok: no, payload: nothing, message: "checkpoint checksum is invalid"}
        end
        set lpl_body to text.slice(lpl_line, lpl_separator + 1, length(lpl_line) - lpl_separator - 1)
        if constant_time_text_equal(checkpoint_digest_state(lpl_body, lpl_key_state), lpl_checksum) is no then
            give back {ok: no, payload: nothing, message: "checkpoint checksum mismatch"}
        end
        set lpl_structure to json_structure_valid(lpl_body)
        if lpl_structure.ok is no then
            give back {ok: no, payload: nothing, message: lpl_structure.message}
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
    to load_payload(lpl_line)
        give back load_payload_state(lpl_line, checkpoint_env_state())
    end
    to load_payload_keyed(lpl_line, lpl_key)
        give back load_payload_state(lpl_line, checkpoint_explicit_state(lpl_key))
    end
    to text_list_valid(tlv_value, tlv_max)
        if not is_list(tlv_value) or length(tlv_value) > tlv_max then
            give back no
        end
        for each tlv_item in tlv_value
            if not is_text(tlv_item) then
                give back no
            end
        end
        give back yes
    end
    to group_map_valid(gmv_map)
        if not is_record(gmv_map) or not is_list(gmv_map.entries) then
            give back no
        end
        if length(gmv_map.entries) > MAX_CHECKPOINT_ITEMS then
            give back no
        end
        set gmv_seen to collections.defaultdict(no)
        for each gmv_pair in gmv_map.entries
            if not is_list(gmv_pair) or length(gmv_pair) < 2 then
                give back no
            end
            if not is_text(gmv_pair[0]) then
                give back no
            end
            if map_get(gmv_seen, gmv_pair[0]) is yes then
                give back no
            end
            set gmv_seen to collections.put(gmv_seen, gmv_pair[0], yes)
            set gmv_record to gmv_pair[1]
            if not is_record(gmv_record) then
                give back no
            end
            if not is_text(gmv_record.key) then
                give back no
            end
            if gmv_record.key is not gmv_pair[0] then
                give back no
            end
            if is_safe_int(gmv_record.hits) is no then
                give back no
            end
            if gmv_record.hits < 1 then
                give back no
            end
            if is_safe_int(gmv_record.bandwidth) is no then
                give back no
            end
            if unique_text_list_valid(gmv_record.visitors, MAX_CHECKPOINT_ITEMS) is no then
                give back no
            end
            if length(gmv_record.visitors) < 1 then
                give back no
            end
        end
        give back yes
    end
    to group_map_totals(gmt_map)
        set gmt_hits to 0
        set gmt_bandwidth to 0
        if is_record(gmt_map) and is_list(gmt_map.entries) then
            for each gmt_pair in gmt_map.entries
                if is_list(gmt_pair) and length(gmt_pair) >= 2 and is_record(gmt_pair[1]) then
                    set gmt_hits to saturated_add(gmt_hits, gmt_pair[1].hits)
                    set gmt_bandwidth to saturated_add(gmt_bandwidth, gmt_pair[1].bandwidth)
                end
            end
        end
        give back {hits: gmt_hits, bandwidth: gmt_bandwidth}
    end
    to date_text_valid(dtv_text)
        if not is_text(dtv_text) or length(dtv_text) is not 10 then
            give back no
        end
        if char_at(dtv_text, 4) is not "-" or char_at(dtv_text, 7) is not "-" then
            give back no
        end
        if is_digits(slice_safe(dtv_text, 0, 4)) is no or is_digits(slice_safe(dtv_text, 5, 2)) is no or is_digits(slice_safe(dtv_text, 8, 2)) is no then
            give back no
        end
        give back yes
    end
    to unique_text_list_valid(utl_value, utl_max)
        if text_list_valid(utl_value, utl_max) is no then
            give back no
        end
        set utl_seen to collections.defaultdict(no)
        for each utl_item in utl_value
            if map_get(utl_seen, utl_item) is yes then
                give back no
            end
            set utl_seen to collections.put(utl_seen, utl_item, yes)
        end
        give back yes
    end
    to text_list_equal(tle_left, tle_right)
        if not is_list(tle_left) or not is_list(tle_right) or length(tle_left) is not length(tle_right) then
            give back no
        end
        set tle_i to 0
        while tle_i < length(tle_left)
            if tle_left[tle_i] is not tle_right[tle_i] then
                give back no
            end
            set tle_i to tle_i + 1
        end
        give back yes
    end
    to group_keys_match_list(gkm_map, gkm_list)
        if not is_record(gkm_map) or not is_list(gkm_map.entries) or not is_list(gkm_list) then
            give back no
        end
        if length(gkm_map.entries) is not length(gkm_list) then
            give back no
        end
        set gkm_i to 0
        while gkm_i < length(gkm_map.entries)
            set gkm_pair to gkm_map.entries[gkm_i]
            if not is_list(gkm_pair) or length(gkm_pair) < 2 or gkm_pair[0] is not gkm_list[gkm_i] then
                give back no
            end
            set gkm_i to gkm_i + 1
        end
        give back yes
    end
    to group_visitors_subset(gvs_map, gvs_hosts)
        if not is_record(gvs_map) or not is_list(gvs_map.entries) then
            give back no
        end
        for each gvs_pair in gvs_map.entries
            if is_list(gvs_pair) and length(gvs_pair) >= 2 and is_record(gvs_pair[1]) then
                for each gvs_visitor in gvs_pair[1].visitors
                    if map_get(gvs_hosts, gvs_visitor) is not yes then
                        give back no
                    end
                end
            end
        end
        give back yes
    end
    to accumulator_valid(acv_acc)
        if not is_record(acv_acc) then
            give back no
        end
        if is_safe_int(acv_acc.total) is no or is_safe_int(acv_acc.valid) is no or is_safe_int(acv_acc.invalid) is no then
            give back no
        end
        if acv_acc.total is not acv_acc.valid then
            give back no
        end
        if is_safe_int(acv_acc.bandwidth) is no then
            give back no
        end
        if is_safe_int(acv_acc.lines_consumed) is no then
            give back no
        end
        if acv_acc.lines_consumed < saturated_add(acv_acc.valid, acv_acc.invalid) then
            give back no
        end
        if not is_text(acv_acc.first_date) or not is_text(acv_acc.last_date) then
            give back no
        end
        if acv_acc.valid is 0 then
            if acv_acc.first_date is not "-" or acv_acc.last_date is not "-" then
                give back no
            end
        else
            if date_text_valid(acv_acc.first_date) is no or date_text_valid(acv_acc.last_date) is no then
                give back no
            end
        end
        if text_list_valid(acv_acc.errors, 1000) is no or unique_text_list_valid(acv_acc.visitors_list, MAX_CHECKPOINT_ITEMS) is no or unique_text_list_valid(acv_acc.files_list, MAX_CHECKPOINT_ITEMS) is no or unique_text_list_valid(acv_acc.static_list, MAX_CHECKPOINT_ITEMS) is no or unique_text_list_valid(acv_acc.missing_list, MAX_CHECKPOINT_ITEMS) is no or unique_text_list_valid(acv_acc.referrers_list, MAX_CHECKPOINT_ITEMS) is no or unique_text_list_valid(acv_acc.agents_list, MAX_CHECKPOINT_ITEMS) is no or unique_text_list_valid(acv_acc.hosts_list, MAX_CHECKPOINT_ITEMS) is no then
            give back no
        end
        if group_map_valid(acv_acc.date_groups) is no or group_map_valid(acv_acc.host_groups) is no or group_map_valid(acv_acc.file_groups) is no or group_map_valid(acv_acc.static_groups) is no or group_map_valid(acv_acc.missing_groups) is no or group_map_valid(acv_acc.referrer_groups) is no or group_map_valid(acv_acc.site_groups) is no or group_map_valid(acv_acc.agent_groups) is no or group_map_valid(acv_acc.browser_groups) is no or group_map_valid(acv_acc.os_groups) is no or group_map_valid(acv_acc.status_groups) is no or group_map_valid(acv_acc.method_groups) is no or group_map_valid(acv_acc.mime_groups) is no or group_map_valid(acv_acc.hour_groups) is no then
            give back no
        end
        set acv_date_total to group_map_totals(acv_acc.date_groups)
        set acv_host_total to group_map_totals(acv_acc.host_groups)
        set acv_file_total to group_map_totals(acv_acc.file_groups)
        set acv_browser_total to group_map_totals(acv_acc.browser_groups)
        set acv_os_total to group_map_totals(acv_acc.os_groups)
        set acv_status_total to group_map_totals(acv_acc.status_groups)
        set acv_method_total to group_map_totals(acv_acc.method_groups)
        set acv_mime_total to group_map_totals(acv_acc.mime_groups)
        set acv_hour_total to group_map_totals(acv_acc.hour_groups)
        if acv_date_total.hits is not acv_acc.valid or acv_host_total.hits is not acv_acc.valid or acv_file_total.hits is not acv_acc.valid or acv_browser_total.hits is not acv_acc.valid or acv_os_total.hits is not acv_acc.valid or acv_status_total.hits is not acv_acc.valid or acv_method_total.hits is not acv_acc.valid or acv_mime_total.hits is not acv_acc.valid or acv_hour_total.hits is not acv_acc.valid then
            give back no
        end
        if acv_date_total.bandwidth is not acv_acc.bandwidth or acv_host_total.bandwidth is not acv_acc.bandwidth or acv_file_total.bandwidth is not acv_acc.bandwidth or acv_browser_total.bandwidth is not acv_acc.bandwidth or acv_os_total.bandwidth is not acv_acc.bandwidth or acv_status_total.bandwidth is not acv_acc.bandwidth or acv_method_total.bandwidth is not acv_acc.bandwidth or acv_mime_total.bandwidth is not acv_acc.bandwidth or acv_hour_total.bandwidth is not acv_acc.bandwidth then
            give back no
        end
        set acv_static_total to group_map_totals(acv_acc.static_groups)
        set acv_missing_total to group_map_totals(acv_acc.missing_groups)
        set acv_referrer_total to group_map_totals(acv_acc.referrer_groups)
        set acv_site_total to group_map_totals(acv_acc.site_groups)
        set acv_agent_total to group_map_totals(acv_acc.agent_groups)
        if acv_static_total.hits > acv_acc.valid or acv_missing_total.hits > acv_acc.valid or acv_referrer_total.hits > acv_acc.valid or acv_site_total.hits > acv_acc.valid or acv_agent_total.hits > acv_acc.valid then
            give back no
        end
        if acv_static_total.bandwidth > acv_acc.bandwidth or acv_missing_total.bandwidth > acv_acc.bandwidth or acv_referrer_total.bandwidth > acv_acc.bandwidth or acv_site_total.bandwidth > acv_acc.bandwidth or acv_agent_total.bandwidth > acv_acc.bandwidth then
            give back no
        end
        if text_list_equal(acv_acc.visitors_list, acv_acc.hosts_list) is no then
            give back no
        end
        if group_keys_match_list(acv_acc.host_groups, acv_acc.hosts_list) is no or group_keys_match_list(acv_acc.file_groups, acv_acc.files_list) is no or group_keys_match_list(acv_acc.static_groups, acv_acc.static_list) is no or group_keys_match_list(acv_acc.missing_groups, acv_acc.missing_list) is no or group_keys_match_list(acv_acc.referrer_groups, acv_acc.referrers_list) is no or group_keys_match_list(acv_acc.agent_groups, acv_acc.agents_list) is no then
            give back no
        end
        if length(acv_acc.visitors_list) is not length(acv_acc.host_groups.entries) or length(acv_acc.files_list) is not length(acv_acc.file_groups.entries) then
            give back no
        end
        set acv_host_set to collections.defaultdict(no)
        for each acv_host in acv_acc.hosts_list
            set acv_host_set to collections.put(acv_host_set, acv_host, yes)
        end
        if group_visitors_subset(acv_acc.date_groups, acv_host_set) is no or group_visitors_subset(acv_acc.host_groups, acv_host_set) is no or group_visitors_subset(acv_acc.file_groups, acv_host_set) is no or group_visitors_subset(acv_acc.static_groups, acv_host_set) is no or group_visitors_subset(acv_acc.missing_groups, acv_host_set) is no or group_visitors_subset(acv_acc.referrer_groups, acv_host_set) is no or group_visitors_subset(acv_acc.site_groups, acv_host_set) is no or group_visitors_subset(acv_acc.agent_groups, acv_host_set) is no or group_visitors_subset(acv_acc.browser_groups, acv_host_set) is no or group_visitors_subset(acv_acc.os_groups, acv_host_set) is no or group_visitors_subset(acv_acc.status_groups, acv_host_set) is no or group_visitors_subset(acv_acc.method_groups, acv_host_set) is no or group_visitors_subset(acv_acc.mime_groups, acv_host_set) is no or group_visitors_subset(acv_acc.hour_groups, acv_host_set) is no then
            give back no
        end
        give back yes
    end
    to rebuild_list_index(rli_indexes, rli_values, rli_domain)
        if not is_record(rli_indexes) then
            set rli_indexes to collections.defaultdict(nothing)
        end
        set rli_domain_map to collections.defaultdict(no)
        if is_list(rli_values) then
            for each rli_item in rli_values
                if is_text(rli_item) then
                    set rli_domain_map to collections.put(rli_domain_map, index_key(rli_domain, rli_item, ""), yes)
                end
            end
        end
        set rli_indexes to collections.put(rli_indexes, rli_domain, rli_domain_map)
        give back rli_indexes
    end
    to rebuild_accumulator_indexes(rai_acc)
        if not is_record(rai_acc) then
            give back rai_acc
        end
        set rai_lists to collections.defaultdict(nothing)
        // Rebuild one membership map per domain directly from the validated
        // lists so post-resume indexing matches the live accumulator shape.
        set rai_lists to rebuild_list_index(rai_lists, rai_acc.visitors_list, "v")
        set rai_lists to rebuild_list_index(rai_lists, rai_acc.hosts_list, "h")
        set rai_lists to rebuild_list_index(rai_lists, rai_acc.files_list, "f")
        set rai_lists to rebuild_list_index(rai_lists, rai_acc.static_list, "s")
        set rai_lists to rebuild_list_index(rai_lists, rai_acc.missing_list, "m")
        set rai_lists to rebuild_list_index(rai_lists, rai_acc.referrers_list, "r")
        set rai_lists to rebuild_list_index(rai_lists, rai_acc.agents_list, "a")
        set rai_groups to collections.defaultdict(nothing)
        set rai_groups to rebuild_group_index(rai_groups, rai_acc.date_groups, "date")
        set rai_groups to rebuild_group_index(rai_groups, rai_acc.host_groups, "host")
        set rai_groups to rebuild_group_index(rai_groups, rai_acc.file_groups, "file")
        set rai_groups to rebuild_group_index(rai_groups, rai_acc.static_groups, "static")
        set rai_groups to rebuild_group_index(rai_groups, rai_acc.missing_groups, "missing")
        set rai_groups to rebuild_group_index(rai_groups, rai_acc.referrer_groups, "referrer")
        set rai_groups to rebuild_group_index(rai_groups, rai_acc.site_groups, "site")
        set rai_groups to rebuild_group_index(rai_groups, rai_acc.agent_groups, "agent")
        set rai_groups to rebuild_group_index(rai_groups, rai_acc.browser_groups, "browser")
        set rai_groups to rebuild_group_index(rai_groups, rai_acc.os_groups, "os")
        set rai_groups to rebuild_group_index(rai_groups, rai_acc.status_groups, "status")
        set rai_groups to rebuild_group_index(rai_groups, rai_acc.method_groups, "method")
        set rai_groups to rebuild_group_index(rai_groups, rai_acc.mime_groups, "mime")
        set rai_groups to rebuild_group_index(rai_groups, rai_acc.hour_groups, "hour")
        set rai_acc.idx_lists to rai_lists
        set rai_acc.idx_groups to rai_groups
        give back rai_acc
    end
    to rebuild_group_index(rgi_indexes, rgi_map, rgi_domain)
        if not is_record(rgi_indexes) then
            set rgi_indexes to collections.defaultdict(nothing)
        end
        set rgi_domain_index to map_get(rgi_indexes, rgi_domain)
        if not is_record(rgi_domain_index) then
            set rgi_domain_index to collections.defaultdict(no)
        end
        if is_record(rgi_map) and is_list(rgi_map.entries) then
            for each rgi_pair in rgi_map.entries
                if is_list(rgi_pair) and length(rgi_pair) >= 2 and is_record(rgi_pair[1]) and is_list(rgi_pair[1].visitors) then
                    set rgi_key to rgi_pair[0]
                    for each rgi_visitor in rgi_pair[1].visitors
                        set rgi_vkey to index_key(rgi_domain, rgi_key, to_text(rgi_visitor))
                        set rgi_domain_index to collections.put(rgi_domain_index, rgi_vkey, yes)
                    end
                end
            end
        end
        set rgi_indexes to collections.put(rgi_indexes, rgi_domain, rgi_domain_index)
        give back rgi_indexes
    end

    to prefix_lanes_init()
        give back [911382323, 972663749, 100000003, 100000019, 100000043, 100000057, 100000069, 100000079]
    end
    to prefix_hex32(phx_value)
        set phx_working to math.floor(phx_value)
        set phx_chars to []
        set phx_i to 0
        while phx_i < 8
            set phx_digit to phx_working % 16
            set phx_chars to push(phx_chars, slice_safe("0123456789abcdef", phx_digit, 1))
            set phx_working to math.floor(phx_working / 16)
            set phx_i to phx_i + 1
        end
        give back text.join(reverse(phx_chars), "")
    end
    to prefix_lanes_encode(ple_lanes)
        if not is_list(ple_lanes) or length(ple_lanes) < 8 then
            give back "0000000000000000000000000000000000000000000000000000000000000000"
        end
        set ple_parts to []
        set ple_i to 0
        while ple_i < 8
            set ple_parts to push(ple_parts, prefix_hex32(ple_lanes[ple_i]))
            set ple_i to ple_i + 1
        end
        give back text.join(ple_parts, "")
    end
    to prefix_lanes_decode(pld_hash)
        if not is_text(pld_hash) or length(pld_hash) is not 64 or not regex.is_match(pld_hash, "^[0-9a-f]+$") then
            give back nothing
        end
        set pld_lanes to []
        set pld_i to 0
        while pld_i < 8
            set pld_lane to hex_number_exact(slice_safe(pld_hash, pld_i * 8, 8), 8)
            if pld_lane is nothing or pld_lane >= PREFIX_MOD then
                give back nothing
            end
            set pld_lanes to push(pld_lanes, pld_lane)
            set pld_i to pld_i + 1
        end
        give back pld_lanes
    end
    to prefix_lanes_update(plu_lanes, plu_line)
        set plu_current to prefix_lanes_init()
        if is_list(plu_lanes) and length(plu_lanes) >= 8 then
            set plu_current to plu_lanes
        end
        set plu_raw to bytes.from_text(to_text(plu_line))
        set plu_out to []
        set plu_i to 0
        while plu_i < 8
            set plu_value to plu_current[plu_i]
            set plu_base to PREFIX_BASES[plu_i]
            for each plu_byte in plu_raw
                set plu_value to (plu_value * plu_base + plu_byte + 1) % PREFIX_MOD
            end
            set plu_value to (plu_value * plu_base + 10) % PREFIX_MOD
            set plu_out to push(plu_out, plu_value)
            set plu_i to plu_i + 1
        end
        give back plu_out
    end
    to prefix_lanes_apply(pla_lines, pla_count, pla_start)
        set pla_lanes to prefix_lanes_init()
        if not is_list(pla_lines) then
            give back pla_lanes
        end
        set pla_index to pla_start
        set pla_end to smaller(pla_count, length(pla_lines))
        while pla_index < pla_end
            set pla_lanes to prefix_lanes_update(pla_lanes, pla_lines[pla_index])
            set pla_index to pla_index + 1
        end
        give back pla_lanes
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
        if not is_list(lpf_values) then
            give back lpf_result
        end
        set lpf_index to 0
        set lpf_end to smaller(lpf_count, length(lpf_values))
        while lpf_index < lpf_end
            set lpf_result to push(lpf_result, lpf_values[lpf_index])
            set lpf_index to lpf_index + 1
        end
        give back lpf_result
    end
    to lines_prefix_hash(lph_lines, lph_count)
        if not is_list(lph_lines) or lph_count <= 0 then
            give back prefix_lanes_encode(prefix_lanes_init())
        end
        set lph_lanes to prefix_lanes_apply(lph_lines, lph_count, 0)
        give back prefix_lanes_encode(lph_lanes)
    end
    to prefix_signature(psg_tailer, psg_lines, psg_count)
        set psg_total to 0
        if is_list(psg_lines) then
            set psg_total to length(psg_lines)
        end
        set psg_samples to []
        if psg_count <= 0 or psg_total is 0 then
            set psg_tailer.prefix_samples to []
            set psg_tailer.prefix_sig_count to 0
            set psg_tailer.prefix_first to ""
            set psg_tailer.prefix_q1 to ""
            set psg_tailer.prefix_mid to ""
            set psg_tailer.prefix_q3 to ""
            set psg_tailer.prefix_last to ""
            give back psg_tailer
        end
        set psg_end to smaller(psg_count, psg_total)
        if psg_end <= MAX_PREFIX_SAMPLES then
            set psg_index to 0
            while psg_index < psg_end
                set psg_samples to push(psg_samples, psg_lines[psg_index])
                set psg_index to psg_index + 1
            end
        else
            set psg_slot to 0
            set psg_prev to -1
            while psg_slot < MAX_PREFIX_SAMPLES
                set psg_pos to math.floor((psg_slot * (psg_end - 1)) / (MAX_PREFIX_SAMPLES - 1))
                if psg_pos is not psg_prev then
                    set psg_samples to push(psg_samples, psg_lines[psg_pos])
                    set psg_prev to psg_pos
                end
                set psg_slot to psg_slot + 1
            end
        end
        set psg_tailer.prefix_samples to psg_samples
        set psg_tailer.prefix_sig_count to psg_end
        set psg_tailer.prefix_first to psg_lines[0]
        set psg_tailer.prefix_q1 to psg_lines[math.floor((psg_end - 1) / 4)]
        set psg_tailer.prefix_mid to psg_lines[math.floor((psg_end - 1) / 2)]
        set psg_tailer.prefix_q3 to psg_lines[math.floor(((psg_end - 1) * 3) / 4)]
        set psg_tailer.prefix_last to psg_lines[psg_end - 1]
        give back psg_tailer
    end
    to prefix_signature_matches(psm_tailer, psm_lines, psm_count)
        if not is_list(psm_lines) or length(psm_lines) < psm_count or psm_count <= 0 then
            give back no
        end
        if psm_tailer.prefix_sig_count is not psm_count then
            give back no
        end
        set psm_samples to record_field_value(psm_tailer, "prefix_samples", [])
        if not is_list(psm_samples) or length(psm_samples) is 0 then
            give back no
        end
        if psm_count <= MAX_PREFIX_SAMPLES then
            if length(psm_samples) is not psm_count then
                give back no
            end
            set psm_index to 0
            while psm_index < psm_count
                if psm_lines[psm_index] is not psm_samples[psm_index] then
                    give back no
                end
                set psm_index to psm_index + 1
            end
        else
            set psm_slot to 0
            set psm_prev to -1
            while psm_slot < length(psm_samples) and psm_slot < MAX_PREFIX_SAMPLES
                set psm_pos to math.floor((psm_slot * (psm_count - 1)) / (MAX_PREFIX_SAMPLES - 1))
                if psm_pos is not psm_prev then
                    if psm_pos >= length(psm_lines) or psm_lines[psm_pos] is not psm_samples[psm_slot] then
                        give back no
                    end
                    set psm_prev to psm_pos
                end
                set psm_slot to psm_slot + 1
            end
            if psm_samples[0] is not psm_lines[0] or psm_samples[length(psm_samples) - 1] is not psm_lines[psm_count - 1] then
                give back no
            end
        end
        give back yes
    end
    to tailer_reset_prefix(trp_tailer)
        set trp_tailer.prefix_lanes to prefix_lanes_init()
        set trp_tailer.prefix_hash to prefix_lanes_encode(prefix_lanes_init())
        set trp_tailer.prefix_verified to yes
        set trp_tailer to prefix_signature(trp_tailer, [], 0)
        give back trp_tailer
    end
    to load_checkpoint_state(lcp_path, lcp_key_state)
        if not is_text(lcp_path) or lcp_path is "" then
            give back {ok: no, state: nothing, message: "no checkpoint path given"}
        end
        set lcp_safe to sanitize_display(lcp_path, 240)
        if path_parent_has_symlink(lcp_path) is yes then
            give back {ok: no, state: nothing, message: "checkpoint path is a symbolic link"}
        end
        if not is_record(lcp_key_state) or lcp_key_state.ok is not yes then
            set lcp_auth_message to "checkpoint authentication is unavailable"
            if is_record(lcp_key_state) and is_text(lcp_key_state.message) and lcp_key_state.message is not "" then
                set lcp_auth_message to lcp_key_state.message
            end
            give back {ok: no, state: nothing, message: lcp_auth_message}
        end
        set lcp_read to safe_read_regular(lcp_path, MAX_CHECKPOINT_BYTES, yes)
        if lcp_read.ok is no then
            if lcp_read.code is "missing" then
                give back {ok: no, state: nothing, message: "checkpoint not found: " + lcp_safe}
            end
            if lcp_read.code is "symlink" then
                give back {ok: no, state: nothing, message: "checkpoint path is a symbolic link"}
            end
            if lcp_read.code is "not_regular" then
                give back {ok: no, state: nothing, message: "checkpoint path is not a regular file"}
            end
            if lcp_read.code is "too_large" then
                give back {ok: no, state: nothing, message: "checkpoint is too large"}
            end
            if lcp_read.code is "changed" then
                give back {ok: no, state: nothing, message: "checkpoint changed while reading"}
            end
            give back {ok: no, state: nothing, message: "cannot read checkpoint: " + sanitize_display(lcp_read.message, 240)}
        end
        set lcp_text to lcp_read.text
        if lcp_text is "" then
            give back {ok: no, state: nothing, message: "checkpoint is empty"}
        end
        set lcp_lines to text.split(lcp_text, "\n")
        set lcp_index to 1
        while lcp_index < length(lcp_lines)
            if text.trim(lcp_lines[lcp_index]) is not "" then
                give back {ok: no, state: nothing, message: "checkpoint has trailing data"}
            end
            set lcp_index to lcp_index + 1
        end
        set lcp_loaded to load_payload_state(lcp_lines[0], lcp_key_state)
        if lcp_loaded.ok is no then
            give back {ok: no, state: nothing, message: lcp_loaded.message}
        end
        set lcp_state to lcp_loaded.payload
        if is_safe_int(record_field_value(lcp_state, "version", nothing)) is no or record_field_value(lcp_state, "version", nothing) is not CHECKPOINT_VERSION then
            give back {ok: no, state: nothing, message: "unsupported checkpoint version"}
        end
        set lcp_format to record_field_value(lcp_state, "format", nothing)
        if not is_text(lcp_format) or (lcp_format is not "combined" and lcp_format is not "common" and lcp_format is not "vhost") then
            give back {ok: no, state: nothing, message: "checkpoint metadata is invalid"}
        end
        set lcp_log_path to record_field_value(lcp_state, "log_path", nothing)
        if lcp_log_path is not nothing then
            if not is_text(lcp_log_path) or length(lcp_log_path) > 2048 then
                give back {ok: no, state: nothing, message: "checkpoint metadata is invalid"}
            end
        end
        set lcp_offset to record_field_value(lcp_state, "offset", nothing)
        if is_safe_int(lcp_offset) is no then
            give back {ok: no, state: nothing, message: "checkpoint offset is invalid"}
        end
        set lcp_acc to record_field_value(lcp_state, "acc", nothing)
        if accumulator_valid(lcp_acc) is no then
            give back {ok: no, state: nothing, message: "checkpoint accumulator is invalid"}
        end
        set lcp_valid_total to record_field_value(lcp_state, "valid_total", nothing)
        set lcp_invalid_total to record_field_value(lcp_state, "invalid_total", nothing)
        set lcp_bandwidth_total to record_field_value(lcp_state, "bandwidth_total", nothing)
        set lcp_rebuilds to record_field_value(lcp_state, "rebuilds", 0)
        set lcp_appended to record_field_value(lcp_state, "appended", 0)
        set lcp_checkpoint_saves to record_field_value(lcp_state, "checkpoint_saves", 0)
        set lcp_checkpoint_errors to record_field_value(lcp_state, "checkpoint_errors", 0)
        if is_safe_int(lcp_valid_total) is no or is_safe_int(lcp_invalid_total) is no or is_safe_int(lcp_bandwidth_total) is no or is_safe_int(lcp_rebuilds) is no or is_safe_int(lcp_appended) is no or is_safe_int(lcp_checkpoint_saves) is no or is_safe_int(lcp_checkpoint_errors) is no then
            give back {ok: no, state: nothing, message: "checkpoint totals are invalid"}
        end
        if lcp_acc.lines_consumed is not lcp_offset then
            give back {ok: no, state: nothing, message: "checkpoint offset is inconsistent with accumulator"}
        end
        if lcp_rebuilds is 0 then
            if lcp_valid_total is not lcp_acc.valid or lcp_invalid_total is not lcp_acc.invalid or lcp_bandwidth_total is not lcp_acc.bandwidth then
                give back {ok: no, state: nothing, message: "checkpoint totals are inconsistent with accumulator"}
            end
        else if lcp_valid_total < lcp_acc.valid or lcp_invalid_total < lcp_acc.invalid or lcp_bandwidth_total < lcp_acc.bandwidth then
            give back {ok: no, state: nothing, message: "checkpoint totals are inconsistent with accumulator"}
        end
        set lcp_prefix_hash to record_field_value(lcp_state, "prefix_hash", nothing)
        if not is_text(lcp_prefix_hash) or length(lcp_prefix_hash) is not 64 or not regex.is_match(lcp_prefix_hash, "^[0-9a-f]+$") then
            give back {ok: no, state: nothing, message: "checkpoint metadata is invalid"}
        end
        set lcp_empty_hash to lines_prefix_hash([], 0)
        if lcp_offset is 0 and lcp_prefix_hash is not lcp_empty_hash then
            give back {ok: no, state: nothing, message: "checkpoint prefix hash is inconsistent with offset"}
        end
        if lcp_offset > 0 and lcp_prefix_hash is lcp_empty_hash then
            give back {ok: no, state: nothing, message: "checkpoint prefix hash is inconsistent with offset"}
        end
        set lcp_prefix_lanes to prefix_lanes_decode(lcp_prefix_hash)
        if lcp_prefix_lanes is nothing or prefix_lanes_encode(lcp_prefix_lanes) is not lcp_prefix_hash then
            give back {ok: no, state: nothing, message: "checkpoint metadata is invalid"}
        end
        set lcp_acc to rebuild_accumulator_indexes(lcp_acc)
        set lcp_state.acc to lcp_acc
        if record_field_value(lcp_state, "appended", nothing) is nothing then
            set lcp_state.appended to 0
        end
        if record_field_value(lcp_state, "checkpoint_saves", nothing) is nothing then
            set lcp_state.checkpoint_saves to 0
        end
        if record_field_value(lcp_state, "checkpoint_errors", nothing) is nothing then
            set lcp_state.checkpoint_errors to 0
        end
        give back {ok: yes, state: lcp_state, message: ""}
    end
    to load_checkpoint(lcp_path)
        give back load_checkpoint_state(lcp_path, checkpoint_env_state())
    end
    to load_checkpoint_keyed(lcp_path, lcp_key)
        give back load_checkpoint_state(lcp_path, checkpoint_explicit_state(lcp_key))
    end
    to save_checkpoint_state(scp_path, scp_tailer, scp_key_state)
        if not is_text(scp_path) or scp_path is "" then
            give back {ok: no, message: "no checkpoint path given"}
        end
        set scp_safe to sanitize_display(scp_path, 240)
        if path_parent_has_symlink(scp_path) is yes then
            give back {ok: no, message: "cannot write checkpoint " + scp_safe + ": path is not a regular file"}
        end
        set scp_entry_stat to checkpoint_lstat(scp_path)
        if scp_entry_stat is not nothing and checkpoint_lstat_safe(scp_path) is no then
            give back {ok: no, message: "cannot write checkpoint " + scp_safe + ": path is not a regular file"}
        end
        if is_record(scp_tailer) then
            set scp_log to record_field_value(scp_tailer, "log_path", nothing)
            if paths_alias_safe(scp_path, scp_log) is yes then
                give back {ok: no, message: "refusing checkpoint path that aliases the input log"}
            end
        end
        if not is_record(scp_key_state) or scp_key_state.ok is not yes then
            set scp_key_message to "checkpoint authentication is unavailable"
            if is_record(scp_key_state) and is_text(scp_key_state.message) and scp_key_state.message is not "" then
                set scp_key_message to scp_key_state.message
            end
            give back {ok: no, message: "cannot write checkpoint " + scp_safe + ": " + scp_key_message}
        end
        set scp_formatted to format_checkpoint_state(checkpoint_payload(scp_tailer), scp_key_state)
        if scp_formatted.ok is no then
            give back {ok: no, message: "cannot write checkpoint " + scp_safe + ": " + sanitize_display(scp_formatted.message, 240)}
        end
        set scp_content to scp_formatted.content
        if length(bytes.from_text(scp_content)) > MAX_CHECKPOINT_BYTES then
            give back {ok: no, message: "cannot write checkpoint " + scp_safe + ": checkpoint is too large"}
        end
        set scp_lock_path to scp_path + ".lock"
        set scp_locked to no
        try
            set scp_locked to files.try_lock(scp_lock_path)
        catch scp_lock_error
            set scp_locked to no
        end
        if scp_locked is not yes then
            give back {ok: no, message: "cannot write checkpoint " + scp_safe + ": checkpoint is locked by another writer"}
        end
        // While holding the exclusive sidecar lock, refuse to replace a valid
        // checkpoint that has already advanced past this writer's offset.
        set scp_existing_offset to -1
        if files.exists(scp_path) is yes then
            set scp_existing to load_checkpoint_state(scp_path, scp_key_state)
            if scp_existing.ok is yes then
                set scp_existing_offset to record_field_value(scp_existing.state, "offset", -1)
            end
        end
        set scp_new_offset to record_field_value(scp_tailer, "offset", 0)
        if is_safe_int(scp_existing_offset) and is_safe_int(scp_new_offset) and scp_new_offset < scp_existing_offset then
            checkpoint_delete_quiet(scp_lock_path)
            give back {ok: no, message: "cannot write checkpoint " + scp_safe + ": stale checkpoint state for offset " + to_text(math.floor(scp_new_offset)) + " behind existing offset " + to_text(math.floor(scp_existing_offset))}
        end
        set scp_written to write_text_atomic_limited(scp_path, scp_content, "checkpoint ", MAX_CHECKPOINT_BYTES, "checkpoint")
        checkpoint_delete_quiet(scp_lock_path)
        if scp_written.ok is no then
            if text.contains(scp_written.message, "symbolic link") then
                set scp_written.message to text.replace(scp_written.message, "path is a symbolic link", "path is not a regular file")
            end
            give back {ok: no, message: scp_written.message}
        end
        give back {ok: yes, message: ""}
    end
    to save_checkpoint(scp_path, scp_tailer)
        give back save_checkpoint_state(scp_path, scp_tailer, checkpoint_env_state())
    end
    to save_checkpoint_keyed(scp_path, scp_tailer, scp_key)
        give back save_checkpoint_state(scp_path, scp_tailer, checkpoint_explicit_state(scp_key))
    end
    // ---- incremental file tailer ------------------------------------------
    to new_tailer(nwt_format, nwt_log, nwt_checkpoint)
        set nwt_empty_hash to lines_prefix_hash([], 0)
        give back {format: nwt_format, log_path: nwt_log, checkpoint_path: nwt_checkpoint, offset: 0, prefix_hash: nwt_empty_hash, prefix_lanes: prefix_lanes_init(), prefix_verified: yes, prefix_samples: [], prefix_first: "", prefix_q1: "", prefix_mid: "", prefix_q3: "", prefix_last: "", prefix_sig_count: 0, acc: empty_accumulator(0), stats: empty_stats(0), ingested: 0, appended: 0, rebuilds: 0, checkpoint_saves: 0, checkpoint_errors: 0, valid_total: 0, invalid_total: 0, bandwidth_total: 0, up: 1, last_error: "", last_refresh: "", started_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S")}
    end
    to open_tailer(opt_log, opt_format, opt_checkpoint)
        set opt_tailer to new_tailer(opt_format, opt_log, opt_checkpoint)
        if is_blank(opt_log) is yes then
            give back {ok: yes, tailer: opt_tailer, resumed: no, message: "no log file given"}
        end
        if not is_text(opt_checkpoint) or opt_checkpoint is "" then
            give back {ok: yes, tailer: opt_tailer, resumed: no, message: ""}
        end
        set opt_loaded to load_checkpoint(opt_checkpoint)
        if opt_loaded.ok is no then
            give back {ok: yes, tailer: opt_tailer, resumed: no, message: opt_loaded.message}
        end
        if opt_loaded.state.format is not opt_format then
            give back {ok: yes, tailer: opt_tailer, resumed: no, message: "checkpoint format does not match " + sanitize_display(opt_format, 40)}
        end
        set opt_loaded_log to record_field_value(opt_loaded.state, "log_path", nothing)
        if opt_loaded_log is not nothing and opt_loaded_log is not opt_log then
            give back {ok: yes, tailer: opt_tailer, resumed: no, message: "checkpoint log path does not match " + sanitize_display(opt_log, 200)}
        end
        set opt_lanes to prefix_lanes_decode(opt_loaded.state.prefix_hash)
        if opt_lanes is nothing then
            give back {ok: yes, tailer: opt_tailer, resumed: no, message: "checkpoint metadata is invalid"}
        end
        set opt_tailer.offset to math.floor(opt_loaded.state.offset)
        set opt_tailer.prefix_hash to opt_loaded.state.prefix_hash
        set opt_tailer.prefix_lanes to opt_lanes
        set opt_tailer.acc to rebuild_accumulator_indexes(opt_loaded.state.acc)
        set opt_tailer.ingested to opt_tailer.offset
        set opt_tailer.valid_total to opt_loaded.state.valid_total
        set opt_tailer.invalid_total to opt_loaded.state.invalid_total
        set opt_tailer.bandwidth_total to opt_loaded.state.bandwidth_total
        set opt_tailer.rebuilds to record_field_value(opt_loaded.state, "rebuilds", 0)
        set opt_tailer.appended to record_field_value(opt_loaded.state, "appended", 0)
        set opt_tailer.checkpoint_saves to record_field_value(opt_loaded.state, "checkpoint_saves", 0)
        set opt_tailer.checkpoint_errors to record_field_value(opt_loaded.state, "checkpoint_errors", 0)
        // Verify the checkpointed prefix against the current log before
        // exposing a resumed state; a mismatch is treated as a fresh start.
        set opt_read to safe_read_regular(opt_log, MAX_LOG_BYTES, yes)
        if opt_read.ok is yes then
            set opt_lines to complete_lines(opt_read.text)
            if opt_tailer.offset > length(opt_lines) then
                give back {ok: yes, tailer: new_tailer(opt_format, opt_log, opt_checkpoint), resumed: no, message: "checkpoint offset is beyond the current log"}
            end
            set opt_prefix_check to lines_prefix_hash(opt_lines, opt_tailer.offset)
            if opt_prefix_check is not opt_tailer.prefix_hash then
                give back {ok: yes, tailer: new_tailer(opt_format, opt_log, opt_checkpoint), resumed: no, message: "checkpoint does not match the current log"}
            end
            set opt_tailer.prefix_verified to yes
            set opt_tailer to prefix_signature(opt_tailer, opt_lines, opt_tailer.offset)
        else
            give back {ok: yes, tailer: new_tailer(opt_format, opt_log, opt_checkpoint), resumed: no, message: "cannot verify checkpoint against log: " + opt_read.message}
        end
        set opt_tailer.stats to finalize_accumulator(opt_tailer.acc)
        give back {ok: yes, tailer: opt_tailer, resumed: yes, message: ""}
    end
    to tailer_refresh(trf_tailer, trf_text)
        set trf_lines to complete_lines(trf_text)
        set trf_total to length(trf_lines)
        set trf_rebuilt to no
        set trf_processed to 0
        set trf_prior_offset to trf_tailer.offset
        set trf_invariant_ok to no
        set trf_acc_consumed to record_field_value(trf_tailer.acc, "lines_consumed", nothing)
        if is_safe_int(trf_acc_consumed) and trf_acc_consumed is trf_tailer.offset then
            set trf_invariant_ok to yes
        end
        if trf_invariant_ok is no then
            set trf_tailer.acc to empty_accumulator(0)
            set trf_tailer.offset to 0
            set trf_tailer to tailer_reset_prefix(trf_tailer)
            set trf_tailer.rebuilds to trf_tailer.rebuilds + 1
            set trf_rebuilt to yes
        else if trf_total < trf_tailer.offset then
            set trf_tailer.acc to empty_accumulator(0)
            set trf_tailer.offset to 0
            set trf_tailer to tailer_reset_prefix(trf_tailer)
            set trf_tailer.rebuilds to trf_tailer.rebuilds + 1
            set trf_rebuilt to yes
        else if trf_tailer.offset > 0 then
            // Always verify the complete old prefix against the log snapshot.
            // Prefix signature samples are only a diagnostic hint and must never
            // substitute for the full lane hash.
            set trf_check_hash to lines_prefix_hash(trf_lines, trf_tailer.offset)
            if trf_check_hash is not trf_tailer.prefix_hash then
                set trf_tailer.acc to empty_accumulator(0)
                set trf_tailer.offset to 0
                set trf_tailer to tailer_reset_prefix(trf_tailer)
                set trf_tailer.rebuilds to trf_tailer.rebuilds + 1
                set trf_rebuilt to yes
            else
                set trf_tailer.prefix_verified to yes
                set trf_tailer to prefix_signature(trf_tailer, trf_lines, trf_tailer.offset)
            end
        end
        if trf_tailer.offset is 0 and trf_tailer.prefix_verified is not yes then
            set trf_tailer to tailer_reset_prefix(trf_tailer)
        end
        set trf_added_valid to 0
        set trf_added_invalid to 0
        set trf_added_bandwidth to 0
        set trf_lanes to trf_tailer.prefix_lanes
        set trf_index to trf_tailer.offset
        while trf_index < trf_total
            set trf_before_valid to trf_tailer.acc.valid
            set trf_before_invalid to trf_tailer.acc.invalid
            set trf_before_bandwidth to trf_tailer.acc.bandwidth
            set trf_tailer.acc to accumulate_line(trf_tailer.acc, trf_lines[trf_index], trf_tailer.format)
            // A rebuild re-parses the surviving file or rotation snapshot. Lines
            // at indices below the prior offset were already represented in the
            // lifetime counters; only genuinely new lines advance those totals.
            if trf_rebuilt is no or trf_index >= trf_prior_offset then
                set trf_added_valid to trf_added_valid + (trf_tailer.acc.valid - trf_before_valid)
                set trf_added_invalid to trf_added_invalid + (trf_tailer.acc.invalid - trf_before_invalid)
                set trf_added_bandwidth to trf_added_bandwidth + (trf_tailer.acc.bandwidth - trf_before_bandwidth)
            end
            set trf_lanes to prefix_lanes_update(trf_lanes, trf_lines[trf_index])
            set trf_tailer.ingested to saturated_add(trf_tailer.ingested, 1)
            set trf_processed to trf_processed + 1
            set trf_index to trf_index + 1
        end
        set trf_tailer.prefix_lanes to trf_lanes
        set trf_tailer.prefix_hash to prefix_lanes_encode(trf_lanes)
        set trf_tailer.prefix_verified to yes
        set trf_tailer to prefix_signature(trf_tailer, trf_lines, trf_total)
        set trf_tailer.offset to trf_total
        set trf_tailer.appended to saturated_add(trf_tailer.appended, trf_processed)
        if trf_added_valid > 0 then
            set trf_tailer.valid_total to saturated_add(trf_tailer.valid_total, trf_added_valid)
        end
        if trf_added_invalid > 0 then
            set trf_tailer.invalid_total to saturated_add(trf_tailer.invalid_total, trf_added_invalid)
        end
        if trf_added_bandwidth > 0 then
            set trf_tailer.bandwidth_total to saturated_add(trf_tailer.bandwidth_total, trf_added_bandwidth)
        end
        set trf_tailer.stats to finalize_accumulator(trf_tailer.acc)
        set trf_tailer.last_refresh to time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S")
        give back {tailer: trf_tailer, appended: trf_processed, rebuilt: trf_rebuilt}
    end
    to tailer_text(txt_tailer)
        if not is_text(txt_tailer.log_path) or txt_tailer.log_path is "" then
            give back {ok: no, text: "", message: "no log file given"}
        end
        set txt_safe to sanitize_display(txt_tailer.log_path, 240)
        set txt_read to safe_read_regular(txt_tailer.log_path, MAX_LOG_BYTES, yes)
        if txt_read.ok is no then
            if txt_read.code is "missing" then
                give back {ok: no, text: "", message: "log file not found: " + txt_safe}
            end
            if txt_read.code is "too_large" then
                give back {ok: no, text: "", message: "log file is too large: " + txt_safe}
            end
            if txt_read.code is "symlink" or txt_read.code is "not_regular" then
                give back {ok: no, text: "", message: "log file is not a regular file: " + txt_safe}
            end
            if txt_read.code is "changed" then
                give back {ok: no, text: "", message: "log file changed while reading: " + txt_safe}
            end
            give back {ok: no, text: "", message: "cannot read " + txt_safe + ": " + sanitize_display(txt_read.message, 240)}
        end
        give back {ok: yes, text: txt_read.text, message: ""}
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
        set tcp_pending to tcp_tailer
        set tcp_pending.checkpoint_saves to saturated_add(tcp_tailer.checkpoint_saves, 1)
        set tcp_saved to save_checkpoint(tcp_tailer.checkpoint_path, tcp_pending)
        if tcp_saved.ok is yes then
            set tcp_tailer.checkpoint_saves to tcp_pending.checkpoint_saves
        else
            set tcp_tailer.checkpoint_errors to saturated_add(tcp_tailer.checkpoint_errors, 1)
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
        set ron_validate to validate_io_paths(ron_options, no)
        if ron_validate.ok is no then
            console.error("Error: " + ron_validate.message)
            give back {ok: no, message: ron_validate.message}
        end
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
                say "Wrote HTML dashboard to " + sanitize_display(ron_options.html, 240)
            end
        end
        give back {ok: ron_ok, message: ron_message}
    end
    to run_tui(rtu_options)
        if is_blank(rtu_options.log) is yes then
            console.error("Error: --log FILE is required for the TUI.")
            give back {ok: no, message: "--log FILE is required for the TUI."}
        end
        if rtu_options.checkpoint is nothing then
            set rtu_checkpoint to default_checkpoint_path(rtu_options.log)
        else
            set rtu_checkpoint to rtu_options.checkpoint
        end
        set rtu_options.checkpoint to rtu_checkpoint
        set rtu_validate to validate_io_paths(rtu_options, yes)
        if rtu_validate.ok is no then
            console.error("Error: " + rtu_validate.message)
            give back {ok: no, message: rtu_validate.message}
        end
        set rtu_open to open_tailer(rtu_options.log, rtu_options.format, rtu_checkpoint)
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
            if rtu_saved.ok is no and rtu_saved.message is not "no checkpoint path" then
                if text.contains(rtu_saved.message, "checkpoint is too large") then
                    console.error("Warning: " + rtu_saved.message + " (continuing without checkpoint updates)")
                else
                    console.error("Error: " + rtu_saved.message)
                    give back {ok: no, message: rtu_saved.message}
                end
            end
            if rtu_options.metrics is not nothing then
                set rtu_metrics to write_metrics(rtu_options.metrics, rtu_tailer.stats, rtu_tailer)
                if rtu_metrics.ok is no then
                    console.error("Error: " + rtu_metrics.message)
                    give back {ok: no, message: rtu_metrics.message}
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
    to serve_flush_due(sfd_now, sfd_last)
        if is_finite_number(sfd_now) is no or is_finite_number(sfd_last) is no then
            give back no
        end
        give back sfd_now - sfd_last >= SERVE_FLUSH_SECONDS
    end
    to run_server(rsv_options)
        set rsv_validate to validate_io_paths(rsv_options, no)
        if rsv_validate.ok is no then
            console.error("Error: " + rsv_validate.message)
            give back {ok: no, message: rsv_validate.message}
        end
        set rsv_acc to empty_accumulator(0)
        if rsv_options.log is not nothing then
            set rsv_seed to read_log_lines(rsv_options.log)
            if rsv_seed.ok is no then
                console.error("Error: " + rsv_seed.message)
                give back {ok: no, message: rsv_seed.message}
            end
            for each rsv_seed_line in rsv_seed.lines
                set rsv_acc to accumulate_line(rsv_acc, rsv_seed_line, rsv_options.format)
            end
        end
        if rsv_options.out is nothing then
            set rsv_failed to no
            set rsv_fail_message to ""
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
                    set rsv_failed to yes
                    set rsv_fail_message to rsv_metrics.message
                end
            end
            say render_html(rsv_stats, rsv_options)
            if rsv_failed is yes then
                give back {ok: no, message: rsv_fail_message}
            end
            give back {ok: yes, message: ""}
        end
        set rsv_stats to finalize_accumulator(rsv_acc)
        set rsv_write to write_html(rsv_options.out, rsv_stats, rsv_options)
        if rsv_write.ok is no then
            console.error("Error: " + rsv_write.message)
            give back {ok: no, message: rsv_write.message}
        end
        if rsv_options.metrics is not nothing then
            set rsv_metrics to write_metrics(rsv_options.metrics, rsv_stats, {offset: 0, appended: 0, rebuilds: 0, checkpoint_saves: 0, checkpoint_errors: 0, up: 1})
            if rsv_metrics.ok is no then
                console.error("Error: " + rsv_metrics.message)
                give back {ok: no, message: rsv_metrics.message}
            end
        end
        say "Serving dashboard to " + sanitize_display(rsv_options.out, 240) + " (stdin line stream; Ctrl-D to stop)."
        set rsv_failed to no
        set rsv_fail_message to ""
        set rsv_pending to 0
        set rsv_last_flush to time.now().seconds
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
                set rsv_pending to rsv_pending + 1
                set rsv_now to time.now().seconds
                if serve_flush_due(rsv_now, rsv_last_flush) is yes then
                    set rsv_stats to finalize_accumulator(rsv_acc)
                    set rsv_write to write_html(rsv_options.out, rsv_stats, rsv_options)
                    if rsv_write.ok is no then
                        console.error("Error: " + rsv_write.message)
                        if rsv_failed is no then
                            set rsv_failed to yes
                            set rsv_fail_message to rsv_write.message
                        end
                    end
                    if rsv_options.metrics is not nothing then
                        set rsv_metrics to write_metrics(rsv_options.metrics, rsv_stats, {offset: 0, appended: 0, rebuilds: 0, checkpoint_saves: 0, checkpoint_errors: 0, up: 1})
                        if rsv_metrics.ok is no then
                            console.error("Error: " + rsv_metrics.message)
                            if rsv_failed is no then
                                set rsv_failed to yes
                                set rsv_fail_message to rsv_metrics.message
                            end
                        end
                    end
                    set rsv_pending to 0
                    set rsv_last_flush to rsv_now
                end
            end
        end
        if rsv_pending > 0 and rsv_failed is no then
            set rsv_stats to finalize_accumulator(rsv_acc)
            set rsv_write to write_html(rsv_options.out, rsv_stats, rsv_options)
            if rsv_write.ok is no then
                console.error("Error: " + rsv_write.message)
                set rsv_failed to yes
                set rsv_fail_message to rsv_write.message
            end
            if rsv_options.metrics is not nothing then
                set rsv_metrics to write_metrics(rsv_options.metrics, rsv_stats, {offset: 0, appended: 0, rebuilds: 0, checkpoint_saves: 0, checkpoint_errors: 0, up: 1})
                if rsv_metrics.ok is no then
                    console.error("Error: " + rsv_metrics.message)
                    if rsv_failed is no then
                        set rsv_failed to yes
                        set rsv_fail_message to rsv_metrics.message
                    end
                end
            end
        end
        if rsv_failed is yes then
            give back {ok: no, message: rsv_fail_message}
        end
        give back {ok: yes, message: ""}
    end
    to follow_interval(fiv_options)
        set fiv_interval to 1
        set fiv_max to 0
        if is_record(fiv_options) then
            set fiv_interval to number_or(fiv_options.interval, 1)
            set fiv_max to number_or(fiv_options.max_refreshes, 0)
        end
        if is_finite_number(fiv_interval) is no then
            set fiv_interval to 1
        end
        if fiv_interval < 0 then
            set fiv_interval to 0
        end
        if fiv_interval > 86400 then
            set fiv_interval to 86400
        end
        if fiv_interval < 1 and fiv_max is 0 then
            set fiv_interval to 1
        end
        give back fiv_interval
    end
    to run_follow(rfl_options)
        if is_blank(rfl_options.log) is yes then
            console.error("Error: --log FILE is required for --follow.")
            give back {ok: no, message: "--log FILE is required for --follow."}
        end
        set rfl_checkpoint to rfl_options.checkpoint
        if rfl_checkpoint is nothing then
            set rfl_checkpoint to default_checkpoint_path(rfl_options.log)
        end
        if rfl_options.html is nothing and rfl_options.out is not nothing then
            set rfl_options.html to rfl_options.out
        end
        set rfl_validate_options to {log: rfl_options.log, checkpoint: rfl_checkpoint, html: rfl_options.html, out: rfl_options.out, metrics: rfl_options.metrics}
        set rfl_validate to validate_io_paths(rfl_validate_options, yes)
        if rfl_validate.ok is no then
            console.error("Error: " + rfl_validate.message)
            give back {ok: no, message: rfl_validate.message}
        end
        set rfl_open to open_tailer(rfl_options.log, rfl_options.format, rfl_checkpoint)
        set rfl_tailer to rfl_open.tailer
        if rfl_open.resumed is yes then
            say "Resumed from checkpoint at line " + to_text(rfl_tailer.offset) + "."
        else if rfl_open.message is not "" then
            say "Starting fresh (" + rfl_open.message + ")."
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
                if text.contains(rfl_saved.message, "checkpoint is too large") then
                    if rfl_warned is no then
                        console.error("Warning: " + rfl_saved.message + " (continuing without checkpoint updates)")
                        set rfl_warned to yes
                    end
                else
                    console.error("Error: " + rfl_saved.message)
                    give back {ok: no, message: rfl_saved.message}
                end
            end
            if rfl_options.html is not nothing then
                set rfl_write to write_html(rfl_options.html, rfl_tailer.stats, rfl_options)
                if rfl_write.ok is no then
                    console.error("Error: " + rfl_write.message)
                    give back {ok: no, message: rfl_write.message}
                end
            end
            if rfl_options.metrics is not nothing then
                set rfl_metrics to write_metrics(rfl_options.metrics, rfl_tailer.stats, rfl_tailer)
                if rfl_metrics.ok is no then
                    console.error("Error: " + rfl_metrics.message)
                    give back {ok: no, message: rfl_metrics.message}
                end
            end
            set rfl_rounds to rfl_rounds + 1
            set rfl_max to number_or(rfl_options.max_refreshes, 0)
            if rfl_max > 0 and rfl_rounds >= rfl_max then
                break
            end
            if rfl_interval > 0 then
                time.sleep(rfl_interval)
            end
        end
        give back {ok: yes, message: ""}
    end
    to exit_code_for(ecf_result)
        if not is_record(ecf_result) then
            give back 1
        end
        set ecf_ok to record_field_value(ecf_result, "ok", no)
        if ecf_ok is not yes then
            give back 1
        end
        give back 0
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
            give back run_server(mna_options)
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
