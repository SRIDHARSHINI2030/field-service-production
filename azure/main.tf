# The live system on Azure. Not run yet: the code is formatted, validated and tested against a stand-in for Azure, but no
# account was available. See README.md in this folder for what is different from the systems on GitHub's machines.

locals {
  tags = {
    system  = var.name
    made_by = "terraform"
  }
}

resource "azurerm_resource_group" "system" {
  name     = "field-service-${var.name}"
  location = var.region
  tags     = local.tags
}

# --- Network: the machines and the database see each other, and the database has no address on the internet ---------------

resource "azurerm_virtual_network" "system" {
  name                = "network"
  resource_group_name = azurerm_resource_group.system.name
  location            = azurerm_resource_group.system.location
  address_space       = ["10.20.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "machines" {
  name                 = "machines"
  resource_group_name  = azurerm_resource_group.system.name
  virtual_network_name = azurerm_virtual_network.system.name
  address_prefixes     = ["10.20.0.0/22"]
}

resource "azurerm_subnet" "database" {
  name                 = "database"
  resource_group_name  = azurerm_resource_group.system.name
  virtual_network_name = azurerm_virtual_network.system.name
  address_prefixes     = ["10.20.8.0/28"]

  delegation {
    name = "postgresql"

    service_delegation {
      name    = "Microsoft.DBforPostgreSQL/flexibleServers"
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
    }
  }
}

resource "azurerm_private_dns_zone" "database" {
  name                = "field-service-${var.name}.postgres.database.azure.com"
  resource_group_name = azurerm_resource_group.system.name
  tags                = local.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "database" {
  name                = "database"
  private_dns_zone_id = azurerm_private_dns_zone.database.id
  virtual_network_id  = azurerm_virtual_network.system.id
}

# --- Images ---------------------------------------------------------------------------------------------------------------

resource "random_string" "store" {
  length  = 6
  upper   = false
  special = false
}

resource "azurerm_container_registry" "images" {
  name                = "fieldservice${var.name}${random_string.store.result}"
  resource_group_name = azurerm_resource_group.system.name
  location            = azurerm_resource_group.system.location
  sku                 = "Basic"
  admin_enabled       = false # That would be one password for everybody
  tags                = local.tags
}

# --- Cluster --------------------------------------------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "logs" {
  name                = "logs"
  resource_group_name = azurerm_resource_group.system.name
  location            = azurerm_resource_group.system.location
  retention_in_days   = 30
  daily_quota_gb      = 1 # A program that writes without end must not cost without end
  tags                = local.tags
}

resource "azurerm_user_assigned_identity" "cluster" {
  name                = "cluster"
  resource_group_name = azurerm_resource_group.system.name
  location            = azurerm_resource_group.system.location
  tags                = local.tags
}

resource "azurerm_role_assignment" "cluster_network" {
  scope                = azurerm_subnet.machines.id
  role_definition_name = "Network Contributor"
  principal_id         = azurerm_user_assigned_identity.cluster.principal_id
}

# The machines have an identity of their own, which may do one thing: fetch images.
resource "azurerm_user_assigned_identity" "machines" {
  name                = "machines"
  resource_group_name = azurerm_resource_group.system.name
  location            = azurerm_resource_group.system.location
  tags                = local.tags
}

resource "azurerm_role_assignment" "machines_fetch_images" {
  scope                = azurerm_container_registry.images.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.machines.principal_id
}

resource "azurerm_role_assignment" "cluster_hands_out_identity" {
  scope                = azurerm_user_assigned_identity.machines.id
  role_definition_name = "Managed Identity Operator"
  principal_id         = azurerm_user_assigned_identity.cluster.principal_id
}

resource "azurerm_kubernetes_cluster" "system" {
  name                = "field-service-${var.name}"
  resource_group_name = azurerm_resource_group.system.name
  location            = azurerm_resource_group.system.location
  dns_prefix          = "field-service-${var.name}"
  kubernetes_version  = "1.37"
  sku_tier            = "Standard" # With guaranteed uptime

  # Nobody has a password for the cluster. People and programs sign in with Entra, and rights are given there.
  local_account_disabled    = true
  oidc_issuer_enabled       = true
  workload_identity_enabled = true
  automatic_upgrade_channel = "patch"
  node_os_upgrade_channel   = "NodeImage"

  azure_active_directory_role_based_access_control {
    azure_rbac_enabled     = true
    admin_group_object_ids = [var.administrators]
  }

  default_node_pool {
    name           = "machines"
    node_count     = var.machines.count
    vm_size        = var.machines.size
    zones          = ["1", "2", "3"]
    vnet_subnet_id = azurerm_subnet.machines.id
    tags           = local.tags

    upgrade_settings {
      max_surge = "1"
    }
  }

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.cluster.id]
  }

  kubelet_identity {
    client_id                 = azurerm_user_assigned_identity.machines.client_id
    object_id                 = azurerm_user_assigned_identity.machines.principal_id
    user_assigned_identity_id = azurerm_user_assigned_identity.machines.id
  }

  node_provisioning_profile {
    mode = "Manual" # The number of machines stands in this code, so that the bill holds no surprise
  }

  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    network_data_plane  = "cilium"
    network_policy      = "cilium" # The rules in who-may-talk.yaml need somebody who enforces them
    load_balancer_sku   = "standard"
  }

  oms_agent {
    log_analytics_workspace_id      = azurerm_log_analytics_workspace.logs.id
    msi_auth_for_monitoring_enabled = true
  }

  maintenance_window_auto_upgrade {
    frequency   = "Weekly"
    interval    = 1
    day_of_week = "Sunday"
    start_time  = "07:00" # 2 or 3 in the morning in Louisville
    duration    = 4
    utc_offset  = "+00:00"
  }

  tags       = local.tags
  depends_on = [azurerm_role_assignment.cluster_network, azurerm_role_assignment.cluster_hands_out_identity]
}

