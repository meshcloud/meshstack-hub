terraform {
  required_version = ">= 1.12.0"

  required_providers {
    ovh = {
      source  = "ovh/ovh"
      version = ">= 2.22.0, < 3.0.0" # ovh_cloud_storage_object_bucket
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.6.0, < 4.0.0"
    }
  }
}
