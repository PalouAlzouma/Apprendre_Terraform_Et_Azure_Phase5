# ========================================
# BACKEND CONFIGURATION
# ========================================
# Configuration pour Terraform Cloud
# Commenter ce fichier si vous utilisez le backend local

terraform {
  backend "remote" {
    organization = "<votre-organisation-tfc>"

    workspaces {
      name = "phase5-dev"
    }
  }
}

# Si vous n'utilisez PAS Terraform Cloud, utilisez ceci à la place :
# terraform {
#   backend "local" {
#     path = "terraform.tfstate"
#   }
# }
