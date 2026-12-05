constant LN_RESET to "\u001b[0m"
constant LN_DIM to "\u001b[2m"
constant LN_RED to "\u001b[1;31m"
constant LN_YELLOW to "\u001b[1;33m"
constant LN_GREEN to "\u001b[1;32m"
constant LN_CYAN to "\u001b[1;36m"
constant LN_MAGENTA to "\u001b[1;35m"
constant LN_GRAY to "\u001b[2;37m"

constant LN_LEX_LEVELS to ["TRACE", "DEBUG", "INFO", "NOTICE", "WARN", "ERROR", "CRITICAL", "FATAL"]
constant LN_DEFAULT_COLUMNS to ["line", "timestamp", "level", "logger", "message"]
constant LN_ENTRY_ALIASES to ["timestamp", "time", "ts", "@timestamp", "datetime", "date", "level", "severity", "lvl", "loglevel", "log.level", "message", "msg", "text", "event", "logger", "service", "source", "component", "name"]

to ln_char_at(value, index)
    if index < 0 or index >= length(value) then
        give back ""
    end
    give back text.slice(value, index, 1)
end

to ln_list_at(values, index)
    if not is_list(values) then
        give back nothing
    end
    if index < 0 or index >= length(values) then
        give back nothing
    end
    give back values[index]
end

to ln_token_kind(tokens, index)
    set ltk_token to ln_list_at(tokens, index)
    if not is_record(ltk_token) then
        give back ""
    end
    give back ltk_token.kind
end

to ln_token_text(tokens, index)
    set ltt_token to ln_list_at(tokens, index)
    if not is_record(ltt_token) then
        give back ""
    end
    give back ltt_token.text
end

to ln_is_digit_char(value)
    if length(value) is not 1 then
        give back no
    end
    give back text.index_of("0123456789", value) is not nothing
end

to ln_is_alpha_char(value)
    if length(value) is not 1 then
        give back no
    end
    give back text.index_of("abcdefghijklmnopqrstuvwxyz", lowercase(value)) is not nothing
end

to ln_repeat(value, count)
    set lr_out to ""
    set lr_i to 0
    while lr_i < count
        set lr_out to lr_out + value
        set lr_i to lr_i + 1
    end
    give back lr_out
end

to ln_pad_right(value, width)
    set lpr_out to to_text(value)
    while length(lpr_out) < width
        set lpr_out to lpr_out + " "
    end
    give back lpr_out
end

to ln_pad_left(value, width)
    set lpl_out to to_text(value)
    while length(lpl_out) < width
        set lpl_out to " " + lpl_out
    end
    give back lpl_out
end

to ln_display(value)
    set ld_out to to_text(value)
    set ld_out to text.replace(ld_out, "\r", " ")
    set ld_out to text.replace(ld_out, "\n", " ")
    set ld_out to text.replace(ld_out, "\t", " ")
    give back ld_out
end

to ln_split_lines(value)
    set lsl_text to to_text(value)
    set lsl_text to text.replace(lsl_text, "\r\n", "\n")
    set lsl_text to text.replace(lsl_text, "\r", "\n")
    set lsl_parts to text.split(lsl_text, "\n")
    if length(lsl_parts) > 0 then
        if lsl_parts[length(lsl_parts) - 1] is "" then
            set lsl_parts to take(lsl_parts, length(lsl_parts) - 1)
        end
    end
    give back lsl_parts
end

to ln_record_get(rec, name, fallback)
    if not is_record(rec) then
        give back fallback
    end
    set lrg_wanted to lowercase(to_text(name))
    for each lrg_key in keys(rec)
        if lowercase(lrg_key) is lrg_wanted then
            give back collections.field(rec, lrg_key)
        end
    end
    give back fallback
end

to ln_record_get_any(rec, names, fallback)
    if not is_record(rec) then
        give back fallback
    end
    for each lrga_name in names
        set lrga_value to ln_record_get(rec, lrga_name, nothing)
        if lrga_value is not nothing then
            give back lrga_value
        end
    end
    give back fallback
end

to ln_record_has(rec, name)
    if not is_record(rec) then
        give back no
    end
    set lrh_wanted to lowercase(to_text(name))
    for each lrh_key in keys(rec)
        if lowercase(lrh_key) is lrh_wanted then
            give back yes
        end
    end
    give back no
end

to ln_list_has(values, wanted)
    if not is_list(values) then
        give back no
    end
    for each lh_value in values
        if lh_value is wanted then
            give back yes
        end
    end
    give back no
end

to ln_pairs_put(pairs, key, value)
    set lpp_out to []
    set lpp_found to no
    for each lpp_pair in pairs
        if lpp_pair.key is key then
            if lpp_found is no then
                set lpp_out to push(lpp_out, {key: key, value: to_text(value)})
                set lpp_found to yes
            end
        else
            set lpp_out to push(lpp_out, lpp_pair)
        end
    end
    if lpp_found is no then
        set lpp_out to push(lpp_out, {key: key, value: to_text(value)})
    end
    give back lpp_out
end

to ln_pairs_get(pairs, name)
    set lpg_wanted to lowercase(to_text(name))
    for each lpg_pair in pairs
        if lowercase(lpg_pair.key) is lpg_wanted then
            give back lpg_pair.value
        end
    end
    give back nothing
end

to ln_pairs_has(pairs, name)
    set lph_wanted to lowercase(to_text(name))
    for each lph_pair in pairs
        if lowercase(lph_pair.key) is lph_wanted then
            give back yes
        end
    end
    give back no
end

to ln_normalize_level(value)
    set lnl_text to uppercase(trim(to_text(value)))
    if lnl_text is "WARNING" then
        give back "WARN"
    end
    if lnl_text is "ERR" then
        give back "ERROR"
    end
    if lnl_text is "CRIT" then
        give back "CRITICAL"
    end
    if lnl_text is "EMERG" or lnl_text is "EMERGENCY" or lnl_text is "PANIC" then
        give back "FATAL"
    end
    if lnl_text is "INFORMATION" then
        give back "INFO"
    end
    if lnl_text is "TRACE" or lnl_text is "DEBUG" or lnl_text is "INFO" or lnl_text is "NOTICE" or lnl_text is "WARN" or lnl_text is "ERROR" or lnl_text is "CRITICAL" or lnl_text is "FATAL" then
        give back lnl_text
    end
    give back "UNKNOWN"
end

to ln_normalize_levels(value)
    set lnls_out to []
    if is_list(value) then
        for each lnls_item in value
            set lnls_level to ln_normalize_level(lnls_item)
            if lnls_level is not "UNKNOWN" and ln_list_has(lnls_out, lnls_level) is no then
                set lnls_out to push(lnls_out, lnls_level)
            end
        end
        give back lnls_out
    end
    for each lnls_part in text.split(to_text(value), ",")
        set lnls_level to ln_normalize_level(lnls_part)
        if lnls_level is not "UNKNOWN" and ln_list_has(lnls_out, lnls_level) is no then
            set lnls_out to push(lnls_out, lnls_level)
        end
    end
    give back lnls_out
end

to ln_trim_delimiters(value)
    set ltd_index to 0
    while ltd_index < length(value)
        set ltd_char to ln_char_at(value, ltd_index)
        if ltd_char is " " or ltd_char is "\t" or ltd_char is "[" or ltd_char is "]" or ltd_char is "(" or ltd_char is ")" or ltd_char is "-" or ltd_char is ":" or ltd_char is "|" or ltd_char is "," then
            set ltd_index to ltd_index + 1
        else
            break
        end
    end
    give back text.slice(value, ltd_index, length(value) - ltd_index)
end

to ln_match_timestamp(value)
    set lmt_iso to regex.match(value, "^([0-9]+)-([0-9]+)-([0-9]+)[ T]([0-9]+):([0-9]+):([0-9]+)([,][0-9]+)?")
    if lmt_iso is not nothing then
        give back {found: yes, text: lmt_iso.groups[0]}
    end
    set lmt_syslog to regex.match(value, "^(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[ ]+([0-9]+)[ ]([0-9]+):([0-9]+):([0-9]+)")
    if lmt_syslog is not nothing then
        give back {found: yes, text: lmt_syslog.groups[0]}
    end
    set lmt_clock to regex.match(value, "^([0-9]+):([0-9]+):([0-9]+)([,][0-9]+)?")
    if lmt_clock is not nothing then
        give back {found: yes, text: lmt_clock.groups[0]}
    end
    give back {found: no, text: ""}
end

to ln_bracket_level(value)
    set lbl_match to regex.match(value, "^\\[([A-Za-z]+)\\]")
    if lbl_match is not nothing then
        set lbl_level to ln_normalize_level(lbl_match.groups[1])
        if lbl_level is not "UNKNOWN" then
            return {found: yes, text: lbl_level, rest: text.slice(value, length(lbl_match.groups[0]), length(value) - length(lbl_match.groups[0]))}
        end
    end
    give back {found: no, text: "", rest: value}
end

to ln_token_level(value)
    set ltl_match to regex.match(value, "^([A-Za-z]+)")
    if ltl_match is not nothing then
        set ltl_level to ln_normalize_level(ltl_match.groups[1])
        if ltl_level is not "UNKNOWN" then
            give back {found: yes, text: ltl_level, rest: text.slice(value, length(ltl_match.groups[0]), length(value) - length(ltl_match.groups[0]))}
        end
    end
    give back {found: no, text: "", rest: value}
end

to ln_level_anywhere(value)
    set lla_upper to uppercase(value)
    for each lla_level in LN_LEX_LEVELS
        set lla_bracket to "[" + lla_level + "]"
        if contains(lla_upper, lla_bracket) then
            give back lla_level
        end
        if contains(" " + lla_upper + " ", " " + lla_level + " ") then
            give back lla_level
        end
    end
    if contains(" " + lla_upper + " ", " WARNING ") then
        give back "WARN"
    end
    if contains(" " + lla_upper + " ", " ERR ") then
        give back "ERROR"
    end
    give back "UNKNOWN"
end

