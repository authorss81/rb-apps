// app-delta entry point. The implementation lives in src/modules/.
import app_delta_util
import app_delta_diff
import app_delta_render
import app_delta_cli

set ad_run to app_delta_cli.dc_main(sys.argv())
if ad_run.ok is no then
    to_number("app-delta: exit " + to_text(ad_run.status))
end
