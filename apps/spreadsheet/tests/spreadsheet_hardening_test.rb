test "workbook: payload is deterministic and sorted"
    import Spreadsheet
    set left to Spreadsheet.create_sheet(4, 3)
    set left to Spreadsheet.set_cell(left, "B2", "2")
    set left to Spreadsheet.set_cell(left, "A1", "=B2+1")
    set right to Spreadsheet.create_sheet(4, 3)
    set right to Spreadsheet.set_cell(right, "A1", "=B2+1")
    set right to Spreadsheet.set_cell(right, "B2", "2")
    set left_payload to Spreadsheet.workbook_payload(left)
    set right_payload to Spreadsheet.workbook_payload(right)
    expect left_payload.format to be "spreadsheet-workbook"
    expect left_payload.version to be 1
    expect left_payload.integrity to be right_payload.integrity
    expect length(left_payload.cells) to be 2
    expect left_payload.cells[0].row to be 0
    expect left_payload.cells[0].col to be 0
    expect left_payload.cells[0].input to be "=B2+1"
    expect left_payload.cells[1].row to be 1
    expect left_payload.cells[1].col to be 1
    expect left_payload.cells[1].input to be "2"
    expect Spreadsheet.workbook_integrity(Spreadsheet.workbook_core(left)) to be left_payload.integrity
end

test "workbook: save and load preserve inputs formulas names and dimensions"
    import Spreadsheet
    set path to "tests/.spreadsheet_hard_roundtrip.json"
    if files.exists(path) then
        files.delete(path)
    end
    set sheet to Spreadsheet.create_sheet(6, 4)
    set sheet.name to "Budget"
    set sheet to Spreadsheet.set_cell(sheet, "A1", "10")
    set sheet to Spreadsheet.set_cell(sheet, "B1", "=A1*2")
    set sheet to Spreadsheet.set_cell(sheet, "C2", "a,b\"c\nnext")
    set sheet to Spreadsheet.set_cell(sheet, "A3", "   ")
    set saved to Spreadsheet.save_workbook(sheet, path)
    expect saved.ok to be yes
    expect saved.path to be path
    expect files.exists(path) to be yes
    set loaded to Spreadsheet.load_workbook(path)
    expect loaded.ok to be yes
    expect loaded.kind to be ""
    expect loaded.sheet.name to be "Budget"
    expect loaded.sheet.rows to be 6
    expect loaded.sheet.cols to be 4
    expect Spreadsheet.get_input(loaded.sheet, "A1") to be "10"
    expect Spreadsheet.get_input(loaded.sheet, "B1") to be "=A1*2"
    expect Spreadsheet.get_value(loaded.sheet, "B1") to be 20
    expect Spreadsheet.get_value(loaded.sheet, "C2") to be "a,b\"c\nnext"
    expect Spreadsheet.has_cell(loaded.sheet, "A3") to be yes
    expect Spreadsheet.get_input(loaded.sheet, "A3") to be "   "
    set updated to Spreadsheet.set_cell(sheet, "A1", "21")
    expect Spreadsheet.save_workbook(updated, path).ok to be yes
    set reloaded to Spreadsheet.load_workbook(path)
    expect Spreadsheet.get_value(reloaded.sheet, "B1") to be 42
    set leftovers to 0
    for each name in path.list("tests")
        if starts_with(name, ".spreadsheet_hard_roundtrip.json.tmp") then
            set leftovers to leftovers + 1
        end
    end
    expect leftovers to be 0
    files.delete(path)
end

test "workbook: save rejects blank paths directories and invalid sheets"
    import Spreadsheet
    set sheet to Spreadsheet.empty_sheet()
    set blank to Spreadsheet.save_workbook(sheet, "")
    expect blank.ok to be no
    expect contains(blank.error, "no output path given") to be yes
    set directory to Spreadsheet.save_workbook(sheet, "tests")
    expect directory.ok to be no
    expect contains(directory.error, "directory") to be yes
    set invalid to Spreadsheet.save_workbook("not a sheet", "tests/.spreadsheet_hard_invalid.json")
    expect invalid.ok to be no
    expect contains(invalid.error, "not an object") to be yes
    set missing to Spreadsheet.backup_workbook_file("tests/.spreadsheet_hard_missing.json")
    expect missing.ok to be yes
    expect missing.path to be ""
    expect Spreadsheet.copy_workbook_file("tests/.spreadsheet_hard_missing.json", "tests/.spreadsheet_hard_copy.json").ok to be no
