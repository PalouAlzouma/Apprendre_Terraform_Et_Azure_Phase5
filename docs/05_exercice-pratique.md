# Exercice Pratique - Phase 5

## Objectif

Déployer une infrastructure sécurisée complète avec :

- Azure Key Vault avec Private Endpoint
- Managed Identity pour les VMs
- RBAC granulaire
- Tests de sécurité

---

## Architecture à Déployer

```
+-----------------------------------------------------------+
|         Resource Group: rg-security-dev                   |
|                                                           |
|  +-----------------------------------------------------+  |
|  |    VNet: vnet-security-dev (10.0.0.0/16)            |  |
|  |                                                     |  |
|  |  +--------------+    +-------------------------+   |  |
|  |  |Subnet VMs    |    |Subnet Private Endpoints |   |  |
|  |  |10.0.1.0/24   |    |10.0.2.0/24              |   |  |
|  |  |              |    |                         |   |  |
|  |  |  +-------+   |    |  +----------------+    |   |  |
|  |  |  | VM    |---+----+--| Private Endpoint|    |   |  |
|  |  |  | + MI  |   |    |  |   10.0.2.4     |    |   |  |
|  |  |  +-------+   |    |  +--------+-------+    |   |  |
|  |  +--------------+    +-----------+-------------+   |  |
|  +--------------------------------------+-------------+  |
|                                         |               |
|                               Private Link              |
|                                         |               |
|                            +-----------v-----------+    |
|                            |   Key Vault           |    |
|                            |  kv-security-dev      |    |
|                            |                       |    |
|                            |  Secrets:             |    |
|                            |  - db-password        |    |
|                            |  - api-key            |    |
|                            +-----------------------+    |
+-----------------------------------------------------------+
```

---

## Prérequis

```bash
# 1. Azure CLI
az --version

# 2. Terraform
terraform version  # >= 1.5.0

# 3. Connexion Azure
az login
az account show

# 4. Variables d'environnement
export SUBSCRIPTION_ID=$(az account show --query id -o tsv)
export TENANT_ID=$(az account show --query tenantId -o tsv)
```

---

## Étape 1 : Vérifier la Structure

```bash
cd ~/phase5-securite-partie1

# Vérifier que tous les fichiers sont présents
find . -name "*.tf" -not -path './.git/*' | wc -l
# Devrait afficher : 39 fichiers
```

---

## Étape 2 : Déployer l'Environnement DEV

Le déploiement se fait via Terraform Cloud. Il n'y a pas de `terraform apply` local. Chaque push sur la branche `main` déclenche automatiquement le workspace correspondant dans TFC.

### 2.1 Déclencher le Déploiement DEV

```bash
cd ~/phase5-securite-partie1

git add .
git commit -m "feat: deploy phase5 dev environment"
git push origin main
```

Terraform Cloud détecte le push, exécute le plan et déploie l'environnement DEV automatiquement. Durée estimée : 10 à 15 minutes.

Ressources créées :

- 1 Resource Group
- 1 Virtual Network
- 3 Subnets (VMs, Private Endpoints, Bastion)
- 3 Network Security Groups
- 1 User-Assigned Managed Identity
- 1 Azure Key Vault
- 2 Secrets dans Key Vault
- 1 Private Endpoint
- 1 Private DNS Zone
- 1 VM Linux
- 1 Azure Bastion
- 1 Storage Account

Total : environ 20 ressources.

---

### 2.2 Récupérer les Outputs

Une fois le déploiement terminé, les outputs sont visibles dans l'interface Terraform Cloud ou via la commande suivante (lecture seule, aucun apply local) :

```bash
cd environments/dev
terraform output
```

Outputs attendus :

```
key_vault_name                = "kv-security-dev-xxxxx"
managed_identity_principal_id = "abcd1234-..."
private_endpoint_ip           = "10.0.2.4"
vm_private_ip                 = "10.0.1.4"
bastion_name                  = "bastion-security-dev"
```

---

## Étape 3 : Tests de Sécurité

### 3.1 Test : Accès Key Vault depuis VM

