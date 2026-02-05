# Phase 5 - Sécurité Partie 1

Infrastructure Azure sécurisée avec Key Vault, Managed Identity, Private Endpoints et RBAC.

---

## Vue d'Ensemble

Cette phase implémente les best practices de sécurité Azure :

- **Azure Key Vault** : Gestion centralisée des secrets
- **Managed Identity** : Authentification sans secrets
- **Private Endpoints** : Isolation réseau complète
- **RBAC** : Contrôle d'accès granulaire
- **Azure Bastion** : Accès SSH sécurisé

---

## Architecture

```
┌─────────────────────────────────────────────────────────┐
│         Resource Group: rg-security-{env}               │
│                                                         │
│  ┌───────────────────────────────────────────────────┐ │
│  │    VNet: vnet-security-{env}                      │ │
│  │                                                   │ │
│  │  ┌──────────────┐    ┌─────────────────────────┐│ │
│  │  │Subnet VMs    │    │Subnet Private Endpoints ││ │
│  │  │              │    │                         ││ │
│  │  │  ┌───────┐   │    │  ┌────────────────┐    ││ │
│  │  │  │ VM    │───┼────┼──│Private Endpoint│    ││ │
│  │  │  │+ MI   │   │    │  │                │    ││ │
│  │  │  └───────┘   │    │  └────────┬───────┘    ││ │
│  │  └──────────────┘    └────────────┼───────────┘│ │
│  └───────────────────────────────────┼─────────────┘ │
│                                      │               │
│                              Private Link            │
│                                      │               │
│                           ┌──────────▼──────────┐    │
│                           │   Key Vault         │    │
│                           │                     │    │
│                           │  Secrets:           │    │
│                           │  • db-password      │    │
│                           │  • api-key          │    │
│                           └─────────────────────┘    │
└─────────────────────────────────────────────────────────┘
```

---

## Environnements

| Environnement | VNet CIDR   | VM Size       | Key Vault SKU | Storage Replication |
| ------------- | ----------- | ------------- | ------------- | ------------------- |
| **DEV**       | 10.0.0.0/16 | Standard_B1s  | standard      | LRS                 |
| **STAGING**   | 10.1.0.0/16 | Standard_B2s  | standard      | LRS                 |
| **PROD**      | 10.2.0.0/16 | Standard_B2ms | premium       | GRS                 |

---

## Structure du Projet

```
phase5-securite-partie1/
├── assets/                       # Diagrammes architecture
├── docs/                         # Documentation (5 fichiers)
├── modules/                      # Modules Terraform (7 modules)
│   ├── networking/
│   ├── managed-identity/
│   ├── key-vault/
│   ├── private-endpoint/
│   ├── compute/
│   ├── storage/
│   └── bastion/
├── environments/                 # Configurations par environnement (3 envs)
│   ├── dev/
│   ├── staging/
│   └── prod/
├── scripts/                      # Scripts automatisation (12 scripts)
└── tests/                        # Scripts de test (3 tests)
```

---

## Prérequis

### Outils

- **Azure CLI** >= 2.50.0
- **Git** >= 2.30.0
- **Terraform** >= 1.5.0 (optionnel, TFC utilisé)
- **Compte Azure** avec subscription active
- **Compte GitHub** pour VCS
- **Compte Terraform Cloud** (gratuit)

### Configuration

1. Azure CLI configuré
2. Service Principal créé
3. Clés SSH générées
4. Repository GitHub créé
5. Organisation Terraform Cloud créée

---

## Quick Start

### 1. Configuration Initiale

```bash
# Cloner le repository
git clone https://github.com/VOTRE_USERNAME/phase5-securite-partie1.git
cd phase5-securite-partie1

# Configuration Azure
./scripts/setup-azure.sh

# Suivre les instructions pour configurer TFC
```

### 2. Créer les Workspaces TFC

Sur Terraform Cloud :

1. Créer l'organisation `palou-terraform` ou donner le nom qui vous convient
2. Créer 3 workspaces :
   - `phase5-security-dev`
   - `phase5-security-staging`
   - `phase5-security-prod`
3. Connecter chaque workspace au repository GitHub
4. Configurer en mode VCS-driven

### 3. Configurer les Variables TFC

Créer un **Variable Set** partagé :

**Environment Variables (Sensitive) :**

- `ARM_SUBSCRIPTION_ID`
- `ARM_TENANT_ID`
- `ARM_CLIENT_ID`
- `ARM_CLIENT_SECRET`

**Terraform Variables :**

- `ssh_public_key` (Sensitive, HCL)

**Variables par Workspace :**

- `key_vault_name` (unique)
- `storage_account_name` (unique)

### 4. Déployer DEV

```bash
# Modifier le code si nécessaire
vim environments/dev/terraform.tfvars

# Commit et push (déclenche TFC)
git add .
git commit -m "feat: initial dev deployment"
git push origin main

# OU utiliser le script
./scripts/deploy-dev.sh
```

### 5. Tester depuis la VM

```bash
# Se connecter via Bastion (Azure Portal)

# Depuis la VM, exécuter les tests
./scripts/test-managed-identity.sh
./tests/test-key-vault-access.sh
./tests/test-private-endpoint.sh
./tests/test-rbac.sh
```

---

## Workflow TFC + VCS-driven

### Déploiement via Pull Request

