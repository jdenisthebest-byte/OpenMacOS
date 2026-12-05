#!/usr/bin/env python3
"""Compare full-process launch planning only, not actual browser startup/navigation."""
import argparse,json,pathlib,statistics,subprocess,sys,time
p=argparse.ArgumentParser(description=__doc__);p.add_argument('--old',required=True,type=pathlib.Path);p.add_argument('--fast',required=True,type=pathlib.Path);p.add_argument('--store',required=True,type=pathlib.Path);p.add_argument('--id',required=True);p.add_argument('--runs',type=int,default=40);p.add_argument('--output',required=True,type=pathlib.Path);a=p.parse_args()
if not 2<=a.runs<=100:raise SystemExit('runs must be 2..100')
common=['--store',str(a.store.resolve()),'run',a.id,'--cache-mib','512','--url','https://example.org/','--dry-run']
commands={'v0.6 Python':[sys.executable,str(a.old.resolve()/'pd-chromium'),*common],'v0.7 native':[str(a.fast.resolve()),*common]}
plans={k:json.loads(subprocess.check_output(v)) for k,v in commands.items()}
assert len({tuple(x['argv']) for x in plans.values()})==1,'different launch arguments'
samples={k:[] for k in commands}
for i in range(a.runs):
    for k in (commands if i%2==0 else reversed(commands)):
        t=time.perf_counter_ns();subprocess.run(commands[k],check=True,stdout=subprocess.DEVNULL);samples[k].append(round((time.perf_counter_ns()-t)/1e6,3))
result={'method':'interleaved full-process dry-run; same installed runtime, URL and persistent cache profile; no browser process launched or URL requested','python':sys.executable,'runs_per_version':a.runs,'samples_ms':samples,'median_ms':{k:round(statistics.median(v),3) for k,v in samples.items()},'min_ms':{k:min(v) for k,v in samples.items()},'max_ms':{k:max(v) for k,v in samples.items()}}
a.output.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result['median_ms']))
