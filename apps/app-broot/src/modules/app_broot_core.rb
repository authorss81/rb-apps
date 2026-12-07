// app-broot core: a Miller-column file browser with lazy directory loading,
// fuzzy path navigation, a sandboxed preview pipeline, multi-selection, a
// trash-aware delete plan, conflict-checked bulk rename, and an undo journal.
//
// All directory scans, preview executions, rename plans, journal updates, and
// render steps are plain functions over explicit records so the behaviour is
// deterministic in tests.  No function shells out or writes to the terminal by
// itself; only the CLI loop prints.
//
// Redblue 0.15 has no process-execution, thread, or asynchronous filesystem
// API.  Preview hooks therefore accept an injected outcome record (or a saved
// capture file) and enforce the timeout, output cap, and control-character
// sanitising boundary in one place.  The gap is recorded as BROOT-001 in
// docs/ledger/app-broot.md.
constant BR_APP_NAME to "app-broot"
constant BR_APP_VERSION to "0.1.0"
constant BR_DEFAULT_WIDTH to 100
constant BR_DEFAULT_HEIGHT to 24
constant BR_DEFAULT_PAGE_SIZE to 12
constant BR_MAX_COLUMNS to 4
constant BR_MIN_WIDTH to 20
constant BR_MAX_WIDTH to 400
constant BR_MIN_HEIGHT to 5
constant BR_MAX_HEIGHT to 200
constant BR_PREVIEW_TIMEOUT to 2
constant BR_PREVIEW_LINES to 40
constant BR_PREVIEW_MAX_LINES to 500
constant BR_PREVIEW_LINE_WIDTH to 160
constant BR_PREVIEW_MAX_BYTES to 65536
constant BR_JOURNAL_VERSION to 1
constant BR_JOURNAL_DEFAULT to ".app-broot-journal.json"
constant BR_JOURNAL_MAX_ENTRIES to 5000
constant BR_JOURNAL_MAX_BYTES to 1048576
constant BR_TRASH_MAX_ATTEMPTS to 1000
constant BR_SPECIAL_PREFIXES to ["/dev/", "/proc/", "/sys/"]
constant BR_BOUNDARY_CHARS to ["/", "\\", "_", "-", ".", " ", ":", ",", "(", ")", "[", "]"]
constant BR_LBRACE to bytes.text([123])
constant BR_RBRACE to bytes.text([125])
// ---- small shared helpers ------------------------------------------------
to br_text(value)
    if value is nothing then
        give back ""
    end
    give back to_text(value)
end
to br_placeholder(name)
    give back BR_LBRACE + name + BR_RBRACE
end
to br_number(value, fallback)
    if is_number(value) is no then
        give back fallback
    end
    give back value
end
to br_safe_to_number(value, fallback)
    set br_safe_to_number__number to nothing
    try
        set br_safe_to_number__number to to_number(value)
    catch br_safe_to_number__problem
        set br_safe_to_number__number to nothing
    end
    if is_number(br_safe_to_number__number) is no then
        give back fallback
    end
    give back br_safe_to_number__number
end
to br_is_not_empty(value)
    if is_text(value) is no then
        give back no
    end
    give back text.trim(value) is not ""
end
to br_clamp(value, low, high)
    if value < low then
        give back low
    end
    if value > high then
        give back high
    end
    give back value
end
to br_min(left, right)
    if left < right then
        give back left
    end
    give back right
end
to br_max(left, right)
    if left > right then
        give back left
    end
    give back right
end
to br_repeat(value, count)
    set br_repeat__out to ""
    set br_repeat__i to 0
    while br_repeat__i < count
        set br_repeat__out to br_repeat__out + value
        set br_repeat__i to br_repeat__i + 1
    end
    give back br_repeat__out
end
to br_take(values, count)
    set br_take__out to []
    set br_take__i to 0
    for each br_take__value in values
        if br_take__i < count then
            set br_take__out to push(br_take__out, br_take__value)
        end
        set br_take__i to br_take__i + 1
    end
    give back br_take__out
end
to br_list_replace(values, index, replacement)
    set br_list_replace__out to []
    set br_list_replace__i to 0
    for each br_list_replace__value in values
        if br_list_replace__i is index then
            set br_list_replace__out to push(br_list_replace__out, replacement)
        else
            set br_list_replace__out to push(br_list_replace__out, br_list_replace__value)
        end
        set br_list_replace__i to br_list_replace__i + 1
    end
    give back br_list_replace__out
end
to br_list_remove_at(values, index)
    set br_list_remove_at__out to []
    set br_list_remove_at__i to 0
    for each br_list_remove_at__value in values
        if br_list_remove_at__i is not index then
            set br_list_remove_at__out to push(br_list_remove_at__out, br_list_remove_at__value)
        end
        set br_list_remove_at__i to br_list_remove_at__i + 1
    end
    give back br_list_remove_at__out
end
to br_list_has(values, value)
    for each br_list_has__value in values
        if br_list_has__value is value then
            give back yes
        end
    end
    give back no
end
to br_get(value, field, fallback)
    if is_record(value) is no then
        give back fallback
    end
    for each br_get__key in keys(value)
        if br_get__key is field then
            give back collections.field(value, field)
        end
    end
    give back fallback
end
to br_char_code(value)
    if is_text(value) is no then
        give back 0
    end
    set br_char_code__codes to bytes.from_text(value)
    if is_list(br_char_code__codes) is no then
        give back 0
    end
    if length(br_char_code__codes) is 0 then
        give back 0
    end
    give back br_char_code__codes[0]
end
to br_compare_text(left, right)
    set br_compare_text__left to to_text(left)
    set br_compare_text__right to to_text(right)
    set br_compare_text__limit to br_min(length(br_compare_text__left), length(br_compare_text__right))
    set br_compare_text__i to 0
    while br_compare_text__i < br_compare_text__limit
        set br_compare_text__left_code to br_char_code(text.slice(br_compare_text__left, br_compare_text__i, 1))
        set br_compare_text__right_code to br_char_code(text.slice(br_compare_text__right, br_compare_text__i, 1))
        if br_compare_text__left_code < br_compare_text__right_code then
            give back 0 - 1
        end
        if br_compare_text__left_code > br_compare_text__right_code then
            give back 1
        end
        set br_compare_text__i to br_compare_text__i + 1
    end
    if length(br_compare_text__left) < length(br_compare_text__right) then
        give back 0 - 1
    end
    if length(br_compare_text__left) > length(br_compare_text__right) then
        give back 1
    end
    give back 0
end
to br_sanitize_line(value, limit)
    set br_sanitize_line__source to to_text(value)
    set br_sanitize_line__out to ""
    set br_sanitize_line__i to 0
    while br_sanitize_line__i < length(br_sanitize_line__source)
        if limit > 0 and length(br_sanitize_line__out) >= limit then
            give back br_sanitize_line__out
        end
        set br_sanitize_line__char to text.slice(br_sanitize_line__source, br_sanitize_line__i, 1)
        set br_sanitize_line__code to br_char_code(br_sanitize_line__char)
        if br_sanitize_line__code is 9 or br_sanitize_line__code is 10 or br_sanitize_line__code is 13 then
            set br_sanitize_line__out to br_sanitize_line__out + " "
        else if br_sanitize_line__code < 32 or br_sanitize_line__code is 127 then
            set br_sanitize_line__out to br_sanitize_line__out + "?"
        else
            set br_sanitize_line__out to br_sanitize_line__out + br_sanitize_line__char
        end
        set br_sanitize_line__i to br_sanitize_line__i + 1
    end
    give back br_sanitize_line__out
end
to br_clean_lines(value, max_lines, max_width)
    set br_clean_lines__out to []
    set br_clean_lines__parts to text.split(to_text(value), "\n")
    set br_clean_lines__i to 0
    for each br_clean_lines__part in br_clean_lines__parts
        if max_lines <= 0 or br_clean_lines__i < max_lines then
            set br_clean_lines__line to br_sanitize_line(br_clean_lines__part, max_width + 8)
            if max_width > 3 and length(br_clean_lines__line) > max_width then
                set br_clean_lines__line to text.slice(br_clean_lines__line, 0, max_width - 3) + "..."
            end
            set br_clean_lines__out to push(br_clean_lines__out, br_clean_lines__line)
        end
        set br_clean_lines__i to br_clean_lines__i + 1
    end
    if max_lines > 0 and length(br_clean_lines__parts) > max_lines then
        set br_clean_lines__out to push(br_clean_lines__out, "[preview truncated]")
    end
    if length(br_clean_lines__out) is 0 then
        set br_clean_lines__out to [""]
    end
    give back br_clean_lines__out
end
to br_fit(value, width)
    if width <= 0 then
        give back ""
    end
    set br_fit__clean to br_sanitize_line(value, width + 8)
    if length(br_fit__clean) >= width then
        give back text.slice(br_fit__clean, 0, width)
    end
    give back text.pad(br_fit__clean, width, " ")
end
to br_split_words(value)
    set br_split_words__normalized to text.replace(to_text(value), "\t", " ")
    set br_split_words__normalized to text.replace(br_split_words__normalized, "\r", " ")
    set br_split_words__normalized to text.replace(br_split_words__normalized, "\n", " ")
    set br_split_words__out to []
    for each br_split_words__word in text.split(br_split_words__normalized, " ")
        if br_split_words__word is not "" then
            set br_split_words__out to push(br_split_words__out, br_split_words__word)
        end
    end
    give back br_split_words__out
end
to br_unescape_char(value)
    if value is "n" then
        give back "\n"
    end
    if value is "t" then
        give back "\t"
    end
    if value is "r" then
        give back "\r"
    end
    give back value
end
to br_split_quoted(value)
    set br_split_quoted__out to []
    set br_split_quoted__parts to []
    set br_split_quoted__quote to ""
    set br_split_quoted__escaped to no
    set br_split_quoted__started to no
    set br_split_quoted__i to 0
    while br_split_quoted__i < length(value)
        set br_split_quoted__char to text.slice(value, br_split_quoted__i, 1)
        if br_split_quoted__escaped is yes then
            set br_split_quoted__parts to push(br_split_quoted__parts, br_unescape_char(br_split_quoted__char))
            set br_split_quoted__escaped to no
            set br_split_quoted__started to yes
        else if br_split_quoted__char is "\\" then
            set br_split_quoted__escaped to yes
            set br_split_quoted__started to yes
        else if br_split_quoted__quote is not "" then
            if br_split_quoted__char is br_split_quoted__quote then
                set br_split_quoted__quote to ""
            else
                set br_split_quoted__parts to push(br_split_quoted__parts, br_split_quoted__char)
            end
        else if br_split_quoted__char is "\"" or br_split_quoted__char is "'" then
            set br_split_quoted__quote to br_split_quoted__char
            set br_split_quoted__started to yes
        else if br_split_quoted__char is " " or br_split_quoted__char is "\t" then
            if br_split_quoted__started is yes then
                set br_split_quoted__out to push(br_split_quoted__out, text.join(br_split_quoted__parts, ""))
                set br_split_quoted__parts to []
                set br_split_quoted__started to no
            end
        else
            set br_split_quoted__parts to push(br_split_quoted__parts, br_split_quoted__char)
            set br_split_quoted__started to yes
        end
        set br_split_quoted__i to br_split_quoted__i + 1
    end
    if br_split_quoted__escaped is yes then
        set br_split_quoted__parts to push(br_split_quoted__parts, "\\")
        set br_split_quoted__started to yes
    end
    if br_split_quoted__started is yes then
        set br_split_quoted__out to push(br_split_quoted__out, text.join(br_split_quoted__parts, ""))
    end
    give back br_split_quoted__out
end
// ---- fuzzy matching ------------------------------------------------------
to br_is_boundary_char(value)
    if value is "" then
        give back no
    end
    for each br_is_boundary_char__separator in BR_BOUNDARY_CHARS
        if value is br_is_boundary_char__separator then
            give back yes
        end
    end
    give back no
end
to br_is_boundary(value, position)
    if position <= 0 then
        give back yes
    end
    set br_is_boundary__previous to text.slice(value, position - 1, 1)
    give back br_is_boundary_char(br_is_boundary__previous)
end
to br_fuzzy_match(query, candidate)
    set br_fuzzy_match__q to text.lowercase(to_text(query))
    set br_fuzzy_match__c to text.lowercase(to_text(candidate))
    if br_fuzzy_match__q is "" then
        give back {matched: yes, score: 0}
    end
    if br_fuzzy_match__c is "" then
        give back {matched: no, score: 0}
    end
    set br_fuzzy_match__qi to 0
    set br_fuzzy_match__ci to 0
    set br_fuzzy_match__score to 0
    set br_fuzzy_match__last to -2
    while br_fuzzy_match__qi < length(br_fuzzy_match__q)
        set br_fuzzy_match__qchar to text.slice(br_fuzzy_match__q, br_fuzzy_match__qi, 1)
        set br_fuzzy_match__start to br_fuzzy_match__ci
        set br_fuzzy_match__found to -1
        while br_fuzzy_match__ci < length(br_fuzzy_match__c)
            if text.slice(br_fuzzy_match__c, br_fuzzy_match__ci, 1) is br_fuzzy_match__qchar then
                set br_fuzzy_match__found to br_fuzzy_match__ci
                set br_fuzzy_match__ci to length(br_fuzzy_match__c)
            else
                set br_fuzzy_match__ci to br_fuzzy_match__ci + 1
            end
        end
        if br_fuzzy_match__found < 0 then
            give back {matched: no, score: 0}
        end
        set br_fuzzy_match__gap to br_fuzzy_match__found - br_fuzzy_match__start
        set br_fuzzy_match__score to br_fuzzy_match__score + 10 - br_fuzzy_match__gap * 2
        if br_fuzzy_match__found is 0 then
            set br_fuzzy_match__score to br_fuzzy_match__score + 4
        end
        if br_is_boundary(br_fuzzy_match__c, br_fuzzy_match__found) is yes then
            set br_fuzzy_match__score to br_fuzzy_match__score + 8
        end
        if br_fuzzy_match__found is br_fuzzy_match__last + 1 then
            set br_fuzzy_match__score to br_fuzzy_match__score + 8
        end
        set br_fuzzy_match__last to br_fuzzy_match__found
        set br_fuzzy_match__ci to br_fuzzy_match__found + 1
        set br_fuzzy_match__qi to br_fuzzy_match__qi + 1
    end
    give back {matched: yes, score: br_fuzzy_match__score}
