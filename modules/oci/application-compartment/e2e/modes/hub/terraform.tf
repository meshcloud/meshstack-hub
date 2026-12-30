terraform {
  required_version = ">= 1.12.0"

  required_providers {
    meshstack = {
      source = "meshcloud/meshstack"
    }
    oci = {
      source  = "oracle/oci"
      version = ">= 7.32.0, < 10"
    }
  }
}
