from pathlib import Path
import sys
root,o=map(Path,sys.argv[1:])
o.mkdir(parents=True,exist_ok=True)
for p in [*(root/'AttributedString').glob('*.swift'),root/'LockedState.swift',root/'CodableWithConfiguration.swift',root/'CodableUtilities.swift',root/'Date.swift',root/'String/StringBlocks.swift',*(root/'JSON'/f for f in ('BufferView.swift','BufferViewIndex.swift','BufferViewIterator.swift'))]:
    text=p.read_text()
    if p.name=='LockedState.swift':
        text='public import _FoundationCShims\n'+text.replace('canImport(os)','false').replace('os(Android) || canImport(Glibc) || canImport(Musl)','os(macOS) || os(Android) || canImport(Glibc) || canImport(Musl)').replace('os(Android) || canImport(Glibc)','os(macOS) || os(Android) || canImport(Glibc)')
    if p.name in ('Date.swift','CodableUtilities.swift'):
        text = 'public import _FoundationCShims\n' + text
    if p.name == 'Date.swift':
        text = text.replace('clock_gettime(CLOCK_REALTIME, &ts)', 'pd_realtime(&ts)').replace('strftime(ptr,', 'pd_strftime(ptr,')
    if p.name == 'Conversion.swift':
        text = text.replace('    @usableFromInline\n    internal init(_characters:', '    public init(_characters:')
    if p.name == 'AttributedStringProtocol.swift':
        text = 'public import _FoundationCShims\n' + text.replace('try? substring._range(of: Substring(stringToFind), options: options)', 'String(substring).range(of: stringToFind, options: options)')
    (o/p.name).write_text(text)
