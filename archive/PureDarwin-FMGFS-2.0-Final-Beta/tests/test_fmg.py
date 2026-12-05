import importlib.machinery
import importlib.util
import os
import pathlib
import plistlib
import shutil
import struct
import sys
import tempfile
import unittest

ROOT=pathlib.Path(__file__).resolve().parents[1]; sys.path.insert(0,str(ROOT))
import fmg
loader=importlib.machinery.SourceFileLoader('pd_firefox',str(ROOT/'pd-firefox'))
spec=importlib.util.spec_from_loader(loader.name,loader); ff=importlib.util.module_from_spec(spec); loader.exec_module(ff)

def fixture(root,arch=ff.X86_64):
    app=root/'Firefox.app'; mac=app/'Contents'/'MacOS'; mac.mkdir(parents=True)
    with (app/'Contents'/'Info.plist').open('wb') as f: plistlib.dump({'CFBundleIdentifier':'org.mozilla.firefox','CFBundleExecutable':'firefox','CFBundleShortVersionString':'fixture-only'},f)
    # Synthetic Mach-O header for architecture checks; never executed.
    p=mac/'firefox'; p.write_bytes(struct.pack('<IIIIIIII',0xfeedfacf,arch,3,2,0,0,0,0)); p.chmod(0o755)
    (mac/'example.dat').write_bytes(b'FMG fixture\0'*1000)
    (mac/'link').symlink_to('example.dat'); return app

class TestFMG(unittest.TestCase):
    def setUp(self): self.t=tempfile.TemporaryDirectory(); self.root=pathlib.Path(self.t.name); self.src=self.root/'src'; self.src.mkdir(); self.im=self.root/'test.fmg'
    def tearDown(self): self.t.cleanup()
    def make(self):
        (self.src/'dir').mkdir(); p=self.src/'dir'/'hello'; p.write_bytes(b'hello\x00world'); p.chmod(0o755); (self.src/'alias').symlink_to('dir/hello'); fmg.pack(self.src,self.im)
    def test_roundtrip(self):
        self.make()
        with fmg.Image(self.im) as im: im.verify(); im.unpack(self.root/'out')
        self.assertEqual((self.root/'out'/'alias').read_bytes(),b'hello\0world'); self.assertTrue((self.root/'out'/'alias').is_symlink()); self.assertEqual((self.root/'out'/'dir'/'hello').stat().st_mode&0o777,0o755)
    def test_reproducible(self):
        self.make(); other=self.root/'second.fmg'; fmg.pack(self.src,other); self.assertEqual(ff.digest(self.im),ff.digest(other))
    def test_empty(self):
        fmg.pack(self.src,self.im)
        with fmg.Image(self.im) as im: self.assertEqual(im.entries,[]); im.verify()
    def test_crc(self):
        self.make(); b=bytearray(self.im.read_bytes()); b[-1]^=1; self.im.write_bytes(b)
        with fmg.Image(self.im) as im:
            with self.assertRaises(ValueError): im.unpack(self.root/'out')
        self.assertFalse((self.root/'out').exists())
    def test_header_truncated(self):
        self.make(); self.im.write_bytes(self.im.read_bytes()[:-1]);
        with self.assertRaises(ValueError): fmg.Image(self.im)
    def test_path_traversal(self):
        (self.src/'abc').write_bytes(b'hi'); fmg.pack(self.src,self.im); b=bytearray(self.im.read_bytes()); b[fmg.HEADER.size+fmg.RECORD.size:fmg.HEADER.size+fmg.RECORD.size+3]=b'../'; self.im.write_bytes(b)
        with self.assertRaises(ValueError): fmg.Image(self.im)
    def test_unsafe_link(self):
        (self.src/'bad').symlink_to('../outside');
        with self.assertRaises(ValueError): fmg.pack(self.src,self.im)
        self.assertFalse(self.im.exists())
    def test_absolute_link(self):
        (self.src/'bad').symlink_to('/etc/passwd');
        with self.assertRaises(ValueError): fmg.pack(self.src,self.im)
    def test_loop(self):
        (self.src/'a').symlink_to('b'); (self.src/'b').symlink_to('a');
        with self.assertRaises(ValueError): fmg.pack(self.src,self.im)
    def test_internal_framework_links(self):
        d=self.src/'Framework'/'Versions'/'A'; d.mkdir(parents=True); (d/'lib').write_bytes(b'framework'); (d.parent/'Current').symlink_to('A'); (d.parent.parent/'lib').symlink_to('Versions/Current/lib'); fmg.pack(self.src,self.im)
        with fmg.Image(self.im) as im: im.unpack(self.root/'out')
        self.assertEqual((self.root/'out'/'Framework'/'lib').read_bytes(),b'framework')
    def test_link_escape_via_symlink(self):
        (self.src/'a').symlink_to('.'); (self.src/'b').symlink_to('a/../outside');
        with self.assertRaises(ValueError): fmg.pack(self.src,self.im)
    def test_no_overwrite(self):
        self.make(); (self.root/'out').mkdir()
        with fmg.Image(self.im) as im:
            with self.assertRaises(FileExistsError): im.unpack(self.root/'out')
        with self.assertRaises(FileExistsError): fmg.pack(self.src,self.im)
    def test_special_file(self):
        os.mkfifo(self.src/'fifo')
        with self.assertRaises(ValueError): fmg.pack(self.src,self.im)
    def test_large_file(self):
        p=self.src/'large'; p.write_bytes(bytes(range(256))*32768); fmg.pack(self.src,self.im)
        with fmg.Image(self.im) as im: im.verify(); im.unpack(self.root/'out')
        self.assertEqual(ff.digest(p),ff.digest(self.root/'out'/'large'))
    def test_bad_index_offsets(self):
        self.make(); b=bytearray(self.im.read_bytes()); struct.pack_into('<Q',b,32+12,2); self.im.write_bytes(b)
        with self.assertRaises(ValueError): fmg.Image(self.im)

