import CoreTransferable

enum LetterError: Error { case malformed }
struct Letter: Transferable, Equatable {
    let message: String
    static var transferRepresentation: DataRepresentation<Self> {
        DataRepresentation<Self>(contentType: try! LocalContentType("org.puredarwin.letter"),
            exporting: { (letter: Letter) in Array(letter.message.utf8) },
            importing: {
                let text = String(decoding: $0, as: UTF8.self)
                guard text.utf8.elementsEqual($0) else { throw LetterError.malformed }
                return Letter(message: text)
            })
    }
}

@main struct Fixture {
    static func main() async throws {
        let original = Letter(message: "Terminal café 雪")
        let provider = LocalItemProvider { original }
        let payload = try await provider.loadPayload()
        precondition(payload.contentType.identifier == "org.puredarwin.letter")
        let decoded = try await LocalItemProvider<Letter>.loadItem(from: payload)
        precondition(decoded == original)
        let mismatch = LocalTransferPayload(contentType: try LocalContentType("public.png"), bytes: payload.bytes)
        do {
            _ = try await LocalItemProvider<Letter>.loadItem(from: mismatch)
            preconditionFailure("wrong type accepted")
        } catch TransferError.typeMismatch {}
        do {
            _ = try await LocalItemProvider<Letter>.loadItem(from: payload, limit: 1)
            preconditionFailure("oversize data accepted")
        } catch TransferError.payloadTooLarge {}
        do {
            _ = try await provider.loadPayload(limit: 1)
            preconditionFailure("oversize export accepted")
        } catch TransferError.payloadTooLarge {}
        do {
            let corrupt = LocalTransferPayload(contentType: payload.contentType, bytes: [0xFF])
            _ = try await LocalItemProvider<Letter>.loadItem(from: corrupt)
            preconditionFailure("corrupt UTF-8 accepted")
        } catch LetterError.malformed {}
        do {
            _ = try LocalContentType("org..broken")
            preconditionFailure("invalid content identifier accepted")
        } catch TransferError.invalidContentType {}
        let empty = try await LocalItemProvider { Letter(message: "") }.loadPayload(limit: 0)
        precondition(empty.bytes.isEmpty)
        print("PD_CORETRANSFERABLE_TYPED_ROUND_TRIP_PASS")

        withUnsafeCurrentTask { $0?.cancel() }
        do {
            let canceled = LocalItemProvider<Letter> { preconditionFailure("canceled provider should not execute") }
            _ = try await canceled.loadPayload()
            preconditionFailure("canceled transfer succeeded")
        } catch is CancellationError {}
        print("PD_CORETRANSFERABLE_CANCELLATION_PASS")
    }
}
