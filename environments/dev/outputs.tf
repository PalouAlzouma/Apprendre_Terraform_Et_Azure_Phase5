# ========================================
# OUTPUTS: DEV ENVIRONMENT
# ========================================

# ========================================
# RESOURCE GROUP
# ========================================

output "resource_group_name" {
  description = "Nom du Resource Group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_id" {
  description = "ID du Resource Group"
  value       = azurerm_resource_group.main.id
}

# ========================================
# NETWORKING
# ========================================

output "vnet_id" {
  description = "ID du VNet"
  value       = module.networking.vnet_id
}

output "vnet_name" {
  description = "Nom du VNet"
  value       = module.networking.vnet_name
}

# ========================================
# MANAGED IDENTITY
# ========================================

output "managed_identity_id" {
  description = "ID de la Managed Identity"
  value       = module.managed_identity.id
}

output "managed_identity_principal_id" {
  description = "Principal ID de la Managed Identity"
  value       = module.managed_identity.principal_id
}

output "managed_identity_client_id" {
  description = "Client ID de la Managed Identity"
  value       = module.managed_identity.client_id
}

# ========================================
# KEY VAULT
# ========================================

output "key_vault_id" {
  description = "ID du Key Vault"
  value       = module.key_vault.id
}

output "key_vault_name" {
  description = "Nom du Key Vault"
  value       = module.key_vault.name
}

output "key_vault_uri" {
  description = "URI du Key Vault"
  value       = module.key_vault.vault_uri
}

# ========================================
# PRIVATE ENDPOINTS
# ========================================

output "private_endpoint_keyvault_ip" {
  description = "IP privée du Private Endpoint Key Vault"
  value       = module.private_endpoint_keyvault.private_ip_address
}

output "private_endpoint_storage_ip" {
  description = "IP privée du Private Endpoint Storage"
  value       = module.private_endpoint_storage.private_ip_address
}

# ========================================
# STORAGE
# ========================================

output "storage_account_id" {
  description = "ID du Storage Account"
  value       = module.storage.id
}

output "storage_account_name" {
  description = "Nom du Storage Account"
  value       = module.storage.name
}

output "storage_containers" {
  description = "Liste des containers créés"
  value       = module.storage.container_names
}

# ========================================
# COMPUTE
# ========================================

output "vm_id" {
  description = "ID de la VM"
  value       = module.compute.vm_id
}

output "vm_name" {
  description = "Nom de la VM"
  value       = module.compute.vm_name
}

output "vm_private_ip" {
  description = "IP privée de la VM"
  value       = module.compute.private_ip_address
}

output "vm_admin_username" {
  description = "Nom d'utilisateur admin"
  value       = module.compute.admin_username
}

# ========================================
# BASTION
# ========================================

output "bastion_id" {
  description = "ID du Bastion"
  value       = module.bastion.bastion_id
}

output "bastion_name" {
  description = "Nom du Bastion"
  value       = module.bastion.bastion_name
}

output "bastion_dns_name" {
  description = "DNS du Bastion"
  value       = module.bastion.bastion_dns_name
}

output "bastion_public_ip" {
  description = "IP publique du Bastion"
  value       = module.bastion.public_ip_address
}