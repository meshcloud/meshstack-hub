#!/usr/bin/env bash
# The regional DBaaS PostgreSQL API answers basic auth with 401 "wrong or no api key", so this
# trades IONOS_USERNAME and IONOS_PASSWORD for a bearer token, which the provider reads from the
# file written here. It runs before every plan, apply and destroy. The token expires after three
# hours, longer than a cluster takes to create or delete.
set -euo pipefail

token_file=ionos_token

fail() {
  echo "Signing in to IONOS Cloud failed: $1" | tee -a "${MESHSTACK_USER_MESSAGE:-/dev/null}" >&2
  exit 1
}

[[ -n "${IONOS_USERNAME:-}" && -n "${IONOS_PASSWORD:-}" ]] || fail "IONOS_USERNAME and IONOS_PASSWORD are not set."

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# The credentials reach curl on stdin, not on its command line, which other processes can read.
basic=$(printf '%s:%s' "${IONOS_USERNAME}" "${IONOS_PASSWORD}" | base64 | tr -d '\n')
status=$(printf 'header = "Authorization: Basic %s"\n' "${basic}" |
  curl -sS -K - -o "${work}/response.json" -w '%{http_code}' "https://api.ionos.com/auth/v1/tokens/generate?ttl=10800")
[[ "${status}" == 200 ]] || fail "the token endpoint answered HTTP ${status}: $(<"${work}/response.json")"

umask 077
jq -r '.token' "${work}/response.json" >"${token_file}"
echo "Generated an IONOS Cloud token for ${IONOS_USERNAME}, valid for three hours."
