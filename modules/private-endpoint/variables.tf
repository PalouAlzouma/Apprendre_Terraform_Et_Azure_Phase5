# ========================================
# VARIABLES: PRIVATE ENDPOINT MODULE
# ========================================

variable "resource_group_name" {
  description = "Nom du Resource Group"
  type        = string
}

variable "location" {
  description = "Localisation Azure"
  type        = string
}

variable "private_endpoint_name" {
  description = "Nom du Private Endpoint"
  type        = string
}

variable "subnet_id" {
  description = "ID du subnet pour le Private Endpoint"
  type        = string
}

variable "private_service_connection_name" {
  description = "Nom de la connexion au service privé"
  type        = string
}

variable "private_connection_resource_id" {
  description = "ID de la ressource cible (Key Vault, Storage, etc.)"
  type        = string
}

variable "subresource_names" {
  description = "Sous-ressources cibles (ex: ['vault'] pour Key Vault)"
  type        = list(string)
}

variable "is_manual_connection" {
  description = "Connexion manuelle ou automatique"
  type        = bool
  default     = false
}

variable "private_dns_zone_name" {
  description = "Nom de la Private DNS Zone (ex: privatelink.vaultcore.azure.net)"
  type        = string
}

variable "virtual_network_id" {
  description = "ID du VNet à lier à la DNS Zone"
  type        = string
}

variable "dns_link_name" {
  description = "Nom du lien DNS Zone <-> VNet"
  type        = string
}

variable "dns_a_record_name" {
  description = "Nom du DNS A Record (généralement nom de la ressource)"
  type        = string
}

variable "tags" {
  description = "Tags à appliquer aux ressources"
  type        = map(string)
  default     = {}
}