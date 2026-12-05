public import _FoundationCShims

extension NSURLResourceKey: @retroactive Hashable {
    fileprivate var pdName: String { pd_nsstring_utf8(rawValue).map { String(cString:$0) } ?? "" }
    public static func == (lhs:Self,rhs:Self) -> Bool { lhs.pdName == rhs.pdName }
    public func hash(into hasher:inout Hasher) { hasher.combine(pdName) }
}

public struct URLResourceValues: Sendable {
    public fileprivate(set) var isDirectory: Bool?
    public fileprivate(set) var isRegularFile: Bool?
    public fileprivate(set) var isExecutable: Bool?
    // Store classification input, not a UTType; Foundation must not import UTI.
    public fileprivate(set) var pdContentTypePath: String?
    public fileprivate(set) var pdContentTypeIsDirectory: Bool?
}

public enum URLResourceReadError: Error { case notFileURL, unsupportedKey, fileSystem(Int32) }

extension URL {
    public func path(percentEncoded: Bool = true) -> String {
        guard percentEncoded, let encoded = pd_encoded_path(_bridgeToObjectiveC()) else { return path }
        return String(cString:encoded)
    }
    public func resourceValues(forKeys keys: Set<NSURLResourceKey>) throws -> URLResourceValues {
        var values = URLResourceValues()
        if keys.isEmpty { return values }
        let requested = Set(keys.map { key in key.pdName })
        guard requested.isSubset(of: ["NSURLIsDirectoryKey","NSURLIsRegularFileKey","NSURLIsExecutableKey","NSURLContentTypeKey"]) else {
            throw URLResourceReadError.unsupportedKey
        }
        guard isFileURL else { throw URLResourceReadError.notFileURL }
        var flags:UInt32 = 0
        let result = path.withCString { pd_file_kind($0,&flags) }
        guard result == 0 else {throw URLResourceReadError.fileSystem(result)}
        if requested.contains("NSURLIsDirectoryKey") { values.isDirectory = flags & 1 != 0 }
        if requested.contains("NSURLIsRegularFileKey") { values.isRegularFile = flags & 2 != 0 }
        if requested.contains("NSURLIsExecutableKey") { values.isExecutable = flags & 4 != 0 }
        if requested.contains("NSURLContentTypeKey") {
            values.pdContentTypePath = path
            values.pdContentTypeIsDirectory = flags & 1 != 0
        }
        return values
    }
}
