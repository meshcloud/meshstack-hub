terraform {
  required_version = ">= 1.12.0"

  required_providers {
    stackit = {
      source  = "stackitcloud/stackit"
      version = ">= 0.123.0, < 0.124"
    }
    restapi = {
      source  = "Mastercard/restapi"
      version = ">= 3.0.0, < 4"
    }
    external = {
      source  = "hashicorp/external"
      version = ">= 2.3.0, < 3"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5.0, < 4"
    }
    vault = {
      source  = "hashicorp/vault"
      version = ">= 5.12.0, < 6"
    }
  }
}
