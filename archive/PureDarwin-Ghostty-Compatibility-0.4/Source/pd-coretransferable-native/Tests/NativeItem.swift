import PDItemProvider
import CoreTransferable
import Foundation
import UniformTypeIdentifiers

private struct TransferMessage: Transferable, Equatable {
    let text: String
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(contentType: UTType.plainText,
            exporting: { Data($0.text.utf8) },
            importing: { TransferMessage(text: String(decoding: $0, as: UTF8.self)) })
    }
}
private struct WrongPayload: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(contentType: UTType.folder,
            exporting: { _ in Data() }, importing: { _ in WrongPayload() })
    }
}
private struct Oversize: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(contentType: UTType.data,
            exporting: { _ in Data(repeating: 42, count: 16 * 1024 * 1024 + 1) },
            importing: { _ in Oversize() })
    }
}
@main struct ItemProof {
    static func load<T: Transferable>(_ type:T.Type, from provider:NSItemProvider) async throws -> T {
        try await withCheckedThrowingContinuation { cont in
            provider.loadTransferable(type: type) { cont.resume(with: $0) }
        }
    }
    static func main() async throws {
        guard let provider = NSItemProvider() else { fatalError("provider initialization failed") }
        let value = TransferMessage(text: "café 🧪")
        provider.register(value)
        provider.register(Oversize())
        precondition(provider.registeredTypeIdentifiers.count() == 2)
        let roundTripped = try await load(TransferMessage.self, from: provider)
        precondition(roundTripped == value)
        do {
            _ = try await load(WrongPayload.self, from: provider)
            preconditionFailure("unregistered representation was accepted")
        } catch { }
        do {
            _ = try await load(Oversize.self, from: provider)
            preconditionFailure("oversize representation was accepted")
        } catch { }
        print("PD_CORETRANSFERABLE_NATIVE_ITEM_PASS bytes, typed Unicode, missing type, oversize error")
    }
}
