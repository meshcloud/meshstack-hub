resource "terraform_data" "noop" {
  # This resource does nothing and is always up-to-date.
}

data "external" "aws_version" {
  program = ["bash", "-c", <<-EOT
    set -euo pipefail
    command -v aws >/dev/null || nix profile add nixpkgs#awscli2 >&2
    version=$(aws --version)
    echo "{\"version\": \"$version\"}"
  EOT
  ]
}
