# ========================================
# BACKEND CONFIGURATION - PROD
# ========================================

terraform {
  backend "remote" {
    organization = "<votre-organisation-tfc>"

    workspaces {
      name = "phase5-prod"
    }
  }
}

# Si vous n'utilisez PAS Terraform Cloud :
# terraform {
#   backend "local" {
#     path = "terraform.tfstate"
#   }
# }
