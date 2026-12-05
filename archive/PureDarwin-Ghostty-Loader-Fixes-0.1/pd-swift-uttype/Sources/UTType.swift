import PDUTypeBridge

public struct UTType: Hashable, @unchecked Sendable {
    private let object: PDUTypeBridge.UTType
    private init(object: PDUTypeBridge.UTType) { self.object = object }
    public init?(_ identifier: String) {
        guard !identifier.isEmpty, !identifier.utf8.contains(0),
              let object = identifier.withCString({ pd_type($0) }) else { return nil }
        self.init(object: object)
    }
    public init(exportedAs identifier: String, conformingTo supertype: UTType? = nil) {
        precondition(!identifier.isEmpty && !identifier.utf8.contains(0))
        self.init(object: identifier.withCString { pd_exported($0, supertype?.object) })
    }
    public init?(filenameExtension: String, conformingTo supertype: UTType = .data) {
        guard !filenameExtension.isEmpty, !filenameExtension.utf8.contains(0),
              let object = filenameExtension.withCString({ pd_by_ext($0, supertype.object) }) else { return nil }
        self.init(object: object)
    }
    public init?(mimeType: String, conformingTo supertype: UTType = .data) {
        guard !mimeType.isEmpty, !mimeType.utf8.contains(0),
              let object = mimeType.withCString({ pd_by_mime($0, supertype.object) }) else { return nil }
        self.init(object: object)
    }
    public var identifier: String { String(cString: pd_identifier(object)) }
    public var preferredMIMEType: String? { pd_mime(object).map { String(cString: $0) } }
    public func conforms(to supertype: UTType) -> Bool { pd_conforms(object, supertype.object) != 0 }
    public func _bridgeToObjectiveC() -> PDUTypeBridge.UTType { object }
    public static func == (lhs: UTType, rhs: UTType) -> Bool { lhs.identifier == rhs.identifier }
    public func hash(into hasher: inout Hasher) { hasher.combine(identifier) }
    private static func known(_ id: String, parent: UTType? = nil) -> UTType {
        UTType(id) ?? UTType(exportedAs: id, conformingTo: parent)
    }
    public static var data: Self { known("public.data") }
    public static var folder: Self { known("public.folder") }
    public static var application: Self { known("com.apple.application") }
    public static var executable: Self { known("public.executable", parent: .data) }
    public static var unixExecutable: Self { known("public.unix-executable", parent: .executable) }
    public static var script: Self { known("public.script", parent: .plainText) }
    public static var plainText: Self { known("public.plain-text", parent: .data) }
}
