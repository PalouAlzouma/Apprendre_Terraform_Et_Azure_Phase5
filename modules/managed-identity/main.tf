# ========================================
# MODULE: MANAGED IDENTITY MAIN
# ========================================
# Crée une User-Assigned Managed Identity
# pour les VMs

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

# ========================================
# USER-ASSIGNED MANAGED IDENTITY
# ========================================

resource "azurerm_user_assigned_identity" "main" {
  name                = var.identity_name
  location            = var.location
  resource_group_name = var.resource_group_name

  tags = var.tags
}