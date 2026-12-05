#!/usr/bin/env python3
"""Same-file Chromium benchmark. Build individual archives, then rotate extraction tests."""
import argparse,json,os,pathlib,platform,shutil,statistics,subprocess,sys,time
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]))
import fmg,fmg_v04 as old,fmg_chromium
from fmg_browser import digest
FORMATS={'old9':('FMG v0.4 level 9',9),'new9':('FMG v0.5 level 9',9),'new13':('FMG v0.5 level 13',13),'new15':('FMG v0.5 level 15',15),'deb':('DEB zstd level 6',6)}
def elapsed(fn):
 t=time.perf_counter();fn();return round((time.perf_counter()-t)*1000,3)
def unpack(module,archive,dest,workers=None):
 with module.Image(archive) as image:
  if workers is None:image.unpack(dest)
  else:image.unpack(dest,workers=workers)
def compare(src,dest):
 files={p.relative_to(src) for p in src.rglob('*')};assert files=={p.relative_to(dest) for p in dest.rglob('*')}
 for rel in files:
  a=src/rel;b=dest/rel
  if a.is_symlink():assert b.is_symlink() and os.readlink(a)==os.readlink(b)
  elif a.is_dir():assert b.is_dir() and not b.is_symlink()
  else:assert b.is_file() and not b.is_symlink() and digest(a)==digest(b),str(rel)
def main():
 p=argparse.ArgumentParser();p.add_argument('workdir',type=pathlib.Path);p.add_argument('--runtime',default='/usr/lib/chromium');p.add_argument('--output',default='V05-RESULTS.json');p.add_argument('--runs',type=int,default=3);p.add_argument('--workers',type=int,default=4);p.add_argument('--build',choices=FORMATS);a=p.parse_args();os.environ["FMG_WORKERS"]=str(a.workers);src=pathlib.Path(a.runtime).resolve();fmg_chromium.runtime(src);root=a.workdir.resolve();root.mkdir(parents=True,exist_ok=True)
 def archive(k):return root/(k+('.deb' if k=='deb' else '.fmg'))
 if a.build:
  k=a.build;name,level=FORMATS[k];path=archive(k)
  if k=='deb':
   pkg=root/'pkg';payload=pkg/'usr/lib/chromium';shutil.copytree(src,payload,symlinks=True);(pkg/'DEBIAN').mkdir();(pkg/'DEBIAN/control').write_text('Package: fmg-chromium-benchmark\nVersion: 1.0\nArchitecture: amd64\nMaintainer: FMG benchmark <benchmark@example.invalid>\nDescription: Identical local payload benchmark\n')
   ms=elapsed(lambda:subprocess.run(['dpkg-deb','-Zzstd','-z6','--threads-max=1','--root-owner-group','--build',str(pkg),str(path)],check=True,stdout=subprocess.DEVNULL));shutil.rmtree(pkg)
  elif k=='old9':ms=elapsed(lambda:old.pack(src,path,level))
  else:ms=elapsed(lambda:fmg.pack(src,path,level,a.workers))
  r={'bytes':path.stat().st_size,'pack_ms':ms,'extract_ms':[]};(root/(k+'.json')).write_text(json.dumps(r));print(name,r,flush=True);return
 names=[k for k in FORMATS if archive(k).exists() and (root/(k+'.json')).exists()];records={k:json.loads((root/(k+'.json')).read_text()) for k in names}
 assert digest(archive('old9'))==digest(archive('new9')),'same-level output differs'
 for n in range(a.runs):
  for k in names[n%len(names):]+names[:n%len(names)]:
   dest=root/'out';path=archive(k)
   if k=='deb':ms=elapsed(lambda:subprocess.run(['dpkg-deb','-x',str(path),str(dest)],check=True,stdout=subprocess.DEVNULL))
   elif k=='old9':ms=elapsed(lambda:unpack(old,path,dest))
   else:ms=elapsed(lambda:unpack(fmg,path,dest,a.workers))
   records[k]['extract_ms'].append(ms)
   if n==0:compare(src,dest/'usr/lib/chromium' if k=='deb' else dest);records[k]['byte_audit_passed']=True
   shutil.rmtree(dest);print('run',n,k,ms,flush=True)
 for k,r in records.items():r['extract_median_ms']=round(statistics.median(r['extract_ms']),3)
 compact=archive('new13');serial=[]
 for i in range(a.runs):
  dest=root/'serial';serial.append(elapsed(lambda:unpack(fmg,compact,dest,1)));shutil.rmtree(dest)
 store=root/'store';key=digest(compact);install=elapsed(lambda:fmg_chromium.install(compact,store,key));plans=[elapsed(lambda:fmg_chromium.plan(store,key)) for _ in range(50)]
 binary=store/'apps'/key/'runtime'/'chromium';version=subprocess.run([str(binary),'--version'],capture_output=True,text=True,timeout=10,check=True).stdout.strip()
 result={'host':platform.platform(),'payload_bytes':sum(p.stat().st_size for p in src.rglob('*') if p.is_file() and not p.is_symlink()),'workers':a.workers,'runs':a.runs,'formats':{FORMATS[k][0]:v for k,v in records.items()},'level_13_serial_extract_ms':serial,'level_13_serial_median_ms':statistics.median(serial),'level_13_verified_install_ms':install,'cached_launch_plan_median_ms':statistics.median(plans),'chromium_version':version,'notes':'Warm OS file cache, rotated order, fresh directories, same Chromium runtime, same-level v0.4/v0.5 archives bit-identical. SHA-256 byte audit outside timings on first extraction of each format. DEB uses dpkg-deb -x, no equivalent per-file CRC. Cached launch plan excludes browser initialization. Host Linux only, no page-rendering or XNU claim. Packing times are single runs.'}
 pathlib.Path(a.output).write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2),flush=True)
if __name__=='__main__':main()
