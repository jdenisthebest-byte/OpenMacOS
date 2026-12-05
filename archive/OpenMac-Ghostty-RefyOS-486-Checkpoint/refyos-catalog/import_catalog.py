#!/usr/bin/env python3
"""Create an OpenMac queue from saved RefyOS compatibility-page HTML; never launches apps."""
import argparse
import collections
import hashlib
import json
from html.parser import HTMLParser
from pathlib import Path

PAGE = "https://refyos.com/compatibility/"
MAIN_STATUSES = {"works", "partial", "progress", "surveyed"}


class CatalogParser(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=False)
        self.captures = []
        self.current = None

    def handle_starttag(self, tag, attrs):
        fields = dict(attrs)
        if tag == "script" and fields.get("id") == "compat-data":
            if fields.get("type") != "application/json" or self.current is not None:
                raise ValueError("Unexpected RefyOS catalog script")
            self.current = []

    def handle_data(self, text):
        if self.current is not None:
            self.current.append(text)

    def handle_endtag(self, tag):
        if tag == "script" and self.current is not None:
            self.captures.append("".join(self.current))
            self.current = None


def workstream(x):
    if x["kind"] == "Electron":
        return "common-electron-runtime"
    if x["id"] in {"vlc", "iina", "reaper", "hornet-doin"}:
        return "media-audio-native"
    if x["id"] in {"rectangle", "hammerspoon", "linearmouse", "monitorcontrol", "alttab", "maccy", "keepingyouawake", "swiftbar", "itsycal", "stats"}:
        return "desktop-integration"
    if x["kind"] == "Command line":
        return "offline-cli-loader"
    if x["kind"] == "Qt":
        return "qt-runtime"
    if "SwiftUI" in x["kind"]:
        return "swiftui-foundation"
    if x["kind"] == "Built-in tools":
        return "base-system-inventory"
    return "native-app-launch"


def acquisition(x):
    if x["kind"] == "Built-in tools":
        return "verify locally shipped tool; not a third-party application"
    if not x.get("source"):
        return "official source not supplied by upstream; identify it before acquisition"
    if "apps.apple.com/" in x["source"]:
        return "official App Store listing; obtain an authorized Intel-compatible artifact"
    if x.get("license") == "Proprietary":
        return "obtain official artifact; independently check license, account, and Intel availability"
    if not x.get("license"):
        return "release terms not supplied by upstream; verify vendor terms"
    return "verify official artifact and Intel slice; do not infer redistribution permission"


def smoke(x):
    group = workstream(x)
    if group == "offline-cli-loader":
        return "Confirm Intel binary identity, then check version and a deterministic offline subcommand where available."
    if group == "media-audio-native":
        return "Verify a real app window; then test a local media session, separating audio, decode, and optional plugin support."
    if group == "desktop-integration":
        return "Verify actual menu item or window, then separately test the permission-dependent feature."
    if group == "base-system-inventory":
        return "Check locally installed executable identity and a harmless offline command."
    return "Verify dependency loading and a real window before attempting a local app workflow."


def row(x):
    return {
        "id": x["id"],
        "app": x["name"],
        "kind": x["kind"],
        "source": x.get("source"),
        "refyos": {
            "reported_status": x["status"],
            "reported_version": x.get("version"),
            "reported_tested_date": x.get("tested"),
            "reported_minimum_macos": x.get("min_macos"),
            "reported_import_coverage_percent": x.get("coverage"),
            "reported_license": x.get("license"),
        },
        "openmac": {
            "scope_state": "queued behind Ghostty",
            "catalog_launch_result": "not tested in this catalog pass",
            "verified_artifact_version": None,
            "verified_binary_sha256": None,
            "actual_window": None,
            "workflow_pass": None,
        },
        "planned_workstream": workstream(x),
        "acquisition_check": acquisition(x),
        "planned_smoke_test": smoke(x),
    }


def main():
    p = argparse.ArgumentParser()
    p.add_argument("saved_html", type=Path)
    p.add_argument("--captured-at", required=True)
    p.add_argument("-o", "--output", type=Path, required=True)
    args = p.parse_args()
    parser = CatalogParser()
    parser.feed(args.saved_html.read_text(encoding="utf-8"))
    raw, = parser.captures
    source = json.loads(raw)
    apps = source["apps"]
    plugins = source["plugins"]
    for entries in [apps, plugins]:
        if not entries or len({x["id"] for x in entries}) != len(entries):
            raise ValueError("Empty or duplicate RefyOS catalog entries")
        if {x["status"] for x in entries} - MAIN_STATUSES:
            raise ValueError("Unrecognized RefyOS status; review importer")
    queue = {
        "provenance": {
            "source_page": PAGE,
            "catalog_payload_sha256": hashlib.sha256(raw.encode("utf-8")).hexdigest(),
            "published_list_updated": source["updated"],
            "captured_at_utc": args.captured_at,
            "scope_note": "Upstream metadata is attributed to RefyOS. No unverified OpenMac launches or workflows are asserted.",
        },
        "execution_gate": {
            "required_first": "Ghostty 1.4.0 original Intel app",
            "proof": "Real Ghostty terminal window and visible output of an interactively typed command",
            "other_app_launches_before_gate": False,
        },
        "scope_counts": {
            "main_catalog_rows": len(apps),
            "gui_apps": sum(x["kind"] not in {"Command line", "Built-in tools"} for x in apps),
            "standalone_cli_apps": sum(x["kind"] == "Command line" for x in apps),
            "built_in_tools_rows": sum(x["kind"] == "Built-in tools" for x in apps),
            "separate_audio_plugins": len(plugins),
            "refyos_main_status_totals": dict(collections.Counter(x["status"] for x in apps)),
            "refyos_plugin_status_totals": dict(collections.Counter(x["status"] for x in plugins)),
        },
        "gui_apps": [row(x) for x in apps if x["kind"] not in {"Command line", "Built-in tools"}],
        "standalone_cli_apps": [row(x) for x in apps if x["kind"] == "Command line"],
        "built_in_tools_inventory": [row(x) for x in apps if x["kind"] == "Built-in tools"],
        "separate_audio_plugins": [
            {
                "id": x["id"], "plugin": x["name"], "vendor": x.get("vendor"),
                "source": x.get("source"), "reported_version": x.get("version"),
                "reported_status": x["status"], "reported_tested_date": x.get("tested"),
                "reported_license": x.get("license"), "reported_host": x.get("host"),
                "reported_formats": x.get("formats"),
                "openmac_scope_state": "separate host-dependent test; not started",
            }
            for x in plugins
        ],
    }
    args.output.write_text(json.dumps(queue, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