to ln_extract_logger(value)
    set lel_rest to value
    if starts_with(lel_rest, "[") then
        set lel_match to regex.match(lel_rest, "^\\[([A-Za-z0-9_.\\/-]+)\\][ ]*(.*)$")
        if lel_match is not nothing then
            give back {logger: lel_match.groups[1], message: lel_match.groups[2]}
        end
    end
    set lel_colon to regex.match(lel_rest, "^([A-Za-z0-9_.\\/-]+)[ ]*:[ ]+(.*)$")
    if lel_colon is not nothing then
        give back {logger: lel_colon.groups[1], message: lel_colon.groups[2]}
    end
    set lel_dash to regex.match(lel_rest, "^([A-Za-z0-9_.\\/-]+)[ ]+-[ ]+(.*)$")
    if lel_dash is not nothing then
        give back {logger: lel_dash.groups[1], message: lel_dash.groups[2]}
    end
    give back {logger: "", message: lel_rest}
end

to ln_extract_pairs(value)
    set lep_pairs to []
    set lep_word to ""
    set lep_quote to ""
    set lep_i to 0
    while lep_i <= length(value)
        set lep_char to ""
        if lep_i < length(value) then
            set lep_char to ln_char_at(value, lep_i)
        end
        if lep_i is length(value) or lep_char is " " or lep_char is "\t" then
            set lep_eq to text.index_of(lep_word, "=")
            if lep_eq is not nothing then
                if lep_eq > 0 and lep_eq < length(lep_word) - 1 then
                    set lep_key to text.slice(lep_word, 0, lep_eq)
                    set lep_val to text.slice(lep_word, lep_eq + 1, length(lep_word) - lep_eq - 1)
                    set lep_key_match to regex.match(lep_key, "^[A-Za-z_][A-Za-z0-9_.-]*$")
                    if lep_key_match is not nothing then
                        set lep_pairs to ln_pairs_put(lep_pairs, lep_key, lep_val)
                    end
                end
            end
            set lep_word to ""
        else
            set lep_word to lep_word + lep_char
        end
        set lep_i to lep_i + 1
    end
    give back lep_pairs
end

to ln_json_fields(rec)
    set ljf_fields to []
    for each ljf_key in keys(rec)
        set ljf_lower to lowercase(ljf_key)
        if ln_list_has(LN_ENTRY_ALIASES, ljf_lower) is no then
            set ljf_value to collections.field(rec, ljf_key)
            set ljf_text to ""
            if is_record(ljf_value) or is_list(ljf_value) then
                set ljf_text to json.stringify(ljf_value)
            else if ljf_value is nothing then
                set ljf_text to ""
            else
                set ljf_text to to_text(ljf_value)
            end
            set ljf_fields to ln_pairs_put(ljf_fields, ljf_key, ljf_text)
        end
    end
    give back sort(ljf_fields, "key")
end

to ln_json_entry(raw, number, source)
    set lje_parsed to nothing
    try
        set lje_parsed to json.parse(raw)
    catch lje_error
        set lje_parsed to nothing
    end
    if not is_record(lje_parsed) then
        give back nothing
    end
    set lje_timestamp to ln_record_get_any(lje_parsed, ["timestamp", "time", "ts", "@timestamp", "datetime", "date"], "")
    set lje_level_text to ln_record_get_any(lje_parsed, ["level", "severity", "lvl", "loglevel", "log.level"], "")
    set lje_level to ln_normalize_level(lje_level_text)
    set lje_logger to ln_record_get_any(lje_parsed, ["logger", "service", "source", "component", "name"], "")
    set lje_message to ln_record_get_any(lje_parsed, ["message", "msg", "text", "event"], "")
    if lje_level is "UNKNOWN" then
        set lje_level to ln_level_anywhere(to_text(lje_message) + " " + raw)
    end
    if to_text(lje_message) is "" then
        set lje_message to raw
    end
    give back {number: number, raw: raw, timestamp: to_text(lje_timestamp), level: lje_level, logger: to_text(lje_logger), message: to_text(lje_message), fields: ln_json_fields(lje_parsed), source: source}
end

to ln_parse_line(raw, number, source)
    set lpl_trimmed to trim(raw)
    if starts_with(lpl_trimmed, "{") then
        set lpl_json to ln_json_entry(lpl_trimmed, number, source)
        if lpl_json is not nothing then
            give back lpl_json
        end
    end
    set lpl_scan to trim(raw)
    set lpl_timestamp to ""
    set lpl_ts to ln_match_timestamp(lpl_scan)
    if lpl_ts.found is yes then
        set lpl_timestamp to lpl_ts.text
        set lpl_scan to text.slice(lpl_scan, length(lpl_ts.text), length(lpl_scan) - length(lpl_ts.text))
        set lpl_scan to ln_trim_delimiters(lpl_scan)
    end
    set lpl_level to "UNKNOWN"
    set lpl_bracket to ln_bracket_level(lpl_scan)
    if lpl_bracket.found is yes then
        set lpl_level to lpl_bracket.text
        set lpl_scan to ln_trim_delimiters(lpl_bracket.rest)
    else
        set lpl_token to ln_token_level(lpl_scan)
        if lpl_token.found is yes then
            set lpl_level to lpl_token.text
            set lpl_scan to ln_trim_delimiters(lpl_token.rest)
        else
            set lpl_level to ln_level_anywhere(lpl_scan)
        end
    end
    set lpl_logger to ""
    set lpl_message to lpl_scan
    set lpl_split to ln_extract_logger(lpl_scan)
    set lpl_logger to lpl_split.logger
    set lpl_message to lpl_split.message
    if lpl_message is "" then
        set lpl_message to lpl_scan
    end
    give back {number: number, raw: raw, timestamp: lpl_timestamp, level: lpl_level, logger: lpl_logger, message: lpl_message, fields: ln_extract_pairs(lpl_message), source: source}
end

to ln_parse_log(text, source)
    set lpln_lines to ln_split_lines(text)
    set lpln_entries to []
    set lpln_i to 0
    while lpln_i < length(lpln_lines)
        set lpln_entries to push(lpln_entries, ln_parse_line(lpln_lines[lpln_i], lpln_i + 1, source))
        set lpln_i to lpln_i + 1
    end
    give back lpln_entries
end

to ln_parse_file(path)
    set lpf_text to ""
    try
        set lpf_text to files.read(path)
    catch lpf_error
        give back {ok: no, entries: [], message: "Cannot read " + path + ": " + to_text(lpf_error)}
    end
    give back {ok: yes, entries: ln_parse_log(lpf_text, path), message: ""}
end

to ln_load_files(paths)
    set llf_entries to []
    for each llf_path in paths
        set llf_file to ln_parse_file(llf_path)
        if llf_file.ok is no then
            give back {ok: no, entries: llf_entries, message: llf_file.message}
        end
        for each llf_entry in llf_file.entries
            set llf_entries to push(llf_entries, llf_entry)
        end
    end
    give back {ok: yes, entries: llf_entries, message: ""}
end

to ln_entry_field(entry, name)
    set lef_lower to lowercase(to_text(name))
    if lef_lower is "line" or lef_lower is "number" or lef_lower is "lineno" then
        give back to_text(entry.number)
    end
    if lef_lower is "timestamp" or lef_lower is "time" or lef_lower is "ts" then
        give back entry.timestamp
    end
    if lef_lower is "level" or lef_lower is "severity" then
        give back entry.level
    end
    if lef_lower is "logger" or lef_lower is "service" or lef_lower is "component" then
        give back entry.logger
    end
    if lef_lower is "message" or lef_lower is "msg" or lef_lower is "text" then
        give back entry.message
    end
    if lef_lower is "raw" or lef_lower is "line_text" then
        give back entry.raw
    end
    if lef_lower is "source" or lef_lower is "file" then
        give back entry.source
    end
    set lef_value to ln_pairs_get(entry.fields, name)
    if lef_value is nothing then
        give back ""
    end
    give back lef_value
end

to ln_entry_has_field(entry, name)
    set lehf_lower to lowercase(to_text(name))
    if lehf_lower is "line" or lehf_lower is "number" or lehf_lower is "timestamp" or lehf_lower is "time" or lehf_lower is "level" or lehf_lower is "logger" or lehf_lower is "message" or lehf_lower is "raw" or lehf_lower is "source" then
        give back yes
    end
    give back ln_pairs_has(entry.fields, name)
end

to ln_number_value(value)
    if is_number(value) then
        give back value
    end
    set lnv_text to trim(to_text(value))
    if lnv_text is "" then
        give back nothing
    end
    set lnv_result to nothing
    try
        set lnv_result to to_number(lnv_text)
    catch lnv_error
        set lnv_result to nothing
    end
    give back lnv_result
end

to ln_compare_text(left, right)
    set lct_a to ln_number_value(left)
    set lct_b to ln_number_value(right)
    if lct_a is not nothing and lct_b is not nothing then
        if lct_a < lct_b then
            give back -1
        end
        if lct_a > lct_b then
            give back 1
        end
        give back 0
    end
    set lct_left to lowercase(to_text(left))
    set lct_right to lowercase(to_text(right))
    if lct_left is lct_right then
        give back 0
    end
    set lct_pair to sort([lct_left, lct_right])
    if lct_pair[0] is lct_left then
        give back -1
    end
    give back 1
end

to ln_text_equals(left, right)
    if to_text(left) is to_text(right) then
        give back yes
    end
    if lowercase(to_text(left)) is lowercase(to_text(right)) then
        give back yes
    end
    set lte_a to ln_number_value(left)
    set lte_b to ln_number_value(right)
    if lte_a is not nothing and lte_b is not nothing then
        give back lte_a is lte_b
    end
    give back no
end

to ln_safe_regex(pattern, value)
    if to_text(pattern) is "" then
        give back no
    end
    try
        give back regex.is_match(value, pattern)
    catch lnr_error
        give back no
    end
end

