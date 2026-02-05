#!/bin/bash

# ========================================
# TEST MANAGED IDENTITY - Phase 5
# ========================================
# Script à exécuter DEPUIS la VM (via Bastion)
# pour tester l'accès Key Vault via Managed Identity

set -e

echo "=========================================="
echo "  Test Managed Identity"
echo "=========================================="
echo ""

# ========================================
# VÉRIFICATIONS
# ========================================

echo "[1/5] Vérification de l'environnement..."

# Azure CLI installé
if ! command -v az &> /dev/null; then
    echo "ERREUR: Azure CLI n'est pas installé"
    echo "Installation..."
    curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash
fi

echo "OK: Azure CLI disponible"
echo ""

# ========================================
# TEST IMDS
# ========================================

echo "[2/5] Test Instance Metadata Service (IMDS)..."

IMDS_RESPONSE=$(curl -s -H "Metadata: true" \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://vault.azure.net" \
  2>&1)

if echo "$IMDS_RESPONSE" | grep -q "access_token"; then
    echo "OK: IMDS répond correctement"
    echo "INFO: Token obtenu avec succès"
else
    echo "ERREUR: IMDS ne répond pas"
    echo "Réponse: $IMDS_RESPONSE"
    exit 1
fi

echo ""

# ========================================
# LOGIN AVEC MANAGED IDENTITY
# ========================================

echo "[3/5] Login Azure avec Managed Identity..."

az login --identity

if [ $? -eq 0 ]; then
    echo "OK: Login réussi avec Managed Identity"
else
    echo "ERREUR: Échec du login avec Managed Identity"
    exit 1
fi

echo ""

# ========================================
# LISTE DES KEY VAULTS
# ========================================

echo "[4/5] Liste des Key Vaults accessibles..."

RESOURCE_GROUP=$(curl -s -H "Metadata: true" \
  "http://169.254.169.254/metadata/instance?api-version=2021-02-01" \
  | jq -r '.compute.resourceGroupName')

echo "INFO: Resource Group détecté : $RESOURCE_GROUP"

KEYVAULT_NAME=$(az keyvault list \
  --resource-group "$RESOURCE_GROUP" \
  --query "[0].name" -o tsv)

if [ -z "$KEYVAULT_NAME" ]; then
    echo "ERREUR: Aucun Key Vault trouvé dans le RG"
    exit 1
fi

echo "OK: Key Vault trouvé : $KEYVAULT_NAME"
echo ""

# ========================================
# TEST LECTURE SECRETS
# ========================================

echo "[5/5] Test de lecture des secrets..."

# Lister les secrets
echo "INFO: Liste des secrets disponibles :"
az keyvault secret list \
  --vault-name "$KEYVAULT_NAME" \
  --query "[].name" -o tsv

echo ""

# Lire le secret db-password
echo "INFO: Lecture du secret 'db-password' :"
DB_PASSWORD=$(az keyvault secret show \
  --vault-name "$KEYVAULT_NAME" \
  --name "db-password" \
  --query "value" -o tsv 2>&1)

if [ $? -eq 0 ]; then
    echo "OK: Secret lu avec succès"
    echo "INFO: Longueur du password : ${#DB_PASSWORD} caractères"
else
    echo "ERREUR: Échec de lecture du secret"
    echo "Réponse: $DB_PASSWORD"
    exit 1
fi

echo ""

# Lire le secret api-key
echo "INFO: Lecture du secret 'api-key' :"
API_KEY=$(az keyvault secret show \
  --vault-name "$KEYVAULT_NAME" \
  --name "api-key" \
  --query "value" -o tsv 2>&1)

if [ $? -eq 0 ]; then
    echo "OK: Secret lu avec succès"
    echo "INFO: Longueur de l'API key : ${#API_KEY} caractères"
else
    echo "ERREUR: Échec de lecture du secret"
    echo "Réponse: $API_KEY"
fi

echo ""

# ========================================
# RÉSUMÉ
# ========================================

echo "=========================================="
echo "  Résumé des Tests"
echo "=========================================="
echo ""
echo "IMDS              : OK"
echo "Managed Identity  : OK"
echo "Key Vault Access  : OK"
echo "Secrets Read      : OK"
echo ""
echo "CONCLUSION: Managed Identity fonctionne correctement"
echo ""