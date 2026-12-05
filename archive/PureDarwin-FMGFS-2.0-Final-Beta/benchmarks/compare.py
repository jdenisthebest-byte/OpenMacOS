#!/usr/bin/env python3
"""Benchmark identical trusted Chromium runtime payloads on the current host."""
import argparse,hashlib,json,os,pathlib,platform,shutil,statistics,subprocess,sys,tempfile,time
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]));import fmg,fmg_v1,fmg_chromium
from fmg_browser import digest
p=argparse.ArgumentParser();p.add_argument('--runtime',default='/usr/lib/chromium');p.add_argument('--output',default='compare.json');p.add_argument('--runs',type=int,default=3);a=p.parse_args();src=pathlib.Path(a.runtime).resolve();fmg_chromium.runtime(src)
def elapsed(fn):
 t=time.perf_counter();r=fn();return (time.perf_counter()-t)*1000,r
def measure(fn):return round(elapsed(fn)[0],3)
def cmd(*args):subprocess.run(args,check=True,stdout=subprocess.DEVNULL)
def extract(image,out):
 with fmg.Image(image) as im:im.unpack(out)
def verify(image):
 with fmg.Image(image) as im:im.verify()
def audit(image,out):
 with fmg.Image(image) as im:im.audit(out)
with tempfile.TemporaryDirectory(prefix='fmg-bench-') as t:
 root=pathlib.Path(t);pkg=root/'pkg';payload=pkg/'usr/lib/chromium';shutil.copytree(src,payload,symlinks=True);(pkg/'DEBIAN').mkdir();(pkg/'DEBIAN/control').write_text('Package: fmg-benchmark-chromium\nVersion: 1.0\nArchitecture: amd64\nMaintainer: FMG benchmark <benchmark@example.invalid>\nDescription: Local identical payload benchmark only\n')
 sizes=sum(x.stat().st_size for x in src.rglob('*') if x.is_file() and not x.is_symlink());records={};paths={}
 for name,fn in [('FMG v1 raw',lambda f:fmg_v1.pack(src,f)),('FMG v2 zstd 6',lambda f:fmg.pack(src,f,6)),('FMG v2 zstd 9',lambda f:fmg.pack(src,f,9)),('DEB zstd 6',lambda f:cmd('dpkg-deb','-Zzstd','-z6','--threads-max=1','--root-owner-group','--build',str(pkg),str(f)))]:
  path=root/(name.replace(' ','-')+('.deb' if name.startswith('DEB') else '.fmg'));pack=measure(lambda:fn(path));paths[name]=path;records[name]={'bytes':path.stat().st_size,'pack_ms':pack,'extract_ms':[]};print(name,records[name],flush=True)
 # Rotate order each repetition. Warm page cache, no dropping caches or privileged tuning.
 names=list(paths)
 for i in range(a.runs):
  for name in names[i%len(names):]+names[:i%len(names)]:
   out=root/'out';path=paths[name]
   if name.startswith('DEB'):ms=measure(lambda:cmd('dpkg-deb','-x',str(path),str(out)));actual=out/'usr/lib/chromium'
   else:ms=measure(lambda:extract(path,out));actual=out
   # verify actual file bytes outside the timed extraction for every run
   if i==0:
    for f in src.rglob('*'):
     rel=f.relative_to(src);dest=actual/rel
     if f.is_symlink():assert dest.is_symlink() and os.readlink(f)==os.readlink(dest)
     elif f.is_file():assert dest.is_file() and digest(f)==digest(dest)
     elif f.is_dir():assert dest.is_dir()
   records[name]['extract_ms'].append(ms);print(name,'run',i,ms,flush=True);shutil.rmtree(out)
 for name,r in records.items():
  r['extract_median_ms']=round(statistics.median(r['extract_ms']),3)
  if not name.startswith('DEB'):r['verify_ms']=measure(lambda:verify(paths[name]))
 key=digest(paths['FMG v2 zstd 6']);store=root/'store';install_ms=measure(lambda:fmg_chromium.install(paths['FMG v2 zstd 6'],store,key));args=fmg_chromium.plan(store,key)
 launch_samples=[measure(lambda:fmg_chromium.plan(store,key)) for i in range(30)]
 # launch actual extracted executable in a regular account; no browser-render claim
 print('launch plan median',statistics.median(launch_samples),flush=True)
 path=paths['FMG v2 zstd 6'];ranges=[]
 with fmg.Image(path) as im:
  e=im.by_path['chromium'];offset=e.length//2
  for _ in range(10):ranges.append(measure(lambda:im.read_range(e,offset,65536)))
  with (src/'chromium').open('rb') as orig:orig.seek(offset);assert im.read_range(e,offset,65536)==orig.read(65536)
 result={'host':platform.platform(),'payload_bytes':sizes,'payload':str(src),'runs':a.runs,'formats':records,'fmg_v2_verified_install_ms':install_ms,'fmg_v2_cached_launch_plan_median_ms':statistics.median(launch_samples),'fmg_v2_random_64k_median_ms':statistics.median(ranges),'notes':'Same runtime files, DEB metadata overhead; warm cache, one pack run per format; DEB extracts without equivalent inline CRC checks, first output of each format SHA-256 compared outside timings. Cached launch plan does not measure browser start or page render. Not Acer or XNU.'}
 pathlib.Path(a.output).write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))