end
to br_better_match(candidate, best, best_score)
    set br_better_match__name to text.lowercase(br_text(br_get(candidate, "name", "")))
    set br_better_match__best_name to text.lowercase(br_text(br_get(best, "name", "")))
    if candidate.score > best_score then
        give back yes
    end
    if candidate.score is best_score and br_compare_text(br_better_match__name, br_better_match__best_name) < 0 then
        give back yes
    end
    give back no
end
to br_best_match(entries, query, dirs_only)
    set br_best_match__best to nothing
    set br_best_match__score to 0 - 1000000
    for each br_best_match__entry in entries
        set br_best_match__kind to br_text(br_get(br_best_match__entry, "kind", "file"))
        if dirs_only is no or br_kind_is_dir(br_best_match__kind) is yes then
            set br_best_match__result to br_fuzzy_match(query, br_get(br_best_match__entry, "name", ""))
            if br_best_match__result.matched is yes then
                set br_best_match__candidate to {entry: br_best_match__entry, score: br_best_match__result.score}
                if br_best_match__best is nothing then
                    set br_best_match__best to br_best_match__candidate
                    set br_best_match__score to br_best_match__candidate.score
                else if br_better_match(br_best_match__candidate, br_best_match__best, br_best_match__score) is yes then
                    set br_best_match__best to br_best_match__candidate
                    set br_best_match__score to br_best_match__candidate.score
                end
            end
        end
    end
    if br_best_match__best is nothing then
        give back nothing
    end
    give back br_best_match__best.entry
end
// ---- directory scanning --------------------------------------------------
to br_absolute_text(value)
    try
        give back to_text(path.resolve(value))
    catch br_absolute_text__problem
        give back to_text(path.normalize(value))
    end
end
to br_path_within(root, candidate)
    if br_text(root) is "" then
        give back yes
    end
    set br_path_within__root to br_absolute_text(root)
    set br_path_within__candidate to br_absolute_text(candidate)
    if br_path_within__candidate is br_path_within__root then
        give back yes
    end
    if text.ends_with(br_path_within__root, "/") then
        give back text.starts_with(br_path_within__candidate, br_path_within__root)
    end
    give back text.starts_with(br_path_within__candidate, br_path_within__root + "/")
end
to br_is_special_path(value)
    set br_is_special_path__absolute to br_absolute_text(value)
    for each br_is_special_path__prefix in BR_SPECIAL_PREFIXES
        set br_is_special_path__bare to text.slice(br_is_special_path__prefix, 0, length(br_is_special_path__prefix) - 1)
        if br_is_special_path__absolute is br_is_special_path__bare then
            give back yes
        end
        if text.starts_with(br_is_special_path__absolute, br_is_special_path__prefix) is yes then
            give back yes
        end
    end
    give back no
end
to br_kind_is_dir(kind)
    give back text.starts_with(to_text(kind), "dir")
end
to br_probe_kind(candidate)
    try
        path.list(candidate)
        give back "dir"
    catch br_probe_kind__error
        if files.exists(candidate) is no then
            give back "missing"
        end
        give back "file"
    end
end
to br_entry_rank(entry)
    if br_kind_is_dir(br_get(entry, "kind", "file")) is yes then
        give back "0"
    end
    give back "1"
end
to br_entry_key(entry)
    give back br_entry_rank(entry) + text.lowercase(br_get(entry, "name", ""))
end
to br_sort_entries(entries)
    set br_sort_entries__out to []
    for each br_sort_entries__entry in entries
        set br_sort_entries__out to push(br_sort_entries__out, br_sort_entries__entry)
    end
    set br_sort_entries__i to 1
    while br_sort_entries__i < length(br_sort_entries__out)
        set br_sort_entries__current to br_sort_entries__out[br_sort_entries__i]
        set br_sort_entries__key to br_entry_key(br_sort_entries__current)
        set br_sort_entries__j to br_sort_entries__i - 1
        set br_sort_entries__moving to yes
        while br_sort_entries__j >= 0 and br_sort_entries__moving is yes
            set br_sort_entries__prior to br_sort_entries__out[br_sort_entries__j]
            if br_compare_text(br_entry_key(br_sort_entries__prior), br_sort_entries__key) > 0 then
                set br_sort_entries__out to br_list_replace(br_sort_entries__out, br_sort_entries__j + 1, br_sort_entries__prior)
                set br_sort_entries__j to br_sort_entries__j - 1
            else
                set br_sort_entries__moving to no
            end
        end
        set br_sort_entries__out to br_list_replace(br_sort_entries__out, br_sort_entries__j + 1, br_sort_entries__current)
        set br_sort_entries__i to br_sort_entries__i + 1
    end
    give back br_sort_entries__out
end
to br_make_entry(parent, name, show_hidden)
    set br_make_entry__full to to_text(path.join(parent, name))
    set br_make_entry__kind to br_probe_kind(br_make_entry__full)
    give back {name: name, path: br_make_entry__full, kind: br_make_entry__kind, hidden: text.starts_with(name, "."), readable: br_make_entry__kind is not "missing", error: ""}
end
to br_scan_directory(directory, options)
    set br_scan_directory__result to {ok: no, path: directory, entries: [], error: "", scanned_at: time.now().seconds}
    set br_scan_directory__names to []
    try
        set br_scan_directory__names to path.list(directory)
    catch br_scan_directory__problem
        set br_scan_directory__result.error to "unreadable or not a directory"
        give back br_scan_directory__result
    end
    set br_scan_directory__entries to []
    for each br_scan_directory__name in br_scan_directory__names
        set br_scan_directory__show_hidden to br_get(options, "show_hidden", no)
        if br_scan_directory__name is not "" and (br_scan_directory__show_hidden is yes or text.starts_with(br_scan_directory__name, ".") is no) then
            set br_scan_directory__entries to push(br_scan_directory__entries, br_make_entry(directory, br_scan_directory__name, br_scan_directory__show_hidden))
        end
    end
    set br_scan_directory__result.entries to br_sort_entries(br_scan_directory__entries)
    set br_scan_directory__result.ok to yes
    give back br_scan_directory__result
end
to br_filter_entries(entries, query)
    if text.trim(query) is "" then
        give back entries
    end
    set br_filter_entries__out to []
    for each br_filter_entries__entry in entries
        set br_filter_entries__match to br_fuzzy_match(query, br_get(br_filter_entries__entry, "name", ""))
        if br_filter_entries__match.matched is yes then
            set br_filter_entries__out to push(br_filter_entries__out, br_filter_entries__entry)
        end
    end
    give back br_filter_entries__out
end
to br_make_column(directory, options)
    set br_make_column__scan to br_scan_directory(directory, options)
    set br_make_column__column to {path: directory, entries: br_make_column__scan.entries, filtered: br_make_column__scan.entries, filter: "", selected: 0, offset: 0, error: br_make_column__scan.error, loaded: br_make_column__scan.ok, scanned_at: br_make_column__scan.scanned_at}
    give back br_make_column__column
end
to br_column_entries(column)
    set br_column_entries__filter to br_text(br_get(column, "filter", ""))
    if text.trim(br_column_entries__filter) is "" then
        give back br_get(column, "entries", [])
    end
    give back br_get(column, "filtered", [])
end
to br_column_count(column)
    give back length(br_column_entries(column))
end
to br_column_entry_at(column, index)
    set br_column_entry_at__entries to br_column_entries(column)
    if index < 0 or index >= length(br_column_entry_at__entries) then
        give back nothing
    end
    give back br_column_entry_at__entries[index]
end
to br_keep_visible(column, page_size)
    set br_keep_visible__count to br_column_count(column)
    if br_keep_visible__count <= 0 then
        set column.selected to 0
        set column.offset to 0
        give back column
    end
    set column.selected to br_clamp(br_get(column, "selected", 0), 0, br_keep_visible__count - 1)
    set br_keep_visible__page to br_max(1, page_size)
    if column.selected < br_get(column, "offset", 0) then
        set column.offset to column.selected
    end
    if column.selected >= br_get(column, "offset", 0) + br_keep_visible__page then
        set column.offset to column.selected - br_keep_visible__page + 1
    end
    set column.offset to br_clamp(column.offset, 0, br_max(0, br_keep_visible__count - br_keep_visible__page))
    give back column
end
to br_column_filtered(column, query)
    set br_column_filtered__column to column
    set br_column_filtered__column.filter to text.trim(query)
    set br_column_filtered__column.filtered to br_filter_entries(br_get(column, "entries", []), query)
    set br_column_filtered__column.selected to 0
    set br_column_filtered__column.offset to 0
    give back br_keep_visible(br_column_filtered__column, BR_DEFAULT_PAGE_SIZE)
end
to br_column_select_path(column, target, page_size)
    set br_column_select_path__entries to br_column_entries(column)
    set br_column_select_path__selected to br_get(column, "selected", 0)
    set br_column_select_path__i to 0
    for each br_column_select_path__entry in br_column_select_path__entries
        if br_get(br_column_select_path__entry, "path", "") is target then
            set br_column_select_path__selected to br_column_select_path__i
        end
        set br_column_select_path__i to br_column_select_path__i + 1
    end
    set column.selected to br_column_select_path__selected
    give back br_keep_visible(column, page_size)
end
to br_remap_path(value, done)
    set br_remap_path__out to br_text(value)
    for each br_remap_path__item in done
        set br_remap_path__source to br_get(br_remap_path__item, "source", "")
        set br_remap_path__target to br_get(br_remap_path__item, "target", "")
        if br_remap_path__source is not "" and br_remap_path__out is br_remap_path__source then
            set br_remap_path__out to br_remap_path__target
        else if br_remap_path__source is not "" and text.starts_with(br_remap_path__out, br_remap_path__source + "/") then
            set br_remap_path__out to br_remap_path__target + text.slice(br_remap_path__out, length(br_remap_path__source), length(br_remap_path__out) - length(br_remap_path__source))
        end
    end
    give back br_remap_path__out
end
to br_remap_paths(values, done)
    set br_remap_paths__out to []
    for each br_remap_paths__value in values
        set br_remap_paths__out to push(br_remap_paths__out, br_remap_path(br_remap_paths__value, done))
    end
    give back br_remap_paths__out
end
to br_remap_entries(entries, done)
    set br_remap_entries__out to []
    for each br_remap_entries__entry in entries
        set br_remap_entries__entry.path to br_remap_path(br_get(br_remap_entries__entry, "path", ""), done)
        set br_remap_entries__out to push(br_remap_entries__out, br_remap_entries__entry)
    end
    give back br_remap_entries__out
end
to br_remap_state_paths(state, done)
    set state.selection to br_remap_paths(state.selection, done)
    set state.pending to br_remap_paths(state.pending, done)
    set br_remap_state_paths__columns to []
    for each br_remap_state_paths__column in state.columns
        set br_remap_state_paths__column.path to br_remap_path(br_remap_state_paths__column.path, done)
        set br_remap_state_paths__column.entries to br_remap_entries(br_get(br_remap_state_paths__column, "entries", []), done)
        set br_remap_state_paths__column.filtered to br_remap_entries(br_get(br_remap_state_paths__column, "filtered", []), done)
        set br_remap_state_paths__columns to push(br_remap_state_paths__columns, br_remap_state_paths__column)
    end
    set state.columns to br_remap_state_paths__columns
    give back state
end
// ---- state, cursor and navigation ---------------------------------------
to br_default_options()
    give back {root: ".", width: BR_DEFAULT_WIDTH, height: BR_DEFAULT_HEIGHT, page_size: BR_DEFAULT_PAGE_SIZE, preview: yes, preview_timeout: BR_PREVIEW_TIMEOUT, preview_lines: BR_PREVIEW_LINES, trash_dir: "", journal: "", show_hidden: no, capture: "", errors: []}
end
to br_normalize_root(value)
    set br_normalize_root__clean to text.trim(to_text(value))
    if br_normalize_root__clean is "" then
        set br_normalize_root__clean to "."
    end
    give back to_text(path.normalize(br_normalize_root__clean))
end
to br_default_hooks()
    give back [{extension: "", kind: "text", command: "cat " + br_placeholder("path"), timeout: BR_PREVIEW_TIMEOUT}, {extension: "rb", kind: "text", command: "cat " + br_placeholder("path"), timeout: BR_PREVIEW_TIMEOUT}, {extension: "txt", kind: "text", command: "cat " + br_placeholder("path"), timeout: BR_PREVIEW_TIMEOUT}, {extension: "md", kind: "text", command: "cat " + br_placeholder("path"), timeout: BR_PREVIEW_TIMEOUT}, {extension: "png", kind: "image", command: "chafa " + br_placeholder("path"), timeout: BR_PREVIEW_TIMEOUT}, {extension: "jpg", kind: "image", command: "chafa " + br_placeholder("path"), timeout: BR_PREVIEW_TIMEOUT}]
end
to br_empty_preview()
    give back {status: "idle", path: "", lines: [], text: "", timed_out: no, safe: yes, elapsed: 0, exit_code: 0, hook: ""}
end
to br_stats_set(state, field, value)
    set br_stats_set__current to br_get(state, "stats", {})
    set br_stats_set__next to {scans: br_get(br_stats_set__current, "scans", 0), errors: br_get(br_stats_set__current, "errors", 0), previews: br_get(br_stats_set__current, "previews", 0), timeouts: br_get(br_stats_set__current, "timeouts", 0), renames: br_get(br_stats_set__current, "renames", 0), deletes: br_get(br_stats_set__current, "deletes", 0)}
    if field is "scans" then
        set br_stats_set__next.scans to value
    else if field is "errors" then
        set br_stats_set__next.errors to value
    else if field is "previews" then
        set br_stats_set__next.previews to value
    else if field is "timeouts" then
        set br_stats_set__next.timeouts to value
    else if field is "renames" then
        set br_stats_set__next.renames to value
    else if field is "deletes" then
        set br_stats_set__next.deletes to value
    end
    set state.stats to br_stats_set__next
    give back state
end
to br_stats_bump(state, field, delta)
    set br_stats_bump__current to br_get(br_get(state, "stats", {}), field, 0)
    give back br_stats_set(state, field, br_stats_bump__current + delta)
