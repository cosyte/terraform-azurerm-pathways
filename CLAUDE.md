# cosyte/terraform-azurerm-pathways

Our Terraform module that runs Cosyte Pathways on Azure Container Apps in a consumer's
subscription. The root composes the modules under `modules/`: `logs`, `identity`, `key_vault`,
`database`, `container_apps`, and the optional `storage` and `alarms`, each off by default. It
follows the AWS module's shape except where Azure itself differs.

@AGENTS.md

## Gate

The gate is written once, under `## The gate` in `AGENTS.md`: run it from the repo root, in that
order, on the versions `mise.toml` pins. No credentials exist here, and no session runs
`terraform plan` or `apply` against a subscription.

## Hazard: this module creates infrastructure that carries PHI

A consumer applies this module in their own cloud account to run an engine that moves PHI-bearing
messages. A wrong default (a public endpoint, an unencrypted volume, a broad role, logs that carry
message bodies) exposes patient data in someone else's account, and they may not notice. A green
gate does not show it: tests plan against mocks, so a default is only as safe as its review. Read
every changed default and every widened network rule in the diff, and say in the pull request why
it is safe.

## Rules

- A public MLLP intake is refused at plan unless it names its senders' ranges: an external load
  balancer with no ranges planned clean and opened the MLLP ports to every address (#1).
- A list of allowed ranges is refused by its total size, not only by each range: 231 ranges of
  `/8` or narrower opened the storage account as widely as `0.0.0.0/0` (#4).
- A new capability is off by default, and with it off the module plans what it planned before:
  storage and alarms each sit behind one switch (#4, #7).
- A token never enters plan or state: generate it with an ephemeral resource and write it through
  a write-only argument, as the health token is (#7).
- A count reads only values known at plan: the Key Vault private endpoint counted from a subnet id
  and `examples/complete` could not plan (#6).
- A shape the engine cannot run safely yet is a README alone, with no Terraform; `tests/run.sh`
  refuses any other file there, so nobody builds it believing it is supported (#6).
- Every run block plans against mocked providers, under `tests/run.sh`, which unsets every Azure
  credential variable: a test that can reach a subscription is worse than none (#1).
- A changed input, output or example is committed with the pages `scripts/docs.sh` rewrites: the
  docs check fails on a page that differs from the code (#5).
- Synthetic values only: no secret, subscription id or real hostname in any file (#1).
- We, not third person, and Cosyte with a capital C. The only compliance claim is that we sign
  Business Associate Agreements: never call software HIPAA compliant (#4).
