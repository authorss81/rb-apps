module ApiAssertions
    constant MAX_REGEX_PATTERN_CHARS to 4096
    constant MAX_REGEX_INPUT_CHARS to 2097152
    constant MAX_ASSERTION_JSON_DEPTH to 64
    constant MAX_ASSERTION_JSON_NODES to 200000
    constant MAX_ASSERTION_VALUE_BYTES to 8192
    constant MAX_ASSERTION_MESSAGE_BYTES to 4096
    constant MAX_ASSERTIONS_PER_REQUEST to 512
    constant MAX_ASSERTION_REQUEST_OUTPUT_BYTES to 262144
    constant MAX_ASSERTION_PATH_CHARS to 1024
    to strip_body_bom(sbb_text)
        if is_text(sbb_text) is no then
            give back ""
        end
        if length(sbb_text) >= 1 then
            if text.slice(sbb_text, 0, 1) is "\uFEFF" then
                give back text.slice(sbb_text, 1, length(sbb_text) - 1)
            end
        end
        give back sbb_text
    end
    to normalize_operator(ao_operator)
        if ao_operator is nothing then
            give back "equals"
        end
        set ao_op to lowercase(trim(to_text(ao_operator)))
        if ao_op is "" then
            give back "equals"
        end
        if ao_op is "=" or ao_op is "==" or ao_op is "is" or ao_op is "equal" or ao_op is "equals" then
            give back "equals"
        end
        if ao_op is "!=" or ao_op is "is not" or ao_op is "not equal" or ao_op is "not equals" then
            give back "not equals"
        end
        if ao_op is "contains" or ao_op is "has" or ao_op is "includes" then
            give back "contains"
        end
        if ao_op is "not contains" or ao_op is "does not contain" or ao_op is "lacks" then
            give back "not contains"
        end
        if ao_op is "starts with" or ao_op is "starts_with" or ao_op is "prefix" then
            give back "starts with"
        end
        if ao_op is "ends with" or ao_op is "ends_with" or ao_op is "suffix" then
            give back "ends with"
        end
        if ao_op is "matches" or ao_op is "match" or ao_op is "regex" then
            give back "matches"
        end
        if ao_op is "not matches" or ao_op is "not match" or ao_op is "does not match" then
            give back "not matches"
        end
        if ao_op is "in" or ao_op is "in list" or ao_op is "one of" then
            give back "in"
        end
        if ao_op is "not in" or ao_op is "not in list" then
            give back "not in"
        end
        if ao_op is ">" or ao_op is "gt" or ao_op is "greater than" then
            give back "greater than"
        end
        if ao_op is "<" or ao_op is "lt" or ao_op is "less than" then
            give back "less than"
        end
        if ao_op is ">=" or ao_op is "gte" or ao_op is "greater or equal" or ao_op is "greater than or equal to" then
            give back "greater or equal"
        end
        if ao_op is "<=" or ao_op is "lte" or ao_op is "less or equal" or ao_op is "less than or equal to" then
            give back "less or equal"
        end
        if ao_op is "length" or ao_op is "length equals" or ao_op is "has length" or ao_op is "size equals" then
            give back "length equals"
        end
        if ao_op is "length greater than" or ao_op is "length gt" then
            give back "length greater than"
        end
        if ao_op is "length less than" or ao_op is "length lt" then
            give back "length less than"
        end
        if ao_op is "length greater or equal" or ao_op is "length gte" then
            give back "length greater or equal"
        end
        if ao_op is "length less or equal" or ao_op is "length lte" then
            give back "length less or equal"
        end
        if ao_op is "empty" or ao_op is "is empty" or ao_op is "blank" then
            give back "empty"
        end
        if ao_op is "not empty" or ao_op is "is not empty" or ao_op is "present" then
            give back "not empty"
        end
        if ao_op is "exists" or ao_op is "exist" then
            give back "exists"
        end
        if ao_op is "missing" or ao_op is "absent" then
            give back "missing"
        end
        if ao_op is "type is" or ao_op is "type" or ao_op is "is type" then
            give back "type is"
        end
        if ao_op is "json equals" or ao_op is "json is" then
            give back "json equals"
        end
        if ao_op is "coerced equals" or ao_op is "loose equals" or ao_op is "equals coercing" then
            give back "coerced equals"
        end
        if ao_op is "coerced not equals" or ao_op is "loose not equals" then
            give back "coerced not equals"
        end
        give back ao_op
    end
    to path_tokens(pt_path)
        set pt_source to to_text(pt_path)
        set pt_out to []
        set pt_current to ""
        set pt_have to no
        set pt_i to 0
        while pt_i < length(pt_source)
            set pt_char to text.slice(pt_source, pt_i, 1)
            if pt_char is "." then
                if pt_have is yes then
                    set pt_clean to trim(pt_current)
                    if pt_clean is not "" then
                        append("pt_out", pt_clean)
                    end
                end
                set pt_current to ""
                set pt_have to no
                set pt_i to pt_i + 1
            else if pt_char is "[" then
                if pt_have is yes then
                    set pt_clean to trim(pt_current)
                    if pt_clean is not "" then
                        append("pt_out", pt_clean)
                    end
                end
                set pt_current to ""
                set pt_have to no
                set pt_i to pt_i + 1
                set pt_bracket to ""
                set pt_quote to ""
                while pt_i < length(pt_source)
                    set pt_inner to text.slice(pt_source, pt_i, 1)
                    if pt_quote is not "" then
                        if pt_inner is "\\" and pt_i + 1 < length(pt_source) then
                            set pt_bracket to pt_bracket + text.slice(pt_source, pt_i + 1, 1)
                            set pt_i to pt_i + 2
                        else if pt_inner is pt_quote then
                            set pt_quote to ""
                            set pt_i to pt_i + 1
                        else
                            set pt_bracket to pt_bracket + pt_inner
                            set pt_i to pt_i + 1
                        end
                    else if pt_inner is "\"" or pt_inner is "'" then
                        if trim(pt_bracket) is "" then
                            set pt_bracket to ""
                            set pt_quote to pt_inner
                        else
                            set pt_bracket to pt_bracket + pt_inner
                        end
                        set pt_i to pt_i + 1
                    else if pt_inner is "]" then
                        set pt_i to pt_i + 1
                        break
                    else
                        set pt_bracket to pt_bracket + pt_inner
                        set pt_i to pt_i + 1
                    end
                end
                set pt_clean to trim(pt_bracket)
                if pt_clean is not "" then
                    append("pt_out", pt_clean)
                end
            else if pt_char is "]" then
                if pt_have is yes then
                    set pt_clean to trim(pt_current)
                    if pt_clean is not "" then
                        append("pt_out", pt_clean)
                    end
                end
                set pt_current to ""
                set pt_have to no
                set pt_i to pt_i + 1
            else if pt_char is "\"" or pt_char is "'" then
                set pt_quote to pt_char
                set pt_i to pt_i + 1
                while pt_i < length(pt_source)
                    set pt_inner to text.slice(pt_source, pt_i, 1)
                    if pt_inner is "\\" and pt_i + 1 < length(pt_source) then
                        set pt_current to pt_current + text.slice(pt_source, pt_i + 1, 1)
                        set pt_have to yes
                        set pt_i to pt_i + 2
                    else if pt_inner is pt_quote then
                        set pt_i to pt_i + 1
                        break
                    else
                        set pt_current to pt_current + pt_inner
                        set pt_have to yes
                        set pt_i to pt_i + 1
                    end
                end
            else
                set pt_current to pt_current + pt_char
                set pt_have to yes
                set pt_i to pt_i + 1
            end
        end
        if pt_have is yes then
            set pt_clean to trim(pt_current)
            if pt_clean is not "" then
                append("pt_out", pt_clean)
            end
        end
        give back pt_out
    end
    to index_token(it_token)
        if regex.is_match(it_token, "^-?[0-9]+$") then
            try
                give back to_number(it_token)
            catch it_error
                give back nothing
            end
        end
        give back nothing
    end
    to child_value(cv_value, cv_token)
        set cv_lower to lowercase(cv_token)
        if is_record(cv_value) then
            for each cv_key in keys(cv_value)
                if cv_key is cv_token then
                    give back {ok: yes, value: collections.field(cv_value, cv_key), error: nothing}
                end
            end
            if cv_lower is "length" or cv_lower is "size" then
                give back {ok: yes, value: length(keys(cv_value)), error: nothing}
            end
            give back {ok: no, value: nothing, error: "field not found: " + cv_token}
        end
        if is_list(cv_value) then
            if cv_lower is "length" or cv_lower is "size" then
                give back {ok: yes, value: length(cv_value), error: nothing}
            end
            set cv_index to index_token(cv_token)
            if cv_index is nothing then
                give back {ok: no, value: nothing, error: "list index must be a whole number: " + cv_token}
            end
            set cv_size to length(cv_value)
            if cv_index < 0 then
                set cv_index to cv_size + cv_index
            end
            if cv_index < 0 or cv_index >= cv_size then
                give back {ok: no, value: nothing, error: "list index out of range: " + cv_token}
            end
            give back {ok: yes, value: cv_value[cv_index], error: nothing}
        end
        if is_text(cv_value) then
            if cv_lower is "length" or cv_lower is "size" then
                give back {ok: yes, value: length(cv_value), error: nothing}
            end
            give back {ok: no, value: nothing, error: "cannot read '" + cv_token + "' from text"}
        end
        give back {ok: no, value: nothing, error: "cannot read '" + cv_token + "' from " + type_of(cv_value)}
    end
    to resolve_with_cache(re_response, re_path, re_json_cache)
        import ApiRequests
        if is_record(re_response) is no then
            give back {ok: no, value: nothing, error: "response must be an object"}
        end
        set re_text to trim(to_text(re_path))
        if re_text is "" or re_text is "body" then
            give back {ok: yes, value: re_response.body, error: nothing}
        end
        if length(re_text) > MAX_ASSERTION_PATH_CHARS then
            give back {ok: no, value: nothing, error: "assertion path is too long"}
        end
        set re_tokens to path_tokens(re_text)
        if length(re_tokens) is 0 then
            give back {ok: yes, value: re_response.body, error: nothing}
        end
        set re_current to nothing
        set re_start to 0
        set re_head to lowercase(re_tokens[0])
        set re_parse to nothing
        if re_json_cache is not nothing then
            set re_parse to re_json_cache
        else
            set re_parse to ApiRequests.json_parse_safe(strip_body_bom(re_response.body), MAX_ASSERTION_JSON_DEPTH, MAX_ASSERTION_JSON_NODES)
        end
        if re_head is "json" then
            if re_parse.ok is no then
                give back {ok: no, value: nothing, error: "response body is not valid JSON: " + to_text(re_parse.error)}
            end
            set re_current to re_parse.value
            set re_start to 1
        else if re_head is "body" then
            set re_current to re_response.body
            set re_start to 1
        else
            if re_parse.ok is no then
                give back {ok: no, value: nothing, error: "response body is not valid JSON: " + to_text(re_parse.error)}
            end
            set re_current to re_parse.value
        end
        set re_i to re_start
        while re_i < length(re_tokens)
            set re_step to child_value(re_current, re_tokens[re_i])
            if re_step.ok is no then
                give back re_step
            end
            set re_current to re_step.value
            set re_i to re_i + 1
        end
        give back {ok: yes, value: re_current, error: nothing}
    end
    to resolve(re_response, re_path)
        give back resolve_with_cache(re_response, re_path, nothing)
    end
    to is_finite_value(ifv_value)
        if is_number(ifv_value) is no then
            give back no
        end
        if ifv_value is not ifv_value then
            give back no
        end
        if ifv_value - ifv_value is not 0 then
            give back no
        end
        give back yes
    end
    to numeric_decimal(nd_value)
        if is_number(nd_value) then
            if is_finite_value(nd_value) is no then
                give back nothing
            end
            set nd_dec to nothing
            try
                set nd_dec to decimal.from_number(nd_value)
            catch nd_number_error
                give back nothing
            end
            if nd_dec is nothing then
                give back nothing
            end
            give back nd_dec
        end
        if is_text(nd_value) is no then
            give back nothing
        end
        set nd_text to trim(nd_value)
        if nd_text is "" then
            give back nothing
        end
        if length(nd_text) > 4096 then
            give back nothing
        end
        if regex.is_match(nd_text, "^[+-]?[0-9]+(\\.[0-9]+)?$") is no then
            give back nothing
        end
        set nd_dec to nothing
        try
            set nd_dec to decimal.from_text(nd_text)
        catch nd_text_error
            give back nothing
        end
        give back nd_dec
    end
    to numeric_or_nothing(nn_value)
        set nn_dec to numeric_decimal(nn_value)
        if nn_dec is nothing then
            give back nothing
        end
        set nn_number to nothing
        try
            set nn_number to decimal.to_number(nn_dec)
        catch nn_error
            give back nothing
        end
        if is_finite_value(nn_number) is no then
            give back nothing
        end
        set nn_round to decimal.from_number(nn_number)
        if nn_round == nn_dec then
            give back nn_number
        end
        give back nothing
    end
    to compare_values(cv_left, cv_right)
        set cv_a to numeric_decimal(cv_left)
        set cv_b to numeric_decimal(cv_right)
        if cv_a is not nothing and cv_b is not nothing then
            if cv_a < cv_b then
                give back -1
            end
            if cv_a > cv_b then
                give back 1
            end
            give back 0
        end
        if is_text(cv_left) and is_text(cv_right) then
            set cv_left_text to lowercase(cv_left)
            set cv_right_text to lowercase(cv_right)
            if cv_left_text is cv_right_text then
                give back 0
            end
            set cv_pair to sort([cv_left_text, cv_right_text])
            if cv_pair[0] is cv_left_text then
                give back -1
            end
            give back 1
        end
        give back nothing
    end
    to length_of(lo_value)
        if is_text(lo_value) or is_list(lo_value) then
            give back length(lo_value)
        end
        if is_record(lo_value) then
            give back length(keys(lo_value))
        end
        if lo_value is nothing then
            give back 0
        end
        give back nothing
    end
    to is_empty_value(ie_value)
        if ie_value is nothing then
            give back yes
        end
        set ie_length to length_of(ie_value)
        if ie_length is nothing then
            give back no
        end
        give back ie_length is 0
    end
    to contains_value(cn_actual, cn_expected)
        if is_text(cn_actual) then
            give back contains(cn_actual, to_text(cn_expected))
        end
        if is_list(cn_actual) then
            for each cn_item in cn_actual
                if cn_item is cn_expected then
                    give back yes
                end
                if is_text(cn_item) and is_text(cn_expected) then
                    if cn_item is cn_expected then
                        give back yes
                    end
                end
            end
            give back no
        end
        if is_record(cn_actual) then
            set cn_wanted to to_text(cn_expected)
            for each cn_key in keys(cn_actual)
                if cn_key is cn_wanted then
                    give back yes
                end
            end
            give back no
        end
        give back no
    end
    to boolean_text_equals(bt_text, bt_value)
        set bt_lower to lowercase(trim(bt_text))
        if bt_value is yes then
            give back bt_lower is "true" or bt_lower is "yes"
        end
        if bt_value is no then
            give back bt_lower is "false" or bt_lower is "no"
        end
        give back bt_lower is "null" or bt_lower is "nothing"
    end
    to values_equal(ve_left, ve_right)
        if type_of(ve_left) is not type_of(ve_right) then
            give back no
        end
        if is_number(ve_left) then
            if is_finite_value(ve_left) is no or is_finite_value(ve_right) is no then
                give back no
            end
            give back ve_left is ve_right
        end
        give back ve_left is ve_right
    end
    to coerced_values_equal(ce_left, ce_right)
        if values_equal(ce_left, ce_right) is yes then
            give back yes
        end
        set ce_a to numeric_decimal(ce_left)
        set ce_b to numeric_decimal(ce_right)
        if ce_a is not nothing and ce_b is not nothing then
            give back ce_a == ce_b
        end
        if is_text(ce_left) and (ce_right is yes or ce_right is no or ce_right is nothing) then
            give back boolean_text_equals(ce_left, ce_right)
        end
        if is_text(ce_right) and (ce_left is yes or ce_left is no or ce_left is nothing) then
            give back boolean_text_equals(ce_right, ce_left)
        end
        give back no
    end
    constant MAX_REGEX_EXPANSION to 16384
    constant MAX_REGEX_REPETITIONS to 4096
    constant MAX_REGEX_AST_NODES to 2048
    constant REGEX_UNBOUNDED_FACTOR to 64
    to rxa_cap_add(ca_left, ca_right, ca_cap)
        if ca_left > ca_cap or ca_right > ca_cap then
            give back ca_cap + 1
        end
        set ca_sum to ca_left + ca_right
        if ca_sum > ca_cap then
            give back ca_cap + 1
        end
        give back ca_sum
    end
    to rxa_cap_mul(cm_left, cm_right, cm_cap)
        if cm_left <= 0 or cm_right <= 0 then
            give back 0
        end
        if cm_left > cm_cap or cm_right > cm_cap then
            give back cm_cap + 1
        end
        if cm_left > math.floor(cm_cap / cm_right) then
            give back cm_cap + 1
        end
        give back cm_left * cm_right
    end
    to rxa_is_quant_start(qc_ch)
        give back qc_ch is "*" or qc_ch is "+" or qc_ch is "?" or qc_ch is "{"
    end
    to rxa_quant_parse(qp_pattern, qp_i)
        if qp_i >= length(qp_pattern) then
            give back {ok: yes, present: no, min: 1, max: 1, index: qp_i, error: ""}
        end
        set qp_ch to text.slice(qp_pattern, qp_i, 1)
        if qp_ch is "*" then
            give back {ok: yes, present: yes, min: 0, max: -1, index: qp_i + 1, error: ""}
        end
        if qp_ch is "+" then
            give back {ok: yes, present: yes, min: 1, max: -1, index: qp_i + 1, error: ""}
        end
        if qp_ch is "?" then
            give back {ok: yes, present: yes, min: 0, max: 1, index: qp_i + 1, error: ""}
        end
        if qp_ch is not "{" then
            give back {ok: yes, present: no, min: 1, max: 1, index: qp_i, error: ""}
        end
        set qp_rest to text.slice(qp_pattern, qp_i + 1, length(qp_pattern) - qp_i - 1)
        set qp_close to text.index_of(qp_rest, "}")
        if qp_close is nothing then
            give back {ok: no, present: no, min: 1, max: 1, index: qp_i, error: "unclosed quantifier"}
        end
        set qp_body to text.slice(qp_rest, 0, qp_close)
        if regex.is_match(qp_body, "^[0-9]{1,5}(,[0-9]{0,5})?$") is no then
            give back {ok: no, present: no, min: 1, max: 1, index: qp_i, error: "invalid quantifier"}
        end
        set qp_parts to text.split(qp_body, ",")
        set qp_min to nothing
        try
            set qp_min to to_number(qp_parts[0])
        catch qp_min_error
            give back {ok: no, present: no, min: 1, max: 1, index: qp_i, error: "invalid quantifier"}
        end
        if is_number(qp_min) is no or qp_min < 0 or qp_min > 4096 then
            give back {ok: no, present: no, min: 1, max: 1, index: qp_i, error: "quantifier bound is too large"}
        end
        set qp_max to qp_min
        if length(qp_parts) is 2 then
            if qp_parts[1] is "" then
                set qp_max to -1
            else
                set qp_max to nothing
                try
                    set qp_max to to_number(qp_parts[1])
                catch qp_max_error
                    give back {ok: no, present: no, min: 1, max: 1, index: qp_i, error: "invalid quantifier"}
                end
                if is_number(qp_max) is no or qp_max < 0 or qp_max > 4096 then
                    give back {ok: no, present: no, min: 1, max: 1, index: qp_i, error: "quantifier bound is too large"}
                end
                if qp_max < qp_min then
                    give back {ok: no, present: no, min: 1, max: 1, index: qp_i, error: "invalid quantifier"}
                end
            end
        end
        give back {ok: yes, present: yes, min: qp_min, max: qp_max, index: qp_i + qp_close + 2, error: ""}
    end
    to rxa_atom_node(an_expansion, an_nodes, an_inner_quant, an_empty)
        give back {kind: "atom", expansion: an_expansion, rep_cost: 0, nodes: an_nodes, has_alt: no, inner_quant: an_inner_quant, empty: an_empty, index: 0, error: ""}
    end
    to rxa_atom_parse(ap_pattern, ap_i, ap_depth)
        set ap_size to length(ap_pattern)
        if ap_i >= ap_size then
            give back {ok: no, node: nothing, index: ap_i, error: "missing regular expression atom"}
        end
        set ap_ch to text.slice(ap_pattern, ap_i, 1)
        if ap_ch is "\\" then
            if ap_i + 1 >= ap_size then
                give back {ok: no, node: nothing, index: ap_i, error: "trailing escape"}
            end
            set ap_escaped to text.slice(ap_pattern, ap_i + 1, 1)
            if regex.is_match(ap_escaped, "^[1-9]$") then
                give back {ok: no, node: nothing, index: ap_i, error: "backreferences are not supported"}
            end
            set ap_node to rxa_atom_node(1, 1, no, no)
            give back {ok: yes, node: ap_node, index: ap_i + 2, error: ""}
        end
        if ap_ch is "[" then
            set ap_j to ap_i + 1
            set ap_closed to no
            if ap_j < ap_size then
                if text.slice(ap_pattern, ap_j, 1) is "^" then
                    set ap_j to ap_j + 1
                end
            end
            if ap_j < ap_size then
                if text.slice(ap_pattern, ap_j, 1) is "]" then
                    set ap_j to ap_j + 1
                end
            end
            while ap_j < ap_size
                set ap_c to text.slice(ap_pattern, ap_j, 1)
                if ap_c is "\\" then
                    if ap_j + 1 >= ap_size then
                        break
                    end
                    set ap_j to ap_j + 2
                else if ap_c is "]" then
                    set ap_closed to yes
                    set ap_j to ap_j + 1
                    break
                else
                    set ap_j to ap_j + 1
                end
            end
            if ap_closed is no then
                give back {ok: no, node: nothing, index: ap_i, error: "unterminated character class"}
            end
            set ap_node to rxa_atom_node(1, 1, no, no)
            give back {ok: yes, node: ap_node, index: ap_j, error: ""}
        end
        if ap_ch is "(" then
            set ap_j to ap_i + 1
            if ap_j < ap_size then
                if text.slice(ap_pattern, ap_j, 1) is "?" then
                    set ap_j to ap_j + 1
                    if ap_j >= ap_size then
                        give back {ok: no, node: nothing, index: ap_i, error: "unsupported group syntax"}
                    end
                    set ap_next to text.slice(ap_pattern, ap_j, 1)
                    if ap_next is "=" or ap_next is "!" then
                        give back {ok: no, node: nothing, index: ap_i, error: "lookaround is not supported"}
                    end
                    if ap_next is ":" then
                        set ap_j to ap_j + 1
                    else if ap_next is "<" then
                        if ap_j + 1 < ap_size then
                            if text.slice(ap_pattern, ap_j + 1, 1) is "=" or text.slice(ap_pattern, ap_j + 1, 1) is "!" then
                                give back {ok: no, node: nothing, index: ap_i, error: "lookaround is not supported"}
                            end
                        end
                        set ap_rest to text.slice(ap_pattern, ap_j + 1, ap_size - ap_j - 1)
                        set ap_close to text.index_of(ap_rest, ">")
                        if ap_close is nothing then
                            give back {ok: no, node: nothing, index: ap_i, error: "unclosed group name"}
                        end
                        set ap_j to ap_j + 1 + ap_close + 1
                    else if ap_next is "P" then
                        if ap_j + 1 >= ap_size then
                            give back {ok: no, node: nothing, index: ap_i, error: "unsupported group syntax"}
                        end
                        if text.slice(ap_pattern, ap_j + 1, 1) is not "<" then
                            give back {ok: no, node: nothing, index: ap_i, error: "unsupported group syntax"}
                        end
                        set ap_rest to text.slice(ap_pattern, ap_j + 2, ap_size - ap_j - 2)
                        set ap_close to text.index_of(ap_rest, ">")
                        if ap_close is nothing then
                            give back {ok: no, node: nothing, index: ap_i, error: "unclosed group name"}
                        end
                        set ap_j to ap_j + 2 + ap_close + 1
                    else
                        set ap_flags_done to no
                        while ap_j < ap_size and ap_flags_done is no
                            set ap_flag_ch to text.slice(ap_pattern, ap_j, 1)
                            if ap_flag_ch is ":" then
                                set ap_j to ap_j + 1
                                set ap_flags_done to yes
                            else if ap_flag_ch is ")" then
                                set ap_node to rxa_atom_node(0, 1, no, yes)
                                give back {ok: yes, node: ap_node, index: ap_j + 1, error: ""}
                            else if regex.is_match(ap_flag_ch, "^[A-Za-z-]$") then
                                set ap_j to ap_j + 1
                            else
                                give back {ok: no, node: nothing, index: ap_i, error: "unsupported group syntax"}
                            end
                        end
                        if ap_flags_done is no then
                            give back {ok: no, node: nothing, index: ap_i, error: "unsupported group syntax"}
                        end
                    end
                end
            end
            set ap_body to rxa_alt_parse(ap_pattern, ap_j, ap_depth + 1)
            if ap_body.ok is no then
                give back {ok: no, node: nothing, index: ap_i, error: ap_body.error}
            end
            if ap_body.index >= ap_size then
                give back {ok: no, node: nothing, index: ap_i, error: "unbalanced group"}
            end
            if text.slice(ap_pattern, ap_body.index, 1) is not ")" then
                give back {ok: no, node: nothing, index: ap_i, error: "unbalanced group"}
            end
            set ap_inner to no
            if ap_body.node.single_chain is yes then
                set ap_inner to yes
            end
            set ap_node to {kind: "group", expansion: ap_body.node.expansion, rep_cost: ap_body.node.rep_cost, nodes: ap_body.node.nodes + 1, has_alt: ap_body.node.has_alt, inner_quant: ap_inner, empty: ap_body.node.empty}
            give back {ok: yes, node: ap_node, index: ap_body.index + 1, error: ""}
        end
        if rxa_is_quant_start(ap_ch) is yes then
            give back {ok: no, node: nothing, index: ap_i, error: "quantifier has no target"}
        end
        set ap_node to rxa_atom_node(1, 1, no, no)
        give back {ok: yes, node: ap_node, index: ap_i + 1, error: ""}
    end
    to rxa_piece_parse(pp_pattern, pp_i, pp_depth)
        set pp_atom to rxa_atom_parse(pp_pattern, pp_i, pp_depth)
        if pp_atom.ok is no then
            give back {ok: no, node: nothing, index: pp_i, error: pp_atom.error}
        end
        set pp_quant to rxa_quant_parse(pp_pattern, pp_atom.index)
        if pp_quant.ok is no then
            give back {ok: no, node: nothing, index: pp_i, error: pp_quant.error}
        end
        if pp_quant.present is no then
            set pp_node to {kind: "piece", has_quant: no, min: 1, max: 1, child: pp_atom.node, expansion: pp_atom.node.expansion, rep_cost: pp_atom.node.rep_cost, nodes: pp_atom.node.nodes, has_alt: pp_atom.node.has_alt, inner_quant: pp_atom.node.inner_quant, empty: pp_atom.node.empty}
            give back {ok: yes, node: pp_node, index: pp_quant.index, error: ""}
        end
        if pp_quant.index < length(pp_pattern) then
            if rxa_is_quant_start(text.slice(pp_pattern, pp_quant.index, 1)) is yes then
                give back {ok: no, node: nothing, index: pp_i, error: "repeated quantifier"}
            end
        end
        if pp_atom.node.kind is "group" then
            if pp_atom.node.empty is yes then
                give back {ok: no, node: nothing, index: pp_i, error: "quantified empty group is not supported"}
            end
            if pp_atom.node.has_alt is yes then
                give back {ok: no, node: nothing, index: pp_i, error: "alternation inside quantified group is not supported"}
            end
            if pp_atom.node.inner_quant is yes then
                give back {ok: no, node: nothing, index: pp_i, error: "nested quantifier on quantified group"}
            end
        end
        set pp_factor to pp_quant.max
        set pp_rep_factor to pp_quant.max
        if pp_factor < 0 then
            set pp_factor to 1
            if pp_quant.min > 1 then
                set pp_factor to pp_quant.min
            end
            set pp_rep_factor to REGEX_UNBOUNDED_FACTOR
        end
        set pp_expansion to rxa_cap_mul(pp_atom.node.expansion, pp_factor, MAX_REGEX_EXPANSION)
        set pp_repcost to rxa_cap_add(pp_atom.node.rep_cost, pp_rep_factor, MAX_REGEX_REPETITIONS)
        set pp_node to {kind: "piece", has_quant: yes, min: pp_quant.min, max: pp_quant.max, child: pp_atom.node, expansion: pp_expansion, rep_cost: pp_repcost, nodes: pp_atom.node.nodes + 1, has_alt: pp_atom.node.has_alt, inner_quant: pp_atom.node.inner_quant, empty: no}
        give back {ok: yes, node: pp_node, index: pp_quant.index, error: ""}
    end
    to rxa_seq_parse(sp_pattern, sp_i, sp_depth)
        set sp_pieces to []
        set sp_expansion to 0
        set sp_rep to 0
        set sp_nodes to 0
        set sp_has_alt to no
        set sp_j to sp_i
        set sp_size to length(sp_pattern)
        while sp_j < sp_size
            set sp_ch to text.slice(sp_pattern, sp_j, 1)
            if sp_ch is "|" or sp_ch is ")" then
                break
            end
            set sp_piece to rxa_piece_parse(sp_pattern, sp_j, sp_depth)
            if sp_piece.ok is no then
                give back {ok: no, node: nothing, index: sp_i, error: sp_piece.error}
            end
            append("sp_pieces", sp_piece.node)
            set sp_expansion to rxa_cap_add(sp_expansion, sp_piece.node.expansion, MAX_REGEX_EXPANSION)
            set sp_rep to rxa_cap_add(sp_rep, sp_piece.node.rep_cost, MAX_REGEX_REPETITIONS)
            set sp_nodes to rxa_cap_add(sp_nodes, sp_piece.node.nodes, MAX_REGEX_AST_NODES)
            if sp_piece.node.has_alt is yes then
                set sp_has_alt to yes
            end
            set sp_j to sp_piece.index
        end
        set sp_empty to no
        if length(sp_pieces) is 0 then
            set sp_empty to yes
        end
        set sp_single_chain to no
        if length(sp_pieces) is 1 then
            if sp_pieces[0].has_quant is yes or sp_pieces[0].inner_quant is yes then
                set sp_single_chain to yes
            end
        end
        set sp_node to {kind: "seq", pieces: sp_pieces, expansion: sp_expansion, rep_cost: sp_rep, nodes: sp_nodes, has_alt: sp_has_alt, inner_quant: no, empty: sp_empty, single_chain: sp_single_chain}
        give back {ok: yes, node: sp_node, index: sp_j, error: ""}
    end
    to rxa_alt_parse(al_pattern, al_i, al_depth)
        if al_depth > 64 then
            give back {ok: no, node: nothing, index: al_i, error: "regular expression is too deeply nested"}
        end
        set al_branches to []
        set al_index to al_i
        set al_size to length(al_pattern)
        while yes
            set al_seq to rxa_seq_parse(al_pattern, al_index, al_depth)
            if al_seq.ok is no then
                give back {ok: no, node: nothing, index: al_index, error: al_seq.error}
            end
            append("al_branches", al_seq.node)
            set al_index to al_seq.index
            if al_index < al_size then
                if text.slice(al_pattern, al_index, 1) is "|" then
                    set al_index to al_index + 1
                else
                    break
                end
            else
                break
            end
        end
        set al_has_alt to no
        if length(al_branches) > 1 then
            set al_has_alt to yes
        end
        set al_expansion to 0
        set al_rep to 0
        set al_nodes to 0
        set al_all_empty to yes
        set al_single_chain to no
        for each al_branch in al_branches
            set al_expansion to rxa_cap_add(al_expansion, al_branch.expansion, MAX_REGEX_EXPANSION)
            set al_rep to rxa_cap_add(al_rep, al_branch.rep_cost, MAX_REGEX_REPETITIONS)
            set al_nodes to rxa_cap_add(al_nodes, al_branch.nodes, MAX_REGEX_AST_NODES)
            if al_branch.has_alt is yes then
                set al_has_alt to yes
            end
            if al_branch.empty is no then
                set al_all_empty to no
            end
            if al_branch.single_chain is yes then
                set al_single_chain to yes
            end
        end
        if length(al_branches) is not 1 then
            set al_single_chain to no
        end
        set al_node to {kind: "alt", branches: al_branches, expansion: al_expansion, rep_cost: al_rep, nodes: al_nodes, has_alt: al_has_alt, inner_quant: no, empty: al_all_empty, single_chain: al_single_chain}
        give back {ok: yes, node: al_node, index: al_index, error: ""}
    end
    to regex_pattern_complexity_error(rp_pattern)
        if is_text(rp_pattern) is no then
            give back "pattern must be text"
        end
        if length(rp_pattern) > MAX_REGEX_PATTERN_CHARS then
            give back "pattern is too long"
        end
        set rp_ast to rxa_alt_parse(rp_pattern, 0, 0)
        if rp_ast.ok is no then
            give back rp_ast.error
        end
        if rp_ast.index < length(rp_pattern) then
            if text.slice(rp_pattern, rp_ast.index, 1) is ")" then
                give back "unbalanced group"
            end
            give back "invalid regular expression syntax"
        end
        if rp_ast.node.expansion > MAX_REGEX_EXPANSION then
            give back "regular expression expansion budget exceeded"
        end
        if rp_ast.node.rep_cost > MAX_REGEX_REPETITIONS then
            give back "regular expression repetition budget exceeded"
        end
        if rp_ast.node.nodes > MAX_REGEX_AST_NODES then
            give back "regular expression is too complex"
        end
        give back ""
    end
    to value_in(vi_actual, vi_expected)
        if is_list(vi_expected) then
            for each vi_item in vi_expected
                if values_equal(vi_actual, vi_item) is yes then
                    give back yes
                end
            end
            give back no
        end
        if is_text(vi_expected) and is_text(vi_actual) then
            give back contains(vi_expected, vi_actual)
        end
        give back no
    end
    to type_matches(tm_actual, tm_expected)
        set tm_wanted to lowercase(trim(to_text(tm_expected)))
        if tm_wanted is "bool" or tm_wanted is "boolean" then
            set tm_wanted to "yes/no"
        end
        if tm_wanted is "null" or tm_wanted is "nil" then
            set tm_wanted to "nothing"
        end
        if tm_wanted is "object" or tm_wanted is "map" or tm_wanted is "dictionary" then
            set tm_wanted to "record"
        end
        if tm_wanted is "array" then
            set tm_wanted to "list"
        end
        if tm_wanted is "string" then
            set tm_wanted to "text"
        end
        if tm_wanted is "int" or tm_wanted is "integer" or tm_wanted is "whole" then
            if is_finite_value(tm_actual) is no then
                give back no
            end
            set tm_floor to math.floor(tm_actual)
            if is_finite_value(tm_floor) is no then
                give back no
            end
            give back tm_floor is tm_actual
        end
        if tm_wanted is "float" or tm_wanted is "decimal" or tm_wanted is "double" then
            give back is_finite_value(tm_actual)
        end
        give back type_of(tm_actual) is tm_wanted
    end
    to evaluate(ev_actual, ev_operator, ev_expected)
        import ApiRequests
        set ev_op to normalize_operator(ev_operator)
        if ev_op is "equals" then
            give back {ok: yes, passed: values_equal(ev_actual, ev_expected), error: nothing}
        end
        if ev_op is "not equals" then
            give back {ok: yes, passed: not values_equal(ev_actual, ev_expected), error: nothing}
        end
        if ev_op is "coerced equals" then
            give back {ok: yes, passed: coerced_values_equal(ev_actual, ev_expected), error: nothing}
        end
        if ev_op is "coerced not equals" then
            give back {ok: yes, passed: not coerced_values_equal(ev_actual, ev_expected), error: nothing}
        end
        if ev_op is "contains" then
            give back {ok: yes, passed: contains_value(ev_actual, ev_expected), error: nothing}
        end
        if ev_op is "not contains" then
            give back {ok: yes, passed: not contains_value(ev_actual, ev_expected), error: nothing}
        end
        if ev_op is "starts with" then
            give back {ok: yes, passed: is_text(ev_actual) and starts_with(ev_actual, to_text(ev_expected)), error: nothing}
        end
        if ev_op is "ends with" then
            give back {ok: yes, passed: is_text(ev_actual) and ends_with(ev_actual, to_text(ev_expected)), error: nothing}
        end
        if ev_op is "matches" or ev_op is "not matches" then
            set ev_regex_input to to_text(ev_actual)
            set ev_regex_pattern to to_text(ev_expected)
            if length(ev_regex_pattern) > MAX_REGEX_PATTERN_CHARS then
                give back {ok: no, passed: no, error: "invalid regular expression: pattern is too long"}
            end
            if length(ev_regex_input) > MAX_REGEX_INPUT_CHARS then
                give back {ok: no, passed: no, error: "regular expression input is too long"}
            end
            set ev_pattern_error to regex_pattern_complexity_error(ev_regex_pattern)
            if ev_pattern_error is not "" then
                give back {ok: no, passed: no, error: "invalid regular expression: " + ev_pattern_error}
            end
            set ev_matched to no
            try
                set ev_matched to regex.is_match(ev_regex_input, ev_regex_pattern)
            catch ev_regex_error
                give back {ok: no, passed: no, error: "invalid regular expression: " + to_text(ev_regex_error)}
            end
            if ev_op is "not matches" then
                give back {ok: yes, passed: not ev_matched, error: nothing}
            end
            give back {ok: yes, passed: ev_matched, error: nothing}
        end
        if ev_op is "in" then
            give back {ok: yes, passed: value_in(ev_actual, ev_expected), error: nothing}
        end
        if ev_op is "not in" then
            give back {ok: yes, passed: not value_in(ev_actual, ev_expected), error: nothing}
        end
        if ev_op is "greater than" or ev_op is "less than" or ev_op is "greater or equal" or ev_op is "less or equal" then
            set ev_order to compare_values(ev_actual, ev_expected)
            if ev_order is nothing then
                give back {ok: no, passed: no, error: "cannot compare " + type_of(ev_actual) + " with " + type_of(ev_expected)}
            end
            if ev_op is "greater than" then
                give back {ok: yes, passed: ev_order > 0, error: nothing}
            end
            if ev_op is "less than" then
                give back {ok: yes, passed: ev_order < 0, error: nothing}
            end
            if ev_op is "greater or equal" then
                give back {ok: yes, passed: ev_order >= 0, error: nothing}
            end
            give back {ok: yes, passed: ev_order <= 0, error: nothing}
        end
        if ev_op is "length equals" or ev_op is "length greater than" or ev_op is "length less than" or ev_op is "length greater or equal" or ev_op is "length less or equal" then
            set ev_length to length_of(ev_actual)
            if ev_length is nothing then
                give back {ok: no, passed: no, error: "value has no length: " + type_of(ev_actual)}
            end
            set ev_wanted to numeric_decimal(ev_expected)
            if ev_wanted is nothing then
                give back {ok: no, passed: no, error: "length assertion needs a number"}
            end
            set ev_length_dec to decimal.from_number(ev_length)
            if ev_op is "length equals" then
                give back {ok: yes, passed: ev_length_dec == ev_wanted, error: nothing}
            end
            if ev_op is "length greater than" then
                give back {ok: yes, passed: ev_length_dec > ev_wanted, error: nothing}
            end
            if ev_op is "length less than" then
                give back {ok: yes, passed: ev_length_dec < ev_wanted, error: nothing}
            end
            if ev_op is "length greater or equal" then
                give back {ok: yes, passed: ev_length_dec >= ev_wanted, error: nothing}
            end
            give back {ok: yes, passed: ev_length_dec <= ev_wanted, error: nothing}
        end
        if ev_op is "empty" then
            give back {ok: yes, passed: is_empty_value(ev_actual), error: nothing}
        end
        if ev_op is "not empty" then
            give back {ok: yes, passed: not is_empty_value(ev_actual), error: nothing}
        end
        if ev_op is "type is" then
            give back {ok: yes, passed: type_matches(ev_actual, ev_expected), error: nothing}
        end
        if ev_op is "json equals" then
            set ev_wanted_value to ev_expected
            if is_text(ev_expected) then
                set ev_expected_parsed to ApiRequests.json_parse_safe(ev_expected, MAX_ASSERTION_JSON_DEPTH, MAX_ASSERTION_JSON_NODES)
                if ev_expected_parsed.ok is no then
                    give back {ok: no, passed: no, error: "expected value is not valid JSON: " + to_text(ev_expected_parsed.error)}
                end
                set ev_wanted_value to ev_expected_parsed.value
            end
            give back {ok: yes, passed: values_equal(ev_actual, ev_wanted_value), error: nothing}
        end
        give back {ok: no, passed: no, error: "unknown operator: " + ev_op}
    end
    to truncate_bytes(tb_text, tb_limit, tb_suffix)
        if is_text(tb_text) is no then
            give back ""
        end
        if is_text(tb_suffix) is no then
            set tb_suffix to ""
        end
        if is_finite_value(tb_limit) is no then
            give back ""
        end
        set tb_limit to math.floor(tb_limit)
        if tb_limit <= 0 then
            give back ""
        end
        // A text value with at most tb_limit characters has at most tb_limit
        // UTF-8 bytes. Only byte-measure the bounded prefix, never the full body.
        if length(tb_text) <= tb_limit then
            if length(bytes.from_text(tb_text)) <= tb_limit then
                give back tb_text
            end
        end
        set tb_suffix_bytes to length(bytes.from_text(tb_suffix))
        if tb_suffix_bytes >= tb_limit then
            set tb_suffix to ""
            set tb_suffix_bytes to 0
        end
        set tb_allowed to tb_limit - tb_suffix_bytes
        set tb_max_chars to tb_allowed
        if length(tb_text) < tb_max_chars then
            set tb_max_chars to length(tb_text)
        end
        set tb_chunk to ""
        if tb_max_chars > 0 then
            set tb_chunk to text.slice(tb_text, 0, tb_max_chars)
        end
        if length(bytes.from_text(tb_chunk)) <= tb_allowed then
            give back tb_chunk + tb_suffix
        end
        // The prefix is now bounded by tb_allowed (<= limit) characters, so
        // binary search cannot repeatedly slice the original large text.
        set tb_low to 0
        set tb_high to length(tb_chunk)
        set tb_best to 0
        while tb_low <= tb_high
            set tb_mid to math.floor((tb_low + tb_high) / 2)
            if length(bytes.from_text(text.slice(tb_chunk, 0, tb_mid))) <= tb_allowed then
                set tb_best to tb_mid
                set tb_low to tb_mid + 1
            else
                set tb_high to tb_mid - 1
            end
        end
        give back text.slice(tb_chunk, 0, tb_best) + tb_suffix
    end
    to preview_append(pva_state, pva_piece)
        if pva_state.stopped is yes then
            give back pva_state
        end
        if is_text(pva_piece) is no then
            set pva_piece to to_text(pva_piece)
        end
        set pva_bytes to length(bytes.from_text(pva_piece))
        if pva_state.bytes + pva_bytes > pva_state.limit then
            // Keep only a bounded prefix of the piece that crossed the limit.
            set pva_remaining to pva_state.limit - pva_state.bytes
            if pva_remaining < 0 then
                set pva_remaining to 0
            end
            if pva_remaining > 0 then
                set pva_state.parts to push(pva_state.parts, truncate_bytes(pva_piece, pva_remaining, ""))
                set pva_state.bytes to pva_state.bytes + length(bytes.from_text(truncate_bytes(pva_piece, pva_remaining, "")))
            end
            set pva_state.stopped to yes
            give back pva_state
        end
        set pva_state.parts to push(pva_state.parts, pva_piece)
        set pva_state.bytes to pva_state.bytes + pva_bytes
        give back pva_state
    end
    to preview_text(pt_value, pt_state)
        if is_text(pt_value) is no then
            set pt_value to to_text(pt_value)
        end
        if pt_state.stopped is yes then
            give back pt_state
        end
        set pt_remaining to pt_state.limit - pt_state.bytes
        set pt_cap to pt_remaining + 1
        if pt_cap < 0 then
            set pt_cap to 0
        end
        if length(pt_value) > pt_cap then
            set pt_chunk to ""
            if pt_cap > 0 then
                set pt_chunk to text.slice(pt_value, 0, pt_cap)
            end
            set pt_state to preview_append(pt_state, json.stringify(pt_chunk))
            set pt_state.stopped to yes
            give back pt_state
        end
        give back preview_append(pt_state, json.stringify(pt_value))
    end
    to preview_value(pv_value, pv_state, pv_depth)
        if pv_state.stopped is yes then
            give back pv_state
        end
        if pv_state.nodes >= pv_state.node_cap then
            set pv_state.stopped to yes
            give back pv_state
        end
        set pv_state.nodes to pv_state.nodes + 1
        if is_text(pv_value) then
            give back preview_text(pv_value, pv_state)
        end
        if is_record(pv_value) then
            if pv_depth >= 16 then
                set pv_state.stopped to yes
                give back pv_state
            end
            set pv_state to preview_append(pv_state, "{")
            set pv_first to yes
            for each pv_key in keys(pv_value)
                if pv_state.stopped is yes then
                    break
                end
                if pv_first is no then
                    set pv_state to preview_append(pv_state, ",")
                    if pv_state.stopped is yes then
                        break
                    end
                end
                set pv_first to no
                set pv_state to preview_text(pv_key, pv_state)
                if pv_state.stopped is yes then
                    break
                end
                set pv_state to preview_append(pv_state, ":")
                if pv_state.stopped is yes then
                    break
                end
                set pv_state to preview_value(collections.field(pv_value, pv_key), pv_state, pv_depth + 1)
            end
            if pv_state.stopped is no then
                set pv_state to preview_append(pv_state, "}")
            end
            give back pv_state
        end
        if is_list(pv_value) then
            if pv_depth >= 16 then
                set pv_state.stopped to yes
                give back pv_state
            end
            set pv_state to preview_append(pv_state, "[")
            set pv_first to yes
            for each pv_item in pv_value
                if pv_state.stopped is yes then
                    break
                end
                if pv_first is no then
                    set pv_state to preview_append(pv_state, ",")
                    if pv_state.stopped is yes then
                        break
                    end
                end
                set pv_first to no
                set pv_state to preview_value(pv_item, pv_state, pv_depth + 1)
            end
            if pv_state.stopped is no then
                set pv_state to preview_append(pv_state, "]")
            end
            give back pv_state
        end
        if pv_value is yes or pv_value is no or pv_value is nothing then
            give back preview_append(pv_state, json.stringify(pv_value))
        end
        give back preview_append(pv_state, to_text(pv_value))
    end
    to bounded_json_preview(bjp_value, bjp_limit)
        if is_finite_value(bjp_limit) is no then
            give back {ok: no, text: ""}
        end
        set bjp_limit to math.floor(bjp_limit)
        if bjp_limit <= 0 then
            give back {ok: no, text: ""}
        end
        set bjp_state to {parts: [], bytes: 0, limit: bjp_limit, stopped: no, nodes: 0, node_cap: bjp_limit * 4 + 64}
        set bjp_state to preview_value(bjp_value, bjp_state, 0)
        set bjp_text to join(bjp_state.parts, "")
        if bjp_state.stopped is yes then
            give back {ok: no, text: bjp_text}
        end
        give back {ok: yes, text: bjp_text}
    end
    to bound_assertion_value(bav_value, bav_limit)
        if is_text(bav_value) then
            give back truncate_bytes(bav_value, bav_limit, "...[truncated]")
        end
        if is_record(bav_value) or is_list(bav_value) then
            if is_finite_value(bav_limit) is no then
                give back ""
            end
            set bav_preview to bounded_json_preview(bav_value, bav_limit)
            if bav_preview.ok is yes then
                give back bav_value
            end
            set bav_suffix to "...[truncated]"
            set bav_suffix_bytes to length(bytes.from_text(bav_suffix))
            set bav_limit_floor to math.floor(bav_limit)
            if bav_suffix_bytes >= bav_limit_floor then
                give back truncate_bytes(bav_preview.text, bav_limit_floor, bav_suffix)
            end
            set bav_prefix to truncate_bytes(bav_preview.text, bav_limit_floor - bav_suffix_bytes, "")
            give back bav_prefix + bav_suffix
        end
        give back bav_value
    end
    to display_value_limited(dvl_value, dvl_limit)
        if is_text(dvl_value) then
            if length(dvl_value) > dvl_limit then
                set dvl_chunk to text.slice(dvl_value, 0, dvl_limit)
                give back truncate_bytes(json.stringify(dvl_chunk), dvl_limit, "...[truncated]")
            end
            give back truncate_bytes(json.stringify(dvl_value), dvl_limit, "...[truncated]")
        end
        if is_record(dvl_value) or is_list(dvl_value) or dvl_value is yes or dvl_value is no or dvl_value is nothing then
            set dvl_preview to bounded_json_preview(dvl_value, dvl_limit)
            give back truncate_bytes(dvl_preview.text, dvl_limit, "...[truncated]")
        end
        give back truncate_bytes(to_text(dvl_value), dvl_limit, "...[truncated]")
    end
    to display_value(dv_value)
        if is_text(dv_value) then
            give back json.stringify(dv_value)
        end
        if is_record(dv_value) or is_list(dv_value) or dv_value is yes or dv_value is no or dv_value is nothing then
            give back json.stringify(dv_value)
        end
        give back to_text(dv_value)
    end
    to run_assertion_cached(ra_response, ra_spec, ra_json_cache)
        set ra_path to "body"
        set ra_operator to "equals"
        set ra_expected to nothing
        if is_record(ra_spec) then
            if ra_spec.path is not nothing then
                set ra_path to to_text(ra_spec.path)
            end
            if ra_spec.operator is not nothing then
                set ra_operator to normalize_operator(ra_spec.operator)
            end
            if ra_spec.value is not nothing then
                set ra_expected to ra_spec.value
            end
            if ra_spec.expected is not nothing then
                set ra_expected to ra_spec.expected
            end
        else if is_text(ra_spec) then
            set ra_expected to ra_spec
        end
        set ra_result to {path: ra_path, operator: ra_operator, expected: ra_expected, actual: nothing, passed: no, message: ""}
        set ra_resolved to resolve_with_cache(ra_response, ra_path, ra_json_cache)
        if ra_operator is "exists" then
            set ra_result.passed to ra_resolved.ok
            if ra_resolved.ok is no then
                set ra_result.message to ra_resolved.error
            end
            give back ra_result
        end
        if ra_operator is "missing" then
            set ra_result.passed to not ra_resolved.ok
            if ra_resolved.ok is yes then
                set ra_result.message to "path exists"
            end
            give back ra_result
        end
        if ra_resolved.ok is no then
            set ra_result.message to ra_resolved.error
            give back ra_result
        end
        set ra_result.actual to ra_resolved.value
        set ra_outcome to evaluate(ra_resolved.value, ra_operator, ra_expected)
        if ra_outcome.ok is no then
            set ra_result.message to ra_outcome.error
            give back ra_result
        end
        set ra_result.passed to ra_outcome.passed
        if ra_outcome.passed is no then
            set ra_result.message to "expected " + display_value_limited(ra_expected, 2048) + " but got " + display_value_limited(ra_resolved.value, 2048)
        end
        give back ra_result
    end
    to run_assertion(ra_response, ra_spec)
        give back run_assertion_cached(ra_response, ra_spec, nothing)
    end
    to aa_record_get(record, name, fallback)
        if is_record(record) is no then
            give back fallback
        end
        for each key in keys(record)
            if key is name then
                set found to collections.field(record, key)
                if found is not nothing then
                    give back found
                end
                give back fallback
            end
        end
        give back fallback
    end
    to bound_assertion_result(bar_result)
        if is_record(bar_result) is no then
            give back bar_result
        end
        set bar_actual to bound_assertion_value(aa_record_get(bar_result, "actual", nothing), MAX_ASSERTION_VALUE_BYTES)
        set bar_expected to bound_assertion_value(aa_record_get(bar_result, "expected", nothing), MAX_ASSERTION_VALUE_BYTES)
        set bar_message to truncate_bytes(to_text(aa_record_get(bar_result, "message", "")), MAX_ASSERTION_MESSAGE_BYTES, "...[truncated]")
        set bar_path to truncate_bytes(to_text(aa_record_get(bar_result, "path", "body")), MAX_ASSERTION_PATH_CHARS, "...[truncated]")
        set bar_operator to truncate_bytes(to_text(aa_record_get(bar_result, "operator", "equals")), MAX_ASSERTION_PATH_CHARS, "...[truncated]")
        give back {path: bar_path, operator: bar_operator, expected: bar_expected, actual: bar_actual, passed: aa_record_get(bar_result, "passed", no), message: bar_message}
    end
    to assertion_result_cost(arc_result)
        if is_record(arc_result) is no then
            give back 0
        end
        set arc_bytes to 0
        set arc_text_fields to [aa_record_get(arc_result, "path", ""), aa_record_get(arc_result, "operator", ""), aa_record_get(arc_result, "message", "")]
        for each arc_field in arc_text_fields
            set arc_bytes to arc_bytes + length(bytes.from_text(to_text(arc_field)))
        end
        for each arc_field in [aa_record_get(arc_result, "actual", nothing), aa_record_get(arc_result, "expected", nothing)]
            if is_text(arc_field) then
                set arc_bytes to arc_bytes + length(bytes.from_text(arc_field))
            else if is_record(arc_field) or is_list(arc_field) then
                set arc_preview to bounded_json_preview(arc_field, MAX_ASSERTION_VALUE_BYTES)
                set arc_bytes to arc_bytes + length(bytes.from_text(arc_preview.text))
            else
                set arc_bytes to arc_bytes + 16
            end
        end
        // Account for JSON quoting/escaping and field names so the per-request
        // budget also bounds serialized output, not just raw field bytes.
        try
            set arc_serialized to json.stringify(arc_result)
            if is_text(arc_serialized) then
                if length(bytes.from_text(arc_serialized)) > arc_bytes then
                    set arc_bytes to length(bytes.from_text(arc_serialized))
                end
            end
        catch arc_stringify_error
            set arc_bytes to arc_bytes * 2
        end
        give back arc_bytes
    end
    to run_assertions(rs_response, rs_specs)
        import ApiRequests
        set rs_results to []
        if rs_specs is nothing then
            give back rs_results
        end
        if is_list(rs_specs) is no then
            give back rs_results
        end
        set rs_cache to nothing
        if is_record(rs_response) then
            set rs_cache to ApiRequests.json_parse_safe(strip_body_bom(rs_response.body), MAX_ASSERTION_JSON_DEPTH, MAX_ASSERTION_JSON_NODES)
        end
        set rs_count to 0
        set rs_output_bytes to 0
        set rs_marker to {path: "body", operator: "equals", expected: nothing, actual: nothing, passed: no, message: "assertion output budget exceeded (max " + to_text(MAX_ASSERTION_REQUEST_OUTPUT_BYTES) + " bytes)"}
        set rs_marker_cost to assertion_result_cost(rs_marker)
        set rs_results_budget to MAX_ASSERTION_REQUEST_OUTPUT_BYTES - rs_marker_cost
        if rs_results_budget < 0 then
            set rs_results_budget to 0
        end
        for each rs_spec in rs_specs
            if rs_count >= MAX_ASSERTIONS_PER_REQUEST then
                append("rs_results", {path: "body", operator: "equals", expected: nothing, actual: nothing, passed: no, message: "assertion limit exceeded (max " + to_text(MAX_ASSERTIONS_PER_REQUEST) + ")"})
                break
            end
            if rs_output_bytes >= rs_results_budget then
                append("rs_results", rs_marker)
                break
            end
            set rs_bounded to bound_assertion_result(run_assertion_cached(rs_response, rs_spec, rs_cache))
            set rs_cost to assertion_result_cost(rs_bounded)
            if rs_output_bytes + rs_cost > rs_results_budget then
                append("rs_results", rs_marker)
                break
            end
            append("rs_results", rs_bounded)
            set rs_output_bytes to rs_output_bytes + rs_cost
            set rs_count to rs_count + 1
        end
        give back rs_results
    end
    to summarize(su_results)
        set su_passed to 0
        set su_failed to 0
        if is_list(su_results) is no then
            give back {total: 1, passed: 0, failed: 1}
        end
        for each su_result in su_results
            if is_record(su_result) then
                if su_result.passed is yes then
                    set su_passed to su_passed + 1
                else
                    set su_failed to su_failed + 1
                end
            else
                set su_failed to su_failed + 1
            end
        end
        give back {total: length(su_results), passed: su_passed, failed: su_failed}
    end
    to all_passed(ap_results)
        if is_list(ap_results) is no then
            give back no
        end
        for each ap_result in ap_results
            if is_record(ap_result) is no then
                give back no
            end
            if ap_result.passed is yes then
                // accept explicit pass
            else
                give back no
            end
        end
        give back yes
    end
    export all
end
