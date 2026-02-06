# Phase 5 - Sécurité Partie 1

Infrastructure Azure sécurisée avec Key Vault, Managed Identity, Private Endpoints et RBAC.

---

## Vue d'Ensemble

Cette phase implémente les best practices de sécurité Azure avec une approche pragmatique adaptée au déploiement via Terraform Cloud :

- **Azure Key Vault** : Gestion centralisée des secrets
- **Managed Identity** : Authentification sans secrets (zero credentials)
- **Private Endpoints** : Communication privée entre services Azure
- **RBAC** : Contrôle d'accès granulaire avec principe du moindre privilège
- **Azure Bastion** : Accès SSH sécurisé sans IP publique sur les VMs

---

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│         Resource Group: rg-security-{env}                   │
│                                                             │
│  ┌───────────────────────────────────────────────────────┐ │
│  │    VNet: vnet-security-{env}                          │ │
│  │                                                       │ │
│  │  ┌──────────────────┐    ┌─────────────────────────┐│ │
│  │  │  Subnet VMs      │    │Subnet Private Endpoints ││ │
│  │  │  10.x.1.0/24     │    │  10.x.2.0/24            ││ │
│  │  │                  │    │                         ││ │
│  │  │  ┌────────────┐  │    │  ┌──────────────────┐  ││ │
│  │  │  │ VM         │  │    │  │Private Endpoint  │  ││ │
│  │  │  │ + Managed  │──┼────┼──│Key Vault         │  ││ │
│  │  │  │   Identity │  │    │  │10.x.2.4          │  ││ │
│  │  │  └────────────┘  │    │  └──────────────────┘  ││ │
│  │  │                  │    │                         ││ │
│  │  │                  │    │  ┌──────────────────┐  ││ │
│  │  │                  │────┼──│Private Endpoint  │  ││ │
│  │  │                  │    │  │Storage           │  ││ │
│  │  │                  │    │  │10.x.2.5          │  ││ │
│  │  └──────────────────┘    │  └──────────────────┘  ││ │
│  │                          └─────────────────────────┘│ │
│  │                                                      │ │
│  │  ┌──────────────────┐                                │ │
│  │  │  Subnet Bastion  │                                │ │
│  │  │  10.x.3.0/27     │                                │ │
│  │  │  ┌────────────┐  │                                │ │
│  │  │  │Azure       │  │                                │ │
│  │  │  │Bastion     │  │                                │ │
│  │  │  └────────────┘  │                                │ │
│  │  └──────────────────┘                                │ │
│  └───────────────────────────────────────────────────────┘ │
│                                                             │
│                         Private Link                        │
│                              │                              │
│                  ┌───────────┴────────────┐                 │
│                  │                        │                 │
│           ┌──────▼──────────┐    ┌────────▼───────────┐    │
│           │   Key Vault     │    │   Storage Account  │    │
│           │                 │    │                    │    │
│           │  Secrets:       │    │  Containers:       │    │
│           │  - db-password  │    │  - logs            │    │
│           │  - api-key      │    │  - backups         │    │
│           └─────────────────┘    │  - config          │    │
│                                  └────────────────────┘    │
└─────────────────────────────────────────────────────────────┘
```

---

## Flux de Sécurité

### 1. Authentification de la VM

```
VM démarre
    │
    ↓
Azure Active Directory attribue automatiquement une Managed Identity
    │
    ↓
La VM obtient un token JWT sans aucun secret stocké
    │
    ↓
Token utilisé pour s'authentifier auprès des services Azure
```

### 2. Accès aux Secrets via Private Endpoint

```
Application sur la VM
    │
    ↓ az keyvault secret show...
    │
Managed Identity s'authentifie (token automatique)
    │
    ↓ Réseau privé Azure (10.x.2.4)
    │
Private Endpoint Key Vault
    │
    ↓ Private Link (backbone Azure)
    │
Key Vault vérifie les permissions RBAC
    │
    ↓
Secret retourné si autorisé (Key Vault Secrets User)
```

### 3. Accès au Storage via Private Endpoint

```
Application sur la VM
    │
    ↓ az storage blob upload...
    │
Managed Identity s'authentifie
    │
    ↓ Réseau privé Azure (10.x.2.5)
    │
Private Endpoint Storage
    │
    ↓ Private Link
    │
Storage vérifie les permissions RBAC
    │
    ↓
