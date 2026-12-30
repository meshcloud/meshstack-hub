output "user_ocid" {
  description = "OCID of the user the building block signs in as."
  value       = oci_identity_user.this.id
  depends_on  = [time_sleep.wait_for_iam]
}

output "fingerprint" {
  description = "Fingerprint of the user's API key."
  value       = oci_identity_api_key.this.fingerprint
  depends_on  = [time_sleep.wait_for_iam]
}

output "private_key" {
  description = "PEM private key of the user's API key."
  value       = tls_private_key.this.private_key_pem
  sensitive   = true
  depends_on  = [time_sleep.wait_for_iam]
}
