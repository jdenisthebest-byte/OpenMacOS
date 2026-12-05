#!/usr/bin/env python3
"""Real Linux Chromium offline rendering probe. Sandbox stays enabled; no external URLs."""
import argparse,json,os,pathlib,pwd,shutil,signal,subprocess,sys,tempfile,time,urllib.request
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]));import fmg
p=argparse.ArgumentParser();p.add_argument('image');p.add_argument('--output',default='chromium-smoke.json');p.add_argument('--screenshot');p.add_argument('--timeout',type=float,default=12);a=p.parse_args()
result={'sandbox_disabled':False,'host_only':True,'render_passed':False,'mode':'X11 software diagnostic with CDP, local data URL'}
with tempfile.TemporaryDirectory(prefix='fmg-render-') as t:
 root=pathlib.Path(t);root.chmod(0o755);runtime=root/'runtime'
 with fmg.Image(a.image) as im:im.unpack(runtime);im.audit(runtime)
 result['audit_passed']=True;runtime.chmod(0o755);prefix=[];user=pwd.getpwuid(os.getuid())
 if os.getuid()==0:
  user=pwd.getpwnam('oai');prefix=['runuser','-u',user.pw_name,'--']
 for name in ('profile','run','config','cache'):
  path=root/name;path.mkdir(mode=0o700)
  if os.getuid()==0:os.chown(path,user.pw_uid,user.pw_gid)
 env=['env','-u','DBUS_SESSION_BUS_ADDRESS','HOME='+user.pw_dir,'XDG_RUNTIME_DIR='+str(root/'run'),'XDG_CONFIG_HOME='+str(root/'config'),'XDG_CACHE_HOME='+str(root/'cache'),'FONTCONFIG_FILE=/etc/fonts/fonts.conf','FONTCONFIG_PATH=/etc/fonts']
 exe=str(runtime/'chromium');r=subprocess.run(prefix+[exe,'--version'],capture_output=True,text=True,timeout=10);result.update(version=r.stdout.strip(),version_exit=r.returncode)
 args=prefix+env+['dbus-run-session','--','xvfb-run','-a',exe,'--ozone-platform=x11','--disable-gpu','--no-first-run','--no-default-browser-check','--remote-debugging-port=0','--remote-debugging-address=127.0.0.1','--user-data-dir='+str(root/'profile'),'about:blank']
 result['flags']=[x for x in args if x.startswith('--')];log=root/'browser.log';start=time.monotonic()
 with log.open('w') as f:
  proc=subprocess.Popen(args,stdout=f,stderr=f,start_new_session=True)
  try:
   portfile=root/'profile'/'DevToolsActivePort'
   while not portfile.is_file() and time.monotonic()-start<a.timeout and proc.poll() is None:time.sleep(.05)
   if not portfile.is_file():raise TimeoutError('DevTools port did not become ready')
   port=int(portfile.read_text().splitlines()[0]);result['devtools_ready_ms']=round((time.monotonic()-start)*1000,2)
   from playwright.sync_api import sync_playwright
   with sync_playwright() as pw:
    browser=pw.chromium.connect_over_cdp('http://127.0.0.1:'+str(port),timeout=int(a.timeout*1000));ctx=browser.contexts[0];page=ctx.pages[0] if ctx.pages else ctx.new_page();page.set_default_timeout(int(a.timeout*1000));nav=time.monotonic();page.goto('data:text/html,<html><body style="background:white;color:black"><h1>FMG Chromium render test</h1><p id="result">waiting</p><script>document.querySelector("p").textContent=String(6*7)</script></body></html>',wait_until='load',timeout=int(a.timeout*1000));assert page.locator('#result').inner_text()=='42';result['navigation_ms']=round((time.monotonic()-nav)*1000,2)
    shot=page.screenshot(timeout=int(a.timeout*1000));result.update(render_passed=True,screenshot_bytes=len(shot),total_ms=round((time.monotonic()-start)*1000,2));
    if a.screenshot:pathlib.Path(a.screenshot).write_bytes(shot)
    browser.close()
  except Exception as e:result['error']=str(e)[:2000]
  finally:
   try:os.killpg(proc.pid,signal.SIGTERM);proc.wait(timeout=3)
   except (ProcessLookupError,subprocess.TimeoutExpired):
    try:os.killpg(proc.pid,signal.SIGKILL)
    except ProcessLookupError:pass
  result['log_tail']=log.read_text(errors='replace')[-3500:]
pathlib.Path(a.output).write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))
