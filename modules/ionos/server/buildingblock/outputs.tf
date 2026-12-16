output "public_ip" {
  value       = ionoscloud_server.this.primary_ip
  description = "Public IP the VM is reachable on over SSH."
}

output "ssh_username" {
  value       = var.ssh_username
  description = "Login user for the VM, as the IONOS image sets it up."
}

output "ssh_command" {
  value       = "ssh ${var.ssh_username}@${ionoscloud_server.this.primary_ip}"
  description = "Ready-to-use SSH command once the generated private key is on disk (see ssh_private_key)."
}

output "ssh_private_key" {
  value       = tls_private_key.ssh.private_key_openssh
  sensitive   = true
  description = "Generated OpenSSH private key to log into the VM. Save it to a file, chmod 600, and pass it with ssh -i."
}

locals {
  # IONOS documents no deep link to a single server, so this opens the DCD itself.
  server_url = "https://dcd.ionos.com/latest/"
}

output "server_url" {
  value       = local.server_url
  description = "Data Center Designer, where the server shows in its datacenter."
}

output "server_id" {
  value       = ionoscloud_server.this.id
  description = "ID of the IONOS server."
}

output "summary" {
  description = "Markdown summary shown in meshPanel after the run."
  value       = <<-EOT
    Your ${var.cores} vCPU / ${var.ram_gb} GB VM `${var.name}` is up at `${ionoscloud_server.this.primary_ip}`
    ([Open in Data Center Designer](${local.server_url})).

    Log in with the generated key (from the *SSH Private Key* output):

    ```sh
    # save the SSH Private Key output to a file first
    chmod 600 id_vm
    ssh -i id_vm ${var.ssh_username}@${ionoscloud_server.this.primary_ip}
    ```
  EOT
}
