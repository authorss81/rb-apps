import jq_core

// jq filter language, evaluator and CLI for app-jq.
//
// Every function keeps its own variable prefix because Redblue locals are
// dynamically scoped: a nested call that reuses a name would otherwise
// overwrite its caller's loop counter.
module JqFilter
    to pf_pool_init()
        set pinit_pool to new channel(24)
        set pinit_i to 0
        while pinit_i < 24
            set pinit_ctx to new channel(1)
            channel.send(pinit_ctx, {frames: []})
            channel.send(pinit_pool, pinit_ctx)
            set pinit_i to pinit_i + 1
        end
        give back pinit_pool
    end
    to pf_pool_acquire()
        give back channel.receive(PF_CTX_POOL)
    end
    to pf_pool_release(prel_ctx)
        channel.send(PF_CTX_POOL, prel_ctx)
        give back nothing
    end
    constant PF_CTX_POOL to pf_pool_init()
    constant FILTER_MAX_CHARS to 65536
    constant FILTER_MAX_TOKENS to 8192
    constant FILTER_MAX_NESTING to 32
    constant FILTER_MAX_AST_DEPTH to 256
    constant FILTER_MAX_FRAMES to 1024
    constant FILTER_MAX_NUMBER_TEXT to 512

    // ---- jq_core bridges ------------------------------------------------
    //
    // Modules only see another module through an explicit import inside the
    // calling function, so keep the bridge in one place instead of repeating
    // the import in every lexer and parser helper.
    to jq_char_at(br_char_value, br_char_index)
        import jq_filter
        import jq_core
        give back jq_core.jq_char_at(br_char_value, br_char_index)
    end
    to jq_is_ws_char(br_char_value)
        import jq_filter
        import jq_core
        give back jq_core.jq_is_ws_char(br_char_value)
    end
    to jq_is_digit_char(br_char_value)
        import jq_filter
        import jq_core
        give back jq_core.jq_is_digit_char(br_char_value)
    end
    to jq_is_ident_start(br_char_value)
        import jq_filter
        import jq_core
        give back jq_core.jq_is_ident_start(br_char_value)
    end
    to jq_is_ident_char(br_char_value)
        import jq_filter
        import jq_core
        give back jq_core.jq_is_ident_char(br_char_value)
    end
    to jq_byte_offset(br_offset_value, br_offset_index)
        import jq_filter
        import jq_core
        give back jq_core.jq_byte_offset(br_offset_value, br_offset_index)
    end
    to jq_error_at(br_error_text, br_error_index, br_error_message)
        import jq_filter
        import jq_core
        give back jq_core.jq_error_at(br_error_text, br_error_index, br_error_message)
    end
    to jq_scan_string(br_scan_text, br_scan_index)
        import jq_filter
        import jq_core
        give back jq_core.jq_scan_string(br_scan_text, br_scan_index)
    end
    to jq_scan_number(br_scan_text, br_scan_index)
        import jq_filter
        import jq_core
        give back jq_core.jq_scan_number(br_scan_text, br_scan_index)
    end

    // ---- Lexer ------------------------------------------------------------
    to lx_skip_space(lxw_text, lxw_i)
        import jq_filter
        set lxw_j to lxw_i
        set lxw_more to yes
        while lxw_more is yes and lxw_j < length(lxw_text)
            set lxw_ch to jq_filter.jq_char_at(lxw_text, lxw_j)
            if jq_filter.jq_is_ws_char(lxw_ch) is yes then
                set lxw_j to lxw_j + 1
            else if lxw_ch is "#" then
                while lxw_j < length(lxw_text) and jq_filter.jq_char_at(lxw_text, lxw_j) is not "\n"
                    set lxw_j to lxw_j + 1
                end
            else
                set lxw_more to no
            end
        end
        give back lxw_j
    end
    to lx_read_string(lxs_text, lxs_at)
        import jq_filter
        import jq_core
        set lxs_scan to jq_filter.jq_scan_string(lxs_text, lxs_at)
        if lxs_scan.ok is no then
            set lxs_problem to jq_filter.jq_error_at(lxs_text, lxs_at, lxs_scan.message)
            give back {ok: no, token: nothing, next: lxs_at, message: lxs_problem.message}
        end
        set lxs_raw to text.slice(lxs_text, lxs_at, lxs_scan.next - lxs_at)
        set lxs_value to nothing
        try
            set lxs_value to json.parse(lxs_raw)
        catch error of Error lxs_problem2
            give back {ok: no, token: nothing, next: lxs_at, message: "invalid string literal: " + jq_core.jq_clean_problem(lxs_problem2.message)}
        end
        give back {ok: yes, token: {kind: "string", text: lxs_value, raw: lxs_raw, pos: lxs_at}, next: lxs_scan.next, message: ""}
    end
    to lx_read_number(lxn_text, lxn_at)
        import jq_filter
        import jq_core
        set lxn_scan to jq_filter.jq_scan_number(lxn_text, lxn_at)
        if lxn_scan.ok is no then
            set lxn_problem to jq_filter.jq_error_at(lxn_text, lxn_at, lxn_scan.message)
            give back {ok: no, token: nothing, next: lxn_at, message: lxn_problem.message}
        end
        set lxn_raw to text.slice(lxn_text, lxn_at, lxn_scan.next - lxn_at)
        if length(lxn_raw) > FILTER_MAX_NUMBER_TEXT then
            give back {ok: no, token: nothing, next: lxn_at, message: "number literal is too long"}
        end
        set lxn_num_error to jq_core.jq_number_token_error(lxn_raw, FILTER_MAX_NUMBER_TEXT)
        if lxn_num_error is not "" then
            give back {ok: no, token: nothing, next: lxn_at, message: lxn_num_error}
        end
        set lxn_value to nothing
        try
            set lxn_value to to_number(lxn_raw)
            if is_number(lxn_value) is no then
                give back {ok: no, token: nothing, next: lxn_at, message: "number literal is not finite"}
            end
        catch error of Error lxn_problem2
            give back {ok: no, token: nothing, next: lxn_at, message: "number literal is out of range"}
        end
        give back {ok: yes, token: {kind: "number", text: lxn_value, raw: lxn_raw, pos: lxn_at}, next: lxn_scan.next, message: ""}
    end
    to lx_read_ident(lxi_text, lxi_at)
        import jq_filter
        set lxi_j to lxi_at
        while jq_filter.jq_is_ident_char(jq_filter.jq_char_at(lxi_text, lxi_j)) is yes
            set lxi_j to lxi_j + 1
        end
        give back {ok: yes, token: {kind: "ident", text: text.slice(lxi_text, lxi_at, lxi_j - lxi_at), raw: text.slice(lxi_text, lxi_at, lxi_j - lxi_at), pos: lxi_at}, next: lxi_j, message: ""}
    end
    to jq_lex(lx_text)
        import jq_filter
        if not is_text(lx_text) then
            give back {ok: no, tokens: [], message: "filter must be text"}
        end
        if length(lx_text) > FILTER_MAX_CHARS then
            give back {ok: no, tokens: [], message: "filter is larger than " + to_text(FILTER_MAX_CHARS) + " characters"}
        end
        set lx_tokens to []
        set lx_i to 0
        while lx_i < length(lx_text)
            set lx_i to jq_filter.lx_skip_space(lx_text, lx_i)
            if lx_i < length(lx_text) then
                set lx_ch to jq_filter.jq_char_at(lx_text, lx_i)
                set lx_next to lx_i + 1
                if lx_ch is "\"" then
                    set lx_read to jq_filter.lx_read_string(lx_text, lx_i)
                    if lx_read.ok is no then
                        give back {ok: no, tokens: lx_tokens, message: lx_read.message}
                    end
                    set lx_tokens to push(lx_tokens, lx_read.token)
                    set lx_i to lx_read.next
                else if lx_ch is "$" then
                    set lx_ident to jq_filter.lx_read_ident(lx_text, lx_i + 1)
                    if length(lx_ident.token.text) is 0 then
                        give back {ok: no, tokens: lx_tokens, message: "expected a variable name after '$' at byte " + to_text(jq_filter.jq_byte_offset(lx_text, lx_i))}
                    end
                    set lx_tokens to push(lx_tokens, {kind: "var", text: lx_ident.token.text, raw: "$" + lx_ident.token.text, pos: lx_i})
                    set lx_i to lx_ident.next
                else if lx_ch is "." and jq_filter.jq_is_ident_start(jq_filter.jq_char_at(lx_text, lx_i + 1)) is yes then
                    set lx_ident to jq_filter.lx_read_ident(lx_text, lx_i + 1)
                    set lx_tokens to push(lx_tokens, {kind: "field", text: lx_ident.token.text, raw: "." + lx_ident.token.text, pos: lx_i})
                    set lx_i to lx_ident.next
                else if lx_ch is "." and jq_filter.jq_char_at(lx_text, lx_i + 1) is "." then
                    set lx_tokens to push(lx_tokens, {kind: "punct", text: "..", raw: "..", pos: lx_i})
                    set lx_i to lx_i + 2
                else if jq_filter.jq_is_ident_start(lx_ch) is yes then
                    set lx_ident to jq_filter.lx_read_ident(lx_text, lx_i)
                    set lx_tokens to push(lx_tokens, lx_ident.token)
                    set lx_i to lx_ident.next
                else if jq_filter.jq_is_digit_char(lx_ch) is yes then
                    set lx_num to jq_filter.lx_read_number(lx_text, lx_i)
                    if lx_num.ok is no then
                        give back {ok: no, tokens: lx_tokens, message: lx_num.message}
                    end
                    set lx_tokens to push(lx_tokens, lx_num.token)
                    set lx_i to lx_num.next
                else
                    if lx_i + 1 < length(lx_text) then
                        set lx_two to text.slice(lx_text, lx_i, 2)
                    else
                        set lx_two to lx_ch
                    end
                    if lx_two is "//" or lx_two is "==" or lx_two is "!=" or lx_two is "<=" or lx_two is ">=" then
                        set lx_tokens to push(lx_tokens, {kind: "punct", text: lx_two, raw: lx_two, pos: lx_i})
                        set lx_i to lx_i + 2
                    else if text.index_of("|,.;:()[]{}?+-*/%<>", lx_ch) is not nothing then
                        set lx_tokens to push(lx_tokens, {kind: "punct", text: lx_ch, raw: lx_ch, pos: lx_i})
                        set lx_i to lx_i + 1
                    else
                        give back {ok: no, tokens: lx_tokens, message: "unexpected filter character '" + lx_ch + "' at byte " + to_text(jq_filter.jq_byte_offset(lx_text, lx_i))}
                    end
                end
            end
        end
        set lx_tokens to push(lx_tokens, {kind: "eof", text: "", raw: "", pos: length(lx_text)})
        if length(lx_tokens) > FILTER_MAX_TOKENS then
            give back {ok: no, tokens: lx_tokens, message: "filter is too complex: more than " + to_text(FILTER_MAX_TOKENS) + " tokens"}
        end
        give back {ok: yes, tokens: lx_tokens, message: ""}
    end

    // ---- Parser helpers ---------------------------------------------------
    to ptok(pt_tokens, pt_i)
        import jq_filter
        if pt_i < 0 or pt_i >= length(pt_tokens) then
            give back {kind: "eof", text: "", raw: "", pos: pt_i}
        end
        give back pt_tokens[pt_i]
    end
    to perr(pe_at, pe_message)
        import jq_filter
        give back {ok: no, ast: nothing, next: pe_at, message: pe_message, offset: pe_at}
    end

    to filter_nesting_check(fn_tokens)
        import jq_filter
        set fn_depth to 0
        set fn_max to 0
        set fn_run to 0
        set fn_if_depth to 0
        set fn_if_max to 0
        set fn_pipes to 0
        for each fn_tok in fn_tokens
            set fn_is_prefix to no
            if fn_tok.kind is "punct" then
                if fn_tok.text is "(" or fn_tok.text is "[" or fn_tok.text is "{" then
                    set fn_depth to fn_depth + 1
                    if fn_depth > fn_max then
                        set fn_max to fn_depth
                    end
                else if fn_tok.text is ")" or fn_tok.text is "]" or fn_tok.text is "}" then
                    if fn_depth > 0 then
                        set fn_depth to fn_depth - 1
                    end
                else if fn_tok.text is "-" then
                    set fn_is_prefix to yes
                else if fn_tok.text is "|" then
                    set fn_pipes to fn_pipes + 1
                end
            else if fn_tok.kind is "ident" then
                if fn_tok.text is "not" then
                    set fn_is_prefix to yes
                else if fn_tok.text is "if" then
                    set fn_if_depth to fn_if_depth + 1
                    if fn_if_depth > fn_if_max then
                        set fn_if_max to fn_if_depth
                    end
                else if fn_tok.text is "end" then
                    if fn_if_depth > 0 then
                        set fn_if_depth to fn_if_depth - 1
                    end
                end
            end
            if fn_is_prefix is yes then
                set fn_run to fn_run + 1
                if fn_run > FILTER_MAX_NESTING then
                    give back {ok: no, message: "filter nesting exceeds the maximum depth of " + to_text(FILTER_MAX_NESTING)}
                end
            else
                set fn_run to 0
            end
        end
        if fn_max > FILTER_MAX_NESTING or fn_if_max > FILTER_MAX_NESTING or fn_pipes > FILTER_MAX_NESTING then
            give back {ok: no, message: "filter nesting exceeds the maximum depth of " + to_text(FILTER_MAX_NESTING)}
        end
        give back {ok: yes, message: ""}
    end

    to filter_ast_depth_check(fad_ast)
        import jq_filter
        set fad_stack to [{node: fad_ast, depth: 1}]
        set fad_i to 0
        while fad_i < length(fad_stack)
            set fad_item to fad_stack[fad_i]
            set fad_i to fad_i + 1
            set fad_node to fad_item.node
            set fad_d to fad_item.depth
            if fad_d > FILTER_MAX_AST_DEPTH then
                give back {ok: no, message: "filter AST depth exceeds the maximum depth of " + to_text(FILTER_MAX_AST_DEPTH)}
            end
            if is_record(fad_node) is no then
                skip
            end
            set fad_kind to fad_node.kind
            set fad_next to fad_d + 1
            if fad_kind is "comma" or fad_kind is "pipe" or fad_kind is "binary" then
                set fad_stack to push(fad_stack, {node: fad_node.left, depth: fad_next})
                set fad_stack to push(fad_stack, {node: fad_node.right, depth: fad_next})
            else if fad_kind is "as" then
                set fad_stack to push(fad_stack, {node: fad_node.left, depth: fad_next})
                set fad_stack to push(fad_stack, {node: fad_node.body, depth: fad_next})
            else if fad_kind is "unary" or fad_kind is "optional" then
                set fad_stack to push(fad_stack, {node: fad_node.expr, depth: fad_next})
            else if fad_kind is "field" or fad_kind is "index" or fad_kind is "slice" or fad_kind is "iterate" then
                if fad_node.base is not nothing then
                    set fad_stack to push(fad_stack, {node: fad_node.base, depth: fad_next})
                end
                if fad_kind is "index" and is_record(fad_node.index) then
                    set fad_stack to push(fad_stack, {node: fad_node.index, depth: fad_next})
                end
                if fad_kind is "slice" then
                    if is_record(fad_node.start) then
                        set fad_stack to push(fad_stack, {node: fad_node.start, depth: fad_next})
                    end
                    if is_record(fad_node.stop) then
                        set fad_stack to push(fad_stack, {node: fad_node.stop, depth: fad_next})
                    end
                end
            else if fad_kind is "array" then
                for each fad_elem in fad_node.elems
                    set fad_stack to push(fad_stack, {node: fad_elem, depth: fad_next})
                end
            else if fad_kind is "object" then
                for each fad_entry in fad_node.entries
                    if fad_entry.dynamic is yes and is_record(fad_entry.key) then
                        set fad_stack to push(fad_stack, {node: fad_entry.key, depth: fad_next})
                    end
                    set fad_stack to push(fad_stack, {node: fad_entry.value, depth: fad_next})
                end
            else if fad_kind is "reduce" then
                set fad_stack to push(fad_stack, {node: fad_node.iterable, depth: fad_next})
                set fad_stack to push(fad_stack, {node: fad_node.init, depth: fad_next})
                set fad_stack to push(fad_stack, {node: fad_node.update, depth: fad_next})
            else if fad_kind is "if" then
                for each fad_branch in fad_node.branches
                    set fad_stack to push(fad_stack, {node: fad_branch.cond, depth: fad_next})
                    set fad_stack to push(fad_stack, {node: fad_branch.body, depth: fad_next})
                end
                set fad_stack to push(fad_stack, {node: fad_node.otherwise, depth: fad_next})
            else if fad_kind is "try" then
                set fad_stack to push(fad_stack, {node: fad_node.body, depth: fad_next})
                if fad_node.handler is not nothing then
                    set fad_stack to push(fad_stack, {node: fad_node.handler, depth: fad_next})
                end
            else if fad_kind is "call" then
                for each fad_arg in fad_node.args
                    set fad_stack to push(fad_stack, {node: fad_arg, depth: fad_next})
                end
            end
        end
        give back {ok: yes, message: ""}
    end

    // ---- Parser state ------------------------------------------------------
    //
    // Redblue gives every function one shared namespace for its `set` names, so
    // a recursive descent call would overwrite the caller's cursor and partial
    // AST.  Each nested parse pushes a small frame and restores it afterwards.
    to pf_drop_last(pfd_items)
        import jq_filter
        set pfd_out to []
        set pfd_i to 0
        while pfd_i < length(pfd_items) - 1
            set pfd_out to push(pfd_out, pfd_items[pfd_i])
            set pfd_i to pfd_i + 1
        end
        give back pfd_out
    end
    to pf_new_ctx()
        set pfnc_ctx to new channel(1)
        channel.send(pfnc_ctx, {frames: []})
        give back pfnc_ctx
    end
    to pf_ctx_reset(pfc_ctx)
        set pfc_state to channel.receive(pfc_ctx)
        try
            set pfc_state.frames to []
        finally
            channel.send(pfc_ctx, pfc_state)
        end
        give back pfc_ctx
    end
    to pf_push(pfp_ctx, pfp_frame)
        import jq_filter
        set pfp_state to channel.receive(pfp_ctx)
        set pfp_ok to no
        try
            if length(pfp_state.frames) < FILTER_MAX_FRAMES then
                set pfp_state.frames to push(pfp_state.frames, pfp_frame)
                set pfp_ok to yes
            end
        finally
            channel.send(pfp_ctx, pfp_state)
        end
        give back pfp_ok
    end
    to pf_pop(pfp_ctx)
        import jq_filter
        set pfp_state2 to channel.receive(pfp_ctx)
        set pfp_frame to {}
        try
            set pfp_n to length(pfp_state2.frames)
            if pfp_n > 0 then
                set pfp_frame to pfp_state2.frames[pfp_n - 1]
                set pfp_state2.frames to jq_filter.pf_drop_last(pfp_state2.frames)
            end
        finally
            channel.send(pfp_ctx, pfp_state2)
        end
        give back pfp_frame
    end

    // ---- Expression parser ------------------------------------------------
    to jq_parse_filter(pf_text)
        import jq_filter
        set pf_ctx to jq_filter.pf_pool_acquire()
        try
            jq_filter.pf_ctx_reset(pf_ctx)
            give back jq_filter.jq_parse_filter_ctx(pf_text, pf_ctx)
        finally
            jq_filter.pf_pool_release(pf_ctx)
        end
    end

    to jq_parse_filter_ctx(pf_text, pf_ctx)
        import jq_filter
        set pf_lexed to jq_filter.jq_lex(pf_text)
        if pf_lexed.ok is no then
            give back {ok: no, ast: nothing, message: pf_lexed.message, offset: 0}
        end
        set pf_depth_ok to jq_filter.filter_nesting_check(pf_lexed.tokens)
        if pf_depth_ok.ok is no then
            give back {ok: no, ast: nothing, message: pf_depth_ok.message, offset: 0}
        end
        set pf_parsed to jq_filter.parse_expr(pf_lexed.tokens, 0, pf_ctx)
        if pf_parsed.ok is no then
            give back pf_parsed
        end
        set pf_tok to jq_filter.ptok(pf_lexed.tokens, pf_parsed.next)
        if pf_tok.kind is not "eof" then
            give back jq_filter.perr(pf_tok.pos, "unexpected token '" + pf_tok.raw + "'")
        end
        set pf_ast_depth to jq_filter.filter_ast_depth_check(pf_parsed.ast)
        if pf_ast_depth.ok is no then
            give back jq_filter.perr(0, pf_ast_depth.message)
        end
        give back {ok: yes, ast: pf_parsed.ast, message: "", offset: 0}
    end
    to parse_expr(px_tokens, px_i, pf_ctx)
        import jq_filter
        give back jq_filter.parse_comma(px_tokens, px_i, pf_ctx)
    end
    to parse_comma(pc_tokens, pc_i, pf_ctx)
        import jq_filter
        if jq_filter.pf_push(pf_ctx, {tokens: pc_tokens, i: pc_i}) is no then
            give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
        end
        set pc_left to jq_filter.parse_pipe(pc_tokens, pc_i, pf_ctx)
        set pc_frame to jq_filter.pf_pop(pf_ctx)
        set pc_tokens to pc_frame.tokens
        set pc_i to pc_frame.i
        if pc_left.ok is no then
            give back pc_left
        end
        set pc_chain to 1
        set pc_ok to yes
        while pc_ok is yes
            set pc_tok to jq_filter.ptok(pc_tokens, pc_left.next)
            if pc_tok.kind is "punct" and pc_tok.text is "," then
                if jq_filter.pf_push(pf_ctx, {tokens: pc_tokens, left: pc_left, tok: pc_tok, ok: pc_ok}) is no then
                    give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
                end
                set pc_right to jq_filter.parse_pipe(pc_tokens, pc_left.next + 1, pf_ctx)
                set pc_frame to jq_filter.pf_pop(pf_ctx)
                set pc_tokens to pc_frame.tokens
                set pc_left to pc_frame.left
                set pc_tok to pc_frame.tok
                set pc_ok to pc_frame.ok
                if pc_right.ok is no then
                    give back pc_right
                end
                set pc_chain to pc_chain + 1
                if pc_chain > FILTER_MAX_AST_DEPTH then
                    give back jq_filter.perr(pc_tok.pos, "filter AST depth exceeds the maximum depth of " + to_text(FILTER_MAX_AST_DEPTH))
                end
                set pc_left to {ok: yes, ast: {kind: "comma", left: pc_left.ast, right: pc_right.ast, pos: pc_tok.pos}, next: pc_right.next, message: "", offset: 0}
            else
                set pc_ok to no
            end
        end
        give back pc_left
    end
    to parse_pipe(pp_tokens, pp_i, pf_ctx)
        import jq_filter
        if jq_filter.pf_push(pf_ctx, {tokens: pp_tokens, i: pp_i}) is no then
            give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
        end
        set pp_left to jq_filter.parse_alt(pp_tokens, pp_i, pf_ctx)
        set pp_frame to jq_filter.pf_pop(pf_ctx)
        set pp_tokens to pp_frame.tokens
        set pp_i to pp_frame.i
        if pp_left.ok is no then
            give back pp_left
        end
        set pp_tok to jq_filter.ptok(pp_tokens, pp_left.next)
        if pp_tok.kind is "ident" and pp_tok.text is "as" then
            set pp_var to jq_filter.ptok(pp_tokens, pp_left.next + 1)
            if pp_var.kind is not "var" then
                give back jq_filter.perr(pp_var.pos, "expected a variable after 'as'")
            end
            set pp_bar to jq_filter.ptok(pp_tokens, pp_left.next + 2)
            if pp_bar.kind is not "punct" or pp_bar.text is not "|" then
                give back jq_filter.perr(pp_bar.pos, "expected '|' after 'as $variable'")
            end
            if jq_filter.pf_push(pf_ctx, {tokens: pp_tokens, left: pp_left, tok: pp_tok, var: pp_var, bar: pp_bar}) is no then
                give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
            end
            set pp_body to jq_filter.parse_pipe(pp_tokens, pp_left.next + 3, pf_ctx)
            set pp_frame to jq_filter.pf_pop(pf_ctx)
            set pp_tokens to pp_frame.tokens
            set pp_left to pp_frame.left
            set pp_tok to pp_frame.tok
            set pp_var to pp_frame.var
            set pp_bar to pp_frame.bar
            if pp_body.ok is no then
                give back pp_body
            end
            give back {ok: yes, ast: {kind: "as", left: pp_left.ast, name: pp_var.text, body: pp_body.ast, pos: pp_tok.pos}, next: pp_body.next, message: "", offset: 0}
        end
        if pp_tok.kind is "punct" and pp_tok.text is "|" then
            if jq_filter.pf_push(pf_ctx, {tokens: pp_tokens, left: pp_left, tok: pp_tok}) is no then
                give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
            end
            set pp_right to jq_filter.parse_pipe(pp_tokens, pp_left.next + 1, pf_ctx)
            set pp_frame to jq_filter.pf_pop(pf_ctx)
            set pp_tokens to pp_frame.tokens
            set pp_left to pp_frame.left
            set pp_tok to pp_frame.tok
            if pp_right.ok is no then
                give back pp_right
            end
            give back {ok: yes, ast: {kind: "pipe", left: pp_left.ast, right: pp_right.ast, pos: pp_tok.pos}, next: pp_right.next, message: "", offset: 0}
        end
        give back pp_left
    end
    to parse_alt(pa_tokens, pa_i, pf_ctx)
        import jq_filter
        if jq_filter.pf_push(pf_ctx, {tokens: pa_tokens, i: pa_i}) is no then
            give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
        end
        set pa_left to jq_filter.parse_or(pa_tokens, pa_i, pf_ctx)
        set pa_frame to jq_filter.pf_pop(pf_ctx)
        set pa_tokens to pa_frame.tokens
        set pa_i to pa_frame.i
        if pa_left.ok is no then
            give back pa_left
        end
        set pa_chain to 1
        set pa_ok to yes
        while pa_ok is yes
            set pa_tok to jq_filter.ptok(pa_tokens, pa_left.next)
            if pa_tok.kind is "punct" and pa_tok.text is "//" then
                if jq_filter.pf_push(pf_ctx, {tokens: pa_tokens, left: pa_left, tok: pa_tok, ok: pa_ok}) is no then
                    give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
                end
                set pa_right to jq_filter.parse_or(pa_tokens, pa_left.next + 1, pf_ctx)
                set pa_frame to jq_filter.pf_pop(pf_ctx)
                set pa_tokens to pa_frame.tokens
                set pa_left to pa_frame.left
                set pa_tok to pa_frame.tok
                set pa_ok to pa_frame.ok
                if pa_right.ok is no then
                    give back pa_right
                end
                set pa_chain to pa_chain + 1
                if pa_chain > FILTER_MAX_AST_DEPTH then
                    give back jq_filter.perr(pa_tok.pos, "filter AST depth exceeds the maximum depth of " + to_text(FILTER_MAX_AST_DEPTH))
                end
                set pa_left to {ok: yes, ast: {kind: "binary", op: "//", left: pa_left.ast, right: pa_right.ast, pos: pa_tok.pos}, next: pa_right.next, message: "", offset: 0}
            else
                set pa_ok to no
            end
        end
        give back pa_left
    end
    to parse_or(po_tokens, po_i, pf_ctx)
        import jq_filter
        if jq_filter.pf_push(pf_ctx, {tokens: po_tokens, i: po_i}) is no then
            give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
        end
        set po_left to jq_filter.parse_and(po_tokens, po_i, pf_ctx)
        set po_frame to jq_filter.pf_pop(pf_ctx)
        set po_tokens to po_frame.tokens
        set po_i to po_frame.i
        if po_left.ok is no then
            give back po_left
        end
        set po_chain to 1
        set po_ok to yes
        while po_ok is yes
            set po_tok to jq_filter.ptok(po_tokens, po_left.next)
            if po_tok.kind is "ident" and po_tok.text is "or" then
                if jq_filter.pf_push(pf_ctx, {tokens: po_tokens, left: po_left, tok: po_tok, ok: po_ok}) is no then
                    give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
                end
                set po_right to jq_filter.parse_and(po_tokens, po_left.next + 1, pf_ctx)
                set po_frame to jq_filter.pf_pop(pf_ctx)
                set po_tokens to po_frame.tokens
                set po_left to po_frame.left
                set po_tok to po_frame.tok
                set po_ok to po_frame.ok
                if po_right.ok is no then
                    give back po_right
                end
                set po_chain to po_chain + 1
                if po_chain > FILTER_MAX_AST_DEPTH then
                    give back jq_filter.perr(po_tok.pos, "filter AST depth exceeds the maximum depth of " + to_text(FILTER_MAX_AST_DEPTH))
                end
                set po_left to {ok: yes, ast: {kind: "binary", op: "or", left: po_left.ast, right: po_right.ast, pos: po_tok.pos}, next: po_right.next, message: "", offset: 0}
            else
                set po_ok to no
            end
        end
        give back po_left
    end
    to parse_and(pd_tokens, pd_i, pf_ctx)
        import jq_filter
        if jq_filter.pf_push(pf_ctx, {tokens: pd_tokens, i: pd_i}) is no then
            give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
        end
        set pd_left to jq_filter.parse_cmp(pd_tokens, pd_i, pf_ctx)
        set pd_frame to jq_filter.pf_pop(pf_ctx)
        set pd_tokens to pd_frame.tokens
        set pd_i to pd_frame.i
        if pd_left.ok is no then
            give back pd_left
        end
        set pd_chain to 1
        set pd_ok to yes
        while pd_ok is yes
            set pd_tok to jq_filter.ptok(pd_tokens, pd_left.next)
            if pd_tok.kind is "ident" and pd_tok.text is "and" then
                if jq_filter.pf_push(pf_ctx, {tokens: pd_tokens, left: pd_left, tok: pd_tok, ok: pd_ok}) is no then
                    give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
                end
                set pd_right to jq_filter.parse_cmp(pd_tokens, pd_left.next + 1, pf_ctx)
                set pd_frame to jq_filter.pf_pop(pf_ctx)
                set pd_tokens to pd_frame.tokens
                set pd_left to pd_frame.left
                set pd_tok to pd_frame.tok
                set pd_ok to pd_frame.ok
                if pd_right.ok is no then
                    give back pd_right
                end
                set pd_chain to pd_chain + 1
                if pd_chain > FILTER_MAX_AST_DEPTH then
                    give back jq_filter.perr(pd_tok.pos, "filter AST depth exceeds the maximum depth of " + to_text(FILTER_MAX_AST_DEPTH))
                end
                set pd_left to {ok: yes, ast: {kind: "binary", op: "and", left: pd_left.ast, right: pd_right.ast, pos: pd_tok.pos}, next: pd_right.next, message: "", offset: 0}
            else
                set pd_ok to no
            end
        end
        give back pd_left
    end
    to parse_cmp(pm_tokens, pm_i, pf_ctx)
        import jq_filter
        if jq_filter.pf_push(pf_ctx, {tokens: pm_tokens, i: pm_i}) is no then
            give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
        end
        set pm_left to jq_filter.parse_add(pm_tokens, pm_i, pf_ctx)
        set pm_frame to jq_filter.pf_pop(pf_ctx)
        set pm_tokens to pm_frame.tokens
        set pm_i to pm_frame.i
        if pm_left.ok is no then
            give back pm_left
        end
        set pm_chain to 1
        set pm_ok to yes
        while pm_ok is yes
            set pm_tok to jq_filter.ptok(pm_tokens, pm_left.next)
            if pm_tok.kind is "punct" and (pm_tok.text is "==" or pm_tok.text is "!=" or pm_tok.text is "<" or pm_tok.text is "<=" or pm_tok.text is ">" or pm_tok.text is ">=") then
                if jq_filter.pf_push(pf_ctx, {tokens: pm_tokens, left: pm_left, tok: pm_tok, ok: pm_ok}) is no then
                    give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
                end
                set pm_right to jq_filter.parse_add(pm_tokens, pm_left.next + 1, pf_ctx)
                set pm_frame to jq_filter.pf_pop(pf_ctx)
                set pm_tokens to pm_frame.tokens
                set pm_left to pm_frame.left
                set pm_tok to pm_frame.tok
                set pm_ok to pm_frame.ok
                if pm_right.ok is no then
                    give back pm_right
                end
                set pm_chain to pm_chain + 1
                if pm_chain > FILTER_MAX_AST_DEPTH then
                    give back jq_filter.perr(pm_tok.pos, "filter AST depth exceeds the maximum depth of " + to_text(FILTER_MAX_AST_DEPTH))
                end
                set pm_left to {ok: yes, ast: {kind: "binary", op: pm_tok.text, left: pm_left.ast, right: pm_right.ast, pos: pm_tok.pos}, next: pm_right.next, message: "", offset: 0}
            else
                set pm_ok to no
            end
        end
        give back pm_left
    end
    to parse_add(pu_tokens, pu_i, pf_ctx)
        import jq_filter
        if jq_filter.pf_push(pf_ctx, {tokens: pu_tokens, i: pu_i}) is no then
            give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
        end
        set pu_left to jq_filter.parse_mul(pu_tokens, pu_i, pf_ctx)
        set pu_frame to jq_filter.pf_pop(pf_ctx)
        set pu_tokens to pu_frame.tokens
        set pu_i to pu_frame.i
        if pu_left.ok is no then
            give back pu_left
        end
        set pu_chain to 1
        set pu_ok to yes
        while pu_ok is yes
            set pu_tok to jq_filter.ptok(pu_tokens, pu_left.next)
            if pu_tok.kind is "punct" and (pu_tok.text is "+" or pu_tok.text is "-") then
                if jq_filter.pf_push(pf_ctx, {tokens: pu_tokens, left: pu_left, tok: pu_tok, ok: pu_ok}) is no then
                    give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
                end
                set pu_right to jq_filter.parse_mul(pu_tokens, pu_left.next + 1, pf_ctx)
                set pu_frame to jq_filter.pf_pop(pf_ctx)
                set pu_tokens to pu_frame.tokens
                set pu_left to pu_frame.left
                set pu_tok to pu_frame.tok
                set pu_ok to pu_frame.ok
                if pu_right.ok is no then
                    give back pu_right
                end
                set pu_chain to pu_chain + 1
                if pu_chain > FILTER_MAX_AST_DEPTH then
                    give back jq_filter.perr(pu_tok.pos, "filter AST depth exceeds the maximum depth of " + to_text(FILTER_MAX_AST_DEPTH))
                end
                set pu_left to {ok: yes, ast: {kind: "binary", op: pu_tok.text, left: pu_left.ast, right: pu_right.ast, pos: pu_tok.pos}, next: pu_right.next, message: "", offset: 0}
            else
                set pu_ok to no
            end
        end
        give back pu_left
    end
    to parse_mul(pl_tokens, pl_i, pf_ctx)
        import jq_filter
        if jq_filter.pf_push(pf_ctx, {tokens: pl_tokens, i: pl_i}) is no then
            give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
        end
        set pl_left to jq_filter.parse_unary(pl_tokens, pl_i, pf_ctx)
        set pl_frame to jq_filter.pf_pop(pf_ctx)
        set pl_tokens to pl_frame.tokens
        set pl_i to pl_frame.i
        if pl_left.ok is no then
            give back pl_left
        end
        set pl_chain to 1
        set pl_ok to yes
        while pl_ok is yes
            set pl_tok to jq_filter.ptok(pl_tokens, pl_left.next)
            if pl_tok.kind is "punct" and (pl_tok.text is "*" or pl_tok.text is "/" or pl_tok.text is "%") then
                if jq_filter.pf_push(pf_ctx, {tokens: pl_tokens, left: pl_left, tok: pl_tok, ok: pl_ok}) is no then
                    give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
                end
                set pl_right to jq_filter.parse_unary(pl_tokens, pl_left.next + 1, pf_ctx)
                set pl_frame to jq_filter.pf_pop(pf_ctx)
                set pl_tokens to pl_frame.tokens
                set pl_left to pl_frame.left
                set pl_tok to pl_frame.tok
                set pl_ok to pl_frame.ok
                if pl_right.ok is no then
                    give back pl_right
                end
                set pl_chain to pl_chain + 1
                if pl_chain > FILTER_MAX_AST_DEPTH then
                    give back jq_filter.perr(pl_tok.pos, "filter AST depth exceeds the maximum depth of " + to_text(FILTER_MAX_AST_DEPTH))
                end
                set pl_left to {ok: yes, ast: {kind: "binary", op: pl_tok.text, left: pl_left.ast, right: pl_right.ast, pos: pl_tok.pos}, next: pl_right.next, message: "", offset: 0}
            else
                set pl_ok to no
            end
        end
        give back pl_left
    end
    to parse_unary(pn_tokens, pn_i, pf_ctx)
        import jq_filter
        set pn_tok to jq_filter.ptok(pn_tokens, pn_i)
        if pn_tok.kind is "punct" and pn_tok.text is "-" then
            if jq_filter.pf_push(pf_ctx, {tokens: pn_tokens, i: pn_i, tok: pn_tok}) is no then
                give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
            end
            set pn_child to jq_filter.parse_unary(pn_tokens, pn_i + 1, pf_ctx)
            set pn_frame to jq_filter.pf_pop(pf_ctx)
            set pn_tokens to pn_frame.tokens
            set pn_i to pn_frame.i
            set pn_tok to pn_frame.tok
            if pn_child.ok is no then
                give back pn_child
            end
            give back {ok: yes, ast: {kind: "unary", op: "-", expr: pn_child.ast, pos: pn_tok.pos}, next: pn_child.next, message: "", offset: 0}
        end
        if pn_tok.kind is "ident" and pn_tok.text is "not" then
            if jq_filter.pf_push(pf_ctx, {tokens: pn_tokens, i: pn_i, tok: pn_tok}) is no then
                give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
            end
            set pn_child2 to jq_filter.parse_unary(pn_tokens, pn_i + 1, pf_ctx)
            set pn_frame to jq_filter.pf_pop(pf_ctx)
            set pn_tokens to pn_frame.tokens
            set pn_i to pn_frame.i
            set pn_tok to pn_frame.tok
            if pn_child2.ok is no then
                give back pn_child2
            end
            give back {ok: yes, ast: {kind: "unary", op: "not", expr: pn_child2.ast, pos: pn_tok.pos}, next: pn_child2.next, message: "", offset: 0}
        end
        give back jq_filter.parse_postfix(pn_tokens, pn_i, pf_ctx)
    end
    to parse_postfix(pf_tokens, pf_i, pf_ctx)
        import jq_filter
        if jq_filter.pf_push(pf_ctx, {tokens: pf_tokens, i: pf_i}) is no then
            give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
        end
        set pf_base to jq_filter.parse_primary(pf_tokens, pf_i, pf_ctx)
        set pf_frame to jq_filter.pf_pop(pf_ctx)
        set pf_tokens to pf_frame.tokens
        set pf_i to pf_frame.i
        if pf_base.ok is no then
            give back pf_base
        end
        set pf_ast to pf_base.ast
        set pf_next to pf_base.next
        set pf_chain to 1
        set pf_go to yes
        while pf_go is yes
            set pf_tok to jq_filter.ptok(pf_tokens, pf_next)
            if pf_tok.kind is "field" then
                set pf_chain to pf_chain + 1
                if pf_chain > FILTER_MAX_AST_DEPTH then
                    give back jq_filter.perr(pf_tok.pos, "filter AST depth exceeds the maximum depth of " + to_text(FILTER_MAX_AST_DEPTH))
                end
                set pf_ast to {kind: "field", base: pf_ast, key: pf_tok.text, pos: pf_tok.pos}
                set pf_next to pf_next + 1
            else if pf_tok.kind is "punct" and pf_tok.text is "[" then
                if jq_filter.pf_push(pf_ctx, {tokens: pf_tokens, ast: pf_ast, next: pf_next, go: pf_go, tok: pf_tok}) is no then
                    give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
                end
                set pf_index to jq_filter.parse_bracket(pf_tokens, pf_next, pf_ctx)
                set pf_frame to jq_filter.pf_pop(pf_ctx)
                set pf_tokens to pf_frame.tokens
                set pf_ast to pf_frame.ast
                set pf_next to pf_frame.next
                set pf_go to pf_frame.go
                set pf_tok to pf_frame.tok
                if pf_index.ok is no then
                    give back pf_index
                end
                set pf_bracket_ast to pf_index.ast
                set pf_chain to pf_chain + 1
                if pf_chain > FILTER_MAX_AST_DEPTH then
                    give back jq_filter.perr(pf_tok.pos, "filter AST depth exceeds the maximum depth of " + to_text(FILTER_MAX_AST_DEPTH))
                end
                if pf_bracket_ast.kind is "index" then
                    set pf_ast to {kind: "index", base: pf_ast, index: pf_bracket_ast.index, pos: pf_bracket_ast.pos}
                else if pf_bracket_ast.kind is "slice" then
                    set pf_ast to {kind: "slice", base: pf_ast, start: pf_bracket_ast.start, stop: pf_bracket_ast.stop, pos: pf_bracket_ast.pos}
                else
                    set pf_ast to {kind: "iterate", base: pf_ast, pos: pf_bracket_ast.pos}
                end
                set pf_next to pf_index.next
            else if pf_tok.kind is "punct" and pf_tok.text is "?" then
                set pf_chain to pf_chain + 1
                if pf_chain > FILTER_MAX_AST_DEPTH then
                    give back jq_filter.perr(pf_tok.pos, "filter AST depth exceeds the maximum depth of " + to_text(FILTER_MAX_AST_DEPTH))
                end
                set pf_ast to {kind: "optional", expr: pf_ast, pos: pf_tok.pos}
                set pf_next to pf_next + 1
            else
                set pf_go to no
            end
        end
        give back {ok: yes, ast: pf_ast, next: pf_next, message: "", offset: 0}
    end
    to parse_bracket(pi_tokens, pi_i, pf_ctx)
        import jq_filter
        set pi_after to pi_i + 1
        set pi_tok to jq_filter.ptok(pi_tokens, pi_after)
        if pi_tok.kind is "punct" and pi_tok.text is "]" then
            give back {ok: yes, ast: {kind: "iterate", base: nothing, pos: pi_tok.pos}, next: pi_after + 1, message: "", offset: 0}
        end
        set pi_start to nothing
        set pi_has_start to no
        if pi_tok.kind is not "punct" or pi_tok.text is not ":" then
            if jq_filter.pf_push(pf_ctx, {tokens: pi_tokens, i: pi_i, after: pi_after, tok: pi_tok}) is no then
                give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
            end
            set pi_start_res to jq_filter.parse_expr(pi_tokens, pi_after, pf_ctx)
            set pi_frame to jq_filter.pf_pop(pf_ctx)
            set pi_tokens to pi_frame.tokens
            set pi_i to pi_frame.i
            set pi_after to pi_frame.after
            set pi_tok to pi_frame.tok
            if pi_start_res.ok is no then
                give back pi_start_res
            end
            set pi_start to pi_start_res.ast
            set pi_has_start to yes
            set pi_after to pi_start_res.next
            set pi_tok to jq_filter.ptok(pi_tokens, pi_after)
        end
        if pi_tok.kind is "punct" and pi_tok.text is ":" then
            set pi_after to pi_after + 1
            set pi_end to nothing
            set pi_stop to jq_filter.ptok(pi_tokens, pi_after)
            if pi_stop.kind is not "punct" or pi_stop.text is not "]" then
                if jq_filter.pf_push(pf_ctx, {tokens: pi_tokens, i: pi_i, start: pi_start, has_start: pi_has_start, after: pi_after, tok: pi_tok}) is no then
                    give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
                end
                set pi_end_res to jq_filter.parse_expr(pi_tokens, pi_after, pf_ctx)
                set pi_frame to jq_filter.pf_pop(pf_ctx)
                set pi_tokens to pi_frame.tokens
                set pi_i to pi_frame.i
                set pi_start to pi_frame.start
                set pi_has_start to pi_frame.has_start
                set pi_after to pi_frame.after
                set pi_tok to pi_frame.tok
                if pi_end_res.ok is no then
                    give back pi_end_res
                end
                set pi_end to pi_end_res.ast
                set pi_after to pi_end_res.next
            end
            set pi_close to jq_filter.ptok(pi_tokens, pi_after)
            if pi_close.kind is not "punct" or pi_close.text is not "]" then
                give back jq_filter.perr(pi_close.pos, "expected ']' after slice")
            end
            give back {ok: yes, ast: {kind: "slice", base: nothing, start: pi_start, stop: pi_end, pos: pi_close.pos}, next: pi_after + 1, message: "", offset: 0}
        end
        if pi_has_start is no then
            give back jq_filter.perr(pi_tok.pos, "expected an index or ']'")
        end
        set pi_close2 to jq_filter.ptok(pi_tokens, pi_after)
        if pi_close2.kind is not "punct" or pi_close2.text is not "]" then
            give back jq_filter.perr(pi_close2.pos, "expected ']' after index")
        end
        give back {ok: yes, ast: {kind: "index", base: nothing, index: pi_start, pos: pi_close2.pos}, next: pi_after + 1, message: "", offset: 0}
    end
    to parse_primary(py_tokens, py_i, pf_ctx)
        import jq_filter
        set py_tok to jq_filter.ptok(py_tokens, py_i)
        if py_tok.kind is "string" then
            give back {ok: yes, ast: {kind: "literal", value: py_tok.text, pos: py_tok.pos}, next: py_i + 1, message: "", offset: 0}
        end
        if py_tok.kind is "number" then
            give back {ok: yes, ast: {kind: "literal", value: py_tok.text, pos: py_tok.pos}, next: py_i + 1, message: "", offset: 0}
        end
        if py_tok.kind is "var" then
            give back {ok: yes, ast: {kind: "var", name: py_tok.text, pos: py_tok.pos}, next: py_i + 1, message: "", offset: 0}
        end
        if py_tok.kind is "field" then
            give back {ok: yes, ast: {kind: "field", base: {kind: "identity", pos: py_tok.pos}, key: py_tok.text, pos: py_tok.pos}, next: py_i + 1, message: "", offset: 0}
        end
        if py_tok.kind is "ident" then
            if py_tok.text is "true" then
                give back {ok: yes, ast: {kind: "literal", value: yes, pos: py_tok.pos}, next: py_i + 1, message: "", offset: 0}
            end
            if py_tok.text is "false" then
                give back {ok: yes, ast: {kind: "literal", value: no, pos: py_tok.pos}, next: py_i + 1, message: "", offset: 0}
            end
            if py_tok.text is "null" then
                give back {ok: yes, ast: {kind: "literal", value: nothing, pos: py_tok.pos}, next: py_i + 1, message: "", offset: 0}
            end
            if py_tok.text is "nan" then
                give back jq_filter.perr(py_tok.pos, "'nan' is not representable by this engine")
            end
            if py_tok.text is "reduce" then
                if jq_filter.pf_push(pf_ctx, {tokens: py_tokens, i: py_i, tok: py_tok}) is no then
                    give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
                end
                set py_result to jq_filter.parse_reduce(py_tokens, py_i, pf_ctx)
                set py_frame to jq_filter.pf_pop(pf_ctx)
                set py_tokens to py_frame.tokens
                set py_i to py_frame.i
                set py_tok to py_frame.tok
                give back py_result
            end
            if py_tok.text is "if" then
                if jq_filter.pf_push(pf_ctx, {tokens: py_tokens, i: py_i, tok: py_tok}) is no then
                    give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
                end
                set py_result to jq_filter.parse_if(py_tokens, py_i, pf_ctx)
                set py_frame to jq_filter.pf_pop(pf_ctx)
                set py_tokens to py_frame.tokens
                set py_i to py_frame.i
                set py_tok to py_frame.tok
                give back py_result
            end
            if py_tok.text is "try" then
                if jq_filter.pf_push(pf_ctx, {tokens: py_tokens, i: py_i, tok: py_tok}) is no then
                    give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
                end
                set py_result to jq_filter.parse_try(py_tokens, py_i, pf_ctx)
                set py_frame to jq_filter.pf_pop(pf_ctx)
                set py_tokens to py_frame.tokens
                set py_i to py_frame.i
                set py_tok to py_frame.tok
                give back py_result
            end
            if py_tok.text is "then" or py_tok.text is "else" or py_tok.text is "elif" or py_tok.text is "end" or py_tok.text is "catch" or py_tok.text is "as" then
                give back jq_filter.perr(py_tok.pos, "unexpected keyword '" + py_tok.text + "'")
            end
            set py_next to jq_filter.ptok(py_tokens, py_i + 1)
            if py_next.kind is "punct" and py_next.text is "(" then
                if jq_filter.pf_push(pf_ctx, {tokens: py_tokens, i: py_i, tok: py_tok}) is no then
                    give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
                end
                set py_args to jq_filter.parse_arguments(py_tokens, py_i + 2, pf_ctx)
                set py_frame to jq_filter.pf_pop(pf_ctx)
                set py_tokens to py_frame.tokens
                set py_i to py_frame.i
                set py_tok to py_frame.tok
                if py_args.ok is no then
                    give back py_args
                end
                give back {ok: yes, ast: {kind: "call", name: py_tok.text, args: py_args.args, pos: py_tok.pos}, next: py_args.next, message: "", offset: 0}
            end
            give back {ok: yes, ast: {kind: "call", name: py_tok.text, args: [], pos: py_tok.pos}, next: py_i + 1, message: "", offset: 0}
        end
        if py_tok.kind is "punct" and py_tok.text is "." then
            give back {ok: yes, ast: {kind: "identity", pos: py_tok.pos}, next: py_i + 1, message: "", offset: 0}
        end
        if py_tok.kind is "punct" and py_tok.text is "[" then
            if jq_filter.pf_push(pf_ctx, {tokens: py_tokens, i: py_i, tok: py_tok}) is no then
                give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
            end
            set py_result to jq_filter.parse_array(py_tokens, py_i, pf_ctx)
            set py_frame to jq_filter.pf_pop(pf_ctx)
            set py_tokens to py_frame.tokens
            set py_i to py_frame.i
            set py_tok to py_frame.tok
            give back py_result
        end
        if py_tok.kind is "punct" and py_tok.text is "{" then
            if jq_filter.pf_push(pf_ctx, {tokens: py_tokens, i: py_i, tok: py_tok}) is no then
                give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
            end
            set py_result to jq_filter.parse_object(py_tokens, py_i, pf_ctx)
            set py_frame to jq_filter.pf_pop(pf_ctx)
            set py_tokens to py_frame.tokens
            set py_i to py_frame.i
            set py_tok to py_frame.tok
            give back py_result
        end
        if py_tok.kind is "punct" and py_tok.text is "(" then
            if jq_filter.pf_push(pf_ctx, {tokens: py_tokens, i: py_i, tok: py_tok}) is no then
                give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
            end
            set py_inner to jq_filter.parse_expr(py_tokens, py_i + 1, pf_ctx)
            set py_frame to jq_filter.pf_pop(pf_ctx)
            set py_tokens to py_frame.tokens
            set py_i to py_frame.i
            set py_tok to py_frame.tok
            if py_inner.ok is no then
                give back py_inner
            end
            set py_close to jq_filter.ptok(py_tokens, py_inner.next)
            if py_close.kind is not "punct" or py_close.text is not ")" then
                give back jq_filter.perr(py_close.pos, "expected ')'")
            end
            give back {ok: yes, ast: py_inner.ast, next: py_inner.next + 1, message: "", offset: 0}
        end
        give back jq_filter.perr(py_tok.pos, "unexpected token '" + py_tok.raw + "'")
    end
    to parse_arguments(pg_tokens, pg_i, pf_ctx)
        import jq_filter
        set pg_args to []
        set pg_tok to jq_filter.ptok(pg_tokens, pg_i)
        if pg_tok.kind is "punct" and pg_tok.text is ")" then
            give back {ok: yes, args: [], next: pg_i + 1, message: "", offset: 0}
        end
        set pg_go to yes
        while pg_go is yes
            if jq_filter.pf_push(pf_ctx, {tokens: pg_tokens, args: pg_args, i: pg_i, go: pg_go}) is no then
                give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
            end
            set pg_arg to jq_filter.parse_expr(pg_tokens, pg_i, pf_ctx)
            set pg_frame to jq_filter.pf_pop(pf_ctx)
            set pg_tokens to pg_frame.tokens
            set pg_args to pg_frame.args
            set pg_i to pg_frame.i
            set pg_go to pg_frame.go
            if pg_arg.ok is no then
                give back pg_arg
            end
            set pg_args to push(pg_args, pg_arg.ast)
            set pg_i to pg_arg.next
            set pg_sep to jq_filter.ptok(pg_tokens, pg_i)
            if pg_sep.kind is "punct" and pg_sep.text is ";" then
                set pg_i to pg_i + 1
            else if pg_sep.kind is "punct" and pg_sep.text is ")" then
                set pg_go to no
                set pg_i to pg_i + 1
            else
                give back jq_filter.perr(pg_sep.pos, "expected ';' or ')' in argument list")
            end
        end
        give back {ok: yes, args: pg_args, next: pg_i, message: "", offset: 0}
    end
    to parse_array(par_tokens, par_i, pf_ctx)
        import jq_filter
        set par_i2 to par_i + 1
        set par_tok to jq_filter.ptok(par_tokens, par_i2)
        if par_tok.kind is "punct" and par_tok.text is "]" then
            give back {ok: yes, ast: {kind: "array", elems: [], pos: par_tok.pos}, next: par_i2 + 1, message: "", offset: 0}
        end
        set par_elems to []
        set par_go to yes
        while par_go is yes
            if jq_filter.pf_push(pf_ctx, {tokens: par_tokens, elems: par_elems, i: par_i2, go: par_go}) is no then
                give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
            end
            set par_elem to jq_filter.parse_pipe(par_tokens, par_i2, pf_ctx)
            set par_frame to jq_filter.pf_pop(pf_ctx)
            set par_tokens to par_frame.tokens
            set par_elems to par_frame.elems
            set par_i2 to par_frame.i
            set par_go to par_frame.go
            if par_elem.ok is no then
                give back par_elem
            end
            set par_elems to push(par_elems, par_elem.ast)
            set par_i2 to par_elem.next
            set par_sep to jq_filter.ptok(par_tokens, par_i2)
            if par_sep.kind is "punct" and par_sep.text is "," then
                set par_i2 to par_i2 + 1
            else if par_sep.kind is "punct" and par_sep.text is "]" then
                set par_go to no
                set par_i2 to par_i2 + 1
            else
                give back jq_filter.perr(par_sep.pos, "expected ',' or ']' in array")
            end
        end
        give back {ok: yes, ast: {kind: "array", elems: par_elems, pos: par_i2}, next: par_i2, message: "", offset: 0}
    end
    to parse_object(pob_tokens, pob_i, pf_ctx)
        import jq_filter
        set pob_i2 to pob_i + 1
        set pob_tok to jq_filter.ptok(pob_tokens, pob_i2)
        if pob_tok.kind is "punct" and pob_tok.text is "}" then
            give back {ok: yes, ast: {kind: "object", entries: [], pos: pob_tok.pos}, next: pob_i2 + 1, message: "", offset: 0}
        end
        set pob_entries to []
        set pob_go to yes
        while pob_go is yes
            set pob_key to nothing
            set pob_dynamic to no
            set pob_key_tok to jq_filter.ptok(pob_tokens, pob_i2)
            if pob_key_tok.kind is "string" then
                set pob_key to pob_key_tok.text
                set pob_i2 to pob_i2 + 1
            else if pob_key_tok.kind is "ident" then
                set pob_key to pob_key_tok.text
                set pob_i2 to pob_i2 + 1
            else if pob_key_tok.kind is "punct" and pob_key_tok.text is "(" then
                if jq_filter.pf_push(pf_ctx, {tokens: pob_tokens, entries: pob_entries, i: pob_i2, go: pob_go, key: pob_key, dynamic: pob_dynamic, key_tok: pob_key_tok}) is no then
                    give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
                end
                set pob_key_expr to jq_filter.parse_expr(pob_tokens, pob_i2 + 1, pf_ctx)
                set pob_frame to jq_filter.pf_pop(pf_ctx)
                set pob_tokens to pob_frame.tokens
                set pob_entries to pob_frame.entries
                set pob_i2 to pob_frame.i
                set pob_go to pob_frame.go
                set pob_key to pob_frame.key
                set pob_dynamic to pob_frame.dynamic
                set pob_key_tok to pob_frame.key_tok
                if pob_key_expr.ok is no then
                    give back pob_key_expr
                end
                set pob_key to pob_key_expr.ast
                set pob_dynamic to yes
                set pob_i2 to pob_key_expr.next
                set pob_close to jq_filter.ptok(pob_tokens, pob_i2)
                if pob_close.kind is not "punct" or pob_close.text is not ")" then
                    give back jq_filter.perr(pob_close.pos, "expected ')' after object key expression")
                end
                set pob_i2 to pob_i2 + 1
            else
                give back jq_filter.perr(pob_key_tok.pos, "expected an object key")
            end
            set pob_sep to jq_filter.ptok(pob_tokens, pob_i2)
            set pob_value to nothing
            if pob_sep.kind is "punct" and pob_sep.text is ":" then
                if jq_filter.pf_push(pf_ctx, {tokens: pob_tokens, entries: pob_entries, i: pob_i2, go: pob_go, key: pob_key, dynamic: pob_dynamic, key_tok: pob_key_tok}) is no then
                    give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
                end
                set pob_value_res to jq_filter.parse_pipe(pob_tokens, pob_i2 + 1, pf_ctx)
                set pob_frame to jq_filter.pf_pop(pf_ctx)
                set pob_tokens to pob_frame.tokens
                set pob_entries to pob_frame.entries
                set pob_i2 to pob_frame.i
                set pob_go to pob_frame.go
                set pob_key to pob_frame.key
                set pob_dynamic to pob_frame.dynamic
                set pob_key_tok to pob_frame.key_tok
                if pob_value_res.ok is no then
                    give back pob_value_res
                end
                set pob_value to pob_value_res.ast
                set pob_i2 to pob_value_res.next
            else
                if pob_dynamic is yes then
                    give back jq_filter.perr(pob_sep.pos, "dynamic object keys need an explicit value")
                end
                set pob_value to {kind: "field", base: {kind: "identity", pos: pob_key_tok.pos}, key: pob_key, pos: pob_key_tok.pos}
            end
            set pob_entries to push(pob_entries, {key: pob_key, value: pob_value, dynamic: pob_dynamic})
            set pob_sep2 to jq_filter.ptok(pob_tokens, pob_i2)
            if pob_sep2.kind is "punct" and pob_sep2.text is "," then
                set pob_i2 to pob_i2 + 1
            else if pob_sep2.kind is "punct" and pob_sep2.text is "}" then
                set pob_go to no
                set pob_i2 to pob_i2 + 1
            else
                give back jq_filter.perr(pob_sep2.pos, "expected ',' or '}' in object")
            end
        end
        give back {ok: yes, ast: {kind: "object", entries: pob_entries, pos: pob_i2}, next: pob_i2, message: "", offset: 0}
    end
    to parse_reduce(pr_tokens, pr_i, pf_ctx)
        import jq_filter
        if jq_filter.pf_push(pf_ctx, {tokens: pr_tokens, i: pr_i}) is no then
            give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
        end
        set pr_iter to jq_filter.parse_alt(pr_tokens, pr_i + 1, pf_ctx)
        set pr_frame to jq_filter.pf_pop(pf_ctx)
        set pr_tokens to pr_frame.tokens
        set pr_i to pr_frame.i
        if pr_iter.ok is no then
            give back pr_iter
        end
        set pr_as to jq_filter.ptok(pr_tokens, pr_iter.next)
        if pr_as.kind is not "ident" or pr_as.text is not "as" then
            give back jq_filter.perr(pr_as.pos, "expected 'as' in reduce")
        end
        set pr_var to jq_filter.ptok(pr_tokens, pr_iter.next + 1)
        if pr_var.kind is not "var" then
            give back jq_filter.perr(pr_var.pos, "expected a variable in reduce")
        end
        set pr_open to jq_filter.ptok(pr_tokens, pr_iter.next + 2)
        if pr_open.kind is not "punct" or pr_open.text is not "(" then
            give back jq_filter.perr(pr_open.pos, "expected '(' after reduce variable")
        end
        if jq_filter.pf_push(pf_ctx, {tokens: pr_tokens, i: pr_i, iter: pr_iter, as_tok: pr_as, var: pr_var, open: pr_open}) is no then
            give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
        end
        set pr_init to jq_filter.parse_expr(pr_tokens, pr_iter.next + 3, pf_ctx)
        set pr_frame to jq_filter.pf_pop(pf_ctx)
        set pr_tokens to pr_frame.tokens
        set pr_i to pr_frame.i
        set pr_iter to pr_frame.iter
        set pr_as to pr_frame.as_tok
        set pr_var to pr_frame.var
        set pr_open to pr_frame.open
        if pr_init.ok is no then
            give back pr_init
        end
        set pr_semi to jq_filter.ptok(pr_tokens, pr_init.next)
        if pr_semi.kind is not "punct" or pr_semi.text is not ";" then
            give back jq_filter.perr(pr_semi.pos, "expected ';' in reduce")
        end
        if jq_filter.pf_push(pf_ctx, {tokens: pr_tokens, i: pr_i, iter: pr_iter, as_tok: pr_as, var: pr_var, open: pr_open, init: pr_init, semi: pr_semi}) is no then
            give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
        end
        set pr_update to jq_filter.parse_expr(pr_tokens, pr_init.next + 1, pf_ctx)
        set pr_frame to jq_filter.pf_pop(pf_ctx)
        set pr_tokens to pr_frame.tokens
        set pr_i to pr_frame.i
        set pr_iter to pr_frame.iter
        set pr_as to pr_frame.as_tok
        set pr_var to pr_frame.var
        set pr_open to pr_frame.open
        set pr_init to pr_frame.init
        set pr_semi to pr_frame.semi
        if pr_update.ok is no then
            give back pr_update
        end
        set pr_close to jq_filter.ptok(pr_tokens, pr_update.next)
        if pr_close.kind is not "punct" or pr_close.text is not ")" then
            give back jq_filter.perr(pr_close.pos, "expected ')' after reduce")
        end
        give back {ok: yes, ast: {kind: "reduce", iterable: pr_iter.ast, name: pr_var.text, init: pr_init.ast, update: pr_update.ast, pos: pr_as.pos}, next: pr_update.next + 1, message: "", offset: 0}
    end
    to parse_if(pif_tokens, pif_i, pf_ctx)
        import jq_filter
        if jq_filter.pf_push(pf_ctx, {tokens: pif_tokens, i: pif_i}) is no then
            give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
        end
        set pif_cond to jq_filter.parse_expr(pif_tokens, pif_i + 1, pf_ctx)
        set pif_frame to jq_filter.pf_pop(pf_ctx)
        set pif_tokens to pif_frame.tokens
        set pif_i to pif_frame.i
        if pif_cond.ok is no then
            give back pif_cond
        end
        set pif_then_tok to jq_filter.ptok(pif_tokens, pif_cond.next)
        if pif_then_tok.kind is not "ident" or pif_then_tok.text is not "then" then
            give back jq_filter.perr(pif_then_tok.pos, "expected 'then'")
        end
        if jq_filter.pf_push(pf_ctx, {tokens: pif_tokens, i: pif_i, cond: pif_cond, then_tok: pif_then_tok}) is no then
            give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
        end
        set pif_body to jq_filter.parse_expr(pif_tokens, pif_cond.next + 1, pf_ctx)
        set pif_frame to jq_filter.pf_pop(pf_ctx)
        set pif_tokens to pif_frame.tokens
        set pif_i to pif_frame.i
        set pif_cond to pif_frame.cond
        set pif_then_tok to pif_frame.then_tok
        if pif_body.ok is no then
            give back pif_body
        end
        set pif_branches to [{cond: pif_cond.ast, body: pif_body.ast}]
        set pif_at to pif_body.next
        set pif_else to {kind: "identity", pos: pif_then_tok.pos}
        set pif_go to yes
        while pif_go is yes
            set pif_tok to jq_filter.ptok(pif_tokens, pif_at)
            if pif_tok.kind is "ident" and pif_tok.text is "elif" then
                if jq_filter.pf_push(pf_ctx, {tokens: pif_tokens, i: pif_i, cond: pif_cond, body: pif_body, branches: pif_branches, at: pif_at, otherwise: pif_else, go: pif_go, then_tok: pif_then_tok}) is no then
                    give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
                end
                set pif_cond2 to jq_filter.parse_expr(pif_tokens, pif_at + 1, pf_ctx)
                set pif_frame to jq_filter.pf_pop(pf_ctx)
                set pif_tokens to pif_frame.tokens
                set pif_i to pif_frame.i
                set pif_cond to pif_frame.cond
                set pif_body to pif_frame.body
                set pif_branches to pif_frame.branches
                set pif_at to pif_frame.at
                set pif_else to pif_frame.otherwise
                set pif_go to pif_frame.go
                set pif_then_tok to pif_frame.then_tok
                if pif_cond2.ok is no then
                    give back pif_cond2
                end
                set pif_then2 to jq_filter.ptok(pif_tokens, pif_cond2.next)
                if pif_then2.kind is not "ident" or pif_then2.text is not "then" then
                    give back jq_filter.perr(pif_then2.pos, "expected 'then' after elif condition")
                end
                if jq_filter.pf_push(pf_ctx, {tokens: pif_tokens, i: pif_i, cond: pif_cond, body: pif_body, branches: pif_branches, at: pif_at, otherwise: pif_else, go: pif_go, then_tok: pif_then_tok}) is no then
                    give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
                end
                set pif_body2 to jq_filter.parse_expr(pif_tokens, pif_cond2.next + 1, pf_ctx)
                set pif_frame to jq_filter.pf_pop(pf_ctx)
                set pif_tokens to pif_frame.tokens
                set pif_i to pif_frame.i
                set pif_cond to pif_frame.cond
                set pif_body to pif_frame.body
                set pif_branches to pif_frame.branches
                set pif_at to pif_frame.at
                set pif_else to pif_frame.otherwise
                set pif_go to pif_frame.go
                set pif_then_tok to pif_frame.then_tok
                if pif_body2.ok is no then
                    give back pif_body2
                end
                set pif_branches to push(pif_branches, {cond: pif_cond2.ast, body: pif_body2.ast})
                set pif_at to pif_body2.next
            else if pif_tok.kind is "ident" and pif_tok.text is "else" then
                if jq_filter.pf_push(pf_ctx, {tokens: pif_tokens, i: pif_i, cond: pif_cond, body: pif_body, branches: pif_branches, at: pif_at, otherwise: pif_else, go: pif_go, then_tok: pif_then_tok}) is no then
                    give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
                end
                set pif_else_res to jq_filter.parse_expr(pif_tokens, pif_at + 1, pf_ctx)
                set pif_frame to jq_filter.pf_pop(pf_ctx)
                set pif_tokens to pif_frame.tokens
                set pif_i to pif_frame.i
                set pif_cond to pif_frame.cond
                set pif_body to pif_frame.body
                set pif_branches to pif_frame.branches
                set pif_at to pif_frame.at
                set pif_else to pif_frame.otherwise
                set pif_go to pif_frame.go
                set pif_then_tok to pif_frame.then_tok
                if pif_else_res.ok is no then
                    give back pif_else_res
                end
                set pif_else to pif_else_res.ast
                set pif_at to pif_else_res.next
                set pif_go to no
            else
                set pif_go to no
            end
        end
        set pif_end to jq_filter.ptok(pif_tokens, pif_at)
        if pif_end.kind is not "ident" or pif_end.text is not "end" then
            give back jq_filter.perr(pif_end.pos, "expected 'end'")
        end
        give back {ok: yes, ast: {kind: "if", branches: pif_branches, otherwise: pif_else, pos: pif_tokens[pif_i].pos}, next: pif_at + 1, message: "", offset: 0}
    end
    to parse_try(ptr_tokens, ptr_i, pf_ctx)
        import jq_filter
        if jq_filter.pf_push(pf_ctx, {tokens: ptr_tokens, i: ptr_i}) is no then
            give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
        end
        set ptr_body to jq_filter.parse_expr(ptr_tokens, ptr_i + 1, pf_ctx)
        set ptr_frame to jq_filter.pf_pop(pf_ctx)
        set ptr_tokens to ptr_frame.tokens
        set ptr_i to ptr_frame.i
        if ptr_body.ok is no then
            give back ptr_body
        end
        set ptr_catch to jq_filter.ptok(ptr_tokens, ptr_body.next)
        if ptr_catch.kind is "ident" and ptr_catch.text is "catch" then
            if jq_filter.pf_push(pf_ctx, {tokens: ptr_tokens, i: ptr_i, body: ptr_body, catch_tok: ptr_catch}) is no then
                give back jq_filter.perr(0, "filter parser frame stack exceeds the maximum depth")
            end
            set ptr_handler to jq_filter.parse_expr(ptr_tokens, ptr_body.next + 1, pf_ctx)
            set ptr_frame to jq_filter.pf_pop(pf_ctx)
            set ptr_tokens to ptr_frame.tokens
            set ptr_i to ptr_frame.i
            set ptr_body to ptr_frame.body
            set ptr_catch to ptr_frame.catch_tok
            if ptr_handler.ok is no then
                give back ptr_handler
            end
            give back {ok: yes, ast: {kind: "try", body: ptr_body.ast, handler: ptr_handler.ast, pos: ptr_tokens[ptr_i].pos}, next: ptr_handler.next, message: "", offset: 0}
        end
        give back {ok: yes, ast: {kind: "try", body: ptr_body.ast, handler: nothing, pos: ptr_tokens[ptr_i].pos}, next: ptr_body.next, message: "", offset: 0}
    end

    export all
end
