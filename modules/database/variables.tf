variable "name" {
  description = "Short name the server's name is built from (psql-<name>): 3 to 16 lowercase letters, digits and hyphens, starting with a letter. The server name is global in Azure, so pick one nobody else uses."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,14}[a-z0-9]$", var.name)) && !strcontains(var.name, "--")
    error_message = "name must be 3 to 16 lowercase letters, digits and single hyphens, starting with a letter and not ending with a hyphen."
  }
}

variable "resource_group_name" {
  description = "The existing resource group the server is created in."
  type        = string
}

variable "location" {
  description = "The Azure region, such as eastus2."
  type        = string
}

variable "tags" {
  description = "Tags added to the server."
  type        = map(string)
  default     = {}
}

variable "delegated_subnet_id" {
  description = "A subnet delegated to Microsoft.DBforPostgreSQL/flexibleServers. The server has private access only."
  type        = string
}

variable "private_dns_zone_id" {
  description = "A private DNS zone whose name ends in .postgres.database.azure.com, linked to the virtual network."
  type        = string

  validation {
    condition     = can(regex("(?i)\\.postgres\\.database\\.azure\\.com$", var.private_dns_zone_id))
    error_message = "private_dns_zone_id must be a private DNS zone whose name ends in .postgres.database.azure.com."
  }
}

variable "postgres_version" {
  description = "The PostgreSQL major version."
  type        = string
  default     = "16"
}

variable "sku_name" {
  description = "The server's SKU."
  type        = string
  default     = "GP_Standard_D2ds_v5"
}

variable "storage_mb" {
  description = "The server's storage in MB."
  type        = number
  default     = 32768
}

variable "backup_retention_days" {
  description = "How long backups are kept: 7 to 35 days."
  type        = number
  default     = 35

  validation {
    condition     = var.backup_retention_days >= 7 && var.backup_retention_days <= 35
    error_message = "backup_retention_days must be from 7 to 35."
  }
}

variable "geo_redundant_backup_enabled" {
  description = "Keep backups in the paired region as well."
  type        = bool
  default     = false
}

variable "zone" {
  description = "The availability zone of the primary. Null lets Azure choose."
  type        = string
  default     = null
}

variable "high_availability_standby_zone" {
  description = "The availability zone of a zone-redundant standby. Null creates no standby."
  type        = string
  default     = null
}

variable "entra_administrator" {
  description = "A Microsoft Entra principal made an administrator of the server, such as a group of the people who run it. Null makes none. Entra authentication is on either way."
  type = object({
    object_id      = string
    principal_name = string
    principal_type = string
  })
  default = null

  validation {
    condition     = var.entra_administrator == null || contains(["User", "Group", "ServicePrincipal"], try(var.entra_administrator.principal_type, ""))
    error_message = "entra_administrator.principal_type must be User, Group or ServicePrincipal."
  }
}

variable "engine_identity" {
  description = "The managed identity the engine and the migrate job run as: its principal id and its name. By default it is made a Microsoft Entra administrator of the server, and the database URL signs in as it with no password. Required unless administrator_password_version is set."
  type = object({
    object_id      = string
    principal_name = string
  })
  default = null

  validation {
    condition     = var.engine_identity != null || var.administrator_password_version != null
    error_message = "Set engine_identity, so the engine signs in with Microsoft Entra ID, or administrator_password_version with administrator_password, for a password: the engine needs one way to sign in to the server."
  }
}

variable "administrator_password" {
  description = "The password of the server's password administrator, pathways_admin, as an ephemeral value: read it from your own Key Vault with an ephemeral azurerm_key_vault_secret and pass its value. It reaches the server only through a write-only argument, so neither the plan nor the state holds it. Null, the default, keeps password authentication off. Set with administrator_password_version."
  type        = string
  default     = null
  ephemeral   = true
  sensitive   = true
}

variable "administrator_password_version" {
  description = "Turns password authentication on beside Microsoft Entra ID, and the engine then signs in with administrator_password. Terraform writes the password to the server only when this number changes, so raise it after you change the secret. Null, the default, keeps password authentication off."
  type        = number
  default     = null

  validation {
    condition     = var.administrator_password_version == null || try(var.administrator_password_version >= 1 && floor(var.administrator_password_version) == var.administrator_password_version, false)
    error_message = "administrator_password_version must be a whole number, 1 or more: the password is written again only when it changes."
  }

  validation {
    condition     = (var.administrator_password_version == null) == (var.administrator_password == null)
    error_message = "Set administrator_password and administrator_password_version together, or neither: the version turns password authentication on and the password is what it writes."
  }
}
