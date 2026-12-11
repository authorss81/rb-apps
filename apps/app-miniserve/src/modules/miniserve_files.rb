import MiniServeText
import MiniServeHttp
module MiniServeFiles
    constant MSF_DEFAULT_INDEX to "index.html"
    constant MSF_MAX_MULTIPART_PARTS to 128
    constant MSF_MAX_LISTING_SIZE_ENTRIES to 128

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
        set fs_text to ""
        try
            set fs_text to files.read(fs_path)
        catch error
            give back -1
        end
        give back MiniServeText.byte_length(fs_text)
    end

    to path_appears_directory_link(pdl_path)
        import MiniServeText
        import MiniServeHttp
        set pdl_text to to_text(pdl_path)
        set pdl_name to path.filename(pdl_text)
        if pdl_name is nothing then
            give back no
        end
        set pdl_parent to path.parent(pdl_text)
        if pdl_parent is nothing then
            give back no
        end
        if files.exists(pdl_text) is no then
            give back no
        end
        set pdl_link_parent to pdl_text + "/.."
        set pdl_link_list to ""
        set pdl_real_list to ""
        try
            set pdl_link_list to join(path.list(pdl_link_parent), "\n")
            set pdl_real_list to join(path.list(to_text(pdl_parent)), "\n")
        catch error
            set pdl_link_list to "?"
            set pdl_real_list to "!"
        end
        if pdl_link_list is pdl_real_list then
            set pdl_probe to pdl_text + "/../" + pdl_name
            if files.exists(pdl_probe) is yes then
                give back no
            end
        end
        give back yes
    end

    to static_path_confined(sc_root, sc_candidate)
        import MiniServeText
        import MiniServeHttp
        set sc_root_text to to_text(sc_root)
        set sc_candidate_text to to_text(sc_candidate)
        set sc_root_resolved to to_text(path.resolve(sc_root_text))
        set sc_candidate_resolved to to_text(path.resolve(sc_candidate_text))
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
        if is_directory(sc_candidate_text) is yes and path_appears_directory_link(sc_candidate_text) is yes then
            give back no
        end
        set sc_rel to ""
        if starts_with(sc_candidate_resolved, sc_prefix) then
            set sc_rel to MiniServeText.slice_safe(sc_candidate_resolved, length(sc_prefix), length(sc_candidate_resolved) - length(sc_prefix))
        end
        if sc_rel is not "" then
            set sc_parts to text.split(sc_rel, "/")
            set sc_current to sc_root_text
            set sc_i to 0
            while sc_i < length(sc_parts) - 1
                set sc_current to to_text(path.join(sc_current, sc_parts[sc_i]))
                if path_appears_directory_link(sc_current) is yes then
                    give back no
                end
                set sc_i to sc_i + 1
            end
        end
        give back yes
    end

    to decode_request_path(dr_request)
        import MiniServeText
        import MiniServeHttp
        set dr_path to "/"
        if is_record(dr_request) then
            if is_text(dr_request.raw_path) then
                set dr_path to dr_request.raw_path
            else if is_text(dr_request.path) then
                set dr_path to MiniServeText.percent_decode(dr_request.path, no)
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
                set le_size_limit to floor(le_options.listing_size_limit)
            end
        end
        if le_size_limit < 0 then
            set le_size_limit to 0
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
        set ss_body to ""
        try
            set ss_body to files.read(ss_resolved.path)
        catch error
            give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error\n")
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

    to upload_target(ut_root, ut_raw_path)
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
        set ut_clean to MiniServeText.normalize_path(ut_raw_path)
        set ut_rel to MiniServeText.slice_safe(ut_clean, 1, length(ut_clean) - 1)
        if ut_rel is "" or ends_with(ut_rel, "/") then
            give back {ok: no, status: 409, path: nothing, rel: ut_rel, message: "upload path needs a file name"}
        end
        set ut_full to to_text(path.join(ut_root, ut_rel))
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

    to upload_directory(ud_root, ud_raw_path)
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
        set ud_clean to MiniServeText.normalize_path(ud_raw_path)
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
        if MiniServeHttp.has_control_char(sf_base) is yes then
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
                    set pd_filename to MiniServeText.percent_decode(MiniServeText.slice_safe(pd_extended, pd_quote + 2, length(pd_extended) - pd_quote - 2), no)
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

    to parse_multipart(pm_body, pm_boundary)
        import MiniServeText
        import MiniServeHttp
        if not is_text(pm_body) or not is_text(pm_boundary) or pm_boundary is "" then
            give back {ok: no, parts: [], message: "invalid multipart body"}
        end
        set pm_delim to "--" + pm_boundary
        set pm_first to find_text_from(pm_body, pm_delim, 0)
        if pm_first is nothing then
            give back {ok: no, parts: [], message: "missing multipart boundary"}
        end
        set pm_parts to []
        set pm_cursor to pm_first + length(pm_delim)
        set pm_done to no
        while pm_done is no
            set pm_next to find_text_from(pm_body, pm_delim, pm_cursor)
            set pm_chunk to ""
            if pm_next is nothing then
                set pm_chunk to MiniServeText.slice_safe(pm_body, pm_cursor, length(pm_body) - pm_cursor)
                set pm_done to yes
            else
                set pm_chunk to MiniServeText.slice_safe(pm_body, pm_cursor, pm_next - pm_cursor)
                set pm_cursor to pm_next + length(pm_delim)
            end
            set pm_chunk to strip_part_edges(pm_chunk)
            if starts_with(pm_chunk, "--") then
                set pm_done to yes
            else
                if length(pm_parts) >= MSF_MAX_MULTIPART_PARTS then
                    give back {ok: no, parts: [], message: "too many multipart parts"}
                end
                set pm_head_end to MiniServeHttp.find_header_end(pm_chunk)
                set pm_headers_text to ""
                set pm_part_body to ""
                if pm_head_end.found is yes then
                    set pm_headers_text to MiniServeText.slice_safe(pm_chunk, 0, pm_head_end.index)
                    set pm_part_body to MiniServeText.slice_safe(pm_chunk, pm_head_end.index + pm_head_end.width, length(pm_chunk) - pm_head_end.index - pm_head_end.width)
                else
                    set pm_part_body to ""
                end
                set pm_part_headers to []
                for each pm_line in MiniServeHttp.split_header_lines(pm_headers_text)
                    if trim(pm_line) is not "" then
                        set pm_header to MiniServeHttp.parse_header_line(pm_line)
                        if pm_header.ok is yes then
                            set pm_part_headers to push(pm_part_headers, pm_header.header)
                        end
                    end
                end
                set pm_disp to parse_disposition(MiniServeHttp.header_get(pm_part_headers, "content-disposition"))
                set pm_type to MiniServeHttp.header_get(pm_part_headers, "content-type")
                if pm_type is nothing then
                    set pm_type to MST_OCTET_TYPE
                end
                set pm_parts to push(pm_parts, {name: pm_disp.name, filename: pm_disp.filename, content_type: pm_type, body: pm_part_body})
            end
        end
        give back {ok: yes, parts: pm_parts, message: ""}
    end

    to boundary_from_content_type(bf_content_type)
        import MiniServeText
        import MiniServeHttp
        if not is_text(bf_content_type) then
            give back nothing
        end
        set bf_lower to lowercase(bf_content_type)
        if starts_with(bf_lower, "multipart/form-data") is no then
            give back nothing
        end
        set bf_pos to text.index_of(bf_lower, "boundary=")
        if bf_pos is nothing then
            give back nothing
        end
        set bf_value to MiniServeText.slice_safe(bf_content_type, bf_pos + 9, length(bf_content_type) - bf_pos - 9)
        set bf_semi to text.index_of(bf_value, ";")
        if bf_semi is not nothing then
            set bf_value to MiniServeText.slice_safe(bf_value, 0, bf_semi)
        end
        set bf_value to trim(bf_value)
        set bf_value to unquote_value(bf_value)
        if bf_value is "" then
            give back nothing
        end
        give back bf_value
    end

    to upload_write_with(uww_path, uww_body, uww_existed, uww_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeState
        set uww_atomic to no
        if is_record(uww_options) then
            if uww_options.atomic_uploads is yes then
                set uww_atomic to yes
            end
        end
        if uww_atomic is yes then
            set uww_saved to MiniServeState.atomic_write(uww_path, uww_body)
            if uww_saved.ok is no then
                give back {ok: no, status: 500, message: uww_saved.message, atomic: yes}
            end
        else
            try
                files.write(uww_path, uww_body)
            catch error of Error uww_problem
                give back {ok: no, status: 500, message: uww_problem.message, atomic: no}
            end
        end
        if uww_existed is yes then
            give back {ok: yes, status: 204, message: "", atomic: uww_atomic}
        end
        give back {ok: yes, status: 201, message: "", atomic: uww_atomic}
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

    to put_upload(pu_request, pu_root, pu_options)
        import MiniServeText
        import MiniServeHttp
        set pu_limit to MSH_DEFAULT_MAX_BODY_BYTES
        if is_record(pu_options) then
            if is_number(pu_options.max_upload) then
                set pu_limit to pu_options.max_upload
            end
        end
        if MiniServeText.byte_length(pu_request.body) > pu_limit then
            give back MiniServeHttp.make_response(413, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Payload Too Large\n")
        end
        set pu_target to upload_target(pu_root, decode_request_path(pu_request))
        if pu_target.ok is no then
            give back MiniServeHttp.make_response(pu_target.status, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), MiniServeHttp.reason_phrase(pu_target.status) + ": " + pu_target.message + "\n")
        end
        set pu_existed to files.exists(pu_target.path)
        set pu_saved to upload_write_with(pu_target.path, pu_request.body, pu_existed, pu_options)
        if pu_saved.ok is no then
            give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error\n")
        end
        set pu_journal to upload_journal(pu_options, "put", "/" + pu_target.rel, pu_request.body)
        if pu_journal.ok is no then
            give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error: journal write failed\n")
        end
        set pu_headers to MiniServeHttp.header_add([], "ETag", "\"" + hash.sha256(pu_request.body) + "\"")
        set pu_headers to MiniServeHttp.header_add(pu_headers, "Location", "/" + pu_target.rel)
        if pu_journal.skipped is no then
            set pu_headers to MiniServeHttp.header_add(pu_headers, "X-Journal", "recorded")
        end
        if pu_saved.status is 201 then
            set pu_body to "Created " + pu_target.rel + "\n"
        else
            set pu_body to ""
        end
        if pu_saved.status is not 204 then
            set pu_headers to MiniServeHttp.header_add(pu_headers, "Content-Type", MST_TEXT_TYPE)
        end
        give back MiniServeHttp.make_response(pu_saved.status, pu_headers, pu_body)
    end

    to post_raw_upload(pr_request, pr_root, pr_options)
        import MiniServeText
        import MiniServeHttp
        set pr_limit to MSH_DEFAULT_MAX_BODY_BYTES
        if is_record(pr_options) then
            if is_number(pr_options.max_upload) then
                set pr_limit to pr_options.max_upload
            end
        end
        if MiniServeText.byte_length(pr_request.body) > pr_limit then
            give back MiniServeHttp.make_response(413, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Payload Too Large\n")
        end
        set pr_target to upload_target(pr_root, decode_request_path(pr_request))
        if pr_target.ok is no then
            give back MiniServeHttp.make_response(pr_target.status, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), MiniServeHttp.reason_phrase(pr_target.status) + ": " + pr_target.message + "\n")
        end
        set pr_saved to upload_write_with(pr_target.path, pr_request.body, files.exists(pr_target.path), pr_options)
        if pr_saved.ok is no then
            give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error\n")
        end
        set pr_journal to upload_journal(pr_options, "post", "/" + pr_target.rel, pr_request.body)
        if pr_journal.ok is no then
            give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error: journal write failed\n")
        end
        set pr_headers to MiniServeHttp.header_add([], "Location", "/" + pr_target.rel)
        if pr_journal.skipped is no then
            set pr_headers to MiniServeHttp.header_add(pr_headers, "X-Journal", "recorded")
        end
        set pr_headers to MiniServeHttp.header_add(pr_headers, "Content-Type", MST_JSON_TYPE)
        give back MiniServeHttp.make_response(201, pr_headers, json.stringify({ok: yes, path: "/" + pr_target.rel, bytes: MiniServeText.byte_length(pr_request.body)}))
    end

    to multipart_upload(mu_request, mu_root, mu_options)
        import MiniServeText
        import MiniServeHttp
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
        set mu_directory to upload_directory(mu_root, decode_request_path(mu_request))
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
        for each mu_item in mu_planned
            set mu_saved to upload_write_with(mu_item.path, mu_item.body, files.exists(mu_item.path), mu_options)
            if mu_saved.ok is no then
                give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error\n")
            end
            set mu_item_path to "/" + mu_item.name
            if mu_directory.rel is not "" then
                set mu_item_path to "/" + mu_directory.rel + "/" + mu_item.name
            end
            set mu_item_journal to upload_journal(mu_options, "multipart", mu_item_path, mu_item.body)
            if mu_item_journal.ok is no then
                give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error: journal write failed\n")
            end
        end
        set mu_headers to MiniServeHttp.header_add([], "Content-Type", MST_JSON_TYPE)
        set mu_headers to MiniServeHttp.header_add(mu_headers, "Location", "/" + mu_directory.rel)
        give back MiniServeHttp.make_response(201, mu_headers, json.stringify({ok: yes, directory: "/" + mu_directory.rel, files: mu_names}))
    end

    to delete_upload(du_request, du_root, du_options)
        import MiniServeText
        import MiniServeHttp
        set du_raw to decode_request_path(du_request)
        if path_has_control(du_raw) is yes then
            give back MiniServeHttp.make_response(400, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Bad Request\n")
        end
        if MiniServeText.has_parent_segment(du_raw) is yes then
            give back MiniServeHttp.make_response(403, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Forbidden\n")
        end
        set du_clean to MiniServeText.normalize_path(du_raw)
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
        try
            files.delete(du_full)
        catch error
            give back MiniServeHttp.make_response(500, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), "Internal Server Error\n")
        end
        set du_journal to upload_journal(du_options, "delete", "/" + du_rel, "")
        if du_journal.ok is no then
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
            if is_text(hu_content_type) then
                if starts_with(lowercase(hu_content_type), "multipart/form-data") then
                    set hu_is_multipart to yes
                end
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
