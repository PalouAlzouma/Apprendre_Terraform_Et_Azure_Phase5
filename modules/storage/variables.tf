# ========================================
# VARIABLES: STORAGE MODULE
# ========================================

variable "resource_group_name" {
  description = "Nom du Resource Group"
  type        = string
}

variable "location" {
  description = "Localisation Azure"
  type        = string
}

variable "storage_account_name" {
  description = "Nom du Storage Account (3-24 caractères, alphanumériques minuscules)"
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{3,24}$", var.storage_account_name))
    error_message = "Le nom doit contenir 3-24 caractères alphanumériques minuscules."
  }
}

variable "account_tier" {
  description = "Performance tier (Standard ou Premium)"
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Standard", "Premium"], var.account_tier)
    error_message = "Tier doit être Standard ou Premium."
  }
}

variable "replication_type" {
  description = "Type de réplication (LRS, GRS, RAGRS, ZRS)"
  type        = string
  default     = "LRS"

  validation {
    condition     = contains(["LRS", "GRS", "RAGRS", "ZRS", "GZRS", "RAGZRS"], var.replication_type)
    error_message = "Type de réplication invalide."
  }
}

variable "account_kind" {
  description = "Type de Storage Account"
  type        = string
  default     = "StorageV2"

  validation {
    condition     = contains(["BlobStorage", "BlockBlobStorage", "FileStorage", "Storage", "StorageV2"], var.account_kind)
    error_message = "Type de compte invalide."
  }
}

variable "public_network_access_enabled" {
  description = "Autoriser l'accès public"
  type        = bool
  default     = false
}

variable "allowed_ip_ranges" {
  description = "Liste des IP autorisées si accès public activé"
  type        = list(string)
  default     = []
}

variable "allowed_subnet_ids" {
  description = "Liste des subnet IDs autorisés"
  type        = list(string)
  default     = []
}

variable "enable_versioning" {
  description = "Activer le versioning des blobs"
  type        = bool
  default     = true
}

variable "blob_soft_delete_retention_days" {
  description = "Nombre de jours de rétention pour soft delete des blobs"
  type        = number
  default     = 7
}

variable "container_soft_delete_retention_days" {
  description = "Nombre de jours de rétention pour soft delete des containers"
  type        = number
  default     = 7
}

variable "container_names" {
  description = "Liste des containers à créer"
  type        = list(string)
  default     = []
}

variable "managed_identity_principal_id" {
  description = "Principal ID de la Managed Identity pour accès RBAC"
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags à appliquer aux ressources"
  type        = map(string)
  default     = {}
}