public import _FoundationCShims

@usableFromInline internal enum Platform {
    @usableFromInline static let pageSize:Int = Int(getpagesize())
    @usableFromInline static func roundDownToMultipleOfPageSize(_ n:Int)->Int { n & ~(pageSize-1) }
    @usableFromInline static func roundUpToMultipleOfPageSize(_ n:Int)->Int { n == 0 ? 0 : ((n-1) & ~(pageSize-1)) + pageSize }
    @usableFromInline static func copyMemoryPages(_ source: UnsafeRawPointer,_ dest: UnsafeMutableRawPointer,_ n:Int) { _ = memmove(dest,source,n) }
}
public struct URL: Hashable, Codable, @unchecked Sendable {
    private let object: NSURL
    private init(object:NSURL) { self.object=object }
    public enum DirectoryHint: Sendable { case isDirectory,notDirectory,checkFileSystem,inferFromPath }
    public init?(string: __shared String) {
        guard !string.utf8.contains(0), let out=string.withCString({pd_url_parse($0)}) else {return nil}
        self.init(object:out)
    }
    public init?(string:String, relativeTo base:URL?) {
        guard !string.utf8.contains(0), let out = string.withCString({pd_url_parse_relative($0,base?.object)}) else {return nil}
        self.init(object:out)
    }
    public init(fileURLWithPath path: __shared String) { self.init(filePath:path,directoryHint:.inferFromPath) }
    public init(filePath path:String,directoryHint:DirectoryHint = .inferFromPath,relativeTo base:URL?=nil) {
        let converted = !path.hasPrefix("/") && base?.isFileURL==true ? (base!.path + "/" + path) : path
        precondition(!converted.utf8.contains(0))
        let directory=directoryHint == .isDirectory || (directoryHint != .notDirectory && path.hasSuffix("/"))
        self.init(object:converted.withCString { pd_url_file($0,directory ? 1 : 0) })
    }
    private func prop(_ kind:Int32)->String? { pd_url_property(object,kind).map { String(cString:$0) } }
    public var absoluteString:String { prop(0) ?? "" }
    public var path:String { prop(1) ?? "" }
    public var scheme:String? { prop(2) }
    public var host:String? { prop(3) }
    public var query:String? { prop(6) }
    public var fragment:String? { prop(7) }
    public var pathExtension:String { prop(5) ?? "" }
    public var lastPathComponent:String { prop(4) ?? "" }
    public var isFileURL:Bool { pd_url_file_p(object) != 0 }
    public var hasDirectoryPath:Bool { pd_url_directory_p(object) != 0 }
    public var absoluteURL:URL { URL(string:absoluteString) ?? self }
    public var standardizedFileURL:URL { isFileURL ? URL(object:pd_url_standardize(object)) : self }
    public func deletingPathExtension()->URL { .init(object:pd_url_delete_extension(object)) }
    public func deletingLastPathComponent()->URL { .init(object:pd_url_delete_path(object)) }
    public func resolvingSymlinksInPath()->URL { isFileURL ? .init(object:pd_url_resolve(object)) : self }
    public func appendingPathComponent(_ value:String)->URL {
        precondition(!value.utf8.contains(0))
        return .init(object:value.withCString { pd_url_append(object,$0) })
    }
    public static func ==(lhs:URL,rhs:URL)->Bool { lhs.absoluteString==rhs.absoluteString }
    public func hash(into h:inout Hasher) { h.combine(absoluteString) }
    public init(from d:any Decoder) throws {
        let c=try d.singleValueContainer()
        let s=try c.decode(String.self)
        guard let url=URL(string:s) else { throw DecodingError.dataCorruptedError(in:c,debugDescription:"Invalid URL") }
        self=url
    }
    public func encode(to e:any Encoder)throws { var c=e.singleValueContainer();try c.encode(absoluteString) }
}
extension URL: _ObjectiveCBridgeable {
    public func _bridgeToObjectiveC()->NSURL { object }
    public static func _forceBridgeFromObjectiveC(_ source:NSURL,result:inout URL?) { result=URL(object:source) }
    public static func _conditionallyBridgeFromObjectiveC(_ source:NSURL,result:inout URL?)->Bool { result=URL(object:source);return true }
    public static func _unconditionallyBridgeFromObjectiveC(_ source:NSURL?)->URL {
        guard let source else { preconditionFailure("Cannot bridge a nil NSURL") }
        return URL(object:source)
    }
}

internal enum DataIOError: Error {case unsupported, unreadable, unwritable}
extension Data: _ObjectiveCBridgeable {
    public func _bridgeToObjectiveC()->NSData { withUnsafeBytes { NSData(bytes:$0.baseAddress,length:UInt($0.count)) } }
    public static func _forceBridgeFromObjectiveC(_ source:NSData,result:inout Data?) {
        result = source.length()>0 ? Data(bytes:source.bytes()!,count:Int(source.length())) : Data()
    }
    public static func _conditionallyBridgeFromObjectiveC(_ source:NSData,result:inout Data?)->Bool {
        _forceBridgeFromObjectiveC(source,result:&result);return true
    }
    public static func _unconditionallyBridgeFromObjectiveC(_ source:NSData?)->Data {
        guard let source else {return Data()}
        var result:Data?
        _forceBridgeFromObjectiveC(source,result:&result);return result!
    }
    public init(contentsOf url: __shared URL, options: NSDataReadingOptions = []) throws {
        guard url.isFileURL else { throw DataIOError.unsupported }
        guard let bytes=pd_read_data(url._bridgeToObjectiveC(),options.rawValue) else { throw DataIOError.unreadable }
        self=Data._unconditionallyBridgeFromObjectiveC(bytes)
    }
    public func write(to url: URL, options: NSDataWritingOptions = []) throws {
        guard url.isFileURL else { throw DataIOError.unsupported }
        guard pd_write_data(self._bridgeToObjectiveC(),url._bridgeToObjectiveC(),options.rawValue) != 0 else {throw DataIOError.unwritable}
    }
}
extension Data {
    public func base64EncodedString() -> String {
        pd_b64(_bridgeToObjectiveC()).map { String(cString:$0) } ?? ""
    }
}
