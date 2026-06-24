# Phase 5 : Sécurité Partie 1

Infrastructure Azure sécurisée avec Key Vault, Managed Identity, Private Endpoints et RBAC.

```bash
git clone https://github.com/PalouAlzouma/Apprendre_Terraform_Et_Azure_Phase5
cd Apprendre_Terraform_Et_Azure_Phase5
```

---

## Vue d'Ensemble

Cette phase implémente les bonnes pratiques de sécurité Azure avec une approche pragmatique adaptée au déploiement via Terraform Cloud :

- Azure Key Vault : gestion centralisée des secrets
- Managed Identity : authentification sans secrets (zero credentials)
- Private Endpoints : communication privée entre services Azure
- RBAC : contrôle d'accès granulaire avec principe du moindre privilège
- Azure Bastion : accès SSH sécurisé sans IP publique sur les VMs

---

## Architecture

```
+---------------------------------------------------------------+
|         Resource Group: rg-security-{env}                     |
|                                                               |
|  +----------------------------------------------------------+ |
|  |    VNet: vnet-security-{env}                             | |
|  |                                                          | |
|  |  +-------------------+    +-------------------------+   | |
|  |  |  Subnet VMs       |    |Subnet Private Endpoints |   | |
|  |  |  10.x.1.0/24      |    |  10.x.2.0/24            |   | |
|  |  |                   |    |                         |   | |
|  |  |  +-------------+  |    |  +------------------+   |   | |
|  |  |  | VM          |  |    |  |Private Endpoint  |   |   | |
|  |  |  | + Managed   |--+----+--| Key Vault        |   |   | |
|  |  |  |   Identity  |  |    |  | 10.x.2.4         |   |   | |
|  |  |  +-------------+  |    |  +------------------+   |   | |
|  |  |                   |    |                         |   | |
|  |  |                   |    |  +------------------+   |   | |
|  |  |                   +----+--| Private Endpoint |   |   | |
|  |  |                   |    |  | Storage          |   |   | |
|  |  |                   |    |  | 10.x.2.5         |   |   | |
|  |  +-------------------+    |  +------------------+   |   | |
|  |                           +-------------------------+   | |
|  |                                                          | |
|  |  +-------------------+                                   | |
|  |  |  Subnet Bastion   |                                   | |
|  |  |  10.x.3.0/27      |                                   | |
|  |  |  +-------------+  |                                   | |
|  |  |  | Azure       |  |                                   | |
|  |  |  | Bastion     |  |                                   | |
|  |  |  +-------------+  |                                   | |
|  |  +-------------------+                                   | |
|  +----------------------------------------------------------+ |
|                                                               |
|                        Private Link                           |
|                             |                                 |
|              +--------------+--------------+                  |
|              |                             |                  |
|   +----------+----------+    +-------------+-----------+      |
|   |   Key Vault         |    |   Storage Account       |      |
|   |                     |    |                         |      |
|   |  Secrets:           |    |  Containers:            |      |
|   |  - db-password      |    |  - logs                 |      |
|   |  - api-key          |    |  - backups              |      |
|   +---------------------+    |  - config               |      |
|                              +-------------------------+      |
+---------------------------------------------------------------+
```

---

## Flux de Sécurité

### 1. Authentification de la VM

```
1. La VM démarre
2. -> Azure Active Directory attribue automatiquement une Managed Identity
3. -> La VM obtient un token JWT sans aucun secret stocké
4. -> Token utilisé pour s'authentifier auprès des services Azure
```

### 2. Accès aux Secrets via Private Endpoint

```
1. Application sur la VM exécute : az keyvault secret show...
2. -> Managed Identity s'authentifie (token automatique)
3. -> Requête acheminée vers le réseau privé Azure (10.x.2.4)
4. -> Private Endpoint reçoit la requête via Private Link (backbone Azure)
5. -> Key Vault vérifie les permissions RBAC
6. -> Secret retourné si le rôle Key Vault Secrets User est présent
```

### 3. Accès au Storage via Private Endpoint

