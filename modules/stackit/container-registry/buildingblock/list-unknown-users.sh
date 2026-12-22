#!/usr/bin/env bash
# Prints, as an `external` data source, `{"<email>": "unknown" | "<role>,<role>"}` for the
# comma-separated `emails`. STACKIT refuses a role assignment for a subject without a STACKIT
# account, and only the user memberships API tells such a subject apart; an account that does not
# exist yet but holds a role (an invitation) counts as known. The caller needs `iam.member.get` on
# the resource.
set -euo pipefail
shopt -s inherit_errexit

query="$(cat)"
resource_type="$(jq -r '.resource_type' <<<"${query}")"
resource_id="$(jq -r '.resource_id' <<<"${query}")"
emails_list="$(jq -r '.emails | split(",")[] | select(. != "")' <<<"${query}")"
mapfile -t emails < <(printf '%s' "${emails_list}")

# Minted here because an `external` data source's `query` and result are stored in state.
script_dir="$(dirname "$0")"
access_token="$(bash "${script_dir}/stackit-access-token.sh" | jq -r '.access_token')"

api_get() {
  curl --silent --output - --write-out '\n%{http_code}' \
    --retry 3 --retry-connrefused \
    --header "Authorization: Bearer ${access_token}" \
    "$1"
}

result='{}'

for email in "${emails[@]}"; do
  encoded_email="$(jq -rn --arg e "${email}" '$e | @uri')"
  response="$(api_get "https://authorization.api.stackit.cloud/v2/users/${encoded_email}/memberships?resourceType=${resource_type}&resourceId=${resource_id}")"
  status="${response##*$'\n'}"
  body="${response%$'\n'*}"

  if [[ "${status}" == 200 ]]; then
    state="$(jq -r '[.items[].role] | unique | join(",")' <<<"${body}")"
  elif [[ "${status}" == 400 ]] && jq -e '.message // "" | tostring | contains("subject is not found")' <<<"${body}" >/dev/null 2>&1; then
    state=unknown
  else
    echo "unexpected status ${status} looking up ${email}: ${body}" >&2
    exit 1
  fi
  result="$(jq -c --arg email "${email}" --arg state "${state}" '. + {($email): $state}' <<<"${result}")"
done

printf '%s' "${result}"
