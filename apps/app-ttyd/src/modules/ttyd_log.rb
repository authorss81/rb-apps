// TtydLog builds structured, JSON-serializable log records.  Callers pass only
// metadata; terminal input and output are never placed in a log field.
module TtydLog
    constant TL_DEFAULT_MAX_LOGS to 1000

    to entry(lse_level, lse_event, lse_time, lse_fields)
        import TtydText
        set lse_out to {time: lse_time, level: lowercase(to_text(lse_level)), event: to_text(lse_event)}
        if is_record(lse_fields) then
            for each lse_key in keys(lse_fields)
                set lse_value to collections.field(lse_fields, lse_key)
                if is_text(lse_value) then
                    set lse_value to TtydText.one_line(lse_value, 240)
                end
                if lse_key is "status" then
                    set lse_out.status to lse_value
                else if lse_key is "reason" then
                    set lse_out.reason to lse_value
                else if lse_key is "client" then
                    set lse_out.client to lse_value
                else if lse_key is "ws" then
                    set lse_out.ws to lse_value
                else if lse_key is "session" then
                    set lse_out.session to lse_value
                else if lse_key is "pid" then
                    set lse_out.pid to lse_value
                else if lse_key is "origin" then
                    set lse_out.origin to lse_value
                else if lse_key is "auth" then
                    set lse_out.auth to lse_value
                else if lse_key is "source" then
                    set lse_out.source to lse_value
                else if lse_key is "code" then
                    set lse_out.code to lse_value
                end
            end
        end
        give back lse_out
    end

    to append(lap_server, lap_level, lap_event, lap_fields)
        set lap_logs to []
        if is_record(lap_server) and is_list(lap_server.logs) then
            set lap_logs to lap_server.logs
        end
        set lap_entry to entry(lap_level, lap_event, lap_server.clock, lap_fields)
        set lap_logs to push(lap_logs, lap_entry)
        set lap_limit to TL_DEFAULT_MAX_LOGS
        if is_record(lap_server) and is_number(lap_server.max_logs) then
            set lap_limit to floor(lap_server.max_logs)
        end
        if lap_limit < 1 then
            set lap_limit to TL_DEFAULT_MAX_LOGS
        end
        if length(lap_logs) > lap_limit then
            set lap_logs to take(skip(lap_logs, length(lap_logs) - lap_limit), lap_limit)
        end
        set lap_server.logs to lap_logs
        give back lap_server
    end

    to format(lfe_entry)
        give back json.stringify(lfe_entry)
    end

    to format_lines(lfl_logs)
        set lfl_out to ""
        if not is_list(lfl_logs) then
            give back lfl_out
        end
        for each lfl_entry in lfl_logs
            if lfl_out is not "" then
                set lfl_out to lfl_out + "\n"
            end
            set lfl_out to lfl_out + json.stringify(lfl_entry)
        end
        give back lfl_out
    end
end
