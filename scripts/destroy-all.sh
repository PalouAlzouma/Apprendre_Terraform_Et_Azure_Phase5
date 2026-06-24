#!/bin/bash

# ========================================
# DESTROY ALL - Phase 5
# ========================================
# Détruit TOUS les environnements

set -e

echo "=========================================="
echo "  DESTRUCTION TOTALE"
echo "=========================================="
echo ""

echo "ATTENTION CRITIQUE: Vous allez DETRUIRE TOUS LES ENVIRONNEMENTS"
echo ""
echo "Cela supprimera :"
echo "  - DEV"
echo "  - STAGING"
echo "  - PROD"
echo ""
echo "Toutes les données seront perdues de manière IRREVERSIBLE"
echo ""
echo "Tapez 'destroy-all-environments' pour confirmer :"
read -r CONFIRM

if [ "$CONFIRM" != "destroy-all-environments" ]; then
    echo "ANNULE: Destruction annulée"
    exit 0
fi

echo ""

# ========================================
# DESTRUCTION PROD
# ========================================

echo "=========================================="
echo "  [1/3] Destruction PROD"
echo "=========================================="
echo ""

./scripts/destroy-env.sh --environment prod

echo ""
echo "ATTENTION: Attendez que PROD soit détruit avant de continuer"
echo "Continuer avec STAGING ? (y/n)"
read -r CONTINUE_STAGING

if [ "$CONTINUE_STAGING" != "y" ]; then
    echo "ARRET: Destruction interrompue"
    exit 0
fi

echo ""

# ========================================
# DESTRUCTION STAGING
# ========================================

echo "=========================================="
echo "  [2/3] Destruction STAGING"
echo "=========================================="
echo ""

./scripts/destroy-env.sh --environment staging

echo ""
echo "ATTENTION: Attendez que STAGING soit détruit avant de continuer"
echo "Continuer avec DEV ? (y/n)"
read -r CONTINUE_DEV

if [ "$CONTINUE_DEV" != "y" ]; then
    echo "ARRET: Destruction interrompue"
    exit 0
fi

echo ""

# ========================================
# DESTRUCTION DEV
# ========================================

echo "=========================================="
echo "  [3/3] Destruction DEV"
echo "=========================================="
echo ""

./scripts/destroy-env.sh --environment dev

echo ""

# ========================================
# RÉSUMÉ
# ========================================

echo "=========================================="
echo "  DESTRUCTION COMPLETE"
echo "=========================================="
echo ""
echo "Actions requises sur Terraform Cloud :"
echo ""
echo "1. PROD    : https://app.terraform.io/app/<votre-organisation-tfc>/workspaces/phase5-prod/settings/destruction"
echo "2. STAGING : https://app.terraform.io/app/<votre-organisation-tfc>/workspaces/phase5-staging/settings/destruction"
echo "3. DEV     : https://app.terraform.io/app/<votre-organisation-tfc>/workspaces/phase5-dev/settings/destruction"
echo ""
echo "Ordre recommandé : PROD -> STAGING -> DEV"
echo "Durée totale estimée : 30-45 minutes"
echo ""
