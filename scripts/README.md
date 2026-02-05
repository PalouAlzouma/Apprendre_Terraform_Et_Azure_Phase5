# Scripts Phase 5 - Sécurité Partie 1

## Vue d'Ensemble

Scripts pour gérer l'infrastructure Phase 5 avec **Terraform Cloud** et **workflow VCS-driven**.

---

## Prérequis

```bash
# Azure CLI
az --version

# Git configuré avec GitHub
git config --list

# Terraform Cloud workspace configuré
# - Organisation : palou-terraform
# - Workspaces : phase5-security-dev, phase5-security-staging, phase5-security-prod
```

---

## Scripts Disponibles

### 1. Configuration Initiale

**setup-azure.sh** - Configuration Azure (Service Principal, clés SSH, variables TFC)

```bash
./scripts/setup-azure.sh
```

---

### 2. Déploiement

**Important :** Avec TFC + VCS-driven, le déploiement se fait via `git push`, pas `terraform apply`.

**deploy-dev.sh** - Déployer l'environnement DEV

```bash
./scripts/deploy-dev.sh
```

**deploy-staging.sh** - Déployer l'environnement STAGING

```bash
./scripts/deploy-staging.sh
```

**deploy-prod.sh** - Déployer l'environnement PROD

```bash
./scripts/deploy-prod.sh
```

**deploy-all.sh** - Déployer tous les environnements séquentiellement

```bash
./scripts/deploy-all.sh
```

---

### 3. Gestion des Secrets

**add-secret.sh** - Ajouter un secret dans Key Vault

```bash
./scripts/add-secret.sh \
  --vault-name kv-security-dev-xxxxx \
  --secret-name "api-key-stripe" \
  --secret-value "sk_test_123456789"
```

**rotate-secret.sh** - Rotation d'un secret

```bash
./scripts/rotate-secret.sh \
  --vault-name kv-security-dev-xxxxx \
  --secret-name "db-password"
```

---

### 4. Tests et Validation

**test-managed-identity.sh** - Tester Managed Identity depuis la VM

```bash
# Exécuter depuis la VM (via Bastion)
./scripts/test-managed-identity.sh
```

**validate-security.sh** - Valider la configuration de sécurité

```bash
./scripts/validate-security.sh --environment dev
```

---

### 5. Destruction

**destroy-env.sh** - Détruire un environnement

```bash
./scripts/destroy-env.sh --environment dev
```

**destroy-all.sh** - Détruire tous les environnements

```bash
./scripts/destroy-all.sh
```

---

## Workflow TFC + VCS-driven

### Déploiement Standard

```bash
# 1. Créer une branche feature
git checkout -b feature/add-new-vm

# 2. Modifier le code Terraform
vim environments/dev/main.tf

# 3. Commit et push
git add .
git commit -m "feat: add new VM to dev"
git push origin feature/add-new-vm

# 4. Créer Pull Request sur GitHub
# TFC exécute automatiquement un speculative plan

# 5. Review du plan dans TFC

# 6. Merger la PR
# TFC déploie automatiquement (si auto-apply activé)
```

---

## Variables d'Environnement

Les scripts utilisent ces variables (configurer dans TFC) :

```bash
# Azure
ARM_SUBSCRIPTION_ID
ARM_TENANT_ID
ARM_CLIENT_ID
ARM_CLIENT_SECRET

# SSH
TF_VAR_ssh_public_key

# Noms uniques
TF_VAR_key_vault_name
TF_VAR_storage_account_name
```

---

## Bonnes Pratiques

1. **Toujours tester en DEV d'abord**
2. **Utiliser des branches feature**
3. **Review du plan TFC avant merge**
4. **Ne jamais commit de secrets**
5. **Détruire après tests**

---

Auteur : Palou
