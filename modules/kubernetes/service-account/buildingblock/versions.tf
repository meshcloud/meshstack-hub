terraform {
  required_version = ">= 1.11.0"

  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.38, < 3"
    }
    vault = {
      source  = "hashicorp/vault"
      version = ">= 5.12.0, < 6"
    }
  }
}
