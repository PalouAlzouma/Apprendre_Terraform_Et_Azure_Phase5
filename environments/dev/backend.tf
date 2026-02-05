# ========================================
# BACKEND CONFIGURATION
# ========================================
# Configuration pour Terraform Cloud (optionnel)
# Commenter ce fichier si vous utilisez le backend local

terraform {
  backend "remote" {
    organization = "palou-terraform-azure-1-12-phase5"  # Remplacer par votre organisation TFC
    
    workspaces {
      name = "phase5-security-dev"
    }
  }
}

# Si vous n'utilisez PAS Terraform Cloud, utilisez ceci à la place :
# terraform {
#   backend "local" {
#     path = "terraform.tfstate"
#   }
# }