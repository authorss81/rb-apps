import jq_core

// jq filter language, evaluator and CLI for app-jq.
//
// Every function keeps its own variable prefix because Redblue locals are
// dynamically scoped: a nested call that reuses a name would otherwise
// overwrite its caller's loop counter.
module JqFilter
    constant FILTER_APP_NAME to "app-jq"
    constant FILTER_APP_VERSION to "0.1.0"
    constant FILTER_MAX_STEPS to 2000000

    // ---- Lexer ------------------------------------------------------------
    to lx_skip_space(lxw_text, lxw_i)
        set lxw_j to lxw_i
        while lxw_j < length(lxw_text)
            set lxw_ch to jq_char_at(lxw_text, lxw_j)
            if jq_is_ws_char(lxw_ch) is yes then
                set lxw_j to lxw_j + 1
            else if lxw_ch is "#" then
                while lxw_j < length(lxw_text) and jq_char_at(lxw_text, lxw_j) is not "\n"
                    set lxw_j to lxw_j + 1
                end
            else
                set lxw_j to lxw_j + 1000000000
            end
        end
        give back lxw_j
    end
    to lx_read_string(lxs_text, lxs_at)
        set lxs_scan to jq_scan_string(lxs_text, lxs_at)
        if lxs_scan.ok is no then
            set lxs_problem to jq_error_at(lxs_text, lxs_at, lxs_scan.message)
            give back {ok: no, token: nothing, next: lxs_at, message: lxs_problem.message}
        end
        set lxs_raw to text.slice(lxs_text, lxs_at, lxs_scan.next - lxs_at)
        set lxs_value to nothing
        try
            set lxs_value to json.parse(lxs_raw)
        catch error of Error lxs_problem2
            give back {ok: no, token: nothing, next: lxs_at, message: "invalid string literal: " + lxs_problem2.message}
        end
        give back {ok: yes, token: {kind: "string", text: lxs_value, raw: lxs_raw, pos: lxs_at}, next: lxs_scan.next, message: ""}
    end
    to lx_read_number(lxn_text, lxn_at)
        set lxn_scan to jq_scan_number(lxn_text, lxn_at)
        if lxn_scan.ok is no then
            set lxn_problem to jq_error_at(lxn_text, lxn_at, lxn_scan.message)
            give back {ok: no, token: nothing, next: lxn_at, message: lxn_problem.message}
        end
        set lxn_raw to text.slice(lxn_text, lxn_at, lxn_scan.next - lxn_at)
        give back {ok: yes, token: {kind: "number", text: to_number(lxn_raw), raw: lxn_raw, pos: lxn_at}, next: lxn_scan.next, message: ""}
    end
    to lx_read_ident(lxi_text, lxi_at)
        set lxi_j to lxi_at
        while jq_is_ident_char(jq_char_at(lxi_text, lxi_j)) is yes
            set lxi_j to lxi_j + 1
        end
        give back {ok: yes, token: {kind: "ident", text: text.slice(lxi_text, lxi_at, lxi_j - lxi_at), raw: text.slice(lxi_text, lxi_at, lxi_j - lxi_at), pos: lxi_at}, next: lxi_j, message: ""}
    end
    to jq_lex(lx_text)
        if not is_text(lx_text) then
            give back {ok: no, tokens: [], message: "filter must be text"}
        end
        if length(lx_text) > 65536 then
            give back {ok: no, tokens: [], message: "filter is larger than " + to_text(65536) + " characters"}
        end
        set lx_tokens to []
        set lx_i to 0
        while lx_i < length(lx_text)
            set lx_i to lx_skip_space(lx_text, lx_i)
            if lx_i < length(lx_text) then
                set lx_ch to jq_char_at(lx_text, lx_i)
                set lx_next to lx_i + 1
                if lx_ch is "\"" then
                    set lx_read to lx_read_string(lx_text, lx_i)
                    if lx_read.ok is no then
                        give back {ok: no, tokens: lx_tokens, message: lx_read.message}
                    end
                    set lx_tokens to push(lx_tokens, lx_read.token)
                    set lx_i to lx_read.next
                else if lx_ch is "$" then
                    set lx_ident to lx_read_ident(lx_text, lx_i + 1)
                    if length(lx_ident.token.text) is 0 then
                        give back {ok: no, tokens: lx_tokens, message: "expected a variable name after '$' at byte " + to_text(jq_byte_offset(lx_text, lx_i))}
                    end
                    set lx_tokens to push(lx_tokens, {kind: "var", text: lx_ident.token.text, raw: "$" + lx_ident.token.text, pos: lx_i})
                    set lx_i to lx_ident.next
                else if lx_ch is "." and jq_is_ident_start(jq_char_at(lx_text, lx_i + 1)) is yes then
                    set lx_ident to lx_read_ident(lx_text, lx_i + 1)
                    set lx_tokens to push(lx_tokens, {kind: "field", text: lx_ident.token.text, raw: "." + lx_ident.token.text, pos: lx_i})
                    set lx_i to lx_ident.next
                else if lx_ch is "." and jq_char_at(lx_text, lx_i + 1) is "." then
                    set lx_tokens to push(lx_tokens, {kind: "punct", text: "..", raw: "..", pos: lx_i})
                    set lx_i to lx_i + 2
                else if jq_is_ident_start(lx_ch) is yes then
                    set lx_ident to lx_read_ident(lx_text, lx_i)
                    set lx_tokens to push(lx_tokens, lx_ident.token)
                    set lx_i to lx_ident.next
                else if jq_is_digit_char(lx_ch) is yes then
                    set lx_num to lx_read_number(lx_text, lx_i)
                    if lx_num.ok is no then
                        give back {ok: no, tokens: lx_tokens, message: lx_num.message}
                    end
                    set lx_tokens to push(lx_tokens, lx_num.token)
                    set lx_i to lx_num.next
                else
                    set lx_two to text.slice(lx_text, lx_i, 2)
                    if lx_two is "//" or lx_two is "==" or lx_two is "!=" or lx_two is "<=" or lx_two is ">=" then
                        set lx_tokens to push(lx_tokens, {kind: "punct", text: lx_two, raw: lx_two, pos: lx_i})
                        set lx_i to lx_i + 2
                    else if text.index_of("|,.;:()[]{}?+-*/%<>", lx_ch) is not nothing then
                        set lx_tokens to push(lx_tokens, {kind: "punct", text: lx_ch, raw: lx_ch, pos: lx_i})
                        set lx_i to lx_i + 1
                    else
                        give back {ok: no, tokens: lx_tokens, message: "unexpected filter character '" + lx_ch + "' at byte " + to_text(jq_byte_offset(lx_text, lx_i))}
                    end
                end
            end
        end
        set lx_tokens to push(lx_tokens, {kind: "eof", text: "", raw: "", pos: length(lx_text)})
        give back {ok: yes, tokens: lx_tokens, message: ""}
    end

    // ---- Parser helpers ---------------------------------------------------
    to ptok(pt_tokens, pt_i)
        if pt_i < 0 or pt_i >= length(pt_tokens) then
            give back {kind: "eof", text: "", raw: "", pos: pt_i}
        end
        give back pt_tokens[pt_i]
    end
    to perr(pe_nodes, pe_at, pe_message)
        give back {ok: no, ast: nothing, next: pe_at, message: pe_message, offset: pe_at}
    end

    // ---- Expression parser ------------------------------------------------
    to jq_parse_filter(pf_text)
        set pf_lexed to jq_lex(pf_text)
        if pf_lexed.ok is no then
            give back {ok: no, ast: nothing, message: pf_lexed.message, offset: 0}
        end
        set pf_parsed to parse_expr(pf_lexed.tokens, 0)
        if pf_parsed.ok is no then
            give back pf_parsed
        end
        set pf_tok to ptok(pf_lexed.tokens, pf_parsed.next)
        if pf_tok.kind is not "eof" then
            give back perr(pf_tok.pos, "unexpected token '" + pf_tok.raw + "'")
        end
        give back {ok: yes, ast: pf_parsed.ast, message: "", offset: 0}
    end
    to parse_expr(px_tokens, px_i)
        give back parse_comma(px_tokens, px_i)
    end
    to parse_comma(pc_tokens, pc_i)
        set pc_left to parse_pipe(pc_tokens, pc_i)
        if pc_left.ok is no then
            give back pc_left
        end
        set pc_ok to yes
        while pc_ok is yes
            set pc_tok to ptok(pc_tokens, pc_left.next)
            if pc_tok.kind is "punct" and pc_tok.text is "," then
                set pc_right to parse_pipe(pc_tokens, pc_left.next + 1)
                if pc_right.ok is no then
                    give back pc_right
                end
                set pc_left to {ok: yes, ast: {kind: "comma", left: pc_left.ast, right: pc_right.ast, pos: pc_tok.pos}, next: pc_right.next, message: "", offset: 0}
            else
                set pc_ok to no
            end
        end
        give back pc_left
    end
    to parse_pipe(pp_tokens, pp_i)
        set pp_left to parse_alt(pp_tokens, pp_i)
        if pp_left.ok is no then
            give back pp_left
        end
        set pp_tok to ptok(pp_tokens, pp_left.next)
        if pp_tok.kind is "ident" and pp_tok.text is "as" then
            set pp_var to ptok(pp_tokens, pp_left.next + 1)
            if pp_var.kind is not "var" then
                give back perr(pp_var.pos, "expected a variable after 'as'")
            end
            set pp_bar to ptok(pp_tokens, pp_left.next + 2)
            if pp_bar.kind is not "punct" or pp_bar.text is not "|" then
                give back perr(pp_bar.pos, "expected '|' after 'as $variable'")
            end
            set pp_body to parse_pipe(pp_tokens, pp_left.next + 3)
            if pp_body.ok is no then
                give back pp_body
            end
            give back {ok: yes, ast: {kind: "as", left: pp_left.ast, name: pp_var.text, body: pp_body.ast, pos: pp_tok.pos}, next: pp_body.next, message: "", offset: 0}
        end
        if pp_tok.kind is "punct" and pp_tok.text is "|" then
            set pp_right to parse_pipe(pp_tokens, pp_left.next + 1)
            if pp_right.ok is no then
                give back pp_right
            end
            give back {ok: yes, ast: {kind: "pipe", left: pp_left.ast, right: pp_right.ast, pos: pp_tok.pos}, next: pp_right.next, message: "", offset: 0}
        end
        give back pp_left
    end
    to parse_alt(pa_tokens, pa_i)
        set pa_left to parse_or(pa_tokens, pa_i)
        if pa_left.ok is no then
            give back pa_left
        end
        set pa_ok to yes
        while pa_ok is yes
            set pa_tok to ptok(pa_tokens, pa_left.next)
            if pa_tok.kind is "punct" and pa_tok.text is "//" then
                set pa_right to parse_or(pa_tokens, pa_left.next + 1)
                if pa_right.ok is no then
                    give back pa_right
                end
                set pa_left to {ok: yes, ast: {kind: "binary", op: "//", left: pa_left.ast, right: pa_right.ast, pos: pa_tok.pos}, next: pa_right.next, message: "", offset: 0}
            else
                set pa_ok to no
            end
        end
        give back pa_left
    end
    to parse_or(po_tokens, po_i)
        set po_left to parse_and(po_tokens, po_i)
        if po_left.ok is no then
            give back po_left
        end
        set po_ok to yes
        while po_ok is yes
            set po_tok to ptok(po_tokens, po_left.next)
            if po_tok.kind is "ident" and po_tok.text is "or" then
                set po_right to parse_and(po_tokens, po_left.next + 1)
                if po_right.ok is no then
                    give back po_right
                end
                set po_left to {ok: yes, ast: {kind: "binary", op: "or", left: po_left.ast, right: po_right.ast, pos: po_tok.pos}, next: po_right.next, message: "", offset: 0}
            else
                set po_ok to no
            end
        end
        give back po_left
    end
    to parse_and(pd_tokens, pd_i)
        set pd_left to parse_cmp(pd_tokens, pd_i)
        if pd_left.ok is no then
            give back pd_left
        end
        set pd_ok to yes
        while pd_ok is yes
            set pd_tok to ptok(pd_tokens, pd_left.next)
            if pd_tok.kind is "ident" and pd_tok.text is "and" then
                set pd_right to parse_cmp(pd_tokens, pd_left.next + 1)
                if pd_right.ok is no then
                    give back pd_right
                end
                set pd_left to {ok: yes, ast: {kind: "binary", op: "and", left: pd_left.ast, right: pd_right.ast, pos: pd_tok.pos}, next: pd_right.next, message: "", offset: 0}
            else
                set pd_ok to no
            end
        end
        give back pd_left
    end
    to parse_cmp(pm_tokens, pm_i)
        set pm_left to parse_add(pm_tokens, pm_i)
        if pm_left.ok is no then
            give back pm_left
        end
        set pm_ok to yes
        while pm_ok is yes
            set pm_tok to ptok(pm_tokens, pm_left.next)
            if pm_tok.kind is "punct" and (pm_tok.text is "==" or pm_tok.text is "!=" or pm_tok.text is "<" or pm_tok.text is "<=" or pm_tok.text is ">" or pm_tok.text is ">=") then
                set pm_right to parse_add(pm_tokens, pm_left.next + 1)
                if pm_right.ok is no then
                    give back pm_right
                end
                set pm_left to {ok: yes, ast: {kind: "binary", op: pm_tok.text, left: pm_left.ast, right: pm_right.ast, pos: pm_tok.pos}, next: pm_right.next, message: "", offset: 0}
            else
                set pm_ok to no
            end
        end
        give back pm_left
    end
    to parse_add(pu_tokens, pu_i)
        set pu_left to parse_mul(pu_tokens, pu_i)
        if pu_left.ok is no then
            give back pu_left
        end
        set pu_ok to yes
        while pu_ok is yes
            set pu_tok to ptok(pu_tokens, pu_left.next)
            if pu_tok.kind is "punct" and (pu_tok.text is "+" or pu_tok.text is "-") then
                set pu_right to parse_mul(pu_tokens, pu_left.next + 1)
                if pu_right.ok is no then
                    give back pu_right
                end
                set pu_left to {ok: yes, ast: {kind: "binary", op: pu_tok.text, left: pu_left.ast, right: pu_right.ast, pos: pu_tok.pos}, next: pu_right.next, message: "", offset: 0}
            else
                set pu_ok to no
            end
        end
        give back pu_left
    end
    to parse_mul(pl_tokens, pl_i)
        set pl_left to parse_unary(pl_tokens, pl_i)
        if pl_left.ok is no then
            give back pl_left
        end
        set pl_ok to yes
        while pl_ok is yes
            set pl_tok to ptok(pl_tokens, pl_left.next)
            if pl_tok.kind is "punct" and (pl_tok.text is "*" or pl_tok.text is "/" or pl_tok.text is "%") then
                set pl_right to parse_unary(pl_tokens, pl_left.next + 1)
                if pl_right.ok is no then
                    give back pl_right
                end
                set pl_left to {ok: yes, ast: {kind: "binary", op: pl_tok.text, left: pl_left.ast, right: pl_right.ast, pos: pl_tok.pos}, next: pl_right.next, message: "", offset: 0}
            else
                set pl_ok to no
            end
        end
        give back pl_left
    end
    to parse_unary(pn_tokens, pn_i)
        set pn_tok to ptok(pn_tokens, pn_i)
        if pn_tok.kind is "punct" and pn_tok.text is "-" then
            set pn_child to parse_unary(pn_tokens, pn_i + 1)
            if pn_child.ok is no then
                give back pn_child
            end
            give back {ok: yes, ast: {kind: "unary", op: "-", expr: pn_child.ast, pos: pn_tok.pos}, next: pn_child.next, message: "", offset: 0}
        end
        if pn_tok.kind is "ident" and pn_tok.text is "not" then
            set pn_child2 to parse_unary(pn_tokens, pn_i + 1)
            if pn_child2.ok is no then
                give back pn_child2
            end
            give back {ok: yes, ast: {kind: "unary", op: "not", expr: pn_child2.ast, pos: pn_tok.pos}, next: pn_child2.next, message: "", offset: 0}
        end
        give back parse_postfix(pn_tokens, pn_i)
    end
    to parse_postfix(pf_tokens, pf_i)
        set pf_base to parse_primary(pf_tokens, pf_i)
        if pf_base.ok is no then
            give back pf_base
        end
        set pf_ast to pf_base.ast
        set pf_next to pf_base.next
        set pf_go to yes
        while pf_go is yes
            set pf_tok to ptok(pf_tokens, pf_next)
            if pf_tok.kind is "field" then
                set pf_ast to {kind: "field", base: pf_ast, key: pf_tok.text, pos: pf_tok.pos}
                set pf_next to pf_next + 1
            else if pf_tok.kind is "punct" and pf_tok.text is "[" then
                set pf_index to parse_bracket(pf_tokens, pf_next)
                if pf_index.ok is no then
                    give back pf_index
                end
                set pf_ast to pf_index.ast
                set pf_next to pf_index.next
            else if pf_tok.kind is "punct" and pf_tok.text is "?" then
                set pf_ast to {kind: "optional", expr: pf_ast, pos: pf_tok.pos}
                set pf_next to pf_next + 1
            else
                set pf_go to no
            end
        end
        give back {ok: yes, ast: pf_ast, next: pf_next, message: "", offset: 0}
    end
    to parse_bracket(pi_tokens, pi_i)
        set pi_after to pi_i + 1
        set pi_tok to ptok(pi_tokens, pi_after)
        if pi_tok.kind is "punct" and pi_tok.text is "]" then
            give back {ok: yes, ast: {kind: "iterate", base: nothing, pos: pi_tok.pos}, next: pi_after + 1, message: "", offset: 0}
        end
        set pi_start to nothing
        set pi_has_start to no
        if pi_tok.kind is not "punct" or pi_tok.text is not ":" then
            set pi_start_res to parse_expr(pi_tokens, pi_after)
            if pi_start_res.ok is no then
                give back pi_start_res
            end
            set pi_start to pi_start_res.ast
            set pi_has_start to yes
            set pi_after to pi_start_res.next
            set pi_tok to ptok(pi_tokens, pi_after)
        end
        if pi_tok.kind is "punct" and pi_tok.text is ":" then
            set pi_after to pi_after + 1
            set pi_end to nothing
            set pi_stop to ptok(pi_tokens, pi_after)
            if pi_stop.kind is not "punct" or pi_stop.text is not "]" then
                set pi_end_res to parse_expr(pi_tokens, pi_after)
                if pi_end_res.ok is no then
                    give back pi_end_res
                end
                set pi_end to pi_end_res.ast
                set pi_after to pi_end_res.next
            end
            set pi_close to ptok(pi_tokens, pi_after)
            if pi_close.kind is not "punct" or pi_close.text is not "]" then
                give back perr(pi_close.pos, "expected ']' after slice")
            end
            give back {ok: yes, ast: {kind: "slice", base: nothing, start: pi_start, stop: pi_end, pos: pi_close.pos}, next: pi_after + 1, message: "", offset: 0}
        end
        if pi_has_start is no then
            give back perr(pi_tok.pos, "expected an index or ']'")
        end
        set pi_close2 to ptok(pi_tokens, pi_after)
        if pi_close2.kind is not "punct" or pi_close2.text is not "]" then
            give back perr(pi_close2.pos, "expected ']' after index")
        end
        give back {ok: yes, ast: {kind: "index", base: nothing, index: pi_start, pos: pi_close2.pos}, next: pi_after + 1, message: "", offset: 0}
    end
    to parse_primary(py_tokens, py_i)
        set py_tok to ptok(py_tokens, py_i)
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
                give back {ok: yes, ast: {kind: "literal", value: 0, pos: py_tok.pos}, next: py_i + 1, message: "", offset: 0}
            end
            if py_tok.text is "reduce" then
                give back parse_reduce(py_tokens, py_i)
            end
            if py_tok.text is "if" then
                give back parse_if(py_tokens, py_i)
            end
            if py_tok.text is "try" then
                give back parse_try(py_tokens, py_i)
            end
            if py_tok.text is "then" or py_tok.text is "else" or py_tok.text is "elif" or py_tok.text is "end" or py_tok.text is "catch" or py_tok.text is "as" then
                give back perr(py_tok.pos, "unexpected keyword '" + py_tok.text + "'")
            end
            set py_next to ptok(py_tokens, py_i + 1)
            if py_next.kind is "punct" and py_next.text is "(" then
                set py_args to parse_arguments(py_tokens, py_i + 2)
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
            give back parse_array(py_tokens, py_i)
        end
        if py_tok.kind is "punct" and py_tok.text is "{" then
            give back parse_object(py_tokens, py_i)
        end
        if py_tok.kind is "punct" and py_tok.text is "(" then
            set py_inner to parse_expr(py_tokens, py_i + 1)
            if py_inner.ok is no then
                give back py_inner
            end
            set py_close to ptok(py_tokens, py_inner.next)
            if py_close.kind is not "punct" or py_close.text is not ")" then
                give back perr(py_close.pos, "expected ')'")
            end
            give back {ok: yes, ast: py_inner.ast, next: py_inner.next + 1, message: "", offset: 0}
        end
        give back perr(py_tok.pos, "unexpected token '" + py_tok.raw + "'")
    end
    to parse_arguments(pg_tokens, pg_i)
        set pg_args to []
        set pg_tok to ptok(pg_tokens, pg_i)
        if pg_tok.kind is "punct" and pg_tok.text is ")" then
            give back {ok: yes, args: [], next: pg_i + 1, message: "", offset: 0}
        end
        set pg_go to yes
        while pg_go is yes
            set pg_arg to parse_expr(pg_tokens, pg_i)
            if pg_arg.ok is no then
                give back pg_arg
            end
            set pg_args to push(pg_args, pg_arg.ast)
            set pg_i to pg_arg.next
            set pg_sep to ptok(pg_tokens, pg_i)
            if pg_sep.kind is "punct" and pg_sep.text is ";" then
                set pg_i to pg_i + 1
            else if pg_sep.kind is "punct" and pg_sep.text is ")" then
                set pg_go to no
                set pg_i to pg_i + 1
            else
                give back perr(pg_sep.pos, "expected ';' or ')' in argument list")
            end
        end
        give back {ok: yes, args: pg_args, next: pg_i, message: "", offset: 0}
    end
    to parse_array(par_tokens, par_i)
        set par_i2 to par_i + 1
        set par_tok to ptok(par_tokens, par_i2)
        if par_tok.kind is "punct" and par_tok.text is "]" then
            give back {ok: yes, ast: {kind: "array", elems: [], pos: par_tok.pos}, next: par_i2 + 1, message: "", offset: 0}
        end
        set par_elems to []
        set par_go to yes
        while par_go is yes
            set par_elem to parse_pipe(par_tokens, par_i2)
            if par_elem.ok is no then
                give back par_elem
            end
            set par_elems to push(par_elems, par_elem.ast)
            set par_i2 to par_elem.next
            set par_sep to ptok(par_tokens, par_i2)
            if par_sep.kind is "punct" and par_sep.text is "," then
                set par_i2 to par_i2 + 1
            else if par_sep.kind is "punct" and par_sep.text is "]" then
                set par_go to no
                set par_i2 to par_i2 + 1
            else
                give back perr(par_sep.pos, "expected ',' or ']' in array")
            end
        end
        give back {ok: yes, ast: {kind: "array", elems: par_elems, pos: par_i2}, next: par_i2, message: "", offset: 0}
    end
    to parse_object(pob_tokens, pob_i)
        set pob_i2 to pob_i + 1
        set pob_tok to ptok(pob_tokens, pob_i2)
        if pob_tok.kind is "punct" and pob_tok.text is "}" then
            give back {ok: yes, ast: {kind: "object", entries: [], pos: pob_tok.pos}, next: pob_i2 + 1, message: "", offset: 0}
        end
        set pob_entries to []
        set pob_go to yes
        while pob_go is yes
            set pob_key to nothing
            set pob_dynamic to no
            set pob_key_tok to ptok(pob_tokens, pob_i2)
            if pob_key_tok.kind is "string" then
                set pob_key to pob_key_tok.text
                set pob_i2 to pob_i2 + 1
            else if pob_key_tok.kind is "ident" then
                set pob_key to pob_key_tok.text
                set pob_i2 to pob_i2 + 1
            else if pob_key_tok.kind is "punct" and pob_key_tok.text is "(" then
                set pob_key_expr to parse_expr(pob_tokens, pob_i2 + 1)
                if pob_key_expr.ok is no then
                    give back pob_key_expr
                end
                set pob_key to pob_key_expr.ast
                set pob_dynamic to yes
                set pob_i2 to pob_key_expr.next
                set pob_close to ptok(pob_tokens, pob_i2)
                if pob_close.kind is not "punct" or pob_close.text is not ")" then
                    give back perr(pob_close.pos, "expected ')' after object key expression")
                end
                set pob_i2 to pob_i2 + 1
            else
                give back perr(pob_key_tok.pos, "expected an object key")
            end
            set pob_sep to ptok(pob_tokens, pob_i2)
            set pob_value to nothing
            if pob_sep.kind is "punct" and pob_sep.text is ":" then
                set pob_value_res to parse_pipe(pob_tokens, pob_i2 + 1)
                if pob_value_res.ok is no then
                    give back pob_value_res
                end
                set pob_value to pob_value_res.ast
                set pob_i2 to pob_value_res.next
            else
                if pob_dynamic is yes then
                    give back perr(pob_sep.pos, "dynamic object keys need an explicit value")
                end
                set pob_value to {kind: "field", base: {kind: "identity", pos: pob_key_tok.pos}, key: pob_key, pos: pob_key_tok.pos}
            end
            set pob_entries to push(pob_entries, {key: pob_key, value: pob_value, dynamic: pob_dynamic})
            set pob_sep2 to ptok(pob_tokens, pob_i2)
            if pob_sep2.kind is "punct" and pob_sep2.text is "," then
                set pob_i2 to pob_i2 + 1
            else if pob_sep2.kind is "punct" and pob_sep2.text is "}" then
                set pob_go to no
                set pob_i2 to pob_i2 + 1
            else
                give back perr(pob_sep2.pos, "expected ',' or '}' in object")
            end
        end
        give back {ok: yes, ast: {kind: "object", entries: pob_entries, pos: pob_i2}, next: pob_i2, message: "", offset: 0}
    end
    to parse_reduce(pr_tokens, pr_i)
        set pr_iter to parse_alt(pr_tokens, pr_i + 1)
        if pr_iter.ok is no then
            give back pr_iter
        end
        set pr_as to ptok(pr_tokens, pr_iter.next)
        if pr_as.kind is not "ident" or pr_as.text is not "as" then
            give back perr(pr_as.pos, "expected 'as' in reduce")
        end
        set pr_var to ptok(pr_tokens, pr_iter.next + 1)
        if pr_var.kind is not "var" then
            give back perr(pr_var.pos, "expected a variable in reduce")
        end
        set pr_open to ptok(pr_tokens, pr_iter.next + 2)
        if pr_open.kind is not "punct" or pr_open.text is not "(" then
            give back perr(pr_open.pos, "expected '(' after reduce variable")
        end
        set pr_init to parse_expr(pr_tokens, pr_iter.next + 3)
        if pr_init.ok is no then
            give back pr_init
        end
        set pr_semi to ptok(pr_tokens, pr_init.next)
        if pr_semi.kind is not "punct" or pr_semi.text is not ";" then
            give back perr(pr_semi.pos, "expected ';' in reduce")
        end
        set pr_update to parse_expr(pr_tokens, pr_init.next + 1)
        if pr_update.ok is no then
            give back pr_update
        end
        set pr_close to ptok(pr_tokens, pr_update.next)
        if pr_close.kind is not "punct" or pr_close.text is not ")" then
            give back perr(pr_close.pos, "expected ')' after reduce")
        end
        give back {ok: yes, ast: {kind: "reduce", iterable: pr_iter.ast, name: pr_var.text, init: pr_init.ast, update: pr_update.ast, pos: pr_as.pos}, next: pr_update.next + 1, message: "", offset: 0}
    end
    to parse_if(pif_tokens, pif_i)
        set pif_cond to parse_expr(pif_tokens, pif_i + 1)
        if pif_cond.ok is no then
            give back pif_cond
        end
        set pif_then_tok to ptok(pif_tokens, pif_cond.next)
        if pif_then_tok.kind is not "ident" or pif_then_tok.text is not "then" then
            give back perr(pif_then_tok.pos, "expected 'then'")
        end
        set pif_body to parse_expr(pif_tokens, pif_cond.next + 1)
        if pif_body.ok is no then
            give back pif_body
        end
        set pif_branches to [{cond: pif_cond.ast, body: pif_body.ast}]
        set pif_at to pif_body.next
        set pif_else to {kind: "identity", pos: pif_then_tok.pos}
        set pif_go to yes
        while pif_go is yes
            set pif_tok to ptok(pif_tokens, pif_at)
            if pif_tok.kind is "ident" and pif_tok.text is "elif" then
                set pif_cond2 to parse_expr(pif_tokens, pif_at + 1)
                if pif_cond2.ok is no then
                    give back pif_cond2
                end
                set pif_then2 to ptok(pif_tokens, pif_cond2.next)
                if pif_then2.kind is not "ident" or pif_then2.text is not "then" then
                    give back perr(pif_then2.pos, "expected 'then' after elif condition")
                end
                set pif_body2 to parse_expr(pif_tokens, pif_cond2.next + 1)
                if pif_body2.ok is no then
                    give back pif_body2
                end
                set pif_branches to push(pif_branches, {cond: pif_cond2.ast, body: pif_body2.ast})
                set pif_at to pif_body2.next
            else if pif_tok.kind is "ident" and pif_tok.text is "else" then
                set pif_else_res to parse_expr(pif_tokens, pif_at + 1)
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
        set pif_end to ptok(pif_tokens, pif_at)
        if pif_end.kind is not "ident" or pif_end.text is not "end" then
            give back perr(pif_end.pos, "expected 'end'")
        end
        give back {ok: yes, ast: {kind: "if", branches: pif_branches, otherwise: pif_else, pos: pif_tokens[pif_i].pos}, next: pif_at + 1, message: "", offset: 0}
    end
    to parse_try(ptr_tokens, ptr_i)
        set ptr_body to parse_expr(ptr_tokens, ptr_i + 1)
        if ptr_body.ok is no then
            give back ptr_body
        end
        set ptr_catch to ptok(ptr_tokens, ptr_body.next)
        if ptr_catch.kind is "ident" and ptr_catch.text is "catch" then
            set ptr_handler to parse_expr(ptr_tokens, ptr_body.next + 1)
            if ptr_handler.ok is no then
                give back ptr_handler
            end
            give back {ok: yes, ast: {kind: "try", body: ptr_body.ast, handler: ptr_handler.ast, pos: ptr_tokens[ptr_i].pos}, next: ptr_handler.next, message: "", offset: 0}
        end
        give back {ok: yes, ast: {kind: "try", body: ptr_body.ast, handler: nothing, pos: ptr_tokens[ptr_i].pos}, next: ptr_body.next, message: "", offset: 0}
    end

    export all
end
