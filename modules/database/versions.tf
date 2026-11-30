terraform {
  # 1.11 for the write-only argument that takes the administrator password, and the ephemeral output
  # that carries a URL with it, so neither the plan nor the state holds a password.
  required_version = ">= 1.11.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.42.0, < 5.0.0"
    }
  }
}
