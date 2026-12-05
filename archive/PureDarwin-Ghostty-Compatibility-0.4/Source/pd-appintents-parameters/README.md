# App Intents parameter compatibility checkpoint for PureDarwin

A clean-room x86-64 Swift module that keeps typed defaults, input control
metadata, local entity queries, and deferred option providers. A missing
required value is not fabricated; optional fields remain nil until assigned.
The local range check rejects nonfinite and out-of-range input. No Shortcuts
service, cross-process automation, security scope, or Apple device
authentication is implemented. Existing authenticated intent policies fail
closed.

The compiler emits the actual resilient generic stepper case under the
appropriate generic constraint. No alias is substituted for it. The audit
covers 191 direct App Intents import names in **Intel Ghostty 1.4.0**, not
every entry in Apple's framework or all Swift witness layouts. The unchanged
Ghostty advanced past App Intents in the VM.

Use `build-darwin.sh` with the same local PureDarwin SDK, Swift 6.0.3
Darwin resources, LLVM 19, and the Foundation, Combine, and Swift
UniformTypeIdentifiers builds. See the enclosing archive for prerequisites.
This is a VM-only test build, not an installer for stock macOS.

Public API reference: [Apple's DoubleControlStyle documentation](https://developer.apple.com/documentation/appintents/intentparameter/doublecontrolstyle).
