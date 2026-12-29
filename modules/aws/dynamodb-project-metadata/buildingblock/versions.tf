terraform {
  required_version = ">= 1.12.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.12.0, < 7"
    }
    meshstack = {
      source  = "meshcloud/meshstack"
      version = ">= 0.29.3, < 0.30"
    }
  }
}
