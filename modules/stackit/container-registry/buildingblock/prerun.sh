#!/usr/bin/env bash
set -euo pipefail

command -v crane >/dev/null || nix profile add nixpkgs#crane
crane version
