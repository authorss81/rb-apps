// app-bandwhich entry point. The implementation lives in src/modules/bandwhich_core.rb.
import bandwhich_core
set ab_result to bandwhich_core.main(sys.argv())
if ab_result is not nothing then
    if ab_result.exit_code is not 0 then
        assert("app-bandwhich exited with status " + to_text(ab_result.exit_code), "app-bandwhich exited with status 0")
    end
end
