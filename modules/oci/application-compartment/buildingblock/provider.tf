terraform {
  required_version = ">= 1.3.0"

  required_providers {
    meshstack = {
      source  = "meshcloud/meshstack"
      version = ">= 0.29.1, < 0.30"
    }
    oci = {
      source  = "oracle/oci"
      version = ">= 7.32.0, < 10"
    }
  }
}

provider "oci" {
  tenancy_ocid = var.tenancy_ocid
}