end
to br_initial_state(root, options)
    set br_initial_state__root to br_normalize_root(root)
    set br_initial_state__state to {root: br_initial_state__root, options: options, columns: [], focus: 0, selection: [], pending: [], width: br_clamp(br_number(br_get(options, "width", BR_DEFAULT_WIDTH), BR_DEFAULT_WIDTH), BR_MIN_WIDTH, BR_MAX_WIDTH), height: br_clamp(br_number(br_get(options, "height", BR_DEFAULT_HEIGHT), BR_DEFAULT_HEIGHT), BR_MIN_HEIGHT, BR_MAX_HEIGHT), page_size: br_clamp(br_number(br_get(options, "page_size", BR_DEFAULT_PAGE_SIZE), BR_DEFAULT_PAGE_SIZE), 1, 200), show_help: no, running: yes, message: "", preview_on: br_get(options, "preview", yes), preview: br_empty_preview(), preview_hooks: br_default_hooks(), journal_path: br_text(br_get(options, "journal", "")), trash_dir: br_text(br_get(options, "trash_dir", "")), stats: {scans: 0, errors: 0, previews: 0, timeouts: 0, renames: 0, deletes: 0}}
    set br_initial_state__column to br_make_column(br_initial_state__root, options)
    set br_initial_state__state.columns to [br_initial_state__column]
    set br_initial_state__state to br_stats_set(br_initial_state__state, "scans", 1)
    if br_initial_state__column.loaded is no then
        set br_initial_state__state to br_stats_set(br_initial_state__state, "errors", 1)
    end
    give back br_initial_state__state
end
to br_current_column(state)
    set br_current_column__columns to br_get(state, "columns", [])
    set br_current_column__focus to br_number(br_get(state, "focus", 0), 0)
    if br_current_column__focus < 0 or br_current_column__focus >= length(br_current_column__columns) then
        give back nothing
    end
    give back br_current_column__columns[br_current_column__focus]
end
to br_put_current_column(state, column)
    set state.columns to br_list_replace(state.columns, state.focus, column)
    give back state
end
to br_selected_entry(state)
    set br_selected_entry__column to br_current_column(state)
    if br_selected_entry__column is nothing then
        give back nothing
    end
    give back br_column_entry_at(br_selected_entry__column, br_get(br_selected_entry__column, "selected", 0))
end
to br_move(state, delta)
    set br_move__column to br_current_column(state)
    if br_move__column is nothing then
        give back state
    end
    set br_move__column.selected to br_number(br_get(br_move__column, "selected", 0), 0) + delta
    set br_move__column to br_keep_visible(br_move__column, state.page_size)
    set state to br_put_current_column(state, br_move__column)
    set state.message to ""
    give back state
end
to br_first(state)
    set br_first__column to br_current_column(state)
    if br_first__column is nothing then
        give back state
    end
    set br_first__column.selected to 0
    set br_first__column.offset to 0
    set state to br_put_current_column(state, br_first__column)
    give back state
end
to br_last(state)
    set br_last__column to br_current_column(state)
    if br_last__column is nothing then
        give back state
    end
    set br_last__column.selected to br_max(0, br_column_count(br_last__column) - 1)
    set br_last__column to br_keep_visible(br_last__column, state.page_size)
    set state to br_put_current_column(state, br_last__column)
    give back state
end
to br_set_filter(state, query)
    set br_set_filter__column to br_current_column(state)
    if br_set_filter__column is nothing then
        give back state
    end
    set br_set_filter__column to br_column_filtered(br_set_filter__column, query)
    set br_set_filter__column to br_keep_visible(br_set_filter__column, state.page_size)
    set state to br_put_current_column(state, br_set_filter__column)
    if text.trim(query) is "" then
        set state.message to "filter cleared"
    else
        set state.message to "filter: " + br_text(query)
    end
    give back state
end
to br_resize(state, width, height)
    set state.width to br_clamp(br_number(width, BR_DEFAULT_WIDTH), BR_MIN_WIDTH, BR_MAX_WIDTH)
    set state.height to br_clamp(br_number(height, BR_DEFAULT_HEIGHT), BR_MIN_HEIGHT, BR_MAX_HEIGHT)
    set state.page_size to br_clamp(br_max(1, state.height - 7), 1, 200)
    set br_resize__columns to []
    for each br_resize__column in state.columns
        set br_resize__columns to push(br_resize__columns, br_keep_visible(br_resize__column, state.page_size))
    end
    set state.columns to br_resize__columns
    set state.message to "resized to " + to_text(state.width) + "x" + to_text(state.height)
    give back state
end
to br_toggle_mark(state)
    set br_toggle_mark__entry to br_selected_entry(state)
    if br_toggle_mark__entry is nothing then
        set state.message to "nothing selected"
        give back state
    end
    set br_toggle_mark__path to br_get(br_toggle_mark__entry, "path", "")
    if br_list_has(state.selection, br_toggle_mark__path) is yes then
        set br_toggle_mark__next to []
        for each br_toggle_mark__marked in state.selection
            if br_toggle_mark__marked is not br_toggle_mark__path then
                set br_toggle_mark__next to push(br_toggle_mark__next, br_toggle_mark__marked)
            end
        end
        set state.selection to br_toggle_mark__next
        set state.message to "unmarked " + br_get(br_toggle_mark__entry, "name", "")
    else
        set state.selection to push(state.selection, br_toggle_mark__path)
        set state.message to "marked " + br_get(br_toggle_mark__entry, "name", "")
    end
    give back state
end
to br_mark_all(state)
    set br_mark_all__column to br_current_column(state)
    if br_mark_all__column is nothing then
        give back state
    end
    for each br_mark_all__entry in br_column_entries(br_mark_all__column)
        set br_mark_all__path to br_get(br_mark_all__entry, "path", "")
        if br_list_has(state.selection, br_mark_all__path) is no then
            set state.selection to push(state.selection, br_mark_all__path)
        end
    end
    set state.message to to_text(length(state.selection)) + " marked"
    give back state
end
to br_clear_marks(state)
    set state.selection to []
    set state.message to "selection cleared"
    give back state
end
to br_target_paths(state)
    if length(state.selection) > 0 then
        give back state.selection
    end
    set br_target_paths__entry to br_selected_entry(state)
    if br_target_paths__entry is nothing then
        give back []
    end
    give back [br_get(br_target_paths__entry, "path", "")]
end
to br_queue_scan(state, target)
    if br_list_has(state.pending, target) is no then
        set state.pending to push(state.pending, target)
    end
    give back state
end
to br_replace_column_by_path(state, column)
    set br_replace_column_by_path__columns to []
    set br_replace_column_by_path__done to no
    for each br_replace_column_by_path__current in state.columns
        if br_replace_column_by_path__current.path is column.path then
            set br_replace_column_by_path__kept to br_column_entry_at(br_replace_column_by_path__current, br_get(br_replace_column_by_path__current, "selected", 0))
            set br_replace_column_by_path__column to column
            if br_replace_column_by_path__kept is not nothing then
                set br_replace_column_by_path__target to br_get(br_replace_column_by_path__kept, "path", "")
                set br_replace_column_by_path__selected to 0
                set br_replace_column_by_path__i to 0
                for each br_replace_column_by_path__entry in br_column_entries(column)
                    if br_get(br_replace_column_by_path__entry, "path", "") is br_replace_column_by_path__target then
                        set br_replace_column_by_path__selected to br_replace_column_by_path__i
                    end
                    set br_replace_column_by_path__i to br_replace_column_by_path__i + 1
                end
                set br_replace_column_by_path__column.selected to br_replace_column_by_path__selected
            end
            set br_replace_column_by_path__columns to push(br_replace_column_by_path__columns, br_replace_column_by_path__column)
            set br_replace_column_by_path__done to yes
        else
            set br_replace_column_by_path__columns to push(br_replace_column_by_path__columns, br_replace_column_by_path__current)
        end
    end
    if br_replace_column_by_path__done is no then
        set br_replace_column_by_path__columns to push(br_replace_column_by_path__columns, column)
    end
    set state.columns to br_replace_column_by_path__columns
    give back state
end
to br_process_pending(state, limit)
    set br_process_pending__left to br_max(0, br_number(limit, 1))
    while br_process_pending__left > 0 and length(state.pending) > 0
        set br_process_pending__target to state.pending[0]
        set state.pending to br_list_remove_at(state.pending, 0)
        set br_process_pending__column to br_make_column(br_process_pending__target, state.options)
        set state to br_replace_column_by_path(state, br_process_pending__column)
        set state to br_stats_bump(state, "scans", 1)
        if br_process_pending__column.loaded is no then
            set state to br_stats_bump(state, "errors", 1)
        end
        set br_process_pending__left to br_process_pending__left - 1
    end
    give back state
end
to br_refresh_column(state, index)
    if index < 0 or index >= length(state.columns) then
        give back state
    end
    set br_refresh_column__target to state.columns[index].path
    set br_refresh_column__column to br_make_column(br_refresh_column__target, state.options)
    set state to br_replace_column_by_path(state, br_refresh_column__column)
    set state to br_stats_bump(state, "scans", 1)
    if br_refresh_column__column.loaded is no then
        set state to br_stats_bump(state, "errors", 1)
    end
    set state.message to "refreshed " + br_refresh_column__target
    give back state
end
to br_refresh_columns(state)
    set br_refresh_columns__paths to []
    set br_refresh_columns__selected to []
    for each br_refresh_columns__column in state.columns
        set br_refresh_columns__paths to push(br_refresh_columns__paths, br_refresh_columns__column.path)
        set br_refresh_columns__entry to br_column_entry_at(br_refresh_columns__column, br_get(br_refresh_columns__column, "selected", 0))
        if br_refresh_columns__entry is nothing then
            set br_refresh_columns__selected to push(br_refresh_columns__selected, "")
        else
            set br_refresh_columns__selected to push(br_refresh_columns__selected, br_get(br_refresh_columns__entry, "path", ""))
        end
    end
    set br_refresh_columns__next to []
    set state to br_stats_set(state, "scans", br_get(br_get(state, "stats", {}), "scans", 0))
    set br_refresh_columns__index to 0
    for each br_refresh_columns__path in br_refresh_columns__paths
        set br_refresh_columns__column to br_make_column(br_refresh_columns__path, state.options)
        set br_refresh_columns__wanted to br_refresh_columns__selected[br_refresh_columns__index]
        if br_refresh_columns__wanted is not "" then
            set br_refresh_columns__column to br_column_select_path(br_refresh_columns__column, br_refresh_columns__wanted, state.page_size)
        end
        set br_refresh_columns__next to push(br_refresh_columns__next, br_refresh_columns__column)
        set state to br_stats_bump(state, "scans", 1)
        if br_refresh_columns__column.loaded is no then
            set state to br_stats_bump(state, "errors", 1)
        end
        set br_refresh_columns__index to br_refresh_columns__index + 1
    end
    set br_refresh_columns__focus to br_clamp(state.focus, 0, br_max(0, length(br_refresh_columns__next) - 1))
    set state.columns to br_refresh_columns__next
    set state.focus to br_refresh_columns__focus
    give back state
end
// ---- preview hooks, timeout and isolation --------------------------------
to br_preview_hook_for(target, hooks)
    set br_preview_hook_for__extension to text.lowercase(to_text(path.extension(target)))
    for each br_preview_hook_for__hook in hooks
        if text.lowercase(br_text(br_get(br_preview_hook_for__hook, "extension", ""))) is br_preview_hook_for__extension then
            give back br_preview_hook_for__hook
        end
    end
    for each br_preview_hook_for__hook in hooks
        if br_text(br_get(br_preview_hook_for__hook, "extension", "")) is "" then
            give back br_preview_hook_for__hook
        end
    end
    give back nothing
end
to br_preview_command(hook, target)
    if hook is nothing then
        give back ""
    end
    set br_preview_command__command to br_text(br_get(hook, "command", ""))
    give back text.replace(br_preview_command__command, br_placeholder("path"), br_text(target))
end
to br_preview_execute(target, hook, options, outcome)
    set br_preview_execute__timeout to br_number(br_get(options, "preview_timeout", BR_PREVIEW_TIMEOUT), BR_PREVIEW_TIMEOUT)
    if hook is not nothing then
        set br_preview_execute__timeout to br_number(br_get(hook, "timeout", br_preview_execute__timeout), br_preview_execute__timeout)
    end
    if br_preview_execute__timeout <= 0 then
        set br_preview_execute__timeout to BR_PREVIEW_TIMEOUT
    end
    set br_preview_execute__max_lines to br_clamp(br_number(br_get(options, "preview_lines", BR_PREVIEW_LINES), BR_PREVIEW_LINES), 1, BR_PREVIEW_MAX_LINES)
    set br_preview_execute__max_width to br_clamp(br_number(br_get(options, "preview_width", BR_PREVIEW_LINE_WIDTH), BR_PREVIEW_LINE_WIDTH), 20, 1000)
    set br_preview_execute__base to {status: "unavailable", path: br_text(target), lines: ["no preview runner available"], text: "", timed_out: no, safe: yes, elapsed: 0, exit_code: 0, hook: br_preview_command(hook, target)}
    if outcome is nothing or is_record(outcome) is no then
        give back br_preview_execute__base
    end
    set br_preview_execute__elapsed to br_number(br_get(outcome, "elapsed", 0), 0)
    set br_preview_execute__exit to br_number(br_get(outcome, "exit_code", 0), 0)
    set br_preview_execute__stdout to br_text(br_get(outcome, "stdout", ""))
    set br_preview_execute__stderr to br_text(br_get(outcome, "stderr", ""))
    if br_preview_execute__elapsed > br_preview_execute__timeout or br_get(outcome, "timed_out", no) is yes then
        give back {status: "timeout", path: br_text(target), lines: ["preview timed out after " + to_text(br_preview_execute__timeout) + "s"], text: "", timed_out: yes, safe: yes, elapsed: br_preview_execute__elapsed, exit_code: br_preview_execute__exit, hook: br_preview_command(hook, target)}
    end
    if br_get(outcome, "ok", no) is no or br_preview_execute__exit is not 0 then
        set br_preview_execute__detail to br_clean_lines(br_preview_execute__stderr, 3, br_preview_execute__max_width)
        set br_preview_execute__line to "preview failed"
        if length(br_preview_execute__detail) > 0 and br_preview_execute__detail[0] is not "" then
            set br_preview_execute__line to br_preview_execute__line + ": " + br_preview_execute__detail[0]
        end
        give back {status: "error", path: br_text(target), lines: [br_preview_execute__line], text: "", timed_out: no, safe: yes, elapsed: br_preview_execute__elapsed, exit_code: br_preview_execute__exit, hook: br_preview_command(hook, target)}
    end
    set br_preview_execute__bounded to br_preview_execute__stdout
    if length(br_preview_execute__bounded) > BR_PREVIEW_MAX_BYTES then
        set br_preview_execute__bounded to text.slice(br_preview_execute__bounded, 0, BR_PREVIEW_MAX_BYTES)
    end
    set br_preview_execute__lines to br_clean_lines(br_preview_execute__bounded, br_preview_execute__max_lines, br_preview_execute__max_width)
    give back {status: "ok", path: br_text(target), lines: br_preview_execute__lines, text: text.join(br_preview_execute__lines, "\n"), timed_out: no, safe: yes, elapsed: br_preview_execute__elapsed, exit_code: br_preview_execute__exit, hook: br_preview_command(hook, target)}
