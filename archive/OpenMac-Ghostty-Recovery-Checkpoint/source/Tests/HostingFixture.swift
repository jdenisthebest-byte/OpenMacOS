@_spi(Testing) import SwiftUI
import PackedAppKit

@main struct EmbeddedProof {
    @MainActor static func main(){
        let host=NSHostingView(rootView:Text("Embedded A"))
        guard let window=pd_test_display_host(host) else {
            preconditionFailure("could not create an independent AppKit parent window")
        }
        precondition(host.superview() != nil && host.nativeText("Embedded A",at:0))
        host.rootView=Text("Embedded B")
        precondition(host.nativeText("Embedded B",at:0) && host.superview() != nil)
        pd_test_close_host(window)
        print("PD_SWIFTUI_HOSTING_VIEW_PASS real AppKit parent window, native subviews and root-view update")
    }
}
