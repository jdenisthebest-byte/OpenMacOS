import AppKit
@_silgen_name("pd_attach_probe_delegate") func attachProbeDelegate()

@main struct NativeBridge {
    @MainActor static func main() {
        if CommandLine.arguments.contains("--application-main") {
            // Programmatic entry is not part of normal fixture execution: it starts an application event loop.
            attachProbeDelegate()
            _ = NSApplicationMain(CommandLine.argc, CommandLine.unsafeArgv)
        } else {
            NSSound.beep()
            print("PD_SWIFT_APPKIT_BEEP_PASS")
        }
    }
}
