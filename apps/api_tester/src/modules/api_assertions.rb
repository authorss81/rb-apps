module ApiAssertions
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
    to resolve(re_response, re_path)
        if is_record(re_response) is no then
            give back {ok: no, value: nothing, error: "response must be an object"}
        end
        set re_text to trim(to_text(re_path))
        if re_text is "" or re_text is "body" then
            give back {ok: yes, value: re_response.body, error: nothing}
        end
        set re_tokens to path_tokens(re_text)
        if length(re_tokens) is 0 then
            give back {ok: yes, value: re_response.body, error: nothing}
        end
        set re_current to nothing
        set re_start to 0
        set re_head to lowercase(re_tokens[0])
        if re_head is "json" then
            try
                set re_current to json.parse(strip_body_bom(re_response.body))
            catch re_json_error
                give back {ok: no, value: nothing, error: "response body is not valid JSON"}
            end
            set re_start to 1
        else if re_head is "body" then
            set re_current to re_response.body
            set re_start to 1
        else
            try
                set re_current to json.parse(strip_body_bom(re_response.body))
            catch re_json_error
                give back {ok: no, value: nothing, error: "response body is not valid JSON"}
            end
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
    to numeric_or_nothing(nn_value)
        if is_number(nn_value) then
            give back nn_value
        end
        if is_text(nn_value) is no then
            give back nothing
        end
        set nn_text to trim(nn_value)
        if nn_text is "" then
            give back nothing
        end
        try
            give back to_number(nn_text)
        catch nn_error
            give back nothing
        end
    end
    to compare_values(cv_left, cv_right)
        set cv_a to numeric_or_nothing(cv_left)
        set cv_b to numeric_or_nothing(cv_right)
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
        if ve_left is ve_right then
            give back yes
        end
        set ve_a to numeric_or_nothing(ve_left)
        set ve_b to numeric_or_nothing(ve_right)
        if ve_a is not nothing and ve_b is not nothing then
            give back ve_a is ve_b
        end
        if is_text(ve_left) and (ve_right is yes or ve_right is no or ve_right is nothing) then
            give back boolean_text_equals(ve_left, ve_right)
        end
        if is_text(ve_right) and (ve_left is yes or ve_left is no or ve_left is nothing) then
            give back boolean_text_equals(ve_right, ve_left)
        end
        give back no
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
            if is_number(tm_actual) is no then
                give back no
            end
            give back math.floor(tm_actual) is tm_actual
        end
        if tm_wanted is "float" or tm_wanted is "decimal" or tm_wanted is "double" then
            give back is_number(tm_actual)
        end
        give back type_of(tm_actual) is tm_wanted
    end
    to evaluate(ev_actual, ev_operator, ev_expected)
        set ev_op to normalize_operator(ev_operator)
        if ev_op is "equals" then
            give back {ok: yes, passed: values_equal(ev_actual, ev_expected), error: nothing}
        end
        if ev_op is "not equals" then
            give back {ok: yes, passed: not values_equal(ev_actual, ev_expected), error: nothing}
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
        if ev_op is "matches" then
            try
                give back {ok: yes, passed: regex.is_match(to_text(ev_actual), to_text(ev_expected)), error: nothing}
            catch ev_regex_error
                give back {ok: no, passed: no, error: "invalid regular expression: " + to_text(ev_regex_error)}
            end
        end
        if ev_op is "not matches" then
            try
                give back {ok: yes, passed: not regex.is_match(to_text(ev_actual), to_text(ev_expected)), error: nothing}
            catch ev_not_regex_error
                give back {ok: no, passed: no, error: "invalid regular expression: " + to_text(ev_not_regex_error)}
            end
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
            set ev_wanted to numeric_or_nothing(ev_expected)
            if ev_wanted is nothing then
                give back {ok: no, passed: no, error: "length assertion needs a number"}
            end
            if ev_op is "length equals" then
                give back {ok: yes, passed: ev_length is ev_wanted, error: nothing}
            end
            if ev_op is "length greater than" then
                give back {ok: yes, passed: ev_length > ev_wanted, error: nothing}
            end
            if ev_op is "length less than" then
                give back {ok: yes, passed: ev_length < ev_wanted, error: nothing}
            end
            if ev_op is "length greater or equal" then
                give back {ok: yes, passed: ev_length >= ev_wanted, error: nothing}
            end
            give back {ok: yes, passed: ev_length <= ev_wanted, error: nothing}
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
                try
                    set ev_wanted_value to json.parse(ev_expected)
                catch ev_parse_error
                    give back {ok: no, passed: no, error: "expected value is not valid JSON"}
                end
            end
            give back {ok: yes, passed: values_equal(ev_actual, ev_wanted_value), error: nothing}
        end
        give back {ok: no, passed: no, error: "unknown operator: " + ev_op}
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
    to run_assertion(ra_response, ra_spec)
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
        set ra_resolved to resolve(ra_response, ra_path)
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
            set ra_result.message to "expected " + display_value(ra_expected) + " but got " + display_value(ra_resolved.value)
        end
        give back ra_result
    end
    to run_assertions(rs_response, rs_specs)
        set rs_results to []
        if rs_specs is nothing then
            give back rs_results
        end
        if is_list(rs_specs) is no then
            give back rs_results
        end
        for each rs_spec in rs_specs
            append("rs_results", run_assertion(rs_response, rs_spec))
        end
        give back rs_results
    end
    to summarize(su_results)
        set su_passed to 0
        set su_failed to 0
        if is_list(su_results) is no then
            give back {total: 0, passed: 0, failed: 0}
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
            give back yes
        end
        for each ap_result in ap_results
            if is_record(ap_result) is no then
                give back no
            end
            if ap_result.passed is no then
                give back no
            end
        end
        give back yes
    end
    export all
end
