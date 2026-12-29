output "compartment_id" {
  description = "OCID of the application compartment, the platform tenant ID of the meshStack tenant."
  value       = oci_identity_compartment.application.id
}

output "compartment_name" {
  description = "Name of the application compartment."
  value       = oci_identity_compartment.application.name
}

output "console_url" {
  description = "OCI Console page of the compartment."
  value       = local.console_url
}

output "group_names" {
  description = "Names of the IAM groups, keyed `readers`, `users` and `admins`."
  value       = { for key, group in oci_identity_group.this : key => group.name }
}

output "summary" {
  description = "Markdown summary shown in meshPanel after the run."
  value       = <<-EOT
    Compartment `${oci_identity_compartment.application.name}` ([Open in OCI Console](${local.console_url}))

    | Group | Members |
    |---|---|
    ${local.group_rows}

    Project members get the group of their highest meshStack role once they have signed in to OCI once.
  EOT
}
