# RBAC Avancé pour la Sécurité

## Qu'est-ce que RBAC ?

RBAC (Role-Based Access Control) est un système de gestion des permissions basé sur les rôles. Au lieu de donner des permissions directement à des utilisateurs, on leur assigne des rôles qui contiennent des ensembles de permissions.

---

## Principe du Moindre Privilège

Règle d'or : chaque identité (utilisateur, service, VM) ne doit avoir que les permissions strictement nécessaires à son fonctionnement.

### Mauvais Exemple

```hcl
# MAUVAIS : Donner "Contributor" sur toute la subscription
resource "azurerm_role_assignment" "vm_bad" {
  scope                = "/subscriptions/${var.subscription_id}"
  role_definition_name = "Contributor"
  principal_id         = azurerm_user_assigned_identity.vm.principal_id
}
```

Problèmes :

- La VM peut tout faire (créer, modifier, supprimer)
- Risque de compromission énorme
- Pas de traçabilité claire

---

### Bon Exemple

```hcl
# BON : Donner uniquement "Key Vault Secrets User"
resource "azurerm_role_assignment" "vm_good" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.vm.principal_id
}
```

Avantages :

- La VM peut uniquement lire les secrets
- Pas de modification possible
- Scope limité au Key Vault

---

## Rôles Intégrés Clés

### Key Vault

| Rôle                        | Permissions              | Usage               |
| --------------------------- | ------------------------ | ------------------- |
| `Key Vault Administrator`   | Toutes                   | Admins uniquement   |
| `Key Vault Secrets User`    | Get secrets              | VMs, applications   |
| `Key Vault Secrets Officer` | Get, Set, Delete secrets | CI/CD pipelines     |
| `Key Vault Crypto User`     | Encrypt, Decrypt         | Applications crypto |
| `Key Vault Reader`          | List only                | Audit, monitoring   |

---

### Storage

| Rôle                            | Permissions         | Usage                  |
| ------------------------------- | ------------------- | ---------------------- |
| `Storage Blob Data Reader`      | Read blobs          | VMs en lecture seule   |
| `Storage Blob Data Contributor` | Read, Write, Delete | Applications complètes |
| `Storage Blob Data Owner`       | All + ACL           | Rare                   |

---

### Compute

| Rôle                          | Permissions | Usage             |
| ----------------------------- | ----------- | ----------------- |
| `Virtual Machine Contributor` | Manage VMs  | Terraform, DevOps |
| `Virtual Machine User Login`  | SSH login   | Développeurs      |
| `Managed Identity Operator`   | Assign MI   | Automation        |

---

## Scope des Permissions

Azure utilise une hiérarchie de scope :

```
Management Group
    |
    +-- Subscription
    |       |
    |       +-- Resource Group
    |       |       |
    |       |       +-- Resource (Key Vault)
    |       |       +-- Resource (VM)
    |       |
    |       +-- Resource Group
    |
    +-- Subscription
```

Règle : les permissions héritent du scope parent.

---

### Exemples de Scope

#### 1. Subscription (trop large)

```hcl
# MAUVAIS : Permissions sur toute la subscription
resource "azurerm_role_assignment" "bad" {
  scope = "/subscriptions/${var.subscription_id}"
  # ...
}
```

#### 2. Resource Group (acceptable)

```hcl
# Permissions sur un Resource Group
resource "azurerm_role_assignment" "rg" {
  scope = azurerm_resource_group.main.id
  # ...
}
```

#### 3. Ressource Spécifique (idéal)

```hcl
# IDEAL : Permissions sur une ressource précise
resource "azurerm_role_assignment" "kv" {
  scope = azurerm_key_vault.main.id
  # ...
}
```

---

## Configuration RBAC

### Exemple Complet

