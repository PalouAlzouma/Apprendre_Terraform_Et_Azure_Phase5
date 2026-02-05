# Guide de Configuration - Phase 5

Guide complet pas-à-pas pour configurer et déployer la Phase 5.

---

## Table des Matières

1. [Prérequis](#prérequis)
2. [Configuration Azure](#configuration-azure)
3. [Configuration GitHub](#configuration-github)
4. [Configuration Terraform Cloud](#configuration-terraform-cloud)
5. [Déploiement](#déploiement)
6. [Tests](#tests)
7. [Nettoyage](#nettoyage)

---

## Prérequis

### 1. Outils à Installer

```bash
# Azure CLI
curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash
az --version

# Git
sudo apt install git
git --version

# jq (pour parsing JSON)
sudo apt install jq
```

### 2. Comptes Nécessaires

- Compte Azure avec subscription active
- Compte GitHub
- Compte Terraform Cloud (gratuit)

---

## Configuration Azure

### Étape 1 : Connexion Azure

```bash
# Login Azure
az login

# Vérifier la subscription
az account show

# Définir la subscription par défaut (si plusieurs)
az account set --subscription "VOTRE_SUBSCRIPTION_ID"
```

### Étape 2 : Créer Service Principal

```bash
# Exécuter le script de setup
cd ~/phase5-securite-partie1
./scripts/setup-azure.sh

# OU manuellement :
SP_NAME="sp-terraform-phase5"

az ad sp create-for-rbac \
  --name "$SP_NAME" \
  --role Contributor \
  --scopes "/subscriptions/$(az account show --query id -o tsv)" \
  --sdk-auth

# NOTER les credentials :
# - appId (CLIENT_ID)
# - password (CLIENT_SECRET)
# - tenant (TENANT_ID)
```

### Étape 3 : Générer Clés SSH

```bash
# Générer clé SSH pour les VMs
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa_phase5 -N "" -C "phase5-security"

# Afficher la clé publique
cat ~/.ssh/id_rsa_phase5.pub

# COPIER cette clé pour TFC
```

---

## Configuration GitHub

### Étape 1 : Créer Repository

```bash
# Sur GitHub, créer un nouveau repository :
# Nom : phase5-securite-partie1
# Visibilité : Private
# Ne pas initialiser avec README
```

### Étape 2 : Pousser le Code

```bash
cd ~/phase5-securite-partie1

# Initialiser Git
git init
git add .
git commit -m "initial commit: phase5 infrastructure"

# Ajouter remote
git remote add origin https://github.com/VOTRE_USERNAME/phase5-securite-partie1.git

# Pousser
git branch -M main
git push -u origin main
```

### Étape 3 : Personnaliser les Fichiers

**IMPORTANT : Avant de pousser, personnaliser :**

1. **environments/dev/terraform.tfvars** :
   - Remplacer `key_vault_name = "kv-security-dev-xxxxx"` par un nom unique (en remplaçant le sufixe que j'ai mis, si vous le voulez en générant un nouveau avec le script ci-dessosu)
   - Remplacer `storage_account_name = "stsecuritydevxxxxx"` par un nom unique (en remplaçant le sufixe que j'ai mis, si vous le voulez en générant un nouveau avec le script ci-dessosu)

2. **environments/staging/terraform.tfvars** :
   - Même chose pour staging

3. **environments/prod/terraform.tfvars** :
   - Même chose pour prod

**Générer noms uniques :**

```bash
SUFFIX=$(echo "$RANDOM$RANDOM" | md5sum | cut -c1-5)
echo "Utilisez le suffixe : $SUFFIX"

# Exemples :
# kv-security-dev-a3f9d
# stsecuritydeva3f9d
```

---

## Configuration Terraform Cloud

### Étape 1 : Créer Organisation

1. Aller sur https://app.terraform.io
2. Créer un compte (gratuit)
3. Créer une organisation : `palou-terraform`

### Étape 2 : Créer les Workspaces

**Pour chaque environnement (dev, staging, prod) :**

1. Cliquer sur "New Workspace"
2. Choisir "Version control workflow"
3. Connecter GitHub (OAuth)
4. Sélectionner le repository `phase5-securite-partie1`
5. Configurer :
   - **Workspace Name** : `phase5-security-dev`
   - **Terraform Working Directory** : `environments/dev`
   - **VCS Branch** : `main`
   - **Auto-apply** : Activé (DEV), Désactivé (STAGING/PROD)

**Répéter pour :**

- `phase5-security-staging` (working directory: `environments/staging`)
- `phase5-security-prod` (working directory: `environments/prod`)

### Étape 3 : Créer Variable Set

1. Aller dans "Settings" > "Variable Sets"
2. Créer un nouveau Variable Set : `azure-credentials-phase5`
3. Ajouter les variables :

**Environment Variables (Sensitive) :**

| Variable            | Value                     | Sensitive |
| ------------------- | ------------------------- | --------- |
| ARM_SUBSCRIPTION_ID | `<votre-subscription-id>` | Oui       |
| ARM_TENANT_ID       | `<votre-tenant-id>`       | Oui       |
| ARM_CLIENT_ID       | `<votre-client-id>`       | Oui       |
| ARM_CLIENT_SECRET   | `<votre-client-secret>`   | Oui       |

4. Assigner ce Variable Set aux 3 workspaces

### Étape 4 : Configurer Variables par Workspace

**Pour chaque workspace, ajouter :**

**Terraform Variables :**

| Variable             | Value                    | Type   | Sensitive |
| -------------------- | ------------------------ | ------ | --------- |
| ssh_public_key       | `<contenu-clé-publique>` | HCL    | Oui       |
| key_vault_name       | `kv-security-dev-xxxxx`  | String | Non       |
| storage_account_name | `stsecuritydevxxxxx`     | String | Non       |

**Exemple pour DEV :**

```hcl
# ssh_public_key (format HCL)
"ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQC... phase5-security"

# key_vault_name
"kv-security-dev-a3f9d"

# storage_account_name
"stsecuritydeva3f9d"
```

**Répéter pour staging et prod avec des noms différents.**

---

## Déploiement

### Déploiement DEV

#### Option 1 : Via Script

```bash
./scripts/deploy-dev.sh
```

#### Option 2 : Manuellement

```bash
# 1. Modifier si nécessaire
vim environments/dev/main.tf

# 2. Commit
git add .
git commit -m "feat: deploy dev environment"

# 3. Push (déclenche TFC automatiquement)
git push origin main

# 4. Suivre sur TFC
# https://app.terraform.io/app/palou-terraform/workspaces/phase5-security-dev/runs
```

### Déploiement STAGING

```bash
./scripts/deploy-staging.sh

# OU manuellement (même processus)
```

### Déploiement PROD

```bash
./scripts/deploy-prod.sh

# ATTENTION : Vérifier le plan avant d'approuver sur TFC
```

### Durées de Déploiement

- DEV : 10-15 minutes
- STAGING : 10-15 minutes
- PROD : 15-20 minutes

---

## Tests

### Étape 1 : Se Connecter à la VM via Bastion

1. Aller sur Azure Portal
2. Naviguer vers la VM : `vm-security-dev`
3. Cliquer sur "Connect" > "Bastion"
4. Entrer :
   - Username : `azureuser`
   - Authentication : SSH Private Key
   - Private Key : Contenu de `~/.ssh/id_rsa_phase5`
5. Cliquer "Connect"

### Étape 2 : Exécuter les Tests

```bash
# Depuis la VM

# Test 1 : Managed Identity
curl -H "Metadata: true" \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://vault.azure.net"

# Test 2 : Login Azure
az login --identity

# Test 3 : Lire un secret
az keyvault secret show \
  --vault-name kv-security-dev-xxxxx \
  --name "db-password" \
  --query value -o tsv

# Test 4 : Résolution DNS
nslookup kv-security-dev-xxxxx.vault.azure.net
# Devrait retourner une IP 10.0.2.x

# Test 5 : Scripts de test
./tests/test-key-vault-access.sh
./tests/test-private-endpoint.sh
./tests/test-rbac.sh
```

### Vérifications Manuelles

```bash
# Depuis votre machine locale

# Vérifier les ressources
az resource list \
  --resource-group rg-security-dev \
  --output table

# Vérifier Key Vault
az keyvault show \
  --name kv-security-dev-xxxxx

# Vérifier Private Endpoints
az network private-endpoint list \
  --resource-group rg-security-dev \
  --output table

# Validation sécurité complète
./scripts/validate-security.sh --environment dev
```

---

## Nettoyage

### Détruire DEV

```bash
./scripts/destroy-env.sh --environment dev

# Puis sur TFC :
# 1. Aller sur le workspace
# 2. Settings > Destruction and Deletion
# 3. Queue destroy plan
# 4. Confirmer
```

### Détruire Tout

```bash
./scripts/destroy-all.sh

# Détruire manuellement chaque workspace sur TFC
```

---

## Troubleshooting

### Problème : Terraform Cloud ne détecte pas le push

**Solution :**

1. Vérifier la connexion GitHub dans TFC
2. Vérifier le working directory du workspace
3. Vérifier que le webhook GitHub est actif

### Problème : Erreur "subscription_id required"

**Solution :**
Vérifier que les variables `ARM_*` sont bien configurées dans le Variable Set.

### Problème : Nom Key Vault déjà pris

**Solution :**
Générer un nouveau suffixe unique et mettre à jour `terraform.tfvars`.

### Problème : VM ne peut pas accéder Key Vault

**Solutions :**

1. Vérifier que la MI est assignée : `az vm show --name vm-security-dev --query identity`
2. Vérifier les permissions RBAC : `az role assignment list --assignee <principal-id>`
3. Vérifier le Private Endpoint : `az network private-endpoint list`

---

## Checklist Complète

### Configuration

- [ ] Azure CLI installé
- [ ] Git installé
- [ ] Service Principal créé
- [ ] Clés SSH générées
- [ ] Repository GitHub créé
- [ ] Code poussé sur GitHub
- [ ] Organisation TFC créée
- [ ] 3 Workspaces TFC créés
- [ ] Variable Set Azure configuré
- [ ] Variables ssh_public_key ajoutées
- [ ] Noms uniques générés

### Déploiement

- [ ] DEV déployé
- [ ] Tests DEV réussis
- [ ] STAGING déployé (optionnel)
- [ ] Tests STAGING réussis (optionnel)
- [ ] PROD déployé (optionnel)
- [ ] Tests PROD réussis (optionnel)

### Validation

- [ ] Managed Identity fonctionne
- [ ] Private Endpoints configurés
- [ ] DNS résout en IP privée
- [ ] RBAC configuré correctement
- [ ] Secrets accessibles depuis VM
- [ ] Écriture refusée (principe moindre privilège)

### Nettoyage

- [ ] Infrastructure détruite
- [ ] Coûts vérifiés sur Azure Portal
- [ ] Workspaces TFC archivés (optionnel)

---

## Support

En cas de problème :

1. Consulter les logs TFC
2. Consulter `docs/` pour documentation détaillée
3. Créer une issue GitHub

---

## Ressources Additionnelles

- [Terraform Cloud Documentation](https://developer.hashicorp.com/terraform/cloud-docs)
- [Azure CLI Reference](https://learn.microsoft.com/cli/azure/)
- [GitHub Actions for Terraform](https://github.com/hashicorp/setup-terraform)

---

## Résumé Complet Phase 5

---

### Structure Finale (63 fichiers)

```

phase5-securite-partie1/
├── assets/ (1 fichier)
│ └── architecture-phase5.png
├── docs/ (5 fichiers)
│ ├── 01_key-vault-intro.md
│ ├── 02_managed-identities.md
│ ├── 03_private-endpoints.md
│ ├── 04_rbac-avance.md
│ └── 05_exercice-pratique.md
├── modules/ (21 fichiers - 7 modules × 3)
│ ├── networking/
│ ├── managed-identity/
│ ├── key-vault/
│ ├── private-endpoint/
│ ├── compute/
│ ├── storage/
│ └── bastion/
├── environments/ (18 fichiers - 3 envs × 6)
│ ├── dev/
│ ├── staging/
│ └── prod/
├── scripts/ (12 fichiers)
│ ├── README.md
│ ├── setup-azure.sh
│ ├── deploy-dev.sh
│ ├── deploy-staging.sh
│ ├── deploy-prod.sh
│ ├── deploy-all.sh
│ ├── test-managed-identity.sh
│ ├── add-secret.sh
│ ├── rotate-secret.sh
│ ├── validate-security.sh
│ ├── destroy-env.sh
│ └── destroy-all.sh
├── tests/ (3 fichiers)
│ ├── test-key-vault-access.sh
│ ├── test-private-endpoint.sh
│ └── test-rbac.sh
├── .gitignore
├── README.md
└── SETUP.md

TOTAL : 63 fichiers
```

---

Auteur : Palou
Date : Février 2026
