test "references: column labels cover single and multi letter columns"
    import Spreadsheet
    expect Spreadsheet.column_label(0) to be "A"
    expect Spreadsheet.column_label(1) to be "B"
    expect Spreadsheet.column_label(25) to be "Z"
    expect Spreadsheet.column_label(26) to be "AA"
    expect Spreadsheet.column_label(27) to be "AB"
    expect Spreadsheet.column_label(51) to be "AZ"
    expect Spreadsheet.column_label(52) to be "BA"
    expect Spreadsheet.column_label(701) to be "ZZ"
    expect Spreadsheet.column_label(702) to be "AAA"
    expect Spreadsheet.column_label(-1) to be ""
end

test "references: column indexes round trip through labels"
    import Spreadsheet
    expect Spreadsheet.column_index_from_letters("A") to be 0
    expect Spreadsheet.column_index_from_letters("Z") to be 25
    expect Spreadsheet.column_index_from_letters("aa") to be 26
    expect Spreadsheet.column_index_from_letters("AAA") to be 702
    expect Spreadsheet.column_index_from_letters("A1") to be -1
    expect Spreadsheet.column_index_from_letters("") to be -1
    set index to 0
    while index < 120
        expect Spreadsheet.column_index_from_letters(Spreadsheet.column_label(index)) to be index
        set index to index + 1
    end
end

test "references: parse absolute, relative, lowercase and invalid cell references"
    import Spreadsheet
    set a1 to Spreadsheet.reference_position("A1")
    expect a1.row to be 0
    expect a1.col to be 0
    set b3 to Spreadsheet.reference_position("$B$3")
    expect b3.row to be 2
    expect b3.col to be 1
    set aa10 to Spreadsheet.reference_position(" aa10 ")
    expect aa10.row to be 9
    expect aa10.col to be 26
    expect Spreadsheet.reference_position("A") is nothing to be yes
    expect Spreadsheet.reference_position("1A") is nothing to be yes
    expect Spreadsheet.reference_position("A0") is nothing to be yes
    expect Spreadsheet.reference_position("A1B") is nothing to be yes
    expect Spreadsheet.reference_position("A-1") is nothing to be yes
    expect Spreadsheet.reference_position("") is nothing to be yes
    expect Spreadsheet.reference_position(12) is nothing to be yes
    expect Spreadsheet.is_reference("C4") to be yes
    expect Spreadsheet.is_reference("not a ref") to be no
end

test "references: positions normalize and reject negatives"
    import Spreadsheet
    expect Spreadsheet.position_to_ref(0, 0) to be "A1"
    expect Spreadsheet.position_to_ref(9, 26) to be "AA10"
    expect Spreadsheet.position_to_ref(0, -1) to be ""
    expect Spreadsheet.position_to_ref(-1, 0) to be ""
    expect Spreadsheet.normalize_reference(" $b$2 ") to be "B2"
    expect Spreadsheet.normalize_reference("nope") to be ""
end

test "literals: detect formulas and strip the leading equals"
    import Spreadsheet
    expect Spreadsheet.is_formula_input("=A1+1") to be yes
    expect Spreadsheet.is_formula_input("  =A1+1  ") to be yes
    expect Spreadsheet.is_formula_input("A1+1") to be no
    expect Spreadsheet.is_formula_input("") to be no
    expect Spreadsheet.is_formula_input(42) to be no
    expect Spreadsheet.formula_body("=A1+1") to be "A1+1"
    expect Spreadsheet.formula_body("  A1 + 1  ") to be "A1 + 1"
end

test "literals: numbers, text and blanks are classified deterministically"
    import Spreadsheet
    expect Spreadsheet.literal_value(" 42 ") to be 42
    expect Spreadsheet.literal_value("3.5") to be 3.5
    expect Spreadsheet.literal_value("-7") to be -7
    expect Spreadsheet.literal_value("hello") to be "hello"
    expect Spreadsheet.literal_value("   ") is nothing to be yes
    expect Spreadsheet.literal_value(nothing) is nothing to be yes
    expect Spreadsheet.format_value(nothing) to be ""
    expect Spreadsheet.format_value(yes) to be "TRUE"
    expect Spreadsheet.format_value(no) to be "FALSE"
    expect Spreadsheet.format_value(2) to be "2"
    expect Spreadsheet.format_value(2.5) to be "2.5"
    expect Spreadsheet.format_value("text") to be "text"
end

test "tokenizer: precedence, parentheses and right associative power"
    import Spreadsheet
    set parsed to Spreadsheet.parse_formula("=1+2*3")
    expect parsed.ok to be yes
    expect length(parsed.rpn) to be 5
    expect parsed.rpn[0].value to be 1
    expect parsed.rpn[1].value to be 2
    expect parsed.rpn[2].value to be 3
    expect parsed.rpn[3].value to be "*"
    expect parsed.rpn[4].value to be "+"
    set grouped to Spreadsheet.parse_formula("=(1+2)*3")
    expect grouped.rpn[0].value to be 1
    expect grouped.rpn[1].value to be 2
    expect grouped.rpn[2].value to be "+"
    expect grouped.rpn[3].value to be 3
    expect grouped.rpn[4].value to be "*"
    set power to Spreadsheet.parse_formula("=2^3^2")
    expect power.rpn[0].value to be 2
    expect power.rpn[1].value to be 3
    expect power.rpn[2].value to be 2
    expect power.rpn[3].value to be "^"
    expect power.rpn[4].value to be "^"
