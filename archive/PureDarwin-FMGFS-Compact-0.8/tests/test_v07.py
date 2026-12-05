import json, os, pathlib, shutil, struct, subprocess, sys, tempfile, unittest
ROOT=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT))
import fmg_chromium as c
from fmg_launch import auto_warm_files, memory_headroom

@unittest.skipUnless(sys.platform=='linux' and shutil.which('cc'),'native Linux C compiler required')
class NativeFast(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.build=tempfile.TemporaryDirectory();cls.exe=pathlib.Path(cls.build.name)/'fast'
        subprocess.run(['cc','-std=c11','-O2','-Wall','-Wextra','-Werror',str(ROOT/'pd-chromium-fast.c'),'-o',str(cls.exe)],check=True)
    @classmethod
    def tearDownClass(cls):cls.build.cleanup()
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.store=pathlib.Path(self.tmp.name)/'store';self.key='a'*64
        self.rt=self.store/'apps'/self.key/'runtime';self.rt.mkdir(parents=True)
        for p in (self.store,self.store/'apps',self.rt.parent):p.chmod(0o700)
        exe=self.rt/'chromium';h=bytearray(64);h[:7]=b'\x7fELF\x02\x01\x01';struct.pack_into('<H',h,18,62);exe.write_bytes(h);exe.chmod(0o755)
        for n in ('resources.pak','icudtl.dat','chrome_crashpad_handler'):(self.rt/n).write_bytes(b'x')
        (self.rt/'locales').mkdir()
    def tearDown(self):self.tmp.cleanup()
    def invoke(self,*args,store=None,dry=True):
        return subprocess.run([str(self.exe),'--store',str(store if store is not None else self.store),'run',self.key,*args,*(['--dry-run'] if dry else [])],text=True,capture_output=True)
    def check_plan(self,flags,**kwargs):
        r=self.invoke(*flags);self.assertEqual(r.returncode,0,r.stderr);self.assertEqual(json.loads(r.stdout)['argv'],c.plan(self.store,self.key,**kwargs))
    def test_default(self):self.check_plan([])
    def test_low_memory(self):self.check_plan(['--low-memory'],low_memory=True)
    def test_cache_url_new_window(self):
        url='https://example.org:443/page?q=%22&b=1#top';self.check_plan(['--cache-mib','512','--url',url,'--new-window'],cache_mib=512,url=url,new_window=True)
    def test_custom_profile(self):self.check_plan(['--profile','my.profile-1','--software'],profile='my.profile-1',software=True)
    def test_reject_dangerous_args(self):
        for args in (['--no-sandbox'],['--url','javascript:alert(1)'],['--url','https://u:p@example.org'],['--url','https://example.org\\evil'],['--url','https://example.org\n'],['--url','https://example.org:99999'],['--profile','../outside'],['--cache-mib','1025'],['--cache-mib','64','--low-memory']):
            with self.subTest(args=args):self.assertNotEqual(self.invoke(*args).returncode,0)
    def test_symlink_store(self):
        alias=self.store.parent/'alias';alias.symlink_to(self.store,target_is_directory=True)
        self.assertNotEqual(self.invoke(store=alias).returncode,0);self.assertNotEqual(self.invoke(store=str(alias)+'/').returncode,0)
    def test_external_resource(self):
        p=self.rt/'resources.pak';p.unlink();p.symlink_to('/etc/passwd');self.assertNotEqual(self.invoke().returncode,0)
    def test_profile_symlink(self):
        (self.store/'profiles').mkdir(mode=0o700);(self.store/'profiles'/'default').symlink_to(self.store.parent,target_is_directory=True);self.assertNotEqual(self.invoke().returncode,0)
    def test_bad_arch(self):
        p=self.rt/'chromium';h=bytearray(p.read_bytes());h[18]=183;p.write_bytes(h);self.assertNotEqual(self.invoke().returncode,0)
    def test_private_dirs(self):self.store.chmod(0o755);self.assertNotEqual(self.invoke().returncode,0)
    @unittest.skipUnless(os.getuid()==0,'root guard test')
    def test_refuses_root(self):self.assertIn('unprivileged',self.invoke(dry=False).stderr)

class MemoryWarm(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.p=pathlib.Path(self.tmp.name);self.proc=self.p/'proc';self.cg=self.p/'cgroup';self.leaf=self.cg/'test';self.leaf.mkdir(parents=True);(self.proc/'self').mkdir(parents=True);(self.proc/'pressure').mkdir()
        (self.proc/'meminfo').write_text('MemAvailable: 8388608 kB\n');(self.proc/'self'/'cgroup').write_text('0::/test\n');(self.leaf/'memory.max').write_text('max');(self.cg/'memory.max').write_text(str(2*1024**3));(self.cg/'memory.current').write_text(str(1024**3));self.data=self.p/'asset';self.data.write_bytes(b'x'*2*1024**2)
    def tearDown(self):self.tmp.cleanup()
    def warm(self):return auto_warm_files([self.data],64,proc=self.proc,cgroup=self.cg)
    def test_parent_limit(self):self.assertEqual(memory_headroom(self.proc,self.cg),(1024**3,'ok'));r=self.warm();self.assertEqual(r['budget_mib'],16);self.assertEqual(r['bytes_read'],2*1024**2)
    def test_low_headroom(self):
        (self.cg/'memory.current').write_text(str(2*1024**3-256*1024**2));r=self.warm();self.assertEqual(r['bytes_read'],0);self.assertIsNotNone(r['skipped'])
    def test_psi(self):
        (self.leaf/'memory.pressure').write_text('some avg10=5.00 avg60=0.00 avg300=0.00 total=0\n');self.assertEqual(self.warm()['skipped'],'memory pressure')
    def test_unknown(self):
        (self.proc/'meminfo').unlink();self.assertEqual(self.warm()['bytes_read'],0)
    def test_leaf_limit(self):
        (self.leaf/'memory.max').write_text(str(768*1024**2));(self.leaf/'memory.current').write_text(str(128*1024**2));self.assertEqual(self.warm()['budget_mib'],8)
    def test_invalid_budget(self):
        with self.assertRaises(ValueError):auto_warm_files([],65,proc=self.proc,cgroup=self.cg)
if __name__=='__main__':unittest.main()
