# ========================================
# BACKEND CONFIGURATION - STAGING
# ========================================

terraform {
  backend "remote" {
    organization = "<votre-organisation-tfc>"

    workspaces {
      name = "phase5-staging"
    }
  }
}

# Si vous n'utilisez PAS Terraform Cloud :
# terraform {
#   backend "local" {
#     path = "terraform.tfstate"
#   }
# }
