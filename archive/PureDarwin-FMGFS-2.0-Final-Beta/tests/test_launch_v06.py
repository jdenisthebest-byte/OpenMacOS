import json, os, pathlib, struct, subprocess, sys, tempfile, unittest
ROOT=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT))
import fmg, fmg_browser as b, fmg_chromium as c
from fmg_launch import checked_url, cache_settings, warm_files
from test_chrome import fixture

class FastLaunch(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.root=pathlib.Path(self.tmp.name)
        self.store=self.root/'store';self.key='a'*64
        self.rt=self.store/'apps'/self.key/'runtime';self.rt.mkdir(parents=True)
        for path in (self.store,self.store/'apps',self.store/'apps'/self.key):path.chmod(0o700)
        exe=self.rt/'chromium';h=bytearray(64);h[:7]=b'\x7fELF\x02\x01\x01';struct.pack_into('<H',h,18,62);exe.write_bytes(h);exe.chmod(0o755)
        for n in ('resources.pak','icudtl.dat','chrome_crashpad_handler'):(self.rt/n).write_bytes(b'x'*100)
        (self.rt/'locales').mkdir()
    def tearDown(self):self.tmp.cleanup()
    def test_url(self):
        url='https://example.org/?q=one%20two&n=3';args=c.plan(self.store,self.key,url=url);self.assertEqual(args[-1],url);self.assertNotIn('--no-sandbox',args)
    def test_reject_dangerous_urls(self):
        for x in ('--no-sandbox','file:///etc/passwd','javascript:alert(1)','data:text/html,test','https://user:pw@example.org','https://example.org/\n','https://'):
            with self.subTest(x=x),self.assertRaises(ValueError):checked_url(x)
    def test_cache_profiles(self):
        basic=c.plan(self.store,self.key);fast=c.plan(self.store,self.key,cache_mib=512);low=c.plan(self.store,self.key,low_memory=True)
        self.assertEqual(len({x[1] for x in (basic,fast,low)}),3);self.assertIn('--disk-cache-size=536870912',fast);self.assertIn('--disk-cache-size=134217728',low)
    def test_cache_limits(self):
        for size in (0,63,1025,True):
            with self.assertRaises(ValueError):cache_settings(None,False,size)
        with self.assertRaises(ValueError):cache_settings(None,True,512)
    def test_invalid_profile(self):
        with self.assertRaises(ValueError):c.plan(self.store,self.key,profile='')
    def test_warm_budget(self):
        p=self.root/'large';p.write_bytes(b'a'*2*1024**2);q=self.root/'symlink';q.symlink_to(p);r=warm_files([q,p,p],1);self.assertEqual(r['bytes_read'],1024**2);self.assertEqual(r['files_read'],1)
    def test_warm_reject_limits(self):
        for n in (0,65):
            with self.assertRaises(ValueError):warm_files([],n)
    def test_cli_run_does_not_load_archive_engine(self):
        script='import sys;import fmg_chromium as c;sys.argv='+repr(['pd-chromium','--store',str(self.store),'run',self.key,'--dry-run'])+';c.main();assert "fmg" not in sys.modules and "fmg_v1" not in sys.modules'
        r=subprocess.run([sys.executable,'-c',script],cwd=ROOT,capture_output=True,text=True);self.assertEqual(r.returncode,0,r.stderr)
    def test_native_adapters(self):
        for name,browser,bundle_id in [('Firefox','firefox','org.mozilla.firefox'),('Google Chrome','chrome','com.google.Chrome')]:
            app=fixture(self.root,bundle_id,name);im=self.root/(browser+'.fmg');m=b.pack(app,im,browser=browser);store=self.root/browser;m=b.install(im,store,m['sha256'],browser=browser)
            p=b.launch_plan(store,m['id'],browser=browser,cache_mib=512,url='https://example.org',reuse=True);self.assertEqual(p['argv'][-1],'https://example.org');self.assertEqual(p['cache_limit_kib'],524288);self.assertNotIn('-no-remote',p['argv']);self.assertNotIn('--no-sandbox',p['argv'])
            if browser=='firefox':
                self.assertIn('524288',(pathlib.Path(p['profile'])/'user.js').read_text());self.assertEqual(p['argv'][-2],'-new-tab')
                with self.assertRaises(ValueError):b.launch_plan(store,m['id'],profile='cache-512',cache_mib=256,browser=browser)
    def test_native_cli_lazy(self):
        app=fixture(self.root);im=self.root/'chrome.fmg';m=b.pack(app,im,browser='chrome');store=self.root/'native';m=b.install(im,store,m['sha256'],browser='chrome')
        script='import sys;import fmg_browser as b;sys.argv='+repr(['pd-chrome','--store',str(store),'run',m['id'],'--dry-run'])+';b.main("chrome");assert "fmg" not in sys.modules and "fmg_v1" not in sys.modules'
        r=subprocess.run([sys.executable,'-c',script],cwd=ROOT,capture_output=True,text=True);self.assertEqual(r.returncode,0,r.stderr)

if __name__=='__main__':unittest.main()