Opération autorisée si Storage Blob Data Reader/Contributor
```

---

## Environnements

| Environnement | VNet CIDR   | VM Size         | Key Vault SKU | Storage Replication | Purge Protection |
| ------------- | ----------- | --------------- | ------------- | ------------------- | ---------------- |
| **DEV**       | 10.0.0.0/16 | Standard_D2s_v6 | standard      | LRS                 | Désactivé        |
| **STAGING**   | 10.1.0.0/16 | Standard_D4s_v6 | standard      | GRS                 | Activé           |
| **PROD**      | 10.2.0.0/16 | Standard_D8s_v6 | premium       | RAGRS               | Activé           |

**Note sur les tailles de VM :** Les séries B (Standard_B1s, Standard_B2s) ne sont actuellement pas disponibles dans la région francecentral. Nous utilisons les séries D v6 qui offrent de meilleures performances et disponibilité.

---

## Note Importante sur la Sécurité Réseau

### Compromis pour le Déploiement via Terraform Cloud

Cette infrastructure utilise `public_network_access_enabled = true` pour Key Vault et Storage Account dans tous les environnements (DEV, STAGING, PROD). Voici pourquoi :

#### Le Problème

Terraform Cloud s'exécute sur des serveurs AWS depuis Internet avec des IP dynamiques. Pour déployer une infrastructure avec `public_network_access_enabled = false`, Terraform Cloud ne pourrait pas :

- Créer les secrets dans Key Vault
- Créer les containers dans Storage Account
- Vérifier l'état des ressources existantes

#### Notre Approche

```
Configuration Actuelle :
├── public_network_access_enabled = true
│   └── Permet à TFC de gérer l'infrastructure depuis Internet
│
├── network_acls et network_rules COMMENTÉS
│   └── Pas de firewall (sinon erreur 403 avec les IP dynamiques de TFC)
│
└── Private Endpoints CRÉÉS ET FONCTIONNELS
    └── La VM accède UNIQUEMENT via réseau privé Azure
```

#### Ce Qui Est Sécurisé

1. **Authentification stricte** : Seuls les comptes avec permissions RBAC peuvent accéder
2. **Private Endpoints fonctionnels** : La VM utilise TOUJOURS le réseau privé (10.x.2.x)
3. **Pas d'IP publique sur la VM** : Accès uniquement via Azure Bastion
4. **Managed Identity** : Zéro credential stocké dans le code ou sur la VM
5. **RBAC granulaire** : Principe du moindre privilège strictement appliqué

#### Pour un Déploiement Zero-Trust Complet

En production réelle, trois options existent :

**Option A : Self-Hosted Agent Terraform**

```
Agent Terraform dans un VNet Azure
    │
    ↓ Accès via Private Endpoints
    │
Services Azure (Key Vault, Storage)
```

**Option B : Déploiement Local via VPN**

```
Poste local connecté au VNet Azure via VPN
    │
    ↓ Terraform s'exécute localement
    │
Services Azure accessibles via Private Endpoints
```

**Option C : Déploiement en Deux Phases**

```
Phase 1 : Déployer avec public_network_access = true
Phase 2 : Verrouiller avec public_network_access = false
    │
    └── Les secrets doivent être créés manuellement depuis la VM
```

#### Documentation pour les Utilisateurs

Cette configuration est documentée et expliquée dans le code via des commentaires détaillés dans `modules/key-vault/main.tf` et `modules/storage/main.tf`. Les sections `network_acls` et `network_rules` sont commentées avec des explications complètes sur :

- Pourquoi elles sont désactivées
- Quand les réactiver
- Comment configurer un déploiement Zero-Trust complet

---

## Permissions RBAC Requises

### 1. Service Principal Terraform (pour TFC)

Le Service Principal utilisé par Terraform Cloud nécessite les rôles suivants au niveau de la Subscription :

| Rôle                              | Pourquoi                                      | Scope                                                 |
| --------------------------------- | --------------------------------------------- | ----------------------------------------------------- |
| **Contributor**                   | Créer/modifier/supprimer les ressources Azure | Subscription                                          |
| **User Access Administrator**     | Créer les role assignments RBAC               | Subscription                                          |
| **Key Vault Administrator**       | Créer les secrets dans Key Vault              | Key Vault (assigné dynamiquement par Terraform)       |
| **Storage Blob Data Contributor** | Créer les containers dans Storage             | Storage Account (assigné dynamiquement par Terraform) |

**Commandes pour assigner les rôles :**

```bash
# Récupérer l'Object ID du Service Principal
SP_OBJECT_ID=$(az ad sp list --display-name "sp-terraform-phase5" --query "[0].id" -o tsv)
SUBSCRIPTION_ID=$(az account show --query id -o tsv)

