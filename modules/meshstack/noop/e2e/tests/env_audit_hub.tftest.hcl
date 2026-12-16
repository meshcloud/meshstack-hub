run "env_audit_hub" {
  module {
    source = "./env-audit"
  }

  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "env-audit building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition = try(length(setsubtract(
      toset(jsondecode(jsondecode(meshstack_building_block.this.status.outputs["prerun_env_keys"].value))),
      toset(jsondecode(file("${path.root}/allowed_env_keys.expected.json")))
    )) == 0, false)
    error_message = "Unexpected prerun environment variables detected: ${try(jsondecode(meshstack_building_block.this.status.outputs["prerun_env_keys"].value), "no such output")}"
  }

  assert {
    # apply-time adds OpenTofu plugin protocol vars not present at prerun
    condition = try(length(setsubtract(
      toset(jsondecode(jsondecode(meshstack_building_block.this.status.outputs["apply_env_keys"].value))),
      setunion(
        toset(jsondecode(file("${path.root}/allowed_env_keys.expected.json"))),
        toset([
          "PLUGIN_CLIENT_CERT",
          "PLUGIN_MAX_PORT",
          "PLUGIN_MIN_PORT",
          "PLUGIN_PROTOCOL_VERSIONS",
          "TF_APPEND_USER_AGENT",
          "TF_PLUGIN_MAGIC_COOKIE"
        ])
      )
    )) == 0, false)
    error_message = "Unexpected apply-time environment variables detected: ${try(jsondecode(meshstack_building_block.this.status.outputs["apply_env_keys"].value), "no such output")}"
  }
}
