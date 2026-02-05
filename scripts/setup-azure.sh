#!/bin/bash

# ========================================
# SETUP AZURE - Phase 5
# ========================================
# Configure Azure Service Principal et prépare TFC

set -e

echo "=========================================="
echo "  Configuration Azure pour Phase 5"
echo "=========================================="
echo ""

# ========================================
# 1. VÉRIFICATIONS
# ========================================

echo "[1/6] Vérification des prérequis..."

# Azure CLI
if ! command -v az &> /dev/null; then
    echo "ERREUR: Azure CLI n'est pas installé"
    exit 1
fi

# Git
if ! command -v git &> /dev/null; then
    echo "ERREUR: Git n'est pas installé"
    exit 1
fi

echo "OK: Prérequis vérifiés"
echo ""

# ========================================
# 2. CONNEXION AZURE
# ========================================

echo "[2/6] Connexion à Azure..."

az login

SUBSCRIPTION_ID=$(az account show --query id -o tsv)
TENANT_ID=$(az account show --query tenantId -o tsv)

echo "OK: Connecté à la subscription : $SUBSCRIPTION_ID"
echo ""

# ========================================
# 3. CRÉATION SERVICE PRINCIPAL
# ========================================

echo "[3/6] Création du Service Principal..."

SP_NAME="sp-terraform-phase5"

# Vérifier si le SP existe déjà
EXISTING_SP=$(az ad sp list --display-name "$SP_NAME" --query "[0].appId" -o tsv)

if [ -n "$EXISTING_SP" ]; then
    echo "ATTENTION: Service Principal existe déjà : $SP_NAME"
    echo "Voulez-vous le recréer ? (y/n)"
    read -r RECREATE
    
    if [ "$RECREATE" = "y" ]; then
        echo "Suppression de l'ancien SP..."
        az ad sp delete --id "$EXISTING_SP"
        sleep 5
    else
        echo "Utilisation du SP existant"
        CLIENT_ID="$EXISTING_SP"
    fi
fi

if [ -z "$CLIENT_ID" ]; then
    echo "Création du nouveau Service Principal..."
    
    SP_OUTPUT=$(az ad sp create-for-rbac \
        --name "$SP_NAME" \
        --role Contributor \
        --scopes "/subscriptions/$SUBSCRIPTION_ID")
    
    CLIENT_ID=$(echo "$SP_OUTPUT" | jq -r '.appId')
    CLIENT_SECRET=$(echo "$SP_OUTPUT" | jq -r '.password')
    
    echo "OK: Service Principal créé"
    echo "   CLIENT_ID: $CLIENT_ID"
fi

echo ""

# ========================================
# 4. GÉNÉRATION CLÉS SSH
# ========================================

echo "[4/6] Génération des clés SSH..."

SSH_KEY_PATH="$HOME/.ssh/id_rsa_phase5"

if [ -f "$SSH_KEY_PATH" ]; then
    echo "ATTENTION: Clé SSH existe déjà : $SSH_KEY_PATH"
    echo "Utilisation de la clé existante"
else
    ssh-keygen -t rsa -b 4096 -f "$SSH_KEY_PATH" -N "" -C "phase5-security"
    echo "OK: Clé SSH générée"
fi

SSH_PUBLIC_KEY=$(cat "${SSH_KEY_PATH}.pub")

echo ""

# ========================================
# 5. GÉNÉRATION NOMS UNIQUES
# ========================================

echo "[5/6] Génération des noms uniques..."

# Générer un suffixe unique (5 caractères alphanumériques)
UNIQUE_SUFFIX=$(echo "$RANDOM$RANDOM" | md5sum | cut -c1-5)

KV_DEV="kv-security-dev-${UNIQUE_SUFFIX}"
KV_STAGING="kv-security-stg-${UNIQUE_SUFFIX}"
KV_PROD="kv-security-prod-${UNIQUE_SUFFIX}"

ST_DEV="stsecuritydev${UNIQUE_SUFFIX}"
ST_STAGING="stsecuritystg${UNIQUE_SUFFIX}"
ST_PROD="stsecurityprod${UNIQUE_SUFFIX}"

echo "OK: Noms générés avec suffixe : $UNIQUE_SUFFIX"
echo ""

# ========================================
# 6. AFFICHAGE DES VARIABLES TFC
# ========================================

echo "[6/6] Configuration Terraform Cloud..."
echo ""
echo "=========================================="
echo "  VARIABLES À CONFIGURER DANS TFC"
echo "=========================================="
echo ""
echo "Copiez ces variables dans Terraform Cloud :"
echo ""
echo "--- Environment Variables (Sensitive) ---"
echo ""
echo "ARM_SUBSCRIPTION_ID = $SUBSCRIPTION_ID"
echo "ARM_TENANT_ID = $TENANT_ID"
echo "ARM_CLIENT_ID = $CLIENT_ID"
echo "ARM_CLIENT_SECRET = $CLIENT_SECRET"
echo ""
echo "--- Terraform Variables ---"
echo ""
echo "ssh_public_key (Sensitive, HCL) ="
echo "$SSH_PUBLIC_KEY"
echo ""
echo "--- Variables par Workspace ---"
echo ""
echo "Workspace: phase5-security-dev"
echo "  key_vault_name = \"$KV_DEV\""
echo "  storage_account_name = \"$ST_DEV\""
echo ""
echo "Workspace: phase5-security-staging"
echo "  key_vault_name = \"$KV_STAGING\""
echo "  storage_account_name = \"$ST_STAGING\""
echo ""
echo "Workspace: phase5-security-prod"
echo "  key_vault_name = \"$KV_PROD\""
echo "  storage_account_name = \"$ST_PROD\""
echo ""
echo "=========================================="
echo ""
echo "OK: Configuration terminée"
echo ""
echo "Prochaines étapes :"
echo "1. Créer les workspaces TFC : phase5-security-dev, phase5-security-staging, phase5-security-prod"
echo "2. Connecter le repository GitHub à TFC"
echo "3. Configurer les variables ci-dessus dans TFC"
echo "4. Exécuter : ./scripts/deploy-dev.sh"
echo ""