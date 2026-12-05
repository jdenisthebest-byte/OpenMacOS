#!/usr/bin/env python3
"""Render a loopback HTTP page in Chromium without weakening its sandbox.

Run as an unprivileged user inside xvfb-run and dbus-run-session. Managed
URLBlocklist policy is inspected first; a wildcard block causes a clean skip.
"""
from __future__ import annotations
import argparse, base64, http.server, json, os, pathlib, signal, socket, subprocess, tempfile, threading, time, urllib.request, sys
import websocket

HTML = b'''<!doctype html><html><head><meta charset="utf-8"><title>FMG Render Test</title>
<style>body{margin:0;background:#15243a;color:#f8fafc;font:24px sans-serif;padding:48px}h1{color:#60d394}#status{padding:18px;background:#233c5d;border-radius:12px}</style></head>
<body><h1>FMG Chromium render passed</h1><p id="status">Waiting for script</p>
<script>document.body.dataset.fmgRender='ok';document.querySelector('#status').textContent='DOM, CSS and JavaScript rendered successfully';</script></body></html>'''

class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path not in ('/', '/index.html'):
            self.send_error(404); return
        self.send_response(200); self.send_header('Content-Type','text/html; charset=utf-8')
        self.send_header('Content-Length',str(len(HTML))); self.send_header('Cache-Control','no-store')
        self.end_headers(); self.wfile.write(HTML)
    def log_message(self,*args): pass


def managed_policies():
    roots=[pathlib.Path('/etc/chromium/policies/managed'),pathlib.Path('/etc/opt/chrome/policies/managed')]
    files=[]; blocked=[]
    for root in roots:
        if not root.is_dir(): continue
        for path in sorted(root.glob('*.json')):
            try: data=json.loads(path.read_text())
            except Exception: continue
            urls=data.get('URLBlocklist',[])
            if isinstance(urls,list):
                files.append(str(path)); blocked.extend(str(x) for x in urls)
    return files,blocked


def http_json(url):
    with urllib.request.urlopen(url,timeout=2) as r: return json.loads(r.read())


def cdp_call(ws,ident,method,params=None,timeout=8):
    ws.send(json.dumps({'id':ident,'method':method,'params':params or {}})); deadline=time.monotonic()+timeout
    while time.monotonic()<deadline:
        msg=json.loads(ws.recv())
        if msg.get('id')==ident:
            if 'error' in msg: raise RuntimeError(f"CDP {method}: {msg['error']}")
            return msg.get('result',{})
    raise TimeoutError(f'CDP timeout: {method}')


