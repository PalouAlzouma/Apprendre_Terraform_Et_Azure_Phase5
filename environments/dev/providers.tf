# ========================================
# PROVIDERS CONFIGURATION
# ========================================

terraform {
  required_version = ">= 1.5.0"
  
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.80"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }
}

provider "azurerm" {
  features {
    key_vault {
      purge_soft_delete_on_destroy    = false
      recover_soft_deleted_key_vaults = true
    }
    
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
  
  # Les credentials sont gérés via :
  # - Variables d'environnement (ARM_SUBSCRIPTION_ID, ARM_CLIENT_ID, etc.)
  # - Azure CLI (az login)
  # - Managed Identity (en production)
}

provider "random" {}