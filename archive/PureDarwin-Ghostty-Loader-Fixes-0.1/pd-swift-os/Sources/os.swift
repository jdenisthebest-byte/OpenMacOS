import CPureDarwinLogging

extension os_log_type_t {
    public static var info: Self { Self(rawValue: 0x01) }
    public static var debug: Self { Self(rawValue: 0x02) }
    public static var error: Self { Self(rawValue: 0x10) }
    public static var fault: Self { Self(rawValue: 0x11) }
}
public struct Logger: @unchecked Sendable {
    public let logObject: os_log_t
    public init(subsystem: String, category: String) {
        logObject = subsystem.withCString { subsys in
            category.withCString { cat in os_log_create(subsys, cat) }
        }
    }
}

public func os_log(_ type: os_log_type_t, dso: UnsafeRawPointer, log: os_log_t, _ format: StaticString, _ args: CVarArg...) {
    guard pd_swift_os_enabled(log, type) else { return }
    // Forward the original format and arguments to libSystem so its privacy
    // annotations remain in effect. Never format arguments into plain text.
    withVaList(args) { list in
        if format.hasPointerRepresentation, format.isASCII {
            pd_swift_os_vlog(log, type, UnsafeRawPointer(format.utf8Start).assumingMemoryBound(to: CChar.self), list, dso)
        } else {
            format.description.withCString { pd_swift_os_vlog(log, type, $0, list, dso) }
        }
    }
}
