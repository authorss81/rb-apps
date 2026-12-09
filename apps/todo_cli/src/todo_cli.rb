module TodoCli
    constant STORE_VERSION to 1
    constant DAY_SECONDS to 86400
    constant DEFAULT_STORE to ".todo_cli.json"
    constant APP_NAME to "todo_cli"
    constant APP_VERSION to "0.2.0"
    constant LOCK_SUFFIX to ".lock"
    constant LOCK_STALE_SECONDS to 300
    constant BACKUP_SUFFIX to ".bak"
    constant MAX_LOCK_WAIT to 5
    constant MIN_LOCK_POLL to 0.001
    constant MAX_LOCK_ATTEMPTS to 5000
    constant MIN_TIMESTAMP to -62135596800
    constant MAX_TIMESTAMP to 253402300799
    constant MAX_TASK_ID to 9007199254740991
    to empty_store()
        give back {version: STORE_VERSION, next_id: 1, tasks: []}
    end
    to default_store_path()
        give back DEFAULT_STORE
    end
    to day_seconds()
        give back DAY_SECONDS
    end
    to is_not_empty(value)
        give back value is not ""
    end
    to numeric_or(value, fallback)
        if is_number(value) then
            give back value
        end
        set no_parsed to fallback
        try
            set no_parsed to to_number(value)
        catch error
            set no_parsed to fallback
        end
        give back no_parsed
    end
    to read_text_status(path)
        set rts_result to {ok: no, text: "", message: ""}
        try
            set rts_result to {ok: yes, text: files.read(path), message: ""}
        catch error of Error problem
            set rts_result to {ok: no, text: "", message: sanitize_display(problem.message)}
        end
        give back rts_result
    end
    to path_is_directory(path)
        if not is_text(path) then
            give back no
        end
        if files.exists(path) is no then
            give back no
        end
        try
            path.list(path)
            give back yes
        catch error
            give back no
        end
    end
    to path_is_special_device(path)
        if not is_text(path) then
            give back no
        end
        set psd_resolved to to_text(path.normalize(path))
        try
            set psd_resolved to to_text(path.resolve(path))
        catch error
            set psd_resolved to to_text(path.normalize(path))
        end
        if psd_resolved is "/dev" or starts_with(psd_resolved, "/dev/") then
            give back yes
        end
        if psd_resolved is "/proc" or starts_with(psd_resolved, "/proc/") then
            give back yes
        end
        if psd_resolved is "/sys" or starts_with(psd_resolved, "/sys/") then
            give back yes
        end
        give back no
    end
    to is_bidi_control(value)
        if value is bytes.text([216, 156]) then
            give back yes
        end
        if value is bytes.text([226, 128, 142]) then
            give back yes
        end
        if value is bytes.text([226, 128, 143]) then
            give back yes
        end
        if value is bytes.text([226, 128, 170]) then
            give back yes
        end
        if value is bytes.text([226, 128, 171]) then
            give back yes
        end
        if value is bytes.text([226, 128, 172]) then
            give back yes
        end
        if value is bytes.text([226, 128, 173]) then
            give back yes
        end
        if value is bytes.text([226, 128, 174]) then
            give back yes
        end
        if value is bytes.text([226, 129, 166]) then
            give back yes
        end
        if value is bytes.text([226, 129, 167]) then
            give back yes
        end
        if value is bytes.text([226, 129, 168]) then
            give back yes
        end
        if value is bytes.text([226, 129, 169]) then
            give back yes
        end
        if value is bytes.text([239, 187, 191]) then
            give back yes
        end
        give back no
    end
    to display_char_kind(value)
        set dck_bytes to bytes.from_text(value)
        if length(dck_bytes) is 1 then
            if dck_bytes[0] is 127 then
                give back "remove"
            end
            if dck_bytes[0] < 32 then
                give back "space"
            end
            if dck_bytes[0] >= 128 then
                give back "remove"
            end
        end
        if length(dck_bytes) is 2 then
            if dck_bytes[0] is 194 then
                if dck_bytes[1] >= 128 and dck_bytes[1] <= 159 then
                    give back "remove"
                end
            end
        end
        if is_bidi_control(value) is yes then
            give back "remove"
        end
        give back "keep"
    end
    to two_hex(value)
        set th_digits to "0123456789abcdef"
        set th_high to math.floor(value / 16) mod 16
        set th_low to value mod 16
        give back text.slice(th_digits, th_high, 1) + text.slice(th_digits, th_low, 1)
    end
    to four_hex(value)
        set fh_high to math.floor(value / 256) mod 256
        set fh_low to value mod 256
        give back two_hex(fh_high) + two_hex(fh_low)
    end
    to json_control_escape(value)
        set jce_backslash to bytes.text([92])
        set jce_bytes to bytes.from_text(value)
        if length(jce_bytes) is 1 then
            set jce_byte to jce_bytes[0]
            if jce_byte < 32 or jce_byte is 127 then
                give back jce_backslash + "u00" + two_hex(jce_byte)
            end
        end
        if length(jce_bytes) is 2 then
            if jce_bytes[0] is 194 and jce_bytes[1] >= 128 and jce_bytes[1] <= 159 then
                give back jce_backslash + "u00" + two_hex(jce_bytes[1])
            end
        end
        if value is bytes.text([216, 156]) then
            give back jce_backslash + "u061c"
        end
        if value is bytes.text([226, 128, 142]) then
            give back jce_backslash + "u200e"
        end
        if value is bytes.text([226, 128, 143]) then
            give back jce_backslash + "u200f"
        end
        if value is bytes.text([226, 128, 170]) then
            give back jce_backslash + "u202a"
        end
        if value is bytes.text([226, 128, 171]) then
            give back jce_backslash + "u202b"
        end
        if value is bytes.text([226, 128, 172]) then
            give back jce_backslash + "u202c"
        end
        if value is bytes.text([226, 128, 173]) then
            give back jce_backslash + "u202d"
        end
        if value is bytes.text([226, 128, 174]) then
            give back jce_backslash + "u202e"
        end
        if value is bytes.text([226, 129, 166]) then
            give back jce_backslash + "u2066"
        end
        if value is bytes.text([226, 129, 167]) then
            give back jce_backslash + "u2067"
        end
        if value is bytes.text([226, 129, 168]) then
            give back jce_backslash + "u2068"
        end
        if value is bytes.text([226, 129, 169]) then
            give back jce_backslash + "u2069"
        end
        if value is bytes.text([239, 187, 191]) then
            give back jce_backslash + "ufeff"
        end
        give back ""
    end
    to bidi_escape_code(second, third)
        if second is 128 and third is 142 then
            give back "u200e"
        end
        if second is 128 and third is 143 then
            give back "u200f"
        end
        if second is 128 and third is 170 then
            give back "u202a"
        end
        if second is 128 and third is 171 then
            give back "u202b"
        end
        if second is 128 and third is 172 then
            give back "u202c"
        end
        if second is 128 and third is 173 then
            give back "u202d"
        end
        if second is 128 and third is 174 then
            give back "u202e"
        end
        if second is 129 and third is 166 then
            give back "u2066"
        end
        if second is 129 and third is 167 then
            give back "u2067"
        end
        if second is 129 and third is 168 then
            give back "u2068"
        end
        if second is 129 and third is 169 then
            give back "u2069"
        end
        give back ""
    end
    to escape_json_controls(value)
        if not is_text(value) then
            give back to_text(value)
        end
        set ejc_backslash to bytes.text([92])
        set ejc_bytes to bytes.from_text(value)
        set ejc_length to length(ejc_bytes)
        set ejc_out to []
        set ejc_pending to []
        set ejc_buffer to []
        set ejc_index to 0
        while ejc_index < ejc_length
            set ejc_byte to ejc_bytes[ejc_index]
            set ejc_next to nothing
            if ejc_index + 1 < ejc_length then
                set ejc_next to ejc_bytes[ejc_index + 1]
            end
            set ejc_next2 to nothing
            if ejc_index + 2 < ejc_length then
                set ejc_next2 to ejc_bytes[ejc_index + 2]
            end
            set ejc_escape to ""
            set ejc_width to 1
            if ejc_byte < 32 or ejc_byte is 127 then
                set ejc_escape to ejc_backslash + "u00" + two_hex(ejc_byte)
            else if ejc_byte is 194 then
                if ejc_next is not nothing then
                    if ejc_next >= 128 and ejc_next <= 159 then
                        set ejc_escape to ejc_backslash + "u00" + two_hex(ejc_next)
                        set ejc_width to 2
                    end
                end
            else if ejc_byte is 216 then
                if ejc_next is 156 then
                    set ejc_escape to ejc_backslash + "u061c"
                    set ejc_width to 2
                end
            else if ejc_byte is 226 then
                if ejc_next is not nothing then
                    if ejc_next2 is not nothing then
                        set ejc_bidi to bidi_escape_code(ejc_next, ejc_next2)
                        if ejc_bidi is not "" then
                            set ejc_escape to ejc_backslash + ejc_bidi
                            set ejc_width to 3
                        end
                    end
                end
            else if ejc_byte is 239 then
                if ejc_next is 187 then
                    if ejc_next2 is 191 then
                        set ejc_escape to ejc_backslash + "ufeff"
                        set ejc_width to 3
                    end
                end
            end
            if ejc_escape is "" then
                set ejc_buffer to push(ejc_buffer, ejc_byte)
            else
                if length(ejc_buffer) > 0 then
                    set ejc_pending to push(ejc_pending, bytes.text(ejc_buffer))
                    set ejc_buffer to []
                end
                set ejc_pending to push(ejc_pending, ejc_escape)
            end
            if length(ejc_buffer) >= 256 then
                set ejc_pending to push(ejc_pending, bytes.text(ejc_buffer))
                set ejc_buffer to []
            end
            if length(ejc_pending) >= 256 then
                set ejc_out to push(ejc_out, join(ejc_pending, ""))
                set ejc_pending to []
            end
            set ejc_index to ejc_index + ejc_width
        end
        if length(ejc_buffer) > 0 then
            set ejc_pending to push(ejc_pending, bytes.text(ejc_buffer))
        end
        if length(ejc_pending) > 0 then
            set ejc_out to push(ejc_out, join(ejc_pending, ""))
        end
        give back join(ejc_out, "")
    end
    to safe_json(value)
        give back escape_json_controls(json.stringify(value))
    end
    to sanitize_display(value)
        if not is_text(value) then
            give back to_text(value)
        end
        set sd_bytes to bytes.from_text(value)
        set sd_length to length(sd_bytes)
        set sd_out to []
        set sd_buffer to []
        set sd_index to 0
        while sd_index < sd_length
            set sd_byte to sd_bytes[sd_index]
            set sd_next to nothing
            if sd_index + 1 < sd_length then
                set sd_next to sd_bytes[sd_index + 1]
            end
            set sd_next2 to nothing
            if sd_index + 2 < sd_length then
                set sd_next2 to sd_bytes[sd_index + 2]
            end
            set sd_width to 1
            set sd_keep to yes
            if sd_byte < 32 then
                set sd_byte to 32
            else if sd_byte is 127 then
                set sd_keep to no
            else if sd_byte >= 128 then
                if sd_byte is 194 then
                    if sd_next is not nothing then
                        if sd_next >= 128 and sd_next <= 159 then
                            set sd_keep to no
                            set sd_width to 2
                        end
                    end
                else if sd_byte is 216 then
                    if sd_next is 156 then
                        set sd_keep to no
                        set sd_width to 2
                    end
                else if sd_byte is 226 then
                    if sd_next is not nothing then
                        if sd_next2 is not nothing then
                            if bidi_escape_code(sd_next, sd_next2) is not "" then
                                set sd_keep to no
                                set sd_width to 3
                            end
                        end
                    end
                else if sd_byte is 239 then
                    if sd_next is 187 then
                        if sd_next2 is 191 then
                            set sd_keep to no
                            set sd_width to 3
                        end
                    end
                end
            end
            if sd_keep is yes then
                set sd_buffer to push(sd_buffer, sd_byte)
            end
            if length(sd_buffer) >= 256 then
                set sd_out to push(sd_out, bytes.text(sd_buffer))
                set sd_buffer to []
            end
            set sd_index to sd_index + sd_width
        end
        if length(sd_buffer) > 0 then
            set sd_out to push(sd_out, bytes.text(sd_buffer))
        end
        give back join(sd_out, "")
    end
    to sanitize_output(value)
        if not is_text(value) then
            give back to_text(value)
        end
        set so_lines to text.split(value, "\n")
        set so_clean to []
        for each so_line in so_lines
            set so_clean to push(so_clean, sanitize_display(so_line))
        end
        give back join(so_clean, "\n")
    end
    to sanitize_texts(values)
        set st_clean to []
        if not is_list(values) then
            give back st_clean
        end
        for each st_value in values
            set st_clean to push(st_clean, sanitize_display(st_value))
        end
        give back st_clean
    end
    to normalize_tags(tags)
        set clean_tags to []
        if not is_list(tags) then
            give back clean_tags
        end
        for each tag in tags
            if is_text(tag) then
                set clean to lowercase(trim(tag))
                if clean is not "" and not (clean is in clean_tags) then
                    set clean_tags to push(clean_tags, clean)
                end
            end
        end
        give back clean_tags
    end
    to valid_timestamp(value)
        if not is_number(value) then
            give back nothing
        end
        if value < MIN_TIMESTAMP then
            give back nothing
        end
        if value > MAX_TIMESTAMP then
            give back nothing
        end
        try
            if floor(value) is not value then
                give back nothing
            end
        catch error
            give back nothing
        end
        give back value
    end
    to valid_task_id(value)
        if not is_number(value) then
            give back nothing
        end
        if value < 1 then
            give back nothing
        end
        if value > MAX_TASK_ID then
            give back nothing
        end
        try
            if floor(value) is not value then
                give back nothing
            end
        catch error
            give back nothing
        end
        give back value
    end
    to next_id_candidate(value)
        if value >= MAX_TASK_ID then
            give back 1
        end
        give back value + 1
    end
    to free_task_id(candidate, seen_ids)
        set fti_id to candidate
        if not is_number(fti_id) then
            set fti_id to 1
        end
        if fti_id < 1 or fti_id > MAX_TASK_ID then
            set fti_id to 1
        end
        while fti_id is in seen_ids
            set fti_id to next_id_candidate(fti_id)
        end
        give back fti_id
    end
    to sorted_id_contains(ids, target)
        set sic_low to 0
        set sic_high to length(ids) - 1
        while sic_low <= sic_high
            set sic_mid to math.floor((sic_low + sic_high) / 2)
            set sic_value to ids[sic_mid]
            if sic_value is target then
                give back yes
            end
            if sic_value < target then
                set sic_low to sic_mid + 1
            else
                set sic_high to sic_mid - 1
            end
        end
        give back no
    end
    to first_free_id(candidate, kept_ids)
        set nfi_id to candidate
        if not is_number(nfi_id) then
            set nfi_id to 1
        end
        if nfi_id < 1 or nfi_id > MAX_TASK_ID then
            set nfi_id to 1
        end
        set nfi_steps to 0
        while sorted_id_contains(kept_ids, nfi_id) is yes and nfi_steps <= length(kept_ids)
            set nfi_id to next_id_candidate(nfi_id)
            set nfi_steps to nfi_steps + 1
        end
        give back nfi_id
    end
    to reidentified_task(task, id)
        give back {id: id, title: task.title, done: task.done, tags: task.tags, created: task.created, deadline: task.deadline, completed: task.completed}
    end
    to normalize_task(raw, fallback_id)
        if not is_record(raw) then
            give back {id: fallback_id, title: "(untitled)", done: no, tags: [], created: 0, deadline: nothing, completed: nothing}
        end
        set id to fallback_id
        set raw_id to valid_task_id(raw.id)
        if raw_id is not nothing then
            set id to raw_id
        end
        set title to "(untitled)"
        if is_text(raw.title) then
            if trim(raw.title) is not "" then
                set title to trim(raw.title)
            end
        end
        set done to no
        if raw.done is yes then
            set done to yes
        end
        set tags to []
        if is_list(raw.tags) then
            set tags to normalize_tags(raw.tags)
        end
        set created to 0
        set raw_created to valid_timestamp(raw.created)
        if raw_created is not nothing then
            set created to raw_created
        end
        set deadline to valid_timestamp(raw.deadline)
        set completed to valid_timestamp(raw.completed)
        give back {id: id, title: title, done: done, tags: tags, created: created, deadline: deadline, completed: completed}
    end
    to normalize_store(raw)
        if not is_record(raw) then
            give back empty_store()
        end
        set ns_rows to []
        set ns_max to 0
        if is_list(raw.tasks) then
            set ns_index to 0
            for each ns_item in raw.tasks
                set ns_task to normalize_task(ns_item, 0)
                set ns_requested to ns_task.id
                set ns_needs_new to no
                if ns_requested < 1 then
                    set ns_needs_new to yes
                else if ns_requested > ns_max then
                    set ns_max to ns_requested
                end
                set ns_rows to push(ns_rows, {index: ns_index, requested_id: ns_requested, needs_new: ns_needs_new, duplicate: no, task: ns_task})
                set ns_index to ns_index + 1
            end
        end
        set ns_valid to []
        for each ns_row in ns_rows
            if ns_row.needs_new is no then
                set ns_valid to push(ns_valid, ns_row)
            end
        end
        set ns_sorted to sort(ns_valid, "requested_id")
        set ns_marked to []
        set ns_previous to nothing
        set ns_first to yes
        for each ns_row in ns_sorted
            set ns_duplicate to no
            if ns_first is no and ns_row.requested_id is ns_previous then
                set ns_duplicate to yes
            end
            set ns_marked to push(ns_marked, {index: ns_row.index, requested_id: ns_row.requested_id, needs_new: no, duplicate: ns_duplicate, task: ns_row.task})
            set ns_previous to ns_row.requested_id
            set ns_first to no
        end
        for each ns_row in ns_rows
            if ns_row.needs_new is yes then
                set ns_marked to push(ns_marked, {index: ns_row.index, requested_id: ns_row.requested_id, needs_new: yes, duplicate: no, task: ns_row.task})
            end
        end
        set ns_ordered to sort(ns_marked, "index")
        set ns_kept to []
        for each ns_row in ns_ordered
            if ns_row.needs_new is no and ns_row.duplicate is no then
                set ns_kept to push(ns_kept, ns_row.requested_id)
            end
        end
        set ns_kept to sort(ns_kept)
        set ns_candidate to ns_max + 1
        if ns_max >= MAX_TASK_ID then
            set ns_candidate to 1
        end
        set ns_tasks to []
        set ns_final_ids to []
        for each ns_row in ns_ordered
            set ns_id to ns_row.requested_id
            set ns_task to ns_row.task
            if ns_row.needs_new is yes or ns_row.duplicate is yes then
                set ns_candidate to first_free_id(ns_candidate, ns_kept)
                set ns_id to ns_candidate
                set ns_task to reidentified_task(ns_task, ns_id)
                set ns_candidate to next_id_candidate(ns_id)
            end
            set ns_tasks to push(ns_tasks, ns_task)
            set ns_final_ids to push(ns_final_ids, ns_id)
        end
        set ns_sorted_final to sort(ns_final_ids)
        set ns_final_max to 0
        for each ns_id in ns_final_ids
            if ns_id > ns_final_max then
                set ns_final_max to ns_id
            end
        end
        set ns_next_candidate to ns_final_max + 1
        if ns_final_max >= MAX_TASK_ID then
            set ns_next_candidate to 1
        end
        set ns_next_id to first_free_id(ns_next_candidate, ns_sorted_final)
        set ns_raw_next_id to valid_task_id(raw.next_id)
        if ns_raw_next_id is not nothing then
            if ns_raw_next_id >= ns_next_id and sorted_id_contains(ns_sorted_final, ns_raw_next_id) is no then
                set ns_next_id to ns_raw_next_id
            end
        end
        give back {version: STORE_VERSION, next_id: ns_next_id, tasks: ns_tasks}
    end
    to merge_stores(current, incoming)
        set ms_combined to chain(current.tasks, incoming.tasks)
        give back normalize_store({version: STORE_VERSION, next_id: current.next_id, tasks: ms_combined})
    end
    to load_store(path)
        if not files.exists(path) then
            give back {ok: yes, kind: "", store: empty_store(), message: ""}
        end
        if path_is_directory(path) is yes then
            give back {ok: no, kind: "io", store: empty_store(), message: "Cannot read task store: path is a directory"}
        end
        if path_is_special_device(path) is yes then
            give back {ok: no, kind: "io", store: empty_store(), message: "Cannot read task store: path is not a regular file"}
        end
        set text to ""
        try
            set text to files.read(path)
        catch error of Error problem
            give back {ok: no, kind: "io", store: empty_store(), message: sanitize_display(problem.message)}
        end
        set ls_text to text
        set ls_bom to bytes.text([239, 187, 191])
        if starts_with(ls_text, ls_bom) then
            set ls_text to text.slice(ls_text, 1, length(ls_text) - 1)
        end
        if trim(ls_text) is "" then
            give back {ok: yes, kind: "", store: empty_store(), message: ""}
        end
        set raw to nothing
        try
            set raw to json.parse(ls_text)
        catch error of Error problem
            give back {ok: no, kind: "parse", store: empty_store(), message: "Cannot read task store: " + sanitize_display(problem.message)}
        end
        if not is_record(raw) then
            give back {ok: no, kind: "schema", store: empty_store(), message: "Cannot read task store: expected a JSON object"}
        end
        if "version" is in keys(raw) then
            if is_number(raw.version) then
                if raw.version > STORE_VERSION then
                    give back {ok: no, kind: "version", store: empty_store(), message: "Cannot read task store: unsupported store version " + to_text(math.floor(raw.version))}
                end
            end
        end
        if "tasks" is in keys(raw) then
            if not is_list(raw.tasks) then
                give back {ok: no, kind: "schema", store: empty_store(), message: "Cannot read task store: tasks must be a list"}
            end
        end
        give back {ok: yes, kind: "", store: normalize_store(raw), message: ""}
    end
    to remove_file_quiet(path)
        if not is_text(path) then
            give back nothing
        end
        if trim(path) is "" then
            give back nothing
        end
        if files.exists(path) is no then
            give back nothing
        end
        try
            files.delete(path)
        catch error
            give back nothing
        end
        give back nothing
    end
    to proc_root_path(root)
        set prp_clean to "/proc"
        if is_text(root) then
            set prp_clean to trim(root)
            if prp_clean is "" then
                set prp_clean to "/proc"
            end
        end
        while length(prp_clean) > 1 and text.ends_with(prp_clean, "/")
            set prp_clean to text.slice(prp_clean, 0, length(prp_clean) - 1)
        end
        give back prp_clean
    end
    to proc_file(root, name)
        set pf_base to proc_root_path(root)
        if pf_base is "/" then
            give back "/" + name
        end
        give back pf_base + "/" + name
    end
    to current_pid()
        set cp_read to read_text_status(proc_file("/proc", "self/stat"))
        if cp_read.ok is yes then
            set cp_words to filter(text.split(cp_read.text, " "), is_not_empty)
            if length(cp_words) > 0 then
                set cp_pid to numeric_or(cp_words[0], 0)
                if cp_pid > 0 then
                    give back cp_pid
                end
            end
        end
        give back 0
    end
    to pid_alive(pid, root)
        set pa_number to numeric_or(pid, 0)
        if pa_number <= 0 then
            give back no
        end
        give back files.exists(proc_file(root, to_text(math.floor(pa_number))))
    end
    to default_lock_path(store_path)
        if not is_text(store_path) then
            give back ""
        end
        if trim(store_path) is "" then
            give back ""
        end
        give back store_path + LOCK_SUFFIX
    end
    to new_session(pid)
        give back to_text(pid) + "-" + to_text(time.now().seconds)
    end
    to lock_payload(pid, session)
        set lp_now to time.now().seconds
        give back {pid: pid, session: session, epoch: lp_now, started_at: time.format(lp_now, "%Y-%m-%d %H:%M:%S"), app: APP_NAME, version: APP_VERSION}
    end
    to read_lock(path)
        set rl_read to read_text_status(path)
        if rl_read.ok is no then
            give back {ok: no, owner: nothing, message: rl_read.message}
        end
        set rl_owner to nothing
        try
            set rl_owner to json.parse(trim(rl_read.text))
        catch error
            give back {ok: no, owner: nothing, message: "lock is not valid JSON"}
        end
        if not is_record(rl_owner) then
            give back {ok: no, owner: nothing, message: "lock payload is not an object"}
        end
        give back {ok: yes, owner: rl_owner, message: ""}
    end
    to lock_epoch_recent(value, now)
        set ler_epoch to numeric_or(value, 0)
        if ler_epoch <= 0 then
            give back no
        end
        if ler_epoch > now + LOCK_STALE_SECONDS then
            give back no
        end
        if now - ler_epoch <= LOCK_STALE_SECONDS then
            give back yes
        end
        give back no
    end
    to lock_stale(path, root)
        set ls_current to read_lock(path)
        if ls_current.ok is no then
            give back yes
        end
        set ls_owner_pid to numeric_or(ls_current.owner.pid, 0)
        if ls_owner_pid > 0 then
            if pid_alive(ls_owner_pid, root) is yes then
                give back no
            end
            give back yes
        end
        set ls_epoch to numeric_or(ls_current.owner.epoch, 0)
        if lock_epoch_recent(ls_epoch, time.now().seconds) is yes then
            give back no
        end
        give back yes
    end
    to unique_temp_path(path, suffix)
        set utp_now to time.now()
        set utp_pid to current_pid()
        set utp_base to path + suffix + "." + to_text(utp_pid) + "." + to_text(utp_now.seconds) + "." + to_text(utp_now.nanoseconds)
        set utp_candidate to utp_base
        set utp_attempt to 0
        while files.exists(utp_candidate) and utp_attempt < 100
            set utp_attempt to utp_attempt + 1
            set utp_candidate to utp_base + "-" + to_text(utp_attempt)
        end
        if files.exists(utp_candidate) then
            give back nothing
        end
        give back utp_candidate
    end
    to backup_wanted(options)
        if options is nothing then
            give back yes
        end
        if options.no_backup is yes then
            give back no
        end
        if options.backup is no then
            give back no
        end
        give back yes
    end
    to normalize_path(value)
        if not is_text(value) then
            give back ""
        end
        set np_clean to trim(value)
        if np_clean is "" then
            give back ""
        end
        set np_result to np_clean
        try
            set np_result to to_text(path.resolve(np_clean))
        catch error
            try
                set np_result to to_text(path.normalize(np_clean))
            catch error
                set np_result to np_clean
            end
        end
        give back np_result
    end
    to paths_alias(left, right)
        if not is_text(left) or not is_text(right) then
            give back no
        end
        if trim(left) is "" or trim(right) is "" then
            give back no
        end
        give back normalize_path(left) is normalize_path(right)
    end
    to save_store_with_options(path, store, options)
        if not is_text(path) then
            give back {ok: no, message: "no store path given", backup: "", rotated: no}
        end
        if trim(path) is "" then
            give back {ok: no, message: "no store path given", backup: "", rotated: no}
        end
        if path_is_special_device(path) is yes then
            give back {ok: no, message: "cannot write task store " + sanitize_display(path) + ": path is not a regular file", backup: "", rotated: no}
        end
        set sso_backup to path + BACKUP_SUFFIX
        set sso_temporary to unique_temp_path(path, ".tmp")
        set sso_backup_temporary to unique_temp_path(sso_backup, ".tmp")
        if sso_temporary is nothing or sso_backup_temporary is nothing then
            give back {ok: no, message: "cannot write task store " + sanitize_display(path) + ": no unique temporary path available", backup: "", rotated: no}
        end
        set sso_rotated to no
        try
            if backup_wanted(options) is yes and files.exists(path) is yes then
                set sso_existing to load_store(path)
                if sso_existing.ok is yes then
                    set sso_old_text to files.read(path)
                    files.write(sso_backup_temporary, sso_old_text)
                    files.rename(sso_backup_temporary, sso_backup)
                    set sso_rotated to yes
                end
            end
            files.write(sso_temporary, safe_json(store))
            files.rename(sso_temporary, path)
        catch error of Error problem
            remove_file_quiet(sso_temporary)
            remove_file_quiet(sso_backup_temporary)
            give back {ok: no, message: "cannot write task store " + sanitize_display(path) + ": " + sanitize_display(problem.message), backup: "", rotated: no}
        end
        give back {ok: yes, message: "", backup: sso_backup, rotated: sso_rotated}
    end
    to save_store(path, store)
        give back save_store_with_options(path, store, {})
    end
    to quarantine_store(path)
        if not is_text(path) then
            give back ""
        end
        if trim(path) is "" then
            give back ""
        end
        if files.exists(path) is no then
            give back ""
        end
        if path_is_directory(path) is yes then
            give back ""
        end
        set qs_now to time.now()
        set qs_base to path + ".corrupt." + to_text(qs_now.seconds) + "-" + to_text(qs_now.nanoseconds)
        set qs_backup to qs_base
        set qs_attempt to 0
        while files.exists(qs_backup) and qs_attempt < 100
            set qs_attempt to qs_attempt + 1
            set qs_backup to qs_base + "-" + to_text(qs_attempt)
        end
        if files.exists(qs_backup) then
            give back ""
        end
        try
            files.rename(path, qs_backup)
        catch error
            give back ""
        end
        give back qs_backup
    end
    to load_or_recover_store(lor_path)
        set lor_loaded to load_store(lor_path)
        if lor_loaded.ok is yes then
            give back {ok: yes, store: lor_loaded.store, recovered: no, fresh: no, backup: "", message: ""}
        end
        if lor_loaded.kind is not "parse" and lor_loaded.kind is not "schema" then
            if lor_loaded.kind is "version" then
                give back {ok: no, store: empty_store(), recovered: no, fresh: no, backup: "", message: lor_loaded.message + " (left untouched because the store version is unsupported)"}
            end
            give back {ok: no, store: empty_store(), recovered: no, fresh: no, backup: "", message: lor_loaded.message + " (not quarantined because the store could not be read)"}
        end
        set lor_backup to quarantine_store(lor_path)
        if lor_backup is "" then
            give back {ok: no, store: empty_store(), recovered: no, fresh: no, backup: "", message: lor_loaded.message + " (cannot quarantine the corrupt task store)"}
        end
        give back {ok: yes, store: empty_store(), recovered: yes, fresh: yes, backup: lor_backup, message: lor_loaded.message}
    end
    to task_index(store, id)
        set index to 0
        for each task in store.tasks
            if task.id is id then
                give back index
            end
            set index to index + 1
        end
        give back -1
    end
    to find_task(store, id)
        set index to task_index(store, id)
        if index < 0 then
            give back nothing
        end
        give back store.tasks[index]
    end
    to replace_task(store, id, replacement)
        set index to task_index(store, id)
        if index < 0 then
            give back store
        end
        set tasks to []
        set position to 0
        for each task in store.tasks
            if position is index then
                set tasks to push(tasks, replacement)
            else
                set tasks to push(tasks, task)
            end
            set position to position + 1
        end
        give back {version: store.version, next_id: store.next_id, tasks: tasks}
    end
    to add_task(store, title, tags, deadline, created)
        set clean_title to trim(title)
        if clean_title is "" then
            set clean_title to "(untitled)"
        end
        set at_seen to []
        for each at_existing in store.tasks
            set at_seen to push(at_seen, at_existing.id)
        end
        set at_candidate to store.next_id
        if not is_number(at_candidate) then
            set at_candidate to 1
        end
        set at_id to free_task_id(at_candidate, at_seen)
        set task to {id: at_id, title: clean_title, done: no, tags: normalize_tags(tags), created: created, deadline: deadline, completed: nothing}
        give back {version: store.version, next_id: free_task_id(next_id_candidate(at_id), chain(at_seen, [at_id])), tasks: push(store.tasks, task)}
    end
    to duplicate_task(store, id, now)
        set dt_source to find_task(store, id)
        if dt_source is nothing then
            give back store
        end
        set dt_created to now
        set dt_updated to add_task(store, dt_source.title, dt_source.tags, dt_source.deadline, dt_created)
        give back dt_updated
    end
    to complete_task(store, id, now)
        set task to find_task(store, id)
        if task is nothing then
            give back store
        end
        if task.done is yes then
            give back store
        end
        set updated to {id: task.id, title: task.title, done: yes, tags: task.tags, created: task.created, deadline: task.deadline, completed: now}
        give back replace_task(store, id, updated)
    end
    to reopen_task(store, id)
        set task to find_task(store, id)
        if task is nothing then
            give back store
        end
        set updated to {id: task.id, title: task.title, done: no, tags: task.tags, created: task.created, deadline: task.deadline, completed: nothing}
        give back replace_task(store, id, updated)
    end
    to rename_task(store, id, title)
        set task to find_task(store, id)
        if task is nothing then
            give back store
        end
        set clean_title to trim(title)
        if clean_title is "" then
            give back store
        end
        set updated to {id: task.id, title: clean_title, done: task.done, tags: task.tags, created: task.created, deadline: task.deadline, completed: task.completed}
        give back replace_task(store, id, updated)
    end
    to add_task_tags(store, id, tags)
        set task to find_task(store, id)
        if task is nothing then
            give back store
        end
        set updated to {id: task.id, title: task.title, done: task.done, tags: normalize_tags(chain(task.tags, tags)), created: task.created, deadline: task.deadline, completed: task.completed}
        give back replace_task(store, id, updated)
    end
    to remove_task_tag(store, id, tag)
        set task to find_task(store, id)
        if task is nothing then
            give back store
        end
        set clean to lowercase(trim(tag))
        set kept to []
        for each existing in task.tags
            if existing is not clean then
                set kept to push(kept, existing)
            end
        end
        set updated to {id: task.id, title: task.title, done: task.done, tags: kept, created: task.created, deadline: task.deadline, completed: task.completed}
        give back replace_task(store, id, updated)
    end
    to rename_tag(store, old_tag, new_tag)
        set rt_old to lowercase(trim(old_tag))
        set rt_new to lowercase(trim(new_tag))
        if rt_old is "" or rt_new is "" then
            give back store
        end
        set rt_tasks to []
        for each rt_task in store.tasks
            set rt_tags to []
            for each rt_tag in rt_task.tags
                if rt_tag is rt_old then
                    if not (rt_new is in rt_tags) then
                        set rt_tags to push(rt_tags, rt_new)
                    end
                else
                    if not (rt_tag is in rt_tags) then
                        set rt_tags to push(rt_tags, rt_tag)
                    end
                end
            end
            set rt_updated to {id: rt_task.id, title: rt_task.title, done: rt_task.done, tags: rt_tags, created: rt_task.created, deadline: rt_task.deadline, completed: rt_task.completed}
            set rt_tasks to push(rt_tasks, rt_updated)
        end
        give back {version: store.version, next_id: store.next_id, tasks: rt_tasks}
    end
    to set_task_deadline(store, id, deadline)
        set task to find_task(store, id)
        if task is nothing then
            give back store
        end
        set updated to {id: task.id, title: task.title, done: task.done, tags: task.tags, created: task.created, deadline: deadline, completed: task.completed}
        give back replace_task(store, id, updated)
    end
    to remove_task(store, id)
        if task_index(store, id) < 0 then
            give back store
        end
        set tasks to []
        for each task in store.tasks
            if task.id is not id then
                set tasks to push(tasks, task)
            end
        end
        give back {version: store.version, next_id: store.next_id, tasks: tasks}
    end
    to clear_completed(store)
        set tasks to []
        for each task in store.tasks
            if task.done is no then
                set tasks to push(tasks, task)
            end
        end
        give back {version: store.version, next_id: store.next_id, tasks: tasks}
    end
    to all_tags(store)
        set at_all to []
        for each at_task in store.tasks
            for each at_tag in at_task.tags
                set at_all to push(at_all, at_tag)
            end
        end
        set at_sorted to sort(at_all)
        set at_unique to []
        set at_previous to nothing
        set at_first to yes
        for each at_tag in at_sorted
            if at_first is yes or at_tag is not at_previous then
                set at_unique to push(at_unique, at_tag)
            end
            set at_previous to at_tag
            set at_first to no
        end
        give back at_unique
    end
    to is_overdue(task, now)
        if task.done is yes then
            give back no
        end
        if task.deadline is nothing then
            give back no
        end
        give back math.floor(task.deadline / DAY_SECONDS) < math.floor(now / DAY_SECONDS)
    end
    to is_due_soon(task, now)
        if task.done is yes then
            give back no
        end
        if task.deadline is nothing then
            give back no
        end
        if is_overdue(task, now) is yes then
            give back no
        end
        give back task.deadline < now + DAY_SECONDS
    end
    to matches_status(task, status)
        if status is "all" then
            give back yes
        end
        if status is "done" then
            give back task.done is yes
        end
        give back task.done is no
    end
    to matches_tag(task, tag)
        if tag is nothing then
            give back yes
        end
        give back tag is in task.tags
    end
    to matches_due(task, overdue, due_before, now)
        if overdue is yes then
            if is_overdue(task, now) is no then
                give back no
            end
        end
        if due_before is not nothing then
            if task.deadline is nothing then
                give back no
            end
            if task.deadline >= due_before then
                give back no
            end
        end
        give back yes
    end
    to query_tasks(store, status, tag, overdue, due_before, now)
        set clean_tag to nothing
        if is_text(tag) then
            set clean to lowercase(trim(tag))
            if clean is not "" then
                set clean_tag to clean
            end
        end
        set found to []
        for each task in store.tasks
            if matches_status(task, status) is yes then
                if matches_tag(task, clean_tag) is yes then
                    if matches_due(task, overdue, due_before, now) is yes then
                        set found to push(found, task)
                    end
                end
            end
        end
        give back found
    end
    to matches_search(task, query)
        if query is nothing then
            give back yes
        end
        set ms_needle to lowercase(trim(query))
        if ms_needle is "" then
            give back yes
        end
        if contains(lowercase(task.title), ms_needle) is yes then
            give back yes
        end
        for each ms_tag in task.tags
            if contains(ms_tag, ms_needle) is yes then
                give back yes
            end
        end
        give back no
    end
    to search_tasks(tasks, query)
        set st_found to []
        for each st_task in tasks
            if matches_search(st_task, query) is yes then
                set st_found to push(st_found, st_task)
            end
        end
        give back st_found
    end
    to compare_text_values(left, right)
        set ctv_left to lowercase(to_text(left))
        set ctv_right to lowercase(to_text(right))
        if ctv_left is ctv_right then
            give back 0
        end
        set ctv_ordered to sort([ctv_left, ctv_right])
        if ctv_ordered[0] is ctv_left then
            give back -1
        end
        give back 1
    end
    to compare_numeric_values(left, right)
        if left < right then
            give back -1
        end
        if left > right then
            give back 1
        end
        give back 0
    end
    to compare_tasks(left, right, field)
        if field is "id" then
            give back compare_numeric_values(left.id, right.id)
        end
        if field is "created" then
            give back compare_numeric_values(left.created, right.created)
        end
        if field is "due" then
            if left.deadline is nothing and right.deadline is nothing then
                give back 0
            end
            if left.deadline is nothing then
                give back 1
            end
            if right.deadline is nothing then
                give back -1
            end
            give back compare_numeric_values(left.deadline, right.deadline)
        end
        if field is "status" then
            set ct_left_done to 0
            if left.done is yes then
                set ct_left_done to 1
            end
            set ct_right_done to 0
            if right.done is yes then
                set ct_right_done to 1
            end
            give back compare_numeric_values(ct_left_done, ct_right_done)
        end
        give back compare_text_values(left.title, right.title)
    end
    to insert_sorted(ordered, task, field, descending)
        set ins_result to []
        set ins_placed to no
        for each existing in ordered
            if ins_placed is no then
                set ins_comparison to compare_tasks(task, existing, field)
                if descending is yes then
                    set ins_comparison to -ins_comparison
                end
                if ins_comparison < 0 then
                    set ins_result to push(ins_result, task)
                    set ins_placed to yes
                end
            end
            set ins_result to push(ins_result, existing)
        end
        if ins_placed is no then
            set ins_result to push(ins_result, task)
        end
        give back ins_result
    end
    to task_sort_key(task, field)
        if field is "id" then
            give back task.id
        end
        if field is "created" then
            give back task.created
        end
        if field is "due" then
            if task.deadline is nothing then
                give back MAX_TIMESTAMP + 1
            end
            give back task.deadline
        end
        if field is "status" then
            if task.done is yes then
                give back 1
            end
            give back 0
        end
        give back lowercase(task.title)
    end
    to zero_pad(value, width)
        set zp_text to to_text(value)
        while length(zp_text) < width
            set zp_text to "0" + zp_text
        end
        give back zp_text
    end
    to timestamp_sort_text(value)
        if value is nothing then
            give back zero_pad(MAX_TIMESTAMP - MIN_TIMESTAMP + 1, 16)
        end
        give back zero_pad(math.floor(value - MIN_TIMESTAMP), 16)
    end
    to task_sort_text(task, field, index)
        set tst_tie to bytes.text([0]) + zero_pad(index, 16)
        if field is "id" then
            give back zero_pad(task.id, 16) + tst_tie
        end
        if field is "created" then
            give back zero_pad(math.floor(task.created - MIN_TIMESTAMP), 16) + tst_tie
        end
        if field is "due" then
            give back timestamp_sort_text(task.deadline) + tst_tie
        end
        if field is "status" then
            if task.done is yes then
                give back "1" + tst_tie
            end
            give back "0" + tst_tie
        end
        give back lowercase(task.title) + tst_tie
    end
    to sort_tasks(tasks, field, descending)
        if not is_list(tasks) then
            give back []
        end
        set st_wrapped to []
        set st_index to 0
        for each st_each in tasks
            set st_wrapped to push(st_wrapped, {task: st_each, key: task_sort_text(st_each, field, st_index)})
            set st_index to st_index + 1
        end
        set st_sorted to sort(st_wrapped, "key")
        if descending is yes then
            set st_sorted to reverse(st_sorted)
        end
        set st_ordered to []
        for each st_item in st_sorted
            set st_ordered to push(st_ordered, st_item.task)
        end
        give back st_ordered
    end
    to apply_task_limit(tasks, limit)
        if limit is nothing then
            give back tasks
        end
        set atl_limited to []
        set atl_index to 0
        while atl_index < length(tasks) and atl_index < limit
            set atl_limited to push(atl_limited, tasks[atl_index])
            set atl_index to atl_index + 1
        end
        give back atl_limited
    end
    to select_tasks(store, parsed, now)
        set sel_tasks to query_tasks(store, parsed.status, parsed.tag, parsed.overdue, parsed.due_before, now)
        set sel_tasks to search_tasks(sel_tasks, parsed.search)
        if parsed.sort_field is not "none" then
            set sel_tasks to sort_tasks(sel_tasks, parsed.sort_field, parsed.descending)
        end
        give back apply_task_limit(sel_tasks, parsed.limit)
    end
    to format_timestamp(value, pattern)
        if not is_number(value) then
            give back ""
        end
        if value < MIN_TIMESTAMP or value > MAX_TIMESTAMP then
            give back ""
        end
        try
            give back time.format(value, pattern)
        catch error
            give back ""
        end
    end
    to format_task(task, now)
        set marker to "[ ]"
        if task.done is yes then
            set marker to "[x]"
        end
        set line to marker + " #" + to_text(task.id) + " " + sanitize_display(task.title)
        if length(task.tags) > 0 then
            set ft_display_tags to []
            for each ft_tag in task.tags
                set ft_display_tags to push(ft_display_tags, sanitize_display(ft_tag))
            end
            set line to line + "  tags: " + join(ft_display_tags, ",")
        end
        if task.deadline is not nothing then
            set ft_due_text to format_timestamp(task.deadline, "%Y-%m-%d")
            if ft_due_text is not "" then
                set line to line + "  due: " + ft_due_text
                if task.done is no then
                    if is_overdue(task, now) is yes then
                        set line to line + " (overdue)"
                    else if is_due_soon(task, now) is yes then
                        set line to line + " (due soon)"
                    end
                end
            end
        end
        if task.done is yes then
            if task.completed is not nothing then
                set ft_done_text to format_timestamp(task.completed, "%Y-%m-%d")
                if ft_done_text is not "" then
                    set line to line + "  done: " + ft_done_text
                end
            end
        end
        give back line
    end
    to format_tasks(tasks, now)
        if length(tasks) is 0 then
            give back "No tasks."
        end
        set lines to []
        for each task in tasks
            set lines to push(lines, format_task(task, now))
        end
        give back join(lines, "\n")
    end
    to format_stats(store, now)
        set total to length(store.tasks)
        set pending to length(query_tasks(store, "pending", nothing, no, nothing, now))
        set done to length(query_tasks(store, "done", nothing, no, nothing, now))
        set overdue to length(query_tasks(store, "pending", nothing, yes, nothing, now))
        set tags to all_tags(store)
        give back "Total: " + to_text(total) + "\nPending: " + to_text(pending) + "\nDone: " + to_text(done) + "\nOverdue: " + to_text(overdue) + "\nTags: " + to_text(length(tags))
    end
    to parse_number(text)
        try
            set value to to_number(text)
            give back {ok: yes, value: value, message: ""}
        catch error
            give back {ok: no, value: 0, message: "Not a number: " + sanitize_display(text)}
        end
    end
    to parse_positive_id(text)
        set ppi_clean to trim(text)
        if regex.is_match(ppi_clean, "^[0-9]+$") is no then
            set ppi_parsed to parse_number(ppi_clean)
            if ppi_parsed.ok is no then
                give back {ok: no, value: 0, message: "Task id must be a number."}
            end
            give back {ok: no, value: 0, message: "Task id must be a whole number."}
        end
        set parsed to parse_number(ppi_clean)
        if parsed.ok is no then
            give back {ok: no, value: 0, message: "Task id must be a number."}
        end
        set value to parsed.value
        if value < 1 then
            give back {ok: no, value: 0, message: "Task id must be positive."}
        end
        if value > MAX_TASK_ID then
            give back {ok: no, value: 0, message: "Task id is too large."}
        end
        give back {ok: yes, value: value, message: ""}
    end
    to parse_deadline(text)
        set clean to trim(text)
        if clean is "" or lowercase(clean) is "none" then
            give back {ok: yes, value: nothing, message: ""}
        end
        try
            set date to time.parse(clean)
            set seconds to time.unix(date)
            if valid_timestamp(seconds) is nothing then
                give back {ok: no, value: nothing, message: "Cannot read deadline '" + sanitize_display(text) + "': date is out of range."}
            end
            give back {ok: yes, value: seconds, message: ""}
        catch error
            give back {ok: no, value: nothing, message: "Cannot read deadline '" + sanitize_display(text) + "': use YYYY-MM-DD."}
        end
    end
    to option_marked_arguments(arguments)
        set oma_index to 0
        while oma_index < length(arguments)
            if arguments[oma_index] is "--" then
                set oma_rest to skip(arguments, oma_index + 1)
                give back oma_rest
            end
            set oma_index to oma_index + 1
        end
        give back arguments
    end
    to parse_add_args(arguments)
        set words to []
        set tags to []
        set deadline to nothing
        set index to 0
        while index < length(arguments)
            set token to arguments[index]
            if token is "--tag" or token is "-t" then
                set index to index + 1
                if index >= length(arguments) then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: "--tag needs a value."}
                end
                if trim(arguments[index]) is "" then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: "--tag needs a value."}
                end
                set tags to normalize_tags(chain(tags, [arguments[index]]))
            else if starts_with(token, "--tag=") then
                set raw_tag to text.slice(token, 6, length(token) - 6)
                if trim(raw_tag) is "" then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: "--tag needs a value."}
                end
                set tags to normalize_tags(chain(tags, [raw_tag]))
            else if token is "--due" or token is "-d" then
                set index to index + 1
                if index >= length(arguments) then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: "--due needs a date."}
                end
                if trim(arguments[index]) is "" then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: "--due needs a date."}
                end
                set parsed to parse_deadline(arguments[index])
                if parsed.ok is no then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: parsed.message}
                end
                set deadline to parsed.value
            else if starts_with(token, "--due=") then
                set raw_due to text.slice(token, 6, length(token) - 6)
                if trim(raw_due) is "" then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: "--due needs a date."}
                end
                set parsed to parse_deadline(raw_due)
                if parsed.ok is no then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: parsed.message}
                end
                set deadline to parsed.value
            else if token is "--" then
                set index to index + 1
                while index < length(arguments)
                    set words to push(words, arguments[index])
                    set index to index + 1
                end
            else if starts_with(token, "-") and token is not "-" then
                give back {ok: no, title: "", tags: [], deadline: nothing, message: "Unknown option: " + sanitize_display(token)}
            else
                set words to push(words, token)
            end
            set index to index + 1
        end
        set title to trim(join(words, " "))
        if title is "" then
            give back {ok: no, title: "", tags: [], deadline: nothing, message: "A task title is required."}
        end
        give back {ok: yes, title: title, tags: tags, deadline: deadline, message: ""}
    end
    to parse_import_args(arguments)
        set pia_file to nothing
        set pia_replace to no
        set pia_index to 0
        while pia_index < length(arguments)
            set pia_token to arguments[pia_index]
            if pia_token is "--replace" then
                set pia_replace to yes
            else if pia_token is "--" then
                if pia_index + 1 < length(arguments) then
                    if pia_file is not nothing then
                        give back {ok: no, file: nothing, replace: pia_replace, message: "The import command takes at most one file path."}
                    end
                    set pia_file to arguments[pia_index + 1]
                end
                set pia_index to length(arguments)
            else if starts_with(pia_token, "--") then
                give back {ok: no, file: nothing, replace: pia_replace, message: "Unknown option: " + sanitize_display(pia_token)}
            else
                if pia_file is not nothing then
                    give back {ok: no, file: nothing, replace: pia_replace, message: "The import command takes at most one file path."}
                end
                set pia_file to pia_token
            end
            set pia_index to pia_index + 1
        end
        if pia_file is nothing then
            give back {ok: no, file: nothing, replace: pia_replace, message: "import needs a file path."}
        end
        if trim(pia_file) is "" then
            give back {ok: no, file: nothing, replace: pia_replace, message: "import needs a file path."}
        end
        give back {ok: yes, file: pia_file, replace: pia_replace, message: ""}
    end
    to parse_file_command_args(arguments)
        set pfc_file to nothing
        set pfc_index to 0
        while pfc_index < length(arguments)
            set pfc_token to arguments[pfc_index]
            if pfc_token is "--" then
                if pfc_index + 1 < length(arguments) then
                    if pfc_file is not nothing then
                        give back {ok: no, file: nothing, message: "The command takes at most one file path."}
                    end
                    set pfc_file to arguments[pfc_index + 1]
                    if pfc_index + 2 < length(arguments) then
                        give back {ok: no, file: nothing, message: "The command takes at most one file path."}
                    end
                end
                set pfc_index to length(arguments)
            else if starts_with(pfc_token, "-") and pfc_token is not "-" then
                give back {ok: no, file: nothing, message: "Unknown option: " + sanitize_display(pfc_token)}
            else
                if pfc_file is not nothing then
                    give back {ok: no, file: nothing, message: "The command takes at most one file path."}
                end
                set pfc_file to pfc_token
            end
            set pfc_index to pfc_index + 1
        end
        if pfc_file is not nothing then
            if trim(pfc_file) is "" then
                give back {ok: no, file: nothing, message: "The command needs a non-empty file path."}
            end
        end
        give back {ok: yes, file: pfc_file, message: ""}
    end
    to list_error(message)
        give back {ok: no, status: "pending", tag: nothing, overdue: no, due_before: nothing, search: nothing, sort_field: "none", descending: no, limit: nothing, message: message}
    end
    to parse_sort_field(text)
        set psf_clean to lowercase(trim(text))
        if psf_clean is "id" or psf_clean is "title" or psf_clean is "created" then
            give back {ok: yes, value: psf_clean, message: ""}
        end
        if psf_clean is "due" or psf_clean is "deadline" then
            give back {ok: yes, value: "due", message: ""}
        end
        if psf_clean is "status" then
            give back {ok: yes, value: "status", message: ""}
        end
        if psf_clean is "none" then
            give back {ok: yes, value: "none", message: ""}
        end
        give back {ok: no, value: "none", message: "Unknown sort field '" + sanitize_display(text) + "': use id, title, created, due, or status."}
    end
    to parse_limit(text)
        set pl_clean to trim(text)
        if regex.is_match(pl_clean, "^[0-9]+$") is no then
            give back {ok: no, value: nothing, message: "Limit must be a non-negative whole number."}
        end
        set pl_value to nothing
        try
            set pl_value to to_number(pl_clean)
        catch error
            set pl_value to nothing
        end
        if pl_value is nothing then
            give back {ok: no, value: nothing, message: "Limit must be a non-negative whole number."}
        end
        if pl_value > MAX_TASK_ID then
            give back {ok: no, value: nothing, message: "Limit is too large."}
        end
        give back {ok: yes, value: pl_value, message: ""}
    end
    to parse_seconds_value(text, name)
        set psv_clean to trim(text)
        if regex.is_match(psv_clean, "^[0-9]+(\\.[0-9]+)?$") is no then
            give back {ok: no, value: 0, message: name + " needs a non-negative number."}
        end
        set psv_value to nothing
        try
            set psv_value to to_number(psv_clean)
        catch error
            set psv_value to nothing
        end
        if psv_value is nothing then
            give back {ok: no, value: 0, message: name + " needs a non-negative number."}
        end
        if psv_value > MAX_LOCK_WAIT then
            set psv_value to MAX_LOCK_WAIT
        end
        give back {ok: yes, value: psv_value, message: ""}
    end
    to parse_list_args(arguments)
        set pls_status to "pending"
        set pls_tag to nothing
        set pls_overdue to no
        set pls_due_before to nothing
        set pls_search to nothing
        set pls_sort_field to "none"
        set pls_descending to no
        set pls_limit to nothing
        set pls_index to 0
        while pls_index < length(arguments)
            set pls_token to arguments[pls_index]
            if pls_token is "--all" or pls_token is "-a" then
                set pls_status to "all"
            else if pls_token is "--done" then
                set pls_status to "done"
            else if pls_token is "--pending" then
                set pls_status to "pending"
            else if pls_token is "--overdue" then
                set pls_overdue to yes
            else if pls_token is "--tag" or pls_token is "-t" then
                set pls_index to pls_index + 1
                if pls_index >= length(arguments) then
                    give back list_error("--tag needs a value.")
                end
                if trim(arguments[pls_index]) is "" then
                    give back list_error("--tag needs a value.")
                end
                set pls_tag to arguments[pls_index]
            else if starts_with(pls_token, "--tag=") then
                set pls_raw_tag to text.slice(pls_token, 6, length(pls_token) - 6)
                if trim(pls_raw_tag) is "" then
                    give back list_error("--tag needs a value.")
                end
                set pls_tag to pls_raw_tag
            else if pls_token is "--search" or pls_token is "-s" then
                set pls_index to pls_index + 1
                if pls_index >= length(arguments) then
                    give back list_error("--search needs a value.")
                end
                if trim(arguments[pls_index]) is "" then
                    give back list_error("--search needs a value.")
                end
                set pls_search to arguments[pls_index]
            else if starts_with(pls_token, "--search=") then
                set pls_raw_search to text.slice(pls_token, 9, length(pls_token) - 9)
                if trim(pls_raw_search) is "" then
                    give back list_error("--search needs a value.")
                end
                set pls_search to pls_raw_search
            else if pls_token is "--sort" then
                set pls_index to pls_index + 1
                if pls_index >= length(arguments) then
                    give back list_error("--sort needs a field.")
                end
                set pls_parsed_sort to parse_sort_field(arguments[pls_index])
                if pls_parsed_sort.ok is no then
                    give back list_error(pls_parsed_sort.message)
                end
                set pls_sort_field to pls_parsed_sort.value
            else if starts_with(pls_token, "--sort=") then
                set pls_raw_sort to text.slice(pls_token, 7, length(pls_token) - 7)
                set pls_parsed_sort to parse_sort_field(pls_raw_sort)
                if pls_parsed_sort.ok is no then
                    give back list_error(pls_parsed_sort.message)
                end
                set pls_sort_field to pls_parsed_sort.value
            else if pls_token is "--reverse" or pls_token is "--desc" or pls_token is "-r" then
                set pls_descending to yes
            else if pls_token is "--asc" then
                set pls_descending to no
            else if pls_token is "--limit" or pls_token is "-n" then
                set pls_index to pls_index + 1
                if pls_index >= length(arguments) then
                    give back list_error("--limit needs a number.")
                end
                set pls_parsed_limit to parse_limit(arguments[pls_index])
                if pls_parsed_limit.ok is no then
                    give back list_error(pls_parsed_limit.message)
                end
                set pls_limit to pls_parsed_limit.value
            else if starts_with(pls_token, "--limit=") then
                set pls_raw_limit to text.slice(pls_token, 8, length(pls_token) - 8)
                set pls_parsed_limit to parse_limit(pls_raw_limit)
                if pls_parsed_limit.ok is no then
                    give back list_error(pls_parsed_limit.message)
                end
                set pls_limit to pls_parsed_limit.value
            else if pls_token is "--due" or pls_token is "-d" then
                set pls_index to pls_index + 1
                if pls_index >= length(arguments) then
                    give back list_error("--due needs a date.")
                end
                set pls_parsed to parse_deadline(arguments[pls_index])
                if pls_parsed.ok is no then
                    give back list_error(pls_parsed.message)
                end
                if pls_parsed.value is nothing then
                    give back list_error("--due needs a date, not 'none'.")
                end
                set pls_due_before to pls_parsed.value + DAY_SECONDS
            else if starts_with(pls_token, "--due=") then
                set pls_raw_due to text.slice(pls_token, 6, length(pls_token) - 6)
                set pls_parsed to parse_deadline(pls_raw_due)
                if pls_parsed.ok is no then
                    give back list_error(pls_parsed.message)
                end
                if pls_parsed.value is nothing then
                    give back list_error("--due needs a date, not 'none'.")
                end
                set pls_due_before to pls_parsed.value + DAY_SECONDS
            else if pls_token is "--" then
                if pls_index + 1 < length(arguments) then
                    give back list_error("Unexpected argument: " + sanitize_display(arguments[pls_index + 1]) + ".")
                end
                set pls_index to length(arguments)
            else
                give back list_error("Unknown option: " + sanitize_display(pls_token))
            end
            set pls_index to pls_index + 1
        end
        give back {ok: yes, status: pls_status, tag: pls_tag, overdue: pls_overdue, due_before: pls_due_before, search: pls_search, sort_field: pls_sort_field, descending: pls_descending, limit: pls_limit, message: ""}
    end
    to stats_record(sr_store, sr_now)
        set sr_tags to all_tags(sr_store)
        give back {total: length(sr_store.tasks), pending: length(query_tasks(sr_store, "pending", nothing, no, nothing, sr_now)), done: length(query_tasks(sr_store, "done", nothing, no, nothing, sr_now)), overdue: length(query_tasks(sr_store, "pending", nothing, yes, nothing, sr_now)), tags: sr_tags, tag_count: length(sr_tags)}
    end
    to usage()
        give back "todo_cli - a small task manager with tags and deadlines\n\nUsage:\n  rb run src/todo_cli.rb [--file STORE] [--json] [--quiet] <command> [options]\n\nCommands:\n  add <title...> [--tag TAG]... [--due DATE]   Add a task\n  list [options]                                List tasks\n  search <text>                                 Search titles and tags\n  show <id>                                     Show one task\n  done <id>                                     Mark a task done\n  undo <id>                                     Mark a task pending\n  edit <id> <title...>                          Rename a task\n  tag <id> <tag...>                             Add tags\n  untag <id> <tag>                              Remove a tag\n  retag <old> <new>                             Rename a tag everywhere\n  due <id> <date|none>                          Set or clear a deadline\n  duplicate <id>                                Clone a task as pending\n  remove <id>                                   Delete a task\n  clear                                         Delete completed tasks\n  tags                                          List all tags\n  stats                                         Show counts\n  import FILE [--replace]                       Merge or replace from a JSON store\n  export [FILE]                                 Print or write the JSON store\n  backup [FILE]                                 Copy the store to FILE or <store>.bak\n  restore [FILE]                                Replace the store from FILE or <store>.bak\n  check | doctor                                Validate the store and report backup health\n  version                                       Show the version\n  help                                          Show this help\n\nGlobal options:\n  --file STORE | -f STORE      Use STORE instead of .todo_cli.json\n  --json                       Machine-readable output for list/show/stats/tags/check\n  --quiet | -q                 Suppress normal output\n  --no-lock                    Skip the cooperative store lock\n  --lock-timeout SECONDS       Wait up to SECONDS for a busy store lock\n  --lock-poll SECONDS          Seconds between lock attempts (default 0.05)\n  --backup                     Rotate <store>.bak before saving (default)\n  --no-backup                  Keep the existing <store>.bak unchanged\n  --dry-run                    Validate a mutation without saving the store\n  --                           End option parsing for literal dash arguments\n\nList options:\n  --all | --pending | --done   Choose a status (default: pending)\n  --tag TAG                    Only tasks carrying TAG\n  --search TEXT | -s TEXT      Only tasks whose title or tags contain TEXT\n  --overdue                    Only overdue tasks\n  --due DATE                   Tasks due on or before DATE\n  --sort FIELD                 Sort by id, title, created, due, or status\n  --reverse | --desc           Reverse the sort order\n  --limit N | -n N             Show at most N tasks\n\nDates are written YYYY-MM-DD. The default store is .todo_cli.json.\nStore updates are atomic and guarded by a cooperative lock file."
    end
    to command_error(store, message)
        give back {ok: no, store: store, output: "", changed: no, warnings: [], message: sanitize_display(message)}
    end
    to command_success(store, output, changed)
        give back {ok: yes, store: store, output: sanitize_output(output), changed: changed, warnings: [], message: ""}
    end
    to dispatch(store, arguments, now)
        give back dispatch_with_dry_run(store, arguments, now, no)
    end
    to dispatch_with_dry_run(store, arguments, now, dry_run)
        if length(arguments) is 0 then
            set parsed to parse_list_args([])
            set tasks to select_tasks(store, parsed, now)
            give back command_success(store, format_tasks(tasks, now), no)
        end
        set command to lowercase(arguments[0])
        set rest to skip(arguments, 1)
        if command is "help" or command is "--help" or command is "-h" then
            if length(rest) > 0 then
                give back command_error(store, "The help command takes no arguments.")
            end
            give back command_success(store, usage(), no)
        end
        if command is "version" or command is "--version" or command is "-V" then
            if length(rest) > 0 then
                give back command_error(store, "The version command takes no arguments.")
            end
            give back command_success(store, APP_NAME + " " + APP_VERSION, no)
        end
        if command is "add" or command is "new" then
            set parsed to parse_add_args(rest)
            if parsed.ok is no then
                give back command_error(store, parsed.message)
            end
            set updated to add_task(store, parsed.title, parsed.tags, parsed.deadline, now)
            set task to updated.tasks[length(updated.tasks) - 1]
            give back command_success(updated, "Added #" + to_text(task.id) + ": " + sanitize_display(task.title), yes)
        end
        if command is "duplicate" or command is "clone" then
            if length(rest) is 0 then
                give back command_error(store, "duplicate needs a task id.")
            end
            if length(rest) > 1 then
                give back command_error(store, "The duplicate command takes exactly one task id.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            set duplicate_source_id to task.id
            set duplicate_source_title to task.title
            set updated to duplicate_task(store, duplicate_source_id, now)
            set copy to updated.tasks[length(updated.tasks) - 1]
            give back command_success(updated, "Duplicated #" + to_text(duplicate_source_id) + " as #" + to_text(copy.id) + ": " + sanitize_display(duplicate_source_title), yes)
        end
        if command is "list" or command is "ls" then
            set parsed to parse_list_args(rest)
            if parsed.ok is no then
                give back command_error(store, parsed.message)
            end
            set tasks to select_tasks(store, parsed, now)
            give back command_success(store, format_tasks(tasks, now), no)
        end
        if command is "search" or command is "find" then
            set query_tokens to option_marked_arguments(rest)
            if length(query_tokens) is 0 then
                give back command_error(store, "search needs some text.")
            end
            set query to trim(join(query_tokens, " "))
            if query is "" then
                give back command_error(store, "search needs some text.")
            end
            set found to search_tasks(store.tasks, query)
            give back command_success(store, format_tasks(found, now), no)
        end
        if command is "show" then
            if length(rest) is 0 then
                give back command_error(store, "show needs a task id.")
            end
            if length(rest) > 1 then
                give back command_error(store, "The show command takes exactly one task id.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            give back command_success(store, format_task(task, now), no)
        end
        if command is "done" or command is "complete" then
            if length(rest) is 0 then
                give back command_error(store, "done needs a task id.")
            end
            if length(rest) > 1 then
                give back command_error(store, "The done command takes exactly one task id.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            if task.done is yes then
                give back command_success(store, "Task #" + to_text(task.id) + " is already done.", no)
            end
            set updated to complete_task(store, task.id, now)
            give back command_success(updated, "Completed #" + to_text(task.id) + ": " + sanitize_display(task.title), yes)
        end
        if command is "undo" or command is "uncomplete" then
            if length(rest) is 0 then
                give back command_error(store, "undo needs a task id.")
            end
            if length(rest) > 1 then
                give back command_error(store, "The undo command takes exactly one task id.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            if task.done is no then
                give back command_success(store, "Task #" + to_text(task.id) + " is already pending.", no)
            end
            set updated to reopen_task(store, task.id)
            give back command_success(updated, "Reopened #" + to_text(task.id) + ": " + sanitize_display(task.title), yes)
        end
        if command is "edit" or command is "rename" then
            if length(rest) < 2 then
                give back command_error(store, "edit needs a task id and a new title.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            set title to trim(join(option_marked_arguments(skip(rest, 1)), " "))
            if title is "" then
                give back command_error(store, "A new title is required.")
            end
            set updated to rename_task(store, task.id, title)
            give back command_success(updated, "Renamed #" + to_text(task.id) + ": " + sanitize_display(title), yes)
        end
        if command is "tag" then
            if length(rest) < 2 then
                give back command_error(store, "tag needs a task id and at least one tag.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            set tags to normalize_tags(option_marked_arguments(skip(rest, 1)))
            if length(tags) is 0 then
                give back command_error(store, "At least one non-empty tag is required.")
            end
            set fresh_tags to []
            for each fresh_tag in tags
                if not (fresh_tag is in task.tags) then
                    set fresh_tags to push(fresh_tags, fresh_tag)
                end
            end
            if length(fresh_tags) is 0 then
                give back command_success(store, "Task #" + to_text(task.id) + " already has tag(s): " + join(sanitize_texts(tags), ",") + ".", no)
            end
            set updated to add_task_tags(store, task.id, tags)
            give back command_success(updated, "Tagged #" + to_text(task.id) + ": " + join(sanitize_texts(tags), ","), yes)
        end
        if command is "untag" then
            if length(rest) < 2 then
                give back command_error(store, "untag needs a task id and a tag.")
            end
            if length(rest) > 2 then
                give back command_error(store, "The untag command takes one task id and one tag.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            set untag_tokens to option_marked_arguments(skip(rest, 1))
            if length(untag_tokens) is 0 then
                give back command_error(store, "untag needs a tag.")
            end
            set target_tag to lowercase(trim(untag_tokens[0]))
            if target_tag is "" then
                give back command_error(store, "untag needs a non-empty tag.")
            end
            if not (target_tag is in task.tags) then
                give back command_success(store, "Task #" + to_text(task.id) + " does not have tag '" + sanitize_display(target_tag) + "'.", no)
            end
            set updated to remove_task_tag(store, task.id, target_tag)
            give back command_success(updated, "Removed tag '" + sanitize_display(target_tag) + "' from #" + to_text(task.id) + ".", yes)
        end
        if command is "retag" then
            if length(rest) < 2 then
                give back command_error(store, "retag needs an old tag and a new tag.")
            end
            if length(rest) > 2 then
                give back command_error(store, "The retag command takes exactly an old tag and a new tag.")
            end
            set old_tag to lowercase(trim(rest[0]))
            set new_tag to lowercase(trim(rest[1]))
            if old_tag is "" then
                give back command_error(store, "retag needs a non-empty old tag.")
            end
            if new_tag is "" then
                give back command_error(store, "retag needs a non-empty new tag.")
            end
            set found_any to no
            for each existing_task in store.tasks
                if old_tag is in existing_task.tags then
                    set found_any to yes
                end
            end
            if found_any is no then
                give back command_success(store, "No task has tag '" + sanitize_display(old_tag) + "'.", no)
            end
            if old_tag is new_tag then
                give back command_success(store, "Tag '" + sanitize_display(old_tag) + "' is already named that.", no)
            end
            set updated to rename_tag(store, old_tag, new_tag)
            give back command_success(updated, "Renamed tag '" + sanitize_display(old_tag) + "' to '" + sanitize_display(new_tag) + "'.", yes)
        end
        if command is "due" or command is "deadline" then
            if length(rest) < 2 then
                give back command_error(store, "due needs a task id and a date or 'none'.")
            end
            if length(rest) > 2 then
                give back command_error(store, "The due command takes one task id and one date.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            if trim(rest[1]) is "" then
                give back command_error(store, "due needs a date or 'none'.")
            end
            set parsed_due to parse_deadline(rest[1])
            if parsed_due.ok is no then
                give back command_error(store, parsed_due.message)
            end
            set updated to set_task_deadline(store, task.id, parsed_due.value)
            if parsed_due.value is nothing then
                give back command_success(updated, "Cleared deadline for #" + to_text(task.id) + ".", yes)
            end
            give back command_success(updated, "Set deadline for #" + to_text(task.id) + ": " + format_timestamp(parsed_due.value, "%Y-%m-%d"), yes)
        end
        if command is "remove" or command is "delete" or command is "rm" then
            if length(rest) is 0 then
                give back command_error(store, "remove needs a task id.")
            end
            if length(rest) > 1 then
                give back command_error(store, "The remove command takes exactly one task id.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            set updated to remove_task(store, task.id)
            give back command_success(updated, "Removed #" + to_text(task.id) + ": " + sanitize_display(task.title), yes)
        end
        if command is "clear" then
            if length(rest) > 0 then
                give back command_error(store, "The clear command takes no arguments.")
            end
            set before to length(store.tasks)
            set updated to clear_completed(store)
            set removed to before - length(updated.tasks)
            if removed is 0 then
                give back command_success(store, "Removed 0 completed task(s).", no)
            end
            give back command_success(updated, "Removed " + to_text(removed) + " completed task(s).", yes)
        end
        if command is "import" then
            set import_args to parse_import_args(rest)
            if import_args.ok is no then
                give back command_error(store, import_args.message)
            end
            if files.exists(import_args.file) is no then
                give back command_error(store, "Cannot import '" + sanitize_display(import_args.file) + "': file does not exist.")
            end
            if path_is_directory(import_args.file) is yes then
                give back command_error(store, "Cannot import '" + sanitize_display(import_args.file) + "': path is a directory.")
            end
            if path_is_special_device(import_args.file) is yes then
                give back command_error(store, "Cannot import '" + sanitize_display(import_args.file) + "': path is not a regular file.")
            end
            set imported to load_store(import_args.file)
            if imported.ok is no then
                give back command_error(store, imported.message)
            end
            set incoming to imported.store
            set import_count to length(incoming.tasks)
            if import_args.replace is yes then
                give back command_success(incoming, "Imported " + to_text(import_count) + " task(s) from " + sanitize_display(import_args.file) + " (replaced existing tasks).", yes)
            end
            if import_count is 0 then
                give back command_success(store, "Imported 0 task(s) from " + sanitize_display(import_args.file) + ".", no)
            end
            set merged to merge_stores(store, incoming)
            give back command_success(merged, "Imported " + to_text(import_count) + " task(s) from " + sanitize_display(import_args.file) + ".", yes)
        end
        if command is "export" then
            if length(rest) > 1 then
                give back command_error(store, "The export command takes at most one file path.")
            end
            set text to safe_json(store)
            if length(rest) > 0 then
                if dry_run is yes then
                    give back command_error(store, "export FILE cannot be used with --dry-run.")
                end
                set saved to save_store(rest[0], store)
                if saved.ok is no then
                    give back command_error(store, saved.message)
                end
                give back command_success(store, "Exported " + to_text(length(store.tasks)) + " task(s) to " + sanitize_display(rest[0]) + ".", no)
            end
            give back command_success(store, text, no)
        end
        if command is "tags" then
            if length(rest) > 0 then
                give back command_error(store, "The tags command takes no arguments.")
            end
            set tags to all_tags(store)
            if length(tags) is 0 then
                give back command_success(store, "No tags.", no)
            end
            give back command_success(store, join(sanitize_texts(tags), "\n"), no)
        end
        if command is "stats" then
            if length(rest) > 0 then
                give back command_error(store, "The stats command takes no arguments.")
            end
            give back command_success(store, format_stats(store, now), no)
        end
        give back command_error(store, "Unknown command '" + sanitize_display(command) + "'. Try 'help'.")
    end
    to dispatch_with_options(dwo_store, dwo_arguments, dwo_now, dwo_options)
        if dwo_options.json is no then
            give back dispatch_with_dry_run(dwo_store, dwo_arguments, dwo_now, dwo_options.dry_run)
        end
        if length(dwo_arguments) is 0 then
            set dwo_parsed to parse_list_args([])
            set dwo_tasks to select_tasks(dwo_store, dwo_parsed, dwo_now)
            give back command_success(dwo_store, safe_json({tasks: dwo_tasks, count: length(dwo_tasks)}), no)
        end
        set dwo_command to lowercase(dwo_arguments[0])
        set dwo_rest to skip(dwo_arguments, 1)
        if dwo_command is "list" or dwo_command is "ls" then
            set dwo_parsed to parse_list_args(dwo_rest)
            if dwo_parsed.ok is no then
                give back command_error(dwo_store, dwo_parsed.message)
            end
            set dwo_tasks to select_tasks(dwo_store, dwo_parsed, dwo_now)
            give back command_success(dwo_store, safe_json({tasks: dwo_tasks, count: length(dwo_tasks)}), no)
        end
        if dwo_command is "search" or dwo_command is "find" then
            set dwo_query_tokens to option_marked_arguments(dwo_rest)
            if length(dwo_query_tokens) is 0 then
                give back command_error(dwo_store, "search needs some text.")
            end
            set dwo_query to trim(join(dwo_query_tokens, " "))
            if dwo_query is "" then
                give back command_error(dwo_store, "search needs some text.")
            end
            set dwo_found to search_tasks(dwo_store.tasks, dwo_query)
            give back command_success(dwo_store, safe_json({tasks: dwo_found, count: length(dwo_found)}), no)
        end
        if dwo_command is "show" then
            if length(dwo_rest) is 0 then
                give back command_error(dwo_store, "show needs a task id.")
            end
            if length(dwo_rest) > 1 then
                give back command_error(dwo_store, "The show command takes exactly one task id.")
            end
            set dwo_parsed_id to parse_positive_id(dwo_rest[0])
            if dwo_parsed_id.ok is no then
                give back command_error(dwo_store, dwo_parsed_id.message)
            end
            set dwo_task to find_task(dwo_store, dwo_parsed_id.value)
            if dwo_task is nothing then
                give back command_error(dwo_store, "No task with id " + to_text(dwo_parsed_id.value) + ".")
            end
            give back command_success(dwo_store, safe_json(dwo_task), no)
        end
        if dwo_command is "tags" then
            if length(dwo_rest) > 0 then
                give back command_error(dwo_store, "The tags command takes no arguments.")
            end
            give back command_success(dwo_store, safe_json({tags: all_tags(dwo_store)}), no)
        end
        if dwo_command is "stats" then
            if length(dwo_rest) > 0 then
                give back command_error(dwo_store, "The stats command takes no arguments.")
            end
            give back command_success(dwo_store, safe_json(stats_record(dwo_store, dwo_now)), no)
        end
        if dwo_command is "export" then
            if length(dwo_rest) > 1 then
                give back command_error(dwo_store, "The export command takes at most one file path.")
            end
            if length(dwo_rest) > 0 then
                if dwo_options.dry_run is yes then
                    give back command_error(dwo_store, "export FILE cannot be used with --dry-run.")
                end
                set dwo_saved to save_store(dwo_rest[0], dwo_store)
                if dwo_saved.ok is no then
                    give back command_error(dwo_store, dwo_saved.message)
                end
                give back command_success(dwo_store, safe_json({path: dwo_rest[0], count: length(dwo_store.tasks), store: dwo_store}), no)
            end
            give back command_success(dwo_store, safe_json(dwo_store), no)
        end
        if dwo_command is "version" or dwo_command is "--version" or dwo_command is "-V" then
            if length(dwo_rest) > 0 then
                give back command_error(dwo_store, "The version command takes no arguments.")
            end
            give back command_success(dwo_store, safe_json({name: APP_NAME, version: APP_VERSION}), no)
        end
        give back dispatch_with_dry_run(dwo_store, dwo_arguments, dwo_now, dwo_options.dry_run)
    end
    to default_cli_options()
        give back {json: no, quiet: no, lock: yes, dry_run: no, file: nothing, lock_timeout: 0, lock_poll: 0.05, no_backup: no}
    end
    to parse_cli_options(arguments)
        set pco_options to default_cli_options()
        set pco_rest to []
        set pco_index to 0
        while pco_index < length(arguments)
            set pco_token to arguments[pco_index]
            if pco_token is "--file" or pco_token is "-f" then
                if pco_index + 1 >= length(arguments) then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--file needs a path."}
                end
                set pco_options.file to arguments[pco_index + 1]
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--file=") then
                set pco_raw_file to text.slice(pco_token, 7, length(pco_token) - 7)
                if trim(pco_raw_file) is "" then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--file needs a path."}
                end
                set pco_options.file to pco_raw_file
                set pco_index to pco_index + 1
            else if pco_token is "--json" then
                set pco_options.json to yes
                set pco_index to pco_index + 1
            else if pco_token is "--quiet" or pco_token is "-q" then
                set pco_options.quiet to yes
                set pco_index to pco_index + 1
            else if pco_token is "--no-lock" then
                set pco_options.lock to no
                set pco_index to pco_index + 1
            else if pco_token is "--dry-run" then
                set pco_options.dry_run to yes
                set pco_index to pco_index + 1
            else if pco_token is "--backup" then
                set pco_options.no_backup to no
                set pco_index to pco_index + 1
            else if pco_token is "--no-backup" then
                set pco_options.no_backup to yes
                set pco_index to pco_index + 1
            else if pco_token is "--lock-timeout" then
                if pco_index + 1 >= length(arguments) then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--lock-timeout needs a number."}
                end
                set pco_parsed_timeout to parse_seconds_value(arguments[pco_index + 1], "--lock-timeout")
                if pco_parsed_timeout.ok is no then
                    give back {ok: no, options: pco_options, args: pco_rest, message: pco_parsed_timeout.message}
                end
                set pco_options.lock_timeout to pco_parsed_timeout.value
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--lock-timeout=") then
                set pco_raw_timeout to text.slice(pco_token, 15, length(pco_token) - 15)
                set pco_parsed_timeout to parse_seconds_value(pco_raw_timeout, "--lock-timeout")
                if pco_parsed_timeout.ok is no then
                    give back {ok: no, options: pco_options, args: pco_rest, message: pco_parsed_timeout.message}
                end
                set pco_options.lock_timeout to pco_parsed_timeout.value
                set pco_index to pco_index + 1
            else if pco_token is "--lock-poll" then
                if pco_index + 1 >= length(arguments) then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--lock-poll needs a number."}
                end
                set pco_parsed_poll to parse_seconds_value(arguments[pco_index + 1], "--lock-poll")
                if pco_parsed_poll.ok is no then
                    give back {ok: no, options: pco_options, args: pco_rest, message: pco_parsed_poll.message}
                end
                set pco_options.lock_poll to pco_parsed_poll.value
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--lock-poll=") then
                set pco_raw_poll to text.slice(pco_token, 12, length(pco_token) - 12)
                set pco_parsed_poll to parse_seconds_value(pco_raw_poll, "--lock-poll")
                if pco_parsed_poll.ok is no then
                    give back {ok: no, options: pco_options, args: pco_rest, message: pco_parsed_poll.message}
                end
                set pco_options.lock_poll to pco_parsed_poll.value
                set pco_index to pco_index + 1
            else if pco_token is "--" then
                if length(pco_rest) is 0 then
                    set pco_rest to chain(pco_rest, skip(arguments, pco_index + 1))
                else
                    set pco_rest to chain(pco_rest, skip(arguments, pco_index))
                end
                set pco_index to length(arguments)
            else
                set pco_rest to push(pco_rest, pco_token)
                set pco_index to pco_index + 1
            end
        end
        give back {ok: yes, options: pco_options, args: pco_rest, message: ""}
    end
    to acquire_lock(path, pid, session, root)
        if not is_text(path) then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        if trim(path) is "" then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        set al_stale to no
        if files.exists(path) is yes then
            set al_current to read_lock(path)
            if al_current.ok is yes then
                set al_owner_pid to numeric_or(al_current.owner.pid, 0)
                if al_owner_pid > 0 then
                    if al_owner_pid is not pid then
                        if pid_alive(al_owner_pid, root) is yes then
                            give back {ok: no, acquired: no, stale: no, owner: al_current.owner, message: "another todo_cli command is already using " + sanitize_display(path) + " (pid " + to_text(al_owner_pid) + ")"}
                        end
                        set al_stale to yes
                    end
                else
                    if lock_stale(path, root) is no then
                        give back {ok: no, acquired: no, stale: no, owner: al_current.owner, message: "task store lock " + sanitize_display(path) + " is held by an unknown process"}
                    end
                    set al_stale to yes
                end
            else
                set al_stale to yes
            end
        end
        set al_payload to lock_payload(pid, session)
        set al_temporary to unique_temp_path(path, ".tmp")
        if al_temporary is nothing then
            give back {ok: no, acquired: no, stale: al_stale, owner: al_payload, message: "cannot write lock " + sanitize_display(path) + ": no unique temporary path available"}
        end
        try
            files.write(al_temporary, json.stringify(al_payload) + "
")
            files.rename(al_temporary, path)
        catch error of Error problem
            remove_file_quiet(al_temporary)
            give back {ok: no, acquired: no, stale: al_stale, owner: al_payload, message: "cannot write lock " + sanitize_display(path) + ": " + sanitize_display(problem.message)}
        end
        give back {ok: yes, acquired: yes, stale: al_stale, owner: al_payload, message: ""}
    end
    to acquire_lock_wait(path, pid, session, root, timeout, poll)
        set alw_wait to numeric_or(timeout, 0)
        if alw_wait <= 0 then
            give back acquire_lock(path, pid, session, root)
        end
        if alw_wait > MAX_LOCK_WAIT then
            set alw_wait to MAX_LOCK_WAIT
        end
        set alw_interval to numeric_or(poll, 0.05)
        if alw_interval <= 0 then
            set alw_interval to 0.05
        end
        if alw_interval < MIN_LOCK_POLL then
            set alw_interval to MIN_LOCK_POLL
        end
        set alw_attempts to math.floor(alw_wait / alw_interval)
        if alw_attempts < 1 then
            set alw_attempts to 1
        end
        if alw_attempts > MAX_LOCK_ATTEMPTS then
            set alw_attempts to MAX_LOCK_ATTEMPTS
            set alw_interval to alw_wait / alw_attempts
        end
        set alw_result to acquire_lock(path, pid, session, root)
        set alw_tries to 1
        while alw_result.acquired is no and alw_tries < alw_attempts
            if starts_with(to_text(alw_result.message), "cannot ") then
                give back alw_result
            end
            time.sleep(alw_interval)
            set alw_result to acquire_lock(path, pid, session, root)
            set alw_tries to alw_tries + 1
        end
        if alw_result.acquired is no and alw_result.ok is no then
            set alw_result.message to alw_result.message + " (waited " + to_text(alw_wait) + "s)"
        end
        give back alw_result
    end
    to release_lock(path, pid)
        if not is_text(path) then
            give back {ok: no, message: "no lock path given"}
        end
        if trim(path) is "" then
            give back {ok: no, message: "no lock path given"}
        end
        if files.exists(path) is no then
            give back {ok: yes, message: ""}
        end
        set rel_current to read_lock(path)
        if rel_current.ok is yes then
            set rel_owner_pid to numeric_or(rel_current.owner.pid, 0)
            if rel_owner_pid > 0 and rel_owner_pid is not pid then
                give back {ok: no, message: "lock is owned by pid " + to_text(rel_owner_pid)}
            end
        end
        try
            files.delete(path)
        catch error of Error problem
            give back {ok: no, message: "cannot remove lock " + sanitize_display(path) + ": " + sanitize_display(problem.message)}
        end
        give back {ok: yes, message: ""}
    end
    to first_command(arguments)
        if length(arguments) is 0 then
            give back ""
        end
        give back lowercase(arguments[0])
    end
    to store_health(path)
        set sh_exists to files.exists(path)
        set sh_loaded to load_store(path)
        set sh_backup_path to path + BACKUP_SUFFIX
        set sh_backup_exists to files.exists(sh_backup_path)
        set sh_backup_ok to no
        set sh_backup_tasks to 0
        set sh_backup_message to ""
        if sh_backup_exists is yes then
            set sh_backup to load_store(sh_backup_path)
            if sh_backup.ok is yes then
                set sh_backup_ok to yes
                set sh_backup_tasks to length(sh_backup.store.tasks)
            else
                set sh_backup_message to sh_backup.message
            end
        end
        give back {exists: sh_exists, ok: sh_loaded.ok, kind: sh_loaded.kind, message: sh_loaded.message, tasks: length(sh_loaded.store.tasks), next_id: sh_loaded.store.next_id, backup_path: sh_backup_path, backup_exists: sh_backup_exists, backup_ok: sh_backup_ok, backup_tasks: sh_backup_tasks, backup_message: sh_backup_message}
    end
    to check_store_command(chc_path, chc_arguments, chc_now, chc_options)
        set chc_rest to skip(chc_arguments, 1)
        if length(chc_rest) > 0 then
            give back command_error(empty_store(), "The check command takes no arguments.")
        end
        set chc_health to store_health(chc_path)
        set chc_warnings to []
        if chc_health.ok is no then
            set chc_message to chc_health.message
            if chc_health.backup_ok is yes then
                set chc_message to chc_message + " A valid backup is available at " + sanitize_display(chc_health.backup_path) + "; run 'restore' to recover it."
            else if chc_health.backup_exists is yes then
                set chc_warnings to push(chc_warnings, "Backup " + sanitize_display(chc_health.backup_path) + " is also unreadable: " + sanitize_display(chc_health.backup_message))
            end
            set chc_failure to command_error(empty_store(), chc_message)
            set chc_failure.warnings to chc_warnings
            if chc_options.json is yes then
                set chc_failure.output to safe_json(chc_health)
            end
            give back chc_failure
        end
        set chc_output to "No task store at " + sanitize_display(chc_path) + " yet."
        if chc_health.exists is yes then
            set chc_output to "Task store is healthy: " + to_text(chc_health.tasks) + " task(s), next id " + to_text(chc_health.next_id) + "."
        end
        if chc_health.backup_exists is yes then
            if chc_health.backup_ok is yes then
                set chc_output to chc_output + "\nBackup: " + sanitize_display(chc_health.backup_path) + " (" + to_text(chc_health.backup_tasks) + " task(s))."
            else
                set chc_output to chc_output + "\nBackup: " + sanitize_display(chc_health.backup_path) + " (unreadable)."
                set chc_warnings to push(chc_warnings, "Backup " + sanitize_display(chc_health.backup_path) + " is unreadable: " + sanitize_display(chc_health.backup_message))
            end
        else
            set chc_output to chc_output + "\nBackup: none."
        end
        if chc_options.json is yes then
            set chc_output to safe_json(chc_health)
        end
        set chc_result to command_success(empty_store(), chc_output, no)
        set chc_result.warnings to chc_warnings
        give back chc_result
    end
    to store_file_command(sfc_path, sfc_store, sfc_arguments, sfc_now, sfc_options)
        set sfc_command to first_command(sfc_arguments)
        if sfc_command is not "backup" and sfc_command is not "restore" then
            give back {handled: no, result: nothing}
        end
        set sfc_rest to skip(sfc_arguments, 1)
        set sfc_parsed to parse_file_command_args(sfc_rest)
        if sfc_parsed.ok is no then
            give back {handled: yes, result: command_error(sfc_store, sfc_parsed.message)}
        end
        if sfc_command is "backup" then
            set sfc_target to sfc_parsed.file
            if sfc_target is nothing then
                set sfc_target to sfc_path + BACKUP_SUFFIX
            end
            if paths_alias(sfc_target, sfc_path) then
                give back {handled: yes, result: command_error(sfc_store, "The backup path must not be the store path.")}
            end
            if paths_alias(sfc_target, default_lock_path(sfc_path)) then
                give back {handled: yes, result: command_error(sfc_store, "The backup path must not be the store lock path.")}
            end
            if sfc_options.dry_run is yes then
                set sfc_output to "Would back up " + to_text(length(sfc_store.tasks)) + " task(s) to " + sanitize_display(sfc_target) + "."
                set sfc_result to command_success(sfc_store, sfc_output, no)
            else
                set sfc_saved to save_store_with_options(sfc_target, sfc_store, {no_backup: yes})
                if sfc_saved.ok is no then
                    give back {handled: yes, result: command_error(sfc_store, sfc_saved.message)}
                end
                set sfc_output to "Backed up " + to_text(length(sfc_store.tasks)) + " task(s) to " + sanitize_display(sfc_target) + "."
                set sfc_result to command_success(sfc_store, sfc_output, no)
            end
            if sfc_options.json is yes then
                set sfc_result.output to safe_json({path: sfc_target, count: length(sfc_store.tasks), dry_run: sfc_options.dry_run, store: sfc_store})
            end
            give back {handled: yes, result: sfc_result}
        end
        set sfc_source to sfc_parsed.file
        if sfc_source is nothing then
            set sfc_source to sfc_path + BACKUP_SUFFIX
        end
        if files.exists(sfc_source) is no then
            give back {handled: yes, result: command_error(sfc_store, "Cannot restore '" + sanitize_display(sfc_source) + "': file does not exist.")}
        end
        if path_is_directory(sfc_source) is yes then
            give back {handled: yes, result: command_error(sfc_store, "Cannot restore '" + sanitize_display(sfc_source) + "': path is a directory.")}
        end
        if path_is_special_device(sfc_source) is yes then
            give back {handled: yes, result: command_error(sfc_store, "Cannot restore '" + sanitize_display(sfc_source) + "': path is not a regular file.")}
        end
        set sfc_loaded to load_store(sfc_source)
        if sfc_loaded.ok is no then
            give back {handled: yes, result: command_error(sfc_store, "Cannot restore '" + sanitize_display(sfc_source) + "': " + sfc_loaded.message)}
        end
        set sfc_count to length(sfc_loaded.store.tasks)
        if sfc_options.dry_run is yes then
            set sfc_output to "Would restore " + to_text(sfc_count) + " task(s) from " + sanitize_display(sfc_source) + "."
        else
            set sfc_output to "Restored " + to_text(sfc_count) + " task(s) from " + sanitize_display(sfc_source) + "."
        end
        set sfc_result to command_success(sfc_loaded.store, sfc_output, yes)
        set sfc_result.no_backup to yes
        if sfc_options.json is yes then
            set sfc_result.output to safe_json({path: sfc_source, count: sfc_count, dry_run: sfc_options.dry_run, store: sfc_loaded.store})
        end
        give back {handled: yes, result: sfc_result}
    end
    to run_command_locked(rcl_store_path, rcl_arguments, rcl_now, rcl_options)
        set rcl_command to first_command(rcl_arguments)
        if rcl_command is "check" or rcl_command is "doctor" then
            give back check_store_command(rcl_store_path, rcl_arguments, rcl_now, rcl_options)
        end
        set rcl_loaded to load_or_recover_store(rcl_store_path)
        if rcl_loaded.ok is no then
            give back {ok: no, store: empty_store(), output: "", changed: no, warnings: [], message: rcl_loaded.message}
        end
        set rcl_warnings to []
        if rcl_loaded.recovered is yes then
            set rcl_warning to "Recovered from a corrupt task store."
            if rcl_loaded.backup is not "" then
                set rcl_warning to rcl_warning + " Backup saved to " + rcl_loaded.backup + "."
            end
            if rcl_loaded.message is not "" then
                set rcl_warning to rcl_warning + " (" + rcl_loaded.message + ")"
            end
            set rcl_warnings to push(rcl_warnings, sanitize_display(rcl_warning))
        end
        set rcl_file to store_file_command(rcl_store_path, rcl_loaded.store, rcl_arguments, rcl_now, rcl_options)
        set rcl_result to nothing
        if rcl_file.handled is yes then
            set rcl_result to rcl_file.result
        else
            set rcl_result to dispatch_with_options(rcl_loaded.store, rcl_arguments, rcl_now, rcl_options)
        end
        if rcl_result.ok is yes and rcl_result.changed is yes and rcl_options.dry_run is not yes then
            set rcl_save_options to {no_backup: rcl_options.no_backup}
            if rcl_result.no_backup is yes then
                set rcl_save_options.no_backup to yes
            end
            set rcl_saved to save_store_with_options(rcl_store_path, rcl_result.store, rcl_save_options)
            if rcl_saved.ok is no then
                give back {ok: no, store: rcl_result.store, output: rcl_result.output, changed: yes, warnings: rcl_warnings, message: rcl_saved.message}
            end
        end
        set rcl_result.warnings to chain(rcl_warnings, rcl_result.warnings)
        give back rcl_result
    end
    to run_command_with_options(rcw_store_path, rcw_arguments, rcw_now, rcw_options)
        if not is_text(rcw_store_path) then
            give back {ok: no, store: empty_store(), output: "", changed: no, warnings: [], message: "no store path given"}
        end
        if trim(rcw_store_path) is "" then
            give back {ok: no, store: empty_store(), output: "", changed: no, warnings: [], message: "no store path given"}
        end
        set rcw_use_lock to rcw_options.lock
        set rcw_lock_path to default_lock_path(rcw_store_path)
        set rcw_pid to current_pid()
        if rcw_use_lock is yes then
            set rcw_acquired to acquire_lock_wait(rcw_lock_path, rcw_pid, new_session(rcw_pid), "/proc", rcw_options.lock_timeout, rcw_options.lock_poll)
            if rcw_acquired.ok is no then
                give back {ok: no, store: empty_store(), output: "", changed: no, warnings: [], message: rcw_acquired.message}
            end
        end
        set rcw_result to run_command_locked(rcw_store_path, rcw_arguments, rcw_now, rcw_options)
        if rcw_use_lock is yes then
            set rcw_released to release_lock(rcw_lock_path, rcw_pid)
            if rcw_released.ok is no then
                set rcw_result.warnings to push(rcw_result.warnings, sanitize_display(rcw_released.message))
            end
        end
        give back rcw_result
    end
    to run_command(rc_store_path, rc_arguments, rc_now)
        set rc_parsed to parse_cli_options(rc_arguments)
        if rc_parsed.ok is no then
            give back {ok: no, store: empty_store(), output: "", changed: no, warnings: [], message: rc_parsed.message}
        end
        set rc_path to rc_store_path
        if rc_parsed.options.file is not nothing then
            set rc_path to rc_parsed.options.file
        end
        give back run_command_with_options(rc_path, rc_parsed.args, rc_now, rc_parsed.options)
    end
    to main(mn_arguments)
        set mn_parsed to parse_cli_options(mn_arguments)
        if mn_parsed.ok is no then
            console.error("Error: " + sanitize_display(mn_parsed.message))
            give back nothing
        end
        set mn_store_path to default_store_path()
        if mn_parsed.options.file is not nothing then
            set mn_store_path to mn_parsed.options.file
        end
        set mn_result to run_command_with_options(mn_store_path, mn_parsed.args, time.now().seconds, mn_parsed.options)
        if mn_result.ok is yes then
            if mn_result.output is not "" and mn_parsed.options.quiet is no then
                say sanitize_output(mn_result.output)
            end
            if mn_parsed.options.quiet is no then
                for each mn_warning in mn_result.warnings
                    console.error("Warning: " + sanitize_display(mn_warning))
                end
            end
        else
            console.error("Error: " + sanitize_display(mn_result.message))
            for each mn_warning in mn_result.warnings
                console.error("Warning: " + sanitize_display(mn_warning))
            end
        end
        give back nothing
    end
    export all
end
TodoCli.main(sys.argv())
