// app-lazygit core: a pure-Redblue terminal Git client with a staging area,
// a content-addressed commit store, an ASCII commit graph, and an interactive
// rebase planner/executor.
//
// Redblue text and files are UTF-8 only and the language exposes no SHA-1,
// zlib, or directory-creation API, so app-lazygit uses SHA-256 object ids and
// a flat path-indexed tree format. It is a self-contained rewrite rather than a
// byte-compatible Git implementation. The core limitations are recorded in
// docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md as LAZYGIT-001 .. LAZYGIT-004.
module LazyGit

    constant APP_NAME to "app-lazygit"
    constant APP_VERSION to "0.1.0"
    constant DEFAULT_HEAD to "refs/heads/main"
    constant DEFAULT_PAGE_SIZE to 12
    constant DEFAULT_WIDTH to 100
    constant DEFAULT_AUTHOR to "Redblue <redblue@example.invalid>"

    constant OBJ_BLOB to "blob"
    constant OBJ_TREE to "tree"
    constant OBJ_COMMIT to "commit"

    constant MODE_FILE to "100644"
    constant MODE_EXEC to "100755"
    constant MODES to [MODE_FILE, MODE_EXEC]

    constant APP_METADATA_NAMES to [".app-lazygit-objects", ".app-lazygit-refs", ".app-lazygit-head", ".app-lazygit-index", ".app-lazygit-rebase"]

    constant BACKUP_SUFFIX to ".bak"
    constant LOCK_STALE_AGE to 300
    constant QUARANTINE_MARKER to ".corrupt."

    constant PANELS to ["status", "commits", "branches", "rebase"]
    constant REBASE_ACTIONS to ["pick", "reword", "edit", "squash", "fixup", "drop"]

    // ---- small helpers ------------------------------------------------------

    to text_value(text_value__value)
        if text_value__value is nothing then
            give back ""
        end
        give back to_text(text_value__value)
    end

    to is_not_blank(is_not_blank__value)
        if not is_text(is_not_blank__value) then
            give back no
        end
        give back trim(is_not_blank__value) is not ""
    end

    to is_blank_text(is_blank_text__value)
        if not is_text(is_blank_text__value) then
            give back yes
        end
        give back trim(is_blank_text__value) is ""
    end

    to first_line(first_line__value)
        if not is_text(first_line__value) then
            give back ""
        end
        set first_line__idx to text.index_of(first_line__value, "\n")
        if first_line__idx is nothing then
            give back trim(first_line__value)
        end
        give back trim(text.slice(first_line__value, 0, first_line__idx))
    end

    to after_first_space(after_first_space__value)
        set after_first_space__idx to text.index_of(after_first_space__value, " ")
        if after_first_space__idx is nothing then
            give back ""
        end
        give back trim(text.slice(after_first_space__value, after_first_space__idx + 1, length(after_first_space__value) - after_first_space__idx - 1))
    end

    to words(words__value)
        set words__parts to text.split(trim(words__value), " ")
        set words__out to []
        for each words__part in words__parts
            if words__part is not "" then
                set words__out to push(words__out, words__part)
            end
        end
        give back words__out
    end

    to slice_safe(slice_safe__value, slice_safe__start, slice_safe__count)
        if not is_text(slice_safe__value) then
            give back ""
        end
        set slice_safe__origin to slice_safe__start
        if slice_safe__origin < 0 then
            set slice_safe__origin to 0
        end
        if slice_safe__origin > length(slice_safe__value) then
            set slice_safe__origin to length(slice_safe__value)
        end
        set slice_safe__size to slice_safe__count
        if slice_safe__size < 0 then
            set slice_safe__size to 0
        end
        set slice_safe__finish to slice_safe__origin + slice_safe__size
        if slice_safe__finish > length(slice_safe__value) then
            set slice_safe__finish to length(slice_safe__value)
        end
        give back text.slice(slice_safe__value, slice_safe__origin, slice_safe__finish - slice_safe__origin)
    end

    to clamp(clamp__value, clamp__low, clamp__high)
        if clamp__value < clamp__low then
            give back clamp__low
        end
        if clamp__value > clamp__high then
            give back clamp__high
        end
        give back clamp__value
    end

    to sort_ascending(sort_ascending__values)
        give back sort(sort_ascending__values)
    end

    to join_path(join_path__left, join_path__right)
        if join_path__left is "" then
            give back join_path__right
        end
        if ends_with(join_path__left, "/") then
            give back join_path__left + join_path__right
        end
        give back join_path__left + "/" + join_path__right
    end

    to path_parent(path_parent__value)
        if not is_text(path_parent__value) then
            give back ""
        end
        set path_parent__parts to text.split(path_parent__value, "/")
        if length(path_parent__parts) <= 1 then
            give back ""
        end
        give back join(take(path_parent__parts, length(path_parent__parts) - 1), "/")
    end

    to path_name(path_name__value)
        if not is_text(path_name__value) then
            give back ""
        end
        set path_name__parts to text.split(path_name__value, "/")
        if length(path_name__parts) is 0 then
            give back ""
        end
        give back path_name__parts[length(path_name__parts) - 1]
    end

    to is_directory(is_directory__candidate)
        if not is_text(is_directory__candidate) then
            give back no
        end
        if not files.exists(is_directory__candidate) then
            give back no
        end
        try
            path.list(is_directory__candidate)
            give back yes
        catch error
            give back no
        end
    end

    to current_pid(current_pid__root)
        set current_pid__text to ""
        try
            set current_pid__text to files.read(current_pid__root + "/self/stat")
        catch error of Error current_pid__problem
            give back 0
        end
        set current_pid__space to text.index_of(current_pid__text, " ")
        if current_pid__space is nothing then
            give back 0
        end
        set current_pid__value to 0
        try
            set current_pid__value to to_number(text.slice(current_pid__text, 0, current_pid__space))
        catch error of Error current_pid__error
            give back 0
        end
        if floor(current_pid__value) is not current_pid__value then
            give back 0
        end
        if current_pid__value <= 0 then
            give back 0
        end
        give back current_pid__value
    end

    // A lock is reclaimable when its owner is gone even if the timestamp is
    // still young, for example after a crash or SIGKILL. When the process table
    // is unavailable we fall back to the age-based check only.
    to process_alive(process_alive__pid, process_alive__root)
        if not is_number(process_alive__pid) then
            give back yes
        end
        set process_alive__value to floor(process_alive__pid)
        if process_alive__value <= 0 then
            give back yes
        end
        if current_pid(process_alive__root) <= 0 then
            give back yes
        end
        give back files.exists(process_alive__root + "/" + to_text(process_alive__value))
    end

    to unique_temp_path(unique_temp_path__base, unique_temp_path__tag)
        if not is_text(unique_temp_path__base) or trim(unique_temp_path__base) is "" then
            give back ""
        end
        set unique_temp_path__now to time.now()
        set unique_temp_path__pid to current_pid("/proc")
        set unique_temp_path__seed to to_text(unique_temp_path__pid) + "." + to_text(unique_temp_path__now.seconds) + "." + to_text(unique_temp_path__now.nanoseconds)
        set unique_temp_path__counter to 0
        set unique_temp_path__candidate to unique_temp_path__base + "." + to_text(unique_temp_path__tag) + "." + unique_temp_path__seed
        while files.exists(unique_temp_path__candidate) and unique_temp_path__counter < 100
            set unique_temp_path__counter to unique_temp_path__counter + 1
            set unique_temp_path__candidate to unique_temp_path__base + "." + to_text(unique_temp_path__tag) + "." + unique_temp_path__seed + "." + to_text(unique_temp_path__counter)
        end
        if files.exists(unique_temp_path__candidate) then
            give back ""
        end
        give back unique_temp_path__candidate
    end

    to remove_if_exists(remove_if_exists__path)
        if not files.exists(remove_if_exists__path) then
            give back no
        end
        try
            files.delete(remove_if_exists__path)
            give back yes
        catch error of Error remove_if_exists__problem
            give back no
        end
    end

    to has_control_char(has_control_char__value)
        if not is_text(has_control_char__value) then
            give back no
        end
        for each has_control_char__byte in bytes_from_text(has_control_char__value)
            if has_control_char__byte < 32 or has_control_char__byte is 127 then
                give back yes
            end
        end
        give back no
    end

    to fit(fit__value, fit__width)
        if not is_text(fit__value) then
            set fit__value to text_value(fit__value)
        end
        if length(fit__value) >= fit__width then
            give back text.slice(fit__value, 0, fit__width)
        end
        set fit__out to fit__value
        while length(fit__out) < fit__width
            set fit__out to fit__out + " "
        end
        give back fit__out
    end

    to fit_right(fit_right__value, fit_right__width)
        if not is_text(fit_right__value) then
            set fit_right__value to text_value(fit_right__value)
        end
        if length(fit_right__value) >= fit_right__width then
            give back text.slice(fit_right__value, length(fit_right__value) - fit_right__width, fit_right__width)
        end
        set fit_right__out to fit_right__value
        while length(fit_right__out) < fit_right__width
            set fit_right__out to " " + fit_right__out
        end
        give back fit_right__out
    end

    to short_id(short_id__value)
        if not is_text(short_id__value) then
            give back ""
        end
        if length(short_id__value) <= 7 then
            give back short_id__value
        end
        give back text.slice(short_id__value, 0, 7)
    end

    // ---- simple key/value maps ---------------------------------------------

    to map_get(map_get__mapping, map_get__key)
        for each map_get__item in map_get__mapping
            if map_get__item.key is map_get__key then
                give back map_get__item.value
            end
        end
        give back nothing
    end

    to map_has(map_has__mapping, map_has__key)
        for each map_has__item in map_has__mapping
            if map_has__item.key is map_has__key then
                give back yes
            end
        end
        give back no
    end

    to map_put(map_put__mapping, map_put__key, map_put__value)
        set map_put__out to []
        set map_put__found to no
        for each map_put__item in map_put__mapping
            if map_put__item.key is map_put__key then
                set map_put__out to push(map_put__out, {key: map_put__key, value: map_put__value})
                set map_put__found to yes
            else
                set map_put__out to push(map_put__out, map_put__item)
            end
        end
        if map_put__found is no then
            set map_put__out to push(map_put__out, {key: map_put__key, value: map_put__value})
        end
        give back map_put__out
    end

    // ---- repository paths ---------------------------------------------------

    to store_paths(store_paths__root)
        set store_paths__base to store_paths__root
        if is_directory(store_paths__root) then
            set store_paths__base to join_path(store_paths__root, ".app-lazygit")
        else
            set store_paths__base to store_paths__root + ".app-lazygit"
        end
        give back {root: store_paths__root, base: store_paths__base, objects_path: store_paths__base + "-objects", refs_path: store_paths__base + "-refs", head_path: store_paths__base + "-head", index_path: store_paths__base + "-index", rebase_path: store_paths__base + "-rebase", lock_path: store_paths__base + "-lock"}
    end

    to inactive_rebase()
        give back {active: no, ref: "", original_head: nothing, base: "", head: nothing, paused: no, step: 0, mapping: [], todo: [], message: ""}
    end

    to new_repo(new_repo__root)
        give back {root: new_repo__root, paths: store_paths(new_repo__root), objects: [], refs: [], head: DEFAULT_HEAD, index: [], worktree: [], rebase: inactive_rebase()}
    end

    // ---- identity -----------------------------------------------------------

    to normalize_author(normalize_author__author, normalize_author__timestamp)
        set normalize_author__name to "Redblue"
        set normalize_author__email to "redblue@example.invalid"
        set normalize_author__when to 0
        if is_number(normalize_author__timestamp) then
            set normalize_author__when to floor(normalize_author__timestamp)
        end
        if is_text(normalize_author__author) then
            set normalize_author__clean to trim(normalize_author__author)
            if normalize_author__clean is not "" then
                set normalize_author__open to text.index_of(normalize_author__clean, "<")
                set normalize_author__close to text.index_of(normalize_author__clean, ">")
                set normalize_author__name to normalize_author__clean
                if normalize_author__open is not nothing then
                    if normalize_author__close is not nothing then
                        if normalize_author__open < normalize_author__close then
                            set normalize_author__name to trim(text.slice(normalize_author__clean, 0, normalize_author__open))
                            set normalize_author__email to trim(text.slice(normalize_author__clean, normalize_author__open + 1, normalize_author__close - normalize_author__open - 1))
                        end
                    end
                end
            end
        else if is_record(normalize_author__author) then
            if is_text(normalize_author__author.name) then
                set normalize_author__name to normalize_author__author.name
            end
            if is_text(normalize_author__author.email) then
                set normalize_author__email to normalize_author__author.email
            end
            if is_number(normalize_author__author.time) then
                set normalize_author__when to floor(normalize_author__author.time)
            end
        end
        give back {name: normalize_author__name, email: normalize_author__email, time: normalize_author__when}
    end

    to format_identity(format_identity__identity)
        if not is_record(format_identity__identity) then
            give back "Redblue <redblue@example.invalid> 0 +0000"
        end
        set format_identity__name to "Redblue"
        set format_identity__email to "redblue@example.invalid"
        set format_identity__when to 0
        if is_text(format_identity__identity.name) then
            set format_identity__name to format_identity__identity.name
        end
        if is_text(format_identity__identity.email) then
            set format_identity__email to format_identity__identity.email
        end
        if is_number(format_identity__identity.time) then
            set format_identity__when to floor(format_identity__identity.time)
        end
        give back format_identity__name + " <" + format_identity__email + "> " + to_text(format_identity__when) + " +0000"
    end

    // ---- object serialization ----------------------------------------------

    to tree_body(tree_body__entries)
        set tree_body__out to ""
        for each tree_body__entry in sort(tree_body__entries, "path")
            set tree_body__out to tree_body__out + tree_body__entry.mode + " " + tree_body__entry.path + " " + tree_body__entry.id + "\n"
        end
        give back tree_body__out
    end

    to commit_body(commit_body__commit)
        set commit_body__out to "tree " + commit_body__commit.tree + "\n"
        for each commit_body__parent in commit_body__commit.parents
            set commit_body__out to commit_body__out + "parent " + commit_body__parent + "\n"
        end
        set commit_body__out to commit_body__out + "author " + format_identity(commit_body__commit.author) + "\n"
        set commit_body__out to commit_body__out + "committer " + format_identity(commit_body__commit.committer) + "\n\n"
        give back commit_body__out + commit_body__commit.message
    end

    to object_body(object_body__obj)
        if not is_record(object_body__obj) then
            give back ""
        end
        if object_body__obj.type is OBJ_BLOB then
            give back object_body__obj.content
        end
        if object_body__obj.type is OBJ_TREE then
            give back tree_body(object_body__obj.entries)
        end
        if object_body__obj.type is OBJ_COMMIT then
            give back commit_body(object_body__obj)
        end
        give back ""
    end

    to object_payload(object_payload__obj)
        set object_payload__body to object_body(object_payload__obj)
        give back object_payload__obj.type + " " + to_text(length(bytes_from_text(object_payload__body))) + "\n" + object_payload__body
    end

    to object_id(object_id__obj)
        give back hash_sha256(object_payload(object_id__obj))
    end

    to mode_valid(mode_valid__mode)
        if not is_text(mode_valid__mode) then
            give back no
        end
        give back mode_valid__mode is in MODES
    end

    // Reject absolute paths, empty segments, dot segments, and backslashes so a
    // repository path can never escape the work tree when it is joined to root.
    to safe_repo_path(safe_repo_path__value)
        if not is_text(safe_repo_path__value) then
            give back {ok: no, path: "", message: "Path must be text."}
        end
        set safe_repo_path__clean to trim(safe_repo_path__value)
        if safe_repo_path__clean is "" then
            give back {ok: no, path: "", message: "Path must not be empty."}
        end
        if has_control_char(safe_repo_path__clean) then
            give back {ok: no, path: safe_repo_path__clean, message: "Path must not contain control characters: " + safe_repo_path__clean}
        end
        if starts_with(safe_repo_path__clean, "/") or ends_with(safe_repo_path__clean, "/") then
            give back {ok: no, path: safe_repo_path__clean, message: "Path must be relative and file-like: " + safe_repo_path__clean}
        end
        if contains(safe_repo_path__clean, "\\") then
            give back {ok: no, path: safe_repo_path__clean, message: "Path must use forward slashes: " + safe_repo_path__clean}
        end
        for each safe_repo_path__part in text.split(safe_repo_path__clean, "/")
            if safe_repo_path__part is "" then
                give back {ok: no, path: safe_repo_path__clean, message: "Path must not contain empty segments: " + safe_repo_path__clean}
            end
            if safe_repo_path__part is "." or safe_repo_path__part is ".." then
                give back {ok: no, path: safe_repo_path__clean, message: "Path must not contain dot segments: " + safe_repo_path__clean}
            end
        end
        give back {ok: yes, path: safe_repo_path__clean, message: ""}
    end

    to tree_entry_valid(tree_entry_valid__entry)
        if not is_record(tree_entry_valid__entry) then
            give back {ok: no, message: "Tree entry must be an object."}
        end
        set tree_entry_valid__path to safe_repo_path(tree_entry_valid__entry.path)
        if tree_entry_valid__path.ok is no then
            give back {ok: no, message: tree_entry_valid__path.message}
        end
        if is_blank_text(tree_entry_valid__entry.id) then
            give back {ok: no, message: "Tree entry needs an object id: " + tree_entry_valid__entry.path}
        end
        if is_blank_text(tree_entry_valid__entry.mode) then
            give back {ok: no, message: "Tree entry needs a mode: " + tree_entry_valid__entry.path}
        end
        if not mode_valid(tree_entry_valid__entry.mode) then
            give back {ok: no, message: "Tree entry has an unsupported mode: " + tree_entry_valid__entry.mode}
        end
        give back {ok: yes, message: ""}
    end

    to object_valid(object_valid__obj)
        if not is_record(object_valid__obj) then
            give back {ok: no, message: "Object must be an object."}
        end
        if not is_text(object_valid__obj.type) then
            give back {ok: no, message: "Object has no type."}
        end
        if object_valid__obj.type is OBJ_BLOB then
            if not is_text(object_valid__obj.content) then
                give back {ok: no, message: "Blob content must be text."}
            end
            give back {ok: yes, message: ""}
        end
        if object_valid__obj.type is OBJ_TREE then
            if not is_list(object_valid__obj.entries) then
                give back {ok: no, message: "Tree entries must be a list."}
            end
            set object_valid__seen to []
            for each object_valid__entry in object_valid__obj.entries
                set object_valid__checked to tree_entry_valid(object_valid__entry)
                if object_valid__checked.ok is no then
                    give back object_valid__checked
                end
                if object_valid__entry.path is in object_valid__seen then
                    give back {ok: no, message: "Tree has a duplicate path: " + object_valid__entry.path}
                end
                set object_valid__seen to push(object_valid__seen, object_valid__entry.path)
            end
            give back {ok: yes, message: ""}
        end
        if object_valid__obj.type is OBJ_COMMIT then
            if is_blank_text(object_valid__obj.tree) then
                give back {ok: no, message: "Commit has no tree."}
            end
            if not is_list(object_valid__obj.parents) then
                give back {ok: no, message: "Commit parents must be a list."}
            end
            for each object_valid__parent in object_valid__obj.parents
                if is_blank_text(object_valid__parent) then
                    give back {ok: no, message: "Commit parent must be a non-empty id."}
                end
            end
            if not is_record(object_valid__obj.author) then
                give back {ok: no, message: "Commit has no author."}
            end
            if not is_record(object_valid__obj.committer) then
                give back {ok: no, message: "Commit has no committer."}
            end
            if not is_text(object_valid__obj.message) then
                give back {ok: no, message: "Commit message must be text."}
            end
            give back {ok: yes, message: ""}
        end
        give back {ok: no, message: "Unknown object type: " + text_value(object_valid__obj.type)}
    end

    to parse_object_line(parse_object_line__line)
        if trim(parse_object_line__line) is "" then
            give back {ok: no, id: "", obj: nothing, message: "blank object line"}
        end
        set parse_object_line__separator to text.index_of(parse_object_line__line, " ")
        if parse_object_line__separator is nothing or parse_object_line__separator is 0 then
            give back {ok: no, id: "", obj: nothing, message: "object line has no id separator"}
        end
        set parse_object_line__id to text.slice(parse_object_line__line, 0, parse_object_line__separator)
        set parse_object_line__payload to text.slice(parse_object_line__line, parse_object_line__separator + 1, length(parse_object_line__line) - parse_object_line__separator - 1)
        set parse_object_line__obj to nothing
        try
            set parse_object_line__obj to json.parse(parse_object_line__payload)
        catch error
            give back {ok: no, id: "", obj: nothing, message: "object line is not valid JSON"}
        end
        set parse_object_line__checked to object_valid(parse_object_line__obj)
        if parse_object_line__checked.ok is no then
            give back {ok: no, id: "", obj: nothing, message: parse_object_line__checked.message}
        end
        if object_id(parse_object_line__obj) is not parse_object_line__id then
            give back {ok: no, id: "", obj: nothing, message: "object id does not match its content"}
        end
        give back {ok: yes, id: parse_object_line__id, obj: parse_object_line__obj, message: ""}
    end

    // ---- object store -------------------------------------------------------

    to find_object(find_object__repo, find_object__id)
        for each find_object__item in find_object__repo.objects
            if find_object__item.id is find_object__id then
                give back find_object__item.obj
            end
        end
        give back nothing
    end

    to object_exists(object_exists__repo, object_exists__id)
        if is_blank_text(object_exists__id) then
            give back no
        end
        give back find_object(object_exists__repo, object_exists__id) is not nothing
    end

    to write_object(write_object__repo, write_object__obj)
        set write_object__checked to object_valid(write_object__obj)
        if write_object__checked.ok is no then
            give back {ok: no, repo: write_object__repo, id: "", obj: write_object__obj, created: no, message: write_object__checked.message}
        end
        set write_object__id to object_id(write_object__obj)
        if object_exists(write_object__repo, write_object__id) then
            give back {ok: yes, repo: write_object__repo, id: write_object__id, obj: write_object__obj, created: no, message: ""}
        end
        set write_object__repo.objects to push(write_object__repo.objects, {id: write_object__id, obj: write_object__obj})
        give back {ok: yes, repo: write_object__repo, id: write_object__id, obj: write_object__obj, created: yes, message: ""}
    end

    to read_object(read_object__repo, read_object__id)
        if is_blank_text(read_object__id) then
            give back {ok: no, id: "", obj: nothing, message: "Object id must be non-empty text."}
        end
        set read_object__obj to find_object(read_object__repo, read_object__id)
        if read_object__obj is nothing then
            give back {ok: no, id: read_object__id, obj: nothing, message: "Object not found: " + read_object__id}
        end
        give back {ok: yes, id: read_object__id, obj: read_object__obj, message: ""}
    end

    to list_objects(list_objects__repo)
        set list_objects__ids to []
        for each list_objects__item in list_objects__repo.objects
            set list_objects__ids to push(list_objects__ids, list_objects__item.id)
        end
        give back {ok: yes, ids: sort(list_objects__ids), message: ""}
    end

    // ---- blobs, trees and commits ------------------------------------------

    to write_blob(write_blob__repo, write_blob__content)
        if not is_text(write_blob__content) then
            give back {ok: no, repo: write_blob__repo, id: "", size: 0, created: no, message: "Blob content must be text."}
        end
        set write_blob__written to write_object(write_blob__repo, {type: OBJ_BLOB, content: write_blob__content})
        give back {ok: write_blob__written.ok, repo: write_blob__written.repo, id: write_blob__written.id, size: length(bytes_from_text(write_blob__content)), created: write_blob__written.created, message: write_blob__written.message}
    end

    to read_blob(read_blob__repo, read_blob__id)
        set read_blob__read to read_object(read_blob__repo, read_blob__id)
        if read_blob__read.ok is no then
            give back {ok: no, id: read_blob__id, content: "", message: read_blob__read.message}
        end
        if read_blob__read.obj.type is not OBJ_BLOB then
            give back {ok: no, id: read_blob__id, content: "", message: "Object is not a blob: " + read_blob__id}
        end
        give back {ok: yes, id: read_blob__id, content: read_blob__read.obj.content, message: ""}
    end

    to normalize_tree_entry(normalize_tree_entry__entry)
        if not is_record(normalize_tree_entry__entry) then
            give back {ok: no, entry: nothing, message: "Tree entry must be an object."}
        end
        set normalize_tree_entry__mode to MODE_FILE
        if is_text(normalize_tree_entry__entry.mode) then
            set normalize_tree_entry__mode to normalize_tree_entry__entry.mode
        end
        set normalize_tree_entry__normalized to {path: normalize_tree_entry__entry.path, mode: normalize_tree_entry__mode, id: normalize_tree_entry__entry.id}
        set normalize_tree_entry__checked to tree_entry_valid(normalize_tree_entry__normalized)
        if normalize_tree_entry__checked.ok is no then
            give back {ok: no, entry: nothing, message: normalize_tree_entry__checked.message}
        end
        give back {ok: yes, entry: normalize_tree_entry__normalized, message: ""}
    end

    to write_tree(write_tree__repo, write_tree__entries)
        if not is_list(write_tree__entries) then
            give back {ok: no, repo: write_tree__repo, id: "", entries: [], created: no, message: "Tree entries must be a list."}
        end
        set write_tree__normalized to []
        set write_tree__seen to []
        for each write_tree__entry in write_tree__entries
            set write_tree__result to normalize_tree_entry(write_tree__entry)
            if write_tree__result.ok is no then
                give back {ok: no, repo: write_tree__repo, id: "", entries: [], created: no, message: write_tree__result.message}
            end
            if write_tree__result.entry.path is in write_tree__seen then
                give back {ok: no, repo: write_tree__repo, id: "", entries: [], created: no, message: "Tree has a duplicate path: " + write_tree__result.entry.path}
            end
            if not object_exists(write_tree__repo, write_tree__result.entry.id) then
                give back {ok: no, repo: write_tree__repo, id: "", entries: [], created: no, message: "Tree entry references a missing object: " + write_tree__result.entry.path}
            end
            set write_tree__seen to push(write_tree__seen, write_tree__result.entry.path)
            set write_tree__normalized to push(write_tree__normalized, write_tree__result.entry)
        end
        set write_tree__sorted to sort(write_tree__normalized, "path")
        set write_tree__written to write_object(write_tree__repo, {type: OBJ_TREE, entries: write_tree__sorted})
        give back {ok: write_tree__written.ok, repo: write_tree__written.repo, id: write_tree__written.id, entries: write_tree__sorted, created: write_tree__written.created, message: write_tree__written.message}
    end

    to read_tree(read_tree__repo, read_tree__id)
        set read_tree__read to read_object(read_tree__repo, read_tree__id)
        if read_tree__read.ok is no then
            give back {ok: no, id: read_tree__id, entries: [], message: read_tree__read.message}
        end
        if read_tree__read.obj.type is not OBJ_TREE then
            give back {ok: no, id: read_tree__id, entries: [], message: "Object is not a tree: " + read_tree__id}
        end
        give back {ok: yes, id: read_tree__id, entries: read_tree__read.obj.entries, message: ""}
    end

    to flatten_tree(flatten_tree__repo, flatten_tree__id)
        set flatten_tree__read to read_tree(flatten_tree__repo, flatten_tree__id)
        if flatten_tree__read.ok is no then
            give back {ok: no, id: flatten_tree__id, entries: [], message: flatten_tree__read.message}
        end
        give back {ok: yes, id: flatten_tree__id, entries: sort(flatten_tree__read.entries, "path"), message: ""}
    end

    to write_commit(write_commit__repo, write_commit__tree, write_commit__parents, write_commit__author, write_commit__message, write_commit__timestamp)
        if is_blank_text(write_commit__tree) then
            give back {ok: no, repo: write_commit__repo, id: "", commit: nothing, created: no, message: "Commit tree id must be non-empty text."}
        end
        set write_commit__tree_read to read_tree(write_commit__repo, write_commit__tree)
        if write_commit__tree_read.ok is no then
            give back {ok: no, repo: write_commit__repo, id: "", commit: nothing, created: no, message: "Cannot read commit tree: " + write_commit__tree_read.message}
        end
        if not is_list(write_commit__parents) then
            give back {ok: no, repo: write_commit__repo, id: "", commit: nothing, created: no, message: "Commit parents must be a list."}
        end
        for each write_commit__parent in write_commit__parents
            set write_commit__parent_read to read_object(write_commit__repo, write_commit__parent)
            if write_commit__parent_read.ok is no then
                give back {ok: no, repo: write_commit__repo, id: "", commit: nothing, created: no, message: "Cannot read commit parent: " + write_commit__parent_read.message}
            end
            if write_commit__parent_read.obj.type is not OBJ_COMMIT then
                give back {ok: no, repo: write_commit__repo, id: "", commit: nothing, created: no, message: "Parent is not a commit: " + write_commit__parent}
            end
        end
        if not is_text(write_commit__message) then
            give back {ok: no, repo: write_commit__repo, id: "", commit: nothing, created: no, message: "Commit message must be text."}
        end
        set write_commit__identity to normalize_author(write_commit__author, write_commit__timestamp)
        set write_commit__obj to {type: OBJ_COMMIT, tree: write_commit__tree, parents: write_commit__parents, author: write_commit__identity, committer: write_commit__identity, message: write_commit__message}
        set write_commit__written to write_object(write_commit__repo, write_commit__obj)
        give back {ok: write_commit__written.ok, repo: write_commit__written.repo, id: write_commit__written.id, commit: write_commit__obj, created: write_commit__written.created, message: write_commit__written.message}
    end

    to read_commit(read_commit__repo, read_commit__id)
        set read_commit__read to read_object(read_commit__repo, read_commit__id)
        if read_commit__read.ok is no then
            give back {ok: no, id: read_commit__id, commit: nothing, message: read_commit__read.message}
        end
        if read_commit__read.obj.type is not OBJ_COMMIT then
            give back {ok: no, id: read_commit__id, commit: nothing, message: "Object is not a commit: " + read_commit__id}
        end
        give back {ok: yes, id: read_commit__id, commit: read_commit__read.obj, message: ""}
    end

    // ---- refs and HEAD ------------------------------------------------------

    to ref_get(ref_get__repo, ref_get__name)
        for each ref_get__ref in ref_get__repo.refs
            if ref_get__ref.name is ref_get__name then
                give back {ok: yes, name: ref_get__name, id: ref_get__ref.id, message: ""}
            end
        end
        give back {ok: yes, name: ref_get__name, id: nothing, message: ""}
    end

    to ref_set(ref_set__repo, ref_set__name, ref_set__id)
        if is_blank_text(ref_set__name) then
            give back {ok: no, repo: ref_set__repo, refs: ref_set__repo.refs, message: "Ref name must be non-empty text."}
        end
        if is_blank_text(ref_set__id) then
            give back {ok: no, repo: ref_set__repo, refs: ref_set__repo.refs, message: "Ref id must be non-empty text."}
        end
        set ref_set__out to []
        set ref_set__found to no
        for each ref_set__ref in ref_set__repo.refs
            if ref_set__ref.name is ref_set__name then
                set ref_set__out to push(ref_set__out, {name: ref_set__name, id: ref_set__id})
                set ref_set__found to yes
            else
                set ref_set__out to push(ref_set__out, ref_set__ref)
            end
        end
        if ref_set__found is no then
            set ref_set__out to push(ref_set__out, {name: ref_set__name, id: ref_set__id})
        end
        set ref_set__repo.refs to sort(ref_set__out, "name")
        give back {ok: yes, repo: ref_set__repo, refs: ref_set__repo.refs, message: ""}
    end

    to ref_delete(ref_delete__repo, ref_delete__name)
        set ref_delete__out to []
        set ref_delete__found to no
        for each ref_delete__ref in ref_delete__repo.refs
            if ref_delete__ref.name is ref_delete__name then
                set ref_delete__found to yes
            else
                set ref_delete__out to push(ref_delete__out, ref_delete__ref)
            end
        end
        set ref_delete__repo.refs to ref_delete__out
        give back {ok: yes, repo: ref_delete__repo, refs: ref_delete__repo.refs, found: ref_delete__found, message: ""}
    end

    to list_refs(list_refs__repo)
        give back {ok: yes, refs: sort(list_refs__repo.refs, "name"), head: list_refs__repo.head, message: ""}
    end

    to head_ref(head_ref__repo)
        if is_blank_text(head_ref__repo.head) then
            give back DEFAULT_HEAD
        end
        give back trim(head_ref__repo.head)
    end

    to set_head(set_head__repo, set_head__target)
        if is_blank_text(set_head__target) then
            give back {ok: no, repo: set_head__repo, head: "", message: "HEAD target must be non-empty text."}
        end
        set set_head__repo.head to trim(set_head__target)
        give back {ok: yes, repo: set_head__repo, head: set_head__repo.head, message: ""}
    end

    to head_commit(head_commit__repo)
        set head_commit__target to head_ref(head_commit__repo)
        if starts_with(head_commit__target, "refs/") then
            set head_commit__found to ref_get(head_commit__repo, head_commit__target)
            give back {ok: yes, name: head_commit__target, id: head_commit__found.id, message: ""}
        end
        if object_exists(head_commit__repo, head_commit__target) then
            give back {ok: yes, name: "HEAD", id: head_commit__target, message: ""}
        end
        give back {ok: yes, name: "HEAD", id: nothing, message: ""}
    end

    to resolve_ref(resolve_ref__repo, resolve_ref__name)
        if is_blank_text(resolve_ref__name) then
            give back {ok: no, name: resolve_ref__name, id: nothing, message: "Ref name must be non-empty text."}
        end
        set resolve_ref__clean to trim(resolve_ref__name)
        if resolve_ref__clean is "HEAD" then
            give back head_commit(resolve_ref__repo)
        end
        set resolve_ref__found to ref_get(resolve_ref__repo, resolve_ref__clean)
        if resolve_ref__found.id is not nothing then
            give back {ok: yes, name: resolve_ref__clean, id: resolve_ref__found.id, message: ""}
        end
        if not starts_with(resolve_ref__clean, "refs/") then
            set resolve_ref__branch to ref_get(resolve_ref__repo, "refs/heads/" + resolve_ref__clean)
            if resolve_ref__branch.id is not nothing then
                give back {ok: yes, name: "refs/heads/" + resolve_ref__clean, id: resolve_ref__branch.id, message: ""}
            end
            set resolve_ref__tag to ref_get(resolve_ref__repo, "refs/tags/" + resolve_ref__clean)
            if resolve_ref__tag.id is not nothing then
                give back {ok: yes, name: "refs/tags/" + resolve_ref__clean, id: resolve_ref__tag.id, message: ""}
            end
        end
        if object_exists(resolve_ref__repo, resolve_ref__clean) then
            give back {ok: yes, name: resolve_ref__clean, id: resolve_ref__clean, message: ""}
        end
        give back {ok: no, name: resolve_ref__clean, id: nothing, message: "Ref not found: " + resolve_ref__clean}
    end

    to update_head(update_head__repo, update_head__id)
        if is_blank_text(update_head__id) then
            give back {ok: no, repo: update_head__repo, id: update_head__id, ref: "", message: "Commit id must be non-empty text."}
        end
        set update_head__target to head_ref(update_head__repo)
        if starts_with(update_head__target, "refs/") then
            set update_head__saved to ref_set(update_head__repo, update_head__target, update_head__id)
            give back {ok: update_head__saved.ok, repo: update_head__saved.repo, id: update_head__id, ref: update_head__target, message: update_head__saved.message}
        end
        set update_head__saved to set_head(update_head__repo, update_head__id)
        give back {ok: update_head__saved.ok, repo: update_head__saved.repo, id: update_head__id, ref: "HEAD", message: update_head__saved.message}
    end

    // ---- work tree and index -----------------------------------------------

    // Ignore only the repository metadata files at the work-tree root. Hidden
    // user files such as .gitignore, .env, and .github/ are normal content.
    to should_ignore(should_ignore__name, should_ignore__prefix)
        if not is_text(should_ignore__name) then
            give back yes
        end
        if should_ignore__prefix is not "" then
            give back no
        end
        if should_ignore__name is in APP_METADATA_NAMES then
            give back yes
        end
        // Ignore every companion artifact the persistence layer writes next to
        // the metadata: temporary files, rollback copies, quarantined corrupt
        // records, and the cooperative lock. They must never be staged as user
        // content.
        if starts_with(should_ignore__name, ".app-lazygit") then
            if ends_with(should_ignore__name, ".tmp") then
                give back yes
            end
            if ends_with(should_ignore__name, BACKUP_SUFFIX) then
                give back yes
            end
            if contains(should_ignore__name, QUARANTINE_MARKER) then
                give back yes
            end
            if should_ignore__name is ".app-lazygit-lock" then
                give back yes
            end
        end
        give back no
    end

    to scan_directory(scan_directory__directory, scan_directory__prefix, scan_directory__collected)
        set scan_directory__stack to [{dir: scan_directory__directory, prefix: scan_directory__prefix}]
        set scan_directory__result to scan_directory__collected
        while length(scan_directory__stack) > 0
            set scan_directory__item to scan_directory__stack[length(scan_directory__stack) - 1]
            set scan_directory__stack to take(scan_directory__stack, length(scan_directory__stack) - 1)
            set scan_directory__names to []
            try
                set scan_directory__names to path.list(scan_directory__item.dir)
            catch error of Error scan_directory__problem
                give back {ok: no, files: scan_directory__result, message: "Cannot list directory " + scan_directory__item.dir + ": " + scan_directory__problem.message}
            end
            for each scan_directory__name in sort(scan_directory__names)
                if should_ignore(scan_directory__name, scan_directory__item.prefix) is no then
                    set scan_directory__full to join_path(scan_directory__item.dir, scan_directory__name)
                    if is_directory(scan_directory__full) then
                        set scan_directory__stack to push(scan_directory__stack, {dir: scan_directory__full, prefix: scan_directory__item.prefix + scan_directory__name + "/"})
                    else
                        set scan_directory__content to ""
                        try
                            set scan_directory__content to files.read(scan_directory__full)
                        catch error of Error scan_directory__read_problem
                            give back {ok: no, files: scan_directory__result, message: "Cannot read file " + scan_directory__full + ": " + scan_directory__read_problem.message}
                        end
                        set scan_directory__result to push(scan_directory__result, {path: scan_directory__item.prefix + scan_directory__name, content: scan_directory__content, mode: MODE_FILE})
                    end
                end
            end
        end
        give back {ok: yes, files: sort(scan_directory__result, "path"), message: ""}
    end

    to load_worktree(load_worktree__root)
        if not is_directory(load_worktree__root) then
            give back {ok: no, files: [], message: "Work tree directory does not exist: " + load_worktree__root}
        end
        give back scan_directory(load_worktree__root, "", [])
    end

    to refresh_worktree(refresh_worktree__repo)
        if is_directory(refresh_worktree__repo.root) then
            set refresh_worktree__scanned to load_worktree(refresh_worktree__repo.root)
            if refresh_worktree__scanned.ok is yes then
                set refresh_worktree__repo.worktree to refresh_worktree__scanned.files
            end
        end
        give back refresh_worktree__repo
    end

    to worktree_lookup(worktree_lookup__repo, worktree_lookup__path)
        for each worktree_lookup__file in worktree_lookup__repo.worktree
            if worktree_lookup__file.path is worktree_lookup__path then
                give back worktree_lookup__file
            end
        end
        give back nothing
    end

    to blob_id_for(blob_id_for__content)
        give back object_id({type: OBJ_BLOB, content: blob_id_for__content})
    end

    to head_entries(head_entries__repo)
        set head_entries__head to head_commit(head_entries__repo)
        if head_entries__head.id is nothing then
            give back []
        end
        set head_entries__read to read_commit(head_entries__repo, head_entries__head.id)
        if head_entries__read.ok is no then
            give back []
        end
        set head_entries__flat to flatten_tree(head_entries__repo, head_entries__read.commit.tree)
        if head_entries__flat.ok is no then
            give back []
        end
        give back head_entries__flat.entries
    end

    to head_tree_id(head_tree_id__repo)
        set head_tree_id__head to head_commit(head_tree_id__repo)
        if head_tree_id__head.id is nothing then
            give back nothing
        end
        set head_tree_id__read to read_commit(head_tree_id__repo, head_tree_id__head.id)
        if head_tree_id__read.ok is no then
            give back nothing
        end
        give back head_tree_id__read.commit.tree
    end

    to index_lookup(index_lookup__repo, index_lookup__path)
        for each index_lookup__entry in index_lookup__repo.index
            if index_lookup__entry.path is index_lookup__path then
                give back index_lookup__entry
            end
        end
        give back nothing
    end

    to remove_entry(remove_entry__entries, remove_entry__path)
        set remove_entry__out to []
        for each remove_entry__entry in remove_entry__entries
            if remove_entry__entry.path is not remove_entry__path then
                set remove_entry__out to push(remove_entry__out, remove_entry__entry)
            end
        end
        give back remove_entry__out
    end

    to upsert_entry(upsert_entry__entries, upsert_entry__entry)
        set upsert_entry__out to []
        set upsert_entry__found to no
        for each upsert_entry__item in upsert_entry__entries
            if upsert_entry__item.path is upsert_entry__entry.path then
                set upsert_entry__out to push(upsert_entry__out, upsert_entry__entry)
                set upsert_entry__found to yes
            else
                set upsert_entry__out to push(upsert_entry__out, upsert_entry__item)
            end
        end
        if upsert_entry__found is no then
            set upsert_entry__out to push(upsert_entry__out, upsert_entry__entry)
        end
        give back sort(upsert_entry__out, "path")
    end

    // ---- status -------------------------------------------------------------

    to head_id_map(head_id_map__repo)
        set head_id_map__mapping to []
        for each head_id_map__entry in head_entries(head_id_map__repo)
            set head_id_map__mapping to map_put(head_id_map__mapping, head_id_map__entry.path, head_id_map__entry.id)
        end
        give back head_id_map__mapping
    end

    to index_id_map(index_id_map__repo)
        set index_id_map__mapping to []
        for each index_id_map__entry in index_id_map__repo.index
            set index_id_map__mapping to map_put(index_id_map__mapping, index_id_map__entry.path, index_id_map__entry.id)
        end
        give back index_id_map__mapping
    end

    to work_id_map(work_id_map__repo)
        set work_id_map__mapping to []
        for each work_id_map__file in work_id_map__repo.worktree
            set work_id_map__mapping to map_put(work_id_map__mapping, work_id_map__file.path, blob_id_for(work_id_map__file.content))
        end
        give back work_id_map__mapping
    end

    to status(status__repo)
        set status__repo to refresh_worktree(status__repo)
        set status__head_map to head_id_map(status__repo)
        set status__index_map to index_id_map(status__repo)
        set status__staged to []
        for each status__entry in status__repo.index
            set status__head_id to map_get(status__head_map, status__entry.path)
            if status__head_id is nothing then
                set status__staged to push(status__staged, {path: status__entry.path, change: "added"})
            else if status__head_id is not status__entry.id then
                set status__staged to push(status__staged, {path: status__entry.path, change: "modified"})
            end
        end
        for each status__entry in head_entries(status__repo)
            if not map_has(status__index_map, status__entry.path) then
                set status__staged to push(status__staged, {path: status__entry.path, change: "deleted"})
            end
        end
        set status__unstaged to []
        set status__untracked to []
        if is_directory(status__repo.root) then
            for each status__file in status__repo.worktree
                set status__work_id to blob_id_for(status__file.content)
                set status__index_id to map_get(status__index_map, status__file.path)
                set status__head_id to map_get(status__head_map, status__file.path)
                if status__index_id is nothing then
                    if status__head_id is nothing then
                        set status__untracked to push(status__untracked, status__file.path)
                    else
                        set status__unstaged to push(status__unstaged, {path: status__file.path, change: "modified"})
                    end
                else if status__index_id is not status__work_id then
                    set status__unstaged to push(status__unstaged, {path: status__file.path, change: "modified"})
                end
            end
            for each status__entry in status__repo.index
                if worktree_lookup(status__repo, status__entry.path) is nothing then
                    set status__unstaged to push(status__unstaged, {path: status__entry.path, change: "deleted"})
                end
            end
        end
        set status__clean to no
        if length(status__staged) is 0 and length(status__unstaged) is 0 and length(status__untracked) is 0 then
            set status__clean to yes
        end
        give back {ok: yes, head: head_commit(status__repo).id, branch: head_ref(status__repo), staged: sort(status__staged, "path"), unstaged: sort(status__unstaged, "path"), untracked: sort(status__untracked), clean: status__clean, message: ""}
    end

    // ---- staging ------------------------------------------------------------

    to stage_blob(stage_blob__repo, stage_blob__path, stage_blob__content, stage_blob__mode)
        set stage_blob__path_checked to safe_repo_path(stage_blob__path)
        if stage_blob__path_checked.ok is no then
            give back {ok: no, repo: stage_blob__repo, id: "", entry: nothing, message: stage_blob__path_checked.message}
        end
        set stage_blob__clean_path to stage_blob__path_checked.path
        if not is_blank_text(stage_blob__mode) and not mode_valid(stage_blob__mode) then
            give back {ok: no, repo: stage_blob__repo, id: "", entry: nothing, message: "Unsupported file mode: " + stage_blob__mode}
        end
        set stage_blob__blob to write_blob(stage_blob__repo, stage_blob__content)
        if stage_blob__blob.ok is no then
            give back {ok: no, repo: stage_blob__blob.repo, id: "", entry: nothing, message: stage_blob__blob.message}
        end
        set stage_blob__entry_mode to MODE_FILE
        if not is_blank_text(stage_blob__mode) then
            set stage_blob__entry_mode to stage_blob__mode
        end
        set stage_blob__entry to {path: stage_blob__clean_path, mode: stage_blob__entry_mode, id: stage_blob__blob.id}
        set stage_blob__repo to stage_blob__blob.repo
        set stage_blob__repo.index to upsert_entry(stage_blob__repo.index, stage_blob__entry)
        give back {ok: yes, repo: stage_blob__repo, id: stage_blob__blob.id, entry: stage_blob__entry, message: ""}
    end

    to stage_delete(stage_delete__repo, stage_delete__path)
        set stage_delete__path_checked to safe_repo_path(stage_delete__path)
        if stage_delete__path_checked.ok is no then
            give back {ok: no, repo: stage_delete__repo, id: "", entry: nothing, message: stage_delete__path_checked.message}
        end
        set stage_delete__repo.index to remove_entry(stage_delete__repo.index, stage_delete__path_checked.path)
        give back {ok: yes, repo: stage_delete__repo, id: "", entry: nothing, message: ""}
    end

    to stage_file(stage_file__repo, stage_file__path)
        set stage_file__path_checked to safe_repo_path(stage_file__path)
        if stage_file__path_checked.ok is no then
            give back {ok: no, repo: stage_file__repo, id: "", entry: nothing, message: stage_file__path_checked.message}
        end
        set stage_file__path to stage_file__path_checked.path
        set stage_file__full to join_path(stage_file__repo.root, stage_file__path)
        if not files.exists(stage_file__full) then
            set stage_file__tracked to index_lookup(stage_file__repo, stage_file__path) is not nothing
            for each stage_file__head_entry in head_entries(stage_file__repo)
                if stage_file__head_entry.path is stage_file__path then
                    set stage_file__tracked to yes
                end
            end
            if stage_file__tracked is yes then
                give back stage_delete(stage_file__repo, stage_file__path)
            end
            give back {ok: no, repo: stage_file__repo, id: "", entry: nothing, message: "File not found: " + stage_file__full}
        end
        set stage_file__content to ""
        try
            set stage_file__content to files.read(stage_file__full)
        catch error of Error stage_file__problem
            give back {ok: no, repo: stage_file__repo, id: "", entry: nothing, message: "Cannot read " + stage_file__full + ": " + stage_file__problem.message}
        end
        give back stage_blob(stage_file__repo, stage_file__path, stage_file__content, MODE_FILE)
    end


    to stage_all(stage_all__repo)
        if not is_directory(stage_all__repo.root) then
            give back {ok: no, repo: stage_all__repo, count: 0, message: "Work tree directory does not exist: " + stage_all__repo.root}
        end
        set stage_all__repo to refresh_worktree(stage_all__repo)
        set stage_all__entries to []
        set stage_all__count to 0
        for each stage_all__file in stage_all__repo.worktree
            set stage_all__blob to write_blob(stage_all__repo, stage_all__file.content)
            if stage_all__blob.ok is no then
                give back {ok: no, repo: stage_all__blob.repo, count: stage_all__count, message: stage_all__blob.message}
            end
            set stage_all__repo to stage_all__blob.repo
            set stage_all__mode to MODE_FILE
            if is_text(stage_all__file.mode) then
                set stage_all__mode to stage_all__file.mode
            end
            set stage_all__entries to push(stage_all__entries, {path: stage_all__file.path, mode: stage_all__mode, id: stage_all__blob.id})
            set stage_all__count to stage_all__count + 1
        end
        set stage_all__repo.index to sort(stage_all__entries, "path")
        give back {ok: yes, repo: stage_all__repo, count: stage_all__count, message: ""}
    end

    to unstage_path(unstage_path__repo, unstage_path__path)
        set unstage_path__checked to safe_repo_path(unstage_path__path)
        if unstage_path__checked.ok is no then
            give back {ok: no, repo: unstage_path__repo, message: unstage_path__checked.message}
        end
        set unstage_path__path to unstage_path__checked.path
        set unstage_path__head_entry to nothing
        for each unstage_path__entry in head_entries(unstage_path__repo)
            if unstage_path__entry.path is unstage_path__path then
                set unstage_path__head_entry to unstage_path__entry
            end
        end
        if unstage_path__head_entry is nothing then
            set unstage_path__repo.index to remove_entry(unstage_path__repo.index, unstage_path__path)
        else
            set unstage_path__repo.index to upsert_entry(unstage_path__repo.index, unstage_path__head_entry)
        end
        give back {ok: yes, repo: unstage_path__repo, path: unstage_path__path, message: ""}
    end

    to unstage_all(unstage_all__repo)
        set unstage_all__repo.index to head_entries(unstage_all__repo)
        give back {ok: yes, repo: unstage_all__repo, count: length(unstage_all__repo.index), message: ""}
    end

    to remove_path(remove_path__repo, remove_path__path, remove_path__cached)
        set remove_path__checked to safe_repo_path(remove_path__path)
        if remove_path__checked.ok is no then
            give back {ok: no, repo: remove_path__repo, path: "", deleted: no, message: remove_path__checked.message}
        end
        set remove_path__path to remove_path__checked.path
        set remove_path__full to join_path(remove_path__repo.root, remove_path__path)
        set remove_path__indexed to index_lookup(remove_path__repo, remove_path__path) is not nothing
        set remove_path__in_head to no
        for each remove_path__entry in head_entries(remove_path__repo)
            if remove_path__entry.path is remove_path__path then
                set remove_path__in_head to yes
            end
        end
        set remove_path__present to files.exists(remove_path__full)
        if remove_path__present is yes then
            if is_directory(remove_path__full) then
                give back {ok: no, repo: remove_path__repo, path: remove_path__path, deleted: no, message: "Path is a directory: " + remove_path__path}
            end
        end
        if remove_path__indexed is no and remove_path__in_head is no and remove_path__present is no then
            give back {ok: no, repo: remove_path__repo, path: remove_path__path, deleted: no, message: "Path not tracked: " + remove_path__path}
        end
        if remove_path__cached is no and remove_path__present is yes then
            if remove_if_exists(remove_path__full) is no then
                give back {ok: no, repo: remove_path__repo, path: remove_path__path, deleted: no, message: "Cannot delete work tree path: " + remove_path__path}
            end
        end
        set remove_path__repo.index to remove_entry(remove_path__repo.index, remove_path__path)
        give back {ok: yes, repo: remove_path__repo, path: remove_path__path, deleted: remove_path__cached is no and remove_path__present is yes, message: ""}
    end

    to read_index(read_index__repo)
        give back {ok: yes, entries: sort(read_index__repo.index, "path"), message: ""}
    end

    to index_paths(index_paths__repo)
        set index_paths__paths to []
        for each index_paths__entry in index_paths__repo.index
            set index_paths__paths to push(index_paths__paths, index_paths__entry.path)
        end
        give back sort(index_paths__paths)
    end

    // ---- commit -------------------------------------------------------------

    to commit_index(commit_index__repo, commit_index__message, commit_index__author, commit_index__timestamp)
        if is_blank_text(commit_index__message) then
            give back {ok: no, repo: commit_index__repo, id: "", tree: "", commit: nothing, message: "Commit message must not be empty."}
        end
        set commit_index__current_status to status(commit_index__repo)
        if length(commit_index__current_status.staged) is 0 then
            give back {ok: no, repo: commit_index__repo, id: "", tree: "", commit: nothing, message: "No staged changes to commit."}
        end
        set commit_index__tree to write_tree(commit_index__repo, commit_index__repo.index)
        if commit_index__tree.ok is no then
            give back {ok: no, repo: commit_index__tree.repo, id: "", tree: "", commit: nothing, message: commit_index__tree.message}
        end
        set commit_index__repo to commit_index__tree.repo
        set commit_index__parents to []
        set commit_index__head to head_commit(commit_index__repo)
        if commit_index__head.id is not nothing then
            set commit_index__parents to [commit_index__head.id]
        end
        set commit_index__written to write_commit(commit_index__repo, commit_index__tree.id, commit_index__parents, commit_index__author, commit_index__message, commit_index__timestamp)
        if commit_index__written.ok is no then
            give back {ok: no, repo: commit_index__written.repo, id: "", tree: commit_index__tree.id, commit: nothing, message: commit_index__written.message}
        end
        set commit_index__repo to commit_index__written.repo
        set commit_index__updated to update_head(commit_index__repo, commit_index__written.id)
        if commit_index__updated.ok is no then
            give back {ok: no, repo: commit_index__updated.repo, id: commit_index__written.id, tree: commit_index__tree.id, commit: commit_index__written.commit, message: commit_index__updated.message}
        end
        set commit_index__repo to commit_index__updated.repo
        set commit_index__repo.index to sort(commit_index__tree.entries, "path")
        give back {ok: yes, repo: commit_index__repo, id: commit_index__written.id, tree: commit_index__tree.id, commit: commit_index__written.commit, message: ""}
    end

    to amend_index(amend_index__repo, amend_index__message, amend_index__author, amend_index__timestamp)
        if is_blank_text(amend_index__message) then
            give back {ok: no, repo: amend_index__repo, id: "", tree: "", commit: nothing, replaced: nothing, message: "Amend message must not be empty."}
        end
        set amend_index__head to head_commit(amend_index__repo)
        if amend_index__head.id is nothing then
            give back {ok: no, repo: amend_index__repo, id: "", tree: "", commit: nothing, replaced: nothing, message: "Cannot amend before the first commit."}
        end
        set amend_index__previous to read_commit(amend_index__repo, amend_index__head.id)
        if amend_index__previous.ok is no then
            give back {ok: no, repo: amend_index__repo, id: "", tree: "", commit: nothing, replaced: nothing, message: amend_index__previous.message}
        end
        set amend_index__tree to write_tree(amend_index__repo, amend_index__repo.index)
        if amend_index__tree.ok is no then
            give back {ok: no, repo: amend_index__tree.repo, id: "", tree: "", commit: nothing, replaced: nothing, message: amend_index__tree.message}
        end
        set amend_index__repo to amend_index__tree.repo
        set amend_index__written to write_commit(amend_index__repo, amend_index__tree.id, amend_index__previous.commit.parents, amend_index__author, amend_index__message, amend_index__timestamp)
        if amend_index__written.ok is no then
            give back {ok: no, repo: amend_index__written.repo, id: "", tree: amend_index__tree.id, commit: nothing, replaced: amend_index__head.id, message: amend_index__written.message}
        end
        set amend_index__repo to amend_index__written.repo
        set amend_index__updated to update_head(amend_index__repo, amend_index__written.id)
        if amend_index__updated.ok is no then
            give back {ok: no, repo: amend_index__updated.repo, id: amend_index__written.id, tree: amend_index__tree.id, commit: amend_index__written.commit, replaced: amend_index__head.id, message: amend_index__updated.message}
        end
        set amend_index__repo to amend_index__updated.repo
        set amend_index__repo.index to sort(amend_index__tree.entries, "path")
        give back {ok: yes, repo: amend_index__repo, id: amend_index__written.id, tree: amend_index__tree.id, commit: amend_index__written.commit, replaced: amend_index__head.id, message: ""}
    end

    // ---- persistence --------------------------------------------------------

    to valid_ref_entry(valid_ref_entry__entry)
        if not is_record(valid_ref_entry__entry) then
            give back {ok: no, message: "Ref entry must be an object."}
        end
        if not is_text(valid_ref_entry__entry.name) or trim(valid_ref_entry__entry.name) is "" then
            give back {ok: no, message: "Ref entry needs a non-empty name."}
        end
        if not is_text(valid_ref_entry__entry.id) or trim(valid_ref_entry__entry.id) is "" then
            give back {ok: no, message: "Ref entry needs a non-empty id: " + valid_ref_entry__entry.name}
        end
        give back {ok: yes, message: ""}
    end

    to validate_refs(validate_refs__refs)
        if not is_list(validate_refs__refs) then
            give back {ok: no, message: "Refs file must hold a list."}
        end
        set validate_refs__names to []
        for each validate_refs__ref in validate_refs__refs
            set validate_refs__checked to valid_ref_entry(validate_refs__ref)
            if validate_refs__checked.ok is no then
                give back {ok: no, message: validate_refs__checked.message}
            end
            if validate_refs__ref.name is in validate_refs__names then
                give back {ok: no, message: "Refs file lists a duplicate name: " + validate_refs__ref.name}
            end
            set validate_refs__names to push(validate_refs__names, validate_refs__ref.name)
        end
        give back {ok: yes, message: ""}
    end

    to validate_index(validate_index__index)
        if not is_list(validate_index__index) then
            give back {ok: no, message: "Index file must hold a list."}
        end
        set validate_index__paths to []
        for each validate_index__entry in validate_index__index
            set validate_index__checked to tree_entry_valid(validate_index__entry)
            if validate_index__checked.ok is no then
                give back {ok: no, message: "Invalid index entry: " + validate_index__checked.message}
            end
            if validate_index__entry.path is in validate_index__paths then
                give back {ok: no, message: "Index file lists a duplicate path: " + validate_index__entry.path}
            end
            set validate_index__paths to push(validate_index__paths, validate_index__entry.path)
        end
        give back {ok: yes, message: ""}
    end

    to normalize_rebase_state(normalize_rebase_state__raw)
        set normalize_rebase_state__out to inactive_rebase()
        if not is_record(normalize_rebase_state__raw) then
            give back normalize_rebase_state__out
        end
        if normalize_rebase_state__raw.active is yes then
            set normalize_rebase_state__out.active to yes
        end
        if is_text(normalize_rebase_state__raw.ref) then
            set normalize_rebase_state__out.ref to normalize_rebase_state__raw.ref
        end
        if is_text(normalize_rebase_state__raw.original_head) then
            set normalize_rebase_state__out.original_head to normalize_rebase_state__raw.original_head
        end
        if is_text(normalize_rebase_state__raw.base) then
            set normalize_rebase_state__out.base to normalize_rebase_state__raw.base
        end
        if is_text(normalize_rebase_state__raw.head) then
            set normalize_rebase_state__out.head to normalize_rebase_state__raw.head
        end
        if normalize_rebase_state__raw.paused is yes then
            set normalize_rebase_state__out.paused to yes
        end
        if is_number(normalize_rebase_state__raw.step) then
            set normalize_rebase_state__out.step to floor(normalize_rebase_state__raw.step)
        end
        if is_list(normalize_rebase_state__raw.mapping) then
            set normalize_rebase_state__out.mapping to normalize_rebase_state__raw.mapping
        end
        if is_list(normalize_rebase_state__raw.todo) then
            set normalize_rebase_state__out.todo to normalize_rebase_state__raw.todo
        end
        if is_text(normalize_rebase_state__raw.message) then
            set normalize_rebase_state__out.message to normalize_rebase_state__raw.message
        end
        give back normalize_rebase_state__out
    end

    to serialize_objects(serialize_objects__repo)
        set serialize_objects__lines to []
        for each serialize_objects__item in serialize_objects__repo.objects
            set serialize_objects__lines to push(serialize_objects__lines, serialize_objects__item.id + " " + json.stringify(serialize_objects__item.obj))
        end
        if length(serialize_objects__lines) is 0 then
            give back ""
        end
        give back join(serialize_objects__lines, "\n")
    end

    to atomic_write_text(atomic_write_text__path, atomic_write_text__data)
        if is_blank_text(atomic_write_text__path) then
            give back {ok: no, message: "Atomic write needs a target path."}
        end
        set atomic_write_text__temporary to unique_temp_path(atomic_write_text__path, "tmp")
        if atomic_write_text__temporary is "" then
            give back {ok: no, message: "Cannot reserve a temporary path for " + atomic_write_text__path}
        end
        try
            files.write(atomic_write_text__temporary, atomic_write_text__data)
            files.rename(atomic_write_text__temporary, atomic_write_text__path)
        catch error of Error atomic_write_text__problem
            remove_if_exists(atomic_write_text__temporary)
            give back {ok: no, message: "Cannot write " + atomic_write_text__path + ": " + atomic_write_text__problem.message}
        end
        give back {ok: yes, message: ""}
    end

    // Keep the historical helper name for callers inside the app while routing
    // every durable write through the unique-temporary-path implementation.
    to write_atomic(write_atomic__path, write_atomic__data)
        give back atomic_write_text(write_atomic__path, write_atomic__data)
    end

    to metadata_targets(metadata_targets__paths)
        give back [{kind: "objects", path: metadata_targets__paths.objects_path}, {kind: "refs", path: metadata_targets__paths.refs_path}, {kind: "head", path: metadata_targets__paths.head_path}, {kind: "index", path: metadata_targets__paths.index_path}, {kind: "rebase", path: metadata_targets__paths.rebase_path}]
    end

    to metadata_valid(metadata_valid__kind, metadata_valid__text)
        if metadata_valid__kind is "objects" then
            if trim(metadata_valid__text) is "" then
                give back yes
            end
            set metadata_valid__seen to []
            for each metadata_valid__line in text.split(metadata_valid__text, "\n")
                if trim(metadata_valid__line) is not "" then
                    set metadata_valid__parsed to parse_object_line(metadata_valid__line)
                    if metadata_valid__parsed.ok is no then
                        give back no
                    end
                    if metadata_valid__parsed.id is in metadata_valid__seen then
                        give back no
                    end
                    set metadata_valid__seen to push(metadata_valid__seen, metadata_valid__parsed.id)
                end
            end
            give back yes
        end
        if metadata_valid__kind is "refs" then
            if trim(metadata_valid__text) is "" then
                give back yes
            end
            try
                set metadata_valid__refs to json.parse(trim(metadata_valid__text))
            catch error
                give back no
            end
            set metadata_valid__refs_checked to validate_refs(metadata_valid__refs)
            give back metadata_valid__refs_checked.ok
        end
        if metadata_valid__kind is "head" then
            give back trim(metadata_valid__text) is not ""
        end
        if metadata_valid__kind is "index" then
            if trim(metadata_valid__text) is "" then
                give back yes
            end
            try
                set metadata_valid__index to json.parse(trim(metadata_valid__text))
            catch error
                give back no
            end
            set metadata_valid__index_checked to validate_index(metadata_valid__index)
            give back metadata_valid__index_checked.ok
        end
        if metadata_valid__kind is "rebase" then
            if trim(metadata_valid__text) is "" then
                give back yes
            end
            try
                json.parse(trim(metadata_valid__text))
            catch error
                give back no
            end
            give back yes
        end
        give back no
    end

    to read_existing_text(read_existing_text__path)
        if not files.exists(read_existing_text__path) then
            give back {ok: yes, exists: no, text: "", message: ""}
        end
        try
            set read_existing_text__text to files.read(read_existing_text__path)
        catch error of Error read_existing_text__problem
            give back {ok: no, exists: yes, text: "", message: read_existing_text__problem.message}
        end
        give back {ok: yes, exists: yes, text: read_existing_text__text, message: ""}
    end

    to snapshot_for(snapshot_for__snapshots, snapshot_for__path)
        for each snapshot_for__item in snapshot_for__snapshots
            if snapshot_for__item.path is snapshot_for__path then
                give back snapshot_for__item
            end
        end
        give back nothing
    end

    // Validate the in-memory repository before any metadata file is touched.
    // This turns a programming error or partial recovery state into a safe
    // no-op instead of persisting corrupt records that require a later repair.
    to validate_repo_for_save(validate_repo_for_save__repo)
        set validate_repo_for_save__issues to []
        if not is_record(validate_repo_for_save__repo) then
            give back {ok: no, issues: ["Repository must be an object."], message: "Repository must be an object."}
        end
        if not is_record(validate_repo_for_save__repo.paths) then
            set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Repository has no paths.")
        end
        if not is_list(validate_repo_for_save__repo.objects) then
            set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Repository objects must be a list.")
        else
            set validate_repo_for_save__seen to []
            for each validate_repo_for_save__item in validate_repo_for_save__repo.objects
                if not is_record(validate_repo_for_save__item) then
                    set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Object entry must be an object.")
                else if not is_text(validate_repo_for_save__item.id) or trim(validate_repo_for_save__item.id) is "" then
                    set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Object entry has no id.")
                else if validate_repo_for_save__item.id is in validate_repo_for_save__seen then
                    set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Duplicate object id: " + short_id(validate_repo_for_save__item.id))
                else
                    set validate_repo_for_save__seen to push(validate_repo_for_save__seen, validate_repo_for_save__item.id)
                    set validate_repo_for_save__checked to object_valid(validate_repo_for_save__item.obj)
                    if validate_repo_for_save__checked.ok is no then
                        set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Invalid object " + short_id(validate_repo_for_save__item.id) + ": " + validate_repo_for_save__checked.message)
                    else if object_id(validate_repo_for_save__item.obj) is not validate_repo_for_save__item.id then
                        set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Object id mismatch: " + short_id(validate_repo_for_save__item.id))
                    else
                        // Cross-object references are checked before the write so a
                        // partially pruned or hand-edited store cannot be persisted.
                        if validate_repo_for_save__item.obj.type is OBJ_TREE then
                            for each validate_repo_for_save__entry in validate_repo_for_save__item.obj.entries
                                if is_record(validate_repo_for_save__entry) then
                                    set validate_repo_for_save__target to find_object(validate_repo_for_save__repo, validate_repo_for_save__entry.id)
                                    if validate_repo_for_save__target is nothing then
                                        set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Tree " + short_id(validate_repo_for_save__item.id) + " references missing blob: " + text_value(validate_repo_for_save__entry.path))
                                    else if validate_repo_for_save__target.type is not OBJ_BLOB then
                                        set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Tree " + short_id(validate_repo_for_save__item.id) + " references a non-blob: " + text_value(validate_repo_for_save__entry.path))
                                    end
                                end
                            end
                        else if validate_repo_for_save__item.obj.type is OBJ_COMMIT then
                            set validate_repo_for_save__tree_target to find_object(validate_repo_for_save__repo, validate_repo_for_save__item.obj.tree)
                            if validate_repo_for_save__tree_target is nothing then
                                set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Commit " + short_id(validate_repo_for_save__item.id) + " references missing tree.")
                            else if validate_repo_for_save__tree_target.type is not OBJ_TREE then
                                set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Commit " + short_id(validate_repo_for_save__item.id) + " references a non-tree object.")
                            end
                            for each validate_repo_for_save__parent in validate_repo_for_save__item.obj.parents
                                set validate_repo_for_save__parent_target to find_object(validate_repo_for_save__repo, validate_repo_for_save__parent)
                                if validate_repo_for_save__parent_target is nothing then
                                    set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Commit " + short_id(validate_repo_for_save__item.id) + " references missing parent: " + short_id(validate_repo_for_save__parent))
                                else if validate_repo_for_save__parent_target.type is not OBJ_COMMIT then
                                    set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Commit " + short_id(validate_repo_for_save__item.id) + " references a non-commit parent: " + short_id(validate_repo_for_save__parent))
                                end
                            end
                        end
                    end
                end
            end
        end
        set validate_repo_for_save__refs to validate_refs(validate_repo_for_save__repo.refs)
        if validate_repo_for_save__refs.ok is no then
            set validate_repo_for_save__issues to push(validate_repo_for_save__issues, validate_repo_for_save__refs.message)
        else
            for each validate_repo_for_save__ref in validate_repo_for_save__repo.refs
                if not starts_with(validate_repo_for_save__ref.name, "refs/") then
                    set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Ref name is not under refs/: " + validate_repo_for_save__ref.name)
                end
                set validate_repo_for_save__ref_target to find_object(validate_repo_for_save__repo, validate_repo_for_save__ref.id)
                if validate_repo_for_save__ref_target is nothing then
                    set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Ref " + validate_repo_for_save__ref.name + " points to a missing commit: " + short_id(validate_repo_for_save__ref.id))
                else if validate_repo_for_save__ref_target.type is not OBJ_COMMIT then
                    set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Ref " + validate_repo_for_save__ref.name + " points to a non-commit: " + short_id(validate_repo_for_save__ref.id))
                end
            end
        end
        if is_blank_text(head_ref(validate_repo_for_save__repo)) then
            set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "HEAD target must be non-empty text.")
        else
            set validate_repo_for_save__head_target to head_ref(validate_repo_for_save__repo)
            if starts_with(validate_repo_for_save__head_target, "refs/") then
                set validate_repo_for_save__head_ref to ref_get(validate_repo_for_save__repo, validate_repo_for_save__head_target)
                if validate_repo_for_save__head_ref.id is nothing then
                    set validate_repo_for_save__has_commit to no
                    set validate_repo_for_save__has_branch to no
                    for each validate_repo_for_save__candidate in validate_repo_for_save__repo.objects
                        if is_record(validate_repo_for_save__candidate) and is_record(validate_repo_for_save__candidate.obj) and validate_repo_for_save__candidate.obj.type is OBJ_COMMIT then
                            set validate_repo_for_save__has_commit to yes
                        end
                    end
                    for each validate_repo_for_save__branch_ref in validate_repo_for_save__repo.refs
                        if is_record(validate_repo_for_save__branch_ref) and is_text(validate_repo_for_save__branch_ref.name) and starts_with(validate_repo_for_save__branch_ref.name, "refs/heads/") then
                            set validate_repo_for_save__has_branch to yes
                        end
                    end
                    // An unborn default branch is valid (for example a repository
                    // whose commits are retained only by tags), but a HEAD that
                    // names a missing branch must not be persisted once history
                    // or other branches exist.
                    if validate_repo_for_save__has_commit is yes and (validate_repo_for_save__head_target is not DEFAULT_HEAD or validate_repo_for_save__has_branch is yes) then
                        set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "HEAD points to a missing ref: " + validate_repo_for_save__head_target)
                    end
                end
            else if validate_repo_for_save__head_target is not "HEAD" then
                set validate_repo_for_save__head_obj to find_object(validate_repo_for_save__repo, validate_repo_for_save__head_target)
                if validate_repo_for_save__head_obj is nothing then
                    set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "HEAD points to a missing commit: " + short_id(validate_repo_for_save__head_target))
                else if validate_repo_for_save__head_obj.type is not OBJ_COMMIT then
                    set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "HEAD points to a non-commit object: " + short_id(validate_repo_for_save__head_target))
                end
            end
        end
        set validate_repo_for_save__index to validate_index(validate_repo_for_save__repo.index)
        if validate_repo_for_save__index.ok is no then
            set validate_repo_for_save__issues to push(validate_repo_for_save__issues, validate_repo_for_save__index.message)
        else
            for each validate_repo_for_save__index_entry in validate_repo_for_save__repo.index
                set validate_repo_for_save__index_target to find_object(validate_repo_for_save__repo, validate_repo_for_save__index_entry.id)
                if validate_repo_for_save__index_target is nothing then
                    set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Index references a missing blob: " + validate_repo_for_save__index_entry.path)
                else if validate_repo_for_save__index_target.type is not OBJ_BLOB then
                    set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Index references a non-blob: " + validate_repo_for_save__index_entry.path)
                end
            end
        end
        if not is_record(validate_repo_for_save__repo.rebase) then
            set validate_repo_for_save__issues to push(validate_repo_for_save__issues, "Rebase state must be an object.")
        end
        set validate_repo_for_save__message to ""
        if length(validate_repo_for_save__issues) > 0 then
            set validate_repo_for_save__message to validate_repo_for_save__issues[0]
        end
        give back {ok: length(validate_repo_for_save__issues) is 0, issues: validate_repo_for_save__issues, message: validate_repo_for_save__message}
    end

    to save_repo(save_repo__repo)
        set save_repo__checked to validate_repo_for_save(save_repo__repo)
        if save_repo__checked.ok is no then
            give back {ok: no, message: "Refusing to save invalid repository metadata: " + save_repo__checked.message}
        end
        set save_repo__paths to save_repo__repo.paths
        set save_repo__targets to metadata_targets(save_repo__paths)
        set save_repo__contents to map_put([], save_repo__paths.objects_path, serialize_objects(save_repo__repo))
        set save_repo__contents to map_put(save_repo__contents, save_repo__paths.refs_path, json.stringify(save_repo__repo.refs))
        set save_repo__contents to map_put(save_repo__contents, save_repo__paths.head_path, head_ref(save_repo__repo))
        set save_repo__contents to map_put(save_repo__contents, save_repo__paths.index_path, json.stringify(save_repo__repo.index))
        set save_repo__contents to map_put(save_repo__contents, save_repo__paths.rebase_path, json.stringify(save_repo__repo.rebase))
        set save_repo__snapshots to []
        for each save_repo__target in save_repo__targets
            set save_repo__existing to read_existing_text(save_repo__target.path)
            if save_repo__existing.ok is no then
                give back {ok: no, message: "Cannot snapshot existing metadata " + save_repo__target.path + ": " + save_repo__existing.message}
            end
            set save_repo__snapshots to push(save_repo__snapshots, {path: save_repo__target.path, kind: save_repo__target.kind, exists: save_repo__existing.exists, text: save_repo__existing.text})
            if save_repo__existing.exists is yes and metadata_valid(save_repo__target.kind, save_repo__existing.text) is yes then
                // Rollback copies are best effort: the primary save must still
                // proceed if a backup cannot be written.
                atomic_write_text(save_repo__target.path + BACKUP_SUFFIX, save_repo__existing.text)
            end
        end
        set save_repo__staged to []
        for each save_repo__target in save_repo__targets
            set save_repo__temporary to unique_temp_path(save_repo__target.path, "tmp")
            if save_repo__temporary is "" then
                for each save_repo__cleanup in save_repo__staged
                    remove_if_exists(save_repo__cleanup.temp)
                end
                give back {ok: no, message: "Cannot reserve a temporary path for " + save_repo__target.path}
            end
            try
                files.write(save_repo__temporary, map_get(save_repo__contents, save_repo__target.path))
            catch error of Error save_repo__write_problem
                remove_if_exists(save_repo__temporary)
                for each save_repo__cleanup in save_repo__staged
                    remove_if_exists(save_repo__cleanup.temp)
                end
                give back {ok: no, message: "Cannot stage metadata " + save_repo__target.path + ": " + save_repo__write_problem.message}
            end
            set save_repo__staged to push(save_repo__staged, {path: save_repo__target.path, temp: save_repo__temporary})
        end
        set save_repo__committed to []
        for each save_repo__item in save_repo__staged
            try
                files.rename(save_repo__item.temp, save_repo__item.path)
            catch error of Error save_repo__rename_problem
                for each save_repo__done in save_repo__committed
                    set save_repo__original to snapshot_for(save_repo__snapshots, save_repo__done.path)
                    if save_repo__original is nothing then
                        remove_if_exists(save_repo__done.path)
                    else if save_repo__original.exists is yes then
                        atomic_write_text(save_repo__done.path, save_repo__original.text)
                    else
                        remove_if_exists(save_repo__done.path)
                    end
                end
                for each save_repo__leftover in save_repo__staged
                    remove_if_exists(save_repo__leftover.temp)
                end
                give back {ok: no, message: "Cannot commit metadata " + save_repo__item.path + ": " + save_repo__rename_problem.message}
            end
            set save_repo__committed to push(save_repo__committed, save_repo__item)
        end
        // Once every primary file is in place, refresh the rollback copies so
        // they track the newest known-good snapshot rather than lagging one
        // save behind. Backup failures never fail the primary save.
        for each save_repo__target in save_repo__targets
            set save_repo__fresh to map_get(save_repo__contents, save_repo__target.path)
            if metadata_valid(save_repo__target.kind, save_repo__fresh) is yes then
                atomic_write_text(save_repo__target.path + BACKUP_SUFFIX, save_repo__fresh)
            end
        end
        give back {ok: yes, message: ""}
    end

    // Recover metadata files that disappeared entirely, provided a valid
    // rollback copy still exists. Missing primaries are treated like corrupt
    // primaries so a partially deleted repository can be brought back without
    // requiring the caller to restore files by hand.
    to restore_missing_backups(restore_missing_backups__root)
        set restore_missing_backups__paths to store_paths(restore_missing_backups__root)
        set restore_missing_backups__restored to []
        for each restore_missing_backups__target in metadata_targets(restore_missing_backups__paths)
            set restore_missing_backups__primary to read_existing_text(restore_missing_backups__target.path)
            if restore_missing_backups__primary.ok is yes and restore_missing_backups__primary.exists is no then
                set restore_missing_backups__backup to read_existing_text(restore_missing_backups__target.path + BACKUP_SUFFIX)
                if restore_missing_backups__backup.ok is yes and restore_missing_backups__backup.exists is yes then
                    if metadata_valid(restore_missing_backups__target.kind, restore_missing_backups__backup.text) is yes then
                        set restore_missing_backups__written to atomic_write_text(restore_missing_backups__target.path, restore_missing_backups__backup.text)
                        if restore_missing_backups__written.ok is yes then
                            set restore_missing_backups__restored to push(restore_missing_backups__restored, restore_missing_backups__target.kind)
                        end
                    end
                end
            end
        end
        give back restore_missing_backups__restored
    end

    to restore_invalid_backups(restore_invalid_backups__root, restore_invalid_backups__include_objects)
        set restore_invalid_backups__paths to store_paths(restore_invalid_backups__root)
        set restore_invalid_backups__restored to []
        for each restore_invalid_backups__target in metadata_targets(restore_invalid_backups__paths)
            set restore_invalid_backups__handle to yes
            if restore_invalid_backups__target.kind is "objects" and restore_invalid_backups__include_objects is no then
                set restore_invalid_backups__handle to no
            end
            if restore_invalid_backups__handle is yes then
                set restore_invalid_backups__primary to read_existing_text(restore_invalid_backups__target.path)
                if restore_invalid_backups__primary.ok is yes and restore_invalid_backups__primary.exists is yes then
                    if metadata_valid(restore_invalid_backups__target.kind, restore_invalid_backups__primary.text) is no then
                        set restore_invalid_backups__backup to read_existing_text(restore_invalid_backups__target.path + BACKUP_SUFFIX)
                        if restore_invalid_backups__backup.ok is yes and restore_invalid_backups__backup.exists is yes then
                            if metadata_valid(restore_invalid_backups__target.kind, restore_invalid_backups__backup.text) is yes then
                                set restore_invalid_backups__written to atomic_write_text(restore_invalid_backups__target.path, restore_invalid_backups__backup.text)
                                if restore_invalid_backups__written.ok is yes then
                                    set restore_invalid_backups__restored to push(restore_invalid_backups__restored, restore_invalid_backups__target.kind)
                                end
                            end
                        end
                    end
                end
            end
        end
        give back restore_invalid_backups__restored
    end

    to repair_root(repair_root__root)
        set repair_root__paths to store_paths(repair_root__root)
        if not files.exists(repair_root__paths.objects_path) then
            give back {ok: no, repaired: no, before: 0, after: 0, dropped: 0, message: "Not an app-lazygit repository: " + repair_root__root}
        end
        set repair_root__existing to read_existing_text(repair_root__paths.objects_path)
        if repair_root__existing.ok is no then
            give back {ok: no, repaired: no, before: 0, after: 0, dropped: 0, message: "Cannot read object database: " + repair_root__existing.message}
        end
        set repair_root__lines to []
        set repair_root__quarantine to []
        set repair_root__seen to []
        set repair_root__before to 0
        set repair_root__dropped to 0
        for each repair_root__raw in text.split(repair_root__existing.text, "\n")
            if trim(repair_root__raw) is not "" then
                set repair_root__before to repair_root__before + 1
                set repair_root__parsed to parse_object_line(trim(repair_root__raw))
                if repair_root__parsed.ok is no then
                    set repair_root__dropped to repair_root__dropped + 1
                    set repair_root__quarantine to push(repair_root__quarantine, repair_root__raw)
                else if repair_root__parsed.id is in repair_root__seen then
                    set repair_root__dropped to repair_root__dropped + 1
                    set repair_root__quarantine to push(repair_root__quarantine, repair_root__raw)
                else
                    set repair_root__seen to push(repair_root__seen, repair_root__parsed.id)
                    set repair_root__lines to push(repair_root__lines, repair_root__parsed.id + " " + json.stringify(repair_root__parsed.obj))
                end
            end
        end
        set repair_root__after to length(repair_root__lines)
        if repair_root__dropped is 0 then
            give back {ok: yes, repaired: no, before: repair_root__before, after: repair_root__after, dropped: 0, message: ""}
        end
        if length(repair_root__quarantine) > 0 then
            set repair_root__stamp to to_text(time.now().seconds)
            set repair_root__qpath to repair_root__paths.objects_path + QUARANTINE_MARKER + repair_root__stamp
            atomic_write_text(repair_root__qpath, join(repair_root__quarantine, "\n"))
        end
        set repair_root__written to atomic_write_text(repair_root__paths.objects_path, join(repair_root__lines, "\n"))
        if repair_root__written.ok is no then
            give back {ok: no, repaired: no, before: repair_root__before, after: repair_root__after, dropped: repair_root__dropped, message: repair_root__written.message}
        end
        give back {ok: yes, repaired: yes, before: repair_root__before, after: repair_root__after, dropped: repair_root__dropped, message: ""}
    end

    to restore_all_backups(restore_all_backups__root)
        set restore_all_backups__paths to store_paths(restore_all_backups__root)
        set restore_all_backups__restored to []
        for each restore_all_backups__target in metadata_targets(restore_all_backups__paths)
            set restore_all_backups__backup to read_existing_text(restore_all_backups__target.path + BACKUP_SUFFIX)
            if restore_all_backups__backup.ok is yes and restore_all_backups__backup.exists is yes then
                if metadata_valid(restore_all_backups__target.kind, restore_all_backups__backup.text) is yes then
                    set restore_all_backups__written to atomic_write_text(restore_all_backups__target.path, restore_all_backups__backup.text)
                    if restore_all_backups__written.ok is yes then
                        set restore_all_backups__restored to push(restore_all_backups__restored, restore_all_backups__target.kind)
                    end
                end
            end
        end
        give back restore_all_backups__restored
    end

    // Manual snapshot support mirrors what save_repo performs automatically:
    // refresh every valid primary into a .bak copy while leaving invalid or
    // absent primaries untouched so a good backup is never clobbered by a
    // corrupt live file.
    to create_backups(create_backups__root)
        set create_backups__targets to metadata_targets(store_paths(create_backups__root))
        set create_backups__written to []
        set create_backups__skipped to []
        set create_backups__issues to []
        for each create_backups__target in create_backups__targets
            set create_backups__primary to read_existing_text(create_backups__target.path)
            if create_backups__primary.ok is no then
                set create_backups__issues to push(create_backups__issues, create_backups__target.kind + ": " + create_backups__primary.message)
            else if create_backups__primary.exists is no then
                set create_backups__skipped to push(create_backups__skipped, create_backups__target.kind)
            else if metadata_valid(create_backups__target.kind, create_backups__primary.text) is no then
                set create_backups__issues to push(create_backups__issues, create_backups__target.kind + ": primary metadata is invalid")
            else
                set create_backups__saved to atomic_write_text(create_backups__target.path + BACKUP_SUFFIX, create_backups__primary.text)
                if create_backups__saved.ok is yes then
                    set create_backups__written to push(create_backups__written, create_backups__target.kind)
                else
                    set create_backups__issues to push(create_backups__issues, create_backups__target.kind + ": " + create_backups__saved.message)
                end
            end
        end
        set create_backups__message to ""
        if length(create_backups__issues) > 0 then
            set create_backups__message to create_backups__issues[0]
        end
        give back {ok: length(create_backups__issues) is 0, written: create_backups__written, skipped: create_backups__skipped, issues: create_backups__issues, message: create_backups__message}
    end

    to backup_status(backup_status__root)
        set backup_status__targets to metadata_targets(store_paths(backup_status__root))
        set backup_status__items to []
        for each backup_status__target in backup_status__targets
            set backup_status__primary to read_existing_text(backup_status__target.path)
            set backup_status__backup to read_existing_text(backup_status__target.path + BACKUP_SUFFIX)
            set backup_status__primary_present to backup_status__primary.ok is yes and backup_status__primary.exists is yes
            set backup_status__backup_present to backup_status__backup.ok is yes and backup_status__backup.exists is yes
            set backup_status__backup_valid to no
            if backup_status__backup_present is yes then
                set backup_status__backup_valid to metadata_valid(backup_status__target.kind, backup_status__backup.text)
            end
            set backup_status__items to push(backup_status__items, {kind: backup_status__target.kind, path: backup_status__target.path, backup_path: backup_status__target.path + BACKUP_SUFFIX, primary: backup_status__primary_present, backup: backup_status__backup_present, valid: backup_status__backup_valid})
        end
        give back backup_status__items
    end

    to cli_backup(cli_backup__root)
        set cli_backup__result to create_backups(cli_backup__root)
        if cli_backup__result.ok is no then
            give back {ok: no, output: "", changed: length(cli_backup__result.written) > 0, written: cli_backup__result.written, skipped: cli_backup__result.skipped, issues: cli_backup__result.issues, message: cli_backup__result.message}
        end
        set cli_backup__text to "Backed up " + to_text(length(cli_backup__result.written)) + " metadata files"
        if length(cli_backup__result.written) > 0 then
            set cli_backup__text to cli_backup__text + ": " + join(cli_backup__result.written, ", ")
        end
        if length(cli_backup__result.skipped) > 0 then
            set cli_backup__text to cli_backup__text + ". Missing: " + join(cli_backup__result.skipped, ", ")
        end
        give back {ok: yes, output: cli_backup__text + ".", changed: length(cli_backup__result.written) > 0, written: cli_backup__result.written, skipped: cli_backup__result.skipped, issues: [], message: ""}
    end

    to cli_backups(cli_backups__root, cli_backups__options)
        set cli_backups__items to backup_status(cli_backups__root)
        if cli_backups__options.json is yes then
            give back {ok: yes, output: json.stringify(cli_backups__items), changed: no, message: ""}
        end
        set cli_backups__lines to []
        for each cli_backups__item in cli_backups__items
            set cli_backups__state to "missing"
            if cli_backups__item.backup is yes then
                if cli_backups__item.valid is yes then
                    set cli_backups__state to "valid"
                else
                    set cli_backups__state to "invalid"
                end
            end
            set cli_backups__primary_state to "missing"
            if cli_backups__item.primary is yes then
                set cli_backups__primary_state to "present"
            end
            set cli_backups__lines to push(cli_backups__lines, cli_backups__item.kind + "  primary=" + cli_backups__primary_state + "  backup=" + cli_backups__state)
        end
        give back {ok: yes, output: join(cli_backups__lines, "\n"), changed: no, message: ""}
    end

    to merge_kind_lists(merge_kind_lists__base, merge_kind_lists__extra)
        set merge_kind_lists__merged to merge_kind_lists__base
        for each merge_kind_lists__kind in merge_kind_lists__extra
            if not (merge_kind_lists__kind is in merge_kind_lists__merged) then
                set merge_kind_lists__merged to push(merge_kind_lists__merged, merge_kind_lists__kind)
            end
        end
        give back merge_kind_lists__merged
    end

    // ---- cooperative repository lock ---------------------------------------

    to new_lock_token(new_lock_token__repo)
        set new_lock_token__now to time.now()
        set new_lock_token__seed to ""
        if is_record(new_lock_token__repo) and is_record(new_lock_token__repo.paths) then
            set new_lock_token__seed to new_lock_token__repo.paths.base
        end
        give back "pid-" + to_text(current_pid("/proc")) + "-" + to_text(new_lock_token__now.seconds) + "-" + to_text(new_lock_token__now.nanoseconds) + "-" + new_lock_token__seed
    end

    to lock_status(lock_status__repo, lock_status__stale_age)
        set lock_status__path to ""
        if is_record(lock_status__repo) and is_record(lock_status__repo.paths) then
            set lock_status__path to lock_status__repo.paths.lock_path
        end
        if lock_status__path is "" or not files.exists(lock_status__path) then
            give back {locked: no, stale: no, corrupt: no, age: 0, payload: nothing, message: "No lock present."}
        end
        set lock_status__raw to read_existing_text(lock_status__path)
        if lock_status__raw.ok is no then
            give back {locked: yes, stale: yes, corrupt: yes, age: 0, payload: nothing, message: "Lock is unreadable: " + lock_status__raw.message}
        end
        set lock_status__payload to nothing
        try
            set lock_status__payload to json.parse(trim(lock_status__raw.text))
        catch error
            give back {locked: yes, stale: yes, corrupt: yes, age: 0, payload: nothing, message: "Lock is not valid JSON."}
        end
        if not is_record(lock_status__payload) then
            give back {locked: yes, stale: yes, corrupt: yes, age: 0, payload: nothing, message: "Lock payload is not an object."}
        end
        if not is_number(lock_status__payload.pid) or not is_text(lock_status__payload.token) or not is_number(lock_status__payload.time) then
            give back {locked: yes, stale: yes, corrupt: yes, age: 0, payload: lock_status__payload, message: "Lock payload is missing required fields."}
        end
        set lock_status__threshold to LOCK_STALE_AGE
        if is_number(lock_status__stale_age) and lock_status__stale_age > 0 then
            set lock_status__threshold to floor(lock_status__stale_age)
        end
        set lock_status__age to time.now().seconds - floor(lock_status__payload.time)
        if lock_status__age < 0 then
            set lock_status__age to 0
        end
        set lock_status__stale to lock_status__age >= lock_status__threshold
        set lock_status__message to ""
        if process_alive(lock_status__payload.pid, "/proc") is no then
            set lock_status__stale to yes
            set lock_status__message to "Lock owner process " + to_text(floor(lock_status__payload.pid)) + " is no longer running."
        end
        give back {locked: yes, stale: lock_status__stale, corrupt: no, age: lock_status__age, payload: lock_status__payload, message: lock_status__message}
    end

    to lock_info(lock_info__repo)
        give back lock_status(lock_info__repo, LOCK_STALE_AGE)
    end

    to acquire_lock_aged(acquire_lock_aged__repo, acquire_lock_aged__stale_age)
        set acquire_lock_aged__status to lock_status(acquire_lock_aged__repo, acquire_lock_aged__stale_age)
        if acquire_lock_aged__status.locked is yes then
            if acquire_lock_aged__status.stale is no then
                set acquire_lock_aged__owner to acquire_lock_aged__status.payload
                if is_record(acquire_lock_aged__owner) then
                    give back {ok: no, token: "", status: acquire_lock_aged__status, message: "Repository is locked by process " + to_text(acquire_lock_aged__owner.pid) + " (age " + to_text(acquire_lock_aged__status.age) + "s)."}
                end
                give back {ok: no, token: "", status: acquire_lock_aged__status, message: "Repository is locked."}
            end
        end
        set acquire_lock_aged__token to new_lock_token(acquire_lock_aged__repo)
        set acquire_lock_aged__payload to {pid: current_pid("/proc"), token: acquire_lock_aged__token, time: time.now().seconds}
        set acquire_lock_aged__written to atomic_write_text(acquire_lock_aged__repo.paths.lock_path, json.stringify(acquire_lock_aged__payload))
        if acquire_lock_aged__written.ok is no then
            give back {ok: no, token: "", status: acquire_lock_aged__status, message: "Cannot acquire repository lock: " + acquire_lock_aged__written.message}
        end
        set acquire_lock_aged__verify to lock_status(acquire_lock_aged__repo, acquire_lock_aged__stale_age)
        if not is_record(acquire_lock_aged__verify.payload) then
            give back {ok: no, token: "", status: acquire_lock_aged__verify, message: "Cannot verify repository lock."}
        end
        if acquire_lock_aged__verify.payload.token is not acquire_lock_aged__token then
            give back {ok: no, token: "", status: acquire_lock_aged__verify, message: "Repository lock was taken by another process."}
        end
        give back {ok: yes, token: acquire_lock_aged__token, status: acquire_lock_aged__verify, message: ""}
    end

    to acquire_lock(acquire_lock__repo)
        give back acquire_lock_aged(acquire_lock__repo, LOCK_STALE_AGE)
    end

    to release_lock(release_lock__repo)
        if not is_record(release_lock__repo) or not is_record(release_lock__repo.paths) then
            give back no
        end
        give back remove_if_exists(release_lock__repo.paths.lock_path)
    end

    to release_lock_owned(release_lock_owned__repo, release_lock_owned__token)
        set release_lock_owned__status to lock_status(release_lock_owned__repo, LOCK_STALE_AGE)
        if release_lock_owned__status.locked is no then
            give back no
        end
        if not is_record(release_lock_owned__status.payload) then
            give back no
        end
        if release_lock_owned__status.payload.token is not release_lock_owned__token then
            give back no
        end
        give back remove_if_exists(release_lock_owned__repo.paths.lock_path)
    end

    to refresh_lock(refresh_lock__repo, refresh_lock__token)
        set refresh_lock__status to lock_status(refresh_lock__repo, LOCK_STALE_AGE)
        if refresh_lock__status.locked is no then
            give back no
        end
        if not is_record(refresh_lock__status.payload) then
            give back no
        end
        if refresh_lock__status.payload.token is not refresh_lock__token then
            give back no
        end
        set refresh_lock__payload to {pid: current_pid("/proc"), token: refresh_lock__token, time: time.now().seconds}
        set refresh_lock__written to atomic_write_text(refresh_lock__repo.paths.lock_path, json.stringify(refresh_lock__payload))
        give back refresh_lock__written.ok
    end

    to load_repo(load_repo__root)
        set load_repo__paths to store_paths(load_repo__root)
        if not files.exists(load_repo__paths.objects_path) then
            give back {ok: no, repo: nothing, message: "Not an app-lazygit repository: " + load_repo__root}
        end
        set load_repo__repo to new_repo(load_repo__root)
        set load_repo__object_text to ""
        try
            set load_repo__object_text to files.read(load_repo__paths.objects_path)
        catch error of Error load_repo__problem
            give back {ok: no, repo: nothing, message: "Cannot read object database: " + load_repo__problem.message}
        end
        set load_repo__objects to []
        set load_repo__object_ids to []
        if trim(load_repo__object_text) is not "" then
            for each load_repo__line in files.lines(load_repo__paths.objects_path)
                if trim(load_repo__line) is not "" then
                    set load_repo__parsed to parse_object_line(load_repo__line)
                    if load_repo__parsed.ok is no then
                        give back {ok: no, repo: nothing, message: "Corrupt object database: " + load_repo__parsed.message}
                    end
                    if load_repo__parsed.id is in load_repo__object_ids then
                        give back {ok: no, repo: nothing, message: "Corrupt object database: duplicate object id " + short_id(load_repo__parsed.id)}
                    end
                    set load_repo__object_ids to push(load_repo__object_ids, load_repo__parsed.id)
                    set load_repo__objects to push(load_repo__objects, {id: load_repo__parsed.id, obj: load_repo__parsed.obj})
                end
            end
        end
        set load_repo__repo.objects to load_repo__objects
        set load_repo__refs to []
        if files.exists(load_repo__paths.refs_path) then
            set load_repo__ref_text to ""
            try
                set load_repo__ref_text to trim(files.read(load_repo__paths.refs_path))
            catch error of Error load_repo__ref_problem
                give back {ok: no, repo: nothing, message: "Cannot read refs file: " + load_repo__ref_problem.message}
            end
            if load_repo__ref_text is not "" then
                try
                    set load_repo__refs to json.parse(load_repo__ref_text)
                catch error
                    give back {ok: no, repo: nothing, message: "Refs file is not valid JSON."}
                end
                set load_repo__refs_checked to validate_refs(load_repo__refs)
                if load_repo__refs_checked.ok is no then
                    give back {ok: no, repo: nothing, message: "Invalid refs file: " + load_repo__refs_checked.message}
                end
            end
        end
        set load_repo__repo.refs to load_repo__refs
        set load_repo__head to DEFAULT_HEAD
        if files.exists(load_repo__paths.head_path) then
            set load_repo__head_text to ""
            try
                set load_repo__head_text to trim(files.read(load_repo__paths.head_path))
            catch error of Error load_repo__head_problem
                give back {ok: no, repo: nothing, message: "Cannot read head file: " + load_repo__head_problem.message}
            end
            if load_repo__head_text is not "" then
                set load_repo__head to load_repo__head_text
            end
        end
        set load_repo__repo.head to load_repo__head
        set load_repo__index to []
        if files.exists(load_repo__paths.index_path) then
            set load_repo__index_text to ""
            try
                set load_repo__index_text to trim(files.read(load_repo__paths.index_path))
            catch error of Error load_repo__index_problem
                give back {ok: no, repo: nothing, message: "Cannot read index file: " + load_repo__index_problem.message}
            end
            if load_repo__index_text is not "" then
                try
                    set load_repo__index to json.parse(load_repo__index_text)
                catch error
                    give back {ok: no, repo: nothing, message: "Index file is not valid JSON."}
                end
                set load_repo__index_checked to validate_index(load_repo__index)
                if load_repo__index_checked.ok is no then
                    give back {ok: no, repo: nothing, message: "Invalid index file: " + load_repo__index_checked.message}
                end
            end
        end
        set load_repo__repo.index to load_repo__index
        set load_repo__rebase to inactive_rebase()
        if files.exists(load_repo__paths.rebase_path) then
            set load_repo__rebase_text to ""
            try
                set load_repo__rebase_text to trim(files.read(load_repo__paths.rebase_path))
            catch error of Error load_repo__rebase_problem
                give back {ok: no, repo: nothing, message: "Cannot read rebase file: " + load_repo__rebase_problem.message}
            end
            if load_repo__rebase_text is not "" then
                try
                    set load_repo__rebase to json.parse(load_repo__rebase_text)
                catch error
                    set load_repo__rebase to inactive_rebase()
                end
            end
        end
        set load_repo__repo.rebase to normalize_rebase_state(load_repo__rebase)
        set load_repo__worktree to []
        if is_directory(load_repo__root) then
            set load_repo__scanned to load_worktree(load_repo__root)
            if load_repo__scanned.ok is yes then
                set load_repo__worktree to load_repo__scanned.files
            end
        end
        set load_repo__repo.worktree to load_repo__worktree
        give back {ok: yes, repo: load_repo__repo, message: ""}
    end

    to init_repo(init_repo__root)
        if is_blank_text(init_repo__root) then
            give back {ok: no, repo: nothing, created: no, message: "Repository root must be non-empty text."}
        end
        set init_repo__paths to store_paths(init_repo__root)
        set init_repo__created to no
        try
            if not files.exists(init_repo__paths.objects_path) then
                files.write(init_repo__paths.objects_path, "")
                set init_repo__created to yes
            end
            if not files.exists(init_repo__paths.refs_path) then
                files.write(init_repo__paths.refs_path, "[]")
                set init_repo__created to yes
            end
            if not files.exists(init_repo__paths.head_path) then
                files.write(init_repo__paths.head_path, DEFAULT_HEAD)
                set init_repo__created to yes
            end
            if not files.exists(init_repo__paths.index_path) then
                files.write(init_repo__paths.index_path, "[]")
                set init_repo__created to yes
            end
            if not files.exists(init_repo__paths.rebase_path) then
                files.write(init_repo__paths.rebase_path, json.stringify(inactive_rebase()))
                set init_repo__created to yes
            end
        catch error of Error init_repo__problem
            give back {ok: no, repo: nothing, created: init_repo__created, message: "Cannot initialize repository at " + init_repo__root + ": " + init_repo__problem.message}
        end
        set init_repo__loaded to load_repo(init_repo__root)
        if init_repo__loaded.ok is no then
            give back {ok: no, repo: nothing, created: init_repo__created, message: init_repo__loaded.message}
        end
        give back {ok: yes, repo: init_repo__loaded.repo, created: init_repo__created, message: ""}
    end

    to repo_exists(repo_exists__root)
        if not is_text(repo_exists__root) then
            give back no
        end
        give back files.exists(store_paths(repo_exists__root).objects_path)
    end

    to remove_repo(remove_repo__root)
        set remove_repo__paths to store_paths(remove_repo__root)
        for each remove_repo__target in [remove_repo__paths.objects_path, remove_repo__paths.refs_path, remove_repo__paths.head_path, remove_repo__paths.index_path, remove_repo__paths.rebase_path, remove_repo__paths.lock_path]
            remove_if_exists(remove_repo__target)
            remove_if_exists(remove_repo__target + BACKUP_SUFFIX)
        end
        set remove_repo__parent to path_parent(remove_repo__paths.base)
        set remove_repo__prefix to path_name(remove_repo__paths.base)
        set remove_repo__parent_text to to_text(remove_repo__parent)
        set remove_repo__prefix_text to to_text(remove_repo__prefix)
        if remove_repo__parent_text is not "" and remove_repo__prefix_text is not "" then
            try
                set remove_repo__names to path.list(remove_repo__parent_text)
            catch error of Error remove_repo__list_problem
                set remove_repo__names to []
            end
            for each remove_repo__name in remove_repo__names
                set remove_repo__name_text to to_text(remove_repo__name)
                if remove_repo__name_text is remove_repo__prefix_text or starts_with(remove_repo__name_text, remove_repo__prefix_text + "-") or starts_with(remove_repo__name_text, remove_repo__prefix_text + ".") then
                    remove_if_exists(join_path(remove_repo__parent_text, remove_repo__name_text))
                end
            end
        end
        give back {ok: yes, root: remove_repo__root, message: ""}
    end

    // ---- integrity checking -------------------------------------------------

    to object_is_type(object_is_type__repo, object_is_type__id, object_is_type__type)
        if is_blank_text(object_is_type__id) then
            give back no
        end
        set object_is_type__obj to find_object(object_is_type__repo, object_is_type__id)
        if object_is_type__obj is nothing then
            give back no
        end
        give back object_is_type__obj.type is object_is_type__type
    end

    to fsck_repo(fsck_repo__repo)
        set fsck_repo__issues to []
        set fsck_repo__seen to []
        for each fsck_repo__item in fsck_repo__repo.objects
            if fsck_repo__item.id is in fsck_repo__seen then
                set fsck_repo__issues to push(fsck_repo__issues, "Duplicate object id: " + short_id(fsck_repo__item.id))
            end
            set fsck_repo__seen to push(fsck_repo__seen, fsck_repo__item.id)
            set fsck_repo__checked to object_valid(fsck_repo__item.obj)
            if fsck_repo__checked.ok is no then
                set fsck_repo__issues to push(fsck_repo__issues, "Invalid object " + short_id(fsck_repo__item.id) + ": " + fsck_repo__checked.message)
            else if object_id(fsck_repo__item.obj) is not fsck_repo__item.id then
                set fsck_repo__issues to push(fsck_repo__issues, "Object id mismatch: " + short_id(fsck_repo__item.id))
            else if fsck_repo__item.obj.type is OBJ_TREE then
                for each fsck_repo__entry in fsck_repo__item.obj.entries
                    if not object_is_type(fsck_repo__repo, fsck_repo__entry.id, OBJ_BLOB) then
                        set fsck_repo__issues to push(fsck_repo__issues, "Tree " + short_id(fsck_repo__item.id) + " references missing blob: " + fsck_repo__entry.path)
                    end
                end
            else if fsck_repo__item.obj.type is OBJ_COMMIT then
                if not object_is_type(fsck_repo__repo, fsck_repo__item.obj.tree, OBJ_TREE) then
                    set fsck_repo__issues to push(fsck_repo__issues, "Commit " + short_id(fsck_repo__item.id) + " references missing tree.")
                end
                for each fsck_repo__parent in fsck_repo__item.obj.parents
                    if not object_is_type(fsck_repo__repo, fsck_repo__parent, OBJ_COMMIT) then
                        set fsck_repo__issues to push(fsck_repo__issues, "Commit " + short_id(fsck_repo__item.id) + " references missing parent: " + short_id(fsck_repo__parent))
                    end
                end
            end
        end
        set fsck_repo__ref_names to []
        for each fsck_repo__ref in fsck_repo__repo.refs
            set fsck_repo__ref_checked to valid_ref_entry(fsck_repo__ref)
            if fsck_repo__ref_checked.ok is no then
                set fsck_repo__issues to push(fsck_repo__issues, "Invalid ref entry: " + fsck_repo__ref_checked.message)
            else
                if fsck_repo__ref.name is in fsck_repo__ref_names then
                    set fsck_repo__issues to push(fsck_repo__issues, "Duplicate ref name: " + fsck_repo__ref.name)
                end
                set fsck_repo__ref_names to push(fsck_repo__ref_names, fsck_repo__ref.name)
                if not starts_with(fsck_repo__ref.name, "refs/") then
                    set fsck_repo__issues to push(fsck_repo__issues, "Ref name is not under refs/: " + fsck_repo__ref.name)
                end
                if not object_is_type(fsck_repo__repo, fsck_repo__ref.id, OBJ_COMMIT) then
                    set fsck_repo__issues to push(fsck_repo__issues, "Ref " + fsck_repo__ref.name + " points to a missing commit: " + short_id(fsck_repo__ref.id))
                end
            end
        end
        set fsck_repo__target to head_ref(fsck_repo__repo)
        if starts_with(fsck_repo__target, "refs/") then
            set fsck_repo__head_ref to ref_get(fsck_repo__repo, fsck_repo__target)
            if fsck_repo__head_ref.id is nothing then
                set fsck_repo__has_commit to no
                for each fsck_repo__item in fsck_repo__repo.objects
                    if fsck_repo__item.obj.type is OBJ_COMMIT then
                        set fsck_repo__has_commit to yes
                    end
                end
                if fsck_repo__has_commit is yes then
                    set fsck_repo__issues to push(fsck_repo__issues, "HEAD points to a missing ref: " + fsck_repo__target)
                end
            end
        else if fsck_repo__target is not DEFAULT_HEAD and fsck_repo__target is not "HEAD" then
            if not object_is_type(fsck_repo__repo, fsck_repo__target, OBJ_COMMIT) then
                set fsck_repo__issues to push(fsck_repo__issues, "HEAD points to a missing commit: " + short_id(fsck_repo__target))
            end
        end
        set fsck_repo__index_paths to []
        for each fsck_repo__entry in fsck_repo__repo.index
            set fsck_repo__entry_checked to tree_entry_valid(fsck_repo__entry)
            if fsck_repo__entry_checked.ok is no then
                set fsck_repo__issues to push(fsck_repo__issues, "Invalid index entry: " + fsck_repo__entry_checked.message)
            else
                if fsck_repo__entry.path is in fsck_repo__index_paths then
                    set fsck_repo__issues to push(fsck_repo__issues, "Duplicate index path: " + fsck_repo__entry.path)
                end
                set fsck_repo__index_paths to push(fsck_repo__index_paths, fsck_repo__entry.path)
                if not object_is_type(fsck_repo__repo, fsck_repo__entry.id, OBJ_BLOB) then
                    set fsck_repo__issues to push(fsck_repo__issues, "Index references a missing blob: " + fsck_repo__entry.path)
                end
            end
        end
        if is_record(fsck_repo__repo.rebase) then
            if fsck_repo__repo.rebase.active is yes then
                if fsck_repo__repo.rebase.head is not nothing then
                    if not object_is_type(fsck_repo__repo, fsck_repo__repo.rebase.head, OBJ_COMMIT) then
                        set fsck_repo__issues to push(fsck_repo__issues, "Rebase head references a missing commit.")
                    end
                end
                if is_not_blank(fsck_repo__repo.rebase.base) then
                    if not object_is_type(fsck_repo__repo, fsck_repo__repo.rebase.base, OBJ_COMMIT) then
                        set fsck_repo__issues to push(fsck_repo__issues, "Rebase base references a missing commit.")
                    end
                end
                if is_list(fsck_repo__repo.rebase.todo) then
                    set fsck_repo__todo_ids to []
                    for each fsck_repo__command in fsck_repo__repo.rebase.todo
                        if not is_record(fsck_repo__command) then
                            set fsck_repo__issues to push(fsck_repo__issues, "Rebase todo entry must be an object.")
                        else if not object_is_type(fsck_repo__repo, fsck_repo__command.id, OBJ_COMMIT) then
                            set fsck_repo__issues to push(fsck_repo__issues, "Rebase todo references a missing commit: " + short_id(fsck_repo__command.id))
                        else
                            if fsck_repo__command.id is in fsck_repo__todo_ids then
                                set fsck_repo__issues to push(fsck_repo__issues, "Rebase todo lists a duplicate commit: " + short_id(fsck_repo__command.id))
                            end
                            set fsck_repo__todo_ids to push(fsck_repo__todo_ids, fsck_repo__command.id)
                        end
                    end
                end
                if is_list(fsck_repo__repo.rebase.mapping) then
                    for each fsck_repo__mapping in fsck_repo__repo.rebase.mapping
                        if not is_record(fsck_repo__mapping) then
                            set fsck_repo__issues to push(fsck_repo__issues, "Rebase mapping entry must be an object.")
                        else if is_text(fsck_repo__mapping.value) and fsck_repo__mapping.value is not "" then
                            if not object_is_type(fsck_repo__repo, fsck_repo__mapping.value, OBJ_COMMIT) then
                                set fsck_repo__issues to push(fsck_repo__issues, "Rebase mapping references a missing commit: " + short_id(fsck_repo__mapping.value))
                            end
                        end
                    end
                end
            end
        end
        set fsck_repo__message to ""
        if length(fsck_repo__issues) > 0 then
            set fsck_repo__message to fsck_repo__issues[0]
        end
        give back {ok: length(fsck_repo__issues) is 0, issues: fsck_repo__issues, objects: length(fsck_repo__repo.objects), refs: length(fsck_repo__repo.refs), index: length(fsck_repo__repo.index), message: fsck_repo__message}
    end

    to collect_reachable(collect_reachable__repo)
        set collect_reachable__pending to []
        set collect_reachable__head to head_commit(collect_reachable__repo)
        if collect_reachable__head.id is not nothing then
            set collect_reachable__pending to push(collect_reachable__pending, collect_reachable__head.id)
        end
        for each collect_reachable__ref in collect_reachable__repo.refs
            if is_text(collect_reachable__ref.id) and collect_reachable__ref.id is not "" then
                set collect_reachable__pending to push(collect_reachable__pending, collect_reachable__ref.id)
            end
        end
        for each collect_reachable__entry in collect_reachable__repo.index
            if is_text(collect_reachable__entry.id) and collect_reachable__entry.id is not "" then
                set collect_reachable__pending to push(collect_reachable__pending, collect_reachable__entry.id)
            end
        end
        set collect_reachable__seen to []
        set collect_reachable__missing to []
        while length(collect_reachable__pending) > 0
            set collect_reachable__current to collect_reachable__pending[length(collect_reachable__pending) - 1]
            set collect_reachable__pending to take(collect_reachable__pending, length(collect_reachable__pending) - 1)
            if not (collect_reachable__current is in collect_reachable__seen) then
                set collect_reachable__seen to push(collect_reachable__seen, collect_reachable__current)
                set collect_reachable__read to read_object(collect_reachable__repo, collect_reachable__current)
                if collect_reachable__read.ok is no then
                    set collect_reachable__missing to push(collect_reachable__missing, collect_reachable__current)
                else if collect_reachable__read.obj.type is OBJ_COMMIT then
                    set collect_reachable__pending to push(collect_reachable__pending, collect_reachable__read.obj.tree)
                    for each collect_reachable__parent in collect_reachable__read.obj.parents
                        set collect_reachable__pending to push(collect_reachable__pending, collect_reachable__parent)
                    end
                else if collect_reachable__read.obj.type is OBJ_TREE then
                    for each collect_reachable__tree_entry in collect_reachable__read.obj.entries
                        set collect_reachable__pending to push(collect_reachable__pending, collect_reachable__tree_entry.id)
                    end
                end
            end
        end
        set collect_reachable__message to ""
        if length(collect_reachable__missing) > 0 then
            set collect_reachable__message to "Cannot reach object: " + short_id(collect_reachable__missing[0])
        end
        give back {ok: length(collect_reachable__missing) is 0, ids: collect_reachable__seen, missing: collect_reachable__missing, message: collect_reachable__message}
    end

    to gc_repo(gc_repo__repo, gc_repo__dry_run)
        set gc_repo__reachable to collect_reachable(gc_repo__repo)
        if gc_repo__reachable.ok is no then
            give back {ok: no, repo: gc_repo__repo, dry_run: gc_repo__dry_run, before: length(gc_repo__repo.objects), after: length(gc_repo__repo.objects), removed: 0, removed_ids: [], message: "Refusing to collect garbage: " + gc_repo__reachable.message}
        end
        set gc_repo__kept to []
        set gc_repo__keep_seen to []
        set gc_repo__removed_ids to []
        for each gc_repo__item in gc_repo__repo.objects
            if (gc_repo__item.id is in gc_repo__reachable.ids) and not (gc_repo__item.id is in gc_repo__keep_seen) then
                set gc_repo__keep_seen to push(gc_repo__keep_seen, gc_repo__item.id)
                set gc_repo__kept to push(gc_repo__kept, gc_repo__item)
            else
                set gc_repo__removed_ids to push(gc_repo__removed_ids, gc_repo__item.id)
            end
        end
        set gc_repo__before to length(gc_repo__repo.objects)
        set gc_repo__after to length(gc_repo__kept)
        if gc_repo__dry_run is yes then
            give back {ok: yes, repo: gc_repo__repo, dry_run: yes, before: gc_repo__before, after: gc_repo__after, removed: gc_repo__before - gc_repo__after, removed_ids: gc_repo__removed_ids, message: ""}
        end
        set gc_repo__next to gc_repo__repo
        set gc_repo__next.objects to gc_repo__kept
        set gc_repo__saved to save_repo(gc_repo__next)
        if gc_repo__saved.ok is no then
            give back {ok: no, repo: gc_repo__repo, dry_run: no, before: gc_repo__before, after: gc_repo__after, removed: 0, removed_ids: gc_repo__removed_ids, message: gc_repo__saved.message}
        end
        give back {ok: yes, repo: gc_repo__next, dry_run: no, before: gc_repo__before, after: gc_repo__after, removed: gc_repo__before - gc_repo__after, removed_ids: gc_repo__removed_ids, message: ""}
    end

    to load_repo_recovering(load_repo_recovering__root)
        set load_repo_recovering__missing to restore_missing_backups(load_repo_recovering__root)
        set load_repo_recovering__first to load_repo(load_repo_recovering__root)
        set load_repo_recovering__first_message to load_repo_recovering__first.message
        if load_repo_recovering__first.ok is yes then
            set load_repo_recovering__first_checked to fsck_repo(load_repo_recovering__first.repo)
            if load_repo_recovering__first_checked.ok is yes then
                if length(load_repo_recovering__missing) > 0 then
                    give back {ok: yes, repo: load_repo_recovering__first.repo, recovered: yes, repaired: no, restored: load_repo_recovering__missing, message: ""}
                end
                give back {ok: yes, repo: load_repo_recovering__first.repo, recovered: no, repaired: no, restored: [], message: ""}
            end
            set load_repo_recovering__first_message to load_repo_recovering__first_checked.message
        end
        set load_repo_recovering__restored to restore_invalid_backups(load_repo_recovering__root, no)
        set load_repo_recovering__restored to merge_kind_lists(load_repo_recovering__missing, load_repo_recovering__restored)
        set load_repo_recovering__repaired to {ok: yes, repaired: no, before: 0, after: 0, dropped: 0, message: ""}
        set load_repo_recovering__paths to store_paths(load_repo_recovering__root)
        set load_repo_recovering__objects to read_existing_text(load_repo_recovering__paths.objects_path)
        if load_repo_recovering__objects.ok is yes and load_repo_recovering__objects.exists is yes then
            if metadata_valid("objects", load_repo_recovering__objects.text) is no then
                set load_repo_recovering__repaired to repair_root(load_repo_recovering__root)
            end
        end
        set load_repo_recovering__second to load_repo(load_repo_recovering__root)
        if load_repo_recovering__second.ok is yes then
            set load_repo_recovering__second_checked to fsck_repo(load_repo_recovering__second.repo)
            if load_repo_recovering__second_checked.ok is yes then
                give back {ok: yes, repo: load_repo_recovering__second.repo, recovered: yes, repaired: load_repo_recovering__repaired.repaired, restored: load_repo_recovering__restored, message: load_repo_recovering__first_message}
            end
        end
        set load_repo_recovering__forced to restore_all_backups(load_repo_recovering__root)
        set load_repo_recovering__restored to merge_kind_lists(load_repo_recovering__restored, load_repo_recovering__forced)
        set load_repo_recovering__third to load_repo(load_repo_recovering__root)
        if load_repo_recovering__third.ok is yes then
            set load_repo_recovering__third_checked to fsck_repo(load_repo_recovering__third.repo)
            if load_repo_recovering__third_checked.ok is yes then
                give back {ok: yes, repo: load_repo_recovering__third.repo, recovered: yes, repaired: load_repo_recovering__repaired.repaired, restored: load_repo_recovering__restored, message: load_repo_recovering__first_message}
            end
        end
        if load_repo_recovering__third.ok is yes then
            give back {ok: yes, repo: load_repo_recovering__third.repo, recovered: yes, repaired: load_repo_recovering__repaired.repaired, restored: load_repo_recovering__restored, message: load_repo_recovering__third_checked.message}
        end
        if load_repo_recovering__second.ok is yes then
            give back {ok: yes, repo: load_repo_recovering__second.repo, recovered: yes, repaired: load_repo_recovering__repaired.repaired, restored: load_repo_recovering__restored, message: load_repo_recovering__second_checked.message}
        end
        if load_repo_recovering__first.ok is yes then
            give back {ok: yes, repo: load_repo_recovering__first.repo, recovered: no, repaired: load_repo_recovering__repaired.repaired, restored: load_repo_recovering__restored, message: load_repo_recovering__first_message}
        end
        give back {ok: no, repo: nothing, recovered: no, repaired: load_repo_recovering__repaired.repaired, restored: load_repo_recovering__restored, message: load_repo_recovering__third.message}
    end

    // ---- commit graph -------------------------------------------------------

    to collect_commits(collect_commits__repo, collect_commits__starts)
        set collect_commits__stack to []
        for each collect_commits__start in collect_commits__starts
            if is_text(collect_commits__start) and collect_commits__start is not "" then
                set collect_commits__stack to push(collect_commits__stack, collect_commits__start)
            end
        end
        set collect_commits__seen to []
        set collect_commits__commits to []
        set collect_commits__missing to []
        while length(collect_commits__stack) > 0
            set collect_commits__current to collect_commits__stack[length(collect_commits__stack) - 1]
            set collect_commits__stack to take(collect_commits__stack, length(collect_commits__stack) - 1)
            if not (collect_commits__current is in collect_commits__seen) then
                set collect_commits__seen to push(collect_commits__seen, collect_commits__current)
                set collect_commits__read to read_commit(collect_commits__repo, collect_commits__current)
                if collect_commits__read.ok is no then
                    set collect_commits__missing to push(collect_commits__missing, collect_commits__current)
                else
                    set collect_commits__commit to {id: collect_commits__current, tree: collect_commits__read.commit.tree, parents: collect_commits__read.commit.parents, author: collect_commits__read.commit.author, committer: collect_commits__read.commit.committer, message: collect_commits__read.commit.message}
                    set collect_commits__commits to push(collect_commits__commits, collect_commits__commit)
                    for each collect_commits__parent in collect_commits__commit.parents
                        if not (collect_commits__parent is in collect_commits__seen) then
                            set collect_commits__stack to push(collect_commits__stack, collect_commits__parent)
                        end
                    end
                end
            end
        end
        give back {ok: yes, commits: collect_commits__commits, missing: collect_commits__missing, message: ""}
    end

    to graph_starts(graph_starts__repo)
        set graph_starts__starts to []
        set graph_starts__head to head_commit(graph_starts__repo)
        if graph_starts__head.id is not nothing then
            set graph_starts__starts to push(graph_starts__starts, graph_starts__head.id)
        end
        for each graph_starts__ref in graph_starts__repo.refs
            if not (graph_starts__ref.id is in graph_starts__starts) then
                set graph_starts__starts to push(graph_starts__starts, graph_starts__ref.id)
            end
        end
        give back graph_starts__starts
    end

    to rank_map(rank_map__commits)
        set rank_map__ids to []
        for each rank_map__commit in rank_map__commits
            set rank_map__ids to push(rank_map__ids, rank_map__commit.id)
        end
        set rank_map__sorted to sort(rank_map__ids)
        set rank_map__mapping to []
        set rank_map__idx to 0
        for each rank_map__id in rank_map__sorted
            set rank_map__mapping to push(rank_map__mapping, {key: rank_map__id, value: rank_map__idx})
            set rank_map__idx to rank_map__idx + 1
        end
        give back rank_map__mapping
    end

    to commit_time(commit_time__commit)
        if is_record(commit_time__commit.author) then
            if is_number(commit_time__commit.author.time) then
                give back commit_time__commit.author.time
            end
        end
        give back 0
    end

    to rank_of(rank_of__ranks, rank_of__id)
        set rank_of__found to map_get(rank_of__ranks, rank_of__id)
        if rank_of__found is nothing then
            give back 1000000
        end
        give back rank_of__found
    end

    to newer_than(newer_than__commits, newer_than__ranks, newer_than__left, newer_than__right)
        set newer_than__lc to map_get(newer_than__commits, newer_than__left)
        set newer_than__rc to map_get(newer_than__commits, newer_than__right)
        if newer_than__lc is nothing then
            give back no
        end
        if newer_than__rc is nothing then
            give back yes
        end
        set newer_than__lt to commit_time(newer_than__lc)
        set newer_than__rt to commit_time(newer_than__rc)
        if newer_than__lt > newer_than__rt then
            give back yes
        end
        if newer_than__lt < newer_than__rt then
            give back no
        end
        give back rank_of(newer_than__ranks, newer_than__left) < rank_of(newer_than__ranks, newer_than__right)
    end

    to insert_ready(insert_ready__ready, insert_ready__id, insert_ready__commits, insert_ready__ranks)
        set insert_ready__out to []
        set insert_ready__placed to no
        for each insert_ready__existing in insert_ready__ready
            if insert_ready__placed is no and newer_than(insert_ready__commits, insert_ready__ranks, insert_ready__id, insert_ready__existing) then
                set insert_ready__out to push(insert_ready__out, insert_ready__id)
                set insert_ready__placed to yes
            end
            set insert_ready__out to push(insert_ready__out, insert_ready__existing)
        end
        if insert_ready__placed is no then
            set insert_ready__out to push(insert_ready__out, insert_ready__id)
        end
        give back insert_ready__out
    end

    to topo_commits(topo_commits__commits)
        set topo_commits__commit_map to []
        for each topo_commits__commit in topo_commits__commits
            set topo_commits__commit_map to map_put(topo_commits__commit_map, topo_commits__commit.id, topo_commits__commit)
        end
        set topo_commits__ranks to rank_map(topo_commits__commits)
        set topo_commits__counts to []
        for each topo_commits__commit in topo_commits__commits
            set topo_commits__counts to map_put(topo_commits__counts, topo_commits__commit.id, 0)
        end
        for each topo_commits__commit in topo_commits__commits
            for each topo_commits__parent in topo_commits__commit.parents
                if map_has(topo_commits__counts, topo_commits__parent) then
                    set topo_commits__counts to map_put(topo_commits__counts, topo_commits__parent, map_get(topo_commits__counts, topo_commits__parent) + 1)
                end
            end
        end
        set topo_commits__ready to []
        for each topo_commits__commit in topo_commits__commits
            if map_get(topo_commits__counts, topo_commits__commit.id) is 0 then
                set topo_commits__ready to insert_ready(topo_commits__ready, topo_commits__commit.id, topo_commits__commit_map, topo_commits__ranks)
            end
        end
        set topo_commits__order to []
        set topo_commits__ordered_ids to []
        while length(topo_commits__ready) > 0
            set topo_commits__current to topo_commits__ready[0]
            set topo_commits__ready to skip(topo_commits__ready, 1)
            set topo_commits__commit to map_get(topo_commits__commit_map, topo_commits__current)
            if topo_commits__commit is not nothing then
                set topo_commits__order to push(topo_commits__order, topo_commits__commit)
                set topo_commits__ordered_ids to push(topo_commits__ordered_ids, topo_commits__current)
                for each topo_commits__parent in topo_commits__commit.parents
                    if map_has(topo_commits__counts, topo_commits__parent) then
                        set topo_commits__next_count to map_get(topo_commits__counts, topo_commits__parent) - 1
                        set topo_commits__counts to map_put(topo_commits__counts, topo_commits__parent, topo_commits__next_count)
                        if topo_commits__next_count is 0 then
                            set topo_commits__ready to insert_ready(topo_commits__ready, topo_commits__parent, topo_commits__commit_map, topo_commits__ranks)
                        end
                    end
                end
            end
        end
        for each topo_commits__commit in topo_commits__commits
            if not (topo_commits__commit.id is in topo_commits__ordered_ids) then
                set topo_commits__order to push(topo_commits__order, topo_commits__commit)
            end
        end
        give back topo_commits__order
    end

    to lane_index(lane_index__lanes, lane_index__id)
        set lane_index__idx to 0
        while lane_index__idx < length(lane_index__lanes)
            if lane_index__lanes[lane_index__idx] is lane_index__id then
                give back lane_index__idx
            end
            set lane_index__idx to lane_index__idx + 1
        end
        give back nothing
    end

    to rebuild_lanes(rebuild_lanes__lanes, rebuild_lanes__column, rebuild_lanes__first_parent, rebuild_lanes__extra_parents)
        set rebuild_lanes__out to []
        set rebuild_lanes__idx to 0
        while rebuild_lanes__idx < length(rebuild_lanes__lanes)
            if rebuild_lanes__idx is rebuild_lanes__column then
                if rebuild_lanes__first_parent is nothing then
                    set rebuild_lanes__out to push(rebuild_lanes__out, "")
                else
                    set rebuild_lanes__out to push(rebuild_lanes__out, rebuild_lanes__first_parent)
                end
            else
                set rebuild_lanes__out to push(rebuild_lanes__out, rebuild_lanes__lanes[rebuild_lanes__idx])
            end
            set rebuild_lanes__idx to rebuild_lanes__idx + 1
        end
        for each rebuild_lanes__parent in rebuild_lanes__extra_parents
            if rebuild_lanes__parent is not nothing and not (rebuild_lanes__parent is in rebuild_lanes__out) then
                set rebuild_lanes__out to push(rebuild_lanes__out, rebuild_lanes__parent)
            end
        end
        give back rebuild_lanes__out
    end

    to graph_prefix(graph_prefix__lanes, graph_prefix__column)
        set graph_prefix__out to ""
        set graph_prefix__idx to 0
        while graph_prefix__idx < length(graph_prefix__lanes)
            if graph_prefix__idx is graph_prefix__column then
                set graph_prefix__out to graph_prefix__out + "* "
            else if graph_prefix__lanes[graph_prefix__idx] is not "" then
                set graph_prefix__out to graph_prefix__out + "| "
            else
                set graph_prefix__out to graph_prefix__out + "  "
            end
            set graph_prefix__idx to graph_prefix__idx + 1
        end
        give back graph_prefix__out
    end

    to branch_labels(branch_labels__repo)
        set branch_labels__labels to []
        set branch_labels__head to head_commit(branch_labels__repo)
        for each branch_labels__ref in branch_labels__repo.refs
            if starts_with(branch_labels__ref.name, "refs/heads/") then
                set branch_labels__name to text.slice(branch_labels__ref.name, length("refs/heads/"), length(branch_labels__ref.name) - length("refs/heads/"))
                set branch_labels__label to branch_labels__name
                if branch_labels__head.id is not nothing and branch_labels__ref.id is branch_labels__head.id and head_ref(branch_labels__repo) is branch_labels__ref.name then
                    set branch_labels__label to branch_labels__name + " (HEAD)"
                end
                set branch_labels__labels to push(branch_labels__labels, {key: branch_labels__ref.id, value: branch_labels__label})
            end
        end
        give back branch_labels__labels
    end

    to labels_for(labels_for__labels, labels_for__id)
        set labels_for__out to []
        for each labels_for__item in labels_for__labels
            if labels_for__item.key is labels_for__id then
                set labels_for__out to push(labels_for__out, labels_for__item.value)
            end
        end
        give back labels_for__out
    end

    to list_branches(list_branches__repo)
        set list_branches__head to head_commit(list_branches__repo)
        set list_branches__branches to []
        for each list_branches__ref in list_branches__repo.refs
            if starts_with(list_branches__ref.name, "refs/heads/") then
                set list_branches__name to text.slice(list_branches__ref.name, length("refs/heads/"), length(list_branches__ref.name) - length("refs/heads/"))
                set list_branches__branches to push(list_branches__branches, {name: list_branches__name, ref: list_branches__ref.name, id: list_branches__ref.id, short: short_id(list_branches__ref.id), head: list_branches__head.id is list_branches__ref.id and head_ref(list_branches__repo) is list_branches__ref.name})
            end
        end
        give back sort(list_branches__branches, "name")
    end

    to build_graph(build_graph__repo)
        set build_graph__collected to collect_commits(build_graph__repo, graph_starts(build_graph__repo))
        set build_graph__ordered to topo_commits(build_graph__collected.commits)
        set build_graph__labels to branch_labels(build_graph__repo)
        set build_graph__head to head_commit(build_graph__repo)
        set build_graph__lanes to []
        set build_graph__nodes to []
        set build_graph__idx to 0
        for each build_graph__commit in build_graph__ordered
            set build_graph__column to lane_index(build_graph__lanes, build_graph__commit.id)
            if build_graph__column is nothing then
                set build_graph__column to length(build_graph__lanes)
                set build_graph__lanes to push(build_graph__lanes, build_graph__commit.id)
            end
            set build_graph__prefix to graph_prefix(build_graph__lanes, build_graph__column)
            set build_graph__first_parent to nothing
            set build_graph__extras to []
            set build_graph__pidx to 0
            for each build_graph__parent in build_graph__commit.parents
                if build_graph__pidx is 0 then
                    set build_graph__first_parent to build_graph__parent
                else
                    set build_graph__extras to push(build_graph__extras, build_graph__parent)
                end
                set build_graph__pidx to build_graph__pidx + 1
            end
            set build_graph__lanes to rebuild_lanes(build_graph__lanes, build_graph__column, build_graph__first_parent, build_graph__extras)
            set build_graph__node to {id: build_graph__commit.id, short: short_id(build_graph__commit.id), lane: build_graph__column, graph: build_graph__prefix, subject: first_line(build_graph__commit.message), message: build_graph__commit.message, parents: build_graph__commit.parents, author: build_graph__commit.author, time: commit_time(build_graph__commit), tree: build_graph__commit.tree, branches: labels_for(build_graph__labels, build_graph__commit.id), head: build_graph__head.id is build_graph__commit.id}
            set build_graph__nodes to push(build_graph__nodes, build_graph__node)
            set build_graph__idx to build_graph__idx + 1
        end
        set build_graph__summary to {commits: length(build_graph__nodes), branches: length(list_branches(build_graph__repo)), missing: length(build_graph__collected.missing), head: short_id(head_commit(build_graph__repo).id)}
        give back {ok: yes, nodes: build_graph__nodes, commits: build_graph__ordered, missing: build_graph__collected.missing, summary: build_graph__summary, message: ""}
    end

    to graph_lines(graph_lines__repo)
        set graph_lines__graph to build_graph(graph_lines__repo)
        set graph_lines__lines to []
        for each graph_lines__node in graph_lines__graph.nodes
            set graph_lines__tail to graph_lines__node.short
            if length(graph_lines__node.branches) > 0 then
                set graph_lines__tail to graph_lines__tail + " (" + join(graph_lines__node.branches, ", ") + ")"
            end
            if graph_lines__node.head is yes and length(graph_lines__node.branches) is 0 then
                set graph_lines__tail to graph_lines__tail + " (HEAD)"
            end
            set graph_lines__lines to push(graph_lines__lines, graph_lines__node.graph + graph_lines__tail + " " + graph_lines__node.subject)
        end
        if length(graph_lines__lines) is 0 then
            set graph_lines__lines to push(graph_lines__lines, "(no commits)")
        end
        give back {ok: yes, lines: graph_lines__lines, graph: graph_lines__graph, message: ""}
    end

    to graph_text(graph_text__repo)
        set graph_text__rendered to graph_lines(graph_text__repo)
        give back join(graph_text__rendered.lines, "\n")
    end

    to take_first(take_first__items, take_first__count)
        if take_first__count < 0 or length(take_first__items) <= take_first__count then
            give back take_first__items
        end
        set take_first__out to []
        set take_first__idx to 0
        while take_first__idx < take_first__count
            set take_first__out to push(take_first__out, take_first__items[take_first__idx])
            set take_first__idx to take_first__idx + 1
        end
        give back take_first__out
    end

    to graph_text_limited(graph_text_limited__repo, graph_text_limited__count)
        set graph_text_limited__rendered to graph_lines(graph_text_limited__repo)
        set graph_text_limited__lines to take_first(graph_text_limited__rendered.lines, graph_text_limited__count)
        give back join(graph_text_limited__lines, "\n")
    end


    to valid_branch_name(valid_branch_name__value)
        if not is_text(valid_branch_name__value) then
            give back {ok: no, name: "", message: "Branch name must be non-empty text."}
        end
        set valid_branch_name__clean to trim(valid_branch_name__value)
        if valid_branch_name__clean is "" then
            give back {ok: no, name: "", message: "Branch name must be non-empty text."}
        end
        if has_control_char(valid_branch_name__clean) then
            give back {ok: no, name: valid_branch_name__clean, message: "Invalid branch name: " + valid_branch_name__clean}
        end
        if starts_with(valid_branch_name__clean, "-") or starts_with(valid_branch_name__clean, "/") or ends_with(valid_branch_name__clean, "/") then
            give back {ok: no, name: valid_branch_name__clean, message: "Invalid branch name: " + valid_branch_name__clean}
        end
        if valid_branch_name__clean is "@" then
            give back {ok: no, name: valid_branch_name__clean, message: "Invalid branch name: " + valid_branch_name__clean}
        end
        if ends_with(valid_branch_name__clean, ".") or ends_with(valid_branch_name__clean, ".lock") then
            give back {ok: no, name: valid_branch_name__clean, message: "Invalid branch name: " + valid_branch_name__clean}
        end
        if contains(valid_branch_name__clean, "..") or contains(valid_branch_name__clean, "//") or contains(valid_branch_name__clean, "@{") then
            give back {ok: no, name: valid_branch_name__clean, message: "Invalid branch name: " + valid_branch_name__clean}
        end
        for each valid_branch_name__bad in [" ", "\t", "\n", "\r", "~", "^", ":", "?", "*", "[", "\\"]
            if contains(valid_branch_name__clean, valid_branch_name__bad) then
                give back {ok: no, name: valid_branch_name__clean, message: "Invalid branch name: " + valid_branch_name__clean}
            end
        end
        for each valid_branch_name__part in text.split(valid_branch_name__clean, "/")
            if starts_with(valid_branch_name__part, ".") then
                give back {ok: no, name: valid_branch_name__clean, message: "Invalid branch name: " + valid_branch_name__clean}
            end
            if ends_with(valid_branch_name__part, ".") or ends_with(valid_branch_name__part, ".lock") then
                give back {ok: no, name: valid_branch_name__clean, message: "Invalid branch name: " + valid_branch_name__clean}
            end
        end
        give back {ok: yes, name: valid_branch_name__clean, message: ""}
    end

    // Walk every parent (not just the first) so merge-merged branches count as
    // reachable when deciding whether deletion is safe without --force.
    to is_reachable(is_reachable__repo, is_reachable__target, is_reachable__start)
        if is_blank_text(is_reachable__target) or is_blank_text(is_reachable__start) then
            give back no
        end
        set is_reachable__stack to [is_reachable__start]
        set is_reachable__seen to []
        while length(is_reachable__stack) > 0
            set is_reachable__current to is_reachable__stack[length(is_reachable__stack) - 1]
            set is_reachable__stack to take(is_reachable__stack, length(is_reachable__stack) - 1)
            if is_reachable__current is is_reachable__target then
                give back yes
            end
            if not (is_reachable__current is in is_reachable__seen) then
                set is_reachable__seen to push(is_reachable__seen, is_reachable__current)
                set is_reachable__read to read_commit(is_reachable__repo, is_reachable__current)
                if is_reachable__read.ok is yes then
                    for each is_reachable__parent in is_reachable__read.commit.parents
                        if not (is_reachable__parent is in is_reachable__seen) then
                            set is_reachable__stack to push(is_reachable__stack, is_reachable__parent)
                        end
                    end
                end
            end
        end
        give back no
    end

    to create_branch(create_branch__repo, create_branch__name)
        set create_branch__checked to valid_branch_name(create_branch__name)
        if create_branch__checked.ok is no then
            give back {ok: no, repo: create_branch__repo, ref: "", message: create_branch__checked.message}
        end
        set create_branch__clean to create_branch__checked.name
        set create_branch__ref to "refs/heads/" + create_branch__clean
        set create_branch__existing to ref_get(create_branch__repo, create_branch__ref)
        if create_branch__existing.id is not nothing then
            give back {ok: no, repo: create_branch__repo, ref: create_branch__ref, message: "Branch already exists: " + create_branch__clean}
        end
        set create_branch__head to head_commit(create_branch__repo)
        if create_branch__head.id is nothing then
            give back {ok: no, repo: create_branch__repo, ref: "", message: "Cannot create a branch before the first commit."}
        end
        set create_branch__saved to ref_set(create_branch__repo, create_branch__ref, create_branch__head.id)
        give back {ok: create_branch__saved.ok, repo: create_branch__saved.repo, ref: create_branch__ref, message: create_branch__saved.message}
    end

    // Rename a branch without touching its commit pointer. The checked-out
    // branch also updates HEAD so a session stays on the same history, and the
    // operation is all-or-nothing: an existing target or missing source leaves
    // refs and HEAD untouched before the caller persists anything.
    to branch_rename(branch_rename__repo, branch_rename__old_name, branch_rename__new_name)
        set branch_rename__old_checked to valid_branch_name(branch_rename__old_name)
        if branch_rename__old_checked.ok is no then
            give back {ok: no, repo: branch_rename__repo, ref: "", old_ref: "", moved_head: no, message: branch_rename__old_checked.message}
        end
        set branch_rename__new_checked to valid_branch_name(branch_rename__new_name)
        if branch_rename__new_checked.ok is no then
            give back {ok: no, repo: branch_rename__repo, ref: "", old_ref: "", moved_head: no, message: branch_rename__new_checked.message}
        end
        set branch_rename__old_clean to branch_rename__old_checked.name
        set branch_rename__new_clean to branch_rename__new_checked.name
        set branch_rename__old_ref to "refs/heads/" + branch_rename__old_clean
        set branch_rename__new_ref to "refs/heads/" + branch_rename__new_clean
        set branch_rename__found to ref_get(branch_rename__repo, branch_rename__old_ref)
        if branch_rename__found.id is nothing then
            give back {ok: no, repo: branch_rename__repo, ref: branch_rename__new_ref, old_ref: branch_rename__old_ref, moved_head: no, message: "Branch not found: " + branch_rename__old_clean}
        end
        if branch_rename__old_ref is branch_rename__new_ref then
            give back {ok: yes, repo: branch_rename__repo, ref: branch_rename__new_ref, old_ref: branch_rename__old_ref, moved_head: no, message: ""}
        end
        set branch_rename__target to ref_get(branch_rename__repo, branch_rename__new_ref)
        if branch_rename__target.id is not nothing then
            give back {ok: no, repo: branch_rename__repo, ref: branch_rename__new_ref, old_ref: branch_rename__old_ref, moved_head: no, message: "Branch already exists: " + branch_rename__new_clean}
        end
        set branch_rename__was_head to head_ref(branch_rename__repo) is branch_rename__old_ref
        set branch_rename__placed to ref_set(branch_rename__repo, branch_rename__new_ref, branch_rename__found.id)
        set branch_rename__removed to ref_delete(branch_rename__placed.repo, branch_rename__old_ref)
        set branch_rename__renamed to branch_rename__removed.repo
        if branch_rename__was_head is yes then
            set branch_rename__renamed to set_head(branch_rename__renamed, branch_rename__new_ref).repo
        end
        give back {ok: yes, repo: branch_rename__renamed, ref: branch_rename__new_ref, old_ref: branch_rename__old_ref, moved_head: branch_rename__was_head, message: ""}
    end

    to delete_branch(delete_branch__repo, delete_branch__name, delete_branch__force)
        set delete_branch__checked to valid_branch_name(delete_branch__name)
        if delete_branch__checked.ok is no then
            give back {ok: no, repo: delete_branch__repo, ref: "", deleted: no, message: delete_branch__checked.message}
        end
        set delete_branch__clean to delete_branch__checked.name
        set delete_branch__ref to "refs/heads/" + delete_branch__clean
        set delete_branch__found to ref_get(delete_branch__repo, delete_branch__ref)
        if delete_branch__found.id is nothing then
            give back {ok: no, repo: delete_branch__repo, ref: delete_branch__ref, deleted: no, message: "Branch not found: " + delete_branch__clean}
        end
        if head_ref(delete_branch__repo) is delete_branch__ref then
            if delete_branch__force is not yes then
                give back {ok: no, repo: delete_branch__repo, ref: delete_branch__ref, deleted: no, message: "Cannot delete the checked out branch: " + delete_branch__clean}
            end
            set delete_branch__repo to set_head(delete_branch__repo, delete_branch__found.id).repo
        end
        if delete_branch__force is not yes then
            set delete_branch__head to head_commit(delete_branch__repo)
            if delete_branch__head.id is nothing then
                give back {ok: no, repo: delete_branch__repo, ref: delete_branch__ref, deleted: no, message: "Branch is not fully merged: " + delete_branch__clean + " (use --force)"}
            end
            if not is_reachable(delete_branch__repo, delete_branch__found.id, delete_branch__head.id) then
                give back {ok: no, repo: delete_branch__repo, ref: delete_branch__ref, deleted: no, message: "Branch is not fully merged: " + delete_branch__clean + " (use --force)"}
            end
        end
        set delete_branch__removed to ref_delete(delete_branch__repo, delete_branch__ref)
        give back {ok: yes, repo: delete_branch__removed.repo, ref: delete_branch__ref, deleted: yes, message: ""}
    end

    to list_tags(list_tags__repo)
        set list_tags__tags to []
        for each list_tags__ref in list_tags__repo.refs
            if starts_with(list_tags__ref.name, "refs/tags/") then
                set list_tags__name to text.slice(list_tags__ref.name, length("refs/tags/"), length(list_tags__ref.name) - length("refs/tags/"))
                set list_tags__tags to push(list_tags__tags, {name: list_tags__name, ref: list_tags__ref.name, id: list_tags__ref.id, short: short_id(list_tags__ref.id)})
            end
        end
        give back sort(list_tags__tags, "name")
    end

    to create_tag(create_tag__repo, create_tag__name, create_tag__target)
        set create_tag__checked to valid_branch_name(create_tag__name)
        if create_tag__checked.ok is no then
            give back {ok: no, repo: create_tag__repo, ref: "", id: "", message: create_tag__checked.message}
        end
        set create_tag__clean to create_tag__checked.name
        set create_tag__ref to "refs/tags/" + create_tag__clean
        set create_tag__existing to ref_get(create_tag__repo, create_tag__ref)
        if create_tag__existing.id is not nothing then
            give back {ok: no, repo: create_tag__repo, ref: create_tag__ref, id: "", message: "Tag already exists: " + create_tag__clean}
        end
        set create_tag__target_id to ""
        if is_blank_text(create_tag__target) then
            set create_tag__head to head_commit(create_tag__repo)
            if create_tag__head.id is nothing then
                give back {ok: no, repo: create_tag__repo, ref: "", id: "", message: "Cannot create a tag before the first commit."}
            end
            set create_tag__target_id to create_tag__head.id
        else
            set create_tag__resolved to resolve_ref(create_tag__repo, create_tag__target)
            if create_tag__resolved.ok is no then
                set create_tag__matches to []
                for each create_tag__item in create_tag__repo.objects
                    if create_tag__item.obj.type is OBJ_COMMIT then
                        if starts_with(create_tag__item.id, trim(create_tag__target)) then
                            set create_tag__matches to push(create_tag__matches, create_tag__item.id)
                        end
                    end
                end
                if length(create_tag__matches) is 0 then
                    give back {ok: no, repo: create_tag__repo, ref: "", id: "", message: create_tag__resolved.message}
                end
                if length(create_tag__matches) > 1 then
                    give back {ok: no, repo: create_tag__repo, ref: "", id: "", message: "Ambiguous commit prefix: " + trim(create_tag__target)}
                end
                set create_tag__target_id to create_tag__matches[0]
            else
                set create_tag__target_id to create_tag__resolved.id
            end
        end
        if not object_is_type(create_tag__repo, create_tag__target_id, OBJ_COMMIT) then
            give back {ok: no, repo: create_tag__repo, ref: "", id: "", message: "Tag target is not a commit: " + short_id(create_tag__target_id)}
        end
        set create_tag__saved to ref_set(create_tag__repo, create_tag__ref, create_tag__target_id)
        give back {ok: create_tag__saved.ok, repo: create_tag__saved.repo, ref: create_tag__ref, id: create_tag__target_id, message: create_tag__saved.message}
    end

    to delete_tag(delete_tag__repo, delete_tag__name)
        set delete_tag__checked to valid_branch_name(delete_tag__name)
        if delete_tag__checked.ok is no then
            give back {ok: no, repo: delete_tag__repo, ref: "", deleted: no, message: delete_tag__checked.message}
        end
        set delete_tag__clean to delete_tag__checked.name
        set delete_tag__ref to "refs/tags/" + delete_tag__clean
        set delete_tag__found to ref_get(delete_tag__repo, delete_tag__ref)
        if delete_tag__found.id is nothing then
            give back {ok: no, repo: delete_tag__repo, ref: delete_tag__ref, deleted: no, message: "Tag not found: " + delete_tag__clean}
        end
        set delete_tag__removed to ref_delete(delete_tag__repo, delete_tag__ref)
        give back {ok: yes, repo: delete_tag__removed.repo, ref: delete_tag__ref, deleted: yes, message: ""}
    end

    to resolve_prefix(resolve_prefix__repo, resolve_prefix__prefix)
        if is_blank_text(resolve_prefix__prefix) then
            give back {ok: no, id: nothing, matches: [], message: "Commit prefix must be non-empty text."}
        end
        set resolve_prefix__clean to trim(resolve_prefix__prefix)
        set resolve_prefix__matches to []
        for each resolve_prefix__item in resolve_prefix__repo.objects
            if resolve_prefix__item.obj.type is OBJ_COMMIT then
                if starts_with(resolve_prefix__item.id, resolve_prefix__clean) then
                    set resolve_prefix__matches to push(resolve_prefix__matches, resolve_prefix__item.id)
                end
            end
        end
        if length(resolve_prefix__matches) is 0 then
            give back {ok: no, id: nothing, matches: [], message: "Unknown commit: " + resolve_prefix__clean}
        end
        if length(resolve_prefix__matches) > 1 then
            give back {ok: no, id: nothing, matches: sort(resolve_prefix__matches), message: "Ambiguous commit prefix: " + resolve_prefix__clean}
        end
        give back {ok: yes, id: resolve_prefix__matches[0], matches: resolve_prefix__matches, message: ""}
    end

    to checkout_ref(checkout_ref__repo, checkout_ref__name)
        if is_blank_text(checkout_ref__name) then
            give back {ok: no, repo: checkout_ref__repo, head: "", message: "Checkout target must be non-empty text."}
        end
        set checkout_ref__resolved to resolve_ref(checkout_ref__repo, checkout_ref__name)
        set checkout_ref__target_id to checkout_ref__resolved.id
        set checkout_ref__via_prefix to no
        if checkout_ref__target_id is nothing then
            set checkout_ref__prefixed to resolve_prefix(checkout_ref__repo, checkout_ref__name)
            if checkout_ref__prefixed.ok is no then
                give back {ok: no, repo: checkout_ref__repo, head: "", message: checkout_ref__resolved.message}
            end
            set checkout_ref__target_id to checkout_ref__prefixed.id
            set checkout_ref__via_prefix to yes
        end
        if not object_is_type(checkout_ref__repo, checkout_ref__target_id, OBJ_COMMIT) then
            give back {ok: no, repo: checkout_ref__repo, head: "", message: "Checkout target is not a commit: " + short_id(checkout_ref__target_id)}
        end
        set checkout_ref__target to checkout_ref__target_id
        if starts_with(checkout_ref__resolved.name, "refs/heads/") then
            set checkout_ref__target to checkout_ref__resolved.name
        else if starts_with(checkout_ref__resolved.name, "refs/tags/") then
            // Check out a tag as a detached commit. Moving HEAD onto the tag ref
            // itself would make the next commit silently move the tag.
            set checkout_ref__target to checkout_ref__target_id
        else if starts_with(checkout_ref__resolved.name, "refs/") then
            set checkout_ref__target to checkout_ref__resolved.name
        else if checkout_ref__via_prefix is no then
            set checkout_ref__candidate to ref_get(checkout_ref__repo, "refs/heads/" + trim(checkout_ref__name))
            if checkout_ref__candidate.id is not nothing then
                set checkout_ref__target to "refs/heads/" + trim(checkout_ref__name)
            end
        end
        set checkout_ref__moved to set_head(checkout_ref__repo, checkout_ref__target)
        if checkout_ref__moved.ok is no then
            give back {ok: no, repo: checkout_ref__moved.repo, head: "", message: checkout_ref__moved.message}
        end
        set checkout_ref__repo to checkout_ref__moved.repo
        set checkout_ref__repo.index to head_entries(checkout_ref__repo)
        give back {ok: yes, repo: checkout_ref__repo, head: checkout_ref__target, message: ""}
    end

    // ---- history helpers ----------------------------------------------------

    to commits_between(commits_between__repo, commits_between__base, commits_between__head)
        if not is_blank_text(commits_between__base) then
            set commits_between__resolved_base to resolve_prefix(commits_between__repo, commits_between__base)
            if commits_between__resolved_base.ok is no then
                give back {ok: no, commits: [], message: commits_between__resolved_base.message}
            end
            set commits_between__base to commits_between__resolved_base.id
        end
        if commits_between__head is nothing then
            give back {ok: yes, commits: [], message: ""}
        end
        set commits_between__current to commits_between__head
        set commits_between__collected to []
        while commits_between__current is not nothing
            if commits_between__current is commits_between__base then
                set commits_between__current to nothing
            else
                set commits_between__read to read_commit(commits_between__repo, commits_between__current)
                if commits_between__read.ok is no then
                    give back {ok: no, commits: [], message: commits_between__read.message}
                end
                set commits_between__collected to push(commits_between__collected, {id: commits_between__current, tree: commits_between__read.commit.tree, parents: commits_between__read.commit.parents, author: commits_between__read.commit.author, message: commits_between__read.commit.message})
                if length(commits_between__read.commit.parents) > 0 then
                    set commits_between__current to commits_between__read.commit.parents[0]
                else
                    set commits_between__current to nothing
                end
            end
        end
        set commits_between__reversed to []
        set commits_between__idx to length(commits_between__collected) - 1
        while commits_between__idx >= 0
            set commits_between__reversed to push(commits_between__reversed, commits_between__collected[commits_between__idx])
            set commits_between__idx to commits_between__idx - 1
        end
        give back {ok: yes, commits: commits_between__reversed, message: ""}
    end

    to is_ancestor(is_ancestor__repo, is_ancestor__ancestor, is_ancestor__descendant)
        if is_blank_text(is_ancestor__ancestor) or is_blank_text(is_ancestor__descendant) then
            give back no
        end
        set is_ancestor__current to is_ancestor__descendant
        set is_ancestor__seen to []
        while is_ancestor__current is not nothing
            if is_ancestor__current is is_ancestor__ancestor then
                give back yes
            end
            if is_ancestor__current is in is_ancestor__seen then
                give back no
            end
            set is_ancestor__seen to push(is_ancestor__seen, is_ancestor__current)
            set is_ancestor__read to read_commit(is_ancestor__repo, is_ancestor__current)
            if is_ancestor__read.ok is no then
                give back no
            end
            if length(is_ancestor__read.commit.parents) is 0 then
                set is_ancestor__current to nothing
            else
                set is_ancestor__current to is_ancestor__read.commit.parents[0]
            end
        end
        give back no
    end

    // ---- interactive rebase -------------------------------------------------


    to parse_rebase_todo(parse_rebase_todo__repo, parse_rebase_todo__todo_text)
        if not is_text(parse_rebase_todo__todo_text) then
            give back {ok: no, repo: parse_rebase_todo__repo, commands: [], message: "Rebase todo must be text."}
        end
        set parse_rebase_todo__commands to []
        set parse_rebase_todo__line_number to 0
        for each parse_rebase_todo__raw in text.split(parse_rebase_todo__todo_text, "\n")
            set parse_rebase_todo__line_number to parse_rebase_todo__line_number + 1
            set parse_rebase_todo__line to trim(parse_rebase_todo__raw)
            if parse_rebase_todo__line is not "" and not starts_with(parse_rebase_todo__line, "#") then
                set parse_rebase_todo__tokens to words(parse_rebase_todo__line)
                set parse_rebase_todo__action to "pick"
                set parse_rebase_todo__hash to ""
                set parse_rebase_todo__message to ""
                if length(parse_rebase_todo__tokens) > 0 then
                    set parse_rebase_todo__first to lowercase(parse_rebase_todo__tokens[0])
                    if parse_rebase_todo__first is in REBASE_ACTIONS then
                        set parse_rebase_todo__action to parse_rebase_todo__first
                        if length(parse_rebase_todo__tokens) > 1 then
                            set parse_rebase_todo__hash to parse_rebase_todo__tokens[1]
                        end
                        if length(parse_rebase_todo__tokens) > 2 then
                            set parse_rebase_todo__message to join(skip(parse_rebase_todo__tokens, 2), " ")
                        end
                    else
                        set parse_rebase_todo__hash to parse_rebase_todo__tokens[0]
                        if length(parse_rebase_todo__tokens) > 1 then
                            set parse_rebase_todo__message to join(skip(parse_rebase_todo__tokens, 1), " ")
                        end
                    end
                end
                if parse_rebase_todo__hash is "" then
                    give back {ok: no, repo: parse_rebase_todo__repo, commands: [], message: "Line " + to_text(parse_rebase_todo__line_number) + " has no commit."}
                end
                set parse_rebase_todo__resolved to resolve_prefix(parse_rebase_todo__repo, parse_rebase_todo__hash)
                if parse_rebase_todo__resolved.ok is no then
                    give back {ok: no, repo: parse_rebase_todo__repo, commands: [], message: "Line " + to_text(parse_rebase_todo__line_number) + ": " + parse_rebase_todo__resolved.message}
                end
                set parse_rebase_todo__commands to push(parse_rebase_todo__commands, {action: parse_rebase_todo__action, id: parse_rebase_todo__resolved.id, hash: parse_rebase_todo__hash, message: parse_rebase_todo__message, line: parse_rebase_todo__line_number})
            end
        end
        if length(parse_rebase_todo__commands) is 0 then
            give back {ok: no, repo: parse_rebase_todo__repo, commands: [], message: "Rebase todo is empty."}
        end
        give back {ok: yes, repo: parse_rebase_todo__repo, commands: parse_rebase_todo__commands, message: ""}
    end

    to default_todo(default_todo__repo, default_todo__base)
        set default_todo__head to head_commit(default_todo__repo)
        set default_todo__between to commits_between(default_todo__repo, default_todo__base, default_todo__head.id)
        set default_todo__lines to []
        for each default_todo__commit in default_todo__between.commits
            set default_todo__lines to push(default_todo__lines, "pick " + short_id(default_todo__commit.id) + " " + first_line(default_todo__commit.message))
        end
        give back join(default_todo__lines, "\n")
    end

    to replace_last(replace_last__items, replace_last__replacement)
        set replace_last__out to []
        set replace_last__idx to 0
        while replace_last__idx < length(replace_last__items)
            if replace_last__idx is length(replace_last__items) - 1 then
                set replace_last__out to push(replace_last__out, replace_last__replacement)
            else
                set replace_last__out to push(replace_last__out, replace_last__items[replace_last__idx])
            end
            set replace_last__idx to replace_last__idx + 1
        end
        give back replace_last__out
    end

    // List the first-parent commits of HEAD down to, but excluding, the base.
    // Interactive rebase only ever rewrites this chain, so any todo entry that
    // falls outside it would rewrite unrelated history and is rejected.
    to first_parent_range(first_parent_range__repo, first_parent_range__head, first_parent_range__base)
        set first_parent_range__ids to []
        set first_parent_range__current to first_parent_range__head
        set first_parent_range__seen to []
        while first_parent_range__current is not nothing
            if not is_blank_text(first_parent_range__base) and first_parent_range__current is first_parent_range__base then
                set first_parent_range__current to nothing
            else if first_parent_range__current is in first_parent_range__seen then
                set first_parent_range__current to nothing
            else
                set first_parent_range__seen to push(first_parent_range__seen, first_parent_range__current)
                set first_parent_range__read to read_commit(first_parent_range__repo, first_parent_range__current)
                if first_parent_range__read.ok is no then
                    set first_parent_range__current to nothing
                else
                    set first_parent_range__ids to push(first_parent_range__ids, first_parent_range__current)
                    if length(first_parent_range__read.commit.parents) is 0 then
                        set first_parent_range__current to nothing
                    else
                        set first_parent_range__current to first_parent_range__read.commit.parents[0]
                    end
                end
            end
        end
        give back first_parent_range__ids
    end

    to plan_rebase_from(plan_rebase__repo, plan_rebase__base, plan_rebase__commands, plan_rebase__tip)
        if not is_blank_text(plan_rebase__base) then
            set plan_rebase__base_resolved to resolve_prefix(plan_rebase__repo, plan_rebase__base)
            if plan_rebase__base_resolved.ok is no then
                give back {ok: no, groups: [], dropped: [], pauses: 0, message: plan_rebase__base_resolved.message}
            end
            set plan_rebase__base to plan_rebase__base_resolved.id
            set plan_rebase__base_read to read_commit(plan_rebase__repo, plan_rebase__base)
            if plan_rebase__base_read.ok is no then
                give back {ok: no, groups: [], dropped: [], pauses: 0, message: "Unknown rebase base: " + plan_rebase__base}
            end
            set plan_rebase__head to head_commit(plan_rebase__repo)
            if plan_rebase__head.id is not nothing then
                if not is_ancestor(plan_rebase__repo, plan_rebase__base, plan_rebase__head.id) then
                    give back {ok: no, groups: [], dropped: [], pauses: 0, message: "Rebase base is not an ancestor of HEAD: " + short_id(plan_rebase__base)}
                end
            end
        end
        set plan_rebase__seen_ids to []
        for each plan_rebase__command in plan_rebase__commands
            if plan_rebase__command.id is in plan_rebase__seen_ids then
                give back {ok: no, groups: [], dropped: [], pauses: 0, message: "Rebase todo lists commit more than once: " + short_id(plan_rebase__command.id)}
            end
            if is_not_blank(plan_rebase__base) and plan_rebase__command.id is plan_rebase__base then
                give back {ok: no, groups: [], dropped: [], pauses: 0, message: "Rebase todo must not include the base commit: " + short_id(plan_rebase__base)}
            end
            set plan_rebase__seen_ids to push(plan_rebase__seen_ids, plan_rebase__command.id)
        end
        set plan_rebase__range_head to plan_rebase__tip
        if plan_rebase__range_head is not nothing then
            set plan_rebase__range_ids to first_parent_range(plan_rebase__repo, plan_rebase__range_head, plan_rebase__base)
            for each plan_rebase__range_command in plan_rebase__commands
                if not (plan_rebase__range_command.id is in plan_rebase__range_ids) then
                    give back {ok: no, groups: [], dropped: [], pauses: 0, message: "Rebase todo commit is not on the first-parent history of HEAD: " + short_id(plan_rebase__range_command.id)}
                end
            end
        end
        set plan_rebase__groups to []
        set plan_rebase__dropped to []
        set plan_rebase__pauses to 0
        for each plan_rebase__command in plan_rebase__commands
            if plan_rebase__command.action is "drop" then
                set plan_rebase__dropped to push(plan_rebase__dropped, plan_rebase__command.id)
            else if plan_rebase__command.action is "squash" or plan_rebase__command.action is "fixup" then
                if length(plan_rebase__groups) is 0 then
                    give back {ok: no, groups: [], dropped: plan_rebase__dropped, pauses: plan_rebase__pauses, message: "Cannot " + plan_rebase__command.action + " the first rebased commit."}
                end
                set plan_rebase__source to read_commit(plan_rebase__repo, plan_rebase__command.id)
                if plan_rebase__source.ok is no then
                    give back {ok: no, groups: [], dropped: plan_rebase__dropped, pauses: plan_rebase__pauses, message: plan_rebase__source.message}
                end
                set plan_rebase__previous to plan_rebase__groups[length(plan_rebase__groups) - 1]
                set plan_rebase__merged_message to plan_rebase__previous.message
                if plan_rebase__command.action is "squash" then
                    set plan_rebase__merged_message to plan_rebase__previous.message + "\n\n" + plan_rebase__source.commit.message
                end
                set plan_rebase__merged_sources to plan_rebase__previous.sources
                set plan_rebase__merged_sources to push(plan_rebase__merged_sources, plan_rebase__command.id)
                set plan_rebase__replacement to {source: plan_rebase__previous.source, tree: plan_rebase__source.commit.tree, message: plan_rebase__merged_message, action: plan_rebase__previous.action, sources: plan_rebase__merged_sources, pause: plan_rebase__previous.pause}
                set plan_rebase__groups to replace_last(plan_rebase__groups, plan_rebase__replacement)
            else
                set plan_rebase__source to read_commit(plan_rebase__repo, plan_rebase__command.id)
                if plan_rebase__source.ok is no then
                    give back {ok: no, groups: [], dropped: plan_rebase__dropped, pauses: plan_rebase__pauses, message: plan_rebase__source.message}
                end
                set plan_rebase__message to plan_rebase__source.commit.message
                if plan_rebase__command.action is "reword" and trim(plan_rebase__command.message) is not "" then
                    set plan_rebase__message to plan_rebase__command.message
                end
                set plan_rebase__pause to no
                if plan_rebase__command.action is "edit" then
                    set plan_rebase__pause to yes
                    set plan_rebase__pauses to plan_rebase__pauses + 1
                end
                set plan_rebase__groups to push(plan_rebase__groups, {source: plan_rebase__command.id, tree: plan_rebase__source.commit.tree, message: plan_rebase__message, action: plan_rebase__command.action, sources: [plan_rebase__command.id], pause: plan_rebase__pause})
            end
        end
        if length(plan_rebase__groups) is 0 then
            give back {ok: no, groups: [], dropped: plan_rebase__dropped, pauses: plan_rebase__pauses, message: "Rebase would drop every commit."}
        end
        give back {ok: yes, groups: plan_rebase__groups, dropped: plan_rebase__dropped, pauses: plan_rebase__pauses, message: ""}
    end

    to plan_rebase(plan_rebase__repo, plan_rebase__base, plan_rebase__commands)
        give back plan_rebase_from(plan_rebase__repo, plan_rebase__base, plan_rebase__commands, head_commit(plan_rebase__repo).id)
    end

    to apply_rebase_head(apply_rebase_head__repo, apply_rebase_head__state)
        if starts_with(apply_rebase_head__state.ref, "refs/") then
            set apply_rebase_head__saved to ref_set(apply_rebase_head__repo, apply_rebase_head__state.ref, apply_rebase_head__state.head)
        else
            set apply_rebase_head__saved to set_head(apply_rebase_head__repo, apply_rebase_head__state.head)
        end
        if apply_rebase_head__saved.ok is no then
            give back {ok: no, repo: apply_rebase_head__saved.repo, message: apply_rebase_head__saved.message}
        end
        set apply_rebase_head__repo to apply_rebase_head__saved.repo
        set apply_rebase_head__repo.index to head_entries(apply_rebase_head__repo)
        give back {ok: yes, repo: apply_rebase_head__repo, message: ""}
    end

    to rebase_apply_groups(rebase_apply_groups__repo, rebase_apply_groups__state, rebase_apply_groups__groups, rebase_apply_groups__start, rebase_apply_groups__parent, rebase_apply_groups__mapping, rebase_apply_groups__author, rebase_apply_groups__timestamp)
        set rebase_apply_groups__current to rebase_apply_groups__parent
        set rebase_apply_groups__latest to head_commit(rebase_apply_groups__repo).id
        set rebase_apply_groups__idx to rebase_apply_groups__start
        while rebase_apply_groups__idx < length(rebase_apply_groups__groups)
            set rebase_apply_groups__group to rebase_apply_groups__groups[rebase_apply_groups__idx]
            set rebase_apply_groups__parents to []
            if rebase_apply_groups__current is not nothing then
                set rebase_apply_groups__parents to [rebase_apply_groups__current]
            end
            set rebase_apply_groups__source_read to read_commit(rebase_apply_groups__repo, rebase_apply_groups__group.source)
            set rebase_apply_groups__commit_author to rebase_apply_groups__author
            if rebase_apply_groups__commit_author is nothing then
                if rebase_apply_groups__source_read.ok is yes then
                    set rebase_apply_groups__commit_author to rebase_apply_groups__source_read.commit.author
                end
            end
            set rebase_apply_groups__written to write_commit(rebase_apply_groups__repo, rebase_apply_groups__group.tree, rebase_apply_groups__parents, rebase_apply_groups__commit_author, rebase_apply_groups__group.message, rebase_apply_groups__timestamp)
            if rebase_apply_groups__written.ok is no then
                set rebase_apply_groups__state.message to rebase_apply_groups__written.message
                set rebase_apply_groups__failed_repo to rebase_apply_groups__written.repo
                set rebase_apply_groups__failed_repo.rebase to rebase_apply_groups__state
                give back {ok: no, repo: rebase_apply_groups__failed_repo, state: rebase_apply_groups__state, head: rebase_apply_groups__latest, mapping: rebase_apply_groups__mapping, complete: no, paused: rebase_apply_groups__state.paused, message: rebase_apply_groups__written.message}
            end
            set rebase_apply_groups__repo to rebase_apply_groups__written.repo
            set rebase_apply_groups__latest to rebase_apply_groups__written.id
            set rebase_apply_groups__current to rebase_apply_groups__written.id
            set rebase_apply_groups__idx to rebase_apply_groups__idx + 1
            for each rebase_apply_groups__source in rebase_apply_groups__group.sources
                set rebase_apply_groups__mapping to map_put(rebase_apply_groups__mapping, rebase_apply_groups__source, rebase_apply_groups__written.id)
            end
            if rebase_apply_groups__group.pause is yes then
                set rebase_apply_groups__state.head to rebase_apply_groups__latest
                set rebase_apply_groups__state.mapping to rebase_apply_groups__mapping
                set rebase_apply_groups__state.step to rebase_apply_groups__idx
                set rebase_apply_groups__state.paused to yes
                set rebase_apply_groups__state.message to "Rebase stopped after an edit step."
                set rebase_apply_groups__applied to apply_rebase_head(rebase_apply_groups__repo, rebase_apply_groups__state)
                if rebase_apply_groups__applied.ok is no then
                    set rebase_apply_groups__state.message to rebase_apply_groups__applied.message
                    set rebase_apply_groups__failed_pause_repo to rebase_apply_groups__applied.repo
                    set rebase_apply_groups__failed_pause_repo.rebase to rebase_apply_groups__state
                    give back {ok: no, repo: rebase_apply_groups__failed_pause_repo, state: rebase_apply_groups__state, head: rebase_apply_groups__latest, mapping: rebase_apply_groups__mapping, complete: no, paused: yes, message: rebase_apply_groups__applied.message}
                end
                set rebase_apply_groups__repo to rebase_apply_groups__applied.repo
                set rebase_apply_groups__repo.rebase to rebase_apply_groups__state
                give back {ok: yes, repo: rebase_apply_groups__repo, state: rebase_apply_groups__state, head: rebase_apply_groups__latest, mapping: rebase_apply_groups__mapping, complete: no, paused: yes, message: rebase_apply_groups__state.message}
            end
        end
        set rebase_apply_groups__state.head to rebase_apply_groups__latest
        set rebase_apply_groups__state.mapping to rebase_apply_groups__mapping
        set rebase_apply_groups__state.step to rebase_apply_groups__idx
        set rebase_apply_groups__state.paused to no
        set rebase_apply_groups__applied to apply_rebase_head(rebase_apply_groups__repo, rebase_apply_groups__state)
        if rebase_apply_groups__applied.ok is no then
            set rebase_apply_groups__state.message to rebase_apply_groups__applied.message
            set rebase_apply_groups__failed_finish_repo to rebase_apply_groups__applied.repo
            set rebase_apply_groups__failed_finish_repo.rebase to rebase_apply_groups__state
            give back {ok: no, repo: rebase_apply_groups__failed_finish_repo, state: rebase_apply_groups__state, head: rebase_apply_groups__latest, mapping: rebase_apply_groups__mapping, complete: no, paused: no, message: rebase_apply_groups__applied.message}
        end
        set rebase_apply_groups__repo to rebase_apply_groups__applied.repo
        set rebase_apply_groups__state.active to no
        set rebase_apply_groups__state.message to "Rebase complete."
        set rebase_apply_groups__repo.rebase to rebase_apply_groups__state
        give back {ok: yes, repo: rebase_apply_groups__repo, state: rebase_apply_groups__state, head: rebase_apply_groups__latest, mapping: rebase_apply_groups__mapping, complete: yes, paused: no, message: rebase_apply_groups__state.message}
    end

    to execute_rebase(execute_rebase__repo, execute_rebase__base, execute_rebase__todo_text, execute_rebase__ref_name, execute_rebase__author, execute_rebase__timestamp)
        if not is_blank_text(execute_rebase__base) then
            set execute_rebase__base_resolved to resolve_prefix(execute_rebase__repo, execute_rebase__base)
            if execute_rebase__base_resolved.ok is no then
                give back {ok: no, repo: execute_rebase__repo, state: execute_rebase__repo.rebase, head: nothing, mapping: [], complete: no, paused: no, message: execute_rebase__base_resolved.message}
            end
            set execute_rebase__base to execute_rebase__base_resolved.id
            set execute_rebase__head to head_commit(execute_rebase__repo)
            if execute_rebase__head.id is not nothing then
                if not is_ancestor(execute_rebase__repo, execute_rebase__base, execute_rebase__head.id) then
                    give back {ok: no, repo: execute_rebase__repo, state: execute_rebase__repo.rebase, head: nothing, mapping: [], complete: no, paused: no, message: "Rebase base is not an ancestor of HEAD: " + short_id(execute_rebase__base)}
                end
            end
        end
        set execute_rebase__parsed to parse_rebase_todo(execute_rebase__repo, execute_rebase__todo_text)
        if execute_rebase__parsed.ok is no then
            give back {ok: no, repo: execute_rebase__repo, state: execute_rebase__repo.rebase, head: nothing, mapping: [], complete: no, paused: no, message: execute_rebase__parsed.message}
        end
        set execute_rebase__planned to plan_rebase(execute_rebase__repo, execute_rebase__base, execute_rebase__parsed.commands)
        if execute_rebase__planned.ok is no then
            give back {ok: no, repo: execute_rebase__repo, state: execute_rebase__repo.rebase, head: nothing, mapping: [], complete: no, paused: no, message: execute_rebase__planned.message}
        end
        set execute_rebase__ref to execute_rebase__ref_name
        if is_blank_text(execute_rebase__ref) then
            set execute_rebase__ref to head_ref(execute_rebase__repo)
        end
        set execute_rebase__original to head_commit(execute_rebase__repo).id
        set execute_rebase__state to {active: yes, ref: execute_rebase__ref, original_head: execute_rebase__original, base: execute_rebase__base, head: nothing, paused: no, step: 0, mapping: [], todo: execute_rebase__parsed.commands, message: ""}
        set execute_rebase__parent to nothing
        if execute_rebase__base is not "" then
            set execute_rebase__parent to execute_rebase__base
        end
        give back rebase_apply_groups(execute_rebase__repo, execute_rebase__state, execute_rebase__planned.groups, 0, execute_rebase__parent, [], execute_rebase__author, execute_rebase__timestamp)
    end

    to rebase_continue(rebase_continue__repo)
        set rebase_continue__state to rebase_continue__repo.rebase
        if not is_record(rebase_continue__state) then
            give back {ok: no, repo: rebase_continue__repo, state: rebase_continue__state, message: "No rebase in progress."}
        end
        if rebase_continue__state.active is not yes then
            give back {ok: no, repo: rebase_continue__repo, state: rebase_continue__state, message: "No rebase in progress."}
        end
        if rebase_continue__state.paused is not yes then
            set rebase_continue__state.active to no
            set rebase_continue__repo.rebase to rebase_continue__state
            give back {ok: yes, repo: rebase_continue__repo, state: rebase_continue__state, message: "Rebase already finished."}
        end
        set rebase_continue__tip to head_commit(rebase_continue__repo).id
        if is_not_blank(rebase_continue__state.original_head) then
            set rebase_continue__tip to rebase_continue__state.original_head
        end
        set rebase_continue__planned to plan_rebase_from(rebase_continue__repo, rebase_continue__state.base, rebase_continue__state.todo, rebase_continue__tip)
        if rebase_continue__planned.ok is no then
            set rebase_continue__state.message to rebase_continue__planned.message
            set rebase_continue__repo.rebase to rebase_continue__state
            give back {ok: no, repo: rebase_continue__repo, state: rebase_continue__state, message: rebase_continue__planned.message}
        end
        set rebase_continue__parent to head_commit(rebase_continue__repo).id
        give back rebase_apply_groups(rebase_continue__repo, rebase_continue__state, rebase_continue__planned.groups, rebase_continue__state.step, rebase_continue__parent, rebase_continue__state.mapping, nothing, time.now().seconds)
    end

    to rebase_abort(rebase_abort__repo)
        set rebase_abort__state to rebase_abort__repo.rebase
        if not is_record(rebase_abort__state) then
            give back {ok: no, repo: rebase_abort__repo, state: rebase_abort__state, message: "No rebase in progress."}
        end
        if rebase_abort__state.active is not yes then
            give back {ok: no, repo: rebase_abort__repo, state: rebase_abort__state, message: "No rebase in progress."}
        end
        if starts_with(rebase_abort__state.ref, "refs/") then
            if rebase_abort__state.original_head is nothing then
                set rebase_abort__saved to ref_delete(rebase_abort__repo, rebase_abort__state.ref)
            else
                set rebase_abort__saved to ref_set(rebase_abort__repo, rebase_abort__state.ref, rebase_abort__state.original_head)
            end
        else
            if rebase_abort__state.original_head is nothing then
                set rebase_abort__saved to set_head(rebase_abort__repo, DEFAULT_HEAD)
            else
                set rebase_abort__saved to set_head(rebase_abort__repo, rebase_abort__state.original_head)
            end
        end
        set rebase_abort__repo to rebase_abort__saved.repo
        set rebase_abort__repo.index to head_entries(rebase_abort__repo)
        set rebase_abort__state.active to no
        set rebase_abort__state.paused to no
        set rebase_abort__state.message to "Rebase aborted."
        set rebase_abort__repo.rebase to rebase_abort__state
        give back {ok: yes, repo: rebase_abort__repo, state: rebase_abort__state, message: rebase_abort__state.message}
    end

    to rebase_mapping_text(rebase_mapping_text__mapping)
        set rebase_mapping_text__lines to []
        for each rebase_mapping_text__item in rebase_mapping_text__mapping
            set rebase_mapping_text__lines to push(rebase_mapping_text__lines, short_id(rebase_mapping_text__item.key) + " -> " + short_id(rebase_mapping_text__item.value))
        end
        give back join(rebase_mapping_text__lines, "\n")
    end

    // ---- TUI state ----------------------------------------------------------

    to initial_state(initial_state__page_size)
        set initial_state__size to DEFAULT_PAGE_SIZE
        if is_number(initial_state__page_size) then
            if initial_state__page_size > 0 then
                set initial_state__size to floor(initial_state__page_size)
            end
        end
        give back {page_size: initial_state__size, width: DEFAULT_WIDTH, panel: "status", status_selected: 0, commit_selected: 0, branch_selected: 0, rebase_selected: 0, show_help: no, running: yes, mode: "normal", pending_rebase_base: "", pending_rebase_todo: [], message: "", diff_scroll: 0}
    end

    to selected_for(selected_for__state, selected_for__panel)
        if selected_for__panel is "status" then
            give back selected_for__state.status_selected
        end
        if selected_for__panel is "commits" then
            give back selected_for__state.commit_selected
        end
        if selected_for__panel is "branches" then
            give back selected_for__state.branch_selected
        end
        give back selected_for__state.rebase_selected
    end

    to set_selected(set_selected__state, set_selected__panel, set_selected__value)
        if set_selected__panel is "status" then
            set set_selected__state.status_selected to set_selected__value
        else if set_selected__panel is "commits" then
            set set_selected__state.commit_selected to set_selected__value
            set set_selected__state.panel to "commits"
        else if set_selected__panel is "branches" then
            set set_selected__state.branch_selected to set_selected__value
        else
            set set_selected__state.rebase_selected to set_selected__value
        end
        give back set_selected__state
    end

    to status_rows(status_rows__repo)
        set status_rows__current to status(status_rows__repo)
        set status_rows__rows to []
        for each status_rows__item in status_rows__current.staged
            set status_rows__rows to push(status_rows__rows, {kind: "staged", change: status_rows__item.change, path: status_rows__item.path, label: "staged    " + status_rows__item.change + "  " + status_rows__item.path})
        end
        for each status_rows__item in status_rows__current.unstaged
            set status_rows__rows to push(status_rows__rows, {kind: "unstaged", change: status_rows__item.change, path: status_rows__item.path, label: "unstaged  " + status_rows__item.change + "  " + status_rows__item.path})
        end
        for each status_rows__path in status_rows__current.untracked
            set status_rows__rows to push(status_rows__rows, {kind: "untracked", change: "added", path: status_rows__path, label: "untracked " + status_rows__path})
        end
        give back status_rows__rows
    end

    to rebase_lines_for(rebase_lines_for__repo, rebase_lines_for__state)
        if rebase_lines_for__state.mode is "rebase" then
            if length(rebase_lines_for__state.pending_rebase_todo) > 0 then
                give back rebase_lines_for__state.pending_rebase_todo
            end
            set rebase_lines_for__generated to default_todo(rebase_lines_for__repo, rebase_lines_for__state.pending_rebase_base)
            if trim(rebase_lines_for__generated) is "" then
                give back []
            end
            give back text.split(rebase_lines_for__generated, "\n")
        end
        if is_record(rebase_lines_for__repo.rebase) then
            if rebase_lines_for__repo.rebase.active is yes then
                set rebase_lines_for__lines to []
                for each rebase_lines_for__command in rebase_lines_for__repo.rebase.todo
                    set rebase_lines_for__lines to push(rebase_lines_for__lines, rebase_lines_for__command.action + " " + short_id(rebase_lines_for__command.id) + " " + rebase_lines_for__command.message)
                end
                if length(rebase_lines_for__lines) is 0 then
                    set rebase_lines_for__lines to push(rebase_lines_for__lines, "(rebase in progress)")
                end
                give back rebase_lines_for__lines
            end
        end
        set rebase_lines_for__generated to default_todo(rebase_lines_for__repo, "")
        if trim(rebase_lines_for__generated) is "" then
            give back []
        end
        give back text.split(rebase_lines_for__generated, "\n")
    end

    to panel_count(panel_count__repo, panel_count__state, panel_count__panel)
        if panel_count__panel is "status" then
            give back length(status_rows(panel_count__repo))
        end
        if panel_count__panel is "commits" then
            give back length(build_graph(panel_count__repo).nodes)
        end
        if panel_count__panel is "branches" then
            give back length(list_branches(panel_count__repo))
        end
        give back length(rebase_lines_for(panel_count__repo, panel_count__state))
    end

    to clamp_index(clamp_index__index, clamp_index__count)
        if clamp_index__count <= 0 then
            give back 0
        end
        if clamp_index__index < 0 then
            give back 0
        end
        if clamp_index__index >= clamp_index__count then
            give back clamp_index__count - 1
        end
        give back clamp_index__index
    end

    // Return the half-open [start, finish) slice of rows visible for the current
    // selection, keeping the selected row on screen within the page size.
    to window_range(window_range__selected, window_range__count, window_range__page_size)
        set window_range__size to DEFAULT_PAGE_SIZE
        if is_number(window_range__page_size) then
            if window_range__page_size >= 1 then
                set window_range__size to floor(window_range__page_size)
            end
        end
        if window_range__count <= window_range__size then
            give back {start: 0, finish: window_range__count}
        end
        set window_range__start to window_range__selected - window_range__size + 1
        if window_range__start < 0 then
            set window_range__start to 0
        end
        set window_range__maximum to window_range__count - window_range__size
        if window_range__start > window_range__maximum then
            set window_range__start to window_range__maximum
        end
        give back {start: window_range__start, finish: window_range__start + window_range__size}
    end

    // Return the half-open [start, finish) slice of rows for an explicit scroll
    // offset. Unlike window_range, the offset is the first visible row, so a
    // scroll gesture moves the diff viewport by exactly one page.
    to scroll_window(scroll_window__offset, scroll_window__count, scroll_window__page_size)
        set scroll_window__size to DEFAULT_PAGE_SIZE
        if is_number(scroll_window__page_size) then
            if scroll_window__page_size >= 1 then
                set scroll_window__size to floor(scroll_window__page_size)
            end
        end
        if scroll_window__count <= 0 then
            give back {start: 0, finish: 0}
        end
        if scroll_window__count <= scroll_window__size then
            give back {start: 0, finish: scroll_window__count}
        end
        set scroll_window__start to scroll_window__offset
        if not is_number(scroll_window__start) then
            set scroll_window__start to 0
        end
        if scroll_window__start < 0 then
            set scroll_window__start to 0
        end
        set scroll_window__maximum to scroll_window__count - scroll_window__size
        if scroll_window__start > scroll_window__maximum then
            set scroll_window__start to scroll_window__maximum
        end
        give back {start: scroll_window__start, finish: scroll_window__start + scroll_window__size}
    end

    to move_selection(move_selection__repo, move_selection__state, move_selection__delta)
        set move_selection__count to panel_count(move_selection__repo, move_selection__state, move_selection__state.panel)
        set move_selection__current to selected_for(move_selection__state, move_selection__state.panel)
        set move_selection__state to set_selected(move_selection__state, move_selection__state.panel, clamp_index(move_selection__current + move_selection__delta, move_selection__count))
        give back move_selection__state
    end

    to next_panel(next_panel__state, next_panel__direction)
        set next_panel__current to 0
        set next_panel__idx to 0
        while next_panel__idx < length(PANELS)
            if PANELS[next_panel__idx] is next_panel__state.panel then
                set next_panel__current to next_panel__idx
            end
            set next_panel__idx to next_panel__idx + 1
        end
        set next_panel__next to next_panel__current + next_panel__direction
        if next_panel__next < 0 then
            set next_panel__next to length(PANELS) - 1
        end
        if next_panel__next >= length(PANELS) then
            set next_panel__next to 0
        end
        set next_panel__state.panel to PANELS[next_panel__next]
        set next_panel__state.diff_scroll to 0
        give back next_panel__state
    end

    to toggle_help(toggle_help__state)
        if toggle_help__state.show_help is yes then
            set toggle_help__state.show_help to no
        else
            set toggle_help__state.show_help to yes
        end
        give back toggle_help__state
    end

    to stage_selected(stage_selected__repo, stage_selected__state)
        set stage_selected__repo to refresh_worktree(stage_selected__repo)
        set stage_selected__rows to status_rows(stage_selected__repo)
        if length(stage_selected__rows) is 0 then
            set stage_selected__state.message to "Nothing to stage."
            give back {repo: stage_selected__repo, state: stage_selected__state, changed: no}
        end
        set stage_selected__idx to clamp_index(stage_selected__state.status_selected, length(stage_selected__rows))
        set stage_selected__row to stage_selected__rows[stage_selected__idx]
        if stage_selected__row.kind is "staged" then
            set stage_selected__result to unstage_path(stage_selected__repo, stage_selected__row.path)
            set stage_selected__state.message to "Unstaged " + stage_selected__row.path
        else
            set stage_selected__result to stage_file(stage_selected__repo, stage_selected__row.path)
            if stage_selected__row.change is "deleted" then
                set stage_selected__state.message to "Staged deletion of " + stage_selected__row.path
            else
                set stage_selected__state.message to "Staged " + stage_selected__row.path
            end
        end
        if stage_selected__result.ok is no then
            set stage_selected__state.message to stage_selected__result.message
        end
        set stage_selected__repo to refresh_worktree(stage_selected__result.repo)
        give back {repo: stage_selected__repo, state: stage_selected__state, changed: stage_selected__result.ok}
    end

    to unstage_selected(unstage_selected__repo, unstage_selected__state)
        set unstage_selected__repo to refresh_worktree(unstage_selected__repo)
        set unstage_selected__rows to status_rows(unstage_selected__repo)
        if length(unstage_selected__rows) is 0 then
            set unstage_selected__state.message to "Nothing to unstage."
            give back {repo: unstage_selected__repo, state: unstage_selected__state, changed: no}
        end
        set unstage_selected__idx to clamp_index(unstage_selected__state.status_selected, length(unstage_selected__rows))
        set unstage_selected__row to unstage_selected__rows[unstage_selected__idx]
        set unstage_selected__result to unstage_path(unstage_selected__repo, unstage_selected__row.path)
        set unstage_selected__state.message to "Unstaged " + unstage_selected__row.path
        if unstage_selected__result.ok is no then
            set unstage_selected__state.message to unstage_selected__result.message
        end
        set unstage_selected__repo to refresh_worktree(unstage_selected__result.repo)
        give back {repo: unstage_selected__repo, state: unstage_selected__state, changed: unstage_selected__result.ok}
    end


    to commit_from_line(commit_from_line__repo, commit_from_line__state, commit_from_line__message)
        set commit_from_line__result to commit_index(commit_from_line__repo, commit_from_line__message, DEFAULT_AUTHOR, time.now().seconds)
        if commit_from_line__result.ok is no then
            set commit_from_line__state.message to commit_from_line__result.message
            give back {repo: commit_from_line__result.repo, state: commit_from_line__state, changed: no}
        end
        set commit_from_line__state.mode to "normal"
        set commit_from_line__state.message to "Committed " + short_id(commit_from_line__result.id) + "."
        give back {repo: commit_from_line__result.repo, state: commit_from_line__state, changed: yes}
    end

    to amend_from_line(amend_from_line__repo, amend_from_line__state, amend_from_line__message)
        set amend_from_line__result to amend_index(amend_from_line__repo, amend_from_line__message, DEFAULT_AUTHOR, time.now().seconds)
        if amend_from_line__result.ok is no then
            set amend_from_line__state.message to amend_from_line__result.message
            give back {repo: amend_from_line__result.repo, state: amend_from_line__state, changed: no}
        end
        set amend_from_line__state.message to "Amended " + short_id(amend_from_line__result.replaced) + " as " + short_id(amend_from_line__result.id) + "."
        give back {repo: amend_from_line__result.repo, state: amend_from_line__state, changed: yes}
    end

    to start_rebase_mode(start_rebase_mode__repo, start_rebase_mode__state, start_rebase_mode__base)
        set start_rebase_mode__state.mode to "rebase"
        set start_rebase_mode__state.pending_rebase_base to trim(start_rebase_mode__base)
        set start_rebase_mode__state.pending_rebase_todo to []
        set start_rebase_mode__state.message to "Rebase todo for base '" + start_rebase_mode__state.pending_rebase_base + "'. Type run to execute."
        give back {repo: start_rebase_mode__repo, state: start_rebase_mode__state, changed: no}
    end

    to run_pending_rebase(run_pending_rebase__repo, run_pending_rebase__state)
        set run_pending_rebase__todo to join(run_pending_rebase__state.pending_rebase_todo, "\n")
        if trim(run_pending_rebase__todo) is "" then
            set run_pending_rebase__todo to default_todo(run_pending_rebase__repo, run_pending_rebase__state.pending_rebase_base)
        end
        if trim(run_pending_rebase__todo) is "" then
            set run_pending_rebase__state.message to "No commits to rebase."
            give back {repo: run_pending_rebase__repo, state: run_pending_rebase__state, changed: no}
        end
        set run_pending_rebase__result to execute_rebase(run_pending_rebase__repo, run_pending_rebase__state.pending_rebase_base, run_pending_rebase__todo, "", DEFAULT_AUTHOR, time.now().seconds)
        set run_pending_rebase__state.mode to "normal"
        set run_pending_rebase__state.pending_rebase_todo to []
        set run_pending_rebase__state.message to run_pending_rebase__result.message
        give back {repo: run_pending_rebase__result.repo, state: run_pending_rebase__state, changed: run_pending_rebase__result.ok}
    end

    to normalize_key(normalize_key__raw)
        if not is_text(normalize_key__raw) then
            give back ""
        end
        if normalize_key__raw is " " then
            give back "space"
        end
        give back trim(normalize_key__raw)
    end

    to apply_normal_key(apply_normal_key__repo, apply_normal_key__state, apply_normal_key__raw_key)
        set apply_normal_key__key to normalize_key(apply_normal_key__raw_key)
        if apply_normal_key__key is "" or apply_normal_key__key is "q" then
            set apply_normal_key__state.running to no
            give back {repo: apply_normal_key__repo, state: apply_normal_key__state, changed: no}
        end
        if apply_normal_key__key is "?" or apply_normal_key__key is "h" then
            set apply_normal_key__state to toggle_help(apply_normal_key__state)
            give back {repo: apply_normal_key__repo, state: apply_normal_key__state, changed: no}
        end
        if apply_normal_key__key is "tab" then
            set apply_normal_key__state to next_panel(apply_normal_key__state, 1)
            give back {repo: apply_normal_key__repo, state: apply_normal_key__state, changed: no}
        end
        if apply_normal_key__key is "backtab" or apply_normal_key__key is "shift-tab" then
            set apply_normal_key__state to next_panel(apply_normal_key__state, -1)
            give back {repo: apply_normal_key__repo, state: apply_normal_key__state, changed: no}
        end
        if apply_normal_key__key is "j" or apply_normal_key__key is "down" then
            set apply_normal_key__state to move_selection(apply_normal_key__repo, apply_normal_key__state, 1)
            give back {repo: apply_normal_key__repo, state: apply_normal_key__state, changed: no}
        end
        if apply_normal_key__key is "k" or apply_normal_key__key is "up" then
            set apply_normal_key__state to move_selection(apply_normal_key__repo, apply_normal_key__state, -1)
            give back {repo: apply_normal_key__repo, state: apply_normal_key__state, changed: no}
        end
        if apply_normal_key__key is "g" or apply_normal_key__key is "home" then
            set apply_normal_key__state to set_selected(apply_normal_key__state, apply_normal_key__state.panel, 0)
            give back {repo: apply_normal_key__repo, state: apply_normal_key__state, changed: no}
        end
        if apply_normal_key__key is "G" or apply_normal_key__key is "end" then
            set apply_normal_key__count to panel_count(apply_normal_key__repo, apply_normal_key__state, apply_normal_key__state.panel)
            set apply_normal_key__state to set_selected(apply_normal_key__state, apply_normal_key__state.panel, clamp_index(apply_normal_key__count - 1, apply_normal_key__count))
            give back {repo: apply_normal_key__repo, state: apply_normal_key__state, changed: no}
        end
        if apply_normal_key__key is "next" or apply_normal_key__key is "pagedown" or apply_normal_key__key is "pgdn" then
            set apply_normal_key__state to move_selection(apply_normal_key__repo, apply_normal_key__state, apply_normal_key__state.page_size)
            give back {repo: apply_normal_key__repo, state: apply_normal_key__state, changed: no}
        end
        if apply_normal_key__key is "prev" or apply_normal_key__key is "pageup" or apply_normal_key__key is "pgup" then
            set apply_normal_key__state to move_selection(apply_normal_key__repo, apply_normal_key__state, 0 - apply_normal_key__state.page_size)
            give back {repo: apply_normal_key__repo, state: apply_normal_key__state, changed: no}
        end
        if apply_normal_key__key is " " or apply_normal_key__key is "space" or apply_normal_key__key is "s" then
            if apply_normal_key__state.panel is "status" then
                give back stage_selected(apply_normal_key__repo, apply_normal_key__state)
            end
            give back {repo: apply_normal_key__repo, state: apply_normal_key__state, changed: no}
        end
        if apply_normal_key__key is "u" then
            if apply_normal_key__state.panel is "status" then
                give back unstage_selected(apply_normal_key__repo, apply_normal_key__state)
            end
            give back {repo: apply_normal_key__repo, state: apply_normal_key__state, changed: no}
        end
        if apply_normal_key__key is "a" then
            set apply_normal_key__result to stage_all(apply_normal_key__repo)
            set apply_normal_key__state.message to "Staged " + to_text(apply_normal_key__result.count) + " files."
            if apply_normal_key__result.ok is no then
                set apply_normal_key__state.message to apply_normal_key__result.message
            end
            give back {repo: apply_normal_key__result.repo, state: apply_normal_key__state, changed: apply_normal_key__result.ok}
        end
        if apply_normal_key__key is "U" then
            set apply_normal_key__result to unstage_all(apply_normal_key__repo)
            set apply_normal_key__state.message to "Unstaged all files."
            give back {repo: apply_normal_key__result.repo, state: apply_normal_key__state, changed: apply_normal_key__result.ok}
        end
        if apply_normal_key__key is "C" then
            set apply_normal_key__state.mode to "commit"
            set apply_normal_key__state.message to "Commit mode: type a message and press enter."
            give back {repo: apply_normal_key__repo, state: apply_normal_key__state, changed: no}
        end
        if apply_normal_key__key is "R" then
            set apply_normal_key__state.mode to "rebase"
            set apply_normal_key__state.pending_rebase_base to ""
            set apply_normal_key__state.pending_rebase_todo to []
            set apply_normal_key__state.message to "Rebase mode: add pick/reword/edit/squash/fixup/drop lines, then run."
            give back {repo: apply_normal_key__repo, state: apply_normal_key__state, changed: no}
        end
        if apply_normal_key__key is "c" then
            set apply_normal_key__state.message to ""
            give back {repo: apply_normal_key__repo, state: apply_normal_key__state, changed: no}
        end
        if apply_normal_key__key is "]" or apply_normal_key__key is "[" then
            set apply_normal_key__direction to 1
            if apply_normal_key__key is "[" then
                set apply_normal_key__direction to -1
            end
            set apply_normal_key__repo to refresh_worktree(apply_normal_key__repo)
            set apply_normal_key__next_scroll to apply_normal_key__state.diff_scroll + apply_normal_key__direction * apply_normal_key__state.page_size
            if apply_normal_key__next_scroll < 0 then
                set apply_normal_key__next_scroll to 0
            end
            set apply_normal_key__state.diff_scroll to apply_normal_key__next_scroll
            set apply_normal_key__state.message to "Diff scrolled."
            give back {repo: apply_normal_key__repo, state: apply_normal_key__state, changed: no}
        end
        if apply_normal_key__key is "r" then
            set apply_normal_key__loaded to load_repo(apply_normal_key__repo.root)
            if apply_normal_key__loaded.ok is no then
                set apply_normal_key__state.message to apply_normal_key__loaded.message
                give back {repo: apply_normal_key__repo, state: apply_normal_key__state, changed: no}
            end
            set apply_normal_key__next_state to initial_state(apply_normal_key__state.page_size)
            set apply_normal_key__next_state.panel to apply_normal_key__state.panel
            set apply_normal_key__next_state.show_help to apply_normal_key__state.show_help
            set apply_normal_key__next_state.status_selected to apply_normal_key__state.status_selected
            set apply_normal_key__next_state.commit_selected to apply_normal_key__state.commit_selected
            set apply_normal_key__next_state.branch_selected to apply_normal_key__state.branch_selected
            set apply_normal_key__next_state.rebase_selected to apply_normal_key__state.rebase_selected
            set apply_normal_key__next_state.message to "Refreshed."
            give back {repo: apply_normal_key__loaded.repo, state: apply_normal_key__next_state, changed: no}
        end
        set apply_normal_key__state.message to "Unknown key: " + apply_normal_key__key
        give back {repo: apply_normal_key__repo, state: apply_normal_key__state, changed: no}
    end

    to apply_line(apply_line__repo, apply_line__state, apply_line__raw_line)
        set apply_line__line to trim(apply_line__raw_line)
        if apply_line__state.mode is "commit" then
            if apply_line__line is "" or apply_line__line is "cancel" then
                set apply_line__state.mode to "normal"
                set apply_line__state.message to "Commit cancelled."
                give back {repo: apply_line__repo, state: apply_line__state, changed: no}
            end
            give back commit_from_line(apply_line__repo, apply_line__state, apply_line__line)
        end
        if apply_line__state.mode is "rebase" then
            if apply_line__line is "run" then
                give back run_pending_rebase(apply_line__repo, apply_line__state)
            end
            if apply_line__line is "abort" then
                set apply_line__result to rebase_abort(apply_line__repo)
                set apply_line__state.mode to "normal"
                set apply_line__state.pending_rebase_todo to []
                set apply_line__state.message to apply_line__result.message
                give back {repo: apply_line__result.repo, state: apply_line__state, changed: apply_line__result.ok}
            end
            if apply_line__line is "cancel" then
                set apply_line__state.mode to "normal"
                set apply_line__state.pending_rebase_todo to []
                set apply_line__state.message to "Rebase cancelled."
                give back {repo: apply_line__repo, state: apply_line__state, changed: no}
            end
            if apply_line__line is not "" then
                set apply_line__state.pending_rebase_todo to push(apply_line__state.pending_rebase_todo, apply_line__line)
                set apply_line__state.message to "Added rebase line (" + to_text(length(apply_line__state.pending_rebase_todo)) + ")."
            end
            give back {repo: apply_line__repo, state: apply_line__state, changed: no}
        end
        if starts_with(apply_line__line, "commit ") then
            give back commit_from_line(apply_line__repo, apply_line__state, after_first_space(apply_line__line))
        end
        if apply_line__line is "commit" then
            set apply_line__state.mode to "commit"
            set apply_line__state.message to "Commit mode: type a message and press enter."
            give back {repo: apply_line__repo, state: apply_line__state, changed: no}
        end
        if starts_with(apply_line__line, "amend ") then
            give back amend_from_line(apply_line__repo, apply_line__state, after_first_space(apply_line__line))
        end
        if apply_line__line is "amend" then
            set apply_line__state.message to "Amend needs a message: amend MESSAGE"
            give back {repo: apply_line__repo, state: apply_line__state, changed: no}
        end
        if starts_with(apply_line__line, "rebase ") then
            give back start_rebase_mode(apply_line__repo, apply_line__state, after_first_space(apply_line__line))
        end
        if apply_line__line is "rebase" then
            give back start_rebase_mode(apply_line__repo, apply_line__state, "")
        end
        if starts_with(apply_line__line, "stage ") then
            set apply_line__path to after_first_space(apply_line__line)
            set apply_line__result to stage_file(apply_line__repo, apply_line__path)
            set apply_line__state.message to "Staged " + apply_line__path
            if apply_line__result.ok is no then
                set apply_line__state.message to apply_line__result.message
            end
            give back {repo: apply_line__result.repo, state: apply_line__state, changed: apply_line__result.ok}
        end
        if apply_line__line is "stage" then
            set apply_line__state.message to "Stage needs a path: stage PATH"
            give back {repo: apply_line__repo, state: apply_line__state, changed: no}
        end
        if apply_line__line is "unstage" then
            set apply_line__state.message to "Unstage needs a path: unstage PATH"
            give back {repo: apply_line__repo, state: apply_line__state, changed: no}
        end
        if starts_with(apply_line__line, "unstage ") then
            set apply_line__path to after_first_space(apply_line__line)
            set apply_line__result to unstage_path(apply_line__repo, apply_line__path)
            set apply_line__state.message to "Unstaged " + apply_line__path
            give back {repo: apply_line__result.repo, state: apply_line__state, changed: apply_line__result.ok}
        end
        if apply_line__line is "stage-all" then
            set apply_line__result to stage_all(apply_line__repo)
            set apply_line__state.message to "Staged " + to_text(apply_line__result.count) + " files."
            give back {repo: apply_line__result.repo, state: apply_line__state, changed: apply_line__result.ok}
        end
        if apply_line__line is "unstage-all" then
            set apply_line__result to unstage_all(apply_line__repo)
            set apply_line__state.message to "Unstaged all files."
            give back {repo: apply_line__result.repo, state: apply_line__state, changed: apply_line__result.ok}
        end
        if starts_with(apply_line__line, "branch ") then
            set apply_line__result to create_branch(apply_line__repo, after_first_space(apply_line__line))
            set apply_line__state.message to "Created branch " + after_first_space(apply_line__line)
            if apply_line__result.ok is no then
                set apply_line__state.message to apply_line__result.message
            end
            give back {repo: apply_line__result.repo, state: apply_line__state, changed: apply_line__result.ok}
        end
        if apply_line__line is "branch-delete" then
            set apply_line__state.message to "Branch delete needs a name: branch-delete NAME"
            give back {repo: apply_line__repo, state: apply_line__state, changed: no}
        end
        if starts_with(apply_line__line, "branch-delete ") then
            set apply_line__result to delete_branch(apply_line__repo, after_first_space(apply_line__line), no)
            set apply_line__state.message to "Deleted branch " + after_first_space(apply_line__line)
            if apply_line__result.ok is no then
                set apply_line__state.message to apply_line__result.message
            end
            give back {repo: apply_line__result.repo, state: apply_line__state, changed: apply_line__result.ok}
        end
        if starts_with(apply_line__line, "checkout ") then
            set apply_line__result to checkout_ref(apply_line__repo, after_first_space(apply_line__line))
            set apply_line__state.message to "Checked out " + after_first_space(apply_line__line)
            if apply_line__result.ok is no then
                set apply_line__state.message to apply_line__result.message
            end
            give back {repo: apply_line__result.repo, state: apply_line__state, changed: apply_line__result.ok}
        end
        if apply_line__line is "continue" then
            set apply_line__result to rebase_continue(apply_line__repo)
            set apply_line__state.message to apply_line__result.message
            give back {repo: apply_line__result.repo, state: apply_line__state, changed: apply_line__result.ok}
        end
        if apply_line__line is "abort" then
            set apply_line__result to rebase_abort(apply_line__repo)
            set apply_line__state.message to apply_line__result.message
            give back {repo: apply_line__result.repo, state: apply_line__state, changed: apply_line__result.ok}
        end
        give back apply_normal_key(apply_line__repo, apply_line__state, apply_line__raw_line)
    end

    to apply_key(apply_key__repo, apply_key__state, apply_key__raw_key)
        if apply_key__state.mode is "commit" or apply_key__state.mode is "rebase" then
            give back apply_line(apply_key__repo, apply_key__state, apply_key__raw_key)
        end
        give back apply_normal_key(apply_key__repo, apply_key__state, apply_key__raw_key)
    end


    // ---- diff preview -------------------------------------------------------

    to line_diff(line_diff__old_text, line_diff__new_text)
        set line_diff__old_lines to []
        if line_diff__old_text is not "" then
            set line_diff__old_lines to text.split(line_diff__old_text, "\n")
        end
        set line_diff__new_lines to []
        if line_diff__new_text is not "" then
            set line_diff__new_lines to text.split(line_diff__new_text, "\n")
        end
        set line_diff__lines to []
        set line_diff__idx to 0
        while line_diff__idx < length(line_diff__old_lines) or line_diff__idx < length(line_diff__new_lines)
            set line_diff__old_line to ""
            if line_diff__idx < length(line_diff__old_lines) then
                set line_diff__old_line to line_diff__old_lines[line_diff__idx]
            end
            set line_diff__new_line to ""
            if line_diff__idx < length(line_diff__new_lines) then
                set line_diff__new_line to line_diff__new_lines[line_diff__idx]
            end
            if line_diff__old_line is not line_diff__new_line then
                if line_diff__idx < length(line_diff__old_lines) then
                    set line_diff__lines to push(line_diff__lines, "- " + line_diff__old_line)
                end
                if line_diff__idx < length(line_diff__new_lines) then
                    set line_diff__lines to push(line_diff__lines, "+ " + line_diff__new_line)
                end
            end
            set line_diff__idx to line_diff__idx + 1
        end
        give back line_diff__lines
    end

    to diff_for_path(diff_for_path__repo, diff_for_path__path)
        set diff_for_path__old_text to ""
        set diff_for_path__new_text to ""
        set diff_for_path__head to head_commit(diff_for_path__repo)
        if diff_for_path__head.id is not nothing then
            set diff_for_path__read to read_commit(diff_for_path__repo, diff_for_path__head.id)
            if diff_for_path__read.ok is yes then
                set diff_for_path__flat to flatten_tree(diff_for_path__repo, diff_for_path__read.commit.tree)
                if diff_for_path__flat.ok is yes then
                    for each diff_for_path__entry in diff_for_path__flat.entries
                        if diff_for_path__entry.path is diff_for_path__path then
                            set diff_for_path__blob to read_blob(diff_for_path__repo, diff_for_path__entry.id)
                            if diff_for_path__blob.ok is yes then
                                set diff_for_path__old_text to diff_for_path__blob.content
                            end
                        end
                    end
                end
            end
        end
        set diff_for_path__file to worktree_lookup(diff_for_path__repo, diff_for_path__path)
        if diff_for_path__file is not nothing then
            set diff_for_path__new_text to diff_for_path__file.content
        else
            set diff_for_path__index_entry to index_lookup(diff_for_path__repo, diff_for_path__path)
            if diff_for_path__index_entry is not nothing then
                set diff_for_path__blob to read_blob(diff_for_path__repo, diff_for_path__index_entry.id)
                if diff_for_path__blob.ok is yes then
                    set diff_for_path__new_text to diff_for_path__blob.content
                end
            end
        end
        give back line_diff(diff_for_path__old_text, diff_for_path__new_text)
    end

    // ---- TUI rendering ------------------------------------------------------

    to render_status_panel(render_status_panel__repo, render_status_panel__state)
        set render_status_panel__repo to refresh_worktree(render_status_panel__repo)
        set render_status_panel__rows to status_rows(render_status_panel__repo)
        set render_status_panel__lines to []
        if length(render_status_panel__rows) is 0 then
            set render_status_panel__lines to push(render_status_panel__lines, "  (clean) nothing to stage")
            give back render_status_panel__lines
        end
        set render_status_panel__selected to clamp_index(render_status_panel__state.status_selected, length(render_status_panel__rows))
        set render_status_panel__window to window_range(render_status_panel__selected, length(render_status_panel__rows), render_status_panel__state.page_size)
        set render_status_panel__idx to 0
        for each render_status_panel__row in render_status_panel__rows
            if render_status_panel__idx >= render_status_panel__window.start and render_status_panel__idx < render_status_panel__window.finish then
                set render_status_panel__marker to "  "
                if render_status_panel__idx is render_status_panel__selected then
                    set render_status_panel__marker to "> "
                end
                set render_status_panel__lines to push(render_status_panel__lines, render_status_panel__marker + render_status_panel__row.label)
            end
            set render_status_panel__idx to render_status_panel__idx + 1
        end
        set render_status_panel__current to render_status_panel__rows[render_status_panel__selected]
        set render_status_panel__diff to diff_for_path(render_status_panel__repo, render_status_panel__current.path)
        set render_status_panel__lines to push(render_status_panel__lines, "")
        set render_status_panel__lines to push(render_status_panel__lines, "--- diff: " + render_status_panel__current.path + " ---")
        if length(render_status_panel__diff) is 0 then
            set render_status_panel__lines to push(render_status_panel__lines, "  (no textual changes)")
        else
            set render_status_panel__diff_window to scroll_window(render_status_panel__state.diff_scroll, length(render_status_panel__diff), render_status_panel__state.page_size)
            set render_status_panel__shown to 0
            for each render_status_panel__diff_line in render_status_panel__diff
                if render_status_panel__shown >= render_status_panel__diff_window.start and render_status_panel__shown < render_status_panel__diff_window.finish then
                    set render_status_panel__lines to push(render_status_panel__lines, "  " + render_status_panel__diff_line)
                end
                set render_status_panel__shown to render_status_panel__shown + 1
            end
        end
        give back render_status_panel__lines
    end

    to render_commits_panel(render_commits_panel__repo, render_commits_panel__state)
        set render_commits_panel__graph to build_graph(render_commits_panel__repo)
        set render_commits_panel__lines to []
        if length(render_commits_panel__graph.nodes) is 0 then
            set render_commits_panel__lines to push(render_commits_panel__lines, "  (no commits)")
            give back render_commits_panel__lines
        end
        set render_commits_panel__selected to clamp_index(render_commits_panel__state.commit_selected, length(render_commits_panel__graph.nodes))
        set render_commits_panel__window to window_range(render_commits_panel__selected, length(render_commits_panel__graph.nodes), render_commits_panel__state.page_size)
        set render_commits_panel__idx to 0
        for each render_commits_panel__node in render_commits_panel__graph.nodes
            if render_commits_panel__idx >= render_commits_panel__window.start and render_commits_panel__idx < render_commits_panel__window.finish then
                set render_commits_panel__marker to "  "
                if render_commits_panel__idx is render_commits_panel__selected then
                    set render_commits_panel__marker to "> "
                end
                set render_commits_panel__tail to render_commits_panel__node.short
                if length(render_commits_panel__node.branches) > 0 then
                    set render_commits_panel__tail to render_commits_panel__tail + " (" + join(render_commits_panel__node.branches, ", ") + ")"
                end
                if render_commits_panel__node.head is yes and length(render_commits_panel__node.branches) is 0 then
                    set render_commits_panel__tail to render_commits_panel__tail + " (HEAD)"
                end
                set render_commits_panel__lines to push(render_commits_panel__lines, render_commits_panel__marker + render_commits_panel__node.graph + render_commits_panel__tail + " " + render_commits_panel__node.subject)
            end
            set render_commits_panel__idx to render_commits_panel__idx + 1
        end
        set render_commits_panel__current to render_commits_panel__graph.nodes[render_commits_panel__selected]
        set render_commits_panel__lines to push(render_commits_panel__lines, "")
        set render_commits_panel__lines to push(render_commits_panel__lines, "--- commit " + render_commits_panel__current.short + " ---")
        set render_commits_panel__lines to push(render_commits_panel__lines, "  parents: " + join(render_commits_panel__current.parents, " "))
        set render_commits_panel__lines to push(render_commits_panel__lines, "  tree:    " + short_id(render_commits_panel__current.tree))
        set render_commits_panel__lines to push(render_commits_panel__lines, "  subject: " + render_commits_panel__current.subject)
        give back render_commits_panel__lines
    end

    to render_branches_panel(render_branches_panel__repo, render_branches_panel__state)
        set render_branches_panel__branches to list_branches(render_branches_panel__repo)
        set render_branches_panel__lines to []
        if length(render_branches_panel__branches) is 0 then
            set render_branches_panel__lines to push(render_branches_panel__lines, "  (no branches)")
            give back render_branches_panel__lines
        end
        set render_branches_panel__selected to clamp_index(render_branches_panel__state.branch_selected, length(render_branches_panel__branches))
        set render_branches_panel__window to window_range(render_branches_panel__selected, length(render_branches_panel__branches), render_branches_panel__state.page_size)
        set render_branches_panel__idx to 0
        for each render_branches_panel__branch in render_branches_panel__branches
            if render_branches_panel__idx >= render_branches_panel__window.start and render_branches_panel__idx < render_branches_panel__window.finish then
                set render_branches_panel__marker to "  "
                if render_branches_panel__idx is render_branches_panel__selected then
                    set render_branches_panel__marker to "> "
                end
                set render_branches_panel__current_mark to " "
                if render_branches_panel__branch.head is yes then
                    set render_branches_panel__current_mark to "*"
                end
                set render_branches_panel__lines to push(render_branches_panel__lines, render_branches_panel__marker + render_branches_panel__current_mark + " " + render_branches_panel__branch.name + "  " + render_branches_panel__branch.short)
            end
            set render_branches_panel__idx to render_branches_panel__idx + 1
        end
        give back render_branches_panel__lines
    end

    to render_rebase_panel(render_rebase_panel__repo, render_rebase_panel__state)
        set render_rebase_panel__lines to []
        set render_rebase_panel__state_info to render_rebase_panel__repo.rebase
        if is_record(render_rebase_panel__state_info) then
            if render_rebase_panel__state_info.active is yes then
                set render_rebase_panel__lines to push(render_rebase_panel__lines, "  rebase in progress on " + render_rebase_panel__state_info.ref)
                set render_rebase_panel__lines to push(render_rebase_panel__lines, "  base   " + short_id(render_rebase_panel__state_info.base))
                set render_rebase_panel__lines to push(render_rebase_panel__lines, "  head   " + short_id(render_rebase_panel__state_info.head))
                if render_rebase_panel__state_info.paused is yes then
                    set render_rebase_panel__lines to push(render_rebase_panel__lines, "  paused after edit; type continue or abort")
                end
                for each render_rebase_panel__command in render_rebase_panel__state_info.todo
                    set render_rebase_panel__lines to push(render_rebase_panel__lines, "    " + render_rebase_panel__command.action + " " + short_id(render_rebase_panel__command.id) + " " + render_rebase_panel__command.message)
                end
                give back render_rebase_panel__lines
            end
        end
        set render_rebase_panel__base to ""
        if render_rebase_panel__state.mode is "rebase" then
            set render_rebase_panel__base to render_rebase_panel__state.pending_rebase_base
        end
        set render_rebase_panel__lines to push(render_rebase_panel__lines, "  base: '" + render_rebase_panel__base + "'  (type 'rebase BASE' to change)")
        set render_rebase_panel__todo_lines to rebase_lines_for(render_rebase_panel__repo, render_rebase_panel__state)
        if length(render_rebase_panel__todo_lines) is 0 then
            set render_rebase_panel__lines to push(render_rebase_panel__lines, "  (no commits in range)")
        else
            set render_rebase_panel__selected to clamp_index(render_rebase_panel__state.rebase_selected, length(render_rebase_panel__todo_lines))
            set render_rebase_panel__window to window_range(render_rebase_panel__selected, length(render_rebase_panel__todo_lines), render_rebase_panel__state.page_size)
            set render_rebase_panel__idx to 0
            for each render_rebase_panel__todo_line in render_rebase_panel__todo_lines
                if render_rebase_panel__idx >= render_rebase_panel__window.start and render_rebase_panel__idx < render_rebase_panel__window.finish then
                    set render_rebase_panel__marker to "  "
                    if render_rebase_panel__state.mode is "rebase" and render_rebase_panel__idx is render_rebase_panel__selected then
                        set render_rebase_panel__marker to "> "
                    end
                    set render_rebase_panel__lines to push(render_rebase_panel__lines, render_rebase_panel__marker + render_rebase_panel__todo_line)
                end
                set render_rebase_panel__idx to render_rebase_panel__idx + 1
            end
        end
        set render_rebase_panel__lines to push(render_rebase_panel__lines, "  actions: pick reword edit squash fixup drop | run | abort")
        give back render_rebase_panel__lines
    end

    to help_lines()
        give back ["Keys: tab panel, j/k move, g/end first/last, space stage, u unstage", "      a stage all, U unstage all, C commit, R rebase, r refresh", "      h/? help, c clear message, q quit. Commands: commit MSG, amend MSG, rebase BASE, run, abort", "      stage PATH, unstage PATH, branch NAME, branch-delete NAME, checkout NAME, fsck, continue"]
    end

    to panel_tabs(panel_tabs__state)
        set panel_tabs__parts to []
        for each panel_tabs__panel in PANELS
            if panel_tabs__panel is panel_tabs__state.panel then
                set panel_tabs__parts to push(panel_tabs__parts, "[" + panel_tabs__panel + "]")
            else
                set panel_tabs__parts to push(panel_tabs__parts, " " + panel_tabs__panel + " ")
            end
        end
        give back join(panel_tabs__parts, " ")
    end

    to render_screen(render_screen__repo, render_screen__state)
        set render_screen__current to status(render_screen__repo)
        set render_screen__graph to build_graph(render_screen__repo)
        set render_screen__lines to []
        set render_screen__header to APP_NAME + " v" + APP_VERSION + "  " + head_ref(render_screen__repo) + "  " + short_id(render_screen__current.head)
        set render_screen__header to render_screen__header + "  staged=" + to_text(length(render_screen__current.staged))
        set render_screen__header to render_screen__header + " unstaged=" + to_text(length(render_screen__current.unstaged))
        set render_screen__header to render_screen__header + " untracked=" + to_text(length(render_screen__current.untracked))
        set render_screen__lines to push(render_screen__lines, fit(render_screen__header, render_screen__state.width))
        set render_screen__lines to push(render_screen__lines, fit(panel_tabs(render_screen__state) + "  commits=" + to_text(length(render_screen__graph.nodes)), render_screen__state.width))
        if render_screen__state.panel is "status" then
            for each render_screen__line in render_status_panel(render_screen__repo, render_screen__state)
                set render_screen__lines to push(render_screen__lines, fit(render_screen__line, render_screen__state.width))
            end
        else if render_screen__state.panel is "commits" then
            for each render_screen__line in render_commits_panel(render_screen__repo, render_screen__state)
                set render_screen__lines to push(render_screen__lines, fit(render_screen__line, render_screen__state.width))
            end
        else if render_screen__state.panel is "branches" then
            for each render_screen__line in render_branches_panel(render_screen__repo, render_screen__state)
                set render_screen__lines to push(render_screen__lines, fit(render_screen__line, render_screen__state.width))
            end
        else
            for each render_screen__line in render_rebase_panel(render_screen__repo, render_screen__state)
                set render_screen__lines to push(render_screen__lines, fit(render_screen__line, render_screen__state.width))
            end
        end
        if render_screen__state.show_help is yes then
            set render_screen__lines to push(render_screen__lines, fit("", render_screen__state.width))
            for each render_screen__help_line in help_lines()
                set render_screen__lines to push(render_screen__lines, fit(render_screen__help_line, render_screen__state.width))
            end
        end
        set render_screen__status_text to render_screen__state.message
        if render_screen__state.mode is "commit" then
            set render_screen__status_text to "COMMIT> " + render_screen__state.message
        else if render_screen__state.mode is "rebase" then
            set render_screen__status_text to "REBASE> " + render_screen__state.message
        end
        set render_screen__lines to push(render_screen__lines, fit("  " + render_screen__status_text, render_screen__state.width))
        give back join(render_screen__lines, "\n")
    end

    // ---- formatting for the CLI ---------------------------------------------

    to format_status(format_status__repo)
        set format_status__current to status(format_status__repo)
        set format_status__lines to []
        for each format_status__item in format_status__current.staged
            set format_status__lines to push(format_status__lines, "staged    " + format_status__item.change + "  " + format_status__item.path)
        end
        for each format_status__item in format_status__current.unstaged
            set format_status__lines to push(format_status__lines, "unstaged  " + format_status__item.change + "  " + format_status__item.path)
        end
        for each format_status__path in format_status__current.untracked
            set format_status__lines to push(format_status__lines, "untracked " + format_status__path)
        end
        if length(format_status__lines) is 0 then
            set format_status__lines to push(format_status__lines, "working tree clean")
        end
        give back join(format_status__lines, "\n")
    end

    to format_branches(format_branches__repo)
        set format_branches__branches to list_branches(format_branches__repo)
        set format_branches__lines to []
        for each format_branches__branch in format_branches__branches
            set format_branches__marker to "  "
            if format_branches__branch.head is yes then
                set format_branches__marker to "* "
            end
            set format_branches__lines to push(format_branches__lines, format_branches__marker + format_branches__branch.name + "  " + format_branches__branch.short)
        end
        if length(format_branches__lines) is 0 then
            set format_branches__lines to push(format_branches__lines, "(no branches)")
        end
        give back join(format_branches__lines, "\n")
    end

    to format_tags(format_tags__repo)
        set format_tags__tags to list_tags(format_tags__repo)
        set format_tags__lines to []
        for each format_tags__tag in format_tags__tags
            set format_tags__lines to push(format_tags__lines, format_tags__tag.name + "  " + format_tags__tag.short)
        end
        if length(format_tags__lines) is 0 then
            set format_tags__lines to push(format_tags__lines, "(no tags)")
        end
        give back join(format_tags__lines, "\n")
    end

    to format_refs(format_refs__repo)
        set format_refs__refs to sort(format_refs__repo.refs, "name")
        set format_refs__lines to []
        for each format_refs__ref in format_refs__refs
            set format_refs__lines to push(format_refs__lines, format_refs__ref.id + " " + format_refs__ref.name)
        end
        give back join(format_refs__lines, "\n")
    end

    to status_json(status_json__repo)
        set status_json__current to status(status_json__repo)
        give back json.stringify({head: status_json__current.head, branch: status_json__current.branch, staged: status_json__current.staged, unstaged: status_json__current.unstaged, untracked: status_json__current.untracked, clean: status_json__current.clean})
    end

    // Machine-readable status in the familiar two-column porcelain layout:
    // X is the staged change, Y the work-tree change, and untracked paths use
    // "??". A path can carry both columns (for example "MM") when the index
    // and work tree differ in different ways.
    to status_porcelain(status_porcelain__repo)
        set status_porcelain__current to status(status_porcelain__repo)
        set status_porcelain__paths to []
        for each status_porcelain__item in status_porcelain__current.staged
            if not (status_porcelain__item.path is in status_porcelain__paths) then
                set status_porcelain__paths to push(status_porcelain__paths, status_porcelain__item.path)
            end
        end
        for each status_porcelain__item in status_porcelain__current.unstaged
            if not (status_porcelain__item.path is in status_porcelain__paths) then
                set status_porcelain__paths to push(status_porcelain__paths, status_porcelain__item.path)
            end
        end
        for each status_porcelain__path in status_porcelain__current.untracked
            if not (status_porcelain__path is in status_porcelain__paths) then
                set status_porcelain__paths to push(status_porcelain__paths, status_porcelain__path)
            end
        end
        set status_porcelain__lines to []
        for each status_porcelain__path in sort(status_porcelain__paths)
            set status_porcelain__x to " "
            set status_porcelain__y to " "
            for each status_porcelain__item in status_porcelain__current.staged
                if status_porcelain__item.path is status_porcelain__path then
                    if status_porcelain__item.change is "added" then
                        set status_porcelain__x to "A"
                    else if status_porcelain__item.change is "deleted" then
                        set status_porcelain__x to "D"
                    else
                        set status_porcelain__x to "M"
                    end
                end
            end
            for each status_porcelain__item in status_porcelain__current.unstaged
                if status_porcelain__item.path is status_porcelain__path then
                    if status_porcelain__item.change is "deleted" then
                        set status_porcelain__y to "D"
                    else
                        set status_porcelain__y to "M"
                    end
                end
            end
            if status_porcelain__x is " " and status_porcelain__y is " " then
                set status_porcelain__lines to push(status_porcelain__lines, "?? " + status_porcelain__path)
            else
                set status_porcelain__lines to push(status_porcelain__lines, status_porcelain__x + status_porcelain__y + " " + status_porcelain__path)
            end
        end
        give back join(status_porcelain__lines, "\n")
    end

    to graph_json_limited(graph_json_limited__repo, graph_json_limited__count)
        set graph_json_limited__graph to build_graph(graph_json_limited__repo)
        set graph_json_limited__nodes to []
        for each graph_json_limited__node in take_first(graph_json_limited__graph.nodes, graph_json_limited__count)
            set graph_json_limited__nodes to push(graph_json_limited__nodes, {id: graph_json_limited__node.id, short: graph_json_limited__node.short, subject: graph_json_limited__node.subject, parents: graph_json_limited__node.parents, branches: graph_json_limited__node.branches, head: graph_json_limited__node.head})
        end
        give back json.stringify({nodes: graph_json_limited__nodes, summary: graph_json_limited__graph.summary, missing: graph_json_limited__graph.missing})
    end

    to graph_json(graph_json__repo)
        give back graph_json_limited(graph_json__repo, -1)
    end

    // ---- CLI ----------------------------------------------------------------

    to usage()
        give back "app-lazygit - terminal Git TUI with staging, commit graph and interactive rebase\n\nUsage:\n  rb run src/app-lazygit.rb [--repo DIR] <command> [options]\n\nCommands:\n  init [DIR]                       Create repository metadata\n  status [--porcelain]             Show staged, unstaged and untracked paths\n  log | graph [--oneline] [--max-count N]\n                                    Render the commit graph\n  cat-file | show TARGET           Print an object body (id, prefix, or ref)\n  rev-parse TARGET [--short]       Resolve a ref or object prefix to an id\n  diff [PATH]                      Show line diffs for PATH or changed paths\n  ls-files | index [PATH...]       List indexed paths\n  count-objects | stats            Count objects, refs and index entries\n  stage PATH...                    Stage paths from the work tree\n  unstage PATH...                  Reset paths back to HEAD\n  stage-all                        Stage the whole work tree\n  unstage-all                      Reset the index to HEAD\n  commit -m MESSAGE [--author WHO] Commit the staged snapshot\n  branches                         List branches\n  branch NAME                      Create a branch at HEAD\n  branch [--list|-l]               List branches\n  branch --show-current            Print the current branch\n  branch --move OLD NEW            Rename a branch (NEW only renames the current one)\n  branch-delete NAME [--force]     Delete a branch\n  tags | tag [-l] [NAME [TARGET]]  List or create tags; -d NAME deletes\n  tag-delete NAME                  Delete a tag\n  show-ref | refs                  List all refs\n  rm [--cached] PATH...            Remove paths from the index and work tree\n  reset [PATH...]                  Reset paths or the whole index to HEAD\n  checkout NAME                    Move HEAD to a branch, tag or commit\n  fsck                             Verify object, ref, index and rebase integrity\n  repair                           Drop corrupt or duplicate object records\n  recover                          Restore metadata from backups and repairs\n  backup                           Refresh .bak copies from valid metadata\n  backups                          Report primary and backup metadata state\n  gc [--dry-run]                   Remove unreachable objects\n  lock | unlock                    Inspect or remove the repository lock\n  lock-acquire | lock-refresh TOKEN | lock-release TOKEN\n                                    Acquire, refresh or release the lock\n  todo [--base ID]                 Print a default rebase todo\n  rebase --base ID [--todo FILE]   Run an interactive rebase\n  continue | abort                 Continue or abort a paused rebase\n  tui                              Start the terminal interface (default)\n  help                             Show this help\n\nOptions:\n  --repo DIR, -C DIR   Repository root (default '.')\n  --once               Render one TUI frame and exit\n  --json               Emit structured JSON where supported\n  --page-size N        Visible rows in the TUI\n  --message MSG, -m    Commit message\n  --author WHO         Commit author, e.g. 'Ada <ada@example.test>'\n  --base ID            Rebase base commit\n  --todo FILE          Rebase todo file\n  --amend              Amend the tip commit instead of creating a new one\n  --force, -f          Allow deleting the checked out branch\n  --short              Print short object ids\n  --oneline            One line per commit for log\n  --show-current       Print the checked out branch name\n  --move               Rename a branch when used with the branch command\n  --porcelain          Print status in machine-readable XY format\n  --cached             Keep the work tree file when running rm\n  --max-count N        Limit log and graph output to N commits\n  --dry-run, -n        Report changes without writing them\n  --repair             Repair the object database before continuing\n  --stale-lock-age N   Treat locks older than N seconds as stale\n\nRedblue has line-oriented input, so every TUI key is followed by Enter. That\nlimitation is recorded in docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md as LAZYGIT-002.\n"
    end

    to default_options()
        give back {command: "tui", has_command: no, repo: ".", once: no, json: no, help: no, version: no, amend: no, force: no, short: no, dry_run: no, repair: no, name_only: no, oneline: no, show_current: no, cached: no, delete: no, list: no, move: no, porcelain: no, max_count: -1, message: "", author: DEFAULT_AUTHOR, base: "", todo_file: "", ref: "", stale_lock_age: 0, page_size: DEFAULT_PAGE_SIZE, positional: [], unknown: [], errors: []}
    end

    to parse_value_option(parse_value_option__options, parse_value_option__name, parse_value_option__value)
        if parse_value_option__name is "repo" then
            set parse_value_option__options.repo to parse_value_option__value
        else if parse_value_option__name is "message" then
            set parse_value_option__options.message to parse_value_option__value
        else if parse_value_option__name is "author" then
            set parse_value_option__options.author to parse_value_option__value
        else if parse_value_option__name is "base" then
            set parse_value_option__options.base to parse_value_option__value
        else if parse_value_option__name is "todo" then
            set parse_value_option__options.todo_file to parse_value_option__value
        else if parse_value_option__name is "ref" then
            set parse_value_option__options.ref to parse_value_option__value
        else if parse_value_option__name is "page-size" then
            set parse_value_option__parsed to 0
            try
                set parse_value_option__parsed to to_number(parse_value_option__value)
            catch error
                set parse_value_option__parsed to 0
            end
            if parse_value_option__parsed <= 0 then
                set parse_value_option__options.errors to push(parse_value_option__options.errors, "invalid value for --page-size: " + parse_value_option__value)
            else
                set parse_value_option__options.page_size to floor(parse_value_option__parsed)
            end
        else if parse_value_option__name is "stale-lock-age" then
            set parse_value_option__parsed to 0
            try
                set parse_value_option__parsed to to_number(parse_value_option__value)
            catch error
                set parse_value_option__parsed to 0
            end
            if parse_value_option__parsed <= 0 then
                set parse_value_option__options.errors to push(parse_value_option__options.errors, "invalid value for --stale-lock-age: " + parse_value_option__value)
            else
                set parse_value_option__options.stale_lock_age to floor(parse_value_option__parsed)
            end
        else if parse_value_option__name is "max-count" then
            set parse_value_option__parsed to 0
            set parse_value_option__parsed_ok to yes
            try
                set parse_value_option__parsed to to_number(parse_value_option__value)
            catch error
                set parse_value_option__parsed_ok to no
            end
            if parse_value_option__parsed_ok is no or parse_value_option__parsed < 0 or floor(parse_value_option__parsed) is not parse_value_option__parsed then
                set parse_value_option__options.errors to push(parse_value_option__options.errors, "invalid value for --max-count: " + parse_value_option__value)
            else
                set parse_value_option__options.max_count to floor(parse_value_option__parsed)
            end
        else
            set parse_value_option__options.unknown to push(parse_value_option__options.unknown, "--" + parse_value_option__name)
        end
        give back parse_value_option__options
    end

    to parse_args(parse_args__arguments)
        set parse_args__options to default_options()
        set parse_args__idx to 0
        while parse_args__idx < length(parse_args__arguments)
            set parse_args__token to parse_args__arguments[parse_args__idx]
            if parse_args__token is "--help" or parse_args__token is "-h" then
                set parse_args__options.help to yes
                set parse_args__idx to parse_args__idx + 1
            else if parse_args__token is "--version" then
                set parse_args__options.version to yes
                set parse_args__idx to parse_args__idx + 1
            else if parse_args__token is "--once" then
                set parse_args__options.once to yes
                set parse_args__idx to parse_args__idx + 1
            else if parse_args__token is "--json" then
                set parse_args__options.json to yes
                set parse_args__idx to parse_args__idx + 1
            else if parse_args__token is "--amend" then
                set parse_args__options.amend to yes
                set parse_args__idx to parse_args__idx + 1
            else if parse_args__token is "--force" or parse_args__token is "-f" then
                set parse_args__options.force to yes
                set parse_args__idx to parse_args__idx + 1
            else if parse_args__token is "--short" then
                set parse_args__options.short to yes
                set parse_args__idx to parse_args__idx + 1
            else if parse_args__token is "--dry-run" or parse_args__token is "-n" then
                set parse_args__options.dry_run to yes
                set parse_args__idx to parse_args__idx + 1
            else if parse_args__token is "--repair" then
                set parse_args__options.repair to yes
                set parse_args__idx to parse_args__idx + 1
            else if parse_args__token is "--name-only" then
                set parse_args__options.name_only to yes
                set parse_args__idx to parse_args__idx + 1
            else if parse_args__token is "--oneline" then
                set parse_args__options.oneline to yes
                set parse_args__idx to parse_args__idx + 1
            else if parse_args__token is "--show-current" then
                set parse_args__options.show_current to yes
                set parse_args__idx to parse_args__idx + 1
            else if parse_args__token is "--move" then
                set parse_args__options.move to yes
                set parse_args__idx to parse_args__idx + 1
            else if parse_args__token is "--porcelain" then
                set parse_args__options.porcelain to yes
                set parse_args__idx to parse_args__idx + 1
            else if parse_args__token is "--cached" then
                set parse_args__options.cached to yes
                set parse_args__idx to parse_args__idx + 1
            else if parse_args__token is "--delete" or parse_args__token is "-d" then
                set parse_args__options.delete to yes
                set parse_args__idx to parse_args__idx + 1
            else if parse_args__token is "--list" or parse_args__token is "-l" then
                set parse_args__options.list to yes
                set parse_args__idx to parse_args__idx + 1
            else if parse_args__token is "--repo" or parse_args__token is "-C" or parse_args__token is "--message" or parse_args__token is "-m" or parse_args__token is "--author" or parse_args__token is "--base" or parse_args__token is "--todo" or parse_args__token is "--ref" or parse_args__token is "--page-size" or parse_args__token is "--stale-lock-age" or parse_args__token is "--max-count" then
                if parse_args__idx + 1 >= length(parse_args__arguments) then
                    set parse_args__options.errors to push(parse_args__options.errors, parse_args__token + " needs a value")
                    set parse_args__idx to parse_args__idx + 1
                else
                    set parse_args__name to text.slice(parse_args__token, 2, length(parse_args__token) - 2)
                    if parse_args__token is "-C" then
                        set parse_args__name to "repo"
                    else if parse_args__token is "-m" then
                        set parse_args__name to "message"
                    end
                    set parse_args__options to parse_value_option(parse_args__options, parse_args__name, parse_args__arguments[parse_args__idx + 1])
                    set parse_args__idx to parse_args__idx + 2
                end
            else if starts_with(parse_args__token, "--") and text.contains(parse_args__token, "=") then
                set parse_args__separator to text.index_of(parse_args__token, "=")
                set parse_args__name to text.slice(parse_args__token, 2, parse_args__separator - 2)
                set parse_args__value to text.slice(parse_args__token, parse_args__separator + 1, length(parse_args__token) - parse_args__separator - 1)
                set parse_args__options to parse_value_option(parse_args__options, parse_args__name, parse_args__value)
                set parse_args__idx to parse_args__idx + 1
            else if starts_with(parse_args__token, "-") then
                set parse_args__options.unknown to push(parse_args__options.unknown, parse_args__token)
                set parse_args__idx to parse_args__idx + 1
            else
                if parse_args__options.has_command is no then
                    set parse_args__options.command to lowercase(parse_args__token)
                    set parse_args__options.has_command to yes
                else
                    set parse_args__options.positional to push(parse_args__options.positional, parse_args__token)
                end
                set parse_args__idx to parse_args__idx + 1
            end
        end
        give back parse_args__options
    end

    to read_text_file(read_text_file__path)
        if not files.exists(read_text_file__path) then
            give back {ok: no, text: "", message: "File not found: " + read_text_file__path}
        end
        try
            give back {ok: yes, text: files.read(read_text_file__path), message: ""}
        catch error of Error read_text_file__problem
            give back {ok: no, text: "", message: "Cannot read " + read_text_file__path + ": " + read_text_file__problem.message}
        end
    end

    to cli_resolve_object(cli_resolve_object__repo, cli_resolve_object__target)
        if is_blank_text(cli_resolve_object__target) then
            give back {ok: no, id: "", message: "Object target must be non-empty text."}
        end
        set cli_resolve_object__clean to trim(cli_resolve_object__target)
        if object_exists(cli_resolve_object__repo, cli_resolve_object__clean) then
            give back {ok: yes, id: cli_resolve_object__clean, message: ""}
        end
        set cli_resolve_object__ref to resolve_ref(cli_resolve_object__repo, cli_resolve_object__clean)
        if cli_resolve_object__ref.id is not nothing then
            if object_exists(cli_resolve_object__repo, cli_resolve_object__ref.id) then
                give back {ok: yes, id: cli_resolve_object__ref.id, message: ""}
            end
        end
        set cli_resolve_object__matches to []
        for each cli_resolve_object__item in cli_resolve_object__repo.objects
            if starts_with(cli_resolve_object__item.id, cli_resolve_object__clean) then
                set cli_resolve_object__matches to push(cli_resolve_object__matches, cli_resolve_object__item.id)
            end
        end
        if length(cli_resolve_object__matches) is 0 then
            give back {ok: no, id: "", message: "Unknown object: " + cli_resolve_object__clean}
        end
        if length(cli_resolve_object__matches) > 1 then
            give back {ok: no, id: "", message: "Ambiguous object prefix: " + cli_resolve_object__clean}
        end
        give back {ok: yes, id: cli_resolve_object__matches[0], message: ""}
    end

    to cli_cat_file(cli_cat_file__repo, cli_cat_file__options)
        if length(cli_cat_file__options.positional) is not 1 then
            give back {ok: no, output: "", changed: no, message: "cat-file needs exactly one object id, prefix, or ref"}
        end
        set cli_cat_file__resolved to cli_resolve_object(cli_cat_file__repo, cli_cat_file__options.positional[0])
        if cli_cat_file__resolved.ok is no then
            give back {ok: no, output: "", changed: no, message: cli_cat_file__resolved.message}
        end
        set cli_cat_file__read to read_object(cli_cat_file__repo, cli_cat_file__resolved.id)
        if cli_cat_file__read.ok is no then
            give back {ok: no, output: "", changed: no, message: cli_cat_file__read.message}
        end
        if cli_cat_file__options.json is yes then
            give back {ok: yes, output: json.stringify(cli_cat_file__read.obj), changed: no, message: ""}
        end
        give back {ok: yes, output: object_body(cli_cat_file__read.obj), changed: no, message: ""}
    end

    to cli_rev_parse(cli_rev_parse__repo, cli_rev_parse__options)
        if length(cli_rev_parse__options.positional) is not 1 then
            give back {ok: no, output: "", changed: no, message: "rev-parse needs exactly one object id, prefix, or ref"}
        end
        set cli_rev_parse__resolved to cli_resolve_object(cli_rev_parse__repo, cli_rev_parse__options.positional[0])
        if cli_rev_parse__resolved.ok is no then
            give back {ok: no, output: "", changed: no, message: cli_rev_parse__resolved.message}
        end
        if cli_rev_parse__options.json is yes then
            give back {ok: yes, output: json.stringify({id: cli_rev_parse__resolved.id, short: short_id(cli_rev_parse__resolved.id)}), changed: no, message: ""}
        end
        if cli_rev_parse__options.short is yes then
            give back {ok: yes, output: short_id(cli_rev_parse__resolved.id), changed: no, message: ""}
        end
        give back {ok: yes, output: cli_rev_parse__resolved.id, changed: no, message: ""}
    end

    to cli_ls_files(cli_ls_files__repo, cli_ls_files__options)
        set cli_ls_files__filters to []
        for each cli_ls_files__arg in cli_ls_files__options.positional
            set cli_ls_files__safe to safe_repo_path(cli_ls_files__arg)
            if cli_ls_files__safe.ok is no then
                give back {ok: no, output: "", changed: no, message: cli_ls_files__safe.message}
            end
            set cli_ls_files__filters to push(cli_ls_files__filters, cli_ls_files__safe.path)
        end
        set cli_ls_files__entries to []
        for each cli_ls_files__entry in sort(cli_ls_files__repo.index, "path")
            set cli_ls_files__include to no
            if length(cli_ls_files__filters) is 0 then
                set cli_ls_files__include to yes
            else
                for each cli_ls_files__filter in cli_ls_files__filters
                    if cli_ls_files__entry.path is cli_ls_files__filter or starts_with(cli_ls_files__entry.path, cli_ls_files__filter + "/") then
                        set cli_ls_files__include to yes
                    end
                end
            end
            if cli_ls_files__include is yes then
                set cli_ls_files__entries to push(cli_ls_files__entries, cli_ls_files__entry)
            end
        end
        if cli_ls_files__options.json is yes then
            give back {ok: yes, output: json.stringify(cli_ls_files__entries), changed: no, message: ""}
        end
        set cli_ls_files__lines to []
        for each cli_ls_files__entry in cli_ls_files__entries
            set cli_ls_files__lines to push(cli_ls_files__lines, cli_ls_files__entry.path)
        end
        give back {ok: yes, output: join(cli_ls_files__lines, "\n"), changed: no, message: ""}
    end

    to cli_diff(cli_diff__repo, cli_diff__options)
        if length(cli_diff__options.positional) > 1 then
            give back {ok: no, output: "", changed: no, message: "diff accepts at most one path"}
        end
        set cli_diff__paths to []
        if length(cli_diff__options.positional) is 1 then
            set cli_diff__safe to safe_repo_path(cli_diff__options.positional[0])
            if cli_diff__safe.ok is no then
                give back {ok: no, output: "", changed: no, message: cli_diff__safe.message}
            end
            set cli_diff__paths to push(cli_diff__paths, cli_diff__safe.path)
        else
            set cli_diff__current to status(cli_diff__repo)
            for each cli_diff__item in cli_diff__current.staged
                if not (cli_diff__item.path is in cli_diff__paths) then
                    set cli_diff__paths to push(cli_diff__paths, cli_diff__item.path)
                end
            end
            for each cli_diff__item in cli_diff__current.unstaged
                if not (cli_diff__item.path is in cli_diff__paths) then
                    set cli_diff__paths to push(cli_diff__paths, cli_diff__item.path)
                end
            end
            for each cli_diff__path in cli_diff__current.untracked
                if not (cli_diff__path is in cli_diff__paths) then
                    set cli_diff__paths to push(cli_diff__paths, cli_diff__path)
                end
            end
        end
        set cli_diff__paths to sort(cli_diff__paths)
        set cli_diff__records to []
        set cli_diff__lines to []
        for each cli_diff__path in cli_diff__paths
            set cli_diff__diff to diff_for_path(cli_diff__repo, cli_diff__path)
            set cli_diff__records to push(cli_diff__records, {path: cli_diff__path, lines: cli_diff__diff})
            if length(cli_diff__paths) > 1 then
                set cli_diff__lines to push(cli_diff__lines, "--- " + cli_diff__path + " ---")
            end
            for each cli_diff__line in cli_diff__diff
                set cli_diff__lines to push(cli_diff__lines, cli_diff__line)
            end
        end
        if cli_diff__options.json is yes then
            give back {ok: yes, output: json.stringify(cli_diff__records), changed: no, message: ""}
        end
        if length(cli_diff__lines) is 0 then
            give back {ok: yes, output: "(no changes)", changed: no, message: ""}
        end
        give back {ok: yes, output: join(cli_diff__lines, "\n"), changed: no, message: ""}
    end

    to cli_count_objects(cli_count_objects__repo)
        set cli_count_objects__blobs to 0
        set cli_count_objects__trees to 0
        set cli_count_objects__commits to 0
        for each cli_count_objects__item in cli_count_objects__repo.objects
            if cli_count_objects__item.obj.type is OBJ_BLOB then
                set cli_count_objects__blobs to cli_count_objects__blobs + 1
            else if cli_count_objects__item.obj.type is OBJ_TREE then
                set cli_count_objects__trees to cli_count_objects__trees + 1
            else if cli_count_objects__item.obj.type is OBJ_COMMIT then
                set cli_count_objects__commits to cli_count_objects__commits + 1
            end
        end
        give back {objects: length(cli_count_objects__repo.objects), blobs: cli_count_objects__blobs, trees: cli_count_objects__trees, commits: cli_count_objects__commits, refs: length(cli_count_objects__repo.refs), index: length(cli_count_objects__repo.index), head: head_commit(cli_count_objects__repo).id}
    end

    to cli_count_objects_text(cli_count_objects_text__repo)
        set cli_count_objects_text__counts to cli_count_objects(cli_count_objects_text__repo)
        give back join(["objects " + to_text(cli_count_objects_text__counts.objects), "blobs " + to_text(cli_count_objects_text__counts.blobs), "trees " + to_text(cli_count_objects_text__counts.trees), "commits " + to_text(cli_count_objects_text__counts.commits), "refs " + to_text(cli_count_objects_text__counts.refs), "index " + to_text(cli_count_objects_text__counts.index)], "\n")
    end

    to cli_lock_text(cli_lock_text__repo)
        set cli_lock_text__status to lock_info(cli_lock_text__repo)
        if cli_lock_text__status.locked is no then
            give back "No lock present."
        end
        if cli_lock_text__status.corrupt is yes then
            give back "Lock is corrupt or unreadable. Run 'unlock' to remove it."
        end
        set cli_lock_text__stale to "fresh"
        if cli_lock_text__status.stale is yes then
            set cli_lock_text__stale to "stale"
        end
        give back "Lock held by pid " + to_text(cli_lock_text__status.payload.pid) + " for " + to_text(cli_lock_text__status.age) + "s (" + cli_lock_text__stale + ")."
    end

    to cli_repair(cli_repair__root)
        set cli_repair__result to repair_root(cli_repair__root)
        if cli_repair__result.ok is no then
            give back {ok: no, output: "", changed: no, before: cli_repair__result.before, after: cli_repair__result.after, dropped: cli_repair__result.dropped, ok_repo: no, issues: [], message: cli_repair__result.message}
        end
        set cli_repair__loaded to load_repo(cli_repair__root)
        if cli_repair__loaded.ok is no then
            give back {ok: no, output: "", changed: cli_repair__result.dropped > 0, before: cli_repair__result.before, after: cli_repair__result.after, dropped: cli_repair__result.dropped, ok_repo: no, issues: [cli_repair__loaded.message], message: cli_repair__loaded.message}
        end
        set cli_repair__checked to fsck_repo(cli_repair__loaded.repo)
        set cli_repair__text to "Repaired object database: " + to_text(cli_repair__result.before) + " -> " + to_text(cli_repair__result.after) + " records, dropped " + to_text(cli_repair__result.dropped) + "."
        if cli_repair__checked.ok is no then
            set cli_repair__text to cli_repair__text + " Remaining issue: " + cli_repair__checked.message
        end
        give back {ok: cli_repair__checked.ok, output: cli_repair__text, changed: cli_repair__result.dropped > 0, before: cli_repair__result.before, after: cli_repair__result.after, dropped: cli_repair__result.dropped, ok_repo: cli_repair__checked.ok, issues: cli_repair__checked.issues, message: cli_repair__checked.message}
    end

    to cli_recover(cli_recover__root)
        set cli_recover__result to load_repo_recovering(cli_recover__root)
        if cli_recover__result.ok is no then
            give back {ok: no, output: "", changed: no, recovered: no, repaired: cli_recover__result.repaired, restored: cli_recover__result.restored, ok_repo: no, issues: [], message: cli_recover__result.message}
        end
        set cli_recover__checked to fsck_repo(cli_recover__result.repo)
        set cli_recover__parts to ["Recovered repository."]
        set cli_recover__parts to push(cli_recover__parts, "repaired=" + to_text(cli_recover__result.repaired) + " restored=" + to_text(length(cli_recover__result.restored)))
        if length(cli_recover__result.restored) > 0 then
            set cli_recover__parts to push(cli_recover__parts, "restored: " + join(cli_recover__result.restored, ", "))
        end
        if cli_recover__checked.ok is no then
            set cli_recover__parts to push(cli_recover__parts, "remaining issue: " + cli_recover__checked.message)
        end
        set cli_recover__output to join(cli_recover__parts, "\n")
        if cli_recover__result.recovered is no then
            set cli_recover__output to "Repository loaded without recovery.\n" + cli_recover__output
        end
        give back {ok: cli_recover__checked.ok, output: cli_recover__output, changed: cli_recover__result.recovered, recovered: cli_recover__result.recovered, repaired: cli_recover__result.repaired, restored: cli_recover__result.restored, ok_repo: cli_recover__checked.ok, issues: cli_recover__checked.issues, message: cli_recover__checked.message}
    end

    to cli_gc(cli_gc__repo, cli_gc__options)
        set cli_gc__result to gc_repo(cli_gc__repo, cli_gc__options.dry_run)
        if cli_gc__result.ok is no then
            give back {ok: no, output: "", changed: no, message: cli_gc__result.message}
        end
        if cli_gc__options.json is yes then
            give back {ok: yes, output: json.stringify({before: cli_gc__result.before, after: cli_gc__result.after, removed: cli_gc__result.removed, dry_run: cli_gc__result.dry_run, removed_ids: cli_gc__result.removed_ids}), changed: cli_gc__result.dry_run is no and cli_gc__result.removed > 0, message: ""}
        end
        set cli_gc__prefix to "Collected"
        if cli_gc__result.dry_run is yes then
            set cli_gc__prefix to "Would collect"
        end
        give back {ok: yes, output: cli_gc__prefix + " " + to_text(cli_gc__result.removed) + " objects (" + to_text(cli_gc__result.before) + " -> " + to_text(cli_gc__result.after) + ").", changed: cli_gc__result.dry_run is no and cli_gc__result.removed > 0, message: ""}
    end

    to cli_branch_current(cli_branch_current__repo, cli_branch_current__options)
        set cli_branch_current__target to head_ref(cli_branch_current__repo)
        set cli_branch_current__branch to cli_branch_current__target
        if starts_with(cli_branch_current__target, "refs/heads/") then
            set cli_branch_current__branch to text.slice(cli_branch_current__target, 11, length(cli_branch_current__target) - 11)
        end
        if cli_branch_current__options.json is yes then
            give back {ok: yes, output: json.stringify({head: cli_branch_current__target, branch: cli_branch_current__branch}), changed: no, message: ""}
        end
        give back {ok: yes, output: cli_branch_current__branch, changed: no, message: ""}
    end

    to cli_log_oneline_limited(cli_log_oneline_limited__repo, cli_log_oneline_limited__count)
        set cli_log_oneline_limited__graph to build_graph(cli_log_oneline_limited__repo)
        set cli_log_oneline_limited__lines to []
        for each cli_log_oneline_limited__node in take_first(cli_log_oneline_limited__graph.nodes, cli_log_oneline_limited__count)
            set cli_log_oneline_limited__lines to push(cli_log_oneline_limited__lines, cli_log_oneline_limited__node.short + " " + cli_log_oneline_limited__node.subject)
        end
        give back join(cli_log_oneline_limited__lines, "\n")
    end

    to cli_log_oneline(cli_log_oneline__repo)
        give back cli_log_oneline_limited(cli_log_oneline__repo, -1)
    end

    to cli_is_mutating(cli_is_mutating__options)
        set cli_is_mutating__command to cli_is_mutating__options.command
        if cli_is_mutating__command is "stage" or cli_is_mutating__command is "unstage" or cli_is_mutating__command is "stage-all" or cli_is_mutating__command is "unstage-all" then
            give back yes
        end
        if cli_is_mutating__command is "commit" or cli_is_mutating__command is "branch" or cli_is_mutating__command is "branch-delete" or cli_is_mutating__command is "checkout" then
            give back yes
        end
        if cli_is_mutating__command is "rm" or cli_is_mutating__command is "reset" or cli_is_mutating__command is "tag-delete" then
            give back yes
        end
        if cli_is_mutating__command is "tag" and length(cli_is_mutating__options.positional) > 0 then
            give back yes
        end
        if cli_is_mutating__command is "rebase" or cli_is_mutating__command is "continue" or cli_is_mutating__command is "abort" then
            give back yes
        end
        if cli_is_mutating__command is "repair" or cli_is_mutating__command is "recover" or cli_is_mutating__command is "backup" then
            give back yes
        end
        if cli_is_mutating__command is "gc" and cli_is_mutating__options.dry_run is no then
            give back yes
        end
        give back no
    end

    to run_cli_command(run_cli_command__options)
        set run_cli__options to run_cli_command__options
        if run_cli__options.help is yes then
            give back {ok: yes, output: usage(), changed: no, message: ""}
        end
        if run_cli__options.version is yes then
            give back {ok: yes, output: APP_NAME + " " + APP_VERSION, changed: no, message: ""}
        end
        if length(run_cli__options.errors) > 0 then
            give back {ok: no, output: "", changed: no, message: run_cli__options.errors[0]}
        end
        if length(run_cli__options.unknown) > 0 then
            give back {ok: no, output: "", changed: no, message: "Unknown option: " + run_cli__options.unknown[0]}
        end
        if run_cli__options.command is "init" then
            set run_cli__target to run_cli__options.repo
            if length(run_cli__options.positional) > 0 then
                set run_cli__target to run_cli__options.positional[0]
            end
            set run_cli__created to init_repo(run_cli__target)
            if run_cli__created.ok is no then
                give back {ok: no, output: "", changed: no, message: run_cli__created.message}
            end
            if run_cli__created.created is yes then
                set run_cli__saved to save_repo(run_cli__created.repo)
                give back {ok: run_cli__saved.ok, output: "Initialized app-lazygit repository at " + run_cli__target + ".", changed: yes, message: run_cli__saved.message}
            end
            give back {ok: yes, output: "Repository already exists at " + run_cli__target + ".", changed: no, message: ""}
        end
        // Lock inspection, recovery and unlock operate on metadata paths rather
        // than a fully loaded repository, so they still work when metadata is
        // corrupt or absent.
        if run_cli__options.command is "lock" then
            set run_cli__lock_view to {root: run_cli__options.repo, paths: store_paths(run_cli__options.repo)}
            if run_cli__options.json is yes then
                give back {ok: yes, output: json.stringify(lock_info(run_cli__lock_view)), changed: no, message: ""}
            end
            give back {ok: yes, output: cli_lock_text(run_cli__lock_view), changed: no, message: ""}
        end
        if run_cli__options.command is "unlock" then
            set run_cli__lock_view to {root: run_cli__options.repo, paths: store_paths(run_cli__options.repo)}
            set run_cli__removed to release_lock(run_cli__lock_view)
            if run_cli__removed is yes then
                give back {ok: yes, output: "Removed repository lock.", changed: yes, message: ""}
            end
            give back {ok: yes, output: "No lock present.", changed: no, message: ""}
        end
        if run_cli__options.command is "lock-acquire" then
            set run_cli__lock_view to {root: run_cli__options.repo, paths: store_paths(run_cli__options.repo)}
            set run_cli__acquired to acquire_lock_aged(run_cli__lock_view, run_cli__options.stale_lock_age)
            if run_cli__acquired.ok is no then
                give back {ok: no, output: "", changed: no, message: run_cli__acquired.message}
            end
            if run_cli__options.json is yes then
                give back {ok: yes, output: json.stringify({token: run_cli__acquired.token, pid: current_pid("/proc"), status: run_cli__acquired.status}), changed: yes, message: ""}
            end
            give back {ok: yes, output: run_cli__acquired.token, changed: yes, message: ""}
        end
        if run_cli__options.command is "lock-refresh" then
            if length(run_cli__options.positional) is 0 then
                give back {ok: no, output: "", changed: no, message: "lock-refresh needs a token"}
            end
            set run_cli__lock_view to {root: run_cli__options.repo, paths: store_paths(run_cli__options.repo)}
            if refresh_lock(run_cli__lock_view, run_cli__options.positional[0]) is no then
                give back {ok: no, output: "", changed: no, message: "Lock token does not match the current owner."}
            end
            give back {ok: yes, output: "Refreshed repository lock.", changed: yes, message: ""}
        end
        if run_cli__options.command is "lock-release" then
            if length(run_cli__options.positional) is 0 then
                give back {ok: no, output: "", changed: no, message: "lock-release needs a token"}
            end
            set run_cli__lock_view to {root: run_cli__options.repo, paths: store_paths(run_cli__options.repo)}
            if release_lock_owned(run_cli__lock_view, run_cli__options.positional[0]) is no then
                give back {ok: no, output: "", changed: no, message: "Lock token does not match the current owner."}
            end
            give back {ok: yes, output: "Released repository lock.", changed: yes, message: ""}
        end
        if run_cli__options.command is "repair" then
            set run_cli__repaired to cli_repair(run_cli__options.repo)
            if run_cli__options.json is yes then
                give back {ok: run_cli__repaired.ok, output: json.stringify({ok: run_cli__repaired.ok, before: run_cli__repaired.before, after: run_cli__repaired.after, dropped: run_cli__repaired.dropped, repo_ok: run_cli__repaired.ok_repo, issues: run_cli__repaired.issues, message: run_cli__repaired.message}), changed: run_cli__repaired.changed, message: run_cli__repaired.message}
            end
            give back run_cli__repaired
        end
        if run_cli__options.command is "recover" then
            set run_cli__recovered to cli_recover(run_cli__options.repo)
            if run_cli__options.json is yes then
                give back {ok: run_cli__recovered.ok, output: json.stringify({ok: run_cli__recovered.ok, recovered: run_cli__recovered.recovered, repaired: run_cli__recovered.repaired, restored: run_cli__recovered.restored, repo_ok: run_cli__recovered.ok_repo, issues: run_cli__recovered.issues, message: run_cli__recovered.message}), changed: run_cli__recovered.changed, message: run_cli__recovered.message}
            end
            give back run_cli__recovered
        end
        if run_cli__options.command is "backup" then
            set run_cli__backed_up to cli_backup(run_cli__options.repo)
            if run_cli__options.json is yes then
                give back {ok: run_cli__backed_up.ok, output: json.stringify({ok: run_cli__backed_up.ok, written: run_cli__backed_up.written, skipped: run_cli__backed_up.skipped, issues: run_cli__backed_up.issues, message: run_cli__backed_up.message}), changed: run_cli__backed_up.changed, message: run_cli__backed_up.message}
            end
            give back run_cli__backed_up
        end
        if run_cli__options.command is "backups" then
            give back cli_backups(run_cli__options.repo, run_cli__options)
        end
        if run_cli__options.repair is yes then
            set run_cli__loaded to load_repo_recovering(run_cli__options.repo)
        else
            set run_cli__loaded to load_repo(run_cli__options.repo)
        end
        if run_cli__loaded.ok is no then
            give back {ok: no, output: "", changed: no, message: run_cli__loaded.message}
        end
        set run_cli__repo to run_cli__loaded.repo
        set run_cli__command to run_cli__options.command
        if run_cli__command is "status" then
            if run_cli__options.json is yes then
                give back {ok: yes, output: status_json(run_cli__repo), changed: no, message: ""}
            end
            if run_cli__options.porcelain is yes then
                give back {ok: yes, output: status_porcelain(run_cli__repo), changed: no, message: ""}
            end
            give back {ok: yes, output: format_status(run_cli__repo), changed: no, message: ""}
        end
        if run_cli__command is "log" or run_cli__command is "graph" then
            if run_cli__options.json is yes then
                give back {ok: yes, output: graph_json_limited(run_cli__repo, run_cli__options.max_count), changed: no, message: ""}
            end
            if run_cli__options.oneline is yes then
                give back {ok: yes, output: cli_log_oneline_limited(run_cli__repo, run_cli__options.max_count), changed: no, message: ""}
            end
            if run_cli__options.max_count >= 0 then
                give back {ok: yes, output: graph_text_limited(run_cli__repo, run_cli__options.max_count), changed: no, message: ""}
            end
            give back {ok: yes, output: graph_text(run_cli__repo), changed: no, message: ""}
        end
        if run_cli__command is "cat-file" or run_cli__command is "show" then
            give back cli_cat_file(run_cli__repo, run_cli__options)
        end
        if run_cli__command is "rev-parse" then
            give back cli_rev_parse(run_cli__repo, run_cli__options)
        end
        if run_cli__command is "diff" then
            give back cli_diff(run_cli__repo, run_cli__options)
        end
        if run_cli__command is "ls-files" or run_cli__command is "index" then
            give back cli_ls_files(run_cli__repo, run_cli__options)
        end
        if run_cli__command is "count-objects" or run_cli__command is "stats" then
            if run_cli__options.json is yes then
                give back {ok: yes, output: json.stringify(cli_count_objects(run_cli__repo)), changed: no, message: ""}
            end
            give back {ok: yes, output: cli_count_objects_text(run_cli__repo), changed: no, message: ""}
        end
        if run_cli__command is "stage" then
            if length(run_cli__options.positional) is 0 then
                give back {ok: no, output: "", changed: no, message: "stage needs at least one path"}
            end
            set run_cli__last to nothing
            for each run_cli__path in run_cli__options.positional
                set run_cli__last to stage_file(run_cli__repo, run_cli__path)
                if run_cli__last.ok is no then
                    give back {ok: no, output: "", changed: no, message: run_cli__last.message}
                end
                set run_cli__repo to run_cli__last.repo
            end
            set run_cli__saved to save_repo(run_cli__repo)
            give back {ok: run_cli__saved.ok, output: "Staged " + to_text(length(run_cli__options.positional)) + " paths.", changed: yes, message: run_cli__saved.message}
        end
        if run_cli__command is "unstage" then
            if length(run_cli__options.positional) is 0 then
                give back {ok: no, output: "", changed: no, message: "unstage needs at least one path"}
            end
            set run_cli__last to nothing
            for each run_cli__path in run_cli__options.positional
                set run_cli__last to unstage_path(run_cli__repo, run_cli__path)
                if run_cli__last.ok is no then
                    give back {ok: no, output: "", changed: no, message: run_cli__last.message}
                end
                set run_cli__repo to run_cli__last.repo
            end
            set run_cli__saved to save_repo(run_cli__repo)
            give back {ok: run_cli__saved.ok, output: "Unstaged " + to_text(length(run_cli__options.positional)) + " paths.", changed: yes, message: run_cli__saved.message}
        end
        if run_cli__command is "stage-all" then
            set run_cli__result to stage_all(run_cli__repo)
            if run_cli__result.ok is no then
                give back {ok: no, output: "", changed: no, message: run_cli__result.message}
            end
            set run_cli__saved to save_repo(run_cli__result.repo)
            give back {ok: run_cli__saved.ok, output: "Staged " + to_text(run_cli__result.count) + " files.", changed: yes, message: run_cli__saved.message}
        end
        if run_cli__command is "unstage-all" then
            set run_cli__result to unstage_all(run_cli__repo)
            set run_cli__saved to save_repo(run_cli__result.repo)
            give back {ok: run_cli__saved.ok, output: "Unstaged all files.", changed: yes, message: run_cli__saved.message}
        end
        if run_cli__command is "commit" then
            if trim(run_cli__options.message) is "" then
                give back {ok: no, output: "", changed: no, message: "commit needs -m MESSAGE"}
            end
            if run_cli__options.amend is yes then
                set run_cli__result to amend_index(run_cli__repo, run_cli__options.message, run_cli__options.author, time.now().seconds)
            else
                set run_cli__result to commit_index(run_cli__repo, run_cli__options.message, run_cli__options.author, time.now().seconds)
            end
            if run_cli__result.ok is no then
                give back {ok: no, output: "", changed: no, message: run_cli__result.message}
            end
            set run_cli__saved to save_repo(run_cli__result.repo)
            give back {ok: run_cli__saved.ok, output: "[" + head_ref(run_cli__result.repo) + " " + short_id(run_cli__result.id) + "] " + first_line(run_cli__options.message), changed: yes, message: run_cli__saved.message}
        end
        if run_cli__command is "branches" then
            give back {ok: yes, output: format_branches(run_cli__repo), changed: no, message: ""}
        end
        if run_cli__command is "branch" then
            if run_cli__options.show_current is yes then
                give back cli_branch_current(run_cli__repo, run_cli__options)
            end
            if run_cli__options.move is yes then
                if length(run_cli__options.positional) is 0 or length(run_cli__options.positional) > 2 then
                    give back {ok: no, output: "", changed: no, message: "branch --move needs NEW or OLD NEW"}
                end
                set run_cli__move_old to ""
                set run_cli__move_new to run_cli__options.positional[0]
                if length(run_cli__options.positional) is 2 then
                    set run_cli__move_old to run_cli__options.positional[0]
                    set run_cli__move_new to run_cli__options.positional[1]
                else
                    set run_cli__move_head to head_ref(run_cli__repo)
                    if not starts_with(run_cli__move_head, "refs/heads/") then
                        give back {ok: no, output: "", changed: no, message: "Cannot rename a detached HEAD; specify OLD NEW"}
                    end
                    set run_cli__move_old to text.slice(run_cli__move_head, 11, length(run_cli__move_head) - 11)
                end
                set run_cli__result to branch_rename(run_cli__repo, run_cli__move_old, run_cli__move_new)
                if run_cli__result.ok is no then
                    give back {ok: no, output: "", changed: no, message: run_cli__result.message}
                end
                set run_cli__saved to save_repo(run_cli__result.repo)
                give back {ok: run_cli__saved.ok, output: "Renamed branch " + run_cli__move_old + " to " + run_cli__move_new + ".", changed: yes, message: run_cli__saved.message}
            end
            if run_cli__options.list is yes then
                if run_cli__options.json is yes then
                    give back {ok: yes, output: json.stringify(list_branches(run_cli__repo)), changed: no, message: ""}
                end
                give back {ok: yes, output: format_branches(run_cli__repo), changed: no, message: ""}
            end
            if length(run_cli__options.positional) is 0 then
                give back {ok: no, output: "", changed: no, message: "branch needs a name"}
            end
            set run_cli__result to create_branch(run_cli__repo, run_cli__options.positional[0])
            if run_cli__result.ok is no then
                give back {ok: no, output: "", changed: no, message: run_cli__result.message}
            end
            set run_cli__saved to save_repo(run_cli__result.repo)
            give back {ok: run_cli__saved.ok, output: "Created branch " + run_cli__options.positional[0] + ".", changed: yes, message: run_cli__saved.message}
        end
        if run_cli__command is "branch-delete" then
            if length(run_cli__options.positional) is 0 then
                give back {ok: no, output: "", changed: no, message: "branch-delete needs a name"}
            end
            set run_cli__result to delete_branch(run_cli__repo, run_cli__options.positional[0], run_cli__options.force)
            if run_cli__result.ok is no then
                give back {ok: no, output: "", changed: no, message: run_cli__result.message}
            end
            set run_cli__saved to save_repo(run_cli__result.repo)
            give back {ok: run_cli__saved.ok, output: "Deleted branch " + run_cli__options.positional[0] + ".", changed: yes, message: run_cli__saved.message}
        end
        if run_cli__command is "tags" or run_cli__command is "tag" then
            if run_cli__command is "tags" or length(run_cli__options.positional) is 0 or run_cli__options.list is yes then
                if run_cli__options.json is yes then
                    give back {ok: yes, output: json.stringify(list_tags(run_cli__repo)), changed: no, message: ""}
                end
                give back {ok: yes, output: format_tags(run_cli__repo), changed: no, message: ""}
            end
            if run_cli__options.delete is yes then
                set run_cli__result to delete_tag(run_cli__repo, run_cli__options.positional[0])
                if run_cli__result.ok is no then
                    give back {ok: no, output: "", changed: no, message: run_cli__result.message}
                end
                set run_cli__saved to save_repo(run_cli__result.repo)
                give back {ok: run_cli__saved.ok, output: "Deleted tag " + run_cli__options.positional[0] + ".", changed: yes, message: run_cli__saved.message}
            end
            set run_cli__tag_target to ""
            if length(run_cli__options.positional) > 1 then
                set run_cli__tag_target to run_cli__options.positional[1]
            end
            set run_cli__result to create_tag(run_cli__repo, run_cli__options.positional[0], run_cli__tag_target)
            if run_cli__result.ok is no then
                give back {ok: no, output: "", changed: no, message: run_cli__result.message}
            end
            set run_cli__saved to save_repo(run_cli__result.repo)
            give back {ok: run_cli__saved.ok, output: "Created tag " + run_cli__options.positional[0] + " at " + short_id(run_cli__result.id) + ".", changed: yes, message: run_cli__saved.message}
        end
        if run_cli__command is "tag-delete" then
            if length(run_cli__options.positional) is 0 then
                give back {ok: no, output: "", changed: no, message: "tag-delete needs a name"}
            end
            set run_cli__result to delete_tag(run_cli__repo, run_cli__options.positional[0])
            if run_cli__result.ok is no then
                give back {ok: no, output: "", changed: no, message: run_cli__result.message}
            end
            set run_cli__saved to save_repo(run_cli__result.repo)
            give back {ok: run_cli__saved.ok, output: "Deleted tag " + run_cli__options.positional[0] + ".", changed: yes, message: run_cli__saved.message}
        end
        if run_cli__command is "show-ref" or run_cli__command is "refs" then
            if run_cli__options.json is yes then
                give back {ok: yes, output: json.stringify({refs: sort(run_cli__repo.refs, "name"), head: run_cli__repo.head}), changed: no, message: ""}
            end
            give back {ok: yes, output: format_refs(run_cli__repo), changed: no, message: ""}
        end
        if run_cli__command is "rm" then
            if length(run_cli__options.positional) is 0 then
                give back {ok: no, output: "", changed: no, message: "rm needs at least one path"}
            end
            set run_cli__removed to 0
            for each run_cli__path in run_cli__options.positional
                set run_cli__result to remove_path(run_cli__repo, run_cli__path, run_cli__options.cached)
                if run_cli__result.ok is no then
                    give back {ok: no, output: "", changed: run_cli__removed > 0, message: run_cli__result.message}
                end
                set run_cli__repo to run_cli__result.repo
                set run_cli__removed to run_cli__removed + 1
            end
            set run_cli__saved to save_repo(run_cli__repo)
            give back {ok: run_cli__saved.ok, output: "Removed " + to_text(run_cli__removed) + " paths.", changed: yes, message: run_cli__saved.message}
        end
        if run_cli__command is "reset" then
            if length(run_cli__options.positional) is 0 then
                set run_cli__result to unstage_all(run_cli__repo)
                set run_cli__saved to save_repo(run_cli__result.repo)
                give back {ok: run_cli__saved.ok, output: "Reset index to HEAD.", changed: yes, message: run_cli__saved.message}
            end
            for each run_cli__path in run_cli__options.positional
                set run_cli__result to unstage_path(run_cli__repo, run_cli__path)
                if run_cli__result.ok is no then
                    give back {ok: no, output: "", changed: no, message: run_cli__result.message}
                end
                set run_cli__repo to run_cli__result.repo
            end
            set run_cli__saved to save_repo(run_cli__repo)
            give back {ok: run_cli__saved.ok, output: "Reset " + to_text(length(run_cli__options.positional)) + " paths to HEAD.", changed: yes, message: run_cli__saved.message}
        end
        if run_cli__command is "checkout" then
            if length(run_cli__options.positional) is 0 then
                give back {ok: no, output: "", changed: no, message: "checkout needs a branch or commit"}
            end
            set run_cli__result to checkout_ref(run_cli__repo, run_cli__options.positional[0])
            if run_cli__result.ok is no then
                give back {ok: no, output: "", changed: no, message: run_cli__result.message}
            end
            set run_cli__saved to save_repo(run_cli__result.repo)
            give back {ok: run_cli__saved.ok, output: "Checked out " + run_cli__result.head + ".", changed: yes, message: run_cli__saved.message}
        end
        if run_cli__command is "todo" then
            if not is_blank_text(run_cli__options.base) then
                set run_cli__base_resolved to resolve_prefix(run_cli__repo, run_cli__options.base)
                if run_cli__base_resolved.ok is no then
                    give back {ok: no, output: "", changed: no, message: run_cli__base_resolved.message}
                end
            end
            set run_cli__generated to default_todo(run_cli__repo, run_cli__options.base)
            give back {ok: yes, output: run_cli__generated, changed: no, message: ""}
        end
        if run_cli__command is "rebase" then
            set run_cli__todo to ""
            if run_cli__options.todo_file is not "" then
                set run_cli__read_todo to read_text_file(run_cli__options.todo_file)
                if run_cli__read_todo.ok is no then
                    give back {ok: no, output: "", changed: no, message: run_cli__read_todo.message}
                end
                set run_cli__todo to run_cli__read_todo.text
            else
                set run_cli__todo to default_todo(run_cli__repo, run_cli__options.base)
            end
            set run_cli__result to execute_rebase(run_cli__repo, run_cli__options.base, run_cli__todo, run_cli__options.ref, run_cli__options.author, time.now().seconds)
            if run_cli__result.ok is no then
                give back {ok: no, output: "", changed: no, message: run_cli__result.message}
            end
            set run_cli__saved to save_repo(run_cli__result.repo)
            give back {ok: run_cli__saved.ok, output: run_cli__result.message, changed: yes, message: run_cli__saved.message}
        end
        if run_cli__command is "continue" then
            set run_cli__result to rebase_continue(run_cli__repo)
            set run_cli__saved to save_repo(run_cli__result.repo)
            give back {ok: run_cli__result.ok and run_cli__saved.ok, output: run_cli__result.message, changed: run_cli__result.ok, message: run_cli__saved.message}
        end
        if run_cli__command is "abort" then
            set run_cli__result to rebase_abort(run_cli__repo)
            set run_cli__saved to save_repo(run_cli__result.repo)
            give back {ok: run_cli__result.ok and run_cli__saved.ok, output: run_cli__result.message, changed: run_cli__result.ok, message: run_cli__saved.message}
        end
        if run_cli__command is "gc" then
            give back cli_gc(run_cli__repo, run_cli__options)
        end
        if run_cli__command is "fsck" then
            set run_cli__checked to fsck_repo(run_cli__repo)
            if run_cli__options.json is yes then
                give back {ok: run_cli__checked.ok, output: json.stringify({ok: run_cli__checked.ok, objects: run_cli__checked.objects, refs: run_cli__checked.refs, index: run_cli__checked.index, issues: run_cli__checked.issues, message: run_cli__checked.message}), changed: no, message: run_cli__checked.message}
            end
            if run_cli__checked.ok is no then
                give back {ok: no, output: join(run_cli__checked.issues, "\n"), changed: no, message: run_cli__checked.message}
            end
            give back {ok: yes, output: "Repository OK: " + to_text(run_cli__checked.objects) + " objects, " + to_text(run_cli__checked.refs) + " refs, " + to_text(run_cli__checked.index) + " index entries.", changed: no, message: ""}
        end
        if run_cli__command is "help" then
            give back {ok: yes, output: usage(), changed: no, message: ""}
        end
        give back {ok: no, output: "", changed: no, message: "Unknown command '" + run_cli__command + "'. Try 'help'."}
    end

    to run_cli(run_cli__options)
        if run_cli__options.help is yes or run_cli__options.version is yes then
            give back run_cli_command(run_cli__options)
        end
        if length(run_cli__options.errors) > 0 or length(run_cli__options.unknown) > 0 then
            give back run_cli_command(run_cli__options)
        end
        if run_cli__options.command is "init" or cli_is_mutating(run_cli__options) is no then
            give back run_cli_command(run_cli__options)
        end
        set run_cli__paths to store_paths(run_cli__options.repo)
        if not files.exists(run_cli__paths.objects_path) then
            give back run_cli_command(run_cli__options)
        end
        set run_cli__lock_repo to {root: run_cli__options.repo, paths: run_cli__paths}
        set run_cli__locked to acquire_lock_aged(run_cli__lock_repo, run_cli__options.stale_lock_age)
        if run_cli__locked.ok is no then
            give back {ok: no, output: "", changed: no, message: run_cli__locked.message}
        end
        set run_cli__result to nothing
        try
            set run_cli__result to run_cli_command(run_cli__options)
        catch error of Error run_cli__problem
            release_lock_owned(run_cli__lock_repo, run_cli__locked.token)
            give back {ok: no, output: "", changed: no, message: run_cli__problem.message}
        end
        release_lock_owned(run_cli__lock_repo, run_cli__locked.token)
        give back run_cli__result
    end

    to run_once(run_once__repo, run_once__options)
        set run_once__state to initial_state(run_once__options.page_size)
        if run_once__options.json is yes then
            give back {ok: yes, output: json.stringify({status: json.parse(status_json(run_once__repo)), graph: json.parse(graph_json(run_once__repo))}), changed: no, message: ""}
        end
        give back {ok: yes, output: render_screen(run_once__repo, run_once__state), changed: no, message: ""}
    end

    to run_tui(run_tui__repo, run_tui__options)
        set run_tui__state to initial_state(run_tui__options.page_size)
        set run_tui__escape to bytes.text([27])
        while run_tui__state.running is yes
            say run_tui__escape + "[2J" + run_tui__escape + "[H" + render_screen(run_tui__repo, run_tui__state)
            set run_tui__line to input()
            set run_tui__result to apply_line(run_tui__repo, run_tui__state, run_tui__line)
            set run_tui__repo to run_tui__result.repo
            set run_tui__state to run_tui__result.state
            if run_tui__result.changed is yes then
                set run_tui__saved to save_repo(run_tui__repo)
                if run_tui__saved.ok is no then
                    set run_tui__state.message to run_tui__saved.message
                end
            end
        end
        give back {ok: yes, output: "Bye.", changed: no, message: ""}
    end

    to main(main__arguments)
        set main__options to parse_args(main__arguments)
        if main__options.help is yes then
            say usage()
            give back nothing
        end
        if main__options.version is yes then
            say APP_NAME + " " + APP_VERSION
            give back nothing
        end
        if length(main__options.errors) > 0 then
            console.error("Error: " + main__options.errors[0])
            give back nothing
        end
        if length(main__options.unknown) > 0 then
            console.error("Unknown option: " + main__options.unknown[0])
            console.error("Run with --help for usage.")
            give back nothing
        end
        if main__options.command is "tui" then
            set main__loaded to load_repo(main__options.repo)
            if main__loaded.ok is no then
                console.error("Error: " + main__loaded.message)
                give back nothing
            end
            if main__options.once is yes or main__options.json is yes then
                set main__rendered to run_once(main__loaded.repo, main__options)
                if main__rendered.ok is yes then
                    say main__rendered.output
                else
                    console.error("Error: " + main__rendered.message)
                end
                give back nothing
            end
            set main__ran to run_tui(main__loaded.repo, main__options)
            say main__ran.output
            give back nothing
        end
        set main__result to run_cli(main__options)
        if main__result.ok is yes then
            if trim(main__result.output) is not "" then
                say main__result.output
            end
        else
            console.error("Error: " + main__result.message)
        end
    end

    export all
end
