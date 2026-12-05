public import PDCharacterSetBridge

// The pinned Foundation provider stores exactly one NSCharacterSet reference.
// Only the added member symbols are exported by this companion library.
public struct CharacterSet {
    private var object: NSCharacterSet

    private init(_ object: NSCharacterSet) { self.object = object }
    public init(charactersIn string: __shared String) {
        object = Array(string.utf8).withUnsafeBufferPointer { pd_charset_from_utf8($0.baseAddress, $0.count) }
    }
    public static var urlQueryAllowed: Self { .init(pd_charset_builtin(0)) }
    public static var urlPathAllowed: Self { .init(pd_charset_builtin(1)) }
    public static var urlHostAllowed: Self { .init(pd_charset_builtin(2)) }
    public static var controlCharacters: Self { .init(pd_charset_builtin(3)) }
    public static var illegalCharacters: Self { .init(pd_charset_builtin(4)) }

    public func union(_ other: CharacterSet) -> CharacterSet {
        CharacterSet(pd_charset_union(object, other.object))
    }
    public mutating func remove(charactersIn string: String) {
        object = Array(string.utf8).withUnsafeBufferPointer { pd_charset_remove(object, $0.baseAddress, $0.count) }
    }
    public mutating func remove(_ member: Unicode.Scalar) -> Unicode.Scalar? {
        guard contains(member) else { return nil }
        remove(charactersIn: String(member))
        return member
    }
    fileprivate func contains(_ value: Unicode.Scalar) -> Bool { pd_charset_scalar(object, value.value) != 0 }
}

public extension StringProtocol {
    func addingPercentEncoding(withAllowedCharacters allowedCharacters: CharacterSet) -> String? {
        let hex = Array("0123456789ABCDEF".utf8)
        var result: [UInt8] = []
        for scalar in unicodeScalars {
            let bytes = String(scalar).utf8
            if scalar.isASCII && allowedCharacters.contains(scalar) {
                result.append(contentsOf: bytes)
            } else {
                for byte in bytes {
                    result.append(37)
                    result.append(hex[Int(byte >> 4)])
                    result.append(hex[Int(byte & 15)])
                }
            }
        }
        return String(decoding: result, as: UTF8.self)
    }
}
