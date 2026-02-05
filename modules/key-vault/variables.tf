# ========================================
# VARIABLES: KEY VAULT MODULE
# ========================================

variable "resource_group_name" {
  description = "Nom du Resource Group"
  type        = string
}

variable "location" {
  description = "Localisation Azure"
  type        = string
}

variable "key_vault_name" {
  description = "Nom du Key Vault (doit être globalement unique)"
  type        = string
}

variable "sku_name" {
  description = "SKU du Key Vault (standard ou premium)"
  type        = string
  default     = "standard"

  validation {
    condition     = contains(["standard", "premium"], var.sku_name)
    error_message = "SKU doit être 'standard' ou 'premium'."
  }
}

variable "soft_delete_retention_days" {
  description = "Nombre de jours de rétention après suppression (7-90)"
  type        = number
  default     = 90

  validation {
    condition     = var.soft_delete_retention_days >= 7 && var.soft_delete_retention_days <= 90
    error_message = "La rétention doit être entre 7 et 90 jours."
  }
}

variable "purge_protection_enabled" {
  description = "Activer la protection contre la purge définitive"
  type        = bool
  default     = true
}

variable "public_network_access_enabled" {
  description = "Autoriser l'accès public (false pour Private Endpoint uniquement)"
  type        = bool
  default     = false
}

variable "allowed_ip_ranges" {
  description = "Liste des IP autorisées si accès public activé"
  type        = list(string)
  default     = []
}

variable "managed_identity_principal_id" {
  description = "Principal ID de la Managed Identity pour accès aux secrets"
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags à appliquer aux ressources"
  type        = map(string)
  default     = {}
}