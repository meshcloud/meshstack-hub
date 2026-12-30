terraform {
  required_version = ">= 1.12.0"

  required_providers {
    http = {
      source  = "hashicorp/http"
      version = ">= 3.4.0, < 4"
    }
    meshstack = {
      source  = "meshcloud/meshstack"
      version = ">= 0.29.3, < 0.30"
    }
    oci = {
      source  = "oracle/oci"
      version = ">= 7.32.0, < 10"
    }
    tls = {
      source  = "hashicorp/tls"
      version = ">= 4.0.0, < 5"
    }
  }
}
