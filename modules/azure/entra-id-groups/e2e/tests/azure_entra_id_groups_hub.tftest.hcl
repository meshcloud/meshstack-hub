run "azure_entra_id_groups_hub" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "azure/entra-id-groups hub building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  # group_object_ids is a role -> object ID map serialised into a STRING output. Counting GUIDs in
  # the raw value asserts "three real Entra groups were created" without depending on whether the
  # runner single- or double-encodes a map-valued STRING output.
  assert {
    condition = try(length(regexall(
      "[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}",
      meshstack_building_block.this.status.outputs["group_object_ids"].value
    )) == 3, false)
    error_message = "expected group_object_ids to contain exactly 3 Entra group object IDs (admin, user, reader), got ${try(meshstack_building_block.this.status.outputs["group_object_ids"].value, "no such output")}"
  }

  # Group display names are "<prefix>.<workspace>.<project>.<role>", so each configured role must
  # appear as a dot-suffixed segment. This proves the naming convention held end to end.
  assert {
    condition = alltrue([
      for role in ["admin", "user", "reader"] :
      can(regex("[.]${role}", meshstack_building_block.this.status.outputs["group_display_names"].value))
    ])
    error_message = "expected group_display_names to contain a '.admin', '.user' and '.reader' suffixed group, got ${try(meshstack_building_block.this.status.outputs["group_display_names"].value, "no such output")}"
  }

  # The prefix input is what makes the group names unique per run; assert it actually landed in the
  # generated names rather than being dropped somewhere in the input plumbing.
  assert {
    condition     = can(regex("hub-e2e-", meshstack_building_block.this.status.outputs["group_display_names"].value))
    error_message = "expected group_display_names to carry the 'hub-e2e-<suffix>' prefix, got ${try(meshstack_building_block.this.status.outputs["group_display_names"].value, "no such output")}"
  }

  # Every member of the fixtures project is a guest in the test tenant, so an "email" lookup must
  # resolve all of them. A non-empty list here means the lookup attribute is wrong for this
  # directory — the run still succeeds by design, so only this assertion catches it.
  assert {
    condition     = try(length(regexall("@", meshstack_building_block.this.status.outputs["unresolved_users"].value)) == 0, false)
    error_message = "expected every project member to resolve by email, but unresolved_users was ${try(meshstack_building_block.this.status.outputs["unresolved_users"].value, "no such output")}"
  }

  # The summary is what a platform team reads after a run; assert the groups table rendered, that no
  # unresolved-members warning was emitted, and that memberships were actually assigned. Without the
  # last one the run still passes when project_roles matches none of the members' roles, which
  # creates the groups but leaves every one of them empty.
  assert {
    condition = alltrue([
      can(regex("security group\\(s\\) for", meshstack_building_block.this.status.outputs["summary"].value)),
      !can(regex("Unresolved members", meshstack_building_block.this.status.outputs["summary"].value)),
      can(regex("[1-9][0-9]* group membership", meshstack_building_block.this.status.outputs["summary"].value)),
    ])
    error_message = "expected the summary to render the group table with at least one membership assigned and no unresolved-members warning, got ${try(meshstack_building_block.this.status.outputs["summary"].value, "no such output")}"
  }
}
