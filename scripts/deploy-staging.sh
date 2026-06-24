#!/bin/bash

# ========================================
# DEPLOY STAGING - Phase 5
# ========================================

set -e

ENVIRONMENT="staging"
WORKSPACE="phase5-security-staging"

echo "=========================================="
echo "  Déploiement STAGING via TFC"
echo "=========================================="
echo ""

echo "ATTENTION: Déploiement en STAGING"
echo ""
echo "Assurez-vous que :"
echo "  1. DEV fonctionne correctement"
echo "  2. Les changements ont été testés en DEV"
echo "  3. Le code est sur la branche 'main' ou 'staging'"
echo ""
echo "Voulez-vous continuer ? (y/n)"
read -r CONTINUE

if [ "$CONTINUE" != "y" ]; then
    echo "ANNULE: Déploiement annulé"
    exit 1
fi

echo ""

# Vérifications
echo "[1/4] Vérification..."

CURRENT_BRANCH=$(git rev-parse --abbrev-ref HEAD)
echo "INFO: Branche actuelle : $CURRENT_BRANCH"

if [ "$CURRENT_BRANCH" != "main" ] && [ "$CURRENT_BRANCH" != "staging" ]; then
    echo "ATTENTION: Vous n'êtes pas sur 'main' ou 'staging'"
    echo "Voulez-vous continuer quand même ? (y/n)"
    read -r FORCE_CONTINUE
    
    if [ "$FORCE_CONTINUE" != "y" ]; then
        echo "ANNULE: Déploiement annulé"
        exit 1
    fi
fi

echo ""

# Commit & Push
echo "[2/4] Commit et push..."

if [ -n "$(git status --porcelain)" ]; then
    echo "Entrez le message de commit :"
    read -r COMMIT_MSG
    
    git add .
    git commit -m "$COMMIT_MSG"
fi

git push origin "$CURRENT_BRANCH"

echo "OK: Code poussé vers GitHub"
echo ""

# TFC
echo "[3/4] Déclenchement TFC..."
echo ""
echo "URL: Run Terraform Cloud :"
echo "   https://app.terraform.io/app/<votre-organisation-tfc>/workspaces/$WORKSPACE/runs"
echo ""

# Fin
echo "[4/4] Terminé"
echo ""
echo "OK: Déploiement STAGING lancé"
echo "   Durée estimée : 10-15 minutes"
echo ""