```bash
# Se connecter à la VM via Bastion
# Azure Portal -> VM -> Connect -> Bastion

# Une fois connecté sur la VM :

# 1. Vérifier la Managed Identity
curl -H "Metadata: true" \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://vault.azure.net"

# Devrait retourner un token JWT

# 2. Installer Azure CLI si nécessaire
curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash

# 3. Login avec Managed Identity
az login --identity

# 4. Lire un secret depuis Key Vault
KV_NAME="kv-security-dev-xxxxx"  # Remplacer par le nom dans les outputs TFC

az keyvault secret show \
  --vault-name $KV_NAME \
  --name "db-password" \
  --query value -o tsv

# Devrait afficher le password
```

---

### 3.2 Test : Résolution DNS Privée

```bash
# Depuis la VM

# 1. Test résolution DNS
nslookup $KV_NAME.vault.azure.net
# Devrait retourner 10.0.2.4 (IP privée)
# Si retourne une IP publique : DNS privé pas configuré correctement

# 2. Test connectivité HTTPS
curl -v https://$KV_NAME.vault.azure.net
# Devrait réussir
```

---

### 3.3 Test : Accès Depuis Internet (devrait échouer)

```bash
# Depuis votre ordinateur local (pas la VM)

KV_NAME="kv-security-dev-xxxxx"  # Remplacer par votre nom

curl -v https://$KV_NAME.vault.azure.net

# Erreur attendue : Connection timeout ou Forbidden
# Si la requête réussit : accès public pas désactivé correctement
```

---

### 3.4 Test : RBAC

```bash
# Depuis la VM

# 1. Tenter de créer un secret (devrait échouer)
az keyvault secret set \
  --vault-name $KV_NAME \
  --name "test-secret" \
  --value "test-value"

# Erreur attendue : Forbidden
# La VM a uniquement le rôle "Key Vault Secrets User" (lecture seule)

# 2. Lister les secrets (devrait réussir)
az keyvault secret list \
  --vault-name $KV_NAME \
  --output table
```

---

## Étape 4 : Scripts de Test Automatisés

### 4.1 Test Key Vault Access

```bash
cd ~/phase5-securite-partie1

chmod +x tests/test-key-vault-access.sh
./tests/test-key-vault-access.sh

# Résultat attendu :
# [OK]    Managed Identity configured
# [OK]    Can read secrets
# [ERREUR attendue] Cannot write secrets
```

---

### 4.2 Test Private Endpoint

```bash
chmod +x tests/test-private-endpoint.sh
./tests/test-private-endpoint.sh

# Résultat attendu :
# [OK]    DNS resolves to private IP (10.0.2.4)
# [OK]    HTTPS connection successful
# [OK]    Public access blocked
```

---

### 4.3 Test RBAC

```bash
chmod +x tests/test-rbac.sh
./tests/test-rbac.sh

# Résultat attendu :
# [OK]    Read permissions verified
# [OK]    Write permissions denied (expected)
# [OK]    RBAC working correctly
```

---

## Étape 5 : Ajouter un Secret

```bash
# Depuis votre ordinateur local

cd ~/phase5-securite-partie1

chmod +x scripts/add-secret.sh

./scripts/add-secret.sh \
  --vault-name kv-security-dev-xxxxx \
  --secret-name "api-key-stripe" \
  --secret-value "sk_test_123456789"

# Vérifier depuis la VM (via Bastion) :
az keyvault secret show \
  --vault-name kv-security-dev-xxxxx \
  --name "api-key-stripe" \
  --query value -o tsv
```

---

## Étape 6 : Rotation de Secret

```bash
# Depuis votre ordinateur local

./scripts/rotate-secret.sh \
  --vault-name kv-security-dev-xxxxx \
  --secret-name "db-password"

# Le script va :
# 1. Générer un nouveau password
# 2. Créer une nouvelle version dans Key Vault
# 3. Afficher les 5 dernières versions

# Vérifier
az keyvault secret show \
  --vault-name kv-security-dev-xxxxx \
  --name "db-password" \
  --query "{value:value, version:id}" \
  --output json
```

---

## Étape 7 : Validation de Sécurité