to ln_field_operator(actual, operator, wanted)
    set lfo_op to lowercase(trim(to_text(operator)))
    if lfo_op is "" or lfo_op is "equals" or lfo_op is "equal" or lfo_op is "is" or lfo_op is "=" or lfo_op is "==" then
        give back ln_text_equals(actual, wanted)
    end
    if lfo_op is "not equals" or lfo_op is "not equal" or lfo_op is "is not" or lfo_op is "!=" then
        give back not ln_text_equals(actual, wanted)
    end
    if lfo_op is "contains" then
        give back contains(lowercase(to_text(actual)), lowercase(to_text(wanted)))
    end
    if lfo_op is "starts with" or lfo_op is "prefix" then
        give back starts_with(lowercase(to_text(actual)), lowercase(to_text(wanted)))
    end
    if lfo_op is "ends with" or lfo_op is "suffix" then
        give back ends_with(lowercase(to_text(actual)), lowercase(to_text(wanted)))
    end
    if lfo_op is "empty" then
        give back to_text(actual) is ""
    end
    if lfo_op is "not empty" then
        give back to_text(actual) is not ""
    end
    if lfo_op is "matches" or lfo_op is "regex" then
        give back ln_safe_regex(wanted, to_text(actual))
    end
    if lfo_op is ">" or lfo_op is "gt" or lfo_op is "greater than" then
        give back ln_compare_text(actual, wanted) > 0
    end
    if lfo_op is ">=" or lfo_op is "gte" or lfo_op is "greater or equal" then
        give back ln_compare_text(actual, wanted) >= 0
    end
    if lfo_op is "<" or lfo_op is "lt" or lfo_op is "less than" then
        give back ln_compare_text(actual, wanted) < 0
    end
    if lfo_op is "<=" or lfo_op is "lte" or lfo_op is "less or equal" then
        give back ln_compare_text(actual, wanted) <= 0
    end
    give back no
end

to ln_filter_entry(entry, filter)
    set lfe_match to yes
    set lfe_levels to ln_record_get(filter, "levels", [])
    if is_text(lfe_levels) then
        set lfe_levels to ln_normalize_levels(lfe_levels)
    end
    if length(lfe_levels) > 0 and ln_list_has(lfe_levels, entry.level) is no then
        set lfe_match to no
    end
    set lfe_text to ln_record_get(filter, "text", "")
    if lfe_text is not "" and contains(lowercase(entry.raw), lowercase(to_text(lfe_text))) is no then
        set lfe_match to no
    end
    set lfe_texts to ln_record_get(filter, "texts", [])
    if is_list(lfe_texts) then
        for each lfe_term in lfe_texts
            if to_text(lfe_term) is not "" then
                if contains(lowercase(entry.raw), lowercase(to_text(lfe_term))) is no then
                    set lfe_match to no
                end
            end
        end
    end
    set lfe_regex to to_text(ln_record_get(filter, "regex", ""))
    if lfe_regex is not "" then
        if ln_safe_regex(lfe_regex, entry.raw) is no then
            set lfe_match to no
        end
    end
    set lfe_logger to to_text(ln_record_get(filter, "logger", ""))
    if lfe_logger is not "" then
        if contains(lowercase(entry.logger), lowercase(lfe_logger)) is no then
            set lfe_match to no
        end
    end
    set lfe_since to to_text(ln_record_get(filter, "since", ""))
    if lfe_since is not "" then
        if entry.timestamp is "" or ln_compare_text(entry.timestamp, lfe_since) < 0 then
            set lfe_match to no
        end
    end
    set lfe_until to to_text(ln_record_get(filter, "before", ""))
    if lfe_until is not "" then
        if entry.timestamp is "" or ln_compare_text(entry.timestamp, lfe_until) > 0 then
            set lfe_match to no
        end
    end
    set lfe_field_filters to ln_record_get(filter, "field_filters", [])
    if is_list(lfe_field_filters) then
        for each lfe_spec in lfe_field_filters
            set lfe_name to ln_record_get(lfe_spec, "name", ln_record_get(lfe_spec, "field", ""))
            set lfe_op to ln_record_get(lfe_spec, "operator", "equals")
            set lfe_wanted to ln_record_get(lfe_spec, "value", "")
            if ln_field_operator(ln_entry_field(entry, lfe_name), lfe_op, lfe_wanted) is no then
                set lfe_match to no
            end
        end
    end
    set lfe_invert to ln_record_get(filter, "invert", no)
    if lfe_invert is yes then
        set lfe_match to not lfe_match
    end
    give back lfe_match
end

to ln_filter_entries(entries, filter)
    if filter is nothing then
        give back entries
    end
    set lfe_out to []
    for each lfe_entry in entries
        if ln_filter_entry(lfe_entry, filter) then
            set lfe_out to push(lfe_out, lfe_entry)
        end
    end
    set lfe_limit to ln_record_get(filter, "limit", nothing)
    if lfe_limit is not nothing then
        set lfe_count to ln_number_value(lfe_limit)
        if lfe_count is not nothing then
            if lfe_count >= 0 and length(lfe_out) > lfe_count then
                set lfe_out to take(lfe_out, floor(lfe_count))
            end
        end
    end
    give back lfe_out
end

to ln_level_color(level)
    if level is "FATAL" then
        give back LN_MAGENTA
    end
    if level is "ERROR" or level is "CRITICAL" then
        give back LN_RED
    end
    if level is "WARN" or level is "NOTICE" then
        give back LN_YELLOW
    end
    if level is "INFO" then
        give back LN_GREEN
    end
    if level is "DEBUG" then
        give back LN_CYAN
    end
    if level is "TRACE" then
        give back LN_GRAY
    end
    give back ""
end

to ln_highlight(text, level, enabled)
    if enabled is no then
        give back text
    end
    set lh_color to ln_level_color(level)
    if lh_color is "" then
        give back text
    end
    give back lh_color + text + LN_RESET
end

to ln_highlight_entry(entry, enabled)
    give back ln_highlight(entry.raw, entry.level, enabled)
end

to ln_format_entry(entry, options)
    set lfe_opts to options
    if lfe_opts is nothing then
        set lfe_opts to {}
    end
    set lfe_raw to ln_record_get(lfe_opts, "raw", no)
    if lfe_raw is yes then
        give back ln_highlight(entry.raw, entry.level, ln_record_get(lfe_opts, "color", no))
    end
    set lfe_numbers to ln_record_get(lfe_opts, "numbers", yes)
    set lfe_show_source to ln_record_get(lfe_opts, "show_source", no)
    set lfe_prefix to ""
    if lfe_numbers is yes then
        set lfe_prefix to ln_pad_left(entry.number, 4) + "  "
    end
    if lfe_show_source is yes and entry.source is not "" then
        set lfe_prefix to lfe_prefix + entry.source + "  "
    end
    set lfe_timestamp to entry.timestamp
    if lfe_timestamp is "" then
        set lfe_timestamp to "-"
    end
    set lfe_line to lfe_prefix + ln_pad_right(lfe_timestamp, 19) + "  " + ln_pad_right(entry.level, 8)
    if entry.logger is not "" then
        set lfe_line to lfe_line + " " + entry.logger + ":"
    end
    set lfe_line to lfe_line + " " + entry.message
    give back ln_highlight(lfe_line, entry.level, ln_record_get(lfe_opts, "color", no))
end

to ln_render(entries, options)
    set lr_opts to options
    if lr_opts is nothing then
        set lr_opts to {}
    end
    set lr_lines to []
    for each lr_entry in entries
        set lr_lines to push(lr_lines, ln_format_entry(lr_entry, lr_opts))
    end
    if length(lr_lines) is 0 then
        give back "(no matching log lines)"
    end
    give back text.join(lr_lines, "\n")
end

to ln_bump_count(counts, name)
    set lbc_out to []
    set lbc_found to no
    for each lbc_pair in counts
        if lbc_pair.name is name then
            if lbc_found is no then
                set lbc_out to push(lbc_out, {name: name, count: lbc_pair.count + 1})
                set lbc_found to yes
            end
        else
            set lbc_out to push(lbc_out, lbc_pair)
        end
    end
    if lbc_found is no then
        set lbc_out to push(lbc_out, {name: name, count: 1})
    end
    give back lbc_out
end

to ln_sort_counts_desc(counts)
    set lsc_sorted to sort(counts, "name")
    set lsc_out to []
    for each lsc_item in lsc_sorted
        set lsc_next to []
        set lsc_placed to no
        for each lsc_existing in lsc_out
            if lsc_placed is no then
                if lsc_existing.count >= lsc_item.count then
                    set lsc_next to push(lsc_next, lsc_existing)
                else
                    set lsc_next to push(lsc_next, lsc_item)
                    set lsc_next to push(lsc_next, lsc_existing)
                    set lsc_placed to yes
                end
            else
                set lsc_next to push(lsc_next, lsc_existing)
            end
        end
        if lsc_placed is no then
            set lsc_next to push(lsc_next, lsc_item)
        end
        set lsc_out to lsc_next
    end
    give back lsc_out
end

to ln_stats(entries)
    set lst_counts to []
    set lst_first to ""
    set lst_last to ""
    set lst_errors to 0
    set lst_warnings to 0
    for each lst_entry in entries
        set lst_counts to ln_bump_count(lst_counts, lst_entry.level)
        if lst_entry.level is "ERROR" or lst_entry.level is "CRITICAL" or lst_entry.level is "FATAL" then
            set lst_errors to lst_errors + 1
        end
        if lst_entry.level is "WARN" then
            set lst_warnings to lst_warnings + 1
        end
        if lst_entry.timestamp is not "" then
            if lst_first is "" or ln_compare_text(lst_entry.timestamp, lst_first) < 0 then
                set lst_first to lst_entry.timestamp
            end
            if lst_last is "" or ln_compare_text(lst_entry.timestamp, lst_last) > 0 then
                set lst_last to lst_entry.timestamp
            end
        end
    end
    give back {total: length(entries), levels: ln_sort_counts_desc(lst_counts), errors: lst_errors, warnings: lst_warnings, first: lst_first, last: lst_last}
end

to ln_render_stats(stats)
    set lrs_lines to ["total: " + to_text(stats.total), "errors: " + to_text(stats.errors), "warnings: " + to_text(stats.warnings)]
    if stats.first is not "" then
        set lrs_lines to push(lrs_lines, "first: " + stats.first)
    end
    if stats.last is not "" then
        set lrs_lines to push(lrs_lines, "last: " + stats.last)
    end
    for each lrs_level in stats.levels
        set lrs_lines to push(lrs_lines, ln_pad_right(lrs_level.name, 10) + " " + to_text(lrs_level.count))
    end
    give back text.join(lrs_lines, "\n")
end

