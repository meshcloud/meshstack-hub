terraform {
  required_version = ">= 1.12.0"

  required_providers {
    meshstack = {
      source  = "meshcloud/meshstack"
      version = ">= 0.29.1, < 0.30"
    }
    time = {
      source  = "hashicorp/time"
      version = ">= 0.14.0, < 0.15"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.6.0, < 4"
    }
  }
}
