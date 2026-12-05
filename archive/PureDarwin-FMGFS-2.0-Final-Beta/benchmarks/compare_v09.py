#!/usr/bin/env python3
"""Fresh directory extraction, same Chromium payload, identical FMG bytes."""
import argparse,json,os,pathlib,platform,shutil,statistics,subprocess,sys,tempfile,time
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT))
import fmg,fmg_native
from compare_v08 import manifest
from fmg_browser import digest

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('archives',type=pathlib.Path,help='directory containing compact.fmg, v07.fmg, deb6.deb from compare_v08.py');p.add_argument('--runtime',type=pathlib.Path,default=pathlib.Path('/usr/lib/chromium'));p.add_argument('--work',type=pathlib.Path,default=pathlib.Path('/tmp'));p.add_argument('--runs',type=int,default=5);p.add_argument('--output',type=pathlib.Path,required=True);a=p.parse_args()
 if not 1<=a.runs<=30:raise ValueError('runs must be 1..30')
 if not fmg_native.load() or not fmg._combine:raise RuntimeError('native extractor must be compiled before benchmark')
 baseline=manifest(a.runtime);a.work.mkdir(parents=True,exist_ok=True)
 configs=[('DEB zstd6','deb6.deb',None),('FMG compact reference','compact.fmg','0'),('FMG compact native','compact.fmg','1'),('FMG fast reference','v07.fmg','0'),('FMG fast native','v07.fmg','1')]
 records={}
 for label,file,native in configs:
  path=a.archives/file;records[label]={'bytes':path.stat().st_size,'archive_sha256':digest(path),'samples_ms':[],'sha256_all_files_match':True}
 for i in range(a.runs):
  for label,file,native in configs[i%len(configs):]+configs[:i%len(configs)]:
   path=a.archives/file
   with tempfile.TemporaryDirectory(prefix='fmg-v09-bench-',dir=a.work) as work:
    dest=pathlib.Path(work)/'out'
    with patch.dict(os.environ,{'FMG_NATIVE':native or '0'}):
     start=time.perf_counter_ns()
     if native is None:subprocess.run(['dpkg-deb','-x',str(path),str(dest)],check=True,stdout=subprocess.DEVNULL)
     else:
      with fmg.Image(path) as im:im.unpack(dest,4)
     elapsed=(time.perf_counter_ns()-start)/1e6
    payload=dest/'usr/lib/chromium' if native is None else dest
    assert manifest(payload)==baseline,label
    records[label]['samples_ms'].append(round(elapsed,3));print(i,label,round(elapsed,3),flush=True)
 for r in records.values():r['median_ms']=round(statistics.median(r['samples_ms']),3);r['best_ms']=min(r['samples_ms']);r['target_met_median']=r['median_ms']<=49
 result={'host':platform.platform(),'cpu':next((s.split(':',1)[1].strip() for s in pathlib.Path('/proc/cpuinfo').read_text().splitlines() if s.startswith('model name')),'unknown'),'cpu_quota':pathlib.Path('/sys/fs/cgroup/cpu.max').read_text().strip() if pathlib.Path('/sys/fs/cgroup/cpu.max').exists() else None,'payload_bytes':sum(v[1] for v in baseline.values() if v[0]=='file'),'version':subprocess.run([str(a.runtime/'chromium'),'--version'],check=True,text=True,capture_output=True,timeout=10).stdout.strip(),'runs':a.runs,'target_ms':49,'formats':records,'method':'Warm OS cache, rotated order, fresh output directories. All files, path tree and executable bits checked against original outside timed interval. Four FMG workers, native versus Python on exactly the same archives. FMG verifies block and file CRC during extraction; DEB does not do equivalent CRC verification. No fsync, cold-cache, trusted-install SHA-256, browser launch, page rendering or XNU test.'}
 a.output.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2),flush=True)
if __name__=='__main__':main()
