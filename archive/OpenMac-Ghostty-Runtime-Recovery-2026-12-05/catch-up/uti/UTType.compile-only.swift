// Compiler interface only. No object from this file is linked into the guest.
// The already installed /usr/lib/swift/libswiftUniformTypeIdentifiers.dylib
// supplies the resilient type metadata and both methods.
public struct UTType: Sendable {
    public init?(_ identifier: String) { fatalError("compile-only interface") }
    public init?(filenameExtension: String, conformingTo: UTType) { fatalError("compile-only interface") }
    public static var data: UTType { fatalError("compile-only interface") }
    public static var folder: UTType { fatalError("compile-only interface") }
    public static var application: UTType { fatalError("compile-only interface") }
    public var identifier: String { fatalError("compile-only interface") }
    public func conforms(to other:UTType) -> Bool { fatalError("compile-only interface") }
}
