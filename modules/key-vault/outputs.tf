# ========================================
# OUTPUTS: KEY VAULT MODULE
# ========================================

output "id" {
  description = "ID du Key Vault"
  value       = azurerm_key_vault.main.id
}

output "name" {
  description = "Nom du Key Vault"
  value       = azurerm_key_vault.main.name
}

output "vault_uri" {
  description = "URI du Key Vault"
  value       = azurerm_key_vault.main.vault_uri
}

output "db_password_secret_id" {
  description = "ID du secret db-password"
  value       = azurerm_key_vault_secret.db_password.id
}

output "db_password_secret_name" {
  description = "Nom du secret db-password"
  value       = azurerm_key_vault_secret.db_password.name
}

output "api_key_secret_id" {
  description = "ID du secret api-key"
  value       = azurerm_key_vault_secret.api_key.id
}

output "api_key_secret_name" {
  description = "Nom du secret api-key"
  value       = azurerm_key_vault_secret.api_key.name
}