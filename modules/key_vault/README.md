# key_vault

A Key Vault with RBAC authorization, purge protection and a deny-by-default network rule, a private
endpoint when you name a subnet for it, the engine's database URL as the `database-url` secret, Key
Vault Secrets User for the principal that reads the secrets, Key Vault Secrets Officer for whoever
applies (Terraform writes the secret), and the vault's audit log sent to a Log Analytics workspace.

The plan refuses a vault nothing could reach: set `private_endpoint_subnet_id` and
`private_dns_zone_id` (recommended), or `public_network_access_enabled = true` with
`allowed_ip_ranges`.

The root module calls it with the identity, workspace and database URL it creates. To use it on its
own:

```hcl
module "key_vault" {
  source = "github.com/cosyte/terraform-azurerm-pathways//modules/key_vault"

  name                = "pw-example"
  resource_group_name = "rg-pathways-example"
  location            = "eastus2"

  private_endpoint_subnet_id = "<a subnet for private endpoints>"
  private_dns_zone_id        = "<the privatelink.vaultcore.azure.net zone>"

  secrets_reader_principal_id = "<the principal id of the identity the engine runs as>"
  log_analytics_workspace_id  = "<a Log Analytics workspace id>"
  database_url                = "<postgres://user@host:5432/database, with no password>"
}
```

`database_url_secret_id` is ready only once the reader holds its role, so pass it to whatever reads
the secret.

`database_url` is written as the secret's value, so it is in the Terraform state: pass a URL with no
password in it, as the `database` module's `database_url` output is. When the server needs a
password, pass it as `database_password`, an ephemeral value, with `database_password_version`. The
module puts the password into the URL after the user and writes the result through the secret's
write-only value, so neither the plan nor the state holds it. Raise the version after the password
changes.

For a PostgreSQL server you already run, pass `existing_database_url_secret_name` in place of
`database_url`: the name of a secret you put in the vault yourself, holding the URL. The module then
writes no secret and never sees the URL, and `database_url_secret_id` names your secret.

Inputs are in [variables.tf](variables.tf) and outputs in [outputs.tf](outputs.tf). Its tests are
in [tests/](tests), run by `tests/run.sh` at the repo root.
