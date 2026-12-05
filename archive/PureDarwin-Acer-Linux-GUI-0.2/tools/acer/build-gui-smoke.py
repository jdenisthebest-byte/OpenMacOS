#!/usr/bin/env python3
"""Build a local GUI smoke-test DEB from trusted x86-64 Linux host binaries.
Run on Linux, not Darwin. Does not download or execute any imported package.
The result contains local distro libraries: for private compatibility testing,
not redistribution. Use the same host/distro for all dependencies.
"""
import argparse
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import tempfile

SOURCES={
'gtk3': '''#include <gtk/gtk.h>
static gboolean done(gpointer data){gtk_main_quit();return G_SOURCE_REMOVE;}
int main(int argc,char**argv){gtk_init(&argc,&argv);GtkWidget*w=gtk_window_new(GTK_WINDOW_TOPLEVEL);gtk_window_set_title(GTK_WINDOW(w),"PureDarwin Linux GTK3 test");gtk_window_set_default_size(GTK_WINDOW(w),400,220);gtk_container_add(GTK_CONTAINER(w),gtk_label_new("Linux GTK3 on the local display"));g_signal_connect(w,"destroy",G_CALLBACK(gtk_main_quit),NULL);gtk_widget_show_all(w);g_timeout_add_seconds(30,done,NULL);gtk_main();return 0;}
''',
'wayland': '''#include <stdio.h>
#include <wayland-client.h>
int main(void){struct wl_display*d=wl_display_connect(NULL);if(!d)return 2;int r=wl_display_roundtrip(d);wl_display_disconnect(d);if(r<0)return 3;puts("Wayland roundtrip OK");return 0;}
'''}

def copy(src,dst):
    dst.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(src,dst);dst.chmod(0o755)

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('app',choices=('xmessage','gtk3','wayland'));p.add_argument('output',type=Path);a=p.parse_args()
    if platform.system()!='Linux' or platform.machine()!='x86_64':p.error('requires an x86-64 Linux build host')
    out=a.output.absolute()
    if out.suffix!='.deb' or os.path.lexists(out):p.error('choose a new .deb output')
    with tempfile.TemporaryDirectory(prefix='pd-gui-') as td:
        work=Path(td);root=work/'package';meta=root/'DEBIAN';meta.mkdir(parents=True)
        name='pd-gui-'+a.app
        if a.app=='xmessage':
            binary=Path('/usr/bin/xmessage').resolve(strict=True)
            if binary.stat().st_uid!=0 or binary.stat().st_mode&0o022:p.error('untrusted system xmessage')
        else:
            source=work/'probe.c';source.write_text(SOURCES[a.app]);binary=work/'probe'
            flags=subprocess.check_output(['pkg-config','--cflags','--libs','gtk+-3.0' if a.app=='gtk3' else 'wayland-client'],text=True).split()
            subprocess.run(['cc',str(source),'-o',str(binary),*flags],check=True)
        copy(binary,root/'usr/bin'/name)
        # ldd is appropriate ONLY for these trusted distro or locally built binaries.
        for line in subprocess.check_output(['ldd',str(binary)],text=True).splitlines():
            if 'not found' in line:raise RuntimeError(line)
            m=re.match(r'\s*([A-Za-z0-9_.+-]+)\s+=>\s+(/\S+)\s+\(',line)
            if m:soname,src=m.groups();copy(src,root/'usr/lib'/soname);continue
            m=re.match(r'\s*(/\S+)\s+\(',line)
            if m:
                src=Path(m.group(1));copy(src,root/src.relative_to('/'))
        font=Path('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf')
        if font.is_file():copy(font,root/'usr/share/fonts/DejaVuSans.ttf');(root/'usr/share/fonts/DejaVuSans.ttf').chmod(0o644)
        (meta/'control').write_text(f'Package: {name}\nVersion: 0.2\nSection: utils\nPriority: optional\nArchitecture: amd64\nMaintainer: Local test builder <local@example.invalid>\nDescription: Private PureDarwin Linux GUI smoke test\n')
        subprocess.run(['dpkg-deb','--root-owner-group','--build',str(root),str(out)],check=True)
    print('Install this local test package into a fresh pd-linux profile. Do not redistribute it.')

if __name__=='__main__':main()
