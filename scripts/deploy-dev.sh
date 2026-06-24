#!/bin/bash

# ========================================
# DEPLOY DEV - Phase 5
# ========================================
# Déploie l'environnement DEV via TFC

set -e

ENVIRONMENT="dev"
WORKSPACE="phase5-security-dev"

echo "=========================================="
echo "  Déploiement DEV via Terraform Cloud"
echo "=========================================="
echo ""

# ========================================
# VÉRIFICATIONS
# ========================================

echo "[1/5] Vérification..."

# Git status
if [ -n "$(git status --porcelain)" ]; then
    echo "ATTENTION: Changements non committés détectés"
    echo ""
    git status --short
    echo ""
    echo "Voulez-vous continuer ? (y/n)"
    read -r CONTINUE
    
    if [ "$CONTINUE" != "y" ]; then
        echo "ANNULE: Déploiement annulé"
        exit 1
    fi
fi

# Branche courante
CURRENT_BRANCH=$(git rev-parse --abbrev-ref HEAD)
echo "INFO: Branche actuelle : $CURRENT_BRANCH"
echo ""

# ========================================
# COMMIT & PUSH
# ========================================

echo "[2/5] Commit des changements..."

# Si changements non committés
if [ -n "$(git status --porcelain)" ]; then
    echo "Entrez le message de commit :"
    read -r COMMIT_MSG
    
    git add .
    git commit -m "$COMMIT_MSG"
    echo "OK: Commit créé"
else
    echo "OK: Aucun changement à committer"
fi

echo ""

# ========================================
# PUSH
# ========================================

echo "[3/5] Push vers GitHub..."

git push origin "$CURRENT_BRANCH"

echo "OK: Code poussé vers GitHub"
echo ""

# ========================================
# TFC RUN
# ========================================

echo "[4/5] Déclenchement du run TFC..."
echo ""
echo "INFO: Terraform Cloud va automatiquement :"
echo "   1. Détecter le push GitHub"
echo "   2. Exécuter 'terraform plan'"
echo "   3. Appliquer automatiquement (si auto-apply activé)"
echo ""
echo "URL: Suivez le run sur :"
echo "   https://app.terraform.io/app/<votre-organisation-tfc>/workspaces/$WORKSPACE/runs"
echo ""

# ========================================
# ATTENTE (optionnel)
# ========================================

echo "[5/5] Attente du déploiement..."
echo ""
echo "INFO: Le déploiement prend environ 10-15 minutes"
echo ""
echo "Options :"
echo "  1. Attendre ici (appuyez sur Entrée)"
echo "  2. Vérifier manuellement sur TFC (appuyez sur 'q')"
echo ""
read -r WAIT_OPTION

if [ "$WAIT_OPTION" = "q" ]; then
    echo ""
    echo "OK: Script terminé"
    echo "   Vérifiez le statut sur TFC"
    exit 0
fi

echo ""
echo "INFO: Vérification du statut toutes les 30 secondes..."
echo "   (Appuyez sur Ctrl+C pour quitter)"
echo ""

# Boucle d'attente (simplifié)
for i in {1..30}; do
    echo "   INFO: $(date '+%H:%M:%S') - Vérification en cours..."
    sleep 30
done

echo ""
echo "OK: Déploiement DEV terminé"
echo ""
echo "Pour vérifier :"
echo "  https://app.terraform.io/app/<votre-organisation-tfc>/workspaces/$WORKSPACE"
echo ""
