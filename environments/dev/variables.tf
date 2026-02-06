# ========================================
# VARIABLES: DEV ENVIRONMENT
# ========================================

# ========================================
# GENERAL
# ========================================

variable "environment" {
  description = "Nom de l'environnement"
  type        = string
  default     = "dev"
}

variable "location" {
  description = "Localisation Azure"
  type        = string
  default     = "francecentral"
}

variable "tags" {
  description = "Tags communs"
  type        = map(string)
  default = {
    Environment = "dev"
    Project     = "phase5-security"
    ManagedBy   = "terraform"
  }
}

# ========================================
# RESOURCE GROUP
# ========================================

variable "resource_group_name" {
  description = "Nom du Resource Group"
  type        = string
  default     = "rg-security-dev"
}

# ========================================
# NETWORKING
# ========================================

variable "vnet_name" {
  description = "Nom du VNet"
  type        = string
  default     = "vnet-security-dev"
}

variable "vnet_address_space" {
  description = "CIDR du VNet"
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_vms_address_prefix" {
  description = "CIDR du subnet VMs"
  type        = string
  default     = "10.0.1.0/24"
}

variable "subnet_pe_address_prefix" {
  description = "CIDR du subnet Private Endpoints"
  type        = string
  default     = "10.0.2.0/24"
}

variable "subnet_bastion_address_prefix" {
  description = "CIDR du subnet Bastion"
  type        = string
  default     = "10.0.3.0/27"
}

# ========================================
# MANAGED IDENTITY
# ========================================

variable "managed_identity_name" {
  description = "Nom de la Managed Identity"
  type        = string
  default     = "id-security-vms-dev"
}

# ========================================
# KEY VAULT
# ========================================

variable "key_vault_name" {
  description = "Nom du Key Vault (doit être globalement unique)"
  type        = string
}

variable "key_vault_sku" {
  description = "SKU du Key Vault"
  type        = string
  default     = "standard"
}

variable "key_vault_soft_delete_days" {
  description = "Jours de rétention soft delete"
  type        = number
  default     = 90
}

variable "key_vault_purge_protection" {
  description = "Activer purge protection"
  type        = bool
  default     = false  # False pour DEV (faciliter les tests)
}

# ========================================
# STORAGE
# ========================================

variable "storage_account_name" {
  description = "Nom du Storage Account (globalement unique, 3-24 caractères)"
  type        = string
}

variable "storage_replication_type" {
  description = "Type de réplication"
  type        = string
  default     = "LRS"
}

# ========================================
# COMPUTE
# ========================================

variable "vm_name" {
  description = "Nom de la VM"
  type        = string
  default     = "vm-security-dev"
}

variable "vm_size" {
  description = "Taille de la VM"
  type        = string
  default     = "Standard_D2s_v6"
}

variable "admin_username" {
  description = "Nom d'utilisateur admin"
  type        = string
  default     = "azureuser"
}

variable "ssh_public_key" {
  description = "Clé SSH publique"
  type        = string
}

variable "os_disk_storage_type" {
  description = "Type de stockage pour le disque OS"
  type        = string
  default     = "Standard_LRS"
}

# ========================================
# BASTION
# ========================================

variable "bastion_name" {
  description = "Nom du Bastion"
  type        = string
  default     = "bastion-security-dev"
}

variable "bastion_sku" {
  description = "SKU du Bastion"
  type        = string
  default     = "Basic"
}