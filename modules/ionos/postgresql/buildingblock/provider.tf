locals {
  # The token the pre-run script generated. Without the file, as outside meshStack, the provider
  # reads IONOS_TOKEN from the environment.
  token_file = "${path.root}/ionos_token"
}

# A token read from a file reaches neither the plan nor the state, unlike a data source result.
provider "ionoscloud" {
  token = fileexists(local.token_file) ? trimspace(file(local.token_file)) : null
}
