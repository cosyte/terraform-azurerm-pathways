output "id" {
  description = "The PostgreSQL server's resource id."
  value       = azurerm_postgresql_flexible_server.this.id
}

output "name" {
  description = "The PostgreSQL server's name."
  value       = azurerm_postgresql_flexible_server.this.name
}

output "fqdn" {
  description = "The PostgreSQL server's host name, resolvable through the private DNS zone."
  value       = azurerm_postgresql_flexible_server.this.fqdn
}

output "database" {
  description = "The database the engine uses."
  value       = azurerm_postgresql_flexible_server_database.pathways.name
}

output "administrator_login" {
  description = "The password administrator's login, pathways_admin, with administrator_password_version. Null by default: the server has no password administrator."
  value       = local.administrator_login
}

output "database_user" {
  description = "The role the engine signs in as: engine_identity.principal_name by default, or pathways_admin with administrator_password_version."
  value       = local.database_user
}

output "database_url" {
  description = "The engine's database URL, postgres://<database_user>@<host>:5432/pathways. It never holds a password: with administrator_password_version, give the password and its version to the key_vault module as database_password and database_password_version, which writes the URL with the password into the vault through a write-only argument."
  value = format(
    "postgres://%s@%s:5432/%s",
    urlencode(local.database_user),
    azurerm_postgresql_flexible_server.this.fqdn,
    azurerm_postgresql_flexible_server_database.pathways.name,
  )
}
