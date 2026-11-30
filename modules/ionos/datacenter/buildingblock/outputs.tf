output "datacenter_id" {
  value       = ionoscloud_datacenter.this.id
  description = "ID of the datacenter, the platform tenant ID of the meshStack tenant."
}

output "datacenter_name" {
  value       = ionoscloud_datacenter.this.name
  description = "Name of the datacenter."
}

output "dcd_url" {
  value       = "https://dcd.ionos.com/latest/"
  description = "Where project users sign in to the Data Center Designer."
}

locals {
  # Built outside the heredoc: template directives inside `<<-EOT` throw off its indentation
  # stripping, which indents these lines into a code block.
  summary_role_rows = join("\n", [
    for role, members in local.members : "| ${role} | `${ionoscloud_group.this[role].name}` | ${length(members)} |"
  ])
}

output "summary" {
  description = "Markdown summary shown in meshPanel after the run."
  value       = <<-EOT
    # IONOS Cloud datacenter `${ionoscloud_datacenter.this.name}`

    Datacenter ID: `${ionoscloud_datacenter.this.id}` in `${ionoscloud_datacenter.this.location}`.

    | meshStack role | IONOS Cloud group | Members |
    |---|---|---|
    ${local.summary_role_rows}

    Sign in to the [Data Center Designer](https://dcd.ionos.com/latest/) with your email address.
    On your first sign-in, choose **Forgot password** to set your password: meshStack created your
    IONOS Cloud user with one nobody knows.
  EOT
}
