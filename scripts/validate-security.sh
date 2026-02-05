#!/bin/bash

# ========================================
# VALIDATE SECURITY - Phase 5
# ========================================
# Valide la configuration de sécurité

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

echo "=========================================="
echo "  Validation Sécurité - $ENVIRONMENT"
echo "=========================================="
echo ""

# ========================================
# CONNEXION AZURE
# ========================================

echo "[1/8] Connexion Azure..."

if ! az account show &> /dev/null; then
    az login
fi

RESOURCE_GROUP="rg-security-$ENVIRONMENT"

echo "OK: Resource Group : $RESOURCE_GROUP"
echo ""

# ========================================
# VÉRIFICATION KEY VAULT
# ========================================

echo "[2/8] Vérification Key Vault..."

KEYVAULT_NAME=$(az keyvault list \
  --resource-group "$RESOURCE_GROUP" \
  --query "[0].name" -o tsv)

if [ -z "$KEYVAULT_NAME" ]; then
    echo "ERREUR: Aucun Key Vault trouvé"
    exit 1
fi

echo "OK: Key Vault trouvé : $KEYVAULT_NAME"

# Vérifier Private Endpoint
PUBLIC_ACCESS=$(az keyvault show \
  --name "$KEYVAULT_NAME" \
  --query "properties.publicNetworkAccess" -o tsv)

if [ "$PUBLIC_ACCESS" = "Disabled" ]; then
    echo "OK: Accès public désactivé"
else
    echo "ATTENTION: Accès public activé"
fi

# Vérifier RBAC
RBAC_ENABLED=$(az keyvault show \
  --name "$KEYVAULT_NAME" \
  --query "properties.enableRbacAuthorization" -o tsv)

if [ "$RBAC_ENABLED" = "true" ]; then
    echo "OK: RBAC activé"
else
    echo "ATTENTION: RBAC non activé"
fi

# Vérifier Soft Delete
SOFT_DELETE=$(az keyvault show \
  --name "$KEYVAULT_NAME" \
  --query "properties.enableSoftDelete" -o tsv)

if [ "$SOFT_DELETE" = "true" ]; then
    echo "OK: Soft Delete activé"
else
    echo "ERREUR: Soft Delete désactivé"
fi

# Vérifier Purge Protection
PURGE_PROTECTION=$(az keyvault show \
  --name "$KEYVAULT_NAME" \
  --query "properties.enablePurgeProtection" -o tsv)

if [ "$PURGE_PROTECTION" = "true" ]; then
    echo "OK: Purge Protection activé"
else
    if [ "$ENVIRONMENT" = "prod" ]; then
        echo "ERREUR: Purge Protection désactivé en PROD"
    else
        echo "ATTENTION: Purge Protection désactivé"
    fi
fi

echo ""

# ========================================
# VÉRIFICATION PRIVATE ENDPOINT KEY VAULT
# ========================================

echo "[3/8] Vérification Private Endpoint Key Vault..."

PE_KV_COUNT=$(az network private-endpoint list \
  --resource-group "$RESOURCE_GROUP" \
  --query "length([?contains(name, 'keyvault')])" -o tsv)

if [ "$PE_KV_COUNT" -gt 0 ]; then
    echo "OK: Private Endpoint Key Vault configuré"
    
    PE_KV_IP=$(az network private-endpoint list \
      --resource-group "$RESOURCE_GROUP" \
      --query "[?contains(name, 'keyvault')].customDnsConfigs[0].ipAddresses[0]" -o tsv)
    
    echo "INFO: IP privée : $PE_KV_IP"
else
    echo "ERREUR: Aucun Private Endpoint trouvé pour Key Vault"
fi

echo ""

# ========================================
# VÉRIFICATION MANAGED IDENTITY
# ========================================

echo "[4/8] Vérification Managed Identity..."

MI_COUNT=$(az identity list \
  --resource-group "$RESOURCE_GROUP" \
  --query "length([])" -o tsv)

if [ "$MI_COUNT" -gt 0 ]; then
    echo "OK: Managed Identity configurée"
    
    MI_NAME=$(az identity list \
      --resource-group "$RESOURCE_GROUP" \
      --query "[0].name" -o tsv)
    
    echo "INFO: Identity : $MI_NAME"
else
    echo "ERREUR: Aucune Managed Identity trouvée"
fi

echo ""

# ========================================
# VÉRIFICATION STORAGE ACCOUNT
# ========================================

