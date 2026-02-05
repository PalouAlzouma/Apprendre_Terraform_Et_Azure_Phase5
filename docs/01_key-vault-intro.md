# Introduction à Azure Key Vault

## Qu'est-ce qu'Azure Key Vault ?

Azure Key Vault est un **service cloud de gestion centralisée des secrets** qui permet de stocker, gérer et accéder de manière sécurisée à :

- **Secrets** : Mots de passe, chaînes de connexion, clés API
- **Clés cryptographiques** : Clés de chiffrement RSA/EC
- **Certificats** : Certificats X.509 pour TLS/SSL

---

## Pourquoi Utiliser Key Vault ?

### Problème : Gestion Manuelle des Secrets

**Sans Key Vault :**

```hcl
# MAUVAIS : Secret en clair dans le code
resource "azurerm_postgresql_server" "main" {
  administrator_login_password = "P@ssw0rd123!"  # ❌ DANGEREUX
}
```

**Problèmes :**

- Secrets visibles dans le code source
- Secrets dans Git (risque de fuite)
- Pas de rotation des secrets
- Pas d'audit des accès
- Difficile de révoquer un accès

---

### Solution : Azure Key Vault

**Avec Key Vault :**

```hcl
# 1. Stocker le secret dans Key Vault
resource "azurerm_key_vault_secret" "db_password" {
  name         = "db-password"
  value        = random_password.db.result
  key_vault_id = azurerm_key_vault.main.id
}

# 2. L'application lit le secret depuis Key Vault
# Aucun secret en clair dans le code !
```

**Avantages :**

- Secrets centralisés et chiffrés
- Accès contrôlé par RBAC
- Audit complet de tous les accès
- Rotation automatique possible
- Révocation instantanée

---

## Architecture Key Vault

```
┌───────────────────────────────────────────────────────────────┐
│                   Azure Key Vault                             │
│                 kv-myapp-prod-xxxxx                           │
│                                                               │
│  ┌──────────────────────────────────────────────────────┐    │
│  │              Secrets Vault                           │    │
│  │                                                      │    │
│  │  • db-password        (secret)                       │    │
│  │  • api-key-sendgrid   (secret)                       │    │
│  │  • storage-conn-str   (secret)                       │    │
│  └──────────────────────────────────────────────────────┘    │
│                                                               │
│  ┌──────────────────────────────────────────────────────┐    │
│  │              Access Control (RBAC)                   │    │
│  │                                                      │    │
│  │  • VM Managed Identity  → Get Secrets                │    │
│  │  • Admin User           → All Permissions            │    │
│  └──────────────────────────────────────────────────────┘    │
│                                                               │
│  ┌──────────────────────────────────────────────────────┐    │
│  │              Audit Logs                              │    │
│  │                                                      │    │
│  │  • 2024-02-03 10:15 - VM1 read db-password          │    │
│  │  • 2024-02-03 10:16 - Admin rotated api-key         │    │
│  └──────────────────────────────────────────────────────┘    │
└───────────────────────────────────────────────────────────────┘
```

---

## Sécurité Multi-Couches

### 1. Chiffrement

**Au repos :** AES-256
**En transit :** TLS 1.2+

### 2. Contrôle d'Accès RBAC

```hcl
resource "azurerm_role_assignment" "vm_secrets_user" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.vm.principal_id
}
```

**Rôles intégrés :**

- `Key Vault Administrator` : Toutes permissions
- `Key Vault Secrets User` : Lecture seule
- `Key Vault Secrets Officer` : Gestion secrets

### 3. Private Endpoints

Accès uniquement via réseau privé (pas d'exposition Internet).

### 4. Soft Delete & Purge Protection

- Rétention 90 jours après suppression
- Protection contre suppression définitive

```hcl
resource "azurerm_key_vault" "main" {
  soft_delete_retention_days = 90
  purge_protection_enabled   = true
}
```

---

## Bonnes Pratiques

### À Faire

1. **Activer RBAC** au lieu d'Access Policies
2. **Utiliser Private Endpoints** en production
3. **Activer Purge Protection** en production
4. **Monitorer les accès** via Azure Monitor
5. **Rotations régulières** des secrets

### À Éviter

1. Stocker des secrets ailleurs que dans Key Vault
2. Donner des permissions trop larges
3. Négliger l'audit des accès 4. Mélanger les environnements dans un seul vault

---

## Tarification

| Tier         | Prix             | Caractéristiques   |
| ------------ | ---------------- | ------------------ |
| **Standard** | ~0.03€ / 10K ops | Software-protected |
| **Premium**  | +1€/mois         | HSM-backed keys    |

**Exemple :** 100K opérations/jour = ~9€/mois

---

## Prochaines Étapes

- **Doc 2** : Managed Identities (accès sans secrets)
- **Doc 3** : Private Endpoints (isolation réseau)
- **Doc 4** : RBAC Avancé

---

Auteur : Palou
