output "registry_name" {
  value       = ionoscloud_container_registry.this.name
  description = "Name of the registry."
}

output "registry_host" {
  value       = ionoscloud_container_registry.this.hostname
  description = "Host images are pushed to and pulled from, and `docker login` targets."
}

output "token_username" {
  value       = ionoscloud_container_registry_token.this.credentials[0].username
  description = "Username of the registry token that may push and pull every repository."
}

output "token_password" {
  value       = ionoscloud_container_registry_token.this.credentials[0].password
  sensitive   = true
  description = "Password of `token_username`."
}

output "docker_login" {
  value       = "docker login ${ionoscloud_container_registry.this.hostname} --username ${ionoscloud_container_registry_token.this.credentials[0].username} --password-stdin"
  description = "Command that signs Docker in to the registry, reading the token password from stdin."
}

output "summary" {
  description = "Markdown summary shown in meshPanel after the run."
  value       = <<-EOT
    Container registry `${ionoscloud_container_registry.this.name}` is ready at `${ionoscloud_container_registry.this.hostname}`.

    | | |
    |---|---|
    | Image path | `${ionoscloud_container_registry.this.hostname}/<image>:<tag>` |
    | Token | `${ionoscloud_container_registry_token.this.credentials[0].username}`, push and pull |
    | Sign in | `docker login ${ionoscloud_container_registry.this.hostname} --username ${ionoscloud_container_registry_token.this.credentials[0].username} --password-stdin` |

    The token password is the building block output *Token Password*.
  EOT
}
