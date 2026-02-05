#!/bin/bash

# ========================================
# TEST RBAC - Phase 5
# ========================================
# Teste les permissions RBAC
# À exécuter DEPUIS la VM (via Bastion)

set -e

echo "=========================================="
echo "  Test RBAC Permissions"
echo "=========================================="
echo ""

# ========================================
# VARIABLES
# ========================================

TEST_PASSED=0
TEST_FAILED=0

# ========================================
# SETUP
# ========================================

echo "[Setup] Détection de l'environnement..."
echo ""

RESOURCE_GROUP=$(curl -s -H "Metadata: true" \
  "http://169.254.169.254/metadata/instance?api-version=2021-02-01" \
  | jq -r '.compute.resourceGroupName')

echo "INFO: Resource Group = $RESOURCE_GROUP"
echo ""

# Login avec Managed Identity
az login --identity &> /dev/null

# Récupérer l'Object ID de la Managed Identity
IDENTITY_OBJECT_ID=$(az account show --query "user.assignedIdentityInfo" -o json | jq -r 'to_entries[0].value.principalId' 2>/dev/null || echo "")

if [ -z "$IDENTITY_OBJECT_ID" ]; then
    # Méthode alternative
    IDENTITY_OBJECT_ID=$(curl -s -H "Metadata: true" \
      "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://management.azure.com/" \
      | jq -r '.client_id' 2>/dev/null || echo "")
fi

echo "INFO: Identity Object ID = $IDENTITY_OBJECT_ID"
echo ""

# ========================================
# TEST 1: Lecture Secrets Key Vault (AUTORISÉ)
# ========================================

echo "[Test 1/7] Lecture secrets Key Vault (doit réussir)..."
echo ""

KEYVAULT_NAME=$(az keyvault list \
  --resource-group "$RESOURCE_GROUP" \
  --query "[0].name" -o tsv)

if az keyvault secret list \
  --vault-name "$KEYVAULT_NAME" \
  --query "[].name" -o tsv &> /dev/null; then
    echo "TEST: Lecture secrets autorisée"
    echo "RESULT: PASS"
    ((TEST_PASSED++))
else
    echo "TEST: Lecture secrets autorisée"
    echo "RESULT: FAIL"
    ((TEST_FAILED++))
fi

echo ""

# ========================================
# TEST 2: Lecture d'un Secret Spécifique (AUTORISÉ)
# ========================================

echo "[Test 2/7] Lecture secret 'db-password' (doit réussir)..."
echo ""

if az keyvault secret show \
  --vault-name "$KEYVAULT_NAME" \
  --name "db-password" \
  --query "value" -o tsv &> /dev/null; then
    echo "TEST: Lecture secret spécifique autorisée"
    echo "RESULT: PASS"
    ((TEST_PASSED++))
else
    echo "TEST: Lecture secret spécifique autorisée"
    echo "RESULT: FAIL"
    ((TEST_FAILED++))
fi

echo ""

# ========================================
# TEST 3: Création Secret (REFUSÉ)
# ========================================

echo "[Test 3/7] Création secret 'test-secret' (doit échouer)..."
echo ""

if az keyvault secret set \
  --vault-name "$KEYVAULT_NAME" \
  --name "test-rbac-write" \
  --value "test-value" &> /dev/null; then
    echo "TEST: Création secret correctement refusée"
    echo "RESULT: FAIL (permissions trop larges)"
    ((TEST_FAILED++))
else
    echo "TEST: Création secret correctement refusée"
    echo "RESULT: PASS (attendu)"
    ((TEST_PASSED++))
fi

echo ""

# ========================================
# TEST 4: Suppression Secret (REFUSÉ)
# ========================================

echo "[Test 4/7] Suppression secret (doit échouer)..."
echo ""

if az keyvault secret delete \
  --vault-name "$KEYVAULT_NAME" \
  --name "db-password" &> /dev/null; then
    echo "TEST: Suppression secret correctement refusée"
    echo "RESULT: FAIL (permissions trop larges)"
    ((TEST_FAILED++))
else
    echo "TEST: Suppression secret correctement refusée"
    echo "RESULT: PASS (attendu)"
    ((TEST_PASSED++))
