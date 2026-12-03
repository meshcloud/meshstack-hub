#!/usr/bin/env bash
# Loads every module against real provider schemas: `tofu init -backend=false`
# followed by `tofu validate`, on every root or on the roots at or below the paths
# given as arguments. This is what catches an unknown resource
# attribute, a reference to an undeclared variable or local, a resource type a
# provider does not have, a missing provider configuration - and also the plain
# duplicate declaration that a parser alone would find.
#
# Three things keep it inside a two-minute CI job:
#   * one plugin cache for the whole run, so each provider version is fetched
#     once instead of once per directory,
#   * TF_PLUGIN_CACHE_MAY_BREAK_DEPENDENCY_LOCK_FILE, without which OpenTofu
#     re-fetches every provider it cannot match against a committed lock file -
#     and this repo commits none. The "break" is writing a lock file that only
#     covers this machine's platform; we throw those away.
#   * the directories are independent, so they run in parallel.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

command -v tofu > /dev/null || {
	echo "tofu is not on PATH"
	exit 1
}

known_failures=ci/validate_tf_full_known_failures.txt
jobs="${VALIDATE_JOBS:-$(( $(nproc 2> /dev/null || sysctl -n hw.ncpu) * 2 ))}"

workdir=$(mktemp -d)
trap 'rm -rf "$workdir"' EXIT
export TF_PLUGIN_CACHE_DIR="${TF_PLUGIN_CACHE_DIR:-${workdir}/plugins}"
export TF_PLUGIN_CACHE_MAY_BREAK_DEPENDENCY_LOCK_FILE=1
mkdir -p "${TF_PLUGIN_CACHE_DIR}"

# The github provider declares its app_auth arguments required but reads them
# from these variables, so a module authenticating as a GitHub App does not load
# without them. No request is made: `validate` only decodes provider blocks.
export GITHUB_APP_ID=0 GITHUB_APP_INSTALLATION_ID=0 GITHUB_APP_PEM_FILE=validation-only

# A root pins the hub modules it sources at var.hub.git_ref, var.hub_git_ref or, in
# e2e, var.test_context.hub_git_ref, and a module source must resolve statically.
# Pinning all of them to the commit under test validates the tree as this commit loads it.
head=$(git rev-parse HEAD) || exit 1
export TF_VAR_hub_git_ref=${head}
export TF_VAR_hub="{git_ref = \"${head}\", bbd_draft = true}"
export TF_VAR_test_context
TF_VAR_test_context=$(jq -c --arg ref "${head}" \
	'del(._comment) | .hub_git_ref = $ref' ci/validate_tf_full_mock_context.json) || exit 1

# On a pull_request build that commit is a merge commit no branch points at - an
# https clone copies only refs/heads/*, so it could not fetch it. This working copy
# already has it, and a clone from a local path copies every object, so pointing the
# hub at it resolves the ref without a second checkout.
export GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0="url.${PWD}/.insteadOf"
export GIT_CONFIG_VALUE_0=https://github.com/meshcloud/meshstack-hub.git

# Named roots rather than exclusions: every other .tf in the repo belongs to the
# renderer, to an agent worktree or to the website, and is not a module.
trees=(modules infra reference-architectures)
[[ $# -gt 0 ]] || set -- "${trees[@]}"
dirs=$(find "$@" -name '*.tf' -not -path '*/.terraform/*' -print0 |
	xargs -0 -r -n1 dirname | sed 's#^\./##' | grep -E "^($(IFS='|'; echo "${trees[*]}"))(/|$)" | sort -u)
if [[ -z "${dirs}" ]]; then
	echo "No Terraform root to validate"
	exit 0
fi
printf '%s\n' "${dirs}" > "${workdir}/dirs"
root_count=$(wc -l < "${workdir}/dirs")
echo "Validating ${root_count} Terraform roots"

# shellcheck disable=SC2329 # invoked through xargs below
validate_dir() {
	local dir="$1" log
	log="${workdir}/${dir//\//_}.log"
	# The provider registry occasionally resets a connection under this many
	# parallel inits. One retry costs a second and removes the flake.
	(cd "${dir}" && { tofu init -backend=false -input=false -no-color ||
		tofu init -backend=false -input=false -no-color; } &&
		tofu validate -no-color) > "${log}" 2>&1 ||
		echo "${dir}" >> "${workdir}/failed"
}
export -f validate_dir
export workdir

xargs -P "${jobs}" -I{} bash -c 'validate_dir "$@"' _ {} <<< "${dirs}"

touch "${workdir}/failed"
sort -o "${workdir}/failed" "${workdir}/failed"
sed 's/#.*//; s/[[:space:]]*$//' "${known_failures}" | grep -v '^$' | sort |
	comm -12 - "${workdir}/dirs" > "${workdir}/known"
comm -23 "${workdir}/failed" "${workdir}/known" > "${workdir}/unexpected"
comm -13 "${workdir}/failed" "${workdir}/known" > "${workdir}/fixed"

status=0
while read -r dir; do
	echo "::error::${dir} does not load"
	cat "${workdir}/${dir//\//_}.log"
	status=1
done < "${workdir}/unexpected"

while read -r dir; do
	echo "::notice::${dir} loads now - drop it from ${known_failures}"
done < "${workdir}/fixed"

exit "${status}"
