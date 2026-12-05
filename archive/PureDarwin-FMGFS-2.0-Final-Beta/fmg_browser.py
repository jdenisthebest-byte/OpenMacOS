#!/usr/bin/env python3
"""Shared native x86-64 browser FMG installer and launcher."""
import argparse
import hashlib
import json
import os
import pathlib
import plistlib
import re
import shutil
import stat
import struct
import subprocess
import sys
import tempfile
import time

# Use fmg.py beside this script, or in the installed share directory.
HERE=pathlib.Path(__file__).resolve().parent
for p in (HERE,HERE.parent/'share'/'fmg'):
    if (p/'fmg.py').is_file(): sys.path.insert(0,str(p)); break
from fmg_launch import checked_url, cache_settings, warm_files, auto_warm_files

HEX=re.compile(r'^[0-9a-f]{64}$')
PROFILE=re.compile(r'^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$')
X86_64=0x01000007
MOZ_IDS={'org.mozilla.firefox','org.mozilla.nightly','org.mozilla.firefoxdeveloperedition','org.mozilla.firefoxbeta'}
CHROME_IDS={'com.google.Chrome','com.google.Chrome.beta','com.google.Chrome.dev','com.google.Chrome.canary','org.chromium.Chromium'}
BROWSERS={'firefox':(MOZ_IDS,'Firefox.app'), 'chrome':(CHROME_IDS,'Chrome.app')}
EXE=re.compile(r'^[A-Za-z0-9][A-Za-z0-9_. -]{0,127}$')
PREFS='// FMG managed cache limits v1; no sandbox changes.\nuser_pref("browser.cache.disk.smart_size.enabled", false);\nuser_pref("browser.cache.disk.capacity", 131072);\n'

def digest(path):
    h=hashlib.sha256()
    with open(path,'rb') as f:
        while True:
            b=f.read(1024*1024)
            if not b: break
            h.update(b)
    return h.hexdigest()

def x64_macho(path):
    # Validate the architecture table and the thin slice header, not executable authenticity.
    size=path.stat().st_size
    with path.open('rb') as f:
        hdr=f.read(8)
        if len(hdr)!=8: return False
        if hdr[:4]==b'\xcf\xfa\xed\xfe': return size>=32 and int.from_bytes(hdr[4:],'little')==X86_64
        if hdr[:4]==b'\xfe\xed\xfa\xcf': return size>=32 and int.from_bytes(hdr[4:],'big')==X86_64
        fm={b'\xca\xfe\xba\xbe':('>',20),b'\xbe\xba\xfe\xca':('<',20),b'\xca\xfe\xba\xbf':('>',32),b'\xbf\xba\xfe\xca':('<',32)}
        if hdr[:4] not in fm: return False
        order,width=fm[hdr[:4]]; count=struct.unpack(order+'I',hdr[4:])[0]
        if count<1 or count>64 or 8+count*width>size: return False
        records=f.read(count*width)
        for i in range(count):
            row=records[i*width:(i+1)*width]; cpu=struct.unpack_from(order+'I',row)[0]
            if cpu!=X86_64: continue
            off,length=struct.unpack_from(order+('II' if width==20 else 'QQ'),row,8)
            if off<8+count*width or length<32 or off>size or length>size-off: continue
            f.seek(off); thin=f.read(8)
            if thin[:4]==b'\xcf\xfa\xed\xfe' and int.from_bytes(thin[4:],'little')==X86_64: return True
            if thin[:4]==b'\xfe\xed\xfa\xcf' and int.from_bytes(thin[4:],'big')==X86_64: return True
        return False

def bundle(app,browser="firefox"):
    app=pathlib.Path(app)
    if not app.is_dir() or app.is_symlink(): raise ValueError('expected real .app directory')
    info=app/'Contents'/'Info.plist'
    if not info.is_file() or not info.resolve().is_relative_to(app.resolve()): raise ValueError('missing or external Info.plist')
    with info.open('rb') as f: p=plistlib.load(f)
    exe=p.get('CFBundleExecutable'); name=p.get('CFBundleIdentifier')
    if name not in BROWSERS[browser][0] or not isinstance(exe,str) or not EXE.fullmatch(exe) or exe in ('.','..'): raise ValueError('not a supported '+browser+' application bundle')
    binary=app/'Contents'/'MacOS'/exe
    if not binary.is_file() or not binary.resolve().is_relative_to(app.resolve()) or not binary.stat().st_mode&0o111 or not x64_macho(binary): raise ValueError('browser executable is not an x86-64 Mach-O binary')
    return {'bundle_id':name,'version':str(p.get('CFBundleShortVersionString','unknown')),'executable':str(binary),'architecture':'x86_64'}

