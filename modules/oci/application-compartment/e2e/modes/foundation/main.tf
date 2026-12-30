variable "test_context" {
  type = object({
    fixtures = object({
      oci = object({
        # The platform the foundation registered, and the landing zone whose mandatory building
        # block is the definition under test.
        platform_uuid     = string
        landing_zone_name = string

        # The prefix the foundation deployed the definition with.
        compartment_name_prefix = string
      })
    })
  })
  nullable = false
}

# Unused: the published definition holds its own credentials. Declared so that both modes take the
# same arguments.
# tflint-ignore: terraform_unused_declarations
variable "oci" {
  type      = any
  sensitive = true
  nullable  = false
}

output "platform_ref" {
  value = { kind = "meshPlatform", uuid = var.test_context.fixtures.oci.platform_uuid }
}

output "landingzone_ref" {
  value = { kind = "meshLandingZone", name = var.test_context.fixtures.oci.landing_zone_name }
}

output "compartment_name_prefix" {
  value = var.test_context.fixtures.oci.compartment_name_prefix
}

terraform {
  required_version = ">= 1.12.0"

  required_providers {
    meshstack = {
      source = "meshcloud/meshstack"
    }
  }
}
