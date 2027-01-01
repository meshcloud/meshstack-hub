terraform {
  required_version = ">= 1.3.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.50.0, < 6"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = ">= 3.6.0, < 4"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.7.2, < 4"
    }
  }
}
