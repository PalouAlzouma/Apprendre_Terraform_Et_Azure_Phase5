# ========================================
# MODULE: STORAGE
# ========================================
# Crée un Storage Account sécurisé avec :
# - Versioning activé
# - Soft delete pour blobs et containers
# - HTTPS obligatoire
# - Accès public configurable (DEV vs PROD)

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

  # ========================================
  # FIREWALL / NETWORK RULES
  # ========================================
  # ⚠️ SECTION COMMENTÉE - IMPORTANT À COMPRENDRE
  # 
  # Cette section est volontairement commentée pour éviter les erreurs 403
  # lors du déploiement depuis Terraform Cloud en environnement DEV.
  # 
  # PROBLÈME RENCONTRÉ :
  # Quand public_network_access_enabled = true ET network_rules est activé,
  # Azure crée un firewall avec default_action = "Deny" qui bloque TOUTES
  # les connexions sauf celles provenant des IPs/subnets autorisés.
  # 
  # Terraform Cloud (qui déploie depuis AWS) utilise des IPs dynamiques
  # qu'il est impossible de maintenir dans une liste blanche stable.
  # Résultat : Erreur 403 "AuthorizationFailure" lors de la création des containers.
  # 
  # ARCHITECTURE PAR ENVIRONNEMENT :
  # 
  # DEV (apprentissage) :
  #   - public_network_access_enabled = true
  #   - network_rules DÉSACTIVÉ (cette section commentée)
  #   - Private Endpoint créé et fonctionnel (pour apprendre)
  #   → Les 2 méthodes d'accès coexistent
  # 
  # STAGING/PROD (sécurité maximale) :
  #   - public_network_access_enabled = false
  #   - network_rules N/A (pas d'accès public = pas de firewall nécessaire)
  #   - Private Endpoint UNIQUEMENT
  #   → Zero-Trust : aucun accès depuis Internet
  # 
  # QUAND ACTIVER CETTE SECTION ?
  # Si vous déployez depuis une machine locale avec une IP fixe ou via
  # un self-hosted agent Azure DevOps/GitHub Actions dans un VNet,
  # vous pouvez décommenter cette section et configurer :
  #   - allowed_ip_ranges : vos IPs publiques
  #   - allowed_subnet_ids : vos subnets Azure autorisés
  # 
  # dynamic "network_rules" {
  #   for_each = var.public_network_access_enabled ? [1] : []
  #   content {
  #     default_action             = "Deny"
  #     bypass                     = ["AzureServices"]
  #     ip_rules                   = var.allowed_ip_ranges
  #     virtual_network_subnet_ids = var.allowed_subnet_ids
  #   }
  # }

  tags = var.tags
}

# ========================================
# CONTAINERS (optionnel)
# ========================================

resource "azurerm_storage_container" "containers" {
  for_each = toset(var.container_names)

  name                  = each.value
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}