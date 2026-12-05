"""Run only after compiling Rust. Tests byte compatibility, not a Darwin boot."""
import pathlib, subprocess, sys, tempfile
ROOT=pathlib.Path(__file__).resolve().parents[1]; sys.path.insert(0,str(ROOT)); import fmg
engine=pathlib.Path(sys.argv[1]).resolve(strict=True)
with tempfile.TemporaryDirectory() as t:
    root=pathlib.Path(t); src=root/'src'; src.mkdir(); (src/'a').write_bytes(b'FMG\0'*100000); (src/'a').chmod(0o755); (src/'link').symlink_to('a')
    p=root/'python.fmg'; r=root/'rust.fmg'; fmg.pack(src,p)
    subprocess.run([engine,'verify',p],check=True); subprocess.run([engine,'unpack',p,root/'rust-output'],check=True)
    subprocess.run([engine,'pack',src,r],check=True); assert p.read_bytes()==r.read_bytes()
    with fmg.Image(r) as im: im.verify(); im.unpack(root/'python-output')
    assert (root/'rust-output'/'link').read_bytes()==(root/'python-output'/'link').read_bytes()
    print('Rust/Python FMG cross-engine round trip passed')
