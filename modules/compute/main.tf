# ========================================
# MODULE: COMPUTE
# ========================================
# Crée une VM Linux avec Managed Identity

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

# ========================================
# PUBLIC IP (pour la VM)
# ========================================
# Note: En production, utiliser uniquement Bastion
# Cette IP publique est optionnelle

resource "azurerm_public_ip" "vm" {
  count = var.enable_public_ip ? 1 : 0

  name                = "${var.vm_name}-pip"
  location            = var.location
  resource_group_name = var.resource_group_name
  allocation_method   = "Static"
  sku                 = "Standard"

  tags = var.tags
}

# ========================================
# NETWORK INTERFACE
# ========================================

resource "azurerm_network_interface" "vm" {
  name                = "${var.vm_name}-nic"
  location            = var.location
  resource_group_name = var.resource_group_name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = var.subnet_id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = var.enable_public_ip ? azurerm_public_ip.vm[0].id : null
  }

  tags = var.tags
}

# ========================================
# VIRTUAL MACHINE
# ========================================

resource "azurerm_linux_virtual_machine" "vm" {
  name                = var.vm_name
  location            = var.location
  resource_group_name = var.resource_group_name
  size                = var.vm_size

  # Désactiver le password, utiliser SSH uniquement
  disable_password_authentication = true

  # Compte admin
  admin_username = var.admin_username

  # Clé SSH
  admin_ssh_key {
    username   = var.admin_username
    public_key = var.ssh_public_key
  }

  # Network Interface
  network_interface_ids = [
    azurerm_network_interface.vm.id
  ]

  # OS Disk
  os_disk {
    name                 = "${var.vm_name}-osdisk"
    caching              = "ReadWrite"
    storage_account_type = var.os_disk_storage_type
    disk_size_gb         = var.os_disk_size_gb
  }

  # Image OS
  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  # Managed Identity
  identity {
    type         = "UserAssigned"
    identity_ids = var.managed_identity_ids
  }

  # Boot Diagnostics (optionnel)
  boot_diagnostics {
    storage_account_uri = var.boot_diagnostics_storage_uri
  }

  tags = var.tags
}

# ========================================
# CUSTOM SCRIPT EXTENSION (optionnel)
# ========================================
# Installe Azure CLI et configure la VM

resource "azurerm_virtual_machine_extension" "custom_script" {
  count = var.install_azure_cli ? 1 : 0

  name                 = "install-tools"
  virtual_machine_id   = azurerm_linux_virtual_machine.vm.id
  publisher            = "Microsoft.Azure.Extensions"
  type                 = "CustomScript"
  type_handler_version = "2.1"

  settings = jsonencode({
    commandToExecute = <<-EOT
      #!/bin/bash
      
      # Mise à jour du système
      apt-get update
      apt-get upgrade -y
      
      # Installation Azure CLI
      curl -sL https://aka.ms/InstallAzureCLIDeb | bash
      
      # Installation d'outils utiles
      apt-get install -y jq curl wget
      
      # Configuration du message de bienvenue
      cat > /etc/motd << 'EOF'
╔══════════════════════════════════════════════════════════╗
║           VM avec Managed Identity                       ║
║                                                          ║
║  Cette VM a accès à Azure Key Vault via Managed Identity║
║                                                          ║
║  Pour tester :                                           ║
║  $ az login --identity                                   ║
║  $ az keyvault secret list --vault-name <vault-name>     ║
╚══════════════════════════════════════════════════════════╝
EOF
      
      echo "Installation terminée" > /var/log/custom-script-completed.log
    EOT
  })

  tags = var.tags
}