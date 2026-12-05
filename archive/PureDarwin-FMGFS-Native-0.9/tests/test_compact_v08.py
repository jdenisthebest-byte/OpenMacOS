import os, pathlib, struct, subprocess, sys, tempfile, unittest
ROOT=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT))
import fmg, fmg_chromium as chromium
from fmg_browser import digest

class Compact(unittest.TestCase):
    def setUp(self):
        self.t=tempfile.TemporaryDirectory();self.root=pathlib.Path(self.t.name);self.src=self.root/'src';self.src.mkdir();self.img=self.root/'compact.fmg'
        # Distinct runs with a known boundary; deterministic and quick to compress.
        self.raw=b'a'*(8*1024**2-31)+bytes(range(256))*512+b'b'* (1024**2)
        (self.src/'binary').write_bytes(self.raw);(self.src/'empty').touch();(self.src/'link').symlink_to('binary')
    def tearDown(self):self.t.cleanup()
    def test_roundtrip_all_sizes(self):
        for n in (4,8,16,32):
            with self.subTest(n=n):
                img=self.root/f'{n}.fmg';dest=self.root/f'{n}';fmg.pack(self.src,img,1,2,chunk_mib=n)
                with fmg.Image(img) as im:
                    self.assertEqual(im.chunk,n*1024**2);im.verify(2);im.unpack(dest,2);im.audit(dest)
                self.assertEqual((dest/'binary').read_bytes(),self.raw);self.assertEqual(os.readlink(dest/'link'),'binary')
                self.assertEqual(img.read_bytes()[:8],fmg.MAGIC if n==4 else fmg.MAGIC3)
    def test_range_crossing_boundary(self):
        fmg.pack(self.src,self.img,1,2,chunk_mib=8)
        with fmg.Image(self.img) as im:
            e=im.by_path['binary'];start=8*1024**2-99;length=512
            self.assertEqual(im.read_range(e,start,length),self.raw[start:start+length]);self.assertEqual(im.read_range(e,len(self.raw),0),b'')
            self.assertEqual(im.read_range(e,0,len(self.raw)),self.raw)
    def test_bad_flags(self):
        fmg.pack(self.src,self.img,1,2,chunk_mib=8)
        with self.img.open('r+b') as f:f.seek(12);f.write(struct.pack('<I',63))
        with self.assertRaises(ValueError):fmg.Image(self.img)
    def test_bad_v2_flags(self):
        fmg.pack(self.src,self.img,1,2)
        with self.img.open('r+b') as f:f.seek(12);f.write(struct.pack('<I',24))
        with self.assertRaises(ValueError):fmg.Image(self.img)
    def test_invalid_sizes(self):
        for n in (0,1,3,64,16.0,True):
            with self.subTest(n=n), self.assertRaises(ValueError):fmg.pack(self.src,self.img,1,chunk_mib=n)
    def test_corruption_not_published(self):
        fmg.pack(self.src,self.img,1,2,chunk_mib=8)
        with fmg.Image(self.img) as im:
            block=im.by_path['binary'].blocks[-1];off=im.base+block[0]+block[2]-1
        with self.img.open('r+b') as f:f.seek(off);b=f.read(1);f.seek(off);f.write(bytes([b[0]^1]))
        with fmg.Image(self.img) as im:
            with self.assertRaises(ValueError):im.unpack(self.root/'output',2)
        self.assertFalse((self.root/'output').exists())
    def test_default_unchanged(self):
        fmg.pack(self.src,self.img,1,2);other=self.root/'old.fmg';fmg.pack(self.src,other,1,2,chunk_mib=4);self.assertEqual(self.img.read_bytes(),other.read_bytes())
    def test_cli_compact(self):
        subprocess.run([sys.executable,str(ROOT/'fmg.py'),'pack',str(self.src),str(self.img),'--compact','--level','1'],check=True)
        with fmg.Image(self.img) as im:self.assertEqual(im.chunk,16*1024**2);im.verify()
    def test_chromium_install(self):
        exe=self.src/'chromium';h=bytearray(64);h[:7]=b'\x7fELF\x02\x01\x01';struct.pack_into('<H',h,18,62);exe.write_bytes(h);exe.chmod(0o755)
        for n in ('resources.pak','icudtl.dat','chrome_crashpad_handler'):(self.src/n).write_bytes(b'x')
        (self.src/'locales').mkdir();fmg.pack(self.src,self.img,1,2,chunk_mib=16)
        result=chromium.install(self.img,self.root/'store',digest(self.img));self.assertFalse(result['cached']);self.assertTrue(chromium.install(self.img,self.root/'store',digest(self.img))['cached'])
        self.assertTrue(chromium.plan(self.root/'store',result['id'])[0].endswith('/chromium'))

if __name__=='__main__':unittest.main()
