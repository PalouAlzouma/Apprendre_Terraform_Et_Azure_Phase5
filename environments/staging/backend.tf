# ========================================
# BACKEND CONFIGURATION - STAGING
# ========================================

terraform {
  backend "remote" {
    organization = "palou-terraform-azure-1-12-phase5"
    
    workspaces {
      name = "phase5-security-staging"
    }
  }
}

# Si vous n'utilisez PAS Terraform Cloud :
# terraform {
#   backend "local" {
#     path = "terraform.tfstate"
#   }
# }