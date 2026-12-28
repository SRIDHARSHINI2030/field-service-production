# Runs against a stand-in for Azure ("terraform test"): nothing is made, and no account is needed. It checks what we have
# decided, not whether Azure accepts it. That only the first real run can show.

# Azure would answer with these forms of names and numbers.
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000002"
      subscription_id = "00000000-0000-0000-0000-000000000002"
    }
  }

  mock_resource "azurerm_resource_group" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/group"
    }
  }

  mock_resource "azurerm_subnet" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/group/providers/Microsoft.Network/virtualNetworks/network/subnets/subnet"
    }
  }

  mock_resource "azurerm_virtual_network" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/group/providers/Microsoft.Network/virtualNetworks/network"
    }
  }

  mock_resource "azurerm_private_dns_zone" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/group/providers/Microsoft.Network/privateDnsZones/zone.postgres.database.azure.com"
    }
  }

  mock_resource "azurerm_container_registry" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/group/providers/Microsoft.ContainerRegistry/registries/store"
    }
  }

  mock_resource "azurerm_log_analytics_workspace" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/group/providers/Microsoft.OperationalInsights/workspaces/logs"
    }
  }

  mock_resource "azurerm_user_assigned_identity" {
    defaults = {
      id           = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/group/providers/Microsoft.ManagedIdentity/userAssignedIdentities/identity"
      principal_id = "00000000-0000-0000-0000-000000000002"
      client_id    = "00000000-0000-0000-0000-000000000002"
    }
  }

  mock_resource "azurerm_kubernetes_cluster" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/group/providers/Microsoft.ContainerService/managedClusters/cluster"
    }
  }

  mock_resource "azurerm_key_vault" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/group/providers/Microsoft.KeyVault/vaults/vault"
    }
  }

  mock_resource "azurerm_postgresql_flexible_server" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/group/providers/Microsoft.DBforPostgreSQL/flexibleServers/database"
    }
  }
}

variables {
  repository = {
    owner         = "SRIDHARSHINI2030"
    owner_id      = 1
    name          = "field-service-production"
    repository_id = 2
  }
  administrators   = "00000000-0000-0000-0000-000000000001"
  budget           = { dollars = 900, email = "office@example.com" }
  office_addresses = ["203.0.113.10"]
}

run "nobody_from_outside" {
  assert {
    condition     = azurerm_postgresql_flexible_server.database.public_network_access_enabled == false
    error_message = "The database must have no address on the internet."
  }
  assert {
    condition     = azurerm_kubernetes_cluster.system.local_account_disabled && azurerm_kubernetes_cluster.system.azure_active_directory_role_based_access_control[0].azure_rbac_enabled
    error_message = "There must be no way into the cluster beside Entra."
  }
  assert {
    condition     = !azurerm_container_registry.images.admin_enabled
    error_message = "The image store must not have one password for everybody."
  }
  assert {
    condition     = azurerm_key_vault.secrets.network_acls[0].default_action == "Deny"
    error_message = "The key vault answers only the office."
  }
}

run "github_signs_in_without_a_password" {
  assert {
    condition     = azurerm_federated_identity_credential.release.subject == "repo:SRIDHARSHINI2030@1/field-service-production@2:ref:refs/heads/main"
    error_message = "Only the main branch of this one repository may sign in."
  }
  assert {
    condition = toset([
      azurerm_role_assignment.release_images.role_definition_name,
      azurerm_role_assignment.release_sign_in.role_definition_name,
      azurerm_role_assignment.release_look.role_definition_name,
    ]) == toset(["AcrPush", "Azure Kubernetes Service Cluster User Role", "Azure Kubernetes Service RBAC Reader"])
    error_message = "The release run may bring images and look, nothing else."
  }
  assert {
    condition     = endswith(azurerm_role_assignment.release_look.scope, "/namespaces/website")
    error_message = "It may look only at the website."
  }
}

run "one_zone_can_be_lost" {
  assert {
    condition     = azurerm_kubernetes_cluster.system.default_node_pool[0].node_count == 3 && length(azurerm_kubernetes_cluster.system.default_node_pool[0].zones) == 3
    error_message = "One machine in each of three zones."
  }
  assert {
    condition     = azurerm_postgresql_flexible_server.database.high_availability[0].mode == "ZoneRedundant"
    error_message = "The second database waits in another zone."
  }
  assert {
    condition     = azurerm_postgresql_flexible_server.database.backup_retention_days == 14
    error_message = "Two weeks can be brought back."
  }
}

run "a_test_system_is_smaller" {
  variables {
    name     = "test"
    machines = { count = 1, size = "Standard_D4als_v6" }
    database = { size = "B_Standard_B1ms", disk_mb = 32768, standby = false }
    budget   = { dollars = 80, email = "office@example.com" }
  }
  assert {
    condition     = length(azurerm_postgresql_flexible_server.database.high_availability) == 0
    error_message = "The test system pays for no second database."
  }
  assert {
    condition     = azurerm_resource_group.system.name == "field-service-test"
    error_message = "Each system has a group of its own, which can be deleted as a whole."
  }
}

run "the_budget_tells_in_time" {
  assert {
    condition     = toset([for one in azurerm_consumption_budget_resource_group.month.notification : one.threshold]) == toset([50, 80, 100])
    error_message = "An email at 50, 80 and 100 %."
  }
}

run "a_name_that_azure_would_refuse" {
  command = plan
  variables {
    name = "Live-System"
  }
  expect_failures = [var.name]
}
