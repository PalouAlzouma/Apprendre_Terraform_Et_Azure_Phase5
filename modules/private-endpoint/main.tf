# ========================================
# MODULE: PRIVATE ENDPOINT
# ========================================
# Crée un Private Endpoint générique
# + Private DNS Zone + DNS A Record

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

# ========================================
# PRIVATE ENDPOINT
# ========================================

resource "azurerm_private_endpoint" "main" {
  name                = var.private_endpoint_name
  location            = var.location
  resource_group_name = var.resource_group_name
  subnet_id           = var.subnet_id

  private_service_connection {
    name                           = var.private_service_connection_name
    private_connection_resource_id = var.private_connection_resource_id
    subresource_names              = var.subresource_names
    is_manual_connection           = var.is_manual_connection
  }

  tags = var.tags
}

# ========================================
# PRIVATE DNS ZONE
# ========================================

resource "azurerm_private_dns_zone" "main" {
  name                = var.private_dns_zone_name
  resource_group_name = var.resource_group_name

  tags = var.tags
}

# ========================================
# LINK DNS ZONE <-> VNet
# ========================================

resource "azurerm_private_dns_zone_virtual_network_link" "main" {
  name                  = var.dns_link_name
  resource_group_name   = var.resource_group_name
  private_dns_zone_name = azurerm_private_dns_zone.main.name
  virtual_network_id    = var.virtual_network_id
  registration_enabled  = false

  tags = var.tags
}

# ========================================
# DNS A RECORD
# ========================================

resource "azurerm_private_dns_a_record" "main" {
  name                = var.dns_a_record_name
  zone_name           = azurerm_private_dns_zone.main.name
  resource_group_name = var.resource_group_name
  ttl                 = 300
  records             = [azurerm_private_endpoint.main.private_service_connection[0].private_ip_address]

  tags = var.tags
}