# ========================================
# VARIABLES: COMPUTE MODULE
# ========================================

variable "resource_group_name" {
  description = "Nom du Resource Group"
  type        = string
}

variable "location" {
  description = "Localisation Azure"
  type        = string
}

variable "vm_name" {
  description = "Nom de la VM"
  type        = string
}

variable "vm_size" {
  description = "Taille de la VM"
  type        = string
  default     = "Standard_B1s"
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

variable "subnet_id" {
  description = "ID du subnet pour la VM"
  type        = string
}

variable "managed_identity_ids" {
  description = "Liste des IDs des Managed Identities à attacher"
  type        = list(string)
}

variable "enable_public_ip" {
  description = "Créer une IP publique pour la VM"
  type        = bool
  default     = false
}

variable "os_disk_storage_type" {
  description = "Type de stockage pour le disque OS"
  type        = string
  default     = "Standard_LRS"

  validation {
    condition     = contains(["Standard_LRS", "StandardSSD_LRS", "Premium_LRS"], var.os_disk_storage_type)
    error_message = "Type de stockage doit être Standard_LRS, StandardSSD_LRS ou Premium_LRS."
  }
}

variable "os_disk_size_gb" {
  description = "Taille du disque OS en GB"
  type        = number
  default     = 30
}

variable "boot_diagnostics_storage_uri" {
  description = "URI du Storage Account pour boot diagnostics (null pour managed storage)"
  type        = string
  default     = null
}

variable "install_azure_cli" {
  description = "Installer Azure CLI via custom script extension"
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags à appliquer aux ressources"
  type        = map(string)
  default     = {}
}