end

test "workbook: backup keeps the previous revision and copy duplicates it"
    import Spreadsheet
    set path to "tests/.spreadsheet_hard_backup.json"
    set backup to path + ".bak"
    set copy to "tests/.spreadsheet_hard_backup_copy.json"
    for each candidate in [path, backup, copy]
        if files.exists(candidate) then
            files.delete(candidate)
        end
    end
    set first to Spreadsheet.set_cell(Spreadsheet.empty_sheet(), "A1", "1")
    expect Spreadsheet.save_workbook(first, path).ok to be yes
    set second to Spreadsheet.set_cell(first, "A1", "2")
    set saved to Spreadsheet.save_workbook_with_backup(second, path)
    expect saved.ok to be yes
    expect saved.backup to be backup
    expect files.exists(backup) to be yes
    expect Spreadsheet.get_value(Spreadsheet.load_workbook(path).sheet, "A1") to be 2
    expect Spreadsheet.get_value(Spreadsheet.load_workbook(backup).sheet, "A1") to be 1
    set copied to Spreadsheet.copy_workbook_file(path, copy)
    expect copied.ok to be yes
    expect copied.path to be copy
    expect Spreadsheet.get_value(Spreadsheet.load_workbook(copy).sheet, "A1") to be 2
    expect Spreadsheet.restore_workbook_file(backup, copy).ok to be yes
    expect Spreadsheet.get_value(Spreadsheet.load_workbook(copy).sheet, "A1") to be 1
    expect Spreadsheet.restore_workbook_file("tests/.spreadsheet_hard_missing.bak", copy).ok to be no
    for each candidate in [path, backup, copy]
        if files.exists(candidate) then
            files.delete(candidate)
        end
    end
end

test "workbook: malformed inputs are classified without crashing"
    import Spreadsheet
    set path to "tests/.spreadsheet_hard_classify.json"
    if files.exists(path) then
        files.delete(path)
    end
    expect Spreadsheet.load_workbook(path).kind to be "missing"
    files.write(path, "")
    expect Spreadsheet.load_workbook(path).kind to be "empty"
    files.write(path, "   \n")
    expect Spreadsheet.load_workbook(path).kind to be "empty"
    files.write(path, "{broken")
    expect Spreadsheet.load_workbook(path).kind to be "parse"
    files.write(path, "[1, 2, 3]")
    expect Spreadsheet.load_workbook(path).kind to be "schema"
    files.write(path, json.stringify({format: "other", version: 1, name: "S", rows: 2, cols: 2, cells: [], integrity: "x"}))
    expect Spreadsheet.load_workbook(path).kind to be "schema"
    files.write(path, json.stringify({format: "spreadsheet-workbook", version: 2, name: "S", rows: 2, cols: 2, cells: [], integrity: "x"}))
    expect Spreadsheet.load_workbook(path).kind to be "version"
    files.write(path, json.stringify({format: "spreadsheet-workbook", version: 1, name: "S", rows: 0, cols: 2, cells: [], integrity: "x"}))
    expect Spreadsheet.load_workbook(path).kind to be "schema"
    files.write(path, json.stringify({format: "spreadsheet-workbook", version: 1, name: "S", rows: 2, cols: 2, cells: [], integrity: "sha256:bad"}))
    expect Spreadsheet.load_workbook(path).kind to be "integrity"
    set sheet to Spreadsheet.set_cell(Spreadsheet.empty_sheet(), "A1", "7")
    expect Spreadsheet.save_workbook(sheet, path).ok to be yes
    set text_value to files.read(path)
    files.write(path, bytes.text([239, 187, 191]) + text_value)
    expect Spreadsheet.load_workbook(path).ok to be yes
    expect Spreadsheet.get_value(Spreadsheet.load_workbook(path).sheet, "A1") to be 7
    files.delete(path)
end

