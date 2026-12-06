// BoreProtocol implements the wire format used by bore (MIT, ekzhang/bore).
//
// Control messages are externally tagged JSON values written on a TCP stream
// with a NUL byte after every frame.  A frame is limited to 256 bytes.  The
// same seven messages are used by both sides, so this module purposefully keeps
// the decoded representation direction-neutral:
//
//   {"Authenticate":"<hex>"}   {"Hello":8000}     {"Accept":"<uuid>"}
//   {"Challenge":"<uuid>"}     {"Connection":"<uuid>"}
//   {"Error":"message"}        "Heartbeat"
import BoreText
module BoreProtocol
    constant BP_MAX_FRAME to 256
    constant BP_DEFAULT_MAX_INPUT to 16384
    constant BP_AUTH_HEX_CHARS to 64
    constant BP_NUL to bytes_text([0])
    to authenticate_message(bam_tag)
        import BoreText
        give back {kind: "authenticate", tag: bam_tag}
    end
    to hello_message(bhm_port)
        import BoreText
        give back {kind: "hello", port: bhm_port}
    end
    to accept_message(bac_id)
        import BoreText
        give back {kind: "accept", id: bac_id}
    end
    to challenge_message(bcm_id)
        import BoreText
        give back {kind: "challenge", id: bcm_id}
    end
    to heartbeat_message(bhm_marker)
        import BoreText
        give back {kind: "heartbeat"}
    end
    to connection_message(bcm_id)
        import BoreText
        give back {kind: "connection", id: bcm_id}
    end
    to error_message(bem_text)
        import BoreText
        give back {kind: "error", message: bem_text}
    end
    to is_port(bip_value)
        import BoreText
        if not is_number(bip_value) then
            give back no
        end
        if floor(bip_value) is not bip_value then
            give back no
        end
        if bip_value < 0 or bip_value > 65535 then
            give back no
        end
        give back yes
    end
    to validate_message(bvm_message)
        import BoreText
        if not is_record(bvm_message) then
            give back {ok: no, message: "message must be an object"}
        end
        if not is_text(bvm_message.kind) then
            give back {ok: no, message: "message has no kind"}
        end
        set bvm_kind to lowercase(bvm_message.kind)
        if bvm_kind is "heartbeat" then
            give back {ok: yes, message: ""}
        end
        if bvm_kind is "hello" then
            if not is_port(bvm_message.port) then
                give back {ok: no, message: "hello port must be an integer between 0 and 65535"}
            end
            give back {ok: yes, message: ""}
        end
        if bvm_kind is "authenticate" then
            if not is_text(bvm_message.tag) then
                give back {ok: no, message: "authenticate tag must be text"}
            end
            if length(bvm_message.tag) is not BP_AUTH_HEX_CHARS then
                give back {ok: no, message: "authenticate tag must be 64 hexadecimal characters"}
            end
            if BoreText.is_hex_text(bvm_message.tag) is no then
                give back {ok: no, message: "authenticate tag must be hexadecimal"}
            end
            give back {ok: yes, message: ""}
        end
        if bvm_kind is "challenge" or bvm_kind is "connection" or bvm_kind is "accept" then
            if not is_text(bvm_message.id) then
                give back {ok: no, message: bvm_kind + " id must be text"}
            end
            if BoreText.is_uuid_text(bvm_message.id) is no then
                give back {ok: no, message: bvm_kind + " id must be a UUID"}
            end
            give back {ok: yes, message: ""}
        end
        if bvm_kind is "error" then
            if not is_text(bvm_message.message) then
                give back {ok: no, message: "error message must be text"}
            end
            if bvm_message.message is "" then
                give back {ok: no, message: "error message must not be empty"}
            end
            give back {ok: yes, message: ""}
        end
        give back {ok: no, message: "unknown message kind: " + bvm_kind}
    end
    to wire_value(bwv_message)
        import BoreText
        set bwv_kind to lowercase(bwv_message.kind)
        if bwv_kind is "heartbeat" then
            give back "Heartbeat"
        end
        set bwv_record to {}
        if bwv_kind is "authenticate" then
            set bwv_record.Authenticate to bwv_message.tag
        else if bwv_kind is "hello" then
            set bwv_record.Hello to bwv_message.port
        else if bwv_kind is "accept" then
            set bwv_record.Accept to bwv_message.id
        else if bwv_kind is "challenge" then
            set bwv_record.Challenge to bwv_message.id
        else if bwv_kind is "connection" then
            set bwv_record.Connection to bwv_message.id
        else if bwv_kind is "error" then
            set bwv_record.Error to bwv_message.message
        else
            give back nothing
        end
        give back bwv_record
    end
    to encode_frame(bef_message)
        import BoreText
        set bef_valid to validate_message(bef_message)
        if bef_valid.ok is no then
            give back {ok: no, wire: "", message: bef_valid.message}
        end
        set bef_wire_value to wire_value(bef_message)
        if bef_wire_value is nothing then
            give back {ok: no, wire: "", message: "cannot encode unknown message kind"}
        end
        set bef_json to ""
        try
            set bef_json to json.stringify(bef_wire_value)
        catch error
            give back {ok: no, wire: "", message: "cannot serialize message"}
        end
        if BoreText.byte_length(bef_json) > BP_MAX_FRAME then
            give back {ok: no, wire: "", message: "message exceeds 256-byte frame limit"}
        end
        give back {ok: yes, wire: bef_json + BP_NUL, message: ""}
    end
    to decode_tag_count(bdt_value)
        import BoreText
        set bdt_count to 0
        if bdt_value.Authenticate is not nothing then
            set bdt_count to bdt_count + 1
        end
        if bdt_value.Challenge is not nothing then
            set bdt_count to bdt_count + 1
        end
        if bdt_value.Hello is not nothing then
            set bdt_count to bdt_count + 1
        end
        if bdt_value.Accept is not nothing then
            set bdt_count to bdt_count + 1
        end
        if bdt_value.Connection is not nothing then
            set bdt_count to bdt_count + 1
        end
        if bdt_value.Error is not nothing then
            set bdt_count to bdt_count + 1
        end
        give back bdt_count
    end
    to decode_frame(bdf_text)
        import BoreText
        if not is_text(bdf_text) then
            give back {ok: no, message: nothing, message_text: "frame must be text"}
        end
        if bdf_text is "" then
            give back {ok: no, message: nothing, message_text: "empty frame"}
        end
        set bdf_value to nothing
        try
            set bdf_value to json.parse(bdf_text)
        catch error
            give back {ok: no, message: nothing, message_text: "invalid JSON message"}
        end
        if is_text(bdf_value) then
            if bdf_value is "Heartbeat" then
                give back {ok: yes, message: heartbeat_message(0), message_text: ""}
            end
            give back {ok: no, message: nothing, message_text: "unknown JSON string message"}
        end
        if not is_record(bdf_value) then
            give back {ok: no, message: nothing, message_text: "message must be a JSON object"}
        end
        if length(keys(bdf_value)) is not 1 then
            give back {ok: no, message: nothing, message_text: "message must contain exactly one tag"}
        end
        set bdf_count to decode_tag_count(bdf_value)
        if bdf_count is not 1 then
            give back {ok: no, message: nothing, message_text: "message must contain exactly one known tag"}
        end
        if bdf_value.Authenticate is not nothing then
            set bdf_message to authenticate_message(bdf_value.Authenticate)
        else if bdf_value.Challenge is not nothing then
            set bdf_message to challenge_message(bdf_value.Challenge)
        else if bdf_value.Hello is not nothing then
            set bdf_message to hello_message(bdf_value.Hello)
        else if bdf_value.Accept is not nothing then
            set bdf_message to accept_message(bdf_value.Accept)
        else if bdf_value.Connection is not nothing then
            set bdf_message to connection_message(bdf_value.Connection)
        else
            set bdf_message to error_message(bdf_value.Error)
        end
        set bdf_valid to validate_message(bdf_message)
        if bdf_valid.ok is no then
            give back {ok: no, message: nothing, message_text: bdf_valid.message}
        end
        give back {ok: yes, message: bdf_message, message_text: ""}
    end
    to parse_frame(bpf_raw, bpf_max)
        import BoreText
        set bpf_limit to bpf_max
        if not is_number(bpf_limit) or bpf_limit < 1 then
            set bpf_limit to BP_MAX_FRAME
        end
        if not is_text(bpf_raw) then
            give back {ok: no, need_more: no, oversized: no, consumed: 0, frame: nothing, message: "frame input must be text"}
        end
        set bpf_nul to text.index_of(bpf_raw, BP_NUL)
        if bpf_nul is nothing then
            if BoreText.byte_length(bpf_raw) > bpf_limit then
                give back {ok: no, need_more: no, oversized: yes, consumed: 0, frame: nothing, message: "frame exceeds size limit"}
            end
            give back {ok: no, need_more: yes, oversized: no, consumed: 0, frame: nothing, message: "incomplete frame"}
        end
        set bpf_text to BoreText.slice_safe(bpf_raw, 0, bpf_nul)
        set bpf_consumed to bpf_nul + 1
        if BoreText.byte_length(bpf_text) > bpf_limit then
            give back {ok: no, need_more: no, oversized: yes, consumed: bpf_consumed, frame: nothing, message: "frame exceeds size limit"}
        end
        if bpf_text is "" then
            give back {ok: no, need_more: no, oversized: no, consumed: bpf_consumed, frame: nothing, message: "empty frame"}
        end
        set bpf_decoded to decode_frame(bpf_text)
        if bpf_decoded.ok is no then
            give back {ok: no, need_more: no, oversized: no, consumed: bpf_consumed, frame: nothing, message: bpf_decoded.message_text}
        end
        give back {ok: yes, need_more: no, oversized: no, consumed: bpf_consumed, frame: bpf_decoded.message, message: ""}
    end
    to new_frame_buffer(nfb_marker)
        import BoreText
        give back {buffer: "", frames: [], errors: [], closed: no, oversized: no}
    end
    to feed_frames(bff_state, bff_chunk, bff_max_frame, bff_max_input)
        import BoreText
        set bff_limit to bff_max_frame
        if not is_number(bff_limit) or bff_limit < 1 then
            set bff_limit to BP_MAX_FRAME
        end
        set bff_input_limit to bff_max_input
        if not is_number(bff_input_limit) or bff_input_limit < bff_limit then
            set bff_input_limit to BP_DEFAULT_MAX_INPUT
        end
        set bff_result to {buffer: "", frames: [], errors: [], closed: no, oversized: no}
        if not is_record(bff_state) then
            set bff_result.errors to ["frame state is not an object"]
            set bff_result.closed to yes
            give back bff_result
        end
        set bff_buffer to bff_state.buffer
        if not is_text(bff_buffer) then
            set bff_buffer to ""
        end
        if is_text(bff_chunk) then
            set bff_buffer to bff_buffer + bff_chunk
        end
        if bff_state.closed is yes then
            set bff_result.buffer to bff_buffer
            set bff_result.closed to yes
            give back bff_result
        end
        if BoreText.byte_length(bff_buffer) > bff_input_limit and text.index_of(bff_buffer, BP_NUL) is nothing then
            set bff_result.errors to ["input buffer exceeds size limit"]
            set bff_result.closed to yes
            set bff_result.oversized to yes
            give back bff_result
        end
        set bff_running to yes
        while bff_running is yes
            if bff_buffer is "" then
                set bff_running to no
            else
                set bff_parsed to parse_frame(bff_buffer, bff_limit)
                if bff_parsed.need_more is yes then
                    set bff_running to no
                else
                    if bff_parsed.ok is yes then
                        set bff_result.frames to push(bff_result.frames, bff_parsed.frame)
                    else
                        set bff_result.errors to push(bff_result.errors, bff_parsed.message)
                        set bff_result.closed to yes
                        if bff_parsed.oversized is yes then
                            set bff_result.oversized to yes
                        end
                    end
                    if bff_parsed.consumed <= 0 then
                        set bff_buffer to ""
                        set bff_running to no
                    else
                        set bff_buffer to BoreText.slice_safe(bff_buffer, bff_parsed.consumed, length(bff_buffer) - bff_parsed.consumed)
                    end
                    if bff_result.closed is yes then
                        set bff_buffer to ""
                        set bff_running to no
                    end
                end
            end
        end
        set bff_result.buffer to bff_buffer
        give back bff_result
    end
    to encode_frames(bef_messages)
        import BoreText
        set bef_wires to []
        set bef_errors to []
        if is_list(bef_messages) then
            for each bef_message in bef_messages
                set bef_encoded to encode_frame(bef_message)
                if bef_encoded.ok is yes then
                    set bef_wires to push(bef_wires, bef_encoded.wire)
                else
                    set bef_errors to push(bef_errors, bef_encoded.message)
                end
            end
        end
        give back {wires: bef_wires, errors: bef_errors, wire: join(bef_wires, "")}
    end
    to describe_message(bdm_message)
        import BoreText
        if not is_record(bdm_message) then
            give back "nothing"
        end
        set bdm_kind to bdm_message.kind
        if not is_text(bdm_kind) then
            give back "unknown"
        end
        if bdm_kind is "hello" then
            give back "hello " + to_text(bdm_message.port)
        else if bdm_kind is "connection" or bdm_kind is "accept" or bdm_kind is "challenge" then
            give back bdm_kind + " " + to_text(bdm_message.id)
        else if bdm_kind is "error" then
            give back "error " + to_text(bdm_message.message)
        else if bdm_kind is "authenticate" then
            give back "authenticate"
        end
        give back bdm_kind
    end
end
