
terraform {
  required_version = ">= 1.12.0"

  required_providers {
    meshstack = {
      source  = "meshcloud/meshstack"
      version = ">= 0.29.1, < 0.30"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.8.1, < 4"
    }
  }
}
