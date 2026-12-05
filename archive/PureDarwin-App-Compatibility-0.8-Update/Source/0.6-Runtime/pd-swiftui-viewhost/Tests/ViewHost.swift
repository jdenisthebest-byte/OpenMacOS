import SwiftUI
import PackedAppKit

@MainActor final class Counts {
    var mounts=0
    var updates:[Int]=[]
    var creates=0
    var dismantles=0
    var last:NSView?
}
struct PhysicalView: NSViewRepresentable {
    var value:Int
    var counts:Counts
    func makeCoordinator()->Counts { counts.creates += 1; return counts }
    func makeNSView(context:Context)->NSView {
        context.coordinator.mounts += 1
        let view=pd_test_native_view()
        context.coordinator.last=view
        return view
    }
    func updateNSView(_ nsView:NSView,context:Context) {
        precondition(nsView.superview() != nil)
        context.coordinator.updates.append(value)
    }
    static func dismantleNSView(_ nsView:NSView,coordinator:Counts) {
        coordinator.dismantles += 1
        precondition(nsView === coordinator.last)
    }
}
struct Root:View {
    var showing:Bool
    var value:Int
    var counts:Counts
    var body:some View {
        if showing {PhysicalView(value:value,counts:counts)}
        else {Text("No embedded view")}
    }
}
@main struct Proof {
    @MainActor static func main() {
        let counts=Counts()
        let shown=Root(showing:true,value:1,counts:counts)
        guard let window=PDWindow(title:"Native AppKit host fixture",rootView:shown) else {
            preconditionFailure("AppKit window failed")
        }
        precondition(window.isVisible && counts.creates==1 && counts.mounts==1 && counts.updates==[1])
        let first=counts.last!
        window.rootView=Root(showing:true,value:2,counts:counts)
        precondition(counts.last===first && counts.mounts==1 && counts.updates==[1,2])
        window.rootView=Root(showing:false,value:0,counts:counts)
        precondition(counts.dismantles==1 && first.superview()==nil)
        window.rootView=shown
        precondition(counts.last !== first && counts.creates==2 && counts.mounts==2 && counts.updates==[1,2,1])
        window.close()
        precondition(counts.dismantles==2)
        print("PD_SWIFTUI_APPKIT_HOST_PASS native mount and update, same coordinator, teardown, remount")
    }
}
