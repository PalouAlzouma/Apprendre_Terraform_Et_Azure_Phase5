# Managed Identities Azure

## Qu'est-ce qu'une Managed Identity ?

Une **Managed Identity** est une identité Azure gérée automatiquement qui permet aux ressources Azure de s'authentifier auprès d'autres services **sans gérer de secrets**.

**Principe :** Azure crée, gère et fait une rotation automatique des credentials.

---

## Le Problème des Secrets

### Sans Managed Identity

```python
# MAUVAIS : Credentials en dur
from azure.keyvault.secrets import SecretClient
from azure.identity import ClientSecretCredential

credential = ClientSecretCredential(
    tenant_id="87654321-4321-...",
    client_id="12345678-1234-...",
    client_secret="SuperSecret123!"  # ❌ Secret stocké quelque part
)

client = SecretClient("https://kv.vault.azure.net/", credential)
```

**Problèmes :**

- Secret stocké sur la VM
- Rotation manuelle
- Risque de compromission

---

### Avec Managed Identity

```python
# BON : Aucun secret !
from azure.keyvault.secrets import SecretClient
from azure.identity import DefaultAzureCredential

credential = DefaultAzureCredential()  # Détecte automatiquement MI
client = SecretClient("https://kv.vault.azure.net/", credential)

# L'authentification est automatique et sécurisée
secret = client.get_secret("db-password")
```

**Avantages :**

- Zero secret dans le code
- Rotation automatique
- Simplicité maximale

---

## Types de Managed Identities

### 1. System-Assigned

**Caractéristiques :**

- Liée au cycle de vie de la ressource
- Créée avec la ressource
- Supprimée avec la ressource
- **1 identity = 1 ressource**

```hcl
resource "azurerm_linux_virtual_machine" "vm" {
  name = "vm-app"

  identity {
    type = "SystemAssigned"
  }
}

# Utiliser l'identity
resource "azurerm_role_assignment" "vm_kv" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_linux_virtual_machine.vm.identity[0].principal_id
}
```

---

### 2. User-Assigned (Recommandé)

**Caractéristiques :**

- Ressource Azure indépendante
- Réutilisable entre ressources
- Persiste même si ressources supprimées
- **1 identity = N ressources**

```hcl
# 1. Créer l'identity
resource "azurerm_user_assigned_identity" "vms" {
  name                = "id-security-vms"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
}

# 2. Donner accès Key Vault
resource "azurerm_role_assignment" "identity_kv" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.vms.principal_id
}

# 3. Assigner aux VMs
resource "azurerm_linux_virtual_machine" "vm1" {
  name = "vm-app-1"

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.vms.id]
  }
}

resource "azurerm_linux_virtual_machine" "vm2" {
  name = "vm-app-2"

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.vms.id]
  }
}
```

---

## Comparaison

| Aspect            | System-Assigned    | User-Assigned     |
| ----------------- | ------------------ | ----------------- |
| **Cycle de vie**  | Lié à la ressource | Indépendant       |
| **Réutilisation** | Non                | Oui               |
| **Gestion**       | Automatique        | Manuelle          |
| **Use case**      | Identity unique    | Identity partagée |

**Recommandation Phase 5 :** User-Assigned (plus flexible)

---

## Comment Ça Fonctionne ?

### Flux d'Authentification

```
1. Application sur VM
   ↓
2. Demande token à IMDS (http://169.254.169.254)
   ↓
3. IMDS vérifie l'identity de la VM
   ↓
4. Azure AD génère un JWT token (valide 24h)
   ↓
5. Application utilise le token
   ↓
6. Key Vault vérifie token + RBAC
   ↓
7. Retourne secret
```

---

## Instance Metadata Service (IMDS)

**IMDS** est accessible depuis toute VM Azure à l'adresse `http://169.254.169.254`.

### Test Manuel

```bash
# Obtenir un token
curl -H "Metadata: true" \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://vault.azure.net"
```

**Réponse :**

```json
{
  "access_token": "eyJ0eXAi...",
  "expires_in": "86400",
  "resource": "https://vault.azure.net",
  "token_type": "Bearer"
}
```

---

## Utilisation dans le Code

### Python

```python
from azure.identity import DefaultAzureCredential
from azure.keyvault.secrets import SecretClient

credential = DefaultAzureCredential()
client = SecretClient("https://kv-security-prod.vault.azure.net/", credential)

# Lire un secret
password = client.get_secret("db-password").value
print(f"Password: {password}")
```

### Bash

```bash
# Azure CLI utilise automatiquement MI
az login --identity

# Lire un secret
az keyvault secret show \
  --vault-name kv-security-prod \
  --name db-password \
  --query value -o tsv
```

---

## RBAC pour Managed Identity

### Rôles Key Vault

- `Key Vault Administrator` : Toutes permissions
- `Key Vault Secrets User` : Lecture seule (VMs)
- `Key Vault Secrets Officer` : Gestion secrets

### Attribution

```hcl
resource "azurerm_role_assignment" "identity_kv" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.vms.principal_id
}
```

---

## Services Supportant Managed Identity

### Compute

- Virtual Machines
- VM Scale Sets
- Azure Functions
- App Service
- Container Instances
- AKS

### Data

- Data Factory
- Databricks
- Synapse Analytics

---

## Debugging

### Vérifier l'Identity

```bash
# Depuis la VM
curl -H "Metadata: true" \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://management.azure.com/"

# Si succès → MI active
# Si erreur 400 → MI non assignée
```

### Vérifier les Permissions

```bash
# Lister les rôles
PRINCIPAL_ID=$(az identity show \
  --resource-group rg-security-dev \
  --name id-security-vms \
  --query principalId -o tsv)

az role assignment list --assignee $PRINCIPAL_ID --output table
```

---

## Troubleshooting

### Problème : "Forbidden"

**Causes :**

1. MI pas assignée à la VM
2. Pas de rôle RBAC sur Key Vault
3. Firewall Key Vault bloque la VM

**Solution :**

```bash
# 1. Vérifier MI
az vm identity show --ids /subscriptions/.../virtualMachines/vm-app

# 2. Vérifier RBAC
az role assignment list --assignee <principal-id>

# 3. Vérifier firewall
az keyvault network-rule list --name kv-security-dev
```

---

## Bonnes Pratiques

### À Faire

1. Préférer **User-Assigned** pour multi-ressources
2. Appliquer le **principe du moindre privilège**
3. **Monitorer les accès** via Azure Monitor
4. **Documenter les permissions** dans Terraform

### À Éviter

1. Utiliser Access Keys au lieu de MI
2. Donner permissions trop larges
3. Oublier de tester les permissions
4. Ignorer les logs d'audit

---

## Prochaines Étapes

- **Doc 3** : Private Endpoints (isolation réseau)
- **Doc 4** : RBAC Avancé
- **Doc 5** : Exercice Pratique

---

Auteur : Palou
