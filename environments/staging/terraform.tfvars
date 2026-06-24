# ========================================
# TERRAFORM VARIABLES: STAGING
# ========================================

environment = "staging"
location    = "francecentral"

tags = {
  Environment = "staging"
  Project     = "phase5-security"
  ManagedBy   = "terraform"
  Owner       = "Palou"
}

resource_group_name = "rg-security-staging"

vnet_name                     = "vnet-security-staging"
vnet_address_space            = "10.1.0.0/16"
subnet_vms_address_prefix     = "10.1.1.0/24"
subnet_pe_address_prefix      = "10.1.2.0/24"
subnet_bastion_address_prefix = "10.1.3.0/27"

managed_identity_name = "id-security-vms-staging"

# IMPORTANT: Le nom doit être globalement unique
# Remplacer 'xxxxx' par un suffixe unique (ex: vos initiales + chiffres)

key_vault_name             = "kv-security-stg-xxxxx"
key_vault_sku              = "standard"
key_vault_soft_delete_days = 90
key_vault_purge_protection = true

# IMPORTANT: Le nom doit être globalement unique, 3-24 caractères, minuscules

storage_account_name     = "stsecuritystgxxxxx"
storage_replication_type = "LRS"

vm_name              = "vm-security-staging"
vm_size              = "Standard_D4s_v6"
admin_username       = "azureuser"
os_disk_storage_type = "StandardSSD_LRS"

bastion_name = "bastion-security-staging"
bastion_sku  = "Basic"