end

test "tokenizer: reads references, ranges, strings, booleans and functions"
    import Spreadsheet
    set parsed to Spreadsheet.parse_formula("=SUM(A1:B2)+\"x\"&TRUE")
    expect parsed.ok to be yes
    expect parsed.rpn[0].type to be "range"
    expect parsed.rpn[0].start to be "A1"
    expect parsed.rpn[0].finish to be "B2"
    expect parsed.rpn[1].type to be "func"
    expect parsed.rpn[1].name to be "SUM"
    expect parsed.rpn[1].arity to be 1
    expect parsed.rpn[2].type to be "text"
    expect parsed.rpn[2].value to be "x"
    expect parsed.rpn[3].value to be "+"
    expect parsed.rpn[4].type to be "bool"
    expect parsed.rpn[4].value to be yes
    set refs to Spreadsheet.parse_formula("=A1+$b$2")
    expect refs.rpn[0].value to be "A1"
    expect refs.rpn[1].value to be "B2"
    expect refs.rpn[2].value to be "+"
end

test "tokenizer: unary signs, comparisons and escaped strings"
    import Spreadsheet
    set negative to Spreadsheet.parse_formula("=-2+3")
    expect negative.rpn[0].value to be 2
    expect negative.rpn[1].value to be "u-"
    expect negative.rpn[2].value to be 3
    expect negative.rpn[3].value to be "+"
    set comparison to Spreadsheet.parse_formula("=A1<>B1")
    expect comparison.rpn[2].value to be "<>"
    set escaped to Spreadsheet.parse_formula("=\"a\"\"b\"")
    expect escaped.rpn[0].value to be "a\"b"
    set backslash to Spreadsheet.parse_formula("=\"a\\tb\"")
    expect backslash.rpn[0].value to be "a\tb"
end

test "tokenizer: syntax errors are reported without crashing"
    import Spreadsheet
    expect Spreadsheet.parse_formula("=(1+2").ok to be no
    expect Spreadsheet.parse_formula("=1+2)").ok to be no
    expect Spreadsheet.parse_formula("=1 2").ok to be yes
    expect Spreadsheet.parse_formula("=@").ok to be no
    expect Spreadsheet.parse_formula("=SUM(").ok to be no
    expect Spreadsheet.tokenize_formula("=1~").ok to be no
end

test "tokenizer: malformed numbers and operand sequences never crash"
    import Spreadsheet
    set sheet to Spreadsheet.empty_sheet()
    set sheet to Spreadsheet.set_cell(sheet, "A1", "=1e")
    expect Spreadsheet.is_error_value(Spreadsheet.get_value(sheet, "A1")) to be yes
    set sheet to Spreadsheet.set_cell(sheet, "A2", "=1e+")
    expect Spreadsheet.is_error_value(Spreadsheet.get_value(sheet, "A2")) to be yes
    set sheet to Spreadsheet.set_cell(sheet, "A3", "=1..2")
    expect Spreadsheet.get_value(sheet, "A3") to be "#VALUE!"
    set sheet to Spreadsheet.set_cell(sheet, "A4", "=1 2")
    expect Spreadsheet.get_value(sheet, "A4") to be "#VALUE!"
    set sheet to Spreadsheet.set_cell(sheet, "A5", "=1e3")
    expect Spreadsheet.get_value(sheet, "A5") to be 1000
end

test "dependencies: collect references and rectangular ranges"
    import Spreadsheet
    set parsed to Spreadsheet.parse_formula("=SUM(A1:B2)+C3")
    set found to Spreadsheet.collect_dependencies(parsed.rpn)
    expect found.refs to be ["C3"]
    expect length(found.ranges) to be 1
    expect found.ranges[0].start to be "A1"
    expect found.ranges[0].finish to be "B2"
    set positions to Spreadsheet.range_positions({start: "B2", finish: "A1"})
    expect length(positions) to be 4
    expect positions[0].row to be 0
    expect positions[0].col to be 0
    expect positions[3].row to be 1
    expect positions[3].col to be 1
    expect Spreadsheet.range_positions({start: "bad", finish: "A1"}) to be []
end

