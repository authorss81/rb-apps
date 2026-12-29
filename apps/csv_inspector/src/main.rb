import sys
import CsvInspector

set main_result to CsvInspector.main(sys.argv())
if main_result.ok is not yes then
    sys.exit(main_result.exit_code)
end
