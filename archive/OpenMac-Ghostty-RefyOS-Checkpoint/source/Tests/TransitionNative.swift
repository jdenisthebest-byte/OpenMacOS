@_spi(Testing) import SwiftUI
import Foundation
import PackedAppKit

@main struct Probe {
    @MainActor static func main() {
        let baseline=pd_sui_test_live_timers()
        let host=NSHostingView(rootView:AnyView(Text("inserted").transition(.move(edge:.leading)
            .combined(with:.opacity).animation(.linear(duration:0.35)))))
        guard let win=pd_test_display_host(host),let start=host.nativeTransition() else {
            fatalError("transition mount")
        }
        print("PD_TRANSITION_START x=\(start.0) alpha=\(start.1)")
        precondition(start.0 < -20 && start.1 == 0)
        var mid:(Double,Double)?
        for _ in 0..<8 {
            pd_sui_test_pump(0.035)
            if let item=host.nativeTransition(),item.1>0.03,item.1<0.97 {mid=item;break}
        }
        precondition(mid != nil,"no intermediate native placement")
        if let mid {print("PD_TRANSITION_MID x=\(mid.0) alpha=\(mid.1)")}
        for _ in 0..<20 {pd_sui_test_pump(0.035)}
        guard let end=host.nativeTransition() else {fatalError("transition removed prematurely")}
        print("PD_TRANSITION_END x=\(end.0) alpha=\(end.1)")
        precondition(abs(end.0)<0.01 && abs(end.1-1)<0.01 && pd_sui_test_live_timers()==baseline)
        host.rootView=AnyView(EmptyView())
        precondition(host.nativeTransition()==nil)
        pd_test_close_host(win)
        print("PD_SWIFTUI_NATIVE_INSERTION_TRANSITION_PASS")
    }
}
