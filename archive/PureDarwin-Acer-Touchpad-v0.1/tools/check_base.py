#!/usr/bin/env python3
"""Refuse to apply to unknown revisions of files we modify."""
import subprocess,sys,pathlib
base=pathlib.Path(sys.argv[1]); prefix='src/Kernel/Extensions/'
files={
 'PDACPIPlatform/PDACPII2C.cpp':'d888ef231fa882db6022a685e2085006151cfac3',
 'PDDesignWareI2C/PDDesignWareI2C.cpp':'ddc9a239045bb45d5182671c4052b2d17ebcf259',
 'PDI2CHID/PDI2CHIDDevice.cpp':'0fac8f9a4fe77a60f1ed6c65233778f0a4bd88bc',
 'IOHIDFamily/IOHIDFamily/IOHIDEventDriver.h':'b4e233adbcfefe6c2d3494867164a24f09780e19',
 'IOHIDFamily/IOHIDFamily/IOHIDEventDriver.cpp':'c448225faf5206f54570d1d9a3eecc2e390b9c34',
}
bad=[]
for path,expected in files.items():
    f=base/prefix/path
    actual=subprocess.check_output(['git','hash-object',str(f)],text=True).strip() if f.is_file() else 'missing'
    if actual!=expected: bad.append(f'{path}: {actual} (expected {expected})')
if bad: sys.exit('Base file mismatch; manually rebase, do not force:\n'+'\n'.join(bad))
print('All five modified upstream file hashes match reviewed sources.')
