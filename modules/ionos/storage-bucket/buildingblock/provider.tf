# The Cloud API calls sign in with IONOS_USERNAME and IONOS_PASSWORD from the meshStack integration.
# The Object Storage calls take an S3 key of the same user instead: an administrator's key acts as
# the contract, which owns every bucket of the region.
provider "ionoscloud" {
  s3_access_key = var.admin_s3_access_key
  s3_secret_key = var.admin_s3_secret_key
  s3_region     = var.region
}
