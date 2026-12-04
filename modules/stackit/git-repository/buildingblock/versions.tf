terraform {
  required_version = ">= 1.12.0"

  required_providers {
    external = {
      source  = "hashicorp/external"
      version = ">= 2.3.0, < 3"
    }
    forgejo = {
      source  = "svalabs/forgejo"
      version = ">= 1.3.0, < 2"
    }
    restapi = {
      source  = "Mastercard/restapi"
      version = ">= 3.0.0, < 4"
    }
    vault = {
      source  = "hashicorp/vault"
      version = ">= 5.12.0, < 6"
    }
  }
}
