@_spi(Testing) import SwiftUI
import PackedAppKit
@MainActor final class Events {var appear=0;var disappear=0}
@main struct Probe {
    @MainActor static func main() {
        let styled=Text("Swift font").font(.system(size:19,weight:.semibold,design:.monospaced)).foregroundColor(.red)
        guard let text=PDWindow(title:"Font",rootView:styled) else {fatalError("text")}
        let bits=text.nativeStyle(atUTF16:0,label:0)
        print("PD_FONT points=\((bits>>8)&1023) color=\(bits&1)")
        precondition(((bits>>8)&1023)==19 && (bits&1)==1)
        text.close()
        let events=Events()
        let content=Text("Lifecycle").modifier(_AppearanceActionModifier(appear:{events.appear+=1},
                                      disappear:{events.disappear+=1}))
        let host=NSHostingView(rootView:AnyView(content))
        guard let win=pd_test_display_host(host) else {fatalError("window")}
        for _ in 0..<14 {pd_sui_test_pump(0.025)}
        host.rootView=AnyView(EmptyView())
        for _ in 0..<14 {pd_sui_test_pump(0.025)}
        pd_test_close_host(win)
        print("PD_APPEARANCE appeared=\(events.appear) disappeared=\(events.disappear)")
        precondition(events.appear==1 && events.disappear==1)
        print("PD_SWIFTUI_NATIVE_FONT_APPEARANCE_PASS")
    }
}