```hcl
# 1. Managed Identity
resource "azurerm_user_assigned_identity" "app" {
  name                = "id-app-prod"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
}

# 2. Key Vault - Lecture seule secrets
resource "azurerm_role_assignment" "app_kv_secrets" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.app.principal_id
}

# 3. Storage - Lecture seule blobs
resource "azurerm_role_assignment" "app_storage_read" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = azurerm_user_assigned_identity.app.principal_id
}

# 4. Storage Container spécifique - Écriture
resource "azurerm_role_assignment" "app_logs_write" {
  scope                = "${azurerm_storage_account.main.id}/blobServices/default/containers/logs"
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.app.principal_id
}
```

---

## Rôles Personnalisés

### Quand Créer un Rôle Personnalisé ?

Cas d'usage :

- Aucun rôle intégré ne correspond exactement
- Besoin de permissions très spécifiques
- Conformité réglementaire

---

### Exemple : "Secret Reader Backup"

```hcl
resource "azurerm_role_definition" "secret_reader_backup" {
  name        = "Secret Reader with Backup"
  scope       = azurerm_key_vault.main.id
  description = "Can read secrets and perform backups"

  permissions {
    actions = [
      "Microsoft.KeyVault/vaults/secrets/read",
      "Microsoft.KeyVault/vaults/secrets/backup/action"
    ]

    not_actions = []
  }

  assignable_scopes = [
    azurerm_key_vault.main.id
  ]
}

# Assigner le rôle personnalisé
resource "azurerm_role_assignment" "backup_service" {
  scope              = azurerm_key_vault.main.id
  role_definition_id = azurerm_role_definition.secret_reader_backup.role_definition_resource_id
  principal_id       = azurerm_user_assigned_identity.backup.principal_id
}
```

---

## Conditional Access (Avancé)

Conditional Access permet d'ajouter des conditions aux accès RBAC.

### Exemples de Conditions

1. Localisation : accès autorisé uniquement depuis la France
2. Device compliance : accès autorisé uniquement depuis des appareils gérés
3. MFA obligatoire pour les accès admin
4. Accès uniquement pendant les heures de bureau

---

### Configuration

```hcl
# Nécessite Azure AD Premium P1/P2
# Configuration via Azure Portal ou Azure AD APIs

# Exemple conceptuel :
resource "azuread_conditional_access_policy" "admin_kv" {
  display_name = "Require MFA for Key Vault Admins"
  state        = "enabled"

  conditions {
    users {
      include_roles = ["Key Vault Administrator"]
    }

    applications {
      include_applications = [azurerm_key_vault.main.id]
    }
  }

  grant_controls {
    built_in_controls = ["mfa"]
    operator          = "AND"
  }
}
```

---

## Audit et Monitoring

### Logs RBAC

Événements loggés :

- Attribution de rôle
- Révocation de rôle
- Tentative d'accès refusée
- Changements de scope

```kql
// Tous les changements RBAC dans les dernières 24h
AzureActivity
| where CategoryValue == "Administrative"
| where OperationNameValue contains "roleAssignments"
| where TimeGenerated > ago(24h)
| project TimeGenerated, Caller, OperationNameValue, ResourceGroup, Resource
```

---

### Alertes Recommandées

1. Attribution de rôle "Owner" ou "Contributor" : permissions larges données, alerte immédiate
2. Révocation de rôle admin : changement critique, alerte immédiate
3. Accès refusés répétés : tentative d'intrusion possible, seuil à 10 échecs en 5 minutes

---

## Gestion des Identités Privilégiées (PIM)

PIM (Privileged Identity Management) permet d'activer des rôles à la demande pour une durée limitée.

### Concept

```
Utilisateur                        Role Eligible
    |                                    |
    |  1. Demande activation             |
    +----------------------------------->|
    |                                    |
    |  2. Justification + MFA            |
    |                                    |
    |  3. Role active pour 8h            |
    |<-----------------------------------+
    |                                    |
    |  4. Travail effectue               |
    |                                    |
    |  5. Expiration automatique         |
```

Avantages :

- Zero standing privilege
- Accès temporaire
- Audit complet
- Justification obligatoire

