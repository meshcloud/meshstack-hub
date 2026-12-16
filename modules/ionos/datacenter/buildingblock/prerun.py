#!/usr/bin/env python3
"""Create the IONOS Cloud users of the project's members that don't exist yet.

Users are never deleted: IONOS Cloud keeps a deleted user's email reserved, see the platform README.
Terraform then only looks the users up and manages group membership.
"""

from __future__ import annotations

import base64
import json
import os
import secrets
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

API = "https://api.ionos.com/cloudapi/v6"
REQUEST_TIMEOUT_SECONDS = 300
PAGE_SIZE = 100


class ApiError(Exception):
    pass


def info(message: str) -> None:
    print(f"[ionos-users] {message}")


def fail(message: str) -> None:
    print(f"[ionos-users] ERROR: {message}", file=sys.stderr)
    if user_message_file := os.environ.get("MESHSTACK_USER_MESSAGE", ""):
        with Path(user_message_file).open("a", encoding="utf-8") as handle:
            handle.write(f"IONOS Cloud user creation failed: {message}\n")
    sys.exit(1)


def call(method: str, url: str, body: dict[str, Any] | None = None) -> tuple[dict[str, Any], dict[str, str]]:
    # Basic auth, as the provider does with the same variables: a token would expire.
    credentials = f"{os.environ['IONOS_USERNAME']}:{os.environ['IONOS_PASSWORD']}".encode()
    headers = {"Authorization": f"Basic {base64.b64encode(credentials).decode()}", "Content-Type": "application/json"}
    data = json.dumps(body).encode("utf-8") if body is not None else None
    req = urllib.request.Request(url, data=data, headers=headers, method=method)  # noqa: S310
    try:
        with urllib.request.urlopen(req, timeout=60) as response:  # noqa: S310
            raw = response.read().decode("utf-8")
            return (json.loads(raw) if raw else {}), dict(response.headers)
    except urllib.error.HTTPError as error:
        raise ApiError(
            f"{method} {url} returned HTTP {error.code}: {error.read().decode('utf-8', 'replace')[:500]}"
        ) from None
    except urllib.error.URLError as error:
        raise ApiError(f"{method} {url} failed: {error.reason}") from None


def existing_emails() -> set[str]:
    emails: set[str] = set()
    offset = 0
    while True:
        page, _ = call("GET", f"{API}/um/users?depth=1&offset={offset}&limit={PAGE_SIZE}")
        items = page.get("items", [])
        emails |= {item["properties"]["email"].lower() for item in items}
        if len(items) < PAGE_SIZE:
            return emails
        offset += PAGE_SIZE


def wait_for(request_status_url: str) -> None:
    deadline = time.monotonic() + REQUEST_TIMEOUT_SECONDS
    while time.monotonic() < deadline:
        status, _ = call("GET", request_status_url)
        state = status.get("metadata", {}).get("status")
        if state == "DONE":
            return
        if state == "FAILED":
            raise ApiError(f"request {request_status_url} failed: {status.get('metadata', {}).get('message')}")
        time.sleep(5)
    raise ApiError(f"request {request_status_url} did not finish within {REQUEST_TIMEOUT_SECONDS}s")


def create_user(user: dict[str, Any], *, force_sec_auth: bool) -> None:
    # Nobody learns this password: users set their own through "Forgot password" at the DCD login.
    body = {
        "properties": {
            "firstname": user["firstName"],
            "lastname": user["lastName"],
            "email": user["email"],
            "password": secrets.token_urlsafe(24),
            "administrator": False,
            "forceSecAuth": force_sec_auth,
            "active": True,
        }
    }
    _, headers = call("POST", f"{API}/um/users", body)
    if (location := headers.get("Location")) is not None:
        wait_for(location)


def project_users(run_input: str) -> list[dict[str, Any]]:
    run = json.loads(run_input)
    inputs = run["spec"]["buildingBlock"]["spec"]["inputs"]
    users_input = next(item for item in inputs if item["key"] == "users")
    return json.loads(users_input["value"])


def main() -> None:
    if len(sys.argv) > 1 and sys.argv[1].upper() == "DESTROY":
        info("destroy run, no users to create")
        return

    users = project_users(sys.stdin.read())
    force_sec_auth = os.environ.get("IONOS_USER_FORCE_SEC_AUTH", "true").lower() == "true"

    existing = existing_emails()
    missing = [u for u in users if u["email"].lower() not in existing]
    info(f"{len(users)} project user(s), {len(missing)} to create")

    failures = []
    for user in missing:
        try:
            create_user(user, force_sec_auth=force_sec_auth)
            info(f"created {user['email']}")
        except ApiError as error:
            # Usernames are unique across all contracts, and this contract can't see the user that holds it.
            if "VDC-0-7" in str(error):
                failures.append(
                    f"{user['email']} already has an IONOS Cloud user outside this contract, or had one deleted here,"
                    " so this contract can't create one. IONOS support has to move or purge that user"
                )
            else:
                failures.append(f"{user['email']}: {error}")

    if failures:
        fail("; ".join(failures))


if __name__ == "__main__":
    try:
        main()
    except ApiError as error:
        fail(str(error))
