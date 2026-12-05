#!/usr/bin/env python3
"""Cross-check symbol audit against original Mach-O chained-fixup strengths."""
import csv
import json
import re
import sys

if len(sys.argv) != 3:
    raise SystemExit("usage: import-report.py audit.json chained-fixups.txt")
with open(sys.argv[1]) as f:
    audit = json.load(f)
with open(sys.argv[2]) as f:
    chained = f.read()
rows = {}
for weak, name in re.findall(
    r"lib_ordinal\s*=\s*\d+ \(SwiftUI\)\n\s*weak_import\s*=\s*([01])\n\s*name_offset\s*=\s*\d+ \(([^\n]+)\)",
    chained,
):
    rows[name] = min(rows.get(name, 1), int(weak))
matches = set(audit["matched"])
missing = set(audit["unmatched"])
if set(rows) != (matches | missing):
    raise SystemExit("chained imports disagree with export audit")
out = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
out.writerow(["bind", "export-name", "symbol"])
for name, weak in sorted(rows.items()):
    out.writerow(["weak" if weak else "strong", "matched" if name in matches else "unmatched", name])
