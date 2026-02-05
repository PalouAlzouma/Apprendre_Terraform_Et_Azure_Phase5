#!/bin/bash

# ========================================
# TEST KEY VAULT ACCESS - Phase 5
# ========================================
# Teste l'accès au Key Vault via Managed Identity
# À exécuter DEPUIS la VM (via Bastion)

set -e

echo "=========================================="
echo "  Test Key Vault Access"
echo "=========================================="
echo ""

# ========================================
# VARIABLES
# ========================================

TEST_PASSED=0
TEST_FAILED=0

# ========================================
# FONCTION DE TEST
# ========================================

test_step() {
    local TEST_NAME=$1
    local TEST_COMMAND=$2
    
    echo "TEST: $TEST_NAME"
    
    if eval "$TEST_COMMAND" &> /dev/null; then
        echo "RESULT: PASS"
        ((TEST_PASSED++))
    else
        echo "RESULT: FAIL"
        ((TEST_FAILED++))
    fi
    
    echo ""
}

# ========================================
# TEST 1: Azure CLI installé
# ========================================

echo "[Test 1/8] Vérification Azure CLI..."
echo ""

test_step "Azure CLI installé" "command -v az"

# ========================================
# TEST 2: Metadata Service accessible
# ========================================

echo "[Test 2/8] Instance Metadata Service..."
echo ""

test_step "IMDS accessible" "curl -s -H 'Metadata: true' 'http://169.254.169.254/metadata/instance?api-version=2021-02-01' | jq -r '.compute.resourceGroupName'"

# ========================================
# TEST 3: Token IMDS pour Key Vault
# ========================================

echo "[Test 3/8] Token IMDS pour Key Vault..."
echo ""

test_step "Token obtenu" "curl -s -H 'Metadata: true' 'http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://vault.azure.net' | jq -r '.access_token'"

# ========================================
# TEST 4: Login avec Managed Identity
# ========================================

echo "[Test 4/8] Login Azure avec Managed Identity..."
echo ""

test_step "Login Managed Identity" "az login --identity"

# ========================================
# TEST 5: Détection du Key Vault
# ========================================

echo "[Test 5/8] Détection du Key Vault..."
echo ""

RESOURCE_GROUP=$(curl -s -H "Metadata: true" \
  "http://169.254.169.254/metadata/instance?api-version=2021-02-01" \
  | jq -r '.compute.resourceGroupName')

KEYVAULT_NAME=$(az keyvault list \
  --resource-group "$RESOURCE_GROUP" \
  --query "[0].name" -o tsv 2>/dev/null || echo "")

if [ -n "$KEYVAULT_NAME" ]; then
    echo "TEST: Key Vault détecté"
    echo "RESULT: PASS"
    echo "INFO: Key Vault = $KEYVAULT_NAME"
    ((TEST_PASSED++))
else
    echo "TEST: Key Vault détecté"
    echo "RESULT: FAIL"
    ((TEST_FAILED++))
fi

echo ""

# ========================================
# TEST 6: Liste des secrets
# ========================================

echo "[Test 6/8] Liste des secrets..."
echo ""

test_step "Liste secrets accessible" "az keyvault secret list --vault-name $KEYVAULT_NAME --query '[].name' -o tsv"

# ========================================
# TEST 7: Lecture secret db-password
# ========================================

echo "[Test 7/8] Lecture secret 'db-password'..."
echo ""

DB_PASSWORD=$(az keyvault secret show \
  --vault-name "$KEYVAULT_NAME" \
  --name "db-password" \
  --query "value" -o tsv 2>/dev/null || echo "")

if [ -n "$DB_PASSWORD" ]; then
    echo "TEST: Lecture secret db-password"
    echo "RESULT: PASS"
    echo "INFO: Longueur = ${#DB_PASSWORD} caractères"
    ((TEST_PASSED++))
else
    echo "TEST: Lecture secret db-password"
    echo "RESULT: FAIL"
    ((TEST_FAILED++))
fi

echo ""

# ========================================
# TEST 8: Écriture refusée (RBAC)
# ========================================

echo "[Test 8/8] Vérification RBAC (écriture refusée)..."
echo ""

az keyvault secret set \
  --vault-name "$KEYVAULT_NAME" \
  --name "test-write-forbidden" \
  --value "test" &> /dev/null

if [ $? -ne 0 ]; then
    echo "TEST: Écriture correctement refusée"
    echo "RESULT: PASS (attendu)"
    echo "INFO: VM a seulement accès en lecture (Key Vault Secrets User)"
    ((TEST_PASSED++))
else
    echo "TEST: Écriture correctement refusée"
    echo "RESULT: FAIL (permissions trop larges)"
    ((TEST_FAILED++))
fi

echo ""

# ========================================
# RÉSUMÉ
# ========================================

echo "=========================================="
echo "  Résumé des Tests"
echo "=========================================="
echo ""
echo "Tests réussis : $TEST_PASSED"
echo "Tests échoués : $TEST_FAILED"
echo "Total         : $((TEST_PASSED + TEST_FAILED))"
echo ""

if [ $TEST_FAILED -eq 0 ]; then
    echo "CONCLUSION: Tous les tests sont passés"
    echo "Key Vault Access: OK"
    exit 0
else
    echo "CONCLUSION: Certains tests ont échoué"
    echo "Vérifiez la configuration"
    exit 1
fi