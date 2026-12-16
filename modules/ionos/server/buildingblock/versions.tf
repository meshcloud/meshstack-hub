terraform {
  required_version = ">= 1.12.0"

  required_providers {
    ionoscloud = {
      source  = "ionos-cloud/ionoscloud"
      version = ">= 6.7.0, < 7"
    }
    tls = {
      source  = "hashicorp/tls"
      version = ">= 4.0.0, < 5"
    }
  }
}
