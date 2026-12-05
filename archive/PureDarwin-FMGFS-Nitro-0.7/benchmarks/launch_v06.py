#!/usr/bin/env python3
"""Compare real v0.5/v0.6 Chromium launches on Linux; no policy overrides.
Run unprivileged in an X11 session, e.g. dbus-run-session -- xvfb-run -a.
Fresh profiles do not imply cold disk caches. Window detection is not paint timing.
"""
import argparse,json,os,pathlib,re,signal,statistics,subprocess,sys,tempfile,time
ROOT=pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT))
import fmg_chromium as c

def ms(t):return round((time.perf_counter()-t)*1000,3)
def windows():
    tree=subprocess.check_output(['xwininfo','-root','-tree'],text=True,timeout=3)
    result=set()
    for line in tree.splitlines():
        m=re.search(r'^\s*(0x[0-9a-f]+)\s+"[^"]*"\s+\([^)]*Chromium[^)]*\)\s+(\d+)x(\d+)\+',line,re.I)
        if m and min(int(m[2]),int(m[3]))>=100:result.add(m[1])
    return result

def wait_window(before,proc,timeout=7):
    t=time.perf_counter()
    while time.perf_counter()-t<timeout:
        if windows()-before:return True
        if proc is not None and proc.poll() is not None:return False
        time.sleep(.02)
    return False

def stop(p):
    if p.poll() is None:
        p.terminate()
        try:p.wait(timeout=2)
        except subprocess.TimeoutExpired:pass
    try:os.killpg(p.pid,signal.SIGTERM)
    except ProcessLookupError:pass
    if p.poll() is None:
        try:p.wait(timeout=1)
        except subprocess.TimeoutExpired:os.killpg(p.pid,signal.SIGKILL);p.wait(timeout=2)
    time.sleep(.15)

def main():
    ap=argparse.ArgumentParser();ap.add_argument('image',type=pathlib.Path);ap.add_argument('--sha256',required=True);ap.add_argument('--old',type=pathlib.Path,required=True);ap.add_argument('--output',type=pathlib.Path,required=True);ap.add_argument('--runs',type=int,default=3);ap.add_argument('--dry-runs',type=int,default=15);a=ap.parse_args()
    if os.getuid()==0 or not os.environ.get('DISPLAY'):raise SystemExit('Run unprivileged in X11 session')
    if not 1<=a.runs<=10 or not 1<=a.dry_runs<=100:raise SystemExit('Invalid run count')
    versions={'v0.5':a.old.resolve(),'v0.6':ROOT}
    result={'browser':'Chromium','host_only':True,'sandbox_disabled':False,'page_navigation_tested':False,'method':'fresh profiles, warm/unspecified OS cache; software rendering on both; time to observed X11 window, not page paint','runs':{},'dry_run_ms':{},'reuse_ms':[]}
    with tempfile.TemporaryDirectory(prefix='fmg-launch-bench-') as tmp:
        d=pathlib.Path(tmp);store=d/'store';c.install(a.image,store,a.sha256)
        executable=c.plan(store,a.sha256)[0]
        result['browser']=subprocess.check_output([executable,'--version'],text=True,timeout=10).strip()
        def args(v,profile,more=()):return [sys.executable,str(versions[v]/'pd-chromium'),'--store',str(store),'run',a.sha256,'--profile',profile,'--software',*more]
        for v in versions:subprocess.run(args(v,'dry',['--dry-run']),check=True,stdout=subprocess.DEVNULL)
        for i in range(a.dry_runs):
            for v in (versions if i%2==0 else reversed(versions)):
                t=time.perf_counter();subprocess.run(args(v,'dry',['--dry-run']),check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL);result['dry_run_ms'].setdefault(v,[]).append(ms(t))
        a.output.write_text(json.dumps(result,indent=2)+'\n')
        for i in range(a.runs):
            for v in (versions if i%2==0 else reversed(versions)):
                log=d/f'{v}-{i}.log';before=windows()
                with log.open('w') as f:
                    t=time.perf_counter();p=subprocess.Popen(args(v,f'fresh-{v}-{i}'),stdout=f,stderr=f,start_new_session=True)
                    try:
                        ready=wait_window(before,p);elapsed=ms(t)
                        row={'ready':ready,'window_ms':elapsed if ready else None}
                        if not ready:row['log_tail']=log.read_text(errors='replace')[-1200:]
                        result['runs'].setdefault(v,[]).append(row)
                        a.output.write_text(json.dumps(result,indent=2)+'\n')
                    finally:stop(p)
        log=d/'resident.log';before=windows()
        with log.open('w') as f:
            p=subprocess.Popen(args('v0.6','resident'),stdout=f,stderr=f,start_new_session=True)
            try:
                ready=wait_window(before,p);result['resident_ready']=ready
                if ready:
                    for i in range(a.runs):
                        before=windows();t=time.perf_counter()
                        # Internal blank page only; no external network navigation.
                        q=subprocess.Popen(args('v0.6','resident',['--new-window','--url','about:blank']),stdout=f,stderr=f,start_new_session=True)
                        try:
                            rc=q.wait(timeout=7);cmd_ms=ms(t)
                            new=wait_window(before,None,3)
                            result['reuse_ms'].append({'command_exit_ms':cmd_ms,'exit_code':rc,'new_window_seen':new,'window_ms_upper_bound':ms(t) if new else None,'original_process_alive':p.poll() is None})
                        except subprocess.TimeoutExpired:
                            result['reuse_ms'].append({'error':'forwarding command timed out'});stop(q)
                else:result['resident_error']=log.read_text(errors='replace')[-1200:]
            finally:stop(p)
    result['dry_run_median_ms']={v:round(statistics.median(xs),3) for v,xs in result['dry_run_ms'].items()}
    result['fresh_window_median_ms']={v:round(statistics.median(xs),3) if (xs:=[x['window_ms'] for x in rows if x['ready']]) else None for v,rows in result['runs'].items()}
    xs=[x['command_exit_ms'] for x in result['reuse_ms'] if x.get('exit_code')==0 and x.get('new_window_seen') and x.get('original_process_alive')]
    result['reuse_command_median_ms']=round(statistics.median(xs),3) if xs else None
    a.output.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))
if __name__=='__main__':main()
