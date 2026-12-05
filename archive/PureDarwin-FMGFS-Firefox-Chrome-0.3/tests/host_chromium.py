#!/usr/bin/env python3
"""Package, extract, audit and version-check a local Linux Chromium runtime.

Page rendering is tested separately by render_cdp.py, which respects managed
URLBlocklist policy and refuses to bypass it.
"""
import argparse, json, pathlib, subprocess, sys, tempfile, time
ROOT=pathlib.Path(__file__).resolve().parents[1]; sys.path.insert(0,str(ROOT)); import fmg
p=argparse.ArgumentParser(description=__doc__); p.add_argument('runtime',nargs='?',default='/usr/lib/chromium'); a=p.parse_args()
src=pathlib.Path(a.runtime).resolve()
if not (src/'chromium').is_file(): raise SystemExit('provide a Chromium runtime directory containing chromium')
with tempfile.TemporaryDirectory(prefix='fmg-chromium-') as td:
    root=pathlib.Path(td); image=root/'Chromium.fmg'; output=root/'runtime'
    start=time.perf_counter(); fmg.pack(src,image); pack=(time.perf_counter()-start)*1000
    start=time.perf_counter()
    with fmg.Image(image) as im: im.unpack(output)
    unpack=(time.perf_counter()-start)*1000
    with fmg.Image(image) as im: im.audit(output)
    version=subprocess.run([str(output/'chromium'),'--version'],capture_output=True,text=True,timeout=20)
    if version.returncode: raise SystemExit(version.stderr or 'extracted Chromium --version failed')
    print(json.dumps({'test':'Linux Chromium package/extract/audit/version only; not XNU',
        'image_bytes':image.stat().st_size,'pack_ms':round(pack,2),'unpack_ms':round(unpack,2),
        'tree_audit_passed':True,'version_exit_code':version.returncode,'version':version.stdout.strip(),
        'page_render':'not attempted here; use tests/render_cdp.py, which respects managed browser policies'},indent=2))
