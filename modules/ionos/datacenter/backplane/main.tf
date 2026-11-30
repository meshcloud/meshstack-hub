# The length of passwords IONOS has accepted before. Creating the user with a 32-character one failed
# with "Could not save user", which names no cause.
resource "random_password" "service_user" {
  length           = 16
  special          = true
  override_special = "!#%*()-_=+[]{}:?"
}

# Only contract administrators can create users and add them to groups, which the building block's
# pre-run script and its groups do.
resource "ionoscloud_user" "service_user" {
  first_name     = var.service_user_first_name
  last_name      = var.service_user_last_name
  email          = var.service_user_email
  password       = random_password.service_user.result
  administrator  = true
  force_sec_auth = false
  active         = true

  lifecycle {
    # Destroying the user reserves its email for good, see the backplane README.
    prevent_destroy = true
  }
}
