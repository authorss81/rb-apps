test "formula: directional rounding and median handle signs and even counts"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(8, 2)
    set sheet to Spreadsheet.set_cell(sheet, "A1", "=ROUNDUP(1.21,1)")
    expect Spreadsheet.get_value(sheet, "A1") to be 1.3
    set sheet to Spreadsheet.set_cell(sheet, "A2", "=ROUNDDOWN(1.29,1)")
    expect Spreadsheet.get_value(sheet, "A2") to be 1.2
    set sheet to Spreadsheet.set_cell(sheet, "A3", "=ROUNDUP(-1.21,1)")
    expect Spreadsheet.get_value(sheet, "A3") to be -1.3
    set sheet to Spreadsheet.set_cell(sheet, "A4", "=ROUNDDOWN(-1.29,1)")
    expect Spreadsheet.get_value(sheet, "A4") to be -1.2
    set sheet to Spreadsheet.set_cell(sheet, "A5", "=ROUNDUP(1234,-2)")
    expect Spreadsheet.get_value(sheet, "A5") to be 1300
    set sheet to Spreadsheet.set_cell(sheet, "A6", "=ROUNDDOWN(1234,-2)")
    expect Spreadsheet.get_value(sheet, "A6") to be 1200
    set sheet to Spreadsheet.set_cell(sheet, "A7", "=ROUNDUP(1.2345,1000)")
    expect Spreadsheet.get_value(sheet, "A7") to be 1.2345
    set sheet to Spreadsheet.set_cell(sheet, "B1", "=MEDIAN(3,1,2)")
    expect Spreadsheet.get_value(sheet, "B1") to be 2
    set sheet to Spreadsheet.set_cell(sheet, "B2", "=MEDIAN(4,1,3,2)")
    expect Spreadsheet.get_value(sheet, "B2") to be 2.5
    set sheet to Spreadsheet.set_cell(sheet, "B3", "=MEDIAN()")
    expect Spreadsheet.get_value(sheet, "B3") to be "#NUM!"
    set sheet to Spreadsheet.set_cell(sheet, "B4", "=MEDIAN(1,\"2\",3)")
    expect Spreadsheet.get_value(sheet, "B4") to be 2
    set sheet to Spreadsheet.set_cell(sheet, "B5", "=ROUNDUP()")
    expect Spreadsheet.get_value(sheet, "B5") to be "#VALUE!"
    set sheet to Spreadsheet.set_cell(sheet, "B6", "=ROUNDDOWN(1,2,3)")
    expect Spreadsheet.get_value(sheet, "B6") to be "#VALUE!"
end

test "formula: type-check helpers distinguish numbers text errors and blanks"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(5, 2)
    set sheet to Spreadsheet.set_cell(sheet, "A1", "7")
    set sheet to Spreadsheet.set_cell(sheet, "A2", "=ISNUMBER(A1)")
    expect Spreadsheet.get_value(sheet, "A2") to be yes
    set sheet to Spreadsheet.set_cell(sheet, "A3", "=ISNUMBER(\"7\")")
    expect Spreadsheet.get_value(sheet, "A3") to be no
    set sheet to Spreadsheet.set_cell(sheet, "A4", "=ISTEXT(\"x\")")
    expect Spreadsheet.get_value(sheet, "A4") to be yes
    set sheet to Spreadsheet.set_cell(sheet, "A5", "=ISTEXT(A1)")
    expect Spreadsheet.get_value(sheet, "A5") to be no
    set sheet to Spreadsheet.set_cell(sheet, "B1", "=ISERROR(1/0)")
    expect Spreadsheet.get_value(sheet, "B1") to be yes
    set sheet to Spreadsheet.set_cell(sheet, "B2", "=ISERROR(1)")
    expect Spreadsheet.get_value(sheet, "B2") to be no
    set sheet to Spreadsheet.set_cell(sheet, "B3", "=ISNUMBER()")
    expect Spreadsheet.get_value(sheet, "B3") to be "#VALUE!"
    set sheet to Spreadsheet.set_cell(sheet, "B4", "=ISTEXT(1,2)")
    expect Spreadsheet.get_value(sheet, "B4") to be "#VALUE!"
end

test "persistence: integrity reads verify content instead of trusting the stored hash"
    import Spreadsheet
    set path to "tests/.spreadsheet_slice4_tampered.json"
    if files.exists(path) then
        files.delete(path)
    end
    set sheet to Spreadsheet.create_sheet(2, 2)
    set sheet to Spreadsheet.set_cell(sheet, "A1", "1")
    set sheet to Spreadsheet.set_cell(sheet, "B1", "=A1+1")
    expect Spreadsheet.save_workbook(sheet, path).ok to be yes
    set original to Spreadsheet.load_workbook(path).integrity
    set tampered to text.replace(files.read(path), "\"input\": \"1\"", "\"input\": \"9\"")
    files.write(path, tampered)
    set raw to Spreadsheet.workbook_read_integrity(path)
    expect raw.ok to be no
    expect contains(raw.error, "does not match") to be yes
    set checked to Spreadsheet.save_workbook_checked(Spreadsheet.set_cell(sheet, "A1", "3"), path, original)
    expect checked.ok to be no
    expect checked.conflict to be yes
    set locked to Spreadsheet.save_workbook_locked(Spreadsheet.set_cell(sheet, "A1", "4"), path, {expected_integrity: original})
    expect locked.ok to be no
    expect locked.conflict to be yes
    expect locked.released to be yes
    expect files.exists(path + ".lock") to be no
    files.delete(path)
