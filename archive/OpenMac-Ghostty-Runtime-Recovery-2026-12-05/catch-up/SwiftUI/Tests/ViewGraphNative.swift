@_spi(Testing) import SwiftUI
import PackedAppKit

@MainActor final class Measured {var width=0.0;var height=0.0}
@MainActor struct ProbeView:NSViewRepresentable {
    let results:Measured
    func makeNSView(context:Context)->NSView {pd_test_native_view()}
    func updateNSView(_ view:NSView,context:Context) {
        var w=0.0,h=0.0
        pd_sui_shape_size(view,&w,&h)
        results.width=w;results.height=h
    }
    func sizeThatFits(_ proposal:ProposedViewSize,nsView:NSView,context:Context)->CGSize? {
        CGSize(width:52,height:34)
    }
    static var _invalidatesSizeOnConstraintChanges:Bool {true}
}
@main struct Probe {
    @MainActor static func main() {
        let size=Measured()
        let probe=ProbeView(results:size)
        let shaped=ProbeView._makeView(view:.init(probe),inputs:.init(proposal:.init(width:100,height:80)))
        let list=ProbeView._makeViewList(view:.init(probe),inputs:.init())
        let options=ProbeView._layoutOptions(pd_test_native_view())
        guard let host=PDWindow(title:"Native graph",rootView:shaped.view) else {fatalError("window")}
        print("PD_GRAPH platform=\(shaped.inputs.platformView) count=\(list.elements.count) native=\(size.width)x\(size.height)")
        precondition(shaped.inputs.platformView && list.elements.count==1 && options.contains(.invalidatesSizeOnConstraintChanges))
        precondition(size.width==52 && size.height==34)
        host.close()
        print("PD_SWIFTUI_NATIVE_VIEW_GRAPH_PASS")
    }
}
