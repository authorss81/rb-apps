// Vector Canvas hardening tests: persistence, concurrency, recovery, the
// extended CLI, and edge-case handling around the diagram format.

test "parse resolves edge lines that precede their node definitions"
    import VectorCanvas
    set text to "title Forward\nedge a b later\nnode a 0 0 A\nnode b 20 0 B\n"
    set doc to VectorCanvas.parse(text)
    expect length(doc.nodes) to be 2
    expect length(doc.edges) to be 1
    expect doc.edges[0].source to be "a"
    expect doc.edges[0].target to be "b"
    expect doc.edges[0].label to be "later"
end

test "parse still skips incomplete lines but records diagnostics"
    import VectorCanvas
    set report to VectorCanvas.parse_report("title T\nnode broken 1\nedge onlyone\nmystery words\n")
    expect report.recognized to be 1
    expect report.content to be 4
    expect length(report.warnings) to be 3
    expect length(report.doc.nodes) to be 0
    expect length(report.doc.edges) to be 0
end

test "parse tolerates a UTF-8 byte order mark"
    import VectorCanvas
    set text to bytes.text([239, 187, 191]) + "title BOM\nnode a 0 0 A\nedge a a loop\n"
    set doc to VectorCanvas.parse(text)
    expect doc.title to be "BOM"
    expect length(doc.nodes) to be 1
    expect length(doc.edges) to be 1
end

test "labels and node boxes are bounded for very long input"
    import VectorCanvas
    set long to ""
    set i to 0
    while i < 4200
        set long to long + "a"
        set i to i + 1
    end
    set doc to VectorCanvas.new_document("Long")
    set doc to VectorCanvas.add_node(doc, long, 0, 0)
    expect length(doc.nodes[0].label) to be 4096
    expect doc.nodes[0].width to be 4096
end

test "coordinates and resized dimensions are clamped to safe ranges"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Clamp")
    set doc to VectorCanvas.add_node(doc, "A", "999999999", "-999999999")
    expect doc.nodes[0].x to be 1000000
    expect doc.nodes[0].y to be -1000000
    set doc to VectorCanvas.move_node(doc, "n1", "-999999999", "999999999")
    expect doc.nodes[0].x to be -1000000
    expect doc.nodes[0].y to be 1000000
    set doc to VectorCanvas.resize_node(doc, "n1", 99999999, 99999999)
    expect doc.nodes[0].width to be 4096
    expect doc.nodes[0].height to be 4096
end

test "render refuses to allocate an oversized canvas"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Huge")
    set doc to VectorCanvas.add_node(doc, "A", 1000000, 1000000)
    expect VectorCanvas.render_ascii(doc) to be ""
end

test "save_document writes atomically and leaves no temporary siblings"
    import VectorCanvas
    set path to "tests/.vc_atomic.txt"
    set prefix to ".vc_atomic.txt.tmp."
    if files.exists(path) then
        files.delete(path)
    end
    set names_before to path.list("tests")
    for each name_before in names_before
        if starts_with(name_before, prefix) then
            files.delete("tests/" + name_before)
        end
    end
    set doc to VectorCanvas.new_document("Atomic")
    set doc to VectorCanvas.add_node(doc, "First", 0, 0)
    set saved to VectorCanvas.save_document(path, doc)
    expect saved.ok to be yes
    set replacement to VectorCanvas.new_document("Atomic")
    set replacement to VectorCanvas.add_node(replacement, "Second", 3, 4)
    set saved to VectorCanvas.save_document(path, replacement)
    expect saved.ok to be yes
    set loaded to VectorCanvas.load_document(path)
    expect loaded.ok to be yes
    expect loaded.doc.nodes[0].label to be "Second"
    set leftovers to 0
    set names_after to path.list("tests")
    for each name_after in names_after
        if starts_with(name_after, prefix) then
            set leftovers to leftovers + 1
        end
    end
    expect leftovers to be 0
    files.delete(path)
end

test "save_document rejects blank directory and special-device paths"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Safe")
    expect VectorCanvas.save_document("", doc).ok to be no
    set directory to VectorCanvas.save_document("tests", doc)
    expect directory.ok to be no
    expect contains(directory.error, "directory") to be yes
    expect files.exists("/dev/null") to be yes
    set device to VectorCanvas.save_document("/dev/null", doc)
    expect device.ok to be no
    expect contains(device.error, "regular file") to be yes
