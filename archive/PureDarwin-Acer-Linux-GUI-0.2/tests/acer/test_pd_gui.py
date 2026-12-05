#!/usr/bin/env python3
"""Linux host GUI tests only; never claim XNU/elftrans execution."""
import ctypes.util
import importlib.machinery
import importlib.util
import json
import os
from pathlib import Path
import re
import select
import shutil
import socket
import subprocess
import sys
import tempfile
import time
import unittest
from contextlib import contextmanager
from test_pd_linux import deb, rpm, TOOL

loader=importlib.machinery.SourceFileLoader('pd_linux',str(TOOL))
spec=importlib.util.spec_from_loader(loader.name,loader)
pd=importlib.util.module_from_spec(spec);loader.exec_module(pd)

def wait_for(fn,seconds=8):
    end=time.monotonic()+seconds
    while time.monotonic()<end:
        if fn():return True
        time.sleep(.05)
    return False

@contextmanager
def xvfb():
    if not shutil.which('Xvfb') or not shutil.which('xwininfo'):raise unittest.SkipTest('Xvfb/xwininfo required')
    rd,wr=os.pipe()
    p=subprocess.Popen(['Xvfb','-displayfd',str(wr),'-screen','0','800x600x24','-nolisten','tcp','-ac'],pass_fds=(wr,),stdout=subprocess.DEVNULL,stderr=subprocess.PIPE)
    os.close(wr)
    try:
        if not select.select([rd],[],[],8)[0]:raise RuntimeError('Xvfb startup timed out')
        n=os.read(rd,32).decode().strip()
        if not n.isdigit():raise RuntimeError('no display number')
        yield ':'+n
    finally:
        os.close(rd);p.terminate();p.wait(timeout=5);p.stderr.close()

@contextmanager
def wayland_server(runtime):
    if not ctypes.util.find_library('wayland-server'):raise unittest.SkipTest('libwayland-server required')
    code='''import ctypes as C,ctypes.util,sys
l=C.CDLL(ctypes.util.find_library('wayland-server'))
l.wl_display_create.restype=C.c_void_p
l.wl_display_add_socket.argtypes=[C.c_void_p,C.c_char_p];l.wl_display_add_socket.restype=C.c_int
l.wl_display_run.argtypes=[C.c_void_p]
d=l.wl_display_create()
if not d or l.wl_display_add_socket(d,b'wayland-test'):sys.exit(1)
l.wl_display_run(d)
'''
    p=subprocess.Popen([sys.executable,'-c',code],env=dict(os.environ,XDG_RUNTIME_DIR=str(runtime)),stderr=subprocess.PIPE)
    try:
        if not wait_for(lambda:pd.is_socket(runtime/'wayland-test')):raise RuntimeError('Wayland startup failed')
        yield
    finally:p.terminate();p.wait(timeout=5);p.stderr.close()

def payload(binary,name,desktop=False,fonts=False):
    # Only trusted system binaries and test-generated programs, never ldd on user packages.
    entries={f'usr/bin/{name}':(Path(binary).read_bytes(),0o755)}
    for line in subprocess.check_output(['ldd',str(binary)],text=True).splitlines():
        if 'not found' in line:raise RuntimeError(line)
        m=re.match(r'\s*(\S+)\s+=>\s+(/\S+)\s+\(',line)
        if m:
            soname,src=m.groups();entries['usr/lib/'+soname]=(Path(src).read_bytes(),0o755)
        else:
            m=re.match(r'\s*(/\S+)\s+\(',line)
            if m:
                src=m.group(1);entries[src.lstrip('/')]=(Path(src).read_bytes(),0o755)
    if desktop:entries[f'usr/share/applications/{name}.desktop']=(f'[Desktop Entry]\nType=Application\nName=PD GUI Test\nExec={name} %F\n'.encode(),0o644)
    if fonts:
        f=Path('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf')
        if f.is_file():entries['usr/share/fonts/DejaVuSans.ttf']=(f.read_bytes(),0o644)
    return [(p,d,m) for p,(d,m) in entries.items()]