def private_dir(path,create=True):
    path=pathlib.Path(path)
    if create: path.mkdir(mode=0o700,parents=True,exist_ok=True)
    s=path.lstat()
    if not stat.S_ISDIR(s.st_mode) or s.st_uid!=os.getuid() or s.st_mode&0o077: raise ValueError('store/profile must be a private user-owned directory: '+str(path))
    return path

def pack(app,image,engine=None,browser="firefox",*,compact=False,level=None,workers=None,chunk_mib=None):
    meta=bundle(app,browser)
    if engine:
        if compact or level is not None or workers is not None or chunk_mib is not None: raise ValueError('legacy Rust engine does not support compression settings')
        subprocess.run([engine,'pack',str(app),str(image)],check=True)
    else:
        import fmg
        fmg.pack(app,image,level if level is not None else (fmg.COMPACT_LEVEL if compact else fmg.DEFAULT_LEVEL),workers,chunk_mib=chunk_mib if chunk_mib is not None else (fmg.COMPACT_CHUNK_MIB if compact else 4))
    return {'image':str(image),'sha256':digest(image),'bundle_id':meta['bundle_id'],'version':meta['version']}

def install(image,store,expected=None,engine=None,browser="firefox"):
    store=private_dir(pathlib.Path(store).absolute()); installs=private_dir(store/'apps')
    app_name=BROWSERS[browser][1]
    if expected is not None and not HEX.fullmatch(expected): raise ValueError('invalid SHA-256')
    # Known cache hit: read and hash the supplied image, without writing a full
    # temporary copy. A mismatch fails closed. Cached apps can also be audited.
    if expected is not None and os.path.lexists(installs/expected):
        if digest(image)!=expected: raise ValueError('SHA-256 mismatch')
        dest=private_dir(installs/expected,create=False)
        return {'id':expected,'cached':True,**bundle(dest/app_name,browser)}
    # Snapshot the input so digest and extraction refer to the same bytes even if
    # the source is changed by a different process during install.
    fd,snap=tempfile.mkstemp(prefix='.image-',dir=store); snap=pathlib.Path(snap)
    tmp=None
    try:
        h=hashlib.sha256()
        with os.fdopen(fd,'wb') as out, open(image,'rb') as inp:
            while True:
                b=inp.read(1024*1024)
                if not b: break
                h.update(b); out.write(b)
        key=h.hexdigest()
        if expected is not None and (not HEX.fullmatch(expected) or key!=expected): raise ValueError('SHA-256 mismatch')
        dest=installs/key
        if dest.exists():
            private_dir(dest)
            meta=bundle(dest/app_name,browser)
            return {'id':key,'cached':True,**meta}
        tmp=pathlib.Path(tempfile.mkdtemp(prefix='.install-',dir=installs))
        app=tmp/app_name
        if engine: subprocess.run([engine,'unpack',str(snap),str(app)],check=True)
        else:
            import fmg
            with fmg.Image(snap) as im: im.unpack(app)
        meta=bundle(app,browser)
        try: os.rename(tmp,dest); tmp=None
        except OSError:
            if not dest.is_dir(): raise
            private_dir(dest); bundle(dest/app_name,browser)
        return {'id':key,'cached':False,**bundle(dest/app_name,browser)}
    finally:
        snap.unlink(missing_ok=True)
        if tmp is not None and tmp.exists(): shutil.rmtree(tmp)

def launch_plan(store,key,profile=None,low_memory=False,browser="firefox", *, url=None, cache_mib=None, reuse=False):
    url=checked_url(url)
    profile,cache_mib=cache_settings(profile,low_memory,cache_mib)
    if not HEX.fullmatch(key): raise ValueError('invalid installation ID')
    store=private_dir(store); apps=private_dir(store/'apps'); installed=private_dir(apps/key,create=False)
    meta=bundle(installed/BROWSERS[browser][1],browser)
    if not PROFILE.fullmatch(profile) or profile in ('.','..'): raise ValueError('invalid profile name')
    profiles=private_dir(store/'profiles'); profile_dir=private_dir(profiles/profile)
    if browser=='chrome':
        # Chrome requires its complete Frameworks bundle, including helpers.
        # No sandbox, TLS, site-isolation, GPU or security switches are changed.
        argv=[meta['executable'],'--user-data-dir='+str(profile_dir)]
        if cache_mib is not None: argv.append('--disk-cache-size='+str(cache_mib*1024**2))
        if url: argv.append(url)
        return {'argv':argv,'profile':str(profile_dir),'cache_limit_kib':cache_mib*1024 if cache_mib is not None else None,'version':meta['version']}
    if cache_mib is not None:
        prefs=PREFS.replace('131072',str(cache_mib*1024))
        userjs=profile_dir/'user.js'
        if os.path.lexists(userjs):
            if userjs.is_symlink() or not userjs.is_file() or userjs.read_text()!=prefs: raise ValueError('existing user.js is not managed by FMG; choose a fresh profile')
        else:
            with userjs.open('x') as f: f.write(prefs)
    # Absolute app path and a persistent profile; no sandbox or GPU flags changed.
    argv=[meta['executable']]+([] if reuse else ['-no-remote'])+['-profile',str(profile_dir)]
    if url: argv.extend(['-new-tab',url])
    return {'argv':argv,'profile':str(profile_dir),'cache_limit_kib':cache_mib*1024 if cache_mib is not None else None,'version':meta['version']}

