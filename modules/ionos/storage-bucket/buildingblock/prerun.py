#!/usr/bin/env python3
"""Look up the IONOS Cloud users of the project's members and write them to ionos_users.json.

The provider's user data source fails for an email without a user, and a member whose user the
datacenter building block hasn't created yet must not fail the run. Runs before every plan, apply
and destroy, so a later run picks up users created in the meantime.
"""

from __future__ import annotations

import base64
import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

API = "https://api.ionos.com/cloudapi/v6"
PAGE_SIZE = 100
OUTPUT = Path("ionos_users.json")


def fail(message: str) -> None:
    print(f"[ionos-users] ERROR: {message}", file=sys.stderr)
    if user_message_file := os.environ.get("MESHSTACK_USER_MESSAGE", ""):
        with Path(user_message_file).open("a", encoding="utf-8") as handle:
            handle.write(f"Looking up IONOS Cloud users failed: {message}\n")
    sys.exit(1)


def get(url: str) -> dict[str, Any]:
    credentials = f"{os.environ['IONOS_USERNAME']}:{os.environ['IONOS_PASSWORD']}".encode()
    headers = {"Authorization": f"Basic {base64.b64encode(credentials).decode()}"}
    req = urllib.request.Request(url, headers=headers)  # noqa: S310
    try:
        with urllib.request.urlopen(req, timeout=60) as response:  # noqa: S310
            return json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as error:
        fail(f"GET {url} returned HTTP {error.code}: {error.read().decode('utf-8', 'replace')[:500]}")
    except urllib.error.URLError as error:
        fail(f"GET {url} failed: {error.reason}")
    raise AssertionError  # fail() exits


def contract_users() -> dict[str, dict[str, Any]]:
    users: dict[str, dict[str, Any]] = {}
    offset = 0
    while True:
        items = get(f"{API}/um/users?depth=1&offset={offset}&limit={PAGE_SIZE}").get("items", [])
        for item in items:
            props = item["properties"]
            users[props["email"].lower()] = {"id": item["id"], "administrator": bool(props.get("administrator"))}
        if len(items) < PAGE_SIZE:
            return users
        offset += PAGE_SIZE


def project_emails(run_input: str) -> list[str]:
    inputs = json.loads(run_input)["spec"]["buildingBlock"]["spec"]["inputs"]
    users_input = next(item for item in inputs if item["key"] == "users")
    return [user["email"].lower() for user in json.loads(users_input["value"])]


def main() -> None:
    if not all(os.environ.get(name, "") for name in ("IONOS_USERNAME", "IONOS_PASSWORD")):
        fail("IONOS_USERNAME and IONOS_PASSWORD are not set.")

    emails = project_emails(sys.stdin.read())
    existing = contract_users()
    found = {email: existing[email] for email in emails if email in existing}
    OUTPUT.write_text(json.dumps(found, indent=2) + "\n", encoding="utf-8")
    print(f"[ionos-users] {len(found)} of {len(emails)} project user(s) have an IONOS Cloud user")


if __name__ == "__main__":
    main()
