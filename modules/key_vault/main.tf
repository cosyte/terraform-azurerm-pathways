data "azurerm_client_config" "current" {}

locals {
  # The secret the apps read the database URL from: the one this module writes, or one you put in
  # the vault yourself for a server you already run.
  create_database_url_secret = var.existing_database_url_secret_name == null
  database_url_secret        = coalesce(var.existing_database_url_secret_name, "database-url")

  # With a database password, the URL is written only through the secret's write-only value, with the
  # password put after the user. urlencode writes a space as "+", which a URL's user part reads as a
  # plus sign, so a space becomes %20; a "+" in the password is already %2B. Without a password, the
  # URL holds none and is written as the secret's value.
  database_password_url = var.database_password_version == null ? null : replace(
    var.database_url,
    "/^(postgres(?:ql)?://[^:@/]+)@/",
    "$${1}:${replace(urlencode(var.database_password), "+", "%20")}@",
  )
}

resource "azurerm_key_vault" "this" {
  name                          = "kv-${var.name}"
  resource_group_name           = var.resource_group_name
  location                      = var.location
  tenant_id                     = data.azurerm_client_config.current.tenant_id
  sku_name                      = "standard"
  rbac_authorization_enabled    = true
  purge_protection_enabled      = true
  soft_delete_retention_days    = var.soft_delete_retention_days
  public_network_access_enabled = var.public_network_access_enabled
  tags                          = var.tags

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
    ip_rules       = var.allowed_ip_ranges
  }
}

resource "azurerm_private_endpoint" "key_vault" {
  # With the public endpoint closed, the subnet is required (the plan refuses a vault nothing could
  # reach), so the count is known even while the subnet's id is not, as when the subnet is created in
  # the same apply.
  count = var.public_network_access_enabled ? (var.private_endpoint_subnet_id == null ? 0 : 1) : 1

  name                = "pe-kv-${var.name}"
  resource_group_name = var.resource_group_name
  location            = var.location
  subnet_id           = var.private_endpoint_subnet_id
  tags                = var.tags

  private_service_connection {
    name                           = "kv-${var.name}"
    private_connection_resource_id = azurerm_key_vault.this.id
    subresource_names              = ["vault"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "vault"
    private_dns_zone_ids = [var.private_dns_zone_id]
  }
}

# The apps and the jobs read secrets, nothing more.
resource "azurerm_role_assignment" "identity_secrets_user" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = var.secrets_reader_principal_id
  principal_type       = "ServicePrincipal"
}

# Whoever applies writes the database-url secret.
resource "azurerm_role_assignment" "deployer_secrets_officer" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_key_vault_secret" "database_url" {
  count = local.create_database_url_secret ? 1 : 0

  name         = local.database_url_secret
  key_vault_id = azurerm_key_vault.this.id
  content_type = "text/plain"
  tags         = var.tags

  value            = var.database_password_version == null ? var.database_url : null
  value_wo         = local.database_password_url
  value_wo_version = var.database_password_version

  depends_on = [azurerm_role_assignment.deployer_secrets_officer, azurerm_private_endpoint.key_vault]
}

# Who reads which secret: Key Vault's audit log, kept with the engine's logs.
resource "azurerm_monitor_diagnostic_setting" "key_vault" {
  name                       = "audit"
  target_resource_id         = azurerm_key_vault.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category_group = "audit"
  }
}