test "workbook: duplicate and out-of-range cells are rejected"
    import Spreadsheet
    set path to "tests/.spreadsheet_hard_shape.json"
    set duplicate to {format: "spreadsheet-workbook", version: 1, name: "S", rows: 2, cols: 2, cells: [{row: 0, col: 0, input: "1"}, {row: 0, col: 0, input: "2"}], integrity: "x"}
    files.write(path, json.stringify(duplicate))
    set duplicate_loaded to Spreadsheet.load_workbook(path)
    expect duplicate_loaded.kind to be "schema"
    expect contains(duplicate_loaded.error, "duplicate") to be yes
    set out_of_range to {format: "spreadsheet-workbook", version: 1, name: "S", rows: 2, cols: 2, cells: [{row: 2, col: 0, input: "1"}], integrity: "x"}
    files.write(path, json.stringify(out_of_range))
    set range_loaded to Spreadsheet.load_workbook(path)
    expect range_loaded.kind to be "schema"
    expect contains(range_loaded.error, "out of range") to be yes
    set wrong_input to {format: "spreadsheet-workbook", version: 1, name: "S", rows: 2, cols: 2, cells: [{row: 0, col: 0, input: 1}], integrity: "x"}
    files.write(path, json.stringify(wrong_input))
    expect Spreadsheet.load_workbook(path).kind to be "schema"
    set no_name to {format: "spreadsheet-workbook", version: 1, rows: 2, cols: 2, cells: [], integrity: "x"}
    files.write(path, json.stringify(no_name))
    expect Spreadsheet.load_workbook(path).kind to be "schema"
    files.delete(path)
end

test "workbook: recovery restores a valid backup after corruption"
    import Spreadsheet
    set path to "tests/.spreadsheet_hard_recover.json"
    set backup to path + ".bak"
    for each candidate in [path, backup]
        if files.exists(candidate) then
            files.delete(candidate)
        end
    end
    set first to Spreadsheet.set_cell(Spreadsheet.empty_sheet(), "A1", "1")
    expect Spreadsheet.save_workbook(first, path).ok to be yes
    set second to Spreadsheet.set_cell(first, "A1", "2")
    expect Spreadsheet.save_workbook_with_backup(second, path).ok to be yes
    files.write(path, "{broken")
    expect Spreadsheet.load_workbook(path).kind to be "parse"
    set recovered to Spreadsheet.load_workbook_with_recovery(path)
    expect recovered.ok to be yes
    expect recovered.recovered to be yes
    expect recovered.source to be "backup"
    expect recovered.quarantine is "" to be no
    expect files.exists(recovered.quarantine) to be yes
    expect Spreadsheet.get_value(recovered.sheet, "A1") to be 1
    expect Spreadsheet.load_workbook(path).ok to be yes
    expect Spreadsheet.get_value(Spreadsheet.load_workbook(path).sheet, "A1") to be 1
    files.delete(recovered.quarantine)
    files.delete(path)
    set missing_backup to Spreadsheet.load_workbook_with_recovery(path)
    expect missing_backup.ok to be yes
    expect missing_backup.recovered to be yes
    expect Spreadsheet.get_value(missing_backup.sheet, "A1") to be 1
    for each candidate in [path, backup]
        if files.exists(candidate) then
            files.delete(candidate)
        end
    end
end

test "workbook: recovery fails safely when no backup is available"
    import Spreadsheet
    set path to "tests/.spreadsheet_hard_unrecoverable.json"
    set backup to path + ".bak"
    for each candidate in [path, backup]
        if files.exists(candidate) then
            files.delete(candidate)
        end
    end
    files.write(path, "{broken")
    set failed to Spreadsheet.load_workbook_with_recovery(path)
    expect failed.ok to be no
    expect failed.kind to be "parse"
    expect failed.quarantine is "" to be no
    expect files.exists(failed.quarantine) to be yes
    expect files.exists(path) to be no
    set directory to Spreadsheet.load_workbook_with_recovery("tests")
    expect directory.ok to be no
    expect directory.kind to be "io"
    if files.exists(failed.quarantine) then
        files.delete(failed.quarantine)
    end
end

