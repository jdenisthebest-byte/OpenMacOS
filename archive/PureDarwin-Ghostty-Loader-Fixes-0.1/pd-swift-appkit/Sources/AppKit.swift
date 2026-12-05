@_exported import CPDAppKit

@MainActor
public func NSApplicationMain(_ argc: Int32, _ argv: UnsafeMutablePointer<UnsafeMutablePointer<Int8>?>) -> Int32 {
    pd_AppKitApplicationMain(argc, argv)
}

extension NSSound {
    @MainActor public class func beep() { pd_AppKitBeep() }
}