test "operators: arithmetic, concatenation and comparison semantics"
    import Spreadsheet
    expect Spreadsheet.apply_binary_operator("+", 2, 3) to be 5
    expect Spreadsheet.apply_binary_operator("-", 2, 3) to be -1
    expect Spreadsheet.apply_binary_operator("*", 2, 3) to be 6
    expect Spreadsheet.apply_binary_operator("/", 7, 2) to be 3.5
    expect Spreadsheet.apply_binary_operator("%", 7, 3) to be 1
    expect Spreadsheet.apply_binary_operator("^", 2, 10) to be 1024
    expect Spreadsheet.apply_binary_operator("&", "a", 2) to be "a2"
    expect Spreadsheet.apply_binary_operator("&", nothing, "x") to be "x"
    expect Spreadsheet.apply_binary_operator("=", 2, "2") to be yes
    expect Spreadsheet.apply_binary_operator("=", "a", "A") to be yes
    expect Spreadsheet.apply_binary_operator("<>", 2, 3) to be yes
    expect Spreadsheet.apply_binary_operator("<", 2, 3) to be yes
    expect Spreadsheet.apply_binary_operator(">", 2, 3) to be no
    expect Spreadsheet.apply_binary_operator("<=", 3, 3) to be yes
    expect Spreadsheet.apply_binary_operator(">=", 2, 3) to be no
    expect Spreadsheet.apply_unary_operator("u-", 5) to be -5
    expect Spreadsheet.apply_unary_operator("u+", "5") to be 5
    expect Spreadsheet.apply_binary_operator("/", 1, 0) to be "#DIV/0!"
    expect Spreadsheet.apply_binary_operator("%", 1, 0) to be "#DIV/0!"
    expect Spreadsheet.apply_binary_operator("+", "text", 1) to be "#VALUE!"
end

test "functions: aggregate numeric arguments and ranges"
    import Spreadsheet
    expect Spreadsheet.call_function("SUM", [1, 2, 3, 4]) to be 10
    expect Spreadsheet.call_function("SUM", [[1, 2], [3]]) to be 6
    expect Spreadsheet.call_function("SUM", [1, "2", nothing, "x"]) to be 3
    expect Spreadsheet.call_function("AVERAGE", [1, 2, 3, 4]) to be 2.5
    expect Spreadsheet.call_function("AVG", [2, 4]) to be 3
    expect Spreadsheet.call_function("AVERAGE", []) to be "#DIV/0!"
    expect Spreadsheet.call_function("MIN", [3, 1, 2]) to be 1
    expect Spreadsheet.call_function("MAX", [3, 1, 2]) to be 3
    expect Spreadsheet.call_function("MIN", []) to be 0
    expect Spreadsheet.call_function("PRODUCT", [2, 3, 4]) to be 24
    expect Spreadsheet.call_function("COUNT", [1, "2", "x", nothing, 3]) to be 3
    expect Spreadsheet.call_function("COUNTA", [1, "x", "", nothing, 3]) to be 3
    expect Spreadsheet.call_function("SUM", ["#DIV/0!"]) to be "#DIV/0!"
end

test "functions: math helpers validate arity and domains"
    import Spreadsheet
    expect Spreadsheet.call_function("ABS", [-5]) to be 5
    expect Spreadsheet.call_function("ROUND", [1.2345, 2]) to be 1.23
    expect Spreadsheet.call_function("ROUND", [1234, -2]) to be 1200
    expect Spreadsheet.call_function("FLOOR", [1.9]) to be 1
    expect Spreadsheet.call_function("CEIL", [1.1]) to be 2
    expect Spreadsheet.call_function("CEILING", [1.1]) to be 2
    expect Spreadsheet.call_function("SQRT", [9]) to be 3
    expect Spreadsheet.call_function("SQRT", [-1]) to be "#NUM!"
    expect Spreadsheet.call_function("POWER", [2, 8]) to be 256
    expect Spreadsheet.call_function("POW", [3, 2]) to be 9
    expect Spreadsheet.call_function("MOD", [7, 3]) to be 1
    expect Spreadsheet.call_function("MOD", [7, 0]) to be "#DIV/0!"
    expect Spreadsheet.call_function("ABS", [1, 2]) to be "#VALUE!"
    expect Spreadsheet.call_function("ABS", ["x"]) to be "#VALUE!"
end

test "functions: text helpers handle slicing, casing and concatenation"
    import Spreadsheet
    expect Spreadsheet.call_function("LEN", ["abc"]) to be 3
    expect Spreadsheet.call_function("LEN", [123]) to be 3
    expect Spreadsheet.call_function("UPPER", ["ab"]) to be "AB"
    expect Spreadsheet.call_function("LOWER", ["AB"]) to be "ab"
    expect Spreadsheet.call_function("TRIM", ["  hi  "]) to be "hi"
    expect Spreadsheet.call_function("CONCAT", ["a", 1, yes]) to be "a1TRUE"
    expect Spreadsheet.call_function("CONCATENATE", ["a", "b"]) to be "ab"
    expect Spreadsheet.call_function("LEFT", ["hello", 2]) to be "he"
    expect Spreadsheet.call_function("LEFT", ["hi", 9]) to be "hi"
    expect Spreadsheet.call_function("RIGHT", ["hello", 2]) to be "lo"
    expect Spreadsheet.call_function("MID", ["hello", 2, 3]) to be "ell"
    expect Spreadsheet.call_function("MID", ["hello", 1, 99]) to be "hello"
    expect Spreadsheet.call_function("LEFT", ["hello", -1]) to be "#VALUE!"
end

