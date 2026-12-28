// app-goaccess entry point. The implementation lives in src/modules/goaccess_core.rb.
import sys
import goaccess_core
set gov_result to goaccess_core.main(sys.argv())
set gov_exit_code to goaccess_core.exit_code_for(gov_result)
if gov_exit_code is not 0 then
    sys.exit(gov_exit_code)
end
