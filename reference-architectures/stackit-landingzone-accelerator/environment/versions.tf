terraform {
  required_version = ">= 1.12.0"

  required_providers {
    meshstack = {
      source  = "meshcloud/meshstack"
      version = ">= 0.29.0"
    }
  }
}

# Configured by the run's ephemeral API key from MESHSTACK_ENDPOINT and MESHSTACK_API_TOKEN.
provider "meshstack" {}
