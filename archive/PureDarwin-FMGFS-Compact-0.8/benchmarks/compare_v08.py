#!/usr/bin/env python3
"""Compare byte-identical Chromium runtime archives, fresh dirs and warm OS caches."""
import argparse, ast, json, os, pathlib, platform, shutil, statistics, subprocess, sys, time
ROOT=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT))
import fmg
from fmg_browser import digest
FORMATS={'v07':('FMG v0.7 zstd15/4 MiB',15,4),'compact':('FMG v0.8 zstd17/16 MiB',17,16),'max':('FMG v0.8 zstd19/32 MiB',19,32),'deb6':('DEB zstd6',6,0),'deb17':('DEB zstd17',17,0)}
def ms(fn):
 t=time.perf_counter_ns();fn();return (time.perf_counter_ns()-t)/1e6
def manifest(root):
 result={}
 for p in root.rglob('*'):
  if p.is_symlink(): value=('link',os.readlink(p))
  elif p.is_dir():value=('dir',)
  else:value=('file',p.stat().st_size,digest(p),bool(p.stat().st_mode&0o111))
  result[p.relative_to(root).as_posix()]=value
 return result
def unpack(path,dest,chunk):
 if chunk:
  with fmg.Image(path) as im:im.unpack(dest,workers=4)
 else:subprocess.run(['dpkg-deb','-x',str(path),str(dest)],check=True,stdout=subprocess.DEVNULL)
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('work',type=pathlib.Path);p.add_argument('--runtime',type=pathlib.Path,default=pathlib.Path('/usr/lib/chromium'));p.add_argument('--formats',nargs='+',choices=FORMATS,default=list(FORMATS));p.add_argument('--runs',type=int,default=5);p.add_argument('--reuse-pack-log',type=pathlib.Path,help='reuse completed archives and recorded creation times from a previous PACK log');p.add_argument('--output',type=pathlib.Path,required=True);a=p.parse_args();src=a.runtime.resolve();work=a.work.resolve();work.mkdir(parents=True,exist_ok=True)
 if not 1<=a.runs<=30:raise ValueError('runs must be 1..30')
 baseline=manifest(src);records={};paths={}
 pkg=work/'deb-root'
 if not a.reuse_pack_log:
  shutil.copytree(src,pkg/'usr/lib/chromium',symlinks=True);(pkg/'DEBIAN').mkdir();(pkg/'DEBIAN/control').write_text('Package: chromium-fmg-benchmark\nVersion: 1.0\nArchitecture: amd64\nMaintainer: Local benchmark <bench@example.invalid>\nDescription: Same local Chromium runtime payload, not a distribution installer\n')
 completed={}
 if a.reuse_pack_log:
  for line in a.reuse_pack_log.read_text().splitlines():
   if line.startswith('PACK '):
    _,key,record=line.split(' ',2);completed[key]=ast.literal_eval(record)
 for k in a.formats:
  label,level,chunk=FORMATS[k];path=work/(k+('.fmg' if chunk else '.deb'));paths[k]=path
  if a.reuse_pack_log:
   records[k]=completed[k];assert path.stat().st_size==records[k]['bytes'];print('REUSE',k,records[k],flush=True);continue
  if chunk:pack=ms(lambda:fmg.pack(src,path,level,4 if chunk==4 else 2,chunk_mib=chunk))
  else:pack=ms(lambda:subprocess.run(['dpkg-deb','-Zzstd',f'-z{level}','--threads-max=1','--root-owner-group','--build',str(pkg),str(path)],check=True,stdout=subprocess.DEVNULL))
  records[k]={'label':label,'bytes':path.stat().st_size,'pack_ms':round(pack,3),'extract_ms':[],'compression_level':level,'block_mib':chunk,'packing_workers':(4 if chunk==4 else 2) if chunk else 1};print('PACK',k,records[k],flush=True)
 if not a.reuse_pack_log:shutil.rmtree(pkg)
 for i in range(a.runs):
  for k in a.formats[i%len(a.formats):]+a.formats[:i%len(a.formats)]:
   path=paths[k];dest=work/'unpack';chunk=FORMATS[k][2]
   elapsed=ms(lambda:unpack(path,dest,chunk));records[k]['extract_ms'].append(round(elapsed,3));payload=dest if chunk else dest/'usr/lib/chromium'
   assert manifest(payload)==baseline,f'payload mismatch {k}'
   records[k]['sha256_all_files_match']=True
   shutil.rmtree(dest);print('EXTRACT',i,k,round(elapsed,3),flush=True)
 for k,r in records.items():r['extract_median_ms']=round(statistics.median(r['extract_ms']),3)
 version=subprocess.run([str(src/'chromium'),'--version'],check=True,capture_output=True,text=True,timeout=10).stdout.strip()
 result={'host':platform.platform(),'runtime':str(src),'version':version,'payload_bytes':sum(v[1] for v in baseline.values() if v[0]=='file'),'regular_files':sum(v[0]=='file' for v in baseline.values()),'runs':a.runs,'formats':records,'method':'Fresh extraction directories, rotated order, warm OS cache, all files and executable bits audited after every extraction outside timing. FMG includes CRC checks; DEB extraction does not do equivalent per-file CRC checks. DEB is locally built from identical files, not an official Chromium package. Pack times include archive creation only, excluding staging the DEB input. Four FMG extraction workers; dpkg-deb default extraction. Not a browser startup or page benchmark, no XNU test.'}
 a.output.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2),flush=True)
if __name__=='__main__':main()
