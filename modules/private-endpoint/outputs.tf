# ========================================
# OUTPUTS: PRIVATE ENDPOINT MODULE
# ========================================

output "private_endpoint_id" {
  description = "ID du Private Endpoint"
  value       = azurerm_private_endpoint.main.id
}

output "private_endpoint_name" {
  description = "Nom du Private Endpoint"
  value       = azurerm_private_endpoint.main.name
}

output "private_ip_address" {
  description = "Adresse IP privée du Private Endpoint"
  value       = azurerm_private_endpoint.main.private_service_connection[0].private_ip_address
}

output "private_dns_zone_id" {
  description = "ID de la Private DNS Zone"
  value       = azurerm_private_dns_zone.main.id
}

output "private_dns_zone_name" {
  description = "Nom de la Private DNS Zone"
  value       = azurerm_private_dns_zone.main.name
}