```bash
# 1. Créer une branche
git checkout -b feature/add-new-secret

# 2. Modifier le code
vim environments/dev/main.tf

# 3. Commit et push
git add .
git commit -m "feat: add new secret to key vault"
git push origin feature/add-new-secret

# 4. Créer PR sur GitHub
# TFC exécute automatiquement un speculative plan

# 5. Review du plan dans TFC

# 6. Merger la PR
# TFC applique automatiquement (si auto-apply activé)
```

---

## Scripts Disponibles

### Configuration

- `setup-azure.sh` : Configuration initiale Azure + TFC

### Déploiement

- `deploy-dev.sh` : Déploie DEV
- `deploy-staging.sh` : Déploie STAGING
- `deploy-prod.sh` : Déploie PROD
- `deploy-all.sh` : Déploie tous les environnements

### Gestion Secrets

- `add-secret.sh` : Ajouter un secret
- `rotate-secret.sh` : Rotation automatique

### Tests et Validation

- `test-managed-identity.sh` : Test MI
- `validate-security.sh` : Validation config

### Destruction

- `destroy-env.sh` : Détruire 1 environnement
- `destroy-all.sh` : Détruire tout

---

## Coûts Estimés

### Par Environnement (mensuel)

| Ressource | DEV         | STAGING     | PROD        |
| --------- | ----------- | ----------- | ----------- |
| VM        | 7 EUR       | 28 EUR      | 56 EUR      |
| Bastion   | 136 EUR     | 136 EUR     | 136 EUR     |
| Key Vault | 1 EUR       | 1 EUR       | 1 EUR       |
| Storage   | 1 EUR       | 1 EUR       | 5 EUR       |
| Network   | 2 EUR       | 2 EUR       | 2 EUR       |
| **TOTAL** | **147 EUR** | **168 EUR** | **200 EUR** |

**Recommandation :** Détruire après chaque session de test.

**Coût pour 6 heures de test DEV :** ~4 EUR

---

## Sécurité

### Principes Appliqués

1. **Zero Trust** : Pas d'accès implicite
2. **Principe du Moindre Privilège** : Permissions minimales
3. **Defense in Depth** : Multiples couches de sécurité
4. **Secrets Management** : Aucun secret dans le code

### Caractéristiques de sécurité

- Pas d'IP publique sur les VMs
- Private Endpoints pour PaaS
- RBAC granulaire
- Managed Identity (zero secrets)
- Soft Delete + Purge Protection
- Network Security Groups
- Azure Bastion uniquement

---

## Tests

Tous les scripts de test sont dans `tests/` et doivent être exécutés depuis la VM : Pour cela, il faut les copier manuellement dans la vm et les exécuter.

```bash
# Test 1 : Accès Key Vault via MI
./tests/test-key-vault-access.sh

# Test 2 : Private Endpoints
./tests/test-private-endpoint.sh

# Test 3 : RBAC
./tests/test-rbac.sh
```

**Résultats attendus :** Tous les tests doivent passer.

---

## Troubleshooting

### Problème : Secret introuvable

```bash
# Vérifier que la MI a les permissions
az role assignment list \
  --assignee <principal-id> \
  --scope <keyvault-id>
```

### Problème : DNS résout IP publique

```bash
# Vérifier Private DNS Zone
az network private-dns zone list \
  --resource-group rg-security-dev

# Vérifier le lien VNet
az network private-dns link vnet list \
  --resource-group rg-security-dev \
  --zone-name privatelink.vaultcore.azure.net
```

### Problème : Timeout connexion

```bash
# Vérifier NSG
az network nsg rule list \
  --resource-group rg-security-dev \
  --nsg-name nsg-private-endpoints
```

---

## Documentation

### Fichiers Importants

- `SETUP.md` : Guide complet pas-à-pas
- `docs/01_key-vault-intro.md` : Introduction Key Vault
- `docs/02_managed-identities.md` : Managed Identities
- `docs/03_private-endpoints.md` : Private Endpoints
- `docs/04_rbac-avance.md` : RBAC Avancé
- `docs/05_exercice-pratique.md` : Exercice complet

### Ressources Externes

- [Azure Key Vault Best Practices](https://learn.microsoft.com/azure/key-vault/general/best-practices)
- [Managed Identities Overview](https://learn.microsoft.com/azure/active-directory/managed-identities-azure-resources/overview)
- [Private Link Documentation](https://learn.microsoft.com/azure/private-link/private-link-overview)

---

## Maintenance

### Rotation des Secrets

```bash
# Rotation manuelle
./scripts/rotate-secret.sh \
  --vault-name kv-security-prod-xxxxx \
  --secret-name db-password
```

### Validation Mensuelle

```bash
# Vérifier la config de sécurité
./scripts/validate-security.sh --environment prod
```

---

## Nettoyage

### Détruire un Environnement

```bash
./scripts/destroy-env.sh --environment dev
```

### Détruire Tout

```bash
./scripts/destroy-all.sh
```

**ATTENTION :** Destruction via TFC uniquement (VCS-driven).

---

## Contribution

1. Fork le projet
2. Créer une branche feature
3. Commit les changements
4. Push vers la branche
5. Créer une Pull Request

---

## Auteur

**Palou**

---

## Prochaines Phases

- **Phase 6** : Sécurité Partie 2 (NSG avancés, Azure Firewall)
- **Phase 7** : Monitoring et Alertes
- **Phase 8** : CI/CD avec GitHub Actions
- **Phase 9** : High Availability et Disaster Recovery
- **Phase 10** : Kubernetes (AKS)
