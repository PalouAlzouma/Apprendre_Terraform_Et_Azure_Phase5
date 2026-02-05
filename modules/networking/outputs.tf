# ========================================
# OUTPUTS: NETWORKING MODULE
# ========================================

output "vnet_id" {
  description = "ID du Virtual Network"
  value       = azurerm_virtual_network.main.id
}

output "vnet_name" {
  description = "Nom du Virtual Network"
  value       = azurerm_virtual_network.main.name
}

output "subnet_vms_id" {
  description = "ID du subnet VMs"
  value       = azurerm_subnet.vms.id
}

output "subnet_private_endpoints_id" {
  description = "ID du subnet Private Endpoints"
  value       = azurerm_subnet.private_endpoints.id
}

output "subnet_bastion_id" {
  description = "ID du subnet Bastion"
  value       = azurerm_subnet.bastion.id
}

output "nsg_vms_id" {
  description = "ID du NSG VMs"
  value       = azurerm_network_security_group.vms.id
}

output "nsg_private_endpoints_id" {
  description = "ID du NSG Private Endpoints"
  value       = azurerm_network_security_group.private_endpoints.id
}

output "nsg_bastion_id" {
  description = "ID du NSG Bastion"
  value       = azurerm_network_security_group.bastion.id
}