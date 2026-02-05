# ========================================
# VARIABLES: NETWORKING MODULE
# ========================================

variable "resource_group_name" {
  description = "Nom du Resource Group"
  type        = string
}

variable "location" {
  description = "Localisation Azure"
  type        = string
}

variable "vnet_name" {
  description = "Nom du Virtual Network"
  type        = string
}

variable "vnet_address_space" {
  description = "CIDR du VNet (ex: 10.0.0.0/16)"
  type        = string
}

variable "subnet_vms_name" {
  description = "Nom du subnet pour les VMs"
  type        = string
  default     = "snet-vms"
}

variable "subnet_vms_address_prefix" {
  description = "CIDR du subnet VMs (ex: 10.0.1.0/24)"
  type        = string
}

variable "subnet_pe_name" {
  description = "Nom du subnet pour les Private Endpoints"
  type        = string
  default     = "snet-private-endpoints"
}

variable "subnet_pe_address_prefix" {
  description = "CIDR du subnet Private Endpoints (ex: 10.0.2.0/24)"
  type        = string
}

variable "subnet_bastion_address_prefix" {
  description = "CIDR du subnet Bastion (ex: 10.0.3.0/27)"
  type        = string
}

variable "nsg_vms_name" {
  description = "Nom du NSG pour les VMs"
  type        = string
  default     = "nsg-vms"
}

variable "nsg_pe_name" {
  description = "Nom du NSG pour les Private Endpoints"
  type        = string
  default     = "nsg-private-endpoints"
}

variable "nsg_bastion_name" {
  description = "Nom du NSG pour Bastion"
  type        = string
  default     = "nsg-bastion"
}

variable "tags" {
  description = "Tags à appliquer aux ressources"
  type        = map(string)
  default     = {}
}