end

test "load_document rejects directories and special devices"
    import VectorCanvas
    set directory to VectorCanvas.load_document("tests")
    expect directory.ok to be no
    expect directory.kind to be "io"
    expect contains(directory.error, "directory") to be yes
    expect files.exists("/dev/null") to be yes
    set device to VectorCanvas.load_document("/dev/null")
    expect device.ok to be no
    expect contains(device.error, "regular file") to be yes
    expect VectorCanvas.load_document("tests/.vc_missing_diagram.txt").error to be "No such file: tests/.vc_missing_diagram.txt"
end

test "load_document treats a non-empty unknown file as corrupt"
    import VectorCanvas
    set path to "tests/.vc_corrupt_probe.txt"
    files.write(path, "this is not a diagram\n")
    set loaded to VectorCanvas.load_document(path)
    expect loaded.ok to be no
    expect loaded.kind to be "parse"
    expect contains(loaded.error, "no valid title, node, or edge lines") to be yes
    files.delete(path)
end

test "empty and comment-only files are rejected as blank documents"
    import VectorCanvas
    set path to "tests/.vc_empty.txt"
    files.write(path, "")
    set empty to VectorCanvas.load_document(path)
    expect empty.ok to be no
    expect empty.kind to be "parse"
    expect contains(empty.error, "no valid title, node, or edge lines") to be yes
    files.write(path, "# only comments\n\n   \n")
    set comments to VectorCanvas.load_document(path)
    expect comments.ok to be no
    expect comments.kind to be "parse"
    files.write(path, bytes.text([239, 187, 191]))
    set bom_only to VectorCanvas.load_document(path)
    expect bom_only.ok to be no
    expect bom_only.kind to be "parse"
    files.delete(path)
end

test "backup copies a diagram and restore brings the copy back"
    import VectorCanvas
    set path to "tests/.vc_backup.txt"
    set first to VectorCanvas.new_document("Backup")
    set first to VectorCanvas.add_node(first, "Original", 0, 0)
    VectorCanvas.save_document(path, first)
    set backed to VectorCanvas.backup_document(path)
    expect backed.ok to be yes
    expect backed.path to be path + ".bak"
    expect files.exists(backed.path) to be yes
    set second to VectorCanvas.new_document("Backup")
    set second to VectorCanvas.add_node(second, "Later", 10, 0)
    VectorCanvas.save_document(path, second)
    set restored to VectorCanvas.run(["restore", path])
    expect restored.ok to be yes
    expect contains(restored.output, "Restored") to be yes
    set loaded to VectorCanvas.load_document(path)
    expect loaded.doc.nodes[0].label to be "Original"
    files.delete(path)
    files.delete(path + ".bak")
end

test "backup_document is a no-op when the file is missing"
    import VectorCanvas
    set backed to VectorCanvas.backup_document("tests/.vc_no_backup.txt")
    expect backed.ok to be yes
    expect backed.path to be ""
end

test "quarantine_document moves corrupt files to unique names"
    import VectorCanvas
    set path to "tests/.vc_quarantine.txt"
    files.write(path, "broken\n")
    set first to VectorCanvas.quarantine_document(path)
    expect first is not "" to be yes
    expect files.exists(first) to be yes
    expect files.exists(path) to be no
    files.write(path, "broken again\n")
    set second to VectorCanvas.quarantine_document(path)
    expect second is not "" to be yes
    expect second is not first to be yes
    files.delete(first)
    files.delete(second)
end

test "load_or_recover_document quarantines and recreates an unrecoverable file"
    import VectorCanvas
    set path to "tests/.vc_recover_fresh.txt"
    files.write(path, "garbage\n")
    set recovered to VectorCanvas.load_or_recover_document(path)
    expect recovered.ok to be yes
    expect recovered.recovered to be yes
    expect recovered.source to be "quarantine"
    expect recovered.quarantine is not "" to be yes
    expect files.exists(recovered.quarantine) to be yes
    expect files.exists(path) to be yes
    expect length(recovered.doc.nodes) to be 0
    set reloaded to VectorCanvas.load_document(path)
    expect reloaded.ok to be yes
    files.delete(path)
    files.delete(recovered.quarantine)
