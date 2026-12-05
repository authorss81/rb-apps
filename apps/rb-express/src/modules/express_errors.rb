import ExpressHttp
module ExpressErrors
    to code_for_status(ee_status)
        if ee_status is 400 then
            give back "bad_request"
        else if ee_status is 401 then
            give back "unauthorized"
        else if ee_status is 403 then
            give back "forbidden"
        else if ee_status is 404 then
            give back "not_found"
        else if ee_status is 405 then
            give back "method_not_allowed"
        else if ee_status is 406 then
            give back "not_acceptable"
        else if ee_status is 409 then
            give back "conflict"
        else if ee_status is 413 then
            give back "payload_too_large"
        else if ee_status is 415 then
            give back "unsupported_media_type"
        else if ee_status is 422 then
            give back "unprocessable_entity"
        else if ee_status is 429 then
            give back "too_many_requests"
        else if ee_status is 500 then
            give back "internal_error"
        else if ee_status is 501 then
            give back "not_implemented"
        else if ee_status is 502 then
            give back "bad_gateway"
        else if ee_status is 503 then
            give back "service_unavailable"
        else if ee_status is 504 then
            give back "gateway_timeout"
        end
        give back "error"
    end

    to default_message(ee_status)
        import ExpressHttp
        give back ExpressHttp.reason_phrase(ee_status)
    end

    to http_error(ee_status, ee_message, ee_code, ee_details)
        set ee_status_value to 500
        if is_number(ee_status) then
            set ee_status_value to ee_status
            if floor(ee_status_value) is not ee_status_value then
                set ee_status_value to 500
            else if ee_status_value < 100 or ee_status_value > 599 then
                set ee_status_value to 500
            end
        end
        set ee_message_value to ee_message
        set ee_message_missing to no
        if not is_text(ee_message_value) then
            set ee_message_missing to yes
        else if trim(ee_message_value) is "" then
            set ee_message_missing to yes
        end
        if ee_message_missing is yes then
            set ee_message_value to default_message(ee_status_value)
        end
        set ee_code_value to ee_code
        set ee_code_missing to no
        if not is_text(ee_code_value) then
            set ee_code_missing to yes
        else if trim(ee_code_value) is "" then
            set ee_code_missing to yes
        end
        if ee_code_missing is yes then
            set ee_code_value to code_for_status(ee_status_value)
        end
        give back {
            status: ee_status_value,
            status_text: default_message(ee_status_value),
            code: ee_code_value,
            message: ee_message_value,
            details: ee_details,
            headers: [],
            expose: ee_status_value < 500,
            type: "http_error",
            cause: nothing
        }
    end

    to is_http_error(ee_value)
        if not is_record(ee_value) then
            give back no
        end
        if is_number(ee_value.status) and is_text(ee_value.message) then
            give back yes
        end
        give back no
    end

    to normalize(ee_value, ee_status)
        if ee_value is nothing then
            give back nothing
        end
        set ee_default_status to 500
        if is_number(ee_status) then
            set ee_default_status to ee_status
        end
        if is_http_error(ee_value) is yes then
            set ee_original_status to ee_value.status
            set ee_status_value to 500
            if ExpressHttp.valid_status_code(ee_original_status) is not nothing then
                set ee_status_value to ee_original_status
            end
            set ee_result to ee_value
            set ee_result.status to ee_status_value
            if not is_list(ee_result.headers) then
                set ee_result.headers to []
            end
            if not is_text(ee_result.status_text) or ee_result.status_text is "" or ee_status_value is not ee_original_status then
                set ee_result.status_text to default_message(ee_status_value)
            end
            if not is_text(ee_result.message) or ee_result.message is "" then
                set ee_result.message to default_message(ee_status_value)
            end
            if not is_text(ee_result.code) or ee_result.code is "" then
                set ee_result.code to code_for_status(ee_status_value)
            end
            if not is_text(ee_result.type) or ee_result.type is "" then
                set ee_result.type to "http_error"
            end
            if ee_result.expose is nothing then
                set ee_result.expose to ee_status_value < 500
            end
            if ee_status_value is not ee_original_status then
                set ee_result.expose to ee_status_value < 500
            end
            give back ee_result
        end
        if is_record(ee_value) then
            set ee_status_value to ee_default_status
            if is_number(ee_value.status) then
                set ee_status_value to ee_value.status
            else if is_number(ee_value.statusCode) then
                set ee_status_value to ee_value.statusCode
            end
            set ee_message to nothing
            if is_text(ee_value.message) then
                set ee_message to ee_value.message
            end
            set ee_code to nothing
            if is_text(ee_value.code) then
                set ee_code to ee_value.code
            end
            set ee_details to nothing
            if ee_value.details is not nothing then
                set ee_details to ee_value.details
            end
            set ee_result to http_error(ee_status_value, ee_message, ee_code, ee_details)
            if is_list(ee_value.headers) then
                set ee_result.headers to ee_value.headers
            end
            if ee_value.expose is not nothing then
                set ee_result.expose to ee_value.expose
            end
            if ee_value.cause is not nothing then
                set ee_result.cause to ee_value.cause
            end
            give back ee_result
        end
        if is_text(ee_value) then
            give back http_error(ee_default_status, ee_value, nothing, nothing)
        end
        set ee_fallback to ""
        try
            set ee_fallback to to_text(ee_value)
        catch error
            set ee_fallback to "Unknown error"
        end
        give back http_error(ee_default_status, ee_fallback, nothing, nothing)
    end

    to from_failure(ee_value)
        set ee_result to normalize(ee_value, 500)
        if ee_result is nothing then
            set ee_result to http_error(500, "Internal Server Error", "internal_error", nothing)
        end
        give back ee_result
    end

    to from_message(ee_message)
        set ee_status to 500
        if contains(lowercase(to_text(ee_message)), "not found") then
            set ee_status to 404
        else if contains(lowercase(to_text(ee_message)), "invalid") then
            set ee_status to 400
        end
        give back normalize(to_text(ee_message), ee_status)
    end

    to with_headers(ee_error, ee_headers)
        import ExpressHttp
        set ee_result to normalize(ee_error, 500)
        if ee_result is nothing then
            set ee_result to http_error(500, "Internal Server Error", "internal_error", nothing)
        end
        set ee_result.headers to ExpressHttp.header_merge(ee_result.headers, ee_headers)
        give back ee_result
    end

    to request_id(ee_request)
        import ExpressHttp
        if not is_record(ee_request) then
            give back nothing
        end
        if is_text(ee_request.request_id) and ee_request.request_id is not "" then
            give back ee_request.request_id
        end
        set ee_header_id to ExpressHttp.header_get(ee_request.headers, "x-request-id")
        if ee_header_id is not nothing then
            if trim(ee_header_id) is not "" then
                give back trim(ee_header_id)
            end
        end
        give back nothing
    end

    to error_body(ee_error, ee_request)
        set ee_value to normalize(ee_error, 500)
        if ee_value is nothing then
            set ee_value to http_error(500, "Internal Server Error", "internal_error", nothing)
        end
        set ee_exposed to yes
        if ee_value.expose is no then
            set ee_exposed to no
        end
        set ee_message to ee_value.message
        if ee_exposed is no then
            set ee_message to ee_value.status_text
        end
        set ee_payload to {
            error: {
                code: ee_value.code,
                message: ee_message,
                status: ee_value.status
            }
        }
        set ee_inner to ee_payload.error
        if ee_exposed is yes and ee_value.details is not nothing then
            set ee_inner.details to ee_value.details
        end
        set ee_identifier to request_id(ee_request)
        if ee_identifier is not nothing then
            set ee_inner.request_id to ee_identifier
        end
        set ee_payload.error to ee_inner
        give back ee_payload
    end

    to error_response(ee_error, ee_request)
        import ExpressHttp
        set ee_value to normalize(ee_error, 500)
        if ee_value is nothing then
            set ee_value to http_error(500, "Internal Server Error", "internal_error", nothing)
        end
        set ee_payload to error_body(ee_value, ee_request)
        set ee_headers to ExpressHttp.header_set(ee_value.headers, "Content-Type", "application/json; charset=utf-8")
        set ee_identifier to request_id(ee_request)
        if ee_identifier is not nothing then
            set ee_headers to ExpressHttp.header_set(ee_headers, "X-Request-Id", ee_identifier)
        end
        set ee_result to ExpressHttp.make_response(ee_value.status, ee_headers, json.stringify(ee_payload))
        set ee_result.error to ee_value
        give back ee_result
    end

    to not_found(ee_request)
        set ee_error to http_error(404, "Not Found", "not_found", nothing)
        give back error_response(ee_error, ee_request)
    end

    to method_not_allowed(ee_request, ee_allowed)
        import ExpressHttp
        set ee_error to http_error(405, "Method Not Allowed", "method_not_allowed", {allowed: ee_allowed})
        set ee_error.headers to ExpressHttp.header_add([], "Allow", join(ee_allowed, ", "))
        give back error_response(ee_error, ee_request)
    end

    to bad_request(ee_message, ee_details)
        set ee_error to http_error(400, ee_message, "bad_request", ee_details)
        give back error_response(ee_error, nothing)
    end

    to payload_too_large(ee_limit)
        set ee_error to http_error(413, "Payload Too Large", "payload_too_large", {limit: ee_limit})
        give back ee_error
    end

    to unsupported_media_type(ee_type)
        set ee_error to http_error(415, "Unsupported Media Type", "unsupported_media_type", {type: ee_type})
        give back ee_error
    end

    to internal_error(ee_message)
        give back http_error(500, ee_message, "internal_error", nothing)
    end

    to final_handler(ee_error, ee_request, ee_response)
        give back error_response(ee_error, ee_request)
    end

    export all
end