class GUITests(unittest.TestCase):
    def setUp(self):
        t=tempfile.TemporaryDirectory(prefix='pdg-');self.addCleanup(t.cleanup);self.base=Path(t.name);self.store=self.base/'profiles';self.runtime=self.base/'runtime';self.runtime.mkdir(mode=0o700)
    def cmd(self,*args,env=None,ok=True):
        r=subprocess.run([sys.executable,str(TOOL),'--store',str(self.store),*map(str,args)],env=env,capture_output=True,text=True,timeout=60)
        self.assertEqual(r.returncode==0,ok,r.stdout+r.stderr);return r
    def test_missing_display(self):
        with self.assertRaisesRegex(ValueError,'no usable local'):pd.gui_session('wayland',{},str(self.runtime),'missing')
    def test_regular_file_not_socket(self):
        (self.runtime/'wayland-0').touch()
        with self.assertRaises(ValueError):pd.gui_session('wayland',{},str(self.runtime))
    def test_remote_x11(self):
        with self.assertRaises(ValueError):pd.gui_session('x11',{'DISPLAY':'example.org:0'})
    def test_private_wayland(self):
        with socket.socket(socket.AF_UNIX) as s:
            s.bind(str(self.runtime/'wayland-0'))
            self.assertEqual(pd.gui_session('auto',{},str(self.runtime))['backend'],'wayland')
            self.runtime.chmod(0o755)
            with self.assertRaises(ValueError):pd.gui_session('wayland',{},str(self.runtime))
    def test_environment(self):
        profile=self.base/'profile';profile.mkdir();root=profile/'root';root.mkdir();(root/'usr/share/fonts').mkdir(parents=True)
        delta,warnings=pd.gui_env(root,profile,{'backend':'wayland','env':{'WAYLAND_DISPLAY':'wayland-0','XDG_RUNTIME_DIR':str(self.runtime)}},{})
        env=pd.launch_env(root,profile,{'LD_LIBRARY_PATH':'/native','DYLD_INSERT_LIBRARIES':'/native','GTK_PATH':'/native','WAYLAND_SOCKET':'9','DISPLAY':':0','DBUS_SESSION_BUS_ADDRESS':'fake'},delta)
        for k in ['LD_LIBRARY_PATH','DYLD_INSERT_LIBRARIES','GTK_PATH','WAYLAND_SOCKET','DISPLAY','DBUS_SESSION_BUS_ADDRESS']:self.assertNotIn(k,env)
        self.assertEqual(env['QT_QPA_PLATFORM'],'wayland');self.assertEqual(env['LIBGL_ALWAYS_SOFTWARE'],'1');self.assertTrue(warnings)
        pd.prepare_gui(root,profile);self.assertIn(str(root/'usr/share/fonts'),(profile/'gui-state/fonts.conf').read_text())
        self.assertEqual((profile/'gui-state').stat().st_mode&0o777,0o700)
    def test_desktop_listing(self):
        p=self.base/'desktop.deb';deb(p,[('usr/share/applications/app.desktop',b'[Desktop Entry]\nType=Application\nName=Test\nExec=app %F\n',0o644),('usr/share/applications/hidden.desktop',b'[Desktop Entry]\nType=Application\nNoDisplay=true\n',0o644)])
        self.cmd('install','app',p);self.assertEqual(json.loads(self.cmd('apps','app').stdout),[{'id':'app','name':'Test','exec':'app %F','terminal':False}])
    def plan_host(self,profile,entry,env,backend,args=()):
        info=json.loads(self.cmd('check','--gui',backend,profile,entry,*args,env=env).stdout)
        root=self.store/profile/'root';pd.prepare_gui(root,root.parent)
        return info,pd.launch_env(root,root.parent,env,info['gui']['environment'])
    def run_gui(self,profile,entry,display,title,args=()):
        info,e=self.plan_host(profile,entry,dict(os.environ,DISPLAY=display),'x11',args)
        self.assertEqual(info['gui']['backend'],'x11')
        # Native Linux ELF loader, not elftrans.
        child=subprocess.Popen(info['command'][1:],env=e,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
        try:
            self.assertTrue(wait_for(lambda:title in subprocess.check_output(['xwininfo','-root','-tree','-display',display],text=True),7),'window did not map')
            out,err=child.communicate(timeout=12);self.assertEqual(child.returncode,0,out+err)
        finally:
            if child.poll() is None:child.kill();child.communicate()
    def test_real_xmessage_deb_and_rpm(self):
        exe=shutil.which('xmessage')
        if not exe:self.skipTest('xmessage required')
        entries=payload(exe,'xmessage',desktop=True);a=self.base/'x.deb';b=self.base/'x.rpm';deb(a,entries);rpm(b,entries)
        self.cmd('install','debian',a);self.cmd('install','rpm',b)
        with xvfb() as display:
            for profile in ('debian','rpm'):self.run_gui(profile,'/usr/bin/xmessage',display,'PD Package '+profile,('-title','PD Package '+profile,'-timeout','3','GUI test'))
    def test_gtk3_window(self):
        if not ctypes.util.find_library('gtk-3') or not shutil.which('gcc'):self.skipTest('GTK3/gcc required')
        src=self.base/'gtk.c';src.write_text('''#include <stddef.h>
extern void gtk_init(int*,char***);extern void*gtk_window_new(int);extern void gtk_window_set_title(void*,const char*);extern void gtk_window_set_default_size(void*,int,int);extern void*gtk_label_new(const char*);extern void gtk_container_add(void*,void*);extern void gtk_widget_show_all(void*);extern void gtk_main(void);extern void gtk_main_quit(void);extern unsigned g_timeout_add(unsigned,int(*)(void*),void*);
static int quit(void*p){gtk_main_quit();return 0;}
int main(int argc,char**argv){gtk_init(&argc,&argv);void*w=gtk_window_new(0);gtk_window_set_title(w,"PD GTK3 Smoke");gtk_window_set_default_size(w,320,180);gtk_container_add(w,gtk_label_new("GTK3 package"));gtk_widget_show_all(w);g_timeout_add(3500,quit,NULL);gtk_main();return 0;}
''')
        exe=self.base/'gtk';subprocess.run(['gcc',str(src),'-o',str(exe),'-l:libgtk-3.so.0','-l:libglib-2.0.so.0'],check=True)
        p=self.base/'gtk.deb';deb(p,payload(exe,'gtk',fonts=True));self.cmd('install','gtk',p)
        with xvfb() as d:self.run_gui('gtk','/usr/bin/gtk',d,'PD GTK3 Smoke')
    def test_wayland_roundtrip(self):
        if not ctypes.util.find_library('wayland-client') or not shutil.which('gcc'):self.skipTest('Wayland client/gcc required')
        src=self.base/'wl.c';src.write_text('''#include <stdio.h>
struct wl_display;extern struct wl_display*wl_display_connect(const char*);extern int wl_display_roundtrip(struct wl_display*);extern void wl_display_disconnect(struct wl_display*);
int main(void){struct wl_display*d=wl_display_connect(0);if(!d)return 2;int r=wl_display_roundtrip(d);wl_display_disconnect(d);if(r<0)return 3;puts("Wayland roundtrip OK");return 0;}
''');exe=self.base/'wl';subprocess.run(['gcc',str(src),'-o',str(exe),'-l:libwayland-client.so.0'],check=True)
        p=self.base/'wl.deb';deb(p,payload(exe,'wl'));self.cmd('install','wl',p)
        with wayland_server(self.runtime):
            info,e=self.plan_host('wl','/usr/bin/wl',dict(os.environ,XDG_RUNTIME_DIR=str(self.runtime),WAYLAND_DISPLAY='wayland-test'),'auto');self.assertEqual(info['gui']['backend'],'wayland')
            r=subprocess.run(info['command'][1:],env=e,capture_output=True,text=True,timeout=10);self.assertEqual(r.returncode,0,r.stderr);self.assertIn('Wayland roundtrip OK',r.stdout)
if __name__=='__main__':unittest.main(verbosity=2)
