#!/usr/bin/env bash
# Loads every module against real provider schemas: `tofu init -backend=false`
# followed by `tofu validate`, on every root or on the roots at or below the paths
# given as arguments. This is what catches an unknown resource
# attribute, a reference to an undeclared variable or local, a resource type a
# provider does not have, a missing provider configuration - and also the plain
# duplicate declaration that a parser alone would find.
#
# Three things keep it inside a two-minute CI job:
#   * one plugin cache, kept between runs, so each provider version is fetched
#     once instead of once per directory,
#   * TF_PLUGIN_CACHE_MAY_BREAK_DEPENDENCY_LOCK_FILE, without which OpenTofu
#     re-fetches every provider it cannot match against a lock file. The "break"
#     is writing a lock file that only covers this machine's platform. The lock
#     file check below unsets it and gets every package from the cache through
#     the committed hashes.
#   * the directories are independent, so they run in parallel.
#
# With --fix-lock-files it only repairs the lock files that fail the check.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

fix_lock_files=false
if [[ ${1:-} == --fix-lock-files ]]; then
	fix_lock_files=true
	shift
fi
trees=(modules infra reference-architectures)
[[ $# -gt 0 ]] || set -- "${trees[@]}"

command -v tofu > /dev/null || {
	echo "tofu is not on PATH"
	exit 1
}

known_failures=ci/validate_tf_full_known_failures.txt
jobs="${VALIDATE_JOBS:-$(( $(nproc 2> /dev/null || sysctl -n hw.ncpu) * 2 ))}"

workdir=$(mktemp -d)
trap 'rm -rf "$workdir"' EXIT
export TF_PLUGIN_CACHE_DIR="${TF_PLUGIN_CACHE_DIR:-${XDG_CACHE_HOME:-${HOME}/.cache}/meshstack-hub/tf-plugins}"
export TF_PLUGIN_CACHE_MAY_BREAK_DEPENDENCY_LOCK_FILE=1
mkdir -p "${TF_PLUGIN_CACHE_DIR}"
printf 'provider_installation {\n  filesystem_mirror {\n    path = "%s"\n  }\n}\n' "${TF_PLUGIN_CACHE_DIR}" > "${workdir}/mirror.tfrc"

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
find "$@" -name '*.tf' -not -path '*/.terraform/*' -print0 |
	xargs -0 -r -n1 dirname | sed 's#^\./##' |
	grep -E "^($(IFS='|'; echo "${trees[*]}"))(/|$)" | sort -u > "${workdir}/dirs"
if [[ ! -s "${workdir}/dirs" ]]; then
	echo "No Terraform root at or below $*"
	exit 1
fi

# Every buildingblock folder, plus whatever else a terraform implementation names.
{
	find modules reference-architectures -type d -name buildingblock -not -path '*/.terraform/*' \
		-exec sh -c 'ls "$1"/*.tf > /dev/null 2>&1 && echo "$1"' _ {} \;
	grep -rhoE --include='*.tf' \
		'repository_path[[:space:]]*=[[:space:]]*"(modules|reference-architectures)/[^"]+"' \
		modules reference-architectures | cut -d'"' -f2
} | sort -u | comm -12 - "${workdir}/dirs" > "${workdir}/lock_dirs"

# The provider registry occasionally resets a connection under this many
# parallel inits. One retry costs a second and removes the flake.
# shellcheck disable=SC2329 # invoked through xargs below
tofu_init() {
	tofu init "$@" -backend=false -input=false -no-color ||
		tofu init "$@" -backend=false -input=false -no-color
}

# With the committed hashes, `init` serves every package from the cache and
# catches a missing or extra provider and a version outside the constraints.
# shellcheck disable=SC2329 # invoked through xargs below
lock_file_current() {
	local lock="$1/.terraform.lock.hcl" committed="$2" status=0
	if [[ ! -f ${lock} ]]; then
		echo "${lock} is missing."
		return 1
	fi
	cp "${lock}" "${committed}"
	if ! (cd "$1" && unset TF_PLUGIN_CACHE_MAY_BREAK_DEPENDENCY_LOCK_FILE && tofu_init); then
		status=1
	elif ! diff -u "${committed}" "${lock}"; then
		echo "${lock} is not current."
		status=1
	fi
	cp "${committed}" "${lock}"
	# zh: hashes cover every platform of a registry release; h1: hashes only the platforms recorded.
	awk '/^provider / { name = $2; zh = 0 } /"zh:/ { zh = 1 } /^}/ && !zh { print "provider " name " has no zh: hash."; bad = 1 } END { exit bad }' "${lock}" || status=1
	if ((status)); then
		echo "Regenerate it with tofu in $1 and commit it:"
		echo "  tofu init -backend=false"
		echo "  ${lock_cmd}"
	fi
	return "${status}"
}

# `init` keeps a stale constraints line, even with -upgrade. Only -upgrade prints
# the constraints a lock file should record; the mirror config keeps it off the
# registry, and the lock file it rewrites is restored.
# shellcheck disable=SC2329 # invoked through xargs below
expected_constraints() {
	local lock="$1/.terraform.lock.hcl" saved="$2.constraints"
	cp "${lock}" "${saved}"
	(cd "$1" && TF_DATA_DIR="${saved}.data" TF_CLI_CONFIG_FILE="${workdir}/mirror.tfrc" \
		tofu init -upgrade -backend=false -input=false -no-color 2>&1) |
		sed -nE 's/^- Finding latest version of ([^ ]+)\.\.\.$/\1/p
			s/^- Finding ([^ ]+) versions matching (".*")\.\.\.$/\1 \2/p' > "${saved}.found"
	cp "${saved}" "${lock}"
	awk '
		FILENAME == ARGV[1] { want[$1] = substr($0, length($1) + 2); seen[$1] = 1; next }
		/^provider / { p = $2; gsub(/"/, "", p); sub(/^registry\.opentofu\.org\//, "", p) }
		/^  constraints / { next }
		{ print }
		/^  version / && want[p] != "" { print "  constraints = " want[p] }
		/^  version / && !seen[p] { print "  constraints = <not reported by tofu init -upgrade>" }
	' "${saved}.found" "${lock}"
	rm -rf "${saved}" "${saved}.data" "${saved}.found"
}

# shellcheck disable=SC2329 # invoked through xargs below
check_lock_file() {
	lock_file_current "$1" "$2" || return 1
	expected_constraints "$1" "$2" > "$2.expected"
	diff -u "$1/.terraform.lock.hcl" "$2.expected" || {
		echo "$1/.terraform.lock.hcl records stale constraints. Set them as shown, or run"
		echo "  ci/validate_tf_full.sh --fix-lock-files"
		return 1
	}
}

# shellcheck disable=SC2329 # invoked through xargs below
fix_lock_file() {
	local log
	log="${workdir}/${1//\//_}.log"
	check_lock_file "$1" "${log}.lock" > /dev/null 2>&1 && return
	echo "Fixing $1/.terraform.lock.hcl"
	if ! lock_file_current "$1" "${log}.lock" > /dev/null 2>&1; then
		# shellcheck disable=SC2086 # lock_cmd holds a command line
		(cd "$1" && { tofu_init || tofu_init -upgrade; } && ${lock_cmd} -no-color) > "${log}" 2>&1 || {
			echo "::error::regenerating the lock file of $1 failed"
			cat "${log}"
			return 1
		}
	fi
	expected_constraints "$1" "${log}.lock" > "${log}.expected" && cp "${log}.expected" "$1/.terraform.lock.hcl"
	check_lock_file "$1" "${log}.lock" > "${log}" 2>&1 || {
		echo "::error::the lock file of $1 still fails the check"
		cat "${log}"
		return 1
	}
}

# shellcheck disable=SC2329 # invoked through xargs below
validate_dir() {
	local dir="$1" log
	log="${workdir}/${1//\//_}.log"
	if grep -qxF "${dir}" "${workdir}/lock_dirs"; then
		check_lock_file "${dir}" "${log}.lock" > "${log}.lock_check" 2>&1 ||
			echo "${dir}" >> "${workdir}/lock_failed"
		(cd "${dir}" && tofu_init && tofu validate -no-color) > "${log}" 2>&1 ||
			echo "${dir}" >> "${workdir}/failed"
	else
		(cd "${dir}" && tofu_init -upgrade && tofu validate -no-color) > "${log}" 2>&1 ||
			echo "${dir}" >> "${workdir}/failed"
	fi
}
export -f tofu_init lock_file_current expected_constraints check_lock_file fix_lock_file validate_dir
export workdir lock_cmd="tofu providers lock -platform=linux_amd64 -platform=linux_arm64 -platform=darwin_arm64"

if [[ ${fix_lock_files} == true ]]; then
	xargs -P "${jobs}" -I{} bash -c 'fix_lock_file "$@"' _ {} < "${workdir}/lock_dirs"
	exit
fi

root_count=$(wc -l < "${workdir}/dirs")
echo "Validating ${root_count} Terraform roots"
xargs -P "${jobs}" -I{} bash -c 'validate_dir "$@"' _ {} < "${workdir}/dirs"

touch "${workdir}/failed" "${workdir}/lock_failed"
sort -o "${workdir}/failed" "${workdir}/failed"
sort -o "${workdir}/lock_failed" "${workdir}/lock_failed"
sed 's/#.*//; s/[[:space:]]*$//' "${known_failures}" | grep -v '^$' | sort |
	comm -12 - "${workdir}/dirs" > "${workdir}/known"
comm -23 "${workdir}/failed" "${workdir}/known" > "${workdir}/unexpected"
comm -13 "${workdir}/failed" "${workdir}/known" > "${workdir}/fixed"

status=0
while read -r dir; do
	echo "::error::${dir} has no current lock file"
	cat "${workdir}/${dir//\//_}.log.lock_check"
	status=1
done < "${workdir}/lock_failed"

while read -r dir; do
	echo "::error::${dir} does not load"
	cat "${workdir}/${dir//\//_}.log"
	status=1
done < "${workdir}/unexpected"

while read -r dir; do
	echo "::notice::${dir} loads now - drop it from ${known_failures}"
done < "${workdir}/fixed"

exit "${status}"
