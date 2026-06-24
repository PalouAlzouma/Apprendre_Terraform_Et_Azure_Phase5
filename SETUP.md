# Guide de Configuration : Phase 5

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

- Compte Azure avec subscription active (essai gratuit suffisant pour débuter)
- Compte GitHub (gratuit)
- Compte Terraform Cloud (plan gratuit suffisant)

### 3. Connaissances Préalables Recommandées

- Terraform basics (Phases 1 à 4 de ce parcours d'apprentissage)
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
az account set --subscription "<votre-subscription-id>"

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

# Noter ces valeurs immédiatement :
# appId    = ARM_CLIENT_ID
# password = ARM_CLIENT_SECRET
# tenant   = ARM_TENANT_ID
```

Le `password` (CLIENT_SECRET) ne sera affiché qu'une seule fois. Si vous le perdez, il faudra en générer un nouveau.

### Étape 3 : Générer les Clés SSH

Les clés SSH sont utilisées pour l'accès initial aux VMs via Azure Bastion.

```bash
# Créer le répertoire .ssh si nécessaire
mkdir -p ~/.ssh
chmod 700 ~/.ssh

# Générer une paire de clés dédiée à ce projet
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa_azure -N "" -C "phase5-security"

# Afficher la clé publique
cat ~/.ssh/id_rsa_azure.pub

# Copier cette clé publique, elle sera utilisée dans TFC
```

Format attendu de la clé publique :

```
ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQDxxxxxx... phase5-security
```

---

## Permissions RBAC Critiques

Cette section est critique. Sans ces permissions, le déploiement échouera.

### Permissions du Service Principal

Le Service Principal nécessite 4 rôles distincts. Deux sont assignés manuellement, deux sont assignés automatiquement par Terraform.

#### Rôles à Assigner Manuellement

**1. Contributor (déjà assigné lors de la création)**

Ce rôle permet de créer, modifier et supprimer les ressources Azure.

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

**2. User Access Administrator (critique)**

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

Pourquoi User Access Administrator est nécessaire : Terraform doit créer ces role assignments :

- Managed Identity de la VM -> Key Vault Secrets User
- Managed Identity de la VM -> Storage Blob Data Reader
- Service Principal -> Key Vault Administrator (dynamique)
- Service Principal -> Storage Blob Data Contributor (dynamique)

Sans ce rôle, Terraform échouera avec : `AuthorizationFailed: does not have authorization to perform action 'Microsoft.Authorization/roleAssignments/write'`

#### Rôles Assignés Automatiquement par Terraform

Ces rôles sont assignés par le code Terraform et n'ont pas besoin d'action manuelle.

**3. Key Vault Administrator**

Assigné dans `modules/key-vault/main.tf` :

```hcl
resource "azurerm_role_assignment" "deployer_admin" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Administrator"
  principal_id         = data.azurerm_client_config.current.object_id
}
```

**4. Storage Blob Data Contributor**

Assigné lors de la création des containers Storage.

### Permissions de Votre Compte Utilisateur

Pour voir les secrets dans Azure Portal, votre compte utilisateur Azure nécessite un rôle RBAC.

Option A : Key Vault Secrets Officer (recommandé) : permissions complètes sur les secrets (lecture, écriture, suppression).

```bash
# Récupérer votre Object ID
USER_OBJECT_ID=$(az ad signed-in-user show --query id -o tsv)

# Après la création du Key Vault, récupérer son ID
KEYVAULT_ID=$(az keyvault show \
  --name kv-security-dev-xxxxx \
  --query id -o tsv)

# Assigner le rôle
az role assignment create \
  --assignee $USER_OBJECT_ID \
  --role "Key Vault Secrets Officer" \
  --scope $KEYVAULT_ID
```

Option B : Key Vault Secrets User (lecture seule).

```bash
az role assignment create \
  --assignee $USER_OBJECT_ID \
  --role "Key Vault Secrets User" \
  --scope $KEYVAULT_ID
