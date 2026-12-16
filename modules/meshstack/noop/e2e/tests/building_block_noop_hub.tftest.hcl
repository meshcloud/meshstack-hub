run "building_block_noop_hub" {
  assert {
    condition     = meshstack_building_block.this.status.succeeded
    error_message = "noop hub building block expected SUCCEEDED, got health status ${meshstack_building_block.this.status.health_status}, action ${meshstack_building_block.this.status.action}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["num"].value) == 1, false)
    error_message = "noop hub building block expected output num to be 1, got ${try(jsondecode(meshstack_building_block.this.status.outputs["num"].value), "no such output")}"
  }

  assert {
    condition     = try(startswith(jsondecode(meshstack_building_block.this.status.outputs["text"].value), "Hello, World! aws-cli/2"), false)
    error_message = "noop hub building block expected output text to start with 'Hello, World! aws-cli/2', got ${try(jsondecode(meshstack_building_block.this.status.outputs["text"].value), "no such output")}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["flag"].value) == true, false)
    error_message = "noop hub building block expected output flag to be true, got ${try(jsondecode(meshstack_building_block.this.status.outputs["flag"].value), "no such output")}"
  }

  assert {
    # optional_text is intentionally left out of the building block's inputs (see e2e/main.tf), so
    # this asserts the Terraform variable's own default ("tf-default-value") flows through as the output.
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["optional_text"].value) == "tf-default-value", false)
    error_message = "noop hub building block expected output optional_text to fall back to the Terraform variable default 'tf-default-value', got ${try(jsondecode(meshstack_building_block.this.status.outputs["optional_text"].value), "no such output")}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["resource_url"].value) == "https://hub.meshcloud.io/modules/meshstack/noop", false)
    error_message = "noop hub building block expected output resource_url to be 'https://hub.meshcloud.io/modules/meshstack/noop', got ${try(jsondecode(meshstack_building_block.this.status.outputs["resource_url"].value), "no such output")}"
  }

  assert {
    # conditional_text is only asked for while its `condition` (input.flag == true) holds, which the
    # building block's inputs in e2e/main.tf satisfy.
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["conditional_text"].value) == "Shown because flag is true", false)
    error_message = "noop hub building block expected output conditional_text to be 'Shown because flag is true', got ${try(jsondecode(meshstack_building_block.this.status.outputs["conditional_text"].value), "no such output")}"
  }

  assert {
    # hidden_conditional_text is intentionally left out of the building block's inputs (see
    # e2e/main.tf): its condition (input.flag == false) never holds while flag is true, so
    # meshPanel hides it, meshStack sends no value for it, and this asserts the Terraform
    # variable's own default flows through as the output, exactly like optional_text.
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["hidden_conditional_text"].value) == "tf-default-value", false)
    error_message = "noop hub building block expected output hidden_conditional_text to fall back to the Terraform variable default 'tf-default-value', got ${try(jsondecode(meshstack_building_block.this.status.outputs["hidden_conditional_text"].value), "no such output")}"
  }

  assert {
    # deploy_settings is a CODE-type output (see meshstack_integration.tf), so it round-trips
    # through meshStack as JSON text just like debug_input_variables_json below: one jsondecode()
    # unwraps the provider's own value encoding, a second unwraps the CODE text into the object.
    # Compared via jsonencode() on both sides: a raw `==` between a jsondecode()'d value and an HCL
    # object/list literal can spuriously fail on OpenTofu's tuple/object type unification even when
    # the values are identical, so canonical JSON strings are compared instead.
    condition = try(
      jsonencode(jsondecode(jsondecode(meshstack_building_block.this.status.outputs["deploy_settings"].value)))
      ==
      jsonencode({ greeting = "Hello from e2e", shout = true }),
      false
    )
    error_message = "noop hub building block expected output deploy_settings to be {greeting = \"Hello from e2e\", shout = true}, got ${try(jsonencode(jsondecode(jsondecode(meshstack_building_block.this.status.outputs["deploy_settings"].value))), "no such output")}"
  }

  assert {
    # tag_value is sourced from the meshstack_workspace_tag set up in e2e/main.tf, not from the
    # building block's own inputs. It's a CODE-type output too, so it needs the same double
    # jsondecode() as deploy_settings above.
    condition = try(
      jsonencode(jsondecode(jsondecode(meshstack_building_block.this.status.outputs["tag_value"].value)))
      ==
      jsonencode(["e2e-tag-value"]),
      false
    )
    error_message = "noop hub building block expected output tag_value to be [\"e2e-tag-value\"], got ${try(jsonencode(jsondecode(jsondecode(meshstack_building_block.this.status.outputs["tag_value"].value))), "no such output")}"
  }

  assert {
    condition = try(
      jsondecode(meshstack_building_block.this.status.outputs["summary"].value)
      ==
      file("${path.root}/tests/building_block_noop_hub.summary.expected.md"),
      false
    )
    error_message = "noop hub building block expected output summary to match expected, got ${try(jsondecode(meshstack_building_block.this.status.outputs["summary"].value), "no such output")}"
  }

  assert {
    # Inputs meshStack fills in from the instance (workspace members, the ordering principal, the
    # workspace identifier) differ per meshStack instance, and the Payment Method is named per run,
    # so they are asserted separately below.
    condition = try(
      {
        for k, v in jsondecode(jsondecode(meshstack_building_block.this.status.outputs["debug_input_variables_json"].value)) :
        k => v
        if !contains(["user_permissions", "user_permissions_json", "author", "workspace_identifier", "payment_method"], k)
      }
      ==
      jsondecode(file("${path.root}/tests/building_block_noop_hub.debug_input_variables_json.expected.json")),
      false
    )
    error_message = "noop hub building block expected output debug_input_variables_json to match expected (excluding the instance-dependent inputs)"
  }

  # The workspace's members differ per meshStack instance, so these two assertions check that the
  # user permission binding is populated and well-shaped rather than naming a particular member —
  # pinning a specific user would tie this test to one federation.
  assert {
    condition = try(
      length(jsondecode(jsondecode(meshstack_building_block.this.status.outputs["debug_input_variables_json"].value))["user_permissions"]) > 0
      &&
      # double decoding is required when user_permissions_json is passed as json
      length(jsondecode(jsondecode(jsondecode(meshstack_building_block.this.status.outputs["debug_input_variables_json"].value))["user_permissions_json"])) > 0,
      false
    )
    error_message = "expected both user permission bindings to be populated, got user_permissions=${try(jsonencode(jsondecode(jsondecode(meshstack_building_block.this.status.outputs["debug_input_variables_json"].value))["user_permissions"]), "no such output")} and user_permissions_json=${try(jsondecode(jsondecode(meshstack_building_block.this.status.outputs["debug_input_variables_json"].value))["user_permissions_json"], "no such output")}"
  }

  # toset on both sides: comparing keys() (a list) to a tuple literal with == is always false,
  # because OpenTofu does not unify list and tuple types for equality.
  assert {
    condition = try(alltrue([
      for p in concat(
        jsondecode(jsondecode(meshstack_building_block.this.status.outputs["debug_input_variables_json"].value))["user_permissions"],
        jsondecode(jsondecode(jsondecode(meshstack_building_block.this.status.outputs["debug_input_variables_json"].value))["user_permissions_json"]),
      ) : toset(keys(p)) == toset(["email", "euid", "firstName", "lastName", "meshIdentifier", "roles", "username"])
    ]), false)
    error_message = "expected every user permission to carry exactly the keys email, euid, firstName, lastName, meshIdentifier, roles, username, got user_permissions=${try(jsonencode(jsondecode(jsondecode(meshstack_building_block.this.status.outputs["debug_input_variables_json"].value))["user_permissions"]), "no such output")} and user_permissions_json=${try(jsondecode(jsondecode(meshstack_building_block.this.status.outputs["debug_input_variables_json"].value))["user_permissions_json"], "no such output")}"
  }

  assert {
    condition = try(
      jsondecode(jsondecode(meshstack_building_block.this.status.outputs["debug_input_files_json"].value))
      ==
      jsondecode(file("${path.root}/tests/building_block_noop_hub.debug_input_files_json.expected.json")),
      false
    )
    error_message = "noop hub building block expected output debug_input_files_json to match expected, got ${try(jsondecode(meshstack_building_block.this.status.outputs["debug_input_files_json"].value), "no such output")}"
  }

  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["operator_text"].value) == "Set by the platform operator", false)
    error_message = "noop hub building block expected output operator_text to be 'Set by the platform operator', got ${try(jsondecode(meshstack_building_block.this.status.outputs["operator_text"].value), "no such output")}"
  }

  # WORKSPACE_IDENTIFIER is injected by meshStack, so this checks it against the workspace the
  # provider reports for the block rather than pinning one instance's workspace name.
  assert {
    condition     = try(jsondecode(meshstack_building_block.this.status.outputs["workspace_identifier"].value) == meshstack_building_block.this.metadata.owned_by_workspace, false)
    error_message = "expected output workspace_identifier to be ${meshstack_building_block.this.metadata.owned_by_workspace}, got ${try(jsondecode(meshstack_building_block.this.status.outputs["workspace_identifier"].value), "no such output")}"
  }

  # Compared to a literal ref rather than the provider's `ref` attribute, so this pins the payload
  # meshStack hands the run, not just agreement between provider and backend.
  assert {
    condition = try(jsondecode(jsondecode(meshstack_building_block.this.status.outputs["payment_method"].value)) == {
      kind = "meshPaymentMethod"
      name = meshstack_payment_method.noop_e2e.metadata.name
    }, false)
    error_message = "expected output payment_method to reference meshPaymentMethod ${meshstack_payment_method.noop_e2e.metadata.name}, got ${try(jsondecode(meshstack_building_block.this.status.outputs["payment_method"].value), "no such output")}"
  }

  # AUTHOR resolves to whoever ordered the block — the test's own API key here, a real user in
  # meshPanel — so this asserts the shape and that the principal is identified, not who it is.
  assert {
    condition = try(
      toset(keys(jsondecode(jsondecode(meshstack_building_block.this.status.outputs["author"].value)))) ==
      toset(["displayName", "email", "euid", "identifier", "type", "username"])
      &&
      jsondecode(jsondecode(meshstack_building_block.this.status.outputs["author"].value))["identifier"] != "",
      false
    )
    error_message = "expected output author to carry an identified principal, got ${try(jsondecode(meshstack_building_block.this.status.outputs["author"].value), "no such output")}"
  }
}
