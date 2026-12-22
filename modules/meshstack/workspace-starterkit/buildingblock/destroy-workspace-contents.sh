#!/usr/bin/env bash
# shellcheck disable=SC2016 # the jq filters below read jq variables
# Deletes what keeps meshStack from deleting the workspace $WORKSPACE, in dependency order, and waits
# for each kind to be gone. The project $KEEP_PROJECT, its tenants and the building block
# $KEEP_BUILDING_BLOCK belong to this building block's own state, so OpenTofu deletes them afterwards.
#
# Authenticates with MESHSTACK_API_KEY and MESHSTACK_API_SECRET, which the definition sets for every run.
set -euo pipefail
shopt -s inherit_errexit

: "${WORKSPACE:?}"
KEEP_PROJECT=${KEEP_PROJECT:-}
KEEP_BUILDING_BLOCK=${KEEP_BUILDING_BLOCK:-}
timeout_seconds=${TIMEOUT_SECONDS:-3600}
poll_seconds=${POLL_SECONDS:-15}

api=/api/meshobjects

# Prints every item of a paged list, one JSON object per line.
list_all() {
  local url=$1 page
  while [[ -n ${url} ]]; do
    page=$(meshstack api "${url}")
    jq -c '(._embedded // {}) | to_entries[] | .value[]' <<<"${page}"
    url=$(jq -r '._links.next.href // empty' <<<"${page}")
  done
}

# delete_all <label> <list url> <jq filter> <delete path>
# The filter turns each listed item into "<id> <deletable>", or into nothing for an item that does not
# block the workspace. It repeats the deletes until the list is empty, because a delete may be refused
# while something that depends on the item is still being deleted. Items of other workspaces are
# dropped, because a key without the ADM_ list permission gets its own workspace's items instead.
delete_all() {
  local label=$1 list_url=$2 filter=$3 delete_path=$4
  local deadline=$((SECONDS + timeout_seconds)) listed item id deletable
  local -a items
  while :; do
    listed=$(list_all "${list_url}" | jq -r --arg ws "${WORKSPACE}" --arg keep_project "${KEEP_PROJECT}" --arg keep_bb "${KEEP_BUILDING_BLOCK}" \
      "select(.metadata.ownedByWorkspace == \$ws) | ${filter}")
    mapfile -t items < <(printf '%s' "${listed}")
    if ((${#items[@]} == 0)); then
      echo "No ${label} left in workspace ${WORKSPACE}."
      return 0
    fi
    if ((SECONDS > deadline)); then
      echo "Gave up waiting for the deletion of ${label} in workspace ${WORKSPACE}: ${items[*]}" >&2
      return 1
    fi
    for item in "${items[@]}"; do
      read -r id deletable <<<"${item}"
      if [[ ${deletable} == true ]]; then
        echo "Deleting ${label} ${id}"
        meshstack api -X DELETE "${delete_path}/${id}" >/dev/null || echo "Deleting ${label} ${id} was refused, retrying later" >&2
      fi
    done
    sleep "${poll_seconds}"
  done
}

ws=${WORKSPACE}

delete_all "building blocks" "${api}/meshbuildingblocks?workspaceIdentifier=${ws}" \
  'select(.metadata.uuid != $keep_bb) | "\(.metadata.uuid) \(.status.lifecycle.markedForDeletion == null)"' \
  "${api}/meshbuildingblocks"

delete_all "tenants" "${api}/meshtenants?workspaceIdentifier=${ws}&state=ACTIVE&state=MARKED_FOR_DELETION" \
  'select(.metadata.ownedByProject != $keep_project) | "\(.metadata.uuid) \(.status.lifecycle.state == "ACTIVE")"' \
  "${api}/meshtenants"

delete_all "projects" "${api}/meshprojects?workspaceIdentifier=${ws}&state=ACTIVE&state=PENDING_DELETION" \
  'select(.metadata.name != $keep_project) | "\(.metadata.ownedByWorkspace).\(.metadata.name) true"' \
  "${api}/meshprojects"

delete_all "building block definitions" "${api}/meshbuildingblockdefinitions?ownedByWorkspace=${ws}" \
  '"\(.metadata.uuid) true"' \
  "${api}/meshbuildingblockdefinitions"

delete_all "landing zones" "${api}/meshlandingzones?ownedByWorkspace=${ws}&lifecycleState=ACTIVE" \
  '"\(.metadata.name) true"' \
  "${api}/meshlandingzones"

delete_all "platforms" "${api}/meshplatforms?ownedByWorkspace=${ws}" \
  '"\(.metadata.uuid) true"' \
  "${api}/meshplatforms"

delete_all "integrations" "${api}/meshintegrations?ownedByWorkspace=${ws}" \
  'select(.status.isBuiltIn != true) | "\(.metadata.uuid) true"' \
  "${api}/meshintegrations"

delete_all "building block runners" "${api}/meshbuildingblockrunners?workspaceIdentifier=${ws}" \
  'select(.spec.isSelfHosted == true) | "\(.metadata.uuid) true"' \
  "${api}/meshbuildingblockrunners"