end
to br_read_preview_file(target, options)
    set br_read_preview_file__max_lines to br_clamp(br_number(br_get(options, "preview_lines", BR_PREVIEW_LINES), BR_PREVIEW_LINES), 1, BR_PREVIEW_MAX_LINES)
    set br_read_preview_file__max_width to br_clamp(br_number(br_get(options, "preview_width", BR_PREVIEW_LINE_WIDTH), BR_PREVIEW_LINE_WIDTH), 20, 1000)
    set br_read_preview_file__root to br_text(br_get(options, "root", ""))
    if br_is_special_path(target) is yes then
        give back {status: "blocked", path: br_text(target), lines: ["preview blocked: special file"], text: "", timed_out: no, safe: no, elapsed: 0, exit_code: 1, hook: ""}
    end
    if br_read_preview_file__root is not "" and br_path_within(br_read_preview_file__root, target) is no then
        give back {status: "blocked", path: br_text(target), lines: ["preview blocked: outside the browse root"], text: "", timed_out: no, safe: no, elapsed: 0, exit_code: 1, hook: ""}
    end
    if files.exists(target) is no then
        give back {status: "error", path: br_text(target), lines: ["file is not readable"], text: "", timed_out: no, safe: yes, elapsed: 0, exit_code: 1, hook: ""}
    end
    // BROOT-005: Redblue has no lstat/realpath/size or streaming read, so a
    // symlink is indistinguishable from its target and the byte cap can only
    // be applied after the whole file has been read.
    try
        set br_read_preview_file__source to files.read(target)
    catch br_read_preview_file__problem
        give back {status: "error", path: br_text(target), lines: ["file is not readable"], text: "", timed_out: no, safe: yes, elapsed: 0, exit_code: 1, hook: ""}
    end
    if length(br_read_preview_file__source) > BR_PREVIEW_MAX_BYTES then
        set br_read_preview_file__source to text.slice(br_read_preview_file__source, 0, BR_PREVIEW_MAX_BYTES)
    end
    set br_read_preview_file__lines to br_clean_lines(br_read_preview_file__source, br_read_preview_file__max_lines, br_read_preview_file__max_width)
    give back {status: "ok", path: br_text(target), lines: br_read_preview_file__lines, text: text.join(br_read_preview_file__lines, "\n"), timed_out: no, safe: yes, elapsed: 0, exit_code: 0, hook: "safe-reader"}
end
to br_capture_for(state, target)
    for each br_capture_for__capture in br_get(state, "captures", [])
        if br_get(br_capture_for__capture, "path", "") is target then
            give back br_get(br_capture_for__capture, "outcome", nothing)
        end
    end
    give back nothing
end
to br_refresh_preview(state)
    if br_get(state, "preview_on", yes) is no then
        set state.preview to br_empty_preview()
        give back state
    end
    set br_refresh_preview__entry to br_selected_entry(state)
    if br_refresh_preview__entry is nothing then
        set state.preview to br_empty_preview()
        give back state
    end
    set br_refresh_preview__target to br_get(br_refresh_preview__entry, "path", "")
    set br_refresh_preview__kind to br_get(br_refresh_preview__entry, "kind", "file")
    if br_kind_is_dir(br_refresh_preview__kind) is yes then
        set state.preview to {status: "directory", path: br_refresh_preview__target, lines: ["directory: " + br_refresh_preview__target, "press Enter or l to open"], text: "", timed_out: no, safe: yes, elapsed: 0, exit_code: 0, hook: ""}
        give back state
    end
    set br_refresh_preview__hook to br_preview_hook_for(br_refresh_preview__target, br_get(state, "preview_hooks", br_default_hooks()))
    set br_refresh_preview__captured to br_capture_for(state, br_refresh_preview__target)
    if br_refresh_preview__captured is not nothing then
        set state.preview to br_preview_execute(br_refresh_preview__target, br_refresh_preview__hook, {preview_timeout: br_get(state.options, "preview_timeout", BR_PREVIEW_TIMEOUT), preview_lines: br_get(state.options, "preview_lines", BR_PREVIEW_LINES)}, br_refresh_preview__captured)
    else
        set br_refresh_preview__read_options to {preview_lines: br_get(state.options, "preview_lines", BR_PREVIEW_LINES), preview_width: br_get(state.options, "preview_width", BR_PREVIEW_LINE_WIDTH), root: br_get(state, "root", "")}
        set state.preview to br_read_preview_file(br_refresh_preview__target, br_refresh_preview__read_options)
    end
    set state to br_stats_bump(state, "previews", 1)
    if br_get(state.preview, "timed_out", no) is yes then
        set state to br_stats_bump(state, "timeouts", 1)
    end
    give back state
end
to br_open_path(state, target)
    set br_open_path__path to to_text(target)
    set br_open_path__next to state.focus + 1
    if br_open_path__next < length(state.columns) then
        if state.columns[br_open_path__next].path is br_open_path__path then
            set state.columns to br_take(state.columns, br_open_path__next + 1)
            set state.focus to br_open_path__next
            set state.message to ""
            give back br_refresh_preview(state)
        end
    end
    set br_open_path__column to br_make_column(br_open_path__path, state.options)
    set state.columns to br_take(state.columns, state.focus + 1)
    set state.columns to push(state.columns, br_open_path__column)
    set state.focus to length(state.columns) - 1
    set state to br_stats_bump(state, "scans", 1)
    if br_open_path__column.loaded is no then
        set state to br_stats_bump(state, "errors", 1)
        set state.message to "cannot read " + br_open_path__path
    else
        set state.message to ""
    end
    give back br_refresh_preview(state)
end
to br_open_selected(state)
    set br_open_selected__entry to br_selected_entry(state)
    if br_open_selected__entry is nothing then
        set state.message to "nothing selected"
        give back state
    end
    set br_open_selected__kind to br_text(br_get(br_open_selected__entry, "kind", "file"))
    if br_kind_is_dir(br_open_selected__kind) is yes then
        give back br_open_path(state, br_get(br_open_selected__entry, "path", ""))
    end
    return br_refresh_preview(state)
end
to br_go_back(state)
    if state.focus > 0 then
        set state.focus to state.focus - 1
        set state.message to ""
    else
        set br_go_back__column to br_current_column(state)
        if br_go_back__column is not nothing and br_text(br_get(br_go_back__column, "filter", "")) is not "" then
            set state to br_set_filter(state, "")
        else
            set state.message to "already at the first column"
        end
    end
    give back br_refresh_preview(state)
end
to br_go_parent(state)
    set br_go_parent__column to br_current_column(state)
    if br_go_parent__column is nothing then
        give back state
    end
    set br_go_parent__parent to path.parent(br_go_parent__column.path)
    if br_go_parent__parent is nothing then
        set state.message to "no parent directory"
        give back state
    end
    if to_text(br_go_parent__parent) is br_go_parent__column.path then
        set state.message to "no parent directory"
        give back state
    end
    give back br_open_path(state, to_text(br_go_parent__parent))
end
to br_split_path_segments(query)
    set br_split_path_segments__out to []
    for each br_split_path_segments__part in text.split(to_text(query), "/")
        if br_split_path_segments__part is not "" and br_split_path_segments__part is not "." then
            set br_split_path_segments__out to push(br_split_path_segments__out, br_split_path_segments__part)
        end
    end
    give back br_split_path_segments__out
end
to br_fuzzy_open(state, query)
    set br_fuzzy_open__segments to br_split_path_segments(query)
    if length(br_fuzzy_open__segments) is 0 then
        set state.message to "empty path query"
        give back state
    end
    set br_fuzzy_open__base to state.root
    set br_fuzzy_open__column to br_make_column(br_fuzzy_open__base, state.options)
    set br_fuzzy_open__columns to [br_fuzzy_open__column]
    set br_fuzzy_open__path to br_fuzzy_open__base
    set br_fuzzy_open__i to 0
    set br_fuzzy_open__failed to no
    while br_fuzzy_open__i < length(br_fuzzy_open__segments)
        set br_fuzzy_open__segment to br_fuzzy_open__segments[br_fuzzy_open__i]
        set br_fuzzy_open__dirs_only to yes
        if br_fuzzy_open__i is length(br_fuzzy_open__segments) - 1 then
            set br_fuzzy_open__dirs_only to no
        end
        set br_fuzzy_open__entry to br_best_match(br_get(br_fuzzy_open__column, "entries", []), br_fuzzy_open__segment, br_fuzzy_open__dirs_only)
        if br_fuzzy_open__entry is nothing then
            set br_fuzzy_open__failed to yes
            set br_fuzzy_open__i to length(br_fuzzy_open__segments)
        else
            set br_fuzzy_open__path to br_get(br_fuzzy_open__entry, "path", br_fuzzy_open__path)
            set br_fuzzy_open__column to br_column_select_path(br_fuzzy_open__column, br_fuzzy_open__path, state.page_size)
            set br_fuzzy_open__columns to br_list_replace(br_fuzzy_open__columns, length(br_fuzzy_open__columns) - 1, br_fuzzy_open__column)
            if br_kind_is_dir(br_get(br_fuzzy_open__entry, "kind", "file")) is yes then
                set br_fuzzy_open__column to br_make_column(br_fuzzy_open__path, state.options)
                set br_fuzzy_open__columns to push(br_fuzzy_open__columns, br_fuzzy_open__column)
            else
                set br_fuzzy_open__i to length(br_fuzzy_open__segments)
            end
            set br_fuzzy_open__i to br_fuzzy_open__i + 1
        end
    end
    if br_fuzzy_open__failed is yes then
        set state.message to "no fuzzy match for " + br_text(query)
        give back state
    end
    set state.columns to br_fuzzy_open__columns
    set state.focus to length(state.columns) - 1
    set state to br_stats_bump(state, "scans", length(state.columns))
    set state.message to "opened " + br_fuzzy_open__path
    give back br_refresh_preview(state)
end
// ---- bulk rename and delete planning ------------------------------------
to br_valid_new_name(value)
    if text.trim(value) is "" then
        give back no
    end
    if value is "." or value is ".." then
        give back no
    end
    if text.contains(value, "/") or text.contains(value, "\\") then
        give back no
    end
    if br_sanitize_line(value, 0) is not value then
        give back no
    end
    give back yes
end
to br_plan_item(source, target, name, new_name, changed, ok, error)
    give back {source: source, target: target, name: name, new_name: new_name, changed: changed, ok: ok, error: error}
end
to br_plan_mark(items, index, error)
    set br_plan_mark__item to items[index]
    set br_plan_mark__updated to br_plan_item(br_get(br_plan_mark__item, "source", ""), br_get(br_plan_mark__item, "target", ""), br_get(br_plan_mark__item, "name", ""), br_get(br_plan_mark__item, "new_name", ""), br_get(br_plan_mark__item, "changed", no), no, error)
    give back br_list_replace(items, index, br_plan_mark__updated)