```

Via Azure Portal :

1. Aller dans le Key Vault -> Access control (IAM)
2. Cliquer "Add" -> "Add role assignment"
3. Role tab : sélectionner "Key Vault Secrets Officer"
4. Members tab : sélectionner votre compte utilisateur
5. Review + assign

Note : ce rôle doit être assigné après la création du Key Vault. Pendant le premier déploiement, il est normal de ne pas voir les secrets.

### Résumé des Permissions

| Identité            | Rôle                          | Scope        | Assigné par | Pourquoi               |
| ------------------- | ----------------------------- | ------------ | ----------- | ---------------------- |
| Service Principal   | Contributor                   | Subscription | Création SP | Gérer ressources Azure |
| Service Principal   | User Access Administrator     | Subscription | Manuel      | Créer role assignments |
| Service Principal   | Key Vault Administrator       | Key Vault    | Terraform   | Créer secrets          |
| Service Principal   | Storage Blob Data Contributor | Storage      | Terraform   | Créer containers       |
| Utilisateur Azure   | Key Vault Secrets Officer     | Key Vault    | Manuel      | Voir secrets Portal    |
| Managed Identity VM | Key Vault Secrets User        | Key Vault    | Terraform   | VM lit secrets         |
| Managed Identity VM | Storage Blob Data Reader      | Storage      | Terraform   | VM lit blobs           |

---

## Configuration GitHub

### Étape 1 : Créer le Repository

1. Aller sur https://github.com
2. Cliquer sur "New repository"
3. Paramètres :
   - Name : `Apprendre_Terraform_Et_Azure_Phase5`
   - Description : "Infrastructure Azure sécurisée avec Key Vault, Managed Identity et Private Endpoints"
   - Visibility : Public
   - Ne pas cocher "Add README" (le code en contient déjà un)
4. Cliquer "Create repository"

### Étape 2 : Pousser le Code Local

```bash
# Se placer dans le répertoire du projet
cd ~/phase5-securite-partie1

# Initialiser Git si nécessaire
git init

# Ajouter tous les fichiers
git add .

# Commit initial
git commit -m "initial commit: phase5 infrastructure with security best practices"

# Ajouter le remote GitHub
git remote add origin https://github.com/VOTRE_USERNAME/Apprendre_Terraform_Et_Azure_Phase5.git

# Renommer la branche en main si nécessaire
git branch -M main

# Pousser le code
git push -u origin main
```

### Étape 3 : Vérifier le Push

1. Rafraîchir la page GitHub
2. Vérifier que tous les fichiers sont présents
3. Vérifier la structure : `modules/`, `environments/`, `scripts/`, `docs/`, `README.md`, `SETUP.md`

---

## Configuration Terraform Cloud

### Étape 1 : Créer l'Organisation

1. Aller sur https://app.terraform.io
2. Créer un compte (gratuit) ou se connecter
3. Cliquer "Create an organization"
4. Nom : choisir un nom pour votre organisation
5. Créer l'organisation

### Étape 2 : Connecter GitHub

1. Dans Terraform Cloud, aller dans Settings (en haut à droite)
2. Cliquer "Version Control" -> "Providers"
3. Cliquer "Add VCS Provider"
4. Sélectionner "GitHub" -> "GitHub.com"
5. Suivre le processus OAuth pour autoriser Terraform Cloud
6. Autoriser l'accès au repository `Apprendre_Terraform_Et_Azure_Phase5`

### Étape 3 : Créer les Workspaces

Créer 3 workspaces avec des configurations différentes.

#### Workspace 1 : DEV

1. Cliquer "New" -> "Workspace"
2. Choisir "Version control workflow"
3. Sélectionner "GitHub"
4. Rechercher et sélectionner `Apprendre_Terraform_Et_Azure_Phase5`
5. Paramètres du workspace :
   - Workspace Name : `phase5-dev`
   - Description : "Development environment for security infrastructure"
   - Terraform Working Directory : `environments/dev`
   - VCS Branch : `main`
6. Advanced options :
   - Auto-apply : activé (pour DEV uniquement)
   - Terraform Version : Latest 1.x
7. Cliquer "Create workspace"

#### Workspace 2 : STAGING

Répéter le processus avec :

- Workspace Name : `phase5-staging`
- Working Directory : `environments/staging`
- Auto-apply : désactivé (review manuel requis)

#### Workspace 3 : PROD

Répéter le processus avec :

- Workspace Name : `phase5-prod`
- Working Directory : `environments/prod`
- Auto-apply : désactivé (review manuel requis)

### Étape 4 : Créer le Variable Set Partagé

Les credentials Azure seront partagés entre les 3 workspaces via un Variable Set.

1. Aller dans Settings (organisation) -> Variable Sets
2. Cliquer "Create variable set"
3. Paramètres :
   - Name : `azure-credentials-phase5`
   - Description : "Azure credentials for Phase 5 infrastructure"
   - Scope : "Apply to specific workspaces"
   - Sélectionner les 3 workspaces créés

Ajouter les variables d'environnement suivantes (toutes sensibles) :

| Variable Name       | Value                         | Type        | Sensitive |
| ------------------- | ----------------------------- | ----------- | --------- |
| ARM_SUBSCRIPTION_ID | Votre Subscription ID         | Environment | Oui       |
| ARM_TENANT_ID       | Votre Tenant ID               | Environment | Oui       |
| ARM_CLIENT_ID       | APP_ID du Service Principal   | Environment | Oui       |
| ARM_CLIENT_SECRET   | Password du Service Principal | Environment | Oui       |

Où trouver ces valeurs :

```bash
# Subscription ID et Tenant ID
az account show

