output "sign_in" {
  description = "What the workflow needs to sign in. None of these three is secret."
  value = {
    client_id       = azurerm_user_assigned_identity.release.client_id
    tenant_id       = data.azurerm_client_config.me.tenant_id
    subscription_id = data.azurerm_client_config.me.subscription_id
  }
}

output "image_store" {
  value = azurerm_container_registry.images.login_server
}

output "database" {
  description = "Address of the database, only reachable from inside the network."
  value       = azurerm_postgresql_flexible_server.database.fqdn
}
