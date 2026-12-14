terraform {
  required_version = ">= 1.12.0"

  required_providers {
    stackit = {
      source  = "stackitcloud/stackit"
      version = ">= 0.123.0, < 0.125"
    }
    tls = {
      source  = "hashicorp/tls"
      version = ">= 4.0.0, < 5"
    }
  }
}
