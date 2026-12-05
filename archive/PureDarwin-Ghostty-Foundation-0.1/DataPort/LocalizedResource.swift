public import _FoundationCShims

extension String {
    public struct LocalizationValue: Sendable, Hashable, Codable, ExpressibleByStringInterpolation {
        fileprivate var key: String
        fileprivate var values: [String]
        public struct StringInterpolation: StringInterpolationProtocol, Sendable {
            fileprivate var key:String
            fileprivate var values:[String]
            public init(literalCapacity:Int, interpolationCount:Int) {
                key="";values=[]
                key.reserveCapacity(Swift.min(8192,Swift.max(0,literalCapacity)))
                values.reserveCapacity(Swift.min(128,Swift.max(0,interpolationCount)))
            }
            public mutating func appendLiteral(_ literal:String) {
                for ch in literal { if ch=="%" {key.append("%")}; key.append(ch) }
            }
            public mutating func appendInterpolation(_ value:String) { key+="%@";values.append(value) }
        }
        public init(stringLiteral value:String) { key=value;values=[] }
        public init(stringInterpolation value:StringInterpolation) { key=value.key;values=value.values }
        fileprivate func apply(_ translated:String)->String? {
            guard !values.isEmpty else {return translated}
            var out="",cursor=translated.startIndex,next=0
            while cursor<translated.endIndex {
                let ch=translated[cursor]
                cursor=translated.index(after:cursor)
                if ch != "%" {out.append(ch);continue}
                guard cursor<translated.endIndex else {return nil}
                let code=translated[cursor];cursor=translated.index(after:cursor)
                if code=="%" {out.append("%")}
                else if code=="@",next<values.count {out+=values[next];next+=1}
                else {return nil} // Unsupported placeholder; use the source template.
            }
            return next==values.count ? out : nil
        }
    }
}

public struct LocalizedStringResource: Sendable, Hashable, Codable, ExpressibleByStringInterpolation {
    public typealias StringInterpolation = String.LocalizationValue.StringInterpolation
    private let content:String.LocalizationValue
    public var key:String { content.key }
    public init(stringLiteral value:String) {content = .init(stringLiteral:value)}
    public init(stringInterpolation value:StringInterpolation) {content = .init(stringInterpolation:value)}
    public func resolved() -> String {
        let plain=content.apply(content.key) ?? content.key
        guard !content.key.utf8.contains(0) else {return plain}
        let translation=content.key.withCString { key in String(cString:pd_localized(key,key)) }
        return content.apply(translation) ?? plain
    }
}
public protocol CustomLocalizedStringResourceConvertible {
    var localizedStringResource:LocalizedStringResource { get }
}
extension NSUndoManager {
    public func _setActionNameLocalizedStringResource(_ name:LocalizedStringResource?) {
        (name?.resolved() ?? "").withCString {pd_set_undo_name(self,$0)}
    }
}
