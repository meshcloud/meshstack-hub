terraform {
  required_version = ">= 1.12.0"

  required_providers {
    meshstack = {
      source  = "meshcloud/meshstack"
      version = ">= 0.29.1, < 0.30"
    }
    stackit = {
      source  = "stackitcloud/stackit"
      version = ">= 0.123.0, < 0.124"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.6.0, < 4"
    }
  }
}
