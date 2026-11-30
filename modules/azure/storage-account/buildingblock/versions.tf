terraform {
  required_version = ">= 1.12.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.64, < 5"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = ">= 3.8, < 4"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.8, < 4"
    }
  }
}

