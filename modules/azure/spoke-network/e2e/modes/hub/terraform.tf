terraform {
  required_version = ">= 1.11.0"

  required_providers {
    meshstack = {
      source = "meshcloud/meshstack"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.37.0, < 6"
    }
    time = {
      source  = "hashicorp/time"
      version = ">= 0.14.0, < 0.15"
    }
  }
}