# --- Database -------------------------------------------------------------------------------------------------------------

ephemeral "random_password" "database" {
  length  = 40
  special = false
}

resource "azurerm_key_vault" "secrets" {
  name                       = "fs-${var.name}-${random_string.store.result}"
  resource_group_name        = azurerm_resource_group.system.name
  location                   = azurerm_resource_group.system.location
  tenant_id                  = data.azurerm_client_config.me.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  purge_protection_enabled   = true
  soft_delete_retention_days = 90

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
    ip_rules       = var.office_addresses
  }

  tags = local.tags
}

resource "azurerm_key_vault_secret" "database" {
  name             = "database-owner"
  key_vault_id     = azurerm_key_vault.secrets.id
  value_wo         = ephemeral.random_password.database.result # Never in the state of Terraform
  value_wo_version = 1
}

resource "azurerm_postgresql_flexible_server" "database" {
  name                = "field-service-${var.name}-${random_string.store.result}"
  resource_group_name = azurerm_resource_group.system.name
  location            = azurerm_resource_group.system.location
  version             = "18"
  sku_name            = var.database.size
  storage_mb          = var.database.disk_mb
  auto_grow_enabled   = true # On GitHub's machines a full disk was a drill of its own

  administrator_login               = "fsp_admin"
  administrator_password_wo         = ephemeral.random_password.database.result
  administrator_password_wo_version = 1

  delegated_subnet_id           = azurerm_subnet.database.id
  private_dns_zone_id           = azurerm_private_dns_zone.database.id
  public_network_access_enabled = false

  # Any minute of the last 14 days can be brought back, as a new server beside the old one.
  backup_retention_days = 14

  dynamic "high_availability" {
    for_each = var.database.standby ? [1] : []
    content {
      mode = "ZoneRedundant"
    }
  }

  tags       = local.tags
  depends_on = [azurerm_private_dns_zone_virtual_network_link.database]

  lifecycle {
    # Azure chooses the zones, and after a failover they are the other way round.
    ignore_changes = [zone, high_availability[0].standby_availability_zone]
  }
}

resource "azurerm_postgresql_flexible_server_database" "field_service" {
  name      = "field_service"
  server_id = azurerm_postgresql_flexible_server.database.id
  charset   = "UTF8"
  collation = "C"

  lifecycle {
    prevent_destroy = false # The systems of this project are made to be deleted. A real company writes true here.
  }
}

resource "azurerm_postgresql_flexible_server_configuration" "settings" {
  for_each = {
    log_statement                = "ddl" # Who deleted a table, and when
    log_connections              = "on"
    log_checkpoints              = "on"
    "connection_throttle.enable" = "on" # Slows down whoever tries passwords
  }

  name      = each.key
  server_id = azurerm_postgresql_flexible_server.database.id
  value     = each.value
}

# --- GitHub signs in without a password -----------------------------------------------------------------------------------

resource "azurerm_user_assigned_identity" "release" {
  name                = "release"
  resource_group_name = azurerm_resource_group.system.name
  location            = azurerm_resource_group.system.location
  tags                = local.tags
}

resource "azurerm_federated_identity_credential" "release" {
  name                      = "release-run"
  user_assigned_identity_id = azurerm_user_assigned_identity.release.id
  issuer                    = "https://token.actions.githubusercontent.com"
  audience                  = ["api://AzureADTokenExchange"]
  # The form for repositories made after 15 July 2026: names with their numbers.
  subject = "repo:${var.repository.owner}@${var.repository.owner_id}/${var.repository.name}@${var.repository.repository_id}:ref:refs/heads/main"
}

# It may bring images, and look at the website in the cluster. It releases by writing a number into Git.
resource "azurerm_role_assignment" "release_images" {
  scope                = azurerm_container_registry.images.id
  role_definition_name = "AcrPush"
  principal_id         = azurerm_user_assigned_identity.release.principal_id
}

resource "azurerm_role_assignment" "release_sign_in" {
  scope                = azurerm_kubernetes_cluster.system.id
  role_definition_name = "Azure Kubernetes Service Cluster User Role"
  principal_id         = azurerm_user_assigned_identity.release.principal_id
}

resource "azurerm_role_assignment" "release_look" {
  scope                = "${azurerm_kubernetes_cluster.system.id}/namespaces/website"
  role_definition_name = "Azure Kubernetes Service RBAC Reader" # It cannot read secrets
  principal_id         = azurerm_user_assigned_identity.release.principal_id
}

# --- Money ----------------------------------------------------------------------------------------------------------------

resource "time_static" "made" {}

resource "azurerm_consumption_budget_resource_group" "month" {
  name              = "month"
  resource_group_id = azurerm_resource_group.system.id
  amount            = var.budget.dollars
  time_grain        = "Monthly"

  time_period {
    start_date = formatdate("YYYY-MM-01'T'00:00:00Z", time_static.made.rfc3339)
  }

  dynamic "notification" {
    for_each = [50, 80, 100]
    content {
      operator       = "GreaterThanOrEqualTo"
      threshold      = notification.value
      threshold_type = notification.value == 100 ? "Forecasted" : "Actual"
      contact_emails = [var.budget.email]
    }
  }
}

data "azurerm_client_config" "me" {}