echo "[5/8] Vérification Storage Account..."

STORAGE_NAME=$(az storage account list \
  --resource-group "$RESOURCE_GROUP" \
  --query "[0].name" -o tsv)

if [ -z "$STORAGE_NAME" ]; then
    echo "ERREUR: Aucun Storage Account trouvé"
else
    echo "OK: Storage Account trouvé : $STORAGE_NAME"
    
    # Vérifier accès public
    PUBLIC_ACCESS=$(az storage account show \
      --name "$STORAGE_NAME" \
      --resource-group "$RESOURCE_GROUP" \
      --query "publicNetworkAccess" -o tsv)
    
    if [ "$PUBLIC_ACCESS" = "Disabled" ]; then
        echo "OK: Accès public désactivé"
    else
        echo "ATTENTION: Accès public activé"
    fi
    
    # Vérifier HTTPS
    HTTPS_ONLY=$(az storage account show \
      --name "$STORAGE_NAME" \
      --resource-group "$RESOURCE_GROUP" \
      --query "enableHttpsTrafficOnly" -o tsv)
    
    if [ "$HTTPS_ONLY" = "true" ]; then
        echo "OK: HTTPS obligatoire"
    else
        echo "ERREUR: HTTPS non obligatoire"
    fi
fi

echo ""

# ========================================
# VÉRIFICATION PRIVATE ENDPOINT STORAGE
# ========================================

echo "[6/8] Vérification Private Endpoint Storage..."

PE_STORAGE_COUNT=$(az network private-endpoint list \
  --resource-group "$RESOURCE_GROUP" \
  --query "length([?contains(name, 'storage')])" -o tsv)

if [ "$PE_STORAGE_COUNT" -gt 0 ]; then
    echo "OK: Private Endpoint Storage configuré"
else
    echo "ERREUR: Aucun Private Endpoint trouvé pour Storage"
fi

echo ""

# ========================================
# VÉRIFICATION VM
# ========================================

echo "[7/8] Vérification VM..."

VM_COUNT=$(az vm list \
  --resource-group "$RESOURCE_GROUP" \
  --query "length([])" -o tsv)

if [ "$VM_COUNT" -gt 0 ]; then
    echo "OK: VM trouvée"
    
    VM_NAME=$(az vm list \
      --resource-group "$RESOURCE_GROUP" \
      --query "[0].name" -o tsv)
    
    # Vérifier Managed Identity
    VM_IDENTITY=$(az vm show \
      --resource-group "$RESOURCE_GROUP" \
      --name "$VM_NAME" \
      --query "identity.type" -o tsv)
    
    if [ "$VM_IDENTITY" = "UserAssigned" ]; then
        echo "OK: Managed Identity attachée à la VM"
    else
        echo "ERREUR: Aucune Managed Identity sur la VM"
    fi
else
    echo "ATTENTION: Aucune VM trouvée"
fi

echo ""

# ========================================
# VÉRIFICATION BASTION
# ========================================

echo "[8/8] Vérification Bastion..."

BASTION_COUNT=$(az network bastion list \
  --resource-group "$RESOURCE_GROUP" \
  --query "length([])" -o tsv)

if [ "$BASTION_COUNT" -gt 0 ]; then
    echo "OK: Azure Bastion configuré"
else
    echo "ATTENTION: Aucun Bastion trouvé"
fi

echo ""

# ========================================
# RÉSUMÉ
# ========================================

echo "=========================================="
echo "  Résumé de la Validation"
echo "=========================================="
echo ""
echo "Environnement       : $ENVIRONMENT"
echo "Resource Group      : $RESOURCE_GROUP"
echo ""
echo "Checklist Sécurité :"
echo "  [ ] Key Vault - Private Endpoint"
echo "  [ ] Key Vault - Accès public désactivé"
echo "  [ ] Key Vault - RBAC activé"
echo "  [ ] Key Vault - Soft Delete activé"
echo "  [ ] Key Vault - Purge Protection (si PROD)"
echo "  [ ] Storage - Private Endpoint"
echo "  [ ] Storage - Accès public désactivé"
echo "  [ ] Storage - HTTPS obligatoire"
echo "  [ ] Managed Identity configurée"
echo "  [ ] VM avec Managed Identity"
echo "  [ ] Azure Bastion déployé"
echo ""
echo "Vérifiez manuellement les éléments non validés"
echo ""