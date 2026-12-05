#!/usr/bin/env python3
"""Host-side tests. No claim of XNU execution; fixtures execute on Linux only."""
import gzip, io, json, os, shutil, stat, struct, subprocess, sys, tarfile, tempfile, unittest
from pathlib import Path

TOOL=Path(__file__).resolve().parents[2]/'tools/acer/pd-linux'


def ar_member(name,data):
    return (f'{name}/'.ljust(16)+'0'.ljust(12)+'0'.ljust(6)+'0'.ljust(6)+'100644'.ljust(8)+str(len(data)).ljust(10)+'`\n').encode()+data+(b'\n' if len(data)%2 else b'')


def deb(path,entries):
    b=io.BytesIO()
    with tarfile.open(fileobj=b,mode='w:gz') as t:
        for name,data,mode in entries:
            i=tarfile.TarInfo(name);i.mode=mode
            if isinstance(data,str): i.type=tarfile.SYMTYPE;i.linkname=data;t.addfile(i)
            else: i.size=len(data);t.addfile(i,io.BytesIO(data))
    path.write_bytes(b'!<arch>\n'+ar_member('debian-binary',b'2.0\n')+ar_member('data.tar.gz',b.getvalue()))


def cpio_entry(name,data,mode,ino):
    n=name.encode()+b'\0'; h=b'070701'+''.join(f'{v:08x}' for v in [ino,mode,0,0,1,0,len(data),0,0,0,0,len(n),0]).encode()
    return h+n+b'\0'*(-len(h+n)%4)+data+b'\0'*(-len(data)%4)


def rpm(path, entries):
    # A minimal unsigned RPM-format fixture with a genuine gzip/newc payload.
    lead=struct.pack('>4sBBHH66sHH16s',b'\xed\xab\xee\xdb',3,0,0,1,b'pd-linux-fixture',1,5,b'')
    header=b'\x8e\xad\xe8\x01'+b'\0'*12
    payload=b''.join(cpio_entry(n,d,stat.S_IFREG|m,j+1) for j,(n,d,m) in enumerate(entries))+cpio_entry('TRAILER!!!',b'',0,0)
    path.write_bytes(lead+header+header+gzip.compress(payload))


class Tests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp=tempfile.TemporaryDirectory(); cls.base=Path(cls.tmp.name); cls.store=cls.base/'store'
        src=cls.base/'hello.S';src.write_text('.global _start\n.text\n_start:\n mov $60,%rax\n xor %rdi,%rdi\n syscall\n')
        subprocess.run(['gcc','-nostdlib','-static','-o',str(cls.base/'hello'),str(src)],check=True)
        cls.data=(cls.base/'hello').read_bytes()
    @classmethod
    def tearDownClass(cls): cls.tmp.cleanup()
    def cmd(self,*args,ok=True):
        r=subprocess.run([sys.executable,str(TOOL),'--store',str(self.store),*map(str,args)],capture_output=True,text=True)
        self.assertEqual(r.returncode==0,ok,r.stdout+r.stderr);return r
    def test_deb(self):
        p=self.base/'hello.deb';deb(p,[('./usr/bin/hello',self.data,0o4755)])
        self.cmd('install','deb',p); root=self.store/'deb/root';exe=root/'usr/bin/hello'
        self.assertEqual(exe.stat().st_mode & 0o7777,0o755)
        self.assertEqual(json.loads(self.cmd('check','deb','/usr/bin/hello','arg').stdout)['command'],['/usr/bin/elftrans','--exec',str(exe),'arg'])
        self.assertEqual(subprocess.run([str(exe)]).returncode,0)
        self.cmd('install','deb',p,ok=False)
    def test_rpm(self):
        p=self.base/'hello.rpm';rpm(p,[('./usr/bin/hello',self.data,0o755)])
        self.cmd('install','rpm',p);exe=self.store/'rpm/root/usr/bin/hello';self.assertEqual(exe.read_bytes(),self.data)
        self.assertEqual(subprocess.run([str(exe)]).returncode,0)
    def test_traversal(self):
        p=self.base/'bad.deb';deb(p,[('../../escape',b'bad',0o755)])
        self.cmd('install','bad',p,ok=False);self.assertFalse((self.store/'bad').exists());self.assertFalse((self.base/'escape').exists())
    def test_link_escape(self):
        p=self.base/'link.deb';deb(p,[('usr/bin/link','../../../outside',0o777)])
        self.cmd('install','link',p,ok=False)
    def test_absolute_link_rewrite(self):
        p=self.base/'safe.deb';deb(p,[('usr/bin/hello',self.data,0o755),('bin/hello','/usr/bin/hello',0o777)])
        self.cmd('install','safe',p);root=self.store/'safe/root';self.assertEqual((root/'bin/hello').resolve(),root/'usr/bin/hello')
    def test_link_write(self):
        p=self.base/'through.deb';deb(p,[('usr','/tmp',0o777),('usr/bad',b'x',0o644)])
        self.cmd('install','through',p,ok=False)
    def test_mixed(self):
        p=self.base/'mix.deb';deb(p,[('hello',self.data,0o755)]);q=self.base/'mix.rpm';rpm(q,[('hello',self.data,0o755)])
        self.cmd('install','mixed',p,q,ok=False)
    def test_collision(self):
        p=self.base/'collision.deb';deb(p,[('hello',self.data,0o755),('hello',b'x',0o755)])
        self.cmd('install','collision',p,ok=False)
    def test_dynamic(self):
        src=self.base/'dynamic.c';src.write_text('int main(void) { return 0; }');exe=self.base/'dynamic';subprocess.run(['gcc','-o',str(exe),str(src)],check=True)
        loader=Path('/lib64/ld-linux-x86-64.so.2');libc=Path('/lib/x86_64-linux-gnu/libc.so.6')
        p=self.base/'dynamic.deb';deb(p,[('usr/bin/dynamic',exe.read_bytes(),0o755),('lib64/ld-linux-x86-64.so.2',loader.read_bytes(),0o755),('lib/x86_64-linux-gnu/libc.so.6',libc.read_bytes(),0o755)])
        self.cmd('install','dynamic',p);result=json.loads(self.cmd('check','dynamic','usr/bin/dynamic').stdout)
        self.assertIsNotNone(result['interpreter']);self.assertEqual(subprocess.run(result['command'][1:]).returncode,0)
    def test_missing_loader(self):
        p=self.base/'missing.deb';deb(p,[('usr/bin/true',Path('/usr/bin/true').read_bytes(),0o755)])
        self.cmd('install','missing',p);self.cmd('check','missing','usr/bin/true',ok=False)
    def test_no_host_run(self):
        p=self.base/'norun.deb';deb(p,[('hello',self.data,0o755)])
        self.cmd('install','norun',p);self.cmd('run','norun','hello',ok=False)

if __name__=='__main__':unittest.main(verbosity=2)
