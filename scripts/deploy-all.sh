#!/bin/bash

# ========================================
# DEPLOY ALL - Phase 5
# ========================================
# Déploie DEV, STAGING, PROD séquentiellement

set -e

echo "=========================================="
echo "  Déploiement Complet (DEV -> STAGING -> PROD)"
echo "=========================================="
echo ""

echo "ATTENTION: Ce script va déployer :"
echo "   1. DEV"
echo "   2. STAGING"
echo "   3. PROD"
echo ""
echo "Durée totale estimée : 45-60 minutes"
echo ""
echo "Voulez-vous continuer ? (y/n)"
read -r CONTINUE

if [ "$CONTINUE" != "y" ]; then
    echo "ANNULE: Déploiement annulé"
    exit 1
fi

echo ""

# ========================================
# DÉPLOIEMENT DEV
# ========================================

echo "=========================================="
echo "  [1/3] Déploiement DEV"
echo "=========================================="
echo ""

./scripts/deploy-dev.sh

echo ""
echo "OK: DEV déployé"
echo ""
echo "Attendre 5 minutes avant STAGING ? (y/n)"
read -r WAIT_DEV

if [ "$WAIT_DEV" = "y" ]; then
    echo "INFO: Attente 5 minutes..."
    sleep 300
fi

echo ""

# ========================================
# DÉPLOIEMENT STAGING
# ========================================

echo "=========================================="
echo "  [2/3] Déploiement STAGING"
echo "=========================================="
echo ""

./scripts/deploy-staging.sh

echo ""
echo "OK: STAGING déployé"
echo ""
echo "Attendre 5 minutes avant PROD ? (y/n)"
read -r WAIT_STAGING

if [ "$WAIT_STAGING" = "y" ]; then
    echo "INFO: Attente 5 minutes..."
    sleep 300
fi

echo ""

# ========================================
# DÉPLOIEMENT PROD
# ========================================

echo "=========================================="
echo "  [3/3] Déploiement PROD"
echo "=========================================="
echo ""

./scripts/deploy-prod.sh

echo ""

# ========================================
# FIN
# ========================================

echo "=========================================="
echo "  DEPLOIEMENT COMPLET TERMINE"
echo "=========================================="
echo ""
echo "Statut des workspaces :"
echo "  - DEV     : https://app.terraform.io/app/<votre-organisation-tfc>/workspaces/phase5-dev/runs"
echo "  - STAGING : https://app.terraform.io/app/<votre-organisation-tfc>/workspaces/phase5-staging/runs"
echo "  - PROD    : https://app.terraform.io/app/<votre-organisation-tfc>/workspaces/phase5-prod/runs"
echo ""
