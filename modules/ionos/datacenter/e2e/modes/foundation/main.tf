variable "test_context" {
  type = object({
    fixtures = object({
      ionos = object({
        # The platform the foundation registered, and its landing zone, whose mandatory building
        # block is the definition under test.
        platform_uuid     = string
        landing_zone_name = string

        # The prefix the foundation deployed the definition with, empty for none.
        datacenter_name_prefix = string
      })
    })
  })
  nullable = false
}

# Unused: the published definition holds its own credentials. Declared so that both modes take the
# same arguments.
# tflint-ignore: terraform_unused_declarations
variable "ionos" {
  type = object({
    username = string
    password = string
  })
  sensitive = true
  nullable  = false
}

output "platform_ref" {
  value = { kind = "meshPlatform", uuid = var.test_context.fixtures.ionos.platform_uuid }
}

output "landingzone_ref" {
  value = { kind = "meshLandingZone", name = var.test_context.fixtures.ionos.landing_zone_name }
}

output "datacenter_name_prefix" {
  value = var.test_context.fixtures.ionos.datacenter_name_prefix
}