to ln_sql_tokenize(sql)
    set lst_tokens to []
    set lst_i to 0
    set lst_text to to_text(sql)
    while lst_i < length(lst_text)
        set lst_char to ln_char_at(lst_text, lst_i)
        if lst_char is " " or lst_char is "\t" or lst_char is "\n" or lst_char is "\r" then
            set lst_i to lst_i + 1
        else if lst_char is "'" then
            set lst_i to lst_i + 1
            set lst_value to ""
            set lst_done to no
            while lst_i < length(lst_text) and lst_done is no
                set lst_q to ln_char_at(lst_text, lst_i)
                if lst_q is "'" then
                    if ln_char_at(lst_text, lst_i + 1) is "'" then
                        set lst_value to lst_value + "'"
                        set lst_i to lst_i + 2
                    else
                        set lst_done to yes
                        set lst_i to lst_i + 1
                    end
                else
                    set lst_value to lst_value + lst_q
                    set lst_i to lst_i + 1
                end
            end
            if lst_done is no then
                set lst_tokens to push(lst_tokens, {kind: "bad", text: "unterminated string"})
            else
                set lst_tokens to push(lst_tokens, {kind: "string", text: lst_value})
            end
        else if lst_char is "-" and ln_char_at(lst_text, lst_i + 1) is "-" then
            while lst_i < length(lst_text) and ln_char_at(lst_text, lst_i) is not "\n"
                set lst_i to lst_i + 1
            end
        else if lst_char is "(" or lst_char is ")" or lst_char is "," then
            set lst_tokens to push(lst_tokens, {kind: "punct", text: lst_char})
            set lst_i to lst_i + 1
        else if lst_char is "*" then
            set lst_tokens to push(lst_tokens, {kind: "star", text: "*"})
            set lst_i to lst_i + 1
        else if lst_char is "=" or lst_char is "!" or lst_char is "<" or lst_char is ">" then
            set lst_next to ln_char_at(lst_text, lst_i + 1)
            if lst_char is "!" and lst_next is "=" then
                set lst_tokens to push(lst_tokens, {kind: "op", text: "!="})
                set lst_i to lst_i + 2
            else if lst_char is "<" and lst_next is ">" then
                set lst_tokens to push(lst_tokens, {kind: "op", text: "!="})
                set lst_i to lst_i + 2
            else if lst_char is "<" and lst_next is "=" then
                set lst_tokens to push(lst_tokens, {kind: "op", text: "<="})
                set lst_i to lst_i + 2
            else if lst_char is ">" and lst_next is "=" then
                set lst_tokens to push(lst_tokens, {kind: "op", text: ">="})
                set lst_i to lst_i + 2
            else if lst_char is "=" then
                set lst_tokens to push(lst_tokens, {kind: "op", text: "="})
                set lst_i to lst_i + 1
                if ln_char_at(lst_text, lst_i) is "=" then
                    set lst_i to lst_i + 1
                end
            else
                set lst_tokens to push(lst_tokens, {kind: "op", text: lst_char})
                set lst_i to lst_i + 1
            end
        else if (lst_char is "-" and ln_is_digit_char(ln_char_at(lst_text, lst_i + 1))) or ln_is_digit_char(lst_char) then
            set lst_start to lst_i
            if lst_char is "-" then
                set lst_i to lst_i + 1
            end
            while lst_i < length(lst_text) and ln_is_digit_char(ln_char_at(lst_text, lst_i))
                set lst_i to lst_i + 1
            end
            if ln_char_at(lst_text, lst_i) is "." then
                set lst_i to lst_i + 1
                while lst_i < length(lst_text) and ln_is_digit_char(ln_char_at(lst_text, lst_i))
                    set lst_i to lst_i + 1
                end
            end
            set lst_tokens to push(lst_tokens, {kind: "number", text: text.slice(lst_text, lst_start, lst_i - lst_start)})
        else if ln_is_alpha_char(lst_char) or lst_char is "_" then
            set lst_start to lst_i
            while lst_i < length(lst_text)
                set lst_c to ln_char_at(lst_text, lst_i)
                if ln_is_alpha_char(lst_c) or ln_is_digit_char(lst_c) or lst_c is "_" or lst_c is "." or lst_c is "$" then
                    set lst_i to lst_i + 1
                else
                    break
                end
            end
            set lst_tokens to push(lst_tokens, {kind: "ident", text: text.slice(lst_text, lst_start, lst_i - lst_start)})
        else
            set lst_tokens to push(lst_tokens, {kind: "bad", text: lst_char})
            set lst_i to lst_i + 1
        end
    end
    give back lst_tokens
end

to ln_sql_keyword(token, word)
    if not is_record(token) then
        give back no
    end
    if token.kind is not "ident" then
        give back no
    end
    give back lowercase(token.text) is lowercase(word)
end

to ln_sql_is_punct(token, char)
    if not is_record(token) then
        give back no
    end
    give back token.kind is "punct" and token.text is char
end

to ln_sql_is_clause_word(word)
    set lscw_lower to lowercase(word)
    if lscw_lower is "from" or lscw_lower is "where" or lscw_lower is "group" or lscw_lower is "order" or lscw_lower is "limit" or lscw_lower is "asc" or lscw_lower is "desc" or lscw_lower is "as" then
        give back yes
    end
    give back no
end

to ln_sql_parse_operand(tokens, index)
    if index >= length(tokens) then
        give back {ok: no, node: nothing, index: index, message: "Expected a column or value."}
    end
    set lspo_token to ln_list_at(tokens, index)
    if lspo_token.kind is "ident" and index + 1 < length(tokens) and ln_sql_is_punct(ln_list_at(tokens, index + 1), "(") then
        set lspo_name to lowercase(lspo_token.text)
        set lspo_arg to ln_sql_parse_operand(tokens, index + 2)
        if lspo_arg.ok is no then
            give back lspo_arg
        end
        if lspo_arg.index >= length(tokens) or ln_sql_is_punct(ln_list_at(tokens, lspo_arg.index), ")") is no then
            give back {ok: no, node: nothing, index: lspo_arg.index, message: "Expected closing parenthesis."}
        end
        give back {ok: yes, node: {kind: "func", name: lspo_name, arg: lspo_arg.node}, index: lspo_arg.index + 1, message: ""}
    end
    if lspo_token.kind is "ident" then
        set lspo_lower to lowercase(lspo_token.text)
        if lspo_lower is "null" then
            give back {ok: yes, node: {kind: "literal", value: "", literal_kind: "null"}, index: index + 1, message: ""}
        end
        if lspo_lower is "true" then
            give back {ok: yes, node: {kind: "literal", value: "yes", literal_kind: "bool"}, index: index + 1, message: ""}
        end
        if lspo_lower is "false" then
            give back {ok: yes, node: {kind: "literal", value: "no", literal_kind: "bool"}, index: index + 1, message: ""}
        end
        give back {ok: yes, node: {kind: "column", name: lspo_token.text}, index: index + 1, message: ""}
    end
    if lspo_token.kind is "string" then
        give back {ok: yes, node: {kind: "literal", value: lspo_token.text, literal_kind: "string"}, index: index + 1, message: ""}
    end
    if lspo_token.kind is "number" then
        give back {ok: yes, node: {kind: "literal", value: lspo_token.text, literal_kind: "number"}, index: index + 1, message: ""}
    end
    if lspo_token.kind is "star" then
        give back {ok: yes, node: {kind: "literal", value: "*", literal_kind: "star"}, index: index + 1, message: ""}
    end
    give back {ok: no, node: nothing, index: index, message: "Unexpected token '" + to_text(lspo_token.text) + "'."}
end

to ln_sql_parse_value_list(tokens, index)
    if index >= length(tokens) or ln_sql_is_punct(ln_list_at(tokens, index), "(") is no then
        give back {ok: no, values: [], index: index, message: "Expected '(' after IN."}
    end
    set lspv_index to index + 1
    set lspv_values to []
    while lspv_index < length(tokens)
        set lspv_value to ln_sql_parse_operand(tokens, lspv_index)
        if lspv_value.ok is no then
            give back {ok: no, values: lspv_values, index: lspv_index, message: lspv_value.message}
        end
        set lspv_values to push(lspv_values, lspv_value.node)
        set lspv_index to lspv_value.index
        if ln_sql_is_punct(ln_list_at(tokens, lspv_index), ")") then
            give back {ok: yes, values: lspv_values, index: lspv_index + 1, message: ""}
        end
        if ln_sql_is_punct(ln_list_at(tokens, lspv_index), ",") is no then
            give back {ok: no, values: lspv_values, index: lspv_index, message: "Expected ',' or ')' in IN list."}
        end
        set lspv_index to lspv_index + 1
    end
    give back {ok: no, values: lspv_values, index: lspv_index, message: "Unterminated IN list."}
end

to ln_sql_parse_predicate(tokens, index)
    set lspp_left to ln_sql_parse_operand(tokens, index)
    if lspp_left.ok is no then
        give back {ok: no, node: nothing, index: index, message: lspp_left.message}
    end
    set lspp_index to lspp_left.index
    if lspp_index >= length(tokens) then
        give back {ok: yes, node: {kind: "truthy", operand: lspp_left.node}, index: lspp_index, message: ""}
    end
    set lspp_token to ln_list_at(tokens, lspp_index)
    if ln_sql_keyword(lspp_token, "is") then
        set lspp_index to lspp_index + 1
        set lspp_negate to no
        if lspp_index < length(tokens) and ln_sql_keyword(ln_list_at(tokens, lspp_index), "not") then
            set lspp_negate to yes
            set lspp_index to lspp_index + 1
        end
        if lspp_index >= length(tokens) or ln_sql_keyword(ln_list_at(tokens, lspp_index), "null") is no then
            give back {ok: no, node: nothing, index: lspp_index, message: "Expected NULL after IS."}
        end
        give back {ok: yes, node: {kind: "isnull", operand: lspp_left.node, negate: lspp_negate}, index: lspp_index + 1, message: ""}
    end
    set lspp_negate to no
    if ln_sql_keyword(lspp_token, "not") then
        set lspp_negate to yes
        set lspp_index to lspp_index + 1
        if lspp_index >= length(tokens) then
            give back {ok: no, node: nothing, index: lspp_index, message: "Unexpected NOT."}
        end
        set lspp_token to ln_list_at(tokens, lspp_index)
    end
    if ln_sql_keyword(lspp_token, "like") then
        set lspp_right to ln_sql_parse_operand(tokens, lspp_index + 1)
        if lspp_right.ok is no then
            give back {ok: no, node: nothing, index: lspp_right.index, message: lspp_right.message}
        end
        give back {ok: yes, node: {kind: "like", left: lspp_left.node, right: lspp_right.node, negate: lspp_negate}, index: lspp_right.index, message: ""}
    end
    if ln_sql_keyword(lspp_token, "in") then
        set lspp_list to ln_sql_parse_value_list(tokens, lspp_index + 1)
        if lspp_list.ok is no then
            give back {ok: no, node: nothing, index: lspp_list.index, message: lspp_list.message}
        end
        give back {ok: yes, node: {kind: "in", left: lspp_left.node, values: lspp_list.values, negate: lspp_negate}, index: lspp_list.index, message: ""}
    end
    if lspp_negate is yes then
        give back {ok: no, node: nothing, index: lspp_index, message: "Expected LIKE or IN after NOT."}
    end
    if lspp_token.kind is "op" then
        set lspp_right to ln_sql_parse_operand(tokens, lspp_index + 1)
        if lspp_right.ok is no then
            give back {ok: no, node: nothing, index: lspp_right.index, message: lspp_right.message}
        end
        give back {ok: yes, node: {kind: "compare", left: lspp_left.node, op: lspp_token.text, right: lspp_right.node}, index: lspp_right.index, message: ""}
    end
    give back {ok: yes, node: {kind: "truthy", operand: lspp_left.node}, index: lspp_index, message: ""}
