#!/usr/bin/env python3
"""Convert a 7-Zip technical ext filesystem listing into an offline inventory."""
import json
import sys

entries = {}
entry = {}
started = False
def save(row):
    if "Path" not in row or "Mode" not in row:
        return
    mode = row["Mode"]
    if mode.startswith("l"):
        if not row.get("Symbolic Link"):
            raise ValueError(f"missing link target: {row['Path']}")
        kind, target = "link", row["Symbolic Link"]
    elif mode.startswith("d"):
        kind, target = "dir", ""
    elif mode.startswith("-"):
        kind, target = "file", ""
    else:
        return
    entries["/" + row["Path"].lstrip("/")] = [kind, target]

for line in sys.stdin:
    line = line.rstrip("\r\n")
    if line == "----------":
        started = True
    elif started and not line:
        save(entry)
        entry = {}
    elif started and " = " in line:
        key, value = line.split(" = ", 1)
        entry[key] = value
save(entry)
if not entries:
    sys.exit("No filesystem paths found.")
json.dump(entries, sys.stdout, sort_keys=True, separators=(",", ":"))
