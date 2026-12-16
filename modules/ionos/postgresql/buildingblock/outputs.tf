output "cluster_id" {
  value       = ionoscloud_pg_cluster_v2.this.id
  description = "ID of the DBaaS PostgreSQL cluster."
}

output "host" {
  value       = ionoscloud_pg_cluster_v2.this.dns_name
  description = "DNS name of the cluster. It resolves to `ip_address`, which only the LAN reaches, and matches the cluster's TLS certificate."
}

output "ip_address" {
  value       = local.host_ip
  description = "Private IP address of the cluster in the LAN."
}

output "port" {
  value       = 5432
  description = "Port the cluster listens on."
}

output "lan_id" {
  value       = local.lan_id
  description = "ID of the private LAN the cluster is in. Servers connect to the cluster through a NIC in it."
}

output "postgres_version" {
  value       = var.postgres_version
  description = "PostgreSQL major version the cluster runs."
}

output "database" {
  value       = var.database_name
  description = "Name of the database clients connect to."
}

output "admin_username" {
  value       = var.admin_username
  description = "Name of the user that owns the database."
}

output "admin_password" {
  value       = random_password.admin.result
  sensitive   = true
  description = "Password of `admin_username`."
}

output "summary" {
  description = "Markdown summary shown in meshPanel after the run."
  value       = <<-EOT
    `${var.name}` is a single-node PostgreSQL ${var.postgres_version} cluster with ${var.cores} ${var.cores == 1 ? "core" : "cores"}, ${var.ram} GB memory and ${var.storage_size} GB storage.

    | | |
    |---|---|
    | Host | `${ionoscloud_pg_cluster_v2.this.dns_name}` |
    | IP address | `${local.host_ip}` in LAN `${local.lan_id}` |
    | Port | `5432` |
    | Database | `${var.database_name}` |
    | User | `${var.admin_username}` |

    The cluster has no public endpoint. Connect from a server in this datacenter with a NIC in LAN `${local.lan_id}` and an address in the cluster's subnet `${cidrhost(local.ip_address, 0)}/${split("/", local.ip_address)[1]}`, for example with `psql "host=${ionoscloud_pg_cluster_v2.this.dns_name} dbname=${var.database_name} user=${var.admin_username} sslmode=require"`. The password is in this building block's outputs.
  EOT
}
