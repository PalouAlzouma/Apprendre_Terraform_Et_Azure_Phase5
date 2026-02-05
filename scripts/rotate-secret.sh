#!/bin/bash

# ========================================
# ROTATE SECRET - Phase 5
# ========================================
# Rotation d'un secret dans Key Vault

set -e

# ========================================
# PARAMÈTRES
# ========================================

VAULT_NAME=""
SECRET_NAME=""
SECRET_LENGTH=32

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --vault-name)
            VAULT_NAME="$2"
            shift 2
            ;;
        --secret-name)
            SECRET_NAME="$2"
            shift 2
            ;;
        --length)
            SECRET_LENGTH="$2"
            shift 2
            ;;
        *)
            echo "ERREUR: Paramètre inconnu : $1"
            exit 1
            ;;
    esac
done

# ========================================
# VÉRIFICATIONS
# ========================================

if [ -z "$VAULT_NAME" ] || [ -z "$SECRET_NAME" ]; then
    echo "Usage: $0 --vault-name <name> --secret-name <name> [--length <length>]"
    echo ""
    echo "Exemple:"
    echo "  $0 \\"
    echo "    --vault-name kv-security-dev-xxxxx \\"
    echo "    --secret-name 'db-password' \\"
    echo "    --length 32"
    exit 1
fi

echo "=========================================="
echo "  Rotation de Secret"
echo "=========================================="
echo ""

# ========================================
# CONNEXION AZURE
# ========================================

echo "[1/5] Vérification de la connexion Azure..."

if ! az account show &> /dev/null; then
    echo "INFO: Connexion à Azure..."
    az login
fi

echo "OK: Connecté à Azure"
echo ""

# ========================================
# VÉRIFICATION KEY VAULT
# ========================================

echo "[2/5] Vérification du Key Vault..."

if ! az keyvault show --name "$VAULT_NAME" &> /dev/null; then
    echo "ERREUR: Key Vault '$VAULT_NAME' introuvable"
    exit 1
fi

echo "OK: Key Vault trouvé : $VAULT_NAME"
echo ""

# ========================================
# LECTURE ANCIEN SECRET
# ========================================

echo "[3/5] Lecture de l'ancien secret..."

OLD_SECRET=$(az keyvault secret show \
  --vault-name "$VAULT_NAME" \
  --name "$SECRET_NAME" \
  --query "value" -o tsv 2>/dev/null || echo "")

if [ -z "$OLD_SECRET" ]; then
    echo "ERREUR: Secret '$SECRET_NAME' introuvable"
    exit 1
fi

echo "OK: Ancien secret trouvé (longueur: ${#OLD_SECRET} caractères)"
echo ""

# ========================================
# GÉNÉRATION NOUVEAU SECRET
# ========================================

echo "[4/5] Génération d'un nouveau secret..."

# Générer un secret aléatoire sécurisé
NEW_SECRET=$(openssl rand -base64 "$SECRET_LENGTH" | tr -d "=+/" | cut -c1-"$SECRET_LENGTH")

echo "OK: Nouveau secret généré (longueur: ${#NEW_SECRET} caractères)"
echo ""

# ========================================
# MISE À JOUR DU SECRET
# ========================================

echo "[5/5] Mise à jour du secret dans Key Vault..."

az keyvault secret set \
  --vault-name "$VAULT_NAME" \
  --name "$SECRET_NAME" \
  --value "$NEW_SECRET" \
  --output none

if [ $? -eq 0 ]; then
    echo "OK: Secret mis à jour avec succès"
else
    echo "ERREUR: Échec de la mise à jour du secret"
    exit 1
fi

echo ""

# ========================================
# AFFICHAGE DES VERSIONS
# ========================================

echo "Historique des versions (5 dernières) :"
echo ""

az keyvault secret list-versions \
  --vault-name "$VAULT_NAME" \
  --name "$SECRET_NAME" \
  --maxresults 5 \
  --query "reverse(sort_by([].{Version:id, Created:attributes.created, Enabled:attributes.enabled}, &Created))" \
  --output table

echo ""

# ========================================
# RÉSUMÉ
# ========================================

echo "=========================================="
echo "  Résumé de la Rotation"
echo "=========================================="
echo ""
echo "Key Vault       : $VAULT_NAME"
echo "Secret Name     : $SECRET_NAME"
echo "Ancien Secret   : ${#OLD_SECRET} caractères"
echo "Nouveau Secret  : ${#NEW_SECRET} caractères"
echo "Statut          : Rotation réussie"
echo ""
echo "ATTENTION: Mettez à jour les applications utilisant ce secret"
echo ""
echo "Pour récupérer le nouveau secret depuis une VM :"
echo "  az keyvault secret show \\"
echo "    --vault-name $VAULT_NAME \\"
echo "    --name $SECRET_NAME \\"
echo "    --query value -o tsv"
echo ""