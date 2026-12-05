import pathlib,sys,tempfile,unittest,os,struct
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]))
import fmg,fmg_v1,fmg_chromium as c
from fmg_browser import digest
class V2(unittest.TestCase):
 def setUp(self):self.t=tempfile.TemporaryDirectory();self.p=pathlib.Path(self.t.name);self.s=self.p/'src';self.s.mkdir();self.i=self.p/'a.fmg'
 def tearDown(self):self.t.cleanup()
 def test_range(self):
  raw=b'a'*(fmg.CHUNK-7)+bytes(range(256))*10000;(self.s/'bin').write_bytes(raw);fmg.pack(self.s,self.i)
  with fmg.Image(self.i) as im:
   e=im.by_path['bin'];self.assertEqual(im.read_range(e,fmg.CHUNK-10,1000),raw[fmg.CHUNK-10:fmg.CHUNK+990]);self.assertEqual(im.read_range(e,len(raw),0),b'');im.verify()
  self.assertLess(self.i.stat().st_size,len(raw)//10)
 def test_raw_fallback(self):
  data=os.urandom(10000);(self.s/'random').write_bytes(data);fmg.pack(self.s,self.i)
  with fmg.Image(self.i) as im:self.assertEqual(im.by_path['random'].blocks[0][1:3],(10000,10000));self.assertEqual(im.read(im.by_path['random']),data)
 def test_legacy(self):
  (self.s/'a').write_bytes(b'old');fmg_v1.pack(self.s,self.i)
  with fmg.Image(self.i) as im:im.verify();self.assertEqual(im.read(im.by_path['a']),b'old')
 def test_corrupt_compressed(self):
  (self.s/'a').write_bytes(b'abc'*100000);fmg.pack(self.s,self.i);raw=bytearray(self.i.read_bytes());raw[-1]^=1;self.i.write_bytes(raw)
  with fmg.Image(self.i) as im:
   with self.assertRaises(ValueError):im.unpack(self.p/'out')
  self.assertFalse((self.p/'out').exists())
 def test_invalid_block(self):
  (self.s/'a').write_bytes(b'abc'*100);fmg.pack(self.s,self.i);raw=bytearray(self.i.read_bytes());struct.pack_into('<I',raw,fmg.HEADER.size+fmg.RECORD.size+1,2**31);self.i.write_bytes(raw)
  with self.assertRaises(ValueError):fmg.Image(self.i)
 def test_chromium_cache(self):
  exe=self.s/'chromium';h=bytearray(64);h[:7]=b'\x7fELF\x02\x01\x01';struct.pack_into('<H',h,18,62);exe.write_bytes(h);exe.chmod(0o755)
  for n in ('resources.pak','icudtl.dat','chrome_crashpad_handler'):(self.s/n).touch()
  (self.s/'locales').mkdir();fmg.pack(self.s,self.i);store=self.p/'store';key=digest(self.i);self.assertFalse(c.install(self.i,store,key)['cached']);self.assertTrue(c.install(self.i,store,key)['cached']);self.i.unlink();args=c.plan(store,key,low_memory=True);self.assertTrue(pathlib.Path(args[0]).is_file());self.assertNotIn('--no-sandbox',args)
 def test_invalid_runtime(self):
  with self.assertRaises(ValueError):c.runtime(self.s)
if __name__=='__main__':unittest.main()
