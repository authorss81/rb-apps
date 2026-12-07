import PassManager
set t_vault to PassManager.new_vault_with_salt("master", "00112233445566778899aabbccddeeff", 4)
set t_i to 0
while t_i < 5
    set t_added to PassManager.vault_add(t_vault, "master", {name: "e" + to_text(t_i), username: "u", password: "p", notes: ""})
    set t_vault to t_added.vault
    set t_i to t_i + 1
end
say length(t_vault.entries)
set t_dup to PassManager.vault_duplicate(t_vault, "master", "e0", "e0-copy")
say t_dup.ok
say length(t_dup.vault.entries)
