terraform {
  required_version = ">= 1.0"

  required_providers {
    meshstack = {
      source  = "meshcloud/meshstack"
      version = ">= 0.29.1, < 0.30"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.0.0, < 6"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = ">= 3.8, < 4"
    }
  }
}
