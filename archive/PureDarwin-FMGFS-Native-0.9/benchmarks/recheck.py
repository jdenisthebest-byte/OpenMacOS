#!/usr/bin/env python3
"""Retime extraction using already-built images from compare.py."""
import pathlib,sys,os,subprocess,tempfile,shutil,time,statistics,json,platform
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]));import fmg,fmg_chromium
from fmg_browser import digest
root=pathlib.Path(sys.argv[1]);outjson=pathlib.Path(sys.argv[2]);src=root/'pkg/usr/lib/chromium'
paths={name:root/f for name,f in [('FMG v1 raw','FMG-v1-raw.fmg'),('FMG v2 zstd 6','FMG-v2-zstd-6.fmg'),('FMG v2 zstd 9','FMG-v2-zstd-9.fmg'),('DEB zstd 6','DEB-zstd-6.deb')]}
r={name:{'bytes':p.stat().st_size,'extract_ms':[]} for name,p in paths.items()}
result={'host':platform.platform(),'payload_bytes':sum(p.stat().st_size for p in src.rglob('*') if p.is_file()),'formats':r,'note':'Same Chromium runtime files. Warm page cache; separate fresh output directory per run; DEB extraction is dpkg-deb -x, FMG verifies CRC on unpack. Not measured on XNU or Acer. No cold OS-cache claim.'}
def save():outjson.write_text(json.dumps(result,indent=2)+'\n')
def timed(fn):t=time.perf_counter();fn();return round((time.perf_counter()-t)*1000,3)
def unpack(p,out):
 with fmg.Image(p) as im:im.unpack(out)
with tempfile.TemporaryDirectory(prefix='fmg-retime-') as d:
 d=pathlib.Path(d);names=list(paths)
 for i in range(3):
  for name in names[i:]+names[:i]:
   path=paths[name];out=d/'out';deb=name.startswith('DEB')
   if deb:ms=timed(lambda:subprocess.run(['dpkg-deb','-x',str(path),str(out)],check=True));actual=out/'usr/lib/chromium'
   else:ms=timed(lambda:unpack(path,out));actual=out
   r[name]['extract_ms'].append(ms);r[name]['median_ms']=statistics.median(r[name]['extract_ms']);save();print(name,i,ms,flush=True)
   if i==0:
    for p in src.rglob('*'):
     if p.is_file():assert digest(p)==digest(actual/p.relative_to(src))
    r[name]['byte_audit_passed']=True;save()
   shutil.rmtree(out)
 p=paths['FMG v2 zstd 9'];key=digest(p);store=d/'store';result['verified_install_ms']=timed(lambda:fmg_chromium.install(p,store,key));result['cached_launch_plan_median_ms']=statistics.median([timed(lambda:fmg_chromium.plan(store,key)) for _ in range(30)]);save()
 with fmg.Image(p) as im:
  e=im.by_path['chromium'];offset=e.length//2
  with (src/'chromium').open('rb') as orig:orig.seek(offset);assert im.read_range(e,offset,65536)==orig.read(65536)
  result['random_64KiB_read_median_ms']=statistics.median([timed(lambda:im.read_range(e,offset,65536)) for _ in range(10)]);save()
 print(json.dumps(result,indent=2),flush=True)
