# Signs in with the API key of an OCI user, which the definition passes as OCI_USER_OCID,
# OCI_FINGERPRINT and OCI_PRIVATE_KEY environment variables.
provider "oci" {
  tenancy_ocid = var.tenancy_ocid
  region       = var.region
}
