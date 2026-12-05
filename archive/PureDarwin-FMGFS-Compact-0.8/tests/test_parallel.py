"""Regression tests for v0.5's bounded parallel engine."""
import pathlib,struct,sys,tempfile,unittest
from unittest.mock import patch
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]))
import fmg

class Parallel(unittest.TestCase):
 def setUp(self):
  self.temp=tempfile.TemporaryDirectory();self.root=pathlib.Path(self.temp.name);self.src=self.root/'src';self.src.mkdir();self.img=self.root/'archive.fmg'
  # Deliberately cross multiple block boundaries with nonidentical blocks.
  self.payload=b'A'*fmg.CHUNK+b'B'*fmg.CHUNK+bytes(range(256))*512
  (self.src/'binary').write_bytes(self.payload)
 def tearDown(self):self.temp.cleanup()
 def test_deterministic_across_workers(self):
  one=self.root/'one.fmg';fmg.pack(self.src,one,9,1);fmg.pack(self.src,self.img,9,4)
  self.assertEqual(one.read_bytes(),self.img.read_bytes())
 def test_parallel_unpack_and_serial_verify(self):
  fmg.pack(self.src,self.img,9,4)
  with fmg.Image(self.img) as im:
   im.unpack(self.root/'out',4);im.verify(1);im.verify(4)
  self.assertEqual((self.root/'out'/'binary').read_bytes(),self.payload)
 def test_corruption_in_final_parallel_block_not_published(self):
  fmg.pack(self.src,self.img,9,4)
  with self.img.open('r+b') as f:
   f.seek(-1,2);b=f.read(1);f.seek(-1,2);f.write(bytes([b[0]^0x80]))
  with fmg.Image(self.img) as im:
   with self.assertRaises(ValueError):im.unpack(self.root/'out',4)
  self.assertFalse((self.root/'out').exists());self.assertFalse(list(self.root.glob('.fmg-*')))
 def test_file_crc_still_checked(self):
  fmg.pack(self.src,self.img,9,4)
  with self.img.open('r+b') as f:
   # whole-file CRC field, independent of per-block checksum fields
   f.seek(fmg.HEADER.size+28);raw=f.read(4);f.seek(-4,1);f.write(struct.pack('<I',struct.unpack('<I',raw)[0]^1))
  with fmg.Image(self.img) as im:
   with self.assertRaisesRegex(ValueError,'file CRC mismatch'):im.verify(4)
 def test_libz_combine_fallback(self):
  fmg.pack(self.src,self.img,9,4)
  with patch.object(fmg,'_combine',None):
   another=self.root/'fallback.fmg';fmg.pack(self.src,another,9,4)
   self.assertEqual(self.img.read_bytes(),another.read_bytes())
   with fmg.Image(another) as im:im.unpack(self.root/'out',4)
  self.assertEqual((self.root/'out'/'binary').read_bytes(),self.payload)
 def test_worker_limits(self):
  for n in (0,-1,5):
   with self.assertRaises(ValueError):fmg.pack(self.src,self.img,9,n)
  fmg.pack(self.src,self.img,9,1)
  with fmg.Image(self.img) as im:
   with self.assertRaises(ValueError):im.verify(5)

if __name__=='__main__':unittest.main()