---

## Scénarios Pratiques

### Scénario 1 : Application Web

Besoin : lire secrets Key Vault, écrire logs dans Storage, lire données depuis Cosmos DB.

```hcl
# Key Vault - Lecture
resource "azurerm_role_assignment" "app_kv" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.webapp.principal_id
}

# Storage - Écriture logs
resource "azurerm_role_assignment" "app_storage_logs" {
  scope                = "${azurerm_storage_account.logs.id}/blobServices/default/containers/app-logs"
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.webapp.principal_id
}

# Cosmos DB - Lecture
resource "azurerm_role_assignment" "app_cosmos" {
  scope                = azurerm_cosmosdb_account.main.id
  role_definition_name = "Cosmos DB Account Reader Role"
  principal_id         = azurerm_user_assigned_identity.webapp.principal_id
}
```

---

### Scénario 2 : Pipeline CI/CD

Besoin : gérer secrets Key Vault (rotation), déployer VMs, gérer images Container Registry.

```hcl
# Key Vault - Gestion secrets
resource "azurerm_role_assignment" "cicd_kv" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = azurerm_user_assigned_identity.cicd.principal_id
}

# VMs - Gestion
resource "azurerm_role_assignment" "cicd_vm" {
  scope                = azurerm_resource_group.main.id
  role_definition_name = "Virtual Machine Contributor"
  principal_id         = azurerm_user_assigned_identity.cicd.principal_id
}

# Container Registry - Push images
resource "azurerm_role_assignment" "cicd_acr" {
  scope                = azurerm_container_registry.main.id
  role_definition_name = "AcrPush"
  principal_id         = azurerm_user_assigned_identity.cicd.principal_id
}
```

---

### Scénario 3 : Équipe DevOps

Besoin : lire tous les secrets (sans modification), démarrer/arrêter VMs, consulter les logs.

```hcl
# Groupe Azure AD pour DevOps
data "azuread_group" "devops" {
  display_name = "DevOps Team"
}

# Key Vault - Lecture seule
resource "azurerm_role_assignment" "devops_kv" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Reader"
  principal_id         = data.azuread_group.devops.object_id
}

# VMs - Actions limitées
resource "azurerm_role_assignment" "devops_vm" {
  scope                = azurerm_resource_group.main.id
  role_definition_name = "Virtual Machine User Login"
  principal_id         = data.azuread_group.devops.object_id
}

# Log Analytics - Lecture
resource "azurerm_role_assignment" "devops_logs" {
  scope                = azurerm_log_analytics_workspace.main.id
  role_definition_name = "Log Analytics Reader"
  principal_id         = data.azuread_group.devops.object_id
}
```

---

## Bonnes Pratiques

### À Faire

1. Principe du moindre privilège : minimum de permissions nécessaires
2. Scope le plus restreint : Ressource > RG > Subscription
3. Utiliser les rôles intégrés, sauf besoin très spécifique
4. Préférer les groupes Azure AD plutôt que les utilisateurs individuels
5. Documenter les permissions : pourquoi chaque rôle est nécessaire
6. Review régulière : tous les 3 à 6 mois
7. PIM pour les admins : activation temporaire

### À Éviter

1. Donner "Owner" ou "Contributor" de façon trop large
2. Permissions au niveau subscription sans raison justifiée
3. Rôles personnalisés trop complexes
4. Oublier de révoquer les accès obsolètes
5. Ne pas monitorer les changements RBAC

---

## Checklist de Sécurité

```
☐ Chaque identité a le minimum de permissions
☐ Scope le plus restreint possible
☐ Pas de "Owner" ou "Contributor" inutile
☐ Logs d'audit activés
☐ Alertes configurées pour changements critiques
☐ Review des permissions tous les 3 mois
☐ PIM activé pour rôles privilégiés
☐ Documentation à jour
```

---

## Prochaines Étapes

- Doc 5 : Exercice Pratique Complet

---

Auteur : Palou
