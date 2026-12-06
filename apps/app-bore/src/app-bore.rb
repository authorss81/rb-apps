// app-bore is a pure-Redblue TCP tunnel relay in the style of ekzhang/bore
// (MIT): a public relay accepts tunnel registrations, notifies clients of new
// public connections, and forwards raw bytes between the two sides.
//
// Redblue v0.12 exposes no TCP listener, bind, accept, or socket API, so this
// application implements the complete protocol, authentication, relay state
// machines, and an in-memory integration harness.  The same values can be
// driven by a future socket adapter without changing the protocol logic.  See
// docs/ledger/app-bore.md for the core limitation.
import BoreText
import BoreProtocol
import BoreAuth
import BoreServer
import BoreClient
import BoreSim
module Bore
    constant BORE_NAME to "app-bore"
    constant BORE_VERSION to "0.2.0"
    constant BORE_CONTROL_PORT to 7835
    to new_server(options)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
        give back BoreServer.new_server(options)
    end
    to new_client(options)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
        give back BoreClient.new_client(options)
    end
    to new_sim(options)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
        give back BoreSim.new_sim(options)
    end
    to run_scenario(options)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
        give back BoreSim.run_scenario(options)
    end
    to server_status(hsv_server)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
        give back BoreServer.server_status(hsv_server)
    end
    to client_status(hcl_client)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
        give back BoreClient.client_status(hcl_client)
    end
    to shutdown(hsd_server, hsd_reason)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
        give back BoreServer.shutdown(hsd_server, hsd_reason)
    end
    to authenticate(secret)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
        give back BoreAuth.new_authenticator(secret)
    end
    to answer_challenge(secret, challenge)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
        set ba_auth to BoreAuth.new_authenticator(secret)
        if ba_auth.ok is no then
            give back {ok: no, answer: "", message: ba_auth.message}
        end
        set ba_answer to BoreAuth.answer(ba_auth.authenticator, challenge)
        if ba_answer is "" then
            give back {ok: no, answer: "", message: "cannot answer challenge"}
        end
        give back {ok: yes, answer: ba_answer, message: ""}
    end
    to encode_message(message)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
        give back BoreProtocol.encode_frame(message)
    end
    to decode_frame(text)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
        give back BoreProtocol.decode_frame(text)
    end
    to usage(us_marker)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
        set us_lines to [BORE_NAME + " - TCP tunnel server/client exposing local ports via a public relay", "", "Usage:", "  rb run src/app-bore.rb --scenario FILE", "  rb run src/app-bore.rb --protocol FILE", "  rb run src/app-bore.rb --auth SECRET --challenge UUID", "  rb run src/app-bore.rb --version", "  rb run src/app-bore.rb --help", "", "Options:", "  --scenario FILE   run a deterministic public -> relay -> local tunnel scenario", "  --events FILE     alias for --scenario", "  --protocol FILE   decode NUL-delimited protocol frames from a capture", "  --auth SECRET     hash a secret for the authentication challenge protocol", "  --challenge UUID  challenge UUID used with --auth", "  --version        print the application version", "  control port:    " + to_text(BORE_CONTROL_PORT), "  --help           show this help", "", "Scenario JSON:", "  {", "    \"server\": {\"min_port\": 20000, \"max_port\": 20010},", "    \"client\": {\"local_port\": 8080, \"remote_port\": 20000},", "    \"local\":  {\"kind\": \"echo\", \"prefix\": \"echo:\"},", "    \"messages\": [\"hello\", \"world\"]", "  }", "", "Redblue has no TCP listener or socket API, so this binary ships the full", "protocol and relay state machine plus deterministic integration events.", "A socket adapter only has to feed received bytes and write returned bytes."]
        give back join(us_lines, "\n")
    end
    to read_file_text(rf_path)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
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
    to scenario_summary(ss_result)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
        if not is_record(ss_result) or not is_record(ss_result.sim) then
            give back {ok: no, error: ss_result.message}
        end
        set ss_sim to ss_result.sim
        set ss_remote to nothing
        if ss_sim.client.remote_port is not nothing then
            set ss_remote to ss_sim.client.remote_port
        end
        give back {ok: ss_result.ok, public_port: ss_remote, responses: ss_result.responses, transcript: ss_sim.transcript, errors: ss_sim.errors, server: {tunnels: length(ss_sim.server.tunnels), connections: length(ss_sim.server.connections), stats: ss_sim.server.stats}, client: {state: ss_sim.client.state, pending: length(ss_sim.client.pending), stats: ss_sim.client.stats}}
    end
    to run_scenario_file(sf_path)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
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
        set sf_summary to scenario_summary(sf_run)
        give back {ok: sf_run.ok, output: json.stringify(sf_summary), message: sf_run.message}
    end
    to run_protocol_file(pf_path)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
        set pf_read to read_file_text(pf_path)
        if pf_read.ok is no then
            give back {ok: no, output: "", message: pf_read.message}
        end
        set pf_feed to BoreProtocol.feed_frames(BoreProtocol.new_frame_buffer(0), pf_read.text, 256, 1048576)
        set pf_frames to []
        for each pf_frame in pf_feed.frames
            set pf_frames to push(pf_frames, {kind: pf_frame.kind, description: BoreProtocol.describe_message(pf_frame)})
        end
        set pf_summary to {frames: pf_frames, errors: pf_feed.errors, buffered: BoreText.byte_length(pf_feed.buffer)}
        give back {ok: length(pf_feed.errors) is 0, output: json.stringify(pf_summary), message: join(pf_feed.errors, "; ")}
    end
    to is_option_like(iol_value)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
        if not is_text(iol_value) then
            give back no
        end
        if length(iol_value) is 0 then
            give back no
        end
        give back text.starts_with(iol_value, "-")
    end
    to run_command(rc_arguments)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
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
            give back {ok: yes, output: BORE_NAME + " " + BORE_VERSION, message: ""}
        end
        if rc_first is "--scenario" or rc_first is "--events" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: rc_first + " requires a file path"}
            end
            give back run_scenario_file(rc_arguments[1])
        end
        if rc_first is "--protocol" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--protocol requires a file path"}
            end
            give back run_protocol_file(rc_arguments[1])
        end
        if rc_first is "--auth" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--auth requires a secret"}
            end
            set rc_secret to rc_arguments[1]
            if is_option_like(rc_secret) then
                give back {ok: no, output: "", message: "--auth requires a secret"}
            end
            set rc_challenge to nothing
            set rc_i to 2
            while rc_i < length(rc_arguments)
                if rc_arguments[rc_i] is "--auth" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--auth requires a secret"}
                    end
                    if is_option_like(rc_arguments[rc_i + 1]) then
                        give back {ok: no, output: "", message: "--auth requires a secret"}
                    end
                    set rc_secret to rc_arguments[rc_i + 1]
                    set rc_i to rc_i + 2
                else if rc_arguments[rc_i] is "--challenge" then
                    if rc_i + 1 >= length(rc_arguments) then
                        give back {ok: no, output: "", message: "--challenge requires a UUID"}
                    end
                    if is_option_like(rc_arguments[rc_i + 1]) then
                        give back {ok: no, output: "", message: "--challenge requires a UUID"}
                    end
                    set rc_challenge to rc_arguments[rc_i + 1]
                    set rc_i to rc_i + 2
                else
                    set rc_i to rc_i + 1
                end
            end
            if rc_secret is nothing then
                give back {ok: no, output: "", message: "--auth requires a secret"}
            end
            if rc_challenge is nothing then
                give back {ok: no, output: "", message: "--challenge requires a UUID"}
            end
            set rc_answer to answer_challenge(rc_secret, rc_challenge)
            if rc_answer.ok is no then
                give back {ok: no, output: "", message: rc_answer.message}
            end
            give back {ok: yes, output: rc_answer.answer, message: ""}
        end
        give back {ok: no, output: "", message: "unknown option: " + to_text(rc_first)}
    end
    to main(mn_arguments)
        import BoreText
        import BoreProtocol
        import BoreAuth
        import BoreServer
        import BoreClient
        import BoreSim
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
Bore.main(sys.argv())
