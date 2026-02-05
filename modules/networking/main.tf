# ========================================
# MODULE: NETWORKING MAIN.TF
# ========================================
# Crée le VNet avec 3 subnets :
# - Subnet VMs (10.0.1.0/24)
# - Subnet Private Endpoints (10.0.2.0/24)
# - Subnet Bastion (10.0.3.0/27)

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

# ========================================
# VIRTUAL NETWORK
# ========================================

resource "azurerm_virtual_network" "main" {
  name                = var.vnet_name
  location            = var.location
  resource_group_name = var.resource_group_name
  address_space       = [var.vnet_address_space]

  tags = var.tags
}

# ========================================
# SUBNET: VMs
# ========================================

resource "azurerm_subnet" "vms" {
  name                 = var.subnet_vms_name
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.subnet_vms_address_prefix]
}

# ========================================
# SUBNET: Private Endpoints
# ========================================

resource "azurerm_subnet" "private_endpoints" {
  name                 = var.subnet_pe_name
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.subnet_pe_address_prefix]

  # Désactiver les network policies pour Private Endpoints
  # Ancienne syntaxe : private_endpoint_network_policies_enabled = false
  # Nouvelle syntaxe correcte :
  private_endpoint_network_policies = "Disabled"
}

# ========================================
# SUBNET: Bastion
# ========================================

resource "azurerm_subnet" "bastion" {
  name                 = "AzureBastionSubnet" # Nom obligatoire
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.subnet_bastion_address_prefix]
}

# ========================================
# NETWORK SECURITY GROUP: VMs
# ========================================

resource "azurerm_network_security_group" "vms" {
  name                = var.nsg_vms_name
  location            = var.location
  resource_group_name = var.resource_group_name

  # Règle : Autoriser SSH depuis Bastion uniquement
  security_rule {
    name                       = "allow-ssh-from-bastion"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = var.subnet_bastion_address_prefix
    destination_address_prefix = "*"
  }

  # Règle : Autoriser HTTPS sortant (pour accéder Key Vault via PE)
  security_rule {
    name                       = "allow-https-outbound"
    priority                   = 100
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = var.tags
}

# ========================================
# NETWORK SECURITY GROUP: Private Endpoints
# ========================================

resource "azurerm_network_security_group" "private_endpoints" {
  name                = var.nsg_pe_name
  location            = var.location
  resource_group_name = var.resource_group_name

  # Règle : Autoriser HTTPS depuis Subnet VMs
  security_rule {
    name                       = "allow-https-from-vms"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = var.subnet_vms_address_prefix
    destination_address_prefix = "*"
  }

  tags = var.tags
}

# ========================================
# NETWORK SECURITY GROUP: Bastion
# ========================================

resource "azurerm_network_security_group" "bastion" {
  name                = var.nsg_bastion_name
  location            = var.location
  resource_group_name = var.resource_group_name

  # Règle : Autoriser HTTPS depuis Internet (obligatoire pour Bastion)
  security_rule {
    name                       = "allow-https-inbound"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }

  # Règle : Autoriser GatewayManager (obligatoire pour Bastion)
  security_rule {
    name                       = "allow-gateway-manager"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "GatewayManager"
    destination_address_prefix = "*"
  }

  # Règle : Autoriser Azure Load Balancer (obligatoire pour Bastion)
  security_rule {
    name                       = "allow-load-balancer"
    priority                   = 120
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "AzureLoadBalancer"
    destination_address_prefix = "*"
  }

  # Règle : Autoriser SSH et RDP vers VMs
  security_rule {
    name                       = "allow-ssh-rdp-outbound"
    priority                   = 100
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_ranges    = ["22", "3389"]
    source_address_prefix      = "*"
    destination_address_prefix = "VirtualNetwork"
  }

  # Règle : Autoriser Azure Cloud sortant (obligatoire pour Bastion)
  security_rule {
    name                       = "allow-azure-cloud-outbound"
    priority                   = 110
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "*"
    destination_address_prefix = "AzureCloud"
  }

  tags = var.tags
}

# ========================================
# ASSOCIATION NSG <-> Subnets
# ========================================

resource "azurerm_subnet_network_security_group_association" "vms" {
  subnet_id                 = azurerm_subnet.vms.id
  network_security_group_id = azurerm_network_security_group.vms.id
}

resource "azurerm_subnet_network_security_group_association" "private_endpoints" {
  subnet_id                 = azurerm_subnet.private_endpoints.id
  network_security_group_id = azurerm_network_security_group.private_endpoints.id
}

resource "azurerm_subnet_network_security_group_association" "bastion" {
  subnet_id                 = azurerm_subnet.bastion.id
  network_security_group_id = azurerm_network_security_group.bastion.id
}