test "functions: logic, conditionals and error helpers"
    import Spreadsheet
    expect Spreadsheet.call_function("AND", [yes, 1, "x"]) to be yes
    expect Spreadsheet.call_function("AND", [yes, no]) to be no
    expect Spreadsheet.call_function("OR", [no, 0, ""]) to be no
    expect Spreadsheet.call_function("OR", [no, 1]) to be yes
    expect Spreadsheet.call_function("NOT", [no]) to be yes
    expect Spreadsheet.call_function("NOT", [""]) to be yes
    expect Spreadsheet.call_function("IF", [yes, 1, 2]) to be 1
    expect Spreadsheet.call_function("IF", [no, 1, 2]) to be 2
    expect Spreadsheet.call_function("IF", [no, 1]) to be no
    expect Spreadsheet.call_function("IFERROR", ["#DIV/0!", 0]) to be 0
    expect Spreadsheet.call_function("IFERROR", [5, 0]) to be 5
    expect Spreadsheet.call_function("ISBLANK", [nothing]) to be yes
    expect Spreadsheet.call_function("ISBLANK", [""]) to be yes
    expect Spreadsheet.call_function("ISBLANK", ["x"]) to be no
    expect Spreadsheet.call_function("TRUE", []) to be yes
    expect Spreadsheet.call_function("FALSE", []) to be no
    expect Spreadsheet.call_function("NOPE", []) to be "#NAME?"
    expect Spreadsheet.call_function("NOT", [yes, no]) to be "#VALUE!"
end

test "grid: empty sheet has default dimensions and no stored cells"
    import Spreadsheet
    set sheet to Spreadsheet.empty_sheet()
    expect sheet.name to be "Sheet1"
    expect sheet.rows to be 100
    expect sheet.cols to be 26
    expect length(sheet.cells) to be 0
    expect Spreadsheet.has_cell(sheet, "A1") to be no
    expect Spreadsheet.get_value(sheet, "A1") is nothing to be yes
    expect Spreadsheet.get_input(sheet, "A1") to be ""
    set custom to Spreadsheet.create_sheet(5, 3)
    expect custom.rows to be 5
    expect custom.cols to be 3
    set fallback to Spreadsheet.create_sheet("bad", 0)
    expect fallback.rows to be 100
    expect fallback.cols to be 26
end

test "grid: literal values are stored and resolved by reference"
    import Spreadsheet
    set sheet to Spreadsheet.empty_sheet()
    set sheet to Spreadsheet.set_cell(sheet, "A1", "10")
    set sheet to Spreadsheet.set_cell(sheet, "b2", "hello")
    set sheet to Spreadsheet.set_cell(sheet, "C3", "3.5")
    expect Spreadsheet.has_cell(sheet, "A1") to be yes
    expect Spreadsheet.get_input(sheet, "A1") to be "10"
    expect Spreadsheet.get_value(sheet, "A1") to be 10
    expect Spreadsheet.get_value(sheet, "B2") to be "hello"
    expect Spreadsheet.get_value(sheet, "C3") to be 3.5
    expect Spreadsheet.cell_value(sheet, "B2") to be "hello"
    set at to Spreadsheet.set_cell_at(sheet, 0, 4, "99")
    expect Spreadsheet.get_value(at, "E1") to be 99
    set ignored to Spreadsheet.set_cell(sheet, "not-a-ref", "1")
    expect length(ignored.cells) to be 3
end

test "grid: formulas evaluate over references with empty cells as zero"
    import Spreadsheet
    set sheet to Spreadsheet.empty_sheet()
    set sheet to Spreadsheet.set_cell(sheet, "A1", "10")
    set sheet to Spreadsheet.set_cell(sheet, "B1", "20")
    set sheet to Spreadsheet.set_cell(sheet, "C1", "=A1+B1")
    expect Spreadsheet.get_value(sheet, "C1") to be 30
    set sheet to Spreadsheet.set_cell(sheet, "C2", "=A2+1")
    expect Spreadsheet.get_value(sheet, "C2") to be 1
    set sheet to Spreadsheet.set_cell(sheet, "C3", "=A2&\"x\"")
    expect Spreadsheet.get_value(sheet, "C3") to be "x"
    set sheet to Spreadsheet.set_cell(sheet, "C4", "=A1/0")
    expect Spreadsheet.get_value(sheet, "C4") to be "#DIV/0!"
end

test "grid: formula ranges include literals, blanks and formula cells"
    import Spreadsheet
    set sheet to Spreadsheet.empty_sheet()
    set sheet to Spreadsheet.set_cell(sheet, "A1", "1")
    set sheet to Spreadsheet.set_cell(sheet, "A2", "2")
    set sheet to Spreadsheet.set_cell(sheet, "A3", "3")
    set sheet to Spreadsheet.set_cell(sheet, "B1", "=A1*10")
    set sheet to Spreadsheet.set_cell(sheet, "D1", "=SUM(A1:B3)")
    expect Spreadsheet.get_value(sheet, "B1") to be 10
    expect Spreadsheet.get_value(sheet, "D1") to be 16
    set sheet to Spreadsheet.set_cell(sheet, "D2", "=AVERAGE(A1:A3)")
    expect Spreadsheet.get_value(sheet, "D2") to be 2
end

