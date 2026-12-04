terraform {
  required_version = ">= 1.12.0"

  required_providers {
    stackit = {
      source  = "stackitcloud/stackit"
      version = ">= 0.123.0, < 0.124"
    }
    http = {
      source  = "hashicorp/http"
      version = ">= 3.4.0, < 4"
    }
  }
}
