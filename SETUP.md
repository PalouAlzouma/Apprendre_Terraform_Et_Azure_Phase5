# Guide de Configuration - Phase 5

Guide complet pas-à-pas pour configurer et déployer la Phase 5 avec toutes les leçons apprises.

---

## Table des Matières

1. [Prérequis](#prérequis)
2. [Configuration Azure](#configuration-azure)
3. [Permissions RBAC Critiques](#permissions-rbac-critiques)
4. [Configuration GitHub](#configuration-github)
5. [Configuration Terraform Cloud](#configuration-terraform-cloud)
6. [Personnalisation des Fichiers](#personnalisation-des-fichiers)
7. [Déploiement](#déploiement)
8. [Tests et Validation](#tests-et-validation)
9. [Accès aux Secrets](#accès-aux-secrets)
10. [Nettoyage](#nettoyage)
11. [Troubleshooting Approfondi](#troubleshooting-approfondi)

---

## Prérequis

### 1. Outils à Installer

```bash
# Azure CLI
curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash
az --version
# Version minimale requise : 2.50.0

# Git
sudo apt install git -y
git --version

# jq (pour parsing JSON dans les scripts)
sudo apt install jq -y
```

### 2. Comptes Nécessaires

- **Compte Azure** avec subscription active (essai gratuit suffisant pour débuter)
- **Compte GitHub** (gratuit)
- **Compte Terraform Cloud** (plan gratuit suffisant)

### 3. Connaissances Préalables Recommandées

- Terraform basics (Phase 1-4 de ce parcours d'apprentissage)
- Azure concepts de base (Resource Groups, VNets, VMs)
- Git et GitHub workflows
- Ligne de commande Linux/Bash

---

## Configuration Azure

### Étape 1 : Connexion et Vérification

```bash
# Connexion interactive à Azure
az login

# Vérifier la subscription active
az account show --output table

# Si plusieurs subscriptions, sélectionner celle à utiliser
az account list --output table
az account set --subscription "VOTRE_SUBSCRIPTION_ID"

# Vérifier les informations importantes
SUBSCRIPTION_ID=$(az account show --query id -o tsv)
TENANT_ID=$(az account show --query tenantId -o tsv)

echo "Subscription ID: $SUBSCRIPTION_ID"
echo "Tenant ID: $TENANT_ID"
```

### Étape 2 : Créer le Service Principal

Le Service Principal est l'identité que Terraform Cloud utilisera pour déployer les ressources.

```bash
# Nom du Service Principal
SP_NAME="sp-terraform-phase5"

# Créer le Service Principal avec rôle Contributor
az ad sp create-for-rbac \
  --name "$SP_NAME" \
  --role Contributor \
  --scopes "/subscriptions/$SUBSCRIPTION_ID"

# La sortie ressemble à :
# {
#   "appId": "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx",
#   "displayName": "sp-terraform-phase5",
#   "password": "xxxxxxxxxxxxxxxxxxxxxxxxxxxx",
#   "tenant": "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
# }

# IMPORTANT : Noter ces valeurs immédiatement :
# appId = ARM_CLIENT_ID
# password = ARM_CLIENT_SECRET
# tenant = ARM_TENANT_ID
```

**ATTENTION :** Le `password` (CLIENT_SECRET) ne sera affiché qu'une seule fois. Si vous le perdez, il faudra en générer un nouveau.

### Étape 3 : Générer les Clés SSH

Les clés SSH sont utilisées pour l'accès initial aux VMs (via Azure Bastion).

```bash
# Créer le répertoire .ssh si nécessaire
mkdir -p ~/.ssh
chmod 700 ~/.ssh

# Générer une paire de clés dédiée à ce projet
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa_phase5 -N "" -C "phase5-security"

# Afficher la clé publique
cat ~/.ssh/id_rsa_phase5.pub

# Copier cette clé publique, elle sera utilisée dans TFC
```

**Format attendu de la clé publique :**

```
ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQDxxxxxx... phase5-security
```

---

## Permissions RBAC Critiques

Cette section est CRITIQUE. Sans ces permissions, le déploiement échouera.

### Permissions du Service Principal

Le Service Principal nécessite 4 rôles distincts. Deux sont assignés manuellement, deux sont assignés automatiquement par Terraform.

#### Rôles à Assigner Manuellement

**1. Contributor (déjà assigné lors de la création)**

Ce rôle permet de créer/modifier/supprimer les ressources Azure.

```bash
# Vérifier si déjà assigné
az role assignment list \
  --assignee <APP_ID> \
  --scope "/subscriptions/$SUBSCRIPTION_ID" \
  --query "[?roleDefinitionName=='Contributor']"

# Si nécessaire, assigner manuellement
az role assignment create \
  --assignee <APP_ID> \
  --role "Contributor" \
  --scope "/subscriptions/$SUBSCRIPTION_ID"
```

**2. User Access Administrator (CRITIQUE)**

Ce rôle permet à Terraform de créer les role assignments RBAC pour la Managed Identity et les services.

```bash
# Récupérer l'APP_ID du Service Principal
APP_ID=$(az ad sp list --display-name "sp-terraform-phase5" --query "[0].appId" -o tsv)

# Assigner User Access Administrator
az role assignment create \
  --assignee $APP_ID \
  --role "User Access Administrator" \
  --scope "/subscriptions/$SUBSCRIPTION_ID"

# Vérifier l'assignation
az role assignment list \
  --assignee $APP_ID \
  --scope "/subscriptions/$SUBSCRIPTION_ID" \
  --output table
```

**Pourquoi User Access Administrator est nécessaire :**

Terraform doit créer ces role assignments :

- Managed Identity de la VM → Key Vault Secrets User
- Managed Identity de la VM → Storage Blob Data Reader
- Service Principal → Key Vault Administrator (dynamique)
- Service Principal → Storage Blob Data Contributor (dynamique)

Sans ce rôle, Terraform échouera avec : "AuthorizationFailed: does not have authorization to perform action 'Microsoft.Authorization/roleAssignments/write'"

#### Rôles Assignés Automatiquement par Terraform

Ces rôles sont assignés par le code Terraform et n'ont pas besoin d'action manuelle :

**3. Key Vault Administrator**

Assigné dans `modules/key-vault/main.tf` :

```terraform
resource "azurerm_role_assignment" "deployer_admin" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Administrator"
  principal_id         = data.azurerm_client_config.current.object_id
}
```

**4. Storage Blob Data Contributor**

Assigné implicitement lors de la création des containers Storage.

### Permissions de Votre Compte Utilisateur

Pour voir les secrets dans Azure Portal, votre compte utilisateur Azure nécessite un rôle RBAC.

**Option A : Key Vault Secrets Officer (recommandé)**

Permissions complètes sur les secrets (lecture, écriture, suppression).

```bash
# Récupérer votre Object ID
USER_OBJECT_ID=$(az ad signed-in-user show --query id -o tsv)

# Attendre que le Key Vault soit créé, puis :
KEYVAULT_ID=$(az keyvault show \
  --name kv-security-dev-xxxxx \
  --query id -o tsv)

# Assigner le rôle
az role assignment create \
  --assignee $USER_OBJECT_ID \
  --role "Key Vault Secrets Officer" \
  --scope $KEYVAULT_ID
```

**Option B : Key Vault Secrets User (lecture seule)**

Permissions de lecture uniquement.

```bash
az role assignment create \
  --assignee $USER_OBJECT_ID \
  --role "Key Vault Secrets User" \
  --scope $KEYVAULT_ID
```

**Via Azure Portal (alternative) :**

1. Aller dans le Key Vault → Access control (IAM)
2. Cliquer "Add" → "Add role assignment"
3. Role tab : Sélectionner "Key Vault Secrets Officer"
4. Members tab : Sélectionner votre compte utilisateur
5. Review + assign

**Note :** Ce rôle doit être assigné APRÈS la création du Key Vault. Pendant le premier déploiement, il est normal de ne pas voir les secrets.

### Résumé des Permissions

| Identité            | Rôle                           | Scope        | Assigné par | Pourquoi               |
| ------------------- | ------------------------------ | ------------ | ----------- | ---------------------- |
| Service Principal   | Contributor                    | Subscription | Création SP | Gérer ressources Azure |
| Service Principal   | User Access Administrator      | Subscription | Manuel      | Créer role assignments |
| Service Principal   | Key Vault Administrator        | Key Vault    | Terraform   | Créer secrets          |
| Service Principal   | Storage Blob Data Contributor  | Storage      | Terraform   | Créer containers       |
| Utilisateur Azure   | Key Vault Secrets Officer/User | Key Vault    | Manuel      | Voir secrets Portal    |
| Managed Identity VM | Key Vault Secrets User         | Key Vault    | Terraform   | VM lit secrets         |
| Managed Identity VM | Storage Blob Data Reader       | Storage      | Terraform   | VM lit blobs           |

---

## Configuration GitHub

### Étape 1 : Créer le Repository

1. Aller sur https://github.com
2. Cliquer sur "New repository"
3. Paramètres :
   - **Name** : `phase5-securite-partie1`
   - **Description** : "Infrastructure Azure sécurisée avec Key Vault, Managed Identity et Private Endpoints"
   - **Visibility** : Private (recommandé) ou Public
   - **Initialize** : NE PAS cocher "Add README" (le code en contient déjà un)
4. Cliquer "Create repository"

### Étape 2 : Pousser le Code Local

```bash
# Se placer dans le répertoire du projet
cd ~/phase5-securite-partie1

# Initialiser Git (si pas déjà fait)
git init

# Ajouter tous les fichiers
git add .

# Commit initial
git commit -m "initial commit: phase5 infrastructure with security best practices"

# Ajouter le remote GitHub (remplacer USERNAME)
git remote add origin https://github.com/VOTRE_USERNAME/phase5-securite-partie1.git

# Renommer la branche en main (si nécessaire)
git branch -M main

# Pousser le code
git push -u origin main
```

### Étape 3 : Vérifier le Push

1. Rafraîchir la page GitHub
2. Vérifier que tous les fichiers sont présents
3. Vérifier la structure :
   - modules/
   - environments/
   - scripts/
   - docs/
   - README.md
   - SETUP.md

---

## Configuration Terraform Cloud

### Étape 1 : Créer l'Organisation

1. Aller sur https://app.terraform.io
2. Créer un compte (gratuit) ou se connecter
3. Cliquer "Create an organization"
4. Nom : `palou-terraform` (ou un nom de votre choix)
5. Email : votre email
6. Créer l'organisation

### Étape 2 : Connecter GitHub

1. Dans Terraform Cloud, aller dans Settings (en haut à droite)
2. Cliquer "Version Control" → "Providers"
3. Cliquer "Add VCS Provider"
4. Sélectionner "GitHub" → "GitHub.com (Custom)"
5. Suivre le processus OAuth pour autoriser Terraform Cloud
6. Autoriser l'accès au repository `phase5-securite-partie1`

### Étape 3 : Créer les Workspaces

Créer 3 workspaces identiques avec des configurations différentes.

#### Workspace 1 : DEV

1. Cliquer "New" → "Workspace"
2. Choisir "Version control workflow"
3. Sélectionner "GitHub"
4. Rechercher et sélectionner `phase5-securite-partie1`
5. Paramètres du workspace :
   - **Workspace Name** : `phase5-security-dev`
   - **Description** : "Development environment for security infrastructure"
   - **Terraform Working Directory** : `environments/dev`
   - **VCS Branch** : `main`
6. Advanced options :
   - **Auto-apply** : Activé (pour DEV uniquement)
   - **Terraform Version** : Latest 1.x
7. Cliquer "Create workspace"

#### Workspace 2 : STAGING

Répéter le processus avec :

- **Workspace Name** : `phase5-security-staging`
- **Working Directory** : `environments/staging`
- **Auto-apply** : DÉSACTIVÉ (review manuel requis)

#### Workspace 3 : PROD

Répéter le processus avec :

- **Workspace Name** : `phase5-security-prod`
- **Working Directory** : `environments/prod`
- **Auto-apply** : DÉSACTIVÉ (review manuel requis)

### Étape 4 : Créer le Variable Set Partagé

Les credentials Azure seront partagés entre les 3 workspaces via un Variable Set.

1. Aller dans Settings (organisation) → Variable Sets
2. Cliquer "Create variable set"
3. Paramètres :
   - **Name** : `azure-credentials-phase5`
   - **Description** : "Azure credentials for Phase 5 infrastructure"
   - **Scope** : "Apply to specific workspaces"
   - Sélectionner les 3 workspaces créés

#### Ajouter les Variables d'Environnement

Cliquer "Add variable" pour chaque variable suivante :

| Variable Name       | Value                         | Type        | Sensitive |
| ------------------- | ----------------------------- | ----------- | --------- |
| ARM_SUBSCRIPTION_ID | Votre Subscription ID         | Environment | Oui       |
| ARM_TENANT_ID       | Votre Tenant ID               | Environment | Oui       |
| ARM_CLIENT_ID       | APP_ID du Service Principal   | Environment | Oui       |
| ARM_CLIENT_SECRET   | Password du Service Principal | Environment | Oui       |

**Où trouver ces valeurs :**

```bash
# Subscription ID et Tenant ID
az account show

# Client ID (APP_ID)
az ad sp list --display-name "sp-terraform-phase5" --query "[0].appId" -o tsv

# Client Secret : récupéré lors de la création du SP (étape précédente)
# Si perdu, créer un nouveau secret :
az ad sp credential reset --id <APP_ID>
```

5. Cliquer "Save variable set"

### Étape 5 : Configurer les Variables par Workspace

Chaque workspace a besoin de variables spécifiques.

#### Pour le Workspace DEV

1. Ouvrir le workspace `phase5-security-dev`
2. Aller dans "Variables"
3. Ajouter les Terraform Variables suivantes :

| Variable             | Value                               | Type      | HCL | Sensitive |
| -------------------- | ----------------------------------- | --------- | --- | --------- |
| ssh_public_key       | Contenu de ~/.ssh/id_rsa_phase5.pub | Terraform | Oui | Oui       |
| key_vault_name       | kv-security-dev-XXXXX               | Terraform | Non | Non       |
| storage_account_name | stsecuritydevXXXXX                  | Terraform | Non | Non       |

**Format pour ssh_public_key :**

Cocher "HCL" et entrer la clé entre guillemets :

```
"ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQDxxxxxx... phase5-security"
```

**Générer des noms uniques :**

```bash
# Générer un suffixe unique
SUFFIX=$(openssl rand -hex 3)
echo "Suffixe généré : $SUFFIX"

# Noms pour DEV
echo "Key Vault: kv-security-dev-$SUFFIX"
echo "Storage: stsecuritydev$SUFFIX"
```

Exemples :

- `kv-security-dev-a3f9d2`
- `stsecuritydeva3f9d2`

#### Pour STAGING et PROD

Répéter avec des suffixes différents :

**STAGING :**

- `kv-security-staging-b4e8c1`
- `stsecuritystagingb4e8c1`

**PROD :**

- `kv-security-prod-c9f2a5`
- `stsecurityprodc9f2a5`

---

## Personnalisation des Fichiers

Avant le premier déploiement, personnaliser les noms de ressources.

### Fichiers à Modifier

#### 1. environments/dev/terraform.tfvars

```bash
vim environments/dev/terraform.tfvars
```

Modifier les lignes suivantes :

```terraform
# MODIFIER avec votre suffixe unique
key_vault_name       = "kv-security-dev-a3f9d2"
storage_account_name = "stsecuritydeva3f9d2"

# Les autres valeurs peuvent rester par défaut
```

#### 2. environments/staging/terraform.tfvars

Même opération avec un suffixe différent.

#### 3. environments/prod/terraform.tfvars

Même opération avec un suffixe différent.

### Vérification Finale

```bash
# Vérifier que les noms sont uniques et valides
grep -r "key_vault_name" environments/*/terraform.tfvars
grep -r "storage_account_name" environments/*/terraform.tfvars

# Tous les noms doivent être différents
```

---

## Déploiement

### Important : Comprendre le Workflow VCS-Driven

Terraform Cloud fonctionne en mode "VCS-driven" :

1. Vous modifiez le code localement
2. Vous faites un `git push`
3. TFC détecte automatiquement le push
4. TFC exécute `terraform plan`
5. Si auto-apply : TFC applique automatiquement
6. Si pas auto-apply : Vous devez approuver manuellement dans l'interface TFC

### Déploiement de l'Environnement DEV

#### Option 1 : Via Script Automatisé

```bash
./scripts/deploy-dev.sh
```

Le script va :

1. Vérifier la configuration
2. Commit les changements
3. Pousser vers GitHub
4. TFC lance automatiquement le run

#### Option 2 : Manuellement

```bash
# 1. Vérifier l'état du code
git status

# 2. Ajouter les modifications
git add .

# 3. Commit avec un message descriptif
git commit -m "feat: deploy dev environment with security infrastructure"

# 4. Pousser vers GitHub (déclenche TFC)
git push origin main

# 5. Surveiller le déploiement
# Ouvrir https://app.terraform.io/app/palou-terraform/workspaces/phase5-security-dev/runs
```

### Suivre le Déploiement dans TFC

1. Aller sur le workspace DEV dans Terraform Cloud
2. Onglet "Runs"
3. Cliquer sur le run en cours
4. Suivre les étapes :
   - Pending
   - Plan (environ 2 minutes)
   - Cost Estimation
   - Policy Check
   - Apply (environ 10-15 minutes)
   - Completed

### Durées de Déploiement Attendues

| Phase                  | Durée         | Ressources Créées                |
| ---------------------- | ------------- | -------------------------------- |
| Terraform Plan         | 1-2 min       | Analyse du code                  |
| Infrastructure réseau  | 3-5 min       | VNet, Subnets, NSG               |
| Key Vault + Private EP | 2-3 min       | Key Vault, Private Endpoint, DNS |
| Storage + Private EP   | 2-3 min       | Storage, Private Endpoint, DNS   |
| VM + Managed Identity  | 3-5 min       | VM, Disks, Network Interface     |
| Azure Bastion          | 5-7 min       | Bastion, Public IP               |
| RBAC Propagation       | 1-2 min       | Role assignments                 |
| **TOTAL**              | **15-20 min** | Toutes les ressources            |

### Déploiement STAGING et PROD

Même processus que DEV, mais :

- STAGING et PROD n'ont PAS l'auto-apply activé
- Après le plan, vous devez cliquer "Confirm & Apply" dans TFC
- Toujours vérifier le plan avant d'appliquer

```bash
# STAGING
./scripts/deploy-staging.sh

# PROD (avec confirmation supplémentaire)
./scripts/deploy-prod.sh
```

---

## Tests et Validation

### Connexion à la VM via Azure Bastion

Azure Bastion est le SEUL moyen d'accéder aux VMs (pas d'IP publique pour SSH direct).

#### Via Azure Portal

1. Aller sur https://portal.azure.com
2. Rechercher "vm-security-dev"
3. Cliquer sur la VM
4. Bouton "Connect" en haut → Choisir "Bastion"
5. Paramètres de connexion :
   - **Username** : `azureuser`
   - **Authentication Type** : "SSH Private Key from Local File"
   - **Local File** : Sélectionner `~/.ssh/id_rsa_phase5`
6. Cliquer "Connect"

Une nouvelle fenêtre du navigateur s'ouvre avec un terminal SSH.

#### Via Azure CLI (alternative)

```bash
# Tunnel SSH via Bastion
az network bastion ssh \
  --name bastion-security-dev \
  --resource-group rg-security-dev \
  --target-resource-id /subscriptions/.../vm-security-dev \
  --auth-type ssh-key \
  --username azureuser \
  --ssh-key ~/.ssh/id_rsa_phase5
```

### Tests Depuis la VM

Une fois connecté à la VM via Bastion, exécuter ces tests dans l'ordre.

#### Test 1 : Vérifier la Managed Identity

```bash
# Vérifier que le service de metadata est accessible
curl -H "Metadata: true" \
  "http://169.254.169.254/metadata/instance?api-version=2021-02-01" | jq

# Obtenir un token d'accès pour Azure Key Vault
curl -H "Metadata: true" \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://vault.azure.net" | jq

# Vérifier que l'identité est configurée
az login --identity

# Afficher les informations d'identité
az account show
```

**Résultat attendu :** Token JWT obtenu, connexion réussie.

#### Test 2 : Tester l'Accès Key Vault

```bash
# Lister les secrets (nécessite Key Vault Secrets User)
az keyvault secret list \
  --vault-name kv-security-dev-xxxxx \
  --query "[].name" \
  --output table

# Résultat attendu :
# Result
# ----------
# api-key
# db-password

# Récupérer un secret
az keyvault secret show \
  --vault-name kv-security-dev-xxxxx \
  --name db-password \
  --query value -o tsv

# Résultat attendu : Affiche le mot de passe généré aléatoirement
```

#### Test 3 : Vérifier Private Endpoint (DNS)

```bash
# Résoudre le nom DNS du Key Vault
nslookup kv-security-dev-xxxxx.vault.azure.net

# Résultat attendu :
# Server:    127.0.0.53
# Address:   127.0.0.53#53
#
# Non-authoritative answer:
# Name:   kv-security-dev-xxxxx.vault.azure.net
# Address: 10.0.2.4        <--- IP PRIVÉE, pas publique

# Résoudre le Storage Account
nslookup stsecuritydevxxxxx.blob.core.windows.net

# Résultat attendu : IP 10.0.2.5
```

**Important :** Si la résolution DNS retourne une IP publique (203.x.x.x), le Private Endpoint ne fonctionne pas correctement.

#### Test 4 : Tester l'Accès Storage

```bash
# Créer un fichier de test
echo "Test depuis VM $(date)" > /tmp/test-storage.txt

# Upload vers le container logs
az storage blob upload \
  --account-name stsecuritydevxxxxx \
  --container-name logs \
  --name test-$(date +%Y%m%d-%H%M%S).txt \
  --file /tmp/test-storage.txt \
  --auth-mode login

# Lister les blobs
az storage blob list \
  --account-name stsecuritydevxxxxx \
  --container-name logs \
  --auth-mode login \
  --output table

# Télécharger un blob
az storage blob download \
  --account-name stsecuritydevxxxxx \
  --container-name logs \
  --name test-20260206-143022.txt \
  --file /tmp/downloaded.txt \
  --auth-mode login

# Vérifier le contenu
cat /tmp/downloaded.txt
```

#### Test 5 : Vérifier RBAC (Principe du Moindre Privilège)

```bash
# Tenter de créer un secret (DOIT ÉCHOUER)
az keyvault secret set \
  --vault-name kv-security-dev-xxxxx \
  --name test-secret \
  --value "test"

# Résultat attendu :
# ERROR: (Forbidden) The user, group or application 'appid=...;oid=...'
# does not have secrets set permission on key vault...

# Tenter de supprimer un secret (DOIT ÉCHOUER)
az keyvault secret delete \
  --vault-name kv-security-dev-xxxxx \
  --name db-password

# Résultat attendu : Erreur Forbidden

# Lister les rôles assignés à la Managed Identity
PRINCIPAL_ID=$(az vm identity show \
  --name vm-security-dev \
  --resource-group rg-security-dev \
  --query principalId -o tsv)

az role assignment list \
  --assignee $PRINCIPAL_ID \
  --output table

# Résultat attendu :
# Role                         Scope
# ---------------------------  ----------------------------------------
# Key Vault Secrets User       /subscriptions/.../kv-security-dev-xxxxx
# Storage Blob Data Reader     /subscriptions/.../stsecuritydevxxxxx
```

**Ces échecs sont NORMAUX et ATTENDUS** - ils prouvent que le principe du moindre privilège fonctionne.

### Scripts de Test Automatisés

Copier les scripts de test sur la VM et les exécuter.

```bash
# Depuis votre machine locale, copier les scripts
# (nécessite que la VM soit accessible via Bastion)

# OU créer les scripts directement sur la VM
vim test-key-vault.sh
# Copier le contenu du script depuis tests/test-key-vault-access.sh

chmod +x test-key-vault.sh
./test-key-vault.sh
```

### Validation Complète depuis Votre Machine Locale

```bash
# Vérifier que toutes les ressources sont créées
az resource list \
  --resource-group rg-security-dev \
  --output table

# Vérifier les Private Endpoints
az network private-endpoint list \
  --resource-group rg-security-dev \
  --output table

# Vérifier les Private DNS Zones
az network private-dns zone list \
  --resource-group rg-security-dev \
  --output table

# Vérifier les RBAC
az role assignment list \
  --resource-group rg-security-dev \
  --output table

# Script de validation automatique
./scripts/validate-security.sh --environment dev
```

---

## Accès aux Secrets

### Pourquoi Je Ne Vois Pas les Secrets dans Azure Portal

Par défaut, après le déploiement, vous ne verrez PAS les secrets dans Azure Portal. C'est normal et attendu.

**Raison :** Azure Key Vault utilise RBAC (Role-Based Access Control). Seuls les utilisateurs et services avec un rôle assigné peuvent voir les secrets.

**Qui a accès initialement :**

1. Service Principal Terraform (Key Vault Administrator)
2. Managed Identity de la VM (Key Vault Secrets User)
3. PAS votre compte utilisateur

### Comment Accéder aux Secrets

#### Option 1 : Assigner un Rôle via Azure Portal

1. Aller dans le Key Vault → Access control (IAM)
2. Cliquer "Add" → "Add role assignment"
3. Role tab :
   - Rechercher "Key Vault Secrets Officer" (recommandé)
   - OU "Key Vault Secrets User" (lecture seule)
4. Members tab :
   - Cliquer "Select members"
   - Rechercher votre nom/email
   - Sélectionner votre compte
5. Review + assign

Attendre 1-2 minutes pour propagation, puis rafraîchir la page Secrets.

#### Option 2 : Assigner un Rôle via Azure CLI

```bash
# Récupérer votre Object ID
USER_OBJECT_ID=$(az ad signed-in-user show --query id -o tsv)

# Récupérer l'ID du Key Vault
KEYVAULT_ID=$(az keyvault show \
  --name kv-security-dev-xxxxx \
  --query id -o tsv)

# Assigner Key Vault Secrets Officer
az role assignment create \
  --assignee $USER_OBJECT_ID \
  --role "Key Vault Secrets Officer" \
  --scope $KEYVAULT_ID

# Vérifier l'assignation
az role assignment list \
  --assignee $USER_OBJECT_ID \
  --scope $KEYVAULT_ID \
  --output table
```

#### Option 3 : Consulter les Secrets via Azure CLI

Sans assigner de rôle dans le Portal, vous pouvez voir les secrets via CLI :

```bash
# Lister les secrets
az keyvault secret list \
  --vault-name kv-security-dev-xxxxx \
  --query "[].name" \
  --output table

# Afficher un secret
az keyvault secret show \
  --vault-name kv-security-dev-xxxxx \
  --name db-password \
  --query value -o tsv
```

**Note :** Cette méthode nécessite aussi les permissions RBAC. Si vous obtenez une erreur "Forbidden", assignez le rôle via Option 1 ou 2.

---

## Nettoyage

### Détruire l'Environnement DEV

#### Via Script

```bash
./scripts/destroy-env.sh --environment dev
```

#### Via Terraform Cloud

1. Aller dans le workspace `phase5-security-dev`
2. Settings → Destruction and Deletion
3. Cliquer "Queue destroy plan"
4. TFC va créer un plan de destruction
5. Vérifier le plan (quelles ressources seront supprimées)
6. Taper "phase5-security-dev" pour confirmer
7. Cliquer "Confirm & Apply"

**Durée :** 8-12 minutes

#### Vérification de la Destruction

```bash
# Vérifier qu'il ne reste aucune ressource
az resource list \
  --resource-group rg-security-dev \
  --output table

# Si le Resource Group existe encore mais est vide
az group delete \
  --name rg-security-dev \
  --yes --no-wait
```

### Détruire Tous les Environnements

```bash
./scripts/destroy-all.sh
```

Ou manuellement pour chaque workspace dans TFC.

### Purger le Key Vault (si nécessaire)

Même après destruction, le Key Vault reste en "soft deleted" pendant 7-90 jours (selon configuration).

```bash
# Lister les Key Vaults soft-deleted
az keyvault list-deleted

# Purger définitivement (si purge protection désactivée)
az keyvault purge \
  --name kv-security-dev-xxxxx \
  --location francecentral

# Si purge protection activée, attendre la fin de la rétention
```

---

## Troubleshooting Approfondi

### Problème 1 : Erreur "SkuNotAvailable" pour la VM

**Erreur complète :**

```
Error: creating Linux Virtual Machine: SkuNotAvailable:
The requested VM size 'Standard_B1s' is currently not available
in location 'francecentral'
```

**Cause :**
Les tailles de VM de série B (B1s, B2s, B2ms) ne sont pas toujours disponibles dans la région francecentral en raison de contraintes de capacité Azure.

**Solution :**
Utiliser les tailles de série D v6 à la place.

**Modifications à faire :**

Dans `environments/dev/variables.tf` :

```terraform
variable "vm_size" {
  description = "Taille de la VM"
  type        = string
  default     = "Standard_D2s_v6"  # Au lieu de Standard_B1s
}
```

Dans `environments/staging/variables.tf` :

```terraform
variable "vm_size" {
  description = "Taille de la VM"
  type        = string
  default     = "Standard_D4s_v6"  # Au lieu de Standard_B2s
}
```

Dans `environments/prod/variables.tf` :

```terraform
variable "vm_size" {
  description = "Taille de la VM"
  type        = string
  default     = "Standard_D8s_v6"  # Au lieu de Standard_B2ms
}
```

**Vérifier les tailles disponibles :**

```bash
az vm list-skus \
  --location francecentral \
  --resource-type virtualMachines \
  --query "[?starts_with(name, 'Standard_D')].{Name:name, Available:to_string(restrictions)}" \
  --output table
```

### Problème 2 : Erreur 403 "ForbiddenByFirewall"

**Erreur complète :**

```
Error: checking for presence of existing Secret "db-password":
StatusCode=403 Code="Forbidden"
Message="Client address is not authorized and caller is not a trusted service.
Client address: 3.222.113.7
InnerError={"code":"ForbiddenByFirewall"}
```

**Cause :**
Le Key Vault a un firewall activé qui bloque les IPs de Terraform Cloud.

**Solution 1 : Vérifier que network_acls est commenté**

Dans `modules/key-vault/main.tf`, cette section DOIT être commentée :

```terraform
# ========================================
# FIREWALL / NETWORK RULES
# ========================================
# ⚠️ SECTION COMMENTÉE - IMPORTANT À COMPRENDRE
#
# Cette section est volontairement commentée pour éviter les erreurs 403
# lors du déploiement depuis Terraform Cloud.
#
# dynamic "network_acls" {
#   for_each = var.public_network_access_enabled ? [1] : []
#   content {
#     default_action = "Deny"
#     bypass         = "AzureServices"
#     ip_rules       = var.allowed_ip_ranges
#   }
# }
```

**Solution 2 : Désactiver le firewall manuellement**

Si le Key Vault existe déjà avec firewall activé :

1. Azure Portal → Key Vault
2. Networking
3. Changer vers "Allow public access from all networks"
4. Save
5. Relancer le run TFC

**Solution 3 : Détruire et recréer**

```bash
# Via Terraform
terraform destroy -target=module.key_vault

# Puis redéployer
git push origin main
```

### Problème 3 : AuthorizationFailed lors des Role Assignments

**Erreur complète :**

```
Error: Authorization failed: The client 'xxx' with object id 'xxx'
does not have authorization to perform action
'Microsoft.Authorization/roleAssignments/write'
over scope '/subscriptions/xxx/resourceGroups/xxx'
```

**Cause :**
Le Service Principal n'a pas le rôle "User Access Administrator".

**Solution :**

```bash
# Récupérer l'APP_ID
APP_ID=$(az ad sp list --display-name "sp-terraform-phase5" --query "[0].appId" -o tsv)
SUBSCRIPTION_ID=$(az account show --query id -o tsv)

# Assigner User Access Administrator
az role assignment create \
  --assignee $APP_ID \
  --role "User Access Administrator" \
  --scope "/subscriptions/$SUBSCRIPTION_ID"

# Vérifier
az role assignment list \
  --assignee $APP_ID \
  --scope "/subscriptions/$SUBSCRIPTION_ID" \
  --output table

# Relancer le déploiement
git push origin main
```

### Problème 4 : La VM Ne Peut Pas Accéder au Key Vault

**Symptôme :**
Depuis la VM, `az keyvault secret show` retourne "Forbidden".

**Vérifications :**

```bash
# 1. Vérifier que la Managed Identity est assignée
az vm identity show \
  --name vm-security-dev \
  --resource-group rg-security-dev

# Résultat attendu : type = "SystemAssigned", principalId présent

# 2. Vérifier les permissions RBAC
PRINCIPAL_ID=$(az vm identity show \
  --name vm-security-dev \
  --resource-group rg-security-dev \
  --query principalId -o tsv)

az role assignment list \
  --assignee $PRINCIPAL_ID \
  --all \
  --output table

# Résultat attendu : Role "Key Vault Secrets User" présent

# 3. Depuis la VM, vérifier la résolution DNS
nslookup kv-security-dev-xxxxx.vault.azure.net

# Résultat attendu : IP 10.0.2.x (pas publique)
```

**Solution si RBAC manquant :**

Vérifier dans `environments/dev/main.tf` que cette section existe :

```terraform
resource "azurerm_role_assignment" "vm_keyvault_secrets_user" {
  scope                = module.key_vault.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = module.managed_identity.principal_id

  depends_on = [
    module.key_vault,
    module.managed_identity
  ]
}
```

### Problème 5 : DNS Ne Résout Pas en IP Privée

**Symptôme :**
`nslookup kv-security-dev-xxxxx.vault.azure.net` retourne une IP publique (203.x.x.x) au lieu de 10.0.2.4.

**Cause :**
Private DNS Zone n'est pas correctement liée au VNet.

**Vérifications :**

```bash
# 1. Vérifier que la Private DNS Zone existe
az network private-dns zone list \
  --resource-group rg-security-dev \
  --output table

# Résultat attendu : privatelink.vaultcore.azure.net

# 2. Vérifier le lien avec le VNet
az network private-dns link vnet list \
  --resource-group rg-security-dev \
  --zone-name privatelink.vaultcore.azure.net \
  --output table

# Résultat attendu : Link avec vnet-security-dev

# 3. Vérifier l'enregistrement DNS A
az network private-dns record-set a list \
  --resource-group rg-security-dev \
  --zone-name privatelink.vaultcore.azure.net \
  --output table

# Résultat attendu : Enregistrement pour kv-security-dev-xxxxx pointant vers 10.0.2.4
```

**Solution :**
Si le lien VNet manque, le module Private Endpoint a peut-être échoué. Détruire et recréer :

```bash
terraform destroy -target=module.private_endpoint_keyvault
git push origin main
```

### Problème 6 : Terraform Cloud Ne Détecte Pas les Changements

**Symptôme :**
Après un `git push`, aucun run ne démarre dans TFC.

**Causes possibles :**

1. **Webhook GitHub désactivé**
   - GitHub → Repository → Settings → Webhooks
   - Vérifier qu'un webhook vers Terraform Cloud est actif
   - Cliquer sur le webhook → Recent Deliveries
   - Vérifier qu'il n'y a pas d'erreurs

2. **Working Directory incorrect**
   - TFC Workspace → Settings → Version Control
   - Vérifier que "Terraform Working Directory" = `environments/dev`

3. **Branche incorrecte**
   - Vérifier que vous pushez sur la branche configurée (généralement `main`)
   - TFC Workspace → Settings → Version Control → VCS Branch

**Solution :**

```bash
# Forcer un nouveau run manuellement
# Dans TFC : Workspace → Actions → Start new run

# Ou repousser le dernier commit
git commit --amend --no-edit
git push -f origin main
```

---

## Checklist Complète de Configuration

Utilisez cette checklist pour vérifier que tout est correctement configuré.

### Configuration Azure

- [ ] Azure CLI installé et à jour (>= 2.50.0)
- [ ] Connecté à Azure (`az login`)
- [ ] Subscription correcte sélectionnée
- [ ] Service Principal créé
- [ ] Rôle Contributor assigné au SP
- [ ] Rôle User Access Administrator assigné au SP
- [ ] Clés SSH générées
- [ ] Clé publique SSH copiée

### Configuration GitHub

- [ ] Repository créé sur GitHub
- [ ] Code local initialisé avec Git
- [ ] Remote GitHub ajouté
- [ ] Code poussé sur GitHub
- [ ] Noms de ressources personnalisés (suffixes uniques)

### Configuration Terraform Cloud

- [ ] Compte TFC créé
- [ ] Organisation créée
- [ ] GitHub connecté à TFC
- [ ] Workspace DEV créé
- [ ] Workspace STAGING créé
- [ ] Workspace PROD créé
- [ ] Variable Set Azure créé
- [ ] 4 variables d'environnement ARM\_\* ajoutées
- [ ] Variable ssh_public_key ajoutée à chaque workspace
- [ ] Variables key_vault_name et storage_account_name uniques

### Déploiement

- [ ] Premier push vers GitHub effectué
- [ ] Run TFC démarré automatiquement
- [ ] Plan TFC réussi (pas d'erreurs)
- [ ] Apply TFC réussi (toutes ressources créées)
- [ ] Durée totale < 25 minutes

### Tests

- [ ] Connexion à la VM via Bastion réussie
- [ ] Managed Identity fonctionne (`az login --identity`)
- [ ] Secrets Key Vault accessibles depuis la VM
- [ ] DNS résout en IP privée (10.0.2.x)
- [ ] Upload vers Storage fonctionne
- [ ] Tests RBAC confirment le moindre privilège (write refusé)
- [ ] Scripts de test automatisés passent

### Accès Portal

- [ ] Rôle Key Vault Secrets Officer assigné à votre compte
- [ ] Secrets visibles dans Azure Portal
- [ ] 2 secrets présents : db-password et api-key

### Documentation

- [ ] README.md lu et compris
- [ ] SETUP.md suivi étape par étape
- [ ] docs/ consultés pour approfondir

---

## Support et Ressources

### En Cas de Problème

1. Consulter la section Troubleshooting de ce guide
2. Vérifier les logs dans Terraform Cloud
3. Consulter les logs d'activité Azure Portal
4. Vérifier les issues GitHub du repository

### Ressources Officielles

- [Azure Key Vault Documentation](https://learn.microsoft.com/azure/key-vault/)
- [Managed Identities Documentation](https://learn.microsoft.com/azure/active-directory/managed-identities-azure-resources/)
- [Private Link Documentation](https://learn.microsoft.com/azure/private-link/)
- [Azure RBAC Documentation](https://learn.microsoft.com/azure/role-based-access-control/)
- [Terraform Cloud Documentation](https://developer.hashicorp.com/terraform/cloud-docs)

---

## Prochaines Étapes

Après avoir réussi le déploiement de DEV :

1. Tester tous les cas d'usage depuis la VM
2. Déployer STAGING (optionnel pour l'apprentissage)
3. Consulter les documents dans `docs/` pour approfondir
4. Réaliser l'exercice pratique dans `docs/05_exercice-pratique.md`
5. Détruire l'infrastructure pour éviter les coûts
6. Passer à la Phase 6 : Sécurité Partie 2

---

Auteur : Palou
Date : Février 2026
Version : 1.1 (mise à jour après déploiement)
