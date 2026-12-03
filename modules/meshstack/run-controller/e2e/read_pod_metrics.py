#!/usr/bin/env python3
"""Read the metrics of a pod through the API server's pod proxy, for a `data "external"`.

The admin kubeconfig is ephemeral in the e2e module and cannot go into a data source query, so the
script reads it from the Secrets Manager itself. The controller sees a finished Job a little after
meshStack reports its run, so the script polls until `wait_for` has a sample.

A failure is reported in `error` with an exit code of 0, because OpenTofu reads the data source
again during destroy, and a failed read there would leave the whole test standing.
"""

import base64
import json
import re
import ssl
import sys
import time
import urllib.parse
import urllib.request
from typing import Any

DEADLINE_SECONDS = 180
POLL_INTERVAL_SECONDS = 5
REQUEST_TIMEOUT_SECONDS = 15
SECRETS_MANAGER_ADDRESS = "https://prod.sm.eu01.stackit.cloud"

SAMPLE = re.compile(r"^([a-zA-Z_:][a-zA-Z0-9_:]*)(?:\{(.*)\})?\s+(\S+)")
LABEL = re.compile(r'([a-zA-Z_][a-zA-Z0-9_]*)="((?:[^"\\]|\\.)*)"')
SEGMENT = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]*")


def request(
    url: str, headers: dict[str, str], body: dict[str, str] | None = None, context: ssl.SSLContext | None = None
) -> bytes:
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, headers=headers)  # noqa: S310
    with urllib.request.urlopen(req, timeout=REQUEST_TIMEOUT_SECONDS, context=context) as resp:  # noqa: S310
        return bytes(resp.read())


class MetricsError(Exception):
    pass


def path_of(value: str) -> str:
    """Reject anything but plain path segments, so a query value cannot leave its API path."""
    segments = value.strip("/").split("/")
    if not all(SEGMENT.fullmatch(segment) for segment in segments):
        raise MetricsError(f"not a plain path: {value!r}")
    return "/".join(urllib.parse.quote(segment, safe="") for segment in segments)


def read_kubeconfig(query: dict[str, str]) -> str:
    login = json.loads(
        request(
            f"{SECRETS_MANAGER_ADDRESS}/v1/auth/userpass/login/{path_of(query['secrets_manager_username'])}",
            {"Content-Type": "application/json"},
            {"password": query["secrets_manager_password"]},
        )
    )
    token = login["auth"]["client_token"]
    secret = json.loads(
        request(
            f"{SECRETS_MANAGER_ADDRESS}/v1/{path_of(query['secrets_manager_mount'])}/data/{path_of(query['kubeconfig_path'])}",
            {"X-Vault-Token": token},
        )
    )
    return str(secret["data"]["data"]["kubeconfig"])


def kubeconfig_field(kubeconfig: str, key: str) -> str:
    """Take a scalar from a generated kubeconfig, since the stdlib has no YAML parser."""
    match = re.search(rf"^[\s-]*\"?{re.escape(key)}\"?:\s*\"?([^\s\"]+)", kubeconfig, re.MULTILINE)
    if not match:
        raise MetricsError(f"kubeconfig has no {key}")
    return str(match.group(1))


def parse_samples(text: str, prefix: str) -> list[dict[str, Any]]:
    samples = []
    for line in text.splitlines():
        match = SAMPLE.match(line)
        if not match or not match.group(1).startswith(prefix):
            continue
        name, labels, value = match.groups()
        samples.append({"name": name, "labels": dict(LABEL.findall(labels or "")), "value": float(value)})
    return samples


def read_samples(query: dict[str, str]) -> list[dict[str, Any]]:
    kubeconfig = read_kubeconfig(query)
    server = kubeconfig_field(kubeconfig, "server").rstrip("/")
    if not server.startswith("https://"):
        raise MetricsError("kubeconfig server is not an https URL")
    ca = base64.b64decode(kubeconfig_field(kubeconfig, "certificate-authority-data")).decode()
    headers = {"Authorization": f"Bearer {kubeconfig_field(kubeconfig, 'token')}"}
    context = ssl.create_default_context(cadata=ca)
    namespace = path_of(query["namespace"])

    deadline = time.monotonic() + DEADLINE_SECONDS
    while True:
        selector = urllib.parse.quote(query["pod_label_selector"])
        pods = json.loads(
            request(f"{server}/api/v1/namespaces/{namespace}/pods?labelSelector={selector}", headers, context=context)
        )
        running = [
            p
            for p in pods["items"]
            if p["status"].get("phase") == "Running" and "deletionTimestamp" not in p["metadata"]
        ]
        if len(running) != 1:
            raise MetricsError(
                f"expected one running pod {query['pod_label_selector']} in {namespace}, found {len(running)}"
            )
        pod = path_of(running[0]["metadata"]["name"])
        port = path_of(query["port"])

        metrics = request(
            f"{server}/api/v1/namespaces/{namespace}/pods/{pod}:{port}/proxy/metrics", headers, context=context
        )
        samples = parse_samples(metrics.decode(), query["metric_prefix"])
        if any(s["name"] == query["wait_for"] for s in samples) or time.monotonic() >= deadline:
            return samples
        time.sleep(POLL_INTERVAL_SECONDS)


def main() -> None:
    query = json.load(sys.stdin)
    try:
        samples, error = read_samples(query), ""
    except (MetricsError, OSError, KeyError, ValueError) as e:
        samples, error = [], f"{type(e).__name__}: {e}"
    print(json.dumps({"samples": json.dumps(samples), "error": error}))


if __name__ == "__main__":
    main()
