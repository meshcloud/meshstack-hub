locals {
  # try swallows only a null identity_provider, which skips federation like an empty URL.
  federate = try(var.identity_provider.saml_metadata_url, null) != null && try(var.identity_provider.saml_metadata_url, "") != ""
}

data "oci_identity_domains" "default" {
  compartment_id = var.oci_tenancy_ocid
  type           = "DEFAULT"
}

data "http" "saml_metadata" {
  lifecycle {
    enabled = local.federate
  }

  url = var.identity_provider.saml_metadata_url
}

# Project members are matched to OCI users by email, so the identity provider creates each user on
# their first sign-in, with the email the compartment building blocks look for.
resource "oci_identity_domains_identity_provider" "this" {
  lifecycle {
    enabled = local.federate
  }

  idcs_endpoint = data.oci_identity_domains.default.domains[0].url
  schemas       = ["urn:ietf:params:scim:schemas:oracle:idcs:IdentityProvider"]

  partner_name = var.identity_provider.name
  description  = "Company identity provider of meshStack platform ${var.platform_identifier}"
  enabled      = true
  type         = "SAML"

  # Microsoft Entra ID serves its metadata with a byte order mark, which OCI rejects with a bare 400.
  metadata = trimprefix(data.http.saml_metadata.response_body, "﻿")

  name_id_format               = "saml-emailaddress"
  signature_hash_algorithm     = "SHA-256"
  user_mapping_method          = "NameIDToUserAttribute"
  user_mapping_store_attribute = "userName"

  jit_user_prov_enabled                  = true
  jit_user_prov_create_user_enabled      = true
  jit_user_prov_attribute_update_enabled = true
}

# OCI creates an attribute mapping along with each identity provider; this sets its mappings.
resource "oci_identity_domains_mapped_attribute" "jit" {
  lifecycle {
    enabled = local.federate
  }

  idcs_endpoint       = oci_identity_domains_identity_provider.this.idcs_endpoint
  mapped_attribute_id = oci_identity_domains_identity_provider.this.jit_user_prov_attributes[0].value
  schemas             = ["urn:ietf:params:scim:schemas:oracle:idcs:MappedAttribute"]
  direction           = "inbound"
  ref_resource_id     = oci_identity_domains_identity_provider.this.id
  ref_resource_type   = "IdentityProvider"
  idcs_resource_type  = "User"

  attribute_mappings {
    idcs_attribute_name           = "userName"
    managed_object_attribute_name = "$(assertion.fed.nameidvalue)"
  }

  attribute_mappings {
    idcs_attribute_name           = "emails[type eq \"work\" and primary eq true].value"
    managed_object_attribute_name = "$(assertion.fed.nameidvalue)"
  }

  attribute_mappings {
    idcs_attribute_name           = "name.givenName"
    managed_object_attribute_name = "$(assertion.http://schemas.xmlsoap.org/ws/2005/05/identity/claims/givenname)"
  }

  attribute_mappings {
    idcs_attribute_name           = "name.familyName"
    managed_object_attribute_name = "$(assertion.http://schemas.xmlsoap.org/ws/2005/05/identity/claims/surname)"
  }
}
