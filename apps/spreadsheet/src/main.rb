import Spreadsheet

// Redblue has no process-exit API, so a failed command is returned by main and
// turned into a nonzero process status with a deliberate assertion here.
set cli_result to Spreadsheet.main(sys.argv())
if cli_result.ok is no then
    assert("spreadsheet failed: " + cli_result.error, "spreadsheet succeeded")
end
