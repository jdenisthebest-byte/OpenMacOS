#!/usr/bin/env python3
from pathlib import Path
import re
import shutil
import sys

upstream, target = [Path(p) for p in sys.argv[1:]]
sources = upstream / 'Sources/OpenCombine'
helpers = upstream / 'Sources/COpenCombineHelpers/include'
for entry in sources.rglob('*.swift'):
    dest = target / 'Swift' / entry.relative_to(sources)
    dest.parent.mkdir(parents=True, exist_ok=True)
    code = re.sub(r'\bOpenCombine\.', 'Combine.', entry.read_text())
    # Upstream inlinable initializers access resilient stored properties.
    # Keep their bodies, but compile them as ordinary out-of-line functions.
    code = re.sub(r'(?m)^\s*@inlinable[ \t]*\n', '\n', code)
    dest.write_text(code)
shims = target / 'COpenCombineHelpers'
shims.mkdir(parents=True, exist_ok=True)
shutil.copyfile(helpers / 'COpenCombineHelpers.h', shims / 'COpenCombineHelpers.h')
(shims / 'module.modulemap').write_text('module COpenCombineHelpers { header "COpenCombineHelpers.h" export * }\n')
for entry in Path(__file__).parent.glob("*.swift"):
    shutil.copyfile(entry, target / "Swift" / ("PD-" + entry.name))
