terraform {
  required_version = ">= 1.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.65.0, < 6"
    }

    azuread = {
      source  = "hashicorp/azuread"
      version = ">= 3.0.2, < 4"
    }

    github = {
      source  = "integrations/github"
      version = ">= 6.3.0, < 7"
    }

    random = {
      source  = "hashicorp/random"
      version = ">= 3.6.3, < 4"
    }

    time = {
      source  = "hashicorp/time"
      version = ">= 0.14.0, < 0.15"
    }
  }
}