end
to br_rename_plan(sources, pattern, replacement)
    set br_rename_plan__items to []
    set br_rename_plan__errors to []
    set br_rename_plan__directory to ""
    for each br_rename_plan__source in sources
        set br_rename_plan__source_text to to_text(br_rename_plan__source)
        set br_rename_plan__parent to path.parent(br_rename_plan__source_text)
        if br_rename_plan__parent is not nothing then
            if br_rename_plan__directory is "" then
                set br_rename_plan__directory to to_text(br_rename_plan__parent)
            else if to_text(br_rename_plan__parent) is not br_rename_plan__directory then
                set br_rename_plan__errors to push(br_rename_plan__errors, "sources must share one directory")
            end
        end
        set br_rename_plan__name to path.filename(br_rename_plan__source_text)
        if br_rename_plan__name is nothing then
            set br_rename_plan__errors to push(br_rename_plan__errors, "source has no filename: " + br_rename_plan__source_text)
            set br_rename_plan__items to push(br_rename_plan__items, br_plan_item(br_rename_plan__source_text, "", "", "", no, no, "source has no filename"))
        else
            set br_rename_plan__new_name to ""
            set br_rename_plan__failed to no
            try
                set br_rename_plan__new_name to regex.replace(to_text(br_rename_plan__name), pattern, replacement)
            catch br_rename_plan__problem
                set br_rename_plan__failed to yes
                set br_rename_plan__errors to push(br_rename_plan__errors, "invalid rename pattern: " + to_text(pattern))
            end
            if br_rename_plan__failed is yes then
                set br_rename_plan__items to push(br_rename_plan__items, br_plan_item(br_rename_plan__source_text, "", to_text(br_rename_plan__name), "", no, no, "invalid rename pattern"))
            else
                set br_rename_plan__target to to_text(path.join(br_rename_plan__directory, br_rename_plan__new_name))
                set br_rename_plan__changed to br_rename_plan__new_name is not to_text(br_rename_plan__name)
                set br_rename_plan__error to ""
                if br_valid_new_name(br_rename_plan__new_name) is no then
                    set br_rename_plan__error to "invalid target name: " + br_rename_plan__new_name
                    set br_rename_plan__errors to push(br_rename_plan__errors, br_rename_plan__error)
                else if br_rename_plan__changed is yes and files.exists(br_rename_plan__target) is yes then
                    set br_rename_plan__error to "target already exists: " + br_rename_plan__new_name
                    set br_rename_plan__errors to push(br_rename_plan__errors, br_rename_plan__error)
                end
                if br_rename_plan__error is "" then
                    set br_rename_plan__items to push(br_rename_plan__items, br_plan_item(br_rename_plan__source_text, br_rename_plan__target, to_text(br_rename_plan__name), br_rename_plan__new_name, br_rename_plan__changed, yes, ""))
                else
                    set br_rename_plan__items to push(br_rename_plan__items, br_plan_item(br_rename_plan__source_text, br_rename_plan__target, to_text(br_rename_plan__name), br_rename_plan__new_name, br_rename_plan__changed, no, br_rename_plan__error))
                end
            end
        end
    end
    set br_rename_plan__i to 0
    while br_rename_plan__i < length(br_rename_plan__items)
        set br_rename_plan__j to br_rename_plan__i + 1
        while br_rename_plan__j < length(br_rename_plan__items)
            set br_rename_plan__left to br_rename_plan__items[br_rename_plan__i]
            set br_rename_plan__right to br_rename_plan__items[br_rename_plan__j]
            if br_get(br_rename_plan__left, "changed", no) is yes and br_get(br_rename_plan__right, "changed", no) is yes then
                if br_get(br_rename_plan__left, "target", "") is br_get(br_rename_plan__right, "target", "") then
                    if br_get(br_rename_plan__left, "error", "") is "" then
                        set br_rename_plan__items to br_plan_mark(br_rename_plan__items, br_rename_plan__i, "duplicate target: " + br_get(br_rename_plan__left, "new_name", ""))
                        set br_rename_plan__errors to push(br_rename_plan__errors, "duplicate target: " + br_get(br_rename_plan__left, "new_name", ""))
                    end
                    if br_get(br_rename_plan__right, "error", "") is "" then
                        set br_rename_plan__items to br_plan_mark(br_rename_plan__items, br_rename_plan__j, "duplicate target: " + br_get(br_rename_plan__right, "new_name", ""))
                        set br_rename_plan__errors to push(br_rename_plan__errors, "duplicate target: " + br_get(br_rename_plan__right, "new_name", ""))
                    end
                end
            end
            set br_rename_plan__j to br_rename_plan__j + 1
        end
        set br_rename_plan__i to br_rename_plan__i + 1
    end
    set br_rename_plan__ok to yes
    set br_rename_plan__changed_count to 0
    set br_rename_plan__conflict_count to 0
    for each br_rename_plan__item in br_rename_plan__items
        if br_get(br_rename_plan__item, "ok", no) is no then
            set br_rename_plan__ok to no
            set br_rename_plan__conflict_count to br_rename_plan__conflict_count + 1
        end
        if br_get(br_rename_plan__item, "changed", no) is yes then
            set br_rename_plan__changed_count to br_rename_plan__changed_count + 1
        end
    end
    if length(br_rename_plan__errors) > 0 then
        set br_rename_plan__ok to no
    end
    give back {ok: br_rename_plan__ok, items: br_rename_plan__items, errors: br_rename_plan__errors, directory: br_rename_plan__directory, changed_count: br_rename_plan__changed_count, conflict_count: br_rename_plan__conflict_count}
end
to br_unique_trash_target(trash_dir, name, stamp)
    set br_unique_trash_target__prefix to ""
    if to_text(stamp) is not "" then
        set br_unique_trash_target__prefix to to_text(stamp) + "-"
    end
    set br_unique_trash_target__candidate to to_text(path.join(trash_dir, br_unique_trash_target__prefix + name))
    set br_unique_trash_target__i to 0
    while files.exists(br_unique_trash_target__candidate) is yes and br_unique_trash_target__i < BR_TRASH_MAX_ATTEMPTS
        set br_unique_trash_target__candidate to to_text(path.join(trash_dir, br_unique_trash_target__prefix + to_text(br_unique_trash_target__i) + "-" + name))
        set br_unique_trash_target__i to br_unique_trash_target__i + 1
    end
    if files.exists(br_unique_trash_target__candidate) is yes then
        give back ""
    end
    give back br_unique_trash_target__candidate
end
to br_plural_entries(count)
    if count is 1 then
        give back "entry"
    end
    give back "entries"
end
to br_delete_plan(sources, options)
    set br_delete_plan__trash to br_text(br_get(options, "trash_dir", ""))
    set br_delete_plan__stamp to br_number(br_get(options, "stamp", time.now().seconds), time.now().seconds)
    set br_delete_plan__items to []
    set br_delete_plan__errors to []
    if br_delete_plan__trash is not "" then
        try
            path.list(br_delete_plan__trash)
        catch br_delete_plan__problem
            set br_delete_plan__errors to push(br_delete_plan__errors, "trash directory is not readable: " + br_delete_plan__trash)
            set br_delete_plan__trash to ""
        end
    end
    for each br_delete_plan__source in sources
        set br_delete_plan__source_text to to_text(br_delete_plan__source)
        set br_delete_plan__name to path.filename(br_delete_plan__source_text)
        if br_delete_plan__name is nothing then
            set br_delete_plan__errors to push(br_delete_plan__errors, "source has no filename: " + br_delete_plan__source_text)
            set br_delete_plan__items to push(br_delete_plan__items, {source: br_delete_plan__source_text, target: "", name: "", mode: "delete", ok: no, error: "source has no filename"})
        else if files.exists(br_delete_plan__source_text) is no then
            set br_delete_plan__errors to push(br_delete_plan__errors, "source does not exist: " + br_delete_plan__source_text)
            set br_delete_plan__items to push(br_delete_plan__items, {source: br_delete_plan__source_text, target: "", name: to_text(br_delete_plan__name), mode: "delete", ok: no, error: "source does not exist"})
        else if br_delete_plan__trash is not "" then
            set br_delete_plan__target to br_unique_trash_target(br_delete_plan__trash, to_text(br_delete_plan__name), br_delete_plan__stamp)
            if br_delete_plan__target is "" then
                set br_delete_plan__error to "trash target exhausted: " + to_text(br_delete_plan__name)
                set br_delete_plan__errors to push(br_delete_plan__errors, br_delete_plan__error)
                set br_delete_plan__items to push(br_delete_plan__items, {source: br_delete_plan__source_text, target: "", name: to_text(br_delete_plan__name), mode: "trash", ok: no, error: br_delete_plan__error})
            else
                set br_delete_plan__items to push(br_delete_plan__items, {source: br_delete_plan__source_text, target: br_delete_plan__target, name: to_text(br_delete_plan__name), mode: "trash", ok: yes, error: ""})
            end
        else
            set br_delete_plan__items to push(br_delete_plan__items, {source: br_delete_plan__source_text, target: "", name: to_text(br_delete_plan__name), mode: "delete", ok: yes, error: ""})
        end
    end
    set br_delete_plan__mode to "delete"
    if br_delete_plan__trash is not "" then
        set br_delete_plan__mode to "trash"
    end
    give back {ok: length(br_delete_plan__errors) is 0, items: br_delete_plan__items, errors: br_delete_plan__errors, trash_dir: br_delete_plan__trash, mode: br_delete_plan__mode, stamp: br_delete_plan__stamp}
end
// ---- undo journal --------------------------------------------------------
to br_take_last(values, count)
    set br_take_last__out to []
    set br_take_last__start to br_max(0, length(values) - count)
    set br_take_last__i to 0
    for each br_take_last__value in values
        if br_take_last__i >= br_take_last__start then
            set br_take_last__out to push(br_take_last__out, br_take_last__value)
        end
        set br_take_last__i to br_take_last__i + 1
    end
    give back br_take_last__out
end
to br_journal_operation_allowed(operation)
    if operation is "rename" or operation is "trash" or operation is "delete" then
        give back yes
    end
    give back no
end
to br_normalize_journal_entry(entry)
    if is_record(entry) is no then
        give back nothing
    end
    set br_normalize_journal_entry__operation to br_get(entry, "operation", nothing)
    set br_normalize_journal_entry__source to br_get(entry, "source", nothing)
    set br_normalize_journal_entry__target to br_get(entry, "target", nothing)
    set br_normalize_journal_entry__status to br_get(entry, "status", nothing)
    if is_text(br_normalize_journal_entry__operation) is no or br_journal_operation_allowed(br_normalize_journal_entry__operation) is no then
        give back nothing
    end
    if is_text(br_normalize_journal_entry__source) is no then
        give back nothing
    end
    if is_text(br_normalize_journal_entry__target) is no then
        give back nothing
    end
    if is_text(br_normalize_journal_entry__status) is no then
        give back nothing
    end
    if br_normalize_journal_entry__status is not "applied" and br_normalize_journal_entry__status is not "undone" then
        give back nothing
    end
    if br_normalize_journal_entry__source is "" then
        give back nothing
    end
    if br_normalize_journal_entry__operation is not "delete" and br_normalize_journal_entry__target is "" then
        give back nothing
    end
    give back {operation: br_normalize_journal_entry__operation, source: br_normalize_journal_entry__source, target: br_normalize_journal_entry__target, status: br_normalize_journal_entry__status, at: br_number(br_get(entry, "at", 0), 0)}
end
to br_load_journal(journal_path)
    if br_text(journal_path) is "" then
        give back []
    end
    if files.exists(journal_path) is no then
        give back []
    end
    // BROOT-005: no size or streaming read means the whole journal must be
    // read before it can be bounded, but only well-typed recent entries survive.
    try
        set br_load_journal__raw to files.read(journal_path)
    catch br_load_journal__problem
        give back []
    end
    if length(br_load_journal__raw) > BR_JOURNAL_MAX_BYTES then
        give back []
    end
    try
        set br_load_journal__payload to json.parse(br_load_journal__raw)
    catch br_load_journal__problem
        give back []
    end
    if is_record(br_load_journal__payload) is no then
        give back []
    end
    set br_load_journal__entries to br_get(br_load_journal__payload, "entries", [])
    if is_list(br_load_journal__entries) is no then
        give back []
    end
    set br_load_journal__valid to []
    for each br_load_journal__entry in br_load_journal__entries
        set br_load_journal__normalized to br_normalize_journal_entry(br_load_journal__entry)
        if br_load_journal__normalized is not nothing then
            set br_load_journal__valid to push(br_load_journal__valid, br_load_journal__normalized)
        end
    end
    give back br_take_last(br_load_journal__valid, BR_JOURNAL_MAX_ENTRIES)
end
to br_save_journal(journal_path, entries)
    if br_text(journal_path) is "" then
        give back no
    end
    set br_save_journal__bounded to br_take_last(entries, BR_JOURNAL_MAX_ENTRIES)
    set br_save_journal__payload to {version: BR_JOURNAL_VERSION, app: BR_APP_NAME, saved_at: time.now().seconds, entries: br_save_journal__bounded}
    set br_save_journal__encoded to json.stringify(br_save_journal__payload) + "\n"
    while length(br_save_journal__encoded) > BR_JOURNAL_MAX_BYTES and length(br_save_journal__bounded) > 1
        set br_save_journal__bounded to br_take_last(br_save_journal__bounded, length(br_save_journal__bounded) - 1)
        set br_save_journal__payload to {version: BR_JOURNAL_VERSION, app: BR_APP_NAME, saved_at: time.now().seconds, entries: br_save_journal__bounded}
        set br_save_journal__encoded to json.stringify(br_save_journal__payload) + "\n"
    end
    if length(br_save_journal__encoded) > BR_JOURNAL_MAX_BYTES then
        give back no
    end
    set br_save_journal__stamp to to_text(time.now().seconds) + "-" + to_text(br_get(time.now(), "nanoseconds", 0)) + "-" + to_text(random())
    set br_save_journal__temporary to to_text(journal_path) + ".tmp." + br_save_journal__stamp
    set br_save_journal__attempt to 0
    while files.exists(br_save_journal__temporary) is yes and br_save_journal__attempt < 100
        set br_save_journal__attempt to br_save_journal__attempt + 1
        set br_save_journal__temporary to to_text(journal_path) + ".tmp." + br_save_journal__stamp + "-" + to_text(br_save_journal__attempt) + "-" + to_text(random())
    end
    if files.exists(br_save_journal__temporary) is yes then
        give back no
    end
    try
        files.write(br_save_journal__temporary, br_save_journal__encoded)
        files.rename(br_save_journal__temporary, journal_path)
        give back yes
    catch br_save_journal__problem
        if files.exists(br_save_journal__temporary) is yes then
            try
                files.delete(br_save_journal__temporary)
            catch br_save_journal__cleanup
                give back no
            end
        end
        give back no
    end
end
to br_journal_record(operation, source, target, status)
    give back {operation: operation, source: source, target: target, status: status, at: time.now().seconds}
end
to br_journal_replace_entry(entries, index, replacement)
    give back br_list_replace(entries, index, replacement)
end
to br_last_applied_journal_index(entries)
    set br_last_applied_journal_index__i to length(entries) - 1
    while br_last_applied_journal_index__i >= 0
        set br_last_applied_journal_index__entry to entries[br_last_applied_journal_index__i]
        if br_get(br_last_applied_journal_index__entry, "status", "") is "applied" then
            give back br_last_applied_journal_index__i
        end
        set br_last_applied_journal_index__i to br_last_applied_journal_index__i - 1
    end
    give back nothing
end
to br_rollback_renames(done)
    set br_rollback_renames__failures to []
    set br_rollback_renames__i to length(done) - 1
    while br_rollback_renames__i >= 0
        set br_rollback_renames__item to done[br_rollback_renames__i]
        try
            files.rename(br_get(br_rollback_renames__item, "target", ""), br_get(br_rollback_renames__item, "source", ""))
        catch br_rollback_renames__problem
            set br_rollback_renames__failures to push(br_rollback_renames__failures, br_rollback_renames__item)
        end
        set br_rollback_renames__i to br_rollback_renames__i - 1
    end
    give back br_rollback_renames__failures
