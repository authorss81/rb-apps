// TtydPty models a PTY-backed terminal session and its lifecycle.  Redblue has
// no process-spawn, fork, exec, wait, ioctl or PTY API, so the module provides
// a deterministic in-memory terminal that echoes input and understands the
// built-in exit command.  A real socket/process adapter can drive the same
// session records through write_input, resize, kill and reap.
import TtydText
module TtydPty
    constant PT_DEFAULT_COMMAND to "/bin/sh"
    constant PT_DEFAULT_COLS to 80
    constant PT_DEFAULT_ROWS to 24
    constant PT_MAX_COLS to 1000
    constant PT_MAX_ROWS to 1000
    constant PT_DEFAULT_MAX_OUTPUT to 1048576
    constant PT_DEFAULT_MAX_INPUT_TOTAL to 0

    to new_session(psn_id, psn_pid, psn_ws, psn_client, psn_options)
        set psn_command to PT_DEFAULT_COMMAND
        set psn_args to []
        set psn_cols to PT_DEFAULT_COLS
        set psn_rows to PT_DEFAULT_ROWS
        set psn_max_output to PT_DEFAULT_MAX_OUTPUT
        set psn_max_input to PT_DEFAULT_MAX_INPUT_TOTAL
        if is_record(psn_options) then
            if is_text(psn_options.command) then
                if trim(psn_options.command) is not "" then
                    set psn_command to trim(psn_options.command)
                end
            end
            if is_list(psn_options.args) then
                set psn_args to psn_options.args
            end
            if is_number(psn_options.cols) then
                set psn_cols to psn_options.cols
            end
            if is_number(psn_options.rows) then
                set psn_rows to psn_options.rows
            end
            if is_number(psn_options.max_output) then
                set psn_max_output to psn_options.max_output
            end
            if is_number(psn_options.max_input_total) then
                set psn_max_input to psn_options.max_input_total
            end
        end
        if psn_cols < 1 then
            set psn_cols to PT_DEFAULT_COLS
        end
        if psn_cols > PT_MAX_COLS then
            set psn_cols to PT_MAX_COLS
        end
        if psn_rows < 1 then
            set psn_rows to PT_DEFAULT_ROWS
        end
        if psn_rows > PT_MAX_ROWS then
            set psn_rows to PT_MAX_ROWS
        end
        if psn_max_output < 1 then
            set psn_max_output to PT_DEFAULT_MAX_OUTPUT
        end
        give back {
            id: psn_id,
            pid: psn_pid,
            ws_id: psn_ws,
            client_key: psn_client,
            command: psn_command,
            args: psn_args,
            state: "running",
            process_state: "running",
            cols: psn_cols,
            rows: psn_rows,
            created_at: 0,
            last_activity: 0,
            exited_at: nothing,
            exit_code: nothing,
            exit_reason: "",
            input_bytes: 0,
            output_bytes: 0,
            pending_output: [],
            pending_bytes: 0,
            paused: no,
            max_output: psn_max_output,
            max_input_total: psn_max_input
        }
    end

    to is_open(pso_session)
        if not is_record(pso_session) then
            give back no
        end
        if pso_session.state is "running" and pso_session.process_state is "running" then
            give back yes
        end
        give back no
    end

    to append_output(pao_session, pao_text, pao_now)
        import TtydText
        if not is_record(pao_session) then
            give back {ok: no, blocked: no, session: pao_session, message: "session is not an object"}
        end
        set pao_value to pao_text
        if not is_text(pao_value) then
            give back {ok: no, blocked: no, session: pao_session, message: "output must be text"}
        end
        set pao_size to TtydText.byte_length(pao_value)
        if pao_session.pending_bytes + pao_size > pao_session.max_output then
            set pao_session.paused to yes
            give back {ok: no, blocked: yes, session: pao_session, message: "output backpressure"}
        end
        if pao_size > 0 then
            set pao_session.pending_output to push(pao_session.pending_output, pao_value)
            set pao_session.pending_bytes to pao_session.pending_bytes + pao_size
            set pao_session.last_activity to pao_now
        end
        give back {ok: yes, blocked: no, session: pao_session, message: ""}
    end

    to write_input(psi_session, psi_data, psi_now)
        import TtydText
        if not is_record(psi_session) then
            give back {ok: no, blocked: no, session: psi_session, output: "", exited: no, message: "session is not an object"}
        end
        if is_open(psi_session) is no then
            give back {ok: no, blocked: no, session: psi_session, output: "", exited: no, message: "session is not running"}
        end
        set psi_text to psi_data
        if is_list(psi_data) then
            try
                set psi_text to bytes_text(psi_data)
            catch error
                give back {ok: no, blocked: no, session: psi_session, output: "", exited: no, message: "input is not valid UTF-8"}
            end
        end
        if not is_text(psi_text) then
            give back {ok: no, blocked: no, session: psi_session, output: "", exited: no, message: "input must be text or bytes"}
        end
        set psi_size to TtydText.byte_length(psi_text)
        if psi_session.max_input_total > 0 and psi_session.input_bytes + psi_size > psi_session.max_input_total then
            give back {ok: no, blocked: no, session: psi_session, output: "", exited: no, message: "session input limit exceeded"}
        end
        set psi_exit to no
        set psi_code to 0
        set psi_reason to ""
        for each psi_line in text.split(psi_text, "\n")
            set psi_clean to trim(psi_line)
            set psi_lower to lowercase(psi_clean)
            if psi_lower is "exit" or psi_lower is "quit" then
                set psi_exit to yes
                set psi_code to 0
                set psi_reason to "command exited"
            else if starts_with(psi_lower, "exit ") then
                set psi_exit to yes
                set psi_reason to "command exited"
                set psi_arg to trim(TtydText.slice_safe(psi_clean, 5, length(psi_clean) - 5))
                set psi_parsed to TtydText.parse_uint(psi_arg)
                if psi_parsed is not nothing then
                    set psi_code to psi_parsed
                end
            end
        end
        set psi_appended to append_output(psi_session, psi_text, psi_now)
        if psi_appended.ok is no then
            give back {ok: no, blocked: psi_appended.blocked, session: psi_appended.session, output: "", exited: no, message: psi_appended.message}
        end
        set psi_session to psi_appended.session
        set psi_session.input_bytes to psi_session.input_bytes + psi_size
        if psi_exit is yes then
            set psi_session.state to "exited"
            set psi_session.process_state to "exited"
            set psi_session.exited_at to psi_now
            set psi_session.exit_code to psi_code
            set psi_session.exit_reason to psi_reason
        end
        give back {ok: yes, blocked: no, session: psi_session, output: psi_text, exited: psi_exit, message: ""}
    end

    to resize(prs_session, prs_cols, prs_rows, prs_now)
        if not is_record(prs_session) then
            give back {ok: no, session: prs_session, message: "session is not an object"}
        end
        if is_open(prs_session) is no then
            give back {ok: no, session: prs_session, message: "session is not running"}
        end
        if not is_number(prs_cols) or not is_number(prs_rows) then
            give back {ok: no, session: prs_session, message: "resize requires numeric columns and rows"}
        end
        set prs_cols_ok to floor(prs_cols)
        set prs_rows_ok to floor(prs_rows)
        if prs_cols_ok < 1 or prs_rows_ok < 1 then
            give back {ok: no, session: prs_session, message: "resize dimensions must be positive"}
        end
        if prs_cols_ok > PT_MAX_COLS then
            set prs_cols_ok to PT_MAX_COLS
        end
        if prs_rows_ok > PT_MAX_ROWS then
            set prs_rows_ok to PT_MAX_ROWS
        end
        set prs_session.cols to prs_cols_ok
        set prs_session.rows to prs_rows_ok
        set prs_session.last_activity to prs_now
        give back {ok: yes, session: prs_session, message: ""}
    end

    to take_output(pto_session)
        import TtydText
        if not is_record(pto_session) then
            give back {session: pto_session, output: ""}
        end
        set pto_text to ""
        for each pto_chunk in pto_session.pending_output
            if is_text(pto_chunk) then
                set pto_text to pto_text + pto_chunk
            end
        end
        set pto_size to TtydText.byte_length(pto_text)
        set pto_session.pending_output to []
        set pto_session.pending_bytes to 0
        set pto_session.paused to no
        set pto_session.output_bytes to pto_session.output_bytes + pto_size
        give back {session: pto_session, output: pto_text}
    end

    to mark_exited(pme_session, pme_code, pme_reason, pme_now)
        if not is_record(pme_session) then
            give back pme_session
        end
        set pme_session.state to "exited"
        set pme_session.process_state to "exited"
        set pme_session.exited_at to pme_now
        set pme_session.exit_code to pme_code
        set pme_session.exit_reason to pme_reason
        give back pme_session
    end

    to kill(pkl_session, pkl_reason, pkl_now)
        if not is_record(pkl_session) then
            give back {ok: no, session: pkl_session, message: "session is not an object"}
        end
        if is_open(pkl_session) is no then
            give back {ok: yes, session: pkl_session, message: ""}
        end
        set pkl_session.state to "exited"
        set pkl_session.process_state to "exited"
        set pkl_session.exited_at to pkl_now
        set pkl_session.exit_code to 143
        set pkl_session.exit_reason to pkl_reason
        give back {ok: yes, session: pkl_session, message: ""}
    end

    to is_idle(pii_session, pii_now, pii_timeout)
        if not is_record(pii_session) then
            give back no
        end
        if is_open(pii_session) is no then
            give back no
        end
        if not is_number(pii_timeout) or pii_timeout <= 0 then
            give back no
        end
        if pii_now - pii_session.last_activity >= pii_timeout then
            give back yes
        end
        give back no
    end

    to is_expired(ple_session, ple_now, ple_lifetime)
        if not is_record(ple_session) then
            give back no
        end
        if is_open(ple_session) is no then
            give back no
        end
        if not is_number(ple_lifetime) or ple_lifetime <= 0 then
            give back no
        end
        if ple_now - ple_session.created_at >= ple_lifetime then
            give back yes
        end
        give back no
    end

    to reap(prp_sessions, prp_now)
        set prp_kept to []
        set prp_reaped to []
        if is_list(prp_sessions) then
            for each prp_session in prp_sessions
                set prp_done to no
                if is_record(prp_session) then
                    if prp_session.process_state is "exited" then
                        set prp_done to yes
                    end
                    if prp_session.state is "closed" then
                        set prp_done to yes
                    end
                end
                if prp_done is yes then
                    set prp_reaped to push(prp_reaped, prp_session)
                else
                    set prp_kept to push(prp_kept, prp_session)
                end
            end
        end
        give back {sessions: prp_kept, reaped: prp_reaped, count: length(prp_reaped)}
    end

    to session_status(pss_session)
        if not is_record(pss_session) then
            give back nothing
        end
        give back {
            id: pss_session.id,
            pid: pss_session.pid,
            ws_id: pss_session.ws_id,
            state: pss_session.state,
            process_state: pss_session.process_state,
            cols: pss_session.cols,
            rows: pss_session.rows,
            created_at: pss_session.created_at,
            last_activity: pss_session.last_activity,
            input_bytes: pss_session.input_bytes,
            output_bytes: pss_session.output_bytes,
            pending_bytes: pss_session.pending_bytes,
            paused: pss_session.paused,
            exit_code: pss_session.exit_code,
            exit_reason: pss_session.exit_reason
        }
    end
end