# Client ID (APP_ID)
az ad sp list --display-name "sp-terraform-phase5" --query "[0].appId" -o tsv

# Client Secret : récupéré lors de la création du SP
# Si perdu, créer un nouveau secret :
az ad sp credential reset --id <APP_ID>
```

Cliquer "Save variable set".

### Étape 5 : Configurer les Variables par Workspace

Chaque workspace a besoin de variables spécifiques.

#### Pour le Workspace DEV

Ouvrir le workspace `phase5-dev` -> "Variables" -> ajouter les Terraform Variables suivantes :

| Variable             | Value                              | HCL | Sensitive |
| -------------------- | ---------------------------------- | --- | --------- |
| ssh_public_key       | Contenu de ~/.ssh/id_rsa_azure.pub | Oui | Oui       |
| key_vault_name       | kv-security-dev-XXXXX              | Non | Non       |
| storage_account_name | stsecuritydevXXXXX                 | Non | Non       |

Pour `ssh_public_key`, cocher "HCL" et entrer la clé entre guillemets :

```
"ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQDxxxxxx... phase5-security"
```

Pour générer des noms uniques :

```bash
SUFFIX=$(openssl rand -hex 3)
echo "Key Vault DEV    : kv-security-dev-$SUFFIX"
echo "Storage DEV      : stsecuritydev$SUFFIX"
```

#### Pour STAGING et PROD

Répéter avec des suffixes différents pour chaque environnement.

---

## Personnalisation des Fichiers

Avant le premier déploiement, personnaliser les noms de ressources dans les fichiers `terraform.tfvars` de chaque environnement.

```bash
# Vérifier que les noms sont uniques entre environnements
grep -r "key_vault_name" environments/*/terraform.tfvars
grep -r "storage_account_name" environments/*/terraform.tfvars
```

---

## Déploiement

### Workflow VCS-Driven

Terraform Cloud fonctionne en mode VCS-driven :

1. Vous modifiez le code localement
2. Vous faites un `git push`
3. TFC détecte automatiquement le push
4. TFC exécute `terraform plan`
5. Si auto-apply activé : TFC applique automatiquement (DEV)
6. Si pas auto-apply : vous approuvez manuellement dans l'interface TFC (STAGING, PROD)

### Déploiement de l'Environnement DEV

Via script automatisé :

```bash
./scripts/deploy-dev.sh
```

Ou manuellement :

```bash
git add .
git commit -m "feat: deploy dev environment with security infrastructure"
git push origin main
# Le push déclenche automatiquement le run dans TFC
```

Surveiller le déploiement dans TFC : organisation -> workspace `phase5-dev` -> onglet "Runs".

### Durées de Déploiement Attendues

| Phase                  | Durée     | Ressources                       |
| ---------------------- | --------- | -------------------------------- |
| Terraform Plan         | 1-2 min   | Analyse du code                  |
| Infrastructure réseau  | 3-5 min   | VNet, Subnets, NSG               |
| Key Vault + Private EP | 2-3 min   | Key Vault, Private Endpoint, DNS |
| Storage + Private EP   | 2-3 min   | Storage, Private Endpoint, DNS   |
| VM + Managed Identity  | 3-5 min   | VM, Disks, Network Interface     |
| Azure Bastion          | 5-7 min   | Bastion, Public IP               |
| RBAC Propagation       | 1-2 min   | Role assignments                 |
| Total                  | 15-20 min | Toutes les ressources            |

### Déploiement STAGING et PROD

Même processus que DEV. STAGING et PROD n'ont pas l'auto-apply activé : après le plan, cliquer "Confirm & Apply" dans TFC.

```bash
./scripts/deploy-staging.sh
./scripts/deploy-prod.sh
```

---

## Tests et Validation

### Connexion à la VM via Azure Bastion

Azure Bastion est le seul moyen d'accéder aux VMs (pas d'IP publique pour SSH direct).

Via Azure Portal :

1. Aller sur https://portal.azure.com
2. Rechercher "vm-security-dev"
3. Cliquer sur la VM -> bouton "Connect" -> "Bastion"
4. Paramètres de connexion :
   - Username : `azureuser`
   - Authentication Type : "SSH Private Key from Local File"
   - Local File : sélectionner `~/.ssh/id_rsa_azure`
5. Cliquer "Connect"

Via Azure CLI :

```bash
az network bastion ssh \
  --name bastion-security-dev \
  --resource-group rg-security-dev \
  --target-resource-id /subscriptions/.../vm-security-dev \
  --auth-type ssh-key \
  --username azureuser \
  --ssh-key ~/.ssh/id_rsa_azure