end

test "load_or_recover_document restores a valid backup"
    import VectorCanvas
    set path to "tests/.vc_recover_backup.txt"
    set doc to VectorCanvas.new_document("Recover")
    set doc to VectorCanvas.add_node(doc, "Saved", 0, 0)
    VectorCanvas.save_document(path, doc)
    VectorCanvas.backup_document(path)
    files.write(path, "now corrupt\n")
    set recovered to VectorCanvas.load_or_recover_document(path)
    expect recovered.ok to be yes
    expect recovered.recovered to be yes
    expect recovered.source to be "backup"
    expect recovered.doc.nodes[0].label to be "Saved"
    set reloaded to VectorCanvas.load_document(path)
    expect reloaded.doc.nodes[0].label to be "Saved"
    files.delete(path)
    files.delete(path + ".bak")
    files.delete(recovered.quarantine)
end

test "load_or_recover_document keeps a valid diagram unchanged"
    import VectorCanvas
    set path to "tests/.vc_recover_valid.txt"
    set doc to VectorCanvas.new_document("Valid")
    set doc to VectorCanvas.add_node(doc, "Keep", 0, 0)
    VectorCanvas.save_document(path, doc)
    set recovered to VectorCanvas.load_or_recover_document(path)
    expect recovered.ok to be yes
    expect recovered.recovered to be no
    expect recovered.source to be "primary"
    expect recovered.doc.nodes[0].label to be "Keep"
    files.delete(path)
end

test "load_or_recover_document refuses a directory"
    import VectorCanvas
    set recovered to VectorCanvas.load_or_recover_document("tests")
    expect recovered.ok to be no
    expect recovered.recovered to be no
    expect recovered.quarantine to be ""
end

test "run auto-recovers a corrupt diagram before mutating it"
    import VectorCanvas
    set path to "tests/.vc_auto_recover.txt"
    set prefix to ".vc_auto_recover.txt.corrupt."
    files.write(path, "not a diagram at all\n")
    set added to VectorCanvas.run(["add", path, "Healed", "0", "0"])
    expect added.ok to be yes
    expect (length(added.warnings) > 0) to be yes
    expect contains(added.warnings[0], "Recovered from a corrupt diagram") to be yes
    set loaded to VectorCanvas.load_document(path)
    expect loaded.ok to be yes
    expect loaded.doc.nodes[0].label to be "Healed"
    files.delete(path)
    set names to path.list("tests")
    for each name in names
        if starts_with(name, prefix) then
            files.delete("tests/" + name)
        end
    end
end

test "run exposes version and an end-of-options marker"
    import VectorCanvas
    expect contains(VectorCanvas.run(["version"]).output, "vector_canvas") to be yes
    expect VectorCanvas.run(["version"]).output to be "vector_canvas 0.2.0"
    expect VectorCanvas.run(["--version"]).output to be "vector_canvas 0.2.0"
    expect VectorCanvas.run(["-V"]).output to be "vector_canvas 0.2.0"
    expect VectorCanvas.run(["--", "version"]).output to be "vector_canvas 0.2.0"
end

test "run title duplicate validate and stats commands work"
    import VectorCanvas
    set path to "tests/.vc_cli_extra.txt"
    VectorCanvas.run(["init", path, "Original"])
    VectorCanvas.run(["add", path, "First", "0", "0"])
    set titled to VectorCanvas.run(["title", path, "Renamed Flow"])
    expect titled.ok to be yes
    expect contains(titled.output, "Renamed Flow") to be yes
    set duplicated to VectorCanvas.run(["duplicate", path, "n1", "20", "0", "Copy"])
    expect duplicated.ok to be yes
    expect contains(duplicated.output, "n2") to be yes
    set loaded to VectorCanvas.load_document(path)
    expect loaded.doc.title to be "Renamed Flow"
    expect length(loaded.doc.nodes) to be 2
    expect loaded.doc.nodes[1].label to be "Copy"
    set validation to VectorCanvas.run(["validate", path])
    expect validation.ok to be yes
    expect contains(validation.output, "Valid diagram") to be yes
    set stats to VectorCanvas.run(["stats", path])
    expect stats.ok to be yes
    expect contains(stats.output, "nodes: 2") to be yes
    expect contains(stats.output, "edges: 0") to be yes
    expect contains(stats.output, "canvas:") to be yes
    files.delete(path)
    if files.exists(path + ".lock") then
        files.delete(path + ".lock")
    end
