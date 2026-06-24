# ========================================
# TERRAFORM VARIABLES: DEV
# ========================================

# ========================================
# GENERAL
# ========================================

environment = "dev"
location    = "francecentral"

tags = {
  Environment = "dev"
  Project     = "phase5-security"
  ManagedBy   = "terraform"
  Owner       = "Palou"
}

# ========================================
# RESOURCE GROUP
# ========================================

resource_group_name = "rg-security-dev"

# ========================================
# NETWORKING
# ========================================

vnet_name                     = "vnet-security-dev"
vnet_address_space            = "10.0.0.0/16"
subnet_vms_address_prefix     = "10.0.1.0/24"
subnet_pe_address_prefix      = "10.0.2.0/24"
subnet_bastion_address_prefix = "10.0.3.0/27"

# ========================================
# MANAGED IDENTITY
# ========================================

managed_identity_name = "id-security-vms-dev"

# ========================================
# KEY VAULT
# ========================================
# IMPORTANT: Le nom doit être globalement unique
# Remplacer 'xxxxx' par un suffixe unique (ex: vos initiales + chiffres)

key_vault_name             = "kv-security-dev-xxxxx"
key_vault_sku              = "standard"
key_vault_soft_delete_days = 90
key_vault_purge_protection = false  # False en DEV pour faciliter les tests

# ========================================
# STORAGE
# ========================================
# IMPORTANT: Le nom doit être globalement unique, 3-24 caractères, minuscules

storage_account_name     = "stsecuritydevxxxxx"
storage_replication_type = "LRS"

# ========================================
# COMPUTE
# ========================================

vm_name              = "vm-security-dev"
vm_size              = "Standard_D2s_v6"
admin_username       = "azureuser"
os_disk_storage_type = "Standard_LRS"

# SSH Public Key (fournie via variable TFC)
# ssh_public_key = "ssh-rsa AAAA..."

# ========================================
# BASTION
# ========================================

bastion_name = "bastion-security-dev"
bastion_sku  = "Basic"
