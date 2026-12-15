run "runner_image_sync_hub" {
  command = plan

  module {
    source = "./image-sync"
  }

  assert {
    condition     = length(output.unsynced) == 0
    error_message = "these manifests of runner release ${output.release} differ between GHCR and Docker Hub: ${jsonencode(output.unsynced)}"
  }
}
