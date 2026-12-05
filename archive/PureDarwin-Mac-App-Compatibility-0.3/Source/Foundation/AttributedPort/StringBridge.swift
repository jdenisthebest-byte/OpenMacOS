public import _FoundationCShims

extension String {
    public struct Encoding: RawRepresentable, Hashable, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static var ascii: Self { .init(rawValue:1) }
        public static var utf8: Self { .init(rawValue:4) }
        public static var isoLatin1: Self { .init(rawValue:5) }
        public static var utf16: Self { .init(rawValue:10) }
    }
    public init?(data: __shared Data, encoding: Encoding) {
        guard let value = pd_string_decode_data(data._bridgeToObjectiveC(),encoding.rawValue) else {return nil}
        self = pdSwiftString(value)
    }
    public init?(cString: UnsafePointer<CChar>, encoding: Encoding) {
        guard let value = pd_string_decode_cstring(cString,encoding.rawValue) else {return nil}
        self = pdSwiftString(value)
    }
    public init(format: __shared String, _ arguments: CVarArg...) {
        let object = pdObjCString(format)
        self = pdSwiftString(withVaList(arguments) { pd_string_vformat(object,$0) })
    }
}

internal func pdObjCString<T: StringProtocol>(_ text: T) -> NSString {
    let units = Array(text.utf16)
    return units.withUnsafeBufferPointer { pd_string_from_utf16($0.baseAddress,UInt($0.count)) }
}
internal func pdSwiftString(_ text: NSString) -> String {
    let count=Int(pd_string_length(text))
    if count == 0 { return "" }
    var units=[UInt16](repeating:0,count:count)
    units.withUnsafeMutableBufferPointer { pd_string_get_utf16(text,$0.baseAddress!) }
    return String(decoding:units,as:UTF16.self)
}
extension StringProtocol {
    public var capitalized: String { pdSwiftString(pd_string_capitalized(pdObjCString(self))) }
    public func lengthOfBytes(using encoding: String.Encoding) -> Int {
        Int(pd_string_byte_count(pdObjCString(self),encoding.rawValue))
    }
    public func replacingOccurrences<T: StringProtocol,U: StringProtocol>(of target:T, with replacement:U,
        options: NSStringCompareOptions = [], range: Range<String.Index>? = nil) -> String {
        let r=range ?? startIndex..<endIndex
        let lower=utf16.distance(from:startIndex,to:r.lowerBound)
        let len=utf16.distance(from:r.lowerBound,to:r.upperBound)
        guard lower>=0,len>=0,lower<=utf16.count,len<=utf16.count-lower else {return String(self)}
        return pdSwiftString(pd_string_replace(pdObjCString(self),pdObjCString(target),pdObjCString(replacement),
                                             options.rawValue,UInt(lower),UInt(len)))
    }
    public func caseInsensitiveCompare<T: StringProtocol>(_ other:T) -> NSComparisonResult {
        pd_string_case_compare(pdObjCString(self),pdObjCString(other),0)
    }
    public func localizedCaseInsensitiveCompare<T: StringProtocol>(_ other:T) -> NSComparisonResult {
        pd_string_case_compare(pdObjCString(self),pdObjCString(other),1)
    }
    public func localizedCaseInsensitiveContains<T: StringProtocol>(_ other:T) -> Bool {
        !other.isEmpty && range(of:other,options:NSStringCompareOptions(rawValue:1)) != nil
    }
    public func contains<T: StringProtocol>(_ other:T) -> Bool { !other.isEmpty && range(of:other) != nil }
}
extension Range where Bound == String.Index {
    public init?(_ range: NSRange, in string: __shared String) {
        let utf16=string.utf16
        let count=UInt(utf16.count)
        guard range.location<=count,range.length<=count-range.location else {return nil}
        let start=utf16.index(utf16.startIndex,offsetBy:Int(range.location))
        let end=utf16.index(start,offsetBy:Int(range.length))
        guard let l=start.samePosition(in:string),let r=end.samePosition(in:string) else {return nil}
        self=l..<r
    }
}
