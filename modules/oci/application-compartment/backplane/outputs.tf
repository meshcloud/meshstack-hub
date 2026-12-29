output "user_ocid" {
  description = "OCID of the user the building block signs in as."
  value       = oci_identity_user.this.id
}

output "fingerprint" {
  description = "Fingerprint of the user's API key."
  value       = oci_identity_api_key.this.fingerprint
}

output "private_key" {
  description = "PEM private key of the user's API key."
  value       = tls_private_key.this.private_key_pem
  sensitive   = true
}
