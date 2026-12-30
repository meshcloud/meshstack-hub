output "platform_identifier" {
  value       = var.platform_identifier
  description = "Identifier of the created meshStack platform."
}

output "console_url" {
  value       = local.console_url
  description = "OCI Console page of the root compartment of the landing zones."
}

output "summary" {
  description = "Markdown summary shown in meshPanel after the run."
  value       = <<-EOT
    Platform `${var.platform_identifier}` of type `${module.compartment_integration.platform_type_name}` gives every meshStack project an OCI compartment.

    | Landing zone | Compartments go to |
    |---|---|
    | `${module.compartment_integration.landingzone_refs["cloud-native"].name}` | `${oci_identity_compartment.cloud_native.name}` / ${join(", ", [for env in var.environments : "`${env}`"])} by project tag `${var.environment_tag_key}` ([Open in OCI Console](${local.compartment_urls.cloud_native})) |
    | `${module.compartment_integration.landingzone_refs["sandbox"].name}` | `${oci_identity_compartment.sandbox.name}` ([Open in OCI Console](${local.compartment_urls.sandbox})) |

    The compartment building blocks sign in as `mesh-${var.platform_identifier}-compartment`, which may only manage compartments and policies below these compartments, and groups. ${var.audit_retention_days == null ? "" : "The tenancy keeps its audit log for ${var.audit_retention_days} days."}
    ${local.federate ? "\nUsers sign in through identity provider `${var.identity_provider.name}`, which creates their OCI user on first sign-in. To show it on the OCI Console sign-in page, add it to the identity provider rule of the OCI Console in the identity domain once." : ""}
  EOT
}
