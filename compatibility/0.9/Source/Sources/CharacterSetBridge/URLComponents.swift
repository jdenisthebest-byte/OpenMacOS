public import PDCharacterSetBridge

// The pinned Foundation implementation represents both URLComponents and its
// URL member as a single retained NSURL reference. Export only the new initializer.
public struct URLComponents {
    private var storage: NSURL

    public init?(string: __shared String) {
        guard !string.utf8.contains(0), let parsed = Array(string.utf8).withUnsafeBufferPointer({
            pd_url_components_parse($0.baseAddress, $0.count)
        }) else { return nil }
        storage = parsed
    }
}

public struct URL {
    private let object: NSURL

    private init(object: NSURL) { self.object = object }

    public init(fileURLWithPath path: __shared String, isDirectory: Bool) {
        precondition(!path.utf8.contains(0), "A file path cannot contain a null byte")
        object = Array(path.utf8).withUnsafeBufferPointer {
            pd_file_url_with_directory($0.baseAddress, $0.count, isDirectory ? 1 : 0)
        }
    }

    public func appendingPathComponent(_ component: String, isDirectory: Bool) -> URL {
        precondition(!component.utf8.contains(0), "A file path cannot contain a null byte")
        return Array(component.utf8).withUnsafeBufferPointer {
            URL(object: pd_url_append_component(object, $0.baseAddress, $0.count, isDirectory ? 1 : 0))
        }
    }
}
