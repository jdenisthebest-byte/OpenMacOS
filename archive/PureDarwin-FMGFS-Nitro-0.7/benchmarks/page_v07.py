#!/usr/bin/env python3
"""Optional real-browser page benchmark. Run only on a URL you are permitted to visit.
Requires Playwright's Python client, an installed FMG Chromium runtime, and an X11/Wayland
session. Uses a fresh temporary profile; does not alter any system or browser policy.
No sandbox, GPU or TLS security switches are disabled. Refuses root execution.
"""
import argparse,json,os,pathlib,signal,statistics,subprocess,sys,tempfile,time
ROOT=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT))
import fmg_chromium as c
from fmg_launch import checked_url

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--store',required=True,type=pathlib.Path);p.add_argument('--id',required=True);p.add_argument('--url',required=True);p.add_argument('--runs',type=int,default=5);p.add_argument('--cache-mib',type=int,default=512);p.add_argument('--output',required=True,type=pathlib.Path);a=p.parse_args()
    url=checked_url(a.url)
    if url=='about:blank' or not 2<=a.runs<=10 or not 64<=a.cache_mib<=1024:raise SystemExit('Provide an authorized HTTP(S) URL, 2..10 runs and a 64..1024 MiB disk cache')
    if sys.platform!='linux' or os.getuid()==0:raise SystemExit('Run as an ordinary Linux user in a working desktop session')
    from playwright.sync_api import sync_playwright
    executable=c.plan(a.store,a.id)[0]
    result={'url':url,'browser':'Chromium','host_only':True,'policy_overrides':False,'cache_mib':a.cache_mib,'runs':[],'error':None,'method':'fresh profile first visit; later visits in new tabs of same running browser, same URL; native HTTP cache remains enabled. No guarantee that server allows caching. Times include navigation and load event, not user-perceived paint.'}
    with tempfile.TemporaryDirectory(prefix='fmg-page-bench-') as tmp:
        root=pathlib.Path(tmp);profile=root/'profile';profile.mkdir(mode=0o700)
        args=[executable,'--user-data-dir='+str(profile),'--disk-cache-size='+str(a.cache_mib*1024**2),'--no-first-run','--no-default-browser-check','--remote-debugging-port=0','--remote-debugging-address=127.0.0.1','about:blank']
        with (root/'chromium.log').open('w') as log:
            start=time.perf_counter();proc=subprocess.Popen(args,stdout=log,stderr=log,start_new_session=True)
            try:
                portfile=profile/'DevToolsActivePort'
                while not portfile.exists() and proc.poll() is None and time.perf_counter()-start<15:time.sleep(.05)
                if not portfile.exists():raise RuntimeError('Browser did not expose an allowed local diagnostic endpoint')
                result['devtools_ready_ms']=round((time.perf_counter()-start)*1000,3)
                port=int(portfile.read_text().splitlines()[0])
                with sync_playwright() as pw:
                    browser=pw.chromium.connect_over_cdp('http://127.0.0.1:'+str(port),timeout=10000)
                    context=browser.contexts[0]
                    for i in range(a.runs):
                        page=context.new_page()
                        try:
                            t=time.perf_counter();resp=page.goto(url,wait_until='load',timeout=20000);elapsed=(time.perf_counter()-t)*1000
                            if resp is None or resp.status>=400:raise RuntimeError('Navigation failed or returned HTTP '+str(resp.status if resp else 'unknown'))
                            timing=page.evaluate('''() => {const n=performance.getEntriesByType('navigation')[0]; const resources=performance.getEntriesByType('resource').filter(r=>{try{return new URL(r.name).origin===location.origin}catch{return false}});const paint=performance.getEntriesByName('first-contentful-paint')[0];return n?{transferSize:n.transferSize,encodedBodySize:n.encodedBodySize,domContentLoaded:n.domContentLoadedEventEnd,loadEventEnd:n.loadEventEnd,firstContentfulPaint:paint?paint.startTime:null,sameOriginResources:resources.length,sameOriginTransferBytes:resources.reduce((a,r)=>a+r.transferSize,0),sameOriginZeroTransferWithBody:resources.filter(r=>r.transferSize===0&&r.decodedBodySize>0).length}:null}''')
                            result['runs'].append({'visit':i+1,'ms':round(elapsed,3),'http_status':resp.status,'timing':timing})
                        finally:page.close()
                    browser.close()
            except Exception as e:result['error']=str(e)[:1500]
            finally:
                if proc.poll() is None:proc.terminate()
                try:proc.wait(timeout=3)
                except subprocess.TimeoutExpired:
                    try:os.killpg(proc.pid,signal.SIGTERM)
                    except ProcessLookupError:pass
                result['log_tail']=(root/'chromium.log').read_text(errors='replace')[-2000:]
    if len(result['runs'])>=2:
        result['repeat_median_ms']=round(statistics.median(x['ms'] for x in result['runs'][1:]),3)
        result['first_visit_ms']=result['runs'][0]['ms']
        result['repeat_same_origin_transfer_median_bytes']=statistics.median(x['timing']['sameOriginTransferBytes'] for x in result['runs'][1:] if x['timing']) if all(x['timing'] for x in result['runs'][1:]) else None
    result['metric_note']='Zero transfer with a decoded body is a possible reuse indicator, not proof of disk-cache hits; paint may be unavailable. Cross-origin resource timing is excluded.'
    a.output.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))
    return 1 if result['error'] else 0
if __name__=='__main__':sys.exit(main())
