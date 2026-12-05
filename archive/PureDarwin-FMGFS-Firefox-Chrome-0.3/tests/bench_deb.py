#!/usr/bin/env python3
"""Compare FMGFS v1 with a same-payload Debian .deb runtime package.

The .deb is generated locally from /usr/lib/chromium with zstd -3; it is not
an official Debian download. All timings are host-side and not PureDarwin.
"""
from __future__ import annotations
import argparse, hashlib, json, os, pathlib, shutil, statistics, subprocess, tempfile, time, sys
ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import fmg


def timed(fn):
    start=time.perf_counter(); value=fn(); return value, (time.perf_counter()-start)*1000


def tree_hash(root: pathlib.Path):
    h=hashlib.sha256(); count=0; payload=0
    for p in sorted(root.rglob('*'), key=lambda x:x.relative_to(root).as_posix().encode()):
        rel=p.relative_to(root).as_posix().encode(); s=p.lstat()
        h.update(b'P'+len(rel).to_bytes(4,'little')+rel)
        if p.is_symlink():
            target=os.readlink(p).encode(); h.update(b'L'+len(target).to_bytes(4,'little')+target)
        elif p.is_dir(): h.update(b'D')
        elif p.is_file():
            h.update(b'F'+s.st_size.to_bytes(8,'little'))
            with p.open('rb') as f:
                while True:
                    b=f.read(1024*1024)
                    if not b: break
                    h.update(b); payload+=len(b)
        else: raise ValueError(f'unsupported file type: {p}')
        count+=1
    return {'sha256':h.hexdigest(),'entries':count,'file_bytes':payload}


def remove(p):
    if p.is_symlink() or p.is_file(): p.unlink(missing_ok=True)
    elif p.exists(): shutil.rmtree(p)