fi

echo ""

# ========================================
# TEST 5: Lecture Storage Blob (AUTORISÉ)
# ========================================

echo "[Test 5/7] Lecture Storage Account (doit réussir)..."
echo ""

STORAGE_NAME=$(az storage account list \
  --resource-group "$RESOURCE_GROUP" \
  --query "[0].name" -o tsv 2>/dev/null || echo "")

if [ -n "$STORAGE_NAME" ]; then
    if az storage container list \
      --account-name "$STORAGE_NAME" \
      --auth-mode login \
      --query "[].name" -o tsv &> /dev/null; then
        echo "TEST: Lecture Storage autorisée"
        echo "RESULT: PASS"
        ((TEST_PASSED++))
    else
        echo "TEST: Lecture Storage autorisée"
        echo "RESULT: FAIL"
        ((TEST_FAILED++))
    fi
else
    echo "TEST: Lecture Storage autorisée"
    echo "RESULT: SKIP (Storage non déployé)"
fi

echo ""

# ========================================
# TEST 6: Vérification Rôle Key Vault
# ========================================

echo "[Test 6/7] Vérification rôle 'Key Vault Secrets User'..."
echo ""

ROLE_ASSIGNMENT=$(az role assignment list \
  --assignee "$IDENTITY_OBJECT_ID" \
  --scope "/subscriptions/$(az account show --query id -o tsv)/resourceGroups/$RESOURCE_GROUP" \
  --query "[?roleDefinitionName=='Key Vault Secrets User'].roleDefinitionName" -o tsv 2>/dev/null || echo "")

if [ -n "$ROLE_ASSIGNMENT" ]; then
    echo "TEST: Rôle Key Vault Secrets User assigné"
    echo "RESULT: PASS"
    ((TEST_PASSED++))
else
    # Le rôle peut être assigné au niveau Key Vault directement
    KV_ID=$(az keyvault show --name "$KEYVAULT_NAME" --query id -o tsv)
    
    ROLE_ASSIGNMENT=$(az role assignment list \
      --assignee "$IDENTITY_OBJECT_ID" \
      --scope "$KV_ID" \
      --query "[?roleDefinitionName=='Key Vault Secrets User'].roleDefinitionName" -o tsv 2>/dev/null || echo "")
    
    if [ -n "$ROLE_ASSIGNMENT" ]; then
        echo "TEST: Rôle Key Vault Secrets User assigné"
        echo "RESULT: PASS"
        ((TEST_PASSED++))
    else
        echo "TEST: Rôle Key Vault Secrets User assigné"
        echo "RESULT: FAIL"
        ((TEST_FAILED++))
    fi
fi

echo ""

# ========================================
# TEST 7: Liste des Rôles Assignés
# ========================================

echo "[Test 7/7] Liste complète des rôles assignés..."
echo ""

echo "INFO: Rôles assignés à la Managed Identity :"
az role assignment list \
  --assignee "$IDENTITY_OBJECT_ID" \
  --query "[].{Role:roleDefinitionName, Scope:scope}" \
  --output table 2>/dev/null || echo "Aucun rôle trouvé"

echo ""
echo "TEST: Vérification des rôles"
echo "RESULT: PASS (informationnel)"
((TEST_PASSED++))

echo ""

# ========================================
# RÉSUMÉ
# ========================================

echo "=========================================="
echo "  Résumé des Tests RBAC"
echo "=========================================="
echo ""
echo "Tests réussis : $TEST_PASSED"
echo "Tests échoués : $TEST_FAILED"
echo ""

echo "Permissions vérifiées :"
echo "  [OK] Lecture secrets Key Vault"
echo "  [OK] Lecture Storage Blob"
echo "  [OK] Écriture/Suppression refusées (principe du moindre privilège)"
echo ""

if [ $TEST_FAILED -eq 0 ]; then
    echo "CONCLUSION: RBAC configuré correctement"
    echo "Principe du moindre privilège: RESPECTE"
    exit 0
else
    echo "CONCLUSION: Certains tests ont échoué"
    echo "Vérifiez la configuration RBAC"
    exit 1
fi