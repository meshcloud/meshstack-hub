output "username" {
  value       = ionoscloud_user.service_user.email
  description = "Username (email) of the IONOS Cloud user the building blocks authenticate as."
}

output "password" {
  value       = random_password.service_user.result
  sensitive   = true
  description = "Password of the IONOS Cloud user the building blocks authenticate as."
}