```

### Tests Depuis la VM

#### Test 1 : Vérifier la Managed Identity

```bash
# Obtenir un token d'accès pour Azure Key Vault
curl -H "Metadata: true" \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://vault.azure.net" | jq

# Se connecter avec la Managed Identity
az login --identity
az account show
```

Résultat attendu : token JWT obtenu, connexion réussie.

#### Test 2 : Tester l'Accès Key Vault

```bash
# Lister les secrets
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
```

#### Test 3 : Vérifier Private Endpoint (DNS)

```bash
# Résoudre le nom DNS du Key Vault
nslookup kv-security-dev-xxxxx.vault.azure.net

# Résultat attendu : adresse IP 10.0.2.4 (réseau privé)
# Si l'IP retournée est publique (203.x.x.x) : Private Endpoint mal configuré

# Résoudre le Storage Account
nslookup stsecuritydevxxxxx.blob.core.windows.net
# Résultat attendu : IP 10.0.2.5
```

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
```

#### Test 5 : Vérifier RBAC (Principe du Moindre Privilège)

```bash
# Tenter de créer un secret (doit échouer)
az keyvault secret set \
  --vault-name kv-security-dev-xxxxx \
  --name test-secret \
  --value "test"

# Résultat attendu : erreur Forbidden
# La VM a uniquement le rôle "Key Vault Secrets User" (lecture seule)

# Lister les rôles assignés à la Managed Identity
PRINCIPAL_ID=$(az vm identity show \
  --name vm-security-dev \
  --resource-group rg-security-dev \
  --query principalId -o tsv)

az role assignment list \
  --assignee $PRINCIPAL_ID \
  --output table

# Résultat attendu :
# Role                      Scope
# ------------------------  -----------------------------------
# Key Vault Secrets User    /subscriptions/.../kv-security-dev
# Storage Blob Data Reader  /subscriptions/.../stsecuritydev
```

