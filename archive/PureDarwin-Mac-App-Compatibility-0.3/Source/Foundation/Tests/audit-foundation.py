#!/usr/bin/env python3
"""Compare direct chained Foundation imports against the lab providers (names only)."""
import argparse, pathlib, re, subprocess
p=argparse.ArgumentParser()
p.add_argument('objdump')
p.add_argument('app')
p.add_argument('providers',nargs='+')
a=p.parse_args()
def run(*args): return subprocess.check_output([a.objdump,'--macho','--arch=x86_64',*args],text=True)
seen=set()
for f in a.providers:
    seen.update(re.findall(r'^\s*0x[0-9a-fA-F]+\s+(\S+)',run('--exports-trie',f),re.M))
rows=re.findall(r'lib_ordinal\s*=\s*\d+ \(Foundation\)\n\s*weak_import\s*=\s*([01])\n\s*name_offset\s*=\s*\d+ \(([^\n]+)\)',
                run('--chained-fixups',a.app))
if not rows: raise SystemExit('No direct Foundation chained imports; check the Mach-O.')
missing=[(strength,name) for strength,name in rows if name not in seen]
print(f'Foundation unique chained rows={len(rows)} missing_strong={sum(w=="0" for w,_ in missing)} missing_weak={sum(w=="1" for w,_ in missing)}')
for strength,name in missing:
    print(('weak' if strength=='1' else 'strong')+'\t'+name)
