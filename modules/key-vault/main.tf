# ========================================
# MODULE: KEY VAULT MAIN
# ========================================
# Crée Azure Key Vault avec :
# - RBAC activé
# - Soft Delete activé
# - Purge Protection activé
# - Accès public désactivé

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

# ========================================
# DATA SOURCES
# ========================================

data "azurerm_client_config" "current" {}

# ========================================
# AZURE KEY VAULT
# ========================================

resource "azurerm_key_vault" "main" {
  name                = var.key_vault_name
  location            = var.location
  resource_group_name = var.resource_group_name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = var.sku_name

  # Sécurité
  soft_delete_retention_days = var.soft_delete_retention_days
  purge_protection_enabled   = var.purge_protection_enabled

  # RBAC (recommandé au lieu d'Access Policies)
  # Note: Warning de dépréciation mais fonctionnel en azurerm 3.x
  enable_rbac_authorization = true

  # Désactiver l'accès public (sera accessible via Private Endpoint)
  public_network_access_enabled = var.public_network_access_enabled

  # Firewall (si accès public activé)
  dynamic "network_acls" {
    for_each = var.public_network_access_enabled ? [1] : []
    content {
      default_action = "Deny"
      bypass         = "AzureServices"
      ip_rules       = var.allowed_ip_ranges
    }
  }

  tags = var.tags
}

# ========================================
# SECRETS
# ========================================

# Secret 1 : Database Password (généré aléatoirement)
resource "random_password" "db_password" {
  length  = 32
  special = true
}

resource "azurerm_key_vault_secret" "db_password" {
  name         = "db-password"
  value        = random_password.db_password.result
  key_vault_id = azurerm_key_vault.main.id

  content_type = "Database password"

  tags = merge(
    var.tags,
    {
      "Secret-Type" = "database"
    }
  )

  depends_on = [
    azurerm_key_vault.main
  ]
}

# Secret 2 : API Key (généré aléatoirement)
resource "random_password" "api_key" {
  length  = 64
  special = false
}

resource "azurerm_key_vault_secret" "api_key" {
  name         = "api-key"
  value        = random_password.api_key.result
  key_vault_id = azurerm_key_vault.main.id

  content_type = "API Key"

  tags = merge(
    var.tags,
    {
      "Secret-Type" = "api-key"
    }
  )

  depends_on = [
    azurerm_key_vault.main
  ]
}

# ========================================
# RBAC: Key Vault Administrator pour le déployeur
# ========================================
# Permet à Terraform de créer les secrets

resource "azurerm_role_assignment" "deployer_admin" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Administrator"
  principal_id         = data.azurerm_client_config.current.object_id

  depends_on = [
    azurerm_key_vault.main
  ]
}

# ========================================
# RBAC: Key Vault Secrets User pour Managed Identity
# ========================================
# Permet aux VMs de lire les secrets

resource "azurerm_role_assignment" "identity_secrets_user" {
  count = var.managed_identity_principal_id != null ? 1 : 0

  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = var.managed_identity_principal_id

  depends_on = [
    azurerm_key_vault.main
  ]
}