```
1. Application sur la VM exécute : az storage blob upload...
2. -> Managed Identity s'authentifie
3. -> Requête acheminée vers le réseau privé Azure (10.x.2.5)
4. -> Private Endpoint reçoit la requête via Private Link
5. -> Storage vérifie les permissions RBAC
6. -> Opération autorisée si Storage Blob Data Reader ou Contributor
```

---

## Environnements

| Environnement | VNet CIDR   | VM Size         | Key Vault SKU | Storage Replication | Purge Protection |
| ------------- | ----------- | --------------- | ------------- | ------------------- | ---------------- |
| DEV           | 10.0.0.0/16 | Standard_D2s_v6 | standard      | LRS                 | Désactivé        |
| STAGING       | 10.1.0.0/16 | Standard_D4s_v6 | standard      | GRS                 | Activé           |
| PROD          | 10.2.0.0/16 | Standard_D8s_v6 | premium       | RAGRS               | Activé           |

Note sur les tailles de VM : les séries B (Standard_B1s, Standard_B2s) ne sont pas disponibles dans la région francecentral. Cette infrastructure utilise les séries D v6 qui offrent de meilleures performances et une meilleure disponibilité.

---

## Note Importante sur la Sécurité Réseau

### Compromis pour le Déploiement via Terraform Cloud

Cette infrastructure utilise `public_network_access_enabled = true` pour Key Vault et Storage Account dans tous les environnements. Voici pourquoi.

#### Le Problème

Terraform Cloud s'exécute sur des serveurs AWS depuis Internet avec des IP dynamiques. Avec `public_network_access_enabled = false`, Terraform Cloud ne pourrait pas créer les secrets dans Key Vault, créer les containers dans Storage Account, ni vérifier l'état des ressources existantes.

#### Notre Approche

```
Configuration actuelle :
- public_network_access_enabled = true
  -> Permet à TFC de gérer l'infrastructure depuis Internet

- network_acls et network_rules commentés
  -> Pas de firewall (sinon erreur 403 avec les IP dynamiques de TFC)

- Private Endpoints créés et fonctionnels
  -> La VM accède UNIQUEMENT via réseau privé Azure
```

#### Ce Qui Est Sécurisé

1. Authentification stricte : seuls les comptes avec permissions RBAC peuvent accéder
2. Private Endpoints fonctionnels : la VM utilise toujours le réseau privé (10.x.2.x)
3. Pas d'IP publique sur la VM : accès uniquement via Azure Bastion
4. Managed Identity : zéro credential stocké dans le code ou sur la VM
5. RBAC granulaire : principe du moindre privilège strictement appliqué

#### Pour un Déploiement Zero-Trust Complet

En production réelle, trois options existent.

Option A : Self-Hosted Agent Terraform

```
Agent Terraform dans un VNet Azure
-> Accès aux services Azure via Private Endpoints
-> Aucune exposition Internet nécessaire
```

Option B : Déploiement Local via VPN

```
Ordinateur local connecté au VNet Azure via VPN
-> Terraform s'exécute localement
-> Services Azure accessibles via Private Endpoints
```

Option C : Déploiement en Deux Phases

```
Phase 1 : Déployer avec public_network_access = true
Phase 2 : Verrouiller avec public_network_access = false
-> Les secrets doivent être créés manuellement depuis la VM
```

Les sections `network_acls` et `network_rules` sont commentées dans le code avec des explications complètes sur les raisons et sur la marche à suivre pour activer un déploiement Zero-Trust.

---

## Permissions RBAC Requises

### 1. Service Principal Terraform (pour TFC)

Le Service Principal utilisé par Terraform Cloud nécessite les rôles suivants au niveau de la Subscription :

| Rôle                          | Pourquoi                            | Scope                                           |
| ----------------------------- | ----------------------------------- | ----------------------------------------------- |
| Contributor                   | Créer/modifier/supprimer ressources | Subscription                                    |
| User Access Administrator     | Créer les role assignments RBAC     | Subscription                                    |
| Key Vault Administrator       | Créer les secrets dans Key Vault    | Key Vault (assigné dynamiquement par Terraform) |
| Storage Blob Data Contributor | Créer les containers dans Storage   | Storage Account (assigné par Terraform)         |