test "lock: acquire protects a live owner and release checks ownership"
    import Spreadsheet
    set path to "tests/.spreadsheet_hard_lock.json"
    set lock_path to Spreadsheet.default_workbook_lock_path(path)
    expect lock_path to be path + ".lock"
    if files.exists(lock_path) then
        files.delete(lock_path)
    end
    set pid to Spreadsheet.workbook_pid()
    expect pid > 0 to be yes
    set acquired to Spreadsheet.acquire_workbook_lock(lock_path, pid, "session-one")
    expect acquired.ok to be yes
    expect acquired.acquired to be yes
    expect acquired.owner.app to be "spreadsheet"
    expect acquired.owner.pid to be pid
    expect acquired.owner.session to be "session-one"
    expect Spreadsheet.read_workbook_lock(lock_path).ok to be yes
    set blocked to Spreadsheet.acquire_workbook_lock(lock_path, pid + 1, "session-two")
    expect blocked.ok to be no
    expect contains(blocked.error, "already using") to be yes
    set refused to Spreadsheet.release_workbook_lock_token(lock_path, pid + 1, "session-one")
    expect refused.ok to be no
    expect contains(refused.error, "owned by pid") to be yes
    set unauthenticated to Spreadsheet.release_workbook_lock(lock_path, pid)
    expect unauthenticated.ok to be no
    expect contains(unauthenticated.error, "session token") to be yes
    expect files.exists(lock_path) to be yes
    set wrong_token to Spreadsheet.release_workbook_lock_token(lock_path, pid, "wrong")
    expect wrong_token.ok to be no
    expect contains(wrong_token.error, "does not match") to be yes
    expect files.exists(lock_path) to be yes
    set released to Spreadsheet.release_workbook_lock_token(lock_path, pid, "session-one")
    expect released.ok to be yes
    expect files.exists(lock_path) to be no
    expect Spreadsheet.release_workbook_lock_token(lock_path, pid, "session-one").ok to be yes
end

test "lock: stale locks are reclaimed and invalid locks are replaced"
    import Spreadsheet
    set path to "tests/.spreadsheet_hard_stale.json"
    set lock_path to path + ".lock"
    if files.exists(lock_path) then
        files.delete(lock_path)
    end
    set dead to {app: "spreadsheet", pid: 99999999, session: "dead", epoch: time.now().seconds}
    files.write(lock_path, json.stringify(dead) + "\n")
    expect Spreadsheet.workbook_lock_stale(lock_path) to be yes
    set pid to Spreadsheet.workbook_pid()
    set reclaimed to Spreadsheet.acquire_workbook_lock(lock_path, pid, "fresh")
    expect reclaimed.ok to be yes
    expect reclaimed.stale to be yes
    expect Spreadsheet.release_workbook_lock_token(lock_path, pid, "fresh").ok to be yes
    set ancient to {app: "spreadsheet", pid: 0, session: "ancient", epoch: time.now().seconds - 10000}
    files.write(lock_path, json.stringify(ancient) + "\n")
    expect Spreadsheet.workbook_lock_stale(lock_path) to be yes
    expect Spreadsheet.acquire_workbook_lock(lock_path, pid, "fresh").ok to be yes
    expect Spreadsheet.release_workbook_lock_token(lock_path, pid, "fresh").ok to be yes
    files.write(lock_path, "{not json")
    expect Spreadsheet.workbook_lock_stale(lock_path) to be yes
    expect Spreadsheet.acquire_workbook_lock(lock_path, pid, "fresh").ok to be yes
    expect Spreadsheet.release_workbook_lock_token(lock_path, pid, "fresh").ok to be yes
    expect Spreadsheet.workbook_lock_stale("tests/.spreadsheet_hard_no_lock") to be yes
end

test "lock: locked saves write once and always release the lock"
    import Spreadsheet
    set path to "tests/.spreadsheet_hard_locked.json"
    set backup to path + ".bak"
    set lock_path to path + ".lock"
    for each candidate in [path, backup, lock_path]
        if files.exists(candidate) then
            files.delete(candidate)
        end
    end
    set sheet to Spreadsheet.set_cell(Spreadsheet.empty_sheet(), "A1", "3")
    set first to Spreadsheet.save_workbook_locked(sheet, path, {backup: yes})
    expect first.ok to be yes
    expect first.locked to be yes
    expect first.released to be yes
    expect first.path to be path
    expect files.exists(path) to be yes
    expect files.exists(lock_path) to be no
    set busy to Spreadsheet.workbook_lock_payload(1, "live-owner")
    set busy.epoch to time.now().seconds
    files.write(lock_path, json.stringify(busy) + "\n")
    set blocked to Spreadsheet.save_workbook_locked(sheet, path, {})
    expect blocked.ok to be no
    expect blocked.locked to be no
    expect contains(blocked.error, "already using") to be yes
    expect files.exists(lock_path) to be yes
    files.delete(lock_path)
    set second to Spreadsheet.save_workbook_locked(Spreadsheet.set_cell(sheet, "A1", "4"), path, {backup: yes})
    expect second.ok to be yes
    expect second.backup to be backup
    expect files.exists(backup) to be yes
    expect Spreadsheet.get_value(Spreadsheet.load_workbook(path).sheet, "A1") to be 4
    expect Spreadsheet.get_value(Spreadsheet.load_workbook(backup).sheet, "A1") to be 3
    for each candidate in [path, backup]
        if files.exists(candidate) then
            files.delete(candidate)
        end
    end