# Contributor (si pas déjà assigné lors de la création)
az role assignment create \
  --assignee $SP_OBJECT_ID \
  --role "Contributor" \
  --scope "/subscriptions/$SUBSCRIPTION_ID"

# User Access Administrator
az role assignment create \
  --assignee $SP_OBJECT_ID \
  --role "User Access Administrator" \
  --scope "/subscriptions/$SUBSCRIPTION_ID"
```

**Note :** Les rôles "Key Vault Administrator" et "Storage Blob Data Contributor" sont assignés automatiquement par Terraform via les ressources `azurerm_role_assignment` dans le code.

### 2. Utilisateur Azure (pour voir les secrets dans le Portal)

Votre compte utilisateur Azure nécessite un rôle pour consulter les secrets dans Azure Portal :

| Rôle                          | Pourquoi                  | Scope     |
| ----------------------------- | ------------------------- | --------- |
| **Key Vault Secrets Officer** | Lire et gérer les secrets | Key Vault |

**OU (lecture seule) :**

| Rôle                       | Pourquoi                    | Scope     |
| -------------------------- | --------------------------- | --------- |
| **Key Vault Secrets User** | Lire les secrets uniquement | Key Vault |

**Assignation via Azure Portal :**

1. Aller dans Key Vault → Access control (IAM)
2. Cliquer "Add" → "Add role assignment"
3. Role : Sélectionner "Key Vault Secrets Officer"
4. Members : Sélectionner votre compte utilisateur
5. Review + assign

**Assignation via Azure CLI :**

```bash
# Récupérer votre Object ID
USER_OBJECT_ID=$(az ad signed-in-user show --query id -o tsv)

# Récupérer l'ID du Key Vault
KEYVAULT_ID=$(az keyvault show \
  --name kv-security-dev-xxxxx \
  --query id -o tsv)

# Assigner le rôle
az role assignment create \
  --assignee $USER_OBJECT_ID \
  --role "Key Vault Secrets Officer" \
  --scope $KEYVAULT_ID
```

### 3. Managed Identity de la VM (assignée automatiquement par Terraform)

La Managed Identity de la VM reçoit automatiquement ces rôles via le code Terraform :

| Rôle                         | Pourquoi                    | Assigné par                  |
| ---------------------------- | --------------------------- | ---------------------------- |
| **Key Vault Secrets User**   | Lire les secrets uniquement | `environments/{env}/main.tf` |
| **Storage Blob Data Reader** | Lire les blobs uniquement   | `environments/{env}/main.tf` |

Ces rôles appliquent le **principe du moindre privilège** : la VM peut lire mais PAS écrire ou supprimer.

---

## Structure du Projet

```
phase5-securite-partie1/
├── assets/                       # Diagrammes architecture
│   └── architecture-phase5.png
├── docs/                         # Documentation (5 fichiers)
│   ├── 01_key-vault-intro.md
│   ├── 02_managed-identities.md
│   ├── 03_private-endpoints.md
│   ├── 04_rbac-avance.md
│   └── 05_exercice-pratique.md
├── modules/                      # Modules Terraform (7 modules × 3 fichiers)
│   ├── networking/
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── managed-identity/
│   ├── key-vault/
│   ├── private-endpoint/
│   ├── compute/
│   ├── storage/
│   └── bastion/
├── environments/                 # Configurations par environnement
│   ├── dev/
│   │   ├── backend.tf
│   │   ├── providers.tf
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   ├── outputs.tf
│   │   └── terraform.tfvars
│   ├── staging/
│   └── prod/
├── scripts/                      # Scripts automatisation (12 scripts)
│   ├── README.md
│   ├── setup-azure.sh
│   ├── deploy-dev.sh
│   ├── deploy-staging.sh
│   ├── deploy-prod.sh
│   ├── deploy-all.sh
│   ├── test-managed-identity.sh
│   ├── add-secret.sh
│   ├── rotate-secret.sh
│   ├── validate-security.sh
│   ├── destroy-env.sh
│   └── destroy-all.sh
└── tests/                        # Scripts de test (3 tests)
    ├── test-key-vault-access.sh
    ├── test-private-endpoint.sh
    └── test-rbac.sh
