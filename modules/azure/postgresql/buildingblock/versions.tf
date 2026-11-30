terraform {
  required_version = ">= 1.12.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.46.0, < 5"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.7.1, < 4"
    }
  }
}
