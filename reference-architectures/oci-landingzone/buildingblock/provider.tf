# IAM changes go to the home region, which the region of this provider has to be.
provider "oci" {
  tenancy_ocid = var.oci_tenancy_ocid
  region       = var.oci_region
  user_ocid    = var.oci_user_ocid
  fingerprint  = var.oci_fingerprint
  private_key  = var.oci_private_key
}