end

test "validate_document reports empty labels and dangling edges"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Issues")
    set doc to VectorCanvas.add_node(doc, "", 0, 0)
    set doc.edges to [{id: "e9", source: "ghost", target: "n1", label: ""}]
    set issues to VectorCanvas.validate_document(doc)
    expect (length(issues) > 1) to be yes
    set joined to text.join(issues, " | ")
    expect contains(joined, "empty label") to be yes
    expect contains(joined, "unknown source") to be yes
end

test "stats_document counts self loops"
    import VectorCanvas
    set doc to VectorCanvas.new_document("Loops")
    set doc to VectorCanvas.add_node(doc, "Spin", 0, 0)
    set doc to VectorCanvas.connect(doc, "n1", "n1", "again")
    set stats to VectorCanvas.stats_document(doc)
    expect contains(stats, "nodes: 1") to be yes
    expect contains(stats, "edges: 1") to be yes
    expect contains(stats, "self-loops: 1") to be yes
end

test "run backup and recover commands report their work"
    import VectorCanvas
    set path to "tests/.vc_cli_backup.txt"
    try
        VectorCanvas.run(["init", path, "Backup Flow"])
        VectorCanvas.run(["add", path, "A", "0", "0"])
        set backed to VectorCanvas.run(["backup", path])
        expect backed.ok to be yes
        expect contains(backed.output, ".bak") to be yes
        expect files.exists(path + ".lock") to be no
        set intact to VectorCanvas.run(["recover", path])
        expect intact.ok to be yes
        expect contains(intact.output, "intact") to be yes
        files.write(path, "deeply corrupt\n")
        set recovered to VectorCanvas.run(["recover", path])
        expect recovered.ok to be yes
        expect contains(recovered.output, "Recovered") to be yes
        expect files.exists(path) to be yes
    finally
        if files.exists(path) then
            files.delete(path)
        end
        if files.exists(path + ".bak") then
            files.delete(path + ".bak")
        end
        if files.exists(path + ".lock") then
            files.delete(path + ".lock")
        end
        set names to path.list("tests")
        for each name in names
            if starts_with(name, ".vc_cli_backup.txt.corrupt.") or starts_with(name, ".vc_cli_backup.txt.tmp.") then
                files.delete("tests/" + name)
            end
        end
    end
end

test "run reports usage errors for the extended commands"
    import VectorCanvas
    expect VectorCanvas.run(["title"]).error to be "title needs <file> <new title>."
    expect VectorCanvas.run(["duplicate"]).error to be "duplicate needs <file> <id> <x> <y> [label]."
    expect VectorCanvas.run(["validate"]).error to be "validate needs a file path."
    expect VectorCanvas.run(["stats"]).error to be "stats needs a file path."
    expect VectorCanvas.run(["backup"]).error to be "backup needs a file path."
    expect VectorCanvas.run(["restore"]).error to be "restore needs a file path."
    expect VectorCanvas.run(["recover"]).error to be "recover needs a file path."
    expect contains(VectorCanvas.run(["restore", "tests/.vc_no_such_backup.txt"]).error, "No backup found") to be yes
end

test "run cleans up its cooperative lock after success and failure"
    import VectorCanvas
    set path to "tests/.vc_lock_clean.txt"
    VectorCanvas.run(["init", path, "Lock"])
    expect files.exists(path + ".lock") to be no
    set failed to VectorCanvas.run(["move", path, "nope", "1", "1"])
    expect failed.ok to be no
    expect files.exists(path + ".lock") to be no
    files.delete(path)
end

test "acquire_lock blocks a live owner and release removes it"
    import VectorCanvas
    set path to "tests/.vc_lock_live.lock"
    if files.exists(path) then
        files.delete(path)
    end
    set pid to VectorCanvas.current_pid()
    set acquired to VectorCanvas.acquire_lock(path, pid, "one", "/proc")
    expect acquired.ok to be yes
    expect files.exists(path) to be yes
    set blocked to VectorCanvas.acquire_lock(path, pid + 1, "two", "/proc")
    expect blocked.ok to be no
    if pid > 0 then
        expect contains(blocked.message, "already using") to be yes
    else
        expect contains(blocked.message, "unknown process") to be yes
    end
    set released to VectorCanvas.release_lock(path, pid)
    expect released.ok to be yes
    expect files.exists(path) to be no
