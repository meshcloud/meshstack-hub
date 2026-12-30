terraform {
  required_version = ">= 1.12.0"

  required_providers {
    oci = {
      source  = "oracle/oci"
      version = ">= 7.32.0, < 10"
    }
    time = {
      source  = "hashicorp/time"
      version = ">= 0.14.0, < 0.15"
    }
    tls = {
      source  = "hashicorp/tls"
      version = ">= 4.0.0, < 5"
    }
  }
}
