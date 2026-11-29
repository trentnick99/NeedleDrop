#!/usr/bin/env python3
"""Prints the latest builds' TestFlight status and the internal testing groups for the app.
Reads ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH and BUNDLE_ID. Never prints keys."""
import json
import os
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

import jwt

API = "https://api.appstoreconnect.apple.com/v1"
key = Path(os.environ["ASC_KEY_PATH"]).read_text()


def get(path):
    now = int(time.time())
    token = jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"},
                       key, algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})
    request = urllib.request.Request(API + path, headers={"Authorization": f"Bearer {token}"})
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            return json.loads(response.read())
    except urllib.error.HTTPError as error:
        return {"error": error.code, "detail": error.read().decode("utf-8", "ignore")[:200]}


lines = []
apps = get("/apps?" + urllib.parse.urlencode({"filter[bundleId]": os.environ["BUNDLE_ID"]})).get("data", [])
if not apps:
    lines.append(f"No App Store Connect app found for {os.environ['BUNDLE_ID']}.")
else:
    app = apps[0]
    lines.append(f"App: {app['attributes'].get('name')} ({app['attributes'].get('bundleId')})")
    builds = get(f"/builds?filter[app]={app['id']}&sort=-uploadedDate&limit=5").get("data", [])
    if not builds:
        lines.append("No builds yet.")
    for build in builds:
        a = build["attributes"]
        beta = get(f"/builds/{build['id']}/buildBetaDetail").get("data", {}).get("attributes", {})
        lines.append(f"Build {a.get('version')}: processing={a.get('processingState')} "
                     f"internal-testing={beta.get('internalBuildState')} uploaded={a.get('uploadedDate', '')[:16]} "
                     f"expired={a.get('expired')}")
    for group in get(f"/apps/{app['id']}/betaGroups?limit=20").get("data", []):
        g = group["attributes"]
        testers = get(f"/betaGroups/{group['id']}/betaTesters?limit=50").get("data", [])
        lines.append(f"Group '{g.get('name')}' internal={g.get('isInternalGroup')} testers={len(testers)} "
                     f"auto-distribute={g.get('hasAccessToAllBuilds')}")
    if not get(f"/apps/{app['id']}/betaGroups?limit=1").get("data"):
        lines.append("No TestFlight groups yet: add an Internal Testing group with yourself in App Store Connect › TestFlight.")

print("\n".join(lines))
with open(os.environ.get("GITHUB_STEP_SUMMARY", os.devnull), "a") as summary:
    summary.write("### TestFlight status\n```\n" + "\n".join(lines) + "\n```\n")