end

test "stale and corrupt locks are reclaimed safely"
    import VectorCanvas
    set path to "tests/.vc_lock_stale.lock"
    files.write(path, json.stringify({pid: 999999, session: "dead", epoch: time.now().seconds, app: "vector_canvas", version: "0.2.0"}))
    set pid to VectorCanvas.current_pid()
    set acquired to VectorCanvas.acquire_lock(path, pid, "new", "/proc")
    expect acquired.ok to be yes
    expect acquired.stale to be yes
    VectorCanvas.release_lock(path, pid)
    files.write(path, "not json at all")
    set corrupt to VectorCanvas.acquire_lock(path, pid, "new", "/proc")
    expect corrupt.ok to be yes
    expect corrupt.stale to be yes
    VectorCanvas.release_lock(path, pid)
end

test "release_lock refuses to remove another owner's lock"
    import VectorCanvas
    set path to "tests/.vc_lock_owner.lock"
    set pid to VectorCanvas.current_pid()
    files.write(path, json.stringify({pid: pid + 1, session: "other", epoch: time.now().seconds, app: "vector_canvas", version: "0.2.0", proc_start: "99", nonce: VectorCanvas.vc_secure_token()}))
    set released to VectorCanvas.release_lock(path, pid)
    expect released.ok to be no
    expect contains(released.message, "owned by pid") to be yes
    expect files.exists(path) to be yes
    files.delete(path)
end

test "live lock holder blocks reclaim while PID reuse and forged start tokens are stale"
    import VectorCanvas
    set path to "tests/.vc_lock_foreign.txt"
    set lock_path to path + ".lock"
    set pid to VectorCanvas.current_pid()
    expect (pid > 0) to be yes
    for each name in path.list("tests")
        if starts_with(name, ".vc_lock_foreign.txt") then
            files.delete("tests/" + name)
        end
    end
    try
        files.write(path, "title Foreign\n")
        // Hold a real live writer's lock and an open descriptor to the lock
        // file while an independent CLI mutation attempts to reclaim it.
        set held to VectorCanvas.acquire_lock(lock_path, pid, "live-holder", "/proc")
        expect held.ok to be yes
        set held_nonce to held.owner.nonce
        set holder_fd to files.open_lines(lock_path)
        expect VectorCanvas.vc_reclaim_stale_lock(lock_path, "/proc") to be no
        expect VectorCanvas.lock_stale(lock_path, "/proc") to be no
        set blocked to VectorCanvas.run(["add", path, "Blocked", "0", "0"])
        expect blocked.ok to be no
        expect contains(blocked.error, "already using") to be yes
        expect files.exists(lock_path) to be yes
        set still to VectorCanvas.read_lock(lock_path)
        expect still.ok to be yes
        expect still.owner.session to be "live-holder"
        expect still.owner.nonce to be held_nonce
        files.close(holder_fd)
        expect VectorCanvas.release_lock(lock_path, pid, "live-holder").ok to be yes
        expect files.exists(lock_path) to be no

        // PID reuse: a live PID with a recorded start token from an earlier
        // process instance (different from /proc/<pid>/stat) is stale.
        set real_start to VectorCanvas.vc_proc_start_token(pid, "/proc")
        expect real_start is not "" to be yes
        set reused_start to to_text(VectorCanvas.to_int_or(real_start, 0) + 1)
        files.write(lock_path, json.stringify({pid: pid, session: "reused", epoch: time.now().seconds, app: "vector_canvas", version: "0.2.0", proc_start: reused_start, nonce: VectorCanvas.vc_secure_token(), document: path}))
        expect VectorCanvas.lock_stale(lock_path, "/proc") to be yes
        expect VectorCanvas.vc_reclaim_stale_lock(lock_path, "/proc") to be yes
        expect files.exists(lock_path) to be no

        // Forged proc_start: a token copied from another live process (or not
        // matching this PID's stat) cannot pin the lock to the live PID.
        set parent_pid to 0
        try
            set status to files.read("/proc/self/status")
            for each line in text.split(status, "\n")
                if starts_with(line, "PPid:") then
                    set words to VectorCanvas.split_ws(line)
                    if length(words) > 1 then
                        set parent_pid to VectorCanvas.to_int_or(words[1], 0)
                    end
                end
            end
        catch status_error
            set parent_pid to 0
        end
        set forged_start to reused_start
        if parent_pid > 0 then
            set parent_start to VectorCanvas.vc_proc_start_token(parent_pid, "/proc")
            if parent_start is not "" and parent_start is not real_start then
                set forged_start to parent_start
            end
        end
        files.write(lock_path, json.stringify({pid: pid, session: "forged", epoch: time.now().seconds, app: "vector_canvas", version: "0.2.0", proc_start: forged_start, nonce: VectorCanvas.vc_secure_token(), document: path}))
        expect VectorCanvas.lock_stale(lock_path, "/proc") to be yes
        set reclaimed to VectorCanvas.run(["add", path, "Reclaimed", "0", "0"])
        expect reclaimed.ok to be yes
        expect files.exists(lock_path) to be no
        expect VectorCanvas.load_document(path).doc.nodes[0].label to be "Reclaimed"
    finally
        for each name in path.list("tests")
            if starts_with(name, ".vc_lock_foreign.txt") then
                files.delete("tests/" + name)
            end
        end
    end
