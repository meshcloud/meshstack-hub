terraform {
  required_version = ">= 1.12.0"

  required_providers {
    github = {
      source  = "integrations/github"
      version = ">= 6.5.0, < 7"
    }

    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.35.1, < 4"
    }

    time = {
      source  = "hashicorp/time"
      version = ">= 0.14.0, < 0.15"
    }
  }
}