Commandes pour assigner les rôles manuellement :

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

Note : les rôles "Key Vault Administrator" et "Storage Blob Data Contributor" sont assignés automatiquement par Terraform via les ressources `azurerm_role_assignment` dans le code.

### 2. Utilisateur Azure (pour voir les secrets dans le portail)

Votre compte utilisateur Azure nécessite un rôle pour consulter les secrets dans Azure Portal :

| Rôle                      | Pourquoi                  | Scope     |
| ------------------------- | ------------------------- | --------- |
| Key Vault Secrets Officer | Lire et gérer les secrets | Key Vault |
| Key Vault Secrets User    | Lire les secrets          | Key Vault |

Assignation via Azure CLI :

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

Assignation via Azure Portal :

1. Aller dans le Key Vault -> Access control (IAM)
2. Cliquer "Add" -> "Add role assignment"
3. Role : sélectionner "Key Vault Secrets Officer"
4. Members : sélectionner votre compte utilisateur
5. Review + assign

### 3. Managed Identity de la VM (assignée automatiquement par Terraform)

La Managed Identity de la VM reçoit automatiquement ces rôles via le code Terraform :

| Rôle                     | Pourquoi         | Assigné par                  |
| ------------------------ | ---------------- | ---------------------------- |
| Key Vault Secrets User   | Lire les secrets | `environments/{env}/main.tf` |
| Storage Blob Data Reader | Lire les blobs   | `environments/{env}/main.tf` |

Ces rôles appliquent le principe du moindre privilège : la VM peut lire mais pas écrire ni supprimer.

### Résumé Complet des Permissions

| Identité            | Rôle                          | Scope        | Assigné par | Pourquoi                 |
| ------------------- | ----------------------------- | ------------ | ----------- | ------------------------ |
| Service Principal   | Contributor                   | Subscription | Création SP | Gérer ressources Azure   |
| Service Principal   | User Access Administrator     | Subscription | Manuel      | Créer role assignments   |
| Service Principal   | Key Vault Administrator       | Key Vault    | Terraform   | Créer secrets            |
| Service Principal   | Storage Blob Data Contributor | Storage      | Terraform   | Créer containers         |
| Utilisateur Azure   | Key Vault Secrets Officer     | Key Vault    | Manuel      | Voir secrets dans Portal |
| Managed Identity VM | Key Vault Secrets User        | Key Vault    | Terraform   | VM lit secrets           |
| Managed Identity VM | Storage Blob Data Reader      | Storage      | Terraform   | VM lit blobs             |

---

## Structure du Projet

```
phase5-securite-partie1/
+-- assets/                        # Diagramme d'architecture
|   +-- architecture-phase5.png
+-- docs/                          # Documentation (5 fichiers)
|   +-- 01_key-vault-intro.md
|   +-- 02_managed-identities.md
|   +-- 03_private-endpoints.md
|   +-- 04_rbac-avance.md
|   +-- 05_exercice-pratique.md
+-- modules/                       # Modules Terraform (7 modules x 3 fichiers)
|   +-- networking/
|   |   +-- main.tf
|   |   +-- variables.tf
|   |   +-- outputs.tf
|   +-- managed-identity/
|   +-- key-vault/
|   +-- private-endpoint/
|   +-- compute/
|   +-- storage/
|   +-- bastion/
+-- environments/                  # Configurations par environnement
|   +-- dev/
|   |   +-- backend.tf
|   |   +-- providers.tf
|   |   +-- main.tf
|   |   +-- variables.tf
|   |   +-- outputs.tf
|   |   +-- terraform.tfvars
|   +-- staging/
|   +-- prod/
+-- scripts/                       # Scripts d'automatisation (12 scripts)
|   +-- README.md
|   +-- setup-azure.sh
|   +-- deploy-dev.sh
|   +-- deploy-staging.sh
|   +-- deploy-prod.sh
|   +-- deploy-all.sh
|   +-- test-managed-identity.sh
|   +-- add-secret.sh
|   +-- rotate-secret.sh
|   +-- validate-security.sh
|   +-- destroy-env.sh
|   +-- destroy-all.sh
+-- tests/                         # Scripts de test (3 tests)
|   +-- test-key-vault-access.sh
|   +-- test-private-endpoint.sh
|   +-- test-rbac.sh
+-- .gitignore
+-- QUICK-START.md
+-- README.md
+-- SETUP.md
```

