// Btop-rb entry point. The implementation lives in src/modules/btop_core.rb.
import btop_core
set entry_result to btop_core.main()
btop_core.exit_code(entry_result)
