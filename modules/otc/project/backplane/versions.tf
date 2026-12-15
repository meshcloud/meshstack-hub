terraform {
  required_version = ">= 1.12.0"

  required_providers {
    opentelekomcloud = {
      source  = "opentelekomcloud/opentelekomcloud"
      version = ">= 1.37.0, < 2"
    }
    http = {
      source  = "hashicorp/http"
      version = ">= 3.4.0, < 4"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.6.0, < 4"
    }
  }
}
