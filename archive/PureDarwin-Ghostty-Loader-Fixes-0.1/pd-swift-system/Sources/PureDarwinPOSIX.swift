// PureDarwin glue for the Swift System 1.6.4 FilePath source subset.
import CFilePathPOSIX

@available(System 0.0.1, *)
public enum CInterop {
    public typealias Char = CChar
    public typealias PlatformChar = CChar
    public typealias PlatformUnicodeEncoding = UTF8
}
func system_platform_strlen(_ s: UnsafePointer<CChar>) -> Int {
    Int(strlen(s))
}
extension String {
    func _withPlatformString<Result>(_ body: (UnsafePointer<CChar>) throws -> Result) rethrows -> Result {
        try withCString(body)
    }
}

extension String {
    init(_errorCorrectingPlatformString p: UnsafePointer<CChar>) {
        self = String(cString: p)
    }
    init?(_platformString p: UnsafePointer<CChar>) {
        guard let checked = String(validatingCString: p) else { return nil }
        self = checked
    }
}

var forceWindowsPaths: Bool? { nil } // Disabled by design in a non-mocking POSIX build.

func _dropCommonPrefix<C: Collection>(_ first: C, _ second: C) -> (C.SubSequence, C.SubSequence)
where C.Element: Equatable {
    var lhs = first[...]
    var rhs = second[...]
    while let a = lhs.first, let b = rhs.first, a == b {
        lhs = lhs.dropFirst()
        rhs = rhs.dropFirst()
    }
    return (lhs, rhs)
}
extension MutableCollection where Element: Equatable {
    mutating func _replaceAll(_ item: Element, with replacement: Element) {
        for i in indices where self[i] == item { self[i] = replacement }
    }
}