end

test "cli: persistence and recovery options parse completely"
    import Spreadsheet
    set parsed to Spreadsheet.parse_arguments(["--load", "book.json", "--save=next.json", "--backup", "--recover", "--version"])
    expect parsed.error is nothing to be yes
    expect parsed.load_path to be "book.json"
    expect parsed.save_path to be "next.json"
    expect parsed.backup to be yes
    expect parsed.recover to be yes
    expect parsed.version to be yes
    set defaults to Spreadsheet.parse_arguments([])
    expect defaults.load_path is nothing to be yes
    expect defaults.save_path is nothing to be yes
    expect defaults.backup to be no
    expect defaults.recover to be no
    expect defaults.version to be no
    expect Spreadsheet.parse_arguments(["--load"]).error to be "--load needs a file path."
    expect Spreadsheet.parse_arguments(["--save"]).error to be "--save needs a file path."
    set help to Spreadsheet.usage()
    expect contains(help, "--load") to be yes
    expect contains(help, "--save") to be yes
    expect contains(help, "--recover") to be yes
    expect contains(help, "--version") to be yes
end

test "cli: main saves and reloads a workbook through the command line"
    import Spreadsheet
    set csv_path to "tests/.spreadsheet_hard_cli_in.csv"
    set book_path to "tests/.spreadsheet_hard_cli.json"
    set out_path to "tests/.spreadsheet_hard_cli_out.csv"
    for each candidate in [csv_path, book_path, book_path + ".bak", book_path + ".lock", out_path]
        if files.exists(candidate) then
            files.delete(candidate)
        end
    end
    files.write(csv_path, "qty,price\n2,3.5\n")
    Spreadsheet.main([csv_path, "--set", "C2==A2*B2", "--save", book_path, "--backup"])
    expect files.exists(book_path) to be yes
    set book to Spreadsheet.load_workbook(book_path)
    expect book.ok to be yes
    expect Spreadsheet.get_input(book.sheet, "C2") to be "=A2*B2"
    expect Spreadsheet.get_value(book.sheet, "C2") to be 7
    Spreadsheet.main(["--load", book_path, "--recover", "--export", out_path])
    expect files.exists(out_path) to be yes
    expect files.read(out_path) to be "qty,price,\n2,3.5,7"
    for each candidate in [csv_path, book_path, book_path + ".bak", book_path + ".lock", out_path]
        if files.exists(candidate) then
            files.delete(candidate)
        end
    end
end

test "csv: status helpers classify files and atomic export matches export_csv"
    import Spreadsheet
    set path to "tests/.spreadsheet_hard_status.csv"
    set out_path to "tests/.spreadsheet_hard_status_out.csv"
    for each candidate in [path, out_path]
        if files.exists(candidate) then
            files.delete(candidate)
        end
    end
    expect Spreadsheet.read_csv_status(path).kind to be "missing"
    expect Spreadsheet.read_csv_status("tests").kind to be "io"
    files.write(path, "1,2\n=A1+B1,ok\n")
    set loaded to Spreadsheet.read_csv_status(path)
    expect loaded.ok to be yes
    expect Spreadsheet.get_value(loaded.sheet, "A2") to be "=A1+B1"
    set opted to Spreadsheet.read_csv_status_mode(path, ",", yes)
    expect opted.ok to be yes
    expect Spreadsheet.get_value(opted.sheet, "A2") to be 3
    expect Spreadsheet.load_csv_status("1,2\n3,4\n").ok to be yes
    set sheet to Spreadsheet.set_cell(Spreadsheet.empty_sheet(), "A1", "5")
    set sheet to Spreadsheet.set_cell(sheet, "B1", "=A1*2")
    set written to Spreadsheet.write_csv_atomic(sheet, out_path)
    expect written.ok to be yes
    expect files.read(out_path) to be Spreadsheet.export_csv(sheet)
    for each candidate in [path, out_path]
        if files.exists(candidate) then
            files.delete(candidate)
        end
    end
end