class TestFirefox(unittest.TestCase):
    def setUp(self): self.t=tempfile.TemporaryDirectory(); self.root=pathlib.Path(self.t.name); self.store=self.root/'store'; self.app=fixture(self.root); self.im=self.root/'firefox.fmg'
    def tearDown(self): self.t.cleanup()
    def pack_install(self):
        meta=ff.pack(self.app,self.im); return ff.install(self.im,self.store,meta['sha256'])
    def test_pack_install_launch_plan(self):
        m=self.pack_install(); plan=ff.launch_plan(self.store,m['id']); self.assertTrue(pathlib.Path(plan['argv'][0]).exists()); self.assertFalse(m['cached']); self.assertEqual(plan['argv'][1],'-no-remote'); self.assertNotIn('sandbox',' '.join(plan['argv'])); self.assertFalse((pathlib.Path(plan['profile'])/'user.js').exists())
    def test_cached_no_image_needed(self):
        m=self.pack_install(); self.assertTrue(ff.install(self.im,self.store)['cached']); self.im.unlink(); self.assertTrue(ff.launch_plan(self.store,m['id'])['argv'])
    def test_reject_wrong_hash(self):
        ff.pack(self.app,self.im)
        with self.assertRaises(ValueError): ff.install(self.im,self.store,'0'*64)
    def test_reject_arm_only(self):
        p=self.app/'Contents'/'MacOS'/'firefox'; p.write_bytes(struct.pack('<IIIIIIII',0xfeedfacf,0x0100000c,3,2,0,0,0,0))
        with self.assertRaises(ValueError): ff.pack(self.app,self.im)
    def test_fat_x64(self):
        p=self.app/'Contents'/'MacOS'/'firefox'; thin=p.read_bytes(); p.write_bytes(struct.pack('>IIIIIII',0xcafebabe,1,ff.X86_64,3,28,32,0)+thin); self.assertTrue(ff.x64_macho(p))
    def test_profile_separate(self):
        m=self.pack_install(); plan=ff.launch_plan(self.store,m['id'],low_memory=True); self.assertEqual(plan['cache_limit_kib'],131072); prefs=(pathlib.Path(plan['profile'])/'user.js').read_text(); self.assertIn('131072',prefs); self.assertNotIn('security.sandbox',prefs); self.assertNotIn('fission',prefs); self.assertNotEqual(plan['profile'],ff.launch_plan(self.store,m['id'])['profile'])
    def test_profile_refuses_overwrite(self):
        m=self.pack_install(); plan=ff.launch_plan(self.store,m['id']); user=pathlib.Path(plan['profile'])/'user.js'; user.write_text('custom')
        with self.assertRaises(ValueError): ff.launch_plan(self.store,m['id'],profile='default',low_memory=True)
        self.assertEqual(user.read_text(),'custom')
    def test_missing_install(self):
        with self.assertRaises(FileNotFoundError): ff.launch_plan(self.store,'1'*64)
        self.assertFalse((self.store/'apps'/('1'*64)).exists())
    def test_private_store(self):
        self.store.mkdir(mode=0o777); self.store.chmod(0o777); ff.pack(self.app,self.im)
        with self.assertRaises(ValueError): ff.install(self.im,self.store)
    def test_profile_escape(self):
        m=self.pack_install()
        with self.assertRaises(ValueError): ff.launch_plan(self.store,m['id'],profile='../escape')

if __name__=='__main__': unittest.main(verbosity=2)
