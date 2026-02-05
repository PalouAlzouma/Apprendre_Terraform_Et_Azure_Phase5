#!/bin/bash

# ========================================
# TEST PRIVATE ENDPOINT - Phase 5
# ========================================
# Teste la configuration des Private Endpoints
# À exécuter DEPUIS la VM (via Bastion)

set -e

echo "=========================================="
echo "  Test Private Endpoints"
echo "=========================================="
echo ""

# ========================================
# VARIABLES
# ========================================

TEST_PASSED=0
TEST_FAILED=0

# ========================================
# DÉTECTION RESOURCE GROUP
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

# ========================================
# TEST 1: DNS Résolution Key Vault
# ========================================

echo "[Test 1/6] Résolution DNS Key Vault..."
echo ""

KEYVAULT_NAME=$(az keyvault list \
  --resource-group "$RESOURCE_GROUP" \
  --query "[0].name" -o tsv)

if [ -z "$KEYVAULT_NAME" ]; then
    echo "ERREUR: Key Vault non trouvé"
    exit 1
fi

echo "INFO: Key Vault = $KEYVAULT_NAME"

# Résolution DNS
KV_FQDN="${KEYVAULT_NAME}.vault.azure.net"
KV_IP=$(nslookup "$KV_FQDN" | grep -A1 "Name:" | grep "Address:" | awk '{print $2}' | head -1)

echo "INFO: FQDN = $KV_FQDN"
echo "INFO: IP résolue = $KV_IP"

# Vérifier si IP privée (10.x.x.x)
if [[ $KV_IP == 10.* ]]; then
    echo "TEST: DNS résout en IP privée"
    echo "RESULT: PASS"
    ((TEST_PASSED++))
else
    echo "TEST: DNS résout en IP privée"
    echo "RESULT: FAIL (IP publique détectée)"
    ((TEST_FAILED++))
fi

echo ""

# ========================================
# TEST 2: Connectivité HTTPS Key Vault
# ========================================

echo "[Test 2/6] Connectivité HTTPS Key Vault..."
echo ""

if curl -s -o /dev/null -w "%{http_code}" "https://$KV_FQDN" | grep -q "401\|403"; then
    echo "TEST: Connexion HTTPS Key Vault"
    echo "RESULT: PASS (401/403 = connexion OK, juste pas authentifié via curl)"
    ((TEST_PASSED++))
else
    echo "TEST: Connexion HTTPS Key Vault"
    echo "RESULT: FAIL"
    ((TEST_FAILED++))
fi

echo ""

# ========================================
# TEST 3: DNS Résolution Storage
# ========================================

echo "[Test 3/6] Résolution DNS Storage Account..."
echo ""

STORAGE_NAME=$(az storage account list \
  --resource-group "$RESOURCE_GROUP" \
  --query "[0].name" -o tsv)

if [ -z "$STORAGE_NAME" ]; then
    echo "ATTENTION: Storage Account non trouvé (peut être OK si pas déployé)"
    echo "RESULT: SKIP"
else
    echo "INFO: Storage Account = $STORAGE_NAME"
    
    # Résolution DNS
    STORAGE_FQDN="${STORAGE_NAME}.blob.core.windows.net"
    STORAGE_IP=$(nslookup "$STORAGE_FQDN" | grep -A1 "Name:" | grep "Address:" | awk '{print $2}' | head -1)
    
    echo "INFO: FQDN = $STORAGE_FQDN"
    echo "INFO: IP résolue = $STORAGE_IP"
    
    # Vérifier si IP privée
    if [[ $STORAGE_IP == 10.* ]]; then
        echo "TEST: DNS Storage résout en IP privée"
        echo "RESULT: PASS"
        ((TEST_PASSED++))
    else
        echo "TEST: DNS Storage résout en IP privée"
        echo "RESULT: FAIL (IP publique détectée)"
        ((TEST_FAILED++))
    fi
fi

echo ""

# ========================================
# TEST 4: Vérification Private DNS Zones
# ========================================

echo "[Test 4/6] Vérification Private DNS Zones..."
echo ""

DNS_ZONES=$(az network private-dns zone list \
  --resource-group "$RESOURCE_GROUP" \
  --query "[].name" -o tsv 2>/dev/null || echo "")

if [ -n "$DNS_ZONES" ]; then
    echo "TEST: Private DNS Zones créées"
    echo "RESULT: PASS"
    echo "INFO: Zones trouvées :"
    echo "$DNS_ZONES" | while read -r zone; do
        echo "  - $zone"
    done
    ((TEST_PASSED++))
else
    echo "TEST: Private DNS Zones créées"
    echo "RESULT: FAIL"
    ((TEST_FAILED++))
fi

echo ""

# ========================================
# TEST 5: Vérification Private Endpoints
# ========================================

echo "[Test 5/6] Vérification Private Endpoints..."
echo ""

PE_COUNT=$(az network private-endpoint list \
  --resource-group "$RESOURCE_GROUP" \
  --query "length([])" -o tsv 2>/dev/null || echo "0")

echo "INFO: Nombre de Private Endpoints = $PE_COUNT"

if [ "$PE_COUNT" -ge 1 ]; then
    echo "TEST: Private Endpoints créés"
    echo "RESULT: PASS"
    
    # Liste des Private Endpoints
    az network private-endpoint list \
      --resource-group "$RESOURCE_GROUP" \
      --query "[].{Name:name, IP:customDnsConfigs[0].ipAddresses[0]}" \
      --output table
    
    ((TEST_PASSED++))
else
    echo "TEST: Private Endpoints créés"
    echo "RESULT: FAIL"
    ((TEST_FAILED++))
fi

echo ""

# ========================================
# TEST 6: Accès Public Bloqué
# ========================================

echo "[Test 6/6] Vérification accès public bloqué..."
echo ""

PUBLIC_ACCESS_KV=$(az keyvault show \
  --name "$KEYVAULT_NAME" \
  --query "properties.publicNetworkAccess" -o tsv 2>/dev/null || echo "Enabled")

if [ "$PUBLIC_ACCESS_KV" = "Disabled" ]; then
    echo "TEST: Accès public Key Vault désactivé"
    echo "RESULT: PASS"
    ((TEST_PASSED++))
else
    echo "TEST: Accès public Key Vault désactivé"
    echo "RESULT: FAIL (accès public encore activé)"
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
echo ""

if [ $TEST_FAILED -eq 0 ]; then
    echo "CONCLUSION: Tous les tests sont passés"
    echo "Private Endpoints: OK"
    exit 0
else
    echo "CONCLUSION: Certains tests ont échoué"
    echo "Vérifiez la configuration des Private Endpoints"
    exit 1
fi