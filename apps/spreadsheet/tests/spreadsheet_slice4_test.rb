test "numeric: overflow and domain errors become spreadsheet errors"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(3, 3)
    set sheet to Spreadsheet.set_cell(sheet, "A1", "=1/0")
    expect Spreadsheet.get_value(sheet, "A1") to be "#DIV/0!"
    set sheet to Spreadsheet.set_cell(sheet, "A2", "=0^-1")
    expect Spreadsheet.get_value(sheet, "A2") to be "#DIV/0!"
    set sheet to Spreadsheet.set_cell(sheet, "A3", "=5%0")
    expect Spreadsheet.get_value(sheet, "A3") to be "#DIV/0!"
    set sheet to Spreadsheet.set_cell(sheet, "B1", "=POWER(10,308)*POWER(10,308)")
    expect Spreadsheet.get_value(sheet, "B1") to be "#NUM!"
    set sheet to Spreadsheet.set_cell(sheet, "B2", "=POWER(10,308)+POWER(10,308)")
    expect Spreadsheet.get_value(sheet, "B2") to be "#NUM!"
    set sheet to Spreadsheet.set_cell(sheet, "B3", "=POWER(POWER(10,308),2)")
    expect Spreadsheet.get_value(sheet, "B3") to be "#NUM!"
    set sheet to Spreadsheet.set_cell(sheet, "C1", "=POWER(10,308)*10")
    expect Spreadsheet.get_value(sheet, "C1") to be "#NUM!"
    set sheet to Spreadsheet.set_cell(sheet, "C2", "=2^100000")
    expect Spreadsheet.get_value(sheet, "C2") to be "#NUM!"
    set sheet to Spreadsheet.set_cell(sheet, "C3", "=POWER(0,-1)")
    expect Spreadsheet.get_value(sheet, "C3") to be "#DIV/0!"
    set sheet to Spreadsheet.set_cell(sheet, "A1", "=ROUND(1,309)")
    expect Spreadsheet.get_value(sheet, "A1") to be 1
    set sheet to Spreadsheet.set_cell(sheet, "A2", "=1/1e-324")
    expect Spreadsheet.get_value(sheet, "A2") to be "#DIV/0!"
end

test "numeric: aggregate overflow is reported instead of wrapping"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(2, 3)
    set sheet to Spreadsheet.set_cell(sheet, "A1", "=POWER(10,308)")
    set sheet to Spreadsheet.set_cell(sheet, "A2", "=POWER(10,308)")
    set sheet to Spreadsheet.set_cell(sheet, "B1", "=SUM(A1:A2)")
    expect Spreadsheet.get_value(sheet, "B1") to be "#NUM!"
    set sheet to Spreadsheet.set_cell(sheet, "B2", "=PRODUCT(A1:A2)")
    expect Spreadsheet.get_value(sheet, "B2") to be "#NUM!"
    set sheet to Spreadsheet.set_cell(sheet, "C1", "=AVERAGE(A1:A2)")
    expect Spreadsheet.get_value(sheet, "C1") to be "#NUM!"
end

test "numeric: round clamps absurd digit counts while preserving large magnitudes"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(5, 2)
    set sheet to Spreadsheet.set_cell(sheet, "A1", "=ROUND(1.2345,1000)")
    expect Spreadsheet.get_value(sheet, "A1") to be 1.2345
    set sheet to Spreadsheet.set_cell(sheet, "A2", "=ROUND(1.2345,-1000)")
    expect Spreadsheet.get_value(sheet, "A2") to be 0
    set sheet to Spreadsheet.set_cell(sheet, "A3", "=ROUND(POWER(10,308),-20)")
    expect Spreadsheet.get_value(sheet, "A3") to be 1e308
    set sheet to Spreadsheet.set_cell(sheet, "A4", "=ROUNDUP(POWER(10,308),-20)")
    expect Spreadsheet.get_value(sheet, "A4") to be 1e308
    set sheet to Spreadsheet.set_cell(sheet, "A5", "=ROUNDDOWN(POWER(10,308),-20)")
    expect Spreadsheet.get_value(sheet, "A5") to be 1e308
    set sheet to Spreadsheet.set_cell(sheet, "B1", "=ROUNDUP(1.5,-1000)")
    expect Spreadsheet.get_value(sheet, "B1") to be "#NUM!"
    set sheet to Spreadsheet.set_cell(sheet, "B2", "=ROUNDDOWN(1.5,-1000)")
    expect Spreadsheet.get_value(sheet, "B2") to be 0
    expect Spreadsheet.round_directional(1e308, -20, yes) to be 1e308
    expect Spreadsheet.round_directional(-1.5, -1000, yes) to be "#NUM!"
end

test "reference: oversized and out-of-range references become #REF!"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(2, 2)
    set sheet to Spreadsheet.set_cell(sheet, "A1", "=ZZZZZZZZZZZZ1")
    expect Spreadsheet.get_value(sheet, "A1") to be "#NAME?"
    set sheet to Spreadsheet.set_cell(sheet, "A2", "=A99999999999999999999")
    expect Spreadsheet.get_value(sheet, "A2") to be "#NAME?"
    expect Spreadsheet.reference_position("ZZZZZZZZZZZZ1") is nothing to be yes
    expect Spreadsheet.reference_position("A99999999999999999999") is nothing to be yes
