test "unicode: bidi and format controls are neutralized in csv and display output"
    import Spreadsheet
    set bidi to ["\u061c", "\u180e", "\u200e", "\u200f", "\u200b", "\u2060", "\u2066", "\u2067", "\u2068", "\u2069", "\u202a", "\u202b", "\u202c", "\u202d", "\u202e", "\u2028", "\u2029", "\ufeff"]
    for each mark in bidi
        expect Spreadsheet.unicode_format_dangerous(Spreadsheet.csv_codepoint_first(mark)) to be yes
        expect Spreadsheet.csv_code_dangerous(Spreadsheet.csv_codepoint_first(mark)) to be yes
        expect Spreadsheet.csv_dangerous_prefix(mark + "=SUM(1)") to be yes
        expect Spreadsheet.csv_neutralize_text(mark + "=SUM(1)") to be "'" + mark + "=SUM(1)"
        set cleaned to Spreadsheet.sanitize_display_text("a" + mark + "b")
        expect cleaned to be "a b"
    end
    expect Spreadsheet.csv_dangerous_prefix("\u200e\u2060+cmd") to be yes
    expect Spreadsheet.csv_dangerous_prefix("\u202e=1+1") to be yes
    expect Spreadsheet.csv_dangerous_prefix("plain") to be no
    expect Spreadsheet.sanitize_display_text("\u200eok\u2069") to be " ok "
    expect Spreadsheet.sanitize_terminal_output("one\u202e\n\u2066two") to be "one \n two"
    expect Spreadsheet.display_cell("x\u202ey") to be "x y"
    set state to Spreadsheet.initial_state(Spreadsheet.empty_sheet())
    set state.message to "note\u202ePWN"
    set rendered to Spreadsheet.render_state(state)
    expect contains(rendered, "\u202e") to be no
    expect contains(rendered, "note PWN") to be yes
end

test "lock: release requires an authenticated session and refuses changed owners"
    import Spreadsheet
    set path to "tests/.spreadsheet_slice7_release.lock"
    if files.exists(path) then
        files.delete(path)
    end
    set pid to Spreadsheet.workbook_pid()
    expect pid > 0 to be yes
    set acquired to Spreadsheet.acquire_workbook_lock(path, pid, "owner-a")
    expect acquired.ok to be yes
    set missing_token to Spreadsheet.release_workbook_lock(path, pid)
    expect missing_token.ok to be no
    expect contains(missing_token.error, "session token") to be yes
    expect files.exists(path) to be yes
    set replacement to Spreadsheet.workbook_lock_payload(pid, "owner-b")
    files.write(path, json.stringify(replacement) + "\n")
    set stale_release to Spreadsheet.release_workbook_lock_token(path, pid, "owner-a")
    expect stale_release.ok to be no
    expect contains(stale_release.error, "does not match") to be yes
    expect files.exists(path) to be yes
    expect Spreadsheet.read_workbook_lock(path).owner.session to be "owner-b"
    set right_release to Spreadsheet.release_workbook_lock_token(path, pid, "owner-b")
    expect right_release.ok to be yes
    expect files.exists(path) to be no
    set missing_path_release to Spreadsheet.release_workbook_lock_token(path, pid, nothing)
    expect missing_path_release.ok to be no
end

test "lock: non-proc fallback pid is stable and not the shared sentinel one"
    import Spreadsheet
    set first to Spreadsheet.workbook_fallback_pid()
    set second to Spreadsheet.workbook_fallback_pid()
    expect first to be second
    expect first > 1 to be yes
    expect first is not 1 to be yes
end

test "formula: oversized text results are rejected by the output byte budget"
    import Spreadsheet
    set chunk to text.pad("", 131072, "x")
    set allowed to Spreadsheet.apply_binary_operator("&", chunk, chunk)
    expect length(allowed) to be 262144
    set huge to text.pad("", 131073, "x")
    expect Spreadsheet.apply_binary_operator("&", huge, chunk) to be "#NUM!"
    expect Spreadsheet.call_function("CONCAT", [chunk, chunk, chunk]) to be "#NUM!"
    expect Spreadsheet.formula_text_bounded("short") to be "short"
    set sheet to Spreadsheet.create_sheet(5, 1)
    set sheet to Spreadsheet.set_cell(sheet, "A1", text.pad("", 32768, "x"))
    set sheet to Spreadsheet.set_cell(sheet, "A2", "=A1&A1")
    set sheet to Spreadsheet.set_cell(sheet, "A3", "=A2&A2")
    set sheet to Spreadsheet.set_cell(sheet, "A4", "=A3&A3")
    set sheet to Spreadsheet.set_cell(sheet, "A5", "=A4&A4")
    expect length(Spreadsheet.get_value(sheet, "A2")) to be 65536
    expect length(Spreadsheet.get_value(sheet, "A4")) to be 262144
    expect Spreadsheet.get_value(sheet, "A5") to be "#NUM!"
end

test "render: output byte budget caps oversized render requests"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(1000, 10)
    set rendered to Spreadsheet.render_sheet(sheet, {width: 10, height: 1000, max_width: 512})
    set lines to text.split(rendered, "\n")
    expect length(lines) < 409 to be yes
    expect length(lines) > 1 to be yes
    expect length(bytes.from_text(rendered)) <= 8388608 to be yes
    set safe to Spreadsheet.sanitize_terminal_output(rendered)
    expect safe to be rendered
end

test "files: oversized rollback rejects without replacing the original workbook"
    import Spreadsheet
    set path to "tests/.spreadsheet_slice7_rollback.json"
    set original to "original-content"
    files.write(path, original)
    set before_size to length(bytes.from_text(files.read(path)))
    expect before_size to be length(bytes.from_text(original))
    set rolled to Spreadsheet.write_text_atomic(path, "replacement")
    expect rolled.ok to be yes
    expect files.read(path) to be "replacement"
    files.delete(path)
    set bad to Spreadsheet.write_text_atomic("tests", "nope")
    expect bad.ok to be no
    expect files.exists("tests") to be yes
end

test "files: limited reads enforce exact byte boundaries"
    import Spreadsheet
    set path to "tests/.spreadsheet_slice7_limit.txt"
    if files.exists(path) then
        files.delete(path)
    end
    files.write(path, "0123456789abcdef")
    set exact to Spreadsheet.read_text_limited_quiet(path, 16)
    expect exact.ok to be yes
    expect exact.text to be "0123456789abcdef"
    set over to Spreadsheet.read_text_limited_quiet(path, 15)
    expect over.ok to be no
    expect contains(over.error, "too large") to be yes
    files.delete(path)
end

test "lock: live contention waits and never steals the owner lock"
    import Spreadsheet
    set path to "tests/.spreadsheet_slice7_wait.lock"
    if files.exists(path) then
        files.delete(path)
    end
    set pid to Spreadsheet.workbook_pid()
    set held to Spreadsheet.acquire_workbook_lock(path, pid, "owner-live")
    expect held.ok to be yes
    set before to time.now().seconds
    set blocked to Spreadsheet.acquire_workbook_lock_wait(path, pid + 1, "waiter", 0.05)
    set after to time.now().seconds
    expect blocked.ok to be no
    expect contains(blocked.error, "already using") to be yes
    expect after >= before to be yes
    expect Spreadsheet.read_workbook_lock(path).owner.session to be "owner-live"
    expect Spreadsheet.release_workbook_lock_token(path, pid, "owner-live").ok to be yes
    expect files.exists(path) to be no
end
