import MiniServeText
import MiniServeHttp
module MiniServeFiles
    constant MSF_DEFAULT_INDEX to "index.html"
    constant MSF_MAX_MULTIPART_PARTS to 128
    constant MSF_MAX_LISTING_SIZE_ENTRIES to 128
    constant MSF_MAX_STATIC_BYTES to 16777216
    constant MSF_MAX_MULTIPART_HEADER_BYTES to 8192
    constant MSF_MAX_BOUNDARY_BYTES to 128

    to path_has_control(pc_text)
        import MiniServeText
        import MiniServeHttp
        if not is_text(pc_text) then
            give back yes
        end
        for each pc_byte in bytes_from_text(pc_text)
            if pc_byte < 32 or pc_byte is 127 then
                give back yes
            end
        end
        give back no
    end

    to options_response(or_options)
        import MiniServeText
        import MiniServeHttp
        set or_allow to "GET, HEAD, OPTIONS"
        if is_record(or_options) then
            if or_options.uploads is yes then
                set or_allow to "GET, HEAD, PUT, POST, DELETE, OPTIONS"
            end
        end
        set or_headers to MiniServeHttp.header_add([], "Allow", or_allow)
        give back MiniServeHttp.make_response(204, or_headers, "")
    end

    to mime_type(mt_path)
        import MiniServeText
        import MiniServeHttp
        set mt_ext to path.extension(mt_path)
        if mt_ext is nothing then
            give back MST_OCTET_TYPE
        end
        set mt_ext to lowercase(mt_ext)
        if mt_ext is "html" or mt_ext is "htm" then
            give back MST_HTML_TYPE
        end
        if mt_ext is "css" then
            give back "text/css; charset=utf-8"
        end
        if mt_ext is "js" or mt_ext is "mjs" then
            give back "text/javascript; charset=utf-8"
        end
        if mt_ext is "json" then
            give back MST_JSON_TYPE
        end
        if mt_ext is "txt" or mt_ext is "log" or mt_ext is "md" then
            give back MST_TEXT_TYPE
        end
        if mt_ext is "csv" then
            give back "text/csv; charset=utf-8"
        end
        if mt_ext is "xml" then
            give back "application/xml; charset=utf-8"
        end
        if mt_ext is "yaml" or mt_ext is "yml" then
            give back "application/yaml; charset=utf-8"
        end
        if mt_ext is "toml" then
            give back "application/toml; charset=utf-8"
        end
        if mt_ext is "map" then
            give back "application/json; charset=utf-8"
        end
        if mt_ext is "webmanifest" then
            give back "application/manifest+json; charset=utf-8"
        end
        if mt_ext is "svg" then
            give back "image/svg+xml"
        end
        if mt_ext is "avif" then
            give back "image/avif"
        end
        if mt_ext is "apng" then
            give back "image/apng"
        end
        if mt_ext is "png" then
            give back "image/png"
        end
        if mt_ext is "jpg" or mt_ext is "jpeg" then
            give back "image/jpeg"
        end
        if mt_ext is "gif" then
            give back "image/gif"
        end
        if mt_ext is "webp" then
            give back "image/webp"
        end
        if mt_ext is "ico" then
            give back "image/x-icon"
        end
        if mt_ext is "pdf" then
            give back "application/pdf"
        end
        if mt_ext is "zip" then
            give back "application/zip"
        end
        if mt_ext is "gz" then
            give back "application/gzip"
        end
        if mt_ext is "wasm" then
            give back "application/wasm"
        end
        if mt_ext is "woff" then
            give back "font/woff"
        end
        if mt_ext is "woff2" then
            give back "font/woff2"
        end
        if mt_ext is "otf" then
            give back "font/otf"
        end
        if mt_ext is "ttf" then
            give back "font/ttf"
        end
        if mt_ext is "tar" then
            give back "application/x-tar"
        end
        if mt_ext is "7z" then
            give back "application/x-7z-compressed"
        end
        if mt_ext is "br" then
            give back "application/octet-stream"
        end
        if mt_ext is "mp4" then
            give back "video/mp4"
        end
        if mt_ext is "webm" then
            give back "video/webm"
        end
        if mt_ext is "mp3" then
            give back "audio/mpeg"
        end
        if mt_ext is "wav" then
            give back "audio/wav"
        end
        give back MST_OCTET_TYPE
    end

    to is_directory(id_path)
        import MiniServeText
        import MiniServeHttp
        if not is_text(id_path) then
            give back no
        end
        if files.exists(id_path) is no then
            give back no
        end
        try
            set id_list to path.list(id_path)
            if is_list(id_list) then
                give back yes
            end
        catch error
            give back no
        end
        give back no
    end

    to file_size(fs_path)
        import MiniServeText
        import MiniServeHttp
        if is_directory(fs_path) is yes then
            give back -1
        end
        // Never fall back to files.read here: without a stat API that would
        // allocate an unbounded file just to display a listing size. Prefer
        // path.lstat metadata and report unknown (-1) when unavailable.
        try
            set fs_meta to path.lstat(fs_path)
            if is_record(fs_meta) and is_number(fs_meta.size) and fs_meta.size is fs_meta.size then
                if fs_meta.size >= 0 and fs_meta.size <= 9007199254740991 then
                    give back floor(fs_meta.size)
                end
            end
        catch error
            set fs_meta to nothing
        end
        try
            set fs_size to files.size(fs_path)
            if is_number(fs_size) and fs_size is fs_size then
                if fs_size >= 0 and fs_size <= 9007199254740991 then
                    give back floor(fs_size)
                end
            end
        catch error
            set fs_size to nothing
        end
        give back -1
    end

    to read_file_bounded(rfb_path, rfb_limit)
        import MiniServeText
        import MiniServeHttp
        if not is_text(rfb_path) or rfb_path is "" then
            give back {ok: no, text: "", status: 400, message: "invalid file path"}
        end
        if static_path_is_special(rfb_path) is yes then
            give back {ok: no, text: "", status: 403, message: "special file path"}
        end
        if is_directory(rfb_path) is yes then
            give back {ok: no, text: "", status: 409, message: "path is a directory"}
        end
        if files.exists(rfb_path) is no then
            give back {ok: no, text: "", status: 404, message: "file not found"}
        end
        set rfb_lstat to path_lstat_meta(rfb_path)
        if rfb_lstat.ok is no then
            give back {ok: no, text: "", status: 403, message: "cannot inspect file"}
        end
        if rfb_lstat.meta.is_symlink is yes or rfb_lstat.meta.kind is "symlink" then
            give back {ok: no, text: "", status: 403, message: "symbolic link rejected"}
        end
        if rfb_lstat.meta.kind is not "file" then
            give back {ok: no, text: "", status: 403, message: "not a regular file"}
        end
        set rfb_limit_bytes to MSF_MAX_STATIC_BYTES
        if is_number(rfb_limit) and rfb_limit >= 0 then
            set rfb_limit_bytes to floor(rfb_limit)
        end
        // Reject oversized payloads before allocating when a size primitive is
        // available, and always enforce the cap after reading so devices or
        // racing growth cannot bypass the bound.
        set rfb_known to file_size(rfb_path)
        if rfb_known >= 0 and rfb_known > rfb_limit_bytes then
            give back {ok: no, text: "", status: 413, message: "file too large"}
        end
        set rfb_text to ""
        try
            set rfb_text to files.read(rfb_path)
        catch error of Error rfb_problem
            give back {ok: no, text: "", status: 500, message: "cannot read file"}
        end
        if MiniServeText.byte_length(rfb_text) > rfb_limit_bytes then
            give back {ok: no, text: "", status: 413, message: "file too large"}
        end
        give back {ok: yes, text: rfb_text, status: 200, message: ""}
    end

    to names_signature(ns_names)
        // Length-frame each directory entry before joining so a file name that
        // contains the separator cannot forge a colliding listing signature.
        if not is_list(ns_names) then
            give back ""
        end
        set ns_parts to []
        for each ns_name in ns_names
            set ns_text to to_text(ns_name)
            set ns_parts to push(ns_parts, to_text(length(ns_text)) + ":" + ns_text)
        end
        give back join(ns_parts, "|")
    end

    to path_lstat_meta(plm_path)
        if not is_text(to_text(plm_path)) then
            give back {ok: no, meta: nothing}
        end
        try
            set plm_meta to path.lstat(to_text(plm_path))
            if is_record(plm_meta) then
                give back {ok: yes, meta: plm_meta}
            end
        catch error
            give back {ok: no, meta: nothing}
        end
        give back {ok: no, meta: nothing}
    end

    to path_appears_directory_link(pdl_path)
        import MiniServeText
        import MiniServeHttp
        // Walk every component with lstat and fail closed. Never rely on
        // listing heuristics; any missing component, symlink, or non-directory
        // is rejected for directory-confined traversal.
        set pdl_text to to_text(pdl_path)
        if not is_text(pdl_text) or trim(pdl_text) is "" then
            give back yes
        end
        set pdl_clean to text.replace(pdl_text, "\\", "/")
        if MiniServeText.has_parent_segment(pdl_clean) is yes then
            give back yes
        end
        set pdl_prefix to ""
        if starts_with(pdl_clean, "/") then
            set pdl_prefix to "/"
        end
        set pdl_seen to no
        for each pdl_part in text.split(pdl_clean, "/")
            if pdl_part is not "" and pdl_part is not "." then
                set pdl_seen to yes
                if pdl_prefix is "" then
                    set pdl_prefix to pdl_part
                else if pdl_prefix is "/" then
                    set pdl_prefix to "/" + pdl_part
                else
                    set pdl_prefix to pdl_prefix + "/" + pdl_part
                end
                set pdl_lstat to path_lstat_meta(pdl_prefix)
                if pdl_lstat.ok is no then
                    give back yes
                end
                if pdl_lstat.meta.is_symlink is yes or pdl_lstat.meta.kind is "symlink" then
                    give back yes
                end
                if pdl_lstat.meta.kind is not "directory" then
                    give back yes
                end
            end
        end
        if pdl_seen is no then
            give back yes
        end
        give back no
    end

    to path_has_hidden_segment(ph_path)
        import MiniServeText
        if not is_text(ph_path) then
            give back no
        end
        set ph_clean to text.replace(ph_path, "\\", "/")
        for each ph_part in text.split(ph_clean, "/")
            if ph_part is not "" and ph_part is not "." and ph_part is not ".." then
                if starts_with(ph_part, ".") is yes then
                    give back yes
                end
            end
        end
        give back no
    end

    to static_path_confined(sc_root, sc_candidate)
        import MiniServeText
        import MiniServeHttp
        if not is_text(to_text(sc_root)) or not is_text(to_text(sc_candidate)) then
            give back no
        end
        set sc_root_text to to_text(sc_root)
        set sc_candidate_text to to_text(sc_candidate)
        set sc_root_resolved to ""
        set sc_candidate_resolved to ""
        try
            set sc_root_resolved to to_text(path.resolve(sc_root_text))
            set sc_candidate_resolved to to_text(path.resolve(sc_candidate_text))
        catch error
            give back no
        end
        if sc_root_resolved is "" or sc_candidate_resolved is "" then
            give back no
        end
        set sc_prefix to sc_root_resolved
        if ends_with(sc_prefix, "/") is no then
            set sc_prefix to sc_prefix + "/"
        end
        if sc_candidate_resolved is not sc_root_resolved and starts_with(sc_candidate_resolved, sc_prefix) is no then
            give back no
        end
        if path_appears_directory_link(sc_root_text) is yes then
            give back no
        end
        set sc_rel to ""
        if starts_with(sc_candidate_resolved, sc_prefix) then
            set sc_rel to MiniServeText.slice_safe(sc_candidate_resolved, length(sc_prefix), length(sc_candidate_resolved) - length(sc_prefix))
        end
        if sc_rel is not "" then
            set sc_parts_all to text.split(sc_rel, "/")
            set sc_parts to []
            for each sc_part in sc_parts_all
                if sc_part is not "" and sc_part is not "." then
                    set sc_parts to push(sc_parts, sc_part)
                end
            end
            set sc_current to sc_root_text
            set sc_i to 0
            while sc_i < length(sc_parts)
                set sc_current to to_text(path.join(sc_current, sc_parts[sc_i]))
                set sc_is_last to sc_i is length(sc_parts) - 1
                set sc_lstat to path_lstat_meta(sc_current)
                if sc_lstat.ok is yes then
                    if sc_lstat.meta.is_symlink is yes or sc_lstat.meta.kind is "symlink" then
                        give back no
                    end
                    if sc_lstat.meta.kind is not "file" and sc_lstat.meta.kind is not "directory" then
                        give back no
                    end
                    if sc_is_last is no and sc_lstat.meta.kind is not "directory" then
                        give back no
                    end
                else
                    // Only a non-existent final component is permitted (for
                    // staged create/rename targets); missing intermediates and
                    // broken/racing links fail closed.
                    if sc_is_last is no or files.exists(sc_current) is yes then
                        give back no
                    end
                end
                set sc_i to sc_i + 1
            end
        end
        give back yes
    end

    to decode_request_path(dr_request)
        import MiniServeText
        import MiniServeHttp
        // parse_target already produces one canonical decoded path in raw_path.
        // Never percent-decode a second time: a synthetic/replayed request that
        // only carries `path` is already decoded, so decoding again would let a
        // literal "%252e%252e" collapse into a traversal after parsing.
        set dr_path to "/"
        if is_record(dr_request) then
            if is_text(dr_request.raw_path) then
                set dr_path to dr_request.raw_path
            else if is_text(dr_request.path) then
                set dr_path to dr_request.path
            end
        end
        give back dr_path
    end

    to resolve_static(rs_root, rs_path, rs_options)
        import MiniServeText
        import MiniServeHttp
        if rs_root is nothing then
            give back {ok: no, status: 404, path: nothing, content_type: "", is_directory: no}
        end
        if not is_text(rs_path) then
            give back {ok: no, status: 400, path: nothing, content_type: "", is_directory: no}
        end
        if path_has_control(rs_path) is yes then
            give back {ok: no, status: 400, path: nothing, content_type: "", is_directory: no}
        end
        set rs_show_hidden to no
        if is_record(rs_options) then
            if rs_options.show_hidden is yes then
                set rs_show_hidden to yes
            end
        end
        if rs_show_hidden is no and path_has_hidden_segment(rs_path) is yes then
            give back {ok: no, status: 404, path: nothing, content_type: "", is_directory: no}
        end
        if MiniServeText.has_parent_segment(rs_path) is yes then
            give back {ok: no, status: 403, path: nothing, content_type: "", is_directory: no}
        end
        set rs_index to MSF_DEFAULT_INDEX
        if is_record(rs_options) then
            if is_text(rs_options.index) then
                set rs_index to rs_options.index
            end
        end
        set rs_clean to MiniServeText.normalize_path(rs_path)
        set rs_rel to MiniServeText.slice_safe(rs_clean, 1, length(rs_clean) - 1)
        if rs_rel is "" then
            set rs_rel to "."
        else if ends_with(rs_clean, "/") then
            set rs_rel to rs_rel + "."
        end
        set rs_full to rs_root
        if rs_rel is not "." then
            set rs_full to to_text(path.join(rs_root, rs_rel))
        end
        set rs_full_dir to is_directory(rs_full)
        if rs_full_dir is yes then
            set rs_index_path to to_text(path.join(rs_full, rs_index))
            if files.exists(rs_index_path) is yes and is_directory(rs_index_path) is no then
                if static_path_confined(rs_root, rs_index_path) is no then
                    give back {ok: no, status: 403, path: nothing, content_type: "", is_directory: no}
                end
                give back {ok: yes, status: 200, path: rs_index_path, content_type: mime_type(rs_index_path), is_directory: no}
            end
            if static_path_confined(rs_root, rs_full) is no then
                give back {ok: no, status: 403, path: nothing, content_type: "", is_directory: no}
            end
            give back {ok: yes, status: 200, path: rs_full, content_type: MST_HTML_TYPE, is_directory: yes}
        end
        set rs_candidates to [rs_full]
        if files.exists(rs_full) is no then
            if rs_rel is not "." and ends_with(rs_clean, "/") is no then
                set rs_candidates to push(rs_candidates, to_text(path.join(rs_full, rs_index)))
                if path.extension(rs_full) is nothing then
                    set rs_candidates to push(rs_candidates, rs_full + ".html")
                end
            end
        end
        set rs_chosen to nothing
        for each rs_candidate in rs_candidates
            if files.exists(rs_candidate) is yes and rs_chosen is nothing then
                if is_directory(rs_candidate) is no then
                    set rs_chosen to rs_candidate
                end
            end
        end
        if rs_chosen is nothing then
            give back {ok: no, status: 404, path: nothing, content_type: "", is_directory: no}
        end
        if static_path_confined(rs_root, rs_chosen) is no then
            give back {ok: no, status: 403, path: nothing, content_type: "", is_directory: no}
        end
        give back {ok: yes, status: 200, path: rs_chosen, content_type: mime_type(rs_chosen), is_directory: no}
    end

    to listing_entries(le_root, le_rel, le_options)
        import MiniServeText
        import MiniServeHttp
        set le_full to le_root
        if le_rel is not "" and le_rel is not "." then
            set le_full to to_text(path.join(le_root, le_rel))
        end
        set le_names to []
        try
            set le_names to path.list(le_full)
        catch error
            give back {ok: no, entries: [], message: "cannot list directory"}
        end
        set le_show_hidden to no
        set le_size_limit to MSF_MAX_LISTING_SIZE_ENTRIES
        if is_record(le_options) then
            if le_options.show_hidden is yes then
                set le_show_hidden to yes
            end
            if is_number(le_options.listing_size_limit) then
                set le_raw_limit to le_options.listing_size_limit
                if le_raw_limit is le_raw_limit and le_raw_limit <= 9007199254740991 and le_raw_limit >= -9007199254740991 then
                    set le_size_limit to floor(le_raw_limit)
                end
            end
        end
        if le_size_limit < 0 then
            set le_size_limit to 0
        end
        if le_size_limit > MSF_MAX_LISTING_SIZE_ENTRIES then
            set le_size_limit to MSF_MAX_LISTING_SIZE_ENTRIES
        end
        set le_compute_sizes to no
        if length(le_names) <= le_size_limit then
            set le_compute_sizes to yes
        end
        set le_dirs to []
        set le_files to []
        for each le_name in le_names
            if is_text(le_name) and le_name is not "" then
                set le_visible to yes
                if starts_with(le_name, ".") is yes and le_show_hidden is no then
                    set le_visible to no
                end
                if le_visible is yes then
                    set le_entry_path to to_text(path.join(le_full, le_name))
                    set le_entry_dir to is_directory(le_entry_path)
                    set le_entry_size to -1
                    if le_compute_sizes is yes and le_entry_dir is no then
                        set le_entry_size to file_size(le_entry_path)
                    end
                    set le_entry to {name: le_name, is_directory: le_entry_dir, size: le_entry_size}
                    if le_entry_dir is yes then
                        set le_dirs to push(le_dirs, le_entry)
                    else
                        set le_files to push(le_files, le_entry)
                    end
                end
            end
        end
        set le_sorted to sort(le_dirs, "name")
        for each le_entry in sort(le_files, "name")
            set le_sorted to push(le_sorted, le_entry)
        end
        give back {ok: yes, entries: le_sorted, path: le_full, message: ""}
    end

    to path_is_symlink_lstat(psl_path)
        import MiniServeText
        import MiniServeHttp
        if not is_text(to_text(psl_path)) then
            give back yes
        end
        set psl_lstat to path_lstat_meta(to_text(psl_path))
        if psl_lstat.ok is no then
            // Fail closed when metadata cannot be read: listings omit the entry.
            give back yes
        end
        if psl_lstat.meta.is_symlink is yes or psl_lstat.meta.kind is "symlink" then
            give back yes
        end
        give back no
    end

    to directory_listing_html(dl_request, dl_root, dl_options)
        import MiniServeText
        import MiniServeHttp
        set dl_request_path to decode_request_path(dl_request)
        if path_has_control(dl_request_path) is yes then
            give back MiniServeHttp.text_response(400, "Bad Request\n", MST_TEXT_TYPE)
        end
        if MiniServeText.has_parent_segment(dl_request_path) is yes then
            give back MiniServeHttp.text_response(403, "Forbidden\n", MST_TEXT_TYPE)
        end
        set dl_clean to MiniServeText.normalize_path(dl_request_path)
        set dl_rel to MiniServeText.slice_safe(dl_clean, 1, length(dl_clean) - 1)
        if ends_with(dl_rel, "/") and dl_rel is not "" then
            set dl_rel to MiniServeText.slice_safe(dl_rel, 0, length(dl_rel) - 1)
        end
        set dl_show_hidden to no
        if is_record(dl_options) then
            if dl_options.show_hidden is yes then
                set dl_show_hidden to yes
            end
        end
        if dl_show_hidden is no and path_has_hidden_segment(dl_clean) is yes then
            give back MiniServeHttp.text_response(404, "Not Found\n", MST_TEXT_TYPE)
        end
        set dl_dir_path to dl_root
        if dl_rel is not "" then
            set dl_dir_path to to_text(path.join(dl_root, dl_rel))
        end
        if static_path_confined(dl_root, dl_dir_path) is no then
            give back MiniServeHttp.text_response(403, "Forbidden\n", MST_TEXT_TYPE)
        end
        set dl_listing to listing_entries(dl_root, dl_rel, dl_options)
        if dl_listing.ok is no then
            give back MiniServeHttp.text_response(500, "Internal Server Error\n", MST_TEXT_TYPE)
        end
        set dl_title to "Index of " + dl_clean
        set dl_lines to []
        set dl_lines to push(dl_lines, "<!doctype html>")
        set dl_lines to push(dl_lines, "<html><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">")
        set dl_lines to push(dl_lines, "<title>" + MiniServeText.html_escape(dl_title) + "</title>")
        set dl_lines to push(dl_lines, "<style>body{font-family:system-ui,sans-serif;max-width:60rem;margin:2rem auto;padding:0 1rem;color:#222}table{width:100%;border-collapse:collapse}th,td{text-align:left;padding:.35rem .5rem;border-bottom:1px solid #ddd}td.size{text-align:right;white-space:nowrap}a{color:#0645ad;text-decoration:none}a:hover{text-decoration:underline}form{margin-top:1.5rem;padding:1rem;background:#f6f6f6;border-radius:.4rem}code{color:#555}</style></head><body>")
        set dl_lines to push(dl_lines, "<h1>" + MiniServeText.html_escape(dl_title) + "</h1>")
        set dl_lines to push(dl_lines, "<table><thead><tr><th>Name</th><th>Size</th></tr></thead><tbody>")
        if dl_clean is not "/" then
            set dl_lines to push(dl_lines, "<tr><td><a href=\"../\">../</a></td><td class=\"size\">-</td></tr>")
        end
        for each dl_entry in dl_listing.entries
            set dl_name to dl_entry.name
            set dl_entry_path to to_text(path.join(dl_listing.path, dl_name))
            if path_is_symlink_lstat(dl_entry_path) is no and static_path_confined(dl_root, dl_entry_path) is yes then
                set dl_href to MiniServeText.url_escape_path(dl_name)
                set dl_label to MiniServeText.html_escape(dl_name)
                set dl_size to MiniServeText.format_size(dl_entry.size)
                if dl_entry.is_directory is yes then
                    set dl_href to dl_href + "/"
                    set dl_label to dl_label + "/"
                    set dl_size to "-"
                end
                set dl_lines to push(dl_lines, "<tr><td><a href=\"" + dl_href + "\">" + dl_label + "</a></td><td class=\"size\">" + dl_size + "</td></tr>")
            end
        end
        set dl_lines to push(dl_lines, "</tbody></table>")
        if is_record(dl_options) then
            if dl_options.uploads is yes then
                set dl_lines to push(dl_lines, "<form method=\"post\" enctype=\"multipart/form-data\"><strong>Upload files</strong><br><input type=\"file\" name=\"file\" multiple> <button type=\"submit\">Upload</button></form>")
            end
        end
        set dl_lines to push(dl_lines, "<p><code>" + MSH_SERVER_NAME + "/" + MSH_SERVER_VERSION + "</code></p>")
        set dl_lines to push(dl_lines, "</body></html>")
        set dl_body to join(dl_lines, "\n")
        set dl_etag to "\"" + hash.sha256(dl_body) + "\""
        set dl_headers to MiniServeHttp.header_add([], "Cache-Control", "no-cache")
        set dl_headers to MiniServeHttp.header_add(dl_headers, "X-Content-Type-Options", "nosniff")
        set dl_headers to MiniServeHttp.header_add(dl_headers, "ETag", dl_etag)
        set dl_cond to MiniServeHttp.evaluate_conditionals(dl_request, dl_etag, dl_request.method)
        if dl_cond.handled is yes then
            set dl_cond_headers to dl_cond.response.headers
            set dl_cond_headers to MiniServeHttp.header_set(dl_cond_headers, "ETag", dl_etag)
            if dl_cond.response.status is 304 then
                set dl_cond_headers to MiniServeHttp.header_set(dl_cond_headers, "Cache-Control", "no-cache")
            end
            give back MiniServeHttp.make_response(dl_cond.response.status, dl_cond_headers, dl_cond.response.body)
        end
        give back MiniServeHttp.make_response(200, dl_headers, dl_body)
    end

    to static_path_is_special(sp_path)
        import MiniServeText
        import MiniServeHttp
        if not is_text(sp_path) then
            give back yes
        end
        set sp_norm to text.replace(sp_path, "\\", "/")
        set sp_lower to lowercase(sp_norm)
        set sp_parts to text.split(sp_lower, "/")
        for each sp_part in sp_parts
            if sp_part is "dev" or sp_part is "proc" or sp_part is "sys" or sp_part is "run" then
                // Reject known virtual/special filesystem roots unless they are
                // just a relative filename component named like them.
                if starts_with(sp_lower, "/" + sp_part + "/") is yes or sp_lower is "/" + sp_part then
                    give back yes
                end
            end
        end
        if starts_with(sp_lower, "/dev/") is yes or starts_with(sp_lower, "/proc/") is yes or starts_with(sp_lower, "/sys/") is yes then
            give back yes
        end
        give back no
    end

    to serve_static(ss_request, ss_root, ss_options)
        import MiniServeText
        import MiniServeHttp
        if ss_request.method is not "GET" and ss_request.method is not "HEAD" then
            set ss_headers to MiniServeHttp.header_add([], "Allow", "GET, HEAD")
            set ss_headers to MiniServeHttp.header_add(ss_headers, "Content-Type", MST_TEXT_TYPE)
            give back MiniServeHttp.make_response(405, ss_headers, "Method Not Allowed\n")
        end
        set ss_path to decode_request_path(ss_request)
        set ss_resolved to resolve_static(ss_root, ss_path, ss_options)
        if ss_resolved.ok is no then
            if ss_resolved.status is 403 then
                give back MiniServeHttp.make_response(403, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Forbidden\n")
            end
            if ss_resolved.status is 400 then
                give back MiniServeHttp.make_response(400, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Bad Request\n")
            end
            give back MiniServeHttp.make_response(404, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Not Found\n")
        end
        if ss_resolved.is_directory is yes then
            set ss_clean to MiniServeText.normalize_path(ss_path)
            if ends_with(ss_clean, "/") is no then
                set ss_location to MiniServeText.url_escape_path(ss_clean) + "/"
                if is_text(ss_request.query) and ss_request.query is not "" then
                    set ss_location to ss_location + "?" + ss_request.query
                end
                give back MiniServeHttp.redirect_response(301, ss_location)
            end
            set ss_listing to no
            if is_record(ss_options) then
                if ss_options.listing is yes then
                    set ss_listing to yes
                end
            end
            if ss_listing is no then
                give back MiniServeHttp.make_response(403, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Forbidden\n")
            end
            give back directory_listing_html(ss_request, ss_root, ss_options)
        end
        if static_path_is_special(ss_resolved.path) is yes then
            give back MiniServeHttp.make_response(403, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Forbidden\n")
        end
        set ss_size to file_size(ss_resolved.path)
        if ss_size > MSF_MAX_STATIC_BYTES then
            give back MiniServeHttp.make_response(413, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Payload Too Large\n")
        end
        // Bound reads from the descriptor when the stdlib provides a size
        // primitive; without one the post-read cap below still rejects any
        // oversized body before it can be framed or buffered by callers.
        if ss_size >= 0 and ss_size > MSF_MAX_STATIC_BYTES then
            give back MiniServeHttp.make_response(413, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Payload Too Large\n")
        end
        if static_path_confined(ss_root, ss_resolved.path) is no then
            give back MiniServeHttp.make_response(403, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Forbidden\n")
        end
        set ss_read to read_file_bounded(ss_resolved.path, MSF_MAX_STATIC_BYTES)
        if ss_read.ok is no then
            if ss_read.status is 404 then
                give back MiniServeHttp.make_response(404, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Not Found\n")
            end
            if ss_read.status is 403 then
                give back MiniServeHttp.make_response(403, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Forbidden\n")
            end
            if ss_read.status is 413 then
                give back MiniServeHttp.make_response(413, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Payload Too Large\n")
            end
            give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error\n")
        end
        set ss_body to ss_read.text
        if MiniServeText.byte_length(ss_body) > MSF_MAX_STATIC_BYTES then
            give back MiniServeHttp.make_response(413, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Payload Too Large\n")
        end
        set ss_etag to "\"" + hash.sha256(ss_body) + "\""
        set ss_headers to MiniServeHttp.header_add([], "Content-Type", ss_resolved.content_type)
        set ss_headers to MiniServeHttp.header_add(ss_headers, "ETag", ss_etag)
        set ss_headers to MiniServeHttp.header_add(ss_headers, "Accept-Ranges", "bytes")
        set ss_headers to MiniServeHttp.header_add(ss_headers, "Cache-Control", "no-cache")
        set ss_cond to MiniServeHttp.evaluate_conditionals(ss_request, ss_etag, ss_request.method)
        if ss_cond.handled is yes then
            set ss_cond_headers to ss_cond.response.headers
            set ss_cond_headers to MiniServeHttp.header_set(ss_cond_headers, "ETag", ss_etag)
            set ss_cond_headers to MiniServeHttp.header_set(ss_cond_headers, "Accept-Ranges", "bytes")
            if ss_cond.response.status is 304 then
                set ss_cond_headers to MiniServeHttp.header_set(ss_cond_headers, "Cache-Control", "no-cache")
            end
            give back MiniServeHttp.make_response(ss_cond.response.status, ss_cond_headers, ss_cond.response.body)
        end
        set ss_head to no
        if ss_request.method is "HEAD" then
            set ss_head to yes
        end
        set ss_range to MiniServeHttp.range_response(ss_request, ss_body, ss_resolved.content_type, ss_etag, ss_head)
        if ss_range is not nothing then
            give back ss_range
        end
        give back MiniServeHttp.make_response(200, ss_headers, ss_body)
    end

    to filename_is_reserved(fr_name)
        if not is_text(fr_name) then
            give back no
        end
        if ends_with(fr_name, ".") or ends_with(fr_name, " ") then
            give back yes
        end
        set fr_base to fr_name
        set fr_dot to text.index_of(fr_base, ".")
        if fr_dot is not nothing then
            set fr_base to text.slice(fr_base, 0, fr_dot)
        end
        while length(fr_base) > 0 and (ends_with(fr_base, " ") or ends_with(fr_base, "."))
            set fr_base to text.slice(fr_base, 0, length(fr_base) - 1)
        end
        set fr_upper to lowercase(fr_base)
        if fr_upper is "con" or fr_upper is "prn" or fr_upper is "aux" or fr_upper is "nul" then
            give back yes
        end
        if fr_upper is "clock$" or fr_upper is "conin$" or fr_upper is "conout$" then
            give back yes
        end
        if length(fr_upper) is 4 then
            if starts_with(fr_upper, "com") or starts_with(fr_upper, "lpt") then
                set fr_digit to text.slice(fr_upper, 3, 1)
                if text.index_of("123456789", fr_digit) is not nothing then
                    give back yes
                end
            end
        end
        give back no
    end

    to upload_location_path(ul_rel)
        import MiniServeText
        import MiniServeHttp
        if not is_text(ul_rel) then
            give back "/"
        end
        set ul_clean to ul_rel
        while starts_with(ul_clean, "/") is yes
            set ul_clean to MiniServeText.slice_safe(ul_clean, 1, length(ul_clean) - 1)
        end
        give back MiniServeText.url_escape_path("/" + ul_clean)
    end

    to filename_is_safe_with_hidden(fn_name, fn_allow_hidden)
        import MiniServeText
        import MiniServeHttp
        if not is_text(fn_name) then
            give back no
        end
        if fn_name is "" or fn_name is "." or fn_name is ".." then
            give back no
        end
        if filename_is_reserved(fn_name) is yes then
            give back no
        end
        // Reserve the server temp namespace and reject invalid/control bytes.
        if starts_with(fn_name, ".") and fn_allow_hidden is not yes then
            give back no
        end
        if text.index_of(lowercase(fn_name), ".ms-tmp-") is not nothing then
            give back no
        end
        set fn_allowed to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._ ()[]{}!@#$%^&+,;='~"
        set fn_i to 0
        while fn_i < length(fn_name)
            set fn_ch to MiniServeText.char_at(fn_name, fn_i)
            if fn_ch is "/" or fn_ch is "\\" or fn_ch is ":" or fn_ch is "*" or fn_ch is "?" or fn_ch is "\"" or fn_ch is "<" or fn_ch is ">" or fn_ch is "|" then
                give back no
            end
            set fn_bytes to bytes_from_text(fn_ch)
            for each fn_byte in fn_bytes
                if fn_byte < 32 or fn_byte is 127 then
                    give back no
                end
                if fn_byte > 126 then
                    give back no
                end
            end
            if text.index_of(fn_allowed, fn_ch) is nothing then
                give back no
            end
            set fn_i to fn_i + 1
        end
        give back yes
    end

    to filename_is_safe(fn_name)
        give back filename_is_safe_with_hidden(fn_name, no)
    end

    to upload_target_options(ut_root, ut_raw_path, ut_options)
        import MiniServeText
        import MiniServeHttp
        if not is_text(ut_raw_path) then
            give back {ok: no, status: 400, path: nothing, rel: "", message: "path is not text"}
        end
        if path_has_control(ut_raw_path) is yes then
            give back {ok: no, status: 400, path: nothing, rel: "", message: "path has control characters"}
        end
        if MiniServeText.has_parent_segment(ut_raw_path) is yes then
            give back {ok: no, status: 403, path: nothing, rel: "", message: "parent segment"}
        end
        set ut_show_hidden to no
        if is_record(ut_options) then
            if ut_options.show_hidden is yes then
                set ut_show_hidden to yes
            end
        end
        set ut_clean to MiniServeText.normalize_path(ut_raw_path)
        if ut_show_hidden is no and path_has_hidden_segment(ut_clean) is yes then
            give back {ok: no, status: 404, path: nothing, rel: "", message: "hidden path"}
        end
        set ut_rel to MiniServeText.slice_safe(ut_clean, 1, length(ut_clean) - 1)
        if ut_rel is "" or ends_with(ut_rel, "/") then
            give back {ok: no, status: 409, path: nothing, rel: ut_rel, message: "upload path needs a file name"}
        end
        for each ut_segment in text.split(ut_rel, "/")
            if ut_segment is not "" then
                if filename_is_safe_with_hidden(ut_segment, ut_show_hidden) is no then
                    give back {ok: no, status: 400, path: nothing, rel: ut_rel, message: "invalid file name"}
                end
            end
        end
        set ut_full to to_text(path.join(ut_root, ut_rel))
        set ut_base_name to path.filename(ut_full)
        if ut_base_name is nothing then
            give back {ok: no, status: 400, path: nothing, rel: ut_rel, message: "invalid file name"}
        end
        if filename_is_safe_with_hidden(to_text(ut_base_name), ut_show_hidden) is no then
            give back {ok: no, status: 400, path: nothing, rel: ut_rel, message: "invalid file name"}
        end
        if is_directory(ut_full) is yes then
            give back {ok: no, status: 409, path: nothing, rel: ut_rel, message: "target is a directory"}
        end
        set ut_parent to path.parent(ut_full)
        if ut_parent is nothing then
            give back {ok: no, status: 400, path: nothing, rel: ut_rel, message: "invalid target"}
        end
        if is_directory(to_text(ut_parent)) is no then
            give back {ok: no, status: 409, path: nothing, rel: ut_rel, message: "parent directory does not exist"}
        end
        if static_path_confined(ut_root, ut_full) is no then
            give back {ok: no, status: 403, path: nothing, rel: ut_rel, message: "outside document root"}
        end
        give back {ok: yes, status: 200, path: ut_full, rel: ut_rel, message: ""}
    end

    to upload_directory_options(ud_root, ud_raw_path, ud_options)
        import MiniServeText
        import MiniServeHttp
        if not is_text(ud_raw_path) then
            give back {ok: no, status: 400, path: nothing, rel: "", message: "path is not text"}
        end
        if path_has_control(ud_raw_path) is yes then
            give back {ok: no, status: 400, path: nothing, rel: "", message: "path has control characters"}
        end
        if MiniServeText.has_parent_segment(ud_raw_path) is yes then
            give back {ok: no, status: 403, path: nothing, rel: "", message: "parent segment"}
        end
        set ud_show_hidden to no
        if is_record(ud_options) then
            if ud_options.show_hidden is yes then
                set ud_show_hidden to yes
            end
        end
        set ud_clean to MiniServeText.normalize_path(ud_raw_path)
        if ud_show_hidden is no and path_has_hidden_segment(ud_clean) is yes then
            give back {ok: no, status: 404, path: nothing, rel: "", message: "hidden path"}
        end
        set ud_rel to MiniServeText.slice_safe(ud_clean, 1, length(ud_clean) - 1)
        if ends_with(ud_rel, "/") and ud_rel is not "" then
            set ud_rel to MiniServeText.slice_safe(ud_rel, 0, length(ud_rel) - 1)
        end
        set ud_full to ud_root
        if ud_rel is not "" then
            set ud_full to to_text(path.join(ud_root, ud_rel))
        end
        if is_directory(ud_full) is no then
            give back {ok: no, status: 409, path: nothing, rel: ud_rel, message: "upload directory does not exist"}
        end
        if static_path_confined(ud_root, ud_full) is no then
            give back {ok: no, status: 403, path: nothing, rel: ud_rel, message: "outside document root"}
        end
        give back {ok: yes, status: 200, path: ud_full, rel: ud_rel, message: ""}
    end

    to upload_target(ut_root, ut_raw_path)
        give back upload_target_options(ut_root, ut_raw_path, nothing)
    end

    to upload_directory(ud_root, ud_raw_path)
        give back upload_directory_options(ud_root, ud_raw_path, nothing)
    end

    to sanitize_filename(sf_name)
        import MiniServeText
        import MiniServeHttp
        if not is_text(sf_name) then
            give back ""
        end
        set sf_clean to text.replace(sf_name, "\\", "/")
        set sf_base to path.filename(sf_clean)
        if sf_base is nothing then
            give back ""
        end
        set sf_base to to_text(sf_base)
        if sf_base is "" or sf_base is "." or sf_base is ".." then
            give back ""
        end
        if filename_is_safe(sf_base) is no then
            give back ""
        end
        give back sf_base
    end

    to unquote_value(uq_value)
        import MiniServeText
        import MiniServeHttp
        set uq_text to trim(uq_value)
        if length(uq_text) >= 2 then
            if starts_with(uq_text, "\"") and ends_with(uq_text, "\"") then
                set uq_text to MiniServeText.slice_safe(uq_text, 1, length(uq_text) - 2)
            end
        end
        give back uq_text
    end

    to parse_disposition(pd_value)
        import MiniServeText
        import MiniServeHttp
        set pd_name to ""
        set pd_filename to ""
        if not is_text(pd_value) then
            give back {name: pd_name, filename: pd_filename}
        end
        for each pd_part in text.split(pd_value, ";")
            set pd_clean to trim(pd_part)
            set pd_lower to lowercase(pd_clean)
            if starts_with(pd_lower, "name=") then
                set pd_name to unquote_value(MiniServeText.slice_safe(pd_clean, 5, length(pd_clean) - 5))
            else if starts_with(pd_lower, "filename=") then
                set pd_filename to unquote_value(MiniServeText.slice_safe(pd_clean, 9, length(pd_clean) - 9))
            else if starts_with(pd_lower, "filename*=") then
                set pd_extended to MiniServeText.slice_safe(pd_clean, 10, length(pd_clean) - 10)
                set pd_quote to text.index_of(pd_extended, "''")
                if pd_quote is not nothing then
                    set pd_decoded to MiniServeText.percent_decode_checked(MiniServeText.slice_safe(pd_extended, pd_quote + 2, length(pd_extended) - pd_quote - 2), no)
                    // Invalid extended encoding is ignored so it cannot
                    // override a valid fallback filename or echo raw bytes.
                    if pd_decoded.ok is yes then
                        set pd_filename to pd_decoded.text
                    end
                end
            end
        end
        give back {name: pd_name, filename: pd_filename}
    end

    to strip_part_edges(pe_text)
        import MiniServeText
        import MiniServeHttp
        set pe_out to pe_text
        if starts_with(pe_out, "\r\n") then
            set pe_out to MiniServeText.slice_safe(pe_out, 2, length(pe_out) - 2)
        else if starts_with(pe_out, "\n") then
            set pe_out to MiniServeText.slice_safe(pe_out, 1, length(pe_out) - 1)
        end
        if ends_with(pe_out, "\r\n") then
            set pe_out to MiniServeText.slice_safe(pe_out, 0, length(pe_out) - 2)
        else if ends_with(pe_out, "\n") then
            set pe_out to MiniServeText.slice_safe(pe_out, 0, length(pe_out) - 1)
        end
        give back pe_out
    end

    to find_text_from(ft_text, ft_needle, ft_from)
        import MiniServeText
        import MiniServeHttp
        if not is_text(ft_text) or not is_text(ft_needle) or ft_needle is "" then
            give back nothing
        end
        set ft_pos to floor(ft_from)
        if ft_pos < 0 then
            set ft_pos to 0
        end
        set ft_last to length(ft_text) - length(ft_needle)
        while ft_pos <= ft_last
            if MiniServeText.slice_safe(ft_text, ft_pos, length(ft_needle)) is ft_needle then
                give back ft_pos
            end
            set ft_pos to ft_pos + 1
        end
        give back nothing
    end

    to multipart_boundary_valid(mbv_value)
        import MiniServeText
        import MiniServeHttp
        if not is_text(mbv_value) or mbv_value is "" then
            give back no
        end
        if MiniServeText.byte_length(mbv_value) > MSF_MAX_BOUNDARY_BYTES then
            give back no
        end
        set mbv_i to 0
        while mbv_i < length(mbv_value)
            set mbv_ch to MiniServeText.char_at(mbv_value, mbv_i)
            if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'()+_,-./:=?", mbv_ch) is nothing then
                give back no
            end
            set mbv_i to mbv_i + 1
        end
        give back yes
    end

    to multipart_prefix_table(mpt_pattern)
        set mpt_table to []
        set mpt_k to 0
        set mpt_i to 0
        while mpt_i < length(mpt_pattern)
            if mpt_i > 0 then
                while mpt_k > 0 and mpt_pattern[mpt_i] is not mpt_pattern[mpt_k]
                    set mpt_k to mpt_table[mpt_k - 1]
                end
                if mpt_pattern[mpt_i] is mpt_pattern[mpt_k] then
                    set mpt_k to mpt_k + 1
                end
            end
            set mpt_table to push(mpt_table, mpt_k)
            set mpt_i to mpt_i + 1
        end
        give back mpt_table
    end

    to multipart_delimiter_at_bytes(mdb_body, mdb_pos, mdb_delim)
        set mdb_len to length(mdb_delim)
        if mdb_pos < 0 or mdb_pos + mdb_len > length(mdb_body) then
            give back {valid: no, closing: no, next: 0}
        end
        if mdb_pos > 0 then
            // Strict CRLF before a delimiter line; a bare LF is not a delimiter.
            if mdb_pos < 2 then
                give back {valid: no, closing: no, next: 0}
            end
            if mdb_body[mdb_pos - 2] is not 13 or mdb_body[mdb_pos - 1] is not 10 then
                give back {valid: no, closing: no, next: 0}
            end
        end
        set mdb_i to 0
        while mdb_i < mdb_len
            if mdb_body[mdb_pos + mdb_i] is not mdb_delim[mdb_i] then
                give back {valid: no, closing: no, next: 0}
            end
            set mdb_i to mdb_i + 1
        end
        set mdb_after to mdb_pos + mdb_len
        if mdb_after + 1 < length(mdb_body) then
            if mdb_body[mdb_after] is 45 and mdb_body[mdb_after + 1] is 45 then
                set mdb_tail to mdb_after + 2
                if mdb_tail is length(mdb_body) then
                    give back {valid: yes, closing: yes, next: length(mdb_body)}
                end
                if mdb_tail + 1 < length(mdb_body) then
                    if mdb_body[mdb_tail] is 13 and mdb_body[mdb_tail + 1] is 10 then
                        give back {valid: yes, closing: yes, next: mdb_tail + 2}
                    end
                end
                give back {valid: no, closing: no, next: 0}
            end
        end
        if mdb_after + 1 < length(mdb_body) then
            if mdb_body[mdb_after] is 13 and mdb_body[mdb_after + 1] is 10 then
                give back {valid: yes, closing: no, next: mdb_after + 2}
            end
        end
        give back {valid: no, closing: no, next: 0}
    end

    to multipart_delimiter_at(mda_body, mda_pos, mda_delim)
        import MiniServeText
        if not is_text(mda_body) or not is_text(mda_delim) then
            give back {valid: no, closing: no, next: 0}
        end
        set mda_bytes to bytes_from_text(mda_body)
        set mda_delim_bytes to bytes_from_text(mda_delim)
        set mda_byte_pos to 0
        if mda_pos > 0 then
            set mda_byte_pos to MiniServeText.byte_length(MiniServeText.slice_safe(mda_body, 0, mda_pos))
        end
        set mda_at to multipart_delimiter_at_bytes(mda_bytes, mda_byte_pos, mda_delim_bytes)
        if mda_at.valid is no then
            give back mda_at
        end
        // Convert the byte cursor back to a character cursor for callers that
        // still operate on text positions.
        set mda_chars to 0
        if mda_at.next >= length(mda_bytes) then
            set mda_chars to length(mda_body)
        else
            set mda_chars to length(bytes_text(take(mda_bytes, mda_at.next)))
        end
        give back {valid: yes, closing: mda_at.closing, next: mda_chars}
    end

    to find_multipart_delimiter_bytes(fdb_body, fdb_delim, fdb_from)
        // Linear-time KMP scan over UTF-8 bytes. Each byte is visited once even
        // when the body is full of near-miss delimiter prefixes.
        set fdb_len to length(fdb_body)
        set fdb_mlen to length(fdb_delim)
        if fdb_mlen is 0 or fdb_from >= fdb_len then
            give back {found: no, pos: 0, closing: no, next: 0}
        end
        set fdb_table to multipart_prefix_table(fdb_delim)
        set fdb_i to floor(fdb_from)
        if fdb_i < 0 then
            set fdb_i to 0
        end
        set fdb_j to 0
        while fdb_i < fdb_len
            while fdb_j > 0 and fdb_body[fdb_i] is not fdb_delim[fdb_j]
                set fdb_j to fdb_table[fdb_j - 1]
            end
            if fdb_body[fdb_i] is fdb_delim[fdb_j] then
                set fdb_j to fdb_j + 1
            end
            if fdb_j is fdb_mlen then
                set fdb_start to fdb_i - fdb_mlen + 1
                set fdb_at to multipart_delimiter_at_bytes(fdb_body, fdb_start, fdb_delim)
                if fdb_at.valid is yes then
                    give back {found: yes, pos: fdb_start, closing: fdb_at.closing, next: fdb_at.next}
                end
                set fdb_j to fdb_table[fdb_j - 1]
            end
            set fdb_i to fdb_i + 1
        end
        give back {found: no, pos: 0, closing: no, next: 0}
    end

    to find_multipart_delimiter(fmd_body, fmd_delim, fmd_from)
        import MiniServeText
        if not is_text(fmd_body) or not is_text(fmd_delim) then
            give back {found: no, pos: 0, closing: no, next: 0}
        end
        set fmd_bytes to bytes_from_text(fmd_body)
        set fmd_delim_bytes to bytes_from_text(fmd_delim)
        set fmd_byte_from to 0
        if fmd_from > 0 then
            set fmd_byte_from to MiniServeText.byte_length(MiniServeText.slice_safe(fmd_body, 0, fmd_from))
        end
        set fmd_found to find_multipart_delimiter_bytes(fmd_bytes, fmd_delim_bytes, fmd_byte_from)
        if fmd_found.found is no then
            give back fmd_found
        end
        set fmd_char_pos to length(bytes_text(take(fmd_bytes, fmd_found.pos)))
        set fmd_char_next to length(fmd_body)
        if fmd_found.next < length(fmd_bytes) then
            set fmd_char_next to length(bytes_text(take(fmd_bytes, fmd_found.next)))
        end
        give back {found: yes, pos: fmd_char_pos, closing: fmd_found.closing, next: fmd_char_next}
    end

    to bytes_has_strict_crlf(bsc_bytes)
        set bsc_i to 0
        while bsc_i < length(bsc_bytes)
            set bsc_b to bsc_bytes[bsc_i]
            if bsc_b is 13 then
                if bsc_i + 1 >= length(bsc_bytes) then
                    give back no
                end
                if bsc_bytes[bsc_i + 1] is not 10 then
                    give back no
                end
                set bsc_i to bsc_i + 2
            else if bsc_b is 10 then
                give back no
            else
                set bsc_i to bsc_i + 1
            end
        end
        give back yes
    end

    to bytes_find_header_end(bfh_bytes)
        set bfh_i to 0
        while bfh_i + 3 < length(bfh_bytes)
            if bfh_bytes[bfh_i] is 13 and bfh_bytes[bfh_i + 1] is 10 and bfh_bytes[bfh_i + 2] is 13 and bfh_bytes[bfh_i + 3] is 10 then
                give back {found: yes, index: bfh_i, width: 4}
            end
            set bfh_i to bfh_i + 1
        end
        give back {found: no, index: 0, width: 0}
    end

    to parse_multipart(pm_body, pm_boundary)
        import MiniServeText
        import MiniServeHttp
        if (not is_text(pm_body) and not is_list(pm_body)) or not is_text(pm_boundary) or pm_boundary is "" then
            give back {ok: no, parts: [], message: "invalid multipart body"}
        end
        if multipart_boundary_valid(pm_boundary) is no then
            give back {ok: no, parts: [], message: "invalid multipart boundary"}
        end
        set pm_bytes to MiniServeText.bytes_of(pm_body)
        set pm_delim to "--" + pm_boundary
        set pm_delim_bytes to bytes_from_text(pm_delim)
        set pm_first to multipart_delimiter_at_bytes(pm_bytes, 0, pm_delim_bytes)
        if pm_first.valid is no or pm_first.closing is yes then
            give back {ok: no, parts: [], message: "missing multipart boundary"}
        end
        set pm_parts to []
        set pm_cursor to pm_first.next
        set pm_done to no
        while pm_done is no
            set pm_next to find_multipart_delimiter_bytes(pm_bytes, pm_delim_bytes, pm_cursor)
            if pm_next.found is no then
                give back {ok: no, parts: [], message: "missing closing multipart boundary"}
            end
            set pm_chunk_bytes to MiniServeHttp.chunk_bytes_slice(pm_bytes, pm_cursor, pm_next.pos - pm_cursor)
            set pm_cursor to pm_next.next
            // Delimiters are CRLF-anchored, so a part chunk ends with the CRLF
            // belonging to the following boundary line. Strip exactly that.
            if length(pm_chunk_bytes) >= 2 then
                if pm_chunk_bytes[length(pm_chunk_bytes) - 2] is 13 and pm_chunk_bytes[length(pm_chunk_bytes) - 1] is 10 then
                    set pm_chunk_bytes to take(pm_chunk_bytes, length(pm_chunk_bytes) - 2)
                end
            end
            set pm_chunk to ""
            try
                set pm_chunk to bytes_text(pm_chunk_bytes)
            catch error
                give back {ok: no, parts: [], message: "invalid multipart body encoding"}
            end
            if length(pm_parts) >= MSF_MAX_MULTIPART_PARTS then
                give back {ok: no, parts: [], message: "too many multipart parts"}
            end
            if pm_next.closing is yes and trim(pm_chunk) is "" then
                set pm_done to yes
            else
                set pm_head_end to bytes_find_header_end(pm_chunk_bytes)
                if pm_head_end.found is yes then
                    // pm_head_end.index is a byte offset into the raw body
                    // bytes; assert it against the raw byte slice explicitly so
                    // multibyte UTF-8 cannot bypass the byte budget.
                    set pm_header_bytes_budget to take(pm_chunk_bytes, pm_head_end.index)
                    if length(pm_header_bytes_budget) > MSF_MAX_MULTIPART_HEADER_BYTES then
                        give back {ok: no, parts: [], message: "multipart headers too large"}
                    end
                else if length(pm_chunk_bytes) > MSF_MAX_MULTIPART_HEADER_BYTES then
                    give back {ok: no, parts: [], message: "multipart headers too large"}
                end
                set pm_headers_text to ""
                set pm_part_body to ""
                if pm_head_end.found is yes then
                    set pm_header_bytes to take(pm_chunk_bytes, pm_head_end.index)
                    if bytes_has_strict_crlf(pm_header_bytes) is no then
                        give back {ok: no, parts: [], message: "invalid line ending"}
                    end
                    try
                        set pm_headers_text to bytes_text(pm_header_bytes)
                    catch error
                        give back {ok: no, parts: [], message: "invalid multipart header"}
                    end
                    set pm_body_bytes to MiniServeHttp.chunk_bytes_slice(pm_chunk_bytes, pm_head_end.index + pm_head_end.width, length(pm_chunk_bytes) - pm_head_end.index - pm_head_end.width)
                    try
                        set pm_part_body to bytes_text(pm_body_bytes)
                    catch error
                        give back {ok: no, parts: [], message: "invalid multipart body encoding"}
                    end
                else
                    if bytes_has_strict_crlf(pm_chunk_bytes) is no then
                        give back {ok: no, parts: [], message: "invalid line ending"}
                    end
                end
                set pm_part_headers to []
                for each pm_line in MiniServeHttp.split_header_lines(pm_headers_text)
                    if trim(pm_line) is not "" then
                        set pm_first_char to MiniServeText.char_at(pm_line, 0)
                        if pm_first_char is " " or pm_first_char is "\t" then
                            give back {ok: no, parts: [], message: "invalid multipart header"}
                        end
                        set pm_header to MiniServeHttp.parse_header_line(pm_line)
                        if pm_header.ok is no then
                            give back {ok: no, parts: [], message: "invalid multipart header"}
                        end
                        set pm_part_headers to push(pm_part_headers, pm_header.header)
                    end
                end
                set pm_disp to parse_disposition(MiniServeHttp.header_get(pm_part_headers, "content-disposition"))
                set pm_type to MiniServeHttp.header_get(pm_part_headers, "content-type")
                if pm_type is nothing then
                    set pm_type to MST_OCTET_TYPE
                end
                set pm_parts to push(pm_parts, {name: pm_disp.name, filename: pm_disp.filename, content_type: pm_type, body: pm_part_body})
                if pm_next.closing is yes then
                    set pm_done to yes
                end
            end
        end
        if pm_cursor < length(pm_bytes) then
            set pm_trailing_bytes to MiniServeHttp.chunk_bytes_slice(pm_bytes, pm_cursor, length(pm_bytes) - pm_cursor)
            try
                set pm_trailing to bytes_text(pm_trailing_bytes)
                if trim(pm_trailing) is not "" then
                    give back {ok: no, parts: [], message: "trailing multipart data"}
                end
            catch error
                give back {ok: no, parts: [], message: "trailing multipart data"}
            end
        end
        give back {ok: yes, parts: pm_parts, message: ""}
    end

    to split_header_parts(sh_text)
        import MiniServeText
        set sh_parts to []
        set sh_current to ""
        set sh_quote to no
        set sh_escape to no
        set sh_i to 0
        while sh_i < length(sh_text)
            set sh_ch to MiniServeText.char_at(sh_text, sh_i)
            if sh_escape is yes then
                set sh_current to sh_current + sh_ch
                set sh_escape to no
            else if sh_quote is yes and sh_ch is "\\" then
                set sh_current to sh_current + sh_ch
                set sh_escape to yes
            else if sh_ch is "\"" then
                if sh_quote is yes then
                    set sh_quote to no
                else
                    set sh_quote to yes
                end
                set sh_current to sh_current + sh_ch
            else if sh_ch is ";" and sh_quote is no then
                set sh_parts to push(sh_parts, sh_current)
                set sh_current to ""
            else
                set sh_current to sh_current + sh_ch
            end
            set sh_i to sh_i + 1
        end
        set sh_parts to push(sh_parts, sh_current)
        give back sh_parts
    end

    to parse_header_parameter(hp_part)
        import MiniServeText
        set hp_bad to {ok: no, name: "", value: "", message: "invalid parameter"}
        set hp_text to trim(hp_part)
        if hp_text is "" then
            give back hp_bad
        end
        set hp_eq to text.index_of(hp_text, "=")
        if hp_eq is nothing then
            give back hp_bad
        end
        set hp_name to lowercase(trim(MiniServeText.slice_safe(hp_text, 0, hp_eq)))
        if hp_name is "" then
            give back hp_bad
        end
        set hp_ni to 0
        while hp_ni < length(hp_name)
            set hp_nch to MiniServeText.char_at(hp_name, hp_ni)
            if text.index_of("abcdefghijklmnopqrstuvwxyz0123456789!#$%&'*+-.^_`|~", hp_nch) is nothing then
                give back hp_bad
            end
            set hp_ni to hp_ni + 1
        end
        set hp_raw to trim(MiniServeText.slice_safe(hp_text, hp_eq + 1, length(hp_text) - hp_eq - 1))
        set hp_value to ""
        if starts_with(hp_raw, "\"") then
            set hp_closed to no
            set hp_escape to no
            set hp_i to 1
            while hp_i < length(hp_raw)
                set hp_ch to MiniServeText.char_at(hp_raw, hp_i)
                if hp_escape is yes then
                    set hp_value to hp_value + hp_ch
                    set hp_escape to no
                else if hp_ch is "\\" then
                    set hp_escape to yes
                else if hp_ch is "\"" then
                    set hp_closed to yes
                    break
                else
                    set hp_value to hp_value + hp_ch
                end
                set hp_i to hp_i + 1
            end
            if hp_closed is no then
                give back hp_bad
            end
            if trim(MiniServeText.slice_safe(hp_raw, hp_i + 1, length(hp_raw) - hp_i - 1)) is not "" then
                give back hp_bad
            end
        else
            if text.index_of(hp_raw, "\"") is not nothing then
                give back hp_bad
            end
            set hp_value to hp_raw
        end
        give back {ok: yes, name: hp_name, value: hp_value, message: ""}
    end

    to boundary_token_ok(bt_value)
        import MiniServeText
        if not is_text(bt_value) then
            give back no
        end
        if bt_value is "" or MiniServeText.byte_length(bt_value) > MSF_MAX_BOUNDARY_BYTES then
            give back no
        end
        set bt_i to 0
        while bt_i < length(bt_value)
            set bt_ch to MiniServeText.char_at(bt_value, bt_i)
            if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'()+_,-./:=?", bt_ch) is nothing then
                give back no
            end
            set bt_i to bt_i + 1
        end
        give back yes
    end

    to is_multipart_content_type(mc_content_type)
        import MiniServeText
        if not is_text(mc_content_type) then
            give back no
        end
        if MiniServeText.byte_length(mc_content_type) > 1024 then
            give back no
        end
        set mc_parts to split_header_parts(mc_content_type)
        if length(mc_parts) < 1 then
            give back no
        end
        // Exact media type only: "multipart/form-dataevil" is not accepted.
        give back lowercase(trim(mc_parts[0])) is "multipart/form-data"
    end

    to boundary_from_content_type(bf_content_type)
        import MiniServeText
        import MiniServeHttp
        if is_multipart_content_type(bf_content_type) is no then
            give back nothing
        end
        set bf_parts to split_header_parts(bf_content_type)
        set bf_found to no
        set bf_value to ""
        set bf_index to 1
        while bf_index < length(bf_parts)
            set bf_param to parse_header_parameter(bf_parts[bf_index])
            if bf_param.ok is no then
                // A malformed parameter that mentions boundary is ambiguous:
                // reject rather than guessing which value the proxy used.
                if text.index_of(lowercase(bf_parts[bf_index]), "boundary") is not nothing then
                    give back nothing
                end
            else if bf_param.name is "boundary" then
                if bf_found is yes then
                    give back nothing
                end
                set bf_found to yes
                set bf_value to bf_param.value
            end
            set bf_index to bf_index + 1
        end
        if bf_found is no then
            give back nothing
        end
        if boundary_token_ok(bf_value) is no then
            give back nothing
        end
        give back bf_value
    end

    to upload_write_with(uww_path, uww_body, uww_existed, uww_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeState
        // Direct writes go through the same unique temp + rename path as
        // explicitly-requested atomic uploads so readers never see partial data.
        set uww_saved to MiniServeState.atomic_write(uww_path, uww_body)
        if uww_saved.ok is no then
            give back {ok: no, status: 500, message: uww_saved.message, atomic: yes}
        end
        if uww_existed is yes then
            give back {ok: yes, status: 204, message: "", atomic: yes}
        end
        give back {ok: yes, status: 201, message: "", atomic: yes}
    end

    to upload_stage(us_path, us_body)
        import MiniServeText
        import MiniServeHttp
        import MiniServeState
        if not is_text(us_path) or not is_text(us_body) then
            give back {ok: no, path: "", temp: "", message: "invalid upload staging request"}
        end
        set us_temp to MiniServeState.unique_temp_path(us_path, "write")
        if us_temp is "" then
            give back {ok: no, path: us_path, temp: "", message: "cannot choose upload temporary path"}
        end
        set us_created to no
        try
            set us_created to files.create_exclusive(us_temp, us_body)
        catch error of Error us_problem
            MiniServeState.remove_quiet(us_temp)
            give back {ok: no, path: us_path, temp: "", message: us_problem.message}
        end
        if us_created is not yes then
            MiniServeState.remove_quiet(us_temp)
            give back {ok: no, path: us_path, temp: "", message: "temporary file already exists"}
        end
        give back {ok: yes, path: us_path, temp: us_temp, message: ""}
    end

    to upload_stage_commit(uc_temp, uc_path)
        import MiniServeText
        import MiniServeHttp
        // Refuse to rename through a final-component symlink or special file
        // that appeared after validation (narrows the TOCTOU window).
        if files.exists(uc_path) is yes then
            set uc_lstat to path_lstat_meta(uc_path)
            if uc_lstat.ok is no then
                give back {ok: no, message: "cannot inspect upload target"}
            end
            if uc_lstat.meta.is_symlink is yes or uc_lstat.meta.kind is "symlink" then
                give back {ok: no, message: "upload target is a symbolic link"}
            end
        else
            set uc_probe to path_lstat_meta(uc_path)
            if uc_probe.ok is yes then
                // Broken symlink or other entry that exists only in lstat.
                give back {ok: no, message: "upload target is a symbolic link"}
            end
        end
        try
            files.rename(uc_temp, uc_path)
        catch error of Error uc_problem
            give back {ok: no, message: uc_problem.message}
        end
        give back {ok: yes, message: ""}
    end

    to upload_stage_discard(ud_temp)
        import MiniServeText
        import MiniServeHttp
        import MiniServeState
        MiniServeState.remove_quiet(ud_temp)
        give back nothing
    end

    to upload_write(uw_path, uw_body, uw_existed)
        give back upload_write_with(uw_path, uw_body, uw_existed, nothing)
    end

    to upload_journal(uj_options, uj_op, uj_path, uj_body)
        import MiniServeText
        import MiniServeHttp
        import MiniServeState
        set uj_journal to ""
        if is_record(uj_options) then
            if is_text(uj_options.journal) then
                set uj_journal to trim(uj_options.journal)
            else if is_text(uj_options.state) then
                set uj_journal to trim(uj_options.state)
            end
        end
        if uj_journal is "" then
            give back {ok: yes, skipped: yes, path: "", message: ""}
        end
        set uj_record to MiniServeState.journal_record(uj_op, uj_path, uj_body)
        if uj_record.ok is no then
            give back {ok: no, skipped: no, path: uj_journal, message: uj_record.message}
        end
        set uj_result to MiniServeState.journal_append(uj_journal, uj_record.record)
        give back {ok: uj_result.ok, skipped: uj_result.skipped, path: uj_journal, message: uj_result.message}
    end

    to upload_snapshot(us_path, us_limit)
        import MiniServeText
        import MiniServeHttp
        // Rollback snapshots must obey the same size cap as uploads so a huge
        // or special existing target cannot force an unbounded read.
        set us_limit_bytes to MSF_MAX_STATIC_BYTES
        if is_number(us_limit) and us_limit >= 0 then
            set us_limit_bytes to floor(us_limit)
        end
        set us_existed to files.exists(us_path)
        set us_body to ""
        set us_ok to yes
        set us_status to 200
        if us_existed is yes then
            set us_read to read_file_bounded(us_path, us_limit_bytes)
            if us_read.ok is no then
                give back {existed: us_existed, body: "", ok: no, status: us_read.status, message: us_read.message}
            end
            set us_body to us_read.text
        end
        give back {existed: us_existed, body: us_body, ok: us_ok, status: us_status, message: ""}
    end

    to upload_restore(ur_path, ur_snapshot)
        import MiniServeText
        import MiniServeHttp
        if not is_record(ur_snapshot) or ur_snapshot.ok is no then
            give back no
        end
        if ur_snapshot.existed is yes then
            // Rollback must be crash-safe too: stage the snapshot bytes in a
            // sibling temp file and rename them over the target so readers
            // never observe a half-written rollback, even if the journal
            // failure happened mid-request.
            set ur_stage to upload_stage(ur_path, ur_snapshot.body)
            if ur_stage.ok is no then
                give back no
            end
            set ur_commit to upload_stage_commit(ur_stage.temp, ur_path)
            if ur_commit.ok is no then
                upload_stage_discard(ur_stage.temp)
                give back no
            end
            give back yes
        end
        try
            if files.exists(ur_path) is yes then
                files.delete(ur_path)
            end
        catch error
            give back no
        end
        give back yes
    end

    to upload_authority_normalize(uan_text, uan_scheme)
        import MiniServeText
        if not is_text(uan_text) then
            give back ""
        end
        set uan_value to lowercase(trim(uan_text))
        if uan_value is "" then
            give back ""
        end
        if uan_scheme is "https" and ends_with(uan_value, ":443") then
            set uan_value to MiniServeText.slice_safe(uan_value, 0, length(uan_value) - 4)
        else if uan_scheme is "http" and ends_with(uan_value, ":80") then
            set uan_value to MiniServeText.slice_safe(uan_value, 0, length(uan_value) - 3)
        end
        give back uan_value
    end

    to upload_origin_authority(uoa_origin)
        import MiniServeText
        import MiniServeHttp
        if not is_text(uoa_origin) then
            give back {ok: no, scheme: "", authority: ""}
        end
        set uoa_text to trim(uoa_origin)
        if uoa_text is "" or lowercase(uoa_text) is "null" then
            give back {ok: no, scheme: "", authority: ""}
        end
        set uoa_sep to text.index_of(uoa_text, "://")
        if uoa_sep is nothing or uoa_sep is 0 then
            give back {ok: no, scheme: "", authority: ""}
        end
        set uoa_scheme to lowercase(MiniServeText.slice_safe(uoa_text, 0, uoa_sep))
        if uoa_scheme is not "http" and uoa_scheme is not "https" then
            give back {ok: no, scheme: "", authority: ""}
        end
        set uoa_authority to MiniServeText.slice_safe(uoa_text, uoa_sep + 3, length(uoa_text) - uoa_sep - 3)
        if uoa_authority is "" then
            give back {ok: no, scheme: "", authority: ""}
        end
        if MiniServeHttp.host_header_is_valid(uoa_authority) is no then
            give back {ok: no, scheme: "", authority: ""}
        end
        give back {ok: yes, scheme: uoa_scheme, authority: uoa_authority}
    end

    to upload_origin_allowed(uoa_request, uoa_options)
        import MiniServeHttp
        // Reject browser cross-site uploads: Origin, when present, must match
        // the request Host authority (or the configured canonical public host)
        // and Sec-Fetch-Site must not indicate a cross-site/same-site context.
        if not is_record(uoa_request) then
            give back no
        end
        set uoa_headers to []
        if is_list(uoa_request.headers) then
            set uoa_headers to uoa_request.headers
        end
        set uoa_fetch_sites to MiniServeHttp.header_values(uoa_headers, "sec-fetch-site")
        for each uoa_site in uoa_fetch_sites
            if is_text(uoa_site) then
                set uoa_site_norm to lowercase(trim(uoa_site))
                if uoa_site_norm is "cross-site" or uoa_site_norm is "same-site" then
                    give back no
                end
            end
        end
        set uoa_origins to MiniServeHttp.header_values(uoa_headers, "origin")
        if length(uoa_origins) is 0 then
            give back yes
        end
        if length(uoa_origins) > 1 then
            give back no
        end
        set uoa_parsed to upload_origin_authority(uoa_origins[0])
        if uoa_parsed.ok is no then
            give back no
        end
        set uoa_origin_norm to upload_authority_normalize(uoa_parsed.authority, uoa_parsed.scheme)
        if uoa_origin_norm is "" then
            give back no
        end
        set uoa_hosts to MiniServeHttp.header_values(uoa_headers, "host")
        if length(uoa_hosts) > 1 then
            give back no
        end
        if length(uoa_hosts) is 1 then
            if is_text(uoa_hosts[0]) and MiniServeHttp.host_header_is_valid(trim(uoa_hosts[0])) is yes then
                set uoa_host_norm to upload_authority_normalize(uoa_hosts[0], uoa_parsed.scheme)
                if uoa_host_norm is uoa_origin_norm then
                    give back yes
                end
            end
        end
        if is_record(uoa_options) then
            set uoa_public_host to uoa_options.public_host
            if is_text(uoa_public_host) then
                set uoa_public_trim to trim(uoa_public_host)
                if uoa_public_trim is not "" and MiniServeHttp.host_header_is_valid(uoa_public_trim) is yes then
                    set uoa_public_norm to upload_authority_normalize(uoa_public_trim, uoa_parsed.scheme)
                    if uoa_public_norm is uoa_origin_norm then
                        give back yes
                    end
                end
            end
        end
        give back no
    end

    to upload_origin_denied(uod_request, uod_options)
        import MiniServeHttp
        if upload_origin_allowed(uod_request, uod_options) is yes then
            give back nothing
        end
        give back MiniServeHttp.make_response(403, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Forbidden: cross-origin upload\n")
    end

    to put_upload(pu_request, pu_root, pu_options)
        import MiniServeText
        import MiniServeHttp
        set pu_origin_denied to upload_origin_denied(pu_request, pu_options)
        if pu_origin_denied is not nothing then
            give back pu_origin_denied
        end
        set pu_limit to MSH_DEFAULT_MAX_BODY_BYTES
        if is_record(pu_options) then
            if is_number(pu_options.max_upload) then
                set pu_limit to pu_options.max_upload
            end
        end
        if MiniServeText.byte_length(pu_request.body) > pu_limit then
            give back MiniServeHttp.make_response(413, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Payload Too Large\n")
        end
        set pu_target to upload_target_options(pu_root, decode_request_path(pu_request), pu_options)
        if pu_target.ok is no then
            give back MiniServeHttp.make_response(pu_target.status, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), MiniServeHttp.reason_phrase(pu_target.status) + ": " + pu_target.message + "\n")
        end
        set pu_snapshot to upload_snapshot(pu_target.path, pu_limit)
        if pu_snapshot.ok is no then
            give back MiniServeHttp.make_response(pu_snapshot.status, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), MiniServeHttp.reason_phrase(pu_snapshot.status) + ": " + pu_snapshot.message + "\n")
        end
        set pu_existed to pu_snapshot.existed
        set pu_stage to upload_stage(pu_target.path, pu_request.body)
        if pu_stage.ok is no then
            give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error\n")
        end
        set pu_commit to upload_stage_commit(pu_stage.temp, pu_target.path)
        if pu_commit.ok is no then
            upload_stage_discard(pu_stage.temp)
            give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error\n")
        end
        set pu_journal to upload_journal(pu_options, "put", "/" + pu_target.rel, pu_request.body)
        if pu_journal.ok is no then
            set pu_restore to upload_restore(pu_target.path, pu_snapshot)
            if pu_restore is no then
                give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error: journal write failed; rollback failed\n")
            end
            give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error: journal write failed\n")
        end
        set pu_saved_status to 201
        if pu_existed is yes then
            set pu_saved_status to 204
        end
        set pu_headers to MiniServeHttp.header_add([], "ETag", "\"" + hash.sha256(pu_request.body) + "\"")
        set pu_headers to MiniServeHttp.header_add(pu_headers, "Location", upload_location_path(pu_target.rel))
        if pu_journal.skipped is no then
            set pu_headers to MiniServeHttp.header_add(pu_headers, "X-Journal", "recorded")
        end
        if pu_saved_status is 201 then
            set pu_body to "Created " + pu_target.rel + "\n"
        else
            set pu_body to ""
        end
        if pu_saved_status is not 204 then
            set pu_headers to MiniServeHttp.header_add(pu_headers, "Content-Type", MST_TEXT_TYPE)
        end
        give back MiniServeHttp.make_response(pu_saved_status, pu_headers, pu_body)
    end

    to post_raw_upload(pr_request, pr_root, pr_options)
        import MiniServeText
        import MiniServeHttp
        set pr_origin_denied to upload_origin_denied(pr_request, pr_options)
        if pr_origin_denied is not nothing then
            give back pr_origin_denied
        end
        set pr_limit to MSH_DEFAULT_MAX_BODY_BYTES
        if is_record(pr_options) then
            if is_number(pr_options.max_upload) then
                set pr_limit to pr_options.max_upload
            end
        end
        if MiniServeText.byte_length(pr_request.body) > pr_limit then
            give back MiniServeHttp.make_response(413, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Payload Too Large\n")
        end
        set pr_target to upload_target_options(pr_root, decode_request_path(pr_request), pr_options)
        if pr_target.ok is no then
            give back MiniServeHttp.make_response(pr_target.status, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), MiniServeHttp.reason_phrase(pr_target.status) + ": " + pr_target.message + "\n")
        end
        set pr_snapshot to upload_snapshot(pr_target.path, pr_limit)
        if pr_snapshot.ok is no then
            give back MiniServeHttp.make_response(pr_snapshot.status, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), MiniServeHttp.reason_phrase(pr_snapshot.status) + ": " + pr_snapshot.message + "\n")
        end
        set pr_stage to upload_stage(pr_target.path, pr_request.body)
        if pr_stage.ok is no then
            give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error\n")
        end
        set pr_commit to upload_stage_commit(pr_stage.temp, pr_target.path)
        if pr_commit.ok is no then
            upload_stage_discard(pr_stage.temp)
            give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error\n")
        end
        set pr_journal to upload_journal(pr_options, "post", "/" + pr_target.rel, pr_request.body)
        if pr_journal.ok is no then
            set pr_restore to upload_restore(pr_target.path, pr_snapshot)
            if pr_restore is no then
                give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error: journal write failed; rollback failed\n")
            end
            give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error: journal write failed\n")
        end
        set pr_headers to MiniServeHttp.header_add([], "Location", upload_location_path(pr_target.rel))
        if pr_journal.skipped is no then
            set pr_headers to MiniServeHttp.header_add(pr_headers, "X-Journal", "recorded")
        end
        set pr_headers to MiniServeHttp.header_add(pr_headers, "Content-Type", MST_JSON_TYPE)
        give back MiniServeHttp.make_response(201, pr_headers, json.stringify({ok: yes, path: "/" + pr_target.rel, bytes: MiniServeText.byte_length(pr_request.body)}))
    end

    to multipart_upload(mu_request, mu_root, mu_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeState
        set mu_origin_denied to upload_origin_denied(mu_request, mu_options)
        if mu_origin_denied is not nothing then
            give back mu_origin_denied
        end
        set mu_limit to MSH_DEFAULT_MAX_BODY_BYTES
        if is_record(mu_options) then
            if is_number(mu_options.max_upload) then
                set mu_limit to mu_options.max_upload
            end
        end
        if MiniServeText.byte_length(mu_request.body) > mu_limit then
            give back MiniServeHttp.make_response(413, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Payload Too Large\n")
        end
        set mu_content_type to MiniServeHttp.header_get(mu_request.headers, "content-type")
        set mu_boundary to boundary_from_content_type(mu_content_type)
        if mu_boundary is nothing then
            give back MiniServeHttp.make_response(415, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Unsupported Media Type: expected multipart/form-data with boundary\n")
        end
        set mu_parsed to parse_multipart(mu_request.body, mu_boundary)
        if mu_parsed.ok is no then
            give back MiniServeHttp.make_response(400, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Bad Request: " + mu_parsed.message + "\n")
        end
        set mu_directory to upload_directory_options(mu_root, decode_request_path(mu_request), mu_options)
        if mu_directory.ok is no then
            give back MiniServeHttp.make_response(mu_directory.status, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), MiniServeHttp.reason_phrase(mu_directory.status) + ": " + mu_directory.message + "\n")
        end
        set mu_planned to []
        set mu_names to []
        for each mu_part in mu_parsed.parts
            set mu_has_filename to no
            if is_text(mu_part.filename) then
                if trim(mu_part.filename) is not "" then
                    set mu_has_filename to yes
                end
            end
            if mu_has_filename is yes then
                set mu_name to sanitize_filename(mu_part.filename)
                if mu_name is "" then
                    give back MiniServeHttp.make_response(400, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Bad Request: invalid upload file name\n")
                end
                set mu_full to to_text(path.join(mu_directory.path, mu_name))
                if static_path_confined(mu_root, mu_full) is no then
                    give back MiniServeHttp.make_response(403, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Forbidden: outside document root\n")
                end
                if is_directory(mu_full) is yes then
                    give back MiniServeHttp.make_response(409, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Conflict: target is a directory\n")
                end
                set mu_planned to push(mu_planned, {path: mu_full, name: mu_name, body: mu_part.body})
                set mu_names to push(mu_names, mu_name)
            end
        end
        if length(mu_planned) is 0 then
            give back MiniServeHttp.make_response(400, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Bad Request: no file parts\n")
        end
        set mu_staged to []
        for each mu_item in mu_planned
            set mu_snapshot to upload_snapshot(mu_item.path, mu_limit)
            if mu_snapshot.ok is no then
                for each mu_prior in mu_staged
                    upload_stage_discard(mu_prior.temp)
                end
                give back MiniServeHttp.make_response(mu_snapshot.status, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), MiniServeHttp.reason_phrase(mu_snapshot.status) + ": " + mu_snapshot.message + "\n")
            end
            set mu_stage to upload_stage(mu_item.path, mu_item.body)
            if mu_stage.ok is no then
                for each mu_prior in mu_staged
                    upload_stage_discard(mu_prior.temp)
                end
                give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error\n")
            end
            set mu_item_path to "/" + mu_item.name
            if mu_directory.rel is not "" then
                set mu_item_path to "/" + mu_directory.rel + "/" + mu_item.name
            end
            set mu_staged to push(mu_staged, {path: mu_item.path, temp: mu_stage.temp, journal_path: mu_item_path, body: mu_item.body, name: mu_item.name, snapshot: mu_snapshot})
        end
        // Journal all records as one all-or-nothing batch before committing
        // any file so a journal failure cannot leave records for rolled-back
        // writes (or files without matching records).
        set mu_journal_path to ""
        if is_record(mu_options) then
            if is_text(mu_options.journal) then
                set mu_journal_path to trim(mu_options.journal)
            else if is_text(mu_options.state) then
                set mu_journal_path to trim(mu_options.state)
            end
        end
        set mu_journal_batch to {ok: yes, skipped: yes, bytes_before: 0, appended: "", message: ""}
        if mu_journal_path is not "" then
            set mu_journal_records to []
            for each mu_jitem in mu_staged
                set mu_jrec to MiniServeState.journal_record("multipart", mu_jitem.journal_path, mu_jitem.body)
                if mu_jrec.ok is no then
                    for each mu_prior in mu_staged
                        upload_stage_discard(mu_prior.temp)
                    end
                    give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error: journal write failed\n")
                end
                set mu_journal_records to push(mu_journal_records, mu_jrec.record)
            end
            set mu_journal_batch to MiniServeState.journal_append_batch(mu_journal_path, mu_journal_records)
            if mu_journal_batch.ok is no then
                for each mu_prior in mu_staged
                    upload_stage_discard(mu_prior.temp)
                end
                give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error: journal write failed\n")
            end
        end
        set mu_commit_index to 0
        set mu_committed to 0
        while mu_commit_index < length(mu_staged)
            set mu_item to mu_staged[mu_commit_index]
            set mu_commit to upload_stage_commit(mu_item.temp, mu_item.path)
            if mu_commit.ok is no then
                set mu_cleanup_index to mu_commit_index
                while mu_cleanup_index < length(mu_staged)
                    upload_stage_discard(mu_staged[mu_cleanup_index].temp)
                    set mu_cleanup_index to mu_cleanup_index + 1
                end
                set mu_rb_index to 0
                set mu_rb_ok to yes
                while mu_rb_index < mu_committed
                    if upload_restore(mu_staged[mu_rb_index].path, mu_staged[mu_rb_index].snapshot) is no then
                        set mu_rb_ok to no
                    end
                    set mu_rb_index to mu_rb_index + 1
                end
                set mu_journal_rb_ok to yes
                if mu_journal_batch.skipped is no then
                    set mu_journal_rb to MiniServeState.journal_remove_appended(mu_journal_path, mu_journal_batch.bytes_before, mu_journal_batch.appended)
                    if mu_journal_rb.ok is no then
                        set mu_journal_rb_ok to no
                    end
                end
                if mu_rb_ok is no or mu_journal_rb_ok is no then
                    give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error: rollback failed\n")
                end
                give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error\n")
            end
            set mu_committed to mu_committed + 1
            set mu_commit_index to mu_commit_index + 1
        end
        set mu_headers to MiniServeHttp.header_add([], "Content-Type", MST_JSON_TYPE)
        set mu_headers to MiniServeHttp.header_add(mu_headers, "Location", upload_location_path(mu_directory.rel))
        give back MiniServeHttp.make_response(201, mu_headers, json.stringify({ok: yes, directory: "/" + mu_directory.rel, files: mu_names}))
    end

    to delete_upload(du_request, du_root, du_options)
        import MiniServeText
        import MiniServeHttp
        set du_origin_denied to upload_origin_denied(du_request, du_options)
        if du_origin_denied is not nothing then
            give back du_origin_denied
        end
        set du_raw to decode_request_path(du_request)
        if path_has_control(du_raw) is yes then
            give back MiniServeHttp.make_response(400, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Bad Request\n")
        end
        if MiniServeText.has_parent_segment(du_raw) is yes then
            give back MiniServeHttp.make_response(403, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Forbidden\n")
        end
        set du_clean to MiniServeText.normalize_path(du_raw)
        set du_show_hidden to no
        if is_record(du_options) then
            if du_options.show_hidden is yes then
                set du_show_hidden to yes
            end
        end
        if du_show_hidden is no and path_has_hidden_segment(du_clean) is yes then
            give back MiniServeHttp.make_response(404, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Not Found\n")
        end
        set du_rel to MiniServeText.slice_safe(du_clean, 1, length(du_clean) - 1)
        if du_rel is "" or ends_with(du_rel, "/") then
            give back MiniServeHttp.make_response(409, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Conflict: path is a directory\n")
        end
        set du_full to to_text(path.join(du_root, du_rel))
        if is_directory(du_full) is yes then
            give back MiniServeHttp.make_response(409, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Conflict: path is a directory\n")
        end
        if static_path_confined(du_root, du_full) is no then
            give back MiniServeHttp.make_response(403, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Forbidden\n")
        end
        if files.exists(du_full) is no then
            give back MiniServeHttp.make_response(404, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Not Found\n")
        end
        set du_snapshot to upload_snapshot(du_full, MSF_MAX_STATIC_BYTES)
        if du_snapshot.ok is no then
            give back MiniServeHttp.make_response(du_snapshot.status, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), MiniServeHttp.reason_phrase(du_snapshot.status) + ": " + du_snapshot.message + "\n")
        end
        try
            files.delete(du_full)
        catch error
            give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error\n")
        end
        set du_journal to upload_journal(du_options, "delete", "/" + du_rel, "")
        if du_journal.ok is no then
            set du_restore to upload_restore(du_full, du_snapshot)
            if du_restore is no then
                give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error: journal write failed; rollback failed\n")
            end
            give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error: journal write failed\n")
        end
        set du_response to MiniServeHttp.empty_response(204)
        if du_journal.skipped is no then
            set du_response.headers to MiniServeHttp.header_add(du_response.headers, "X-Journal", "recorded")
        end
        give back du_response
    end

    to handle_upload(hu_request, hu_root, hu_options)
        import MiniServeText
        import MiniServeHttp
        set hu_enabled to no
        if is_record(hu_options) then
            if hu_options.uploads is yes then
                set hu_enabled to yes
            end
        end
        if hu_enabled is no then
            set hu_headers to MiniServeHttp.header_add([], "Allow", "GET, HEAD")
            set hu_headers to MiniServeHttp.header_add(hu_headers, "Content-Type", MST_TEXT_TYPE)
            give back MiniServeHttp.make_response(405, hu_headers, "Method Not Allowed\n")
        end
        if hu_request.method is "PUT" then
            give back put_upload(hu_request, hu_root, hu_options)
        end
        if hu_request.method is "POST" then
            set hu_content_type to MiniServeHttp.header_get(hu_request.headers, "content-type")
            set hu_is_multipart to no
            if is_multipart_content_type(hu_content_type) is yes then
                set hu_is_multipart to yes
            end
            if hu_is_multipart is yes then
                give back multipart_upload(hu_request, hu_root, hu_options)
            end
            give back post_raw_upload(hu_request, hu_root, hu_options)
        end
        if hu_request.method is "DELETE" then
            give back delete_upload(hu_request, hu_root, hu_options)
        end
        if hu_request.method is "OPTIONS" then
            set hu_headers to MiniServeHttp.header_add([], "Allow", "GET, HEAD, PUT, POST, DELETE, OPTIONS")
            give back MiniServeHttp.make_response(204, hu_headers, "")
        end
        set hu_headers to MiniServeHttp.header_add([], "Allow", "GET, HEAD, PUT, POST, DELETE, OPTIONS")
        set hu_headers to MiniServeHttp.header_add(hu_headers, "Content-Type", MST_TEXT_TYPE)
        give back MiniServeHttp.make_response(405, hu_headers, "Method Not Allowed\n")
    end

    export all
end