end

to ln_sql_parse_primary(tokens, index)
    if index < length(tokens) and ln_sql_is_punct(ln_list_at(tokens, index), "(") then
        set lspr_inner to ln_sql_parse_or(tokens, index + 1)
        if lspr_inner.ok is no then
            give back lspr_inner
        end
        if lspr_inner.index >= length(tokens) or ln_sql_is_punct(ln_list_at(tokens, lspr_inner.index), ")") is no then
            give back {ok: no, node: nothing, index: lspr_inner.index, message: "Expected closing parenthesis."}
        end
        give back {ok: yes, node: lspr_inner.node, index: lspr_inner.index + 1, message: ""}
    end
    give back ln_sql_parse_predicate(tokens, index)
end

to ln_sql_parse_not(tokens, index)
    if index < length(tokens) and ln_sql_keyword(ln_list_at(tokens, index), "not") then
        set lspn_child to ln_sql_parse_not(tokens, index + 1)
        if lspn_child.ok is no then
            give back lspn_child
        end
        give back {ok: yes, node: {kind: "not", child: lspn_child.node}, index: lspn_child.index, message: ""}
    end
    give back ln_sql_parse_primary(tokens, index)
end

to ln_sql_parse_and(tokens, index)
    set lspa_left to ln_sql_parse_not(tokens, index)
    if lspa_left.ok is no then
        give back lspa_left
    end
    set lspa_node to lspa_left.node
    set lspa_index to lspa_left.index
    while lspa_index < length(tokens) and ln_sql_keyword(ln_list_at(tokens, lspa_index), "and")
        set lspa_right to ln_sql_parse_not(tokens, lspa_index + 1)
        if lspa_right.ok is no then
            give back lspa_right
        end
        set lspa_node to {kind: "and", left: lspa_node, right: lspa_right.node}
        set lspa_index to lspa_right.index
    end
    give back {ok: yes, node: lspa_node, index: lspa_index, message: ""}
end

to ln_sql_parse_or(tokens, index)
    set lspo_left to ln_sql_parse_and(tokens, index)
    if lspo_left.ok is no then
        give back lspo_left
    end
    set lspo_node to lspo_left.node
    set lspo_index to lspo_left.index
    while lspo_index < length(tokens) and ln_sql_keyword(ln_list_at(tokens, lspo_index), "or")
        set lspo_right to ln_sql_parse_and(tokens, lspo_index + 1)
        if lspo_right.ok is no then
            give back lspo_right
        end
        set lspo_node to {kind: "or", left: lspo_node, right: lspo_right.node}
        set lspo_index to lspo_right.index
    end
    give back {ok: yes, node: lspo_node, index: lspo_index, message: ""}
end

to ln_sql_parse_select_item(tokens, index)
    if index >= length(tokens) then
        give back {ok: no, item: nothing, index: index, message: "Expected a select expression."}
    end
    set lssi_item to nothing
    set lssi_index to index
    set lssi_token to ln_list_at(tokens, index)
    if lssi_token.kind is "star" then
        set lssi_item to {kind: "star", alias: "*"}
        set lssi_index to index + 1
    else if lssi_token.kind is "ident" and index + 1 < length(tokens) and ln_sql_is_punct(ln_list_at(tokens, index + 1), "(") then
        set lssi_name to lowercase(lssi_token.text)
        set lssi_index to index + 2
        set lssi_distinct to no
        if lssi_index < length(tokens) and ln_sql_keyword(ln_list_at(tokens, lssi_index), "distinct") then
            set lssi_distinct to yes
            set lssi_index to lssi_index + 1
        end
        set lssi_arg to ln_sql_parse_operand(tokens, lssi_index)
        if lssi_arg.ok is no then
            give back {ok: no, item: nothing, index: lssi_index, message: lssi_arg.message}
        end
        set lssi_index to lssi_arg.index
        if lssi_index >= length(tokens) or ln_sql_is_punct(ln_list_at(tokens, lssi_index), ")") is no then
            give back {ok: no, item: nothing, index: lssi_index, message: "Expected closing parenthesis."}
        end
        set lssi_index to lssi_index + 1
        set lssi_kind to "scalar"
        if lssi_name is "count" or lssi_name is "sum" or lssi_name is "avg" or lssi_name is "min" or lssi_name is "max" then
            set lssi_kind to "aggregate"
        end
        set lssi_label to lssi_name + "("
        if lssi_distinct is yes then
            set lssi_label to lssi_label + "distinct "
        end
        if lssi_arg.node.kind is "literal" then
            set lssi_label to lssi_label + lssi_arg.node.value
        else if lssi_arg.node.kind is "column" then
            set lssi_label to lssi_label + lssi_arg.node.name
        else
            set lssi_label to lssi_label + "expr"
        end
        set lssi_label to lssi_label + ")"
        set lssi_item to {kind: lssi_kind, name: lssi_name, arg: lssi_arg.node, distinct: lssi_distinct, alias: lssi_label}
    else if lssi_token.kind is "ident" then
        set lssi_item to {kind: "column", name: lssi_token.text, alias: lssi_token.text}
        set lssi_index to index + 1
    else
        give back {ok: no, item: nothing, index: index, message: "Unexpected select token '" + to_text(lssi_token.text) + "'."}
    end
    if lssi_index < length(tokens) and ln_sql_keyword(ln_list_at(tokens, lssi_index), "as") then
        if lssi_index + 1 >= length(tokens) then
            give back {ok: no, item: nothing, index: lssi_index, message: "Expected alias after AS."}
        end
        set lssi_item.alias to ln_list_at(tokens, lssi_index + 1).text
        set lssi_index to lssi_index + 2
    else if lssi_index < length(tokens) and ln_token_kind(tokens, lssi_index) is "ident" and ln_sql_is_clause_word(ln_token_text(tokens, lssi_index)) is no then
        set lssi_item.alias to ln_list_at(tokens, lssi_index).text
        set lssi_index to lssi_index + 1
    end
    give back {ok: yes, item: lssi_item, index: lssi_index, message: ""}
end

to ln_sql_parse_group(tokens, index)
    set lspg_index to index
    if lspg_index >= length(tokens) or ln_sql_keyword(ln_list_at(tokens, lspg_index), "by") is no then
        give back {ok: no, names: [], index: lspg_index, message: "Expected BY after GROUP."}
    end
    set lspg_index to lspg_index + 1
    set lspg_names to []
    while lspg_index < length(tokens)
        if ln_list_at(tokens, lspg_index).kind is not "ident" then
            give back {ok: no, names: lspg_names, index: lspg_index, message: "Expected a column after GROUP BY."}
        end
        set lspg_names to push(lspg_names, ln_list_at(tokens, lspg_index).text)
        set lspg_index to lspg_index + 1
        if lspg_index < length(tokens) and ln_sql_is_punct(ln_list_at(tokens, lspg_index), ",") then
            set lspg_index to lspg_index + 1
        else
            break
        end
    end
    if length(lspg_names) is 0 then
        give back {ok: no, names: [], index: lspg_index, message: "GROUP BY needs at least one column."}
    end
    give back {ok: yes, names: lspg_names, index: lspg_index, message: ""}
end

to ln_sql_parse_order(tokens, index)
    set lspo_index to index
    if lspo_index >= length(tokens) or ln_sql_keyword(ln_list_at(tokens, lspo_index), "by") is no then
        give back {ok: no, items: [], index: lspo_index, message: "Expected BY after ORDER."}
    end
    set lspo_index to lspo_index + 1
    set lspo_items to []
    while lspo_index < length(tokens)
        if ln_list_at(tokens, lspo_index).kind is not "ident" then
            give back {ok: no, items: lspo_items, index: lspo_index, message: "Expected a column after ORDER BY."}
        end
        set lspo_item to {column: ln_list_at(tokens, lspo_index).text, descending: no}
        set lspo_index to lspo_index + 1
        if lspo_index < length(tokens) and ln_sql_keyword(ln_list_at(tokens, lspo_index), "desc") then
            set lspo_item.descending to yes
            set lspo_index to lspo_index + 1
        else if lspo_index < length(tokens) and ln_sql_keyword(ln_list_at(tokens, lspo_index), "asc") then
            set lspo_index to lspo_index + 1
        end
        set lspo_items to push(lspo_items, lspo_item)
        if lspo_index < length(tokens) and ln_sql_is_punct(ln_list_at(tokens, lspo_index), ",") then
            set lspo_index to lspo_index + 1
        else
            break
        end
    end
    if length(lspo_items) is 0 then
        give back {ok: no, items: [], index: lspo_index, message: "ORDER BY needs at least one column."}
    end
    give back {ok: yes, items: lspo_items, index: lspo_index, message: ""}
end

