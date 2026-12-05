import os,pathlib,struct,sys,tempfile,unittest
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT))
import fmg,fmg_native

@unittest.skipUnless(fmg_native.load() and fmg._combine,'compile native extractor first')
class Native(unittest.TestCase):
    def setUp(self):
        self.t=tempfile.TemporaryDirectory();self.root=pathlib.Path(self.t.name);self.src=self.root/'src';self.src.mkdir();self.img=self.root/'sample.fmg'
        (self.src/'directory').mkdir();(self.src/'directory'/'large').write_bytes(b'x'* (16*1024**2)+b'z'*123)
        (self.src/'directory'/'large').chmod(0o755);(self.src/'empty').touch();(self.src/'random').write_bytes(os.urandom(32768));(self.src/'link').symlink_to('directory/large');(self.src/'emptydir').mkdir()
        fmg.pack(self.src,self.img,1,2,chunk_mib=8)
    def tearDown(self):self.t.cleanup()
    def test_native_roundtrip(self):
        with fmg.Image(self.img) as im,patch.object(fmg.v1.Image,'unpack',side_effect=AssertionError('fallback used')):
            im.unpack(self.root/'native',4);im.audit(self.root/'native')
        self.assertEqual((self.root/'native'/'random').read_bytes(),(self.src/'random').read_bytes())
    def test_native_and_reference_identical(self):
        with fmg.Image(self.img) as im:
            im.unpack(self.root/'native',4)
            with patch.dict(os.environ,{'FMG_NATIVE':'0'}):im.unpack(self.root/'reference',4)
            im.audit(self.root/'native');im.audit(self.root/'reference')
    def test_native_data_corruption(self):
        with fmg.Image(self.img) as im:
            b=im.by_path['random'].blocks[0];offset=im.base+b[0]+b[2]-1
        with self.img.open('r+b') as f:f.seek(offset);a=f.read(1);f.seek(offset);f.write(bytes([a[0]^1]))
        with fmg.Image(self.img) as im,self.assertRaisesRegex(ValueError,'CRC mismatch'):im.unpack(self.root/'native',4)
        self.assertFalse((self.root/'native').exists());self.assertFalse(list(self.root.glob('.fmg-*')))
    def test_native_file_crc(self):
        with self.img.open('r+b') as f:
            f.seek(fmg.HEADER.size+fmg.RECORD.size+len('directory')+28);a=f.read(4);f.seek(-4,1);f.write(struct.pack('<I',struct.unpack('<I',a)[0]^1))
        with fmg.Image(self.img) as im,self.assertRaisesRegex(ValueError,'file CRC mismatch'):im.unpack(self.root/'native',4)
        self.assertFalse((self.root/'native').exists())
    def test_existing_destination(self):
        dest=self.root/'existing';dest.mkdir();(dest/'keep').write_text('safe')
        with fmg.Image(self.img) as im,self.assertRaises(FileExistsError):im.unpack(dest,4)
        self.assertEqual((dest/'keep').read_text(),'safe')
    def test_no_native_fallback(self):
        with fmg.Image(self.img) as im,patch.object(fmg_native,'load',return_value=None):im.unpack(self.root/'fallback',4);im.audit(self.root/'fallback')
    def test_one_worker(self):
        with fmg.Image(self.img) as im:im.unpack(self.root/'serial',1);im.audit(self.root/'serial')
