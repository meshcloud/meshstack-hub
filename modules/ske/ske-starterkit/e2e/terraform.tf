terraform {
  required_version = ">= 1.11.0"

  required_providers {
    meshstack = {
      source  = "meshcloud/meshstack"
      version = ">= 0.29.1, < 0.30"
    }
    external = {
      source  = "hashicorp/external"
      version = ">= 2.3.0, < 3"
    }
  }
}
