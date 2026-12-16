terraform {
  required_version = ">= 1.12.0"

  required_providers {
    ionoscloud = {
      source  = "ionos-cloud/ionoscloud"
      version = ">= 6.7.44, < 7"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.6.0, < 4"
    }
  }
}
