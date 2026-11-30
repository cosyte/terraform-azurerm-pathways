# Plan-only tests of the database module used on its own, against mocked providers: no Azure
# account, no credentials. Every id and name below is synthetic.

mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000001"
      object_id       = "00000000-0000-0000-0000-000000000002"
      subscription_id = "00000000-0000-0000-0000-000000000003"
    }
  }
}

variables {
  name                = "pw-example"
  resource_group_name = "rg-example"
  location            = "eastus2"

  delegated_subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/virtualNetworks/vnet-example/subnets/snet-postgres"
  private_dns_zone_id = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/privateDnsZones/example.postgres.database.azure.com"

  engine_identity = {
    object_id      = "00000000-0000-0000-0000-000000000006"
    principal_name = "id-pw-example"
  }
}

run "defaults_are_private_and_encrypted_in_transit" {
  command = plan

  assert {
    condition     = azurerm_postgresql_flexible_server.this.name == "psql-pw-example"
    error_message = "The server must be named from name."
  }

  assert {
    condition     = azurerm_postgresql_flexible_server.this.public_network_access_enabled == false
    error_message = "The PostgreSQL server must have no public network access."
  }

  assert {
    condition     = azurerm_postgresql_flexible_server.this.authentication[0].active_directory_auth_enabled
    error_message = "Microsoft Entra authentication must be on for the PostgreSQL server."
  }

  assert {
    condition     = azurerm_postgresql_flexible_server_configuration.require_secure_transport.value == "on"
    error_message = "The PostgreSQL server must require TLS."
  }

  assert {
    condition     = azurerm_postgresql_flexible_server_configuration.ssl_min_protocol_version.value == "TLSv1.2"
    error_message = "The PostgreSQL server must refuse TLS below 1.2."
  }

  assert {
    condition     = length(azurerm_postgresql_flexible_server_active_directory_administrator.this) == 0
    error_message = "No Entra administrator is created unless one is named."
  }

  assert {
    condition     = azurerm_postgresql_flexible_server.this.backup_retention_days == 35
    error_message = "Backups must be kept 35 days by default."
  }

  assert {
    condition     = length(azurerm_postgresql_flexible_server.this.high_availability) == 0
    error_message = "No standby is created unless a standby zone is named."
  }

  assert {
    condition     = output.database == "pathways"
    error_message = "The database must be the one the engine uses."
  }
}

run "defaults_to_entra_authentication_with_no_password" {
  command = plan

  assert {
    condition     = azurerm_postgresql_flexible_server.this.authentication[0].password_auth_enabled == false
    error_message = "Password authentication must be off unless a password is given."
  }

  assert {
    condition     = azurerm_postgresql_flexible_server.this.administrator_password == null && azurerm_postgresql_flexible_server.this.administrator_password_wo_version == null
    error_message = "With Entra authentication the server must be given no password."
  }

  assert {
    condition     = output.administrator_login == null
    error_message = "With Entra authentication there is no password administrator."
  }

  assert {
    condition     = azurerm_postgresql_flexible_server_active_directory_administrator.engine[0].object_id == var.engine_identity.object_id && azurerm_postgresql_flexible_server_active_directory_administrator.engine[0].principal_name == "id-pw-example" && azurerm_postgresql_flexible_server_active_directory_administrator.engine[0].principal_type == "ServicePrincipal"
    error_message = "The engine's identity must be an Entra administrator of the server, so it can sign in with no password."
  }

  assert {
    condition     = output.database_user == "id-pw-example"
    error_message = "The engine must sign in as its identity."
  }
}

run "a_password_reaches_the_server_only_through_a_write_only_argument" {
  command = plan

  variables {
    engine_identity                = null
    administrator_password         = "invented-example-password"
    administrator_password_version = 3
  }

  assert {
    condition     = azurerm_postgresql_flexible_server.this.authentication[0].password_auth_enabled && azurerm_postgresql_flexible_server.this.authentication[0].active_directory_auth_enabled
    error_message = "With a password, password and Entra authentication must both be on."
  }

  assert {
    condition     = azurerm_postgresql_flexible_server.this.administrator_login == "pathways_admin" && output.administrator_login == "pathways_admin" && output.database_user == "pathways_admin"
    error_message = "With a password the engine must sign in as the password administrator."
  }

  assert {
    condition     = azurerm_postgresql_flexible_server.this.administrator_password == null && azurerm_postgresql_flexible_server.this.administrator_password_wo_version == 3
    error_message = "The password must reach the server only through the write-only argument, written again when password_version changes."
  }

  assert {
    condition     = length(azurerm_postgresql_flexible_server_active_directory_administrator.engine) == 0
    error_message = "With a password the engine's identity needs no Entra administrator role."
  }
}

run "refuses_no_way_for_the_engine_to_sign_in" {
  command = plan

  variables {
    engine_identity = null
  }

  expect_failures = [var.engine_identity]
}

run "refuses_a_password_version_with_no_password" {
  command = plan

  variables {
    administrator_password_version = 1
  }

  expect_failures = [var.administrator_password_version]
}

run "refuses_a_password_with_no_version" {
  command = plan

  variables {
    administrator_password = "invented-example-password"
  }

  expect_failures = [var.administrator_password_version]
}

run "entra_administrator_and_standby_when_named" {
  command = plan

  variables {
    entra_administrator = {
      object_id      = "00000000-0000-0000-0000-000000000004"
      principal_name = "pathways-db-admins"
      principal_type = "Group"
    }
    zone                           = "1"
    high_availability_standby_zone = "2"
  }

  assert {
    condition     = azurerm_postgresql_flexible_server_active_directory_administrator.this[0].principal_name == "pathways-db-admins"
    error_message = "The named Entra administrator must be created."
  }

  assert {
    condition     = azurerm_postgresql_flexible_server.this.high_availability[0].mode == "ZoneRedundant" && azurerm_postgresql_flexible_server.this.high_availability[0].standby_availability_zone == "2"
    error_message = "A named standby zone must make the server zone redundant."
  }
}

run "refuses_a_backup_retention_under_7_days" {
  command = plan

  variables {
    backup_retention_days = 6
  }

  expect_failures = [var.backup_retention_days]
}

run "refuses_a_dns_zone_that_is_not_for_postgres" {
  command = plan

  variables {
    private_dns_zone_id = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/privateDnsZones/privatelink.vaultcore.azure.net"
  }

  expect_failures = [var.private_dns_zone_id]
}

run "refuses_an_unknown_entra_principal_type" {
  command = plan

  variables {
    entra_administrator = {
      object_id      = "00000000-0000-0000-0000-000000000004"
      principal_name = "pathways-db-admins"
      principal_type = "Robot"
    }
  }

  expect_failures = [var.entra_administrator]
}