---

## Prérequis

### Outils

- Azure CLI >= 2.50.0
- Git >= 2.30.0
- Compte Azure avec subscription active
- Compte GitHub pour le Version Control
- Compte Terraform Cloud (plan gratuit suffisant)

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
git clone https://github.com/PalouAlzouma/Apprendre_Terraform_Et_Azure_Phase5
cd Apprendre_Terraform_Et_Azure_Phase5

# Exécuter le script de configuration Azure
./scripts/setup-azure.sh
```

### 2. Personnaliser les Noms de Ressources

Les fichiers `terraform.tfvars` contiennent des placeholders `xxxxx` pour les noms de ressources qui doivent être globalement uniques dans Azure (Key Vault, Storage Account). Remplacer ces valeurs avant le premier déploiement :

```bash
# Générer un suffixe unique
SUFFIX=$(openssl rand -hex 3)
echo "Suffixe : $SUFFIX"

# Exemples de noms à utiliser :
# DEV     : kv-security-dev-$SUFFIX  /  stsecuritydev$SUFFIX
# STAGING : kv-security-stg-$SUFFIX  /  stsecuritystg$SUFFIX
# PROD    : kv-security-prod-$SUFFIX /  stsecurityprod$SUFFIX
```

Modifier ensuite les trois fichiers `environments/{dev,staging,prod}/terraform.tfvars` avec ces valeurs, puis fournir les mêmes noms dans les variables TFC de chaque workspace.

Les fichiers `environments/{dev,staging,prod}/backend.tf` contiennent également un placeholder `<votre-organisation-tfc>` à remplacer par le nom de votre organisation Terraform Cloud.

### 3. Configurer Terraform Cloud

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
# Une fois connecté sur la VM, exécuter :

# Test authentification Managed Identity
az login --identity

# Test accès Key Vault
az keyvault secret show \
  --vault-name kv-security-dev-xxxxx \
  --name db-password \
  --query value -o tsv

# Test résolution DNS Private Endpoint
nslookup kv-security-dev-xxxxx.vault.azure.net
# Doit retourner une IP 10.0.2.x (réseau privé)
```

---

## Cas d'Usage Pratiques

### 1. Récupérer un Secret pour une Application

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

### 2. Stocker des Logs dans le Storage Account

```bash
# Générer un fichier de log
echo "Application started at $(date)" > /tmp/app.log

# Upload vers Storage via Private Endpoint (10.0.2.5)
az storage blob upload \
  --account-name stsecuritydevxxxxx \
  --container-name logs \
  --name "app-$(date +%Y%m%d).log" \
  --file /tmp/app.log \
  --auth-mode login
```

### 3. Télécharger une Configuration depuis Storage

```bash
az storage blob download \
  --account-name stsecuritydevxxxxx \
  --container-name config \
  --name app-config.json \
  --file /etc/myapp/config.json \
  --auth-mode login
```

Tous ces accès passent par les Private Endpoints : aucun trafic ne sort sur Internet, communication uniquement via réseau privé Azure (10.x.2.x), latence réduite et sécurité maximale.

---

## Workflow de Déploiement avec TFC

### Pull Request -> Plan -> Apply