end
to br_rollback_trash_deletes(done)
    set br_rollback_trash_deletes__failures to []
    set br_rollback_trash_deletes__permanent to []
    set br_rollback_trash_deletes__i to length(done) - 1
    while br_rollback_trash_deletes__i >= 0
        set br_rollback_trash_deletes__item to done[br_rollback_trash_deletes__i]
        if br_get(br_rollback_trash_deletes__item, "mode", "delete") is "trash" then
            try
                files.rename(br_get(br_rollback_trash_deletes__item, "target", ""), br_get(br_rollback_trash_deletes__item, "source", ""))
            catch br_rollback_trash_deletes__problem
                set br_rollback_trash_deletes__failures to push(br_rollback_trash_deletes__failures, br_rollback_trash_deletes__item)
            end
        else
            set br_rollback_trash_deletes__permanent to push(br_rollback_trash_deletes__permanent, br_rollback_trash_deletes__item)
        end
        set br_rollback_trash_deletes__i to br_rollback_trash_deletes__i - 1
    end
    give back {failures: br_rollback_trash_deletes__failures, permanent: br_rollback_trash_deletes__permanent}
end
to br_apply_rename_plan(state, plan)
    if br_get(plan, "ok", no) is no then
        set state.message to "rename conflicts: " + text.join(br_get(plan, "errors", []), "; ")
        give back {ok: no, state: state, journal: [], message: state.message}
    end
    set br_apply_rename_plan__done to []
    set br_apply_rename_plan__failed to nothing
    for each br_apply_rename_plan__item in br_get(plan, "items", [])
        if br_get(br_apply_rename_plan__item, "changed", no) is yes and br_apply_rename_plan__failed is nothing then
            try
                files.rename(br_get(br_apply_rename_plan__item, "source", ""), br_get(br_apply_rename_plan__item, "target", ""))
                set br_apply_rename_plan__done to push(br_apply_rename_plan__done, br_apply_rename_plan__item)
            catch br_apply_rename_plan__problem
                set br_apply_rename_plan__failed to br_apply_rename_plan__item
            end
        end
    end
    if br_apply_rename_plan__failed is not nothing then
        set br_apply_rename_plan__rollback to br_rollback_renames(br_apply_rename_plan__done)
        if length(br_apply_rename_plan__rollback) > 0 then
            set state.message to "rename failed and rollback failed for " + to_text(length(br_apply_rename_plan__rollback)) + " " + br_plural_entries(length(br_apply_rename_plan__rollback)) + "; manual recovery required"
        else
            set state.message to "rename failed and was rolled back"
        end
        give back {ok: no, state: state, journal: [], saved: no, rolled_back: length(br_apply_rename_plan__rollback) is 0, rollback_failures: br_apply_rename_plan__rollback, message: state.message}
    end
    set br_apply_rename_plan__journal to br_load_journal(state.journal_path)
    set br_apply_rename_plan__saved to yes
    if length(br_apply_rename_plan__done) > 0 then
        for each br_apply_rename_plan__item in br_apply_rename_plan__done
            set br_apply_rename_plan__journal to push(br_apply_rename_plan__journal, br_journal_record("rename", br_get(br_apply_rename_plan__item, "source", ""), br_get(br_apply_rename_plan__item, "target", ""), "applied"))
        end
        set br_apply_rename_plan__saved to br_save_journal(state.journal_path, br_apply_rename_plan__journal)
    end
    if br_text(state.journal_path) is not "" and br_apply_rename_plan__saved is no then
        set br_apply_rename_plan__rollback to br_rollback_renames(br_apply_rename_plan__done)
        if length(br_apply_rename_plan__rollback) > 0 then
            set state.message to "journal save failed and rollback failed for " + to_text(length(br_apply_rename_plan__rollback)) + " " + br_plural_entries(length(br_apply_rename_plan__rollback)) + "; manual recovery required"
        else
            set state.message to "journal save failed; renames rolled back"
        end
        give back {ok: no, state: state, journal: br_apply_rename_plan__journal, saved: no, rolled_back: length(br_apply_rename_plan__rollback) is 0, rollback_failures: br_apply_rename_plan__rollback, message: state.message}
    end
    set state to br_remap_state_paths(state, br_apply_rename_plan__done)
    set state to br_stats_bump(state, "renames", length(br_apply_rename_plan__done))
    set state to br_refresh_columns(state)
    set state.message to "renamed " + to_text(length(br_apply_rename_plan__done)) + " " + br_plural_entries(length(br_apply_rename_plan__done))
    give back {ok: yes, state: state, journal: br_apply_rename_plan__journal, saved: br_apply_rename_plan__saved, rolled_back: no, message: state.message}
end
to br_apply_delete_plan(state, plan)
    if br_get(plan, "ok", no) is no then
        set state.message to "delete conflicts: " + text.join(br_get(plan, "errors", []), "; ")
        give back {ok: no, state: state, journal: [], message: state.message}
    end
    set br_apply_delete_plan__done to []
    set br_apply_delete_plan__failed to nothing
    for each br_apply_delete_plan__item in br_get(plan, "items", [])
        if br_get(br_apply_delete_plan__item, "ok", no) is yes and br_apply_delete_plan__failed is nothing then
            try
                if br_get(br_apply_delete_plan__item, "mode", "delete") is "trash" then
                    files.rename(br_get(br_apply_delete_plan__item, "source", ""), br_get(br_apply_delete_plan__item, "target", ""))
                else
                    files.delete(br_get(br_apply_delete_plan__item, "source", ""))
                end
                set br_apply_delete_plan__done to push(br_apply_delete_plan__done, br_apply_delete_plan__item)
            catch br_apply_delete_plan__problem
                set br_apply_delete_plan__failed to br_apply_delete_plan__item
            end
        end
    end
    if br_apply_delete_plan__failed is not nothing then
        set br_apply_delete_plan__rollback to br_rollback_trash_deletes(br_apply_delete_plan__done)
        if length(br_apply_delete_plan__rollback.failures) > 0 then
            set state.message to "delete failed and rollback failed for " + to_text(length(br_apply_delete_plan__rollback.failures)) + " " + br_plural_entries(length(br_apply_delete_plan__rollback.failures)) + "; manual recovery required"
        else if length(br_apply_delete_plan__rollback.permanent) > 0 then
            set state.message to "delete failed; permanent deletes cannot be rolled back"
        else
            set state.message to "delete failed and was rolled back"
        end
        give back {ok: no, state: state, journal: [], saved: no, rolled_back: length(br_apply_delete_plan__rollback.failures) is 0 and length(br_apply_delete_plan__rollback.permanent) is 0, rollback_failures: br_apply_delete_plan__rollback.failures, permanent_failures: br_apply_delete_plan__rollback.permanent, message: state.message}
    end
    set br_apply_delete_plan__journal to br_load_journal(state.journal_path)
    set br_apply_delete_plan__saved to yes
    if length(br_apply_delete_plan__done) > 0 then
        for each br_apply_delete_plan__item in br_apply_delete_plan__done
            set br_apply_delete_plan__op to "delete"
            if br_get(br_apply_delete_plan__item, "mode", "delete") is "trash" then
                set br_apply_delete_plan__op to "trash"
            end
            set br_apply_delete_plan__journal to push(br_apply_delete_plan__journal, br_journal_record(br_apply_delete_plan__op, br_get(br_apply_delete_plan__item, "source", ""), br_get(br_apply_delete_plan__item, "target", ""), "applied"))
        end
        set br_apply_delete_plan__saved to br_save_journal(state.journal_path, br_apply_delete_plan__journal)
    end
    if br_text(state.journal_path) is not "" and br_apply_delete_plan__saved is no then
        set br_apply_delete_plan__rollback to br_rollback_trash_deletes(br_apply_delete_plan__done)
        if length(br_apply_delete_plan__rollback.failures) > 0 or length(br_apply_delete_plan__rollback.permanent) > 0 then
            set state.message to "journal save failed; deletions could not be fully restored; manual recovery required"
        else
            set state.message to "journal save failed; deletes rolled back"
        end
        give back {ok: no, state: state, journal: br_apply_delete_plan__journal, saved: no, rolled_back: length(br_apply_delete_plan__rollback.failures) is 0 and length(br_apply_delete_plan__rollback.permanent) is 0, rollback_failures: br_apply_delete_plan__rollback.failures, permanent_failures: br_apply_delete_plan__rollback.permanent, message: state.message}
    end
    set br_apply_delete_plan__removed to []
    for each br_apply_delete_plan__item in br_apply_delete_plan__done
        set br_apply_delete_plan__removed to push(br_apply_delete_plan__removed, br_get(br_apply_delete_plan__item, "source", ""))
    end
    set br_apply_delete_plan__selection to []
    for each br_apply_delete_plan__marked in state.selection
        if br_list_has(br_apply_delete_plan__removed, br_apply_delete_plan__marked) is no then
            set br_apply_delete_plan__selection to push(br_apply_delete_plan__selection, br_apply_delete_plan__marked)
        end
    end
    set state.selection to br_apply_delete_plan__selection
    set br_apply_delete_plan__pending to []
    for each br_apply_delete_plan__queued in state.pending
        if br_list_has(br_apply_delete_plan__removed, br_apply_delete_plan__queued) is no then
            set br_apply_delete_plan__pending to push(br_apply_delete_plan__pending, br_apply_delete_plan__queued)
        end
    end
    set state.pending to br_apply_delete_plan__pending
    set state to br_stats_bump(state, "deletes", length(br_apply_delete_plan__done))
    set state to br_refresh_columns(state)
    set state.message to "deleted " + to_text(length(br_apply_delete_plan__done)) + " " + br_plural_entries(length(br_apply_delete_plan__done))
    give back {ok: yes, state: state, journal: br_apply_delete_plan__journal, saved: br_apply_delete_plan__saved, rolled_back: no, message: state.message}
end
to br_undo_last(state)
    set br_undo_last__journal to br_load_journal(state.journal_path)
    set br_undo_last__index to br_last_applied_journal_index(br_undo_last__journal)
    if br_undo_last__index is nothing then
        set state.message to "nothing to undo"
        give back {ok: no, state: state, message: state.message}
    end
    set br_undo_last__entry to br_undo_last__journal[br_undo_last__index]
    set br_undo_last__operation to br_get(br_undo_last__entry, "operation", "")
    set br_undo_last__source to br_get(br_undo_last__entry, "source", "")
    set br_undo_last__target to br_get(br_undo_last__entry, "target", "")
    if br_undo_last__operation is "delete" then
        set state.message to "permanent delete cannot be undone"
        give back {ok: no, state: state, message: state.message}
    end
    if br_path_within(br_get(state, "root", ""), br_undo_last__source) is no or br_path_within(br_get(state, "root", ""), br_undo_last__target) is no then
        set state.message to "undo path is outside the browse root"
        give back {ok: no, state: state, message: state.message}
    end
    if files.exists(br_undo_last__target) is no then
        set state.message to "undo target is missing: " + br_undo_last__target
        give back {ok: no, state: state, message: state.message}
    end
    if files.exists(br_undo_last__source) is yes then
        set state.message to "undo source already exists: " + br_undo_last__source
        give back {ok: no, state: state, message: state.message}
    end
    try
        files.rename(br_undo_last__target, br_undo_last__source)
    catch br_undo_last__problem
        set state.message to "undo failed"
        give back {ok: no, state: state, message: state.message}
    end
    set br_undo_last__updated to {operation: br_undo_last__operation, source: br_undo_last__source, target: br_undo_last__target, status: "undone", at: time.now().seconds}
    set br_undo_last__journal to br_journal_replace_entry(br_undo_last__journal, br_undo_last__index, br_undo_last__updated)
    set br_undo_last__saved to br_save_journal(state.journal_path, br_undo_last__journal)
    if br_undo_last__saved is no then
        try
            files.rename(br_undo_last__source, br_undo_last__target)
            set state.message to "undo could not be saved; change reverted"
        catch br_undo_last__rollback
            set state.message to "undo could not be saved and revert failed; manual recovery required"
        end
        give back {ok: no, state: state, journal: br_undo_last__journal, saved: no, message: state.message}
    end
    set state to br_refresh_columns(state)
    set state.message to "undid " + br_undo_last__operation + ": " + br_undo_last__source
    give back {ok: yes, state: state, journal: br_undo_last__journal, saved: yes, message: state.message}
end
// ---- rendering -----------------------------------------------------------
to br_render_column_lines(column, active, selection, page_size, rows, width)
    set br_render_column_lines__entries to br_column_entries(column)
    set br_render_column_lines__title to br_text(path.filename(column.path))
    if br_render_column_lines__title is "" then
        set br_render_column_lines__title to column.path
    end
    set br_render_column_lines__filter to br_text(br_get(column, "filter", ""))
    if br_render_column_lines__filter is not "" then
        set br_render_column_lines__title to br_render_column_lines__title + " ~" + br_render_column_lines__filter
    end
    if active is yes then
        set br_render_column_lines__title to "[" + br_render_column_lines__title + "]"
    end
    set br_render_column_lines__out to [br_fit(br_render_column_lines__title, width), br_fit(br_repeat("-", width), width)]
    set br_render_column_lines__offset to br_clamp(br_get(column, "offset", 0), 0, br_max(0, length(br_render_column_lines__entries) - 1))
    set br_render_column_lines__shown to 0
    if br_text(br_get(column, "error", "")) is not "" then
        set br_render_column_lines__out to push(br_render_column_lines__out, br_fit("! " + br_get(column, "error", ""), width))
        set br_render_column_lines__shown to 1
    end
    while br_render_column_lines__shown < rows
        set br_render_column_lines__index to br_render_column_lines__offset + br_render_column_lines__shown
        if br_render_column_lines__shown is 0 and br_text(br_get(column, "error", "")) is not "" then
            set br_render_column_lines__index to br_render_column_lines__offset + br_render_column_lines__shown - 1
        end
        if br_render_column_lines__index >= 0 and br_render_column_lines__index < length(br_render_column_lines__entries) then
            set br_render_column_lines__entry to br_render_column_lines__entries[br_render_column_lines__index]
            set br_render_column_lines__prefix to "  "
            if br_render_column_lines__index is br_get(column, "selected", 0) then
                set br_render_column_lines__prefix to "> "
            end
            if br_list_has(selection, br_get(br_render_column_lines__entry, "path", "")) is yes then
                set br_render_column_lines__prefix to br_render_column_lines__prefix + "*"
            else
                set br_render_column_lines__prefix to br_render_column_lines__prefix + " "
            end
            set br_render_column_lines__label to br_get(br_render_column_lines__entry, "name", "")
            if br_kind_is_dir(br_get(br_render_column_lines__entry, "kind", "file")) is yes then
                set br_render_column_lines__label to br_render_column_lines__label + "/"
            end
            if br_get(br_render_column_lines__entry, "kind", "file") is "dir?" then
                set br_render_column_lines__label to br_render_column_lines__label + " ?"
            end
            set br_render_column_lines__out to push(br_render_column_lines__out, br_fit(br_render_column_lines__prefix + br_render_column_lines__label, width))
        else if length(br_render_column_lines__entries) is 0 and br_text(br_get(column, "error", "")) is "" then
            set br_render_column_lines__out to push(br_render_column_lines__out, br_fit("  (empty)", width))
        else
            set br_render_column_lines__out to push(br_render_column_lines__out, br_fit("", width))
        end
        set br_render_column_lines__shown to br_render_column_lines__shown + 1
    end
    give back br_render_column_lines__out