```bash
./scripts/validate-security.sh

# Checklist de sécurité :
# Key Vault has private endpoint
# Public network access disabled
# Soft delete enabled (90 days)
# Purge protection enabled
# RBAC authorization enabled
# Managed Identity configured
# Private DNS zone configured
# NSG rules configured
```

---

## Étape 8 : Monitoring

### 8.1 Voir les Logs d'Audit

```bash
az monitor log-analytics query \
  --workspace <workspace-id> \
  --analytics-query "
    AzureDiagnostics
    | where ResourceType == 'VAULTS'
    | where TimeGenerated > ago(1h)
    | project TimeGenerated, OperationName, CallerIPAddress, ResultSignature
    | order by TimeGenerated desc
  " \
  --output table
```

---

### 8.2 Métriques Key Vault

```bash
az monitor metrics list \
  --resource <key-vault-id> \
  --metric "TotalServiceApiHits" \
  --aggregation Total \
  --start-time "2024-02-03T10:00:00Z" \
  --end-time "2024-02-03T11:00:00Z" \
  --output table
```

---

## Étape 9 : Déployer STAGING

Le déploiement STAGING se fait également via Terraform Cloud. Vérifier dans TFC que le workspace `phase5-staging` est configuré avec auto-apply ou déclencher manuellement depuis l'interface.

---

## Étape 10 : Déployer PROD

Même principe pour PROD. Le workspace `phase5-prod` dans TFC attend une confirmation manuelle avant d'appliquer le plan.

---

## Étape 11 : Nettoyage

Pour détruire les environnements, utiliser l'option "Destroy" disponible dans chaque workspace Terraform Cloud, ou supprimer les ressources directement depuis le portail Azure.

Ne jamais exécuter `terraform destroy` en local : tout passe par TFC.

---

## Exercices Supplémentaires

### Exercice 1 : Ajouter un Storage Account

Objectif : ajouter un Storage Account avec Private Endpoint.

Étapes :

1. Modifier `environments/dev/main.tf`
2. Ajouter le module `storage`
3. Créer un Private Endpoint pour le Storage
4. Donner accès à la Managed Identity

```hcl
module "storage" {
  source = "../../modules/storage"

  # ...
}

module "private_endpoint_storage" {
  source = "../../modules/private-endpoint"

  # ...
}

resource "azurerm_role_assignment" "vm_storage" {
  scope                = module.storage.storage_account_id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = module.managed_identity.principal_id
}
```

---

### Exercice 2 : Rotation Automatique

Objectif : créer une Azure Function qui effectue la rotation des secrets tous les 90 jours.

Étapes :

1. Créer une Function App
2. Donner le rôle "Key Vault Secrets Officer" à la Function
3. Écrire le code de rotation dans la Function
4. Configurer un timer trigger tous les 90 jours

---

### Exercice 3 : Multi-Environment

Objectif : configurer VNet Peering entre DEV et STAGING.

Étapes :

1. Créer le VNet Peering
2. Lier la Private DNS Zone aux deux VNets
3. Tester la connectivité inter-environnements

---

## Checklist Finale

```
☐ Infrastructure DEV déployée via TFC
☐ Tests de sécurité passés
☐ Managed Identity fonctionne
☐ Private Endpoint configuré
☐ DNS privé résout correctement
☐ RBAC vérifié
☐ Logs d'audit activés
☐ Documentation à jour
☐ Coûts surveillés
☐ Infrastructure détruite après tests
```

---

## Ressources Additionnelles

Documentation officielle :

- [Azure Key Vault Best Practices](https://learn.microsoft.com/azure/key-vault/general/best-practices)
- [Managed Identities](https://learn.microsoft.com/azure/active-directory/managed-identities-azure-resources/overview)
- [Private Link](https://learn.microsoft.com/azure/private-link/private-link-overview)

Terraform :

- [azurerm_key_vault](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/key_vault)
- [azurerm_private_endpoint](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_endpoint)

---

## Phase 5 complétée

Compétences acquises :

- Gestion des secrets avec Key Vault
- Managed Identities
- Private Endpoints
- RBAC avancé
- Zero-trust networking

Prochaine phase : Phase 6 - Sécurité Partie 2

---

Auteur : Palou
