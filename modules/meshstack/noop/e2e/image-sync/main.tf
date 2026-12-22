# The runner release pushes every image to GHCR and Docker Hub at once, so both must serve the same digest.

locals {
  images = toset([
    "building-block-runner",
    "building-block-runner-cache",
    "run-controller",
    "tf-block-runner",
    "manual-block-runner",
    "github-block-runner",
    "gitlab-block-runner",
    "azure-devops-block-runner",
  ])
  release   = jsondecode(data.http.latest_release.response_body)
  tags      = toset([local.release.tag_name, "latest"])
  manifests = { for pair in setproduct(local.images, local.tags) : "${pair[0]}:${pair[1]}" => { image = pair[0], tag = pair[1] } }
  accept    = "application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json, application/vnd.oci.image.manifest.v1+json"

  digests = {
    for key in keys(local.manifests) : key => {
      ghcr       = lookup(data.http.ghcr[key].response_headers, "Docker-Content-Digest", "")
      docker_hub = lookup(data.http.docker_hub[key].response_headers, "Docker-Content-Digest", "")
    }
  }
}

variable "github_token" {
  description = "Any GitHub token. Without one, CI runners that share an IP hit the anonymous API rate limit."
  type        = string
  default     = null
  sensitive   = true
}

data "http" "latest_release" {
  url             = "https://api.github.com/repos/meshcloud/building-block-runner/releases/latest"
  request_headers = var.github_token == null ? {} : { Authorization = "Bearer ${var.github_token}" }

  lifecycle {
    postcondition {
      condition     = self.status_code == 200
      error_message = "GitHub answered ${self.status_code} for the latest runner release: ${self.response_body}"
    }
  }
}

data "http" "ghcr_token" {
  for_each = local.images
  url      = "https://ghcr.io/token?scope=repository:meshcloud/${each.key}:pull"
}

data "http" "docker_hub_token" {
  for_each = local.images
  url      = "https://auth.docker.io/token?service=registry.docker.io&scope=repository:meshcloud/${each.key}:pull"
}

data "http" "ghcr" {
  for_each = local.manifests
  url      = "https://ghcr.io/v2/meshcloud/${each.value.image}/manifests/${each.value.tag}"
  method   = "HEAD"
  request_headers = {
    Authorization = "Bearer ${jsondecode(data.http.ghcr_token[each.value.image].response_body).token}"
    Accept        = local.accept
  }
}

data "http" "docker_hub" {
  for_each = local.manifests
  url      = "https://registry-1.docker.io/v2/meshcloud/${each.value.image}/manifests/${each.value.tag}"
  method   = "HEAD"
  request_headers = {
    Authorization = "Bearer ${jsondecode(data.http.docker_hub_token[each.value.image].response_body).token}"
    Accept        = local.accept
  }
}

output "release" {
  value = local.release.tag_name
}

output "unsynced" {
  description = "The manifests whose digest on Docker Hub differs from GHCR."
  value = {
    for key, digest in local.digests : key => digest
    if digest.ghcr == "" || digest.docker_hub != digest.ghcr
  }
}
