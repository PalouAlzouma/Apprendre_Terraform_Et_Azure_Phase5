# ========================================
# BACKEND CONFIGURATION - PROD
# ========================================

terraform {
  backend "remote" {
    organization = "palou-terraform-azure-1-12-phase5"
    
    workspaces {
      name = "phase5-security-prod"
    }
  }
}