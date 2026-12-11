import app_delta_util

module app_delta_diff

    to dd_new_file()
        give back {old_path: "", new_path: "", display: "", diff_header: "", is_git: no, is_binary: no, is_combined: no, binary_message: "", is_rename: no, rename_from: "", rename_to: "", is_new: no, is_deleted: no, old_mode: "", new_mode: "", similarity: "", status: "modified", crlf: no, hunks: [], pending_hunk: nothing, adds: 0, dels: 0, old_max: 0, new_max: 0, language: nothing, meta: []}
    end

    to dd_clean_path(value)
        set cp_raw to app_delta_util.du_text(value)
        set cp_tab to text.index_of(cp_raw, "\t")
        if cp_tab is not nothing then
            set cp_raw to text.slice(cp_raw, 0, cp_tab)
        end
        set cp_raw to text.trim(cp_raw)
        if text.starts_with(cp_raw, "\"") and text.ends_with(cp_raw, "\"") and length(cp_raw) >= 2 then
            set cp_raw to text.slice(cp_raw, 1, length(cp_raw) - 2)
        end
        if cp_raw is "/dev/null" then
            give back ""
        end
        give back cp_raw
    end

    to dd_repo_path(value)
        set rp_path to dd_clean_path(value)
        if text.starts_with(rp_path, "a/") or text.starts_with(rp_path, "b/") then
            give back text.slice(rp_path, 2, length(rp_path) - 2)
        end
        give back rp_path
    end

    to dd_strip_path(value)
        give back dd_repo_path(value)
    end

    to dd_parse_git_paths(line)
        set gp_body to app_delta_util.du_text(line)
        set gp_prefix to "diff --git "
        if text.starts_with(gp_body, gp_prefix) then
            set gp_body to text.slice(gp_body, length(gp_prefix), length(gp_body) - length(gp_prefix))
        else if text.starts_with(gp_body, "diff --cc ") then
            set gp_body to text.slice(gp_body, length("diff --cc "), length(gp_body) - length("diff --cc "))
        else if text.starts_with(gp_body, "diff --combined ") then
            set gp_body to text.slice(gp_body, length("diff --combined "), length(gp_body) - length("diff --combined "))
        end
        if text.starts_with(gp_body, "\"") then
            set gp_rest to text.slice(gp_body, 1, length(gp_body) - 1)
            set gp_quote to text.index_of(gp_rest, "\"")
            if gp_quote is not nothing then
                set gp_old to text.slice(gp_body, 0, gp_quote + 2)
                set gp_new to text.trim(text.slice(gp_body, gp_quote + 2, length(gp_body) - gp_quote - 2))
                give back {old: dd_clean_path(gp_old), new: dd_clean_path(gp_new)}
            end
        end
        set gp_best to nothing
        set gp_best_score to -1
        set gp_scan to 0
        while gp_scan + 3 <= length(gp_body)
            set gp_remain to text.slice(gp_body, gp_scan, length(gp_body) - gp_scan)
            set gp_rel to text.index_of(gp_remain, " b/")
            if gp_rel is nothing then
                set gp_scan to length(gp_body) + 1
            else
                set gp_split to gp_scan + gp_rel
                set gp_old_raw to text.slice(gp_body, 0, gp_split)
                set gp_new_raw to text.slice(gp_body, gp_split + 1, length(gp_body) - gp_split - 1)
                set gp_old to dd_clean_path(gp_old_raw)
                set gp_new to dd_clean_path(gp_new_raw)
                set gp_score to 0
                if text.starts_with(gp_old_raw, "a/") then
                    set gp_score to gp_score + 1
                end
                if text.starts_with(gp_new_raw, "b/") then
                    set gp_score to gp_score + 2
                end
                if dd_repo_path(gp_old) is dd_repo_path(gp_new) then
                    set gp_score to gp_score + 4
                end
                if gp_score > gp_best_score then
                    set gp_best to {old: gp_old, new: gp_new}
                    set gp_best_score to gp_score
                end
                set gp_scan to gp_split + 1
            end
        end
        if gp_best is not nothing then
            give back gp_best
        end
        set gp_space to text.index_of(gp_body, " ")
        if gp_space is not nothing then
            give back {old: dd_clean_path(text.slice(gp_body, 0, gp_space)), new: dd_clean_path(text.slice(gp_body, gp_space + 1, length(gp_body) - gp_space - 1))}
        end
        give back {old: dd_clean_path(gp_body), new: dd_clean_path(gp_body)}
    end

    to dd_parse_range_token(token)
        set rt_token to app_delta_util.du_text(token)
        if rt_token is "" then
            give back {ok: no, start: 0, count: 0}
        end
        set rt_sign to text.slice(rt_token, 0, 1)
        if rt_sign is "-" or rt_sign is "+" then
            set rt_token to text.slice(rt_token, 1, length(rt_token) - 1)
        end
        if rt_token is "" then
            give back {ok: yes, start: 0, count: 0}
        end
        set rt_comma to text.index_of(rt_token, ",")
        if rt_comma is nothing then
            set rt_start to app_delta_util.du_integer(rt_token)
            if rt_start is nothing then
                give back {ok: no, start: 0, count: 0}
            end
            give back {ok: yes, start: rt_start, count: 1}
        end
        set rt_left to text.slice(rt_token, 0, rt_comma)
        set rt_right to text.slice(rt_token, rt_comma + 1, length(rt_token) - rt_comma - 1)
        set rt_start to app_delta_util.du_integer(rt_left)
        set rt_count to app_delta_util.du_integer(rt_right)
        if rt_start is nothing or rt_count is nothing then
            give back {ok: no, start: 0, count: 0}
        end
        if rt_count < 0 then
            set rt_count to 0
        end
        give back {ok: yes, start: rt_start, count: rt_count}
    end

    to dd_empty_hunk(line)
        give back {old_start: 0, old_count: 0, new_start: 0, new_count: 0, old_line: 0, new_line: 0, section: "", header: app_delta_util.du_text(line), lines: [], ok: no, combined: no, prefix_len: 1, parents: []}
    end

    to dd_parse_hunk_header(line)
        set hp_line to app_delta_util.du_text(line)
        set hp_first to text.index_of(hp_line, "@@")
        if hp_first is nothing then
            give back dd_empty_hunk(line)
        end
        set hp_marker_text to "@@"
        set hp_marker to 2
        if text.starts_with(text.slice(hp_line, hp_first, length(hp_line) - hp_first), "@@@") then
            set hp_marker_text to "@@@"
            set hp_marker to 3
        end
        set hp_after_first to text.slice(hp_line, hp_first + hp_marker, length(hp_line) - hp_first - hp_marker)
        set hp_second_rel to text.index_of(hp_after_first, hp_marker_text)
        if hp_second_rel is nothing then
            give back dd_empty_hunk(line)
        end
        set hp_second to hp_first + hp_marker + hp_second_rel
        set hp_inner to text.trim(text.slice(hp_line, hp_first + hp_marker, hp_second - hp_first - hp_marker))
        set hp_old_token to ""
        set hp_new_token to ""
        set hp_parents to []
        for each hp_part in text.split(hp_inner, " ")
            set hp_clean to text.trim(hp_part)
            if text.starts_with(hp_clean, "-") then
                if hp_old_token is "" then
                    set hp_old_token to hp_clean
                end
                set hp_parents to push(hp_parents, dd_parse_range_token(hp_clean))
            else if text.starts_with(hp_clean, "+") then
                set hp_new_token to hp_clean
            end
        end
        set hp_old to dd_parse_range_token(hp_old_token)
        set hp_new to dd_parse_range_token(hp_new_token)
        set hp_section to text.trim(text.slice(hp_line, hp_second + hp_marker, length(hp_line) - hp_second - hp_marker))
        set hp_combined to no
        if hp_marker is 3 then
            set hp_combined to yes
        end
        if length(hp_parents) > 1 then
            set hp_combined to yes
        end
        set hp_prefix_len to 1
        if hp_combined is yes then
            set hp_prefix_len to length(hp_parents)
            if hp_prefix_len < 2 then
                set hp_prefix_len to 2
            end
        end
        give back {old_start: hp_old.start, old_count: hp_old.count, new_start: hp_new.start, new_count: hp_new.count, old_line: hp_old.start, new_line: hp_new.start, section: hp_section, header: hp_line, lines: [], ok: yes, combined: hp_combined, prefix_len: hp_prefix_len, parents: hp_parents}
    end

    to dd_finalize_file(file)
        set ff_file to file
        set ff_old_raw to ff_file.old_path
        set ff_new_raw to ff_file.new_path
        set ff_old to dd_repo_path(ff_old_raw)
        set ff_new to dd_repo_path(ff_new_raw)
        if ff_file.is_rename is yes then
            if ff_file.rename_from is not "" then
                set ff_old to dd_clean_path(ff_file.rename_from)
            end
            if ff_file.rename_to is not "" then
                set ff_new to dd_clean_path(ff_file.rename_to)
            end
        end
        if ff_old is "" and ff_new is not "" then
            set ff_old to ff_new
        end
        if ff_new is "" and ff_old is not "" then
            set ff_new to ff_old
        end
        set ff_file.old_path to ff_old
        set ff_file.new_path to ff_new
        set ff_status to "modified"
        if ff_file.is_new is yes or ff_old_raw is "/dev/null" then
            set ff_status to "added"
        else if ff_file.is_deleted is yes or ff_new_raw is "/dev/null" then
            set ff_status to "deleted"
        end
        if ff_file.is_rename is yes then
            set ff_status to "renamed"
        end
        if ff_file.is_binary is yes and ff_status is "modified" then
            set ff_status to "binary"
        end
        if ff_file.is_combined is yes and ff_status is "modified" then
            set ff_status to "combined"
        end
        set ff_file.status to ff_status
        if ff_status is "renamed" then
            set ff_file.display to ff_old + " -> " + ff_new
        else if ff_status is "added" then
            set ff_file.display to ff_new
        else if ff_status is "deleted" then
            set ff_file.display to ff_old
        else if ff_new is not "" then
            set ff_file.display to ff_new
        else
            set ff_file.display to ff_old
        end
        set ff_language_path to ff_new
        if ff_language_path is "" then
            set ff_language_path to ff_old
        end
        set ff_language to app_delta_util.du_language_for_path(ff_language_path, "")
        set ff_file.language to ff_language
        set ff_adds to 0
        set ff_dels to 0
        set ff_old_max to 0
        set ff_new_max to 0
        for each ff_hunk in ff_file.hunks
            if ff_hunk.old_start + ff_hunk.old_count - 1 > ff_old_max then
                set ff_old_max to ff_hunk.old_start + ff_hunk.old_count - 1
            end
            if ff_hunk.new_start + ff_hunk.new_count - 1 > ff_new_max then
                set ff_new_max to ff_hunk.new_start + ff_hunk.new_count - 1
            end
            for each ff_line in ff_hunk.lines
                if ff_line.kind is "add" then
                    set ff_adds to ff_adds + 1
                else if ff_line.kind is "del" then
                    set ff_dels to ff_dels + 1
                end
                if ff_line.old_num is not nothing then
                    if ff_line.old_num > ff_old_max then
                        set ff_old_max to ff_line.old_num
                    end
                end
                if ff_line.new_num is not nothing then
                    if ff_line.new_num > ff_new_max then
                        set ff_new_max to ff_line.new_num
                    end
                end
            end
        end
        set ff_file.adds to ff_adds
        set ff_file.dels to ff_dels
        set ff_file.old_max to ff_old_max
        set ff_file.new_max to ff_new_max
        set ff_file.pending_hunk to nothing
        give back ff_file
    end

    to dd_header_starts_new_file(file, old_line, new_line)
        if file.is_git is no then
            give back yes
        end
        if length(file.hunks) > 0 then
            give back yes
        end
        set hn_old_text to app_delta_util.du_text(old_line)
        set hn_new_text to app_delta_util.du_text(new_line)
        set hn_old to ""
        set hn_new to ""
        if text.starts_with(hn_old_text, "--- ") then
            set hn_old to dd_repo_path(text.slice(hn_old_text, 4, length(hn_old_text) - 4))
        end
        if text.starts_with(hn_new_text, "+++ ") then
            set hn_new to dd_repo_path(text.slice(hn_new_text, 4, length(hn_new_text) - 4))
        end
        set hn_candidates to []
        set hn_paths to [dd_repo_path(file.old_path), dd_repo_path(file.new_path), dd_clean_path(file.rename_from), dd_clean_path(file.rename_to)]
        for each hn_path in hn_paths
            if hn_path is not "" then
                set hn_candidates to push(hn_candidates, hn_path)
            end
        end
        if app_delta_util.du_contains(hn_candidates, hn_old) or app_delta_util.du_contains(hn_candidates, hn_new) then
            give back no
        end
        give back yes
    end

    to dd_combined_kind(prefix)
        set ck_prefix to app_delta_util.du_text(prefix)
        if text.contains(ck_prefix, "+") then
            give back "add"
        end
        set ck_at to 0
        set ck_hyphens to 0
        while ck_at < length(ck_prefix)
            if text.slice(ck_prefix, ck_at, 1) is "-" then
                set ck_hyphens to ck_hyphens + 1
            end
            set ck_at to ck_at + 1
        end
        if ck_hyphens is length(ck_prefix) then
            give back "del"
        end
        give back "context"
    end

    to dd_parse_diff(content)
        set pd_text to app_delta_util.du_text(content)
        set pd_crlf to text.contains(pd_text, "\r\n")
        set pd_clean to app_delta_util.du_strip_bom(pd_text)
        set pd_has_marker to text.contains(pd_clean, "diff --git ") or text.contains(pd_clean, "diff --cc ") or text.contains(pd_clean, "diff --combined ")
        if pd_has_marker is no then
            set pd_has_marker to text.starts_with(pd_clean, "--- ") or text.starts_with(pd_clean, "@@ ")
            if pd_has_marker is no then
                set pd_has_marker to text.contains(pd_clean, "\n--- ") or text.contains(pd_clean, "\n@@ ")
            end
        end
        if pd_clean is "" then
            give back {ok: no, files: [], crlf: pd_crlf, message: "empty diff input"}
        end
        if pd_has_marker is no then
            give back {ok: no, files: [], crlf: pd_crlf, message: "input does not look like a unified diff"}
        end
        set pd_lines to app_delta_util.du_split_lines(pd_clean)
        set pd_files to []
        set pd_current to nothing
        set pd_pending to nothing
        set pd_old_left to 0
        set pd_new_left to 0
        set pd_index to 0
        while pd_index < length(pd_lines)
            set pd_line to pd_lines[pd_index]
            set pd_next to ""
            if pd_index + 1 < length(pd_lines) then
                set pd_next to pd_lines[pd_index + 1]
            end
            set pd_in_hunk to no
            if pd_pending is not nothing then
                if pd_old_left > 0 or pd_new_left > 0 then
                    set pd_in_hunk to yes
                end
            end
            if text.starts_with(pd_line, "diff --git ") or text.starts_with(pd_line, "diff --cc ") or text.starts_with(pd_line, "diff --combined ") then
                if pd_current is not nothing then
                    if pd_pending is not nothing then
                        set pd_current.hunks to push(pd_current.hunks, pd_pending)
                        set pd_pending to nothing
                    end
                    append("pd_files", dd_finalize_file(pd_current))
                end
                set pd_current to dd_new_file()
                set pd_current.is_git to yes
                if text.starts_with(pd_line, "diff --cc ") or text.starts_with(pd_line, "diff --combined ") then
                    set pd_current.is_combined to yes
                end
                set pd_current.diff_header to pd_line
                set pd_paths to dd_parse_git_paths(pd_line)
                set pd_current.old_path to pd_paths.old
                set pd_current.new_path to pd_paths.new
                set pd_current.crlf to pd_crlf
                set pd_old_left to 0
                set pd_new_left to 0
            else if pd_current is nothing then
                if text.starts_with(pd_line, "--- ") and text.starts_with(pd_next, "+++ ") then
                    set pd_current to dd_new_file()
                    set pd_current.crlf to pd_crlf
                end
            else if text.starts_with(pd_line, "--- ") and text.starts_with(pd_next, "+++ ") and pd_current.old_path is not "" and pd_in_hunk is no and dd_header_starts_new_file(pd_current, pd_line, pd_next) is yes then
                if pd_pending is not nothing then
                    set pd_current.hunks to push(pd_current.hunks, pd_pending)
                    set pd_pending to nothing
                end
                append("pd_files", dd_finalize_file(pd_current))
                set pd_current to dd_new_file()
                set pd_current.crlf to pd_crlf
                set pd_old_left to 0
                set pd_new_left to 0
            end
            if pd_current is not nothing then
                if text.starts_with(pd_line, "diff --git ") or text.starts_with(pd_line, "diff --cc ") or text.starts_with(pd_line, "diff --combined ") then
                else if text.starts_with(pd_line, "--- ") and pd_in_hunk is no then
                    set pd_current.old_path to text.slice(pd_line, 4, length(pd_line) - 4)
                else if text.starts_with(pd_line, "+++ ") and pd_in_hunk is no then
                    set pd_current.new_path to text.slice(pd_line, 4, length(pd_line) - 4)
                else if text.starts_with(pd_line, "new file mode ") then
                    set pd_current.is_new to yes
                    set pd_current.old_path to "/dev/null"
                    set pd_current.new_mode to text.slice(pd_line, 14, length(pd_line) - 14)
                else if text.starts_with(pd_line, "deleted file mode ") then
                    set pd_current.is_deleted to yes
                    set pd_current.new_path to "/dev/null"
                    set pd_current.old_mode to text.slice(pd_line, 18, length(pd_line) - 18)
                else if text.starts_with(pd_line, "old mode ") then
                    set pd_current.old_mode to text.slice(pd_line, 9, length(pd_line) - 9)
                else if text.starts_with(pd_line, "new mode ") then
                    set pd_current.new_mode to text.slice(pd_line, 9, length(pd_line) - 9)
                else if text.starts_with(pd_line, "similarity index ") then
                    set pd_current.similarity to text.slice(pd_line, 17, length(pd_line) - 17)
                else if text.starts_with(pd_line, "rename from ") then
                    set pd_current.is_rename to yes
                    set pd_current.rename_from to dd_clean_path(text.slice(pd_line, 12, length(pd_line) - 12))
                else if text.starts_with(pd_line, "rename to ") then
                    set pd_current.is_rename to yes
                    set pd_current.rename_to to dd_clean_path(text.slice(pd_line, 10, length(pd_line) - 10))
                else if text.starts_with(pd_line, "copy from ") then
                    set pd_current.is_rename to yes
                    set pd_current.rename_from to dd_clean_path(text.slice(pd_line, 10, length(pd_line) - 10))
                else if text.starts_with(pd_line, "copy to ") then
                    set pd_current.is_rename to yes
                    set pd_current.rename_to to dd_clean_path(text.slice(pd_line, 8, length(pd_line) - 8))
                else if text.starts_with(pd_line, "Binary files ") then
                    set pd_current.is_binary to yes
                    set pd_current.binary_message to pd_line
                else if text.starts_with(pd_line, "GIT binary patch") then
                    set pd_current.is_binary to yes
                    set pd_current.binary_message to "GIT binary patch"
                else if text.starts_with(pd_line, "@@") then
                    if pd_pending is not nothing then
                        set pd_current.hunks to push(pd_current.hunks, pd_pending)
                    end
                    set pd_pending to dd_parse_hunk_header(pd_line)
                    set pd_old_left to pd_pending.old_count
                    set pd_new_left to pd_pending.new_count
                else if pd_pending is not nothing and (text.starts_with(pd_line, " ") or text.starts_with(pd_line, "+") or text.starts_with(pd_line, "-") or text.starts_with(pd_line, "\\")) then
                    if text.starts_with(pd_line, "\\") then
                        set pd_pending.lines to push(pd_pending.lines, {kind: "no_newline", sign: "\\", text: pd_line, old_num: nothing, new_num: nothing})
                    else
                        set pd_prefix_len to 1
                        if pd_pending.combined is yes then
                            set pd_prefix_len to pd_pending.prefix_len
                        end
                        if length(pd_line) < pd_prefix_len then
                            set pd_prefix_len to 1
                        end
                        set pd_mark to text.slice(pd_line, 0, pd_prefix_len)
                        set pd_body to text.slice(pd_line, pd_prefix_len, length(pd_line) - pd_prefix_len)
                        if pd_pending.combined is yes then
                            set pd_kind to dd_combined_kind(pd_mark)
                            if pd_kind is "add" then
                                set pd_pending.lines to push(pd_pending.lines, {kind: "add", sign: pd_mark, text: pd_body, old_num: nothing, new_num: pd_pending.new_line})
                                set pd_pending.new_line to pd_pending.new_line + 1
                                if pd_new_left > 0 then
                                    set pd_new_left to pd_new_left - 1
                                end
                            else if pd_kind is "del" then
                                set pd_pending.lines to push(pd_pending.lines, {kind: "del", sign: pd_mark, text: pd_body, old_num: pd_pending.old_line, new_num: nothing})
                                set pd_pending.old_line to pd_pending.old_line + 1
                                if pd_old_left > 0 then
                                    set pd_old_left to pd_old_left - 1
                                end
                            else
                                set pd_pending.lines to push(pd_pending.lines, {kind: "context", sign: pd_mark, text: pd_body, old_num: pd_pending.old_line, new_num: pd_pending.new_line})
                                set pd_pending.old_line to pd_pending.old_line + 1
                                set pd_pending.new_line to pd_pending.new_line + 1
                                if pd_old_left > 0 then
                                    set pd_old_left to pd_old_left - 1
                                end
                                if pd_new_left > 0 then
                                    set pd_new_left to pd_new_left - 1
                                end
                            end
                        else if pd_mark is " " then
                            set pd_pending.lines to push(pd_pending.lines, {kind: "context", sign: " ", text: pd_body, old_num: pd_pending.old_line, new_num: pd_pending.new_line})
                            set pd_pending.old_line to pd_pending.old_line + 1
                            set pd_pending.new_line to pd_pending.new_line + 1
                            if pd_old_left > 0 then
                                set pd_old_left to pd_old_left - 1
                            end
                            if pd_new_left > 0 then
                                set pd_new_left to pd_new_left - 1
                            end
                        else if pd_mark is "-" then
                            set pd_pending.lines to push(pd_pending.lines, {kind: "del", sign: "-", text: pd_body, old_num: pd_pending.old_line, new_num: nothing})
                            set pd_pending.old_line to pd_pending.old_line + 1
                            if pd_old_left > 0 then
                                set pd_old_left to pd_old_left - 1
                            end
                        else
                            set pd_pending.lines to push(pd_pending.lines, {kind: "add", sign: "+", text: pd_body, old_num: nothing, new_num: pd_pending.new_line})
                            set pd_pending.new_line to pd_pending.new_line + 1
                            if pd_new_left > 0 then
                                set pd_new_left to pd_new_left - 1
                            end
                        end
                    end
                else if text.trim(pd_line) is not "" then
                    set pd_current.meta to push(pd_current.meta, pd_line)
                end
            end
            set pd_index to pd_index + 1
        end
        if pd_current is not nothing then
            if pd_pending is not nothing then
                set pd_current.hunks to push(pd_current.hunks, pd_pending)
                set pd_pending to nothing
            end
            append("pd_files", dd_finalize_file(pd_current))
        end
        if length(pd_files) is 0 then
            give back {ok: no, files: [], crlf: pd_crlf, message: "no file sections found in diff"}
        end
        give back {ok: yes, files: pd_files, crlf: pd_crlf, message: ""}
    end

    to dd_word_spans(old_text, new_text)
        set ws_old to app_delta_util.du_text(old_text)
        set ws_new to app_delta_util.du_text(new_text)
        set ws_old_len to length(ws_old)
        set ws_new_len to length(ws_new)
        set ws_limit to app_delta_util.du_min(ws_old_len, ws_new_len)
        set ws_prefix to 0
        while ws_prefix < ws_limit
            if text.slice(ws_old, ws_prefix, 1) is not text.slice(ws_new, ws_prefix, 1) then
                break
            end
            set ws_prefix to ws_prefix + 1
        end
        set ws_suffix to 0
        while ws_suffix < ws_limit - ws_prefix
            set ws_old_char to text.slice(ws_old, ws_old_len - ws_suffix - 1, 1)
            set ws_new_char to text.slice(ws_new, ws_new_len - ws_suffix - 1, 1)
            if ws_old_char is not ws_new_char then
                break
            end
            set ws_suffix to ws_suffix + 1
        end
        set ws_old_finish to ws_old_len - ws_suffix
        set ws_new_finish to ws_new_len - ws_suffix
        if ws_old_finish <= ws_prefix and ws_new_finish <= ws_prefix then
            give back nothing
        end
        give back {old: {start: ws_prefix, finish: ws_old_finish}, new: {start: ws_prefix, finish: ws_new_finish}}
    end

    to dd_first_file_with_hunks(files, start)
        set fh_at to start
        if fh_at < 0 then
            set fh_at to 0
        end
        while fh_at < length(files)
            if length(files[fh_at].hunks) > 0 then
                give back fh_at
            end
            set fh_at to fh_at + 1
        end
        give back nothing
    end

    to dd_last_file_with_hunks(files, start)
        set lh_at to start
        if lh_at >= length(files) then
            set lh_at to length(files) - 1
        end
        while lh_at >= 0
            if length(files[lh_at].hunks) > 0 then
                give back lh_at
            end
            set lh_at to lh_at - 1
        end
        give back nothing
    end

    to dd_first_position(files)
        set fp_file to dd_first_file_with_hunks(files, 0)
        if fp_file is nothing then
            give back {file: 0, hunk: 0, quit: no, status: "empty", message: "no hunks"}
        end
        set fp_crlf to no
        for each fp_item in files
            if fp_item.crlf is yes then
                set fp_crlf to yes
            end
        end
        give back {file: fp_file, hunk: 0, quit: no, status: "ok", message: "", crlf: fp_crlf}
    end

    to dd_last_position(files)
        set lp_file to dd_last_file_with_hunks(files, length(files) - 1)
        if lp_file is nothing then
            give back {file: 0, hunk: 0, quit: no, status: "empty", message: "no hunks"}
        end
        give back {file: lp_file, hunk: length(files[lp_file].hunks) - 1, quit: no, status: "ok", message: ""}
    end

    to dd_next_hunk(state, files)
        set nh_file to state.file
        if nh_file < 0 then
            set nh_file to 0
        end
        if nh_file < length(files) then
            if state.hunk + 1 < length(files[nh_file].hunks) then
                give back {file: nh_file, hunk: state.hunk + 1, quit: no, status: "ok", message: ""}
            end
        end
        set nh_scan to nh_file + 1
        while nh_scan < length(files)
            if length(files[nh_scan].hunks) > 0 then
                give back {file: nh_scan, hunk: 0, quit: no, status: "ok", message: ""}
            end
            set nh_scan to nh_scan + 1
        end
        set nh_last to dd_last_position(files)
        set nh_last.quit to no
        set nh_last.status to "end"
        set nh_last.message to "end of diff"
        give back nh_last
    end

    to dd_prev_hunk(state, files)
        set ph_file to state.file
        if ph_file >= length(files) then
            set ph_file to length(files) - 1
        end
        if ph_file >= 0 then
            if state.hunk > 0 then
                give back {file: ph_file, hunk: state.hunk - 1, quit: no, status: "ok", message: ""}
            end
        end
        set ph_scan to ph_file - 1
        while ph_scan >= 0
            if length(files[ph_scan].hunks) > 0 then
                give back {file: ph_scan, hunk: length(files[ph_scan].hunks) - 1, quit: no, status: "ok", message: ""}
            end
            set ph_scan to ph_scan - 1
        end
        set ph_first to dd_first_position(files)
        set ph_first.quit to no
        set ph_first.status to "start"
        set ph_first.message to "start of diff"
        give back ph_first
    end

    to dd_next_file(state, files)
        set nf_scan to state.file + 1
        if nf_scan < 0 then
            set nf_scan to 0
        end
        while nf_scan < length(files)
            if length(files[nf_scan].hunks) > 0 then
                give back {file: nf_scan, hunk: 0, quit: no, status: "ok", message: ""}
            end
            set nf_scan to nf_scan + 1
        end
        set nf_last to dd_last_position(files)
        set nf_last.quit to no
        set nf_last.status to "end"
        set nf_last.message to "last file"
        give back nf_last
    end

    to dd_prev_file(state, files)
        set pf_scan to state.file - 1
        if pf_scan >= length(files) then
            set pf_scan to length(files) - 1
        end
        while pf_scan >= 0
            if length(files[pf_scan].hunks) > 0 then
                give back {file: pf_scan, hunk: 0, quit: no, status: "ok", message: ""}
            end
            set pf_scan to pf_scan - 1
        end
        set pf_first to dd_first_position(files)
        set pf_first.quit to no
        set pf_first.status to "start"
        set pf_first.message to "first file"
        give back pf_first
    end

    to dd_apply_key(state, key, files)
        set ak_key to app_delta_util.du_text(key)
        if ak_key is "q" or ak_key is "Q" or ak_key is "" then
            give back {state: {file: state.file, hunk: state.hunk, quit: yes, status: "quit", message: "quit"}, status: "quit", message: "quit"}
        end
        if ak_key is "j" or ak_key is "n" or ak_key is "]" or ak_key is "}" or ak_key is "\n" then
            set ak_next to dd_next_hunk(state, files)
            give back {state: ak_next, status: ak_next.status, message: ak_next.message}
        end
        if ak_key is "k" or ak_key is "p" or ak_key is "[" or ak_key is "{" then
            set ak_prev to dd_prev_hunk(state, files)
            give back {state: ak_prev, status: ak_prev.status, message: ak_prev.message}
        end
        if ak_key is "f" or ak_key is "F" then
            set ak_file to dd_next_file(state, files)
            give back {state: ak_file, status: ak_file.status, message: ak_file.message}
        end
        if ak_key is "b" or ak_key is "B" then
            set ak_back to dd_prev_file(state, files)
            give back {state: ak_back, status: ak_back.status, message: ak_back.message}
        end
        if ak_key is "g" then
            set ak_start to dd_first_position(files)
            give back {state: ak_start, status: ak_start.status, message: ak_start.message}
        end
        if ak_key is "G" then
            set ak_end to dd_last_position(files)
            give back {state: ak_end, status: ak_end.status, message: ak_end.message}
        end
        if ak_key is "?" or ak_key is "h" then
            give back {state: {file: state.file, hunk: state.hunk, quit: no, status: "help", message: "keys: j/k hunk, f/b file, g/G ends, space page, q quit"}, status: "help", message: "keys: j/k hunk, f/b file, g/G ends, space page, q quit"}
        end
        give back {state: {file: state.file, hunk: state.hunk, quit: no, status: "unknown", message: "unknown key"}, status: "unknown", message: "unknown key"}
    end

    to dd_position_label(state, files)
        set pl_file_total to 0
        for each pl_item in files
            if length(pl_item.hunks) > 0 then
                set pl_file_total to pl_file_total + 1
            end
        end
        set pl_file_number to 0
        set pl_scan to 0
        while pl_scan <= state.file and pl_scan < length(files)
            if length(files[pl_scan].hunks) > 0 then
                set pl_file_number to pl_file_number + 1
            end
            set pl_scan to pl_scan + 1
        end
        set pl_hunk_total to 0
        set pl_hunk_number to 0
        if state.file < length(files) then
            set pl_hunk_total to length(files[state.file].hunks)
            set pl_hunk_number to state.hunk + 1
        end
        give back "file " + to_text(pl_file_number) + "/" + to_text(pl_file_total) + " hunk " + to_text(pl_hunk_number) + "/" + to_text(pl_hunk_total)
    end

    to dd_count_hunks(files)
        set ch_total to 0
        for each ch_file in files
            set ch_total to ch_total + length(ch_file.hunks)
        end
        give back ch_total
    end

    to dd_count_adds(files)
        set ca_total to 0
        for each ca_file in files
            set ca_total to ca_total + ca_file.adds
        end
        give back ca_total
    end

    to dd_count_dels(files)
        set cd_total to 0
        for each cd_file in files
            set cd_total to cd_total + cd_file.dels
        end
        give back cd_total
    end

    export all
end