to ln_sql_parse_block(tokens, index)
    if index >= length(tokens) or ln_sql_keyword(ln_list_at(tokens, index), "select") is no then
        give back {ok: no, query: nothing, index: index, message: "SQL query must start with SELECT."}
    end
    set lspb_index to index + 1
    set lspb_items to []
    while lspb_index < length(tokens)
        if ln_sql_keyword(ln_list_at(tokens, lspb_index), "from") then
            break
        end
        set lspb_item to ln_sql_parse_select_item(tokens, lspb_index)
        if lspb_item.ok is no then
            give back {ok: no, query: nothing, index: lspb_item.index, message: lspb_item.message}
        end
        set lspb_items to push(lspb_items, lspb_item.item)
        set lspb_index to lspb_item.index
        if lspb_index < length(tokens) and ln_sql_is_punct(ln_list_at(tokens, lspb_index), ",") then
            set lspb_index to lspb_index + 1
        else
            break
        end
    end
    if length(lspb_items) is 0 then
        give back {ok: no, query: nothing, index: lspb_index, message: "SELECT needs at least one column."}
    end
    if lspb_index >= length(tokens) or ln_sql_keyword(ln_list_at(tokens, lspb_index), "from") is no then
        give back {ok: no, query: nothing, index: lspb_index, message: "Expected FROM after the select list."}
    end
    set lspb_index to lspb_index + 1
    if lspb_index >= length(tokens) or ln_token_kind(tokens, lspb_index) is not "ident" then
        give back {ok: no, query: nothing, index: lspb_index, message: "FROM needs a source name."}
    end
    set lspb_source to ln_token_text(tokens, lspb_index)
    set lspb_index to lspb_index + 1
    set lspb_where to nothing
    set lspb_group to []
    set lspb_order to []
    set lspb_limit to nothing
    while lspb_index < length(tokens)
        if ln_sql_keyword(ln_list_at(tokens, lspb_index), "where") then
            set lspb_expr to ln_sql_parse_or(tokens, lspb_index + 1)
            if lspb_expr.ok is no then
                give back {ok: no, query: nothing, index: lspb_expr.index, message: lspb_expr.message}
            end
            set lspb_where to lspb_expr.node
            set lspb_index to lspb_expr.index
        else if ln_sql_keyword(ln_list_at(tokens, lspb_index), "group") then
            set lspb_group_result to ln_sql_parse_group(tokens, lspb_index + 1)
            if lspb_group_result.ok is no then
                give back {ok: no, query: nothing, index: lspb_group_result.index, message: lspb_group_result.message}
            end
            set lspb_group to lspb_group_result.names
            set lspb_index to lspb_group_result.index
        else if ln_sql_keyword(ln_list_at(tokens, lspb_index), "order") then
            set lspb_order_result to ln_sql_parse_order(tokens, lspb_index + 1)
            if lspb_order_result.ok is no then
                give back {ok: no, query: nothing, index: lspb_order_result.index, message: lspb_order_result.message}
            end
            set lspb_order to lspb_order_result.items
            set lspb_index to lspb_order_result.index
        else if ln_sql_keyword(ln_list_at(tokens, lspb_index), "limit") then
            if lspb_index + 1 >= length(tokens) or ln_list_at(tokens, lspb_index + 1).kind is not "number" then
                give back {ok: no, query: nothing, index: lspb_index, message: "LIMIT needs a non-negative number."}
            end
            set lspb_limit to ln_number_value(ln_list_at(tokens, lspb_index + 1).text)
            if lspb_limit is nothing or lspb_limit < 0 then
                give back {ok: no, query: nothing, index: lspb_index, message: "LIMIT needs a non-negative number."}
            end
            set lspb_index to lspb_index + 2
        else
            give back {ok: no, query: nothing, index: lspb_index, message: "Unexpected token '" + to_text(ln_list_at(tokens, lspb_index).text) + "'."}
        end
    end
    give back {ok: yes, query: {items: lspb_items, source: lspb_source, where: lspb_where, group_by: lspb_group, order_by: lspb_order, limit: lspb_limit}, index: lspb_index, message: ""}
end

to ln_sql_parse(sql)
    set lsp_tokens to ln_sql_tokenize(sql)
    if length(lsp_tokens) is 0 then
        give back {ok: no, query: nothing, message: "Empty SQL query."}
    end
    for each lsp_token in lsp_tokens
        if lsp_token.kind is "bad" then
            give back {ok: no, query: nothing, message: "Invalid SQL token: " + to_text(lsp_token.text)}
        end
    end
    set lsp_result to ln_sql_parse_block(lsp_tokens, 0)
    if lsp_result.ok is no then
        give back {ok: no, query: nothing, message: lsp_result.message}
    end
    if lsp_result.index < length(lsp_tokens) then
        give back {ok: no, query: nothing, message: "Unexpected token '" + to_text(lsp_ln_list_at(tokens, lsp_result.index).text) + "'."}
    end
    give back {ok: yes, query: lsp_result.query, message: ""}
end

to ln_sql_expand_items(items)
    set lsei_out to []
    for each lsei_item in items
        if lsei_item.kind is "star" then
            for each lsei_name in LN_DEFAULT_COLUMNS
                set lsei_out to push(lsei_out, {kind: "column", name: lsei_name, alias: lsei_name})
            end
        else
            set lsei_out to push(lsei_out, lsei_item)
        end
    end
    give back lsei_out
end

to ln_sql_has_aggregate(items)
    for each lsha_item in items
        if lsha_item.kind is "aggregate" then
            give back yes
        end
    end
    give back no
end

to ln_sql_operand_value(node, entry)
    if node.kind is "literal" then
        give back to_text(node.value)
    end
    if node.kind is "column" then
        give back ln_entry_field(entry, node.name)
    end
    if node.kind is "func" then
        set lsov_arg to ln_sql_operand_value(node.arg, entry)
        if node.name is "lower" or node.name is "lowercase" then
            give back lowercase(lsov_arg)
        end
        if node.name is "upper" or node.name is "uppercase" then
            give back uppercase(lsov_arg)
        end
        if node.name is "length" or node.name is "len" then
            give back to_text(length(lsov_arg))
        end
        if node.name is "trim" then
            give back trim(lsov_arg)
        end
        give back lsov_arg
    end
    give back ""
end

to ln_sql_like_match(value, pattern)
    set lslm_value to lowercase(to_text(value))
    set lslm_pattern to lowercase(to_text(pattern))
    set lslm_vi to 0
    set lslm_pi to 0
    set lslm_star to nothing
    set lslm_match to 0
    while lslm_vi < length(lslm_value)
        if lslm_pi < length(lslm_pattern) then
            set lslm_pchar to ln_char_at(lslm_pattern, lslm_pi)
            if lslm_pchar is "_" or lslm_pchar is ln_char_at(lslm_value, lslm_vi) then
                set lslm_vi to lslm_vi + 1
                set lslm_pi to lslm_pi + 1
            else if lslm_pchar is "%" then
                set lslm_star to lslm_pi
                set lslm_match to lslm_vi
                set lslm_pi to lslm_pi + 1
            else if lslm_star is not nothing then
                set lslm_pi to lslm_star + 1
                set lslm_match to lslm_match + 1
                set lslm_vi to lslm_match
            else
                give back no
            end
        else if lslm_star is not nothing then
            set lslm_pi to lslm_star + 1
            set lslm_match to lslm_match + 1
            set lslm_vi to lslm_match
        else
            give back no
        end
    end
    while lslm_pi < length(lslm_pattern) and ln_char_at(lslm_pattern, lslm_pi) is "%"
        set lslm_pi to lslm_pi + 1
    end
    give back lslm_pi is length(lslm_pattern)
end

to ln_sql_compare(left, right, operator)
    if operator is "=" then
        give back ln_text_equals(left, right)
    end
    if operator is "!=" then
        give back not ln_text_equals(left, right)
    end
    if operator is ">" then
        give back ln_compare_text(left, right) > 0
    end
    if operator is ">=" then
        give back ln_compare_text(left, right) >= 0
    end
    if operator is "<" then
        give back ln_compare_text(left, right) < 0
    end
    if operator is "<=" then
        give back ln_compare_text(left, right) <= 0
    end
    give back no
end

to ln_sql_eval(entry, node)
    if node is nothing then
        give back yes
    end
    if node.kind is "and" then
        give back ln_sql_eval(entry, node.left) and ln_sql_eval(entry, node.right)
    end
    if node.kind is "or" then
        give back ln_sql_eval(entry, node.left) or ln_sql_eval(entry, node.right)
    end
    if node.kind is "not" then
        give back not ln_sql_eval(entry, node.child)
    end
    if node.kind is "truthy" then
        give back ln_sql_operand_value(node.operand, entry) is not ""
    end
    if node.kind is "isnull" then
        set lse_value to ln_sql_operand_value(node.operand, entry)
        set lse_is_null to lse_value is ""
        if node.negate is yes then
            give back not lse_is_null
        end
        give back lse_is_null
    end
    if node.kind is "like" then
        set lse_like to ln_sql_like_match(ln_sql_operand_value(node.left, entry), ln_sql_operand_value(node.right, entry))
        if node.negate is yes then
            give back not lse_like
        end
        give back lse_like
    end
    if node.kind is "in" then
        set lse_actual to ln_sql_operand_value(node.left, entry)
        set lse_found to no
        for each lse_value_node in node.values
            if ln_text_equals(lse_actual, ln_sql_operand_value(lse_value_node, entry)) then
                set lse_found to yes
            end
        end
        if node.negate is yes then
            give back not lse_found
        end
        give back lse_found
    end
    if node.kind is "compare" then
        give back ln_sql_compare(ln_sql_operand_value(node.left, entry), ln_sql_operand_value(node.right, entry), node.op)
    end
    give back no
end

to ln_number_text(value)
    if is_number(value) then
        if value is floor(value) then
            give back to_text(floor(value))
        end
        give back to_text(value)
    end
    give back to_text(value)
end

to ln_sql_distinct(values)
    set lsd_out to []
    for each lsd_value in values
        if ln_list_has(lsd_out, lsd_value) is no then
            set lsd_out to push(lsd_out, lsd_value)
        end
    end
    give back lsd_out
end

to ln_sql_aggregate_values(arg, rows)
    set lsav_values to []
    if arg.kind is "literal" and arg.value is "*" then
        for each lsav_row in rows
            set lsav_values to push(lsav_values, "1")
        end
        give back lsav_values
    end
    for each lsav_row in rows
        set lsav_values to push(lsav_values, ln_sql_operand_value(arg, lsav_row))
    end
    give back lsav_values
