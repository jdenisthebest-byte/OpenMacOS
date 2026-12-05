"""Measure FMG reference operations on a synthetic bundle, not Firefox execution."""
import json, pathlib, statistics, tempfile, time, platform, sys
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent))
from test_fmg import fixture, ff, fmg

def measure(fn):
    t=time.perf_counter(); value=fn(); return value,(time.perf_counter()-t)*1000

with tempfile.TemporaryDirectory() as t:
    root=pathlib.Path(t); app=fixture(root); data=app/'Contents'/'Resources'; data.mkdir()
    block=bytes(range(256))*4096
    with (data/'64MiB-fixture.dat').open('wb') as out:
        for _ in range(64): out.write(block)
    for i in range(256): (data/f'{i:04d}.dat').write_bytes(block[:4096])
    image=root/'test.fmg'; store=root/'store'
    meta,pack_ms=measure(lambda:ff.pack(app,image))
    def verify():
        with fmg.Image(image) as im: im.verify()
    _,verify_ms=measure(verify)
    installed,install_ms=measure(lambda:ff.install(image,store,meta['sha256']))
    image_size=image.stat().st_size; image.unlink()
    samples=[measure(lambda:ff.launch_plan(store,installed['id']))[1] for _ in range(30)]
    print(json.dumps({'environment':platform.platform(),'engine':'Python reference','fixture':'synthetic 64 MiB data + 256 small files + synthetic Mach-O header; not Firefox','image_bytes':image_size,'pack_ms':round(pack_ms,2),'verify_ms':round(verify_ms,2),'first_install_ms':round(install_ms,2),'warm_launch_plan_median_ms':round(statistics.median(samples),3),'warm_launch_plan_samples':len(samples),'page_cache':'not flushed; first install not guaranteed cold disk','actual_browser_launched':False},indent=2))
