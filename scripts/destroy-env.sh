#!/bin/bash

# ========================================
# DESTROY ENV - Phase 5
# ========================================
# Détruit un environnement spécifique

set -e

# ========================================
# PARAMÈTRES
# ========================================

ENVIRONMENT=""

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --environment)
            ENVIRONMENT="$2"
            shift 2
            ;;
        *)
            echo "ERREUR: Paramètre inconnu : $1"
            exit 1
            ;;
    esac
done

if [ -z "$ENVIRONMENT" ]; then
    echo "Usage: $0 --environment <dev|staging|prod>"
    exit 1
fi

WORKSPACE="phase5-security-$ENVIRONMENT"
RESOURCE_GROUP="rg-security-$ENVIRONMENT"

echo "=========================================="
echo "  Destruction Environnement : $ENVIRONMENT"
echo "=========================================="
echo ""

echo "ATTENTION CRITIQUE: Vous allez DETRUIRE l'environnement $ENVIRONMENT"
echo ""
echo "Cela supprimera :"
echo "  - Toutes les ressources Azure"
echo "  - Key Vault (avec période de soft delete)"
echo "  - Storage Account (avec données)"
echo "  - VMs et networking"
echo "  - Bastion"
echo ""
echo "Cette action est IRREVERSIBLE"
echo ""
echo "Tapez 'destroy-$ENVIRONMENT' pour confirmer :"
read -r CONFIRM

if [ "$CONFIRM" != "destroy-$ENVIRONMENT" ]; then
    echo "ANNULE: Destruction annulée"
    exit 0
fi

echo ""

# ========================================
# VÉRIFICATION BRANCHE
# ========================================

echo "[1/4] Vérification Git..."

CURRENT_BRANCH=$(git rev-parse --abbrev-ref HEAD)
echo "INFO: Branche actuelle : $CURRENT_BRANCH"

if [ "$ENVIRONMENT" = "prod" ] && [ "$CURRENT_BRANCH" != "main" ]; then
    echo "ERREUR: Vous devez être sur 'main' pour détruire PROD"
    exit 1
fi

echo ""

# ========================================
# CRÉATION FICHIER DESTROY
# ========================================

echo "[2/4] Préparation de la destruction..."

DESTROY_FILE="environments/$ENVIRONMENT/.destroy"

cat > "$DESTROY_FILE" << EOF
# Fichier marqueur pour destruction
# Créé le: $(date)
# Environnement: $ENVIRONMENT
EOF

git add "$DESTROY_FILE"
git commit -m "destroy: mark $ENVIRONMENT for destruction"

echo "OK: Fichier marqueur créé"
echo ""

# ========================================
# PUSH ET DÉCLENCHEMENT TFC
# ========================================

echo "[3/4] Push et déclenchement TFC..."

git push origin "$CURRENT_BRANCH"

echo ""
echo "INFO: Pour détruire via Terraform Cloud :"
echo ""
echo "1. Aller sur : https://app.terraform.io/app/<votre-organisation-tfc>/workspaces/$WORKSPACE"
echo "2. Cliquer sur 'Settings' > 'Destruction and Deletion'"
echo "3. Cliquer sur 'Queue destroy plan'"
echo "4. Confirmer la destruction"
echo ""
echo "OU utiliser l'API Terraform Cloud (si configurée)"
echo ""

# ========================================
# NETTOYAGE LOCAL
# ========================================

echo "[4/4] Nettoyage local..."

rm -f "$DESTROY_FILE"
git add "$DESTROY_FILE"
git commit -m "cleanup: remove destroy marker for $ENVIRONMENT" || true

echo "OK: Nettoyage terminé"
echo ""

# ========================================
# RÉSUMÉ
# ========================================

echo "=========================================="
echo "  Action Requise"
echo "=========================================="
echo ""
echo "La destruction DOIT être déclenchée manuellement sur TFC :"
echo ""
echo "URL: https://app.terraform.io/app/<votre-organisation-tfc>/workspaces/$WORKSPACE/settings/destruction"
echo ""
echo "Durée estimée de destruction : 10-15 minutes"
echo ""
