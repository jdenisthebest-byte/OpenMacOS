import UniformTypeIdentifiers
import PDUTypeBridge
@main struct TypeProbe {
    static func main() {
        let png = UniformTypeIdentifiers.UTType(filenameExtension: "png", conformingTo: .data)
        precondition(png?.identifier == "public.png")
        precondition(png?.preferredMIMEType == "image/png")
        precondition(png?.conforms(to: .data) == true)
        precondition(UniformTypeIdentifiers.UTType(mimeType: "image/png", conformingTo: .data) == png)
        precondition(UniformTypeIdentifiers.UTType("public.png") == png)
        precondition(UniformTypeIdentifiers.UTType("a\u{0}b") == nil)
        let shell = UniformTypeIdentifiers.UTType(exportedAs: "org.puredarwin.test-shell", conformingTo: .plainText)
        precondition(shell.identifier == "org.puredarwin.test-shell" && shell.conforms(to: .plainText))
        precondition(shell.conforms(to: .data) && !shell.conforms(to: .folder))
        precondition(String(cString: pd_identifier(shell._bridgeToObjectiveC())) == shell.identifier)
        precondition(UniformTypeIdentifiers.UTType.application.identifier == "com.apple.application")
        print("PD_SWIFT_UTTYPE_PASS extension-mime conformance exported-type ObjC-bridge")
    }
}
