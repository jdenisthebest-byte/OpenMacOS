public import _FoundationCShims

public struct CharacterSet: @unchecked Sendable {
    private let object:NSCharacterSet
    private init(_ object:NSCharacterSet) { self.object=object }
    public static var whitespaces:Self { .init(pd_char_set(0)) }
    public static var whitespacesAndNewlines:Self { .init(pd_char_set(1)) }
    public static var newlines:Self { .init(pd_char_set(2)) }
    public func contains(_ member:Unicode.Scalar)->Bool { pd_char_has(object,member.value) != 0 }
}

extension StringProtocol {
    public func components(separatedBy separators:CharacterSet)->[String] {
        var split:[String]=[], run=""
        for u in unicodeScalars {
            if separators.contains(u) { split.append(run);run="" }
            else {run.unicodeScalars.append(u)}
        }
        split.append(run);return split
    }
    public func trimmingCharacters(in set:CharacterSet)->String {
        let scalars=unicodeScalars
        var start=scalars.startIndex, end=scalars.endIndex
        while start<end && set.contains(scalars[start]) { scalars.formIndex(after:&start) }
        while end>start {
            let previous=scalars.index(before:end)
            guard set.contains(scalars[previous]) else {break}
            end=previous
        }
        var result=""; result.unicodeScalars.append(contentsOf:scalars[start..<end]); return result
    }
}
public protocol LocalizedError: Error {
    var errorDescription:String? {get}
    var failureReason:String? {get}
    var recoverySuggestion:String? {get}
    var helpAnchor:String? {get}
}
extension LocalizedError {
    public var errorDescription:String? {nil}
    public var failureReason:String? {nil}
    public var recoverySuggestion:String? {nil}
    public var helpAnchor:String? {nil}
}
public struct URLComponents: Hashable, Sendable {
    private var storage:URL
    public init?(url: __shared URL,resolvingAgainstBaseURL:Bool) { storage=resolvingAgainstBaseURL ? url.absoluteURL : url }
    public var path:String {storage.path}
    public var scheme:String? {storage.scheme}
    public var query:String? {storage.query}
    public var host:String? {storage.host}
    public var fragment:String? {storage.fragment}
    public var url:URL? {storage}
}
