#!/usr/bin/env python3
"""Print the Terraform roots ci/validate_tf_full.sh validates, one per line.

With paths, only the roots at or below them. With --changed-since, only the roots whose
directory changed since the merge base with that ref, plus every root that sources one
of them, directly or through other roots: the hub's own module sources resolve to the
commit under test, so they load the changed code too.
"""

import argparse
import posixpath
import re
import subprocess
import sys
from pathlib import Path, PurePosixPath

# Every other .tf in the repo belongs to the renderer, an agent worktree or the website.
TREES = ("modules", "infra", "reference-architectures")
FULL_RUN_FILES = {
    ".github/workflows/tofu-validate.yml",
    "ci/tf_roots.py",
    "ci/validate_tf_full.sh",
    "ci/validate_tf_full_known_failures.txt",
    "ci/validate_tf_full_mock_context.json",
}
SOURCE = re.compile(r'\bsource\s*=\s*"([^"]+)"')
HUB_SOURCE = re.compile(r"meshstack-hub(?:\.git)?//([^?]+)")


def find_roots() -> set[str]:
    return {tf.parent.as_posix() for tree in TREES for tf in Path(tree).rglob("*.tf") if ".terraform" not in tf.parts}


def owner(path: str, roots: set[str]) -> str | None:
    for parent in PurePosixPath(path).parents:
        if parent.as_posix() in roots:
            return parent.as_posix()
    return None


def is_below(path: str, prefix: str) -> bool:
    return path == prefix or path.startswith(prefix + "/")


def module_sources(root: str) -> list[tuple[str, bool]]:
    """Return each repo path a root sources, and whether it is exact; an interpolated one is cut at its first `${`."""
    sources = []
    for file in [*Path(root).glob("*.tf"), *Path(root).rglob("*.tftest.hcl")]:
        for source in SOURCE.findall(file.read_text(errors="replace")):
            hub = HUB_SOURCE.search(source)
            if hub:
                path = hub.group(1)
            elif source.startswith(("./", "../")):
                path = f"{root}/{source}"
            else:
                continue
            exact = "${" not in path
            sources.append((posixpath.normpath(path.split("${")[0]), exact))
    return sources


def changed_files(ref: str) -> list[str]:
    def git(*args: str) -> list[str]:
        return subprocess.run(["git", *args], check=True, capture_output=True, text=True).stdout.splitlines()

    base = git("merge-base", ref, "HEAD")[0]
    return git("diff", "--name-only", "--no-renames", base) + git("ls-files", "--others", "--exclude-standard")


def changed_roots(roots: set[str], files: list[str]) -> set[str]:
    sources = {root: module_sources(root) for root in roots}
    affected = {o for f in files if (o := owner(f, roots)) is not None}

    def loads_affected(path: str, *, exact: bool) -> bool:
        if exact and path in roots:
            return path in affected
        return any(is_below(a, path) for a in affected) or any(is_below(f, path) for f in files)

    while dependents := {
        root
        for root, paths in sources.items()
        if root not in affected and any(loads_affected(path, exact=exact) for path, exact in paths)
    }:
        affected |= dependents
    return affected


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("paths", nargs="*", help="validate only the roots at or below these paths")
    parser.add_argument("--changed-since", metavar="REF", help="validate only the roots changed since REF")
    args = parser.parse_args()

    roots = find_roots()
    if args.changed_since:
        files = changed_files(args.changed_since)
        if not FULL_RUN_FILES.isdisjoint(files):
            print("::notice::the validation itself changed, so every root is validated", file=sys.stderr)
        else:
            roots = changed_roots(roots, files)
    if args.paths:
        prefixes = [PurePosixPath(p).as_posix() for p in args.paths]
        roots = {r for r in roots if any(is_below(r, p) for p in prefixes)}
    for root in sorted(roots):
        print(root)


if __name__ == "__main__":
    main()
