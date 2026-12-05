import contextlib, pathlib, plistlib, struct, subprocess, sys, tempfile, unittest
from unittest import mock
ROOT=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT))
import fmg, fmg_browser as b

def fixture(root,bundle_id='com.google.Chrome',name='Google Chrome'):
    app=root/(name+'.app');mac=app/'Contents'/'MacOS';mac.mkdir(parents=True)
    with (app/'Contents'/'Info.plist').open('wb') as out: plistlib.dump({'CFBundleIdentifier':bundle_id,'CFBundleExecutable':name,'CFBundleShortVersionString':'test-only'},out)
    exe=mac/name;exe.write_bytes(struct.pack('<IIIIIIII',0xfeedfacf,b.X86_64,3,2,0,0,0,0));exe.chmod(0o755)
    fw=app/'Contents'/'Frameworks'/(name+' Framework.framework');v=fw/'Versions'/'A';v.mkdir(parents=True)
    (v/(name+' Framework')).write_bytes(b'fixture framework data');(fw/'Versions'/'Current').symlink_to('A');(fw/(name+' Framework')).symlink_to('Versions/Current/'+name+' Framework')
    return app

class Chrome(unittest.TestCase):
    def setUp(self):self.t=tempfile.TemporaryDirectory();self.root=pathlib.Path(self.t.name);self.store=self.root/'store';self.app=fixture(self.root);self.image=self.root/'Chrome.fmg'
    def tearDown(self):self.t.cleanup()
    def install(self):
        m=b.pack(self.app,self.image,browser='chrome');return b.install(self.image,self.store,m['sha256'],browser='chrome')
    def test_native_name_and_framework(self):
        m=self.install();p=b.launch_plan(self.store,m['id'],browser='chrome');self.assertEqual(pathlib.Path(p['argv'][0]).name,'Google Chrome');self.assertTrue(pathlib.Path(p['argv'][0]).is_file());f=pathlib.Path(p['argv'][0]).parents[1]/'Frameworks'/'Google Chrome Framework.framework'/'Google Chrome Framework';self.assertEqual(f.read_bytes(),b'fixture framework data')
    def test_sandbox_not_disabled(self):
        m=self.install();p=b.launch_plan(self.store,m['id'],low_memory=True,browser='chrome');self.assertEqual(p['argv'][1],'--user-data-dir='+p['profile']);self.assertEqual(p['argv'][2],'--disk-cache-size=134217728');self.assertFalse(any('sandbox' in a or 'site-per-process' in a or 'disable-gpu' in a for a in p['argv']))
    def test_known_cache_no_copy(self):
        m=self.install();
        with mock.patch.object(b.tempfile,'mkstemp',side_effect=AssertionError('cache copied image')): self.assertTrue(b.install(self.image,self.store,m['id'],browser='chrome')['cached'])
    def test_cache_bad_hash(self):
        m=self.install();self.image.write_bytes(b'changed');
        with self.assertRaises(ValueError):b.install(self.image,self.store,m['id'],browser='chrome')
    def test_audit(self):
        m=self.install();self.assertTrue(b.audit(self.image,self.store,m['id'],browser='chrome')['verified']);(pathlib.Path(m['executable']).parents[1]/'unexpected').write_text('x')
        with self.assertRaises(ValueError):b.audit(self.image,self.store,m['id'],browser='chrome')
    def test_audit_detects_modified_same_length(self):
        m=self.install();p=pathlib.Path(m['executable']);data=bytearray(p.read_bytes());data[-1]=1;p.write_bytes(data)
        with self.assertRaises(ValueError):b.audit(self.image,self.store,m['id'],browser='chrome')
    def test_wrong_browser(self):
        with self.assertRaises(ValueError):b.pack(self.app,self.image,browser='firefox')
    def test_arm_only(self):
        p=self.app/'Contents'/'MacOS'/'Google Chrome';p.write_bytes(struct.pack('<IIIIIIII',0xfeedfacf,0x0100000c,3,2,0,0,0,0))
        with self.assertRaises(ValueError):b.pack(self.app,self.image,browser='chrome')
    def test_chromium_brand(self):
        app=fixture(self.root,'org.chromium.Chromium','Chromium');m=b.pack(app,self.image,browser='chrome');self.assertEqual(b.install(self.image,self.store,m['sha256'],browser='chrome')['bundle_id'],'org.chromium.Chromium')
    def test_profile_isolation(self):
        m=self.install();p=b.launch_plan(self.store,m['id'],browser='chrome');q=b.launch_plan(self.store,m['id'],low_memory=True,browser='chrome');self.assertNotEqual(p['profile'],q['profile'])
    def test_cli(self):
        r=subprocess.run([sys.executable,str(ROOT/'pd-chrome'),'pack',str(self.app),str(self.image)],capture_output=True,text=True,check=True);import json;self.assertEqual(json.loads(r.stdout)['bundle_id'],'com.google.Chrome')
    def test_empty_file_and_stream(self):
        (self.app/'empty').touch();m=self.install();self.assertTrue(b.audit(self.image,self.store,m['id'],browser='chrome')['verified'])

if __name__=='__main__':unittest.main(verbosity=2)
