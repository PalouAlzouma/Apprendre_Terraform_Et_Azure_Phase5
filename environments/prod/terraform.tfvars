# ========================================
# TERRAFORM VARIABLES: PROD
# ========================================

environment = "prod"
location    = "francecentral"

tags = {
  Environment = "prod"
  Project     = "phase5-security"
  ManagedBy   = "terraform"
  Owner       = "Palou"
  Criticality = "High"
}

resource_group_name = "rg-security-prod"

vnet_name                     = "vnet-security-prod"
vnet_address_space            = "10.2.0.0/16"
subnet_vms_address_prefix     = "10.2.1.0/24"
subnet_pe_address_prefix      = "10.2.2.0/24"
subnet_bastion_address_prefix = "10.2.3.0/27"

managed_identity_name = "id-security-vms-prod"

# IMPORTANT: Le nom doit être globalement unique
# Remplacer 'xxxxx' par un suffixe unique (ex: vos initiales + chiffres)

key_vault_name             = "kv-security-prod-xxxxx"
key_vault_sku              = "premium"
key_vault_soft_delete_days = 90
key_vault_purge_protection = true

# IMPORTANT: Le nom doit être globalement unique, 3-24 caractères, minuscules

storage_account_name     = "stsecurityprodxxxxx"
storage_replication_type = "GRS"

vm_name              = "vm-security-prod"
vm_size              = "Standard_D8s_v6"
admin_username       = "azureuser"
os_disk_storage_type = "Premium_LRS"

bastion_name = "bastion-security-prod"
bastion_sku  = "Standard"
