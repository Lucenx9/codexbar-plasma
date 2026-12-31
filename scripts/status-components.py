#!/usr/bin/env python3
"""Print the public service components of the Claude, OpenAI or xAI status page.

The official CLI reports only the overall status. These pages publish their
component lists without authentication, so this helper reads one fixed feed
per provider and prints a bounded record. Remote prose other than component
names is never emitted.
"""
import argparse
from functools import partial
import json
import os
import re
import selectors
import shutil
import subprocess
import time
import urllib.request

# incident.io serves OpenAI's grouped native feed; Claude uses Atlassian Statuspage.
FEEDS = {
    "claude": ("statuspage", "https://status.claude.com/api/v2/components.json"),
    "openai": ("incidentio", "https://status.openai.com/proxy/status.openai.com"),
    "xai": ("xai", "https://data.x.ai/status/summary.json"),
}
MAXIMUM_BYTES = 1024 * 1024
FETCH_DEADLINE_SECONDS = 12
MAXIMUM_COMPONENTS = 64
MAXIMUM_NAME = 120
# StatusComponents.js rejects longer stdout; print() adds one newline.
MAXIMUM_OUTPUT = 262144
# Matches the upstream CodexBar mapping to the CLI's status indicator values.
INDICATORS = {
    "operational": "none",
    "degraded_performance": "minor",
    "partial_outage": "major",
    "major_outage": "critical",
    "full_outage": "critical",
    "under_maintenance": "maintenance",
}
# Upstream ranks unknown with maintenance when a group takes its worst child.
RANK = {"none": 0, "maintenance": 1, "unknown": 1, "minor": 2, "major": 3, "critical": 4}
# xAI labels disruption as degraded and info as informational, not maintenance.
XAI_INDICATORS = {"available": "none", "info": "info", "disruption": "minor", "outage": "critical"}


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def name_text(value):
    if not isinstance(value, str):
        return ""
    return re.sub(r"[\x00-\x1f\x7f]+", " ", value).strip()[:MAXIMUM_NAME].strip()


def row(name, status, children=()):
    indicator = INDICATORS.get(status, "unknown") if isinstance(status, str) else "unknown"
    return {"name": name, "indicator": indicator, "children": list(children)}


def incident_leaf(component, statuses, default_status):
    if not isinstance(component, dict) or not name_text(component.get("name")):
        return row("", None)
    component_id = component.get("component_id")
    state = statuses.get(component_id, default_status) if isinstance(component_id, str) and component_id.strip() else None
    return row(name_text(component.get("name")), state)


def visible_component(value):
    return isinstance(value, dict) and value.get("hidden") is not True and name_text(value.get("name"))


def incident_group(name, components, leaf):
    children = []
    indicator = "none"
    for component in components:
        if isinstance(component, dict) and component.get("hidden") is True:
            continue
        child = leaf(component)
        indicator = max(indicator, child["indicator"], key=RANK.get)
        if child["name"] and len(children) < MAXIMUM_COMPONENTS:
            children.append(child)
    return {"name": name, "indicator": indicator, "children": children}


def parse_statuspage(payload):
    components = [c for c in payload["components"]
                  if isinstance(c, dict) and isinstance(c.get("id"), str) and name_text(c.get("name"))]
    components.sort(key=lambda c: c.get("position") if isinstance(c.get("position"), int) else 0)
    children = {}
    for component in components:
        if component.get("group") is not True and isinstance(component.get("group_id"), str):
            children.setdefault(component["group_id"], []).append(
                row(name_text(component["name"]), component.get("status")))
    rows = []
    for component in components:
        if component.get("group") is True:
            rows.append(row(name_text(component["name"]), component.get("status"),
                            children.get(component["id"], [])[:MAXIMUM_COMPONENTS]))
        elif component.get("group_id") is None:
            rows.append(row(name_text(component["name"]), component.get("status")))
    return rows


def parse_incidentio(payload):
    summary = payload["summary"]
    affected = summary.get("affected_components")
    # An unreadable collection cannot establish that unlisted services are healthy.
    default_status = "operational" if affected is None or isinstance(affected, list) else None
    if not isinstance(affected, list):
        affected = []
    # As upstream, an affected entry without a status leaves the component operational.
    statuses = {a["component_id"]: a["status"] for a in affected
                if isinstance(a, dict) and isinstance(a.get("component_id"), str) and isinstance(a.get("status"), str)}

    leaf = partial(incident_leaf, statuses=statuses, default_status=default_status)

    rows = []
    for item in summary["structure"]["items"]:
        if not isinstance(item, dict):
            continue
        group, component = item.get("group"), item.get("component")
        if visible_component(group):
            components = group.get("components")
            if not isinstance(components, list):
                rows.append(row(name_text(group["name"]), None))
                continue
            rows.append(incident_group(name_text(group["name"]), components, leaf))
        elif visible_component(component):
            rows.append(leaf(component))
    return rows


