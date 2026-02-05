# ========================================
# VARIABLES: BASTION MODULE
# ========================================

variable "resource_group_name" {
  description = "Nom du Resource Group"
  type        = string
}

variable "location" {
  description = "Localisation Azure"
  type        = string
}

variable "bastion_name" {
  description = "Nom d'Azure Bastion"
  type        = string
}

variable "public_ip_name" {
  description = "Nom de l'IP publique pour Bastion"
  type        = string
}

variable "subnet_id" {
  description = "ID du subnet Bastion (AzureBastionSubnet)"
  type        = string
}

variable "bastion_sku" {
  description = "SKU du Bastion (Basic ou Standard)"
  type        = string
  default     = "Basic"

  validation {
    condition     = contains(["Basic", "Standard"], var.bastion_sku)
    error_message = "SKU doit être Basic ou Standard."
  }
}

variable "copy_paste_enabled" {
  description = "Activer copier-coller (Standard SKU uniquement)"
  type        = bool
  default     = true
}

variable "file_copy_enabled" {
  description = "Activer copie de fichiers (Standard SKU uniquement)"
  type        = bool
  default     = false
}

variable "tunneling_enabled" {
  description = "Activer tunneling natif (Standard SKU uniquement)"
  type        = bool
  default     = false
}

variable "ip_connect_enabled" {
  description = "Activer connexion directe par IP privée (Standard SKU uniquement)"
  type        = bool
  default     = false
}

variable "shareable_link_enabled" {
  description = "Activer liens partageables (Standard SKU uniquement)"
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags à appliquer aux ressources"
  type        = map(string)
  default     = {}
}