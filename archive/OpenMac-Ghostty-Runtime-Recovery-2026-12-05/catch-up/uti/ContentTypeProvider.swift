import Foundation
import UniformTypeIdentifiers

extension URLResourceValues {
    public var pdResolvedContentType: UTType? {
        guard let path = pdContentTypePath, let isDirectory = pdContentTypeIsDirectory else { return nil }
        let ext = path.split(separator: "/").last?.split(separator: ".", omittingEmptySubsequences: false)
        let suffix = ext.flatMap { parts -> String? in
            guard parts.count > 1, !parts[0].isEmpty, let last = parts.last, !last.isEmpty else { return nil }
            return String(last)
        }
        if isDirectory {
            if suffix == "app" || suffix == "APP" { return .application }
            return .folder
        }
        if let suffix, let type = UTType(filenameExtension: suffix, conformingTo: .data) { return type }
        return .data
    }
}
