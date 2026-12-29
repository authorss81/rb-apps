// app-zoxide entry point. The implementation lives in
// src/modules/app_zoxide_core.rb.
import app_zoxide_core
set zx_result to app_zoxide_core.main(sys.argv())
set zx_exit_code to app_zoxide_core.exit_status(zx_result)
if zx_exit_code is not 0 then
    sys.exit(zx_exit_code)
end
