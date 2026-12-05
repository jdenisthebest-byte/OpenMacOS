import pathlib,sys
src,out=map(pathlib.Path,sys.argv[1:])
out.mkdir(parents=True,exist_ok=True)
s=(src/'Data.swift').read_text()
# Replaced local file IO: Cocoa-backed on this host, using the actual NSData
# option types. Preserve the upstream in-memory storage implementation.
start=s.index('    /// Initialize a `Data` with the contents of a `URL`.')
end=s.index('    // -----------------------------------\n    // MARK: - Properties and Functions',start)
s=s[:start]+s[end:]
start=s.index('    /// Write the contents of the `Data` to a location.')
end=s.index('    // MARK: -', start)
s=s[:start]+s[end:]
start=s.index('    #if !FOUNDATION_FRAMEWORK\n    @_spi(SwiftCorelibsFoundation)')
end=s.index('#endif',start)+len('#endif')
s=s[:start]+s[end:]
s=s.replace("internal import _FoundationCShims","public import _FoundationCShims")
s=s.replace("munmap(mem, length)","pd_unmap(mem, length)")
(out/'Data.swift').write_text(s)
for name in ('ContiguousBytes','DataProtocol','Collections+DataProtocol','Pointers+DataProtocol'):
    text=(src/(name+'.swift')).read_text()
    if name=='DataProtocol':
        text="public import _FoundationCShims\n"+text
        text=text.replace("_ = memcpy(ptr.baseAddress!, fullBuffer.baseAddress!.advanced(by: adv), delta)","pd_copy_bytes(ptr.baseAddress!, fullBuffer.baseAddress!.advanced(by: adv), delta)")
    (out/(name+'.swift')).write_text(text)
