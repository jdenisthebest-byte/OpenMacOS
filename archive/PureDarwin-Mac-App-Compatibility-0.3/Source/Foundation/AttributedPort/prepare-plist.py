from pathlib import Path
import re
import sys

root, out = (Path(x) for x in sys.argv[1:])
out.mkdir(parents=True, exist_ok=True)
keep = {
    'BPlistDecodingFormat.swift', 'BPlistEncodingFormat.swift', 'BPlistScanner.swift',
    'PlistDecoder.swift', 'PlistDecoderGeneric.swift', 'PlistEncoder.swift', 'PlistEncoderGeneric.swift',
}
for old in out.glob('*.swift'):
    if old.name not in keep:
        old.unlink()
for path in (root / 'PropertyList').glob('*.swift'):
    if path.name not in keep:
        continue
    s = path.read_text()
    s = s.replace('internal import OrderedCollections', 'internal import _FoundationCollections')
    s = s.replace('internal import _FoundationCShims', 'public import _FoundationCShims')
    if path.name == 'PlistDecoder.swift':
        # Keep the complete upstream binary scanner/decoder. Log a real error for unsupported formats.
        lead = s.index('        return try Self.detectFormatAndConvertEncoding')
        binary = s.index('            var decoder: _PlistDecoder<_BPlistDecodingFormat>', lead)
        binary_end = s.index('        }, xml:', binary)
        bounds = s.index('#if FOUNDATION_FRAMEWORK\n    // __PlistDictionaryDecoder', binary_end)
        content = s[binary:binary_end]
        s = s[:lead] + '''        return try data.withBufferView { utf8Buffer in
            guard BPlistScanner.hasBPlistMagic(in: utf8Buffer) else {
                throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Only binary property lists are supported here."))
            }
''' + content + '''        }
    }

''' + s[bounds:]
    if path.name == 'PlistEncoder.swift':
        s = re.sub(r'return try _encodeXML\(value(?:, configuration: configuration)?\)',
                   'throw CocoaError(.propertyListWriteInvalid, userInfo: [NSDebugDescriptionErrorKey:"Only binary property lists are supported here."])',s)
        s,n = re.subn(r'^    (?:fileprivate|internal) func (?:_encodeXML|encodeToTopLevelContainerXML)<[^\n]+\n.*?^    }\n', '', s, flags=re.M|re.S)
        assert n == 4,n
    if path.name == 'PlistDecoderGeneric.swift':
        s = s.replace('PrevalidatedJSONNumberBufferConvertible & BinaryFloatingPoint','BinaryFloatingPoint')
    target = out / path.name
    if not target.exists() or target.read_text() != s:
        target.write_text(s)
