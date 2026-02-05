# Private Endpoints et Private Link

## Qu'est-ce qu'un Private Endpoint ?

Un **Private Endpoint** est une interface réseau qui connecte de manière privée une ressource Azure PaaS (comme Key Vault ou Storage) à votre Virtual Network.

**Principe :** Le service PaaS obtient une IP privée dans votre VNet, éliminant l'exposition Internet.

---

## Le Problème de l'Accès Public

### Sans Private Endpoint

```
┌──────────┐                                       ┌──────────────┐
│    VM    │────────┐                              │  Key Vault   │
│ 10.0.1.4 │        │                              │kv-prod.vault │
└──────────┘        │                              │ .azure.net   │
                    │                              └──────────────┘
                    │   Internet                          ▲
                    └────────────────────────────────────┘
                         Exposition publique
```

**Problèmes :**

- Key Vault accessible depuis Internet
- Trafic sort du réseau Azure
- Latence plus élevée
- Risque de sécurité

---

### Avec Private Endpoint

```
┌────────────────────────────────────────────────────┐
│           Virtual Network (10.0.0.0/16)            │
│                                                    │
│  ┌──────────┐              ┌──────────────────┐   │
│  │    VM    │──────────────│Private Endpoint  │   │
│  │ 10.0.1.4 │              │    10.0.2.4      │   │
│  └──────────┘              └────────┬─────────┘   │
│                                     │             │
└─────────────────────────────────────┼─────────────┘
                                      │
                              Private Link
                                      │
                            ┌─────────▼─────────┐
                            │    Key Vault      │
                            │  kv-prod (private)│
                            └───────────────────┘
```

**Avantages :**

- Accès uniquement via IP privée
- Trafic reste dans le backbone Azure
- Latence réduite
- Conformité réseau

---

## Comment Ça Fonctionne ?

### Architecture Private Link

```
1. Créer un Private Endpoint dans votre subnet
   ↓
2. Azure crée une carte réseau virtuelle (NIC)
   ↓
3. Cette NIC obtient une IP privée (ex: 10.0.2.4)
   ↓
4. Azure configure Private Link vers le service PaaS
   ↓
5. DNS privé résout kv-prod.vault.azure.net → 10.0.2.4
   ↓
6. Trafic reste entièrement privé
```

---

## Services Supportant Private Endpoints

### Storage

- Blob Storage
- File Storage
- Queue Storage
- Table Storage

### Databases

- Azure SQL Database
- PostgreSQL
- MySQL
- Cosmos DB

### Security

- **Azure Key Vault**
- App Configuration

### Analytics

- Azure Data Factory
- Azure Synapse
- Event Hubs

### Compute

- Azure Container Registry
- Azure Kubernetes Service (private cluster)

---

## Création d'un Private Endpoint

### Configuration Terraform

```hcl
# 1. Subnet dédié aux Private Endpoints
resource "azurerm_subnet" "private_endpoints" {
  name                 = "snet-private-endpoints"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.2.0/24"]

  # Désactiver les network policies
  private_endpoint_network_policies_enabled = false
}

# 2. Private Endpoint pour Key Vault
resource "azurerm_private_endpoint" "keyvault" {
  name                = "pe-keyvault"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.private_endpoints.id

  private_service_connection {
    name                           = "psc-keyvault"
    private_connection_resource_id = azurerm_key_vault.main.id
    subresource_names              = ["vault"]
    is_manual_connection           = false
  }
}

# 3. Private DNS Zone
resource "azurerm_private_dns_zone" "keyvault" {
  name                = "privatelink.vaultcore.azure.net"
  resource_group_name = azurerm_resource_group.main.name
}

# 4. Lier DNS Zone au VNet
resource "azurerm_private_dns_zone_virtual_network_link" "keyvault" {
  name                  = "link-keyvault"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.keyvault.name
  virtual_network_id    = azurerm_virtual_network.main.id
}

# 5. DNS A Record (automatique via data source)
resource "azurerm_private_dns_a_record" "keyvault" {
  name                = azurerm_key_vault.main.name
  zone_name           = azurerm_private_dns_zone.keyvault.name
  resource_group_name = azurerm_resource_group.main.name
  ttl                 = 300
  records             = [azurerm_private_endpoint.keyvault.private_service_connection[0].private_ip_address]
}
```

---

## Private DNS Zones

### Pourquoi Nécessaire ?

**Sans DNS privé :**

```bash
# Résolution DNS publique
nslookup kv-security-prod.vault.azure.net
# Retourne : 52.123.45.67 (IP publique)
```

**Avec DNS privé :**

```bash
# Résolution DNS privée
nslookup kv-security-prod.vault.azure.net
# Retourne : 10.0.2.4 (IP privée du Private Endpoint)
```

---

### Zones DNS par Service

| Service          | Zone DNS Privée                           |
| ---------------- | ----------------------------------------- |
| **Key Vault**    | `privatelink.vaultcore.azure.net`         |
| **Blob Storage** | `privatelink.blob.core.windows.net`       |
| **File Storage** | `privatelink.file.core.windows.net`       |
| **SQL Database** | `privatelink.database.windows.net`        |
| **PostgreSQL**   | `privatelink.postgres.database.azure.com` |
| **Cosmos DB**    | `privatelink.documents.azure.com`         |

---

## Désactiver l'Accès Public

### Key Vault

