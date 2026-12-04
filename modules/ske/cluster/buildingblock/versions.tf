terraform {
  required_version = ">= 1.12.0"

  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 3.0.0, < 4"
    }
    stackit = {
      source = "stackitcloud/stackit"
      # 0.113 is the first release with the ephemeral SKE kubeconfig.
      version = ">= 0.123.0, < 0.124"
    }
    vault = {
      source  = "hashicorp/vault"
      version = ">= 5.12.0, < 6"
    }
  }
}
