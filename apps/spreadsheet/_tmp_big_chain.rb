import Spreadsheet
set n to 3000
set sheet to Spreadsheet.create_sheet(n, 1)
set sheet to Spreadsheet.store_input(sheet, "A1", "1")
set row to 2
while row <= n
    set ref to "A" + to_text(row)
    set previous to "A" + to_text(row - 1)
    set sheet to Spreadsheet.store_input(sheet, ref, "=" + previous + "+1")
    set row to row + 1
end
set sheet to Spreadsheet.recalculate(sheet)
print Spreadsheet.get_value(sheet, "A1")
print Spreadsheet.get_value(sheet, "A" + to_text(n))
