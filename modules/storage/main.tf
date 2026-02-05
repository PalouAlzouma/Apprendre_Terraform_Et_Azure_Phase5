# ========================================
# MODULE: STORAGE
# ========================================
# Crée un Storage Account sécurisé

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

# ========================================
# STORAGE ACCOUNT
# ========================================

resource "azurerm_storage_account" "main" {
  name                = var.storage_account_name
  resource_group_name = var.resource_group_name
  location            = var.location

  account_tier             = var.account_tier
  account_replication_type = var.replication_type
  account_kind             = var.account_kind

  # Sécurité
  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false
  public_network_access_enabled   = var.public_network_access_enabled

  # Blob properties
  blob_properties {
    # Versioning des blobs
    versioning_enabled = var.enable_versioning

    # Soft delete pour blobs
    delete_retention_policy {
      days = var.blob_soft_delete_retention_days
    }

    # Soft delete pour containers
    container_delete_retention_policy {
      days = var.container_soft_delete_retention_days
    }
  }

  # Network rules (si accès public activé)
  dynamic "network_rules" {
    for_each = var.public_network_access_enabled ? [1] : []
    content {
      default_action             = "Deny"
      bypass                     = ["AzureServices"]
      ip_rules                   = var.allowed_ip_ranges
      virtual_network_subnet_ids = var.allowed_subnet_ids
    }
  }

  tags = var.tags
}

# ========================================
# CONTAINERS (optionnel)
# ========================================

resource "azurerm_storage_container" "containers" {
  for_each = toset(var.container_names)

  name                  = each.value
  storage_account_name = azurerm_storage_account.main.name
  container_access_type = "private"
}

# ========================================
# RBAC: Storage Blob Data Reader pour Managed Identity
# ========================================

resource "azurerm_role_assignment" "identity_blob_reader" {
  count = var.managed_identity_principal_id != null ? 1 : 0

  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = var.managed_identity_principal_id
}