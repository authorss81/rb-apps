// app-zoxide entry point. The implementation lives in
// src/modules/app_zoxide_core.rb.
import app_zoxide_core
set zx_entry to app_zoxide_core.entrypoint(sys.argv())
if zx_entry.exit_code is not 0 then
    sys.exit(zx_entry.exit_code)
end