```

---

## Prérequis

### Outils

- **Azure CLI** >= 2.50.0
- **Git** >= 2.30.0
- **Terraform** >= 1.5.0 (optionnel si utilisation de TFC uniquement)
- **Compte Azure** avec subscription active
- **Compte GitHub** pour Version Control
- **Compte Terraform Cloud** (plan gratuit suffisant)

### Accès et Permissions

1. Azure CLI configuré et authentifié
2. Service Principal créé avec les rôles nécessaires (voir section Permissions RBAC)
3. Clés SSH générées pour accès aux VMs
4. Repository GitHub créé et accessible
5. Organisation Terraform Cloud créée

---

## Quick Start

### 1. Configuration Initiale

```bash
# Cloner le repository
git clone https://github.com/VOTRE_USERNAME/phase5-securite-partie1.git
cd phase5-securite-partie1

# Exécuter le script de configuration Azure
./scripts/setup-azure.sh
```

### 2. Configurer Terraform Cloud

Suivre le guide détaillé dans `SETUP.md` pour :

- Créer l'organisation TFC
- Créer les 3 workspaces (dev, staging, prod)
- Configurer les variables (credentials Azure, clé SSH)
- Connecter au repository GitHub

### 3. Déployer l'Environnement DEV

```bash
# Via script automatisé
./scripts/deploy-dev.sh

# OU manuellement via Git
git add .
git commit -m "feat: initial dev deployment"
git push origin main
# Le push déclenche automatiquement le run dans TFC
```

### 4. Tester l'Infrastructure

```bash
# Se connecter à la VM via Azure Bastion (Azure Portal)
# Puis depuis la VM, exécuter :

# Test authentification Managed Identity
az login --identity

# Test accès Key Vault
az keyvault secret show \
  --vault-name kv-security-dev-xxxxx \
  --name db-password

# Test résolution DNS Private Endpoint
nslookup kv-security-dev-xxxxx.vault.azure.net
# Doit retourner une IP 10.0.2.x
```

---

## Cas d'Usage Pratiques

### La VM Accède aux Services Azure

#### 1. Récupérer un Secret pour une Application

```bash
# Script qui tourne sur la VM
#!/bin/bash

# Récupération automatique du secret via Managed Identity
DB_PASSWORD=$(az keyvault secret show \
  --vault-name kv-security-dev-xxxxx \
  --name db-password \
  --query value -o tsv)

# Utilisation du secret pour connexion base de données
psql -h mydb.postgres.database.azure.com \
     -U admin \
     -d production \
     --password=$DB_PASSWORD
```

#### 2. Stocker des Logs dans le Storage Account

```bash
# L'application génère des logs
echo "Application started at $(date)" > /tmp/app.log

# Upload vers Storage via Private Endpoint (10.0.2.5)
az storage blob upload \
  --account-name stsecuritydevxxxxx \
  --container-name logs \
  --name "app-$(date +%Y%m%d).log" \
  --file /tmp/app.log \
  --auth-mode login
```

#### 3. Télécharger une Configuration depuis Storage

```bash
# Téléchargement de fichier config via Private Endpoint
az storage blob download \
  --account-name stsecuritydevxxxxx \
  --container-name config \
  --name app-config.json \
  --file /etc/myapp/config.json \
  --auth-mode login
```

**Tous ces accès passent par les Private Endpoints** :

- Aucun trafic ne sort sur Internet
- Communication uniquement via réseau privé Azure (10.x.2.x)
- Latence réduite et sécurité maximale

---

## Workflow de Déploiement avec TFC

### Pull Request → Plan → Apply

```bash
# 1. Créer une branche feature
git checkout -b feature/add-monitoring-secret

# 2. Modifier le code
vim modules/key-vault/main.tf
# Ajouter un nouveau secret pour monitoring

# 3. Commit et push
git add .
git commit -m "feat: add monitoring secret to key vault"
git push origin feature/add-monitoring-secret

# 4. Créer Pull Request sur GitHub
# TFC détecte la PR et exécute un "speculative plan"

# 5. Review du plan dans TFC
# Vérifier les changements prévus

# 6. Merger la PR sur GitHub
# TFC exécute automatiquement l'apply (si auto-apply activé)

