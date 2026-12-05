public import _FoundationCShims

internal let NSDebugDescriptionErrorKey = "NSDebugDescription"
internal struct CocoaError: Error {
    enum Code: Int {
        case propertyListReadCorrupt = 3840
        case propertyListReadUnknownVersion = 3841
        case propertyListReadStream = 3842
        case propertyListWriteStream = 3851
        case propertyListWriteInvalid = 3852
    }
    let code:Code
    let userInfo:[String:AnySendableText]
    typealias AnySendableText = String
    init(_ code:Code,userInfo:[String:AnySendableText] = [:]) { self.code=code; self.userInfo=userInfo }
}
extension String.Encoding {
    public static var utf16BigEndian:Self { .init(rawValue:0x90000100) }
}
extension String {
    internal init?<S:Sequence>(bytes:S,encoding:Encoding) where S.Element == UInt8 {
        self.init(data:Data(bytes),encoding:encoding)
    }
    internal func data(using encoding:Encoding) -> Data? {
        guard let native=pd_string_encode_data(pdObjCString(self),encoding.rawValue) else { return nil }
        return Data._unconditionallyBridgeFromObjectiveC(native)
    }
}
