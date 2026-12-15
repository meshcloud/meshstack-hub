terraform {
  required_version = ">= 1.0"

  required_providers {
    meshstack = {
      source  = "meshcloud/meshstack"
      version = ">= 0.29.1, < 0.30"
    }
    tls = {
      source  = "hashicorp/tls"
      version = ">= 4.0.0, < 5"
    }
  }
}
