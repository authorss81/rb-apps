import PassManager
set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 5000)
say t_vault.version
say t_vault.check
set t_check to PassManager.check_vault(t_vault, "master")
say t_check.ok
say t_check.error