test "topology: chains recalculate in dependency order"
    import Spreadsheet
    set sheet to Spreadsheet.empty_sheet()
    set sheet to Spreadsheet.set_cell(sheet, "A1", "1")
    set sheet to Spreadsheet.set_cell(sheet, "B1", "=A1+1")
    set sheet to Spreadsheet.set_cell(sheet, "C1", "=B1*2")
    expect Spreadsheet.get_value(sheet, "C1") to be 4
    set order to Spreadsheet.topological_order(sheet)
    expect order.order to be ["B1", "C1"]
    expect order.cycles to be []
    set sheet to Spreadsheet.set_cell(sheet, "A1", "5")
    expect Spreadsheet.get_value(sheet, "B1") to be 6
    expect Spreadsheet.get_value(sheet, "C1") to be 12
end

test "topology: forward references resolve before dependents"
    import Spreadsheet
    set sheet to Spreadsheet.empty_sheet()
    set sheet to Spreadsheet.set_cell(sheet, "A1", "=B1+1")
    set sheet to Spreadsheet.set_cell(sheet, "B1", "=C1+1")
    set sheet to Spreadsheet.set_cell(sheet, "C1", "1")
    expect Spreadsheet.get_value(sheet, "B1") to be 2
    expect Spreadsheet.get_value(sheet, "A1") to be 3
    set order to Spreadsheet.topological_order(sheet)
    expect order.order to be ["B1", "A1"]
end

test "topology: cycles are marked without blocking unrelated formulas"
    import Spreadsheet
    set sheet to Spreadsheet.empty_sheet()
    set sheet to Spreadsheet.set_cell(sheet, "A1", "=B1+1")
    set sheet to Spreadsheet.set_cell(sheet, "B1", "=A1+1")
    set sheet to Spreadsheet.set_cell(sheet, "D1", "=2+3")
    expect Spreadsheet.get_value(sheet, "A1") to be "#CYCLE!"
    expect Spreadsheet.get_value(sheet, "B1") to be "#CYCLE!"
    expect Spreadsheet.get_value(sheet, "D1") to be 5
    set order to Spreadsheet.topological_order(sheet)
    expect order.order to be ["D1"]
    expect order.cycles to be ["A1", "B1"]
end

test "topology: self reference is a cycle"
    import Spreadsheet
    set sheet to Spreadsheet.empty_sheet()
    set sheet to Spreadsheet.set_cell(sheet, "A1", "=A1+1")
    expect Spreadsheet.get_value(sheet, "A1") to be "#CYCLE!"
    set order to Spreadsheet.topological_order(sheet)
    expect order.cycles to be ["A1"]
end

test "topology: parse failures produce a parse error value"
    import Spreadsheet
    set sheet to Spreadsheet.empty_sheet()
    set sheet to Spreadsheet.set_cell(sheet, "A1", "=(1+2")
    expect Spreadsheet.get_value(sheet, "A1") to be "#PARSE!"
    set cell to Spreadsheet.get_cell(sheet, "A1")
    expect cell.parse_ok to be no
    set sheet to Spreadsheet.set_cell(sheet, "A1", "=1+2")
    expect Spreadsheet.get_value(sheet, "A1") to be 3
end

test "grid: clearing a cell removes it and recalculates dependents"
    import Spreadsheet
    set sheet to Spreadsheet.empty_sheet()
    set sheet to Spreadsheet.set_cell(sheet, "A1", "4")
    set sheet to Spreadsheet.set_cell(sheet, "B1", "=A1*2")
    expect Spreadsheet.get_value(sheet, "B1") to be 8
    set cleared to Spreadsheet.clear_cell(sheet, "A1")
    expect Spreadsheet.has_cell(cleared, "A1") to be no
    expect Spreadsheet.get_value(cleared, "B1") to be 0
    set same to Spreadsheet.clear_cell(cleared, "missing")
    expect length(same.cells) to be 1
end

test "grid: used bounds track the non-empty rectangle"
    import Spreadsheet
    set sheet to Spreadsheet.empty_sheet()
    set empty_bounds to Spreadsheet.used_bounds(sheet)
    expect empty_bounds.max_row to be -1
    expect empty_bounds.rows to be 0
    set sheet to Spreadsheet.set_cell(sheet, "B2", "1")
    set sheet to Spreadsheet.set_cell(sheet, "D4", "2")
    set sheet to Spreadsheet.set_cell(sheet, "A1", "   ")
    set bounds to Spreadsheet.used_bounds(sheet)
    expect bounds.min_row to be 1
    expect bounds.max_row to be 3
    expect bounds.min_col to be 1
    expect bounds.max_col to be 3
    expect bounds.rows to be 3
    expect bounds.cols to be 3
end

test "csv: export writes value rows and quotes special text"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(2, 4)
    set sheet to Spreadsheet.set_cell(sheet, "A1", "1")
    set sheet to Spreadsheet.set_cell(sheet, "B1", "hello")
    set sheet to Spreadsheet.set_cell(sheet, "C1", "a,b")
    set sheet to Spreadsheet.set_cell(sheet, "D1", "say \"hi\"")
    set sheet to Spreadsheet.set_cell(sheet, "A2", "line1\nline2")
    expect Spreadsheet.export_csv(sheet) to be "1,hello,\"a,b\",\"say \"\"hi\"\"\"\n\"line1\nline2\",,,"
