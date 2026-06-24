#!/bin/bash

# ========================================
# DEPLOY PROD - Phase 5
# ========================================

set -e

ENVIRONMENT="prod"
WORKSPACE="phase5-security-prod"

echo "=========================================="
echo "  DEPLOIEMENT PRODUCTION"
echo "=========================================="
echo ""

echo "ATTENTION CRITIQUE: Vous allez déployer en PRODUCTION"
echo ""
echo "Checklist obligatoire :"
echo "  [ ] DEV testé et validé"
echo "  [ ] STAGING testé et validé"
echo "  [ ] Code review effectué"
echo "  [ ] Plan TFC vérifié"
echo "  [ ] Backup effectué (si applicable)"
echo ""
echo "Voulez-vous VRAIMENT déployer en PROD ? (yes/no)"
read -r CONFIRM

if [ "$CONFIRM" != "yes" ]; then
    echo "ANNULE: Déploiement annulé"
    exit 1
fi

echo ""

# Vérification branche
echo "[1/4] Vérification..."

CURRENT_BRANCH=$(git rev-parse --abbrev-ref HEAD)
echo "INFO: Branche actuelle : $CURRENT_BRANCH"

if [ "$CURRENT_BRANCH" != "main" ]; then
    echo "ERREUR: Vous devez être sur 'main' pour déployer en PROD"
    exit 1
fi

echo ""

# Commit
echo "[2/4] Commit et push..."

if [ -n "$(git status --porcelain)" ]; then
    echo "Entrez le message de commit (PROD) :"
    read -r COMMIT_MSG
    
    git add .
    git commit -m "prod: $COMMIT_MSG"
fi

git push origin main

echo "OK: Code poussé vers GitHub"
echo ""

# TFC
echo "[3/4] Déclenchement TFC PROD..."
echo ""
echo "ATTENTION: Vérifiez le plan avant d'approuver"
echo ""
echo "URL: Run Terraform Cloud :"
echo "   https://app.terraform.io/app/<votre-organisation-tfc>/workspaces/$WORKSPACE/runs"
echo ""

# Fin
echo "[4/4] Terminé"
echo ""
echo "OK: Déploiement PROD lancé"
echo "   ATTENTION: VERIFIEZ LE PLAN AVANT D'APPROUVER"
echo "   Durée estimée : 15-20 minutes"
echo ""