def audit(image,store,key,browser="firefox"):
    if not HEX.fullmatch(key): raise ValueError('invalid installation ID')
    store=private_dir(store,create=False); installs=private_dir(store/'apps',create=False)
    installed=private_dir(installs/key,create=False); app=installed/BROWSERS[browser][1]
    bundle(app,browser)
    # Private snapshot ties the hash to the exact image compared with the tree.
    fd,name=tempfile.mkstemp(prefix='.audit-',dir=store)
    try:
        h=hashlib.sha256()
        with os.fdopen(fd,'wb') as out, open(image,'rb') as inp:
            while True:
                b=inp.read(1024*1024)
                if not b: break
                h.update(b); out.write(b)
        if h.hexdigest()!=key: raise ValueError('SHA-256 mismatch')
        import fmg
        with fmg.Image(name) as im: im.audit(app)
    finally: os.unlink(name)
    return {'id':key,'verified':True,'bundle':str(app)}

def main(browser="firefox"):
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--store',type=pathlib.Path,default=pathlib.Path.home()/('.fmg-'+browser)); p.add_argument('--engine',help='path to legacy v1 Rust fmgfs (uncompiled here); default supports compressed v2')
    sub=p.add_subparsers(dest='op',required=True)
    q=sub.add_parser('pack'); q.add_argument('app',type=pathlib.Path); q.add_argument('image',type=pathlib.Path);q.add_argument('--compact',action='store_true');q.add_argument('--level',type=int);q.add_argument('--workers',type=int);q.add_argument('--chunk-mib',type=int,choices=(4,8,16,32))
    q=sub.add_parser('install'); q.add_argument('image',type=pathlib.Path); q.add_argument('--sha256')
    q=sub.add_parser('audit'); q.add_argument('id'); q.add_argument('image',type=pathlib.Path)
    q=sub.add_parser('run'); q.add_argument('id'); q.add_argument('--profile'); q.add_argument('--low-memory',action='store_true'); q.add_argument('--dry-run',action='store_true')
    q.add_argument('--url'); q.add_argument('--cache-mib',type=int); q.add_argument('--reuse',action='store_true',help='allow Firefox native instance reuse (experimental on XNU)')
    q=sub.add_parser('warm'); q.add_argument('id'); q.add_argument('--budget-mib',type=int,default=32);q.add_argument('--auto',action='store_true',help='cap prewarming by available Linux memory and pressure')
    a=p.parse_args()
    if a.op=='pack': result=pack(a.app,a.image,a.engine,browser,compact=a.compact,level=a.level,workers=a.workers,chunk_mib=a.chunk_mib)
    elif a.op=='install': result=install(a.image,a.store,a.sha256,a.engine,browser)
    elif a.op=='audit': result=audit(a.image,a.store,a.id,browser)
    elif a.op=='warm':
        if not HEX.fullmatch(a.id): raise ValueError('invalid installation ID')
        store=private_dir(a.store.absolute(),False); entry=private_dir(private_dir(store/'apps',False)/a.id,False)
        app=entry/BROWSERS[browser][1]; meta=bundle(app,browser)
        # Prefer the main executable; no recursive scan, no profile data.
        result=(auto_warm_files if a.auto else warm_files)([meta['executable']],a.budget_mib)
    else:
        if not a.dry_run and (sys.platform!='darwin' or os.getuid()==0): raise ValueError('real launch requires an unprivileged PureDarwin/macOS user session')
        result=launch_plan(a.store.absolute(),a.id,a.profile,a.low_memory,browser,url=a.url,cache_mib=a.cache_mib,reuse=a.reuse)
        if not a.dry_run: os.execv(result['argv'][0],result['argv'])
    print(json.dumps(result,indent=2))
def cli(browser):
    try: main(browser)
    except (ValueError,OSError,KeyError,TypeError,subprocess.CalledProcessError) as e:
        print('pd-'+browser+':',e,file=sys.stderr); sys.exit(1)
