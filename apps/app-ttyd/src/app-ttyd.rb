// app-ttyd is a pure-Redblue HTTP/WebSocket terminal server in the style of
// tsl0922/ttyd (MIT).  Redblue v0.15 has no socket listener and no process or
// PTY API, so the application ships the complete HTTP upgrade, token/origin
// policy, rate limiting, WebSocket framing, session lifecycle, and a
// deterministic in-memory PTY bridge.  A transport adapter only needs to feed
// received bytes into TtydServer and write the returned bytes back.
// See docs/ledger/app-ttyd.md for the core limitations.
import TtydText
import TtydHttp
import TtydWs
import TtydAuth
import TtydPty
import TtydLog
import TtydServer
import TtydSim
module Ttyd
    constant TTYD_NAME to "app-ttyd"
    constant TTYD_VERSION to "0.2.0"

    to new_server(ns_options)
        import TtydServer
        give back TtydServer.new_server(ns_options)
    end

    to new_sim(ns_options)
        import TtydSim
        give back TtydSim.new_sim(ns_options)
    end

    to run_scenario(rs_options)
        import TtydSim
        give back TtydSim.run_scenario(rs_options)
    end

    to health(hl_server)
        import TtydServer
        give back TtydServer.health(hl_server)
    end

    to server_status(ss_server)
        import TtydServer
        give back TtydServer.server_status(ss_server)
    end

    to usage(us_marker)
        set us_lines to [
            TTYD_NAME + " - HTTP/WebSocket terminal server with a deterministic PTY bridge",
            "",
            "Usage:",
            "  rb run src/app-ttyd.rb --scenario FILE",
            "  rb run src/app-ttyd.rb --health",
            "  rb run src/app-ttyd.rb --version",
            "  rb run src/app-ttyd.rb --help",
            "",
            "Options:",
            "  --scenario FILE   run HTTP upgrade, auth, resize and terminal messages",
            "  --health          print a health record for an empty server",
            "  --version         print the application version",
            "  --help            show this help",
            "",
            "Scenario JSON:",
            "  {",
            "    \"server\": {\"tokens\": [\"secret\"], \"allowed_origins\": [\"http://localhost:7681\"]},",
            "    \"token\": \"secret\",",
            "    \"resize\": {\"columns\": 100, \"rows\": 30},",
            "    \"messages\": [\"hello\", \"exit\"]",
            "  }",
            "",
            "Redblue has no socket listener, process spawn, or PTY API.  The server",
            "parses real HTTP/WebSocket bytes and returns the exact bytes a socket",
            "adapter would write; TtydSim is the deterministic integration harness."
        ]
        give back join(us_lines, "\n")
    end

    to read_file_text(rf_path)
        if not is_text(rf_path) then
            give back {ok: no, text: "", message: "path must be text"}
        end
        if files.exists(rf_path) is no then
            give back {ok: no, text: "", message: "file not found: " + rf_path}
        end
        set rf_text to ""
        try
            set rf_text to files.read(rf_path)
        catch error of Error rf_problem
            give back {ok: no, text: "", message: rf_problem.message}
        end
        give back {ok: yes, text: rf_text, message: ""}
    end

    to run_scenario_file(sf_path)
        set sf_read to read_file_text(sf_path)
        if sf_read.ok is no then
            give back {ok: no, output: "", message: sf_read.message}
        end
        set sf_config to nothing
        try
            set sf_config to json.parse(sf_read.text)
        catch error of Error sf_problem
            give back {ok: no, output: "", message: "cannot parse scenario: " + sf_problem.message}
        end
        if not is_record(sf_config) then
            give back {ok: no, output: "", message: "scenario must be a JSON object"}
        end
        set sf_run to run_scenario(sf_config)
        set sf_output to {
            ok: sf_run.ok,
            responses: sf_run.responses,
            summary: sf_run.summary,
            message: sf_run.message
        }
        give back {ok: sf_run.ok, output: json.stringify(sf_output), message: sf_run.message}
    end

    to is_option_like(iol_value)
        if not is_text(iol_value) then
            give back no
        end
        if length(iol_value) is 0 then
            give back no
        end
        give back text.starts_with(iol_value, "-")
    end

    to run_command(rc_arguments)
        if not is_list(rc_arguments) then
            give back {ok: no, output: "", message: "arguments must be a list"}
        end
        if length(rc_arguments) is 0 then
            give back {ok: yes, output: usage(0), message: ""}
        end
        set rc_first to rc_arguments[0]
        if rc_first is "help" or rc_first is "--help" or rc_first is "-h" then
            give back {ok: yes, output: usage(0), message: ""}
        end
        if rc_first is "version" or rc_first is "--version" or rc_first is "-v" then
            give back {ok: yes, output: TTYD_NAME + " " + TTYD_VERSION, message: ""}
        end
        if rc_first is "--health" then
            set rc_server to new_server({})
            give back {ok: yes, output: json.stringify(health(rc_server)), message: ""}
        end
        if rc_first is "--scenario" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--scenario requires a file path"}
            end
            give back run_scenario_file(rc_arguments[1])
        end
        give back {ok: no, output: "", message: "unknown option: " + to_text(rc_first)}
    end

    to main(mn_arguments)
        set mn_result to run_command(mn_arguments)
        if mn_result.ok is yes then
            if mn_result.output is not "" then
                say mn_result.output
            end
        else
            console.error("Error: " + mn_result.message)
        end
    end

    export all
end

Ttyd.main(sys.argv())
