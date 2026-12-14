terraform {
  required_version = ">= 1.12.0"

  required_providers {
    tls = {
      source  = "hashicorp/tls"
      version = ">= 4.0, < 5"
    }
    google = {
      source  = "hashicorp/google"
      version = ">= 8.0.0, < 9"
    }
    meshstack = {
      source  = "meshcloud/meshstack"
      version = ">= 0.29.1, < 0.30"
    }
    time = {
      source  = "hashicorp/time"
      version = ">= 0.14.0, < 0.15"
    }
  }
}
