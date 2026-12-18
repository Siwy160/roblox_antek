"""Open Cloud helper: upload assets and run Luau in a real server.

  python3 -I tools/opencloud.py upload <file> --name <displayName> [--type Model|Decal]
  python3 -I tools/opencloud.py luau <file.luau>

The network proxy adds the x-api-key header; it is sent from here only when
ROBLOX_API_KEY is set. The key is never printed.
"""
import argparse
import json
import os
import sys
import time

import requests

BASE = "https://apis.roblox.com"
UNIVERSE_ID = "10789926303"
PLACE_ID = "97844451154512"
OWNER_USER_ID = "9906119751"
DESCRIPTION = "Kenney kit (CC0) for the fire game"
CONTENT_TYPES = {
    ".glb": "model/gltf-binary",
    ".fbx": "model/fbx",
    ".png": "image/png",
}
POLL_SECONDS = 2
POLL_TIMEOUT_SECONDS = 300
REQUEST_TIMEOUT = 30


class OpenCloudError(Exception):
    def __init__(self, message, logs=None):
        super().__init__(message)
        self.logs = logs or []


def make_session():
    session = requests.Session()
    key = os.environ.get("ROBLOX_API_KEY")
    if key:
        session.headers["x-api-key"] = key
    return session


def content_type(path):
    ext = os.path.splitext(path)[1].lower()
    if ext not in CONTENT_TYPES:
        raise ValueError(f"unsupported file type {ext!r}; use one of {sorted(CONTENT_TYPES)}")
    return CONTENT_TYPES[ext]


def _json(response):
    if response.status_code >= 300:
        raise OpenCloudError(f"HTTP {response.status_code}: {response.text}")
    return response.json()


def _poll(fetch, is_done):
    """Call fetch() every POLL_SECONDS until is_done(result); returns the result."""
    deadline = time.monotonic() + POLL_TIMEOUT_SECONDS
    while True:
        result = fetch()
        if is_done(result):
            return result
        if time.monotonic() > deadline:
            raise OpenCloudError("timed out")
        time.sleep(POLL_SECONDS)


def upload_asset(session, path, display_name, asset_type):
    request = {
        "assetType": asset_type,
        "displayName": display_name,
        "description": DESCRIPTION,
        "creationContext": {"creator": {"userId": OWNER_USER_ID}},
    }
    with open(path, "rb") as f:
        data = f.read()
    files = {
        "request": (None, json.dumps(request), "application/json"),
        "fileContent": (os.path.basename(path), data, content_type(path)),
    }
    op = _json(session.post(f"{BASE}/assets/v1/assets", files=files, timeout=REQUEST_TIMEOUT))
    if not op.get("done"):
        url = f"{BASE}/assets/v1/{op['path']}"
        op = _poll(lambda: _json(session.get(url, timeout=REQUEST_TIMEOUT)), lambda o: o.get("done"))
    if "error" in op:
        raise OpenCloudError(f"upload failed: {json.dumps(op['error'])}")
    return str(op["response"]["assetId"])


def _task_logs(session, task_url):
    body = _json(session.get(f"{task_url}/logs", timeout=REQUEST_TIMEOUT))
    lines = []
    for chunk in body.get("luauExecutionSessionTaskLogs", []):
        lines.extend(chunk.get("messages", []))
    return lines


def run_luau(session, source):
    url = (
        f"{BASE}/cloud/v2/universes/{UNIVERSE_ID}/places/{PLACE_ID}"
        "/luau-execution-session-tasks"
    )
    task = _json(session.post(url, json={"script": source}, timeout=REQUEST_TIMEOUT))
    task_url = f"{BASE}/cloud/v2/{task['path']}"
    final = _poll(
        lambda: _json(session.get(task_url, timeout=REQUEST_TIMEOUT)),
        lambda t: t.get("state") in ("COMPLETE", "FAILED", "CANCELLED"),
    )
    try:
        logs = _task_logs(session, task_url)
    except OpenCloudError:
        logs = []
    if final["state"] != "COMPLETE":
        err = final.get("error") or {}
        raise OpenCloudError(
            f"task {final['state']}: {err.get('code', '')} {err.get('message', '')}".strip(),
            logs,
        )
    return logs, final.get("output", {}).get("results", [])


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    up = sub.add_parser("upload", help="upload a model or image and print its asset id")
    up.add_argument("file")
    up.add_argument("--name", required=True)
    up.add_argument("--type", default="Model", choices=["Model", "Decal"])
    lu = sub.add_parser("luau", help="run a Luau file in a server of the live place")
    lu.add_argument("file")
    args = parser.parse_args(argv)

    session = make_session()
    try:
        if args.command == "upload":
            print(upload_asset(session, args.file, args.name, args.type))
        else:
            with open(args.file) as f:
                source = f.read()
            logs, results = run_luau(session, source)
            for line in logs:
                print(line)
            print("RESULT: " + json.dumps(results))
    except OpenCloudError as e:
        for line in e.logs:
            print(line)
        print(f"OpenCloudError: {e}", file=sys.stderr)
        return 1
    except (OSError, ValueError, requests.RequestException) as e:
        print(f"error: {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
