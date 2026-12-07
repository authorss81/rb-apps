// app-bat entry point. The implementation lives in src/modules/app_bat_core.rb.
import app_bat_core

set ab_run to app_bat_core.bat_main(sys.argv())
if ab_run.ok is no then
    to_number("app-bat: " + ab_run.message)
end