# 7. Vérifier le déploiement
# Consulter les logs dans TFC
```

---

## Coûts Estimés

### Par Environnement (mensuel, 24/7)

| Ressource               | DEV         | STAGING     | PROD        |
| ----------------------- | ----------- | ----------- | ----------- |
| VM D2s_v6               | 28 EUR      | 56 EUR      | 112 EUR     |
| Bastion                 | 136 EUR     | 136 EUR     | 136 EUR     |
| Key Vault               | 1 EUR       | 1 EUR       | 1 EUR       |
| Storage (LRS/GRS/RAGRS) | 1 EUR       | 3 EUR       | 5 EUR       |
| Network (VNet, PE)      | 5 EUR       | 5 EUR       | 5 EUR       |
| **TOTAL**               | **171 EUR** | **201 EUR** | **259 EUR** |

### Recommandations pour Réduire les Coûts

**Pour l'apprentissage :**

- Détruire l'infrastructure après chaque session de test
- Coût pour 6 heures de test DEV : environ 5 EUR
- Utiliser uniquement DEV, pas besoin de STAGING/PROD pour apprendre

**Commande de destruction :**

```bash
./scripts/destroy-env.sh --environment dev
```

---

## Sécurité

### Principes Appliqués

1. **Zero Trust Network** : Pas d'accès implicite, tout doit être explicitement autorisé
2. **Principe du Moindre Privilège** : Permissions minimales nécessaires uniquement
3. **Defense in Depth** : Plusieurs couches de sécurité (RBAC + Network + Identity)
4. **Secrets Management** : Aucun secret dans le code, tout dans Key Vault
5. **Identité Managée** : Pas de credentials stockés, authentification automatique

### Caractéristiques de Sécurité

- Aucune IP publique sur les VMs (accès via Azure Bastion uniquement)
- Private Endpoints pour tous les services PaaS (Key Vault, Storage)
- RBAC granulaire avec rôles spécifiques par service
- Managed Identity élimine tout besoin de stocker des credentials
- Soft Delete activé sur Key Vault (protection contre suppressions accidentelles)
- Network Security Groups sur tous les subnets
- Azure Bastion en mode Basic (pas d'accès direct SSH depuis Internet)

---

## Tests et Validation

### Tests Disponibles

Les scripts de test doivent être exécutés **depuis la VM** après connexion via Azure Bastion.

#### 1. Test Managed Identity

```bash
# Copier le script sur la VM
./tests/test-key-vault-access.sh

# Vérifie :
# - Token JWT obtenu automatiquement
# - Accès aux secrets Key Vault
# - Permissions RBAC correctes
```

#### 2. Test Private Endpoints

```bash
./tests/test-private-endpoint.sh

# Vérifie :
# - Résolution DNS vers IP privée (10.x.2.x)
# - Connectivité réseau via Private Link
# - Pas d'accès via IP publique
```

#### 3. Test RBAC

```bash
./tests/test-rbac.sh

# Vérifie :
# - Lecture autorisée (Key Vault Secrets User)
# - Écriture refusée (principe du moindre privilège)
# - Liste des rôles assignés
```

### Validation Sécurité Complète

```bash
# Depuis votre machine locale
./scripts/validate-security.sh --environment dev

# Vérifie :
# - Configuration NSG
# - Private Endpoints créés
# - RBAC correctement configuré
# - Pas d'IP publique sur les VMs
# - Soft Delete activé sur Key Vault
```

---

## Troubleshooting

### Problème : Taille de VM Non Disponible

**Erreur :**

```
SkuNotAvailable: The requested VM size 'Standard_B1s' is not available in location 'francecentral'
```

**Solution :**
Les tailles B-series (B1s, B2s) ne sont pas toujours disponibles dans francecentral. Utiliser les tailles D-series v6 à la place :

- DEV : Standard_D2s_v6
- STAGING : Standard_D4s_v6
- PROD : Standard_D8s_v6

### Problème : Erreur 403 "Forbidden" lors de la Création de Secrets

**Erreur :**

```
Error: checking for presence of existing Secret: StatusCode=403
Code="Forbidden" Message="Client address is not authorized"
```

**Causes possibles :**

1. Service Principal n'a pas les rôles nécessaires
2. Les sections `network_acls` ou `network_rules` ne sont pas commentées

**Solutions :**

1. Vérifier les rôles du Service Principal (voir section Permissions RBAC)
2. Vérifier que `network_acls` et `network_rules` sont bien commentés dans les modules
3. Si le Key Vault existe déjà avec firewall : le supprimer et redéployer

### Problème : Impossible de Voir les Secrets dans Azure Portal

**Cause :**
Votre compte utilisateur n'a pas les permissions RBAC nécessaires sur le Key Vault.

**Solution :**
Assigner le rôle "Key Vault Secrets Officer" ou "Key Vault Secrets User" à votre compte (voir section Permissions RBAC).

### Problème : La VM Ne Peut Pas Accéder au Key Vault

**Vérifications :**

```bash
# 1. Vérifier que la Managed Identity est assignée
az vm show \
  --name vm-security-dev \
  --resource-group rg-security-dev \
  --query identity