Ces échecs sont normaux et attendus : ils prouvent que le principe du moindre privilège fonctionne.

---

## Accès aux Secrets

### Pourquoi Je Ne Vois Pas les Secrets dans Azure Portal

Par défaut après le déploiement, vous ne verrez pas les secrets dans Azure Portal. C'est normal.

Raison : Azure Key Vault utilise RBAC. Seuls les utilisateurs et services avec un rôle assigné peuvent voir les secrets. Initialement, seuls le Service Principal Terraform et la Managed Identity de la VM ont accès. Votre compte utilisateur n'est pas inclus.

### Comment Accéder aux Secrets

Via Azure Portal :

1. Aller dans le Key Vault -> Access control (IAM)
2. Cliquer "Add" -> "Add role assignment"
3. Role : "Key Vault Secrets Officer"
4. Members : sélectionner votre compte utilisateur
5. Review + assign

Attendre 1 à 2 minutes pour la propagation, puis rafraîchir la page Secrets.

Via Azure CLI :

```bash
USER_OBJECT_ID=$(az ad signed-in-user show --query id -o tsv)

KEYVAULT_ID=$(az keyvault show \
  --name kv-security-dev-xxxxx \
  --query id -o tsv)

az role assignment create \
  --assignee $USER_OBJECT_ID \
  --role "Key Vault Secrets Officer" \
  --scope $KEYVAULT_ID
```

---

## Nettoyage

### Détruire un Environnement via Terraform Cloud

1. Aller dans le workspace dans TFC
2. Settings -> Destruction and Deletion
3. Cliquer "Queue destroy plan"
4. Vérifier le plan (quelles ressources seront supprimées)
5. Confirmer la destruction

Durée estimée : 8 à 12 minutes.

Via script :

```bash
./scripts/destroy-env.sh --environment dev
```

### Détruire Tous les Environnements

```bash
./scripts/destroy-all.sh
```

Ne jamais exécuter `terraform destroy` en local : tout passe par TFC pour maintenir la cohérence du state.

### Purger le Key Vault après Destruction

Même après destruction, le Key Vault reste en état "soft deleted" pendant 7 à 90 jours.

```bash
# Lister les Key Vaults soft-deleted
az keyvault list-deleted

# Purger définitivement (si purge protection désactivée)
az keyvault purge \
  --name kv-security-dev-xxxxx \
  --location francecentral
```

---

## Troubleshooting Approfondi

### Problème 1 : Erreur "SkuNotAvailable" pour la VM

Erreur :

```
SkuNotAvailable: The requested VM size 'Standard_B1s' is currently not available
in location 'francecentral'
```

Cause : les tailles de VM de série B ne sont pas toujours disponibles dans francecentral.

Solution : utiliser les tailles de série D v6 (déjà configurées dans ce projet).

```bash
# Vérifier les tailles disponibles
az vm list-skus \
  --location francecentral \
  --resource-type virtualMachines \
  --query "[?starts_with(name, 'Standard_D')].name" \
  --output table
```

### Problème 2 : Erreur 403 "ForbiddenByFirewall"

Erreur :

```
Error: checking for presence of existing Secret "db-password":
StatusCode=403 -- Code="Forbidden"
Message="Client address is not authorized and caller is not a trusted service.
InnerError={"code":"ForbiddenByFirewall"}
```

Cause : le Key Vault a un firewall activé qui bloque les IPs de Terraform Cloud.

Solution 1 : vérifier que `network_acls` est commenté dans `modules/key-vault/main.tf`.

Solution 2 : si le Key Vault existe déjà avec firewall activé, le désactiver depuis Azure Portal -> Key Vault -> Networking -> "Allow public access from all networks" -> Save, puis relancer le run TFC.

### Problème 3 : AuthorizationFailed lors des Role Assignments

Erreur :

```
AuthorizationFailed: The client does not have authorization to perform action
'Microsoft.Authorization/roleAssignments/write'
```

Cause : le Service Principal n'a pas le rôle "User Access Administrator".