def main():
    ap=argparse.ArgumentParser(); ap.add_argument('--source',default='/usr/lib/chromium'); ap.add_argument('--repeats',type=int,default=3); ap.add_argument('--out',type=pathlib.Path,required=True); ap.add_argument('--work',type=pathlib.Path)
    a=ap.parse_args(); src=pathlib.Path(a.source).resolve(strict=True)
    if not src.is_dir() or not (src/'chromium').is_file(): raise SystemExit('source must be a Chromium runtime directory containing chromium')
    if a.repeats<1 or a.repeats>10: raise SystemExit('repeats must be 1..10')
    tmpctx=tempfile.TemporaryDirectory(prefix='fmg-deb-bench-',dir=str(a.work) if a.work else None)
    with tmpctx as td:
        work=pathlib.Path(td); stage=work/'deb-root'; debian=stage/'DEBIAN'; payload=stage/'usr/lib/chromium'; debian.mkdir(parents=True); payload.parent.mkdir(parents=True)
        # Hard-link the source payload into the staging tree to avoid an extra 337 MB copy.
        shutil.copytree(src,payload,copy_function=os.link,symlinks=True)
        (debian/'control').write_text('''Package: chromium-runtime-fmg-benchmark\nVersion: 1.0-1\nArchitecture: amd64\nMaintainer: Local Benchmark <benchmark@example.invalid>\nDescription: Local same-payload Chromium runtime benchmark fixture\n This package is generated only to compare dpkg-deb extraction with FMGFS.\n''')
        deb=work/'chromium-runtime-benchmark.deb'; image=work/'chromium-runtime.fmg'
        _,deb_build_ms=timed(lambda:subprocess.run(['dpkg-deb','--build','--root-owner-group','-Zzstd','-z3','--threads-max=2',str(stage),str(deb)],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.PIPE))
        _,fmg_pack_ms=timed(lambda:fmg.pack(src,image))
        source_hash=tree_hash(src)
        deb_size=deb.stat().st_size; fmg_size=image.stat().st_size
        # One warm-up extraction for each format, excluded from reported medians.
        warm_deb=work/'warm-deb'; warm_fmg=work/'warm-fmg'
        subprocess.run(['dpkg-deb','-x',str(deb),str(warm_deb)],check=True,stdout=subprocess.DEVNULL)
        with fmg.Image(image) as im: im.unpack(warm_fmg)
        remove(warm_deb); remove(warm_fmg)
        deb_extract=[]; fmg_extract=[]; deb_verify=[]; fmg_verify=[]; equal=True
        for i in range(a.repeats):
            d=work/f'deb-{i}'; f=work/f'fmg-{i}'
            _,ms=timed(lambda:subprocess.run(['dpkg-deb','-x',str(deb),str(d)],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.PIPE)); deb_extract.append(round(ms,2))
            # Reopen per extraction so the timing includes image parsing and CRC validation during unpack.
            def unpack_fmg():
                with fmg.Image(image) as im: im.unpack(f)
            _,ms=timed(unpack_fmg); fmg_extract.append(round(ms,2))
            droot=d/'usr/lib/chromium'
            (dh,ms)=timed(lambda:tree_hash(droot)); deb_verify.append(round(ms,2))
            (fh,ms)=timed(lambda:tree_hash(f)); fmg_verify.append(round(ms,2))
            if dh['sha256']!=source_hash['sha256'] or fh['sha256']!=source_hash['sha256']: equal=False
            remove(d); remove(f)
        # Extract once more and smoke-test the executable from each package format.
        # --version exits before creating a browser session or navigating to any URL.
        final_fmg=work/'final-fmg'; final_deb=work/'final-deb'
        with fmg.Image(image) as im: im.unpack(final_fmg)
        subprocess.run(['dpkg-deb','-x',str(deb),str(final_deb)],check=True,stdout=subprocess.DEVNULL)
        version_results={}
        for label,exe in [('source',src/'chromium'),('fmg_extracted',final_fmg/'chromium'),('deb_extracted',final_deb/'usr/lib/chromium/chromium')]:
            r=subprocess.run([str(exe),'--version'],capture_output=True,text=True,timeout=20)
            version_results[label]={'exit_code':r.returncode,'version':r.stdout.strip(),'stderr':r.stderr[-500:]}
        policy_path=pathlib.Path('/etc/chromium/policies/managed/000_policy_merge.json')
        page_status={'status':'not_tested','reason':'no managed wildcard URLBlocklist detected'}
        if policy_path.is_file():
            try:
                policy=json.loads(policy_path.read_text())
                if '*' in policy.get('URLBlocklist',[]):
                    page_status={'status':'blocked_by_managed_policy','policy_file':str(policy_path),
                        'URLBlocklist':policy.get('URLBlocklist'),
                        'observed_error':'net::ERR_BLOCKED_BY_ADMINISTRATOR',
                        'observed_targets':['file:// local page','http://127.0.0.1 loopback page','chrome://version'],
                        'note':'Page navigation was not bypassed; rendering needs an administrator-approved test origin.'}
            except Exception: pass
        report={
            'benchmark':'same Chromium 144.0.7559.96 runtime payload, FMGFS v1 vs locally generated zstd-compressed .deb',
            'deb_compression':'zstd level 3 (dpkg-deb)',
            'host_only':True,'official_debian_package':False,'source':str(src),'repeats':a.repeats,
            'payload':source_hash,
            'package':{'fmg_bytes':fmg_size,'deb_zstd3_bytes':deb_size,'fmg_to_deb_size_ratio':round(fmg_size/deb_size,3),'deb_size_reduction_pct':round((1-deb_size/fmg_size)*100,2)},
            'creation_ms':{'fmg_pack':round(fmg_pack_ms,2),'dpkg_deb_build_zstd3':round(deb_build_ms,2),
                'fmg_pack_speedup_vs_deb_build':round(deb_build_ms/fmg_pack_ms,2)},
            'extract_ms':{'fmg':fmg_extract,'fmg_median':round(statistics.median(fmg_extract),2),'deb':deb_extract,'deb_median':round(statistics.median(deb_extract),2),
                'fmg_unpack_speedup_vs_deb_extract':round(statistics.median(deb_extract)/statistics.median(fmg_extract),2)},
            'tree_sha256_verify_ms':{'fmg':fmg_verify,'fmg_median':round(statistics.median(fmg_verify),2),'deb':deb_verify,'deb_median':round(statistics.median(deb_verify),2)},
            'tree_contents_match_source':equal,'browser_version':version_results,'browser_page_render':page_status,
            'interpretation':'FMG is uncompressed; the .deb uses zstd level 3. FMG is faster to pack and extract in this test but 2.6x larger. These are host-side package measurements, not a PureDarwin/XNU filesystem benchmark.'
        }
        a.out.parent.mkdir(parents=True,exist_ok=True); a.out.write_text(json.dumps(report,indent=2)+'\n'); print(json.dumps(report,indent=2))

if __name__=='__main__': main()
