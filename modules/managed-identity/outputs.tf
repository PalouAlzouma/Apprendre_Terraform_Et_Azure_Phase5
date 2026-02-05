# ========================================
# OUTPUTS: MANAGED IDENTITY MODULE
# ========================================

output "id" {
  description = "ID de la Managed Identity"
  value       = azurerm_user_assigned_identity.main.id
}

output "principal_id" {
  description = "Principal ID (Object ID) de la Managed Identity"
  value       = azurerm_user_assigned_identity.main.principal_id
}

output "client_id" {
  description = "Client ID de la Managed Identity"
  value       = azurerm_user_assigned_identity.main.client_id
}

output "name" {
  description = "Nom de la Managed Identity"
  value       = azurerm_user_assigned_identity.main.name
}