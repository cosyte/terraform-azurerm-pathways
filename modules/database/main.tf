data "azurerm_client_config" "current" {}

# Microsoft Entra authentication by default: the engine signs in as its managed identity, the server
# has no password, and the state holds none. With administrator_password_version, the password comes
# in as an ephemeral value (the caller reads it from their own Key Vault) and reaches the server only
# through a write-only argument, so neither the plan nor the state holds it either.
locals {
  password_auth       = var.administrator_password_version != null
  administrator_login = local.password_auth ? "pathways_admin" : null
  database_user       = local.password_auth ? local.administrator_login : try(var.engine_identity.principal_name, null)
}

resource "azurerm_postgresql_flexible_server" "this" {
  name                          = "psql-${var.name}"
  resource_group_name           = var.resource_group_name
  location                      = var.location
  version                       = var.postgres_version
  sku_name                      = var.sku_name
  storage_mb                    = var.storage_mb
  backup_retention_days         = var.backup_retention_days
  geo_redundant_backup_enabled  = var.geo_redundant_backup_enabled
  zone                          = var.zone
  delegated_subnet_id           = var.delegated_subnet_id
  private_dns_zone_id           = var.private_dns_zone_id
  public_network_access_enabled = false
  tags                          = var.tags

  administrator_login               = local.administrator_login
  administrator_password_wo         = var.administrator_password
  administrator_password_wo_version = var.administrator_password_version

  authentication {
    active_directory_auth_enabled = true
    password_auth_enabled         = local.password_auth
    tenant_id                     = data.azurerm_client_config.current.tenant_id
  }

  dynamic "high_availability" {
    for_each = var.high_availability_standby_zone == null ? [] : [var.high_availability_standby_zone]
    content {
      mode                      = "ZoneRedundant"
      standby_availability_zone = high_availability.value
    }
  }

  lifecycle {
    # Azure moves the primary between zones on a failover.
    ignore_changes = [zone, high_availability[0].standby_availability_zone]
  }
}

resource "azurerm_postgresql_flexible_server_database" "pathways" {
  name      = "pathways"
  server_id = azurerm_postgresql_flexible_server.this.id
  charset   = "UTF8"
  collation = "en_US.utf8"
}

# TLS on every connection, version 1.2 at least. These are Azure's defaults, set here so a change
# made in the portal shows up as drift.
resource "azurerm_postgresql_flexible_server_configuration" "require_secure_transport" {
  name      = "require_secure_transport"
  server_id = azurerm_postgresql_flexible_server.this.id
  value     = "on"
}

resource "azurerm_postgresql_flexible_server_configuration" "ssl_min_protocol_version" {
  name      = "ssl_min_protocol_version"
  server_id = azurerm_postgresql_flexible_server.this.id
  value     = "TLSv1.2"
}

resource "azurerm_postgresql_flexible_server_active_directory_administrator" "this" {
  count = var.entra_administrator == null ? 0 : 1

  server_name         = azurerm_postgresql_flexible_server.this.name
  resource_group_name = var.resource_group_name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  object_id           = var.entra_administrator.object_id
  principal_name      = var.entra_administrator.principal_name
  principal_type      = var.entra_administrator.principal_type
}

# With Entra authentication, the engine's identity is an Entra administrator of the server, the role
# the password administrator holds otherwise: the migrate job creates and alters the engine's tables.
resource "azurerm_postgresql_flexible_server_active_directory_administrator" "engine" {
  count = local.password_auth ? 0 : 1

  server_name         = azurerm_postgresql_flexible_server.this.name
  resource_group_name = var.resource_group_name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  object_id           = var.engine_identity.object_id
  principal_name      = var.engine_identity.principal_name
  principal_type      = "ServicePrincipal"
}
