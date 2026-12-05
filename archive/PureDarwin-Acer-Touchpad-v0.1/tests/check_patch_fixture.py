"""Smoke-test patch mechanics against a synthetic hunk-context fixture, NOT the full upstream source."""
from pathlib import Path
import re, subprocess, tempfile
kit=Path(__file__).resolve().parents[1]
patches=sorted((kit/'patches').glob('*.patch'))
# Recover old lines using their line offsets. Patch 2 touches one additional PDI2CHID region
# after patch 1; map those offsets back through patch 1 insertions/deletions.
original={}; prior={}; new_paths=set()
for patch in patches:
    p=None; new=False; pos=0; changes={}; in_hunk=False; old_start=old_len=0; new_len=0
    for line in patch.read_text().splitlines():
        if line.startswith('diff --git '):
            p=line.split(' b/',1)[1]; new=False; in_hunk=False; continue
        if line.startswith('new file mode '): new=True; new_paths.add(p); continue
        if line.startswith('@@ '):
            m=re.match(r'@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@',line); assert m,line
            old_start=int(m[1]); old_len=int(m[2] or 1); new_len=int(m[4] or 1); pos=old_start; in_hunk=True
            changes.setdefault(p,[]).append((old_start,old_len,new_len)); continue
        if not in_hunk or not line or line[0] not in ' +-': continue
        if line[0] in ' -' and not new:
            offset=pos
            for start,nold,nnew in reversed(prior.get(p,[])):
                # Prior hunk positions refer to old baseline. For this kit only the PDI2CHID
                # second patch hunk is between nonoverlapping prior hunks.
                if offset >= start+nnew: offset -= nnew-nold
                elif start <= offset < start+nnew: raise AssertionError('overlap requires full fixture')
            v=original.setdefault(p,{}); text=line[1:]; assert offset not in v or v[offset]==text,(p,offset,v.get(offset),text)
            v[offset]=text; pos+=1
    for p,c in changes.items(): prior.setdefault(p,[]).extend(c)
with tempfile.TemporaryDirectory() as td:
    root=Path(td)
    for p,lines in original.items():
        dest=root/p;dest.parent.mkdir(parents=True,exist_ok=True)
        dest.write_text('\n'.join(lines.get(i,'// fixture filler %d'%i) for i in range(1,max(lines)+11))+'\n')
    def git(*args): subprocess.run(['git','-C',td,*args],check=True,stdout=subprocess.PIPE,stderr=subprocess.PIPE)
    git('init','-q');git('add','.');git('apply','--check',str(patches[0]));git('apply','--index',str(patches[0]));git('apply','--check',str(patches[1]));git('apply','--index',str(patches[1]));git('diff','--cached','--check')
    h=root/'src/Kernel/Extensions/IOHIDFamily/IOHIDFamily/PDTouchpadGestures.h'
    assert h.read_bytes()==(kit/'tools/PDTouchpadGestures.h').read_bytes()
print('PASS both patches apply sequentially to synthetic hunk-context fixture; not an upstream checkout or kernel build')
