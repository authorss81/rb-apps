module Fd
    constant FD_APP_NAME to "app-fd"
    constant FD_APP_VERSION to "0.1.0"
    constant FD_MAX_WALK_DEPTH to 256
    constant FD_DEFAULT_THREADS to 1
    constant FD_MAX_WORKERS to 256
    constant FD_MAX_SAFE_INTEGER to 9007199254740991
    constant FD_MAX_GLOB_EXPANSIONS to 4096
    constant FD_MAX_GLOB_EXPANSION_BYTES to 262144
    constant FD_SPECIAL_PREFIXES to ["/dev/", "/proc/", "/sys/"]
    constant FD_DATE_LAYOUTS to ["%Y-%m-%dT%H:%M:%SZ", "%Y-%m-%dT%H:%M:%S", "%Y-%m-%d %H:%M:%S", "%Y-%m-%d"]
    constant FD_REGEX_SPECIALS to "\\.^$|()[]{}+*?"
    constant FD_HEX_DIGITS to "0123456789abcdef"

    to fd_text(value)
        if value is nothing then
            give back ""
        end
        give back to_text(value)
    end

    to fd_char(value, index)
        if index < 0 then
            give back ""
        end
        if index >= length(value) then
            give back ""
        end
        give back text.slice(value, index, 1)
    end


    to fd_normalize(value)
        give back to_text(path.normalize(to_text(value)))
    end

    to fd_resolve(value)
        give back to_text(path.resolve(to_text(value)))
    end

    to fd_join(left, right)
        give back to_text(path.join(to_text(left), to_text(right)))
    end

    to fd_basename(value)
        set fd_basename__result to path.filename(to_text(value))
        if fd_basename__result is nothing then
            give back to_text(value)
        end
        give back to_text(fd_basename__result)
    end

    to fd_parent(value)
        set fd_parent__result to path.parent(to_text(value))
        if fd_parent__result is nothing then
            give back "."
        end
        give back to_text(fd_parent__result)
    end

    to fd_stem(value)
        set fd_stem__result to path.stem(to_text(value))
        if fd_stem__result is nothing then
            give back to_text(value)
        end
        give back to_text(fd_stem__result)
    end

    to fd_extension(value)
        set fd_extension__result to path.extension(to_text(value))
        if fd_extension__result is nothing then
            give back ""
        end
        give back to_text(fd_extension__result)
    end

    to fd_without_extension(value)
        set fd_without_extension__text to to_text(value)
        set fd_without_extension__base to fd_basename(fd_without_extension__text)
        set fd_without_extension__stem to fd_stem(fd_without_extension__text)
        if fd_without_extension__stem is fd_without_extension__base then
            give back fd_without_extension__text
        end
        set fd_without_extension__parent to fd_parent(fd_without_extension__text)
        if fd_without_extension__parent is "." then
            give back fd_without_extension__stem
        end
        give back fd_join(fd_without_extension__parent, fd_without_extension__stem)
    end

    to fd_has_upper(value)
        set fd_has_upper__index to 0
        while fd_has_upper__index < length(value)
            set fd_has_upper__char to fd_char(value, fd_has_upper__index)
            if fd_has_upper__char is text.uppercase(fd_has_upper__char) and text.lowercase(fd_has_upper__char) is not fd_has_upper__char then
                give back yes
            end
            set fd_has_upper__index to fd_has_upper__index + 1
        end
        give back no
    end

    to fd_is_digit_text(value)
        if length(value) is 0 then
            give back no
        end
        set fd_is_digit_text__index to 0
        while fd_is_digit_text__index < length(value)
            if text.contains("0123456789", fd_char(value, fd_is_digit_text__index)) is no then
                give back no
            end
            set fd_is_digit_text__index to fd_is_digit_text__index + 1
        end
        give back yes
    end

    to fd_parse_uint(value)
        set fd_parse_uint__clean to text.trim(to_text(value))
        if fd_is_digit_text(fd_parse_uint__clean) is no then
            give back nothing
        end
        set fd_parse_uint__number to to_number(fd_parse_uint__clean)
        if fd_parse_uint__number > FD_MAX_SAFE_INTEGER then
            give back nothing
        end
        give back fd_parse_uint__number
    end

    to fd_without_last(values)
        set fd_without_last__result to []
        set fd_without_last__index to 0
        while fd_without_last__index < length(values) - 1
            set fd_without_last__result to push(fd_without_last__result, values[fd_without_last__index])
            set fd_without_last__index to fd_without_last__index + 1
        end
        give back fd_without_last__result
    end

    to fd_split_list(value)
        set fd_split_list__result to []
        for each fd_split_list__part in text.split(to_text(value), ",")
            set fd_split_list__clean to text.trim(fd_split_list__part)
            if fd_split_list__clean is not "" and contains(fd_split_list__result, fd_split_list__clean) is no then
                set fd_split_list__result to push(fd_split_list__result, fd_split_list__clean)
            end
        end
        give back fd_split_list__result
    end

    to fd_split_brace_list(value)
        set fd_split_brace_list__source to to_text(value)
        set fd_split_brace_list__result to []
        set fd_split_brace_list__current to ""
        set fd_split_brace_list__index to 0
        set fd_split_brace_list__depth to 0
        set fd_split_brace_list__in_class to no
        while fd_split_brace_list__index < length(fd_split_brace_list__source)
            set fd_split_brace_list__char to fd_char(fd_split_brace_list__source, fd_split_brace_list__index)
            if fd_split_brace_list__char is "\\" then
                if fd_split_brace_list__index + 1 < length(fd_split_brace_list__source) then
                    set fd_split_brace_list__current to fd_split_brace_list__current + fd_split_brace_list__char + fd_char(fd_split_brace_list__source, fd_split_brace_list__index + 1)
                    set fd_split_brace_list__index to fd_split_brace_list__index + 2
                else
                    set fd_split_brace_list__current to fd_split_brace_list__current + fd_split_brace_list__char
                    set fd_split_brace_list__index to fd_split_brace_list__index + 1
                end
            else if fd_split_brace_list__char is "[" and fd_split_brace_list__in_class is no then
                set fd_split_brace_list__in_class to yes
                set fd_split_brace_list__current to fd_split_brace_list__current + fd_split_brace_list__char
                set fd_split_brace_list__index to fd_split_brace_list__index + 1
            else if fd_split_brace_list__char is "]" and fd_split_brace_list__in_class is yes then
                set fd_split_brace_list__in_class to no
                set fd_split_brace_list__current to fd_split_brace_list__current + fd_split_brace_list__char
                set fd_split_brace_list__index to fd_split_brace_list__index + 1
            else if fd_split_brace_list__char is "{" and fd_split_brace_list__in_class is no then
                set fd_split_brace_list__depth to fd_split_brace_list__depth + 1
                set fd_split_brace_list__current to fd_split_brace_list__current + fd_split_brace_list__char
                set fd_split_brace_list__index to fd_split_brace_list__index + 1
            else if fd_split_brace_list__char is "}" and fd_split_brace_list__in_class is no then
                if fd_split_brace_list__depth > 0 then
                    set fd_split_brace_list__depth to fd_split_brace_list__depth - 1
                end
                set fd_split_brace_list__current to fd_split_brace_list__current + fd_split_brace_list__char
                set fd_split_brace_list__index to fd_split_brace_list__index + 1
            else if fd_split_brace_list__char is "," and fd_split_brace_list__depth is 0 and fd_split_brace_list__in_class is no then
                set fd_split_brace_list__clean to text.trim(fd_split_brace_list__current)
                if fd_split_brace_list__clean is not "" and contains(fd_split_brace_list__result, fd_split_brace_list__clean) is no then
                    set fd_split_brace_list__result to push(fd_split_brace_list__result, fd_split_brace_list__clean)
                end
                set fd_split_brace_list__current to ""
                set fd_split_brace_list__index to fd_split_brace_list__index + 1
            else
                set fd_split_brace_list__current to fd_split_brace_list__current + fd_split_brace_list__char
                set fd_split_brace_list__index to fd_split_brace_list__index + 1
            end
        end
        set fd_split_brace_list__clean to text.trim(fd_split_brace_list__current)
        if fd_split_brace_list__clean is not "" and contains(fd_split_brace_list__result, fd_split_brace_list__clean) is no then
            set fd_split_brace_list__result to push(fd_split_brace_list__result, fd_split_brace_list__clean)
        end
        give back fd_split_brace_list__result
    end

    to fd_append_list(current, extra)
        set fd_append_list__result to current
        for each fd_append_list__value in extra
            if contains(fd_append_list__result, fd_append_list__value) is no then
                set fd_append_list__result to push(fd_append_list__result, fd_append_list__value)
            end
        end
        give back fd_append_list__result
    end

    to fd_concat_list(current, extra)
        set fd_concat_list__result to current
        for each fd_concat_list__value in extra
            set fd_concat_list__result to push(fd_concat_list__result, fd_concat_list__value)
        end
        give back fd_concat_list__result
    end

    to fd_option(options, key, fallback)
        if is_record(options) is no then
            give back fallback
        end
        for each fd_option__key in keys(options)
            if fd_option__key is key then
                give back collections.field(options, key)
            end
        end
        give back fallback
    end

    to fd_default_options()
        give back {pattern: "", paths: [], pattern_set: no, glob: no, fixed: no, case_mode: "smart", full_path: no, hidden: no, no_ignore: no, no_ignore_vcs: no, follow: no, excludes: [], exclude_files: [], global_ignore_files: [], types: [], extensions: [], sizes: [], min_size: nothing, max_size: nothing, changed_within: nothing, changed_before: nothing, now: nothing, min_depth: 0, max_depth: nothing, exact_depth: nothing, absolute: no, print0: no, threads: FD_DEFAULT_THREADS, sort: "none", sort_desc: no, exec_mode: nothing, exec_command: [], max_results: nothing, color: no, help: no, version: no, errors: [], metadata: nothing, list_directory: nothing, runner: nothing, base: nothing, ignore_files: yes, strip_cwd: no, collect_results: yes}
    end

    to fd_add_error(options, message)
        set options.errors to push(options.errors, message)
        give back options
    end

    to fd_option_value_present(arguments, index)
        if index + 1 >= length(arguments) then
            give back no
        end
        set fd_option_value_present__next to arguments[index + 1]
        if text.starts_with(fd_option_value_present__next, "-") is yes and length(fd_option_value_present__next) > 1 and fd_is_digit_text(text.slice(fd_option_value_present__next, 1, length(fd_option_value_present__next) - 1)) is no then
            give back no
        end
        give back yes
    end

    to fd_option_value_present_signed(arguments, index)
        if index + 1 >= length(arguments) then
            give back no
        end
        set fd_option_value_present_signed__next to arguments[index + 1]
        if fd_option_value_present_signed__next is "-" then
            give back yes
        end
        if text.starts_with(fd_option_value_present_signed__next, "-") is yes and length(fd_option_value_present_signed__next) > 1 then
            if fd_is_digit_text(fd_char(fd_option_value_present_signed__next, 1)) is no then
                give back no
            end
        end
        give back yes
    end

    to fd_parse_size(value)
        set fd_parse_size__clean to text.lowercase(text.trim(to_text(value)))
        if fd_parse_size__clean is "" then
            give back nothing
        end
        set fd_parse_size__op to "eq"
        set fd_parse_size__body to fd_parse_size__clean
        if text.starts_with(fd_parse_size__body, "+") then
            set fd_parse_size__op to "ge"
            set fd_parse_size__body to text.slice(fd_parse_size__body, 1, length(fd_parse_size__body) - 1)
        else if text.starts_with(fd_parse_size__body, "-") then
            set fd_parse_size__op to "le"
            set fd_parse_size__body to text.slice(fd_parse_size__body, 1, length(fd_parse_size__body) - 1)
        end
        if fd_parse_size__body is "" then
            give back nothing
        end
        set fd_parse_size__digits to ""
        set fd_parse_size__suffix to ""
        set fd_parse_size__index to 0
        while fd_parse_size__index < length(fd_parse_size__body) and fd_is_digit_text(fd_char(fd_parse_size__body, fd_parse_size__index)) is yes
            set fd_parse_size__digits to fd_parse_size__digits + fd_char(fd_parse_size__body, fd_parse_size__index)
            set fd_parse_size__index to fd_parse_size__index + 1
        end
        if fd_parse_size__index < length(fd_parse_size__body) then
            set fd_parse_size__suffix to text.slice(fd_parse_size__body, fd_parse_size__index, length(fd_parse_size__body) - fd_parse_size__index)
        end
        if fd_parse_size__digits is "" then
            give back nothing
        end
        set fd_parse_size__value to to_number(fd_parse_size__digits)
        if fd_parse_size__value > FD_MAX_SAFE_INTEGER then
            give back nothing
        end
        if fd_parse_size__suffix is "k" or fd_parse_size__suffix is "kb" or fd_parse_size__suffix is "kib" then
            set fd_parse_size__value to fd_parse_size__value * 1024
        else if fd_parse_size__suffix is "m" or fd_parse_size__suffix is "mb" or fd_parse_size__suffix is "mib" then
            set fd_parse_size__value to fd_parse_size__value * 1048576
        else if fd_parse_size__suffix is "g" or fd_parse_size__suffix is "gb" or fd_parse_size__suffix is "gib" then
            set fd_parse_size__value to fd_parse_size__value * 1073741824
        else if fd_parse_size__suffix is "t" or fd_parse_size__suffix is "tb" or fd_parse_size__suffix is "tib" then
            set fd_parse_size__value to fd_parse_size__value * 1099511627776
        else if fd_parse_size__suffix is not "" and fd_parse_size__suffix is not "b" then
            give back nothing
        end
        if fd_parse_size__value > FD_MAX_SAFE_INTEGER then
            give back nothing
        end
        give back {op: fd_parse_size__op, value: fd_parse_size__value, raw: to_text(value)}
    end

    to fd_size_matches(size, specs)
        if length(specs) is 0 then
            give back yes
        end
        if size is nothing then
            give back no
        end
        for each fd_size_matches__spec in specs
            set fd_size_matches__value to fd_size_matches__spec.value
            if fd_size_matches__spec.op is "ge" then
                if size < fd_size_matches__value then
                    give back no
                end
            else if fd_size_matches__spec.op is "le" then
                if size > fd_size_matches__value then
                    give back no
                end
            else
                if size is not fd_size_matches__value then
                    give back no
                end
            end
        end
        give back yes
    end

    to fd_parse_time_value(value, now_seconds)
        set fd_parse_time_value__clean to text.trim(to_text(value))
        if fd_parse_time_value__clean is "" then
            give back nothing
        end
        if fd_is_digit_text(fd_parse_time_value__clean) then
            set fd_parse_time_value__number to to_number(fd_parse_time_value__clean)
            if fd_parse_time_value__number > FD_MAX_SAFE_INTEGER then
                give back nothing
            end
            give back {relative: no, seconds: fd_parse_time_value__number}
        end
        set fd_parse_time_value__last to text.lowercase(fd_char(fd_parse_time_value__clean, length(fd_parse_time_value__clean) - 1))
        set fd_parse_time_value__prefix to text.slice(fd_parse_time_value__clean, 0, length(fd_parse_time_value__clean) - 1)
        if fd_is_digit_text(fd_parse_time_value__prefix) and (fd_parse_time_value__last is "s" or fd_parse_time_value__last is "m" or fd_parse_time_value__last is "h" or fd_parse_time_value__last is "d" or fd_parse_time_value__last is "w") then
            set fd_parse_time_value__delta to to_number(fd_parse_time_value__prefix)
            if fd_parse_time_value__last is "m" then
                set fd_parse_time_value__delta to fd_parse_time_value__delta * 60
            else if fd_parse_time_value__last is "h" then
                set fd_parse_time_value__delta to fd_parse_time_value__delta * 3600
            else if fd_parse_time_value__last is "d" then
                set fd_parse_time_value__delta to fd_parse_time_value__delta * 86400
            else if fd_parse_time_value__last is "w" then
                set fd_parse_time_value__delta to fd_parse_time_value__delta * 604800
            end
            if fd_parse_time_value__delta > FD_MAX_SAFE_INTEGER then
                give back nothing
            end
            give back {relative: yes, seconds: fd_parse_time_value__delta}
        end
        for each fd_parse_time_value__layout in FD_DATE_LAYOUTS
            try
                set fd_parse_time_value__date to time.parse(fd_parse_time_value__clean, fd_parse_time_value__layout)
                set fd_parse_time_value__seconds to time.unix(fd_parse_time_value__date)
                if fd_parse_time_value__seconds > FD_MAX_SAFE_INTEGER then
                    give back nothing
                end
                give back {relative: no, seconds: fd_parse_time_value__seconds}
            catch fd_parse_time_value__problem
                set fd_parse_time_value__date to nothing
            end
        end
        give back nothing
    end

    to fd_time_matches(mtime, options)
        set fd_time_matches__within to fd_option(options, "changed_within", nothing)
        set fd_time_matches__before to fd_option(options, "changed_before", nothing)
        if fd_time_matches__within is nothing and fd_time_matches__before is nothing then
            give back yes
        end
        if mtime is nothing then
            give back no
        end
        set fd_time_matches__now to fd_option(options, "now", nothing)
        if fd_time_matches__now is nothing then
            set fd_time_matches__now to time.now().seconds
        end
        if fd_time_matches__within is not nothing then
            set fd_time_matches__limit to fd_time_matches__within.seconds
            if fd_time_matches__within.relative is yes then
                set fd_time_matches__limit to fd_time_matches__now - fd_time_matches__limit
            end
            if mtime < fd_time_matches__limit then
                give back no
            end
        end
        if fd_time_matches__before is not nothing then
            set fd_time_matches__limit to fd_time_matches__before.seconds
            if fd_time_matches__before.relative is yes then
                set fd_time_matches__limit to fd_time_matches__now - fd_time_matches__limit
            end
            if mtime > fd_time_matches__limit then
                give back no
            end
        end
        give back yes
    end

    to fd_escape_literal(value)
        set fd_escape_literal__result to ""
        set fd_escape_literal__index to 0
        while fd_escape_literal__index < length(value)
            set fd_escape_literal__char to fd_char(value, fd_escape_literal__index)
            if text.contains(FD_REGEX_SPECIALS, fd_escape_literal__char) then
                set fd_escape_literal__result to fd_escape_literal__result + "\\" + fd_escape_literal__char
            else
                set fd_escape_literal__result to fd_escape_literal__result + fd_escape_literal__char
            end
            set fd_escape_literal__index to fd_escape_literal__index + 1
        end
        give back fd_escape_literal__result
    end

    to fd_glob_class_end(pattern, start)
        set fd_glob_class_end__index to start + 1
        if fd_glob_class_end__index < length(pattern) and (fd_char(pattern, fd_glob_class_end__index) is "!" or fd_char(pattern, fd_glob_class_end__index) is "^") then
            set fd_glob_class_end__index to fd_glob_class_end__index + 1
        end
        if fd_glob_class_end__index < length(pattern) and fd_char(pattern, fd_glob_class_end__index) is "]" then
            set fd_glob_class_end__index to fd_glob_class_end__index + 1
        end
        while fd_glob_class_end__index < length(pattern)
            set fd_glob_class_end__char to fd_char(pattern, fd_glob_class_end__index)
            if fd_glob_class_end__char is "[" and fd_glob_class_end__index + 1 < length(pattern) then
                set fd_glob_class_end__marker to fd_char(pattern, fd_glob_class_end__index + 1)
                if fd_glob_class_end__marker is ":" or fd_glob_class_end__marker is "." or fd_glob_class_end__marker is "=" then
                    set fd_glob_class_end__inner to fd_glob_class_end__index + 2
                    while fd_glob_class_end__inner + 1 < length(pattern)
                        if fd_char(pattern, fd_glob_class_end__inner) is fd_glob_class_end__marker and fd_char(pattern, fd_glob_class_end__inner + 1) is "]" then
                            break
                        end
                        set fd_glob_class_end__inner to fd_glob_class_end__inner + 1
                    end
                    if fd_glob_class_end__inner + 1 < length(pattern) then
                        set fd_glob_class_end__index to fd_glob_class_end__inner + 2
                    else
                        set fd_glob_class_end__index to length(pattern)
                    end
                else
                    set fd_glob_class_end__index to fd_glob_class_end__index + 1
                end
            else if fd_glob_class_end__char is "]" then
                give back fd_glob_class_end__index
            else
                set fd_glob_class_end__index to fd_glob_class_end__index + 1
            end
        end
        give back -1
    end

    to fd_glob_brace_end(pattern, start)
        set fd_glob_brace_end__index to start
        set fd_glob_brace_end__depth to 0
        while fd_glob_brace_end__index < length(pattern)
            set fd_glob_brace_end__char to fd_char(pattern, fd_glob_brace_end__index)
            if fd_glob_brace_end__char is "\\" then
                set fd_glob_brace_end__index to fd_glob_brace_end__index + 2
            else if fd_glob_brace_end__char is "[" then
                set fd_glob_brace_end__class to fd_glob_class_end(pattern, fd_glob_brace_end__index)
                if fd_glob_brace_end__class < 0 then
                    set fd_glob_brace_end__index to fd_glob_brace_end__index + 1
                else
                    set fd_glob_brace_end__index to fd_glob_brace_end__class + 1
                end
            else if fd_glob_brace_end__char is "{" then
                set fd_glob_brace_end__depth to fd_glob_brace_end__depth + 1
                set fd_glob_brace_end__index to fd_glob_brace_end__index + 1
            else if fd_glob_brace_end__char is "}" then
                set fd_glob_brace_end__depth to fd_glob_brace_end__depth - 1
                if fd_glob_brace_end__depth is 0 then
                    give back fd_glob_brace_end__index
                end
                set fd_glob_brace_end__index to fd_glob_brace_end__index + 1
            else
                set fd_glob_brace_end__index to fd_glob_brace_end__index + 1
            end
        end
        give back -1
    end

    to fd_glob_split_braces(content)
        set fd_glob_split_braces__parts to []
        set fd_glob_split_braces__current to ""
        set fd_glob_split_braces__index to 0
        set fd_glob_split_braces__depth to 0
        while fd_glob_split_braces__index < length(content)
            set fd_glob_split_braces__char to fd_char(content, fd_glob_split_braces__index)
            if fd_glob_split_braces__char is "\\" then
                if fd_glob_split_braces__index + 1 < length(content) then
                    set fd_glob_split_braces__current to fd_glob_split_braces__current + fd_glob_split_braces__char + fd_char(content, fd_glob_split_braces__index + 1)
                    set fd_glob_split_braces__index to fd_glob_split_braces__index + 2
                else
                    set fd_glob_split_braces__current to fd_glob_split_braces__current + fd_glob_split_braces__char
                    set fd_glob_split_braces__index to fd_glob_split_braces__index + 1
                end
            else if fd_glob_split_braces__char is "[" then
                set fd_glob_split_braces__class to fd_glob_class_end(content, fd_glob_split_braces__index)
                if fd_glob_split_braces__class < 0 then
                    set fd_glob_split_braces__current to fd_glob_split_braces__current + fd_glob_split_braces__char
                    set fd_glob_split_braces__index to fd_glob_split_braces__index + 1
                else
                    set fd_glob_split_braces__current to fd_glob_split_braces__current + text.slice(content, fd_glob_split_braces__index, fd_glob_split_braces__class - fd_glob_split_braces__index + 1)
                    set fd_glob_split_braces__index to fd_glob_split_braces__class + 1
                end
            else if fd_glob_split_braces__char is "{" then
                set fd_glob_split_braces__depth to fd_glob_split_braces__depth + 1
                set fd_glob_split_braces__current to fd_glob_split_braces__current + fd_glob_split_braces__char
                set fd_glob_split_braces__index to fd_glob_split_braces__index + 1
            else if fd_glob_split_braces__char is "}" then
                set fd_glob_split_braces__depth to fd_glob_split_braces__depth - 1
                set fd_glob_split_braces__current to fd_glob_split_braces__current + fd_glob_split_braces__char
                set fd_glob_split_braces__index to fd_glob_split_braces__index + 1
            else if fd_glob_split_braces__char is "," and fd_glob_split_braces__depth is 0 then
                set fd_glob_split_braces__parts to push(fd_glob_split_braces__parts, fd_glob_split_braces__current)
                set fd_glob_split_braces__current to ""
                set fd_glob_split_braces__index to fd_glob_split_braces__index + 1
            else
                set fd_glob_split_braces__current to fd_glob_split_braces__current + fd_glob_split_braces__char
                set fd_glob_split_braces__index to fd_glob_split_braces__index + 1
            end
        end
        set fd_glob_split_braces__parts to push(fd_glob_split_braces__parts, fd_glob_split_braces__current)
        give back fd_glob_split_braces__parts
    end

    to fd_glob_first_brace(pattern)
        set fd_glob_first_brace__index to 0
        while fd_glob_first_brace__index < length(pattern)
            set fd_glob_first_brace__char to fd_char(pattern, fd_glob_first_brace__index)
            if fd_glob_first_brace__char is "\\" then
                set fd_glob_first_brace__index to fd_glob_first_brace__index + 2
            else if fd_glob_first_brace__char is "[" then
                set fd_glob_first_brace__class to fd_glob_class_end(pattern, fd_glob_first_brace__index)
                if fd_glob_first_brace__class < 0 then
                    set fd_glob_first_brace__index to fd_glob_first_brace__index + 1
                else
                    set fd_glob_first_brace__index to fd_glob_first_brace__class + 1
                end
            else if fd_glob_first_brace__char is "{" then
                set fd_glob_first_brace__end to fd_glob_brace_end(pattern, fd_glob_first_brace__index)
                if fd_glob_first_brace__end >= 0 then
                    give back {open: fd_glob_first_brace__index, close: fd_glob_first_brace__end}
                end
                set fd_glob_first_brace__index to fd_glob_first_brace__index + 1
            else
                set fd_glob_first_brace__index to fd_glob_first_brace__index + 1
            end
        end
        give back nothing
    end

    to fd_glob_expand_bounded(pattern)
        set fd_glob_expand_bounded__work to [pattern]
        set fd_glob_expand_bounded__work_index to 0
        set fd_glob_expand_bounded__expanded to []
        set fd_glob_expand_bounded__generated to 0
        set fd_glob_expand_bounded__generated_bytes to 0
        while fd_glob_expand_bounded__work_index < length(fd_glob_expand_bounded__work)
            set fd_glob_expand_bounded__current to fd_glob_expand_bounded__work[fd_glob_expand_bounded__work_index]
            set fd_glob_expand_bounded__work_index to fd_glob_expand_bounded__work_index + 1
            set fd_glob_expand_bounded__brace to fd_glob_first_brace(fd_glob_expand_bounded__current)
            if fd_glob_expand_bounded__brace is nothing then
                set fd_glob_expand_bounded__expanded to push(fd_glob_expand_bounded__expanded, fd_glob_expand_bounded__current)
            else
                set fd_glob_expand_bounded__prefix to text.slice(fd_glob_expand_bounded__current, 0, fd_glob_expand_bounded__brace.open)
                set fd_glob_expand_bounded__suffix to text.slice(fd_glob_expand_bounded__current, fd_glob_expand_bounded__brace.close + 1, length(fd_glob_expand_bounded__current) - fd_glob_expand_bounded__brace.close - 1)
                set fd_glob_expand_bounded__content to text.slice(fd_glob_expand_bounded__current, fd_glob_expand_bounded__brace.open + 1, fd_glob_expand_bounded__brace.close - fd_glob_expand_bounded__brace.open - 1)
                for each fd_glob_expand_bounded__part in fd_glob_split_braces(fd_glob_expand_bounded__content)
                    set fd_glob_expand_bounded__candidate to fd_glob_expand_bounded__prefix + fd_glob_expand_bounded__part + fd_glob_expand_bounded__suffix
                    set fd_glob_expand_bounded__generated to fd_glob_expand_bounded__generated + 1
                    if fd_glob_expand_bounded__generated > FD_MAX_GLOB_EXPANSIONS then
                        give back {ok: no, patterns: [], error: "glob expansion exceeds " + to_text(FD_MAX_GLOB_EXPANSIONS) + " alternatives"}
                    end
                    set fd_glob_expand_bounded__generated_bytes to fd_glob_expand_bounded__generated_bytes + length(fd_glob_expand_bounded__candidate)
                    if fd_glob_expand_bounded__generated_bytes > FD_MAX_GLOB_EXPANSION_BYTES then
                        give back {ok: no, patterns: [], error: "glob expansion exceeds " + to_text(FD_MAX_GLOB_EXPANSION_BYTES) + " bytes"}
                    end
                    set fd_glob_expand_bounded__work to push(fd_glob_expand_bounded__work, fd_glob_expand_bounded__candidate)
                end
            end
        end
        give back {ok: yes, patterns: fd_glob_expand_bounded__expanded, error: ""}
    end

    to fd_glob_expand(pattern)
        set fd_glob_expand__bounded to fd_glob_expand_bounded(pattern)
        if fd_glob_expand__bounded.ok is no then
            give back []
        end
        give back fd_glob_expand__bounded.patterns
    end

    to fd_glob_fragment(pattern)
        set fd_glob_fragment__result to ""
        set fd_glob_fragment__index to 0
        while fd_glob_fragment__index < length(pattern)
            set fd_glob_fragment__char to fd_char(pattern, fd_glob_fragment__index)
            if fd_glob_fragment__char is "*" then
                if fd_char(pattern, fd_glob_fragment__index + 1) is "*" then
                    set fd_glob_fragment__end to fd_glob_fragment__index
                    while fd_char(pattern, fd_glob_fragment__end) is "*"
                        set fd_glob_fragment__end to fd_glob_fragment__end + 1
                    end
                    if fd_char(pattern, fd_glob_fragment__end) is "/" then
                        set fd_glob_fragment__result to fd_glob_fragment__result + "(?:.*/)?"
                        set fd_glob_fragment__index to fd_glob_fragment__end + 1
                    else
                        set fd_glob_fragment__result to fd_glob_fragment__result + ".*"
                        set fd_glob_fragment__index to fd_glob_fragment__end
                    end
                else
                    set fd_glob_fragment__result to fd_glob_fragment__result + "[^/]*"
                    set fd_glob_fragment__index to fd_glob_fragment__index + 1
                end
            else if fd_glob_fragment__char is "?" then
                set fd_glob_fragment__result to fd_glob_fragment__result + "[^/]"
                set fd_glob_fragment__index to fd_glob_fragment__index + 1
            else if fd_glob_fragment__char is "[" then
                set fd_glob_fragment__end to fd_glob_class_end(pattern, fd_glob_fragment__index)
                if fd_glob_fragment__end < 0 then
                    set fd_glob_fragment__result to fd_glob_fragment__result + "\\["
                    set fd_glob_fragment__index to fd_glob_fragment__index + 1
                else
                    set fd_glob_fragment__content to text.slice(pattern, fd_glob_fragment__index + 1, fd_glob_fragment__end - fd_glob_fragment__index - 1)
                    if text.starts_with(fd_glob_fragment__content, "!") then
                        set fd_glob_fragment__content to "^" + text.slice(fd_glob_fragment__content, 1, length(fd_glob_fragment__content) - 1)
                    end
                    set fd_glob_fragment__result to fd_glob_fragment__result + "[" + fd_glob_fragment__content + "]"
                    set fd_glob_fragment__index to fd_glob_fragment__end + 1
                end
            else if fd_glob_fragment__char is "{" or fd_glob_fragment__char is "}" then
                set fd_glob_fragment__result to fd_glob_fragment__result + fd_escape_literal(fd_glob_fragment__char)
                set fd_glob_fragment__index to fd_glob_fragment__index + 1
            else if fd_glob_fragment__char is "\\" then
                if fd_glob_fragment__index + 1 < length(pattern) then
                    set fd_glob_fragment__result to fd_glob_fragment__result + fd_escape_literal(fd_char(pattern, fd_glob_fragment__index + 1))
                    set fd_glob_fragment__index to fd_glob_fragment__index + 2
                else
                    set fd_glob_fragment__result to fd_glob_fragment__result + "\\\\"
                    set fd_glob_fragment__index to fd_glob_fragment__index + 1
                end
            else
                set fd_glob_fragment__result to fd_glob_fragment__result + fd_escape_literal(fd_glob_fragment__char)
                set fd_glob_fragment__index to fd_glob_fragment__index + 1
            end
        end
        give back fd_glob_fragment__result
    end

    to fd_glob_regex(pattern)
        set fd_glob_regex__expanded to fd_glob_expand(pattern)
        if length(fd_glob_regex__expanded) is 1 then
            give back "^" + fd_glob_fragment(fd_glob_regex__expanded[0]) + "$"
        end
        set fd_glob_regex__group to ""
        for each fd_glob_regex__branch in fd_glob_regex__expanded
            if fd_glob_regex__group is not "" then
                set fd_glob_regex__group to fd_glob_regex__group + "|"
            end
            set fd_glob_regex__group to fd_glob_regex__group + fd_glob_fragment(fd_glob_regex__branch)
        end
        give back "^(?:" + fd_glob_regex__group + ")$"
    end

    to fd_glob_validate(pattern)
        set fd_glob_validate__text to to_text(pattern)
        set fd_glob_validate__index to 0
        while fd_glob_validate__index < length(fd_glob_validate__text)
            set fd_glob_validate__char to fd_char(fd_glob_validate__text, fd_glob_validate__index)
            if fd_glob_validate__char is "\\" then
                if fd_glob_validate__index + 1 >= length(fd_glob_validate__text) then
                    give back {ok: no, error: "trailing escape in glob"}
                end
                set fd_glob_validate__index to fd_glob_validate__index + 2
            else if fd_glob_validate__char is "[" then
                set fd_glob_validate__end to fd_glob_class_end(fd_glob_validate__text, fd_glob_validate__index)
                if fd_glob_validate__end < 0 then
                    give back {ok: no, error: "unterminated character class in glob"}
                end
                set fd_glob_validate__index to fd_glob_validate__end + 1
            else if fd_glob_validate__char is "{" then
                set fd_glob_validate__end to fd_glob_brace_end(fd_glob_validate__text, fd_glob_validate__index)
                if fd_glob_validate__end < 0 then
                    give back {ok: no, error: "unterminated brace expansion in glob"}
                end
                if fd_glob_validate__end is fd_glob_validate__index + 1 then
                    give back {ok: no, error: "empty brace expansion in glob"}
                end
                set fd_glob_validate__index to fd_glob_validate__end + 1
            else
                set fd_glob_validate__index to fd_glob_validate__index + 1
            end
        end
        set fd_glob_validate__expansion to fd_glob_expand_bounded(fd_glob_validate__text)
        if fd_glob_validate__expansion.ok is no then
            give back {ok: no, error: fd_glob_validate__expansion.error}
        end
        give back {ok: yes, error: ""}
    end

    to fd_compile_matcher(pattern, options)
        set fd_compile_matcher__pattern to to_text(pattern)
        set fd_compile_matcher__case to fd_option(options, "case_mode", "smart")
        set fd_compile_matcher__sensitive to yes
        if fd_compile_matcher__case is "ignore" then
            set fd_compile_matcher__sensitive to no
        else if fd_compile_matcher__case is "smart" then
            if fd_has_upper(fd_compile_matcher__pattern) is no then
                set fd_compile_matcher__sensitive to no
            end
        end
        if fd_option(options, "fixed", no) is yes then
            give back {ok: yes, kind: "fixed", literal: fd_compile_matcher__pattern, sensitive: fd_compile_matcher__sensitive, regex: "", error: ""}
        end
        if fd_option(options, "glob", no) is yes then
            if fd_compile_matcher__pattern is "" then
                give back {ok: yes, kind: "glob", literal: "", sensitive: fd_compile_matcher__sensitive, regex: "^.*$", error: ""}
            end
            set fd_compile_matcher__validation to fd_glob_validate(fd_compile_matcher__pattern)
            if fd_compile_matcher__validation.ok is no then
                give back {ok: no, kind: "glob", literal: "", sensitive: fd_compile_matcher__sensitive, regex: "", error: fd_compile_matcher__validation.error}
            end
            set fd_compile_matcher__glob_regex to fd_glob_regex(fd_compile_matcher__pattern)
            if fd_compile_matcher__sensitive is no then
                set fd_compile_matcher__glob_regex to "(?i)" + fd_compile_matcher__glob_regex
            end
            try
                regex.is_match("", fd_compile_matcher__glob_regex)
            catch fd_compile_matcher__problem
                give back {ok: no, kind: "glob", literal: "", sensitive: fd_compile_matcher__sensitive, regex: fd_compile_matcher__glob_regex, error: to_text(fd_compile_matcher__problem)}
            end
            give back {ok: yes, kind: "glob", literal: "", sensitive: fd_compile_matcher__sensitive, regex: fd_compile_matcher__glob_regex, error: ""}
        end
        set fd_compile_matcher__regex to fd_compile_matcher__pattern
        if fd_compile_matcher__regex is "" then
            set fd_compile_matcher__regex to ".*"
        end
        if fd_compile_matcher__sensitive is no then
            set fd_compile_matcher__regex to "(?i)" + fd_compile_matcher__regex
        end
        try
            regex.is_match("", fd_compile_matcher__regex)
        catch fd_compile_matcher__problem
            give back {ok: no, kind: "regex", literal: "", sensitive: fd_compile_matcher__sensitive, regex: fd_compile_matcher__regex, error: to_text(fd_compile_matcher__problem)}
        end
        give back {ok: yes, kind: "regex", literal: "", sensitive: fd_compile_matcher__sensitive, regex: fd_compile_matcher__regex, error: ""}
    end

    to fd_matcher_matches(matcher, candidate)
        if fd_option(matcher, "ok", yes) is no then
            give back no
        end
        set fd_matcher_matches__value to to_text(candidate)
        if matcher.kind is "fixed" then
            if matcher.sensitive is yes then
                give back text.contains(fd_matcher_matches__value, matcher.literal)
            end
            give back text.contains(text.lowercase(fd_matcher_matches__value), text.lowercase(matcher.literal))
        end
        try
            give back regex.is_match(fd_matcher_matches__value, matcher.regex)
        catch fd_matcher_matches__problem
            give back no
        end
    end

    to fd_compile_glob_matcher(pattern, sensitive)
        set fd_compile_glob_matcher__pattern to to_text(pattern)
        set fd_compile_glob_matcher__validation to fd_glob_validate(fd_compile_glob_matcher__pattern)
        if fd_compile_glob_matcher__validation.ok is no then
            give back {ok: no, kind: "glob", literal: "", sensitive: sensitive, regex: "", error: fd_compile_glob_matcher__validation.error}
        end
        set fd_compile_glob_matcher__regex to fd_glob_regex(fd_compile_glob_matcher__pattern)
        if sensitive is no then
            set fd_compile_glob_matcher__regex to "(?i)" + fd_compile_glob_matcher__regex
        end
        try
            regex.is_match("", fd_compile_glob_matcher__regex)
        catch fd_compile_glob_matcher__problem
            give back {ok: no, kind: "glob", literal: "", sensitive: sensitive, regex: "", error: to_text(fd_compile_glob_matcher__problem)}
        end
        give back {ok: yes, kind: "glob", literal: "", sensitive: sensitive, regex: fd_compile_glob_matcher__regex, error: ""}
    end

    to fd_glob_match_compiled(matcher, value)
        if fd_option(matcher, "ok", yes) is no then
            give back no
        end
        try
            give back regex.is_match(to_text(value), matcher.regex)
        catch fd_glob_match_compiled__problem
            give back no
        end
    end

    to fd_glob_match(pattern, value, sensitive)
        set fd_glob_match__matcher to fd_compile_glob_matcher(pattern, sensitive)
        give back fd_glob_match_compiled(fd_glob_match__matcher, value)
    end

    to fd_relative_from(base, full)
        set fd_relative_from__base to fd_normalize(base)
        set fd_relative_from__full to fd_normalize(full)
        if fd_relative_from__base is fd_relative_from__full then
            give back ""
        end
        if fd_relative_from__base is "." then
            give back fd_relative_from__full
        end
        if fd_relative_from__base is "/" then
            if text.starts_with(fd_relative_from__full, "/") then
                give back text.slice(fd_relative_from__full, 1, length(fd_relative_from__full) - 1)
            end
        end
        if text.starts_with(fd_relative_from__full, fd_relative_from__base + "/") then
            give back text.slice(fd_relative_from__full, length(fd_relative_from__base) + 1, length(fd_relative_from__full) - length(fd_relative_from__base) - 1)
        end
        give back fd_relative_from__full
    end

    to fd_parse_ignore(text_value, base)
        set fd_parse_ignore__rules to []
        set fd_parse_ignore__lines to text.split(to_text(text_value), "\n")
        for each fd_parse_ignore__line in fd_parse_ignore__lines
            set fd_parse_ignore__rule to text.trim(fd_parse_ignore__line)
            if text.ends_with(fd_parse_ignore__rule, "\r") then
                set fd_parse_ignore__rule to text.slice(fd_parse_ignore__rule, 0, length(fd_parse_ignore__rule) - 1)
            end
            if fd_parse_ignore__rule is not "" and text.starts_with(fd_parse_ignore__rule, "#") is no then
                set fd_parse_ignore__negate to no
                if text.starts_with(fd_parse_ignore__rule, "!") then
                    set fd_parse_ignore__negate to yes
                    set fd_parse_ignore__rule to text.slice(fd_parse_ignore__rule, 1, length(fd_parse_ignore__rule) - 1)
                end
                if text.starts_with(fd_parse_ignore__rule, "\\#") or text.starts_with(fd_parse_ignore__rule, "\\!") then
                    set fd_parse_ignore__rule to text.slice(fd_parse_ignore__rule, 1, length(fd_parse_ignore__rule) - 1)
                end
                set fd_parse_ignore__dir_only to no
                if text.ends_with(fd_parse_ignore__rule, "/") then
                    set fd_parse_ignore__dir_only to yes
                    set fd_parse_ignore__rule to text.slice(fd_parse_ignore__rule, 0, length(fd_parse_ignore__rule) - 1)
                end
                set fd_parse_ignore__anchored to no
                if text.starts_with(fd_parse_ignore__rule, "/") then
                    set fd_parse_ignore__anchored to yes
                    set fd_parse_ignore__rule to text.slice(fd_parse_ignore__rule, 1, length(fd_parse_ignore__rule) - 1)
                end
                set fd_parse_ignore__has_slash to text.contains(fd_parse_ignore__rule, "/")
                if fd_parse_ignore__rule is not "" then
                    set fd_parse_ignore__rules to push(fd_parse_ignore__rules, {pattern: fd_parse_ignore__rule, base: fd_normalize(base), negate: fd_parse_ignore__negate, dir_only: fd_parse_ignore__dir_only, anchored: fd_parse_ignore__anchored, has_slash: fd_parse_ignore__has_slash, matcher: fd_compile_glob_matcher(fd_parse_ignore__rule, yes)})
                end
            end
        end
        give back fd_parse_ignore__rules
    end

    to fd_ignore_rule_matches(rule, candidate_path, is_dir)
        set fd_ignore_rule_matches__rel to fd_relative_from(rule.base, candidate_path)
        if fd_ignore_rule_matches__rel is "" then
            give back no
        end
        set fd_ignore_rule_matches__segments to text.split(fd_ignore_rule_matches__rel, "/")
        if rule.dir_only is yes and is_dir is no then
            if length(fd_ignore_rule_matches__segments) <= 1 then
                give back no
            end
        end
        if rule.anchored is yes or rule.has_slash is yes then
            if fd_glob_match_compiled(rule.matcher, fd_ignore_rule_matches__rel) then
                give back yes
            end
            if rule.dir_only is yes then
                set fd_ignore_rule_matches__index to 1
                while fd_ignore_rule_matches__index < length(fd_ignore_rule_matches__segments)
                    set fd_ignore_rule_matches__prefix to text.join(text.slice(fd_ignore_rule_matches__segments, 0, fd_ignore_rule_matches__index), "/")
                    if fd_glob_match_compiled(rule.matcher, fd_ignore_rule_matches__prefix) then
                        give back yes
                    end
                    set fd_ignore_rule_matches__index to fd_ignore_rule_matches__index + 1
                end
            end
            give back no
        end
        set fd_ignore_rule_matches__index to 0
        while fd_ignore_rule_matches__index < length(fd_ignore_rule_matches__segments)
            set fd_ignore_rule_matches__segment to fd_ignore_rule_matches__segments[fd_ignore_rule_matches__index]
            if fd_glob_match_compiled(rule.matcher, fd_ignore_rule_matches__segment) then
                if rule.dir_only is no then
                    give back yes
                end
                if fd_ignore_rule_matches__index < length(fd_ignore_rule_matches__segments) - 1 then
                    give back yes
                end
                if is_dir is yes then
                    give back yes
                end
            end
            set fd_ignore_rule_matches__index to fd_ignore_rule_matches__index + 1
        end
        give back no
    end

    to fd_is_ignored(candidate_path, is_dir, rules)
        set fd_is_ignored__state to no
        for each fd_is_ignored__rule in rules
            if fd_ignore_rule_matches(fd_is_ignored__rule, candidate_path, is_dir) then
                if fd_is_ignored__rule.negate is yes then
                    set fd_is_ignored__state to no
                else
                    set fd_is_ignored__state to yes
                end
            end
        end
        give back fd_is_ignored__state
    end

    to fd_append_ignore_rules(current, extra)
        set fd_append_ignore_rules__result to current
        for each fd_append_ignore_rules__rule in extra
            set fd_append_ignore_rules__result to push(fd_append_ignore_rules__result, fd_append_ignore_rules__rule)
        end
        give back fd_append_ignore_rules__result
    end

    to fd_read_ignore_file(file_path)
        if fd_is_special_path(file_path) is yes then
            give back {ok: no, skipped: yes, content: "", error: ""}
        end
        if files.exists(file_path) is no then
            give back {ok: no, skipped: yes, content: "", error: ""}
        end
        if files.exists(file_path + "/") is yes then
            give back {ok: no, skipped: yes, content: "", error: ""}
        end
        if fd_path_appears_link(file_path, nothing) is yes then
            give back {ok: no, skipped: yes, content: "", error: ""}
        end
        try
            give back {ok: yes, skipped: no, content: files.read(file_path), error: ""}
        catch fd_read_ignore_file__problem
            give back {ok: no, skipped: no, content: "", error: to_text(fd_read_ignore_file__problem)}
        end
    end

    to fd_load_ignore_rules(directory, inherited, options)
        set fd_load_ignore_rules__rules to inherited
        set fd_load_ignore_rules__errors to []
        for each fd_load_ignore_rules__name in [".gitignore", ".ignore", ".fdignore"]
            set fd_load_ignore_rules__skip_vcs to no
            if fd_load_ignore_rules__name is ".gitignore" and fd_option(options, "no_ignore_vcs", no) is yes then
                set fd_load_ignore_rules__skip_vcs to yes
            end
            if fd_load_ignore_rules__skip_vcs is no then
                set fd_load_ignore_rules__path to fd_join(directory, fd_load_ignore_rules__name)
                set fd_load_ignore_rules__read to fd_read_ignore_file(fd_load_ignore_rules__path)
                if fd_load_ignore_rules__read.ok is yes then
                    set fd_load_ignore_rules__rules to fd_append_ignore_rules(fd_load_ignore_rules__rules, fd_parse_ignore(fd_load_ignore_rules__read.content, directory))
                else if fd_load_ignore_rules__read.skipped is no then
                    set fd_load_ignore_rules__errors to push(fd_load_ignore_rules__errors, {path: fd_load_ignore_rules__path, message: "cannot read ignore file: " + fd_load_ignore_rules__read.error})
                end
            end
        end
        give back {rules: fd_load_ignore_rules__rules, errors: fd_load_ignore_rules__errors}
    end

    to fd_needs_size(options)
        if length(fd_option(options, "sizes", [])) > 0 then
            give back yes
        end
        if fd_option(options, "min_size", nothing) is not nothing or fd_option(options, "max_size", nothing) is not nothing then
            give back yes
        end
        if fd_option(options, "sort", "none") is "size" then
            give back yes
        end
        for each fd_needs_size__type in fd_option(options, "types", [])
            if fd_needs_size__type is "empty" or fd_needs_size__type is "e" then
                give back yes
            end
        end
        give back no
    end

    to fd_is_special_path(value)
        set fd_is_special_path__absolute to fd_resolve(value)
        for each fd_is_special_path__prefix in FD_SPECIAL_PREFIXES
            set fd_is_special_path__bare to text.slice(fd_is_special_path__prefix, 0, length(fd_is_special_path__prefix) - 1)
            if fd_is_special_path__absolute is fd_is_special_path__bare then
                give back yes
            end
            if text.starts_with(fd_is_special_path__absolute, fd_is_special_path__prefix) is yes then
                give back yes
            end
        end
        give back no
    end

    to fd_path_appears_link(value, parent_listing)
        set fd_path_appears_link__text to to_text(value)
        set fd_path_appears_link__base_result to path.filename(fd_path_appears_link__text)
        if fd_path_appears_link__base_result is nothing then
            give back no
        end
        set fd_path_appears_link__base to to_text(fd_path_appears_link__base_result)
        if fd_path_appears_link__base is "." or fd_path_appears_link__base is ".." then
            give back no
        end
        if files.exists(fd_path_appears_link__text) is no then
            give back no
        end
        set fd_path_appears_link__parent to fd_parent(fd_path_appears_link__text)
        set fd_path_appears_link__link_list to nothing
        set fd_path_appears_link__real_list to parent_listing
        try
            set fd_path_appears_link__link_list to path.list(fd_path_appears_link__text + "/..")
            if fd_path_appears_link__real_list is nothing then
                set fd_path_appears_link__real_list to path.list(fd_path_appears_link__parent)
            end
        catch fd_path_appears_link__problem
            give back no
        end
        set fd_path_appears_link__separator to bytes.text([0])
        if text.join(fd_path_appears_link__link_list, fd_path_appears_link__separator) is text.join(fd_path_appears_link__real_list, fd_path_appears_link__separator) then
            set fd_path_appears_link__probe to fd_path_appears_link__text + "/../" + fd_path_appears_link__base
            if files.exists(fd_path_appears_link__probe) is yes then
                give back no
            end
        end
        give back yes
    end

    to fd_metadata(file_path, options)
        set fd_metadata__result to fd_metadata_base(file_path, options, nothing)
        give back fd_metadata_apply_size(file_path, fd_metadata__result, options)
    end

    to fd_metadata_base(file_path, options, parent_listing)
        set fd_metadata_base__override to fd_option(options, "metadata", nothing)
        if fd_metadata_base__override is not nothing then
            set fd_metadata_base__custom to fd_metadata_base__override(file_path)
            if fd_metadata_base__custom is not nothing then
                set fd_metadata_base__result to {path: file_path, exists: fd_option(fd_metadata_base__custom, "exists", yes), is_dir: fd_option(fd_metadata_base__custom, "is_dir", no), is_file: fd_option(fd_metadata_base__custom, "is_file", no), is_symlink: fd_option(fd_metadata_base__custom, "is_symlink", no), is_dangling: fd_option(fd_metadata_base__custom, "is_dangling", no), is_executable: fd_option(fd_metadata_base__custom, "is_executable", no), size: fd_option(fd_metadata_base__custom, "size", nothing), mtime: fd_option(fd_metadata_base__custom, "mtime", nothing), entry_count: fd_option(fd_metadata_base__custom, "entry_count", nothing), readable: fd_option(fd_metadata_base__custom, "readable", yes), error: fd_option(fd_metadata_base__custom, "error", "")}
                give back fd_metadata_base__result
            end
        end
        set fd_metadata_base__result to {path: file_path, exists: no, is_dir: no, is_file: no, is_symlink: no, is_dangling: no, is_executable: no, size: nothing, mtime: nothing, entry_count: nothing, readable: no, error: ""}
        if fd_is_special_path(file_path) is yes then
            if files.exists(file_path) is yes then
                set fd_metadata_base__result.exists to yes
            end
            set fd_metadata_base__result.readable to no
            set fd_metadata_base__result.error to "special file paths are not read"
            give back fd_metadata_base__result
        end
        if files.exists(file_path) is no then
            set fd_metadata_base__result.is_dangling to yes
            set fd_metadata_base__result.is_symlink to yes
            give back fd_metadata_base__result
        end
        set fd_metadata_base__result.exists to yes
        set fd_metadata_base__follow to fd_option(options, "follow", no)
        set fd_metadata_base__listing to nothing
        set fd_metadata_base__problem to ""
        try
            set fd_metadata_base__listing to path.list(file_path)
        catch fd_metadata_base__failure
            set fd_metadata_base__listing to nothing
            set fd_metadata_base__problem to to_text(fd_metadata_base__failure)
        end
        if fd_metadata_base__listing is not nothing then
            set fd_metadata_base__result.entry_count to length(fd_metadata_base__listing)
            set fd_metadata_base__appears_link to fd_path_appears_link(file_path, parent_listing)
            if fd_metadata_base__appears_link is yes then
                set fd_metadata_base__result.is_symlink to yes
                if fd_metadata_base__follow is no then
                    give back fd_metadata_base__result
                end
            end
            set fd_metadata_base__result.is_dir to yes
            set fd_metadata_base__result.readable to yes
            give back fd_metadata_base__result
        end
        if files.exists(file_path + "/") is yes then
            set fd_metadata_base__result.is_dir to yes
            set fd_metadata_base__result.readable to no
            if fd_metadata_base__problem is "" then
                set fd_metadata_base__problem to "no details available"
            end
            set fd_metadata_base__result.error to "permission denied or unreadable directory: " + fd_metadata_base__problem
            if fd_path_appears_link(file_path, parent_listing) is yes then
                set fd_metadata_base__result.is_symlink to yes
            end
            give back fd_metadata_base__result
        end
        set fd_metadata_base__result.is_file to yes
        set fd_metadata_base__result.readable to yes
        give back fd_metadata_base__result
    end

    to fd_metadata_apply_size(file_path, meta, options)
        if meta.error is not "" then
            give back meta
        end
        if meta.is_file is no then
            give back meta
        end
        if fd_needs_size(options) is no then
            give back meta
        end
        try
            set fd_metadata_apply_size__reader to fd_option(options, "read_file", nothing)
            if fd_metadata_apply_size__reader is nothing then
                set fd_metadata_apply_size__content to files.read(file_path)
            else
                set fd_metadata_apply_size__content to fd_metadata_apply_size__reader(file_path)
            end
            set meta.size to length(bytes.from_text(fd_metadata_apply_size__content))
            set meta.readable to yes
        catch fd_metadata_apply_size__problem
            set fd_metadata_apply_size__text to text.lowercase(to_text(fd_metadata_apply_size__problem))
            set meta.size to nothing
            set meta.readable to no
            if text.contains(fd_metadata_apply_size__text, "permission") is yes or text.contains(fd_metadata_apply_size__text, "denied") is yes then
                set meta.error to to_text(fd_metadata_apply_size__problem)
            end
        end
        give back meta
    end

    to fd_type_matches(meta, types)
        if length(types) is 0 then
            give back yes
        end
        for each fd_type_matches__type in types
            if fd_type_matches__type is "file" or fd_type_matches__type is "f" then
                if meta.is_file is yes then
                    give back yes
                end
            else if fd_type_matches__type is "directory" or fd_type_matches__type is "dir" or fd_type_matches__type is "d" then
                if meta.is_dir is yes then
                    give back yes
                end
            else if fd_type_matches__type is "symlink" or fd_type_matches__type is "link" or fd_type_matches__type is "l" then
                if meta.is_symlink is yes or meta.is_dangling is yes then
                    give back yes
                end
            else if fd_type_matches__type is "empty" or fd_type_matches__type is "e" then
                if meta.is_file is yes and meta.size is 0 then
                    give back yes
                end
                if meta.is_dir is yes and meta.entry_count is 0 then
                    give back yes
                end
            else if fd_type_matches__type is "executable" or fd_type_matches__type is "x" then
                if meta.is_executable is yes then
                    give back yes
                end
            end
        end
        give back no
    end

    to fd_size_constraints(options)
        set fd_size_constraints__specs to []
        for each fd_size_constraints__spec in fd_option(options, "sizes", [])
            set fd_size_constraints__specs to push(fd_size_constraints__specs, fd_size_constraints__spec)
        end
        set fd_size_constraints__min to fd_option(options, "min_size", nothing)
        if fd_size_constraints__min is not nothing then
            set fd_size_constraints__specs to push(fd_size_constraints__specs, {op: "ge", value: fd_size_constraints__min, raw: ""})
        end
        set fd_size_constraints__max to fd_option(options, "max_size", nothing)
        if fd_size_constraints__max is not nothing then
            set fd_size_constraints__specs to push(fd_size_constraints__specs, {op: "le", value: fd_size_constraints__max, raw: ""})
        end
        give back fd_size_constraints__specs
    end

    to fd_result_passes(meta, candidate, matcher, options)
        if fd_matcher_matches(matcher, candidate) is no then
            give back no
        end
        if fd_type_matches(meta, fd_option(options, "types", [])) is no then
            give back no
        end
        set fd_result_passes__size_specs to fd_size_constraints(options)
        if length(fd_result_passes__size_specs) > 0 then
            if meta.is_file is no then
                give back no
            end
            if fd_size_matches(meta.size, fd_result_passes__size_specs) is no then
                give back no
            end
        end
        if fd_time_matches(meta.mtime, options) is no then
            give back no
        end
        set fd_result_passes__extensions to fd_option(options, "extensions", [])
        if length(fd_result_passes__extensions) > 0 then
            set fd_result_passes__name to to_text(meta.path)
            set fd_result_passes__name to fd_basename(meta.path)
            if fd_result_passes__name is nothing then
                set fd_result_passes__name to to_text(meta.path)
            end
            set fd_result_passes__extension to fd_extension(fd_result_passes__name)
            if fd_result_passes__extension is nothing then
                set fd_result_passes__extension to ""
            end
            set fd_result_passes__extension to text.lowercase(fd_result_passes__extension)
            set fd_result_passes__matched to no
            for each fd_result_passes__wanted in fd_result_passes__extensions
                if fd_result_passes__extension is text.lowercase(fd_result_passes__wanted) then
                    set fd_result_passes__matched to yes
                end
            end
            if fd_result_passes__matched is no then
                give back no
            end
        end
        give back yes
    end

    to fd_normalize_exclude(pattern)
        set fd_normalize_exclude__text to to_text(pattern)
        while length(fd_normalize_exclude__text) > 1 and text.ends_with(fd_normalize_exclude__text, "/")
            set fd_normalize_exclude__text to text.slice(fd_normalize_exclude__text, 0, length(fd_normalize_exclude__text) - 1)
        end
        give back fd_normalize_exclude__text
    end

    to fd_compile_excludes(patterns)
        set fd_compile_excludes__matchers to []
        for each fd_compile_excludes__pattern in patterns
            set fd_compile_excludes__matchers to push(fd_compile_excludes__matchers, fd_compile_glob_matcher(fd_normalize_exclude(fd_compile_excludes__pattern), yes))
        end
        give back fd_compile_excludes__matchers
    end

    to fd_validate_excludes(patterns)
        set fd_validate_excludes__errors to []
        for each fd_validate_excludes__pattern in patterns
            set fd_validate_excludes__matcher to fd_compile_glob_matcher(fd_normalize_exclude(fd_validate_excludes__pattern), yes)
            if fd_validate_excludes__matcher.ok is no then
                set fd_validate_excludes__errors to push(fd_validate_excludes__errors, "invalid value for --exclude: " + to_text(fd_validate_excludes__pattern))
            end
        end
        give back fd_validate_excludes__errors
    end

    to fd_excluded_by_matchers(candidate_path, name, matchers)
        for each fd_excluded_by_matchers__matcher in matchers
            if fd_glob_match_compiled(fd_excluded_by_matchers__matcher, name) then
                give back yes
            end
            if fd_glob_match_compiled(fd_excluded_by_matchers__matcher, candidate_path) then
                give back yes
            end
        end
        give back no
    end

    to fd_excluded(candidate_path, name, options)
        give back fd_excluded_by_matchers(candidate_path, name, fd_compile_excludes(fd_option(options, "excludes", [])))
    end

    to fd_cwd_prefixed_target(value)
        set fd_cwd_prefixed_target__text to to_text(value)
        if fd_cwd_prefixed_target__text is "." or fd_cwd_prefixed_target__text is "./" then
            give back yes
        end
        if text.starts_with(fd_cwd_prefixed_target__text, "./") then
            give back yes
        end
        give back no
    end

    to fd_display_path(file_path, options, cwd_prefix)
        set fd_display_path__result to fd_normalize(file_path)
        if fd_option(options, "absolute", no) is yes then
            set fd_display_path__result to fd_resolve(fd_display_path__result)
            give back fd_display_path__result
        end
        if fd_option(options, "strip_cwd", no) is yes then
            if text.starts_with(fd_display_path__result, "./") then
                set fd_display_path__result to text.slice(fd_display_path__result, 2, length(fd_display_path__result) - 2)
            end
            give back fd_display_path__result
        end
        if cwd_prefix is yes and fd_display_path__result is not "." and text.starts_with(fd_display_path__result, "/") is no then
            if text.starts_with(fd_display_path__result, "./") is no then
                set fd_display_path__result to "./" + fd_display_path__result
            end
        end
        give back fd_display_path__result
    end

    to fd_make_result(file_path, rel, depth, meta, options, cwd_prefix)
        set fd_make_result__display to fd_display_path(file_path, options, cwd_prefix)
        give back {path: fd_make_result__display, source: file_path, rel: rel, name: fd_basename(file_path), depth: depth, is_dir: meta.is_dir, is_file: meta.is_file, is_symlink: meta.is_symlink, is_dangling: meta.is_dangling, is_empty: fd_result_is_empty(meta), size: meta.size, mtime: meta.mtime, entry_count: meta.entry_count}
    end

    to fd_result_is_empty(meta)
        if meta.is_file is yes and meta.size is 0 then
            give back yes
        end
        if meta.is_dir is yes and meta.entry_count is 0 then
            give back yes
        end
        give back no
    end

    to fd_hidden_name(name)
        if name is "." or name is ".." then
            give back no
        end
        give back text.starts_with(name, ".")
    end

    to fd_vcs_name(name)
        if name is ".git" or name is ".hg" or name is ".svn" then
            give back yes
        end
        give back no
    end

    to fd_sort_results(results, options)
        set fd_sort_results__mode to fd_option(options, "sort", "none")
        set fd_sort_results__desc to fd_option(options, "sort_desc", no)
        if fd_sort_results__mode is "none" then
            give back results
        end
        if fd_sort_results__mode is "path" then
            set fd_sort_results__sorted to sort(results, "path")
            if fd_sort_results__desc is yes then
                give back reverse(fd_sort_results__sorted)
            end
            give back fd_sort_results__sorted
        end
        if fd_sort_results__mode is "name" then
            set fd_sort_results__named to []
            for each fd_sort_results__result in results
                set fd_sort_results__name_key to fd_basename(fd_sort_results__result.path)
                set fd_sort_results__name_order to fd_sort_results__name_key + bytes.text([0]) + fd_sort_results__result.path
                set fd_sort_results__named to push(fd_sort_results__named, {item: fd_sort_results__result, key: fd_sort_results__name_key, order: fd_sort_results__name_order})
            end
            set fd_sort_results__named to sort(fd_sort_results__named, "order")
            set fd_sort_results__named_out to []
            for each fd_sort_results__entry in fd_sort_results__named
                set fd_sort_results__named_out to push(fd_sort_results__named_out, fd_sort_results__entry.item)
            end
            if fd_sort_results__desc is yes then
                give back reverse(fd_sort_results__named_out)
            end
            give back fd_sort_results__named_out
        end
        set fd_sort_results__wrapped to []
        for each fd_sort_results__result in results
            set fd_sort_results__key to 0
            if fd_sort_results__mode is "size" then
                if fd_sort_results__result.size is not nothing then
                    set fd_sort_results__key to fd_sort_results__result.size
                end
            else if fd_sort_results__mode is "time" or fd_sort_results__mode is "newest" or fd_sort_results__mode is "oldest" then
                if fd_sort_results__result.mtime is not nothing then
                    set fd_sort_results__key to fd_sort_results__result.mtime
                end
            else if fd_sort_results__mode is "depth" then
                set fd_sort_results__key to fd_sort_results__result.depth
            end
            set fd_sort_results__desc_key to fd_sort_results__key
            set fd_sort_results__is_desc to fd_sort_results__desc
            if fd_sort_results__mode is "newest" then
                set fd_sort_results__is_desc to yes
            else if fd_sort_results__mode is "oldest" then
                set fd_sort_results__is_desc to no
            end
            if fd_sort_results__is_desc is yes then
                set fd_sort_results__desc_key to 0 - fd_sort_results__key
            end
            set fd_sort_results__wrapped to push(fd_sort_results__wrapped, {item: fd_sort_results__result, key: fd_sort_results__desc_key, path: fd_sort_results__result.path})
        end
        set fd_sort_results__wrapped to sort(fd_sort_results__wrapped, "path")
        set fd_sort_results__wrapped to sort(fd_sort_results__wrapped, "key")
        set fd_sort_results__output to []
        for each fd_sort_results__entry in fd_sort_results__wrapped
            set fd_sort_results__output to push(fd_sort_results__output, fd_sort_results__entry.item)
        end
        give back fd_sort_results__output
    end

    to fd_depth_allows(depth, options)
        set fd_depth_allows__min to fd_option(options, "min_depth", 0)
        set fd_depth_allows__max to fd_option(options, "max_depth", nothing)
        set fd_depth_allows__exact to fd_option(options, "exact_depth", nothing)
        if depth < fd_depth_allows__min then
            give back no
        end
        if fd_depth_allows__max is not nothing then
            if depth > fd_depth_allows__max then
                give back no
            end
        end
        if fd_depth_allows__exact is not nothing and depth is not fd_depth_allows__exact then
            give back no
        end
        give back yes
    end

    to fd_ignores_active(options)
        if fd_option(options, "ignore_files", yes) is no then
            give back no
        end
        if fd_option(options, "no_ignore", no) is yes then
            give back no
        end
        if fd_option(options, "hidden", no) is yes then
            give back no
        end
        give back yes
    end

    to fd_vcs_ignores_active(options)
        if fd_option(options, "ignore_files", yes) is no then
            give back no
        end
        if fd_option(options, "no_ignore", no) is yes then
            give back no
        end
        if fd_option(options, "no_ignore_vcs", no) is yes then
            give back no
        end
        give back yes
    end

    to fd_worker_count(options)
        set fd_worker_count__count to fd_option(options, "threads", FD_DEFAULT_THREADS)
        if is_number(fd_worker_count__count) is no then
            set fd_worker_count__count to FD_DEFAULT_THREADS
        end
        if fd_worker_count__count < 1 then
            set fd_worker_count__count to 1
        end
        if fd_worker_count__count > FD_MAX_WORKERS then
            set fd_worker_count__count to FD_MAX_WORKERS
        end
        give back fd_worker_count__count
    end

    to fd_worker_pool_create(size)
        set fd_worker_pool_create__size to size
        if is_number(fd_worker_pool_create__size) is no then
            set fd_worker_pool_create__size to FD_DEFAULT_THREADS
        end
        if fd_worker_pool_create__size < 1 then
            set fd_worker_pool_create__size to 1
        end
        if fd_worker_pool_create__size > FD_MAX_WORKERS then
            set fd_worker_pool_create__size to FD_MAX_WORKERS
        end
        give back {size: fd_worker_pool_create__size, batches: 0, tasks: 0, completed: 0}
    end

    to fd_worker_batches(items, size)
        set fd_worker_batches__size to size
        if is_number(fd_worker_batches__size) is no or fd_worker_batches__size < 1 then
            set fd_worker_batches__size to 1
        end
        set fd_worker_batches__result to []
        set fd_worker_batches__index to 0
        while fd_worker_batches__index < length(items)
            set fd_worker_batches__end to fd_worker_batches__index + fd_worker_batches__size
            if fd_worker_batches__end > length(items) then
                set fd_worker_batches__end to length(items)
            end
            set fd_worker_batches__batch to []
            set fd_worker_batches__item to fd_worker_batches__index
            while fd_worker_batches__item < fd_worker_batches__end
                set fd_worker_batches__batch to push(fd_worker_batches__batch, items[fd_worker_batches__item])
                set fd_worker_batches__item to fd_worker_batches__item + 1
            end
            set fd_worker_batches__result to push(fd_worker_batches__result, fd_worker_batches__batch)
            set fd_worker_batches__index to fd_worker_batches__end
        end
        give back fd_worker_batches__result
    end

    to fd_worker_pool_plan(pool, items)
        set fd_worker_pool_plan__size to FD_DEFAULT_THREADS
        if is_record(pool) is yes then
            set fd_worker_pool_plan__size to fd_option(pool, "size", FD_DEFAULT_THREADS)
        else if is_number(pool) is yes then
            set fd_worker_pool_plan__size to pool
        end
        give back fd_worker_batches(items, fd_worker_pool_plan__size)
    end

    to fd_index_of(values, wanted)
        set fd_index_of__index to 0
        while fd_index_of__index < length(values)
            if values[fd_index_of__index] is wanted then
                give back fd_index_of__index
            end
            set fd_index_of__index to fd_index_of__index + 1
        end
        give back 0 - 1
    end

    to fd_find_git_directory(start)
        set fd_find_git_directory__current to fd_resolve(start)
        if files.exists(fd_find_git_directory__current + "/") is no then
            set fd_find_git_directory__current to fd_parent(fd_find_git_directory__current)
        end
        set fd_find_git_directory__steps to 0
        while fd_find_git_directory__steps < FD_MAX_WALK_DEPTH
            if files.exists(fd_find_git_directory__current + "/.git") is yes then
                give back fd_find_git_directory__current
            end
            set fd_find_git_directory__parent to fd_parent(fd_find_git_directory__current)
            if fd_find_git_directory__parent is fd_find_git_directory__current then
                give back ""
            end
            if fd_find_git_directory__parent is "." then
                give back ""
            end
            set fd_find_git_directory__current to fd_find_git_directory__parent
            set fd_find_git_directory__steps to fd_find_git_directory__steps + 1
        end
        give back ""
    end

    to fd_load_global_ignore_rules(paths, options)
        set fd_load_global_ignore_rules__rules to []
        set fd_load_global_ignore_rules__errors to []
        if fd_ignores_active(options) is no then
            give back {rules: fd_load_global_ignore_rules__rules, errors: fd_load_global_ignore_rules__errors}
        end
        set fd_load_global_ignore_rules__seen to []
        for each fd_load_global_ignore_rules__file in fd_option(options, "global_ignore_files", [])
            if contains(fd_load_global_ignore_rules__seen, fd_load_global_ignore_rules__file) is no then
                set fd_load_global_ignore_rules__seen to push(fd_load_global_ignore_rules__seen, fd_load_global_ignore_rules__file)
                set fd_load_global_ignore_rules__read to fd_read_ignore_file(fd_load_global_ignore_rules__file)
                if fd_load_global_ignore_rules__read.ok is yes then
                    set fd_load_global_ignore_rules__rules to fd_append_ignore_rules(fd_load_global_ignore_rules__rules, fd_parse_ignore(fd_load_global_ignore_rules__read.content, "."))
                else if fd_load_global_ignore_rules__read.skipped is no then
                    set fd_load_global_ignore_rules__errors to push(fd_load_global_ignore_rules__errors, {path: fd_load_global_ignore_rules__file, message: "cannot read global ignore file: " + fd_load_global_ignore_rules__read.error})
                end
            end
        end
        if fd_vcs_ignores_active(options) is yes then
            for each fd_load_global_ignore_rules__target in paths
                set fd_load_global_ignore_rules__root to fd_find_git_directory(fd_load_global_ignore_rules__target)
                if fd_load_global_ignore_rules__root is not "" then
                    set fd_load_global_ignore_rules__exclude to fd_join(fd_load_global_ignore_rules__root, ".git/info/exclude")
                    if contains(fd_load_global_ignore_rules__seen, fd_load_global_ignore_rules__exclude) is no then
                        set fd_load_global_ignore_rules__seen to push(fd_load_global_ignore_rules__seen, fd_load_global_ignore_rules__exclude)
                        set fd_load_global_ignore_rules__read to fd_read_ignore_file(fd_load_global_ignore_rules__exclude)
                        if fd_load_global_ignore_rules__read.ok is yes then
                            set fd_load_global_ignore_rules__rules to fd_append_ignore_rules(fd_load_global_ignore_rules__rules, fd_parse_ignore(fd_load_global_ignore_rules__read.content, fd_load_global_ignore_rules__root))
                        else if fd_load_global_ignore_rules__read.skipped is no then
                            set fd_load_global_ignore_rules__errors to push(fd_load_global_ignore_rules__errors, {path: fd_load_global_ignore_rules__exclude, message: "cannot read global ignore file: " + fd_load_global_ignore_rules__read.error})
                        end
                    end
                end
            end
        end
        give back {rules: fd_load_global_ignore_rules__rules, errors: fd_load_global_ignore_rules__errors}
    end

    to fd_walk_directory_listing(directory, options)
        set fd_walk_directory_listing__lister to fd_option(options, "list_directory", nothing)
        if fd_walk_directory_listing__lister is not nothing then
            give back fd_walk_directory_listing__lister(directory)
        end
        give back path.list(directory)
    end

    to fd_walk_failure_message(frame, problem)
        set fd_walk_failure_message__text to to_text(problem)
        set fd_walk_failure_message__lower to text.lowercase(fd_walk_failure_message__text)
        set fd_walk_failure_message__missing to no
        if files.exists(frame.path) is no then
            set fd_walk_failure_message__missing to yes
        end
        if text.contains(fd_walk_failure_message__lower, "no such file") is yes or text.contains(fd_walk_failure_message__lower, "not found") is yes then
            set fd_walk_failure_message__missing to yes
        end
        if fd_walk_failure_message__missing is yes then
            if frame.depth is 0 then
                give back "search root disappeared during traversal: " + frame.path
            end
            give back "directory disappeared during traversal: " + frame.path
        end
        if text.contains(fd_walk_failure_message__lower, "permission") is yes or text.contains(fd_walk_failure_message__lower, "denied") is yes or text.contains(fd_walk_failure_message__lower, "access") is yes then
            give back "permission denied while reading directory: " + fd_walk_failure_message__text
        end
        if frame.depth is 0 then
            give back "cannot read search root: " + fd_walk_failure_message__text
        end
        give back "cannot read directory: " + fd_walk_failure_message__text
    end

    to fd_search_stream(options, emit)
        set fd_search__emit to emit
        set fd_search__collect to fd_option(options, "collect_results", yes)
        set fd_search__streamed to 0
        set fd_search__workers to fd_worker_count(options)
        set fd_search__pool to fd_worker_pool_create(fd_search__workers)
        set fd_search__matcher to fd_compile_matcher(fd_option(options, "pattern", ""), options)
        if fd_search__matcher.ok is no then
            give back {results: [], errors: [{path: "pattern", message: "invalid regular expression: " + fd_search__matcher.error}], matcher: fd_search__matcher, streamed: 0, workers: fd_search__workers, pool: fd_search__pool}
        end
        set fd_search__results to []
        set fd_search__errors to []
        set fd_search__paths to fd_option(options, "paths", ["."])
        if length(fd_search__paths) is 0 then
            set fd_search__paths to ["."]
        end
        set fd_search__extra_rules to []
        set fd_search__global to fd_load_global_ignore_rules(fd_search__paths, options)
        set fd_search__extra_rules to fd_concat_list(fd_search__extra_rules, fd_search__global.rules)
        for each fd_search__global_error in fd_search__global.errors
            set fd_search__errors to push(fd_search__errors, fd_search__global_error)
        end
        for each fd_search__exclude_file in fd_option(options, "exclude_files", [])
            set fd_search__exclude_read to fd_read_ignore_file(fd_search__exclude_file)
            if fd_search__exclude_read.ok is yes then
                set fd_search__extra_rules to fd_append_ignore_rules(fd_search__extra_rules, fd_parse_ignore(fd_search__exclude_read.content, "."))
            else
                set fd_search__errors to push(fd_search__errors, {path: fd_search__exclude_file, message: "cannot read exclude file"})
            end
        end
        set fd_search__exclude_matchers to fd_compile_excludes(fd_option(options, "excludes", []))
        set fd_search__queue to []
        set fd_search__queue_index to 0
        set fd_search__cycle_keys to []
        for each fd_search__target in fd_search__paths
            set fd_search__normalized to fd_normalize(fd_search__target)
            set fd_search__cwd_prefix to fd_cwd_prefixed_target(fd_search__target)
            if files.exists(fd_search__normalized) is no then
                set fd_search__errors to push(fd_search__errors, {path: fd_search__target, message: "no such file or directory"})
            else
                set fd_search__meta to fd_metadata_base(fd_search__normalized, options, nothing)
                if fd_search__meta.error is not "" then
                    set fd_search__errors to push(fd_search__errors, {path: fd_search__target, message: fd_search__meta.error})
                else if fd_search__meta.is_dir is yes then
                    set fd_search__rules to fd_search__extra_rules
                    if fd_ignores_active(options) is yes then
                        set fd_search__ignore_loaded to fd_load_ignore_rules(fd_search__normalized, fd_search__rules, options)
                        set fd_search__rules to fd_search__ignore_loaded.rules
                        for each fd_search__ignore_error in fd_search__ignore_loaded.errors
                            set fd_search__errors to push(fd_search__errors, fd_search__ignore_error)
                        end
                    end
                    set fd_search__queue to push(fd_search__queue, {path: fd_search__normalized, depth: 0, ancestors: [], ancestor_paths: [], rules: fd_search__rules, listing: nothing, index: 0, initialized: no, signature: "", is_link: fd_search__meta.is_symlink, cwd_prefix: fd_search__cwd_prefix})
                else
                    set fd_search__rel to fd_basename(fd_search__normalized)
                    if fd_search__rel is nothing then
                        set fd_search__rel to to_text(fd_search__normalized)
                    end
                    set fd_search__candidate to fd_search__rel
                    if fd_option(options, "full_path", no) is yes then
                        set fd_search__candidate to fd_search__normalized
                    end
                    if fd_depth_allows(0, options) is yes and fd_excluded_by_matchers(fd_search__normalized, fd_search__rel, fd_search__exclude_matchers) is no then
                        set fd_search__meta to fd_metadata_apply_size(fd_search__normalized, fd_search__meta, options)
                        if fd_search__meta.error is not "" then
                            set fd_search__errors to push(fd_search__errors, {path: fd_search__target, message: fd_search__meta.error})
                        else if fd_result_passes(fd_search__meta, fd_search__candidate, fd_search__matcher, options) then
                            set fd_search__result to fd_make_result(fd_search__normalized, fd_search__rel, 0, fd_search__meta, options, fd_search__cwd_prefix)
                            if fd_search__collect is yes then
                                set fd_search__results to push(fd_search__results, fd_search__result)
                            end
                            set fd_search__streamed to fd_search__streamed + 1
                            if fd_search__emit is not nothing then
                                fd_search__emit(fd_search__result)
                            end
                        end
                    end
                end
            end
        end
        set fd_search__limit to fd_option(options, "max_results", nothing)
        set fd_search__early_stop to no
        if fd_search__limit is not nothing and fd_option(options, "sort", "none") is "none" then
            set fd_search__early_stop to yes
        end
        while fd_search__queue_index < length(fd_search__queue)
            if fd_search__early_stop is yes then
                if fd_search__streamed >= fd_search__limit then
                    break
                end
            end
            set fd_search__frame to fd_search__queue[fd_search__queue_index]
            set fd_search__queue_index to fd_search__queue_index + 1
            set fd_search__listing to nothing
            try
                set fd_search__listing to fd_walk_directory_listing(fd_search__frame.path, options)
            catch fd_search__problem
                set fd_search__listing to nothing
                set fd_search__errors to push(fd_search__errors, {path: fd_search__frame.path, message: fd_walk_failure_message(fd_search__frame, fd_search__problem)})
            end
            if fd_search__listing is not nothing then
                set fd_search__signature to text.join(fd_search__listing, bytes.text([0]))
                set fd_search__is_cycle to no
                if fd_search__frame.is_link is yes and length(fd_search__listing) > 0 then
                    if contains(fd_search__frame.ancestors, fd_search__signature) then
                        set fd_search__is_cycle to yes
                    end
                end
                if fd_search__is_cycle is yes then
                    set fd_search__cycle_key to fd_search__signature
                    set fd_search__cycle_index to fd_index_of(fd_search__frame.ancestors, fd_search__signature)
                    if fd_search__cycle_index >= 0 and fd_search__cycle_index < length(fd_search__frame.ancestor_paths) then
                        set fd_search__cycle_key to fd_search__frame.ancestor_paths[fd_search__cycle_index]
                    end
                    if contains(fd_search__cycle_keys, fd_search__cycle_key) is no then
                        set fd_search__cycle_keys to push(fd_search__cycle_keys, fd_search__cycle_key)
                        set fd_search__errors to push(fd_search__errors, {path: fd_search__frame.path, message: "directory cycle detected", cycle: fd_search__cycle_key})
                    end
                else if fd_search__frame.depth >= FD_MAX_WALK_DEPTH then
                    set fd_search__errors to push(fd_search__errors, {path: fd_search__frame.path, message: "maximum walk depth reached"})
                else
                    set fd_search__child_ancestors to push(fd_search__frame.ancestors, fd_search__signature)
                    set fd_search__child_ancestor_paths to push(fd_search__frame.ancestor_paths, fd_search__frame.path)
                    set fd_search__rules to fd_search__frame.rules
                    if fd_ignores_active(options) is yes then
                        set fd_search__ignore_loaded to fd_load_ignore_rules(fd_search__frame.path, fd_search__rules, options)
                        set fd_search__rules to fd_search__ignore_loaded.rules
                        for each fd_search__ignore_error in fd_search__ignore_loaded.errors
                            set fd_search__errors to push(fd_search__errors, fd_search__ignore_error)
                        end
                    end
                    for each fd_search__name in fd_search__listing
                        if fd_search__early_stop is yes then
                            if fd_search__streamed >= fd_search__limit then
                                break
                            end
                        end
                        set fd_search__skip to no
                        if fd_search__name is "." or fd_search__name is ".." then
                            set fd_search__skip to yes
                        end
                        if fd_search__skip is no and fd_hidden_name(fd_search__name) is yes and fd_option(options, "hidden", no) is no then
                            set fd_search__skip to yes
                        end
                        if fd_search__skip is no then
                            set fd_search__child_path to fd_normalize(fd_join(fd_search__frame.path, fd_search__name))
                            set fd_search__child_depth to fd_search__frame.depth + 1
                            set fd_search__meta to fd_metadata_base(fd_search__child_path, options, fd_search__listing)
                            if fd_search__meta.error is not "" then
                                set fd_search__errors to push(fd_search__errors, {path: fd_search__child_path, message: fd_search__meta.error})
                                set fd_search__skip to yes
                            end
                            if fd_search__skip is no and fd_search__meta.is_dir is yes and fd_vcs_ignores_active(options) is yes and fd_vcs_name(fd_search__name) is yes then
                                set fd_search__skip to yes
                            end
                            if fd_search__skip is no and fd_ignores_active(options) is yes and fd_is_ignored(fd_search__child_path, fd_search__meta.is_dir, fd_search__rules) then
                                set fd_search__skip to yes
                            end
                            if fd_search__skip is no and fd_excluded_by_matchers(fd_search__child_path, fd_search__name, fd_search__exclude_matchers) then
                                set fd_search__skip to yes
                            end
                            if fd_search__skip is no then
                                set fd_search__rel to fd_relative_from(fd_search__frame.path, fd_search__child_path)
                                set fd_search__candidate to fd_search__name
                                if fd_option(options, "full_path", no) is yes then
                                    set fd_search__candidate to fd_search__child_path
                                end
                                set fd_search__in_depth to fd_depth_allows(fd_search__child_depth, options)
                                if fd_search__in_depth is yes then
                                    set fd_search__meta to fd_metadata_apply_size(fd_search__child_path, fd_search__meta, options)
                                    if fd_search__meta.error is not "" then
                                        set fd_search__errors to push(fd_search__errors, {path: fd_search__child_path, message: fd_search__meta.error})
                                    else if fd_result_passes(fd_search__meta, fd_search__candidate, fd_search__matcher, options) then
                                        set fd_search__result to fd_make_result(fd_search__child_path, fd_search__rel, fd_search__child_depth, fd_search__meta, options, fd_search__frame.cwd_prefix)
                                        if fd_search__collect is yes then
                                            set fd_search__results to push(fd_search__results, fd_search__result)
                                        end
                                        set fd_search__streamed to fd_search__streamed + 1
                                        if fd_search__emit is not nothing then
                                            fd_search__emit(fd_search__result)
                                        end
                                    end
                                end
                                set fd_search__descend to no
                                if fd_search__meta.is_dir is yes then
                                    set fd_search__descend to yes
                                    set fd_search__max_depth to fd_option(options, "max_depth", nothing)
                                    set fd_search__exact_depth to fd_option(options, "exact_depth", nothing)
                                    if fd_search__max_depth is not nothing then
                                        if fd_search__child_depth >= fd_search__max_depth then
                                            set fd_search__descend to no
                                        end
                                    end
                                    if fd_search__exact_depth is not nothing then
                                        if fd_search__child_depth >= fd_search__exact_depth then
                                            set fd_search__descend to no
                                        end
                                    end
                                end
                                if fd_search__descend is yes then
                                    set fd_search__queue to push(fd_search__queue, {path: fd_search__child_path, depth: fd_search__child_depth, ancestors: fd_search__child_ancestors, ancestor_paths: fd_search__child_ancestor_paths, rules: fd_search__rules, listing: nothing, index: 0, initialized: no, signature: "", is_link: fd_search__meta.is_symlink, cwd_prefix: fd_search__frame.cwd_prefix})
                                end
                            end
                        end
                    end
                end
            end
        end
        give back {results: fd_search__results, errors: fd_search__errors, matcher: fd_search__matcher, streamed: fd_search__streamed, workers: fd_search__workers, pool: fd_search__pool}
    end

    to fd_search(options)
        give back fd_search_stream(options, nothing)
    end

    to fd_expand_placeholder_token(token, file_path)
        set fd_expand_placeholder_token__base to fd_basename(file_path)
        if fd_expand_placeholder_token__base is nothing then
            set fd_expand_placeholder_token__base to to_text(file_path)
        end
        set fd_expand_placeholder_token__parent to fd_parent(file_path)
        if fd_expand_placeholder_token__parent is nothing then
            set fd_expand_placeholder_token__parent to "."
        end
        set fd_expand_placeholder_token__stem to fd_without_extension(file_path)
        if fd_expand_placeholder_token__stem is nothing then
            set fd_expand_placeholder_token__stem to to_text(fd_expand_placeholder_token__base)
        end
        set fd_expand_placeholder_token__base_stem to fd_stem(fd_expand_placeholder_token__base)
        if fd_expand_placeholder_token__base_stem is nothing then
            set fd_expand_placeholder_token__base_stem to to_text(fd_expand_placeholder_token__base)
        end
        set fd_expand_placeholder_token__source to to_text(token)
        set fd_expand_placeholder_token__result to ""
        set fd_expand_placeholder_token__index to 0
        set fd_expand_placeholder_token__path to "{" + "path" + "}"
        set fd_expand_placeholder_token__basename to "{" + "basename" + "}"
        set fd_expand_placeholder_token__dir to "{" + "dir" + "}"
        set fd_expand_placeholder_token__stem_token to "{" + "stem" + "}"
        while fd_expand_placeholder_token__index < length(fd_expand_placeholder_token__source)
            set fd_expand_placeholder_token__rest to text.slice(fd_expand_placeholder_token__source, fd_expand_placeholder_token__index, length(fd_expand_placeholder_token__source) - fd_expand_placeholder_token__index)
            set fd_expand_placeholder_token__matched to ""
            set fd_expand_placeholder_token__replacement to ""
            if text.starts_with(fd_expand_placeholder_token__rest, "{//}") then
                set fd_expand_placeholder_token__matched to "{//}"
                set fd_expand_placeholder_token__replacement to fd_expand_placeholder_token__parent
            else if text.starts_with(fd_expand_placeholder_token__rest, "{/.}") then
                set fd_expand_placeholder_token__matched to "{/.}"
                set fd_expand_placeholder_token__replacement to fd_expand_placeholder_token__base_stem
            else if text.starts_with(fd_expand_placeholder_token__rest, fd_expand_placeholder_token__path) then
                set fd_expand_placeholder_token__matched to fd_expand_placeholder_token__path
                set fd_expand_placeholder_token__replacement to file_path
            else if text.starts_with(fd_expand_placeholder_token__rest, fd_expand_placeholder_token__basename) then
                set fd_expand_placeholder_token__matched to fd_expand_placeholder_token__basename
                set fd_expand_placeholder_token__replacement to fd_expand_placeholder_token__base
            else if text.starts_with(fd_expand_placeholder_token__rest, fd_expand_placeholder_token__dir) then
                set fd_expand_placeholder_token__matched to fd_expand_placeholder_token__dir
                set fd_expand_placeholder_token__replacement to fd_expand_placeholder_token__parent
            else if text.starts_with(fd_expand_placeholder_token__rest, fd_expand_placeholder_token__stem_token) then
                set fd_expand_placeholder_token__matched to fd_expand_placeholder_token__stem_token
                set fd_expand_placeholder_token__replacement to fd_expand_placeholder_token__stem
            else if text.starts_with(fd_expand_placeholder_token__rest, "{.}") then
                set fd_expand_placeholder_token__matched to "{.}"
                set fd_expand_placeholder_token__replacement to fd_expand_placeholder_token__stem
            else if text.starts_with(fd_expand_placeholder_token__rest, "{/}") then
                set fd_expand_placeholder_token__matched to "{/}"
                set fd_expand_placeholder_token__replacement to fd_expand_placeholder_token__base
            else if text.starts_with(fd_expand_placeholder_token__rest, "{}") then
                set fd_expand_placeholder_token__matched to "{}"
                set fd_expand_placeholder_token__replacement to file_path
            end
            if fd_expand_placeholder_token__matched is not "" then
                set fd_expand_placeholder_token__result to fd_expand_placeholder_token__result + fd_expand_placeholder_token__replacement
                set fd_expand_placeholder_token__index to fd_expand_placeholder_token__index + length(fd_expand_placeholder_token__matched)
            else
                set fd_expand_placeholder_token__result to fd_expand_placeholder_token__result + fd_char(fd_expand_placeholder_token__source, fd_expand_placeholder_token__index)
                set fd_expand_placeholder_token__index to fd_expand_placeholder_token__index + 1
            end
        end
        give back fd_expand_placeholder_token__result
    end

    to fd_expand_command(command, file_path)
        set fd_expand_command__result to []
        for each fd_expand_command__token in command
            set fd_expand_command__result to push(fd_expand_command__result, fd_expand_placeholder_token(fd_expand_command__token, file_path))
        end
        give back fd_expand_command__result
    end

    to fd_token_has_placeholder(token)
        set fd_token_has_placeholder__tokens to ["{//}", "{/.}", "{" + "path" + "}", "{" + "basename" + "}", "{" + "dir" + "}", "{" + "stem" + "}", "{.}", "{/}", "{}"]
        for each fd_token_has_placeholder__placeholder in fd_token_has_placeholder__tokens
            if text.contains(token, fd_token_has_placeholder__placeholder) then
                give back yes
            end
        end
        give back no
    end

    to fd_command_has_placeholder(command)
        for each fd_command_has_placeholder__token in command
            if fd_token_has_placeholder(fd_command_has_placeholder__token) is yes then
                give back yes
            end
        end
        give back no
    end

    to fd_build_exec_batches(results, mode, command)
        set fd_build_exec_batches__batches to []
        if mode is "batch" then
            set fd_build_exec_batches__has_placeholder to fd_command_has_placeholder(command)
            if fd_build_exec_batches__has_placeholder is yes then
                set fd_build_exec_batches__commands to []
                set fd_build_exec_batches__paths to []
                for each fd_build_exec_batches__result in results
                    set fd_build_exec_batches__commands to push(fd_build_exec_batches__commands, fd_expand_command(command, fd_build_exec_batches__result.path))
                    set fd_build_exec_batches__paths to push(fd_build_exec_batches__paths, fd_build_exec_batches__result.path)
                end
                if length(fd_build_exec_batches__commands) > 0 then
                    set fd_build_exec_batches__batches to push(fd_build_exec_batches__batches, {index: 0, commands: fd_build_exec_batches__commands, paths: fd_build_exec_batches__paths})
                end
            else
                set fd_build_exec_batches__paths to []
                for each fd_build_exec_batches__result in results
                    set fd_build_exec_batches__paths to push(fd_build_exec_batches__paths, fd_build_exec_batches__result.path)
                end
                if length(fd_build_exec_batches__paths) > 0 then
                    set fd_build_exec_batches__batches to push(fd_build_exec_batches__batches, {index: 0, commands: [fd_concat_list(command, fd_build_exec_batches__paths)], paths: fd_build_exec_batches__paths})
                end
            end
            give back fd_build_exec_batches__batches
        end
        set fd_build_exec_batches__index to 0
        set fd_build_exec_batches__has_placeholder to fd_command_has_placeholder(command)
        for each fd_build_exec_batches__result in results
            set fd_build_exec_batches__one to fd_expand_command(command, fd_build_exec_batches__result.path)
            if fd_build_exec_batches__has_placeholder is no then
                set fd_build_exec_batches__one to fd_concat_list(fd_build_exec_batches__one, [fd_build_exec_batches__result.path])
            end
            set fd_build_exec_batches__batches to push(fd_build_exec_batches__batches, {index: fd_build_exec_batches__index, commands: [fd_build_exec_batches__one], paths: [fd_build_exec_batches__result.path]})
            set fd_build_exec_batches__index to fd_build_exec_batches__index + 1
        end
        give back fd_build_exec_batches__batches
    end

    to fd_runner_outcome(runner, batch)
        if is_record(runner) then
            set fd_runner_outcome__code to fd_option(runner, "exit_code", 0)
            set fd_runner_outcome__codes to fd_option(runner, "exit_codes", nothing)
            if fd_runner_outcome__codes is not nothing then
                if batch.index < length(fd_runner_outcome__codes) then
                    set fd_runner_outcome__code to fd_runner_outcome__codes[batch.index]
                end
            end
            set fd_runner_outcome__stdout to fd_option(runner, "stdout", "")
            set fd_runner_outcome__stdouts to fd_option(runner, "stdout_by_index", nothing)
            if fd_runner_outcome__stdouts is not nothing then
                if batch.index < length(fd_runner_outcome__stdouts) then
                    set fd_runner_outcome__stdout to fd_runner_outcome__stdouts[batch.index]
                end
            end
            set fd_runner_outcome__stderr to fd_option(runner, "stderr", "")
            give back {exit_code: fd_runner_outcome__code, stdout: fd_runner_outcome__stdout, stderr: fd_runner_outcome__stderr}
        end
        give back runner(batch)
    end

    to fd_run_batches(batches, runner, options)
        if runner is nothing then
            give back {ok: no, exit_code: 127, blocked: yes, output: "", stderr: "", results: [], errors: [{path: "exec", message: "process execution is unavailable in this Redblue build"}], batches: length(batches)}
        end
        set fd_run_batches__exit to 0
        set fd_run_batches__failed to no
        set fd_run_batches__outputs to []
        set fd_run_batches__errors to []
        set fd_run_batches__stdout_text to ""
        set fd_run_batches__stderr to ""
        for each fd_run_batches__batch in batches
            try
                set fd_run_batches__outcome to fd_runner_outcome(runner, fd_run_batches__batch)
                set fd_run_batches__code to fd_option(fd_run_batches__outcome, "exit_code", 0)
                set fd_run_batches__stdout to fd_option(fd_run_batches__outcome, "stdout", "")
                set fd_run_batches__err to fd_option(fd_run_batches__outcome, "stderr", "")
                set fd_run_batches__outputs to push(fd_run_batches__outputs, {index: fd_run_batches__batch.index, exit_code: fd_run_batches__code, stdout: fd_run_batches__stdout, stderr: fd_run_batches__err})
                if fd_run_batches__stdout is not "" then
                    set fd_run_batches__stdout_text to fd_run_batches__stdout_text + fd_run_batches__stdout
                end
                if fd_run_batches__err is not "" then
                    set fd_run_batches__stderr to fd_run_batches__stderr + fd_run_batches__err
                    set fd_run_batches__errors to push(fd_run_batches__errors, {path: "exec", message: fd_run_batches__err})
                end
                if fd_run_batches__code is not 0 and fd_run_batches__failed is no then
                    set fd_run_batches__failed to yes
                    set fd_run_batches__exit to fd_run_batches__code
                end
            catch fd_run_batches__problem
                set fd_run_batches__failed to yes
                if fd_run_batches__exit is 0 then
                    set fd_run_batches__exit to 1
                end
                set fd_run_batches__stderr to fd_run_batches__stderr + to_text(fd_run_batches__problem)
                set fd_run_batches__outputs to push(fd_run_batches__outputs, {index: fd_run_batches__batch.index, exit_code: 1, stdout: "", stderr: to_text(fd_run_batches__problem)})
                set fd_run_batches__errors to push(fd_run_batches__errors, {path: "exec", message: to_text(fd_run_batches__problem)})
            end
        end
        set fd_run_batches__ok to yes
        if fd_run_batches__failed is yes then
            set fd_run_batches__ok to no
        end
        give back {ok: fd_run_batches__ok, exit_code: fd_run_batches__exit, blocked: no, output: fd_run_batches__stdout_text, stderr: fd_run_batches__stderr, results: fd_run_batches__outputs, errors: fd_run_batches__errors, batches: length(batches)}
    end

    to fd_hex_byte(value)
        set fd_hex_byte__high to (value - value mod 16) / 16
        set fd_hex_byte__low to value mod 16
        give back fd_char(FD_HEX_DIGITS, fd_hex_byte__high) + fd_char(FD_HEX_DIGITS, fd_hex_byte__low)
    end

    to fd_control_escape(value)
        set fd_control_escape__bytes to bytes.from_text(value)
        if length(fd_control_escape__bytes) is 1 then
            set fd_control_escape__byte to fd_control_escape__bytes[0]
            if fd_control_escape__byte < 32 or fd_control_escape__byte is 127 then
                give back "\\x" + fd_hex_byte(fd_control_escape__byte)
            end
        else if length(fd_control_escape__bytes) is 2 then
            if fd_control_escape__bytes[0] is 194 and fd_control_escape__bytes[1] >= 128 and fd_control_escape__bytes[1] <= 159 then
                give back "\\u00" + fd_hex_byte(fd_control_escape__bytes[1])
            end
        end
        give back ""
    end

    to fd_render_path(value, print0)
        if print0 is yes then
            give back to_text(value)
        end
        set fd_render_path__source to to_text(value)
        set fd_render_path__result to ""
        set fd_render_path__index to 0
        while fd_render_path__index < length(fd_render_path__source)
            set fd_render_path__char to fd_char(fd_render_path__source, fd_render_path__index)
            if fd_render_path__char is "\\" then
                set fd_render_path__result to fd_render_path__result + "\\\\"
            else if fd_render_path__char is "\n" then
                set fd_render_path__result to fd_render_path__result + "\\n"
            else if fd_render_path__char is "\r" then
                set fd_render_path__result to fd_render_path__result + "\\r"
            else if fd_render_path__char is "\t" then
                set fd_render_path__result to fd_render_path__result + "\\t"
            else
                set fd_render_path__control to fd_control_escape(fd_render_path__char)
                if fd_render_path__control is not "" then
                    set fd_render_path__result to fd_render_path__result + fd_render_path__control
                else
                    set fd_render_path__result to fd_render_path__result + fd_render_path__char
                end
            end
            set fd_render_path__index to fd_render_path__index + 1
        end
        give back fd_render_path__result
    end

    to fd_output_uses_raw_stream(result)
        if fd_option(result, "help", no) is yes or fd_option(result, "version", no) is yes then
            give back no
        end
        set fd_output_uses_raw_stream__options to fd_option(result, "options", nothing)
        if fd_output_uses_raw_stream__options is nothing then
            give back no
        end
        if fd_option(fd_output_uses_raw_stream__options, "exec_mode", nothing) is not nothing then
            give back no
        end
        if fd_option(fd_output_uses_raw_stream__options, "print0", no) is yes then
            give back yes
        end
        give back no
    end

    to fd_render_results(results, options)
        if length(results) is 0 then
            give back ""
        end
        set fd_render_results__lines to []
        set fd_render_results__print0 to fd_option(options, "print0", no)
        for each fd_render_results__result in results
            set fd_render_results__lines to push(fd_render_results__lines, fd_render_path(fd_render_results__result.path, fd_render_results__print0))
        end
        if fd_render_results__print0 is yes then
            give back text.join(fd_render_results__lines, bytes.text([0]))
        end
        give back text.join(fd_render_results__lines, "\n")
    end

    to fd_limit_results(results, limit)
        if limit is nothing then
            give back results
        end
        set fd_limit_results__out to []
        set fd_limit_results__index to 0
        while fd_limit_results__index < length(results) and fd_limit_results__index < limit
            set fd_limit_results__out to push(fd_limit_results__out, results[fd_limit_results__index])
            set fd_limit_results__index to fd_limit_results__index + 1
        end
        give back fd_limit_results__out
    end

    to fd_option_error_records(messages)
        set fd_option_error_records__out to []
        for each fd_option_error_records__message in messages
            set fd_option_error_records__out to push(fd_option_error_records__out, {path: "options", message: fd_option_error_records__message})
        end
        give back fd_option_error_records__out
    end

    to fd_tail(values)
        set fd_tail__result to []
        set fd_tail__index to 1
        while fd_tail__index < length(values)
            set fd_tail__result to push(fd_tail__result, values[fd_tail__index])
            set fd_tail__index to fd_tail__index + 1
        end
        give back fd_tail__result
    end

    to fd_normalize_types(values)
        set fd_normalize_types__result to []
        for each fd_normalize_types__value in values
            set fd_normalize_types__lower to text.lowercase(text.trim(fd_normalize_types__value))
            set fd_normalize_types__mapped to fd_normalize_types__lower
            if fd_normalize_types__lower is "f" or fd_normalize_types__lower is "file" then
                set fd_normalize_types__mapped to "file"
            else if fd_normalize_types__lower is "d" or fd_normalize_types__lower is "dir" or fd_normalize_types__lower is "directory" then
                set fd_normalize_types__mapped to "directory"
            else if fd_normalize_types__lower is "l" or fd_normalize_types__lower is "link" or fd_normalize_types__lower is "symlink" then
                set fd_normalize_types__mapped to "symlink"
            else if fd_normalize_types__lower is "e" or fd_normalize_types__lower is "empty" then
                set fd_normalize_types__mapped to "empty"
            else if fd_normalize_types__lower is "x" or fd_normalize_types__lower is "executable" then
                set fd_normalize_types__mapped to "executable"
            end
            set fd_normalize_types__result to push(fd_normalize_types__result, fd_normalize_types__mapped)
        end
        give back fd_normalize_types__result
    end

    to fd_normalize_extensions(values)
        set fd_normalize_extensions__result to []
        for each fd_normalize_extensions__value in values
            set fd_normalize_extensions__lower to text.lowercase(text.trim(fd_normalize_extensions__value))
            if text.starts_with(fd_normalize_extensions__lower, ".") then
                set fd_normalize_extensions__lower to text.slice(fd_normalize_extensions__lower, 1, length(fd_normalize_extensions__lower) - 1)
            end
            if fd_normalize_extensions__lower is not "" then
                set fd_normalize_extensions__result to push(fd_normalize_extensions__result, fd_normalize_extensions__lower)
            end
        end
        give back fd_normalize_extensions__result
    end

    to fd_apply_sort(options, value)
        if value is "path" or value is "name" or value is "size" or value is "time" or value is "newest" or value is "oldest" or value is "depth" or value is "none" then
            set options.sort to value
            if value is "newest" then
                set options.sort_desc to yes
            else
                set options.sort_desc to no
            end
        else
            set options.errors to push(options.errors, "invalid value for --sort: " + value)
        end
        give back options
    end

    to fd_apply_size_option(options, value, flag)
        set fd_apply_size_option__spec to fd_parse_size(value)
        if fd_apply_size_option__spec is nothing then
            set options.errors to push(options.errors, "invalid value for " + flag + ": " + to_text(value))
        else
            set options.sizes to push(options.sizes, fd_apply_size_option__spec)
        end
        give back options
    end

    to fd_apply_min_size(options, value, flag)
        set fd_apply_min_size__spec to fd_parse_size(value)
        if fd_apply_min_size__spec is nothing or fd_apply_min_size__spec.op is not "eq" then
            set options.errors to push(options.errors, "invalid value for " + flag + ": " + to_text(value))
        else
            set options.min_size to fd_apply_min_size__spec.value
        end
        give back options
    end

    to fd_apply_max_size(options, value, flag)
        set fd_apply_max_size__spec to fd_parse_size(value)
        if fd_apply_max_size__spec is nothing or fd_apply_max_size__spec.op is not "eq" then
            set options.errors to push(options.errors, "invalid value for " + flag + ": " + to_text(value))
        else
            set options.max_size to fd_apply_max_size__spec.value
        end
        give back options
    end

    to fd_apply_time_option(options, field, value, flag)
        set fd_apply_time_option__parsed to fd_parse_time_value(value, options.now)
        if fd_apply_time_option__parsed is nothing then
            set options.errors to push(options.errors, "invalid value for " + flag + ": " + to_text(value))
        else
            if field is "changed_within" then
                set options.changed_within to fd_apply_time_option__parsed
            else
                set options.changed_before to fd_apply_time_option__parsed
            end
        end
        give back options
    end

    to fd_help_text()
        give back FD_APP_NAME + " " + FD_APP_VERSION + " - parallel filesystem finder with regex, glob and type filters\n\nUsage:\n  rb run src/app-fd.rb [options] [pattern] [paths...]\n\nMatching:\n  -g, --glob             match a glob instead of a regular expression\n  -F, --fixed-strings    match the pattern literally\n      --full-path        match the whole path instead of the file name\n  -i, --ignore-case      always ignore case\n  -s, --case-sensitive   never ignore case\n      --smart-case       ignore case unless the pattern has uppercase (default)\n\nFilters:\n  -H, --hidden           include hidden files and directories\n  -I, --no-ignore        do not read .gitignore, .ignore or .fdignore\n      --no-ignore-vcs    do not read .gitignore (keep .ignore and .fdignore)\n  -u, --unrestricted     include hidden files and disable ignore files\n  -E, --exclude GLOB     skip matching paths (repeatable)\n      --exclude-from F   read extra exclude patterns from F\n  -t, --type TYPE        file, directory, symlink, empty or executable (repeatable)\n  -e, --extension EXT    match a file extension (repeatable)\n  -S, --size SPEC        size filter such as +1k, -10M or 0\n      --min-size N       minimum file size (non-negative, optional unit)\n      --max-size N       maximum file size (non-negative, optional unit)\n      --changed-within T include entries changed within T (for example 7d)\n      --changed-before T include entries changed before T\n  -d, --max-depth N      do not descend deeper than N levels\n      --min-depth N      only report entries at least N levels deep\n      --exact-depth N    only report entries exactly N levels deep\n      --max-results N    stop after N results\n\nTraversal and output:\n  -L, --follow           follow symlinked directories (cycle-safe when detected)\n  -a, --absolute-path    print absolute paths\n  -0, --print0           separate results with NUL bytes (no trailing newline)\n      --strip-cwd-prefix remove the leading ./ from relative results\n  -j, --threads N        worker count for deterministic traversal batches\n      --sort FIELD       sort by path, name, size, time, newest, oldest or depth\n      --now SECONDS      injected clock for deterministic time filters\n      --color/--no-color accepted; output remains plain text\n\nExecution:\n  -x, --exec CMD...      build one command per result\n  -X, --exec-batch CMD... build one command with every result\n      placeholders: {} {/} {//} {.} {/.} " + "{" + "path" + "} " + "{" + "basename" + "} " + "{" + "dir" + "} " + "{" + "stem" + "}" + "\n\nOther:\n  -h, --help             show this help\n  -V, --version          show the version\n\nRegexes use smart case, globs support *, ?, **, classes and braces, and\n.gitignore files are honoured unless --no-ignore is given. Redblue exposes no\nprocess-spawn API, so --exec builds deterministic batches and requires an\ninjected runner; see docs/ledger/app-fd.md."
    end

    to fd_type_is_known(value)
        if value is "file" or value is "directory" or value is "symlink" or value is "empty" or value is "executable" then
            give back yes
        end
        give back no
    end

    to fd_apply_type_option(options, value, flag)
        set fd_apply_type_option__normalized to fd_normalize_types(fd_split_list(value))
        set fd_apply_type_option__accepted to []
        for each fd_apply_type_option__type in fd_apply_type_option__normalized
            if fd_type_is_known(fd_apply_type_option__type) is yes then
                set fd_apply_type_option__accepted to push(fd_apply_type_option__accepted, fd_apply_type_option__type)
            else
                set options.errors to push(options.errors, "invalid value for " + flag + ": " + to_text(value))
            end
        end
        set options.types to fd_append_list(options.types, fd_apply_type_option__accepted)
        give back options
    end

    to fd_parse_args(arguments)
        set fd_parse_args__options to fd_default_options()
        set fd_parse_args__positionals to []
        set fd_parse_args__index to 0
        set fd_parse_args__stop to no
        while fd_parse_args__index < length(arguments)
            set fd_parse_args__argument to arguments[fd_parse_args__index]
            if fd_parse_args__stop is yes then
                set fd_parse_args__positionals to push(fd_parse_args__positionals, fd_parse_args__argument)
            else if fd_parse_args__argument is "--" then
                set fd_parse_args__stop to yes
            else if fd_parse_args__argument is "--help" or fd_parse_args__argument is "-h" then
                set fd_parse_args__options.help to yes
            else if fd_parse_args__argument is "--version" or fd_parse_args__argument is "-V" then
                set fd_parse_args__options.version to yes
            else if fd_parse_args__argument is "--hidden" or fd_parse_args__argument is "-H" then
                set fd_parse_args__options.hidden to yes
            else if fd_parse_args__argument is "--no-hidden" then
                set fd_parse_args__options.hidden to no
            else if fd_parse_args__argument is "--no-ignore" or fd_parse_args__argument is "-I" then
                set fd_parse_args__options.no_ignore to yes
            else if fd_parse_args__argument is "--ignore" then
                set fd_parse_args__options.no_ignore to no
            else if fd_parse_args__argument is "--no-ignore-vcs" then
                set fd_parse_args__options.no_ignore_vcs to yes
            else if fd_parse_args__argument is "--ignore-vcs" then
                set fd_parse_args__options.no_ignore_vcs to no
            else if fd_parse_args__argument is "--unrestricted" or fd_parse_args__argument is "-u" then
                set fd_parse_args__options.hidden to yes
                set fd_parse_args__options.no_ignore to yes
            else if fd_parse_args__argument is "--follow" or fd_parse_args__argument is "-L" then
                set fd_parse_args__options.follow to yes
            else if fd_parse_args__argument is "--glob" or fd_parse_args__argument is "-g" then
                set fd_parse_args__options.glob to yes
            else if fd_parse_args__argument is "--regex" then
                set fd_parse_args__options.glob to no
                set fd_parse_args__options.fixed to no
            else if fd_parse_args__argument is "--fixed-strings" or fd_parse_args__argument is "-F" then
                set fd_parse_args__options.fixed to yes
            else if fd_parse_args__argument is "--ignore-case" or fd_parse_args__argument is "-i" then
                set fd_parse_args__options.case_mode to "ignore"
            else if fd_parse_args__argument is "--case-sensitive" or fd_parse_args__argument is "-s" then
                set fd_parse_args__options.case_mode to "sensitive"
            else if fd_parse_args__argument is "--smart-case" then
                set fd_parse_args__options.case_mode to "smart"
            else if fd_parse_args__argument is "--full-path" then
                set fd_parse_args__options.full_path to yes
            else if fd_parse_args__argument is "--absolute-path" or fd_parse_args__argument is "-a" then
                set fd_parse_args__options.absolute to yes
            else if fd_parse_args__argument is "--print0" or fd_parse_args__argument is "-0" then
                set fd_parse_args__options.print0 to yes
            else if fd_parse_args__argument is "--strip-cwd-prefix" then
                set fd_parse_args__options.strip_cwd to yes
            else if fd_parse_args__argument is "--color" then
                set fd_parse_args__options.color to yes
            else if fd_parse_args__argument is "--no-color" then
                set fd_parse_args__options.color to no
            else if fd_parse_args__argument is "--sort" then
                if fd_option_value_present(arguments, fd_parse_args__index) is yes then
                    set fd_parse_args__index to fd_parse_args__index + 1
                    set fd_parse_args__value to text.lowercase(text.trim(arguments[fd_parse_args__index]))
                    set fd_parse_args__options to fd_apply_sort(fd_parse_args__options, fd_parse_args__value)
                else
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "--sort needs a value")
                end
            else if text.starts_with(fd_parse_args__argument, "--sort=") then
                set fd_parse_args__value to text.lowercase(text.trim(text.slice(fd_parse_args__argument, 7, length(fd_parse_args__argument) - 7)))
                set fd_parse_args__options to fd_apply_sort(fd_parse_args__options, fd_parse_args__value)
            else if fd_parse_args__argument is "--max-depth" or fd_parse_args__argument is "-d" then
                if fd_option_value_present(arguments, fd_parse_args__index) is yes then
                    set fd_parse_args__index to fd_parse_args__index + 1
                    set fd_parse_args__value to fd_parse_uint(arguments[fd_parse_args__index])
                    if fd_parse_args__value is nothing then
                        set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "invalid value for " + fd_parse_args__argument + ": " + arguments[fd_parse_args__index])
                    else
                        set fd_parse_args__options.max_depth to fd_parse_args__value
                    end
                else
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, fd_parse_args__argument + " needs a value")
                end
            else if text.starts_with(fd_parse_args__argument, "--max-depth=") then
                set fd_parse_args__value to fd_parse_uint(text.slice(fd_parse_args__argument, 12, length(fd_parse_args__argument) - 12))
                if fd_parse_args__value is nothing then
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "invalid value for --max-depth: " + text.slice(fd_parse_args__argument, 12, length(fd_parse_args__argument) - 12))
                else
                    set fd_parse_args__options.max_depth to fd_parse_args__value
                end
            else if fd_parse_args__argument is "--min-depth" then
                if fd_option_value_present(arguments, fd_parse_args__index) is yes then
                    set fd_parse_args__index to fd_parse_args__index + 1
                    set fd_parse_args__value to fd_parse_uint(arguments[fd_parse_args__index])
                    if fd_parse_args__value is nothing then
                        set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "invalid value for --min-depth: " + arguments[fd_parse_args__index])
                    else
                        set fd_parse_args__options.min_depth to fd_parse_args__value
                    end
                else
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "--min-depth needs a value")
                end
            else if text.starts_with(fd_parse_args__argument, "--min-depth=") then
                set fd_parse_args__value to fd_parse_uint(text.slice(fd_parse_args__argument, 12, length(fd_parse_args__argument) - 12))
                if fd_parse_args__value is nothing then
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "invalid value for --min-depth: " + text.slice(fd_parse_args__argument, 12, length(fd_parse_args__argument) - 12))
                else
                    set fd_parse_args__options.min_depth to fd_parse_args__value
                end
            else if fd_parse_args__argument is "--exact-depth" then
                if fd_option_value_present(arguments, fd_parse_args__index) is yes then
                    set fd_parse_args__index to fd_parse_args__index + 1
                    set fd_parse_args__value to fd_parse_uint(arguments[fd_parse_args__index])
                    if fd_parse_args__value is nothing then
                        set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "invalid value for --exact-depth: " + arguments[fd_parse_args__index])
                    else
                        set fd_parse_args__options.exact_depth to fd_parse_args__value
                    end
                else
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "--exact-depth needs a value")
                end
            else if text.starts_with(fd_parse_args__argument, "--exact-depth=") then
                set fd_parse_args__value to fd_parse_uint(text.slice(fd_parse_args__argument, 14, length(fd_parse_args__argument) - 14))
                if fd_parse_args__value is nothing then
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "invalid value for --exact-depth: " + text.slice(fd_parse_args__argument, 14, length(fd_parse_args__argument) - 14))
                else
                    set fd_parse_args__options.exact_depth to fd_parse_args__value
                end
            else if fd_parse_args__argument is "--max-results" or fd_parse_args__argument is "--limit" then
                if fd_option_value_present(arguments, fd_parse_args__index) is yes then
                    set fd_parse_args__index to fd_parse_args__index + 1
                    set fd_parse_args__value to fd_parse_uint(arguments[fd_parse_args__index])
                    if fd_parse_args__value is nothing then
                        set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "invalid value for " + fd_parse_args__argument + ": " + arguments[fd_parse_args__index])
                    else
                        set fd_parse_args__options.max_results to fd_parse_args__value
                    end
                else
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, fd_parse_args__argument + " needs a value")
                end
            else if text.starts_with(fd_parse_args__argument, "--max-results=") then
                set fd_parse_args__value to fd_parse_uint(text.slice(fd_parse_args__argument, 14, length(fd_parse_args__argument) - 14))
                if fd_parse_args__value is nothing then
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "invalid value for --max-results: " + text.slice(fd_parse_args__argument, 14, length(fd_parse_args__argument) - 14))
                else
                    set fd_parse_args__options.max_results to fd_parse_args__value
                end
            else if fd_parse_args__argument is "--threads" or fd_parse_args__argument is "--workers" or fd_parse_args__argument is "-j" then
                if fd_option_value_present(arguments, fd_parse_args__index) is yes then
                    set fd_parse_args__index to fd_parse_args__index + 1
                    set fd_parse_args__value to fd_parse_uint(arguments[fd_parse_args__index])
                    if fd_parse_args__value is nothing then
                        set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "invalid value for " + fd_parse_args__argument + ": " + arguments[fd_parse_args__index])
                    else if fd_parse_args__value < 1 then
                        set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "invalid value for " + fd_parse_args__argument + ": " + arguments[fd_parse_args__index])
                    else
                        set fd_parse_args__options.threads to fd_parse_args__value
                    end
                else
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, fd_parse_args__argument + " needs a value")
                end
            else if text.starts_with(fd_parse_args__argument, "--threads=") then
                set fd_parse_args__value to fd_parse_uint(text.slice(fd_parse_args__argument, 10, length(fd_parse_args__argument) - 10))
                if fd_parse_args__value is nothing then
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "invalid value for --threads: " + text.slice(fd_parse_args__argument, 10, length(fd_parse_args__argument) - 10))
                else if fd_parse_args__value < 1 then
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "invalid value for --threads: " + text.slice(fd_parse_args__argument, 10, length(fd_parse_args__argument) - 10))
                else
                    set fd_parse_args__options.threads to fd_parse_args__value
                end
            else if text.starts_with(fd_parse_args__argument, "--workers=") then
                set fd_parse_args__value to fd_parse_uint(text.slice(fd_parse_args__argument, 10, length(fd_parse_args__argument) - 10))
                if fd_parse_args__value is nothing then
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "invalid value for --workers: " + text.slice(fd_parse_args__argument, 10, length(fd_parse_args__argument) - 10))
                else if fd_parse_args__value < 1 then
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "invalid value for --workers: " + text.slice(fd_parse_args__argument, 10, length(fd_parse_args__argument) - 10))
                else
                    set fd_parse_args__options.threads to fd_parse_args__value
                end
            else if fd_parse_args__argument is "--type" or fd_parse_args__argument is "-t" then
                if fd_option_value_present(arguments, fd_parse_args__index) is yes then
                    set fd_parse_args__index to fd_parse_args__index + 1
                    set fd_parse_args__options to fd_apply_type_option(fd_parse_args__options, arguments[fd_parse_args__index], fd_parse_args__argument)
                else
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, fd_parse_args__argument + " needs a value")
                end
            else if text.starts_with(fd_parse_args__argument, "--type=") then
                set fd_parse_args__options to fd_apply_type_option(fd_parse_args__options, text.slice(fd_parse_args__argument, 7, length(fd_parse_args__argument) - 7), "--type")
            else if fd_parse_args__argument is "--extension" or fd_parse_args__argument is "-e" then
                if fd_option_value_present(arguments, fd_parse_args__index) is yes then
                    set fd_parse_args__index to fd_parse_args__index + 1
                    set fd_parse_args__options.extensions to fd_append_list(fd_parse_args__options.extensions, fd_normalize_extensions(fd_split_list(arguments[fd_parse_args__index])))
                else
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, fd_parse_args__argument + " needs a value")
                end
            else if text.starts_with(fd_parse_args__argument, "--extension=") then
                set fd_parse_args__options.extensions to fd_append_list(fd_parse_args__options.extensions, fd_normalize_extensions(fd_split_list(text.slice(fd_parse_args__argument, 12, length(fd_parse_args__argument) - 12))))
            else if fd_parse_args__argument is "--exclude" or fd_parse_args__argument is "-E" then
                if fd_option_value_present(arguments, fd_parse_args__index) is yes then
                    set fd_parse_args__index to fd_parse_args__index + 1
                    set fd_parse_args__options.excludes to fd_append_list(fd_parse_args__options.excludes, fd_split_brace_list(arguments[fd_parse_args__index]))
                else
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, fd_parse_args__argument + " needs a value")
                end
            else if text.starts_with(fd_parse_args__argument, "--exclude=") then
                set fd_parse_args__options.excludes to fd_append_list(fd_parse_args__options.excludes, fd_split_brace_list(text.slice(fd_parse_args__argument, 10, length(fd_parse_args__argument) - 10)))
            else if fd_parse_args__argument is "--exclude-from" then
                if fd_option_value_present(arguments, fd_parse_args__index) is yes then
                    set fd_parse_args__index to fd_parse_args__index + 1
                    set fd_parse_args__options.exclude_files to push(fd_parse_args__options.exclude_files, arguments[fd_parse_args__index])
                else
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "--exclude-from needs a value")
                end
            else if text.starts_with(fd_parse_args__argument, "--exclude-from=") then
                set fd_parse_args__options.exclude_files to push(fd_parse_args__options.exclude_files, text.slice(fd_parse_args__argument, 15, length(fd_parse_args__argument) - 15))
            else if fd_parse_args__argument is "--size" or fd_parse_args__argument is "-S" then
                if fd_option_value_present_signed(arguments, fd_parse_args__index) is yes then
                    set fd_parse_args__index to fd_parse_args__index + 1
                    set fd_parse_args__options to fd_apply_size_option(fd_parse_args__options, arguments[fd_parse_args__index], fd_parse_args__argument)
                else
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, fd_parse_args__argument + " needs a value")
                end
            else if text.starts_with(fd_parse_args__argument, "--size=") then
                set fd_parse_args__options to fd_apply_size_option(fd_parse_args__options, text.slice(fd_parse_args__argument, 7, length(fd_parse_args__argument) - 7), "--size")
            else if fd_parse_args__argument is "--min-size" then
                if fd_option_value_present_signed(arguments, fd_parse_args__index) is yes then
                    set fd_parse_args__index to fd_parse_args__index + 1
                    set fd_parse_args__options to fd_apply_min_size(fd_parse_args__options, arguments[fd_parse_args__index], "--min-size")
                else
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "--min-size needs a value")
                end
            else if text.starts_with(fd_parse_args__argument, "--min-size=") then
                set fd_parse_args__options to fd_apply_min_size(fd_parse_args__options, text.slice(fd_parse_args__argument, 11, length(fd_parse_args__argument) - 11), "--min-size")
            else if fd_parse_args__argument is "--max-size" then
                if fd_option_value_present_signed(arguments, fd_parse_args__index) is yes then
                    set fd_parse_args__index to fd_parse_args__index + 1
                    set fd_parse_args__options to fd_apply_max_size(fd_parse_args__options, arguments[fd_parse_args__index], "--max-size")
                else
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "--max-size needs a value")
                end
            else if text.starts_with(fd_parse_args__argument, "--max-size=") then
                set fd_parse_args__options to fd_apply_max_size(fd_parse_args__options, text.slice(fd_parse_args__argument, 11, length(fd_parse_args__argument) - 11), "--max-size")
            else if fd_parse_args__argument is "--changed-within" then
                if fd_option_value_present(arguments, fd_parse_args__index) is yes then
                    set fd_parse_args__index to fd_parse_args__index + 1
                    set fd_parse_args__options to fd_apply_time_option(fd_parse_args__options, "changed_within", arguments[fd_parse_args__index], "--changed-within")
                else
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "--changed-within needs a value")
                end
            else if text.starts_with(fd_parse_args__argument, "--changed-within=") then
                set fd_parse_args__options to fd_apply_time_option(fd_parse_args__options, "changed_within", text.slice(fd_parse_args__argument, 16, length(fd_parse_args__argument) - 16), "--changed-within")
            else if fd_parse_args__argument is "--changed-before" then
                if fd_option_value_present(arguments, fd_parse_args__index) is yes then
                    set fd_parse_args__index to fd_parse_args__index + 1
                    set fd_parse_args__options to fd_apply_time_option(fd_parse_args__options, "changed_before", arguments[fd_parse_args__index], "--changed-before")
                else
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "--changed-before needs a value")
                end
            else if text.starts_with(fd_parse_args__argument, "--changed-before=") then
                set fd_parse_args__options to fd_apply_time_option(fd_parse_args__options, "changed_before", text.slice(fd_parse_args__argument, 16, length(fd_parse_args__argument) - 16), "--changed-before")
            else if fd_parse_args__argument is "--now" then
                if fd_option_value_present(arguments, fd_parse_args__index) is yes then
                    set fd_parse_args__index to fd_parse_args__index + 1
                    set fd_parse_args__value to fd_parse_uint(arguments[fd_parse_args__index])
                    if fd_parse_args__value is nothing then
                        set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "invalid value for --now: " + arguments[fd_parse_args__index])
                    else
                        set fd_parse_args__options.now to fd_parse_args__value
                    end
                else
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "--now needs a value")
                end
            else if text.starts_with(fd_parse_args__argument, "--now=") then
                set fd_parse_args__value to fd_parse_uint(text.slice(fd_parse_args__argument, 6, length(fd_parse_args__argument) - 6))
                if fd_parse_args__value is nothing then
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "invalid value for --now: " + text.slice(fd_parse_args__argument, 6, length(fd_parse_args__argument) - 6))
                else
                    set fd_parse_args__options.now to fd_parse_args__value
                end
            else if fd_parse_args__argument is "--exec" or fd_parse_args__argument is "-x" then
                set fd_parse_args__options.exec_mode to "exec"
                set fd_parse_args__options.exec_command to []
                set fd_parse_args__index to fd_parse_args__index + 1
                while fd_parse_args__index < length(arguments)
                    if arguments[fd_parse_args__index] is ";" then
                        break
                    end
                    set fd_parse_args__options.exec_command to push(fd_parse_args__options.exec_command, arguments[fd_parse_args__index])
                    set fd_parse_args__index to fd_parse_args__index + 1
                end
                if length(fd_parse_args__options.exec_command) is 0 then
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, fd_parse_args__argument + " needs a command")
                end
                if fd_parse_args__index >= length(arguments) then
                    set fd_parse_args__index to fd_parse_args__index - 1
                else if arguments[fd_parse_args__index] is not ";" then
                    set fd_parse_args__index to fd_parse_args__index - 1
                end
            else if fd_parse_args__argument is "--exec-batch" or fd_parse_args__argument is "-X" then
                set fd_parse_args__options.exec_mode to "batch"
                set fd_parse_args__options.exec_command to []
                set fd_parse_args__index to fd_parse_args__index + 1
                while fd_parse_args__index < length(arguments)
                    if arguments[fd_parse_args__index] is ";" then
                        break
                    end
                    set fd_parse_args__options.exec_command to push(fd_parse_args__options.exec_command, arguments[fd_parse_args__index])
                    set fd_parse_args__index to fd_parse_args__index + 1
                end
                if length(fd_parse_args__options.exec_command) is 0 then
                    set fd_parse_args__options.errors to push(fd_parse_args__options.errors, fd_parse_args__argument + " needs a command")
                end
                if fd_parse_args__index >= length(arguments) then
                    set fd_parse_args__index to fd_parse_args__index - 1
                else if arguments[fd_parse_args__index] is not ";" then
                    set fd_parse_args__index to fd_parse_args__index - 1
                end
            else if text.starts_with(fd_parse_args__argument, "-") is yes and length(fd_parse_args__argument) > 1 then
                set fd_parse_args__options.errors to push(fd_parse_args__options.errors, "unknown option: " + fd_parse_args__argument)
            else
                set fd_parse_args__positionals to push(fd_parse_args__positionals, fd_parse_args__argument)
            end
            set fd_parse_args__index to fd_parse_args__index + 1
        end
        if fd_parse_args__options.pattern_set is no then
            if length(fd_parse_args__positionals) > 0 then
                set fd_parse_args__options.pattern to fd_parse_args__positionals[0]
                set fd_parse_args__options.pattern_set to yes
                set fd_parse_args__positionals to fd_tail(fd_parse_args__positionals)
            end
        end
        if length(fd_parse_args__options.paths) is 0 then
            if length(fd_parse_args__positionals) > 0 then
                set fd_parse_args__options.paths to fd_parse_args__positionals
            else
                set fd_parse_args__options.paths to ["."]
            end
        else
            set fd_parse_args__options.paths to fd_append_list(fd_parse_args__options.paths, fd_parse_args__positionals)
        end
        give back fd_parse_args__options
    end

    to fd_run_command(arguments)
        set fd_run_command__options to fd_parse_args(arguments)
        if fd_run_command__options.help is yes then
            give back {ok: yes, output: fd_help_text(), errors: [], results: [], options: fd_run_command__options, exit_code: 0, help: yes, version: no, blocked: no, streamed: 0}
        end
        if fd_run_command__options.version is yes then
            give back {ok: yes, output: FD_APP_NAME + " " + FD_APP_VERSION, errors: [], results: [], options: fd_run_command__options, exit_code: 0, help: no, version: yes, blocked: no, streamed: 0}
        end
        if length(fd_run_command__options.errors) > 0 then
            give back {ok: no, output: "", errors: fd_option_error_records(fd_run_command__options.errors), results: [], options: fd_run_command__options, exit_code: 2, help: no, version: no, blocked: no, streamed: 0}
        end
        set fd_run_command__search to fd_search(fd_run_command__options)
        if length(fd_run_command__search.errors) > 0 and fd_run_command__search.matcher.ok is no then
            give back {ok: no, output: "", errors: fd_run_command__search.errors, results: [], options: fd_run_command__options, exit_code: 2, help: no, version: no, blocked: no, streamed: 0}
        end
        set fd_run_command__results to fd_sort_results(fd_run_command__search.results, fd_run_command__options)
        set fd_run_command__results to fd_limit_results(fd_run_command__results, fd_run_command__options.max_results)
        set fd_run_command__output to ""
        set fd_run_command__exit to 0
        if length(fd_run_command__search.errors) > 0 then
            set fd_run_command__exit to 1
        end
        set fd_run_command__blocked to no
        set fd_run_command__errors to fd_run_command__search.errors
        if fd_run_command__options.exec_mode is not nothing then
            set fd_run_command__batches to fd_build_exec_batches(fd_run_command__results, fd_run_command__options.exec_mode, fd_run_command__options.exec_command)
            set fd_run_command__run to fd_run_batches(fd_run_command__batches, fd_run_command__options.runner, fd_run_command__options)
            set fd_run_command__output to fd_run_command__run.output
            if fd_run_command__run.exit_code is not 0 then
                set fd_run_command__exit to fd_run_command__run.exit_code
            end
            set fd_run_command__blocked to fd_run_command__run.blocked
            for each fd_run_command__exec_error in fd_run_command__run.errors
                set fd_run_command__errors to push(fd_run_command__errors, fd_run_command__exec_error)
            end
        else
            set fd_run_command__output to fd_render_results(fd_run_command__results, fd_run_command__options)
        end
        set fd_run_command__ok to yes
        if length(fd_run_command__errors) > 0 or fd_run_command__exit is not 0 then
            set fd_run_command__ok to no
        end
        give back {ok: fd_run_command__ok, output: fd_run_command__output, errors: fd_run_command__errors, results: fd_run_command__results, options: fd_run_command__options, exit_code: fd_run_command__exit, help: no, version: no, blocked: fd_run_command__blocked, streamed: fd_run_command__search.streamed}
    end

    to main(arguments)
        set fd_main__result to fd_run_command(arguments)
        if fd_main__result.output is not "" then
            if fd_output_uses_raw_stream(fd_main__result) is yes then
                print(fd_main__result.output)
            else
                say fd_main__result.output
            end
        end
        for each fd_main__error in fd_main__result.errors
            console.error(FD_APP_NAME + ": " + fd_main__error.path + ": " + fd_main__error.message)
        end
        give back fd_main__result
    end

    export all
end
