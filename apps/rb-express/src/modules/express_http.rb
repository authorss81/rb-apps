module ExpressHttp
    constant CRLF to "\r\n"
    constant TEXT_TYPE to "text/plain; charset=utf-8"
    constant HTML_TYPE to "text/html; charset=utf-8"
    constant JSON_TYPE to "application/json; charset=utf-8"
    constant FORM_TYPE to "application/x-www-form-urlencoded; charset=utf-8"
    constant OCTET_TYPE to "application/octet-stream"
    constant SERVER_NAME to "rb-express"
    constant SERVER_VERSION to "0.2.0"
    constant TOKEN_CHARS to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!#$%&'*+-.^_`|~"
    constant MAX_REQUEST_LINE_BYTES to 8192
    constant MAX_HEADER_LINE_BYTES to 8192
    constant MAX_HEADER_BYTES to 65536
    constant MAX_HEADER_COUNT to 100
    constant MAX_CHUNK_LINE to 8192

    to is_token_text(eh_value)
        if not is_text(eh_value) or eh_value is "" then
            give back no
        end
        set itk_index to 0
        while itk_index < length(eh_value)
            if text.index_of(TOKEN_CHARS, text.slice(eh_value, itk_index, 1)) is nothing then
                give back no
            end
            set itk_index to itk_index + 1
        end
        give back yes
    end

    to sanitize_header_text(eh_value)
        set sht_text to to_text(eh_value)
        set sht_text to text.replace(sht_text, "\r", " ")
        set sht_text to text.replace(sht_text, "\n", " ")
        give back sht_text
    end

    to is_digit_text(eh_value)
        if not is_text(eh_value) or eh_value is "" then
            give back no
        end
        set idt_index to 0
        while idt_index < length(eh_value)
            if text.index_of("0123456789", text.slice(eh_value, idt_index, 1)) is nothing then
                give back no
            end
            set idt_index to idt_index + 1
        end
        give back yes
    end

    to valid_status_code(eh_status)
        if not is_number(eh_status) then
            give back nothing
        end
        if floor(eh_status) is not eh_status then
            give back nothing
        end
        if eh_status < 100 or eh_status > 599 then
            give back nothing
        end
        give back eh_status
    end

    to slice_safe(eh_value, eh_start, eh_count)
        if not is_text(eh_value) then
            give back ""
        end
        set eh_start_ok to eh_start
        if eh_start_ok < 0 then
            set eh_start_ok to 0
        end
        if eh_start_ok > length(eh_value) then
            set eh_start_ok to length(eh_value)
        end
        set eh_count_ok to eh_count
        if eh_count_ok < 0 then
            set eh_count_ok to 0
        end
        set eh_stop to eh_start_ok + eh_count_ok
        if eh_stop > length(eh_value) then
            set eh_stop to length(eh_value)
        end
        if eh_stop < eh_start_ok then
            set eh_stop to eh_start_ok
        end
        give back text.slice(eh_value, eh_start_ok, eh_stop - eh_start_ok)
    end

    to char_at(eh_value, eh_index)
        if not is_text(eh_value) then
            give back ""
        end
        if eh_index < 0 or eh_index >= length(eh_value) then
            give back ""
        end
        give back text.slice(eh_value, eh_index, 1)
    end

    to byte_length(eh_value)
        if not is_text(eh_value) then
            give back 0
        end
        give back length(bytes_from_text(eh_value))
    end

    to take_bytes_checked(eh_value, eh_count)
        if not is_text(eh_value) then
            give back {ok: yes, text: ""}
        end
        set eh_bytes to bytes_from_text(eh_value)
        set eh_size to eh_count
        if eh_size < 0 then
            set eh_size to 0
        end
        if eh_size > length(eh_bytes) then
            set eh_size to length(eh_bytes)
        end
        set eh_result to {ok: yes, text: ""}
        try
            set eh_result.text to bytes_text(take(eh_bytes, eh_size))
        catch error
            set eh_result.ok to no
            set eh_result.text to ""
        end
        give back eh_result
    end

    to take_bytes(eh_value, eh_count)
        set eh_result to take_bytes_checked(eh_value, eh_count)
        give back eh_result.text
    end

    to strip_cr(eh_line)
        if not is_text(eh_line) then
            give back ""
        end
        if ends_with(eh_line, "\r") then
            give back slice_safe(eh_line, 0, length(eh_line) - 1)
        end
        give back eh_line
    end

    to is_blank_text(eh_value)
        if not is_text(eh_value) then
            give back yes
        end
        give back trim(eh_value) is ""
    end

    to hex_value(eh_char)
        if length(eh_char) is not 1 then
            give back nothing
        end
        give back text.index_of("0123456789abcdef", lowercase(eh_char))
    end

    to hex_to_number(eh_text)
        if not is_text(eh_text) then
            give back nothing
        end
        set eh_clean to trim(eh_text)
        if eh_clean is "" then
            give back nothing
        end
        set eh_number to 0
        set eh_index to 0
        while eh_index < length(eh_clean)
            set eh_digit to hex_value(char_at(eh_clean, eh_index))
            if eh_digit is nothing then
                give back nothing
            end
            set eh_number to eh_number * 16 + eh_digit
            set eh_index to eh_index + 1
        end
        give back eh_number
    end

    to percent_decode(eh_text, eh_plus)
        if not is_text(eh_text) then
            give back ""
        end
        set eh_bytes to []
        set eh_index to 0
        while eh_index < length(eh_text)
            set eh_char to char_at(eh_text, eh_index)
            if eh_char is "%" and eh_index + 2 < length(eh_text) then
                set eh_high to hex_value(char_at(eh_text, eh_index + 1))
                set eh_low to hex_value(char_at(eh_text, eh_index + 2))
                if eh_high is not nothing and eh_low is not nothing then
                    set eh_bytes to push(eh_bytes, eh_high * 16 + eh_low)
                    set eh_index to eh_index + 3
                else
                    for each eh_raw in bytes_from_text(eh_char)
                        set eh_bytes to push(eh_bytes, eh_raw)
                    end
                    set eh_index to eh_index + 1
                end
            else if eh_char is "+" and eh_plus is yes then
                set eh_bytes to push(eh_bytes, 32)
                set eh_index to eh_index + 1
            else
                for each eh_raw in bytes_from_text(eh_char)
                    set eh_bytes to push(eh_bytes, eh_raw)
                end
                set eh_index to eh_index + 1
            end
        end
        set eh_decoded to ""
        try
            set eh_decoded to bytes_text(eh_bytes)
        catch error
            give back eh_text
        end
        give back eh_decoded
    end

    to normalize_path(eh_path)
        set eh_value to eh_path
        if not is_text(eh_value) then
            set eh_value to "/"
        end
        set eh_value to text.replace(eh_value, "\\", "/")
        if not starts_with(eh_value, "/") then
            set eh_value to "/" + eh_value
        end
        set eh_parts to text.split(eh_value, "/")
        set eh_stack to []
        for each eh_part in eh_parts
            if eh_part is ".." then
                if length(eh_stack) > 0 then
                    set eh_stack to take(eh_stack, length(eh_stack) - 1)
                end
            else if eh_part is not "" and eh_part is not "." then
                set eh_stack to push(eh_stack, eh_part)
            end
        end
        set eh_out to "/" + join(eh_stack, "/")
        if ends_with(eh_value, "/") and eh_out is not "/" then
            set eh_out to eh_out + "/"
        end
        give back eh_out
    end

    to split_whitespace(eh_text)
        set eh_result to []
        set eh_current to ""
        set eh_index to 0
        while eh_index < length(eh_text)
            set eh_char to char_at(eh_text, eh_index)
            if eh_char is " " or eh_char is "\t" then
                if eh_current is not "" then
                    set eh_result to push(eh_result, eh_current)
                    set eh_current to ""
                end
            else
                set eh_current to eh_current + eh_char
            end
            set eh_index to eh_index + 1
        end
        if eh_current is not "" then
            set eh_result to push(eh_result, eh_current)
        end
        give back eh_result
    end

    to header_get(eh_headers, eh_name)
        if not is_list(eh_headers) or not is_text(eh_name) then
            give back nothing
        end
        set eh_want to lowercase(eh_name)
        for each eh_header in eh_headers
            if is_record(eh_header) then
                if is_text(eh_header.name) then
                    if lowercase(eh_header.name) is eh_want then
                        give back eh_header.value
                    end
                end
            end
        end
        give back nothing
    end

    to header_get_all(eh_headers, eh_name)
        set eh_result to []
        if not is_list(eh_headers) or not is_text(eh_name) then
            give back eh_result
        end
        set eh_want to lowercase(eh_name)
        for each eh_header in eh_headers
            if is_record(eh_header) then
                if is_text(eh_header.name) then
                    if lowercase(eh_header.name) is eh_want then
                        set eh_result to push(eh_result, eh_header.value)
                    end
                end
            end
        end
        give back eh_result
    end

    to header_add(eh_headers, eh_name, eh_value)
        set eh_result to eh_headers
        if not is_list(eh_result) then
            set eh_result to []
        end
        give back push(eh_result, {name: eh_name, value: to_text(eh_value)})
    end

    to header_set(eh_headers, eh_name, eh_value)
        set eh_result to []
        set eh_want to lowercase(to_text(eh_name))
        set eh_done to no
        if is_list(eh_headers) then
            for each eh_header in eh_headers
                if is_record(eh_header) then
                    set eh_header_name to eh_header.name
                    set eh_header_match to no
                    if is_text(eh_header_name) then
                        if lowercase(eh_header_name) is eh_want then
                            set eh_header_match to yes
                        end
                    end
                    if eh_header_match is yes then
                        if eh_done is no then
                            set eh_result to push(eh_result, {name: eh_name, value: to_text(eh_value)})
                            set eh_done to yes
                        end
                    else
                        set eh_result to push(eh_result, eh_header)
                    end
                end
            end
        end
        if eh_done is no then
            set eh_result to push(eh_result, {name: eh_name, value: to_text(eh_value)})
        end
        give back eh_result
    end

    to header_remove(eh_headers, eh_name)
        set eh_result to []
        if not is_list(eh_headers) then
            give back eh_result
        end
        set eh_want to lowercase(to_text(eh_name))
        for each eh_header in eh_headers
            if is_record(eh_header) then
                set eh_header_name to eh_header.name
                if is_text(eh_header_name) is no then
                    set eh_result to push(eh_result, eh_header)
                else if lowercase(eh_header_name) is not eh_want then
                    set eh_result to push(eh_result, eh_header)
                end
            end
        end
        give back eh_result
    end

    to framing_tokens(eft_headers, eft_name, eft_distinct)
        set eft_result to []
        set eft_values to header_get_all(eft_headers, eft_name)
        set eft_value_index to 0
        while eft_value_index < length(eft_values)
            set eft_raw_value to to_text(eft_values[eft_value_index])
            set eft_start to 0
            while eft_start <= length(eft_raw_value)
                set eft_remain to slice_safe(eft_raw_value, eft_start, length(eft_raw_value) - eft_start)
                set eft_comma to text.index_of(eft_remain, ",")
                set eft_segment to ""
                if eft_comma is nothing then
                    set eft_segment to eft_remain
                    set eft_start to length(eft_raw_value) + 1
                else
                    set eft_segment to slice_safe(eft_raw_value, eft_start, eft_comma)
                    set eft_start to eft_start + eft_comma + 1
                end
                set eft_part_text to trim(eft_segment)
                if eft_part_text is "" then
                    if eft_distinct is yes then
                        set eft_result to push(eft_result, eft_part_text)
                    end
                else
                    set eft_keep to yes
                    if eft_distinct is yes then
                        if contains(eft_result, eft_part_text) is yes then
                            set eft_keep to no
                        end
                    end
                    if eft_keep is yes then
                        set eft_result to push(eft_result, eft_part_text)
                    end
                end
            end
            set eft_value_index to eft_value_index + 1
        end
        give back eft_result
    end

    to header_merge(eh_headers, eh_extra)
        set eh_result to eh_headers
        if not is_list(eh_result) then
            set eh_result to []
        end
        if is_list(eh_extra) then
            for each eh_header in eh_extra
                if is_record(eh_header) then
                    if is_text(eh_header.name) then
                        set eh_result to header_set(eh_result, eh_header.name, eh_header.value)
                    end
                end
            end
        end
        give back eh_result
    end

    to parse_query(eh_query)
        set eh_result to []
        if not is_text(eh_query) or eh_query is "" then
            give back eh_result
        end
        set eh_parts to text.split(eh_query, "&")
        for each eh_part in eh_parts
            if eh_part is not "" then
                set eh_equal to text.index_of(eh_part, "=")
                set eh_name to eh_part
                set eh_value to ""
                if eh_equal is not nothing then
                    set eh_name to slice_safe(eh_part, 0, eh_equal)
                    set eh_value to slice_safe(eh_part, eh_equal + 1, length(eh_part) - eh_equal - 1)
                end
                set eh_result to push(eh_result, {name: percent_decode(eh_name, yes), value: percent_decode(eh_value, yes)})
            end
        end
        give back eh_result
    end

    to query_value(eh_pairs, eh_name)
        if not is_list(eh_pairs) then
            give back nothing
        end
        for each eh_pair in eh_pairs
            if is_record(eh_pair) then
                if eh_pair.name is eh_name then
                    give back eh_pair.value
                end
            end
        end
        give back nothing
    end

    to authority_relative_target(ar_target)
        set ar_slash to text.index_of(ar_target, "/")
        set ar_question to text.index_of(ar_target, "?")
        set ar_fragment to text.index_of(ar_target, "#")
        set ar_start to nothing
        if ar_slash is not nothing then
            set ar_start to ar_slash
        end
        if ar_question is not nothing then
            if ar_start is nothing then
                set ar_start to ar_question
            else if ar_question < ar_start then
                set ar_start to ar_question
            end
        end
        if ar_fragment is not nothing then
            if ar_start is nothing then
                set ar_start to ar_fragment
            else if ar_fragment < ar_start then
                set ar_start to ar_fragment
            end
        end
        if ar_start is nothing then
            give back "/"
        end
        give back slice_safe(ar_target, ar_start, length(ar_target) - ar_start)
    end

    to parse_target(eh_target)
        set eh_value to eh_target
        if not is_text(eh_value) then
            set eh_value to "/"
        end
        set eh_original_target to eh_value
        set eh_lower to lowercase(eh_value)
        if starts_with(eh_lower, "http://") then
            set eh_value to authority_relative_target(slice_safe(eh_value, 7, length(eh_value) - 7))
        else if starts_with(eh_lower, "https://") then
            set eh_value to authority_relative_target(slice_safe(eh_value, 8, length(eh_value) - 8))
        end
        set eh_fragment to text.index_of(eh_value, "#")
        if eh_fragment is not nothing then
            set eh_value to slice_safe(eh_value, 0, eh_fragment)
        end
        set eh_question to text.index_of(eh_value, "?")
        set eh_raw_path to eh_value
        set eh_query to ""
        if eh_question is not nothing then
            set eh_raw_path to slice_safe(eh_value, 0, eh_question)
            set eh_query to slice_safe(eh_value, eh_question + 1, length(eh_value) - eh_question - 1)
        end
        set eh_path to normalize_path(percent_decode(eh_raw_path, no))
        give back {path: eh_path, query: eh_query, query_params: parse_query(eh_query), target: eh_original_target}
    end

    to reason_phrase(eh_status)
        if eh_status is 100 then
            give back "Continue"
        else if eh_status is 101 then
            give back "Switching Protocols"
        else if eh_status is 102 then
            give back "Processing"
        else if eh_status is 200 then
            give back "OK"
        else if eh_status is 201 then
            give back "Created"
        else if eh_status is 202 then
            give back "Accepted"
        else if eh_status is 203 then
            give back "Non-Authoritative Information"
        else if eh_status is 204 then
            give back "No Content"
        else if eh_status is 205 then
            give back "Reset Content"
        else if eh_status is 206 then
            give back "Partial Content"
        else if eh_status is 207 then
            give back "Multi-Status"
        else if eh_status is 226 then
            give back "IM Used"
        else if eh_status is 300 then
            give back "Multiple Choices"
        else if eh_status is 301 then
            give back "Moved Permanently"
        else if eh_status is 302 then
            give back "Found"
        else if eh_status is 303 then
            give back "See Other"
        else if eh_status is 304 then
            give back "Not Modified"
        else if eh_status is 305 then
            give back "Use Proxy"
        else if eh_status is 307 then
            give back "Temporary Redirect"
        else if eh_status is 308 then
            give back "Permanent Redirect"
        else if eh_status is 400 then
            give back "Bad Request"
        else if eh_status is 401 then
            give back "Unauthorized"
        else if eh_status is 402 then
            give back "Payment Required"
        else if eh_status is 403 then
            give back "Forbidden"
        else if eh_status is 404 then
            give back "Not Found"
        else if eh_status is 405 then
            give back "Method Not Allowed"
        else if eh_status is 406 then
            give back "Not Acceptable"
        else if eh_status is 408 then
            give back "Request Timeout"
        else if eh_status is 409 then
            give back "Conflict"
        else if eh_status is 410 then
            give back "Gone"
        else if eh_status is 411 then
            give back "Length Required"
        else if eh_status is 412 then
            give back "Precondition Failed"
        else if eh_status is 413 then
            give back "Payload Too Large"
        else if eh_status is 414 then
            give back "URI Too Long"
        else if eh_status is 415 then
            give back "Unsupported Media Type"
        else if eh_status is 416 then
            give back "Range Not Satisfiable"
        else if eh_status is 417 then
            give back "Expectation Failed"
        else if eh_status is 418 then
            give back "I'm a Teapot"
        else if eh_status is 422 then
            give back "Unprocessable Entity"
        else if eh_status is 426 then
            give back "Upgrade Required"
        else if eh_status is 428 then
            give back "Precondition Required"
        else if eh_status is 429 then
            give back "Too Many Requests"
        else if eh_status is 431 then
            give back "Request Header Fields Too Large"
        else if eh_status is 451 then
            give back "Unavailable For Legal Reasons"
        else if eh_status is 500 then
            give back "Internal Server Error"
        else if eh_status is 501 then
            give back "Not Implemented"
        else if eh_status is 502 then
            give back "Bad Gateway"
        else if eh_status is 503 then
            give back "Service Unavailable"
        else if eh_status is 504 then
            give back "Gateway Timeout"
        else if eh_status is 511 then
            give back "Network Authentication Required"
        end
        give back "Unknown"
    end

    to make_response(eh_status, eh_headers, eh_body)
        set eh_text to eh_body
        if not is_text(eh_text) then
            if eh_text is nothing then
                set eh_text to ""
            else
                set eh_text to to_text(eh_text)
            end
        end
        set eh_header_list to eh_headers
        if not is_list(eh_header_list) then
            set eh_header_list to []
        end
        give back {status: eh_status, reason: reason_phrase(eh_status), headers: eh_header_list, body: eh_text}
    end

    to text_response(eh_status, eh_body, eh_type)
        set eh_content_type to eh_type
        if not is_text(eh_content_type) or eh_content_type is "" then
            set eh_content_type to TEXT_TYPE
        end
        set eh_headers to header_add([], "Content-Type", eh_content_type)
        give back make_response(eh_status, eh_headers, eh_body)
    end

    to html_response(eh_status, eh_body)
        give back text_response(eh_status, eh_body, HTML_TYPE)
    end

    to json_response(eh_status, eh_value, eh_headers)
        set eh_body to json.stringify(eh_value)
        set eh_result to header_set(eh_headers, "Content-Type", JSON_TYPE)
        give back make_response(eh_status, eh_result, eh_body)
    end

    to empty_response(eh_status)
        give back make_response(eh_status, [], "")
    end

    to redirect_response(eh_status, eh_location)
        set eh_headers to header_add([], "Location", eh_location)
        give back make_response(eh_status, eh_headers, "")
    end

    to serialize_response(eh_response, eh_method)
        set eh_status to 200
        if is_record(eh_response) then
            if is_number(eh_response.status) then
                set eh_status to eh_response.status
            end
        end
        if valid_status_code(eh_status) is nothing then
            set eh_status to 500
        end
        set eh_reason to reason_phrase(eh_status)
        if is_record(eh_response) then
            if is_text(eh_response.reason) then
                if trim(eh_response.reason) is not "" then
                    set eh_reason to eh_response.reason
                end
            end
        end
        set eh_headers to []
        set eh_body to ""
        if is_record(eh_response) then
            if is_list(eh_response.headers) then
                set eh_headers to eh_response.headers
            end
            if is_text(eh_response.body) then
                set eh_body to eh_response.body
            end
        end
        set eh_clean_headers to []
        for each eh_header in eh_headers
            if is_record(eh_header) then
                if is_text(eh_header.name) then
                    if is_token_text(eh_header.name) then
                        set eh_clean_headers to push(eh_clean_headers, eh_header)
                    end
                end
            end
        end
        set eh_headers to eh_clean_headers
        set eh_headers to header_remove(eh_headers, "Transfer-Encoding")
        set eh_headers to header_remove(eh_headers, "Trailer")
        set eh_headers to header_remove(eh_headers, "Connection")
        set eh_headers to header_remove(eh_headers, "Keep-Alive")
        set eh_headers to header_remove(eh_headers, "Proxy-Connection")
        set eh_headers to header_remove(eh_headers, "Upgrade")
        set eh_status_no_body to no
        if eh_status is 204 or eh_status is 304 then
            set eh_status_no_body to yes
        end
        if eh_status >= 100 and eh_status < 200 then
            set eh_status_no_body to yes
        end
        if eh_status_no_body is yes then
            set eh_headers to header_remove(eh_headers, "Content-Length")
        else if eh_status is 205 then
            set eh_headers to header_set(eh_headers, "Content-Length", "0")
        else
            set eh_headers to header_set(eh_headers, "Content-Length", to_text(byte_length(eh_body)))
        end
        set eh_no_body to no
        if eh_method is "HEAD" then
            set eh_no_body to yes
        end
        if eh_status_no_body is yes then
            set eh_no_body to yes
        end
        if eh_status is 205 then
            set eh_no_body to yes
        end
        if header_get(eh_headers, "Server") is nothing then
            set eh_headers to header_set(eh_headers, "Server", SERVER_NAME + "/" + SERVER_VERSION)
        end
        set eh_output to "HTTP/1.1 " + to_text(eh_status) + " " + sanitize_header_text(eh_reason) + CRLF
        for each eh_header in eh_headers
            if is_record(eh_header) then
                set eh_output to eh_output + sanitize_header_text(eh_header.name) + ": " + sanitize_header_text(eh_header.value) + CRLF
            end
        end
        set eh_output to eh_output + CRLF
        if eh_no_body is no then
            set eh_output to eh_output + eh_body
        end
        give back eh_output
    end

    to find_header_end(eh_text)
        set eh_crlf to text.index_of(eh_text, "\r\n\r\n")
        set eh_lf to text.index_of(eh_text, "\n\n")
        set eh_position to nothing
        set eh_width to 0
        if eh_crlf is not nothing then
            set eh_position to eh_crlf
            set eh_width to 4
        end
        if eh_lf is not nothing then
            if eh_position is nothing then
                set eh_position to eh_lf
                set eh_width to 2
            else if eh_lf < eh_position then
                set eh_position to eh_lf
                set eh_width to 2
            end
        end
        if eh_position is nothing then
            give back {found: no, index: 0, width: 0}
        end
        give back {found: yes, index: eh_position, width: eh_width}
    end

    to split_header_lines(eh_text)
        set eh_value to text.replace(eh_text, "\r\n", "\n")
        set eh_value to text.replace(eh_value, "\r", "\n")
        give back text.split(eh_value, "\n")
    end

    to is_method_token(eh_value)
        give back is_token_text(eh_value)
    end

    to parse_request_line(eh_line)
        set eh_tokens to split_whitespace(eh_line)
        if length(eh_tokens) is not 3 then
            give back {ok: no, message: "malformed request line"}
        end
        set eh_method to uppercase(eh_tokens[0])
        if is_method_token(eh_method) is no then
            give back {ok: no, message: "invalid method"}
        end
        set eh_version to eh_tokens[2]
        if length(eh_version) is not 8 then
            give back {ok: no, message: "unsupported HTTP version"}
        end
        if not starts_with(eh_version, "HTTP/1.") then
            give back {ok: no, message: "unsupported HTTP version"}
        end
        if is_digit_text(char_at(eh_version, 7)) is no then
            give back {ok: no, message: "unsupported HTTP version"}
        end
        give back {ok: yes, method: eh_method, target: eh_tokens[1], version: eh_version}
    end

    to parse_header_line(eh_line)
        set eh_colon to text.index_of(eh_line, ":")
        if eh_colon is nothing then
            give back {ok: no, message: "malformed header"}
        end
        set eh_raw_name to slice_safe(eh_line, 0, eh_colon)
        if eh_raw_name is not trim(eh_raw_name) then
            give back {ok: no, message: "invalid header name"}
        end
        set eh_name to eh_raw_name
        set eh_value to trim(slice_safe(eh_line, eh_colon + 1, length(eh_line) - eh_colon - 1))
        if eh_name is "" then
            give back {ok: no, message: "empty header name"}
        end
        if is_token_text(eh_name) is no then
            give back {ok: no, message: "invalid header name"}
        end
        give back {ok: yes, header: {name: eh_name, value: eh_value}}
    end

    to parse_head(eh_raw)
        if not is_text(eh_raw) then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: 0, status: 400, code: "bad_request", message: "request is not text"}
        end
        set eh_head to find_header_end(eh_raw)
        if eh_head.found is no then
            if byte_length(eh_raw) > MAX_HEADER_BYTES then
                give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: 0, status: 431, code: "headers_too_large", message: "request headers too large"}
            end
            give back {ok: no, need_more: yes, consumed: 0, request: nothing, head_length: 0, status: 400, code: "incomplete_headers", message: "incomplete headers"}
        end
        if eh_head.index + eh_head.width > MAX_HEADER_BYTES then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: 0, status: 431, code: "headers_too_large", message: "request headers too large"}
        end
        set eh_header_text to slice_safe(eh_raw, 0, eh_head.index)
        set eh_lines to split_header_lines(eh_header_text)
        set eh_first to 0
        while eh_first < length(eh_lines)
            if trim(eh_lines[eh_first]) is not "" then
                break
            end
            set eh_first to eh_first + 1
        end
        if eh_first >= length(eh_lines) then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: 0, status: 400, code: "bad_request", message: "missing request line"}
        end
        if byte_length(eh_lines[eh_first]) > MAX_REQUEST_LINE_BYTES then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: 0, status: 400, code: "request_line_too_long", message: "request line too long"}
        end
        set eh_line_result to parse_request_line(eh_lines[eh_first])
        if eh_line_result.ok is no then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: 0, status: 400, code: "bad_request", message: eh_line_result.message}
        end
        set eh_headers to []
        set eh_header_count to 0
        set eh_index to eh_first + 1
        while eh_index < length(eh_lines)
            set eh_line to eh_lines[eh_index]
            if trim(eh_line) is not "" then
                set eh_header_count to eh_header_count + 1
                if eh_header_count > MAX_HEADER_COUNT then
                    give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: 0, status: 431, code: "too_many_headers", message: "too many headers"}
                end
                if byte_length(eh_line) > MAX_HEADER_LINE_BYTES then
                    give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: 0, status: 431, code: "header_line_too_long", message: "header line too long"}
                end
                if starts_with(eh_line, " ") or starts_with(eh_line, "\t") then
                    give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: 0, status: 400, code: "bad_request", message: "obsolete line folding not allowed"}
                end
                set eh_header_result to parse_header_line(eh_line)
                if eh_header_result.ok is no then
                    give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: 0, status: 400, code: "bad_request", message: eh_header_result.message}
                end
                set eh_headers to push(eh_headers, eh_header_result.header)
            end
            set eh_index to eh_index + 1
        end
        set eh_host_values to header_get_all(eh_headers, "host")
        if length(eh_host_values) > 1 then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: 0, status: 400, code: "bad_request", message: "duplicate host header"}
        end
        if eh_line_result.version is "HTTP/1.1" then
            if length(eh_host_values) is 0 then
                give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: 0, status: 400, code: "bad_request", message: "missing host header"}
            end
            if trim(to_text(eh_host_values[0])) is "" then
                give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: 0, status: 400, code: "bad_request", message: "invalid host header"}
            end
        end
        set eh_target to parse_target(eh_line_result.target)
        set eh_request to {
            method: eh_line_result.method,
            target: eh_target.target,
            path: eh_target.path,
            query: eh_target.query,
            query_params: eh_target.query_params,
            version: eh_line_result.version,
            headers: eh_headers,
            body: nothing,
            raw_body: "",
            params: [],
            body_chunks: [],
            body_error: nothing
        }
        set eh_body_start to eh_head.index + eh_head.width
        give back {
            ok: yes,
            need_more: no,
            consumed: eh_body_start,
            request: eh_request,
            head_length: eh_body_start,
            message: ""
        }
    end

    to decode_chunked_text(eh_text)
        set eh_position to 0
        set eh_body to ""
        set eh_trailers to []
        while yes
            set eh_remain to slice_safe(eh_text, eh_position, length(eh_text) - eh_position)
            set eh_newline to text.index_of(eh_remain, "\n")
            if eh_newline is nothing then
                if byte_length(eh_remain) > MAX_CHUNK_LINE then
                    give back {ok: no, need_more: no, body: eh_body, trailers: eh_trailers, consumed: eh_position, message: "chunk size line too long"}
                end
                give back {ok: no, need_more: yes, body: eh_body, trailers: eh_trailers, consumed: eh_position, message: "incomplete chunk size"}
            end
            set eh_line_end to eh_position + eh_newline
            set eh_line to strip_cr(slice_safe(eh_text, eh_position, eh_line_end - eh_position))
            if byte_length(eh_line) > MAX_CHUNK_LINE then
                give back {ok: no, need_more: no, body: eh_body, trailers: eh_trailers, consumed: eh_position, message: "chunk size line too long"}
            end
            set eh_semi to text.index_of(eh_line, ";")
            if eh_semi is not nothing then
                set eh_line to slice_safe(eh_line, 0, eh_semi)
            end
            set eh_size to hex_to_number(trim(eh_line))
            if eh_size is nothing then
                give back {ok: no, need_more: no, body: eh_body, trailers: eh_trailers, consumed: eh_position, message: "invalid chunk size"}
            end
            set eh_data_start to eh_line_end + 1
            if eh_size is 0 then
                set eh_trailer_position to eh_data_start
                while yes
                    set eh_trailer_remain to slice_safe(eh_text, eh_trailer_position, length(eh_text) - eh_trailer_position)
                    set eh_trailer_newline to text.index_of(eh_trailer_remain, "\n")
                    if eh_trailer_newline is nothing then
                        give back {ok: no, need_more: yes, body: eh_body, trailers: eh_trailers, consumed: eh_trailer_position, message: "incomplete trailer"}
                    end
                    set eh_trailer_end to eh_trailer_position + eh_trailer_newline
                    set eh_trailer_line to strip_cr(slice_safe(eh_text, eh_trailer_position, eh_trailer_end - eh_trailer_position))
                    set eh_trailer_position to eh_trailer_end + 1
                    if trim(eh_trailer_line) is "" then
                        break
                    end
                    if byte_length(eh_trailer_line) > MAX_CHUNK_LINE then
                        give back {ok: no, need_more: no, body: eh_body, trailers: eh_trailers, consumed: eh_trailer_position, message: "invalid chunk trailer"}
                    end
                    set eh_trailer_result to parse_header_line(eh_trailer_line)
                    if eh_trailer_result.ok is yes then
                        set eh_trailers to push(eh_trailers, eh_trailer_result.header)
                    else
                        give back {ok: no, need_more: no, body: eh_body, trailers: eh_trailers, consumed: eh_trailer_position, message: "invalid chunk trailer"}
                    end
                end
                give back {ok: yes, need_more: no, body: eh_body, trailers: eh_trailers, consumed: eh_trailer_position, message: ""}
            end
            set eh_rest to slice_safe(eh_text, eh_data_start, length(eh_text) - eh_data_start)
            if byte_length(eh_rest) < eh_size then
                give back {ok: no, need_more: yes, body: eh_body, trailers: eh_trailers, consumed: eh_data_start, message: "incomplete chunk"}
            end
            set eh_chunk_result to take_bytes_checked(eh_rest, eh_size)
            if eh_chunk_result.ok is no then
                give back {ok: no, need_more: no, body: eh_body, trailers: eh_trailers, consumed: eh_position, message: "invalid chunk data"}
            end
            set eh_chunk to eh_chunk_result.text
            set eh_body to eh_body + eh_chunk
            set eh_position to eh_data_start + length(eh_chunk)
            if slice_safe(eh_text, eh_position, 2) is "\r\n" then
                set eh_position to eh_position + 2
            else if char_at(eh_text, eh_position) is "\n" then
                set eh_position to eh_position + 1
            else if eh_position >= length(eh_text) then
                give back {ok: no, need_more: yes, body: eh_body, trailers: eh_trailers, consumed: eh_position, message: "incomplete chunk terminator"}
            else if char_at(eh_text, eh_position) is "\r" and eh_position + 1 >= length(eh_text) then
                give back {ok: no, need_more: yes, body: eh_body, trailers: eh_trailers, consumed: eh_position, message: "incomplete chunk terminator"}
            else
                give back {ok: no, need_more: no, body: eh_body, trailers: eh_trailers, consumed: eh_position, message: "invalid chunk terminator"}
            end
        end
    end

    to parse_request(eh_raw)
        set eh_parsed to parse_head(eh_raw)
        if eh_parsed.ok is no then
            give back eh_parsed
        end
        set eh_body_start to eh_parsed.head_length
        set eh_body_text to slice_safe(eh_raw, eh_body_start, length(eh_raw) - eh_body_start)
        set eh_request to eh_parsed.request
        set eh_transfer_values to header_get_all(eh_request.headers, "transfer-encoding")
        set eh_length_values to header_get_all(eh_request.headers, "content-length")
        set eh_transfer_tokens to framing_tokens(eh_request.headers, "transfer-encoding", no)
        set eh_length_tokens to framing_tokens(eh_request.headers, "content-length", yes)
        if length(eh_length_values) > 0 and length(eh_length_tokens) is 0 then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: eh_body_start, message: "invalid content-length"}
        end
        set eh_empty_length to no
        for each eh_length_token in eh_length_tokens
            if trim(eh_length_token) is "" then
                set eh_empty_length to yes
            end
        end
        if eh_empty_length is yes then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: eh_body_start, message: "invalid content-length"}
        end
        if length(eh_length_tokens) > 1 then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: eh_body_start, message: "invalid content-length"}
        end
        if length(eh_transfer_values) > 0 and length(eh_transfer_tokens) is 0 then
            give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: eh_body_start, message: "unsupported transfer-encoding"}
        end
        set eh_body to ""
        set eh_consumed to eh_body_start
        set eh_chunked to no
        if length(eh_transfer_tokens) > 0 then
            if length(eh_length_tokens) > 0 then
                give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: eh_body_start, message: "conflicting framing"}
            end
            set eh_chunked_count to 0
            for each eh_transfer_token in eh_transfer_tokens
                if lowercase(trim(eh_transfer_token)) is "chunked" then
                    set eh_chunked_count to eh_chunked_count + 1
                else
                    give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: eh_body_start, message: "unsupported transfer-encoding"}
                end
            end
            if eh_chunked_count > 1 then
                give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: eh_body_start, message: "invalid transfer-encoding"}
            end
            set eh_chunked to yes
        end
        if eh_chunked is yes then
            set eh_decoded to decode_chunked_text(eh_body_text)
            if eh_decoded.ok is no then
                give back {ok: no, need_more: eh_decoded.need_more, consumed: 0, request: nothing, head_length: eh_body_start, message: eh_decoded.message}
            end
            set eh_body to eh_decoded.body
            set eh_consumed to eh_body_start + eh_decoded.consumed
        else if length(eh_length_tokens) > 0 then
            set eh_length_text to trim(eh_length_tokens[0])
            if is_digit_text(eh_length_text) is no then
                give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: eh_body_start, message: "invalid content-length"}
            end
            set eh_length to nothing
            try
                set eh_length to to_number(eh_length_text)
            catch error
                set eh_length to nothing
            end
            if eh_length is nothing then
                give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: eh_body_start, message: "invalid content-length"}
            end
            set eh_length to floor(eh_length)
            if byte_length(eh_body_text) < eh_length then
                give back {ok: no, need_more: yes, consumed: 0, request: nothing, head_length: eh_body_start, message: "incomplete body"}
            end
            set eh_taken to take_bytes_checked(eh_body_text, eh_length)
            if eh_taken.ok is no then
                give back {ok: no, need_more: no, consumed: 0, request: nothing, head_length: eh_body_start, message: "invalid content-length"}
            end
            set eh_body to eh_taken.text
            set eh_consumed to eh_body_start + length(eh_body)
        end
        set eh_request.body to eh_body
        set eh_request.raw_body to eh_body
        give back {
            ok: yes,
            need_more: no,
            consumed: eh_consumed,
            request: eh_request,
            head_length: eh_body_start,
            body: eh_body,
            message: ""
        }
    end

    export all
end
