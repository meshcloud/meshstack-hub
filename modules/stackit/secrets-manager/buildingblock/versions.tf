terraform {
  required_version = ">= 1.12.0"

  required_providers {
    stackit = {
      source  = "stackitcloud/stackit"
      version = ">= 0.123.0, < 0.124"
    }
    external = {
      source  = "hashicorp/external"
      version = ">= 2.3.0, < 3"
    }
  }
}
