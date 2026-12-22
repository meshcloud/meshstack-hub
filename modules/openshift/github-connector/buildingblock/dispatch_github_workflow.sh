#!/usr/bin/env bash
# Dispatches a GitHub Actions workflow as the GitHub App and waits until the run has ended.
set -euo pipefail
shopt -s inherit_errexit

: "${GITHUB_REPO?}" "${GITHUB_APP_ID?}" "${GITHUB_APP_PEM_FILE?}" "${GITHUB_APP_INSTALLATION_ID?}" "${WORKFLOW_FILENAME?}" "${WORKFLOW_REF?}"

repo="${GITHUB_REPO}"
if [[ "${repo}" != */* ]]; then
  repo="${GITHUB_OWNER?}/${repo}"
fi

b64url() { openssl base64 -A | tr '+/' '-_' | tr -d '='; }

now="$(date +%s)"
header="$(printf '{"alg":"RS256","typ":"JWT"}' | b64url)"
payload="$(printf '{"iat":%d,"exp":%d,"iss":"%s"}' $((now - 60)) $((now + 600)) "${GITHUB_APP_ID}" | b64url)"
signature="$(printf '%s.%s' "${header}" "${payload}" | openssl dgst -sha256 -sign <(printf '%s\n' "${GITHUB_APP_PEM_FILE}") | b64url)"

# gh sends a token as "token <value>", and GitHub accepts an app JWT only as "Bearer <value>".
GH_TOKEN="$(curl --silent --show-error --fail-with-body --request POST \
  --header "Authorization: Bearer ${header}.${payload}.${signature}" \
  --header 'Accept: application/vnd.github+json' \
  "https://api.github.com/app/installations/${GITHUB_APP_INSTALLATION_ID}/access_tokens" | jq -er .token)"
export GH_TOKEN

run_id="$(gh api --method POST "repos/${repo}/actions/workflows/${WORKFLOW_FILENAME}/dispatches" \
  -f ref="${WORKFLOW_REF}" -F return_run_details=true --jq '.workflow_run_id // error("GitHub returned no run ID")')"
echo "Dispatched ${WORKFLOW_FILENAME} on ref ${WORKFLOW_REF}: https://github.com/${repo}/actions/runs/${run_id}"

# GitHub can answer 404 for a few seconds after the dispatch returned the run ID.
for _ in {1..12}; do
  gh run view "${run_id}" --repo "${repo}" --json status >/dev/null 2>&1 && break
  sleep 5
done

# gh run watch redraws the whole run on every refresh, which floods the building block log.
watch_status=0
gh run watch "${run_id}" --repo "${repo}" --exit-status --interval 10 >/dev/null || watch_status=$?
gh run view "${run_id}" --repo "${repo}"
exit "${watch_status}"
