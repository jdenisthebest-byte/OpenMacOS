public import _FoundationCShims

extension AttributedString {
    public init(localized resource: LocalizedStringResource) {
        self.init(resource.resolved())
    }
}
extension String {
    public typealias CompareOptions = NSStringCompareOptions
}
extension StringProtocol {
    public func range<T: StringProtocol>(of target:T, options:NSStringCompareOptions = [],
                                         range:Range<String.Index>? = nil, locale:Locale? = nil) -> Range<String.Index>? {
        let bounds = range ?? startIndex..<endIndex
        let text = self[bounds]
        guard !text.utf8.contains(0), !target.utf8.contains(0) else {return nil}
        let found = String(text).withCString { src in String(target).withCString { pd_string_search(src,$0,options.rawValue) } }
        guard found.location <= text.utf16.count,
              found.length <= UInt(text.utf16.count) - found.location else { return nil }
        let units = text.utf16
        let start = units.index(units.startIndex, offsetBy: Int(found.location))
        let end = units.index(start, offsetBy: Int(found.length))
        return start..<end
    }
}
public typealias ComparisonResult = NSComparisonResult
extension UInt8 {
    static var carriageReturn:UInt8 { 13 }
    static var newline:UInt8 { 10 }
}
