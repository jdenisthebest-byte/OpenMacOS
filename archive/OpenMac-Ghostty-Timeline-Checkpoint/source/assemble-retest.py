"""Assemble a new sparse QEMU test disk without changing its GPT or base."""
from pathlib import Path
import importlib.util
import sys
spec=importlib.util.spec_from_file_location(
    'update', 'PureDarwin-App-Compatibility-0.9-Update/apply-update.py')
m=importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
base,root,out=map(Path,sys.argv[1:])
start,length=m.GEOMETRY
assert root.stat().st_size==length
with base.open('rb') as b, root.open('rb') as r, out.open('xb') as o:
    assert m.raw_geometry(b)==(start,length)
    b.seek(0)
    m.exact_transfer(b,o,start,overwrite=False)
    m.exact_transfer(r,o,length,overwrite=False)
    b.seek(start+length)
    m.exact_transfer(b,o,base.stat().st_size-start-length,overwrite=False)
    o.truncate(base.stat().st_size)