Solution :

```bash
APP_ID=$(az ad sp list --display-name "sp-terraform-phase5" --query "[0].appId" -o tsv)
SUBSCRIPTION_ID=$(az account show --query id -o tsv)

az role assignment create \
  --assignee $APP_ID \
  --role "User Access Administrator" \
  --scope "/subscriptions/$SUBSCRIPTION_ID"

# Relancer le déploiement
git commit --allow-empty -m "chore: retrigger TFC run"
git push origin main
```

### Problème 4 : La VM Ne Peut Pas Accéder au Key Vault

Vérifications :

```bash
# 1. Vérifier que la Managed Identity est assignée
az vm identity show \
  --name vm-security-dev \
  --resource-group rg-security-dev

# 2. Vérifier les permissions RBAC
PRINCIPAL_ID=$(az vm identity show \
  --name vm-security-dev \
  --resource-group rg-security-dev \
  --query principalId -o tsv)

az role assignment list \
  --assignee $PRINCIPAL_ID \
  --all \
  --output table

# 3. Depuis la VM, vérifier la résolution DNS
nslookup kv-security-dev-xxxxx.vault.azure.net
# Doit retourner 10.0.2.4, pas une IP publique
```

### Problème 5 : DNS Ne Résout Pas en IP Privée

Vérifications :

```bash
# Vérifier que la Private DNS Zone existe
az network private-dns zone list \
  --resource-group rg-security-dev \
  --output table

# Vérifier le lien avec le VNet
az network private-dns link vnet list \
  --resource-group rg-security-dev \
  --zone-name privatelink.vaultcore.azure.net \
  --output table

# Vérifier l'enregistrement DNS A
az network private-dns record-set a list \
  --resource-group rg-security-dev \
  --zone-name privatelink.vaultcore.azure.net \
  --output table
```

### Problème 6 : Terraform Cloud Ne Détecte Pas les Changements

Causes possibles :

1. Webhook GitHub désactivé : GitHub -> Repository -> Settings -> Webhooks -> vérifier qu'un webhook vers TFC est actif
2. Working Directory incorrect dans le workspace TFC
3. Push sur la mauvaise branche

Solution : forcer un nouveau run depuis TFC (Workspace -> Actions -> Start new run) ou repousser le dernier commit :

```bash
git commit --allow-empty -m "chore: retrigger TFC run"
git push origin main
```

---

## Checklist Complète de Configuration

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
- [ ] 4 variables ARM\_\* ajoutées
- [ ] Variable ssh_public_key ajoutée à chaque workspace
- [ ] Variables key_vault_name et storage_account_name uniques

### Déploiement

- [ ] Premier push vers GitHub effectué
- [ ] Run TFC démarré automatiquement
- [ ] Plan TFC réussi (pas d'erreurs)
- [ ] Apply TFC réussi (toutes ressources créées)
- [ ] Durée totale inférieure à 25 minutes

### Tests

- [ ] Connexion à la VM via Bastion réussie
- [ ] Managed Identity fonctionne (`az login --identity`)
- [ ] Secrets Key Vault accessibles depuis la VM
- [ ] DNS résout en IP privée (10.0.2.x)
- [ ] Upload vers Storage fonctionne
- [ ] Tests RBAC confirment le moindre privilège (write refusé)

### Accès Portal

- [ ] Rôle Key Vault Secrets Officer assigné à votre compte
- [ ] Secrets visibles dans Azure Portal
- [ ] 2 secrets présents : db-password et api-key

---

## Ressources Officielles

- [Azure Key Vault Documentation](https://learn.microsoft.com/azure/key-vault/)
- [Managed Identities Documentation](https://learn.microsoft.com/azure/active-directory/managed-identities-azure-resources/)
- [Private Link Documentation](https://learn.microsoft.com/azure/private-link/)
- [Azure RBAC Documentation](https://learn.microsoft.com/azure/role-based-access-control/)
- [Terraform Cloud Documentation](https://developer.hashicorp.com/terraform/cloud-docs)

---

Auteur : Palou