test "workbook: unicode and control text survive a persistence round trip"
    import Spreadsheet
    set path to "tests/.spreadsheet_hard_unicode.json"
    if files.exists(path) then
        files.delete(path)
    end
    set sheet to Spreadsheet.empty_sheet()
    set sheet to Spreadsheet.set_cell(sheet, "A1", "café 😀")
    set sheet to Spreadsheet.set_cell(sheet, "B1", "line1\nline2\ttab")
    set sheet to Spreadsheet.set_cell(sheet, "C1", "=LEN(A1)")
    set sheet to Spreadsheet.set_cell(sheet, "D1", "=LEFT(A1,4)")
    set sheet to Spreadsheet.set_cell(sheet, "E1", "=RIGHT(A1,2)")
    set sheet to Spreadsheet.set_cell(sheet, "F1", "=MID(A1,6,1)")
    expect Spreadsheet.save_workbook(sheet, path).ok to be yes
    set loaded to Spreadsheet.load_workbook(path)
    expect loaded.ok to be yes
    expect Spreadsheet.get_value(loaded.sheet, "A1") to be "café 😀"
    expect Spreadsheet.get_value(loaded.sheet, "B1") to be "line1\nline2\ttab"
    expect Spreadsheet.get_value(loaded.sheet, "C1") to be 6
    expect Spreadsheet.get_value(loaded.sheet, "D1") to be "café"
    expect Spreadsheet.get_value(loaded.sheet, "E1") to be " 😀"
    expect Spreadsheet.get_value(loaded.sheet, "F1") to be "😀"
    files.delete(path)
end

test "render: control characters and escape sequences are sanitized"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(3, 2)
    set sheet to Spreadsheet.set_cell(sheet, "A1", "hi" + bytes.text([27]) + "[2J!")
    set sheet to Spreadsheet.set_cell(sheet, "B1", "ok" + bytes.text([7]) + "go")
    set rendered to Spreadsheet.render_sheet(sheet, {width: 2, height: 1})
    expect contains(rendered, bytes.text([27])) to be no
    expect contains(rendered, bytes.text([7])) to be no
    expect contains(rendered, "hi [2J!") to be yes
    expect contains(rendered, "ok go") to be yes
    set cell to Spreadsheet.display_cell("x" + bytes.text([27]) + "y" + bytes.text([9]) + "z")
    expect cell to be "x y z"
end

test "csv: dangerous text prefixes are neutralized on export"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(6, 2)
    set sheet to Spreadsheet.set_cell(sheet, "A1", "+cmd|' /C calc'!A0")
    set sheet to Spreadsheet.set_cell(sheet, "A2", "@SUM(1+1)")
    set sheet to Spreadsheet.set_cell(sheet, "A3", "-2+3")
    set sheet to Spreadsheet.set_cell(sheet, "A4", "=1+1")
    set out to Spreadsheet.export_csv(sheet)
    expect contains(out, "'+cmd|' /C calc'!A0") to be yes
    expect contains(out, "'@SUM(1+1)") to be yes
    expect contains(out, "'-2+3") to be yes
    expect contains(out, "\n2") to be yes
    expect contains(out, "=1+1") to be no
    expect contains(out, "\n+cmd") to be no
    expect contains(out, "\n@SUM") to be no
end

test "csv: formula export also neutralizes dangerous text inputs"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(3, 2)
    set sheet to Spreadsheet.set_cell(sheet, "A1", "+danger")
    set sheet to Spreadsheet.set_cell(sheet, "B1", "=SUM(1,2)")
    set out to Spreadsheet.export_csv_options(sheet, {formulas: yes})
    expect contains(out, "'+danger") to be yes
    expect contains(out, "'=SUM(1,2)") to be yes
end

test "io: special device paths are rejected for workbook and csv reads"
    import Spreadsheet
    set dev_zero to "/dev/zero"
    if files.exists(dev_zero) then
        set wb to Spreadsheet.load_workbook(dev_zero)
        expect wb.ok to be no
        expect wb.kind to be "io"
        expect contains(wb.error, "not a regular file") to be yes
        set csv to Spreadsheet.read_csv_status(dev_zero)
        expect csv.ok to be no
        expect csv.kind to be "io"
        expect contains(csv.error, "not a regular file") to be yes
        set restored to Spreadsheet.restore_workbook_file(dev_zero, "tests/.spreadsheet_hard_no_restore.json")
        expect restored.ok to be no
        expect contains(restored.error, "not a regular file") to be yes
        set copied to Spreadsheet.copy_workbook_file(dev_zero, "tests/.spreadsheet_hard_no_copy.json")
        expect copied.ok to be no
        expect contains(copied.error, "not a regular file") to be yes
    end
