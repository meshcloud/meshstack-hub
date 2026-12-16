terraform {
  required_version = ">= 1.12.0"

  required_providers {
    meshstack = {
      source  = "meshcloud/meshstack"
      version = ">= 0.29.1, < 0.30"
    }
    http = {
      source  = "hashicorp/http"
      version = ">= 3.4, < 4.0.0"
    }
  }
}
