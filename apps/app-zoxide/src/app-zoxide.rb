// app-zoxide entry point. The implementation lives in
// src/modules/app_zoxide_core.rb.
import app_zoxide_core
set zx_result to app_zoxide_core.main(sys.argv())
if zx_result.ok is no then
    // Redblue has no process-exit API, so a deliberate assertion turns the
    // recorded error status into a nonzero process status for CLI callers.
    assert("app-zoxide exited with status " + to_text(zx_result.exit_code), "app-zoxide exited successfully")
end
