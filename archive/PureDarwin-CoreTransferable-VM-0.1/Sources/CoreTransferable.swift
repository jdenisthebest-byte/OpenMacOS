// SPDX-License-Identifier: MIT
// PureDarwin's local, typed transfer implementation. No system pasteboard or
// Foundation Swift ABI substitutes are installed by this module.

@preconcurrency public protocol Transferable: Sendable {
    associatedtype Representation: TransferRepresentation
    @TransferRepresentationBuilder<Self> static var transferRepresentation: Representation { get }
}

public protocol TransferRepresentation<Item>: Sendable {
    associatedtype Item: Transferable
    associatedtype Body: TransferRepresentation
    @TransferRepresentationBuilder<Item> var body: Body { get }
}

@resultBuilder public enum TransferRepresentationBuilder<Item: Transferable> {
    public static func buildBlock(_ representation: Never) -> Never { representation }
    public static func buildBlock<R: TransferRepresentation>(_ representation: R) -> R
        where R.Item == Item { representation }
}

extension Never: Transferable, TransferRepresentation {
    public typealias Representation = Never
    public typealias Item = Never
    public typealias Body = Never
    public static var transferRepresentation: Never { preconditionFailure("Never has no transfer representation") }
    public var body: Never { self }
}

public enum TransferError: Error, Equatable, Sendable {
    case invalidContentType
    case typeMismatch
    case invalidLimit
    case payloadTooLarge
}

public struct LocalContentType: Hashable, Sendable {
    public let identifier: String
    public init(_ identifier: String) throws {
        let bytes = identifier.utf8
        guard !bytes.isEmpty, bytes.count <= 255, identifier.contains("."),
              bytes.allSatisfy({ (65...90).contains($0) || (97...122).contains($0)
                 || (48...57).contains($0) || $0 == 45 || $0 == 46 }),
              !identifier.split(separator: ".", omittingEmptySubsequences: false).contains(where: \.isEmpty)
        else { throw TransferError.invalidContentType }
        self.identifier = identifier.lowercased()
    }
}

public struct LocalTransferPayload: Sendable {
    public let contentType: LocalContentType
    public let bytes: [UInt8]
    public init(contentType: LocalContentType, bytes: [UInt8]) {
        self.contentType = contentType
        self.bytes = bytes
    }
}

/// Raw data representation backed by app-supplied asynchronous codecs.
/// This initializer intentionally uses local bytes, not a renamed Foundation.Data or UTType.
public struct DataRepresentation<Item: Transferable>: TransferRepresentation {
    public typealias Body = Never
    public let contentType: LocalContentType
    private let exporter: @Sendable (Item) async throws -> [UInt8]
    private let importer: @Sendable ([UInt8]) async throws -> Item

    public init(contentType: LocalContentType, exporting: @escaping @Sendable (Item) async throws -> [UInt8],
                importing: @escaping @Sendable ([UInt8]) async throws -> Item) {
        self.contentType = contentType
        self.exporter = exporting
        self.importer = importing
    }

    public var body: Never { preconditionFailure("DataRepresentation is a terminal representation") }

    public func export(_ item: Item, limit: Int = 16 * 1024 * 1024) async throws -> LocalTransferPayload {
        guard limit >= 0 else { throw TransferError.invalidLimit }
        try Task.checkCancellation()
        let bytes = try await exporter(item)
        try Task.checkCancellation()
        guard bytes.count <= limit else { throw TransferError.payloadTooLarge }
        return LocalTransferPayload(contentType: contentType, bytes: bytes)
    }

    public func load(_ payload: LocalTransferPayload, limit: Int = 16 * 1024 * 1024) async throws -> Item {
        guard limit >= 0 else { throw TransferError.invalidLimit }
        try Task.checkCancellation()
        guard payload.contentType == contentType else { throw TransferError.typeMismatch }
        guard payload.bytes.count <= limit else { throw TransferError.payloadTooLarge }
        let result = try await importer(payload.bytes)
        try Task.checkCancellation()
        return result
    }
}

/// App-local typed item provider. It doesn't register with an OS clipboard,
/// open files, or share data with other processes.
public struct LocalItemProvider<Item: Transferable>: Sendable
    where Item.Representation == DataRepresentation<Item> {
    private let factory: @Sendable () -> Item
    public init(_ factory: @escaping @Sendable () -> Item) { self.factory = factory }

    public func loadPayload(limit: Int = 16 * 1024 * 1024) async throws -> LocalTransferPayload {
        guard limit >= 0 else { throw TransferError.invalidLimit }
        try Task.checkCancellation()
        return try await Item.transferRepresentation.export(factory(), limit: limit)
    }

    public static func loadItem(from payload: LocalTransferPayload, limit: Int = 16 * 1024 * 1024) async throws -> Item {
        try await Item.transferRepresentation.load(payload, limit: limit)
    }
}
