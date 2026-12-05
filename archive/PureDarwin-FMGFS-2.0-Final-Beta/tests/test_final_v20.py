import ctypes as C, os, pathlib, struct, sys, tempfile, unittest
from unittest.mock import patch
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]))
import fmg, fmg_native, fmg_launch

@unittest.skipUnless(fmg_native.load('fmg_verify') and fmg_native.load('fmg_range') and fmg._combine,'compile 2.0 native library')
class FinalBeta(unittest.TestCase):
    def setUp(self):
        self.t=tempfile.TemporaryDirectory();self.root=pathlib.Path(self.t.name);src=self.root/'src';src.mkdir()
        self.raw=b'a'*fmg.CHUNK+b'b'*fmg.CHUNK+os.urandom(65536)
        (src/'payload').write_bytes(self.raw);(src/'empty').touch();(src/'link').symlink_to('payload')
        self.img=self.root/'payload.fmg';fmg.pack(src,self.img,1,2)
    def tearDown(self):self.t.cleanup()
    def test_native_verify_without_reference(self):
        with fmg.Image(self.img) as im,patch.object(im,'parallel',side_effect=AssertionError('reference path used')):im.verify(4)
    def test_verify_detects_corrupt_raw_block(self):
        with fmg.Image(self.img) as im:off,r,s,c=im.by_path['payload'].blocks[-1];pos=im.base+off+s-1
        with self.img.open('r+b') as f:f.seek(pos);b=f.read(1);f.seek(pos);f.write(bytes([b[0]^1]))
        with fmg.Image(self.img) as im,self.assertRaisesRegex(ValueError,'CRC mismatch'):im.verify(4)
    def test_range_matches_reference(self):
        with fmg.Image(self.img) as im:
            e=im.by_path['payload']
            for start,length in [(0,1),(0,fmg.CHUNK),(fmg.CHUNK-100,300),(100,2*fmg.CHUNK),(2*fmg.CHUNK,65536),(len(self.raw),0)]:
                a=im.read_range(e,start,length)
                with patch.dict(os.environ,{'FMG_NATIVE':'0'}):b=im.read_range(e,start,length)
                self.assertEqual(a,b);self.assertEqual(a,self.raw[start:start+length])
    def test_range_rejects_corrupt_intersecting_block_even_outside_slice(self):
        with fmg.Image(self.img) as im:off,r,s,c=im.by_path['payload'].blocks[-1];pos=im.base+off+s-1
        with self.img.open('r+b') as f:f.seek(pos);b=f.read(1);f.seek(pos);f.write(bytes([b[0]^1]))
        with fmg.Image(self.img) as im:
            self.assertEqual(im.read_range(im.by_path['payload'],0,16),b'a'*16)
            with self.assertRaisesRegex(ValueError,'CRC mismatch'):im.read_range(im.by_path['payload'],2*fmg.CHUNK,1)
    def test_range_rejects_overlapping_native_jobs(self):
        fn=fmg_native.load('fmg_range');out=(C.c_ubyte*8)()
        jobs=(fmg_native.RangeJob*2)(fmg_native.RangeJob(0,0,4,4,0,0,4),fmg_native.RangeJob(4,2,4,4,0,0,4))
        with self.img.open('rb') as f:self.assertEqual(fn(f.fileno(),jobs,2,2,out,8),6)
    def test_range_rejects_bounds(self):
        with fmg.Image(self.img) as im:
            for offset,length in [(-1,1),(0,-1),(len(self.raw),1),(0,len(self.raw)+1)]:
                with self.assertRaises(ValueError):im.read_range(im.by_path['payload'],offset,length)
    def test_memory_pressure_reduces_auto_workers(self):
        with fmg.Image(self.img) as im,patch.dict(os.environ,{},clear=True):
            with patch.object(fmg_launch,'memory_headroom',return_value=(1024**3,'memory pressure')):self.assertEqual(im.decode_workers(),1)
            with patch.object(fmg_launch,'memory_headroom',return_value=(32*1024**2,'ok')):self.assertEqual(im.decode_workers(),1)
            with patch.object(fmg_launch,'memory_headroom',return_value=(None,'unknown')):self.assertLessEqual(im.decode_workers(),2)
            with patch.object(fmg_launch,'memory_headroom',return_value=(0,'memory pressure')):self.assertEqual(im.decode_workers(4),4)
    def test_legacy_native_symbol_fallback(self):
        with fmg.Image(self.img) as im,patch.object(fmg_native,'load',return_value=None):
            im.verify(2);self.assertEqual(im.read_range(im.by_path['payload'],0,16),b'a'*16)
    def test_range_native_truncated_after_open(self):
        with fmg.Image(self.img) as im:
            self.img.open('r+b').close();os.truncate(self.img,im.base+1)
            with self.assertRaises(ValueError):im.read_range(im.by_path['payload'],0,1)

if __name__=='__main__':unittest.main()