# 2. Vérifier les permissions RBAC
az role assignment list \
  --assignee <principal-id> \
  --scope <keyvault-id>

# 3. Vérifier le Private Endpoint
az network private-endpoint show \
  --name pe-keyvault-dev \
  --resource-group rg-security-dev

# 4. Tester la résolution DNS depuis la VM
nslookup kv-security-dev-xxxxx.vault.azure.net
# Doit retourner 10.0.2.4, pas une IP publique
```

---

## Documentation

### Fichiers Principaux

- `README.md` : Ce fichier, vue d'ensemble du projet
- `SETUP.md` : Guide détaillé pas-à-pas pour la configuration et le déploiement
- `docs/01_key-vault-intro.md` : Introduction à Azure Key Vault
- `docs/02_managed-identities.md` : Comprendre les Managed Identities
- `docs/03_private-endpoints.md` : Fonctionnement des Private Endpoints
- `docs/04_rbac-avance.md` : RBAC avancé et best practices
- `docs/05_exercice-pratique.md` : Exercice pratique complet

### Ressources Externes

- [Azure Key Vault Best Practices](https://learn.microsoft.com/azure/key-vault/general/best-practices)
- [Managed Identities Overview](https://learn.microsoft.com/azure/active-directory/managed-identities-azure-resources/overview)
- [Private Link Documentation](https://learn.microsoft.com/azure/private-link/private-link-overview)
- [Azure RBAC Documentation](https://learn.microsoft.com/azure/role-based-access-control/overview)

---

## Maintenance

### Rotation des Secrets

```bash
# Rotation automatique d'un secret
./scripts/rotate-secret.sh \
  --vault-name kv-security-prod-xxxxx \
  --secret-name db-password
```

### Validation Mensuelle de la Sécurité

```bash
# Audit de sécurité automatisé
./scripts/validate-security.sh --environment prod

# Génère un rapport avec :
# - État des NSG
# - Configuration RBAC
# - Private Endpoints
# - Soft Delete et Purge Protection
```

---

## Nettoyage

### Détruire un Environnement Spécifique

```bash
./scripts/destroy-env.sh --environment dev

# OU via Terraform Cloud :
# 1. Workspace → Settings → Destruction and Deletion
# 2. Queue destroy plan
# 3. Confirmer la destruction
```

### Détruire Tous les Environnements

```bash
./scripts/destroy-all.sh

# Puis confirmer dans chaque workspace TFC
```

**Important :** Toujours détruire via Terraform Cloud pour maintenir la cohérence du state.

---

## Contribution

1. Fork le projet
2. Créer une branche feature (`git checkout -b feature/nouvelle-fonctionnalite`)
3. Commit les changements (`git commit -m "feat: ajouter nouvelle fonctionnalité"`)
4. Push vers la branche (`git push origin feature/nouvelle-fonctionnalite`)
5. Créer une Pull Request

### Convention de Commits

Utiliser le format [Conventional Commits](https://www.conventionalcommits.org/) :

- `feat:` nouvelle fonctionnalité
- `fix:` correction de bug
- `docs:` modification documentation
- `refactor:` refactoring code
- `test:` ajout/modification tests

---

## Auteur

## **Palou**

## Licence

Ce projet est à usage éducatif uniquement.

---

## Prochaines Phases

- **Phase 6** : Sécurité Partie 2 (Azure Firewall, Hub-and-Spoke, NSG avancés)
- **Phase 7** : Monitoring et Observabilité (Log Analytics, Application Insights, Alertes)
- **Phase 8** : CI/CD Avancé (GitHub Actions, Multi-stage Deployments)
- **Phase 9** : High Availability et Disaster Recovery (Traffic Manager, Backup, Réplication)
- **Phase 10** : Kubernetes et Conteneurisation (Azure Kubernetes Service)
