#!/usr/bin/env python3
"""Report missing SwiftUI symbols in this Ghostty binary's import table order.
On the verified guest builds this predicts the first SwiftUI loader error.
It is a prioritization hint, not an assertion about launch or ABI.
"""
import importlib.util,json,sys
from pathlib import Path
if len(sys.argv)!=3:
    raise SystemExit("usage: ordered-swiftui-audit.py APP_BINARY SWIFTUI_DYLIB")
base_dir=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location("macho_audit",base_dir.parent/"audit-swiftui.py")
module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
app=module.MachO(sys.argv[1]);provider=module.MachO(sys.argv[2])
libs=[app.string(at+app.unpack('<I',at+8)[0],at+size)[0] for cmd,at,size in app.commands if cmd in module.DYLIB_COMMANDS]
ordinal,=[i for i,x in enumerate(libs,1) if '/SwiftUI.framework/' in x]
cmd,=[at for k,at,_ in app.commands if k==0x80000034]
base,size=app.unpack('<II',cmd+8)
version,_,imports,strings,count,fmt,symfmt=app.unpack('<7I',base)
width={1:4,2:8,3:16}.get(fmt)
if version or symfmt or not width or imports+count*width>size or strings>=size:
    raise SystemExit("unsupported import table")
exports=provider.exports()
ordered={"strong":[], "weak":[]}
for i in range(count):
    off=base+imports+i*width
    if fmt==3:
        value,name=app.unpack('<II',off)
        source=value&65535;weak=value&(1<<16)
    else:
        value,=app.unpack('<I',off)
        source=value&255;weak=value&(1<<8);name=value>>9
    if source!=ordinal:continue
    symbol=app.string(base+strings+name,base+size)[0]
    ordered["weak" if weak else "strong"].append(symbol)
result={}
for k,entries in ordered.items():
    unique=list(dict.fromkeys(entries))
    result[k]={"requested":len(unique),"found":sum(n in exports for n in unique),
               "missing_in_import_order":[n for n in unique if n not in exports]}
print(json.dumps(result,indent=2))
