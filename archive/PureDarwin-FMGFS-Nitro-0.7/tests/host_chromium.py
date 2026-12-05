"""Host-only Chromium smoke test: verifies extraction and attempts sandboxed local HTML.
Never disables the Chromium sandbox, and never visits a network URL.
"""
import argparse, json, os, pathlib, shutil, signal, subprocess, sys, tempfile, time
ROOT=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT));import fmg
parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('runtime',nargs='?',default='/usr/lib/chromium');parser.add_argument('--software',action='store_true',help='software graphics diagnostic; keeps sandbox enabled');args=parser.parse_args();src=pathlib.Path(args.runtime)
if not (src/'chromium').is_file(): raise SystemExit('provide installed Linux Chromium runtime directory')
with tempfile.TemporaryDirectory(prefix='fmg-chromium-',dir='/tmp') as t:
    root=pathlib.Path(t);image=root/'Chromium.fmg';output=root/'runtime';start=time.monotonic();fmg.pack(src,image);pack=time.monotonic()-start
    start=time.monotonic()
    with fmg.Image(image) as im: im.unpack(output)
    unpack=time.monotonic()-start
    with fmg.Image(image) as im: im.audit(output)
    # Test under a regular account when this test environment runs as root.
    prefix=[]
    if os.getuid()==0:
        import pwd
        user=pwd.getpwnam('oai');root.chmod(0o755);output.chmod(0o755);profile=root/'profile';profile.mkdir();os.chown(profile,user.pw_uid,user.pw_gid);prefix=['runuser','-u',user.pw_name,'--']
    else: profile=root/'profile';profile.mkdir()
    exe=str(output/'chromium');version=subprocess.run(prefix+[exe,'--version'],capture_output=True,text=True,timeout=20)
    html=root/'smoke.html';html.write_text('<html><body><h1>FMG Chromium smoke</h1></body></html>');html.chmod(0o644)
    with (root/'stdout').open('w+') as stdout, (root/'stderr').open('w+') as stderr:
        flags=['--ozone-platform=headless','--disable-gpu'] if args.software else []
        proc=subprocess.Popen(prefix+[exe,'--headless','--disable-background-networking','--no-first-run','--user-data-dir='+str(profile),*flags,'--dump-dom',html.as_uri()],stdout=stdout,stderr=stderr,start_new_session=True)
        timed_out=False
        try: code=proc.wait(timeout=8)
        except subprocess.TimeoutExpired:
            timed_out=True;os.killpg(proc.pid,signal.SIGKILL);code=proc.wait(timeout=3)
        stdout.seek(0);stderr.seek(0);headless={'exit_code':code,'timed_out':timed_out,'local_html_rendered':code==0 and '<h1>FMG Chromium smoke</h1>' in stdout.read(),'stderr_tail':stderr.read()[-2000:]}
    print(json.dumps({'test':'real Linux Chromium packaged and extracted through FMG; not XNU or Google Chrome','image_bytes':image.stat().st_size,'pack_ms':round(pack*1000,2),'unpack_ms':round(unpack*1000,2),'tree_audit_passed':True,'version_exit_code':version.returncode,'version':version.stdout.strip(),'version_stderr':version.stderr[-500:],'software_graphics_diagnostic':args.software,'sandboxed_headless':headless},indent=2))
