"""Chromium FMG cache: trusted runtime, verified installation, no security bypass."""
import argparse,hashlib,json,os,pathlib,shutil,stat,struct,subprocess,sys,tempfile
import fmg
from fmg_browser import private_dir, digest, HEX, PROFILE

def runtime(path):
    path=pathlib.Path(path);exe=path/'chromium'
    if not path.is_dir() or path.is_symlink() or exe.is_symlink() or not exe.is_file() or not exe.stat().st_mode&0o111:raise ValueError('missing real executable chromium')
    with exe.open('rb') as f:h=f.read(64)
    if len(h)!=64 or h[:7]!=b'\x7fELF\x02\x01\x01' or struct.unpack_from('<H',h,18)[0]!=62:raise ValueError('expected x86-64 Linux ELF Chromium')
    for name in ('resources.pak','icudtl.dat','chrome_crashpad_handler','locales'):
        p=path/name
        if not p.exists() or not p.resolve().is_relative_to(path.resolve()):raise ValueError('missing runtime resource: '+name)
    return exe

def install(image,store,expected):
    if not HEX.fullmatch(expected):raise ValueError('provide trusted SHA-256 (not just CRC)')
    store=private_dir(pathlib.Path(store).absolute());apps=private_dir(store/'apps');dest=apps/expected
    if os.path.lexists(dest):
        # Explicit install verifies the supplied package; run uses already-installed ID.
        if digest(image)!=expected:raise ValueError('SHA-256 mismatch')
        runtime(private_dir(dest,False)/'runtime');return {'id':expected,'cached':True}
    with tempfile.TemporaryDirectory(prefix='.install-',dir=apps) as t:
        t=pathlib.Path(t);snapshot=t/'package.fmg';h=hashlib.sha256()
        with open(image,'rb') as src,snapshot.open('xb') as out:
            while b:=src.read(1024*1024):h.update(b);out.write(b)
        if h.hexdigest()!=expected:raise ValueError('SHA-256 mismatch')
        stage=private_dir(t/'stage')
        with fmg.Image(snapshot) as im:im.unpack(stage/'runtime')
        runtime(stage/'runtime')
        try:os.rename(stage,dest)
        except OSError:
            if not dest.is_dir():raise
            runtime(private_dir(dest,False)/'runtime')
    return {'id':expected,'cached':False}

def plan(store,key,profile='default',low_memory=False,software=False):
    if not HEX.fullmatch(key) or not PROFILE.fullmatch(profile) or profile in ('.','..'):raise ValueError('invalid ID or profile')
    store=private_dir(pathlib.Path(store).absolute(),False);apps=private_dir(store/'apps',False);entry=private_dir(apps/key,False)
    exe=runtime(entry/'runtime');profile_dir=private_dir(private_dir(store/'profiles')/profile)
    args=[str(exe),'--user-data-dir='+str(profile_dir),'--no-first-run','--no-default-browser-check']
    if low_memory:args.append('--disk-cache-size=134217728')
    if software:args.append('--disable-gpu')
    return args

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--store',default=str(pathlib.Path.home()/'.fmg-chromium'));s=p.add_subparsers(dest='op',required=True)
    q=s.add_parser('pack');q.add_argument('runtime');q.add_argument('image');q.add_argument('--level',type=int,default=9)
    q=s.add_parser('install');q.add_argument('image');q.add_argument('--sha256',required=True)
    q=s.add_parser('run');q.add_argument('id');q.add_argument('--profile',default='default');q.add_argument('--low-memory',action='store_true');q.add_argument('--software',action='store_true');q.add_argument('--dry-run',action='store_true')
    a=p.parse_args()
    try:
        if a.op=='pack':runtime(a.runtime);fmg.pack(a.runtime,a.image,a.level);result={'image':a.image,'sha256':digest(a.image)}
        elif a.op=='install':result=install(a.image,a.store,a.sha256)
        else:
            args=plan(a.store,a.id,a.profile,a.low_memory,a.software);result={'argv':args}
            if not a.dry_run:
                if sys.platform!='linux' or os.getuid()==0:raise ValueError('Linux execution needs a non-root user; XNU sandbox support is unverified')
                env=os.environ.copy()
                # Honor the real desktop session; use distro Fontconfig when available.
                if pathlib.Path('/etc/fonts/fonts.conf').is_file():env.setdefault('FONTCONFIG_FILE','/etc/fonts/fonts.conf')
                os.execve(args[0],args,env)
        print(json.dumps(result,indent=2))
    except (OSError,ValueError,RuntimeError) as e:print('pd-chromium:',e,file=sys.stderr);sys.exit(1)
