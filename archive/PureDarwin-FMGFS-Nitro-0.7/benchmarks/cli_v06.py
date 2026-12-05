#!/usr/bin/env python3
"""Compare full dry-run launcher process overhead using an existing installed runtime."""
import argparse,json,pathlib,statistics,subprocess,sys,time
p=argparse.ArgumentParser();p.add_argument('--old',required=True,type=pathlib.Path);p.add_argument('--store',required=True,type=pathlib.Path);p.add_argument('--id',required=True);p.add_argument('--runs',type=int,default=24);p.add_argument('--output',type=pathlib.Path,required=True);a=p.parse_args()
if not 1<=a.runs<=100:raise SystemExit('runs must be 1..100')
roots={'v0.5':a.old.resolve(),'v0.6':pathlib.Path(__file__).resolve().parents[1]};args={v:[sys.executable,str(root/'pd-chromium'),'--store',str(a.store),'run',a.id,'--dry-run'] for v,root in roots.items()};samples={k:[] for k in roots}
for cmd in args.values():subprocess.run(cmd,check=True,stdout=subprocess.DEVNULL)
for i in range(a.runs):
 for k in (roots if i%2==0 else reversed(roots)):
  t=time.perf_counter_ns();subprocess.run(args[k],check=True,stdout=subprocess.DEVNULL);samples[k].append(round((time.perf_counter_ns()-t)/1e6,3))
r={'method':'interleaved CLI process dry runs, not browser startup or page timing','python':sys.executable,'samples_ms':samples,'median_ms':{k:round(statistics.median(v),3) for k,v in samples.items()}};a.output.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r['median_ms']))
