terraform {
  required_version = ">= 1.0"

  required_providers {
    meshstack = {
      source  = "meshcloud/meshstack"
      version = ">= 0.29.1, < 0.30"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.64.0, < 6"
    }
    time = {
      source  = "hashicorp/time"
      version = ">= 0.14.0, < 0.15"
    }
  }
}