end

to ln_sql_aggregate(name, arg, distinct, rows)
    set lsa_values to ln_sql_aggregate_values(arg, rows)
    if name is "count" then
        if distinct is yes then
            set lsa_values to ln_sql_distinct(lsa_values)
        end
        if arg.kind is "literal" and arg.value is "*" then
            give back to_text(length(rows))
        end
        set lsa_nonempty to []
        for each lsa_value in lsa_values
            if to_text(lsa_value) is not "" then
                set lsa_nonempty to push(lsa_nonempty, lsa_value)
            end
        end
        give back to_text(length(lsa_nonempty))
    end
    set lsa_clean to []
    for each lsa_value in lsa_values
        if to_text(lsa_value) is not "" then
            set lsa_clean to push(lsa_clean, lsa_value)
        end
    end
    if distinct is yes then
        set lsa_clean to ln_sql_distinct(lsa_clean)
    end
    if name is "sum" or name is "avg" then
        set lsa_total to 0
        set lsa_count to 0
        for each lsa_value in lsa_clean
            set lsa_number to ln_number_value(lsa_value)
            if lsa_number is not nothing then
                set lsa_total to lsa_total + lsa_number
                set lsa_count to lsa_count + 1
            end
        end
        if lsa_count is 0 then
            give back ""
        end
        if name is "sum" then
            give back ln_number_text(lsa_total)
        end
        give back ln_number_text(lsa_total / lsa_count)
    end
    if name is "min" or name is "max" then
        if length(lsa_clean) is 0 then
            give back ""
        end
        set lsa_best to lsa_clean[0]
        for each lsa_value in lsa_clean
            set lsa_cmp to ln_compare_text(lsa_value, lsa_best)
            if name is "min" and lsa_cmp < 0 then
                set lsa_best to lsa_value
            end
            if name is "max" and lsa_cmp > 0 then
                set lsa_best to lsa_value
            end
        end
        give back to_text(lsa_best)
    end
    give back ""
end

to ln_sql_item_value(item, rows)
    if length(rows) is 0 then
        if item.kind is "aggregate" and (item.name is "count") then
            give back "0"
        end
        give back ""
    end
    set lsiv_first to rows[0]
    if item.kind is "aggregate" then
        give back ln_sql_aggregate(item.name, item.arg, item.distinct, rows)
    end
    if item.kind is "column" then
        give back ln_entry_field(lsiv_first, item.name)
    end
    if item.kind is "scalar" then
        set lsiv_func to {kind: "func", name: item.name, arg: item.arg}
        return ln_sql_operand_value(lsiv_func, lsiv_first)
    end
    give back ""
end

to ln_sql_group_key(entry, group_by)
    set lsgk_parts to []
    for each lsgk_name in group_by
        set lsgk_parts to push(lsgk_parts, ln_entry_field(entry, lsgk_name))
    end
    give back text.join(lsgk_parts, "\u001f")
end

to ln_sql_find_group(groups, key)
    set lsfg_i to 0
    while lsfg_i < length(groups)
        if groups[lsfg_i].key is key then
            give back lsfg_i
        end
        set lsfg_i to lsfg_i + 1
    end
    give back nothing
end

to ln_sql_add_group(groups, key, entry)
    set lsag_out to []
    set lsag_found to no
    for each lsag_group in groups
        if lsag_group.key is key and lsag_found is no then
            set lsag_out to push(lsag_out, {key: key, rows: push(lsag_group.rows, entry)})
            set lsag_found to yes
        else
            set lsag_out to push(lsag_out, lsag_group)
        end
    end
    if lsag_found is no then
        set lsag_out to push(lsag_out, {key: key, rows: [entry]})
    end
    give back lsag_out
end

to ln_sql_result_field(result, name)
    set lsrf_wanted to lowercase(to_text(name))
    for each lsrf_cell in result.cells
        if lowercase(lsrf_cell.key) is lsrf_wanted then
            give back lsrf_cell.value
        end
    end
    if result.first is not nothing then
        give back ln_entry_field(result.first, name)
    end
    give back ""
end

to ln_sql_compare_results(left, right, order_by)
    for each lscr_spec in order_by
        set lscr_left to ln_sql_result_field(left, lscr_spec.column)
        set lscr_right to ln_sql_result_field(right, lscr_spec.column)
        set lscr_cmp to ln_compare_text(lscr_left, lscr_right)
        if lscr_cmp is not 0 then
            if lscr_spec.descending is yes then
                give back -lscr_cmp
            end
            give back lscr_cmp
        end
    end
    give back 0
end

to ln_sql_sort_results(results, order_by)
    set lssr_out to []
    for each lssr_result in results
        set lssr_next to []
        set lssr_placed to no
        for each lssr_existing in lssr_out
            if lssr_placed is no then
                set lssr_cmp to ln_sql_compare_results(lssr_existing, lssr_result, order_by)
                if lssr_cmp <= 0 then
                    set lssr_next to push(lssr_next, lssr_existing)
                else
                    set lssr_next to push(lssr_next, lssr_result)
                    set lssr_next to push(lssr_next, lssr_existing)
                    set lssr_placed to yes
                end
            else
                set lssr_next to push(lssr_next, lssr_existing)
            end
        end
        if lssr_placed is no then
            set lssr_next to push(lssr_next, lssr_result)
        end
        set lssr_out to lssr_next
    end
    give back lssr_out
end

to ln_sql_execute(entries, query)
    set lsqe_items to ln_sql_expand_items(query.items)
    set lsqe_results to []
    if length(query.group_by) > 0 or ln_sql_has_aggregate(query.items) then
        set lsqe_groups to []
        for each lsqe_entry in entries
            if ln_sql_eval(lsqe_entry, query.where) then
                set lsqe_key to ln_sql_group_key(lsqe_entry, query.group_by)
                set lsqe_groups to ln_sql_add_group(lsqe_groups, lsqe_key, lsqe_entry)
            end
        end
        if length(lsqe_groups) is 0 and length(query.group_by) is 0 then
            set lsqe_groups to [{key: "", rows: []}]
        end
        for each lsqe_group in lsqe_groups
            set lsqe_cells to []
            set lsqe_values to []
            for each lsqe_item in lsqe_items
                set lsqe_value to ln_sql_item_value(lsqe_item, lsqe_group.rows)
                set lsqe_cells to push(lsqe_cells, {key: lsqe_item.alias, value: lsqe_value})
                set lsqe_values to push(lsqe_values, lsqe_value)
            end
            set lsqe_first to nothing
            if length(lsqe_group.rows) > 0 then
                set lsqe_first to lsqe_group.rows[0]
            end
            set lsqe_results to push(lsqe_results, {values: lsqe_values, cells: lsqe_cells, first: lsqe_first})
        end
    else
        for each lsqe_entry in entries
            if ln_sql_eval(lsqe_entry, query.where) then
                set lsqe_cells to []
                set lsqe_values to []
                for each lsqe_item in lsqe_items
                    set lsqe_value to ln_sql_item_value(lsqe_item, [lsqe_entry])
                    set lsqe_cells to push(lsqe_cells, {key: lsqe_item.alias, value: lsqe_value})
                    set lsqe_values to push(lsqe_values, lsqe_value)
                end
                set lsqe_results to push(lsqe_results, {values: lsqe_values, cells: lsqe_cells, first: lsqe_entry})
            end
        end
    end
    if length(query.order_by) > 0 then
        set lsqe_results to ln_sql_sort_results(lsqe_results, query.order_by)
    end
    if query.limit is not nothing then
        if length(lsqe_results) > query.limit then
            set lsqe_results to take(lsqe_results, floor(query.limit))
        end
    end
    set lsqe_columns to []
    for each lsqe_item in lsqe_items
        set lsqe_columns to push(lsqe_columns, lsqe_item.alias)
    end
    set lsqe_rows to []
    for each lsqe_result in lsqe_results
        set lsqe_rows to push(lsqe_rows, lsqe_result.values)
    end
    give back {ok: yes, columns: lsqe_columns, rows: lsqe_rows, count: length(lsqe_rows), message: ""}
end

to ln_run_query(entries, sql)
    set lrq_parsed to ln_sql_parse(sql)
    if lrq_parsed.ok is no then
        give back {ok: no, columns: [], rows: [], count: 0, message: lrq_parsed.message}
    end
    give back ln_sql_execute(entries, lrq_parsed.query)
end

to ln_render_query(result)
    if result.ok is no then
        give back "SQL error: " + result.message
    end
    set lrq_widths to []
    set lrq_col_i to 0
    while lrq_col_i < length(result.columns)
        set lrq_width to length(ln_display(result.columns[lrq_col_i]))
        for each lrq_row in result.rows
            if lrq_col_i < length(lrq_row) then
                set lrq_cell_width to length(ln_display(lrq_row[lrq_col_i]))
                if lrq_cell_width > lrq_width then
                    set lrq_width to lrq_cell_width
                end
            end
        end
        set lrq_widths to push(lrq_widths, lrq_width)
        set lrq_col_i to lrq_col_i + 1
    end
    set lrq_header to []
    set lrq_separator to []
    set lrq_i to 0
    while lrq_i < length(result.columns)
        set lrq_header to push(lrq_header, ln_pad_right(result.columns[lrq_i], lrq_widths[lrq_i]))
        set lrq_separator to push(lrq_separator, ln_repeat("-", lrq_widths[lrq_i]))
        set lrq_i to lrq_i + 1
    end
    set lrq_lines to [text.join(lrq_header, " | "), text.join(lrq_separator, "-+-")]
    if length(result.rows) is 0 then
        set lrq_lines to push(lrq_lines, "(no rows)")
    else
        for each lrq_row in result.rows
            set lrq_cells to []
            set lrq_j to 0
            while lrq_j < length(result.columns)
                set lrq_cell to ""
                if lrq_j < length(lrq_row) then
                    set lrq_cell to ln_display(lrq_row[lrq_j])
                end
                set lrq_cells to push(lrq_cells, ln_pad_right(lrq_cell, lrq_widths[lrq_j]))
                set lrq_j to lrq_j + 1
            end
            set lrq_lines to push(lrq_lines, text.join(lrq_cells, " | "))
        end
    end
    give back text.join(lrq_lines, "\n")
