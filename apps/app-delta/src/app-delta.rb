// app-delta entry point. The implementation lives in src/modules/.
import app_delta_util
import app_delta_diff
import app_delta_render
import app_delta_cli

set ad_run to app_delta_cli.dc_main(sys.argv())
if ad_run.ok is no then
    // Redblue has no process-exit API, so a deliberate assertion turns the
    // recorded error into a nonzero process status for CLI callers.
    assert("app-delta exited with status " + to_text(ad_run.status), "app-delta exited successfully")
end