end
to br_render_preview_lines(state, width, rows)
    set br_render_preview_lines__preview to br_get(state, "preview", br_empty_preview())
    set br_render_preview_lines__title to "Preview"
    set br_render_preview_lines__path to br_get(br_render_preview_lines__preview, "path", "")
    if br_render_preview_lines__path is not "" then
        set br_render_preview_lines__title to br_render_preview_lines__title + ": " + br_text(path.filename(br_render_preview_lines__path))
    end
    set br_render_preview_lines__title to br_render_preview_lines__title + " [" + br_get(br_render_preview_lines__preview, "status", "idle") + "]"
    set br_render_preview_lines__out to [br_fit(br_render_preview_lines__title, width), br_fit(br_repeat("-", width), width)]
    set br_render_preview_lines__source to br_get(br_render_preview_lines__preview, "lines", [])
    set br_render_preview_lines__i to 0
    while br_render_preview_lines__i < rows
        if br_render_preview_lines__i < length(br_render_preview_lines__source) then
            set br_render_preview_lines__out to push(br_render_preview_lines__out, br_fit(br_render_preview_lines__source[br_render_preview_lines__i], width))
        else
            set br_render_preview_lines__out to push(br_render_preview_lines__out, br_fit("", width))
        end
        set br_render_preview_lines__i to br_render_preview_lines__i + 1
    end
    give back br_render_preview_lines__out
end
to br_APP_LINE()
    give back BR_APP_NAME + " " + BR_APP_VERSION + " - Miller columns, fuzzy paths, preview, bulk rename"
end
to br_help_line()
    give back "Keys: j/k move, l/Enter open, h/left back, /text filter, f query fuzzy-open, space mark, r rename, d delete, u undo, ? help, q quit"
end
to br_render(state)
    set br_render__width to br_clamp(br_number(br_get(state, "width", BR_DEFAULT_WIDTH), BR_DEFAULT_WIDTH), BR_MIN_WIDTH, BR_MAX_WIDTH)
    set br_render__height to br_clamp(br_number(br_get(state, "height", BR_DEFAULT_HEIGHT), BR_DEFAULT_HEIGHT), BR_MIN_HEIGHT, BR_MAX_HEIGHT)
    set br_render__rows to br_max(1, br_render__height - 4)
    set br_render__preview_width to 0
    if br_get(state, "preview_on", yes) is yes and br_render__width >= 70 then
        set br_render__preview_width to br_max(24, math.floor(br_render__width / 3))
    end
    set br_render__columns_width to br_render__width
    if br_render__preview_width > 0 then
        set br_render__columns_width to br_max(24, br_render__width - br_render__preview_width - 1)
    end
    set br_render__columns to br_get(state, "columns", [])
    set br_render__max_columns to br_clamp(math.floor(br_render__columns_width / 18), 1, BR_MAX_COLUMNS)
    set br_render__focus to br_clamp(br_get(state, "focus", 0), 0, br_max(0, length(br_render__columns) - 1))
    set br_render__start to br_max(0, br_render__focus - br_render__max_columns + 1)
    set br_render__end to br_min(length(br_render__columns), br_render__start + br_render__max_columns)
    if br_render__end - br_render__start < br_render__max_columns then
        set br_render__start to br_max(0, br_render__end - br_render__max_columns)
    end
    set br_render__shown_columns to []
    set br_render__i to br_render__start
    while br_render__i < br_render__end
        set br_render__shown_columns to push(br_render__shown_columns, br_render__i)
        set br_render__i to br_render__i + 1
    end
    set br_render__block_width to br_max(12, math.floor((br_render__columns_width - (length(br_render__shown_columns) - 1) * 3) / br_max(1, length(br_render__shown_columns))))
    set br_render__blocks to []
    for each br_render__index in br_render__shown_columns
        set br_render__active to br_render__index is br_render__focus
        set br_render__blocks to push(br_render__blocks, br_render_column_lines(br_render__columns[br_render__index], br_render__active, br_get(state, "selection", []), br_number(br_get(state, "page_size", BR_DEFAULT_PAGE_SIZE), BR_DEFAULT_PAGE_SIZE), br_render__rows, br_render__block_width))
    end
    set br_render__lines to []
    set br_render__header to br_APP_LINE()
    set br_render__lines to push(br_render__lines, br_fit(br_render__header, br_render__width))
    set br_render__row to 0
    while br_render__row < br_render__rows + 2
        set br_render__parts to []
        for each br_render__block in br_render__blocks
            if br_render__row < length(br_render__block) then
                set br_render__parts to push(br_render__parts, br_render__block[br_render__row])
            else
                set br_render__parts to push(br_render__parts, br_fit("", br_render__block_width))
            end
        end
        set br_render__line to text.join(br_render__parts, " | ")
        if br_render__preview_width > 0 then
            set br_render__preview_lines to br_render_preview_lines(state, br_render__preview_width, br_render__rows + 2)
            if br_render__row < length(br_render__preview_lines) then
                set br_render__line to br_fit(br_render__line, br_render__columns_width) + "|" + br_render__preview_lines[br_render__row]
            end
        end
        set br_render__lines to push(br_render__lines, br_render__line)
        set br_render__row to br_render__row + 1
    end
    if br_get(state, "show_help", no) is yes then
        set br_render__lines to push(br_render__lines, br_fit(br_help_line(), br_render__width))
    end
    set br_render__status to "root " + br_text(br_get(state, "root", "")) + "  marks " + to_text(length(br_get(state, "selection", []))) + "  " + br_text(br_get(state, "message", ""))
    set br_render__lines to push(br_render__lines, br_fit(br_render__status, br_render__width))
    give back text.join(br_render__lines, "\n")
end
to br_state_json(state)
    set br_state_json__columns to []
    for each br_state_json__column in br_get(state, "columns", [])
        set br_state_json__columns to push(br_state_json__columns, {path: br_get(br_state_json__column, "path", ""), selected: br_get(br_state_json__column, "selected", 0), offset: br_get(br_state_json__column, "offset", 0), filter: br_get(br_state_json__column, "filter", ""), count: br_column_count(br_state_json__column), error: br_get(br_state_json__column, "error", "")})
    end
    give back json.stringify({app: BR_APP_NAME, version: BR_APP_VERSION, root: br_get(state, "root", ""), focus: br_get(state, "focus", 0), width: br_get(state, "width", BR_DEFAULT_WIDTH), height: br_get(state, "height", BR_DEFAULT_HEIGHT), columns: br_state_json__columns, selection: br_get(state, "selection", []), pending: br_get(state, "pending", []), preview: {status: br_get(br_get(state, "preview", br_empty_preview()), "status", "idle"), path: br_get(br_get(state, "preview", br_empty_preview()), "path", ""), timed_out: br_get(br_get(state, "preview", br_empty_preview()), "timed_out", no)}, stats: br_get(state, "stats", {})})
end
// ---- command state machine ----------------------------------------------
to br_tail_after(words, start)
    set br_tail_after__parts to []
    set br_tail_after__i to 0
    for each br_tail_after__word in words
        if br_tail_after__i >= start then
            set br_tail_after__parts to push(br_tail_after__parts, br_tail_after__word)
        end
        set br_tail_after__i to br_tail_after__i + 1
    end
    give back text.join(br_tail_after__parts, " ")
end
to br_command_rename(state, words)
    if length(words) < 3 then
        set state.message to "rename needs PATTERN and REPLACEMENT"
        give back state
    end
    set br_command_rename__plan to br_rename_plan(br_target_paths(state), words[1], br_tail_after(words, 2))
    set br_command_rename__result to br_apply_rename_plan(state, br_command_rename__plan)
    give back br_command_rename__result.state
end
to br_command_delete(state)
    set br_command_delete__plan to br_delete_plan(br_target_paths(state), {trash_dir: br_get(state, "trash_dir", ""), stamp: time.now().seconds})
    set br_command_delete__result to br_apply_delete_plan(state, br_command_delete__plan)
    give back br_command_delete__result.state
end
to br_apply_command(state, line)
    set br_apply_command__trimmed to text.trim(line)
    if br_apply_command__trimmed is "" then
        set br_apply_command__state to state
        set br_apply_command__state.running to no
        give back {state: br_apply_command__state, output: "", quit: yes}
    end
    if text.starts_with(br_apply_command__trimmed, "/") then
        set br_apply_command__state to br_set_filter(state, text.trim(text.slice(br_apply_command__trimmed, 1, length(br_apply_command__trimmed) - 1)))
        give back {state: br_refresh_preview(br_apply_command__state), output: "", quit: no}
    end
    set br_apply_command__words to br_split_quoted(br_apply_command__trimmed)
    set br_apply_command__raw to br_apply_command__words[0]
    set br_apply_command__command to text.lowercase(br_apply_command__raw)
    if text.starts_with(br_apply_command__command, ":") then
        set br_apply_command__command to text.slice(br_apply_command__command, 1, length(br_apply_command__command) - 1)
    end
    set br_apply_command__state to state
    set br_apply_command__quit to no
    if br_apply_command__command is "q" or br_apply_command__command is "quit" or br_apply_command__command is "exit" then
        set br_apply_command__state.running to no
        set br_apply_command__quit to yes
    else if br_apply_command__command is "j" or br_apply_command__command is "down" or br_apply_command__command is "next" then
        set br_apply_command__state to br_move(br_apply_command__state, 1)
    else if br_apply_command__command is "k" or br_apply_command__command is "up" or br_apply_command__command is "prev" then
        set br_apply_command__state to br_move(br_apply_command__state, 0 - 1)
    else if br_apply_command__command is "g" or br_apply_command__command is "home" or br_apply_command__command is "first" then
        set br_apply_command__state to br_first(br_apply_command__state)
    else if br_apply_command__command is "end" or br_apply_command__command is "last" then
        set br_apply_command__state to br_last(br_apply_command__state)
    else if br_apply_command__command is "l" or br_apply_command__command is "right" or br_apply_command__command is "open" or br_apply_command__command is "enter" then
        if length(br_apply_command__words) > 1 then
            set br_apply_command__state to br_fuzzy_open(br_apply_command__state, br_tail_after(br_apply_command__words, 1))
        else
            set br_apply_command__state to br_open_selected(br_apply_command__state)
        end
    else if br_apply_command__command is "h" or br_apply_command__command is "left" or br_apply_command__command is "back" then
        set br_apply_command__state to br_go_back(br_apply_command__state)
    else if br_apply_command__command is "p" or br_apply_command__command is "parent" then
        set br_apply_command__state to br_go_parent(br_apply_command__state)
    else if br_apply_command__command is "f" or br_apply_command__command is "find" or br_apply_command__command is "query" then
        if length(br_apply_command__words) > 1 then
            set br_apply_command__state to br_fuzzy_open(br_apply_command__state, br_tail_after(br_apply_command__words, 1))
        else
            set br_apply_command__state.message to "fuzzy-open needs a path query"
        end
    else if br_apply_command__command is "filter" then
        set br_apply_command__state to br_set_filter(br_apply_command__state, br_tail_after(br_apply_command__words, 1))
    else if br_apply_command__command is "clear-filter" then
        set br_apply_command__state to br_set_filter(br_apply_command__state, "")
    else if br_apply_command__command is " " or br_apply_command__command is "mark" or br_apply_command__command is "toggle" then
        set br_apply_command__state to br_toggle_mark(br_apply_command__state)
    else if br_apply_command__command is "mark-all" or br_apply_command__command is "select-all" or br_apply_command__command is "a" then
        set br_apply_command__state to br_mark_all(br_apply_command__state)
    else if br_apply_command__command is "clear-marks" or br_apply_command__command is "unmark-all" then
        set br_apply_command__state to br_clear_marks(br_apply_command__state)
    else if br_apply_command__command is "preview" then
        set br_apply_command__state to br_refresh_preview(br_apply_command__state)
    else if br_apply_command__command is "r" or br_apply_command__command is "refresh" or br_apply_command__command is "reload" then
        set br_apply_command__state to br_refresh_column(br_apply_command__state, br_apply_command__state.focus)
        set br_apply_command__state to br_refresh_preview(br_apply_command__state)
    else if br_apply_command__command is "rename" or br_apply_command__command is "mv" then
        set br_apply_command__state to br_command_rename(br_apply_command__state, br_apply_command__words)
    else if br_apply_command__command is "delete" or br_apply_command__command is "trash" or br_apply_command__command is "rm" then
        set br_apply_command__state to br_command_delete(br_apply_command__state)
    else if br_apply_command__command is "u" or br_apply_command__command is "undo" then
        set br_apply_command__state to br_undo_last(br_apply_command__state).state
    else if br_apply_command__command is "resize" then
        if length(br_apply_command__words) >= 3 then
            set br_apply_command__width to br_safe_to_number(br_apply_command__words[1], nothing)
            set br_apply_command__height to br_safe_to_number(br_apply_command__words[2], nothing)
            if is_number(br_apply_command__width) is no or is_number(br_apply_command__height) is no then
                set br_apply_command__state.message to "resize needs numeric WIDTH HEIGHT"
            else
                set br_apply_command__state to br_resize(br_apply_command__state, br_apply_command__width, br_apply_command__height)
            end
        else
            set br_apply_command__state.message to "resize needs WIDTH HEIGHT"
        end
    else if br_apply_command__command is "journal" then
        set br_apply_command__state.journal_path to br_tail_after(br_apply_command__words, 1)
        set br_apply_command__state.message to "journal: " + br_apply_command__state.journal_path
    else if br_apply_command__command is "trash-dir" then
        set br_apply_command__state.trash_dir to br_tail_after(br_apply_command__words, 1)
        set br_apply_command__state.message to "trash: " + br_apply_command__state.trash_dir
    else if br_apply_command__command is "?" or br_apply_command__command is "help" then
        if br_apply_command__state.show_help is yes then
            set br_apply_command__state.show_help to no
        else
            set br_apply_command__state.show_help to yes
        end
    else
        set br_apply_command__state.message to "unknown command: " + br_apply_command__raw
    end
    if br_apply_command__quit is no then
        set br_apply_command__state to br_refresh_preview(br_apply_command__state)
    end
    give back {state: br_apply_command__state, output: "", quit: br_apply_command__quit}