end

test "csv: export can emit formulas or a bounded range"
    import Spreadsheet
    set sheet to Spreadsheet.empty_sheet()
    set sheet to Spreadsheet.set_cell(sheet, "A1", "1")
    set sheet to Spreadsheet.set_cell(sheet, "B1", "=A1+1")
    expect Spreadsheet.export_csv(sheet) to be "1,2"
    expect Spreadsheet.export_csv_options(sheet, {formulas: yes}) to be "1,'=A1+1"
    set sheet to Spreadsheet.set_cell(sheet, "B2", "9")
    expect Spreadsheet.export_csv_options(sheet, {start_ref: "A1", end_ref: "B2"}) to be "1,2\n,9"
    expect Spreadsheet.export_csv_options(sheet, {start_ref: "B2", end_ref: "A1"}) is nothing to be yes
    expect Spreadsheet.export_csv(Spreadsheet.empty_sheet()) to be ""
end

test "csv: load parses literals and formulas only with explicit opt-in"
    import Spreadsheet
    set safe to Spreadsheet.load_csv("1,2\n=A1+B1,hello\n,3\n")
    expect Spreadsheet.get_value(safe, "A1") to be 1
    expect Spreadsheet.get_value(safe, "B1") to be 2
    expect Spreadsheet.get_value(safe, "A2") to be "=A1+B1"
    expect Spreadsheet.get_value(safe, "B2") to be "hello"
    expect Spreadsheet.has_cell(safe, "A3") to be no
    expect Spreadsheet.get_value(safe, "B3") to be 3
    set opted to Spreadsheet.load_csv_status_options("1,2\n=A1+B1,hello\n,3\n", {formulas: yes})
    expect opted.ok to be yes
    expect Spreadsheet.get_value(opted.sheet, "A2") to be 3
    expect Spreadsheet.get_value(opted.sheet, "B2") to be "hello"
    expect Spreadsheet.has_cell(opted.sheet, "A3") to be no
    expect Spreadsheet.get_value(opted.sheet, "B3") to be 3
end

test "csv: write and read round trip through a file"
    import Spreadsheet
    set path to "tests/spreadsheet_roundtrip.csv"
    set sheet to Spreadsheet.empty_sheet()
    set sheet to Spreadsheet.set_cell(sheet, "A1", "5")
    set sheet to Spreadsheet.set_cell(sheet, "B1", "=A1*2")
    expect Spreadsheet.write_csv(sheet, path) to be path
    set loaded to Spreadsheet.read_csv(path)
    expect Spreadsheet.get_value(loaded, "A1") to be 5
    expect Spreadsheet.get_value(loaded, "B1") to be 10
    files.delete(path)
end

test "render: draws headers, row numbers and cell values"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(2, 2)
    set sheet to Spreadsheet.set_cell(sheet, "A1", "1")
    set sheet to Spreadsheet.set_cell(sheet, "B1", "2")
    set rendered to Spreadsheet.render_sheet(sheet, {})
    set lines to text.split(rendered, "\n")
    expect length(lines) to be 3
    expect lines[0] to be "   A   | B  "
    expect lines[1] to be " 1 1   | 2  "
    expect lines[2] to be " 2     |    "
    expect text.contains(rendered, "A") to be yes
    expect text.contains(rendered, "B") to be yes
end

test "render: honours dimensions, cursor and truncation"
    import Spreadsheet
    set sheet to Spreadsheet.empty_sheet()
    set sheet to Spreadsheet.set_cell(sheet, "A1", "abcdefghij")
    set sheet to Spreadsheet.set_cell(sheet, "C2", "far")
    set rendered to Spreadsheet.render_sheet(sheet, {width: 1, height: 1, max_width: 6})
    expect text.contains(rendered, "abc...") to be yes
    expect text.contains(rendered, "far") to be no
    set wide to Spreadsheet.render_sheet(sheet, {width: 3, height: 2})
    expect text.contains(wide, "A") to be yes
    expect text.contains(wide, "C") to be yes
    set cursored to Spreadsheet.render_sheet(sheet, {width: 1, height: 2, cursor_row: 1})
    expect text.contains(cursored, ">2") to be yes
    expect Spreadsheet.render(sheet) to be Spreadsheet.render_sheet(sheet, {})
end

test "render: sanitizes control characters and truncates at boundaries"
    import Spreadsheet
    expect Spreadsheet.display_cell("a\nb\tc\rd") to be "a b c d"
    expect Spreadsheet.truncate_display("abcdefgh", 6) to be "abc..."
    expect Spreadsheet.truncate_display("abc", 8) to be "abc"
    expect Spreadsheet.truncate_display("abcdef", 3) to be "abc"
    expect Spreadsheet.truncate_display("abcdef", 0) to be ""
    expect Spreadsheet.pad_display("ab", 4) to be "ab  "
end