def main():
    p=argparse.ArgumentParser(); p.add_argument('browser',type=pathlib.Path)
    p.add_argument('--out',type=pathlib.Path,required=True); p.add_argument('--label',default='chromium')
    p.add_argument('--timeout',type=float,default=30); p.add_argument('--disable-gpu',action='store_true')
    a=p.parse_args(); exe=a.browser.resolve()
    if not exe.is_file() or not os.access(exe,os.X_OK): raise SystemExit(f'not an executable: {exe}')
    if os.getuid()==0: raise SystemExit('refusing to run a browser as root; use an unprivileged account')
    if not os.environ.get('DISPLAY'): raise SystemExit('DISPLAY is missing; run inside xvfb-run or a desktop session')
    a.out.parent.mkdir(parents=True,exist_ok=True)
    policy_files,blocklist=managed_policies()
    if '*' in blocklist:
        version=subprocess.run([str(exe),'--version'],capture_output=True,text=True,timeout=20)
        report={'label':a.label,'status':'skipped_by_managed_policy','browser_version':version.stdout.strip(),
            'policy_files':policy_files,'URLBlocklist':blocklist,
            'reason':'The managed wildcard URLBlocklist blocks all navigations. No policy was changed or bypassed.',
            'sandbox_flags_changed':False}
        print(json.dumps(report,indent=2)); return 77
    server=http.server.ThreadingHTTPServer(('127.0.0.1',0),Handler)
    thread=threading.Thread(target=server.serve_forever,daemon=True); thread.start()
    url=f'http://127.0.0.1:{server.server_port}/index.html'
    reserve=socket.socket(); reserve.bind(('127.0.0.1',0)); port=reserve.getsockname()[1]; reserve.close()
    try:
        with tempfile.TemporaryDirectory(prefix='fmg-cdp-') as td:
            profile=pathlib.Path(td)/'profile'; profile.mkdir(mode=0o700)
            err_path=a.out.parent/(a.label+'.stderr.log')
            flags=[str(exe),f'--user-data-dir={profile}','--remote-debugging-address=127.0.0.1',
                f'--remote-debugging-port={port}','--remote-allow-origins=http://localhost','--no-first-run',
                '--disable-background-networking','--disable-component-update','--disable-extensions',
                '--disable-sync','--disable-dev-shm-usage','--disable-features=MediaRouter,OptimizationHints',
                '--window-size=1100,760',url]
            if a.disable_gpu: flags.append('--disable-gpu')
            env=os.environ.copy(); env.setdefault('FONTCONFIG_FILE','/etc/fonts/fonts.conf'); env.setdefault('FONTCONFIG_PATH','/etc/fonts')
            start=time.monotonic(); ws=None
            with err_path.open('w') as log:
                proc=subprocess.Popen(flags,stdout=subprocess.DEVNULL,stderr=log,text=True,env=env,start_new_session=True)
                try:
                    deadline=start+a.timeout; pages=[]
                    while time.monotonic()<deadline:
                        if proc.poll() is not None: raise RuntimeError(f'Chromium exited early: {proc.returncode}')
                        try:
                            targets=http_json(f'http://127.0.0.1:{port}/json/list'); pages=[x for x in targets if x.get('type')=='page']
                            if pages: break
                        except Exception: pass
                        time.sleep(.1)
                    if not pages: raise TimeoutError('Chromium did not expose a DevTools page target')
                    ws=websocket.create_connection(pages[0]['webSocketDebuggerUrl'],timeout=5,origin='http://localhost')
                    cdp_call(ws,1,'Page.enable'); cdp_call(ws,2,'Runtime.enable')
                    ident=3; value={}
                    while time.monotonic()<deadline:
                        result=cdp_call(ws,ident,'Runtime.evaluate',{'expression':"({ready:document.readyState,title:document.title,text:document.body.innerText,mark:document.body.dataset.fmgRender})",'returnByValue':True},timeout=5)
                        ident+=1; value=result.get('result',{}).get('value') or {}
                        text=value.get('text','')
                        if 'Your organization doesn’t allow you to view this site' in text or 'is blocked' in text:
                            report={'label':a.label,'status':'blocked_by_managed_policy','url':url,'text':text,
                                'policy_files':policy_files,'URLBlocklist':blocklist,'sandbox_flags_changed':False}
                            print(json.dumps(report,indent=2)); return 77
                        if value.get('ready')=='complete' and value.get('mark')=='ok': break
                        time.sleep(.15)
                    if value.get('mark')!='ok': raise RuntimeError(f'page did not render: {value}')
                    shot=cdp_call(ws,ident,'Page.captureScreenshot',{'format':'png','captureBeyondViewport':True})
                    a.out.write_bytes(base64.b64decode(shot['data']))
                    try:
                        from PIL import Image,ImageStat
                        im=Image.open(a.out).convert('RGB'); st=ImageStat.Stat(im); variance=round(sum(st.var),2); dims=list(im.size)
                    except Exception: variance,dims=None,None
                    print(json.dumps({'label':a.label,'status':'rendered','url':url,'title':value['title'],
                        'text':value['text'],'startup_to_render_ms':round((time.monotonic()-start)*1000,2),
                        'screenshot':str(a.out),'screenshot_bytes':a.out.stat().st_size,
                        'screenshot_dimensions':dims,'pixel_variance_sum':variance,
                        'sandbox_flags_changed':False,'gpu_disabled':a.disable_gpu},indent=2))
                finally:
                    if ws:
                        try: ws.close()
                        except Exception: pass
                    try: os.killpg(proc.pid,signal.SIGTERM)
                    except ProcessLookupError: pass
                    try: proc.wait(timeout=5)
                    except subprocess.TimeoutExpired:
                        try: os.killpg(proc.pid,signal.SIGKILL)
                        except ProcessLookupError: pass
                        proc.wait(timeout=3)
    finally:
        server.shutdown(); server.server_close()
    return 0

if __name__=='__main__': sys.exit(main() or 0)
