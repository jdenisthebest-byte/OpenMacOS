#!/usr/bin/env python3
"""Compare actual Chromium executable --version invocation, not graphical launch."""
import argparse, json, os, pathlib, statistics, subprocess, sys, tempfile, time
ROOT=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT))
import fmg
from fmg_browser import digest
p=argparse.ArgumentParser(description=__doc__);p.add_argument('--fmg',type=pathlib.Path,required=True);p.add_argument('--deb',type=pathlib.Path,required=True);p.add_argument('--output',type=pathlib.Path,required=True);p.add_argument('--runs',type=int,default=15);a=p.parse_args()
if not 1<=a.runs<=100:raise ValueError('runs must be 1..100')
with tempfile.TemporaryDirectory(prefix='fmg-version-bench-') as d:
 d=pathlib.Path(d)
 with fmg.Image(a.fmg) as im:im.unpack(d/'fmg',workers=4)
 subprocess.run(['dpkg-deb','-x',str(a.deb),str(d/'deb')],check=True)
 executables={'FMG':d/'fmg'/'chromium','DEB':d/'deb'/'usr/lib/chromium'/'chromium'}
 assert len({digest(v) for v in executables.values()})==1
 records={k:[] for k in executables};versions={}
 for i in range(a.runs+1):
  for k in (executables if i%2==0 else reversed(executables)):
   t=time.perf_counter_ns();r=subprocess.run([str(executables[k]),'--version'],check=True,capture_output=True,text=True,timeout=10);elapsed=(time.perf_counter_ns()-t)/1e6
   versions[k]=r.stdout.strip()
   if i:records[k].append(round(elapsed,3))
 assert len(set(versions.values()))==1
 result={'method':'Interleaved execution of the same SHA-256-matched Chromium binary extracted from FMG and DEB, --version only, 1 warmup per format, warm OS file cache. Not launch to first window, navigation, or renderer readiness. No security flags modified.','runs':a.runs,'version':versions['FMG'],'samples_ms':records,'median_ms':{k:round(statistics.median(v),3) for k,v in records.items()}}
 a.output.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))
