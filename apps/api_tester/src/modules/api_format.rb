module ApiFormat
    to indent_text(it_level)
        set it_out to ""
        set it_i to 0
        while it_i < it_level
            set it_out to it_out + "  "
            set it_i to it_i + 1
        end
        give back it_out
    end
    to pretty_json(pj_value, pj_level)
        give back ApiFormat.pretty_text(json.stringify(pj_value), pj_level)
    end
    to pretty_text(pt_text, pt_level)
        set pt_out to ""
        set pt_depth to pt_level
        set pt_in_string to no
        set pt_escaped to no
        set pt_i to 0
        while pt_i < length(pt_text)
            set pt_char to text.slice(pt_text, pt_i, 1)
            if pt_in_string is yes then
                set pt_out to pt_out + pt_char
                if pt_escaped is yes then
                    set pt_escaped to no
                else if pt_char is "\\" then
                    set pt_escaped to yes
                else if pt_char is "\"" then
                    set pt_in_string to no
                end
            else if pt_char is "\"" then
                set pt_in_string to yes
                set pt_out to pt_out + pt_char
            else if pt_char is "{" or pt_char is "[" then
                set pt_out to pt_out + pt_char
                set pt_depth to pt_depth + 1
                set pt_next to ""
                if pt_i + 1 < length(pt_text) then
                    set pt_next to text.slice(pt_text, pt_i + 1, 1)
                end
                if pt_char is "{" and pt_next is "}" or pt_char is "[" and pt_next is "]" then
                    set pt_out to pt_out + pt_next
                    set pt_depth to pt_depth - 1
                    set pt_i to pt_i + 1
                else
                    set pt_out to pt_out + "\n" + indent_text(pt_depth)
                end
            else if pt_char is "}" or pt_char is "]" then
                set pt_depth to pt_depth - 1
                set pt_out to pt_out + "\n" + indent_text(pt_depth) + pt_char
            else if pt_char is "," then
                set pt_out to pt_out + ",\n" + indent_text(pt_depth)
            else if pt_char is ":" then
                set pt_out to pt_out + ": "
            else if pt_char is " " or pt_char is "\t" or pt_char is "\n" or pt_char is "\r" then
                set pt_out to pt_out
            else
                set pt_out to pt_out + pt_char
            end
            set pt_i to pt_i + 1
        end
        give back pt_out
    end
    to format_body(fb_body)
        set fb_text to to_text(fb_body)
        if trim(fb_text) is "" then
            give back fb_text
        end
        try
            set fb_parsed to json.parse(fb_text)
            if is_record(fb_parsed) or is_list(fb_parsed) then
                give back pretty_json(fb_parsed, 0)
            end
        catch fb_error
            give back fb_text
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
    to format_assertion(fa_result)
        set fa_status to "FAIL"
        if fa_result.passed is yes then
            set fa_status to "PASS"
        end
        set fa_line to fa_status + " " + fa_result.path + " " + fa_result.operator
        if fa_result.expected is not nothing then
            set fa_line to fa_line + " " + render_value(fa_result.expected)
        end
        if fa_result.passed is no and fa_result.message is not "" then
            set fa_line to fa_line + " (" + fa_result.message + ")"
        end
        give back fa_line
    end
    to format_entry(fe_entry)
        set fe_status to "FAIL"
        if fe_entry.ok is yes then
            set fe_status to "PASS"
        end
        set fe_lines to [fe_status + " " + fe_entry.request.method + " " + fe_entry.request.url]
        if fe_entry.response.ok is no then
            set fe_lines to push(fe_lines, "  transport error: " + to_text(fe_entry.response.error))
        else
            set fe_body to format_body(fe_entry.response.body)
            for each fe_body_line in text.split(fe_body, "\n")
                set fe_lines to push(fe_lines, "  " + fe_body_line)
            end
        end
        if length(fe_entry.assertions) is 0 then
            set fe_lines to push(fe_lines, "  (no assertions)")
        else
            for each fe_result in fe_entry.assertions
                set fe_lines to push(fe_lines, "  " + format_assertion(fe_result))
            end
        end
        give back join(fe_lines, "\n")
    end
    to format_report(fr_report)
        set fr_lines to ["API Tester: " + fr_report.name, ""]
        for each fr_entry in fr_report.requests
            set fr_lines to push(fr_lines, format_entry(fr_entry))
            set fr_lines to push(fr_lines, "")
        end
        set fr_lines to push(fr_lines, "Requests: " + to_text(fr_report.passed_requests) + "/" + to_text(fr_report.total_requests) + " passed")
        set fr_lines to push(fr_lines, "Assertions: " + to_text(fr_report.passed_assertions) + "/" + to_text(fr_report.total_assertions) + " passed")
        if fr_report.ok is yes then
            set fr_lines to push(fr_lines, "Result: PASS")
        else
            set fr_lines to push(fr_lines, "Result: FAIL")
        end
        give back join(fr_lines, "\n")
    end
    export all
end
