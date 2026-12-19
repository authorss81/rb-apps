test "cli: conflicting persistence options are rejected"
    import Spreadsheet
    expect Spreadsheet.parse_arguments(["data.csv", "--load", "book.json"]).error to be "Cannot combine a CSV path with --load."
    expect Spreadsheet.parse_arguments(["--recover"]).error to be "--recover requires --load."
    expect Spreadsheet.parse_arguments(["--backup"]).error to be "--backup requires --save."
    expect Spreadsheet.parse_arguments(["--load", "book.json", "--save", "book.json"]).error to be "Save path must differ from input path."
    expect Spreadsheet.parse_arguments(["--load", "book.json", "--export", "./book.json"]).error to be "Export path must differ from input path."
    expect Spreadsheet.parse_arguments(["--set", "A1=1", "--save", "b.json", "--export", "./b.json"]).error to be "Save and export paths must differ."
    set accepted to Spreadsheet.parse_arguments(["--load", "a.json", "--save", "b.json", "--export", "c.csv", "--recover", "--backup"])
    expect accepted.error is nothing to be yes
end

test "cli: same_path compares normalized lexical aliases"
    import Spreadsheet
    expect Spreadsheet.same_path("book.json", "./book.json") to be yes
    expect Spreadsheet.same_path("sub/../book.json", "book.json") to be yes
    expect Spreadsheet.same_path("book.json", "other.json") to be no
    expect Spreadsheet.same_path("", "book.json") to be no
    expect Spreadsheet.same_path(12, "book.json") to be no
end

test "csv: utf-8 bom is stripped on import"
    import Spreadsheet
    set bom to bytes.text([239, 187, 191])
    set sheet to Spreadsheet.load_csv(bom + "name,qty\nwidget,2\n")
    expect Spreadsheet.get_value(sheet, "A1") to be "name"
    expect Spreadsheet.get_value(sheet, "B1") to be "qty"
    expect Spreadsheet.get_value(sheet, "B2") to be 2
    set status to Spreadsheet.load_csv_status(bom + "x\n")
    expect status.ok to be yes
    expect Spreadsheet.get_value(status.sheet, "A1") to be "x"
end

test "csv: bom and crlf survive a file round trip"
    import Spreadsheet
    set path to "tests/.spreadsheet_slice3_round.csv"
    if files.exists(path) then
        files.delete(path)
    end
    set bom to bytes.text([239, 187, 191])
    files.write(path, bom + "a,b\r\n1,2\r\n")
    set sheet to Spreadsheet.read_csv(path)
    expect Spreadsheet.get_value(sheet, "A1") to be "a"
    expect Spreadsheet.get_value(sheet, "B2") to be 2
    files.delete(path)
end

test "csv: oversized input files are rejected after bounded-byte check before parsing"
    import Spreadsheet
    set path to "tests/.spreadsheet_slice3_big.csv"
    if files.exists(path) then
        files.delete(path)
    end
    set chunk to text.pad("", 1000000, "a")
    files.write(path, chunk)
    repeat 4 times
        files.append(path, chunk)
    end
    set status to Spreadsheet.read_csv_status(path)
    expect status.ok to be no
    expect status.kind to be "io"
    expect contains(status.error, "too large") to be yes
    files.delete(path)
end

test "grid: oversized cell input is truncated to the safety limit"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(2, 2)
    set sheet to Spreadsheet.set_cell(sheet, "A1", text.pad("", 40000, "x"))
    expect length(Spreadsheet.get_input(sheet, "A1")) to be 32768
    expect Spreadsheet.get_value(sheet, "A1") to be text.pad("", 32768, "x")
end

test "formula: an overly long formula becomes a parse error without crashing"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(2, 2)
    set sheet to Spreadsheet.set_cell(sheet, "A1", "=" + text.pad("", 9000, "1"))
    expect Spreadsheet.get_value(sheet, "A1") to be "#PARSE!"
    set sheet to Spreadsheet.set_cell(sheet, "B1", "=" + text.pad("", 8100, "1"))
    expect Spreadsheet.get_value(sheet, "B1") is not "#PARSE!" to be yes
end

test "tui: goto clamps to the sheet and negative moves are rejected"
    import Spreadsheet
    set state to Spreadsheet.initial_state(Spreadsheet.create_sheet(2, 2))
    set state to Spreadsheet.apply_command(state, "goto Z99")
    expect state.cursor_row to be 1
    expect state.cursor_col to be 1
    set before to state.cursor_row
    set state to Spreadsheet.apply_command(state, "move down -5")
    expect state.cursor_row to be before
    expect contains(state.message, "must not be negative") to be yes
    set state to Spreadsheet.apply_command(state, "move up 0")
    expect state.cursor_row to be before
end

test "lock: a failed save still releases the lock"
    import Spreadsheet
    set path to "tests"
    set lock_path to Spreadsheet.default_workbook_lock_path(path)
    if files.exists(lock_path) then
        files.delete(lock_path)
    end
    set sheet to Spreadsheet.set_cell(Spreadsheet.empty_sheet(), "A1", "1")
    set result to Spreadsheet.save_workbook_locked(sheet, path, {})
    expect result.ok to be no
    expect result.released to be yes
    expect files.exists(lock_path) to be no
end

test "workbook: an unsupported version is classified before integrity checks"
    import Spreadsheet
    set path to "tests/.spreadsheet_slice3_version.json"
    if files.exists(path) then
        files.delete(path)
    end
    set future to {format: "spreadsheet-workbook", version: 2, name: "S", rows: 1, cols: 1, cells: [], integrity: "sha256:bad"}
    files.write(path, json.stringify(future))
    set loaded to Spreadsheet.load_workbook(path)
    expect loaded.ok to be no
    expect loaded.kind to be "version"
    files.delete(path)
end
