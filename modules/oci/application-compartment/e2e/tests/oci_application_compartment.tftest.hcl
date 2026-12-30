# Outputs are read through `try` because a failed run reports none, and an assertion that indexes a
# missing output errors instead of failing — which buries the status assertion.

run "oci_application_compartment" {
  assert {
    condition     = output.compartment_building_block.status.succeeded
    error_message = "Compartment building block run did not succeed: health status ${output.compartment_building_block.status.health_status}, action ${output.compartment_building_block.status.action}"
  }

  assert {
    condition     = try(jsondecode(output.compartment_building_block.status.outputs["compartment_name"].value), "") == output.expected_compartment_name
    error_message = "Expected the compartment to be named ${output.expected_compartment_name}, got ${try(output.compartment_building_block.status.outputs["compartment_name"].value, "no such output")}."
  }

  # The compartment OCID is a PLATFORM_TENANT_ID output, so meshStack writing it back onto the
  # tenant is what proves the round trip from the building block to the tenant worked.
  assert {
    condition     = try(jsondecode(output.compartment_building_block.status.outputs["compartment_id"].value), "") == output.platform_tenant_id
    error_message = "Expected the tenant's platform tenant id to be the compartment OCID ${try(output.compartment_building_block.status.outputs["compartment_id"].value, "no such output")}, got ${output.platform_tenant_id}."
  }

  assert {
    condition     = startswith(output.platform_tenant_id, "ocid1.compartment.")
    error_message = "Expected a compartment OCID as the platform tenant id, got ${output.platform_tenant_id}."
  }

  assert {
    condition     = startswith(try(jsondecode(output.compartment_building_block.status.outputs["console_url"].value), ""), "https://cloud.oracle.com/identity/compartments/${output.platform_tenant_id}")
    error_message = "Expected console_url to open the compartment in the OCI Console, got ${try(output.compartment_building_block.status.outputs["console_url"].value, "no such output")}."
  }
}
