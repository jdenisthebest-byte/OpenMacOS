import System
@main struct FilePathProbe {
    static func main() {
        let a = FilePath("/tmp//café///世界/")
        precondition(a.string == "/tmp/café/世界")
        precondition(a.isAbsolute)
        precondition(a.components.map(\.string) == ["tmp","café","世界"])
        precondition(FilePath("a//b/../c/").string == "a/b/../c")
        precondition(FilePath("").string == "")
        precondition(FilePath("////").string == "/")
        precondition(FilePath("a\u{0}b").string == "a")
        let bytes: [CChar] = [97, -1, 0]
        let b = FilePath(platformString: bytes)
        precondition(b.string == "a�")
        precondition(b.withPlatformString { $0[0] == 97 && $0[1] == -1 && $0[2] == 0 })
        precondition(String(reflecting: FilePath.self) == "System.FilePath")
        print("PD_SWIFT_SYSTEM_FILEPATH_PASS normalize unicode raw-bytes metadata")
    }
}
