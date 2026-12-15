output "platform_identifier" {
  value       = var.platform_identifier
  description = "Identifier of the created meshStack platform."
}

output "dcd_url" {
  value       = "https://dcd.ionos.com"
  description = "The Data Center Designer, where project users sign in."
}

output "summary" {
  description = "Summary of what this reference architecture created."
  value = templatefile("${path.module}/SUMMARY.md.tftpl", {
    platform_identifier    = var.platform_identifier
    landingzone_name       = module.datacenter_integration.landingzone_ref.name
    platform_type          = module.datacenter_integration.platform_type_name
    location               = var.ionos_location
    administrator          = var.ionos_username
    datacenter_name_prefix = var.datacenter_name_prefix
  })
}
