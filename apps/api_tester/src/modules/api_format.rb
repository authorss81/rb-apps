module ApiFormat
    constant MAX_PRETTY_BYTES to 262144
    constant MAX_PRETTY_DEPTH to 128
    to strip_body_bom(sbb_text)
        if is_text(sbb_text) is no then
            give back ""
        end
        if length(sbb_text) >= 1 then
            if text.slice(sbb_text, 0, 1) is "\uFEFF" then
                give back text.slice(sbb_text, 1, length(sbb_text) - 1)
            end
        end
        give back sbb_text
    end
    to is_finite_number(ifn_value)
        if is_number(ifn_value) is no then
            give back no
        end
        if ifn_value is not ifn_value then
            give back no
        end
        if ifn_value - ifn_value is not 0 then
            give back no
        end
        give back yes
    end
    to indent_text(it_level)
        if is_finite_number(it_level) is no then
            give back ""
        end
        set it_floor to math.floor(it_level)
        if it_floor < 0 then
            set it_floor to 0
        end
        if it_floor > 256 then
            set it_floor to 256
        end
        set it_parts to []
        set it_i to 0
        while it_i < it_floor
            append("it_parts", "  ")
            set it_i to it_i + 1
        end
        give back join(it_parts, "")
    end
    to pretty_json(pj_value, pj_level)
        give back ApiFormat.pretty_text(json.stringify(pj_value), pj_level)
    end
    to pretty_text(pt_text, pt_level)
        if is_text(pt_text) is no then
            give back to_text(pt_text)
        end
        if length(bytes.from_text(pt_text)) > MAX_PRETTY_BYTES then
            give back pt_text
        end
        set pt_parts to []
        set pt_depth to 0
        if is_finite_number(pt_level) then
            set pt_depth to math.floor(pt_level)
            if pt_depth < 0 then
                set pt_depth to 0
            end
        end
        if pt_depth > MAX_PRETTY_DEPTH then
            give back pt_text
        end
        set pt_in_string to no
        set pt_escaped to no
        set pt_i to 0
        set pt_out_chars to 0
        while pt_i < length(pt_text)
            set pt_char to text.slice(pt_text, pt_i, 1)
            if pt_in_string is yes then
                append("pt_parts", pt_char)
                set pt_out_chars to pt_out_chars + 1
                if pt_escaped is yes then
                    set pt_escaped to no
                else if pt_char is "\\" then
                    set pt_escaped to yes
                else if pt_char is "\"" then
                    set pt_in_string to no
                end
            else if pt_char is "\"" then
                set pt_in_string to yes
                append("pt_parts", pt_char)
                set pt_out_chars to pt_out_chars + 1
            else if pt_char is "{" or pt_char is "[" then
                append("pt_parts", pt_char)
                set pt_out_chars to pt_out_chars + 1
                set pt_depth to pt_depth + 1
                if pt_depth > MAX_PRETTY_DEPTH then
                    give back pt_text
                end
                set pt_next to ""
                if pt_i + 1 < length(pt_text) then
                    set pt_next to text.slice(pt_text, pt_i + 1, 1)
                end
                if pt_char is "{" and pt_next is "}" or pt_char is "[" and pt_next is "]" then
                    append("pt_parts", pt_next)
                    set pt_out_chars to pt_out_chars + 1
                    set pt_depth to pt_depth - 1
                    set pt_i to pt_i + 1
                else
                    append("pt_parts", "\n")
                    append("pt_parts", indent_text(pt_depth))
                    set pt_out_chars to pt_out_chars + 1 + pt_depth * 2
                end
            else if pt_char is "}" or pt_char is "]" then
                set pt_depth to pt_depth - 1
                append("pt_parts", "\n")
                append("pt_parts", indent_text(pt_depth))
                append("pt_parts", pt_char)
                set pt_out_chars to pt_out_chars + 2 + pt_depth * 2
            else if pt_char is "," then
                append("pt_parts", ",\n")
                append("pt_parts", indent_text(pt_depth))
                set pt_out_chars to pt_out_chars + 2 + pt_depth * 2
            else if pt_char is ":" then
                append("pt_parts", ": ")
                set pt_out_chars to pt_out_chars + 2
            else if pt_char is " " or pt_char is "\t" or pt_char is "\n" or pt_char is "\r" then
                set pt_parts to pt_parts
            else
                append("pt_parts", pt_char)
                set pt_out_chars to pt_out_chars + 1
            end
            if pt_out_chars > MAX_PRETTY_BYTES then
                give back pt_text
            end
            set pt_i to pt_i + 1
        end
        give back join(pt_parts, "")
    end
    to char_codepoint(cc_value)
        if is_text(cc_value) is no then
            give back -1
        end
        set cc_bytes to bytes.from_text(cc_value)
        set cc_count to length(cc_bytes)
        if cc_count <= 0 then
            give back 0
        end
        if cc_count is 1 then
            set cc_b0 to cc_bytes[0]
            if cc_b0 < 128 then
                give back cc_b0
            end
            give back -1
        end
        if cc_count is 2 then
            set cc_b0 to cc_bytes[0]
            set cc_b1 to cc_bytes[1]
            if cc_b0 < 194 or cc_b0 > 223 then
                give back -1
            end
            if cc_b1 < 128 or cc_b1 > 191 then
                give back -1
            end
            give back cc_b0 % 32 * 64 + cc_b1 % 64
        end
        if cc_count is 3 then
            set cc_b0 to cc_bytes[0]
            set cc_b1 to cc_bytes[1]
            set cc_b2 to cc_bytes[2]
            if cc_b0 < 224 or cc_b0 > 239 then
                give back -1
            end
            if cc_b1 < 128 or cc_b1 > 191 then
                give back -1
            end
            if cc_b2 < 128 or cc_b2 > 191 then
                give back -1
            end
            if cc_b0 is 224 and cc_b1 < 160 then
                give back -1
            end
            if cc_b0 is 237 and cc_b1 > 159 then
                give back -1
            end
            give back cc_b0 % 16 * 4096 + cc_b1 % 64 * 64 + cc_b2 % 64
        end
        if cc_count is 4 then
            set cc_b0 to cc_bytes[0]
            set cc_b1 to cc_bytes[1]
            set cc_b2 to cc_bytes[2]
            set cc_b3 to cc_bytes[3]
            if cc_b0 < 240 or cc_b0 > 244 then
                give back -1
            end
            if cc_b1 < 128 or cc_b1 > 191 then
                give back -1
            end
            if cc_b2 < 128 or cc_b2 > 191 then
                give back -1
            end
            if cc_b3 < 128 or cc_b3 > 191 then
                give back -1
            end
            if cc_b0 is 240 and cc_b1 < 144 then
                give back -1
            end
            if cc_b0 is 244 and cc_b1 > 143 then
                give back -1
            end
            give back cc_b0 % 8 * 262144 + cc_b1 % 64 * 4096 + cc_b2 % 64 * 64 + cc_b3 % 64
        end
        give back -1
    end
    to unsafe_output_codepoint(uo_value)
        if is_finite_number(uo_value) is no then
            give back yes
        end
        set uo_code to math.floor(uo_value)
        if uo_code is 9 or uo_code is 10 or uo_code is 13 then
            give back no
        end
        if uo_code < 32 then
            give back yes
        end
        if uo_code is 127 then
            give back yes
        end
        if uo_code >= 128 and uo_code <= 159 then
            give back yes
        end
        if uo_code is 173 or uo_code is 1564 then
            give back yes
        end
        if uo_code >= 8203 and uo_code <= 8207 then
            give back yes
        end
        if uo_code >= 8232 and uo_code <= 8238 then
            give back yes
        end
        if uo_code >= 8288 and uo_code <= 8297 then
            give back yes
        end
        if uo_code is 65279 then
            give back yes
        end
        if uo_code >= 65529 and uo_code <= 65531 then
            give back yes
        end
        // XML 1.0 forbids surrogates, U+FFFE/U+FFFF, and non-characters.
        if uo_code >= 55296 and uo_code <= 57343 then
            give back yes
        end
        if uo_code > 1114111 then
            give back yes
        end
        if uo_code is 65534 or uo_code is 65535 then
            give back yes
        end
        if uo_code >= 64976 and uo_code <= 65007 then
            give back yes
        end
        if uo_code >= 65534 and uo_code <= 1114111 then
            set uo_plane_low to uo_code % 65536
            if uo_plane_low is 65534 or uo_plane_low is 65535 then
                give back yes
            end
        end
        give back no
    end
    to sanitize_text(sa_value)
        set sa_source to to_text(sa_value)
        set sa_parts to []
        set sa_i to 0
        while sa_i < length(sa_source)
            set sa_char to text.slice(sa_source, sa_i, 1)
            set sa_code to char_codepoint(sa_char)
            if sa_code is 9 or sa_code is 10 or sa_code is 13 then
                append("sa_parts", " ")
            else if unsafe_output_codepoint(sa_code) is yes then
                append("sa_parts", "?")
            else
                append("sa_parts", sa_char)
            end
            set sa_i to sa_i + 1
        end
        give back join(sa_parts, "")
    end
    to format_body(fb_body)
        import ApiRequests
        set fb_text to to_text(fb_body)
        if trim(fb_text) is "" then
            give back fb_text
        end
        if length(bytes.from_text(fb_text)) > MAX_PRETTY_BYTES then
            give back fb_text
        end
        set fb_parsed_result to ApiRequests.json_parse_safe(strip_body_bom(fb_text), 64, 200000)
        if fb_parsed_result.ok is yes then
            set fb_parsed to fb_parsed_result.value
            if is_record(fb_parsed) or is_list(fb_parsed) then
                give back pretty_json(fb_parsed, 0)
            end
        end
        give back fb_text
    end
    to render_value(rv_value)
        if is_text(rv_value) then
            give back json.stringify(rv_value)
        end
        if is_record(rv_value) or is_list(rv_value) or rv_value is yes or rv_value is no or rv_value is nothing then
            give back json.stringify(rv_value)
        end
        give back to_text(rv_value)
    end
    to af_record_get(record, name, fallback)
        if is_record(record) is no then
            give back fallback
        end
        for each key in keys(record)
            if key is name then
                set found to collections.field(record, key)
                if found is not nothing then
                    give back found
                end
                give back fallback
            end
        end
        give back fallback
    end
    to af_list_or_empty(ale_value)
        if is_list(ale_value) then
            give back ale_value
        end
        give back []
    end
    to format_assertion(fa_result)
        set fa_status to "FAIL"
        if af_record_get(fa_result, "passed", no) is yes then
            set fa_status to "PASS"
        end
        set fa_line to fa_status + " " + to_text(af_record_get(fa_result, "path", "body")) + " " + to_text(af_record_get(fa_result, "operator", "equals"))
        set fa_expected to af_record_get(fa_result, "expected", nothing)
        if fa_expected is not nothing then
            set fa_line to fa_line + " " + render_value(fa_expected)
        end
        set fa_message to to_text(af_record_get(fa_result, "message", ""))
        if af_record_get(fa_result, "passed", no) is no and fa_message is not "" then
            set fa_line to fa_line + " (" + fa_message + ")"
        end
        give back sanitize_text(fa_line)
    end
    to format_entry(fe_entry)
        set fe_status to "FAIL"
        if af_record_get(fe_entry, "ok", no) is yes then
            set fe_status to "PASS"
        end
        set fe_request to af_record_get(fe_entry, "request", {})
        set fe_response to af_record_get(fe_entry, "response", {})
        set fe_assertions to af_record_get(fe_entry, "assertions", [])
        if is_list(fe_assertions) is no then
            set fe_assertions to []
        end
        set fe_lines to [fe_status + " " + sanitize_text(af_record_get(fe_request, "method", "GET")) + " " + sanitize_text(af_record_get(fe_request, "url", ""))]
        if af_record_get(fe_response, "ok", no) is no then
            set fe_lines to push(fe_lines, "  transport error: " + sanitize_text(af_record_get(fe_response, "error", "")))
        else
            set fe_body to format_body(af_record_get(fe_response, "body", ""))
            for each fe_body_line in text.split(fe_body, "\n")
                set fe_lines to push(fe_lines, "  " + sanitize_text(fe_body_line))
            end
        end
        if length(fe_assertions) is 0 then
            set fe_lines to push(fe_lines, "  (no assertions)")
        else
            for each fe_result in fe_assertions
                set fe_lines to push(fe_lines, "  " + format_assertion(fe_result))
            end
        end
        give back join(fe_lines, "\n")
    end
    to format_report(fr_report)
        set fr_name to af_record_get(fr_report, "name", "api_tester")
        set fr_requests to af_record_get(fr_report, "requests", [])
        if is_list(fr_requests) is no then
            set fr_requests to []
        end
        set fr_lines to ["API Tester: " + sanitize_text(fr_name), ""]
        for each fr_entry in fr_requests
            set fr_lines to push(fr_lines, format_entry(fr_entry))
            set fr_lines to push(fr_lines, "")
        end
        set fr_lines to push(fr_lines, "Requests: " + to_text(af_record_get(fr_report, "passed_requests", 0)) + "/" + to_text(af_record_get(fr_report, "total_requests", length(fr_requests))) + " passed")
        set fr_lines to push(fr_lines, "Assertions: " + to_text(af_record_get(fr_report, "passed_assertions", 0)) + "/" + to_text(af_record_get(fr_report, "total_assertions", 0)) + " passed")
        if af_record_get(fr_report, "ok", no) is yes then
            set fr_lines to push(fr_lines, "Result: PASS")
        else
            set fr_lines to push(fr_lines, "Result: FAIL")
        end
        give back join(fr_lines, "\n")
    end
    to one_line(fo_value)
        set fo_text to sanitize_text(fo_value)
        set fo_text to text.replace(fo_text, "\r", " ")
        set fo_text to text.replace(fo_text, "\n", " ")
        set fo_text to text.replace(fo_text, "\t", " ")
        give back fo_text
    end
    to xml_escape(xe_value)
        set xe_text to sanitize_text(xe_value)
        set xe_text to text.replace(xe_text, "&", "&amp;")
        set xe_text to text.replace(xe_text, "<", "&lt;")
        set xe_text to text.replace(xe_text, ">", "&gt;")
        set xe_text to text.replace(xe_text, "\"", "&quot;")
        set xe_text to text.replace(xe_text, "'", "&apos;")
        give back xe_text
    end
    to format_list(fl_suite)
        set fl_name to af_record_get(fl_suite, "name", "api_tester")
        set fl_requests to af_record_get(fl_suite, "requests", [])
        set fl_lines to ["Suite: " + sanitize_text(fl_name)]
        if is_list(fl_requests) is no then
            set fl_requests to []
        end
        if length(fl_requests) is 0 then
            set fl_lines to push(fl_lines, "(no requests)")
        else
            set fl_index to 0
            for each fl_request in fl_requests
                set fl_label to af_record_get(fl_request, "name", "")
                if to_text(fl_label) is "" then
                    set fl_label to to_text(af_record_get(fl_request, "method", "GET")) + " " + to_text(af_record_get(fl_request, "url", ""))
                end
                set fl_lines to push(fl_lines, to_text(fl_index + 1) + ". " + sanitize_text(fl_label))
                set fl_index to fl_index + 1
            end
        end
        give back join(fl_lines, "\n")
    end
    to format_tap(ft_report)
        set ft_requests to af_record_get(ft_report, "requests", [])
        if is_list(ft_requests) is no then
            set ft_requests to []
        end
        set ft_lines to ["TAP version 13", "1.." + to_text(length(ft_requests))]
        set ft_index to 0
        for each ft_entry in ft_requests
            set ft_name to af_record_get(ft_entry, "name", "")
            if to_text(ft_name) is "" then
                set ft_request to af_record_get(ft_entry, "request", {})
                set ft_name to to_text(af_record_get(ft_request, "method", "GET")) + " " + to_text(af_record_get(ft_request, "url", ""))
            end
            set ft_status to "not ok"
            if af_record_get(ft_entry, "ok", no) is yes then
                set ft_status to "ok"
            end
            if af_record_get(ft_entry, "skipped", no) is yes then
                set ft_status to "ok"
            end
            set ft_lines to push(ft_lines, ft_status + " " + to_text(ft_index + 1) + " - " + one_line(ft_name))
            if ft_status is "not ok" then
                set ft_message to "request failed"
                set ft_response to af_record_get(ft_entry, "response", {})
                if af_record_get(ft_response, "ok", yes) is no then
                    set ft_message to "transport error: " + one_line(af_record_get(ft_response, "error", ""))
                end
                set ft_assertions to af_record_get(ft_entry, "assertions", [])
                if is_list(ft_assertions) and af_record_get(ft_response, "ok", yes) is yes then
                    for each ft_assertion in ft_assertions
                        if af_record_get(ft_assertion, "passed", no) is no then
                            set ft_message to one_line(af_record_get(ft_assertion, "message", "assertion failed"))
                            break
                        end
                    end
                end
                set ft_lines to push(ft_lines, "  ---")
                set ft_lines to push(ft_lines, "  message: " + ft_message)
                set ft_lines to push(ft_lines, "  severity: fail")
                set ft_lines to push(ft_lines, "  ...")
            end
            set ft_index to ft_index + 1
        end
        set ft_comparison to af_record_get(ft_report, "comparison", nothing)
        if is_record(ft_comparison) then
            set ft_regressions to af_list_or_empty(af_record_get(ft_comparison, "regressions", []))
            set ft_fixed to af_list_or_empty(af_record_get(ft_comparison, "fixed", []))
            set ft_new to af_list_or_empty(af_record_get(ft_comparison, "new", []))
            set ft_removed to af_list_or_empty(af_record_get(ft_comparison, "removed", []))
            set ft_regressed_text to "no"
            if af_record_get(ft_comparison, "regressed", no) is yes then
                set ft_regressed_text to "yes"
            end
            set ft_lines to push(ft_lines, "# Baseline: regressed=" + ft_regressed_text + " regressions=" + to_text(length(ft_regressions)) + " fixed=" + to_text(length(ft_fixed)) + " new=" + to_text(length(ft_new)) + " removed=" + to_text(length(ft_removed)))
            for each ft_item in ft_regressions
                set ft_lines to push(ft_lines, "# REGRESSION " + one_line(af_record_get(ft_item, "name", "")))
            end
            for each ft_item in ft_fixed
                set ft_lines to push(ft_lines, "# FIXED " + one_line(af_record_get(ft_item, "name", "")))
            end
            for each ft_item in ft_new
                set ft_lines to push(ft_lines, "# NEW " + one_line(af_record_get(ft_item, "name", "")))
            end
            for each ft_item in ft_removed
                set ft_lines to push(ft_lines, "# REMOVED " + one_line(af_record_get(ft_item, "name", "")))
            end
        end
        give back join(ft_lines, "\n")
    end
    to junit_failure_text(jf_entry)
        set jf_lines to []
        set jf_response to af_record_get(jf_entry, "response", {})
        if af_record_get(jf_response, "ok", yes) is no then
            set jf_lines to push(jf_lines, "transport error: " + one_line(af_record_get(jf_response, "error", "")))
        end
        set jf_assertions to af_record_get(jf_entry, "assertions", [])
        if is_list(jf_assertions) then
            for each jf_assertion in jf_assertions
                if af_record_get(jf_assertion, "passed", no) is no then
                    set jf_lines to push(jf_lines, one_line(af_record_get(jf_assertion, "path", "")) + " " + one_line(af_record_get(jf_assertion, "operator", "")) + ": " + one_line(af_record_get(jf_assertion, "message", "assertion failed")))
                end
            end
        end
        if length(jf_lines) is 0 then
            set jf_lines to push(jf_lines, "request failed")
        end
        give back join(jf_lines, "\n")
    end
    to format_junit(fj_report)
        set fj_requests to af_record_get(fj_report, "requests", [])
        if is_list(fj_requests) is no then
            set fj_requests to []
        end
        set fj_failures to 0
        set fj_skipped to 0
        for each fj_entry in fj_requests
            if af_record_get(fj_entry, "skipped", no) is yes then
                set fj_skipped to fj_skipped + 1
            else if af_record_get(fj_entry, "ok", no) is no then
                set fj_failures to fj_failures + 1
            end
        end
        set fj_lines to ["<?xml version=\"1.0\" encoding=\"UTF-8\"?>", "<testsuite name=\"" + xml_escape(af_record_get(fj_report, "name", "api_tester")) + "\" tests=\"" + to_text(length(fj_requests)) + "\" failures=\"" + to_text(fj_failures) + "\" errors=\"0\" skipped=\"" + to_text(fj_skipped) + "\">"]
        set fj_comparison to af_record_get(fj_report, "comparison", nothing)
        if is_record(fj_comparison) then
            set fj_regressed_text to "false"
            if af_record_get(fj_comparison, "regressed", no) is yes then
                set fj_regressed_text to "true"
            end
            set fj_lines to push(fj_lines, "  <properties>")
            set fj_regressions to af_list_or_empty(af_record_get(fj_comparison, "regressions", []))
            set fj_fixed to af_list_or_empty(af_record_get(fj_comparison, "fixed", []))
            set fj_new to af_list_or_empty(af_record_get(fj_comparison, "new", []))
            set fj_removed to af_list_or_empty(af_record_get(fj_comparison, "removed", []))
            set fj_lines to push(fj_lines, "    <property name=\"regressed\" value=\"" + fj_regressed_text + "\"/>")
            set fj_lines to push(fj_lines, "    <property name=\"regressions\" value=\"" + to_text(length(fj_regressions)) + "\"/>")
            set fj_lines to push(fj_lines, "    <property name=\"fixed\" value=\"" + to_text(length(fj_fixed)) + "\"/>")
            set fj_lines to push(fj_lines, "    <property name=\"new\" value=\"" + to_text(length(fj_new)) + "\"/>")
            set fj_lines to push(fj_lines, "    <property name=\"removed\" value=\"" + to_text(length(fj_removed)) + "\"/>")
            for each fj_item in fj_regressions
                set fj_lines to push(fj_lines, "    <property name=\"regression\" value=\"" + xml_escape(af_record_get(fj_item, "name", "")) + "\"/>")
            end
            set fj_lines to push(fj_lines, "  </properties>")
        end
        for each fj_entry in fj_requests
            set fj_name to af_record_get(fj_entry, "name", "")
            if to_text(fj_name) is "" then
                set fj_request to af_record_get(fj_entry, "request", {})
                set fj_name to to_text(af_record_get(fj_request, "method", "GET")) + " " + to_text(af_record_get(fj_request, "url", ""))
            end
            if af_record_get(fj_entry, "skipped", no) is yes then
                set fj_lines to push(fj_lines, "  <testcase classname=\"api_tester\" name=\"" + xml_escape(fj_name) + "\"><skipped/></testcase>")
            else if af_record_get(fj_entry, "ok", no) is yes then
                set fj_lines to push(fj_lines, "  <testcase classname=\"api_tester\" name=\"" + xml_escape(fj_name) + "\"></testcase>")
            else
                set fj_message to one_line(junit_failure_text(fj_entry))
                set fj_lines to push(fj_lines, "  <testcase classname=\"api_tester\" name=\"" + xml_escape(fj_name) + "\"><failure message=\"" + xml_escape(fj_message) + "\">" + xml_escape(junit_failure_text(fj_entry)) + "</failure></testcase>")
            end
        end
        set fj_lines to push(fj_lines, "</testsuite>")
        give back join(fj_lines, "\n")
    end
    to format_comparison(fc_comparison)
        set fc_regressions to af_list_or_empty(af_record_get(fc_comparison, "regressions", []))
        set fc_fixed to af_list_or_empty(af_record_get(fc_comparison, "fixed", []))
        set fc_new to af_list_or_empty(af_record_get(fc_comparison, "new", []))
        set fc_removed to af_list_or_empty(af_record_get(fc_comparison, "removed", []))
        set fc_lines to ["Baseline: " + to_text(length(fc_regressions)) + " regressions, " + to_text(length(fc_fixed)) + " fixed, " + to_text(length(fc_new)) + " new, " + to_text(length(fc_removed)) + " removed, " + to_text(af_record_get(fc_comparison, "unchanged", 0)) + " unchanged"]
        for each fc_item in fc_regressions
            set fc_lines to push(fc_lines, "REGRESSION " + sanitize_text(af_record_get(fc_item, "name", "")))
        end
        for each fc_item in fc_fixed
            set fc_lines to push(fc_lines, "FIXED " + sanitize_text(af_record_get(fc_item, "name", "")))
        end
        for each fc_item in fc_new
            set fc_lines to push(fc_lines, "NEW " + sanitize_text(af_record_get(fc_item, "name", "")))
        end
        for each fc_item in fc_removed
            set fc_lines to push(fc_lines, "REMOVED " + sanitize_text(af_record_get(fc_item, "name", "")))
        end
        give back join(fc_lines, "\n")
    end
    to format_history_summary(fh_summary)
        set fh_flaky to af_record_get(fh_summary, "flaky", [])
        set fh_lines to ["History: " + to_text(af_record_get(fh_summary, "runs", 0)) + " runs, " + to_text(af_record_get(fh_summary, "passed_runs", 0)) + " passed, " + to_text(af_record_get(fh_summary, "failed_runs", 0)) + " failed, " + to_text(af_record_get(fh_summary, "pass_rate", 0)) + "% pass rate"]
        set fh_lines to push(fh_lines, "Attempts: " + to_text(af_record_get(fh_summary, "total_attempts", 0)) + ", retried requests: " + to_text(af_record_get(fh_summary, "retried_requests", 0)) + ", dry runs: " + to_text(af_record_get(fh_summary, "dry_runs", 0)) + ", regressions: " + to_text(af_record_get(fh_summary, "regressed_runs", 0)))
        set fh_total to to_text(af_record_get(fh_summary, "total_entries", 0))
        set fh_window to to_text(af_record_get(fh_summary, "summarized_entries", 0))
        if fh_total is not fh_window then
            set fh_lines to push(fh_lines, "Window: newest " + fh_window + " of " + fh_total + " entries")
        end
        if is_list(fh_flaky) then
            set fh_flaky_text to []
            for each fh_item in fh_flaky
                if is_text(fh_item) then
                    if trim(fh_item) is not "" then
                        append("fh_flaky_text", sanitize_text(fh_item))
                    end
                end
            end
            if length(fh_flaky_text) > 0 then
                set fh_lines to push(fh_lines, "Flaky: " + join(fh_flaky_text, ", "))
            end
        end
        give back join(fh_lines, "\n")
    end
    to format_history_verification(fv_verify)
        set fv_state to "OK"
        if af_record_get(fv_verify, "ok", no) is no then
            set fv_state to "FAILED"
        end
        set fv_lines to ["History verification: " + fv_state]
        set fv_lines to push(fv_lines, "Valid: " + to_text(af_record_get(fv_verify, "valid", 0)) + ", invalid: " + to_text(af_record_get(fv_verify, "invalid", 0)) + ", lines: " + to_text(af_record_get(fv_verify, "count", 0)) + ", bytes: " + to_text(af_record_get(fv_verify, "size", 0)))
        if af_record_get(fv_verify, "fresh", no) is yes then
            set fv_lines to push(fv_lines, "History file does not exist yet.")
        end
        set fv_error to af_record_get(fv_verify, "error", nothing)
        if is_text(fv_error) then
            if fv_error is not "" then
                set fv_lines to push(fv_lines, "Error: " + sanitize_text(fv_error))
            end
        end
        give back join(fv_lines, "\n")
    end
    export all
end
