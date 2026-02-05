# ========================================
# VARIABLES: MANAGED IDENTITY MODULE
# ========================================

variable "resource_group_name" {
  description = "Nom du Resource Group"
  type        = string
}

variable "location" {
  description = "Localisation Azure"
  type        = string
}

variable "identity_name" {
  description = "Nom de la Managed Identity"
  type        = string
}

variable "tags" {
  description = "Tags à appliquer aux ressources"
  type        = map(string)
  default     = {}
}