test "tui: state starts at A1 and movement clamps to the sheet"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(5, 4)
    set state to Spreadsheet.initial_state(sheet)
    expect state.cursor_row to be 0
    expect state.cursor_col to be 0
    expect state.offset_row to be 0
    expect state.offset_col to be 0
    expect state.page_rows to be 10
    expect state.page_cols to be 6
    expect state.running to be yes
    set moved to Spreadsheet.move_state(state, 100, 100)
    expect moved.cursor_row to be 4
    expect moved.cursor_col to be 3
    set returned to Spreadsheet.move_state(moved, -100, -100)
    expect returned.cursor_row to be 0
    expect returned.cursor_col to be 0
end

test "tui: scrolling keeps the cursor visible"
    import Spreadsheet
    set sheet to Spreadsheet.create_sheet(20, 20)
    set state to Spreadsheet.initial_state(sheet)
    set state.page_rows to 3
    set state.page_cols to 2
    set state to Spreadsheet.move_state(state, 10, 5)
    expect state.cursor_row to be 10
    expect state.offset_row to be 8
    expect state.cursor_col to be 5
    expect state.offset_col to be 4
    set state to Spreadsheet.move_state(state, -8, -4)
    expect state.cursor_row to be 2
    expect state.offset_row to be 2
    expect state.cursor_col to be 1
    expect state.offset_col to be 1
end

test "tui: goto and cell edit commands update the selected cell"
    import Spreadsheet
    set state to Spreadsheet.initial_state(Spreadsheet.empty_sheet())
    set state to Spreadsheet.goto_state(state, "B2")
    expect state.cursor_row to be 1
    expect state.cursor_col to be 1
    expect text.contains(state.message, "B2") to be yes
    set invalid to Spreadsheet.goto_state(state, "nope")
    expect text.contains(invalid.message, "Invalid reference") to be yes
    expect invalid.cursor_row to be 1
    set state to Spreadsheet.set_state_cell(state, "42")
    expect Spreadsheet.get_value(state.sheet, "B2") to be 42
    expect text.contains(state.message, "Set B2") to be yes
    set state to Spreadsheet.clear_state_cell(state)
    expect Spreadsheet.has_cell(state.sheet, "B2") to be no
    expect text.contains(state.message, "Cleared B2") to be yes
end

test "tui: commands move, set, clear, help and quit"
    import Spreadsheet
    set state to Spreadsheet.initial_state(Spreadsheet.create_sheet(5, 5))
    set state to Spreadsheet.apply_command(state, "")
    expect state.cursor_row to be 0
    set state to Spreadsheet.apply_command(state, "down")
    expect state.cursor_row to be 1
    set state to Spreadsheet.apply_command(state, "j")
    expect state.cursor_row to be 2
    set state to Spreadsheet.apply_command(state, "right")
    expect state.cursor_col to be 1
    set state to Spreadsheet.apply_command(state, "l")
    expect state.cursor_col to be 2
    set state to Spreadsheet.apply_command(state, "move up 2")
    expect state.cursor_row to be 0
    set state to Spreadsheet.apply_command(state, "move left")
    expect state.cursor_col to be 1
    set state to Spreadsheet.apply_command(state, "goto C3")
    expect state.cursor_row to be 2
    expect state.cursor_col to be 2
    set state to Spreadsheet.apply_command(state, "set hello world")
    expect Spreadsheet.get_value(state.sheet, "C3") to be "hello world"
    set state to Spreadsheet.apply_command(state, "clear")
    expect Spreadsheet.has_cell(state.sheet, "C3") to be no
    set state to Spreadsheet.apply_command(state, "help")
    expect text.contains(state.message, "Commands") to be yes
    set state to Spreadsheet.apply_command(state, "bogus")
    expect text.contains(state.message, "Unknown command") to be yes
    set state to Spreadsheet.apply_command(state, "quit")
    expect state.running to be no
end

test "tui: command errors and render state are readable"
    import Spreadsheet
    set state to Spreadsheet.initial_state(Spreadsheet.empty_sheet())
    set state to Spreadsheet.apply_command(state, "move nowhere")
    expect text.contains(state.message, "Unknown direction") to be yes
    set state to Spreadsheet.apply_command(state, "goto")
    expect text.contains(state.message, "goto needs") to be yes
    set state to Spreadsheet.apply_command(state, "set")
    expect text.contains(state.message, "set needs") to be yes
    set state to Spreadsheet.apply_command(state, "export")
    expect text.contains(state.message, "export needs") to be yes
    set state to Spreadsheet.apply_command(state, "import")
    expect text.contains(state.message, "import needs") to be yes
    set state to Spreadsheet.apply_command(state, "render")
    expect text.contains(state.message, "Cell A1") to be yes
end

test "tui: import and export commands persist through the sheet"
    import Spreadsheet
    set path to "tests/spreadsheet_tui.csv"
    files.write(path, "3,4\n=A1+B1,ok\n")
    set state to Spreadsheet.initial_state(Spreadsheet.empty_sheet())
    set state to Spreadsheet.apply_command(state, "import " + path)
    expect Spreadsheet.get_value(state.sheet, "A2") to be "=A1+B1"
    set state to Spreadsheet.apply_command(state, "goto B2")
    set state to Spreadsheet.apply_command(state, "set done")
    set out_path to "tests/spreadsheet_tui_out.csv"
    set state to Spreadsheet.apply_command(state, "export " + out_path)
    expect files.exists(out_path) to be yes
    expect files.read(out_path) to be "3,4\n'=A1+B1,done"
    files.delete(path)
    files.delete(out_path)
