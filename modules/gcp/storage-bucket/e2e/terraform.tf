terraform {
  required_version = ">= 1.0"

  required_providers {
    meshstack = {
      source  = "meshcloud/meshstack"
      version = ">= 0.29.1, < 0.30"
    }
    google = {
      source  = "hashicorp/google"
      version = ">= 7.0, < 8"
    }
  }
}
