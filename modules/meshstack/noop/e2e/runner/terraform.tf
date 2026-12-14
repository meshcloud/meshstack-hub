terraform {
  required_version = ">= 1.12.0"

  required_providers {
    meshstack = {
      source  = "meshcloud/meshstack"
      version = ">= 0.29.1, < 0.30"
    }
    google = {
      source  = "hashicorp/google"
      version = ">= 7.0, < 9"
    }
    tls = {
      source  = "hashicorp/tls"
      version = ">= 4.0, < 5"
    }
    http = {
      source  = "hashicorp/http"
      version = ">= 3.4, < 4.0.0"
    }
  }
}
