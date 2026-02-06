# ========================================
# ENVIRONMENT: DEV
# ========================================
# Orchestration de tous les modules

# ========================================
# DATA SOURCES
# ========================================

data "azurerm_client_config" "current" {}

# ========================================
# RESOURCE GROUP
# ========================================

resource "azurerm_resource_group" "main" {
  name     = var.resource_group_name
  location = var.location

  tags = var.tags
}

# ========================================
# MODULE: NETWORKING
# ========================================

module "networking" {
  source = "../../modules/networking"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location

  vnet_name                      = var.vnet_name
  vnet_address_space             = var.vnet_address_space
  subnet_vms_address_prefix      = var.subnet_vms_address_prefix
  subnet_pe_address_prefix       = var.subnet_pe_address_prefix
  subnet_bastion_address_prefix  = var.subnet_bastion_address_prefix

  nsg_vms_name     = "nsg-vms-${var.environment}"
  nsg_pe_name      = "nsg-pe-${var.environment}"
  nsg_bastion_name = "nsg-bastion-${var.environment}"

  tags = var.tags
}

# ========================================
# MODULE: MANAGED IDENTITY
# ========================================

module "managed_identity" {
  source = "../../modules/managed-identity"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  identity_name       = var.managed_identity_name

  tags = var.tags
}

# ========================================
# MODULE: KEY VAULT
# ========================================

module "key_vault" {
  source = "../../modules/key-vault"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  key_vault_name      = var.key_vault_name

  sku_name                       = var.key_vault_sku
  soft_delete_retention_days     = var.key_vault_soft_delete_days
  purge_protection_enabled       = var.key_vault_purge_protection
  public_network_access_enabled  = true  # true pour DEV pour permettre l'accès depuis Internet (A ne pas faire en PROD ni en Staging)
                                    #false  # Accès uniquement via Private Endpoint

  tags = var.tags

  depends_on = [
    module.managed_identity
  ]
}

# ========================================
# MODULE: PRIVATE ENDPOINT - KEY VAULT
# ========================================

module "private_endpoint_keyvault" {
  source = "../../modules/private-endpoint"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location

  private_endpoint_name           = "pe-keyvault-${var.environment}"
  subnet_id                       = module.networking.subnet_private_endpoints_id
  private_service_connection_name = "psc-keyvault-${var.environment}"
  private_connection_resource_id  = module.key_vault.id
  subresource_names               = ["vault"]

  private_dns_zone_name = "privatelink.vaultcore.azure.net"
  virtual_network_id    = module.networking.vnet_id
  dns_link_name         = "link-keyvault-${var.environment}"
  dns_a_record_name     = var.key_vault_name

  tags = var.tags

  depends_on = [
    module.key_vault
  ]
}

# ========================================
# MODULE: STORAGE
# ========================================

module "storage" {
  source = "../../modules/storage"

  resource_group_name   = azurerm_resource_group.main.name
  location              = azurerm_resource_group.main.location
  storage_account_name  = var.storage_account_name

  account_tier                  = "Standard"
  replication_type              = var.storage_replication_type
  public_network_access_enabled = true # true pour DEV pour permettre l'accès depuis Internet (A ne pas faire en PROD ni en Staging)
                                    #
                                  #false  # Accès uniquement via Private Endpoint

  enable_versioning                    = true
  blob_soft_delete_retention_days      = 7
  container_soft_delete_retention_days = 7

  container_names = ["logs", "backups", "config"]

  tags = var.tags

  depends_on = [
    module.managed_identity
  ]
}

# ========================================
# MODULE: PRIVATE ENDPOINT - STORAGE
# ========================================

module "private_endpoint_storage" {
  source = "../../modules/private-endpoint"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location

  private_endpoint_name           = "pe-storage-${var.environment}"
  subnet_id                       = module.networking.subnet_private_endpoints_id
  private_service_connection_name = "psc-storage-${var.environment}"
  private_connection_resource_id  = module.storage.id
  subresource_names               = ["blob"]

  private_dns_zone_name = "privatelink.blob.core.windows.net"
  virtual_network_id    = module.networking.vnet_id
  dns_link_name         = "link-storage-${var.environment}"
  dns_a_record_name     = var.storage_account_name

  tags = var.tags

  depends_on = [
    module.storage
  ]
}

# ========================================
# MODULE: COMPUTE
# ========================================

module "compute" {
  source = "../../modules/compute"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location

  vm_name                = var.vm_name
  vm_size                = var.vm_size
  admin_username         = var.admin_username
  ssh_public_key         = var.ssh_public_key
  subnet_id              = module.networking.subnet_vms_id
  managed_identity_ids   = [module.managed_identity.id]
  
  enable_public_ip       = false  # PAS d'IP publique, utiliser Bastion uniquement
  
  os_disk_storage_type   = var.os_disk_storage_type
  os_disk_size_gb        = 30
  install_azure_cli      = true

  tags = var.tags

  depends_on = [
    module.managed_identity,
    module.key_vault,
    module.private_endpoint_keyvault
  ]
}

# ========================================
# MODULE: BASTION
# ========================================

module "bastion" {
  source = "../../modules/bastion"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location

  bastion_name   = var.bastion_name
  public_ip_name = "pip-bastion-${var.environment}"
  subnet_id      = module.networking.subnet_bastion_id
  bastion_sku    = var.bastion_sku

  copy_paste_enabled = true
  file_copy_enabled  = false

  tags = var.tags

  depends_on = [
    module.networking
  ]
}

# ========================================
# ROLE ASSIGNMENTS
# ========================================
# Créés en dehors des modules pour éviter les dépendances circulaires

# RBAC: Key Vault Secrets User pour la VM
resource "azurerm_role_assignment" "vm_keyvault_secrets_user" {
  scope                = module.key_vault.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = module.managed_identity.principal_id

  depends_on = [
    module.key_vault,
    module.managed_identity
  ]
}

# RBAC: Storage Blob Data Reader pour la VM
resource "azurerm_role_assignment" "vm_storage_blob_reader" {
  scope                = module.storage.id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = module.managed_identity.principal_id

  depends_on = [
    module.storage,
    module.managed_identity
  ]
}