end

to ln_parse_arguments(arguments)
    set lpa_options to {files: [], filters: [], levels: [], texts: [], regex: "", logger: "", since: "", before: "", field_filters: [], query: "", color: no, numbers: yes, stats: no, json: no, raw: no, source: no, limit: nothing, help: no, version: no, error: nothing}
    set lpa_i to 0
    set lpa_stop to no
    while lpa_i < length(arguments)
        set lpa_arg to arguments[lpa_i]
        if lpa_stop is yes then
            set lpa_options.files to push(lpa_options.files, lpa_arg)
            set lpa_i to lpa_i + 1
        else if lpa_arg is "--" then
            set lpa_stop to yes
            set lpa_i to lpa_i + 1
        else if lpa_arg is "--help" or lpa_arg is "-h" then
            set lpa_options.help to yes
            set lpa_i to lpa_i + 1
        else if lpa_arg is "--version" or lpa_arg is "-v" then
            set lpa_options.version to yes
            set lpa_i to lpa_i + 1
        else if lpa_arg is "--color" then
            set lpa_options.color to yes
            set lpa_i to lpa_i + 1
        else if lpa_arg is "--no-color" then
            set lpa_options.color to no
            set lpa_i to lpa_i + 1
        else if lpa_arg is "--numbers" then
            set lpa_options.numbers to yes
            set lpa_i to lpa_i + 1
        else if lpa_arg is "--no-numbers" then
            set lpa_options.numbers to no
            set lpa_i to lpa_i + 1
        else if lpa_arg is "--stats" then
            set lpa_options.stats to yes
            set lpa_i to lpa_i + 1
        else if lpa_arg is "--json" then
            set lpa_options.json to yes
            set lpa_i to lpa_i + 1
        else if lpa_arg is "--raw" then
            set lpa_options.raw to yes
            set lpa_i to lpa_i + 1
        else if lpa_arg is "--source" then
            set lpa_options.source to yes
            set lpa_i to lpa_i + 1
        else if lpa_arg is "--level" or lpa_arg is "-l" then
            if lpa_i + 1 >= length(arguments) then
                set lpa_options.error to lpa_arg + " needs a comma separated level list."
                give back lpa_options
            end
            set lpa_options.levels to ln_normalize_levels(arguments[lpa_i + 1])
            set lpa_i to lpa_i + 2
        else if lpa_arg is "--filter" or lpa_arg is "-f" then
            if lpa_i + 1 >= length(arguments) then
                set lpa_options.error to lpa_arg + " needs text."
                give back lpa_options
            end
            set lpa_options.texts to push(lpa_options.texts, arguments[lpa_i + 1])
            set lpa_i to lpa_i + 2
        else if lpa_arg is "--regex" or lpa_arg is "-r" then
            if lpa_i + 1 >= length(arguments) then
                set lpa_options.error to lpa_arg + " needs a pattern."
                give back lpa_options
            end
            set lpa_options.regex to arguments[lpa_i + 1]
            set lpa_i to lpa_i + 2
        else if lpa_arg is "--logger" then
            if lpa_i + 1 >= length(arguments) then
                set lpa_options.error to "--logger needs a name."
                give back lpa_options
            end
            set lpa_options.logger to arguments[lpa_i + 1]
            set lpa_i to lpa_i + 2
        else if lpa_arg is "--since" then
            if lpa_i + 1 >= length(arguments) then
                set lpa_options.error to "--since needs a timestamp."
                give back lpa_options
            end
            set lpa_options.since to arguments[lpa_i + 1]
            set lpa_i to lpa_i + 2
        else if lpa_arg is "--until" then
            if lpa_i + 1 >= length(arguments) then
                set lpa_options.error to "--until needs a timestamp."
                give back lpa_options
            end
            set lpa_options.before to arguments[lpa_i + 1]
            set lpa_i to lpa_i + 2
        else if lpa_arg is "--field" then
            if lpa_i + 1 >= length(arguments) then
                set lpa_options.error to "--field needs NAME=VALUE."
                give back lpa_options
            end
            set lpa_pair to arguments[lpa_i + 1]
            set lpa_sep to text.index_of(lpa_pair, "=")
            if lpa_sep is nothing or lpa_sep is 0 then
                set lpa_options.error to "--field needs NAME=VALUE."
                give back lpa_options
            end
            set lpa_options.field_filters to push(lpa_options.field_filters, {name: text.slice(lpa_pair, 0, lpa_sep), operator: "equals", value: text.slice(lpa_pair, lpa_sep + 1, length(lpa_pair) - lpa_sep - 1)})
            set lpa_i to lpa_i + 2
        else if lpa_arg is "--query" or lpa_arg is "-q" then
            if lpa_i + 1 >= length(arguments) then
                set lpa_options.error to lpa_arg + " needs a SQL query."
                give back lpa_options
            end
            set lpa_options.query to arguments[lpa_i + 1]
            set lpa_i to lpa_i + 2
        else if lpa_arg is "--limit" or lpa_arg is "-n" then
            if lpa_i + 1 >= length(arguments) then
                set lpa_options.error to lpa_arg + " needs a number."
                give back lpa_options
            end
            set lpa_limit to ln_number_value(arguments[lpa_i + 1])
            if lpa_limit is nothing then
                set lpa_options.error to lpa_arg + " needs a non-negative number."
                give back lpa_options
            end
            if lpa_limit < 0 then
                set lpa_options.error to lpa_arg + " needs a non-negative number."
                give back lpa_options
            end
            set lpa_options.limit to lpa_limit
            set lpa_i to lpa_i + 2
        else if starts_with(lpa_arg, "-") then
            set lpa_options.error to "Unknown option: " + lpa_arg
            give back lpa_options
        else
            set lpa_options.files to push(lpa_options.files, lpa_arg)
            set lpa_i to lpa_i + 1
        end
    end
    give back lpa_options
end

to ln_build_filter(options)
    give back {levels: options.levels, texts: options.texts, regex: options.regex, logger: options.logger, since: options.since, before: options.before, field_filters: options.field_filters, invert: no, limit: options.limit}
end

to ln_usage()
    set lu_lines to ["app-lnav - terminal log file navigator with highlighting, filtering and SQL", "", "Usage:", "  rb run src/app-lnav.rb [options] FILE [FILE...]", "", "Options:", "  --level LIST         keep levels such as ERROR,WARN or INFO", "  --filter TEXT        keep lines containing TEXT; repeatable", "  --regex PATTERN      keep lines matching a regular expression", "  --logger NAME        keep lines whose logger contains NAME", "  --since STAMP        keep lines at or after STAMP", "  --until STAMP        keep lines at or before STAMP", "  --field NAME=VALUE   keep lines whose field equals VALUE", "  --query SQL          run a SQL SELECT over the parsed log lines", "  --limit N            show at most N lines or rows", "  --stats              print level and time summary counts", "  --raw                print the original log lines", "  --source             show the source file for each line", "  --color              enable ANSI severity highlighting", "  --no-color           disable ANSI severity highlighting", "  --no-numbers         hide line numbers", "  --json               print parsed entries or query rows as JSON", "  --help               show this help", "", "SQL: SELECT columns FROM logs WHERE conditions GROUP BY column ORDER BY column LIMIT n", "Functions: count, sum, avg, min, max, lower, upper, length, trim", "Where operators: = != > >= < <= LIKE IN IS NULL AND OR NOT", "", "Example:", "  rb run src/app-lnav.rb --level ERROR --query \"SELECT logger, count(*) AS n FROM logs GROUP BY logger ORDER BY n DESC\" app.log"]
    give back text.join(lu_lines, "\n")
end

to ln_validate_regex(pattern)
    if to_text(pattern) is "" then
        give back {ok: yes, message: ""}
    end
    try
        regex.is_match("", pattern)
        give back {ok: yes, message: ""}
    catch lvr_error
        give back {ok: no, message: "Invalid regular expression: " + to_text(lvr_error)}
    end
end

to ln_run(arguments)
    set lru_options to ln_parse_arguments(arguments)
    if lru_options.error is not nothing then
        give back {ok: no, output: "", message: lru_options.error}
    end
    if lru_options.help is yes then
        give back {ok: yes, output: ln_usage(), message: ""}
    end
    if lru_options.version is yes then
        give back {ok: yes, output: "app-lnav 0.1.0", message: ""}
    end
    if length(lru_options.files) is 0 then
        give back {ok: no, output: "", message: "No log file given. Try --help."}
    end
    set lru_regex to ln_validate_regex(lru_options.regex)
    if lru_regex.ok is no then
        give back {ok: no, output: "", message: lru_regex.message}
    end
    set lru_loaded to ln_load_files(lru_options.files)
    if lru_loaded.ok is no then
        give back {ok: no, output: "", message: lru_loaded.message}
    end
    set lru_filtered to ln_filter_entries(lru_loaded.entries, ln_build_filter(lru_options))
    if lru_options.query is not "" then
        set lru_query to ln_run_query(lru_filtered, lru_options.query)
        if lru_query.ok is no then
            give back {ok: no, output: "", message: lru_query.message}
        end
        if lru_options.json is yes then
            give back {ok: yes, output: json.stringify({columns: lru_query.columns, rows: lru_query.rows, count: lru_query.count}), message: ""}
        end
        give back {ok: yes, output: ln_render_query(lru_query), message: ""}
    end
    if lru_options.stats is yes then
        set lru_stats to ln_stats(lru_filtered)
        if lru_options.json is yes then
            give back {ok: yes, output: json.stringify(lru_stats), message: ""}
        end
        give back {ok: yes, output: ln_render_stats(lru_stats), message: ""}
    end
    if lru_options.json is yes then
        give back {ok: yes, output: json.stringify({count: length(lru_filtered), entries: lru_filtered}), message: ""}
    end
    set lru_render_options to {color: lru_options.color, numbers: lru_options.numbers, raw: lru_options.raw, show_source: lru_options.source or length(lru_options.files) > 1}
    give back {ok: yes, output: ln_render(lru_filtered, lru_render_options), message: ""}
end

to ln_main(arguments)
    set lm_result to ln_run(arguments)
    if lm_result.ok is yes then
        say lm_result.output
    else
        console.error("Error: " + lm_result.message)
    end
end