def parse_xai(payload):
    components = payload["components"]
    if not isinstance(components, list):
        raise ValueError("components")
    rows = []
    for component in components:
        if not isinstance(component, dict) or not name_text(component.get("name")):
            continue
        state = component.get("status")
        component_id = component.get("id")
        indicator = (XAI_INDICATORS.get(state, "unknown")
                     if isinstance(state, str) and isinstance(component_id, str) and component_id.strip()
                     else "unknown")
        rows.append({"name": name_text(component["name"]), "indicator": indicator, "children": []})
    return rows


def within_output(rows):
    """Keep leading rows and children whose printed record fits the reader's limit.

    Default json.dumps output composes: each list item adds its own length plus
    a ", " separator, so the budget is exact. Group indicators were computed
    before trimming, so a dropped child never lowers its group's severity.
    """
    budget = MAXIMUM_OUTPUT - 1 - len(json.dumps({"status": "ok", "components": []}))
    kept = []
    for value in rows:
        group = {**value, "children": []}
        cost = len(json.dumps(group)) + (2 if kept else 0)
        if cost > budget:
            break
        budget -= cost
        for child in value["children"]:
            cost = len(json.dumps(child)) + (2 if group["children"] else 0)
            if cost > budget:
                break
            budget -= cost
            group["children"].append(child)
        kept.append(group)
    return kept


def parse(kind, raw):
    parser = {"incidentio": parse_incidentio, "statuspage": parse_statuspage, "xai": parse_xai}[kind]
    rows = parser(json.loads(raw))
    if not rows:
        raise ValueError("empty")
    return within_output(rows[:MAXIMUM_COMPONENTS])


def read_bounded_output(stream, maximum, deadline):
    raw = bytearray()
    with selectors.DefaultSelector() as selector:
        selector.register(stream, selectors.EVENT_READ)
        while True:
            remaining = deadline - time.monotonic()
            if remaining <= 0 or not selector.select(remaining):
                raise ValueError("timeout")
            chunk = os.read(stream.fileno(), min(65536, maximum + 1 - len(raw)))
            if not chunk:
                return bytes(raw)
            raw.extend(chunk)
            if len(raw) > maximum:
                raise ValueError("size")


def fetch_curl(curl, url):
    # curl races address families instead of waiting ten seconds per dead IPv6
    # address. Keep its own bounds and enforce a second byte/deadline limit here.
    command = [curl, "--disable", "--silent", "--fail", "--proto", "=https",
               "--connect-timeout", "5", "--max-time", "10", "--max-filesize", str(MAXIMUM_BYTES),
               "--header", "Accept: application/json", "--user-agent", "codexbar-plasma",
               "--write-out", "\n%{http_code}", url]
    with subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL) as process:
        deadline = time.monotonic() + FETCH_DEADLINE_SECONDS
        maximum = MAXIMUM_BYTES + 4  # Newline and three-digit HTTP status.
        try:
            raw = read_bounded_output(process.stdout, maximum, deadline)
            code = process.wait(timeout=max(0.01, deadline - time.monotonic()))
            if code != 0 or not raw.endswith(b"\n200"):
                raise ValueError("http")
            return raw[:-4]
        finally:
            if process.poll() is None:
                process.kill()


def fetch(url):
    curl = shutil.which("curl")
    if curl:
        return fetch_curl(curl, url)
    request = urllib.request.Request(url, headers={"Accept": "application/json", "User-Agent": "codexbar-plasma"})
    with urllib.request.build_opener(NoRedirect).open(request, timeout=10) as response:
        if response.status != 200:
            raise ValueError("http")
        raw = response.read(MAXIMUM_BYTES + 1)
        # A bounded HTTPResponse.read can return early without raising IncompleteRead.
        if len(raw) > MAXIMUM_BYTES or response.length:
            raise ValueError("body")
    return raw


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--provider", required=True, choices=sorted(FEEDS))
    args = parser.parse_args()
    kind, url = FEEDS[args.provider]
    try:
        record = {"status": "ok", "components": parse(kind, fetch(url))}
    except Exception:  # noqa: BLE001 - every failure has the same bounded result
        record = {"status": "error"}
    print(json.dumps(record))


if __name__ == "__main__":
    main()