```bash
# 1. Créer une branche feature
git checkout -b feature/add-monitoring-secret

# 2. Modifier le code
# Exemple : ajouter un nouveau secret dans modules/key-vault/main.tf

# 3. Commit et push
git add .
git commit -m "feat: add monitoring secret to key vault"
git push origin feature/add-monitoring-secret

# 4. Créer une Pull Request sur GitHub
# TFC détecte la PR et exécute un speculative plan

# 5. Review du plan dans TFC
# Vérifier les changements prévus avant de merger

# 6. Merger la PR sur GitHub
# TFC exécute automatiquement l'apply (si auto-apply activé pour DEV)

# 7. Vérifier le déploiement dans les logs TFC
```

---

## Coûts Estimés

### Par Environnement (mensuel, 24/7)

| Ressource               | DEV     | STAGING | PROD    |
| ----------------------- | ------- | ------- | ------- |
| VM D2s_v6               | 28 EUR  | 56 EUR  | 112 EUR |
| Bastion                 | 136 EUR | 136 EUR | 136 EUR |
| Key Vault               | 1 EUR   | 1 EUR   | 1 EUR   |
| Storage (LRS/GRS/RAGRS) | 1 EUR   | 3 EUR   | 5 EUR   |
| Network (VNet, PE)      | 5 EUR   | 5 EUR   | 5 EUR   |
| Total                   | 171 EUR | 201 EUR | 259 EUR |

### Recommandations pour Réduire les Coûts

Pour l'apprentissage, détruire l'infrastructure après chaque session de test. Le coût pour 6 heures de test sur DEV est d'environ 5 EUR. Il n'est pas nécessaire de déployer STAGING et PROD pour apprendre.

```bash
./scripts/destroy-env.sh --environment dev
```

---

## Principes de Sécurité Appliqués

1. Zero Trust Network : pas d'accès implicite, tout doit être explicitement autorisé
2. Principe du Moindre Privilège : permissions minimales nécessaires uniquement
3. Defense in Depth : plusieurs couches de sécurité (RBAC + réseau + identité)
4. Secrets Management : aucun secret dans le code, tout dans Key Vault
5. Identité Managée : pas de credentials stockés, authentification automatique

### Caractéristiques de Sécurité