```hcl
resource "azurerm_key_vault" "main" {
  name                = "kv-security-prod-xxxxx"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = "standard"

  # Désactiver l'accès public
  public_network_access_enabled = false

  # Ou avec firewall
  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
  }
}
```

---

### Storage Account

```hcl
resource "azurerm_storage_account" "main" {
  name                = "stsecurityprodxxxxx"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location

  # Désactiver l'accès public
  public_network_access_enabled = false

  # Ou avec firewall
  network_rules {
    default_action = "Deny"
    bypass         = ["AzureServices"]
  }
}
```

---

## NSG pour Private Endpoints

### Règles Recommandées

```hcl
resource "azurerm_network_security_group" "private_endpoints" {
  name                = "nsg-private-endpoints"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  # Autoriser HTTPS depuis subnet VMs
  security_rule {
    name                       = "allow-https-from-vms"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "10.0.1.0/24"  # Subnet VMs
    destination_address_prefix = "*"
  }

  # Refuser tout le reste
  security_rule {
    name                       = "deny-all-inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}
```

---

## Test de Connectivité

### Depuis une VM

```bash
# 1. Test DNS
nslookup kv-security-prod.vault.azure.net
# Devrait retourner 10.0.2.x (IP privée)

# 2. Test connectivité
curl -v https://kv-security-prod.vault.azure.net
# Devrait réussir

# 3. Test accès secret
az keyvault secret show \
  --vault-name kv-security-prod \
  --name db-password \
  --query value -o tsv
```

---

### Depuis Internet (devrait échouer)

```bash
# Depuis votre machine locale
curl -v https://kv-security-prod.vault.azure.net

# Erreur attendue : Connection timeout ou Forbidden
```

---

## Multi-Region et Peering

### Scénario : VNet Peering

```
VNet DEV (10.0.0.0/16)              VNet PROD (10.2.0.0/16)
       │                                    │
       │                                    │
       │  Peering                           │  Peering
       └────────────────┬───────────────────┘
                        │
                        │
                 Private Endpoint
                        │
                    Key Vault
```

**Configuration DNS nécessaire :**

- Lier la Private DNS Zone aux **deux** VNets
- DNS résolution fonctionne dans les deux VNets

```hcl
# Lien DNS pour VNet DEV
resource "azurerm_private_dns_zone_virtual_network_link" "keyvault_dev" {
  name                  = "link-keyvault-dev"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.keyvault.name
  virtual_network_id    = azurerm_virtual_network.dev.id
}

# Lien DNS pour VNet PROD
resource "azurerm_private_dns_zone_virtual_network_link" "keyvault_prod" {
  name                  = "link-keyvault-prod"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.keyvault.name
  virtual_network_id    = azurerm_virtual_network.prod.id
}
```

---

## Coûts

### Tarification

| Ressource            | Prix                         |
| -------------------- | ---------------------------- |
| **Private Endpoint** | ~7€ / endpoint / mois        |
| **Data processed**   | ~0.01€ / GB                  |
| **Private DNS Zone** | ~0.50€ / zone / mois         |
| **DNS queries**      | ~0.40€ / million de requêtes |

**Exemple :** 2 Private Endpoints + 1 DNS Zone = ~15€/mois

---

## Monitoring

### Métriques Importantes

```hcl
resource "azurerm_monitor_diagnostic_setting" "pe" {
  name                       = "diag-private-endpoint"
  target_resource_id         = azurerm_private_endpoint.keyvault.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  metric {
    category = "AllMetrics"
  }
}
```

**Métriques à surveiller :**

- `BytesIn` : Trafic entrant
- `BytesOut` : Trafic sortant
- `ConnectionCount` : Nombre de connexions

---

## Troubleshooting

### Problème : DNS résout IP publique

**Cause :** DNS privé pas configuré ou VNet pas lié

**Solution :**

```bash
# Vérifier la DNS Zone
az network private-dns zone list --output table

# Vérifier le lien VNet
az network private-dns link vnet list \
  --resource-group rg-security-prod \
  --zone-name privatelink.vaultcore.azure.net \
  --output table
```

---

### Problème : Timeout de connexion

**Cause :** NSG bloque le trafic

**Solution :**

```bash
# Vérifier NSG sur subnet Private Endpoints
az network nsg show \
  --resource-group rg-security-prod \
  --name nsg-private-endpoints \
  --query "securityRules" \
  --output table
```

---

## Bonnes Pratiques

### À Faire

1. **Utiliser un subnet dédié** aux Private Endpoints
2. **Désactiver l'accès public** après création PE
3. **Configurer Private DNS Zones** correctement
4. **Tester la résolution DNS** depuis les VMs
5. **Monitorer les métriques** de connexion

### À Éviter

1. Mélanger PE et ressources dans le même subnet
2. Oublier de lier DNS Zone au VNet
3. Laisser l'accès public activé
4. Ne pas tester la connectivité

---

## Comparaison Avec Firewall

| Méthode               | Sécurité   | Complexité | Coût     |
| --------------------- | ---------- | ---------- | -------- |
| **Private Endpoint**  | ⭐⭐⭐⭐⭐ | ⭐⭐⭐     | ~7€/mois |
| **Firewall IP**       | ⭐⭐⭐     | ⭐         | Gratuit  |
| **Service Endpoints** | ⭐⭐⭐⭐   | ⭐⭐       | Gratuit  |

**Recommandation :** Private Endpoint pour production

---

## Prochaines Étapes

- **Doc 4** : RBAC Avancé
- **Doc 5** : Exercice Pratique Complet

---

Auteur : Palou
