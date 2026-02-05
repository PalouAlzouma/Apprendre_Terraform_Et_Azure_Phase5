# ========================================
# OUTPUTS: BASTION MODULE
# ========================================

output "bastion_id" {
  description = "ID d'Azure Bastion"
  value       = azurerm_bastion_host.main.id
}

output "bastion_name" {
  description = "Nom d'Azure Bastion"
  value       = azurerm_bastion_host.main.name
}

output "bastion_dns_name" {
  description = "Nom DNS d'Azure Bastion"
  value       = azurerm_bastion_host.main.dns_name
}

output "public_ip_address" {
  description = "Adresse IP publique du Bastion"
  value       = azurerm_public_ip.bastion.ip_address
}

output "public_ip_fqdn" {
  description = "FQDN de l'IP publique"
  value       = azurerm_public_ip.bastion.fqdn
}