terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.12.0, < 7"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.0.0, < 4"
    }
  }
}