- Aucune IP publique sur les VMs (accès via Azure Bastion uniquement)
- Private Endpoints pour tous les services PaaS (Key Vault, Storage)
- RBAC granulaire avec rôles spécifiques par service
- Managed Identity élimine tout besoin de stocker des credentials
- Soft Delete activé sur Key Vault (protection contre suppressions accidentelles)
- Network Security Groups sur tous les subnets
- Azure Bastion en mode Standard (pas d'accès direct SSH depuis Internet)

---

## Tests et Validation

Les scripts de test doivent être exécutés depuis la VM après connexion via Azure Bastion.

### Test Managed Identity

```bash
./tests/test-key-vault-access.sh

# Vérifie :
# - Token JWT obtenu automatiquement
# - Accès aux secrets Key Vault
# - Permissions RBAC correctes
```

### Test Private Endpoints

```bash
./tests/test-private-endpoint.sh

# Vérifie :
# - Résolution DNS vers IP privée (10.x.2.x)
# - Connectivité réseau via Private Link
# - Absence d'accès via IP publique
```

### Test RBAC

```bash
./tests/test-rbac.sh

# Vérifie :
# - Lecture autorisée (Key Vault Secrets User)
# - Écriture refusée (principe du moindre privilège)
# - Liste des rôles assignés
```

### Validation Sécurité Complète

```bash
# Depuis votre ordinateur local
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

### Taille de VM Non Disponible

Erreur : `SkuNotAvailable: The requested VM size 'Standard_B1s' is not available in location 'francecentral'`

Solution : utiliser les tailles D-series v6 (déjà configurées dans ce projet) :

- DEV : Standard_D2s_v6
- STAGING : Standard_D4s_v6
- PROD : Standard_D8s_v6

### Erreur 403 "Forbidden" lors de la Création de Secrets

Erreur : `Client address is not authorized and caller is not a trusted service`

Causes possibles :

1. Le Service Principal n'a pas les rôles nécessaires
2. Les sections `network_acls` ou `network_rules` ne sont pas commentées dans les modules

Solutions :

1. Vérifier les rôles du Service Principal (voir section Permissions RBAC)
2. Vérifier que `network_acls` et `network_rules` sont bien commentés dans les modules
3. Si le Key Vault existe déjà avec firewall activé : le supprimer depuis le portail Azure et redéployer

### Impossible de Voir les Secrets dans Azure Portal

Cause : votre compte utilisateur n'a pas les permissions RBAC nécessaires sur le Key Vault.

Solution : assigner le rôle "Key Vault Secrets Officer" à votre compte (voir section Permissions RBAC).

### La VM Ne Peut Pas Accéder au Key Vault

```bash
# 1. Vérifier que la Managed Identity est assignée
az vm show \
  --name vm-security-dev \
  --resource-group rg-security-dev \
  --query identity

# 2. Vérifier les permissions RBAC
az role assignment list \
  --assignee <principal-id> \
  --scope <keyvault-id> \
  --output table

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

- `README.md` : vue d'ensemble du projet (ce fichier)
- `QUICK-START.md` : création rapide de la structure du projet
- `SETUP.md` : guide détaillé pas-à-pas pour la configuration et le déploiement
- `docs/01_key-vault-intro.md` : introduction à Azure Key Vault
- `docs/02_managed-identities.md` : comprendre les Managed Identities
- `docs/03_private-endpoints.md` : fonctionnement des Private Endpoints
- `docs/04_rbac-avance.md` : RBAC avancé et bonnes pratiques
- `docs/05_exercice-pratique.md` : exercice pratique complet

### Ressources Externes

- [Azure Key Vault Best Practices](https://learn.microsoft.com/azure/key-vault/general/best-practices)
- [Managed Identities Overview](https://learn.microsoft.com/azure/active-directory/managed-identities-azure-resources/overview)
- [Private Link Documentation](https://learn.microsoft.com/azure/private-link/private-link-overview)
- [Azure RBAC Documentation](https://learn.microsoft.com/azure/role-based-access-control/overview)
- [Terraform Cloud Documentation](https://developer.hashicorp.com/terraform/cloud-docs)

---

## Maintenance

### Rotation des Secrets

```bash
./scripts/rotate-secret.sh \
  --vault-name kv-security-prod-xxxxx \
  --secret-name db-password
```

### Validation Mensuelle de la Sécurité

```bash
./scripts/validate-security.sh --environment prod
```

---

## Nettoyage

### Détruire un Environnement Spécifique

Via script :

```bash
./scripts/destroy-env.sh --environment dev
```

Via Terraform Cloud :

1. Workspace -> Settings -> Destruction and Deletion
2. Queue destroy plan
3. Confirmer la destruction

### Détruire Tous les Environnements

```bash
./scripts/destroy-all.sh
```

Ne jamais exécuter `terraform destroy` en local : tout passe par Terraform Cloud pour maintenir la cohérence du state.

---

## Nettoyage du Key Vault après Destruction

Même après destruction, le Key Vault reste en état "soft deleted" pendant 7 à 90 jours selon la configuration.

```bash
# Lister les Key Vaults soft-deleted
az keyvault list-deleted

# Purger définitivement (si purge protection désactivée)
az keyvault purge \
  --name kv-security-dev-xxxxx \
  --location francecentral
```

---

## Contribution

1. Fork le projet
2. Créer une branche feature : `git checkout -b feature/nouvelle-fonctionnalite`
3. Commit les changements : `git commit -m "feat: ajouter nouvelle fonctionnalite"`
4. Push vers la branche : `git push origin feature/nouvelle-fonctionnalite`
5. Créer une Pull Request

### Convention de Commits

- `feat:` nouvelle fonctionnalité
- `fix:` correction de bug
- `docs:` modification de documentation
- `refactor:` refactoring de code
- `test:` ajout ou modification de tests

---

## Prochaine Phase

- Phase 6 : Firewall et Réseau Avancé

---

Auteur : Palou