end

test "cli: argument parsing reads every supported flag"
    import Spreadsheet
    set options to Spreadsheet.parse_arguments([])
    expect options.path is nothing to be yes
    expect options.export_path is nothing to be yes
    expect options.interactive to be no
    expect options.help to be no
    expect options.width to be 6
    expect options.height to be 10
    expect options.sets to be []
    expect options.error is nothing to be yes
    set parsed to Spreadsheet.parse_arguments(["data.csv", "-i", "--export", "out.csv", "--width", "3", "--height=4", "--set", "A1=1", "--set=B2==A1+1"])
    expect parsed.error is nothing to be yes
    expect parsed.path to be "data.csv"
    expect parsed.interactive to be yes
    expect parsed.export_path to be "out.csv"
    expect parsed.width to be 3
    expect parsed.height to be 4
    expect length(parsed.sets) to be 2
    expect parsed.sets[0].ref to be "A1"
    expect parsed.sets[0].input to be "1"
    expect parsed.sets[1].ref to be "B2"
    expect parsed.sets[1].input to be "=A1+1"
    set help to Spreadsheet.parse_arguments(["-h"])
    expect help.help to be yes
    set inline to Spreadsheet.parse_arguments(["--export=x.csv", "--width=9"])
    expect inline.export_path to be "x.csv"
    expect inline.width to be 9
end

test "cli: argument errors describe the offending option"
    import Spreadsheet
    expect Spreadsheet.parse_arguments(["--export"]).error to be "--export needs a file path."
    expect Spreadsheet.parse_arguments(["--width"]).error to be "--width needs a number."
    expect Spreadsheet.parse_arguments(["--height"]).error to be "--height needs a number."
    expect Spreadsheet.parse_arguments(["--set"]).error to be "--set needs REF=VALUE."
    expect Spreadsheet.parse_arguments(["--set", "A1"]).error to be "Assignment needs REF=VALUE."
    expect Spreadsheet.parse_arguments(["--set", "NOPE=1"]).error to be "Invalid cell reference: NOPE"
    expect Spreadsheet.parse_arguments(["--nope"]).error to be "Unknown option: --nope"
    expect Spreadsheet.parse_arguments(["a.csv", "b.csv"]).error to be "Unexpected argument: b.csv"
end

test "cli: assignment and integer helpers"
    import Spreadsheet
    set assignment to Spreadsheet.parse_assignment("A1=5")
    expect assignment.ok to be yes
    expect assignment.ref to be "A1"
    expect assignment.input to be "5"
    set formula to Spreadsheet.parse_assignment("b2==A1+1")
    expect formula.ref to be "B2"
    expect formula.input to be "=A1+1"
    expect Spreadsheet.parse_assignment("A1").ok to be no
    expect Spreadsheet.parse_positive_integer("5", 7) to be 5
    expect Spreadsheet.parse_positive_integer("2.9", 7) to be 2
    expect Spreadsheet.parse_positive_integer("0", 7) to be 7
    expect Spreadsheet.parse_positive_integer("-3", 7) to be 7
    expect Spreadsheet.parse_positive_integer("bad", 7) to be 7
end

test "cli: usage text names the key options and formula examples"
    import Spreadsheet
    set help to Spreadsheet.usage()
    expect text.contains(help, "--interactive") to be yes
    expect text.contains(help, "--export") to be yes
    expect text.contains(help, "--set") to be yes
    expect text.contains(help, "--width") to be yes
    expect text.contains(help, "SUM") to be yes
    expect text.contains(help, "goto") to be yes
end

test "integration: a full workbook imports, links, recalculates and exports"
    import Spreadsheet
    set path to "tests/spreadsheet_integration_in.csv"
    set out_path to "tests/spreadsheet_integration_out.csv"
    files.write(path, "item,qty,price\nwidget,2,3.5\ngadget,4,1.25\n")
    set sheet to Spreadsheet.read_csv(path)
    set sheet to Spreadsheet.set_cell(sheet, "D1", "line total")
    set sheet to Spreadsheet.set_cell(sheet, "D2", "=B2*C2")
    set sheet to Spreadsheet.set_cell(sheet, "D3", "=B3*C3")
    set sheet to Spreadsheet.set_cell(sheet, "B4", "=SUM(D2:D3)")
    expect Spreadsheet.get_value(sheet, "D2") to be 7
    expect Spreadsheet.get_value(sheet, "D3") to be 5
    expect Spreadsheet.get_value(sheet, "B4") to be 12
    set sheet to Spreadsheet.set_cell(sheet, "C2", "10")
    expect Spreadsheet.get_value(sheet, "D2") to be 20
    expect Spreadsheet.get_value(sheet, "B4") to be 25
    Spreadsheet.write_csv(sheet, out_path)
    set reloaded to Spreadsheet.read_csv(out_path)
    expect Spreadsheet.get_value(reloaded, "D2") to be 20
    expect Spreadsheet.get_value(reloaded, "B4") to be 25
    files.delete(path)
    files.delete(out_path)
end
