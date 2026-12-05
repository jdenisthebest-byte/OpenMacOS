"""Chromium FMG cache: trusted runtime, verified installation, no security bypass."""
import argparse,hashlib,json,os,pathlib,shutil,stat,struct,subprocess,sys,tempfile
from fmg_launch import checked_url, cache_settings, warm_files, auto_warm_files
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
        import fmg
        with fmg.Image(snapshot) as im:im.unpack(stage/'runtime')
        runtime(stage/'runtime')
        try:os.rename(stage,dest)
        except OSError:
            if not dest.is_dir():raise
            runtime(private_dir(dest,False)/'runtime')
    return {'id':expected,'cached':False}

def plan(store,key,profile=None,low_memory=False,software=False,*,url=None,cache_mib=None,new_window=False):
    url=checked_url(url)
    profile,cache_mib=cache_settings(profile,low_memory,cache_mib)
    if not HEX.fullmatch(key) or not PROFILE.fullmatch(profile) or profile in ('.','..'):raise ValueError('invalid ID or profile')
    store=private_dir(pathlib.Path(store).absolute(),False);apps=private_dir(store/'apps',False);entry=private_dir(apps/key,False)
    exe=runtime(entry/'runtime');profile_dir=private_dir(private_dir(store/'profiles')/profile)
    args=[str(exe),'--user-data-dir='+str(profile_dir),'--no-first-run','--no-default-browser-check']
    if cache_mib is not None:args.append('--disk-cache-size='+str(cache_mib*1024**2))
    if software:args.append('--disable-gpu')
    if new_window:args.append('--new-window')
    if url:args.append(url)
    return args

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--store',default=str(pathlib.Path.home()/'.fmg-chromium'));s=p.add_subparsers(dest='op',required=True)
    q=s.add_parser('pack');q.add_argument('runtime');q.add_argument('image');q.add_argument('--level',type=int,default=None);q.add_argument('--workers',type=int);q.add_argument('--compact',action='store_true');q.add_argument('--chunk-mib',type=int,choices=(4,8,16,32))
    q=s.add_parser('install');q.add_argument('image');q.add_argument('--sha256',required=True)
    q=s.add_parser('run');q.add_argument('id');q.add_argument('--profile');q.add_argument('--low-memory',action='store_true');q.add_argument('--software',action='store_true');q.add_argument('--dry-run',action='store_true')
    q.add_argument('--url');q.add_argument('--cache-mib',type=int);q.add_argument('--new-window',action='store_true')
    q=s.add_parser('warm');q.add_argument('id');q.add_argument('--budget-mib',type=int,default=32);q.add_argument('--auto',action='store_true',help='cap prewarming by available Linux memory and pressure')
    a=p.parse_args()
    try:
        if a.op=='pack':
            import fmg
            runtime(a.runtime);fmg.pack(a.runtime,a.image,a.level if a.level is not None else (fmg.COMPACT_LEVEL if a.compact else fmg.DEFAULT_LEVEL),a.workers,chunk_mib=a.chunk_mib if a.chunk_mib is not None else (fmg.COMPACT_CHUNK_MIB if a.compact else 4));result={'image':a.image,'sha256':digest(a.image)}
        elif a.op=='install':result=install(a.image,a.store,a.sha256)
        elif a.op=='warm':
            if not HEX.fullmatch(a.id):raise ValueError('invalid installation ID')
            store=private_dir(pathlib.Path(a.store).absolute(),False);entry=private_dir(private_dir(store/'apps',False)/a.id,False);rt=entry/'runtime';exe=runtime(rt)
            result=(auto_warm_files if a.auto else warm_files)([rt/'icudtl.dat',rt/'resources.pak',exe],a.budget_mib)
        else:
            args=plan(a.store,a.id,a.profile,a.low_memory,a.software,url=a.url,cache_mib=a.cache_mib,new_window=a.new_window);result={'argv':args}
            if not a.dry_run:
                if sys.platform!='linux' or os.getuid()==0:raise ValueError('Linux execution needs a non-root user; XNU sandbox support is unverified')
                env=os.environ.copy()
                # Honor the real desktop session; use distro Fontconfig when available.
                if pathlib.Path('/etc/fonts/fonts.conf').is_file():env.setdefault('FONTCONFIG_FILE','/etc/fonts/fonts.conf')
                os.execve(args[0],args,env)
        print(json.dumps(result,indent=2))
    except (OSError,ValueError,RuntimeError) as e:print('pd-chromium:',e,file=sys.stderr);sys.exit(1)
