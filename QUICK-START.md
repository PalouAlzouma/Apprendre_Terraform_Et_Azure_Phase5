# Quick Start - Création Rapide de la Structure

## Phase 5 - Sécurité Partie 1

### Commande Unique de Création

Copiez-collez cette commande pour créer toute la structure du projet en une seule fois :

```bash
mkdir -p ~/phase5-securite-partie1/{assets,docs,modules/{networking,key-vault,managed-identity,compute,storage,private-endpoint,bastion},environments/{dev,staging,prod},scripts,tests} && \
cd ~/phase5-securite-partie1 && \
for module in networking key-vault managed-identity compute storage private-endpoint bastion; do touch modules/$module/{main.tf,variables.tf,outputs.tf}; done && \
for env in dev staging prod; do touch environments/$env/{backend.tf,providers.tf,main.tf,variables.tf,outputs.tf,terraform.tfvars}; done && \
touch docs/{01_key-vault-intro.md,02_managed-identities.md,03_private-endpoints.md,04_rbac-avance.md,05_exercice-pratique.md} && \
touch scripts/{README.md,setup-azure.sh,deploy-dev.sh,deploy-staging.sh,deploy-prod.sh,deploy-all.sh,test-managed-identity.sh,add-secret.sh,rotate-secret.sh,validate-security.sh,destroy-env.sh,destroy-all.sh} && \
touch tests/{test-key-vault-access.sh,test-private-endpoint.sh,test-rbac.sh} && \
touch {.gitignore,README.md,QUICK-START.md,SETUP.md} && \
echo "Structure Phase 5 créée avec 3 environnements (dev, staging, prod)"
```

### Vérification

```bash
# Compter les fichiers (en excluant .git/)
find ~/phase5-securite-partie1 -type f -not -path './.git/*' | wc -l
# Résultat attendu : 64 fichiers

# Visualiser la structure
cd ~/phase5-securite-partie1
tree -L 2
```

### Structure Créée

```
phase5-securite-partie1/
+-- assets/                    (1 fichier à copier manuellement)
+-- docs/                      (5 fichiers .md)
+-- modules/                   (7 modules x 3 fichiers = 21)
+-- environments/              (3 envs x 6 fichiers = 18)
+-- scripts/                   (12 fichiers .sh + README)
+-- tests/                     (3 fichiers .sh)
+-- .gitignore
+-- QUICK-START.md
+-- README.md
+-- SETUP.md
------------------------------
TOTAL : 64 fichiers
```

### Prochaines Étapes

1. Créer la structure (commande ci-dessus)
2. Copier `architecture-phase5.png` dans `assets/`
3. Remplir les fichiers avec le contenu fourni
4. Initialiser Git et pousser vers GitHub
5. Configurer Terraform Cloud (voir `SETUP.md`)
6. Déployer l'infrastructure

---

Auteur : Palou
