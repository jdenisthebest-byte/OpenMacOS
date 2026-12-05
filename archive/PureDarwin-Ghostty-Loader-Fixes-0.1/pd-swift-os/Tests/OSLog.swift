import os
import CPureDarwinLogging
@main struct OSLogProbe {
    static func main() {
        let logger = Logger(subsystem: "org.puredarwin.compat", category: "fixture")
        os_log(.error, dso: #dsohandle, log: logger.logObject, "PD_SWIFT_OSLOG_NATIVE_PUBLIC %{public}d", Int32(42))
        "PD_PRIVATE_CANARY_NOT_FOR_LOG_OUTPUT".withCString { secret in
            os_log(.error, dso: #dsohandle, log: logger.logObject, "PD_PRIVATE_TEST %{private}s", secret)
        }
        for severity in [CPureDarwinLogging.os_log_type_t.info, .debug, .fault] {
            os_log(severity, dso: #dsohandle, log: logger.logObject, "PD_SWIFT_OSLOG_SEVERITY")
        }
        precondition(String(reflecting: Logger.self) == "os.Logger")
        print("PD_SWIFT_OSLOG_CALLS_PASS")
    }
}