end

test "workbook: backup refuses corrupt primary and preserves previous backup"
    import Spreadsheet
    set path to "tests/.spreadsheet_hard_backup_preserve.json"
    set backup to path + ".bak"
    for each candidate in [path, backup]
        if files.exists(candidate) then
            files.delete(candidate)
        end
    end
    set good to Spreadsheet.set_cell(Spreadsheet.empty_sheet(), "A1", "good")
    expect Spreadsheet.save_workbook(good, path).ok to be yes
    expect Spreadsheet.save_workbook_with_backup(Spreadsheet.set_cell(good, "A1", "new"), path).ok to be yes
    expect Spreadsheet.get_value(Spreadsheet.load_workbook(backup).sheet, "A1") to be "good"
    files.write(path, "{broken")
    set failed to Spreadsheet.save_workbook_with_backup(Spreadsheet.set_cell(good, "A1", "later"), path)
    expect failed.ok to be no
    expect contains(failed.error, "cannot back up workbook") to be yes
    expect files.exists(backup) to be yes
    expect Spreadsheet.get_value(Spreadsheet.load_workbook(backup).sheet, "A1") to be "good"
    for each candidate in [path, backup]
        if files.exists(candidate) then
            files.delete(candidate)
        end
    end
end

test "workbook: oversized dimensions and cell counts are rejected"
    import Spreadsheet
    set path to "tests/.spreadsheet_hard_limits.json"
    set too_many_rows to {format: "spreadsheet-workbook", version: 1, name: "S", rows: 100001, cols: 1, cells: [], integrity: "x"}
    files.write(path, json.stringify(too_many_rows))
    set loaded_rows to Spreadsheet.load_workbook(path)
    expect loaded_rows.kind to be "schema"
    expect contains(loaded_rows.error, "rows exceed limit") to be yes

    set too_many_cols to {format: "spreadsheet-workbook", version: 1, name: "S", rows: 1, cols: 5000, cells: [], integrity: "x"}
    files.write(path, json.stringify(too_many_cols))
    set loaded_cols to Spreadsheet.load_workbook(path)
    expect loaded_cols.kind to be "schema"
    expect contains(loaded_cols.error, "columns exceed limit") to be yes

    set many_cells to text.split(text.pad("", 200001, ","), ",")
    set too_many_cells to {format: "spreadsheet-workbook", version: 1, name: "S", rows: 1, cols: 1, cells: many_cells, integrity: "x"}
    set shaped_cells to Spreadsheet.workbook_shape(too_many_cells)
    expect shaped_cells.kind to be "schema"
    expect contains(shaped_cells.error, "too many cells") to be yes
    files.delete(path)
end

test "tui: command failures are surfaced as messages instead of crashing"
    import Spreadsheet
    set state to Spreadsheet.initial_state(Spreadsheet.empty_sheet())
    set bad_import to Spreadsheet.apply_command(state, "import tests/.spreadsheet_hard_missing_file.csv")
    expect bad_import.running to be yes
    expect contains(bad_import.message, "Import failed") to be yes

    set bad_export to Spreadsheet.apply_command(state, "export tests")
    expect bad_export.running to be yes
    expect contains(bad_export.message, "Export failed") to be yes

    set rendered to Spreadsheet.render_state(bad_export)
    expect contains(rendered, "Export failed") to be yes
end

test "grid: out-of-range set is ignored without mutating the sheet"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(2, 2)
    set sheet to Spreadsheet.set_cell(sheet, "A1", "1")
    set before to Spreadsheet.export_csv(sheet)
    set sheet to Spreadsheet.set_cell(sheet, "Z99", "boom")
    expect Spreadsheet.export_csv(sheet) to be before
    expect Spreadsheet.has_cell(sheet, "Z99") to be no
end

test "lock: unreadable existing lock is not replaced when not stale"
    import Spreadsheet
    set lock_path to "tests"
    expect Spreadsheet.workbook_path_is_directory(lock_path) to be yes
    set acquired to Spreadsheet.acquire_workbook_lock(lock_path, Spreadsheet.workbook_pid(), "session")
    expect acquired.ok to be no
    expect contains(acquired.error, "cannot be read safely") to be yes
    expect files.exists(lock_path) to be yes
end