end

test "concurrency: lock release fails closed for unreadable or incomplete locks"
    import Spreadsheet
    set path to "tests/.spreadsheet_slice4_release.lock"
    if files.exists(path) then
        files.delete(path)
    end
    set pid to Spreadsheet.workbook_pid()
    files.write(path, "{broken")
    set unreadable to Spreadsheet.release_workbook_lock_token(path, pid, "token")
    expect unreadable.ok to be no
    expect contains(unreadable.error, "cannot verify lock") to be yes
    expect files.exists(path) to be yes
    set no_pid to {app: "spreadsheet", session: "s", epoch: time.now().seconds}
    files.write(path, json.stringify(no_pid))
    set incomplete to Spreadsheet.release_workbook_lock_token(path, pid, "s")
    expect incomplete.ok to be no
    expect contains(incomplete.error, "valid owner pid") to be yes
    set no_session to {app: "spreadsheet", pid: pid, epoch: time.now().seconds}
    files.write(path, json.stringify(no_session))
    set sessionless to Spreadsheet.release_workbook_lock_token(path, pid, "s")
    expect sessionless.ok to be no
    expect contains(sessionless.error, "no session token") to be yes
    expect files.exists(path) to be yes
    files.delete(path)
    expect Spreadsheet.acquire_workbook_lock(path, pid, "token").ok to be yes
    expect Spreadsheet.release_workbook_lock_token(path, pid, "wrong").ok to be no
    expect files.exists(path) to be yes
    expect Spreadsheet.release_workbook_lock_token(path, pid, "token").ok to be yes
    expect files.exists(path) to be no
end

test "concurrency: malformed expected integrity hashes are rejected before writing"
    import Spreadsheet
    set path to "tests/.spreadsheet_slice4_expected.json"
    set lock_path to path + ".lock"
    for each candidate in [path, lock_path]
        if files.exists(candidate) then
            files.delete(candidate)
        end
    end
    set sheet to Spreadsheet.create_sheet(2, 2)
    set sheet to Spreadsheet.set_cell(sheet, "A1", "1")
    expect Spreadsheet.save_workbook(sheet, path).ok to be yes
    set before to files.read(path)
    set locked to Spreadsheet.save_workbook_locked(Spreadsheet.set_cell(sheet, "A1", "2"), path, {expected_integrity: "sha256:abc"})
    expect locked.ok to be no
    expect locked.conflict to be yes
    expect locked.released to be yes
    expect contains(locked.error, "malformed") to be yes
    expect files.exists(lock_path) to be no
    expect files.read(path) to be before
    set checked to Spreadsheet.save_workbook_checked(Spreadsheet.set_cell(sheet, "A1", "3"), path, "sha256:abc")
    expect checked.ok to be no
    expect checked.conflict to be yes
    expect contains(checked.error, "malformed") to be yes
    expect files.read(path) to be before
    files.delete(path)
end

test "recovery: a missing primary with an unusable backup reports the backup failure"
    import Spreadsheet
    set path to "tests/.spreadsheet_slice4_recovery_missing.json"
    set backup to path + ".bak"
    for each candidate in [path, backup]
        if files.exists(candidate) then
            files.delete(candidate)
        end
    end
    files.write(backup, "{broken backup")
    set failed to Spreadsheet.load_workbook_with_recovery(path)
    expect failed.ok to be no
    expect failed.kind to be "missing"
    expect failed.source to be "backup"
    expect contains(failed.error, "backup is not usable") to be yes
    expect contains(failed.error, "cannot parse workbook") to be yes
    expect files.exists(path) to be no
    files.delete(backup)
end

test "cli: width height and integrity flags reject unsafe or empty values"
    import Spreadsheet
    set wide to Spreadsheet.parse_arguments(["--width", "4097"])
    expect wide.error to be "--width exceeds the maximum sheet width (4096)."
    set edge_width to Spreadsheet.parse_arguments(["--width=4096"])
    expect edge_width.error is nothing to be yes
    expect edge_width.width to be 4096
    set tall to Spreadsheet.parse_arguments(["--height", "100001"])
    expect tall.error to be "--height exceeds the maximum sheet height (100000)."
    set edge_height to Spreadsheet.parse_arguments(["--height=100000"])
    expect edge_height.error is nothing to be yes
    expect edge_height.height to be 100000
    set blank_inline to Spreadsheet.parse_arguments(["--save", "x.json", "--expect-integrity="])
    expect blank_inline.error to be "--expect-integrity needs a hash."
    set blank_pair to Spreadsheet.parse_arguments(["--save", "x.json", "--expect-integrity", ""])
    expect blank_pair.error to be "--expect-integrity needs a hash."
end
