terraform {
  required_version = ">= 1.0"

  required_providers {
    meshstack = {
      source = "meshcloud/meshstack"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 3.0.0, < 4"
    }
    stackit = {
      source  = "stackitcloud/stackit"
      version = ">= 0.123.0, < 0.124"
    }
    vault = {
      source  = "hashicorp/vault"
      version = ">= 5.12.0, < 6"
    }
  }
}
