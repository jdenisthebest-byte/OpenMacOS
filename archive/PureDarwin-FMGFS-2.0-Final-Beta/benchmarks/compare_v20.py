#!/usr/bin/env python3
"""Same-host comparison of v0.9 and 2.0 beta on identical Chromium archives."""
import argparse, hashlib, importlib.util, json, os, pathlib, platform, statistics, subprocess, sys, tempfile, time
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]

def worker(fmg,archive,action,dest):
    start=time.perf_counter_ns()
    with fmg.Image(archive) as im:
        if action=='extract':im.unpack(dest,4)
        elif action=='verify':im.verify(4)
        else:
            e=im.by_path['chromium'];data=im.read_range(e,8*1024**2,64*1024**2)
    elapsed=(time.perf_counter_ns()-start)/1e6
    return {'ms':elapsed,'sha256':hashlib.sha256(data).hexdigest() if action=='range' else None}

def load_module(name,path):
    spec=importlib.util.spec_from_file_location(name,path);m=importlib.util.module_from_spec(spec);sys.modules[name]=m;spec.loader.exec_module(m);return m

def manifest(root):
    def hash_file(p):
        with p.open('rb') as f:
            h=hashlib.sha256()
            while b:=f.read(1024*1024):h.update(b)
            return h.hexdigest()
    return {p.relative_to(root).as_posix(): ('link',os.readlink(p)) if p.is_symlink() else ('dir',) if p.is_dir() else ('file',p.stat().st_size,hash_file(p),bool(p.stat().st_mode&0o111)) for p in root.rglob('*')}

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('archives',type=pathlib.Path);p.add_argument('--old-engine',type=pathlib.Path,required=True);p.add_argument('--runtime',type=pathlib.Path,default=pathlib.Path('/usr/lib/chromium'));p.add_argument('--runs',type=int,default=5);p.add_argument('--output',type=pathlib.Path,required=True);a=p.parse_args()
    if not 1<=a.runs<=20:raise ValueError('runs must be 1..20')
    for engine in (a.old_engine,ROOT):
        if not (engine/'libfmg_native.so').is_file():raise RuntimeError('compile native library: '+str(engine))
    sys.path.insert(0,str(ROOT));import fmg, fmg_native
    old=load_module('fmg_old',a.old_engine/'fmg.py');oldnative=load_module('fmg_native_old',a.old_engine/'fmg_native.py')
    baseline=manifest(a.runtime)
    with (a.runtime/'chromium').open('rb') as f:f.seek(8*1024**2);expected=hashlib.sha256(f.read(64*1024**2)).hexdigest()
    configs=[('DEB','deb6.deb',None,'extract')]
    for name,archive in [('fast','v07.fmg'),('compact','compact.fmg')]:
        for version,engine in [('0.9',a.old_engine),('2.0 beta',ROOT)]:
            for action in ('extract','verify','range'):configs.append((f'{version} {name} {action}',archive,engine,action))
    records={label:{'bytes':(a.archives/file).stat().st_size,'action':action,'samples_ms':[]} for label,file,_,action in configs}
    env={**os.environ,'FMG_NATIVE':'1','FMG_WORKERS':'4'}
    for i in range(a.runs):
        for label,file,engine,action in configs[i%len(configs):]+configs[:i%len(configs)]:
            with tempfile.TemporaryDirectory(prefix='fmg20-') as temp:
                dest=pathlib.Path(temp)/'out';archive=a.archives/file
                if engine is None:
                    start=time.perf_counter_ns();subprocess.run(['dpkg-deb','-x',str(archive),str(dest)],check=True,stdout=subprocess.DEVNULL);elapsed=(time.perf_counter_ns()-start)/1e6
                else:
                    with patch.dict(os.environ,{'FMG_NATIVE':'1','FMG_WORKERS':'4'}),patch.dict(sys.modules,{'fmg_native':oldnative if engine==a.old_engine else fmg_native}):
                        r=worker(old if engine==a.old_engine else fmg,archive,action,dest);elapsed=r['ms']
                    if action=='range':assert r['sha256']==expected,label
                if action=='extract':assert manifest(dest/'usr/lib/chromium' if engine is None else dest)==baseline,label
                records[label]['samples_ms'].append(round(elapsed,3));print(i,label,round(elapsed,3),flush=True)
    for r in records.values():r['median_ms']=round(statistics.median(r['samples_ms']),3);r['best_ms']=min(r['samples_ms'])
    result={'host':platform.platform(),'cpu':next((l.split(':',1)[1].strip() for l in pathlib.Path('/proc/cpuinfo').read_text().splitlines() if l.startswith('model name')),'unknown'),'cpu_quota':pathlib.Path('/sys/fs/cgroup/cpu.max').read_text().strip(),'payload_bytes':sum(v[1] for v in baseline.values() if v[0]=='file'),'runs':a.runs,'formats':records,'method':'Identical Chromium files and archives between engines. Fresh output directories; warm OS page cache; 4 workers; archive parse included, same Python process, module import overhead excluded from FMG; DEB subprocess included. All extracted file SHA-256 and executable bits compared outside timing. Full verification checks file and block CRC; 64 MiB range reads validate intersecting blocks and compare output SHA-256. No fsync or cold-cache measurement. No browser launch or XNU test.'}
    a.output.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))
if __name__=='__main__':main()