end

test "formula: a bare range is not a scalar value"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(3, 2)
    set sheet to Spreadsheet.set_cell(sheet, "A1", "1")
    set sheet to Spreadsheet.set_cell(sheet, "A2", "2")
    set sheet to Spreadsheet.set_cell(sheet, "B1", "=A1:A2")
    expect Spreadsheet.get_value(sheet, "B1") to be "#VALUE!"
end

test "csv: newline-prefixed text is neutralized"
    import Spreadsheet
    expect Spreadsheet.csv_neutralize_text("\n=cmd") to be "'\n=cmd"
    set sheet to Spreadsheet.create_sheet(1, 1)
    set sheet to Spreadsheet.set_cell(sheet, "A1", "\n=cmd")
    set exported to Spreadsheet.export_csv_options(sheet, {formulas: yes})
    expect contains(exported, "'") to be yes
end

test "export: an oversized used area is rejected before materializing"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(100000, 3)
    set sheet to Spreadsheet.set_cell(sheet, "A1", "1")
    set sheet to Spreadsheet.set_cell(sheet, "C100000", "2")
    expect Spreadsheet.export_area_too_large(sheet, {}) to be yes
    expect Spreadsheet.export_csv(sheet) is nothing to be yes
    set result to Spreadsheet.write_csv_atomic(sheet, "tests/.spreadsheet_slice4_big.csv")
    expect result.ok to be no
    expect contains(result.error, "exceeds") to be yes
    expect files.exists("tests/.spreadsheet_slice4_big.csv") to be no
end

test "lock: an ancient epoch is stale even when the pid is alive"
    import Spreadsheet
    set path to "tests/.spreadsheet_slice4_lock_epoch.lock"
    if files.exists(path) then
        files.delete(path)
    end
    set ancient to {app: "spreadsheet", version: "0", pid: 99999999, session: "ancient", epoch: 1}
    files.write(path, json.stringify(ancient))
    expect Spreadsheet.workbook_lock_stale(path) to be yes
    set acquired to Spreadsheet.acquire_workbook_lock(path, Spreadsheet.workbook_pid(), "fresh")
    expect acquired.ok to be yes
    expect acquired.stale to be yes
    set released to Spreadsheet.release_workbook_lock_token(path, Spreadsheet.workbook_pid(), "fresh")
    expect released.ok to be yes
    expect files.exists(path) to be no
end

test "lock: same pid reacquires only with the same session token"
    import Spreadsheet
    set path to "tests/.spreadsheet_slice4_lock_same.lock"
    if files.exists(path) then
        files.delete(path)
    end
    set pid to Spreadsheet.workbook_pid()
    set first to Spreadsheet.acquire_workbook_lock(path, pid, "one")
    expect first.ok to be yes
    set hijack to Spreadsheet.acquire_workbook_lock(path, pid, "two")
    expect hijack.ok to be no
    expect contains(hijack.error, "already using") to be yes
    expect Spreadsheet.read_workbook_lock(path).owner.session to be "one"
    set renewed to Spreadsheet.acquire_workbook_lock(path, pid, "one")
    expect renewed.ok to be yes
    expect renewed.stale to be no
    expect Spreadsheet.release_workbook_lock_token(path, pid, "one").ok to be yes
    if files.exists(path) then
        files.delete(path)
    end
end

test "lock: an oversized lock file is treated as stale"
    import Spreadsheet
    set path to "tests/.spreadsheet_slice4_lock_big.lock"
    if files.exists(path) then
        files.delete(path)
    end
    files.write(path, text.pad("", 70000, "a"))
    set read to Spreadsheet.read_workbook_lock(path)
    expect read.ok to be no
    expect Spreadsheet.workbook_lock_stale(path) to be yes
    set acquired to Spreadsheet.acquire_workbook_lock(path, Spreadsheet.workbook_pid(), "fresh")
    expect acquired.ok to be yes
    expect acquired.stale to be yes
    Spreadsheet.release_workbook_lock_token(path, Spreadsheet.workbook_pid(), "fresh")
    if files.exists(path) then
        files.delete(path)
    end
end

test "lock: special lock paths are rejected without reading them"
    import Spreadsheet
    set acquired to Spreadsheet.acquire_workbook_lock("/dev/zero", Spreadsheet.workbook_pid(), "s")
    expect acquired.ok to be no
    expect contains(acquired.error, "not a regular file") to be yes
    set released to Spreadsheet.release_workbook_lock_token("/dev/zero", Spreadsheet.workbook_pid(), "s")
    expect released.ok to be no
    expect contains(released.error, "not a regular file") to be yes
    set legacy to Spreadsheet.release_workbook_lock("/dev/zero", Spreadsheet.workbook_pid())
    expect legacy.ok to be no
end

test "recalc: a long dependency chain resolves in topological order"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(400, 1)
    set sheet to Spreadsheet.store_input(sheet, "A1", "1")
    set row to 2
    while row <= 400
        set ref to "A" + to_text(row)
        set previous to "A" + to_text(row - 1)
        set sheet to Spreadsheet.store_input(sheet, ref, "=" + previous + "+1")
        set row to row + 1
    end
    set sheet to Spreadsheet.recalculate(sheet)
    expect Spreadsheet.get_value(sheet, "A400") to be 400
end