end
// ---- CLI -----------------------------------------------------------------
to br_value_after(argument, prefix)
    give back text.slice(argument, length(prefix), length(argument) - length(prefix))
end
to br_parse_number_option(options, name, value)
    set br_parse_number_option__number to nothing
    try
        set br_parse_number_option__number to to_number(value)
    catch br_parse_number_option__problem
        set br_parse_number_option__number to nothing
    end
    if is_number(br_parse_number_option__number) is no then
        set options.errors to push(options.errors, "invalid value for --" + name + ": " + value)
        give back options
    end
    if name is "width" then
        set options.width to br_parse_number_option__number
    else if name is "height" then
        set options.height to br_parse_number_option__number
    else if name is "page-size" then
        set options.page_size to br_parse_number_option__number
    else if name is "preview-timeout" then
        set options.preview_timeout to br_parse_number_option__number
    else if name is "preview-lines" then
        set options.preview_lines to br_parse_number_option__number
    end
    give back options
end
to is_directory_root(value)
    try
        path.list(value)
        give back yes
    catch is_directory_root__problem
        give back no
    end
end
to br_parse_args(arguments)
    set br_parse_args__options to br_default_options()
    set br_parse_args__i to 0
    while br_parse_args__i < length(arguments)
        set br_parse_args__argument to arguments[br_parse_args__i]
        set br_parse_args__has_next to br_parse_args__i + 1 < length(arguments)
        set br_parse_args__next to ""
        if br_parse_args__has_next then
            set br_parse_args__next to arguments[br_parse_args__i + 1]
        end
        if br_parse_args__argument is "--help" or br_parse_args__argument is "-h" then
            set br_parse_args__options.help to yes
        else if br_parse_args__argument is "--version" or br_parse_args__argument is "-V" then
            set br_parse_args__options.version to yes
        else if br_parse_args__argument is "--once" then
            set br_parse_args__options.once to yes
        else if br_parse_args__argument is "--json" then
            set br_parse_args__options.json to yes
            set br_parse_args__options.once to yes
        else if br_parse_args__argument is "--preview" then
            set br_parse_args__options.preview to yes
        else if br_parse_args__argument is "--no-preview" then
            set br_parse_args__options.preview to no
        else if br_parse_args__argument is "--hidden" then
            set br_parse_args__options.show_hidden to yes
        else if br_parse_args__argument is "--no-hidden" then
            set br_parse_args__options.show_hidden to no
        else if text.starts_with(br_parse_args__argument, "--root=") then
            set br_parse_args__options.root to br_value_after(br_parse_args__argument, "--root=")
        else if br_parse_args__argument is "--root" then
            if br_parse_args__has_next then
                set br_parse_args__options.root to br_parse_args__next
                set br_parse_args__i to br_parse_args__i + 1
            else
                set br_parse_args__options.errors to push(br_parse_args__options.errors, "missing value for --root")
            end
        else if text.starts_with(br_parse_args__argument, "--width=") then
            set br_parse_args__options to br_parse_number_option(br_parse_args__options, "width", br_value_after(br_parse_args__argument, "--width="))
        else if br_parse_args__argument is "--width" then
            if br_parse_args__has_next then
                set br_parse_args__options to br_parse_number_option(br_parse_args__options, "width", br_parse_args__next)
                set br_parse_args__i to br_parse_args__i + 1
            else
                set br_parse_args__options.errors to push(br_parse_args__options.errors, "missing value for --width")
            end
        else if text.starts_with(br_parse_args__argument, "--height=") then
            set br_parse_args__options to br_parse_number_option(br_parse_args__options, "height", br_value_after(br_parse_args__argument, "--height="))
        else if br_parse_args__argument is "--height" then
            if br_parse_args__has_next then
                set br_parse_args__options to br_parse_number_option(br_parse_args__options, "height", br_parse_args__next)
                set br_parse_args__i to br_parse_args__i + 1
            else
                set br_parse_args__options.errors to push(br_parse_args__options.errors, "missing value for --height")
            end
        else if text.starts_with(br_parse_args__argument, "--page-size=") then
            set br_parse_args__options to br_parse_number_option(br_parse_args__options, "page-size", br_value_after(br_parse_args__argument, "--page-size="))
        else if br_parse_args__argument is "--page-size" then
            if br_parse_args__has_next then
                set br_parse_args__options to br_parse_number_option(br_parse_args__options, "page-size", br_parse_args__next)
                set br_parse_args__i to br_parse_args__i + 1
            else
                set br_parse_args__options.errors to push(br_parse_args__options.errors, "missing value for --page-size")
            end
        else if text.starts_with(br_parse_args__argument, "--preview-timeout=") then
            set br_parse_args__options to br_parse_number_option(br_parse_args__options, "preview-timeout", br_value_after(br_parse_args__argument, "--preview-timeout="))
        else if br_parse_args__argument is "--preview-timeout" then
            if br_parse_args__has_next then
                set br_parse_args__options to br_parse_number_option(br_parse_args__options, "preview-timeout", br_parse_args__next)
                set br_parse_args__i to br_parse_args__i + 1
            else
                set br_parse_args__options.errors to push(br_parse_args__options.errors, "missing value for --preview-timeout")
            end
        else if text.starts_with(br_parse_args__argument, "--preview-lines=") then
            set br_parse_args__options to br_parse_number_option(br_parse_args__options, "preview-lines", br_value_after(br_parse_args__argument, "--preview-lines="))
        else if br_parse_args__argument is "--preview-lines" then
            if br_parse_args__has_next then
                set br_parse_args__options to br_parse_number_option(br_parse_args__options, "preview-lines", br_parse_args__next)
                set br_parse_args__i to br_parse_args__i + 1
            else
                set br_parse_args__options.errors to push(br_parse_args__options.errors, "missing value for --preview-lines")
            end
        else if text.starts_with(br_parse_args__argument, "--trash-dir=") then
            set br_parse_args__options.trash_dir to br_value_after(br_parse_args__argument, "--trash-dir=")
        else if br_parse_args__argument is "--trash-dir" then
            if br_parse_args__has_next then
                set br_parse_args__options.trash_dir to br_parse_args__next
                set br_parse_args__i to br_parse_args__i + 1
            else
                set br_parse_args__options.errors to push(br_parse_args__options.errors, "missing value for --trash-dir")
            end
        else if text.starts_with(br_parse_args__argument, "--journal=") then
            set br_parse_args__options.journal to br_value_after(br_parse_args__argument, "--journal=")
        else if br_parse_args__argument is "--journal" then
            if br_parse_args__has_next then
                set br_parse_args__options.journal to br_parse_args__next
                set br_parse_args__i to br_parse_args__i + 1
            else
                set br_parse_args__options.errors to push(br_parse_args__options.errors, "missing value for --journal")
            end
        else if text.starts_with(br_parse_args__argument, "--preview-capture=") then
            set br_parse_args__options.capture to br_value_after(br_parse_args__argument, "--preview-capture=")
        else if br_parse_args__argument is "--preview-capture" then
            if br_parse_args__has_next then
                set br_parse_args__options.capture to br_parse_args__next
                set br_parse_args__i to br_parse_args__i + 1
            else
                set br_parse_args__options.errors to push(br_parse_args__options.errors, "missing value for --preview-capture")
            end
        else
            set br_parse_args__options.errors to push(br_parse_args__options.errors, "unknown option: " + br_parse_args__argument)
        end
        set br_parse_args__i to br_parse_args__i + 1
    end
    set br_parse_args__options.width to br_clamp(br_number(br_parse_args__options.width, BR_DEFAULT_WIDTH), BR_MIN_WIDTH, BR_MAX_WIDTH)
    set br_parse_args__options.height to br_clamp(br_number(br_parse_args__options.height, BR_DEFAULT_HEIGHT), BR_MIN_HEIGHT, BR_MAX_HEIGHT)
    set br_parse_args__options.page_size to br_clamp(br_number(br_parse_args__options.page_size, BR_DEFAULT_PAGE_SIZE), 1, 200)
    set br_parse_args__options.preview_timeout to br_clamp(br_number(br_parse_args__options.preview_timeout, BR_PREVIEW_TIMEOUT), 0.1, 3600)
    set br_parse_args__options.preview_lines to br_clamp(br_number(br_parse_args__options.preview_lines, BR_PREVIEW_LINES), 1, BR_PREVIEW_MAX_LINES)
    if br_parse_args__options.journal is "" and is_directory_root(br_parse_args__options.root) is yes then
        set br_parse_args__options.journal to to_text(path.join(br_parse_args__options.root, BR_JOURNAL_DEFAULT))
    end
    give back br_parse_args__options
end
to br_load_captures(path_value)
    if br_text(path_value) is "" or files.exists(path_value) is no then
        give back []
    end
    try
        set br_load_captures__parsed to json.parse(files.read(path_value))
    catch br_load_captures__problem
        give back []
    end
    if is_list(br_load_captures__parsed) is no then
        give back []
    end
    give back br_load_captures__parsed
end
to br_help_text()
    give back BR_APP_NAME + " " + BR_APP_VERSION + " - a Miller-column file browser with fuzzy paths, previews and bulk rename\n\nUsage:\n  rb run src/app-broot.rb [options]\n  rb run src/app-broot.rb --once [--json] [options]\n\nOptions:\n  --root PATH              directory to browse (default .)\n  --width N                terminal width, " + to_text(BR_MIN_WIDTH) + "-" + to_text(BR_MAX_WIDTH) + " (default " + to_text(BR_DEFAULT_WIDTH) + ")\n  --height N               terminal height, " + to_text(BR_MIN_HEIGHT) + "-" + to_text(BR_MAX_HEIGHT) + " (default " + to_text(BR_DEFAULT_HEIGHT) + ")\n  --page-size N            rows per column (default " + to_text(BR_DEFAULT_PAGE_SIZE) + ")\n  --preview / --no-preview enable or disable the preview pane\n  --preview-timeout S      preview subprocess budget in seconds (default " + to_text(BR_PREVIEW_TIMEOUT) + ")\n  --preview-lines N        maximum captured preview lines (default " + to_text(BR_PREVIEW_LINES) + ")\n  --preview-capture FILE   JSON list of " + br_placeholder("path") + ", " + br_placeholder("outcome") + " records from an external runner\n  --trash-dir PATH         existing directory used by trash-aware delete\n  --journal PATH           undo journal (default ROOT/" + BR_JOURNAL_DEFAULT + ")\n  --hidden                 show dotfiles\n  --once                   print one rendered frame and exit\n  --json                   print one JSON state and exit\n  -h, --help                show this help\n  -V, --version             show the version\n\nKeys:\n  j/k, down/up            move the cursor\n  l/right/Enter           open the selected directory\n  h/left                  go back one column\n  p                       open the parent directory\n  /TEXT or filter TEXT    fuzzy-filter the active column\n  f QUERY                 fuzzy-open a nested path\n  space                   toggle a mark\n  a or mark-all           mark every visible entry\n  preview                 refresh the preview pane\n  rename PATTERN REPL    bulk-rename marked entries (or the cursor)\n  delete                  move marked entries to --trash-dir, or delete them\n  u/undo                  undo the last journaled rename or trash move\n  resize W H              simulate a terminal resize\n  ?/help                  toggle help\n  q/quit                  quit (a blank line also quits)\n\nPreview hooks accept an injected outcome with ok, stdout, stderr, elapsed and\nexit_code fields. Redblue has no process-execution API, so live subprocesses\nare blocked at the core boundary (BROOT-001)."
end
to br_run_tui(state)
    while br_get(state, "running", yes) is yes
        set state to br_process_pending(state, 1)
        say br_render(state)
        print "> "
        set br_run_tui__line to ""
        try
            set br_run_tui__line to input()
        catch br_run_tui__problem
            set br_run_tui__line to "q"
        end
        set br_run_tui__result to br_apply_command(state, br_run_tui__line)
        set state to br_run_tui__result.state
        if br_get(br_run_tui__result, "output", "") is not "" then
            say br_get(br_run_tui__result, "output", "")
        end
    end
    say "Goodbye."
    give back nothing
end
to br_load_state(root, options)
    set br_load_state__state to br_initial_state(root, options)
    set br_load_state__state.captures to br_load_captures(br_get(options, "capture", ""))
    if br_get(options, "journal", "") is "" and br_load_state__state.root is not "" then
        set br_load_state__state.journal_path to to_text(path.join(br_load_state__state.root, BR_JOURNAL_DEFAULT))
    end
    give back br_refresh_preview(br_load_state__state)
end
to main(arguments)
    set main__options to br_parse_args(arguments)
    if br_get(main__options, "help", no) is yes then
        say br_help_text()
        give back nothing
    end
    if br_get(main__options, "version", no) is yes then
        say BR_APP_NAME + " " + BR_APP_VERSION
        give back nothing
    end
    if length(br_get(main__options, "errors", [])) > 0 then
        for each main__problem in main__options.errors
            console.error("Error: " + main__problem)
        end
        console.error("Try '" + BR_APP_NAME + " --help' for usage.")
        give back nothing
    end
    set main__root to br_normalize_root(br_get(main__options, "root", "."))
    if files.exists(main__root) is no then
        console.error("Error: root does not exist: " + main__root)
        give back nothing
    end
    set main__state to br_load_state(main__root, main__options)
    if br_get(main__options, "json", no) is yes then
        say br_state_json(main__state)
        give back nothing
    end
    if br_get(main__options, "once", no) is yes then
        say br_render(main__state)
        give back nothing
    end
    br_run_tui(main__state)
    give back nothing
end
