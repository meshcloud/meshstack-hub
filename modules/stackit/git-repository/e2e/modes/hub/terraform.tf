terraform {
  required_version = ">= 1.12.0"

  required_providers {
    meshstack = {
      source = "meshcloud/meshstack"
    }
    stackit = {
      source  = "stackitcloud/stackit"
      version = ">= 0.123.0, < 0.125"
    }
    vault = {
      source  = "hashicorp/vault"
      version = ">= 5.12.0, < 6"
    }
  }
}
