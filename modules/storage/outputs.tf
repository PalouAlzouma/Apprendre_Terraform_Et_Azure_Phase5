# ========================================
# OUTPUTS: STORAGE MODULE
# ========================================

output "id" {
  description = "ID du Storage Account"
  value       = azurerm_storage_account.main.id
}

output "name" {
  description = "Nom du Storage Account"
  value       = azurerm_storage_account.main.name
}

output "primary_blob_endpoint" {
  description = "Endpoint principal pour Blob Storage"
  value       = azurerm_storage_account.main.primary_blob_endpoint
}

output "primary_connection_string" {
  description = "Connection string primaire"
  value       = azurerm_storage_account.main.primary_connection_string
  sensitive   = true
}

output "primary_access_key" {
  description = "Clé d'accès primaire"
  value       = azurerm_storage_account.main.primary_access_key
  sensitive   = true
}

output "container_names" {
  description = "Liste des containers créés"
  value       = [for c in azurerm_storage_container.containers : c.name]
}