# database

A PostgreSQL flexible server with private access only (a delegated subnet and a private DNS zone),
TLS required at version 1.2 or later, an optional Entra administrator, an optional zone-redundant
standby, and the `pathways` database.

By default Microsoft Entra authentication is on and password authentication off: `engine_identity`
is made an Entra administrator of the server, and the `database_url` output signs in as it with no
password. No password exists, so the state holds none. The engine signs in with an Entra ID token
from the first release of Pathways after 0.0.8 on, with `auth: entra` in its `storage.postgres` block. For a password
instead, pass `administrator_password`, an
ephemeral value such as one read from your own Key Vault with an ephemeral
`azurerm_key_vault_secret`, and `administrator_password_version`. The password reaches the server
only through a write-only argument, and `database_url` still holds none: give the password and its
version to the `key_vault` module as `database_password` and `database_password_version`, which
writes the URL with the password through a write-only value.

To use it on its own:

```hcl
module "database" {
  source = "github.com/cosyte/terraform-azurerm-pathways//modules/database"

  name                = "pw-example"
  resource_group_name = "rg-pathways-example"
  location            = "eastus2"

  delegated_subnet_id = "<a subnet delegated to Microsoft.DBforPostgreSQL/flexibleServers>"
  private_dns_zone_id = "<a private DNS zone ending in .postgres.database.azure.com>"

  engine_identity = {
    object_id      = "<the engine's managed identity's principal id>"
    principal_name = "<its name>"
  }
}
```

Inputs are in [variables.tf](variables.tf) and outputs in [outputs.tf](outputs.tf). Its tests are
in [tests/](tests), run by `tests/run.sh` at the repo root.
