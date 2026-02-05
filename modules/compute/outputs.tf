# ========================================
# OUTPUTS: COMPUTE MODULE
# ========================================

output "vm_id" {
  description = "ID de la VM"
  value       = azurerm_linux_virtual_machine.vm.id
}

output "vm_name" {
  description = "Nom de la VM"
  value       = azurerm_linux_virtual_machine.vm.name
}

output "private_ip_address" {
  description = "Adresse IP privée de la VM"
  value       = azurerm_network_interface.vm.private_ip_address
}

output "public_ip_address" {
  description = "Adresse IP publique de la VM (si activée)"
  value       = var.enable_public_ip ? azurerm_public_ip.vm[0].ip_address : null
}

output "network_interface_id" {
  description = "ID de la Network Interface"
  value       = azurerm_network_interface.vm.id
}

output "admin_username" {
  description = "Nom d'utilisateur admin"
  value       = var.admin_username
}