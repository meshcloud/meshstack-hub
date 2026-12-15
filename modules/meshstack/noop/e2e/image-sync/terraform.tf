terraform {
  required_version = ">= 1.12.0"

  required_providers {
    http = {
      source  = "hashicorp/http"
      version = ">= 3.4, < 4.0.0"
    }
  }
}
