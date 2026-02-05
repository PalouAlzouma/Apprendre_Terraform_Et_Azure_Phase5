#!/bin/bash

# ========================================
# ADD SECRET - Phase 5
# ========================================
# Ajoute un secret dans Key Vault

set -e

# ========================================
# PARAMÈTRES
# ========================================

VAULT_NAME=""
SECRET_NAME=""
SECRET_VALUE=""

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
        --secret-value)
            SECRET_VALUE="$2"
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

if [ -z "$VAULT_NAME" ] || [ -z "$SECRET_NAME" ] || [ -z "$SECRET_VALUE" ]; then
    echo "Usage: $0 --vault-name <name> --secret-name <name> --secret-value <value>"
    echo ""
    echo "Exemple:"
    echo "  $0 \\"
    echo "    --vault-name kv-security-dev-xxxxx \\"
    echo "    --secret-name 'api-key-stripe' \\"
    echo "    --secret-value 'sk_test_123456789'"
    exit 1
fi

echo "=========================================="
echo "  Ajout d'un Secret dans Key Vault"
echo "=========================================="
echo ""

# ========================================
# CONNEXION AZURE
# ========================================

echo "[1/4] Vérification de la connexion Azure..."

if ! az account show &> /dev/null; then
    echo "INFO: Connexion à Azure..."
    az login
fi

echo "OK: Connecté à Azure"
echo ""

# ========================================
# VÉRIFICATION KEY VAULT
# ========================================

echo "[2/4] Vérification du Key Vault..."

if ! az keyvault show --name "$VAULT_NAME" &> /dev/null; then
    echo "ERREUR: Key Vault '$VAULT_NAME' introuvable"
    exit 1
fi

echo "OK: Key Vault trouvé : $VAULT_NAME"
echo ""

# ========================================
# VÉRIFICATION SECRET EXISTANT
# ========================================

echo "[3/4] Vérification du secret..."

EXISTING_SECRET=$(az keyvault secret show \
  --vault-name "$VAULT_NAME" \
  --name "$SECRET_NAME" \
  --query "id" -o tsv 2>/dev/null || echo "")

if [ -n "$EXISTING_SECRET" ]; then
    echo "ATTENTION: Le secret '$SECRET_NAME' existe déjà"
    echo ""
    echo "Voulez-vous le remplacer ? (y/n)"
    read -r REPLACE
    
    if [ "$REPLACE" != "y" ]; then
        echo "ANNULE: Opération annulée"
        exit 0
    fi
    
    echo "INFO: Remplacement du secret existant"
fi

echo ""

# ========================================
# AJOUT DU SECRET
# ========================================

echo "[4/4] Ajout du secret..."

az keyvault secret set \
  --vault-name "$VAULT_NAME" \
  --name "$SECRET_NAME" \
  --value "$SECRET_VALUE" \
  --output none

if [ $? -eq 0 ]; then
    echo "OK: Secret ajouté avec succès"
else
    echo "ERREUR: Échec de l'ajout du secret"
    exit 1
fi

echo ""

# ========================================
# VÉRIFICATION
# ========================================

echo "Vérification du secret..."

SECRET_ID=$(az keyvault secret show \
  --vault-name "$VAULT_NAME" \
  --name "$SECRET_NAME" \
  --query "id" -o tsv)

echo "OK: Secret ID : $SECRET_ID"
echo ""

# ========================================
# RÉSUMÉ
# ========================================

echo "=========================================="
echo "  Résumé"
echo "=========================================="
echo ""
echo "Key Vault     : $VAULT_NAME"
echo "Secret Name   : $SECRET_NAME"
echo "Secret ID     : $SECRET_ID"
echo "Statut        : Créé/Mis à jour"
echo ""
echo "Pour lire le secret depuis une VM :"
echo "  az keyvault secret show \\"
echo "    --vault-name $VAULT_NAME \\"
echo "    --name $SECRET_NAME \\"
echo "    --query value -o tsv"
echo ""