end

test "empty and repeated-space labels survive serialize parse and save"
    import VectorCanvas
    set path to "tests/.vc_label_roundtrip.txt"
    set doc to VectorCanvas.new_document("Title  With  Spaces")
    set doc to VectorCanvas.add_node_id(doc, "empty", "", 0, 0)
    set doc to VectorCanvas.add_node_id(doc, "spaced", "A  B   C", 20, 0)
    set doc to VectorCanvas.connect(doc, "empty", "spaced", "two  spaces")
    set serialized to VectorCanvas.serialize(doc)
    expect contains(serialized, "node empty 0 0 \\e") to be yes
    set report to VectorCanvas.parse_report(serialized)
    expect report.warnings to be []
    expect report.doc.title is "Title  With  Spaces" to be yes
    expect length(report.doc.nodes) to be 2
    expect report.doc.nodes[0].label is "" to be yes
    expect report.doc.nodes[1].label is "A  B   C" to be yes
    expect report.doc.nodes[1].width to be VectorCanvas.node_width_for("A  B   C")
    expect report.doc.edges[0].label is "two  spaces" to be yes
    expect VectorCanvas.serialize(report.doc) is serialized to be yes
    expect VectorCanvas.document_digest(report.doc) is VectorCanvas.document_digest(doc) to be yes
    try
        expect VectorCanvas.save_document(path, doc).ok to be yes
        set loaded to VectorCanvas.load_document(path)
        expect loaded.ok to be yes
        expect loaded.doc.nodes[0].label is "" to be yes
        expect loaded.doc.nodes[1].label is "A  B   C" to be yes
        expect loaded.doc.edges[0].label is "two  spaces" to be yes
        expect VectorCanvas.document_digest(loaded.doc) is VectorCanvas.document_digest(doc) to be yes
    finally
        if files.exists(path) then
            files.delete(path)
        end
    end
end

test "duplicate edge ids are renumbered without quadratic membership scans"
    import VectorCanvas
    set edges to []
    set i to 0
    while i < 64
        set edges to push(edges, {id: "e1", source: "a", target: "b", label: "copy " + to_text(i)})
        set i to i + 1
    end
    set raw to {title: "DupEdges", nodes: [{id: "a", label: "A", x: 0, y: 0, width: 7, height: 3}, {id: "b", label: "B", x: 20, y: 0, width: 7, height: 3}], edges: edges, next_node: 3, next_edge: 2}
    set normalized to VectorCanvas.vc_as_document(raw)
    expect length(normalized.edges) to be 64
    set seen to []
    for each edge in normalized.edges
        expect VectorCanvas.is_valid_id_text(edge.id) to be yes
        expect contains(seen, edge.id) to be no
        set seen to push(seen, edge.id)
    end
    expect normalized.edges[0].id is "e1" to be yes
    set serialized to VectorCanvas.serialize(normalized)
    set parsed to VectorCanvas.parse(serialized)
    expect length(parsed.edges) to be 64
    expect parsed.edges[63].label to be "copy 63"
end
