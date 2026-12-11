terraform {
  required_version = ">= 1.3.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.51.0, < 6"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = ">= 3.6.0, < 4"
    }
    time = {
      source  = "hashicorp/time"
      version = ">= 0.14.0, < 0.15"
    }
  }
}
